#!/usr/bin/env python3
"""Compare synchronous CPU execution with the fixed N=2, K=17 RTL baseline."""

import argparse
import csv
import hashlib
import importlib.util
import json
import math
from pathlib import Path
import shutil
from statistics import median, quantiles
import subprocess
import sys
import tempfile

from run_blocked_experiment import capture, metadata, portable_text, write_csv


ROOT = Path(__file__).resolve().parents[1]
REPORT = Path("reports/v2_packed_performance")
HARNESS = Path("sim/comparison/packed_vs_unpacked_benchmark.cpp")
RTL_RUNNER = Path("scripts/run_v2_packed_performance.sh")
PACKED_MODEL = Path("models/wrapper/packed_load_model.py")
BURST_MODEL = Path("models/wrapper/burst_load_model.py")
N, K, LENGTH = 2, 17, 16
# Regression checks only. Predictions are assembled from the models and
# non-overlapping calibrated phases before these checks run.
EXPECTED = {"PACKED": (24, 19, 57, 60), "UNPACKED": (82, 19, 115, 118)}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def load_model(root, path):
    spec = importlib.util.spec_from_file_location(path.stem, root / path)
    module = importlib.util.module_from_spec(spec)
    # Loading a model must not write a cache into the dependency checkout.
    old_setting = sys.dont_write_bytecode
    sys.dont_write_bytecode = True
    try:
        spec.loader.exec_module(module)
    finally:
        sys.dont_write_bytecode = old_setting
    return module


def rtl_calibration(systolic, output, rerun):
    for name in ("comparison.csv", "timeline.csv"):
        shutil.copyfile(systolic / REPORT / name, output / f"archived_{name}")
    if not rerun:
        return "archived RTL simulation"
    with tempfile.TemporaryDirectory(prefix="mini-systolic-rtl-") as temp:
        copy = Path(temp)
        for directory in ("rtl/core", "rtl/wrapper", "sim/burst"):
            shutil.copytree(systolic / directory, copy / directory)
        for path in (HARNESS, RTL_RUNNER):
            (copy / path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(systolic / path, copy / path)
        result = subprocess.run(["bash", str(copy / RTL_RUNNER)], cwd=copy,
                                capture_output=True, text=True)
        (output / "verilator_run.log").write_text(
            (result.stdout + result.stderr).replace(str(copy), "<RTL_SANDBOX>")
        )
        result.check_returncode()
        require("PASS controlled packed vs unpacked" in result.stdout, "missing RTL golden PASS")
        for name in ("comparison.csv", "timeline.csv"):
            artifact = copy / REPORT / name
            require(artifact.read_bytes() == (output / f"archived_{name}").read_bytes(),
                    f"fresh RTL regression differs from archived {name}")
            shutil.copyfile(artifact, output / f"fresh_{name}")
    return "fresh RTL simulation"


def verify_and_estimate(systolic, output, source, mhz):
    prefix = "fresh" if source.startswith("fresh") else "archived"
    with (output / f"{prefix}_comparison.csv").open() as stream:
        measured = {row["mode"]: row for row in csv.DictReader(stream)}
    timeline = {mode: {} for mode in EXPECTED}
    with (output / f"{prefix}_timeline.csv").open() as stream:
        for row in csv.DictReader(stream):
            events = timeline[row["mode"]]
            require(row["event"] not in events, "duplicate RTL event")
            events[row["event"]] = int(row["cycle"])

    packed = load_model(systolic, PACKED_MODEL).predict(N, K, LENGTH)
    # The controlled harness drives continuous W with immediate responses.
    # AW and B contribute two cycles per Burst, and READY is one two-cycle read.
    unpacked = load_model(systolic, BURST_MODEL).predict(N, K, LENGTH, 2, 0, 0)
    core_run = K + 2 * N - 2
    output_rows = []
    calibration = {}
    for mode in ("PACKED", "UNPACKED"):
        r = measured[mode]
        t = timeline[mode]
        event_order = ("first_request", "writes_complete", "ready_check_complete",
                       "device_start", "core_done", "last_c_response", "ack_complete")
        require(set(t) == set(event_order), "expected corrected RTL timeline (core_done)")
        require(all(t[a] < t[b] for a, b in zip(event_order, event_order[1:])),
                "RTL events out of order")
        # The Wrapper registers core_start. Core samples it one edge later.
        observed = (
            t["ready_check_complete"] - t["first_request"],
            t["core_done"] - t["device_start"] - 1,
            t["last_c_response"] - t["first_request"],
            t["ack_complete"] - t["first_request"],
        )
        require(observed == EXPECTED[mode], f"{mode}: unexpected regression {observed}")
        for col, value in zip(("load_with_ready", "end_to_end", "repeat_task"),
                              (observed[0], observed[2], observed[3])):
            require(int(r[col]) == value, f"{mode}: {col} disagrees with timeline")

        prediction = packed if mode == "PACKED" else unpacked
        load = prediction["confirmed_load_cycles" if mode == "PACKED" else "load_cycles"]
        writes = prediction["write_complete_cycles"] if mode == "PACKED" else load - 2
        require((writes, prediction["bursts"], prediction["beats"]) ==
                (t["writes_complete"] - t["first_request"],
                 int(r["write_transactions"]), int(r["write_beats"])),
                f"{mode}: model write accounting mismatch")
        require(load == observed[0] and core_run == observed[1], f"{mode}: model phase mismatch")

        start, poll, readback, ack = (int(r[col]) for col in
                                      ("start_access", "done_poll", "read_c", "ack"))
        # START response, polling and C reads are consecutive BFM intervals.
        # Core RUN overlaps these intervals and is reported separately.
        host_ready = load + start + poll + readback
        require(host_ready == observed[2] and host_ready + ack == observed[3],
                f"{mode}: calibrated phases do not reconstruct RTL boundaries")
        calibration[mode] = dict(start_access=start, done_poll=poll, read_c=readback, ack=ack)
        for index, (stage, model, cycles, basis) in enumerate(zip(
                ("load_with_ready", "core_run", "host_c_ready", "ack_only", "repeat_task"),
                (load, core_run, host_ready, ack, host_ready + ack),
                (*observed[:3], observed[3] - observed[2], observed[3]),
                ("analytical transport", "core schedule", "load model + RTL-calibrated phases",
                 "RTL calibration only", "load model + RTL-calibrated phases"))):
            output_rows.append(dict(
                mode=mode, stage=stage, model_cycles="" if index == 3 else model,
                rtl_cycles=cycles, model_ns="" if index == 3 else model * 1000 / mhz,
                rtl_ns=cycles * 1000 / mhz, estimate_basis=basis, rtl_source=source,
            ))
    write_csv(output / "comparison.csv", output_rows)
    return output_rows, calibration


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--systolic-root", required=True, type=Path)
    parser.add_argument("--array-mhz", required=True, type=float)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--cpu", type=int, default=4)
    parser.add_argument("--rerun-rtl", action="store_true")
    args = parser.parse_args()
    require(math.isfinite(args.array_mhz) and args.array_mhz > 0, "array MHz must be positive and finite")
    systolic, output = args.systolic_root.resolve(), args.output.resolve()
    require(not output.is_relative_to(systolic), "output must be outside the Systolic checkout")
    # Verify the fixture source before claiming identical integer and FP32 inputs.
    harness = "".join((systolic / HARNESS).read_text().split())
    require(all(fragment in harness for fragment in (
        "constexprunsignedN=2;", "constexprunsignedK=17;", "constexprunsignedMAX_BURST=16;",
        "a[index]=std::uint8_t(int((index*7)%251)-125);",
        "b[index]=std::uint8_t(int((index*13)%253)-126);",
    )), "RTL fixture changed; verify the CPU inputs before comparison")
    output.mkdir(parents=True, exist_ok=False)
    source = rtl_calibration(systolic, output, args.rerun_rtl)
    rows, calibration = verify_and_estimate(systolic, output, source, args.array_mhz)

    with tempfile.TemporaryDirectory(prefix="mini-systolic-cpu-") as temp:
        build = Path(temp)
        configure = ["cmake", "-S", str(ROOT), "-B", str(build), "-G", "Ninja",
                     "-DCMAKE_BUILD_TYPE=Release", "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON",
                     "-DMINI_GPU_BUILD_DISPATCH_SSE=ON"]
        subprocess.run(configure, check=True)
        subprocess.run(["cmake", "--build", str(build), "-j4"], check=True)
        subprocess.run(["ctest", "--test-dir", str(build), "--output-on-failure"], check=True)
        command = ["taskset", "-c", str(args.cpu), str(build / "systolic_sync_cpu_benchmark")]
        cpu = subprocess.run(command, capture_output=True, text=True, check=True)
        (output / "cpu_samples.csv").write_text(cpu.stdout)
        (output / "cpu_correctness.log").write_text(cpu.stderr)
        info = metadata(build, args.cpu, 1)
        info.update(
            mini_gpu_worktree=capture("git", "status", "--short", "--branch"),
            systolic_root=str(systolic),
            systolic_commit=capture("git", "-C", str(systolic), "rev-parse", "HEAD"),
            systolic_worktree=capture("git", "-C", str(systolic), "status", "--short", "--branch"),
            array_mhz=args.array_mhz, shape=[2, 2, 17], burst_length=LENGTH,
            dependencies={str(p): hashlib.sha256((systolic / p).read_bytes()).hexdigest()
                          for p in (PACKED_MODEL, BURST_MODEL, HARNESS, RTL_RUNNER,
                                    REPORT / "comparison.csv", REPORT / "timeline.csv")},
            model_entry_points=[f"{p}::predict" for p in (PACKED_MODEL, BURST_MODEL)],
            rtl_source=source, calibrated_cycles=calibration,
            replay_cli=sys.argv, configure=configure, cpu_command=command,
            verilator=capture("verilator", "--version") if args.rerun_rtl else None,
        )
        (output / "environment.json").write_text(
            portable_text(json.dumps(info, indent=2) + "\n", build)
        )

    samples = [float(r["ns_per_call"]) for r in csv.DictReader(cpu.stdout.splitlines())]
    p10, *_, p90 = quantiles(samples, n=10, method="inclusive")
    cpu_summary = dict(median_ns=median(samples), p10_ns=p10, p90_ns=p90, batches=len(samples))
    (output / "cpu_summary.json").write_text(json.dumps(cpu_summary, indent=2) + "\n")
    print(cpu.stderr.strip())
    print(f"CPU Executor: {median(samples):.2f} ns/call [{p10:.2f}, {p90:.2f}], {len(samples)} batches")
    print(f"Array clock assumption: {args.array_mhz:g} MHz")
    print("mode       phase              estimate cycles       RTL cycles (ns)")
    for r in rows:
        estimate = str(r["model_cycles"]) or "calibration only"
        print(f"{r['mode']:10} {r['stage']:18} {estimate:20} {r['rtl_cycles']:3} ({r['rtl_ns']:.2f})")


if __name__ == "__main__":
    main()

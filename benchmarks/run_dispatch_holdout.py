#!/usr/bin/env python3
"""Validate the frozen V0.3a dispatch rule on the five held-out shapes."""

import argparse
import csv
import hashlib
import json
from collections import Counter
from pathlib import Path
from statistics import median, quantiles

from run_blocked_experiment import capture, metadata, portable_text, write_csv
from run_dispatch_experiment import KERNELS, direction


SHAPES = ((7, 31, 131), (9, 33, 67), (48, 6, 32), (6, 48, 32), (12, 12, 64))
PATHS = (*KERNELS, "automatic")
ORDERS = ("ABC", "BCA", "CAB")
PAIRS = (("automatic", KERNELS[0]), ("automatic", KERNELS[1]), (KERNELS[1], KERNELS[0]))


def stats(samples):
    deciles = quantiles(samples, n=10, method="inclusive")
    return median(samples), deciles[0], deciles[8]


def summarize(rows):
    samples = {}
    selections = {}
    profiles = set()
    for row in rows:
        shape = tuple(int(row[d]) for d in "mnk")
        batch, pair = int(row["batch"]), int(row["round"])
        path = row["kernel"]
        group = samples.setdefault((shape, batch, pair), {})
        if path in group:
            raise ValueError("duplicate path in timing group")
        group[path] = float(row["ns_per_call"]), int(row["position"]), int(row["calls"])
        selections.setdefault((shape, path), set()).add(row["selected_kernel"])
        profiles.add(tuple(row[k] for k in ("profile_platform", "profile_build",
                                           "cpu_vendor", "cpu_signature")))
    expected = {(s, b, r) for s in SHAPES for b in range(1, 4) for r in range(1, 41)}
    if samples.keys() != expected or len(profiles) != 1:
        raise ValueError("timing grid or host profile mismatch")

    summary, comparisons = [], []
    batches = range(1, 4)
    for shape in SHAPES:
        m, n, _ = shape
        chosen = KERNELS[int(m >= 4 and n >= 16 and n % 16 == 0)]
        for path, expected_path in zip(PATHS, (*KERNELS, chosen)):
            if selections[shape, path] != {expected_path}:
                raise ValueError(f"unexpected selected kernel at {shape}: {path}")
        series = {}
        for batch in batches:
            groups = [samples[shape, batch, r] for r in range(1, 41)]
            counts = Counter()
            for group in groups:
                if (group.keys() != set(PATHS) or {v[1] for v in group.values()} != {1, 2, 3}
                        or len({v[2] for v in group.values()}) != 1):
                    raise ValueError("incomplete or unmatched timing pair")
                for target, base in PAIRS:
                    counts[target, base] += group[target][1] < group[base][1]
            if set(counts.values()) != {20}:
                raise ValueError("unbalanced pair order")
            series[batch] = {p: [g[p][0] for g in groups] for p in PATHS}

        series[0] = {p: [v for b in batches for v in series[b][p]] for p in PATHS}
        for batch in (0, *batches):
            values = series[batch]
            row = {**dict(zip("mnk", shape)), "batch": batch, "auto_selected": chosen}
            for path in PATHS:
                for name, value in zip(("median", "p10", "p90"), stats(values[path])):
                    row[f"{path}_{name}_ns"] = value
            for name, value in zip(("median", "p10", "p90"), stats(
                [a - f for a, f in zip(values["automatic"], values[chosen])]
            )):
                row[f"selection_delta_{name}_ns"] = value
            fastest = min(row[f"{p}_median_ns"] for p in KERNELS)
            row["auto_vs_faster_fixed_pct"] = 100 * (row["automatic_median_ns"] / fastest - 1)
            summary.append(row)
            for target, base in PAIRS:
                pair_ratios = [b / a for a, b in zip(values[target], values[base])]
                comparisons.append({
                    **dict(zip("mnk", shape)), "batch": batch, "target": target, "baseline": base,
                    "median_speedup": median(values[base]) / median(values[target]),
                    "paired_median_speedup": median(pair_ratios),
                    "target_wins": sum(r > 1 for r in pair_ratios),
                    "ties": sum(r == 1 for r in pair_ratios),
                    "pairs": len(pair_ratios),
                    "paired_direction": {"SSE": "target", "ikj": "baseline",
                                         "unclear": "unclear"}[direction(pair_ratios)],
                })

    totals = []
    for batch in (0, *batches):
        selected = [r for r in summary if r["batch"] == batch]
        total = {p: sum(r[f"{p}_median_ns"] for r in selected) for p in PATHS}
        totals.append({
            "batch": batch, **{f"{p}_ns": v for p, v in total.items()},
            "auto_vs_fastest_fixed_pct": 100 * (total["automatic"] / min(total[p] for p in KERNELS) - 1),
            "worst_shape_vs_faster_fixed_pct": max(r["auto_vs_faster_fixed_pct"] for r in selected),
        })
    return summary, comparisons, totals


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--cpu", type=int, default=4)
    args = parser.parse_args()
    build = args.build.resolve()
    frozen = args.output / "frozen_rule_zh-CN.md"
    info = metadata(build, args.cpu, 3)
    info["frozen_rule_sha256"] = hashlib.sha256(frozen.read_bytes()).hexdigest()
    info["shapes"] = SHAPES
    info["batch_initial_orders"] = ORDERS
    info["rounds_per_batch"] = 40
    info["input_seed"] = 20260825
    info["input_range"] = [-0.5, 0.5]
    with (args.output / "environment.json").open("x") as stream:
        stream.write(portable_text(json.dumps(info, indent=2) + "\n", build))

    rows = []
    for shape in SHAPES:
        for batch, order in enumerate(ORDERS, 1):
            data = capture("taskset", "-c", str(args.cpu), str(build / "dispatch_benchmark"),
                           *map(str, shape), order)
            rows.extend({"batch": batch, **row} for row in csv.DictReader(data.splitlines()))
    write_csv(args.output / "timing_samples.csv", rows)
    for name, data in zip(("timing_summary", "paired_comparisons", "equal_frequency"), summarize(rows)):
        write_csv(args.output / f"{name}.csv", data)


if __name__ == "__main__":
    main()

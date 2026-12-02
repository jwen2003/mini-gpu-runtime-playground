#!/usr/bin/env python3
"""Collect paired Release dispatch timings on Linux."""

import argparse
import csv
import json
import os
from pathlib import Path
from statistics import median, quantiles

from run_blocked_experiment import capture, metadata, portable_text, write_csv


SHAPES = tuple(dict.fromkeys([
    *((s, s, s) for s in (1, 2, 4, 8, 16, 32, 64)),
    (64, 4, 16), (4, 64, 16), (16, 16, 16), (4, 16, 64), (16, 64, 4),
    *((m, 16, 128) for m in (3, 4, 5)),
    *((4, n, 128) for n in (15, 16, 17)),
    *((4, 16, k) for k in (127, 128, 129)),
    (128, 128, 128), (256, 256, 256),
]))
KERNELS = ("strict_ikj", "strict_sse4x16")


def direction(ratios):
    """Require a practical margin and broad paired support within a batch."""
    middle = median(ratios)
    if middle >= 1.05 and sum(r > 1 for r in ratios) >= 0.8 * len(ratios):
        return "SSE"
    if middle <= 1 / 1.05 and sum(r < 1 for r in ratios) >= 0.8 * len(ratios):
        return "ikj"
    return "unclear"


def summarize(shape, rows):
    samples = {}
    for row in rows:
        key = int(row["batch"]), int(row["round"]), row["kernel"]
        if key in samples or tuple(int(row[d]) for d in "mnk") != shape:
            raise ValueError("duplicate sample or incorrect shape")
        samples[key] = float(row["ns_per_call"])
    batches = (1, 2)
    rounds = range(1, 41)
    ratios = [[samples[b, r, KERNELS[0]] / samples[b, r, KERNELS[1]] for r in rounds]
              for b in batches]
    result = dict(zip("mnk", shape))
    result["calls"] = int(rows[0]["calls"])
    for name in KERNELS:
        values = [samples[b, r, name] for b in batches for r in rounds]
        deciles = quantiles(values, n=10, method="inclusive")
        for metric, value in (("median", median(values)), ("p10", deciles[0]), ("p90", deciles[8])):
            result[f"{name}_{metric}_ns"] = value
    combined = ratios[0] + ratios[1]
    result["sse_paired_wins"] = sum(r > 1 for r in combined)
    result["ikj_paired_wins"] = sum(r < 1 for r in combined)
    result["pairs"] = len(combined)
    labels = []
    for batch, values in zip(batches, ratios):
        labels.append(direction(values))
        result[f"batch{batch}_paired_median_speedup"] = median(values)
        result[f"batch{batch}_sse_wins"] = sum(r > 1 for r in values)
        result[f"batch{batch}_direction"] = labels[-1]
    result["consistent_winner"] = labels[0] if labels[0] == labels[1] and labels[0] != "unclear" else ""
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("build", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--cpu", type=int, default=min(os.sched_getaffinity(0)))
    args = parser.parse_args()
    build = args.build.resolve()
    args.output.mkdir(parents=True, exist_ok=False)
    info = metadata(build, args.cpu, 2)
    info["input_seed"] = 20260825
    info["input_range"] = [-0.5, 0.5]
    info["shapes"] = SHAPES
    info["dispatch_sse"] = True
    info["outer_tile"] = [128, 128, 128]
    info["rounds_per_batch"] = 40
    info["batch_initial_orders"] = ["AB", "BA"]
    (args.output / "environment.json").write_text(
        portable_text(json.dumps(info, indent=2) + "\n", build)
    )

    raw = []
    summary = []
    for shape in SHAPES:
        rows = []
        for batch, order in enumerate(("AB", "BA"), 1):
            result = capture("taskset", "-c", str(args.cpu), str(build / "dispatch_benchmark"),
                             *map(str, shape), order)
            rows.extend({"batch": batch, **row} for row in csv.DictReader(result.splitlines()))
        raw.extend(rows)
        summary.append(summarize(shape, rows))
        print(f"{shape} complete", flush=True)
    write_csv(args.output / "timing_samples.csv", raw)
    write_csv(args.output / "timing_summary.csv", summary)


if __name__ == "__main__":
    main()

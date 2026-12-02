#!/usr/bin/env python3
"""Summarize executor timings by pairing paths in each shape, seed and round."""

import argparse
import csv
import math
from collections import defaultdict
from pathlib import Path
from statistics import median, quantiles

from run_blocked_experiment import write_csv


PATHS = ("direct_ikj", "matmul", "executor")
DIFFERENCES = (("matmul", "direct_ikj"), ("executor", "matmul"))


def samples_from(file):
    groups = defaultdict(dict)
    with file.open(newline="") as stream:
        for row in csv.DictReader(stream):
            shape = tuple(int(row[key]) for key in "mnk")
            rnd, position, calls = (int(row[key]) for key in ("round", "position", "calls"))
            path = row["path"]
            if path not in PATHS or path in groups[shape, rnd]:
                raise ValueError(f"invalid path at {shape}, round {rnd}: {file}")
            elapsed = float(row["elapsed_ns"])
            ns = float(row["ns_per_call"])
            if calls < 1 or ns <= 0 or not math.isclose(ns, elapsed / calls, rel_tol=1e-10):
                raise ValueError(f"invalid duration: {file}")
            groups[shape, rnd][path] = ns, position, calls

    results = defaultdict(list)
    orders = defaultdict(set)
    for (shape, rnd), group in sorted(groups.items()):
        if (set(group) != set(PATHS) or len({v[2] for v in group.values()}) != 1
                or {v[1] for v in group.values()} != {0, 1, 2}):
            raise ValueError(f"unmatched paths at {shape}, round {rnd}: {file}")
        orders[shape, rnd // 6].add(tuple(sorted(group, key=lambda p: group[p][1])))
        results[shape].append({path: group[path][0] for path in PATHS})
    if (not results or any(len(v) != 42 for v in results.values())
            or any(len(v) != 6 for v in orders.values())
            or any({rnd for dims, rnd in groups if dims == shape} != set(range(42))
                   for shape in results)):
        raise ValueError(f"incomplete or unbalanced rounds: {file}")
    return results


def summarize(files):
    batches = {file.stem: samples_from(file) for file in files}
    shapes = next(iter(batches.values())).keys()
    if any(data.keys() != shapes for data in batches.values()):
        raise ValueError("batch shapes differ")
    pooled = {shape: [r for data in batches.values() for r in data[shape]] for shape in shapes}
    result = []
    for batch, data in [*batches.items(), ("pooled", pooled)]:
        for shape, pairs in data.items():
            row = {**dict(zip("mnk", shape)), "batch": batch, "rounds": len(pairs)}
            for path in PATHS:
                row[f"{path}_median_ns"] = median(pair[path] for pair in pairs)
            for target, baseline in DIFFERENCES:
                delays = [pair[target] - pair[baseline] for pair in pairs]
                deciles = quantiles(delays, n=10, method="inclusive")
                prefix = f"{target}_minus_{baseline}"
                for metric, value in zip(("median", "p10", "p90"),
                                         (median(delays), deciles[0], deciles[8])):
                    row[f"{prefix}_{metric}_ns"] = value
            result.append(row)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    args = parser.parse_args()
    files = sorted(args.directory.glob("seed-*.csv"))
    if len(files) != 3:
        parser.error("expected three seed-*.csv batches")
    write_csv(args.directory / "timing_summary.csv", summarize(files))


if __name__ == "__main__":
    main()

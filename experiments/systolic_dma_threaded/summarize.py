"""Validate fixed RTL events and summarize paired host wall-clock samples."""
from collections import defaultdict
import csv
from itertools import zip_longest
from pathlib import Path
from statistics import median, quantiles
import sys


def read(path):
    with path.open(newline="") as stream:
        return list(csv.DictReader(stream))


def verify_worker(baseline, root):
    events = read(root / "worker/events.csv")
    trace = [row for row in read(baseline / "events.csv") if row["scenario"] == "0"]
    observed = [row for row in events if row["event"] != "SUBMIT_BUSY"]
    for i, (expected, actual) in enumerate(zip_longest(trace * 2, observed)):
        if expected != actual:
            raise ValueError(f"first worker RTL trace divergence at row {i}: {expected} vs {actual}")
    if sum(row["event"] == "SUBMIT_BUSY" for row in events) != 2:
        raise ValueError("missing in-flight observations")
    golden = [row for row in read(baseline / "c_words.csv") if row["scenario"] == "0"]
    if read(root / "worker/c_words.csv") != golden * 2:
        raise ValueError("worker RTL writes differ by address, value, or timestamp")
    checks = {row["event"]: row["result"] for row in read(root / "worker/host_checks.csv")}
    if checks != {
        "submit_A": "accepted", "submit_B_while_A_running": "Busy", "wait_A_with_gate": "Timeout",
        "A_done_before_wait": "yes", "submit_B_before_wait_A": "Busy", "wait_A": "published",
        "submit_B_after_wait_A": "accepted", "wait_B": "published",
    }:
        raise ValueError("worker boundary checks missing")


def stats(values):
    deciles = quantiles(values, n=10, method="inclusive")
    return median(values), deciles[0], deciles[8]


def read_pairs(directory):
    grouped = defaultdict(list)
    calibration = {row["level"]: row for row in read(directory / "calibration.csv")}
    for row in read(directory / "samples.csv"):
        for field, value in row.items():
            if field not in ("group", "level", "route"):
                row[field] = int(value)
        if (row["first_c_cycle"], row["both_c_cycle"], row["done_cycle"]) != (200, 315, 317):
            raise ValueError("device cycle mismatch")
        if not (row["begin_ns"] <= row["submit_begin_ns"] <= row["accepted_ns"] <= row["submit_end_ns"]
                <= row["wait_begin_ns"] <= row["published_ns"] <= row["finish_ns"] and
                row["accepted_ns"] < row["first_c_ns"] < row["both_c_ns"] <= row["done_ns"] <= row["published_ns"]
                and row["begin_ns"] <= row["work_begin_ns"] <= row["work_end_ns"] <= row["finish_ns"]
                and 1 <= row["cycle_at_wait"] <= 317):
            raise ValueError("invalid host timeline")
        if row["route"] == "async":
            if row["work_begin_ns"] < row["submit_end_ns"] or row["work_end_ns"] > row["wait_begin_ns"]:
                raise ValueError("A async workload outside the submit/wait interval")
        elif row["work_begin_ns"] < row["published_ns"]:
            raise ValueError("work began before C publication")
        if row["group"] == "A" and row["rounds"] != int(calibration[row["level"]]["rounds"]):
            raise ValueError("A work differs from the pilot-selected configuration")
        grouped[row["group"], row["level"], row["pair"]].append(row)

    result = defaultdict(list)
    routes = {"A": ("serial", "async"), "B": ("execute", "explicit")}
    for (group, level, pair), rows in sorted(grouped.items()):
        base, other = routes[group]
        if [r["position"] for r in rows] != [0, 1] or [r["route"] for r in rows] != (
            [other, base] if pair % 2 else [base, other]
        ):
            raise ValueError("pair missing or not interleaved")
        if any(rows[0][key] != rows[1][key] for key in ("digest", "rounds", "seed")):
            raise ValueError("paired workload mismatch")
        result[group, level].append(tuple(sorted(rows, key=lambda r: r["route"] != base)))
    expected = {("A", level) for level in ("zero", "short", "near", "long")} | {("B", "dependent")}
    if result.keys() != expected or any(len(value) != 30 for value in result.values()):
        raise ValueError("unexpected sample grid")
    return result


def total(row):
    return row["finish_ns"] - row["begin_ns"]


def summarize(batch, series):
    for (group, level), pairs in sorted(series.items()):
        differences = [total(b) - total(a) for a, b in pairs]
        row = {"batch": batch, "group": group, "level": level, "pairs": len(pairs),
               "alt_wins": sum(d < 0 for d in differences)}
        for name, values in {
            "paired_delta": differences,
            "base_total": [total(a) for a, _ in pairs],
            "alt_total": [total(b) for _, b in pairs],
        }.items():
            for stat, value in zip(("median", "p10", "p90"), stats(values)):
                row[f"{name}_{stat}_ns"] = value
        for label, index in (("base", 0), ("alt", 1)):
            values = [pair[index] for pair in pairs]
            for name, lo, hi in (
                ("submit", "submit_begin_ns", "submit_end_ns"),
                ("wait", "wait_begin_ns", "published_ns"),
                ("work", "work_begin_ns", "work_end_ns"),
                ("device", "accepted_ns", "done_ns"),
            ):
                row[f"{label}_{name}_median_ns"] = median(r[hi]-r[lo] for r in values)
            row[f"{label}_median_wait_cycle"] = median(r["cycle_at_wait"] for r in values)
            row[f"{label}_done_by_wait"] = sum(r["done_ns"] <= r["wait_begin_ns"] for r in values)
        yield row


def main():
    baseline, root = (Path(arg) for arg in sys.argv[1:])
    verify_worker(baseline, root)
    rows, pooled = [], defaultdict(list)
    for batch in (1, 2):
        data = read_pairs(root / f"bench_{batch}")
        rows.extend(summarize(batch, data))
        for key, pairs in data.items():
            pooled[key].extend(pairs)
    rows.extend(summarize("pooled", pooled))
    with (root / "summary.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    for row in rows[-5:]:
        key = f"{row['group']}/{row['level']}"
        print(f"{key}: {row['base_total_median_ns']/1000:.2f} vs {row['alt_total_median_ns']/1000:.2f} us;"
              f" paired delta {row['paired_delta_median_ns']/1000:+.2f} us")


if __name__ == "__main__":
    main()

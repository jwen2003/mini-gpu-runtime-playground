#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "usage: bash $0 SYSTOLIC_REPO NEW_OUTPUT_DIRECTORY" >&2
    exit 2
fi
systolic=$(cd -- "$1" && pwd)
output=$(realpath -m -- "$2")
root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
revision=9c24d03398d3e3f6eed955d33322ce842708e984
patch="$root/experiments/systolic_host_overlap/host-two-requests.patch"
mkdir -- "$output"
isolated=$(mktemp -d)
trap 'rm -rf -- "$isolated"' EXIT

git -C "$systolic" -c core.autocrlf=false archive "$revision" | tar -xf - -C "$isolated"
git -C "$isolated" apply --check "$patch"
git -C "$isolated" apply "$patch"
git -C "$systolic" rev-parse "$revision" > "$output/systolic_revision.txt"
verilator --version > "$output/verilator_version.txt"
if ! bash "$isolated/scripts/run_v2_double_buffer_performance.sh" dual 2 17 > "$output/build.log" 2>&1; then
    cat "$output/build.log" >&2
    exit 1
fi
run="$isolated/build/v2_double_buffer_performance/n2_k17/dual"
mkdir -- "$output/serial" "$output/overlap"
cp -- "$run"/{tasks.csv,events.csv,simulation.log} "$output/overlap/"
(cd -- "$output/serial" && "$run/obj_dir/Vsystolic_axi_dual_bank_top" --host-serial | tee simulation.log)

python3 - "$output" <<'PY'
import csv
from pathlib import Path
import sys

root = Path(sys.argv[1])

def read_csv(path):
    with path.open(newline="") as handle:
        return list(csv.DictReader(handle))

def require(condition, message):
    if not condition:
        raise RuntimeError(message)

fields = [
    "mode", "first_c_cycles", "both_c_cycles", "both_ack_response_cycles",
    "next_input_aw_minus_previous_ack_response", "next_input_complete",
    "next_start", "next_input_beats_during_core_busy",
    "next_input_beats_during_device_done", "next_input_beats_with_result_response",
]
summaries = []
for mode in ("serial", "overlap"):
    tasks = read_csv(root / mode / "tasks.csv")
    events = read_csv(root / mode / "events.csv")
    require([(row["operation"], row["bank"]) for row in tasks] == [("0", "0"), ("1", "1")],
            "expected two tasks on the same two banks in both modes")
    first, second = tasks
    launch = int(first["first_aw"])
    ack = {row["operation_id"]: int(row["cycle"]) for row in events if row["event"] == "ACK_B"}
    require(ack.keys() == {"0", "1"}, "missing ACK response")
    for task in tasks:
        require(int(task["last_result"]) < int(task["ack"]) <= ack[task["operation"]],
                "C must be read before ACK")
    aw_gap = int(second["first_aw"]) - ack["0"]
    require(int(second["start"]) > int(first["ack"]), "second START preceded first ACK acceptance")
    busy = int(second["load_during_core_busy"])
    done = int(second["load_during_device_done"])
    require((aw_gap > 0 and busy == done == 0) if mode == "serial" else (aw_gap < 0 and busy > 0),
            f"{mode} did not follow the intended input-load schedule")
    summaries.append((
        mode, int(first["last_result"]) - launch + 1,
        int(second["last_result"]) - launch + 1, ack["1"] - launch + 1,
        aw_gap, int(second["input_complete"]), int(second["start"]), busy, done,
        int(second["burst_and_result_same_cycle"]),
    ))

with (root / "comparison.csv").open("w", newline="") as handle:
    writer = csv.writer(handle, lineterminator="\n")
    writer.writerow(fields)
    writer.writerows(summaries)
print((root / "comparison.csv").read_text(), end="")
PY

"""Check Runtime traces against the pinned DMA fixture and write cycle totals."""
import csv
from itertools import zip_longest
from pathlib import Path
import sys


MODES = ("submit_wait", "sync", "busy_retry", "sync_timeout")
HOST_EVENTS = {"SUBMIT_BUSY", "WAIT_SUCCESS"}


def scenario_zero(path):
    with path.open(newline="") as stream:
        return [row for row in csv.DictReader(stream) if row["scenario"] == "0"]


def verify(baseline, path, mode):
    events = scenario_zero(path / "events.csv")
    native = scenario_zero(baseline / "events.csv")
    device = [event for event in events if event["event"] not in HOST_EVENTS]
    for index, (a, b) in enumerate(zip_longest(native, device)):
        if a != b:
            raise ValueError(f"{mode}: first device trace difference at row {index}: {a!r} vs {b!r}")

    def timestamp(event):
        (cycle,) = [int(row["cycle"]) for row in events if row["event"] == event]
        return cycle

    start = timestamp("SUBMIT_ACCEPTED")
    busy = timestamp("SUBMIT_BUSY")
    first_c = timestamp("BANK0_FINAL_MEM_B")
    both_c = timestamp("BANK1_FINAL_MEM_B")
    ack = timestamp("ACK1_B")
    done = timestamp("BATCH_DONE")
    returned = timestamp("WAIT_SUCCESS")
    if not start < busy < first_c < ack < both_c < done == returned:
        raise ValueError(f"{mode}: incorrect submission/publication ordering")
    if (first_c-start, both_c-start, done-start) != (200, 315, 317):
        raise ValueError(f"{mode}: device cycle regression")

    words = scenario_zero(path / "c_words.csv")
    if len(words) != 128 or words != scenario_zero(baseline / "c_words.csv"):
        raise ValueError(f"{mode}: C write addresses, results or timestamps differ")
    with (path / "host_timing.csv").open(newline="") as stream:
        timing = list(csv.DictReader(stream))
    planned = {
        "submit_wait": ["submit", "wait"],
        "sync": ["execute"],
        "busy_retry": ["submit", "wait_through_cycle_314", "wait_through_cycle_315", "wait"],
        "sync_timeout": ["execute_timeout", "wait_resume"],
    }
    if [row["operation"] for row in timing] != planned[mode] or any(
        int(row["wall_ns"]) < 0 for row in timing
    ):
        raise ValueError(f"{mode}: missing API timing")
    if f"PASS {mode}: all 128 published C words match golden by address" not in (path / "test.log").read_text():
        raise ValueError(f"{mode}: missing Runtime golden checks")

    return {
        "mode": mode, "accepted": start, "busy_after_submit": busy-start, "first_c_b": first_c-start,
        "both_c_b": both_c-start, "final_device_ack_b": ack-start,
        "batch_done": done-start, "wait_success": returned-start,
    }


def main():
    baseline, output = (Path(arg) for arg in sys.argv[1:])
    rows = [verify(baseline, output / mode, mode) for mode in MODES]
    path = output / "device_cycles.csv"
    with path.open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print(path.read_text(), end="")


if __name__ == "__main__":
    main()

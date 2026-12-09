"""Recompute the matched host/DMA comparison from the Verilator event traces."""
import csv
import sys
from collections import defaultdict
from pathlib import Path


def summarize(root, mode):
    trace = defaultdict(list)
    with (root / mode / "events.csv").open(newline="") as stream:
        for row in csv.DictReader(stream):
            if row["scenario"] == "0":
                trace[row["event"]].append(int(row["cycle"]))
    words = []
    with (root / mode / "c_words.csv").open(newline="") as stream:
        for row in csv.DictReader(stream):
            if row["scenario"] == "0":
                words.append(row)
    if len(words) != 128 or any(
        int(word["index"]) != index or int(word["address"], 16) != 0x1FF0 + 4 * index
        or word["actual"] != word["expected"] for index, word in enumerate(words)
    ):
        raise ValueError(f"{mode}: C memory image differs from golden")
    log = (root / mode / "simulation.log").read_text()
    if "PASS scenario 0: 128 C words" not in log:
        raise ValueError(f"{mode}: missing golden C pass")
    if mode == "dma" and ("PASS scenario 1:" not in log or "PASS scenario 2:" not in log):
        raise ValueError("DMA RTL regression did not pass both stress cases")

    def one(event):
        (cycle,) = trace[event]
        return cycle

    submit = one("SUBMIT_ACCEPTED")
    first_c, both_c = one("BANK0_FINAL_MEM_B"), one("BANK1_FINAL_MEM_B")
    last_w0, last_w1 = one("BANK0_LAST_MEM_W"), one("BANK1_LAST_MEM_W")
    if not (int(words[63]["cycle"]) == last_w0 < first_c
            and int(words[127]["cycle"]) == last_w1 < both_c):
        raise ValueError(f"{mode}: incorrect memory completion boundaries")
    done_polls = trace["DEVICE_STATUS_DONE_R"]
    if len(done_polls) != 2:
        raise ValueError(f"{mode}: expected exactly one successful poll per task")
    status = trace["DEVICE_STATUS_AR"]
    status0 = [cycle for cycle in status if cycle <= done_polls[0]]
    status1 = [cycle for cycle in status if done_polls[0] < cycle <= done_polls[1]]
    if not status0 or not status1 or len(status0)+len(status1) != len(status):
        raise ValueError(f"{mode}: polling trace incomplete")
    ack0, ack1 = one("ACK0_B"), one("ACK1_B")
    done = one("BATCH_DONE")
    if not (submit < first_c < both_c < done and
            submit < ack0 < one("START1") < ack1 < done and
            one("BANK0_LAST_C_R") < ack0 and one("BANK1_LAST_C_R") < ack1 and
            one("START0") < one("BANK1_PRELOAD_OVERLAP") < one("ACK0")):
        raise ValueError(f"{mode}: unexpected ordering")
    counted = {
        "memory_input_reads": len(trace["MEM_AR"]),
        "device_input_writes": len(trace["DEVICE_INPUT_AW"]),
        "device_start_writes": len(trace["DEVICE_START_AW"]),
        "device_status_reads": len(trace["DEVICE_STATUS_AR"]),
        "device_c_reads": len(trace["DEVICE_C_AR"]),
        "device_ack_writes": len(trace["DEVICE_ACK_AW"]),
        "memory_c_writes": len(trace["MEM_AW"]),
    }
    fixed = {key: value for key, value in counted.items() if key != "device_status_reads"}
    if list(fixed.values()) != [5, 5, 2, 8, 2, 9]:
        raise ValueError(f"{mode}: unexpected transfer count {counted}")
    return dict(
        mode=mode, config_to_submit=submit-one("BASES_PRESENT"),
        first_c_last_w=last_w0-submit, both_c_last_w=last_w1-submit,
        first_c=first_c-submit, both_c=both_c-submit, final_device_ack_b=ack1-submit,
        batch_done=done-submit, confirmation_after_last_response=done-max(both_c,ack1),
        task0_poll_reads=len(status0), task1_poll_reads=len(status1),
        task0_poll_span=done_polls[0]-status0[0], task1_poll_span=done_polls[1]-status1[0],
        submit_handshakes=1, host_axi_transactions=sum(counted.values()) if mode == "host" else 0,
        **counted,
    ), [word["actual"] for word in words]


def main():
    root = Path(sys.argv[1])
    host, host_c = summarize(root, "host")
    dma, dma_c = summarize(root, "dma")
    if host_c != dma_c:
        raise ValueError("host and DMA output images differ")
    rows = [host, dma]
    with (root / "comparison.csv").open("w", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=rows[0], lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print((root / "comparison.csv").read_text(), end="")


if __name__ == "__main__":
    main()

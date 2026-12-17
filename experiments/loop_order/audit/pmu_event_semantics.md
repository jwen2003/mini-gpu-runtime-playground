[English](pmu_event_semantics.md) | [简体中文](pmu_event_semantics_zh-CN.md)

# Interpreting perf events under WSL2

## Verified guest mappings

The [platform capture](raw/retest/platform.txt) reports a Ryzen 7 7730U, AMD Family 25, Model 80, Stepping 0 (19h/50h/0), Microsoft virtualization, Linux 6.18.33.2-microsoft-standard-WSL2, perf 7.0.14 and perf_event_paranoid=2. Visible sources include cpu, msr, software, breakpoint, kprobe, tracepoint and uprobe. The cpu PMU has type 4. The msr source lists only TSC. Exposure of the full physical PMU is unverified, and the capture provides no APERF/MPERF evidence.

The type and config fields below come from [perf stat -vv](raw/retest/attrs.txt). The [grouped regression log](raw/retest/perf.txt) also records event resolution. Type 0 denotes a generic hardware event, 3 a hardware cache abstraction and 4 this guest's cpu PMU. Hexadecimal EventSelect / UMask fields describe the guest driver or perf mapping. We did not read host MSRs. All counts use user mode.

| perf name | type / config | Encoding | Supported interpretation |
|---|---|---|---|
| cycles | 0 / 0 | 76 / 00 | Execution cycles, insufficient to recover physical frequency |
| instructions | 4 / 0xc0 | c0 / 00 | Retired instructions including control flow, without a load/store breakdown |
| cache-references | 4 / 0xff60 | 60 / ff | Broad L2 request group including instructions, data, prefetch and state changes |
| cache-misses | 4 / 0x964 | 64 / 09 | Instruction and data L2 request miss categories, unsuitable for measuring L1 misses or DRAM traffic |
| L1-dcache-loads | 3 / 0 | 40 / 00 | Data-cache accesses for load and store references |
| L1-dcache-load-misses | 3 / 0x10000 | 60 / c8 | Selected data-side L2 requests, decomposed below |
| dTLB-loads | 3 / 3 | 45 / ff | Second-level lookups associated with first-level data translation misses or reloads |
| dTLB-load-misses | 3 / 0x10003 | 45 / f0 | Second-level data translation miss events, insufficient to infer unique page faults |

The [Microsoft kernel tag](https://github.com/microsoft/WSL2-Linux-Kernel/releases/tag/linux-msft-wsl-6.18.33.2) identifies the [AMD driver](https://github.com/microsoft/WSL2-Linux-Kernel/blob/linux-msft-wsl-6.18.33.2/arch/x86/events/amd/core.c#L132-L184). Lines 1542–1545 select the f17h cache table for family ≥17h. Lines 266–300 give the generic hardware mappings and selection logic. The older 0141 entry near the beginning does not apply. The inspected core.c SHA-256 was `29392445647713bb6e7096d907bcde2bfd5d739611e37e227d3449adedf4e2e4`.

The local perf catalog agrees with the [Linux v7.0 Zen 3 definitions](https://github.com/torvalds/linux/blob/v7.0/tools/perf/pmu-events/arch/x86/amdzen3/cache.json). The available [AMD PPR 55898](https://docs.amd.com/v/u/en-US/55898_B1_pub_0_50) covers Model 01h. We could not verify all physical behavior against a public PPR specific to Model 50h stepping 0.

## Why the count can exceed architectural loads

On the tested system, generic cache config `0x10000` maps to `0xc860`. EventSelect `0x60` uses UMask `0xc8 = 0x80 | 0x40 | 0x08`. Three named perf events measured in the same thread and window expose its components.

- `rd_blk_l` counts read requests including hardware and software prefetch. Demand reads cannot be separated here.
- `rd_blk_x` covers store-related requests. An individual event cannot be identified as a particular RFO or writeback.
- `change_to_x` requests writable cache-line state. A state transition need not fill a line.

All 54 simultaneous comparisons gave an integer residual of zero. See the [component counts](components.csv). The mask omits the shared-read class at 20 hex and differs from the separate e8 mask in perf. It counts a subset of L2 requests and cannot count unique fills. For the first batch of 8 jki calls, 423,913,150 = 261,657,776 + 162,255,113 + 261. That is about 32.71 million read-class requests, 20.28 million store-class requests and 33 state requests per call. The decomposition cannot attribute requests to individual instructions.

None of these cache or translation events has been verified as restricted to retired loads. Speculation, replay, merging, repeated requests, RFO subtypes, actual line fills, the prefetch fraction and host filtering remain unresolved. Virtualization limits extrapolation. There is no evidence that it corrupted the counts. The two L1 aliases describe different populations, so their quotient cannot be interpreted as a load miss rate. Retired instructions, architectural memory operands, micro-operations, requests and fills are distinct quantities.

## Windows and normalization

1. The [counter branch](../../../benchmarks/loop_order_benchmark.cpp) allocates buffers, generates inputs, computes strict ikj and verifies one warmup call. Only the second invocation of measure uses the control channel around the specified number of calls. Required C initialization remains inside each GEMM. The separate zero-only control does not run.
2. The [original collector](../scripts/perf.sh) starts a fresh perf stat process per configuration and event pair. `-D -1` starts disabled. Following the [perf protocol](https://man7.org/linux/man-pages/man1/perf-stat.1.html), the program sends enable and disable commands and polls for up to 5 seconds for each acknowledgement. It checks the first three bytes for ack, without validating the entire frame. The old log lacks ACK bytes. Normal exits, one enable/disable sequence and detailed reruns show no repeated activation or skipped wait. The interval includes acknowledgement return, two clock reads, loop overhead and user work up to disable. C is checked after disable acknowledgement. Input generation, reference and CSV output are excluded. Inheritance is enabled, but the program creates no children or threads.
3. The [failed attempt](../raw/perf_initial.txt) contains 145 uncounted entries. The separate [successful log](../raw/perf.txt) has 97 windows and 194 valid readings. The independent parser checks event sets and call counts per case. With LC_ALL=C and semicolon separators, values are integers with no thousands separators, an empty unit field and running time in ns. Per-call values divide the total by calls once. Original running percentages display 100.00%, with possible rounding. All 201 new four-event windows have exactly equal enabled and running times.
4. The [original parser](../scripts/counters.py) is correct for this archive. It lacks a batch key and would overwrite repeated configurations in concatenated logs. It also skips non-integers. The [audit parser](scripts/pmu.py) preserves batches and windows and rejects missing, duplicate or inconsistent readings. Per-MAC counts divide by MNK. Events per thousand instructions use 1000 × event total / retired instructions. IPC uses simultaneous counts. Original cache MPKI estimates use a different instruction window with the same configuration and call count. See [normalization](pmu_normalization.csv).

## Architectural memory operations at 256³

Each call performs 16,777,216 MAC iterations. The table estimates matrix memory instructions on the hot path, counting arithmetic memory operands as loads and each vector instruction once. Both estimates and historical perf observations are in millions per call.

| Order | Estimated loads | Estimated stores | L1-dcache-loads | L1-dcache-load-misses |
|---|---:|---:|---:|---:|
| ijk | 20.972 | 0.066 | 21.143 | 17.352 |
| ikj | 8.454 | 4.194 | 12.728 | 1.062 |
| jki | 33.620 | 16.777 | 50.421 | 53.705 |
| kji | 33.620 | 16.777 | 50.421 | 53.014 |

- [jki and kji](../assembly/loop_orders.asm) load B at 610 and 700, 65,536 times per call. At 620–63e and 720–73e each step loads A with movss, multiplies registers with mulss, reads C through addss and stores with movss. Strides are 4K and 4N bytes. No inner-loop stack slots, vector spills, unrolling, alias branches or separate tails appear.
- [ijk](../assembly/ijk.asm) at f0–138 reads four strided B values and one A vector per four k values. It multiplies and accumulates in order in registers and stores once per dot product. With 256 divisible by 4 it skips the scalar tail.
- [ikj](../assembly/ikj.asm) loads and broadcasts A per i,k. After a distance guard, 140–159 reads two vectors and writes one per four columns, advancing 16 bytes. Separate buffers and a multiple of 4 avoid short tails. The alternative scalar path is excluded.
- Three direct-update kernels in the table also clear 262,144 bytes. The library instruction count for that operation is unspecified. Estimates exclude outer register saves, stack traffic for pointers and bounds, call and control overhead. No extra inner-loop traffic explains the apparent discrepancy.

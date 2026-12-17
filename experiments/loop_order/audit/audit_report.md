[English](audit_report.md) | [简体中文](audit_report_zh-CN.md)

# Performance Measurement Audit: Timing Consistency and AMD PMU Event Semantics

The 4,656 original samples agree with the published timing tables. Separate processes produced the two 1024³ results, so cross-stage pairing is invalid. Counts near 53 million are reproducible. The earlier description of a composite L2 request event as L1D load misses affected attribution only. Times, throughput, event totals and relative changes stand.

[Historical snapshot with superseded event interpretation](report_before.txt) · [Revised report](../report.md) · [Event mapping and assembly](pmu_event_semantics.md) · [Rerun records](raw/retest/)

## Investigation 1 · Two 1024³ measurements

**Finding C, high confidence.** Both results are correct for their own samples. The interleaved workloads differ, but there is no evidence of a different kernel, input or timing definition that would justify finding D. The physical cause of drift remains unresolved (E). The evidence rules against a conversion or grouping error (A or B).

| Stage / order | Batch medians, ms | Pooled median [P10, P90], ms | GFLOP/s from median time | Median sample GFLOP/s |
|---|---:|---:|---:|---:|
| orders ikj | 117.444 / 115.303 | 115.827 [109.807,130.548] | 18.540370 | 18.540535 |
| orders kij | 128.540 / 126.441 | 126.774 [117.137,142.073] | 16.939406 | 16.939488 |
| model ikj | 128.656 / 131.739 | 130.672 [110.445,151.807] | 16.434107 | 16.434114 |
| model kij | 129.933 / 137.420 | 136.484 [119.932,154.689] | 15.734290 | 15.734290 |

- [orders.csv](../raw/orders.csv) interleaves six kernels and zero-fill. [model.csv](../raw/model.csv) interleaves two kernels and zero-fill. Both reuse batch IDs 1 and 2. Each target kernel has 16 rounds per batch with one call per round. All 1024³ pilots exceeded 50 ms, so there were no four extra warmup batches. Only the six-way run interleaved other multi-second kernels in the first four rounds. Odd rounds shuffle and even rounds reverse the permutation. The [trace](trace.csv) preserves positions and calls.
- The [environment](../environment.txt) and [runner](../scripts/run.sh) identify the same strict Release configuration, CPU 4, GCC 15.2, default architecture, fast math and contraction disabled. Seed 20260825, input order and distribution match. Timing includes required clearing and excludes generation, reference and checking. Historical records lack process IDs, timestamps, binary hashes, temperature and frequency. Byte identity of every historical executable and the physical reason for drift cannot be established retrospectively.
- Throughput divides 2,147,483,648 by nanoseconds per call. Using full-precision median times gives 16.434 and 15.734 GFLOP/s for model. Within-round ikj / kij ratios have medians of 0.92158 [0.85079,0.99904] for orders and 0.95304 [0.89707,1.00677] for model. Dividing separate time medians gives 0.91365 and 0.95742.
- [Independent statistics](timing_consistency.csv) include counts, means, extrema, percentiles and both throughput measures per batch and pooled. The paired and kij_wins fields refer to ikj versus kij. Original counts include zero-fill and exclude numerical checks and PMU logs. There are 2,288 orders, 288 model, 864 scan, 448 vector and 768 scalar samples. Recalculation from raw keys verified the pair tables and shared views. No plot inputs changed.

### Repeated configurations and isolated retest

[Cross-stage comparisons](overlap.csv) include distributions, batch medians and paired direction changes at matched build, shape and order. Percentages give the change in median time from the first stage to the second. The vectorization-disabled build is separate. Shapes use M×N×K.

| Shape | First → second | ikj | kij | Paired median |
|---|---|---:|---:|---|
| 256³ | square → fixed | 0 | 0 | Same orders samples |
| 1024³ | orders → model | +12.82% | +7.66% | 0.922 → 0.953 |
| 4×256×4096 | model → scan | −5.35% | −3.15% | 0.986 → 0.969 |
| 4096×256×4 | model → scan | +6.71% | +10.99% | 1.026 → 1.007 |
| 4×256×4096 | model → vector | +7.85% | +0.85% | 0.986 → 1.057, reversed |

The [isolated timing run](raw/retest/timing.csv) used a scratch copy of the harness without the zero-only competitor. Required kernel clearing, the original library, warmup and input generation were retained. Each shape ran in two separate processes with 16 pairs each, 8 AB and 8 BA. These 192 additional observations retain each process's CSV header. Times below are microseconds.

| M×N×K | ikj | kij | Paired median [P10,P90] | Batch medians |
|---|---:|---:|---:|---|
| 1024³ | 99183.74 | 104813.53 | 0.946 [0.910,0.987] | 0.941 / 0.948 |
| 4×256×4096 | 345.61 | 363.36 | 0.944 [0.751,1.054] | 0.937 / 0.967 |
| 4096×256×4 | 441.41 | 427.14 | 1.001 [0.861,1.170] | 0.99999 / 1.011 |

ikj won 30/32 pairs at 1024³. All three shapes ran faster than in model, reinforcing the limits of absolute timing comparisons. [Process counters](raw/retest/process.txt) include allocation, warmup and checking. All six processes reported zero user-mode switches and migrations. Host scheduling remains possible. For 1024³, task-clock was 3538.95 / 3694.52 ms with 5264 page faults each. Effective frequency and temperature time series were unavailable.

## Investigation 2 · Reproducible event counts, revised interpretation

**Finding D, high confidence.** No evidence implicates normalization (A), window boundaries (B) or extra architectural accesses (C). Virtualization (E) limits extrapolation. The guest mapping and components are verified, while aspects of host behavior remain unknown (F). See [event definitions, windows and instruction counts](pmu_event_semantics.md).

Each of three batches covered 18 configurations at 8 calls per window. Three groups of four events per configuration plus rectangular and linearity checks yielded 201 new windows. The [verbose log](raw/retest/perf.txt) and [collector](scripts/collect.sh) preserve arguments, transitions and running times. The following figures are millions of L1-dcache-load-misses events per call, from the [original normalization](pmu_normalization.csv) and the primary [retest group](pmu_retest.csv).

| 256³ | Original | First | Second | Third |
|---|---:|---:|---:|---:|
| ijk | 17.352 | 17.338 | 17.343 | 17.352 |
| jik | 18.391 | 18.393 | 18.288 | 18.389 |
| ikj | 1.062 | 1.060 | 1.064 | 1.060 |
| kij | 1.125 | 1.123 | 1.120 | 1.121 |
| jki | 53.705 | 53.544 | 52.567 | 53.195 |
| kji | 53.014 | 52.959 | 54.123 | 51.744 |

| Millions per call, median of three batches | 1 call | 2 calls | 4 calls | 8 calls |
|---|---:|---:|---:|---:|
| jki | 53.436 | 53.221 | 54.046 | 53.195 |
| kji | 53.823 | 53.423 | 52.617 | 52.959 |
| ikj | 1.060 | 1.061 | 1.061 | 1.060 |

Totals scale approximately linearly. Small boundary costs and differences in cache state remain possible. The original jki count was 429,636,764 / 8, or 3.201 events per MAC. For kji it was 424,113,414 / 8, or 3.160. Their inner loops issue two reads and a write, while the [simultaneous decomposition](components.csv) also includes prefetch, store-related and writable-state requests. All 54 residuals across the three batches were zero.

### Minimal controls

The [standalone control](scripts/access.cpp) uses volatile FP32 and one warmup traversal. Each measured case performs 16,777,216 array reads. Read-modify-write adds as many stores. The [assembly](raw/retest/access.asm) shows two scalar reads per main contiguous iteration, one per strided iteration and an additional write plus a constant load per traversal for read-modify-write. Function boundaries add overhead. Values below are [three-batch medians](controls.csv) for the full window.

| Pattern | cycles | instructions | L1-dcache-loads | L1-dcache-load-misses |
|---|---:|---:|---:|---:|
| 4 KiB sequential read | 9421660 | 42205892 | 16892561 | 254 |
| 32 MiB sequential read | 16085344 | 41943749 | 16780895 | 1048958 |
| 1024-byte stride read | 119408825 | 84935394 | 16912622 | 18252190 |
| 1024-byte stride read-modify-write | 298646056 | 118620948 | 33806449 | 38363180 |
| 1028-byte stride read | 18920814 | 84935368 | 17053672 | 1871 |
| 1028-byte stride read-modify-write | 18524588 | 118620872 | 33888062 | 2365 |

The strided cases revisit 256 locations. A 1024-byte stride cycles through only 4 of 64 sets in a simple index model. A 1028-byte stride changes the distribution. This supports the conflict hypothesis without classifying every request as a conflict miss or ruling out prefetch. The controls alone cannot identify the hardware mapping.

## Publication limits

- Report the strict FP32 orders, sample counts, within-stage comparisons, trough and event decomposition with platform, flags and round counts. A defensible summary is that 4,656 timing observations were audited and 54 simultaneous comparisons identified a composite cache event. Those figures quantify validation coverage.
- In B, changing from ikj to kij reduced selected data-side L2 requests by 73.499%. Reruns gave 73.523%, 73.340%, 73.502%. In C, changing from kij to ikj reduced the same event by 59.979%, with 59.967%, 59.982%, 60.001% in reruns. The approximate 73.5% and 60.0% reductions apply only to these counts. Neither yielded a stable latency advantage. Claims of equivalent reductions in L1D load misses, miss rates, bandwidth or latency are withdrawn.
- The revised archive retains timings, plots and frozen predictions with explicit drift and virtualization limits. It does not establish a dispatch threshold, physical DRAM traffic or an isolated cache-conflict cost.

## Reproduction

Run from the repository root. The original checksum list tracks the historical report snapshot. New measurements require a separate directory, the same platform and named perf events. Offline checks require no PMU.

```bash
D=experiments/loop_order/audit
sha256sum -c --quiet "$D/original.sha256"
sha256sum -c --quiet "$D/release.sha256"
o=$(mktemp -d)
python3 "$D/scripts/timing.py" "$o" "$D/raw/retest"
python3 "$D/scripts/pmu.py" "$o" "$D/raw/retest"
for f in "$o"/*.csv; do cmp "$f" "$D/${f##*/}"; done

# Optional fresh collection in a new directory
b=$(mktemp -d)
cmake -S . -B "$b" -G Ninja -DCMAKE_BUILD_TYPE=Release -DMINI_GPU_BUILD_DISPATCH_SSE=OFF
cmake --build "$b" --target loop_order_benchmark
bash "$D/scripts/collect.sh" "$b/raw" "$b"
bash "$D/scripts/control.sh" "$b/raw" "$b"
python3 "$D/scripts/timing.py" "$b" "$b/raw"
python3 "$D/scripts/pmu.py" "$b" "$b/raw"
```

## Publication record

All 52 original entries were verified before publication. The methodology, table generator and Chinese table changed for bilingual publication. Their [previous digests](pre_release_documents.sha256) are historical. The [original manifest](original.sha256) still checks the other 49 entries. The [release manifest](release.sha256) checks public raw records. Only the host name in the retest uname line was replaced with `<host>`. The original is stored outside the repository. Its SHA-256 was `2b04dcc7b8b4e46be3a2300d1d539bc74816381e90f3bae2aeede1cd6bdfcab7` and the public copy has `3f135b905f87c0e730ad2c7c7dfbcb70a51d7cbea10e07789f3d5eca4a32dd29`.

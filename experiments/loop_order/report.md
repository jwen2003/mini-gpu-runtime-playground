[English](report.md) | [简体中文](report_zh-CN.md)

# CPU GEMM Loop Order Investigation: Data Reuse, Vectorization, and Cache Behavior

[Protocol and reproduction](methodology.md) · [Environment](environment.txt) · [Samples](raw/) · [Complete tables](summary/tables.md) · [Statistics](summary/) · [Compiler evidence](assembly/)

## Research questions and implementations

How much does the inner loop explain? Can a simple reuse model predict which outer loop wins when the inner loop is identical? Does changing shape at fixed arithmetic work yield a stable crossover?

All shapes use M×N×K. Each kernel computes row-major FP32 C = AB with increasing k for each output. [ijk](../../src/cpu/ijk.cpp) and jik accumulate a local dot product. [ikj](../../src/cpu/ikj.cpp) and kij hoist A and update contiguous columns. jki and kji hoist B and walk rows. The four direct-update kernels clear C first. The [four additional orders](../../src/cpu/loop_orders.cpp) introduce no manual SIMD, blocking, packing, transposition, unrolling or parallelism.

## Experimental methodology

The main build used a Ryzen 7 7730U, WSL2 Ubuntu 26.04, GCC 15.2.0, logical CPU 4, C++17 Release and `-O3 -DNDEBUG -fno-fast-math -ffp-contract=off`. Frequency was not locked. Compare paired observations within a stage. Absolute times drift across runs.

The 4,656 original timing samples include zero-fill and compiler controls. Two independent process batches per shape used balanced, shuffled orders and the same seeded inputs. Timings include required clearing. The [protocol](methodology.md) details pilot-based repetition, preallocation and correctness checks. A stable winner needs at least a 1.05× median advantage and 80% wins in each batch. [Complete tables](summary/tables.md) give median times, P10–P90, throughput, working sets, batch ratios and wins.

## Numerical correctness

Each build produced 186 checks across six orders, 26 random shapes and five cancellation probes. All matched strict ikj bitwise. Random cases had zero tolerance failures against the double-accumulating reference. Maximum absolute error was 7.51019e−6, maximum relative error 0.0260177 and maximum ULP distance 368932. Relative and ULP errors can grow near zero. The existing combined tolerance was unchanged.

Alternating cancellation gave zero in both precisions. The four remaining probes produced sequential FP32 / reference results of 1/2048, 2/4, 2/2048 and 3/6. Each produced one expected tolerance failure per order, retained in the [numerical records](raw/numerics.csv).

## Six-way loop order comparison

![Square GEMM throughput](plots/square.svg)

Both j-inner orders ranked first or second by median throughput at every square size from 16³ to 1024³. The i-inner pair beat the k-inner pair at 64³, with the reverse at 128³. Even with identical inner loops, ikj met the stability criterion against kij at 255³, 257³ and 1024³, but missed it at 256³.

At 1024³, ikj delivered 18.540 GFLOP/s, ijk 0.428 and kij 16.939. The 43.33× ratio compares ikj only with this run's scalar-source ijk baseline, using unrounded times. ijk beat jik in all 8 paired rounds. Slow orders had only 4 observations per batch. For example, jki batch medians were 18.03 and 12.67 seconds. See [sample counts](summary/square.csv) and [paired decisions](summary/square_pairs.csv).

![Varying N with M and K fixed](plots/fixed.svg)

At M=K=256 and N=255, 256, 257, ijk achieved 2.76, 1.43, 2.75 GFLOP/s and jik 2.76, 1.41, 2.71. The corresponding figures were 1.29, 0.42, 1.29 for jki and 1.34, 0.44, 1.35 for kji. All four also dipped in the square sweep. At the center, ikj and kij instead reached 23.16 and 20.76 GFLOP/s. Changing only N varies B and C row strides while preserving A's stride, so the depth of the trough differs from the square sweep.

## Data reuse model and frozen predictions

The pre-experiment model assumes row-major FP32 at 4 bytes per element and simplified cache residency and reuse. The following estimates cover dominant terms only. They are neither full DRAM traffic estimates nor measured counts.

- **A, 1024×1024×1024.** Repeated scans of B by ikj imply 4 GiB. Repeated reads and writes of C by kij imply 8 GiB. Prediction: ikj.
- **B, 4×256×4096.** All of C occupies 4 KiB and a B row occupies 1 KiB. Estimated B reads are 16 MiB for ikj and 4 MiB for kij. Prediction: kij.
- **C, 4096×256×4.** B occupies 4 KiB. Estimated C reads and writes total 8 MiB for ikj and 32 MiB for kij. Prediction: ikj.

![Predicted winners and measured throughput](plots/model.svg)

Only [independent model samples](raw/model.csv) enter the following table. Times are milliseconds. Ratios divide ikj time by kij time within a round, so values above 1 favor kij. See [full batch statistics](summary/model_comparison.csv).

| Case | Prediction | ikj | kij | Paired median [P10, P90] | Batch medians | Outcome |
|---|---|---:|---:|---|---|---|
| A | ikj | 130.672 | 136.484 | 0.953 [0.897, 1.007] | 0.946 / 0.955 | Direction agrees, below stability threshold |
| B | kij | 0.434 | 0.438 | 0.986 [0.903, 1.202] | 0.980 / 0.989 | Both batches point the other way |
| C | ikj | 0.544 | 0.518 | 1.026 [0.928, 1.430] | 1.124 / 1.008 | Both batches point the other way |

The first-stage 1024³ medians in orders.csv were 115.827 / 126.774 ms, or 18.540 / 16.939 GFLOP/s. The second-stage pair in model.csv yielded 16.434 / 15.734 GFLOP/s. Although ikj was stable in the first stage, it won 27/32 pairs in A, including only 12/16 in batch one. Batch two missed the 1.05× threshold. None of the three predictions met the full criterion.

An [auxiliary six-way run](summary/vector_pairs.csv) favored kij in B with a paired median of 1.057, but only half the second batch went to kij. C changed direction between batches. The interleaved competitors differed, so these observations remain separate.

## Fixed-FLOP shape sweep

![Paired ratios and percentile intervals](plots/scan.svg)

At N=256 and M×K=16384, all [nine shapes](summary/scan_comparison.csv) perform 8,388,608 FLOPs. The paired median crossed 1 between M values 1–4, 4–16, 32–64 and 1024–4096. The ratio of separate medians crossed only at 16–32, 32–64 and 1024–4096. Every paired P10–P90 interval included 1. No stable dispatch threshold emerged, so the sweep stopped without refinement.

- At M=1 the i loop has one iteration. Median times were 1.309 / 1.331 ms and batch ratios reversed from 0.968 to 1.112. Both were much slower than at M=4. B occupies 16 MiB, equal to the reported shared L3 capacity. Capacity alone cannot guarantee residency.
- A stays at 64 KiB. From M=4 to 128, B shrinks from 4 MiB to 128 KiB and C grows from 4 KiB to 128 KiB. Most medians fall in 0.40–0.44 ms. Equal B and C sizes did not define a reliable crossover. At M=256 and 1024 both batches favored ikj by median but at least one missed the win-rate threshold.
- At M=4096 and K=4, clearing 4 MiB separately took 66.3 µs, about 11%–12% of either complete call. Clearing can affect subsequent cache state, so subtraction cannot isolate computation.

## Compiler vectorization and generated assembly

Pointer strides and back edges in [ijk](assembly/ijk.asm), [ikj](assembly/ikj.asm) and [the other orders](assembly/loop_orders.asm) match the source loops. With [GCC diagnostics](assembly/) and separately with `-fno-loop-interchange`, all three translation units reproduced the original .text bytes. No effective hot-loop interchange was found. The four new orders call a shared validation helper while the original functions validate inline. That small fixed cost is included.

| Inner loop | Object offsets and operations | Implication |
|---|---|---|
| k | ijk 118–138, jik 19a–1ba. Collect strided B, multiply by contiguous A with mulps, shuffle and issue four ordered addss operations, then scalar tails | Four products at a time with a dependent horizontal reduction and one final output store |
| j | ikj 140–152, kij 420–42f. Broadcast A with shufps, load contiguous B and C, use mulps and addps, store with movups | Advance 16 bytes across four independent outputs. Address-distance guards, scalar fallback and two- or one-element tails |
| i | jki 620–63e, kji 720–73e. Keep B scalar and advance A and C by 4K and 4N bytes | Scalar mulss, addss and store. GCC rejected strided vectorization. The middle loop advances B by a row for jki and one element for kji |

There was no FMA, multi-vector main-loop unrolling or reassociated reduction tree. At 256³, disabling loop and basic-block vectorization reduced ikj from 23.159 to 6.136 GFLOP/s and kij from 20.762 to 5.529. The other orders changed less. Alias checks, tails, scheduling and independent sampling also vary. This comparison cannot assign the full difference to SIMD.

## Hardware performance counters

[Raw counters](raw/perf.txt) and [per-call counts](summary/perf.csv) were collected separately from timing. The table reports millions of `L1-dcache-load-misses:u` events per call at M=K=256. On this Ryzen 7 7730U under WSL2, the alias counts selected data-side L2 requests, including reads with hardware and software prefetch, store-related requests and requests to obtain writable cache-line state. It cannot measure a retired-load miss rate.

| N | ijk | jik | ikj | kij | jki | kji |
|---:|---:|---:|---:|---:|---:|---:|
| 255 | 1.41 | 1.28 | 1.06 | 1.12 | 20.36 | 21.03 |
| 256 | 17.35 | 18.39 | 1.06 | 1.13 | 53.70 | 53.01 |
| 257 | 1.68 | 1.23 | 1.06 | 1.15 | 20.58 | 21.30 |

The 32 KiB L1D has 64 sets, 8 ways and 64-byte lines. A simple index model steps by 16 sets at a 1024-byte stride and visits just 4 sets. The k-inner orders traverse B columns. The i-inner orders traverse C columns while A also has a fixed 1024-byte stride. The four troughs coincide with higher request and cycle counts at similar instruction counts. This supports a cache-set conflict hypothesis without identifying unique conflict misses or the responsible matrix. The dTLB alias has no common peak across all four. For kji it was higher at N=255 than 256. Generic cache-misses cannot establish L1D misses.

In A, ikj / kij took about 378 / 409 million cycles with about 42,200 / 1,384,400 dTLB-load-misses events. In B, kij reduced selected requests from 264,800 to 70,200 while instructions rose from 8.68 to 8.85 million and cycles from 1.37 to 1.45 million. In C, ikj reduced requests from 335,900 to 134,400 while cycles rose from 1.74 to 1.84 million. Neither rectangular case showed a stable latency advantage. Lower cache levels may supply the 4 MiB arrays. Write allocation, store throughput, concurrent misses and loop control are outside the model. DRAM bytes were not measured.

## Conclusions, limitations and open questions

The j-inner loops combine contiguous accesses with independent arithmetic. The model predicts some changes in locality but cannot reliably rank the two j-inner orders. Results cover one machine, one thread and this compiler configuration. No kernel or threshold was added to production dispatch.

1. Can independent physical row strides isolate the contributions of the two strided streams at fixed logical dimensions?
2. Does the 1024³ kij translation-event difference persist with controlled pages, alignment, frequency and virtualization? How much of the cycle gap can it explain?
3. Which store, fill or stall events explain the rectangular results if initial residency is controlled?

## Measurement audit

The [independent audit](audit/audit_report.md) checked all 4,656 original samples and kept 192 isolated timing observations separate. The two 1024³ experiments ran in different processes with different interleaved competitors. Within each stage, times and throughput agree. Unexplained drift limits cross-stage comparisons.

The [event semantics audit](audit/pmu_event_semantics.md) documents the mapping and 54 simultaneous decompositions with zero integer residual. Changing loop order reduced selected data-side L2 request counts by about 73.5% in B and 60.0% in C. Neither reduction yielded a stable latency advantage. Host filtering, speculation, replay and the prefetch share remain unresolved. The mapping is platform-specific. The [historical snapshot](audit/report_before.txt) preserves the superseded interpretation for provenance only.

## Reproduction

Run `bash experiments/loop_order/scripts/run.sh /tmp/loop-order-new` from the repository root with a new destination. The [protocol](methodology.md) also describes offline regeneration and both Release test configurations.

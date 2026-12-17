[English](methodology.md) | [简体中文](methodology_zh-CN.md)

# Measurement protocol for six GEMM loop orders

## Reproduction

Run from the repository root on Linux with access to logical CPU 4, GCC, CMake, Ninja, GNU binutils, Python 3.11 or later and optionally perf. The runner creates fresh builds and requires a new output directory. Keep new samples separate from the archive.

```bash
E=experiments/loop_order
bash "$E/scripts/run.sh" /tmp/loop-order-new

# Offline alternative. Regenerate the tables and plots in a scratch directory.
out=$(mktemp -d)
cp -r "$E/raw" "$out/"
mkdir "$out/summary" "$out/plots"
for step in analyze plots tables counters; do
  python3 "$E/scripts/$step.py" "$out"
done
diff -r "$E/summary" "$out/summary"
diff -r "$E/plots" "$out/plots"

# Full project regression in independent Release builds
for sse in OFF ON; do
  b=$(mktemp -d)
  cmake -S . -B "$b" -G Ninja -DCMAKE_BUILD_TYPE=Release -DMINI_GPU_BUILD_DISPATCH_SSE="$sse"
  cmake --build "$b"
  ctest --test-dir "$b" --output-on-failure
done
```

For one process, run `taskset -c 4 BUILD/loop_order_benchmark M N K MODE BATCH`. Use batch 1 or 2. Mode `all` calls all six functions and `pair` selects ikj and kij. Both include a separate contiguous zero-fill control. The benchmark bypasses runtime dispatch. The default target architecture uses strict FP32 with fast math and contraction disabled. The [environment record](environment.txt) identifies the base commit before the experimental changes.

## Correctness

The [tests](../../tests/loop_order_test.cpp) cover empty dimensions, missing pointers, overwriting nonzero output and preserving both inputs. For 26 signed random shapes, the reference accumulates in double and rounds to FP32. The tolerance is `1e-4 + 1e-3 × |reference|`. Five cancellation probes check sequential FP32 results and expected tolerance failures separately. Every order must match strict ikj bit for bit in both the [main](raw/numerics.csv) and [non-vectorized](raw/numerics_scalar.csv) builds.

Each timing process resets mt19937 to seed 20260825 and generates A then B in [−0.25, 0.25]. It computes strict ikj separately and compares all of C bitwise after each timed batch, outside the timer. The correctness suite evaluates error against the double reference independently.

## Sampling and interpretation

- Each shape and batch uses a separate process pinned to logical CPU 4. All orders reuse preallocated input and output buffers. A steady clock brackets the call loop, including any required output initialization. The harness calls separately compiled kernels through function pointers without link-time optimization. Allocation, input generation, warmup, checking and reporting are outside the interval.
- One pilot call records `pilot_ns`. Pilots below 50 ms trigger four additional warmup batches. Each sample measures `max(1, min(65536, floor(500000 / pilot_ns)))` calls. Divide elapsed nanoseconds by that count. Batch sizes may differ across orders. Pilot values are separate and all timed samples are retained.
- ikj and kij each run 16 rounds per process. For other orders, a pilot over 100 ms reduces this to 8 rounds and one over 1 second to 4. This limits the cost of slow strided kernels. Only common rounds are paired. A stream seeded with 4100 + batch number shuffles odd rounds. Even rounds reverse the preceding permutation. Zero-fill participates in this ordering. Its standalone cost cannot be subtracted from kernel time.
- The [six-way run](raw/orders.csv) shares its 256³ samples between the [square](summary/square.csv) and [fixed M and K](summary/fixed.csv) views. [Model validation](raw/model.csv) and the [shape sweep](raw/scan.csv) remeasure common shapes independently. For the [vectorization-disabled build](raw/scalar.csv), square comparisons use the six-way run and rectangles use [additional default-build samples](raw/vector.csv). The builds were measured separately. Their difference does not isolate SIMD.
- Summaries use the median and linearly interpolated P10 and P90 of per-call times. GFLOP/s is 2MNK divided by median nanoseconds. `vs_ijk` and `vs_ikj` divide baseline median time by candidate median time. Pair-only runs leave the absent ijk comparison blank. Zero-fill has no floating-point throughput.
- Pair tables divide base time by candidate time within each batch and round. Above 1 favors the candidate. `consistent` requires both batch medians on the same side of 1. The dispatch study's `stable` criterion requires the same winner with at least a 1.05× median advantage and at least 80% wins in each batch. Other results are unclear. Short runs give limited evidence. Percentile intervals describe variability rather than confidence bounds.
- The [analysis script](scripts/analyze.py) reuses the project decision rule and CSV writer. It checks shapes, batches, unique samples, call counts, round counts, positive times and reversal. The standard-library SVG generator spaces the first three plots by test case. The fourth uses a log base 2 horizontal axis.

## Compiler and counter controls

[Compiler inspection](scripts/compiler.py) reads the compilation database and disassembles the actual objects with objdump. Recompilation with GCC vectorization diagnostics and interchange dumps, plus a separate `-fno-loop-interchange` control, tests byte identity of .text. The scalar build adds only `-fno-tree-loop-vectorize -fno-tree-slp-vectorize` to the optimization settings.

The first delayed-start attempt using prctl returned [not counted](raw/perf_initial.txt). Those entries were excluded. Only the dedicated counter control mechanism changed. Main timing samples were retained and kernel object identity was checked in a clean build.

The [final script](scripts/perf.sh) runs each pair of user-mode events in a separate process with perf stat initially disabled. After warmup and checking, the harness requests enable over a FIFO, waits for acknowledgement, runs the batch and requests disable before checking the result. A small amount of control, clock and loop overhead remains. One and eight 256³ ikj calls gave about 34.75 million and 278.03 million instructions, respectively.

Each fixed-M,K window contains 8 calls. Case A uses 3 and B and C use 32 each. All eight events returned counts with 100% displayed running time. Each pair has one window. Separate processes cannot supply an exact simultaneous decomposition. WSL2 event mapping limits interpretation, and these counters do not measure memory bus traffic.

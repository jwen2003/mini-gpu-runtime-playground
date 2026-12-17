# mini-gpu-runtime-playground

[English](README.md) | [简体中文](README_zh-CN.md)

This project uses row-major FP32 matrix multiplication to study memory access, compiler optimization, numerical policy and runtime overhead.

## Implementations

- **CPU kernels** include a double-accumulating reference, six strict FP32 loop orders (`ijk`, `jik`, `ikj`, `kij`, `jki`, `kji`), transposed B, cache blocking with independent tile sizes, register blocking, SSE microkernels and isolated fast-math comparisons.
- **Runtime** support includes validation, dispatch diagnostics and a synchronous Executor. Shape exploration and holdout tests evaluated a strict SSE 4×16 candidate and fallback behavior. Production still uses strict `ikj`.
- **Device simulation** integrates Systolic DMA through a separate integer batch API with cycle-driven and asynchronous worker modes. `submit` returns after device acceptance and a successful `wait` publishes outputs. Overlap measurements cover host work and Verilator simulation. CUDA remains unimplemented.

## Build and run

Requires CMake 3.20+, C++17, and GCC/Clang for the optional experiment. `loop_order_benchmark` takes M N K, mode and batch number. The single-order `cpu_benchmark` examples select the kernel and N with M=K=256. End-to-end timing includes transpose and compute with preallocated buffers. Counter mode excludes reference and verification, but process-level counters still include setup.

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
ctest --test-dir build --output-on-failure
./build/loop_order_benchmark 256 256 256 all 1
./build/cpu_benchmark ijk 256
./build/cpu_benchmark ikj 256
./build/cpu_benchmark blocked-sweep 256 256 256
./build/cpu_benchmark transposed-kernel 256
./build/cpu_benchmark transpose-only 256
./build/cpu_benchmark transposed-e2e 256
./build/cpu_benchmark transposed-kernel 256 --counter 100
cmake -S . -B build-numerics -DCMAKE_BUILD_TYPE=Release -DMINI_GPU_BUILD_FAST_MATH_EXPERIMENT=ON
cmake --build build-numerics -j
./build-numerics/numerics_test
```

## Key results and numerical policy

Release measurements on Ryzen 7 7730U under WSL2 with GCC 15.2 show a trough at N=256 consistent with cache-set conflicts. Transposing B removes the trough, while strict dot products retain a horizontal reduction dependency. Assembly and vectorization controls help explain the inner-loop differences. The fixed-FLOP sweep established no stable shape threshold. A hardware counter audit identified `L1-dcache-load-misses` as a composite of selected data-side L2 requests on this machine.

The native fast-math mechanism experiment used `-march=native -ffast-math`; its performance is machine-specific. The isolated numerical build applies `-O3 -march=native -ffast-math` only to `transposed_b_fast.cpp`, preserving the strict reference and comparison tool. Never add global fast-math flags for numerical validation.

Random, positive, and dynamic-range cases report absolute error, relative error, and ULP distance. The lane-sensitive sequence `[1e10, -1e10, 1, 1, 1e10, -1e10, 1, 1]` produced strict reference 4 versus fast 0; repeated to K=4096, 2048 versus 0. These are observed compiler/platform results. `numerics_test` is a reporting tool: exit success does not assert strict tolerance compliance.

Fast-math is experimental and disabled by default. Fast kernels require an explicit numerical policy allowing reassociation; matrix size alone cannot authorize a fast kernel.

In the CPU blocking experiments, cache blocking alone gave no stable gain. For the 1024 square case, strict register blocking (4×16 microtile, 128³ outer tile) ran in 88.315 ms, **1.466×** versus original strict `ikj` (129.510 ms) and **1.541×** versus strict cache blocking (136.114 ms). Fast-math gave no stable additional gain for the same microkernel.

The strict SSE microtile search compared three 12-accumulator shapes to see whether reducing register spills could improve kernel time. The tested grid supports retaining 4×16. The result covers Ryzen 7 7730U, GCC 15.2.0 under WSL2, and 128³ outer tiles.

## Documentation

Detailed evidence, options, timing boundaries, and limitations are available in English and Chinese:

- [Design](docs/design_intent_en.md)
- [Benchmark methodology](docs/benchmark_methodology_en.md)
- [CPU memory access](docs/cpu_memory_access_analysis_en.md)
- [Numerical semantics](docs/numerical_semantics_analysis_en.md)
- [CPU cache blocking experiment](docs/blocked_ikj_en.md)
- [Register blocking and fast-math experiment](docs/register_fastmath_en.md)
- [Strict SSE microtile search](experiments/blocked_ikj/ryzen7730u/microtile_search/report_en.md)

### CPU GEMM loop order investigation

- [Loop order investigation](experiments/loop_order/report.md)
- [Benchmark methodology and reproduction](experiments/loop_order/methodology.md)
- [Complete result tables](experiments/loop_order/summary/tables.md)
- [Timing and PMU audit](experiments/loop_order/audit/audit_report.md)
- [PMU event semantics](experiments/loop_order/audit/pmu_event_semantics.md)

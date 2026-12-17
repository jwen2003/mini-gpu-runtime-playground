# mini-gpu-runtime-playground

[English](README.md) | [简体中文](README_zh-CN.md)

这个项目用行主序 FP32 矩阵乘法研究内存访问、编译器优化、数值策略和运行时开销。

## 已实现内容

- **CPU 内核**涵盖双精度累加参考、六种严格 FP32 循环顺序（`ijk`、`jik`、`ikj`、`kij`、`jki`、`kji`）、转置 B、独立块尺寸的缓存分块、寄存器分块、SSE 微内核及隔离的快速数学对照。
- **运行时**提供参数校验、分派诊断和同步执行器。形状探索和留出验证比较了严格 SSE 4×16 候选与回退路径。生产入口仍使用严格 `ikj`。
- **设备仿真**通过独立的整数批次接口接入 Systolic DMA，支持按周期推进和异步工作线程。设备接受后 `submit` 返回，成功的 `wait` 发布输出。已测量主机工作与 Verilator 仿真的重叠。尚未实现 CUDA。

## 构建与运行

需要 CMake 3.20+、C++17；可选实验要求 GCC/Clang。`loop_order_benchmark` 接受 M、N、K、模式和批号。`cpu_benchmark` 单内核示例选择实现和 N，固定 M=K=256。端到端计时包含预分配缓冲区上的转置与计算。counter 模式排除 reference 和正确性验证，但进程级计数仍包含初始化。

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

## 关键结果与数值策略

Ryzen 7 7730U、WSL2、GCC 15.2 的 Release 实验在 N=256 看到与缓存组冲突一致的低谷。转置 B 消除了特殊低谷，严格点积仍受水平归约依赖限制。汇编和向量化对照解释了不同内层的差异。固定运算量扫描未建立稳定的形状阈值。硬件计数审计表明，本机 `L1-dcache-load-misses` 统计一组选定的数据侧 L2 请求。

native fast-math 机制实验使用 `-march=native -ffast-math`，性能数值仅适用于对应机器。隔离数值构建仅对 `transposed_b_fast.cpp` 使用 `-O3 -march=native -ffast-math`，reference 和比较程序保持严格编译。数值验证不得添加全局 fast-math 选项。

随机、全正、动态范围输入报告绝对误差、相对误差和 ULP distance。lane-sensitive 序列 `[1e10, -1e10, 1, 1, 1e10, -1e10, 1, 1]` 已观察到 strict reference 为 4、fast 为 0；重复至 K=4096 时分别为 2048 和 0。这些是特定编译器和平台上的观察。`numerics_test` 是报告工具，退出成功不代表符合 strict 容差。

fast-math 默认关闭，仅供实验。快速内核必须由显式 numerical policy 允许重结合，不能仅凭矩阵尺寸自动选择 fast kernel。

CPU 分块实验中，单独缓存分块没有稳定收益。1024 方阵的严格寄存器分块（4×16 微块、128³ 外层块）耗时 88.315 毫秒，相对原始严格 `ikj`（129.510 毫秒）为 **1.466×**，相对严格缓存分块（136.114 毫秒）为 **1.541×**。同一微内核启用快速数学后未显示稳定的额外收益。

严格 SSE 微块搜索比较了三种 12 累加器形状，检验减少寄存器溢出能否缩短内核耗时。所测网格支持保留 4×16。结论限于 Ryzen 7 7730U、WSL2 下的 GCC 15.2.0 和 128³ 外层块。

## 文档索引

详细数据、编译选项、计时边界和局限保留于中文分析文档：

- [设计](docs/design_intent_zh-CN.md)
- [测量方法](docs/benchmark_methodology_zh-CN.md)
- [CPU 内存访问分析](docs/cpu_memory_access_analysis_zh-CN.md)
- [数值语义](docs/numerical_semantics_analysis_zh-CN.md)
- [CPU 缓存分块实验](docs/blocked_ikj_zh-CN.md)
- [寄存器分块与快速数学编译实验](docs/register_fastmath_zh-CN.md)
- [严格 SSE 微块形状探索](experiments/blocked_ikj/ryzen7730u/microtile_search/report_zh-CN.md)

### CPU GEMM 循环顺序研究

- [循环顺序实验报告](experiments/loop_order/report_zh-CN.md)
- [实验方法与复现](experiments/loop_order/methodology_zh-CN.md)
- [完整结果表](experiments/loop_order/summary/tables_zh-CN.md)
- [计时与 PMU 审计](experiments/loop_order/audit/audit_report_zh-CN.md)
- [PMU 事件语义](experiments/loop_order/audit/pmu_event_semantics_zh-CN.md)

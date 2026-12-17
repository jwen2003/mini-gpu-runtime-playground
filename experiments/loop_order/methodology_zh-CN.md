[English](methodology.md) | [简体中文](methodology_zh-CN.md)

# 六种循环顺序的测量协议

## 复现

从仓库根目录执行。需要 Linux、允许绑定逻辑 CPU 4、GCC、CMake、Ninja、GNU binutils、Python 3.11 以上和可选的 perf。脚本使用新构建目录，输出目录必须不存在。不要用归档目录作新采样目的地。

```bash
E=experiments/loop_order
bash "$E/scripts/run.sh" /tmp/loop-order-new
# 在临时目录离线复算并核对归档
out=$(mktemp -d)
cp -r "$E/raw" "$out/"
mkdir "$out/summary" "$out/plots"
for step in analyze plots tables counters; do
  python3 "$E/scripts/$step.py" "$out"
done
diff -r "$E/summary" "$out/summary"
diff -r "$E/plots" "$out/plots"

# 完整工程回归，每种配置使用独立的新目录
for sse in OFF ON; do
  b=$(mktemp -d)
  cmake -S . -B "$b" -G Ninja -DCMAKE_BUILD_TYPE=Release -DMINI_GPU_BUILD_DISPATCH_SSE="$sse"
  cmake --build "$b"
  ctest --test-dir "$b" --output-on-failure
done
```

形状统一按 M×N×K。单个进程用法为 `taskset -c 4 BUILD/loop_order_benchmark M N K all|pair 批号`。批号取 1、2。`all` 调用六个普通函数，`pair` 只调用 ikj、kij。两者都独立测量连续清零。使用默认目标架构，关闭快速数学和乘加收缩。未改变调度规则。实验是工作树在 [环境记录](environment.txt) 所列提交上的增量。

## 正确性

[测试](../../tests/loop_order_test.cpp) 检查空维度、缺失指针、覆盖非零输出、输入保持不变。26 组有正有负的随机矩阵使用项目的双精度累加参考，最终舍入为 FP32。容差为 1e-4 + 1e-3 × |参考值|。五个抵消样例单独检查顺序 FP32 应有的结果和容差失败数。所有输出必须和严格 ikj 逐位一致。详见[主构建](raw/numerics.csv)及[禁用自动向量化构建](raw/numerics_scalar.csv)。性能进程用同一生成函数，每次从种子 20260825 开始，以 mt19937 在 [−0.25, 0.25] 依次生成 A、B。独立计算严格 ikj 结果，每个计时批结束在计时外逐位核对整个 C。这里的基准用于验证循环改写，双精度误差由正确性套件单独评估。

## 采样与判读

- 每种形状每批启动独立进程，固定逻辑 CPU 4，预分配相同的 A、B 和输出区。只对函数调用循环使用 steady_clock，包含内核必要的清零。函数位于独立翻译单元，经过函数指针调用，未启用链接时优化。计时外进行输入生成、预热、结果比较与输出。
- 每种实现先运行一次，记录 pilot_ns。预跑小于 50 ms 的再预热四个计时批。每个计时批调用 max(1, min(65536, floor(500000 / pilot_ns))) 次，按实测总纳秒除以调用次数。快速实现和慢实现可使用不同批量。预跑与正式样本分列，保留全部正式样本。
- 每批 ikj、kij 各 16 轮。其他配置单次预跑超过 100 ms 减到 8 轮，超过 1 秒减到 4 轮，控制慢速跨行访问的运行时间。缩减后仅以前几轮共同样本做配对。奇数轮用种子 4100 + 批号初始化的随机流洗牌，偶数轮反序。比较相同批号、轮号的调用均值。清零对照也参加排序，独立测量不能直接从总耗时扣除。
- [第一阶段](raw/orders.csv)分别汇总[方阵](summary/square.csv)与[固定 M、K](summary/fixed.csv)，共用 256³。[第二阶段](raw/model.csv)和[第三阶段](raw/scan.csv)独立重测重合形状，不混合样本。[禁用自动向量化](raw/scalar.csv)的方阵对照取第一阶段，矩形另用[六种顺序的常规构建](raw/vector.csv)。两构建未交错，不把差值当成 SIMD 的独立贡献。
- 每组汇总按所有单次均值计算中位数、线性插值 P10、P90 和 2MNK / 中位纳秒。vs_ijk、vs_ikj 为基准中位时间除以当前中位时间。只有 ikj、kij 的实验不跨实验借用 ijk。清零无浮点吞吐率。配对表以 base / candidate 的逐轮时间比统计，超过 1 表示后者快。两批中位方向相同记为 consistent，沿用分派实验的判据，两批均有至少 1.05 倍优势且各胜至少 80% 才记为 stable，否则为 unclear。小样本的方向证据有限。分位区间描述波动，不代表置信区间。
- [分析程序](scripts/analyze.py)复用仓库统计判据和 CSV 写入工具，检查形状、批次、样本唯一性、调用次数、轮数、正耗时及反序配对。图使用标准库生成 SVG，前三图按测试点等距排列，第四图横坐标为以 2 为底的对数。

## 辅助证据

- [编译检查](scripts/compiler.py)读取主构建编译数据库，用 objdump 保存实际目标文件的反汇编。用相同参数另取 GCC 向量化成功、失败和循环交换记录，比较提取的 .text 段。禁用向量化的独立构建只额外关闭树级循环向量化和基本块向量化（`-fno-tree-loop-vectorize -fno-tree-slp-vectorize`）。
- 首次使用延迟启动和进程自身的 prctl 未能启动 perf 事件，返回 [not counted](raw/perf_initial.txt)，没有当作零值。之后只调整独立计数模式的控制方式，主计时数据未重采。干净构建复核了六种内核目标文件与采样版本相同。
- [最终计数脚本](scripts/perf.sh)按用户态事件两两分进程运行，perf stat 初始禁用。预热及结果核对后通过命名管道开启，收到确认才运行调用批，结束即请求关闭，确认后检查结果。仍含控制边界、计时器和调用循环的少量开销。256³ 的 ikj 一次和八次调用分别约 3475 万和 27803 万条指令，按调用归一后一致。
- 固定行数和归约长度的每组调用 8 次，模型 A 调用 3 次，B、C 各 32 次。八项事件均有有效计数，报告运行占比均为 100%，未见复用折算。各事件对只有一个计数批，分进程计数不能当成同一时刻的精确分解。WSL2 映射及事件定义可能影响绝对值；不把虚拟化环境下的计数当作内存总线实测值。

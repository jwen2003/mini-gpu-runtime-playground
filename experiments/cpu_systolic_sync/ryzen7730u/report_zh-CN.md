# CPU / Systolic 同步延迟对照

固定 A 为 2×17、B 为 17×2，输出为 2×2。阵列使用 Burst L16。CPU 是 Ryzen 7 7730U / WSL，GCC 15.2.0 Release，绑定逻辑 CPU 4。同步 `Executor::execute()` 走 CPU strict ikj，预热后按 8,192 次调用一批采集 42 个样本。缓冲区和描述符预先准备，输入生成、正确性比较和进程启动均在计时区间之外。中位数 **85.07 ns/次**，P10–P90 为 **83.66–87.30 ns/次**。

两边使用相同的 signed INT8 数值。A、B 扁平元素分别为 `(i*7)%251-125` 和 `(i*13)%253-126`。所有乘积与累加中间值都可由 FP32 精确表示，且部分和在 INT18 有符号范围内。CPU 的 C 为 `[38284, 23035, -6579, 4471]`，逐元素等于整数 golden。Verilator harness 独立检查两种传输模式的四个 C 元素，并检查两模式完全一致。这一数值对照限于本用例。

| 阵列阶段（打包 / 未打包） | 模型估算 cycles | Verilator 观测 cycles | 假设 400 MHz 换算 ns |
|---|---:|---:|---:|
| 装载含 READY | 24 / 82 | 24 / 82 | 60 / 205 |
| 裸 Core RUN | 19 / 19 | 19 / 19 | 47.5 / 47.5 |
| 首次输入请求前到主机取完 C | 57 / 115 | 57 / 115 | 142.5 / 287.5 |
| ACK 单段 | 校准值 | 3 / 3 | 7.5 / 7.5 |
| 含 ACK | 60 / 118 | 60 / 118 | 150 / 295 |

400 MHz 是本次显式传入的换算假设。原始周期独立保存。CPU 时间来自计时器，阵列时间来自周期换算。

装载由 Systolic 的 `packed_load_model.py::predict()` 和 `burst_load_model.py::predict()` 分别给出。未打包使用每事务 2 个非数据周期、主从 gap 均为 0，与此 RTL 入口的连续 W、立即响应及一次 READY 查询匹配。裸 Core 用 `K + 2N - 2`。修正后的时间线中，`device_start` 是 Wrapper 发出 `core_start` 的边沿，Core 在下一边沿采纳，`core_done` 对应末次 MAC。主机完成点为 `last_c_response`，可重复任务结束点为 `ack_complete`。

端到端估算由装载、START 事务 3、DONE 轮询 22、C 读回 8 相加，后三项来自同配置 RTL 校准。ACK 3 同样来自轨迹。Core RUN 与轮询有重叠，单列用于校核，端到端估算中不再加一次。端到端估算的吻合只校验这些阶段与观测边界能闭合，独立的解析校验覆盖装载和 Core RUN。复现使用当前修正过的 RTL harness，在隔离目录生成的两份 CSV 与归档逐字节一致。

Mini GPU HEAD 为 `fe9e89368c481ed953c610d2957a4b476d6b3ed5`，含本地 V0.3a/V0.3b。Systolic HEAD 为 `d33b93e8c7dea75500fabc9bc19d38d58228d62b`。修正后的 benchmark 与 `timeline.csv` 位于 Systolic 未提交工作树。环境记录保存分支和相关依赖的状态、路径及 SHA-256、CPU 配置与编译命令。归档的前置补丁包含 harness 和归档时间线的事件更名。可在隔离副本中从指定提交复现。 [前置补丁](core_done_timeline.patch)

从 Mini GPU 仓库根目录复现，输出路径应尚不存在。

```bash
artifacts="$PWD/experiments/cpu_systolic_sync/ryzen7730u"
isolated=$(mktemp -d)
git clone --no-checkout /mnt/c/Projects/systolic-array "$isolated/systolic"
git -C "$isolated/systolic" checkout --detach d33b93e8c7dea75500fabc9bc19d38d58228d62b
git -C "$isolated/systolic" apply --check "$artifacts/core_done_timeline.patch"
git -C "$isolated/systolic" apply "$artifacts/core_done_timeline.patch"
python3 benchmarks/run_cpu_systolic_sync.py \
  --systolic-root "$isolated/systolic" \
  --array-mhz 400 --cpu 4 --rerun-rtl \
  --output /tmp/cpu-systolic-sync-replay
```

[环境与来源](environment.json) · [CPU 样本](cpu_samples.csv) · [CPU 正确性](cpu_correctness.log) · [阶段对照](comparison.csv) · [新跑时间线](fresh_timeline.csv) · [Verilator 日志](verilator_run.log)

## A/B 已 READY 时的服务延迟

在同一 `N=2,K=17`、Burst L16 Verilator 构建中，默认轮确认 READY 后立即发起 START。第二轮先等待 8 个总线空闲周期。服务计时起点 `ready_request` 是等待结束、发起 START 事务前的周期数。两轮使用同一个可执行文件，打包和未打包均通过整数 golden C。

| 运行 | 模式 | READY 确认 | START 请求前 | 最后 C 响应 | ACK 完成 | 请求到 C | 请求到 ACK |
|---|---|---:|---:|---:|---:|---:|---:|
| 默认 | 打包 | 152 | 152 | 185 | 188 | 33 | 36 |
| 默认 | 未打包 | 86 | 86 | 119 | 122 | 33 | 36 |
| 等待 8 周期 | 打包 | 160 | 168 | 201 | 204 | 33 | 36 |
| 等待 8 周期 | 未打包 | 86 | 94 | 127 | 130 | 33 | 36 |

在 400 MHz 换算假设下，33／36 周期对应 **82.5／90.0 ns**。若从 READY 确认完成计起，等待轮为 **41／44 周期**，对应 **102.5／110.0 ns**。从首次输入请求计到最后 C 响应，默认轮仍为打包 **57**、未打包 **115** 周期，等待轮分别为 **65／123** 周期。阵列数据为 RTL 仿真观测，CPU 对照沿用本报告开头的 **85.07 ns/次** 实测中位数。

本次未找到原附件，按上述边界重建了最小补丁。在含 `core_done` 更名的隔离副本中运行 `git apply --check` 并通过后应用补丁。默认轮的 `comparison.csv` 和 `timeline.csv` 与既有基线逐字节一致。

沿用上面的隔离副本。前置补丁通过校验并应用后，再加入 READY 测量。

```bash
patch="$artifacts/ready_latency/reconstructed_ready_latency.patch"
cd "$isolated/systolic"
git apply --check "$patch"
git apply "$patch"
bash scripts/run_v2_packed_performance.sh
rtl_bin="$PWD/build/v2_packed_performance/Vsystolic_axi_burst_top"
mkdir idle8
(cd idle8 && "$rtl_bin" +ready_idle_8)
```

默认轮输出在 `build/v2_packed_performance/`，等待轮输出在 `idle8/`。

[默认 READY CSV](ready_latency/default/ready_latency.csv) · [等待轮 READY CSV](ready_latency/idle8/ready_latency.csv) · [默认时间线](ready_latency/default/timeline.csv) · [等待轮时间线](ready_latency/idle8/timeline.csv) · [重建补丁](ready_latency/reconstructed_ready_latency.patch) · [环境与来源](ready_latency/environment.json)

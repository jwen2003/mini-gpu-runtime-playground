# Systolic DMA 批次提交与完成

本轮在 Mini GPU Runtime 中加入独立的整数设备入口 `SystolicDmaExecutor`。它通过 Verilator 模型实际驱动 Systolic DMA 的基址、`submit_valid` 和时钟，采样 `submit_ready`、`busy`、`done`、`error`。FP32 CPU 的 `Executor` 继续使用原路径。

## 接口与缓冲区

每批固定为两条独立的 8×8×8 矩阵乘法。A、B 各借用 128 个连续的行优先 INT8 元素，C 借用 128 个 INT32 元素保存符号扩展后的 INT18。每个视图先放第 0 组，再放第 1 组。调用方持有互不重叠的三段存储。一次成功提交后，在该句柄的等待返回终态前须保持存储有效且不修改。C 在成功返回后可读。

- `submit(batch)` 检查在途状态、空指针和容量，随后复位隔离的仿真设备、拷贝输入到行为主存接口并推进提交边沿。只有观察到握手且批次在途才返回成功句柄。已有批次时返回 `Busy`。
- `wait(handle, cycle_budget)` 在当前调用线程推进仿真。无效或已消耗的句柄返回 `InvalidHandle`。到达预算且设备仍忙时返回 `Timeout`，原句柄和缓冲区借用继续有效，可用同一句柄续等。
- 设备排空后，`wait` 检查 `done` 和 `error`。成功时把两份 C 一次发布到调用方存储，并消耗句柄。设备错误返回 `BackendError`，调用方 C 保持原样。
- 同步 `execute(batch)` 复用这两个入口。若其等待超时，返回仍有效的句柄供续等。析构时隔离模拟器随之停止，未发布的结果被丢弃。

当前实现只有一个在途批次，调用须串行。提交复位、接受边沿和等待阶段显式推进时钟。调用方在 `submit` 与 `wait` 之间执行代码时，设备仿真暂停。这里测的是提交和完成语义。

## 真实 RTL 回归

固定 Systolic 提交为 `9c24d03398d3e3f6eed955d33322ce842708e984`。runner 在隔离副本中依次检查并应用既有 DMA 对照补丁和本轮 harness 补丁。后者只改测试台的驱动、输入和观测接口。主存模型、双 bank、FIFO 深度 4、L16、页边界切分和 RTL DMA 均沿用 [DMA 对照报告](../systolic_host_overlap/dma_comparison_report_zh-CN.md)。A/B/C 基址分别为 `0x0ff4`、`0x1400`、`0x1ff0`。两份 C 从 `0x1ff0` 和 `0x20f0` 开始。运行使用 Verilator 5.032 和 GCC 15.2.0。

四种 Runtime 调用均按地址检查全部 128 个已发布的 C 字，并与既有整数 golden 一致。回归按提交接受边沿为第 0 拍重算。除了新增的主机状态观测事件，四条设备时间线与旧报告的正常场景逐事件一致，未出现偏离。

| 事件 | 四种调用的设备周期 |
| --- | ---: |
| DMA 接受两个请求组成的批次 | 0 |
| 首个下降沿观察到已接受且仍在执行 | 1 |
| 首份 C 获主存写响应确认 | 200 |
| 最后一次 Device ACK 写响应 | 312 |
| 第二份 C 获主存写响应确认 | **315** |
| 观察到整批 `done`，发布 C，`wait` 返回成功 | **317** |

RTL 仅在最后一个 Device ACK 写响应完成、全部 128 个 C 字的主存写事务成功结束且无错误后置位 `done`。最后一个主存写响应与批次完成之间仍有控制状态推进。测试在第 314 拍结束一次等待，确认 C 尚未发布并收到 `Timeout`。接着只推进到第 315 拍，再次获得 `Timeout`，C 仍保留哨兵值。第 317 拍的成功发布由测试台检查两个主存 B、最终 ACK、`done` 和 `busy`，然后 C++ 测试逐地址核对调用方输出。

| 测试 | 验证内容 |
| --- | --- |
| `submit_wait` | 提交成功后 C 仍保留原值，等待成功后读取两份 C，旧句柄失效 |
| `sync` | 同步入口通过相同提交与完成路径 |
| `busy_retry` | 无效句柄和二次提交均被拒绝，原批次及两个输出缓冲区在超时期间保持，续等后只发布原 C |
| `sync_timeout` | 同步入口零预算超时，持有原句柄，新的提交仍返回 `Busy`，随后成功续等 |

各轮还覆盖空指针、容量不足及只读输入未被修改。Systolic 原生 RTL 回归的正常、背压与延迟 B、SLVERR 排空场景全部通过。本轮 Runtime 的受控失败用例为超时，SLVERR 注入由原生测试台覆盖。

## 主机墙钟记录

以下为四个独立测试进程内的单次 `std::chrono::steady_clock` 样本，单位 µs。计时区间仅包围对应的 Runtime API 调用。提交包括输入拷贝、仿真复位和推进接受边沿。等待包括推进 Verilator、测试台观测及成功后的输出复制。模拟器构造、输入生成、CSV golden 核对和进程启动在计时区间外。墙钟时间单独作为运行记录保存。

| 调用情形 | 实测 API 时间（µs） |
| --- | --- |
| 独立提交与等待 | submit 50.056，wait 1751.449 |
| 同步 | execute 1321.462 |
| 在途重提及分段等待 | submit 46.478，等到第 314 拍 1426.381，第 315 拍 2.224，续等 3.146 |
| 同步超时后续等 | execute 25.238，续等 860.957 |

## 复现

在 Mini GPU 仓库根目录执行。runner 使用独立输出目录，默认 CMake 构建无需 Verilator。可对归档原始数据运行同一个离线核对脚本。

```bash
replay=$(mktemp -d)
bash benchmarks/run_systolic_dma_runtime.sh \
  /mnt/c/Projects/systolic-array "$replay/runtime"
python3 experiments/systolic_dma_runtime/verify.py \
  experiments/systolic_host_overlap/dma/dma "$replay/runtime"
```

[设备周期汇总](raw/device_cycles.csv) · [提交与等待事件](raw/submit_wait/events.csv) · [分段等待事件](raw/busy_retry/events.csv) · [逐地址写回](raw/submit_wait/c_words.csv) · [主机墙钟样本](raw/submit_wait/host_timing.csv) · [原生 RTL 回归](raw/native_rtl.log) · [Runtime harness 补丁](runtime_harness.patch) · [固定提交](raw/systolic_revision.txt) · [仿真器版本](raw/verilator_version.txt)

# 双请求主机重叠与 DMA 对照

在 Systolic 提交 `9c24d03398d3e3f6eed955d33322ce842708e984` 的隔离副本上，使用 Verilator 5.032 实测。DMA 组复用 V2 的 `run_v2_dma_rtl.sh` 和 `systolic_batch_dma`。主机组在同一集成测试台中，用行为主机驱动代替 DMA 控制器，复用同一双 bank Device、Core 和行为主存。主机驱动在第 0 组 START 写响应后开始预装第 1 组。它允许装载、控制、读回与写回并行推进，未计入 CPU 软件、缓存或实际总线桥开销。

## 共同配置和完成边界

两组使用同一批互不相同的确定性 A/B。每份为 8×8×8，signed INT8 输入，结果为符号扩展到 32 位的 INT18。两组都将每四个输入字节按相同顺序打包成一字，使用最多 16 拍的 32 位 INCR 突发传输，按 4 KiB 边界切分。每个方向最多一笔主存事务未完成。主存读地址在 `cycle % 3 != 0` 时可接收，写地址在 `cycle % 3 != 1` 时可接收，数据就绪后逐拍传输。正常场景中，实测最后 W 握手与对应 B 握手相差 3 拍。两组均以容量为 4 字的 FIFO 接收 Device C Burst，再写入同一主存地址 `0x1ff0` 和 `0x20f0`。测试台逐地址校验两份各 64 个结果，验证第 0 组有 INT18 回绕的用例，离线脚本再比对两组完整输出。

下表以批次接受边沿为零，报告各事件的时间戳差。最后 W 表示行为主存已收齐数据，成功的最终主存 B 表示该份 C 的写回已确认。批次完成还等待最终 Device ACK 写响应，并由测试台观测到完成信号。

| 事件 | 主机双 bank 重叠 | DMA 双 bank |
| --- | ---: | ---: |
| 首份 C 最后一字写入主存 | 191 | 197 |
| 首份 C 的最终主存 B | **194** | **200** |
| 两份 C 均写入主存 | 303 | 312 |
| 两份 C 的最终主存 B 均收到 | **306** | **315** |
| 最终 Device ACK 写响应 | 303 | 312 |
| 观测到整批完成 | **309** | **317** |
| 最后一个必要响应到整批完成 | 3 | 2 |

## 配置、提交和轮询

DMA 的 A/B/C 三个基址在接受 `submit_valid && submit_ready` 的同一拍给出，配置到提交为 0 拍，提交消耗一次握手。基址经独立端口给出，没有模拟配置寄存器写入。主机组也用一次握手标定计时起点。完成通过信号直接观测，外部主机未发起完成轮询。两组内部均对每份任务执行 13 次 Device STATUS 读取，首个 STATUS AR 到读到 DONE 均为 25 拍。这段时间与 Core 运行重叠。

| 发起端或事务 | 主机双 bank 重叠 | DMA 双 bank |
| --- | ---: | ---: |
| 主机发起的 AXI 事务总数 | **57** | **0** |
| 主存 A/B 读 | 5 | 5 |
| Device 输入写 | 5 | 5 |
| Device START 写 | 2 | 2 |
| Device STATUS 读 | 26 | 26 |
| Device C Burst 读 | 8 | 8 |
| Device ACK 写 | 2 | 2 |
| 主存 C 写 | 9 | 9 |

每笔事务按 AR 或 AW 握手计数。DMA 组的这 57 笔事务由 DMA 控制器发起，DMA 的单次提交握手另计。在这一配置下，DMA 两份 C 的写回确认晚 9 拍，整批完成晚 8 拍。时间线显示 DMA 的首次 START 在第 80 拍，主机组在第 76 拍。首次观察到 DONE 后，DMA 在第 109 拍发出首笔 C Burst AR，主机组在第 104 拍。对照测到了控制器接管主机事务的效果，周期差限于本测试台的调度和主存响应。V2 DMA 原有的背压及延迟 B 场景、SLVERR 排空场景也通过了回归。

## 历史基线和复现

[主机串行与重叠基线](host_overlap_report_zh-CN.md) 的 **92 拍**为 N=2/K=17、L16、主机 Lite 读回的历史值，从首笔输入 AW 到第二份 C 的最后一个 Lite R，首尾边沿均计入。本次使用 N=8/K=8 和 V2 DMA 测试台的另一组输入，包含从主存读取打包 A/B、32 位 C Burst 读回以及主存写入和写确认，从统一批次接受边沿计时。

从 Mini GPU 根目录执行。第二个参数必须尚不存在。runner 从固定提交归档到隔离目录，检查并应用测试台与主机替换入口补丁，再运行两组仿真。

```bash
replay=$(mktemp -d)
bash benchmarks/run_systolic_dma_comparison.sh \
  /mnt/c/Projects/systolic-array "$replay/dma-comparison"
python3 experiments/systolic_host_overlap/dma/summarize.py "$replay/dma-comparison"
```

[汇总](dma/comparison.csv) · [主机时间线](dma/host/events.csv) · [DMA 时间线](dma/dma/events.csv) · [主机 C 写入](dma/host/c_words.csv) · [DMA C 写入](dma/dma/c_words.csv) · [主机校验日志](dma/host/simulation.log) · [DMA 校验日志](dma/dma/simulation.log) · [复现补丁](dma/dma-comparison.patch) · [Systolic 版本](dma/systolic_revision.txt) · [仿真器版本](dma/verilator_version.txt)

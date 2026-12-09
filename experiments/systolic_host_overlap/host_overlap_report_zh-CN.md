# 双请求的主机串行与输入预取

两个请求均为 `M=2, N=2, K=17`，使用已提交的 Systolic V2 RTL、同一个 dual-bank 顶层、L16 打包 Burst 写入、STATUS 轮询和 Lite C 读回。两个请求分别使用 bank 0、1 和不同的确定性 A/B。两组使用相同的 Verilator 可执行文件，每个请求的四项 C 都经整数 golden 校验。

串行组收到请求 0 的 ACK 写响应后才开始装载请求 1。重叠组在请求 0 的 START 写响应后将请求 1 装入空闲 bank。两组使用相同的请求启动及读回逻辑。

| 计时边界 | 串行 | 重叠 | 节省 |
| --- | ---: | ---: | ---: |
| 首份完整 C 可读 | 55 | 55 | 0 |
| 两份完整 C 均可读 | 113 | 92 | 21 |
| 收到第二次 ACK 写响应 | 116 | 95 | 21 |

周期从第一笔输入 AW 握手起包含首尾两个边沿。上轮单请求 V0.3c 从第一次输入事务发起前计时，且使用另一套 harness。跨报告比较时应保留各自的起止事件。

在重叠组，请求 1 的 A/B 从第 30 拍开始装载，第 50 拍成对提交完毕。请求 0 的 ACK 在第 61 拍被设备接受，第 62 拍到达主机。请求 1 的 `core_start` 在第 65 拍被观察到，比输入全部提交晚 15 拍。串行组在第 63 拍开始装载请求 1，第二次 `core_start` 在第 86 拍。事件表中的 `START_ACCEPT` 表示 harness 观测到 `core_start`，`INPUT_COMPLETE` 表示最后一个有效输入字节提交。

重叠时，第二份输入有 16 个有效写拍落在第一份计算忙的窗口，1 个写拍落在设备 DONE 状态，没有写拍与 C 数据响应同拍。整批到 C 可读的延迟下降约 18.6%，而首份结果延迟保持一致。这个结果只衡量主机提前装载的效果，可作为 DMA 对照的基线。

## 复现

在 Mini GPU 仓库根目录执行，第二个参数为尚未创建的输出目录。runner 从已固定的 Systolic 提交归档出隔离副本，应用实验补丁，再做一次 Verilator 构建和两轮运行。本地使用 Verilator 5.032。原补丁未随附件出现，本目录归档了基于固定提交重建的补丁和复跑数据。

```bash
bash benchmarks/run_systolic_host_overlap.sh \
  /mnt/c/Projects/systolic-array /tmp/systolic-host-overlap-replay
```

[复现补丁](host-two-requests.patch) · [汇总](comparison.csv) · [串行任务](serial/tasks.csv) · [串行事件](serial/events.csv) · [重叠任务](overlap/tasks.csv) · [重叠事件](overlap/events.csv) · [Systolic 版本](systolic_revision.txt)

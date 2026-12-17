[English](pmu_event_semantics.md) | [简体中文](pmu_event_semantics_zh-CN.md)

# WSL2 下的 perf 事件语义

## 可验证的映射

[现场记录](raw/retest/platform.txt)显示 AMD Family 25、Model 80、Stepping 0，即 19h/50h/0。Microsoft 虚拟化，内核 6.18.33.2-microsoft-standard-WSL2，perf 7.0.14，perf_event_paranoid=2。可见 cpu、msr、software、breakpoint、kprobe、tracepoint、uprobe。cpu PMU 类型为 4，msr 只列出 TSC。不能据此认定虚拟机暴露了物理机的全部计数器。没有本次可用的 APERF/MPERF 证据。

表中 type/config 来自本机 [perf stat -vv](raw/retest/attrs.txt)，复测组的解析也在[详细日志](raw/retest/perf.txt)。type 0 是通用硬件事件，3 是硬件缓存抽象，4 是本机 cpu PMU。编码列为十六进制 EventSelect / Umask，指客户机驱动或 perf 的映射，不代表已读取宿主机 MSR。所有事件限用户态。

| perf 名 | type / config | 编码 | 本次可支持的解释 |
|---|---|---|---|
| cycles | 0 / 0 | 76 / 00 | 运行周期，不能单独还原物理频率 |
| instructions | 4 / 0xc0 | c0 / 00 | 退休指令，包含控制指令，不区分读写 |
| cache-references | 4 / 0xff60 | 60 / ff | 第一组 L2 请求的广义集合，含指令和数据、预取及状态变更 |
| cache-misses | 4 / 0x964 | 64 / 09 | 指令和数据侧的 L2 请求未命中类别，不能当作 L1 或 DRAM 计数 |
| L1-dcache-loads | 3 / 0 | 40 / 00 | 数据缓存访问，包含加载和存储引用 |
| L1-dcache-load-misses | 3 / 0x10000 | 60 / c8 | 选定的数据侧 L2 请求，详见下方分解 |
| dTLB-loads | 3 / 3 | 45 / ff | 一级数据地址翻译未命中或重载所涉及的二级查询，非全部加载 |
| dTLB-load-misses | 3 / 0x10003 | 45 / f0 | 二级数据地址翻译未命中相关事件，不能推算唯一缺页数 |

依据为 [Microsoft 发布的内核标签](https://github.com/microsoft/WSL2-Linux-Kernel/releases/tag/linux-msft-wsl-6.18.33.2)及其 [AMD 驱动](https://github.com/microsoft/WSL2-Linux-Kernel/blob/linux-msft-wsl-6.18.33.2/arch/x86/events/amd/core.c#L132-L184)。该文件 1542–1545 行对 Family ≥17h 选择 f17h 缓存表，266–300 行给出通用硬件映射及选择条件。不能使用文件开头旧表的 0141。下载核对的 core.c 的 SHA-256 为 29392445647713bb6e7096d907bcde2bfd5d739611e37e227d3449adedf4e2e4。与本机 perf 目录交叉核对了 [Linux v7.0 的 Zen 3 事件定义](https://github.com/torvalds/linux/blob/v7.0/tools/perf/pmu-events/arch/x86/amdzen3/cache.json)。找到的 [AMD 55898 PPR](https://docs.amd.com/v/u/en-US/55898_B1_pub_0_50) 对应 Model 01h，未找到足以直接确认 50h stepping 0 全部行为的公开型号专属 PPR，不以其他型号代替。

## 为什么可以超过架构加载数

对同一线程同一窗口，使用 perf 已命名事件，无手工猜测的 raw 编码。掩码 c8 = 80 | 40 | 08，分别选择以下三类。

- rd_blk_l 涵盖读请求，包括软硬件预取。无法单独拆出需求读取。
- rd_blk_x 涵盖存储相关请求。不能逐项认作 RFO 或一次写回。
- change_to_x 涵盖申请可写状态的请求，不要求发生数据填充。

54 个同步窗口均满足总数等于这三项之和，整数残差为零。见[分解](components.csv)。掩码未选中 20 对应的共享读类别，亦不同于 perf 另列的 e8。总数既不等于所有 L2 请求，也不等于唯一缓存行填充。以第一批 jki 的 8 次调用为例，423,913,150 = 261,657,776 + 162,255,113 + 261。每次约 3,271 万读类请求、2,028 万写类请求、33 次状态请求。单凭此分解无法判明一次架构指令产生了几个请求。

这些缓存及翻译事件均未证实只统计退休加载。推测路径、重放、合并与重复发起的处理、RFO 细分、实际缓存行填充、预取贡献和宿主机过滤规则仍未逐项验证。虚拟化是限制，未证明产生计数错误。两个 L1 别名不是同一统计总体，不能将其相除解释为未命中率。退休指令、架构访存指令、微操作、缓存请求和缓存行填充分别处于不同层次。

## 窗口与分母

1. [调用入口](../../../benchmarks/loop_order_benchmark.cpp)的 counter 分支先分配、填数、计算 strict ikj，再调用一次目标并核对输出。之后第二次 measure 执行指定次数。只有该次进入 control。每次 GEMM 保留自身必要的 C 清零。零成本对照不参与计数。
2. [原采集脚本](../scripts/perf.sh)每个事件对和配置启动独立 perf stat 进程。-D -1 初始停用，通过 [perf 控制协议](https://man7.org/linux/man-pages/man1/perf-stat.1.html)发送 enable 和 disable，poll 最多 5 秒，检查 ack 前缀后继续。代码只检查前三字节，不校验整帧，历史日志未保存 ACK 字节。按正常退出、唯一开启和关闭序列及复测明细判断，没有发现漏等或重复开启。包含确认返回、两次读钟、循环和请求关闭前的用户态开销。关闭确认后才比较 C，没有输入生成、输出 CSV 或参考计算。inherit 开启，但程序没有创建线程或子进程。
3. [初次失败](../raw/perf_initial.txt)含 145 条未计数记录。[正式日志](../raw/perf.txt)独立，97 个窗口、194 个有效事件读数。独立脚本按 case 分隔，逐项核对事件集合和调用数。LC_ALL=C、分号分隔、无千位符，事件值是整数，空单位，运行时间为 ns。每次计数 = 总数 / calls，没有二次缩放。原日志只有运行时间和 100.00% 的显示值，无法排除舍入内的细小差异。新日志全部 201 个四事件窗口的 enabled 和 running 原始时间相等。
4. [原解析器](../scripts/counters.py)对这一份归档的结果正确。它没有批号键，若直接拼接同配置的多批日志会覆盖旧值，还会跳过非整数读数。此次使用独立的[严格解析器](scripts/pmu.py)保留批号和窗口，拒绝缺项、重复事件及不满足检查的读数。每乘加按 MNK 归一，每千条指令事件数按 1000 × 总事件 / 总退休指令计算。原 IPC 的分子分母同窗，缓存 MPKI 借用了相同配置及调用次数的另一指令窗口，仅为近似，见 [归一化表](pmu_normalization.csv)。

## 256³ 访存核算

每次有 16,777,216 次乘加迭代。表内为按热路径推算的矩阵内存操作指令数，加载包括带内存源的算术，向量指令按一条计。另列原始 perf 别名的每次观测，单位均为百万。

| 顺序 | 估算加载 | 估算存储 | L1-dcache-loads | L1-dcache-load-misses |
|---|---:|---:|---:|---:|
| ijk | 20.972 | 0.066 | 21.143 | 17.352 |
| ikj | 8.454 | 4.194 | 12.728 | 1.062 |
| jki | 33.620 | 16.777 | 50.421 | 53.705 |
| kji | 33.620 | 16.777 | 50.421 | 53.014 |

- [jki、kji](../assembly/loop_orders.asm) 在 610、700 先读 B，共 65,536 次。620–63e、720–73e 每步 movss 读 A、mulss 寄存器乘、addss 内存读 C、movss 写 C，分别增加 4K、4N 字节。没有内层栈槽、向量溢出、展开、别名分支或特殊尾部。
- [ijk](../assembly/ijk.asm) 的 f0–138 每四个 k 读四个跨行 B 和一个向量 A，寄存器内乘法及有序相加，最后每个点积写一次。256 整除 4，不走标量余项。
- [ikj](../assembly/ikj.asm) 每个 i,k 载入 A 并广播，经距离检查走 140–159，每四个 j 读两向量、写一向量，指针加 16。不同缓冲且长度整除 4，无双元素或单元素尾部。没有把别名备用标量分支同时计入。
- 直接更新 C 的三种实现还需写零 262,144 字节，具体库实现的指令数量未假定。外围寄存器保存、指针及界限的栈读写、函数和控制开销没有计入表内。没有观察到足以解释异常的内层额外访存。

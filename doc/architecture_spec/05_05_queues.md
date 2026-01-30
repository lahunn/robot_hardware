## 5.5 Q_COLL & Q_NONCOLL (Task Buffering Queues) [Sub-module]

**Note**: 本模块是 **5.2 Prediction Subsystem** 的子模块。每个预测通道 (Channel A/B) 都包含一组独立的 Q_COLL 和 Q_NONCOLL。

**Flush Logic (Important)**: 当 Prediction Subsystem 执行 Channel Swap 时，**旧的 Active Channel** 会收到 `flush` 信号，立即清空其内部指针。而 **新的 Active Channel** (原 Shadow) 保持其数据完整，以供 Dispatcher 立即使用。

本节定义连接推测前端 (SGU + Predictor) 与执行后端 (CDU Cluster) 的中间存储子系统。由于前端产生任务的速率（高吞吐 Burst）与后端消耗任务的速率（高延迟计算）存在显著差异，且不同预测结果的任务具有截然不同的调度优先级，因此我们需要一组**不对称的缓冲队列**来实现流量隔离与整形。

这是一个非常明智的简化决策。

参考 *Energy-Efficient Realtime Motion Planning* (MPAccel) 采用 **Distributed Environment Memory (分布式环境存储)** 架构——即每个 CDU（或 CDU 组）拥有自己专属的环境 SRAM 副本，可以带来两个巨大的硬件红利：

1. **带宽卸载**: 彻底消除了 CDU 运行时对全局环境内存的争抢，消除了访存瓶颈。
2. **任务包瘦身**: 既然环境就在 CDU 手边，任务包就不再需要携带 32-bit 的庞大指针。

这一改动将直接使 `cdu_task_t` 的位宽减少约 **30%** (从 ~112 bits 降至 ~80 bits)，显著降低了 Q_NONCOLL 和 Q_COLL 的 SRAM 面积开销。

以下是针对这一变更重新编写的 **5.4.1** 和 **5.4.2** 完整内容。

------

### 5.4.1 Overview & Decoupling Role (概述与解耦角色)

本节定义连接推测前端 (SGU + Predictor) 与执行后端 (CDU Cluster) 的中间存储子系统。这两个队列不仅承载了流量整形的功能，还体现了 S-COPU **"Lightweight Dispatch" (轻量级分发)** 的设计理念。

#### 1. Rate Matching & Elastic Buffering (速率匹配与弹性缓冲)

前端产生任务是突发性的 (Burst, 4/cycle)，后端执行是持续性的 (Latency-bound)。队列作为弹性缓冲区，吸收前端的峰值流量，使 SGU 能够快速完成整个连杆的处理并释放资源，而不必等待 CDU 完成计算。

#### 2. Priority Isolation (优先级隔离)

物理分离的队列确保了 **Fail-Fast** 机制的有效性：

- **Q_COLL (Critical Path)**: 存放高风险任务，享有绝对优先调度权。
- **Q_NONCOLL (Bulk Path)**: 存放海量安全验证任务，作为后台进程运行。

#### 3. Simplified Context Management (简化的上下文管理)

鉴于系统采用 **Distributed Environment Memory** 架构（每个 CDU 拥有专属环境 SRAM），环境上下文在任务执行前已静态分布。

- **Implication**: Dispatcher 和队列不再负责传递环境指针。任务包被极度简化为纯几何描述，这使得队列能以极低的硬件代价存储更多的待处理球体，进一步提升了系统对大规模机器人模型的吞吐能力。

------

### 5.4.2 Task Data Structure (任务数据包定义)

为了最大化片上存储效率，`cdu_task_t` 被精简为 CDU 执行求交测试所需的**最小几何数据集**。环境信息不再随任务传递，而是隐含在 CDU 的本地存储中。

| **Bits**  | **Field Name**  | **Type** | **Description**                                  |
| --------- | --------------- | -------- | ------------------------------------------------ |
| `[15:0]`  | **`cx`**        | Q2.14    | 球心 X                                           |
| `[31:16]` | **`cy`**        | Q2.14    | 球心 Y                                           |
| `[47:32]` | **`cz`**        | Q2.14    | 球心 Z                                           |
| `[63:48]` | **`radius_sq`** | Q2.14    | 半径的平方                                       |
| `[69:64]` | **`sphere_id`** | Uint6    | 全局球体 ID                                      |
| `[78:70]` | **`padding`**   | -        | *Reserved (9 bits)*                              |
| `[79]`    | **`valid`**     | **Bit**  | **有效标志位 (New)**。 1=有效任务; 0=气泡/无效。 |

**Total Width**: **80 bits** (包含 71-bit 有效位与 9-bit Padding)。

- **Physical Alignment**: 建议对齐到 **80 bits** (10 Bytes)。


### 5.4.3 Q_COLL: High-Priority Queue (高优先级碰撞队列)

该队列是 S-COPU **"Fail-Fast"** 机制的核心物理载体。它负责缓存被预测器标记为 **"Potential Collision"** 的稀疏任务，供后端 CDU 优先抢占执行。

#### 1. Architecture Specification (架构规格)

- **Type**: **Synchronous Standard FIFO**.
- **Input Bandwidth**: **Single Task** ($1 \times 80$ bits).
  - 与 CP 的 **Collision Serializer** 接口匹配。
- **Output Bandwidth**: **Single Task** ($1 \times 80$ bits).
  - 后端仲裁器 (Distributor) 每次取出一个任务分配给空闲的 CDU Core。
- **Depth**: **8 Entries**.
  - *Rationale*: 碰撞是极稀疏事件，且 Fail-Fast 机制会立即触发中断或停止后续任务，因此极小深度的队列足以应对，同时显著节省面积。

#### 2. Interface Definition (接口定义)

| **Signal Name** | **Width** | **Direction** | **Description**          |
| --------------- | --------- | ------------- | ------------------------ |
| `clk`, `rst_n`  | 1         | Input         | System Clock & Reset     |
| **Write Side**  |           |               | **From CP (Serializer)** |
| `we_i`          | 1         | Input         | Write Enable             |
| `wdata_i`       | 80        | Input         | `cdu_task_t` Payload     |
| `full_o`        | 1         | Output        | Back-pressure signal     |
| **Read Side**   |           |               | **To Distributor**       |
| `re_i`          | 1         | Input         | Read Enable              |
| `rdata_o`       | 80        | Output        | `cdu_task_t` Payload     |
| `empty_o`       | 1         | Output        | Scheduler status flag    |

#### 3. Priority Logic (优先级逻辑)

虽然队列本身只是存储介质，但其非空状态 (`!empty_o`) 充当了系统的 **全局中断请求**。

- 只要 `Q_COLL` 不为空，后端 Distributor **必须停止** 从 `Q_NONCOLL` 读取任务，转而全力清空 `Q_COLL`。这确保了碰撞检测的最低延迟。


------

### 5.4.4 Q_NONCOLL: High-Throughput Queue (高吞吐安全队列) [Finalized]

该队列是 S-COPU 架构中解决带宽失配问题的核心组件。为了匹配前端的突发高带宽 (Burst Bandwidth) 与后端的标量处理逻辑 (Scalar Processing)，本队列被设计为 **非对称同步 FIFO (Asymmetric Synchronous FIFO)**。

#### 1. Architecture Specification (架构规格)

- **Type**: **Asymmetric Aspect Ratio FIFO**.
  - 利用 FPGA Block RAM 或 ASIC SRAM Compiler 的原生特性，配置不同的读写端口位宽。
- **Write Port (Front-end)**: **Wide-Bus (Simd-like)**.
  - **Width**: **320 bits** (4 Tasks).
  - **Rate**: 1 Write / Cycle.
  - **Function**: 匹配 CP 流水线的 `Path A` 输出，能够在一个时钟周期内吸纳 4 个球体的预测结果，确保上游流水线不被阻塞。
- **Read Port (Back-end)**: **Narrow-Bus (Scalar)**.
  - **Width**: **80 bits** (1 Task).
  - **Rate**: 1 Read / Cycle.
  - **Function**: 向 Dispatcher 提供标准的标量数据流。FIFO 内部控制器自动处理“写 1 行 = 4 个条目”的地址映射，使得后端看来这就是一个深度更深的普通 FIFO。
- **Capacity**:
  - **Write Depth**: **64 Lines**.
  - **Read Depth**: **256 Entries** (Equivalent).
  - *Rationale*: 此深度足以缓存整个批次的所有任务，实现前端与后端的完全解耦。

#### 2. Validity Handling (有效性处理)

由于前端写入采用“稀疏存储”策略（即只要有 1 个任务有效就写入整行），FIFO 中必然存在无效的“气泡”槽位。为了支持非对称读取，**有效性标志 (Validity Flag)** 必须随数据一起存储。在本架构中，该标志已包含在 `cdu_task_t` 的最高位。

- **Physical Storage Width**: **80 bits** per Entry (includes `valid` bit).
- **Total Write Width**: $80 \times 4 = \mathbf{320}$ **bits**.
- **Total Read Width**: **80 bits**.

#### 3. Interface Definition (接口定义)

| **Signal Name** | **Width** | **Direction** | **Description**                      |
| --------------- | --------- | ------------- | ------------------------------------ |
| `clk`, `rst_n`  | 1         | Input         | System Clock & Reset                 |
| **Write Side**  |           |               | **From Collision Predictor**         |
| `we_i`          | 1         | Input         | Write Enable                         |
| `wdata_i`       | 320       | Input         | 4 Packed Tasks (Valid bits embedded) |
| `full_o`        | 1         | Output        | Full Flag                            |
| **Read Side**   |           |               | **To Dispatcher Unit**               |
| `re_i`          | 1         | Input         | Read Enable (Pops 1 Entry)           |
| `rdata_o`       | 80        | Output        | Single Task Payload                  |
| `rempty_o`      | 1         | Output        | Empty Flag                           |


#### 4. Operational Behavior (操作行为)

- **Writing (Burst)**:
  - CP 将 4 个通道的数据和掩码放在总线上，断言 `we_i`。
  - FIFO 内部写入指针增加 1 (Line Address)。
- **Reading (Stream)**:
  - Dispatcher 检测到 `!rempty_o`，断言 `re_i`。
  - FIFO 输出最旧的一个 80-bit 任务及其 `rvalid_o` 位。
  - **Bubble Handling**: Dispatcher 检查 `rvalid_o`。
    - 若 `1`: 这是一个真任务，分发给 CDU。
    - 若 `0`: 这是一个气泡（之前并行写入时的无效槽位），Dispatcher 直接丢弃，并在下一周期继续读取。
  - FIFO 内部读取指针增加 1 (Entry Address)。每读取 4 次，Line Address 增加 1。

#### 5. Design Rationale (设计原理)

1. **Complexity Transfer**: 将复杂的“数据对齐”和“有效性筛选”工作从组合逻辑（Dispatcher）转移到了时序逻辑（FIFO 控制器和多周期读取）中。
2. **Clock Frequency**: 消除了 Dispatcher 中的宽总线 MUX 和 Crossbar，极大地缩短了关键路径，有助于实现 **800MHz+** 的时序目标。
3. **Efficiency**: 虽然读取无效气泡会消耗 Dispatcher 的周期，但由于 `Q_NONCOLL` 是低优先级的后台任务，且 Dispatcher 的处理速度 ($1 \text{ op/cycle}$) 远快于 CDU 集群的消耗速度 ($\approx 0.2 \text{ op/cycle}$)，这种微小的带宽浪费完全不会影响系统整体性能。


------

### 5.4.5 Flow Control Signals (流控信号)

本节定义用于管理数据流动、防止缓冲区溢出 (Overflow) 或下溢 (Underflow) 的关键信号。这些信号直接驱动上游 Collision Predictor 的反压逻辑和下游 Distributor 的仲裁逻辑。

#### 1. Upstream Flow Control (To Collision Predictor)

上游 CP 根据这些信号决定是否暂停流水线或挂起状态机。

| **Signal Name**             | **Width** | **Direction** | **Function Description**                                     |
| --------------------------- | --------- | ------------- | ------------------------------------------------------------ |
| **`full_coll_o`**           | 1         | Output        | **Q_COLL 满标志位**。 当队列剩余空间为 0 时置高。 CP 检测到此信号为高且有待写入的碰撞球体时，必须冻结 Serializer FSM 并断言 `stall_upstream`。 |
| **`full_noncoll_o`**        | 1         | Output        | **Q_NONCOLL 满标志位**。 当队列无法再容纳**1 个完整宽字行 (Line)** 时置高。 CP 检测到此信号为高且有待写入的安全球体时，必须暂停 Parallel Packer。 |
| **`almost_full_noncoll_o`** | 1         | Output        | **(Optional) 预警信号**。 当 Q_NONCOLL 剩余空间小于 $N$ (e.g., 1 line) 时置高。 用于通知 SGU 提前减速，防止长流水线中的在途数据 (In-flight Data) 造成溢出。 |

- **Design Note (Latency)**: 为了支持 800MHz 时序，`full` 信号通常由队列内部计数器的比较逻辑生成，并建议在输出前打一拍 (Registered Output)，这意味着 CP 看到的满信号可能有一周期的延迟（Skid Buffer 可能需要被考虑，但在64深度的队列中，通常预留 1-2 个余量槽位即可解决）。

#### 2. Downstream Flow Control (To Distributor)

下游 Distributor 根据这些信号进行任务调度仲裁。

| **Signal Name**       | **Width** | **Direction** | **Function Description**                                     |
| --------------------- | --------- | ------------- | ------------------------------------------------------------ |
| **`empty_coll_o`**    | 1         | Output        | **Q_COLL 空标志位**。 若为 **0 (False)**，表示有高危任务待处理。 **Arbitration Logic**: 这是最高优先级的请求信号。只要此信号为低，Distributor 必须暂停安全任务的分发，转而服务 Q_COLL。 |
| **`empty_noncoll_o`** | 1         | Output        | **Q_NONCOLL 空标志位**。 若为 **0 (False)**，表示有安全任务待处理。 当 `empty_coll_o == 1` 且此信号为低时，Distributor 启动宽字读取。 |
| `rmask_noncoll_o` | 4         | Output        | **有效性掩码 (随数据读出)**。 用于指示当前读出的宽字行 (320-bit) 中，哪几个槽位包含有效任务。 Distributor 使用此掩码来生成对 CDU Cores 的 `valid` 握手信号。 |

#### 3. Flow Control Logic Summary (逻辑交互摘要)

- **写入侧 (Back-pressure)**:
  - **Path A (Collision)**: `CP_Stall = (CP_Has_Coll_Task && Q_COLL_Full)`
  - **Path B (Safe)**: `CP_Stall = (CP_Has_Safe_Task && Q_NONCOLL_Full)`
  - **Aggregation**: `Ready_to_SGU = !(Path_A_Stall || Path_B_Stall)`
- **读取侧 (Arbitration)**:
  - **Priority 1**: `!empty_coll_o` $\rightarrow$ Read `Q_COLL` (1 Task) $ightarrow$ Dispatch to 1 Core.
  - **Priority 2**: `!empty_noncoll_o` $ightarrow$ Read `Q_NONCOLL` (4 Tasks) $ightarrow$ Dispatch to N Cores (based on mask).
  - **Idle**: Both queues empty $ightarrow$ Do nothing.

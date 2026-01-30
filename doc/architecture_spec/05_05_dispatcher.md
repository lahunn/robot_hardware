## 5.5 Dispatcher Unit (调度单元)

本模块位于任务队列与 CDU 计算核心之间。作为后端执行引擎的控制器，Dispatcher 负责执行 **优先级仲裁** 和 **任务分发**，确保计算资源被高效利用，同时严格遵守“碰撞优先”的调度原则。

### 5.5.1 Module Interface (接口定义)

Dispatcher 模块采用标准的 SystemVerilog 接口定义，导入了 `scopu_pkg` 以使用统一的 `cdu_task_t` 数据结构。

该接口设计遵循 **Ready-Valid 握手协议**，并针对 Q_COLL（串行）和 Q_NONCOLL（并行）采用了不同的总线拓扑。

```
module dispatcher_unit import scopu_pkg::*; (
    // ---------------------------------------------------------
    // 1. System Signals
    // ---------------------------------------------------------
    input  logic           clk,
    input  logic           rst_n,
	// ---------------------------------------------------------
    // Control / Status Signals (New)
    // ---------------------------------------------------------
    // 指示 SGU 已经完成了当前 Batch 所有球体的发射
    input  logic           all_preds_done_i,
    // ---------------------------------------------------------
    // 2. Upstream: High-Priority Queue (Q_COLL)
    // ---------------------------------------------------------
    // Role:     Source for high-risk tasks.
    // Priority: Highest (Preemptive).
    // Format:   Scalar (1 Task / Cycle).
    input  logic           q_coll_empty_i,  // 0 = Has Data
    input  cdu_task_t      q_coll_rdata_i,  // [79:0] Payload
    output logic           q_coll_re_o,     // Read Enable (Pop 1 entry)
    // ---------------------------------------------------------
    // 3. Upstream: High-Throughput Queue (Q_NONCOLL)
    // ---------------------------------------------------------
    // Role:     Source for bulk safe tasks.
    // Priority: Low.
    // Format:   Scalar (1 Task / Cycle). 
    // Note:     Although written as 4x burst by CP, it is read serially here.
    input  logic           q_noncoll_empty_i, // 0 = Has Data
    input  logic           q_noncoll_prog_full_i,
    input  cdu_task_t      q_noncoll_rdata_i, // [79:0] Payload (Bubble check required)
    output logic           q_noncoll_re_o,    // Read Enable (Pop 1 entry)

    // ---------------------------------------------------------
    // 4. Downstream: CDU Cluster Interface (4 Cores)
    // ---------------------------------------------------------
    // Role:     Driving the execution engines.
    // Protocol: Valid/Ready Handshake per Core.
    
    // Core Status (Back-pressure)
    // Bit [k] corresponds to CDU Core k.
    input  logic [3:0]      cdu_ready_i,    // 1 = Core Idle/Ready

    // Core Control (Issue)
    // Dispatcher routes the scalar task to ONE of these ports at a time.
    output cdu_task_t [3:0] cdu_task_o,     // Task Payload to Cores
    output logic [3:0]      cdu_valid_o,    // 1 = Trigger Execution

    // ---------------------------------------------------------
    // 5. Result Collector Interface
    // ---------------------------------------------------------
    // Connects to result_collector.dispatcher_fire_i
    output logic            task_fired_o    // Pulse when any task is dispatched (for tracking)
);
```

### 接口信号详解

#### 1. Upstream (Queue Side)

Dispatcher 充当两个 FIFO 的读取者 (Reader)。

- **`q_coll_re_o`**:
  - **行为**: 当仲裁器决定服务碰撞任务时置高 1 个周期。
  - **约束**: 仅当 `!q_coll_empty_i` 且至少有一个 CDU Core 空闲 (`|cdu_ready_i`) 时才能置高。
- **`q_noncoll_re_o`**:
  - **行为**: 当仲裁器决定服务安全任务时置高 1 个周期。
  - **约束**: 仅当 `q_coll_empty_i` (无高危任务) **且** `!q_noncoll_empty_i` **且** 目标 CDU Cores 就绪时才能置高。

#### 2. Downstream (CDU Side)

Dispatcher 充当 CDU Cores 的发射器 (Issuer)。

- **`cdu_ready_i [3:0]`**:
  - 来自 CDU 的状态信号。高电平表示该 Core 当前空闲（IDLE），可以接收新任务。
  - Dispatcher 将此信号用作**资源位图 (Resource Bitmap)** 进行调度。
- **`cdu_valid_o [3:0]`**:
  - 启动信号。Dispatcher 将任务放置在 `cdu_task_o` 总线上，并拉高对应的 `valid` 位。
  - CDU Core 在检测到 `valid` 的上升沿时，锁存输入数据并开始执行 OOCD 状态机。



------

### 5.5.2 Arbitration Logic (仲裁逻辑)

仲裁逻辑是 Dispatcher 的决策核心。为了贯彻 **"Collision-First" (碰撞优先)** 的设计理念，本单元采用带有门控条件的抢占式仲裁策略。

#### 1. Lazy Scheduling Strategy (懒惰调度策略)

与传统的“贪婪调度”（有任务就处理）不同，S-COPU 采用 **懒惰调度** 来处理低优先级的安全任务。

- **目的**: 刻意保持 CDU 计算资源的空闲状态，以便在突发的高优先级 `Q_COLL` 任务到达时，能够立即获得处理，实现零等待延迟。

- 门控条件 (allow_safe_dispatch):

  仅当满足以下任一条件时，才允许处理 Q_NONCOLL 中的任务：

  1. **Queue Pressure (队列压力)**: `q_noncoll_prog_full_i == 1`。队列已达到高水位线（例如 80%），必须“泄洪”以防止上游 Predictor 被阻塞。
  2. **All Predictions Done (预测完成)**: `all_preds_done_i == 1`。前端工作已结束，此时 CDU 处于收尾阶段，不再有新的碰撞任务产生风险。

#### 2. Priority Rules (优先级规则)

每个时钟周期，仲裁器按照以下优先级顺序做出决策：

1. **Stop**: 如果所有 CDU Core 都忙 (`!any_core_ready`)，强制停止读取任何队列。
2. **Priority 1 (Serve Collision)**: 若 `!q_coll_empty`，**立即抢占**。
3. **Priority 2 (Serve Safe)**: 若 `Q_COLL` 为空 **且** `!q_noncoll_empty` **且** `allow_safe_dispatch` 为真，则服务安全任务。
4. **Idle**: 其他情况保持空闲（即使 Q_NONCOLL 中有少量数据也不处理）。

------

### 5.5.3 Distribution Logic (分发逻辑)

分发逻辑负责将仲裁器选中的任务路由到具体的物理核心，并处理 `Q_NONCOLL` 数据流中的无效气泡。

#### 1. Dynamic Load Balancing (动态负载均衡)

采用 **Find-First-Ready (FFR)** 机制，动态寻找当前可用的核心，确保负载在 4 个核心间自动平衡。

- **机制**: 使用优先编码器扫描 `cdu_ready_i [3:0]`。
- **输出**: `target_core_idx` (0~3)，指向第一个 Ready 的 Core。

#### 2. Bubble Filtering (气泡过滤)

针对 `Q_NONCOLL` 的标量数据流：

- **识别**: 检查任务包的最高位 `q_noncoll_rdata_i.valid` (Bit 79)。
- **操作**:
  - **Bubble (Valid=0)**: 这是一个来自上游并行打包产生的无效空隙。Dispatcher 必须置高 `re_o` 将其从 FIFO 中弹出，但**禁止**置高 `cdu_valid_o`。这消耗 1 个分发周期，但不占用 CDU 计算周期。
  - **Task (Valid=1)**: 这是一个有效任务，正常路由给 CDU。

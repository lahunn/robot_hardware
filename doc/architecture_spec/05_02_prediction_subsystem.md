## 5.2 Prediction Subsystem (Double-Buffered)

**Prediction Subsystem** 是 S-COPU 的高性能前端核心，负责将 SAS 下发的关节角度任务转换为 CDU 可执行的球体任务流。

为了彻底掩盖几何生成 (SGU) 与碰撞预测 (Predictor) 带来的前端延迟，本子系统采用了 **双通道预测 (Dual-Channel Prediction)** 架构，利用 **Ping-Pong (乒乓)** 机制实现“当前任务执行”与“下一任务预取”的完全重叠。

### 5.2.1 Architecture Overview (架构概览)

该子系统包含两个物理上完全独立的预测通道 (Prediction Channels) 和一个中央控制器。

- **Channel A & Channel B**:
  - 每个通道包含一套完整的 **SGU**, **Collision Predictor (CP)** 和 **Task Queues** (Q_COLL, Q_NONCOLL)。
  - **物理隔离**: 两个通道拥有独立的计算逻辑（乘法器、加法器）和存储资源（SRAM/Register），互不干扰。
  - **资源共享**: 两个通道的 CP 共享同一个 **CHT (Collision History Table)** 存储器，通过仲裁器访问。

- **Channel Controller (Ping-Pong FSM)**:
  - 负责维护两个通道的角色状态：
    - **Active Channel**: 连接至后端 Dispatcher，负责向 CDU 提供当前 Edge 的任务。
    - **Shadow Channel**: 连接至前端 SAS，负责预加载下一个 Edge 的任务。
  - 负责监控切换触发条件并执行角色互换。

### 5.2.2 Dual-Channel Operations (双通道操作)

#### 1. Roles & Data Flow

| Role | Upstream (Input) | Downstream (Output) | Activity |
| :--- | :--- | :--- | :--- |
| **Active Channel** | **Blocked** (不再接收输入) | **Dispatcher** (提供任务) | 正在被 CDU 消费。处理当前 Edge $N$。 |
| **Shadow Channel** | **SAS** (接收 Pose $N+1$) | **Blocked** (暂不输出) | 正在执行预取。生成并缓冲 Edge $N+1$。 |

#### 2. Switching Logic (切换逻辑)

硬件状态机监控以下互斥条件，一旦满足立即触发 **Channel Swap**：

- **Case A: Collision Early Exit (碰撞快退)**
  - **触发**: Active Channel 对应的 CDU 报告 `COLLISION_FOUND`。
  - **动作**:
    1. **Flush Active**: 立即向 Active Channel 发送 `flush` 信号，清空其队列指针（丢弃该 Edge 剩余未测球体）。
    2. **Keep Shadow**: Shadow Channel 保持不变（其中已预取的数据**不被清除**）。
    3. **Swap**: Active $\leftrightarrow$ Shadow。原 Shadow 变为 Active，立即开始向 Dispatcher 提供下一个 Edge 的任务。
  - **优势**: CDU 几乎实现了零周期的任务切换，无需等待流水线排空。

- **Case B: Safe Completion (安全完成)**
  - **触发**:
    1. Active Channel 的 SGU/CP 已完成所有球体生成 (`all_preds_done`).
    2. Active Channel 的 Q_COLL 和 Q_NONCOLL 均为空 (`queues_empty`).
    3. CDU 核心均空闲 (`cdu_idle`).
  - **动作**:
    1. **Reset Active**: 复位 Active Channel 的状态机（准备变为 Shadow）。
    2. **Keep Shadow**: 数据保留。
    3. **Swap**: Active $\leftrightarrow$ Shadow。

#### 3. Flow Control (流控)

- **Back-pressure (To SAS)**:
  - 仅当 Shadow Channel 的队列为空或有剩余空间时，Prediction Unit 才向 SAS 置高 `ready` 信号。
  - 这确保了 SAS 可以在 Shadow Channel 准备好时立即发送下一个任务。

- **Back-pressure (To Dispatcher)**:
  - Dispatcher 始终连接到当前的 Active Channel。
  - 若 Active Channel 数据不足（Underrun，即后端消费快于前端生成），Dispatcher 将自动等待（流式模式）。

### 5.2.3 Sub-modules (子模块)

Prediction Subsystem 内部实例化了以下模块（均为 x2 实例）：

- **SGU (Sphere Generation Unit)**: 见 5.3 节。
- **CP (Collision Predictor)**: 见 5.4 节。
  - *Note*: 两个 CP 实例共享 CHT 接口。
- **Queues (Q_COLL & Q_NONCOLL)**: 见 5.5 节。

### 5.2.4 CHT Memory Arbiter (CHT 仲裁器)

由于两个 CP 实例和 QUU (Query Update Unit) 都需要访问 CHT，Prediction Subsystem 顶层集成了一个 **3-Port Arbiter**。

- **Priority Scheme**:
  1. **QUU (Highest)**: 写回更新优先，保证历史数据的实时性。
  2. **Active CP**: 保证当前任务的吞吐率。
  3. **Shadow CP (Lowest)**: 预取任务可以容忍延迟。

- **Mechanism**:
  - 若发生 Bank 冲突，低优先级请求将被 Stall 并重试。
  - 由于 CHT 采用 8-Bank 架构，实际冲突概率极低。

### 5.2.5 Module Interface

```systemverilog
module prediction_subsystem import scopu_pkg::*; (
    input  logic           clk,
    input  logic           rst_n,

    // 1. Upstream Interface (From SAS)
    input  logic           sas_valid_i,
    input  joint_angles_t  sas_angles_i, // Pose data
    output logic           sas_ready_o,  // Ready when Shadow Channel is free

    // 2. Downstream Interface (To Dispatcher)
    // Providing task stream from the ACTIVE channel
    output logic           disp_q_coll_empty_o,
    output cdu_task_t      disp_q_coll_rdata_o,
    input  logic           disp_q_coll_re_i,
    
    output logic           disp_q_noncoll_empty_o,
    output cdu_task_t      disp_q_noncoll_rdata_o,
    input  logic           disp_q_noncoll_re_i,

    // 3. Control & Feedback
    input  logic           cdu_collision_found_i, // Trigger Early Exit
    input  logic           cdu_idle_i,            // Trigger Safe Switch
    
    // 4. CHT Interface (Shared Port)
    // Connects to CHT Memory Wrapper
    // ... (Arbiter ports)
);
```

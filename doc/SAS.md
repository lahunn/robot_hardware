# Spatially Aware Scheduler (SAS) 规格说明

## 1. 概述 (Overview)
**Spatially Aware Scheduler (SAS)** 是加速器的中央调度单元，负责处理粗粒度并行（Coarse-grained parallelism）。它通过管理运动规划中的碰撞检测查询分发，利用机器人与环境的空间局部性（Spatial Locality）来最大化计算能效。

### 1.1 功能定义
SAS 负责接收上位机下发的**运动规划任务 (Motion Planning Tasks)**。
-   **输入数据**: 上位机提供 Motion 的**元数据 (Metadata)**，包括起始姿态、步进增量和总点数。
-   **调度目标**: SAS 将这些 Motion 映射到下游的 **S_COPU 阵列**（最大支持 16 并行），并负责**硬件实时生成**并分发具体的 Pose 数据。

### 1.2 核心策略
SAS 实现 **多运动粗步长调度策略 (MCSP - Multi-motion Coarse-step Scheduling Policy)**：
1.  **多运动并行**: 同时调度最多 16 个独立的 Motion，每个 Motion 静态绑定一个 S_COPU 核心。
2.  **运动内粗步长采样**: 在单个 Motion 内部，SAS 根据 **Step Size** 参数，以跳跃的方式（而非顺序）生成 Pose 给 S_COPU，从而尽早发现碰撞。

---

## 2. 操作模式 (Function Modes)
SAS 的工作模式通过内部 **AXI-Lite 寄存器** 配置，支持以下三种模式：

### 2.1 可行性测试模式 (Feasibility Test Mode)
-   **描述**: 验证一组 Motion 是否全部安全。
-   **终止条件**: 一旦组内**任何一个** Motion 报告“发生碰撞 (True)”，立即停止所有调度，触发 **Flush** 清空所有 S_COPU 队列，并向控制器中断报告失败。

### 2.2 连通性测试模式 (Connectivity Test Mode)
-   **描述**: 在多条备选路径中寻找一条可行的路径。
-   **终止条件**: 一旦组内**任何一个** Motion 被判定为“无碰撞 (False)”（即完整通过检测），立即停止调度，触发 **Flush**，并报告成功。

### 2.3 完整测试模式 (Complete Test Mode)
-   **描述**: 对组内所有 Motion 进行详尽检测。
-   **终止条件**: 直到所有 Motion 的所有指定离散点均检测完毕才结束。

---

## 3. 实现细节 (Implementation Details)

### 3.1 数据接收与存储
1.  **输入模型 (Start + Delta)**: 为了节省总线带宽，SAS 不接收全量 Pose 数组，而是接收元数据。对于每个 Motion，包含：
    -   **Start_Pose**: 起始关节角度向量。
    -   **Step_Delta**: 相邻离散点之间的增量向量 (由上位机预计算: $(P_{end} - P_{start}) / N$)。
    -   **Pose_Count**: 该 Motion 包含的有效点数 $N$。
2.  **片上存储**: SAS 内部集成约 2.56 KB 的 SRAM。它被划分为 16 个区域（对应 Group Size），用于存储这 16 组元数据及当前生成的**索引进度 (Current Index)**。
3.  **任务绑定**: 在任务启动时，SAS 建立 Motion ID (0~15) 到 S_COPU 物理 ID 的静态映射。

### 3.2 调度逻辑 (CD Query Generator)
1.  **硬件生成 (Hardware Generation)**: Generator 内部包含并行加法器/乘法器单元。
    -   计算公式: $Pose_{Current} = Start\_Pose + (Current\_Index \times Step\_Delta)$。
    -   **MCSP 索引控制**: 调度器不按顺序递增索引，而是按照 MCSP 策略（如 Step Size = 8）跳跃式生成索引 (0, 8, 16...)。
2.  **Stall (阻塞) 机制**:
    -   SAS 实时监控所有 16 个 S_COPU 的 `core_ready_i` 信号。
    -   **流控**: 如果目标 S_COPU 的 `Ready` 为低（忙碌/队列满），SAS 的生成器必须 **暂停 (Stall)** 该通道的 Pose 计算与发送，直到 `Ready` 恢复为高。
3.  **动态剪枝**: 如果 S_COPU 提前返回了结果（例如在 Feasibility 模式下发现了碰撞），SAS 将立即停止为该 Motion 生成后续 Pose，避免无效计算。

### 3.3 结果处理与映射 (Result Processing)
1.  **计算粒度**: 下游 S_COPU 的计算对象是**一整个 Motion**。它在内部处理接收到的 Pose 流，并在得出最终结论后返回一个布尔值。
2.  **结果位图 (Result Bitmap)**:
    -   SAS 内部维护一个 **32-bit 结果寄存器** (`REG_COLLISION_BITMAP`)。
    -   **低 16 位 [15:0]** 直接映射 16 个 Motion 的检测结果：第 $i$ 位为 '1' 表示第 $i$ 个 Motion **发生碰撞**，为 '0' 表示 **安全**。
    -   上位机只需读取一次该寄存器即可获取所有任务的状态。
3.  **复位与 Flush**:
    -   当触发“早期退出”条件（如 Feasibility 模式下发现碰撞）时，SAS 会拉高全局 `flush_o` 信号。
    -   该信号指示所有 S_COPU 立即清空其内部排队的 Pose 任务，并重置流水线，准备接收下一组任务。

---

## 4. 接口定义 (Interface Description)

### 4.1 系统侧接口 (System Interface) - AXI4-Lite
SAS 仅使用 AXI-Lite 总线与上位机交互，兼顾控制与数据传输。

**寄存器映射 (Register Map)**:
-   `REG_CTRL` (RW): 启动(Start)、模式选择(Mode)、步长(Step Size)、软复位(Soft Reset)。
-   `REG_STATUS` (RO): 忙(Busy)、完成(Done)、中断状态(IRQ Status)。
-   `REG_MOTION_ID` (RW): 当前写入数据的 Motion 索引 (0~15)。
-   `REG_START_POSE` (WO): 起始姿态向量写入端口。
-   `REG_STEP_DELTA` (WO): 增量向量写入端口。
-   `REG_POSE_COUNT` (RW): 点数 $N$。
-   `REG_COLLISION_BITMAP` (RO): **结果寄存器**。低 16 位表示 16 个 Motion 的碰撞状态。

**中断 (Interrupt)**:
-   `irq_o`: 高电平有效。当 Group 完成或触发早期退出时拉高，通知 CPU 读取结果。

### 4.2 加速单元侧接口 (S_COPU Interface)
SAS 作为 Master，连接 N=16 个 S_COPU Slaves。

**SAS -> S_COPU (分发)**:
-   `task_valid_o[15:0]`: 任务触发信号 (Per Core)。
-   `task_data_o`: 当前生成的 Pose 关节角度数据 (Shared Bus or 16 Buses)。
-   `flush_o`: **全局清除信号**。高电平有效，强制清空 S_COPU 队列。

**S_COPU -> SAS (反馈)**:
-   `core_ready_i[15:0]`: 状态反馈。1=Ready, 0=Busy (触发 SAS Stall)。
-   `res_valid_i[15:0]`: 结果有效脉冲。表示该 Motion 计算结束。
-   `res_data_i[15:0]`: 1-bit 最终碰撞结果 (1=Collision, 0=Safe)。

# Spatially Aware Scheduler (SAS) 规格说明

## 1. 概述 (Overview)
**Spatially Aware Scheduler (SAS)** 是 S-COPU 加速器的中央调度引擎，负责处理碰撞检测中的粗粒度并行（Coarse-grained parallelism）。它通过管理运动规划任务的分发，充分利用机器人运动与环境的空间局部性（Spatial Locality）来最大化计算能效。

### 1.1 功能定义
SAS 接收上位机通过系统总线下发的**运动规划任务 (Motion Planning Tasks)**。
-   **输入数据**: 上位机提供 Motion 的**元数据 (Metadata)**，包括起始姿态、步进增量和总点数。
-   **调度目标**: SAS 将这些 Motion 映射到下游的 **S_COPU 阵列**（最大支持 16 并行），通过硬件实时插值生成具体的 Pose 关节角度，并根据调度策略流式分发。

### 1.2 核心策略：MCSP
SAS 实现 **多运动粗步长调度策略 (MCSP - Multi-motion Coarse-step Scheduling Policy)**：
1.  **多运动并行 (Inter-motion parallelism)**: 同时调度最多 16 个独立的 Motion。SAS 采用动态分发机制，根据 S_COPU 核心的实时空闲状态灵活分配任务，支持 Motion 数量与核心数量的不对等场景。
2.  **运动内粗步长采样 (Intra-motion CSP)**: 在单个 Motion 内部，SAS 根据 **Step Size** 参数，以跳跃的方式（如索引 0, 8, 16...）生成并发送 Pose。这种“由粗到细”的策略能更早探测到碰撞，从而实现快速剪枝。

---

## 2. 操作模式 (Function Modes)
SAS 的工作模式通过内部 **AXI-Lite 寄存器** 配置，支持以下三种模式以适应运动规划算法的不同阶段：

### 2.1 可行性测试模式 (Feasibility Test Mode)
-   **目的**: 验证一组 Motion 是否**全部安全**。
-   **终止条件**: 一旦组内任何一个 Motion 报告“发生碰撞 (Collision)”，SAS 立即停止所有生成器的调度，触发 **Flush** 信号清除所有 S_COPU 内部队列，并拉高中断报告失败。

### 2.2 连通性测试模式 (Connectivity Test Mode)
-   **目的**: 在多条备选路径中寻找**至少一条可行路径**（常用于路径优化或捷径算法）。
-   **终止条件**: 一旦组内任何一个 Motion 被判定为“无碰撞 (Safe)”（即该 Motion 的所有离散采样点均检测完毕且无碰撞），SAS 立即停止调度并触发 **Flush** 信号中止其他 Motion 的检测，报告成功。

### 2.3 完整测试模式 (Complete Test Mode)
-   **目的**: 获取 Group 内所有 Motion 的详尽碰撞检测结果。
-   **终止条件**: 仅在 Group 内所有 Motion 的所有离散采样点均检测完毕后结束，不进行早期退出。

---

## 3. 微架构设计 (Microarchitecture)

### 3.1 数据接收与存储
1.  **输入模型 (Bulk Write)**: 为了最大化总线效率，上位机不再通过独立寄存器逐一配置 Motion。相反，SAS 内部的元数据 SRAM 被映射到系统地址空间。上位机一次性连续写入 16 个 Motion 的元数据包。
    -   **元数据包结构**: 每个槽位包含 `Start_Pose` (起始姿态向量), `Step_Delta` (增量向量) 和 `Pose_Count` (总点数 $N$)。
    -   **自动索引**: Motion ID (0~15) 由其在 SRAM 中的写入顺序/地址偏移自动决定，无需显式指定。
2.  **片上存储管理**: SAS 内部集成约 2.56 KB 的 SRAM。它被划分为 16 个元数据槽位。每个槽位除了存储上位机输入的元数据外，还包含由硬件维护的**当前生成的索引进度 (Current Index)**。
3.  **动态资源管理**: SAS 内部维护一个 **空闲核心池 (Free Core Pool)**。该池以 FIFO 或位图形式记录当前哪些物理 S_COPU 核心处于 `Ready` 状态且未被占用。

### 3.2 动态调度逻辑 (CD Query Generator)
本模块是 SAS 的控制核心，负责将 Motion 任务实时分发给其下辖的各个 S_COPU。

#### 3.2.1 简易动态调度器 (Simple Dynamic Scheduler)
为了降低硬件复杂度并最大化资源利用率，SAS 采用基于组合逻辑的 **动态分发策略**。
-   **状态监控**: 调度器实时监听下辖 16 个 S_COPU 的 `busy_o[15:0]` 状态信号。
-   **空闲判定**: S_COPU $i$ 的空闲状态定义为 `Ready[i] = ~busy_o[i]`。
-   **调度逻辑**:
    1.  **FFR 分配**: 采用 **Find-First-Ready (FFR)** 组合逻辑电路，在 `Ready` 位图中搜索第一个为 '1' 的索引作为 `Target_ID`。
    2.  **动态绑定**: 当元数据 SRAM 中存在待处理（Pending）的 Motion 且存在空闲 S_COPU 时，调度器在 **Motion Start** 时刻执行绑定。
    3.  **锁定机制**: 在 Motion 执行期间，被绑定的 S_COPU 会因接收任务而使 `busy_o` 变高，调度器自动将其从空闲池中移除，直到该 S_COPU 完成整个 Motion 的检测并返回结果。
-   **Stall 行为**: 若所有下辖 S_COPU 均忙碌（即 `&busy_o == 1`），调度器进入 **Stall** 状态，挂起后续 Motion 的分配。

#### 3.2.2 插值生成流水线 (Interpolator Pipeline)
生成器包含 $N$ 个（与 SAS 下辖的 S_COPU 数量一致，例如 16）并行的插值通道。
-   **并行架构**: 硬件实现了 $N$ 套完全独立的插值逻辑。每个通道负责为一个活跃的 Motion 生成 Pose 序列。
-   **独占绑定 (Exclusive Binding)**:
    -   当调度器决定处理某个 Motion 时，它会将该 Motion **唯一地** 分配给一个空闲的插值通道 $k$，该通道直接驱动物理接口 $S\_COPU_k$。
    -   在整个 Motion 的生命周期内（从 Start 到 End），该 Motion 的所有 Pose 计算和分发均由插值通道 $k$ 独占负责。这种 1:1 的硬绑定确保了运动路径数据流的完整性。
-   **流水线操作**:
    -   **Stage 1 (Fetch & Compute)**: 从 SRAM 读取该 Motion 的元数据，根据 MCSP 策略计算当前 `Pose`。
    -   **Stage 2 (Dispatch)**: 将计算好的 Pose 数据通过对应的 `rx_data` 总线推送到绑定核心 $S\_COPU_k$。若对应 S_COPU 忙 (`rx_ready[k]=0`)，该通道流水线暂停。

#### 3.2.3 任务发布迭代器 (Motion Issue Iterator)
SAS 采用一个基于 **运动状态寄存器 (`REG_MOTION_STATUS`)** 的轻量级迭代逻辑。该寄存器集中管理所有 16 个 Motion 的生命周期。

-   **状态寄存器定义 (32-bit)**:
    -   每 2 位对应一个 Motion ID (Bit[2i+1:2i])。
    -   编码：`00: PENDING` (待分配), `01: ACTIVE` (执行中), `10: DONE` (已完成), `11: Reserved`。
-   **迭代器逻辑**:
    1.  **扫描**: 迭代器逐对扫描寄存器中的状态位。
    2.  **触发**: 若发现 `00 (PENDING)` 且 FFR 调度器指示有空闲 S_COPU，则立即建立绑定。
    3.  **状态迁移**: 硬件自动将该槽位更新为 `01 (ACTIVE)`。
    4.  **回收**: 当 S_COPU 返回 `valid_o` 时，RPU 将状态写回为 `10 (DONE)`。
-   **优势**: 该设计允许迭代器仅通过位移和掩码操作即可快速定位任务，无需频繁读写 SRAM 元数据区。

### 3.3 结果处理与映射 (Result Processing)
本模块负责回收 S_COPU 阵列的计算结果，维护全局碰撞位图，并根据操作模式做出提前终止决策。

#### 3.3.1 结果监视与回溯 (Result Monitor & Back-tracing)
为了支持动态分配，RPU 必须能够准确将物理核心返回的异步结果归属到对应的 Motion 任务。
-   **核心映射表 (Binding Scoreboard)**: 内部维护 16 个寄存器槽位，记录当前 `Core_ID[j]` 正在执行哪个 `Motion_ID[i]`。
    -   该映射关系在调度阶段（Generator 成功握手 `rx_valid[j]` 时）写入。
-   **并行监听逻辑**: 
    -   RPU 每个时钟周期并发采样 16 个核心的 `valid_o[15:0]` 状态位。
    -   若检测到 `valid_o[j] == 1`，逻辑电路立即执行以下操作：
        1.  **取值**: 采样 `collision_o[j]`。
        2.  **回溯**: 根据 $j$ 查询映射表，提取目标 $i$。
        3.  **提交**: 将结果更新至全局位图的第 $i$ 位。
        4.  **释放**: 清除映射表中核心 $j$ 的占用状态，触发 `busy_o[j]` 转为 '0'（空闲）。
-   **冲突处理**: 若同一周期有多个核心返回结果，位图更新采用并行写入逻辑（每一位独立）。


#### 3.3.2 位图更新逻辑 (Bitmap Update)
RPU 维护两组核心位图寄存器，用于实时记录批次执行状态：
-   **碰撞结果位图 (`REG_COLLISION_BITMAP`)**: 32-bit 寄存器。
    -   **位映射**: `Bit[i]` 严格对应元数据 SRAM 中的第 $i$ 个槽位（即 `Task ID i`）。
    -   **更新逻辑**: 当回溯确认核心 $j$ 完成了任务 $i$ 且检测到碰撞时，`REG_COLLISION_BITMAP[i]` 被置为 '1'。
    -   **粘滞特性**: 该寄存器在批次运行期间仅支持从 '0' 到 '1' 的单向翻转，除非触发全局软复位。
-   **状态回写**: 无论碰撞与否，只要核心 $j$ 返回 `valid_o` 脉冲，RPU 立即将 `REG_MOTION_STATUS` 中对应的 2-bit 字段更新为 `10 (DONE)`。
-   **用途**: 用于判定批次是否真正结束（当 `REG_MOTION_STATUS` 中所有活跃位对均为 `10` 时）。
-   **并行写入支持**: 硬件电路支持多核心在同一周期返回结果，通过独立的 Bit-set 逻辑实现无冲突更新。

#### 3.3.3 早期退出控制器 (Early-Exit Controller)
判定逻辑根据 `REG_CTRL.Mode` 动态切换：
-   **可行性模式 (Feasibility)**: 
    -   条件：`(REG_COLLISION_BITMAP & (REG_MOTION_STATUS 位过滤)) != 0` (只要有一个碰撞)。
    -   动作：立即触发 **Global_Stop**。
-   **连通性模式 (Connectivity)**: 
    -   条件：出现任何一个 `10 (DONE)` 且对应 `COLLISION_BITMAP` 为 '0'。
    -   动作：立即触发 **Global_Stop**。
-   **Global_Stop 序列**:
    1.  通知 **CD Query Generator** 锁定所有插值状态机。
    2.  向 16 个 S_COPU 发送全局 **soft_rst_i** 脉冲，清除其内部在途数据。
    3.  拉高中断信号 `irq_o`。

#### 3.3.4 中断与状态维护
RPU 负责更新 `REG_STATUS` 寄存器并驱动物理中断引脚。
-   **BUSY 状态逻辑**: 
    -   当上位机写 `REG_CTRL.Start` 时，`BUSY` 立即置为 '1'。
    -   直到所有活跃任务对应的 `REG_MOTION_STATUS` 均为 `10` 或收到 `Global_Stop` 脉冲时，`BUSY` 自动清除为 '0'。
-   **DONE 状态逻辑**:
    -   当 `BUSY` 从 '1' 翻转为 '0' 时（由于全完成或早期退出），`DONE` 位被置为 '1'。
    -   该位保持直到上位机写入 `REG_CTRL.Soft_Reset` 或清除中断位。
-   **中断生成 (IRQ Logic)**:
    -   触发条件：当 `DONE` 位的上升沿到来时，硬件自动拉高 `irq_o` 信号。
    -   屏蔽机制：若 `REG_INT_MASK` 被配置为屏蔽，则仅更新状态位，不驱动引脚。
    -   响应流程：上位机收到中断后，首先读取 `REG_COLLISION_BITMAP` 获取结果位图，随后复位 SAS。


---

## 4. 地址空间分配 (Address Space Allocation)

SAS 模块（作为系统顶层接口）占用系统总线上的 **64KB** 地址空间 (16-bit Address Width)。该空间被划分为控制寄存器区、下层子模块配置区以及运动任务元数据存储区。

### 4.1 全局地址映射 (System Address Map)
| 地址范围 (Hex) | 区域名称 | 大小 | 描述 |
| :--- | :--- | :--- | :--- |
| `0x0000 - 0x0FFF` | **SAS CSR Region** | 4KB | SAS 全局控制与状态寄存器、结果位图。 |
| `0x1000 - 0x10FF` | **SGU LLUT** | 256B | Link Look-Up Table。配置 Link 与球体存储的映射关系。 |
| `0x1100 - 0x14FF` | **SGU URDF Params** | 1KB | 机器人运动学参数 (Rotation/Translation per link)。 |
| `0x1500 - 0x1FFF` | **SGU Sphere Geom** | 2.75KB | 局部坐标系下的球体几何参数 (x, y, z, r)。 |
| `0x2000 - 0x2FFF` | **DEM Area (Map)** | 4KB | **[广播]** 映射到所有 CECDU 的本地环境存储器。用于加载 Octree 地图数据。 |
| `0x3000 - 0x3FFF` | **CHT Memory** | 4KB | **[调试/初始化]** 映射到碰撞历史表 (Collision History Table)。支持读写所有 Bank。 |
| `0x4000 - 0x41FF` | **Motion Metadata** | 512B | **[SAS SRAM]** 16 个运动任务的紧凑元数据存储区。 |
| `0x4200 - 0xFFFF` | *Reserved* | - | 保留区域。 |

### 4.2 运动元数据存储区 (Motion Metadata SRAM)
该区域 (`0x4000` 起始) 采用紧凑打包格式存储 16 个 Motion 的参数。每个 Motion 占用固定的 **32 Bytes (0x20)** 槽位。
-   **Motion ID 映射**: `Motion_ID = (Address - 0x4000) / 0x20`。范围 0~15。

**紧凑槽位结构 (Compact Slot Layout)**:
| 槽内偏移 | 字段名 | 位宽 | 描述 |
| :--- | :--- | :--- | :--- |
| `0x00 - 0x0D` | **Start_Pose** | 112-bit | 起始关节角度向量 (Packed 7x16-bit)。 |
| `0x0E - 0x1B` | **Step_Delta** | 112-bit | 步进增量向量 (Packed 7x16-bit)。 |
| `0x1C - 0x1D` | **Pose_Count** | 16-bit | 该 Motion 的采样点总数 $N$。 |
| `0x1E - 0x1F` | **motion_id** | 16-bit | 运动路径标识符（由上位机定义，用于结果追溯）。 |

---

## 5. 接口定义 (Interface Description)

### 5.1 核心寄存器映射 (CSR Map)
| 偏移地址 | 寄存器名 | 类型 | 描述 |
| :--- | :--- | :--- | :--- |
| `0x00` | `REG_CTRL` | RW | Bit[0]: Start (写 1 触发), Bit[2:1]: Mode, Bit[7:3]: Step Size, Bit[31]: Soft Reset。 |
| `0x04` | `REG_STATUS` | RO | Bit[0]: Busy, Bit[1]: Done, Bit[2]: IRQ_Active。 |
| `0x08` | `REG_COLLISION_BITMAP` | RO | **碰撞结论位图 [15:0]**。第 $i$ 位表示任务 $i$ 是否检测到碰撞。 |
| `0x0C` | `REG_MOTION_STATUS` | RO | **全任务状态机 [31:0]**。每 2 位表示一个任务的状态 (00:待处理, 01:执行中, 10:已结束)。 |

### 5.2 下行计算接口 (To S_COPU Array)
SAS 作为 Master，连接 N=16 个物理 S_COPU (CECDU) 核心。

**SAS -> S_COPU (控制与数据总线)**:
-   `rx_valid[15:0]`: 针对 16 个核心的独立任务触发信号。
-   `rx_data`: 包含生成的 Pose 关节角度数据包 (`joint_angles_t`)。
-   `soft_rst_i`: **全局复位/清除信号**。用于早期退出时清空核心内部队列。
-   `scopu_en_i`: 核心使能控制。

**S_COPU -> SAS (状态与结果总线)**:
-   `rx_ready[15:0]`: 指示各核心是否可接收下一个 Pose。
-   `busy_o[15:0]`: 核心忙闲指示。SAS 调度器根据此信号分配 Motion。
-   `valid_o[15:0]`: 结果有效脉冲。表示该核心已完成当前 Motion 的所有检测。
-   `collision_o[15:0]`: 1-bit 最终碰撞状态结果 (1=Collision, 0=Safe)。

### S-COPU Hardware Architecture Specification (Outline)

------

# 1. Document Control (文档控制)

## 1.1 Revision History (版本历史)

| **Version** | **Date**   | **Author** | **Description of Changes**                                   |
| ----------- | ---------- | ---------- | ------------------------------------------------------------ |
| **v0.1**    | 2025-09-01 | lanhui     | Initial Draft. Defined basic concept of S-COPU.              |
| **v0.5**    | 2025-10-15 | lanhui     | Added detailed microarchitecture for CDU and Predictor. Defined Linear Octree format. |
| **v0.9**    | 2025-12-01 | lanhui     | Integrated QUU with probabilistic update policy. Finalized 2-stage pipeline timing. |
| **v1.0**    | 2025-12-22 | lanhui     | **Current Release**. Complete specification including System Integration and Verification Strategy. |

## 1.2 Scope (文档范围)

本文档详细定义了 S-COPU (Safety-Critical Co-Processor Unit) 的硬件架构规格。

涵盖范围包括：

- 顶层系统架构与接口定义。
- 内部子模块（Predictor, Dispatcher, CDU, QUU）的微架构设计。
- 数据结构（Linear Octree, CHT）的物理存储格式。
- 针对 28nm ASIC 及 FPGA 原型的实现与验证策略。

本文档**不**包含：

- 上层驱动程序的源代码实现细节。
- PCB 板级设计与电源管理电路。

------

# 2. Introduction & Overview (项目概述)

## 2.1 Problem Statement (问题陈述)

在现代机器人自主导航与机械臂运动规划（Motion Planning）中，**碰撞检测 (Collision Detection)** 是计算密集的瓶颈环节。

- **计算瓶颈**: 采样算法（如 RRT*, PRM）需要执行成千上万次几何求交测试，占据了规划周期的 80%~90% 时间。
- **架构失配**: 传统的通用处理器 (CPU) 在处理这种海量、随机且非结构化的几何数据时，面临严重的缓存失效 (Cache Miss) 和分支预测失败 (Branch Misprediction) 问题。
- **能效挑战**: 现有的 GPU 加速方案虽然吞吐量高，但功耗巨大且延迟（Latency）不可控，难以满足嵌入式机器人的实时性与能效要求。

## 2.2 Solution: S-COPU (解决方案)

**S-COPU** 是一款专为机器人运动规划设计的 **领域专用架构 (DSA) 协处理器**。它通过软硬协同设计，将复杂的几何运算卸载至专用的硬件流水线上。

S-COPU 的核心设计理念是：

1. **利用时间相干性 (Exploiting Temporal Coherence)**: 机器人运动是连续的。利用 **CHT (Collision History Table)** 记忆上一帧的危险区域，大幅减少冗余计算。
2. **MIMD 并行集群**: 针对八叉树遍历的不确定性，采用多指令多数据 (MIMD) 架构，彻底消除 SIMD 架构中的分支发散 (Branch Divergence) 问题。
3. **近似计算优化**: 采用 **Q2.14 定点数算术** 和 **去开方化 (Square-Root-Free)** 算法，在保证安全精度的前提下，将能效比提升 2-3 个数量级。

## 2.3 High-Level Architecture (顶层架构概览)

S-COPU 作为一个 AXI 从设备挂载于系统总线上，内部包含三个主要处理阶段：

1. **Front-End (Predictor & Dispatcher)**:
   - 负责任务接收、基于历史的快速推断以及负载均衡分发。
2. **Execution Core (CDU Cluster)**:
   - **4x Parallel Cores**: 物理独立的计算核心，运行频率高达 800MHz。
   - **Distributed Environment Memory (DEM)**: 每个核心拥有专属的 768 Bytes (256 * 24 bit) SRAM 用于存储压缩的环境地图，确定的 1 周期访问延迟。
3. **Back-End (Collector & QUU)**:
   - 负责结果聚合、中断生成以及 CHT 的闭环更新。

## 2.4 Key Specifications (关键技术指标)

| **Feature**       | **Specification**          | **Note**                   |
| ----------------- | -------------------------- | -------------------------- |
| **Architecture**  | MIMD, 4 Cores              | Out-of-Order Execution     |
| **Map Format**    | Linear Octree (Compressed) | 24-bit Node, Dadu-P Style  |
| **Precision**     | 16-bit Fixed-Point (Q2.14)  | $\epsilon \approx 0.06mm$  |
| **Max Frequency** | **800 MHz** (ASIC 28nm)    | **250 MHz** (FPGA Zynq)    |
| **Memory Size**   | **~8.2 KB** Total SRAM     | SGU(0.5)+CHT(4)+CDU(3)+FIFOs(0.7)|
| **Throughput**    | **> 400 MQPS** (Est.)      | Million Queries Per Second |
| **Power Target**  | **< 50 mW**                | High Energy Efficiency     |
| **Interface**     | AXI4-Lite + Interrupt      | Easy SoC Integration       |

# 3. Interface Description (顶层接口描述)
本章定义 S-COPU 顶层模块 (`s_copu_top`) 的外部接口信号。系统接口划分为五个主要功能组：全局信号、AXI4-Lite 配置接口、数据输入流接口、结果输出接口以及环境存储器接口。

## 3.1 Global Signals (全局信号)

全局时钟与复位信号驱动整个 S-COPU 核心逻辑。

| Signal Name | Direction | Width | Description |
| --- | --- | --- | --- |
| `clk` | Input | 1 | **System Clock**. 全局主时钟。ASIC 目标频率 800 MHz，FPGA 建议 250 MHz。 |
| `rst_n` | Input | 1 | **Active Low Asynchronous Reset**. 异步复位信号，低电平有效。复位时 FSM 回归 IDLE 状态，所有 Valid 信号拉低。 |

## 3.2 Control & Configuration Interface (控制与配置接口)

S-COPU 作为一个从设备 (Slave) 挂载在系统总线上，通过 **AXI4-Lite (AMBA AXI4-Lite)** 协议进行参数配置（如 CHT 阈值、启动控制）和状态读取。

| Signal Name | Direction | Width | Description |
| --- | --- | --- | --- |
| `s_axi_awaddr` / `s_axi_araddr` | Input | 32 | **Write/Read Address**. AXI4-Lite 地址通道，地址对齐为 32-bit。 |
| `s_axi_awvalid` / `s_axi_arvalid` | Input | 1 | **Address Valid**. 主设备地址通道有效指示。 |
| `s_axi_awready` / `s_axi_arready` | Output | 1 | **Address Ready**. 从设备准备接收地址。 |
| `s_axi_wdata` | Input | 32 | **Write Data**. 写数据总线。 |
| `s_axi_wstrb` | Input | 4 | **Write Strobes**. 对应写字节使能。 |
| `s_axi_wvalid` | Input | 1 | **Write Valid**. 写数据有效指示。 |
| `s_axi_wready` | Output | 1 | **Write Ready**. 从设备准备接收写数据。 |
| `s_axi_bresp` | Output | 2 | **Write Response**. 写响应 (OKAY/SLVERR)。 |
| `s_axi_bvalid` | Output | 1 | **Write Response Valid**. 写响应有效指示。 |
| `s_axi_bready` | Input | 1 | **Write Response Ready**. 主设备准备接收写响应。 |
| `s_axi_rdata` | Output | 32 | **Read Data**. 读数据总线。 |
| `s_axi_rresp` | Output | 2 | **Read Response**. 读响应 (OKAY/SLVERR)。 |
| `s_axi_rvalid` | Output | 1 | **Read Valid**. 读数据/响应有效指示。 |
| `s_axi_rready` | Input | 1 | **Read Ready**. 主设备准备接收读数据/响应。 |

## 3.3 Data Input Interface (数据输入接口)

该接口用于接收机器人的实时姿态数据（关节角度）。采用基于流的 **Valid/Ready** 握手协议，支持反压 (Back-pressure)。

| Signal Name | Direction | Width | Description |
| --- | --- | --- | --- |
| `rx_valid` | Input | 1 | **Input Valid**. 指示 `rx_data` 总线上的数据有效。 |
| `rx_ready` | Output | 1 | **Input Ready**. 指示 S-COPU 内部 FIFO 未满，可以接收新数据。仅当 `rx_valid` && `rx_ready` 同时为高时，数据传输成功。 |
| `rx_data` | Input | 112 | **Joint Angles Payload**. 包含 7 个关节角度数据 (7-DOF)。<br />格式: Packed Array `[6:0][15:0]` (Q3.13 Fixed Point)。<br />Width Calculation: $7 \times 16 = 112$ bits |
| `rx_user` | Input | 8 | **User Sideband (Optional)**. 用户自定义边带信号，可用于传递 Frame ID 或 Trajectory ID，用于结果匹配。 |

## 3.4 Data Output Interface (结果输出接口)

该接口向主机或下游处理单元输出碰撞检测结果。S-COPU 会在处理完一个姿态的所有球体后输出最终结论。

| Signal Name | Direction | Width | Description |
| --- | --- | --- | --- |
| `tx_valid` | Output | 1 | **Output Valid**. 指示碰撞检测结果有效。 |
| `tx_ready` | Input | 1 | **Output Ready**. 下游模块准备好接收结果。 |
| `tx_data` | Output | 32 | **Result Packet**. 结果数据包。<br>`[0]`: `is_collision` (1=碰撞, 0=安全)<br>`[31:1]`: Reserved / Debug Info |
| `tx_user` | Output | 8 | **User Sideband**. 透传输入的 `rx_user` 信号，用于数据对齐。 |
| `irq_o` | Output | 1 | **Interrupt Request**. 电平触发中断信号。当检测到碰撞或一批任务完成时拉高 (可配置)。 |

## 3.5 Environment Map Load Interface (Map Configuration)

由于环境存储器 (Distributed Environment Memory, DEM) 是集成在每个 CDU 核心内部的私有 SRAM，本接口**不作为**顶层物理引脚直接暴露，而是逻辑上映射到 **3.2 Control & Configuration Interface** 的地址空间中。

Host 通过 AXI4-Lite 总线将预处理好的 Linear Octree 数据写入 S-COPU 的内部缓冲区，S-COPU 控制器随后自动将数据广播并装载到所有 CDU Core 的 DEM 中。

| Logical Function | Implementation | Description |
| --- | --- | --- |
| **Map Loading** | via `s_axi_wdata` | 环境地图数据通过 AXI 写操作载入。映射到顶层地址空间的 DEM 段（绝对地址见 3.6 节）。 |
| **Broadcasting** | Internal Logic | 写入的数据会被内部控制器同时分发到 4 个 Core 的 DEM 副本中，确保环境视图一致。 |

*(注：原 `env_mem_*` 物理接口已被移除，以匹配 DEM 的分布式内部架构。)*

## 3.6 System Address Map (系统地址映射)

S-COPU 作为 AXI4-Lite Slave 占用系统总线上的 64KB 地址空间 (16-bit Address Width)。为了避免配置冲突，内部子模块被映射到互不重叠的地址段。

| **Address Range (Hex)** | **Region Name** | **Description** |
| :--- | :--- | :--- |
| `0x0000 - 0x0FFF` | **Global CSR** | 全局控制与状态寄存器 (Control, Status, IRQ, Performance Counters)。 |
| `0x1000 - 0x1FFF` | **SGU Configuration** | 机器人模型配置区域。<br> - `0x1000 - 0x107F`: Sphere Geometry SRAM (Offset 0x000)<br> - `0x1100 - ...`: DH Parameters (Offset 0x100) |
| `0x2000 - 0x2FFF` | **DEM Area** | 分布式环境存储器 (Distributed Environment Memory) 映射区。<br> - 支持最大 4KB 的 Octree 数据加载。 |
| `0x3000 - 0xFFFF` | *Reserved* | 保留区域。 |

> **Design Note**: 
> 1. 上表中的地址为相对于 S-COPU 基地址 (Base Address) 的偏移。
> 2. SGU 模块接收的 `cfg_addr_i` 为去除基地址 `0x1000` 后的 **Local Offset**。

## 3.7 Global CSR Details (全局寄存器详解)

Global CSR 位于基地址 `0x0000`，用于控制 S-COPU 的运行模式、监控状态以及处理中断。所有寄存器均为 32-bit 宽度，且支持字节选通 (Byte Strobes)。

| **Offset** | **Name** | **Type** | **Reset** | **Description** |
| :--- | :--- | :--- | :--- | :--- |
| `0x000` | `G_CTRL` | RW | `0x0000_0000` | **Control Register**<br>`[0] SCOPU_EN`: 1 = Enable Core, 0 = Stop/Pause.<br>`[1] SOFT_RST`: Write 1 to trigger soft reset (self-clearing).<br>`[2] IRQ_EN`: Master Interrupt Enable.<br>`[3] CHT_UPDATE`: 1 = Enable CHT Update Mode.<br>`[31:4]`: Reserved. |
| `0x004` | `G_STATUS` | RO/W1C | `0x0000_0000` | **Status Register**<br>`[0] BUSY`: 1 = Pipeline is active.<br>`[1] DONE`: 1 = Batch processing complete (Write 1 to Clear).<br>`[2] COLLISION`: 1 = Collision detected (Write 1 to Clear).<br>`[3] ERROR`: 1 = Internal Error (FIFO Overflow etc.) (W1C). |
| `0x008` | `G_RESULT` | RO | `0x0000_0000` | **Result Register**<br>`[0] IS_COLL`: 1 = Collision confirmed.<br>`[15:4] COLL_ID`: ID of the first colliding sphere.<br>`[31:16]`: Reserved. |
| `0x00C` | `G_INT_MASK` | RW | `0x0000_0000` | **Interrupt Mask**<br>`[0] M_DONE`: Mask 'Done' IRQ.<br>`[1] M_COLL`: Mask 'Collision' IRQ.<br>`[2] M_ERR`: Mask 'Error' IRQ. |
| `0x010` | `G_PERF_CNT` | RO | `0x0000_0000` | **Cycle Counter**<br>Running cycle count since `SCOPU_EN` asserted. |
| `0x0FC` | `G_VERSION` | RO | `0x0100_0000` | **Version ID**<br>Returns hardware version (e.g., v1.0). |

---

### 设计备注 (Design Notes):

1. **Back-pressure Handling**: 模块内部必须实现 Skid Buffer 或 FIFO。当 `tx_ready` 为低时，S-COPU 必须暂停流水线，这将反向传递导致 `rx_ready` 拉低。
2. **Throughput Matching**: 输入接口的带宽 (224-bit/cycle) 远高于处理速度 (S-COPU 需要多个周期处理一个 Pose)，因此 `rx_ready` 在大多数周期可能为低电平，这是正常行为。
3. **Coordinate System**: 所有输入关节角度假定符合 DH 参数定义，内部计算将在世界坐标系 (World Frame) 下进行。

------

# 4. Global Data Structures (全局数据结构)

本章规范了 S-COPU 硬件加速器中使用的数值表示、系统常量以及模块间通信的标准化数据包格式。这些定义直接映射到 RTL 设计中的 `scopu_pkg.sv` 文件。

## 4.1 Numerical Representation (数值表示)

为了在保持必要计算精度的同时最小化硬件面积和功耗，S-COPU 核心数据通路主要采用 **16-bit 定点数** 格式，但针对不同物理量使用了不同的定点配置。

### 1. Position & Geometry (主要格式)
用于所有笛卡尔空间坐标、半径及距离计算。

- **Format**: **Q2.14** (Signed 2's Complement).
- **Structure**:
  - **Bit [15]**: Sign bit (符号位).
  - **Bit [14]**: Integer part (整数部分, Range $\pm 1$).
  - **Bits [13:0]**: Fractional part (小数部分, Precision $1/16384 \approx 6.1 \times 10^{-5}$).
- **Physical Meaning**:
  - Distance/Position: **Meter (m)**. (Range: $\pm 2m$, Precision: $\approx 0.06mm$).

### 2. Joint Angles (输入格式)
用于输入的关节角度数据，以提供更高的角分辨率。

- **Format**: **Q3.13** (Signed 2's Complement).
- **Range**: $[-4, 4)$ Radian (覆盖 $\pm \pi$ 及略宽范围).
- **Precision**: $2^{-13} \approx 0.00012$ rad ($\approx 0.007^\circ$).

### 3. Internal Rotation Matrices (内部格式)
用于 FK Engine 内部的旋转矩阵计算。

- **Format**: **Q2.14** (Signed 2's Complement).
- **Range**: $[-2, 2)$ (足以表示 $\sin/\cos$ 的 $[-1, 1]$ 范围).

> **Design Note**: 选择 Q2.14 格式是为了适配机器人紧凑的工作空间（通常 $< 1.8m$），并提供亚毫米级的碰撞检测分辨能力（优于 0.1mm）。这比 Q2.14 提供了更高的精度，且足以覆盖机械臂活动范围。

## 4.2 System Parameters (系统参数)

以下常量定义了硬件的规模和资源限制。

| **Parameter Name** | **Value** | **Description**                                              | **Reference** |
| ------------------ | --------- | ------------------------------------------------------------ | ------------- |
| `PARALLELISM (P)`  | **4**     | 核心流水线的并行通道数。SGU、Predictor 和 CDU 均以此并行度运行。 | User Req      |
| `MAX_SPHERES`      | **64**    | 机器人模型支持的最大球体数量。                               | User Req      |
| `MAX_LINKS`        | **16**    | 支持的最大刚体连杆数量。                                     | Generic       |
| `CHT_DEPTH`        | **4096**  | 碰撞历史表 (CHT) 的条目深度 (4KB Total / 8-bit entry)。      | Source 1      |
| `SRAM_WIDTH`       | **256**   | 局部几何 SRAM 的物理位宽，用于单周期提供 4 个球体数据。      | Optimization  |

## 4.3 Interface Packet Definitions (接口数据包定义)

模块间通信采用 SystemVerilog `struct` 定义的标准数据包。

### 4.3.1 Input Data Packets (输入数据包)

#### 1. Joint Angles Packet (`joint_angles_t`)

用于顶层输入接口 `rx_data`，接收原始机器人状态。

```
typedef struct packed {
    logic [6:0][15:0] angles;    // 7-DOF Joint Angles (Q3.13)
} joint_angles_t;
// Total Width: 7 * 16 = 112 bits
```

#### 2. Pose Packet (`pose_t`)

由 **FK Engine** 输出给 **Transform Engine**，描述单个连杆在世界坐标系下的变换矩阵。

- **Note**: 虽然内部计算使用 16-bit，但为了兼容性，输入接口通常保留 32-bit 或由上游预处理为 16-bit。此处定义为适配内部逻辑的紧凑格式。



```
typedef struct packed {
    // Rotation Matrix (3x3), Row-Major
    logic [15:0] r00, r01, r02;
    logic [15:0] r10, r11, r12;
    logic [15:0] r20, r21, r22;
    // Translation Vector (3x1)
    logic [15:0] tx, ty, tz;
    // Meta Info
    logic [3:0]  padding;
    logic [3:0]  link_id;
} pose_t;
// Total Width: 12 * 16 + 8 = 200 bits
```

### 4.3.2 Sphere Geometry Packet (`sphere_geo_t`)

这是 S-COPU 内部最核心的数据流格式，贯穿 SGU -> Predictor -> Dispatcher。

```
typedef struct packed {
    logic [15:0] cx, cy, cz;     // World Center (Q2.14)
    logic [15:0] radius_sq;      // Radius Squared (Q2.14, Unsigned)
    logic [5:0]  sphere_id;      // Global Sphere Index (0~63)
    logic [3:0]  link_id;        // Associated Link ID
    logic        valid;          // Valid Flag for Lane Masking
} sphere_geo_t;
// Total Width: 4*16 + 6 + 4 + 1 = 75 bits
```

### 4.3.3 Prediction Packet (`pred_packet_t`)

**Internal packet** used within Collision Predictor pipeline (Stage 2 to Stage 3).

```
typedef struct packed {
    sphere_geo_t geo;            // 原始几何信息 (83 bits)
    logic [7:0]  cht_score;      // CHT History Score
    logic        is_potential_coll; // 1 = Score >= Threshold
} pred_packet_t;
```

### 4.3.4 CDU Task Packet (`cdu_task_t`)

由 **Dispatcher** 发送给 **CDU (OOCD)**。仅包含 CDU 执行求交测试所需的最小数据集。

```
typedef struct packed {
  logic        valid;          // [79] 1 = valid task, 0 = bubble / invalid
  logic [8:0]  padding;        // [78:70] Reserved (Padding to align)
  logic [5:0]  sphere_id;      // [69:64] 用于结果回溯
  logic [15:0] radius_sq;      // [63:48] Radius Squared (Q2.14)
  logic [15:0] cz;             // [47:32] World Center Z (Q2.14)
  logic [15:0] cy;             // [31:16] World Center Y (Q2.14)
  logic [15:0] cx;             // [15:0]  World Center X (Q2.14)
} cdu_task_t;
// Effective payload: 71 bits (valid bits). Suggested physical alignment: 80 bits (10 bytes).
```

## 4.4 Environment Data Structures (环境数据结构)

定义存储在 **Environment SRAM** 中的八叉树 (Octree) 节点格式，适配 OOCD 架构。

### 4.4.1 Octree Node (`octree_node_t`)

- **Format**: **24-bit Word**

| **Bits**    | **Field**          | **Description**                                              | **Source Ref** |
| ----------- | ------------------ | ------------------------------------------------------------ | -------------- |
| `[23:8]`    | **`child_status`** | 16-bit 状态域。每 2 位表示一个子节点状态 (00:Empty, 01:Inner, 10:Leaf)。 | Dadu-P         |
| `[7:0]`     | **`child_base_idx`** | 子节点组的基地址 (8-bit 支持 256 内部节点)。                 | Dadu-P         |

> Addressing Logic:
>
> 若第 $k$ 个子节点的状态为 `01` (Inner Node)，则其物理地址为：
>
> Address = child_base_idx + PopCount_Inner(child_status[k-1:0])。

## 4.5 Output Result Packet (`result_t`)

用于 `tx_data` 接口，向 Host 报告检测结果。

```
typedef struct packed {
    logic        collision;       // 1 = 发生碰撞
    logic [30:0] padding;         // Reserved / Debug Info
} result_t;
```

# 5. Module Micro-architecture (子模块微架构详解)

------

## 5.1 Sphere Generation Unit (SGU)

SGU 是 S-COPU 流水线的第一级，负责将输入的机器人关节角度转换为所有覆盖球体在世界坐标系下的绝对坐标。它内部集成了 **正运动学 (Forward Kinematics, FK) 引擎** 和 **并行变换引擎**。

为了支持多种机器人构型并在运行时切换模型，局部几何参数存储在可配置的**片上 SRAM** 中，而非固化的 ROM。

### 5.1.1 Overview (概述)

SGU 的主要功能分为两个阶段：
1. **Forward Kinematics (FK)**: 接收 7-DOF 关节角度，根据预设的 DH 参数计算各连杆的世界位姿矩阵 (`pose_t`)。
2. **Parallel Rigid-Body Transform**: 接收位姿矩阵，并结合从 SRAM 读取的局部球体参数，计算出每个球体在世界坐标系下的绝对位置。

- **Input**: 关节角度流 (`joint_angles_t`) 和 局部几何配置数据 (Local Geometry Config)。
- **Core Operation**: 
  - $\mathbf{T}_{link} = FK(\theta_{1 \dots 7})$
  - $\mathbf{p}_{world} = \mathbf{R}_{link} \cdot \mathbf{p}_{local} + \mathbf{t}_{link}$
- **Throughput**: 设计目标为 **4 Spheres/Cycle**，以匹配下游预测器的并行度 $P=4$。

### 5.1.2 Module Interface (接口定义)

SGU 接口增加了 **Configuration Port**，用于通过 AXI4-Lite 总线或本地适配器初始化机器人模型参数（包括 DH 参数和球体几何）。



```
module sphere_gen_unit import scopu_pkg::*; (
    input  logic           clk,
    input  logic           rst_n,

    // 1. Configuration Interface (SRAM/Register Write Access)
    input  logic           cfg_we_i,      
    input  logic [11:0]    cfg_addr_i,    // Local Offset (Base 0x1000 removed). 0x000: Sphere SRAM, 0x100: DH Params
    input  logic [63:0]    cfg_data_i,    

    // 2. Joint Input Interface (From Top rx_data)
    input  joint_angles_t  angles_i,      // 7-DOF Joint Angles
    input  logic           angles_valid_i,
    output logic           angles_ready_o, 

    // 3. Sphere Output Stream (To Predictor)
    output sphere_geo_t [PARALLELISM-1:0] sphere_o,
    output logic                          valid_o,
    input  logic                          ready_i
);
```

------

### 5.1.3 Local Geometry SRAM (局部几何配置存储)

该子系统是 SGU 的静态数据源，存储机器人所有刚体连杆包含的碰撞检测球体参数。为了适应 $P=4$ 的高吞吐率并在运行时支持不同机器人模型，该 SRAM 采用宽字（Wide-Word）架构。

#### 1. Data Entry Format (数据条目格式)

为了最大化存储效率并降低计算开销，每个球体的几何参数被压缩为 **64-bit** 的数据包。硬件将其视为 4 个连续的 16-bit 定点数。

- **Numeric Format**: **16-bit Fixed-Point (Q2.14)**.
  - Range: $\pm 32$ meters/radians.
  - Resolution: $\approx 1 \text{ mm}$.

| **Bits**  | **Field Name** | **Type** | **Description**           |
| --------- | -------------- | -------- | ------------------------- |
| `[15:0]`  | `loc_x`        | Int16    | 局部坐标 X (Q2.14)        |
| `[31:16]` | `loc_y`        | Int16    | 局部坐标 Y (Q2.14)        |
| `[47:32]` | `loc_z`        | Int16    | 局部坐标 Z (Q2.14)        |
| `[63:48]` | `radius_sq`    | Uint16   | 半径的平方 (Q2.14 Unsigned) |

#### 2. Physical Memory Organization (物理存储组织)

为了在一个时钟周期内向 4 个并行变换流水线 (Lanes) 提供数据，SRAM 的物理位宽设计为单个球体位宽的 4 倍。

- **Physical Width**: **256 bits** ($4 \times 64 \text{ bits}$).
- **Depth**: 16 Lines (支持总共 $16 \times 4 = 64$ 个球体).
- **Total Size**: 4 Kbits (0.5 KB).
- **Read Port**: 单周期读取一行 (Line)，数据总线 `sram_rdata [255:0]` 被直接拆分为 4 组送入 Lane 0 ~ Lane 3。

#### 3. Addressing Mechanism (寻址机制)

由于不同 Link 包含的球体数量差异巨大，SGU 内部维护一个 **Link Look-Up Table (LLUT)** 来管理每个 Link 在 SRAM 中的物理存储位置。

3.1 Link Look-Up Table (LLUT)

这是一个小型寄存器堆 (Register File)，在系统初始化阶段配置。

- **Capacity**: 16 Entries (支持最多 16 个 Link).
- **Entry Structure**:
  - `Start_Row_Addr` (4 bits): 该 Link 数据在 SRAM 中的起始**行号** (0~15)。
  - `Sphere_Count` (6 bits): 该 Link 包含的球体总数。

3.2 Runtime Address Calculation (运行时地址计算)

当流水线处理 Link $N$ 时，控制器执行以下逻辑：

1. **Table Lookup**: 根据当前处理的 `link_id` (即 $N$) 查表，获取 `Start_Row_Addr` 和 `Sphere_Count`。

2. **Burst Reading**: 启动一个计数器 `burst_cnt`。

   - SRAM Read Address:

     

     $$Addr_{SRAM} = Start\_Row\_Addr + burst\_cnt$$

   - 每周期 `burst_cnt` 加 1，直到读取的球体数量覆盖 `Sphere_Count`。

3.3 Lane Masking Logic (通道掩码逻辑)

当 Sphere_Count 不是 4 的倍数时，最后一次 Burst 读取会包含无效数据。SGU 控制器根据剩余未处理球体数量动态生成 valid_mask。

- *Example*: 若 Link A 剩余 3 个球体，则 Lane Mask 逻辑将驱动输出数组中对应的有效位：`sphere_o[0..2].valid = 1`，`sphere_o[3].valid = 0`。

#### 4. Configuration Interface (配置写入接口)

由于 SRAM 物理位宽 (256-bit) 远大于配置总线 AXI4-Lite 的位宽 (32-bit)，写入操作需要通过 **拼包缓冲区 (Assembly Buffer)** 完成。

- **Assembly Buffer**: 一个 256-bit 的移位寄存器或缓冲器。
- **Write Sequence**:
  1. Host 通过 AXI4-Lite 连续写入 8 次 32-bit 数据 (填充 4 个球体的完整参数)。
  2. 数据被依次填入 Assembly Buffer。
  3. 当 Buffer 填满，或检测到 Host 发出的 `COMMIT` 指令（或地址跳转）时，SGU 触发一次宽字 SRAM 写操作 (`mem_we = 1`)，将 Buffer 内容写入 `Start_Row_Addr` 指向的物理行。
- **Alignment Constraint**: 软件需保证每个 Link 的球体数据从新的物理行起始位置开始写入 (256-bit Aligned)。

### 5.1.4 Parallel Transform Engine (并行变换引擎)

该引擎是 SGU 的算力核心。为了在保持 $P=4$ 高吞吐率的同时最小化硬件复杂度，引擎采用 **"Single Pose Per Cycle" (SPPC)** 的 SIMD 执行策略。

#### 1. Architecture Strategy (架构策略)

为了避免在计算流水线中引入昂贵的多路选择器 (MUX) 和多套位姿寄存器，我们制定如下数据流规则：

- **Pose Consistency Constraint (位姿一致性约束)**: 在任意给定的时钟周期内，所有 4 个计算通道 (Lanes) 只能使用**同一套**位姿矩阵 ($\mathbf{R}, \mathbf{t}$)。
- **Boundary Padding (边界填充)**: 当某个 Link 的球体数量不是 4 的倍数时（例如 Link N 只有 3 个球），该周期的剩余通道 (Lane 3) 将被标记为无效 (Invalid/Bubble)。Link N+1 的数据将在**下一个**时钟周期，等待位姿寄存器更新为 Pose N+1 后开始处理。

#### 2. Hardware Structure (硬件结构)

每个计算通道包含 2 级流水线，配合全局广播的位姿影子寄存器。

- **Global Components (Shared by all lanes)**:
  - **Active Pose Register**: 存储当前正在处理的 Link 的变换矩阵。
    - `curr_R` (9 x 16-bit Q2.14)
    - `curr_t` (3 x 16-bit Q2.14)
  - **Pose Buffer**: 预取下一个 Link 的位姿，掩盖 Pose 切换带来的延迟。
- **Per-Lane Micro-architecture (Lane 0 ~ 3)**:
  - **Input**: `loc_x`, `loc_y`, `loc_z` (来自 SRAM), 以及全局广播的 `curr_R`, `curr_t`。
  - **Stage 1: Rotation (Multiplication & Summation)**:
    - 执行 9 次乘法并累加: $rot\_val = \sum (coord \times r_{ij})$。
    - *Format*: Q2.14 $\times$ Q2.14 $\to$ Q4.28 $\to$ Q2.14。
  - **Stage 2: Translation & Rounding**:
    - 加平移并截断输出: $res = rot\_val + t$。
  - **Data Gating**: 如果 `valid_mask[lane]` 为 0，该 Lane 的流水线寄存器时钟被门控 (Clock Gated) 以节省动态功耗，输出强制为 0。

#### 3. Execution Flow Example (执行流示例)

假设 Link A 有 3 个球体，Link B 有 4 个球体。

- **Cycle $T$ (Processing Link A)**:
  - **Pose Reg**: Loaded with **Pose A**.
  - **SRAM**: 读取 Link A 的 Row 0 (包含 Sphere 0, 1, 2, x).
  - **Lanes**:
    - Lane 0: Transform Sphere A_0 (Valid)
    - Lane 1: Transform Sphere A_1 (Valid)
    - Lane 2: Transform Sphere A_2 (Valid)
    - Lane 3: **Idle / Invalid Bubble**
  - **Control**: 检测到 Link A 结束，触发 Pose Update。
- **Cycle $T+1$ (Switching)**:
  - *Pipeline Flush/Stall*: 如果 Pose Buffer 已准备好 Pose B，只需 1 个周期的切换开销；否则等待 Host 输入。
- **Cycle $T+2$ (Processing Link B)**:
  - **Pose Reg**: Updated to **Pose B**.
  - **SRAM**: 读取 Link B 的 Row 0 (包含 Sphere 0, 1, 2, 3).
  - **Lanes**:
    - Lane 0~3: Transform Sphere B_0 ~ B_3 (All Valid).

#### 4. Control Logic & Valid Masking (控制逻辑与掩码)

为了实现上述策略，SGU 控制器维护以下逻辑：



```
// 伪代码描述 Valid Mask 生成逻辑
always_comb begin
    // 计算当前 Burst 理论上包含的剩余球体数
    logic [signed_width:0] rem_spheres;
    rem_spheres = Current_Link_Total_Count - (burst_cnt * 4);

    if (rem_spheres >= 4) begin
        lane_mask = 4'b1111;
    end else if (rem_spheres <= 0) begin
        lane_mask = 4'b0000;
    end else begin
        case (rem_spheres[1:0])
            2'd1: lane_mask = 4'b0001;
            2'd2: lane_mask = 4'b0011;
            2'd3: lane_mask = 4'b0111;
            default: lane_mask = 4'b0000;
        endcase
    end
end
```

- **Lane Mask** 信号会伴随数据流经 2 级流水线，最终驱动 `sphere_geo_t.valid` 输出。
- **Predictor** 和 **Dispatcher** 会根据这个 valid 信号，忽略无效的 Bubble 数据，不进行哈希计算和任务分发。

#### 5. DSP Resource Analysis (资源分析)

- **Multipliers**: $4 \text{ Lanes} \times 9 \text{ Muls} = 36$ DSPs.

- **Efficiency**: 虽然在 Link 边界处可能有 1-3 个乘法器空闲（Bubble），但避免了复杂的 MUX 网络，使得这 36 个 DSP 能运行在更高的频率（例如 800MHz），从而获得更高的总吞吐量 (Total OPS)。

  

------

### 5.1.5 Forward Kinematics (FK) Engine (正运动学引擎)

**Forward Kinematics (FK) Engine** 是 S-COPU 几何流水线的起点。它负责执行机器人的正运动学解算，将输入的 **关节角度 (Joint Angles, $\mathcal{Q}$)** 实时转换为各连杆在世界坐标系下的 **位姿矩阵 (Link Poses, $SE(3)$)**。

该模块采用硬连线（Hardwired）优化的流水线架构，专门针对标准 **DH (Denavit-Hartenberg)** 参数模型设计，能够以极低的延迟为后续的球体生成单元 (SGU) 提供骨架信息。

#### 1. Mathematical Model (数学模型)

FK Engine 基于改进的 DH 参数法。对于一个 $N$ 自由度的串联机械臂（本设计针对 $N=7$），我们需要计算每个连杆坐标系 $\{i\}$ 相对于基座坐标系 $\{0\}$ 的齐次变换矩阵 $T_0^i$。

- 单关节变换 (Local Transformation):

  连杆 $i-1$ 到连杆 $i$ 的变换矩阵 $T_{i-1}^i$ 由关节角 $q_i$ 和固有的连杆参数 $(a_{i-1}, \alpha_{i-1}, d_i)$ 决定：

  $$T_{i-1}^i = \begin{bmatrix} \cos q_i & -\sin q_i \cos \alpha_{i-1} & \sin q_i \sin \alpha_{i-1} & a_{i-1} \\ \sin q_i & \cos q_i \cos \alpha_{i-1} & -\sin q_i \sin \alpha_{i-1} & 0 \\ 0 & \sin \alpha_{i-1} & \cos \alpha_{i-1} & d_i \\ 0 & 0 & 0 & 1 \end{bmatrix}$$

  *(注：这里采用标准 DH 或改进 DH 均可，具体取决于机器人参数定义。此处展示标准 DH 简化形式)*

- 全局变换 (Global Transformation):

  通过级联乘法获得：

  $$T_0^1 = T_{base} \cdot T_0^1(q_1)$$

  $$T_0^2 = T_0^1 \cdot T_1^2(q_2)$$

  $$...$$

  $$T_0^7 = T_0^6 \cdot T_6^7(q_7)$$

#### 2. Hardware Microarchitecture (硬件微架构)

为了满足 800MHz 的时序要求并最小化延迟，FK Engine 摒弃了通用的 CPU 迭代计算模式，转而采用 **深度流水线化的脉动阵列 (Deeply Pipelined Systolic Array)** 结构。

#### A. Trigonometry Unit (三角函数单元)

- **Implementation**: **Dual-Port ROM LUT (查找表)**。
- **Precision**: 16-bit Q3.13 输入 (Radians) $\rightarrow$ 16-bit Q2.14 输出 (Sin/Cos)。
- **Parallelism**: 7 个关节的正余弦值在 **1 个时钟周期** 内并行查表完成。无需使用高延迟的 CORDIC 算法。

#### B. Local Matrix Generator (LMG, 局部矩阵生成器)

- 每个关节拥有一个专用的 LMG 单元。
- **Logic**: 根据查表得到的 $\sin q_i, \cos q_i$ 以及预存储在寄存器中的常量 $(a, d, \sin \alpha, \cos \alpha)$，组装 $T_{i-1}^i$。
- **Optimization**: 由于机械臂的结构参数 $(a, d, \alpha)$ 是**编译时常量**：
  - 若 $\alpha = 0$ 或 $90^\circ$，乘法退化为移位或取反，无需 DSP。
  - 稀疏矩阵优化：仅计算非零元素。

#### C. Chain Multiplier Pipeline (链式乘法流水线)

这是计算的核心。为了计算 $T_0^1 \dots T_0^7$，我们需要 7 级级联的矩阵乘法器。

- **Structure**: 级联结构。第 $k$ 级乘法器的输入是第 $k-1$ 级的输出 ($T_0^{k-1}$) 和当前的局部矩阵 ($T_{k-1}^k$)。
- **Arithmetic**: **4x4 Matrix Multiplication**。
  - 虽然是 4x4，但最后一行总是 $[0, 0, 0, 1]$，因此只需维护前三行 ($3 \times 4$)。
  - 每个节点包含 12 个并行乘加单元 (MACs)。
- **Latency**: 每级乘法器消耗 2-3 个流水线周期。总延迟约为 $7 \times 3 = 21$ 个周期。

#### 3. Precision & Data Format (精度与数据格式)

FK 计算对累积误差非常敏感，因此内部采用高精度，输出采用标准精度。

- **Intermediate (中间态)**: **32-bit Fixed-Point (Q16.16)**。
  - 在矩阵连乘过程中保留高精度，防止多次旋转带来的精度坍塌。
- **Output (输出态)**: **16-bit Fixed-Point (Q2.14)**。
  - 最终输出给 SGU 的位姿矩阵被截断回系统标准格式，以节省后续带宽。

#### 4. Interface Definition (接口定义)

FK Engine 连接在 Dispatcher 的最前端任务队列之后，SGU 之前。



```
module fk_engine import scopu_pkg::*; (
    input  logic           clk,
    input  logic           rst_n,

    // Input: Joint Angles from Task Queue
    input  logic           task_valid_i,
    input  logic [15:0]    batch_id_i,
    input  angle_t         q_i [6:0],      // 7 Joint Angles (Q3.13)
    
    // Output: Link Poses to Sphere Generation Unit (SGU)
    output logic           pose_valid_o,
    output logic [15:0]    batch_id_o,
    // 7 transforms, each containing a 3x4 matrix (Rotation + Translation)
    output pose_matrix_t   link_poses_o [6:0] 
);
```

#### 5. Summary of Optimizations (优化总结)

1. **Constant Folding (常量折叠)**: 利用机器人几何参数固定的特点，将通用矩阵乘法简化为特定常数乘法，减少约 40% 的 DSP 消耗。
2. **Shared LUTs (共享查找表)**: 所有关节共享同一份正弦/余弦 ROM 副本（或双副本），利用多端口减少面积。
3. **Output Pruning (输出剪枝)**: 仅计算 SGU 需要用到的连杆。如果某些连杆上没有挂载碰撞球体（例如基座 Link 0），则不输出其完整矩阵，仅作为中间变量传递。

### 5.1.6 Control Logic & FSM (控制逻辑与状态机)

SGU 控制器是一个集中式的有限状态机 (FSM)，负责管理配置与计算模式，并协调关节输入、FK 触发、SRAM 读取及流水线流控。

#### 1. FSM State Definition (状态定义)

控制器维护一个 **Link 迭代计数器 (`link_idx`)** 和核心状态机：

- **IDLE (空闲)**: 系统复位后的默认状态。
  - 监听 `cfg_we_i`：若有效 $\rightarrow$ `CONFIG_ACCESS`。
  - 监听 `angles_valid_i`：若有效且无配置请求 $\rightarrow$ 锁存输入，复位 `link_idx = 0`，跳转至 `RUN_FK`。
- **CONFIG_ACCESS (配置访问)**: 处理 AXI4-Lite 写请求，更新 Assembly Buffer 或寄存器。
- **RUN_FK (执行正运动学)**:
  - *Action*: 启动 FK 引擎。
  - *Transition*: 等待 FK 引擎完成所有 Link 的计算并写入 **Pose Buffer** 后，跳转至 `FETCH_PARAMS`。
- **FETCH_PARAMS (参数获取)**:
  - *Action 1*: 根据 `link_idx` 从 Pose Buffer 获取位姿 $(\mathbf{R}, \mathbf{t})$ 存入 Shadow Registers。
  - *Action 2*: 根据 `link_idx` **异步读取** Link Look-Up Table (LLUT) 获取 `Start_Addr` 和 `Total_Count`。*(注：LLUT 实现为寄存器阵列以支持单周期读取)*
  - *Pre-fetch*: 利用获取的 `Start_Addr`，**提前发出 `STREAM_RUN` 所需的第一个 SRAM 读地址**。
  - *Transition*: 下一周期无条件跳转至 `STREAM_RUN`。
- **STREAM_RUN (流式运行)**:
  - *Action*: 持续读取 SRAM，递增 `burst_cnt`。
  - *Exit Condition*: 当当前 Link 的所有球体处理完毕：
    - 若 `link_idx < Max_Link_Num`：`link_idx++`，返回 `FETCH_PARAMS`。
    - 若 `link_idx == Max_Link_Num`：跳转至 `DONE`。
- **DONE (完成)**:
  - *Action*: 断言 `angles_ready_o`，完成握手。
  - *Transition*: 返回 `IDLE`。



------

##### Detailed Operation in `STREAM_RUN` State

`STREAM_RUN` 是 SGU 的稳态执行模式。在此状态下，FSM 将 SRAM 带宽转换为持续的球体数据流，驱动并行变换引擎。

##### 1. SRAM Access Behavior (SRAM 访问行为)

在 `STREAM_RUN` 状态的每个时钟周期（且无反压时），SGU 执行一次 **宽字读取 (Wide-Word Fetch)**。

- Address Generation (AGU):

  地址生成逻辑在当前时钟上升沿计算下一周期的读地址：

  $$Addr_{next} = LLUT.Start\_Addr + burst\_cnt$$

  - `burst_cnt`: 内部计数器，进入该状态时复位为 0，每成功读取一次（`!stall`）加 1。
  - **Pre-fetch Logic**: 由于同步 SRAM 通常具有 1 个周期的读取延迟 ($T_{latency}$)，FSM 在 `FETCH_PARAMS` 状态的最后一个周期就会预发出 `burst_cnt=0` 的地址，确保进入 `STREAM_RUN` 的第一个周期 (`T0`) 数据即刻就绪。

- Read Enable Control:

  信号 sram_re (Read Enable) 由下游反压信号门控：

  assign sram_re = (state == STREAM_RUN) && ready_i;



#### 2. Lane Mapping & Workload Distribution (通道映射与负载分配)

从 SRAM 读回的 **256-bit** 数据总线 (`sram_rdata`) 在逻辑上被拆分为 4 个 **64-bit** 的切片 (Chunks)，硬连线到 4 个计算通道。

- **Physical Mapping**:

  - **Lane 0**: `sram_rdata[63:0]`   $\rightarrow$ Transform Unit 0
  - **Lane 1**: `sram_rdata[127:64]` $\rightarrow$ Transform Unit 1
  - **Lane 2**: `sram_rdata[191:128]` $\rightarrow$ Transform Unit 2
  - **Lane 3**: `sram_rdata[255:192]` $\rightarrow$ Transform Unit 3

- Operational Status (通道工作状态):

  在任意给定的 Burst 周期中，通道处于 Active (活跃) 或 Masked (掩蔽) 两种状态之一。这完全取决于 Valid Mask Generator 的输出。

  - **Scenario A: Full Burst (中间段数据)**
    - 条件: `Remaining_Spheres >= 4`.
    - Status: Lane 0~3 全部 Active。`valid_o = 4'b1111`。
    - 行为: 所有 4 个乘法流水线全速运行。
  - **Scenario B: Tail Burst (尾部非对齐数据)**
    - 条件: `Remaining_Spheres < 4` (例如剩余 2 个).
    - Status:
      - Lane 0, 1: **Active**. 执行有效变换，`valid=1`。
      - Lane 2, 3: **Masked (Gated)**.
        - **Input Gating**: 输入数据被强制置 0，防止无效数据在乘法器中翻转消耗动态功耗。
        - **Output Tagging**: 输出 `valid` 位被置 0。下游模块将忽略这些数据包。

#### 3. Dual-Level Pipeline Structure (双层流水线结构)

几何引擎 (Geometry Engine) 采用 **“宏观-微观”双层流水线** 设计，以解决正运动学计算（高延迟）与球体生成（高吞吐）之间的速率失配问题。

##### 3.1 Level 1: Macro-Pipeline (FK Execution / Setup Phase)

此阶段处理 **连杆级 (Per-Link)** 数据。它构成了 SGU 的“建立时间”。

- **Trigger**: FSM 状态 `RUN_FK`。
- **Pipeline Depth**: **~21 Cycles** (取决于 5.1.5 中定义的链式乘法器深度)。
- **Operation**:
  1. **Input**: 7 个关节角度 (Joint Angles).
  2. **Process**: 7 级级联矩阵乘法 ($T_0^1 \dots T_0^7$).
  3. **Output**: 7 个连杆的位姿矩阵 ($\mathbf{R}, \mathbf{t}$)。
- **Buffering**: 计算结果存入 **Pose Buffer**。
- **Hiding Strategy**: 为了隐藏这 21 个周期的延迟，系统采用 **Double Buffering (双缓冲)** 机制。当 SGU 正在流式处理 **Batch $N$** 的球体时，FK 引擎已经在预计算 **Batch $N+1$** 的位姿。

##### 3.2 Level 2: Micro-Pipeline (SGU Streaming Phase)

此阶段处理 **球体级 (Per-Sphere)** 数据。这是 5.1.6 之前描述的核心 SIMD 流水线。

- **Trigger**: FSM 状态 `STREAM_RUN`。
- **Throughput**: 4 Spheres / Cycle。
- **Latency**: 2 Cycles。
- **Operation (Per Lane)**:
  - **Stage 1 (EX1): Rotation**: $\mathbf{P} = \mathbf{R}_{curr} \cdot \mathbf{c}_{loc}$ (Multiplication & Summation).
  - **Stage 2 (EX2): Translation & Assembly**: $\mathbf{c}_{world} = \mathbf{P} + \mathbf{t}_{curr}$ (Addition & Packing).

##### 3.3 Integrated Timing Diagram (综合时序图)

为了掩盖 FK 引擎较长的计算延迟（Latency），系统采用了 **Ping-Pong Buffer (双缓冲)** 机制。以下时序图展示了系统从 **Batch N (当前帧)** 过渡到 **Batch N+1 (下一帧)** 的并行操作流程。

- **假设场景**:
  - FK 计算延迟 $\approx 20$ 周期。
  - SGU 处理完一个 Batch (所有 Link 的所有球体) 耗时 $\gg 20$ 周期（通常为 50~100 周期）。
  - **结论**: FK 的计算延迟被 SGU 的吞吐时间完全掩盖。

| **Cycle**          | **FK Engine Status (Producer)**                              | **SGU Status (Consumer)**                                    | **Description**                                              |
| ------------------ | ------------------------------------------------------------ | ------------------------------------------------------------ | ------------------------------------------------------------ |
| **T0 $\dots$ T19** | **Busy (Batch N)** 正在计算 Batch N 的连杆位姿矩阵 ($T_0^1 \dots T_0^7$)。 | **Idle** 等待 Batch N 的位姿数据就绪。                       | **Cold Start (冷启动)** 系统刚启动，SGU 必须等待。           |
| **T20**            | **Write Back** 将 Batch N 的 7 个位姿写入 **Pose Buffer [Ping]**。 | **Idle** 监测到 Buffer [Ping] 有效信号。                     | **Handoff (交接)** FK 完成当前任务。                         |
| **T21**            | **Busy (Batch N+1)** 立即开始从 Input Queue 读取 Batch N+1 的角度，开始首级矩阵乘法。 | **Fetch (Batch N)** 从 **Pose Buffer [Ping]** 读取 Link 0 的位姿参数 $(\mathbf{R}, \mathbf{t})$。 | **Parallelism Starts (并行开始)** FK 算“未来”，SGU 算“现在”。 |
| **T22**            | **Busy (Batch N+1)** 流水线推进，计算第 2 级变换。           | **Stream (Batch N)** 根据 Link 0 位姿，发出第一组球体 (Spheres 0-3) 进入 SIMD 流水线。 | **Dual Busy (双忙)** 硬件利用率最大化。                      |
| **T23**            | **Busy (Batch N+1)** 流水线推进...                           | **Stream (Batch N)** 发出第二组球体 (Spheres 4-7)。          | **Dual Busy**                                                |
| $\dots$            | $\dots$                                                      | $\dots$                                                      | $\dots$                                                      |
| **T50**            | **Busy (Batch N+1)** FK 尚未算完（假设复杂情况）或者已经算完并在等待。 | **Fetch (Batch N)** Link 0 处理完毕，切换读取 Link 1 的位姿参数。 | **Link Switching** SGU 内部状态切换。                        |
| $\dots$            | $\dots$                                                      | $\dots$                                                      | $\dots$                                                      |
| **T_End**          | **Idle / Wait** Batch N+1 早已算完存入 **Pose Buffer [Pong]**，等待 SGU 释放。 | **Done (Batch N)** Batch N 所有球体处理完毕，释放 Buffer [Ping]。 | **Batch Completion** 准备下一轮交接。                        |

**图解分析 (Timing Analysis)**:

1. **并行窗口 (Parallel Window)**: 从 **T21** 开始，FK 和 SGU 同时处于 Busy 状态。FK 利用这段时间“预取”了下一帧的计算量。
2. **延迟隐藏 (Latency Hiding)**: 只要 SGU 处理一个 Batch 的时间长于 FK 计算一个 Batch 的时间（即 $T_{SGU\_Batch} > T_{FK\_Latency}$），FK 的 20 个周期延迟对系统吞吐率即为 **零影响**。
3. **资源冲突 (No Conflict)**:
   - FK 写入 Pose Buffer [Pong] (Batch N+1)。
   - SGU 读取 Pose Buffer [Ping] (Batch N)。
   - 两者访问不同的存储区域，无读写冲突。

#### 4. Handling Downstream Back-pressure (反压处理)

当 `ready_i` 变低（下游 Predictor 忙碌或 FIFO 满）时，SGU 必须在单周期内响应，以防数据丢失。

- **Behavior in Stall**:
  1. **Freeze Counter**: `burst_cnt` 保持当前值不变。
  2. **Hold Address**: SRAM 地址总线保持当前读地址。
  3. **Pipeline Pause**: 全局流水线使能信号 `pipe_en` 拉低。
     - Transform Engine 中的所有寄存器（乘法输入、累加器、结果）禁止时钟翻转。
     - Pose Shadow Register 保持锁定。
  4. **Skid Buffer Action**: 如果使用了 Skid Buffer，SGU 可以在 `ready_i` 变低后继续吸纳 1 个周期的 SRAM 数据存入 Buffer，从而缓解 SRAM 读取延迟带来的时序压力。
  5. **Link Switching Guard**: 在从 `STREAM_RUN` 切换回 `FETCH_PARAMS` 的过程中，FSM 会自动插入气泡或通过握手信号防止 Pose Shadow Register 在流水线清空前过早更新，确保上一个 Link 的最后几个球体使用正确的位姿计算。

#### 5. Exit Condition (退出机制)

控制器在每个周期检查完成条件：

if ((burst_cnt + 1) * 4 >= Current_Link_Sphere_Count) && !stall

一旦满足：

- **SRAM 读取停止**：`sram_re` 拉低。
- **状态跳转判定**：检查 `link_idx` 决定是回跳 `FETCH_PARAMS` 还是 `DONE`。

#### 6. Critical Logic Blocks (关键逻辑块)

为了支持上述状态机，控制器维护以下三个关键逻辑块：

##### 6.1 Valid Mask Generator (有效掩码生成器)

处理 "Link-Aligned" 策略中的尾部填充问题。

- **Input**: `Total_Sphere_Count` (来自 LLUT), `current_burst_idx`.

- Logic:

  计算当前 Burst 剩余的球体数：rem_spheres = Total_Sphere_Count - (burst_cnt * 4).

  Verilog

  ```
  always_comb begin
      // 计算当前 Burst 理论上包含的剩余球体数
      // 注意：需使用有符号数或扩展位宽防止下溢
      logic [signed_width:0] rem_spheres;
      rem_spheres = Total_Sphere_Count - (burst_cnt * 4);
  
      if (rem_spheres >= 4) 
          valid_mask = 4'b1111;
      else if (rem_spheres <= 0)
          valid_mask = 4'b0000; // 保护逻辑：防止空 Link 或计数器异常
      else case (rem_spheres[1:0])
          2'd1: valid_mask = 4'b0001;
          2'd2: valid_mask = 4'b0011;
          2'd3: valid_mask = 4'b0111;
          default: valid_mask = 4'b0000;
      endcase
  end
  ```

- **Output**: 该掩码随数据流水线传递，最终驱动 `sphere_geo_t.valid`。

**6.2 SRAM Address Generation Unit (AGU)**

- **Logic**: `SRAM_Addr = LLUT_Start_Addr + burst_cnt`.
- **Optimization**: 由于 SRAM 读取有 1 周期延迟，AGU 必须提前 1 个周期发出地址。当发生 Stall 时，AGU 必须保持地址线稳定。

**6.3 Assembly Buffer Controller (拼包控制器)**

- **Structure**: 256-bit 寄存器 + 3-bit 计数器 (记录已写入的 32-bit 字数)。
- **Byte Select Support**: 支持非对齐写入，通过 `cfg_word_idx` 直接映射到 Buffer 的对应段。

#### 7. Handshake & Back-pressure Timing (握手与反压时序)

SGU 处于流水线源头，其反压处理至关重要：

- **Upstream (Joint Interface)**:
  - `angles_ready_o` 仅在 `IDLE` 或 `DONE` 状态下为高。
  - 一旦进入 `RUN_FK` 或 `STREAM_RUN`，SGU **不再接收** 新的 Joint Angles，直到当前 Pose 的所有 Link 处理完毕。这确保了计算的一致性。
- **Downstream (Predictor Interface)**:
  - 如果 `ready_i` (来自 Predictor) 变低：
    1. **FSM**: 停留在 `STREAM_RUN` 状态，不跳转。
    2. **Counters**: `burst_cnt` 保持不变。
    3. **Pipeline**: 全局流水线使能信号 `pipe_en` 拉低，冻结所有内部寄存器。
  - **Skid Buffer**: 为了改善时序，SGU 输出级建议增加一个 **Skid Buffer (微型 FIFO)**，将 SRAM 读取路径与外部 IO 路径解耦。

#### 8. Summary of Control Signals (控制信号汇总)

| **Signal Name**   | **Source**      | **Destination**    | **Description**                               |
| ----------------- | --------------- | ------------------ | --------------------------------------------- |
| `pose_latch_en`   | FSM (Fetch)     | Shadow Regs        | 更新 Pose 寄存器 ($\mathbf{R}, \mathbf{t}$)。 |
| `sram_re`         | FSM (Stream)    | SRAM               | 读使能，受 `ready_i` 门控。                   |
| `lane_valid_mask` | Mask Gen        | Transform Engine   | 标记当前 4 个通道的数据有效性。               |
| `pipe_stall`      | Logic (Ready_i) | All DFFs           | 全局流水线冻结信号。                          |
| `llut_rd_addr`    | FSM (Fetch)     | LLUT               | 查询当前 Link 的存储参数。                    |
| `link_idx`        | FSM             | LLUT / Pose Buffer | 当前处理的连杆索引                            |

------

**设计意图说明 (Architect's Note):**

- **无缝气泡 (Seamless Bubbles)**: 通过 `Valid Mask Generator`，我们允许在 Link 切换边界产生无效数据，而不是复杂的控制逻辑跳转。这种设计对于高频 ASIC/FPGA 实现非常友好。
- **配置优先**: FSM 设计中隐含了配置优先原则。如果 Host 试图在计算过程中写入配置，SGU 会在当前 Pose 处理完后进入 `IDLE` 响应配置，或者设计成配置端口具有更高优先级（视具体系统总线协议而定，建议在 System Ready 握手时保证互斥）。
- **Link 迭代的零开销**: 通过将 LLUT 设计为寄存器型存储，我们确保了 `FETCH_PARAMS` 状态只需一个时钟周期即可完成参数加载和 SRAM 预取。这意味着在处理多 Link 机器人时，Link 切换带来的流水线停顿仅为 1 个周期，极大优化了整体吞吐率。



------

## 5.2 Collision Predictor (CP)

CP 是 S-COPU 的推测核心。它负责将 SGU 生成的球体流映射到碰撞历史表 (CHT) 并输出预测结果。

**架构变更说明**: 本模块专注于 **只读预测 (Read-Only Prediction)**。CHT 的写回与状态更新由独立的 **Query Update Unit (QUU)** 负责。CP 仅为 QUU 提供必要的 SRAM 写访问接口。

### 5.2.1 Module Interface (接口定义)

CP 的接口包含两条主要路径：前向预测路径（数据流）和后向更新接口（存储器访问）。

```
module collision_predictor_top #(
    parameter RATIO_SHIFT = 1 // 默认比率移位参数
) import scopu_pkg::*; (
    input  logic           clk,
    input  logic           rst_n,

    // 1. Forward Prediction Stream (From SGU)
    // 接收 4 个球体的几何信息
    input  sphere_geo_t [PARALLELISM-1:0] sphere_i,
    input  logic                          valid_i,
    output logic                          ready_o, // Back-pressure SGU

    // 2. Direct Queue Interfaces
    // Path A: To Q_COLL (High Priority, Serial/Narrow)
    // 即使上游 P=4，这里一次通常只写 1 个 (除非你决定做 Multi-bank FIFO)
    output cdu_task_t      q_coll_wdata_o,
    output logic           q_coll_we_o,
    input  logic           q_coll_full_i,  // Back-pressure Source 1

    // Path B: To Q_NONCOLL (Low Priority, Parallel/Wide)
    // 必须支持一次写入 4 个任务 (Wide Bus, Valid bits embedded)
    output cdu_task_t [3:0] q_noncoll_wdata_o, 
    output logic            q_noncoll_we_o,   // Global Write Enable
    input  logic            q_noncoll_full_i, // Back-pressure Source 2
);
```



------

### 5.2.2 Parallel Hash Engine (并行哈希引擎)

该引擎由 4 个独立的哈希通道 (Hash Lanes) 组成，负责将球体的世界坐标映射为 12-bit 的 CHT 物理地址。为了追求极致的硬件效率，我们采用 **固定位提取与拼接 (Fixed Bit Extraction & Concatenation)** 策略。

#### 1. Algorithm: COORD Strategy (COORD 策略)

我们将 3D 空间映射为一个 $16 \times 16 \times 16$ 的虚拟索引空间（共 4096 个条目）。

- Logic Formula:

  $$Index = \{ \mathcal{Q}(x), \mathcal{Q}(y), \mathcal{Q}(z) \}$$

  其中 $\mathcal{Q}(v)$ 是从 16-bit 定点数 $v$ 中提取的 4-bit 索引值，$\{...\}$ 表示位拼接。

- Quantization Logic:

  直接提取输入坐标的高 4 位：
  $$\mathcal{Q}(v) = v[15:12]$$

#### 2. Hardware Implementation (硬件实现)

由于算法被简化为固定位拼接，硬件实现完全由 **硬连线 (Hard-wired)** 构成，无需任何逻辑门或算术运算单元。

- **Per-Lane Logic (Verilog Description)**:

  ```
  // Input: sphere_i.cx, cy, cz (16-bit)
  
  // Bit Extraction (Bits [15:12])
  logic [3:0] idx_x, idx_y, idx_z;
  assign idx_x = sphere_i.cx[15:12];
  assign idx_y = sphere_i.cy[15:12];
  assign idx_z = sphere_i.cz[15:12];
  
  // Output: 12-bit CHT Address
  assign hash_idx_o = {idx_x, idx_y, idx_z}; 
  ```

#### 3. Address Mapping to Banked Memory (地址映射策略)

为了在 8-Bank 存储架构下最大化并行访问效率，我们采用 **三维交错 (3D Interleaving)** 映射策略。

- Logic Description:

  我们将 4-bit 量化索引 idx_x, idx_y, idx_z 的最低有效位 (LSB) 提取出来，组合成 3-bit 的 Bank 选择信号。剩余的高位用于生成行地址。

- **Mapping Formula**:

  - Bank Select (3 bits):

    $$Bank\_ID = \{ \text{idx\_x}[0], \ \text{idx\_y}[0], \ \text{idx\_z}[0] \}$$

    - **物理意义**: 这相当于将 3D 空间染成 8 种颜色的立体棋盘。任何两个在空间上相邻（共享面）的体素，其 Bank ID 至少有一位不同，因此必定位于不同的 Bank。这对于处理连续的球体流（Stream of Spheres）极为有效。

  - Row Address (9 bits):

    $$Row\_Addr = \{ \text{idx\_x}[3:1], \ \text{idx\_y}[3:1], \ \text{idx\_z}[3:1] \}$$

    - 我们将 x, y, z 剩余的 3 个高位 (MSBs) 拼接，形成 9-bit 的 Bank 内部寻址 ($2^9 = 512$ Rows)。

#### 4. Area & Timing (PPA 预估)

- **Area**: 接近 **零**。每个通道仅涉及信号线的重新物理映射，不消耗任何逻辑单元（如移位器）。
- **Timing**: 纯布线延迟。这使得 Hash 级完全透明，不占用任何时钟周期或建立时间时间。

  

### 5.2.3 Banked CHT Memory System (多体存储子系统)

为了支持 $P=4$ 的并行预测读取以及来自 QUU 的异步写入，CHT 被物理分割为 **8 个 SRAM Banks**。

- **Memory Spec**:
  - **Total Capacity**: 4KB.
  - **Organization**: 8 Banks $\times$ 512 Entries $\times$ 8-bit.
  - **Technology**: Single-Port SRAM (为了面积效率)。
- **Banking Strategy**:
  - 采用 **低位交叉 (Low-order Interleaving)**：连续的空间哈希值通常映射到不同的 Bank，从而最大化并行访问的概率。

### 5.2.4 Conflict Resolution Arbiter (读写仲裁器)

由于 4 个预测通道 (Lanes) 和 1 个更新通道 (QUU) 可能在同一周期竞争同一个 SRAM Bank，需要一个仲裁器来管理访问。

- **Arbitration Scope**: 针对每个 Bank 独立仲裁。
- **Priority Scheme (优先级策略)**:
  1. **QUU Update (最高优先级)**: 保证历史表的更新不被阻塞，确保预测器尽快获取最新状态（Safety First）。
  2. **Lane 0 > Lane 1 > Lane 2 > Lane 3**: 固定优先级解决预测通道间的冲突。
- **Stall Logic**:
  - 如果 Lane $k$ 访问 Bank $M$ 失败（因为 QUU 正在写 Bank $M$，或 Lane $j (j<k)$ 正在读 Bank $M$），则产生 `stall_lane_k` 信号。
  - **Global Stall**: 只要有任意一个 Lane 被阻塞，整个 CP 流水线（以及上游 SGU）必须暂停 (`ready_o = 0`)，直到冲突解决。
- **Replay**: 被阻塞的请求将在下一周期自动重试。

------

### 5.2.5 Prediction & Routing Logic (预测与路由逻辑)

本模块位于 CP 流水线的 **Stage 3**（或组合逻辑级联在 Stage 2 之后）。它接收从 SRAM 读回的计数器数据，执行比率预测算法，并根据预测结果将球体任务分流至 **Q_COLL**（串行化路径）或 **Q_NONCOLL**（并行路径）。

#### 1. Prediction Core (预测核心)

首先，对 4 个并行通道执行独立的预测判决。算法采用 Shah et al. (2024) 提出的比率比较法，并针对硬件进行了移位优化。

- **Logic Description (Per Lane)**:

  ```
  // Config: cfg_shift_k (2-bit) corresponds to S parameter (1, 0.5, 0.25...)
  
  always_comb begin
      // Unpack counters
      logic [3:0] cnt_coll    = sram_rdata[7:4];
      logic [3:0] cnt_noncoll = sram_rdata[3:0];
  
      // Ratio-based Prediction: COLL > (NONCOLL * S)
      // Equivalent to: COLL > (NONCOLL >> k)
      logic [3:0] threshold = cnt_noncoll >> cfg_shift_k;
  
      // Decision
      // Note: If cnt_coll is non-zero, we lean towards collision for safety
      is_potential_coll[lane] = (cnt_coll > threshold) || (cnt_coll > 0 && force_safe_mode);
  end
  ```

#### 2. Hybrid Routing Architecture (混合路由架构)

根据 `is_potential_coll` 标志，数据流被拆分为两条路径：

- **Path A (Safe Stream)**: 吞吐率 **4 Spheres/Cycle**。
  - 所有被标记为安全的球体，在本周期内**一次性**打包写入宽字接口的 `Q_NONCOLL`。
- **Path B (Collision Stream)**: 吞吐率 **1 Sphere/Cycle**。
  - 所有被标记为碰撞的球体，必须通过 **串行化 FSM (Serializer)** 逐个写入窄接口的 `Q_COLL`。
  - 如果同一周期出现多个碰撞球体，流水线将发生 **Stall**。

#### 3. Collision Serializer FSM (碰撞串行化状态机)

这是本单元的控制核心，负责处理“多碰撞拥塞”。

- **State Definitions**:
  - `PASS`: 默认状态。处理当前周期的输入。
  - `REPLAY`: 重播状态。处理上一周期遗留的、未写入的碰撞球体。
- **Logic Flow**:
  1. **Input Masking**:
     - 在 `PASS` 状态，输入掩码 `mask_in` = `is_potential_coll[3:0]`。
     - 在 `REPLAY` 状态，输入掩码 `mask_in` = `remaining_mask_reg`。
  2. **Priority Encoding**:
     - 使用优先编码器 (Priority Encoder) 找到 `mask_in` 中最低位的 '1'（假设为 Lane $k$）。
  3. **Output Generation**:
     - `q_coll_we_o` = 1 (只要 mask_in 不为 0)。
     - `q_coll_wdata_o` = Lane $k$ 的任务包。
  4. **Next State Logic**:
     - 计算 `remaining_mask` = `mask_in` & ~(1 << $k$)。
     - 如果 `remaining_mask == 0`: 跳转回 `PASS`，释放反压。
     - 如果 `remaining_mask != 0`: 跳转至 `REPLAY`，锁存剩余掩码，并断言 `stall_upstream`。
- **Example Scenario**:
  - **T0**: Lanes {0, 2} 预测为碰撞。
  - **T0 (Logic)**: Encoder 选中 Lane 0。写入 Lane 0。剩余 mask={2}。断言 Stall。
  - **T1 (Replay)**: Encoder 选中 Lane 2。写入 Lane 2。剩余 mask={0}。解除 Stall。
  - **T2**: 恢复处理下一批数据。

#### 4. Safe Task Packer (安全任务打包)

安全路径是纯组合逻辑，无状态，不阻塞（除非下游 FIFO 满）。

- **Logic**:

  

  ```
  // Parallel mapping
  assign q_noncoll_we_o = |safe_mask && !q_noncoll_full_i;
  
  for (int i=0; i<4; i++) begin
      // 仅当 Lane 有效且预测安全时置位
      assign safe_mask[i] = input_valid[i] && !is_potential_coll[i];
  
      // 数据直接映射到宽总线 (Valid bit embedded in .valid field)
      assign q_noncoll_wdata_o[i] = construct_task(lane_data[i]);
      assign q_noncoll_wdata_o[i].valid = safe_mask[i]; 
  end
  ```

#### 5. Back-pressure Aggregation (反压聚合)

CP 何时能接收 SGU 的新数据？必须满足三个条件：

1. **Serializer Idle**: 当前没有正在处理的多周期碰撞任务（即 FSM 处于 `PASS` 状态，且当前周期能处理完所有碰撞）。
2. **Q_COLL Ready**: 如果有碰撞任务，Q_COLL 必须不满。
3. **Q_NONCOLL Ready**: 如果有安全任务，Q_NONCOLL 必须不满。

```
assign stall_upstream = (state == REPLAY) || 
                        (|coll_mask && q_coll_full_i) || 
                        (|safe_mask && q_noncoll_full_i) ||
                        (pop_count(coll_mask) > 1); // 如果当前有>1个碰撞，下个周期必然Stall

assign ready_o = !stall_upstream;
```

------

**设计意图总结 (Architect's Note):**

通过这种**"Parallel-Safe / Serial-Collision"** 的非对称设计，我们完美解决了带宽匹配问题：

- **Common Case (全安全)**: 1 个周期完成路由，吞吐率 4 Spheres/Cycle。
- **Rare Case (多碰撞)**: 只有在极少数情况下（多个球体同时预测碰撞）才会降低流水线速度。
- 这符合 **Amdahl 定律**：优化高频场景（安全球），处理低频场景（碰撞球）。

------

### 5.2.6 Physical Pipeline View (物理流水线视图)

为了在处理复杂的非对称路由逻辑时仍能保持高主频（Target: 800MHz+），CP 采用 **3 级深度流水线**。

流水线必须处理两类反压源：

1. **Bank Conflict (Stage 1)**: 多个通道争抢同一个 SRAM Bank。
2. **Serializer Busy (Stage 3)**: 多个通道同时预测为碰撞，需要多周期串行写入。

#### **Pipeline Stage 1: Hash, Arbitrate & Address (哈希、仲裁与寻址)**

这是 SRAM 访问的发起级。

- **Logic Operations**:
  1. **COORD Hash**: 对 4 个输入的球体坐标执行移位和拼接，生成 `Bank_ID` 和 `Row_Addr`。
  2. **Bank Arbitration**: 检查 4 个 Lane + QUU 的 Bank 冲突。根据优先级（QUU > L0...）决定谁能访问。
  3. **SRAM Drive**: 驱动获胜请求的地址线和片选信号 (`cen`)。
- **Stall Behavior**:
  - 若发生 Bank 冲突，未获胜的 Lane 触发 **Local Replay**（在当前级保持，下一周期重试）。
  - 若收到 Stage 3 的 **Global Stall**，全级冻结。

#### **Pipeline Stage 2: Readback, Compare & Align (读回、比较与对齐)**

这是预测计算级，对应 SRAM 的数据返回周期。

- **Logic Operations**:
  1. **Data Capture**: 锁存 SRAM 读出的 8 个 Bank 数据，并根据 Stage 1 传递的路由信息，将正确的数据分发给对应的 Lane。
  2. **Ratio Prediction**: 执行 `cnt_coll > (cnt_noncoll >> S)` 比较逻辑，生成 4 个 `is_potential_coll` 标志位。
  3. **Geometry Alignment**: 将原始球体几何信息 (`sphere_geo_t`) 通过流水线寄存器透传，确保与预测结果对齐。
- **Stall Behavior**:
  - 若收到 Stage 3 的 **Global Stall**，流水线寄存器保持不变 (Clock Gating)。

#### **Pipeline Stage 3: Routing & Serialization (路由与串行化)**

- **Logic Operations**:
  1. **Mask Generation**: 根据 Stage 2 的输入生成 `coll_mask` (需要串行处理) 和 `safe_mask` (可以并行处理)。
  2. **Path A (Safe Stream)**:
     - 将所有 `safe_mask` 置位的任务并行打包。
     - 驱动 `q_noncoll_wdata` (Wide Bus) 和 `we` 信号。
  3. **Path B (Collision Stream)**:
     - 输入进入 **Collision Serializer**。
     - **Priority Encoder** 选择 `coll_mask` 中最低位的碰撞球体。
     - 驱动 `q_coll_wdata` (Narrow Bus) 和 `we` 信号。
- **Serializer FSM & Stall Generation**:
  - 如果 `pop_count(coll_mask) > 1`（即有多个碰撞）：
    - FSM 进入 `REPLAY` 状态。
    - 断言 **`stall_upstream` (Global Stall)** 信号。这会冻结 Stage 1 和 Stage 2，阻止新数据进入。
    - 在接下来的周期中，FSM 逐个处理剩余的碰撞球体。
  - 一旦所有碰撞处理完毕，释放 `stall_upstream`，流水线恢复流动。

------

### Pipeline Timing Diagram (流水线时序图例)

假设输入序列：

- **T0**: Data A (Lane 0, 1 碰撞; Lane 2, 3 安全) —— **严重拥塞**。
- **T1**: Data B (全安全)。

| **Clock** | **Stage 1 (Hash)** | **Stage 2 (Predict)** | **Stage 3 (Route)**     | **Action / Status**                                          |
| --------- | ------------------ | --------------------- | ----------------------- | ------------------------------------------------------------ |
| **C0**    | **Process A**      | (Empty)               | (Empty)                 | A 进入流水线。                                               |
| **C1**    | **Process B**      | **Process A**         | (Empty)                 | B 进入; A 在读 SRAM。                                        |
| **C2**    | (Stall - Hold B)   | (Stall - Hold A)      | **Process A (Cycle 1)** | **A 到达路由级**。 1. 写 Q_NONCOLL (L2, L3)。 2. 写 Q_COLL (L0)。 3. **检测到剩余碰撞 (L1)**，断言 Stall。 |
| **C3**    | (Stall - Hold B)   | (Stall - Hold A)      | **Process A (Cycle 2)** | **Serializer Replay**。 1. 写 Q_COLL (L1)。 2. 碰撞清空，释放 Stall。 |
| **C4**    | Process C          | **Process B**         | (Empty)                 | 流水线恢复。B 进入预测级。                                   |
| **C5**    | ...                | ...                   | **Process B**           | **B 到达路由级**。 1. 写 Q_NONCOLL (All)。 2. 无碰撞，无 Stall。 |

------

Architect's Note:

这种 3 级流水线 + 串行化停顿 的机制，通过牺牲极少数“多碰撞”周期的吞吐率（如 C2-C3），换取了在绝大多数“全安全”周期（如 C5）下的 4 Spheres/Cycle 全速性能。这是处理稀疏异常事件（Sparse Exception）的经典硬件设计模式。





------

# 5.3 Q_COLL & Q_NONCOLL (Task Buffering Queues) 

本节定义连接推测前端 (SGU + Predictor) 与执行后端 (CDU Cluster) 的中间存储子系统。由于前端产生任务的速率（高吞吐 Burst）与后端消耗任务的速率（高延迟计算）存在显著差异，且不同预测结果的任务具有截然不同的调度优先级，因此我们需要一组**不对称的缓冲队列**来实现流量隔离与整形。

这是一个非常明智的简化决策。

参考 *Energy-Efficient Realtime Motion Planning* (MPAccel) 采用 **Distributed Environment Memory (分布式环境存储)** 架构——即每个 CDU（或 CDU 组）拥有自己专属的环境 SRAM 副本，可以带来两个巨大的硬件红利：

1. **带宽卸载**: 彻底消除了 CDU 运行时对全局环境内存的争抢，消除了访存瓶颈。
2. **任务包瘦身**: 既然环境就在 CDU 手边，任务包就不再需要携带 32-bit 的庞大指针。

这一改动将直接使 `cdu_task_t` 的位宽减少约 **30%** (从 ~112 bits 降至 ~80 bits)，显著降低了 Q_NONCOLL 和 Q_COLL 的 SRAM 面积开销。

以下是针对这一变更重新编写的 **5.3.1** 和 **5.3.2** 完整内容。

------

### 5.3.1 Overview & Decoupling Role (概述与解耦角色)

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

### 5.3.2 Task Data Structure (任务数据包定义)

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



### 5.3.3 Q_COLL: High-Priority Queue (高优先级碰撞队列)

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

### 5.3.4 Q_NONCOLL: High-Throughput Queue (高吞吐安全队列) [Finalized]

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
  - **Write Depth**: **16 Lines**.
  - **Read Depth**: **64 Entries** (Equivalent).
  - *Rationale*: 由于 `MAX_SPHERES` 为 64，此深度足以缓存整个批次的所有任务，实现前端与后端的完全解耦。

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

### 5.3.5 Flow Control Signals (流控信号)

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
| **`rmask_noncoll_o`** | 4         | Output        | **有效性掩码 (随数据读出)**。 用于指示当前读出的宽字行 (320-bit) 中，哪几个槽位包含有效任务。 Distributor 使用此掩码来生成对 CDU Cores 的 `valid` 握手信号。 |

#### 3. Flow Control Logic Summary (逻辑交互摘要)

- **写入侧 (Back-pressure)**:
  - **Path A (Collision)**: `CP_Stall = (CP_Has_Coll_Task && Q_COLL_Full)`
  - **Path B (Safe)**: `CP_Stall = (CP_Has_Safe_Task && Q_NONCOLL_Full)`
  - **Aggregation**: `Ready_to_SGU = !(Path_A_Stall || Path_B_Stall)`
- **读取侧 (Arbitration)**:
  - **Priority 1**: `!empty_coll_o` $\rightarrow$ Read `Q_COLL` (1 Task) $\rightarrow$ Dispatch to 1 Core.
  - **Priority 2**: `!empty_noncoll_o` $\rightarrow$ Read `Q_NONCOLL` (4 Tasks) $\rightarrow$ Dispatch to N Cores (based on mask).
  - **Idle**: Both queues empty $\rightarrow$ Do nothing.





## 5.4 Dispatcher Unit (调度单元)

本模块位于任务队列与 CDU 计算核心之间。作为后端执行引擎的控制器，Dispatcher 负责执行 **优先级仲裁** 和 **任务分发**，确保计算资源被高效利用，同时严格遵守“碰撞优先”的调度原则。

### 5.4.1 Module Interface (接口定义)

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
    output logic [3:0]      cdu_valid_o     // 1 = Trigger Execution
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

### 5.4.2 Arbitration Logic (仲裁逻辑)

仲裁逻辑是 Dispatcher 的决策核心。为了贯彻 **"Collision-First" (碰撞优先)** 的设计理念，本单元采用带有门控条件的抢占式仲裁策略。

#### 1. Lazy Scheduling Strategy (懒惰调度策略)

与传统的“贪婪调度”（有任务就处理）不同，S-COPU 采用 **懒惰调度** 来处理低优先级的安全任务。

- **目的**: 刻意保持 CDU 计算资源的空闲状态，以便在突发的高优先级 `Q_COLL` 任务到达时，能够立即获得处理，实现零等待延迟。

- 门控条件 (allow_safe_dispatch):

  仅当满足以下任一条件时，才允许处理 Q_NONCOLL 中的任务：

  1. **Queue Pressure (队列压力)**: `q_noncoll_prog_full_i == 1`。队列已达到高水位线（例如 80%），必须“泄洪”以防止上游 Predictor 被阻塞。
  2. **All Predictions Done (预测完成)**: `all_preds_done_i == 1`。前端工作已结束，此时 CDU 处于收尾阶段，不再有新的碰撞任务产生风险。

  ```
  logic allow_safe_dispatch;
  assign allow_safe_dispatch = q_noncoll_prog_full_i || all_preds_done_i;
  ```

#### 2. Priority Rules (优先级规则)

每个时钟周期，仲裁器按照以下优先级顺序做出决策：

1. **Stop**: 如果所有 CDU Core 都忙 (`!any_core_ready`)，强制停止读取任何队列。
2. **Priority 1 (Serve Collision)**: 若 `!q_coll_empty`，**立即抢占**。
3. **Priority 2 (Serve Safe)**: 若 `Q_COLL` 为空 **且** `!q_noncoll_empty` **且** `allow_safe_dispatch` 为真，则服务安全任务。
4. **Idle**: 其他情况保持空闲（即使 Q_NONCOLL 中有少量数据也不处理）。

------

### 5.4.3 Distribution Logic (分发逻辑)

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

#### 3. Combined Logic Description (综合逻辑描述)

以下是仲裁与分发逻辑的 RTL 行为描述：



```
    // -----------------------------------------------------------------
    // 1. Resource Monitor (Combinational)
    // -----------------------------------------------------------------
    logic [1:0] target_core_idx;
    logic       any_core_ready;

    always_comb begin
        // Find First Ready Logic
        any_core_ready = |cdu_ready_i;
        if      (cdu_ready_i[0]) target_core_idx = 2'd0;
        else if (cdu_ready_i[1]) target_core_idx = 2'd1;
        else if (cdu_ready_i[2]) target_core_idx = 2'd2;
        else                     target_core_idx = 2'd3;
    end

    // -----------------------------------------------------------------
    // 2. Main Datapath Router (Combinational)
    // -----------------------------------------------------------------
    always_comb begin
        // Default assignments (No latches)
        q_coll_re_o    = 1'b0;
        q_noncoll_re_o = 1'b0;
        cdu_valid_o    = 4'b0;
        cdu_task_o     = '{default: '0}; // Zero out data bus

        // Only proceed if we have at least one worker available
        if (any_core_ready) begin
            
            // [PRIORITY 1] Collision Queue (Preemptive)
            if (!q_coll_empty_i) begin
                q_coll_re_o = 1'b1; // Pop Q_COLL
                
                // Route to Target Core
                cdu_task_o[target_core_idx]  = q_coll_rdata_i;
                cdu_valid_o[target_core_idx] = 1'b1; // Trigger Execution
            end
            
            // [PRIORITY 2] Safe Queue (Gated / Lazy)
            else if (!q_noncoll_empty_i && allow_safe_dispatch) begin
                q_noncoll_re_o = 1'b1; // Pop Q_NONCOLL (To advance pointer)

                // Bubble Check: Only dispatch if bit [79] is 1
                if (q_noncoll_rdata_i.valid) begin
                    cdu_task_o[target_core_idx]  = q_noncoll_rdata_i;
                    cdu_valid_o[target_core_idx] = 1'b1; // Trigger Execution
                end
                // Else: It's a bubble. cdu_valid_o remains 0.
                // The cycle is spent popping the bubble, CDU stays IDLE.
            end
            
            // [IDLE]
            // If Q_COLL empty AND (Q_NONCOLL empty OR !allow_safe_dispatch)
            // Do nothing. Preserve CDU availability.
        end
    end
```



## 5.5 Collision Detection Unit (CDU)

**CDU (Collision Detection Unit)** 是 S-COPU 的后端执行引擎，也是整个架构中算力最密集的子系统。它接收来自 Dispatcher 的球体任务，并在本地维护的 **Linear Octree (线性八叉树)** 环境地图中执行高精度的 **OOCD (Object-Oriented Collision Detection)** 算法。

CDU 的设计核心是为了解决传统架构中的 **“访存墙” (Memory Wall)** 和 **“分支发散” (Branch Divergence)** 问题。

### 5.5.1 Overview & Cluster Architecture (概述与集群架构)

为了应对复杂环境遍历带来的不确定延迟 (Variable Latency) 和高强度的随机访存需求，CDU 摒弃了传统的 SIMD（单指令多数据）架构，转而采用 **MIMD (Multiple Instruction Multiple Data)** 集群架构。

#### 1. Cluster Organization (集群组织)

CDU 子系统由 **4 个同构的计算核心 (CDU Cores)** 组成。

- **Physical Independence (物理独立)**: 4 个核心在物理布局上完全复制，互不共享逻辑资源（ALU、寄存器文件、控制逻辑）。
- **Logical Decoupling (逻辑解耦)**: 每个 Core 拥有独立的 **FSM (有限状态机)** 控制流。
  - Core 0 可能正在处理根节点（Root Node）的初次测试。
  - Core 1 可能已经深入到八叉树的第 5 层进行叶节点判定。
  - 这种设计确保了“简单任务”（快速判定安全）不会被“复杂任务”（深度递归遍历）所阻塞，最大化了集群的总体吞吐率。

#### 2. Distributed Environment Memory (DEM, 分布式环境存储)

为了彻底消除多核并行时的访存竞争 (Memory Contention)，S-COPU 采用了 **“数据本地化” (Data Localization)** 策略，而非共享内存架构。

- **Dedicated SRAM**: 每个 CDU Core 绑定一个专属的 **Single-Port SRAM** (256 * 24 bit per Core)。
- **Content Replication**: 静态环境地图（Linear Octree 数据）被完整地复制到这 4 个 SRAM Bank 中。
- **Architectural Benefits**:
  - **4x Bandwidth**: 总内存带宽随核心数线性扩展。4 个核心可以同时在任意地址读取数据，互不干扰。
  - **Deterministic Access**: 所有的内存访问都保证是 **固定延迟 (1 Cycle)**，消除了仲裁器带来的不确定性抖动，极大简化了核心流水线的设计。

#### 3. Top-Level Connectivity (顶层互连拓扑)

CDU 集群位于 Dispatcher 与 Result Collector 之间，形成了一个并行的处理阵列。

- **Input Side (To Dispatcher)**:
  - 连接 4 条独立的任务分发通道。
  - 提供 `ready` 信号作为反压反馈，指示各核心当前的忙闲状态。
- **Output Side (To Result Collector)**:
  - 连接 4 条独立的结果汇报通道。
  - 输出包含 `sphere_id` 和 `is_collision` 的布尔结果。



### 5.5.2 Module Interface (接口定义)

CDU Core 作为一个独立的计算实体，通过标准的 **Ready-Valid** 握手协议与外界交互。这种解耦设计使得核心能够容忍任意长度的计算延迟（由八叉树遍历深度决定），而不会破坏系统的时序约束。

#### 1. Signal Definition (信号定义)



```
module cdu_core_unit import scopu_pkg::*; (
    // ---------------------------------------------------------
    // 1. System Signals
    // ---------------------------------------------------------
    input  logic           clk,
    input  logic           rst_n,

    // ---------------------------------------------------------
    // 2. Dispatcher Interface (Slave Port)
    // ---------------------------------------------------------
    // Function: Receive task from Dispatcher
    input  logic           task_valid_i,   // Request from Dispatcher
    input  cdu_task_t      task_payload_i, // [79:0] {cx, cy, cz, r2, id}
    output logic           task_ready_o,   // Feedback: 1 = IDLE, can accept new task

    // ---------------------------------------------------------
    // 3. Result Collector Interface (Master Port)
    // ---------------------------------------------------------
    // Function: Push result to Collector
    output logic           result_valid_o, // Request to Collector
    output cdu_result_t    result_payload_o, // {is_coll, id}
    input  logic           result_ready_i, // Backpressure from Collector

    // ---------------------------------------------------------
    // 4. DEM Interface (SRAM Master Port)
    // ---------------------------------------------------------
    // Function: Read-Only access to private Distributed Environment Memory
    // Note: Write port is controlled by System Controller during config
    output logic [7:0]      dem_addr_o,     // Index (0~255)
    output logic           dem_re_o,       // Read Enable
    input  dem_node_t      dem_rdata_i     // 24-bit Node Data (1 cycle latency)
);
```

#### 2. Protocol Timing (协议时序)

CDU Core 的生命周期由握手信号严格控制：

- **Input Phase (Task Acceptance)**:
  - 当 FSM 处于 `S_IDLE` 状态时，`task_ready_o` 置为 **1**。
  - 当 `task_valid_i` 和 `task_ready_o` 同时为高时，在时钟上升沿**锁存** `task_payload_i`。
  - 下一周期，FSM 跳转至 `S_FETCH`，`task_ready_o` 拉低为 **0** (Busy)。
- **Processing Phase (Busy)**:
  - 在此阶段（可能持续 3~50 个周期），`task_ready_o` 保持为低，拒绝任何新任务。
  - 核心独占 DEM 接口，`dem_re_o` 和 `dem_addr_o` 根据遍历逻辑不断变化。
- **Output Phase (Result Commit)**:
  - 当遍历结束（发现碰撞或栈空）时，FSM 进入 `S_REPORT`。
  - 核心置高 `result_valid_o` 并驱动 `result_payload_o`。
  - 一旦检测到下游 `result_ready_i` 为高，表示结果已成功传输。
  - 下一周期，FSM 重置回 `S_IDLE`，`task_ready_o` 恢复为高，准备接收下一个球体。

#### 3. Data Types (数据类型)

为了保证模块间接口的清晰性，使用 SystemVerilog `struct` 定义总线：

**Input Task Payload (`cdu_task_t`)**:

- `[15:0]  cx`: 球心 X (Q2.14)。
- `[31:16] cy`: 球心 Y (Q2.14)。
- `[47:32] cz`: 球心 Z (Q2.14)。
- `[63:48] r_sq`: 半径平方 ($R^2$, Q2.14)。
- `[69:64] sphere_id`: 任务追踪 ID。
- `[78:70] padding`: 预留位。
- `[79]    valid`: 有效位。

**Output Result Payload (`cdu_result_t`)**:

- `[5:0]   sphere_id`: 回传 ID (Copy from Input)。
- `[6:6]   is_coll`: 碰撞标志 (1=Collision, 0=Safe)。
- `[54:7]  center`: 球心坐标 $\{cx, cy, cz\}$ (3x Q2.14, Copy from Input, for QUU hashing)。



------

### 5.5.3 CDU Core Microarchitecture (核心微架构)

CDU Core 被设计为一个由 FSM 驱动的 **DFS (深度优先搜索) 遍历引擎**。其数据通路 (Datapath) 包含四个关键子模块：任务锁存器、遍历堆栈、隐式几何生成器以及求交算术单元 (ALU)。

#### 1. Input Task Latching (输入任务锁存)

在遍历开始前，Core 首先锁存来自 Dispatcher 的球体参数。由于整个遍历过程（可能持续数十个周期）都是针对同一个球体，这些寄存器在任务执行期间保持静态，不需要重新加载。

- **Registers**:
  - `sphere_cx`, `sphere_cy`, `sphere_cz` (16-bit Q2.14)
  - `sphere_r2` (16-bit Q2.14, 半径的平方)
  - `sphere_id` (Task ID)

#### 2. Traversal Stack (遍历堆栈)

为了支持 DFS 回溯算法，CDU Core 内部集成了一个专用的 **LIFO (后进先出) 寄存器堆栈**。鉴于八叉树最大深度被限制为 6 层，栈的深度极浅，这使得我们可以直接使用寄存器而非 SRAM 实现，支持单周期 Push/Pop 操作。

- **Depth**: **8 Entries** (Level 0 ~ 6，预留溢出保护)。
- **Entry Width**: **56 bits** (Packed)。
  - `[7:0] node_addr` (8-bit): 当前节点在 DEM 中的索引。
  - `[23:8] center_x` (16-bit): 当前节点的几何中心 X。
  - `[39:24] center_y` (16-bit): 当前节点的几何中心 Y。
  - `[55:40] center_z` (16-bit): 当前节点的几何中心 Z。
  - *Note*: 当前层级 `current_level` 由 FSM 外部计数器维护。

#### 3. Implicit Geometric Generator (隐式几何生成器)

这是 CDU 节省存储空间的核心逻辑。它是一个纯组合逻辑模块，负责根据父节点的几何信息，即时推导子节点的空间范围。

- **Input**:

  - `parent_center` (x, y, z)
  - `current_level` (0~6)
  - `child_idx` (0~7, 即要访问哪个象限)

- **Logic**:

  1. Step Calculation: 根据层级查找步长表 (LUT)。

     $$Step = \text{World\_Size} \gg (\text{current\_level} + 2)$$

     (例如: Level 0 时，步长为 $1.8/4 = 0.45$)

  2. Center Update:

     $$Child\_X = \text{parent\_cx} + ((\text{child\_idx}[0]) ? +Step : -Step)$$

     $$Child\_Y = \text{parent\_cy} + ((\text{child\_idx}[1]) ? +Step : -Step)$$

     $$Child\_Z = \text{parent\_cz} + ((\text{child\_idx}[2]) ? +Step : -Step)$$

- **Output**: `child_center` (x, y, z)，直接送入堆栈或 ALU。

#### 4. Intersection & Pruning ALU (求交与剪枝 ALU)

ALU 负责执行具体的几何测试。为了提高效率，S-COPU 采用 **两级剪枝策略 (Two-Stage Pruning)**。

- **Stage 1: Sphere-Box Intersection (球体-节点求交)**

  - **目的**: 验证球体是否真的接触到了从 Stack 弹出的这个节点 AABB。

  - **算法**: **Arvo's Algorithm** (寻找 AABB 上最近点)。

    1. 计算节点半宽: $h = \text{World\_Size} \gg (\text{current\_level} + 1)$。

    2. Clamp 操作 (寻找最近点 $P$):

       $$P_x = \text{Clamp}(\text{sphere\_cx}, \text{node\_cx}-h, \text{node\_cx}+h)$$

       (同理计算 $P_y, P_z$)

    3. 距离平方计算:

       $$\Delta x = P_x - \text{sphere\_cx}$$

       $$Dist^2 = \Delta x^2 + \Delta y^2 + \Delta z^2$$

  - **Result**: 若 $Dist^2 > \text{sphere\_r2}$，则**不相交**。FSM 直接丢弃该节点（Backtrack）。

- **Stage 2: Octant Overlap Masking (象限重叠掩码)**

  - **目的**: 如果 Stage 1 判定相交，通过简单的平面测试，快速判断球体可能接触到该节点的哪几个子象限 (0~7)，生成 `overlap_mask`。

  - 逻辑:

    仅比较球心与节点中心。

    $$X\_Overlap = (\text{sphere\_x} + r > \text{node\_x}) \ll 1 \ | \ (\text{sphere\_x} - r < \text{node\_x})$$

    (组合 X, Y, Z 三轴的比较结果生成 8-bit Mask)

  - Result: traverse_mask = valid_mask & overlap_mask。

    只有既存在于内存中、又与球体几何重叠的子节点，才会被压入栈中继续遍历。

#### 5. Address Calculation Logic (地址计算逻辑)

用于计算下一个子节点在 SRAM 中的物理地址。为了匹配 5.5.4 节定义的压缩格式，偏移量计算仅统计 Inner Nodes (01)。

- **Logic**:
  对于要访问的子节点索引 $k$：

  $$\text{Offset} = \text{Count\_Inner\_Nodes}(\text{child\_status} \ \& \ \text{mask\_lower\_than\_k})$$

  $$\text{Next\_Addr} = \text{child\_base\_idx} + \text{Offset}$$

  *(注: `Count_Inner_Nodes` 仅统计状态为 `01` 的 2-bit 字段数量)*

- **Timing**: 单周期完成，直接驱动 DEM 地址总线。



------

### 5.5.4 Distributed Environment Memory (DEM, 分布式环境存储)

为了彻底解决多核并行时的访存竞争 (Memory Contention) 问题，S-COPU 实施了 **全量数据复制 (Full Data Replication)** 策略。每个 CDU Core 拥有自己专属的静态环境地图副本。

鉴于目标应用场景为 **稀疏障碍物环境**（例如机械臂工作空间中的桌子、货架等少数 AABB 物体），我们采用了一种高度压缩的 **Linear Octree (线性八叉树)** 存储格式，将环境描述压缩至 KB 级别。

#### 1. Physical Specifications (物理规格)

- **Memory Type**: Single-Port Synchronous SRAM (单端口同步 SRAM)。
- **Capacity**: **768 Bytes** per Core。
  - **Entries**: **256 Nodes**。
  - *Rationale*: 依据 MPAccel 论文中的基准，简单的稀疏环境仅需约 50-100 个节点。配置 256 个节点提供了充足的余量，允许 S-COPU 应对中等复杂度的非结构化环境。
- **Word Width**: **24 bits**。
  - 一次读取即可获取当前节点的完整拓扑描述（指针 + 掩码）。
- **Addressing**: **8-bit Node Index** (0 ~ 255)。

#### 2. Compact Node Format (24-bit 紧凑节点格式)

每个 24-bit 字描述八叉树中的一个 **父节点**。该格式采用了 **“Dadu-P 状态位” (Status-Bits)** 设计，以支持零延迟的叶节点检测和极致的存储压缩。

| **Bits**  | **Field Name**       | **Width** | **Description**                                              |
| --------- | -------------------- | --------- | ------------------------------------------------------------ |
| `[7:0]`   | **`child_base_idx`** | 8         | **子节点基址 (Child Base Index)**。 指向 SRAM 中子节点数组的起始行号 (0~255)。 *注意：仅当该节点包含非叶子子节点时有效。* |
| `[23:8]`  | **`child_status`**   | 16        | **子节点状态域 (Child Status)**。 包含 8 个 2-bit 的状态码，对应 8 个象限。<br>`00`: Empty (空气)<br>`01`: Inner Node (内部节点)<br>`10`: Occupied (障碍物叶节点)<br>`11`: Reserved |

#### 3. Decoding & Interaction Logic (解码与交互逻辑)

硬件 FSM 在遍历过程中，利用状态码来决定下一步动作。

对于当前节点的第 $k$ 个象限 ($k \in 0..7$)，提取 `status = child_status[2k+1 : 2k]`：

- **Case 1: Empty Space (00)**

  - Action: **Safe / Skip**。该区域无障碍物，无需任何计算。

- **Case 2: Obstacle Hit (10)**

  - Action: **Collision Detected**。立即终止遍历，向 Result Collector 报告碰撞。
  - *Storage Note*: 这种节点虽然逻辑上存在，但在 SRAM 中**不占用**子节点槽位（因为它没有下一级了），从而节省了存储空间。

- **Case 3: Internal Node (01)**

  - Action: **Traverse Down**。

    1. 计算子节点地址 (仅统计在该节点之前的 Internal Node 数量)：

       $$Offset = \text{Count\_Inner\_Nodes}(\text{child\_status}[2k-1 : 0])$$

       $$Next\_Addr = \text{child\_base\_idx} + Offset$$

    2. 将当前状态压栈。

    3. 以 `Next_Addr` 读取 SRAM，进入下一层。

#### 4. Compression Efficiency (压缩效率分析)

这种数据结构极大地利用了环境的稀疏性：

1. **空区域不存**: 大部分空间是空气，不消耗 SRAM。
2. **叶子不存**: 如果一个区域是实心障碍物，我们在父节点就通过 `leaf_mask` 确认了，不需要存储该叶子节点的具体内容。
3. **无指针链表**: 兄弟节点连续存储，共享一个 Base Index，省去了 7 个指针的空间。



------

### 5.5.5 OOCD Algorithm & Arithmetic (算法与算术逻辑)

CDU 的核心计算任务是执行 **Sphere-AABB (Axis-Aligned Bounding Box)** 求交测试。为了适配 FPGA/ASIC 的硬件特性并满足时序收敛要求，我们将标准的几何算法进行了 **定点化 (Fixed-Point)**、**去开方化 (Square-Root-Free)** 以及 **流水线化 (Pipelined)** 处理。

#### 1. Mathematical Foundation (数学基础)

-- **Coordinate Format (坐标格式)**: 采用 **16-bit Q2.14** 定点数格式。

  - **Range**: $[0, 1.8]$ m (覆盖 1.8m 工作空间)。
  - **Precision**: $\epsilon \approx 0.061\ \text{mm}$ ($1/16384\ m$).

- **World Parameters (世界参数)**:

  - $W$: World Size ($1.8$).
  - $L$: Current Tree Level ($0 \dots 6$).

- Collision Condition (碰撞条件):

  为了避免昂贵的硬件开方运算，所有距离比较均在“平方域”内进行：

  $$Dist^2 < Radius^2$$

#### 2. Pipeline Stage 1 (EX1): Implicit Geometry & Clamping (隐式几何与钳位)

本阶段主要由加减法器和多路选择器构成，负责从父节点推导子节点空间，并寻找 AABB 上距离球心最近的点 $P$。

- **Input**: Parent Center $\mathbf{C}_{parent}$, Level $L$, Child Index $k$, Sphere Center $\mathbf{S}$.

- Step 1: Geometry Recovery (几何恢复)

  硬件根据当前层级查找预设步长表，并根据子节点索引 $k$ 的二进制位计算子节点中心 $\mathbf{C}_{child}$：

  

  $$Step = W \gg (L + 2)$$

  $$\mathbf{C}_{child} = \mathbf{C}_{parent} \pm Step$$

  

  (注：$\pm$ 由 $k$ 的对应位决定)

- Step 2: Half-Width Calculation (半宽计算)

  

  $$h = Step$$

- Step 3: Clamping (寻找最近点)

  利用 Arvo's Algorithm，在三个轴上独立计算球心 $\mathbf{S}$ 到 AABB 的投影点 $P$ 的距离分量 $\Delta$。

  对于轴 $i \in \{x, y, z\}$：

  

  $$\text{Box}_{min} = C_{child}.i - h$$

  $$\text{Box}_{max} = C_{child}.i + h$$

  $$P_i = \text{Clamp}(S_i, \text{Box}_{min}, \text{Box}_{max})$$

  $$\Delta_i = S_i - P_i$$

- **Pipeline Register**: EX1 结束时，硬件锁存三个分量差值 $(\Delta x, \Delta y, \Delta z)$，共 $16 \times 3 = 48$ bits。

#### 3. Pipeline Stage 2 (EX2): Distance Squared & Decision (平方求和与判决)

本阶段包含最耗时的乘法运算，负责计算欧几里得距离的平方并生成控制掩码。

- **Input**: Deltas $(\Delta x, \Delta y, \Delta z)$ from EX1 register, Sphere Radius Squared $R^2$.

- Step 4: Squared Summation (平方求和)

  利用三个并行乘法器和一个加法树：

  

  $$Dist^2 = (\Delta x)^2 + (\Delta y)^2 + (\Delta z)^2$$

- Step 5: Collision Logic (碰撞判决)

  

  $$\text{is\_coll} = (Dist^2 < R^2)$$

  - 若为真，且当前节点为叶子节点 (Leaf)，则触发全局碰撞信号。
  - 若为真，且当前节点为内部节点 (Internal)，则触发下钻遍历。

- Step 6: Pruning Mask Generation (前瞻剪枝掩码)

  并行计算球体与子节点 8 个象限的重叠情况，生成 overlap_mask：

  

  $$\text{overlap\_mask}[k] = (\text{Visit}_{kx}\_x) \ \& \ (\text{Visit}_{ky}\_y) \ \& \ (\text{Visit}_{kz}\_z)$$

  

  该掩码与 DEM 读出的 valid_mask 相与，决定哪些子节点需要被压入栈中。

#### 4. Hardware Latency & Throughput (硬件延迟与吞吐)

为了确保在 **800 MHz** (1.25 ns Period) 下的时序收敛，上述逻辑被严格切分为两个周期。

- **Latency**: **2 Cycles** (从数据到达 CDU 到结果可用)。
- **Throughput (Peak)**: **1 Operation / Cycle**。仅代表算术单元的流水线填满时的峰值算力。
- **Effective Throughput**: 实际八叉树遍历吞吐量受限于 FSM 控制逻辑。由于需要等待判决结果以决定搜索方向，单核的有效吞吐约为 **1/3 Operation / Cycle**。 

---

### 5.5.6 Control State Machine (控制状态机)

CDU Core 的控制逻辑被实现为一个 **Mealy 型有限状态机**。它负责管理遍历栈（Stack）的操作（Push/Pop），驱动流水线，并根据算术单元的反馈（碰撞/安全/剪枝）决定下一跳的去向。

#### 1. State Definitions (状态定义)

为了适配 5.5.4 节定义的 **2 级流水线 (2-Cycle Latency)**，FSM 引入了等待状态以对齐时序。

- **S_IDLE (空闲态)**:
  - 等待 Dispatcher 的 `task_valid` 信号。
  - 接收任务后，复位 Stack，将 **Root Node** 压入栈顶，跳转至 S_FETCH。
- **S_FETCH (取指态)**:
  - 检查 Stack 状态。
  - **Empty**: 遍历结束且未发现碰撞，说明路径安全。跳转至 S_IDLE (Report Safe)。
  - **Not Empty**: 从 Stack 弹出（或读取）栈顶节点信息。驱动 DEM 的 `addr` 和 `re`。跳转至 S_WAIT。
- **S_WAIT (流水线等待/EX1)**:
  - **Hardware Event**: 等待 SRAM 数据返回；同时 ALU 执行 EX1 (几何生成 & Clamping)。
  - **Action**: 无条件跳转至 S_DECIDE。
  - *Note*: 此状态用于吸收 SRAM 的同步读延迟和 EX1 的组合逻辑延迟。
- **S_DECIDE (判决/EX2)**:
  - **Hardware Event**: ALU 执行 EX2 (平方求和 & 比较)。
  - **Logic**: 在周期末尾采样 `is_coll` 和 `overlap_mask`，决定下一步操作（见下文）。
- **S_REPORT (报告态)**:
  - 锁存碰撞结果，置高 `result_valid_o`。
  - 等待 Result Collector 握手后，返回 S_IDLE。

#### 2. Decision Logic in S_DECIDE (判决逻辑)

这是 FSM 最核心的决策环节。根据 EX2 输出的信号和 DEM 读回的掩码，FSM 从以下三个分支中选择其一：

**Branch A: Pruning / Miss (剪枝/未命中)**

- **Condition**: `!is_coll` (球体与当前节点 AABB 不相交)。
- **Action**: **Drop & Next**。
  - 当前路径是安全的，丢弃当前节点。
  - 直接跳转回 **S_FETCH**，处理栈中的下一个节点（回溯）。

**Branch B: Collision Confirmation (碰撞确认)**

- **Condition**: `is_coll` **AND** `(leaf_mask & overlap_mask != 0)`。
  - 即：球体不仅撞到了节点，而且撞到的那个象限恰好是叶子节点（障碍物）。
- **Action**: **Abort & Report**。
  - 设置 `is_collision_o = 1`。
  - 跳转至 **S_REPORT**。

**Branch C: Traversal / Drill-down (继续遍历)**

- **Condition**: `is_coll` **AND** `(leaf_mask & overlap_mask == 0)`。
  - 即：球体撞到了节点，但接触的部分都是内部节点（树枝），需要进一步细分。
- **Action**: **Push Children**。
  - 计算有效子节点掩码：`push_mask = valid_mask & overlap_mask`。
  - 根据 `push_mask` 计算相关子节点的地址，并将其压入 Stack。
  - 跳转回 **S_FETCH**。
  - *注：若有多个子节点需压栈，FSM 可能在此状态停留数个周期，或利用宽位栈一次性压入。*

#### 3. State Transition Diagram (状态流转图)

```mermaid
stateDiagram-v2
    direction TB

    %% 状态定义 (State Definitions)
    state "S_IDLE (Wait)" as IDLE
    state "S_FETCH (Check Stack)" as FETCH
    state "S_WAIT (Latency)" as WAIT
    state "S_DECIDE (Judgment)" as DECIDE
    state "S_REPORT (Output)" as REPORT

    %% 初始状态
    [*] --> IDLE

    %% 1. 任务开始 (移除 = 和 [])
    %% 原文: task_valid_i = 1 [Action: Push Root]
    %% 修改: 使用文本描述，避免语法冲突
    IDLE --> FETCH : Start Task (Push Root Node)

    %% 2. 循环入口
    FETCH --> IDLE : Stack Empty (Result Safe)
    FETCH --> WAIT : Stack Not Empty (Pop Node Read DEM)

    %% 3. 流水线延迟
    WAIT --> DECIDE : Always (Latch EX1 Result)

    %% 4. 核心判断分支 (Critical Path)
    %% 移除 ! & 等符号，改用自然语言
    DECIDE --> FETCH : No Collision (Prune Drop Node)
    DECIDE --> FETCH : Collision Internal Node (Push Children)
    DECIDE --> REPORT : Collision Leaf Node (Confirmed)

    %% 5. 完成
    REPORT --> IDLE : Handshake Done (Clear Status)

    %% 注释 (Notes)
    note right of WAIT
        Hardware Event:
        Geometry Gen
    end note

    note right of DECIDE
        Hardware Event:
        Square Sum Compare
    end note
```



#### 4. Timing & Latency Hiding (时序与延迟隐藏)

尽管引入了多周期操作，但由于 CDU 的任务是独立的：

1. **Throughput**: 整个 loop (Fetch -> Wait -> Decide) 耗时 3 个时钟周期。意味着每 3 个周期处理一个八叉树节点。
2. **Frequency**: 由于流水线切分，主频可达 800MHz。
3. **Efficiency**: 相比于单周期 400MHz 的设计，这种 3 周期 800MHz 的设计虽然处理单个节点稍慢，但提供了更好的时序裕量（Timing Margin），并且允许我们在 EX2 中加入更复杂的剪枝逻辑而不影响主频。

#### 5. Output Signal Generation (输出信号生成)

- **`valid_o`**: 仅在 `S_REPORT` (碰撞) 或 `S_FETCH` 检测到空栈 (安全) 时置 1。
- **`is_coll_o`**:
  - 在 `S_REPORT` 时置 `1`。
  - 在 `S_FETCH` (Stack Empty) 时置 `0`。
- **`sphere_id_o`**: 直接透传当前锁存的任务 ID。



## 5.6 Result Collector (结果收集单元)

鉴于 S-COPU 主要用于快速剔除无效轨迹，系统不再回传逐个球体的检测结果，而是采用 **“全批次聚合 (Batch Aggregation)”** 策略。Result Collector 的职责简化为实时维护当前批次（Batch/Trajectory）的全局安全状态，并在所有任务完成后向主机报告唯一的 **最终结果 (Final Pass/Fail Result)**。

### 5.6.1 Design Strategy (设计策略)

- Boolean Reduction (布尔归约):

  忽略具体的 sphere_id，利用逻辑 OR 运算将所有 CDU Core 的 is_coll 信号聚合成一个全局的 "Sticky Collision Flag" (粘滞碰撞标志)。

- In-Flight Tracking (在途任务追踪):

  使用一个 Up/Down Counter (加减计数器) 来跟踪当前硬件流水线中剩余的任务数量，以精确判断批次是否结束。

  - Dispatcher 发出任务 $\rightarrow$ 计数器 +1。
  - CDU 返回结果 $\rightarrow$ 计数器 -1。
  - 计数器归零 $\rightarrow$ 批次完成。

### 5.6.2 Internal Logic (内部逻辑)

Result Collector 主要包含三个寄存器逻辑块：

#### 1. Collision Sticky Bit (粘滞碰撞位)

这是一个“一旦置位，必须显式清除”的标志位。

- **Reset**: 在新批次开始前（由主机写寄存器或 Dispatcher 信号触发）清零。

- **Update**: 每个时钟周期，检查所有 CDU 的反馈。

  $$Global\_Coll\_Reg \Leftarrow Global\_Coll\_Reg \ | \ (cdu\_valid[0] \& cdu\_result[0].is\_coll) \ | \ ... \ | \ (cdu\_valid[3] \& cdu\_result[3].is\_coll)$$

- **Effect**: 只要任何一个球体报告了碰撞，该位就变为 `1` 并保持，直到批次结束。

#### 2. Task In-Flight Counter (在途计数器)

用于判断何时产生中断。

- **Increment**: 当 Dispatcher 成功分发一个任务时 (`dispatcher_fire_i`)。
- **Decrement**: 当任意 CDU 完成一个任务时 (`PopCount(cdu_valid_i)`)。
- **Completion**: 当 `Dispatcher_Done` 信号有效 **且** `Counter == 0` 时，触发 `batch_done_o`。

#### 3. Interrupt Generation (中断生成)

- **Done Interrupt**: 正常完成所有计算，CPU 读取 `Global_Coll_Reg` 获取最终结果。
- **Fail-Fast Interrupt (Optional)**: (可选) 如果 `Global_Coll_Reg` 变高，立即触发中断。允许 CPU 提前终止后续的轨迹生成（无需等待当前批次剩下的球体跑完）。

### 5.6.3 Module Interface (接口定义)

接口变得极其简单，不再有流式数据总线，只有一个状态接口。

```
module result_collector import scopu_pkg::*; (
    input  logic           clk,
    input  logic           rst_n,

    // ---------------------------------------------------------
    // 1. Control Signals (From Controller/Dispatcher)
    // ---------------------------------------------------------
    input  logic           batch_start_i,    // Reset internal flags
    input  logic           dispatcher_fire_i,// Increment Counter (+1 task)
    input  logic           all_tasks_sent_i, // Dispatcher has finished its job

    // ---------------------------------------------------------
    // 2. Upstream: From 4 CDU Cores
    // ---------------------------------------------------------
    input  logic [3:0]     cdu_valid_i,      // Handshake Request
    input  cdu_result_t    cdu_result_i [3:0], // Result Payload {is_coll, center...}
    // Note: No 'ready' output needed. Collector allows simple fire-and-forget.

    // ---------------------------------------------------------
    // 3. System Interface (CSR / Interrupt)
    // ---------------------------------------------------------
    output logic           irq_done_o,       // Interrupt: Batch Complete
    output logic           final_result_o,   // 1=Collision (Fail), 0=Safe (Pass)
    output logic           is_busy_o         // 1=Tasks still running
);
```



## 5.7 Query Update Unit (QUU)

**Query Update Unit (QUU)** 是 S-COPU 架构中的反馈学习模块。它负责根据 CDU 的实际检测结果更新 **CHT (Collision History Table)**。

为了在高杂乱度环境中平衡预测准确率与内存带宽开销，QUU 采用了 **基于计数器的统计更新 (Counter-based Statistical Update)** 和 **概率性写入 (Probabilistic Write)** 策略。

### 5.7.1 Functional Overview (功能概述)

QUU 监听 CDU 的输出，并对 CHT 执行 **读-改-写 (Read-Modify-Write)** 操作：

1. **Addressing (寻址)**: 利用任务的空间坐标生成哈希索引。
2. **Statistics (统计)**: 维护两个饱和计数器 (`COLL` 和 `NONCOLL`)。
3. **Traffic Control (流量控制)**: 对“无碰撞”结果进行概率性过滤，大幅降低写回流量。

### 5.7.2 CHT Entry Structure (表项结构)

CHT 的每个条目不再存储具体的节点地址，而是存储两个 **饱和计数器 (Saturating Counters)**。

| **Fields**        | **Width** | **Description**                                              |
| ----------------- | --------- | ------------------------------------------------------------ |
| **`COLL_CNT`**    | 4-bit     | **碰撞计数器**。 记录该位置发生碰撞的次数。 饱和上限为 15。  |
| **`NONCOLL_CNT`** | 4-bit     | **安全计数器**。 记录该位置被判定为安全的次数。 饱和上限为 15。 |

- **Decision Logic**: Predictor 在读取 CHT 时，会比较这两个计数器（例如：若 `COLL_CNT > Threshold * NONCOLL_CNT `，则预测为碰撞）。

### 5.7.3 Update Policy & Logic (更新策略与逻辑)

QUU 根据 CDU 返回的布尔结果 (`is_coll`) 执行不对称的更新逻辑。

> **Consistency Note**: QUU 执行的读-改-写 (RMW) 操作可能跨越多个周期。系统**允许**在此期间发生读后写 (Read-After-Write) 数据陈旧。即：当 QUU 正在更新地址 A 的计数器时，Predictor 可能读取到更新前的旧值。这种非强一致性模型对于统计预测的准确率影响可忽略。

#### 1. Case A: Collision Detected (发现碰撞)

- **Strategy**: **Always Update (始终更新)**。
- **Rationale**: 碰撞是稀疏且关键的事件 (Critical Event)，必须零遗漏地记录，以保证召回率 (Recall)。
- **Action**:
  1. 读取 CHT 当前条目。
  2. `COLL_CNT` 加 1 (若已达最大值则保持不变)。
  3. 写回 CHT。

#### 2. Case B: Safe / No Collision (安全)

- **Strategy**: **Probabilistic Update (概率性更新)**。
- **Rationale**: 在绝大多数场景中，>90% 的查询都是安全的。如果每次安全都写回 CHT，会造成巨大的内存带宽浪费和功耗开销，且对准确率提升边际递减。
- **Action**:
  1. 生成一个随机数 $R$。
  2. 比较 $R < U$ (其中 $U$ 是预设的更新阈值，如 10%)。
  3. **Hit**: 读取 CHT $\rightarrow$ `NONCOLL_CNT` 加 1 $\rightarrow$ 写回。
  4. **Miss**: **Drop (丢弃)**。不执行任何存储操作。

#### 3. Reset Mechanism (重置机制)

- **Timing**: 在每次 **Motion Planning Query (运动规划查询)** 结束时（即一批轨迹生成完毕，机器人准备规划下一段动作时）。
- **Action**: 全局重置 CHT。
- **Rationale**: 环境是动态的，旧的历史统计数据会产生误导。

### 5.7.4 Internal Architecture (内部架构)

为了支持上述逻辑并解决“嗅探”接口无反压的问题，QUU 内部集成了一个缓冲队列：

- **Update Buffer (FIFO)**: 
  - **Depth**: 16 Entries.
  - **Function**: 专门缓存待处理的 **碰撞 (Collision)** 事件。
  - **Rationale**: 虽然平均更新率较低，但系统可能出现瞬时的“碰撞爆发” (Burst)。FIFO 确保在高负载下核心的 RMW 操作不会导致关键的碰撞记录丢失。*注：安全 (Non-Collision) 事件由于可丢弃，不进入 FIFO，遇到 Busy 直接抛弃。*
- **Coordinate Hasher**: 输入球心坐标 $(x, y, z)$，输出 CHT 索引地址。
  - $Addr = \text{Hash}(Cx, Cy, Cz) \ \% \ \text{TableSize}$
- **PRNG (Pseudo-Random Number Generator)**: 一个简单的 LFSR (线性反馈移位寄存器)，用于生成随机数参与概率判决。
- **Saturating Adder**: 4-bit 加法器，具有溢出保护功能 (`if val < 15, val++`).

### 5.7.5 Module Interface (接口定义)

QUU 直接监听所有 CDU Cores 的输出总线。为了处理可能的并发更新，内部包含多路仲裁逻辑或顺序处理逻辑。



```
module query_update_unit import scopu_pkg::*; (
    input  logic           clk,
    input  logic           rst_n,

    // ---------------------------------------------------------
    // 1. System Control
    // ---------------------------------------------------------
    // Global reset signal triggered after each Motion Planning Query
    input  logic           global_cht_reset_i, 
    // Tuning parameter U (e.g., 8-bit probability threshold)
    input  logic [7:0]     update_prob_threshold_i, 

    // ---------------------------------------------------------
    // 2. Sniffing Interface: From 4 CDU Cores
    // ---------------------------------------------------------
    // 直接监测 4 个核心的返回结果
    input  logic [3:0]     cdu_valid_i,
    input  cdu_result_t    cdu_result_i [3:0],

    // ---------------------------------------------------------
    // 3. Output: CHT Update Interface (Read-Modify-Write)
    // CHT usually requires a read port and a write port
    output logic           cht_re_o,       // Read Request
    output logic [11:0]    cht_addr_o,     // Hash Address
    input  logic [7:0]     cht_rdata_i,    // {COLL[3:0], NONCOLL[3:0]}
    
    output logic           cht_we_o,       // Write Enable
    output logic [7:0]     cht_wdata_o     // Updated Counts
);
```

### 5.7.6 Implementation Logic (RTL逻辑片段)

```
    // 1. LFSR for Probabilistic Update
    logic [7:0] lfsr_val;
    always_ff @(posedge clk) begin
        lfsr_val <= {lfsr_val[6:0], lfsr_val[7] ^ lfsr_val[5] ^ lfsr_val[4] ^ lfsr_val[3]}; 
    end

    // 2. Decision Logic
    logic do_update;
    always_comb begin
        if (selected_result.is_coll) begin
            do_update = 1'b1; // Always update on collision
        end else begin
            do_update = (lfsr_val < update_prob_threshold_i); // Probabilistic
        end
    end

    // 3. Saturating Add Logic (Combinational)
    logic [3:0] next_coll, next_noncoll;
    always_comb begin
        // Unpack
        logic [3:0] cur_coll    = cht_rdata_i[7:4];
        logic [3:0] cur_noncoll = cht_rdata_i[3:0];

        // Saturating Add
        if (selected_result.is_coll) begin
            next_coll    = (cur_coll == 4'd15) ? 4'd15 : cur_coll + 1;
            next_noncoll = cur_noncoll;
        end else begin
            next_coll    = cur_coll;
            next_noncoll = (cur_noncoll == 4'd15) ? 4'd15 : cur_noncoll + 1;
        end
        
        cht_wdata_o = {next_coll, next_noncoll};
    end
    
    // Note: A state machine is needed here to handle the Read -> Wait -> Write cycle
```





# 6. System Integration & Implementation (系统集成与实现)

本章详述 S-COPU 的顶层集成方案、目标工艺节点的物理约束以及资源利用率的预估。作为一款针对嵌入式机器人系统设计的协处理器，S-COPU 在系统集成层面遵循 **"Small-Footprint" (小面积)** 和 **"Latency-Insensitive" (延迟不敏感)** 的设计原则。

## 6.1 Top-Level Architecture (顶层架构)

S-COPU Top 模块封装了所有的计算与存储子系统，对外暴露标准的总线接口以适配 SoC 集成。

### 6.1.1 Logical Hierarchy (逻辑层次)

系统由三个主要时钟域或逻辑分区组成：

1. **Front-End (前端控制)**: 包含 Register File (CSR), Predictor, CHT 和 Dispatcher。负责与主机交互及任务分发。
2. **Execution Cluster (执行集群)**: 包含 4 个并行的 CDU Cores 及其专属的 DEM (SRAM)。这是算力与功耗的核心区域。
3. **Back-End (后端反馈)**: 包含 Result Collector 和 Query Update Unit (QUU)。Collector 负责结果聚合与中断生成；QUU 则通过**直接监听 (Sniffing)** 执行集群的总线，获取计算结果与空间坐标以实现 CHT 的闭环更新。

### 6.1.2 Interconnect Strategy (互连策略)

- **Star Topology (星型拓扑)**: Dispatcher 作为中心节点，通过 1-to-4 的点对点连接分发任务。
- **Bus Matrix**: 不使用复杂的 NoC (片上网络)，而是采用轻量级的 **Crossbar** 或直接连线，以最小化延迟。

## 6.2 Target Platforms & Constraints (目标平台与约束)

为了验证架构的可扩展性与性能，我们设定了双重实现目标：

#### 1. ASIC Implementation (主要目标: 高性能)

- **Process Node**: TSMC 28nm HPC+ (High Performance Computing).
- **Target Frequency**: **800 MHz**.
- **Voltage**: 0.9V (Core).
- **Goal**: 在此频率下，配合 2 级流水线，实现单核心 ~400 MOPS (Million Operations Per Second) 的等效吞吐。

#### 2. FPGA Prototyping (验证平台)

- **Device**: Xilinx Zynq UltraScale+ MPSoC (e.g., XCZU9EG).
- **Target Frequency**: **250 MHz**. (由于 FPGA 布线资源限制，频率通常为 ASIC 的 1/3 ~ 1/4).
- **Goal**: 功能验证与与实际机器人控制栈 (Robot OS) 的软硬件协同仿真。

## 6.3 Resource Estimation (资源预估)

基于第 5 章确定的精简微架构，我们对关键资源的消耗进行详细统计。这些数据证明了 S-COPU 极其轻量化，非常适合作为 IP 核集成到 MCU 或机器人主控芯片中。

### 6.3.1 Memory Footprint (SRAM 占用)

存储是芯片面积的主要贡献者。得益于 Linear Octree 的压缩格式和 CHT 的概率更新机制，S-COPU 的片上存储极小。

| **Memory Block**  | **Configuration** | **Size (KB)** | **Quantity** | **Total Size (KB)** | **Notes**             |
| ----------------- | ----------------- | ------------- | ------------ | ------------------- | --------------------- |
| **DEM (Map)**     | 256 x 24-bit      | 0.75 KB       | 4            | **3 KB**            | 分布式环境存储        |
| **CHT (History)** | 4096 x 8-bit      | 4 KB          | 1            | **4 KB**            | 碰撞历史表 (Hash Map) |
| **SGU SRAM**      | 16 x 256-bit      | 0.5 KB        | 1            | **0.5 KB**          | 局部几何参数存储      |
| **Q_COLL**        | 8 x 80-bit        | ~0.1 KB       | 1            | **0.1 KB**          | 高优先级任务队列      |
| **Q_NONCOLL**     | 16 x 320-bit      | ~0.6 KB       | 1            | **0.6 KB**          | 高吞吐安全队列        |
| **Total**         |                   |               |              | **~ 8.2 KB**        | **极低 (Very Low)**   |

*分析*: 整个加速器的 SRAM 用量极小，甚至远小于典型 CPU 的 L1 Cache (32KB)，这意味着成本极低。

### 6.3.2 Logic & DSP Utilization (逻辑与算术单元)

主要计算负载集中在 CDU 的求交流水线。

| **Module**           | **Logic Elements (Est. Gate Count)** | **DSP Slices (Multipliers)** | **Critical Path** |
| -------------------- | ------------------------------------ | ---------------------------- | ----------------- |
| **SGU (Geometry)**   | ~10k Gates                           | 36                           | Matrix Mul        |
| **CDU Core (x1)**    | ~8k Gates                            | 3                            | $Mult(16b) + Add$ |
| **CDU Cluster (x4)** | ~32k Gates                           | 12                           | -                 |
| **Predictor & Hash** | ~5k Gates                            | 0                            | Wiring / Shifters |
| **Dispatcher**       | ~2k Gates                            | 0                            | Control Logic     |
| **Collector & QUU**  | ~3k Gates                            | 0                            | Adders/Mux        |
| **Total System**     | **~ 60k Gates**                      | **48 DSPs**                  |                   |

*分析*: 50k 门级规模在现代 SoC (通常数千万门) 中几乎可以忽略不计。仅需 12 个 DSP 乘法器，即便是低端 FPGA (如 Spartan 系列) 也能轻松容纳。

## 6.4 System Interface Definition (系统接口定义)

S-COPU 作为 AXI 从设备挂载在系统总线上。

### 6.4.1 AXI4-Lite Slave (Control & Configuration)

用于 CPU 配置寄存器、启动任务和查询状态。

- **Base Address**: `0x4000_0000` (Example).
- **Registers**:
  - `REG_CTRL`: [0] Start, [1] Reset, [2] IRQ Enable.
  - `REG_STATUS`: [0] Busy, [1] Done, [2] Collision_Result.
  - `REG_MAP_WPORT`: 向 DEM 写入地图数据的端口。
  - `REG_TASK_WPORT`: 向 Dispatcher FIFO 写入球体任务的端口 (若不支持 DMA)。

### 6.4.2 Interrupt Line (中断线)

- `IRQ_SCOPU`: 电平触发。
  - 当 Batch 完成 (`batch_done`) 或 发生碰撞 (`fail_fast`) 时拉高。

## 6.5 Power Analysis (功耗分析 - ASIC 28nm)

基于架构特性进行的一阶功耗估算：

1. **Static Power (漏功耗)**: 由于 SRAM 总量仅 39KB，漏电流极低。
2. **Dynamic Power (翻转功耗)**:
   - **Clock Gating**: 当 `Task FIFO` 为空时，CDU 时钟自动关闭。
   - **Precision**: 16-bit 整数运算比 32-bit 浮点运算功耗低一个数量级。
   - **Memory Access**: DEM 读取是本地 SRAM (Local access)，没有片外 DRAM 访问的高能耗。

- **Estimated Power Envelope**: **< 50 mW** (at 800 MHz, full load).
  - 相比于 GPU (通常 > 50W) 或 CPU 核心 (> 5W)，S-COPU 的能效比 (Operations/Watt) 提升了 **2-3 个数量级**





# 7.Verification Strategy (验证策略概要)

## 7.1 Verification Methodology (验证方法论

为了确保 RTL 实现的逻辑正确性并评估近似计算带来的精度损失，我们采用基于 **SystemVerilog DPI-C** 的协同仿真框架。该方法论遵循 **UVM (Universal Verification Methodology)** 的核心思想，通过约束随机激励生成（Constrained-Random Stimulus Generation）和自动计分板（Scoreboard）来实现覆盖率驱动的验证。

### 7.1.1 Golden Model Construction (黄金模型构建)

我们在软件层面构建了两个层级的参考模型，分别用于验证算法理论和硬件行为。

#### 1. Algorithmic Reference (High-Level Model)

- **Library**: 基于 **FCL (Flexible Collision Library)** 或 **GJK 算法**的标准浮点数实现。
**Purpose**: 作为“绝对真值 (Ground Truth)”。用于评估 S-COPU 采用的 **Linear Octree** 离散化方法和 **Q2.14 定点数** 相比于标准连续空间几何计算的精度误差（例如：漏检率/误检率）。

#### 2. Hardware-Equivalent Model (Bit-Accurate Model)

- **Implementation**: 使用 C++ 编写的定点数模拟器。
- **Behavior**:
  - 严格模拟 RTL 的 Q2.14 截断和溢出行为。
  - 复现硬件的八叉树遍历栈逻辑和流水线阶段。
  - 实现与硬件完全一致的 $Dist^2$ 比较逻辑，而非开方。
- **Purpose**: 作为 RTL 验证的 **Golden Model**。在给定的输入下，RTL 的输出必须与该模型的输出**逐比特一致 (Bit-exact)**。

### 7.1.2 Co-Simulation Framework (协同仿真框架)

我们搭建了一个自动化测试平台（Testbench），通过 DPI-C 接口将 C++ Golden Model 嵌入到 SystemVerilog 仿真环境中。

#### 1. Verification Components (验证组件)

- **Transaction Generator (事务生成器)**:
  - 负责生成随机的 **Environment Map** (随机填充的八叉树) 和 **Sphere Queries** (随机位置和半径的球体)。
  - 参数化控制场景的稀疏度（Sparseness）和聚集度（Clustering），以覆盖各种边界情况。
- **Driver (驱动器)**:
  - 模拟 Dispatcher 的行为，遵循 AXI-Stream 或自定义握手协议，将任务注入到 DUT (Device Under Test) 和 Golden Model 中。
- **Monitor (监视器)**:
  - 非侵入式地监听 CDU 的输出接口，捕获 `result_valid` 及其对应的 `is_coll` 和 `sphere_id`。

#### 2. Comparison Logic (比对逻辑)

- **Scoreboard (计分板)**:
  - 这是验证环境的判决核心。它维护一个 **Expected Queue (期望队列)**。
  - 当 Driver 发送任务时，立即调用 C++ Golden Model 计算出预期结果 $R_{exp}$ 并推入队列。
  - 当 Monitor 捕获到 RTL 输出 $R_{rtl}$ 时，从队列中弹出对应的期望值进行比对。
  - **Pass Criteria**: $R_{rtl} \equiv R_{exp}$。任何不匹配都会触发 Error 并打印当前的测试向量（Map + Sphere），便于调试。

### 7.1.3 Verification Flow (验证流程)

验证过程分为三个渐进阶段：

1. **Sanity Check (健全性检查)**:
   - 使用极简单的确定性用例（例如：一个正方体障碍物，一个正对它的球体）。
   - 目的：确认流水线通路畅通，握手信号正确。
2. **Random Regression (随机回归测试)**:
   - 运行数百万次随机查询 ($N = 10^6$)。
   - 覆盖各种随机生成的复杂八叉树结构。
   - 目的：发现深层逻辑错误（如栈溢出、流水线冒险、特殊几何角度的漏判）。
3. **Corner Case Directed Test (定向边界测试)**:
   - 强制生成针对性的边缘场景：
     - **Surface Contact**: 球面与体素表面刚好接触 ($Dist^2 \approx R^2$)。
     - **Maximum Depth**: 强制遍历到八叉树的最深层（Level 6）。
     - **Map Boundaries**: 球体位于世界坐标系的边缘 $(0,0,0)$ 或 $(180,180,180)$。

## 7.2 Functional Verification (功能验证)

基于 UVM 协同仿真框架，我们采取了“分而治之”的策略，从底层的算术单元到顶层的系统交互进行逐级验证。验证的核心目标是确保 RTL 代码在各种随机和极端激励下，其行为与 C++ Golden Model 保持比特级的精确一致。

### 7.2.1 Unit-Level Verification (模块级验证)

在集成之前，每个子模块必须通过独立的 Testbench 验证，以隔离潜在的逻辑错误。

#### 1. CDU Core Verification (CDU 核心验证)

CDU 是验证工作的重中之重，占据了 60% 的验证工作量。

- **Arithmetic Precision (算术精度)**:
  - 验证 **Q2.14 定点数** 在加减乘运算中的截断与溢出行为。
  - 重点测试 `Stage 2` 中的平方求和逻辑，确保在输入接近 $1.99$ 或 $0$ 时不会产生错误的进位。
- **Traversal Logic (遍历逻辑)**:
  - 通过构造特定的八叉树（如“单链”树、“满二叉”树），验证 FSM 在 `Push`（压栈）和 `Pop`（弹栈）时的指针管理。
  - **Assertion**: 任何时刻 `Stack_Pointer` 不得超过最大深度（Level 6），且不得在空栈时执行 Pop。
- **Pipeline Control (流水线控制)**:
  - 验证 2 级流水线的 **Bubble Handling**。当 DEM 读取延迟波动时，Pipeline Register 应正确保持数据。

#### 2. QUU Verification (查询更新单元验证)

- **Probabilistic Logic (概率逻辑)**:
  - 输入固定流的“无碰撞”结果，扫描更新阈值 $U$ (0~255)。统计长时间运行后的 CHT 写入次数，验证其实际更新频率是否收敛于 $U/256$。
- **Saturating Counters (饱和计数器)**:
  - 边界测试：当计数器值为 15 (4-bit Max) 时继续触发更新，验证计数器保持 15 而非回绕（Wrap-around）至 0。

#### 3. Dispatcher & Collector Verification

- **Flow Control (流控)**:
  - **Backpressure Test**: 强制下游 CDU 处于忙碌状态，验证 Dispatcher 的 FIFO 是否正确触发 `Full` 信号并暂停接收上游任务，无数据丢失。
  - **Arbitration Fairness**: 在 Collector 端同时注入 4 路高负载请求，验证 Round-Robin 仲裁器是否公平轮询，确保无单一通道被“饿死”。

### 7.2.2 System-Level Integration Verification (系统级集成验证)

在顶层集成测试中，重点验证各模块间的协同工作以及对乱序执行的容错能力。

#### 1. MIMD Asynchrony Test (MIMD 异步测试)

- **Scenario**: 混合注入“极速任务”（Root 节点即可判断安全，耗时 ~3 cycles）和“繁重任务”（需遍历到底层叶节点，耗时 ~50 cycles）。
- **Verification**:
  - 检查 Result Collector 输出的 `sphere_id` 是否与输入对应。
  - 确保 Collector 的 `In-Flight Counter` 能够正确加减，仅在所有乱序任务均返回后才触发 `Batch_Done` 中断。

#### 2. Closed-Loop Consistency (闭环一致性)

- **Scenario**: 连续运行两个 Batch。Batch N 中包含特定位置的碰撞球体。
- **Verification**:
  - 检查 Batch N+1 启动时，Predictor 是否正确从 CHT 中读到了 Batch N 写入的碰撞历史。
  - 验证 **Temporal Coherence** 机制是否生效（即 CHT 的更新确实影响了后续的调度优先级）。

### 7.2.3 Corner Case Analysis (关键边界用例)

为了确保硬件的鲁棒性，我们设计了针对性的定向测试用例（Directed Tests）来覆盖边缘情况。

| **Test Case Category** | **Description**                                              | **Expected Behavior**                                        |
| ---------------------- | ------------------------------------------------------------ | ------------------------------------------------------------ |
| **Geometric Contact**  | 球面与 AABB 表面距离 $d < \epsilon$ (Q2.14 精度极限，$\epsilon \approx 0.061\ \text{mm}$)。        | 硬件应保守判定为“相交”或“需下钻”，宁可误报不可漏报 (Fail-Safe)。 |
| **Stack Overflow**     | 构造恶意的无限递归树结构（理论上不可能，但需防范）。         | 硬件 FSM 应触发异常状态或强制停止，而非死锁。                |
| **Write-After-Read**   | QUU 在同一周期对 CHT 地址 $A$ 进行写操作，而 Predictor 同时读地址 $A$。 | 验证 BRAM 的读写冲突处理（通常配置为 Read-First 或 Write-First），确保数据一致性。 |
| **Zero Radius**        | 输入半径 $R=0$ 的点状任务。                                  | 应退化为点与 AABB 的包含测试，正常输出结果。                 |

### 7.2.4 Verification Metrics (验证指标)

验证工作的完成度由以下代码覆盖率指标界定：

- **Line Coverage (行覆盖率)**: **100%**。确保所有 RTL 代码行均被执行。
- **Condition Coverage (条件覆盖率)**: **>95%**。确保所有 `if-else` 分支和状态机跳转路径均被触发。
- **Toggle Coverage (翻转覆盖率)**: **>90%**。确保主要数据总线的每一位都经历过 0/1 翻转，排除死线连接。



### 7.3 Performance Evaluation (性能评估)

定义衡量 S-COPU 加速效果的核心指标，并确立对比基准。

- **7.3.1 Key Metrics (关键指标)**
  - **Throughput (吞吐率)**: Million Queries Per Second (MQPS)。
  - **Latency (延迟)**: 单次 Batch 的端到端执行时间（$\mu s$）。
  - **Energy Efficiency (能效比)**: Operations per Watt (OPS/W)。
- **7.3.2 Baselines for Comparison (对比基准)**
  - **CPU Baseline**: Intel i9 / Xeon 运行 FCL 库（多线程 OMP 优化）。
  - **GPU Baseline**: NVIDIA RTX 系列运行 cuRobo 或同类并行库。
  - **Prior Works**: 对比 MPAccel、Fastron 等相关论文的数据。

### 7.4 Benchmark Datasets (基准数据集)

描述用于测试的虚拟场景，确保测试结果具有现实意义。

- **7.4.1 Synthetic Benchmarks (合成基准)**
  - **Random Spheres**: 在随机生成的体素地图中进行蒙特卡洛测试，评估最差情况下的性能。
- **7.4.2 Realistic Robotics Scenarios (真实机器人场景)**
  - **Manipulator**: 模拟 7-DOF 机械臂（如 Franka Panda）在杂乱桌面环境中的运动轨迹。
  - **Environment Types**:
    - Sparse (稀疏): <5 个障碍物。
    - Cluttered (杂乱): >50 个障碍物。
    - Narrow Passage (狭窄通道): 高精度需求场景。

### 7.5 Implementation Verification (实现验证)

基于 FPGA 原型或 ASIC 综合结果的物理指标验证。

- **7.5.1 FPGA Prototyping (FPGA 原型)**
  - 平台：Xilinx Zynq UltraScale+。
  - 目的：验证真实电路的时序收敛（Timing Closure）和资源占用（Resource Utilization）。
- **7.5.2 Power Analysis (功耗分析)**
  - 使用 Vivado Power Analyzer 进行向量级（Vector-based）功耗估算。

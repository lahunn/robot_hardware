# 4. Global Data Structures (全局数据结构)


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

> **Design Note**: 选择 Q2.14 格式是为了适配机器人紧凑的工作空间（通常 $< 1.8m$），并提供亚毫米级的碰撞检测分辨能力（优于 0.1mm）。相比于常用的 Q2.10 格式，Q2.14 提供了更高的精度，且足以覆盖机械臂活动范围。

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

### 4.3.1 Input & Scheduling Packets (输入与调度数据包)

#### 1. Joint Angles Packet (`joint_angles_t`)

用于内部姿态传递，包含 7 个关节角度数据。

```
typedef struct packed {
    logic [6:0][15:0] angles;    // 7-DOF Joint Angles (Q3.13)
} joint_angles_t;
// Total Width: 7 * 16 = 112 bits
```

#### 2. Motion Metadata Packet (`motion_metadata_t`)

**SAS 专用**。存储在 Metadata SRAM 中，描述一个完整的运动路径任务。

```
typedef struct packed {
    logic [15:0]      motion_id;  // 运动路径标识符
    logic [15:0]      pose_count; // 总采样点数 N
    joint_angles_t    step_delta; // 步进增量向量 (Interpolation Delta)
    joint_angles_t    start_pose; // 起始姿态向量
} motion_metadata_t;
// Total Width: 112 + 112 + 16 + 16 = 256 bits (32 Bytes)
```

#### 3. Pose Packet (`pose_t`)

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
    sphere_geo_t geo;            // 原始几何信息 (75 bits)
    logic [7:0]  cht_counters;   // CHT History Counters {COLL[3:0], NONCOLL[3:0]}
    logic        is_potential_coll; // 1 = Predict Collision
} pred_packet_t;
// Total Width: 75 + 8 + 1 = 84 bits
```

### 4.3.4 CDU Result Packet (`cdu_result_t`)

用于 CDU -> Result Collector / QUU。

```
typedef struct packed {
    logic        collision;      // 碰撞标志 (1=Collision, 0=Safe)
    logic [5:0]  sphere_idx;     // 任务追踪 ID
    logic [15:0] cx;             // 球心坐标 X (用于 QUU 哈希)
    logic [15:0] cy;             // 球心坐标 Y
    logic [15:0] cz;             // 球心坐标 Z
} cdu_result_t;
// Total Width: 1 + 6 + 3*16 = 55 bits
```

### 4.3.5 CDU Task Packet (`cdu_task_t`)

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

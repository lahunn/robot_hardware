# 3. Interface Description (顶层接口描述)

本章定义 MPAccel 顶层模块的外部接口信号。作为运动规划加速器，MPAccel 主要通过 AXI4-Lite 总线进行任务配置与状态监控，并通过中断信号与主机通信。



## 3.1 Global Signals (全局信号)



全局时钟与复位信号驱动整个 MPAccel 核心逻辑。



| Signal Name | Direction | Width | Description |

| --- | --- | --- | --- |

| `clk` | Input | 1 | **System Clock**. 全局主时钟。ASIC 目标频率 800 MHz，FPGA 建议 250 MHz。 |

| `rst_n` | Input | 1 | **Active Low Asynchronous Reset**. 异步复位信号，低电平有效。 |



## 3.2 Control & Configuration Interface (控制与配置接口)



MPAccel 作为一个从设备 (Slave) 挂载在系统总线上，通过 **AXI4-Lite** 协议接收运动规划任务元数据、配置子模块参数以及读取检测结果位图。



| Signal Name | Direction | Width | Description |

| --- | --- | --- | --- |

| `s_axi_awaddr` / `s_axi_araddr` | Input | 32 | **Address**. AXI4-Lite 地址通道，16位有效地址宽度。 |

| `s_axi_wdata` / `s_axi_rdata` | I/O | 32 | **Data**. 32位数据总线。 |

| ... | ... | ... | 标准 AXI4-Lite 握手信号 (Valid/Ready/Resp)。 |



## 3.3 Task Input Model (任务输入模型)



与传统的逐点输入不同，MPAccel 采用**元数据批处理写入 (Metadata Bulk Write)** 模型：

1.  **Metadata SRAM**: 上位机通过 AXI 总线将一组（最多16个）Motion 的元数据（起始姿态、步进、点数）一次性写入 SAS 内部的元数据存储区。

2.  **Internal Generation**: SAS 根据元数据自动在内部生成关节角度流，并分发给 S-COPU 内核。



## 3.4 Data Output & Interrupt (结果输出与中断)



检测结果通过寄存器位图展示，并通过硬连线中断通知主机。



| Signal Name | Direction | Width | Description |

| --- | --- | --- | --- |

| `irq_o` | Output | 1 | **Interrupt Request**. 电平触发。当一批任务完成或触发早期退出（碰撞/连通）时拉高。 |



## 3.5 System Address Map (系统地址映射)



MPAccel 占用系统总线上的 **64KB** 地址空间。



| **Address Range (Hex)** | **Region Name** | **Description** |

| :--- | :--- | :--- |

| `0x0000 - 0x0FFF` | **SAS CSR Region** | SAS 全局控制、状态寄存器、碰撞结果位图。 |

| `0x1000 - 0x10FF` | **SGU LLUT** | S-COPU Link Look-Up Table (Link与球体映射)。 |

| `0x1100 - 0x14FF` | **SGU URDF Params** | 机器人运动学参数 (Rotation/Translation)。 |

| `0x1500 - 0x1FFF` | **SGU Sphere Geom** | 局部球体几何参数 (x, y, z, r)。 |

| `0x2000 - 0x2FFF` | **DEM Area** | 分布式环境存储器映射区（加载 Octree 地图）。 |

| `0x3000 - 0x3FFF` | **CHT Memory** | 碰撞历史表 (CHT) 直接访问区（调试/初始化）。 |

| `0x4000 - 0x41FF` | **Motion Metadata** | **SAS Metadata SRAM**. 16个 Motion 任务的紧凑存储区。 |

| `0x4200 - 0xFFFF` | *Reserved* | 保留区域。 |



## 3.6 SAS Metadata Slot Layout (元数据槽位结构)



每个 Motion 占用 32 Bytes (`0x20`)：



| 槽内偏移 | 字段名 | 位宽 | 描述 |

| :--- | :--- | :--- | :--- |

| `0x00 - 0x0D` | **Start_Pose** | 112-bit | 起始关节角度向量 (7x16-bit Q3.13)。 |

| `0x0E - 0x1B` | **Step_Delta** | 112-bit | 步进增量向量 (7x16-bit)。 |

| `0x1C - 0x1D` | **Pose_Count** | 16-bit | 该 Motion 的采样点总数 $N$。 |

| `0x1E - 0x1F` | **motion_id** | 16-bit | 运动路径标识符（用于结果追溯）。 |



---

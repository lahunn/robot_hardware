# 2. Introduction & Overview (项目概述)

## 2.1 Problem Statement (问题陈述)

在现代机器人自主导航与机械臂运动规划（Motion Planning）中，**碰撞检测 (Collision Detection)** 是计算密集的瓶颈环节。

- **计算瓶颈**: 采样算法（如 RRT*, PRM）需要执行成千上万次几何求交测试，占据了规划周期的 80%~90% 时间。
- **架构失配**: 传统的通用处理器 (CPU) 在处理这种海量、随机且非结构化的几何数据时，面临严重的缓存失效 (Cache Miss) 和分支预测失败 (Branch Misprediction) 问题。
- **能效挑战**: 现有的 GPU 加速方案虽然吞吐量高，但功耗巨大且延迟（Latency）不可控，难以满足嵌入式机器人的实时性与能效要求。

## 2.2 Solution: MPAccel (解决方案)

**MPAccel** 是一款专为机器人运动规划设计的 **领域专用架构 (DSA) 加速器**。它采用分层架构，结合了智能调度与专用计算流水线。

MPAccel 的核心组成：

1.  **SAS (Spatially Aware Scheduler)**: 利用运动连续性进行任务调度和粗步长预检，最大化计算资源的利用率。
2.  **S-COPU Kernel Array**: 专用的几何计算核心阵列（默认 4 核），采用 MIMD 架构和近似计算优化（Q2.14 定点数），提供极高的能效比。

核心设计理念：
-   **智能调度 (Smart Scheduling)**: SAS 利用 MCSP 策略管理多任务并发与粗粒度剪枝。
-   **时间相干性 (Temporal Coherence)**: 利用 CHT (Collision History Table) 记忆危险区域。
-   **MIMD 并行集群**: 消除分支发散。

## 2.3 High-Level Architecture (顶层架构概览)

MPAccel 作为一个 AXI 从设备挂载于系统总线上，内部包含两个主要子系统：

1.  **Scheduler (SAS)**:
    -   负责接收上位机的 Motion 任务 (Metadata)。
    -   执行多运动粗步长调度 (MCSP)。
    -   生成 Pose 序列并分发给下游的 S-COPU 计算阵列。
2.  **Kernel Array (S-COPU Instances)**:
    -   MPAccel 包含 $N$ 个（默认 N=4）并行的 S-COPU 计算核心实例。
    -   每个 S-COPU 实例内部包含：
        -   **Prediction Subsystem (Double-Buffered)**: 集成了 SGU、Predictor 和 Queues 的双通道预测单元。负责几何生成、碰撞预测和任务预取，采用 Ping-Pong 机制掩盖延迟。
        -   **Dispatcher**: 任务分发与负载均衡。
        -   **Execution Core**: 4x CDU Cores (并行碰撞检测) + Distributed Memory (DEM).
        -   **Back-End**: Result Collector & QUU (历史更新).

系统架构图示:
Host CPU <--> [AXI4-Lite] <--> SAS ==(Dispatch)==> [S-COPU 0] ... [S-COPU N-1]

## 2.4 Key Specifications (关键技术指标)

| **Feature**       | **Specification**          | **Note**                   |
| ----------------- | -------------------------- | -------------------------- |
| **Architecture**  | MIMD Cluster               | 1 SAS + 4 S-COPUs (16 CDUs)|
| **Map Format**    | Linear Octree (Compressed) | 24-bit Node, Dadu-P Style  |
| **Precision**     | 16-bit Fixed-Point (Q2.14)  | $\epsilon \approx 0.06mm$  |
| **Max Frequency** | **800 MHz** (ASIC 28nm)    | **250 MHz** (FPGA Zynq)    |
| **Memory Size**   | **~45 KB** Total SRAM      | (10.7KB per S-COPU) * 4    |
| **Throughput**    | **> 1600 MQPS** (Est.)     | 400 MQPS per S-COPU        |
| **Power Target**  | **< 200 mW**               | < 50mW per S-COPU core     |
| **Interface**     | AXI4-Lite + Interrupt      | Easy SoC Integration       |

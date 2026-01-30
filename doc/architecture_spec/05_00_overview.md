# 5. Module Micro-architecture (子模块微架构详解)

MPAccel 的微架构在逻辑上划分为两个主要层级：

1.  **SAS (Spatially Aware Scheduler)**: 顶层调度器，负责多运动任务的管理与粗粒度分发。
2.  **S-COPU Array (S-COPU Instances)**: 具体的几何计算核心阵列。MPAccel 集成了 $N$ 个（默认为 4，最大支持 16）并行的 S-COPU 实例。

**每个 S-COPU 实例**内部包含独立的完整流水线：
-   **Prediction Subsystem**: 双通道预测前端。
    -   **SGU (Sphere Generation Unit)**: 几何生成 (x2 实例)。
    -   **CP (Collision Predictor)**: 碰撞预测 (x2 实例)。
    -   **Queue System**: 乒乓缓冲队列 (x2 实例)。
-   **Dispatcher**: 任务分发单元。
-   **CDU Cluster (Collision Detection Unit)**: 后端求交计算集群 (含 4 个 CDU Cores)。
-   **Result Collector**: 结果收集。
-   **QUU (Query Update Unit)**: 历史表更新单元。
-   **CHT Memory Subsystem**: CHT 存储与仲裁子系统。

本章将依次详细描述这些模块的设计。

------

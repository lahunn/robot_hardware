### MPAccel (Motion Planning Accelerator) Hardware Architecture Specification

------

# 1. Document Control (文档控制)

## 1.1 Revision History (版本历史)

| **Version** | **Date**   | **Author** | **Description of Changes**                                   |
| ----------- | ---------- | ---------- | ------------------------------------------------------------ |
| **v0.1**    | 2025-09-01 | lanhui     | Initial Draft. Defined basic concept of S-COPU.              |
| **v0.5**    | 2025-10-15 | lanhui     | Added detailed microarchitecture for CDU and Predictor. Defined Linear Octree format. |
| **v0.9**    | 2025-12-01 | lanhui     | Integrated QUU with probabilistic update policy. Finalized 2-stage pipeline timing. |
| **v1.0**    | 2025-12-22 | lanhui     | **S-COPU Release**. Complete specification including System Integration and Verification Strategy. |
| **v1.1**    | 2026-01-21 | Gemini     | **Renamed to MPAccel**. Integrated SAS (Spatially Aware Scheduler) as top-level scheduler. Defined MPAccel = SAS + S-COPU Kernel. |
| **v1.2**    | 2026-02-05 | Gemini     | **Double Predictor Upgrade**. Introduced Ping-Pong preloading architecture. Restructured Prediction Subsystem (Double-Buffered). Added CHT Memory Subsystem with 3-tier arbitration. |

## 1.2 Scope (文档范围)

本文档详细定义了 **MPAccel (Motion Planning Accelerator)** 的硬件架构规格。

涵盖范围包括：

- **MPAccel 顶层架构**: 包含 SAS 调度器与 S-COPU 计算核心的集成。
- **SAS (Spatially Aware Scheduler)**: 负责多任务调度与粗粒度并行的前端模块。
- **S-COPU (Safety-Critical Co-Processor Unit)**: 负责几何计算与碰撞检测的核心流水线 (SGU, Predictor, CDU, QUU)。
- **接口与存储**: AXI4-Lite 寄存器映射、数据结构定义。
- 针对 28nm ASIC 及 FPGA 原型的实现与验证策略。

本文档**不**包含：

- 上层驱动程序的源代码实现细节。
- PCB 板级设计与电源管理电路。

------

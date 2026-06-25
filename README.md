# S-COPU (Safety-Critical Co-Processor Unit) 机器人运动规划与碰撞检测硬件加速器项目

## 1. 项目概述 (Project Overview)
**S-COPU (Safety-Critical Co-Processor Unit)** 是一个专为实时机器人运动规划与碰撞检测设计的**领域专用架构 (DSA) 硬件加速器**。在传统的机器人运动规划（如 RRT*、PRM）中，碰撞检测占据了 80%~90% 的计算时间。S-COPU 采用基于球体（Sphere-based）的机器人几何模型与线性八叉树（Linear Octree）环境地图，通过高度并行的流水线和硬件求交引擎，实现了极低延迟、高吞吐和低功耗的碰撞检测加速。

### 核心设计理念
*   **空间感知调度 (Spatially Aware Scheduling)**：通过顶层调度器 [SAS](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/sas)，利用运动连续性执行多任务并发管理与粗粒度碰撞预剪枝，最大化计算单元利用率。
*   **时间相干性与预测 (Temporal Coherence)**：利用碰撞历史表 (Collision History Table, CHT) 对危险区域进行记忆和快速猜测，过滤大量明显的安全状态。
*   **MIMD 并行求交集群**：采用多指令多数据 (MIMD) 架构的碰撞检测单元 ([CDU](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/cdu)) 核心阵列，消除分支发散问题，支持高效的八叉树-球体遍历。
*   **高精度定点数计算**：采用 Q2.14 定点数格式进行几何与位姿表示，Q3.13 格式表示关节角，兼顾计算精度（$\epsilon \approx 0.06\text{mm}$）与硬件能效比。

---

## 2. 项目目录结构 (Directory Structure)

项目目录包含完整的硬件设计 (RTL)、仿真验证 (cocotb)、Trace与数据生成 (Python)、嵌入式软件驱动 (Vitis) 和硬件板级测试 (PYNQ) 的全栈代码：

```
s_copu_project/
├── rtl/                        # SystemVerilog 硬件设计源码
│   ├── top/                    # 顶层包装与系统级模块 (mpaccel_top.sv, s_copu_top.sv)
│   ├── include/                # 统一包与类型定义 (scopu_pkg.sv, fixed_point_pkg.sv)
│   ├── sas/                    # SAS 空间感知调度器 (Spatially Aware Scheduler)
│   ├── sgu/                    # SGU 球体生成与前向运动学计算单元 (Sphere Generation Unit)
│   ├── predictor/              # 基于 CHT 的碰撞预测子系统 (Collision Predictor)
│   ├── dispatcher/             # 任务调度与负载均衡分发器 (Dispatcher)
│   ├── cdu/                    # CDU 八叉树与球体碰撞求交计算核心集群 (Collision Detection Unit)
│   ├── quu/                    # QUU 碰撞历史表查询与更新单元 (Query Update Unit)
│   ├── cht/                    # CHT 碰撞历史表存储与控制
│   └── common/                 # 算术运算单元、FIFO 等公共 IP 库
├── dv/                         # 设计验证 (Design Verification)
│   ├── cocotb/                 # 基于 Python/cocotb 的模块与系统级功能仿真测试
│   └── uvm/                    # 基于 SystemVerilog UVM 的高级验证组件 (预留)
├── trace_generation/           # 用于生成测试向量、位姿轨迹与八叉树地图的原生 Python 工具链
├── trace_generation_board/     # 用于板级测试的测试数据生成脚本
├── vitis/                      # 嵌入式处理器平台 (如 MPSoC) 软件驱动与应用软件
│   └── src/                    # 驱动程序、测试套件与运动规划算法 (如 BIT*)
├── pynq_test/                  # PYNQ 平台 (Zynq SoC) 上位机验证 Python 脚本与 HAL 接口
├── scripts/                    # 实用脚本 (一键仿真、延迟分析、地图生成等)
├── doc/                        # 架构设计规范、开发手册、论文参考与波形图
└── data/                       # 机器人模型 (URDF/XML/OBJ) 和障碍物点云数据
```

---

## 3. 硬件架构与模块功能 (Hardware Architecture & Submodules)

S-COPU (S_MPA) 硬件作为 AXI 从设备挂载于系统总线上，主要包含两大子系统：**SAS 调度层** 和 **S-COPU 计算内核阵列**。

```
Host CPU (ARM) 
     │ (AXI4-Lite)
     ▼
┌────────────────────────────────────────────────────────┐
│                      SAS (Top Scheduler)               │
└────────────────────────────┬───────────────────────────┘
                             │ (Task Dispatch)
                             ▼
┌────────────────────────────────────────────────────────┐
│              S-COPU Compute Array (x4 Cores)           │
│                                                        │
│  ┌───────────────────────┐   ┌──────────────────────┐  │
│  │ Prediction Subsystem  │   │     CDU Cluster      │  │
│  │  - SGU (FK Engine)    ├───►   - 4x CDU Cores     │  │
│  │  - Predictor (CHT)    │   │   - Distributed Mem  │  │
│  │  - Ping-Pong Queues   │   └──────────┬───────────┘  │
│  └───────────────────────┘              │              │
│                                         ▼              │
│  ┌───────────────────────┐   ┌──────────────────────┐  │
│  │  CHT Mem Subsystem    │◄──┤      Back-End        │  │
│  │  - Arbitration        │   │   - Result Collector │  │
│  │  - 4096-entry CHT     │   │   - QUU (CHT Update) │  │
│  └───────────────────────┘   └──────────────────────┘  │
└────────────────────────────────────────────────────────┘
```

### 3.1 顶层调度子系统 (SAS - Spatially Aware Scheduler)
*   **模块路径**：[rtl/sas/](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/sas)
*   **功能**：接收上位机的多运动任务元数据（Motion Metadata），执行多运动粗步长调度策略 (MCSP)，并将生成的细粒度姿态（Pose）序列分发给下游的 S-COPU 计算内核。

### 3.2 几何计算内核 (S-COPU Core)
每一个 S-COPU 实例均是一条完整的碰撞检测计算流水线，包含以下子模块：

1.  **SGU (Sphere Generation Unit - 球体生成单元)**:
    *   **路径**：[rtl/sgu/](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/sgu)
    *   **功能**：接收机器人关节角度输入（`joint_angles_t`），利用内建的三角函数查找表 (LUT) 和前向运动学引擎 (FK Engine) 实时计算出各个连杆上的包络球几何中心坐标（`sphere_geo_t`）。
2.  **Predictor (Collision Predictor - 碰撞预测器)**:
    *   **路径**：[rtl/predictor/](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/predictor)
    *   **功能**：对生成的包络球坐标进行三维空间哈希 (Spatial Hashing)，检索 **CHT (碰撞历史表)**。若历史记录判定该区域为安全（即近期无碰撞），则将其标记为“Potential Safe”以在后续流程中减少求交计算，提供低延迟的快速直通路径。
3.  **Dispatcher (任务分发器)**:
    *   **路径**：[rtl/dispatcher/](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/dispatcher)
    *   **功能**：将通过预测前端筛选后的有效碰撞求交任务（`cdu_task_t`）动态、公平地分发至后端的求交计算集群中，平衡各个 CDU Core 的负载。
4.  **CDU (Collision Detection Unit - 碰撞检测求交核心)**:
    *   **路径**：[rtl/cdu/](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/cdu)
    *   **功能**：每个 S-COPU 内包含 4 个并行的 CDU 核心。每个核心直接读取其分布式 SRAM（DEM 区域）中存储的线性八叉树（Linear Octree）环境节点，执行包络球与八叉树包围盒（AABB）的重叠和交集测试。
5.  **QUU (Query Update Unit - 历史表更新单元)**:
    *   **路径**：[rtl/quu/](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/quu)
    *   **功能**：当 CDU 核心完成物理求交计算并得出真实结果后，QUU 负责将当前真实的碰撞状态更新写回 CHT 历史表中，以维持预测的准确度（时间相干性）。
6.  **Result Collector (结果收集器)**:
    *   **路径**：[rtl/top/result_collector.sv](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/top/result_collector.sv)
    *   **功能**：收集并汇总所有求交核心的检测结果（`result_t`），整合成最终的碰撞检测状态字并向 Host 触发中断。

---

## 4. 统一数据结构与数据类型 (Unified Data Types)

系统所有数据格式均在 [scopu_pkg.sv](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/include/scopu_pkg.sv) 和 [fixed_point_pkg.sv](file:///home/lanh/project/robot_hardware/s_copu_project/rtl/include/fixed_point_pkg.sv) 中进行了标准化定义，以保证硬件流水线中信号位宽和计算格式的强一致性：

*   **定点数格式**：
    *   `fp16_q214_t`：表示几何/位姿坐标（带符号，Q2.14 格式，表示范围 $\pm 2\text{m}$，精度约为 $0.06\text{mm}$）。
    *   `fp16_q313_t`：表示关节角度（带符号，Q3.13 格式，表示范围 $\pm 4\text{rad}$，角度分辨率约为 $0.007^\circ$）。
    *   `fp32_q1616_t`：表示中间级累加与复杂代数运算（带符号，Q16.16 格式）。
*   **硬件数据包**：
    *   `joint_angles_t`：7 自由度机器人关节角度输入（共 112-bit）。
    *   `pose_t`：连杆位姿参数，包含 3×3 旋转矩阵 + 三维平移向量 + Link ID（约 200-bit）。
    *   `sphere_geo_t`：球体几何包，包含球心坐标、半径和元数据（约 75-bit）。
    *   `octree_node_t`：线性八叉树环境节点信息（24-bit，包含子节点状态 `child_status` 以及子节点基地址偏移 `child_base_idx`）。
    *   `cdu_task_t`：分配给碰撞检测单元的核心计算任务（80-bit）。

---

## 5. 设计验证与仿真测试 (Design Verification & Simulation)

验证主要依赖 **cocotb**（基于 Python 的硬件验证框架）和开源仿真工具（如 **Icarus Verilog** / **Verilator**）。

### 5.1 环境要求
- 仿真工具：`iverilog` (Icarus Verilog) 或 `verilator`
- Python：Python 3.8+ (相关依赖库见 [requirements.txt](file:///home/lanh/project/robot_hardware/s_copu_project/trace_generation/requirements.txt))
  ```bash
  pip install -r trace_generation/requirements.txt
  ```

### 5.2 运行所有验证用例
项目根目录下提供了自动化回归测试脚本 [run_all_cocotb.sh](file:///home/lanh/project/robot_hardware/s_copu_project/scripts/run_all_cocotb.sh)：
```bash
./scripts/run_all_cocotb.sh
```

### 5.3 运行单模块测试
以 SGU 单元为例，进入其对应的测试目录，直接运行 `make`：
```bash
cd dv/cocotb/sgu
make
```

### 5.4 验证等级 (Levels of Verification)
测试计划分为三个主要等级（参见 [VERIFICATION_PLAN.md](file:///home/lanh/project/robot_hardware/s_copu_project/dv/cocotb/VERIFICATION_PLAN.md)）：
*   **Level 1**: 接口连接性与寄存器读写测试（验证 AXI4-Lite CSR 读写与 SRAM 穿透读写）。
*   **Level 2**: SAS 调度功能集成测试（验证负载均衡分发、并发执行与反压机制）。
*   **Level 3**: 端到端黄金模型比对系统测试（通过 Golden Reference Model `SCopuRefModel`，加载实际障碍物地图与运动路径，与硬件仿真计算结果做比对验证）。

### 5.5 全系统 RTL 仿真延时数据的测量与获取
在 cocotb 全系统集成仿真环境（如 [test_multi_problem.py](file:///home/lanh/project/robot_hardware/s_copu_project/dv/cocotb/system/mpaccel_top/test_multi_problem.py)）中，全系统仿真延时数据是通过以下方式计算与提取的：
1. **仿真时间差 (Wall-clock Simulation Time)**：
   利用 cocotb 提供的 `cocotb.utils.get_sim_time('ns')` 方法，在规划算法 (`BITStar.plan()`) 启动前后分别获取仿真器时间戳 $t_0$ 与 $t_1$。仿真平均耗时计算公式为：
   $$\text{sim\_time\_s} = \frac{(t_1 - t_0) \times 10^{-9}}{4}$$
   *注：除以 4 的原因是因为仿真中实际运行的是 4-core 的 S-COPU，为了等效估算多核扩展到 16-core 时的实际硬件耗时进行了除以 4 的比例缩放。*
2. **硬件时钟周期 (Hardware Cycles)**：
   测试脚本在每次规划任务启动前，主动向硬件控制寄存器 `REG_CTRL` (0x0000) 的第 29 位 (`cnt_clear`) 写入 `1` 以清空硬件内部的周期计数器。
   规划完成后，驱动程序直接通过 AXI 总线读取寄存器 `REG_CYCLE_COUNT` 以获取本次碰撞检测实际消耗的硬件时钟周期数。
3. **数据汇总与分析**：
   运行测试产生的仿真数据（包括问题编号、仿真耗时、硬件周期数、碰撞检测次数、规划状态）会被输出到 `record.csv`，通过运行命令：
   ```bash
   python3 scripts/analyze_latency.py
   ```
   可对数据进行分组统计（如 5 组不同难度的规划延时区间、平均硬件耗时估算等）。

---

## 6. 嵌入式软件开发与板级验证 (Embedded & PYNQ Verification)

### 6.1 Vitis 驱动与应用 ([vitis/](file:///home/lanh/project/robot_hardware/s_copu_project/vitis))
*   包含底层芯片硬件抽象层驱动 `mpaccel_driver`。
*   实现了板侧实时运行的规划算法，如基于定点数优化的 **BIT* 算法** (`bitstar.c`)。
*   `test_data.h` 包含了用于芯片级离线运行的预生成静态八叉树地图与路径规划测试集。

### 6.2 PYNQ 硬件测试 ([pynq_test/](file:///home/lanh/project/robot_hardware/s_copu_project/pynq_test))
可在搭载 Zynq / MPSoC 的 PYNQ 平台上以 Jupyter Notebook 或 Python 脚本方式快速测试和量测性能：
*   **运行命令**：
    ```bash
    cd pynq_test/
    python3 test_mpaccel_ip.py --ip-name mpaccel_top_0 --driver-smoke
    ```
*   **测试流程**：
    1. 加载 PL 的 overlay 配置文件并初始化时钟；
    2. 检测 AXI 总线上的 MPACCEL IP 基地址；
    3. 写入测试控制指令并触发硬件软复位；
    4. 加载场景点云八叉树与运动轨迹，调用 HAL 启动求交计算，验证系统正确性；
    5. 收集时间度量值评估硬件的吞吐量与加速比。

### 6.3 FPGA 板级实测延时数据的测量与获取
板级实测延时数据是在真实的 FPGA SoC 平台（如 Zynq/MPSoC）上运行 [pynq_test/test_bit_star_hardware.py](file:///home/lanh/project/robot_hardware/s_copu_project/pynq_test/test_bit_star_hardware.py) 来获取的：
1. **系统规划耗时测量**：
   使用 Python 原生的物理时间函数 `time.perf_counter()`，在算法调用 `planner.plan()` 前后进行打点计点，通过差值计算出包含上位机驱动和底层硬件总线通信在内的软件全流程实际规划耗时（Wall-clock Time）。
2. **真实硬件周期计数**：
   在开始测试前调用 `driver.clear_cycle_counter()` 向硬件控制寄存器 `REG_CTRL` 写入清除周期指令，规划结束后通过 AXI4-Lite 读取硬件状态寄存器组中的 `REG_CYCLE_COUNT`，从而得到底层硬件加速核心处理碰撞检测任务所用的精确时钟周期数（不受 Python 上位机多任务操作系统调度的抖动影响）。
3. **性能汇总统计**：
   板级运行结果会被记录在 `pynq_test/hardware_record.csv` 中。通过运行分析脚本：
   ```bash
   python3 pynq_test/analyze_results.py
   ```
   可统计出各个难度分组下（G1 ~ G5）的测试样本数、规划成功率（Success Rate）、成功用例的平均硬件时钟周期（Avg Cycles）、平均碰撞检测次数（Avg Checks）以及平均路径代价（Avg Cost），完成对板级加速比和性能的定量分析。

---

## 7. 实用脚本与辅助开发工具 (Utilities)

位于 [scripts/](file:///home/lanh/project/robot_hardware/s_copu_project/scripts) 下：
*   `gen_scopu_octree.py`：读取 3D OBJ 或 XML 格式的环境障碍物模型，并生成压缩的 24-bit 线性八叉树数据，输出供 SystemVerilog 初始化或软件加载。
*   `compare_octree.py` 与 `compare_bit_star_algs.py`：对不同参数配置下的碰撞检测算法与规划算法进行耗时、精度与内存占用的仿真对比分析。
*   `analyze_latency.py` / `parse_vitis_log.py`：分析并可视化输出硬件在真机或仿真下的时延分布报告。

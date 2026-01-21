# Initial Concept
/conductor:setup @/home/lanh/project/robot_hardware/s_copu_project/doc/architecture_spec.md 我们已经完成S_COPU的RTL实现,但是为了实现整个MPAccel 加速器,我们还需要实现SAS,以及顶层连接,你需要帮助我进行相关RTL实现和验证

# Product Definition - MPAccel

## Target Users
- **Robotics Researchers:** Seeking real-time performance for complex motion planning algorithms (e.g., RRT*, PRM).
- **Embedded Systems Engineers:** Integrating specialized motion planning hardware into SoC designs for autonomous robots.

## Core Goals
- **SAS Implementation:** Realize the Spatially Aware Scheduler (SAS) RTL to manage task distribution.
- **Top-Level Integration:** Connect the SAS with a parametric number of S-COPU calculation cores (defaulting to 4).
- **System Verification:** Develop a comprehensive cocotb environment to verify the integrated MPAccel system.

## Key Features
- **MCSP (Multi-motion Coarse-step Scheduling Policy):** Implements intelligent scheduling and coarse-grained pruning to maximize resource utilization.
- **Dynamic Dispatching:** Efficiently distributes collision detection tasks to available S-COPU cores.
- **Parametric Architecture:** Supports a configurable number of S-COPU cores via Verilog parameters to balance area and performance.
- **AXI4-Lite Interface:** Seamless integration into standard SoC interconnects for configuration and status monitoring.

## Performance & Integration Targets
- **Clock Frequency:** Target 200 MHz for ASIC implementation and 50 MHz for FPGA prototyping.
- **SoC Integration:** Acts as an AXI4-Lite slave device with interrupt support.

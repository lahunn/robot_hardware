# Technology Stack

## Hardware Design
- **Language:** SystemVerilog (IEEE 1800-2017)
- **Style:** Strict RTL
- **Core Modules:** SGU (Geometry), SAS (Scheduler), CDU (Collision detection), QUU (Update)

## Verification
- **Framework:** **cocotb** (Python-based)
- **Primary Simulator:** **Verilator** (for high-speed cycle-accurate simulation)
- **Test Orchestration:** Makefile-based flow

## Tools & Scripting
- **Primary Language:** Python 3.x
- **Scientific Computing:** NumPy
- **Robot Modeling:** Klampt (for trace generation and geometry validation)
- **Shell:** Bash (for automation scripts)

## Infrastructure
- **Version Control:** Git
- **Project Management:** Conductor

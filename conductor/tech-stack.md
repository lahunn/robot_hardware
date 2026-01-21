# Tech Stack - MPAccel

## Hardware Design
- **Language:** SystemVerilog (IEEE 1800-2012 or later)
- **Interface Protocol:** AXI4-Lite (Slave) for configuration and status.
- **Arithmetic:** Q2.14 Fixed-point precision for geometric calculations.
- **Clocking:** Single-clock synchronous design with asynchronous active-low reset.

## Verification & Simulation
- **Simulator:** **Verilator** (primary and only simulator for high-performance cycle-accurate simulation).
- **Testbench Framework:** **cocotb** (Python-based coroutine verification environment).
- **Verification Language:** Python 3.x.
- **Dependencies:** `numpy`, `Klampt` (for golden model/trace generation).

## Tooling & Automation
- **Build System:** GNU Make (used for running simulations and RTL builds).
- **Scripting:** Bash (for test orchestration and environment setup).
- **Documentation:** Markdown (for specifications and guides).

## Deployment Targets
- **ASIC:** 28nm Process (Target frequency: 200 MHz).
- **FPGA:** Xilinx Zynq / Kintex Ultrascale+ (Target frequency: 50 MHz).

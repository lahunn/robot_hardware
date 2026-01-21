# Specification - SAS Integration & MPAccel Top-Level

## Overview
This track involves implementing the **Spatially Aware Scheduler (SAS)** and integrating it with the **S-COPU** kernel cores to form the complete **MPAccel** hardware accelerator. The SAS is responsible for multi-motion scheduling using the **MCSP (Multi-motion Coarse-step Scheduling Policy)**.

## Core Components

### 1. SAS (Spatially Aware Scheduler)
- **Function:** Receives high-level motion tasks via AXI4-Lite, manages multiple motion contexts, and dispatches collision detection tasks to S-COPU cores.
- **Logic:** Implements MCSP to perform coarse-grained pruning and intelligent task distribution.
- **Interface:** 
    - AXI4-Lite Slave for register access.
    - Custom Dispatch Interface to S-COPU cores.

### 2. MPAccel Top-Level
- **Function:** The top-level SystemVerilog module that instantiates the SAS and a parametric number of S-COPU cores.
- **Parameters:** `NUM_SCOPU_CORES` (default: 4).
- **Interface:** 
    - Global Clock and Reset.
    - AXI4-Lite Interface for Host communication.
    - Interrupt signal.

## Technical Requirements
- **Language:** SystemVerilog.
- **Timing:** 200 MHz target frequency.
- **Interface:** AXI4-Lite.
- **Verification:** cocotb testbench using Verilator.

## Acceptance Criteria
- SAS module correctly implements the MCSP scheduling logic.
- MPAccel top-level correctly instantiates and connects SAS to S-COPU cores.
- Full system simulation passes with cocotb for multi-motion scenarios.
- Register map is correctly implemented and accessible via AXI4-Lite.

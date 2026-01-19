# Specification: Spatially Aware Scheduler (SAS) Implementation

## 1. Overview
This track involves a significant architectural refactoring of the S-COPU top-level design. The primary goal is to replace the existing `axi_wrapper` with a new **Spatially Aware Scheduler (SAS)** module. This change aims to optimize the dispatch of collision detection queries by exploiting coarse-grained parallelism and spatial locality, as described in the MPAccel paper.

## 2. Objectives
-   **Remove Legacy Wrapper:** Eliminate `axi_wrapper` and its associated simple bus interface.
-   **Implement SAS:** Design and implement the Spatially Aware Scheduler based on the "Multi-motion Coarse-step Scheduling Policy" (MCSP).
-   **Top-Level Integration:** Wrap the existing `s_copu` core (or its sub-components like CDU, SGU) within the new SAS-controlled architecture.
-   **Interface Update:** Define a new interface for the SAS to communicate with the host (likely PCIe-friendly or AXI-Stream based, depending on system requirements, but initially replacing the AXI lite wrapper).

## 3. Detailed Requirements

### 3.1. Removal of `axi_wrapper`
-   Identify all dependencies on `axi_wrapper` in `rtl/top/s_copu_top.sv`.
-   Remove the module and clean up unused signals.

### 3.2. Spatially Aware Scheduler (SAS) Design
-   **Microarchitecture:**
    -   **Data Processing Unit:** Receives metadata (start pose, distance, count) and motion data.
    -   **CD Query Generator:** Generates discrete poses for collision detection using MCSP (step size ~8, group size ~16).
    -   **CD Result Processing Unit:** Aggregates results from CDUs; implements early exit if a collision is found in "Feasibility" or "Connectivity" modes.
    -   **Memory:** Small internal SRAM/Registers for scheduling queues (as per paper, ~2.56KB equivalent).
-   **Function Modes:**
    1.  **Feasibility Test:** Stop on first collision.
    2.  **Connectivity Test:** Stop on first collision-free motion.
    3.  **Complete Test:** Evaluate all.

### 3.3. Integration
-   The SAS will act as the new "front-end" for the accelerator.
-   It will feed tasks to the **Dispatcher** (or directly to CDUs if the Dispatcher is absorbed/modified). *Note: The existing Dispatcher likely needs to be adapted or replaced by the CD Query Generator logic.*
-   **SGU (Sphere Generation Unit)** integration: SAS generates poses -> SGU computes spheres -> CDU checks collision.

## 4. Verification Plan
-   **Unit Testing:** Create a new cocotb testbench for `sas_core`.
-   **Integration Testing:** Update `full_system` testbench to drive the SAS interface instead of the old AXI wrapper.
-   **Reference Model:** Implement a Python model of the MCSP scheduling logic to verify the hardware scheduler's order of operations.

## 5. References
-   MPAccel Paper (Shah et al., 2023) - Sections 3 and 5.1 (Microarchitecture of SAS).

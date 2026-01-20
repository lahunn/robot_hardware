# Implementation Plan: Spatially Aware Scheduler (SAS)

## Phase 1: Analysis and Cleanup [checkpoint: 51e8c7a]
- [x] Task: Analyze existing `axi_wrapper` and top-level IO.
    - [x] Read `rtl/top/s_copu_top.sv` and `rtl/axi_wrapper.sv`.
    - [x] Document the current IO signals and their purpose.
- [x] Task: Remove `axi_wrapper`.
    - [x] Create a backup/branch.
    - [x] Delete `rtl/axi_wrapper.sv`.
    - [x] Modify `rtl/top/s_copu_top.sv` to expose the core interfaces (SGU input, result output) directly or prepare them for SAS connection.
- [x] Task: Conductor - User Manual Verification 'Phase 1: Analysis and Cleanup' (Protocol in workflow.md)

## Phase 2: SAS RTL Implementation [checkpoint: fb57524]
- [x] Task: Implement SAS Data Processing Unit.
    - [x] Define module interface (metadata input, configuration).
    - [x] Implement command parsing logic.
- [x] Task: Implement SAS CD Query Generator (MCSP Logic).
    - [x] Implement the Coarse-step state machine (step size 8).
    - [x] Implement the Inter-motion parallelism logic (group size 16).
    - [x] Write cocotb unit test for Query Generator to verify scheduling order.
- [x] Task: Implement SAS Result Processing Unit.
    - [x] Implement result aggregation logic.
    - [x] Implement early-exit logic for "Feasibility" and "Connectivity" modes.
- [x] Task: Assemble `sas_top`.
    - [x] Connect DPU, Query Generator, and Result Processor.
    - [x] Add internal SRAM/Register file for motion storage.
- [x] Task: Conductor - User Manual Verification 'Phase 2: SAS RTL Implementation' (Protocol in workflow.md)

## Phase 3: System Integration
- [~] Task: Integrate SAS with `s_copu_top` (Update Pipeline for Motion ID).
    - [ ] Instantiate `sas_top` in `s_copu_top.sv` (Actually, use `sas_top` as new top).
    - [ ] Connect SAS outputs (poses) to SGU inputs.
    - [ ] Connect CDU/Result Collector outputs back to SAS Result Processor.
    - [ ] Update `scopu_pkg.sv` and submodules to propagate `motion_id`.
- [ ] Task: Update Verification Environment.
    - [ ] Update `dv/cocotb/integration/full_system/test_full_system.py` to drive the new SAS interface.
    - [ ] Update makefiles to include new SAS source files.
- [ ] Task: Run Full System Regression.
    - [ ] Execute `scripts/run_all_cocotb.sh` (or specific full system test) to ensure no regression and correct SAS functionality.
- [ ] Task: Conductor - User Manual Verification 'Phase 3: System Integration' (Protocol in workflow.md)

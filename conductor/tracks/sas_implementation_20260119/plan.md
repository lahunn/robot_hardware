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

## Phase 2: SAS RTL Implementation
- [ ] Task: Implement SAS Data Processing Unit.
    - [ ] Define module interface (metadata input, configuration).
    - [ ] Implement command parsing logic.
- [ ] Task: Implement SAS CD Query Generator (MCSP Logic).
    - [ ] Implement the Coarse-step state machine (step size 8).
    - [ ] Implement the Inter-motion parallelism logic (group size 16).
    - [ ] Write cocotb unit test for Query Generator to verify scheduling order.
- [ ] Task: Implement SAS Result Processing Unit.
    - [ ] Implement result aggregation logic.
    - [ ] Implement early-exit logic for "Feasibility" and "Connectivity" modes.
- [ ] Task: Assemble `sas_top`.
    - [ ] Connect DPU, Query Generator, and Result Processor.
    - [ ] Add internal SRAM/Register file for motion storage.
- [ ] Task: Conductor - User Manual Verification 'Phase 2: SAS RTL Implementation' (Protocol in workflow.md)

## Phase 3: System Integration
- [ ] Task: Integrate SAS into `s_copu_top`.
    - [ ] Instantiate `sas_top` in `s_copu_top.sv`.
    - [ ] Connect SAS outputs (poses) to SGU inputs.
    - [ ] Connect CDU/Result Collector outputs back to SAS Result Processor.
- [ ] Task: Update Verification Environment.
    - [ ] Update `dv/cocotb/integration/full_system/test_full_system.py` to drive the new SAS interface.
    - [ ] Update makefiles to include new SAS source files.
- [ ] Task: Run Full System Regression.
    - [ ] Execute `scripts/run_all_cocotb.sh` (or specific full system test) to ensure no regression and correct SAS functionality.
- [ ] Task: Conductor - User Manual Verification 'Phase 3: System Integration' (Protocol in workflow.md)

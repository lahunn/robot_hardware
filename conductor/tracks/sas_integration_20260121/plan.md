# Implementation Plan - SAS Integration & MPAccel Top-Level

This plan outlines the steps to implement the SAS module and integrate it into the MPAccel top-level.

## Phase 1: SAS Module Implementation
Focus on the core scheduling logic and AXI4-Lite interface for the SAS.

- [x] Task: SAS Register Map Definition (f54beb8)
    - [x] Define the register map for motion tasks, control, and status.
    - [x] Implement the AXI4-Lite slave interface in SAS.
- [~] Task: MCSP Scheduling Logic
    - [ ] Refactor: Create `SAS_CDQG` for scheduling logic.
    - [ ] Refactor: Create `MPAC_REG` for register management.
    - [ ] Refactor: Create `MPAC_AXI_WRAPPER` for AXI interface.
    - [ ] Write cocotb tests for the MCSP scheduling policy.
    - [ ] Implement the MCSP logic in SystemVerilog.
    - [ ] Verify MCSP logic against the golden model.
- [ ] Task: Task Dispatcher
    - [ ] Implement the dispatch logic to distribute tasks to available S-COPU cores.
    - [ ] Write unit tests for the dispatcher.
- [ ] Task: Conductor - User Manual Verification 'SAS Module Implementation' (Protocol in workflow.md)

## Phase 2: MPAccel Top-Level Integration
Integrate the SAS with S-COPU cores and finalize the top-level.

- [ ] Task: MPAccel Top-Level Scaffolding
    - [ ] Create the `mpaccel_top` module with parametric S-COPU instantiation.
    - [ ] Connect global clock, reset, and AXI4-Lite signals.
- [ ] Task: Inter-Module Connectivity
    - [ ] Wire the SAS dispatch interface to the S-COPU core inputs.
    - [ ] Aggregate results and status from S-COPU cores back to SAS/Top-level.
- [ ] Task: Interrupt Logic
    - [ ] Implement the interrupt generation logic for task completion or error states.
- [ ] Task: Conductor - User Manual Verification 'MPAccel Top-Level Integration' (Protocol in workflow.md)

## Phase 3: System Verification
Full-scale verification of the MPAccel accelerator.

- [ ] Task: MPAccel System Testbench
    - [ ] Set up a cocotb environment for the MPAccel top-level.
    - [ ] Implement drivers for AXI4-Lite and monitors for S-COPU internal states.
- [ ] Task: Multi-Motion Integration Tests
    - [ ] Run simulations with multiple motion contexts to verify SAS efficiency.
    - [ ] Verify correctness of collision detection results at the top level.
- [ ] Task: Performance Benchmarking
    - [ ] Measure throughput and latency for various configurations (e.g., 1, 2, 4 cores).
- [ ] Task: Conductor - User Manual Verification 'System Verification' (Protocol in workflow.md)

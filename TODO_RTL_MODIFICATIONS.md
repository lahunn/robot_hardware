# RTL Modification Plan - Double Predictor Architecture

## Phase 1: CHT Memory Subsystem
- [ ] Create `rtl/cht/cht_memory_subsystem.sv`
    - [ ] Define interface: QUU, Active CP (4 lanes), Shadow CP (4 lanes).
    - [ ] Instantiate 8x SRAM banks.
    - [ ] Implement 3-tier arbitration logic per bank.
    - [ ] Implement back-pressure logic (Global Stall).
- [ ] Remove `rtl/top/cht_memory_controller.sv`

## Phase 2: Prediction Subsystem (New Top Level)
- [ ] Create `rtl/predictor/prediction_subsystem.sv`
    - [ ] Instantiate 2x `sphere_gen_top`.
    - [ ] Instantiate 2x `predictor_subsystem`.
    - [ ] Implement Ping-Pong State Machine (Active/Shadow Logic).
    - [ ] Implement MUX logic for Upstream (SAS) and Downstream (Dispatcher).
    - [ ] Implement CHT Interface Routing (Channel 0/1 <-> Active/Shadow Ports).
    - [ ] Implement Reset/Flush Logic (Selective soft_rst per channel).

## Phase 3: Top-Level Integration
- [ ] Modify `rtl/top/s_copu_top.sv`
    - [ ] Instantiate `cht_memory_subsystem`.
    - [ ] Instantiate `prediction_subsystem`.
    - [ ] Connect Early Exit signals.
    - [ ] Clean up old instances.

## Phase 4: Verification & Cleanup
- [ ] Verify compilation/linting.
- [ ] Check package dependencies.

# RTL Modification Plan - Double Predictor Architecture (v1.2)

## Phase 1: CHT Memory Subsystem [COMPLETED]
- [x] Create `rtl/cht/cht_memory_subsystem.sv`
    - [x] Define interface: QUU, Active CP (4 lanes), Shadow CP (4 lanes).
    - [x] Instantiate 8x SRAM banks.
    - [x] Implement 3-tier arbitration logic per bank.
    - [x] Implement back-pressure logic (Global Stall).
- [x] Remove `rtl/top/cht_memory_controller.sv`

## Phase 2: Prediction Subsystem (New Top Level) [COMPLETED]
- [x] Rename `rtl/predictor/predictor_subsystem.sv` to `predictor_core.sv`.
- [x] Create `rtl/predictor/prediction_subsystem.sv`
    - [x] **Interface**: Explicit Dual-Channel Input (SAS `[1:0]`).
    - [x] **Instantiation**: 2x `sphere_gen_top` + 2x `predictor_core` + 2x Queue Sets.
    - [x] **Arbiter**: Execution Arbiter to select Active Channel for Dispatcher.
    - [x] **CHT Routing**: Route Active Channel to High Prio Port, Shadow to Low Prio.
    - [x] **Flush Logic**: Triggered by Collision Early Exit (on Active Channel).

## Phase 3: Top-Level Integration [COMPLETED]
- [x] Modify `rtl/dispatcher/dispatcher_unit.sv` [COMPLETED in v1.1 task, verified compatible].
- [x] Modify `rtl/top/s_copu_top.sv`
    - [x] **Interface**: Update SAS ports to `[1:0]` arrays.
    - [x] **Interface**: Update Result ports to `[1:0]` (Valid/Collision).
    - [x] Instantiate `cht_memory_subsystem`.
    - [x] Instantiate `prediction_subsystem`.
    - [x] Implement Result Steering (Map single CDU result to correct Channel output).

## Phase 4: Verification & Cleanup [PENDING]
- [x] Manual Code Review.
- [ ] Simulation Verification (Next Step).

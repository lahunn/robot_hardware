# RTL Modification Plan - Global QUU Architecture (v1.3)

## Phase 1: S-COPU Node Refactoring (Local) [COMPLETED]
- [x] **Refactor `rtl/quu/quu.sv`** (Renamed to `quu_node_adapter.sv`)
    - [x] **Remove**: RMW State Machine, Counter Arithmetic.
    - [x] **Retain**: LFSR (Probability Filter), Spatial Hasher, Per-Lane FIFOs.
    - [x] **New Output**: `quu_update_req_o` (Valid, Bank, Addr, Is_Collision).
    - [x] **Logic**: Instead of processing internally, arbitration simply streams requests out to Top.
- [x] **Update `rtl/cht/cht_memory_subsystem.sv`**
    - [x] **Port 1 Modification**: Change `quu_req/grant/rdata` (RMW interface) to `broadcast_we_i`, `broadcast_bank_i`, `broadcast_addr_i`, `broadcast_data_i` (Write-Only Broadcast Interface).
    - [x] **Priority**: Ensure Broadcast Write has highest priority.

## Phase 2: Global QUU Implementation (System Level) [COMPLETED]
- [x] **Create `rtl/quu/global_quu.sv`**
    - [x] **Input**: Array of `quu_update_req` from N S-COPUs.
    - [x] **Arbiter**: Round-Robin to select incoming requests.
    - [x] **Master CHT**: Instantiate 8x SRAM banks (Master Copy).
    - [x] **RMW Logic**: Read Master CHT -> Increment/Saturate -> Write Master CHT.
    - [x] **Broadcast Output**: `broadcast_cmd_o` (Bank, Addr, Data) to all S-COPUs.

## Phase 3: Top-Level Integration [COMPLETED]
- [x] **Update `rtl/top/s_copu_top.sv`**
    - [x] **Interface Change**:
        - Output: `quu_update_req_o` (To Global QUU).
        - Input: `cht_broadcast_i` (From Global QUU).
        - SAS/Result ports updated to Dual Channel `[1:0]`.
    - [x] **Wiring**: Connect `quu_node_adapter`, `cht_memory_subsystem` (Broadcast Port).
- [x] **Update `rtl/top/mpaccel_top.sv`**
    - [x] Instantiate `global_quu`.
    - [x] Connect `quu_req` array and `broadcast` bus.
    - [x] Wire `sas_top` dual channel interface.
- [x] **Update `rtl/sas/sas_top.sv`**
    - [x] Expand ports to support 8 logical channels.
    - [x] Map inputs/outputs.

## Phase 4: Verification [PENDING]
- [ ] Verify CHT consistency across multiple cores (Conceptually).
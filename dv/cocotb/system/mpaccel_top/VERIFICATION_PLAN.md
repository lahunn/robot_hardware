# MPAccel Top-Level Verification Plan

## 1. Overview
This document outlines the verification strategy for the `mpaccel_top` module, which integrates the Spatial Acceleration Subsystem (SAS) and 4x S-COPU geometric cores.

## 2. Verification Levels

### Level 1: Connectivity & Interface (Fast Simulation)
**Goal**: Verify AXI bus logic, CSR mapping, and signal routing between SAS and Clusters.
**DUT Configuration**:
- `mpaccel_top` (Real)
- `mpaccel_axi_wrapper` (Real)
- `mpaccel_csr` (Real)
- `sas_top` (Mock/Real)
- `s_copu_top` (Mock)
**Tests**:
- **TC1.1**: AXI Write/Read Sanity (CSRs).
- **TC1.2**: Address Decoding (Check overlapping ranges).
- **TC1.3**: SRAM Write Passthrough (Verify data reaches SAS RAM).
- **TC1.4**: Interrupt Line Toggling.

### Level 2: SAS-Driven Scheduling (Functional Integration)
**Goal**: Verify the Scheduler can drive 4 Parallel Cores and handle backpressure.
**DUT Configuration**:
- `mpaccel_top` (Real)
- `sas_top` (Real)
- `s_copu_top` (Mock with controllable delay)
**Tests**:
- **TC2.1**: Multi-Core Dispatch (Enable 4 tasks, verify 4 start signals).
- **TC2.2**: Collision Aggregation (Force Mock Collision -> verify CSR Bitmap).
- **TC2.3**: Scheduler Completion (Verify `sys_done` assertion after tasks).

### Level 3: System Reference Matching (End-to-End)
**Goal**: Verify physical correctness using Python Reference Model (`SCopuRefModel`).
**DUT Configuration**:
- Full Real RTL (`mpaccel_top` + `sas_top` + `s_copu_top`).
**Tests**:
- **TC3.1**: Single Motion Scenario.
    - Load Motion A (Start->End) into SAS.
    - Run System.
    - Compare `collision_bitmap` with RefModel prediction.
- **TC3.2**: Complex Scene Scenario.
    - Load Obstacle Octree into all S-COPUs.
    - Load 4 distinct Motions into SAS.
    - Verify correct individual collision reporting.
- **TC3.3**: Dynamic Load.
    - Continuous motion updates (if supported) or large batch processing.

## 3. Reference Model Integration
We will utilize the `SCopuRefModel` (wrapping PyBullet & CuRobo) to serve as the Golden Predictor.

**Flow**:
1. **Python**: Generate Scene (Obstacles) & Motion (Start/End Poses).
2. **Python**: Calculate expected collision status for each step.
3. **Cocotb**: Program Hardware (Octree via Config Bus, Motion via SRAM).
4. **Cocotb**: Trigger Start.
5. **Monitor**: Wait for Done.
6. **Check**: Compare HW Collision Bitmap vs RefModel.

## 4. Directory Structure
```
dv/cocotb/mpaccel_top/
├── Makefile                # Default makefile
├── mpaccel_top_mock.f      # Filelist for Level 1/2 (Fast)
├── mpaccel_top_real.f      # Filelist for Level 3 (Full)
├── test_mpaccel_integration.py # Level 1 & 2 tests
└── test_mpaccel_system.py      # Level 3 tests (RefModel)
```

## 5. Next Steps
1. Create `mpaccel_top_real.f`.
2. Implement `test_mpaccel_system.py`.

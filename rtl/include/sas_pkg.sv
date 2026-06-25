// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_pkg.sv
// Description: Types and constants for Spatially Aware Scheduler (SAS)
// =============================================================================

`timescale 1ns / 1ps

package sas_pkg;
  import scopu_pkg::*;

  // -------------------------------------------------------------------------
  // 1. SAS Constants
  // -------------------------------------------------------------------------
  localparam int SAS_NUM_PHYSICAL_CORES = NUM_SCOPU_CORES;  // N = 4 Physical S-COPU instances (Dual Channel -> 8 Logical)
  localparam int SAS_NUM_LOGICAL_MOTIONS = 16;  // M = 16 Logical Motion Slots

  localparam int SAS_CORE_IDX_W = $clog2(SAS_NUM_PHYSICAL_CORES);
  localparam int SAS_MOTION_IDX_W = $clog2(SAS_NUM_LOGICAL_MOTIONS);

  // -------------------------------------------------------------------------
  // 2. SAS Meta Data Structures (Matches Spec 4.3.1)
  // -------------------------------------------------------------------------

  // Motion Metadata Packet (32 Bytes / 256 bits)
  // Stored in Metadata SRAM, written by Host via AXI
  typedef struct packed {
    logic [15:0]   motion_id;   // [255:240] Identification
    logic [15:0]   pose_count;  // [239:224] Total points N
    joint_angles_t step_delta;  // [223:112] Step Delta (7x16-bit)
    joint_angles_t start_pose;  // [111:0]   Start Pose (7x16-bit)
  } sas_motion_config_t;

  // -------------------------------------------------------------------------
  // 3. SAS Control & Status Registers (CSR) Structs
  // -------------------------------------------------------------------------

  // Control Register (REG_CTRL at 0x00)
  typedef struct packed {
    logic        soft_rst;   // [31] Global Soft Reset
    logic        irq_clear;  // [30] Interrupt Clear
    logic        cnt_clear;  // [29] Clear Cycle Counter
    logic [20:0] _rsvd;      // [28:8]
    logic [4:0]  step_size;  // [7:3] Step Size for Intra-motion sampling
    logic [1:0]  mode;       // [2:1] 00:Feasibility, 01:Connectivity, 10:Complete
    logic        start;      // [0]   Start Trigger
  } sas_ctrl_reg_t;

  // Status Register (REG_STATUS at 0x04)
  typedef struct packed {
    logic [28:0] _rsvd;
    logic        irq_active;  // [2] Interrupt Active
    logic        done;        // [1] Batch Done
    logic        busy;        // [0] System Busy
  } sas_status_reg_t;

  // -------------------------------------------------------------------------
  // 4. Internal Scheduling Context
  // -------------------------------------------------------------------------

  // Execution Context for Interpolators
  // Maintained per Physical Core
  typedef struct packed {
    logic                        active;        // Is this channel running?
    logic [SAS_MOTION_IDX_W-1:0] logical_id;    // Bound Logical Motion ID (0-15)
    logic [15:0]                 current_idx;   // Current interpolation step index
    logic [15:0]                 target_count;  // Target pose count
    joint_angles_t               current_pose;  // Current angles
    joint_angles_t               step_delta;    // Delta cache
  } sas_channel_ctx_t;

endpackage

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
  localparam int SAS_GROUP_SIZE = 4;   // M = 4 motions (Matches NUM_CDUS)
  localparam int SAS_STEP_SIZE  = 8;   // S = 8 steps
  localparam int SAS_MAX_POSES  = 1024; // Total poses stored in SAS buffer

  localparam int SAS_MOTION_IDX_W = $clog2(SAS_GROUP_SIZE);
  localparam int SAS_POSE_IDX_W   = $clog2(SAS_MAX_POSES);

  // -------------------------------------------------------------------------
  // 2. SAS Structs
  // -------------------------------------------------------------------------
  
  // Motion Metadata (32 bits)
  // Removed sas_mode_t: Only "Stop on First Collision" is supported.
  typedef struct packed {
    logic [7:0]                motion_id;
    logic [SAS_POSE_IDX_W-1:0] start_idx; // Pointer into Pose Buffer (10 bits)
    logic [5:0]                count;     // Number of poses in this motion (max 64)
    logic [7:0]                _padding;  // Align to 32 bits (8+10+6=24 used)
  } sas_motion_meta_t;

  // SAS Command (Host to SAS)
  // This is what the host writes to trigger a batch of 16 motions
  typedef struct packed {
    logic [3:0]  num_motions; // 1 to 16
    logic [27:0] _unused;
  } sas_cmd_t;

endpackage
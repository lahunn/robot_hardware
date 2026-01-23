// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_scheduler.sv
// Description: SAS Central Scheduler
//   - FFR (Find First Ready) Scheduling
//   - Motion Lifecycle Management (Pending -> Active -> Done)
//   - Metadata Fetching & Issue
// =============================================================================

`timescale 1ns / 1ps

module sas_scheduler
  import sas_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // CSR Interface
  // -------------------------------------------------------------------------
  input  sas_ctrl_reg_t        ctrl_reg_i,
  output logic                 sys_busy_o,
  output logic                 sys_done_o,
  output logic          [15:0] collision_bitmap_o,
  output logic          [31:0] motion_status_array_o, // To CSR (2 bits * 16)

  // -------------------------------------------------------------------------
  // Metadata RAM Interface
  // -------------------------------------------------------------------------
  output logic               [SAS_MOTION_IDX_W-1:0] mem_addr_o,
  input  sas_motion_config_t                        mem_data_i,

  // -------------------------------------------------------------------------
  // Channel Interface
  // -------------------------------------------------------------------------
  input logic [SAS_NUM_PHYSICAL_CORES-1:0] channel_busy_i,
  input logic [SAS_NUM_PHYSICAL_CORES-1:0] channel_done_i,

  output logic               [SAS_NUM_PHYSICAL_CORES-1:0] channel_start_o,
  output sas_motion_config_t                              channel_config_o,  // Broadcast to all (gated by start)
  input  sas_channel_ctx_t   [SAS_NUM_PHYSICAL_CORES-1:0] channel_ctx_i,     // Feedback for ID tracking

  // -------------------------------------------------------------------------
  // S-COPU Feedback
  // -------------------------------------------------------------------------
  // Real-time collision signal to kill tasks
  input logic [SAS_NUM_PHYSICAL_CORES-1:0] core_collision_i
);

  // -------------------------------------------------------------------------
  // Constants & Types
  // -------------------------------------------------------------------------
  typedef enum logic [1:0] {
    ST_IDLE,
    ST_SCAN,        // Scan for Next Task
    ST_FETCH_WAIT,  // Read RAM
    ST_ISSUE        // Dispatch
  } state_e;

  typedef enum logic [1:0] {
    M_IDLE    = 2'b00,
    M_PENDING = 2'b01,
    M_ACTIVE  = 2'b10,
    M_DONE    = 2'b11   // Done or Failed
  } motion_state_e;

  // -------------------------------------------------------------------------
  // Internal State
  // -------------------------------------------------------------------------
  state_e state_q, state_d;

  // 16 Motion Status entries
  motion_state_e motion_state_q[16];
  motion_state_e motion_state_d[16];

  logic [15:0] collision_bitmap_q, collision_bitmap_d;

  // Scan Pointers
  logic [3:0] curr_scan_idx;
  logic [3:0] target_scan_idx;
  logic [1:0] target_core_idx;
  logic       found_pending;
  logic       found_core;

  // -------------------------------------------------------------------------
  // Loop & Temporary Variables
  // -------------------------------------------------------------------------
  logic       any_active;
  logic       any_pending;
  logic [3:0] finished_id;
  logic [3:0] coll_id;

  // -------------------------------------------------------------------------
  // Main FSM - Sequential State (Segment 1)
  // -------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q <= ST_IDLE;
    end else if (ctrl_reg_i.soft_rst) begin
      state_q <= ST_IDLE;
    end else begin
      state_q <= state_d;
    end
  end

  // -------------------------------------------------------------------------
  // Datapath Registers
  // -------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < 16; i++) motion_state_q[i] <= M_IDLE;
      collision_bitmap_q <= '0;
      curr_scan_idx      <= '0;
    end else if (ctrl_reg_i.soft_rst) begin
      for (int i = 0; i < 16; i++) motion_state_q[i] <= M_IDLE;
      collision_bitmap_q <= '0;
      curr_scan_idx      <= '0;
    end else begin
      for (int i = 0; i < 16; i++) motion_state_q[i] <= motion_state_d[i];
      collision_bitmap_q <= collision_bitmap_d;

      // Update scan index if we issued
      if (state_q == ST_ISSUE) begin
        curr_scan_idx <= target_scan_idx + 1'b1;
      end
    end
  end

  // -------------------------------------------------------------------------
  // Find First Ready (Combinational)
  // -------------------------------------------------------------------------
  always_comb begin
    found_core      = 1'b0;
    target_core_idx = 2'd0;
    for (int c = 0; c < SAS_NUM_PHYSICAL_CORES; c++) begin
      if (!channel_busy_i[c] && !found_core) begin
        target_core_idx = c[1:0];
        found_core      = 1'b1;  // Priority: Core 0 > 1 > 2 > 3
      end
    end
  end

  // -------------------------------------------------------------------------
  // Find Next Pending (Combinational)
  // -------------------------------------------------------------------------
  // Ring scan starting from curr_scan_idx is better, 
  // but linear scan 0..15 is simpler logic. 
  // To avoid starvation, we should remember where we left off? 
  // Given we process batch, simple linear scan of `motion_state_q` is enough.
  always_comb begin
    found_pending   = 1'b0;
    target_scan_idx = 4'd0;
    // Simple priority encoder approach
    for (int i = 0; i < 16; i++) begin
      if (motion_state_q[i] == M_PENDING && !found_pending) begin
        target_scan_idx = i[3:0];
        found_pending   = 1'b1;
      end
    end
  end

  // -------------------------------------------------------------------------
  // Status Aggregation
  // -------------------------------------------------------------------------
  always_comb begin
    any_active  = 1'b0;
    any_pending = 1'b0;
    for (int i = 0; i < 16; i++) begin
      if (motion_state_q[i] == M_ACTIVE) any_active = 1'b1;
      if (motion_state_q[i] == M_PENDING) any_pending = 1'b1;
    end
  end

  // -------------------------------------------------------------------------
  // Next State Logic
  // -------------------------------------------------------------------------
  always_comb begin
    state_d = state_q;

    // 1. Handle Start Trigger
    if (state_q == ST_IDLE && ctrl_reg_i.start) begin
      state_d = ST_SCAN;
    end else begin
      case (state_q)
        ST_SCAN: begin
          if (!any_active && !any_pending) begin
            state_d = ST_IDLE;  // Batch Done
          end else if (found_pending && found_core) begin
            state_d = ST_FETCH_WAIT;
          end
        end

        ST_FETCH_WAIT: begin
          state_d = ST_ISSUE;
        end

        ST_ISSUE: begin
          state_d = ST_SCAN;
        end
        default: state_d = state_q;
      endcase
    end
  end

  // -------------------------------------------------------------------------
  // Motion State Logic
  // -------------------------------------------------------------------------
  always_comb begin
    // Default: Keep status
    for (int i = 0; i < 16; i++) motion_state_d[i] = motion_state_q[i];
    finished_id = 4'd0;

    // 1. Handle Start Trigger
    if (state_q == ST_IDLE && ctrl_reg_i.start) begin
      for (int i = 0; i < 16; i++) motion_state_d[i] = M_PENDING;
    end else begin
      // 3. Status Updates from Environment
      // 3.1 Channel Done
      for (int c = 0; c < SAS_NUM_PHYSICAL_CORES; c++) begin
        if (channel_done_i[c]) begin
          finished_id = channel_ctx_i[c].logical_id;
          if (finished_id < 16) begin
            motion_state_d[finished_id] = M_DONE;
          end
        end
      end

      // 3.2 Issue Logic (Update Active/Done based on validity)
      if (state_q == ST_ISSUE) begin
        if (mem_data_i.pose_count > 0) begin
          motion_state_d[target_scan_idx] = M_ACTIVE;
        end else begin
          motion_state_d[target_scan_idx] = M_DONE;
        end
      end
    end
  end

  // -------------------------------------------------------------------------
  // Collision Bitmap Logic
  // -------------------------------------------------------------------------
  always_comb begin
    collision_bitmap_d = collision_bitmap_q;
    coll_id            = 4'd0;

    if (state_q == ST_IDLE && ctrl_reg_i.start) begin
      collision_bitmap_d = '0;
    end else begin
      // 3.2 Core Collision
      for (int c = 0; c < SAS_NUM_PHYSICAL_CORES; c++) begin
        if (core_collision_i[c]) begin
          coll_id = channel_ctx_i[c].logical_id;
          if (coll_id < 16 && motion_state_q[coll_id] == M_ACTIVE) begin
            collision_bitmap_d[coll_id] = 1'b1;
          end
        end
      end
    end
  end

  // -------------------------------------------------------------------------
  // Output Control Logic
  // -------------------------------------------------------------------------
  always_comb begin
    channel_start_o = '0;
    mem_addr_o      = '0;

    if (state_q == ST_FETCH_WAIT) begin
      mem_addr_o = target_scan_idx;
    end

    if (state_q == ST_ISSUE) begin
      if (mem_data_i.pose_count > 0) begin
        channel_start_o[target_core_idx] = 1'b1;
      end
    end
  end

  // -------------------------------------------------------------------------
  // Output Mapping
  // -------------------------------------------------------------------------
  assign sys_busy_o         = (state_q != ST_IDLE);
  assign sys_done_o         = (state_q == ST_IDLE) && (state_q != ST_ISSUE);  // Needs robust done signal
  // Actually done signal usually pulses? Or level? 
  // Let's make it level when IDLE and not freshly reset.
  // Reg Ctrl clears it.

  assign collision_bitmap_o = collision_bitmap_q;
  always_comb begin
    channel_config_o           = mem_data_i;
    channel_config_o.motion_id = {12'd0, target_scan_idx};
  end

  always_comb begin
    for (int i = 0; i < 16; i++) begin
      motion_status_array_o[2*i+:2] = motion_state_q[i];
    end
  end

endmodule

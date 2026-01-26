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
  /* verilator lint_off UNUSEDSIGNAL */
  input  sas_ctrl_reg_t        ctrl_reg_i,
  /* verilator lint_on UNUSEDSIGNAL */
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

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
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

  state_e state_q, state_d;
  motion_state_e        motion_state_q     [16];
  motion_state_e        motion_state_d     [16];
  logic          [15:0] collision_bitmap_q;
  logic          [15:0] collision_bitmap_d;
  logic                 sys_done_q;

  // Scan Pointers
  logic          [ 3:0] curr_scan_idx;
  logic          [ 3:0] target_scan_idx;
  logic          [ 1:0] target_core_idx;
  logic                 found_pending;
  logic                 found_core;

  // Status Aggregation
  logic                 any_active;
  logic                 any_pending;
  logic          [ 3:0] finished_id;
  logic          [ 3:0] coll_id;

  // =========================================================================
  // FSM: 1. State Register
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q <= ST_IDLE;
    end else if (ctrl_reg_i.soft_rst) begin
      state_q <= ST_IDLE;
    end else begin
      state_q <= state_d;
    end
  end

  // =========================================================================
  // FSM: 2. Next State Logic
  // =========================================================================
  always_comb begin
    state_d = state_q;
    if (state_q == ST_IDLE && ctrl_reg_i.start) begin
      state_d = ST_SCAN;
    end else begin
      case (state_q)
        ST_SCAN: begin
          if (!any_active && !any_pending) begin
            state_d = ST_IDLE;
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

  // =========================================================================
  // Datapath Logic (Separate blocks for each signal/signal-group)
  // =========================================================================

  // --- Scan Pointer: curr_scan_idx ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      curr_scan_idx <= '0;
    end else if (ctrl_reg_i.soft_rst) begin
      curr_scan_idx <= '0;
    end else if (state_q == ST_ISSUE) begin
      curr_scan_idx <= target_scan_idx + 1'b1;
    end
  end

  // --- Motion State: motion_state_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < 16; i++) motion_state_q[i] <= M_IDLE;
    end else if (ctrl_reg_i.soft_rst) begin
      for (int i = 0; i < 16; i++) motion_state_q[i] <= M_IDLE;
    end else begin
      for (int i = 0; i < 16; i++) motion_state_q[i] <= motion_state_d[i];
    end
  end

  // motion_state_d (Next State Logic)
  always_comb begin
    for (int i = 0; i < 16; i++) motion_state_d[i] = motion_state_q[i];
    finished_id = 4'd0;

    if (state_q == ST_IDLE && ctrl_reg_i.start) begin
      for (int i = 0; i < 16; i++) motion_state_d[i] = M_PENDING;
    end else begin
      for (int c = 0; c < SAS_NUM_PHYSICAL_CORES; c++) begin
        if (channel_done_i[c]) begin
          finished_id = channel_ctx_i[c].logical_id;
          if (32'(finished_id) < 16) begin
            motion_state_d[finished_id] = M_DONE;
          end
        end
      end
      if (state_q == ST_ISSUE) begin
        if (mem_data_i.pose_count > 0) motion_state_d[target_scan_idx] = M_ACTIVE;
        else motion_state_d[target_scan_idx] = M_DONE;
      end
    end
  end

  // --- Collision Bitmap: collision_bitmap_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      collision_bitmap_q <= '0;
    end else if (ctrl_reg_i.soft_rst) begin
      collision_bitmap_q <= '0;
    end else begin
      collision_bitmap_q <= collision_bitmap_d;
    end
  end

  // collision_bitmap_d (Next State Logic)
  always_comb begin
    collision_bitmap_d = collision_bitmap_q;
    coll_id            = 4'd0;

    if (state_q == ST_IDLE && ctrl_reg_i.start) begin
      collision_bitmap_d = '0;
    end else begin
      for (int c = 0; c < SAS_NUM_PHYSICAL_CORES; c++) begin
        if (core_collision_i[c]) begin
          coll_id = channel_ctx_i[c].logical_id;
          if (32'(coll_id) < 16 && motion_state_q[coll_id] == M_ACTIVE) begin
            collision_bitmap_d[coll_id] = 1'b1;
          end
        end
      end
    end
  end

  // --- Done Flag: sys_done_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sys_done_q <= 1'b0;
    end else if (ctrl_reg_i.start || ctrl_reg_i.soft_rst) begin
      sys_done_q <= 1'b0;
    end else if (state_q == ST_SCAN && state_d == ST_IDLE) begin
      sys_done_q <= 1'b1;
    end
  end

  // =========================================================================
  // FSM: 3. Output Logic (Separate blocks for each output)
  // =========================================================================

  // --- Output: sys_busy_o ---
  always_comb begin
    sys_busy_o = (state_q != ST_IDLE);
  end

  // --- Output: sys_done_o ---
  always_comb begin
    sys_done_o = sys_done_q;
  end

  // --- Output: collision_bitmap_o ---
  always_comb begin
    collision_bitmap_o = collision_bitmap_q;
  end

  // --- Output: motion_status_array_o ---
  always_comb begin
    for (int i = 0; i < 16; i++) begin
      motion_status_array_o[2*i+:2] = motion_state_q[i];
    end
  end

  // --- Output: mem_addr_o ---
  always_comb begin
    mem_addr_o = '0;
    if (state_q == ST_FETCH_WAIT) begin
      mem_addr_o = target_scan_idx;
    end
  end

  // --- Output: channel_start_o ---
  always_comb begin
    channel_start_o = '0;
    if (state_q == ST_ISSUE) begin
      if (mem_data_i.pose_count > 0) begin
        channel_start_o[target_core_idx] = 1'b1;
      end
    end
  end

  // --- Output: channel_config_o ---
  always_comb begin
    channel_config_o           = mem_data_i;
    channel_config_o.motion_id = {12'd0, target_scan_idx};
  end

  // =========================================================================
  // Helper Combinational Logic
  // =========================================================================

  // --- Core Selection (found_core, target_core_idx) ---
  always_comb begin
    found_core      = 1'b0;
    target_core_idx = 2'd0;
    for (int c = 0; c < SAS_NUM_PHYSICAL_CORES; c++) begin
      if (!channel_busy_i[c] && !found_core) begin
        target_core_idx = c[1:0];
        found_core      = 1'b1;
      end
    end
  end

  // --- Pending Task Scan (found_pending, target_scan_idx) ---
  always_comb begin
    found_pending   = 1'b0;
    target_scan_idx = 4'd0;
    for (int i = 0; i < 16; i++) begin
      if (motion_state_q[i] == M_PENDING && !found_pending) begin
        target_scan_idx = i[3:0];
        found_pending   = 1'b1;
      end
    end
  end

  // --- Status Aggregation (any_active, any_pending) ---
  always_comb begin
    any_active  = 1'b0;
    any_pending = 1'b0;
    for (int i = 0; i < 16; i++) begin
      if (motion_state_q[i] == M_ACTIVE) any_active = 1'b1;
      if (motion_state_q[i] == M_PENDING) any_pending = 1'b1;
    end
  end

endmodule

// Implementation Stage: Functional
// =============================================================================
// File: dispatcher_unit.sv
// Description: Dispatcher Top Level - Task routing and load balancing
//              Contains Q_COLL, Q_NONCOLL, and Arbitration Logic
// Notes:
// - Receives pred_packet_t from predictor pipeline
// - Routes to cdu_task_t output toward CDU cluster
// - Implements fairness and priority queuing
// - Imports scopu_pkg (sphere_geo_t, pred_packet_t, cdu_task_t, PARALLELISM)
// =============================================================================

`timescale 1ns / 1ps

module dispatcher_unit
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic global_stop,

  // Control from Global CSR
  input logic all_preds_done_i,

  // Queue Write Interfaces (From Predictor)
  input  logic      q_coll_we_i,
  input  cdu_task_t q_coll_wdata_i,
  output logic      q_coll_full_o,

  input  logic            q_noncoll_we_i,
  input  cdu_task_t [PARALLELISM-1:0] q_noncoll_wdata_i,
  output logic            q_noncoll_full_o,
  output logic            q_noncoll_prog_full_o,

  // To CDU Cluster
  input  logic      [NUM_CDUS-1:0] cdu_ready_i,
  output cdu_task_t [NUM_CDUS-1:0] cdu_task_o,
  output logic      [NUM_CDUS-1:0] cdu_valid_o
);

  localparam int CDU_IDX_W = $clog2(NUM_CDUS);

  // -------------------------------------------------------------------------
  // Internal Signals
  // -------------------------------------------------------------------------
  logic      q_coll_empty;
  logic      q_coll_re;
  cdu_task_t q_coll_rdata;
  logic      q_coll_valid;

  logic      q_noncoll_empty;
  logic      q_noncoll_re;
  cdu_task_t q_noncoll_rdata;
  logic      q_noncoll_rvalid;

  // -------------------------------------------------------------------------
  // Queue Instantiation
  // -------------------------------------------------------------------------

  // High Priority Queue (Collision Candidates)
  priority_queue u_q_coll (
    .clk    (clk),
    .rst_n  (rst_n),
    .flush_i(global_stop),
    .we_i   (q_coll_we_i),
    .wdata_i(q_coll_wdata_i),
    .full_o (q_coll_full_o),
    .re_i   (q_coll_re),
    .rdata_o(q_coll_rdata),
    .empty_o(q_coll_empty),
    .valid_o(q_coll_valid)
  );

  // Low Priority Queue (Non-Collision / Bulk)
  asymmetric_fifo #(
    .INPUT_WIDTH(PARALLELISM)
  ) u_q_noncoll (
    .clk        (clk),
    .rst_n      (rst_n),
    .flush_i    (global_stop),
    .we_i       (q_noncoll_we_i),
    .wdata_i    (q_noncoll_wdata_i),
    .full_o     (q_noncoll_full_o),
    .prog_full_o(q_noncoll_prog_full_o),
    .re_i       (q_noncoll_re),
    .rdata_o    (q_noncoll_rdata),
    .empty_o    (q_noncoll_empty),
    .rvalid_o   (q_noncoll_rvalid)
  );

  // -------------------------------------------------------------------------
  // Arbitration & Routing Logic
  // -------------------------------------------------------------------------

  // Strategy:
  // 1. Prioritize q_coll.
  // 2. If q_coll has data, find first available CDU.
  // 3. If q_noncoll has data, find next available CDU.
  // 4. Max 2 tasks dispatched per cycle (1 from each queue).

  // Find first ready CDU
  logic [CDU_IDX_W-1:0] first_ready_idx;
  logic                 first_ready_found;

  always_comb begin
    first_ready_found = 1'b0;
    first_ready_idx   = '0;
    for (int i = 0; i < NUM_CDUS; i++) begin
      if (cdu_ready_i[i]) begin
        first_ready_idx   = i[CDU_IDX_W-1:0];
        first_ready_found = 1'b1;
        break;
      end
    end
  end

  // Find second ready CDU (must be different from first)
  logic [CDU_IDX_W-1:0] second_ready_idx;
  logic                 second_ready_found;

  always_comb begin
    second_ready_found = 1'b0;
    second_ready_idx   = '0;
    for (int i = 0; i < NUM_CDUS; i++) begin
      if (cdu_ready_i[i] && (!first_ready_found || i[CDU_IDX_W-1:0] != first_ready_idx)) begin
        second_ready_idx   = i[CDU_IDX_W-1:0];
        second_ready_found = 1'b1;
        break;
      end
    end
  end

  // Dispatch Logic
  // Strategy:
  // 1. Prioritize q_coll.
  // 2. If q_coll has data, find first available CDU.
  // 3. If q_noncoll has data, find next available CDU.
  // 4. Max 2 tasks dispatched per cycle (1 from each queue).

  // Combinational Routing
  always_comb begin
    q_coll_re    = 1'b0;
    q_noncoll_re = 1'b0;
    cdu_valid_o  = '0;
    cdu_task_o   = {NUM_CDUS{cdu_task_t'(0)}};  // Default 0

    // Priority 1: Collision Queue
    if (!q_coll_empty && first_ready_found) begin
      // Route to first ready CDU
      cdu_valid_o[first_ready_idx] = 1'b1;
      cdu_task_o[first_ready_idx]  = q_coll_rdata;
      q_coll_re                    = 1'b1;

      // Priority 2: Non-Collision Queue (if second CDU available)
      if (!q_noncoll_empty && second_ready_found) begin
        cdu_valid_o[second_ready_idx] = 1'b1;
        cdu_task_o[second_ready_idx]  = q_noncoll_rdata;
        q_noncoll_re                  = 1'b1;
      end
    end else if (!q_noncoll_empty && first_ready_found) begin
      // Only Non-Collision Queue has data (or Coll queue empty)
      cdu_valid_o[first_ready_idx] = 1'b1;
      cdu_task_o[first_ready_idx]  = q_noncoll_rdata;
      q_noncoll_re                 = 1'b1;
    end
  end

endmodule

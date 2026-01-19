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
  input logic soft_rst_n_i,

  // Control from Global CSR
  input  logic all_preds_done_i,
  input  logic predictor_idle_i,
  output logic idle_o,

  // Queue Write Interfaces (From Predictor)
  input  logic      q_coll_we_i,
  input  cdu_task_t q_coll_wdata_i,
  output logic      q_coll_full_o,

  input  logic                        q_noncoll_we_i,
  input  cdu_task_t [PARALLELISM-1:0] q_noncoll_wdata_i,
  output logic                        q_noncoll_full_o,
  output logic                        q_noncoll_prog_full_o,

  // To CDU Cluster
  input  logic      [NUM_CDUS-1:0] cdu_ready_i,
  output cdu_task_t [NUM_CDUS-1:0] cdu_task_o,
  output logic      [NUM_CDUS-1:0] cdu_valid_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int CDU_IDX_W = $clog2(NUM_CDUS);

  // Collision Queue (High Priority)
  logic                      q_coll_empty;
  logic                      q_coll_re;
  cdu_task_t                 q_coll_rdata;
  logic                      q_coll_valid;

  // Non-Collision Queue (Low Priority)
  logic                      q_noncoll_empty;
  logic                      q_noncoll_re;
  cdu_task_t                 q_noncoll_rdata;
  logic                      q_noncoll_rvalid;

  // Arbitration
  logic      [CDU_IDX_W-1:0] target_cdu_idx;
  logic                      cdu_available;

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================

  // High Priority Queue (Collision Candidates)
  priority_queue u_q_coll (
    .clk    (clk),
    .rst_n  (rst_n),
    .flush_i(~soft_rst_n_i),
    .we_i   (q_coll_we_i),
    .wdata_i(q_coll_wdata_i),
    .full_o (q_coll_full_o),
    .re_i   (q_coll_re),
    .rdata_o(q_coll_rdata),
    .empty_o(q_coll_empty),
    .valid_o(q_coll_valid)
  );

  // Low Priority Queue (Non-Collision / Bulk) - High Capacity SRAM
  sram_asymmetric_fifo #(
    .INPUT_WIDTH(PARALLELISM),
    .DEPTH      (64)
  ) u_q_noncoll (
    .clk        (clk),
    .rst_n      (rst_n),
    .flush_i    (~soft_rst_n_i),
    .we_i       (q_noncoll_we_i),
    .wdata_i    (q_noncoll_wdata_i),
    .full_o     (q_noncoll_full_o),
    .prog_full_o(q_noncoll_prog_full_o),
    .re_i       (q_noncoll_re),
    .rdata_o    (q_noncoll_rdata),
    .empty_o    (q_noncoll_empty),
    .rvalid_o   (q_noncoll_rvalid)
  );

  // =========================================================================
  // Arbitration & Routing Logic
  // =========================================================================

  always_comb begin
    cdu_available  = 1'b0;
    target_cdu_idx = '0;
    for (int i = 0; i < NUM_CDUS; i++) begin
      if (cdu_ready_i[i]) begin
        target_cdu_idx = CDU_IDX_W'(i);
        cdu_available  = 1'b1;
        break;
      end
    end
  end

  // Combinational Routing
  always_comb begin
    q_coll_re    = 1'b0;
    q_noncoll_re = 1'b0;
    cdu_valid_o  = '0;
    cdu_task_o   = {NUM_CDUS{cdu_task_t'(0)}};

    if (cdu_available) begin
      if (!q_coll_empty) begin
        // Priority 1: Collision Queue (Preemptive)
        cdu_valid_o[target_cdu_idx] = 1'b1;
        cdu_task_o[target_cdu_idx]  = q_coll_rdata;
        q_coll_re                   = 1'b1;
      end else if (!q_noncoll_empty && (q_noncoll_prog_full_o || all_preds_done_i)) begin
        // Priority 2: Non-Collision Queue (Gated by Pressure or EOF)
        q_noncoll_re = 1'b1;
        // Bubble Filtering: Only trigger CDU if the task is valid
        if (q_noncoll_rdata.valid) begin
          cdu_valid_o[target_cdu_idx] = 1'b1;
          cdu_task_o[target_cdu_idx]  = q_noncoll_rdata;
        end
      end
    end
  end

  // =========================================================================
  // Status Output Assignment
  // =========================================================================
  assign idle_o = all_preds_done_i && q_coll_empty && q_noncoll_empty && predictor_idle_i;

endmodule

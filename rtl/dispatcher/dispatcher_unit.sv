// Implementation Stage: Functional
// =============================================================================
// File: dispatcher_unit.sv
// Description: Dispatcher Top Level - Task routing and load balancing
//              Contains Q_COLL, Q_NONCOLL, and Arbitration Logic
//              - Modified for High-Throughput Pipelined Dispatch (1 op/cycle)
//              - Uses Skid Buffer Architecture for robust back-pressure handling
// =============================================================================

`timescale 1ns / 1ps

module dispatcher_unit
  import scopu_pkg::*;
#(
  parameter int COLL_Q_DEPTH    = 8,
  parameter int NONCOLL_Q_DEPTH = 32
) (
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

  // Queue Interface Signals
  logic                      q_coll_empty;
  logic                      q_coll_re;
  cdu_task_t                 q_coll_rdata;

  logic                      q_noncoll_empty;
  logic                      q_noncoll_re;
  cdu_task_t                 q_noncoll_rdata;

  // Pipeline & Control Registers
  logic                      pipe_valid_q;
  logic                      pipe_is_coll_q;

  // Skid Buffer (Stage 2 Storage)
  logic                      skid_valid_q;
  cdu_task_t                 skid_data_q;
  logic                      skid_is_coll_q;

  // Logic Signals
  logic                      can_issue;
  logic                      issue_re;
  logic                      issue_is_coll;

  logic                      dispatch_success;
  logic                      data_ready_mux;
  cdu_task_t                 data_payload_mux;
  logic                      data_is_coll_mux;
  logic                      is_real_task;

  logic                      any_cdu_ready;
  logic      [CDU_IDX_W-1:0] target_cdu;

  // =========================================================================
  // Combinational Logic
  // =========================================================================

  always_comb begin
    can_issue = (!skid_valid_q) || dispatch_success;
  end

  always_comb begin
    issue_re      = 1'b0;
    issue_is_coll = 1'b0;
    if (can_issue) begin
      if (!q_coll_empty) begin
        issue_re      = 1'b1;
        issue_is_coll = 1'b1;
      end else if (!q_noncoll_empty && (q_noncoll_prog_full_o || all_preds_done_i)) begin
        issue_re      = 1'b1;
        issue_is_coll = 1'b0;
      end
    end
  end

  always_comb begin
    q_coll_re = issue_re && issue_is_coll;
  end

  always_comb begin
    q_noncoll_re = issue_re && !issue_is_coll;
  end

  always_comb begin
    data_ready_mux = skid_valid_q || pipe_valid_q;
  end

  always_comb begin
    data_payload_mux = skid_valid_q ? skid_data_q : (pipe_is_coll_q ? q_coll_rdata : q_noncoll_rdata);
  end

  always_comb begin
    data_is_coll_mux = skid_valid_q ? skid_is_coll_q : pipe_is_coll_q;
  end

  always_comb begin
    is_real_task = data_is_coll_mux || data_payload_mux.valid;
  end

  always_comb begin
    any_cdu_ready = 1'b0;
    target_cdu    = '0;
    for (int i = 0; i < NUM_CDUS; i++) begin
      if (cdu_ready_i[i]) begin
        target_cdu    = CDU_IDX_W'(i);
        any_cdu_ready = 1'b1;
        break;
      end
    end
  end

  always_comb begin
    dispatch_success = 1'b0;
    cdu_valid_o      = '0;
    cdu_task_o       = {NUM_CDUS{cdu_task_t'(0)}};
    if (data_ready_mux) begin
      if (!is_real_task) begin
        dispatch_success = 1'b1;
      end else if (any_cdu_ready) begin
        cdu_valid_o[target_cdu] = 1'b1;
        cdu_task_o[target_cdu]  = data_payload_mux;
        dispatch_success        = 1'b1;
      end
    end
  end

  always_comb begin
    idle_o = all_preds_done_i && q_coll_empty && q_noncoll_empty && !pipe_valid_q && !skid_valid_q && predictor_idle_i;
  end

  // =========================================================================
  // Sequential Logic (One variable per block)
  // =========================================================================

  // --- pipe_valid_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) pipe_valid_q <= 1'b0;
    else if (!soft_rst_n_i) pipe_valid_q <= 1'b0;
    else if (can_issue) pipe_valid_q <= issue_re;
  end

  // --- pipe_is_coll_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) pipe_is_coll_q <= 1'b0;
    else if (!soft_rst_n_i) pipe_is_coll_q <= 1'b0;
    else if (can_issue) pipe_is_coll_q <= issue_is_coll;
  end

  // --- skid_valid_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      skid_valid_q <= 1'b0;
    end else if (!soft_rst_n_i) begin
      skid_valid_q <= 1'b0;
    end else begin
      if (dispatch_success) begin
        if (skid_valid_q && pipe_valid_q) skid_valid_q <= 1'b1;
        else skid_valid_q <= 1'b0;
      end else if (pipe_valid_q && !skid_valid_q) begin
        skid_valid_q <= 1'b1;
      end
    end
  end

  // --- skid_data_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      skid_data_q <= '0;
    end else if (!soft_rst_n_i) begin
      skid_data_q <= '0;
    end else begin
      if (dispatch_success) begin
        if (skid_valid_q && pipe_valid_q) skid_data_q <= (pipe_is_coll_q ? q_coll_rdata : q_noncoll_rdata);
      end else if (pipe_valid_q && !skid_valid_q) begin
        skid_data_q <= (pipe_is_coll_q ? q_coll_rdata : q_noncoll_rdata);
      end
    end
  end

  // --- skid_is_coll_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      skid_is_coll_q <= 1'b0;
    end else if (!soft_rst_n_i) begin
      skid_is_coll_q <= 1'b0;
    end else begin
      if (dispatch_success) begin
        if (skid_valid_q && pipe_valid_q) skid_is_coll_q <= pipe_is_coll_q;
      end else if (pipe_valid_q && !skid_valid_q) begin
        skid_is_coll_q <= pipe_is_coll_q;
      end
    end
  end

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================
  fifo #(
    .DATA_WIDTH($bits(cdu_task_t)),
    .FIFO_DEPTH(COLL_Q_DEPTH)
  ) u_q_coll (
    .clk  (clk),
    .rst_n(rst_n),
    .flush(~soft_rst_n_i),
    .wr_en(q_coll_we_i),
    .din  (q_coll_wdata_i),
    .full (q_coll_full_o),
    .rd_en(q_coll_re),
    .dout (q_coll_rdata),
    .empty(q_coll_empty)
  );

  sram_asymmetric_fifo #(
    .INPUT_WIDTH(PARALLELISM),
    .DATA_WIDTH ($bits(cdu_task_t)),
    .DEPTH      (NONCOLL_Q_DEPTH)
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
    .rvalid_o   ()
  );

endmodule

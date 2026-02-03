// Implementation Stage: Functional
// =============================================================================
// File: dispatcher_unit.sv
// Description: Dispatcher Top Level - Task routing and load balancing
//              - Modified for Double Predictor Architecture (Active Channel Input)
//              - DOES NOT contain Queues anymore (Queues are in Prediction Subsystem).
//              - Uses Read-Interface to pull tasks from Active Channel.
//              - Uses Skid Buffer Architecture for robust back-pressure handling.
// =============================================================================

`timescale 1ns / 1ps

module dispatcher_unit
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Control from Global CSR / Status
  input  logic all_preds_done_i, // From Prediction Subsystem (Active Idle)
  input  logic predictor_idle_i, // (Redundant if all_preds_done_i covers it)
  output logic idle_o,

  // Queue Read Interfaces (From Prediction Subsystem Active Channel)
  // Q_COLL
  input  logic      q_coll_empty_i,
  input  cdu_task_t q_coll_rdata_i,
  output logic      q_coll_re_o,

  // Q_NONCOLL
  input  logic      q_noncoll_empty_i,
  input  logic      q_noncoll_prog_full_i, // unused
  input  cdu_task_t q_noncoll_rdata_i,
  output logic      q_noncoll_re_o,

  // To CDU Cluster
  input  logic      [NUM_CDUS-1:0] cdu_ready_i,
  output cdu_task_t [NUM_CDUS-1:0] cdu_task_o,
  output logic      [NUM_CDUS-1:0] cdu_valid_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int CDU_IDX_W = $clog2(NUM_CDUS);

  // Queue Interface Signals (Mapped to inputs)
  // We use the inputs directly.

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
      if (!q_coll_empty_i) begin
        issue_re      = 1'b1;
        issue_is_coll = 1'b1;
      end else if (!q_noncoll_empty_i) begin
        // Removed prog_full check as we want to drain if possible
        // Only condition is if CDUs are ready? No, we pull if we can store in pipeline.
        issue_re      = 1'b1;
        issue_is_coll = 1'b0;
      end
    end
  end

  always_comb begin
    q_coll_re_o = issue_re && issue_is_coll;
  end

  always_comb begin
    q_noncoll_re_o = issue_re && !issue_is_coll;
  end

  always_comb begin
    data_ready_mux = skid_valid_q || pipe_valid_q;
  end

  always_comb begin
    data_payload_mux = skid_valid_q ? skid_data_q : (pipe_is_coll_q ? q_coll_rdata_i : q_noncoll_rdata_i);
  end

  always_comb begin
    data_is_coll_mux = skid_valid_q ? skid_is_coll_q : pipe_is_coll_q;
  end

  always_comb begin
    // For non-coll tasks, check valid bit (bubble filtering)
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
        // Bubble: Consume it (Success) but don't issue to CDU
        dispatch_success = 1'b1;
      end else if (any_cdu_ready) begin
        cdu_valid_o[target_cdu] = 1'b1;
        cdu_task_o[target_cdu]  = data_payload_mux;
        dispatch_success        = 1'b1;
      end
    end
  end

  always_comb begin
    // Idle if queues empty, pipeline empty, and predictor says done
    idle_o = all_preds_done_i && q_coll_empty_i && q_noncoll_empty_i && !pipe_valid_q && !skid_valid_q;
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
        if (skid_valid_q && pipe_valid_q) skid_data_q <= (pipe_is_coll_q ? q_coll_rdata_i : q_noncoll_rdata_i);
      end else if (pipe_valid_q && !skid_valid_q) begin
        skid_data_q <= (pipe_is_coll_q ? q_coll_rdata_i : q_noncoll_rdata_i);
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

endmodule

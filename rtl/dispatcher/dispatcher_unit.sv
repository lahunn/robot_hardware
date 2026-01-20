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

  // Queue Interface Signals
  logic                      q_coll_empty;
  logic                      q_coll_re;
  cdu_task_t                 q_coll_rdata;

  logic                      q_noncoll_empty;
  logic                      q_noncoll_re;
  cdu_task_t                 q_noncoll_rdata;

  // -------------------------------------------------------
  // Pipeline & Control Registers
  // -------------------------------------------------------

  // Stage 1 -> 2 Pipeline Register (Tracks in-flight read)
  logic                      pipe_valid_q;
  logic                      pipe_is_coll_q;

  // Skid Buffer (Stage 2 Storage)
  logic                      skid_valid_q;
  cdu_task_t                 skid_data_q;
  logic                      skid_is_coll_q;

  // Logic Signals
  logic                      can_issue;  // Stage 1 can issue a new read
  logic                      issue_re;  // Stage 1 decides to read
  logic                      issue_is_coll;  // Stage 1 decides to read from COLL queue

  logic                      dispatch_success;  // Stage 2 successfully sent data (or dropped bubble)
  logic                      data_ready_mux;  // Data available for dispatch (Skid || Pipe)
  cdu_task_t                 data_payload_mux;  // Selected data payload
  logic                      data_is_coll_mux;  // Selected data source type
  logic                      is_real_task;  // True if valid task, False if bubble

  logic                      any_cdu_ready;
  logic      [CDU_IDX_W-1:0] target_cdu;

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================

  // High Priority Queue (Collision Candidates)
  fifo #(
    .DATA_WIDTH($bits(cdu_task_t)),
    .FIFO_DEPTH(8)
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
    .rvalid_o   ()                        // Validity handled by pipeline logic via task payload
  );

  // =========================================================================
  // 1. Issue Logic (Stage 1)
  // =========================================================================
  // Arbitration Policy:
  // - Strict Priority: COLL > NONCOLL
  // - Flow Control: Only issue if Skid Buffer is not full OR if we are draining it.

  assign can_issue = (!skid_valid_q) || dispatch_success;

  always_comb begin
    issue_re      = 1'b0;
    issue_is_coll = 1'b0;

    if (can_issue) begin
      if (!q_coll_empty) begin
        issue_re      = 1'b1;
        issue_is_coll = 1'b1;
      end  // Lazy scheduling for Non-Coll:
      else if (!q_noncoll_empty && (q_noncoll_prog_full_o || all_preds_done_i)) begin
        issue_re      = 1'b1;
        issue_is_coll = 1'b0;
      end
    end
  end

  assign q_coll_re    = issue_re && issue_is_coll;
  assign q_noncoll_re = issue_re && !issue_is_coll;

  // Pipeline Register Update
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pipe_valid_q   <= 1'b0;
      pipe_is_coll_q <= 1'b0;
    end else if (!soft_rst_n_i) begin
      pipe_valid_q <= 1'b0;
    end else if (can_issue) begin
      // Accept new request (or bubble) only when pipeline moves
      pipe_valid_q   <= issue_re;
      pipe_is_coll_q <= issue_is_coll;
    end
  end


  // =========================================================================
  // 2. Dispatch Logic (Stage 2)
  // =========================================================================

  // Data Mux: Priority to Skid Buffer (Oldest Data)
  // If Skid is valid, we MUST try to send it. Pipeline data waits (or fills skid).
  assign data_ready_mux   = skid_valid_q || pipe_valid_q;
  assign data_payload_mux = skid_valid_q ? skid_data_q : (pipe_is_coll_q ? q_coll_rdata : q_noncoll_rdata);
  assign data_is_coll_mux = skid_valid_q ? skid_is_coll_q : pipe_is_coll_q;

  // Bubble Filtering:
  // - Coll tasks are always valid.
  // - Non-Coll tasks check the embedded 'valid' bit.
  assign is_real_task     = data_is_coll_mux || data_payload_mux.valid;

  // Find First Ready CDU (Combinational)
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

  // Dispatch Action
  always_comb begin
    dispatch_success = 1'b0;
    cdu_valid_o      = '0;
    cdu_task_o       = {NUM_CDUS{cdu_task_t'(0)}};

    if (data_ready_mux) begin
      if (!is_real_task) begin
        // Case A: Bubble. Drop it silently. Success.
        dispatch_success = 1'b1;
      end else if (any_cdu_ready) begin
        // Case B: Real Task & CDU Ready. Send it. Success.
        cdu_valid_o[target_cdu] = 1'b1;
        cdu_task_o[target_cdu]  = data_payload_mux;
        dispatch_success        = 1'b1;
      end
      // Case C: Real Task & CDU Busy. Stall. dispatch_success = 0.
    end
  end

  // =========================================================================
  // 3. Skid Buffer Management
  // =========================================================================
  // Robust back-pressure handling logic
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      skid_valid_q   <= 1'b0;
      skid_data_q    <= '0;
      skid_is_coll_q <= 1'b0;
    end else if (!soft_rst_n_i) begin
      skid_valid_q <= 1'b0;
    end else begin
      if (dispatch_success) begin
        if (skid_valid_q && pipe_valid_q) begin
          // Drained Skid, but Pipe fills the slot
          skid_valid_q   <= 1'b1;
          skid_data_q    <= (pipe_is_coll_q ? q_coll_rdata : q_noncoll_rdata);
          skid_is_coll_q <= pipe_is_coll_q;
        end else begin
          // Drained Skid (no pipe) OR Passed Pipe directly (skid was empty)
          skid_valid_q <= 1'b0;
        end
      end else begin
        // Dispatch Failed (Stall).
        if (pipe_valid_q && !skid_valid_q) begin
          // Incoming Pipe data hits wall -> Save to Skid
          skid_valid_q   <= 1'b1;
          skid_data_q    <= (pipe_is_coll_q ? q_coll_rdata : q_noncoll_rdata);
          skid_is_coll_q <= pipe_is_coll_q;
        end
        // If Skid already valid, keep holding it.
      end
    end
  end

  // =========================================================================
  // Status Outputs
  // =========================================================================

  // Idle only when all queues empty AND pipeline/skid are drained
  assign idle_o = all_preds_done_i && 
                  q_coll_empty && q_noncoll_empty && 
                  !pipe_valid_q && !skid_valid_q &&
                  predictor_idle_i;

endmodule

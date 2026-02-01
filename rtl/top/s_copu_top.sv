// Implementation Stage: Optimized Integration
// =============================================================================
// File: s_copu_top.sv
// Description: S-COPU Accelerator Top Level - Double Predictor Architecture
//              - EXPLICIT Dual-Channel Interface for SAS.
//              - Integrates Prediction Subsystem, CHT Subsystem, Dispatcher, CDU.
//              - Managed by Global CSR via AXI4-Lite (Generic Bus).
// =============================================================================

`timescale 1ns / 1ps

module s_copu_top
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // 1. Host Interface (Input Stream) - DUAL CHANNEL
  // -------------------------------------------------------------------------
  input  logic          [1:0] rx_valid,
  output logic          [1:0] rx_ready,
  input  joint_angles_t [1:0] rx_data,

  // -------------------------------------------------------------------------
  // 2. Host Interface (Output Result) - DUAL CHANNEL
  // -------------------------------------------------------------------------
  output logic [1:0] valid_o,
  output logic [1:0] collision_o,
  output logic       busy_o,       // System Busy Summary

  // -------------------------------------------------------------------------
  // 3. Configuration Interface (Generic Bus)
  // -------------------------------------------------------------------------
  input  logic        scopu_en_i,
  input  logic        soft_rst_i,
  input  logic        cfg_en,
  input  logic        cfg_write_en,
  /* verilator lint_off UNUSEDSIGNAL */
  input  logic [31:0] cfg_addr,
  /* verilator lint_on UNUSEDSIGNAL */
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // Global Control & Status
  logic                               status_done;
  logic                               status_collision;
  logic                               cluster_busy;
  logic                               pipeline_rst_n;

  // Prediction Subsystem Interface
  logic        [            1:0]      pred_idle;
  logic                               active_channel;

  // Dispatcher Interface (From Active Channel)
  logic                               disp_q_coll_empty;
  cdu_task_t                          disp_q_coll_rdata;
  logic                               disp_q_coll_re;

  logic                               disp_q_noncoll_empty;
  cdu_task_t                          disp_q_noncoll_rdata;
  logic                               disp_q_noncoll_re;

  // CHT Memory Interface (3 Ports)
  // QUU Port (Muxed with Config)
  logic                               quu_req;
  logic                               quu_we;
  logic        [            2:0]      quu_bank;
  logic        [            8:0]      quu_addr;
  logic        [            7:0]      quu_wdata;
  logic        [            7:0]      quu_rdata;
  logic                               quu_grant;

  // Active/Shadow Ports
  logic        [PARALLELISM-1:0]      active_req;
  logic        [PARALLELISM-1:0][2:0] active_bank;
  logic        [PARALLELISM-1:0][8:0] active_addr;
  logic        [PARALLELISM-1:0]      active_grant;
  logic        [PARALLELISM-1:0][7:0] active_rdata;
  logic                               active_stall;

  logic        [PARALLELISM-1:0]      shadow_req;
  logic        [PARALLELISM-1:0][2:0] shadow_bank;
  logic        [PARALLELISM-1:0][8:0] shadow_addr;
  logic        [PARALLELISM-1:0]      shadow_grant;
  logic        [PARALLELISM-1:0][7:0] shadow_rdata;
  logic                               shadow_stall;

  // Batch Control
  logic                               batch_running;
  logic                               batch_start_pulse;

  // Dispatcher -> CDU Cluster Interface
  logic        [   NUM_CDUS-1:0]      cdu_task_valid;
  logic        [   NUM_CDUS-1:0]      cdu_core_ready;
  cdu_task_t   [   NUM_CDUS-1:0]      cdu_task_data;
  logic                               dispatcher_idle;

  // CDU -> Result Collector Interface
  logic        [   NUM_CDUS-1:0]      cdu_res_valid;
  cdu_result_t [   NUM_CDUS-1:0]      cdu_res_data;
  logic                               cdu_cluster_idle;

  // QUU <-> CDU Flow Control
  logic        [   NUM_CDUS-1:0]      quu_lane_ready;

  // CHT Config Muxing
  logic                               axi_cht_sel;
  logic                               mux_cht_req;
  logic                               mux_cht_we;
  logic        [            2:0]      mux_cht_bank;
  logic        [            8:0]      mux_cht_addr;
  logic        [            7:0]      mux_cht_wdata;
  logic                               mux_cht_grant;

  // Pulse logic
  logic                               tx_valid_q;

  // =========================================================================
  // Combinational Control Logic
  // =========================================================================
  always_comb begin
    pipeline_rst_n = !(soft_rst_i);
  end

  // Busy is summary of everything
  always_comb begin
    busy_o = batch_running || cluster_busy || !(&pred_idle) || !dispatcher_idle;
  end

  always_comb begin
    axi_cht_sel = cfg_en && cfg_write_en && (cfg_addr[15:12] == ADDR_BASE_CHT);
  end

  always_comb begin
    if (axi_cht_sel) begin
      mux_cht_req   = 1'b1;
      mux_cht_we    = 1'b1;
      mux_cht_bank  = cfg_addr[11:9];
      mux_cht_addr  = cfg_addr[8:0];
      mux_cht_wdata = cfg_wdata[7:0];
    end else begin
      mux_cht_req   = quu_req;
      mux_cht_we    = quu_we;
      mux_cht_bank  = quu_bank;
      mux_cht_addr  = quu_addr;
      mux_cht_wdata = quu_wdata;
    end
  end

  always_comb begin
    quu_grant = mux_cht_grant && !axi_cht_sel;
  end

  // Result Steering
  always_comb begin
    valid_o     = 2'b00;
    collision_o = 2'b00;

    // Broadcast result ONLY to the active channel's output port
    if ((status_done || status_collision) && !tx_valid_q) begin
      valid_o[active_channel]     = 1'b1;
      collision_o[active_channel] = status_collision;
    end
  end

  always_comb begin
    cfg_rdata = 32'h0;
  end

  // =========================================================================
  // Sequential Control Logic
  // =========================================================================

  // --- batch_running ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      batch_running <= 1'b0;
    end else if (!pipeline_rst_n) begin
      batch_running <= 1'b0;
    end else begin
      if (batch_start_pulse) batch_running <= 1'b1;
      else if (status_done || status_collision) batch_running <= 1'b0;
    end
  end

  // --- tx_valid_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) tx_valid_q <= 1'b0;
    else tx_valid_q <= status_done || status_collision;
  end

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================

  prediction_subsystem u_prediction_subsystem (
    .clk         (clk),
    .rst_n       (rst_n),
    .soft_rst_n_i(pipeline_rst_n),

    // Upstream (SAS) - Dual
    .sas_valid_i (rx_valid & {2{scopu_en_i}}),
    .sas_angles_i(rx_data),
    .sas_ready_o (rx_ready),

    // Downstream (Dispatcher)
    .disp_q_coll_empty_o(disp_q_coll_empty),
    .disp_q_coll_rdata_o(disp_q_coll_rdata),
    .disp_q_coll_re_i   (disp_q_coll_re),

    .disp_q_noncoll_empty_o(disp_q_noncoll_empty),
    .disp_q_noncoll_rdata_o(disp_q_noncoll_rdata),
    .disp_q_noncoll_re_i   (disp_q_noncoll_re),

    // CHT Interface
    .active_req_o  (active_req),
    .active_bank_o (active_bank),
    .active_addr_o (active_addr),
    .active_grant_i(active_grant),
    .active_rdata_i(active_rdata),
    .active_stall_i(active_stall),

    .shadow_req_o  (shadow_req),
    .shadow_bank_o (shadow_bank),
    .shadow_addr_o (shadow_addr),
    .shadow_grant_i(shadow_grant),
    .shadow_rdata_i(shadow_rdata),
    .shadow_stall_i(shadow_stall),

    // Config
    .cfg_we_i             (cfg_en && cfg_write_en && (cfg_addr[15:12] == ADDR_BASE_SGU)),
    .cfg_addr_i           (cfg_addr[11:0]),
    .cfg_wdata_i          (cfg_wdata),
    .cfg_shift_i          (2'd1),
    // Feedback
    .cdu_collision_found_i(status_collision),
    .cdu_idle_i           (cdu_cluster_idle),
    .active_channel_o     (active_channel),
    .predictor_idle_o     (pred_idle),
    .new_batch_start_o    (batch_start_pulse)
  );



  cht_memory_subsystem u_cht_mem (
    .clk  (clk),
    .rst_n(rst_n),

    // Port 1: QUU
    .quu_req_i  (mux_cht_req),
    .quu_we_i   (mux_cht_we),
    .quu_bank_i (mux_cht_bank),
    .quu_addr_i (mux_cht_addr),
    .quu_wdata_i(mux_cht_wdata),
    .quu_grant_o(mux_cht_grant),
    .quu_rdata_o(quu_rdata),

    // Port 2: Active CP
    .active_req_i  (active_req),
    .active_bank_i (active_bank),
    .active_addr_i (active_addr),
    .active_grant_o(active_grant),
    .active_rdata_o(active_rdata),
    .active_stall_o(active_stall),

    // Port 3: Shadow CP
    .shadow_req_i  (shadow_req),
    .shadow_bank_i (shadow_bank),
    .shadow_addr_i (shadow_addr),
    .shadow_grant_o(shadow_grant),
    .shadow_rdata_o(shadow_rdata),
    .shadow_stall_o(shadow_stall)
  );

  dispatcher_unit u_dispatcher (
    .clk         (clk),
    .rst_n       (rst_n),
    .soft_rst_n_i(pipeline_rst_n),

    .all_preds_done_i(pred_idle[active_channel]),
    .predictor_idle_i(pred_idle[active_channel]),  // Use active channel status

    // Queue Read Interface
    .q_coll_empty_i(disp_q_coll_empty),
    .q_coll_rdata_i(disp_q_coll_rdata),
    .q_coll_re_o   (disp_q_coll_re),

    .q_noncoll_empty_i    (disp_q_noncoll_empty),
    .q_noncoll_prog_full_i(1'b0),
    .q_noncoll_rdata_i    (disp_q_noncoll_rdata),
    .q_noncoll_re_o       (disp_q_noncoll_re),

    .cdu_ready_i(cdu_core_ready),
    .cdu_task_o (cdu_task_data),
    .cdu_valid_o(cdu_task_valid),
    .idle_o     (dispatcher_idle)
  );

  cdu_cluster_top u_cdu_cluster (
    .clk           (clk),
    .rst_n         (rst_n),
    .soft_rst_n_i  (pipeline_rst_n),
    .cdu_valid_i   (cdu_task_valid),
    .cdu_task_i    (cdu_task_data),
    .cdu_ready_o   (cdu_core_ready),
    .result_valid_o(cdu_res_valid),
    .result_data_o (cdu_res_data),
    .result_ready_i(quu_lane_ready),
    .idle_o        (cdu_cluster_idle),
    .cfg_we_i      (cfg_en && cfg_write_en && (cfg_addr[15:12] == ADDR_BASE_CDU)),
    .cfg_addr_i    (cfg_addr[DEM_ADDR_W+1:2]),
    .cfg_data_i    (cfg_wdata[OCT_CFG_DATA_WIDTH-1:0])
  );

  quu u_quu (
    .clk              (clk),
    .rst_n            (rst_n),
    .soft_rst_n_i     (pipeline_rst_n),
    .lane_valid_i     (cdu_res_valid),
    .cdu_result_i     (cdu_res_data),
    .cfg_prob_thresh_i(16'd32768),
    .cht_req_o        (quu_req),
    .cht_we_o         (quu_we),
    .cht_bank_o       (quu_bank),
    .cht_addr_o       (quu_addr),
    .cht_wdata_o      (quu_wdata),
    .cht_rdata_i      (quu_rdata),
    .cht_grant_i      (quu_grant_gated),
    .lane_ready_o     (quu_lane_ready)
  );

  result_collector u_result_collector (
    .clk             (clk),
    .rst_n           (rst_n),
    .soft_rst_n_i    (pipeline_rst_n),
    .batch_start_i   (batch_start_pulse),
    .all_tasks_sent_i(pred_idle[active_channel] && dispatcher_idle),
    .cdu_idle_i      (cdu_cluster_idle),
    .cdu_valid_i     (cdu_res_valid),
    .cdu_result_i    (cdu_res_data),
    .irq_done_o      (status_done),
    .final_result_o  (status_collision),
    .is_busy_o       (cluster_busy)
  );

endmodule

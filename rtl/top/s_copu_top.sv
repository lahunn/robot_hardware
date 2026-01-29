// Implementation Stage: Optimized Integration
// =============================================================================
// File: s_copu_top.sv
// Description: S-COPU Accelerator Top Level - Final Architecture
// Notes:
// - Integrates SGU, Predictor, Dispatcher, and CDU Cluster.
// - Features centralized result collection (moved to Top Level).
// - Managed by Global CSR via AXI4-Lite (simplified to Generic Bus here).
// =============================================================================

`timescale 1ns / 1ps

module s_copu_top
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // 1. Host Interface (Input Stream)
  // -------------------------------------------------------------------------
  input  logic          rx_valid,
  output logic          rx_ready,
  input  joint_angles_t rx_data,

  // -------------------------------------------------------------------------
  // 2. Host Interface (Output Result)
  // -------------------------------------------------------------------------
  output logic valid_o,
  output logic collision_o,
  output logic busy_o,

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

  // SGU -> Predictor Interface
  logic                               sgu_valid;
  logic                               sgu_ready;
  sphere_geo_t [PARALLELISM-1:0]      sgu_spheres;
  logic                               sgu_idle;
  logic                               sgu_angles_ready;

  // Batch Control
  logic                               batch_running;
  logic                               batch_start_pulse;

  // Predictor -> Dispatcher Interface
  logic                               q_coll_we;
  cdu_task_t                          q_coll_wdata;
  logic                               q_coll_full;
  logic                               q_noncoll_we;
  cdu_task_t   [PARALLELISM-1:0]      q_noncoll_wdata;
  logic                               q_noncoll_full;
  logic                               predictor_idle;
  logic                               dispatcher_idle;

  // Dispatcher -> CDU Cluster Interface
  logic        [   NUM_CDUS-1:0]      cdu_task_valid;
  logic        [   NUM_CDUS-1:0]      cdu_core_ready;
  cdu_task_t   [   NUM_CDUS-1:0]      cdu_task_data;

  // CDU -> Result Collector Interface
  logic        [   NUM_CDUS-1:0]      cdu_res_valid;
  cdu_result_t [   NUM_CDUS-1:0]      cdu_res_data;
  logic                               cdu_cluster_idle;

  // Predictor -> CHT Memory (Read Ports)
  logic        [PARALLELISM-1:0]      pred_lane_req;
  logic        [PARALLELISM-1:0][2:0] pred_lane_bank;
  logic        [PARALLELISM-1:0][8:0] pred_lane_addr;
  logic        [PARALLELISM-1:0]      pred_lane_grant;
  logic        [PARALLELISM-1:0][7:0] pred_lane_rdata;

  // QUU -> CHT Memory (RMW Port)
  logic                               quu_req;
  logic                               quu_we;
  logic        [            2:0]      quu_bank;
  logic        [            8:0]      quu_addr;
  logic        [            7:0]      quu_wdata;
  logic        [            7:0]      quu_rdata;
  logic                               quu_grant_gated;

  // CHT Memory Arbitration & Muxing
  logic                               axi_cht_sel;
  logic                               mux_cht_req;
  logic                               mux_cht_we;
  logic        [            2:0]      mux_cht_bank;
  logic        [            8:0]      mux_cht_addr;
  logic        [            7:0]      mux_cht_wdata;
  logic                               mux_cht_grant;

  // QUU <-> CDU Flow Control
  logic        [NUM_CDUS-1:0]         quu_lane_ready;

  // Pulse logic
  logic                               tx_valid_q;

  // =========================================================================
  // Combinational Control Logic
  // =========================================================================
  always_comb begin
    pipeline_rst_n = !(soft_rst_i);
  end

  always_comb begin
    rx_ready = sgu_angles_ready;
  end

  always_comb begin
    busy_o = batch_running || cluster_busy || !sgu_idle || !predictor_idle || !dispatcher_idle;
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
    quu_grant_gated = mux_cht_grant && !axi_cht_sel;
  end

  always_comb begin
    batch_start_pulse = (rx_valid && sgu_angles_ready) && !batch_running;
  end

  always_comb begin
    valid_o = (status_done || status_collision) && !tx_valid_q;
  end

  always_comb begin
    collision_o = status_collision;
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

  sphere_gen_top u_sgu (
    .clk           (clk),
    .rst_n         (rst_n),
    .soft_rst_n_i  (pipeline_rst_n),
    .cfg_we_i      (cfg_en && cfg_write_en && (cfg_addr[15:12] == ADDR_BASE_SGU)),
    .cfg_addr_i    (cfg_addr[11:0]),
    .cfg_wdata_i   (cfg_wdata),
    .angles_valid_i(rx_valid && scopu_en_i),
    .angles_ready_o(sgu_angles_ready),
    .angles_data_i (rx_data),
    .sphere_valid_o(sgu_valid),
    .ready_i       (sgu_ready),
    .sphere_data_o (sgu_spheres),
    .is_idle_o     (sgu_idle)
  );

  predictor_subsystem u_predictor (
    .clk              (clk),
    .rst_n            (rst_n),
    .soft_rst_n_i     (pipeline_rst_n),
    .cfg_shift_i      (2'd1),
    .lane_req_o       (pred_lane_req),
    .lane_bank_o      (pred_lane_bank),
    .lane_addr_o      (pred_lane_addr),
    .lane_grant_i     (pred_lane_grant),
    .cht_rdata_i      (pred_lane_rdata),
    .sgu_valid_i      (sgu_valid),
    .sgu_ready_o      (sgu_ready),
    .sgu_data_i       (sgu_spheres),
    .q_coll_we_o      (q_coll_we),
    .q_coll_wdata_o   (q_coll_wdata),
    .q_coll_full_i    (q_coll_full),
    .q_noncoll_we_o   (q_noncoll_we),
    .q_noncoll_wdata_o(q_noncoll_wdata),
    .q_noncoll_full_i (q_noncoll_full),
    .idle_o           (predictor_idle)
  );

  cht_memory_controller u_cht_mem (
    .clk         (clk),
    .rst_n       (rst_n),
    .quu_req_i   (mux_cht_req),
    .quu_we_i    (mux_cht_we),
    .quu_bank_i  (mux_cht_bank),
    .quu_addr_i  (mux_cht_addr),
    .quu_wdata_i (mux_cht_wdata),
    .quu_grant_o (mux_cht_grant),
    .quu_rdata_o (quu_rdata),
    .lane_req_i  (pred_lane_req),
    .lane_bank_i (pred_lane_bank),
    .lane_addr_i (pred_lane_addr),
    .lane_grant_o(pred_lane_grant),
    .lane_rdata_o(pred_lane_rdata)
  );

  dispatcher_unit u_dispatcher (
    .clk                  (clk),
    .rst_n                (rst_n),
    .soft_rst_n_i         (pipeline_rst_n),
    .all_preds_done_i     (sgu_idle),
    .predictor_idle_i     (predictor_idle),
    .q_coll_we_i          (q_coll_we),
    .q_coll_wdata_i       (q_coll_wdata),
    .q_coll_full_o        (q_coll_full),
    .q_noncoll_we_i       (q_noncoll_we),
    .q_noncoll_wdata_i    (q_noncoll_wdata),
    .q_noncoll_full_o     (q_noncoll_full),
    .q_noncoll_prog_full_o(  /* unused */),
    .cdu_ready_i          (cdu_core_ready),
    .cdu_task_o           (cdu_task_data),
    .cdu_valid_o          (cdu_task_valid),
    .idle_o               (dispatcher_idle)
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
    .all_tasks_sent_i(sgu_idle && dispatcher_idle),
    .cdu_idle_i      (cdu_cluster_idle),
    .cdu_valid_i     (cdu_res_valid),
    .cdu_result_i    (cdu_res_data),
    .irq_done_o      (status_done),
    .final_result_o  (status_collision),
    .is_busy_o       (cluster_busy)
  );

endmodule

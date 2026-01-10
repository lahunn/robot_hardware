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
  input  logic                rx_valid,
  output logic                rx_ready,
  input  joint_angles_t       rx_data,
  input  logic          [7:0] rx_user,

  // -------------------------------------------------------------------------
  // 2. Host Interface (Output Result)
  // -------------------------------------------------------------------------
  output logic                tx_valid,
  input  logic                tx_ready,
  output result_t             tx_data,
  output logic          [7:0] tx_user,
  output logic                irq_o,

  // -------------------------------------------------------------------------
  // 3. Configuration Interface (Generic Bus)
  // -------------------------------------------------------------------------
  input  logic        cfg_write_en,
  input  logic [31:0] cfg_addr,
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata
);

  // =========================================================================
  // Internal Signals
  // =========================================================================

  // Global Control/Status
  logic                           scopu_en;
  logic                           soft_rst;
  logic                           cht_update_mode;
  logic                           status_done;
  logic                           status_collision;
  logic                           cluster_busy;

  // Inter-module Signals
  // SGU -> Predictor
  logic                           sgu_valid;
  logic                           sgu_ready;
  sphere_geo_t [PARALLELISM-1:0]  sgu_spheres;
  logic                           all_preds_done_pulse;
  logic                           all_preds_done_latch;

  // Input & Batch Signals
  logic                           sgu_angles_ready;
  logic                           batch_running;
  logic                           batch_start_pulse;
  
  // Fail-Fast Signals
  logic                           pipeline_rst_n;

  // Dispatcher -> CDU Cluster (and Collector)
  logic        [NUM_CDUS-1:0]     cdu_task_valid;
  logic        [NUM_CDUS-1:0]     cdu_core_ready;
  cdu_task_t   [NUM_CDUS-1:0]     cdu_task_data;

  // CDU Cluster -> Result Collector
  logic        [NUM_CDUS-1:0]     cdu_res_valid;
  cdu_result_t [NUM_CDUS-1:0]     cdu_res_data;

  // -------------------------------------------------------------------------
  // Fail-Fast & Pipeline Control Logic
  // -------------------------------------------------------------------------
  assign pipeline_rst_n  = rst_n && !soft_rst && !status_collision;

  // -------------------------------------------------------------------------
  // Input Connection (Direct to SGU/FK Engine)
  // -------------------------------------------------------------------------
  assign rx_ready = sgu_angles_ready;

  // Sideband is hardwired to 0 as internal FIFO no longer tracks it.
  assign tx_user = 8'd0;

  // -------------------------------------------------------------------------
  // Batch Control Logic
  // -------------------------------------------------------------------------
  // Start a new batch when we accept a new valid input and weren't running.
  assign batch_start_pulse = (rx_valid && sgu_angles_ready) && !batch_running;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      batch_running <= 1'b0;
    end else begin
      if (batch_start_pulse) 
        batch_running <= 1'b1;
      else if (status_done || status_collision) // End batch on Done OR Collision
        batch_running <= 1'b0;
    end
  end

  // Latch the EOF signal. With distributed FIFO, we assume a pulse from SGU 
  // indicates a pose completion.
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) 
      all_preds_done_latch <= 1'b0;
    else if (batch_start_pulse) 
      all_preds_done_latch <= 1'b0; 
    else if (all_preds_done_pulse)
      all_preds_done_latch <= 1'b1;
  end

  // Predictor -> Dispatcher
  logic                           q_coll_we;
  cdu_task_t                      q_coll_wdata;
  logic                           q_coll_full;
  logic                           q_noncoll_we;
  cdu_task_t [3:0]                q_noncoll_wdata;
  logic                           q_noncoll_full;
  logic                           q_noncoll_prog_full;
  logic                           predictor_idle;
  logic                           dispatcher_idle;
  
  // Config Readback
  logic [31:0] rdata_csr;

  // -------------------------------------------------------------------------
  // CHT Subsystem Signals
  // -------------------------------------------------------------------------
  
  // Predictor -> CHT Mem (Read Ports)
  logic [3:0]      pred_lane_req;
  logic [3:0][2:0] pred_lane_bank;
  logic [3:0][8:0] pred_lane_addr;
  logic [3:0]      pred_lane_grant;
  logic [3:0][7:0] pred_lane_rdata;

  // QUU -> CHT Mem (RMW Port)
  logic            quu_req;
  logic            quu_we;
  logic [2:0]      quu_bank;
  logic [8:0]      quu_addr;
  logic [7:0]      quu_wdata;
  logic [7:0]      quu_rdata;
  logic            quu_grant_gated; // To QUU

  // CHT Mem Port 1 MUX (AXI vs QUU)
  logic            axi_cht_sel;
  logic            mux_cht_req;
  logic            mux_cht_we;
  logic [2:0]      mux_cht_bank;
  logic [8:0]      mux_cht_addr;
  logic [7:0]      mux_cht_wdata;
  logic            mux_cht_grant;

  // QUU <-> CDU Flow Control
  logic [3:0]      quu_lane_ready;

  // AXI Write Detection for CHT (Region 0x3000)
  assign axi_cht_sel = cfg_write_en && (cfg_addr[15:12] == 4'h3);

  // MUX Logic: AXI overrides QUU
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

  // Grant Routing
  // Only give grant to QUU if AXI is NOT selecting it
  assign quu_grant_gated = mux_cht_grant && !axi_cht_sel;


  // =========================================================================
  // Module Instantiation
  // =========================================================================

  // -------------------------------------------------------------------------
  // 0. Global CSR
  // -------------------------------------------------------------------------
  global_csr u_global_csr (
    .clk        (clk),
    .rst_n      (rst_n), // Keep CSR alive
    .csr_we_i   (cfg_write_en && (cfg_addr[15:12] == 4'h0)),
    .csr_addr_i (cfg_addr[11:0]),
    .csr_wdata_i(cfg_wdata),
    .csr_rdata_o(rdata_csr),

    .soft_rst_o  (soft_rst),
    .scopu_en_o  (scopu_en),
    .cht_update_o(cht_update_mode),
    .irq_o       (irq_o),

    .status_busy_i     (cluster_busy || batch_running),
    .status_done_i     (status_done),
    .status_collision_i(status_collision),
    .status_error_i    (1'b0),

    .res_valid_i    (status_done || status_collision),
    .res_sphere_id_i(6'd0)
  );

  // -------------------------------------------------------------------------
  // 1. Sphere Generation Unit (SGU)
  // -------------------------------------------------------------------------
  sphere_gen_top u_sgu (
    .clk  (clk),
    .rst_n(pipeline_rst_n), // Reset on collision

    .cfg_we_i   (cfg_write_en && (cfg_addr[15:12] == 4'h1)),
    .cfg_addr_i (cfg_addr[11:0]),
    .cfg_wdata_i(cfg_wdata),

    .angles_valid_i(rx_valid && scopu_en), 
    .angles_ready_o(sgu_angles_ready),                 
    .angles_data_i (rx_data),

    .sphere_valid_o(sgu_valid),
    .ready_i       (sgu_ready),
    .sphere_data_o (sgu_spheres),
    .all_preds_done_o(all_preds_done_pulse)
  );

  // -------------------------------------------------------------------------
  // 2. Collision Predictor
  // -------------------------------------------------------------------------
  predictor_subsystem u_predictor (
    .clk  (clk),
    .rst_n(pipeline_rst_n), 

    .cfg_shift_i   (2'd1), 
    
    // CHT Interface
    .lane_req_o    (pred_lane_req),
    .lane_bank_o   (pred_lane_bank),
    .lane_addr_o   (pred_lane_addr),
    .lane_grant_i  (pred_lane_grant),
    .cht_rdata_i   (pred_lane_rdata),

    .sgu_valid_i(sgu_valid),
    .sgu_ready_o(sgu_ready),
    .sgu_data_i (sgu_spheres),

    .q_coll_we_o   (q_coll_we),
    .q_coll_wdata_o(q_coll_wdata),
    .q_coll_full_i (q_coll_full),

    .q_noncoll_we_o      (q_noncoll_we),
    .q_noncoll_wdata_o   (q_noncoll_wdata),
    .q_noncoll_full_i    (q_noncoll_full),
    .idle_o              (predictor_idle)
  );

  // -------------------------------------------------------------------------
  // 3. CHT Memory Controller
  // -------------------------------------------------------------------------
  cht_memory_controller u_cht_mem (
    .clk          (clk),
    .rst_n        (rst_n), // Persistent memory

    // Port 1: QUU / AXI (Priority)
    .quu_req_i    (mux_cht_req),
    .quu_we_i     (mux_cht_we),
    .quu_bank_i   (mux_cht_bank),
    .quu_addr_i   (mux_cht_addr),
    .quu_wdata_i  (mux_cht_wdata),
    .quu_grant_o  (mux_cht_grant),
    .quu_rdata_o  (quu_rdata),

    // Port 2: Predictor Lanes
    .lane_req_i   (pred_lane_req),
    .lane_bank_i  (pred_lane_bank),
    .lane_addr_i  (pred_lane_addr),
    .lane_grant_o (pred_lane_grant),
    .lane_rdata_o (pred_lane_rdata)
  );

  // -------------------------------------------------------------------------
  // 4. Dispatcher Unit
  // -------------------------------------------------------------------------
  dispatcher_unit u_dispatcher (
    .clk             (clk),
    .rst_n           (pipeline_rst_n), 
    .global_stop     (1'b0),
    .all_preds_done_i(all_preds_done_latch),
    .predictor_idle_i(predictor_idle),

    .q_coll_we_i   (q_coll_we),
    .q_coll_wdata_i(q_coll_wdata),
    .q_coll_full_o (q_coll_full),

    .q_noncoll_we_i       (q_noncoll_we),
    .q_noncoll_wdata_i    (q_noncoll_wdata),
    .q_noncoll_full_o     (q_noncoll_full),
    .q_noncoll_prog_full_o(q_noncoll_prog_full),

    .cdu_ready_i(cdu_core_ready),
    .cdu_task_o (cdu_task_data),
    .cdu_valid_o(cdu_task_valid),
    .idle_o     (dispatcher_idle) 
  );

  // -------------------------------------------------------------------------
  // 5. CDU Cluster (Pure Calculation)
  // -------------------------------------------------------------------------
  cdu_cluster_top u_cdu_cluster (
    .clk        (clk),
    .rst_n      (pipeline_rst_n), 

    .cdu_valid_i(cdu_task_valid),
    .cdu_task_i (cdu_task_data),
    .cdu_ready_o(cdu_core_ready),

    .result_valid_o(cdu_res_valid), 
    .result_data_o (cdu_res_data), 
    .result_ready_i(quu_lane_ready), // Backpressure from QUU

    .cfg_we_i  (cfg_write_en && (cfg_addr[15:12] == 4'h2)),
    .cfg_addr_i(cfg_addr[9:2]),
    .cfg_data_i(cfg_wdata[23:0])
  );

  // -------------------------------------------------------------------------
  // 6. Query Update Unit (QUU)
  // -------------------------------------------------------------------------
  quu u_quu (
    .clk              (clk),
    .rst_n            (pipeline_rst_n),
    
    .lane_valid_i     (cdu_res_valid),
    .cdu_result_i     (cdu_res_data),
    
    .cfg_prob_thresh_i(16'd32768), // 50% Safe Update Probability (Example)
    .global_stop      (1'b0),

    .cht_req_o        (quu_req),
    .cht_we_o         (quu_we),
    .cht_bank_o       (quu_bank),
    .cht_addr_o       (quu_addr),
    .cht_wdata_o      (quu_wdata),
    .cht_rdata_i      (quu_rdata),
    .cht_grant_i      (quu_grant_gated),

    .lane_ready_o     (quu_lane_ready),
    .error_overflow_o ()
  );

  // -------------------------------------------------------------------------
  // 7. Result Collector (Top-Level)
  // -------------------------------------------------------------------------
  result_collector u_result_collector (
    .clk             (clk),
    .rst_n           (rst_n), 
    
    .batch_start_i   (batch_start_pulse),
    .dispatches_i    (cdu_task_valid & cdu_core_ready),
    .all_tasks_sent_i(dispatcher_idle && all_preds_done_latch), 
    
    .cdu_valid_i     (cdu_res_valid),
    .cdu_result_i    (cdu_res_data),
    
    .irq_done_o      (status_done),
    .final_result_o  (status_collision),
    .is_busy_o       (cluster_busy)
  );

  // -------------------------------------------------------------------------
  // 6. Final Output Stage
  // -------------------------------------------------------------------------
  // Report DONE immediately if collision detected (Fail-Fast)
  assign tx_valid = status_done || status_collision;
  assign tx_data.collision = status_collision;
  assign tx_data.padding   = 31'd0;

  // Readback
  assign cfg_rdata = (cfg_addr[15:12] == 4'h0) ? rdata_csr : 32'h0;

endmodule

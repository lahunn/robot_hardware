// Implementation Stage: Optimized Integration
// =============================================================================
// File: s_copu_top.sv
// Description: S-COPU Accelerator Top Level - Final Architecture
// Notes:
// - Integrates SGU, Predictor, Dispatcher, and CDU Cluster.
// - Features centralized result collection within the CDU Cluster.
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

  // Latch the EOF signal from SGU for the duration of the batch
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) 
      all_preds_done_latch <= 1'b0;
    else if (rx_valid && rx_ready)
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

  // Dispatcher -> CDU Cluster
  logic        [NUM_CDUS-1:0]     cdu_task_valid;
  logic        [NUM_CDUS-1:0]     cdu_core_ready;
  cdu_task_t   [NUM_CDUS-1:0]     cdu_task_data;

  // User sideband passthrough
  logic [7:0] tx_user_q;
  always_ff @(posedge clk) if (rx_valid && rx_ready) tx_user_q <= rx_user;
  assign tx_user = tx_user_q;

  // Config Readback
  logic [31:0] rdata_csr;

  // =========================================================================
  // Module Instantiation
  // =========================================================================

  // -------------------------------------------------------------------------
  // 0. Global CSR (0x0000 - 0x0FFF)
  // -------------------------------------------------------------------------
  global_csr u_global_csr (
    .clk        (clk),
    .rst_n      (rst_n),
    .csr_we_i   (cfg_write_en && (cfg_addr[15:12] == 4'h0)),
    .csr_addr_i (cfg_addr[11:0]),
    .csr_wdata_i(cfg_wdata),
    .csr_rdata_o(rdata_csr),

    .soft_rst_o  (soft_rst),
    .scopu_en_o  (scopu_en),
    .cht_update_o(cht_update_mode),
    .irq_o       (irq_o),

    .status_busy_i     (cluster_busy),
    .status_done_i     (status_done),
    .status_collision_i(status_collision),
    .status_error_i    (1'b0),

    .res_valid_i    (status_done),
    .res_sphere_id_i(6'd0)
  );

  // -------------------------------------------------------------------------
  // 1. Sphere Generation Unit (SGU) (0x1000 - 0x1FFF)
  // -------------------------------------------------------------------------
  sphere_gen_top u_sgu (
    .clk  (clk),
    .rst_n(rst_n && !soft_rst),

    .cfg_we_i   (cfg_write_en && (cfg_addr[15:12] == 4'h1)),
    .cfg_addr_i (cfg_addr[11:0]),
    .cfg_wdata_i(cfg_wdata),

    .angles_valid_i(rx_valid && scopu_en),
    .angles_ready_o(rx_ready),
    .angles_data_i (rx_data),

    .sphere_valid_o(sgu_valid),
    .ready_i       (sgu_ready),
    .sphere_data_o (sgu_spheres),
    .all_preds_done_o(all_preds_done_pulse)
  );

  // -------------------------------------------------------------------------
  // 2. Collision Predictor (0x3000 - 0x3FFF)
  // -------------------------------------------------------------------------
  // Map cfg port to update port for CHT maintenance
  predictor_subsystem u_predictor (
    .clk  (clk),
    .rst_n(rst_n && !soft_rst),

    .cfg_shift_i   (2'd1), // Default shift S=1
    .update_we_i   (cfg_write_en && (cfg_addr[15:12] == 4'h3)),
    .update_bank_i (cfg_addr[11:9]),
    .update_addr_i (cfg_addr[8:0]),
    .update_wdata_i(cfg_wdata[7:0]),

    .sgu_valid_i(sgu_valid),
    .sgu_ready_o(sgu_ready),
    .sgu_data_i (sgu_spheres),

    .q_coll_we_o   (q_coll_we),
    .q_coll_wdata_o(q_coll_wdata),
    .q_coll_full_i (q_coll_full),

    .q_noncoll_we_o      (q_noncoll_we),
    .q_noncoll_wdata_o   (q_noncoll_wdata),
    .q_noncoll_full_i    (q_noncoll_full)
  );

    // Dispatcher signals

    logic                           dispatcher_idle;

  

    // -------------------------------------------------------------------------

    // 3. Dispatcher Unit

    // -------------------------------------------------------------------------

    dispatcher_unit u_dispatcher (

      .clk             (clk),

      .rst_n           (rst_n && !soft_rst),

      .global_stop     (1'b0), // Not implemented

      .all_preds_done_i(all_preds_done_latch),

  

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

    // 4. CDU Cluster (0x2000 - 0x2FFF)

    // -------------------------------------------------------------------------

    cdu_cluster_top u_cdu_cluster (

      .clk        (clk),

      .rst_n      (rst_n && !soft_rst),

  

      .batch_start_i   (rx_valid && rx_ready), // Pulse on new pose

      .all_preds_done_i(dispatcher_idle),

      .cluster_idle_o  (cluster_busy), 

   // Note: inverted meaning in cluster output
    .collision_o     (status_collision),
    .done_o          (status_done),

    .cdu_valid_i(cdu_task_valid),
    .cdu_task_i (cdu_task_data),
    .cdu_ready_o(cdu_core_ready),

    .cfg_we_i  (cfg_write_en && (cfg_addr[15:12] == 4'h2)),
    .cfg_addr_i(cfg_addr[7:0]),
    .cfg_data_i(cfg_wdata[23:0])
  );

  // -------------------------------------------------------------------------
  // 5. Final Output Stage
  // -------------------------------------------------------------------------
  assign tx_valid = status_done;
  assign tx_data.collision = status_collision;
  assign tx_data.padding   = 31'd0;

  // Readback
  assign cfg_rdata = (cfg_addr[15:12] == 4'h0) ? rdata_csr : 32'h0;

endmodule


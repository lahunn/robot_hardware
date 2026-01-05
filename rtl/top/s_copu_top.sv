// Implementation Stage: Functional
// =============================================================================
// File: s_copu_top.sv
// Description: S-COPU Accelerator Top Level
// Architecture: Generate-then-Predict Flow with Global Early Exit
// Notes:
// - Instantiates SGU, Predictor, Dispatcher, CDU Cluster, Result Collector
// - Imports scopu_pkg for all packet types and constants
// - Imports fixed_point_pkg for any top-level arithmetic needs
// =============================================================================

`timescale 1ns / 1ps

module s_copu_top
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // 1. Host Interface (Input Stream)
  // Stream of Robot Joint Angles
  // -------------------------------------------------------------------------
  input  logic                rx_valid,
  output logic                rx_ready,
  input  joint_angles_t       rx_data,
  input  logic          [7:0] rx_user,

  // -------------------------------------------------------------------------
  // 2. Host Interface (Output Result)
  // -------------------------------------------------------------------------
  output logic          tx_valid,
  input  logic          tx_ready,
  output result_t       tx_data,
  output logic    [7:0] tx_user,
  output logic          irq_o,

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
  logic                           global_stop;
  logic                           status_done;
  logic                           status_busy;

  // Inter-module Signals
  // SGU -> Predictor
  logic                           sgu_valid;
  logic                           sgu_ready;
  sphere_geo_t [ PARALLELISM-1:0] sgu_spheres;

  // Predictor -> Dispatcher
  logic                           q_coll_we;
  cdu_task_t                      q_coll_wdata;
  logic                           q_coll_full;

  // Dispatcher -> CDU Cluster
  logic        [    NUM_CDUS-1:0] cdu_task_valid;
  logic        [    NUM_CDUS-1:0] cdu_core_ready;
  cdu_task_t   [    NUM_CDUS-1:0] cdu_task_data;

  // CDU -> Result Collector
  logic        [    NUM_CDUS-1:0] cdu_res_valid;
  logic        [    NUM_CDUS-1:0] cdu_res_collision;
  logic        [SPHERE_IDX_W-1:0] cdu_res_sphere_id [NUM_CDUS-1:0];

  // Config Readback Mux
  logic        [            31:0] rdata_csr;
  logic        [            31:0] rdata_sgu;
  logic        [            31:0] rdata_dem;
  logic        [            31:0] rdata_cht;

  // =========================================================================
  // Module Instantiation
  // =========================================================================

  // -------------------------------------------------------------------------
  // Subsystem 0: Global CSR (0x0000 - 0x0FFF)
  // -------------------------------------------------------------------------
  logic                           csr_sel;
  assign csr_sel = (cfg_addr[31:12] == 20'h00000);

  global_csr u_global_csr (
    .clk        (clk),
    .rst_n      (rst_n),
    .csr_we_i   (cfg_write_en && csr_sel),
    .csr_addr_i (cfg_addr[11:0]),
    .csr_wdata_i(cfg_wdata),
    .csr_rdata_o(rdata_csr),

    .soft_rst_o  (soft_rst),
    .scopu_en_o  (scopu_en),
    .cht_update_o(cht_update_mode),
    .irq_o       (irq_o),

    .status_busy_i     (status_busy),
    .status_done_i     (status_done),
    .status_collision_i(tx_data.collision),
    .status_error_i    (1'b0),

    .res_valid_i    (tx_valid),
    .res_sphere_id_i(tx_data.padding[SPHERE_IDX_W-1:0])
  );

  // -------------------------------------------------------------------------
  // Subsystem 1: Sphere Generation Unit (SGU) (0x1000 - 0x1FFF)
  // -------------------------------------------------------------------------
  sphere_gen_top u_sgu (
    .clk  (clk),
    .rst_n(rst_n),

    .cfg_we_i   (cfg_write_en && (cfg_addr[31:12] == 20'h00001)),
    .cfg_addr_i (cfg_addr[11:0]),
    .cfg_wdata_i(cfg_wdata),

    .angles_valid_i(rx_valid),
    .angles_ready_o(rx_ready),
    .angles_data_i (rx_data),

    .sphere_valid_o(sgu_valid),
    .ready_i       (sgu_ready),
    .sphere_data_o (sgu_spheres)
  );

  // -------------------------------------------------------------------------
  // Subsystem 2: Speculative Predictor (SP) (0x3000 - 0x3FFF)
  // -------------------------------------------------------------------------
  predictor_subsystem u_predictor (
    .clk  (clk),
    .rst_n(rst_n),

    .cfg_we_i   (cfg_write_en && (cfg_addr[31:12] == 20'h00003)),
    .cfg_addr_i (cfg_addr[11:0]),
    .cfg_wdata_i(cfg_wdata),
    .cfg_rdata_o(rdata_cht),

    .sgu_valid_i(sgu_valid),
    .sgu_ready_o(sgu_ready),
    .sgu_data_i (sgu_spheres),

    .task_valid_o(q_coll_we),
    .task_ready_i(!q_coll_full),
    .task_data_o (q_coll_wdata)
  );

  // -------------------------------------------------------------------------
  // Subsystem 3: Speculative Dispatcher (Dispatcher Unit)
  // -------------------------------------------------------------------------
  dispatcher_unit u_dispatcher (
    .clk             (clk),
    .rst_n           (rst_n),
    .global_stop     (global_stop),
    .all_preds_done_i(1'b0),         // Placeholder

    .q_coll_we_i   (q_coll_we),
    .q_coll_wdata_i(q_coll_wdata),
    .q_coll_full_o (q_coll_full),

    .q_noncoll_we_i       (1'b0),  // Placeholder
    .q_noncoll_wdata_i    ('0),    // Placeholder
    .q_noncoll_full_o     (),
    .q_noncoll_prog_full_o(),

    .cdu_ready_i(cdu_core_ready),
    .cdu_task_o (cdu_task_data),
    .cdu_valid_o(cdu_task_valid)
  );

  // -------------------------------------------------------------------------
  // Subsystem 4: CDU Cluster (0x2000 - 0x2FFF)
  // -------------------------------------------------------------------------
  cdu_cluster_top u_cdu_cluster (
    .clk        (clk),
    .rst_n      (rst_n),
    .global_stop(global_stop),

    .cfg_write_en(cfg_write_en && (cfg_addr[31:12] == 20'h00002)),
    .cfg_addr    (cfg_addr[OCTREE_ADDR_WIDTH-1:0]),
    .cfg_wdata   (cfg_wdata),

    .task_valid_i(cdu_task_valid),
    .task_ready_o(cdu_core_ready),
    .task_data_i (cdu_task_data),

    .result_valid_o    (cdu_res_valid),
    .result_collision_o(cdu_res_collision),
    .result_sphere_id_o(cdu_res_sphere_id)
  );

  // -------------------------------------------------------------------------
  // Subsystem 5: Result Collector & Global Stop Logic
  // -------------------------------------------------------------------------
  result_collector u_result_collector (
    .clk                (clk),
    .rst_n              (rst_n),
    .cdu_res_valid_i    (cdu_res_valid),
    .cdu_res_collision_i(cdu_res_collision),
    .cdu_res_sphere_id_i(cdu_res_sphere_id),
    .tx_valid_o         (tx_valid),
    .tx_ready_i         (tx_ready),
    .tx_data_o          (tx_data),
    .irq_o              (),                   // Handled by global_csr
    .global_stop_o      (global_stop)
  );

  // Readback Mux
  always_comb begin
    case (cfg_addr[31:12])
      20'h00000: cfg_rdata = rdata_csr;
      20'h00003: cfg_rdata = rdata_cht;
      default:   cfg_rdata = 32'h0;
    endcase
  end

  assign tx_user     = rx_user;  // Transmit user tag

  // Busy/Done Logic (Placeholder)
  assign status_busy = sgu_valid || q_coll_we || (|cdu_task_valid);
  assign status_done = 1'b0;

endmodule

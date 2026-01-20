// Implementation Stage: Functional
// =============================================================================
// File: cdu_cluster_wrapper.sv
// Description: Wrapper connecting Dispatcher and CDU Cluster for Co-simulation
// =============================================================================

`timescale 1ns / 1ps

module cdu_cluster_wrapper
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Dispatcher Controls
  input  logic all_preds_done_i,
  input  logic predictor_idle_i,
  output logic dispatcher_idle_o,

  // Dispatcher Queue Write Interface
  input  logic      q_coll_we_i,
  input  cdu_task_t q_coll_wdata_i,
  output logic      q_coll_full_o,

  input  logic                        q_noncoll_we_i,
  input  cdu_task_t [PARALLELISM-1:0] q_noncoll_wdata_i,
  output logic                        q_noncoll_full_o,
  output logic                        q_noncoll_prog_full_o,

  // CDU Cluster Result Interface
  output logic        [3:0] result_valid_o,
  output cdu_result_t [3:0] result_data_o,
  input  logic        [3:0] result_ready_i,
  output logic              cluster_idle_o,

  // CDU Cluster Config Interface
  input logic        cfg_we_i,
  input logic [ 7:0] cfg_addr_i,
  input logic [23:0] cfg_data_i
);

  // =========================================================================
  // Internal Interconnect Signals
  // =========================================================================
  logic      [3:0] cdu_ready;
  cdu_task_t [3:0] cdu_task;
  logic      [3:0] cdu_valid;

  // =========================================================================
  // Dispatcher Instantiation
  // =========================================================================
  dispatcher_unit u_dispatcher (
    .clk                  (clk),
    .rst_n                (rst_n),
    .soft_rst_n_i         (soft_rst_n_i),
    .all_preds_done_i     (all_preds_done_i),
    .predictor_idle_i     (predictor_idle_i),
    .idle_o               (dispatcher_idle_o),
    .q_coll_we_i          (q_coll_we_i),
    .q_coll_wdata_i       (q_coll_wdata_i),
    .q_coll_full_o        (q_coll_full_o),
    .q_noncoll_we_i       (q_noncoll_we_i),
    .q_noncoll_wdata_i    (q_noncoll_wdata_i),
    .q_noncoll_full_o     (q_noncoll_full_o),
    .q_noncoll_prog_full_o(q_noncoll_prog_full_o),
    .cdu_ready_i          (cdu_ready),
    .cdu_task_o           (cdu_task),
    .cdu_valid_o          (cdu_valid)
  );

  // =========================================================================
  // CDU Cluster Instantiation
  // =========================================================================
  cdu_cluster_top u_cdu_cluster (
    .clk           (clk),
    .rst_n         (rst_n),
    .soft_rst_n_i  (soft_rst_n_i),
    .cdu_valid_i   (cdu_valid),
    .cdu_task_i    (cdu_task),
    .cdu_ready_o   (cdu_ready),
    .result_valid_o(result_valid_o),
    .result_data_o (result_data_o),
    .result_ready_i(result_ready_i),
    .idle_o        (cluster_idle_o),
    .cfg_we_i      (cfg_we_i),
    .cfg_addr_i    (cfg_addr_i),
    .cfg_data_i    (cfg_data_i)
  );

endmodule

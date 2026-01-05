// Implementation Stage: Functional
// =============================================================================
// File: cdu_cluster_top.sv
// Description: Cluster Wrapper for 4 parallel Collision Detection Units
// Project: S-COPU Hardware Accelerator
// Notes:
// - Manages PARALLELISM=4 CDU cores
// - Receives cdu_task_t packets via dispatcher
// - Aggregates results and reports collisions
// - Imports scopu_pkg (PARALLELISM, cdu_task_t, result_t)
// =============================================================================

`timescale 1ns / 1ps

module cdu_cluster_top
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic global_stop,

  // Configuration (Octree) - Broadcast to all cores
  input logic                         cfg_write_en,
  input logic [OCTREE_ADDR_WIDTH-1:0] cfg_addr,
  input logic [                 31:0] cfg_wdata,

  // Task Input (From Dispatcher - 4 lanes)
  input  logic      [NUM_CDUS-1:0] task_valid_i,
  output logic      [NUM_CDUS-1:0] task_ready_o,
  input  cdu_task_t [NUM_CDUS-1:0] task_data_i,

  // Results (To Result Collector)
  output logic [    NUM_CDUS-1:0] result_valid_o,
  output logic [    NUM_CDUS-1:0] result_collision_o,
  output logic [SPHERE_IDX_W-1:0] result_sphere_id_o[NUM_CDUS-1:0]
);

  genvar i;
  generate
    for (i = 0; i < NUM_CDUS; i++) begin : gen_cdu_cores
      cdu_core u_core (
        .clk            (clk),
        .rst_n          (rst_n),
        .cfg_we_i       (cfg_write_en),
        .cfg_addr_i     (cfg_addr),
        .cfg_wdata_i    (cfg_wdata),
        .task_valid_i   (task_valid_i[i]),
        .task_ready_o   (task_ready_o[i]),
        .task_data_i    (task_data_i[i]),
        .res_valid_o    (result_valid_o[i]),
        .res_collision_o(result_collision_o[i]),
        .res_sphere_id_o(result_sphere_id_o[i])
      );
    end
  endgenerate

endmodule

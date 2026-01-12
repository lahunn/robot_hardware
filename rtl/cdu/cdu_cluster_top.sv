// Implementation Stage: Functional
// =============================================================================
// File: cdu_cluster_top.sv
// Description: CDU Cluster Top - MIMD Execution Array (4 Cores)
// Project: S-COPU Hardware Accelerator
// Notes:
// - Instantiates 4x cdu_core and 4x private DEM SRAMs.
// =============================================================================

`timescale 1ns / 1ps

module cdu_cluster_top
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Dispatcher Interface (4-Lane Dispatch)
  input  logic      [3:0] cdu_valid_i,
  input  cdu_task_t [3:0] cdu_task_i,
  output logic      [3:0] cdu_ready_o,

  // Result Interface (Exposed to Top-Level Collector)
  output logic      [3:0] result_valid_o,
  output cdu_result_t [3:0] result_data_o,
  input  logic      [3:0] result_ready_i,
  output logic            idle_o,

  // Environment Config Interface (Broadcasting to all DEMs)
  input logic        cfg_we_i,
  input logic [ 7:0] cfg_addr_i,
  input logic [23:0] cfg_data_i
);

  // -------------------------------------------------------------------------
  // 1. Internal Signals
  // -------------------------------------------------------------------------
  logic         [3:0] core_result_valid;
  cdu_result_t  [3:0] core_result_data;
  logic         [3:0] core_result_ready;

  // DEM Interface for each core
  logic         [7:0] dem_addr          [4];
  logic         [3:0] dem_re;
  octree_node_t       dem_rdata         [4];

  // -------------------------------------------------------------------------
  // 2. CDU Cores & DEM Instantiation
  // -------------------------------------------------------------------------
  genvar i;
  generate
    for (i = 0; i < 4; i = i + 1) begin : gen_cdu_cores

      // CDU Core
      cdu_core i_core (
        .clk             (clk),
        .rst_n           (rst_n),
        .task_valid_i    (cdu_valid_i[i]),
        .task_payload_i  (cdu_task_i[i]),
        .task_ready_o    (cdu_ready_o[i]),
        .result_valid_o  (core_result_valid[i]),
        .result_payload_o(core_result_data[i]),
        .result_ready_i  (core_result_ready[i]),
        .dem_addr_o      (dem_addr[i]),
        .dem_re_o        (dem_re[i]),
        .dem_rdata_i     (dem_rdata[i])
      );

      // Private DEM (Distributed Environment Memory)
      // Broadcast cfg_* signals to all banks for identical environment maps
      env_memory_wrapper i_dem (
        .clk    (clk),
        .rst_n  (rst_n),
        .we_i   (cfg_we_i),
        .addr_i (cfg_we_i ? cfg_addr_i : dem_addr[i]),
        .wdata_i(cfg_data_i),
        .re_i   (dem_re[i]),
        .rdata_o(dem_rdata[i])
      );
    end
  endgenerate

  // -------------------------------------------------------------------------
  // 3. Output Wiring
  // -------------------------------------------------------------------------
  assign result_valid_o = core_result_valid;
  assign result_data_o  = core_result_data;
  
  // Direct mapping for independent backpressure
  assign core_result_ready = result_ready_i;
  
  // Idle when all cores are ready to accept new tasks
  assign idle_o = &cdu_ready_o;

endmodule

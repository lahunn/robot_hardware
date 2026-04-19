// Implementation Stage: Functional
// =============================================================================
// File: cdu_cluster_top.sv
// Description: CDU Cluster Top - MIMD Execution Array (Shared DEM Version)
// Project: S-COPU Hardware Accelerator
// Notes:
// - Instantiates 8x cdu_core.
// - Instantiates 4x shared dual-port DEM SRAMs (2 cores per SRAM).
// =============================================================================

`timescale 1ns / 1ps

module cdu_cluster_top
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,
  input logic flush_i,

  // Dispatcher Interface (4-Lane Dispatch)
  input  logic      [NUM_CDUS-1:0] cdu_valid_i,
  input  cdu_task_t [NUM_CDUS-1:0] cdu_task_i,
  output logic      [NUM_CDUS-1:0] cdu_ready_o,

  // Result Interface (Exposed to Top-Level Collector)
  output logic        [NUM_CDUS-1:0] result_valid_o,
  output cdu_result_t [NUM_CDUS-1:0] result_data_o,
  input  logic        [NUM_CDUS-1:0] result_ready_i,
  output logic              idle_o,

  // Environment Config Interface (Broadcasting to all DEMs)
  input logic                          cfg_we_i,
  input logic [DEM_ADDR_W-1:0]         cfg_addr_i,
  input logic [OCT_CFG_DATA_WIDTH-1:0] cfg_data_i
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic         [NUM_CDUS-1:0] core_result_valid;
  cdu_result_t  [NUM_CDUS-1:0] core_result_data;
  logic         [NUM_CDUS-1:0] core_result_ready;

  // DEM Interface for each core
  logic [DEM_ADDR_W-1:0] dem_addr  [NUM_CDUS];
  logic [NUM_CDUS-1:0]   dem_re;
  octree_node_t          dem_rdata [NUM_CDUS];

  // =========================================================================
  // Combinational Assignments
  // =========================================================================

  always_comb begin
    result_valid_o = core_result_valid;
  end

  always_comb begin
    result_data_o = core_result_data;
  end

  always_comb begin
    core_result_ready = result_ready_i;
  end

  always_comb begin
    idle_o = &cdu_ready_o;
  end

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================
  genvar i;
  generate
    // 1. Instantiate CDU Cores (1:1)
    for (i = 0; i < NUM_CDUS; i = i + 1) begin : gen_cdu_cores
      cdu_core i_core (
        .clk             (clk),
        .rst_n           (rst_n),
        .soft_rst_n_i    (soft_rst_n_i),
        .flush_i         (flush_i),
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
    end

    // 2. Instantiate Shared DEMs (1:2)
    for (i = 0; i < NUM_CDUS / 2; i = i + 1) begin : gen_shared_dems
      env_memory_wrapper i_dem_shared (
        .clk    (clk),
        // Write Interface (Broadcast to all shared memories)
        .we_i   (cfg_we_i),
        .waddr_i(cfg_addr_i),
        .wdata_i(cfg_data_i),
        // Port 0 (Core 2i)
        .re0_i   (dem_re[2*i]),
        .addr0_i (dem_addr[2*i]),
        .rdata0_o(dem_rdata[2*i]),
        // Port 1 (Core 2i+1)
        .re1_i   (dem_re[2*i+1]),
        .addr1_i (dem_addr[2*i+1]),
        .rdata1_o(dem_rdata[2*i+1])
      );
    end
  endgenerate

endmodule

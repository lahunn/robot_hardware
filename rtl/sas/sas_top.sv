// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_top.sv
// Description: SAS Top Level Wrapper
// =============================================================================

`timescale 1ns / 1ps

module sas_top
  import sas_pkg::*, scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // Generic Configuration Bus Interface
  // -------------------------------------------------------------------------
  input logic        cfg_en,
  input logic        cfg_we,
  input logic [15:0] cfg_addr,
  input logic [31:0] cfg_wdata,

  // -------------------------------------------------------------------------
  // Global Control & Status
  // -------------------------------------------------------------------------
  input  sas_ctrl_reg_t        ctrl_reg_i,
  output logic                 sys_busy_o,
  output logic                 sys_done_o,
  output logic          [15:0] collision_bitmap_o,
  output logic          [31:0] motion_status_array_o,

  // -------------------------------------------------------------------------
  // S-COPU Array Interface
  // -------------------------------------------------------------------------
  output logic          rx_valid_o[SAS_NUM_PHYSICAL_CORES],
  output joint_angles_t rx_data_o [SAS_NUM_PHYSICAL_CORES],
  input  logic          rx_ready_i[SAS_NUM_PHYSICAL_CORES],

  input logic collision_i[SAS_NUM_PHYSICAL_CORES]
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  // RAM Interface
  logic               [      SAS_MOTION_IDX_W-1:0] ram_read_addr;
  sas_motion_config_t                              ram_read_data;

  // Channel Control
  logic               [SAS_NUM_PHYSICAL_CORES-1:0] ch_start;
  sas_motion_config_t                              ch_config_bc;
  logic               [SAS_NUM_PHYSICAL_CORES-1:0] ch_busy;
  logic               [SAS_NUM_PHYSICAL_CORES-1:0] ch_done;
  sas_channel_ctx_t   [SAS_NUM_PHYSICAL_CORES-1:0] ch_ctx;

  // Core/Status logic
  logic               [SAS_NUM_PHYSICAL_CORES-1:0] core_collision_vec;
  logic                                            ram_en;

  // =========================================================================
  // Combinational Logic
  // =========================================================================

  // --- Address Decoding: ram_en ---
  always_comb begin
    ram_en = cfg_en && (cfg_addr[15:12] == 4'h4);
  end

  // --- Input Packing: core_collision_vec ---
  always_comb begin
    for (int i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin
      core_collision_vec[i] = collision_i[i];
    end
  end

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================

  // Metadata SRAM
  sas_metadata_sram u_sram (
    .clk        (clk),
    .rst_n      (rst_n),
    .cfg_en     (ram_en),
    .cfg_we     (cfg_we),
    .cfg_addr   (cfg_addr[11:0]),
    .cfg_wdata  (cfg_wdata),
    .read_addr_i(ram_read_addr),
    .read_data_o(ram_read_data)
  );

  // Central Scheduler
  sas_scheduler u_scheduler (
    .clk                  (clk),
    .rst_n                (rst_n),
    .ctrl_reg_i           (ctrl_reg_i),
    .sys_busy_o           (sys_busy_o),
    .sys_done_o           (sys_done_o),
    .collision_bitmap_o   (collision_bitmap_o),
    .motion_status_array_o(motion_status_array_o),
    .mem_addr_o           (ram_read_addr),
    .mem_data_i           (ram_read_data),
    .channel_busy_i       (ch_busy),
    .channel_done_i       (ch_done),
    .channel_start_o      (ch_start),
    .channel_config_o     (ch_config_bc),
    .channel_ctx_i        (ch_ctx),
    .core_collision_i     (core_collision_vec)
  );

  // Interpolator Channels
  genvar i;
  generate
    for (i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin : gen_channels
      sas_interpolator_channel u_channel (
        .clk         (clk),
        .rst_n       (rst_n),
        .soft_rst_i  (ctrl_reg_i.soft_rst),
        .start_i     (ch_start[i]),
        .config_i    (ch_config_bc),
        .busy_o      (ch_busy[i]),
        .done_o      (ch_done[i]),
        .core_ready_i(rx_ready_i[i]),
        .core_valid_o(rx_valid_o[i]),
        .core_data_o (rx_data_o[i])
      );
      // Logic for context feedback
      always_comb begin
        ch_ctx[i] = u_channel.ctx;
      end
    end
  endgenerate

endmodule

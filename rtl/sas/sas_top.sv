// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_top.sv
// Description: SAS Top Level Wrapper - Dual Channel Support
//              - Manages 8 Logical Interpolator Channels (4 Cores x 2 Channels).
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
  // S-COPU Array Interface (Dual Channel)
  // -------------------------------------------------------------------------
  output logic          [1:0] rx_valid_o[SAS_NUM_PHYSICAL_CORES],
  output joint_angles_t [1:0] rx_data_o [SAS_NUM_PHYSICAL_CORES],
  input  logic          [1:0] rx_ready_i[SAS_NUM_PHYSICAL_CORES],

  // Feedback
  input logic [1:0] collision_i[SAS_NUM_PHYSICAL_CORES],
  input logic [1:0] done_i     [SAS_NUM_PHYSICAL_CORES]
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int TOTAL_CHANNELS = SAS_NUM_PHYSICAL_CORES * 2;  // 8

  // RAM Interface
  logic               [SAS_MOTION_IDX_W-1:0] ram_read_addr;
  sas_motion_config_t                        ram_read_data;

  // Channel Control (Linearized)
  logic               [  TOTAL_CHANNELS-1:0] ch_start;
  sas_motion_config_t                        ch_config_bc;
  logic               [  TOTAL_CHANNELS-1:0] ch_busy;
  logic               [  TOTAL_CHANNELS-1:0] ch_done;
  sas_channel_ctx_t   [  TOTAL_CHANNELS-1:0] ch_ctx;

  // Feedback Linearization
  logic               [  TOTAL_CHANNELS-1:0] flat_collision;
  logic               [  TOTAL_CHANNELS-1:0] flat_done;  // S-COPU Done feedback

  // RAM Enable
  logic                                      ram_en;

  // =========================================================================
  // Combinational Logic
  // =========================================================================

  // --- Address Decoding: ram_en ---
  always_comb begin
    ram_en = cfg_en && (cfg_addr[15:12] == 4'h4);
  end

  // --- Input Packing: Flatten 2D arrays to 1D for Scheduler ---
  // Mapping: Core 0 [0,1] -> Flat [0,1], Core 1 [0,1] -> Flat [2,3] ...
  always_comb begin
    for (int i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin
      flat_collision[2*i]   = collision_i[i][0];
      flat_collision[2*i+1] = collision_i[i][1];

      flat_done[2*i]        = done_i[i][0];
      flat_done[2*i+1]      = done_i[i][1];
    end
  end

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================

  // Metadata SRAM
  sas_metadata_sram u_sram (
    .clk        (clk),
    .cfg_en     (ram_en),
    .cfg_we     (cfg_we),
    .cfg_addr   (cfg_addr[11:0]),
    .cfg_wdata  (cfg_wdata),
    .read_addr_i(ram_read_addr),
    .read_data_o(ram_read_data)
  );

  // Central Scheduler
  // Note: sas_scheduler inputs are adjusted to match TOTAL_CHANNELS

  sas_scheduler #(
    .NUM_CHANNELS(TOTAL_CHANNELS)
  ) u_scheduler (
    .clk                  (clk),
    .rst_n                (rst_n),
    .ctrl_reg_i           (ctrl_reg_i),
    .sys_busy_o           (sys_busy_o),
    .sys_done_o           (sys_done_o),
    .collision_bitmap_o   (collision_bitmap_o),
    .motion_status_array_o(motion_status_array_o),
    .mem_addr_o           (ram_read_addr),
    .mem_data_i           (ram_read_data),
    // Linearized channel interfaces
    .channel_busy_i       (ch_busy),
    .channel_done_i       (ch_done),
    .channel_start_o      (ch_start),
    .channel_config_o     (ch_config_bc),
    .channel_ctx_i        (ch_ctx),
    .core_collision_i     (flat_collision)
  );

  // Interpolator Channels (8 Instances)
  genvar i, j;
  generate
    for (i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin : gen_cores
      for (j = 0; j < 2; j++) begin : gen_dual_channels
        localparam int ch_idx = i * 2 + j;

        sas_interpolator_channel u_channel (
          .clk        (clk),
          .rst_n      (rst_n),
          .soft_rst_i (ctrl_reg_i.soft_rst),
          .step_size_i(ctrl_reg_i.step_size),
          .start_i    (ch_start[ch_idx]),
          .config_i   (ch_config_bc),
          .busy_o     (ch_busy[ch_idx]),
          .done_o     (ch_done[ch_idx]),

          // Connect to specific sub-channel of the core
          .core_ready_i(rx_ready_i[i][j]),
          .core_valid_o(rx_valid_o[i][j]),
          .core_data_o (rx_data_o[i][j]),
          .ctx_o       (ch_ctx[ch_idx]),

          // Feedback from S-COPU
          .scopu_done_i(done_i[i][j]),
          .scopu_coll_i(collision_i[i][j])
        );
      end
    end
  endgenerate

endmodule

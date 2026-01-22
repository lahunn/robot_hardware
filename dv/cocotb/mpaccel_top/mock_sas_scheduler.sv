// Mock for sas_scheduler
`timescale 1ns / 1ps

module sas_scheduler
  import sas_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Control Inputs
  input sas_ctrl_reg_t ctrl_reg_i,

  // ChannelStatus
  input logic [SAS_NUM_PHYSICAL_CORES-1:0] channel_busy_i,
  input logic [SAS_NUM_PHYSICAL_CORES-1:0] channel_done_i,

  // This input might be complex struct or flattened?
  // Looking at sas_top usually passes array of structs or flattened.
  // sas_top.sv:117: .ch_ctx_i (ch_ctx), // array
  input sas_channel_ctx_t channel_ctx_i[SAS_NUM_PHYSICAL_CORES],

  // Metadata RAM Interface
  output logic               [SAS_MOTION_IDX_W-1:0] mem_addr_o,
  input  sas_motion_config_t                        mem_data_i,

  // Channel Control Outputs
  output logic               [SAS_NUM_PHYSICAL_CORES-1:0] channel_start_o,
  output sas_motion_config_t                              channel_config_o,

  // System Status Outputs
  output logic        sys_busy_o,
  output logic        sys_done_o,
  output logic [15:0] collision_bitmap_o,
  output logic [31:0] motion_status_array_o,

  input logic [SAS_NUM_PHYSICAL_CORES-1:0] core_collision_i
);

  // Minimal logic: Do nothing, just drive outputs to 0
  assign mem_addr_o            = '0;
  assign channel_start_o       = '0;
  assign channel_config_o      = '0;

  assign sys_busy_o            = 0;
  assign sys_done_o            = 0;
  assign collision_bitmap_o    = '0;
  assign motion_status_array_o = '0;

endmodule

// Implementation Stage: Functional
// =============================================================================
// File: cht_memory_controller.sv
// Description: Controller for Collision History Table (CHT) SRAM.
//              Arbitrates between Configuration (AXI) and Runtime (Predictor) access.
// =============================================================================

`timescale 1ns / 1ps

module cht_memory_controller
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Configuration Port (Priority High)
  input  logic        cfg_we_i,
  input  logic [11:0] cfg_addr_i,   // Byte offset from AXI
  input  logic [31:0] cfg_wdata_i,
  output logic [31:0] cfg_rdata_o,

  // Runtime Read Port (From Predictor Pipeline)
  input  logic                  read_req_i,
  input  logic [CHT_ADDR_W-1:0] read_addr_i,
  output logic                  read_valid_o,
  output logic [          31:0] read_data_o
);

  // -------------------------------------------------------------------------
  // Signal Definitions
  // -------------------------------------------------------------------------
  logic                  ram_en;
  logic                  ram_we;
  logic [CHT_ADDR_W-1:0] ram_addr;
  logic [          31:0] ram_wdata;
  logic [          31:0] ram_rdata;

  // Address mapping: AXI byte address to Word address
  logic [CHT_ADDR_W-1:0] cfg_word_addr;
  assign cfg_word_addr = cfg_addr_i[CHT_ADDR_W+1:2];

  // -------------------------------------------------------------------------
  // Arbitration (Config > Runtime)
  // -------------------------------------------------------------------------
  assign ram_en        = cfg_we_i || read_req_i;  // Simple OR, assuming cfg_we_i implies request
  assign ram_we        = cfg_we_i;
  assign ram_addr      = cfg_we_i ? cfg_word_addr : read_addr_i;
  assign ram_wdata     = cfg_wdata_i;

  // -------------------------------------------------------------------------
  // SRAM Instance (Using generic model)
  // -------------------------------------------------------------------------
  // Assuming sram_1024x32_sp is available or using a parameterizable model.
  // Since CHT_DEPTH might be 4096, we use parameters.

  sram_1024x32_sp #(
    .ADDR_WIDTH(CHT_ADDR_W),
    .DATA_WIDTH(32)
  ) u_cht_sram (
    .clk   (clk),
    .addr_i(ram_addr),
    .we_i  (ram_we),
    .data_i(ram_wdata),
    .data_o(ram_rdata)
  );

  // -------------------------------------------------------------------------
  // Output Logic
  // -------------------------------------------------------------------------
  assign cfg_rdata_o = ram_rdata;  // Readback for config (latency 1 cycle)
  assign read_data_o = ram_rdata;

  // Generate valid signal for runtime read (1 cycle latency)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      read_valid_o <= 1'b0;
    end else begin
      // Valid if we requested AND it wasn't hijacked by config write
      read_valid_o <= read_req_i && !cfg_we_i;
    end
  end

endmodule

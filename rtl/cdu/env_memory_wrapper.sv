// Implementation Stage: Functional
// =============================================================================
// File: env_memory_wrapper.sv
// Description: Wrapper for CDU Distributed Environment Memory (DEM).
// Project: S-COPU Hardware Accelerator
// Notes:
// - 24-bit wide, 256-depth synchronous SRAM.
// - 1 cycle read latency.
// =============================================================================

`timescale 1ns / 1ps

module env_memory_wrapper
  import scopu_pkg::*;
(
  input  logic        clk,
  input  logic        rst_n,

  // Write Port (from Config/Broadcaster)
  input  logic        we_i,
  input  logic [7:0]  addr_i,
  input  logic [23:0] wdata_i,

  // Read Port (from CDU Core)
  input  logic        re_i,
  output octree_node_t rdata_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [23:0] sram_dout;
  logic        sram_ce_n;
  logic        sram_we_n;

  // =========================================================================
  // Control Logic
  // =========================================================================
  // Active low enables. Activate if either Read or Write is requested.
  assign sram_ce_n = ~(we_i | re_i);
  // Write enable is active low.
  assign sram_we_n = ~we_i;

  // =========================================================================
  // SRAM Instantiation
  // =========================================================================
  sram_sp #(
    .DATA_WIDTH(24),
    .DEPTH     (256)
  ) u_sram (
    .clk (clk),
    .ce_n(sram_ce_n),
    .we_n(sram_we_n),
    .addr(addr_i),
    .din (wdata_i),
    .dout(sram_dout)
  );

  // =========================================================================
  // Output Assignment
  // =========================================================================
  assign rdata_o = octree_node_t'(sram_dout);

endmodule

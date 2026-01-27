// Implementation Stage: Functional
// =============================================================================
// File: env_memory_wrapper.sv
// Description: Wrapper for CDU Distributed Environment Memory (DEM).
// Project: S-COPU Hardware Accelerator
// Notes:
// - 24-bit wide, 1024-depth synchronous SRAM.
// - 1 cycle read latency.
// =============================================================================

`timescale 1ns / 1ps

module env_memory_wrapper
  import scopu_pkg::*;
(
  input logic                                  clk,
  // Write Port (from Config/Broadcaster)
  input logic                                  we_i,
  input logic [$clog2(DEM_DEPTH_PER_CORE)-1:0] addr_i,
  input logic [      $bits(octree_node_t)-1:0] wdata_i,

  // Read Port (from CDU Core)
  input  logic         re_i,
  output octree_node_t rdata_o
);
  localparam int DATA_WIDTH = $bits(octree_node_t);
  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [DATA_WIDTH-1:0] sram_dout;
  logic                  sram_ce_n;
  logic                  sram_we_n;

  // =========================================================================
  // Control Logic
  // =========================================================================

  always_comb begin
    sram_ce_n = ~(we_i | re_i);
  end

  always_comb begin
    sram_we_n = ~we_i;
  end

  always_comb begin
    rdata_o = octree_node_t'(sram_dout);
  end

  // =========================================================================
  // SRAM Instantiation
  // =========================================================================
  sram_sp #(
    .DATA_WIDTH(DATA_WIDTH),
    .DEPTH     (DEM_DEPTH_PER_CORE)
  ) u_sram (
    .clk (clk),
    .ce_n(sram_ce_n),
    .we_n(sram_we_n),
    .addr(addr_i),
    .din (wdata_i),
    .dout(sram_dout)
  );

endmodule

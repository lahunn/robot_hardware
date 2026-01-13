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
  logic [23:0] mem [256];
  logic [23:0] rdata_reg;

  // =========================================================================
  // Sequential Memory Logic
  // =========================================================================
  always_ff @(posedge clk) begin
    if (we_i) begin
        mem[addr_i] <= wdata_i;
    end
    
    if (re_i) begin
        rdata_reg <= mem[addr_i];
    end
  end

  // =========================================================================
  // Output Assignment
  // =========================================================================
  assign rdata_o = octree_node_t'(rdata_reg);

  // =========================================================================
  // Initialization
  // =========================================================================
  initial begin
    for (int i=0; i<256; i++) mem[i] = 24'h0;
  end

endmodule

// Implementation Stage: Functional Model
// =============================================================================
// File: sram_sdp.sv
// Description: Simple Dual Port SRAM Macro Model (1 Read, 1 Write)
//              Independent Read and Write Ports.
//              Read Latency: 1 Cycle.
// =============================================================================

`timescale 1ns/1ps

module sram_sdp #(
    parameter int DATA_WIDTH = 32,
    parameter int DEPTH      = 1024
)(
    input  logic                        clk,
    
    // Write Port
    input  logic                        we_n,  // Write Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    waddr,
    input  logic [DATA_WIDTH-1:0]       din,
    
    // Read Port
    input  logic                        re_n,  // Read Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    raddr,
    output logic [DATA_WIDTH-1:0]       dout
);

  // =========================================================================
  // Internal Memory Array
  // =========================================================================
  logic [DATA_WIDTH-1:0] mem [DEPTH];
  logic [DATA_WIDTH-1:0] dout_reg;

  // =========================================================================
  // Synchronous Write
  // =========================================================================
  always_ff @(posedge clk) begin
    if (!we_n) begin
      mem[waddr] <= din;
    end
  end

  // =========================================================================
  // Synchronous Read
  // =========================================================================
  always_ff @(posedge clk) begin
    if (!re_n) begin
      dout_reg <= mem[raddr];
    end
  end

  assign dout = dout_reg;

  // =========================================================================
  // Initialization (Simulation Only)
  // =========================================================================
  initial begin
    for (int i = 0; i < DEPTH; i++) mem[i] = '0;
  end

endmodule

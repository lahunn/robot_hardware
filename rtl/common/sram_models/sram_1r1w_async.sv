// Implementation Stage: Functional Model
// =============================================================================
// File: sram_1r1w_async.sv
// Description: Simple Dual Port RAM with Asynchronous Read (Distributed RAM style)
//              1 Write Port (Sync), 1 Read Port (Async).
//              Ideal for small buffers and FWFT FIFOs.
// =============================================================================

`timescale 1ns/1ps

module sram_1r1w_async #(
    parameter int DATA_WIDTH = 32,
    parameter int DEPTH      = 16
)(
    input  logic                        clk,
    
    // Write Port (Sync)
    input  logic                        we,
    input  logic [$clog2(DEPTH)-1:0]    waddr,
    input  logic [DATA_WIDTH-1:0]       din,
    
    // Read Port (Async)
    input  logic [$clog2(DEPTH)-1:0]    raddr,
    output logic [DATA_WIDTH-1:0]       dout
);

  // =========================================================================
  // Internal Memory Array
  // =========================================================================
  logic [DATA_WIDTH-1:0] mem [DEPTH];

  // =========================================================================
  // Synchronous Write
  // =========================================================================
  always_ff @(posedge clk) begin
    if (we) begin
      mem[waddr] <= din;
    end
  end

  // =========================================================================
  // Asynchronous Read
  // =========================================================================
  assign dout = mem[raddr];

  // =========================================================================
  // Initialization (Simulation Only)
  // =========================================================================
  // synopsys translate_off
  initial begin
    for (int i = 0; i < DEPTH; i++) mem[i] = '0;
  end
  // synopsys translate_on

endmodule

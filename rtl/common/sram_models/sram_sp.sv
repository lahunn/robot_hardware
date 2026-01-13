// Implementation Stage: Functional Model
// =============================================================================
// File: sram_sp.sv
// Description: Parameterizable Single Port SRAM Macro Model
//              Standard interface: Active low Chip Enable (CEn) & Write Enable (WEn).
// =============================================================================

`timescale 1ns/1ps

module sram_sp #(
    parameter int DATA_WIDTH = 32,
    parameter int DEPTH      = 1024
)(
    input  logic                        clk,
    input  logic                        ce_n,  // Chip Enable (Active Low)
    input  logic                        we_n,  // Write Enable (Active Low)
    input  logic [$clog2(DEPTH)-1:0]    addr,
    input  logic [DATA_WIDTH-1:0]       din,
    output logic [DATA_WIDTH-1:0]       dout
);

  // =========================================================================
  // Internal Memory Array
  // =========================================================================
  logic [DATA_WIDTH-1:0] mem [DEPTH];
  logic [DATA_WIDTH-1:0] dout_reg;

  // =========================================================================
  // Synchronous Read/Write Logic
  // =========================================================================
  always_ff @(posedge clk) begin
    if (!ce_n) begin
      // Write Operation
      if (!we_n) begin
        mem[addr] <= din;
        dout_reg  <= 'x; // Output undefined/unknown during write
      end
      // Read Operation
      else begin
        dout_reg <= mem[addr];
      end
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

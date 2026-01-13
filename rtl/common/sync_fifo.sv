// Implementation Stage: Functional
// =============================================================================
// File: sync_fifo.sv
// Description: Synchronous FIFO with parameterizable width and depth
// =============================================================================

`timescale 1ns/1ps

module sync_fifo #(
    parameter int WIDTH = 32,
    parameter int DEPTH = 16
)(
    input  logic             clk,
    input  logic             rst_n,
    input  logic             flush,

    input  logic             we,
    input  logic [WIDTH-1:0] wdata,
    output logic             full,

    input  logic             re,
    output logic [WIDTH-1:0] rdata,
    output logic             empty,
    
    output logic [$clog2(DEPTH):0] count
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int ADDR_W = $clog2(DEPTH);

  logic [WIDTH-1:0] mem [DEPTH-1:0];
  logic [ADDR_W:0]  wptr, rptr;

  // =========================================================================
  // Output Assignments
  // =========================================================================
  assign full  = (wptr[ADDR_W] != rptr[ADDR_W]) && (wptr[ADDR_W-1:0] == rptr[ADDR_W-1:0]);
  assign empty = (wptr == rptr);
  assign count = wptr - rptr;
  assign rdata = mem[rptr[ADDR_W-1:0]];

  // =========================================================================
  // Sequential FIFO Logic
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wptr <= '0;
      rptr <= '0;
    end else if (flush) begin
      wptr <= '0;
      rptr <= '0;
    end else begin
      if (we && !full) begin
        mem[wptr[ADDR_W-1:0]] <= wdata;
        wptr <= wptr + 1'b1;
      end
      if (re && !empty) begin
        rptr <= rptr + 1'b1;
      end
    end
  end

endmodule

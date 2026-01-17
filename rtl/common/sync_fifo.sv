// Implementation Stage: Functional
// =============================================================================
// File: sync_fifo.sv
// Description: Synchronous FIFO with parameterizable width and depth.
//              Uses Synchronous RAM (BRAM-friendly) with Look-Ahead Read
//              to maintain FWFT-like timing compatible with tight pipelines.
// =============================================================================
`timescale 1ns / 1ps

module sync_fifo #(
  parameter int WIDTH = 32,
  parameter int DEPTH = 16
) (
  input logic clk,
  input logic rst_n,
  input logic flush,

  input  logic             we,
  input  logic [WIDTH-1:0] wdata,
  output logic             full,

  input  logic             re,
  output logic [WIDTH-1:0] rdata,
  output logic             empty,

  output logic almost_empty
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int ADDR_W = $clog2(DEPTH);

  logic [ADDR_W:0] wptr, rptr;
  logic [ADDR_W:0] fifo_count;
  
  // RAM Signals
  logic [WIDTH-1:0] mem [0:DEPTH-1];
  logic [ADDR_W-1:0] raddr;

  // =========================================================================
  // Pointer Logic
  // =========================================================================
  assign full         = (wptr[ADDR_W] != rptr[ADDR_W]) && (wptr[ADDR_W-1:0] == rptr[ADDR_W-1:0]);
  assign empty        = (wptr == rptr);
  assign fifo_count   = wptr - rptr;
  assign almost_empty = (fifo_count <= 'b1);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wptr <= '0;
      rptr <= '0;
    end else if (flush) begin
      wptr <= '0;
      rptr <= '0;
    end else begin
      if (we && !full) begin
        wptr <= wptr + 1'b1;
      end
      if (re && !empty) begin
        rptr <= rptr + 1'b1;
      end
    end
  end

  // =========================================================================
  // Synchronous RAM with Look-Ahead Read
  // =========================================================================
  
  // Write Port
  always_ff @(posedge clk) begin
    if (we && !full) begin
      mem[wptr[ADDR_W-1:0]] <= wdata;
    end
  end

  // Read Port: Look-Ahead Logic
  // If we are consuming data this cycle (re && !empty), we speculate that rptr
  // will increment, so we fetch the NEXT address to have data ready in the next cycle.
  // Otherwise, we hold the current address.
  always_comb begin
    if (re && !empty) begin
      raddr = rptr[ADDR_W-1:0] + 1'b1;
    end else begin
      raddr = rptr[ADDR_W-1:0];
    end
  end

  always_ff @(posedge clk) begin
    rdata <= mem[raddr];
  end

endmodule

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

  logic [ADDR_W:0] wptr;
  logic [ADDR_W:0] rptr;
  logic [ADDR_W:0] fifo_count;
  logic [WIDTH-1:0] mem[0:DEPTH-1];
  logic [ADDR_W-1:0] raddr;

  // =========================================================================
  // Combinational Logic
  // =========================================================================
  
  always_comb begin
    full = (wptr[ADDR_W] != rptr[ADDR_W]) && (wptr[ADDR_W-1:0] == rptr[ADDR_W-1:0]);
  end

  always_comb begin
    empty = (wptr == rptr);
  end

  always_comb begin
    fifo_count = wptr - rptr;
  end

  always_comb begin
    almost_empty = (fifo_count <= 1'b1);
  end

  always_comb begin
    if (re && !empty) raddr = rptr[ADDR_W-1:0] + 1'b1;
    else              raddr = rptr[ADDR_W-1:0];
  end

  // =========================================================================
  // Sequential Logic (One variable per block)
  // =========================================================================

  // --- wptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             wptr <= '0;
    else if (flush)         wptr <= '0;
    else if (we && !full)   wptr <= wptr + 1'b1;
  end

  // --- rptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             rptr <= '0;
    else if (flush)         rptr <= '0;
    else if (re && !empty)  rptr <= rptr + 1'b1;
  end

  // --- mem (Memory Write) ---
  always_ff @(posedge clk) begin
    if (we && !full) begin
      mem[wptr[ADDR_W-1:0]] <= wdata;
    end
  end

  // --- rdata ---
  always_ff @(posedge clk) begin
    rdata <= mem[raddr];
  end

endmodule
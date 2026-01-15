// Implementation Stage: Functional
// =============================================================================
// File: sync_fifo.sv
// Description: Synchronous FIFO with parameterizable width and depth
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
  logic            fifo_full_comb;

  // =========================================================================
  // Output Assignments
  // =========================================================================
  // Full logic uses next wptr to avoid late signal
  assign full         = (wptr[ADDR_W] != rptr[ADDR_W]) && (wptr[ADDR_W-1:0] == rptr[ADDR_W-1:0]);
  assign empty        = (wptr == rptr);
  assign fifo_count   = wptr - rptr;
  assign almost_empty = (fifo_count <= 1'b1);

  // =========================================================================
  // Storage: Asynchronous Read RAM (Distributed RAM style)
  // =========================================================================
  sram_1r1w_async #(
    .DATA_WIDTH(WIDTH),
    .DEPTH     (DEPTH)
  ) u_mem (
    .clk  (clk),
    .we   (we && !full),
    .waddr(wptr[ADDR_W-1:0]),
    .din  (wdata),
    .raddr(rptr[ADDR_W-1:0]),
    .dout (rdata)
  );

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
        wptr <= wptr + 1'b1;
      end
      if (re && !empty) begin
        rptr <= rptr + 1'b1;
      end
    end
  end

endmodule

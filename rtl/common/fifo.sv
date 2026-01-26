// Implementation Stage: Functional
// =============================================================================
// File: fifo.sv
// Description: Standard Synchronous FIFO with Flush capability
// =============================================================================
`timescale 1ns / 1ps

module fifo #(
  parameter int DATA_WIDTH = 32,
  parameter int FIFO_DEPTH = 16
) (
  input logic clk,
  input logic rst_n,
  input logic flush,

  // 写接口
  input  logic                  wr_en,
  input  logic [DATA_WIDTH-1:0] din,
  output logic                  full,

  // 读接口
  input  logic                  rd_en,
  output logic [DATA_WIDTH-1:0] dout,
  output logic                  empty
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int ADDR_WIDTH = $clog2(FIFO_DEPTH);

  logic [DATA_WIDTH-1:0] mem[FIFO_DEPTH];
  logic [ADDR_WIDTH:0]   wr_ptr;
  logic [ADDR_WIDTH:0]   rd_ptr;

  // =========================================================================
  // Combinational Logic
  // =========================================================================
  always_comb begin
    empty = (wr_ptr == rd_ptr);
  end

  always_comb begin
    full = (wr_ptr[ADDR_WIDTH] != rd_ptr[ADDR_WIDTH]) && (wr_ptr[ADDR_WIDTH-1:0] == rd_ptr[ADDR_WIDTH-1:0]);
  end

  // =========================================================================
  // Sequential Logic (One variable per block)
  // =========================================================================

  // --- wr_ptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             wr_ptr <= '0;
    else if (flush)         wr_ptr <= '0;
    else if (wr_en && !full) wr_ptr <= wr_ptr + 1'b1;
  end

  // --- mem (Memory write) ---
  always_ff @(posedge clk) begin
    if (wr_en && !full) begin
      mem[wr_ptr[ADDR_WIDTH-1:0]] <= din;
    end
  end

  // --- rd_ptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             rd_ptr <= '0;
    else if (flush)         rd_ptr <= '0;
    else if (rd_en && !empty) rd_ptr <= rd_ptr + 1'b1;
  end

  // --- dout ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             dout <= '0;
    else if (flush)         dout <= '0;
    else if (rd_en && !empty) dout <= mem[rd_ptr[ADDR_WIDTH-1:0]];
  end

endmodule

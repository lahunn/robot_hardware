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
  input logic flush,  // 清空 FIFO

  // 写接口
  input  logic                  wr_en,
  input  logic [DATA_WIDTH-1:0] din,
  output logic                  full,

  // 读接口
  input  logic                  rd_en,
  output logic [DATA_WIDTH-1:0] dout,
  output logic                  empty
);

  localparam int ADDR_WIDTH = $clog2(FIFO_DEPTH);

  // 存储器
  logic [DATA_WIDTH-1:0] mem    [FIFO_DEPTH];

  // 读写指针
  logic [  ADDR_WIDTH:0] wr_ptr;
  logic [  ADDR_WIDTH:0] rd_ptr;

  // --------------------------------------------------------
  // 写逻辑
  // --------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wr_ptr <= '0;
    end else if (flush) begin
      wr_ptr <= '0;
    end else if (wr_en && !full) begin
      mem[wr_ptr[ADDR_WIDTH-1:0]] <= din;
      wr_ptr                      <= wr_ptr + 1'b1;
    end
  end

  // --------------------------------------------------------
  // 读逻辑
  // --------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rd_ptr <= '0;
      dout   <= '0;
    end else if (flush) begin
      rd_ptr <= '0;
      dout   <= '0;
    end else if (rd_en && !empty) begin
      dout   <= mem[rd_ptr[ADDR_WIDTH-1:0]];
      rd_ptr <= rd_ptr + 1'b1;
    end
  end

  // --------------------------------------------------------
  // 空满标志逻辑
  // --------------------------------------------------------
  assign empty = (wr_ptr == rd_ptr);
  assign full  = (wr_ptr[ADDR_WIDTH] != rd_ptr[ADDR_WIDTH]) && (wr_ptr[ADDR_WIDTH-1:0] == rd_ptr[ADDR_WIDTH-1:0]);

endmodule

// Implementation Stage: Functional
// =============================================================================
// File: sram_asymmetric_fifo.sv
// Description: Asymmetric FIFO (N:1) - Parallel Write, Serial Read.
//              - Writes N items at once.
//              - Reads 1 item at a time.
//              - Intended for block RAM or distributed RAM inference.
// =============================================================================

`timescale 1ns / 1ps

module sram_asymmetric_fifo #(
  parameter int INPUT_WIDTH = 4,
  parameter int DATA_WIDTH  = 80,
  parameter int DEPTH       = 64,
  parameter int PROG_FULL_THRESH = 8
) (
  input  logic                        clk,
  input  logic                        rst_n,
  input  logic                        flush_i,

  // Write Interface (Wide)
  input  logic                        we_i,
  input  logic [INPUT_WIDTH*DATA_WIDTH-1:0] wdata_i,
  output logic                        full_o,
  output logic                        prog_full_o,

  // Read Interface (Narrow)
  input  logic                        re_i,
  output logic [DATA_WIDTH-1:0]       rdata_o,
  output logic                        empty_o,
  output logic                        rvalid_o
);

  // =========================================================================
  // Internal Signal Definitions & Parameters
  // =========================================================================
  localparam int ROW_ADDR_W = $clog2(DEPTH);
  localparam int COL_ADDR_W = $clog2(INPUT_WIDTH);
  localparam int TOTAL_ITEMS = DEPTH * INPUT_WIDTH;
  localparam int ITEM_ADDR_W = $clog2(TOTAL_ITEMS);
  localparam int SRAM_DATA_WIDTH = INPUT_WIDTH * DATA_WIDTH;

  logic [ITEM_ADDR_W:0] wr_ptr;
  logic [ITEM_ADDR_W:0] rd_ptr;
  logic [ITEM_ADDR_W:0] wr_ptr_next;
  logic [ITEM_ADDR_W:0] rd_ptr_next;

  logic [SRAM_DATA_WIDTH-1:0] sram_dout;
  logic                       sram_we_n;
  logic                       sram_re_n;
  logic [ROW_ADDR_W-1:0]      sram_waddr;
  logic [ROW_ADDR_W-1:0]      sram_raddr;

  logic [COL_ADDR_W-1:0]      col_sel_d;
  logic [ITEM_ADDR_W:0]       occupied;

  // =========================================================================
  // Combinational Assignments
  // =========================================================================
  
  always_comb begin
    wr_ptr_next = wr_ptr + ITEM_ADDR_W'(INPUT_WIDTH);
  end

  always_comb begin
    rd_ptr_next = rd_ptr + 1'b1;
  end

  always_comb begin
    sram_we_n = ~(we_i && !full_o);
  end

  always_comb begin
    sram_re_n = ~(re_i && !empty_o);
  end

  always_comb begin
    sram_waddr = wr_ptr[ITEM_ADDR_W-1:COL_ADDR_W];
  end

  always_comb begin
    sram_raddr = rd_ptr[ITEM_ADDR_W-1:COL_ADDR_W];
  end

  always_comb begin
    empty_o = (wr_ptr == rd_ptr);
  end

  always_comb begin
    occupied = wr_ptr - rd_ptr;
  end

  always_comb begin
    full_o = ((ITEM_ADDR_W+1)'(TOTAL_ITEMS) - (ITEM_ADDR_W+1)'(occupied)) < (ITEM_ADDR_W+1)'(INPUT_WIDTH);
  end

  always_comb begin
    prog_full_o = ((ITEM_ADDR_W+1)'(TOTAL_ITEMS) - (ITEM_ADDR_W+1)'(occupied)) < (ITEM_ADDR_W+1)'(PROG_FULL_THRESH * INPUT_WIDTH);
  end

  always_comb begin
    rdata_o = sram_dout[col_sel_d * DATA_WIDTH +: DATA_WIDTH];
  end

  // =========================================================================
  // Sequential Logic (One variable per block)
  // =========================================================================

  // --- wr_ptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             wr_ptr <= '0;
    else if (flush_i)       wr_ptr <= '0;
    else if (we_i && !full_o) wr_ptr <= wr_ptr_next;
  end

  // --- rd_ptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             rd_ptr <= '0;
    else if (flush_i)       rd_ptr <= '0;
    else if (re_i && !empty_o) rd_ptr <= rd_ptr_next;
  end

  // --- rvalid_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             rvalid_o <= 1'b0;
    else if (flush_i)       rvalid_o <= 1'b0;
    else if (re_i && !empty_o) rvalid_o <= 1'b1;
    else                    rvalid_o <= 1'b0;
  end

  // --- col_sel_d ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)             col_sel_d <= '0;
    else if (flush_i)       col_sel_d <= '0;
    else if (re_i && !empty_o) col_sel_d <= rd_ptr[COL_ADDR_W-1:0];
  end

  // =========================================================================
  // SRAM Instantiation
  // =========================================================================
  sram_sdp #(
    .DATA_WIDTH(SRAM_DATA_WIDTH),
    .DEPTH     (DEPTH)
  ) u_sram (
    .clk  (clk),
    .we_n (sram_we_n),
    .waddr(sram_waddr),
    .din  (wdata_i),
    .re_n (sram_re_n),
    .raddr(sram_raddr),
    .dout (sram_dout)
  );

endmodule

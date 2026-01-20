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
  parameter int INPUT_WIDTH = 4,   // Write Parallelism (Items per write)
  parameter int DATA_WIDTH  = 80,  // Width of single item (e.g., cdu_task_t)
  parameter int DEPTH       = 64,  // Depth of FIFO in terms of Write Rows
  parameter int PROG_FULL_THRESH = 8 // Remaining Rows threshold for prog_full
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

  // -------------------------------------------------------------------------
  // Parameters & Calculations
  // -------------------------------------------------------------------------
  localparam int ROW_ADDR_W = $clog2(DEPTH);
  localparam int COL_ADDR_W = $clog2(INPUT_WIDTH);
  localparam int TOTAL_ITEMS = DEPTH * INPUT_WIDTH;
  localparam int ITEM_ADDR_W = $clog2(TOTAL_ITEMS); // ROW_ADDR_W + COL_ADDR_W
  localparam int SRAM_DATA_WIDTH = INPUT_WIDTH * DATA_WIDTH;

  // Pointers (Item granularity)
  // Extra bit for wrap-around detection
  logic [ITEM_ADDR_W:0] wr_ptr;
  logic [ITEM_ADDR_W:0] rd_ptr;

  // -------------------------------------------------------------------------
  // Pointer Logic
  // -------------------------------------------------------------------------
  
  logic [ITEM_ADDR_W:0] wr_ptr_next;
  logic [ITEM_ADDR_W:0] rd_ptr_next;
  
  assign wr_ptr_next = wr_ptr + ITEM_ADDR_W'(INPUT_WIDTH);
  assign rd_ptr_next = rd_ptr + 1'b1;

  // -------------------------------------------------------------------------
  // SRAM Instantiation
  // -------------------------------------------------------------------------
  logic [SRAM_DATA_WIDTH-1:0] sram_dout;
  logic                       sram_we_n;
  logic                       sram_re_n;
  logic [ROW_ADDR_W-1:0]      sram_waddr;
  logic [ROW_ADDR_W-1:0]      sram_raddr;

  assign sram_we_n  = ~(we_i && !full_o);
  assign sram_re_n  = ~(re_i && !empty_o);
  assign sram_waddr = wr_ptr[ITEM_ADDR_W-1:COL_ADDR_W];
  assign sram_raddr = rd_ptr[ITEM_ADDR_W-1:COL_ADDR_W];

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

  // -------------------------------------------------------------------------
  // Write Logic (Pointer Update)
  // -------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wr_ptr <= '0;
    end else if (flush_i) begin
      wr_ptr <= '0;
    end else if (we_i && !full_o) begin
      wr_ptr <= wr_ptr_next;
    end
  end

  // -------------------------------------------------------------------------
  // Read Logic (Pointer Update & Data Select)
  // -------------------------------------------------------------------------
  logic [COL_ADDR_W-1:0] col_sel_d;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      rd_ptr    <= '0;
      rvalid_o  <= 1'b0;
      col_sel_d <= '0;
    end else if (flush_i) begin
      rd_ptr    <= '0;
      rvalid_o  <= 1'b0;
      col_sel_d <= '0;
    end else if (re_i && !empty_o) begin
      rd_ptr    <= rd_ptr_next;
      rvalid_o  <= 1'b1;
      col_sel_d <= rd_ptr[COL_ADDR_W-1:0];
    end else begin
      rvalid_o  <= 1'b0;
    end
  end

  assign rdata_o = sram_dout[col_sel_d * DATA_WIDTH +: DATA_WIDTH];

  // -------------------------------------------------------------------------
  // Status Flags
  // -------------------------------------------------------------------------
  
  assign empty_o = (wr_ptr == rd_ptr);

  logic [ITEM_ADDR_W:0] occupied;
  assign occupied = wr_ptr - rd_ptr;

  // Use ITEM_ADDR_W + 1 bits to safely represent TOTAL_ITEMS (e.g. 256)
  assign full_o = ((ITEM_ADDR_W+1)'(TOTAL_ITEMS) - (ITEM_ADDR_W+1)'(occupied)) < (ITEM_ADDR_W+1)'(INPUT_WIDTH);
  assign prog_full_o = ((ITEM_ADDR_W+1)'(TOTAL_ITEMS) - (ITEM_ADDR_W+1)'(occupied)) < (ITEM_ADDR_W+1)'(PROG_FULL_THRESH * INPUT_WIDTH);

endmodule
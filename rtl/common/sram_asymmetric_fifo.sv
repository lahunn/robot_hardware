// Implementation Stage: Functional
// =============================================================================
// File: sram_asymmetric_fifo.sv
// Description: Asymmetric FIFO (N:1) - Parallel Write, Serial Read.
//              - Writes N items at once.
//              - Reads 1 item at a time.
//              - Supports conditional instantiation for generic SRAM or Vivado BRAM.
// =============================================================================

`timescale 1ns / 1ps

// =============================================================================
// 取消下面这一行的注释，或者在 EDA 工具的编译选项中传入 +define+USE_XILINX_BRAM 
// 即可切换为调用 Vivado BRAM IP。否则默认调用通用 sram_sdp。
// =============================================================================
// `define USE_XILINX_BRAM 

module sram_asymmetric_fifo #(
  parameter int INPUT_WIDTH = 4,
  parameter int DATA_WIDTH  = 80,
  parameter int DEPTH       = 64, // 对应 320w_80r_sdp 内部的 WRITE_DEPTH_A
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
  localparam int TOTAL_ITEMS = DEPTH * INPUT_WIDTH;
  localparam int ITEM_ADDR_W = $clog2(TOTAL_ITEMS);
  localparam int COL_ADDR_W  = $clog2(INPUT_WIDTH);

  logic [ITEM_ADDR_W:0] wr_ptr;
  logic [ITEM_ADDR_W:0] rd_ptr;
  logic [ITEM_ADDR_W:0] wr_ptr_next;
  logic [ITEM_ADDR_W:0] rd_ptr_next;
  logic [ITEM_ADDR_W:0] occupied;

  // 统一的读写控制信号 (高电平有效)
  logic sram_we;
  logic sram_re;

  // =========================================================================
  // Combinational Assignments & Pointers
  // =========================================================================
  
  always_comb wr_ptr_next = wr_ptr + ITEM_ADDR_W'(INPUT_WIDTH);
  always_comb rd_ptr_next = rd_ptr + 1'b1;

  always_comb sram_we = (we_i && !full_o);
  always_comb sram_re = (re_i && !empty_o);

  always_comb empty_o = (wr_ptr == rd_ptr);
  always_comb occupied = wr_ptr - rd_ptr;

  always_comb full_o = ((ITEM_ADDR_W+1)'(TOTAL_ITEMS) - (ITEM_ADDR_W+1)'(occupied)) < (ITEM_ADDR_W+1)'(INPUT_WIDTH);
  always_comb prog_full_o = ((ITEM_ADDR_W+1)'(TOTAL_ITEMS) - (ITEM_ADDR_W+1)'(occupied)) < (ITEM_ADDR_W+1)'(PROG_FULL_THRESH * INPUT_WIDTH);

  // =========================================================================
  // Sequential Logic
  // =========================================================================

  // --- wr_ptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)               wr_ptr <= '0;
    else if (flush_i)         wr_ptr <= '0;
    else if (sram_we)         wr_ptr <= wr_ptr_next;
  end

  // --- rd_ptr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)               rd_ptr <= '0;
    else if (flush_i)         rd_ptr <= '0;
    else if (sram_re)         rd_ptr <= rd_ptr_next;
  end

  // --- rvalid_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)               rvalid_o <= 1'b0;
    else if (flush_i)         rvalid_o <= 1'b0;
    else if (sram_re)         rvalid_o <= 1'b1;
    else                      rvalid_o <= 1'b0;
  end

  // =========================================================================
  // SRAM Instantiation (Macro Controlled)
  // =========================================================================

`ifdef USE_XILINX_BRAM

  // -------------------------------------------------------------------------
  // Path A: Xilinx Vivado BRAM IP (Asymmetric)
  // -------------------------------------------------------------------------
  blk_mem_gen_320w_80r_sdp u_blk_mem (
    .clka  (clk),                                    
    .ena   (1'b1),                                   
    .wea   (sram_we),                                
    .addra (wr_ptr[ITEM_ADDR_W-1:COL_ADDR_W]),       // 6-bit
    .dina  (wdata_i),                                // 320-bit
    
    .clkb  (clk),                                    
    .enb   (sram_re),                                
    .addrb (rd_ptr[ITEM_ADDR_W-1:0]),                // 8-bit
    .doutb (rdata_o)                                 // 80-bit 自动切片输出
  );

`else

  // -------------------------------------------------------------------------
  // Path B: Generic SRAM & Manual Multiplexing Logic
  // -------------------------------------------------------------------------
  localparam int SRAM_DATA_WIDTH = INPUT_WIDTH * DATA_WIDTH;
  
  logic [SRAM_DATA_WIDTH-1:0] sram_dout;
  logic [COL_ADDR_W-1:0]      col_sel_d;
  logic                       sram_we_n;
  logic                       sram_re_n;

  // 通用 SRAM 接口转换为低电平有效
  always_comb sram_we_n = ~sram_we;
  always_comb sram_re_n = ~sram_re;

  // 数据截取逻辑：根据打拍后的列地址选择数据
  always_comb begin
    rdata_o = sram_dout[col_sel_d * DATA_WIDTH +: DATA_WIDTH];
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)               col_sel_d <= '0;
    else if (flush_i)         col_sel_d <= '0;
    else if (sram_re)         col_sel_d <= rd_ptr[COL_ADDR_W-1:0];
  end

  localparam int SUB_SRAM_WIDTH = 32;
  localparam int NUM_SUB_SRAMS  = (SRAM_DATA_WIDTH + SUB_SRAM_WIDTH - 1) / SUB_SRAM_WIDTH;

  generate
    for (genvar i = 0; i < NUM_SUB_SRAMS; i++) begin : gen_sub_srams
      localparam int START_BIT = i * SUB_SRAM_WIDTH;
      localparam int END_BIT   = ((i + 1) * SUB_SRAM_WIDTH > SRAM_DATA_WIDTH) ? SRAM_DATA_WIDTH : (i + 1) * SUB_SRAM_WIDTH;
      localparam int CUR_WIDTH = END_BIT - START_BIT;

      sram_sdp #(
        .DATA_WIDTH(CUR_WIDTH),
        .DEPTH     (DEPTH)
      ) u_sram (
        .clk  (clk),
        .we_n (sram_we_n),
        .waddr(wr_ptr[ITEM_ADDR_W-1:COL_ADDR_W]),
        .din  (wdata_i[END_BIT-1:START_BIT]),
        .re_n (sram_re_n),
        .raddr(rd_ptr[ITEM_ADDR_W-1:COL_ADDR_W]),
        .dout (sram_dout[END_BIT-1:START_BIT])
      );
    end
  endgenerate

`endif

endmodule

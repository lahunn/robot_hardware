// Implementation Stage: Functional
// =============================================================================
// File: env_memory_wrapper.sv
// Description: Wrapper for CDU Distributed Environment Memory (DEM).
// Project: S-COPU Hardware Accelerator
// Notes:
// - 24-bit wide, 1024-depth synchronous SRAM.
// - 1 cycle read latency.
// - Supports conditional instantiation for generic SRAM or Vivado BRAM.
// =============================================================================

`timescale 1ns / 1ps

module env_memory_wrapper
  import scopu_pkg::*;
(
  input logic                          clk,
  // Write Port (from Config/Broadcaster)
  input logic                          we_i,
  input logic [        DEM_ADDR_W-1:0] addr_i,
  input logic [OCT_CFG_DATA_WIDTH-1:0] wdata_i,

  // Read Port (from CDU Core)
  input  logic         re_i,
  output octree_node_t rdata_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [OCT_CFG_DATA_WIDTH-1:0] sram_dout;

  // =========================================================================
  // Output Assignment
  // =========================================================================
  always_comb begin
    rdata_o = octree_node_t'(sram_dout);
  end

  // =========================================================================
  // SRAM Instantiation (Macro Controlled)
  // =========================================================================

`ifdef USE_XILINX_BRAM

  // -------------------------------------------------------------------------
  // Path A: Xilinx Vivado BRAM IP (Single Port)
  // -------------------------------------------------------------------------
  blk_mem_gen_24wr_sp u_blk_mem (
    .clka (clk),
    .ena  (we_i | re_i),  // 端口使能：有读或写请求时拉高
    .wea  (we_i),         // 写使能：高电平有效
    .addra(addr_i),       // 10-bit 地址
    .dina (wdata_i),      // 24-bit 数据输入
    .douta(sram_dout)     // 24-bit 数据输出
  );

`else

  // -------------------------------------------------------------------------
  // Path B: Generic SRAM (Active-Low Control)
  // -------------------------------------------------------------------------
  logic sram_ce_n;
  logic sram_we_n;

  always_comb begin
    sram_ce_n = ~(we_i | re_i);
  end

  always_comb begin
    sram_we_n = ~we_i;
  end

  sram_sp #(
    .DATA_WIDTH(OCT_CFG_DATA_WIDTH),
    .DEPTH     (DEM_DEPTH_PER_CORE)
  ) u_sram (
    .clk (clk),
    .ce_n(sram_ce_n),
    .we_n(sram_we_n),
    .addr(addr_i),
    .din (wdata_i),
    .dout(sram_dout)
  );

`endif

endmodule

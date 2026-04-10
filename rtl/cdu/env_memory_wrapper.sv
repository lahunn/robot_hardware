// Implementation Stage: Functional
// =============================================================================
// File: env_memory_wrapper.sv
// Description: Wrapper for CDU Shared Environment Memory (DEM).
//              - Supports 2-to-1 Sharing: 2 CDU cores share 1 BRAM.
//              - 1 Write Port (Broadcast Config) + 2 Independent Read Ports.
// Project: S-COPU Hardware Accelerator
// =============================================================================

`timescale 1ns / 1ps

module env_memory_wrapper
  import scopu_pkg::*;
(
  input logic                          clk,

  // --- Write Port (from Config/Broadcaster) ---
  input logic                          we_i,
  input logic [        DEM_ADDR_W-1:0] waddr_i,
  input logic [OCT_CFG_DATA_WIDTH-1:0] wdata_i,

  // --- Read Port 0 (CDU Core 2i) ---
  input  logic                         re0_i,
  input  logic [       DEM_ADDR_W-1:0] addr0_i,
  output octree_node_t                 rdata0_o,

  // --- Read Port 1 (CDU Core 2i+1) ---
  input  logic                         re1_i,
  input  logic [       DEM_ADDR_W-1:0] addr1_i,
  output octree_node_t                 rdata1_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [OCT_CFG_DATA_WIDTH-1:0] sram_dout0;
  logic [OCT_CFG_DATA_WIDTH-1:0] sram_dout1;

  // =========================================================================
  // Output Assignment
  // =========================================================================
  always_comb begin
    rdata0_o = octree_node_t'(sram_dout0);
    rdata1_o = octree_node_t'(sram_dout1);
  end

  // =========================================================================
  // SRAM Instantiation (Macro Controlled)
  // =========================================================================

`ifdef USE_XILINX_BRAM

  // -------------------------------------------------------------------------
  // Path A: Xilinx Vivado BRAM IP (True Dual Port)
  // Port A used for (Read0 OR Write), Port B used for (Read1)
  // -------------------------------------------------------------------------
  // Note: Assuming a 26-bit/32-bit DP BRAM IP exists. 
  // For now we map to a generic behavioral DP if IP name is not fixed.
  // Using blk_mem_gen_v8_4 logic here.
  
  blk_mem_gen_32w_1024d_dp u_blk_mem (
    .clka (clk),
    .ena  (we_i | re0_i),
    .wea  (we_i),
    .addra(we_i ? waddr_i : addr0_i),
    .dina (wdata_i),
    .douta(sram_dout0),

    .clkb (clk),
    .enb  (re1_i),
    .web  (1'b0),
    .addrb(addr1_i),
    .dinb ('0),
    .doutb(sram_dout1)
  );

`else

  // -------------------------------------------------------------------------
  // Path B: Generic Dual-Port SRAM Model
  // -------------------------------------------------------------------------
  logic sram_ce0_n, sram_we0_n;
  logic sram_ce1_n, sram_we1_n;

  always_comb begin
    sram_ce0_n = ~(we_i | re0_i);
    sram_we0_n = ~we_i;
    sram_ce1_n = ~re1_i;
    sram_we1_n = 1'b1; // Port 1 is Read-Only
  end

  // Using a behavioral sram_dp (Dual Port)
  sram_dp #(
    .DATA_WIDTH(OCT_CFG_DATA_WIDTH),
    .DEPTH     (DEM_DEPTH_PER_CORE)
  ) u_sram (
    .clk  (clk),
    // Port 0
    .ce0_n(sram_ce0_n),
    .we0_n(sram_we0_n),
    .addr0(we_i ? waddr_i : addr0_i),
    .din0 (wdata_i),
    .dout0(sram_dout0),
    // Port 1
    .ce1_n(sram_ce1_n),
    .we1_n(sram_we1_n),
    .addr1(addr1_i),
    .din1 ('0),
    .dout1(sram_dout1)
  );

`endif

endmodule

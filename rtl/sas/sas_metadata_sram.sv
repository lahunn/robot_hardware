// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_metadata_sram.sv
// Description: SAS Metadata Storage (Dual Port)
//   - Port A: AXI4-Lite Write Only (Host Interface) - 32-bit
//   - Port B: Internal Read Only (Interpolator Interface) - 256-bit
//   - Supports conditional instantiation for generic SRAM or Vivado BRAM.
// =============================================================================

`timescale 1ns / 1ps

// =============================================================================
// 取消下面这一行的注释，或者在 EDA 工具的编译选项中传入 +define+USE_XILINX_BRAM 
// 即可切换为调用 Vivado BRAM IP。否则默认调用通用 sram_sdp (8 banks)。
// =============================================================================
// `define USE_XILINX_BRAM 

module sas_metadata_sram
  import sas_pkg::*;
(
  input logic clk,

  // -------------------------------------------------------------------------
  // Port A: Generic Write Interface
  // -------------------------------------------------------------------------
  input logic        cfg_en,
  input logic        cfg_we,
  input logic [11:0] cfg_addr,
  input logic [31:0] cfg_wdata,

  // -------------------------------------------------------------------------
  // Port B: Internal Read Interface
  // -------------------------------------------------------------------------
  input  logic               [SAS_MOTION_IDX_W-1:0] read_addr_i,
  output sas_motion_config_t                        read_data_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int NUM_BANKS = 8;
  localparam int BANK_WIDTH = 32;
  localparam int DEPTH = SAS_NUM_LOGICAL_MOTIONS;  // Expected to be 16
  localparam int ADDR_W = $clog2(DEPTH);  // 4

  // =========================================================================
  // SRAM Instantiation (Macro Controlled)
  // =========================================================================

`ifdef USE_XILINX_BRAM

  // -------------------------------------------------------------------------
  // Path A: Xilinx Vivado BRAM IP (Asymmetric)
  // 32-bit Write (Depth 128) / 256-bit Read (Depth 16)
  // -------------------------------------------------------------------------

  blk_mem_gen_32w_256r_sdp u_blk_mem (
    .clka (clk),
    .ena  (cfg_en),
    .wea  (cfg_en & cfg_we),
    // 32-bit 的写入地址直接对应原 cfg_addr 的 [8:2] (即 7 bits)
    .addra(cfg_addr[8:2]),
    .dina (cfg_wdata),

    .clkb (clk),
    .enb  (1'b1),              // B端口只读，持续使能 (对应原 re_n=0)
    // 256-bit 的读出地址对应原 read_addr_i (4 bits)
    .addrb(read_addr_i[3:0]),
    // Vivado 会自动完成 32-bit 到 256-bit 的拼接映射，直接输出结构体
    .doutb(read_data_o)
  );

`else

  // -------------------------------------------------------------------------
  // Path B: Generic SRAM Banks (8 x 32-bit)
  // -------------------------------------------------------------------------
  logic [ 3:0] row_addr;
  logic [ 2:0] bank_sel;
  logic [31:0] bank_dout[NUM_BANKS];

  always_comb begin
    row_addr = cfg_addr[8:5];
  end

  always_comb begin
    bank_sel = cfg_addr[4:2];
  end

  always_comb begin
    for (int k = 0; k < NUM_BANKS; k++) begin
      read_data_o[k*32+:32] = bank_dout[k];
    end
  end

  genvar i;
  generate
    for (i = 0; i < NUM_BANKS; i++) begin : gen_banks
      logic bank_we;
      always_comb begin
        bank_we = cfg_en && cfg_we && (bank_sel == 3'(i));
      end

      sram_sdp #(
        .DATA_WIDTH(BANK_WIDTH),
        .DEPTH     (DEPTH)
      ) u_sram_bank (
        .clk  (clk),
        .we_n (~bank_we),
        .waddr(row_addr[ADDR_W-1:0]),
        .din  (cfg_wdata),
        .re_n (1'b0),
        .raddr(read_addr_i[ADDR_W-1:0]),
        .dout (bank_dout[i])
      );
    end
  endgenerate

`endif

endmodule

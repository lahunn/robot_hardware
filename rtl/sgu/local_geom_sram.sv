// Implementation Stage: Functional
// =============================================================================
// File: local_geom_sram.sv
// Description: Wide-word (256-bit) SRAM wrapper for Sphere Geometry
//              Includes Link Look-Up Table (LLUT) and Assembly Buffer.
//              Supports conditional instantiation for generic SRAM or Vivado BRAM.
// =============================================================================

`timescale 1ns / 1ps

module local_geom_sram
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Configuration Port (AXI Stream-like)
  input logic        cfg_we_i,
  input logic [11:0] cfg_addr_i,  // Byte offset
  input logic [31:0] cfg_wdata_i,

  // Read Port (Wide for SGU)
  input logic                  read_req_i,
  input logic [LINK_IDX_W-1:0] link_id_i,   // Current Link
  input logic [ LLUT_ROW_W-1:0] row_idx_i,  // Relative row index for this link (0, 1, 2...)

  output logic [PARALLELISM*64-1:0] rdata_o,  // 4 Spheres (64-bit each)
  output logic [  LLUT_COUNT_W-1:0] count_o   // Total sphere count for this link (from LLUT)
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  localparam int DATA_WIDTH = PARALLELISM * 64;  // 256 bits
  localparam int DEPTH = MAX_LINKS;  // 对应 blk_mem_gen_256wr_sp 的写深度 16
  localparam int ADDR_WIDTH = LLUT_ROW_W;

  // Link Look-Up Table (LLUT)
  llut_entry_t [     DEPTH-1:0] llut;

  // Assembly Buffer and Write Control
  logic        [DATA_WIDTH-1:0] asm_buf;
  logic        [ADDR_WIDTH-1:0] sram_wr_addr;
  logic                         sram_we;

  // Read Path Helpers
  logic        [ADDR_WIDTH-1:0] abs_row_addr;

  // Configuration helpers
  logic        [           2:0] word_idx;

  // =========================================================================
  // Combinational Assignments
  // =========================================================================
  always_comb begin
    word_idx = cfg_addr_i[4:2];
  end

  always_comb begin
    abs_row_addr = llut[link_id_i].start_row + row_idx_i[ADDR_WIDTH-1:0];
  end

  always_comb begin
    count_o = llut[link_id_i].count;
  end

  // =========================================================================
  // Configuration Logic (Write)
  // =========================================================================

  // --- sram_we ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_we <= 1'b0;
    end else begin
      sram_we <= 1'b0;
      if (cfg_we_i && cfg_addr_i >= SGU_REG_OFFSET_GEOM && word_idx == 3'd7) begin
        sram_we <= 1'b1;
      end
    end
  end

  // --- sram_wr_addr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_wr_addr <= '0;
    end else if (cfg_we_i && cfg_addr_i >= SGU_REG_OFFSET_GEOM && word_idx == 3'd7) begin
      sram_wr_addr <= ADDR_WIDTH'((cfg_addr_i - SGU_REG_OFFSET_GEOM) >> 5);
    end
  end

  // --- asm_buf ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      asm_buf <= '0;
    end else if (cfg_we_i && cfg_addr_i >= SGU_REG_OFFSET_GEOM) begin
      asm_buf[32*word_idx+:32] <= cfg_wdata_i;
    end
  end

  // --- llut ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (int i = 0; i < DEPTH; i++) llut[i] <= '0;
    end else if (cfg_we_i && cfg_addr_i < SGU_REG_OFFSET_URDF) begin
      llut[cfg_addr_i[5:2]] <= llut_entry_t'(cfg_wdata_i[$bits(llut_entry_t)-1:0]);
    end
  end

  // =========================================================================
  // SRAM Instantiation (Macro Controlled)
  // =========================================================================

`ifdef USE_XILINX_BRAM

  // -------------------------------------------------------------------------
  // Path A: Xilinx Vivado BRAM IP (Single Port)
  // -------------------------------------------------------------------------
  blk_mem_gen_256wr_sp u_geom_mem (
    .clka (clk),
    .ena  (sram_we | read_req_i),                   // 读写请求任意一个有效时，拉高使能
    .wea  (sram_we),                                // 高电平写使能
    .addra(sram_we ? sram_wr_addr : abs_row_addr),  // 3-bit 共享地址线 (写优先或按需切线)
    .dina (asm_buf),                                // 256-bit 数据输入
    .douta(rdata_o)                                 // 256-bit 数据输出
  );

`else

  // -------------------------------------------------------------------------
  // Path B: Generic SRAM (Active-Low Control)
  // -------------------------------------------------------------------------
  sram_sp #(
    .DATA_WIDTH(DATA_WIDTH),
    .DEPTH     (DEPTH)
  ) u_geom_mem (
    .clk (clk),
    .ce_n(~(sram_we | read_req_i)),
    .we_n(~sram_we),
    .addr(sram_we ? sram_wr_addr : abs_row_addr),
    .din (asm_buf),
    .dout(rdata_o)
  );

`endif

endmodule

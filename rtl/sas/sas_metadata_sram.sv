// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_metadata_sram.sv
// Description: SAS Metadata Storage (Dual Port)
//   - Port A: AXI4-Lite Write Only (Host Interface) - 32-bit
//   - Port B: Internal Read Only (Interpolator Interface) - 256-bit
// =============================================================================

`timescale 1ns / 1ps

module sas_metadata_sram
  import sas_pkg::*;
(
  input logic clk,
  input logic rst_n,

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
  localparam int DEPTH = SAS_NUM_LOGICAL_MOTIONS;
  localparam int ADDR_W = $clog2(DEPTH);

  logic [ 3:0] row_addr;
  logic [ 2:0] bank_sel;
  logic [31:0] bank_dout[NUM_BANKS];

  // =========================================================================
  // Combinational Logic
  // =========================================================================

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

  // =========================================================================
  // SRAM Bank Instantiation
  // =========================================================================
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

endmodule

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
  // Only supports writes to 0x4000 - 0x41FF (Offset based)
  // -------------------------------------------------------------------------
  input logic        cfg_en,
  input logic        cfg_we,
  input logic [11:0] cfg_addr,  // Lower bits of address
  input logic [31:0] cfg_wdata,

  // -------------------------------------------------------------------------
  // Port B: Internal Read Interface
  // -------------------------------------------------------------------------
  input  logic               [SAS_MOTION_IDX_W-1:0] read_addr_i,  // Motion ID (0-15)
  output sas_motion_config_t                        read_data_o   // Full 256-bit packet
);

  // -------------------------------------------------------------------------
  // SRAM Bank Instantiation (Implementation using sram_sdp)
  // -------------------------------------------------------------------------
  // The memory is split into 8 banks of 32-bit width to support 
  // sub-word writing from the 32-bit host bus.
  // Full line width: 256 bits (8 x 32 bits).

  localparam int NUM_BANKS = 8;
  localparam int BANK_WIDTH = 32;
  localparam int DEPTH = SAS_NUM_LOGICAL_MOTIONS;  // Expected 16
  localparam int ADDR_W = $clog2(DEPTH);

  // Address Mapping:
  // Motion ID:  addr[8:5] (0-15) -> Row Address
  // Word Index: addr[4:2] (0-7)  -> Bank Select

  logic [ 3:0] row_addr;
  logic [ 2:0] bank_sel;
  logic [31:0] bank_dout[NUM_BANKS];

  assign row_addr = cfg_addr[8:5];
  assign bank_sel = cfg_addr[4:2];

  genvar i;
  generate
    for (i = 0; i < NUM_BANKS; i++) begin : gen_banks
      logic bank_we;
      // Write Enable only for the selected bank
      assign bank_we = cfg_en && cfg_we && (bank_sel == 3'(i));

      sram_sdp #(
        .DATA_WIDTH(BANK_WIDTH),
        .DEPTH     (DEPTH)
      ) u_sram_bank (
        .clk(clk),

        // Write Port (Port A)
        .we_n (~bank_we),              // Active Low
        .waddr(row_addr[ADDR_W-1:0]),  // Truncate/Match width
        .din  (cfg_wdata),

        // Read Port (Port B)
        .re_n (1'b0),                     // Always Enabled (Active Low)
        .raddr(read_addr_i[ADDR_W-1:0]),
        .dout (bank_dout[i])
      );
    end
  endgenerate

  // -------------------------------------------------------------------------
  // Output Mapping
  // -------------------------------------------------------------------------
  // Packing 8 x 32-bit outputs into 256-bit structure
  always_comb begin
    for (int k = 0; k < NUM_BANKS; k++) begin
      read_data_o[k*32+:32] = bank_dout[k];
    end
  end


endmodule

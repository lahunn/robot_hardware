// Implementation Stage: Optimized (Fixed Geometry ROM)
// =============================================================================
// File: local_geom_sram.sv
// Description: Fixed Geometry ROM for SGU.
//              Replaces SRAM with constant lookup from robot_params_pkg.
//              Provides zero-latency combinational output for rdata and count.
// =============================================================================

`timescale 1ns / 1ps

module local_geom_sram
  import scopu_pkg::*, fixed_point_pkg::*, robot_params_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Configuration Port (AXI Stream-like) - Redundant in Fixed Mode
  /* verilator lint_off UNUSEDSIGNAL */
  input logic        cfg_we_i,
  input logic [11:0] cfg_addr_i,
  input logic [31:0] cfg_wdata_i,
  /* verilator lint_on UNUSEDSIGNAL */

  // Read Port (Wide for SGU)
  input logic                  read_req_i,
  input logic [LINK_IDX_W-1:0] link_id_i,   // Current Link
  input logic [ LLUT_ROW_W-1:0] row_idx_i,  // Relative row index for this link

  output logic [PARALLELISM*64-1:0] rdata_o,  // 4 Spheres (64-bit each)
  output logic [  LLUT_COUNT_W-1:0] count_o   // Total sphere count for this link
);

  // =========================================================================
  // Combinational ROM Lookup
  // =========================================================================
  logic [$clog2(FIXED_GEOM_ROW_COUNT)-1:0] abs_row_addr;

  always_comb begin
    abs_row_addr = FIXED_LLUT[link_id_i].start_row + row_idx_i;
  end

  always_comb begin
    if (read_req_i && abs_row_addr < FIXED_GEOM_ROW_COUNT) begin
      rdata_o = FIXED_GEOM_DATA[abs_row_addr];
    end else begin
      rdata_o = '0;
    end
  end

  always_comb begin
    count_o = FIXED_LLUT[link_id_i].count;
  end

endmodule

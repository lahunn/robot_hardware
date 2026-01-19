// Implementation Stage: Functional
// =============================================================================
// File: cht_memory_controller.sv
// Description: Multi-bank controller for Collision History Table (CHT).
//              Supports 8 parallel banks with conflict resolution.
//              Bank 0-7: 512x8 Single Port SRAM.
// =============================================================================

`timescale 1ns / 1ps

module cht_memory_controller
  import scopu_pkg::*;
(
  input  logic            clk,
  input  logic            rst_n,
  input  logic            quu_req_i,
  input  logic            quu_we_i,
  input  logic      [2:0] quu_bank_i,
  input  logic      [8:0] quu_addr_i,
  input  logic      [7:0] quu_wdata_i,
  output logic            quu_grant_o,
  output logic      [7:0] quu_rdata_o,
  input  logic      [3:0] lane_req_i,
  input  logic [3:0][2:0] lane_bank_i,
  input  logic [3:0][8:0] lane_addr_i,
  output logic      [3:0] lane_grant_o,
  output logic [3:0][7:0] lane_rdata_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [7:0]      bank_en;
  logic [7:0]      bank_we;
  logic [7:0][8:0] bank_addr;
  logic [7:0][7:0] bank_wdata;
  logic [7:0][7:0] bank_rdata;
  logic [3:0][2:0] lane_bank_q;
  logic [2:0]      quu_bank_q;

  // =========================================================================
  // Bank Arbitration Logic
  // =========================================================================
  always_comb begin
    bank_en      = 8'b0;
    bank_we      = 8'b0;
    bank_addr    = '{default: 9'd0};
    bank_wdata   = '{default: 8'd0};
    quu_grant_o  = 1'b0;
    lane_grant_o = 4'b0;

    // Handle QUU Channel (Preemptive)
    if (quu_req_i) begin
      bank_en[quu_bank_i]    = 1'b1;
      bank_we[quu_bank_i]    = quu_we_i;
      bank_addr[quu_bank_i]  = quu_addr_i;
      bank_wdata[quu_bank_i] = quu_wdata_i;
      quu_grant_o            = 1'b1;
    end

    // Handle Lane Read Requests (Priority: L0 > L1 > L2 > L3)
    for (int l = 0; l < 4; l++) begin
      if (lane_req_i[l]) begin
        if (!bank_en[lane_bank_i[l]]) begin
          bank_en[lane_bank_i[l]]   = 1'b1;
          bank_we[lane_bank_i[l]]   = 1'b0;
          bank_addr[lane_bank_i[l]] = lane_addr_i[l];
          lane_grant_o[l]           = 1'b1;
        end
      end
    end
  end

  // =========================================================================
  // Sub-module Instantiation: SRAM Banks
  // =========================================================================
  generate
    for (genvar i = 0; i < 8; i++) begin : gen_cht_banks
      sram_sp #(
        .DATA_WIDTH(8),
        .DEPTH(512)
      ) u_bank (
        .clk (clk),
        .ce_n(~bank_en[i]),  // Active low Chip Enable
        .we_n(~bank_we[i]),  // Active low Write Enable
        .addr(bank_addr[i]),
        .din (bank_wdata[i]),
        .dout(bank_rdata[i])
      );
    end
  endgenerate

  // =========================================================================
  // Sequential Logic: Bank Selection Latching
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      lane_bank_q <= '0;
      quu_bank_q  <= '0;
    end else begin
      lane_bank_q <= lane_bank_i;
      quu_bank_q  <= quu_bank_i;
    end
  end

  // =========================================================================
  // Output Data Routing
  // =========================================================================
  always_comb begin
    for (int l = 0; l < 4; l++) begin
      lane_rdata_o[l] = bank_rdata[lane_bank_q[l]];
    end
    quu_rdata_o = bank_rdata[quu_bank_q];
  end

endmodule

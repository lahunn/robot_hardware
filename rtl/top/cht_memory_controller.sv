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
  input  logic                                               clk,
  input  logic                                               rst_n,
  input  logic                                               quu_req_i,
  input  logic                                               quu_we_i,
  input  logic                  [                       2:0] quu_bank_i,
  input  logic                  [$clog2(CHT_BANK_DEPTH)-1:0] quu_addr_i,
  input  logic                  [                       7:0] quu_wdata_i,
  output logic                                               quu_grant_o,
  output logic                  [                       7:0] quu_rdata_o,
  input  logic                  [           PARALLELISM-1:0] lane_req_i,
  input  logic [PARALLELISM-1:0][                       2:0] lane_bank_i,
  input  logic [PARALLELISM-1:0][$clog2(CHT_BANK_DEPTH)-1:0] lane_addr_i,
  output logic                  [           PARALLELISM-1:0] lane_grant_o,
  output logic [PARALLELISM-1:0][                       7:0] lane_rdata_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [CHT_NUM_BANKS-1:0]                             bank_en;
  logic [CHT_NUM_BANKS-1:0]                             bank_we;
  logic [CHT_NUM_BANKS-1:0][$clog2(CHT_BANK_DEPTH)-1:0] bank_addr;
  logic [CHT_NUM_BANKS-1:0][                       7:0] bank_wdata;
  logic [CHT_NUM_BANKS-1:0][                       7:0] bank_rdata;
  logic [  PARALLELISM-1:0][                       2:0] lane_bank_q;
  logic [              2:0]                             quu_bank_q;

  // =========================================================================
  // Bank Arbitration Logic
  // =========================================================================

  // --- bank control signals (Tightly coupled) ---
  always_comb begin
    bank_en    = '0;
    bank_we    = '0;
    bank_addr  = '{default: '0};
    bank_wdata = '{default: 8'd0};

    // QUU Channel (Preemptive)
    if (quu_req_i) begin
      bank_en[quu_bank_i]    = 1'b1;
      bank_we[quu_bank_i]    = quu_we_i;
      bank_addr[quu_bank_i]  = quu_addr_i;
      bank_wdata[quu_bank_i] = quu_wdata_i;
    end

    // Lane Read Requests (Priority: L0 > L1 > ... > L(N-1))
    for (int l = 0; l < PARALLELISM; l++) begin
      if (lane_req_i[l] && !bank_en[lane_bank_i[l]]) begin
        bank_en[lane_bank_i[l]]   = 1'b1;
        bank_we[lane_bank_i[l]]   = 1'b0;
        bank_addr[lane_bank_i[l]] = lane_addr_i[l];
      end
    end
  end

  // --- grant: quu_grant_o ---
  always_comb begin
    quu_grant_o = quu_req_i;
  end

  // --- grant: lane_grant_o ---
  always_comb begin
    lane_grant_o = '0;
    for (int l = 0; l < PARALLELISM; l++) begin
      // Logic must match bank_en selection logic to be correct
      logic [CHT_NUM_BANKS-1:0] prev_bank_en;
      prev_bank_en = '0;
      if (quu_req_i) prev_bank_en[quu_bank_i] = 1'b1;
      for (int m = 0; m < l; m++) begin
        if (lane_req_i[m]) prev_bank_en[lane_bank_i[m]] = 1'b1;
      end

      if (lane_req_i[l] && !prev_bank_en[lane_bank_i[l]]) begin
        lane_grant_o[l] = 1'b1;
      end
    end
  end

  // =========================================================================
  // SRAM Banks
  // =========================================================================
  generate
    for (genvar i = 0; i < CHT_NUM_BANKS; i++) begin : gen_cht_banks
      sram_sp #(
        .DATA_WIDTH(8),
        .DEPTH     (CHT_BANK_DEPTH)
      ) u_bank (
        .clk (clk),
        .ce_n(~bank_en[i]),
        .we_n(~bank_we[i]),
        .addr(bank_addr[i]),
        .din (bank_wdata[i]),
        .dout(bank_rdata[i])
      );
    end
  endgenerate

  // =========================================================================
  // Sequential Logic (Latching)
  // =========================================================================

  // --- lane_bank_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) lane_bank_q <= '0;
    else lane_bank_q <= lane_bank_i;
  end

  // --- quu_bank_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) quu_bank_q <= '0;
    else quu_bank_q <= quu_bank_i;
  end

  // =========================================================================
  // Output Data Routing
  // =========================================================================

  // --- lane_rdata_o ---
  always_comb begin
    for (int l = 0; l < PARALLELISM; l++) begin
      lane_rdata_o[l] = bank_rdata[lane_bank_q[l]];
    end
  end

  // --- quu_rdata_o ---
  always_comb begin
    quu_rdata_o = bank_rdata[quu_bank_q];
  end

endmodule

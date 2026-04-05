// Implementation Stage: Functional
// =============================================================================
// File: cht_memory_subsystem.sv
// Description: Multi-bank CHT Memory Subsystem with 3-Tier Arbitration.
//              Supports 8 parallel banks with conflict resolution.
//              Clients: Broadcast Write (Prio 1), Active CP (Prio 2), Shadow CP (Prio 3).
// =============================================================================

`timescale 1ns / 1ps

module cht_memory_subsystem
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // Port 1: Broadcast Write (Global QUU, Highest Priority, Write-Only)
  // -------------------------------------------------------------------------
  input logic                              broadcast_we_i,
  input logic [                       2:0] broadcast_bank_i,
  input logic [$clog2(CHT_BANK_DEPTH)-1:0] broadcast_addr_i,
  input logic [CHT_DATA_W-1:0]            broadcast_data_i,

  // -------------------------------------------------------------------------
  // Port 2: Active CP (Read Only, High Priority)
  // -------------------------------------------------------------------------
  input  logic                  [           PARALLELISM-1:0] active_req_i,
  input  logic [PARALLELISM-1:0][                       2:0] active_bank_i,
  input  logic [PARALLELISM-1:0][$clog2(CHT_BANK_DEPTH)-1:0] active_addr_i,
  output logic                  [           PARALLELISM-1:0] active_grant_o,
  output logic [PARALLELISM-1:0][CHT_DATA_W-1:0]            active_rdata_o,

  // -------------------------------------------------------------------------
  // Port 3: Shadow CP (Read Only, Low Priority)
  // -------------------------------------------------------------------------
  input  logic                  [           PARALLELISM-1:0] shadow_req_i,
  input  logic [PARALLELISM-1:0][                       2:0] shadow_bank_i,
  input  logic [PARALLELISM-1:0][$clog2(CHT_BANK_DEPTH)-1:0] shadow_addr_i,
  output logic                  [           PARALLELISM-1:0] shadow_grant_o,
  output logic [PARALLELISM-1:0][CHT_DATA_W-1:0]            shadow_rdata_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [CHT_NUM_BANKS-1:0]                             bank_wr_en_n;
  logic [CHT_NUM_BANKS-1:0][$clog2(CHT_BANK_DEPTH)-1:0] bank_wr_addr;
  logic [CHT_NUM_BANKS-1:0][CHT_DATA_W-1:0]            bank_wr_data;

  logic [CHT_NUM_BANKS-1:0]                             bank_rd_en_n;
  logic [CHT_NUM_BANKS-1:0][$clog2(CHT_BANK_DEPTH)-1:0] bank_rd_addr;
  logic [CHT_NUM_BANKS-1:0][CHT_DATA_W-1:0]            bank_rdata;

  // Latched Bank Selections for Read Data Muxing
  logic [  PARALLELISM-1:0][                       2:0] active_bank_q;
  logic [  PARALLELISM-1:0][                       2:0] shadow_bank_q;

  // =========================================================================
  // Bank Arbitration Logic
  // =========================================================================

  // --- Write Port Arbitration (Broadcast Write - QUU) ---
  // Highest priority for updates, but now independent from reads.
  always_comb begin
    bank_wr_en_n = '{default: 1'b1};
    bank_wr_addr = '{default: '0};
    bank_wr_data = '{default: '0};

    if (broadcast_we_i) begin
      bank_wr_en_n[broadcast_bank_i] = 1'b0;
      bank_wr_addr[broadcast_bank_i] = broadcast_addr_i;
      bank_wr_data[broadcast_bank_i] = broadcast_data_i;
    end
  end

  // --- Read Port Arbitration (Active CP & Shadow CP) ---
  // Multiple lanes may conflict on banks; Active CP has priority over Shadow CP.
  always_comb begin
    bank_rd_en_n   = '{default: 1'b1};
    bank_rd_addr   = '{default: '0};
    active_grant_o = '0;
    shadow_grant_o = '0;

    // 1. Process Active CP Requests (High Priority)
    for (int l = 0; l < PARALLELISM; l++) begin
      if (active_req_i[l]) begin
        // Check if read port for this bank is still available
        if (bank_rd_en_n[active_bank_i[l]]) begin
          bank_rd_en_n[active_bank_i[l]] = 1'b0;
          bank_rd_addr[active_bank_i[l]] = active_addr_i[l];
          active_grant_o[l]              = 1'b1;
        end
      end
    end

    // 2. Process Shadow CP Requests (Low Priority)
    for (int l = 0; l < PARALLELISM; l++) begin
      if (shadow_req_i[l]) begin
        // Check if read port for this bank is still available
        if (bank_rd_en_n[shadow_bank_i[l]]) begin
          bank_rd_en_n[shadow_bank_i[l]] = 1'b0;
          bank_rd_addr[shadow_bank_i[l]] = shadow_addr_i[l];
          shadow_grant_o[l]              = 1'b1;
        end
      end
    end
  end

  // =========================================================================
  // SRAM Banks
  // =========================================================================
  generate
    for (genvar i = 0; i < CHT_NUM_BANKS; i++) begin : gen_cht_banks
      sram_sdp #(
        .DATA_WIDTH(CHT_DATA_W),
        .DEPTH     (CHT_BANK_DEPTH)
      ) u_bank (
        .clk  (clk),
        .we_n (bank_wr_en_n[i]),
        .waddr(bank_wr_addr[i]),
        .din  (bank_wr_data[i]),
        .re_n (bank_rd_en_n[i]),
        .raddr(bank_rd_addr[i]),
        .dout (bank_rdata[i])
      );
    end
  endgenerate

  // =========================================================================
  // Sequential Logic (Latching for Read Return)
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      active_bank_q <= '0;
      shadow_bank_q <= '0;
    end else begin
      active_bank_q <= active_bank_i;
      shadow_bank_q <= shadow_bank_i;
    end
  end

  // =========================================================================
  // Output Data Routing
  // =========================================================================

  // --- Active CP ---
  always_comb begin
    for (int l = 0; l < PARALLELISM; l++) begin
      active_rdata_o[l] = bank_rdata[active_bank_q[l]];
    end
  end

  // --- Shadow CP ---
  always_comb begin
    for (int l = 0; l < PARALLELISM; l++) begin
      shadow_rdata_o[l] = bank_rdata[shadow_bank_q[l]];
    end
  end

endmodule

// Implementation Stage: Functional
// =============================================================================
// File: cht_memory_subsystem.sv
// Description: Multi-bank CHT Memory Subsystem with 3-Tier Arbitration.
//              Supports 8 parallel banks with conflict resolution.
//              Clients: QUU (Prio 1), Active CP (Prio 2), Shadow CP (Prio 3).
// =============================================================================

`timescale 1ns / 1ps

module cht_memory_subsystem
  import scopu_pkg::*;
(
  input  logic                                               clk,
  input  logic                                               rst_n,

  // -------------------------------------------------------------------------
  // Port 1: QUU (Read-Modify-Write, Highest Priority)
  // -------------------------------------------------------------------------
  input  logic                                               quu_req_i,
  input  logic                                               quu_we_i,
  input  logic                  [                       2:0] quu_bank_i,
  input  logic                  [$clog2(CHT_BANK_DEPTH)-1:0] quu_addr_i,
  input  logic                  [                       7:0] quu_wdata_i,
  output logic                                               quu_grant_o,
  output logic                  [                       7:0] quu_rdata_o,

  // -------------------------------------------------------------------------
  // Port 2: Active CP (Read Only, High Priority)
  // -------------------------------------------------------------------------
  input  logic                  [           PARALLELISM-1:0] active_req_i,
  input  logic [PARALLELISM-1:0][                       2:0] active_bank_i,
  input  logic [PARALLELISM-1:0][$clog2(CHT_BANK_DEPTH)-1:0] active_addr_i,
  output logic                  [           PARALLELISM-1:0] active_grant_o,
  output logic [PARALLELISM-1:0][                       7:0] active_rdata_o,
  output logic                                               active_stall_o,

  // -------------------------------------------------------------------------
  // Port 3: Shadow CP (Read Only, Low Priority)
  // -------------------------------------------------------------------------
  input  logic                  [           PARALLELISM-1:0] shadow_req_i,
  input  logic [PARALLELISM-1:0][                       2:0] shadow_bank_i,
  input  logic [PARALLELISM-1:0][$clog2(CHT_BANK_DEPTH)-1:0] shadow_addr_i,
  output logic                  [           PARALLELISM-1:0] shadow_grant_o,
  output logic [PARALLELISM-1:0][                       7:0] shadow_rdata_o,
  output logic                                               shadow_stall_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [CHT_NUM_BANKS-1:0]                             bank_en;
  logic [CHT_NUM_BANKS-1:0]                             bank_we;
  logic [CHT_NUM_BANKS-1:0][$clog2(CHT_BANK_DEPTH)-1:0] bank_addr;
  logic [CHT_NUM_BANKS-1:0][                       7:0] bank_wdata;
  logic [CHT_NUM_BANKS-1:0][                       7:0] bank_rdata;

  // Latched Bank Selections for Read Data Muxing
  logic [              2:0]                             quu_bank_q;
  logic [  PARALLELISM-1:0][                       2:0] active_bank_q;
  logic [  PARALLELISM-1:0][                       2:0] shadow_bank_q;

  // =========================================================================
  // Bank Arbitration Logic
  // =========================================================================

  always_comb begin
    // Default values
    bank_en    = '0;
    bank_we    = '0;
    bank_addr  = '{default: '0};
    bank_wdata = '{default: 8'd0};

    quu_grant_o    = 1'b0;
    active_grant_o = '0;
    shadow_grant_o = '0;

    // 1. Process QUU Request (Highest Priority)
    if (quu_req_i) begin
      bank_en[quu_bank_i]    = 1'b1;
      bank_we[quu_bank_i]    = quu_we_i;
      bank_addr[quu_bank_i]  = quu_addr_i;
      bank_wdata[quu_bank_i] = quu_wdata_i;
      quu_grant_o            = 1'b1;
    end

    // 2. Process Active CP Requests (High Priority)
    for (int l = 0; l < PARALLELISM; l++) begin
      if (active_req_i[l]) begin
        // Check if bank is free
        if (!bank_en[active_bank_i[l]]) begin
          bank_en[active_bank_i[l]]   = 1'b1;
          bank_we[active_bank_i[l]]   = 1'b0; // Read Only
          bank_addr[active_bank_i[l]] = active_addr_i[l];
          active_grant_o[l]           = 1'b1;
        end
      end
    end

    // 3. Process Shadow CP Requests (Low Priority)
    for (int l = 0; l < PARALLELISM; l++) begin
      if (shadow_req_i[l]) begin
        // Check if bank is free
        if (!bank_en[shadow_bank_i[l]]) begin
          bank_en[shadow_bank_i[l]]   = 1'b1;
          bank_we[shadow_bank_i[l]]   = 1'b0; // Read Only
          bank_addr[shadow_bank_i[l]] = shadow_addr_i[l];
          shadow_grant_o[l]           = 1'b1;
        end
      end
    end
  end

  // =========================================================================
  // Stall Generation
  // =========================================================================
  // If ANY requested lane is not granted, the whole pipeline must stall.
  
  always_comb begin
    active_stall_o = |(active_req_i & ~active_grant_o);
    shadow_stall_o = |(shadow_req_i & ~shadow_grant_o);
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
  // Sequential Logic (Latching for Read Return)
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      quu_bank_q    <= '0;
      active_bank_q <= '0;
      shadow_bank_q <= '0;
    end else begin
      // We assume the requester holds the bank ID stable during wait,
      // but strictly we should latch it when grant is high.
      // However, typical synchronous SRAM usage latches inputs every cycle.
      // To match 1-cycle latency, we just delay the bank ID.
      
      // Optimization: Only update if req was granted? 
      // For simple pipeline alignment, standard pipeline register behavior is best.
      quu_bank_q    <= quu_bank_i;
      active_bank_q <= active_bank_i;
      shadow_bank_q <= shadow_bank_i;
    end
  end

  // =========================================================================
  // Output Data Routing
  // =========================================================================

  // --- QUU ---
  always_comb begin
    quu_rdata_o = bank_rdata[quu_bank_q];
  end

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

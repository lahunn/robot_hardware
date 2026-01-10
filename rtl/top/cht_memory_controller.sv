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
  input logic clk,
  input logic rst_n,

  // 1. QUU / Maintenance Port (Priority: Highest)
  // Supports Read (req=1, we=0) and Write (req=1, we=1).
  // Used by QUU for RMW updates and by AXI for initialization.
  input logic       quu_req_i,
  input logic       quu_we_i,
  input logic [2:0] quu_bank_i,
  input logic [8:0] quu_addr_i,
  input logic [7:0] quu_wdata_i,
  output logic      quu_grant_o,
  output logic [7:0] quu_rdata_o,

  // 2. Parallel Prediction Ports (4 Lanes from Predictor)
  // Read-Only access.
  input logic      [3:0] lane_req_i,
  input logic [3:0][2:0] lane_bank_i,
  input logic [3:0][8:0] lane_addr_i,

  // Output status and data back to lanes
  output logic      [3:0] lane_grant_o,  // 1 if lane access succeeded
  output logic [3:0][7:0] lane_rdata_o
);

  // -------------------------------------------------------------------------
  // 1. Bank Arbitration Logic (Per Bank)
  // -------------------------------------------------------------------------

  logic [7:0]      bank_en;
  logic [7:0]      bank_we;
  logic [7:0][8:0] bank_addr;
  logic [7:0][7:0] bank_wdata;
  logic [7:0][7:0] bank_rdata;

  always_comb begin
    // Defaults: No access, no grant
    bank_en      = 8'b0;
    bank_we      = 8'b0;
    bank_addr    = '{default: 9'd0};
    bank_wdata   = '{default: 8'd0};
    
    quu_grant_o  = 1'b0;
    lane_grant_o = 4'b0;

    // A. Handle QUU Channel (Preemptive)
    if (quu_req_i) begin
      bank_en[quu_bank_i]    = 1'b1;
      bank_we[quu_bank_i]    = quu_we_i;
      bank_addr[quu_bank_i]  = quu_addr_i;
      bank_wdata[quu_bank_i] = quu_wdata_i;
      quu_grant_o            = 1'b1;
    end

    // B. Handle Lane Read Requests (Priority: L0 > L1 > L2 > L3)
    // Only granted if the target bank is NOT occupied by QUU or higher priority lane.
    for (int l = 0; l < 4; l++) begin
      if (lane_req_i[l]) begin
        if (!bank_en[lane_bank_i[l]]) begin
          bank_en[lane_bank_i[l]]   = 1'b1;
          bank_we[lane_bank_i[l]]   = 1'b0;  // Prediction is always a read
          bank_addr[lane_bank_i[l]] = lane_addr_i[l];
          lane_grant_o[l]           = 1'b1;
        end
      end
    end
  end

  // -------------------------------------------------------------------------
  // 2. SRAM Bank Instances (8 x 512x8)
  // -------------------------------------------------------------------------
  generate
    for (genvar i = 0; i < 8; i++) begin : gen_cht_banks
      sram_1024x32_sp #(
        .ADDR_WIDTH(9),
        .DATA_WIDTH(8)
      ) u_bank (
        .clk   (clk),
        .rst_n (rst_n),
        .addr_i(bank_addr[i]),
        .we_i  (bank_we[i]),
        .data_i(bank_wdata[i]),
        .data_o(bank_rdata[i])
      );
    end
  endgenerate

  // -------------------------------------------------------------------------
  // 3. Output Data Alignment (Read Response)
  // -------------------------------------------------------------------------
  // SRAM has 1-cycle read latency. We latch bank selections to route return data.

  logic [3:0][2:0] lane_bank_q;
  logic [2:0]      quu_bank_q;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      lane_bank_q <= '0;
      quu_bank_q  <= '0;
    end else begin
      lane_bank_q <= lane_bank_i;
      quu_bank_q  <= quu_bank_i;
    end
  end

  always_comb begin
    // Route for Lanes
    for (int l = 0; l < 4; l++) begin
      lane_rdata_o[l] = bank_rdata[lane_bank_q[l]];
    end
    
    // Route for QUU
    quu_rdata_o = bank_rdata[quu_bank_q];
  end

endmodule

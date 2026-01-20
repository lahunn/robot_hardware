// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_rpu.sv
// Description: SAS Result Processing Unit. Aggregates results from 4 S-COPUs.
// =============================================================================

`timescale 1ns / 1ps

module sas_rpu
  import scopu_pkg::*, sas_pkg::*;
(
  input  logic              clk,
  input  logic              rst_n,

  // Control
  input  logic              batch_start_i,

  // Result Stream (from 4 S-COPUs)
  input  logic [SAS_GROUP_SIZE-1:0] result_valid_i,
  input  result_t [SAS_GROUP_SIZE-1:0] result_data_i,
  // Note: Motion ID is implicit via index (S-COPU i handles Motion i)

  // Feedback to Query Generator
  output logic [SAS_GROUP_SIZE-1:0] motion_stop_o,

  // Host Interface (Read Results)
  input  logic              cfg_we,
  input  logic [15:0]       cfg_addr,
  output logic [31:0]       cfg_rdata
);

  // =========================================================================
  // Internal State
  // =========================================================================
  logic [SAS_GROUP_SIZE-1:0] collision_mask;

  // =========================================================================
  // Update Logic
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      collision_mask <= '0;
    end else begin
      if (batch_start_i) begin
        collision_mask <= '0;
      end else begin
        for (int i = 0; i < SAS_GROUP_SIZE; i++) begin
           if (result_valid_i[i] && result_data_i[i].collision) begin
              collision_mask[i] <= 1'b1;
           end
        end
      end
    end
  end

  // =========================================================================
  // Output Logic
  // =========================================================================
  assign motion_stop_o = collision_mask;

  // =========================================================================
  // Readback Interface
  // =========================================================================
  // 0x5050: Collision Mask (Lower 16 bits)
  
  always_comb begin
    cfg_rdata = 32'h0;
    if (cfg_addr == 16'h5050) begin
      cfg_rdata = {32'd0 | collision_mask};
    end
  end

endmodule
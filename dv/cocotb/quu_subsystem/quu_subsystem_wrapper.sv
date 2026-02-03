// Wrapper for Global QUU Subsystem Integration
// Simulates: 4x Node Adapters -> Global QUU -> 4x Local CHTs (Simulated)
// Purpose: Verify end-to-end flow of collision updates.

`timescale 1ns / 1ps

module quu_subsystem_wrapper
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // Stimulus Interface (Simulating 4 Cores * 2 CDUs = 8 Lanes)
  // -------------------------------------------------------------------------
  // Flattened for easy driving from Cocotb
  // Core 0: Lanes [0,1], Core 1: Lanes [2,3] ...
  input  logic        [7:0] sim_lane_valid_i,
  input  cdu_result_t [7:0] sim_cdu_result_i,
  output logic        [7:0] sim_lane_ready_o,

  // Config
  input logic [15:0] cfg_prob_thresh_i,

  // -------------------------------------------------------------------------
  // Observation Interface (Inspect Master & Local CHTs)
  // -------------------------------------------------------------------------
  // We use the "Active" port of Local CHTs to read back data for verification
  // One read port per Core.
  input  logic      [3:0] verify_req_i,
  input  logic [3:0][2:0] verify_bank_i,
  input  logic [3:0][8:0] verify_addr_i,
  output logic [3:0][7:0] verify_rdata_o,

  // Expose Broadcast Command for checking
  output cht_write_req_t mon_broadcast_cmd_o
);

  // =========================================================================
  // Interconnects
  // =========================================================================

  // Node Adapter -> Global QUU
  logic            [3:0] node_req_valid;
  quu_update_req_t [3:0] node_req_data;
  logic            [3:0] node_req_ready;

  // Global QUU -> Broadcast
  cht_write_req_t        broadcast_cmd;

  assign mon_broadcast_cmd_o = broadcast_cmd;

  // =========================================================================
  // 1. Instantiate 4 Node Adapters (One per Core)
  // =========================================================================
  genvar k;
  generate
    for (k = 0; k < 4; k++) begin : gen_nodes
      quu_node_adapter u_node (
        .clk         (clk),
        .rst_n       (rst_n),
        .soft_rst_n_i(rst_n),                     // Tied to main reset for sim
        // 2 Lanes per Core
        .lane_valid_i(sim_lane_valid_i[k*2+:2]),
        .cdu_result_i(sim_cdu_result_i[k*2+:2]),
        .lane_ready_o(sim_lane_ready_o[k*2+:2]),

        .cfg_prob_thresh_i(cfg_prob_thresh_i),

        // To Global QUU
        .update_req_valid_o(node_req_valid[k]),
        .update_req_data_o (node_req_data[k]),
        .update_req_ready_i(node_req_ready[k])
      );
    end
  endgenerate

  // =========================================================================
  // 2. Instantiate Global QUU
  // =========================================================================
  global_quu u_global_quu (
    .clk         (clk),
    .rst_n       (rst_n),
    .soft_rst_n_i(rst_n),

    .update_req_valid_i(node_req_valid),
    .update_req_data_i (node_req_data),
    .update_req_ready_o(node_req_ready),

    .broadcast_cmd_o(broadcast_cmd)
  );

  // =========================================================================
  // 3. Instantiate 4 Local CHTs (Receivers)
  // =========================================================================
  // They all receive the same broadcast command

  generate
    for (k = 0; k < 4; k++) begin : gen_local_chts
      logic [1:0]      dummy_grant;  // PARALLELISM=2
      logic [1:0][7:0] active_rdata;

      cht_memory_subsystem u_cht (
        .clk  (clk),
        .rst_n(rst_n),

        // Port 1: Broadcast Write
        .broadcast_we_i  (broadcast_cmd.we),
        .broadcast_bank_i(broadcast_cmd.bank),
        .broadcast_addr_i(broadcast_cmd.addr),
        .broadcast_data_i(broadcast_cmd.data),

        // Port 2: Active Read (Used for Verification)
        // We only use Lane 0 of the port for verification read
        .active_req_i  ({1'b0, verify_req_i[k]}),
        .active_bank_i ({3'd0, verify_bank_i[k]}),
        .active_addr_i ({9'd0, verify_addr_i[k]}),
        .active_grant_o(dummy_grant),               // Ignored in verification flow usually, assuming no conflict
        .active_rdata_o(active_rdata),
        .active_stall_o(),

        // Port 3: Shadow (Unused)
        .shadow_req_i  (2'd0),
        .shadow_bank_i ('0),
        .shadow_addr_i ('0),
        .shadow_grant_o(),
        .shadow_rdata_o(),
        .shadow_stall_o()
      );

      assign verify_rdata_o[k] = active_rdata[0];
    end
  endgenerate

endmodule

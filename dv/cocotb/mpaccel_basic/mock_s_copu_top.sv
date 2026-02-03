// Mock s_copu_top module for system integration testing
// Updated to match v1.3 Interface (Dual Channel + Global QUU)
`timescale 1ns / 1ps

module s_copu_top
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // 1. Host Interface (Input Stream) - DUAL CHANNEL
  input  logic          [1:0] rx_valid,
  output logic          [1:0] rx_ready,
  input  joint_angles_t [1:0] rx_data,

  // 2. Host Interface (Output Result) - DUAL CHANNEL
  output logic [1:0] valid_o,
  output logic [1:0] collision_o,
  output logic       busy_o,

  // 3. Configuration Interface
  input  logic        scopu_en_i,
  input  logic        soft_rst_i,
  input  logic        cfg_en,
  input  logic        cfg_write_en,
  input  logic [31:0] cfg_addr,
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata,

  // 4. Global QUU Interface
  output logic            quu_update_req_valid_o,
  output quu_update_req_t quu_update_req_data_o,
  input  logic            quu_update_req_ready_i,
  input  cht_write_req_t  cht_broadcast_i
);

    // Simple ready handshake (Always Ready)
    assign rx_ready = 2'b11;
    
    // Outputs (Always Idle)
    assign valid_o = 2'b00;
    assign collision_o = 2'b00;
    assign busy_o = 0;

    // QUU Stub
    assign quu_update_req_valid_o = 0;
    assign quu_update_req_data_o = '0;

    // Bus Responder
    // Returns 0 to match real RTL behavior
    always_comb begin
        cfg_rdata = 32'd0;
    end

endmodule
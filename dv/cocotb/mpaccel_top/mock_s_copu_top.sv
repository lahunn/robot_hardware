// Mock s_copu_top module for system integration testing
// Replaces the complex internal logic with a simple bus responder
`timescale 1ns / 1ps

module s_copu_top
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  input  logic           rx_valid,
  output logic           rx_ready,
  input  joint_angles_t  rx_data,

  output logic           valid_o,
  output logic           collision_o,
  output logic           busy_o,

  input  logic           scopu_en_i,
  input  logic           soft_rst_i,

  // Broadcast Configuration
  input  logic        cfg_en,
  input  logic        cfg_write_en,
  input  logic [31:0] cfg_addr,
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata
);

    // Simple ready handshake
    assign rx_ready = 1'b1; 
    assign valid_o = 0;
    assign collision_o = 0;
    assign busy_o = 0;

    // Bus Responder (Address 0x1000 range)
    // If address matches 0x1xxx, we return a mock value
    // Let's assume each core has ID.
    // In top level loop:
    // This is instantiated multiple times. 
    // cfg_rdata_scopu[i] is connected.
    
    // Simple mock register at offset 0x0
    // Relative to s_copu base.
    
    // Changed to combinatorial read to match AXI Wrapper expectation
    always_comb begin
        cfg_rdata = 32'd0;
        if (cfg_en && !cfg_write_en) begin
            // Return some ID based on address
            // If top level logic routes all broadcast, we just answer
            cfg_rdata = 32'h5C09_0000; // SCOPU Magic
        end
    end

endmodule

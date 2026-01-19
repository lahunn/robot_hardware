// Mock S-COPU for SAS Top Unit Test
`timescale 1ns / 1ps

module s_copu_top
  import scopu_pkg::*;
(
  input  logic clk,
  input  logic rst_n,
  input  logic rx_valid,
  output logic rx_ready,
  input  joint_angles_t rx_data,
  input  logic [7:0] rx_user,
  
  output logic tx_valid,
  input  logic tx_ready,
  output result_t tx_data,
  output logic [7:0] tx_user,
  output logic irq_o,
  
  input  logic cfg_write_en,
  input  logic [31:0] cfg_addr,
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata
);
  assign rx_ready = 1'b1;
  assign irq_o = 0;
  assign cfg_rdata = 32'hDEADBEEF;
  
  // Pipeline delay (1 cycle)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      tx_valid <= 0;
      tx_user <= 0;
      tx_data <= 0;
    end else begin
      tx_valid <= rx_valid;
      tx_user  <= rx_user;
      // Mock Collision: If 1st angle LSB is 1 -> Collision
      tx_data.collision <= rx_data.angles[0][0]; 
      tx_data.padding <= 0;
    end
  end
endmodule

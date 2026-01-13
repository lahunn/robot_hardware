// Implementation Stage: Functional
// =============================================================================
// File: skid_buffer.sv
// Description: Pipeline handshake buffer (Skid Buffer)
//              Breaks timing paths on Ready/Valid interface.
//              Full throughput (1 item per cycle).
// =============================================================================

`timescale 1ns/1ps

module skid_buffer #(
    parameter int WIDTH = 32
)(
    input  logic             clk,
    input  logic             rst_n,
    
    input  logic             valid_i,
    output logic             ready_o,
    input  logic [WIDTH-1:0] data_i,
    
    output logic             valid_o,
    input  logic             ready_i,
    output logic [WIDTH-1:0] data_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic [WIDTH-1:0] buf_data;
  logic             buf_valid;
  logic [WIDTH-1:0] out_data;
  logic             out_valid;

  // =========================================================================
  // Output Assignments
  // =========================================================================
  assign ready_o = !buf_valid;
  assign valid_o = out_valid;
  assign data_o  = out_data;

  // =========================================================================
  // Skid Buffer Sequential Logic
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      buf_valid <= 1'b0;
      out_data  <= '0;
      buf_data  <= '0;
    end else begin
      // Output Stage: Can accept or is empty
      if (ready_i || !out_valid) begin
        if (buf_valid) begin
          out_valid <= 1'b1;
          out_data  <= buf_data;
          buf_valid <= 1'b0;
        end else if (valid_i) begin
          out_valid <= 1'b1;
          out_data  <= data_i;
        end else begin
          out_valid <= 1'b0;
        end
      end
      
      // Buffer Stage: Output is stalled and we have valid input with empty buffer
      if (!ready_i && out_valid && valid_i && !buf_valid) begin
        buf_valid <= 1'b1;
        buf_data  <= data_i;
      end
    end
  end

endmodule

// Implementation Stage: Functional
// =============================================================================
// File: skid_buffer.sv
// Description: Pipeline handshake buffer (Skid Buffer)
//              Breaks timing paths on Ready/Valid interface.
//              Full throughput (1 item per cycle).
// =============================================================================

`timescale 1ns / 1ps

module skid_buffer #(
  parameter int WIDTH = 32
) (
  input logic clk,
  input logic rst_n,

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
  // Combinational Assignments
  // =========================================================================
  always_comb begin
    ready_o = !buf_valid;
  end

  always_comb begin
    valid_o = out_valid;
  end

  always_comb begin
    data_o = out_data;
  end

  // =========================================================================
  // Sequential Logic (One variable per block)
  // =========================================================================

  // --- out_valid ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
    end else if (ready_i || !out_valid) begin
      if (buf_valid) out_valid <= 1'b1;
      else if (valid_i) out_valid <= 1'b1;
      else out_valid <= 1'b0;
    end
  end

  // --- out_data ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_data <= '0;
    end else if (ready_i || !out_valid) begin
      if (buf_valid) out_data <= buf_data;
      else if (valid_i) out_data <= data_i;
    end
  end

  // --- buf_valid ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      buf_valid <= 1'b0;
    end else begin
      if (ready_i || !out_valid) begin
        if (buf_valid) buf_valid <= 1'b0;
      end else if (!ready_i && out_valid && valid_i && !buf_valid) begin
        buf_valid <= 1'b1;
      end
    end
  end

  // --- buf_data ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      buf_data <= '0;
    end else if (!ready_i && out_valid && valid_i && !buf_valid) begin
      buf_data <= data_i;
    end
  end

endmodule

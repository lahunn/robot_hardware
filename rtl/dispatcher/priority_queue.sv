// Implementation Stage: Functional
// =============================================================================
// File: priority_queue.sv
// Description: Priority/Collision Queue for dispatcher
// Project: S-COPU Hardware Accelerator
// Notes:
// - Queues pred_packet_t or cdu_task_t based on collision priority
// - Imports scopu_pkg (pred_packet_t, cdu_task_t)
// =============================================================================

`timescale 1ns / 1ps

module priority_queue
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic flush_i,

  input  logic      we_i,
  input  cdu_task_t wdata_i,
  output logic      full_o,

  input  logic      re_i,
  output cdu_task_t rdata_o,
  output logic      empty_o,
  output logic      valid_o
);

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================
  sync_fifo #(
    .WIDTH($bits(cdu_task_t)),
    .DEPTH(8)
  ) u_fifo (
    .clk         (clk),
    .rst_n       (rst_n),
    .flush       (flush_i),
    .we          (we_i),
    .wdata       (wdata_i),
    .full        (full_o),
    .re          (re_i),
    .rdata       (rdata_o),
    .empty       (empty_o),
    .almost_empty()
  );

  // =========================================================================
  // Output Valid Flag Logic
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      valid_o <= 1'b0;
    end else if (flush_i) begin
      valid_o <= 1'b0;
    end else begin
      valid_o <= re_i && !empty_o;
    end
  end

endmodule

// Implementation Stage: Functional
// =============================================================================
// File: result_collector.sv
// Description: Aggregates results from CDU cores and tracks batch completion.
// Project: S-COPU Hardware Accelerator
// Notes:
// - Uses a counter to track in-flight tasks.
// - Sticky collision flag persists until batch_start_i.
// =============================================================================

`timescale 1ns / 1ps

module result_collector
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Control
  input logic batch_start_i,
  input logic all_tasks_sent_i,
  input logic cdu_idle_i,

  // From CDU Cores
  input logic        [NUM_CDUS-1:0] cdu_valid_i,
  input cdu_result_t [NUM_CDUS-1:0] cdu_result_i,

  // Status/Interrupt
  output logic irq_done_o,
  output logic final_result_o,
  output logic is_busy_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  logic collision_sticky;
  logic batch_active_q;
  logic started_processing_q;

  // =========================================================================
  // Combinational Logic
  // =========================================================================
  always_comb begin
    irq_done_o = batch_active_q && started_processing_q && all_tasks_sent_i && cdu_idle_i;
  end

  always_comb begin
    is_busy_o = batch_active_q;
  end

  always_comb begin
    final_result_o = collision_sticky;
  end

  // =========================================================================
  // Sequential Logic (One variable per block)
  // =========================================================================

  // --- collision_sticky ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      collision_sticky <= 1'b0;
    end else if (!soft_rst_n_i) begin
      collision_sticky <= 1'b0;
    end else if (batch_start_i) begin
      collision_sticky <= 1'b0;
    end else begin
      for (int i = 0; i < NUM_CDUS; i++) begin
        if (cdu_valid_i[i] && cdu_result_i[i].collision) begin
          collision_sticky <= 1'b1;
          // synopsys translate_off
          $display("[%t] CORE RESULT: CDU Core %d reported COLLISION! Sphere %d at (%d, %d, %d)", 
                   $time, i, cdu_result_i[i].sphere_idx, 
                   cdu_result_i[i].cx, cdu_result_i[i].cy, cdu_result_i[i].cz);
          // synopsys translate_on
        end
      end
    end
  end

  // --- started_processing_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      started_processing_q <= 1'b0;
    end else if (batch_start_i) begin
      started_processing_q <= 1'b0;
    end else if (!all_tasks_sent_i) begin
      started_processing_q <= 1'b1;
    end
  end

  // --- batch_active_q ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      batch_active_q <= 1'b0;
    end else if (!soft_rst_n_i) begin
      batch_active_q <= 1'b0;
    end else if (batch_start_i) begin
      batch_active_q <= 1'b1;
    end else if (irq_done_o) begin
      batch_active_q <= 1'b0;
    end
  end

endmodule

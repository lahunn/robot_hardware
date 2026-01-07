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
  input  logic           clk,
  input  logic           rst_n,

  // Control
  input  logic           batch_start_i,
  input  logic [3:0]     dispatches_i,
  input  logic           all_tasks_sent_i,

  // From 4 CDU Cores
  input  logic [3:0]     cdu_valid_i,
  input  cdu_result_t [3:0] cdu_result_i,

  // Status/Interrupt
  output logic           irq_done_o,
  output logic           final_result_o,
  output logic           is_busy_o
);

  // -------------------------------------------------------------------------
  // 1. In-Flight Counter
  // -------------------------------------------------------------------------
  // Max 64 spheres, 8-bit counter is plenty.
  logic [7:0] in_flight_cnt;
  
  // Calculate how many results came back and how many tasks were sent
  logic [2:0] results_returned;
  logic [2:0] tasks_dispatched;
  always_comb begin
    results_returned = 3'd0;
    tasks_dispatched = 3'd0;
    for (int i=0; i<4; i++) begin
        if (cdu_valid_i[i])  results_returned = results_returned + 1;
        if (dispatches_i[i]) tasks_dispatched = tasks_dispatched + 1;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        in_flight_cnt <= 0;
    end else if (batch_start_i) begin
        in_flight_cnt <= 0;
    end else begin
        // Counter = Counter + (New Tasks) - (Returned Results)
        in_flight_cnt <= in_flight_cnt + 8'(tasks_dispatched) - 8'(results_returned);
        
        if (all_tasks_sent_i && in_flight_cnt != 0 && $time % 100 == 0) begin
            $display("[COLLECTOR] Waiting for CDU: InFlight=%0d", in_flight_cnt);
        end
    end
  end

  // -------------------------------------------------------------------------
  // 2. Sticky Collision Bit
  // -------------------------------------------------------------------------
  logic collision_sticky;
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        collision_sticky <= 1'b0;
    end else if (batch_start_i) begin
        collision_sticky <= 1'b0;
    end else begin
        for (int i=0; i<4; i++) begin
            if (cdu_valid_i[i] && cdu_result_i[i].collision) begin
                collision_sticky <= 1'b1;
                $display("[COLLECTOR] COLLISION! Sphere ID: %0d at T=%0t", cdu_result_i[i].sphere_idx, $time);
            end
        end
    end
  end

  // -------------------------------------------------------------------------
  // 3. Completion Logic
  // -------------------------------------------------------------------------
  logic batch_done_q;

  // Batch is done when front-end is finished AND all dispatched tasks are back
  assign irq_done_o = all_tasks_sent_i && (in_flight_cnt == 0) && !batch_done_q;
  assign is_busy_o  = (in_flight_cnt != 0) || !all_tasks_sent_i;
  assign final_result_o = collision_sticky;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        batch_done_q <= 1'b0;
    end else if (batch_start_i) begin
        batch_done_q <= 1'b0;
    end else if (irq_done_o) begin
        batch_done_q <= 1'b1;
    end
  end

endmodule

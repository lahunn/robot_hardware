// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_interpolator_channel.sv
// Description: Single Interpolator Channel
//   - Fetches metadata for an assigned motion
//   - Generates pose sequence (P = P_start + i * Delta)
//   - Streams to assigned S-COPU core
// =============================================================================

`timescale 1ns / 1ps

module sas_interpolator_channel
  import sas_pkg::*, scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_i,

  // -------------------------------------------------------------------------
  // Scheduler Interface
  // -------------------------------------------------------------------------
  input logic               start_i,  // Trigger new motion
  input sas_motion_config_t config_i, // Motion Configuration (Pre-fetched)

  output logic busy_o,  // Channel is active
  output logic done_o,  // Motion complete

  // -------------------------------------------------------------------------
  // S-COPU Interface
  // -------------------------------------------------------------------------
  input  logic          core_ready_i,
  output logic          core_valid_o,
  output joint_angles_t core_data_o
);

  // -------------------------------------------------------------------------
  // State Machine
  // -------------------------------------------------------------------------
  typedef enum logic [1:0] {
    ST_IDLE,
    ST_RUN,   // Interpolate & Stream
    ST_DONE   // Report completion
  } state_e;

  state_e state_q, state_d;

  // -------------------------------------------------------------------------
  // Context Registers
  // -------------------------------------------------------------------------
  sas_channel_ctx_t ctx;

  // -------------------------------------------------------------------------
  // Next State Logic
  // -------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q <= ST_IDLE;
    end else if (soft_rst_i) begin
      state_q <= ST_IDLE;
    end else begin
      state_q <= state_d;
    end
  end

  always_comb begin
    state_d = state_q;
    case (state_q)
      ST_IDLE: begin
        if (start_i) state_d = ST_RUN;
      end
      ST_RUN: begin
        // If we finished all counts, go to DONE.
        // Logic: Output P[0]...P[N-1]
        // Compare current_idx (started at 0) with N-1
        if (ctx.current_idx == (ctx.target_count - 16'd1) && core_ready_i) begin
          state_d = ST_DONE;
        end
      end
      ST_DONE: state_d = ST_IDLE;
      default: state_d = ST_IDLE;
    endcase
  end

  // -------------------------------------------------------------------------
  // Data Path Logic
  // -------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      busy_o           <= 1'b0;
      done_o           <= 1'b0;
      // Context reset
      ctx.active       <= 1'b0;
      ctx.logical_id   <= '0;
      ctx.current_idx  <= '0;
      ctx.target_count <= '0;
      ctx.current_pose <= '0;
      ctx.step_delta   <= '0;
    end else if (soft_rst_i) begin
      busy_o           <= 1'b0;
      done_o           <= 1'b0;
      ctx.active       <= 1'b0;
    end else begin
      // Default Pulse clear
      done_o <= 1'b0;

      case (state_q)
        ST_IDLE: begin
          busy_o <= 1'b0;
          if (start_i) begin
            // Initialize Context from Config Input
            ctx.active       <= 1'b1;
            ctx.logical_id   <= '0;  // Not used inside channel anymore, but good for debug
            ctx.current_idx  <= 16'd0;
            ctx.target_count <= config_i.pose_count;
            ctx.current_pose <= config_i.start_pose;
            ctx.step_delta   <= config_i.step_delta;
            ctx.logical_id   <= config_i.motion_id[SAS_MOTION_IDX_W-1:0];  // Extract ID
            busy_o           <= 1'b1;
          end
        end

        ST_RUN: begin
          if (core_ready_i) begin
            // Update Pose for Next Cycle
            // Parallel Adders for 7 joints
            for (int k = 0; k < 7; k++) begin
              ctx.current_pose.angles[k] <= ctx.current_pose.angles[k] + ctx.step_delta.angles[k];
            end
            ctx.current_idx <= ctx.current_idx + 1'b1;
          end
        end

        ST_DONE: begin
          done_o     <= 1'b1;
          busy_o     <= 1'b0;
          ctx.active <= 1'b0;
        end
        
        default: ; 
      endcase
    end
  end

  // -------------------------------------------------------------------------
  // Output Assignments
  // -------------------------------------------------------------------------

  // Stream data to core only in RUN state
  assign core_valid_o = (state_q == ST_RUN);
  // Output is registered in context
  assign core_data_o  = ctx.current_pose;

endmodule

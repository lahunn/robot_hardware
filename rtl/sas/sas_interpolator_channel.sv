// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_interpolator_channel.sv
// Description: Single Interpolator Channel
//   - Fetches metadata for an assigned motion
//   - Generates pose sequence (P = P_start + i * Delta) using CSP if step_size > 1
//   - Streams to assigned S-COPU core
// =============================================================================

`timescale 1ns / 1ps

module sas_interpolator_channel
  import sas_pkg::*, scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_i,
  input logic [4:0] step_size_i,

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
  input  logic          scopu_done_i, // S-COPU reported batch done
  input  logic          scopu_coll_i, // S-COPU reported collision

  input  logic          core_ready_i,
  output logic          core_valid_o,
  output joint_angles_t core_data_o,
  output sas_channel_ctx_t ctx_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  typedef enum logic [1:0] {
    ST_IDLE,
    ST_RUN,        // Interpolate & Stream
    ST_WAIT_SCOPU, // Wait for hardware pipeline to finish
    ST_DONE        // Report completion
  } state_e;

  state_e state_q, state_d;
  sas_channel_ctx_t ctx;

  logic scopu_done_latched;
  logic scopu_coll_latched;

  logic [15:0] pass_idx;      // Increased to 16-bit to match step index
  logic [15:0] next_pass_idx;
  logic [15:0] next_idx;
  logic [2:0]  step_size_reg; // 0-7 shift amount
  joint_angles_t pass_start_pose;
  joint_angles_t coarse_delta;

  // =========================================================================
  // Sequential Logic: Feedback Latching
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      scopu_done_latched <= 1'b0;
      scopu_coll_latched <= 1'b0;
    end else if (start_i) begin
      scopu_done_latched <= 1'b0;
      scopu_coll_latched <= 1'b0;
    end else begin
      if (scopu_done_i) scopu_done_latched <= 1'b1;
      if (scopu_coll_i) scopu_coll_latched <= 1'b1;
    end
  end

  // =========================================================================
  // FSM: 1. State Register
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q <= ST_IDLE;
    end else if (soft_rst_i) begin
      state_q <= ST_IDLE;
    end else begin
      state_q <= state_d;
    end
  end

  // =========================================================================
  // FSM: 2. Next State Logic
  // =========================================================================
  always_comb begin
    // Effective step size is 2^step_size_reg
    next_idx = ctx.current_idx + (16'd1 << step_size_reg);
    next_pass_idx = pass_idx + 16'd1;
  end

  always_comb begin
    state_d = state_q;
    case (state_q)
      ST_IDLE: begin
        if (start_i) begin
          state_d = ST_RUN;
        end
      end
      ST_RUN: begin
        if (scopu_coll_i || scopu_coll_latched) begin
          state_d = ST_DONE; // Early abort on collision
        end else if (core_ready_i) begin
          if (next_idx >= ctx.target_count) begin
            // Check if we have completed all interleaved passes
            // All passes done if next_pass_idx reaches step_size (1 << step_size_reg)
            if (next_pass_idx >= (16'd1 << step_size_reg) || next_pass_idx >= ctx.target_count) begin
              state_d = ST_WAIT_SCOPU;
            end
          end
        end
      end
      ST_WAIT_SCOPU: begin
        if (scopu_done_i || scopu_done_latched || scopu_coll_i || scopu_coll_latched) begin
          state_d = ST_DONE;
        end
      end
      ST_DONE: begin
        state_d = ST_IDLE;
      end
      default: begin
        state_d = ST_IDLE;
      end
    endcase
  end

  // =========================================================================
  // FSM: 3. Output & Datapath Logic (Separate blocks for each signal)
  // =========================================================================

  // --- Output: busy_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      busy_o <= 1'b0;
    end else if (soft_rst_i) begin
      busy_o <= 1'b0;
    end else begin
      case (state_q)
        ST_IDLE: if (start_i) busy_o <= 1'b1;
        ST_DONE: busy_o <= 1'b0;
        default: ;
      endcase
    end
  end

  // --- Output: done_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      done_o <= 1'b0;
    end else if (soft_rst_i) begin
      done_o <= 1'b0;
    end else begin
      if (state_q == ST_DONE) begin
        done_o <= 1'b1;
      end else begin
        done_o <= 1'b0;
      end
    end
  end

  // --- Context & Datapath ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ctx.active       <= 1'b0;
      ctx.logical_id   <= '0;
      ctx.current_idx  <= '0;
      ctx.target_count <= '0;
      ctx.current_pose <= '0;
      ctx.step_delta   <= '0;
      pass_idx         <= '0;
      step_size_reg    <= '0;
      pass_start_pose  <= '0;
      coarse_delta     <= '0;
    end else if (soft_rst_i) begin
      ctx.active       <= 1'b0;
      ctx.logical_id   <= '0;
      ctx.current_idx  <= '0;
      ctx.target_count <= '0;
      ctx.current_pose <= '0;
      ctx.step_delta   <= '0;
      pass_idx         <= '0;
      step_size_reg    <= '0;
      pass_start_pose  <= '0;
      coarse_delta     <= '0;
    end else begin
      case (state_q)
        ST_IDLE: begin
          if (start_i) begin
            ctx.active       <= 1'b1;
            ctx.current_idx  <= 16'd0;
            ctx.target_count <= config_i.pose_count;
            ctx.current_pose <= config_i.start_pose;
            ctx.step_delta   <= config_i.step_delta;
            ctx.logical_id   <= config_i.motion_id[SAS_MOTION_IDX_W-1:0];
            
            pass_idx         <= 16'd0;
            pass_start_pose  <= config_i.start_pose;
            // step_size_i is now shift amount (0-7)
            step_size_reg    <= step_size_i[2:0];
            
            // Calculate coarse_delta using bit-shift: coarse_delta = step_delta << n
            for (int k = 0; k < 7; k++) begin
              coarse_delta.angles[k] <= config_i.step_delta.angles[k] <<< step_size_i[2:0];
            end
          end
        end
        ST_RUN: begin
          if (core_ready_i) begin
            if (next_idx < ctx.target_count) begin
              for (int k = 0; k < 7; k++) begin
                ctx.current_pose.angles[k] <= ctx.current_pose.angles[k] + coarse_delta.angles[k];
              end
              ctx.current_idx <= next_idx;
            end else begin
              // Inner pass is complete, move to next interleaved offset
              if (next_pass_idx < (16'd1 << step_size_reg) && next_pass_idx < ctx.target_count) begin
                pass_idx <= next_pass_idx;
                for (int k = 0; k < 7; k++) begin
                  // Update the base pose for the next pass
                  pass_start_pose.angles[k]  <= pass_start_pose.angles[k] + ctx.step_delta.angles[k];
                  // Start next pass at: initial_start + next_pass_idx * delta
                  ctx.current_pose.angles[k] <= pass_start_pose.angles[k] + ctx.step_delta.angles[k];
                end
                ctx.current_idx <= next_pass_idx;
              end
            end
          end
        end
        ST_DONE: begin
          ctx.active <= 1'b0;
        end
        default: ;
      endcase
    end
  end

  // --- Output: core_valid_o ---
  always_comb begin
    core_valid_o = (state_q == ST_RUN);
  end

  // --- Output: core_data_o ---
  always_comb begin
    core_data_o = ctx.current_pose;
  end

  // --- Output: context (for scheduler feedback) ---
  always_comb begin
    ctx_o = ctx;
  end

endmodule

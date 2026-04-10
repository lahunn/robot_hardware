// Implementation Stage: Optimized (High Precision)
// =============================================================================
// File: sin_cos_poly.sv
// Description: Time-multiplexed Trigonometry Unit (Polynomial Approximation)
//              Upgraded to 7th-Order (Sin) and 6th-Order (Cos) using 8 DSPs.
//              Input: Q3.13 (Radians) -> Output: Q2.14 (Sin/Cos)
//              Integrated Valid/Ready Handshake for Pipeline Control.
// =============================================================================

`timescale 1ns / 1ps

module sin_cos_poly
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Input Interface
  input  logic       valid_i,
  output logic       ready_o,
  input  fp16_q313_t theta_i,  // Input Angle (Q3.13)

  // Output Interface
  output logic       valid_o,
  input  logic       ready_i,
  output fp16_q214_t sin_o,    // Output Sin (Q2.14)
  output fp16_q214_t cos_o     // Output Cos (Q2.14)
);

  // =========================================================================
  // Internal Signal Definitions & Constants
  // =========================================================================
  localparam signed [15:0] PI_Q313 = 16'd25736;
  localparam signed [15:0] HALF_PI_Q313 = 16'd12868;
  localparam signed [15:0] NEG_HALF_PI_Q313 = -16'd12868;
  localparam signed [15:0] NEG_PI_Q313 = -16'd25736;

  localparam signed [15:0] SIN_C1 = 16'h4000;
  localparam signed [15:0] SIN_C3 = 16'hF555;
  localparam signed [15:0] SIN_C5 = 16'h0089;
  localparam signed [15:0] SIN_C7 = 16'hFFFD;

  localparam signed [15:0] COS_C0 = 16'h4000;
  localparam signed [15:0] COS_C2 = 16'hE000;
  localparam signed [15:0] COS_C4 = 16'h02AB;
  localparam signed [15:0] COS_C6 = 16'hFFE9;

  logic               stall;
  logic        [ 5:0] v_pipe;

  // Stage 1
  logic signed [15:0] x_s1;
  logic               swap_cos_s1;

  // Stage 2
  logic signed [15:0] x_s2;
  logic signed [15:0] x2_s2;
  logic               swap_cos_s2;

  // Stage 3
  logic signed [15:0] x_s3;
  logic signed [15:0] x2_s3;
  logic signed [15:0] sin_term_s3;
  logic signed [15:0] cos_term_s3;
  logic               swap_cos_s3;

  // Stage 4
  logic signed [15:0] x_s4;
  logic signed [15:0] x2_s4;
  logic signed [15:0] sin_term_s4;
  logic signed [15:0] cos_term_s4;
  logic               swap_cos_s4;

  // Stage 5
  logic signed [15:0] x_s5;
  logic signed [15:0] s_bracket_s5;
  logic signed [15:0] cos_term_s5;
  logic               swap_cos_s5;

  // Final Assembly intermediates
  logic signed [15:0] sin_poly_val;
  logic signed [15:0] cos_poly_val;

  // =========================================================================
  // Flow Control
  // =========================================================================
  always_comb begin
    stall = valid_o && !ready_i;
  end

  always_comb begin
    ready_o = !stall;
  end

  always_comb begin
    valid_o = v_pipe[5];
  end

  // =========================================================================
  // Pipeline Stages
  // =========================================================================

  // --- Stage 1 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_pipe[0] <= 1'b0;
    end else if (!soft_rst_n_i) begin
      v_pipe[0] <= 1'b0;
    end else if (!stall) begin
      v_pipe[0] <= valid_i;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x_s1 <= '0;
    end else if (!soft_rst_n_i) begin
      x_s1 <= '0;
    end else if (!stall && valid_i) begin
      if (theta_i > HALF_PI_Q313) x_s1 <= fp16_q214_t'((32'(PI_Q313) - 32'(theta_i)) << 1);
      else if (theta_i < NEG_HALF_PI_Q313) x_s1 <= fp16_q214_t'((32'(NEG_PI_Q313) - 32'(theta_i)) << 1);
      else x_s1 <= fp16_q214_t'(32'(theta_i) << 1);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      swap_cos_s1 <= 1'b0;
    end else if (!soft_rst_n_i) begin
      swap_cos_s1 <= 1'b0;
    end else if (!stall && valid_i) begin
      if (theta_i > HALF_PI_Q313 || theta_i < NEG_HALF_PI_Q313) swap_cos_s1 <= 1'b1;
      else swap_cos_s1 <= 1'b0;
    end
  end

  // --- Stage 2 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_pipe[1] <= 1'b0;
    end else if (!soft_rst_n_i) begin
      v_pipe[1] <= 1'b0;
    end else if (!stall) begin
      v_pipe[1] <= v_pipe[0];
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x_s2 <= '0;
    end else if (!soft_rst_n_i) begin
      x_s2 <= '0;
    end else if (!stall && v_pipe[0]) begin
      x_s2 <= x_s1;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x2_s2 <= '0;
    end else if (!soft_rst_n_i) begin
      x2_s2 <= '0;
    end else if (!stall && v_pipe[0]) begin
      x2_s2 <= 16'((32'(x_s1) * x_s1) >>> 15);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      swap_cos_s2 <= 1'b0;
    end else if (!soft_rst_n_i) begin
      swap_cos_s2 <= 1'b0;
    end else if (!stall && v_pipe[0]) begin
      swap_cos_s2 <= swap_cos_s1;
    end
  end

  // --- Stage 3 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_pipe[2] <= 1'b0;
    end else if (!soft_rst_n_i) begin
      v_pipe[2] <= 1'b0;
    end else if (!stall) begin
      v_pipe[2] <= v_pipe[1];
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x_s3 <= '0;
    end else if (!soft_rst_n_i) begin
      x_s3 <= '0;
    end else if (!stall && v_pipe[1]) begin
      x_s3 <= x_s2;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x2_s3 <= '0;
    end else if (!soft_rst_n_i) begin
      x2_s3 <= '0;
    end else if (!stall && v_pipe[1]) begin
      x2_s3 <= x2_s2;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sin_term_s3 <= '0;
    end else if (!soft_rst_n_i) begin
      sin_term_s3 <= '0;
    end else if (!stall && v_pipe[1]) begin
      sin_term_s3 <= SIN_C5 + 16'((32'(x2_s2) * SIN_C7) >>> 13);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cos_term_s3 <= '0;
    end else if (!soft_rst_n_i) begin
      cos_term_s3 <= '0;
    end else if (!stall && v_pipe[1]) begin
      cos_term_s3 <= COS_C4 + 16'((32'(x2_s2) * COS_C6) >>> 13);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      swap_cos_s3 <= 1'b0;
    end else if (!soft_rst_n_i) begin
      swap_cos_s3 <= 1'b0;
    end else if (!stall && v_pipe[1]) begin
      swap_cos_s3 <= swap_cos_s2;
    end
  end

  // --- Stage 4 ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_pipe[3] <= 1'b0;
    end else if (!soft_rst_n_i) begin
      v_pipe[3] <= 1'b0;
    end else if (!stall) begin
      v_pipe[3] <= v_pipe[2];
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x_s4 <= '0;
    end else if (!soft_rst_n_i) begin
      x_s4 <= '0;
    end else if (!stall && v_pipe[2]) begin
      x_s4 <= x_s3;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x2_s4 <= '0;
    end else if (!soft_rst_n_i) begin
      x2_s4 <= '0;
    end else if (!stall && v_pipe[2]) begin
      x2_s4 <= x2_s3;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sin_term_s4 <= '0;
    end else if (!soft_rst_n_i) begin
      sin_term_s4 <= '0;
    end else if (!stall && v_pipe[2]) begin
      sin_term_s4 <= SIN_C3 + 16'((32'(x2_s3) * sin_term_s3) >>> 13);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cos_term_s4 <= '0;
    end else if (!soft_rst_n_i) begin
      cos_term_s4 <= '0;
    end else if (!stall && v_pipe[2]) begin
      cos_term_s4 <= COS_C2 + 16'((32'(x2_s3) * cos_term_s3) >>> 13);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      swap_cos_s4 <= 1'b0;
    end else if (!soft_rst_n_i) begin
      swap_cos_s4 <= 1'b0;
    end else if (!stall && v_pipe[2]) begin
      swap_cos_s4 <= swap_cos_s3;
    end
  end

  // --- Stage 5: Intermediate Bracket Calculation ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_pipe[4] <= 1'b0;
    end else if (!soft_rst_n_i) begin
      v_pipe[4] <= 1'b0;
    end else if (!stall) begin
      v_pipe[4] <= v_pipe[3];
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      x_s5           <= '0;
      s_bracket_s5   <= '0;
      cos_term_s5    <= '0;
      swap_cos_s5    <= 1'b0;
    end else if (!soft_rst_n_i) begin
      x_s5           <= '0;
      s_bracket_s5   <= '0;
      cos_term_s5    <= '0;
      swap_cos_s5    <= 1'b0;
    end else if (!stall && v_pipe[3]) begin
      x_s5           <= x_s4;
      s_bracket_s5   <= SIN_C1 + 16'((32'(x2_s4) * sin_term_s4) >>> 13);
      cos_term_s5    <= COS_C0 + 16'((32'(x2_s4) * cos_term_s4) >>> 13);
      swap_cos_s5    <= swap_cos_s4;
    end
  end

  // --- Stage 6: Final Assembly ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_pipe[5] <= 1'b0;
    end else if (!soft_rst_n_i) begin
      v_pipe[5] <= 1'b0;
    end else if (!stall) begin
      v_pipe[5] <= v_pipe[4];
    end
  end

  always_comb begin
    sin_poly_val = 16'((32'(x_s5) * s_bracket_s5) >>> 14);
    cos_poly_val = cos_term_s5;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sin_o <= '0;
    end else if (!soft_rst_n_i) begin
      sin_o <= '0;
    end else if (!stall && v_pipe[4]) begin
      sin_o <= sin_poly_val;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cos_o <= 16'h4000;
    end else if (!soft_rst_n_i) begin
      cos_o <= 16'h4000;
    end else if (!stall && v_pipe[4]) begin
      cos_o <= swap_cos_s5 ? -cos_poly_val : cos_poly_val;
    end
  end

endmodule

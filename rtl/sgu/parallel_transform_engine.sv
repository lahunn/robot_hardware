// Implementation Stage: Optimized 4-Stage Pipeline
// =============================================================================
// File: parallel_transform_engine.sv
// Description: 4-lane SIMD transformation engine (P_world = R * P_local + t)
//              Features 4 pipeline stages for 800MHz timing closure.
//              Stage 1: Input Registration (New for Fixed ROM support)
//              Stage 2: Multiplication
//              Stage 3: Summation
//              Stage 4: Translation & Rounding
//              Fully stallable using ready_i.
// =============================================================================

`timescale 1ns / 1ps

module parallel_transform_engine
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Input Interface
  input  logic                       valid_i,
  input  logic                       ready_i,
  output logic                       ready_o,           // Upstream backpressure
  input  pose_t                      pose_i,
  input  logic  [PARALLELISM*64-1:0] local_spheres_i,   // 4x 64-bit {r2, cz, cy, cx}
  input  logic  [   PARALLELISM-1:0] valid_mask_i,
  input  logic  [  SPHERE_IDX_W-1:0] base_sphere_idx_i,

  // Output Interface
  output logic                          valid_o,
  output sphere_geo_t [PARALLELISM-1:0] spheres_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  
  // Stage 1: Input Registration (ROM Output + Pose)
  logic              [ PARALLELISM-1:0] v_s1;
  logic              [SPHERE_IDX_W-1:0] base_idx_s1;
  pose_t                                pose_s1;
  sgu_local_sphere_t [ PARALLELISM-1:0] local_spheres_s1;

  // Stage 2: Multiplication
  logic signed       [            31:0] mul_x         [PARALLELISM-1:0] [2:0];
  logic signed       [            31:0] mul_y         [PARALLELISM-1:0] [2:0];
  logic signed       [            31:0] mul_z         [PARALLELISM-1:0] [2:0];
  logic              [ PARALLELISM-1:0] v_s2;
  logic              [SPHERE_IDX_W-1:0] base_idx_s2;
  pose_min_t                            pose_s2;
  fp16_q214_t        [ PARALLELISM-1:0] r2_s2;

  // Stage 3: Summation
  logic signed       [            31:0] rot_x_s3      [PARALLELISM-1:0];
  logic signed       [            31:0] rot_y_s3      [PARALLELISM-1:0];
  logic signed       [            31:0] rot_z_s3      [PARALLELISM-1:0];
  logic              [ PARALLELISM-1:0] v_s3;
  logic              [SPHERE_IDX_W-1:0] base_idx_s3;
  pose_min_t                            pose_s3;
  fp16_q214_t        [ PARALLELISM-1:0] r2_s3;

  // Intermediate for Stage 4
  logic signed       [            15:0] res_x         [PARALLELISM-1:0];
  logic signed       [            15:0] res_y         [PARALLELISM-1:0];
  logic signed       [            15:0] res_z         [PARALLELISM-1:0];

  // =========================================================================
  // Combinational Assignments
  // =========================================================================
  always_comb begin
    ready_o = ready_i;
  end

  // --- Intermediate Component Calculation (Preparing for Stage 4) ---
  always_comb begin
    for (int i = 0; i < PARALLELISM; i++) begin
      res_x[i] = 16'((rot_x_s3[i] >>> 14)) + pose_s3.tx;
      res_y[i] = 16'((rot_y_s3[i] >>> 14)) + pose_s3.ty;
      res_z[i] = 16'((rot_z_s3[i] >>> 14)) + pose_s3.tz;
    end
  end

  // =========================================================================
  // Stage 1: Input Registration
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_s1              <= '0;
      base_idx_s1       <= '0;
      pose_s1           <= '0;
      local_spheres_s1  <= '0;
    end else if (!soft_rst_n_i) begin
      v_s1              <= '0;
      base_idx_s1       <= '0;
      pose_s1           <= '0;
      local_spheres_s1  <= '0;
    end else if (ready_i) begin
      v_s1              <= valid_mask_i & {PARALLELISM{valid_i}};
      base_idx_s1       <= base_sphere_idx_i;
      pose_s1           <= pose_i;
      local_spheres_s1  <= local_spheres_i;
    end
  end

  // =========================================================================
  // Stage 2: Multiplication
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_s2        <= '0;
      base_idx_s2 <= '0;
      pose_s2     <= '{default: '0};
      r2_s2       <= '{default: '0};
      for (int i = 0; i < PARALLELISM; i++)
      for (int j = 0; j < 3; j++) begin
        mul_x[i][j] <= '0;
        mul_y[i][j] <= '0;
        mul_z[i][j] <= '0;
      end
    end else if (!soft_rst_n_i) begin
      v_s2        <= '0;
      base_idx_s2 <= '0;
      pose_s2     <= '{default: '0};
      r2_s2       <= '{default: '0};
      for (int i = 0; i < PARALLELISM; i++)
      for (int j = 0; j < 3; j++) begin
        mul_x[i][j] <= '0;
        mul_y[i][j] <= '0;
        mul_z[i][j] <= '0;
      end
    end else if (ready_i) begin
      v_s2        <= v_s1;
      base_idx_s2 <= base_idx_s1;
      pose_s2     <= '{tx: pose_s1.tx, ty: pose_s1.ty, tz: pose_s1.tz, link_id: pose_s1.link_id};
      for (int i = 0; i < PARALLELISM; i++) begin
        r2_s2[i]    <= local_spheres_s1[i].r2;
        mul_x[i][0] <= pose_s1.r00 * local_spheres_s1[i].cx;
        mul_x[i][1] <= pose_s1.r01 * local_spheres_s1[i].cy;
        mul_x[i][2] <= pose_s1.r02 * local_spheres_s1[i].cz;
        mul_y[i][0] <= pose_s1.r10 * local_spheres_s1[i].cx;
        mul_y[i][1] <= pose_s1.r11 * local_spheres_s1[i].cy;
        mul_y[i][2] <= pose_s1.r12 * local_spheres_s1[i].cz;
        mul_z[i][0] <= pose_s1.r20 * local_spheres_s1[i].cx;
        mul_z[i][1] <= pose_s1.r21 * local_spheres_s1[i].cy;
        mul_z[i][2] <= pose_s1.r22 * local_spheres_s1[i].cz;
      end
    end
  end

  // =========================================================================
  // Stage 3: Summation
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      v_s3        <= '0;
      base_idx_s3 <= '0;
      pose_s3     <= '{default: '0};
      r2_s3       <= '{default: '0};
      for (int i = 0; i < PARALLELISM; i++) begin
        rot_x_s3[i] <= '0;
        rot_y_s3[i] <= '0;
        rot_z_s3[i] <= '0;
      end
    end else if (!soft_rst_n_i) begin
      v_s3        <= '0;
      base_idx_s3 <= '0;
      pose_s3     <= '{default: '0};
      r2_s3       <= '{default: '0};
      for (int i = 0; i < PARALLELISM; i++) begin
        rot_x_s3[i] <= '0;
        rot_y_s3[i] <= '0;
        rot_z_s3[i] <= '0;
      end
    end else if (ready_i) begin
      v_s3        <= v_s2;
      base_idx_s3 <= base_idx_s2;
      pose_s3     <= pose_s2;
      r2_s3       <= r2_s2;
      for (int i = 0; i < PARALLELISM; i++) begin
        rot_x_s3[i] <= mul_x[i][0] + mul_x[i][1] + mul_x[i][2];
        rot_y_s3[i] <= mul_y[i][0] + mul_y[i][1] + mul_y[i][2];
        rot_z_s3[i] <= mul_z[i][0] + mul_z[i][1] + mul_z[i][2];
      end
    end
  end

  // =========================================================================
  // Stage 4: Translation & Rounding
  // =========================================================================

  // --- valid_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) valid_o <= 1'b0;
    else if (!soft_rst_n_i) valid_o <= 1'b0;
    else if (ready_i) valid_o <= |v_s3;
  end

  // --- spheres_o ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      spheres_o <= '{default: '0};
    end else if (!soft_rst_n_i) begin
      spheres_o <= '{default: '0};
    end else if (ready_i) begin
      for (int i = 0; i < PARALLELISM; i++) begin
        if (v_s3[i]) begin
          spheres_o[i].cx         <= res_x[i];
          spheres_o[i].cy         <= res_y[i];
          spheres_o[i].cz         <= res_z[i];
          spheres_o[i].radius_sq  <= r2_s3[i];
          spheres_o[i].sphere_idx <= base_idx_s3 + SPHERE_IDX_W'(i);
          spheres_o[i].link_id    <= pose_s3.link_id;
          spheres_o[i].valid      <= 1'b1;
        end else begin
          spheres_o[i]           <= '{default: '0};
          spheres_o[i].radius_sq <= '0; // Explicitly set to 0 for invalid/bubble
        end
      end
    end
  end

endmodule

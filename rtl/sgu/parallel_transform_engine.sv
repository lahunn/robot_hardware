// Implementation Stage: Optimized 3-Stage Pipeline
// =============================================================================
// File: parallel_transform_engine.sv
// Description: 4-lane SIMD transformation engine (P_world = R * P_local + t)
//              Features 3 pipeline stages for 800MHz timing closure.
//              Fully stallable using ready_i.
// =============================================================================

`timescale 1ns/1ps

module parallel_transform_engine
    import scopu_pkg::*,
           fixed_point_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,
    input  logic        soft_rst_n_i,

    // Input Interface
    input  logic                     valid_i,
    input  logic                     ready_i, 
    output logic                     ready_o, // Upstream backpressure
    input  pose_t                    pose_i,
    input  logic [255:0]             local_spheres_i,   // 4x 64-bit {r2, cz, cy, cx}
    input  logic [3:0]               valid_mask_i,      
    input  logic [SPHERE_IDX_W-1:0]  base_sphere_idx_i, 

    // Output Interface
    output logic                          valid_o,
    output sphere_geo_t [PARALLELISM-1:0] spheres_o
);

    assign ready_o = ready_i; // Simple pass-through for pipeline

    // =========================================================================
    // Internal Signal Definitions
    // =========================================================================
    typedef struct packed {
        fp16_q214_t r2, cz, cy, cx; 
    } local_pkg_t;

    local_pkg_t [3:0]       local_spheres;

    // Pipeline Stage 1
    logic signed [31:0]     mul_x [3:0][2:0];
    logic signed [31:0]     mul_y [3:0][2:0];
    logic signed [31:0]     mul_z [3:0][2:0];
    logic        [3:0]      v_s1;
    logic [SPHERE_IDX_W-1:0] base_idx_s1;
    pose_t                   pose_s1;
    fp16_q214_t [3:0]        r2_s1;

    // Pipeline Stage 2
    logic signed [31:0]     rot_x_s2 [3:0];
    logic signed [31:0]     rot_y_s2 [3:0];
    logic signed [31:0]     rot_z_s2 [3:0];
    logic        [3:0]      v_s2;
    logic [SPHERE_IDX_W-1:0] base_idx_s2;
    pose_t                   pose_s2;
    fp16_q214_t [3:0]        r2_s2;

    // -------------------------------------------------------------------------
    // 2. Pipeline Stages
    // -------------------------------------------------------------------------
    
    assign local_spheres = local_spheres_i;

    // -------------------------------------------------------------------------
    // 2. Pipeline Stages
    // -------------------------------------------------------------------------

    // Stage 1: Multiplication
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_s1 <= '0; base_idx_s1 <= '0; pose_s1 <= '0; r2_s1 <= '{default: '0};
            for(int i=0; i<4; i++) for(int j=0; j<3; j++) begin
                mul_x[i][j] <= '0; mul_y[i][j] <= '0; mul_z[i][j] <= '0;
            end
        end else if (!soft_rst_n_i) begin
            v_s1 <= '0; base_idx_s1 <= '0; pose_s1 <= '0; r2_s1 <= '{default: '0};
            for(int i=0; i<4; i++) for(int j=0; j<3; j++) begin
                mul_x[i][j] <= '0; mul_y[i][j] <= '0; mul_z[i][j] <= '0;
            end
        end else if (ready_i) begin
            v_s1        <= valid_mask_i & {4{valid_i}};
            base_idx_s1 <= base_sphere_idx_i;
            pose_s1     <= pose_i; 
            for (int i=0; i<4; i++) begin
                r2_s1[i] <= local_spheres[i].r2;
                mul_x[i][0] <= $signed(32'($signed(pose_i.r00))) * $signed(local_spheres[i].cx);
                mul_x[i][1] <= $signed(32'($signed(pose_i.r01))) * $signed(local_spheres[i].cy);
                mul_x[i][2] <= $signed(32'($signed(pose_i.r02))) * $signed(local_spheres[i].cz);
                mul_y[i][0] <= $signed(32'($signed(pose_i.r10))) * $signed(local_spheres[i].cx);
                mul_y[i][1] <= $signed(32'($signed(pose_i.r11))) * $signed(local_spheres[i].cy);
                mul_y[i][2] <= $signed(32'($signed(pose_i.r12))) * $signed(local_spheres[i].cz);
                mul_z[i][0] <= $signed(32'($signed(pose_i.r20))) * $signed(local_spheres[i].cx);
                mul_z[i][1] <= $signed(32'($signed(pose_i.r21))) * $signed(local_spheres[i].cy);
                mul_z[i][2] <= $signed(32'($signed(pose_i.r22))) * $signed(local_spheres[i].cz);
            end
        end
    end

    // Stage 2: Summation
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_s2 <= '0; base_idx_s2 <= '0; pose_s2 <= '0; r2_s2 <= '{default: '0};
            for(int i=0; i<4; i++) begin
                rot_x_s2[i] <= '0; rot_y_s2[i] <= '0; rot_z_s2[i] <= '0;
            end
        end else if (!soft_rst_n_i) begin
            v_s2 <= '0; base_idx_s2 <= '0; pose_s2 <= '0; r2_s2 <= '{default: '0};
            for(int i=0; i<4; i++) begin
                rot_x_s2[i] <= '0; rot_y_s2[i] <= '0; rot_z_s2[i] <= '0;
            end
        end else if (ready_i) begin
            v_s2 <= v_s1; base_idx_s2 <= base_idx_s1; pose_s2 <= pose_s1; r2_s2 <= r2_s1;
            for (int i=0; i<4; i++) begin
                rot_x_s2[i] <= mul_x[i][0] + mul_x[i][1] + mul_x[i][2];
                rot_y_s2[i] <= mul_y[i][0] + mul_y[i][1] + mul_y[i][2];
                rot_z_s2[i] <= mul_z[i][0] + mul_z[i][1] + mul_z[i][2];
            end
        end
    end

    // Stage 3: Translation & Rounding
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_o   <= 1'b0;
            spheres_o <= '{default: '0};
        end else if (!soft_rst_n_i) begin
            valid_o   <= 1'b0;
            spheres_o <= '{default: '0};
        end else if (ready_i) begin
            valid_o <= |v_s2;
            if (|v_s2) begin
                // $display("[PT_ENGINE] Output Valid! Link ID: %0d, Mask: %b, BaseID: %0d", 
                //          pose_s2.link_id, v_s2, base_idx_s2);
            end
            for (int i=0; i<4; i++) begin
                if (v_s2[i]) begin
                    logic signed [15:0] res_x, res_y, res_z;
                    res_x = 16'((rot_x_s2[i] >>> 14)) + pose_s2.tx;
                    res_y = 16'((rot_y_s2[i] >>> 14)) + pose_s2.ty;
                    res_z = 16'((rot_z_s2[i] >>> 14)) + pose_s2.tz;
                    spheres_o[i].cx         <= res_x;
                    spheres_o[i].cy         <= res_y;
                    spheres_o[i].cz         <= res_z;
                    spheres_o[i].radius_sq  <= r2_s2[i];
                    spheres_o[i].sphere_idx <= base_idx_s2 + 6'(i);
                    spheres_o[i].link_id    <= pose_s2.link_id;
                    spheres_o[i].valid      <= 1'b1;
                end else begin
                    spheres_o[i] <= '{default: '0};
                end
            end
        end
    end

endmodule

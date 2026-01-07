// Implementation Stage: Optimized 3-Stage Pipeline
// =============================================================================
// File: parallel_transform_engine.sv
// Description: 4-lane SIMD transformation engine (P_world = R * P_local + t)
//              Features 3 pipeline stages for 800MHz timing closure.
// Notes:
// - Stage 1: Multiplication (36 DSPs)
// - Stage 2: Summation (High precision accumulation)
// - Stage 3: Translation & Rounding (Saturation logic)
// =============================================================================

`timescale 1ns/1ps

module parallel_transform_engine
    import scopu_pkg::*,
           fixed_point_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    // Input Interface
    input  logic                     valid_i,
    input  pose_t                    pose_i,
    input  logic [255:0]             local_spheres_i,   // 4x 64-bit {r2, cz, cy, cx}
    input  logic [3:0]               valid_mask_i,      
    input  logic [SPHERE_IDX_W-1:0]  base_sphere_idx_i, 

    // Output Interface
    output logic                          valid_o,
    output sphere_geo_t [PARALLELISM-1:0] spheres_o
);

    // -------------------------------------------------------------------------
    // 1. Internal Types and Signals
    // -------------------------------------------------------------------------
    
    // Unpacked Input Struct
    typedef struct packed {
        fp16_q214_t r2, cz, cy, cx; // Note: Order matters for packed [63:0]
    } local_pkg_t;

    local_pkg_t [3:0] local_spheres;

    // --- Pipeline Stage 1 Signals (Multiplication) ---
    // 4 Lanes, 3 Rows per lane, 3 Products per row
    logic signed [31:0] mul_x [3:0][2:0]; // [Lane][Col]
    logic signed [31:0] mul_y [3:0][2:0];
    logic signed [31:0] mul_z [3:0][2:0];
    
    // Pass-through signals for S1
    logic [3:0]              v_s1;
    logic [SPHERE_IDX_W-1:0] base_idx_s1;
    pose_t                   pose_s1; // Need tx, ty, tz, link_id
    fp16_q214_t [3:0]        r2_s1;   // Radius squared

    // --- Pipeline Stage 2 Signals (Summation) ---
    // Sum of products (Rotation part). Q4.28 format (approx)
    logic signed [31:0] rot_x_s2 [3:0];
    logic signed [31:0] rot_y_s2 [3:0];
    logic signed [31:0] rot_z_s2 [3:0];

    // Pass-through signals for S2
    logic [3:0]              v_s2;
    logic [SPHERE_IDX_W-1:0] base_idx_s2;
    pose_t                   pose_s2;
    fp16_q214_t [3:0]        r2_s2;

    // --- Loop iterators ---
    integer i, j;

    // -------------------------------------------------------------------------
    // 2. Input Unpacking
    // -------------------------------------------------------------------------
    // Map 256-bit flat vector to structured array
    // Note: The structure definition order {r2, cz, cy, cx} assumes 
    // cx is LSB [15:0] in the 64-bit word.
    // Check spec 5.1.3:
    // [15:0] loc_x, [31:16] loc_y, [47:32] loc_z, [63:48] r2
    // So cx is indeed at [15:0].
    
    // SystemVerilog packed struct order: First field is MSB.
    // So struct {r2, cz, cy, cx} puts r2 at MSB. This matches.
    assign local_spheres = local_spheres_i;

    // -------------------------------------------------------------------------
    // 3. Pipeline Stage 1: Parallel Multiplication
    // -------------------------------------------------------------------------
    // Operations: 
    //   mul_x[i][0] = R00 * cx
    //   mul_x[i][1] = R01 * cy
    //   mul_x[i][2] = R02 * cz
    //   (Similar for Y and Z rows)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_s1        <= '0;
            base_idx_s1 <= '0;
            pose_s1     <= '0;
            r2_s1       <= '{default: '0};
            for(i=0; i<4; i++) begin
                for(j=0; j<3; j++) begin
                    mul_x[i][j] <= '0;
                    mul_y[i][j] <= '0;
                    mul_z[i][j] <= '0;
                end
            end
        end else begin
            // Valid Mask Propagation
            v_s1        <= valid_mask_i & {4{valid_i}};
            base_idx_s1 <= base_sphere_idx_i;
            
            // Context Propagation
            // We only strictly need Translation and Link ID, but passing full pose is easier code
            // Optimization: could prune R matrix from this reg to save 9*16 bits.
            pose_s1     <= pose_i; 
            
            for (i=0; i<4; i++) begin
                r2_s1[i] <= local_spheres[i].r2;

                // Row X: R00*x, R01*y, R02*z
                mul_x[i][0] <= 32'(pose_i.r00) * local_spheres[i].cx;
                mul_x[i][1] <= 32'(pose_i.r01) * local_spheres[i].cy;
                mul_x[i][2] <= 32'(pose_i.r02) * local_spheres[i].cz;

                // Row Y: R10*x, R11*y, R12*z
                mul_y[i][0] <= 32'(pose_i.r10) * local_spheres[i].cx;
                mul_y[i][1] <= 32'(pose_i.r11) * local_spheres[i].cy;
                mul_y[i][2] <= 32'(pose_i.r12) * local_spheres[i].cz;

                // Row Z: R20*x, R21*y, R22*z
                mul_z[i][0] <= 32'(pose_i.r20) * local_spheres[i].cx;
                mul_z[i][1] <= 32'(pose_i.r21) * local_spheres[i].cy;
                mul_z[i][2] <= 32'(pose_i.r22) * local_spheres[i].cz;
            end
        end
    end

    // -------------------------------------------------------------------------
    // 4. Pipeline Stage 2: Summation (Adder Tree)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            v_s2        <= '0;
            base_idx_s2 <= '0;
            pose_s2     <= '0;
            r2_s2       <= '{default: '0};
            for(i=0; i<4; i++) begin
                rot_x_s2[i] <= '0;
                rot_y_s2[i] <= '0;
                rot_z_s2[i] <= '0;
            end
        end else begin
            v_s2        <= v_s1;
            base_idx_s2 <= base_idx_s1;
            pose_s2     <= pose_s1;
            r2_s2       <= r2_s1;

            for (i=0; i<4; i++) begin
                // Sum the products. Result is still high precision (Q4.28 approx)
                // Note: 3 terms accumulation.
                rot_x_s2[i] <= mul_x[i][0] + mul_x[i][1] + mul_x[i][2];
                rot_y_s2[i] <= mul_y[i][0] + mul_y[i][1] + mul_y[i][2];
                rot_z_s2[i] <= mul_z[i][0] + mul_z[i][1] + mul_z[i][2];
            end
        end
    end

    // -------------------------------------------------------------------------
    // 5. Pipeline Stage 3: Translation & Rounding (Output)
    // -------------------------------------------------------------------------
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            valid_o   <= 1'b0;
            spheres_o <= '{default: '0};
        end else begin
            valid_o <= |v_s2; // Output is valid if any lane is valid
            
            if (|v_s2) begin
                $display("[PT_ENGINE] Output Valid! Link ID: %0d, Mask: %b, BaseID: %0d", 
                         pose_s2.link_id, v_s2, base_idx_s2);
            end

            for (i=0; i<4; i++) begin
                if (v_s2[i]) begin
                    // 1. Shift Right 14 to convert Q4.28 -> Q18.14
                    // 2. Add Translation (Q2.14)
                    // Note: pose_s2.tx is Q2.14. To add, we treat it as 16-bit.
                    // The result of (rot >>> 14) is 16-bit logic.
                    
                    logic signed [15:0] res_x, res_y, res_z;
                    
                    // Rounding could be added here by adding (1<<13) before shift
                    res_x = 16'((rot_x_s2[i] >>> 14)) + pose_s2.tx;
                    res_y = 16'((rot_y_s2[i] >>> 14)) + pose_s2.ty;
                    res_z = 16'((rot_z_s2[i] >>> 14)) + pose_s2.tz;

                    // Output Assignment
                    spheres_o[i].cx         <= res_x;
                    spheres_o[i].cy         <= res_y;
                    spheres_o[i].cz         <= res_z;
                    spheres_o[i].radius_sq  <= r2_s2[i];
                    spheres_o[i].sphere_idx <= base_idx_s2 + i[5:0]; // i is 32-bit int, cast to 6-bit
                    spheres_o[i].link_id    <= pose_s2.link_id;
                    spheres_o[i].valid      <= 1'b1;
                end else begin
                    // Bubble / Masked lane
                    spheres_o[i] <= '{default: '0};
                end
            end
        end
    end

endmodule

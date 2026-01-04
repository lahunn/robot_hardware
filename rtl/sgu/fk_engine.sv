// =============================================================================
// File: fk_engine.sv
// Description: Forward Kinematics Engine (DH-based chain multiplier)
//              Placeholder implementation: Iterates through links and outputs dummy poses.
// =============================================================================

`timescale 1ns/1ps

module fk_engine
    import scopu_pkg::*,
           fixed_point_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    // Input Interface
    input  logic          valid_i,
    output logic          ready_o,
    input  joint_angles_t angles_i,

    // Output Interface (Stream of Poses)
    output logic          pose_valid_o,
    input  logic          pose_ready_i,
    output pose_t         pose_data_o
);

    // State Machine
    typedef enum logic [1:0] {
        IDLE,
        CALC,
        DONE
    } state_t;

    state_t state, next_state;
    logic [LINK_IDX_W-1:0] link_cnt;

    // Output Buffer
    pose_t pose_out;
    logic  pose_valid;

    assign pose_data_o  = pose_out;
    assign pose_valid_o = pose_valid;
    assign ready_o      = (state == IDLE);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            link_cnt <= '0;
            pose_valid <= 1'b0;
            pose_out <= '0;
        end else begin
            state <= next_state;

            case (state)
                IDLE: begin
                    pose_valid <= 1'b0;
                    if (valid_i) begin
                        link_cnt <= '0;
                        // Capture angles if needed
                    end
                end

                CALC: begin
                    // Simple placeholder logic:
                    // Output one pose per cycle if downstream is ready
                    if (pose_ready_i || !pose_valid) begin
                        pose_valid <= 1'b1;
                        pose_out.link_id <= link_cnt;
                        // Identity Matrix for Rotation
                        pose_out.r00 <= 16'h4000; // 1.0 in Q2.14
                        pose_out.r11 <= 16'h4000;
                        pose_out.r22 <= 16'h4000;
                        pose_out.r01 <= '0; pose_out.r02 <= '0;
                        pose_out.r10 <= '0; pose_out.r12 <= '0;
                        pose_out.r20 <= '0; pose_out.r21 <= '0;
                        // Dummy Translation
                        pose_out.tx <= {12'b0, link_cnt}; 
                        pose_out.ty <= '0;
                        pose_out.tz <= '0;
                        
                        if (link_cnt == MAX_LINKS - 1) begin
                            // Last link
                        end else begin
                            link_cnt <= link_cnt + 1;
                        end
                    end
                end
                
                DONE: begin
                    pose_valid <= 1'b0;
                end
            endcase
        end
    end

    always_comb begin
        next_state = state;
        case (state)
            IDLE: begin
                if (valid_i) next_state = CALC;
            end
            CALC: begin
                if ((link_cnt == MAX_LINKS - 1) && (pose_ready_i || !pose_valid)) begin
                     // If we just output the last link, go to DONE (or IDLE)
                     // Actually, if we output it this cycle, we are done.
                     next_state = IDLE; 
                end
            end
            DONE: begin
                next_state = IDLE;
            end
        endcase
    end

endmodule

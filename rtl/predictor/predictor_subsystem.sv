// Implementation Stage: Functional (Robust Handshaking & One-shot Prediction)
// =============================================================================
// File: predictor_subsystem.sv
// Description: Predictor Subsystem Top Level.
//              Implements a 3-stage parallel pipeline for collision prediction.
//              Ensures each batch is processed exactly once using s2_fired flag.
// =============================================================================

`timescale 1ns/1ps

module predictor_subsystem 
    import scopu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,
    input  logic        soft_rst_n_i,

    // 1. Configuration Interface
    input  logic [1:0]  cfg_shift_i,    // Ratio parameter S
    
    // 2. CHT Memory Interface (To Top-Level Controller)
    output logic [3:0]      lane_req_o,
    output logic [3:0][2:0] lane_bank_o,
    output logic [3:0][8:0] lane_addr_o,
    input  logic [3:0]      lane_grant_i,
    input  logic [3:0][7:0] cht_rdata_i,

    // 3. Input Stream (From SGU)
    input  logic                                   sgu_valid_i,
    output logic                                   sgu_ready_o,
    input  sphere_geo_t [PARALLELISM-1:0]          sgu_data_i,

    // 4. Output: High-Priority Collision Queue (Narrow)
    output logic           q_coll_we_o,
    output cdu_task_t      q_coll_wdata_o,
    input  logic           q_coll_full_i,

    // 5. Output: Low-Priority Safe Queue (Wide)
    output logic           q_noncoll_we_o,
    output cdu_task_t [3:0] q_noncoll_wdata_o,
    input  logic           q_noncoll_full_i,

    // 6. Status
    output logic           idle_o
);

    // =========================================================================
    // Internal Signal Definitions
    // =========================================================================
    logic                    accept_new_batch;

    // Stage 1 Signals
    sphere_geo_t [3:0]       s1_sphere_reg;
    logic        [3:0]       s1_lane_req;
    logic        [3:0][2:0]  s1_lane_bank;
    logic        [3:0][8:0]  s1_lane_addr;
    logic        [3:0]       lane_done_mask;
    logic                    all_lanes_done;

    // Stage 2 Signals
    sphere_geo_t [3:0]       s2_sphere;
    logic        [3:0]       s2_valid;
    logic        [3:0][7:0]  s2_cht_data_reg;
    logic                    s2_fired;
    logic        [3:0]       lane_grant_q;

    // Stage 3 Signals
    cdu_task_t [3:0]         s3_task;
    logic      [3:0]         s3_is_coll;

    // Serializer State
    typedef enum logic { PASS, REPLAY } state_t;
    state_t                  state, next_state;
    logic        [3:0]       remaining_coll_mask, next_remaining_coll_mask;

    // Routing Helpers
    logic        [3:0]       coll_mask_wire;
    logic        [3:0]       safe_mask_wire;
    logic        [1:0]       sel_idx;
    logic                    any_coll;

    // -------------------------------------------------------------------------
    // 1. Handshake & Flow Control
    // -------------------------------------------------------------------------
    
    assign all_lanes_done = &lane_done_mask;
    
    // Ready if: Previous batch fully read (all_lanes_done) AND processed (s2_fired)
    // AND serializer is idle AND downstream queues have space.
    assign sgu_ready_o = all_lanes_done && s2_fired && (state == PASS) && !q_coll_full_i && !q_noncoll_full_i;
    assign accept_new_batch = sgu_valid_i && sgu_ready_o;

    // Idle if we are ready for a new batch and NOT processing anything.
    assign idle_o = sgu_ready_o;

    // -------------------------------------------------------------------------
    // 2. Stage 1: Hashing & Memory Request
    // -------------------------------------------------------------------------
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) s1_sphere_reg <= '0;
        else if (!soft_rst_n_i) s1_sphere_reg <= '0;
        else if (accept_new_batch) s1_sphere_reg <= sgu_data_i;
    end

    genvar i;
    generate
        for (i = 0; i < 4; i++) begin : gen_hashers
            spatial_hasher u_hasher (
                .sphere_i   (s1_sphere_reg[i]),
                .bank_id_o  (s1_lane_bank[i]),
                .row_addr_o (s1_lane_addr[i])
            );
            assign s1_lane_req[i] = s1_sphere_reg[i].valid && !lane_done_mask[i];
        end
    endgenerate

    // Output to Top-Level Controller
    assign lane_req_o  = s1_lane_req;
    assign lane_bank_o = s1_lane_bank;
    assign lane_addr_o = s1_lane_addr;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lane_done_mask <= 4'hF; 
        end else if (!soft_rst_n_i) begin
            lane_done_mask <= 4'hF;
        end else if (accept_new_batch) begin
            for (int k=0; k<4; k++) lane_done_mask[k] <= !sgu_data_i[k].valid;
        end else begin
            lane_done_mask <= lane_done_mask | lane_grant_i;
        end
    end

    // -------------------------------------------------------------------------
    // 3. Stage 2: Prediction Logic (Registers)
    // -------------------------------------------------------------------------
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) lane_grant_q <= '0;
        else if (!soft_rst_n_i) lane_grant_q <= '0;
        else        lane_grant_q <= lane_grant_i;
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s2_sphere       <= '0;
            s2_valid        <= '0;
            s2_fired        <= 1'b1; 
            s2_cht_data_reg <= '0;
        end else if (!soft_rst_n_i) begin
            s2_sphere       <= '0;
            s2_valid        <= '0;
            s2_fired        <= 1'b1; 
            s2_cht_data_reg <= '0;
        end else begin
            // Capture data when grant was asserted in previous cycle
            for (int k=0; k<4; k++) begin
                if (lane_grant_q[k]) s2_cht_data_reg[k] <= cht_rdata_i[k];
            end

            if (accept_new_batch) begin
                s2_valid <= '0;
                s2_fired <= 1'b0;
            end else if (all_lanes_done && !s2_fired && !q_coll_full_i && !q_noncoll_full_i) begin
                s2_sphere <= s1_sphere_reg;
                for (int k=0; k<4; k++) s2_valid[k] <= s1_sphere_reg[k].valid;
                s2_fired <= 1'b1;
            end else begin
                s2_valid <= '0;
            end
        end
    end

    generate
        for (i = 0; i < 4; i++) begin : gen_pred_logic
            prediction_logic u_pred (
                .cfg_shift_i         (cfg_shift_i),
                .sphere_i            (s2_sphere[i]),
                .cht_data_i          (s2_cht_data_reg[i]),
                .is_potential_coll_o (s3_is_coll[i]),
                .task_o              (s3_task[i])
            );
        end
    endgenerate

    // -------------------------------------------------------------------------
    // 4. Stage 3: Routing & Serializer
    // -------------------------------------------------------------------------
    
    assign coll_mask_wire = s2_valid & s3_is_coll;
    assign safe_mask_wire = s2_valid & ~s3_is_coll;
    assign any_coll       = (state == PASS) ? |coll_mask_wire : |remaining_coll_mask;
    
    always_comb begin
        logic [3:0] current_mask;
        current_mask = (state == PASS) ? coll_mask_wire : remaining_coll_mask;
        if      (current_mask[0]) sel_idx = 2'd0;
        else if (current_mask[1]) sel_idx = 2'd1;
        else if (current_mask[2]) sel_idx = 2'd2;
        else                      sel_idx = 2'd3;
    end

    // Serializer Next State Logic
    always_comb begin
        next_state = state;
        next_remaining_coll_mask = remaining_coll_mask;

        if (!q_coll_full_i) begin
            case (state)
                PASS: begin
                    if ($countones(coll_mask_wire) > 1) begin
                        next_state = REPLAY;
                        next_remaining_coll_mask = coll_mask_wire & ~(4'b1 << sel_idx);
                    end
                end
                REPLAY: begin
                    next_remaining_coll_mask = remaining_coll_mask & ~(4'b1 << sel_idx);
                    if ($countones(next_remaining_coll_mask) <= 1) begin
                        next_state = PASS;
                    end
                end
            endcase
        end
    end

    // Serializer State Register
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= PASS;
            remaining_coll_mask <= '0;
        end else if (!soft_rst_n_i) begin
            state <= PASS;
            remaining_coll_mask <= '0;
        end else begin
            state <= next_state;
            remaining_coll_mask <= next_remaining_coll_mask;
        end
    end

    assign q_coll_we_o    = any_coll && !q_coll_full_i;
    assign q_coll_wdata_o = s3_task[sel_idx];

    assign q_noncoll_we_o = |safe_mask_wire && !q_noncoll_full_i && (state == PASS);
    always_comb begin
        for (int j=0; j<4; j++) begin
            q_noncoll_wdata_o[j]       = s3_task[j];
            q_noncoll_wdata_o[j].valid = safe_mask_wire[j] && (state == PASS);
        end
    end

endmodule

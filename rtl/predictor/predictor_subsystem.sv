// Implementation Stage: Functional
// =============================================================================
// File: predictor_subsystem.sv
// Description: Predictor Subsystem Top Level.
//              Implements a 3-stage parallel pipeline for collision prediction.
//              Follows Spec 5.2.
// =============================================================================

`timescale 1ns/1ps

module predictor_subsystem 
    import scopu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    // 1. Configuration Interface
    input  logic [1:0]  cfg_shift_i,    // Ratio parameter S
    
    // Update Port (From AXI or QUU)
    input  logic        update_we_i,
    input  logic [2:0]  update_bank_i,
    input  logic [8:0]  update_addr_i,
    input  logic [7:0]  update_wdata_i,

    // 2. Input Stream (From SGU)
    input  logic                                   sgu_valid_i,
    output logic                                   sgu_ready_o,
    input  sphere_geo_t [PARALLELISM-1:0]          sgu_data_i,

    // 3. Output: High-Priority Collision Queue (Narrow)
    output logic           q_coll_we_o,
    output cdu_task_t      q_coll_wdata_o,
    input  logic           q_coll_full_i,

    // 4. Output: Low-Priority Safe Queue (Wide)
    output logic           q_noncoll_we_o,
    output cdu_task_t [3:0] q_noncoll_wdata_o,
    input  logic           q_noncoll_full_i
);

    // -------------------------------------------------------------------------
    // Signal Definitions
    // -------------------------------------------------------------------------
    
    // Global Stall Signal
    logic stall_pipeline;
    
    // Stage 1 Signals
    logic [3:0]      s1_lane_req;
    logic [3:0][2:0] s1_lane_bank;
    logic [3:0][8:0] s1_lane_addr;
    logic [3:0]      s1_lane_grant;
    
    // Bank Conflict Handling
    logic [3:0]      lane_done_mask;
    logic [3:0]      s1_lane_grant_d1;
    logic [3:0][7:0] s2_cht_data_out;      // Raw from SRAM
    logic [3:0][7:0] s2_cht_data_gathered; // Registers
    logic [3:0][7:0] s2_cht_data_comb;     // Muxed result
    
    // Stage 2 Signals (Latched from Stage 1)
    sphere_geo_t [3:0] s2_sphere;
    logic        [3:0] s2_valid;
    logic        [3:0][7:0] s2_cht_data;
    
    // Stage 3 Signals (Latched from Stage 2)
    cdu_task_t [3:0] s3_task;
    logic      [3:0] s3_valid;
    logic      [3:0] s3_is_coll;
    
    // Serializer State
    typedef enum logic { PASS, REPLAY } state_t;
    state_t state;
    logic [3:0] remaining_coll_mask;

    // -------------------------------------------------------------------------
    // 1. Stage 1: Hashing & Bank Arbitration
    // -------------------------------------------------------------------------
    
    genvar i;
    generate
        for (i = 0; i < 4; i++) begin : gen_hashers
            spatial_hasher u_hasher (
                .sphere_i   (sgu_data_i[i]),
                .bank_id_o  (s1_lane_bank[i]),
                .row_addr_o (s1_lane_addr[i])
            );
            // Request only if valid and not already done
            assign s1_lane_req[i] = sgu_valid_i && sgu_data_i[i].valid && !lane_done_mask[i];
        end
    endgenerate

    cht_memory_controller u_cht_mem (
        .clk           (clk),
        .rst_n         (rst_n),
        .update_we_i   (update_we_i),
        .update_bank_i (update_bank_i),
        .update_addr_i (update_addr_i),
        .update_wdata_i(update_wdata_i),
        .lane_req_i    (s1_lane_req),
        .lane_bank_i   (s1_lane_bank),
        .lane_addr_i   (s1_lane_addr),
        .lane_grant_o  (s1_lane_grant),
        .lane_rdata_o  (s2_cht_data_out) 
    );
    
    // -------------------------------------------------------------------------
    // 1.5 Data Gathering & Stall Logic
    // -------------------------------------------------------------------------
    
    // Track Grants for Data Capture (1 cycle latency)
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) s1_lane_grant_d1 <= '0;
        else        s1_lane_grant_d1 <= s1_lane_grant;
    end

    // Done Mask
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            lane_done_mask <= '0;
        end else if (sgu_valid_i) begin
            if (!stall_pipeline) 
                lane_done_mask <= '0; // Accepted, clear for next
            else 
                lane_done_mask <= lane_done_mask | s1_lane_grant;
        end else begin
            lane_done_mask <= '0;
        end
    end
    
    // Data Buffer
    always_ff @(posedge clk) begin
        for (int k=0; k<4; k++) begin
            if (s1_lane_grant_d1[k]) begin
                s2_cht_data_gathered[k] <= s2_cht_data_out[k];
            end
        end
    end
    
    // Mux: Use fresh data if just arriving, else gathered data
    always_comb begin
        for (int k=0; k<4; k++) begin
            s2_cht_data_comb[k] = s1_lane_grant_d1[k] ? s2_cht_data_out[k] : s2_cht_data_gathered[k];
        end
    end

    // -------------------------------------------------------------------------
    // 2. Stage 2: Prediction Logic
    // -------------------------------------------------------------------------
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            s2_sphere <= '0;
            s2_valid  <= '0;
            s2_cht_data <= '0;
        end else if (!stall_pipeline) begin
            s2_sphere <= sgu_data_i;
            for (int k=0; k<4; k++) begin
                s2_valid[k] <= sgu_valid_i && sgu_data_i[k].valid;
            end
            s2_cht_data <= s2_cht_data_comb;
        end
    end

    generate
        for (i = 0; i < 4; i++) begin : gen_pred_logic
            prediction_logic u_pred (
                .cfg_shift_i         (cfg_shift_i),
                .sphere_i            (s2_sphere[i]),
                .cht_data_i          (s2_cht_data[i]),
                .is_potential_coll_o (s3_is_coll[i]),
                .task_o              (s3_task[i])
            );
            assign s3_valid[i] = s2_valid[i];
        end
    endgenerate

    // -------------------------------------------------------------------------
    // 3. Stage 3: Routing & Serializer
    // -------------------------------------------------------------------------
    
    logic [3:0] coll_mask_wire;
    logic [3:0] safe_mask_wire;
    logic [1:0] sel_idx;
    logic       any_coll;

    assign coll_mask_wire = s3_valid & s3_is_coll;
    assign safe_mask_wire = s3_valid & ~s3_is_coll;
    assign any_coll       = (state == PASS) ? |coll_mask_wire : |remaining_coll_mask;
    
    // Serializer Logic: Priority Encoder
    always_comb begin
        logic [3:0] current_mask;
        current_mask = (state == PASS) ? coll_mask_wire : remaining_coll_mask;
        
        if      (current_mask[0]) sel_idx = 2'd0;
        else if (current_mask[1]) sel_idx = 2'd1;
        else if (current_mask[2]) sel_idx = 2'd2;
        else                      sel_idx = 2'd3;
    end

    // Serializer FSM
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= PASS;
            remaining_coll_mask <= '0;
        end else if (!q_coll_full_i) begin
            case (state)
                PASS: begin
                    if ($countones(coll_mask_wire) > 1) begin
                        state <= REPLAY;
                        remaining_coll_mask <= coll_mask_wire & ~(4'b1 << sel_idx);
                    end
                end
                REPLAY: begin
                    remaining_coll_mask <= remaining_coll_mask & ~(4'b1 << sel_idx);
                    if ($countones(remaining_coll_mask) <= 1) begin
                        state <= PASS;
                    end
                end
            endcase
        end
    end

    // Output Assigments
    assign q_coll_we_o    = any_coll && !q_coll_full_i;
    assign q_coll_wdata_o = s3_task[sel_idx];

    assign q_noncoll_we_o = |safe_mask_wire && !q_noncoll_full_i && (state == PASS);
    always_comb begin
        for (int j=0; j<4; j++) begin
            q_noncoll_wdata_o[j]       = s3_task[j];
            q_noncoll_wdata_o[j].valid = safe_mask_wire[j];
        end
    end

    // -------------------------------------------------------------------------
    // 4. Flow Control
    // -------------------------------------------------------------------------
    // Stall if requests pending, OR grants in flight (data not returned yet)
    // s1_lane_req depends on !done.
    // s1_lane_grant != 0 means we are fetching data now.
    
    assign stall_pipeline = (sgu_valid_i && (|s1_lane_req || |s1_lane_grant)) || 
                            (state == REPLAY) || 
                            (any_coll && q_coll_full_i) || 
                            (|safe_mask_wire && q_noncoll_full_i);

    assign sgu_ready_o = !stall_pipeline;

endmodule

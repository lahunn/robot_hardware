// =============================================================================
// File: dispatcher_unit.sv
// Description: Dispatcher Top Level - Task routing and load balancing
//              Contains Q_COLL, Q_NONCOLL, and Arbitration Logic
// Notes:
// - Receives pred_packet_t from predictor pipeline
// - Routes to cdu_task_t output toward CDU cluster
// - Implements fairness and priority queuing
// - Imports scopu_pkg (sphere_geo_t, pred_packet_t, cdu_task_t, PARALLELISM)
// =============================================================================

`timescale 1ns/1ps

module dispatcher_unit 
    import scopu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,
    input  logic        global_stop,

    // Control from Global CSR
    input  logic        all_preds_done_i,

    // Queue Write Interfaces (From Predictor)
    input  logic            q_coll_we_i,
    input  cdu_task_t       q_coll_wdata_i,
    output logic            q_coll_full_o,
    
    input  logic            q_noncoll_we_i,
    input  cdu_task_t [3:0] q_noncoll_wdata_i,
    output logic            q_noncoll_full_o,
    output logic            q_noncoll_prog_full_o,

    // To CDU Cluster
    input  logic [3:0]      cdu_ready_i,
    output cdu_task_t [3:0] cdu_task_o,
    output logic [3:0]      cdu_valid_o
);

    // -------------------------------------------------------------------------
    // Internal Signals
    // -------------------------------------------------------------------------
    logic            q_coll_empty;
    logic            q_coll_re;
    cdu_task_t       q_coll_rdata;

    logic            q_noncoll_empty;
    logic            q_noncoll_re;
    cdu_task_t       q_noncoll_rdata;
    logic            q_noncoll_rvalid; // From FIFO
    
    logic            allow_safe_dispatch;
    
    // -------------------------------------------------------------------------
    // 1. Queue Instantiation
    // -------------------------------------------------------------------------
    
    // Q_COLL (Standard FIFO, Depth 8)
    sync_fifo #(
        .WIDTH(80), 
        .DEPTH(8)
    ) u_q_coll (
        .clk     (clk),
        .rst_n   (rst_n),
        .flush   (global_stop),
        .we      (q_coll_we_i),
        .wdata   (q_coll_wdata_i),
        .full    (q_coll_full_o),
        .re      (q_coll_re),
        .rdata   (q_coll_rdata),
        .empty   (q_coll_empty),
        .count   ()
    );

    // Q_NONCOLL (Asymmetric FIFO, Depth 16 lines = 64 tasks)
    asymmetric_fifo u_q_noncoll (
        .clk         (clk),
        .rst_n       (rst_n),
        .we_i        (q_noncoll_we_i),
        .wdata_i     (q_noncoll_wdata_i),
        .full_o      (q_noncoll_full_o),
        .prog_full_o (q_noncoll_prog_full_o),
        .re_i        (q_noncoll_re),
        .rdata_o     (q_noncoll_rdata),
        .empty_o     (q_noncoll_empty),
        .rvalid_o    (q_noncoll_rvalid)
    );

    // -------------------------------------------------------------------------
    // 2. Arbitration & Distribution Logic (Spec 5.4)
    // -------------------------------------------------------------------------
    
    assign allow_safe_dispatch = q_noncoll_prog_full_o || all_preds_done_i;
    
    // Find First Ready Core
    logic [1:0] target_core_idx;
    logic       any_core_ready;

    always_comb begin
        any_core_ready = |cdu_ready_i;
        if      (cdu_ready_i[0]) target_core_idx = 2'd0;
        else if (cdu_ready_i[1]) target_core_idx = 2'd1;
        else if (cdu_ready_i[2]) target_core_idx = 2'd2;
        else                     target_core_idx = 2'd3;
    end

    // Dispatch State Machine / Logic
    always_comb begin
        q_coll_re      = 1'b0;
        q_noncoll_re   = 1'b0;
        cdu_valid_o    = 4'b0;
        cdu_task_o     = '{default: '0};

        if (any_core_ready && !global_stop) begin
            // Priority 1: Q_COLL
            if (!q_coll_empty) begin
                q_coll_re = 1'b1;
                cdu_task_o[target_core_idx]  = q_coll_rdata;
                cdu_valid_o[target_core_idx] = 1'b1;
            end 
            // Priority 2: Q_NONCOLL (Lazy)
            else if (!q_noncoll_empty && allow_safe_dispatch) begin
                q_noncoll_re = 1'b1;
                // Note: Asymmetric FIFO read latency is 1 cycle?
                // Standard design usually has data available at 'empty=0'.
                // If using FWFT (First-Word Fall Through), data is ready.
                // Assuming FWFT-like behavior or pre-fetch for this logic.
                
                // BUBBLE FILTERING:
                // We popped a task. Is it valid?
                if (q_noncoll_rdata.valid) begin
                    cdu_task_o[target_core_idx]  = q_noncoll_rdata;
                    cdu_valid_o[target_core_idx] = 1'b1;
                end
                // If invalid (Bubble), we consumed it (re=1) but didn't issue to CDU.
            end
        end
    end

endmodule

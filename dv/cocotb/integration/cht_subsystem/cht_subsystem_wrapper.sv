// Wrapper for CHT Subsystem Integration (Predictor + QUU + Memory)
`timescale 1ns/1ps

module cht_subsystem_wrapper
    import scopu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    // 1. Predictor Interface (From SGU)
    input  sphere_geo_t [PARALLELISM-1:0]          sgu_data_i,
    input  logic                                   sgu_valid_i,
    output logic                                   sgu_ready_o,
    
    // Predictor Config
    input  logic [1:0]                             cfg_shift_i,

    // Predictor Outputs
    output logic           q_coll_we_o,
    output cdu_task_t      q_coll_wdata_o,
    input  logic           q_coll_full_i,

    output logic           q_noncoll_we_o,
    output cdu_task_t [3:0] q_noncoll_wdata_o,
    input  logic           q_noncoll_full_i,
    output logic           pred_idle_o,

    // QUU Interface (From CDU)
    input  logic [3:0]        cdu_valid_i,
    input  cdu_result_t [3:0] cdu_result_i,
    output logic [3:0]        quu_ready_o, // NEW: Backpressure
    
    // QUU Config
    input  logic [15:0]       cfg_prob_thresh_i,
    input  logic              global_stop,
    output logic              quu_error_o
);

    // -------------------------------------------------------------------------
    // Interconnect Signals
    // -------------------------------------------------------------------------
    
    // Predictor <-> Controller
    logic [3:0]      lane_req;
    logic [3:0][2:0] lane_bank;
    logic [3:0][8:0] lane_addr;
    logic [3:0]      lane_grant;
    logic [3:0][7:0] lane_rdata;

    // QUU <-> Controller
    logic            quu_req;
    logic            quu_we;
    logic [2:0]      quu_bank;
    logic [8:0]      quu_addr;
    logic [7:0]      quu_wdata;
    logic            quu_grant;
    logic [7:0]      quu_rdata;

    // -------------------------------------------------------------------------
    // Instantiations
    // -------------------------------------------------------------------------

    predictor_subsystem u_predictor (
        .clk             (clk),
        .rst_n           (rst_n),
        .cfg_shift_i     (cfg_shift_i),
        // Lane Interface
        .lane_req_o      (lane_req),
        .lane_bank_o     (lane_bank),
        .lane_addr_o     (lane_addr),
        .lane_grant_i    (lane_grant),
        .cht_rdata_i     (lane_rdata),
        
        .sgu_valid_i     (sgu_valid_i),
        .sgu_ready_o     (sgu_ready_o),
        .sgu_data_i      (sgu_data_i),
        .q_coll_we_o     (q_coll_we_o),
        .q_coll_wdata_o  (q_coll_wdata_o),
        .q_coll_full_i   (q_coll_full_i),
        .q_noncoll_we_o  (q_noncoll_we_o),
        .q_noncoll_wdata_o(q_noncoll_wdata_o),
        .q_noncoll_full_i(q_noncoll_full_i),
        .idle_o          (pred_idle_o)
    );
    
    quu u_quu (
        .clk              (clk),
        .rst_n            (rst_n),
        .lane_valid_i     (cdu_valid_i), // Renamed port
        .cdu_result_i     (cdu_result_i),
        .cfg_prob_thresh_i(cfg_prob_thresh_i),
        .global_stop      (global_stop),
        .cht_req_o        (quu_req),
        .cht_we_o         (quu_we),
        .cht_bank_o       (quu_bank),
        .cht_addr_o       (quu_addr),
        .cht_wdata_o      (quu_wdata),
        .cht_rdata_i      (quu_rdata),
        .cht_grant_i      (quu_grant),
        .lane_ready_o     (quu_ready_o), // New port
        .error_overflow_o (quu_error_o)
    );

    cht_memory_controller u_mem (
        .clk         (clk),
        .rst_n       (rst_n),
        // QUU Interface
        .quu_req_i   (quu_req),
        .quu_we_i    (quu_we),
        .quu_bank_i  (quu_bank),
        .quu_addr_i  (quu_addr),
        .quu_wdata_i (quu_wdata),
        .quu_grant_o (quu_grant),
        .quu_rdata_o (quu_rdata),
        // Lane Interface
        .lane_req_i  (lane_req),
        .lane_bank_i (lane_bank),
        .lane_addr_i (lane_addr),
        .lane_grant_o(lane_grant),
        .lane_rdata_o(lane_rdata)
    );

endmodule
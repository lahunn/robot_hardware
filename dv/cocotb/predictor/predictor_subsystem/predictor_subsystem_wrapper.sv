// Wrapper for verifying predictor_subsystem with cht_memory_controller
`timescale 1ns/1ps

module predictor_subsystem_wrapper
    import scopu_pkg::*;
(
    input  logic        clk,
    input  logic        rst_n,

    // 1. Configuration Interface
    input  logic [1:0]  cfg_shift_i,
    
    // Update Port (Mapped to QUU port of controller for test)
    input  logic        update_we_i,
    input  logic [2:0]  update_bank_i,
    input  logic [8:0]  update_addr_i,
    input  logic [7:0]  update_wdata_i,

    // 2. Input Stream (From SGU)
    input  logic                                   sgu_valid_i,
    output logic                                   sgu_ready_o,
    input  sphere_geo_t [PARALLELISM-1:0]          sgu_data_i,

    // 3. Output: High-Priority Collision Queue
    output logic           q_coll_we_o,
    output cdu_task_t      q_coll_wdata_o,
    input  logic           q_coll_full_i,

    // 4. Output: Low-Priority Safe Queue
    output logic           q_noncoll_we_o,
    output cdu_task_t [3:0] q_noncoll_wdata_o,
    input  logic           q_noncoll_full_i,

    output logic           idle_o
);

    // Interconnect Signals
    logic [3:0]      lane_req;
    logic [3:0][2:0] lane_bank;
    logic [3:0][8:0] lane_addr;
    logic [3:0]      lane_grant;
    logic [3:0][7:0] lane_rdata;

    predictor_subsystem u_dut (
        .clk             (clk),
        .rst_n           (rst_n),
        .soft_rst_n_i    (rst_n),
        .cfg_shift_i     (cfg_shift_i),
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
        .idle_o          (idle_o)
    );

    cht_memory_controller u_mem (
        .clk         (clk),
        .rst_n       (rst_n),
        // Map Update port to QUU Write
        .quu_req_i   (update_we_i),
        .quu_we_i    (update_we_i), // Always write in this test wrapper
        .quu_bank_i  (update_bank_i),
        .quu_addr_i  (update_addr_i),
        .quu_wdata_i (update_wdata_i),
        .quu_grant_o (),
        .quu_rdata_o (),
        // Lane Interface
        .lane_req_i  (lane_req),
        .lane_bank_i (lane_bank),
        .lane_addr_i (lane_addr),
        .lane_grant_o(lane_grant),
        .lane_rdata_o(lane_rdata)
    );

endmodule

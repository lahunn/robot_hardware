// Implementation Stage: SAS Integration
// =============================================================================
// File: sas_top.sv
// Description: Spatially Aware Scheduler Top Level.
//              Integrates DPU, Query Generator, RPU, and the S-COPU Accelerator.
// =============================================================================

`timescale 1ns / 1ps

module sas_top
  import scopu_pkg::*, sas_pkg::*;
(
  input  logic        clk,
  input  logic        rst_n,

  // Host Configuration Interface
  input  logic        cfg_we,
  input  logic [31:0] cfg_addr,
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata,

  // Host Pose Input Stream (for filling DPU buffer)
  input  logic          rx_valid,
  output logic          rx_ready,
  input  joint_angles_t rx_data,

  // System Interrupt
  output logic          irq_o
);

  // =========================================================================
  // Internal Signals
  // =========================================================================
  
  // DPU <-> Query Gen
  sas_motion_meta_t [SAS_GROUP_SIZE-1:0] motion_meta;
  logic [SAS_GROUP_SIZE-1:0]             motion_valid;
  logic                                  batch_start;
  
  logic [SAS_POSE_IDX_W-1:0]             pose_rd_idx;
  joint_angles_t                         pose_rd_data;

  // Query Gen <-> S-COPU
  logic                                  sgu_req_valid;
  logic                                  sgu_req_ready;
  joint_angles_t                         sgu_req_angles;
  logic [7:0]                            sgu_req_motion_id;

  // S-COPU <-> RPU
  logic                                  res_valid;
  logic                                  res_ready; // Unused by RPU (always ready)
  result_t                               res_data;
  logic [7:0]                            res_motion_id;

  // RPU <-> Query Gen
  logic [SAS_GROUP_SIZE-1:0]             motion_stop;

  // Config Bus Mux
  logic [31:0] rdata_dpu, rdata_rpu, rdata_scopu;
  
  // =========================================================================
  // 1. SAS Data Processing Unit (DPU)
  // =========================================================================
  sas_dpu u_dpu (
    .clk            (clk),
    .rst_n          (rst_n),
    .cfg_we         (cfg_we),
    .cfg_addr       (cfg_addr[15:0]),
    .cfg_wdata      (cfg_wdata),
    .cfg_rdata      (rdata_dpu),
    .rx_valid       (rx_valid),
    .rx_ready       (rx_ready),
    .rx_data        (rx_data),
    .motion_meta_o  (motion_meta),
    .motion_valid_o (motion_valid),
    .batch_start_o  (batch_start),
    .pose_rd_idx_i  (pose_rd_idx),
    .pose_rd_data_o (pose_rd_data)
  );

  // =========================================================================
  // 2. SAS Query Generator
  // =========================================================================
  sas_query_gen u_query_gen (
    .clk            (clk),
    .rst_n          (rst_n),
    .batch_start_i  (batch_start),
    .motion_meta_i  (motion_meta),
    .motion_valid_i (motion_valid),
    .motion_stop_i  (motion_stop),
    .pose_rd_idx_o  (pose_rd_idx),
    .pose_rd_data_i (pose_rd_data),
    .sgu_valid_o    (sgu_req_valid),
    .sgu_ready_i    (sgu_req_ready),
    .sgu_angles_o   (sgu_req_angles),
    .sgu_motion_id_o(sgu_req_motion_id)
  );

  // =========================================================================
  // 3. S-COPU Accelerator Core
  // =========================================================================
  // Note: Connecting sgu_req_motion_id to rx_user.
  // s_copu_top MUST propagate rx_user to tx_user for SAS to work.
  
  s_copu_top u_scopu_core (
    .clk          (clk),
    .rst_n        (rst_n),
    
    // Input Stream
    .rx_valid     (sgu_req_valid),
    .rx_ready     (sgu_req_ready),
    .rx_data      (sgu_req_angles),
    .rx_user      (sgu_req_motion_id),
    
    // Output Result
    .tx_valid     (res_valid),
    .tx_ready     (1'b1), // RPU is always ready
    .tx_data      (res_data),
    .tx_user      (res_motion_id),
    .irq_o        (irq_o),
    
    // Config Interface (0x0000 - 0x3FFF)
    .cfg_write_en (cfg_we),
    .cfg_addr     (cfg_addr),
    .cfg_wdata    (cfg_wdata),
    .cfg_rdata    (rdata_scopu)
  );

  // =========================================================================
  // 4. SAS Result Processing Unit (RPU)
  // =========================================================================
  sas_rpu u_rpu (
    .clk               (clk),
    .rst_n             (rst_n),
    .batch_start_i     (batch_start),
    .result_valid_i    (res_valid),
    .result_motion_id_i(res_motion_id),
    .result_collision_i(res_data.collision),
    .motion_stop_o     (motion_stop),
    .cfg_we            (cfg_we),
    .cfg_addr          (cfg_addr[15:0]),
    .cfg_rdata         (rdata_rpu)
  );

  // =========================================================================
  // Read Data Mux
  // =========================================================================
  always_comb begin
    casez (cfg_addr[15:12])
      4'h5:    cfg_rdata = rdata_dpu | rdata_rpu; // SAS Region (0x5...)
      default: cfg_rdata = rdata_scopu;           // S-COPU Regions (0x0..0x3)
    endcase
  end

endmodule

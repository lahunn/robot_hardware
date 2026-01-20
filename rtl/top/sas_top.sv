// Implementation Stage: SAS Integration
// =============================================================================
// File: sas_top.sv
// Description: Spatially Aware Scheduler Top Level.
//              Integrates 4 independent S-COPU instances (1 core each).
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

  // Query Gen <-> S-COPUs (4 parallel streams)
  logic [SAS_GROUP_SIZE-1:0]             sgu_req_valid;
  logic [SAS_GROUP_SIZE-1:0]             sgu_req_ready;
  joint_angles_t                         sgu_req_angles; // Note: Shared data bus, but individual valids
  logic [7:0]                            sgu_req_motion_id; // For metadata tracking in SAS

  // S-COPUs Output Result
  logic [SAS_GROUP_SIZE-1:0]             res_valid;
  result_t [SAS_GROUP_SIZE-1:0]          res_data;
  logic [SAS_GROUP_SIZE-1:0]             scopu_irq;

  // RPU <-> Query Gen
  logic [SAS_GROUP_SIZE-1:0]             motion_stop;

  // Config Bus Mux/Broadcast
  logic [31:0] rdata_dpu, rdata_rpu;
  logic [31:0] rdata_scopu [SAS_GROUP_SIZE-1:0];
  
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
    .sgu_motion_id_o(sgu_req_motion_id) // Unused by S-COPU but kept for symmetry
  );

  // =========================================================================
  // 3. S-COPU Accelerator Cores (4 Instances)
  // =========================================================================
  generate
    for (genvar i = 0; i < SAS_GROUP_SIZE; i++) begin : gen_scopu_instances
      s_copu_top u_scopu (
        .clk          (clk),
        .rst_n        (rst_n),
        
        // Input Stream (from Query Gen)
        .rx_valid     (sgu_req_valid[i]),
        .rx_ready     (sgu_req_ready[i]),
        .rx_data      (sgu_req_angles),
        .rx_user      (8'd0), 
        
        // Output Result (to SAS RPU)
        .tx_valid     (res_valid[i]),
        .tx_ready     (1'b1),
        .tx_data      (res_data[i]),
        .tx_user      (),
        .irq_o        (scopu_irq[i]),
        
        // Config Interface (Broadcast write to all, read from i)
        .cfg_write_en (cfg_we),
        .cfg_addr     (cfg_addr),
        .cfg_wdata    (cfg_wdata),
        .cfg_rdata    (rdata_scopu[i])
      );
    end
  endgenerate

  // -------------------------------------------------------------------------
  // Debug Displays
  // -------------------------------------------------------------------------
`ifdef COCOTB_SIM
  initial begin
    $display("T=%0t [SAS_TOP] Simulation Started. GROUP_SIZE=%0d", $time, SAS_GROUP_SIZE);
  end

  always @(posedge clk) begin
    if (batch_start) begin
      $display("T=%0t [SAS_DEBUG] BATCH_START Pulse Detected!", $time);
    end
    if (|res_valid) begin
      $display("T=%0t [SAS_DEBUG] RESULT: valid=%b, coll=%b", 
               $time, res_valid, {res_data[3].collision, res_data[2].collision, res_data[1].collision, res_data[0].collision});
    end
  end
`endif

  // =========================================================================
  // 4. SAS Result Processing Unit (RPU)
  // =========================================================================
  // Updated RPU to monitor 4 independent result signals
  sas_rpu u_rpu (
    .clk               (clk),
    .rst_n             (rst_n),
    .batch_start_i     (batch_start),
    .result_valid_i    (res_valid),
    .result_data_i     (res_data),
    .motion_stop_o     (motion_stop),
    .cfg_we            (cfg_we),
    .cfg_addr          (cfg_addr[15:0]),
    .cfg_rdata         (rdata_rpu)
  );

  assign irq_o = |scopu_irq;

  // =========================================================================
  // Read Data Mux
  // =========================================================================
  always_comb begin
    casez (cfg_addr[15:12])
      4'h5:    cfg_rdata = rdata_dpu | rdata_rpu;
      default: cfg_rdata = rdata_scopu[0]; // Readback from instance 0
    endcase
  end

endmodule
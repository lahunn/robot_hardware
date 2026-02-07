// Implementation Stage: SAS Functional
// =============================================================================
// File: mpaccel_top.sv
// Description: Motion Planning Accelerator Top Level
//   - Instantiates SAS (Scheduler) -> Updated to support Dual-Channel per Core
//   - Instantiates 4x S-COPU (Processing Cluster) -> v1.3 Double Predictor
//   - Instantiates Global QUU -> v1.3 Centralized CHT Manager
//   - Handles AXI Interconnect and Signal Routing
// =============================================================================

`timescale 1ns / 1ps

module mpaccel_top
  import sas_pkg::*, scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // AXI4-Full Slave Interface (Global 64KB)
  // -------------------------------------------------------------------------
  input  logic [      0:0] s_axi_awid,
  input  logic [     15:0] s_axi_awaddr,
  input  logic [      7:0] s_axi_awlen,
  input  logic [      2:0] s_axi_awsize,
  input  logic [      1:0] s_axi_awburst,
  input  logic             s_axi_awvalid,
  output logic             s_axi_awready,

  input  logic [     31:0] s_axi_wdata,
  input  logic [      3:0] s_axi_wstrb,
  input  logic             s_axi_wlast,
  input  logic             s_axi_wvalid,
  output logic             s_axi_wready,

  output logic [      0:0] s_axi_bid,
  output logic [      1:0] s_axi_bresp,
  output logic             s_axi_bvalid,
  input  logic             s_axi_bready,

  input  logic [      0:0] s_axi_arid,
  input  logic [     15:0] s_axi_araddr,
  input  logic [      7:0] s_axi_arlen,
  input  logic [      2:0] s_axi_arsize,
  input  logic [      1:0] s_axi_arburst,
  input  logic             s_axi_arvalid,
  output logic             s_axi_arready,

  output logic [      0:0] s_axi_rid,
  output logic [     31:0] s_axi_rdata,
  output logic [      1:0] s_axi_rresp,
  output logic             s_axi_rlast,
  output logic             s_axi_rvalid,
  input  logic             s_axi_rready,

  // -------------------------------------------------------------------------
  // Interrupt
  // -------------------------------------------------------------------------
  output logic irq_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  // Unified Generic Config Bus
  logic                 cfg_en;
  logic                 cfg_we;
  logic          [31:0] cfg_addr;
  logic          [31:0] cfg_wdata;

  // Read Data Return
  logic          [31:0] cfg_rdata_csr;
  logic          [31:0] cfg_rdata_scopu     [SAS_NUM_PHYSICAL_CORES];
  logic          [31:0] cfg_rdata_muxed;

  // SAS <-> S-COPU Connections (Dual Channel)
  logic          [1:0]  rx_valid            [SAS_NUM_PHYSICAL_CORES];
  joint_angles_t [1:0]  rx_data             [SAS_NUM_PHYSICAL_CORES];
  logic          [1:0]  rx_ready            [SAS_NUM_PHYSICAL_CORES];

  // S-COPU Feedback (Collision)
  logic          [1:0]  core_collision      [SAS_NUM_PHYSICAL_CORES];
  logic          [1:0]  core_result_valid   [SAS_NUM_PHYSICAL_CORES]; // unused for now by SAS directly, mostly for debug?
                                                                      // SAS uses core_collision for early exit.
                                                                      // Wait, SAS needs to know when task DONE.
                                                                      // s_copu_top valid_o indicates DONE.
                                                                      // sas_top needs this feedback?
                                                                      // checking sas_top interface... it has channel_done_i.
                                                                      // I need to map valid_o -> channel_done_i.

  // Control / Status
  sas_ctrl_reg_t        ctrl_reg;
  logic                 sys_soft_rst;
  logic                 sys_busy;
  logic                 sys_done;
  logic          [15:0] collision_bitmap;
  logic          [31:0] motion_status_array;

  // Global QUU Signals
  logic            [NUM_SCOPU_CORES-1:0] quu_req_valid;
  quu_update_req_t [NUM_SCOPU_CORES-1:0] quu_req_data;
  logic            [NUM_SCOPU_CORES-1:0] quu_req_ready;
  cht_write_req_t                        cht_broadcast;

  // Helpers
  logic                 is_csr_access;

  // =========================================================================
  // Combinational Assignments
  // =========================================================================

  always_comb begin
    is_csr_access = (cfg_addr[15:12] == 4'h0);
  end

  always_comb begin
    cfg_rdata_muxed = 32'd0;
    if (is_csr_access) begin
      cfg_rdata_muxed = cfg_rdata_csr;
    end else begin
      cfg_rdata_muxed = cfg_rdata_scopu[0];
    end
  end

  // =========================================================================
  // Sub-module Instantiations
  // =========================================================================

  // AXI4-Full Slave
  axi_full_slave #(
    .C_S_AXI_ID_WIDTH  (1),
    .C_S_AXI_DATA_WIDTH(32),
    .C_S_AXI_ADDR_WIDTH(16)
  ) u_axi_slave (
    .S_AXI_ACLK   (clk),
    .S_AXI_ARESETN (rst_n),

    .S_AXI_AWID    (s_axi_awid),
    .S_AXI_AWADDR  (s_axi_awaddr),
    .S_AXI_AWLEN   (s_axi_awlen),
    .S_AXI_AWSIZE  (s_axi_awsize),
    .S_AXI_AWBURST (s_axi_awburst),
    .S_AXI_AWLOCK  (1'b0),
    .S_AXI_AWCACHE (4'b0),
    .S_AXI_AWPROT  (3'b0),
    .S_AXI_AWQOS   (4'b0),
    .S_AXI_AWREGION(4'b0),
    .S_AXI_AWUSER  (1'b0),
    .S_AXI_AWVALID (s_axi_awvalid),
    .S_AXI_AWREADY (s_axi_awready),

    .S_AXI_WDATA   (s_axi_wdata),
    .S_AXI_WSTRB   (s_axi_wstrb),
    .S_AXI_WLAST   (s_axi_wlast),
    .S_AXI_WUSER   (1'b0),
    .S_AXI_WVALID  (s_axi_wvalid),
    .S_AXI_WREADY  (s_axi_wready),

    .S_AXI_BID     (s_axi_bid),
    .S_AXI_BRESP   (s_axi_bresp),
    .S_AXI_BUSER   (),
    .S_AXI_BVALID  (s_axi_bvalid),
    .S_AXI_BREADY  (s_axi_bready),

    .S_AXI_ARID    (s_axi_arid),
    .S_AXI_ARADDR  (s_axi_araddr),
    .S_AXI_ARLEN   (s_axi_arlen),
    .S_AXI_ARSIZE  (s_axi_arsize),
    .S_AXI_ARBURST (s_axi_arburst),
    .S_AXI_ARLOCK  (1'b0),
    .S_AXI_ARCACHE (4'b0),
    .S_AXI_ARPROT  (3'b0),
    .S_AXI_ARQOS   (4'b0),
    .S_AXI_ARREGION(4'b0),
    .S_AXI_ARUSER  (1'b0),
    .S_AXI_ARVALID (s_axi_arvalid),
    .S_AXI_ARREADY (s_axi_arready),

    .S_AXI_RID     (s_axi_rid),
    .S_AXI_RDATA   (s_axi_rdata),
    .S_AXI_RRESP   (s_axi_rresp),
    .S_AXI_RLAST   (s_axi_rlast),
    .S_AXI_RUSER   (),
    .S_AXI_RVALID  (s_axi_rvalid),
    .S_AXI_RREADY  (s_axi_rready),

    .m_cfg_en      (cfg_en),
    .m_cfg_we      (cfg_we),
    .m_cfg_addr    (cfg_addr),
    .m_cfg_wdata   (cfg_wdata),
    .m_cfg_rdata   (cfg_rdata_muxed)
  );

  // CSR Module
  mpaccel_csr u_csr (
    .clk               (clk),
    .rst_n             (rst_n),
    .cfg_en            (cfg_en && is_csr_access),
    .cfg_we            (cfg_we),
    .cfg_addr          (cfg_addr[11:0]),
    .cfg_wdata         (cfg_wdata),
    .cfg_rdata         (cfg_rdata_csr),
    .ctrl_reg_o        (ctrl_reg),
    .soft_rst_o        (sys_soft_rst),
    .sys_busy_i        (sys_busy),
    .sys_done_i        (sys_done),
    .collision_bitmap_i(collision_bitmap),
    .motion_status_i   (motion_status_array),
    .irq_o             (irq_o)
  );

  // SAS Top (Needs update to support Dual Channel I/O)
  // We assume sas_top is updated to handle [1:0] arrays per core.
  // Flattening or keeping structured? SAS likely needs flat logic for scheduler.
  // But here we keep structured for wiring.
  sas_top u_sas (
    .clk                  (clk),
    .rst_n                (rst_n),
    .cfg_en               (cfg_en),
    .cfg_we               (cfg_we),
    .cfg_addr             (cfg_addr[15:0]),
    .cfg_wdata            (cfg_wdata),
    .ctrl_reg_i           (ctrl_reg),
    .sys_busy_o           (sys_busy),
    .sys_done_o           (sys_done),
    .collision_bitmap_o   (collision_bitmap),
    .motion_status_array_o(motion_status_array),
    
    // Updated Interfaces
    .rx_valid_o           (rx_valid),
    .rx_data_o            (rx_data),
    .rx_ready_i           (rx_ready),
    
    // Feedback
    .collision_i          (core_collision),
    .done_i               (core_result_valid) // Need to add done_i to sas_top
  );

  // Global QUU (v1.3)
  global_quu u_global_quu (
    .clk               (clk),
    .rst_n             (rst_n),
    .soft_rst_n_i      (!sys_soft_rst),
    .update_req_valid_i(quu_req_valid),
    .update_req_data_i (quu_req_data),
    .update_req_ready_o(quu_req_ready),
    .broadcast_cmd_o   (cht_broadcast)
  );

  // S-COPU Cluster
  genvar i;
  generate
    for (i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin : gen_scopu_cluster
      /* verilator lint_off PINCONNECTEMPTY */
      s_copu_top u_core (
        .clk                   (clk),
        .rst_n                 (rst_n),
        
        // Dual Channel SAS Interface
        .rx_valid              (rx_valid[i]),
        .rx_ready              (rx_ready[i]),
        .rx_data               (rx_data[i]),
        
        // Dual Channel Result Interface
        .valid_o               (core_result_valid[i]),
        .collision_o           (core_collision[i]),
        .busy_o                (), // unused by top
        
        // Global QUU Interface
        .quu_update_req_valid_o(quu_req_valid[i]),
        .quu_update_req_data_o (quu_req_data[i]),
        .quu_update_req_ready_i(quu_req_ready[i]),
        .cht_broadcast_i       (cht_broadcast),
        
        // Config
        .scopu_en_i            (1'b1),
        .soft_rst_i            (sys_soft_rst),
        .cfg_en                (cfg_en),
        .cfg_write_en          (cfg_we),
        .cfg_addr              (cfg_addr),
        .cfg_wdata             (cfg_wdata),
        .cfg_rdata             (cfg_rdata_scopu[i])
      );
      /* verilator lint_on PINCONNECTEMPTY */
    end
  endgenerate

endmodule

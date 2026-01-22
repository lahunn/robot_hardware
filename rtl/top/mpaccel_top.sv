// Implementation Stage: SAS Functional
// =============================================================================
// File: mpaccel_top.sv
// Description: Motion Planning Accelerator Top Level
//   - Instantiates SAS (Scheduler)
//   - Instantiates 4x S-COPU (Processing Cluster)
//   - Handles AXI Interconnect and Signal Routing
// =============================================================================

`timescale 1ns / 1ps

module mpaccel_top
  import sas_pkg::*, scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // AXI4-Lite Slave Interface (Global 64KB)
  // -------------------------------------------------------------------------
  input  logic [15:0] s_axi_awaddr,
  input  logic        s_axi_awvalid,
  output logic        s_axi_awready,

  input  logic [31:0] s_axi_wdata,
  input  logic [ 3:0] s_axi_wstrb,
  input  logic        s_axi_wvalid,
  output logic        s_axi_wready,

  output logic [1:0] s_axi_bresp,
  output logic       s_axi_bvalid,
  input  logic       s_axi_bready,

  input  logic [15:0] s_axi_araddr,
  input  logic        s_axi_arvalid,
  output logic        s_axi_arready,

  output logic [31:0] s_axi_rdata,
  output logic [ 1:0] s_axi_rresp,
  output logic        s_axi_rvalid,
  input  logic        s_axi_rready,

  // -------------------------------------------------------------------------
  // Interrupt
  // -------------------------------------------------------------------------
  output logic irq_o
);

  // -------------------------------------------------------------------------
  // Internal Bus Signals
  // -------------------------------------------------------------------------

  // Unified Generic Config Bus
  logic         cfg_en;
  logic         cfg_we;
  logic [31:0]  cfg_addr;
  logic [31:0]  cfg_wdata; // Broadcast Write Data
  
  // Read Data Return
  logic [31:0]  cfg_rdata_csr;
  // logic [31:0]  cfg_rdata_sas; // Removed: SRAM is write-only in current SAS impl
  logic [31:0]  cfg_rdata_scopu [SAS_NUM_PHYSICAL_CORES]; // Array from cores
  logic [31:0]  cfg_rdata_muxed;

  // SAS <-> S-COPU Connections
  logic                 rx_valid        [SAS_NUM_PHYSICAL_CORES];
  joint_angles_t        rx_data         [SAS_NUM_PHYSICAL_CORES];
  logic                 rx_ready        [SAS_NUM_PHYSICAL_CORES];

  // Control / Status
  sas_ctrl_reg_t        ctrl_reg;
  logic                 sys_soft_rst;
  logic                 sys_busy;
  logic                 sys_done;
  logic [15:0]          collision_bitmap;
  logic [31:0]          motion_status_array;
  
  logic                 core_valid      [SAS_NUM_PHYSICAL_CORES];
  logic                 core_collision  [SAS_NUM_PHYSICAL_CORES];
  logic                 core_busy       [SAS_NUM_PHYSICAL_CORES];

  // -------------------------------------------------------------------------
  // 1. AXI Wrapper Instance
  // -------------------------------------------------------------------------
  mpaccel_axi_wrapper u_axi_wrapper (
    .clk  (clk),
    .rst_n(rst_n),

    // External AXI
    .s_axi_awaddr (s_axi_awaddr),
    .s_axi_awvalid(s_axi_awvalid),
    .s_axi_awready(s_axi_awready),
    .s_axi_wdata  (s_axi_wdata),
    .s_axi_wstrb  (s_axi_wstrb),
    .s_axi_wvalid (s_axi_wvalid),
    .s_axi_wready (s_axi_wready),
    .s_axi_bresp  (s_axi_bresp),
    .s_axi_bvalid (s_axi_bvalid),
    .s_axi_bready (s_axi_bready),
    .s_axi_araddr (s_axi_araddr),
    .s_axi_arvalid(s_axi_arvalid),
    .s_axi_arready(s_axi_arready),
    .s_axi_rdata  (s_axi_rdata),
    .s_axi_rresp  (s_axi_rresp),
    .s_axi_rvalid (s_axi_rvalid),
    .s_axi_rready (s_axi_rready),

    // Internal Unified Generic Bus
    .m_cfg_en   (cfg_en),
    .m_cfg_we   (cfg_we),
    .m_cfg_addr (cfg_addr),
    .m_cfg_wdata(cfg_wdata),
    .m_cfg_rdata(cfg_rdata_muxed)
  );

  // -------------------------------------------------------------------------
  // Memory Map Mux for Read Data
  // -------------------------------------------------------------------------
  // CSR: 0x0000 - 0x0FFF
  // SAS SRAM: 0x4000 - 0x41FF (Write Only)
  // S-COPU: 0x1000...
  
  logic is_csr_access;
  assign is_csr_access = (cfg_addr[15:12] == 4'h0);
  
  // Mux Read Data
  always_comb begin
    // Default 0 to prevent latch if no match
    cfg_rdata_muxed = 32'd0;
    if (is_csr_access) begin
        cfg_rdata_muxed = cfg_rdata_csr;
    end else begin
        // For now only Core 0 is readable for config? or mapped?
        // Assuming single S_COPU read interface for now or mirror
        cfg_rdata_muxed = cfg_rdata_scopu[0]; 
    end
  end

  // -------------------------------------------------------------------------
  // 2. CSR Instance (Moved from SAS)
  // -------------------------------------------------------------------------
  mpaccel_csr u_csr (
    .clk               (clk),
    .rst_n             (rst_n),
    
    // Generic Bus
    // Important: Provide correct enable signal based on address map
    .cfg_en            (cfg_en && is_csr_access), 
    .cfg_we            (cfg_we),
    .cfg_addr          (cfg_addr[11:0]),
    .cfg_wdata         (cfg_wdata),
    .cfg_rdata         (cfg_rdata_csr),
    
    // Control / Status
    .ctrl_reg_o        (ctrl_reg),
    .soft_rst_o        (sys_soft_rst),
    .sys_busy_i        (sys_busy),
    .sys_done_i        (sys_done),
    .collision_bitmap_i(collision_bitmap),
    .motion_status_i   (motion_status_array),
    .irq_o             (irq_o)
  );
  
  // -------------------------------------------------------------------------
  // 3. SAS Instance
  // -------------------------------------------------------------------------
  sas_top u_sas (
    .clk  (clk),
    .rst_n(rst_n),

    // Unified Generic Bus connection
    .cfg_en   (cfg_en),
    .cfg_we   (cfg_we),
    .cfg_addr (cfg_addr[15:0]), // SAS only uses lower 16 bits
    .cfg_wdata(cfg_wdata),
    // .cfg_rdata(cfg_rdata_sas), // Removed

    // Control Links
    .ctrl_reg_i            (ctrl_reg),
    .sys_busy_o            (sys_busy),
    .sys_done_o            (sys_done),
    .collision_bitmap_o    (collision_bitmap),
    .motion_status_array_o (motion_status_array),

    // Parallel Link
    .rx_valid_o (rx_valid),
    .rx_data_o  (rx_data),        // sas_pkg::joint_angles_t
    .rx_ready_i (rx_ready),
    .collision_i(core_collision)
  );

  // -------------------------------------------------------------------------
  // 4. S-COPU Cluster Instances (Use Generic Bus from Adapter)
  // -------------------------------------------------------------------------
  genvar i;
  generate
    for (i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin : gen_scopu_cluster

      s_copu_top u_core (
        .clk  (clk),
        .rst_n(rst_n),

        .rx_valid(rx_valid[i]),
        .rx_ready(rx_ready[i]),
        .rx_data (rx_data[i]),

        .valid_o    (core_valid[i]),
        .collision_o(core_collision[i]),
        .busy_o     (core_busy[i]),       // Ignored for now by SAS?

        .scopu_en_i(1'b1),         // Always enabled
        .soft_rst_i(sys_soft_rst),

        // Broadcast Configuration
        .cfg_en      (cfg_en),
        .cfg_write_en(cfg_we),
        .cfg_addr    (cfg_addr),
        .cfg_wdata   (cfg_wdata),
        .cfg_rdata   (cfg_rdata_scopu[i])
      );
    end
  endgenerate

endmodule

// Implementation Stage: Full System Wrapper
// =============================================================================
// File: s_copu_axi_wrapper.sv
// Description: AXI4-Lite Slave Wrapper for S-COPU System.
//              Instantiates s_copu_top and maps internal interfaces to AXI space.
// Address Map:
//   0x0000 - 0x0FFF: Global CSR
//   0x1000 - 0x1FFF: SGU Config (Link/Sphere Params)
//   0x2000 - 0x2FFF: DEM Config (Octree Data)
//   0x3000 - 0x3FFF: CHT Config (Predictor Maintenance)
//   0x4000 - 0x400F: Pose Input Buffer (112-bit, write sequentially)
//   0x4010         : Final Result Register (Read-only)
// =============================================================================

`timescale 1ns / 1ps

module s_copu_axi_wrapper
  import scopu_pkg::*;
(
  input  logic        clk,
  input  logic        rst_n,
  input  logic [31:0] s_axi_awaddr,
  input  logic        s_axi_awvalid,
  output logic        s_axi_awready,
  input  logic [31:0] s_axi_wdata,
  input  logic [ 3:0] s_axi_wstrb,
  input  logic        s_axi_wvalid,
  output logic        s_axi_wready,
  output logic [ 1:0] s_axi_bresp,
  output logic        s_axi_bvalid,
  input  logic        s_axi_bready,
  input  logic [31:0] s_axi_araddr,
  input  logic        s_axi_arvalid,
  output logic        s_axi_arready,
  output logic [31:0] s_axi_rdata,
  output logic [ 1:0] s_axi_rresp,
  output logic        s_axi_rvalid,
  input  logic        s_axi_rready,
  output logic        irq_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // Configuration Bus
  logic                       cfg_we;
  logic          [31:0]       cfg_addr;
  logic          [31:0]       cfg_wdata;
  logic          [31:0]       cfg_rdata;

  // Pose Input Buffering
  logic          [ 3:0][31:0] pose_buf;
  logic          [ 1:0]       pose_ptr;
  logic                       pose_trigger;

  // Rx Interface (Pose Input Stream)
  logic                       rx_valid;
  logic                       rx_ready;
  joint_angles_t              rx_data;
  logic          [ 7:0]       rx_user;

  // Tx Interface (Result Output Stream)
  logic                       tx_valid;
  logic                       tx_ready;
  result_t                    tx_data;
  logic          [ 7:0]       tx_user;

  // AXI Write Path
  logic                       aw_en;

  assign s_axi_rresp = 2'b00;  // OKAY response for all reads
  // =========================================================================
  // Pose Input Buffering Logic
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pose_buf     <= '0;
      pose_ptr     <= '0;
      pose_trigger <= 1'b0;
    end else begin
      pose_trigger <= 1'b0;
      if (cfg_we && (cfg_addr[15:4] == 12'h400)) begin
        pose_buf[cfg_addr[3:2]] <= cfg_wdata;
        if (cfg_addr[3:2] == 2'd3) begin
          pose_trigger <= 1'b1;
        end
      end
    end
  end

  // =========================================================================
  // Pose Data Extraction from Buffer
  // =========================================================================
  assign rx_data.angles[0] = pose_buf[0][31:16];
  assign rx_data.angles[1] = pose_buf[0][15:0];
  assign rx_data.angles[2] = pose_buf[1][31:16];
  assign rx_data.angles[3] = pose_buf[1][15:0];
  assign rx_data.angles[4] = pose_buf[2][31:16];
  assign rx_data.angles[5] = pose_buf[2][15:0];
  assign rx_data.angles[6] = pose_buf[3][31:16];
  assign rx_valid          = pose_trigger;
  assign rx_user           = 8'h0;
  assign tx_ready          = 1'b1;
  assign s_axi_bresp       = 2'b00;

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================
  s_copu_top u_top (
    .clk         (clk),
    .rst_n       (rst_n),
    .rx_valid    (rx_valid),
    .rx_ready    (rx_ready),
    .rx_data     (rx_data),
    .rx_user     (rx_user),
    .tx_valid    (tx_valid),
    .tx_ready    (tx_ready),
    .tx_data     (tx_data),
    .tx_user     (tx_user),
    .irq_o       (irq_o),
    .cfg_write_en(cfg_we),
    .cfg_addr    (cfg_addr),
    .cfg_wdata   (cfg_wdata),
    .cfg_rdata   (cfg_rdata)
  );

  // =========================================================================
  // Sequential Logic: AXI Write Path
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s_axi_awready <= 1'b0;
      s_axi_wready  <= 1'b0;
      s_axi_bvalid  <= 1'b0;
      aw_en         <= 1'b1;
      cfg_we        <= 1'b0;
      cfg_wdata     <= '0;
    end else begin
      cfg_we <= 1'b0;
      if (~s_axi_awready && s_axi_awvalid && s_axi_wvalid && aw_en) begin
        if (s_axi_awaddr[15:0] == 16'h400C) begin
          if (rx_ready) begin
            s_axi_awready <= 1'b1;
            s_axi_wready  <= 1'b1;
            aw_en         <= 1'b0;
            cfg_we        <= 1'b1;
            cfg_wdata     <= s_axi_wdata;
          end
        end else begin
          s_axi_awready <= 1'b1;
          s_axi_wready  <= 1'b1;
          aw_en         <= 1'b0;
          cfg_we        <= 1'b1;
          cfg_wdata     <= s_axi_wdata;
        end
      end else begin
        s_axi_awready <= 1'b0;
        s_axi_wready  <= 1'b0;
        if (s_axi_bready && s_axi_bvalid) aw_en <= 1'b1;
      end

      if (s_axi_awready && s_axi_wready && ~s_axi_bvalid) begin
        s_axi_bvalid <= 1'b1;
      end else if (s_axi_bready && s_axi_bvalid) begin
        s_axi_bvalid <= 1'b0;
      end
    end
  end

  // =========================================================================
  // Sequential Logic: AXI Read Address Path
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s_axi_arready <= 1'b0;
    end else begin
      if (~s_axi_arready && s_axi_arvalid) begin
        s_axi_arready <= 1'b1;
      end else begin
        s_axi_arready <= 1'b0;
      end
    end
  end

  // =========================================================================
  // Sequential Logic: AXI Read Data Path
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s_axi_rvalid <= 1'b0;
      s_axi_rdata  <= '0;
    end else begin
      if (s_axi_arready && ~s_axi_rvalid) begin
        s_axi_rvalid <= 1'b1;
        if (s_axi_araddr[15:0] == 16'h4010) s_axi_rdata <= {31'd0, tx_data.collision};
        else s_axi_rdata <= cfg_rdata;
      end else if (s_axi_rvalid && s_axi_rready) begin
        s_axi_rvalid <= 1'b0;
      end
    end
  end


  // =========================================================================
  // Sequential Logic: Address Capture
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cfg_addr <= '0;
    end else begin
      if (~s_axi_arready && s_axi_arvalid) begin
        cfg_addr <= s_axi_araddr;
      end else if (~s_axi_awready && s_axi_awvalid && s_axi_wvalid && aw_en) begin
        cfg_addr <= s_axi_awaddr;
      end
    end
  end

endmodule

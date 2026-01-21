// Implementation Stage: Functional
// =============================================================================
// File: sas_top.sv
// Description: Spatially Aware Scheduler (SAS) for MPAccel.
//              Handles multi-motion task scheduling and AXI4-Lite interface.
// =============================================================================

`timescale 1ns / 1ps

module sas_top 
  import scopu_pkg::*;
#(
  parameter int NUM_SCOPU_CORES = 4
)(
  input  logic        clk,
  input  logic        rst_n,

  // AXI4-Lite Slave Interface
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

  // S-COPU Array Interface
  output logic [NUM_SCOPU_CORES-1:0] rx_valid_o,
  output joint_angles_t              rx_data_o,
  input  logic [NUM_SCOPU_CORES-1:0] rx_ready_i,

  output logic                       soft_rst_o,
  output logic [NUM_SCOPU_CORES-1:0] scopu_en_o,

  input  logic [NUM_SCOPU_CORES-1:0] busy_i,
  input  logic [NUM_SCOPU_CORES-1:0] valid_i,
  input  logic [NUM_SCOPU_CORES-1:0] collision_i,

  output logic                       irq_o
);

  // =========================================================================
  // Register Definitions
  // =========================================================================
  // 0x00: REG_CTRL (RW)
  // 0x04: REG_STATUS (RO)
  // 0x08: REG_COLLISION_BITMAP (RO)
  // 0x0C: REG_MOTION_STATUS (RO)
  // 0x4000 - 0x41FF: Metadata SRAM (Internal implementation later)

  logic [31:0] reg_ctrl;
  logic [31:0] reg_status;
  logic [15:0] reg_collision_bitmap;
  logic [31:0] reg_motion_status;

  // AXI Write Logic
  logic aw_ready, w_ready, b_valid;
  logic [31:0] aw_addr;

  assign s_axi_awready = aw_ready;
  assign s_axi_wready  = w_ready;
  assign s_axi_bvalid  = b_valid;
  assign s_axi_bresp   = 2'b00; // OKAY

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      aw_ready <= 1'b0;
      w_ready  <= 1'b0;
      b_valid  <= 1'b0;
      aw_addr  <= '0;
      reg_ctrl <= '0;
    end else begin
      // Write Address Handshake
      if (~aw_ready && s_axi_awvalid && s_axi_wvalid) begin
        aw_ready <= 1'b1;
        aw_addr  <= s_axi_awaddr;
      end else begin
        aw_ready <= 1'b0;
      end

      // Write Data Handshake
      if (~w_ready && s_axi_wvalid && s_axi_awvalid) begin
        w_ready <= 1'b1;
      end else begin
        w_ready <= 1'b0;
      end

      // Register Write
      if (aw_ready && w_ready) begin
        case (aw_addr[15:0])
          16'h0000: reg_ctrl <= s_axi_wdata;
          // Add other writable registers here
          default: ;
        endcase
      end

      // Write Response
      if (aw_ready && w_ready && ~b_valid) begin
        b_valid <= 1'b1;
      end else if (s_axi_bready && b_valid) begin
        b_valid <= 1'b0;
      end
    end
  end

  // AXI Read Logic
  logic ar_ready, r_valid;
  logic [31:0] ar_addr;
  logic [31:0] r_data;

  assign s_axi_arready = ar_ready;
  assign s_axi_rvalid  = r_valid;
  assign s_axi_rdata   = r_data;
  assign s_axi_rresp   = 2'b00; // OKAY

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ar_ready <= 1'b0;
      r_valid  <= 1'b0;
      ar_addr  <= '0;
      r_data   <= '0;
    end else begin
      // Read Address Handshake
      if (~ar_ready && s_axi_arvalid) begin
        ar_ready <= 1'b1;
        ar_addr  <= s_axi_araddr;
      end else begin
        ar_ready <= 1'b0;
      end

      // Read Data
      if (ar_ready && ~r_valid) begin
        r_valid <= 1'b1;
        case (ar_addr[15:0])
          16'h0000: r_data <= reg_ctrl;
          16'h0004: r_data <= reg_status;
          16'h0008: r_data <= {16'h0, reg_collision_bitmap};
          16'h000C: r_data <= reg_motion_status;
          default:  r_data <= 32'hDEADBEEF;
        endcase
      end else if (r_valid && s_axi_rready) begin
        r_valid <= 1'b0;
      end
    end
  end

  // Placeholder for internal logic
  assign reg_status = {29'h0, 1'b0, 1'b0, 1'b0}; // TODO: busy, done, irq
  assign reg_motion_status = 32'h0; // TODO: motion state
  assign irq_o = 1'b0;
  
  assign rx_valid_o = '0;
  assign rx_data_o = '0;
  assign soft_rst_o = reg_ctrl[31];
  assign scopu_en_o = {NUM_SCOPU_CORES{1'b1}};

endmodule

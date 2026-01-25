// Implementation Stage: SAS Functional
// =============================================================================
// File: mpaccel_csr.sv (Formerly sas_csr.sv)
// Description: Motion Planning Accelerator Control & Status Registers
// Address Map:
//   0x00: REG_CTRL
//   0x04: REG_STATUS
//   0x08: REG_COLLISION_BITMAP
//   0x0C: REG_MOTION_STATUS
// =============================================================================

`timescale 1ns / 1ps

module mpaccel_csr
  import sas_pkg::*, scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // Generic Configuration Bus (Slave)
  // -------------------------------------------------------------------------
  input  logic        cfg_en,
  input  logic        cfg_we,
  input  logic [11:0] cfg_addr,
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata,

  // -------------------------------------------------------------------------
  // Internal Interface
  // -------------------------------------------------------------------------
  output sas_ctrl_reg_t ctrl_reg_o,
  output logic          soft_rst_o,

  // Status Inputs
  input logic        sys_busy_i,
  input logic        sys_done_i,
  input logic [15:0] collision_bitmap_i,
  input logic [31:0] motion_status_i,

  // Interrupt
  output logic irq_o
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
  sas_ctrl_reg_t   reg_ctrl;
  sas_status_reg_t reg_status;

  // =========================================================================
  // Register Read Logic
  // =========================================================================
  always_comb begin
    cfg_rdata = 32'd0;
    case (cfg_addr[11:0])
      CSR_OFFSET_CTRL:          cfg_rdata = reg_ctrl;
      CSR_OFFSET_STATUS:        cfg_rdata = reg_status;
      CSR_OFFSET_COLL_BITMAP:   cfg_rdata = {16'b0, collision_bitmap_i};
      CSR_OFFSET_MOTION_STATUS: cfg_rdata = motion_status_i;
      default:                  cfg_rdata = 32'd0;
    endcase
  end

  // =========================================================================
  // Register Write Logic (reg_ctrl)
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      reg_ctrl           <= '0;
      reg_ctrl.step_size <= 5'd1;
    end else begin
      // Self-clearing start bit
      if (reg_ctrl.start) begin
        reg_ctrl.start <= 1'b0;
      end
      // Self-clearing soft reset
      if (reg_ctrl.soft_rst) begin
        reg_ctrl.soft_rst <= 1'b0;
      end

      if (cfg_en && cfg_we) begin
        if (cfg_addr[11:0] == CSR_OFFSET_CTRL) begin
          reg_ctrl <= cfg_wdata;
        end
      end
    end
  end

  // =========================================================================
  // Status Update & Interrupt Logic
  // =========================================================================

  // --- reg_status ---
  always_comb begin
    reg_status            = '0;
    reg_status.busy       = sys_busy_i;
    reg_status.done       = sys_done_i;
    reg_status.irq_active = irq_o;
  end

  // --- irq_o ---
  always_comb begin
    irq_o = sys_done_i;
  end

  // --- ctrl_reg_o ---
  always_comb begin
    ctrl_reg_o = reg_ctrl;
  end

  // --- soft_rst_o ---
  always_comb begin
    soft_rst_o = reg_ctrl.soft_rst;
  end

endmodule

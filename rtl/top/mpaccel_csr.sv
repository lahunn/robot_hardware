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

  logic [31:0] cycle_count;
  logic        counting;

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
      CSR_OFFSET_CYCLE_COUNT:   cfg_rdata = cycle_count;
      default:                  cfg_rdata = 32'd0;
    endcase
  end

  // =========================================================================
  // Register Write Logic (reg_ctrl)
  // =========================================================================
  
  sas_ctrl_reg_t next_ctrl;

  always_comb begin
    next_ctrl = reg_ctrl;

    // 1. Self-clearing start bit, soft reset & irq_clear
    if (reg_ctrl.start)     next_ctrl.start     = 1'b0;
    if (reg_ctrl.soft_rst)  next_ctrl.soft_rst  = 1'b0;
    if (reg_ctrl.irq_clear) next_ctrl.irq_clear = 1'b0;
    if (reg_ctrl.cnt_clear) next_ctrl.cnt_clear = 1'b0;

    // 2. Host Write Override
    if (cfg_en && cfg_we && (cfg_addr[11:0] == CSR_OFFSET_CTRL)) begin
      next_ctrl = sas_ctrl_reg_t'(cfg_wdata);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      reg_ctrl <= '{
        step_size: 5'd1,
        default  : '0
      };
    end else begin
      reg_ctrl <= next_ctrl;
    end
  end

  // =========================================================================
  // Status Update & Interrupt Logic
  // =========================================================================

  // --- reg_status ---
  always_comb begin
    reg_status = '{
      busy      : sys_busy_i,
      done      : sys_done_i,
      irq_active: irq_o,
      _rsvd     : '0
    };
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

  // =========================================================================
  // Hardware Cycle Counter Logic
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      cycle_count <= 32'd0;
      counting    <= 1'b0;
    end else begin
      if (reg_ctrl.cnt_clear || reg_ctrl.soft_rst) begin
        cycle_count <= 32'd0;
        counting    <= 1'b0;
      end else if (reg_ctrl.start) begin
        cycle_count <= 32'd0;
        counting    <= 1'b1;
      end else if (sys_done_i) begin
        counting    <= 1'b0;
      end else if (counting) begin
        cycle_count <= cycle_count + 32'd1;
      end
    end
  end

endmodule

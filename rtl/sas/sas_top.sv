// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_top.sv
// Description: SAS Top Level Wrapper
// =============================================================================

`timescale 1ns / 1ps

module sas_top
  import sas_pkg::*, scopu_pkg::*;  // Import scopu_pkg for joint_angles_t
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // Generic Configuration Bus Interface
  // Handles 0x4000-0x41FF (Metadata SRAM)
  // CSR (0x0000) is now handled at mpaccel_top level
  // -------------------------------------------------------------------------
  input logic        cfg_en,
  input logic        cfg_we,
  input logic [15:0] cfg_addr,
  input logic [31:0] cfg_wdata,
  // output logic [31:0]    cfg_rdata, // SRAM is Write Only from Host, so no Read Data return needed here

  // -------------------------------------------------------------------------
  // Global Control & Status (from/to mpaccel_csr)
  // -------------------------------------------------------------------------
  input  sas_ctrl_reg_t        ctrl_reg_i,
  output logic                 sys_busy_o,
  output logic                 sys_done_o,
  output logic          [15:0] collision_bitmap_o,
  output logic          [31:0] motion_status_array_o,

  // -------------------------------------------------------------------------
  // S-COPU Array Interface (Parallel)
  // -------------------------------------------------------------------------
  output logic          rx_valid_o[SAS_NUM_PHYSICAL_CORES],
  output joint_angles_t rx_data_o [SAS_NUM_PHYSICAL_CORES],
  input  logic          rx_ready_i[SAS_NUM_PHYSICAL_CORES],

  input logic collision_i[SAS_NUM_PHYSICAL_CORES]

  // -------------------------------------------------------------------------
  // System Outputs
  // -------------------------------------------------------------------------
  // output logic           soft_rst_o, // Moved to CSR
  // output logic           irq_o       // Moved to CSR
);

  // -------------------------------------------------------------------------
  // Internal Signals
  // -------------------------------------------------------------------------
  // sas_ctrl_reg_t      ctrl_reg; // Now input
  // logic               sys_busy; // Now output
  // logic               sys_done; // Now output
  // logic [15:0]        collision_bitmap; // Now output
  // logic [31:0]        motion_status_array; // Now output

  // RAM Interface
  logic               [      SAS_MOTION_IDX_W-1:0] ram_read_addr;
  sas_motion_config_t                              ram_read_data;

  // Channel Control
  logic               [SAS_NUM_PHYSICAL_CORES-1:0] ch_start;
  sas_motion_config_t                              ch_config_bc;  // Broadcast config
  logic               [SAS_NUM_PHYSICAL_CORES-1:0] ch_busy;
  logic               [SAS_NUM_PHYSICAL_CORES-1:0] ch_done;
  sas_channel_ctx_t                                ch_ctx                            [SAS_NUM_PHYSICAL_CORES];

  logic               [SAS_NUM_PHYSICAL_CORES-1:0] core_collision_vec;

  // Pack array inputs to vector
  always_comb begin
    for (int i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin
      core_collision_vec[i] = collision_i[i];
    end
  end

  // -------------------------------------------------------------------------
  // Address Decoding
  // -------------------------------------------------------------------------
  // Only selecting RAM (0x4000)
  logic ram_en;

  // assign sel_ram = cfg_addr[14]; 
  assign ram_en = cfg_en && (cfg_addr[15:12] == 4'h4);

  // -------------------------------------------------------------------------
  // Module Instantiation: Metadata SRAM
  // -------------------------------------------------------------------------
  sas_metadata_sram u_sram (
    .clk  (clk),
    .rst_n(rst_n),

    // Generic Bus
    .cfg_en   (ram_en),
    .cfg_we   (cfg_we),
    .cfg_addr (cfg_addr[11:0]),
    .cfg_wdata(cfg_wdata),

    // Port B: Internal Read Interface
    .read_addr_i(ram_read_addr),
    .read_data_o(ram_read_data)
  );
  // Module Instantiation: Scheduler
  // -------------------------------------------------------------------------
  sas_scheduler u_scheduler (
    .clk                  (clk),
    .rst_n                (rst_n),
    .ctrl_reg_i           (ctrl_reg_i),
    .sys_busy_o           (sys_busy_o),
    .sys_done_o           (sys_done_o),
    .collision_bitmap_o   (collision_bitmap_o),
    .motion_status_array_o(motion_status_array_o),

    .mem_addr_o(ram_read_addr),
    .mem_data_i(ram_read_data),

    .channel_busy_i  (ch_busy),
    .channel_done_i  (ch_done),
    .channel_start_o (ch_start),
    .channel_config_o(ch_config_bc),
    .channel_ctx_i   (ch_ctx),

    .core_collision_i(core_collision_vec)
  );

  // -------------------------------------------------------------------------
  // Module Instantiation: Channels (x4)
  // -------------------------------------------------------------------------
  genvar i;
  generate
    for (i = 0; i < SAS_NUM_PHYSICAL_CORES; i++) begin : gen_channels
      sas_interpolator_channel u_channel (
        .clk       (clk),
        .rst_n     (rst_n),
        .soft_rst_i(ctrl_reg_i.soft_rst),

        .start_i (ch_start[i]),
        .config_i(ch_config_bc), // Broadcast logic, latched by start signal

        .busy_o(ch_busy[i]),
        .done_o(ch_done[i]),

        .core_ready_i(rx_ready_i[i]),
        .core_valid_o(rx_valid_o[i]),
        .core_data_o (rx_data_o[i])
      );

      // Wire internal context for scheduler visibility
      assign ch_ctx[i] = u_channel.ctx;
    end
  endgenerate

endmodule

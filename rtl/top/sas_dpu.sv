// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_dpu.sv
// Description: SAS Data Processing Unit. Manages motion metadata and pose buffer.
// =============================================================================

`timescale 1ns / 1ps

module sas_dpu
  import scopu_pkg::*, sas_pkg::*;
(
  input  logic              clk,
  input  logic              rst_n,

  // Configuration Interface (mapped to 0x5000 range)
  input  logic              cfg_we,
  input  logic [15:0]       cfg_addr,
  input  logic [31:0]       cfg_wdata,
  output logic [31:0]       cfg_rdata,

  // Input Pose Stream (from Host)
  input  logic              rx_valid,
  output logic              rx_ready,
  input  joint_angles_t     rx_data,

  // To Query Generator
  output sas_motion_meta_t [SAS_GROUP_SIZE-1:0] motion_meta_o,
  output logic [SAS_GROUP_SIZE-1:0]             motion_valid_o,
  output logic                                  batch_start_o,

  // From Query Generator / SGU
  input  logic [SAS_POSE_IDX_W-1:0]             pose_rd_idx_i,
  output joint_angles_t                         pose_rd_data_o
);

  // =========================================================================
  // Internal Registers
  // =========================================================================
  sas_motion_meta_t [SAS_GROUP_SIZE-1:0] motion_meta_reg;
  logic [SAS_GROUP_SIZE-1:0]             motion_valid_reg;
  
  logic [SAS_POSE_IDX_W-1:0]             wr_ptr;
  
  // =========================================================================
  // Pose Buffer SRAM (1024 x 112 bits)
  // =========================================================================
  sram_sdp #(
    .DATA_WIDTH($bits(joint_angles_t)),
    .DEPTH(SAS_MAX_POSES)
  ) u_pose_buffer (
    .clk(clk),
    .we_n(!rx_valid),
    .waddr(wr_ptr),
    .din(rx_data),
    .re_n(1'b0), // Always enabled for simplicity or gated by Query Gen
    .raddr(pose_rd_idx_i),
    .dout(pose_rd_data_o)
  );

  // =========================================================================
  // Configuration Logic
  // =========================================================================
  // 0x5000 - 0x503F: Metadata (16 motions * 4 bytes per motion)
  // 0x5040         : Command Register (Write 1 to start batch)
  // 0x5044         : Reset Pointers
  
  // Make batch_start_o a combinational pulse for faster/more robust triggering
  assign batch_start_o = cfg_we && (cfg_addr[15:0] == 16'h5040) && cfg_wdata[0];

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      motion_meta_reg  <= '0;
      motion_valid_reg <= '0;
      wr_ptr           <= '0;
    end else begin
      if (cfg_we) begin
        // synthesis translate_off
        if (cfg_addr[15:12] == 4'h5) begin
          $display("T=%0t [DPU_CFG] Write Addr=%h Data=%h", $time, cfg_addr, cfg_wdata);
        end
        // synthesis translate_on

        case (cfg_addr[15:0])
          16'h5040: begin
            // Handled by combinational logic
          end
          16'h5044: begin
            wr_ptr           <= '0;
            motion_valid_reg <= '0;
          end
          default: begin
            // Metadata writes: 0x5000 to 0x500F (aligned to 4 bytes)
            if (cfg_addr[15:4] == 12'h500) begin 
              motion_meta_reg[cfg_addr[3:2]] <= cfg_wdata;
              motion_valid_reg[cfg_addr[3:2]] <= 1'b1;
            end
          end
        endcase
      end
      
      // Automatic increment of write pointer for pose stream
      if (rx_valid) begin
        wr_ptr <= wr_ptr + 1'b1;
      end
    end
  end

  assign rx_ready       = 1'b1; 
  assign motion_meta_o  = motion_meta_reg;
  assign motion_valid_o = motion_valid_reg;

  // Readback logic
  always_comb begin
    cfg_rdata = 32'h0;
    if (cfg_addr[15:4] == 12'h500)
      cfg_rdata = motion_meta_reg[cfg_addr[3:2]];
    else if (cfg_addr[15:0] == 16'h5040)
      cfg_rdata = {31'd0, batch_start_o};
  end

endmodule

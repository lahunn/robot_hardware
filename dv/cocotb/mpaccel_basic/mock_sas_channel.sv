// Mock for the sas_interpolator_channel
// Just enough to satisfy sas_top instantiation and provide context for readout
`timescale 1ns / 1ps

module sas_interpolator_channel
  import sas_pkg::*, scopu_pkg::*;
(
  input  logic               clk,
  input  logic               rst_n,

  // Control
  input  logic               start_i,
  input  sas_motion_config_t config_i,
  output logic               busy_o,
  output logic               done_o,

  // S-COPU Interface
  // Mock uses signals names matching sas_top instantiation
  output logic               core_valid_o,
  input  logic               core_ready_i,
  output joint_angles_t      core_data_o,
  
  input  logic               scopu_done_i,
  input  logic               scopu_coll_i,

  // Context feedback
  output sas_channel_ctx_t   ctx_o,
  
  // Soft Reset
  input logic                soft_rst_i
);

    // Minimal Implementation
    // Just maintain an active/busy state to test control logic
    
    logic active;
    
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            active <= 0;
            busy_o <= 0;
            done_o <= 0;
        end else begin
            done_o <= 0; // Pulse
            
            if (active) begin
                // Just finish immediately next cycle for mock
                if (core_ready_i) begin
                    active <= 0;
                    done_o <= 1;
                    busy_o <= 0;
                end
            end else if (start_i) begin
                active <= 1;
                busy_o <= 1;
            end
        end
    end
    
    // Output assignment
    assign core_valid_o = active;
    assign core_data_o = '0;
    // assign read_addr_o = '0;
    
    // Internal context exposure (needed by top level readout)
    sas_channel_ctx_t ctx;
    assign ctx.active = active;
    assign ctx.logical_id = '0;
    assign ctx.current_idx = '0;
    assign ctx.target_count = '0;
    assign ctx.current_pose = '0;
    assign ctx.step_delta = '0;
    
    assign ctx_o = ctx;

endmodule
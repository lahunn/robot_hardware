// Implementation Stage: SAS Functional
// =============================================================================
// File: sas_query_gen.sv
// Description: SAS Query Generator. Implements MCSP scheduling logic.
//              Optimized for Strided Scan (Coarse then Interleaved Fine).
// =============================================================================

`timescale 1ns / 1ps

module sas_query_gen
  import scopu_pkg::*, sas_pkg::*;
(
  input  logic              clk,
  input  logic              rst_n,

  // Control / Metadata
  input  logic              batch_start_i,
  input  sas_motion_meta_t [SAS_GROUP_SIZE-1:0] motion_meta_i,
  input  logic [SAS_GROUP_SIZE-1:0]             motion_valid_i,
  
  // Feedback from Result Processor (1 = Stop this motion)
  input  logic [SAS_GROUP_SIZE-1:0]             motion_stop_i, 

  // Interface to DPU (Read Request)
  output logic [SAS_POSE_IDX_W-1:0]             pose_rd_idx_o,
  input  joint_angles_t                         pose_rd_data_i,

  // Interface to SGU (Stream Output)
  output logic              sgu_valid_o,
  input  logic              sgu_ready_i,
  output joint_angles_t     sgu_angles_o,
  output logic [7:0]        sgu_motion_id_o
);

  // =========================================================================
  // States
  // =========================================================================
  typedef enum logic [2:0] {
    IDLE,
    ANCHOR_START, // Send Start Poses (Idx 0)
    ANCHOR_END,   // Send End Poses (Idx Count-1)
    SCAN,         // Strided Scan (Coarse then Fine)
    DONE
  } state_t;

  state_t state;

  // Iterators
  logic [SAS_MOTION_IDX_W-1:0] m_cnt;      // Motion Counter (0 to M-1)
  logic [2:0]                  offset_cnt; // Offset within Step (0 to S-1)
  logic [5:0]                  base_cnt;   // Base Step (0, S, 2S...)
  
  // Pipeline Registers (Stage 1 -> Stage 2)
  logic        p1_valid;
  logic [7:0]  p1_motion_id;

  // =========================================================================
  // Next State Logic & Counters
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state      <= IDLE;
      m_cnt      <= '0;
      offset_cnt <= '0;
      base_cnt   <= '0;
    end else begin
      case (state)
        IDLE: begin
          m_cnt      <= '0;
          offset_cnt <= '0;
          base_cnt   <= '0;
          if (batch_start_i) state <= ANCHOR_START;
        end

        ANCHOR_START: begin
          if (!p1_valid || sgu_ready_i) begin
            if (m_cnt == SAS_GROUP_SIZE - 1) begin
              m_cnt <= '0;
              state <= ANCHOR_END;
            end else begin
              m_cnt <= m_cnt + 1'b1;
            end
          end
        end

        ANCHOR_END: begin
          if (!p1_valid || sgu_ready_i) begin
            if (m_cnt == SAS_GROUP_SIZE - 1) begin
              m_cnt      <= '0;
              offset_cnt <= '0; // Start with Coarse (Offset 0)
              base_cnt   <= '0;
              state      <= SCAN;
            end else begin
              m_cnt <= m_cnt + 1'b1;
            end
          end
        end

        SCAN: begin
          if (!p1_valid || sgu_ready_i) begin
            if (m_cnt == SAS_GROUP_SIZE - 1) begin
              m_cnt <= '0;
              // Advance Base (Inner scan loop)
              if (base_cnt + SAS_STEP_SIZE >= 64) begin
                base_cnt <= '0;
                // Advance Offset (Outer scan loop)
                if (offset_cnt == SAS_STEP_SIZE - 1) begin
                  state <= DONE;
                end else begin
                  offset_cnt <= offset_cnt + 1'b1;
                end
              end else begin
                base_cnt <= base_cnt + SAS_STEP_SIZE[5:0];
              end
            end else begin
              m_cnt <= m_cnt + 1'b1;
            end
          end
        end
        
        DONE: begin
           state <= IDLE; 
        end
        default: state <= IDLE;
      endcase
    end
  end

  // =========================================================================
  // Address Generation (Combinational)
  // =========================================================================
  logic [SAS_POSE_IDX_W-1:0] curr_start_idx;
  logic [5:0]                curr_count;
  logic                      curr_valid;
  logic                      req_valid;
  logic [5:0]                req_pose_idx;

  assign curr_start_idx = motion_meta_i[m_cnt].start_idx;
  assign curr_count     = motion_meta_i[m_cnt].count;
  // Motion is valid if configured AND not stopped by result processor
  assign curr_valid     = motion_valid_i[m_cnt] && !motion_stop_i[m_cnt];

  always_comb begin
    req_valid    = 1'b0;
    req_pose_idx = '0;
    
    case (state)
      ANCHOR_START: begin
        if (curr_valid && curr_count > 0) begin
          req_valid    = 1'b1;
          req_pose_idx = 6'd0;
        end
      end
      ANCHOR_END: begin
        if (curr_valid && curr_count > 1) begin
          req_valid    = 1'b1;
          req_pose_idx = curr_count - 1'b1;
        end
      end
      SCAN: begin
        req_pose_idx = base_cnt + {3'd0, offset_cnt};
        // Check bounds and redundancy
        if (curr_valid && (req_pose_idx < curr_count)) begin
           // Skip if it overlaps with Anchor Start (0) or End (Count-1)
           if (req_pose_idx != 0 && req_pose_idx != (curr_count - 1)) begin
             req_valid = 1'b1;
           end
        end
      end
      default: req_valid = 1'b0;
    endcase
  end

  assign pose_rd_idx_o = curr_start_idx + req_pose_idx;

  // =========================================================================
  // Output Pipeline Stage (Latch Data from DPU)
  // =========================================================================
  logic req_issued;
  assign req_issued = req_valid && (!p1_valid || sgu_ready_i);
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      p1_valid     <= 1'b0;
      p1_motion_id <= '0;
    end else begin
      if (sgu_ready_i) begin
        p1_valid     <= req_issued;
        p1_motion_id <= motion_meta_i[m_cnt].motion_id;
      end else if (!p1_valid) begin
        p1_valid     <= req_issued;
        p1_motion_id <= motion_meta_i[m_cnt].motion_id;
      end
    end
  end

  assign sgu_valid_o     = p1_valid;
  assign sgu_angles_o    = pose_rd_data_i;
  assign sgu_motion_id_o = p1_motion_id;

endmodule
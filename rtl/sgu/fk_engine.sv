// Implementation Stage: High-Performance Fully Streaming FK Engine
// =============================================================================
// File: fk_engine.sv
// Description: Decoupled Streaming FK Architecture with Internal Input FIFO.
//              - Integrates Pose FIFO (16 depth) to absorb burst inputs.
//              - Serializes wide input into Trig stream.
// =============================================================================

`timescale 1ns / 1ps

module fk_engine
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Input Interface (Joint Angles Stream)
  input  logic          valid_i,
  output logic          ready_o,
  input  joint_angles_t angles_i,

  // Configuration Interface
  input logic        cfg_we_i,
  input logic [11:0] cfg_addr_i,
  input logic [31:0] cfg_wdata_i,

  // Output Interface (Pose Stream)
  output logic  pose_valid_o,
  input  logic  pose_ready_i,
  output pose_t pose_data_o,
  output logic [3:0] link_id_o,
  output logic       last_link_o
);

  // -------------------------------------------------------------------------
  // 1. Config Memory
  // -------------------------------------------------------------------------
  localparam int MAX_LINKS_URDF = 16;
  typedef enum logic [1:0] { AXIS_X=2'b00, AXIS_Y=2'b01, AXIS_Z=2'b10, AXIS_FIXED=2'b11 } axis_t;

  typedef struct packed {
    fp16_q214_t r00, r01, r02;
    fp16_q214_t r10, r11, r12;
    fp16_q214_t r20, r21, r22;
    fp16_q214_t tx,  ty,  tz;
    logic       active;
    logic       is_last;
    axis_t      axis_type;
    logic [3:0] joint_idx;
  } link_param_t;

  logic [31:0] urdf_mem [0:255]; 
  always_ff @(posedge clk) begin
    if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500))
      urdf_mem[8'((cfg_addr_i - 12'h100) >> 2)] <= cfg_wdata_i;
  end

  function automatic link_param_t read_link_config(input logic [3:0] idx);
      logic [31:0] raw [0:7];
      link_param_t p;
      int base = idx * 8;
      for(int k=0; k<8; k++) raw[k] = urdf_mem[base + k];
      p.r00 = raw[0][31:16]; p.r01 = raw[0][15:0];
      p.r02 = raw[1][31:16]; p.r10 = raw[1][15:0];
      p.r11 = raw[2][31:16]; p.r12 = raw[2][15:0];
      p.r20 = raw[3][31:16]; p.r21 = raw[3][15:0];
      p.r22 = raw[4][31:16]; 
      p.tx  = raw[5][31:16]; p.ty  = raw[5][15:0];
      p.tz  = raw[6][31:16];
      p.active    = raw[7][31];
      p.is_last   = raw[7][30];
      p.axis_type = axis_t'(raw[7][29:28]);
      p.joint_idx = raw[7][27:24];
      return p;
  endfunction

  // -------------------------------------------------------------------------
  // 2. Input Pose FIFO (The Buffer)
  // -------------------------------------------------------------------------
  logic         in_fifo_full;
  logic         in_fifo_empty;
  logic         in_fifo_re;
  logic [111:0] in_fifo_rdata; // 112 data (angles only)
  
  joint_angles_t current_pose_angles;
  
  assign current_pose_angles = in_fifo_rdata;
  
  assign ready_o = !in_fifo_full;

  sync_fifo #(.WIDTH(112), .DEPTH(16)) u_input_fifo (
    .clk(clk), .rst_n(rst_n), .flush(1'b0),
    .we(valid_i),
    .wdata(angles_i),
    .full(in_fifo_full),
    .re(in_fifo_re),
    .rdata(in_fifo_rdata),
    .empty(in_fifo_empty),
    .count()
  );

  // -------------------------------------------------------------------------
  // 3. Trig Path (Producer) - Serializer
  // -------------------------------------------------------------------------
  logic [3:0]  j_cnt;
  logic        trig_fifo_full;
  logic        trig_input_fire;
  logic [15:0] trig_theta;
  
  // Trig Pipeline Output
  fp16_q214_t  trig_s_out, trig_c_out;
  logic [4:0]  trig_valid_pipe; 
  
  // Serialization FSM
  // Reads from Input FIFO, streams to Trig Unit
  logic ser_busy;
  
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        ser_busy <= 1'b0;
        j_cnt <= 0;
        in_fifo_re <= 1'b0;
    end else begin
        in_fifo_re <= 1'b0; // Pulse

        if (!ser_busy) begin
            // Start if Input has data AND Downstream (Trig FIFO) has space
            if (!in_fifo_empty && !trig_fifo_full) begin
                ser_busy <= 1'b1;
                j_cnt <= 0;
            end
        end else begin
            // In busy, stream 7 joints
            if (!trig_fifo_full) begin
                if (j_cnt == 4'(JOINT_DOF-1)) begin
                    ser_busy <= 1'b0; // Done with this pose
                    in_fifo_re <= 1'b1; // Pop input FIFO
                    j_cnt <= 0;
                end else begin
                    j_cnt <= j_cnt + 1;
                end
            end
        end
    end
  end

  // Fire trig calculation when serializing
  assign trig_input_fire = ser_busy && !trig_fifo_full;
  
  // Mux input based on counter
  // Note: in_fifo_rdata is valid as long as we haven't popped it
  assign trig_theta = (ser_busy) ? current_pose_angles.angles[j_cnt] : 16'h0;

  // Pipeline the valid signal for Trig FIFO write
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) trig_valid_pipe <= 5'd0;
    else        trig_valid_pipe <= {trig_valid_pipe[3:0], trig_input_fire};
  end

  sin_cos_poly u_trig (
    .clk(clk), .rst_n(rst_n), 
    .theta_i(trig_theta), 
    .sin_o(trig_s_out), .cos_o(trig_c_out)
  );

  // -------------------------------------------------------------------------
  // 4. Trig FIFO (Buffer for Sin/Cos)
  // -------------------------------------------------------------------------
  logic       fifo_re;
  logic       fifo_empty;
  logic [31:0] fifo_rdata; // {sin, cos}
  logic [31:0] fifo_wdata;

  assign fifo_wdata = {trig_s_out, trig_c_out};

  sync_fifo #(.WIDTH(32), .DEPTH(8)) u_trig_fifo (
    .clk(clk), .rst_n(rst_n), .flush(1'b0),
    .we(trig_valid_pipe[4]), // Write when result exits pipeline
    .wdata(fifo_wdata),
    .full(trig_fifo_full),
    .re(fifo_re),
    .rdata(fifo_rdata),
    .empty(fifo_empty),
    .count()
  );

  // -------------------------------------------------------------------------
  // 5. Matrix Path (Consumer)
  // -------------------------------------------------------------------------
  typedef enum logic [1:0] { M_IDLE, M_CALC, M_OUT } m_state_t;
  m_state_t m_state;
  
  logic [3:0]  link_idx;
  link_param_t cur_param;

  fp16_q214_t s_val, c_val;
  pose_t      T_acc;
  pose_t      T_next; 
  
  fp16_q214_t [2:0][2:0] R_loc;
  
  // Fetch logic
  logic need_fetch;
  assign need_fetch = (m_state == M_CALC) && (cur_param.axis_type != AXIS_FIXED);
  assign fifo_re    = need_fetch; 
  
  // Output Buffering
  logic out_buf_valid;
  
  assign pose_valid_o = out_buf_valid;
  assign pose_data_o  = T_acc;
  assign link_id_o    = link_idx;
  assign last_link_o  = cur_param.is_last || (link_idx == 4'(MAX_LINKS_URDF-1));

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        m_state <= M_IDLE;
        link_idx <= 0;
        out_buf_valid <= 0;
        T_acc <= '{r00:16'sh4000, r11:16'sh4000, r22:16'sh4000, default:16'sd0};
        s_val <= 0; c_val <= 16'sh4000;
    end else begin
        case (m_state)
            M_IDLE: begin
                // Wait for Trig FIFO to have data. 
                // Since Trig Path processes sequentially, if FIFO has data, it's for Link 0 of new Pose.
                if (!fifo_empty) begin
                    cur_param <= read_link_config(0);
                    link_idx <= 0;
                    T_acc <= '{r00:16'sh4000, r11:16'sh4000, r22:16'sh4000, default:16'sd0};
                    m_state <= M_CALC;
                end
            end

            M_CALC: begin
                if (cur_param.axis_type != AXIS_FIXED && fifo_empty) begin
                    // Stall, waiting for Trig data
                end else begin
                    if (cur_param.axis_type != AXIS_FIXED) begin
                        s_val <= fifo_rdata[31:16];
                        c_val <= fifo_rdata[15:0];
                    end else begin
                        s_val <= 0; c_val <= 16'sh4000; 
                    end
                    m_state <= M_OUT;
                end
            end

            M_OUT: begin
                if (!out_buf_valid || pose_ready_i) begin
                    T_acc <= T_next;
                    out_buf_valid <= 1'b1;
                    
                    if (pose_ready_i) begin 
                         if (cur_param.is_last || link_idx == 4'(MAX_LINKS_URDF-1)) begin
                             // Done with this Pose
                             m_state <= M_IDLE; // Go wait for next Pose
                         end else begin
                             link_idx <= link_idx + 1;
                             cur_param <= read_link_config(link_idx + 1);
                             m_state <= M_CALC;
                         end
                    end
                end
            end
        endcase
        
        if (out_buf_valid && pose_ready_i) begin
            out_buf_valid <= 1'b0; 
        end
    end
  end

  // Combinational Math: Use registered sin/cos values
  logic signed [15:0] s_comb, c_comb;
  always_comb begin
      s_comb = s_val;
      c_comb = c_val;
  end

  // Local Rotation Generation (R_local = R_fixed * R_axis)
  always_comb begin
      // Reuse logic from previous implementation
      case (cur_param.axis_type)
        AXIS_X: begin
            R_loc[0][0] = cur_param.r00; 
            R_loc[1][0] = cur_param.r10; 
            R_loc[2][0] = cur_param.r20;
            R_loc[0][1] = fp16_q214_t'(($signed(32'($signed(cur_param.r01)))*$signed(c_comb) + $signed(32'($signed(cur_param.r02)))*$signed(s_comb)) >>> 14);
            R_loc[1][1] = fp16_q214_t'(($signed(32'($signed(cur_param.r11)))*$signed(c_comb) + $signed(32'($signed(cur_param.r12)))*$signed(s_comb)) >>> 14);
            R_loc[2][1] = fp16_q214_t'(($signed(32'($signed(cur_param.r21)))*$signed(c_comb) + $signed(32'($signed(cur_param.r22)))*$signed(s_comb)) >>> 14);
            R_loc[0][2] = fp16_q214_t'(($signed(32'($signed(cur_param.r02)))*$signed(c_comb) - $signed(32'($signed(cur_param.r01)))*$signed(s_comb)) >>> 14);
            R_loc[1][2] = fp16_q214_t'(($signed(32'($signed(cur_param.r12)))*$signed(c_comb) - $signed(32'($signed(cur_param.r11)))*$signed(s_comb)) >>> 14);
            R_loc[2][2] = fp16_q214_t'(($signed(32'($signed(cur_param.r22)))*$signed(c_comb) - $signed(32'($signed(cur_param.r21)))*$signed(s_comb)) >>> 14);
        end
        AXIS_Y: begin
            R_loc[0][0] = fp16_q214_t'(($signed(32'($signed(cur_param.r00)))*$signed(c_comb) - $signed(32'($signed(cur_param.r02)))*$signed(s_comb)) >>> 14);
            R_loc[1][0] = fp16_q214_t'(($signed(32'($signed(cur_param.r10)))*$signed(c_comb) - $signed(32'($signed(cur_param.r12)))*$signed(s_comb)) >>> 14);
            R_loc[2][0] = fp16_q214_t'(($signed(32'($signed(cur_param.r20)))*$signed(c_comb) - $signed(32'($signed(cur_param.r22)))*$signed(s_comb)) >>> 14);
            R_loc[0][1] = cur_param.r01; R_loc[1][1] = cur_param.r11; R_loc[2][1] = cur_param.r21;
            R_loc[0][2] = fp16_q214_t'(($signed(32'($signed(cur_param.r00)))*$signed(s_comb) + $signed(32'($signed(cur_param.r02)))*$signed(c_comb)) >>> 14);
            R_loc[1][2] = fp16_q214_t'(($signed(32'($signed(cur_param.r10)))*$signed(s_comb) + $signed(32'($signed(cur_param.r12)))*$signed(c_comb)) >>> 14);
            R_loc[2][2] = fp16_q214_t'(($signed(32'($signed(cur_param.r20)))*$signed(s_comb) + $signed(32'($signed(cur_param.r22)))*$signed(c_comb)) >>> 14);
        end
        AXIS_Z: begin
            R_loc[0][0] = fp16_q214_t'(($signed(32'($signed(cur_param.r00)))*$signed(c_comb) + $signed(32'($signed(cur_param.r01)))*$signed(s_comb)) >>> 14);
            R_loc[1][0] = fp16_q214_t'(($signed(32'($signed(cur_param.r10)))*$signed(c_comb) + $signed(32'($signed(cur_param.r11)))*$signed(s_comb)) >>> 14);
            R_loc[2][0] = fp16_q214_t'(($signed(32'($signed(cur_param.r20)))*$signed(c_comb) + $signed(32'($signed(cur_param.r21)))*$signed(s_comb)) >>> 14);
            R_loc[0][1] = fp16_q214_t'(($signed(32'($signed(cur_param.r01)))*$signed(c_comb) - $signed(32'($signed(cur_param.r00)))*$signed(s_comb)) >>> 14);
            R_loc[1][1] = fp16_q214_t'(($signed(32'($signed(cur_param.r11)))*$signed(c_comb) - $signed(32'($signed(cur_param.r10)))*$signed(s_comb)) >>> 14);
            R_loc[2][1] = fp16_q214_t'(($signed(32'($signed(cur_param.r21)))*$signed(c_comb) - $signed(32'($signed(cur_param.r20)))*$signed(s_comb)) >>> 14);
            R_loc[0][2] = cur_param.r02; R_loc[1][2] = cur_param.r12; R_loc[2][2] = cur_param.r22;
        end
        default: begin // Fixed
            R_loc[0][0] = cur_param.r00; R_loc[0][1] = cur_param.r01; R_loc[0][2] = cur_param.r02;
            R_loc[1][0] = cur_param.r10; R_loc[1][1] = cur_param.r11; R_loc[1][2] = cur_param.r12;
            R_loc[2][0] = cur_param.r20; R_loc[2][1] = cur_param.r21; R_loc[2][2] = cur_param.r22;
        end
      endcase
  end

  // Global Accumulation (T_next = T_acc * T_local)
  always_comb begin
      T_next.r00 = fp16_q214_t'(($signed(32'($signed(T_acc.r00)))*$signed(R_loc[0][0]) + $signed(32'($signed(T_acc.r01)))*$signed(R_loc[1][0]) + $signed(32'($signed(T_acc.r02)))*$signed(R_loc[2][0])) >>> 14);
      T_next.r01 = fp16_q214_t'(($signed(32'($signed(T_acc.r00)))*$signed(R_loc[0][1]) + $signed(32'($signed(T_acc.r01)))*$signed(R_loc[1][1]) + $signed(32'($signed(T_acc.r02)))*$signed(R_loc[2][1])) >>> 14);
      T_next.r02 = fp16_q214_t'(($signed(32'($signed(T_acc.r00)))*$signed(R_loc[0][2]) + $signed(32'($signed(T_acc.r01)))*$signed(R_loc[1][2]) + $signed(32'($signed(T_acc.r02)))*$signed(R_loc[2][2])) >>> 14);
      T_next.tx  = fp16_q214_t'($signed(32'($signed(T_acc.tx))) + (($signed(32'($signed(T_acc.r00)))*$signed(cur_param.tx) + $signed(32'($signed(T_acc.r01)))*$signed(cur_param.ty) + $signed(32'($signed(T_acc.r02)))*$signed(cur_param.tz)) >>> 14));

      T_next.r10 = fp16_q214_t'(($signed(32'($signed(T_acc.r10)))*$signed(R_loc[0][0]) + $signed(32'($signed(T_acc.r11)))*$signed(R_loc[1][0]) + $signed(32'($signed(T_acc.r12)))*$signed(R_loc[2][0])) >>> 14);
      T_next.r11 = fp16_q214_t'(($signed(32'($signed(T_acc.r10)))*$signed(R_loc[0][1]) + $signed(32'($signed(T_acc.r11)))*$signed(R_loc[1][1]) + $signed(32'($signed(T_acc.r12)))*$signed(R_loc[2][1])) >>> 14);
      T_next.r12 = fp16_q214_t'(($signed(32'($signed(T_acc.r10)))*$signed(R_loc[0][2]) + $signed(32'($signed(T_acc.r11)))*$signed(R_loc[1][2]) + $signed(32'($signed(T_acc.r12)))*$signed(R_loc[2][2])) >>> 14);
    T_next.ty  = fp16_q214_t'($signed(32'($signed(T_acc.ty))) + (($signed(32'($signed(T_acc.r10)))*$signed(cur_param.tx) + $signed(32'($signed(T_acc.r11)))*$signed(cur_param.ty) + $signed(32'($signed(T_acc.r12)))*$signed(cur_param.tz)) >>> 14));

      T_next.r20 = fp16_q214_t'(($signed(32'($signed(T_acc.r20)))*$signed(R_loc[0][0]) + $signed(32'($signed(T_acc.r21)))*$signed(R_loc[1][0]) + $signed(32'($signed(T_acc.r22)))*$signed(R_loc[2][0])) >>> 14);
      T_next.r21 = fp16_q214_t'(($signed(32'($signed(T_acc.r20)))*$signed(R_loc[0][1]) + $signed(32'($signed(T_acc.r21)))*$signed(R_loc[1][1]) + $signed(32'($signed(T_acc.r22)))*$signed(R_loc[2][1])) >>> 14);
      T_next.r22 = fp16_q214_t'(($signed(32'($signed(T_acc.r20)))*$signed(R_loc[0][2]) + $signed(32'($signed(T_acc.r21)))*$signed(R_loc[1][2]) + $signed(32'($signed(T_acc.r22)))*$signed(R_loc[2][2])) >>> 14);
    T_next.tz  = fp16_q214_t'($signed(32'($signed(T_acc.tz))) + (($signed(32'($signed(T_acc.r20)))*$signed(cur_param.tx) + $signed(32'($signed(T_acc.r21)))*$signed(cur_param.ty) + $signed(32'($signed(T_acc.r22)))*$signed(cur_param.tz)) >>> 14));

      T_next.link_id = link_idx; 
      T_next._padding = 4'd0;
  end

endmodule

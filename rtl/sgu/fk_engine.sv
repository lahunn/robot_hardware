// Implementation Stage: Functional (URDF-Serial Support with Buffering)
// =============================================================================
// File: fk_engine.sv
// Description: Forward Kinematics Engine (URDF-based Serial Chain)
// Notes:
// - Computes Global Pose T_i = T_{i-1} * T_{fixed_i} * R_{axis_i}(q)
// - 3-stage pipeline for high frequency (800MHz).
// - Optimized for standard axes (X, Y, Z).
// =============================================================================

`timescale 1ns / 1ps

module fk_engine
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Input Interface
  input  logic          valid_i,
  output logic          ready_o,
  input  joint_angles_t angles_i,

  // Configuration Interface
  input logic        cfg_we_i,
  input logic [11:0] cfg_addr_i,
  input logic [31:0] cfg_wdata_i,

  // Output Interface
  output logic  pose_valid_o,
  input  logic  pose_ready_i,
  output pose_t pose_data_o,
  output logic [3:0] link_id_o,
  output logic       last_link_o
);

  // -------------------------------------------------------------------------
  // 1. Types & Config Memory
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
  // 2. Trig Unit
  // -------------------------------------------------------------------------
  logic [15:0] trig_theta_in;
  fp16_q214_t  trig_s_out, trig_c_out;
  joint_angles_t cur_angles;
  fp16_q214_t [JOINT_DOF-1:0] s_tab, c_table;
  logic [3:0] t_cnt, t_cap_cnt;

  sin_cos_poly u_trig (.clk(clk), .rst_n(rst_n), .theta_i(trig_theta_in), .sin_o(trig_s_out), .cos_o(trig_c_out));
  assign trig_theta_in = (state == TRIG_WAIT && t_cnt < 4'(JOINT_DOF)) ? cur_angles.angles[t_cnt] : 16'h0;

  always_ff @(posedge clk) begin
    if (state == IDLE) t_cap_cnt <= 4'd0;
    else if (state == TRIG_WAIT && t_cnt >= 4'd5 && t_cap_cnt < 4'(JOINT_DOF)) begin
        s_tab[t_cap_cnt] <= trig_s_out; c_table[t_cap_cnt] <= trig_c_out;
        t_cap_cnt <= t_cap_cnt + 4'd1;
    end
  end

  // -------------------------------------------------------------------------
  // 3. Pipeline Stages
  // -------------------------------------------------------------------------
  typedef enum logic [2:0] { IDLE, TRIG_WAIT, STREAM_RUN, DRAIN, DONE } state_t;
  state_t state;
  logic [3:0] s1_idx;
  logic s1_v, s2_v;
  link_param_t s1_p;
  fp16_q214_t s1_s, s1_c;
  logic [3:0] s1_id_out, s2_id_out;

  fp16_q214_t [2:0][2:0] s2_R_l;
  fp16_q214_t s2_tx_l, s2_ty_l, s2_tz_l;
  pose_t T_acc;

  // S1: Fetch
  always_ff @(posedge clk) begin
    if (state == STREAM_RUN) begin
        s1_p <= read_link_config(s1_idx);
        s1_id_out <= s1_idx;
        s1_v <= 1'b1;
        if (4'(read_link_config(s1_idx).joint_idx) < 4'(JOINT_DOF)) begin
            s1_s <= s_tab[read_link_config(s1_idx).joint_idx];
            s1_c <= c_table[read_link_config(s1_idx).joint_idx];
        end else begin
            s1_s <= 16'sd0; s1_c <= 16'sd16384; // 1.0 in Q2.14
        end
    end else if (state == DRAIN) begin
        s1_v <= 1'b0; // Stop new fetches
    end else s1_v <= 1'b0;
  end

  // S2: Local Mix
  always_ff @(posedge clk) begin
    s2_v <= s1_v && s1_p.active;
    s2_id_out <= s1_id_out;
    s2_tx_l <= s1_p.tx; s2_ty_l <= s1_p.ty; s2_tz_l <= s1_p.tz;
    
    case (s1_p.axis_type)
        AXIS_X: begin
            s2_R_l[0][0] <= s1_p.r00; s2_R_l[1][0] <= s1_p.r10; s2_R_l[2][0] <= s1_p.r20;
            s2_R_l[0][1] <= fp16_q214_t'((32'(s1_p.r01)*s1_c + 32'(s1_p.r02)*s1_s) >>> 14);
            s2_R_l[1][1] <= fp16_q214_t'((32'(s1_p.r11)*s1_c + 32'(s1_p.r12)*s1_s) >>> 14);
            s2_R_l[2][1] <= fp16_q214_t'((32'(s1_p.r21)*s1_c + 32'(s1_p.r22)*s1_s) >>> 14);
            s2_R_l[0][2] <= fp16_q214_t'((32'(s1_p.r02)*s1_c - 32'(s1_p.r01)*s1_s) >>> 14);
            s2_R_l[1][2] <= fp16_q214_t'((32'(s1_p.r12)*s1_c - 32'(s1_p.r11)*s1_s) >>> 14);
            s2_R_l[2][2] <= fp16_q214_t'((32'(s1_p.r22)*s1_c - 32'(s1_p.r21)*s1_s) >>> 14);
        end
        AXIS_Y: begin
            s2_R_l[0][0] <= fp16_q214_t'((32'(s1_p.r00)*s1_c - 32'(s1_p.r02)*s1_s) >>> 14);
            s2_R_l[1][0] <= fp16_q214_t'((32'(s1_p.r10)*s1_c - 32'(s1_p.r12)*s1_s) >>> 14);
            s2_R_l[2][0] <= fp16_q214_t'((32'(s1_p.r20)*s1_c - 32'(s1_p.r22)*s1_s) >>> 14);
            s2_R_l[0][1] <= s1_p.r01; s2_R_l[1][1] <= s1_p.r11; s2_R_l[2][1] <= s1_p.r21;
            s2_R_l[0][2] <= fp16_q214_t'((32'(s1_p.r00)*s1_s + 32'(s1_p.r02)*s1_c) >>> 14);
            s2_R_l[1][2] <= fp16_q214_t'((32'(s1_p.r10)*s1_s + 32'(s1_p.r12)*s1_c) >>> 14);
            s2_R_l[2][2] <= fp16_q214_t'((32'(s1_p.r20)*s1_s + 32'(s1_p.r22)*s1_c) >>> 14);
        end
        AXIS_Z: begin
            s2_R_l[0][0] <= fp16_q214_t'((32'(s1_p.r00)*s1_c + 32'(s1_p.r01)*s1_s) >>> 14);
            s2_R_l[1][0] <= fp16_q214_t'((32'(s1_p.r10)*s1_c + 32'(s1_p.r11)*s1_s) >>> 14);
            s2_R_l[2][0] <= fp16_q214_t'((32'(s1_p.r20)*s1_c + 32'(s1_p.r21)*s1_s) >>> 14);
            s2_R_l[0][1] <= fp16_q214_t'((32'(s1_p.r01)*s1_c - 32'(s1_p.r00)*s1_s) >>> 14);
            s2_R_l[1][1] <= fp16_q214_t'((32'(s1_p.r11)*s1_c - 32'(s1_p.r10)*s1_s) >>> 14);
            s2_R_l[2][1] <= fp16_q214_t'((32'(s1_p.r21)*s1_c - 32'(s1_p.r20)*s1_s) >>> 14);
            s2_R_l[0][2] <= s1_p.r02; s2_R_l[1][2] <= s1_p.r12; s2_R_l[2][2] <= s1_p.r22;
        end
        default: begin
            s2_R_l[0][0] <= s1_p.r00; s2_R_l[0][1] <= s1_p.r01; s2_R_l[0][2] <= s1_p.r02;
            s2_R_l[1][0] <= s1_p.r10; s2_R_l[1][1] <= s1_p.r11; s2_R_l[1][2] <= s1_p.r12;
            s2_R_l[2][0] <= s1_p.r20; s2_R_l[2][1] <= s1_p.r21; s2_R_l[2][2] <= s1_p.r22;
        end
    endcase
  end

  // S3: Accumulate & Output
  pose_t T_n;
  always_comb begin
    T_n.r00 = fp16_q214_t'((32'(T_acc.r00)*s2_R_l[0][0] + 32'(T_acc.r01)*s2_R_l[1][0] + 32'(T_acc.r02)*s2_R_l[2][0]) >>> 14);
    T_n.r01 = fp16_q214_t'((32'(T_acc.r00)*s2_R_l[0][1] + 32'(T_acc.r01)*s2_R_l[1][1] + 32'(T_acc.r02)*s2_R_l[2][1]) >>> 14);
    T_n.r02 = fp16_q214_t'((32'(T_acc.r00)*s2_R_l[0][2] + 32'(T_acc.r01)*s2_R_l[1][2] + 32'(T_acc.r02)*s2_R_l[2][2]) >>> 14);
    T_n.tx  = fp16_q214_t'(32'(T_acc.tx) + ((32'(T_acc.r00)*s2_tx_l + 32'(T_acc.r01)*s2_ty_l + 32'(T_acc.r02)*s2_tz_l) >>> 14));
    T_n.r10 = fp16_q214_t'((32'(T_acc.r10)*s2_R_l[0][0] + 32'(T_acc.r11)*s2_R_l[1][0] + 32'(T_acc.r12)*s2_R_l[2][0]) >>> 14);
    T_n.r11 = fp16_q214_t'((32'(T_acc.r10)*s2_R_l[0][1] + 32'(T_acc.r11)*s2_R_l[1][1] + 32'(T_acc.r12)*s2_R_l[2][1]) >>> 14);
    T_n.r12 = fp16_q214_t'((32'(T_acc.r10)*s2_R_l[0][2] + 32'(T_acc.r11)*s2_R_l[1][2] + 32'(T_acc.r12)*s2_R_l[2][2]) >>> 14);
    T_n.ty  = fp16_q214_t'(32'(T_acc.ty) + ((32'(T_acc.r10)*s2_tx_l + 32'(T_acc.r11)*s2_ty_l + 32'(T_acc.r12)*s2_tz_l) >>> 14));
    T_n.r20 = fp16_q214_t'((32'(T_acc.r20)*s2_R_l[0][0] + 32'(T_acc.r21)*s2_R_l[1][0] + 32'(T_acc.r22)*s2_R_l[2][0]) >>> 14);
    T_n.r21 = fp16_q214_t'((32'(T_acc.r20)*s2_R_l[0][1] + 32'(T_acc.r21)*s2_R_l[1][1] + 32'(T_acc.r22)*s2_R_l[2][1]) >>> 14);
    T_n.r22 = fp16_q214_t'((32'(T_acc.r20)*s2_R_l[0][2] + 32'(T_acc.r21)*s2_R_l[1][2] + 32'(T_acc.r22)*s2_R_l[2][2]) >>> 14);
    T_n.tz  = fp16_q214_t'(32'(T_acc.tz) + ((32'(T_acc.r20)*s2_tx_l + 32'(T_acc.r21)*s2_ty_l + 32'(T_acc.r22)*s2_tz_l) >>> 14));
    T_n.link_id = s2_id_out; T_n._padding = 4'd0;
  end

  pose_t [MAX_LINKS_URDF-1:0] p_buf;
  logic [MAX_LINKS_URDF-1:0]  p_buf_v;
  logic [3:0] r_ptr;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        T_acc <= '{r00:16'sh4000, r11:16'sh4000, r22:16'sh4000, link_id:4'd0, _padding:4'd0, default:16'sd0};
        p_buf_v <= '0;
    end else begin
        if (state == IDLE && valid_i) begin
            T_acc <= '{r00:16'sh4000, r11:16'sh4000, r22:16'sh4000, link_id:4'd0, _padding:4'd0, default:16'sd0};
            p_buf_v <= '0;
        end else if (s2_v) begin
            T_acc <= T_n; p_buf[s2_id_out] <= T_n; p_buf_v[s2_id_out] <= 1'b1;
        end
        if (pose_valid_o && pose_ready_i) p_buf_v[r_ptr] <= 1'b0;
    end
  end

  // FSM & Consuming
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin state <= IDLE; t_cnt <= 4'd0; s1_idx <= 4'd0; r_ptr <= 4'd0; ready_o <= 1'b1; end
    else begin
        case (state)
            IDLE: begin
                ready_o <= 1'b1; r_ptr <= 4'd0;
                if (valid_i) begin 
                    cur_angles <= angles_i; 
                    state <= TRIG_WAIT; 
                    t_cnt <= 4'd0; 
                    ready_o <= 1'b0; 
                    $display("[FK_ENGINE] New Pose received. Starting TRIG_WAIT.");
                end
            end
            TRIG_WAIT: begin
                if (t_cnt < 4'(JOINT_DOF+6)) t_cnt <= t_cnt + 4'd1;
                if (t_cnt >= 4'd12) begin state <= STREAM_RUN; s1_idx <= 4'd0; end
            end
            STREAM_RUN: begin
                if (read_link_config(s1_idx).is_last || s1_idx == 4'(MAX_LINKS_URDF-1)) begin
                    state <= DRAIN;
                    $display("[FK_ENGINE] Entering DRAIN. Last Link: %0d", s1_idx);
                end
                else s1_idx <= s1_idx + 4'd1;
            end
            DRAIN: begin
                if (pose_valid_o && last_link_o && pose_ready_i) begin
                    state <= IDLE;
                    $display("[FK_ENGINE] Batch finished. Returning to IDLE.");
                end
            end
            default: state <= IDLE;
        endcase
        if (pose_valid_o && pose_ready_i) begin
            $display("[FK_ENGINE] Link %0d pose consumed by SGU.", r_ptr);
            r_ptr <= r_ptr + 4'd1;
        end
    end
  end


  assign pose_data_o = p_buf[r_ptr];
  assign pose_valid_o = p_buf_v[r_ptr];
  assign link_id_o = pose_data_o.link_id;
  assign last_link_o = read_link_config(r_ptr).is_last || r_ptr == 4'(MAX_LINKS_URDF-1);

endmodule

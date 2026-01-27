// Implementation Stage: Stability Phase A (Compact Storage + Robust Calculation)
// =============================================================================
// File: fk_engine.sv
// Description: Decoupled Streaming FK Architecture with Internal Input FIFO.
//              - Integrates Pose FIFO (16 depth) to absorb burst inputs.
//              - Serializes wide input into Trig stream.
//              - Uses 64-bit compressed URDF storage.
//              - Uses robust 3x3 matrix multiplication for accumulation.
// =============================================================================

`timescale 1ns / 1ps

module fk_engine
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input  logic                           clk,
  input  logic                           rst_n,
  input  logic                           soft_rst_n_i,
  input  logic                           valid_i,
  output logic                           ready_o,
  input  joint_angles_t                  angles_i,
  input  logic                           cfg_we_i,
  input  logic          [          11:0] cfg_addr_i,
  input  logic          [          31:0] cfg_wdata_i,
  output logic                           pose_valid_o,
  input  logic                           pose_ready_i,
  output pose_t                          pose_data_o,
  output logic          [LINK_IDX_W-1:0] link_id_o,
  output logic                           last_link_o,
  output logic                           is_idle_o
);

  // =========================================================================
  // Internal Type & Parameter Definitions
  // =========================================================================
  localparam fp16_q214_t ZERO    = 16'sd0;
  localparam fp16_q214_t ONE     = 16'sh4000; // Q2.14 1.0
  localparam fp16_q214_t NEG_ONE = -16'sh4000; // Q2.14 -1.0

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // Config Assembly Buffer (64-bit for compressed struct)
  logic          [          63:0]                 asm_buf;
  logic          [LINK_IDX_W-1:0]                 sram_wr_addr;
  logic                                           sram_we_n;  // Active low
  logic          [          63:0]                 sram_wdata;
  logic                                           word_sel;   // 0 or 1

  // SRAM Interface
  logic                                           sram_re_n;  // Active low
  logic          [          63:0]                 sram_rdata;
  logic          [LINK_IDX_W-1:0]                 sram_addr;
  logic                                           sram_ce_n;

  // Input FIFO Signals
  logic                                           in_fifo_full;
  logic                                           in_fifo_empty;
  logic                                           in_fifo_re;
  logic          [         111:0]                 in_fifo_rdata;
  logic                                           in_fifo_almost_empty;
  joint_angles_t                                  current_pose_angles;

  // Serializer Signals
  logic          [LINK_IDX_W-1:0]                 link_cnt;
  logic          [LINK_IDX_W-1:0]                 fetched_link_idx;
  logic                                           ser_busy;
  logic                                           pipe_stall;
  link_param_t                                    fetched_param;  // Latched output from Sync Read
  logic          [          15:0]                 trig_theta_in;
  logic                                           trig_accept;

  // Pipeline Delay Signals
  logic          [           4:0][LINK_IDX_W-1:0] pipe_link_idx;
  logic          [           4:0]                 pipe_valid;
  link_param_t   [           4:0]                 pipe_param;  // Pipeline parameters

  // Trig Unit Signals
  logic signed [15:0] trig_s_out, trig_c_out;
  logic                         trig_ready_out;
  logic                         trig_valid_out;

  // Consumer/Matrix Signals
  link_param_t                  cons_param;
  logic                         cons_valid;
  logic        [LINK_IDX_W-1:0] cons_link_idx;
  pose_t                        T_acc;
  logic                         acc_valid;

  // Matrix Math Signals
  fp16_q214_t s_comb, c_comb;
  pose_t                            T_operand_left;
  pose_t                            T_next;

  // Permutation Helpers
  typedef struct packed {
    logic [1:0] idx;  // 0, 1, 2
    logic       sign; // 0=pos, 1=neg
  } perm_row_t;
  perm_row_t [2:0] perm_info;

  // Output Register Signals
  logic       [LINK_IDX_W-1:0]      out_link_id_reg;
  logic                             out_last_link_reg;

  // =========================================================================
  // Helper Functions
  // =========================================================================
  function automatic link_param_t unpack_link_config(input logic [63:0] raw);
    link_param_t p;
    p.rot_id      = raw[62:58]; // 5 bits
    p.tx          = raw[57:42]; // 16 bits
    p.ty          = raw[41:26]; // 16 bits
    p.tz          = raw[25:10]; // 16 bits
    p.active      = raw[9];     // 1 bit
    p.is_last     = raw[8];     // 1 bit
    p.axis_type   = axis_t'(raw[7:6]); // 2 bits
    p.joint_idx   = raw[5:2];   // 4 bits
    p.invert_axis = raw[1];     // 1 bit
    return p;
  endfunction

  // Helper to decode Rotation ID into Permutation
  function automatic perm_row_t[2:0] decode_perm(input logic [4:0] rid);
    perm_row_t[2:0] pi;
    case (rid)
      5'd0:  begin pi[0]='{2'd0,0}; pi[1]='{2'd1,0}; pi[2]='{2'd2,0}; end
      5'd1:  begin pi[0]='{2'd0,0}; pi[1]='{2'd2,1}; pi[2]='{2'd1,0}; end 
      5'd2:  begin pi[0]='{2'd0,0}; pi[1]='{2'd1,1}; pi[2]='{2'd2,1}; end 
      5'd3:  begin pi[0]='{2'd0,0}; pi[1]='{2'd2,0}; pi[2]='{2'd1,1}; end 
      5'd4:  begin pi[0]='{2'd2,0}; pi[1]='{2'd1,0}; pi[2]='{2'd0,1}; end 
      5'd5:  begin pi[0]='{2'd0,1}; pi[1]='{2'd1,0}; pi[2]='{2'd2,1}; end 
      5'd6:  begin pi[0]='{2'd2,1}; pi[1]='{2'd1,0}; pi[2]='{2'd0,0}; end 
      5'd7:  begin pi[0]='{2'd1,1}; pi[1]='{2'd0,0}; pi[2]='{2'd2,0}; end 
      5'd8:  begin pi[0]='{2'd0,1}; pi[1]='{2'd1,1}; pi[2]='{2'd2,0}; end 
      5'd9:  begin pi[0]='{2'd1,0}; pi[1]='{2'd0,1}; pi[2]='{2'd2,0}; end 
      5'd10: begin pi[0]='{2'd1,0}; pi[1]='{2'd0,0}; pi[2]='{2'd2,1}; end 
      5'd11: begin pi[0]='{2'd2,0}; pi[1]='{2'd1,1}; pi[2]='{2'd0,0}; end 
      5'd12: begin pi[0]='{2'd0,1}; pi[1]='{2'd2,0}; pi[2]='{2'd1,0}; end 
      5'd13: begin pi[0]='{2'd1,1}; pi[1]='{2'd0,1}; pi[2]='{2'd2,1}; end 
      5'd14: begin pi[0]='{2'd2,1}; pi[1]='{2'd1,1}; pi[2]='{2'd0,1}; end 
      5'd15: begin pi[0]='{2'd0,1}; pi[1]='{2'd2,1}; pi[2]='{2'd1,1}; end 
      5'd16: begin pi[0]='{2'd1,0}; pi[1]='{2'd2,0}; pi[2]='{2'd0,0}; end 
      5'd17: begin pi[0]='{2'd2,0}; pi[1]='{2'd0,0}; pi[2]='{2'd1,0}; end 
      5'd18: begin pi[0]='{2'd1,1}; pi[1]='{2'd2,0}; pi[2]='{2'd0,1}; end 
      5'd19: begin pi[0]='{2'd2,1}; pi[1]='{2'd0,1}; pi[2]='{2'd1,0}; end
      5'd20: begin pi[0]='{2'd1,0}; pi[1]='{2'd2,1}; pi[2]='{2'd0,1}; end
      5'd21: begin pi[0]='{2'd2,0}; pi[1]='{2'd0,1}; pi[2]='{2'd1,1}; end
      5'd22: begin pi[0]='{2'd1,1}; pi[1]='{2'd2,1}; pi[2]='{2'd0,0}; end
      5'd23: begin pi[0]='{2'd2,1}; pi[1]='{2'd0,0}; pi[2]='{2'd1,1}; end
      default: begin pi[0]='{2'd0,0}; pi[1]='{2'd1,0}; pi[2]='{2'd2,0}; end
    endcase
    return pi;
  endfunction

  // =========================================================================
  // Combinational Assignments
  // =========================================================================
  always_comb begin
    current_pose_angles = in_fifo_rdata;
  end

  always_comb begin
    ready_o = !in_fifo_full;
  end

  always_comb begin
    trig_accept = ser_busy && trig_ready_out && !pipe_stall;
  end

  always_comb begin
    in_fifo_re = trig_accept && (fetched_param.is_last || link_cnt == LINK_IDX_W'(MAX_LINKS - 1));
  end

  always_comb begin
    cons_valid    = pipe_valid[4];
    cons_link_idx = pipe_link_idx[4];
    cons_param    = pipe_param[4];
  end

  always_comb begin
    s_comb = trig_s_out;
    c_comb = trig_c_out;
  end

  always_comb begin
    pipe_stall = acc_valid && !pose_ready_i;
  end

  always_comb begin
    pose_valid_o = acc_valid;
  end

  always_comb begin
    pose_data_o = T_acc;
  end

  always_comb begin
    link_id_o = out_link_id_reg;
  end

  always_comb begin
    last_link_o = out_last_link_reg;
  end

  always_comb begin
    is_idle_o = in_fifo_empty && !ser_busy && !acc_valid;
  end

  always_comb begin
    sram_re_n = !((!ser_busy) || trig_accept);
  end

  always_comb begin
    sram_addr = (!sram_we_n) ? sram_wr_addr : link_cnt;
  end

  always_comb begin
    sram_ce_n = sram_we_n && sram_re_n;
  end

  always_comb begin
    fetched_param = unpack_link_config(sram_rdata);
  end

  always_comb begin
    word_sel = cfg_addr_i[2]; 
  end

  // =========================================================================
  // Sequential Logic: Config Memory Write
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_we_n <= 1'b1;
    end else begin
      sram_we_n <= 1'b1;
      if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
        if (word_sel == 1'b1) sram_we_n <= 1'b0;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_wr_addr <= '0;
    end else if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
      if (word_sel == 1'b1) sram_wr_addr <= LINK_IDX_W'((cfg_addr_i - 12'h100) >> 3);
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_wdata <= '0;
    end else if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
      if (word_sel == 1'b1) sram_wdata <= {cfg_wdata_i, asm_buf[31:0]};
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      asm_buf <= '0;
    end else if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
      if (word_sel == 1'b0) asm_buf[31:0] <= cfg_wdata_i;
    end
  end

  // =========================================================================
  // Sub-modules
  // =========================================================================
  sram_sp #(
    .DATA_WIDTH(64),
    .DEPTH     (MAX_LINKS)
  ) u_urdf_mem (
    .clk (clk),
    .ce_n(sram_ce_n),
    .we_n(sram_we_n),
    .addr(sram_addr),
    .din (sram_wdata),
    .dout(sram_rdata)
  );

  sync_fifo #(
    .WIDTH(112),
    .DEPTH(FK_INPUT_FIFO_DEPTH)
  ) u_input_fifo (
    .clk         (clk),
    .rst_n       (rst_n),
    .flush       (~soft_rst_n_i),
    .we          (valid_i),
    .wdata       (angles_i),
    .full        (in_fifo_full),
    .re          (in_fifo_re),
    .rdata       (in_fifo_rdata),
    .empty       (in_fifo_empty),
    .almost_empty(in_fifo_almost_empty)
  );

  sin_cos_poly u_trig (
    .clk         (clk),
    .rst_n       (rst_n),
    .soft_rst_n_i(soft_rst_n_i),
    .valid_i     (ser_busy),
    .ready_o     (trig_ready_out),
    .theta_i     (trig_theta_in),
    .valid_o     (trig_valid_out),
    .ready_i     (!pipe_stall),
    .sin_o       (trig_s_out),
    .cos_o       (trig_c_out)
  );

  // =========================================================================
  // Serializer & Pipeline Logic
  // =========================================================================

  always_ff @(posedge clk) begin
    if (!ser_busy || trig_accept) fetched_link_idx <= link_cnt;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ser_busy <= 1'b0;
    end else if (!soft_rst_n_i) begin
      ser_busy <= 1'b0;
    end else if (!pipe_stall) begin
      if (!ser_busy) begin
        if (!in_fifo_empty) ser_busy <= 1'b1;
      end else begin
        if (trig_accept && fetched_param.is_last) ser_busy <= 1'b0;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      link_cnt <= '0;
    end else if (!soft_rst_n_i) begin
      link_cnt <= '0;
    end else if (!pipe_stall) begin
      if (!ser_busy) begin
        if (!in_fifo_empty) link_cnt <= LINK_IDX_W'(1);
        else link_cnt <= '0;
      end else begin
        if (trig_accept) begin
          if (fetched_param.is_last) link_cnt <= '0;
          else link_cnt <= link_cnt + 1'b1;
        end
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pipe_valid    <= 5'd0;
      pipe_link_idx <= '0;
      pipe_param    <= '{default: '0};
    end else if (!soft_rst_n_i) begin
      pipe_valid    <= 5'd0;
      pipe_link_idx <= '0;
      pipe_param    <= '{default: '0};
    end else if (!pipe_stall) begin
      pipe_valid    <= {pipe_valid[3:0], trig_accept};
      pipe_link_idx <= {pipe_link_idx[3:0], fetched_link_idx};
      pipe_param[0] <= fetched_param;
      for (int k = 1; k < 5; k++) pipe_param[k] <= pipe_param[k-1];
    end
  end

  // =========================================================================
  // Trig & Matrix Logic (Robust Generic Accumulation)
  // =========================================================================

  always_comb begin
    trig_theta_in = 16'd0;
    if (ser_busy && fetched_param.active && fetched_param.axis_type != AXIS_FIXED) begin
      if (fetched_param.invert_axis) trig_theta_in = -signed'(current_pose_angles.angles[fetched_param.joint_idx]);
      else trig_theta_in = current_pose_angles.angles[fetched_param.joint_idx];
    end
  end

  always_comb begin
    if (cons_link_idx == LINK_IDX_W'(0))
      T_operand_left = '{r00: ONE, r11: ONE, r22: ONE, default: ZERO};
    else T_operand_left = T_acc;
  end

  // 1. Decode Inverse Permutation and intermediate T' columns
  // R_loc = R_fixed * R_axis
  // T_next.R = T_left.R * R_loc = (T_left.R * R_fixed) * R_axis = T' * R_axis
  logic [1:0] idx0, idx1, idx2;
  logic       s0, s1, s2;
  fp16_q214_t [2:0] Tp0, Tp1, Tp2; // T' columns
  fp16_q214_t tp_x, tp_y, tp_z;    // R_fixed^-1 * t_local

  always_comb begin
    perm_info = decode_perm(cons_param.rot_id);
    idx0 = 2'd0; idx1 = 2'd1; idx2 = 2'd2; s0 = 1'b0; s1 = 1'b0; s2 = 1'b0;
    for(int i=0; i<3; i++) begin
      if (perm_info[i].idx == 2'd0) begin idx0 = 2'(i); s0 = perm_info[i].sign; end
      if (perm_info[i].idx == 2'd1) begin idx1 = 2'(i); s1 = perm_info[i].sign; end
      if (perm_info[i].idx == 2'd2) begin idx2 = 2'(i); s2 = perm_info[i].sign; end
    end
  end

  always_comb begin
    // Tp_col_m = sign_{idx_m} * T_left.col_{idx_m}
    case(idx0)
      2'd0: begin Tp0[0] = (s0) ? -T_operand_left.r00 : T_operand_left.r00; Tp0[1] = (s0) ? -T_operand_left.r10 : T_operand_left.r10; Tp0[2] = (s0) ? -T_operand_left.r20 : T_operand_left.r20; end
      2'd1: begin Tp0[0] = (s0) ? -T_operand_left.r01 : T_operand_left.r01; Tp0[1] = (s0) ? -T_operand_left.r11 : T_operand_left.r11; Tp0[2] = (s0) ? -T_operand_left.r21 : T_operand_left.r21; end
      default: begin Tp0[0] = (s0) ? -T_operand_left.r02 : T_operand_left.r02; Tp0[1] = (s0) ? -T_operand_left.r12 : T_operand_left.r12; Tp0[2] = (s0) ? -T_operand_left.r22 : T_operand_left.r22; end
    endcase
    case(idx1)
      2'd0: begin Tp1[0] = (s1) ? -T_operand_left.r00 : T_operand_left.r00; Tp1[1] = (s1) ? -T_operand_left.r10 : T_operand_left.r10; Tp1[2] = (s1) ? -T_operand_left.r20 : T_operand_left.r20; end
      2'd1: begin Tp1[0] = (s1) ? -T_operand_left.r01 : T_operand_left.r01; Tp1[1] = (s1) ? -T_operand_left.r11 : T_operand_left.r11; Tp1[2] = (s1) ? -T_operand_left.r21 : T_operand_left.r21; end
      default: begin Tp1[0] = (s1) ? -T_operand_left.r02 : T_operand_left.r02; Tp1[1] = (s1) ? -T_operand_left.r12 : T_operand_left.r12; Tp1[2] = (s1) ? -T_operand_left.r22 : T_operand_left.r22; end
    endcase
    case(idx2)
      2'd0: begin Tp2[0] = (s2) ? -T_operand_left.r00 : T_operand_left.r00; Tp2[1] = (s2) ? -T_operand_left.r10 : T_operand_left.r10; Tp2[2] = (s2) ? -T_operand_left.r20 : T_operand_left.r20; end
      2'd1: begin Tp2[0] = (s2) ? -T_operand_left.r01 : T_operand_left.r01; Tp2[1] = (s2) ? -T_operand_left.r11 : T_operand_left.r11; Tp2[2] = (s2) ? -T_operand_left.r21 : T_operand_left.r21; end
      default: begin Tp2[0] = (s2) ? -T_operand_left.r02 : T_operand_left.r02; Tp2[1] = (s2) ? -T_operand_left.r12 : T_operand_left.r12; Tp2[2] = (s2) ? -T_operand_left.r22 : T_operand_left.r22; end
    endcase

    // tp_m = sign_{idx_m} * t_local_{idx_m}
    tp_x = (idx0 == 2'd0) ? cons_param.tx : (idx0 == 2'd1) ? cons_param.ty : cons_param.tz; if (s0) tp_x = -tp_x;
    tp_y = (idx1 == 2'd0) ? cons_param.tx : (idx1 == 2'd1) ? cons_param.ty : cons_param.tz; if (s1) tp_y = -tp_y;
    tp_z = (idx2 == 2'd0) ? cons_param.tx : (idx2 == 2'd1) ? cons_param.ty : cons_param.tz; if (s2) tp_z = -tp_z;
  end

  // 2. Sparse Accumulation based on axis_type
  always_comb begin
    // Translation: T_next.t = T_left.t + T_left.R * t_local = T_left.t + T' * tp
    T_next.tx = fp16_q214_t'(fp32_q1616_t'({{16{T_operand_left.tx[15]}}, T_operand_left.tx}) + ((fp32_q1616_t'(Tp0[0]) * tp_x + fp32_q1616_t'(Tp1[0]) * tp_y + fp32_q1616_t'(Tp2[0]) * tp_z) >>> 14));
    T_next.ty = fp16_q214_t'(fp32_q1616_t'({{16{T_operand_left.ty[15]}}, T_operand_left.ty}) + ((fp32_q1616_t'(Tp0[1]) * tp_x + fp32_q1616_t'(Tp1[1]) * tp_y + fp32_q1616_t'(Tp2[1]) * tp_z) >>> 14));
    T_next.tz = fp16_q214_t'(fp32_q1616_t'({{16{T_operand_left.tz[15]}}, T_operand_left.tz}) + ((fp32_q1616_t'(Tp0[2]) * tp_x + fp32_q1616_t'(Tp1[2]) * tp_y + fp32_q1616_t'(Tp2[2]) * tp_z) >>> 14));

    case (cons_param.axis_type)
      AXIS_X: begin
        // R_axis = [1 0 0; 0 c -s; 0 s c]
        T_next.r00 = Tp0[0]; T_next.r10 = Tp0[1]; T_next.r20 = Tp0[2];
        T_next.r01 = fp16_q214_t'((fp32_q1616_t'(Tp1[0]) * c_comb + fp32_q1616_t'(Tp2[0]) * s_comb) >>> 14);
        T_next.r11 = fp16_q214_t'((fp32_q1616_t'(Tp1[1]) * c_comb + fp32_q1616_t'(Tp2[1]) * s_comb) >>> 14);
        T_next.r21 = fp16_q214_t'((fp32_q1616_t'(Tp1[2]) * c_comb + fp32_q1616_t'(Tp2[2]) * s_comb) >>> 14);
        T_next.r02 = fp16_q214_t'((fp32_q1616_t'(Tp1[0]) * (-fp32_q1616_t'(s_comb)) + fp32_q1616_t'(Tp2[0]) * c_comb) >>> 14);
        T_next.r12 = fp16_q214_t'((fp32_q1616_t'(Tp1[1]) * (-fp32_q1616_t'(s_comb)) + fp32_q1616_t'(Tp2[1]) * c_comb) >>> 14);
        T_next.r22 = fp16_q214_t'((fp32_q1616_t'(Tp1[2]) * (-fp32_q1616_t'(s_comb)) + fp32_q1616_t'(Tp2[2]) * c_comb) >>> 14);
      end
      AXIS_Y: begin
        // R_axis = [c 0 s; 0 1 0; -s 0 c]
        T_next.r00 = fp16_q214_t'((fp32_q1616_t'(Tp0[0]) * c_comb + fp32_q1616_t'(Tp2[0]) * (-fp32_q1616_t'(s_comb))) >>> 14);
        T_next.r10 = fp16_q214_t'((fp32_q1616_t'(Tp0[1]) * c_comb + fp32_q1616_t'(Tp2[1]) * (-fp32_q1616_t'(s_comb))) >>> 14);
        T_next.r20 = fp16_q214_t'((fp32_q1616_t'(Tp0[2]) * c_comb + fp32_q1616_t'(Tp2[2]) * (-fp32_q1616_t'(s_comb))) >>> 14);
        T_next.r01 = Tp1[0]; T_next.r11 = Tp1[1]; T_next.r21 = Tp1[2];
        T_next.r02 = fp16_q214_t'((fp32_q1616_t'(Tp0[0]) * s_comb + fp32_q1616_t'(Tp2[0]) * c_comb) >>> 14);
        T_next.r12 = fp16_q214_t'((fp32_q1616_t'(Tp0[1]) * s_comb + fp32_q1616_t'(Tp2[1]) * c_comb) >>> 14);
        T_next.r22 = fp16_q214_t'((fp32_q1616_t'(Tp0[2]) * s_comb + fp32_q1616_t'(Tp2[2]) * c_comb) >>> 14);
      end
      AXIS_Z: begin
        // R_axis = [c -s 0; s c 0; 0 0 1]
        T_next.r00 = fp16_q214_t'((fp32_q1616_t'(Tp0[0]) * c_comb + fp32_q1616_t'(Tp1[0]) * s_comb) >>> 14);
        T_next.r10 = fp16_q214_t'((fp32_q1616_t'(Tp0[1]) * c_comb + fp32_q1616_t'(Tp1[1]) * s_comb) >>> 14);
        T_next.r20 = fp16_q214_t'((fp32_q1616_t'(Tp0[2]) * c_comb + fp32_q1616_t'(Tp1[2]) * s_comb) >>> 14);
        T_next.r01 = fp16_q214_t'((fp32_q1616_t'(Tp0[0]) * (-fp32_q1616_t'(s_comb)) + fp32_q1616_t'(Tp1[0]) * c_comb) >>> 14);
        T_next.r11 = fp16_q214_t'((fp32_q1616_t'(Tp0[1]) * (-fp32_q1616_t'(s_comb)) + fp32_q1616_t'(Tp1[1]) * c_comb) >>> 14);
        T_next.r21 = fp16_q214_t'((fp32_q1616_t'(Tp0[2]) * (-fp32_q1616_t'(s_comb)) + fp32_q1616_t'(Tp1[2]) * c_comb) >>> 14);
        T_next.r02 = Tp2[0]; T_next.r12 = Tp2[1]; T_next.r22 = Tp2[2];
      end
      default: begin
        T_next.r00 = Tp0[0]; T_next.r10 = Tp0[1]; T_next.r20 = Tp0[2];
        T_next.r01 = Tp1[0]; T_next.r11 = Tp1[1]; T_next.r21 = Tp1[2];
        T_next.r02 = Tp2[0]; T_next.r12 = Tp2[1]; T_next.r22 = Tp2[2];
      end
    endcase

    T_next.link_id = cons_link_idx;
    T_next._padding = 4'd0;
  end

  // =========================================================================
  // Accumulator Update
  // =========================================================================

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      T_acc <= '{r00: ONE, r11: ONE, r22: ONE, link_id: '0, _padding: '0, default: ZERO};
    end else if (!soft_rst_n_i) begin
      T_acc <= '{r00: ONE, r11: ONE, r22: ONE, link_id: '0, _padding: '0, default: ZERO};
    end else if (cons_valid && !pipe_stall) begin
      T_acc <= T_next;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      acc_valid <= 1'b0;
    end else if (!soft_rst_n_i) begin
      acc_valid <= 1'b0;
    end else begin
      if (cons_valid && !pipe_stall) begin
        acc_valid <= 1'b1;
      end else if (acc_valid && pose_ready_i) begin
        acc_valid <= 1'b0;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_link_id_reg <= '0;
    end else if (!soft_rst_n_i) begin
      out_link_id_reg <= '0;
    end else if (cons_valid && !pipe_stall) begin
      out_link_id_reg <= cons_link_idx;
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_last_link_reg <= 1'b0;
    end else if (!soft_rst_n_i) begin
      out_last_link_reg <= 1'b0;
    end else if (cons_valid && !pipe_stall) begin
      out_last_link_reg <= cons_param.is_last || (cons_link_idx == LINK_IDX_W'(MAX_LINKS - 1));
    end
  end

endmodule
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

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // Config Assembly Buffer (224-bit)
  logic          [         223:0]                 asm_buf;
  logic          [LINK_IDX_W-1:0]                 sram_wr_addr;
  logic                                           sram_we_n;  // Active low
  logic          [         223:0]                 sram_wdata;
  logic          [           2:0]                 word_idx;

  // SRAM Interface
  logic                                           sram_re_n;  // Active low
  logic          [         223:0]                 sram_rdata;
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
  fp16_q214_t [           2:0][2:0] R_loc;
  pose_t                            T_operand_left;
  pose_t                            T_next;

  // Output Register Signals
  logic       [LINK_IDX_W-1:0]      out_link_id_reg;
  logic                             out_last_link_reg;

  // =========================================================================
  // Helper Functions
  // =========================================================================
  function automatic link_param_t unpack_link_config(input logic [223:0] raw_packed);
    logic        [31:0] raw[0:6];
    link_param_t        p;
    for (int k = 0; k < 7; k++) raw[k] = raw_packed[k*32+:32];
    p.r00         = raw[0][31:16];
    p.r01         = raw[0][15:0];
    p.r02         = raw[1][31:16];
    p.r10         = raw[1][15:0];
    p.r11         = raw[2][31:16];
    p.r12         = raw[2][15:0];
    p.r20         = raw[3][31:16];
    p.r21         = raw[3][15:0];
    p.r22         = raw[4][31:16];
    p.tx          = raw[4][15:0];
    p.ty          = raw[5][31:16];
    p.tz          = raw[5][15:0];
    p.active      = raw[6][31];
    p.is_last     = raw[6][30];
    p.axis_type   = axis_t'(raw[6][29:28]);
    p.joint_idx   = raw[6][27:24];
    p.invert_axis = raw[6][23];
    return p;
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
    word_idx = cfg_addr_i[4:2];
  end

  // =========================================================================
  // Sequential Logic: Config Memory Write
  // =========================================================================

  // --- sram_we_n ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_we_n <= 1'b1;
    end else begin
      sram_we_n <= 1'b1;
      if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
        if (word_idx == 3'd6) sram_we_n <= 1'b0;
      end
    end
  end

  // --- sram_wr_addr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_wr_addr <= '0;
    end else if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
      if (word_idx == 3'd6) sram_wr_addr <= LINK_IDX_W'((cfg_addr_i - 12'h100) >> 5);
    end
  end

  // --- sram_wdata ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sram_wdata <= '0;
    end else if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
      if (word_idx == 3'd6) sram_wdata <= {cfg_wdata_i, asm_buf[191:0]};
    end
  end

  // --- asm_buf ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      asm_buf <= '0;
    end else if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500)) begin
      asm_buf[word_idx*32+:32] <= cfg_wdata_i;
    end
  end

  // =========================================================================
  // SRAM & Sub-modules
  // =========================================================================
  sram_sp #(
    .DATA_WIDTH(224),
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

  // --- fetched_link_idx ---
  always_ff @(posedge clk) begin
    if (!ser_busy || trig_accept) fetched_link_idx <= link_cnt;
  end

  // --- ser_busy ---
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

  // --- link_cnt ---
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

  // --- Pipeline registers ---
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
  // Trig & Matrix Logic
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
      T_operand_left = '{r00: 16'sh4000, r11: 16'sh4000, r22: 16'sh4000, default: '0};
    else T_operand_left = T_acc;
  end

  always_comb begin
    case (cons_param.axis_type)
      AXIS_X: begin
        R_loc[0][0] = cons_param.r00;
        R_loc[1][0] = cons_param.r10;
        R_loc[2][0] = cons_param.r20;
        R_loc[0][1] = fp16_q214_t'((fp32_q1616_t'(cons_param.r01) * c_comb + fp32_q1616_t'(cons_param.r02) * s_comb) >>> 14);
        R_loc[1][1] = fp16_q214_t'((fp32_q1616_t'(cons_param.r11) * c_comb + fp32_q1616_t'(cons_param.r12) * s_comb) >>> 14);
        R_loc[2][1] = fp16_q214_t'((fp32_q1616_t'(cons_param.r21) * c_comb + fp32_q1616_t'(cons_param.r22) * s_comb) >>> 14);
        R_loc[0][2] = fp16_q214_t'((fp32_q1616_t'(cons_param.r02) * c_comb - fp32_q1616_t'(cons_param.r01) * s_comb) >>> 14);
        R_loc[1][2] = fp16_q214_t'((fp32_q1616_t'(cons_param.r12) * c_comb - fp32_q1616_t'(cons_param.r11) * s_comb) >>> 14);
        R_loc[2][2] = fp16_q214_t'((fp32_q1616_t'(cons_param.r22) * c_comb - fp32_q1616_t'(cons_param.r21) * s_comb) >>> 14);
      end
      AXIS_Y: begin
        R_loc[0][0] = fp16_q214_t'((fp32_q1616_t'(cons_param.r00) * c_comb - fp32_q1616_t'(cons_param.r02) * s_comb) >>> 14);
        R_loc[1][0] = fp16_q214_t'((fp32_q1616_t'(cons_param.r10) * c_comb - fp32_q1616_t'(cons_param.r12) * s_comb) >>> 14);
        R_loc[2][0] = fp16_q214_t'((fp32_q1616_t'(cons_param.r20) * c_comb - fp32_q1616_t'(cons_param.r22) * s_comb) >>> 14);
        R_loc[0][1] = cons_param.r01;
        R_loc[1][1] = cons_param.r11;
        R_loc[2][1] = cons_param.r21;
        R_loc[0][2] = fp16_q214_t'((fp32_q1616_t'(cons_param.r00) * s_comb + fp32_q1616_t'(cons_param.r02) * c_comb) >>> 14);
        R_loc[1][2] = fp16_q214_t'((fp32_q1616_t'(cons_param.r10) * s_comb + fp32_q1616_t'(cons_param.r12) * c_comb) >>> 14);
        R_loc[2][2] = fp16_q214_t'((fp32_q1616_t'(cons_param.r20) * s_comb + fp32_q1616_t'(cons_param.r22) * c_comb) >>> 14);
      end
      AXIS_Z: begin
        R_loc[0][0] = fp16_q214_t'((fp32_q1616_t'(cons_param.r00) * c_comb + fp32_q1616_t'(cons_param.r01) * s_comb) >>> 14);
        R_loc[1][0] = fp16_q214_t'((fp32_q1616_t'(cons_param.r10) * c_comb + fp32_q1616_t'(cons_param.r11) * s_comb) >>> 14);
        R_loc[2][0] = fp16_q214_t'((fp32_q1616_t'(cons_param.r20) * c_comb + fp32_q1616_t'(cons_param.r21) * s_comb) >>> 14);
        R_loc[0][1] = fp16_q214_t'((fp32_q1616_t'(cons_param.r01) * c_comb - fp32_q1616_t'(cons_param.r00) * s_comb) >>> 14);
        R_loc[1][1] = fp16_q214_t'((fp32_q1616_t'(cons_param.r11) * c_comb - fp32_q1616_t'(cons_param.r10) * s_comb) >>> 14);
        R_loc[2][1] = fp16_q214_t'((fp32_q1616_t'(cons_param.r21) * c_comb - fp32_q1616_t'(cons_param.r20) * s_comb) >>> 14);
        R_loc[0][2] = cons_param.r02;
        R_loc[1][2] = cons_param.r12;
        R_loc[2][2] = cons_param.r22;
      end
      default: begin
        R_loc[0][0] = cons_param.r00;
        R_loc[0][1] = cons_param.r01;
        R_loc[0][2] = cons_param.r02;
        R_loc[1][0] = cons_param.r10;
        R_loc[1][1] = cons_param.r11;
        R_loc[1][2] = cons_param.r12;
        R_loc[2][0] = cons_param.r20;
        R_loc[2][1] = cons_param.r21;
        R_loc[2][2] = cons_param.r22;
      end
    endcase
  end

  always_comb begin
    T_next.r00 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r00) * R_loc[0][0] + fp32_q1616_t'(T_operand_left.r01) * R_loc[1][0] + fp32_q1616_t'(T_operand_left.r02) * R_loc[2][0]) >>> 14);
    T_next.r01 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r00) * R_loc[0][1] + fp32_q1616_t'(T_operand_left.r01) * R_loc[1][1] + fp32_q1616_t'(T_operand_left.r02) * R_loc[2][1]) >>> 14);
    T_next.r02 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r00) * R_loc[0][2] + fp32_q1616_t'(T_operand_left.r01) * R_loc[1][2] + fp32_q1616_t'(T_operand_left.r02) * R_loc[2][2]) >>> 14);
    T_next.tx = fp16_q214_t'(fp32_q1616_t'(T_operand_left.tx) + ((fp32_q1616_t'(T_operand_left.r00) * cons_param.tx + fp32_q1616_t'(T_operand_left.r01) * cons_param.ty + fp32_q1616_t'(T_operand_left.r02) * cons_param.tz) >>> 14));
    T_next.r10 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r10) * R_loc[0][0] + fp32_q1616_t'(T_operand_left.r11) * R_loc[1][0] + fp32_q1616_t'(T_operand_left.r12) * R_loc[2][0]) >>> 14);
    T_next.r11 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r10) * R_loc[0][1] + fp32_q1616_t'(T_operand_left.r11) * R_loc[1][1] + fp32_q1616_t'(T_operand_left.r12) * R_loc[2][1]) >>> 14);
    T_next.r12 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r10) * R_loc[0][2] + fp32_q1616_t'(T_operand_left.r11) * R_loc[1][2] + fp32_q1616_t'(T_operand_left.r12) * R_loc[2][2]) >>> 14);
    T_next.ty = fp16_q214_t'(fp32_q1616_t'(T_operand_left.ty) + ((fp32_q1616_t'(T_operand_left.r10) * cons_param.tx + fp32_q1616_t'(T_operand_left.r11) * cons_param.ty + fp32_q1616_t'(T_operand_left.r12) * cons_param.tz) >>> 14));
    T_next.r20 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r20) * R_loc[0][0] + fp32_q1616_t'(T_operand_left.r21) * R_loc[1][0] + fp32_q1616_t'(T_operand_left.r22) * R_loc[2][0]) >>> 14);
    T_next.r21 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r20) * R_loc[0][1] + fp32_q1616_t'(T_operand_left.r21) * R_loc[1][1] + fp32_q1616_t'(T_operand_left.r22) * R_loc[2][1]) >>> 14);
    T_next.r22 = fp16_q214_t'((fp32_q1616_t'(T_operand_left.r20) * R_loc[0][2] + fp32_q1616_t'(T_operand_left.r21) * R_loc[1][2] + fp32_q1616_t'(T_operand_left.r22) * R_loc[2][2]) >>> 14);
    T_next.tz = fp16_q214_t'(fp32_q1616_t'(T_operand_left.tz) + ((fp32_q1616_t'(T_operand_left.r20) * cons_param.tx + fp32_q1616_t'(T_operand_left.r21) * cons_param.ty + fp32_q1616_t'(T_operand_left.r22) * cons_param.tz) >>> 14));
    T_next.link_id = cons_link_idx;
    T_next._padding = 4'd0;
  end

  // =========================================================================
  // Accumulator Update
  // =========================================================================

  // --- T_acc ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      T_acc <= '{r00: 16'sh4000, r11: 16'sh4000, r22: 16'sh4000, default: '0};
    end else if (!soft_rst_n_i) begin
      T_acc <= '{r00: 16'sh4000, r11: 16'sh4000, r22: 16'sh4000, default: '0};
    end else if (cons_valid && !pipe_stall) begin
      T_acc <= T_next;
    end
  end

  // --- acc_valid ---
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

  // --- out_link_id_reg ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_link_id_reg <= '0;
    end else if (!soft_rst_n_i) begin
      out_link_id_reg <= '0;
    end else if (cons_valid && !pipe_stall) begin
      out_link_id_reg <= cons_link_idx;
    end
  end

  // --- out_last_link_reg ---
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

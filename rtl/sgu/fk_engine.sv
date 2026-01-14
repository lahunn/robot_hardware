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
  input  logic                 clk,
  input  logic                 rst_n,
  input  logic                 soft_rst_n_i,
  input  logic                 valid_i,
  output logic                 ready_o,
  input  joint_angles_t        angles_i,
  input  logic                 cfg_we_i,
  input  logic          [11:0] cfg_addr_i,
  input  logic          [31:0] cfg_wdata_i,
  output logic                 pose_valid_o,
  input  logic                 pose_ready_i,
  output pose_t                pose_data_o,
  output logic          [ 3:0] link_id_o,
  output logic                 last_link_o,
  output logic                 is_idle_o
);

  // =========================================================================
  // Internal Type & Parameter Definitions
  // =========================================================================
  localparam int MAX_LINKS_URDF = 16;

  typedef enum logic [1:0] {
    AXIS_X     = 2'b00,
    AXIS_Y     = 2'b01,
    AXIS_Z     = 2'b10,
    AXIS_FIXED = 2'b11
  } axis_t;

  typedef struct packed {
    fp16_q214_t r00,         r01, r02;
    fp16_q214_t r10,         r11, r12;
    fp16_q214_t r20,         r21, r22;
    fp16_q214_t tx,          ty,  tz;
    logic       active;
    logic       is_last;
    axis_t      axis_type;
    logic [3:0] joint_idx;
    logic       invert_axis;
  } link_param_t;

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // Config Memory
  logic          [ 31:0]      urdf_mem            [0:255];

  // Input FIFO Signals
  logic                       in_fifo_full;
  logic                       in_fifo_empty;
  logic                       in_fifo_re;
  logic          [111:0]      in_fifo_rdata;
  logic          [  4:0]      fifo_count;
  joint_angles_t              current_pose_angles;

  // Serializer Signals
  logic          [  3:0]      link_cnt;
  logic                       ser_busy;
  logic                       pipe_stall;
  link_param_t                ser_param;
  logic          [ 15:0]      trig_theta_in;

  // Pipeline Delay Signals
  logic          [  4:0][3:0] pipe_link_idx;
  logic          [  4:0]      pipe_valid;

  // Trig Unit Signals
  logic signed [15:0] trig_s_out, trig_c_out;
  logic              trig_ready_out;
  logic              trig_valid_out;

  // Consumer/Matrix Signals
  link_param_t       cons_param;
  logic              cons_valid;
  logic        [3:0] cons_link_idx;
  pose_t             T_acc;
  logic              acc_valid;

  // Matrix Math Signals
  fp16_q214_t s_comb, c_comb;
  fp16_q214_t [2:0][2:0] R_loc;
  pose_t                 T_operand_left;
  pose_t                 T_next;

  // Output Register Signals
  logic       [3:0]      out_link_id_reg;
  logic                  out_last_link_reg;

  // =========================================================================
  // Helper Functions
  // =========================================================================
  function automatic link_param_t read_link_config(input logic [3:0] idx);
    logic        [31:0] raw            [0:7];
    link_param_t        p;
    int                 base = idx * 8;
    for (int k = 0; k < 8; k++) raw[k] = urdf_mem[base+k];
    p.r00         = raw[0][31:16];
    p.r01         = raw[0][15:0];
    p.r02         = raw[1][31:16];
    p.r10         = raw[1][15:0];
    p.r11         = raw[2][31:16];
    p.r12         = raw[2][15:0];
    p.r20         = raw[3][31:16];
    p.r21         = raw[3][15:0];
    p.r22         = raw[4][31:16];
    p.tx          = raw[5][31:16];
    p.ty          = raw[5][15:0];
    p.tz          = raw[6][31:16];
    p.active      = raw[7][31];
    p.is_last     = raw[7][30];
    p.axis_type   = axis_t'(raw[7][29:28]);
    p.joint_idx   = raw[7][27:24];
    p.invert_axis = raw[7][23];
    return p;
  endfunction

  // =========================================================================
  // Combinational Logic: Config Memory & Assignments
  // =========================================================================
  assign current_pose_angles = in_fifo_rdata;
  assign ready_o             = !in_fifo_full;
  assign in_fifo_re          = (ser_busy && !pipe_stall && (ser_param.is_last || link_cnt == 4'(MAX_LINKS_URDF - 1)));
  assign ser_param           = read_link_config(link_cnt);

  assign cons_valid          = pipe_valid[4];
  assign cons_link_idx       = pipe_link_idx[4];
  assign cons_param          = read_link_config(cons_link_idx);

  assign s_comb              = trig_s_out;
  assign c_comb              = trig_c_out;
  assign pipe_stall          = acc_valid && !pose_ready_i;
  assign pose_valid_o        = acc_valid;
  assign pose_data_o         = T_acc;
  assign link_id_o           = out_link_id_reg;
  assign last_link_o         = out_last_link_reg;
  assign is_idle_o           = in_fifo_empty && !ser_busy && !acc_valid;

  // =========================================================================
  // Sequential Logic: Config Memory Write
  // =========================================================================
  always_ff @(posedge clk) begin
    if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h500))
      urdf_mem[8'((cfg_addr_i-12'h100)>>2)] <= cfg_wdata_i;
  end

  // =========================================================================
  // Sub-module Instantiation: Input FIFO
  // =========================================================================
  sync_fifo #(
    .WIDTH(112),
    .DEPTH(16)
  ) u_input_fifo (
    .clk  (clk),
    .rst_n(rst_n),
    .flush(~soft_rst_n_i),
    .we   (valid_i),
    .wdata(angles_i),
    .full (in_fifo_full),
    .re   (in_fifo_re),
    .rdata(in_fifo_rdata),
    .empty(in_fifo_empty),
    .count(fifo_count)
  );

  // =========================================================================
  // Sub-module Instantiation: Trig Unit
  // =========================================================================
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
  // Sequential Logic: Serializer FSM
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ser_busy <= 1'b0;
      link_cnt <= 0;
    end else if (!soft_rst_n_i) begin
      ser_busy <= 1'b0;
      link_cnt <= 0;
    end else begin
      if (!pipe_stall) begin
        if (!ser_busy) begin
          if (!in_fifo_empty) begin
            ser_busy <= 1'b1;
            link_cnt <= 0;
          end
        end else begin
          if (ser_param.is_last || link_cnt == 4'(MAX_LINKS_URDF - 1)) begin
            if (fifo_count > 5'd1) begin
              link_cnt <= 0;
              ser_busy <= 1'b1;
            end else begin
              link_cnt <= 0;
              ser_busy <= 1'b0;
            end
          end else begin
            link_cnt <= link_cnt + 1;
          end
        end
      end
    end
  end

  // =========================================================================
  // Sequential Logic: Pipeline Shift Registers
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      pipe_valid    <= 5'd0;
      pipe_link_idx <= '0;
    end else if (!soft_rst_n_i) begin
      pipe_valid    <= 5'd0;
      pipe_link_idx <= '0;
    end else if (!pipe_stall) begin
      pipe_valid    <= {pipe_valid[3:0], ser_busy};
      pipe_link_idx <= {pipe_link_idx[3:0], link_cnt};
    end
  end

  // =========================================================================
  // Combinational Logic: Trig Input Selection
  // =========================================================================
  always_comb begin
    if (ser_busy && ser_param.active && ser_param.axis_type != AXIS_FIXED) begin
      if (ser_param.invert_axis) begin
        trig_theta_in = -signed'(current_pose_angles.angles[ser_param.joint_idx]);
      end else begin
        trig_theta_in = current_pose_angles.angles[ser_param.joint_idx];
      end
    end else begin
      trig_theta_in = 16'd0;
    end
  end

  // =========================================================================
  // Combinational Logic: Identity vs Accumulator Selection
  // =========================================================================
  always_comb begin
    if (cons_link_idx == 0) begin
      T_operand_left = '{r00: 16'sh4000, r11: 16'sh4000, r22: 16'sh4000, default: '0};
    end else begin
      T_operand_left = T_acc;
    end
  end

  // =========================================================================
  // Combinational Logic: Local Rotation Matrix Construction
  // =========================================================================
  always_comb begin
    case (cons_param.axis_type)
      AXIS_X: begin
        R_loc[0][0] = cons_param.r00;
        R_loc[1][0] = cons_param.r10;
        R_loc[2][0] = cons_param.r20;
        R_loc[0][1] = fp16_q214_t'(($signed(32'($signed(cons_param.r01))) * $signed(c_comb) +
                                    $signed(32'($signed(cons_param.r02))) * $signed(s_comb)) >>> 14);
        R_loc[1][1] = fp16_q214_t'(($signed(32'($signed(cons_param.r11))) * $signed(c_comb) +
                                    $signed(32'($signed(cons_param.r12))) * $signed(s_comb)) >>> 14);
        R_loc[2][1] = fp16_q214_t'(($signed(32'($signed(cons_param.r21))) * $signed(c_comb) +
                                    $signed(32'($signed(cons_param.r22))) * $signed(s_comb)) >>> 14);
        R_loc[0][2] = fp16_q214_t'(($signed(32'($signed(cons_param.r02))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r01))) * $signed(s_comb)) >>> 14);
        R_loc[1][2] = fp16_q214_t'(($signed(32'($signed(cons_param.r12))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r11))) * $signed(s_comb)) >>> 14);
        R_loc[2][2] = fp16_q214_t'(($signed(32'($signed(cons_param.r22))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r21))) * $signed(s_comb)) >>> 14);
      end
      AXIS_Y: begin
        R_loc[0][0] = fp16_q214_t'(($signed(32'($signed(cons_param.r00))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r02))) * $signed(s_comb)) >>> 14);
        R_loc[1][0] = fp16_q214_t'(($signed(32'($signed(cons_param.r10))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r12))) * $signed(s_comb)) >>> 14);
        R_loc[2][0] = fp16_q214_t'(($signed(32'($signed(cons_param.r20))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r22))) * $signed(s_comb)) >>> 14);
        R_loc[0][1] = cons_param.r01;
        R_loc[1][1] = cons_param.r11;
        R_loc[2][1] = cons_param.r21;
        R_loc[0][2] = fp16_q214_t'(($signed(32'($signed(cons_param.r00))) * $signed(s_comb) +
                                    $signed(32'($signed(cons_param.r02))) * $signed(c_comb)) >>> 14);
        R_loc[1][2] = fp16_q214_t'(($signed(32'($signed(cons_param.r10))) * $signed(s_comb) +
                                    $signed(32'($signed(cons_param.r12))) * $signed(c_comb)) >>> 14);
        R_loc[2][2] = fp16_q214_t'(($signed(32'($signed(cons_param.r20))) * $signed(s_comb) +
                                    $signed(32'($signed(cons_param.r22))) * $signed(c_comb)) >>> 14);
      end
      AXIS_Z: begin
        R_loc[0][0] = fp16_q214_t'(($signed(32'($signed(cons_param.r00))) * $signed(c_comb) +
                                    $signed(32'($signed(cons_param.r01))) * $signed(s_comb)) >>> 14);
        R_loc[1][0] = fp16_q214_t'(($signed(32'($signed(cons_param.r10))) * $signed(c_comb) +
                                    $signed(32'($signed(cons_param.r11))) * $signed(s_comb)) >>> 14);
        R_loc[2][0] = fp16_q214_t'(($signed(32'($signed(cons_param.r20))) * $signed(c_comb) +
                                    $signed(32'($signed(cons_param.r21))) * $signed(s_comb)) >>> 14);
        R_loc[0][1] = fp16_q214_t'(($signed(32'($signed(cons_param.r01))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r00))) * $signed(s_comb)) >>> 14);
        R_loc[1][1] = fp16_q214_t'(($signed(32'($signed(cons_param.r11))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r10))) * $signed(s_comb)) >>> 14);
        R_loc[2][1] = fp16_q214_t'(($signed(32'($signed(cons_param.r21))) * $signed(c_comb) -
                                    $signed(32'($signed(cons_param.r20))) * $signed(s_comb)) >>> 14);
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

  // =========================================================================
  // Combinational Logic: Matrix Multiplication
  // =========================================================================
  always_comb begin
    T_next.r00 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r00))) * $signed(R_loc[0][0]) +
                               $signed(32'($signed(T_operand_left.r01))) * $signed(R_loc[1][0]) +
                               $signed(32'($signed(T_operand_left.r02))) * $signed(R_loc[2][0])) >>> 14);
    T_next.r01 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r00))) * $signed(R_loc[0][1]) +
                               $signed(32'($signed(T_operand_left.r01))) * $signed(R_loc[1][1]) +
                               $signed(32'($signed(T_operand_left.r02))) * $signed(R_loc[2][1])) >>> 14);
    T_next.r02 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r00))) * $signed(R_loc[0][2]) +
                               $signed(32'($signed(T_operand_left.r01))) * $signed(R_loc[1][2]) +
                               $signed(32'($signed(T_operand_left.r02))) * $signed(R_loc[2][2])) >>> 14);
    T_next.tx = fp16_q214_t'($signed(32'($signed(T_operand_left.tx))) +
                             (($signed(32'($signed(T_operand_left.r00))) * $signed(cons_param.tx) +
                               $signed(32'($signed(T_operand_left.r01))) * $signed(cons_param.ty) +
                               $signed(32'($signed(T_operand_left.r02))) * $signed(cons_param.tz)) >>> 14));

    T_next.r10 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r10))) * $signed(R_loc[0][0]) +
                               $signed(32'($signed(T_operand_left.r11))) * $signed(R_loc[1][0]) +
                               $signed(32'($signed(T_operand_left.r12))) * $signed(R_loc[2][0])) >>> 14);
    T_next.r11 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r10))) * $signed(R_loc[0][1]) +
                               $signed(32'($signed(T_operand_left.r11))) * $signed(R_loc[1][1]) +
                               $signed(32'($signed(T_operand_left.r12))) * $signed(R_loc[2][1])) >>> 14);
    T_next.r12 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r10))) * $signed(R_loc[0][2]) +
                               $signed(32'($signed(T_operand_left.r11))) * $signed(R_loc[1][2]) +
                               $signed(32'($signed(T_operand_left.r12))) * $signed(R_loc[2][2])) >>> 14);
    T_next.ty = fp16_q214_t'($signed(32'($signed(T_operand_left.ty))) +
                             (($signed(32'($signed(T_operand_left.r10))) * $signed(cons_param.tx) +
                               $signed(32'($signed(T_operand_left.r11))) * $signed(cons_param.ty) +
                               $signed(32'($signed(T_operand_left.r12))) * $signed(cons_param.tz)) >>> 14));

    T_next.r20 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r20))) * $signed(R_loc[0][0]) +
                               $signed(32'($signed(T_operand_left.r21))) * $signed(R_loc[1][0]) +
                               $signed(32'($signed(T_operand_left.r22))) * $signed(R_loc[2][0])) >>> 14);
    T_next.r21 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r20))) * $signed(R_loc[0][1]) +
                               $signed(32'($signed(T_operand_left.r21))) * $signed(R_loc[1][1]) +
                               $signed(32'($signed(T_operand_left.r22))) * $signed(R_loc[2][1])) >>> 14);
    T_next.r22 = fp16_q214_t'(($signed(32'($signed(T_operand_left.r20))) * $signed(R_loc[0][2]) +
                               $signed(32'($signed(T_operand_left.r21))) * $signed(R_loc[1][2]) +
                               $signed(32'($signed(T_operand_left.r22))) * $signed(R_loc[2][2])) >>> 14);
    T_next.tz = fp16_q214_t'($signed(32'($signed(T_operand_left.tz))) +
                             (($signed(32'($signed(T_operand_left.r20))) * $signed(cons_param.tx) +
                               $signed(32'($signed(T_operand_left.r21))) * $signed(cons_param.ty) +
                               $signed(32'($signed(T_operand_left.r22))) * $signed(cons_param.tz)) >>> 14));
    T_next.link_id = cons_link_idx;
    T_next._padding = 4'd0;
  end

  // =========================================================================
  // Sequential Logic: Accumulator Update
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      T_acc             <= '{r00: 16'sh4000, r11: 16'sh4000, r22: 16'sh4000, default: '0};
      acc_valid         <= 1'b0;
      out_link_id_reg   <= 4'd0;
      out_last_link_reg <= 1'b0;
    end else if (!soft_rst_n_i) begin
      T_acc             <= '{r00: 16'sh4000, r11: 16'sh4000, r22: 16'sh4000, default: '0};
      acc_valid         <= 1'b0;
      out_link_id_reg   <= 4'd0;
      out_last_link_reg <= 1'b0;
    end else begin
      if (acc_valid && pose_ready_i) begin
        acc_valid <= 1'b0;
      end

      if (cons_valid && !pipe_stall) begin
        T_acc             <= T_next;
        acc_valid         <= 1'b1;
        out_link_id_reg   <= cons_link_idx;
        out_last_link_reg <= cons_param.is_last || (cons_link_idx == 4'(MAX_LINKS_URDF - 1));
      end
    end
  end

endmodule

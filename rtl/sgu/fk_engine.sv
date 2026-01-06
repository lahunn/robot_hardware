// Implementation Stage: Functional
// =============================================================================
// File: fk_engine.sv
// Description: Forward Kinematics Engine (DH-based recursive multiplier)
// Notes:
// - Computes T_0^i = T_0^{i-1} * T_{i-1}^i recursively.
// - Peak throughput: 1 Link Pose per cycle after setup.
// - Latency: 1 cycle per matrix multiplication.
// - Decoupled from SGU via Double Buffering (Pose Buffer).
// =============================================================================

`timescale 1ns / 1ps

module fk_engine
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Input Interface (Joint Angles batch)
  input  logic          valid_i,
  output logic          ready_o,
  input  joint_angles_t angles_i,

  // Configuration Interface (DH Parameters)
  // Mapped to 0x100 - 0x17F relative to SGU base
  input logic        cfg_we_i,
  input logic [11:0] cfg_addr_i,
  input logic [31:0] cfg_wdata_i,

  // Output Interface (Stream of Poses to SGU)
  output logic  pose_valid_o,
  input  logic  pose_ready_i,
  output pose_t pose_data_o
);

  // -------------------------------------------------------------------------
  // 1. Internal Types and Signal Declarations
  // -------------------------------------------------------------------------

  // DH Parameter Types
  typedef struct packed {
    fp16_q214_t a;
    fp16_q214_t d;
    fp16_q214_t sin_alpha;
    fp16_q214_t cos_alpha;
  } dh_param_t;

  // FSM States
  typedef enum logic [1:0] {
    IDLE,
    RUN,
    DONE
  } state_t;

  // Configuration and Buffering
  joint_angles_t                 current_angles;
  dh_param_t     [MAX_LINKS-1:0] dh_table;
  pose_t         [MAX_LINKS-1:0] pose_buffer;
  logic          [MAX_LINKS-1:0] pose_buffer_valid;

  // FSM and Counters
  state_t                        state;
  logic          [          3:0] feed_cnt;
  logic          [          3:0] wait_cnt;
  logic          [          3:0] local_gen_cnt;  // Stage 6 counter
  logic          [          3:0] calc_cnt;  // Stage 7 counter
  logic          [          2:0] link_idx;  // Used for combinatorial routing
  logic          [          2:0] rd_ptr;  // Output read pointer

  // Trigonometry Unit Signals
  logic          [         15:0] trig_theta;
  logic          [         15:0] trig_sin;
  logic          [         15:0] trig_cos;

  // Recursive Matrix Logic Signals
  pose_t                         T_accum;
  pose_t                         T_local;  // Registered local transform (Stage 6)
  pose_t                         T_next;  // Combinatorial result (Stage 7)

  // Temporary variables for DH/Trig mix
  fp16_q214_t s, c, sa, ca;
  dh_param_t curr_dh;

  // -------------------------------------------------------------------------
  // 2. Configuration Logic
  // -------------------------------------------------------------------------
  // Mapped to 0x100 - 0x17F relative to SGU base
  always_ff @(posedge clk) begin
    if (cfg_we_i && (cfg_addr_i >= 12'h100) && (cfg_addr_i < 12'h180)) begin
      logic [3:0] l_idx;
      logic       w_sel;

      // Addr format: 0x1 [Link:4] [Word:1] [Byte:2]
      l_idx = cfg_addr_i[6:3];
      w_sel = cfg_addr_i[2];

      if (!w_sel) begin
        dh_table[l_idx].a <= cfg_wdata_i[31:16];
        dh_table[l_idx].d <= cfg_wdata_i[15:0];
      end else begin
        dh_table[l_idx].sin_alpha <= cfg_wdata_i[31:16];
        dh_table[l_idx].cos_alpha <= cfg_wdata_i[15:0];
      end
    end
  end

  // -------------------------------------------------------------------------
  // 3. Trigonometry Unit Integration
  // -------------------------------------------------------------------------
  sin_cos_poly u_trig (
    .clk    (clk),
    .rst_n  (rst_n),
    .theta_i(trig_theta),
    .sin_o  (trig_sin),
    .cos_o  (trig_cos)
  );

  // Trig Input Selection
  always_comb begin
    if (state == RUN && feed_cnt < JOINT_DOF) trig_theta = current_angles.angles[feed_cnt];
    else trig_theta = '0;
  end

  // -------------------------------------------------------------------------
  // 4. T_local Generation (Pipeline Stage 6)
  // -------------------------------------------------------------------------
  // T = [ c  -s*ca   s*sa   a ]
  //     [ s   c*ca  -c*sa   0 ]
  //     [ 0   sa     ca     d ]
  //     [ 0   0      0      1 ]
  always_ff @(posedge clk) begin
    if (state == RUN) begin
      // This stage runs when wait_cnt >= 5 (valid sin/cos available)
      curr_dh = dh_table[local_gen_cnt[2:0]];
      s       = trig_sin;
      c       = trig_cos;
      sa      = curr_dh.sin_alpha;
      ca      = curr_dh.cos_alpha;

      // Row 0
      T_local.r00      <= c;
      T_local.r01      <= -((32'(s) * ca) >>> 14);
      T_local.r02      <= ((32'(s) * sa) >>> 14);
      T_local.tx       <= ((32'(curr_dh.a) * c) >>> 14);

      // Row 1
      T_local.r10      <= s;
      T_local.r11      <= ((32'(c) * ca) >>> 14);
      T_local.r12      <= -((32'(c) * sa) >>> 14);
      T_local.ty       <= ((32'(curr_dh.a) * s) >>> 14);

      // Row 2
      T_local.r20      <= '0;
      T_local.r21      <= sa;
      T_local.r22      <= ca;
      T_local.tz       <= curr_dh.d;

      T_local.link_id  <= 4'(local_gen_cnt);
      T_local._padding <= '0;
    end
  end

  // -------------------------------------------------------------------------
  // 5. Recursive Matrix Multiply Logic (Pipeline Stage 7)
  // -------------------------------------------------------------------------
  // Link Index for T_local logic (must match calc_cnt)
  assign link_idx = calc_cnt[2:0];

  always_comb begin
    // --- T_next = T_accum * T_local ---
    // Rotation: R_next = R_accum * R_local
    T_next.r00 = (32'(T_accum.r00)*T_local.r00 + 32'(T_accum.r01)*T_local.r10 + 32'(T_accum.r02)*T_local.r20) >>> 14;
    T_next.r01 = (32'(T_accum.r00)*T_local.r01 + 32'(T_accum.r01)*T_local.r11 + 32'(T_accum.r02)*T_local.r21) >>> 14;
    T_next.r02 = (32'(T_accum.r00)*T_local.r02 + 32'(T_accum.r01)*T_local.r12 + 32'(T_accum.r02)*T_local.r22) >>> 14;

    T_next.r10 = (32'(T_accum.r10)*T_local.r00 + 32'(T_accum.r11)*T_local.r10 + 32'(T_accum.r12)*T_local.r20) >>> 14;
    T_next.r11 = (32'(T_accum.r10)*T_local.r01 + 32'(T_accum.r11)*T_local.r11 + 32'(T_accum.r12)*T_local.r21) >>> 14;
    T_next.r12 = (32'(T_accum.r10)*T_local.r02 + 32'(T_accum.r11)*T_local.r12 + 32'(T_accum.r12)*T_local.r22) >>> 14;

    T_next.r20 = (32'(T_accum.r20)*T_local.r00 + 32'(T_accum.r21)*T_local.r10 + 32'(T_accum.r22)*T_local.r20) >>> 14;
    T_next.r21 = (32'(T_accum.r20)*T_local.r01 + 32'(T_accum.r21)*T_local.r11 + 32'(T_accum.r22)*T_local.r21) >>> 14;
    T_next.r22 = (32'(T_accum.r20)*T_local.r02 + 32'(T_accum.r21)*T_local.r12 + 32'(T_accum.r22)*T_local.r22) >>> 14;

    // Translation: t_next = R_accum * t_local + t_accum
    T_next.tx = ((32'(T_accum.r00)*T_local.tx + 32'(T_accum.r01)*T_local.ty + 32'(T_accum.r02)*T_local.tz) >>> 14) + T_accum.tx;
    T_next.ty = ((32'(T_accum.r10)*T_local.tx + 32'(T_accum.r11)*T_local.ty + 32'(T_accum.r12)*T_local.tz) >>> 14) + T_accum.ty;
    T_next.tz = ((32'(T_accum.r20)*T_local.tx + 32'(T_accum.r21)*T_local.ty + 32'(T_accum.r22)*T_local.tz) >>> 14) + T_accum.tz;

    T_next.link_id = link_idx;
    T_next._padding = '0;
  end

  // -------------------------------------------------------------------------
  // 6. Control FSM & Output Logic
  // -------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state             <= IDLE;
      feed_cnt          <= '0;
      wait_cnt          <= '0;
      local_gen_cnt     <= '0;
      calc_cnt          <= '0;
      T_accum           <= '0;
      pose_buffer       <= '{default: '0};
      pose_buffer_valid <= '0;
      ready_o           <= 1'b1;
      rd_ptr            <= '0;
    end else begin
      // Read Logic (Always active)
      if (pose_valid_o && pose_ready_i) begin
        rd_ptr                    <= rd_ptr + 1;
        pose_buffer_valid[rd_ptr] <= 1'b0;
      end

      case (state)
        IDLE: begin
          ready_o <= 1'b1;
          if (valid_i) begin
            current_angles    <= angles_i;
            state             <= RUN;
            ready_o           <= 1'b0;
            feed_cnt          <= '0;
            wait_cnt          <= '0;
            local_gen_cnt     <= '0;
            calc_cnt          <= '0;
            rd_ptr            <= '0;
            pose_buffer_valid <= '0;

            // Initialize T_accum to Identity
            T_accum           <= '0;
            T_accum.r00       <= 16'h4000;
            T_accum.r11       <= 16'h4000;
            T_accum.r22       <= 16'h4000;
            $display("[FK_RTL] IDLE -> RUN. Got Valid Task.");
          end
        end

        RUN: begin
          // 1. Feeding Phase (0..6)
          if (feed_cnt < JOINT_DOF) begin
            feed_cnt <= feed_cnt + 1;
          end

          // 2. Pipeline Wait (Latency compensation)
          if (wait_cnt < 6) begin
            wait_cnt <= wait_cnt + 1;
          end

          // 2.5 Local Gen Stage (Starts at Cycle 5, when SinCos valid)
          if (wait_cnt >= 5) begin
            if (local_gen_cnt < JOINT_DOF) begin
              local_gen_cnt <= local_gen_cnt + 1;
            end
          end

          // 3. Calculation Phase (Starts at Cycle 6, when T_local valid)
          if (wait_cnt >= 6) begin
            if (calc_cnt < JOINT_DOF) begin
              T_accum                     <= T_next;
              pose_buffer[calc_cnt]       <= T_next;
              pose_buffer_valid[calc_cnt] <= 1'b1;
              $display("[FK_RTL] Calc Link %0d Done. Validating Buffer.", calc_cnt);
              calc_cnt <= calc_cnt + 1;
            end else begin
              state <= DONE;
              $display("[FK_RTL] All Links Done -> DONE State.");
            end
          end
        end

        DONE: begin
          if (pose_buffer_valid == '0) begin
            state <= IDLE;
            $display("[FK_RTL] All Read (Buffer Empty) -> IDLE.");
          end
        end
      endcase
    end
  end

  // Streaming Output
  assign pose_data_o  = pose_buffer[rd_ptr];
  assign pose_valid_o = pose_buffer_valid[rd_ptr];

endmodule

// Implementation Stage: Functional
// =============================================================================
// File: cdu_core.sv
// Description: CDU Core - DFS Octree Traversal Engine
// Project: S-COPU Hardware Accelerator
// Notes:
// - Implements Stack-based DFS for Linear Octree.
// - Max depth = 6, Stack depth = 8 (one entry per level).
// - Sequential child testing to minimize ALU area.
// =============================================================================

`timescale 1ns / 1ps

module cdu_core
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,

  // Dispatcher Interface
  input  logic      task_valid_i,
  input  cdu_task_t task_payload_i,
  output logic      task_ready_o,

  // Result Collector Interface
  output logic        result_valid_o,
  output cdu_result_t result_payload_o,
  input  logic        result_ready_i,

  // DEM Interface (SRAM)
  output logic         [7:0] dem_addr_o,
  output logic               dem_re_o,
  input  octree_node_t       dem_rdata_i
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================

  // -------------------------------------------------------------------------
  // FSM States
  // -------------------------------------------------------------------------
  typedef enum logic [3:0] {
    S_IDLE,
    S_INIT_ROOT,
    S_FETCH_DEM,
    S_WAIT_DEM,
    S_ITER_CHILDREN,
    S_WAIT_ALU,
    S_CHECK_RESULT,
    S_DESCEND,
    S_BACKTRACK,
    S_REPORT
  } state_t;

  state_t state, next_state;

  // -------------------------------------------------------------------------
  // Stack & Traversal Context
  // -------------------------------------------------------------------------

  cdu_stack_entry_t   stack                                                [CDU_STACK_DEPTH-1:0];
  logic         [3:0] sp;  // Stack Pointer (4-bit to include overflow bit)
  cdu_stack_entry_t   curr;  // Current Traversal State
  cdu_task_t          task_reg;
  logic               is_collision;

  // Stack/Index Helper Signals
  logic [2:0] sp_idx, sp_dec_idx;
  logic  [3:0] sp_dec;
  logic  [3:0] active_child_idx;
  // active_popcount removed (unused)
  logic  [1:0] active_status;
  logic  [3:0] last_child_idx;

  // -------------------------------------------------------------------------
  // ALU & Geometry Computation
  // -------------------------------------------------------------------------
  logic        alu_start;
  aabb_t       alu_aabb;
  logic        alu_done;
  logic        alu_intersect;

  // =========================================================================
  // Assign Statements for Derived Signals
  // =========================================================================
  assign active_child_idx = curr.next_child_idx;
  // active_popcount assignment removed
  assign active_status    = curr.node_data.child_status[active_child_idx[2:0]*2+:2];
  assign last_child_idx   = curr.next_child_idx - 4'd1;
  assign sp_idx           = sp[2:0];
  assign sp_dec           = sp - 4'd1;
  assign sp_dec_idx       = sp_dec[2:0];

  // =========================================================================
  // Sub-module Instantiation
  // =========================================================================
  intersection_unit i_alu (
    .clk        (clk),
    .rst_n      (rst_n),
    .start_i    (alu_start),
    .sphere_cx  (task_reg.cx),
    .sphere_cy  (task_reg.cy),
    .sphere_cz  (task_reg.cz),
    .sphere_r2  (task_reg.radius_sq),
    .aabb_i     (alu_aabb),
    .done_o     (alu_done),
    .intersect_o(alu_intersect)
  );

  // =========================================================================
  // Helper Functions
  // =========================================================================
  function automatic fp16_q214_t get_center_off(fp16_q214_t parent_c, logic [2:0] level, logic bit_v);
    fp16_q214_t step;
    step = OCTREE_STEP_LUT[level];
    return bit_v ? (parent_c + step) : (parent_c - step);
  endfunction
  // =========================================================================
  // FSM Sequential Logic (3-Segment / Separate Datapath)
  // =========================================================================

  // synthesis translate_off
  always_ff @(posedge clk) begin
    if (state != next_state) begin
        $display("[CDU_DEBUG] T=%0t State: %s -> %s | SP=%d Level=%d NodeAddr=%h Status=%b Valid=%b", 
                 $time, state.name(), next_state.name(), sp, curr.level, curr.node_addr, active_status, task_valid_i);
    end
    if (state == S_IDLE && task_valid_i && task_ready_o) begin
        $display("[CDU_DEBUG] %m T=%0t New Task: Sphere=%d Link=%d R2=%h Pos=(%h, %h, %h)", 
                 $time, task_payload_i.sphere_idx, task_payload_i.link_id, task_payload_i.radius_sq,
                 task_payload_i.cx, task_payload_i.cy, task_payload_i.cz);
    end
    if (state == S_CHECK_RESULT && alu_intersect) begin
        $display("[CDU_DEBUG] T=%0t INTERSECT! Level=%d Status=%b", $time, curr.level, active_status);
    end
  end
  // synthesis translate_on

  // 1. State Register
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) state <= S_IDLE;
    else if (!soft_rst_n_i) state <= S_IDLE;
    else state <= next_state;
  end

  // 2. Stack Pointer (sp)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sp <= 4'd0;
    end else if (!soft_rst_n_i) begin
      sp <= 4'd0;
    end else begin
      if (state == S_IDLE && task_valid_i && task_ready_o) begin
        sp <= 4'd0;
      end else if (state == S_DESCEND) begin
        sp <= sp + 4'd1;
      end else if (state == S_BACKTRACK && sp > 4'd0) begin
        sp <= sp - 4'd1;
      end
    end
  end

  // 3. Task Register (task_reg)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      task_reg <= '0;
    end else if (!soft_rst_n_i) begin
      task_reg <= '0;
    end else begin
      if (state == S_IDLE && task_valid_i && task_ready_o) begin
        task_reg <= task_payload_i;
      end
    end
  end

  // 4. Collision Result (is_collision)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      is_collision <= 1'b0;
    end else if (!soft_rst_n_i) begin
      is_collision <= 1'b0;
    end else begin
      if (state == S_IDLE && task_valid_i && task_ready_o) begin
        is_collision <= 1'b0;
      end else if (state == S_CHECK_RESULT && alu_intersect) begin
        if (active_status == 2'b10 || curr.level >= 3'd5) begin
          is_collision <= 1'b1;
        end
      end else if (state == S_REPORT && result_valid_o && result_ready_i) begin
        is_collision <= 1'b0;
      end
    end
  end

  // 5. Current Context (curr)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      curr <= '0;
    end else if (!soft_rst_n_i) begin
      curr <= '0;
    end else begin
      case (state)
        S_INIT_ROOT: begin
          curr <= '{
              node_addr: 8'h0,
              cx: 16'sd0,
              cy: 16'sd0,
              cz: 16'sd0,
              level: 3'd0,
              next_child_idx: 4'd0,
              popcount_offset: 4'd0,
              node_data: '0
          };
        end
        S_WAIT_DEM: begin
          curr.node_data <= dem_rdata_i;
        end
        S_CHECK_RESULT: begin
          if (active_status == 2'b01) begin
            curr.popcount_offset <= curr.popcount_offset + 4'd1;
          end
          curr.next_child_idx <= curr.next_child_idx + 4'd1;
        end
        S_DESCEND: begin
          curr.node_addr       <= curr.node_data.child_base_idx + 8'(curr.popcount_offset - 4'd1);
          curr.cx              <= get_center_off(curr.cx, curr.level, last_child_idx[0]);
          curr.cy              <= get_center_off(curr.cy, curr.level, last_child_idx[1]);
          curr.cz              <= get_center_off(curr.cz, curr.level, last_child_idx[2]);
          curr.level           <= curr.level + 3'd1;
          curr.next_child_idx  <= 4'd0;
          curr.popcount_offset <= 4'd0;
        end
        S_BACKTRACK: begin
          if (sp > 4'd0) begin
            curr <= stack[sp_dec_idx];
          end
        end
        default: ;
      endcase
    end
  end

  // 6. Stack Memory (stack) - No Reset
  always_ff @(posedge clk) begin
    if (state == S_DESCEND) begin
      stack[sp_idx] <= curr;
    end
  end

  // Next State Logic
  always_comb begin
    next_state = state;
    case (state)
      S_IDLE:      if (task_valid_i && task_ready_o) next_state = S_INIT_ROOT;
      S_INIT_ROOT: next_state = S_FETCH_DEM;
      S_FETCH_DEM: next_state = S_WAIT_DEM;
      S_WAIT_DEM:  next_state = S_ITER_CHILDREN;

      S_ITER_CHILDREN: begin
        if (active_child_idx >= 4'd8) begin
          next_state = (sp == 4'd0) ? S_REPORT : S_BACKTRACK;
        end else begin
          if (active_status == 2'b00) begin
            next_state = S_CHECK_RESULT;  // Just increment idx
          end else begin
            next_state = S_WAIT_ALU;
          end
        end
      end

      S_WAIT_ALU: if (alu_done) next_state = S_CHECK_RESULT;

      S_CHECK_RESULT: begin
        if (alu_intersect && (active_status == 2'b10 || curr.level >= 3'd5)) next_state = S_REPORT;
        else if (alu_intersect && active_status == 2'b01) next_state = S_DESCEND;
        else next_state = S_ITER_CHILDREN;
      end

      S_DESCEND:   next_state = S_FETCH_DEM;
      S_BACKTRACK: next_state = S_ITER_CHILDREN;
      S_REPORT:    if (result_ready_i) next_state = S_IDLE;
      default:     next_state = S_IDLE;
    endcase
  end

  // =========================================================================
  // Output Assignments & ALU Control Logic
  // =========================================================================
  assign task_ready_o                = (state == S_IDLE);
  assign dem_addr_o                  = curr.node_addr;
  assign dem_re_o                    = (state == S_FETCH_DEM);
  assign result_valid_o              = (state == S_REPORT);
  assign result_payload_o.collision  = is_collision;
  assign result_payload_o.sphere_idx = task_reg.sphere_idx;
  assign result_payload_o.cx         = task_reg.cx;
  assign result_payload_o.cy         = task_reg.cy;
  assign result_payload_o.cz         = task_reg.cz;

  // ALU Combinational Control
  always_comb begin
    // Default values to avoid latches
    alu_start = 1'b0;
    alu_aabb  = '0;

    begin
      fp16_q214_t cx_c, cy_c, cz_c, h_c;
      cx_c = 16'sd0;
      cy_c = 16'sd0;
      cz_c = 16'sd0;
      h_c  = 16'sd0;

      if (state == S_ITER_CHILDREN || state == S_WAIT_ALU) begin
        alu_start      = (active_child_idx < 4'd8) && (active_status != 2'b00);

        cx_c           = get_center_off(curr.cx, curr.level, active_child_idx[0]);
        cy_c           = get_center_off(curr.cy, curr.level, active_child_idx[1]);
        cz_c           = get_center_off(curr.cz, curr.level, active_child_idx[2]);
        h_c            = OCTREE_STEP_LUT[curr.level];

        alu_aabb.min_x = cx_c - h_c;
        alu_aabb.max_x = cx_c + h_c;
        alu_aabb.min_y = cy_c - h_c;
        alu_aabb.max_y = cy_c + h_c;
        alu_aabb.min_z = cz_c - h_c;
        alu_aabb.max_z = cz_c + h_c;
      end
    end
  end

endmodule

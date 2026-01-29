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
  output logic         [DEM_ADDR_W-1:0] dem_addr_o,
  output logic                          dem_re_o,
  input  octree_node_t                  dem_rdata_i
);

  // =========================================================================
  // Internal Signal Definitions
  // =========================================================================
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
  cdu_stack_entry_t       node_stack            [CDU_STACK_DEPTH-1:0];
  logic             [3:0] sp;
  cdu_stack_entry_t       curr;
  cdu_task_t              task_reg;
  logic                   is_collision;

  // Helpers
  logic             [2:0] sp_idx;
  logic             [2:0] sp_dec_idx;
  logic             [3:0] sp_dec;
  logic             [3:0] active_child_idx;
  logic             [1:0] active_status;
  logic             [3:0] last_child_idx;

  // ALU signals
  logic                   alu_start;
  aabb_t                  alu_aabb;
  logic                   alu_done;
  logic                   alu_intersect;

  // Combinational temporary variables for ALU block
  fp16_q214_t cx_c, cy_c, cz_c, h_c;

  // =========================================================================
  // Combinational Assignments (Signals)
  // =========================================================================
  always_comb begin
    active_child_idx = curr.next_child_idx;
  end

  always_comb begin
    active_status = curr.node_data.child_status[active_child_idx[2:0]*2+:2];
  end

  always_comb begin
    last_child_idx = curr.next_child_idx - 4'd1;
  end

  always_comb begin
    sp_idx = sp[2:0];
  end

  always_comb begin
    sp_dec = sp - 4'd1;
  end

  always_comb begin
    sp_dec_idx = sp_dec[2:0];
  end

  // =========================================================================
  // Helper Functions
  // =========================================================================
  function automatic fp16_q214_t get_center_off(fp16_q214_t parent_c, logic [2:0] level, logic bit_v);
    fp16_q214_t step;
    step = OCTREE_STEP_LUT[level];
    return bit_v ? (parent_c + step) : (parent_c - step);
  endfunction

  // =========================================================================
  // FSM: 1. State Register
  // =========================================================================
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) state <= S_IDLE;
    else if (!soft_rst_n_i) state <= S_IDLE;
    else state <= next_state;
  end

  // =========================================================================
  // FSM: 2. Next State Logic
  // =========================================================================
  always_comb begin
    next_state = state;
    case (state)
      S_IDLE:      if (task_valid_i && task_ready_o) next_state = S_INIT_ROOT;
      S_INIT_ROOT: next_state = S_FETCH_DEM;
      S_FETCH_DEM: next_state = S_WAIT_DEM;
      S_WAIT_DEM:  next_state = S_ITER_CHILDREN;
      S_ITER_CHILDREN: begin
              // Use implicit width or ensure enough width for comparison
              if (32'(active_child_idx) >= OCTREE_DEGREE) begin
                next_state = (sp == 4'd0) ? S_REPORT : S_BACKTRACK;
              end else begin
                if (active_status == 2'b00) next_state = S_CHECK_RESULT;
                else                        next_state = S_WAIT_ALU;
              end
            end

      S_WAIT_ALU: if (alu_done) next_state = S_CHECK_RESULT;

      S_CHECK_RESULT: begin
        if (alu_intersect && (active_status == 2'b10 || curr.level >= 3'(MAX_OCTREE_LEVELS-1))) next_state = S_REPORT;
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
  // Datapath Logic (Separate blocks)
  // =========================================================================

  // --- sp ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) sp <= 4'd0;
    else if (!soft_rst_n_i) sp <= 4'd0;
    else begin
      if (state == S_IDLE && task_valid_i && task_ready_o) sp <= 4'd0;
      else if (state == S_DESCEND) sp <= sp + 4'd1;
      else if (state == S_BACKTRACK && sp > 4'd0) sp <= sp - 4'd1;
    end
  end

  // --- task_reg ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) task_reg <= '0;
    else if (!soft_rst_n_i) task_reg <= '0;
    else if (state == S_IDLE && task_valid_i && task_ready_o) task_reg <= task_payload_i;
  end

  // --- is_collision ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) is_collision <= 1'b0;
    else if (!soft_rst_n_i) is_collision <= 1'b0;
    else begin
      if (state == S_IDLE && task_valid_i && task_ready_o) begin
        is_collision <= 1'b0;
      end else if (state == S_CHECK_RESULT && alu_intersect) begin
        if (active_status == 2'b10 || curr.level >= 3'(MAX_OCTREE_LEVELS-1)) is_collision <= 1'b1;
      end else if (state == S_REPORT && result_valid_o && result_ready_i) begin
        is_collision <= 1'b0;
      end
    end
  end

  // --- curr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) curr <= '0;
    else if (!soft_rst_n_i) curr <= '0;
    else begin
      case (state)
        S_INIT_ROOT: begin
          curr <= '{
              node_addr: '0,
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
          if (active_status == 2'b01) curr.popcount_offset <= curr.popcount_offset + 4'd1;
          curr.next_child_idx <= curr.next_child_idx + 4'd1;
        end
        S_DESCEND: begin
          curr.node_addr       <= curr.node_data.child_base_idx + DEM_ADDR_W'(curr.popcount_offset - 4'd1);
          curr.cx              <= get_center_off(curr.cx, curr.level, last_child_idx[0]);
          curr.cy              <= get_center_off(curr.cy, curr.level, last_child_idx[1]);
          curr.cz              <= get_center_off(curr.cz, curr.level, last_child_idx[2]);
          curr.level           <= curr.level + 3'd1;
          curr.next_child_idx  <= 4'd0;
          curr.popcount_offset <= 4'd0;
        end
        S_BACKTRACK: begin
          if (sp > 4'd0) curr <= node_stack[sp_dec_idx];
        end
        default: ;
      endcase
    end
  end

  // --- stack (Memory) ---
  always_ff @(posedge clk) begin
    if (state == S_DESCEND) node_stack[sp_idx] <= curr;
  end

  // =========================================================================
  // FSM: 3. Output Logic (Separate blocks)
  // =========================================================================

  // --- task_ready_o ---
  always_comb begin
    task_ready_o = (state == S_IDLE);
  end

  // --- dem_addr_o ---
  always_comb begin
    dem_addr_o = curr.node_addr;
  end

  // --- dem_re_o ---
  always_comb begin
    dem_re_o = (state == S_FETCH_DEM);
  end

  // --- result_valid_o ---
  always_comb begin
    result_valid_o = (state == S_REPORT);
  end

  // --- result_payload_o ---
  always_comb begin
    result_payload_o.collision  = is_collision;
    result_payload_o.sphere_idx = task_reg.sphere_idx;
    result_payload_o.cx         = task_reg.cx;
    result_payload_o.cy         = task_reg.cy;
    result_payload_o.cz         = task_reg.cz;
  end

  // =========================================================================
  // ALU Control Logic
  // =========================================================================

  // --- ALU Temporary Vars ---
  always_comb begin
    cx_c = 16'sd0;
    cy_c = 16'sd0;
    cz_c = 16'sd0;
    h_c  = 16'sd0;
    if (state == S_ITER_CHILDREN || state == S_WAIT_ALU) begin
      cx_c = get_center_off(curr.cx, curr.level, active_child_idx[0]);
      cy_c = get_center_off(curr.cy, curr.level, active_child_idx[1]);
      cz_c = get_center_off(curr.cz, curr.level, active_child_idx[2]);
      h_c  = OCTREE_STEP_LUT[curr.level];
    end
  end

  // --- alu_start ---
  always_comb begin
    alu_start = 1'b0;
    if (state == S_ITER_CHILDREN || state == S_WAIT_ALU) begin
      alu_start = (32'(active_child_idx) < OCTREE_DEGREE) && (active_status != 2'b00);
    end
  end

  // --- alu_aabb ---
  always_comb begin
    alu_aabb = '0;
    if (state == S_ITER_CHILDREN || state == S_WAIT_ALU) begin
      alu_aabb.min_x = cx_c - h_c;
      alu_aabb.max_x = cx_c + h_c;
      alu_aabb.min_y = cy_c - h_c;
      alu_aabb.max_y = cy_c + h_c;
      alu_aabb.min_z = cz_c - h_c;
      alu_aabb.max_z = cz_c + h_c;
    end
  end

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

endmodule

// Implementation Stage: Functional (Speculative/Pipelined Traversal)
// =============================================================================
// File: cdu_core.sv
// Description: CDU Core - DFS Octree Traversal Engine
// Project: S-COPU Hardware Accelerator
// Notes:
// - Implements Stack-based DFS for Linear Octree.
// - Speculative Pipelined Traversal: Issues up to 3 children tests in parallel.
// - Sequential child issuing to ALU (1 per cycle) without waiting for results.
// =============================================================================

`timescale 1ns / 1ps

module cdu_core
  import scopu_pkg::*;
(
  input logic clk,
  input logic rst_n,
  input logic soft_rst_n_i,
  input logic flush_i,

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
    S_DESCEND,
    S_BACKTRACK,
    S_REPORT
  } state_t;

  typedef struct packed {
    logic       valid;
    logic [3:0] child_idx;
    logic [1:0] status;
  } alu_meta_t;

  state_t state, next_state;
  cdu_stack_entry_t       node_stack            [CDU_STACK_DEPTH-1:0];
  logic             [3:0] sp;
  cdu_stack_entry_t       curr;
  cdu_task_t              task_reg;
  logic                   is_collision;

  // ALU signals
  logic                   alu_start;
  aabb_t                  alu_aabb;
  logic                   alu_done;
  logic                   alu_intersect;

  // ALU Metadata Pipeline (3 stages to match ALU latency)
  alu_meta_t alu_pipe_s1, alu_pipe_s2, alu_pipe_s3;
  alu_meta_t hit_reg; // Latch the result that triggered DESCEND or REPORT
  logic      hit_locked; // Prevent overwriting hit_reg with subsequent pipeline hits

  // Helpers
  logic             [2:0] sp_idx;
  logic             [2:0] sp_dec_idx;
  logic             [3:0] sp_dec;
  logic             [3:0] active_child_idx;
  logic             [1:0] active_status;
  
  // These now use hit_reg when in DESCEND/REPORT states
  logic             [3:0] effective_child_idx;
  logic             [1:0] effective_status;

  // =========================================================================
  // Combinational Assignments (Signals)
  // =========================================================================
  always_comb begin
    active_child_idx = curr.next_child_idx;
  end

  always_comb begin
    if (active_child_idx < 4'd8)
      active_status = curr.node_data.child_status[active_child_idx[2:0]*2+:2];
    else
      active_status = 2'b00;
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

  always_comb begin
    effective_child_idx = (state == S_DESCEND || state == S_REPORT) ? hit_reg.child_idx : alu_pipe_s3.child_idx;
    effective_status    = (state == S_DESCEND || state == S_REPORT) ? hit_reg.status    : alu_pipe_s3.status;
  end

  // =========================================================================
  // Helper Functions
  // =========================================================================
  function automatic fp16_q214_t get_center_off(fp16_q214_t parent_c, logic [2:0] level, logic [3:0] c_idx);
    fp16_q214_t step;
    step = OCTREE_STEP_LUT[level];
    return c_idx[0] ? (parent_c + step) : (parent_c - step);
  endfunction
  
  // Overload for Y and Z
  function automatic fp16_q214_t get_center_off_y(fp16_q214_t parent_c, logic [2:0] level, logic [3:0] c_idx);
    fp16_q214_t step;
    step = OCTREE_STEP_LUT[level];
    return c_idx[1] ? (parent_c + step) : (parent_c - step);
  endfunction

  function automatic fp16_q214_t get_center_off_z(fp16_q214_t parent_c, logic [2:0] level, logic [3:0] c_idx);
    fp16_q214_t step;
    step = OCTREE_STEP_LUT[level];
    return c_idx[2] ? (parent_c + step) : (parent_c - step);
  endfunction

  // Combinational popcount to find descend address
  function automatic logic [3:0] get_popcount(logic [15:0] status, logic [3:0] up_to_idx);
    logic [3:0] count;
    count = 4'd0;
    for (int k = 0; k < 8; k++) begin
      if (4'(k) <= up_to_idx) begin
        if (status[k*2+:2] == 2'b01) count = count + 4'd1;
      end
    end
    return count;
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
        // Check ALU results while issuing
        if (alu_done && alu_pipe_s3.valid && alu_intersect) begin
          if (effective_status == 2'b10 || curr.level >= 3'(MAX_OCTREE_LEVELS-1))
            next_state = S_REPORT;
          else if (effective_status == 2'b01)
            next_state = S_DESCEND;
        end 
        // If all children issued and all results in, and no collision found
        else if (active_child_idx >= 4'd8 && !alu_pipe_s1.valid && !alu_pipe_s2.valid && !alu_pipe_s3.valid) begin
          next_state = (sp == 4'd0) ? S_REPORT : S_BACKTRACK;
        end
      end

      S_DESCEND:   next_state = S_FETCH_DEM;
      S_BACKTRACK: next_state = S_ITER_CHILDREN;
      S_REPORT:    if (result_ready_i) next_state = S_IDLE;
      default:     next_state = S_IDLE;
    endcase
  end

  // =========================================================================
  // Datapath Logic
  // =========================================================================
  // --- hit_reg ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      hit_reg    <= '0;
      hit_locked <= 1'b0;
    end else if (!soft_rst_n_i || flush_i || state == S_IDLE || state == S_DESCEND) begin
      hit_reg    <= '0;
      hit_locked <= 1'b0;
    end else begin
      if (state == S_ITER_CHILDREN && alu_done && alu_pipe_s3.valid && alu_intersect) begin
        if (!hit_locked) begin
          hit_reg    <= alu_pipe_s3;
          hit_locked <= 1'b1;
        end
      end
    end
  end

  // --- sp ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) sp <= 4'd0;
    else if (!soft_rst_n_i || flush_i) sp <= 4'd0;
    else begin
      if (state == S_IDLE && task_valid_i && task_ready_o) sp <= 4'd0;
      else if (state == S_DESCEND) sp <= sp + 4'd1;
      else if (state == S_BACKTRACK && sp > 4'd0) sp <= sp - 4'd1;
    end
  end

  // --- is_collision ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) is_collision <= 1'b0;
    else if (!soft_rst_n_i || flush_i) is_collision <= 1'b0;
    else begin
      if (state == S_IDLE && task_valid_i && task_ready_o) begin
        is_collision <= 1'b0;
      end else if (state == S_ITER_CHILDREN && alu_done && alu_pipe_s3.valid && alu_intersect) begin
        if (effective_status == 2'b10 || curr.level >= 3'(MAX_OCTREE_LEVELS-1)) is_collision <= 1'b1;
      end else if (state == S_REPORT && result_valid_o && result_ready_i) begin
        is_collision <= 1'b0;
      end
    end
  end

  // --- curr ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) curr <= '0;
    else if (!soft_rst_n_i || flush_i) curr <= '0;
    else begin
      case (state)
        S_INIT_ROOT: begin
          curr <= '{cx: 16'sd0, cy: 16'sd0, cz: 16'sd0, level: 3'd0, next_child_idx: 4'd0, popcount_offset: 4'd0, node_addr: '0, node_data: '0};
        end
        S_WAIT_DEM: begin
          curr.node_data <= dem_rdata_i;
        end
        S_ITER_CHILDREN: begin
          if (active_child_idx < 4'd8 && alu_start) begin
            curr.next_child_idx <= curr.next_child_idx + 4'd1;
          end else if (active_child_idx < 4'd8 && active_status == 2'b00) begin
            curr.next_child_idx <= curr.next_child_idx + 4'd1;
          end
        end
        S_DESCEND: begin
          curr.node_addr       <= curr.node_data.child_base_idx + DEM_ADDR_W'(get_popcount(curr.node_data.child_status, effective_child_idx) - 4'd1);
          curr.cx              <= get_center_off(curr.cx, curr.level, effective_child_idx);
          curr.cy              <= get_center_off_y(curr.cy, curr.level, effective_child_idx);
          curr.cz              <= get_center_off_z(curr.cz, curr.level, effective_child_idx);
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

  // --- ALU Metadata Pipeline ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      alu_pipe_s1 <= '0;
      alu_pipe_s2 <= '0;
      alu_pipe_s3 <= '0;
    end else if (!soft_rst_n_i || flush_i || state == S_DESCEND || state == S_BACKTRACK || state == S_REPORT) begin
      alu_pipe_s1 <= '0;
      alu_pipe_s2 <= '0;
      alu_pipe_s3 <= '0;
    end else begin
      // Stop issuing once a hit is locked to prevent pipeline pollution
      alu_pipe_s1 <= (state == S_ITER_CHILDREN && alu_start && !hit_locked) ? '{valid: 1'b1, child_idx: active_child_idx, status: active_status} : '{valid: 1'b0, default: '0};
      alu_pipe_s2 <= alu_pipe_s1;
      alu_pipe_s3 <= alu_pipe_s2;
    end
  end

  // --- stack (Memory) ---
  always_ff @(posedge clk) begin
    if (state == S_DESCEND) begin
      node_stack[sp_idx] <= curr;
      // Correction: Save precise backtracking index
      node_stack[sp_idx].next_child_idx <= hit_reg.child_idx + 4'd1;
    end
  end

  // --- task_reg ---
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) task_reg <= '0;
    else if (!soft_rst_n_i || flush_i) task_reg <= '0;
    else if (state == S_IDLE && task_valid_i && task_ready_o) task_reg <= task_payload_i;
  end

  // =========================================================================
  // Output Logic
  // =========================================================================
  always_comb task_ready_o = (state == S_IDLE);
  always_comb dem_addr_o   = curr.node_addr;
  always_comb dem_re_o     = (state == S_FETCH_DEM);
  always_comb result_valid_o = (state == S_REPORT) && !flush_i;
  always_comb begin
    result_payload_o.collision  = is_collision;
    result_payload_o.cx         = task_reg.cx;
    result_payload_o.cy         = task_reg.cy;
    result_payload_o.cz         = task_reg.cz;
  end

  // =========================================================================
  // ALU Control Logic
  // =========================================================================
  fp16_q214_t cx_c, cy_c, cz_c, h_c;
  always_comb begin
    cx_c = get_center_off(curr.cx, curr.level, active_child_idx);
    cy_c = get_center_off_y(curr.cy, curr.level, active_child_idx);
    cz_c = get_center_off_z(curr.cz, curr.level, active_child_idx);
    h_c  = OCTREE_STEP_LUT[curr.level];
  end

  always_comb begin
    alu_start = (state == S_ITER_CHILDREN) && (active_child_idx < 4'd8) && (active_status != 2'b00);
    // Stop issuing if we already found a hit or the pipe is about to be cleared
    if (hit_locked || (alu_done && alu_pipe_s3.valid && alu_intersect)) alu_start = 1'b0;
  end

  always_comb begin
    alu_aabb.min_x = cx_c - h_c;
    alu_aabb.max_x = cx_c + h_c;
    alu_aabb.min_y = cy_c - h_c;
    alu_aabb.max_y = cy_c + h_c;
    alu_aabb.min_z = cz_c - h_c;
    alu_aabb.max_z = cz_c + h_c;
  end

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

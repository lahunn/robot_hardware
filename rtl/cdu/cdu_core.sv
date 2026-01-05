// Implementation Stage: Placeholder
// =============================================================================
// File: cdu_core.sv
// Description: Collision Detection Unit (AABB + Octree traversal)
// Project: S-COPU Hardware Accelerator
// Notes:
// - Performs AABB pruning and octree node intersection queries
// - Uses Q2.14 fixed-point geometry
// - Implements out-of-order execution FSM
// =============================================================================

`timescale 1ns / 1ps

module cdu_core
  import scopu_pkg::*, fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // Config
  input logic                         cfg_we_i,
  input logic [OCTREE_ADDR_WIDTH-1:0] cfg_addr_i,
  input logic [                 31:0] cfg_wdata_i,

  // Task
  input  logic      task_valid_i,
  output logic      task_ready_o,
  input  cdu_task_t task_data_i,

  // Result
  output logic                    res_valid_o,
  output logic                    res_collision_o,
  output logic [SPHERE_IDX_W-1:0] res_sphere_id_o
);

  // Internal signals
  logic                              busy;
  logic      [                  2:0] timer;
  cdu_task_t                         current_task;

  // Memory instance
  logic                              mem_re;
  logic      [OCTREE_ADDR_WIDTH-1:0] mem_addr;
  logic      [                 31:0] mem_rdata;

  env_memory_wrapper u_mem (
    .clk        (clk),
    .rst_n      (rst_n),
    .cfg_we_i   (cfg_we_i),
    .cfg_addr_i (cfg_addr_i),
    .cfg_wdata_i(cfg_wdata_i),
    .re_i       (mem_re),
    .raddr_i    (mem_addr),
    .rdata_o    (mem_rdata)
  );

  // Intersection Unit instance (Placeholder)
  logic  iu_start;
  logic  iu_done;
  logic  iu_intersect;

  // Dummy AABB
  aabb_t dummy_aabb;
  assign dummy_aabb = '0;

  intersection_unit u_iu (
    .clk        (clk),
    .rst_n      (rst_n),
    .start_i    (iu_start),
    .sphere_cx  (current_task.cx),
    .sphere_cy  (current_task.cy),
    .sphere_cz  (current_task.cz),
    .sphere_r2  (current_task.radius_sq),
    .aabb_i     (dummy_aabb),
    .done_o     (iu_done),
    .intersect_o(iu_intersect)
  );

  // Simple FSM / Timer
  // Accept task -> Wait 5 cycles -> Output Result

  assign task_ready_o = !busy;
  assign mem_re       = 1'b0;  // Not used in placeholder
  assign mem_addr     = '0;
  assign iu_start     = (timer == 1);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      busy            <= 1'b0;
      timer           <= '0;
      res_valid_o     <= 1'b0;
      res_collision_o <= 1'b0;
      res_sphere_id_o <= '0;
      current_task    <= '0;
    end else begin
      res_valid_o <= 1'b0;  // Default pulse

      if (!busy) begin
        if (task_valid_i) begin
          busy         <= 1'b1;
          current_task <= task_data_i;
          timer        <= 1;
        end
      end else begin
        timer <= timer + 1;
        if (timer == 5) begin  // Simulate latency
          busy            <= 1'b0;
          res_valid_o     <= 1'b1;
          res_collision_o <= 1'b0;  // Always safe
          res_sphere_id_o <= current_task.sphere_idx;
        end
      end
    end
  end

endmodule

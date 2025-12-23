// =============================================================================
// File: s_copu_top.sv
// Description: S-COPU Accelerator Top Level
// Architecture: Generate-then-Predict Flow with Global Early Exit
// =============================================================================

module s_copu_top (
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // 1. Host Interface (Input Stream)
  // Stream of Robot Link Transforms
  // -------------------------------------------------------------------------
  input  logic                       link_valid_in,
  output logic                       link_ready_out,
  input  scopu_pkg::link_transform_t link_data_in,

  // -------------------------------------------------------------------------
  // 2. Host Interface (Output Result)
  // -------------------------------------------------------------------------
  output logic                                  result_valid_out,
  // 0 = Safe, 1 = Collision
  output logic                                  collision_detected,
  // ID of the first colliding sphere (useful for debugging)
  output logic [scopu_pkg::SPHERE_ID_WIDTH-1:0] colliding_sphere_id,

  // -------------------------------------------------------------------------
  // 3. Configuration Interface (Generic Bus)
  // Used to:
  //  a. Update CHT (Collision History Table)
  //  b. Load Octree Map to CDUs (Broadcast to Private SRAMs)
  // -------------------------------------------------------------------------
  input logic        cfg_write_en,
  input logic [31:0] cfg_addr,      // Address Map: 0x0000=CHT, 0x1000=Octree
  input logic [31:0] cfg_wdata
);

  import scopu_pkg::*;

  // =========================================================================
  // Internal Signals
  // =========================================================================

  // Global Stop Signal (The "Emergency Brake")
  // Asserted immediately when ANY CDU finds a collision
  logic                                  global_stop;

  // SGU -> Predictor Interface
  logic                                  sgu_valid;
  logic                                  sgu_ready;
  sphere_data_t    [ NUM_PREDICTORS-1:0] sgu_spheres;  // Parallel stream (P=4)

  // Predictor -> Dispatcher Interface
  logic                                  pred_valid;
  logic                                  pred_ready;
  prediction_pkt_t [ NUM_PREDICTORS-1:0] pred_results;

  // Dispatcher -> CDU Cluster Interface (Queued Task)
  logic                                  task_valid;
  logic                                  task_ready;
  sphere_data_t                          task_sphere;

  // CDU -> Result Collector Interface
  logic            [       NUM_CDUS-1:0] cdu_collision_flags;
  logic            [SPHERE_ID_WIDTH-1:0] cdu_collision_ids                     [NUM_CDUS-1:0];

  // =========================================================================
  // Module Instantiation
  // =========================================================================

  // -------------------------------------------------------------------------
  // Subsystem 1: Sphere Generation Unit (SGU)
  // Function: Unrolls Link info into individual spheres
  // -------------------------------------------------------------------------
  sphere_gen_top u_sgu (
    .clk        (clk),
    .rst_n      (rst_n),
    .global_stop(global_stop), // Stop generating on collision

    // Upstream
    .link_valid(link_valid_in),
    .link_ready(link_ready_out),
    .link_data (link_data_in),

    // Downstream (Width = P = 4)
    .sphere_valid(sgu_valid),
    .sphere_ready(sgu_ready),
    .sphere_out  (sgu_spheres)
  );

  // -------------------------------------------------------------------------
  // Subsystem 2: Speculative Predictor (SP)
  // Function: Parallel Hashing & Banked CHT Lookup
  // -------------------------------------------------------------------------
  predictor_subsystem u_predictor (
    .clk  (clk),
    .rst_n(rst_n),

    // Configuration Port (CHT Update)
    .cfg_write_en(cfg_write_en && (cfg_addr[31:16] == 16'h0000)),
    .cfg_addr    (cfg_addr[CHT_ADDR_WIDTH-1:0]),
    .cfg_wdata   (cfg_wdata),

    // Stream Interface
    .sphere_valid(sgu_valid),
    .sphere_ready(sgu_ready),
    .sphere_in   (sgu_spheres),

    .result_valid(pred_valid),
    .result_ready(pred_ready),
    .result_out  (pred_results)
  );

  // -------------------------------------------------------------------------
  // Subsystem 3: Speculative Dispatcher
  // Function: Filters 'Safe' spheres, manages Q_COLL
  // -------------------------------------------------------------------------
  dispatcher_unit u_dispatcher (
    .clk        (clk),
    .rst_n      (rst_n),
    .global_stop(global_stop), // Flush queue on collision

    // From Predictor
    .pred_valid(pred_valid),
    .pred_ready(pred_ready),
    .pred_data (pred_results),

    // To CDU Cluster (Serialized or partially parallel)
    .task_valid(task_valid),
    .task_ready(task_ready),
    .task_data (task_sphere)
  );

  // -------------------------------------------------------------------------
  // Subsystem 4: CDU Cluster (Collision Detection Units)
  // Function: Precise Octree Traversal using Private SRAMs
  // -------------------------------------------------------------------------
  cdu_cluster_top u_cdu_cluster (
    .clk        (clk),
    .rst_n      (rst_n),
    .global_stop(global_stop),

    // Configuration Port (Octree Load - Broadcast to all Private SRAMs)
    .cfg_write_en(cfg_write_en && (cfg_addr[31:16] == 16'h1000)),
    .cfg_addr    (cfg_addr[OCTREE_ADDR_WIDTH-1:0]),
    .cfg_wdata   (cfg_wdata),

    // Task Input
    .task_valid(task_valid),
    .task_ready(task_ready),
    .task_data (task_sphere),

    // Results
    .collision_flags(cdu_collision_flags),
    .collision_ids  (cdu_collision_ids)
  );

  // -------------------------------------------------------------------------
  // Subsystem 5: Result Collector & Global Stop Logic
  // -------------------------------------------------------------------------
  always_comb begin
    // OR-reduction to find if ANY CDU detected a collision
    global_stop         = |cdu_collision_flags;

    // Priority encoder to find which ID caused it (optional, for debug)
    colliding_sphere_id = '0;
    for (int i = 0; i < NUM_CDUS; i++) begin
      if (cdu_collision_flags[i]) begin
        colliding_sphere_id = cdu_collision_ids[i];
      end
    end

    collision_detected = global_stop;
  end

  // Output latching logic (Simplistic version)
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      result_valid_out <= 1'b0;
    end else begin
      // If collision, report valid immediately
      if (global_stop) result_valid_out <= 1'b1;
      // Need logic to detect "All Spheres Safe" completion (omitted for brevity)
    end
  end

endmodule

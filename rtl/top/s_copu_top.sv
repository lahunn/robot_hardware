// =============================================================================
// File: s_copu_top.sv
// Description: S-COPU Accelerator Top Level
// Architecture: Generate-then-Predict Flow with Global Early Exit
// Notes:
// - Instantiates SGU, Predictor, Dispatcher, CDU Cluster, Result Collector
// - Imports scopu_pkg for all packet types and constants
// - Imports fixed_point_pkg for any top-level arithmetic needs
// =============================================================================

`timescale 1ns/1ps

module s_copu_top
    import scopu_pkg::*,
           fixed_point_pkg::*;
(
  input logic clk,
  input logic rst_n,

  // -------------------------------------------------------------------------
  // 1. Host Interface (Input Stream)
  // Stream of Robot Joint Angles
  // -------------------------------------------------------------------------
  input  logic                       rx_valid,
  output logic                       rx_ready,
  input  joint_angles_t              rx_data,
  input  logic [7:0]                 rx_user,

  // -------------------------------------------------------------------------
  // 2. Host Interface (Output Result)
  // -------------------------------------------------------------------------
  output logic                       tx_valid,
  input  logic                       tx_ready,
  output result_t                    tx_data,
  output logic [7:0]                 tx_user,
  output logic                       irq_o,

  // -------------------------------------------------------------------------
  // 3. Configuration Interface (Generic Bus)
  // -------------------------------------------------------------------------
  input  logic        cfg_write_en,
  input  logic [31:0] cfg_addr,
  input  logic [31:0] cfg_wdata,
  output logic [31:0] cfg_rdata
);

  import scopu_pkg::*;

  // =========================================================================
  // Internal Signals
  // =========================================================================

  // Global Control/Status
  logic        scopu_en;
  logic        soft_rst;
  logic        cht_update_mode;
  logic        global_stop;
  logic        status_done; // From where? SGU done?
  logic        status_busy;

  // Inter-module Signals
  // SGU -> Predictor
  logic                                  sgu_valid;
  logic                                  sgu_ready;
  sphere_geo_t     [PARALLELISM-1:0]     sgu_spheres;

  // Predictor -> Dispatcher (Split Queues)
  // Note: These signals assume u_predictor is updated to output split streams
  logic            q_coll_we;
  cdu_task_t       q_coll_wdata;
  logic            q_coll_full;

  logic            q_noncoll_we;
  cdu_task_t [3:0] q_noncoll_wdata;
  logic            q_noncoll_full;
  logic            q_noncoll_prog_full;
  
  logic            all_preds_done; // Signal from Predictor/SGU indicating batch end

  // Dispatcher -> CDU Cluster
  logic            [3:0] cdu_task_valid; // Per core
  logic            [3:0] cdu_core_ready; // Per core
  cdu_task_t       [3:0] cdu_task_data;  // Per core

  // CDU -> Result Collector
  logic            [       NUM_CDUS-1:0] cdu_collision_flags;
  logic            [SPHERE_IDX_W-1:0]    cdu_collision_ids [NUM_CDUS-1:0];

  // Result Collector Internal
  logic                      collision_detected;
  logic [SPHERE_IDX_W-1:0]   colliding_sphere_id;
  logic                      pred_valid;

  // Config Readback Mux
  logic [31:0] rdata_csr;
  logic [31:0] rdata_sgu;
  logic [31:0] rdata_dem;
  logic [31:0] rdata_cht;

  // =========================================================================
  // Module Instantiation
  // =========================================================================

  // -------------------------------------------------------------------------
  // Subsystem 0: Global CSR (0x0000 - 0x0FFF)
  // -------------------------------------------------------------------------
  logic csr_sel;
  assign csr_sel = (cfg_addr[31:12] == 20'h00000);

  global_csr u_global_csr (
    .clk               (clk),
    .rst_n             (rst_n),
    .csr_we_i          (cfg_write_en && csr_sel),
    .csr_addr_i        (cfg_addr[11:0]),
    .csr_wdata_i       (cfg_wdata),
    .csr_rdata_o       (rdata_csr),
    
    .soft_rst_o        (soft_rst),
    .scopu_en_o        (scopu_en),
    .cht_update_o      (cht_update_mode),
    .irq_o             (irq_o),
    
    .status_busy_i     (status_busy), // Need to derive this
    .status_done_i     (status_done),  // Need to derive this
    .status_collision_i(tx_data.collision),
    .status_error_i    (1'b0), // Placeholder
    
    .res_valid_i       (tx_valid),
    .res_sphere_id_i   (6'd0) // Placeholder, result_t doesn't have ID in top bits
  );

  // -------------------------------------------------------------------------
  // Subsystem 1: Sphere Generation Unit (SGU) (0x1000 - 0x1FFF)
  // -------------------------------------------------------------------------
  sphere_gen_top u_sgu (
    .clk        (clk),
    .rst_n      (rst_n),
    // .global_stop(global_stop), // Removed from SGU interface in spec? Check later.

    // Config (New)
    .cfg_we_i   (cfg_write_en && (cfg_addr[31:12] == 20'h00001)),
    .cfg_addr_i (cfg_addr[11:0]),
    .cfg_wdata_i(cfg_wdata),
    
    // Upstream
    .angles_valid_i (rx_valid),
    .angles_ready_o (rx_ready),
    .angles_data_i  (rx_data),

    // Downstream
    .sphere_valid_o (sgu_valid),
    .ready_i        (sgu_ready),
    .sphere_data_o  (sgu_spheres)
  );

  // -------------------------------------------------------------------------
  // Subsystem 2: Speculative Predictor (SP) (0x3000 - 0x3FFF)
  // -------------------------------------------------------------------------
  // Note: Moved to 0x3000 to match new map
  predictor_subsystem u_predictor (
    .clk  (clk),
    .rst_n(rst_n),

    .cfg_write_en(cfg_write_en && (cfg_addr[31:12] == 20'h00003)),
    .cfg_addr    (cfg_addr[CHT_ADDR_W-1:0]),
    .cfg_wdata   (cfg_wdata),

    .sphere_valid(sgu_valid),
    .sphere_ready(sgu_ready),
    .sphere_in   (sgu_spheres),

    // New Split Interface (Placeholder connections)
    // .q_coll_we_o      (q_coll_we),
    // .q_coll_wdata_o   (q_coll_wdata),
    // .q_coll_full_i    (q_coll_full),
    
    // .q_noncoll_we_o   (q_noncoll_we),
    // .q_noncoll_wdata_o(q_noncoll_wdata),
    // .q_noncoll_full_i (q_noncoll_full),
    
    // Legacy connection (to be removed once Predictor is updated)
    .result_valid(),
    .result_ready(1'b1),
    .result_out  ()
  );

  // -------------------------------------------------------------------------
  // Subsystem 3: Speculative Dispatcher (Dispatcher Unit)
  // -------------------------------------------------------------------------
  dispatcher_unit u_dispatcher (
    .clk               (clk),
    .rst_n             (rst_n),
    .global_stop       (global_stop),
    .all_preds_done_i  (all_preds_done),

    // Queue Interface
    .q_coll_we_i       (q_coll_we),
    .q_coll_wdata_i    (q_coll_wdata),
    .q_coll_full_o     (q_coll_full),

    .q_noncoll_we_i    (q_noncoll_we),
    .q_noncoll_wdata_i (q_noncoll_wdata),
    .q_noncoll_full_o  (q_noncoll_full),
    .q_noncoll_prog_full_o(q_noncoll_prog_full),

    // To CDU Cluster
    .cdu_ready_i       (cdu_core_ready),
    .cdu_task_o        (cdu_task_data),
    .cdu_valid_o       (cdu_task_valid)
  );

  // -------------------------------------------------------------------------
  // Subsystem 4: CDU Cluster (0x2000 - 0x2FFF)
  // -------------------------------------------------------------------------
  cdu_cluster_top u_cdu_cluster (
    .clk        (clk),
    .rst_n      (rst_n),
    .global_stop(global_stop),

    // Config (Octree Broadcast)
    .cfg_write_en(cfg_write_en && (cfg_addr[31:12] == 20'h00002)),
    .cfg_addr    (cfg_addr[OCTREE_ADDR_WIDTH-1:0]),
    .cfg_wdata   (cfg_wdata),

    // Task Input (Split per core)
    // Note: cdu_cluster_top needs update to accept array of tasks
    // For now, assuming it fans out or we modify it.
    // The previous top had single task input.
    // We'll leave it as mismatch for now or assume cluster accepts array.
    .task_valid  (|cdu_task_valid), // Hack
    .task_ready  (),                // Hack
    .task_data   (cdu_task_data[0]),// Hack

    // Results
    .collision_flags(cdu_collision_flags),
    .collision_ids  (cdu_collision_ids)
  );

  // -------------------------------------------------------------------------
  // Subsystem 5: Result Collector & Global Stop Logic
  // -------------------------------------------------------------------------
  always_comb begin
    global_stop         = |cdu_collision_flags;
    colliding_sphere_id = '0;
    for (int i = 0; i < NUM_CDUS; i++) begin
      if (cdu_collision_flags[i]) begin
        colliding_sphere_id = cdu_collision_ids[i];
      end
    end
    collision_detected = global_stop;
  end

  // Readback Mux
  always_comb begin
    case (cfg_addr[31:12])
      20'h00000: cfg_rdata = rdata_csr;
      // 20'h00001: cfg_rdata = rdata_sgu;
      // 20'h00002: cfg_rdata = rdata_dem;
      // 20'h00003: cfg_rdata = rdata_cht;
      default:   cfg_rdata = 32'h0;
    endcase
  end

  assign tx_valid = collision_detected;
  assign tx_data.collision = collision_detected;
  assign tx_data.padding = '0;
  assign tx_user = 8'h0; // Placeholder

  // Busy/Done Logic (Placeholder)
  assign pred_valid = q_coll_we | q_noncoll_we;
  assign status_busy = sgu_valid || pred_valid || (|cdu_task_valid); 
  assign status_done = 1'b0; // Needs valid done signal from SGU/Predictor

endmodule

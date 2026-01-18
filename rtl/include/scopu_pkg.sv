// Implementation Stage: Functional
// =============================================================================
// File: scopu_pkg.sv
// Description: Global types, constants, and structs for S-COPU Accelerator
// Notes:
// - Aligned to architecture_spec v1.0 (Q2.14 geometry, Q3.13 joint angles)
// - Parameters are tied to system-level limits (P=4, MAX_SPHERES=64, etc.)
// =============================================================================

`timescale 1ns / 1ps

package scopu_pkg;

  // -------------------------------------------------------------------------
  // 1. Numeric Formats
  // -------------------------------------------------------------------------
  // Geometry / pose: Q2.14 signed
  typedef logic signed [15:0] fp16_q214_t;

  // Joint angles: Q3.13 signed
  typedef logic signed [15:0] fp16_q313_t;

  // Intermediate math / counters: Q16.16 signed (for internal precision)
  typedef logic signed [31:0] fp32_q1616_t;

  // -------------------------------------------------------------------------
  // 2. Global Parameters (aligned to spec)
  // -------------------------------------------------------------------------
  localparam int PARALLELISM = 4;  // P lanes
  localparam int NUM_CDUS = 4;  // Number of CDU cores
  localparam int MAX_SPHERES = 64;  // Max spheres per robot
  localparam int MAX_LINKS = 16;  // Max link count
  localparam int JOINT_DOF = 7;  // 7-DOF arm

  localparam int SPHERE_IDX_W = $clog2(MAX_SPHERES);  // =6
  localparam int LINK_IDX_W = $clog2(MAX_LINKS);  // =4

  localparam int CHT_DEPTH = 4096;  // 4KB, 8-bit entries
  localparam int CHT_ADDR_W = $clog2(CHT_DEPTH);  // =12

  localparam int SRAM_WIDTH = 256;  // Wide-word geom SRAM
  localparam int OCTREE_ADDR_WIDTH = 10;  // Placeholder (configurable)

  // -------------------------------------------------------------------------
  // CDU & Octree Parameters
  // -------------------------------------------------------------------------
  localparam int CDU_STACK_DEPTH = 8;
  localparam int MAX_OCTREE_LEVELS = 6;
  localparam fp16_q214_t WORLD_SIZE = 16'sd32767;  // ~2.0m in Q2.14 (Actually 32768, but 32767 is max signed)

  // Step LUT: World_Size >> (level + 2)
  // For 2.0m world:
  // level 0: 2.0/4 = 0.5    -> 8192
  // level 1: 2.0/8 = 0.25   -> 4092
  // level 2: 2.0/16 = 0.125 -> 2048
  // level 3: 0.0625         -> 1024
  // level 4: 0.03125        -> 512
  // level 5: 0.015625       -> 256
  // level 6: 0.0078125      -> 128
  const fp16_q214_t OCTREE_STEP_LUT[7] = '{16'sd8192, 16'sd4096, 16'sd2048, 16'sd1024, 16'sd512, 16'sd256, 16'sd128};

  localparam int VERSION_ID = 32'h0100_0000;  // G_VERSION reset value

  // -------------------------------------------------------------------------
  // 3. Shared Enums & Helper Types
  // -------------------------------------------------------------------------
  typedef enum logic [1:0] {
    AXIS_X     = 2'b00,
    AXIS_Y     = 2'b01,
    AXIS_Z     = 2'b10,
    AXIS_FIXED = 2'b11
  } axis_t;

  // -------------------------------------------------------------------------
  // 4. Data Types & Structs (per spec 4.3/4.5)
  // -------------------------------------------------------------------------

  // Input joint angles packet (112b)
  typedef struct packed {
    fp16_q313_t [JOINT_DOF-1:0] angles;  // packed: [6:0] of [15:0]
  } joint_angles_t;

  // Link Configuration (FK Parameters)
  typedef struct packed {
    fp16_q214_t            r00,      r01, r02;
    fp16_q214_t            r10,      r11, r12;
    fp16_q214_t            r20,      r21, r22;
    fp16_q214_t            tx,       ty,  tz;
    logic                  active;
    logic                  is_last;
    axis_t                 axis_type;
    logic [LINK_IDX_W-1:0] joint_idx;
    logic                  invert_axis;
  } link_param_t;

  // Link Look-Up Table (LLUT) Entry
  typedef struct packed {
    logic [3:0] start_row;  // 0-15 (SRAM row index)
    logic [5:0] count;      // 0-63 (Total spheres)
  } llut_entry_t;

  // Optimized Pose Struct for Pipeline (Removes 9x16b Rotation Matrix)
  typedef struct packed {
    fp16_q214_t            tx, ty, tz;
    logic [LINK_IDX_W-1:0] link_id;
  } pose_min_t;

  // Local Sphere Data (as stored in wide geom SRAM)
  typedef struct packed {
    fp16_q214_t r2, cz, cy, cx;
  } sgu_local_sphere_t;

  // Pose packet: 3x3 R + t + link_id (row-major)
  typedef struct packed {
    fp16_q214_t            r00,      r01, r02;
    fp16_q214_t            r10,      r11, r12;
    fp16_q214_t            r20,      r21, r22;
    fp16_q214_t            tx,       ty,  tz;
    logic [LINK_IDX_W-1:0] link_id;
    logic [3:0]            _padding;            // Align to 200 bits (25 bytes)
  } pose_t;

  // Sphere geometry flowing SGU -> Predictor -> Dispatcher (75b)
  typedef struct packed {
    fp16_q214_t              cx;
    fp16_q214_t              cy;
    fp16_q214_t              cz;
    fp16_q214_t              radius_sq;   // Precomputed radius^2
    logic [SPHERE_IDX_W-1:0] sphere_idx;  // Local sphere idx (per robot)
    logic [LINK_IDX_W-1:0]   link_id;     // Owning link
    logic                    valid;       // Lane-valid mask
  } sphere_geo_t;

  // Predictor internal packet
  typedef struct packed {
    sphere_geo_t geo;
    logic        is_potential_coll;  // 1 if score >= threshold
  } pred_packet_t;

  // CDU task packet (aligned to 80b for convenience)
  typedef struct packed {
    logic                    valid;
    logic [LINK_IDX_W-1:0]   link_id;
    logic [SPHERE_IDX_W-1:0] sphere_idx;
    fp16_q214_t              cx;
    fp16_q214_t              cy;
    fp16_q214_t              cz;
    fp16_q214_t              radius_sq;
    logic [4:0]              _padding;    // Align to 80 bits (10 bytes)
  } cdu_task_t;

  // CDU Traversal Stack Entry
  typedef struct packed {
    logic [7:0]   node_addr;
    fp16_q214_t   cx,              cy, cz;
    logic [2:0]   level;
    logic [3:0]   next_child_idx;
    logic [3:0]   popcount_offset;
    octree_node_t node_data;
  } cdu_stack_entry_t;

  // CDU internal result packet
  typedef struct packed {
    logic                    collision;
    logic [SPHERE_IDX_W-1:0] sphere_idx;
    fp16_q214_t              cx;          // Needed for Predictor update
    fp16_q214_t              cy;
    fp16_q214_t              cz;
  } cdu_result_t;

  // Result packet for tx_data
  typedef struct packed {
    logic        collision;
    logic [30:0] padding;
  } result_t;

  // Octree node format (24b Dadu-P style)
  typedef struct packed {
    logic [15:0] child_status;    // 2b per child: 00 empty, 01 inner, 10 leaf
    logic [7:0]  child_base_idx;  // Base address for child group
  } octree_node_t;

  // AABB for CDU internal calculation (geometry precision)
  typedef struct packed {
    fp16_q214_t min_x, max_x;
    fp16_q214_t min_y, max_y;
    fp16_q214_t min_z, max_z;
  } aabb_t;

  // QUU Update Request
  typedef struct packed {
    logic       collision;
    logic [2:0] bank;
    logic [8:0] addr;
  } quu_update_req_t;

endpackage

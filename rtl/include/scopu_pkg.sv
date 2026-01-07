// Implementation Stage: Functional
// =============================================================================
// File: scopu_pkg.sv
// Description: Global types, constants, and structs for S-COPU Accelerator
// Notes:
// - Aligned to architecture_spec v1.0 (Q2.14 geometry, Q3.13 joint angles)
// - Parameters are tied to system-level limits (P=4, MAX_SPHERES=64, etc.)
// =============================================================================

`timescale 1ns/1ps

package scopu_pkg;

  // -------------------------------------------------------------------------
  // 1. Global Parameters (aligned to spec)
  // -------------------------------------------------------------------------
  localparam int PARALLELISM = 4;  // P lanes
  localparam int NUM_CDUS = 4;     // Number of CDU cores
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
  localparam fp16_q214_t WORLD_SIZE = 16'sd29491; // 1.8m in Q2.14 (1.8 * 16384)

  // Step LUT: World_Size >> (level + 2)
  // level 0: 1.8/4 = 0.45    -> 7373
  // level 1: 1.8/8 = 0.225   -> 3686
  // level 2: 1.8/16 = 0.1125 -> 1843
  // level 3: 0.05625         -> 921
  // level 4: 0.028125        -> 460
  // level 5: 0.0140625       -> 230
  // level 6: 0.00703125      -> 115
  const fp16_q214_t OCTREE_STEP_LUT [7] = '{
    16'sd7373, 16'sd3686, 16'sd1843, 16'sd921, 16'sd460, 16'sd230, 16'sd115
  };

  localparam int VERSION_ID = 32'h0100_0000;  // G_VERSION reset value

  // -------------------------------------------------------------------------
  // 2. Numeric Formats
  // -------------------------------------------------------------------------
  // Geometry / pose: Q2.14 signed
  typedef logic signed [15:0] fp16_q214_t;

  // Joint angles: Q3.13 signed
  typedef logic signed [15:0] fp16_q313_t;

  // Intermediate math / counters: Q16.16 signed (for internal precision)
  typedef logic signed [31:0] fp32_q1616_t;

  // -------------------------------------------------------------------------
  // 3. Data Types & Structs (per spec 4.3/4.5)
  // -------------------------------------------------------------------------

  // Input joint angles packet (112b)
  typedef struct packed {
    fp16_q313_t [JOINT_DOF-1:0] angles;  // packed: [6:0] of [15:0]
  } joint_angles_t;

  // Pose packet: 3x3 R + t + link_id (row-major)
  typedef struct packed {
    fp16_q214_t            r00,     r01, r02;
    fp16_q214_t            r10,     r11, r12;
    fp16_q214_t            r20,     r21, r22;
    fp16_q214_t            tx,      ty,  tz;
    logic [LINK_IDX_W-1:0] link_id;
        logic [3:0]            _padding; // Align to 200 bits (25 bytes)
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
        logic [4:0]              _padding; // Align to 80 bits (10 bytes)
    } cdu_task_t;

    // CDU internal result packet
    typedef struct packed {
        logic                    collision;
        logic [SPHERE_IDX_W-1:0] sphere_idx;
        fp16_q214_t              cx;  // Needed for Predictor update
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

endpackage

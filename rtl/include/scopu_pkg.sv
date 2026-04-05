// Implementation Stage: Functional
// =============================================================================
// File: scopu_pkg.sv
// Description: Global types, constants, and structs for S-COPU Accelerator
// =============================================================================

`timescale 1ns / 1ps
`define DEM_LARGE
// `define USE_XILINX_BRAM

package scopu_pkg;

  // -------------------------------------------------------------------------
  // 1. Numeric Formats
  // -------------------------------------------------------------------------
  typedef logic signed [15:0] fp16_q214_t;
  typedef logic signed [15:0] fp16_q313_t;
  typedef logic signed [31:0] fp32_q1616_t;

  // -------------------------------------------------------------------------
  // 2. Global Parameters
  // -------------------------------------------------------------------------
  localparam int PARALLELISM = 4;  // P lanes
  localparam int NUM_PRED_CHANNELS = 2;  // Double Predictor
  localparam int NUM_CDUS = 16;  // Number of CDU cores per S-COPU instance (Total 16 in system)
  localparam int NUM_SCOPU_CORES = 16;  // Number of S-COPU instances in MPAccel

  localparam int MAX_SPHERES = 32;
  localparam int MAX_LINKS = 8;
  localparam int MAX_LINKS_URDF = 8;
  localparam int JOINT_DOF = 7;

  localparam int SPHERE_IDX_W = $clog2(MAX_SPHERES);
  localparam int LINK_IDX_W = $clog2(MAX_LINKS);
  localparam int LLUT_COUNT_W = $clog2(MAX_SPHERES);
  localparam int LLUT_ROW_W = (MAX_LINKS > 1) ? $clog2(MAX_LINKS) : 1;

  /* verilator lint_off UNUSEDPARAM */
  localparam int CHT_DEPTH = 4096;
  localparam int CHT_ADDR_W = $clog2(CHT_DEPTH);

  localparam int SRAM_WIDTH = 256;
  localparam int OCTREE_ADDR_WIDTH = 10;
  /* verilator lint_on UNUSEDPARAM */

  // -------------------------------------------------------------------------
  // Address Map Constants
  // -------------------------------------------------------------------------
  /* verilator lint_off UNUSEDPARAM */
  localparam logic [3:0] ADDR_BASE_CSR = 4'h0;
  /* verilator lint_on UNUSEDPARAM */
  localparam logic [3:0] ADDR_BASE_SGU = 4'h1;
  localparam logic [3:0] ADDR_BASE_CDU = 4'h2;
  localparam logic [3:0] ADDR_BASE_CHT = 4'h3;
  /* verilator lint_off UNUSEDPARAM */
  localparam logic [3:0] ADDR_BASE_SAS = 4'h4;
  /* verilator lint_on UNUSEDPARAM */

  // SGU Offsets
  localparam logic [11:0] SGU_REG_OFFSET_LLUT = 12'h000;
  localparam logic [11:0] SGU_REG_OFFSET_URDF = 12'h100;
  localparam logic [11:0] SGU_REG_OFFSET_GEOM = 12'h500;

  // CSR Offsets
  localparam logic [11:0] CSR_OFFSET_CTRL = 12'h000;
  localparam logic [11:0] CSR_OFFSET_STATUS = 12'h004;
  localparam logic [11:0] CSR_OFFSET_COLL_BITMAP = 12'h008;
  localparam logic [11:0] CSR_OFFSET_MOTION_STATUS = 12'h00C;

  // -------------------------------------------------------------------------
  // Micro-architectural Parameters
  // -------------------------------------------------------------------------
  // To be moved from module parameters to global constants for centralization.
  localparam int QUU_UPDATE_Q_DEPTH = 4;
  localparam int CHT_NUM_BANKS = 8;
  localparam int CHT_BANK_DEPTH = 512;
  localparam int CHT_DATA_W = 1;
`ifdef DEM_LARGE
  localparam int DEM_DEPTH_PER_CORE = 1024;
`else
  localparam int DEM_DEPTH_PER_CORE = 256;
`endif
  localparam int DEM_ADDR_W = $clog2(DEM_DEPTH_PER_CORE);
  localparam int OCTREE_DEGREE = 8;
  localparam int FK_INPUT_FIFO_DEPTH = 2;
  localparam int DISP_COLL_Q_DEPTH = 8;
  localparam int DISP_NONCOLL_Q_DEPTH = 32;

  // -------------------------------------------------------------------------
  // CDU & Octree Parameters
  // -------------------------------------------------------------------------
  localparam int CDU_STACK_DEPTH = 8;
  localparam int MAX_OCTREE_LEVELS = 6;
  localparam fp16_q214_t WORLD_SIZE = 16'sd32767;

  // Explicitly using unpacked array assignment pattern
  localparam fp16_q214_t OCTREE_STEP_LUT[0:6] = '{
      16'sd8192,
      16'sd4096,
      16'sd2048,
      16'sd1024,
      16'sd512,
      16'sd256,
      16'sd128
  };

  localparam int VERSION_ID = 32'h0100_0000;

  // -------------------------------------------------------------------------
  // 3. Shared Enums & Helper Types
  // -------------------------------------------------------------------------
  typedef enum logic [1:0] {
    AXIS_X     = 2'b00,
    AXIS_Y     = 2'b01,
    AXIS_Z     = 2'b10,
    AXIS_FIXED = 2'b11
  } axis_t;

  // Rotation IDs (0-23 cover all 24 right-handed orthogonal orientations)
  // Software/Testbench will map matrices to these IDs.

  // -------------------------------------------------------------------------
  // 4. Data Types & Structs
  // -------------------------------------------------------------------------

  typedef struct packed {fp16_q313_t [JOINT_DOF-1:0] angles;} joint_angles_t;

  typedef struct packed {
    logic [15:0]   motion_id;
    logic [15:0]   pose_count;
    joint_angles_t step_delta;
    joint_angles_t start_pose;
  } motion_metadata_t;

  typedef struct packed {
    logic [2:0]            _padding;
    logic [4:0]            rot_id;
    fp16_q214_t            tx;
    fp16_q214_t            ty;
    fp16_q214_t            tz;
    logic                  active;
    logic                  is_last;
    axis_t                 axis_type;
    logic [LINK_IDX_W-1:0] joint_idx;
    logic                  invert_axis;
  } link_param_t;

  typedef struct packed {
    logic [LLUT_COUNT_W-1:0] count;
    logic [LLUT_ROW_W-1:0]   start_row;
  } llut_entry_t;

  typedef struct packed {
    fp16_q214_t            tx,      ty, tz;
    logic [LINK_IDX_W-1:0] link_id;
  } pose_min_t;

  typedef struct packed {fp16_q214_t r2, cz, cy, cx;} sgu_local_sphere_t;

  typedef struct packed {
    fp16_q214_t            r00,      r01, r02;
    fp16_q214_t            r10,      r11, r12;
    fp16_q214_t            r20,      r21, r22;
    fp16_q214_t            tx,       ty,  tz;
    logic [LINK_IDX_W-1:0] link_id;
    logic [3:0]            _padding;
  } pose_t;

  typedef struct packed {
    logic [1:0]              _padding;
    fp16_q214_t              cx;
    fp16_q214_t              cy;
    fp16_q214_t              cz;
    fp16_q214_t              radius_sq;
    logic [SPHERE_IDX_W-1:0] sphere_idx;
    logic [LINK_IDX_W-1:0]   link_id;
    logic                    valid;
  } sphere_geo_t;

  typedef struct packed {
    sphere_geo_t geo;
    logic        is_potential_coll;
  } pred_packet_t;

  typedef struct packed {
    logic                    valid;
    logic [LINK_IDX_W-1:0]   link_id;
    logic [SPHERE_IDX_W-1:0] sphere_idx;
    fp16_q214_t              cx;
    fp16_q214_t              cy;
    fp16_q214_t              cz;
    fp16_q214_t              radius_sq;
    logic [4:0]              _padding;
  } cdu_task_t;

  typedef struct packed {
    logic [15:0]              child_status;
`ifdef DEM_LARGE
    logic [16-DEM_ADDR_W-1:0] _padding;
`endif
    logic [DEM_ADDR_W-1:0]    child_base_idx;
  } octree_node_t;

  localparam int OCT_CFG_DATA_WIDTH = $bits(octree_node_t);

  typedef struct packed {
    logic [DEM_ADDR_W-1:0] node_addr;
    fp16_q214_t            cx,              cy, cz;
    logic [2:0]            level;
    logic [3:0]            next_child_idx;
    logic [3:0]            popcount_offset;
    octree_node_t          node_data;
  } cdu_stack_entry_t;

  typedef struct packed {
    logic                    collision;
    logic [SPHERE_IDX_W-1:0] sphere_idx;
    fp16_q214_t              cx;
    fp16_q214_t              cy;
    fp16_q214_t              cz;
  } cdu_result_t;

  // result_t removed per interface simplification

  typedef struct packed {
    fp16_q214_t min_x, max_x;
    fp16_q214_t min_y, max_y;
    fp16_q214_t min_z, max_z;
  } aabb_t;

  typedef struct packed {
    logic       collision;
    logic [2:0] bank;
    logic [8:0] addr;
  } quu_update_req_t;

  typedef struct packed {
    logic       we;
    logic [2:0] bank;
    logic [8:0] addr;
    logic [CHT_DATA_W-1:0] data;
  } cht_write_req_t;

endpackage

// =============================================================================
// File: scopu_pkg.sv
// Description: Global types, constants, and structs for S-COPU Accelerator
// =============================================================================

package scopu_pkg;

    // -------------------------------------------------------------------------
    // 1. Global Parameters
    // -------------------------------------------------------------------------
    localparam DATA_WIDTH = 32;            // 32-bit Fixed Point (Selected by User)
    localparam FRACT_BITS = 16;            // Q16.16 Format
    localparam SPHERE_ID_WIDTH = 12;       // Supports up to 4096 spheres per robot
    localparam NUM_PREDICTORS = 4;         // P=4 Parallel Hash Units
    localparam NUM_CDUS = 4;               // 4 Parallel Collision Detection Units
    
    // Memory Sizes
    localparam CHT_ADDR_WIDTH = 10;        // 4KB CHT -> ~1024 Entries (32-bit)
    localparam OCTREE_ADDR_WIDTH = 10;     // Local SRAM for Octree (Configurable)

    // -------------------------------------------------------------------------
    // 2. Data Types & Structs
    // -------------------------------------------------------------------------
    
    // [Type 1] Fixed Point Number
    typedef logic signed [DATA_WIDTH-1:0] fix32_t;

    // [Type 2] Input: Link Transformation Matrix (Simplification for FK)
    // 假设上游已经把关节角转换为了每个 Link 的变换矩阵 T 和 R
    typedef struct packed {
        fix32_t t_x, t_y, t_z;      // Translation Vector
        fix32_t r00, r01, r02;      // Rotation Matrix Row 0
        fix32_t r10, r11, r12;      // Rotation Matrix Row 1
        fix32_t r20, r21, r22;      // Rotation Matrix Row 2
        logic [SPHERE_ID_WIDTH-1:0] base_sphere_id; // Start ID for this link
        logic [7:0] count;          // How many spheres on this link
    } link_transform_t;

    // [Type 3] Sphere Coordinate (Inter-module Payload)
    // Used between SGU -> Predictor -> Dispatcher -> CDU
    typedef struct packed {
        fix32_t center_x;
        fix32_t center_y;
        fix32_t center_z;
        fix32_t radius_sq;          // Pre-computed Radius Squared (Optim for CDU)
        logic [SPHERE_ID_WIDTH-1:0] global_id;
    } sphere_data_t;

    // [Type 4] Prediction Meta-data
    typedef struct packed {
        sphere_data_t sphere;
        logic is_safe;              // 1 = Safe (Pruned), 0 = Potential Collision
    } prediction_pkt_t;

    // [Type 5] Octree Node (Compact Format for SRAM)
    // Reference: MPAccel OOCD uses 24-bit, we align to 32-bit for standard SRAM
    // Format: | 8-bit Valid Mask | 8-bit Leaf Mask | 16-bit Child Pointer |
    typedef struct packed {
        logic [7:0]  valid_mask;    // Which of the 8 children exist/occupied
        logic [7:0]  leaf_mask;     // Which of the 8 children are leaf nodes
        logic [15:0] child_ptr;     // Base address for children nodes in SRAM
    } octree_node_t;

    // [Type 6] AABB for CDU internal calculation
    typedef struct packed {
        fix32_t min_x, max_x;
        fix32_t min_y, max_y;
        fix32_t min_z, max_z;
    } aabb_t;

endpackage
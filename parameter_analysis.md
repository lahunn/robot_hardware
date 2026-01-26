# RTL Parameter and Localparam Summary

This document lists all `parameter` and `localparam` definitions found in the RTL source code, along with their location, default value, and purpose.

## Global Constants (Packages)

These parameters are defined in central packages (`scopu_pkg.sv`, `sas_pkg.sv`) and are intended for global use across the accelerator.

| Parameter Name | Definition File Path | Default Value | Purpose |
| :--- | :--- | :--- | :--- |
| `PARALLELISM` | `rtl/include/scopu_pkg.sv` | `4` | Number of parallel processing lanes (e.g., in SGU, Predictor). |
| `NUM_CDUS` | `rtl/include/scopu_pkg.sv` | `4` | Number of Collision Detection Units in a cluster. |
| `MAX_SPHERES` | `rtl/include/scopu_pkg.sv` | `64` | Maximum number of spheres per robot model. |
| `MAX_LINKS` | `rtl/include/scopu_pkg.sv` | `16` | Maximum number of links per robot model. |
| `MAX_LINKS_URDF` | `rtl/include/scopu_pkg.sv` | `16` | Max links from URDF (used in legacy code, same as `MAX_LINKS`). |
| `JOINT_DOF` | `rtl/include/scopu_pkg.sv` | `7` | Degrees of freedom for the robot joint configuration. |
| `SPHERE_IDX_W` | `rtl/include/scopu_pkg.sv` | `$clog2(MAX_SPHERES)` | Bit width of the sphere index. |
| `LINK_IDX_W` | `rtl/include/scopu_pkg.sv` | `$clog2(MAX_LINKS)` | Bit width of the link index. |
| `CHT_DEPTH` | `rtl/include/scopu_pkg.sv` | `4096` | Total depth of the Collision History Table. |
| `CHT_ADDR_W` | `rtl/include/scopu_pkg.sv` | `$clog2(CHT_DEPTH)` | Address width for the CHT. |
| `SRAM_WIDTH` | `rtl/include/scopu_pkg.sv` | `256` | Global SRAM data width (e.g., for local geometry). |
| `OCTREE_ADDR_WIDTH`| `rtl/include/scopu_pkg.sv` | `10` | Address width for the octree memory. |
| `CDU_STACK_DEPTH` | `rtl/include/scopu_pkg.sv` | `8` | Stack depth in a CDU core for DFS traversal. |
| `MAX_OCTREE_LEVELS`| `rtl/include/scopu_pkg.sv` | `6` | Maximum depth of the octree. |
| `WORLD_SIZE` | `rtl/include/scopu_pkg.sv` | `16'sd32767` | Half-size of the workspace boundaries (Q2.14 format). |
| `VERSION_ID` | `rtl/include/scopu_pkg.sv` | `32'h0100_0000` | Hardware version identifier. |
| `SAS_NUM_PHYSICAL_CORES`| `rtl/include/sas_pkg.sv` | `4` | Number of physical S-COPU instances for the SAS. |
| `SAS_NUM_LOGICAL_MOTIONS`| `rtl/include/sas_pkg.sv`| `16` | Number of logical motion slots managed by SAS. |
| `SAS_CORE_IDX_W` | `rtl/include/sas_pkg.sv` | `$clog2(SAS_NUM_PHYSICAL_CORES)` | Bit width of the SAS core index. |
| `SAS_MOTION_IDX_W`| `rtl/include/sas_pkg.sv` | `$clog2(SAS_NUM_LOGICAL_MOTIONS)`| Bit width of the SAS motion index. |
| `ADDR_BASE_*` | `rtl/include/scopu_pkg.sv` | `4'h0` - `4'h4` | Base addresses for CSR, SGU, CDU, CHT, SAS modules. |
| `SGU_REG_OFFSET_*`| `rtl/include/scopu_pkg.sv` | `12'h000` - `12'h500`| Register offsets within the SGU address space. |
| `CSR_OFFSET_*` | `rtl/include/scopu_pkg.sv` | `12'h000` - `12'h00C`| Register offsets within the CSR address space. |
| `OCTREE_STEP_LUT`| `rtl/include/scopu_pkg.sv` | Array | LUT for octree cell sizes at different levels. |

## Module-level Parameters (`parameter`)

These parameters make individual modules configurable. They often default to a global constant from a package.

| Parameter Name | Definition File Path | Default Value | Purpose |
| :--- | :--- | :--- | :--- |
| `N_LANES` | `quu/quu.sv`, `top/cht_memory_controller.sv`, `predictor/predictor_subsystem.sv`, `sgu/sphere_gen_top.sv`, `sgu/parallel_transform_engine.sv` | `PARALLELISM` | This is a fundamental architectural constant already defined as `PARALLELISM` in `scopu_pkg.sv`. The parameterization is redundant for this project. **Recommendation:** Remove the parameter from these modules and have them directly use `PARALLELISM` from the imported `scopu_pkg`. |
| `N_CORES` | `top/result_collector.sv`, `cdu/cdu_cluster_top.sv` | `NUM_CDUS` | Identical to `N_LANES`, this is a core architectural constant defined as `NUM_CDUS` in `scopu_pkg.sv`. **Recommendation:** Remove the parameter and use `NUM_CDUS` directly from the package. |
| `UPDATE_Q_DEPTH` | `rtl/quu/quu.sv` | `4` | This is a specific micro-architectural detail of the QUU. It's a good candidate for centralization. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int QUU_UPDATE_Q_DEPTH = 4;`. |
| `NUM_BANKS` | `rtl/top/cht_memory_controller.sv` | `8` | Defines the CHT's banking structure. This is a core design choice. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int CHT_NUM_BANKS = 8;`. |
| `BANK_DEPTH` | `rtl/top/cht_memory_controller.sv` | `512` | Defines the depth of each CHT bank. `NUM_BANKS * BANK_DEPTH` equals the total `CHT_DEPTH`. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int CHT_BANK_DEPTH = 512;`. |
| `DATA_WIDTH` | `rtl/cdu/env_memory_wrapper.sv` | `24` | This width is directly tied to the size of `octree_node_t`. It should not be a configurable parameter. **Recommendation:** Change this to a `localparam` derived from the type: `localparam int DATA_WIDTH = $bits(octree_node_t);`. |
| `DEPTH` | `rtl/cdu/env_memory_wrapper.sv` | `256` | The depth of the Distributed Environment Memory (DEM) for each CDU core. This is an architectural constant. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int DEM_DEPTH_PER_CORE = 256;`. |
| `OCTREE_DEGREE`| `rtl/cdu/cdu_core.sv` | `8` | An octree fundamentally has 8 children. This will not change. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int OCTREE_DEGREE = 8;`. |
| `DATA_WIDTH` | `rtl/sgu/local_geom_sram.sv` | `256` | This is derived from `PARALLELISM * $bits(sgu_local_sphere_t)`. **Recommendation:** Convert to a `localparam` inside the module to make the dependency clear: `localparam int DATA_WIDTH = PARALLELISM * 64;`. |
| `DEPTH` | `rtl/sgu/local_geom_sram.sv` | `MAX_LINKS` | Already defaults to a global constant. **Recommendation:** Remove the parameter and use `MAX_LINKS` directly. |
| `INPUT_FIFO_DEPTH` | `rtl/sgu/fk_engine.sv` | `8` | A specific micro-architectural tuning parameter for the FK engine. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int FK_INPUT_FIFO_DEPTH = 8;`. |
| `COLL_Q_DEPTH` | `rtl/dispatcher/dispatcher_unit.sv` | `8` | The depth of the high-priority collision queue. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int DISP_COLL_Q_DEPTH = 8;`. |
| `NONCOLL_Q_DEPTH`| `rtl/dispatcher/dispatcher_unit.sv` | `32` | The depth of the low-priority non-collision queue. **Recommendation:** Move to `scopu_pkg.sv` as `localparam int DISP_NONCOLL_Q_DEPTH = 32;`. |
| `WIDTH`, `DEPTH`, `DATA_WIDTH`, `FIFO_DEPTH`, `INPUT_WIDTH`, `PROG_FULL_THRESH`, `N` | `rtl/common/*.sv` | Varies | These parameters are for generic, reusable "common" components (FIFOs, arbiters, SRAMs). They are intended to be configured at instantiation time. **Recommendation:** **DO NOT MOVE.** These parameters are used correctly and are essential for module reusability. |

## Internal Constants (`localparam`)

These parameters are calculated within a module and are not meant to be configured from outside.

| Parameter Name | Definition File Path | Value | Purpose |
| :--- | :--- | :--- | :--- |
| `RR_WIDTH` | `rtl/quu/quu.sv` | `$clog2(N_LANES)` | Bit width for the round-robin arbiter pointer. |
| `CNT_WIDTH` | `rtl/predictor/prediction_logic.sv`| `4` | Bit width for CHT collision/non-collision counters. |
| `GRID_MSB`/`LSB` | `rtl/predictor/spatial_hasher.sv`| `15`/`12` | Bit positions for coordinate hashing. |
| `CDU_IDX_W` | `rtl/dispatcher/dispatcher_unit.sv`| `$clog2(NUM_CDUS)`| Bit width for indexing CDU cores. |
| `ADDR_WIDTH`| `rtl/sgu/local_geom_sram.sv`| `$clog2(DEPTH)` | Address width for the geometry SRAM. |
| `SRAM_DATA_W`| `rtl/sgu/sphere_gen_top.sv` | `N_LANES * 64` | Total data width of the SRAM read port. |
| `PI_Q313`, etc. | `rtl/sgu/sin_cos_poly.sv` | `16'd25736`, etc.| Fixed-point constants for trigonometry calculations. |
| `SIN_C*`, `COS_C*`| `rtl/sgu/sin_cos_poly.sv` | `16'h4000`, etc.| Coefficients for the sin/cos polynomial approximation. |
| `ADDR_W` | `rtl/common/sync_fifo.sv` | `$clog2(DEPTH)` | Internal address width for the FIFO. |
| `*_ADDR_W`, etc. | `rtl/common/sram_asymmetric_fifo.sv` | Calculated | Internal address/data width calculations for the async FIFO. |
| `ADDR_W` | `rtl/sas/sas_metadata_sram.sv` | `$clog2(DEPTH)` | Internal address width for the metadata SRAM. |

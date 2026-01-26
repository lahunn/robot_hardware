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
| `N_LANES` | `rtl/quu/quu.sv` | `PARALLELISM` | Number of parallel input lanes processed by the QUU. |
| `UPDATE_Q_DEPTH`| `rtl/quu/quu.sv` | `4` | Depth of the internal per-lane FIFO for update requests. |
| `N_CORES` | `rtl/top/result_collector.sv` | `NUM_CDUS` | Number of CDU cores providing results. |
| `NUM_BANKS` | `rtl/top/cht_memory_controller.sv`| `8` | Number of memory banks in the CHT. |
| `N_LANES` | `rtl/top/cht_memory_controller.sv`| `PARALLELISM` | Number of parallel predictor lanes requesting CHT access. |
| `BANK_DEPTH`| `rtl/top/cht_memory_controller.sv`| `512` | Depth of each CHT memory bank (512 * 8 = 4096 total). |
| `N_CORES` | `rtl/cdu/cdu_cluster_top.sv`| `NUM_CDUS` | Number of CDU cores to instantiate in the cluster. |
| `DATA_WIDTH`| `rtl/cdu/env_memory_wrapper.sv` | `24` | Data width of the environment memory (for octree nodes). |
| `DEPTH` | `rtl/cdu/env_memory_wrapper.sv` | `256` | Depth of the environment memory. |
| `OCTREE_DEGREE` | `rtl/cdu/cdu_core.sv` | `8` | Number of children per octree node. |
| `N_LANES` | `rtl/predictor/predictor_subsystem.sv` | `PARALLELISM`| Number of parallel lanes in the prediction pipeline. |
| `DATA_WIDTH`| `rtl/sgu/local_geom_sram.sv`| `256` | Data width of the SRAM storing local sphere geometry. |
| `DEPTH` | `rtl/sgu/local_geom_sram.sv`| `MAX_LINKS` | Depth of the SRAM (one entry per link). |
| `N_LANES` | `rtl/sgu/sphere_gen_top.sv` | `PARALLELISM`| Number of parallel lanes for the transformation engine. |
| `INPUT_FIFO_DEPTH`| `rtl/sgu/fk_engine.sv` | `8` | Depth of the FIFO buffering incoming joint angles. |
| `N_LANES` | `rtl/sgu/parallel_transform_engine.sv`| `PARALLELISM`| Number of SIMD lanes for sphere transformation. |
| `N` | `rtl/common/arbiter_rr.sv` | `4` | Number of requestors for the round-robin arbiter. |
| `COLL_Q_DEPTH`| `rtl/dispatcher/dispatcher_unit.sv`| `8` | Depth of the high-priority queue for potential collisions. |
| `NONCOLL_Q_DEPTH`| `rtl/dispatcher/dispatcher_unit.sv`| `32` | Depth of the low-priority queue for safe spheres. |
| `WIDTH`/`DATA_WIDTH` | `rtl/common/*.sv` | `32` / `80` | Generic data width for common components like FIFOs, SRAMs. |
| `DEPTH`/`FIFO_DEPTH`| `rtl/common/*.sv` | `16` / `64` / `1024`| Generic depth for common components like FIFOs, SRAMs. |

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

This summary should give you a clear overview of the parameters used throughout the project.

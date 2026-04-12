# common_setup.tcl
# Common configuration for Synopsys tools

set DESIGN_NAME           "mpaccel_top"
set DESIGN_REF_DATA_PATH  ""

# Library Directory (Relative to work/, normalized)
set LIB_DIR               [file normalize "../../../lib/freepdk-45nm"]
set SRAM_DIR              [file normalize "../../../gen_sram/generated_sram"]

# Set Search Path
set search_path ". ../scripts ../constraints $LIB_DIR $SRAM_DIR/sram_512x1 $SRAM_DIR/sram_512x8 $SRAM_DIR/sram_512x8_sp $SRAM_DIR/sram_256x24 $SRAM_DIR/sram_1024x26 $SRAM_DIR/sram_64x32 $search_path"

# Library Settings
set TARGET_LIBRARY_FILES  "stdcells.db"
# SRAM Libraries (Compiled DBs)
set SRAM_LIBS             "sram_512x1_TT_1p0V_25C.db sram_512x8_TT_1p0V_25C.db sram_512x8_sp_TT_1p0V_25C.db sram_256x24_TT_1p0V_25C.db sram_1024x26_TT_1p0V_25C.db sram_64x32_TT_1p0V_25C.db "
set LINK_LIBRARY_FILES    "* $TARGET_LIBRARY_FILES $SRAM_LIBS"

# Design Hierarchy
set RTL_PATH "../../../rtl"
set INCLUDE_PATH "$RTL_PATH/include"

# Source File List
set RTL_FILES [list \
    "$INCLUDE_PATH/scopu_pkg.sv" \
    "$INCLUDE_PATH/fixed_point_pkg.sv" \
    "$INCLUDE_PATH/sas_pkg.sv" \
    "$INCLUDE_PATH/robot_params_pkg.sv" \
    "$RTL_PATH/common/sram_models/sram_1r1w_async.sv" \
    "$RTL_PATH/common/sram_models/sram_sdp.sv" \
    "$RTL_PATH/common/sram_models/sram_sp.sv" \
    "$RTL_PATH/common/sram_models/sram_dp.sv" \
    "$RTL_PATH/common/sync_fifo.sv" \
    "$RTL_PATH/common/arbiter_rr.sv" \
    "$RTL_PATH/common/fifo.sv" \
    "$RTL_PATH/common/skid_buffer.sv" \
    "$RTL_PATH/common/sram_asymmetric_fifo.sv" \
    "$RTL_PATH/sas/sas_interpolator_channel.sv" \
    "$RTL_PATH/sas/sas_metadata_sram.sv" \
    "$RTL_PATH/sas/sas_scheduler.sv" \
    "$RTL_PATH/sas/sas_top.sv" \
    "$RTL_PATH/sgu/sin_cos_poly.sv" \
    "$RTL_PATH/sgu/local_geom_sram.sv" \
    "$RTL_PATH/sgu/parallel_transform_engine.sv" \
    "$RTL_PATH/sgu/fk_engine.sv" \
    "$RTL_PATH/sgu/sphere_gen_top.sv" \
    "$RTL_PATH/predictor/spatial_hasher.sv" \
    "$RTL_PATH/predictor/prediction_logic.sv" \
    "$RTL_PATH/predictor/predictor_core.sv" \
    "$RTL_PATH/predictor/prediction_subsystem.sv" \
    "$RTL_PATH/dispatcher/dispatcher_unit.sv" \
    "$RTL_PATH/quu/quu_node_adapter.sv" \
    "$RTL_PATH/quu/global_quu.sv" \
    "$RTL_PATH/cdu/intersection_unit.sv" \
    "$RTL_PATH/cdu/env_memory_wrapper.sv" \
    "$RTL_PATH/cdu/cdu_core.sv" \
    "$RTL_PATH/cdu/cdu_cluster_top.sv" \
    "$RTL_PATH/cht/cht_memory_subsystem.sv" \
    "$RTL_PATH/top/mpaccel_csr.sv" \
    "$RTL_PATH/top/result_collector.sv" \
    "$RTL_PATH/top/s_copu_top.sv" \
    "$RTL_PATH/top/axi_full_slave.sv" \
    "$RTL_PATH/top/mpaccel_top.sv" \
]

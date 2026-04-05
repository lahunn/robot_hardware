// System Level Verification Filelist (Real RTL)

// Packages
../../../../rtl/include/scopu_pkg.sv
../../../../rtl/include/fixed_point_pkg.sv
../../../../rtl/include/robot_params_pkg.sv
../../../../rtl/include/sas_pkg.sv

// Common IPs
../../../../rtl/common/sram_models/sram_sp.sv
../../../../rtl/common/sram_models/sram_sdp.sv
../../../../rtl/common/sram_models/sram_1r1w_async.sv
../../../../rtl/common/fifo.sv
../../../../rtl/common/sync_fifo.sv
../../../../rtl/common/sram_asymmetric_fifo.sv

// S-COPU Components
../../../../rtl/sgu/sin_cos_poly.sv
../../../../rtl/sgu/fk_engine.sv
../../../../rtl/sgu/local_geom_sram.sv
../../../../rtl/sgu/parallel_transform_engine.sv
../../../../rtl/sgu/sphere_gen_top.sv

../../../../rtl/predictor/spatial_hasher.sv
../../../../rtl/predictor/prediction_logic.sv
../../../../rtl/predictor/predictor_core.sv
../../../../rtl/predictor/prediction_subsystem.sv

../../../../rtl/dispatcher/dispatcher_unit.sv

../../../../rtl/quu/quu_node_adapter.sv
../../../../rtl/quu/global_quu.sv

../../../../rtl/cdu/intersection_unit.sv
../../../../rtl/cdu/cdu_core.sv
../../../../rtl/cdu/env_memory_wrapper.sv
../../../../rtl/cdu/cdu_cluster_top.sv

// S-COPU Top Level Components
../../../../rtl/cht/cht_memory_subsystem.sv
../../../../rtl/top/result_collector.sv
../../../../rtl/top/s_copu_top.sv

// SAS Components
../../../../rtl/sas/sas_metadata_sram.sv
../../../../rtl/sas/sas_scheduler.sv
../../../../rtl/sas/sas_interpolator_channel.sv
../../../../rtl/sas/sas_top.sv

// MPAccel Top Components
../../../../rtl/top/axi_full_slave.sv
../../../../rtl/top/mpaccel_csr.sv
../../../../rtl/top/mpaccel_top.sv
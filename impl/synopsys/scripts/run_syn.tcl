# run_syn.tcl
# Main Synthesis Flow for Design Compiler

source -echo -verbose ../scripts/dc_setup.tcl

# 0. Compile SRAM Libraries if needed
set srams {
    "sram_512x1" "sram_512x1_TT_1p0V_25C"
    "sram_512x8" "sram_512x8_TT_1p0V_25C"
    "sram_256x24" "sram_256x24_TT_1p0V_25C"
    "sram_1024x26" "sram_1024x26_TT_1p0V_25C"
    "sram_64x32"  "sram_64x32_TT_1p0V_25C"
}

foreach {sram_name lib_name} $srams {
    set db_file "${lib_name}.db"
    set lib_file "${lib_name}.lib"
    
    # Check if DB exists in search path
    if {[file exists [which $db_file]] == 0} {
        echo "Compiling ${lib_file} to ${db_file}..."
        set lib_path [which $lib_file]
        if {$lib_path != ""} {
            read_lib $lib_path
            write_lib $lib_name -format db -output $db_file
        } else {
            echo "Error: Could not find ${lib_file} in search path!"
        }
    }
}

# 1. Read Design
analyze -format sverilog -define USE_SRAM_MACROS $RTL_FILES
elaborate $DESIGN_NAME
current_design $DESIGN_NAME

# 2. Check & Link
link
check_design > ../reports/check_design.rpt
apply_design_dependent_dc_options

# 3. Apply Constraints
source ../constraints/mpaccel.sdc

# --- Power Optimization Configuration ---
# Optimize clock gating for lower bitwidth registers
set_clock_gating_style -positive_edge_logic {latch and} \
                       -negative_edge_logic {latch or} \
                       -max_fanout 512 \
                       -num_stages 1 \
                       -minimum_bitwidth 4

# Read SAIF file for switching activity annotation
# set saif_path "../../../dv/cocotb/system/mpaccel_top/dump.saif"
# if {[file exists $saif_path]} {
#     # Annotation should be done before compile for power-driven synthesis
#     # and after elaborate/link.
#     # The SAIF starts with (INSTANCE mpaccel_top ...), which is our current top.
#     # Try mapping it directly.
#     read_saif -input $saif_path -instance_name $DESIGN_NAME
# } else {
#     echo "Warning: SAIF file not found at $saif_path, skipping power annotation."
# }

# Sprint mode: prioritize setup timing closure
set_cost_priority -delay
set_max_area 0

# 4. Compile
# Use -gate_clock for clock gating (Standard power optimization)
compile_ultra -gate_clock -retime

# Save post-initial-compile state
write_file -format ddc -hierarchy -output ../work/${DESIGN_NAME}_post_compile.ddc

compile_ultra -incremental -retime

# 5. Write Outputs
change_names -hierarchy -rules verilog
set verilogout_no_tri true
set verilogout_show_unconnected_pins false
set verilogout_equation false
set bus_naming_style {%s[%d]}
write_file -format verilog -hierarchy -output ../work/${DESIGN_NAME}.v
write_file -format ddc     -hierarchy -output ../work/${DESIGN_NAME}.ddc
write_sdf ../work/${DESIGN_NAME}.sdf

# 6. Reports
report_clock_gating -nosplit > ../reports/clock_gating.rpt
report_timing > ../reports/timing.rpt
report_timing -delay max -max_paths 10 > ../reports/timing_top10.rpt
report_timing -path full -delay max -max_paths 20 -nworst 3 -transition_time -capacitance > ../reports/timing_sprint_top20.rpt
report_qor > ../reports/qor.rpt
report_area -hierarchy -nosplit > ../reports/area.rpt
report_power -hierarchy -nosplit > ../reports/power.rpt
report_constraint -all_violators > ../reports/violators.rpt

# 7. Sub-module Reports
set sub_modules [list \
    "sas_top" \
    "s_copu_top" \
    "mpaccel_axi_wrapper" \
    "mpaccel_csr" \
    "sphere_gen_top" \
    "predictor_subsystem" \
    "cht_memory_subsystem" \
    "dispatcher_unit" \
    "cdu_cluster_top" \
    "global_quu" \
    "quu_node_adapter" \
    "result_collector" \
]

foreach mod $sub_modules {
    if {[get_designs -quiet $mod] != ""} {
        current_design $mod
        report_area > ../reports/area_${mod}.rpt
        report_power > ../reports/power_${mod}.rpt
    } else {
        echo "Warning: Design $mod not found (possibly ungrouped)." >> ../reports/missing_modules.log
    }
}

current_design $DESIGN_NAME

exit

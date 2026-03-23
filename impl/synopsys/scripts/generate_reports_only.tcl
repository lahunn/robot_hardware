# generate_reports_only.tcl
# Generates reports for sub-modules from a saved design database.
# This avoids re-running the entire synthesis flow.

# 1. Source common setup
source -echo -verbose ../scripts/dc_setup.tcl

# 2. Read the synthesized design database
# This assumes 'run_syn.tcl' has been executed and the .ddc file exists.
set ddc_file "../work/${DESIGN_NAME}.ddc"

if { ![file exists $ddc_file] } {
    echo "Error: Synthesized design file not found at $ddc_file"
    echo "Please run the main synthesis script (run_syn.tcl) first."
    exit 1
}

read_file -format ddc $ddc_file
current_design $DESIGN_NAME
link
apply_design_dependent_dc_options

echo "Successfully loaded synthesized design: $DESIGN_NAME"

# 3. Define the list of sub-modules for reporting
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
    "quu" \
    "result_collector" \
]

# Create reports directory if it doesn't exist
if { ![file isdirectory "../reports"] } {
    file mkdir "../reports"
}

# 4. Generate reports for each sub-module
echo "Generating reports for sub-modules..."

foreach mod $sub_modules {
    # Check if the module exists as a design in the database
    if {[llength [get_designs -quiet $mod]] > 0} {
        echo "  - Reporting on module: $mod"
        current_design $mod
        
        # Generate Area Report
        set area_report_file "../reports/area_${mod}.rpt"
        report_area -hierarchy > $area_report_file
        echo "    -> Area report saved to $area_report_file"

        # Generate Power Report (static)
        set power_report_file "../reports/power_${mod}.rpt"
        report_power > $power_report_file
        echo "    -> Power report saved to $power_report_file"
    } else {
        echo "Warning: Design '$mod' not found in the database. It might have been optimized away or ungrouped during synthesis."
    }
}

# 5. Restore top-level design context
current_design $DESIGN_NAME

echo "Sub-module reporting complete."
exit

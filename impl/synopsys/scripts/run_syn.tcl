# run_syn.tcl
# Main Synthesis Flow for Design Compiler

source -echo -verbose dc_setup.tcl

# 1. Read Design
analyze -format sverilog $RTL_FILES
elaborate $DESIGN_NAME
current_design $DESIGN_NAME

# 2. Check & Link
link
check_design > ../reports/check_design.rpt

# 3. Apply Constraints
source ../constraints/s_copu.sdc

# 4. Compile
compile_ultra -gate_clock

# 5. Write Outputs
write_file -format verilog -hierarchy -output ../work/${DESIGN_NAME}.v
write_file -format ddc     -hierarchy -output ../work/${DESIGN_NAME}.ddc
write_sdf ../work/${DESIGN_NAME}.sdf

# 6. Reports
report_timing > ../reports/timing.rpt
report_area   > ../reports/area.rpt
report_power  > ../reports/power.rpt
report_constraint -all_violators > ../reports/violators.rpt

exit

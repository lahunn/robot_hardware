# power_analysis.tcl
# Averaged Power Analysis using Design Compiler / PrimeTime PX

source -echo -verbose ../scripts/dc_setup.tcl

# 1. Read Design (Mapped Gate Level)
read_file -format verilog ../work/${DESIGN_NAME}.v
current_design $DESIGN_NAME
link

# 2. Read Activity (VCD or SAIF from Simulation)
# Note: User needs to generate this from cocotb
set activity_file "../work/sim_activity.saif"

if {[file exists $activity_file]} {
    read_saif -input $activity_file -instance_name "dut"
} else {
    set_switching_activity -static_probability 0.5 -toggle_rate 0.1 [all_inputs]
}

# 3. Report Power
report_power -analysis_effort high > ../reports/power_detailed.rpt

exit

# power_analysis.tcl
# Averaged Power Analysis using Design Compiler / PrimeTime PX

source -echo -verbose ../scripts/dc_setup.tcl

# 1. Read Design (Mapped Gate Level)
set gls_netlist "../work/${DESIGN_NAME}_gls.v"
set mapped_netlist "../work/${DESIGN_NAME}.v"
if {[file exists $gls_netlist]} {
    read_file -format verilog $gls_netlist
} else {
    read_file -format verilog $mapped_netlist
}
current_design $DESIGN_NAME
link
apply_design_dependent_dc_options

# 1.1 Load timing constraints for power context (clock, IO delays)
set sdc_file "../constraints/mpaccel.sdc"
if {[file exists $sdc_file]} {
    source $sdc_file
} else {
    # Fallback clock to avoid unconstrained power analysis.
    if {[sizeof_collection [get_ports clk]] > 0} {
        create_clock -name clk -period 2.5 [get_ports clk]
        set_clock_uncertainty 0.1 [get_clocks clk]
    }
}

# 2. Read Activity (VCD or SAIF from Simulation)
# Note: User needs to generate this from cocotb
set activity_file "../work/sim_activity_win.saif"

if {[file exists $activity_file]} {
    read_saif -input $activity_file -instance_name "$DESIGN_NAME"
} else {
    set_switching_activity -static_probability 0.5 -toggle_rate 0.1 [all_inputs]
}

# 3. Report Power
report_power -analysis_effort high > ../reports/power_detailed.rpt

exit

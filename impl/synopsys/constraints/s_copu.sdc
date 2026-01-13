# s_copu.sdc
# Timing constraints for S-COPU

set CLK_PERIOD 10.0
set CLK_NAME "clk"

create_clock -name $CLK_NAME -period $CLK_PERIOD [get_ports clk]
set_clock_uncertainty 0.1 [get_clocks $CLK_NAME]

# Input/Output Delays (estimated 20% of clock period)
set_input_delay  2.0 -clock $CLK_NAME [remove_from_collection [all_inputs] [get_ports clk]]
set_output_delay 2.0 -clock $CLK_NAME [all_outputs]

# Load/Drive settings
set_load 0.05 [all_outputs]
set_drive 0.1 [all_inputs]

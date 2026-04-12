# Timing constraint

set CLK_PERIOD 2.08
set CLK_NAME "clk"
set IO_PORTS_IN  [remove_from_collection [all_inputs] [get_ports clk]]
set IO_PORTS_OUT [all_outputs]

create_clock -name $CLK_NAME -period $CLK_PERIOD [get_ports clk]
set_clock_uncertainty 0 [get_clocks $CLK_NAME]

# Near-ideal I/O constraints for internal timing exploration.
set_input_delay  -max 0.0 -clock $CLK_NAME $IO_PORTS_IN
set_input_delay  -min 0.0 -clock $CLK_NAME $IO_PORTS_IN
set_output_delay -max 0.0 -clock $CLK_NAME $IO_PORTS_OUT
set_output_delay -min 0.0 -clock $CLK_NAME $IO_PORTS_OUT

# Keep I/O electrical effects minimal to avoid dominating in->reg / reg->out paths.
set_input_transition 0.01 $IO_PORTS_IN
set_drive 0 $IO_PORTS_IN
set_load 0.001 $IO_PORTS_OUT

source -echo -verbose ../scripts/dc_setup.tcl

# Reload synthesized design without re-running compile
read_file -format ddc ../work/${DESIGN_NAME}.ddc
current_design $DESIGN_NAME
link

# Normalize names and emit a simulator-friendly gate netlist
change_names -hierarchy -rules verilog
set verilogout_no_tri true
set verilogout_show_unconnected_pins false
set verilogout_equation false
set bus_naming_style {%s[%d]}

write_file -format verilog -hierarchy -output ../work/${DESIGN_NAME}_gls.v

exit

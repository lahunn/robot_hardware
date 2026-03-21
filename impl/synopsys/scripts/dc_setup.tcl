# dc_setup.tcl
# Design Compiler specific setup

source -echo -verbose ../scripts/common_setup.tcl

# Setup libraries
set target_library $TARGET_LIBRARY_FILES
set link_library   $LINK_LIBRARY_FILES

# Work directory
define_design_lib WORK -path ./work

# Optimization variables
set_host_options -max_cores 4
set compile_enable_constant_propagation_with_no_boundary_opt true
set compile_preserve_subdesign_interfaces false
set_boundary_optimization true
set_fix_multiple_port_nets -all -buffer_constants
set_max_area 0

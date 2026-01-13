# dc_setup.tcl
# Design Compiler specific setup

source -echo -verbose common_setup.tcl

# Setup libraries
set target_library $TARGET_LIBRARY_FILES
set link_library   $LINK_LIBRARY_FILES
set symbol_library $SYMBOL_LIBRARY_FILES

# Work directory
define_design_lib WORK -path ./work

# Optimization variables
set compile_enable_constant_propagation_with_no_boundary_opt true
set compile_preserve_subdesign_interfaces true

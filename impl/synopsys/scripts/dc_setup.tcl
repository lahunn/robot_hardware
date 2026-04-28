# dc_setup.tcl
# Design Compiler specific setup

source -echo -verbose ../scripts/common_setup.tcl

# Setup libraries
set target_library $TARGET_LIBRARY_FILES
set link_library   $LINK_LIBRARY_FILES

# Work directory
define_design_lib WORK -path ./work

# Global options (safe before current_design)
set_host_options -max_cores 4

# Design-dependent options (must run after read/elaborate + current_design + link)
proc apply_design_dependent_dc_options {} {
	set power_enable_analysis true
	set compile_enable_constant_propagation_with_no_boundary_opt true
	set compile_preserve_subdesign_interfaces false
	# Apply boundary optimization on current design if supported.
	if {[sizeof_collection [current_design]] > 0} {
		catch {set_boundary_optimization [current_design]}
	}
	set_fix_multiple_port_nets -all -buffer_constants
	set_max_area 0
}

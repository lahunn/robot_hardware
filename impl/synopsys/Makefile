# Makefile for Synopsys Design Compiler
# Usage:
#   make syn   - Run full synthesis
#   make power - Run power analysis
#   make gui   - Open Design Vision (GUI)
#   make clean - Wipe work/reports/logs

DC_SHELL = dc_shell -64bit
LOG_DIR  = logs
WORK_DIR = work
REPORT_DIR = reports
SCRIPT_DIR = scripts

.PHONY: syn power gui clean setup gen_sub_area export_gls

setup:
	mkdir -p $(WORK_DIR) $(LOG_DIR) ../$(REPORT_DIR)

syn: setup
	cd $(WORK_DIR) && $(DC_SHELL) -f ../$(SCRIPT_DIR)/run_syn.tcl | tee ../$(LOG_DIR)/syn.log

gen_sub_area: setup
	cd $(WORK_DIR) && $(DC_SHELL) -f ../$(SCRIPT_DIR)/generate_reports_only.tcl | tee ../$(LOG_DIR)/gen_sub_area.log

power: setup
	cd $(WORK_DIR) && $(DC_SHELL) -f ../$(SCRIPT_DIR)/power_analysis.tcl | tee ../$(LOG_DIR)/power.log

export_gls: setup
	cd $(WORK_DIR) && $(DC_SHELL) -f ../$(SCRIPT_DIR)/export_verilator_netlist.tcl | tee ../$(LOG_DIR)/export_gls.log

gui: setup
	cd $(WORK_DIR) && design_vision &

clean:
	rm -rf $(WORK_DIR)/*
	rm -rf $(LOG_DIR)/*
	rm -rf $(REPORT_DIR)/*
	rm -f  filenames.log command.log

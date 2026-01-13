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

.PHONY: syn power gui clean setup

setup:
	mkdir -p $(WORK_DIR) $(LOG_DIR) ../$(REPORT_DIR)

syn: setup
	cd $(WORK_DIR) && $(DC_SHELL) -f ../$(SCRIPT_DIR)/run_syn.tcl | tee ../$(LOG_DIR)/syn.log

power: setup
	cd $(WORK_DIR) && $(DC_SHELL) -f ../$(SCRIPT_DIR)/power_analysis.tcl | tee ../$(LOG_DIR)/power.log

gui: setup
	cd $(WORK_DIR) && design_vision &

clean:
	rm -rf $(WORK_DIR)/*
	rm -rf $(LOG_DIR)/*
	rm -rf ../$(REPORT_DIR)/*
	rm -f  filenames.log command.log

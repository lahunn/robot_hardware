# Makefile for Spyglass Lint/CDC
# Usage: 
#   make lint  - Run RTL Linting
#   make cdc   - Run CDC Verification
#   make gui   - Open Spyglass GUI
#   make clean - Remove generated files

SPYGLASS = spyglass
PRJ_FILE = mpaccel_project.prj

.PHONY: lint cdc gui clean

lint:
	$(SPYGLASS) -project $(PRJ_FILE) -goal lint/lint_rtl -batch

cdc:
	$(SPYGLASS) -project $(PRJ_FILE) -goal cdc/cdc_verify_struct -batch

gui:
	$(SPYGLASS) -project $(PRJ_FILE) &

clean:
	rm -rf spyglass-* *.log WORK
	rm -rf BATCH_LOG

SIM ?= verilator
TOPLEVEL_LANG ?= verilog

VERILOG_SOURCES += $(shell cat sas_scheduler.f)

TOPLEVEL = sas_scheduler
MODULE = test_sas_scheduler

# Verilator settings
EXTRA_ARGS += --trace --trace-structs --Wno-WIDTH --Wno-CASEINCOMPLETE -GNUM_CHANNELS=8

include $(shell cocotb-config --makefiles)/Makefile.sim

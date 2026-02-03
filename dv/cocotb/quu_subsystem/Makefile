SIM ?= verilator
TOPLEVEL_LANG ?= verilog
EXTRA_ARGS += --trace --trace-structs --Wno-fatal --timing

VERILOG_SOURCES = $(shell cat quu_subsystem.f)

TOPLEVEL = quu_subsystem_wrapper
MODULE = test_quu_subsystem

SIM_BUILD = sim_build

include $(shell cocotb-config --makefiles)/Makefile.sim

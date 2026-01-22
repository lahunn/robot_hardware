# Makefile

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Source Files
VERILOG_SOURCES = $(shell cat metadata_sram.f)

# File list approach (Optional, if using .f file)
# COMPILE_ARGS += -f $(PWD)/metadata_sram.f

# Top Module
TOPLEVEL = sas_metadata_sram

# Test Module
MODULE = test_metadata_sram

include $(shell cocotb-config --makefiles)/Makefile.sim

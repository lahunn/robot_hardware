# Makefile

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Source Files
VERILOG_SOURCES = $(shell cat mpaccel_top.f)

# Top Module
TOPLEVEL = mpaccel_top

# Test Module
MODULE = test_mpaccel_top

# Enable Waveform Generation (VCD)
EXTRA_ARGS += --trace --trace-structs

include $(shell cocotb-config --makefiles)/Makefile.sim

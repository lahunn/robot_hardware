# Makefile

# Defaults
SIM ?= verilator
TOPLEVEL_LANG ?= verilog

# Source Files
F ?= mpaccel_top.f
VERILOG_SOURCES = $(shell grep -v '^\s*//' $(F) | grep -v '^\s*$$')

# Top Module
TOPLEVEL = mpaccel_top

# Test Module
MODULE ?= test_mpaccel_system

# Enable Waveform Generation (VCD)
EXTRA_ARGS += --trace --trace-structs

include $(shell cocotb-config --makefiles)/Makefile.sim
#   - sgu_top
#   - s_copu_top
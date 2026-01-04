SIM ?= verilator
TOPLEVEL_LANG ?= verilog

EXTRA_ARGS += --trace --trace-structs --Wno-fatal

VERILOG_SOURCES = $(shell cat utils/axi.f)

# TOPLEVEL is the name of the toplevel module in your Verilog or VHDL file
TOPLEVEL ?= s_copu_axi_wrapper

# MODULE is the basename of the Python test file
MODULE ?= tests.test_axi_wrapper

SIM_BUILD ?= sim_build_axi
COCOTB_RESULTS_FILE ?= $(SIM_BUILD)/results.xml

include $(shell cocotb-config --makefiles)/Makefile.sim

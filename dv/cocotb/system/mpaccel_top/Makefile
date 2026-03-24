# Makefile (simulator selector)
# Usage:
#   make                             # default Verilator flow
#   make SIMULATOR=verilator         # explicitly use Verilator flow
#   make SIMULATOR=vcs vcs_gls       # VCS GLS with VPD dump
#   make SIMULATOR=vcs vcs_gls_saif  # VCS GLS + SAIF generation

# Redirect all output to sim_run.log
ifeq ($(SIM_LOG),)
all:
	@$(MAKE) $(MAKECMDGOALS) SIM_LOG=1 2>&1 | tee sim_run.log
else

SIMULATOR ?= verilator

ifeq ($(SIMULATOR),verilator)
include Makefile.verilator
else ifeq ($(SIMULATOR),vcs)
include Makefile.vcs
else
$(error Unsupported SIMULATOR='$(SIMULATOR)'. Use 'verilator' or 'vcs')
endif

endif

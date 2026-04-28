#!/bin/bash

# view_gls.sh
# Opens Synopsys Verdi with the GLS netlist and FSDB waveform.

PROJECT_ROOT="../../../../"
WAVEFORM="dump.fsdb"
FILELIST="mpaccel_top_gls.f"

# Check for waveform
if [ ! -f "$WAVEFORM" ]; then
    echo "Error: Waveform file $WAVEFORM not found! Please run: make GLS=1 SIM=vcs DUMP=1"
    exit 1
fi

# Run Verdi
# -sv: SystemVerilog
# -f:  Filelist
# -ssf: FSDB file
verdi -sv -f $FILELIST -ssf $WAVEFORM &

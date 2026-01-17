#!/bin/bash
# run_lib2db.sh
# Wrapper to run Synopsys Library Compiler (lc_shell) for .lib -> .db conversion

# Resolve the directory where this script resides
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Define the work directory (where logs and temp files go)
WORK_DIR="$SCRIPT_DIR/../work"

# Create work directory if it doesn't exist
mkdir -p "$WORK_DIR"

# Navigate to work directory
cd "$WORK_DIR" || exit 1

echo "Running lc_shell to convert .lib files to .db..."
echo "Log file: $WORK_DIR/lib2db.log"

# Execute lc_shell
# Check if lc_shell is in PATH, otherwise warn user
if ! command -v lc_shell &> /dev/null; then
    echo "Error: 'lc_shell' not found in PATH."
    echo "Please ensure Synopsys environment variables are set."
    exit 1
fi

lc_shell -f "$SCRIPT_DIR/lib2db.tcl" | tee lib2db.log

echo "Done."

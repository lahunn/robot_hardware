#!/bin/bash

# 1. Setup Environment
PROJECT_ROOT=$(pwd)
OPENRAM_DIR="/home/lanh/tools/OpenRAM"

export OPENRAM_HOME="${OPENRAM_DIR}/compiler"
export OPENRAM_TECH="${OPENRAM_DIR}/technology"
export PYTHONPATH="${OPENRAM_HOME}:${PYTHONPATH}"

# Check for miniconda (optional)
if [ -d "${OPENRAM_DIR}/miniconda" ]; then
    source "${OPENRAM_DIR}/miniconda/bin/activate"
fi

# 2. Create Output Directories
mkdir -p generated_sram/sram_512x8
mkdir -p generated_sram/sram_256x24

# 3. Run Generator for CHT (512x8)
echo "=========================================="
echo "Generating CHT SRAM (512x8)..."
echo "=========================================="
python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_cht.py

# 4. Run Generator for DEM (256x24)
echo ""
echo "=========================================="
echo "Generating DEM SRAM (256x24)..."
echo "=========================================="
python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_dem.py

echo ""
echo "=========================================="
echo "Generation Complete."
echo "Results in:"
echo "  - generated_sram/sram_512x8"
echo "  - generated_sram/sram_256x24"
echo "=========================================="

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
mkdir -p generated_sram/sram_512x1
mkdir -p generated_sram/sram_512x8_sp
mkdir -p generated_sram/sram_256x24
mkdir -p generated_sram/sram_16x256
mkdir -p generated_sram/sram_64x320
mkdir -p generated_sram/sram_16x224
mkdir -p generated_sram/sram_1024x112
mkdir -p generated_sram/sram_64x32

# 3. Run Generator for CHT (512x1)
# echo "=========================================="
# echo "Generating CHT SRAM (512x1)..."
# echo "=========================================="
# python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_cht.py

# 4. Run Generator for QUU (512x8, 1RW)
# echo ""
# echo "=========================================="
# echo "Generating QUU SRAM (512x8, 1RW)..."
# echo "=========================================="
# python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_quu.py

# 5. Run Generator for DEM (256x24)
# echo ""
# echo "=========================================="
# echo "Generating DEM SRAM (256x24)..."
# echo "=========================================="
# python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_26_1024.py

# 6. Run Generator for SGU (16x256)
# echo ""
# echo "=========================================="
# echo "Generating SGU SRAM (16x256)..."
# echo "Skipping: 16-depth memory is better implemented as registers."
# echo "=========================================="
# python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_sgu.py

# 7. Run Generator for Q_NONCOLL (64x320)
# echo ""
# echo "=========================================="
# echo "Generating Q_NONCOLL SRAM (64x320)..."
# echo "=========================================="
# python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_q_noncoll.py

# 8. Run Generator for FK (16x224)
# echo ""
# echo "=========================================="
# echo "Generating FK SRAM (16x224)..."
# echo "Skipping: 16-depth memory is better implemented as registers."
# echo "=========================================="
# python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_fk.py

# 9. Run Generator for SAS (1024x112)
# echo ""
# echo "=========================================="
# echo "Generating SAS SRAM (1024x112)..."
# echo "=========================================="
# python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_sas.py

# 10. Run Generator for Q_NONCOLL Slice (64x32)
echo ""
echo "=========================================="
echo "Generating Q_NONCOLL Slice SRAM (64x32)..."
echo "=========================================="
python3 "${OPENRAM_DIR}/sram_compiler.py" sram_config_q_noncoll_32x64.py

echo ""
echo "=========================================="
echo "Generation Complete."
echo "Results in:"
echo "  - generated_sram/sram_512x1"
echo "  - generated_sram/sram_512x8_sp"
echo "  - generated_sram/sram_256x24"
# echo "  - generated_sram/sram_16x256 (Skipped)"
# echo "  - generated_sram/sram_64x320"
# echo "  - generated_sram/sram_16x224 (Skipped)"
echo "  - generated_sram/sram_1024x112"
echo "  - generated_sram/sram_64x32"
echo "=========================================="

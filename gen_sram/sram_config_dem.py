# SRAM Configuration for DEM (Distributed Environment Memory)
# Size: 256 words x 24 bits (6KB total)
# Technology: FreePDK45

# --- SRAM Specs ---
word_size = 24
num_words = 256

# --- Technology ---
tech_name = "freepdk45"

# --- Ports (1RW) ---
num_rw_ports = 1
num_r_ports = 0
num_w_ports = 0

# --- Output ---
output_path = "generated_sram/sram_256x24"
output_name = "sram_256x24"

# --- Verification & Optimization ---
# Disable DRC/LVS for speed/compatibility in this environment
check_lvsdrc = False 
# Only generate the nominal corner (TT, 25C, 1.0V) to save time
nominal_corner_only = True

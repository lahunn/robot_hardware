# SRAM Configuration for SGU (Sphere Generation Unit)
# Size: 16 words x 256 bits (4Kb / 0.5KB total)
# Technology: FreePDK45

# --- SRAM Specs ---
word_size = 256
num_words = 16

# --- Technology ---
tech_name = "freepdk45"

# --- Ports (1RW) ---
num_rw_ports = 1
num_r_ports = 0
num_w_ports = 0

# --- Output ---
output_path = "generated_sram/sram_16x256"
output_name = "sram_16x256"

# --- Verification & Optimization ---
# Disable DRC/LVS for speed/compatibility in this environment
check_lvsdrc = False 
# Only generate the nominal corner (TT, 25C, 1.0V) to save time
nominal_corner_only = True

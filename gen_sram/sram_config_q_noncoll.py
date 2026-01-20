# SRAM Configuration for Q_NONCOLL (Asymmetric FIFO Buffer)
# Size: 64 words x 320 bits (20Kb / 2.5KB total)
# Technology: FreePDK45

# --- SRAM Specs ---
word_size = 320
num_words = 64

# --- Technology ---
tech_name = "freepdk45"

# --- Ports (1R1W) ---
num_rw_ports = 0
num_r_ports = 1
num_w_ports = 1

# --- Output ---
output_path = "generated_sram/sram_64x320"
output_name = "sram_64x320"

# --- Verification & Optimization ---
# Disable DRC/LVS for speed/compatibility in this environment
check_lvsdrc = False 
# Only generate the nominal corner (TT, 25C, 1.0V) to save time
nominal_corner_only = True

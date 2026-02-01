# SRAM Configuration for SAS Pose Buffer
# Size: 1024 words x 112 bits
# Technology: FreePDK45

# --- SRAM Specs ---
word_size = 112
write_size = 112
num_words = 1024
words_per_row = 2

# --- Technology ---
tech_name = "freepdk45"

# --- Ports (1R1W) ---
num_rw_ports = 0
num_r_ports = 1
num_w_ports = 1

# --- Output ---
output_path = "generated_sram/sram_1024x112"
output_name = "sram_1024x112"

# --- Verification & Optimization ---
# Disable DRC/LVS for speed/compatibility in this environment
check_lvsdrc = False 
# Only generate the nominal corner (TT, 25C, 1.0V) to save time
nominal_corner_only = True

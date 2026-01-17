# lib2db.tcl
# Script to convert all .lib files in gen_sram/generated_sram to .db using Library Compiler

# Define the root directory for SRAMs
set SRAM_ROOT [file normalize "../../../gen_sram/generated_sram"]

puts "----------------------------------------------------------------"
puts "Starting .lib to .db conversion"
puts "Looking in: $SRAM_ROOT"
puts "----------------------------------------------------------------"

# Find all subdirectories in the generated_sram folder
set sram_dirs [glob -nocomplain -type d "$SRAM_ROOT/*"]

foreach dir $sram_dirs {
    # Find .lib files in each subdirectory
    set lib_files [glob -nocomplain "$dir/*.lib"]
    
    foreach lib_file $lib_files {
        set lib_name [file rootname [file tail $lib_file]]
        set db_file "[file dirname $lib_file]/${lib_name}.db"
        
        puts "Processing: $lib_file"

        # Extract true library name from file content to ensure write_lib finds the correct library
        set fp [open $lib_file r]
        set lib_name_in_file ""
        while {[gets $fp line] >= 0} {
            if {[regexp {^\s*library\s*\(([^)]+)\)} $line match captured_name]} {
                set lib_name_in_file [string trim $captured_name]
                break
            }
        }
        close $fp
        
        if {$lib_name_in_file eq ""} {
             puts "Warning: Could not extract library name from $lib_file. Using filename derived name: $lib_name"
             set lib_name_in_file $lib_name
        } else {
             puts "Extracted library name: $lib_name_in_file"
        }
        
        # 1. Read the .lib file
        # 'read_lib' loads the library into memory. The library name usually comes from the file content,
        # but usually matches the filename.
        if {[catch {read_lib $lib_file} err]} {
            puts "Error reading $lib_file: $err"
            continue
        }
        
        # 2. Write the .db file
        # We assume the library name in memory matches the filename root.
        # If the internal library name is different, one might need to use 'get_libs' to find it.
        # Here we use the filename root which is standard practice for generated SRAMs.
        puts "Writing .db to: $db_file"
        if {[catch {write_lib $lib_name_in_file -format db -output $db_file} err]} {
            puts "Error writing $db_file: $err"
        } else {
            puts "Success: $db_file generated."
        }
        
        # Optional: remove library from memory to keep things clean
        # remove_design -all ;# For DC, but for LC usually we just move on.
    }
}

puts "----------------------------------------------------------------"
puts "Conversion complete."
exit

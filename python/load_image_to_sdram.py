import subprocess
import sys
import os

if len(sys.argv) < 2:
    print("Usage: python load_image_to_sdram.py image.bin")
    sys.exit(1)

image_file = sys.argv[1]

if not os.path.isfile(image_file):
    print(f"Error: File '{image_file}' not found.")
    sys.exit(1)

# TCL script that talks to quartus_stp
TCL_SCRIPT = "write_sdram.tcl"

tcl = f"""
# Find JTAG master node
set master_path [lindex [get_service_paths master] 0]
if {{ $master_path eq "" }} {{
    puts "Error: No JTAG master found"
    exit
}}

open_service master $master_path

puts "== SDRAM Writer =="
puts "Writing {image_file} to SDRAM starting at address 0x000000"

# Read binary file
set fd [open "{image_file}" r]
fconfigure $fd -translation binary
set data [read $fd]
close $fd

set length [string length $data]
puts "File size: $length bytes"

set addr 0

# Write each byte into SDRAM address space
for {{set i 0}} {{$i < $length}} {{incr i}} {{
    set byte [scan [string index $data $i] %c]
    master_write_8 $master_path $addr $byte
    incr addr
}}

puts "Done. Wrote $addr bytes to SDRAM."
close_service master $master_path
"""

with open(TCL_SCRIPT, "w") as f:
    f.write(tcl)

# Call Quartus STP to run the TCL script
subprocess.run(["quartus_stp", "-t", TCL_SCRIPT])

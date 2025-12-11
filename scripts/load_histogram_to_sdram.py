import subprocess
import numpy as np
import sys

if len(sys.argv) != 2:
    print("Usage: load_histogram_to_sdram.py histogram.bin")
    sys.exit(1)

hist = np.fromfile(sys.argv[1], dtype=np.uint16)
if len(hist) != 1024:
    print("Histogram must contain exactly 1024 uint16 values.")
    sys.exit(1)

# Write a temporary Tcl script
tcl = """
open_service master
set m [get_service_paths master]

# write 1024 words to address 0
"""

for i, val in enumerate(hist):
    tcl += f"master_write_16 $m 0x{i*2:X} {int(val)}\n"

tcl += "close_service master\n"

with open("write_sdram.tcl", "w") as f:
    f.write(tcl)

subprocess.call(["quartus_stp", "-t", "write_sdram.tcl"])
print("✔ SDRAM histogram loaded successfully.")

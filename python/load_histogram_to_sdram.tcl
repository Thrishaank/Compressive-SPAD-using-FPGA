# ================================
# load_histogram_to_sdram.tcl
# ================================

# Arguments:
#   quartus_stp -t load_histogram_to_sdram.tcl hist.bin

set filename [lindex $argv 0]
set base_addr 0x00000000

if {![file exists $filename]} {
    puts "ERROR: histogram file not found: $filename"
    exit 1
}

puts "Opening System Console..."
open_service master
set master [claim_service master 0]

puts "Loading histogram file..."
set fp [open $filename "rb"]

set idx 0
while {![eof $fp]} {
    binary scan [read $fp 2] "S" value

    set addr [expr {$base_addr + $idx*2}]
    master_write_16 $master $addr $value

    incr idx
}
close $fp

puts "Done: Loaded $idx entries into SDRAM."
close_service master

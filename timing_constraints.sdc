# ======================================================================
# DE0-Nano RLE Image Compressor — Timing Constraints (SDC)
# Target device: Cyclone IV EP4CE22F17C6
# System Clock: 50 MHz
# SDRAM clock: 50 MHz (same phase)
# ======================================================================


# ----------------------------------------------------------------------
# 1. Create the 50 MHz base clock
# ----------------------------------------------------------------------
create_clock -name clk50 -period 20.000 [get_ports {CLOCK_50}]


# ----------------------------------------------------------------------
# 2. Set false paths on asynchronous reset
# ----------------------------------------------------------------------
set_false_path -from [get_ports {KEY0}] -to [all_registers]


# ----------------------------------------------------------------------
# 3. SDRAM Output Delay Constraints
#
# SDRAM runs at 50 MHz, same phase as system clock.
# External timing must be constrained so Quartus performs
# proper IO timing optimization on the DRAM address/control bus.
# ----------------------------------------------------------------------

# Address lines
set_output_delay -clock clk50 3.0 [get_ports {DRAM_ADDR[*]}]
# Bank address
set_output_delay -clock clk50 3.0 [get_ports {DRAM_BA[*]}]

# Control lines
set_output_delay -clock clk50 3.0 [get_ports {DRAM_RAS_N}]
set_output_delay -clock clk50 3.0 [get_ports {DRAM_CAS_N}]
set_output_delay -clock clk50 3.0 [get_ports {DRAM_WE_N}]
set_output_delay -clock clk50 3.0 [get_ports {DRAM_CS_N}]
set_output_delay -clock clk50 3.0 [get_ports {DRAM_CKE}]
set_output_delay -clock clk50 3.0 [get_ports {DRAM_LDQM}]
set_output_delay -clock clk50 3.0 [get_ports {DRAM_UDQM}]

# SDRAM CLK pin
set_output_delay -clock clk50 0.5 [get_ports {DRAM_CLK}]


# ----------------------------------------------------------------------
# 4. SDRAM Input Delay Constraints
#
# Data (DQ) returns from SDRAM.
# Cyclone IV + IS42S16160B typical input window ~1.8ns–5ns.
# ----------------------------------------------------------------------
set_input_delay -clock clk50 2.5 [get_ports {DRAM_DQ[*]}]


# ----------------------------------------------------------------------
# 5. UART timing constraints
#
# UART TX is *output only*.
# No input timing required.
# ----------------------------------------------------------------------
set_output_delay -clock clk50 5.0 [get_ports {UART_TX}]


# ----------------------------------------------------------------------
# 6. Remove any timing analysis on tri-state turn-around
# ----------------------------------------------------------------------
set_false_path -from [get_ports {DRAM_DQ[*]}] -to [get_ports {DRAM_DQ[*]}]


# ----------------------------------------------------------------------
# 7. Allow Quartus to treat SDRAM as “system synchronous”
# ----------------------------------------------------------------------
derive_pll_clocks
derive_clock_uncertainty

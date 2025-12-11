# ======================================================================
# DE0-Nano SPAD Compression — Timing Constraints (SDC)
# Target: Cyclone IV EP4CE22F17C6
# System Clock: 50 MHz (20 ns)
# ======================================================================

# ----------------------------------------------------------------------
# 1. Base clock
# ----------------------------------------------------------------------
create_clock -name clk50 -period 20.0 [get_ports {CLOCK_50}]

# ----------------------------------------------------------------------
# 2. Asynchronous reset (false-path)
# ----------------------------------------------------------------------
set_false_path -from [get_ports {KEY[0]}]

# ----------------------------------------------------------------------
# 3. SDRAM output delays (FPGA → SDRAM)
#    Based on IS42S16160B timing:
#    tIS ≈ 1.5ns, tIH ≈ 0.8ns
# ----------------------------------------------------------------------
set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_ADDR[*]}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_ADDR[*]}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_BA[*]}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_BA[*]}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_RAS_N}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_RAS_N}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_CAS_N}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_CAS_N}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_WE_N}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_WE_N}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_CS_N}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_CS_N}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_CKE}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_CKE}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_LDQM}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_LDQM}]

set_output_delay -clock clk50 -max 2.0  [get_ports {DRAM_UDQM}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_UDQM}]

# SDRAM clock (should lead address/control slightly)
set_output_delay -clock clk50 -max 0.5 [get_ports {DRAM_CLK}]
set_output_delay -clock clk50 -min -0.5 [get_ports {DRAM_CLK}]

# ----------------------------------------------------------------------
# 4. SDRAM input delays (SDRAM → FPGA)
# ----------------------------------------------------------------------
set_input_delay -clock clk50 -max 2.5 [get_ports {DRAM_DQ[*]}]
set_input_delay -clock clk50 -min 1.0 [get_ports {DRAM_DQ[*]}]

# ----------------------------------------------------------------------
# 5. UART TX output timing
# ----------------------------------------------------------------------
set_output_delay -clock clk50 -max 5.0 [get_ports {UART_TX}]
set_output_delay -clock clk50 -min -1.0 [get_ports {UART_TX}]

# ----------------------------------------------------------------------
# 6. Ignore tri-state bus turnaround
# ----------------------------------------------------------------------
set_false_path -from [get_ports {DRAM_DQ[*]}] -to [get_ports {DRAM_DQ[*]}]

# ----------------------------------------------------------------------
# 7. Standard Quartus extensions
# ----------------------------------------------------------------------
derive_pll_clocks
derive_clock_uncertainty

#!/usr/bin/env python3
"""
Simple end-to-end verification: Run simulation and compare output.
This automates the entire workflow without needing real FPGA hardware.
"""

import subprocess
import os
import sys
import numpy as np
from compress_reference import compress_histogram, pack_bytes_little_endian

FRAME_BYTES = 168
K = 42

def run_simulation(testbench="tb_top"):
    """Run ModelSim simulation and capture output."""
    print("="*60)
    print("STEP 1: Running ModelSim simulation...")
    print("="*60)
    
    commands = [
        "vlib work",
        f"vlog -sv test/{testbench}.sv rtl/*.sv",
        f'vsim -c -do "run 50ms; exit" work.{testbench} > sim_output.log 2>&1'
    ]
    
    for cmd in commands:
        print(f"  > {cmd}")
        result = subprocess.run(cmd, shell=True, cwd=os.getcwd())
        if result.returncode != 0 and "vlog" in cmd:
            print(f"❌ Compilation failed!")
            return False
    
    print("✅ Simulation completed")
    return True

def extract_uart_bytes_from_log(log_file="sim_output.log"):
    """Extract UART bytes from simulation log."""
    print("\n" + "="*60)
    print("STEP 2: Extracting UART bytes from log...")
    print("="*60)
    
    uart_bytes = []
    
    try:
        with open(log_file, 'r', encoding='utf-8', errors='ignore') as f:
            for line in f:
                # Look for: [TB_RX] Byte X -> YY
                if '[TB_RX] Byte' in line and '->' in line:
                    parts = line.strip().split('->')
                    if len(parts) >= 2:
                        hex_str = parts[1].strip()
                        try:
                            byte_val = int(hex_str, 16)
                            uart_bytes.append(byte_val)
                        except ValueError:
                            continue
    except FileNotFoundError:
        print(f"❌ Log file not found: {log_file}")
        return None
    
    print(f"✅ Extracted {len(uart_bytes)} bytes")
    
    if len(uart_bytes) != FRAME_BYTES:
        print(f"⚠️  Warning: Expected {FRAME_BYTES} bytes, got {len(uart_bytes)}")
    
    # Show first few
    if len(uart_bytes) > 0:
        print("\nFirst 8 bytes:")
        for i in range(min(8, len(uart_bytes))):
            print(f"  Byte {i}: 0x{uart_bytes[i]:02X}")
    
    return uart_bytes

def load_histogram_from_sim(log_file="sim_output.log"):
    """
    Extract the histogram values used by simulation.
    The testbench generates random histogram, so we need to extract it.
    """
    print("\n" + "="*60)
    print("STEP 3: Extracting histogram from simulation...")
    print("="*60)
    
    # For now, return None and we'll use external histogram file
    # In future, could parse histogram values from simulation output
    print("⚠️  Using external histogram file (testbench uses $random)")
    return None

def decode_bytes_to_B(uart_bytes):
    """Decode 168 bytes into 42 uint32 values."""
    B = []
    for i in range(K):
        val = (uart_bytes[4*i+0] |
               uart_bytes[4*i+1] << 8 |
               uart_bytes[4*i+2] << 16 |
               uart_bytes[4*i+3] << 24)
        B.append(val)
    return np.array(B, dtype=np.uint32)

def compare_with_reference(uart_bytes, histogram_file=None):
    """Compare simulation output with Python reference."""
    print("\n" + "="*60)
    print("STEP 4: Comparing with Python reference...")
    print("="*60)
    
    if histogram_file is None:
        print("\n⚠️  IMPORTANT: The testbench uses $random to generate histogram.")
        print("   To properly verify, you need to:")
        print("   1. Modify testbench to load histogram from file")
        print("   2. Or extract histogram values from simulation log")
        print("\n   Showing decoded B values from simulation:")
        
        B_sim = decode_bytes_to_B(uart_bytes)
        print("\nSimulation B values:")
        for i in range(min(10, len(B_sim))):
            print(f"  B[{i:2d}] = {B_sim[i]:10d} (0x{B_sim[i]:08X})")
        if len(B_sim) > 10:
            print(f"  ... ({len(B_sim) - 10} more values)")
        
        return None
    
    # Load histogram and compute reference
    try:
        hist = np.fromfile(histogram_file, dtype=np.uint16)
        if len(hist) != 1024:
            print(f"❌ Error: Histogram must have 1024 bins")
            return False
    except FileNotFoundError:
        print(f"❌ Histogram file not found: {histogram_file}")
        return False
    
    B_ref = compress_histogram(hist)
    B_sim = decode_bytes_to_B(uart_bytes)
    
    # Compare
    print("\nComparison Results:")
    print("-" * 60)
    
    all_match = True
    mismatches = 0
    
    for i in range(K):
        if B_sim[i] != B_ref[i]:
            if mismatches < 5:
                print(f"❌ B[{i:2d}]: SIM={B_sim[i]:10d}  REF={B_ref[i]:10d}")
            mismatches += 1
            all_match = False
    
    if all_match:
        print("✅ PERFECT MATCH! All 42 values correct!")
        return True
    else:
        print(f"❌ {mismatches}/{K} values mismatch")
        if mismatches > 5:
            print("   (showing first 5)")
        return False

def main():
    print("\n" + "="*70)
    print(" AUTOMATED SIMULATION VERIFICATION (NO FPGA NEEDED)")
    print("="*70)
    
    # Check if user wants to skip simulation
    skip_sim = False
    histogram_file = None
    
    if len(sys.argv) >= 2:
        if sys.argv[1] == "--skip-sim":
            skip_sim = True
            if len(sys.argv) >= 3:
                histogram_file = sys.argv[2]
        else:
            histogram_file = sys.argv[1]
    
    # Step 1: Run simulation (unless skipped)
    if not skip_sim:
        if not run_simulation():
            print("\n❌ Simulation failed!")
            return
    else:
        print("\n⚠️  Skipping simulation (using existing log)")
    
    # Step 2: Extract UART bytes
    uart_bytes = extract_uart_bytes_from_log()
    if uart_bytes is None or len(uart_bytes) == 0:
        print("\n❌ Failed to extract UART bytes!")
        print("\nPossible issues:")
        print("  1. Simulation didn't complete successfully")
        print("  2. UART output format in testbench changed")
        print("  3. Log file not found or empty")
        return
    
    # Save extracted bytes
    with open("uart_captured.bin", "wb") as f:
        f.write(bytes(uart_bytes))
    print(f"\n💾 Saved UART bytes to 'uart_captured.bin'")
    
    # Step 3: Compare with reference
    result = compare_with_reference(uart_bytes, histogram_file)
    
    # Final verdict
    print("\n" + "="*70)
    if result is None:
        print("ℹ️  VERIFICATION INCOMPLETE")
        print("   Simulation ran successfully, but need histogram file to verify.")
        print("\n   Next steps:")
        print("   1. Save a histogram to 'test_histogram.bin'")
        print("   2. Modify testbench to load this histogram instead of $random")
        print("   3. Re-run: python verify_without_fpga.py test_histogram.bin")
    elif result:
        print("✅ SUCCESS: Simulation output matches Python reference!")
    else:
        print("❌ FAILURE: Simulation output does NOT match reference!")
    print("="*70)

if __name__ == "__main__":
    main()

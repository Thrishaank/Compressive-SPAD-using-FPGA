#!/usr/bin/env python3
"""
Compare simulation output against Python reference implementation.
This reads captured UART bytes from simulation and verifies correctness.
"""

import numpy as np
import sys
from compress_reference import compress_histogram, pack_bytes_little_endian

K = 42
FRAME_BYTES = 168

def decode_uart_frame(raw_bytes):
    """Decode 168 bytes into 42 uint32 values (little-endian)."""
    B = []
    for i in range(K):
        val = (raw_bytes[4*i+0] |
               raw_bytes[4*i+1] << 8 |
               raw_bytes[4*i+2] << 16 |
               raw_bytes[4*i+3] << 24)
        B.append(val)
    return np.array(B, dtype=np.uint32)

def read_uart_capture_from_sim(log_file):
    """
    Parse simulation log to extract UART bytes.
    Looks for lines like: [UART_RX] Byte 0: 0xXX
    """
    uart_bytes = []
    try:
        with open(log_file, 'r') as f:
            for line in f:
                if '[UART_RX] Byte' in line:
                    # Extract hex value: [UART_RX] Byte 0: 0x4A
                    parts = line.strip().split()
                    if len(parts) >= 4:
                        hex_val = parts[-1]  # e.g., "0x4A"
                        uart_bytes.append(int(hex_val, 16))
    except FileNotFoundError:
        print(f"❌ Error: Log file '{log_file}' not found.")
        return None
    
    if len(uart_bytes) != FRAME_BYTES:
        print(f"⚠️  Warning: Expected {FRAME_BYTES} bytes, got {len(uart_bytes)}")
        return None
    
    return uart_bytes

def compare_with_reference(uart_bytes, histogram_file):
    """Compare UART output against Python reference."""
    
    # Load histogram
    try:
        hist = np.fromfile(histogram_file, dtype=np.uint16)
        if len(hist) != 1024:
            print(f"❌ Error: Histogram must have 1024 bins, got {len(hist)}")
            return False
    except FileNotFoundError:
        print(f"❌ Error: Histogram file '{histogram_file}' not found.")
        return False
    
    # Compute Python reference
    print("Computing Python reference...")
    B_ref = compress_histogram(hist)
    ref_bytes = pack_bytes_little_endian(B_ref)
    
    # Decode simulation output
    print("Decoding simulation UART output...")
    B_sim = decode_uart_frame(uart_bytes)
    
    # Compare
    print("\n" + "="*60)
    print("COMPARISON RESULTS")
    print("="*60)
    
    all_match = True
    mismatches = 0
    
    for i in range(K):
        if B_sim[i] != B_ref[i]:
            if mismatches < 10:  # Show first 10 mismatches
                print(f"❌ B[{i:2d}]: SIM={B_sim[i]:10d} (0x{B_sim[i]:08X})  "
                      f"REF={B_ref[i]:10d} (0x{B_ref[i]:08X})")
            mismatches += 1
            all_match = False
    
    print("="*60)
    
    if all_match:
        print("✅ PERFECT MATCH! All 42 values correct!")
        print(f"   Simulation output matches Python reference.")
        return True
    else:
        print(f"❌ MISMATCH: {mismatches}/{K} values incorrect")
        if mismatches > 10:
            print(f"   (showing first 10 mismatches)")
        return False

def compare_raw_bytes(uart_bytes, histogram_file):
    """Byte-by-byte comparison."""
    hist = np.fromfile(histogram_file, dtype=np.uint16)
    B_ref = compress_histogram(hist)
    ref_bytes = pack_bytes_little_endian(B_ref)
    
    print("\n" + "="*60)
    print("BYTE-BY-BYTE COMPARISON")
    print("="*60)
    
    mismatches = 0
    for i in range(FRAME_BYTES):
        if uart_bytes[i] != ref_bytes[i]:
            if mismatches < 20:
                print(f"Byte {i:3d}: SIM=0x{uart_bytes[i]:02X}  REF=0x{ref_bytes[i]:02X}")
            mismatches += 1
    
    if mismatches == 0:
        print("✅ All 168 bytes match perfectly!")
    else:
        print(f"❌ {mismatches} byte mismatches found")
        if mismatches > 20:
            print("   (showing first 20)")
    
    print("="*60)

def main():
    print("="*60)
    print("SIMULATION OUTPUT VERIFICATION")
    print("="*60)
    
    if len(sys.argv) == 3:
        log_file = sys.argv[1]
        hist_file = sys.argv[2]
    else:
        print("\nUsage: python compare_sim_output.py <sim_log.txt> <histogram.bin>")
        print("\nOr run interactively:")
        log_file = input("Enter simulation log file: ").strip()
        hist_file = input("Enter histogram file: ").strip()
    
    print(f"\n📂 Simulation log: {log_file}")
    print(f"📂 Histogram file: {hist_file}")
    
    # Read UART bytes from simulation log
    uart_bytes = read_uart_capture_from_sim(log_file)
    if uart_bytes is None:
        print("\n❌ Failed to read UART data from simulation log.")
        return
    
    print(f"\n✅ Successfully read {len(uart_bytes)} UART bytes from simulation")
    
    # Compare against reference
    match = compare_with_reference(uart_bytes, hist_file)
    
    # Optional: byte-level comparison
    if not match:
        print("\nPerforming byte-level analysis...")
        compare_raw_bytes(uart_bytes, hist_file)
    
    print("\n" + "="*60)
    if match:
        print("VERDICT: ✅ SIMULATION PASSED")
    else:
        print("VERDICT: ❌ SIMULATION FAILED")
    print("="*60)

if __name__ == "__main__":
    main()

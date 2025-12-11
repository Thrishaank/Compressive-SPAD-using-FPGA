#!/usr/bin/env python3
"""
Generate a test histogram file that can be used by both
Python reference and Verilog simulation for proper verification.
"""

import numpy as np
import sys

def generate_test_histogram(output_file="test_histogram.bin", seed=12345, mode="random"):
    """
    Generate a test histogram with different patterns.
    
    Modes:
        random  - Random values (default)
        linear  - Linear ramp 0..1023
        peaks   - Histogram with peaks at specific locations
        uniform - All bins have same value
    """
    
    np.random.seed(seed)
    
    if mode == "random":
        # Random histogram (0-65535)
        hist = np.random.randint(0, 65536, size=1024, dtype=np.uint16)
    
    elif mode == "linear":
        # Linear ramp
        hist = np.arange(1024, dtype=np.uint16)
    
    elif mode == "peaks":
        # Gaussian-like peaks
        hist = np.zeros(1024, dtype=np.uint16)
        peaks = [128, 256, 512, 768, 896]
        for peak in peaks:
            for i in range(1024):
                distance = abs(i - peak)
                if distance < 64:
                    hist[i] += int(10000 * np.exp(-distance**2 / 200))
    
    elif mode == "uniform":
        # All same value
        hist = np.full(1024, 1000, dtype=np.uint16)
    
    else:
        print(f"Unknown mode: {mode}")
        return None
    
    # Save to file
    hist.tofile(output_file)
    
    return hist

def print_histogram_stats(hist):
    """Print statistics about the histogram."""
    print("\nHistogram Statistics:")
    print(f"  Bins:      {len(hist)}")
    print(f"  Min:       {hist.min()}")
    print(f"  Max:       {hist.max()}")
    print(f"  Mean:      {hist.mean():.2f}")
    print(f"  Std Dev:   {hist.std():.2f}")
    print(f"  Total:     {hist.sum()}")
    
    print("\nFirst 10 bins:")
    for i in range(10):
        print(f"  hist[{i:3d}] = {hist[i]:5d}")

def generate_verilog_readmem_file(hist, output_file="test_histogram.mem"):
    """
    Generate a Verilog $readmemh compatible file.
    This can be loaded directly in the testbench.
    """
    with open(output_file, 'w') as f:
        for i, val in enumerate(hist):
            f.write(f"{val:04X}\n")
    
    print(f"\n💾 Verilog memory file: {output_file}")
    print("   Use in testbench with:")
    print('   $readmemh("test_histogram.mem", hist);')

def main():
    print("="*60)
    print("TEST HISTOGRAM GENERATOR")
    print("="*60)
    
    # Parse command line
    if len(sys.argv) >= 2:
        mode = sys.argv[1]
        output = sys.argv[2] if len(sys.argv) >= 3 else "test_histogram.bin"
    else:
        print("\nUsage: python generate_test_histogram.py <mode> [output.bin]")
        print("\nModes:")
        print("  random   - Random values (good for general testing)")
        print("  linear   - Linear ramp (good for debugging)")
        print("  peaks    - Gaussian peaks (realistic photon distribution)")
        print("  uniform  - All same value (edge case testing)")
        print()
        mode = input("Select mode [random]: ").strip() or "random"
        output = input("Output file [test_histogram.bin]: ").strip() or "test_histogram.bin"
    
    # Generate histogram
    print(f"\nGenerating '{mode}' histogram...")
    hist = generate_test_histogram(output, mode=mode)
    
    if hist is None:
        return
    
    print(f"✅ Generated histogram: {output}")
    print_histogram_stats(hist)
    
    # Also generate Verilog memory file
    mem_file = output.replace('.bin', '.mem')
    generate_verilog_readmem_file(hist, mem_file)
    
    print("\n" + "="*60)
    print("NEXT STEPS:")
    print("="*60)
    print("\n1. Modify tb_top.sv to load this histogram:")
    print("   Replace:")
    print("     hist[ii] = $random;")
    print("   With:")
    print(f'     $readmemh("{mem_file}", hist);')
    print("\n2. Run verification:")
    print(f"     python verify_without_fpga.py {output}")
    print("\n3. Or manually compare:")
    print("     python compare_sim_output.py sim_output.log " + output)
    print("="*60)

if __name__ == "__main__":
    main()

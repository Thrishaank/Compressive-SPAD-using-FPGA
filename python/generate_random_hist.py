#!/usr/bin/env python3
import numpy as np

N = 1024  # bins

def main():
    # generate random histogram
    hist = np.random.randint(0, 65536, size=N, dtype=np.uint16)

    # Write binary file (exactly 2048 bytes)
    hist.tofile("hist.bin")

    # Write readable text file
    with open("hist.txt", "w") as f:
        for i, val in enumerate(hist):
            f.write(f"{i}: {val}\n")

    # numpy save
    np.save("hist.npy", hist)

    print("[OK] Generated histogram:")
    print("  hist.bin  (binary for FPGA)")
    print("  hist.txt  (human-readable)")
    print("  hist.npy  (NumPy array)")

if __name__ == "__main__":
    main()

#!/usr/bin/env python3
import serial
import struct
import argparse
import time
import os

# ----------------------------------------------------------------------
#  Load a 1024-bin histogram into SDRAM via UART
#  (Matches our DE0-Nano design)
# ----------------------------------------------------------------------

def main():
    parser = argparse.ArgumentParser(description="Load histogram into FPGA SDRAM")
    parser.add_argument("--port", required=True, help="COM port (example: COM5)")
    parser.add_argument("--file", required=True, help="histogram binary file (1024 x uint16)")
    args = parser.parse_args()

    if not os.path.exists(args.file):
        print(f"Error: histogram file does not exist: {args.file}")
        return

    # Read histogram file
    with open(args.file, "rb") as f:
        data = f.read()

    if len(data) != 1024 * 2:
        print(f"Error: histogram file must be exactly 2048 bytes (got {len(data)})")
        return

    print("Opening serial port:", args.port)
    ser = serial.Serial(args.port, 115200, timeout=1)

    print("Sending histogram to FPGA...")
    ser.write(b"HIST")        # 4-byte command header
    ser.write(data)           # raw 2048-byte histogram

    ser.flush()
    time.sleep(0.5)

    print("Done! Histogram loaded.")

if __name__ == "__main__":
    main()

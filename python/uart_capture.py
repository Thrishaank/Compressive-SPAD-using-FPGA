#!/usr/bin/env python3
import serial
import struct

PORT = "COM5"   # CHANGE THIS
BAUD = 115200

FRAME_SIZE = 168   # 42 values × 4 bytes

def main():
    ser = serial.Serial(PORT, BAUD, timeout=1)
    print(f"[OK] Listening on {PORT} @ {BAUD} baud...")
    
    while True:
        frame = ser.read(FRAME_SIZE)
        if len(frame) == FRAME_SIZE:
            print("---- Frame ----")
            for k in range(42):
                val = struct.unpack_from("<I", frame, k*4)[0]
                print(f"B[{k}] = {val}")
            print("----------------")
        else:
            print("[WARN] Incomplete frame, retrying...")

if __name__ == "__main__":
    main()

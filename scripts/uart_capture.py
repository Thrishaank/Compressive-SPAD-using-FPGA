import serial
import sys
import time

K = 42
FRAME_BYTES = 168

ser = serial.Serial("COM5", 115200, timeout=1)

print("Capturing one compressed frame...")
raw = ser.read(FRAME_BYTES)

if len(raw) < FRAME_BYTES:
    print("Timeout.")
    sys.exit(1)

out = "fpga_output.bin"
with open(out, "wb") as f:
    f.write(raw)

print("Saved:", out)

import serial
import numpy as np
from compress_reference import compress_histogram, pack_bytes_little_endian

K = 42
FRAME_BYTES = 168

def decode_uart_frame(raw):
    B = []
    for i in range(K):
        val = (raw[4*i+0] |
               raw[4*i+1] << 8 |
               raw[4*i+2] << 16 |
               raw[4*i+3] << 24)
        B.append(val)
    return np.array(B, dtype=np.uint32)

def main():
    ser = serial.Serial("COM5", 115200, timeout=1)

    print("Reading one compressed frame from FPGA...")
    raw = ser.read(FRAME_BYTES)
    if len(raw) != FRAME_BYTES:
        print("Timeout reading UART.")
        return

    print("Enter histogram file:")
    fname = input("> ")

    hist = np.fromfile(fname, dtype=np.uint16)
    B_ref = compress_histogram(hist)
    ref_bytes = pack_bytes_little_endian(B_ref)

    B_fpga = decode_uart_frame(raw)

    print("\nComparing FPGA vs Python...")
    if list(raw) == list(ref_bytes):
        print("✔ PERFECT MATCH!")
    else:
        print("❌ MISMATCH DETECTED.\n")
        for i in range(K):
            if B_fpga[i] != B_ref[i]:
                print(f"k={i}: FPGA={B_fpga[i]}  REF={B_ref[i]}")

if __name__ == "__main__":
    main()

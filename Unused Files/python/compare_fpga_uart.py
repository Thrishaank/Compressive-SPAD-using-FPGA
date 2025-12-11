import serial
import numpy as np
from compress_reference import compress_histogram, pack_bytes_little_endian

K = 42
FRAME_BYTES = 168   # 42 * 4 bytes per coefficient

def decode_fpga_frame(raw):
    """Convert 168 bytes → 42 uint32 values from FPGA."""
    B = []
    for i in range(K):
        val = (raw[4*i+0] |
               raw[4*i+1] << 8 |
               raw[4*i+2] << 16 |
               raw[4*i+3] << 24)
        B.append(val)
    return np.array(B, dtype=np.uint32)

def main():

    # ---------------------------
    # Open FTDI UART (DE0-Nano)
    # ---------------------------
    # Change COM port if needed:
    ser = serial.Serial("COM5", 115200, timeout=2)

    print("Waiting for one compressed frame (168 bytes)...")
    raw = ser.read(FRAME_BYTES)

    if len(raw) != FRAME_BYTES:
        print(f"❌ ERROR: Only received {len(raw)} bytes. Check FPGA UART TX.")
        return

    print("✔ Received frame from FPGA!")

    # ---------------------------
    # Ask for histogram file
    # ---------------------------
    fname = input("Enter histogram .raw file path: ")

    hist = np.fromfile(fname, dtype=np.uint16)
    if len(hist) != 1024:
        print(f"❌ Histogram length is {len(hist)}, expected 1024 bins.")
        return

    # ---------------------------
    # Compute reference compression
    # ---------------------------
    B_ref = compress_histogram(hist)
    ref_bytes = pack_bytes_little_endian(B_ref)

    # ---------------------------
    # Convert FPGA frame → uint32
    # ---------------------------
    B_fpga = decode_fpga_frame(raw)

    # ---------------------------
    # Compare FPGA vs Python
    # ---------------------------
    print("\nComparing FPGA vs Python reference:")

    if list(raw) == list(ref_bytes):
        print("🎉 PERFECT MATCH! FPGA compression is correct!")
    else:
        print("⚠️ MISMATCH FOUND:")
        for i in range(K):
            if B_fpga[i] != B_ref[i]:
                print(f"k={i}:  FPGA={B_fpga[i]}  REF={B_ref[i]}")

if __name__ == "__main__":
    main()

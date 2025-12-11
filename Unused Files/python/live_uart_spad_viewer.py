import serial
import time
import numpy as np
import matplotlib.pyplot as plt

K = 42
FRAME_BYTES = K * 4  # 168 bytes/frame

def decode_frame(raw):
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

    plt.ion()
    fig, ax = plt.subplots(figsize=(10,4))
    bars = ax.bar(range(K), np.zeros(K))
    ax.set_ylim(0, 1)
    ax.set_title("Live FPGA SPAD Compressed Output")

    last = time.time()
    count = 0

    while True:
        raw = ser.read(FRAME_BYTES)
        if len(raw) != FRAME_BYTES:
            continue

        B = decode_frame(raw)

        # Update plot
        max_val = max(B) if max(B) > 0 else 1
        ax.set_ylim(0, max_val)
        for i, b in enumerate(B):
            bars[i].set_height(b)
        plt.draw()
        plt.pause(0.001)

        count += 1
        now = time.time()
        if now - last >= 1.0:
            fps = count / (now - last)
            print(f"[INFO] FPS = {fps:.2f}")
            count = 0
            last = now

if __name__ == "__main__":
    main()

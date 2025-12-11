import serial
import numpy as np
import cv2
import threading
import sys
import time

# ============================================================
# CONFIGURATION
# ============================================================

PORT = "COM6"             # <-- CHANGE THIS to your FTDI/USB-UART port
BAUD = 115200             # Must match uart_tx BAUD_DIV (115200 default)

IMG_W = 1000              # <-- Set your actual image width here
IMG_H = 1000              # <-- Set your actual image height here
IMG_PIXELS = IMG_W * IMG_H

# ============================================================
# SHARED BUFFERS
# ============================================================

bit_buffer = []           # incoming bits from UART
frame = np.zeros((IMG_H, IMG_W), dtype=np.uint8)
frame_lock = threading.Lock()
running = True

# ============================================================
# UART READER THREAD
# ============================================================

def uart_reader():
    global bit_buffer, running

    print(f"[UART] Opening {PORT} at {BAUD} baud...")
    ser = serial.Serial(PORT, BAUD, timeout=0.01)

    print("[UART] Connected and waiting for data...")

    while running:
        data = ser.read(1024)

        if not data:
            continue

        # Convert UART bytes → bits
        for byte in data:
            for i in range(7, -1, -1):
                bit_buffer.append((byte >> i) & 1)


# ============================================================
# RLE DECODER THREAD (bitstream → image)
# ============================================================

def rle_decoder():
    global bit_buffer, frame, running

    idx = 0
    pix_idx = 0

    # temp flat array
    temp = np.zeros(IMG_PIXELS, dtype=np.uint8)

    while running:

        # Need at least 24 bits for next RLE block
        if len(bit_buffer) - idx < 24:
            time.sleep(0.001)
            continue

        # Extract VALUE (8 bits)
        value = 0
        for i in range(8):
            value = (value << 1) | bit_buffer[idx + i]
        idx += 8

        # Extract COUNT (16 bits)
        count = 0
        for i in range(16):
            count = (count << 1) | bit_buffer[idx + i]
        idx += 16

        # Expand run
        for _ in range(count):
            if pix_idx >= IMG_PIXELS:
                break
            temp[pix_idx] = value
            pix_idx += 1

        # If full frame reconstructed:
        if pix_idx >= IMG_PIXELS:
            print("[RLE] Frame complete")

            with frame_lock:
                frame = temp.reshape((IMG_H, IMG_W)).copy()

            # reset for next frame
            pix_idx = 0
            idx = 0
            bit_buffer.clear()


# ============================================================
# DISPLAY THREAD
# ============================================================

def display_window():
    global frame, running

    cv2.namedWindow("FPGA Live View", cv2.WINDOW_NORMAL)

    while running:
        with frame_lock:
            img = frame.copy()

        cv2.imshow("FPGA Live View", img)

        # Exit if ESC key is pressed
        if cv2.waitKey(1) == 27:
            running = False
            break

    cv2.destroyAllWindows()


# ============================================================
# MAIN
# ============================================================

if __name__ == "__main__":
    print("==========================================================")
    print("         FPGA LIVE RLE VIEWER (UART STREAM)               ")
    print("==========================================================")

    # Start threads
    t_uart = threading.Thread(target=uart_reader, daemon=True)
    t_rle  = threading.Thread(target=rle_decoder, daemon=True)
    t_disp = threading.Thread(target=display_window, daemon=False)

    t_uart.start()
    t_rle.start()
    t_disp.start()

    t_disp.join()
    running = False

    print("Viewer closed.")

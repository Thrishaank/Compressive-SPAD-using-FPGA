import serial
import numpy as np
import cv2
import threading
import time
import sys

# ============================================================
# CONFIGURATION
# ============================================================

PORT = "COM6"             # <-- CHANGE THIS
BAUD = 115200

IMG_W = 1000              # <-- CHANGE THIS
IMG_H = 1000
IMG_PIXELS = IMG_W * IMG_H

ORIGINAL_IMAGE_PATH = "original.png"   # <-- CHANGE THIS

# ============================================================
# LOAD ORIGINAL IMAGE (LEFT SIDE)
# ============================================================

original_img = cv2.imread(ORIGINAL_IMAGE_PATH, cv2.IMREAD_GRAYSCALE)
if original_img is None:
    print("[ERROR] Could not load original image:", ORIGINAL_IMAGE_PATH)
    sys.exit(1)

original_img = cv2.resize(original_img, (IMG_W, IMG_H))
print("[OK] Loaded original image", ORIGINAL_IMAGE_PATH)

# ============================================================
# SHARED BUFFERS
# ============================================================

bit_buffer = []
frame = np.zeros((IMG_H, IMG_W), dtype=np.uint8)
frame_lock = threading.Lock()
running = True

# Stats
frame_count = 0                 ### NEW ###
start_time = time.time()        ### NEW ###
last_frame_bits = 0             ### NEW ###


# ============================================================
# UART READER THREAD
# ============================================================

def uart_reader():
    global bit_buffer, running, last_frame_bits

    ser = serial.Serial(PORT, BAUD, timeout=0.01)
    print(f"[UART] Connected to {PORT} @ {BAUD}")

    while running:
        data = ser.read(1024)
        if not data:
            continue

        for byte in data:
            for i in range(7, -1, -1):
                bit_buffer.append((byte >> i) & 1)


# ============================================================
# RLE DECODER THREAD
# ============================================================

def rle_decoder():
    global bit_buffer, frame, running, frame_count, last_frame_bits

    idx = 0
    pix_idx = 0

    temp = np.zeros(IMG_PIXELS, dtype=np.uint8)
    bits_used_this_frame = 0     ### NEW ###

    while running:

        # Need at least 24 bits (value + count)
        if len(bit_buffer) - idx < 24:
            time.sleep(0.001)
            continue

        # Extract VALUE (8)
        value = 0
        for i in range(8):
            value = (value << 1) | bit_buffer[idx + i]
        idx += 8

        # Extract COUNT (16)
        count = 0
        for i in range(16):
            count = (count << 1) | bit_buffer[idx + i]
        idx += 16

        # Track compressed bits
        bits_used_this_frame += 24   ### NEW ###

        # Expand run
        for _ in range(count):
            if pix_idx >= IMG_PIXELS:
                break
            temp[pix_idx] = value
            pix_idx += 1

        # Completed frame
        if pix_idx >= IMG_PIXELS:
            with frame_lock:
                frame = temp.reshape((IMG_H, IMG_W)).copy()

            frame_count += 1                       ### NEW ###
            last_frame_bits = bits_used_this_frame ### NEW ###

            print(f"[RLE] Frame {frame_count} complete | compressed bits: {bits_used_this_frame}")

            # Reset counters
            pix_idx = 0
            idx = 0
            bits_used_this_frame = 0
            bit_buffer.clear()


# ============================================================
# DISPLAY THREAD (SIDE-BY-SIDE WITH FPS + COMPRESSION)
# ============================================================

def display_window():
    global frame, running, frame_count, start_time, last_frame_bits

    cv2.namedWindow("FPGA Live View", cv2.WINDOW_NORMAL)

    while running:
        with frame_lock:
            fpga_img = frame.copy()

        combined = np.hstack((original_img, fpga_img))

        # --- Compute FPS and Compression Ratio --- ###
        elapsed = time.time() - start_time
        fps = frame_count / elapsed if elapsed > 0 else 0

        raw_bits = IMG_PIXELS * 8                     # original size
        comp_ratio = raw_bits / last_frame_bits if last_frame_bits > 0 else 0

        title = f"FPGA Live View | FPS: {fps:.2f} | Compression: {comp_ratio:.2f}x"
        cv2.setWindowTitle("FPGA Live View", title)

        cv2.imshow("FPGA Live View", combined)

        if cv2.waitKey(1) == 27:   # ESC to exit
            running = False
            break

    cv2.destroyAllWindows()


# ============================================================
# MAIN
# ============================================================

if __name__ == "__main__":
    print("==========================================================")
    print("      FPGA LIVE RLE VIEWER (Side-by-Side + FPS + CR)      ")
    print("==========================================================")

    t_uart = threading.Thread(target=uart_reader, daemon=True)
    t_rle  = threading.Thread(target=rle_decoder, daemon=True)
    t_disp = threading.Thread(target=display_window, daemon=False)

    t_uart.start()
    t_rle.start()
    t_disp.start()

    t_disp.join()
    running = False

    print("Viewer closed.")

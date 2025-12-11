import numpy as np

# ============================================================
# PARAMETERS
# ============================================================

N = 1024        # histogram bins
K = 42          # compressed outputs (32 coarse + 10 gray)
BLOCK = 32      # 1024 / 32 = 32 coarse blocks


# ============================================================
# BUILD HYBRID CODING MATRIX C (42 × 1024)
# ============================================================

def build_coding_matrix():
    C = np.zeros((K, N), dtype=np.uint8)

    # -------------------------
    # (1) Coarse histogram rows
    # -------------------------
    # Row 0 = bins 0–31
    # Row 1 = bins 32–63
    # ...
    for k in range(32):              # 32 coarse rows
        start = k * BLOCK
        end = start + BLOCK
        C[k, start:end] = 1

    # -------------------------
    # (2) Gray code rows (10 rows)
    # -------------------------
    # Gray(i) = i ^ (i >> 1)
    for k in range(32, 42):          # rows 32..41
        bit = k - 32                 # gray bit index: 0..9
        
        for i in range(N):
            g = i ^ (i >> 1)         # compute Gray code for i
            C[k, i] = (g >> bit) & 1

    return C


# ============================================================
# COMPRESS HISTOGRAM: B = C @ hist
# ============================================================

def compress_histogram(hist):
    """
    hist: numpy array of shape (1024,), dtype uint16
    returns: numpy array of shape (42,), dtype uint32
    """
    assert len(hist) == N

    C = build_coding_matrix()

    # convert histogram to 32-bit so addition won’t overflow
    hist32 = hist.astype(np.uint32)

    # B[k] = sum(C[k,i] * hist[i])
    B = np.zeros(K, dtype=np.uint32)

    for k in range(K):
        # efficient vectorized dot:
        B[k] = np.sum(hist32 * C[k])

    return B


# ============================================================
# BYTE PACKING (matches FPGA UART)
# ============================================================

def pack_bytes_little_endian(B):
    """
    Packs B[0..41] 32-bit values into 168 bytes (little endian),
    exactly the format produced by FPGA serializer.
    """
    out = []
    for val in B:
        # LSB first → little endian
        out.append((val >> 0) & 0xFF)
        out.append((val >> 8) & 0xFF)
        out.append((val >> 16) & 0xFF)
        out.append((val >> 24) & 0xFF)
    return bytes(out)


# ============================================================
# TEST / EXAMPLE USAGE
# ============================================================

if __name__ == "__main__":
    # Create example histogram (can load from file)
    hist = np.random.randint(0, 65535, size=N, dtype=np.uint16)

    print("Computing compressed vector...")
    B = compress_histogram(hist)
    print("B =", B)

    print("\nLittle-endian packed byte stream:")
    packet = pack_bytes_little_endian(B)
    print(packet)

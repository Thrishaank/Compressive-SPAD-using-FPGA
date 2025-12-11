import numpy as np
from PIL import Image
import sys

def read_bitstream(filename):
    """Reads a raw bitstream where each byte is 0 or 1."""
    with open(filename, "rb") as f:
        raw = f.read()
    bits = [b for b in raw]  # 0 or 1
    return bits

def bits_to_int(bits):
    """Convert list of bits (MSB-first) to integer."""
    v = 0
    for b in bits:
        v = (v << 1) | b
    return v

def decode_rle(bitstream):
    """Decode the 24-bit RLE blocks: 8-bit value + 16-bit count."""
    i = 0
    pixels = []

    while i + 24 <= len(bitstream):
        # Extract 8 bits for pixel value
        val_bits = bitstream[i:i+8]
        i += 8
        value = bits_to_int(val_bits)

        # Extract 16 bits for run count
        cnt_bits = bitstream[i:i+16]
        i += 16
        count = bits_to_int(cnt_bits)

        # Append run-length block
        pixels.extend([value] * count)

    return np.array(pixels, dtype=np.uint8)

def reconstruct_image(pixels, width, height):
    """Reshape flat pixel list into 2D image."""
    expected = width * height
    if len(pixels) < expected:
        print(f"Warning: expected {expected} pixels, got {len(pixels)}")
        pixels = np.pad(pixels, (0, expected-len(pixels)), mode='constant')
    else:
        pixels = pixels[:expected]

    img = pixels.reshape((height, width))
    return img

def save_and_show(img, outfile):
    image = Image.fromarray(img, mode='L')
    image.save(outfile)
    image.show()
    print(f"Saved: {outfile}")

def main():
    if len(sys.argv) < 5:
        print("Usage: python rle_decode_view.py bitstream.bin width height output.png")
        sys.exit(1)

    bitfile = sys.argv[1]
    width   = int(sys.argv[2])
    height  = int(sys.argv[3])
    outfile = sys.argv[4]

    print("Reading bitstream...")
    bits = read_bitstream(bitfile)

    print("Decoding RLE blocks...")
    pixels = decode_rle(bits)

    print("Reconstructing image...")
    img = reconstruct_image(pixels, width, height)

    print("Saving output image...")
    save_and_show(img, outfile)

if __name__ == "__main__":
    main()

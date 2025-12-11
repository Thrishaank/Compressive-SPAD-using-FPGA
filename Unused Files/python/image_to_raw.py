from PIL import Image
import numpy as np
import sys

if len(sys.argv) < 4:
    print("Usage: python image_to_raw.py input.png width height")
    print("Example: python image_to_raw.py lena.png 1000 1000")
    sys.exit(1)

input_file = sys.argv[1]
W = int(sys.argv[2])
H = int(sys.argv[3])

img = Image.open(input_file).convert("L")   # convert to grayscale
img = img.resize((W, H))                    # resize to target resolution

pixels = np.array(img, dtype=np.uint8)

output_file = f"image_{W}x{H}.bin"
pixels.tofile(output_file)

print(f"[OK] Wrote {output_file}")
print(f"     Size: {W}x{H} → {W*H} bytes")
print("     Ready to load into SDRAM.")

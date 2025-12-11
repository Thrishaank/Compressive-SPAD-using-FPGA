import numpy as np
import sys

hist = np.random.randint(0, 65535, size=1024, dtype=np.uint16)
fname = "hist_random.bin"
hist.tofile(fname)
print("Generated:", fname)

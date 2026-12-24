"""The soup's grain and its foam, cut from photo scans (CC0, see SOURCES.md): no noise made by code.
   python3 tools/art/soup_grit.py SCANS_DIR"""
import sys, numpy as np
from PIL import Image
S, OUT = sys.argv[1], "game/liquid/art/"
N = 128

def grey(name, crop):
    im = Image.open(f"{S}/{name}/colour.jpg").convert("L")
    w = min(im.size); c = int(w * crop)
    return np.asarray(im.crop((0, 0, c, c)).resize((N, N), Image.LANCZOS), float) / 255

def band(a, lo, hi):
    """only the marks of a certain size, wrapped round so that it tiles"""
    f = np.fft.fftfreq(N) * N
    r = np.hypot(*np.meshgrid(f, f))
    keep = np.exp(-(r / hi) ** 2) * (1 - np.exp(-(r / lo) ** 2))
    b = np.real(np.fft.ifft2(np.fft.fft2(a) * keep))
    rank = b.ravel().argsort().argsort().reshape(b.shape) / (b.size - 1)      # every grey as often as any other
    return rank

fine = band(grey("food_flour", 0.5), 9, 34)
mid = band(grey("food_flour", 0.9), 5, 15)
big = band(grey("food_flour-close", 1.0), 2, 6)
Image.fromarray((np.dstack([fine, mid, big]) * 255).astype("uint8")).save(OUT + "grit.png")

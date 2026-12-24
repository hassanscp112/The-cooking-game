"""The skin of the pieces in the soup: carrot, potato, meat and green, four small tiles in one picture. Cut from CC0 photo scans.
As small as they are seen: one dot of the skin is about one dot of the screen, on all four of them.
   python3 tools/art/soup_bits.py SCANS_DIR"""
import sys, numpy as np
from PIL import Image, ImageFilter
S, OUT = sys.argv[1], "game/liquid/art/bits.png"
N = 24

def cut(name, box):
    im = Image.open(f"{S}/{name}/colour.jpg").convert("RGB")
    w, h = im.size
    im = im.crop([int(box[0] * w), int(box[1] * h), int(box[2] * w), int(box[3] * h)])
    return np.asarray(im.resize((N, N), Image.LANCZOS), float) / 255

def ramp(grey, stops):
    """the scan's light and dark, in the colours the thing has when it is cooked"""
    lo, hi = np.percentile(grey, [2, 98])
    g = np.clip((grey - lo) / (hi - lo), 0, 1)
    xs = np.linspace(0, 1, len(stops))
    return np.dstack([np.interp(g, xs, [s[i] / 255 for s in stops]) for i in range(3)])

def grey(a):
    return a @ [0.3, 0.59, 0.11]

y, x = np.mgrid[0:N, 0:N] / (N - 1.0) * 2 - 1
r = np.hypot(x, y)[..., None]
carrot = cut("food_carrot-cut", (0.355, 0.36, 0.645, 0.645))
carrot = ramp(grey(carrot) + 0.05 * np.cos(r[..., 0] * 11.0), [(168, 74, 24), (198, 98, 34), (214, 122, 48), (226, 150, 70)])      # boiled: the heart is paler than the rest
carrot = carrot * (1 - 0.34 * np.clip((r - 0.70) / 0.30, 0, 1))
potato = ramp(grey(cut("food_flour-close", (0.1, 0.1, 0.55, 0.55))), [(170, 128, 66), (208, 170, 100), (226, 194, 130)])
# boiled beef: brown long threads. The scans of meat are ham and salami, and there is no pork in this game, not even as a picture
meat = ramp(grey(cut("bark_cedar", (0.10, 0.10, 0.26, 0.26))), [(66, 38, 22), (92, 56, 33), (114, 74, 45), (134, 92, 58)])
green = cut("leaves_beech", (0.08, 0.05, 0.27, 0.26))
green = ramp(grey(green), [(34, 52, 14), (62, 88, 22), (96, 122, 38), (150, 160, 78)])
sheet = np.vstack([np.hstack([carrot, potato]), np.hstack([meat, green])])
Image.fromarray((np.clip(sheet, 0, 1) * 255).astype("uint8")).quantize(96, dither=Image.Dither.NONE).convert("RGB").save(OUT)

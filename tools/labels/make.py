"""The sheet with everything that is cut into stations, jars and sacks:   python tools/labels/make.py [OUT.png to look at]
Writes game/labels/sheet.png (grey: how deep it is cut, alpha: what was cleared away or scorched round it) and sheet.json (where each one is, and how big in metres).
Needs numpy, pillow, scipy. Pictures and letters: draw.py. Where they sit and in what colour: game/labels/labels.gd."""
import json
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as nd
import draw

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "game", "labels")
SHEET = (1024, 512)
# name: picture, word, how it is laid out (over: the picture above the word, beside: left of it), size in metres, how it is made, dots for a metre
#   bark: a piece of bark is cut away first. burnt: a hot iron, scorched all round. cut: a knife or chisel, nothing else. pressed: into the wet clay with a thumb
STATIONS = {
    "mortar": ("mortar", "MORTAR", "over", (0.46, 0.50), "bark", 340),
    "mince": ("mince", "MINCE", "beside", (0.52, 0.148), "bark", 420),
    "dough": ("dough", "DOUGH", "beside", (0.60, 0.145), "burnt", 420),
    "dolma": ("dolma", "DOLMA", "over", (0.33, 0.40), "pressed", 380),
    "pantry": ("carrot", "PANTRY", "beside", (0.70, 0.185), "burnt", 360),
    "bread": ("bread", "BREAD", "over", (0.34, 0.40), "pressed", 380),
    "pizza": ("pizza", "PIZZA", "over", (0.42, 0.46), "pressed", 360),
    "shawarma": ("shawarma", "SHAWARMA", "over", (0.33, 0.37), "bark", 420),
    "soup": ("pot", "SOUP", "beside", (0.54, 0.180), "cut", 380),
    "roast": ("roast", "ROAST", "over", (0.40, 0.36), "cut", 360),
    "kebab": ("kebab", "KEBAB", "over", (0.37, 0.33), "bark", 400),
    "fish": ("fish", "FISH", "over", (0.165, 0.20), "burnt", 640),
    "meat": ("sheep", "MEAT", "over", (0.34, 0.40), "burnt", 380),
    "cut": ("cleaver", "CUT", "beside", (0.52, 0.17), "burnt", 400),
}
THINGS = {
    "water": ("drop", "WATER", "over", (0.125, 0.135), "cut", 900),
    "cream": ("cow", "CREAM", "over", (0.125, 0.135), "cut", 900),
    "sauce": ("tomato", "SAUCE", "over", (0.125, 0.135), "cut", 900),
    "lemon": ("lemon", "LEMON", "over", (0.062, 0.062), "cut", 1400),
    "tahini": ("seeds", "TAHINI", "over", (0.062, 0.062), "cut", 1400),
    "yogurt": ("bowl", "YOGURT", "over", (0.062, 0.062), "cut", 1400),
    "oil": ("olives", "OIL", "over", (0.072, 0.072), "cut", 1200),
    "honey": ("comb", "HONEY", "over", (0.082, 0.078), "cut", 1200),
    "lentils": ("lentils", "LENTILS", "over", (0.17, 0.15), "burnt", 700),
    "peas": ("pod", "PEAS", "over", (0.17, 0.15), "burnt", 700),
    "rice": ("grains", "RICE", "over", (0.17, 0.15), "burnt", 700),
    "flour": ("ear", "FLOUR", "over", (0.17, 0.15), "burnt", 700),
}
BEVEL = {"bark": 0.012, "burnt": 0.004, "cut": 0.006, "pressed": 0.014}       # metres from the edge of a cut to its floor
BROAD = {"mince": 1.25, "dough": 1.25, "cleaver": 1.25, "kebab": 1.45, "fish": 1.15}      # pictures that may be wider than high
FINE = 3


def noise(shape, size, dice):
    n = nd.gaussian_filter(dice.standard_normal(shape), size, mode="wrap")
    return n / n.std()


def one(name, pic, word, way, size, how, px):
    """how deep, and what is cleared round it: two pictures from 0 to 1"""
    w, h = size
    W, H = int(round(w * px)), int(round(h * px))
    c = draw.Cut(w / 2, h / 2, px)
    rim = {"bark": min(0.035, 0.12 * min(w, h)) + 0.05 * min(w, h), "burnt": 0.007 if name in THINGS else 0.012, "pressed": 0.014}.get(how, 0.04 * min(w, h))
    lay = [w - 2 * rim, h - 2 * rim]
    base = np.array([-lay[0] / 2, -lay[1] / 2])
    wide = draw.word_wide(word)
    if way == "over":
        high = min(lay[1] * 0.27, lay[0] / (wide * 0.79 + 0.30))
        draw.write(c, word, 0.0, base[1], high)
        free = lay[1] - high - lay[1] * 0.055
        r = min(free, lay[0]) / 2
        broad = min(BROAD.get(pic, 1.0), lay[0] / 2 / r)
        mid = (0.0, base[1] + lay[1] - r)
    else:
        r = lay[1] / 2 * 1.02
        broad = BROAD.get(pic, 1.0)
        high = min(lay[1] * 0.74, (lay[0] - 2 * r * broad - 0.10 * lay[1]) / (wide * 0.79 + 0.30))
        end = (wide * 0.79 + 0.21) * high
        total = 2 * r * broad + 0.22 * lay[1] + end
        draw.write(c, word, -total / 2 + total - end / 2, -high / 2, high)
        mid = (-total / 2 + r * broad, 0.0)
    c.moved = lambda p: p * [r * broad, r] + mid
    getattr(draw, pic)(c)
    im = c.im.resize((W * FINE, H * FINE), Image.BOX)
    m = np.asarray(im, float) / 255 > 0.5
    dice = np.random.default_rng(sum(map(ord, name)) * 7 + len(name))
    if how != "burnt":                                     # no knife goes quite straight
        k = 0.0016 * px * FINE * (0.6 if name in THINGS else 1.0)
        gy, gx = np.mgrid[0:m.shape[0], 0:m.shape[1]].astype(float)
        m = nd.map_coordinates(m.astype(float), [gy + noise(m.shape, 7 * FINE, dice) * k, gx + noise(m.shape, 7 * FINE, dice) * k], order=1) > 0.5
    inside = nd.distance_transform_edt(m) / (px * FINE)
    bevel = min(BEVEL[how] * (0.45 if name in THINGS else 1.0), high * 0.075)      # the letters must get to their full depth too
    deep = np.clip(inside / bevel, 0, 1) ** 0.7
    deep = np.where(m, 0.35 + 0.65 * deep, 0.0)
    off = nd.distance_transform_edt(~m) / (px * FINE)
    clear = np.zeros(m.shape)
    if how == "bark":                                      # an axe has taken the bark away, in flat strokes from above
        gy, gx = np.mgrid[0:m.shape[0], 0:m.shape[1]].astype(float)
        x, y = gx / m.shape[1] * 2 - 1, gy / m.shape[0] * 2 - 1
        long = max(1.0, w / h * 0.7)                         # a long strip has straight sides
        edge = (np.abs(x) ** (3.4 * long) + np.abs(y) ** 4.6) ** (1 / 4.0) + 0.032 * noise(m.shape, (18 * FINE, 5 * FINE), dice) + 0.014 * noise(m.shape, (5 * FINE, 2 * FINE), dice)
        clear = np.clip((0.955 - edge) * 26, 0, 1)
        strokes = noise(m.shape, (26 * FINE, 9 * FINE), dice)
        facet = np.floor(strokes * 1.6) / 1.6
        grain = noise(m.shape, (22 * FINE, 0.8 * FINE), dice)
        tool = np.clip(0.10 + 0.045 * grain + 0.05 * facet, 0, 0.24)
        ring = np.exp(-((edge - 0.93) / 0.03) ** 2) * 0.5   # the bark's own thickness throws a shade
        deep = np.where(m, deep, np.maximum(tool, ring) * clear)
    elif how == "burnt":
        reach = 0.011 if name in STATIONS else 0.005
        clear = np.exp(-(off / reach) ** 1.3) * (0.80 + 0.12 * noise(m.shape, 2.5 * FINE, dice))
        deep = np.where(m, np.clip(deep + 0.10 * noise(m.shape, 1.5 * FINE, dice), 0.5, 1), 0)
    elif how == "pressed":                                 # clay stands up a little beside a thumb
        clear = np.exp(-(off / 0.010) ** 2)
        clear[m] = 0
    small = lambda a: np.asarray(Image.fromarray(np.clip(a, 0, 1).astype(np.float32)).resize((W, H), Image.BOX))
    return small(deep), small(np.clip(clear, 0, 1)), (W, H)


def main():
    sheet = np.zeros((SHEET[1], SHEET[0], 2))
    where = {}
    made = {n: one(n, *l) for n, l in {**STATIONS, **THINGS}.items()}
    x = y = row = 2
    for n in sorted(made, key=lambda k: -made[k][2][1]):   # the highest first, row by row
        d, a, (w, h) = made[n]
        if x + w + 2 > SHEET[0]:
            x, y, row = 2, y + row + 4, 2
        assert y + h + 2 <= SHEET[1], "the sheet is full at " + n
        sheet[y:y + h, x:x + w, 0], sheet[y:y + h, x:x + w, 1] = d, a
        size = {**STATIONS, **THINGS}[n][3]
        where[n] = [round(x / SHEET[0], 6), round(y / SHEET[1], 6), round(w / SHEET[0], 6), round(h / SHEET[1], 6), size[0], size[1]]
        x += w + 4
        row = max(row, h)
    used = y + row + 2
    print("used", used, "of", SHEET[1])
    os.makedirs(OUT, exist_ok=True)
    Image.fromarray((sheet * 255 + 0.5).astype(np.uint8), "LA").save(os.path.join(OUT, "sheet.png"), optimize=True)
    json.dump(where, open(os.path.join(OUT, "sheet.json"), "w"), indent=0)
    if len(sys.argv) > 1:
        g, a = sheet[:used, :, :1], sheet[:used, :, 1:]
        base = np.array([150, 118, 84.0])
        im = base * (1 - a * 0.35) * (1 - g * 0.9)
        Image.fromarray(im.astype(np.uint8)).save(sys.argv[1])


main()

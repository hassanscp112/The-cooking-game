"""The wooden tags of the whole animals: the same tag as a station's, with the animal burnt into it. They lie in market/art/tags.png, three beside each other.
   python3 tools/art/market_tags.py game/market/art
Drawn here as shapes, 143 wide and 100 high like the tag itself; a shape is a list of round strokes [x, y, r] or a closed line through points."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = sys.argv[1]
K = 8
W, H = 143, 100
CELL = 128


def curve(points, closed=True, n=12):
    """a soft line through these points"""
    p = np.array(points, float)
    m = len(p)
    out = []
    for i in range(m if closed else m - 1):
        a, b, c, d = (p[(i + j) % m] if closed else p[min(max(i + j, 0), m - 1)] for j in (-1, 0, 1, 2))
        for t in np.arange(n) / n:
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        out.append(p[-1])
    return np.array(out)


class Burnt:
    """dark is burnt deep, a line of bare wood is left between two parts that lie on each other"""
    def __init__(self):
        self.im = Image.new('L', (W * K, H * K), 0)
        self.d = ImageDraw.Draw(self.im)

    def shape(self, points, ink=255, rim=0.):
        q = [tuple(x) for x in curve(points) * K]
        if rim:
            self.d.line(q + q[:2], fill=0, width=int(rim * 2 * K), joint='curve')
        self.d.polygon(q, fill=ink)

    def stroke(self, points, r0, r1=None, ink=255):
        c = curve(points, False)
        for i, (x, y) in enumerate(c):
            r = r0 + ((r1 if r1 is not None else r0) - r0) * i / (len(c) - 1)
            self.d.ellipse([(x - r) * K, (y - r) * K, (x + r) * K, (y + r) * K], fill=ink)


def legs(b, xs, top, foot, r0, r1, hoof=2.2):
    for x, lean in xs:
        b.stroke([(x, top), (x + lean * .4, (top + foot) / 2), (x + lean, foot - 1.5)], r0, r1)
        b.stroke([(x + lean - .4, foot - 1.6), (x + lean + 1.4, foot - 1.2)], hoof, hoof * .8)


def sheep():
    b = Burnt()
    legs(b, [(52, -2), (60, 1), (86, 0), (93, 2)], 66, 91, 2.6, 1.9)
    wool = []
    for k in range(15):                                      # a fleece of soft lumps
        a = 2 * np.pi * k / 15
        for d, s in ((0, 1.0), (.5, .90)):
            e = a + d * 2 * np.pi / 15
            wool.append((71 + 30 * s * np.cos(e), 54 + 18.5 * s * np.sin(e)))
    b.shape(wool)
    b.shape([(98, 40), (105, 36), (114, 39), (119, 47), (118, 52), (112, 53), (105, 51), (99, 49)], rim=1.3)
    b.shape([(99, 38), (93, 41), (89, 46), (94, 47), (100, 43)], rim=1.2)
    for x, y in ((56, 46), (68, 41), (80, 46), (62, 57), (75, 57), (88, 57), (50, 57)):      # curls
        b.stroke([(x - 3.4, y + 1), (x - 1.6, y - 2), (x + 1.8, y - 1.8), (x + 3, y + 1.2)], .75, ink=70)
    return b


def goat():
    b = Burnt()
    legs(b, [(50, -4), (58, 0), (87, 0), (94, 3)], 62, 91, 3.0, 1.8)
    b.shape([(42, 47), (48, 42), (62, 43), (76, 44), (88, 41), (97, 34), (103, 30), (108, 38), (103, 50), (98, 60), (90, 65), (76, 67), (62, 65), (50, 65), (43, 57)])
    b.shape([(100, 31), (107, 26), (114, 28), (122, 37), (121, 42), (114, 42), (107, 40), (101, 38)], rim=1.2)
    b.stroke([(106, 27), (101, 20), (93, 17), (86, 19)], 2.5, .8)
    b.stroke([(110, 27), (107, 20), (101, 15), (94, 13)], 2.0, .7)
    b.stroke([(117, 42), (117, 48), (114, 54)], 2.1, .6)
    b.shape([(103, 32), (96, 32), (91, 36), (96, 37), (103, 36)], rim=1.)
    b.stroke([(43, 48), (37, 43), (36, 36)], 2.6, 1.2)
    for x in (54, 62, 70, 78, 86):                           # long hair under its belly
        b.stroke([(x, 64), (x - 1.5, 70)], 1.9, .6)
    return b


def calf():
    b = Burnt()
    legs(b, [(42, -3), (51, 1), (88, 0), (96, 2)], 60, 91, 3.8, 2.3, 2.7)
    b.shape([(33, 44), (39, 37), (54, 38), (70, 40), (85, 38), (96, 32), (105, 30), (109, 40), (104, 53), (97, 62), (84, 65), (68, 66), (52, 63), (40, 62), (34, 54)])
    b.shape([(101, 31), (108, 26), (116, 28), (123, 38), (127, 45), (124, 50), (117, 49), (110, 43), (102, 40)], rim=1.2)
    b.shape([(106, 29), (99, 25), (92, 26), (90, 30), (97, 33), (105, 33)], rim=1.1)
    b.stroke([(34, 44), (29, 50), (28, 62), (29, 70)], 1.7, 1.2)
    b.shape([(27, 69), (31, 69), (32, 76), (29, 81), (26, 76)])
    for patch in ([(50, 42), (60, 43), (64, 50), (57, 57), (48, 53)], [(76, 44), (88, 43), (90, 51), (82, 57), (75, 52)]):
        b.shape(patch, 95)
    return b


def hen_at(b, x, y, s, flip=1):
    P = lambda l: [(x + flip * s * u, y + s * v) for u, v in l]
    for u in (-2, 4):
        b.stroke(P([(u, 14), (u + 1, 24)]), 1.2 * s, 1.0 * s)
        b.stroke(P([(u - 3, 25), (u + 1, 24), (u + 6, 25.5)]), 1.0 * s, .7 * s)
    b.shape(P([(-22, -14), (-15, -11), (-8, -3), (2, -3), (9, -10), (11, -20), (16, -24), (21, -21), (21, -12), (19, 0), (14, 11), (3, 17), (-9, 14), (-17, 4), (-23, -4), (-27, -13)]), rim=1.3)
    b.shape(P([(20, -21), (26, -18), (20, -16)]))
    for u, v in ((12, -25), (16, -27), (19.5, -24.5)):
        b.stroke(P([(u, v), (u, v)]), 2.3 * s)
    b.stroke(P([(21, -14), (21.5, -10)]), 1.9 * s, 1.5 * s)
    b.stroke(P([(-10, 1), (-4, 8), (5, 7), (10, 0)]), 1.0 * s, ink=70)
    b.stroke(P([(-17, -6), (-21, -10)]), .9 * s, ink=70)


def hen():
    b = Burnt()
    hen_at(b, 46, 63, 1.02)
    hen_at(b, 99, 65, .96, -1)
    return b


def duck():
    b = Burnt()
    for x in (64, 74):
        b.stroke([(x, 74), (x, 86)], 1.8)
        b.shape([(x - 2, 85), (x + 3, 85), (x + 10, 91), (x - 3, 91)])
    b.shape([(34, 47), (40, 51), (50, 51), (66, 49), (80, 51), (88, 46), (89, 38), (88, 30), (94, 25), (102, 26), (106, 33), (102, 41), (101, 50), (100, 62), (91, 74), (74, 79), (56, 76), (42, 66), (32, 54), (29, 47)])
    b.shape([(103, 29), (111, 33), (119, 35), (118, 39), (109, 39), (103, 37)], rim=1.1)
    b.stroke([(50, 57), (60, 67), (74, 68), (85, 60)], 1.2, ink=70)
    b.stroke([(56, 56), (64, 62), (74, 62)], 1.0, ink=70)
    b.stroke([(90, 43), (96, 45), (101, 43)], 1.3, ink=70)
    b.stroke([(38, 50), (33, 44), (36, 40)], 1.7, .9)
    return b


def turkey():
    b = Burnt()
    fan = []
    for k in range(9):                                       # the feathers of its tail, each with a round end
        a = np.radians(98 + 15.5 * k)
        x, y = 62 + 33 * np.cos(a), 62 - 33 * np.sin(a)
        b.stroke([(62, 62), ((62 + x) / 2, (62 + y) / 2), (x, y)], 2.0, 6.4)
        fan.append((a, x, y))
    for a, x, y in fan:
        b.stroke([(62 + 31 * np.cos(a - .10), 62 - 31 * np.sin(a - .10)), (62 + 35 * np.cos(a), 62 - 35 * np.sin(a)), (62 + 31 * np.cos(a + .10), 62 - 31 * np.sin(a + .10))], .9, ink=70)
    for i in range(8):
        a = (fan[i][0] + fan[i + 1][0]) / 2
        b.stroke([(62 + 19 * np.cos(a), 62 - 19 * np.sin(a)), (62 + 31 * np.cos(a), 62 - 31 * np.sin(a))], .5, 1.0, ink=40)
    for x in (68, 78):
        b.stroke([(x, 76), (x + 1, 89)], 1.6)
        b.stroke([(x - 3, 91), (x + 1, 89.5), (x + 7, 91.5)], 1.3, .9)
    b.shape([(50, 60), (58, 50), (72, 47), (84, 49), (92, 46), (95, 37), (96, 30), (102, 27), (107, 31), (105, 40), (103, 52), (100, 66), (90, 77), (74, 80), (59, 76), (51, 69)], rim=1.5)
    b.shape([(106, 31), (113, 34), (106, 36)])
    b.stroke([(106, 36), (108, 41), (107, 46)], 1.8, 1.3)
    b.stroke([(60, 62), (68, 70), (80, 70), (88, 62)], 1.1, ink=70)
    b.stroke([(66, 60), (73, 65), (82, 63)], .9, ink=70)
    return b


ALL = [('sheep', sheep), ('goat', goat), ('calf', calf), ('hen', hen), ('duck', duck), ('turkey', turkey)]
tag = np.asarray(Image.open(os.path.join(OUT, 'market.png')).convert('RGB')).astype(float)[:128, 128:] / 255
sheet = np.zeros((CELL * 2, CELL * 3, 3))
rng = np.random.default_rng(4)
for i, (name, draw) in enumerate(ALL):
    big = draw().im
    deep = np.asarray(big.resize((CELL, CELL), Image.BOX)).astype(float) / 255
    glow = np.asarray(big.filter(ImageFilter.GaussianBlur(2.4 * K)).resize((CELL, CELL), Image.BOX)).astype(float) / 255
    c = tag * 1.28                                            # its wood is planed fresh, so that the burnt part stands out
    c = c * (1 - .34 * np.clip(glow * 1.3, 0, 1))[..., None]      # singed round about
    k = np.clip(deep * (1.0 + .16 * rng.normal(size=deep.shape)), 0, 1)[..., None] * .93
    c = c * (1 - k) + k * np.array([.075, .040, .022]) * (1 + .5 * (tag / tag.mean() - 1))
    y, x = divmod(i, 3)
    sheet[y * CELL:(y + 1) * CELL, x * CELL:(x + 1) * CELL] = c
Image.fromarray((np.clip(sheet, 0, 1) * 255).round().astype(np.uint8)).save(os.path.join(OUT, 'tags.png'), optimize=True)
print('tags.png', [n for n, _ in ALL])

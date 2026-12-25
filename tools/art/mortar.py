"""The mortar, its pestle, the wooden spoon, the mixing bowl, the flat plate and the little spice bowl: one model file, one picture.
   python3 tools/art/mortar.py SCANS_DIR game/mortar/art
Every surface is cut from a photo scan (CC0, see SOURCES.md there). Zero is the middle of a thing's underside; the pestle's is the tip of its foot,
the spoon's the middle of its bowl. Tools lie along Z, their handle end at +Z.
Content rule: the mortar is a plain kitchen one. One lip, on one side: four knobs would be a cross from above."""
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb, Noise  # noqa: E402

SCANS, OUT = sys.argv[1:3]
S = 512
N1 = Noise(5)
sheet = np.zeros((S, S, 3))


def raw(name, box=None):
    im = Image.open(f'{SCANS}/{name}/colour.jpg').convert('RGB')
    return im.crop(box) if box else im


def arr(im, w, h):
    return np.asarray(im.resize((w, h), Image.LANCZOS), float) / 255


lum = lambda c: c @ [.3, .59, .11]
mix = lambda a, b, t: a * (1 - t) + b * t


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def seamless(c):
    """its right end goes over into its left end"""
    w = c.shape[1]
    k = w // 5
    t = np.linspace(0, 1, k)[None, :, None]
    c = c.copy()
    c[:, :k] = c[:, :k] * t + c[:, -k:][:, ::-1][:, ::-1] * (1 - t)
    return c


def grade(c, dark, mid, light, much=1.):
    """the scan's own light and dark, in our colours"""
    g = lum(c)
    lo, hi = np.percentile(g, 2), np.percentile(g, 98)
    t = np.clip((g - lo) / (hi - lo), 0, 1)[..., None]
    a, b, d = (np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255 for h in (dark, mid, light))
    g3 = np.where(t < .5, a + (b - a) * t * 2, b + (d - b) * (t * 2 - 1))
    return mix(c, g3, much)


def put(c, x, y):
    h, w = c.shape[:2]
    sheet[y:y + h, x:x + w] = np.clip(c, 0, 1)


class Mesh:
    def __init__(self):
        self.v, self.u, self.t, self.k = [], [], [], 0

    def grid(self, P, U, flip=False):
        r, c = P.shape[:2]
        i, j = np.meshgrid(np.arange(r - 1), np.arange(c - 1), indexing='ij')
        a, b = i * c + j, i * c + j + 1
        d, e = a + c, b + c
        t = np.concatenate([np.stack([a, b, e], -1).reshape(-1, 3), np.stack([a, e, d], -1).reshape(-1, 3)])
        if flip:
            t = t[:, ::-1]
        self.v.append(P.reshape(-1, 3)), self.u.append(U.reshape(-1, 2)), self.t.append(t + self.k)
        self.k += r * c

    def save(self, glb, name):
        v, u, t = np.concatenate(self.v), np.concatenate(self.u), np.concatenate(self.t)
        fn = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        ok = np.linalg.norm(fn, axis=1) > 1e-12
        t, fn = t[ok], fn[ok]
        key = {}
        w = np.array([key.setdefault(tuple(np.round(p, 6)), len(key)) for p in v])      # one normal for every place: no seams
        n = np.zeros((len(key), 3))
        for i in range(3):
            np.add.at(n, w[t[:, i]], fn)
        n = n[w]
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
        glb.add(name, v, n, (np.asarray(u) + .5) / S, t, 0)
        print(name, len(t), 'triangles', v.min(0).round(3), v.max(0).round(3))


def lathe(prof, k, warp=None):
    """rows x around x 3, first column again at the end; and how far along the line every row is, 0..1"""
    prof = np.array(prof, float)
    a = np.arange(k + 1) / k * 2 * np.pi
    P = np.stack([np.outer(prof[:, 0], np.cos(a)), np.repeat(prof[:, 1:2], k + 1, 1), np.outer(prof[:, 0], np.sin(a))], -1)
    if warp:
        P = warp(P)
        P[:, -1] = P[:, 0]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    return P, s / s[-1]


def band(P, s, x, y, w, h):
    """round the thing once = the width of its strip in the picture"""
    r, k = P.shape[:2]
    return np.stack([np.repeat(np.linspace(0, w - 1, k)[None], r, 0) + x, np.repeat((s * (h - 1))[:, None], k, 1) + y], -1)


def seen_from_above(P, x, y, size, reach):
    return np.stack([x + (P[..., 0] / reach * .5 + .5) * (size - 1), y + (P[..., 2] / reach * .5 + .5) * (size - 1)], -1)


g = Glb()
g.j['materials'] = [dict(name='Mortar')]

# ------------------------------------------------------------ the mortar: grey stone, hewn outside, rubbed smooth inside
granite = raw('stone_blocks-worn', (620, 436, 1000, 596))


def hewn(P):
    a = np.arctan2(P[..., 2], P[..., 0])
    y = P[..., 1]
    P = P.copy()
    lip = np.exp(-((((a - .55 + np.pi) % (2 * np.pi)) - np.pi) / .20) ** 2) * step(.080, .134, y)
    r = np.hypot(P[..., 0], P[..., 2])
    k = 1 + .012 * np.sin(a * 3 + .7) + .008 * np.sin(a * 5 + y * 40) + lip * .13 * step(.085, .10, r)
    P[..., 0] *= k
    P[..., 2] *= k
    P[..., 1] -= lip * .012 * step(.085, .10, r)
    return P


OUTER = [(0, 0), (.074, 0), (.081, .004), (.083, .014), (.081, .024), (.090, .040), (.104, .066), (.114, .094), (.1185, .116), (.119, .127), (.1155, .1335), (.109, .135)]
INNER = [(.109, .135), (.1035, .132), (.1005, .124), (.0970, .104), (.0895, .080), (.0770, .060), (.0600, .046), (.0390, .0375), (.0190, .0345), (0, .034)]
m = Mesh()
P, s = lathe(OUTER, 30, hewn)
m.grid(P, band(P, s, 0, 0, 384, 128), True)
c = seamless(grade(arr(granite.resize((768, 256)), 384, 128), '#4f4d48', '#8a867c', '#b9b3a4', .85))
yy = np.linspace(0, 1, 128)[:, None, None]
xx = np.linspace(0, 2 * np.pi, 384)[None, :, None]
c *= .62 + .38 * step(.30, .62, yy)                                     # dirt towards the foot
c = mix(c, c * 1.22, step(.88, .96, yy))                                # its edge is worn bright
q = np.stack(np.broadcast_arrays(np.cos(xx[..., 0]) * 3, yy[..., 0] * 5, np.sin(xx[..., 0]) * 3), -1)
c *= .86 + .28 * N1.fbm(q, 1.6)[..., None]
put(c, 0, 0)
P, s = lathe(INNER, 30, hewn)
m.grid(P, band(P, s, 0, 128, 384, 128), True)
c = seamless(grade(arr(granite.resize((768, 256)), 384, 128), '#5c5a54', '#86837a', '#a7a294', .9))
c = mix(c, ndimage.gaussian_filter(c, (1, 1, 0)) * 1.02, .7 * step(.15, .4, yy))      # polished by many years of pounding
c *= 1.12 - .50 * step(.10, .95, yy)
put(c, 0, 128)
m.save(g, 'Mortar')

# ------------------------------------------------------------ the pestle: one piece of olive wood, its foot worn round
wood = raw('wood_oiled-worn-table')
PEST = [(0, 0), (.014, .0015), (.0235, .0070), (.0290, .0160), (.0305, .0270), (.0285, .0400), (.0230, .0560), (.0178, .0720), (.0152, .0880), (.0142, .1050),
        (.0142, .1500), (.0150, .1800), (.0172, .2000), (.0205, .2140), (.0200, .2260), (.0140, .2340), (0, .2360)]
m = Mesh()
P, s = lathe(PEST, 14)
P = P[..., [0, 2, 1]] * [1, 1, 1]
m.grid(P, band(P, s, 384, 0, 64, 256), False)
c = arr(raw('wood_oiled-worn-table', (0, 0, 380, 1024)).rotate(0), 64, 256)
c = np.transpose(arr(raw('wood_oiled-worn-table', (0, 300, 1024, 560)), 256, 64), (1, 0, 2))
c = seamless(grade(c, '#6b4a28', '#a87c48', '#cfa569', .75))
v = np.linspace(0, 1, 256)[:, None, None]
c *= 1.0 - .22 * step(.20, .0, v) - .10 * step(.55, .45, abs(v - .62) * 2 + .3)
c = mix(c, c * [.80, .74, .66], step(.17, .05, v))                      # its foot has seen a lot of spice
put(c, 384, 0)
m.save(g, 'Pestle')

# ------------------------------------------------------------ the wooden spoon
L0, L1 = -.043, .262                                                     # tip and handle end, zero in the middle of the bowl
zz = np.concatenate([np.linspace(L0, .046, 13), [.060, .085, .13, .18, .225, .250, .259, L1]])
half = np.interp(zz, [L0, -.038, -.026, -.005, .015, .032, .046, .060, .085, .18, .225, .250, .259, L1], [0, .0145, .0255, .0305, .0275, .0190, .0115, .0085, .0076, .0080, .0094, .0094, .0068, 0])
dish = np.interp(zz, [L0, -.030, -.004, .020, .040, .050], [0, .0065, .0105, .0080, .0015, 0])          # how deep it is hollowed
rise = np.interp(zz, [L0, 0, .040, .070, .13, L1], [.0125, .0115, .0125, .0175, .0290, .0520])         # height of its rim: the handle climbs
thick = np.interp(zz, [L0, -.036, .035, .060, .25, L1], [.0008, .0038, .0050, .0105, .0115, .0010])
x = np.linspace(-1, 1, 9)
top, low = [], []
for z, w, d, r, t in zip(zz, half, dish, rise, thick):
    hollow = d * (1 - x ** 2) ** .8
    stem = step(.035, .065, z)
    crown = t * .42 * (1 - x ** 2) * stem                                # the handle is round, the bowl is not
    yt = r - hollow + crown
    yb = r - hollow * 1.02 - t * (np.sqrt(np.maximum(1 - x ** 2, 0)) * (1 - .0 * stem)) * (1 - .35 * (1 - stem) * x ** 2)
    top.append(np.stack([x * w, yt, np.full(9, z)], -1))
    low.append(np.stack([x * w, yb, np.full(9, z)], -1))
top, low = np.array(top), np.array(low)
m = Mesh()
for Q, f in ((top, False), (low, True)):
    U = np.stack([448 + 32 + Q[..., 0] / .032 * 30, 2 + (Q[..., 2] - L0) / (L1 - L0) * 251], -1)
    m.grid(Q, U, not f)
c = np.transpose(arr(raw('wood_oiled-worn-table', (0, 640, 1024, 900)), 256, 64), (1, 0, 2))
c = grade(c, '#7d5630', '#b98c55', '#dcb67c', .8)
Y, X = np.meshgrid(np.linspace(L0, L1, 256), np.linspace(-.032, .032, 64), indexing='ij')
inn = np.hypot(X / .027, (Y + .004) / .036)
c *= (1 - .26 * step(1.0, .55, inn))[..., None]
c = mix(c, c * [.78, .68, .56], (step(.03, -.04, Y) * .6)[..., None])
put(c, 448, 0)
m.save(g, 'Spoon')

# ------------------------------------------------------------ the mixing bowl, turned from one dark block
BOUT = [(0, 0), (.066, 0), (.070, .005), (.068, .011), (.092, .024), (.118, .050), (.135, .080), (.1395, .098), (.1395, .104), (.1370, .1075)]
BINN = [(.1370, .1075), (.1325, .106), (.1300, .099), (.1235, .075), (.1080, .046), (.0830, .0245), (.0530, .0150), (.0250, .0125), (0, .012)]


def grown(P):
    a = np.arctan2(P[..., 2], P[..., 0])
    k = 1 + .008 * np.sin(a * 2 + .4) + .004 * np.sin(a * 3)
    return P * np.stack([k, np.ones_like(k), k], -1)


m = Mesh()
P, s = lathe(BOUT, 30, grown)
m.grid(P, band(P, s, 0, 256, 256, 64), True)
c = seamless(grade(arr(raw('wood_oiled-dark', (0, 200, 1024, 460)), 256, 64), '#2b1a0f', '#5a3a20', '#7d5531', .55))
v = np.linspace(0, 1, 64)[:, None, None]
c *= (.66 + .44 * step(.25, .9, v)) * (1 - .30 * (abs(v - .80) < .022))      # one turned line, all the way round
put(c, 0, 256)
P, s = lathe(BINN, 30, grown)
m.grid(P, seen_from_above(P, 256, 256, 256, .1385), True)
Y, X = np.meshgrid(np.linspace(-1, 1, 256), np.linspace(-1, 1, 256), indexing='ij')
r = np.hypot(X, Y)
c = grade(arr(raw('wood_oiled-dark', (120, 60, 820, 760)), 256, 256), '#3a2414', '#6e4929', '#95683c', .55)
c *= (1.08 - .30 * step(.95, .45, r) + .05 * np.sin(r * 120) * step(.2, .5, r))[..., None]
c = mix(c, c * 1.18, step(.955, .985, r)[..., None])
put(c, 256, 256)
m.save(g, 'Mixing_Bowl')

# ------------------------------------------------------------ the flat plate: thrown clay under a dull grey-blue glaze
PLATE = [(0, 0), (.060, 0), (.064, .004), (.098, .008), (.121, .0175), (.1255, .0215), (.1255, .0245), (.1225, .0255), (.1180, .0235), (.1060, .0165), (.0920, .0125), (.0500, .0110), (0, .0108)]
m = Mesh()
P, s = lathe(PLATE, 32, lambda P: P * [1.0, 1, .992])
m.grid(P[:7], seen_from_above(P[:7], 0, 320, 192, .1275), True)
m.grid(P[6:], seen_from_above(P[6:], 0, 320, 192, .1275), True)
Y, X = np.meshgrid(np.linspace(-1, 1, 192), np.linspace(-1, 1, 192), indexing='ij')
r, a = np.hypot(X, Y), np.arctan2(Y, X)
c = grade(arr(raw('food_flour-close', (0, 0, 900, 900)), 192, 192), '#46575a', '#6d8080', '#8fa09a', .95)
q = np.stack([X * 2.4, Y * 2.4, np.zeros_like(X)], -1)
c *= (.84 + .32 * N1.fbm(q, 1.7))[..., None]
c *= (1 - .10 * (np.sin(r * 70 + a * .5) > .7) * step(.15, .3, r))[..., None]                     # the potter's fingers
c = mix(c, np.array([.46, .29, .17]) * (.8 + .4 * lum(c)[..., None] / .5), (step(.925, .97, r + .03 * (N1.fbm(q, 4) - .5)))[..., None])      # the glaze has worn off its rim
c *= (1 - .30 * np.exp(-((r - .80) / .05) ** 2))[..., None]
put(c, 0, 320)
m.save(g, 'Plate')

# ------------------------------------------------------------ the little spice bowl: bare red clay
SP = [(0, 0), (.0250, 0), (.0275, .0025), (.0345, .012), (.0400, .0235), (.0412, .0300), (.0400, .0320), (.0378, .0305), (.0355, .0220), (.0290, .0110), (.0180, .0062), (0, .0055)]
m = Mesh()
P, s = lathe(SP, 16, lambda P: P * [1.0, 1, .985])
m.grid(P, band(P, s, 192, 320, 64, 128), True)
c = grade(arr(raw('clay_fired-pot', (100, 700, 700, 980)), 64, 128), '#6e3a22', '#a3623b', '#c48a5c', .7)
v = np.linspace(0, 1, 128)[:, None, None]
c = seamless(c) * (.66 + .5 * step(.2, .5, v) - .34 * step(.62, .9, v))
put(c, 192, 320)
m.save(g, 'Spice_Bowl')
m.v = [v * [1.9, 1.75, 1.9] for v in m.v]                                # the same potter, a bigger one: chickpeas, garlic, nuts
m.save(g, 'Deep_Bowl')

# ------------------------------------------------------------ an iron hook for a lantern, clamped to the back of the table. Zero: the table's edge, on top
def rod(line, r, k=5):
    line = np.array(line, float)
    d = np.gradient(line, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    side = np.array([1., 0, 0])                                          # all of it stays in one plane
    up = np.cross(d, side)
    a = np.arange(k + 1) / k * 2 * np.pi
    rr = np.broadcast_to(np.asarray(r, float), (len(line),))
    return line[:, None] + (np.cos(a)[None, :, None] * side + np.sin(a)[None, :, None] * up[:, None]) * rr[:, None, None], np.linspace(0, 1, len(line))


m = Mesh()
t = np.linspace(0, 1, 9)
bow = [(0, .50 + .070 * math.sin(q), -.012 + .070 - .070 * math.cos(q)) for q in t * math.pi * .93]
curl = [(0, .490 - .016 * math.sin(q), .150 - .021 + .021 * math.cos(q) - .003) for q in (np.linspace(0, 1, 5) * math.pi * -1.1)[1:]]
P, s = rod([(0, -.075, -.012), (0, .0, -.012), (0, .25, -.012), (0, .42, -.012)] + bow, [.0065] * 4 + list(np.linspace(.0062, .0042, 9)))
m.grid(P, band(P, s, 192, 448, 64, 64))
P, s = rod([(0, -.072, .055), (0, -.075, .045), (0, -.075, -.010), (0, -.068, -.014)], .0058)
m.grid(P, band(P, s, 192, 448, 64, 24))
P, s = rod([(0, .0045, .058), (0, .0045, .040), (0, .0045, -.008), (0, .0, -.014)], .0052)
m.grid(P, band(P, s, 192, 448, 64, 24))
put(grade(arr(raw('iron_worn-dark', (0, 0, 420, 420)), 64, 64), '#1d1a18', '#3d3833', '#6d6259', .8), 192, 448)
m.save(g, 'Hook')

# ------------------------------------------------------------ little jugs of the same clay: wide open, with a strap to hold them by, so that nobody takes them for bottles
def jug(name, prof, inside, ear, lip):
    """prof, inside: outer and inner line, the last row of one is the first of the other. ear: points of the handle. lip: how far it is pinched out"""
    top = prof[-1][1]

    def pinch(P):
        P = P.copy()
        r, a, y = np.hypot(P[..., 0], P[..., 2]), np.arctan2(P[..., 2], P[..., 0]), P[..., 1]
        near = np.exp(-((((a) % (2 * np.pi)) - np.pi) / .42) ** 2) * step(top - .020, top, y)
        k = 1 + near * lip
        P[..., 0] *= k
        P[..., 2] *= 1 - near * .16
        P[..., 1] += near * .0035
        return P
    m = Mesh()
    P, s = lathe(prof, 18, pinch)
    m.grid(P, band(P, .5 * s, 192, 320, 64, 128), True)
    P, s = lathe(inside, 18, pinch)
    m.grid(P, band(P, .52 + .44 * s, 192, 320, 64, 128), True)
    e = np.array(ear, float)
    t = np.linspace(0, len(e) - 1, 9)
    e = np.stack([np.interp(t, range(len(e)), e[:, 0]), np.interp(t, range(len(e)), e[:, 1])], -1)
    e[1:-1] = (e[:-2] + 2 * e[1:-1] + e[2:]) / 4
    P, s = rod([(0, y, x) for x, y in e], [.0062, .0056, .0052, .0050, .0050, .0050, .0052, .0058, .0066], 6)
    P = P[..., [2, 1, 0]] * [1, 1, 1.35]                                   # the handle stands at +X, flat like a strap
    m.grid(P, band(P, .15 + .3 * s, 192, 320, 64, 128), True)
    m.save(g, name)


jug('Small_Jug', [(0, 0), (.0260, 0), (.0300, .004), (.0400, .020), (.0440, .038), (.0420, .054), (.0365, .067), (.0350, .075), (.0375, .0840), (.0365, .0860)],
    [(.0365, .0860), (.0335, .0835), (.0312, .075), (.0328, .067), (.0385, .054), (.0405, .038), (.0365, .020), (.0250, .008), (0, .0065)],
    [(.034, .078), (.052, .081), (.066, .070), (.066, .052), (.055, .038), (.040, .030)], .20)

# ------------------------------------------------------------ what two fingers hold of a powder. Nobody sees it, the powder itself is drawn over it
m = Mesh()
P, s = lathe([(0, 0), (.0060, 0), (.0070, .004), (0, .0075)], 5)
m.grid(P, band(P, s, 192, 320, 64, 128), True)
m.save(g, 'Pinch')

os.makedirs(OUT, exist_ok=True)
g.save(f'{OUT}/mortar.glb')
Image.fromarray((sheet * 255 + .5).astype(np.uint8)).save(f'{OUT}/mortar.png', optimize=True)

# ------------------------------------------------------------ skins of what gets crushed, grey: every kind has its own colour in the game
T = 64
tiles = np.zeros((T * 2, T * 4))


def rank(a, lo, hi):
    f = np.fft.fftfreq(T) * T
    r = np.hypot(*np.meshgrid(f, f))
    b = np.real(np.fft.ifft2(np.fft.fft2(a) * np.exp(-(r / hi) ** 2) * (1 - np.exp(-(r / lo) ** 2))))
    return b.ravel().argsort().argsort().reshape(b.shape) / (b.size - 1)


def grey(name, box):
    return lum(arr(raw(name, box), T, T))


leather, grit, flour, bark = grey('leather_wrinkled', (0, 0, 380, 380)), grey('ground_gravelly-earth-grey', (100, 100, 700, 700)), grey('food_flour-close', (0, 0, 500, 500)), grey('bark_pale-rough', (0, 0, 420, 420))
Y, X = np.meshgrid(np.linspace(0, 1, T), np.linspace(0, 1, T), indexing='ij')
smooth = .92 + .08 * rank(flour, .5, 2)                                                         # 0 a smooth skin: chickpea, coriander, garlic
wrinkle = .58 + .42 * rank(leather, 3, 14) ** .8                                               # 1 wrinkled: peppercorn, sumac, dried lime
ribs = (.62 + .38 * (.5 + .5 * np.sin(X * 2 * np.pi * 7)) ** .7) * (.85 + .15 * rank(bark, 2, 12))      # 2 ribs along: cumin, cardamom, chili
broken = .74 + .26 * rank(grit, 4, 20)                                                         # 3 a broken face
vein = .70 + .22 * rank(flour, 3, 12) + .14 * np.exp(-((X - .5) / .03) ** 2) - .12 * (np.abs(((Y * 5 + np.abs(X - .5) * 2.4) % 1) - .5) < .07)      # 4 a leaf
powder = .74 + .26 * rank(grit, 12, 40)                                                        # 5 powder
crumbs = .40 + .60 * rank(grit, 5, 15)                                                         # 6 crumbs
paste = .82 + .18 * rank(flour, 1, 6)                                                          # 7 paste
for i, c in enumerate((smooth, wrinkle, ribs, broken, vein, powder, crumbs, paste)):
    tiles[(i // 4) * T:(i // 4 + 1) * T, (i % 4) * T:(i % 4 + 1) * T] = np.clip(c, 0, 1)
Image.fromarray((tiles * 255 + .5).astype(np.uint8)).save(f'{OUT}/skins.png', optimize=True)

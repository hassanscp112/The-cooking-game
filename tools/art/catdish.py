"""The cats' dish: an old wide slipware dish, chipped at its rim and too worn for guests, let into a slice of tree trunk.
   python3 tools/art/catdish.py SCANS_DIR game/catdish
Writes dish.glb (Dish, Slice) and dish.png. Metres, Y up, zero on the ground in the middle of the dish; who fills it stands at -Z: there the slice is
broader and has room for its label. The dish has a picture of its own, the slice is laid with the tiles of game/assets/scans (shade, bark, moss, 1).
HOLDS stands on its card in game/catdish/part.gd too, change both."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'labels'))
import draw  # noqa: E402
import scans  # noqa: E402
from sdfkit import Glb, Noise  # noqa: E402
from solids import V, Part, smooth  # noqa: E402

SCANS, OUT = sys.argv[1:3]
N1, N2, N3 = Noise(8), Noise(31), Noise(57)
AROUND = 48
# the inside line [radius, height]
HOLDS = [(.150, .034), (.185, .046), (.215, .070), (.236, .105), (.246, .128)]
FLOOR = .030
LIP = [(.246, .128), (.2525, .1335), (.2600, .1320), (.2640, .1250)]
SHELL = [(.2640, .1250), (.2610, .1120), (.2440, .0780), (.2300, .0620)]           # the rest is down in the wood
CHIPS = [(2.35, .085, .0105), (5.02, .060, .0075), (.62, .040, .0050)]            # where, how wide (radians, half), how deep a piece is out of the rim
W, H = 512, 256
IN_Y, LIP_Y, OUT_Y, DISC = (2, 62), (64, 78), (80, 122), (64, 190, 62)             # rows of the sheet, and the floor: middle and radius in dots


def chipped(a, y):
    """how far the rim is down there"""
    d = np.zeros_like(a)
    for c, w, h in CHIPS:
        t = np.abs(np.angle(np.exp(1j * (a - c)))) / w
        d = np.maximum(d, h * np.clip(1 - t ** 3, 0, 1) * (1 + .25 * np.sin(a * 90 + c)))
    return d * smooth(.108, .128, y)


def dish():
    p = Part()
    an = np.arange(AROUND + 1) * 2 * math.pi / AROUND
    an[-1] = 0.
    extra = []                                       # finer where a chip is
    for c, w, _ in CHIPS:
        extra += [c - w, c - w * .6, c, c + w * .6, c + w]
    an = np.concatenate([np.unique(np.round(np.concatenate([an[:-1], np.mod(extra, 2 * math.pi)]), 4)), [2 * math.pi]])
    wob = 1 + .004 * np.sin(2 * an + .7) + .0025 * np.sin(3 * an + 2)                # thrown by hand
    wob[-1] = wob[0]

    def side(prof, rows, flip):
        prof = np.array(prof, float)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
        L /= L[-1]
        y = prof[:, 1:] - chipped(an[None], prof[:, 1:])
        P = np.stack([prof[:, :1] * np.cos(an) * wob, y, prof[:, :1] * np.sin(an) * wob], -1)
        U = np.stack(np.broadcast_arrays(an / (2 * math.pi), ((rows[0] + .5 + L * (rows[1] - rows[0] - 1)) / H)[:, None]), -1)
        p.grid(P, U, np.ones(P.shape[:2] + (4,)), flip=flip)
        return P
    inner = side(HOLDS[::-1], IN_Y, True)
    side(LIP, LIP_Y, True)
    side(SHELL, OUT_Y, True)
    ring = inner[-1]
    mid = np.broadcast_to(V(0, FLOOR, 0), ring.shape)
    P = np.stack([ring, mid * [0, 1, 0]])
    k = HOLDS[0][0]
    U = np.stack([(DISC[0] + P[..., 0] / k * DISC[2]) / W, (DISC[1] - P[..., 2] / k * DISC[2]) / H], -1)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)), flip=True)
    return p


# ------------------------------------------------------------ its picture
def hexed(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.


CREAM, HONEY, CLAY, SLIP, DARK = hexed('c9b283'), hexed('9a6f34'), hexed('8a4a2e'), hexed('4a2614'), hexed('22140d')


def mix(a, b, t):
    return a + (np.asarray(b) - a) * np.asarray(t)[..., None]


def clay(u, v):
    """fired clay without glaze. u, v in metres"""
    s = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'clay_fired-pot'), (.0, .66, .33, .99)), .9, 1.0), 256)
    i, j = np.floor(v / .5 * 256).astype(int) % 256, np.floor(u / .5 * 256).astype(int) % 256
    return s[i, j] * .55 + CLAY * .45


def glazed(P, u, v, low):
    """cream slip under honey glaze: the glaze is thick and dark where it ran together, thin on every edge. low: 0 rim, 1 floor"""
    runs = N1(np.stack([np.cos(u / .25) * 3, np.sin(u / .25) * 3, v * 2.5], -1), 5.)
    c = mix(CREAM * 1.0 + 0 * u[..., None], HONEY, np.clip(.16 + .42 * low + .55 * (runs - .5) + .25 * (N2(P, 26.) - .5), 0, .85))
    c = c * (.90 + .20 * N3(P, 60.))[..., None]
    return mix(c, SLIP, .30 * smooth(.66, .78, N2(P, 15.)))                    # where old soup has stained it


def stroke(d, wide):
    return smooth(wide, wide * .45, np.abs(d))


def fish(x, y):
    """a fat fish in brown slip at the bottom, seen when they have licked it clean: the one from the labels, all filled and only its shape, no eye.
    (Two bowed lines that meet and go on as a tail are a sign of faith and not a fish.)"""
    c = draw.Cut(1.05, 1.05, 120)
    draw.fish(c)
    m = np.asarray(c.im.resize((252, 252), Image.BOX), float) / 255
    i, j = np.round((1.05 - y) / 2.1 * 252 - .5).astype(int), np.round((x + 1.05) / 2.1 * 252 - .5).astype(int)
    ok = (i >= 0) & (j >= 0) & (i < 252) & (j < 252)
    return np.where(ok, m[np.clip(i, 0, 251), np.clip(j, 0, 251)], 0)


def hair(A, v):
    """one fine crack from the biggest chip down the wall"""
    c = CHIPS[0][0] + .05 + .10 * np.sin(v * 46) + .35 * v
    return np.exp(-(np.angle(np.exp(1j * (A - c))) * .22 / .0019) ** 2) * smooth(.125, .100, v)


def paint():
    im = np.zeros((H, W, 3)) + CLAY * .6
    X = (np.arange(W) + .5) / W
    a = X * 2 * math.pi

    def rows(r, prof):
        prof = np.array(prof, float)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
        v = (np.arange(r[1] - r[0]) + .0) / (r[1] - r[0] - 1) * L[-1]
        rr, yy = np.interp(v, L, prof[:, 0]), np.interp(v, L, prof[:, 1])
        A, R = np.meshgrid(a, rr)
        Y = np.repeat(yy[:, None], W, 1)
        return A, R, Y, np.repeat(v[:, None], W, 1), np.stack([R * np.cos(A), Y, R * np.sin(A)], -1)
    chip = lambda A: np.maximum.reduce([np.clip(1.35 - np.abs(np.angle(np.exp(1j * (A - c)))) / w, 0, 1) for c, w, _ in CHIPS])
    # inside
    A, R, Y, v, P = rows(IN_Y, HOLDS[::-1])
    c = glazed(P, A * .25, v, smooth(.02, .14, v))
    wave = .0345 + .0065 * np.sin(A * 15)                                       # a band of slip between two lines, drawn while the wheel turned
    c = mix(c, SLIP, .88 * np.maximum.reduce([stroke(v - wave, .0042), stroke(v - .0195 - .0008 * np.sin(A * 3), .0026), stroke(v - .0500 - .0008 * np.sin(A * 2 + 1), .0026)]) * (.72 + .28 * N3(P, 40.) > .55 + .20 * N2(P, 9.)))
    c = mix(c, clay(A * .25, v), np.clip(chip(A) * 2, 0, 1) * smooth(.016, .006, v + .006 * N2(P, 50.)))
    c = mix(c, DARK, .75 * hair(A, v))
    c *= (1 - .32 * smooth(.055, .141, v))[..., None]                            # deeper down less light comes in
    im[IN_Y[0]:IN_Y[1]] = c
    # the rim, its glaze rubbed away by many hands and tongues
    A, R, Y, v, P = rows(LIP_Y, LIP)
    worn = np.clip(1.5 * (N1(P, 11.) - .42) + chip(A) * 2, 0, 1) > .40
    im[LIP_Y[0]:LIP_Y[1]] = mix(glazed(P, A * .25, v, .15) * 1.06, clay(A * .25, v) * 1.12, worn)
    # outside: bare clay, over which the glaze has run down
    A, R, Y, v, P = rows(OUT_Y, SHELL)
    down = .010 + .030 * np.clip(N1(np.stack([np.cos(A) * 4, np.sin(A) * 4, 0 * A], -1), 2.2) * 1.5 - .25, 0, 1) ** 1.5
    c = mix(clay(A * .25, v) * .92, glazed(P, A * .25, v, .55), v < down)
    c = mix(c, DARK, .55 * stroke(v - down, .0022))
    im[OUT_Y[0]:OUT_Y[1]] = c * (1 - .50 * smooth(.030, .066, v))[..., None]      # into the wood with it
    # the floor
    y, x = np.mgrid[0:H, 0:W]
    fx, fy = (x + .5 - DISC[0]) / DISC[2], (DISC[1] - y - .5) / DISC[2]
    far = np.hypot(fx, fy)
    P = np.stack([fx * .15, 0 * fx + .03, fy * .15], -1)
    c = glazed(P, np.arctan2(fy, fx) * .25, far * .05, .62)
    c = c * (1 - .05 * (np.sin(far * 30) > .55))[..., None]                       # the turner's finger
    c = mix(c, SLIP, .86 * fish(fx / .86, fy / .86) * (.80 + .20 * N3(P, 45.)))
    c = c * (.70 - .06 * far)[..., None]
    m = (far < 1.06) & (y > OUT_Y[1] + 2)
    im[m] = c[m]
    Image.fromarray((np.clip(im, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'dish.png'), optimize=True)


# ------------------------------------------------------------ the slice of a trunk
TOP = .076
MID = V(0, 0, -.064)                                 # its own middle
CRACK = [(.42, .050, .055), (3.70, .030, .035), (1.95, .022, .030)]             # it has dried: where, how wide at the bark (metres), how far in


def outline(a):
    return .348 + .010 * math.sin(2 * a + .9) + .0075 * math.sin(3 * a + 2.2) + .0045 * math.sin(5 * a) + .0030 * math.sin(9 * a + 1)


def slice_():
    p = Part()
    g = np.random.default_rng(7)
    an = list(np.arange(40) * 2 * math.pi / 40)
    notch = {}
    for c, w, d in CRACK:
        h = w / 2 / .35
        an = [a for a in an if abs(np.angle(np.exp(1j * (a - c)))) > h * 1.25]
        an += [c - h, c, c + h]
        notch[round(c, 5)] = d
    an = sorted(an)
    an.append(an[0] + 2 * math.pi)
    n = len(an)
    at = lambda a, r, y: MID + V(math.cos(a) * r, y, math.sin(a) * r)
    full = np.array([outline(a) for a in an])
    cut = np.array([notch.get(round(a, 5), 0.) for a in an])
    wob = np.array([.005 * g.uniform(-1, 1) for _ in range(n - 1)])
    wob = np.append(wob, wob[0])
    high = np.array([.004 * math.sin(a * 2 + 1) + .0025 * math.sin(a * 5) for a in an])      # nobody saws quite level
    # the bark, from the earth up
    rows = [(-.075, .024), (.006, .012), (.034, .002), (.058, .000), (TOP - .006, -.002)]
    P = np.array([[at(a, full[i] + o + wob[i] * (1 if y > 0 else 2) - cut[i] * smooth(-.02, .03, y), y + (high[i] if y > .05 else 0)) for i, a in enumerate(an)] for y, o in rows])
    U = np.stack(np.broadcast_arrays(np.array(an) / (2 * math.pi) * 1.5, np.array([-r[0] for r in rows])[:, None] * .8), -1)
    y = P[..., 1]
    shade = (.50 + .42 * smooth(-.01, .05, y)) * (1 - .55 * (cut > 0))
    moss = np.clip(.95 * smooth(.050, .004, y) * (.35 + .9 * N1(P, 7.)), 0, .80) * (cut == 0)
    p.grid(P, U, np.stack([shade, 0 * y + 1., moss, .75 + 0 * y], -1), soft=False, flip=True)
    # its top: bark, wood, and the hollow the dish sits in
    def ring(r_of, drop, col):
        return np.array([at(a, r_of(i, a), TOP + high[i] - drop) for i, a in enumerate(an)]), col
    hole = []
    for a in an:                                     # where the ray from its own middle meets the edge of the dish
        d = V(math.cos(a), 0, math.sin(a))
        b = MID @ d
        hole.append(-b + math.sqrt(b * b - MID @ MID + .2480 ** 2))
    bark_in = lambda i, a: full[i] + wob[i] - .017 - cut[i] * .92
    R = [np.array([at(a, full[i] + wob[i] - .002 - cut[i], TOP + high[i] - .006) for i, a in enumerate(an)]),
         np.array([at(a, bark_in(i, a), TOP + high[i]) for i, a in enumerate(an)]),
         np.array([at(a, min(hole[i] + .010, bark_in(i, a) - .004), TOP + high[i] * .5 + .001) for i, a in enumerate(an)]),
         np.array([at(a, hole[i], TOP - .004) for i, a in enumerate(an)]),
         np.array([at(a, hole[i] - .012, TOP - .030) for i, a in enumerate(an)])]
    k = .352 * 2 * 1.12                              # the picture of the cut trunk has dark bark round it, out there the tile with bark takes over
    for q, s0, s1, g0, g1 in ((0, .62, .70, 1, 1), (1, .70, .86, 0, 0), (2, .80, .42, 0, 0), (3, .30, .16, 0, 0)):
        P = np.stack([R[q], R[q + 1]])
        U = np.stack([.5 + (P[..., 0] - MID[0]) / k, .5 + (P[..., 2] - MID[2]) / k], -1)
        y = 0 * P[..., 1]
        s = np.stack([np.full(n, s0), np.full(n, s1)]) * (1 - .6 * np.stack([(cut > 0) * 1., (cut > 0) * (.9 if q == 0 else .0)]))
        moss = np.clip(1.5 * (N2(P, 5.) - .56) * (q == 0) + 1.1 * (N1(P, 4.) - .66) * (q == 1), 0, .7)
        p.grid(P, U, np.stack([s, np.stack([y[0] + g0, y[1] + g1]), moss, y + .95], -1), soft=False, flip=True)
    return p


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    paint()
    glb = Glb()
    m = glb.material('dish'), glb.material('slice')
    dish().put(glb, 'Dish', m[0])
    slice_().put(glb, 'Slice', m[1])
    glb.save(os.path.join(OUT, 'dish.glb'))
    r = np.array([FLOOR] + [h for _, h in HOLDS]), np.array([HOLDS[0][0]] + [x for x, _ in HOLDS])
    y = np.linspace(FLOOR, .120, 400)
    print('holds %.1f litres' % (np.trapezoid(np.pi * np.interp(y, *r) ** 2, y) * 1000))

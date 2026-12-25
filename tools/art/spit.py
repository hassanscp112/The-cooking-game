"""The turning spit: a long low hearth of field stones, a pier at each end, an iron bar that lies on top of them, and a slab of a tree trunk as the wheel.
   python3 tools/art/spit.py game/spit
Metres, Y up. Zero is on the ground in the middle. The bar runs along X, you work from +Z, the wheel is at +X.
The wheel is one round slab: no spokes and no planks. The piers end under the bar and nothing stands up beside it, so that nowhere two beams cross.
Hearth, vertex colours as in game/look/scan.gdshader: r shade, g soot (burned), b moss, a what the camp fire sees.
Turning parts: r shade, g the second tile (a cut trunk), b the third (bark)."""
import math
import os
import sys

import numpy as np
from scipy.spatial import ConvexHull

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb, Noise  # noqa: E402
from solids import *

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
N1 = Noise(31)
LOW = .70                            # so high the bar lies; the same numbers are in game/spit/spit.gd
CLEAR = .97                          # half the free length between the piers
BAR = .017
WHEEL = (1.300, .062, .255)          # where along the bar, half as thick, how wide
IN = (.785, .215)                    # half of the ember bed
RIM = .345                           # how high the wall round the embers is

glb = Glb()
mat = glb.material('Spit')


def stone(part, at, half, g, shade=1.):
    """a field stone: a worn block with a few flat faces"""
    n = 15
    i = np.arange(n) + .5
    a, b = np.arccos(1 - 2 * i / n), math.pi * (1 + 5 ** .5) * i + g.random() * 6
    d = np.stack([np.cos(b) * np.sin(a), np.cos(a), np.sin(b) * np.sin(a)], -1) + g.normal(0, .10, (n, 3))
    d /= np.abs(d).max(1, keepdims=True) ** .72 * np.linalg.norm(d, axis=1, keepdims=True) ** .28         # between a ball and a box
    p = at + d * half * g.uniform(.94, 1.06, (n, 1))
    h = ConvexHull(p)
    t = p[h.simplices]
    m = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    t = np.where(((m * (t.mean(1) - p.mean(0))).sum(1) < 0)[:, None, None], t[:, ::-1], t)
    m = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    k = np.abs(m).argmax(1)
    o = g.random(2)
    uv = np.stack([np.where(k[:, None] == 0, t[..., 2], t[..., 0]), np.where(k[:, None] == 1, t[..., 2], t[..., 1])], -1) / TILE * 1.6 + o
    q = t.reshape(-1, 3)
    low = smooth(-.02, .16, q[:, 1])
    dark = shade * g.uniform(.74, 1.06) * (.45 + .55 * low) * (.72 + .28 * smooth(-.8, .6, (q[:, 1] - at[1]) / half[1]))
    ins = np.maximum(smooth(IN[0] + .17, IN[0] - .02, np.abs(q[:, 0])) * smooth(IN[1] + .11, IN[1] - .01, np.abs(q[:, 2])), 0)
    soot = ins * smooth(.10, .30, q[:, 1]) * .85
    moss = smooth(.24, .02, q[:, 1]) * (N1(q, 5.) > .45) * .62
    part.flat(t, uv, np.stack([dark * (1 - .45 * ins), soot, moss * (1 - ins), .62 + 0 * dark], -1).reshape(-1, 3, 4))


def course(part, a, b, y, half, wide, g, shade=1.):
    """one row of stones from a to b (x, z)"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L = np.linalg.norm(b - a)
    d = (b - a) / L
    cuts = [0.]
    while cuts[-1] < L - wide * 1.45:
        cuts.append(cuts[-1] + wide * g.uniform(.75, 1.35))
    cuts.append(L)
    for u, v in zip(cuts[:-1], cuts[1:]):
        c = a + d * (u + v) / 2 + g.uniform(-.008, .008, 2)
        along = (v - u) / 2 * 1.06
        h = V(along if abs(d[0]) > .5 else half[0], half[1] * g.uniform(.94, 1.10), half[0] if abs(d[0]) > .5 else along)
        stone(part, V(c[0], y, c[1]), h, g, shade)


def hearth():
    p = Part()
    g = np.random.default_rng(12)
    X, Z = IN[0] + .075, IN[1] + .072
    for k, y in enumerate((.075, .195, .300)):
        shift = .05 * (k % 2)
        for z in (Z, -Z):
            course(p, (-X - .05 + shift, z), (X + .05 - shift, z), y, (.080, .063 if k < 2 else .050), .215, g)
    for s in (-1, 1):                                                         # what lies between the wall and the pier
        course(p, (s * (X + .03), -Z + .10), (s * (X + .03), Z - .10), .10, (.085, .10), .20, g)
        course(p, (s * (X + .03), -Z + .10), (s * (X + .03), Z - .10), .27, (.080, .080), .18, g)
        x = s * (CLEAR + .115)
        for k, (y, hy) in enumerate(((.085, .090), (.245, .084), (.395, .080), (.535, .074))):           # the pier, a little thinner towards its top
            w = .205 - .018 * k
            if k % 2 == 0:
                stone(p, V(x, y, -w * .5), V(.118, hy, w * .53), g)
                stone(p, V(x, y, w * .5), V(.122, hy, w * .53), g)
            else:
                stone(p, V(x, y, 0), V(.112, hy, w), g)
        stone(p, V(x, LOW - .052, 0), V(.100, .042, .140), g, 1.1)           # the flat stone the bar turns on
        for z in (-1, 1):                                                     # and two pebbles that keep it from rolling off
            stone(p, V(x + .01 * z, LOW - .004, z * .056), V(.052, .026, .032), g, 1.05)
    bed = []                                                                  # ash under the embers
    nx, nz = 10, 4
    f = lambda i, j: V((i / nx * 2 - 1) * (IN[0] + .03), .285 + .012 * math.sin(i * 1.9 + j * 2.3), (j / nz * 2 - 1) * (IN[1] + .03))
    for i in range(nx):
        for j in range(nz):
            a, b, c, d = f(i, j), f(i, j + 1), f(i + 1, j + 1), f(i + 1, j)
            bed += [[a, b, c], [a, c, d]]
    bed = np.array(bed)
    p.flat(bed, bed[..., [0, 2]] / TILE * 1.6 + .3, np.ones(bed.shape[:2] + (4,)) * [.62, 1., 0, .2])
    return p


def turning():
    """what turns: bar, wheel and its peg"""
    p = Part()
    # the bar, eight sides, hammered to a point at its far end
    prof = [(-1.170, .003), (-1.150, .012), (-1.110, BAR), (WHEEL[0] + .075, BAR), (WHEEL[0] + .085, .010)]
    around = 8
    rows = lambda pr, k: np.array([[V(x, math.cos(2 * math.pi * j / k) * r, math.sin(2 * math.pi * j / k) * r) for j in range(k + 1)] for x, r in pr])
    P = rows(prof, around)
    U = np.stack(np.broadcast_arrays(np.arange(around + 1) / around * .10, P[:, :1, 0] / TILE), -1)
    ins = smooth(1.0, .6, np.abs(P[..., 0]))
    p.grid(P, U, np.stack([1.0 - .55 * ins, 0 * ins, 0 * ins, 0 * ins + .5], -1), soft=False, flip=True)
    # the wheel: a slab off a trunk, bark round its rim
    x, t, R = WHEEL
    k = 22
    g = np.random.default_rng(4)
    w = 1 + .022 * np.sin(np.arange(k) * 2 * math.pi / k * 2 + 1) + .016 * np.sin(np.arange(k) * 2 * math.pi / k * 5) + g.uniform(-.010, .010, k)
    ring = lambda xx, r: np.array([V(xx, math.cos(2 * math.pi * (j % k) / k) * r * w[j % k], math.sin(2 * math.pi * (j % k) / k) * r * w[j % k]) for j in range(k + 1)])
    face = lambda ps: np.stack([.5 + ps[..., 2] / R * .455, .5 + ps[..., 1] / R * .455], -1)
    for s in (-1, 1):
        rim, inner, mid = ring(x + s * t, R - .012), ring(x + s * t * 1.0, R * .5), V(x + s * t, 0, 0)
        T, W = [], []
        for j in range(k):
            for tri in ([rim[j], rim[j + 1], inner[j + 1]], [rim[j], inner[j + 1], inner[j]], [inner[j], inner[j + 1], mid]):
                tri = np.array(tri)
                if np.cross(tri[1] - tri[0], tri[2] - tri[0])[0] * s < 0:
                    tri = tri[::-1]
                T.append(tri), W.append(face(tri))
        p.flat(T, W, np.ones((len(T), 3, 4)) * [1., 1., 0, 1.])
    B = np.stack([ring(x - t, R - .012), ring(x - t + .012, R), ring(x + t - .012, R), ring(x + t, R - .012)])
    U = np.stack(np.broadcast_arrays(np.arange(k + 1) / k * .8, np.array([0, .012, 2 * t - .012, 2 * t])[:, None] / TILE * 1.2), -1)
    p.grid(B, U, np.ones(B.shape[:2] + (4,)) * [.95, 0, 1., .7], soft=False)
    # its peg, a stub of a branch
    a = V(x + t - .01, R * .70, 0)
    k = 8
    prof = [(0, .021), (.055, .017), (.110, .017), (.135, .020), (.142, .012)]
    P = np.array([[a + V(d, math.cos(2 * math.pi * j / k) * r, math.sin(2 * math.pi * j / k) * r) for j in range(k + 1)] for d, r in prof])
    U = np.stack(np.broadcast_arrays(np.arange(k + 1) / k * .07 + .4, P[:, :1, 0] / TILE), -1)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [1.0, 0, 1., .7], soft=False, flip=True)
    c = a + V(.142, 0, 0)
    e = P[-1]
    T = np.array([[c, e[j], e[j + 1]] for j in range(k)])
    T = np.where((np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 0] < 0)[:, None, None], T[:, ::-1], T)
    p.flat(T, .5 + (T[..., [2, 1]] - c[[2, 1]]) * 8, np.ones((k, 3, 4)) * [1.05, 1., 0, 1.])
    return p


def stump(seed):
    """a piece of a trunk to put things on, and a flat iron dish on it"""
    p = Part()
    g = np.random.default_rng(seed)
    R, H, k = .195, .46, 14
    an = np.arange(k) * 2 * math.pi / k
    w = 1 + .035 * np.sin(2 * an + seed) + .025 * np.sin(5 * an + seed * 2) + g.uniform(-.015, .015, k)
    ring = lambda y, r, f=0.: np.array([[math.cos(an[j % k]) * r * (w[j % k] + f * max(0., math.sin(3 * an[j % k] + seed)) ** 2), y, math.sin(an[j % k]) * r * (w[j % k] + f * max(0., math.sin(3 * an[j % k] + seed)) ** 2)] for j in range(k + 1)])
    P = np.stack([ring(-.03, R * 1.10, .35), ring(.07, R * 1.02, .12), ring(H - .02, R), ring(H, R - .014)])
    U = np.stack(np.broadcast_arrays(np.arange(k + 1) / k * 1.0, P[:, :1, 1] / TILE), -1)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * np.array([[.55, 0, 1., .45], [.85, 0, 1., .7], [1., 0, 1., .9], [1., 0, 1., 1.]])[:, None], soft=False, flip=True)
    e = ring(H, R - .014)
    T = np.array([[[0, H, 0], e[j + 1], e[j]] for j in range(k)])
    p.flat(T, .5 + T[..., [0, 2]] / R * .455, np.ones((k, 3, 4)) * [.95, 1., 0, 1.])
    dish(p, H)
    return p


def dish(p, y, r=.168):
    around = 20
    prof = np.array([(.0001, .010), (r - .030, .010), (r - .006, .026), (r, .028), (r + .002, .023), (r - .024, 0.)]) + [0, y]
    lathe(p, prof, around, lambda P, L: np.ones(P.shape[:2] + (4,)) * [1.35, 0, 0, .8], u=2.6, soft=False, flip=True, wob=.008)


def plate():
    """keeps the meat together at its lower end: a round of iron, hammered. Z is the bar"""
    p = Part()
    prof = [(.0175, .008), (.085, .008), (.102, .003), (.104, -.002), (.092, -.006), (.0175, -.006)]
    lathe(p, prof, 20, lambda P, L: np.ones(P.shape[:2] + (4,)) * [1.25, 0, 0, .8], u=2.0, soft=False, flip=True, wob=.012)
    return p


if __name__ == '__main__':
    hearth().put(glb, 'Hearth', mat)
    turning().put(glb, 'Turning', mat)
    block = Part()                                                            # goes under the bar when something big hangs on it
    g = np.random.default_rng(7)
    stone(block, V(0, 0, 0), V(.092, .072, .118), g, 1.05)
    block.put(glb, 'Block', mat)
    for i, n in ((3, 'Stump_1'), (8, 'Stump_2')):
        stump(i).put(glb, n, mat)
    plate().put(glb, 'Plate', mat)
    glb.save(os.path.join(OUT, 'spit.glb'))

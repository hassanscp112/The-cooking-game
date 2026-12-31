"""The washer's house from the inner wall face inwards: everybody's hoods are washed, dyed, wrung, hung up and folded in here. Metres in the house's own
frame: zero on the floor in the middle, +z out of the front door, +x to the right for somebody who looks at the front from the road.
Water wheel (outside, on the -x side) -> its axle turns the slatted drum in the tub -> the wringer -> the lines under the roof -> the folding table ->
the pigeonholes, where each hood waits for its owner. The big hood under the ridge belongs to nobody anybody has seen.
python room_washer.py [--quick]      -> game/village/washer/inside.glb and .json      pip install embreex meshoptimizer==0.2.30a0 trimesh fast_simplification"""
import json
import math
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import washer_tiles
MINE = __name__ == '__main__' or bool(os.environ.get('WASHER'))
if MINE:
    import tiles as _shared
    sys.modules['tiles'] = washer_tiles                         # this house has a pile of its own, the kit asks for `tiles`
import hand
import light
from hand import SOFT, TAU, UP, Bag, Noise, fine, place, step, unit, v3
from light import Door, Lamp
from parts import bundle, lantern, stones, wall

if MINE:                                                        # nobody else gets the washer's tiles by reading this file
    sys.modules['tiles'] = _shared
    light.MEAN = np.load(os.path.join(HERE, 'washer_mean.npy'))
N_ = washer_tiles.NAMES.index
OUT = os.path.join(HERE, '..', '..', 'game', 'village', 'washer')
W, D, H, RIDGE = 4.4, 3.4, 2.8, 5.7                             # half its width, half its depth, how high the walls and the ridge are, inside
# what the outside has to leave open: (from x, to x, low, high)
FRONT_DOOR, WINDOW, BACK_DOOR = (1.45, 2.95, 0., 2.35), (-3.5, -.8, .95, 2.05), (.95, 2.45, 0., 2.35)
AXLE = (1.10, 1.75)                                             # height and z of the axle that comes in through the wall at -x
SPOUT = (1.72, 1.18)                                            # and of the wooden spout
CHIMNEY = (-3.98, -2.98)
VENT = (.42, -1.75, -.35)                                       # the opening in the ridge: half its width, from z, to z
roof = lambda x: H + (RIDGE - H) * (1 - np.abs(x) / W)
DRUM = v3(-3.32, AXLE[0], AXLE[1])
POT = v3(-3.12, 0, -2.12)
VATS = ((-1.28, 'red'), (-.38, 'indigo'), (.50, 'ochre'))
BIG = (-.35, 1.15)


# ============================================================ cloth
# [down, half as wide, half as thick, to the side]. The tip always flops over, and none of them is white
DOWN = [(0., .255, .025, 0), (.12, .24, .05, 0), (.24, .205, .085, 0), (.37, .195, .13, 0), (.50, .17, .12, .02), (.61, .115, .08, .07), (.67, .06, .045, .15), (.655, .035, .028, .215), (.60, .010, .010, .25)]
ONPEG = [(.17, .010, .010, .25), (.115, .035, .028, .215), (.05, .07, .045, .13), (.05, .115, .07, .05), (.13, .16, .11, .015), (.28, .19, .14, 0), (.42, .17, .12, 0), (.52, .15, .09, 0), (.60, .19, .09, 0), (.79, .245, .06, 0)]


def smooth(rows, n):
    q = np.asarray(rows, float)
    t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q[:, [0, 3]], axis=0), axis=1) + .02)])
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(t, q)(np.linspace(0, t[-1], n))


def hood(b, m, along, out, s=1., dye='red', up=False, seed=0, cols=7, rows=9, inner='coal', trim=None, lean=0.):
    """somebody's hood. m: where it hangs, along: to the right when one looks at its face, out: where the face hole looks.
    up: from a peg by its tip, else head down by its shoulders, as it dries best"""
    r = np.random.default_rng(seed)
    f, o = unit(along), unit(out)
    q = smooth(ONPEG if up else DOWN, rows)
    x = np.linspace(-1, 1, cols)
    m = np.asarray(m, float)
    k1, k2 = r.uniform(7, 10), r.uniform(0, 6)
    t = np.linspace(0, 1, rows)
    hem = step(.62, 1., t) if up else step(.38, 0., t)          # the shoulders fall in folds
    cy, ax, ay = (.315, .100, .130) if up else (.40, .098, .135)
    g = b.group()

    def at(X, Y, Z):
        return m + (np.asarray(X)[..., None] * f + np.asarray(Z)[..., None] * o - np.asarray(Y)[..., None] * UP) * s
    X = q[:, 1:2] * x[None] + q[:, 3:4]
    Y = np.repeat(q[:, :1], cols, 1)
    if up:
        Y = Y + hem[:, None] * .035 * np.sin(x * k1 * .8 + k2)[None]
    else:                                                       # two pegs hold it, between them it sags
        Y = Y + hem[:, None] * .022 * (np.cos(x * math.pi * 1.25) * .5 + .5)[None] * (1 - t[:, None])
    fold = hem[:, None] * .028 * np.sin(x * k1 + k2)[None]
    T = q[:, 2:3] * (1 - x[None] ** 2) ** .75 + .004 * (1 - x[None] ** 8)      # at the seams front and back are one
    Z = lambda sg: sg * T + fold + lean * Y
    U = np.stack([X * s, Y * s], -1) + r.random(2) * 2
    # the hole for the face: the net of the front is drawn to its edge and the middle left out
    e = np.hypot(X / ax, (Y - cy) / ay)
    body = np.abs(q[:, 3:4]) < .06
    pull = np.where((e < 1.45) & (e > 1e-3) & body, np.where(e > .72, 1. / np.maximum(e, 1e-3), 1), 1)
    XF, YF = X * pull, cy + (Y - cy) * pull
    ef = np.hypot(XF / ax, (YF - cy) / ay)
    mid = lambda a: (a[:-1, :-1] + a[1:, :-1] + a[:-1, 1:] + a[1:, 1:]) / 4
    gone = (np.hypot(mid(XF) / ax, (mid(YF) - cy) / ay) < .86) & (mid(np.repeat(body, cols, 1).astype(float)) > .9)
    bulge = .020 * np.exp(-((ef - 1.05) / .35) ** 2) * body
    P = at(XF, YF, Z(1) + bulge)
    flip = np.cross(f, -UP) @ o > 0
    it = iter(gone.reshape(-1))
    b.grid(P, U, dye, g, flip=not flip, hole=lambda _: next(it))
    b.grid(at(X, Y, Z(-1)), U, dye, g, flip=flip)
    # what one sees in there: the back from inside, in the dark
    row = [i for i in range(rows) if body[i, 0] and .10 < q[i, 0] < .62]
    lo, hi = min(row), max(row) + 1
    b.grid(at(X, Y, Z(-1) + .012)[lo:hi], U[lo:hi], inner, g, flip=not flip)
    # a rolled seam round the hole
    a = np.linspace(0, TAU, 11)[:-1]
    ex, ey = np.cos(a) * ax, cy + np.sin(a) * ay
    zz = np.interp(ey, *(lambda i: (q[i, 0], q[i, 2]))(np.array(row)))
    ww = np.interp(ey, *(lambda i: (q[i, 0], q[i, 1]))(np.array(row)))
    ez = zz * (1 - np.clip(ex / ww, -1, 1) ** 2) ** .75 + .020 + lean * ey
    b.ring(at(ex, ey, ez), .018 * s, 4, trim or dye)
    low = q[np.argmax(q[:, 0])]
    return at(low[3], low[0], 0.) if not up else m


def pegs(b, m, along, half, y=.0):
    """two split wooden pegs over the line"""
    for k in (-1, 1):
        p = np.asarray(m, float) + unit(along) * half * k
        b.plank(p - UP * .045, p + UP * .035, .022, .030, unit(np.cross(along, UP)), 'grey', wob=.2)


def cloth(b, m, along, out, w, h, tile, seed=0, cols=9, rows=8, second=None):
    """a sheet or a towel over the line, its lower edge not even, seen from both sides"""
    r = np.random.default_rng(seed)
    f, o = unit(along), unit(out)
    x, t = np.meshgrid(np.linspace(-1, 1, cols), np.linspace(0, 1, rows))
    k, a = r.uniform(5, 8), r.uniform(0, 6)
    z = (.045 * np.sin(x * k + a) + .02 * np.sin(x * k * 2.1 + a * 2)) * step(0, .6, t)
    sag = .035 * (np.cos(x * math.pi * 2) * -.5 + .5) * (1 - t)
    y = t * h * (1 + r.uniform(-.03, .03) * x) + sag + .02 * np.sin(x * 4 + a) * t
    P = np.asarray(m, float) + (x * w / 2 * (1 - .03 * t))[..., None] * f - y[..., None] * UP + z[..., None] * o
    U = np.stack([x * w / 2, y], -1) + r.random(2) * 2
    g, g2 = b.group(), b.group()
    flip = np.cross(f, -UP) @ o > 0
    cut = [(0, rows, tile)] if not second else [(0, rows - 2, tile), (rows - 3, rows - 1, second), (rows - 2, rows, tile)]      # a stripe woven in near its edge
    for i, j, what in cut:
        b.grid(P[i:j], U[i:j], what, g, flip=not flip), b.grid(P[i:j] - o * .006, U[i:j], what, g2, flip=flip)


def mitten(b, m, along, out, s, tile):
    f, o = unit(along), unit(out)
    m = np.asarray(m, float)
    for path, rad, fl in (([(0, 0), (0, .05), (0, .14), (.003, .20), (.004, .235)], [.040, .036, .058, .052, .016], .45), ([(.035, .10), (.075, .135), (.088, .175)], [.020, .024, .010], .6)):
        b.tube([m + (f * x - UP * y) * s for x, y in path], np.array(rad) * s, 7, tile, flat=fl, up=o)


def folded(b, at, w, d, many, tiles, turn=0., seed=0):
    """a pile of folded cloth: each one thick in the middle and thin at its open sides, sagging into the one below, no two quite over each other"""
    r = np.random.default_rng(seed)
    y = 0.
    for k in range(many):
        t = r.uniform(.045, .085)
        q = Bag(int(r.integers(1e9)))
        tile = tiles[k % len(tiles)]
        ww, dd = w * r.uniform(.80, 1.), d * r.uniform(.84, 1.)
        a = np.linspace(-math.pi * .5, math.pi * .5, 5)
        prof = np.array([(-dd / 2, -.5), *((dd / 2 - .02 + math.cos(v) * .02, math.sin(v) * .5) for v in a), (0, .62), (-dd / 2, .45)])
        xs = np.array([-.5, -.40, 0., .42, .5]) * ww
        fat = np.array([.52, .92, 1., .90, .48]) * t
        lean = r.uniform(-.025, .025)
        P = np.array([[(x + .012 * math.sin(z * 14 + k), y_ * f + x * lean + (.06 - .12 * abs(x / ww)) * t * (y_ > 0), z + .014 * math.sin(x * 8 + k * 2)) for x, f in zip(xs, fat)] for z, y_ in prof])
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof * [1, t], axis=0), axis=1))])
        q.grid(P, np.stack(np.meshgrid(xs, -L), -1), tile, q.group())
        for j, fl in ((0, False), (4, True)):
            i = np.array([(0, m, m + 1) for m in range(1, len(prof) - 1)])
            q.tris(P[:, j][i[:, ::-1] if fl else i], (prof * [1, t])[i[:, ::-1] if fl else i], tile)
        b.take(q, place(np.asarray(at, float) + UP * (y + t / 2), turn + r.uniform(-.13, .13)))
        y += t * .92
    return y


def peeping(b, at, w, h, d, tile, seed=0):
    """a hood pushed into its pigeonhole: a soft roll whose face hole looks out along +z. at: the middle of its front, on the board"""
    r = np.random.default_rng(seed)
    q = Bag(int(r.integers(1e9)))
    c = v3(r.uniform(-.02, .02), h * .50, 0)
    hx, hy = w * .27, h * .30
    a = np.linspace(0, TAU, 10)
    lump = 1 + .07 * np.sin(a * 3 + r.uniform(0, 6))
    lump[-1] = lump[0]
    ring = lambda kx, ky, z, g=1.: np.stack([c[0] + np.cos(a) * kx * g * lump, np.maximum(c[1] + np.sin(a) * ky * g * lump, .004), np.full(10, z)], -1)
    P = np.array([ring(w * .47, h * .46, -d), ring(w * .50, h * .50, -d * .35), ring(w * .45, h * .46, -.03), ring(hx * 1.25, hy * 1.25, .012), ring(hx * 1.02, hy * 1.02, -.004)])
    U = np.stack(np.meshgrid(a / TAU * 1.2, [0, d * .6, d, d + .08, d + .14]), -1) + r.random(2)
    q.grid(P, U, tile, q.group())
    I = np.array([ring(hx * 1.02, hy * 1.02, -.004), ring(hx * .95, hy * .95, -d * .55)])
    q.grid(I, np.stack(np.meshgrid(a, [0, .2]), -1), 'coal', q.group())
    i = np.array([(0, j, j + 1) for j in range(1, 8)])
    q.tris(I[1][i], I[1][i][..., :2], 'coal')
    # its tip hangs over the edge
    if r.random() < .6:
        s = r.choice([-1, 1])
        p = q.bend([c + v3(s * w * .20, h * .40, -.05), c + v3(s * w * .30, h * .30, .035), c + v3(s * w * .33, -h * .10, .055), c + v3(s * w * .30, -h * .42, .045)], 2)
        q.tube(p, np.interp(np.linspace(0, 1, len(p)), [0, .4, 1], [.05, .034, .008]) * min(1, w / .4), 5, tile, flat=.7)
    b.take(q, place(at, r.uniform(-.06, .06)))


def skein(b, C, at, long, tile, wet, seed=0):
    """wool to be dyed, laid over the pole in a loop; its lower half has been in the vat already"""
    r = np.random.default_rng(seed)
    at = np.asarray(at, float)
    for k in range(3):
        dx = (k - 1.) * .040 + r.uniform(-.006, .006)
        l = long * r.uniform(.92, 1.05)
        t = np.linspace(0, TAU, 10)[:-1]
        z = np.sin(t) * (.045 + .020 * np.cos(t))
        y = -l / 2 + np.cos(t) * l / 2
        pts = np.stack([np.full(9, dx) + .012 * np.sin(t * 2 + k), y + .035, z], -1) + at
        hi = pts[:, 1] > at[1] - l * .42
        C.ring(pts, .026, 4, tile)
        C.wets.append((at[1] - long * .45, wet, C.s[-1][0]))


# ============================================================ the house
class Wash(Bag):
    def __init__(self):
        super().__init__(77)
        self.w, self.d, self.lamps, self.doors = W, D, [], []
        self.cloths = []                                        # (bag, which way it swings, how high its line is)
        self.water, self.wheel, self.lumps = Bag(6), Bag(7), []
        self.kinds = []                                         # of every piece of water: 0 foam in the tub, 1 dye, 2 boiling, 3 running, 4 falling

    def hang(self, out, top):
        c = Bag(100 + len(self.cloths))
        c.wets = []
        self.cloths.append((c, unit(v3(*out)), float(top)))
        return c

    def wet(self, kind, fn):
        n = len(self.water.p)
        fn(self.water)
        self.kinds += [kind] * (len(self.water.p) - n)


def shell(b, r):
    b.quads([[v3(-W - .06, -.075, D + .06), v3(W + .06, -.075, D + .06), v3(W + .06, -.075, -D - .06), v3(-W - .06, -.075, -D - .06)]], [[(0, 0), (8.9, 0), (8.9, 6.9), (0, 6.9)]], 'mud')      # what one sees between the stones
    flip = lambda q: (W - q[1], W - q[0], q[2], q[3])
    back = lambda q: (W + q[0], W + q[1], q[2], q[3])
    end = lambda s: float(roof(s - W))
    wall(b, (-W, 0, -D), (1, 0, 0), 2 * W, H, 'plaster', [back(BACK_DOOR)], bulge=.02, top=end, seed=1)
    wall(b, (W, 0, -D), (0, 0, 1), 2 * D, H, 'plaster', bulge=.03, seed=2)
    wall(b, (-W, 0, D), (0, 0, -1), 2 * D, H, 'plaster', bulge=.03, seed=3)
    wall(b, (W, 0, D), (-1, 0, 0), 2 * W, H, 'plaster', [flip(FRONT_DOOR), flip(WINDOW)], bulge=.02, top=end, seed=4)
    # the lower part is field stone, as high as water splashes, and a hand's width further in
    t = .07

    def dado(o, dx, w, gaps):
        dx = unit(dx)
        n = np.cross(dx, UP)
        ends = sorted(gaps)
        s = 0.
        for g0, g1 in ends + [(w, w)]:
            if g0 - s > .05:
                L = g0 - s
                k = max(2, int(L / .42) + 1)
                x = np.linspace(s, g0, k)
                hi = .92 + .03 * SOFT(np.stack([x * 1.7, x * 0 + o[0], x * 0 + o[2]], -1), .5)
                rows = [(-.05, 1.05), (.30, 1.0), (.62, 1.), (None, 1.), (None, .0)]
                P = np.array([[np.asarray(o, float) + dx * xx + n * (t * f + (.022 * float(SOFT(v3(xx * 2, (y or .9) * 3, o[0] + o[2]), .6)) if f else -.03)) + UP * (h if y is None else y) for xx, h in zip(x, hi)] for y, f in rows])
                b.grid(P, np.stack(np.meshgrid(x, [.05, -.3, -.62, -.92, -1.0]), -1) + [o[0], 0], 'fieldstone', 0)
                for xx, h, side in ((s, hi[0], 0), (g0, hi[-1], 1)):
                    if .05 < xx < w - .05:
                        q = np.array([np.asarray(o, float) + dx * xx + n * z + UP * y for z, y in ((-.03, -.05), (t * 1.05, -.05), (t, h), (-.03, h))])
                        b.quads([q], [[(0, 0), (.1, 0), (.1, -h), (0, -h)]], 'fieldstone', flip=bool(side == 0))
            s = g1
    dado((-W, 0, -D), (1, 0, 0), 2 * W, [(W + BACK_DOOR[0], W + BACK_DOOR[1])])
    dado((W, 0, -D), (0, 0, 1), 2 * D, [])
    dado((-W, 0, D), (0, 0, -1), 2 * D, [])
    dado((W, 0, D), (-1, 0, 0), 2 * W, [(W - FRONT_DOOR[1], W - FRONT_DOOR[0])])
    b.soil(lambda p, f, t: ((.85 * step(.30, .0, p[:, 1] + .12 * SOFT(p, .4)) * (np.abs(f[:, 1]) < .5)), .75 * step(.1, .75, SOFT(p, .7) + .25 * (p[:, 0] < -3.)) * step(1.5, .4, p[:, 1])), 'mud', 'moss')
    # thresholds and the sill
    for q, z, s in ((FRONT_DOOR, D, 1), (BACK_DOOR, -D, -1)):
        b.slab([(q[0] - .02, z - s * .12), (q[1] + .02, z - s * .12), (q[1] + .02, z + s * .40), (q[0] - .02, z + s * .40)], -.1, .012, 'slab', bev=.02, dip=.012)
        for x in (q[0] - .055, q[1] + .055):
            b.plank((x, -.02, z - s * .015), (x, q[3] + .02, z - s * .015), .13, .10, (0, 0, 1), 'dark', 3, .015, wob=.12)
        b.plank((q[0] - .20, q[3] + .08, z - s * .02), (q[1] + .20, q[3] + .08, z - s * .02), .18, .13, (0, 0, 1), 'dark', 3, .02, .012, wob=.12)
    q = WINDOW
    b.plank((q[0] - .12, q[2] - .02, D - .08), (q[1] + .12, q[2] - .02, D - .08), .30, .06, UP, 'warm', 3, .012, wob=.06)
    for x in (q[0] - .05, q[1] + .05):
        b.plank((x, q[2] + .01, D - .015), (x, q[3] + .02, D - .015), .11, .09, (0, 0, 1), 'dark', 2, .015, wob=.12)
    b.plank((q[0] - .18, q[3] + .07, D - .02), (q[1] + .18, q[3] + .07, D - .02), .16, .12, (0, 0, 1), 'dark', 3, .02, .012, wob=.12)
    # the floor: wet field stones, and a runnel through it that takes away what drips
    X0, X1 = -2.00, -1.76
    stones(b, -W, X0, -D, D, .78, 'flag', 3, .030, 0., .10, .014, rows=False, uneven=.006, keep=lambda m: math.hypot(m[0] - POT[0], m[1] - POT[2]) > .75)
    stones(b, X1, W, -D, D, .88, 'flag', 5, .030, 0., .10, .014, rows=False, uneven=.006)
    z = np.linspace(D, -D - .02, 12)
    for x, s in ((X0, 1), (X1, -1)):
        P = np.array([[(x + s * .012 * math.sin(k * 2.3), y, zz) for k, zz in enumerate(z)] for y in (-.10, .004)])
        b.grid(P, np.stack(np.meshgrid(z, [0, -.1]), -1), 'slab', 0, flip=s < 0)
    b.wet(3, lambda w: w.grid(np.array([[(x, -.052, zz) for zz in z[::-1]] for x in (X0 - .01, X1 + .01)]), np.stack(np.meshgrid(z[::-1], [0, .24]), -1), 'flag', w.group(), flip=False))


def roof_in(b, r):
    n = 8
    vx = VENT[0]
    hv = float(roof(vx))
    for s in (-1, 1):
        zs = np.unique(np.concatenate([np.linspace(-D - .05, D + .05, 12), [VENT[1], VENT[2]]]))
        ts = np.concatenate([[-.03], np.linspace(0, 1 - vx / W, 6), [1.]])
        Z, T = np.meshgrid(zs, ts)
        P = np.stack([s * W * (1 - T), H + (RIDGE - H) * T, Z], -1)
        P[..., 1] += (.05 * SOFT(P, .5) + .02) * (T < .85)
        b.grid(P, np.stack([Z, -T * 5.2], -1), 'straw', b.group(), flip=s < 0, hole=lambda m: abs(m[0]) < vx - .01 and VENT[1] < m[2] < VENT[2])
    at_ = [-D + .28 + (2 * D - .56) * i / (n - 1) for i in range(n)]
    for z in at_:
        for s in (-1, 1):
            inn = VENT[1] - .05 < z < VENT[2] + .05
            x1 = vx + .03 if inn else .02
            b.plank((s * (W + .02), H - .03, z + r.uniform(-.03, .03)), (s * x1, float(roof(x1)) - .08, z + r.uniform(-.02, .02)), .11, .14, unit((s * (RIDGE - H), W, 0)), 'dark', 4, 0, -.03, .16)
    for x in (-W + .07, W - .07):
        b.plank((x, H - .03, -D), (x, H - .03, D), .15, .14, UP, 'dark', 4, .02, 0, .14)
    # the steam hole: a frame, and above it the day, under a little roof of its own
    up = .42
    for s in (-1, 1):
        b.plank((s * vx, hv - .02, VENT[1] - .06), (s * vx, hv - .02, VENT[2] + .06), .10, .14, UP, 'dark', 2, .01)
        q = [(s * vx, hv, VENT[2]), (s * vx, hv, VENT[1]), (s * vx, hv + .10, VENT[1]), (s * vx, hv + .10, VENT[2])]
        b.quads([q], [[(0, 0), (1.4, 0), (1.4, .1), (0, .1)]], 'dark', flip=s > 0)
        q = [(s * vx, hv + .10, VENT[2]), (s * vx, hv + .10, VENT[1]), (s * vx, hv + up, VENT[1]), (s * vx, hv + up, VENT[2])]
        b.quads([q], [[(0, 0), (1.4, 0), (1.4, .3), (0, .3)]], 'glow', flip=s > 0)              # the sky there
        b.quads([[(s * (vx + .05), hv + up - .02, VENT[2]), (s * (vx + .05), hv + up - .02, VENT[1]), (0, hv + up + .38, VENT[1]), (0, hv + up + .38, VENT[2])]], [[(0, 0), (1.4, 0), (1.4, .5), (0, .5)]], 'straw', flip=s > 0)
        for k in range(4):
            z = VENT[1] + (VENT[2] - VENT[1]) * (k + .5) / 4
            b.plank((s * (vx - .01), hv + .06, z), (s * (vx - .01), hv + up, z), .06, .05, (1, 0, 0), 'dark')
    for z, f in ((VENT[1], False), (VENT[2], True)):
        q = np.array([(-vx, hv - .02, z), (vx, hv - .02, z), (vx, hv + up, z), (0, hv + up + .38, z), (-vx, hv + up, z)])
        i = np.array([(0, 1, 2), (0, 2, 4), (4, 2, 3)])
        b.tris(q[i[:, ::-1] if f else i], q[i[:, ::-1] if f else i][..., :2], 'wood')
    b.doors.append(Door((0, hv + .30, (VENT[1] + VENT[2]) / 2), (vx, 0, 0), (0, 0, (VENT[2] - VENT[1]) / 2), (0, -1, 0), 3.4))
    for q, z, s in ((FRONT_DOOR, D + .02, -1), (WINDOW, D + .02, -1), (BACK_DOOR, -D - .02, 1)):
        b.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, z), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, s), 2.5))
    return at_


def washing_drum(b, r):
    """a half round tub, and in it a drum of slats that the wheel outside turns. The hoods in it are lifted, fall, and are lifted again"""
    c = DRUM
    L = 1.62
    R = .80
    x0 = c[0] - L / 2
    ax = v3(1, 0, 0)
    hp = math.pi
    b.lathe([(.001, 0), (R, 0), (R + .012, L * .5), (R, L), (.001, L)], 11, (x0, c[1] - .06, c[2]), 'wood', 0, -hp / 2, smooth=False, axis=ax, arc=hp)
    b.lathe([(.001, L - .05), (R - .05, L - .05), (R - .05, .05), (.001, .05)], 11, (x0, c[1] - .06, c[2]), 'grey', 0, -hp / 2, smooth=False, axis=ax, arc=hp)
    for x in (.18, L - .18):
        b.lathe([(R + .004, x - .025), (R + .018, x - .022), (R + .018, x + .022), (R + .004, x + .025)], 11, (x0, c[1] - .06, c[2]), 'iron', 0, -hp / 2, axis=ax, arc=hp)
    y = c[1] - .06
    for s in (-1, 1):
        b.plank((x0 - .02, y, c[2] + s * (R - .02)), (x0 + L + .02, y, c[2] + s * (R - .02)), .09, .05, UP, 'warm', 3, .012, wob=.08)
        b.plank((x0 + (L if s > 0 else 0) - s * .025, y, c[2] - R + .02), (x0 + (L if s > 0 else 0) - s * .025, y, c[2] + R - .02), .06, .05, UP, 'warm', 2, .01, wob=.08)
        # it lies in two cradles of thick wood
        x = c[0] + s * .52
        b.plank((x, .13, c[2] - .62), (x, .13, c[2] + .62), .20, .26, UP, 'dark', 3, .02, wob=.08)
        for k in (-1, 1):
            b.plank((x, .05, c[2] + k * .66), (x, .62, c[2] + k * .74), .18, .13, (0, 0, 1), 'dark', 2, .02, wob=.1)
    b.stop((c[0], .47, c[2]), (L / 2 + .02, .50, R + .01))
    # the post that carries the axle, on this side of the tub; on the other it goes into the wall
    xp = x0 + L + .13
    b.plank((xp, -.02, c[2]), (xp, c[1] + .16, c[2]), .20, .14, (1, 0, 0), 'dark', 3, .02, wob=.1)
    b.stop((xp, .6, c[2]), (.07, .62, .10))
    b.lathe([(.085, 0), (.10, .02), (.10, .06), (.085, .08), (.001, .08)], 9, (xp + .06, c[1], c[2]), 'iron', 0, 0, axis=ax)
    b.lathe([(.24, 0), (.25, .03), (.23, .07), (.10, .075)], 10, (-W - .01, c[1], c[2]), 'slab', .05, .4, smooth=False, axis=ax)
    # the drum itself is a thing of its own, round (0, 0, 0), it turns round x
    q = b.wheel
    rd, l = .66, L - .20
    q.tube([(-W - c[0] - .02, 0, 0), (xp - c[0] - .05, 0, 0)], .055, 8, 'dark', wob=.05)
    for s in (-1, 1):
        x = s * (l / 2)
        q.lathe([(.001, -.022), (rd - .03, -.022), (rd, -.018), (rd, .018), (rd - .03, .022), (.001, .022)], 14, (x, 0, 0), 'warm', .004, 0, smooth=False, axis=ax)
        q.lathe([(rd, -.026), (rd + .010, -.024), (rd + .010, .024), (rd, .026)], 14, (x, 0, 0), 'iron', 0, 0, axis=ax)
        q.lathe([(.12, .022), (.12, .045), (.001, .047)] if s > 0 else [(.001, -.047), (.12, -.045), (.12, -.022)], 9, (x, 0, 0), 'iron', 0, 0, axis=ax)
        for k in range(7):                                      # holes, so that the water runs through
            a = TAU * k / 7 + .3
            q.lathe([(.05, .001), (.001, .001)] if s > 0 else [(.001, -.001), (.05, -.001)], 7, (x + s * .0235, -math.cos(a) * .40, math.sin(a) * .40), 'coal', 0, 0, axis=ax)
    many = 11
    for k in range(many):
        a = TAU * k / many
        o = v3(0, math.cos(a), math.sin(a))
        q.plank(o * (rd - .035) - ax * (l / 2 - .02), o * (rd - .035) + ax * (l / 2 - .02), .150, .030, o, 'grey', 1, 0, wob=.08)
    dy = ('red', 'ochre', 'indigo', 'sage', 'mauve')
    for k, tile in enumerate(dy):
        u = Bag(60 + k)
        no = Noise(300 + k, 16)
        u.lathe([(.001, -.09), (.13, -.075), (.20, -.02), (.19, .04), (.10, .085), (.001, .095)], 9, (0, 0, 0), tile, 0, 0, (1.15, .9), shape=lambda A, h: 1 + .55 * no(np.stack([np.cos(A), h * 9, np.sin(A)], -1), .8))
        p = u.bend([(.10, .03, .02), (.21, .03, .05), (.27, -.02, .02), (.29, -.08, .03)], 3)
        u.tube(p, np.linspace(.060, .012, len(p)), 6, tile, wob=.1)
        b.lumps.append((u, c + v3((-.50, -.24, .02, .27, .50)[k], -.40, (.08, -.14, .12, -.05, .15)[k])))
    wy = c[1] - .22
    half = math.sqrt((R - .05) ** 2 - (.16) ** 2)
    g = np.linspace(-1, 1, 9)
    X, Z = np.meshgrid(np.linspace(-L / 2 + .05, L / 2 - .05, 13), g * half)
    P = np.stack([X + c[0], X * 0 + wy, -Z + c[2]], -1)
    b.wet(0, lambda w: w.grid(P, np.stack([P[..., 0], P[..., 2]], -1), 'foam', w.group()))
    b.mark('tub', (c[0], wy, c[2]))
    # the spout: the wheel's gutter ends in here
    sy, sz = SPOUT
    b.plank((-W - .05, sy - .055, sz), (-W + .47, sy - .085, sz), .16, .025, UP, 'grey', wob=.08)
    for s in (-1, 1):
        b.plank((-W - .05, sy - .01, sz + s * .075), (-W + .46, sy - .04, sz + s * .075), .10, .022, (0, 0, 1), 'grey', wob=.08)
    b.lathe([(.18, 0), (.19, .02), (.17, .05), (.09, .055)], 9, (-W - .01, sy - .02, sz), 'slab', .06, .2, smooth=False, axis=ax)
    xe = -W + .47
    b.wet(3, lambda w: w.grid(np.array([[(-W, sy - .02, sz + z), (xe, sy - .045, sz + z)] for z in (.066, -.066)]), np.array([[(0, z), (.5, z)] for z in (0, .13)]), 'flag', 0))

    def fall(w):
        t = np.linspace(0, 1, 7)
        x = xe + .16 * t ** .5 * 1.0
        yy = sy - .045 + (wy - sy + .045) * t ** 1.6
        for a in (0., .9):
            wd = .060 * (1 - .45 * t)
            P = np.array([[(x[i] + k * wd[i] * math.sin(a), yy[i], sz + k * wd[i] * math.cos(a)) for k in (-1, 0, 1)] for i in range(6, -1, -1)])
            U = np.array([[(k * .06, -t[i] * .8) for k in (-1, 0, 1)] for i in range(6, -1, -1)])
            w.grid(P, U, 'foam', 0), w.grid(P, U, 'foam', 0, flip=True)
    b.wet(4, fall)
    b.mark('fall', (xe + .15, wy, sz))


def boiler(b, r):
    """the copper boiler on its round hearth, and the chimney in the corner"""
    c = POT
    A = -math.pi / 4                                            # where its fire mouth looks: into the room
    hw = .36
    hy = .86
    b.lathe([(1.02, -.05), (1.0, .3), (.99, .62), (1.0, hy - .04), (.96, hy), (.80, hy + .01)], 17, c, 'fieldstone', .02, A + hw, smooth=False, arc=TAU - 2 * hw)
    b.lathe([(1.0, .56), (1.01, hy - .04), (.96, hy), (.80, hy + .01)], 3, c, 'fieldstone', .0, A - hw, smooth=False, arc=2 * hw)
    b.lathe([(.66, .60), (.64, .3), (.64, 0.)], 14, c, 'soot', .02, A + hw * 1.3, smooth=False, inside=False, arc=TAU - 2.6 * hw)
    f = v3(math.cos(A), 0, -math.sin(A))
    s = v3(-f[2], 0, f[0])
    for k in (-1, 1):                                           # two standing stones and a lintel
        p = c + s * k * .365
        b.plank(p + f * .62 - UP * .03, p + f * .62 + UP * .58, .10, .0 + .10, s, 'soot', 1, .01)
        q = [p + f * .60, p + f * 1.03, p + f * 1.03 + UP * .6, p + f * .60 + UP * .6]
        b.quads([[v - s * k * .02 for v in q]], [[(0, 0), (.4, 0), (.4, -.6), (0, -.6)]], 'soot', flip=k > 0)
        b.plank(p + f * 1.01 - UP * .03, p + f * 1.01 + UP * .60, .15, .13, f, 'slab', 2, .02, wob=.16)
    b.plank(c + s * -.52 + f * 1.01 + UP * .66, c + s * .52 + f * 1.01 + UP * .66, .19, .15, f, 'slab', 3, .025, .015, wob=.12)
    b.quads([[c + s * -.36 + f * .55 + UP * .57, c + s * .36 + f * .55 + UP * .57, c + s * .36 + f * 1.0 + UP * .57, c + s * -.36 + f * 1.0 + UP * .57]], [[(0, 0), (.7, 0), (.7, .4), (0, .4)]], 'soot', flip=False)
    b.quads([[c + s * -.36 + f * .55 + UP * .57, c + s * .36 + f * .55 + UP * .57, c + s * .36 + f * 1.0 + UP * .57, c + s * -.36 + f * 1.0 + UP * .57]], [[(0, 0), (.7, 0), (.7, .4), (0, .4)]], 'soot', flip=True)
    b.slab([tuple((c + s * a + f * g)[[0, 2]]) for a, g in ((-.42, .95), (.42, .95), (.50, 1.38), (-.46, 1.42))], -.05, .035, 'slab', bev=.02)
    b.quads([[c + s * -.6 + f * -.6 + UP * .02, c + s * .6 + f * -.6 + UP * .02, c + s * .6 + f * 1. + UP * .02, c + s * -.6 + f * 1. + UP * .02]], [[(0, 0), (1.2, 0), (1.2, 1.6), (0, 1.6)]], 'coal')
    e = c + f * .42
    b.heap(e + UP * .02, .34, .34, .12, 'coal', 2, 12, 4, .05)
    b.mark('embers', e + UP * .13)
    for k, (a, l) in enumerate(((.5, .62), (-.35, .66), (1.5, .5), (2.6, .55))):
        d = v3(math.cos(a + A), 0, -math.sin(a + A))
        m = e + UP * (.15 + .03 * k)
        b.tube([m - d * l * .42 + UP * .03, m, m + d * l * .5 + UP * .015], [.045, .05, .042], 6, 'coal' if k % 2 else 'bark', wob=.1)
    b.lamps.append(Lamp(e + UP * .30, 1.5, .12, 'ember', .12))
    # copper: beaten, black below, green nowhere because it is scoured each week
    ch = .72
    prof = [(.30, -.16), (.62, -.08), (.77, .03), (.81, .12), (.84, .32), (.82, .52), (.80, ch - .06), (.86, ch - .02), (.90, ch), (.90, ch + .025), (.85, ch + .02), (.775, ch - .07), (.80, .35), (.80, .30)]
    b.lathe(prof, 20, c + UP * hy, 'copper', .004, 0.)
    b.soil(lambda p, f, t: (1.3 * step(hy + .42, hy + .02, p[:, 1] + .22 * SOFT(p, .2)) * (t == N_('copper')), None), 'soot')
    for k in range(3):                                          # riveted ears
        a = A + TAU / 3 * k + .9
        o = v3(math.cos(a), 0, -math.sin(a))
        t = v3(-o[2], 0, o[0])
        y = hy + ch - .16
        b.tube(b.bend([c + o * .83 - t * .13 + UP * y, c + o * .93 - t * .10 + UP * (y + .02), c + o * .96 + UP * (y + .02), c + o * .93 + t * .10 + UP * (y + .02), c + o * .83 + t * .13 + UP * y], 2), .017, 5, 'iron')
    y = hy + ch - .13
    b.wet(2, lambda w: w.heap(c + UP * y, .79, .79, .0, 'flag', 1, 20, 6, .0))
    b.mark('boil', c + UP * y)
    b.stop((c[0], hy / 2, c[2]), (.90, hy / 2, .72)), b.stop((c[0], hy / 2, c[2]), (.72, hy / 2, .90)), b.drum((c[0], hy + ch / 2, c[2]), .88, ch / 2)
    # three hoods are in it, swollen with air
    for k, (x, z, t, q) in enumerate(((-.30, .22, 'red', 1.), (.28, -.18, 'indigo', 1.1), (.16, .40, 'ochre', .8))):
        b.heap(c + v3(x, y - .03, z), .20 * q, .16 * q, .11 * q, t, 40 + k, 9, 3, .03)
    # the paddle to push them under
    p0, p1 = c + v3(.12, y - .25, .05), c + v3(.98, hy + ch + .80, .45)
    d = unit(p1 - p0)
    b.tube([p0, p0 + (p1 - p0) * .5, p1], [.022, .020, .018], 6, 'grey', wob=.06)
    b.plank(p0 - d * .22, p0 + d * .10, .15, .025, (0, 0, 1), 'grey', 1, .008)
    # the chimney
    x, z = CHIMNEY
    top = float(roof(abs(x) + .1)) + .25
    for y0, y1, h in ((0, 1.55, .42), (1.55, 1.85, .38), (1.85, top, .32)):
        b.box((x, (y0 + y1) / 2, z), (h, (y1 - y0) / 2 + .01, h), 'fieldstone', 0, .03, .03, ends='slab', seg=2, along=1)
    b.stop((x, 1.4, z), (.42, 1.4, .42))
    b.soil(lambda p, f, t: (np.where(np.hypot(p[:, 0] - (c + f * 0)[:, 0] - .75, p[:, 2] - c[2] - .75) < .75, 1.2 * step(1.05, .45, np.abs(p[:, 1] - .62) + .25 * SOFT(p, .25)) * (p[:, 1] < 1.2), 0) * (t == N_('fieldstone')), None), 'soot')
    # steps to look into it, and wood for the fire along the wall
    for k, (h, z) in enumerate(((.40, -.93), (.20, -.66))):
        b.plank((-3.55, h - .02, z), (-2.85, h - .02, z), .29, .045, UP, 'warm', 2, .01, wob=.06)
        for x in (-3.48, -2.92):
            b.plank((x, 0, z), (x, h - .04, z), .24, .05, (1, 0, 0), 'wood', wob=.08)
        b.stop((-3.2, h / 2, z), (.35, h / 2, .145))
    rr = np.random.default_rng(8)
    z0, z1 = -.36, .74
    for row in range(6):
        n = 8 - row % 2
        for k in range(n):
            q = rr.uniform(.058, .074)
            z = z0 + (z1 - z0) * (k + .5 + .5 * (row % 2)) / 8.5
            y = .07 + row * .122
            l = rr.uniform(.36, .46)
            b.tube([(-W + .06, y, z), (-W + .08 + l, y + rr.uniform(-.01, .01), z)], q, 6, 'bark', wob=.08)
    b.stop((-W + .28, .38, (z0 + z1) / 2), (.25, .38, .62))


def vats(b, r):
    for k, (x, dye) in enumerate(VATS):
        c = v3(x, 0, -2.86)
        R, h = .41, (.78, .72, .80)[k]
        b.lathe([(.34, 0), (R, h * .5), (R + .02, h), (R - .025, h + .004), (R - .03, h * .62)], 14, c, 'dark', .006, k, smooth=False)
        for y in (.14, h * .80):
            q = np.interp(y, [0, h * .5, h], [.34, R, R + .02])
            b.lathe([(q, y - .022), (q + .012, y - .02), (q + .014, y + .02), (q, y + .022)], 14, c, 'iron', 0, k)
        b.wet(1, lambda w: w.heap(c + UP * (h - .09), R - .02, R - .02, 0., dye, k, 14, 3, 0.))
        b.drum((x, h / 2, c[2]), R + .01, h / 2)
        b.mark('vat_%d' % k, c + UP * (h - .09))
        # one long stick stands in it
        a = (.5, 2.2, 1.0)[k]
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([c + o * .15 + UP * .2, c + o * .46 + UP * (h + .62)], [.016, .013], 5, 'grey')
    # what ran over has dyed the staves and the floor
    dy = [N_(d) for _, d in VATS]
    for k, (x, dye) in enumerate(VATS):
        def run(p, f, t, x=x, k=k):
            a = np.arctan2(p[:, 2] + 2.86, p[:, 0] - x)
            near = np.hypot(p[:, 0] - x, p[:, 2] + 2.86)
            streak = np.maximum(0, np.sin(a * 9 + k * 2) * .6 + .5 * np.sin(a * 23 + k)) * step(.1, .75, p[:, 1])
            splash = .95 * step(.75, .42, near + .18 * SOFT(p + k * 3, .16)) * (p[:, 1] < .03)
            on = np.isin(t, (N_('dark'), N_('iron'))) & (near < .47) & (p[:, 1] < .9)
            return np.where(on, streak * 1.2, np.where((t == N_('flag')) & (p[:, 2] > -2.7), splash, 0) + np.isin(t, (N_('plaster'), N_('fieldstone'))) * (p[:, 2] < -3.) * 1.1 * step(.50, .15, np.hypot((p[:, 0] - x) * .9, (p[:, 1] - 1.0) * 1.0) + .55 * SOFT(p + k * 5, .15))), None
        b.soil(run, dye)
    # the pole with the wool, on two ropes from the rafters
    y, z = 2.02, -2.62
    b.tube([(-1.86, y, z), (-.4, y - .02, z), (1.02 - .15, y + .01, z)], [.026, .029, .024], 6, 'grey', wob=.05)
    for x in (-1.70, .72):
        b.rope((x, y + .02, z), (x, float(roof(x)) - .1, z), 0, .010)
    n = 0
    for x, dye in VATS:
        for dx in (-.22, .04, .26):
            C = b.hang((0, 0, 1), y)
            skein(b, C, (x + dx, y - .02, z), (.62, .74, .58)[(n * 2) % 3], 'undyed' if n % 4 == 1 else dye, dye, n)
            n += 1
    # a shelf over them with what the colours are made of
    y = 1.44
    b.plank((-1.80, y, -D + .15), (.78, y, -D + .15), .24, .035, UP, 'wood', 4, .008, wob=.08)
    for x in (-1.55, -.5, .5):
        b.plank((x, y - .20, -D + .05), (x, y - .02, -D + .20), .05, .045, (1, 0, 0), 'dark')
    for k, (x, kind, t) in enumerate(((-1.62, 'jar', 'clay'), (-1.36, 'bowl', 'red'), (-1.08, 'jar', 'glaze'), (-.80, 'bunch', 'lavender'), (-.52, 'bowl', 'indigo'), (-.24, 'jar', 'clay'), (.02, 'bowl', 'pumpkin'), (.30, 'jar', 'glaze'), (.56, 'bowl', 'ochre'))):
        p = v3(x, y + .018, -D + .15 + r.uniform(-.02, .02))
        if kind == 'jar':
            b.jar(p, .085 + .02 * (k % 3 == 0), .19 + .05 * (k % 2), t, 9, lid='warm' if k % 4 else 'clay', turn=k)
        elif kind == 'bowl':
            b.bowl(p, .10, .06, 'warm', 10, turn=k)
            b.heap(p + UP * .035, .085, .085, .05, t, k, 9, 3, .01)
        else:
            for j in range(9):
                b.tube([p + v3(-.09 + .012 * j, .02 + .012 * (j % 3), -.05), p + v3(-.05 + .012 * j, .025 + .012 * (j % 3), .11)], [.012, .004], 4, 'lavender' if j % 3 else 'leaf', caps=False)


def pigeonholes(b, r):
    """each hood waits here for its owner, and most of them look out while they wait. No four boards meet in one point"""
    x0, x1 = W - .50, W - .03
    zs = [-3.02, -2.36, -1.80, -1.10, -.52, .16, .78]
    top = [2.32, 2.10, 2.46, 2.22, 2.50, 2.06]
    dyes = ['red', 'brown', 'sage', 'ochre', 'indigo', 'mauve', 'pumpkin', 'brown', 'ochre', 'red', 'indigo', 'sage']
    n = 0
    for i, z in enumerate(zs):
        t = max(top[max(0, i - 1)], top[min(i, 5)]) + .03
        b.plank(((x0 + x1) / 2, 0, z), ((x0 + x1) / 2, t, z), x1 - x0, .035, (0, 0, 1), 'wood', 1, 0, wob=.05)
    for i in range(6):
        a, c = zs[i] + .017, zs[i + 1] - .017
        w = c - a
        y = .10 + .03 * (i * 5 % 3)
        m = (a + c) / 2
        cells = []
        while y < top[i] - .1:
            b.plank(((x0 + x1) / 2, y - .015, a), ((x0 + x1) / 2, y - .015, c), x1 - x0 - .01, .030, UP, 'warm' if n % 3 else 'wood', 1, 0., .0, .06)
            hh = r.uniform(.29, .42)
            if y + hh > top[i] - .16:
                hh = top[i] - y
            cells.append((y, hh))
            y += hh
        b.plank(((x0 + x1) / 2 - .015, top[i], a - .03), ((x0 + x1) / 2 - .015, top[i], c + .03), x1 - x0 + .05, .034, UP, 'wood', 2, .006)
        b.quads([[(x1, .02, a), (x1, .02, c), (x1, top[i], c), (x1, top[i], a)]], [[(0, 0), (w, 0), (w, -top[i]), (0, -top[i])]], 'dark', flip=True)
        for y, hh in cells:
            q = Bag(500 + n)
            t = dyes[(n * 5 + i) % 12]
            k = (n * 7 + 3) % 10
            hh -= .035
            if k in (0,):                                       # nobody's just now
                pass
            elif k in (1, 6):
                folded(q, (0, 0, -.19), w * .80, .32, 2 + n % 2, [dyes[(n + j * 5) % 12] for j in range(5)], 0, n)
            elif k == 4:
                for j in (-1, 1):
                    q.tube([(j * w * .2, .055, -.30), (j * w * .2, .055, -.10), (j * w * .2 + .01, .05, .015)], [.05, .06, .02], 7, t, flat=.7, up=UP)
                    q.tube([(j * w * .2 + .05, .05, -.16), (j * w * .2 + .10, .045, -.08)], [.022, .012], 5, t)
            else:
                peeping(q, (0, 0, -.02), min(w * .90, .50), min(hh * .94, .36), .34, t, n)
            if k != 0 and n % 3 == 0:                            # a tag on a string says whose
                q.plank((w * .30, hh - .10, .035), (w * .30, hh - .02, .03), .055, .008, (0, 0, 1), 'grey')
            b.take(q, place((x0 + .02, y, m), -math.pi / 2))
            n += 1
    b.stop(((x0 + x1) / 2, 1.2, (zs[0] + zs[-1]) / 2), ((x1 - x0) / 2 + .02, 1.25, (zs[-1] - zs[0]) / 2 + .02))
    # on top: baskets, a rolled fleece
    b.basket((W - .27, 2.355, -2.68), .20, .24, 11, turn=.4)
    b.heap((W - .27, 2.53, -2.68), .17, .17, .09, 'undyed', 3, 10, 3, .03)
    b.basket((W - .27, 2.245, -.82), .19, .20, 11, turn=1.4)
    b.heap((W - .27, 2.40, -.82), .16, .16, .07, 'mauve', 4, 10, 3, .03)
    # a crate to stand on for the upper ones
    b.crate((3.55, 0, -2.75), (.25, .28, .20), .15, straw=False)
    b.plank((3.30, .295, -2.75 + .03), (3.80, .295, -2.75 - .03), .44, .025, UP, 'warm', wob=.05)
    b.stop((3.55, .15, -2.75), (.27, .155, .22), .15)


def table(b, r):
    m = v3(-.45, 0, -.62)
    w, d, h = 1.95, .86, .84
    for k in range(3):
        z = m[2] + (k - 1) * d / 3
        b.plank((m[0] - w / 2 + r.uniform(-.02, .02), h - .025, z), (m[0] + w / 2 + r.uniform(-.02, .02), h - .025, z), d / 3 - .008, .05, UP, 'warm', 4, .008, wob=.03)
    for x in (-1, 1):
        for z in (-1, 1):
            b.plank((m[0] + x * (w / 2 - .12), 0, m[2] + z * (d / 2 - .07)), (m[0] + x * (w / 2 - .15), h - .05, m[2] + z * (d / 2 - .10)), .085, .085, (0, 0, 1), 'wood', 2, .015, wob=.1)
        b.plank((m[0] + x * (w / 2 - .14), .20, m[2] - d / 2 + .08), (m[0] + x * (w / 2 - .14), .20, m[2] + d / 2 - .08), .05, .06, UP, 'wood')
    b.plank((m[0] - w / 2 + .15, .235, m[2]), (m[0] + w / 2 - .15, .235, m[2]), .50, .03, UP, 'wood', 3, .006)
    b.stop((m[0], h / 2, m[2]), (w / 2 - .02, h / 2, d / 2 - .02))
    y = h
    # a hood just being folded: laid flat, its tip hanging over the edge
    folded(b, m + v3(-.66, y, -.08), .42, .34, 6, ['red', 'ochre', 'brown', 'indigo', 'sage', 'pumpkin'], .06, 21)
    folded(b, m + v3(-.17, y, -.14), .40, .32, 3, ['mauve', 'brown', 'red'], -.10, 22)
    P = [(-.30, .0), (-.26, -.20), (.0, -.24), (.24, -.17), (.36, .0), (.24, .16), (.0, .22), (-.24, .20)]
    b.slab([(m[0] + .52 + x * .9, m[2] + .10 + z * .85) for x, z in P], y, y + .022, 'sage', bev=.012)
    p = b.bend([m + v3(.62, y + .03, .22), m + v3(.70, y + .034, .36), m + v3(.72, y - .02, .47), m + v3(.70, y - .20, .465), m + v3(.68, y - .30, .46)], 3)
    b.tube(p, np.linspace(.085, .012, len(p)), 6, 'sage', flat=.35, up=UP)
    # the smoothing stone, still warm from the hearth, and a bunch of lavender to go between
    b.lathe([(.001, .0), (.075, .006), (.092, .035), (.07, .066), (.001, .074)], 9, m + v3(.42, y + .022, .02), 'slab', .03, 0., (1.25, .9))
    for j in range(11):
        a = r.uniform(-.25, .25)
        o = m + v3(.10 + .012 * j, y + .012 + .010 * (j % 3), .24)
        b.tube([o, o + v3(math.sin(a) * .1, 0, -.14), o + v3(math.sin(a) * .16, .004, -.24)], [.004, .004, .013], 4, 'leaf' if j % 4 == 0 else 'lavender', caps=False)
    b.bowl(m + v3(-.05, y, .27), .075, .055, 'clay', 9)
    b.basket(m + v3(-.45, .25, .0), .24, .26, 12, turn=.3)
    b.heap(m + v3(-.45, .43, 0), .21, .21, .10, 'brown', 6, 10, 3, .04)
    b.basket(m + v3(.40, .25, .0), .22, .22, 12, turn=1.)
    b.heap(m + v3(.40, .40, 0), .19, .19, .08, 'lavender', 7, 10, 3, .03)
    # a stool with one short leg, and what it stands on
    s = v3(.98, 0, -.02)
    b.lathe([(.001, .44), (.17, .44), (.18, .455), (.18, .475), (.16, .485), (.001, .48)], 9, s, 'warm', .03)
    for k in range(3):
        a = TAU * k / 3 + .4
        b.tube([s + v3(math.cos(a) * .19, .0, math.sin(a) * .19), s + v3(math.cos(a) * .10, .45, math.sin(a) * .10)], [.020, .024], 5, 'wood')
    b.stop(s + UP * .24, (.15, .24, .15))


def wringer(b, r):
    """two rollers and a crank: a hood goes in fat on one side and comes out flat on the other"""
    c = v3(3.72, 0, 2.42)
    hw = .50
    y = .98
    for s in (-1, 1):
        x = c[0] + s * hw
        b.plank((x, 0, c[2] - .02), (x, y + .26, c[2]), .13, .09, (1, 0, 0), 'dark', 3, .015, wob=.08)
        b.plank((x, .05, c[2] - .36), (x, .05, c[2] + .36), .11, .10, UP, 'dark', 2, .015)
        for z in (-1, 1):
            b.plank((x, .08, c[2] + z * .32), (x, .52, c[2] + z * .05), .06, .06, (1, 0, 0), 'dark')
    b.plank((c[0] - hw - .06, y + .27, c[2]), (c[0] + hw + .06, y + .27, c[2]), .15, .07, UP, 'dark', 2, .015)
    for k, (dy, tile) in enumerate(((-.078, 'warm'), (.078, 'warm'))):
        b.tube([(c[0] - hw + .04, y + dy, c[2]), (c[0], y + dy, c[2]), (c[0] + hw - .04, y + dy, c[2])], .072, 10, tile, wob=.01)
    # the crank, on the side one comes from
    x = c[0] - hw - .045
    b.tube([(x + .05, y - .078, c[2]), (x - .07, y - .078, c[2])], .022, 6, 'iron')
    b.plank((x - .065, y - .078, c[2]), (x - .065, y + .16, c[2] + .15), .045, .022, (1, 0, 0), 'iron')
    b.tube([(x - .05, y + .15, c[2] + .145), (x - .19, y + .15, c[2] + .145)], .022, 6, 'warm')
    # the hood: comes up out of the tub behind, flat between the rollers, and slides down a board in front of them
    def strip(path, half, th, tile):
        path = np.asarray(path, float)
        d = unit(np.gradient(path, axis=0))
        n = np.stack([0 * d[:, 0], d[:, 2], -d[:, 1]], 1)
        xs = np.linspace(-1, 1, 6)
        g = b.group()
        for sg in (-1, 1):
            P = np.array([[path[i] + v3(q * half[i], 0, 0) + n[i] * sg * (th[i] * (1 - q * q) ** .6 + .003 + .012 * (th[i] > .02) * math.sin(q * 9 + i)) for q in xs] for i in range(len(path))])
            U = np.stack(np.meshgrid(xs * .3, np.arange(len(path)) * .12), -1)
            b.grid(P, U, tile, g, flip=sg > 0)
    X = c[0] + .02
    strip([(X, .50, c[2] + .28), (X, .68, c[2] + .25), (X, .86, c[2] + .16), (X, y - .01, c[2] + .06), (X, y, c[2]), (X, y - .01, c[2] - .07), (X, y - .10, c[2] - .17), (X, y - .24, c[2] - .27), (X, y - .36, c[2] - .35)],
          [.16, .20, .24, .27, .29, .30, .31, .30, .27], [.09, .08, .05, .012, .004, .004, .004, .004, .004], 'indigo')
    b.plank((c[0], y - .20, c[2] - .10), (c[0], y - .52, c[2] - .46), .80, .028, (0, 1, -1), 'grey', 1, .006)
    b.bowl((c[0], 0, c[2] + .30), .34, .44, 'wood', 13, .75, .03)
    b.heap((c[0], .30, c[2] + .30), .30, .30, .10, 'indigo', 8, 11, 3, .05)
    b.basket((c[0] + .02, 0, c[2] - .66), .27, .30, 13, turn=.2)
    b.heap((c[0] + .02, .21, c[2] - .66), .24, .24, .11, 'pumpkin', 9, 11, 3, .05)
    b.stop((c[0], .65, c[2]), (hw + .06, .65, .12)), b.drum((c[0], .22, c[2] + .30), .34, .22), b.drum((c[0] + .02, .15, c[2] - .66), .27, .15)


def hoods_up(b, r, rafters):
    """what hangs under the roof. Every rope runs from rafter to rafter, side by side with them"""
    kinds = ['red', 'ochre', 'sage', 'indigo', 'brown', 'pumpkin', 'mauve', 'undyed']
    n = 0
    for i, y, span, what in ((0, 3.30, (-2.6, 2.6), 'hhmh'), (2, 3.42, (-2.7, 2.7), 'hchh'), (4, 3.30, (-2.7, 2.7), 'hhhc'), (7, 3.36, (-2.5, 2.5), 'chmh')):
        z = rafters[i] + (.09 if i else .12)
        half = W * (1 - (y - H) / (RIDGE - H)) - .10
        sag = .13
        b.rope((-half, y + .02, z), (half, y + .02, z), sag, .010, 10)
        for j, k in enumerate(what):
            x = span[0] + (span[1] - span[0]) * (j + .5) / len(what) + r.uniform(-.12, .12)
            yy = y + .02 - sag * (1 - (x / half) ** 2)
            C = b.hang((0, 0, 1), yy)
            s = r.uniform(.82, 1.12)
            t = kinds[(n * 3 + i) % 8]
            front = 1 if z < .6 else -1
            if k == 'h':
                t = t if t != 'undyed' else 'brown'
                hood(C, (x, yy, z), (front, 0, 0), (0, 0, front), s, t, False, n, trim=(None, 'brown', 'ochre')[n % 3] if t not in ('brown', 'ochre') else None)
                pegs(b, (x, yy, z), (1, 0, 0), .24 * s)
            elif k == 'c':
                cloth(C, (x, yy, z), (1, 0, 0), (0, 0, 1), .78, .62, t, n, 8, 5, 'red' if t == 'undyed' else 'undyed')
                pegs(b, (x, yy, z), (1, 0, 0), .33)
            else:
                for q in (-.17, .02, .22):
                    mitten(C, (x + q, yy, z), (1, 0, 0), (0, 0, 1), 1.0, t)
                    pegs(b, (x + q, yy, z), (1, 0, 0), .0)
            n += 1
    # the big one. It has hung here for as long as the washer remembers. It is still not dry
    x, z = BIG
    y = 4.52
    C = b.hang((0, 0, 1), y)
    tip = hood(C, (x, y, z), (1, 0, 0), (0, 0, 1), 3.15, 'brown', False, 99, 13, 15, trim='ochre')
    for s in (-1, 1):
        q = v3(x + s * .74, y - .02, z)
        b.rope(q, (q[0] * .96, float(roof(q[0] * .96)) - .02, z), 0, .016)
        b.plank(q - UP * .13, q + UP * .10, .06, .09, (0, 0, 1), 'grey', wob=.2)
    for k, (dx, dy, sz, tile) in enumerate(((-.40, .62, .17, 'sage'), (.36, 1.30, .14, 'red'))):          # patched
        q = C.group()
        pts = [(-1, -1), (1, -.9), (.95, 1), (-.9, .95)]
        pp = np.array([(x + dx + a * sz, y - dy + e * sz) for a, e in pts])
        back = np.array([[(u, v, z + .06 + .30 * math.sqrt(max(0, 1 - ((u - x) / .72) ** 2)) * step(0, 1.0, y - v))] for u, v in pp]).reshape(4, 3)
        C.quads([back], [[(0, 0), (.2, 0), (.2, .2), (0, .2)]], tile)
    b.mark('tip', tip)
    b.lathe([(.40, 0), (.50, .16), (.53, .36), (.50, .365), (.47, .20)], 15, (tip[0], 0, tip[2]), 'wood', .006, 0, smooth=False)
    for y in (.08, .29):
        q = np.interp(y, [0, .16, .36], [.40, .50, .53])
        b.lathe([(q, y - .02), (q + .012, y - .018), (q + .014, y + .018), (q, y + .02)], 15, (tip[0], 0, tip[2]), 'iron', 0, 0)
    b.wet(1, lambda w: w.heap((tip[0], .27, tip[2]), .485, .485, 0., 'flag', 5, 15, 3, 0.))
    b.drum((tip[0], .18, tip[2]), .53, .18)
    b.mark('drip', (tip[0], .27, tip[2]))


def rest_(b, r):
    # what came in today hangs by the door, each on its own peg, over a bench
    b.plank((-.55, 1.74, D - .10), (1.12, 1.74, D - .10), .12, .04, (0, 0, 1), 'warm', 2, .008)
    for k, (x, t, s) in enumerate(((-.36, 'mauve', .80), (.12, 'brown', 1.05), (.52, 'red', .55), (.90, 'sage', .95))):
        q = v3(x, 1.76, D - .12)
        b.tube([q + v3(0, 0, .04), q + v3(0, .02, -.09)], .015, 5, 'grey')
        C = b.hang((0, 0, -1), 1.76)
        hood(C, q + v3(0, .02, -.075), (-1, 0, 0), (0, 0, -1), s * .9, t, True, 200 + k)
    b.plank((-.50, .40, D - .26), (1.10, .40, D - .26), .34, .05, UP, 'warm', 3, .01, wob=.05)
    for x in (-.32, .92):
        b.plank((x, 0, D - .26), (x, .38, D - .26), .28, .06, (1, 0, 0), 'wood')
    b.stop((.3, .21, D - .26), (.80, .21, .17))
    b.basket((-.12, 0, D - .27), .19, .30, 12, turn=.3)
    b.heap((-.12, .20, D - .27), .16, .16, .09, 'ochre', 11, 10, 3, .04)
    b.sack((.42, 0, D - .27), .155, .30, 'undyed', .06, 4)
    # soap: a slab of it with cut pieces, a brush, and ash for the next
    q = v3(.05, .425, D - .26)
    for k, (x, z, t) in enumerate(((0, 0, .1), (.13, .03, .5), (.24, -.02, -.2))):
        b.box(q + v3(x, .03, z), (.05, .03, .035), 'foam', t, .008, .1)
    b.box(q + v3(.55, .035, 0), (.10, .02, .035), 'warm', .3, .008)
    b.box(q + v3(.55, .010, 0), (.09, .012, .028), 'straw', .3)
    # pails, one with a ladle; a mop of rags in the corner; washboards leaning at the wall
    for x, z, k in ((-1.45, .55, 0), (-1.38, 2.95, 1)):
        b.lathe([(.12, 0), (.165, .28), (.15, .283), (.142, .20)], 11, (x, 0, z), 'grey', .01, k, smooth=False)
        b.lathe([(.158, .20), (.170, .205), (.173, .235), (.162, .24)], 11, (x, 0, z), 'iron', 0, k)
        b.wet(1, lambda w: w.heap((x, .22, z), .148, .148, 0., 'flag', k, 11, 2, 0.))
        t = np.linspace(0, math.pi, 8)
        b.tube(np.stack([x + np.cos(t) * .155, .27 + np.sin(t) * .10 * (1 if k else .9), z + np.sin(t) * (.12 if k else -.13)], -1), .007, 4, 'iron')
        b.drum((x, .14, z), .15, .14)
    for k, x in enumerate((-1.95, -2.35)):
        m = place((x, 0, D - .11 - .02 * k), math.pi + (.05, -.07)[k], -.16)
        q = Bag(700 + k)
        for s in (-1, 1):
            q.plank((s * .16, 0, 0), (s * .16, .78, 0), .035, .03, (0, 0, 1), 'grey')
        for j in range(13):
            q.plank((-.15, .16 + j * .042, .004), (.15, .16 + j * .042, .004), .030, .022, (0, .5, 1), 'grey', wob=.05)
        q.plank((-.18, .74, 0), (.18, .74, 0), .08, .035, (0, 0, 1), 'grey')
        b.take(q, m)
    # herbs under the roof plate beside the back door
    for k, (z, t) in enumerate(((-3.05, 'lavender'), (-2.86, 'leaf'), (-2.68, 'lavender'))):
        bundle(b, (1.02 + .0 * k, 2.62 + .02 * k, z), .36, .09, t, k, 8)
        b.rope((1.02, 2.70 + .02 * k, z), (1.02, float(roof(1.02)) - .05, z), 0, .005)
    # boards to walk on, because the stones are always wet
    for k, (x, z, turn, n) in enumerate(((2.16, 1.55, .03, 8), (1.92, -.72, -.05, 9), (-1.42, -1.62, math.pi / 2 + .06, 6))):
        q = Bag(800 + k)
        for j in range(n):
            q.plank((-.44 + r.uniform(-.02, .02), .040, (j - (n - 1) / 2) * .175), (.44 + r.uniform(-.02, .02), .040 + r.uniform(-.004, .004), (j - (n - 1) / 2) * .175 + r.uniform(-.012, .012)), .150, .026, UP, 'grey' if (j * 3 + k) % 5 else 'wood', 1, 0, wob=.08)
        for sx in (-1, 1):
            q.plank((sx * .33, .013, -(n - 1) / 2 * .175 - .04), (sx * .33, .013, (n - 1) / 2 * .175 + .04), .06, .03, UP, 'dark')
        b.take(q, place((x, .003, z), turn))
    # light: over the table, over the wringer, and by the window
    for at, hang, p in (((-.45, 2.12, -.60), None, 1.15), ((2.95, 2.28, 1.45), None, 1.0), ((-1.75, 2.14, 2.72), None, .9)):
        lantern(b, at, 1.15, float(roof(at[0])) - at[1] - .06)
        b.lamps.append(Lamp(at, p, .07))


def build():
    b = Wash()
    r = np.random.default_rng(4)
    shell(b, r)
    rf = roof_in(b, r)
    washing_drum(b, r)
    boiler(b, r)
    vats(b, r)
    pigeonholes(b, r)
    table(b, r)
    wringer(b, r)
    hoods_up(b, r, rf)
    rest_(b, r)
    # everything stands in the wet
    b.soil(lambda p, f, t: (.7 * step(.05, .75, SOFT(p, .55) + .35 * step(-1., -3.5, p[:, 0])) * (f[:, 1] > .8) * (p[:, 1] < .03) * np.isin(t, (N_('flag'), N_('slab'))), None), 'moss')
    b.mark('door', ((FRONT_DOOR[0] + FRONT_DOOR[1]) / 2, 0, D)), b.mark('back_door', ((BACK_DOOR[0] + BACK_DOOR[1]) / 2, 0, -D), 180)
    b.mark('keeper', (-1.55, 0, -1.25), 215)
    b.h = dict(door=FRONT_DOOR, hatch=WINDOW, high=H, ridge=RIDGE)
    return b


# ------------------------------------------------------------ the next two as in make.py, for a pile of tiles of one's own
squeeze = lambda x: np.sqrt(np.clip(x, 0, 4) / 4)


def corners(p, u, b, t, s, l):
    """corners that are the same in everything become one"""
    n = len(p)
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2]
    c = np.concatenate([squeeze(l[..., :2]), b], 2).reshape(-1, 4)
    e = squeeze(l[..., 2]).reshape(-1)
    P, U = p.reshape(-1, 3), u.reshape(-1, 2) / washer_tiles.METRES
    k = np.concatenate([np.round(P * 2000), np.round(U * 512), np.repeat(tiles, 3)[:, None], np.round(c * 40), np.round(e[:, None] * 40)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], c[first], np.stack([np.repeat(tiles, 3)[first].astype(float), e[first]], 1), one.reshape(n, 3)


def seen(p, b, seed=2):
    """which triangles anybody can ever see, wherever they stand, sit or jump in there: backs of jars, undersides and buried potatoes are not drawn"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(seed)
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
    m = p.mean(1)
    dots = np.stack([m] + [m + (p[:, k] - m) * .86 for k in range(3)] + [(p[:, k] + p[:, (k + 1) % 3]) / 2 * .9 + m * .1 for k in range(3)], 1) + f[:, None] * .0015
    eyes = []
    for x in np.arange(-b.w + .22, b.w - .2, .5):
        for z in np.arange(-b.d + .22, b.d - .2, .5):
            for y in (.7, 1.25, 1.62, 2.1, 2.6):
                e = np.array([x, y, z]) + r.uniform(-.12, .12, 3) * [1, .4, 1]
                inside = any((o[0] == 'box' and np.all(np.abs(e - o[1]) < np.array(o[2]) + .02)) or (o[0] == 'drum' and np.hypot(*(e - o[1])[[0, 2]]) < o[2] and abs(e[1] - o[1][1]) < o[3]) for o in b.solid)
                if not inside:
                    eyes.append(e)
    for q in (FRONT_DOOR, WINDOW):                      # and from the street
        for k in range(14):
            eyes.append(np.array([r.uniform(q[0] - .8, q[1] + .8), r.uniform(1.2, 1.9), b.d + r.uniform(.3, 1.6)]))
    r.shuffle(eyes)
    see = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) > .24       # big ones stay: a spot here and there says too little about them
    for e in eyes:
        i = np.nonzero(~see & (np.sum((e - m) * f, 1) > 0))[0]
        if not len(i):
            continue
        o = dots[i].reshape(-1, 3)
        q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
        see[i] = (q < 0).reshape(len(i), -1).any(1)
    return see


def main(quick):
    from sdfkit import Glb
    t0 = time.time()
    b = build()
    whole = []                                                  # (name, p, u, tiles, blend, smooth, extra)
    longest = .60 if quick else .46

    def add(name, bag, off=(0, 0, 0), extra=None, cut=longest):
        p, u, t, bl, s = bag.all()
        p, u, bl, t, s = fine(p + np.asarray(off, float), u, bl, t, s, cut)
        whole.append([name, p, u, t, bl, s, extra])
    add('room', b)
    raw = b.size()
    for i, (c, out, top) in enumerate(b.cloths):
        if c.wets:                                              # wool that has been in the vat up to its middle
            y, tile, _ = c.wets[0]
            c.soil(lambda p, f, t: (1.4 * step(y + .10, y - .06, p[:, 1] + .05 * SOFT(p, .06)), None), tile)
        add('cloth', c, extra=(out, top), cut=9.)
    add('Drum', b.wheel, DRUM)
    for i, (u, at) in enumerate(b.lumps):
        add('Lump_%d' % i, u, at)
    k0 = 0
    kinds = np.concatenate([np.full(len(p), k) for p, k in zip(b.water.p, b.kinds)])
    for k in sorted(set(b.kinds)):
        w = Bag(1)
        for j, kk in enumerate(b.kinds):
            if kk == k:
                w.p.append(b.water.p[j]), w.u.append(b.water.u[j]), w.t.append(b.water.t[j]), w.b.append(b.water.b[j]), w.s.append(b.water.s[j])
        add('water', w, extra=k, cut=.5)
    p, u, t, bl, s = (np.concatenate([w[i] for w in whole]) for i in range(1, 6))
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, 24 if quick else 128, 1 if quick else 3)
    l[t[:, 0] == N_('horn')] = (.16, 0, 0)
    l[t[:, 0] == N_('glow')] = (0, .9, 0)
    e = b.marks['embers'][0]
    k = (t[:, 0] == N_('coal')) & (np.linalg.norm(p.mean(1) - e, axis=1) < .48)
    r = np.random.default_rng(5)
    l[k, :, 2] += .2 + 1.2 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .38, 0, 1) * r.uniform(.3, 1.4, (k.sum(), 1))
    k = (t[:, 0] == N_('copper')) & (p.mean(1)[:, 1] > .80)
    l[k, :, 2] *= .10
    glb, n0, out = Glb(2048), 0, {}
    ups = lambda v: np.zeros_like(v) + [0, 1, 0]
    room_p = whole[0][1]
    see = seen(p, b)
    for name, P, U, T, B, S, extra in whole:
        L, ok = l[n0:n0 + len(P)], see[n0:n0 + len(P)]
        n0 += len(P)
        if name in ('Drum',) or name.startswith('Lump') or name in ('water', 'cloth'):
            ok = np.ones(len(P), bool)
        v, uv, c, w, tri = corners(P[ok], U[ok], B[ok], T[ok], S[ok], L[ok])
        if name == 'room':
            small = np.isin(T[ok][:, 0], [N_(q) for q in ('rope', 'lavender')])
            v, uv, c, w, tri = thin_(v, uv, c, w, tri, .020, small)
        elif name != 'water':
            v, uv, c, w, tri = thin_(v, uv, c, w, tri, .009 if name == 'cloth' else .005)
        n = ups(v)
        if name == 'cloth':                                     # how far below its line, and which way it swings, travel in the normal
            a = np.clip((extra[1] - v[:, 1]) / 2.5, 0, 1) * .9 * math.pi
            n = np.stack([np.sin(a) * extra[0][0], np.cos(a), np.sin(a) * extra[0][2]], 1)
        if name == 'water':
            w = np.stack([w[:, 0], np.full(len(v), float(extra))], 1)
        if name == 'Drum':
            v = v - DRUM
        if name.startswith('Lump'):
            v = v - b.lumps[int(name[-1])][1]
        out.setdefault(name, []).append((v, n, uv, c, w, tri))
    for name, parts in out.items():
        o, acc = 0, []
        for v, n, uv, c, w, tri in parts:
            acc.append((v, n, uv, c, w, tri + o))
            o += len(v)
        v, n, uv, c, w, tri = (np.concatenate(x) for x in zip(*acc))
        glb.add(name.capitalize(), v, n, uv, tri, glb.material(name.split('_')[0].lower()), colours=c, uv2=w)
        print('%-8s %6d triangles %6d corners' % (name, len(tri), len(v)))
    glb.save(os.path.join(OUT, 'inside.glb'))
    json.dump(dict(marks={k: [[round(float(x), 4) for x in a], round(d, 2)] for k, (a, d) in b.marks.items()}, solid=b.solid, lamps=[dict(at=[float(x) for x in q.at], power=float(q.power), kind=q.kind) for q in b.lamps],
                   inside=[2 * W, 2 * D], high=H, ridge=RIDGE, lumps=[[round(float(x), 4) for x in at] for _, at in b.lumps], drum=[float(x) for x in DRUM]), open(os.path.join(OUT, 'inside.json'), 'w'), separators=(',', ':'))
    json.dump(dict(solid=b.solid), open(os.path.join(HERE, '..', '..', 'game', 'shops', 'washer.json'), 'w'), separators=(',', ':'))      # where feet stop, for village_land.gd
    print('%d made, %d for the light, %.0f s' % (raw, len(p), time.time() - t0))


def thin_(v, u, c, w, t, off, small=None):
    """like make.thin, without what only the heaps of food need"""
    from thin import fairly, thinner, used
    a = np.concatenate([c, w[:, 1:]], 1)
    rest = t if small is None else t[~small]
    q = [fairly(v, u * .5, a * [.40, .28, .30, .30, .40], rest, off)]
    if small is not None and small.any():
        q.append(np.asarray(thinner(v, u * .1, a * .1, t[small], .0015, crumbs=False)).reshape(-1, 3))
    t, v, u, c, w = used(np.concatenate(q), v, u, c, w)
    return v, u, c, w, t


if __name__ == '__main__':
    main('--quick' in sys.argv)

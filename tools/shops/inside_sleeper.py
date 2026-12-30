"""The inside of the long low house, from the inner wall face inwards. Metres in the house's own frame: zero on the floor in the middle, +z out of the front door, +x to the right for
somebody who looks at the front from the street. Whoever lives here knits, and has never finished anything: one scarf runs over every beam of the house and is not done yet. And
somebody sleeps on the warm bench of the stove, under all the quilts there are. One sees two socks and the tail of a nightcap, and how the quilts go up and down.
Stuffs may be dyed ('wool:red'). What moves is made in pieces(), each with its own place to turn round; game/village/sleeper/sleeper.gd moves them.
    python3 make_sleeper.py [--quick]        then godot --import"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art', 'village')]
sys.argv, _args = [sys.argv[0], 'none'], sys.argv
import one                                                     # noqa: F401,E402  the village's tools without working out its whole land
import house_sleeper as OUTSIDE  # noqa: E402
sys.argv = _args
for _m in ('tiles', 'camp', 'leaves'):                         # both tool boxes have files of these names
    sys.modules.pop(_m, None)
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
sys.path.insert(0, HERE)
import hand  # noqa: E402
from hand import SOFT, TAU, UP, Bag, place, step, unit, v3  # noqa: E402
from tiles import NAMES  # noqa: E402

DYES = ('', 'red', 'ochre', 'blue', 'sage', 'pumpkin', 'cream', 'mauve', 'leaf', 'char', 'brown', 'snow', 'sky', 'rose', 'lime', 'night', 'clay')      # DYES in game/village/sleeper/room.gdshader
WOOL = ('red', 'ochre', 'blue', 'sage', 'pumpkin', 'cream', 'mauve', 'leaf', 'sky', 'rose', 'brown')


def _tris(self, p, u, tile, smooth=0, blend=None):
    """as in hand.py, but a tile may be dyed: 'wool:sage'"""
    p = np.asarray(p, float).reshape(-1, 3, 3)
    if not len(p):
        return
    n = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1)
    ok, k = n > 1e-9, len(p)
    a = (tile, tile, tile) if isinstance(tile, str) else tuple(tile) + (tile[-1],) * (3 - len(tile))
    dye = DYES.index(a[0].partition(':')[2])
    self.p.append(p[ok]), self.u.append(np.asarray(u, float).reshape(-1, 3, 2)[ok])
    self.t.append(np.tile([NAMES.index(q.partition(':')[0]) for q in a] + [dye], (k, 1))[ok])
    self.b.append((np.zeros((k, 3, 2)) if blend is None else np.asarray(blend, float).reshape(-1, 3, 2))[ok])
    self.s.append(np.full(k, smooth)[ok])


hand.Bag.tris = _tris
import foods  # noqa: E402
from light import Door, Lamp  # noqa: E402
from parts import bundle, lantern, stones, wall  # noqa: E402

W, D, H = 5.8, 2.8, 2.4
DEEP = .4 - OUTSIDE.DEEP - .02                                 # so deep in the wall stands the horn, seen from inside
DOOR = (.7, 2.0, 0, 2.12)
WINDOWS = [(side, s - w / 2, s + w / 2, y - h / 2, y + h / 2) for side, s, y, w, h in OUTSIDE.WINDOWS]
HOOD = OUTSIDE.roof()
roof = lambda x, z: HOOD.under(x, z) - .05
TIES = (-3.30, -.45, 2.72)                                     # the beams across the room, their lower edge 2.30 over the floor
BED = (-3.95, -1.62, -2.8, -1.62, .72)                         # x0 x1 z0 z1 and how high the warm bench is
FIRE = v3(-3.98, .50, -.62)                                    # the mouth of the stove, it looks to +x


def cloth(b, rows, tile, back=True, k=1.):
    P = np.asarray(rows, float)
    a = np.concatenate([np.zeros((len(P), 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1) * k
    c = np.concatenate([np.zeros((1, P.shape[1])), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)], 0) * k
    b.grid(P, np.stack([a, c], -1), tile, b.group())
    if back:
        b.grid(P, np.stack([a, c], -1), tile, b.group(), flip=True)


def ball(b, at, r, dye, seed=0, n=8):
    """a ball of wool: round, wound in bands"""
    a = np.linspace(-1.35, 1.35, 6)
    ax = np.random.default_rng(seed).normal(size=3) + [0, .3, 0]
    prof = [(.001, -r)] + [(r * math.cos(t), r * math.sin(t)) for t in a] + [(.001, r)]
    b.lathe(prof, n, at, 'rope:' + dye, .03, axis=unit(ax))


def balls(b, at, rx, rz, many, r, seed, dyes=WOOL):
    """a heap of them, each lies on the others"""
    g = np.random.default_rng(seed)
    at = np.asarray(at, float)
    for k in range(many):
        q = math.sqrt((k + .5) / many)
        a = 2.4 * k + g.random()
        s = r * g.uniform(.85, 1.15)
        ball(b, at + v3(math.cos(a) * q * max(rx - s, 0), s * .7 + r * 1.2 * (1 - q) * (many > 4), math.sin(a) * q * max(rz - s, 0)), s, dyes[int(g.integers(len(dyes)))], seed * 50 + k)


def skein(b, top, long, dye, seed=0, wide=.075):
    """wool as it hangs to dry: a thick loop, a little twisted. top: what it hangs over"""
    g = np.random.default_rng(seed)
    a = g.uniform(-.5, .5)
    s = v3(math.cos(a), 0, math.sin(a))
    n = 13
    t = np.linspace(0, TAU, n)
    p = np.asarray(top, float) - UP * (1 - np.cos(t))[:, None] * long / 2 + s * (np.sin(t) * wide * (1 - .35 * np.cos(t)))[:, None]
    b.tube(p, np.interp(np.cos(t), [-1, 1], [.034, .024]), 5, 'rope:' + dye, caps=False, wob=.06)
    b.tube([p[4] + s * .01, p[8] - s * .01], .010, 4, 'rope:cream')


def pane(b, side, a, c, lo, hi):
    """a window seen from inside: its niche, slanting so that more light comes in, and the horn"""
    f = {'front': lambda t, y, o: v3(t, y, D + o), 'back': lambda t, y, o: v3(t, y, -D - o), 'left': lambda t, y, o: v3(-W - o, y, t), 'right': lambda t, y, o: v3(W + o, y, t)}[side]
    m = f((a + c) / 2, (lo + hi) / 2, DEEP / 2)
    def face(p, uv, tile):
        n = np.cross(np.subtract(p[1], p[0]), np.subtract(p[3], p[0]))
        if n @ (m - np.mean(p, 0)) < 0:
            p, uv = p[::-1], uv[::-1]
        b.quads([p], [uv], tile)
    for t0, y0, t1, y1, what in ((a, lo, a, hi, 'plaster'), (c, lo, c, hi, 'plaster'), (a, hi, c, hi, 'wood')):
        L = math.hypot(t1 - t0, y1 - y0)
        face([f(t0, y0, 0), f(t1, y1, 0), f(t1, y1, DEEP), f(t0, y0, DEEP)], [(0, 0), (0, L), (DEEP, L), (DEEP, 0)], what)
    face([f(a, lo, DEEP), f(c, lo, DEEP), f(c, hi, DEEP), f(a, hi, DEEP)], [(0, 0), (c - a, 0), (c - a, hi - lo), (0, hi - lo)], 'horn:cream')
    out = unit(f(0, 0, 0) - f(0, 0, 1.))
    s0, s1 = f(a - .07, lo - .02, -.05), f(c + .07, lo - .02, -.05)
    b.plank(s0 - out * DEEP / 2, s1 - out * DEEP / 2, DEEP + .16, .05, UP, 'wood', 2, .008, wob=.08)
    for t in (a + .03, c - .03):
        b.plank(f(t, lo, DEEP - .02), f(t, hi, DEEP - .02), .06, .04, out, 'wood', wob=.05)
    b.doors.append(Door(f((a + c) / 2, (lo + hi) / 2, DEEP - .01), (f(c, 0, 0) - f(a, 0, 0)) / 2, (0, (hi - lo) / 2, 0), out, 2.6))
    return f


def curtain(b, side, a, c, lo, hi, dye):
    """two short knitted curtains, half drawn: the day is too bright for somebody who sleeps"""
    f = {'front': lambda t, y, o: v3(t, y, D - o), 'back': lambda t, y, o: v3(t, y, -D + o), 'right': lambda t, y, o: v3(W - o, y, t)}[side]
    b.tube([f(a - .16, hi + .09, .055), f((a + c) / 2, hi + .075, .055), f(c + .16, hi + .09, .055)], .012, 5, 'wood')
    for e, w, wide in ((a - .12, 1, .40), (c + .12, -1, .30)):
        rows = [[f(e + w * wide * q * k, y, .060 + .034 * math.cos(j * 2.9) * (.45 + v)) for j, q in enumerate(np.linspace(0, 1, 11))] for v, y, k in ((0, hi + .10, 1.), (.5, (lo + hi) / 2, .92), (1., lo + .05, 1.04))]
        cloth(b, rows, 'wool:' + dye)
        r = np.array(rows[-1])
        b.tube(r - UP * .01, .012, 4, 'wool:cream')


def shell(b):
    holes = {}
    for side, a, c, lo, hi in WINDOWS:
        holes.setdefault(side, []).append((a, c, lo, hi))
    front = [(W - q[1], W - q[0], q[2], q[3]) for q in [DOOR] + holes.get('front', [])]
    wall(b, (-W, 0, -D), (1, 0, 0), 2 * W, H, 'plaster', [(q[0] + W, q[1] + W, q[2], q[3]) for q in holes.get('back', [])], bulge=.03, top=lambda s: roof(s - W, -D), seed=1)
    wall(b, (W, 0, -D), (0, 0, 1), 2 * D, H, 'plaster', [(q[0] + D, q[1] + D, q[2], q[3]) for q in holes.get('right', [])], bulge=.03, top=lambda s: roof(W, s - D), seed=2)
    wall(b, (-W, 0, D), (0, 0, -1), 2 * D, H, 'plaster', bulge=.03, top=lambda s: roof(-W, D - s), seed=3)
    wall(b, (W, 0, D), (-1, 0, 0), 2 * W, H, 'plaster', front, bulge=.03, top=lambda s: roof(W - s, D), seed=4)
    b.soil(lambda p, f, t: (.85 * step(.30, .02, p[:, 1] + .12 * SOFT(p, .5) + .05 * SOFT(p, .14)) * (np.abs(f[:, 1]) < .5), None), 'mud')
    for q in WINDOWS:
        pane(b, *q)
    b.doors.append(Door(((DOOR[0] + DOOR[1]) / 2, 1.06, D + .02), (.65, 0, 0), (0, 1.06, 0), (0, 0, -1), .6))
    # the straw from below, just under the inside of the real roof, and the poles that carry it
    xs = np.linspace(-W - .06, W + .06, 27)
    for s in (-1, 1):
        zs = np.concatenate([np.linspace(-.2, s * D, 8), [s * (D + .10)]])
        P = np.array([[v3(x, roof(x, z), z) for x in xs] for z in zs])
        b.grid(P, np.stack([np.repeat(xs[None], len(zs), 0), np.repeat(np.linspace(0, 3.6, len(zs))[:, None], len(xs), 1)], -1), 'straw:brown', b.group(), flip=s > 0)
    g = np.random.default_rng(3)
    for k, x in enumerate(np.linspace(-W + .35, W - .35, 12)):
        for s in (-1, 1):
            j = x + (.24 if s > 0 else 0) + g.uniform(-.06, .06)
            if abs(j) > W - .05:
                continue
            z = np.linspace(-.2 + s * .06, s * (D + .02), 5)
            b.tube(b.bend([v3(j + g.uniform(-.03, .03), roof(j, q) - .055, q) for q in z], 2), np.linspace(.050, .066, 9), 6, 'bark', wob=.10)
    for x in TIES:                                             # nothing stands on them and nothing runs over them
        b.tube(b.bend([(x, 2.44, -D - .04), (x + .03, 2.47, -.9), (x - .02, 2.46, .9), (x, 2.44, D + .04)], 3), .135, 8, 'wood', wob=.05)
    for x in (-W + .05, W - .05):
        b.plank((x, .05, -D), (x, .05, D), .06, .10, UP, 'wood', 3, .01)


def floor(b):
    g = np.random.default_rng(21)
    b.quads([[(-W, -.04, D), (W, -.04, D), (W, -.04, -D), (-W, -.04, -D)]], [[(-W, D), (W, D), (W, -D), (-W, -D)]], 'dark')
    z = -D - .02                                               # broad boards, their ends never side by side
    row = 0
    while z < D - .02:
        w = min(g.uniform(.21, .31), D + .02 - z)
        if D + .02 - z - w < .12:
            w = D + .02 - z
        cut = [-3.5] + sorted([g.uniform(-1.6, -.4) + (row % 2) * 1.2, g.uniform(2.2, 3.4) + (row % 2) * .9]) + [W + .02]
        for a, c in zip(cut, cut[1:]):
            b.plank((a + .004, -.016 + g.uniform(-.004, .004), z + w / 2), (c - .004, -.016 + g.uniform(-.004, .004), z + w / 2), w - .010, .032, UP, ('wood', 'warm', 'wood', 'grey')[int(g.integers(4))], 2, .005, wob=.02)
        z += w
        row += 1
    stones(b, -W, -3.5, -D, D, .52, 'flag', 5, .025, -.002, .05, .014, rows=False, uneven=.006)      # and stone where sparks may fall
    b.slab([(DOOR[0], D), (DOOR[1], D), (DOOR[1], D + .42), (DOOR[0], D + .42)], -.06, .004, 'slab', bev=.012)


def rounded(x0, x1, z0, z1, r, n=3):
    out = []
    for cx, cz, a0 in ((x1 - r, z1 - r, 0), (x0 + r, z1 - r, 90), (x0 + r, z0 + r, 180), (x1 - r, z0 + r, 270)):
        for k in range(n + 1):
            a = math.radians(a0 + 90 * k / n)
            out.append((cx + r * math.cos(a), cz + r * math.sin(a)))
    return np.array(out)


def body(b, x0, x1, z0, z1, y0, y1, tile, r=.14, lean=.02, top=True, foot=True, hole=None):
    """something built up of clay by hand: soft corners, a little narrower above. hole: (z from, z to, y from, y to) in its side towards +x"""
    n = 4
    ys = np.unique(np.round(np.concatenate([np.linspace(y0, y1 - .05, max(3, int((y1 - y0) / .3) + 2)), [y1 - .015, y1], [] if hole is None else hole[2:]]), 3))
    base = rounded(x0, x1, z0, z1, r, n)
    if hole:                                                   # corners at the edges of the mouth
        side = [(x1, hole[1]), (x1, (hole[0] + hole[1]) / 2), (x1, hole[0])]
        k = 4 * (n + 1)
        base = np.concatenate([base[k - n - 1 + n:], side[::-1], base[:k - n - 1 + n]]) if False else np.concatenate([base, side[::-1]])
    ring = np.concatenate([base, base[:1]])
    m = np.array([(x0 + x1) / 2, (z0 + z1) / 2])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))])
    P = []
    for y in ys:
        k = 1 - lean * (y - y0) - (.045 if y >= y1 - .001 else (.012 if y > y1 - .03 else 0))
        q = m + (ring - m) * k
        p = np.stack([q[:, 0], np.full(len(q), y), q[:, 1]], 1)
        P.append(p + SOFT(p, .7)[:, None] * .018 * np.stack([np.sign(ring[:, 0] - m[0]), 0 * L, np.sign(ring[:, 1] - m[1])], 1))
    P = np.array(P)
    def in_hole(c):
        return hole is not None and c[0] > x1 - .12 and hole[0] < c[2] < hole[1] and hole[2] < c[1] < hole[3]
    b.grid(P, np.stack([np.repeat(L[None], len(ys), 0), np.repeat(-ys[:, None], len(L), 1)], -1), tile, b.group(), flip=True, hole=in_hole)
    if top:
        q = P[-1][:-1]
        c = q.mean(0)
        i = np.arange(len(q))
        j = (i + 1) % len(q)
        b.tris(np.stack([np.repeat(c[None], len(q), 0), q[j], q[i]], 1), np.stack([np.repeat(c[None, [0, 2]], len(q), 0), q[j][:, [0, 2]], q[i][:, [0, 2]]], 1), tile, 0)


def stove(b):
    """as big as a cart: a mouth for the fire, a chimney, a warm bench along the back wall that somebody sleeps on"""
    g = np.random.default_rng(31)
    x1, z0, z1 = FIRE[0], -1.50, .30
    fz = FIRE[2]
    hole = (fz - .40, fz + .40, .42, .98)
    body(b, -W - .1, x1, z0, z1, -.03, 1.36, 'plaster:clay', .16, .02, hole=hole)
    # the mouth: stones round it, a cave behind it, embers in there
    n = 9
    a = np.linspace(0, math.pi, n + 1)
    for i in range(n):
        q = []
        for t in (a[i] + .02, a[i + 1] - .02):
            for r in (.36, .55 + .02 * (i % 2)):
                q.append((fz + math.cos(t) * r, .52 + math.sin(t) * r * 1.02))
        p0, p1, p3, p2 = [v3(x1 + .055, y, z) for z, y in q]
        d = v3(.12, 0, 0)
        f = [p0, p1, p2, p3]
        uv = [(p[2] * 1. + i * .3, -p[1]) for p in f]
        nrm = np.cross(np.subtract(f[1], f[0]), np.subtract(f[3], f[0]))
        b.quads([f if nrm[0] > 0 else f[::-1]], [uv if nrm[0] > 0 else uv[::-1]], 'fieldstone')
        for e0, e1 in ((p0, p1), (p1, p2), (p2, p3), (p3, p0)):
            e = [e0, e1, e1 - d, e0 - d]
            c = (p0 + p1 + p2 + p3) / 4 - d / 2
            nrm = np.cross(np.subtract(e[1], e[0]), np.subtract(e[3], e[0]))
            uv = [(0, 0), (.2, 0), (.2, .12), (0, .12)]
            b.quads([e if nrm @ (np.mean(e, 0) - c) > 0 else e[::-1]], [uv], 'fieldstone')
    for k, (z, w) in enumerate(((-.27, .125), (-.01, .13), (.26, .12))):
        b.box((x1 + .015, .235 + .012 * (k % 2), fz + z), (.050, .225, w), 'fieldstone', 0, .014, .06)
    b.plank((x1 + .02, .468, fz - .37), (x1 + .02, .468, fz + .37), .17, .05, UP, 'slab', 2, .012)
    for s in (-1, 1):
        b.box((x1 - .005, .24, fz + s * .46), (.065, .28, .095), 'fieldstone', 0, .012, .05)
    k = np.linspace(0, math.pi, 8)                             # the cave
    rows = [[v3(x, .50 + math.sin(t) * .36 * f, fz + math.cos(t) * .37 * f) for t in k] for x, f in ((x1 + .05, 1.), (x1 - .30, 1.05), (x1 - .80, .85), (x1 - 1.02, .30))]
    b.grid(np.array(rows), np.stack(np.meshgrid(k * .35, [0, .35, .85, 1.1]), -1), 'coal', b.group(), flip=True)
    b.quads([[(x1 + .05, .47, fz + .42), (x1 + .05, .47, fz - .42), (x1 - 1.05, .47, fz - .42), (x1 - 1.05, .47, fz + .42)][::-1]], [[(0, 0), (.8, 0), (.8, 1.1), (0, 1.1)]], 'coal')
    if b.p[-1][0][0][1] and np.cross(b.p[-1][0][1] - b.p[-1][0][0], b.p[-1][0][2] - b.p[-1][0][0])[1] < 0:
        b.p[-1] = b.p[-1][:, ::-1]
    b.heap((x1 - .42, .475, fz), .30, .27, .10, 'coal', 2, 10, 3, .04)
    for q, l, t in ((-.10, .46, .35), (.12, .42, -.5), (.02, .40, 1.2)):      # what is left of three logs
        o = v3(math.cos(t), 0, math.sin(t)) * l / 2
        m = v3(x1 - .42, .57 + .03 * abs(q) * 10, fz + q)
        b.tube([m - o, m + o + UP * .02], [.045, .038], 6, 'coal', wob=.12)
    b.mark('embers', (x1 - .40, .56, fz), 0)
    b.lamps.append(Lamp((x1 - .10, .74, fz), 1.05, .12, 'ember', .16))
    b.box((x1 + .24, .06, fz), (.26, .075, .62), 'flag', 0, .02, .05)      # a flat stone before it
    b.stop((x1 + .22, .06, fz), (.24, .07, .60))
    # over it a shelf in the clay, and the chimney that goes up through the straw
    b.plank((x1 - .02, 1.42, z0 + .06), (x1 - .02, 1.42, z1 - .04), .36, .07, UP, 'wood', 3, .012, wob=.06)
    cx, cz = OUTSIDE.CHIMNEY
    prof = ((1.33, .78, .66), (1.75, .66, .55), (2.4, .46, .42), (3.3, .42, .40), (9., .42, .40))
    P = []
    for y, rx, rz in prof:
        q = rounded(cx - rx, cx + rx, cz - rz, cz + rz, .16, 3)
        q = np.concatenate([q, q[:1]])
        p = np.stack([q[:, 0], np.minimum(y, [roof(*e) + .015 for e in q]), q[:, 1]], 1)
        P.append(p + SOFT(p, .5)[:, None] * .02 * (y < 8))
    P = np.array(P)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[0], axis=0), axis=1))])
    b.grid(P, np.stack([np.repeat(L[None], len(prof), 0), -P[..., 1]], -1), 'plaster:clay', b.group(), flip=True)
    b.soil(lambda p, f, t: (None, .95 * np.exp(-(((p[:, 2] - fz) / .42) ** 2 + ((p[:, 1] - 1.16) / .26) ** 2)) * (np.abs(p[:, 0] - x1) < .1) * (p[:, 1] > .9) * (t == NAMES.index('plaster'))), None, 'coal')      # soot
    b.stop(((-W + x1) / 2, .68, (z0 + z1) / 2), ((W + x1) / 2, .68, (z1 - z0) / 2))
    # what stands warm on it
    b.jar((x1 - .04, 1.455, z1 - .26), .085, .17, 'clay', 9, .6, .66), b.jar((x1 - .02, 1.455, z1 - .48), .065, .12, 'glaze', 9, .6, .7)
    for i, (z, dye) in enumerate(((-1.22, 'red'), (-1.02, 'sky'))):      # mittens put there to dry
        b.lathe([(.001, 0), (.050, .01), (.055, .06), (.050, .12), (.040, .16), (.001, .165)], 8, (x1 + .02, 1.456, z), 'wool:' + dye, .03, .5, (.45, 1.))
        b.tube([(x1 + .02, 1.50, z + .04), (x1 + .02, 1.55, z + .085)], [.022, .016], 5, 'wool:' + dye)
    # kettle on the shelf stone in front, a poker, wood for the night
    k = v3(x1 + .20, .135, fz + .37)
    b.lathe([(.075, 0), (.105, .03), (.110, .08), (.085, .135), (.045, .155), (.046, .165), (.012, .175), (.014, .195), (.001, .20)], 11, k, 'copper', .01)
    b.tube(b.bend([k + v3(.09, .06, .02), k + v3(.15, .10, .03), k + v3(.175, .15, .035)], 2), [.020, .017, .013, .012, .010], 6, 'copper')
    b.tube(b.bend([k + v3(-.07, .13, 0), k + v3(-.05, .23, 0), k + v3(.05, .23, 0), k + v3(.07, .13, 0)], 3), .008, 5, 'iron')
    b.tube([(x1 + .10, .02, z1 - .02), (x1 + .03, 1.02, z1 + .035)], .010, 5, 'iron')
    for i in range(9):
        r, y = .058, (0, 0, 0, 0, 1, 1, 1, 2, 2)[i]
        j = (0, 1, 2, 3, .5, 1.5, 2.5, 1, 2)[i]
        b.tube([(-W + .10, .055 + .10 * y, .52 + j * .125), (-W + .62 + g.uniform(-.05, .05), .055 + .10 * y, .52 + j * .125 + g.uniform(-.01, .01))], r, 6, 'bark', wob=.12)
    b.stop((-W + .33, .15, .72), (.30, .16, .28))
    # the bench
    x0, x2, za, zb, y = BED
    body(b, x0 - .15, x2, za - .1, zb, -.03, y, 'plaster:clay', .13, .015)
    b.stop(((x0 + x2) / 2, y / 2, (za + zb) / 2), ((x2 - x0) / 2, y / 2, (zb - za) / 2))
    b.stop(((x0 + x2) / 2, .85, (za + zb) / 2 - .06), ((x2 - x0) / 2 - .08, .20, (zb - za) / 2 - .10))
    b.plank((x0 + .02, y + .012, (za + zb) / 2), (x2 - .03, y + .012, (za + zb) / 2), zb - za - .10, .03, UP, 'linen:cream', 4, .010, wob=.02)      # the mattress' edge
    # a niche-cupboard end: a board keeps the pillow where it is
    b.plank((x0 + .06, y + .22, za + .03), (x0 + .06, y + .22, zb - .06), .46, .04, (1, 0, 0), 'wood', 2, .015, wob=.05)
    # the cat's cushion is empty: whoever lived there moved to the bread oven
    b.lathe([(.001, 0), (.20, .01), (.235, .05), (.20, .085), (.10, .070), (.001, .062)], 12, (x2 - .06 + .42, .0, zb - .20), 'wool:mauve', .03)


def quilts():
    """the mountain of quilts over whoever sleeps. Its zero is the bench under it: the game stretches it upwards, once with every breath"""
    b = Bag(41)
    x0, x2, za, zb, y = BED
    L, Z = x2 - x0 - .34, zb - za - .06
    def lie(s, v):                                             # s: from the pillow to the feet, v: over the sleeper from the wall to the room
        body_ = .30 * (1 - .28 * step(.45, .95, s)) + .10 * np.exp(-((s - .22) / .13) ** 2) + .08 * np.exp(-((s - .62) / .10) ** 2)
        return body_ * np.maximum(1 - np.abs(v) ** 2.3, 0) ** .75
    many = (('wool:blue', 'wool:cream', 0.10, 1.0, 0., 1.06), ('wool:pumpkin', 'wool:mauve', .20, .86, .045, .98), ('wool:sage', 'wool:ochre', .36, .97, .085, 1.03))
    n = 15
    for k, (one_, two_, s0, s1, up, wide) in enumerate(many):
        S, V = np.linspace(s0, s1, n), np.array([-1, -.82, -.58, -.3, 0, .3, .55, .72, .80, .86, .92, 1.])
        m = len(V)
        P = np.empty((n, m, 3))
        for i, s in enumerate(S):
            for j, v in enumerate(V):
                h = lie(s, v * .97) + up * (1 - abs(v) ** 4) + .012 * math.sin(s * 34 + v * 5 + k) + .010 * math.sin(v * 9 + s * 11)
                P[i, j] = (s * L, h, v * Z / 2 * wide)
                if v > .80:                                    # and hangs down over the edge towards the room
                    f = (v - .80) / .20
                    top = lie(s, .776) + up * .6
                    P[i, j] = (s * L, top - (top + .27 + .06 * math.sin(s * 9 + k * 2) - .04 * k) * f ** 1.25, Z / 2 * .80 * wide + (.645 + .018 * k + .010 * math.sin(s * 25 + k) - Z / 2 * .80 * wide) * min(f * 3.2, 1) ** .6)
        w = 5                                                  # broad stripes across the bed: no patchwork, its seams would be crosses
        a = np.concatenate([np.zeros((n, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1)
        G = b.group()
        for i in range(n - 1):
            b.grid(P[i:i + 2], np.stack([a[i:i + 2], np.repeat(np.array([[S[i]], [S[i + 1]]]) * L, m, 1)], -1), one_ if (i // 2) % 2 == 0 else two_, G)
        for e in (0, -1):                                       # a rolled hem at both ends
            b.tube(P[e], .020, 5, one_ if e else two_, caps=True)
        b.tube(P[:, -1], .018, 5, two_, caps=True)
    return b


def foot(dye, side):
    """one sock with a foot in it, toes up. Its zero is the ankle, toes point up and a little out"""
    b = Bag(43 + side)
    b.tube(b.bend([(-.48, .02, 0), (-.06, .0, 0), (.02, .005, 0)], 3), [.056, .054, .052, .052, .054, .056, .058], 9, 'wool:' + dye)
    P = b.bend([(.0, -.02, 0), (.045, .02, .0), (.055, .10, side * .008), (.050, .19, side * .02), (.040, .245, side * .026)], 3)
    b.tube(P, np.interp(np.linspace(0, 1, len(P)), [0, .15, .45, .75, .92, 1], [.046, .062, .054, .058, .046, .018]), 9, 'wool:' + dye, flat=1.)
    b.tube(P[-4:] + v3(0, .003, 0), [.056, .054, .045, .020], 9, 'wool:' + ('cream' if side > 0 else 'pumpkin'))
    if side < 0:                                               # a hole, and a darn that is worse than the hole
        b.lathe([(.001, .004), (.022, .003), (.024, -.004)], 7, P[7] + v3(.052, 0, 0), 'wool:red', .1, axis=(1, .05, 0))
    return b


def nightcap():
    """the tail of a nightcap that hangs over the edge of the bed, striped, with a ball at its end. Its zero is where it leaves the pillow"""
    b = Bag(47)
    P = b.bend([(-.10, -.02, -.22), (-.02, .075, -.08), (-.03, .085, .08), (-.02, .00, .235), (-.01, -.18, .262), (-.02, -.36, .255), (-.01, -.50, .262)], 4)
    r = np.interp(np.linspace(0, 1, len(P)), [0, .2, .5, 1], [.13, .105, .065, .026])
    for i in range(len(P) - 1):
        q = P[i:i + 2]
        b.tube(np.array([q[0], q[1]]), r[i:i + 2], 9, 'wool:red' if (i // 2) % 2 == 0 else 'wool:cream', caps=False)
    ball(b, P[-1] - UP * .06, .062, 'cream', 3)
    return b


def lamp():
    b = Bag(53)
    lantern(b, (0, 0, 0), 1.35)
    b.marks.clear()
    return b


def hung(dyes, seed):
    """skeins over a stick that hangs on two strings. Its zero is the middle of the beam above"""
    b = Bag(seed)
    n = len(dyes)
    w = .115 * n
    b.tube([(-w / 2 - .06, -.36, 0), (w / 2 + .06, -.37, 0)], .013, 5, 'wood')
    for s in (-1, 1):
        b.rope((s * (w / 2 + .02), -.36, 0), (s * (w / 2 - .06), .0, 0), 0, .005, 1, n=4)
    for k, d in enumerate(dyes):
        skein(b, ((k + .5 - n / 2) * .115, -.345, 0), .40 + .05 * ((k * 7) % 3), d, seed + k, .045)
    return b


def pieces():
    """[what it is, its place, how it is turned]: everything that moves. The numbers are those in sleeper.gd"""
    x0, x2, za, zb, y = BED
    zm = (za + zb) / 2
    P = lambda *a: place(v3(*a[:3]), a[3] if len(a) > 3 else 0.)
    return [('quilts', quilts(), P(x0 + .32, y + .03, zm - .02)), ('foot_l', foot('red', 1), P(x2 - .02, y + .10, zm + .10, .05)), ('foot_r', foot('red', -1), P(x2 - .04, y + .10, zm - .12, -.16)),
            ('cap', nightcap(), P(x0 + .30, y + .19, zb - .16)), ('lamp', lamp(), P(.75, 2.02, -1.15)), ('wool_a', hung(('ochre', 'red', 'mauve', 'blue'), 61), P(TIES[2] + .62, 2.62, -1.05, 1.35)),
            ('wool_b', hung(('leaf', 'sky', 'cream', 'pumpkin', 'rose'), 71), P(4.62, 2.66, 1.05, .1)), ('socks', socks(), P((TIES[0] + TIES[1]) / 2, 2.50, -1.95))]


def bed(b):
    """what lies still there: a pillow with a dent, and beside it on the wall the things of the night"""
    x0, x2, za, zb, y = BED
    zm = (za + zb) / 2
    n = 11
    U, V = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, 9))
    top = .125 * (1 - np.abs(U) ** 3.5) ** .6 * (1 - np.abs(V) ** 3.5) ** .6 - .05 * np.exp(-(U ** 2 + V ** 2) * 3)
    P = np.stack([x0 + .28 + V * .19, y + .05 + top, zm + U * .44], -1)
    b.grid(P, np.stack([P[..., 2], P[..., 0]], -1), 'linen:snow', b.group())
    b.lathe([(.001, 0), (.105, .02), (.135, .085), (.120, .16), (.07, .215), (.001, .235)], 11, (x0 + .30, y + .10, zm + .02), 'wool:red', .02)      # the back of a head in its cap: no face, it is turned to the wall
    b.tube(b.bend([(x0 + .33, y + .28, zm + .05), (x0 + .32, y + .29, zm + .20), (x0 + .28, y + .20, zm + .33)], 3), [.075, .085, .095, .10, .105, .11, .12], 9, 'wool:red')
    b.plank((x0 + .55, 1.52, za + .10), (x0 + 1.35, 1.52, za + .10), .19, .035, UP, 'wood', 2, .008)
    b.lathe([(.034, 0), (.036, .006), (.020, .012), (.018, .03), (.017, .10), (.001, .098)], 8, (x0 + .72, 1.538, za + .11), 'flour:cream', .05)
    b.bowl((x0 + .98, 1.538, za + .11), .062, .05, 'clay', 9)
    b.lathe([(.034, 0), (.036, .05), (.034, .085), (.028, .085), (.026, .02), (.001, .02)], 9, (x0 + 1.18, 1.538, za + .10), 'glaze', .01)


def scarf(b):
    """it began at the chair, went over the first beam, over the second and the third, and down into a basket. It is not finished"""
    way = [(-4.38, .62, 1.62), (-4.10, .66, 1.80), (-3.86, 1.35, 1.88), (-3.62, 2.20, 1.92), (-3.32, 2.625, 1.93), (-3.05, 2.42, 1.92), (-1.9, 2.24, 1.86), (-.72, 2.44, 1.80), (-.45, 2.635, 1.79), (-.18, 2.45, 1.78),
           (1.1, 2.25, 1.62), (2.44, 2.46, 1.52), (2.72, 2.635, 1.50), (2.98, 2.40, 1.50), (3.12, 1.60, 1.52), (3.20, .80, 1.56), (3.28, .42, 1.62), (3.42, .36, 1.70)]
    q = b.bend(way, 5)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    many = 92
    s = np.linspace(0, d[-1], many + 1)
    q = np.stack([np.interp(s, d, q[:, k]) for k in range(3)], 1)
    t = unit(np.gradient(q, axis=0))
    side = np.array([unit(np.cross(a, UP) if abs(a[1]) < .93 else v3(0, 0, 1)) for a in t])
    for i in range(1, len(side)):
        if side[i] @ side[i - 1] < 0:
            side[i] = -side[i]
    for _ in range(4):
        side[1:-1] = unit(side[:-2] + side[1:-1] + side[2:])
    g = np.random.default_rng(8)
    half, thick = .135, .016
    up = unit(np.cross(side, t))
    x = np.linspace(-1, 1, 4)
    P = np.array([[q[i] + side[i] * half * (1 + .05 * math.sin(i * 1.7)) * k - up[i] * .025 * k * k for k in x] for i in range(len(q))])
    G, F = b.group(), b.group()
    i = 0
    last = None
    while i < many:
        n = int(g.integers(2, 6))
        dye = WOOL[int(g.integers(len(WOOL)))]
        if dye == last:
            continue
        j = min(i + n, many)
        U = np.stack([np.repeat((x * half)[None], j - i + 1, 0), np.repeat(s[i:j + 1][:, None], 4, 1)], -1)
        up_ = np.repeat(up[i:j + 1][:, None], 4, 1) * thick / 2
        b.grid(P[i:j + 1] + up_, U, 'wool:' + dye, G, flip=False), b.grid(P[i:j + 1] - up_, U, 'wool:' + dye, F, flip=True)
        for e in (0, -1):
            E = np.stack([P[i:j + 1, e] + up_[:, 0], P[i:j + 1, e] - up_[:, 0]], 1)
            b.grid(E, np.stack([np.zeros((j - i + 1, 2)) + [0, .02], np.repeat(s[i:j + 1][:, None], 2, 1)], -1), 'wool:' + dye, 0, flip=e == 0)
        i, last = j, dye


def chair(b):
    """low, broad, by the fire. The knitting lies on it as if somebody had only gone to look at the bread"""
    m = place(v3(-4.55, 0, 1.75), math.radians(128))
    s = Bag(5)
    for x in (-1, 1):
        s.plank((x * .27, 0, .24), (x * .27, .60, .22), .065, .065, (0, 0, 1), 'warm', 2, .012)
        s.plank((x * .27, 0, -.24), (x * .29, 1.02, -.34), .065, .065, (0, 0, 1), 'warm', 2, .012)
        s.plank((x * .28, .615, -.30), (x * .28, .615, .28), .085, .035, UP, 'warm', 2, .010)
    s.plank((-.30, .36, 0), (.30, .36, 0), .54, .05, UP, 'warm', 2, .012)
    for k in range(3):
        s.plank((-.27, .56 + .19 * k, -.275 - .022 * k), (.27, .56 + .19 * k, -.275 - .022 * k), .13, .025, (0, 0, 1), 'warm', 3, .008, -.02)
    U, V = np.meshgrid(np.linspace(-1, 1, 9), np.linspace(-1, 1, 9))
    P = np.stack([V * -.26, .385 + .085 * (1 - np.abs(U) ** 4) ** .6 * (1 - np.abs(V) ** 4) ** .6, U * .25], -1)
    s.grid(P, np.stack([P[..., 0], P[..., 2]], -1), 'wool:ochre', s.group(), flip=True)
    s.tube([(.06, .53, .10), (.26, .555, -.06)], .0075, 5, 'warm'), s.tube([(.02, .535, .07), (.22, .56, -.10)], .0075, 5, 'warm')      # two needles side by side, never crossed
    ball(s, (.0, .54, .06), .055, 'red', 5)
    b.take(s, m)
    b.stop((-4.55, .30, 1.75), (.30, .30, .30), math.radians(128))
    b.basket((-3.92, 0, 2.38), .24, .24, 12, rows=2)
    balls(b, (-3.92, .13, 2.38), .22, .22, 9, .070, 4)
    b.drum((-3.92, .15, 2.38), .25, .16)
    ball(b, (-3.42, .062, 1.15), .062, 'red', 8)                # one rolled away, its thread shows where from
    b.tube(b.bend([(-3.44, .012, 1.18), (-3.62, .010, 1.42), (-3.50, .010, 1.75), (-3.74, .012, 2.02), (-3.80, .20, 2.22), (-3.86, .27, 2.30)], 4), .006, 3, 'rope:red')
    rug(b, (-2.62, 0, -.42), 1.02, ('blue', 'cream', 'red', 'sage', 'ochre', 'brown', 'sky', 'pumpkin'))      # before the fire


def rug(b, c, r, dyes):
    """rings of all that was left over"""
    c, many = v3(*c), len(dyes)
    for k in range(many):
        r1, r0 = r * (1 - k / many), r * (1 - (k + 1) / many)
        n = 24
        t = np.linspace(0, TAU, n + 1)
        P = np.array([[c + v3(math.cos(a) * q * .86, .016 + .004 * (k % 2) + .004 * SOFT(v3(math.cos(a) * q, 0, math.sin(a) * q), .3), -math.sin(a) * q) for a in t] for q in (r1, max(r0, .002))])
        b.grid(P, np.stack([np.repeat((t * r1)[None], 2, 0), [[r1] * (n + 1), [r0] * (n + 1)]], -1), 'wool:' + dyes[k], 0, flip=False)
        if k == 0:
            E = np.array([[c + v3(math.cos(a) * r1 * .86 * f, h, -math.sin(a) * r1 * f) for a in t] for f, h in ((1.012, .0), (1., .016))])
            b.grid(E, np.stack([np.repeat((t * r1)[None], 2, 0), [[0] * (n + 1), [.02] * (n + 1)]], -1), 'wool:' + dyes[0], 0)


def winding(b):
    """a low round table in the wool's half where it is wound into balls, two cushions on the floor beside it, and a blanket on the wall that was meant for the bed"""
    c = v3(3.72, 0, -.25)
    rug(b, (3.72, 0, -.25), .98, ('mauve', 'ochre', 'leaf', 'cream', 'rose', 'blue'))
    h = .40
    b.lathe([(.001, h - .06), (.40, h - .06), (.43, h - .045), (.43, h - .008), (.415, h), (.001, h)], 18, c, 'warm', .008)
    for k in range(3):
        a = TAU * k / 3 + .4
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([c + o * .30 + UP * (h - .05), c + o * .37 + UP * .01], [.036, .028], 6, 'warm')
    b.drum(c + UP * h / 2, .43, h / 2)
    b.basket(c + v3(-.13, h, -.10), .17, .13, 11, rows=1)
    balls(b, c + v3(-.13, h + .06, -.10), .15, .15, 7, .058, 9)
    ball(b, c + v3(.17, h + .050, .20), .050, 'pumpkin', 3), ball(b, c + v3(.26, h + .042, .10), .042, 'blue', 4)
    b.tube(b.bend([c + v3(.17, h + .01, .24), c + v3(.02, h + .006, .32), c + v3(-.12, h + .006, .22), c + v3(-.16, h + .006, .14)], 3), .0055, 3, 'rope:pumpkin')
    b.lathe([(.034, 0), (.040, .035), (.038, .065), (.031, .065), (.030, .02), (.001, .02)], 9, c + v3(.20, h, -.20), 'clay', .01)
    for (x, z), dye, two, r in (((2.98, .34), 'sage', 'cream', .27), ((4.32, .46), 'rose', 'mauve', .24)):
        b.lathe([(.001, 0), (r * .86, .005), (r, .06), (r * 1.02, .12), (r * .92, .19), (r * .55, .225), (.03, .215), (.001, .212)], 13, (x, .015, z), 'wool:' + dye, .03)
        b.tube([(x + math.cos(a) * r * 1.02, .115, z + math.sin(a) * r * 1.02) for a in np.linspace(0, TAU, 15)], .018, 5, 'wool:' + two, caps=False)
        b.drum((x, .11, z), r, .11)
    # over a pole on the back wall: stripes across, so nothing in it can read as anything else
    x0, x1, z = 2.10, 3.12, -D
    b.tube([(x0 - .10, 2.10, z + .09), (x1 + .10, 2.12, z + .09)], .022, 6, 'wood')
    for x in (x0 - .05, x1 + .05):
        b.tube([(x, 2.09, z), (x, 2.09, z + .10)], .016, 5, 'wood')
    xs = np.linspace(x0, x1, 13)
    ys = np.array([2.135, 1.96, 1.84, 1.62, 1.54, 1.36, 1.26, 1.02])
    for k in range(len(ys) - 1):
        P = np.array([[(x, y - .02 * math.sin(3.1 * (x - x0)) * (2.13 - y), z + (.115 if y > 2.1 else .075) + .022 * math.sin(x * 14 + y * 1.5) * min((2.14 - y) * 2, 1)) for x in xs] for y in ys[k + 1:k - 1 if k else None:-1]])
        b.grid(P, np.stack([P[..., 0], -P[..., 1]], -1), 'wool:' + ('brown', 'cream', 'blue', 'cream', 'ochre', 'cream', 'brown')[k], b.group())
    b.tube([(x, 1.02 - .02 * math.sin(3.1 * (x - x0)) * 1.1, z + .075 + .022 * math.sin(x * 14 + 1.53)) for x in xs], .016, 5, 'wool:ochre')


def socks():
    """on a string between two beams, over the warm end of the room: seven of them, no two belong together. Its zero is the middle of the string"""
    b = Bag(83)
    L = TIES[1] - TIES[0]
    way = lambda x: v3(x, -.13 * (1 - (2 * x / L) ** 2), 0)
    b.tube([way(x) for x in np.linspace(-L / 2, L / 2, 11)], .006, 4, 'rope')
    for k, (dye, two, f) in enumerate((('red', 'cream', 1.), ('blue', 'blue', .8), ('ochre', 'brown', 1.1), ('rose', 'rose', .55), ('sage', 'cream', .95), ('mauve', 'ochre', .85), ('sky', 'red', 1.05))):
        o = way(-L / 2 + L * (k + 1.1) / 8.2)
        s = 1 if k % 3 else -1
        P = b.bend([o + v3(0, .02, 0), o + v3(.004, -.10 * f, 0), o + v3(0, -.21 * f, .004), o + v3(.03 * s, -.262 * f, .004), o + v3(.115 * s * f, -.285 * f, .002)], 3)
        b.tube(P, np.interp(np.linspace(0, 1, len(P)), [0, .5, .75, .95, 1], [.044, .040, .044, .036, .016]) * (.7 + .3 * f), 7, 'wool:' + dye, caps=True)
        b.tube([P[0] + UP * .004, P[1]], [.049 * (.7 + .3 * f), .046 * (.7 + .3 * f)], 7, 'wool:' + two, caps=False)
    return b


def stool(b, at, turn, h=.44):
    s = Bag(int(b.r.integers(1e6)))
    s.lathe([(.001, h - .045), (.165, h - .045), (.175, h - .03), (.170, h), (.10, h - .006), (.001, h - .010)], 11, (0, 0, 0), 'warm', .02)
    for k in range(3):
        a = TAU * k / 3
        o = v3(math.cos(a), 0, math.sin(a))
        s.tube([o * .10 + UP * (h - .04), o * .165], [.022, .018], 5, 'warm')
    b.take(s, place(at, turn))
    b.drum((at[0], h / 2, at[2]), .19, h / 2)


def table(b):
    """under the back window: supper that nobody was awake for"""
    x, z, h = .75, -2.05, .74
    for k in range(3):
        b.plank((x - .86 - .03 * (k % 2), h - .025, z - .235 + .235 * k), (x + .86 + .02 * k, h - .025, z - .235 + .235 * k), .230, .05, UP, ('warm', 'wood', 'warm')[k], 3, .010, 0, .03)
    for s in (-1, 1):
        for q in (-1, 1):
            b.plank((x + s * .66, 0, z + q * .30), (x + s * .62, h - .05, z + q * .22), .085, .075, (0, 0, 1), 'wood', 1, .014)
        b.plank((x + s * .63, h - .09, z - .28), (x + s * .63, h - .09, z + .28), .07, .07, UP, 'wood', 1, .01)
    b.stop((x, h / 2, z), (.88, h / 2, .36))
    stool(b, (.20, 0, -1.42), .4), stool(b, (1.42, 0, -1.40), 1.3)
    # one cushion has slid off its stool
    s = Bag(4)
    U, V = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(-1, 1, 7))
    e = .045 * (1 - np.abs(U) ** 4) ** .6 * (1 - np.abs(V) ** 4) ** .6
    for k in (1, -1):
        P = np.stack([V * .17, .046 + k * e, U * .17], -1)
        s.grid(P, np.stack([P[..., 0], P[..., 2]], -1), 'wool:leaf', s.group(), flip=k < 0)
    b.take(s, place((1.42, .435, -1.40), .5))
    b.lathe([(.055, 0), (.090, .025), (.098, .07), (.080, .115), (.040, .135), (.042, .143), (.012, .150), (.015, .168), (.001, .172)], 11, (x - .12, h, z - .06), 'glaze', .012)      # teapot
    b.tube(b.bend([(x - .04, h + .055, z - .05), (x + .02, h + .080, z - .04), (x + .045, h + .125, z - .035)], 2), [.018, .016, .013, .011, .010], 6, 'glaze')
    b.tube(b.bend([(x - .20, h + .10, z - .07), (x - .26, h + .095, z - .075), (x - .255, h + .045, z - .075), (x - .21, h + .035, z - .07)], 3), .008, 5, 'glaze')
    # a tea cosy that was knitted for a much bigger pot
    b.lathe([(.125, .002), (.135, .03), (.128, .10), (.095, .17), (.045, .205), (.001, .212)], 12, (x - .52, h, z - .12), 'wool:sky', .03)
    ball(b, (x - .52, h + .235, z - .12), .032, 'pumpkin', 6)
    for q, w, dye in ((.30, .10, 'clay'), (-.28, .16, 'glaze')):
        b.lathe([(.034, 0), (.040, .035), (.038, .065), (.031, .065), (.030, .02), (.001, .02)], 9, (x + q, h, z + w), dye, .01)
    b.bowl((x + .55, h, z + .10), .095, .055, 'clay', 11)
    b.heap((x + .55, h + .032, z + .10), .078, .078, .008, 'mud', 2, 9, 2, .002)
    b.tube([(x + .55, h + .045, z + .06), (x + .63, h + .085, z + .19)], [.010, .008], 5, 'warm')      # the spoon still in it
    s = Bag(6)                                                 # bread, a corner gone
    t = np.linspace(0, math.pi, 9)
    xs = np.linspace(-.135, .10, 8)
    k = np.sqrt(np.clip(1 - (xs / .142) ** 2, 0, 1)) ** .8
    P = np.array([[(a, .002 + math.sin(q) * .085 * f, math.cos(q) * .078 * f) for q in t] for a, f in zip(xs, k)])
    s.grid(P + SOFT(P, .05)[..., None] * .006, np.stack(np.meshgrid(t * .08, xs), -1), 'leather:ochre', s.group(), flip=True)
    i = np.array([(0, j, j + 1) for j in range(1, 8)])
    s.tris(P[-1][i[:, ::-1]], P[-1][i[:, ::-1]][..., [2, 1]], 'flour:cream'), s.tris(P[-1][i], P[-1][i][..., [2, 1]], 'flour:cream')
    b.take(s, place((x + .14, h, z - .10), .5))
    b.lathe([(.040, 0), (.043, .008), (.022, .014), (.020, .03), (.018, .085), (.001, .083)], 8, (x + .40, h, z - .16), 'flour:cream', .06)


def workshop(b):
    """the right end belongs to the wool: it is dyed at the back, wound, and laid on boards by nobody's order"""
    # boards along the gable, held by a cheek at each end
    x = W - .20
    z0, z1 = .28, 2.52
    for z in (z0, z1):
        b.plank((x, 0, z), (x, 2.02, z), .36, .045, (0, 0, 1), 'wood', 3, .008, wob=.05)
    g = np.random.default_rng(12)
    for k, y in enumerate((.14, .62, 1.08, 1.54)):
        b.plank((x, y, z0), (x, y, z1), .34, .035, UP, 'wood', 4, .006, -.012 * k, .04)
        z = z0 + .13
        while z < z1 - .12:
            r = g.uniform(.062, .092)
            kind = g.random()
            if kind < .62:
                ball(b, (x - g.uniform(-.02, .05), y + .018 + r * .95, z), r, WOOL[int(g.integers(len(WOOL)))], int(g.integers(1e5)))
                if g.random() < .4 and k < 3 and z > z0 + .25:
                    ball(b, (x - .01, y + .018 + r * 2.55, z - r * .8), r * .9, WOOL[int(g.integers(len(WOOL)))], int(g.integers(1e5)))
                z += 2 * r + g.uniform(.0, .03)
            elif kind < .84:                                   # something folded, once
                n = int(g.integers(2, 4))
                for j in range(n):
                    b.plank((x - .12, y + .045 + .062 * j, z + .10), (x + .10, y + .045 + .062 * j, z + .10), .22 - .012 * j, .058, UP, 'wool:' + WOOL[int(g.integers(len(WOOL)))], 2, .022, wob=.10)
                z += .27
            else:
                b.jar((x, y + .018, z + .06), .070, .16, 'clay', 9, .6, .68)
                z += .20
    b.stop((x, 1.0, (z0 + z1) / 2), (.20, 1.0, (z1 - z0) / 2 + .03))
    # the basket the scarf ends in: long ago it was big enough
    b.basket((3.52, 0, 1.78), .33, .36, 14, rows=2)
    b.drum((3.52, .22, 1.78), .34, .24)
    for k, (dye, r, y) in enumerate((('blue', .27, .33), ('ochre', .23, .38), ('rose', .20, .43), ('sage', .14, .47))):      # loops of it lie in there
        t = np.linspace(0, TAU, 13)[:-1]
        b.ring(np.stack([np.cos(t) * r, .020 * np.sin(t * 2 + k), np.sin(t) * r * .9], 1) + v3(3.52 + .02 * k, y, 1.78 - .015 * k), .055, 6, 'wool:' + dye)
    b.lathe([(.12, .40), (.10, .47), (.001, .50)], 10, (3.55, 0, 1.76), 'wool:sage', .05)
    # a chest under the front window, a cushion on it, a hollow where one sits
    x0, x1, zf = 3.95, 5.05, D - .27
    # dye: a copper on a ring of stones, three jars of colour, all of it on the floor too
    c = v3(4.75, 0, -2.02)
    for k in range(7):
        a = TAU * k / 7 + .2
        o = v3(math.cos(a), 0, math.sin(a)) * .33
        b.box(c + o + UP * .10, (.13, .11, .085), 'fieldstone', -a + math.pi / 2, .02, .12)
    b.lathe([(.001, .13), (.22, .14), (.36, .24), (.40, .42), (.385, .56), (.43, .60), (.43, .615), (.375, .60), (.36, .52), (.001, .52)], 15, c, 'copper', .012)
    b.lathe([(.37, .535), (.001, .537)], 14, c, 'glaze:red', .0)
    b.tube([c + v3(.10, .40, .06), c + v3(-.30, 1.16, -.24)], [.022, .018], 6, 'wood')      # what one stirs it with
    b.drum(c + UP * .30, .43, .31)
    for x_, z_, r, h_, dye in ((3.92, -2.42, .17, .42, 'blue'), (3.52, -2.50, .14, .34, 'ochre'), (5.42, -2.38, .19, .46, 'leaf')):
        b.lathe([(.62 * r, 0), (.95 * r, h_ * .3), (r, h_ * .6), (.86 * r, h_ * .9), (.90 * r, h_), (.80 * r, h_), (.78 * r, h_ * .86), (.001, h_ * .86)], 11, (x_, 0, z_), 'clay', .015)
        b.lathe([(.80 * r, h_ * .875), (.001, h_ * .877)], 11, (x_, 0, z_), 'glaze:' + dye, 0)
        for k in range(3):                                     # what ran down outside
            a = g.uniform(0, TAU)
            o = v3(math.cos(a), 0, math.sin(a))
            b.tube([v3(x_, h_ * 1.0, z_) + o * r * .89, v3(x_, h_ * .75, z_) + o * r * .97, v3(x_, h_ * g.uniform(.3, .55), z_) + o * r * 1.0], [.012, .014, .006], 4, 'flour:' + dye)
        b.drum((x_, h_ / 2, z_), r, h_ / 2)
    for k in range(9):                                         # drops on the boards, all the way to the stick they hang on
        q = c + v3(g.uniform(-1.3, .2), 0, g.uniform(.5, 1.9))
        n, r = 7, g.uniform(.02, .06)
        t = np.linspace(0, TAU, n + 1)[:-1]
        e = q + np.stack([np.cos(t) * r * g.uniform(.7, 1.2, n), np.full(n, .0045), np.sin(t) * r * g.uniform(.7, 1.2, n)], 1)
        j = np.arange(n)
        b.tris(np.stack([np.repeat((q + UP * .0045)[None], n, 0), e[(j + 1) % n], e[j]], 1), np.zeros((n, 3, 2)) + .2, 'flour:' + ('red', 'blue', 'ochre')[k % 3])


def front(b):
    """under the front windows: a long chest one can sit on, hooks with hoods, a broom nobody uses"""
    for (x0, x1), dyes, seed in (((-2.95, -1.35), ('rose', 'sage'), 3),):
        z = D - .26
        b.box(((x0 + x1) / 2, .22, z), ((x1 - x0) / 2, .20, .23), 'wood', 0, .012, .03, seg=3)
        b.plank((x0 - .03, .445, z), (x1 + .03, .445, z), .51, .05, UP, 'warm', 3, .012, wob=.03)
        b.stop(((x0 + x1) / 2, .235, z), ((x1 - x0) / 2, .235, .25))
        for k, d in enumerate(dyes):
            s = Bag(seed + k)
            U, V = np.meshgrid(np.linspace(-1, 1, 8), np.linspace(-1, 1, 8))
            e = .075 * (1 - np.abs(U) ** 4) ** .6 * (1 - np.abs(V) ** 4) ** .6
            for q in (1, -1):
                P = np.stack([V * .23, .075 + q * e, U * .20], -1)
                s.grid(P, np.stack([P[..., 0], P[..., 2]], -1), 'wool:' + d, s.group(), flip=q < 0)
            b.take(s, place((x0 + .35 + .52 * k, .47, z - .01 + .02 * k), .1 - .3 * k) if k == 0 else place((x1 - .30, .56, z + .10), .2, -1.15))
    # beside the door: a board with three pegs, two hoods, and the bell that nobody hears
    for x0, x1 in ((-.55, .42),):
        b.plank((x0, 1.74, D - .02), (x1, 1.74, D - .02), .11, .035, (0, 0, 1), 'wood', 2, .008)
        for k, x in enumerate(np.linspace(x0 + .14, x1 - .14, 3)):
            b.tube([(x, 1.74, D - .03), (x, 1.765, D - .115)], [.016, .013], 5, 'warm')
    for x, dye, seed in ((-.41, 'brown', 1), (.28, 'blue', 2)):
        n = 9
        rows = []
        for y, w in ((.0, .030), (.07, .06), (.17, .10), (.30, .115), (.42, .13), (.56, .165), (.70, .175)):
            a = np.linspace(-.5, .5, n) * math.pi
            k = 1 + .10 * np.sin(a * 7 + seed) * step(.2, .5, y)
            rows.append([v3(x - math.sin(q) * w * f, 1.77 - y, D - .03 - math.cos(q) * w * .62 * f) for q, f in zip(a, k)])
        cloth(b, rows[::-1], 'wool:' + dye, False)
        b.tube([(x, 1.75, D - .06), (x + .02, 1.79, D - .10), (x + .07, 1.74, D - .12), (x + .085, 1.65, D - .12)], [.034, .032, .024, .008], 6, 'wool:' + dye)      # its tip flops over
    P = v3(2.26, .02, D - .16)
    b.tube([P + UP * .35, P + v3(.02, 1.35, .10)], .014, 5, 'warm')
    b.lathe([(.11, 0), (.095, .14), (.045, .32), (.022, .40)], 9, P, 'straw', .10, squash=(1., .55))
    # a mat of plaited straw to step on
    b.slab(rounded(.86, 1.84, 1.98, 2.62, .12, 3), .0, .018, 'straw', bev=.006)
    b.slab(rounded(.98, 1.72, 2.08, 2.52, .10, 3), .018, .022, 'straw:brown', bev=.003)
    # a bench of cushions under the right window
    x0, x1, z = 3.98, 5.02, D - .25
    b.box(((x0 + x1) / 2, .21, z), ((x1 - x0) / 2, .20, .22), 'wood', 0, .012, .03, seg=2)
    b.plank((x0 - .03, .435, z), (x1 + .03, .435, z), .49, .05, UP, 'warm', 2, .012, wob=.03)
    b.stop(((x0 + x1) / 2, .23, z), ((x1 - x0) / 2, .23, .24))
    ball(b, (4.25, .53, z), .075, 'pumpkin', 21), ball(b, (4.42, .52, z + .05), .062, 'sky', 22)


def light_and_air(b):
    m = [q for q in pieces() if q[0] == 'lamp'][0][2][:3, 3]
    b.lamps.append(Lamp(m, .74))
    lantern(b, (-2.35, 2.05, 1.05), 1.15, roof(-2.35, 1.05) - .10 - 2.05)
    b.lamps.append(Lamp((-2.35, 2.05, 1.05), .42))
    lantern(b, (3.70, 2.05, -.25), 1.15, roof(3.70, -.25) - .10 - 2.05)
    b.lamps.append(Lamp((3.70, 2.05, -.25), .62))
    for k, (x, z, t) in enumerate(((-.95, -2.62, 'leaf'), (-1.20, -2.60, 'amber'), (1.60, -2.62, 'leaf'), (1.82, -2.60, 'leaf'))):      # herbs that are said to help one sleep
        bundle(b, (x, 2.12 - .06 * (k % 2), z), .34, .10, t, k)


def room():
    b = Bag(17)
    b.lamps, b.doors = [], []
    shell(b), floor(b), stove(b), bed(b), chair(b), table(b), workshop(b), winding(b), front(b), scarf(b), light_and_air(b)
    for q, dye in zip(WINDOWS, ('rose', 'sage', 'ochre', 'blue')):
        curtain(b, *q, dye)
    return b

"""The clearing at night: ground, giant trunks, fir boughs, undergrowth, and the camp fire with everything around it.
   python place.py SCANS_DIR OUT_DIR
Shapes are in metres, Y up. Texture tiles are 2 m wide; a vertex colour carries (shade, second tile, third tile, seen by the fire)."""
import os
import sys

import numpy as np
from PIL import Image
from scipy.spatial import ConvexHull

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans
from sdfkit import Glb, Noise

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(21)
N1, N2 = Noise(2), Noise(17)
FIRE = np.array([2.35, 0., 2.75])
TILE = 2.


class Shape:
    """triangles with their own corners, so every face is flat"""
    def __init__(self):
        self.v, self.u, self.c = [], [], []

    def tri(self, p, uv, c):
        self.v.append(np.asarray(p, float)), self.u.append(np.asarray(uv, float)), self.c.append(np.asarray(c, float))

    def quad(self, p, uv, c):
        for k in ((0, 1, 2), (0, 2, 3)):
            self.tri([p[i] for i in k], [uv[i] for i in k], [c[i] for i in k])

    def put(self, glb, name, mat, smooth=0.):
        v, u, c = (np.concatenate(x) for x in (self.v, self.u, self.c))
        n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
        ok = np.linalg.norm(n, axis=1) > 1e-9
        keep = np.repeat(ok, 3)
        v, u, c, n = v[keep], u[keep], c[keep], n[ok]
        n = np.repeat(n / np.linalg.norm(n, axis=1, keepdims=True), 3, 0)
        t = np.arange(len(v)).reshape(-1, 3)
        glb.add(name, v, n, u, t, mat, colours=c)
        print('%-14s %5d triangles' % (name, len(t)))


def frame(d):
    d = np.asarray(d, float) / np.linalg.norm(d)
    a = np.cross(d, [0, 1, 0] if abs(d[1]) < .9 else [1, 0, 0])
    a /= np.linalg.norm(a)
    return a, np.cross(d, a), d


def tube(s, path, rad, sides=7, tile=1., colour=lambda p, t, a: (1, 0, 0, 1), rough=.06, ends=None, seed=0, turn=0.):
    """a bent stick; rad(t, angle) or a list of radii. `ends`: a Shape that gets the two cut faces"""
    path = np.asarray(path, float)
    g = np.random.default_rng(seed)
    wob = 1 + rough * (g.random((len(path), sides)) - .5) * 2
    dist = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    around = max(1, round(2 * np.pi * np.mean([rad[i] if not callable(rad) else rad(0.5, 0) for i in range(len(path))]) / tile * 4) / 4) if tile else 1
    rings, col = [], []
    a0, b0, _ = frame(path[1] - path[0])
    for i, p in enumerate(path):
        d = path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]
        d = d / np.linalg.norm(d)
        a0 = a0 - (a0 @ d) * d
        a0 /= np.linalg.norm(a0)
        b0 = np.cross(d, a0)
        ring, rc = [], []
        for k in range(sides):
            an = 2 * np.pi * k / sides + turn
            r = (rad(dist[i] / dist[-1], an) if callable(rad) else rad[i]) * wob[i, k]
            q = p + (a0 * np.cos(an) + b0 * np.sin(an)) * r
            ring.append(q), rc.append(colour(q, dist[i] / dist[-1], an))
        rings.append(ring), col.append(rc)
    for i in range(len(path) - 1):
        for k in range(sides):
            j = (k + 1) % sides
            u0, u1 = k / sides * around, (k + 1) / sides * around
            s.quad([rings[i][k], rings[i][j], rings[i + 1][j], rings[i + 1][k]],
                   [(u0, -dist[i] / tile), (u1, -dist[i] / tile), (u1, -dist[i + 1] / tile), (u0, -dist[i + 1] / tile)],
                   [col[i][k], col[i][j], col[i + 1][j], col[i + 1][k]])
    if ends is not None:
        for i, flip in ((0, True), (len(path) - 1, False)):
            r = np.array(rings[i])
            m = r.mean(0)
            size = np.linalg.norm(r - m, axis=1).max()
            uv = [(.5 + .47 * np.cos(2 * np.pi * k / sides), .5 + .47 * np.sin(2 * np.pi * k / sides)) for k in range(sides)]
            for k in range(sides):
                j = (k + 1) % sides
                t = [m, r[k], r[j]]
                w = [(.5, .5), uv[k], uv[j]]
                c = [(q[0] * .9, q[1] if soot(m) > .5 else 0, 0, q[3]) for q in (colour(m, float(not flip), 0), col[i][k], col[i][j])]
                if flip:
                    t, w, c = t[::-1], w[::-1], c[::-1]
                ends.tri(t, w, c)
    return rings


def stone(s, at, size, seed, tile=1., colour=lambda p, n: (1, 0, 0, 1), sink=.25, points=15):
    g = np.random.default_rng(seed)
    q = g.normal(size=(points, 3))
    q /= np.linalg.norm(q, axis=1, keepdims=True)
    q *= (.8 + .2 * g.random((points, 1)))
    q[:, 1] = np.maximum(q[:, 1], -.55)
    a = g.random() * 6.28
    R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    q = q * np.asarray(size) / 2 @ R.T
    q[:, 1] -= q[:, 1].min() + sink * size[1]
    q += at
    h = ConvexHull(q)
    m = q.mean(0)
    off = g.random(2)
    for f in h.simplices:
        p = q[f]
        n = np.cross(p[1] - p[0], p[2] - p[0])
        if n @ (p.mean(0) - m) < 0:
            p, n = p[::-1], -n
        n = n / np.linalg.norm(n)
        ax = np.abs(n).argmax()
        uv = [(x[[2, 0, 0][ax]] / tile + off[0], -x[[1, 2, 1][ax]] / tile + off[1]) for x in p]
        s.tri(p, uv, [colour(x, n) for x in p])


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ------------------------------------------------------------ where the trees stand
def trees():
    # the four that matter are placed by hand: two frame the cook's view, two stand behind the cart in the first picture
    out = [(3.75, 5.75, 1.42, .4, 0), (-3.3, 5.6, 1.25, 2.2, 1), (5.5, 1.35, 1.3, 1.1, 1), (3.1, -4.3, 1.45, 3.3, 0)]
    for i in range(400):
        a, r = rng.random() * 2 * np.pi, 5.4 + 11.5 * rng.random() ** .8
        x, z = np.cos(a) * r * 1.08, np.sin(a) * r
        size = .75 + .75 * rng.random() ** 1.5
        if z > 1.5 and abs(x + .6) < 1.7 + .1 * z:          # the travellers' path comes out of the fog straight ahead
            continue
        if np.hypot(x - FIRE[0], z - FIRE[2]) < 2.9 or np.hypot(x - .9, z - 6.8) < 2.6:
            continue
        if any(np.hypot(x - o[0], z - o[1]) < 1.5 + .9 * (size + o[2]) for o in out):
            continue
        out.append((x, z, size, rng.random() * 6.283, int(rng.integers(0, 2))))
        if len(out) == 34:
            break
    return out


TREES = trees()


def seen_by_fire(p):
    """0 where the cart or a trunk stands between the fire and the ground"""
    a, d = FIRE + [0, .55, 0], None
    d = p - a
    lo, hi = np.array([-1.62, .28, -.62]), np.array([1.62, .98, .62])
    with np.errstate(divide='ignore', invalid='ignore'):
        t0, t1 = (lo - a) / d, (hi - a) / d
    k0, k1 = np.nanmax(np.minimum(t0, t1)), np.nanmin(np.maximum(t0, t1))
    if k0 < k1 and k1 > 0 and k0 < .97:
        return .0
    for x, z, s, _, _ in TREES:
        q = np.array([x - a[0], z - a[2]])
        w = d[[0, 2]]
        t = np.clip(q @ w / (w @ w + 1e-9), 0, 1)
        if np.hypot(*(q - w * t)) < .55 * s and np.hypot(*(p[[0, 2]] - [x, z])) > .8 * s and t < .98:
            return .0
    return 1.


# ------------------------------------------------------------ ground
def height(x, z):
    r = np.hypot(np.maximum(np.abs(x) - 1.6, 0), z)
    f = min(1, np.hypot(x - FIRE[0], z - FIRE[2]) / 2.2)
    path = 1 - step(1.6, .6, abs(x + .5)) * step(1., 3., z)
    h = (N1.fbm(np.array([x + 40, 3., z + 40]), .33, 3) - .5) * 1.5 * step(2.6, 6.5, r) * step(.6, 1, f) * (.25 + .75 * path)
    for tx, tz, s, _, _ in TREES:
        h += .16 * s * np.exp(-(np.hypot(x - tx, z - tz) / (1.1 * s)) ** 2)
    return h


def ground():
    s = Shape()
    R = np.concatenate([np.linspace(0, 6, 17), 6 + np.cumsum(np.linspace(.45, 1.7, 12))])
    seg = 60
    P, C = {}, {}
    for i, r in enumerate(R):
        for k in range(seg):
            an = 2 * np.pi * (k + .5 * (i % 2)) / seg
            x, z = np.cos(an) * r, np.sin(an) * r
            if i:
                x, z = x + (rng.random() - .5) * .16, z + (rng.random() - .5) * .16
            p = np.array([x, height(x, z), z])
            q = np.array([x + 40, 5., z + 40])
            cart = np.hypot(max(abs(x) - 1.3, 0), max(abs(z) - .35, 0))
            shade = 1 - .72 * step(.7, .0, cart)
            near = 1.
            for tx, tz, ts, _, _ in TREES:
                near = min(near, .35 + .65 * step(.4 * ts, 1.5 * ts, np.hypot(x - tx, z - tz)))
            rr = np.hypot(x / 1.2, z) + 1.5 * (N1.fbm(q, .6, 3) - .5)
            path = abs(x + .5 + .4 * np.sin(z * .7)) + .8 * (N2.fbm(q, .8, 2) - .5)
            trod = max(step(3.5, 2.5, rr), step(1.4, .8, path) * step(0, 1.5, z), step(1.9, 1.2, np.hypot(x - FIRE[0], z - FIRE[2])))
            moss = step(.5, .62, N2.fbm(q, .75, 3)) * (1 - trod)
            P[i, k], C[i, k] = p, (shade * near, 1 - trod, moss, seen_by_fire(p + [0, .03, 0]))
    P0, C0 = np.array([0, 0, 0]), (.28, 0, 0, 0)
    uv = lambda p: (p[0] / TILE, p[2] / TILE)
    for i in range(len(R) - 1):
        for k in range(seg):
            j = (k + 1) % seg
            a, b, c, d = (i, k), (i, j), (i + 1, k), (i + 1, j)
            tris = [(a, c, d), (a, d, b)] if i % 2 == 0 else [(a, c, b), (b, c, d)]
            if i == 0:
                tris = [(a, c, d)]
            for t in tris:
                p = [P[x] if x[0] else P0 for x in t]
                if np.cross(p[1] - p[0], p[2] - p[0])[1] < 0:
                    p, t = p[::-1], t[::-1]
                s.tri(p, [uv(x) for x in p], [C[x] if x[0] else C0 for x in t])
    return s


# ------------------------------------------------------------ trunks as wide as a cart wheel
def trunk(kind):
    s = Shape()
    g = np.random.default_rng(5 + kind * 3)
    lobes = 5 + kind
    ph = g.random(3) * 6.28
    hs = np.array([-.25, -.04, .06, .17, .3, .46, .68, 1., 1.6, 2.6, 4., 6., 8.5, 11.5])
    lean = np.array([.05, .02]) * (1 if kind else -1.3)
    path = [np.array([lean[0] * h ** 1.3 if h > 0 else 0, h, lean[1] * h ** 1.3 if h > 0 else 0]) + ([.06 * np.sin(h * 1.1 + ph[2]), 0, .06 * np.cos(h * .9)] if h > .5 else 0) for h in hs]

    def rad(t, an):
        h = max(t * (hs[-1] - hs[0]) + hs[0], 0)
        root = np.exp(-h / .38)
        r = .52 * (1 - .045 * h) + .16 * np.exp(-h / 1.1)
        w = max(0, np.cos(an * lobes / 2 + ph[0])) ** 4 if lobes % 2 == 0 else max(0, np.cos((an * lobes + ph[0]) / 1)) ** 2
        r += root * (.12 + .62 * w * (.6 + .4 * np.sin(an * 2 + ph[1])))
        return r * (1 + .06 * np.sin(an * 7 + h * .6))

    def col(p, t, an):
        h = p[1]
        crease = np.hypot(p[0], p[2]) if h < .6 else 1
        shade = (.45 + .55 * step(-.05, .7, h)) * (.55 + .45 * step(.45, .75, crease))
        moss = step(1.5, -.1, h + .9 * np.sin(an + ph[1])) * .9 + .25 * (np.sin(an + ph[1]) > .4)
        return shade, moss, 0, 1

    tube(s, path, rad, 26, TILE, col, .035, seed=kind + 1)
    for k in range(5):                                       # broken stubs of old branches
        h, an = 1.7 + k * .75 + g.random() * .4, g.random() * 6.28
        d = np.array([np.cos(an), .25 + .3 * g.random(), np.sin(an)])
        a = np.array([lean[0] * h ** 1.3, h, lean[1] * h ** 1.3]) + d * .38
        L = .22 + .75 * g.random() ** 2
        tube(s, [a, a + d * L * .5 + [0, .02, 0], a + d * L + [0, -.05, 0]], [.075, .05, .012], 5, TILE, lambda p, t, an: (.6 + .3 * t, .1, 0, 1), .2, seed=k)
    return s


# ------------------------------------------------------------ the fire
def soot(p, n=None):
    d = np.hypot(p[0] - FIRE[0], p[2] - FIRE[2])
    face = 1. if n is None else step(-.2, .5, (FIRE - p)[[0, 2]] @ np.asarray(n)[[0, 2]] / max(d, .01))
    return step(.62, .36, d) * face


def fire_stones():
    s = Shape()
    n = 11
    for k in range(n):
        an = 2 * np.pi * k / n + rng.normal() * .07
        r = .60 + rng.normal() * .03
        w = np.array([.35 + .09 * rng.random(), .27 + .13 * rng.random(), .29 + .07 * rng.random()])
        at = FIRE + [np.cos(an) * r, 0, np.sin(an) * r]
        stone(s, at, w, 100 + k, 1., lambda p, nn: (.4 + .6 * step(-.02, .12, p[1]), soot(p, nn), .0, 1), .2, 16)
    return s


def logs():
    bark, ends = Shape(), Shape()
    char = lambda p, t, an: (.95, step(.42, .2, np.hypot(p[0] - FIRE[0], p[2] - FIRE[2])), 0, 1)
    for k, (an, L, r, y) in enumerate([(.3, .5, .055, .05), (1.7, .46, .048, .07), (2.9, .55, .06, .05), (4.1, .44, .05, .08), (5.3, .52, .052, .06)]):
        d = np.array([np.cos(an), 0, np.sin(an)])
        a, b = FIRE + d * L + [0, y, 0], FIRE + d * .03 + [0, y + .17, 0]
        tube(bark, [a, (a + b) / 2 + [0, .012, 0], b], [r, r * 1.04, r * .7], 7, 1., char, .1, ends, 200 + k)
    # the seat: a piece of a fallen tree, flattened on top by many evenings
    c = lambda p, t, an: ((.35 + .65 * step(0., .3, p[1])), .55 * step(.5, .9, N1(p + 9., 1.3)) , 0, 1)
    a, b = FIRE + [-.55, .19, 1.62], FIRE + [1.15, .2, 1.22]
    tube(bark, [a, a + (b - a) * .35 + [0, .02, 0], a + (b - a) * .7, b], [.23, .225, .215, .2], 11, 1., c, .05, ends, 210)
    # firewood by the cart, split pieces, the smaller ones on top
    base = np.array([1.98, 0, .1])
    for k, (y, z, r, L) in enumerate([(.075, -.3, .078, .5), (.07, -.13, .072, .46), (.08, .04, .082, .52), (.07, .215, .07, .47), (.2, -.215, .07, .45), (.195, -.05, .066, .5), (.205, .125, .072, .44), (.32, -.12, .062, .46), (.315, .04, .06, .42)]):
        a = base + [-L / 2 + rng.normal() * .02, y, z]
        b = a + [L, rng.normal() * .008, rng.normal() * .02]
        tube(bark, [a, b], [r, r * .96], 6, 1., lambda p, t, an: (.35 + .65 * step(0, .35, p[1]), 0, 0, 1), .13, ends, 220 + k, turn=rng.random())
    return bark, ends


def tripod():
    wood, rope, iron = Shape(), Shape(), Shape()
    top = FIRE + [0, 1.62, 0]
    for k in range(3):
        an = .55 + 2 * np.pi * k / 3
        foot = FIRE + [np.cos(an) * .92, -.06, np.sin(an) * .92]
        over = top + (top - foot) * (.12 + .04 * k) + [.03 * np.cos(an + 2), 0, .03 * np.sin(an + 2)]
        mid = foot + (top - foot) * .5 + [.03 * np.sin(k), .0, .03 * np.cos(k * 2)]
        side = np.array([np.cos(an + 1.57), 0, np.sin(an + 1.57)]) * .035
        tube(wood, [foot, mid, top + side, over + side], [.036, .032, .028, .02], 6, 1., lambda p, t, an: (1, .25 + .5 * step(.9, 1.5, p[1]), 0, 1), .1, seed=300 + k)
    for i in range(5):                                       # the lashing
        y = top[1] - .055 + i * .03
        ring = [np.array([top[0] + np.cos(a) * (.072 - .004 * abs(i - 2)), y + .012 * np.sin(a * 1 + i), top[2] + np.sin(a) * (.072 - .004 * abs(i - 2))]) for a in np.linspace(0, 2 * np.pi, 9)]
        tube(rope, ring, [.017] * 9, 4, .25, lambda p, t, an: (1, 0, 0, 1), .0)
    tube(rope, [top + [.06, .02, .03], top + [.085, -.1, .05], top + [.075, -.21, .06]], [.013, .012, .006], 4, .25, lambda p, t, an: (.9, 0, 0, 1), .0)
    # chain of long links
    y = top[1] - .08
    links = 7
    for i in range(links):
        d = np.array([1, 0, 0]) if i % 2 else np.array([0, 0, 1])
        L, w = .092, .021
        ring = [np.array([top[0], y - .037 - i * .078, top[2]]) + d * w * np.cos(a) + np.array([0, L / 2 * np.sin(a), 0]) for a in np.linspace(0, 2 * np.pi, 9)]
        tube(iron, ring, [.0075] * 9, 4, 1., lambda p, t, an: (1, 0, 0, 1), .0)
    # the cauldron: heavy, round, three feet, a bail to hang from
    hang = y - .037 - (links - 1) * .078 - .05
    C = np.array([FIRE[0], hang - .27, FIRE[2]])
    prof = [(0, -.185), (.095, -.178), (.165, -.135), (.2, -.06), (.198, .02), (.168, .085), (.158, .108), (.188, .128), (.19, .142), (.168, .142), (.15, .1), (.178, .02), (.12, -.06), (0, -.07)]
    n = 14
    for (r0, y0), (r1, y1) in zip(prof[:-1], prof[1:]):
        for k in range(n):
            a0, a1 = 2 * np.pi * k / n, 2 * np.pi * (k + 1) / n
            q = [C + [r0 * np.cos(a0), y0, r0 * np.sin(a0)], C + [r1 * np.cos(a0), y1, r1 * np.sin(a0)], C + [r1 * np.cos(a1), y1, r1 * np.sin(a1)], C + [r0 * np.cos(a1), y0, r0 * np.sin(a1)]]
            inner = y1 < .142 and (r0, y0) in prof[9:]
            sh = lambda y: (.25 if inner else 1., step(.0, -.15, y), 0, 1)
            s0, s1 = sh(y0), sh(y1)
            iron.quad(q[::-1] if False else q, [(k * .09, -y0), (k * .09, -y1), (k * .09 + .09, -y1), (k * .09 + .09, -y0)], [s0, s1, s1, s0])
    for k in range(3):
        an = 2 * np.pi * k / 3 + .4
        d = np.array([np.cos(an), 0, np.sin(an)])
        tube(iron, [C + d * .14 + [0, -.14, 0], C + d * .165 + [0, -.235, 0]], [.02, .013], 5, 1., lambda p, t, an: (.9, 1, 0, 1), .0)
    bail = [C + [.186 * np.cos(a), .12 + .2 * np.sin(a) ** .8 if 0 < a < np.pi else .12, 0] for a in np.linspace(0, np.pi, 11)]
    tube(iron, bail, [.0095] * 11, 5, 1., lambda p, t, an: (1, 0, 0, 1), .0)
    return wood, rope, iron


# ------------------------------------------------------------ leaves and boughs, put together from scanned leaves and needles
def leaf(name, box, sat, bright, tint=(1, 1, 1)):
    d = os.path.join(SCANS, name)
    c = Image.open(d + '/colour.jpg').convert('RGB')
    o = Image.open(d + '/opacity.jpg').convert('L')
    w = c.size[0]
    box = [int(k * w) for k in box]
    c = np.asarray(c.crop(box), float) / 255
    n = np.asarray(Image.open(d + '/normal_gl.jpg').convert('RGB').crop(box), float) / 255 * 2 - 1 if os.path.exists(d + '/normal_gl.jpg') else np.zeros_like(c) + [0, 0, 1]
    c = scans.grade(c * np.clip(.55 + .6 * (n @ scans.L), .35, 1.25)[..., None], sat, bright, tint)
    return Image.fromarray(np.concatenate([(c * 255).astype(np.uint8), np.asarray(o.crop(box))[..., None]], -1), 'RGBA')


def stamp(sheet, im, x, y, length, wide, deg, tone=1.):
    """im's own direction: the stalk is at the bottom middle, the tip on top; (x, y) = the stalk"""
    im = im.resize((max(1, int(wide)), max(1, int(length))), Image.LANCZOS)
    if tone != 1:
        a = np.asarray(im).astype(float)
        a[..., :3] *= tone
        im = Image.fromarray(a.clip(0, 255).astype(np.uint8), 'RGBA')
    big = Image.new('RGBA', (int(length) * 2 + 2,) * 2)
    big.paste(im, (big.size[0] // 2 - im.size[0] // 2, big.size[1] // 2 - im.size[1]))
    big = big.rotate(deg, Image.BICUBIC)
    sheet.alpha_composite(big, (max(0, int(x) - big.size[0] // 2), max(0, int(y) - big.size[1] // 2))) if x - big.size[0] // 2 >= 0 and y - big.size[1] // 2 >= 0 else paste(sheet, big, int(x) - big.size[0] // 2, int(y) - big.size[1] // 2)


def paste(sheet, im, x, y):
    im = im.crop((max(0, -x), max(0, -y), im.size[0], im.size[1]))
    sheet.alpha_composite(im, (max(0, x), max(0, y)))


def leaves():
    K = 4                                                     # drawn four times as large, then shrunk
    g = np.random.default_rng(4)
    needles = [leaf('leaves_pine-needles', b, .9, .95, (.42, .72, .42)).rotate(90, expand=True) for b in ((.02, .22, .56, .42), (.52, .08, .96, .16), (.58, .34, .98, .44), (.02, .81, .5, .9))]
    beech = [leaf('leaves_beech', b, .75, .75, (.85, .95, .8)) for b in ((.04, .0, .31, .325), (.38, .01, .62, .325), (.05, .34, .29, .66))]
    ivy = [leaf('leaves_ivy', b, .7, .72, (.95, 1., .85)) for b in ((.04, .01, .39, .33), (.6, .04, .89, .32), (.05, .36, .42, .69), (.6, .39, .92, .65), (.03, .68, .44, .99))]
    sheet = Image.new('RGBA', (512 * K, 256 * K))

    def twig(im, a, b, w, col=(58, 44, 32)):
        from PIL import ImageDraw
        ImageDraw.Draw(im).line([tuple(a), tuple(b)], fill=col + (255,), width=int(w))
    # fir bough, 256 x 128: the trunk is on the left
    im = Image.new('RGBA', (256 * K, 128 * K))
    for i in range(23):
        t = i / 22
        x, y = (6 + 214 * t) * K, (64 + 7 * np.sin(t * 3)) * K
        for side in (-1, 1):
            L = (54 * (1 - t) ** .75 + 9) * (.8 + .4 * g.random()) * K
            an = np.radians(28 + 22 * (1 - t) + g.normal() * 5)
            d = np.array([np.cos(an), side * np.sin(an)])
            e = np.array([x, y]) + d * L
            twig(im, (x, y), e, 1.6 * K)
            for q in range(int(L / (3.1 * K)) + 1):
                p = np.array([x, y]) + d * (q * 3.1 * K)
                for s2 in (-1, 1):
                    deg = -np.degrees(np.arctan2(d[1], d[0])) - 90 + s2 * (32 + 14 * g.random())
                    stamp(im, needles[g.integers(0, 4)], p[0], p[1], (9 + 5 * g.random()) * K, 5 * K, deg, .55 + .75 * g.random())
    twig(im, (0, 64 * K), (222 * K, 66 * K), 3.2 * K)
    sheet.paste(im, (0, 0))
    # fern frond, 128 x 64: the root is on the left
    im = Image.new('RGBA', (128 * K, 64 * K))
    twig(im, (0, 32 * K), (122 * K, 32 * K), 1.7 * K, (60, 62, 34))
    for i in range(24):
        t = i / 23
        x = (12 + 110 * t) * K
        L = (30 * np.sin(np.pi * min(1, .22 + .8 * t)) ** .8 + 2) * K
        for side in (-1, 1):
            stamp(im, beech[g.integers(0, 3)], x, 32 * K, L, 5.6 * K, -90 + side * (66 - 12 * t), .7 + .5 * g.random())
    sheet.paste(im, (0, 128 * K))
    # ivy, 128 x 128
    im = Image.new('RGBA', (128 * K, 128 * K))
    for i in range(70):
        a, r = g.random() * 6.28, 50 * g.random() ** .6
        stamp(im, ivy[g.integers(0, 5)], (64 + np.cos(a) * r) * K, (64 + np.sin(a) * r) * K, (13 + 9 * g.random()) * K, (13 + 8 * g.random()) * K, 180 + g.normal() * 40, .5 + .7 * i / 70)
    sheet.paste(im, (256 * K, 0))
    # dry grass, 128 x 64, standing
    im = Image.new('RGBA', (128 * K, 64 * K))
    dry = [leaf('leaves_pine-needles', b, .5, 1.05, (.95, .9, .7)).rotate(90, expand=True) for b in ((.02, .22, .56, .42), (.02, .5, .5, .74), (.02, .81, .5, .9))]
    for i in range(60):
        x = (64 + g.normal() * 17) * K
        stamp(im, dry[g.integers(0, 3)], x, 63 * K, (30 + 28 * g.random()) * K, (9 + 6 * g.random()) * K, -(x / K - 64) * .8 + g.normal() * 9, .5 + .6 * g.random())
    sheet.paste(im, (128 * K, 128 * K))
    a = np.asarray(sheet).astype(float) / 255
    H, W = 256, 512
    a = a.reshape(H, K, W, K, 4)
    al = a[..., 3].mean((1, 3))
    rgb = (a[..., :3] * a[..., 3:]).sum((1, 3)) / np.maximum(a[..., 3].sum((1, 3)), 1e-6)[..., None]
    from scipy import ndimage
    on = al > .38
    near = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True)
    rgb = rgb[near[0], near[1]]
    Image.fromarray((np.concatenate([rgb, on[..., None]], -1) * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'leaves.png'), optimize=True)


def card(s, spine, wide, box, bend=0., shade=(1, 1)):
    """a strip along `spine` that shows box (x0, y0, x1, y1) of the leaves' sheet, folded a little along its middle"""
    spine = np.asarray(spine, float)
    x0, y0, x1, y1 = box
    n = len(spine)
    for i in range(n - 1):
        t0, t1 = i / (n - 1), (i + 1) / (n - 1)
        rows = []
        for k, t in ((i, t0), (i + 1, t1)):
            d = spine[min(k + 1, n - 1)] - spine[max(k - 1, 0)]
            side = np.cross(d / np.linalg.norm(d), [0, 1, 0])
            side /= max(np.linalg.norm(side), 1e-6)
            rows.append([spine[k] - side * wide / 2 + [0, -bend, 0], spine[k], spine[k] + side * wide / 2 + [0, -bend, 0]])
        u0, u1 = x0 + (x1 - x0) * t0, x0 + (x1 - x0) * t1
        c0, c1 = ((shade[0] + (shade[1] - shade[0]) * t, 0, 0, 1) for t in (t0, t1))
        ym = (y0 + y1) / 2
        s.quad([rows[0][0], rows[1][0], rows[1][1], rows[0][1]], [(u0, y0), (u1, y0), (u1, ym), (u0, ym)], [c0, c1, c1, c0])
        s.quad([rows[0][1], rows[1][1], rows[1][2], rows[0][2]], [(u0, ym), (u1, ym), (u1, y1), (u0, y1)], [c0, c1, c1, c0])


def bough():
    s = Shape()
    card(s, [(0, 0, 0), (.8, .1, 0), (1.6, .0, .03), (2.5, -.42, .05)], 1.3, (0, 0, .5, .5), .16, (.5, 1.))
    return s


def fern():
    s = Shape()
    g = np.random.default_rng(8)
    for k in range(7):
        a, L = 6.283 * k / 7 + g.normal() * .2, .62 + .25 * g.random()
        d = np.array([np.cos(a), 0, np.sin(a)])
        card(s, [d * .02, d * L * .4 + [0, .34 * L + .12, 0], d * L * .78 + [0, .36 * L + .1, 0], d * L * 1.15 + [0, .12, 0]], .34, (0, .5, .25, .75), .03, (.35, 1.))
    return s


def grass():
    s = Shape()
    for a in (.2, 1.3, 2.3):
        d = np.array([np.cos(a), 0, np.sin(a)]) * .42
        s.quad([-d, d, d + [0, .46, 0], -d + [0, .46, 0]], [(.25, .75), (.5, .75), (.5, .5), (.25, .5)], [(.3, 0, 0, 1)] * 2 + [(1, 0, 0, 1)] * 2)
    return s


def rocks():
    """a few boulders at the edge, half sunk, mossy on top"""
    s = Shape()
    for k, (x, z, w) in enumerate([(-3.6, 1.1, .62), (-3.95, .55, .36), (3.9, .9, .8), (4.45, 1.5, .5), (-2.6, -3.3, .7), (1.6, -3.7, .5), (.95, 5.3, .55), (-2.3, 4.0, .34)]):
        stone(s, np.array([x, height(x, z), z]), np.array([w, w * .72, w * .85]), 400 + k, 2., lambda p, n: (.4 + .6 * step(0, .3, p[1]), step(.35, .8, n[1]) * .8, 0, seen_by_fire(p + n * .05)), .3, 20)
    return s


leaves()
g = Glb()
mat = {n: g.material(n) for n in ('Ground', 'Bark', 'Leaves', 'Stone', 'Wood', 'Ends', 'Rope', 'Iron')}
ground().put(g, 'Ground', mat['Ground'])
for k in (0, 1):
    trunk(k).put(g, 'Trunk_%d' % k, mat['Bark'])
bough().put(g, 'Bough', mat['Leaves'])
fern().put(g, 'Fern', mat['Leaves'])
grass().put(g, 'Grass', mat['Leaves'])
rocks().put(g, 'Rocks', mat['Stone'])
fire_stones().put(g, 'Fire_Stones', mat['Stone'])
b, e = logs()
b.put(g, 'Logs', mat['Bark']), e.put(g, 'Log_Ends', mat['Ends'])
w, r, i = tripod()
w.put(g, 'Tripod', mat['Wood']), r.put(g, 'Rope', mat['Rope']), i.put(g, 'Cauldron', mat['Iron'])


# ------------------------------------------------------------ many of a kind: the game draws each kind in one go
def mat4(x, y, z, turn=0., size=1., tip=0.):
    c, s_ = np.cos(turn), np.sin(turn)
    ry = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
    rz = np.array([[np.cos(tip), -np.sin(tip), 0], [np.sin(tip), np.cos(tip), 0], [0, 0, 1]])
    m = np.eye(4)
    m[:3, :3], m[:3, 3] = ry @ rz * size, (x, y, z)
    return m


count = dict(Bough=0, Fern=0, Grass=0)


def many(kind, m):
    g.again('%s_AT_%d' % (kind, count[kind]), kind, m)
    count[kind] += 1


for i, (x, z, s, a, k) in enumerate(TREES):
    y0 = height(x, z)
    g.again('Trunk_%d_AT_%d' % (k, i), 'Trunk_%d' % k, mat4(x, y0, z, a, s))
    r = np.hypot(x, z)
    if r > 14:
        continue
    lean = np.array([.05, .02]) * (1 if k else -1.3)
    for b in range(11 if r < 10 else 7):
        h = 2.9 / s + b * (.62 if r < 10 else .9) + rng.random() * .3
        q = np.array([lean[0] * h ** 1.3, lean[1] * h ** 1.3]) * s
        q = q[0] * np.cos(a) + q[1] * np.sin(a), -q[0] * np.sin(a) + q[1] * np.cos(a)
        many('Bough', mat4(x + q[0], y0 + h * s, z + q[1], rng.random() * 6.283, .8 + .55 * rng.random(), -.12 - .25 * rng.random()))


def free(x, z):
    """room for undergrowth: off the path, off the trodden middle, not in a trunk"""
    r = np.hypot(x / 1.25, z)
    if r < 3.1 or (z > 0 and abs(x + .5) < 1.25) or np.hypot(x - FIRE[0], z - FIRE[2]) < 2.1 or np.hypot(x - .9, z - 6.8) < 1.5:
        return False
    return all(np.hypot(x - t[0], z - t[1]) > .75 * t[2] for t in TREES)


while count['Fern'] < 34:                                     # ferns keep to the feet of the trunks
    t = TREES[rng.integers(0, len(TREES))]
    a, r = rng.random() * 6.283, (.95 + .9 * rng.random()) * t[2]
    x, z = t[0] + np.cos(a) * r, t[1] + np.sin(a) * r
    if np.hypot(x, z) < 12 and free(x, z):
        many('Fern', mat4(x, height(x, z) - .03, z, rng.random() * 6.283, .7 + .6 * rng.random()))
while count['Grass'] < 60:
    a, r = rng.random() * 6.283, 3.2 + 6 * rng.random()
    x, z = np.cos(a) * r * 1.2, np.sin(a) * r
    if free(x, z):
        many('Grass', mat4(x, height(x, z) - .03, z, rng.random() * 6.283, .7 + .7 * rng.random()))
g.save(os.path.join(OUT, 'place.glb'))

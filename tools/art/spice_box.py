"""The box that fills the mortar's bowls again: a small carrier of wood with a round bar to hold it by, and in it ten little linen bags, each with something
else in it, a lemon and an open little jug of its juice. (No flask: a green one with a cork looked like wine.) What lies in the bags looks like what lies in the bowls (colours: game/mortar/crush.gd).
   python3 tools/art/spice_box.py SCANS_DIR game/mortar/art       -> box.glb, box.png
Spice_Box_Empty: poured out, the bags slack and dark inside. Metres, Y up, zero is the middle of its underside. The bar runs along X."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans
from sdfkit import Glb, Noise
from solids import Part

SCANS, OUT = sys.argv[1:3]
GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../game/')
SIZE = 256
N = Noise(4)
V = lambda *a: np.array(a, float)
X, Z, HIGH, T = .145, .056, .044, .0065                     # half as long, half as deep, how high, how thick its boards are
BAR, R = .112, .0085                                        # how high the bar is, and how thick
BAG = .0222
# x, z, what: two rows that don't stand in line with each other. The lemon and its juice have their own place at one end
ROW = [(-.1150 + .0460 * i, -.0235) for i in range(6)] + [(-.0920 + .0460 * i, .0235) for i in range(4)]
LEMON, JUG = (.0845, .0220, .0265, 1.45), (.1180, .0265)     # x, y, z and which way it points; x, z
WOOD, END, LINEN, PEEL = (2, 2, 148, 44), (154, 2, 44, 44), (202, 2, 52, 52), (202, 58, 52, 40)
WHAT = ['pepper', 'walnut', 'sumac', 'bulgur', 'cumin', 'chickpea', 'sesame', 'chili', 'saffron', 'cardamom']
TILE = {k: (2 + 50 * (i % 4), 50 + 50 * (i // 4), 46, 46) for i, k in enumerate(WHAT + ['clay', 'juice'])}


def spot(box, u, v):
    x, y, w, h = box
    return np.stack(np.broadcast_arrays((x + .5 + np.clip(u, 0, 1) * (w - 1)) / SIZE, (y + .5 + np.clip(v, 0, 1) * (h - 1)) / SIZE), -1)


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def board(p, a, b, along, seed, shade=lambda y: 1.):
    """a box from a to b. `along`: the axis its grain runs"""
    g = np.random.default_rng(seed)
    a, b = np.minimum(a, b), np.maximum(a, b)
    off = g.uniform(0, 1, 2)
    for ax in range(3):
        for s in (0, 1):
            u, v = [k for k in range(3) if k != ax]
            if v == along:
                u, v = v, u
            q = []
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                c = np.zeros(3)
                c[ax] = (a, b)[s][ax]
                c[u] = (a, b)[i][u]
                c[v] = (a, b)[j][v]
                q.append(c)
            n = np.cross(q[1] - q[0], q[2] - q[0])
            if n[ax] * (1 if s else -1) < 0:
                q = q[::-1]
            box = END if ax == along else WOOD
            lu, lv = (b - a)[u], (b - a)[v]
            fu, fv = min(1., lu / (2 * X)), min(1., lv / .088)
            U = [spot(box, off[0] * (1 - fu) + fu * (c[u] - a[u]) / max(lu, 1e-6), off[1] * (1 - fv) + fv * (c[v] - a[v]) / max(lv, 1e-6)) for c in q]
            C = [[shade(c) * (1. if ax != 1 or s else .6), 0, 0, 1] for c in q]
            p.flat([[q[0], q[1], q[2]], [q[0], q[2], q[3]]], [[U[0], U[1], U[2]], [U[0], U[2], U[3]]], [[C[0], C[1], C[2]], [C[0], C[2], C[3]]])


def gable(p, x, s):
    """the end board: as deep as the box below, it gets narrow on top and carries the bar"""
    line = [(-Z, .0), (Z, .0), (Z, HIGH + .003), (.0230, .088), (.0170, .1180), (.0095, .1255), (-.0095, .1255), (-.0170, .1180), (-.0230, .088), (-Z, HIGH + .003)]
    line = np.array(line)
    mid = V(0, .05)
    for side in (1, -1):
        xx = x + side * T * .55
        for i in range(len(line)):
            a, b = line[i], line[(i + 1) % len(line)]
            t = [V(xx, mid[1], mid[0]), V(xx, a[1], a[0]), V(xx, b[1], b[0])]
            n = np.cross(t[1] - t[0], t[2] - t[0])
            if n[0] * side < 0:
                t = [t[0], t[2], t[1]]
            inside = side != s
            p.flat([t], [[spot(WOOD, .06 + c[1] / .1255 * .44 + (.45 if s > 0 else 0), .5 + c[2] / (2 * Z) * .96) for c in t]],
                   [[[(.38 + .62 * smooth(.030, .060, c[1])) if inside else (.72 + .28 * smooth(0, .03, c[1])), 0, 0, 1] for c in t]])
    for i in range(len(line)):
        a, b = line[i], line[(i + 1) % len(line)]
        q = [V(x - T * .55, a[1], a[0]), V(x + T * .55, a[1], a[0]), V(x + T * .55, b[1], b[0]), V(x - T * .55, b[1], b[0])]
        n = np.cross(q[1] - q[0], q[2] - q[0])
        m = (q[0] + q[2]) / 2 - V(x, .05, 0)
        if n @ m < 0:
            q = q[::-1]
        U = [spot(END, .1 + .2 * (c[0] > x), .1 + .8 * (c[1] + c[2] + Z) / .25) for c in q]
        C = [[.6 if c[1] < .001 else .95, 0, 0, 1] for c in q]
        p.flat([[q[0], q[1], q[2]], [q[0], q[2], q[3]]], [[U[0], U[1], U[2]], [U[0], U[2], U[3]]], [[C[0], C[1], C[2]], [C[0], C[2], C[3]]])


def round_(p, line, at, box, shade, sides, wob=0., seed=0., tile=1., v=(0., 1.)):
    """turned on an upright line: (how far out, how high)"""
    line = np.array(line, float)
    an = np.arange(sides + 1) * 2 * math.pi / sides
    w = 1 + wob * (np.sin(3 * an + seed) + .7 * np.sin(5 * an + seed * 2.3))
    w[-1] = w[0]
    P = np.stack([line[:, :1] * np.cos(an) * w, np.repeat(line[:, 1:2], sides + 1, 1), line[:, :1] * np.sin(an) * w], -1)
    P[:, -1] = P[:, 0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    U = spot(box, 1 - np.abs(1 - 2 * ((an / 2 / math.pi * tile) % 1.0001))[None], v[0] + (v[1] - v[0]) * (L / L[-1])[:, None])
    C = np.ones(P.shape[:2] + (4,)) * [1, 0, 0, 1]
    C[..., 0] = np.array([shade(r, y) for r, y in line])[:, None]
    p.grid(P + V(at[0], 0, at[1]), U, C, flip=True)


def heap(p, at, r, y, up, box, seed, sides=10):
    """what lies in a bag: a little hill, seen from above. Without `up` it is a liquid: quite flat, or the ink draws crossed lines on it"""
    an = np.arange(sides + 1) * 2 * math.pi / sides
    rs = np.array([1., .72, .38, .0])
    P = np.stack([rs[:, None] * r * np.cos(an), np.repeat((y + up * (1 - rs ** 2))[:, None], sides + 1, 1) + (.0012 if up else 0.) * np.sin(an * 3 + seed) * np.sin(rs * 3)[:, None], rs[:, None] * r * np.sin(an)], -1)
    P[:, -1] = P[:, 0]
    U = spot(box, .5 + .5 * rs[:, None] * np.cos(an + seed), .5 + .5 * rs[:, None] * np.sin(an + seed))
    C = np.ones(P.shape[:2] + (4,)) * [1, 0, 0, 1]
    C[0, :, 0] = .55
    p.grid(P + V(at[0], 0, at[1]), U, C, flip=True)


def inside(p, at, line, box):
    """the wall of an empty bag or jug seen from above, and its floor"""
    round_(p, line + [(.0, line[-1][1])], at, box, lambda r, y: .10 + .30 * smooth(.016, .050, y), 10)


def lemon(p, at, way, seed):
    """a body turned on its long side, with a small tip at each end"""
    line = np.array([(.0, -.0305), (.0038, -.0292), (.0062, -.0262), (.0120, -.0222), (.0176, -.0130), (.0196, .0), (.0178, .0130), (.0124, .0216), (.0060, .0258), (.0034, .0285), (.0, .0298)])
    an = np.arange(13) * math.pi / 6
    P = np.stack([line[:, 1:2].repeat(13, 1), line[:, :1] * np.cos(an), line[:, :1] * np.sin(an)], -1)
    P[:, -1] = P[:, 0]
    c, s_ = math.cos(way), math.sin(way)
    lift = .12 * (seed - 1)
    B = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]]) @ np.array([[math.cos(lift), -math.sin(lift), 0], [math.sin(lift), math.cos(lift), 0], [0, 0, 1]])
    P = P * .86 @ B.T + at
    U = spot(PEEL, np.abs(1 - an / math.pi)[None], ((line[:, 1] + .0305) / .0603)[:, None])
    C = np.ones(P.shape[:2] + (4,)) * [1, 0, 0, 1]
    C[..., 0] = .42 + .58 * smooth(.020, .050, P[..., 1])
    p.grid(P, U, C)


def box(full=True):
    p = Part()
    dark = lambda c: .55 + .45 * smooth(.0, .020, c[1])
    board(p, V(-X, 0, -Z), V(X, .006, Z), 0, 1, lambda c: .30 if c[1] > .003 else .6)
    for s in (-1, 1):
        for k, (lo, hi) in enumerate(((.001, .0205), (.0225, HIGH))):      # two boards on each side, a gap between them
            board(p, V(-X - .001, lo, s * Z), V(X + .001, hi, s * (Z - T)), 0, 5 + k + 3 * s, dark)
        gable(p, s * (X - T), s)
    an = np.arange(9) * math.pi / 4
    xs = [-X - .012, -X - .0105, -X * .5, 0., X * .5, X + .0105, X + .012]
    rs = [R * .72, R, R * .95, R * 1.04, R * .97, R, R * .72]
    P = np.array([[(x, BAR + r * math.cos(a), r * math.sin(a)) for a in an] for x, r in zip(xs, rs)])
    U = spot(WOOD, np.linspace(0, 1, len(xs))[:, None], .08 + .30 * np.abs(1 - an / math.pi)[None])
    C = np.ones(P.shape[:2] + (4,)) * [1, 0, 0, 1]
    C[..., 0] = .62 + .38 * smooth(-.9, .5, np.cos(an))[None]
    p.grid(P, U, C)
    for k, s in ((0, -1), (-1, 1)):
        m = V(xs[k], BAR, 0)
        for i in range(8):
            t = [m, P[k, i], P[k, i + 1]]
            if np.cross(t[1] - t[0], t[2] - t[0])[0] * s < 0:
                t = [t[0], t[2], t[1]]
            p.flat([t], [[spot(END, .5 + (c[1] - BAR) / R * .2, .5 + c[2] / R * .2) for c in t]], [[[.9, 0, 0, 1]] * 3])
    g = np.random.default_rng(3)
    for i, (x, z) in enumerate(ROW):
        at = (x + g.uniform(-.0008, .0008), z + g.uniform(-.0008, .0008))
        h = g.uniform(-.0015, .0035)
        line = [(BAG * .98, .014), (BAG * 1.0, .030), (BAG * .90, .0415 + h), (BAG * .87, .0455 + h), (BAG * 1.02, .0500 + h), (BAG * 1.01, .0535 + h), (BAG * .90, .0540 + h), (BAG * .80, .0490 + h)]
        round_(p, line, at, LINEN, lambda r, y: .40 + .60 * smooth(.020, .048, y) if y < .0538 + h or r > BAG * .95 else .8, 10, .025, i * 1.9, 2.)
        if full:
            heap(p, at, BAG * .86, .0488 + h, .0075, TILE[WHAT[i]], i * 2.1)
        else:
            inside(p, at, [(BAG * .80, .0490 + h), (BAG * .84, .034), (BAG * .74, .014)], LINEN)
    if full:
        lemon(p, V(*LEMON[:3]), LEMON[3], 1)
    line = [(.0130, .0062), (.0175, .016), (.0192, .028), (.0172, .040), (.0140, .0475), (.0162, .0545), (.0150, .0552), (.0128, .0490), (.0138, .0440)]
    round_(p, line, JUG, TILE['clay'], lambda r_, y: .45 + .55 * smooth(.012, .045, y) if r_ > .0139 or y > .05 else .5, 10)
    if full:
        heap(p, JUG, .0137, .0462, .0, TILE['juice'], 0.)
    else:
        inside(p, JUG, [(.0138, .0440), (.0170, .030), (.0120, .009)], TILE['clay'])
    return p


def lin(c):
    c = np.asarray(c, float)
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def seen(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-6) ** (1 / 2.4) - .055)


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)]) / 255.


# what, its picture of grains, how many dots of it, two colours
LOOK = dict(pepper=('round', 74, '58463a', '33281f'), walnut=('chickpeas', 52, 'c2a674', '8a6a3c'), sumac=('round', 104, '6c2a2c', '43191c'), bulgur=('round', 92, 'd2a257', 'b58238'), cumin=('grains', 120, '9a7845', '6e5330'),
            chickpea=('chickpeas', 66, 'e2c48c', 'd0ac6c'), sesame=('round', 128, 'e2cb98', 'cbb078'), chili=('grains', 54, '84321e', '581c12'), saffron=('grains', 150, '93431f', '64240f'), cardamom=('grains', 60, '98a368', '707c44'))


def paint():
    img = np.zeros((SIZE, SIZE, 3)) + [.16, .12, .09]
    def grid(b):
        v, u = (np.mgrid[:b[3], :b[2]] + .5) / np.array([b[3], b[2]]).reshape(2, 1, 1)
        return u, v
    def region(b, c):
        img[b[1]:b[1] + b[3], b[0]:b[0] + b[2]] = np.clip(c, 0, 1)
    def even(c, bright, much):
        g = (c @ [.3, .59, .11])[..., None]
        return c * (1 + much * (g / g.mean() - 1)) / g.mean() * bright
    oak = scans.Scan(os.path.join(SCANS, 'wood_beam-rough'), .80, .80, (1.08, .92, .74))
    u, v = grid(WOOD)
    region(WOOD, even(oak.at(v * .42 + .2, u * .95), .40, .5))
    u, v = grid(END)
    region(END, even(oak.at(v * .3 + .5, u * .3), .44, .4))
    cloth = scans.Scan(os.path.join(SCANS, 'cloth_burlap-dense'), .55, 1., (1.02, .97, .88))
    u, v = grid(LINEN)
    region(LINEN, even(cloth.at(u * .5, v * .5), .60, .7) * (1 - .10 * np.cos(u * 2 * math.pi * 5))[..., None])
    u, v = grid(PEEL)
    q = np.stack([u * 6, 0 * u, v * 6], -1)
    n = N(q, 1.) * .5 + N(q, 5.) * .5
    region(PEEL, rgb('d2a832') * (.80 + .36 * n[..., None]) * (1 - .30 * smooth(.16, .0, np.minimum(v, 1 - v)))[..., None])
    for k, a, b in (('clay', '9a5f3c', '7a4629'), ('juice', 'e6dc9c', 'd8cb80')):      # as the jug for it on the mortar's table
        u, v = grid(TILE[k])
        q = np.stack([u * 5, 0 * u, v * 5], -1)
        n = (N(q, 1.) * .6 + N(q, 4.) * .4)[..., None]
        region(TILE[k], rgb(a) * n + rgb(b) * (1 - n))
    for k, (pic, px, a, b) in LOOK.items():
        g = np.array(Image.open(GAME + f'grains/{pic}.png').convert('RGB').resize((256, 256))).astype(float) / 255
        t = TILE[k]
        g = np.array(Image.fromarray((np.tile(g, (2, 2, 1))[40:40 + px * 2, 40:40 + px * 2] * 255).astype(np.uint8)).resize((t[2], t[3]), Image.LANCZOS)).astype(float) / 255 if px * 2 <= 256 else \
            np.array(Image.fromarray((np.tile(g, (2, 2, 1))[:px * 2, :px * 2] * 255).astype(np.uint8)).resize((t[2], t[3]), Image.LANCZOS)).astype(float) / 255
        own = np.modf(g[..., 1] * 31.7)[0][..., None]
        c = (lin(rgb(a)) * own + lin(rgb(b)) * (1 - own)) * (.20 + 1.0 * g[..., :1])
        region(t, seen(c))
    return img


if __name__ == '__main__':
    Image.fromarray((paint() * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'box.png'), optimize=True)
    glb = Glb()
    box().put(glb, 'Spice_Box', glb.material('box'))
    box(False).put(glb, 'Spice_Box_Empty', glb.material('box'))
    glb.save(os.path.join(OUT, 'box.glb'))

"""What travelers bring down the road: bundles in cloth, tied with rope, each with something of what is in it sticking out; the wooden sign with the
number on it, the little flag that shows where a thing will stand, and the bowl's place on every bundle.
   python3 tools/art/gifts.py SCANS_DIR game/evening/art
Shapes in centimetres, saved in metres, Y up, zero on the ground in the middle. Every bundle is two pieces, <name> and <name>_Rope; its numbers go to
gifts.json: bowl (where the bowl stands on it), half and high (its size).
Nothing here may look like a cross: ropes only run side by side, wheels are plain discs without spokes, the sign has one post that ends under it."""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans  # noqa: E402
from sdfkit import Glb, Noise, bake, box, cone, ellipsoid, mesh, normals_of, occlusion, picture, smin, sphere, step, unwrap  # noqa: E402

SCANS, OUT = sys.argv[1:3]
ONLY = sys.argv[3:]
N, M = Noise(3), Noise(8)
V3 = lambda *a: np.array(a, float)

base = lambda w=29, d=19, h=10: (lambda p: box(p, (0, h, 0), (w, h, d), 4.))
egg = lambda c, r: (lambda p: ellipsoid(p, c, r))
rod = lambda a, b, r, r2=None: (lambda p: cone(p, a, b, r, r2 or r))


def can(c, r, h, k=2.):
    """a round thing that stands, k: how round its edges are"""
    def f(p):
        q = np.stack([np.hypot(p[..., 0] - c[0], p[..., 2] - c[2]) - r + k, np.abs(p[..., 1] - c[1]) - h + k], -1)
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - k
    return f


def hoop(c, r, n):
    """the upper part of an iron ring that leans back a little, in n pieces; the rest of it is under the cloth"""
    at = [(c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2] - .16 * r * math.sin(a)) for a in (math.radians(-42 + 264 * i / n) for i in range(n + 1))]
    return [(tuple(1.06 * p - .06 * q for p, q in zip(a, b)), b, 1.1, 1.1, 'iron') for a, b in zip(at, at[1:])]


# name: inside (what the cloth hangs over), soft (how far it spans from one to the next), ropes (x of every ring), neck (or a ring round a sack's neck: x, z, y),
#       sticks (what looks out: from, to, thick, thick at the end, wood or iron), wheels, cloth (scan, saturation, brightness, tint), bowl (x, z, or on the ground)
CLOTH = {
    'red': ('cloth_wool-herringbone', .7, .82, (1.02, .56, .46)), 'blue': ('cloth_wool-coat', .25, .95, (.62, .80, 1.04)), 'green': ('cloth_canopy-heavy', .45, .66, (.80, .92, .66)),
    'sand': ('cloth_linen', .8, .74, (1.08, .94, .72)), 'brown': ('cloth_felt-dirty', .8, .84, (1.06, .82, .60)), 'burlap': ('cloth_burlap-dense', .9, .86, (1.05, .92, .72)),
    'mustard': ('cloth_canopy-coarse', .7, .66, (1.10, .84, .46)), 'gray': ('cloth_wool-coat', .4, .92, (.92, .92, .90)),
}
WHAT = {
    'Kettle': dict(inside=[base(), egg((-11, 31, 0), (14, 12, 13)), rod((-22, 30, 0), (-35, 43, 0), 3.6, 2.4), egg((-11, 47, 0), (8, 7, 8)), egg((-11, 56, 0), (3, 3, 3))], soft=5, ropes=[3, 25], cloth='red'),
    'Mortar': dict(inside=[base(), rod((-11, 26, 0), (-11, 38, 0), 9, 15)], soft=6, ropes=[4, 25], cloth='gray', sticks=[((-9, 38, 1), (-1, 65, 7), 2.4, 3.1, 'wood')]),
    'Manqal': dict(inside=[base(27, 15, 8), (lambda p: box(p, (0, 24, 0), (31, 9, 14), 2.))], soft=5, ropes=[-16, 22], cloth='mustard',
                   sticks=[((-20, 34 + i % 2, z), (-47 - 2 * (i % 3), 40 + 1.5 * (i % 2), z * 1.15), .75, .75, 'iron') for i, z in enumerate((-9, -4.5, .5, 5, 9))]),
    'Pan': dict(inside=[base(26, 18, 9), (lambda p: ellipsoid((p - V3(-10, 34, 0)) @ np.array([[.94, .34, 0], [-.34, .94, 0], [0, 0, 1]]).T, (0, 0, 0), (6, 19, 18)))], soft=5, ropes=[4, 21], cloth='blue',
                sticks=[((-14, 48, 0), (-26, 74, 0), 1.7, 2.3, 'iron')]),
    'Flour': dict(inside=[egg((-7, 21, 0), (21, 23, 17)), rod((-8, 42, 0), (-8, 47, 0), 6, 4.6), egg((-8, 55, 0), (9, 4.5, 8)), base(24, 15, 5)], soft=7, neck=(-8, 0, 48.5, 4.8), cloth='burlap', dust=1., bowl=(27, -6, 0)),
    'Saj': dict(inside=[base(27, 20, 6), egg((-3, 12, 0), (27, 21, 21))], soft=6, ropes=[-14, 14], cloth='green', sticks=[((-24, 9, 10), (-46, 13, 12), 1.5, 1.7, 'wood'), ((-24, 9, 5), (-45, 11, 5), 1.5, 1.7, 'wood')]),
    'Rice': dict(inside=[can((8, 10, 0), 21, 10), egg((-15, 28, 0), (12, 17, 13)), rod((-15, 44, 0), (-15, 48, 0), 5, 4), egg((-15, 54, 0), (7, 4, 6)), base(24, 16, 6)], soft=5, ropes=[0, 20], cloth='sand'),
    'Masgouf': dict(inside=[base(27, 17, 8), (lambda p: ellipsoid((p - V3(-8, 32, 3)) @ np.array([[1, 0, 0], [0, .94, .34], [0, -.34, .94]]).T, (0, 0, 0), (19, 19, 4)))], soft=5, ropes=[6, 23], cloth='blue',
                    sticks=hoop((-3, 32, -8), 27, 14) + hoop((-3, 32, -11.5), 27, 14)),      # the iron ring the fish stands in, both halves of it
    'Spit': dict(inside=[base(26, 17, 9), egg((-8, 27, 0), (18, 13, 13))], soft=6, ropes=[-20, 5, 21], cloth='brown',
                 sticks=[((-49, 37, 5), (45, 25, 5), 1.0, 1.0, 'iron'), ((45, 25, 5), (47, 13, 5), 1.0, 1.0, 'iron'), ((47, 13, 5), (56, 12, 5), 1.0, 1.3, 'wood')]),
    'Oven': dict(inside=[base(32, 23, 10), egg((-4, 26, 0), (28, 27, 23)), rod((-14, 44, 0), (-15, 60, 0), 7, 6)], soft=6, ropes=[-24, 14], cloth='red', wheels=[(-6, 11, 25, 12), (-6, 11, -25, 12)]),
    'Sack': dict(inside=[egg((-6, 14, 0), (17, 16, 14)), rod((-4, 28, 0), (-3, 32, 0), 5, 4), egg((-2, 38.5, 0), (7, 4, 6.5)), base(17, 11, 4)], soft=6, neck=(-3, 0, 32.5, 4.3), cloth='burlap', bowl=(23, -3, 0)),
    'Crate': dict(inside=[(lambda p: box(p, (0, 12, 0), (21, 12, 16), 2.5)), egg((-10, 25, 3), (8, 6, 8))], soft=5, ropes=[-14, 13], cloth='green', bowl=(4, 0)),
}


def cloth_over(name):
    d = WHAT[name]
    seed = sum(map(ord, name))

    def f(p):
        out = None
        for g in d['inside']:
            a = g(p)
            out = a if out is None else smin(out, a, d['soft'])
        out = out - 1.2
        q = p + seed * 3.7
        out = out - 1.9 * (N.fbm(q * V3(.13, .035, .13), 1., 3) - .5) * step(0, 9, p[..., 1]) - 1.5 * (M.fbm(q * V3(.24, .02, .24), 1., 2) - .5) * (1 - step(5, 26, p[..., 1]))
        for x in d.get('ropes', []):
            out = out + 1.5 * np.exp(-((p[..., 0] - x) / 2.0) ** 2) * step(-1, 4, p[..., 1])
        if 'neck' in d:
            r = np.hypot(p[..., 0] - d['neck'][0], p[..., 2])
            out = out - .8 * np.cos(np.arctan2(p[..., 2], p[..., 0] - d['neck'][0]) * 7 + seed) * np.exp(-((p[..., 1] - d['neck'][2] - 3) / 8.) ** 2) * step(2, 5, r)
        return np.maximum(out, -p[..., 1] + .02 * r0)
    r0 = 1.
    return f


def ring(points, r, n=4):
    P = np.asarray(points, float)
    v, t, u = [], [], []
    m = len(P)
    for i in range(m):
        w = P[(i + 1) % m] - P[i - 1]
        w /= np.linalg.norm(w)
        s = np.cross(w, V3(.123, .31, .94))
        s /= np.linalg.norm(s)
        q = np.cross(s, w)
        for k in range(n):
            v.append(P[i] + r * (math.cos(k * math.tau / n) * s + math.sin(k * math.tau / n) * q))
            u.append((k / n * .5, i * .5))
    for i in range(m):
        for k in range(n):
            a, b, c, e = i * n + k, i * n + (k + 1) % n, ((i + 1) % m) * n + k, ((i + 1) % m) * n + (k + 1) % n
            t += [[a, b, c], [b, e, c]]
    v, t = np.array(v), np.array(t)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    mid = np.repeat(P, 2 * n, 0)
    if (f * (v[t].mean(1) - mid)).sum() < 0:
        t = t[:, ::-1]
    return v, t, np.array(u)


def stick(a, b, r, r2, n=6):
    a, b = V3(*a), V3(*b)
    w = (b - a) / np.linalg.norm(b - a)
    s = np.cross(w, V3(.1, .9, .4) if abs(w[1]) < .8 else V3(1, 0, .2))
    s /= np.linalg.norm(s)
    q = np.cross(s, w)
    v, u, t = [], [], []
    for j, (c, rr) in enumerate([(a, r), (b, r2)]):
        for k in range(n + 1):
            g = k * math.tau / n
            v.append(c + rr * (math.cos(g) * s + math.sin(g) * q)), u.append((.04 + .92 * k / n, .06 + .70 * j))
    for k in range(n):
        t += [[k, k + 1, n + 1 + k], [k + 1, n + 2 + k, n + 1 + k]]
    for j, c in enumerate([a, b]):
        o = len(v)
        for k in range(n):
            g = k * math.tau / n
            v.append(c + [r, r2][j] * (math.cos(g) * s + math.sin(g) * q)), u.append((.5 + .4 * math.cos(g), .90 + .07 * math.sin(g)))
        t += [[o, o + k + 1, o + k] if j else [o, o + k, o + k + 1] for k in range(1, n - 1)]
    return np.array(v), np.array(t), np.array(u)


def flat_normals(v, t, u):
    """every side its own corners, unless they meet softly"""
    t = t.copy()
    mid = v.mean(0)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, t[:, k], f)
    return v, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), u, t


def out(v, t, c):
    """faces look away from the line through c"""
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (f * (v[t].mean(1) - c)).sum() < 0:
        t = t[:, ::-1]
    return t


S, COLS = 128, 4
ROWS = (len(WHAT) + COLS - 1) // COLS
W, H = S * COLS, S * ROWS + 32
sheet = np.zeros((H, W, 3))
# the last strip: wood, iron, a wheel's boards, the sign's edge
strip = S * ROWS
tile = lambda n, w, sat, br, tint, crop=None: np.asarray(__import__('PIL.Image', fromlist=['Image']).fromarray((np.clip(scans.grade(scans.read(os.path.join(SCANS, n), crop), sat, br, tint), 0, 1) * 255).astype(np.uint8)).resize((w, 32)), float) / 255
sheet[strip:, 0:64] = tile('wood_beam-rough', 64, .8, 1.05, (1.05, .92, .76))
sheet[strip:, 64:128] = tile('iron_worn-dark', 64, .4, 1.0, (1., .95, .9))
sheet[strip:, 128:256] = tile('wood_planks-old-dark', 128, .8, 1.15, (1.05, .93, .78))
sheet[strip:, 256:512] = tile('wood_oiled-worn-table', 256, .8, 1.2, (1.04, .95, .82))
AREA = dict(wood=(0, 64), iron=(64, 64), wheel=(128, 128), sign=(256, 256))


def on_strip(u, what):
    x, w = AREA[what]
    return np.stack([(x + 1 + np.clip(u[:, 0], 0, 1) * (w - 2)) / W, (strip + 1 + np.clip(u[:, 1], 0, 1) * 30) / H], -1)


g = Glb()
g.material('Bundle'), g.material('Rope')
info = {}
for i, (name, d) in enumerate(WHAT.items()):
    if ONLY and name not in ONLY:
        continue
    f = cloth_over(name)
    v, t = mesh(f, (-44, -2, -30), (40, 72, 30), 1.0, 640 if name not in ('Sack', 'Crate') else 440)      # with its underside: on a back one sees that
    v[:, 1] = np.maximum(v[:, 1], 0)
    n = normals_of(f, v, .4)
    m, idx, uv = unwrap(v, t, 2, S)
    v, n = v[m], n[m]
    ao = occlusion(f, v, n, 5.)
    scan = scans.Scan(os.path.join(SCANS, CLOTH[d['cloth']][0]), *CLOTH[d['cloth']][1:], size=192)

    def paint(at):
        p, q = at['p'], at['n']
        c = scan.on(p, q, 1 / 30.)
        c = c * (.42 + .58 * at['ao'])[:, None]
        fold = N.fbm((p + sum(map(ord, name)) * 3.7) * V3(.13, .035, .13), 1., 3)
        c = c * (.80 + .42 * np.clip((fold - .32) / .36, 0, 1))[:, None]
        mud = 1 - step(0, 9, p[:, 1] + 5 * (N(p * .2) - .5))
        c = c * (1 - .45 * mud)[:, None] + V3(.10, .075, .05) * (.45 * mud)[:, None]
        for x in d.get('ropes', []):                                         # it is worn and dark under the rope
            c = c * (1 - .42 * np.exp(-((p[:, 0] - x) / 1.7) ** 2))[:, None]
        if d.get('dust'):
            w = np.clip(step(38, 56, p[:, 1]) * 1.2 + .7 * step(.62, .8, M.fbm(p * .16, 1., 2)), 0, 1) * .75
            c = c * (1 - w)[:, None] + V3(.86, .82, .74) * w[:, None] * (.55 + .45 * at['ao'])[:, None]
        return c
    x0, y0 = (i % COLS) * S, (i // COLS) * S
    sheet[y0:y0 + S, x0:x0 + S] = bake(S, uv, idx, dict(p=v, n=n, ao=ao), paint)
    UV = (uv * S + [x0, y0]) / [W, H]
    VV, NN, TT = [v], [n], [idx]
    k = len(v)
    for a, b, r, r2, what in d.get('sticks', []):
        sv, st, su = stick(a, b, r, r2)
        st = out(sv, st, (V3(*a) + V3(*b)) / 2)
        sv, sn, su, st = flat_normals(sv, st, su)
        VV.append(sv), NN.append(sn), TT.append(st + k)
        UV = np.concatenate([UV, on_strip(su, what)])
        k += len(sv)
    for x, y, z, r in d.get('wheels', []):
        s = 1 if z > 0 else -1
        a = np.arange(13) * math.tau / 13
        rim = lambda zz, rr: np.stack([x + rr * np.cos(a), y + rr * np.sin(a), np.full(13, zz)], -1)
        sv = np.concatenate([rim(z + s * 1.6, r), rim(z + s * 1.6, r), rim(z - s * 1.6, r), [[x, y, z + s * 1.6]]])
        su = np.concatenate([np.stack([.5 + .46 * np.cos(a), .5 + .46 * np.sin(a)], -1), np.stack([a / 7, a * 0 + .02], -1), np.stack([a / 7, a * 0 + .2], -1), [[.5, .5]]])
        st = [[39, j, (j + 1) % 13] for j in range(13)] + [q for j in range(13) for q in ([13 + j, 26 + j, 13 + (j + 1) % 13], [13 + (j + 1) % 13, 26 + j, 26 + (j + 1) % 13])]
        st = np.array(st)
        st = np.concatenate([out(sv, st[:13], V3(x, y, z)), out(sv, st[13:], V3(x, y, z))])
        sv[:, 1] = np.maximum(sv[:, 1], 0)
        sv, sn, su, st = flat_normals(sv, st, su)
        VV.append(sv), NN.append(sn), TT.append(st + k)
        UV = np.concatenate([UV, on_strip(su, 'wheel')])
        k += len(sv)
    VV, NN, TT = np.concatenate(VV), np.concatenate(NN), np.concatenate(TT)
    g.add(name, VV / 100, NN, UV, TT, 0)

    # the rope: rings that lie on the cloth, and a knot with two ends on the cooks' side
    rv, rt, ru, k = [], [], [], 0

    def add(q):
        global k
        rv.append(q[0]), rt.append(q[1] + k), ru.append(q[2])
        k += len(q[0])

    def march(c, w, far=60.):
        """from inside c along w to where the cloth ends"""
        h = np.linspace(0, far, 1200)
        s = f(c + w * h[:, None])
        inside = np.where(s < 0)[0]
        return c + w * (h[inside[-1]] if len(inside) else 0.)
    knots = []
    for x in d.get('ropes', []):
        c = V3(x, 8, 0)
        P = []
        for a in np.arange(18) * math.tau / 18:
            w = V3(0, math.cos(a), math.sin(a))
            q = march(c, w)
            if q[1] < .6:
                q = V3(x, .5, q[2])
            P.append(q + w * .45)
        add(ring(P, .95))
        knots.append(march(V3(x, 8, 0), V3(0, .62, -.78)) + V3(0, .6, -.8))
    if 'neck' in d:
        nx, nz, ny, nr = d['neck']
        for dy in (0, 1.5):
            P = [march(V3(nx, ny + dy, nz), V3(math.cos(a), 0, math.sin(a))) + V3(math.cos(a), 0, math.sin(a)) * .3 for a in np.arange(14) * math.tau / 14]
            add(ring(P, .8))
        knots.append(march(V3(nx, ny, nz), V3(0, 0, -1)) + V3(0, .4, -.9))
    for q in knots:
        b, e, u = stick(q + V3(.3, 1.0, 0), q + V3(-.2, -1.3, -.2), 1.5, 1.8)           # round, so that rope and knot never look like a cross
        add((b, out(b, e, q), u))
        for s in (-1, 1):
            z = march(q + V3(s * 2.5, -9, 9), V3(0, 0, -1))[2] - .5
            b, e, u = stick(q + V3(s * .8, -.6, .0), V3(q[0] + s * 2.6, q[1] - 9, min(z, q[2] + 1)), .75, .6, 5)
            add((b, out(b, e, b.mean(0)), u))
    a = np.concatenate(rv), np.concatenate(rt), np.concatenate(ru)
    a = (a[0], a[1], a[2])
    vv, nn, uu, tt = flat_normals(a[0], a[1], a[2])
    # rings may be wound the wrong way round: look outwards from their own line
    g.add(name + '_Rope', vv / 100, nn, uu, tt, 1)
    if len(d.get('bowl', ())) == 3:
        bowl = [d['bowl'][0], 0., d['bowl'][1]]
    else:
        bx, bz = d.get('bowl', (15 if name != 'Manqal' else 6, 0))
        h = np.arange(70, 0, -.1)
        at = [f(np.stack([np.full_like(h, bx + ox), h, np.full_like(h, bz + oz)], -1)) for ox in (-3, 0, 3) for oz in (-3, 0, 3)]
        bowl = [bx, float(np.mean([h[np.where(s < 0)[0][0]] for s in at])) - .2, bz]
    lo, hi = v.min(0), v.max(0)
    info[name] = dict(bowl=[round(q / 100, 4) for q in bowl], knot=[round(float(q) / 100, 4) for q in knots[0]], half=[round(float(max(hi[0], -lo[0])) / 100, 3), round(float(max(hi[2], -lo[2])) / 100, 3)], high=round(float(hi[1]) / 100, 3))
    print(name, len(TT), 'and', len(tt), 'triangles', info[name])

# the sign: one board on one post, a number on both sides (its picture is drawn in the game), and the flag
def quads(name, faces, mat):
    v, u, t = [], [], []
    for q, w in faces:
        o = len(v)
        v += [V3(*c) for c in q]
        u += w
        t += [[o, o + 1, o + 2], [o, o + 2, o + 3]]
    v, u, t = np.array(v), np.array(u, float), np.array(t)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    n = np.repeat((n / np.linalg.norm(n, axis=1, keepdims=True))[::2], 4, 0)
    g.add(name, v / 100, n, u, t, mat)


w, y0, y1, z = 8.5, 14., 26., .7
quads('Sign', [([(w, y1, z * s), (-w, y1, z * s), (-w, y0, z * s), (w, y0, z * s)][::s], [(0 if s < 0 else 1, 0), (1 if s < 0 else 0, 0), (1 if s < 0 else 0, 1), (0 if s < 0 else 1, 1)][::s]) for s in (-1, 1)], 0)
ed = [(.02, .1), (.98, .1), (.98, .3), (.02, .3)]
E = lambda q: on_strip(np.array(q, float), 'sign').tolist()
side = [([(-w, y1, -z), (-w, y1, z), (w, y1, z), (w, y1, -z)], E(ed)), ([(-w, y0, z), (-w, y0, -z), (w, y0, -z), (w, y0, z)], E(ed)),
        ([(w, y1, z), (w, y0, z), (w, y0, -z), (w, y1, -z)], E(ed)), ([(-w, y1, -z), (-w, y0, -z), (-w, y0, z), (-w, y1, z)], E(ed))]
b, e, u = stick((0, -6, 0), (0, y0, 0), .9, .8)
b, bn, u, e = flat_normals(b, out(b, e, V3(0, 4, 0)), u)
v_, u_, t_ = [], [], []
for q, uu in side:
    o = len(v_)
    v_ += [V3(*c) for c in q]
    u_ += uu
    t_ += [[o, o + 1, o + 2], [o, o + 2, o + 3]]
v_, u_, t_ = np.array(v_), np.array(u_), np.array(t_)
nn = np.cross(v_[t_[:, 1]] - v_[t_[:, 0]], v_[t_[:, 2]] - v_[t_[:, 0]])
nn = np.repeat((nn / np.linalg.norm(nn, axis=1, keepdims=True))[::2], 4, 0)
g.add('Post', np.concatenate([v_, b]) / 100, np.concatenate([nn, bn]), np.concatenate([u_, on_strip(u, 'wood')]), np.concatenate([t_, e + len(v_)]), 0)
# a rag on a stick: three sided, so nobody sees anything else in it
b, e, u = stick((0, 0, 0), (0, 96, 0), 1.1, .8)
b, bn, u, e = flat_normals(b, out(b, e, V3(0, 30, 0)), u)
g.add('Pole', b / 100, bn, on_strip(u, 'wood'), e, 0)
cols = 6
fv, fu, ft = [], [], []
for s in (1, -1):
    for i in range(cols + 1):
        x = i / cols
        for j in (0, 1):
            fv.append(V3(.6 + 32 * x, 94 - 11 * x if j == 0 else 72 + 9.0 * x, .05 * s)), fu.append(((.15 + .7 * x) * S / W, (.2 + .5 * j) * S / H))
    o = 0 if s == 1 else 2 * (cols + 1)
    for i in range(cols):
        a, b_, c, e_ = o + 2 * i, o + 2 * i + 1, o + 2 * i + 2, o + 2 * i + 3
        ft += [[a, b_, c], [b_, e_, c]] if s == 1 else [[a, c, b_], [b_, c, e_]]
fv, fu, ft = np.array(fv), np.array(fu), np.array(ft)
fn = np.repeat(V3(0, 0, 1)[None], len(fv), 0)
fn[len(fv) // 2:] *= -1
g.add('Rag', fv / 100, fn, fu, ft, 0)
picture(os.path.join(OUT, 'gifts.png'), sheet)
g.save(os.path.join(OUT, 'gifts.glb'))
json.dump(info, open(os.path.join(OUT, 'gifts.json'), 'w'), separators=(',', ':'))

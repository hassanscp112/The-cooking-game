"""For buying in the village: the small leather purse, the slate for prices, a plain wooden tag for a station, the cloth that closes a honey pot, and the
little brass bell on its iron spring that rings when something is paid (Bell: zero is where it hangs, Bell_Stand: zero is the counter, the bell hangs at 0 | 14.4 | 0).
   python3 tools/art/market.py SCANS_DIR game/market/art
Shapes in centimetres, saved in metres, Y up. The purse stands on the ground, its mouth on top. Slate and tag: their middle is zero, their faces look along Z, and what stands
on a slate can be read from both sides (its picture is drawn in the game, see Stall.chalk)."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans  # noqa: E402
from sdfkit import Glb, Noise, bake, box, cone, ellipsoid, mesh, normals_of, occlusion, picture, smin, step, unwrap  # noqa: E402

SCANS, OUT = sys.argv[1:3]
N = Noise(5)
V3 = lambda *a: np.array(a, float)
S = 128



def pouch(p):
    """a full bag, drawn together under its open mouth"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(z, x)
    f = ellipsoid(p, (0, 4.3, 0), (4.7, 4.5, 4.2))
    f = smin(f, cone(p, (0, 7.0, 0), (0, 9.3, 0), 2.6, 1.75), 1.4)
    f = smin(f, cone(p, (0, 10.2, 0), (0, 11.6, 0), 1.75, 2.9), .9)
    folds = np.cos(a * 9 + .8 * np.sin(y)) * .22 * step(5.0, 9.5, y) + .14 * np.cos(a * 5 + 1.) * step(8, 1.5, 0 * y + 6 - y)
    f = f - folds - .5 * (N.fbm(p * V3(.35, .2, .35), 1., 3) - .5)
    f = f + .28 * np.exp(-((y - 9.6) / .45) ** 2)                      # the cord lies in there
    f = np.maximum(f, y - 12.2 - .35 * np.cos(a * 9))
    hole = cone(p, (0, 10.9, 0), (0, 14.5, 0), 1.2, 3.1)               # one looks into it a little
    return np.maximum(np.maximum(f, -hole), -y)


g = Glb()
g.material('Market')
sheet = np.zeros((S * 2, S * 2, 3))
v, t = mesh(pouch, (-7, -1, -7), (7, 14, 7), .22, 620)
v[:, 1] = np.maximum(v[:, 1], 0)
n = normals_of(pouch, v, .1)
m, idx, uv = unwrap(v, t, 2, S)
v, n = v[m], n[m]
ao = occlusion(pouch, v, n, 1.6)
skin = scans.Scan(os.path.join(SCANS, 'leather_worn-dark'), .95, 1.45, (1.12, .90, .70), size=192)


def paint(at):
    p, q = at['p'], at['n']
    c = skin.on(p, q, 1 / 9.)
    c = c * (.40 + .60 * at['ao'])[:, None]
    a = np.arctan2(p[:, 2], p[:, 0])
    c = c * (1 - .30 * step(.2, .9, np.cos(a * 9 + .8 * np.sin(p[:, 1])) * -1) * step(6, 9.5, p[:, 1]))[:, None]
    seam = np.exp(-((np.abs(p[:, 0]) - .05) / .16) ** 2) * (p[:, 2] < 0) * (p[:, 1] < 8.6)
    c = c * (1 - .5 * seam)[:, None]
    inside = (p[:, 1] > 10.2) & (np.hypot(p[:, 0], p[:, 2]) < 2.0 + .2 * (p[:, 1] - 10.2))
    return np.where(inside[:, None], c * .35, c)


sheet[:S, :S] = bake(S, uv, idx, dict(p=v, n=n, ao=ao), paint)


def cord():
    """round its neck twice, with a knot and two ends in front"""
    R, r, k = [], [], 0
    vs, ts, us = [], [], []
    for y in (9.35, 9.95):
        P = [V3(1.86 * math.cos(b), y + .12 * math.sin(2 * b), 1.86 * math.sin(b)) for b in np.arange(12) * math.tau / 12]
        for i, c in enumerate(P):
            w = P[(i + 1) % 12] - P[i - 1]
            w /= np.linalg.norm(w)
            s = np.cross(w, V3(0, 1, 0))
            for j in range(4):
                b = j * math.tau / 4
                vs.append(c + .30 * (math.cos(b) * s + math.sin(b) * V3(0, 1, 0)))
                us.append((j / 4, i / 3))
        for i in range(12):
            for j in range(4):
                a, b, c, e = k + i * 4 + j, k + i * 4 + (j + 1) % 4, k + (i + 1) % 12 * 4 + j, k + (i + 1) % 12 * 4 + (j + 1) % 4
                ts += [[a, c, b], [b, c, e]]
        k = len(vs)
    for a, b, r in [((.0, 9.7, 2.0), (.1, 9.6, 2.5), .55), ((-.3, 9.4, 2.4), (-1.5, 6.1, 4.3), .22), ((.3, 9.4, 2.4), (1.0, 6.9, 4.2), .22)]:
        a, b = V3(*a), V3(*b)
        w = (b - a) / np.linalg.norm(b - a)
        s = np.cross(w, V3(.2, .3, .9))
        s /= np.linalg.norm(s)
        q = np.cross(s, w)
        for e in (a - w * .1, b + w * .1):
            for j in range(5):
                vs.append(e + r * (math.cos(j * math.tau / 5) * s + math.sin(j * math.tau / 5) * q))
                us.append((j / 5, float(e is not a)))
        for j in range(5):
            ts += [[k + j, k + (j + 1) % 5, k + 5 + j], [k + (j + 1) % 5, k + 5 + (j + 1) % 5, k + 5 + j]]
        ts += [[k + 5, k + 5 + j, k + 6 + j] for j in range(1, 4)]
        k = len(vs)
    vs, ts = np.array(vs), np.array(ts)
    return vs, ts, np.array(us)


def outwards(v, t, mid):
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    c = v[t].mean(1)
    flip = (f * (c - mid(c))).sum(1) < 0
    t = t.copy()
    t[flip] = t[flip][:, ::-1]
    return t


def normals(v, t):
    n = np.zeros_like(v)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for i in range(3):
        np.add.at(n, t[:, i], f)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


cv, ct, cu = cord()
# rings: away from their own middle line; sticks: away from theirs
ring_n = 2 * 12 * 4
line = lambda c: np.stack([1.86 * c[:, 0] / np.hypot(c[:, 0], c[:, 2]), np.where(c[:, 1] > 9.65, 9.95, 9.35), 1.86 * c[:, 2] / np.hypot(c[:, 0], c[:, 2])], -1)
is_ring = (ct < ring_n).all(1)
ct[is_ring] = outwards(cv, ct[is_ring], line)
for o in range(ring_n, len(cv), 10):
    own = ((ct >= o) & (ct < o + 10)).all(1)
    ct[own] = outwards(cv, ct[own], lambda c, o=o: np.broadcast_to(cv[o:o + 10].mean(0), c.shape))
cloth = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'cloth_burlap-dense'), (0, 0, .2, .2)), .8, 1.05, (1.08, .95, .76)), 32)
sheet[S:S + 32, :32] = cloth
cuv = np.stack([(1 + np.clip(cu[:, 0], 0, 1) * 30) / (S * 2), (S + 1 + (cu[:, 1] % 1.0) * 30) / (S * 2)], -1)
g.add('Pouch', np.concatenate([v, cv]) / 100, np.concatenate([n, normals(cv, ct)]), np.concatenate([uv * S / (S * 2), cuv]), np.concatenate([idx, ct + len(v)]), 0)
print('Pouch', len(idx) + len(ct))


def cloth(p):
    """tied over the rim of the honey pot, zero is the ground the pot stands on"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a, r = np.arctan2(z, x), np.hypot(x, z)
    skirt = 5.35 + 1.5 * np.clip((9.9 - y) / 1.6, 0, 1) ** 1.3 * (1 + .16 * np.cos(a * 11 + .6)) - .22 * np.exp(-((y - 10.0) / .35) ** 2)
    top = 11.35 + .45 * np.clip(1 - (r / 5.2) ** 2, 0, 1) + .12 * np.cos(a * 5 + 2.) * np.clip(r / 5., 0, 1)
    f = np.maximum(r - skirt, y - top)
    f = np.maximum(f, 8.35 + .25 * np.cos(a * 11 + .6) - y)
    return np.maximum(f, -np.maximum(r - skirt + .35, y - top + .5))


cv2, ct2 = mesh(cloth, (-8, 7.5, -8), (8, 12.6, 8), .2, 520)
cn2 = normals_of(cloth, cv2, .1)
m, idx, uv = unwrap(cv2, ct2, 2, 96)
cv2, cn2 = cv2[m], cn2[m]
ao = occlusion(cloth, cv2, cn2, 1.2)
linen = scans.Scan(os.path.join(SCANS, 'cloth_linen'), .8, .86, (1.10, .96, .74), size=192)
twine = lambda p: np.exp(-((p[:, 1] - 10.0) / .32) ** 2)


def paint_cloth(at):
    c = linen.on(at['p'], at['n'], 1 / 12.) * (.42 + .58 * at['ao'])[:, None]
    k = np.clip(twine(at['p']) * 1.4, 0, 1)[:, None]
    return c * (1 - k) + k * V3(.30, .21, .12) * (.8 + .4 * N.fbm(at['p'] * 3.1, 1., 2))[:, None]


sheet[S:S + 96, S:S + 96] = bake(96, uv, idx, dict(p=cv2, n=cn2, ao=ao), paint_cloth)
g.add('Cloth', cv2 / 100, cn2, (uv * 96 + S) / (S * 2), idx, 0)
print('Cloth', len(idx))


def board(name, w, h, d, face, edge, corner=0.):
    """a flat board with cut corners. face(x, y, side) -> uv; edge(i, j) -> uv"""
    c = corner
    ring = [(-w + c, h), (w - c, h), (w, h - c), (w, -h + c), (w - c, -h), (-w + c, -h), (-w, -h + c), (-w, h - c)] if c else [(-w, h), (w, h), (w, -h), (-w, -h)]
    vs, us, ts, ns = [], [], [], []
    for s in (1, -1):
        o = len(vs)
        for x, y in ring:
            vs.append(V3(x, y, s * d)), ns.append(V3(0, 0, s)), us.append(face(x * s / w, y / h))
        for i in range(1, len(ring) - 1):
            ts.append([o, o + i + 1, o + i] if s < 0 else [o, o + i, o + i + 1])
    k = len(ring)
    for i in range(k):
        a, b = ring[i], ring[(i + 1) % k]
        o = len(vs)
        nn = V3(b[1] - a[1], -(b[0] - a[0]), 0) * -1
        nn /= np.linalg.norm(nn)
        for (x, y), e in ((a, 0), (b, 1)):
            for z, f in ((d, 0), (-d, 1)):
                vs.append(V3(x, y, z)), ns.append(nn), us.append(edge(e, f))
        ts += [[o, o + 1, o + 2], [o + 1, o + 3, o + 2]]
    vs, ns, us, ts = np.array(vs), np.array(ns), np.array(us, float), np.array(ts)
    f = np.cross(vs[ts[:, 1]] - vs[ts[:, 0]], vs[ts[:, 2]] - vs[ts[:, 0]])
    flip = (f * ns[ts[:, 0]]).sum(1) < 0
    ts[flip] = ts[flip][:, ::-1]
    g.add(name, vs / 100, ns, us, ts, 0)
    print(name, len(ts))


board('Slate', 7.2, 5.1, .45, lambda x, y: (.5 + .5 * x, .5 - .5 * y), lambda e, f: (.02, .1 + .5 * e))
wood = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'wood_oiled-worn-table')), .8, 1.15, (1.05, .95, .80)), S)
y, x = np.mgrid[0:S, 0:S] / (S - 1.)
rim = np.minimum(np.minimum(x, 1 - x) * 1.45, np.minimum(y, 1 - y))
hole = np.hypot((x - .5) * 1.45, y - .15)
wood = wood * (.62 + .38 * step(0, .06, rim))[..., None] * (1 - .8 * (1 - step(.035, .055, hole)))[..., None]
sheet[:S, S:] = wood
at = lambda u, w: ((S + 1 + u * (S - 2)) / (S * 2), (1 + w * (S - 2)) / (S * 2))
board('Tag', 5.6, 3.9, .55, lambda x, y: at(.5 + .5 * x, .5 - .5 * y), lambda e, f: at(.1 + .8 * e, .90 + .06 * f), 1.0)
def turned(line, seg, about=(0, 0, 0)):
    """a line of [out, up] turned round Y: points, triangles. Both ends are left as they are"""
    P = [V3(r * math.cos(math.tau * k / seg), y, r * math.sin(math.tau * k / seg)) + V3(*about) for r, y in line for k in range(seg)]
    T = [t for i in range(len(line) - 1) for k in range(seg) for t in ([i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + k], [i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k])]
    return np.array(P), np.array(T)


def bell_mesh():
    """a small brass bell, zero is the ring it hangs by: outside down to the lip, inside up again, its tongue, its ring"""
    out = [(.05, -.80), (.85, -.86), (1.45, -1.15), (1.78, -1.75), (1.92, -2.70), (2.04, -3.60), (2.20, -4.35), (2.52, -5.00), (2.90, -5.42)]
    into = [(2.74, -5.48), (2.30, -4.95), (1.96, -4.20), (1.72, -2.70), (1.40, -1.60), (.05, -1.30)]
    v, t = turned(out + into, 14)
    parts = [(v, t)]
    parts.append(turned([(.02, -4.80), (.36, -4.98), (.50, -5.35), (.36, -5.72), (.02, -5.88)], 7))
    parts.append(turned([(.10, -1.3), (.10, -5.0)], 5))
    v, t = turned([(.42 + .15 * math.cos(b), .15 * math.sin(b)) for b in np.arange(6) * math.tau / 5], 9)
    parts.append((np.stack([v[:, 0], v[:, 2] - .42, v[:, 1]], -1), t))
    vs, ts, n = [], [], 0
    for v, t in parts:
        vs.append(v), ts.append(t + n)
        n += len(v)
    return np.concatenate(vs), np.concatenate(ts)


def bell(p):
    """about the same as a shape, for its shadows"""
    r, h = np.hypot(p[..., 0], p[..., 2]), -p[..., 1]
    o = np.interp(h, [.8, .9, 1.15, 1.75, 2.7, 3.6, 4.35, 5.0, 5.45], [.4, .85, 1.45, 1.78, 1.92, 2.04, 2.2, 2.52, 2.9])
    cup = np.maximum(np.abs(r - o + .10) - .12, np.maximum(h - 5.47, .8 - h))
    return np.minimum(np.minimum(cup, np.maximum(r - o, np.abs(h - 1.05) - .22)), np.linalg.norm(p - V3(0, -5.35, 0), axis=-1) - .50)


BENT = [V3(-3.5, 1.2, 0), V3(-4.1, 4.6, 0), V3(-4.45, 8.2, 0), V3(-4.15, 11.7, 0), V3(-2.9, 14.3, 0), V3(-1.1, 15.4, 0), V3(.12, 14.85, 0), V3(.30, 14.22, 0), V3(-.05, 14.02, 0)]


def stand(p):
    """half a small log, and a strip of iron that comes out of it and bends over"""
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    foot = np.maximum(np.hypot(z, (y + 1.9) * 1.0) - 3.9, np.maximum(np.abs(x + .6) - 4.3 - .12 * N.fbm(p * V3(.2, .8, .8), 1., 2), -y))
    iron = np.min([cone(p * V3(1, 1, .62), a * V3(1, 1, .62), b * V3(1, 1, .62), .26, .24) for a, b in zip(BENT, BENT[1:])], 0)
    return np.minimum(foot, iron)


brass = scans.Scan(os.path.join(SCANS, 'brass_dull'), .85, .74, (1.16, .98, .64), size=128)
iron = scans.Scan(os.path.join(SCANS, 'iron_worn-dark'), .5, .85, (1.0, .95, .90), size=128)
log = scans.Scan(os.path.join(SCANS, 'wood_oiled-dark'), .85, 1.05, (1.05, .94, .80), size=128)


def paint_bell(at):
    r = np.hypot(at['p'][:, 0], at['p'][:, 2])
    c = (.45 * brass.on(at['p'], at['n'], 1 / 19.) + .55 * brass.on(at['p'], at['n'], 1 / 19.).mean(0)) * (.34 + .66 * at['ao'])[:, None]
    inner = (at['n'][:, 0] * at['p'][:, 0] + at['n'][:, 2] * at['p'][:, 2] < 0) & (at['p'][:, 1] < -1.4)
    c = np.where((inner | (r < .7) & (at['p'][:, 1] < -1.4))[:, None], c * .40, c)
    return c * (1 + .35 * np.exp(-((at['p'][:, 1] + 5.4) / .22) ** 2) * ~inner)[:, None]        # the lip is worn bright


def paint_stand(at):
    p = at['p']
    wood_ = (p[:, 1] < 1.0) | (p[:, 1] < 2.05) & (np.hypot(p[:, 0] + 3.55, p[:, 2]) > .42)
    return np.where(wood_[:, None], log.on(p, at['n'], 1 / 11.), iron.on(p, at['n'], 1 / 8.)) * (.36 + .64 * at['ao'])[:, None]


PLACES = {'Bell': (34, S + 2), 'Bell_Stand': (34, S + 65)}      # what is still free of the sheet
for name, f, paint_it in [('Bell', bell, paint_bell), ('Bell_Stand', stand, paint_stand)]:
    if name == 'Bell':
        v3, t3 = bell_mesh()
        n3 = normals(v3, t3)
        if (n3[14 * 4] * V3(v3[14 * 4][0], 0, v3[14 * 4][2])).sum() < 0:      # which way round the triangles are
            t3, n3 = t3[:, ::-1], -n3
    else:
        v3, t3 = mesh(f, (-5.6, -.5, -4.4), (4.4, 15.8, 4.4), .16, 340)
        v3[:, 1] = np.maximum(v3[:, 1], 0)
        n3 = normals_of(f, v3, .06)
    m, idx, uv = unwrap(v3, t3, 1, 60)
    v3, n3 = v3[m], n3[m]
    ox, oy = PLACES[name]
    sheet[oy:oy + 60, ox:ox + 60] = bake(60, uv, idx, dict(p=v3, n=n3, ao=occlusion(f, v3, n3, 1.2)), paint_it)
    g.add(name, v3 / 100, n3, (uv * 60 + V3(ox, oy)) / (S * 2), idx, 0)
    print(name, len(idx))


picture(os.path.join(OUT, 'market.png'), sheet)
g.save(os.path.join(OUT, 'market.glb'))

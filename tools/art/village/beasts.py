"""What lives between the houses: a sheep, a duck, and where butterflies and glow-worms are at home.   python beasts.py [OUT_FOLDER]   (20 s)
The game bends and moves them: game/village/life/. A corner says in UV2: x its part * 100 + its light * 100, y how much of the movement it shares * 100.
Nobody has a face: a sheep's head is bare and black with nothing in it, a duck has its head under its feathers or under water."""
import json
import os
import sys

import numpy as np
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place'), os.path.join(HERE, '..')]
OUT = os.path.join(HERE, '..', '..', '..', 'game', 'village', 'life')
import plan as at  # noqa: E402
import sdfkit as sd  # noqa: E402
from hay_life import Skin, up3  # noqa: E402

BODY, HEAD, FL, FR, BL, BR, TAIL, BELL = range(8)
circle = lambda n, a=0.: a + np.linspace(0, 2 * np.pi, n + 1)[:-1]


def lie(p, c, along, r, side=(0, 1, 0)):
    """an egg that lies along a line: r = half its length, its width, its thickness"""
    x = np.array(along, float) / np.linalg.norm(along)
    z = np.cross(x, side)
    z /= np.linalg.norm(z)
    return sd.ellipsoid((p - np.array(c, float)) @ np.stack([x, np.cross(z, x), z], 1), (0, 0, 0), r)


def spread(v, t, gap, g):
    """points on a skin, none closer to another than gap(point)"""
    q = v[t]
    big = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1)
    k = g.choice(len(t), 9000, p=big / big.sum())
    a, b = np.sort(g.random((2, 9000)), axis=0)
    q = q[k, 0] * a[:, None] + q[k, 1] * (b - a)[:, None] + q[k, 2] * (1 - b)[:, None]
    kept = np.empty((0, 3))
    for p, w in zip(q, gap(q)):
        if len(kept) == 0 or np.linalg.norm(kept - p, axis=1).min() > w:
            kept = np.vstack([kept, p])
    return kept


NECK = np.array([[0, 60., 29.], [0, 80., 51.]])                       # the neck, from the shoulders to the ears
goes = lambda v: sd.step(.02, 1., (v - NECK[0]) @ (NECK[1] - NECK[0]) / np.sum((NECK[1] - NECK[0]) ** 2))      # how much of the head's way the wool goes there


def under(p):
    """the sheep under its locks, in centimetres"""
    p = p * [1., 1., 1.]
    e = sd.ellipsoid
    d = sd.smin(e(p, (0, 56, -20), (25.5, 24.5, 31)), e(p, (0, 55, 15), (23.5, 24, 27)), 10)
    d = sd.smin(d, sd.cone(p, NECK[0], NECK[1] - [0, 1, 1], 17, 9.5), 7)
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    d = sd.smin(d, sd.smin(e(q, (12, 41, -33), (8.5, 12, 11)), e(q, (11, 41, 26), (7.5, 11, 8.5)), 2), 5)      # breeches
    d = sd.smin(d, lie(p, (0, 50, -52), (0, 1, .22), (13.5, 5.2, 4.6), (1, 0, 0)), 3)                          # its tail, all wool
    return sd.smin(d, e(p, (0, 88.5, 52.5), (8.2, 5.6, 7.2)), 3)                                                # a mop between the ears


def fleece(g):
    """wool in locks: every lock a soft ball that hangs a little, big on the flanks and small at the ears"""
    lo, hi = (-34, 22, -66), (34, 100, 66)
    v, t = sd.mesh(under, lo, hi, 2., 4000)
    size = lambda q: 4.0 + 3.6 * sd.step(66, 40, np.abs(q[..., 2] - 6) + np.maximum(q[..., 1] - 62, 0) * 1.3) - .8 * sd.step(40, 30, q[..., 1])
    at = spread(v, t, lambda q: size(q) * 1.42, g)
    r = size(at) * g.uniform(.92, 1.12, len(at))
    at = at - sd.normals_of(under, at, .3) * r[:, None] * .60 + np.array([0, -1., 0]) * r[:, None] * .12
    tree = cKDTree(at)

    def wool(p):
        q = p.reshape(-1, 3)
        d = under(q)
        near = np.abs(d) < 9
        far, k = tree.query(q[near], 6)
        lock = (far - r[k])
        one = lock[:, 0]
        for i in range(1, 6):
            one = sd.smin(one, lock[:, i], .7)
        d[near] = sd.smin(d[near], one, 1.6)
        return d.reshape(p.shape[:-1])
    return wool, lo, hi


def head(p):
    """bare and black: a long bow from the brow to the nose, and two ears that hang out to the sides. Nothing else, nobody has a face"""
    d = sd.cone(p, (0, 82.5, 56), (0, 73.2, 73.5), 7.4, 4.5)
    d = sd.smin(d, lie(p, (0, 80.6, 66), (0, -.50, .86), (11, 4.0, 4.4), (1, 0, 0)), 2.5)
    d = sd.smin(d, sd.ellipsoid(p, (0, 71.8, 75), (4.9, 4.3, 4.7)), 2)
    q = np.stack([np.abs(p[..., 0]), p[..., 1], p[..., 2]], -1)
    ear = lie(q, (12.2, 82.4, 55), (1, -.52, .10), (7.0, 3.1, 1.5), (0, .35, 1))
    ear = sd.smax(ear, -lie(q, (12.8, 82.4, 57), (1, -.52, .10), (5.4, 1.9, 1.5), (0, .35, 1)), .5)             # its hollow side looks ahead
    return sd.smin(d, ear, 1.2)


def leg(back):
    z = -33. if back else 26.5
    rows = [((44, -1), 6.2), ((26, -4.2), 3.4), ((21, -3.8), 3.3), ((7, 0), 2.3)] if back else [((44, 0), 5.2), ((25, .4), 3.2), ((20, .8), 3.5), ((7, 0), 2.3)]

    def f(p):
        q = [np.array([0, y, z + dz]) for (y, dz), _ in rows]
        d = sd.cone(p, q[0], q[1], rows[0][1], rows[1][1])
        for i in (1, 2):
            d = sd.smin(d, sd.cone(p, q[i], q[i + 1], rows[i][1], rows[i + 1][1]), 1.)
        hoof = sd.smax(sd.cone(p, (0, 5, z + .3), (0, .4, z + 1.2), 2.4, 3.5), .15 - p[..., 1], .4)
        return sd.smin(d, hoof, .6)
    return f, (-9, -1, z - 13), (9, 52, z + 10)


def sheep(fine=1.):
    """looks along +z, stands on zero, its back 0.80 m high. One closed skin of wool from the tail to the ears, so nothing can gape when it bends its neck. fine: how many triangles"""
    s = Skin()

    def put(f, lo, hi, cell, tris, part, share, light, x=0.):
        v, t = sd.mesh(f, lo, hi, cell, int(tris))
        n = sd.normals_of(f, v, .4)
        if np.sum(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * n[t[:, 0]]) < 0:
            t = t[:, ::-1]
        l, w = light(v, n), np.broadcast_to(share(v), len(v))
        for a in t:
            s.tri((v[a] + [x, 0, 0]) / 100, v[a][:, [2, 1]] / 100, part, w[a], l[a])
    wool, lo, hi = fleece(np.random.default_rng(12))
    put(wool, lo, hi, 1.1, 2100 * fine, BODY + 8, goes, lambda v, n: (sd.occlusion(wool, v, n, 5., 1.5) * (.60 + .40 * sd.step(28, 60, v[:, 1] + 9 * n[:, 1]))).clip(.12, 1))
    put(head, (-22, 64, 44), (22, 94, 84), .8, 360 * fine, HEAD, lambda v: 1., lambda v, n: .72 + .28 * sd.step(-.6, .7, n[:, 1]))
    for x, part in ((-11.5, FL), (11.5, FR), (-12., BL), (12., BR)):
        f, lo, hi = leg(part in (BL, BR))
        put(f, lo, hi, .8, max(110 * fine, 44), part, lambda v: 1., lambda v, n: .55 + .25 * sd.step(44, 20, v[:, 1]), x)
    # a bell of beaten copper on a leather strap. Only one of them wears it. u of 9: leather
    way = (NECK[1] - NECK[0]) / np.linalg.norm(NECK[1] - NECK[0])
    m, down = NECK[0] + (NECK[1] - NECK[0]) * .50, np.cross(way, [1., 0, 0])
    down = down if down[1] < 0 else -down
    share = float(goes(m[None])[0])
    ring = np.array([[(m + way * h + (np.cos(t) * up3(1, 0, 0) + np.sin(t) * down) * r) / 100 for t in circle(12)] for h, r in ((-1.5, 14.0), (-1.3, 16.6), (1.3, 15.6), (1.5, 13.0))])
    n0 = len(s.u)
    s.rings(ring, BELL, share, .9)
    s.u[n0:] = [np.full((3, 2), 9.) for _ in s.u[n0:]]
    o = (m + down * 15.5) / 100
    R = np.array([[o + up3(np.cos(t) * r, y, np.sin(t) * r * .8 + .012) for t in circle(8)] for y, r in ((.006, .006), (.0, .026), (-.045, .038), (-.082, .052), (-.066, .036))])
    s.rings(R, BELL, share, [1., 1., .95, .85, .4], shut=True)
    return s


def duck():
    """floats: zero is the water. It sleeps with its bill under the feathers of its back; when it stands on its head that is under water anyway"""
    s = Skin()
    e = sd.ellipsoid

    def body(p):
        d = sd.smin(e(p, (0, 3.2, -3.5), (9.2, 7.2, 16)), e(p, (0, 4.2, 9), (8.0, 7.6, 8.2)), 4)
        d = sd.smin(d, sd.cone(p, (0, 6., -13), (0, 11.2, -25.5), 5.2, 1.1), 3.5)
        return sd.smin(d, lie(p, (0, 10.6, -2.5), (0, .10, -1), (8, 4.6, 2.4), (1, 0, 0)), 2)                  # the down it puts its bill into

    def neck(p):
        d = sd.smin(sd.cone(p, (0, 6.5, 11), (0, 13.2, 11.8), 5.2, 3.7), sd.cone(p, (0, 13.2, 11.8), (0, 15.6, 7.5), 3.7, 3.6), 1.5)
        d = sd.smin(d, e(p, (0, 15.6, 4.6), (3.7, 3.7, 5.0)), 1.2)
        return sd.smin(d, sd.cone(p, (0, 14.4, .6), (0, 12.0, -5.5), 2.1, 1.3), 1.)

    def wing(p):
        d = lie(p, (7.3, 6.4, -4.5), (-.13, .17, -1), (12.5, 5.0, 2.1), (-.50, 1, 0))
        d = sd.smin(d, sd.cone(p, (5.0, 8.8, -14), (1.2, 11.4, -23), 1.8, .7), 2.2)                          # the long feathers lie over the tail
        return d + .22 * np.sin(np.clip((p[..., 1] - 3) * .9 - p[..., 2] * .12, -9, 30)) * sd.step(2, -14, p[..., 2])

    def foot(p):
        q = lie(p, (4., -5.8, -14.), (.10, -.10, -1), (6.2, 3.4, .7), (1, 0, 0))
        return sd.smin(q, sd.cone(p, (3.6, -2.4, -8), (3.9, -5.4, -11), 1.1, .8), .8)
    for f, lo, hi, cell, tris, part, share, deep in ((body, (-12, -7, -30), (12, 16, 20), .9, 420, 0, lambda v: 0., 4.), (neck, (-8, -1, -10), (8, 22, 19), .7, 230, 1, lambda v: 1., 3.),
                                                     (wing, (-1, -1, -27), (14, 16, 13), .6, 190, 2, lambda v: 0., 2.5), (foot, (-1, -9, -23), (9, 0, -6), .5, 60, 3, None, 0.)):
        for k in (1,) if part < 2 else (1, -1):
            v, t = sd.mesh(f, lo, hi, cell, tris)
            n = sd.normals_of(f, v, .3)
            if np.sum(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * n[t[:, 0]]) < 0:
                t = t[:, ::-1]
            l = (.62 + .38 * sd.step(-2., 7., v[:, 1] + 2 * n[:, 1])) if part < 3 else np.full(len(v), .9)
            u = np.stack([np.arctan2(v[:, 0], v[:, 1] - 2) * .085, v[:, 2] / 100], 1)
            w = np.full(len(v), k * .5 + .5) if share is None else np.broadcast_to(share(v), len(v))
            for a in t if k > 0 else t[:, ::-1]:
                s.tri(v[a] / 100 * [k, 1, 1], u[a], part, w[a], l[a])
    return s


def homes():
    """where butterflies fly (over beds, lavender and flowers) and glow-worms sit (at hedges, walls and the brook): x, height, z"""
    g = np.random.default_rng(8)
    y = lambda q: at.height(q, feet=False)
    beds = np.array([[x + g.normal(0, long / 3), z + g.normal(0, .5)] for x, z, long, t in at.L['beds'] for _ in range(2)])
    lav = np.array(at.HOUSES['bees']['at'])[None] + g.normal(0, 5.5, (12, 2))
    two = at.outof(at.HOUSES['two']['at'], at.HOUSES['two']['turn'], np.stack([g.uniform(-7, 7, 8), g.uniform(5.5, 8.5, 8)], 1))
    q = np.concatenate([beds, lav, two, np.stack([g.uniform(80, 150, 14), g.uniform(8, 80, 14)], 1)])
    q = q[(at.water(q) > .5)]
    fly = np.stack([q[:, 0], y(q), q[:, 1]], 1)
    lines = [np.array(l, float) for l in at.L['hedges'] if np.ndim(l) == 2] + [np.array(l[1:], float) for l in at.L['walls']]
    q = []
    for l in lines:
        for a, b in zip(l, l[1:]):
            n = max(int(np.hypot(*(b - a)) / 2.4), 1)
            side = np.array([-(b - a)[1], (b - a)[0]]) / np.hypot(*(b - a))
            q += [a + (b - a) * g.random() + side * g.choice([-1, 1]) * g.uniform(.6, 1.0) for _ in range(n)]
    s = g.uniform(at.brook.s[0] + 20, at.brook.s[-1] - 5, 46)
    q = np.concatenate([np.array(q), at.brook.point(s, g.choice([-1, 1], 46) * (at.brook_half(s) + g.uniform(.4, 1.6, 46)))])
    q = q[at.water(q) > .15]
    return fly, np.stack([q[:, 0], y(q) + g.uniform(.05, .35, len(q)), q[:, 1]], 1)


if __name__ == '__main__':
    from kit import Glb, store
    out = sys.argv[1] if len(sys.argv) > 1 else OUT
    os.makedirs(out, exist_ok=True)
    m, mat = Glb(), None
    mat = m.material('Life')
    for name, s in dict(Sheep=sheep(), Sheep_Weak=sheep(.24), Duck=duck()).items() if not os.environ.get('ONLY') else [('Duck', duck())]:
        v, u, c = np.concatenate(s.v), np.concatenate(s.u), np.concatenate(s.c)
        w = np.stack([np.round(c[:, 1] * 8 - .5) * 100 + np.round(np.clip(c[:, 0], 0, .99) * 100), np.round(c[:, 2] * 100)], 1)
        store(m, name, mat, v, u, np.ones_like(c), w)
        print(name, len(v) // 3)
    m.save(os.path.join(out, 'life.glb'))
    fly, glow = homes()
    json.dump(dict(fly=np.round(fly, 2).tolist(), glow=np.round(glow, 2).tolist()), open(os.path.join(out, 'homes.json'), 'w'))
    print(len(fly), 'butterflies', len(glow), 'glow-worms')

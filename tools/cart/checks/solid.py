"""Do the thin cart's solid shapes agree with what one sees?   python checks/solid.py CART_PHONE.glb thin.json [LIMIT_MM]
Seen but not solid: points of the model that lie outside every solid shape (a hand would go in that far).
Solid but not seen: points on the solid shapes with nothing of the model near them (a hand would stop that far before it)."""
import json
import math
import os
import sys

import numpy as np
import bpy  # noqa: F401  brings mathutils
from mathutils import Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'art'))
from phone_glb import Src, move

cart, S, lim = Src(sys.argv[1]), json.load(open(sys.argv[2]))['solid'], float(sys.argv[3] if len(sys.argv) > 3 else 12) / 1000
S = dict({k: S['counter'][k] + S['rest'][k] for k in ('boxes', 'hulls', 'rods')}, faces=S['roof'])
rng = np.random.default_rng(3)
tri = lambda v, f: BVHTree.FromPolygons([tuple(p) for p in v], [tuple(map(int, t)) for t in f])


def cube(c, s):
    v = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]) * s + c
    return v, [(0, 1, 3), (0, 3, 2), (4, 6, 7), (4, 7, 5), (0, 4, 5), (0, 5, 1), (2, 3, 7), (2, 7, 6), (0, 2, 6), (0, 6, 4), (1, 5, 7), (1, 7, 3)]


def hull(p):
    from scipy.spatial import ConvexHull
    p = np.array(p)
    h = ConvexHull(p)
    f = []
    for s, e in zip(h.simplices, h.equations):
        a, b, c = p[s]
        f.append(s if np.dot(np.cross(b - a, c - a), e[:3]) > 0 else s[::-1])
    return p, f


def rod(a, b, r):
    a, b = np.array(a), np.array(b)
    d = (b - a) / np.linalg.norm(b - a)
    u = np.cross(d, (0, 1, 0) if abs(d[1]) < .9 else (1, 0, 0))
    u /= np.linalg.norm(u)
    w = np.cross(d, u)
    return hull([q + r * (math.cos(t) * u + math.sin(t) * w) for q in (a, b) for t in np.linspace(0, 2 * math.pi, 13)[:-1]])


closed = [cube(np.array(c), np.array(s)) for c, s in S['boxes']] + [hull(h) for h in S['hulls']] + [rod(*r) for r in S['rods']]
trees = [tri(*c) for c in closed]
roof = np.array(S['faces']).reshape(-1, 3)
trees_roof = tri(roof, np.arange(len(roof)).reshape(-1, 3))


def scatter(v, f, per=900):
    a, b, c = (v[np.array(f)[:, i]] for i in range(3))
    area = np.linalg.norm(np.cross(b - a, c - a), axis=1) / 2
    n = max(60, int(area.sum() * per))
    k = rng.choice(len(area), n, p=area / area.sum())
    s, t = rng.random((2, n, 1))
    s, t = np.where(s + t > 1, 1 - s, s), np.where(s + t > 1, 1 - t, t)
    return a[k] + s * (b[k] - a[k]) + t * (c[k] - a[k])


def out(p):
    """how far a point is outside every solid shape, 0 inside one"""
    best = 9.
    for t in trees:
        q, n, _, d = t.find_nearest(Vector(p))
        if (Vector(p) - q).dot(n) <= 0:
            return 0.
        best = min(best, d)
    q, n, _, d = trees_roof.find_nearest(Vector(p))
    return min(best, d)


every, bad = [], 0
print('SEEN BUT NOT SOLID (mm outside: middle, 95 of 100, most; where the most is)')
for nd in cart.j['nodes']:
    if 'mesh' not in nd:
        continue
    p, R, t = cart.part(nd['name'].split('.')[0])
    v = move(p, R, t)[0]
    every.append((v, p[3]))
    q = scatter(v, p[3])
    d = np.array([out(x) for x in q])
    print(f"  {nd['name']:22} {np.median(d) * 1000:5.0f} {np.percentile(d, 95) * 1000:5.0f} {d.max() * 1000:5.0f}   {q[d.argmax()].round(2).tolist()}")
o, V, F = 0, [], []
for v, f in every:
    V.append(v), F.append(f + o)
    o += len(v)
seen = tri(np.concatenate(V), np.concatenate(F))
print('SOLID BUT NOT SEEN')
names = [f'box {i}' for i in range(len(S['boxes']))] + [f'hull {i}' for i in range(len(S['hulls']))] + [f'rod {i}' for i in range(len(S['rods']))]
for n, c in list(zip(names, closed)) + [('roof', (roof, np.arange(len(roof)).reshape(-1, 3)))]:
    q = scatter(np.asarray(c[0]), c[1])
    q = np.array([x for x in q if n == 'roof' or sum((Vector(x) - (g := t.find_nearest(Vector(x)))[0]).dot(g[1]) < -1e-4 for t in trees) == 0])
    if not len(q):
        continue
    d = np.array([seen.find_nearest(Vector(x))[3] for x in q])
    if d.max() > lim:
        print(f'  {n:10} {np.median(d) * 1000:5.0f} {np.percentile(d, 95) * 1000:5.0f} {d.max() * 1000:5.0f}   {q[d.argmax()].round(2).tolist()}')

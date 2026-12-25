"""The bench beside the spit: half of a split trunk, its flat side up, on four stubs of branches. The whole animal lies on it, and what is cut off lands on it.
   python3 tools/art/animals_bench.py game/animals
Metres, Y up, zero on the ground in the middle, the trunk runs along X. The numbers of its top stand in game/animals/bench.gd, too.
Tiles as in game/look/scan.gdshader: first the split wood, second a cut trunk, third bark. The stubs lean outwards and never cross."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb  # noqa: E402
from solids import *

OUT = sys.argv[1]
TOP, LONG, DEEP, THICK = .74, .66, .255, .20
g = np.random.default_rng(5)
p = Part()
k, m = 9, 9                                                    # round the bark, along the trunk
x = np.linspace(-LONG, LONG, m)
wob = 1 + .035 * np.sin(x * 5 + 1) + g.uniform(-.018, .018, m)
an = np.linspace(0, math.pi, k)
under = np.array([[V(x[i], TOP - .012 - math.sin(a) ** .8 * THICK * wob[i], math.cos(a) * DEEP * wob[i]) for a in an] for i in range(m)])
rim = lambda s: np.array([V(x[i], TOP - .012, s * DEEP * wob[i]) for i in range(m)])
edge = lambda s: np.array([V(x[i] * .992, TOP + .003 * math.sin(i * 2.1 + s), s * (DEEP * wob[i] - .014)) for i in range(m)])
U = np.stack([np.broadcast_to(np.arange(k) / (k - 1) * .42, (m, k)), np.broadcast_to(x[:, None] / TILE * 1.2, (m, k))], -1)
shade = np.broadcast_to(.95 - .42 * np.sin(an), (m, k))
p.grid(under, U, np.stack([shade, 0 * shade, 1 + 0 * shade, .55 + .3 * np.cos(an) * np.ones((m, 1))], -1), closed=False, soft=False, flip=False)
mid = np.array([V(x[i], TOP - .004 + .003 * math.sin(i * 1.7), 0) for i in range(m)])      # worn hollow in the middle
rows = np.stack([rim(1), edge(1), mid, edge(-1), rim(-1)], 1)
U = np.stack([rows[..., 2] / TILE * 1.5 + .31, rows[..., 0] / TILE * 1.5 + .2], -1)
p.grid(rows, U, np.ones(rows.shape[:2] + (4,)) * np.array([[.72, 0, 0, .9], [1.12, 0, 0, 1], [1.0, 0, 0, 1], [1.12, 0, 0, 1], [.72, 0, 0, .9]]), closed=False, soft=False, flip=True)
for s, i in ((-1, 0), (1, m - 1)):                             # the two cut ends: half a trunk's rings
    ring = [under[i, j] for j in range(k)]
    c = V(x[i], TOP - .012, 0)
    T, W = [], []
    for j in range(k - 1):
        t = np.array([c, ring[j], ring[j + 1]])
        if np.cross(t[1] - t[0], t[2] - t[0])[0] * s < 0:
            t = t[::-1]
        T.append(t)
        W.append(np.stack([.5 + (t[:, 2]) / DEEP * .44, .5 + (t[:, 1] - c[1]) / DEEP * .44], -1))
    p.flat(T, W, np.ones((k - 1, 3, 4)) * [.9, 1., 0, .8])
for sx in (-1, 1):
    for sz in (-1, 1):
        a, b = V(sx * .47, TOP - .13, sz * .10), V(sx * .55, -.03, sz * .215)
        P, U = rods([a, (a + b) / 2 + [.006 * sx, 0, .008 * sz], b], lambda i, _: (.040, .037, .034)[i], 7, TILE, rough=.06, seed=int(sx * 2 + sz + 9), around=.14)
        c = np.ones(P.shape[:2] + (4,)) * np.array([.45, .75, .62])[:, None, None] ** [1, 0, 0, 0] * [1, 0, 1, .7]
        p.grid(P, U, c, soft=False, flip=True)


def block(lo, hi, shade):
    """a sawn piece of wood"""
    T, W, C = [], [], []
    lo, hi = V(*lo), V(*hi)
    for ax in range(3):
        a, b = (ax + 1) % 3, (ax + 2) % 3
        for s in (0, 1):
            q = []
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                v = V(0, 0, 0)
                v[ax], v[a], v[b] = (lo, hi)[s][ax], (lo, hi)[i][a], (lo, hi)[j][b]
                q.append(v)
            q = q if s else q[::-1]
            for t in ((0, 1, 2), (0, 2, 3)):
                t = np.array([q[k] for k in t])
                T.append(t)
                W.append(np.stack([t[:, 1 if ax != 1 else 0] / TILE * 1.5 + .13 * ax, t[:, 2 if ax != 2 else 0] / TILE * 1.5], -1))
                C.append(np.ones((3, 4)) * [shade * (1, 1.12, .9)[ax], 0, 0, .9])
    p.flat(T, W, np.array(C))


# the box at its end where the cleaver stands. So deep that nothing of the blade looks out: a handle over a narrow slat would be a cross
for lo, hi, shade in (((LONG + .013, TOP - .262, .046), (LONG + .030, TOP - .028, .214), .80), ((LONG - .03, TOP - .255, .046), (LONG + .013, TOP - .034, .060), .62),
                      ((LONG - .03, TOP - .255, .200), (LONG + .013, TOP - .034, .214), .62), ((LONG - .03, TOP - .262, .060), (LONG + .013, TOP - .248, .200), .5)):
    block(lo, hi, shade)
# a lower board let into the legs, hollowed like a trough: what had to make room on the spit lies in it. It ends in the legs, nothing sticks out behind them
LOW, h = .16, 9
z = np.linspace(-1, 1, h)
prof = [V(0, LOW + .034 * abs(t) ** 2.2, .150 * t) for t in z]                    # hollow above
prof += [V(0, LOW + .034, .160), V(0, LOW - .010, .160), V(0, LOW - .034, .120), V(0, LOW - .034, -.120), V(0, LOW - .010, -.160), V(0, LOW + .034, -.160)]
prof = np.array(prof)
xs = np.linspace(-.515, .515, 5)
rows = np.array([[V(X, q[1] + .0025 * math.sin(X * 9 + n), q[2] + .004 * math.sin(X * 7 + 1)) for n, q in enumerate(prof)] for X in xs])
run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
rows = np.concatenate([rows, rows[:, :1]], 1)
run = np.append(run, run[-1] + .3)
U = np.stack([np.broadcast_to(run / TILE * 1.5, rows.shape[:2]), np.broadcast_to(xs[:, None] / TILE * 1.5 + .4, rows.shape[:2])], -1)
sh = np.array([1.05, .92, .82, .76, .74, .76, .82, .92, 1.05, .95, .7, .5, .45, .5, .7, 1.05])
p.grid(rows, U, np.stack([np.broadcast_to(sh, rows.shape[:2]), np.zeros(rows.shape[:2]), np.zeros(rows.shape[:2]), np.full(rows.shape[:2], .9)], -1), closed=False, soft=False, flip=False)
glb = Glb()
mat = glb.material('Bench')
n = p.put(glb, 'Bench', mat)
v, nn = np.concatenate(p.v), np.concatenate(p.n)
top = v[:, 1] > TOP - .006
print('top looks up:', nn[top][:, 1].min().round(2))
glb.save(os.path.join(OUT, 'bench.glb'))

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
glb = Glb()
mat = glb.material('Bench')
n = p.put(glb, 'Bench', mat)
v, nn = np.concatenate(p.v), np.concatenate(p.n)
top = v[:, 1] > TOP - .006
print('top looks up:', nn[top][:, 1].min().round(2))
glb.save(os.path.join(OUT, 'bench.glb'))

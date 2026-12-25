"""A small clay dish full of chopped spring onions for the noodles (game/noodles): rings from white to dark green.
   python noodle_scallions.py SCANS_DIR OUT_DIR"""
import os
import sys

import numpy as np
import xatlas

SRC, OUT = sys.argv[1:3]
sys.argv = [sys.argv[0], SRC, OUT, 'nothing']                 # only its helpers
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_bakery import N1, lathe, normals, settings  # noqa: E402
from scans import Scan  # noqa: E402
from sdfkit import Glb, bake, hexc, mix, picture, step  # noqa: E402

rng = np.random.default_rng(5)
scan = lambda n: os.path.join(SRC, n)
OUTER = [(.001, .003), (.024, .003), (.026, .000), (.031, .000), (.033, .006), (.045, .020), (.0510, .040)]
INNER = [(.0495, .0425), (.0465, .0410), (.0435, .0330)]
v, t = lathe(OUTER + INNER, 18)
a = np.arctan2(v[:, 2], v[:, 0])
v = v * (1 + .012 * np.sin(2 * a + .4))[:, None]
v, n, t = normals(v, t)
if (n * v * [1, 0, 1])[(v[:, 1] > .015) & (v[:, 1] < .03)].sum() < 0:
    t, n = t[:, ::-1], -n
kind = np.zeros(len(v))                                       # 0 clay, 1 the heap, 2.. a ring
hue = np.zeros(len(v))
parts = [(v, n, t, kind, hue)]


def add(p, q, k, h):
    p, m, q = normals(np.asarray(p, float), np.asarray(q, int))
    parts.append((p, m, q, np.full(len(p), float(k)), np.full(len(p), float(h))))


# the heap
top = lambda r: .034 + .013 * np.cos(np.minimum(r / .046, 1) * np.pi / 2) ** .8
rs = [0, .016, .031, .0445]
p, q = [], []
K = 12
for i, r in enumerate(rs):
    for k in range(K if i else 1):
        b = 2 * np.pi * (k + .5 * (i % 2)) / K
        p.append((r * np.cos(b), top(r) + (rng.uniform(-.0012, .0012) if 0 < i < 3 else 0), r * np.sin(b)))
idx = lambda i, k: 0 if i == 0 else 1 + (i - 1) * K + k % K
for i in range(3):
    for k in range(K):
        if i == 0:
            q.append((0, idx(1, k + 1), idx(1, k)))
        else:
            q += [(idx(i, k), idx(i, k + 1), idx(i + 1, k)), (idx(i, k + 1), idx(i + 1, k + 1), idx(i + 1, k))]
add(p, q, 1, 0)


def ring(c, up, r, high, w, h):
    """a slice of a hollow stalk"""
    up = up / np.linalg.norm(up)
    x = np.cross(up, [0, 0, 1.]); x /= np.linalg.norm(x)
    z = np.cross(x, up)
    S = 6
    p, q = [], []
    for y, rr in [(-high / 2, r), (high / 2, r), (high / 2, r - w), (-high / 2, r - w)]:
        for k in range(S):
            b = 2 * np.pi * k / S
            p.append(c + x * np.cos(b) * rr + z * np.sin(b) * rr + up * y)
    for j in range(3):
        for k in range(S):
            a0, a1, b0, b1 = j * S + k, j * S + (k + 1) % S, (j + 1) * S + k, (j + 1) * S + (k + 1) % S
            q += [(a0, b0, a1), (a1, b0, b1)]
    p = np.array(p)
    f = np.array(q)
    nn = np.cross(p[f[0][1]] - p[f[0][0]], p[f[0][2]] - p[f[0][0]])
    if nn @ (p[f[0]].mean(0) - c) < 0:
        f = f[:, ::-1]
    add(p, f, 2, h)


for i in range(26):
    r = .040 * np.sqrt((i + .5) / 26)
    b = i * 2.39996
    c = np.array([r * np.cos(b), top(r) + .0016, r * np.sin(b)])
    up = np.array([rng.normal(0, .5) + np.cos(b) * r * 8, 1, rng.normal(0, .5) + np.sin(b) * r * 8])
    ring(c, up, rng.uniform(.0040, .0058), .0038, .0014, rng.uniform())

V, N, T, KIND, HUE, off = [], [], [], [], [], 0
for v, n, t, k, h in parts:
    V.append(v); N.append(n); T.append(np.asarray(t) + off); KIND.append(k); HUE.append(h); off += len(v)
v, n, t, kind, hue = np.concatenate(V), np.concatenate(N), np.concatenate(T), np.concatenate(KIND), np.concatenate(HUE)
clay = Scan(scan('clay_fired-pot'), .8, 1., (1.05, .95, .85))
SHADES = [hexc('#c9cfa4'), hexc('#7f9a45'), hexc('#3f6b24'), hexc('#24481a')]


def green(h):
    h = np.clip(h, 0, .999) * 3
    i = h.astype(int)
    s = np.array(SHADES)
    return s[i] + (s[i + 1] - s[i]) * (h - i)[:, None]


# rings that lie in the heap, painted on
heap = [(np.array([rng.uniform(-.045, .045), rng.uniform(-.045, .045)]), rng.uniform(.0036, .0056), rng.uniform()) for _ in range(150)]


def paint(p, n, k, h):
    a = np.arctan2(p[:, 2], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 2])
    fine = N1.fbm(p * 90, 1., 3)
    c = clay.at(a / (2 * np.pi) * 2, np.where(np.abs(n[:, 1]) > .8, r, p[:, 1]) / .20) * .62
    c = mix(c, hexc('#33503f') * .8, step(.0235, .0250, p[:, 1] + .003 * np.sin(a * 3 + 2)) * (r > .040))
    g = np.tile(hexc('#14240d'), (len(p), 1))
    for m, w, s in heap:
        d = np.hypot(p[:, 0] - m[0], p[:, 2] - m[1])
        on = np.abs(d - w + .0008) < .0009
        g[on] = green(np.full(on.sum(), s)) * .85
        g[d < w - .0017] = hexc('#1a2d10')
    g *= (.72 + .28 * step(.044, .020, r))[:, None]
    o = green(h) * (.80 + .35 * np.clip(n[:, 1], 0, 1))[:, None]
    out = np.where((k > 1.5)[:, None], o, np.where((k > .5)[:, None], g, c))
    return out * (.88 + .24 * fine)[:, None]


size = 128
at = xatlas.Atlas()
at.add_mesh(v.astype(np.float32), t.astype(np.uint32), n.astype(np.float32))
co, po = xatlas.ChartOptions(), xatlas.PackOptions()
co.max_iterations = 4
po.padding, po.resolution, po.bilinear = 1, size, False
at.generate(co, po)
m, idx, uv = at[0]
m, idx = m.astype(int), idx.astype(int)
uv = uv * np.array([at.width, at.height], float) / max(at.width, at.height, size)
size = 256
img = bake(size, uv, idx, dict(p=v[m], n=n[m], k=kind[m][:, None], h=hue[m][:, None]),
           lambda q: np.concatenate([np.clip(paint(q['p'], q['n'], np.ravel(q['k']), np.ravel(q['h'])), 0, 1), np.ones((len(q['p']), 1))], -1))[:, :, :3]
g = Glb()
g.add('Scallions', v[m], n[m], uv, idx, g.material('Scallions'))
g.save(os.path.join(OUT, 'scallions.glb'))
picture(os.path.join(OUT, 'scallions.png'), img)
settings(os.path.join(OUT, 'scallions.png'))
print('%d triangles, %s .. %s' % (len(idx), v.min(0).round(3), v.max(0).round(3)))

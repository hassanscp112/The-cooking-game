"""The long cooking sticks of the noodle maker (game/noodles): two tapered sticks side by side, never crossed, dark and shiny at the
   tips from years of hot water, bound with twine where the hand is.
   python noodle_sticks.py SCANS_DIR OUT_DIR"""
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

LONG = .40
scan = lambda n: os.path.join(SRC, n)


def stick(seed):
    """along +z, its tip at zero"""
    line = [(.0012, 0), (.0024, .002), (.0028, .03), (.0034, .12), (.0042, .24), (.0047, .33), (.0048, .388), (.0040, .397), (.0014, .400)]
    v, t = lathe(line, 7)
    v = v[:, [0, 2, 1]]
    t = t[:, ::-1]
    z = v[:, 2]
    v[:, 0] += .0012 * np.sin(z * 14 + seed)                   # cut by hand, so not quite straight
    v[:, 1] += .0010 * np.sin(z * 11 + seed * 2)
    return v, t


def twine(x):
    """three turns of thread round one stick"""
    v, t = lathe([(.0050, .262), (.0060, .264), (.0060, .284), (.0050, .286)], 8)
    v = v[:, [0, 2, 1]]
    v[:, 0] += x
    return v, t[:, ::-1]


wood = Scan(scan('wood_oiled-worn-table'), .8, 1.18, (1.10, .94, .72))
rope = Scan(scan('cloth_burlap-dense'), .8, .85, (1.05, .93, .78))


def paint(p, n):
    c = wood.at(p[:, 2] / .30, (p[:, 0] + p[:, 1]) / .05 + .3) * (.78 + .45 * N1.fbm(p * [300, 300, 30], 1., 3))[:, None]
    tip = step(.135, .0, p[:, 2] + .03 * N1.fbm(p * 60, 1., 2))
    c = mix(c, hexc('#3a2413'), tip * .80)
    c = mix(c, hexc('#5d1f14'), step(.372, .377, p[:, 2]) * .85)      # the ends dipped in madder red
    thread = (p[:, 2] > .2605) & (p[:, 2] < .2875) & (np.hypot(np.abs(p[:, 0]) - .0085, p[:, 1]) > .0052)
    r = rope.at(p[:, 2] / .05, p[:, 0] / .05) * (.75 + .4 * (np.sin(p[:, 2] * 2 * np.pi / .0042) > 0))[:, None]
    c[thread] = r[thread]
    return c


V, T = [], []
n0 = 0
for x, seed in ((-.0085, 0.), (.0085, 2.1)):
    for v, t in (stick(seed), twine(0.)):
        v = v + [x * (1 if True else 0), 0, 0]
        V.append(v)
        T.append(t + n0)
        n0 += len(v)
v, n, t = normals(np.concatenate(V), np.concatenate(T))
if np.einsum('ij,ij->i', n, v - v * [0, 0, 1] - np.sign(v[:, :1]) * [[.0085, 0, 0]]).mean() < 0:
    t, n = t[:, ::-1], -n
size = 128
a = xatlas.Atlas()
a.add_mesh(v.astype(np.float32), t.astype(np.uint32), n.astype(np.float32))
co, po = xatlas.ChartOptions(), xatlas.PackOptions()
co.max_iterations = 4
po.padding, po.resolution, po.bilinear = 2, size, False
a.generate(co, po)
m, idx, uv = a[0]
m, idx = m.astype(int), idx.astype(int)
uv = uv * np.array([a.width, a.height], float) / max(a.width, a.height, size)
img = bake(size, uv, idx, dict(p=v[m], n=n[m]), lambda at: np.concatenate([np.clip(paint(at['p'], at['n']), 0, 1), np.ones((len(at['p']), 1))], -1))[:, :, :3]
g = Glb()
g.add('Sticks', v[m], n[m], uv, idx, g.material('Sticks'))
os.makedirs(OUT, exist_ok=True)
g.save(os.path.join(OUT, 'sticks.glb'))
picture(os.path.join(OUT, 'sticks.png'), img)
settings(os.path.join(OUT, 'sticks.png'))
print('%d triangles, %s .. %s' % (len(idx), v.min(0).round(3), v.max(0).round(3)))

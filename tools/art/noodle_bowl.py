"""The big bowl for noodles (game/noodles): thrown clay, a dark glaze that ran down and stopped above the foot, pale inside with one brown ring.
   python noodle_bowl.py SCANS_DIR OUT_DIR"""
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

scan = lambda n: os.path.join(SRC, n)
# from the middle of its underside, round the rim, to the middle of its floor. The inside is `wall` in game/noodles/part.gd
OUTER = [(.001, .004), (.034, .004), (.036, .000), (.042, .000), (.043, .007), (.060, .013), (.081, .027), (.0955, .048), (.1035, .0755)]
INNER = [(.1015, .0785), (.0975, .0765), (.0885, .049), (.072, .028), (.050, .0155), (.028, .0125), (.001, .0120)]
v, t = lathe(OUTER + INNER, 22)
a = np.arctan2(v[:, 2], v[:, 0])
r = np.hypot(v[:, 0], v[:, 2])
v = v * (1 + .008 * np.sin(2 * a + 1.) + .005 * np.sin(3 * a))[:, None]      # by hand on a wheel: not quite round
v, n, t = normals(v, t)
mid = np.array([0, .045, 0])
rim = np.argmax(v[:, 1])
out = (np.hypot(v[:, 0], v[:, 2]) > .09) & (v[:, 1] > .03) & (v[:, 1] < .06)
if (n[out] * v[out] * [1, 0, 1]).sum(-1).mean() < 0:
    t, n = t[:, ::-1], -n

clay = Scan(scan('clay_fired-pot'), .8, 1., (1.05, .95, .85))
glaze = Scan(scan('glaze_worn-pot'), .7, .9, (1., 1., 1.))


def paint(p, n):
    a = np.arctan2(p[:, 2], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 2])
    u, w = a / (2 * np.pi) * 3, np.where(np.abs(n[:, 1]) > .8, r, p[:, 1]) / .20
    body = clay.at(u, w)
    g = glaze.at(u, w)
    lum = g.mean(-1, keepdims=True) / max(g.mean(), 1e-3)
    fine = N1.fbm(p * 90, 1., 3)
    wide = N1.fbm(p * 22 + 7, 1., 2)
    dark = mix(hexc('#1d2b2c'), hexc('#3c5148'), step(.45, .75, wide)) * (.72 + .30 * lum)
    pale = mix(hexc('#b9a684'), hexc('#cdbd9b'), step(.35, .7, wide)) * (.82 + .20 * lum)
    inside = (r < np.interp(p[:, 1], [.012, .0155, .028, .049, .0765, .079], [.050, .053, .0755, .092, .1, .1015])) & (p[:, 1] > .0115)
    runs = .021 + .006 * np.sin(a * 5 + 1.) * np.sin(a * 2.) + .005 * N1.fbm(np.stack([np.cos(a), np.sin(a), a * 0], -1) * 6, 1., 2)
    outside = mix(body * .85, dark, step(runs - .0008, runs + .0008, p[:, 1]))
    outside = mix(outside, dark * .6, np.exp(-((p[:, 1] - runs - .0018) / .0013) ** 2) * .7)      # it gathered at its lower edge
    ring = np.exp(-((p[:, 1] - .0655 - .0007 * np.sin(a * 3 + .5)) / .0017) ** 2)
    pale = mix(pale, hexc('#5a3018'), step(.35, .6, ring + .15 * (fine - .5)) * .85)
    pale = pale * (1 - .28 * step(.05, .0, r))[:, None] if pale.ndim == 2 else pale
    c = np.where(inside[:, None], pale, outside)
    c = mix(c, hexc('#6b4526'), step(.0762, .0775, p[:, 1]) * step(.25, .6, fine) * .9)      # worn down to the clay at the rim
    return c * (.90 + .20 * fine)[:, None]


size = 256
at = xatlas.Atlas()
at.add_mesh(v.astype(np.float32), t.astype(np.uint32), n.astype(np.float32))
co, po = xatlas.ChartOptions(), xatlas.PackOptions()
co.max_iterations = 4
po.padding, po.resolution, po.bilinear = 2, size, False
at.generate(co, po)
m, idx, uv = at[0]
m, idx = m.astype(int), idx.astype(int)
uv = uv * np.array([at.width, at.height], float) / max(at.width, at.height, size)
img = bake(size, uv, idx, dict(p=v[m], n=n[m]), lambda q: np.concatenate([np.clip(paint(q['p'], q['n']), 0, 1), np.ones((len(q['p']), 1))], -1))[:, :, :3]
g = Glb()
g.add('Noodle_Bowl', v[m], n[m], uv, idx, g.material('Noodle_Bowl'))
g.save(os.path.join(OUT, 'bowl.glb'))
picture(os.path.join(OUT, 'bowl.png'), img)
settings(os.path.join(OUT, 'bowl.png'))
print('%d triangles, %s .. %s' % (len(idx), v.min(0).round(3), v.max(0).round(3)))

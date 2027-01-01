"""The dinner plate (game/plates): thrown stoneware, a warm pale glaze with one brushed brown line, bare clay underneath. Of one family with the noodle bowl.
   python plates.py SCANS_DIR game/plates"""
import os
import sys

import numpy as np

SRC, OUT = sys.argv[1:3]
sys.argv = [sys.argv[0], SRC, OUT, 'nothing']                 # only its helpers
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_bakery import N1, lathe, normals, settings  # noqa: E402
from scans import Scan  # noqa: E402
from sdfkit import Glb, bake, hexc, mix, picture, step  # noqa: E402

scan = lambda n: os.path.join(SRC, n)
# from the middle of its underside, round the rim, to the middle of its floor. The inside is `wall` and `holds` in game/plates/part.gd
OUTER = [(.001, .003), (.058, .003), (.0605, .000), (.067, .000), (.069, .0045), (.1020, .0075), (.1200, .0135), (.1385, .0220), (.1455, .0248)]
INNER = [(.1468, .0272), (.1440, .0286), (.1370, .0262), (.1200, .0188), (.1075, .0132), (.0980, .0117), (.0500, .0109), (.001, .0107)]
v, t = lathe(OUTER + INNER, 26)
a = np.arctan2(v[:, 2], v[:, 0])
v = v * (1 + .005 * np.sin(2 * a + 1.) + .003 * np.sin(3 * a))[:, None] ** np.array([1, 0, 1])      # by hand on a wheel: not quite round
v[:, 1] += .0006 * np.sin(2 * a + .4) * step(.10, .145, np.hypot(v[:, 0], v[:, 2]))                 # nor quite flat
v, n, t = normals(v, t)
top = (np.hypot(v[:, 0], v[:, 2]) < .09) & (v[:, 1] > .0104)
if n[top][:, 1].mean() < 0:
    t, n = t[:, ::-1], -n

clay = Scan(scan('clay_fired-pot'), .75, .95, (1.05, .95, .85), crop=(0, .68, .32, 1.))
fine_ = Scan(scan('food_flour-close'), .6, 1., (1., 1., 1.))
worn = Scan(scan('mortar_plaster-broken'), .55, 1., (1., 1., 1.), crop=(.0, .25, .5, .75))


def even(c):
    """how much lighter or darker than usual the scan is here"""
    g = c.mean(-1, keepdims=True)
    return g / max(g.mean(), 1e-3)


def paint(p, n):
    a = np.arctan2(p[:, 2], p[:, 0])
    r = np.hypot(p[:, 0], p[:, 2])
    u, w = p[:, 0] / .16 + .5, p[:, 2] / .16 + .5
    body = mix(hexc('#7c6044'), hexc('#a88660'), step(.2, .8, np.clip(even(clay.at(u, w))[:, 0] - .5, 0, 1)))
    grain, spots = even(fine_.at(u * 2, w * 2)), even(worn.at(u * .8 + .1, w * .8 + .3))
    fine = N1.fbm(p * 90, 1., 3)
    wide = N1.fbm(p * 20 + 7, 1., 2)
    round_ = np.stack([np.cos(a) * .2, np.sin(a) * .2, r * 9], -1)
    wheel = N1.fbm(round_ * 14 + 3, 1., 2)                     # the fingers' lines, round and round
    pale = mix(hexc('#ac9773'), hexc('#cdb98f'), step(.3, .75, wide)) * (.62 + .38 * grain) * (.90 + .10 * spots)
    pale = pale * (.93 + .14 * wheel)[:, None]
    pale = mix(pale, hexc('#8d7b5c'), step(.62, .80, fine) * .35)                                           # iron specks in the clay under it
    inside = n[:, 1] > .05
    # two brush lines on the slope: a broad one where the brush was full, a thin one under it
    run = .0012 * np.sin(a * 3 + .5) + .0008 * np.sin(a * 7 + 2.)
    full = .75 + .25 * np.cos(a - 1.1) + .35 * (fine - .5)
    broad = np.exp(-(np.abs(r - .1285 - run) / .0042) ** 4)
    thin = np.exp(-(np.abs(r - .1195 - run * .6) / .0011) ** 4)
    line = np.clip(broad * full + thin * .75 * full, 0, 1)
    pale = mix(pale, hexc('#4e2f1c') * (.85 + .3 * wide[:, None]), np.clip(line, 0, .92))
    # what knives and spoons leave in the flat of it, and dirt where it bends up
    cuts = np.zeros(len(p))
    for k in range(15):                                        # all the same way, and none over another: crossed lines would be a cross
        b = .5 + .22 * np.sin(k * 3.7)
        d = np.array([np.cos(b), np.sin(b)])
        side = (k - 7) * .0105 + .002 * np.sin(k * 2.3)
        o = np.array([-np.sin(.5), np.cos(.5)]) * side + np.array([np.cos(.5), np.sin(.5)]) * .045 * np.sin(k * 2.39996)
        q = p[:, [0, 2]] - o
        along, off = q @ d, q @ np.array([-d[1], d[0]])
        off = off + 4. * along ** 2 * (k % 3 - 1)
        cuts = np.maximum(cuts, np.exp(-(off / .00050) ** 2) * step(.014 + .004 * (k % 3), .008, np.abs(along)) * (.5 + .5 * (k % 2)))
    pale = mix(pale, hexc('#8a7a60'), cuts * .55)
    pale = pale * (1 - .20 * np.exp(-((r - .1035) / .006) ** 2))[:, None]
    under = mix(body, pale, step(.090 + .004 * np.sin(a * 4), .0915 + .004 * np.sin(a * 4), r) * .9)          # the glaze stops before the foot
    under = mix(under, body * .7, np.exp(-((r - .091 - .004 * np.sin(a * 4)) / .0016) ** 2) * .6)
    c = np.where(inside[:, None], pale, under)
    c = mix(c, hexc('#7a5433'), step(.1425, .1455, r) * step(.35, .60, fine + .15 * np.sin(a * 2)) * .85)     # worn down to the clay at the rim
    return c * (.92 + .16 * fine)[:, None]


# its picture: seen from above at the left, from below and smaller at the right
W, H = 512, 336
up = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1] > 0
V, N, U, T = [], [], [], []
for side, (x, y, size) in ((up, (168, 168, 164)), (~up, (424, 88, 84))):
    own, t_ = np.unique(t[side], return_inverse=True)
    T.append(t_.reshape(-1, 3) + sum(map(len, V)))
    V.append(v[own])
    N.append(n[own])
    U.append(np.stack([x + v[own, 0] / .1485 * size, y + v[own, 2] / .1485 * size], -1) / [W, H])
v, n, uv, idx = np.concatenate(V), np.concatenate(N), np.concatenate(U), np.concatenate(T)
img = bake((W, H), uv, idx, dict(p=v, n=n), lambda q: np.concatenate([np.clip(paint(q['p'], q['n']), 0, 1), np.ones((len(q['p']), 1))], -1))[:, :, :3]
g = Glb(2048)
g.add('Dinner_Plate', v, n, uv, idx, g.material('Dinner_Plate'))
os.makedirs(OUT, exist_ok=True)
g.save(os.path.join(OUT, 'plate.glb'))
picture(os.path.join(OUT, 'plate.png'), img)
settings(os.path.join(OUT, 'plate.png'))
print('%d triangles, %s .. %s' % (len(idx), v.min(0).round(4), v.max(0).round(4)))

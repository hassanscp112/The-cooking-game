"""The other cook, seen from the outside: a hood, a dark face, two warm eyes and a short cloak.   python make_cook.py OUT_DIR
Zero is the middle of the head, between the eyes; it looks to -Z."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import *  # noqa

OUT = sys.argv[1]
N1, N2 = Noise(8), Noise(31)


def shell(p):
    q = p - [0, 1.5, 1.5]
    head = ellipsoid(q, (0, 0, 0), (12.2, 15.5, 14))
    peak = cone(p, (0, 12, 6), (0, 15.5, 19), 6.5, 1.4)                 # the hood ends in a soft point at the back
    head = smin(head, peak, 6)
    a = np.arctan2(p[..., 0], -p[..., 2])
    y = p[..., 1]
    down = np.clip((-13 - y) / 42, 0, 1)
    R = 13 + 15 * down ** .62 + 1.3 * np.sin(a * 6 + .5) * down + .8 * np.sin(a * 11) * down
    cape = (np.hypot(p[..., 0] / 1.22, (p[..., 2] - 2.5) / .92) - R) * .62
    cape = np.maximum(cape, np.maximum(y + 11, -y - 52 - 2.2 * np.sin(a * 6)))
    d = smin(head, cape, 5)
    collar = np.hypot(np.hypot(p[..., 0] / 1.1, p[..., 2] - 2) - 13.5, (y + 14 + .10 * p[..., 2]) * 1.0) - 2.6
    return smin(d, collar, 1.6)


def hood(p):
    d = shell(p)
    d = np.maximum(d, -(d + 1.3))                                       # cloth, not a statue
    hole = ellipsoid(p, (0, -1.2, -12), (8.6, 10.8, 13.5))
    d = smax(d, -hole, 1.2)
    brim = np.abs(ellipsoid(p, (0, -1.2, -10.6), (9.3, 11.5, 13)))
    rim = np.maximum(brim - 1.25, np.abs(shell(p)) - 1.9)
    rim = np.maximum(rim, p[..., 2] + 4)
    d = smin(d, rim, .8)
    return np.maximum(d, -52 - p[..., 1])


def face(p):
    d = ellipsoid(p, (0, 0, 1.5), (9.6, 12, 9.5))
    nose = cone(p, (0, 0, -7), (0, -2.6, -10.8), 1.7, 2.1)
    d = smin(d, nose, 1.6)
    brow = cone(p, (-4.6, 3.6, -6.6), (4.6, 3.6, -6.6), 1.5, 1.5)
    return smin(d, brow, 1.6)


def paint_hood(at):
    p, n, ao = at['p'], at['n'], at['ao']
    a = np.arctan2(p[..., 0], -p[..., 2])
    w = N1.fbm(p * [1, .35, 1], .22, 4)
    c = mix(hexc('#ffffff') * .60, hexc('#ffffff') * .95, step(.36, .66, w))
    alpha = np.zeros(len(p))
    hem = step(-47.5, -48.2, p[..., 1])
    zig = step(.9, .4, np.abs(np.abs((a * 4.5) % 1 - .5) * 6 - 1.4 + p[..., 1] + 45.2)) * step(.9, .3, np.abs(p[..., 1] + 45.2) - 1.4)
    c = mix(c, hexc('#f0d79a'), np.maximum(hem, zig * .95))
    alpha = np.maximum(alpha, np.maximum(hem, zig))
    patch = step(.6, .3, np.maximum(np.abs(a * 26 - 22), np.abs(p[..., 1] + 32)) - 4)
    c = mix(c, hexc('#8f6a3c'), patch)
    alpha = np.maximum(alpha, patch)
    c = c * (.32 + .68 * ao)[:, None]
    return np.concatenate([c, alpha[:, None]], -1)


def paint_face(at):
    p, n, ao = at['p'], at['n'], at['ao']
    w = N2.fbm(p, .3, 3)
    c = mix(hexc('#2a1a1c'), hexc('#4a2f2a'), step(.4, .65, w))
    c = mix(c, hexc('#7a4a38'), step(-8, -11.5, p[..., 2]) * .8)
    return np.concatenate([c * (.5 + .5 * ao)[:, None], np.ones((len(p), 1))], -1)


def paint_eye(at):
    p = at['p']
    side = np.sign(p[..., 0])
    d = np.hypot(p[..., 0] - side * 3.5, p[..., 1] - 1.0)
    c = mix(hexc('#ffcf5e'), hexc('#ff9a2e'), step(.5, 1.7, d))
    c = mix(c, hexc('#241109'), step(.62, .45, d))
    return np.concatenate([c, np.ones((len(p), 1))], -1)


def eyes(p):
    return np.minimum(sphere(p, (-3.6, 1.0, -7.2), 1.75), sphere(p, (3.6, 1.0, -7.2), 1.75))


g = Glb()
mat = g.material('Cook')
out = []
for name, f, pt, lo, hi, cell, tris, size, reach in (
        ('Hood', hood, paint_hood, (-37, -57, -33), (37, 26, 36), .8, 1300, 256, 7), ('Face', face, paint_face, (-13, -15, -14), (13, 15, 13), .5, 260, 64, 3),
        ('Eyes', eyes, paint_eye, (-7, -3, -10.5), (7, 5, -4), .2, 120, 64, 1)):
    v, t = mesh(f, lo, hi, cell, tris)
    n = normals_of(f, v, .2)
    m, t, uv = unwrap(v, t, 2, size)
    v, n = v[m], n[m]
    out.append((name, v, n, uv, t, bake(size, uv, t, dict(p=v, n=n, ao=occlusion(f, v, n, reach)), pt), size))
    print(name, len(t), 'triangles')
sheet = np.ones((256, 512, 4))
at = {'Hood': (0, 0), 'Face': (256, 0), 'Eyes': (256, 64)}
V, N, U, T, o = [], [], [], [], 0
for name, v, n, uv, t, img, s in out:
    x, y = at[name]
    sheet[y:y + s, x:x + s] = img
    uv = (uv * s + [x, y]) / [512, 256]
    if name == 'Eyes':
        g.add('Eyes', v * .01, n, uv, t, mat)
    else:
        V.append(v), N.append(n), U.append(uv), T.append(t + o)
        o += len(v)
g.add('Hood', np.concatenate(V) * .01, np.concatenate(N), np.concatenate(U), np.concatenate(T), mat)
picture(os.path.join(OUT, 'cook.png'), sheet)
g.save(os.path.join(OUT, 'cook.glb'))

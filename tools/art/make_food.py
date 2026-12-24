"""Onion, carrot and walnut, plus the skin of the dough.   python make_food.py OUT_DIR"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import *  # noqa

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
N1, N2 = Noise(5), Noise(21)
ang = lambda p: np.arctan2(p[..., 2], p[..., 0])
rad = lambda p: np.hypot(p[..., 0], p[..., 2])


def onion(p):
    a, y = ang(p), p[..., 1]
    q = p - [0, 3.5, 0]
    r = np.linalg.norm(q * [1, 1.1, 1], axis=-1)
    lobes = .07 * np.sin(a * 5 + .6) + .05 * np.sin(a * 9)
    d = (r - 3.85 - lobes * step(0, 2, rad(p))) * .9
    neck = cone(p, (0, 6.2, 0), (.35, 8.6, .15), 1.15, .34)
    d = smin(d, neck, 1.2)
    d = smin(d, cone(p, (.3, 8., .1), (.9, 9.3, .3), .3, .12), .2)
    root = np.min([cone(p, (0, .5, 0), (np.cos(t) * .75, -.12, np.sin(t) * .75), .3, .1) for t in np.arange(6) * 1.05 + .3], 0)
    return smin(d, root, .25)


def paint_onion(at):
    p, n, ao = at['p'], at['n'], at['ao']
    a, y = ang(p), p[..., 1]
    st = N1.fbm(np.stack([np.cos(a) * 3.2, y * .12, np.sin(a) * 3.2], -1), 1.7, 3)
    c = mix(hexc('#b8641f'), hexc('#e0983c'), step(.38, .62, st))
    c = mix(c, hexc('#f0c27a'), step(.60, .74, st) * .8)
    c = mix(c, hexc('#7d3714'), step(.40, .30, st) * .7)
    c = mix(c, hexc('#c98b45'), step(6.6, 8.2, y) * .8)
    c = mix(c, hexc('#6b4a24'), step(8.4, 9.2, y))
    c = mix(c, hexc('#cdb288'), step(.45, .05, y) * .9)
    peel = step(.60, .63, N2.fbm(p, .22, 2)) * step(1, 2, y) * step(6.5, 5.5, y)     # a patch where the paper skin has come off
    c = mix(c, mix(hexc('#e9c98f'), hexc('#f7e6bd'), step(.4, .6, st)), peel * .85)
    return c * (.45 + .55 * ao)[:, None]


def carrot(p):
    z = p[..., 2]
    t = np.clip((z + 9.2) / 15.2, 0, 1)                 # tip at -Z, crown at +Z
    R = .22 + 1.78 * t ** .72
    R = R + .055 * np.sin(z * 3.1) + .04 * np.sin(z * 5.3 + 1)
    c = np.stack([.18 * np.sin(z * .35), 1.95 - .85 * (1 - t) ** 1.4 + 0 * z], -1)
    d = (np.linalg.norm(p[..., :2] - c, axis=-1) - R) * .8
    d = smax(d, z - 6.0, .9)
    d = smax(d, -9.2 - z, .1)
    for x, y, h, k in ((-.35, 2.3, 8.2, .3), (.3, 2.1, 7.6, .34), (0, 1.6, 7.9, .28), (.1, 2.6, 7.4, .3)):
        d = smin(d, cone(p, (x * .5, 1.95 + (y - 1.95) * .5, 5.4), (x, y, h), k, k * .72), .25)
    return d


def paint_carrot(at):
    p, n, ao = at['p'], at['n'], at['ao']
    z = p[..., 2]
    st = N1.fbm(p * [1, 1, .35], 1.3, 3)
    c = mix(hexc('#d95f16'), hexc('#f58a2c'), step(.36, .64, st))
    c = mix(c, hexc('#ffb45c'), step(.62, .75, st) * .7)
    a = np.arctan2(p[..., 1] - 1.7, p[..., 0])
    ring = np.abs(((z + .35 * np.sin(a * 2 + z)) / 1.35) % 1 - .5) * 1.35
    c = mix(c, hexc('#93390f'), step(.14, .04, ring) * step(.35, .5, N2(np.stack([a * 1.5, z * .8, z * 0], -1))) * .85)
    c = mix(c, hexc('#7f8f36'), step(5.3, 6.1, z))
    c = mix(c, hexc('#4c6b24'), step(6.2, 7.6, z))
    c = mix(c, hexc('#8a4a20'), step(-8.0, -9.1, z) * .7)
    return c * (.42 + .58 * ao)[:, None]


def walnut(p):
    q = p - [0, 1.65, 0]
    r = np.linalg.norm(q * [1, .96, 1.04], axis=-1)
    n = N1.fbm(p + 9, 1.05, 2) - .5
    seam = .16 * np.exp(-(q[..., 0] / .22) ** 2)
    return (r - 1.56 - .42 * n - seam) * .72


def paint_walnut(at):
    p, n, ao = at['p'], at['n'], at['ao']
    k = N1.fbm(p + 9, 1.05, 2)
    c = mix(hexc('#8a5a2e'), hexc('#d3a568'), step(.38, .62, k))
    c = mix(c, hexc('#5a3517'), step(.42, .34, k) * .8)
    c = mix(c, hexc('#e2bd84'), np.exp(-(p[..., 0] / .2) ** 2) * .6)
    return c * (.4 + .6 * ao)[:, None]


g = Glb()
mat = g.material('Food')
sheets = []
for i, (name, f, pt, lo, hi, tris, size, reach) in enumerate((
        ('Onion', onion, paint_onion, (-4.8, -.6, -4.8), (4.8, 10, 4.8), 420, 128, 1.6),
        ('Carrot', carrot, paint_carrot, (-3, -1, -10), (3, 4.5, 9), 380, 128, 1.2),
        ('Walnut', walnut, paint_walnut, (-2.4, -.6, -2.4), (2.4, 4, 2.4), 150, 64, .8))):
    v, t = mesh(f, lo, hi, .1 if name != 'Walnut' else .08, tris)
    v[:, 1] -= v[:, 1].min()
    ff = f
    n = normals_of(f, v)
    m, t, uv = unwrap(v, t, 2, size)
    v, n = v[m], n[m]
    img = bake(size, uv, t, dict(p=v, n=n, ao=occlusion(f, v, n, reach)), pt)
    sheets.append((name, v, n, uv, t, img))
sheet = np.zeros((256, 256, 3))
place = {'Onion': (0, 0, 128), 'Carrot': (128, 0, 128), 'Walnut': (0, 128, 64)}
for name, v, n, uv, t, img in sheets:
    x, y, s = place[name]
    sheet[y:y + s, x:x + s] = img
    g.add(name, v * .01, n, (uv * s + [x, y]) / 256, t, mat)
    print(name, len(t), 'triangles', v.min(0).round(2), v.max(0).round(2))
picture(os.path.join(OUT, 'food.png'), sheet)
g.save(os.path.join(OUT, 'food.glb'))

# dough: seen from above, floured, slightly warmer towards the rim
s = 192
Y, X = np.meshgrid(np.arange(s), np.arange(s), indexing='ij')
p = np.stack([X / 24., Y / 24., X * 0 + 3.], -1)
r = np.hypot(X - s / 2, Y - s / 2) / (s / 2)
f1, f2 = N1.fbm(p, 1.1, 4), N2.fbm(p, 2.6, 3)
c = mix(hexc('#e6c890'), hexc('#f6e3b8'), step(.36, .64, f1))
c = mix(c, hexc('#d3a96a'), step(.72, 1.0, r) * .55)
c = mix(c, hexc('#fffaea'), step(.55, .70, f2) * .75)                 # flour
c = mix(c, hexc('#b98c50'), step(.30, .24, f2) * .5)
bub = N2(p, 5.)
c = mix(c, hexc('#c79a5c'), step(.86, .93, bub) * .7)
picture(os.path.join(OUT, 'dough.png'), c)

"""The clearing around the cart: ground, firs, undergrowth and the painted distance.   python make_forest.py OUT_DIR"""
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import *  # noqa

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
N1, N2, N3 = Noise(2), Noise(17), Noise(40)
g0 = np.random.default_rng(12)


# ------------------------------------------------------------ the distance: rows of firs that melt into evening haze
def distance():
    W, H = 1024, 256
    Y, X = np.meshgrid(np.arange(H), np.arange(W), indexing='ij')
    th = X / W * 2 * np.pi
    P = np.stack([np.cos(th) * 7.6, np.sin(th) * 7.6, Y / 26.], -1)
    up = 1 - Y / H
    sky = mix(hexc('#f3c27c'), hexc('#c9a988'), step(.22, .42, up))
    sky = mix(sky, hexc('#6f8f96'), step(.36, .72, up))
    sky = mix(sky, hexc('#33505f'), step(.68, 1., up))
    cl = N1.fbm(P * [1, 1, 2.6], .75, 4)
    sky = mix(sky, hexc('#ffdba0'), step(.55, .70, cl) * step(.8, .35, up) * .65)
    sky = mix(sky, hexc('#4a5f69'), step(.46, .32, cl) * step(.35, .8, up) * .5)
    c = sky
    rows = [('#a9a184', .285, 40, .10, 5), ('#76806c', .27, 30, .15, 8), ('#4b5f52', .245, 24, .21, 12), ('#2c4239', .20, 17, .27, 17)]
    for col, base, n, tall, wide in rows:
        mask = np.zeros((H, W), bool)
        for k in range(n * 2):
            cx = g0.random() * W
            hgt = (tall * (.55 + .7 * g0.random()) + base - .15) * H
            w = wide * (.7 + .7 * g0.random())
            dx = np.abs((X - cx + W / 2) % W - W / 2)
            t = (H - Y) / hgt                                      # 0 at the foot, 1 at the top
            saw = .72 + .28 * ((t * 9 + .3 * np.sin(cx)) % 1)
            mask |= (dx < w * np.clip(1.02 - t, 0, 1) ** .85 * (1.35 - saw) * 1.6 + (t < 1.03) * .6) & (t < 1.03)
        mask |= up < base - .10 + .03 * N2(P * [1.6, 1.6, 0], 1.)
        shade = N3.fbm(P * [2, 2, 1.4], 1.6, 3)
        tone = mix(hexc(col) * .84, hexc(col) * 1.12, step(.35, .65, shade))
        edge = mask & ~ndimage.binary_erosion(mask, iterations=1)
        tone = np.where(edge[..., None], hexc(col) * .74, tone)
        c = np.where(mask[..., None], tone, c)
        c = np.where(mask[..., None], mix(c, hexc('#d9b98a'), step(.27, .02, up) * .30), c)
    c = mix(c, hexc('#5c5f45'), step(.07, .0, up))
    picture(os.path.join(OUT, 'distance.png'), c)


# ------------------------------------------------------------ ground: trodden earth in the middle, moss and needles outside
def ground():
    s = 640
    Y, X = np.meshgrid(np.arange(s), np.arange(s), indexing='ij')
    M = 22.                                                       # metres across
    x, y = (X / s - .5) * M, (Y / s - .5) * M
    P = np.stack([x + 30, y + 30, x * 0 + 4], -1)
    r = np.hypot(x / 1.25, y) + 1.6 * (N1.fbm(P, .55, 3) - .5)
    path = np.abs(y + 3.2 - .35 * x * np.sin(x * .28)) + 1.0 * (N2.fbm(P, .8, 2) - .5)
    f = N1.fbm(P, 2.2, 4)
    earth = mix(hexc('#7a5d3c'), hexc('#a5814f'), step(.36, .64, f))
    earth = mix(earth, hexc('#5f452c'), step(.40, .28, N2.fbm(P, 3.1, 3)) * .8)
    moss = mix(hexc('#3f5230'), hexc('#6e7d3d'), step(.36, .66, N3.fbm(P, 2.6, 4)))
    moss = mix(moss, hexc('#8a6a3a'), step(.58, .72, N2.fbm(P, 1.4, 3)) * .8)
    t = np.maximum(step(3.6, 2.6, r), step(1.25, .7, path) * .9)
    c = mix(moss, earth, t)
    for k in range(900):                                          # leaves, needles, pebbles
        cx, cy = g0.random(2) * s
        d = np.hypot((cx / s - .5) * M, (cy / s - .5) * M)
        a, w, h = g0.random() * 3.14, 1.1 + g0.random() * 1.9, .7 + g0.random() * .9
        x0, x1, y0, y1 = int(max(cx - 5, 0)), int(min(cx + 6, s)), int(max(cy - 5, 0)), int(min(cy + 6, s))
        yy, xx = np.mgrid[y0:y1, x0:x1]
        u = (xx - cx) * np.cos(a) + (yy - cy) * np.sin(a)
        v = -(xx - cx) * np.sin(a) + (yy - cy) * np.cos(a)
        m = (u / w) ** 2 + (v / h) ** 2 < 1
        col = hexc(['#b8762f', '#8f4a22', '#c79a4a', '#6b5a35', '#a39a85', '#847b68'][g0.integers(0, 6) if d < 4 else g0.integers(0, 4)])
        c[y0:y1, x0:x1][m] = col
        m2 = ((u - .8) / w) ** 2 + ((v - 1.) / h) ** 2 < 1
        c[y0:y1, x0:x1][m2 & ~m] *= .72
    # soft shade where the cart stands
    q = np.maximum(np.maximum(np.abs(x) - 1.35, np.abs(y) - .45), 0)
    q = np.hypot(np.maximum(np.abs(x) - 1.35, 0), np.maximum(np.abs(y) - .45, 0))
    c = c * (1 - .62 * step(.75, .0, q))[..., None]
    picture(os.path.join(OUT, 'ground.png'), c)


# ------------------------------------------------------------ fir
def fir(p, seed=0.):
    y = p[..., 1]
    a = np.arctan2(p[..., 2], p[..., 0])
    r = np.hypot(p[..., 0], p[..., 2])
    d = cone(p, (0, -10, 0), (4, 520, 3), 15, 3)
    for k in range(5):
        t = a + k * 1.2 + seed
        root = cone(p, (0, 14, 0), (np.cos(k * 1.257 + seed) * 34, -5, np.sin(k * 1.257 + seed) * 34), 7, 3)
        d = smin(d, root, 7)
    for i in range(6):
        y0 = 150 + i * 66.
        R = 118 - i * 17.5
        h = 118 - i * 5
        t = np.clip((y - y0) / h, 0, 1)
        fr = 1 + .15 * np.sin(a * 6 + i * 1.7 + seed) + .08 * np.sin(a * 11 + i)
        skirt = (r - R * fr * (1 - t) ** 1.15 - 2) * .55
        under = (y0 + 16 * (1 - np.clip(r / R, 0, 1)) - 7 * np.sin(a * 6 + i * 1.7 + seed) - y) * .8
        d = smin(d, smax(smax(skirt, under, 5), y - y0 - h, 4), 3)
    return d


def paint_fir(at):
    p, n, ao = at['p'], at['n'], at['ao']
    y = p[..., 1]
    a = np.arctan2(p[..., 2], p[..., 0])
    r = np.hypot(p[..., 0], p[..., 2])
    st = N1.fbm(np.stack([a * 5, y * .035, r * .02], -1), 1.6, 4)
    bark = mix(hexc('#4a3426'), hexc('#7d5c3f'), step(.38, .64, N2.fbm(np.stack([a * 4, y * .03, y * 0], -1), 1.5, 3)))
    bark = mix(bark, hexc('#2c1e18'), step(.44, .36, N2.fbm(np.stack([a * 7, y * .02, y * 0], -1), 1.3, 2)) * .8)
    bark = mix(bark, hexc('#5e6b34'), step(.52, .66, st) * step(80, 10, y) * .8)
    leaf = mix(hexc('#1f4034'), hexc('#3f6b48'), step(.36, .66, st))
    leaf = mix(leaf, hexc('#6f9455'), step(.60, .75, st) * step(-.2, .5, n[..., 1]) * .7)
    leaf = mix(leaf, hexc('#16261f'), step(-.1, -.7, n[..., 1]) * .8)
    c = mix(bark, leaf, np.maximum(step(17, 21, r) * step(140, 146, y), step(400, 420, y)))
    return c * (.45 + .55 * ao)[:, None]


# ------------------------------------------------------------ undergrowth cards
def cards():
    s = 64
    sheet = np.zeros((s, s * 3, 4))
    Y, X = np.meshgrid(np.arange(s) + .5, np.arange(s) + .5, indexing='ij')
    for k in range(3):
        img = np.zeros((s, s, 4))
        for b in range(20 if k != 1 else 8):
            x0 = s / 2 + g0.normal() * (9 if k != 1 else 3)
            lean = g0.normal() * (.55 if k != 1 else .9) + (x0 - s / 2) * .02
            tall = (24 + g0.random() * 30) if k != 1 else 34 + g0.random() * 22
            t = (s - Y) / tall
            cx = x0 + lean * tall * t ** 1.8
            w = (1.7 * (1 - t) + .4) if k == 0 else (1.4 + 7. * np.sin(np.clip(t, 0, 1) * 3.0) * (.45 + .55 * ((t * 9) % 1)) if k == 1 else 1.3 * (1 - t) + .4)
            m = (np.abs(X - cx) < w) & (t < 1) & (t > 0)
            col = hexc([['#4e6331', '#6f8040', '#39502c'], ['#4a6a38', '#5f7f42', '#345430'], ['#8a8246', '#a8924e', '#6a6a38']][k][b % 3])
            tone = mix(col * .55, col * 1.1, np.clip(t * 1.3, 0, 1))
            img[m] = np.concatenate([tone[m], np.ones((m.sum(), 1))], -1)
        if k == 2:
            for b in range(7):
                cx, cy = s / 2 + g0.normal() * 12, 12 + g0.random() * 22
                m = np.hypot(X - cx, Y - cy) < 2.1
                img[m] = np.append(hexc(['#e9d9b0', '#d98a4a'][b % 2]), 1)
        sheet[:, k * s:(k + 1) * s] = img
    rgb = sheet[..., :3]
    a = sheet[..., 3] > 0
    near = ndimage.distance_transform_edt(~a, return_distances=False, return_indices=True)
    sheet[..., :3] = rgb[near[0], near[1]]
    picture(os.path.join(OUT, 'plants.png'), sheet)


distance(), ground(), cards()
g = Glb()
mat = g.material('Fir')
v, t = mesh(fir, (-140, -12, -140), (140, 610, 140), 10., 900)
n = normals_of(fir, v, 1.5)
m, t, uv = unwrap(v, t, 2, 256)
v, n = v[m], n[m]
img = bake(256, uv, t, dict(p=v, n=n, ao=occlusion(fir, v, n, 40)), paint_fir)
g.add('Fir', v * .01, n, uv, t, mat)
picture(os.path.join(OUT, 'fir.png'), img)
g.save(os.path.join(OUT, 'forest.glb'))
print('fir', len(t), 'triangles')

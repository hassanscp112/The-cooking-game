"""What the five from far away have with them besides themselves, see game/fame/README.md: the cloth their gift is tied up in, closed and spread out, and how they draw themselves on their slips.
   python3 tools/art/fame.py SCANS game/fame
bundle.glb (Tied, Open), bundle.png (grey: each has its own colour), hoods.png (28 dots each, in the order of Specials.ALL). Centimetres in here, metres in the game."""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan  # noqa: E402
from sdfkit import Glb, Noise, bake, cone, ellipsoid, mesh, normals_of, occlusion, picture, smax, smin, step, unwrap  # noqa: E402

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
CLOTH = Scan(os.path.join(SCANS, 'cloth_linen'), 0., 1.)
soft = Noise(5)
lum = lambda c: c @ [.3, .59, .11]
W = 256


def weave(p, n, much):
    g = lum(CLOTH.on(p, n, much))
    return np.clip(1 + (g / g.mean() - 1) * 1.1, .55, 1.5)[:, None]


# ------------------------------------------------------------ tied up: round and heavy below, all folds run to the knot, and two corners stick out of that, both to its front: four of them, or two in one line, would be a cross from above
def tied(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    a = np.arctan2(z, x)
    r = np.hypot(x, z)
    up = np.clip((y - 5.) / 6.5, 0, 1)
    folds = (.10 + .55 * up) * np.sin(a * 9 + 1.6 * np.sin(a * 2) + .5) + .25 * up * np.sin(a * 17 + 1)
    d = ellipsoid(p, (0, 4.6, 0), (10.6, 5.0, 9.6)) + .6 * (soft(p, .28) - .5)
    d = smin(d, cone(p, (0, 7.6, 0), (0, 11.4, 0), 5.6, 1.5), 2.2) - folds * .5 * step(3., 9., y) - .0 * r
    d = smin(d, ellipsoid(p, (0, 11.9, 0), (2.2, 1.35, 1.9)), .35)                                                    # the knot,
    for b, l, h in ((.55, 6.6, 1.6), (2.35, 7.4, 1.0)):                                                                  # and the corners
        c, s = np.cos(b), np.sin(b)
        q = np.stack([x * c + z * s, y, -x * s + z * c], -1)
        t = np.clip((q[..., 0] - 1.2) / l, 0, 1)
        mid = 12.2 + h * np.sin(t * 2.3) - 2.6 * t ** 2
        wide = .9 + 1.5 * np.sin(np.pi * np.clip(t * .9, 0, 1))
        e = np.hypot((q[..., 2] - .3 * np.sin(t * 5)) / wide * .42, q[..., 1] - mid - .5 * np.cos(q[..., 2] * 1.6)) - .40 * (1 - .4 * t)
        e = smax(e * .7, np.maximum(1.0 - q[..., 0], q[..., 0] - l - .6), .3)
        d = smin(d, e, .25)
    return smax(d, -y, .4)


def tied_paint(at):
    p, n = at['p'], at['n'] / np.maximum(np.linalg.norm(at['n'], axis=-1, keepdims=True), 1e-9)
    c = np.array([[.80, .79, .76]]) * weave(p, n, 6.) * (.86 + .28 * soft(p, .35))[:, None]
    o = occlusion(tied, p, n, 1.6)
    dirt = step(2.2, .2, p[:, 1]) * .30
    return np.clip(c * (1 - .62 * (1 - o))[:, None] * (1 - dirt)[:, None], 0, 1)


# ------------------------------------------------------------ spread out: lies flat but for what the folds have left in it, and one corner doesn't want to
HX, HZ, N = 15.0, 13.6, 20


def high(x, z):
    """a cloth that was tied: creases run to its middle, the rim waves"""
    p = np.stack([x, 0 * x, z], -1)
    a, r = np.arctan2(z, x), np.hypot(x / HX, z / HZ)
    h = .25 + .16 * (1 + np.sin(a * 9 + 1.6 * np.sin(a * 2))) * np.clip(r * 1.4 - .15, 0, 1) + .35 * (soft(p, .22) - .3)
    rim = np.clip((np.maximum(np.abs(x) / HX, np.abs(z) / HZ) - .72) / .28, 0, 1)
    h += rim ** 2 * (.45 + .55 * np.sin(a * 5 + 1.1))
    h += 1.5 * np.clip((x / HX + z / HZ - 1.45) / .55, 0, 1) ** 2                                       # the corner
    return np.maximum(h, .12)


def spread():
    u = np.linspace(-1, 1, N + 1)
    X, Z = np.meshgrid(u, u, indexing='ij')
    in_ = .05 * (1 - Z ** 2), .06 * (1 - X ** 2)                                                       # its sides are drawn in a little
    x = HX * X * (1 - in_[0]) + .25 * np.sin(Z * 4)
    z = HZ * Z * (1 - in_[1]) + .25 * np.sin(X * 5 + 1)
    y = high(x, z)
    top = np.stack([x, y, z], -1).reshape(-1, 3)
    e = .05
    n = np.stack([(high(x - e, z) - high(x + e, z)) / (2 * e), np.ones_like(x), (high(x, z - e) - high(x, z + e)) / (2 * e)], -1).reshape(-1, 3)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    at = lambda i, j: i * (N + 1) + j
    t = []
    for i in range(N):
        for j in range(N):
            a, b, c, d = at(i, j), at(i, j + 1), at(i + 1, j + 1), at(i + 1, j)
            t += [(a, b, c), (a, c, d)] if (i + j) % 2 else [(a, b, d), (b, c, d)]
    edge = [at(i, 0) for i in range(N)] + [at(N, j) for j in range(N)] + [at(i, N) for i in range(N, 0, -1)] + [at(0, j) for j in range(N, 0, -1)]
    low = top[edge] * [1, 0, 1]
    low[:, 1] = np.maximum(top[edge][:, 1] - .9, 0)                                                     # its underside, as far as one can look below the rim
    out = np.stack([low[:, 0] / HX, 0 * low[:, 0], low[:, 2] / HZ], -1)
    out /= np.linalg.norm(out, axis=-1, keepdims=True)
    k, m = len(top), len(edge)
    v = np.concatenate([top, top[edge], low])
    n = np.concatenate([n, out, out])
    for i in range(m):
        a, b = k + i, k + (i + 1) % m
        t += [(a, b, a + m), (b, b + m, a + m)]
    uv = np.stack([.5 + .012 + (v[:, 0] / HX * .5 + .5) * .476, .5 * (.024 + (v[:, 2] / HZ * .5 + .5) * .952)], -1)
    return v, n, uv, np.array(t)


def spread_paint(size):
    y, x = (np.mgrid[:size, :size] + .5) / size * 2 - 1
    p = np.stack([x * HX, 0 * x, y * HZ], -1).reshape(-1, 3)
    n = np.tile([[0, 1., 0]], (len(p), 1))
    c = np.array([[.82, .81, .78]]) * weave(p, n, 6.) * (.88 + .24 * soft(p, .3))[:, None]
    h = high(p[:, 0], p[:, 2])
    e = .5
    hollow = (high(p[:, 0] - e, p[:, 2]) + high(p[:, 0] + e, p[:, 2]) + high(p[:, 0], p[:, 2] - e) + high(p[:, 0], p[:, 2] + e)) / 4 - h
    c *= np.clip(1 - 3.2 * np.maximum(hollow, 0) - .9 * np.maximum(.30 - h, 0), .5, 1.1)[:, None]
    r = np.maximum(np.abs(x), np.abs(y)).reshape(-1)
    c *= (1 - .30 * step(.905, .93, r) * step(.965, .94, r))[:, None]                                    # the hem
    return np.clip(c, 0, 1).reshape(size, size, 3)


glb = Glb()
mat = glb.material('Cloth')
v, t = mesh(tied, (-12, -1, -12), (12, 16.5, 12), .40, 560)
m, idx, uv = unwrap(v, t, 2, W)
n = normals_of(tied, v)
sheet = np.zeros((W, W, 3))
sheet[:, :W // 2] = bake((W // 2, W), uv, idx, dict(p=v[m], n=n[m]), tied_paint)
glb.add('Tied', v[m] * .01, n[m], uv * [.5, 1], idx, mat)
ov, on, ouv, ot = spread()
sheet[:W // 2, W // 2:] = spread_paint(W // 2)
sheet[W // 2:, W // 2:] = .6
glb.add('Open', ov * .01, on, ouv, ot, mat)
glb.save(os.path.join(OUT, 'bundle.glb'))
picture(os.path.join(OUT, 'bundle.png'), sheet)
print('tied %d triangles, %s .. %s cm; open %d' % (len(t), v.min(0).round(1), v.max(0).round(1), len(ot)))

# ------------------------------------------------------------ how they draw themselves: as evening.py does it for the others. No two lines cross
S = 28


def hood(d, x, y, w, h):
    d.ellipse([x - w, y - h, x + w, y + h], outline=255)
    d.ellipse([x - w + 3, y - h + 3, x + w - 3, y + h - 3], fill=255)


sheet = Image.new('L', (S * 5, S), 0)
for i, who in enumerate(['dune', 'cliff', 'diver', 'frost', 'leaf']):
    im = Image.new('L', (S, S), 0)
    d = ImageDraw.Draw(im)
    if who == 'dune':                                                      # a cloth wound round its head, in turns
        d.ellipse([4, 2, 23, 24], outline=255)
        for a, b in ((6, 9), (9, 12)):
            d.arc([5, a - 4, 22, b + 1], 195, 345, fill=255)
        d.ellipse([9, 10, 18, 20], fill=255)
        d.line([5, 22, 2, 27], fill=255)
        d.line([22, 22, 25, 27], fill=255)
        d.arc([5, 19, 22, 27], 20, 160, fill=255)
    elif who == 'cliff':                                                   # a pointed hood, and the rope over one shoulder
        d.line([13, 1, 7, 9, 6, 15, 9, 21, 13, 23, 17, 21, 20, 15, 19, 9, 13, 1], fill=255)
        d.ellipse([9, 9, 17, 19], fill=255)
        d.ellipse([18, 16, 27, 27], outline=255)
        d.ellipse([20, 18, 25, 25], outline=255)
    elif who == 'diver':                                                   # a round helmet with a window, on its collar
        d.ellipse([5, 1, 22, 19], outline=255)
        d.ellipse([9, 5, 18, 14], outline=255)
        d.ellipse([11, 7, 16, 12], fill=255)
        d.polygon([(7, 20), (20, 20), (25, 27), (2, 27)], outline=255)
    elif who == 'frost':                                                   # fur all round its face
        d.ellipse([8, 7, 19, 20], fill=255)
        for k in range(13):
            a = k / 13 * 2 * np.pi
            x, y = 13.5 + 9.5 * np.cos(a), 13.5 + 10.5 * np.sin(a)
            d.ellipse([x - 2, y - 2, x + 2, y + 2], outline=255)
    else:                                                                  # one large leaf for a hat
        d.ellipse([7, 6, 20, 26], outline=255)
        d.polygon([(1, 12), (7, 6), (14, 2), (20, 6), (26, 12), (19, 11), (8, 11)], outline=255, fill=0)
        d.ellipse([10, 14, 17, 23], fill=255)
    sheet.paste(im, (i * S, 0))
a = np.asarray(sheet)
Image.fromarray(np.dstack([a * 0 + 255] * 3 + [a]).astype(np.uint8)).save(os.path.join(OUT, 'hoods.png'))

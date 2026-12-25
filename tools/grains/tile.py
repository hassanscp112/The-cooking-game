"""A heap of loose grains seen from above, as a tile that repeats:   python tools/grains/tile.py game/grains/grains.png [round]
round: lentils and peas instead of rice.
Every grain is a small spindle lying on the others, worked out one by one, 20 cm on 256 dots, half as big again as life so that it can be seen.
r: light and shade on it   g: a number of its own (which kind it is, how pale)   b: how high it lies   a: 1"""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter

N, BIG = 256, 4
S = N * BIG
rng = np.random.default_rng(4)
z = np.full((S, S), -1e9)
gid = np.zeros((S, S))
nx, ny, nz = np.zeros((S, S)), np.zeros((S, S)), np.ones((S, S))
MM = S / 200.                                             # dots a millimetre
ROUND = len(sys.argv) > 2
COUNT = 2300 if ROUND else 3600
levels = np.sort(rng.random(COUNT) ** 1.0) * 6.0          # how high each lies, mm: the last ones on top
ids = rng.permutation(COUNT) / COUNT
for k in range(COUNT):
    L, W = rng.normal(5.2, .5) * MM, rng.normal(1.55, .12) * MM           # half length, half width
    if ROUND:
        L = W = rng.normal(3.1, .2) * MM
    a, tip = rng.random() * np.pi, rng.normal(0, .22)
    cx, cy = rng.random(2) * S
    r = int(L + 2)
    X, Y = np.meshgrid(np.arange(-r, r + 1), np.arange(-r, r + 1))
    u, v = X * np.cos(a) + Y * np.sin(a), -X * np.sin(a) + Y * np.cos(a)
    v = v - (0 if ROUND else .30) * W * (u / L) ** 2                         # a little bent
    q = np.clip(u / L, -1, 1)
    w = W * np.power(np.maximum(1 - np.abs(q) ** (2 if ROUND else 2.6), 0), .5 if ROUND else .55)           # blunt at both ends
    ok = (np.abs(v) < w) & (np.abs(u) < L)
    hh = np.sqrt(np.maximum(w ** 2 - v ** 2, 0))
    zz = levels[k] * MM + hh * (.55 if ROUND else .9) + u * np.sin(tip)
    ii, jj = (Y + int(cy)) % S, (X + int(cx)) % S
    top = ok & (zz > z[ii, jj])
    i, j = ii[top], jj[top]
    z[i, j] = zz[top]
    gid[i, j] = ids[k]
    lean = v / np.maximum(w, 1e-6)
    m = np.stack([-np.sin(a) * lean, np.cos(a) * lean, np.sqrt(np.maximum(1 - lean ** 2, .04))], -1)
    m[..., 0] -= np.cos(a) * np.sin(tip) * .8 - np.cos(a) * np.sign(u) * np.maximum(np.abs(q) - .75, 0) * 2.2
    m[..., 1] -= np.sin(a) * np.sin(tip) * .8 - np.sin(a) * np.sign(u) * np.maximum(np.abs(q) - .75, 0) * 2.2
    m /= np.linalg.norm(m, axis=-1, keepdims=True)
    nx[i, j], ny[i, j], nz[i, j] = m[top].T
z = np.where(z < -1e8, 0, z) / MM
light = np.clip(nx * -.42 + ny * -.50 + nz * .76, 0, 1)
soft = gaussian_filter(z, 3.2 * MM * .6, mode='wrap')
deep = np.clip((soft - z) / 2.6, 0, 1)                                   # between the grains it is dark
near = np.clip((gaussian_filter(z, 1.0 * MM, mode='wrap') - z) / 1.4, 0, 1)
shade = np.clip((.40 + .66 * light) * (1 - .72 * deep) * (1 - .45 * near), 0, 1)


def down(x):
    return x.reshape(N, BIG, N, BIG).mean((1, 3))


mid = BIG // 2
high = np.clip((z - z.min()) / (z.max() - z.min()), 0, 1)
out = np.stack([down(shade), gid[mid::BIG, mid::BIG], down(high)], -1)
Image.fromarray((np.clip(out, 0, 1) * 255).round().astype('uint8')).save(sys.argv[1])
print('shade', out[..., 0].mean().round(3), out[..., 0].std().round(3))

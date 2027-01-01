"""A heap of dry chickpeas seen from above, as a tile that repeats:   python tools/grains/chickpeas.py game/grains/chickpeas.png
Every one is a small ball with a beak and a furrow, turned its own way and laid on the others; 20 cm on 256 dots, half as big again as life.
r: light and shade on it   g: a number of its own   b: how high it lies   a: 1, as in tile.py"""
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, maximum_filter

N, BIG = 256, 4
S = N * BIG
MM = S / 200.
rng = np.random.default_rng(7)
z = np.full((S, S), -1e9)
gid = np.zeros((S, S))
crease = np.zeros((S, S))
# one chickpea as a cloud of points: +x its beak
u = rng.normal(size=(90000, 3))
u /= np.linalg.norm(u, axis=1, keepdims=True)
beak = np.exp(-(np.arccos(np.clip(u @ np.array([.94, .33, 0]), -1, 1)) / .40) ** 2)
furrow = np.exp(-(u[:, 2] / .17) ** 2) * np.clip((u[:, 0] + .35) / .8, 0, 1) * np.clip((u[:, 1] + .3) / .5, 0, 1)
lobes = .05 * np.abs(u[:, 2])
pea = u * (1 + .30 * beak - .15 * furrow + lobes)[:, None] * [1.02, .95, 1.0]
dark = np.maximum(furrow * .8, np.clip((beak - .75) * 3, 0, 1) * .7)
# laid where there is still room, in a few layers: none lies inside another
spots = []
for level in range(5):
    tries = 0
    mine = []
    while tries < 6000:
        p = rng.random(2) * S
        tries += 1
        if all(np.hypot(*((p - q + S / 2) % S - S / 2)) > 9.6 * MM for q in mine):
            mine.append(p)
    spots += [(level * 3.1 + rng.normal(0, .5), p) for p in mine]
for k, (up, (cx, cy)) in enumerate(spots):
    q, _ = np.linalg.qr(rng.normal(size=(3, 3)))
    p = pea @ q.T * rng.normal(5.5, .35) * MM
    i, j = (np.round(p[:, 1] + cy).astype(int)) % S, (np.round(p[:, 0] + cx).astype(int)) % S
    h = np.full((S, S), -1e9)
    order = np.argsort(p[:, 2])
    i, j, zz, d = i[order], j[order], p[order, 2] + up * MM, dark[order]
    h[i, j] = zz                                              # the highest one comes last
    c = np.zeros((S, S))
    c[i, j] = d
    top = h > z
    z[top], gid[top], crease[top] = h[top], ((k * .6180339) % 1), c[top]
hole = z < -1e8
z[hole] = z[~hole].min()
z /= MM
z = gaussian_filter(z, .8, mode='wrap')
gy, gx = np.roll(z, -2, 0) - np.roll(z, 2, 0), np.roll(z, -2, 1) - np.roll(z, 2, 1)
n = np.stack([-gx * MM / 4, -gy * MM / 4, np.ones_like(z)], -1)
n /= np.linalg.norm(n, axis=-1, keepdims=True)
light = np.clip(n[..., 0] * -.42 + n[..., 1] * -.50 + n[..., 2] * .76, 0, 1)
soft = gaussian_filter(maximum_filter(z, int(3 * MM), mode='wrap'), 2.0 * MM, mode='wrap')
deep = np.clip((soft - z - 1.5) / 7.0, 0, 1)
shade = np.clip((.36 + .68 * light) * (1 - .80 * deep) * (1 - .42 * gaussian_filter(crease, 1.0, mode='wrap')), 0, 1)


def down(x):
    return x.reshape(N, BIG, N, BIG).mean((1, 3))


mid = BIG // 2
high = np.clip((z - z.min()) / (z.max() - z.min()), 0, 1)
out = np.stack([down(shade), gid[mid::BIG, mid::BIG], down(high)], -1)
Image.fromarray((np.clip(out, 0, 1) * 255).round().astype('uint8')).save(sys.argv[1])
print(len(spots), 'chickpeas, shade', out[..., 0].mean().round(3), out[..., 0].std().round(3))

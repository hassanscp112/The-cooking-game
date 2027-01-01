"""Great heaped clouds that stand on the edge of the sea, as painters love them: thousands of round heads on each other, wide at the foot, torn flat below. One picture, a column for each.
r, g: which way it faces (right, up), b: how deep it lies in a fold (1 deep), a: there is cloud. Laid out and lit by game/lands/ocean/tower.gdshader.
python3 towers.py shows them lit at /tmp/w/towers.png"""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, label

CELL = (384, 288)
MANY = 4


def heap(seed):
    w, h = CELL
    g = np.random.default_rng(seed)
    balls = []
    mid, high = g.uniform(.34, .66), g.uniform(.74, .88)        # a mountain: the next columns lean on the highest, and it falls off to both sides. A lone pillar with a lump on it would look like somebody standing there
    peaks = [(mid, high)]
    for _ in range(9):
        x = g.uniform(.08, .92)
        peaks.append((x, max(high * (1 - 1.45 * abs(x - mid)) * g.uniform(.72, 1.0), .18)))
    for x, top in peaks:                                       # each column of rising air: wide heads, the widest at two thirds of its height
        n = int(26 * top)
        for i in range(n):
            f = i / n
            r = (.060 + .050 * np.sin(np.pi * min(f * 1.15, 1)) + g.uniform(-.014, .022)) * (.7 + .5 * top)
            s = (.13 * (1 - f) + .060) * (.6 + top)
            balls.append((x + g.normal(0, s), f * top * .86 + .05, g.normal(0, .07), r))
    for _ in range(60):
        x = g.uniform(.04, .96)
        balls.append((x, g.uniform(.0, .10), g.uniform(-.1, .1), g.uniform(.035, .075) * (1 - abs(x - .5))))
    big = np.array(balls)
    more = [big]
    last = big
    for size, each in ((.46, 11), (.42, 8)):                   # smaller heads sit on the bigger ones, towards the light and the eye
        k = np.repeat(last, each, 0)
        d = g.normal(size=(len(k), 3))
        d[:, 1] += .45
        d[:, 2] = -np.abs(d[:, 2])
        d /= np.linalg.norm(d, axis=1)[:, None]
        r = k[:, 3] * size * g.uniform(.6, 1.15, len(k))
        last = np.concatenate([k[:, :3] + d * (k[:, 3] * .86)[:, None], r[:, None]], 1)
        more.append(last)
    b = np.concatenate(more)
    lo, hi = (b[:, 0] - b[:, 3] * 1.05).min(), (b[:, 0] + b[:, 3] * 1.05).max()
    k = .96 / (hi - lo) * 1.0
    b[:, 0] = (b[:, 0] - (lo + hi) / 2) * min(k, .84) * w + w / 2
    b[:, 3] *= min(k / .84, 1.)
    b[:, 1:] *= h
    b[:, 1] = h - 14 - b[:, 1]
    b[:, 3] = np.maximum(b[:, 3], 1.2)
    z = np.full((h, w), 1e9)
    nx, ny = np.zeros((h, w)), np.zeros((h, w))
    for x, y, d, r in b:
        x0, x1, y0, y1 = int(max(x - r, 0)), int(min(x + r + 2, w)), int(max(y - r, 0)), int(min(y + r + 2, h))
        if x1 <= x0 or y1 <= y0:
            continue
        v, u = np.mgrid[y0:y1, x0:x1]
        u, v = (u - x) / r, (v - y) / r
        k = 1 - u * u - v * v
        at = d - np.sqrt(np.maximum(k, 0)) * r
        on = (k > 0) & (at < z[y0:y1, x0:x1])
        z[y0:y1, x0:x1][on] = at[on]
        nx[y0:y1, x0:x1][on] = u[on]
        ny[y0:y1, x0:x1][on] = -v[on]
    there = z < 1e8
    parts, many = label(there)                                 # no lump hangs loose over the others
    there = parts == np.argmax(np.bincount(parts.ravel())[1:]) + 1
    zz = np.where(there, z, 0)
    wide = lambda a, s: gaussian_filter(a * there, s) / np.maximum(gaussian_filter(there.astype(float), s), .02)
    smooth = wide(zz, 9)
    fold = np.clip((zz - smooth) / 12 + .35, 0, 1)
    gy, gx = np.gradient(smooth)                               # the great forms count more than the small heads
    bx, by = np.clip(gx * 1.3, -1, 1), np.clip(-gy * 1.3, -1, 1)
    nx, ny = .42 * nx + .75 * bx, .42 * ny + .75 * by
    n = np.maximum(np.hypot(nx, ny), 1)
    nx, ny = nx / n, ny / n
    foot = h - 14 + 5 * np.sin(np.arange(w) * .05 + seed) + 3 * np.sin(np.arange(w) * .17)
    a = there & (np.arange(h)[:, None] < foot)
    return (np.stack([nx * .5 + .5, ny * .5 + .5, fold, a], -1) * 255).astype(np.uint8)


def towers(to):
    Image.fromarray(np.concatenate([heap(s) for s in (3, 8, 14, 23)], 1)).save(to)


if __name__ == '__main__':
    import os
    os.makedirs('/tmp/w', exist_ok=True)
    towers('/tmp/w/raw.png')
    p = np.asarray(Image.open('/tmp/w/raw.png')).astype(float) / 255
    f = p[..., :2] * 2 - 1
    l = np.clip(f[..., 0] * .55 + f[..., 1] * .6 + .45 * np.sqrt(np.maximum(1 - (f ** 2).sum(-1), 0)), 0, 1) * (1 - .55 * p[..., 2]) + .1
    l = np.floor(l * 5 + .5) / 5
    c = np.array([95, 118, 142]) + (np.array([236, 230, 216]) - np.array([95, 118, 142])) * l[..., None]
    c = np.where(p[..., 3:] > .5, c, [92, 122, 150])
    Image.fromarray(c.clip(0, 255).astype(np.uint8)).save('/tmp/w/towers.png')

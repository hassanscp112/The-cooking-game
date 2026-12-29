"""The clouds of a land as a picture all round (puffs.png, game/lands/sky.gdshader lights them): rays that go through real heaps of noise until they are thick.
And three more rows of mountains behind the last ones (horizon.png), and the blots of cloud shade that drift over the ground (drifting.png)."""
import functools
import json
import os

import numpy as np
from numba import njit, prange
from PIL import Image
from scipy import ndimage

from landkit import _noise1, noise, step


def _once(f):
    """does not paint a picture again that was made with the same numbers"""
    @functools.wraps(f)
    def g(path, *a, **k):
        note, told = '/tmp/lands_' + path.replace('/', '_') + '.json', json.dumps([f.__name__, a, k, open(__file__).read()])
        if not (os.path.exists(path) and os.path.exists(note) and open(note).read() == told):
            f(path, *a, **k)
            open(note, 'w').write(told)
    return g


@njit(cache=True)
def _thick(x, y, z, low, high, cover, long, flat, s):
    """how thick a cloud is at a place, 0 outside"""
    h = (y - low) / (high - low)
    if h < 0 or h > 1:
        return 0.
    a = _noise1(x / long, z / long / flat, .3, s) + .5 * _noise1(x / long * 2.1, z / long / flat * 2.1, 3.3, s + 1)
    a = a * .75 + cover - .52                                   # where a heap stands
    top = min(max(a * 2.2, 0.), 1.)                            # and how high it grows there
    if top <= 0:
        return 0.
    d = min(h * 9., 1.) * min((top - h) * 3., 1.)
    if d <= 0:
        return 0.
    q = long * .28
    e = abs(_noise1(x / q, y / q * 1.25, z / q, s + 5)) + .5 * abs(_noise1(x / q * 2.2, y / q * 2.6, z / q * 2.2, s + 6)) + .25 * abs(_noise1(x / q * 4.7, y / q * 5., z / q * 4.7, s + 7))
    return max(d - .15 - e * .85, 0.)


@njit(cache=True, parallel=True)
def _march(w, h, low, high, cover, long, flat, s, steps, dense):
    out = np.zeros((h, w, 4), np.float32)
    for i in prange(h):
        up = (1 - (i + .5) / h) * np.pi / 2
        if up < .015:
            continue
        for j in range(w):
            a = (j + .5) / w * 2 * np.pi
            dx, dy, dz = np.cos(a) * np.cos(up), np.sin(up), np.sin(a) * np.cos(up)
            t0, t1 = low / dy, high / dy
            t1 = min(t1, t0 + 5200.)
            if t0 > 26000:
                continue
            dt = (t1 - t0) / steps
            seen, gx, gy, gz, deep = 1., 0., 0., 0., 0.
            t = t0 + dt * ((i * 7 + j * 3) % 8) / 8.
            for k in range(steps):
                x, y, z = dx * t, dy * t, dz * t
                d = _thick(x, y, z, low, high, cover, long, flat, s)
                if d > 0:
                    o = 1 - np.exp(-d * dt * dense)
                    e = 30.
                    g = seen * o
                    gx -= g * (_thick(x + e, y, z, low, high, cover, long, flat, s) - d)
                    gy -= g * (_thick(x, y + e, z, low, high, cover, long, flat, s) - d)
                    gz -= g * (_thick(x, y, z + e, low, high, cover, long, flat, s) - d)
                    over = 0.                                  # how much cloud lies on top of it
                    for m in range(1, 4):
                        over += _thick(x, y + m * 90., z, low, high, cover, long, flat, s)
                    deep += g * min(over * .9, 1.)
                    seen *= 1 - o
                    if seen < .02:
                        break
                t += dt
            n = np.sqrt(gx * gx + gy * gy + gz * gz) + 1e-6
            gx, gy, gz = gx / n, gy / n, gz / n
            rx, rz = -np.sin(a), np.cos(a)                     # to the right on the picture, and up along it
            ux, uy, uz = -np.cos(a) * np.sin(up), np.cos(up), -np.sin(a) * np.sin(up)
            c = 1 - seen
            out[i, j, 0] = gx * rx + gz * rz
            out[i, j, 1] = gx * ux + gy * uy + gz * uz
            out[i, j, 2] = deep / max(c, 1e-3)
            out[i, j, 3] = c
    return out


@_once
def puffs(path, low=900., high=1700., cover=.5, long=1500., flat=1., seed=4, dense=.02, wide=2048, soft=.35):
    p = _march(wide, wide // 4, low, high, cover, long, flat, seed, 40, dense)
    a = p[..., 3]
    p[..., :2] = p[..., :2] * .5 + .5
    a = np.floor(np.clip((a - soft * .5) / (1 - soft), 0, 1) * 5 + .5) / 5      # its rim in a few steps, like everything here
    p[..., 3] = a
    Image.fromarray((np.clip(p, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(path)


@_once
def horizon(path, rows, seed=9, snow=2., wide=2048, tall=128, band=(-.03, .21)):
    """rows, the furthest first: (how far away 0 to 1, height in radians, how many peaks all round, how sharp 0 to 1)"""
    out = np.zeros((tall, wide, 4), np.uint8)
    a = np.linspace(0, 2 * np.pi, wide, endpoint=False)
    up = band[0] + (1 - (np.arange(tall) + .5) / tall)[:, None] * (band[1] - band[0])
    for k, (far, high, many, sharp) in enumerate(rows):
        ring = np.stack([np.cos(a), np.sin(a)], 1) * many
        c = noise(ring, 1., seed + k * 3, 6, .5, kind='crest')
        s = noise(ring * .5, 1., seed + k * 3 + 1, 4) * .5 + .5
        line = high * (sharp * c * 1.2 + (1 - sharp) * s) * (.6 + .5 * noise(ring * .22, 1., seed + 50 + k, 2))
        q = np.stack(np.broadcast_arrays(ring[None, :, 0], ring[None, :, 1], up * many * 1.6), -1).copy()
        n = noise(q, .42, seed + 20 + k, 5, .55, kind='crest')
        lean = np.clip(.5 + 3.2 * (np.roll(n, 1, 1) - n) * (wide / many / 90), 0, 1)
        there = up < line[None]
        out[..., 0][there] = int(far * 255)
        out[..., 1][there] = (np.broadcast_to(lean, there.shape)[there] * 255).astype(np.uint8)
        out[..., 2][there] = np.where((up + n * .02 > snow * high * .5)[there], 255, 0)
        out[..., 3][there] = 255
    Image.fromarray(out, 'RGBA').save(path)


@_once
def drifting(path, n=256):
    """soft blots that go on over the edges"""
    g = np.random.default_rng(5)
    s = 0
    for size, much in ((26, 1.), (12, .5), (5, .26), (2, .1)):
        k = ndimage.gaussian_filter(g.standard_normal((n, n)), size, mode='wrap')
        s = s + much * k / k.std()
    s = (s - s.mean()) / s.std() * .19 + .5
    Image.fromarray((np.clip(s, 0, 1) * 255).astype(np.uint8)).save(path)


if __name__ == '__main__':
    import sys
    import time
    t = time.time()
    puffs(sys.argv[1] + '/a.png')
    horizon(sys.argv[1] + '/h.png', [(.9, .10, 5, .8), (.7, .08, 6, .7), (.5, .06, 8, .5)])
    print(time.time() - t)

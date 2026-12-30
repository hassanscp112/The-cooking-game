"""The sky over the salt flat, all round as a picture (puffs.png, game/lands/sky.gdshader lights it): the towers that stand there in the weeks of rain.
Real balls that melt into each other, flat below, high and round above, few overhead and many far out, so that they stand once more upside down in the water.
After the steppe's sky (tools/art/lands/steppe_sky.py), with other clouds."""
import os

import numpy as np
from numba import njit, prange
from PIL import Image

from landkit import _noise1


def heaps(seed, base, reach=26000.):
    """every ball: x, y, z, radius; every cloud: middle, how far it reaches, how tall, its first and last ball"""
    g = np.random.default_rng(seed)
    balls, them, feet = [], [], []
    for k in range(900):
        a = g.random() * 2 * np.pi
        r = 1900 + (reach - 1900) * g.random() ** .95
        x, z = np.cos(a) * r, np.sin(a) * r
        big = g.random() < .34 * min(max((r - 6000) / 7000, 0), 1)
        long = g.uniform(1100, 1900) if big else g.uniform(260, 780) * (.75 if r < 4000 else 1.)
        if any(np.hypot(x - u, z - w) < (long + l) * 1.45 + 260 for u, w, l in feet) or len(feet) > 105:
            continue
        feet.append((x, z, long))
        tall = long * (g.uniform(.60, .98) if big else g.uniform(.36, .62))
        c, s = np.cos(a + np.pi / 2 + g.normal(0, .5)), np.sin(a + np.pi / 2 + g.normal(0, .5))
        first = len(balls)
        for i in range(18):                                    # the foot, that the flat belly cuts through
            b, q = g.random() * 6.28, np.sqrt(g.random()) * long
            u, w = np.cos(b) * q * 1.4, np.sin(b) * q * .7
            t = long * (g.uniform(.14, .30) * (1.1 - .7 * q / long) if big else g.uniform(.20, .36) * (1.1 - .5 * q / long))
            balls.append((x + u * c - w * s, base + t * g.uniform(.1, .5), z + u * s + w * c, t))
        n = 5 if big else 3
        tops = [(g.uniform(-1.0, 1.0), g.uniform(-.3, .3), g.uniform(.35, .80)) for _ in range(n)]
        tops[0] = (tops[0][0] * .5, tops[0][1], 1.)
        for i in range(34 if big else 15):
            m = tops[i % n]
            y = g.uniform(.08, 1.) * m[2]
            t = long * ((.30 - .10 * y) if big else (.38 - .15 * y)) * g.uniform(.72, 1.15) * (1.25 - .5 * abs(m[0]))
            u = long * (m[0] + g.normal(0, .20) * (1.2 - y))
            w = long * (m[1] + g.normal(0, .18) * (1.2 - y))
            balls.append((x + u * c - w * s, base + tall * y * .95, z + u * s + w * c, t))
        them.append((x, base + tall * .45, z, np.hypot(long * 1.95, tall * .8) * 1.02, tall, first, len(balls)))
    return np.array(balls), np.array(them)


@njit(cache=True)
def _far(x, y, z, b, i0, i1, base, seed, fine):
    """how far outside of a cloud a place lies, in metres; under 0 inside"""
    o = 1e9
    for i in range(i0, i1):
        d = np.sqrt((x - b[i, 0]) ** 2 + (y - b[i, 1]) ** 2 + (z - b[i, 2]) ** 2) - b[i, 3]
        h = max(70. - abs(o - d), 0.) / 70.
        o = min(o, d) - h * h * 70. * .25
    if o > 260.:
        return o - 130.
    for long, much, k in ((620., 120., 3), (300., 105., 0), (125., 60., 1), (52., 28., 2)):      # like a cauliflower: round outside, sharp where two lumps meet
        if k != 2 or fine:
            o -= much * abs(_noise1(x / long, y / long, z / long, seed + k))
    low = base + 16. * _noise1(x / 240., .5, z / 240., seed + 3)
    return max(o + 46., low - y)


@njit(cache=True, parallel=True)
def _look(w, h, b, c, base, seed):
    out = np.zeros((h, w, 4), np.float32)
    for i in prange(h):
        up = (1 - (i + .5) / h) * np.pi / 2
        if up < .010:
            continue
        dy = np.sin(up)
        for j in range(w):
            a = (j + .5) / w * 2 * np.pi
            dx, dz = np.cos(a) * np.cos(up), np.sin(a) * np.cos(up)
            seen, gx, gy, gz, deep = 1., 0., 0., 0., 0.
            done = np.zeros(len(c), np.bool_)
            for _ in range(10):                                # the nearest cloud on this ray that we have not been in yet
                best, bt = -1, 1e9
                for m in range(len(c)):
                    if done[m]:
                        continue
                    t = c[m, 0] * dx + c[m, 1] * dy + c[m, 2] * dz
                    if t < 0 or c[m, 0] ** 2 + c[m, 1] ** 2 + c[m, 2] ** 2 - t * t > c[m, 3] ** 2:
                        done[m] = True
                        continue
                    if t < bt:
                        best, bt = m, t
                if best < 0 or seen < .03:
                    break
                done[best] = True
                half = np.sqrt(max(c[best, 3] ** 2 - (c[best, 0] ** 2 + c[best, 1] ** 2 + c[best, 2] ** 2 - bt * bt), 0))
                t, end = max(bt - half, base / dy * .98), bt + half
                i0, i1 = int(c[best, 5]), int(c[best, 6])
                fine = bt < 9000
                soft = 20. + bt * .0012
                for _ in range(90):
                    if t > end or seen < .03:
                        break
                    x, y, z = dx * t, dy * t, dz * t
                    d = _far(x, y, z, b, i0, i1, base, seed, fine)
                    dt = max(abs(d) * .55, 14. + bt * .0007)
                    if d < 0:
                        o = 1 - np.exp(-min(-d / soft, 1.) * dt * .028)
                        g = seen * o
                        e = 12. + bt * .001
                        gx += g * (_far(x + e, y, z, b, i0, i1, base, seed, fine) - d)
                        gy += g * (_far(x, y + e, z, b, i0, i1, base, seed, fine) - d)
                        gz += g * (_far(x, y, z + e, b, i0, i1, base, seed, fine) - d)
                        deep += g * min(max(1.05 - (y - base) / c[best, 4] * 2.6, 0.), 1.)
                        seen *= 1 - o
                    t += dt
            n = np.sqrt(gx * gx + gy * gy + gz * gz) + 1e-6
            gx, gy, gz = gx / n, gy / n, gz / n
            k = 1 - seen
            out[i, j, 0] = gx * -np.sin(a) + gz * np.cos(a)
            out[i, j, 1] = gx * -np.cos(a) * np.sin(up) + gy * np.cos(up) - gz * np.sin(a) * np.sin(up)
            out[i, j, 2] = deep / max(k, 1e-3)
            out[i, j, 3] = k
    return out


def sky(path, seed=12, base=1150., wide=2048):
    note, told = '/tmp/lands_salt_sky.txt', '%s %s %s %s' % (os.path.abspath(path), seed, base, open(__file__).read())
    if os.path.exists(path) and os.path.exists(note) and open(note).read() == told:
        return                                                 # painted before with the same numbers
    b, c = heaps(seed, base)
    p = _look(wide, wide // 4, b, c, base, seed)
    p[..., :2] = p[..., :2] * .5 + .5
    p[..., 3] = np.floor(np.clip((p[..., 3] - .06) / .80, 0, 1) * 5 + .5) / 5
    Image.fromarray((np.clip(p, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(path)
    open(note, 'w').write(told)
    print(len(c), 'clouds')


if __name__ == '__main__':                                     # python salt_sky.py DIR SEED: the whole sky lit from the right, to look for faces in it
    import sys
    import time
    t = time.time()
    f = '%s/sky%s.png' % (sys.argv[1], sys.argv[2])
    if os.path.exists('/tmp/lands_salt_sky.txt'):
        os.remove('/tmp/lands_salt_sky.txt')
    sky(f, int(sys.argv[2]))
    q = np.asarray(Image.open(f)).astype(float) / 255
    n = q[..., :2] * 2 - 1
    lit = np.clip(n[..., 0] * .35 + n[..., 1] * .55 + .35 * np.sqrt(np.clip(1 - (n ** 2).sum(-1), 0, 1)) + .3, 0, 1) * (1 - .45 * q[..., 2])
    lit = np.floor(lit * 7 + .5)[..., None] / 7
    c = np.array([.42, .47, .54]) + (np.array([.92, .90, .85]) - [.42, .47, .54]) * lit
    back = np.array([.26, .40, .58]) * np.ones_like(c)
    Image.fromarray(((back + (c - back) * q[..., 3:]) * 255).astype(np.uint8)).save(f.replace('.png', '_lit.png'))
    print('%.0f s' % (time.time() - t))

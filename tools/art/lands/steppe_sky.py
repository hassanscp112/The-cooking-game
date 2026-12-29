"""The sky over the steppe, all round as a picture (puffs.png, game/lands/sky.gdshader lights it): fair weather heaps with flat bellies that stand in long rows
along the wind, so that they run together at the rim of the land, and thin hair of ice far above them."""
import os

import numpy as np
from numba import njit, prange
from PIL import Image

from landkit import _noise1

GO = np.arctan2(.447, .894)                                    # where the wind goes: WIND_GO in game/lands/steppe/wind.gdshaderinc


def heaps(seed, base, reach=30000., apart=2500.):
    """rows of clouds. Every ball: which cloud, x, y, z, radius; every cloud: middle, how far it reaches, its top"""
    g = np.random.default_rng(seed)
    c, s = np.cos(GO), np.sin(GO)
    balls, them = [], []
    for row in range(-13, 14):
        across = (row + .5) * apart + g.uniform(-.24, .24) * apart      # none of them straight over us: it would stand there like a pile
        along = -reach + g.uniform(0, 1500)
        while along < reach:
            long = g.uniform(330, 620) * (1.7 if g.random() < .30 else 1.)
            along += long * 1.25 + g.uniform(350, 1500) + (g.uniform(1500, 3200) if g.random() < .20 else 0)
            x, z = along * c - across * s, along * s + across * c
            along += long * 1.25
            if np.hypot(x, z) > reach or np.hypot(x, z) < 900:
                continue
            tall = long * g.uniform(.38, .80)
            k = len(them)
            first = len(balls)
            for i in range(12):                                # the foot: many balls side by side, that the flat belly cuts through
                a, r = g.random() * 6.28, np.sqrt(g.random()) * long
                u, w = np.cos(a) * r * 1.45, np.sin(a) * r * .66
                q = long * g.uniform(.20, .36) * (1.1 - .5 * r / long)
                balls.append((x + u * c - w * s, base + q * g.uniform(.1, .5), z + u * s + w * c, q))
            tops = [(g.uniform(-.75, .75), g.uniform(-.3, .3), g.uniform(.45, 1.)) for _ in range(3)]
            tops[0] = (tops[0][0] * .5, tops[0][1], 1.)
            for i in range(13):                                # and towers on it, not one but some, leaning with the wind
                m = tops[i % 3]
                y = g.uniform(.10, 1.) * m[2]
                q = long * (.34 - .15 * y) * g.uniform(.75, 1.15)
                u = long * (m[0] + g.normal(0, .20) * (1.2 - y)) + .22 * tall * y
                w = long * (m[1] + g.normal(0, .18) * (1.2 - y))
                balls.append((x + u * c - w * s, base + tall * y * .95, z + u * s + w * c, q))
            them.append((x, base + tall * .45, z, np.hypot(long * 1.95, tall) * 1.02, tall, first, len(balls)))
    return np.array(balls), np.array(them)


def thunder(seed, base, away):
    """one storm, five times as small and as near as it is: a long dark foot, three towers, and the flat top they spread out into. It stands over -x"""
    g = np.random.default_rng(seed)
    balls = []
    put = lambda side, y, deep, r: balls.append((-away - deep, base + y, -side, r))
    for i in range(44):
        side = g.uniform(-1, 1) * 1500
        put(side, g.uniform(10, 90), g.uniform(-260, 420), g.uniform(120, 260) * (1 - .45 * (abs(side) / 1500) ** 2))
    for mid, tall, fat in ((-240, 1120, 340), (120, 1150, 330), (520, 800, 270), (960, 450, 220), (-820, 430, 210)):
        for i in range(17):
            y = (i + .5) / 17
            r = fat * (1.05 - .42 * y) * g.uniform(.55, .85)
            put(mid + g.normal(0, .42) * fat + 120 * y, y * tall, g.normal(0, .35) * fat, r)
    for i in range(110):                                       # the wind up there pulls it out to one side
        u = g.random() ** .75
        side = -60 + (1420 * u if g.random() < .70 else -820 * u)
        put(side, 1130 + g.normal(0, 18) + 30 * u, g.normal(0, 220) * (1 - .4 * u), g.uniform(90, 150) * (1.12 - .62 * u))
    b = np.array(balls)
    return b, np.array([(-away, base + 600, 0., 2500., 1300., 0, len(b))])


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
    k = 1 / 300.
    o -= 115. * abs(_noise1(x * k, y * k, z * k, seed))        # like a cauliflower: round outside, sharp where two lumps meet
    k = 1 / 125.
    o -= 60. * abs(_noise1(x * k, y * k, z * k, seed + 1))
    if fine:
        k = 1 / 52.
        o -= 28. * abs(_noise1(x * k, y * k, z * k, seed + 2))
    low = base + 16. * _noise1(x / 240., .5, z / 240., seed + 3)
    return max(o + 46., low - y)


@njit(cache=True, parallel=True)
def _look(w, h, b, c, base, seed, hair):
    out = np.zeros((h, w, 4), np.float32)
    for i in prange(h):
        up = (1 - (i + .5) / h) * np.pi / 2
        if up < .012:
            continue
        dy = np.sin(up)
        for j in range(w):
            a = (j + .5) / w * 2 * np.pi
            dx, dz = np.cos(a) * np.cos(up), np.sin(a) * np.cos(up)
            seen, gx, gy, gz, deep = 1., 0., 0., 0., 0.
            done = np.zeros(len(c), np.bool_)
            for _ in range(14):                                # the nearest cloud on this ray that we have not been in yet
                best, bt = -1, 1e9
                for m in range(len(c)):
                    if done[m]:
                        continue
                    t = c[m, 0] * dx + c[m, 1] * dy + c[m, 2] * dz
                    if t < 0:
                        done[m] = True
                        continue
                    d2 = c[m, 0] ** 2 + c[m, 1] ** 2 + c[m, 2] ** 2 - t * t
                    if d2 > c[m, 3] ** 2:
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
                        hi = (y - base) / c[best, 4]
                        deep += g * min(max(1.05 - hi * 2.6, 0.), 1.)
                        seen *= 1 - o
                    t += dt
            n = np.sqrt(gx * gx + gy * gy + gz * gz) + 1e-6
            gx, gy, gz = gx / n, gy / n, gz / n
            rx, rz = -np.sin(a), np.cos(a)
            ux, uy, uz = -np.cos(a) * np.sin(up), np.cos(up), -np.sin(a) * np.sin(up)
            k = 1 - seen
            out[i, j, 0] = gx * rx + gz * rz
            out[i, j, 1] = gx * ux + gy * uy + gz * uz
            out[i, j, 2] = deep / max(k, 1e-3)
            out[i, j, 3] = k
            # hair of ice, 8 km up, combed by a wind of its own
            if hair and up > .10:
                t = 8000. / dy
                x, z = dx * t * .92 + dz * t * .39, -dx * t * .39 + dz * t * .92
                bend = 900. * _noise1(x / 9000., z / 9000., 1.5, seed + 9)
                q = _noise1(x / 14000., (z + bend) / 5200., .5, seed + 10) + .35
                l = _noise1(x / 5200., (z + bend) / 760., 2.5, seed + 11) * .6 + _noise1(x / 2600., (z + bend) / 330., 4.5, seed + 12) * .35
                v = min(max(q * 1.4, 0.), 1.) * min(max(l * 1.5 + .12, 0.), 1.) * min((up - .10) * 5., 1.) * .40
                if v > k:
                    out[i, j, 0], out[i, j, 1], out[i, j, 2], out[i, j, 3] = 0., .3, .15, v
    return out


def sky(path, seed=33, base=1250., wide=2048):
    note, told = '/tmp/lands_steppe_sky.txt', '%s %s %s %s' % (os.path.abspath(path), seed, base, open(__file__).read())
    if os.path.exists(path.replace('puffs', 'storm')) and os.path.exists(path) and os.path.exists(note) and open(note).read() == told:
        return                                                 # painted before with the same numbers
    b, c = heaps(seed, base)
    p = _look(wide, wide // 4, b, c, base, seed, True)
    p[..., :2] = p[..., :2] * .5 + .5
    a = p[..., 3]
    p[..., 3] = np.floor(np.clip((a - .06) / .80, 0, 1) * 5 + .5) / 5
    Image.fromarray((np.clip(p, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(path)
    b, c = thunder(7, 270., 1900.)                             # and the storm: 56 degrees to both sides, 45 up (game/lands/steppe/storm.gdshader)
    p = _look(wide, wide // 4, b, c, 270., 71, False)[wide // 8:, wide // 2 - 320:wide // 2 + 320]
    p[..., :2] = p[..., :2] * .5 + .5
    p[..., 3] = np.floor(np.clip((p[..., 3] - .06) / .80, 0, 1) * 5 + .5) / 5
    Image.fromarray((np.clip(p, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(path.replace('puffs', 'storm'))
    open(note, 'w').write(told)
    print(len(c), 'clouds')


if __name__ == '__main__':                                     # python steppe_sky.py DIR/puffs.png: how it looks lit from the right
    import sys
    sky(sys.argv[1])
    for f in (sys.argv[1], sys.argv[1].replace('puffs', 'storm')):
        q = np.asarray(Image.open(f)).astype(float) / 255
        n = q[..., :2] * 2 - 1
        lit = np.clip(n[..., 0] * .35 + n[..., 1] * .55 + .35 * np.sqrt(np.clip(1 - (n ** 2).sum(-1), 0, 1)) + .3, 0, 1) * (1 - .45 * q[..., 2])
        lit = np.floor(lit * 7 + .5)[..., None] / 7
        c = np.array([.42, .47, .54]) + (np.array([.92, .90, .85]) - [.42, .47, .54]) * lit
        back = np.array([.30, .42, .56]) * np.ones_like(c)
        Image.fromarray(((back + (c - back) * q[..., 3:]) * 255).astype(np.uint8)).save(f.replace('.png', '_lit.png'))

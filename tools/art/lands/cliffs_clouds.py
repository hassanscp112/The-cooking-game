"""Single clouds for a sky in which they really sail along (game/lands/cliffs/deck.gdshader): each a heap with a flat belly, seen from four heights, from far away to nearly
overhead. One picture for all: a column for each cloud, a row for each height (ROWS, degrees over the edge of the world). What the colours mean: as in puffs.png (clouds.py).
python3 cliffs_clouds.py shows it lit, at /tmp/w/fleet.png."""
import numpy as np
from numba import njit, prange
from PIL import Image

from landkit import _noise1

ROWS = (5., 22., 44., 70.)
CELL = (256, 160)
MANY = 8
WIDE = 960.                                                    # metres from side to side of a cell


def lumps(seed):
    """half as long, half as deep, how high, where its peak stands"""
    g = np.random.default_rng(seed)
    return np.array([g.uniform(330, 440), g.uniform(170, 235), g.uniform(190, 330), g.uniform(-.4, .4)])


@njit(cache=True)
def _thick(x, y, z, l, s):
    if y < 0 or y > l[2]:
        return 0.
    u, v = x / l[0], z / l[1]
    r = u * u + v * v
    if r >= 1:
        return 0.
    h = y / l[2]
    a = _noise1(x / 190, z / 190, .3, s) + .5 * _noise1(x / 85, z / 85, 3.3, s + 1)
    p = u - l[3]
    top = (1 - r * r * r) * (.56 + .62 * a) * (.62 + .5 * np.exp(-p * p * 3.))      # how high it grows at this place
    top = .80 * np.tanh(top / .80 * 1.15)                      # broad heads: none may end in a point
    top = max(top, .42 * (1 - r))                             # no holes in the belly: two of them are eyes
    if top <= .04:
        return 0.
    d = min(h * 14. + .2, 1.) * min((top - h) * 3.4, 1.)
    if d <= 0:
        return 0.
    e = abs(_noise1(x / 118, y / 96, z / 118, s + 5)) + .5 * abs(_noise1(x / 48, y / 40, z / 48, s + 6)) + .28 * abs(_noise1(x / 21, y / 19, z / 21, s + 7))
    return max(d - .10 - e * .74, 0.)


@njit(cache=True, parallel=True)
def _march(w, h, wide, up, l, s, steps, dense):
    out = np.zeros((h, w, 4), np.float32)
    ux, uy, uz = 0., np.cos(up), np.sin(up)                    # one looks along +z and up, so up on the picture leans back towards the eye
    dx, dy, dz = 0., np.sin(up), np.cos(up)
    dot = wide / w
    for i in prange(h):
        for j in range(w):
            a, b = (j + .5 - w / 2) * dot, (h / 2 - i - .5) * dot
            px, py, pz = a, 90 + b * uy, -b * dy
            seen, gx, gy, gz, deep = 1., 0., 0., 0., 0.
            dt = 1100. / steps
            t = -550. + dt * ((i * 7 + j * 3) % 8) / 8.
            for k in range(steps):
                x, y, z = px + dx * t, py + dy * t, pz + dz * t
                d = _thick(x, y, z, l, s)
                if d > 0:
                    o = 1 - np.exp(-d * dt * dense)
                    e = 14.
                    g = seen * o
                    gx -= g * (_thick(x + e, y, z, l, s) - d)
                    gy -= g * (_thick(x, y + e, z, l, s) - (_thick(x, y - e, z, l, s) if y > e else 0.)) * .5
                    gz -= g * (_thick(x, y, z + e, l, s) - d)
                    over = 0.
                    for m in range(1, 5):
                        over += min(_thick(x, y + m * 38., z, l, s), .5)
                    deep += g * min(over * .5, 1.)
                    seen *= 1 - o
                    if seen < .02:
                        break
                t += dt
            n = np.sqrt(gx * gx + gy * gy + gz * gz) + 1e-6
            c = 1 - seen
            out[i, j, 0] = gx / n
            out[i, j, 1] = (gy * uy - gz * dy) / n
            out[i, j, 2] = deep / max(c, 1e-3)
            out[i, j, 3] = c
    return out


def fleet(path, seed=3, soft=.3):
    w, h = CELL
    out = np.zeros((h * len(ROWS), w * MANY, 4), np.float32)
    for k in range(MANY):
        l = lumps(seed * 100 + k)
        for r, up in enumerate(ROWS):
            p = _march(w, h, WIDE, np.radians(up), l, seed * 10 + k * 3, 90, .035)
            p[..., :2] = p[..., :2] * .5 + .5
            p[..., 3] = np.floor(np.clip((p[..., 3] - soft * .5) / (1 - soft), 0, 1) * 5 + .5) / 5
            p[0], p[-1], p[:, 0], p[:, -1] = 0, 0, 0, 0
            out[r * h:(r + 1) * h, k * w:(k + 1) * w] = p
    Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), 'RGBA').save(path)


if __name__ == '__main__':
    import time
    t = time.time()
    fleet('/tmp/w/fleet_raw.png')
    p = np.asarray(Image.open('/tmp/w/fleet_raw.png')).astype(float) / 255
    f = p[..., :2] * 2 - 1
    n = np.dstack([f, np.sqrt(np.maximum(1 - (f ** 2).sum(-1), .02))])
    sun = np.array([-.5, .75, .43])
    lit = np.clip((n @ sun) * .62 + .42, 0, 1) * (.55 + .45 * (1 - p[..., 2]))
    lit = np.floor(lit * 7 + .5) / 7
    col = np.array([.36, .40, .47]) + lit[..., None] * (np.array([.86, .87, .86]) - np.array([.36, .40, .47]))
    sky = np.array([.30, .42, .54])
    Image.fromarray(((col * p[..., 3:] + sky * (1 - p[..., 3:])) * 255).astype(np.uint8)).save('/tmp/w/fleet.png')
    print(time.time() - t)

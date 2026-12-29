"""The shape of the rice terraces' land: one soft hillside like a bowl that opens towards the sunrise, a round hill in it, a valley under mist and rows of mountains.
Real places it was looked at from: the terraces of Yuanyang in Yunnan (fields full of water in winter), and Mam Xoi, the round ringed hill of Mu Cang Chai."""
import numpy as np
from numba import njit, prange
from scipy import ndimage
from scipy.interpolate import PchipInterpolator

import landkit as kit
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, at, curve, line_far, noise, rain, step, table

U, W = np.array([.866, -.5]), np.array([.5, .866])              # downhill, towards the sunrise; and to the right of it
uw = lambda a, b: tuple(np.array([a * U[0] + b * W[0], a * U[1] + b * W[1]]))
FALL = PchipInterpolator([-2600, -1500, -900, -500, -300, -205, -150, -120, -107, -58, 0, 60, 130, 200, 280, 360, 470, 600, 820, 1200, 1700, 2600],
                         [560, 480, 340, 214, 146, 118, 106, 101, 95, 71, 52, 38, 24.5, 13, 5.5, 2, 2.5, 14, 96, 230, 330, 420])
KNOLL = np.array(uw(84, -46))                                  # the round hill, its middle
TEA = np.array(uw(-92, 118))                                   # the hill with the tea
HOUSES = np.array(uw(28, 122))


def hill(p):
    """how high the hillside is before anybody dug fields into it. p: places (.., 2)"""
    u, w = p @ U, p @ W
    bent = u + 34 * noise(p, 300, 2, 2)
    h = FALL(np.clip(bent, -2600, 2600))
    side = step(-420, -120, u) * step(520, 240, u)
    h = h + side * (24 * (1 - np.exp(-(w / 215) ** 2)) + 40 * step(200, 620, np.abs(w)) - 3)
    h = h + 6.0 * noise(np.stack([u / 105, w / 330], -1), 1., 8, 2) * side                 # wide shoulders with big fields, and steep places between them
    q = np.stack([(w + 26 * noise(p, 190, 4, 2)) / 122, u / 340], -1)
    h = h + 11. * noise(q, 1., 5, 2, .35) * step(520, 260, np.abs(u))                      # ribs and hollows run down the slope
    h = h + 2.2 * noise(p, 82, 6, 2, .4) + .28 * noise(p, 24, 7, 2)
    r = np.linalg.norm((p - KNOLL) @ np.array([[1.08, 0], [0, .94]]), axis=-1)
    h = h + 13.5 * np.exp(-(r / 43) ** 2.5) - 1.5 * np.exp(-((r - 62) / 17) ** 2)
    r = np.linalg.norm(p - TEA, axis=-1)
    h = h + 9 * np.exp(-(r / 42) ** 2.6)
    return h


def mountains(p):
    """what stands round it: rows of soft steep mountains with woods, as in the south of Yunnan"""
    x, z = p[..., 0], p[..., 1]
    warp = np.stack([x + 150 * noise(p, 640, 21, 3), z + 150 * noise(p, 640, 22, 3)], -1)
    u, w = p @ U, p @ W
    crest = noise(warp, 760, 23, 6, .50, kind='crest')
    fine = noise(warp, 250, 24, 4, .5, kind='crest')
    away = np.hypot(u - 40, w * .92)
    big = step(300, 1150, away)
    grow = 90 + .10 * np.clip(away - 300, 0, 2000)
    h = big * (crest * 1.05 + .30 * fine) * grow
    gorge = np.exp(-((w - 40 * np.sin(u / 300)) / 210) ** 2) * step(260, 420, u)            # the valley goes on and one looks far down it
    return h * (1 - .80 * gorge * step(2400, 900, u)) + 70 * noise(p, 420, 25, 3) * big


def whole():
    p = table(FAR)
    h = hill(p) + mountains(p)
    w, u = p @ W, p @ U
    gorge = np.exp(-((w - 40 * np.sin(u / 300)) / 260) ** 2) * step(420, 640, u)
    h = h * (1 - gorge * .72 * step(3000, 1200, u))
    near = np.abs(p).max(-1) < NEAR / 2 + 60
    h = rain(h, CELL_FAR, 200000, near * 1., 3, carries=2., bites=.22, steps=70)
    return np.maximum(h, -2.)


WAYPOINTS = [(-196, -112), (-132, -30), (-116, 22), (-66, 88), (-8, 66), (42, 20), (56, -8)]


def way(h, least=2., most=.13):
    """the easiest way through those places: long rather than steep, as people and carts have always gone. h: heights of the near table"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    s = h[::4, ::4]
    n = s.shape[0]
    i = np.arange(n * n).reshape(n, n)
    rows, cols, cost = [], [], []
    for a, b in [(1, 0), (0, 1), (1, 1), (1, -1), (2, 1), (1, 2), (2, -1), (1, -2), (3, 1), (1, 3), (3, -1), (1, -3), (3, 2), (2, 3), (3, -2), (2, -3)]:
        y0, y1, x0, x1 = 0, n - a, max(0, -b), n - max(0, b)
        one, two = i[y0:y1, x0:x1], i[a:n, x0 + b:x1 + b]
        d = np.hypot(a, b) * least
        k = d * (1 + (np.abs(s.ravel()[two] - s.ravel()[one]) / d / most) ** 4)
        rows += [one.ravel(), two.ravel()]
        cols += [two.ravel(), one.ravel()]
        cost += [k.ravel(), k.ravel()]
    g = coo_matrix((np.concatenate(cost), (np.concatenate(rows), np.concatenate(cols))), (n * n, n * n)).tocsr()
    node = lambda a: int(round((a[1] / NEAR + .5) * (n - 1))) * n + int(round((a[0] / NEAR + .5) * (n - 1)))
    out = []
    pts = [uw(*a) for a in WAYPOINTS]
    for a, b in zip(pts[:-1], pts[1:]):
        _, back = dijkstra(g, indices=node(a), return_predecessors=True)
        k, leg = node(b), []
        while k != node(a):
            leg.append(k)
            k = back[k]
        out += leg[::-1]
    out = np.array(out)
    p = np.stack([out % n, out // n], 1) / (n - 1.) * NEAR - NEAR / 2
    p = curve(p[::3], 1.)
    p = ndimage.gaussian_filter1d(p, 5., axis=0, mode='nearest')
    return curve(p[::6], 1.)


@njit(cache=True, parallel=True)
def _around(h, cell, ex, ey, ez, wide, tall, lo, hi, first):
    n = h.shape[0]
    out = np.zeros((tall, wide, 2))
    for j in prange(wide):
        a = (j + .5) / wide * 2 * np.pi
        dx, dz = np.cos(a), np.sin(a)
        t, row = first, tall - 1                               # from below up: each step out shows what stands over all before it
        while t < 2000. and row >= 0:
            x, z = (ex + dx * t) / cell + (n - 1) / 2, (ez + dz * t) / cell + (n - 1) / 2
            if x < 1 or z < 1 or x > n - 2 or z > n - 2:
                break
            i, k = int(z), int(x)
            f, g = z - i, x - k
            y = (h[i, k] * (1 - g) + h[i, k + 1] * g) * (1 - f) + (h[i + 1, k] * (1 - g) + h[i + 1, k + 1] * g) * f
            up = np.arctan2(y - ey, t)
            while row >= 0 and lo + (hi - lo) * (1 - (row + .5) / tall) < up:
                out[row, j, 0] = t
                out[row, j, 1] = 1
                row -= 1
            t += max(4., t * .008)
    return out


def all_round(land, far, eye=(-20., 52., 10.), wide=1024, tall=96):
    """the mountains seen from the middle of the land, for the water: sky_in_water.gdshaderinc"""
    lo, hi = -.06, .60
    o = _around(far, CELL_FAR, *eye, wide, tall, lo, hi, 150.)
    a = (np.arange(wide) + .5) / wide * 2 * np.pi
    t = o[..., 0]
    px, pz = eye[0] + np.cos(a) * t, eye[2] + np.sin(a) * t
    gz, gx = np.gradient(ndimage.gaussian_filter(far, 1), CELL_FAR)
    xz = np.stack([px, pz], -1)
    lean = -at(gx, xz, FAR) * -np.sin(a) + -at(gz, xz, FAR) * np.cos(a)
    out = np.stack([np.sqrt(np.clip(t / 3000, 0, 1)), np.clip(lean * .7 + .5, 0, 1), np.ones_like(t), o[..., 1]], -1)
    land.picture('all_round.png', (out * 255 + .5).astype(np.uint8))

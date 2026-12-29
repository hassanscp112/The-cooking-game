"""The first fire of the journey, all that one takes into the hands for it: python tools/art/fireplace.py game/assets game/journey
Eleven stones, three handfuls of dry leaves, two flints. Writes fire.glb and fire.png.

THE STONES TOUCH. Each one is a field stone, worn round, whose two ends are flat: they lie exactly on the lines that go from the fire's middle out to where
the next stone begins. So any stone fits into any gap, and the game only makes it a little wider or narrower (x) for a wider or narrower gap.
A stone's own space: x along the ring, +Z outwards, its zero lies RING before the middle of the fire (journey/campfire.gd) and SUNK under the ground, metres.  `python ... check` measures the gaps."""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb, Noise, picture, smax, step  # noqa

ASSETS, OUT = sys.argv[1:3]
N, RING = 11, .575                                            # so many, and so far from the middle of the fire
HALF = np.pi / N
INNER, OUTER, SUNK = .455, .700, .028                                     # nothing goes further in (wood) or out (the feet of the tripod)
S = 512
STONE, FLINT, LEAF = (0, 0, 256, 256), (256, 0, 512, 256), (0, 256, 448, 384)


# ------------------------------------------------------------ the picture
tile = np.asarray(Image.open(os.path.join(ASSETS, 'scans/stone.png')).convert('RGB'), float) / 255
sheet = np.zeros((S, S, 3))
sheet[0:256, 0:256] = tile
g = tile @ [.3, .59, .11]
g = np.clip((g - g.min()) / np.ptp(g), 0, 1)[..., None]
sheet[0:256, 256:512] = np.array([.13, .125, .13]) * (1 - g) + np.array([.42, .39, .36]) * g      # flint: dark and glassy
leaves = Image.open(os.path.join(ASSETS, 'place/leaves.png')).convert('RGBA')
cells = [(320 + 64 * (k % 3), 256 + 64 * (k // 3)) for k in range(6)] + [(256 + 64 * k, 384) for k in range(4)] + [(256 + 64 * k, 448) for k in range(4)]
rims = []
for k, (x, y) in enumerate(cells):                            # each with its own colour going on past its rim, and its outline
    a = np.asarray(leaves.crop((x, y, x + 64, y + 64)), float) / 255
    on = a[..., 3] > .5
    c = a[..., :3].copy()
    have = on.copy()
    for _ in range(64):
        if have.all():
            break
        sum_, n = np.zeros_like(c), np.zeros(have.shape)
        for d, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)):
            h = np.roll(have, d, ax)
            sum_ += np.roll(c, d, ax) * h[..., None]
            n += h
        new = ~have & (n > 0)
        c[new] = sum_[new] / n[new][:, None]
        have |= new
    px, py = 64 * (k % 7), 256 + 64 * (k // 7)
    sheet[py:py + 64, px:px + 64] = c
    yy, xx = np.nonzero(on)
    m = np.array([xx.mean(), yy.mean()])
    rim = []
    for i in range(9):
        w = np.array([np.cos(i * 2 * np.pi / 9), np.sin(i * 2 * np.pi / 9)])
        r = 0
        for q in np.arange(0, 45, .5):
            p = (m + w * q).astype(int)
            if (p >= 0).all() and (p < 64).all() and on[p[1], p[0]]:
                r = q
        rim.append(m + w * max(r, 3))
    rims.append((np.array([px, py]), m, np.array(rim)))
picture(os.path.join(OUT, 'fire.png'), sheet)


# ------------------------------------------------------------ shapes
def ball(n):
    """an icosahedron cut finer n times: (points, triangles)"""
    f = (1 + 5 ** .5) / 2
    v = [(-1, f, 0), (1, f, 0), (-1, -f, 0), (1, -f, 0), (0, -1, f), (0, 1, f), (0, -1, -f), (0, 1, -f), (f, 0, -1), (f, 0, 1), (-f, 0, -1), (-f, 0, 1)]
    t = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    v = [np.array(p) / np.linalg.norm(p) for p in v]
    for _ in range(n):
        mid, out = {}, []

        def between(a, b):
            k = (min(a, b), max(a, b))
            if k not in mid:
                p = v[a] + v[b]
                v.append(p / np.linalg.norm(p))
                mid[k] = len(v) - 1
            return mid[k]
        for a, b, c in t:
            x, y, z = between(a, b), between(b, c), between(c, a)
            out += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
        t = out
    return np.array(v), np.array(t)


def smooth(v, t):
    n = np.zeros_like(v)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for i in range(3):
        np.add.at(n, t[:, i], f)
    n /= np.linalg.norm(n, axis=1)[:, None]
    return (n, f) if (np.einsum('ij,ij->i', n, v - v.mean(0)).mean() > 0) else (-n, -f)


def worn(seed, half, cuts=9, k=.16, rough=.05, fine=3):
    """a stone round zero that fits into this box: a ball, cut by a few planes, all edges worn, a little uneven"""
    r = np.random.default_rng(seed)
    d, t = ball(fine)
    far = np.full(len(d), 1 / 1.12)
    for _ in range(cuts):
        w = r.normal(size=3)
        w /= np.linalg.norm(w)
        far = smax(far, (d @ w) / r.uniform(.70, .92), k)      # 1 / the way to the plane
    v = d / far[:, None]
    noise = Noise(seed)
    v *= (1 + rough * (noise.fbm(v * 1.3 + 20, 1., 3) - .5) * 2)[:, None]
    lo, hi = v.min(0), v.max(0)
    return (v - (lo + hi) / 2) / ((hi - lo) / 2) * half, t


def box_uv(v, t, n, area, scale, off):
    """each triangle gets the picture from the side it looks to"""
    out, x0, y0 = [], area[0], area[1]
    w, h = area[2] - area[0], area[3] - area[1]
    for tri in t:
        ax = np.abs(n[tri].sum(0)).argmax()
        q = v[tri][:, [[2, 1], [0, 2], [0, 1]][ax]] / scale + .5 + off * .1
        q = np.clip(q, .01, .99)
        out.append(np.stack([(x0 + q[:, 0] * w) / S, (y0 + (1 - q[:, 1]) * h) / S], 1))
    return np.concatenate(out)


glb = Glb()
mat = glb.material('Fire')


def put(name, v, t, n, uv, colour):
    i = t.reshape(-1)
    f = np.einsum('ij,ij->i', np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), n[t].sum(1))
    order = np.arange(len(i)).reshape(-1, 3)
    order[f < 0] = order[f < 0][:, ::-1]
    glb.add(name, v[i], n[i], uv, order, mat, colours=colour[i])


# ------------------------------------------------------------ the ring
def ring_stone(k):
    r = np.random.default_rng(400 + k)
    deep = r.uniform(.205, .248)
    high = [.215, .165, .235, .180, .150, .225, .190, .160, .205, .240, .175][k]
    wide = 2 * RING * np.tan(HALF)
    v, t = worn(900 + k, np.array([wide * .60, high / 2, deep / 2]), cuts=8, k=.13, rough=.07, fine=2)
    v = v @ np.array([[np.cos(a := r.normal() * .10), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
    out = r.uniform(INNER + deep / 2, OUTER - deep / 2)
    v[:, 1] += high / 2 - SUNK                                 # sunk into the earth a little
    v[:, 2] = np.clip(v[:, 2], INNER - out, OUTER - out) + out
    lean = np.arctan2(v[:, 0], v[:, 2])                        # both ends: whatever goes past the line to the neighbour is worn flat there
    past = np.abs(lean) / HALF
    soft = np.where(past > .80, .80 + .20 * np.tanh((past - .80) / .20), past)
    soft /= soft.max()
    for s in (-1, 1):                                          # and each end does reach it
        m = np.sign(lean) == s
        top = soft[m].max()
        soft[m] = np.where(soft[m] > .5, .5 + (soft[m] - .5) * .5 / (top - .5), soft[m])
    near = np.exp(-((v[:, 2] - RING) / .075) ** 2 - ((v[:, 1] - .070) / .060) ** 2) * step(.55, .78, soft)
    soft += (1 - soft) * np.clip(near * 1.6, 0, 1)             # always at the same spot, so that any two of them meet there
    new = np.sign(lean) * soft * HALF
    v[:, 0] = v[:, 2] * np.tan(new)
    return v, t


stones = [ring_stone(k) for k in range(N)]
for k, (v, t) in enumerate(stones):
    n, _ = smooth(v, t)
    m = v.mean(0)
    off = np.random.default_rng(k).uniform(-1, 1, 2)
    inside = step(.35, -.6, n[:, 2]) * step(-.02, .10, v[:, 1])      # what the flames will blacken: the side towards them, more at the top
    shade = .55 + .45 * step(-.03, .06, v[:, 1])
    grey, light = [(.2, .92), (.9, .86), (.5, .74), (.7, 1.), (.1, .80), (1., .78), (.4, .97), (.8, .70), (.3, .88), (.95, .95), (.6, .82)][k]      # picked up here and there: no two alike
    c = np.stack([shade * light, np.clip(inside, 0, 1), np.full(len(v), grey), np.ones(len(v))], 1)
    put('Stone_%d' % k, v + [0, SUNK, -RING], t, n, box_uv(v - m, t, n, STONE, .46, off), c)

if 'check' in sys.argv:
    fill = np.random.default_rng(1).dirichlet((1, 1, 1), 40)
    side = lambda v, t, s: (lambda q: q[np.abs(np.arctan2(q[:, 0], q[:, 2]) - s * HALF) < np.radians(.4)])(np.concatenate([w @ v[t] for w in fill[:, None]]).reshape(-1, 3))
    turn = np.array([[np.cos(2 * HALF), 0, np.sin(2 * HALF)], [0, 1, 0], [-np.sin(2 * HALF), 0, np.cos(2 * HALF)]])
    gaps = {}
    for i in range(N):
        for j in range(N):
            if i != j:
                gaps[i, j] = np.linalg.norm(side(*stones[i], 1)[:, None] - (side(*stones[j], -1) @ turn.T)[None], axis=2).min() * 1000
    worst = max(gaps, key=gaps.get)
    print('any stone beside any other: nearest points %.1f mm apart on average, at worst %.1f (%d beside %d)' % (np.mean(list(gaps.values())), gaps[worst], *worst))
    print('in and out from %.3f to %.3f' % (min(v[:, 2].min() for v, _ in stones), max(np.hypot(v[:, 0], v[:, 2]).max() for v, _ in stones)))

# ------------------------------------------------------------ leaves: a loose handful, highest in the middle
for h in range(3):
    r = np.random.default_rng(70 + h)
    V, Nn, U, C = [], [], [], []
    for i in range(52):
        at, m, rim = rims[r.integers(len(rims))]
        size = r.uniform(.052, .080)
        f = r.random() ** .72 * .125                              # close together in the middle: no hole in the heap
        a = r.uniform(0, 2 * np.pi)
        y = .012 + .105 * (1 - (f / .125) ** 1.6) * (i + 4) / 56
        q = np.vstack([m, rim])
        p = np.stack([(q[:, 0] - 32) / 64, np.zeros(len(q)), (q[:, 1] - 32) / 64], 1) * size * 1.25
        p[:, 1] = r.uniform(.5, 1.6) * (p[:, 0] ** 2 + p[:, 2] ** 2) / size * r.choice([-1, 1]) + r.normal(size=len(p)) * .0025      # dry: it curls
        e = r.normal(size=3) * [.42, 0, .42] + [0, r.uniform(0, 6.28), 0]
        X = np.array([[1, 0, 0], [0, np.cos(e[0]), -np.sin(e[0])], [0, np.sin(e[0]), np.cos(e[0])]])
        Y = np.array([[np.cos(e[1]), 0, np.sin(e[1])], [0, 1, 0], [-np.sin(e[1]), 0, np.cos(e[1])]])
        Z = np.array([[np.cos(e[2]), -np.sin(e[2]), 0], [np.sin(e[2]), np.cos(e[2]), 0], [0, 0, 1]])
        p = p @ (X @ Z @ Y).T + [np.cos(a) * f, y, np.sin(a) * f]
        p[:, 1] = np.maximum(p[:, 1], .003)
        uv = (at + q) / S
        shade = r.uniform(.72, 1.05) * (.62 + .38 * min(1, y / .07))
        for j in range(9):
            tri = np.array([0, 1 + j, 1 + (j + 1) % 9])
            for side in (1, -1):
                w = tri[::side]
                n = np.cross(p[w[1]] - p[w[0]], p[w[2]] - p[w[0]])
                n /= max(np.linalg.norm(n), 1e-9)
                V.append(p[w]), U.append(uv[w]), Nn.append(np.tile(n, (3, 1)))
                C.append(np.tile([min(shade, 1.) * (1 if side == 1 else .9), 1, .5, 1], (3, 1)))
    V, U, Nn, C = map(np.concatenate, (V, U, Nn, C))
    glb.add('Leaves_%d' % h, V, Nn, U, np.arange(len(V)).reshape(-1, 3), mat, colours=C)

# ------------------------------------------------------------ flints: broken, so with sharp edges
for k in range(2):
    v, t = worn(33 + k, np.array([.044, .030, .034]) * (1 + .12 * k), cuts=11, k=.02, rough=.02, fine=2)
    v[:, 1] += .030
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    f /= np.linalg.norm(f, axis=1)[:, None]
    f *= np.sign(np.einsum('ij,ij->i', f, v[t].mean(1) - v.mean(0)))[:, None]
    q, n = v[t].reshape(-1, 3), np.repeat(f, 3, 0)
    t2 = np.arange(len(q)).reshape(-1, 3)
    put('Flint_%d' % k, q, t2, n, box_uv(q - v.mean(0), t2, n, FLINT, .12, np.zeros(2)), np.tile([1., 0, .5, 1], (len(q), 1)))

glb.save(os.path.join(OUT, 'fire.glb'))
print(len(glb.j['meshes']), 'shapes', sum(a['count'] for a in glb.j['accessors'] if a['type'] == 'SCALAR') // 3, 'triangles')

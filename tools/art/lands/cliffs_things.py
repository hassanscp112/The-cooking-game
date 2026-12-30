"""What else stands and moves on the cliffs: the brook and its fall, the places where waves break on rock."""
import numpy as np
from scipy import ndimage

import cliffs_rock as rock
import cliffs_shape as shape
from landkit import N, NEAR, line_far, noise, step, table, unit


def ribbon(line, y, half, across=5):
    """a strip along a line. UV: across 0 to 1, metres along"""
    al = unit(np.gradient(ndimage.gaussian_filter1d(line, 2, axis=0, mode='nearest'), axis=0))
    o = np.stack([-al[:, 1], al[:, 0]], 1)
    k = np.linspace(-1, 1, across)
    p = line[:, None] + o[:, None] * (k[None, :, None] * np.broadcast_to(half, len(line))[:, None, None])
    v = np.stack([p[..., 0], np.repeat(y[:, None], across, 1), p[..., 1]], -1)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    uv = np.stack([np.broadcast_to(k * .5 + .5, v.shape[:2]), np.repeat(s[:, None], across, 1)], -1)
    return v.reshape(-1, 3), uv.reshape(-1, 2), grid(len(line), across)


def grid(m, n):
    a = np.arange(m * n).reshape(m, n)
    return np.concatenate([np.stack([a[:-1, :-1], a[:-1, 1:], a[1:, 1:]], -1).reshape(-1, 3), np.stack([a[:-1, :-1], a[1:, 1:], a[1:, :-1]], -1).reshape(-1, 3)])


def upward(v, t):
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    return t if w[:, 1].sum() > 0 else t[:, ::-1]


def lip():
    """where the brook leaves the edge: x, y, z"""
    i = int(np.argmin(np.abs(shape.BROOK[:, 0] - (shape.FALL[0] + 2.8)) + 100 * (np.arange(len(shape.BROOK)) > 30)))
    return np.array([shape.BROOK[i, 0], shape.brook_level()[i] - .14, shape.BROOK[i, 1]]), i


def brook(land):
    _, i = lip()
    line, y = shape.BROOK[i::2], shape.brook_level()[i::2] - .14
    v, uv, t = ribbon(line, y, .85 + .22 * noise(line, 14, 140, 2), 5)
    land.shape('brook', v, np.tile([0, 1., 0], (len(v), 1)), upward(v, t), 'brook', None, uv)


def fall(land):
    p, _ = lip()
    rows, cols = 22, 5
    d = np.linspace(0, p[1] + 1.5, rows)                        # metres under the rim
    k = np.linspace(-1, 1, cols)
    half = 1.45 + .95 * (d / d[-1]) ** .7
    out = 2.6 * np.sqrt(d / d[-1])
    v = np.stack([np.repeat((p[0] - out)[:, None], cols, 1) - .35 * (1 - k ** 2)[None], np.repeat((p[1] - d)[:, None], cols, 1), p[2] + k[None] * half[:, None]], -1).reshape(-1, 3)
    uv = np.stack([np.tile(k * .5 + .5, rows), np.repeat(d, cols)], 1)
    land.shape('fall', v, np.tile([-1., 0, 0], (len(v), 1)), grid(rows, cols), 'fall', None, uv)
    land.told['spots']['fall'] = np.round(p, 2).tolist()


def surf(land, deep):
    """places along the foot of the rocks where a wave is thrown up. surf.bin: x, y, z, which way is out (x, z), kind, how strong, luck; one row for each card"""
    from skimage import measure
    g = np.random.default_rng(3)
    a = np.fromfile(land.file('sea_near.bin'), np.float16).reshape(513, 513, 4).astype(float) if False else None
    dry = ndimage.gaussian_filter((np.asarray(deep) > -.5).astype(float), 1.6)
    gz, gx = np.gradient(dry)
    rows = []
    for c in measure.find_contours(dry, .5):
        if len(c) < 24:
            continue
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))]) * NEAR / (N - 1)
        for at in np.arange(g.uniform(0, 4), s[-1], 5.2):
            i, j = np.interp(at, s, c[:, 0]), np.interp(at, s, c[:, 1])
            x, z = (np.array([j, i]) / (N - 1) - .5) * NEAR
            if abs(z) > 250 or np.hypot(x + 8, z - 152) < 24:
                continue
            o = -np.array([ndimage.map_coordinates(gx, [[i], [j]], order=1)[0], ndimage.map_coordinates(gz, [[i], [j]], order=1)[0]])
            o = o / (np.linalg.norm(o) + 1e-9)
            faces = np.clip(-o[0] * .99 + o[1] * .15 + .35, .12, 1.)      # rocks that look to the west get the most
            if g.random() > .35 + .75 * faces:
                continue
            strong = faces * g.uniform(.55, 1.25)
            for _ in range(5):
                q = np.array([x, z]) + np.array([-o[1], o[0]]) * g.normal(0, 1.7) - o * .4
                rows.append([q[0], 0., q[1], o[0], o[1], 0, strong, g.random()])
    p, _ = lip()
    hx, hz = shape.HOLE
    e, _ = shape.coast(shape.HOLE[None])
    d, _, side = line_far(shape.HOLE[None], shape.ROAD)
    hy = float(shape.top(shape.HOLE[None], e, d, -side)[0])
    for _ in range(26):
        rows.append([hx + g.normal(0, .8), hy - 3., hz + g.normal(0, .8), 0, 1, 1, 1., g.random()])
    for _ in range(44):
        rows.append([p[0] - 1.2, p[1] - 5, p[2] + g.normal(0, .9), 1, 0, 2, 1., g.random()])
    for _ in range(12):
        rows.append([p[0] - 3 + g.normal(0, 1.4), .3, p[2] + g.normal(0, 1.6), -1, 0, 3, 1., g.random()])
    np.array(rows, np.float32).tofile(land.file('surf.bin'))
    land.told['spots']['hole'] = [hx, round(hy, 2), hz]
    land.told['surf'] = len(rows)
    spray_picture(land)


def spray_picture(land, n=128, seed=4):
    """water in the air. The first four: a wave thrown up by a rock, a fan of torn jets that starts at the lower edge. The other four: loose clouds of drops.
    a: how long each dot stays before all of it has fallen apart"""
    g = np.random.default_rng(seed)
    noise = lambda *s: (lambda b: (b - b.mean()) / b.std())(ndimage.gaussian_filter(g.standard_normal((n, n)), s))
    cells = []
    z, x = np.mgrid[:n, :n] / (n - 1.) * 2 - 1
    for k in range(4):
        up = (1 - z) / 2                                            # 0 at the foot, 1 at the upper edge
        turn = np.arctan2(x, up * 1.7 + .30)                         # which jet: they all come from one place under the foot
        far = np.hypot(x * .92, up * 1.06)
        many = 400
        jets = sum(m * ndimage.gaussian_filter1d(g.standard_normal(many), s) * np.sqrt(s) for s, m in ((26, .34), (9, .40), (3, .30)))
        lean = g.uniform(-.28, .28)
        reach = np.interp(turn, np.linspace(-1.6, 1.6, many), .70 * np.cos(np.clip(np.linspace(-1.6, 1.6, many) - lean, -1.5, 1.5)) ** .55 + .20 * jets)
        reach = np.clip(reach, .16, .97)
        streak = np.interp(turn * 60 + 8 * far, np.linspace(-110, 110, 900), ndimage.gaussian_filter1d(g.standard_normal(900), 1.1) * 1.9)
        drops = noise(.75, .6)
        a = 1.12 - .95 * (far / reach) ** 1.5 + .15 * streak * step(.1, .6, far / reach) + .17 * drops * step(.2, .9, far / reach) + .12 * noise(4, 3)
        a = np.clip(a, 0, 1) * step(1., .93, np.abs(x)) * step(1., .95, up) * step(-.0, .05, up)
        lit = np.clip(.74 + .22 * up + .10 * noise(5, 3) + .07 * streak + .05 * drops, .45, 1.08)
        cells.append(np.stack([lit * .90, lit * .95, lit * .96, a], -1))
    for k in range(4):
        f = .30 * noise(21, 14) + .34 * noise(9, 6) + .34 * noise(3.6, 2.4) + .30 * noise(1.5, 1.)
        r = np.sqrt((x * (1.05 + .3 * (z < 0) * -z)) ** 2 + (z * 1.04) ** 2)
        a = np.clip(1.16 - 1.25 * r ** 1.5 + .23 * f, 0, 1) * step(1., .86, r)
        big = ndimage.gaussian_filter(f, 3)
        lit = np.clip(.80 + .10 * big - .16 * z + .07 * f, .45, 1.08)
        cells.append(np.stack([lit * .90, lit * .95, lit * .96, a], -1))
    land.picture('spray.png', (np.clip(np.concatenate(cells, 1), 0, 1) * 255 + .5).astype(np.uint8))

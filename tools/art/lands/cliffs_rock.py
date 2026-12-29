"""The cliffs by the cold sea as closed shapes: layers of hard and soft stone lying nearly level, worn back by the sea; stacks, an arch, caves and the hole in the headland.
The same layers (`beds`) make the ledges here and the bands of colour in game/lands/cliffs/cliff.gdshader, which finds them by UV.y."""
import hashlib
import os
import pickle

import numpy as np
from numba import njit, prange

import cliffs_shape as shape
import landkit as kit
from landkit import noise, step, unit

THICK = 64.                                                   # metres of layers after which they come again
DIP = np.array([.012, -.030])                                 # they lie a little aslant: down to the north
CELL = .6


def layers(seed=5):
    """a row of layers: where each begins, how far it stands out (-1 to 1: soft to hard), its own number. Hard ones thick and pale, soft ones thin and dark, never two of the same height"""
    g = np.random.default_rng(seed)
    y, out, hard = 0., [], True
    while y < THICK - 1.2:
        t = g.uniform(1.1, 4.2) if hard else g.uniform(.7, 2.6)
        out.append((y, (g.uniform(.25, 1.) if hard else -g.uniform(.2, 1.))))
        y += t
        hard = not hard if g.random() < .86 else hard
    return np.array(out)


BEDS = layers()


def bed_line(n=1024):
    """what the layers do at each height: how far they stand out (soft at the edges), which layer it is"""
    y = (np.arange(n) + .5) / n * THICK
    i = np.searchsorted(BEDS[:, 0], y, 'right') - 1
    o = BEDS[i, 1]
    k = max(int(round(.16 / THICK * n)), 1)
    w = np.concatenate([o[-3 * k:], o, o[:3 * k]])
    w = np.convolve(w, np.ones(2 * k + 1) / (2 * k + 1), 'same')[3 * k:-3 * k]
    return w, i


OUT, WHICH = bed_line()


def level(p):
    """the height among the layers: they are bent a little and lie aslant"""
    return p[..., 1] - DIP[0] * p[..., 0] - DIP[1] * p[..., 2] + 2.2 * noise(p[..., [0, 2]], 90, 90, 2) + 20.


@njit(cache=True)
def _luck(a, b, c):
    n = np.empty(len(a))
    for i in range(len(a)):
        h = (int(a[i]) * 374761393 + int(b[i]) * 668265263 + c * 974634777) & 0xffffffff
        h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
        n[i] = ((h ^ (h >> 16)) & 0xffff) / 65535.
    return n


def push(p, s, tops, small=1.):
    """how far the rock stands out over the sea at places (n, 3). s: along the cliff, tops: how high its edge is there. small: 0 leaves the small steps away (for far off)"""
    q = p * [1, .16, 1]
    big = 5.2 * noise(q, 46, 91, 3) + 2.2 * noise(q, 17, 92, 2)
    cut = noise(p * [1, .05, 1], 27, 93, 3, kind='crest')
    big = big - 5.5 * step(.66, .95, cut)                      # gullies that run down the whole wall
    yy = level(p)
    j = (yy / THICK * len(OUT)).astype(int) % len(OUT)
    k = WHICH[j] + 100 * np.floor(yy / THICK)
    ledge = OUT[j]
    wide = 3.4 + 5.5 * _luck(k, 0 * k, 11)
    u = s / wide + 7 * _luck(k, 0 * k, 12)                     # each layer has broken into blocks of its own, and never over the gaps of the layer below
    f = u - np.floor(u)
    block = _luck(k, np.floor(u), 13) - .5
    gap = step(.035, .0, np.minimum(f, 1 - f)) * .5
    o = big + small * (1.05 * ledge + 1.5 * block - gap)
    o = o + .13 * np.clip(tops - p[..., 1], 0, 90) - 1.6
    o = kit.smax(o, -3.7 + 1.7 * step(6, 1.5, tops - p[..., 1]), 1.6)                         # never so deep that the ground over it hangs in the air
    w = np.exp(-((p[..., 2] - shape.FALL[1]) / 4.4) ** 2) * (np.abs(p[..., 0] - shape.FALL[0]) < 16)
    o = o * (1 - w) - 3.3 * w                                  # the brook has cut itself a chute, and falls free of the rock
    return o + 2.6 * step(5, -3, p[..., 1]) - 1.5 * np.exp(-((p[..., 1] - 2.2) / 1.7) ** 2)      # the sea has cut a notch at its own height, and under it lies a foot of rock


ARCH = (-101., 2., 8.4, 19.)                                    # x of the middle, y of the middle, half as wide, half as high: straight through the headland along z
CAVES = [(5., -80., 4.2, 8.5, 12.), (-13., -116., 3., 6., 10.), (-72., -170., 5., 11., 13.), (-60., 33., 3.4, 7., 11.)]      # x, z, half as wide, high, deep


def field(p2):
    """over a flat grid: how far inland (stacks and the hole counted in), where along the edge, how high the top is"""
    e, s = shape.coast(p2, True)
    d, _, side = kit.line_far(p2, shape.ROAD)
    tops = shape.groove(p2, np.minimum(shape.top(p2, e, d, -side), shape.cove(p2)))[0]
    q, a = shape.hole(p2)
    m = q < np.minimum(e, 12)
    e, s = np.where(m, q, e), np.where(m, a, s)
    for k in range(len(shape.STACKS)):
        o, a = shape.stack(p2, k)
        x, z, _, wide, turn, high, lean = shape.STACKS[k]
        m = o > e
        u = (p2[..., 0] - x) * np.cos(turn) + (p2[..., 1] - z) * np.sin(turn)
        tops = np.where(m, high + lean * u + 1.0 * noise(p2, 9, 94 + k, 3) - 1.2 * step(3, 0, o), tops)
        e, s = np.where(m, o, e), np.where(m, a, s)
    return e, s, tops


def solid(p, e, s, tops):
    """under 0 inside the rock"""
    o = push(p, s, tops)
    a = -(e + o) * .8
    b = p[..., 1] - tops - .10 * step(4.6, 3., e) + .9 * step(4.3, 5.6, e) + .22 * noise(p, 1.7, 95, 2) * step(3, 1, e)
    f = kit.smax(a, b, .7)
    x, y, hx, hy = ARCH
    hx = hx * (1 + .5 * (np.maximum(np.abs(p[..., 2] - 66) - 5, 0) / 14) ** 2)      # wider at both mouths
    q = np.stack([(p[..., 0] - x + 2.5 * noise(p, 15, 96, 2)) / hx, (p[..., 1] - y) / hy], -1)
    t = (1 - np.linalg.norm(q, axis=-1)) * hx * .9 - .9 * noise(p, 6, 97, 3)
    f = np.where((p[..., 2] > 30) & (p[..., 2] < 100) & (p[..., 0] > -125) & (p[..., 0] < -70), np.maximum(f, t), f)
    for cx, cz, w, h, deep in CAVES:
        q = (p - [cx, -1., cz]) / [deep, h, w]
        f = np.maximum(f, (1 - np.linalg.norm(q, axis=-1)) * w * .9 - .5 * noise(p, 4, 98, 2))
    return np.maximum(f, (2.6 - tops) * 1.5)                           # in the cove there is no wall any more, only shingle


def build(lo=(-198., -304.), hi=(34., 304.), chunk=64., offs=(.13, .36, .7)):
    """near cliffs in square pieces. Gives [(middle, [(v, n, t, c, uv) fine, plainer, plainest])]. The whole cliff is thinned in one go and cut afterwards, so its pieces fit"""
    from skimage import measure
    src = open(__file__).read() + open(shape.__file__).read() + open(kit.__file__).read()
    note = '/tmp/lands_cliffs_%s.pkl' % hashlib.md5((src + repr((lo, hi, chunk, offs))).encode()).hexdigest()
    if os.path.exists(note):
        return pickle.load(open(note, 'rb'))
    m = 80
    nx, nz = int(np.ceil((hi[0] - lo[0]) / CELL / m)) * m + 1, int(np.ceil((hi[1] - lo[1]) / CELL / m)) * m + 1
    ax, az = lo[0] + np.arange(nx) * CELL, lo[1] + np.arange(nz) * CELL
    g = np.stack(np.meshgrid(ax, az, indexing='ij'), -1)
    e, s, tops = field(g)
    vs, ts, many = [], [], 0
    y0 = -4.8
    grid = lambda h, v: kit.ndimage.map_coordinates(h, [(v[:, 0] - lo[0]) / CELL, (v[:, 2] - lo[1]) / CELL], order=1, mode='nearest')
    for a in range(0, nx - 1, m):
        for b in range(0, nz - 1, m):
            I = np.s_[a:a + m + 1, b:b + m + 1]
            ee, ss, tt = e[I], s[I], tops[I]
            band = (ee > -15) & (ee < 15) & (tt > 1.8)
            if not band.any():
                continue
            ny = int(np.ceil((tt[band].max() + 1.8 - y0) / CELL)) + 1
            ys = y0 + np.arange(ny) * CELL
            vol = np.where(ee < 0, 9., -9.)[:, :, None] * np.ones(ny)
            vol[tt <= 1.8] = 9.
            i, j = np.nonzero(band)
            p = np.stack([np.repeat(g[I][i, j, 0], ny), np.tile(ys, len(i)), np.repeat(g[I][i, j, 1], ny)], -1)
            vol[i, j] = solid(p, np.repeat(ee[i, j], ny), np.repeat(ss[i, j], ny), np.repeat(tt[i, j], ny)).reshape(-1, ny)
            deep = ee >= 15
            vol[deep] = np.where(ys < tt[deep][:, None] - .5, -9., 9.)
            if vol.min() >= 0 or vol.max() <= 0:
                continue
            v, t, _, _ = measure.marching_cubes(np.swapaxes(vol, 1, 2).astype(np.float32), 0., spacing=(CELL,) * 3)
            v = v + [ax[a], y0, az[b]]
            ev = grid(e, v)
            inner = (ev < 5.2 + 8 * (np.abs(v[:, 2]) > 246)) | (v[:, 1] < grid(tops, v) - 2.)      # its top goes on under the ground a little; an arch and the caves lie deeper
            t = t[inner[t].all(1) & (v[t][:, :, 1] > y0 + .3).any(1)]
            if len(t):
                t, v = kit.thin.used(t, v)
                vs.append(v)
                ts.append(t + many)
                many += len(v)
    v, t = np.concatenate(vs), np.concatenate(ts)
    _, first, back = np.unique(np.round(v * 200).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    v, t = v[first], back.reshape(-1)[t]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]

    def f(q):
        return solid(q, grid(e, q), grid(s, q), grid(tops, q))
    h = .45
    n = unit(np.stack([f(v + np.eye(3)[k] * h) - f(v - np.eye(3)[k] * h) for k in range(3)], -1))
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    open_ = np.zeros(len(v))
    for k, r in enumerate((.8, 1.8, 3.6, 6.)):
        open_ += np.clip((r - f(v + n * r)) / r, 0, 1) * (.3, .28, .24, .18)[k]
    open_ = np.clip(1.12 - open_ * 1.25, .12, 1)
    under = v[:, 1] < grid(tops, v) - 2.2
    grass = np.where(under, step(.62, .86, n[:, 1] + .42 * noise(v, 5, 99, 3)) * step(5, 11, v[:, 1]) * .9, step(.50, .74, n[:, 1] + .18 * noise(v, 3, 100, 2)) * step(3, 5, v[:, 1]))
    wet = step(5.2, 1.6, v[:, 1] + 1.6 * noise(v, 7, 101, 3))
    c = np.stack([open_, np.clip(grass, 0, 1), wet, np.clip((v[:, 1] + 10) / 100., 0, 1)], 1)
    uv = np.stack([grid(s, v) / 64., level(v) / THICK], 1)
    w = c * [.45, .8, .3, 0]
    t = kit.thin.thinner(v, 0 * uv, w * min(offs[0] * 3, 1.), t, offs[0], crumbs=True)
    t, v, n, c, uv = kit.thin.used(t, v, n, c, uv)
    q = np.floor((v[t].mean(1)[:, [0, 2]] - lo) / chunk).astype(int) @ [100, 1]
    # a piece with only a few triangles goes to the one beside it
    big = [k for k in np.unique(q) if (q == k).sum() > 900]
    mids = np.array([v[t[q == k]].mean((0, 1)) for k in big])
    lone = {k: big[int(np.linalg.norm(mids[:, [0, 2]] - (np.array(divmod(k, 100)) + .5) * chunk - lo, axis=1).argmin())] if k not in big else k for k in np.unique(q)}
    q = np.array([lone[a] for a in q])
    # where two pieces meet their corners stay as they are in every fineness, or one would see through between them
    many = np.zeros(len(v), int)
    for k in big:
        many[np.unique(t[q == k])] += 1
    out = []
    for k in big:
        t0, *o = kit.thin.used(t[q == k], v, n, c, uv, many > 1)
        lods = [(o[0], o[1], t0, o[2], o[3])]
        for off in offs[1:]:
            t1 = kit.thin.thinner(o[0], 0 * o[3], o[2] * [.45, .8, .3, 0], t0, off, hold=o[4])
            t1, *r = kit.thin.used(t1, *o[:4])
            lods.append((r[0], r[1], t1, r[2], r[3]))
        out.append(((o[0].min(0) + o[0].max(0)) / 2, lods))
    pickle.dump(out, open(note, 'wb'))
    return out


def far_wall(line, high, behind, seed, gap=9., rows=9):
    """a long piece of coast far away: few triangles, its layers are only painted. line: (n, 2) the upper edge, one point every metre or so, high: its height at each, behind: how high the land is 16 m inland"""
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    want = np.arange(0, s[-1], gap)
    at = lambda k: np.interp(want, s, k)
    x, z, h, hb = at(line[:, 0]), at(line[:, 1]), at(high), at(behind)
    al = unit(np.stack([np.gradient(kit.ndimage.gaussian_filter1d(x, 2)), np.gradient(kit.ndimage.gaussian_filter1d(z, 2))], 1))
    out = np.stack([al[:, 1], -al[:, 0]], 1)
    v = []
    levels = np.concatenate([np.linspace(0, 1, rows), [1.]])
    for r, k in enumerate(levels):
        y = -5 + (h + 5) * k if r < rows else hb + .25
        p = np.stack([x, y, z], 1)
        o = 1.8 * push(p, want, h, .55) if r < rows else np.full(len(x), -16.)
        o = np.where(r == rows - 1, np.minimum(o, 3.), o)
        v.append(np.stack([x + out[:, 0] * o, y, z + out[:, 1] * o], 1))
    v = np.array(v)
    m, n = v.shape[:2]
    a = np.arange(m * n).reshape(m, n)
    t = np.concatenate([np.stack([a[:-1, :-1], a[:-1, 1:], a[1:, 1:]], -1).reshape(-1, 3), np.stack([a[:-1, :-1], a[1:, 1:], a[1:, :-1]], -1).reshape(-1, 3)])
    ds, dy = np.gradient(v, axis=1), np.gradient(v[:rows], axis=0)
    nn = unit(np.cross(dy, ds[:rows]))
    nn = np.concatenate([nn, np.tile([[[0, 1., 0]]], (1, n, 1))])
    face = np.concatenate([np.tile(np.stack([out[:, 0], 0 * x, out[:, 1]], 1)[None], (rows, 1, 1))])
    if (nn[:rows] * face).sum() < 0:
        nn[:rows] *= -1
    v, nn = v.reshape(-1, 3), nn.reshape(-1, 3)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * nn[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    k = np.repeat(levels, n)
    c = np.stack([.55 + .45 * k + .25 * noise(v, 30, seed, 2), np.where(np.arange(len(v)) >= (rows - 1) * n, 1., .25 * noise(v, 20, seed + 1, 2)), step(6, 2, v[:, 1]), np.clip((v[:, 1] + 10) / 100, 0, 1)], 1)
    uv = np.stack([np.tile(want, m) / 64., level(v) / THICK], 1)
    return v, nn, t, np.clip(c, 0, 1), uv

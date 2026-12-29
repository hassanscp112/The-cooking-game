"""What lies and stands in the autumn land beside its trees: mossy stones, the brook and the pond, the old bridge, a fallen trunk with its mushrooms."""
import numpy as np

import autumn_art as art
import landkit as kit
from landbuild import PILE_IMPORT
from landkit import NEAR, carve, nooks, noise, smin, step, thin_more, unit
from plants import seg


def pile(land):
    """the stuffs of this land"""
    import json
    from PIL import Image
    them = list(art.tiles().values())
    f = land.file('tiles.png')
    Image.fromarray((np.concatenate(them, 0) * 255 + .5).astype('uint8')).save(f, compress_level=7)
    open(f + '.import', 'w').write((PILE_IMPORT % len(them)).replace('mipmaps/generate=false', 'mipmaps/generate=true'))
    k = [np.sqrt(np.clip(c, 0, 1) @ [.3, .59, .11]) for c in them]
    json.dump([[round(float(c.mean()), 3), round(float(c.std()), 3)] for c in k], open(f.replace('.png', '.json'), 'w'))


def stones(land):
    """three stones, green on top, with leaves caught on them"""
    for i in range(3):
        flat = np.array([1.15, .72, 1.]) * [1, 1.2, .8][i]
        f = lambda p, i=i, flat=flat: np.maximum((np.linalg.norm(p / flat, axis=-1) - 1) * .7 + .26 * noise(p, 1.15, 90 + i, 3, kind='lump') + .03 * noise(p, .25, 95 + i, 2), -.5 - p[..., 1])
        v, n, t = carve(f, (-2, -.6, -2), (2, 1.7, 2), .07, .018)
        moss = step(.02, .55, n[:, 1] + .40 * noise(v, .6, 98 + i, 3)) * step(-.10, .20, v[:, 1])
        leaf = step(.74, .94, n[:, 1] + .30 * noise(v, .5, 101 + i, 3)) * .62
        c = np.stack([.35 + .65 * nooks(f, v, n, .7, 4), moss, leaf, 0 * moss + 1], 1)
        for j, off in enumerate((.038, .10, .24)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)


def strip(line, rows):
    """triangles of a band: rows of `m` corners one behind the other, seen from above"""
    n, m = rows.shape[:2]
    i = np.arange((n - 1) * m).reshape(-1, m)[:, :-1].ravel()
    t = np.concatenate([np.stack([i, i + 1, i + m + 1], 1), np.stack([i, i + m + 1, i + m], 1)])
    v = rows.reshape(-1, 3)
    if np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1].sum() < 0:
        t = t[:, ::-1]
    return v, t


def brook(land, line, run, water, steps, pond):
    """a band of water that follows its steps. Corner colour: how deep (r), how white (g), how steep (b); uv: across, metres along it"""
    s = [np.arange(4, 44, 1.6)]
    for (a, k), (b, _) in zip(steps[:-1], steps[1:]):
        w = min(.30 + .35 * k, .9)
        s.append(np.unique(np.round(np.concatenate([[a - .25, a, a + w * .33, a + w * .66, a + w, a + w + .5], np.arange(a + w + 1.4, b - .6, 1.6)]), 2)))
    s = np.unique(np.concatenate(s))
    s = s[(np.interp(s, run, np.abs(line).max(1)) < NEAR / 2 - 6)]
    c = np.stack([np.interp(s, run, line[:, k]) for k in (0, 1)], 1)
    al = unit(np.gradient(np.stack([np.interp(s, run, np.gradient(line[:, k])) for k in (0, 1)], 1) * 0 + c, axis=0))
    al = np.stack([np.convolve(np.pad(al[:, k], 2, mode='edge'), np.ones(5) / 5, 'valid') for k in (0, 1)], 1)
    o = unit(np.stack([-al[:, 1], al[:, 0]], 1))
    y = water(s) + .02
    steep = np.clip(np.gradient(y, s) * 1.1, 0, 1)
    after = np.array([sum(np.exp(-((a - x) / .8) ** 2) * min(k * 1.4, 1) * (x < a + .3) for a, k in steps) for x in s])      # white water under each step
    u = np.array([-1., 0, 1.])
    wide = 2.05 + .25 * noise(np.stack([s, 0 * s], -1), 6, 4, 2) + .5 * step(26, 6, s)
    rows = np.empty((len(s), 3, 3))
    rows[..., 0] = c[:, None, 0] + o[:, None, 0] * u * wide[:, None]
    rows[..., 2] = c[:, None, 1] + o[:, None, 1] * u * wide[:, None]
    rows[..., 1] = y[:, None]
    a = np.broadcast_to(u, (len(s), 3))
    col = np.stack([np.clip(1.1 - np.abs(a) * 1.1, 0, 1), np.clip(np.maximum(steep[:, None], after[:, None] * .75) * (1 - .25 * np.abs(a)) + .10, 0, 1), np.broadcast_to(steep[:, None], a.shape), np.ones_like(a)], -1).reshape(-1, 4)
    n = unit(np.stack([al[:, 0] * -np.gradient(y, s), np.ones(len(s)), al[:, 1] * -np.gradient(y, s)], 1))
    col, uv = col.reshape(len(s), 3, 4), np.stack([a, np.broadcast_to(s[:, None], a.shape)], -1)
    for i, k in enumerate(np.array_split(np.arange(len(s)), 5)):      # in pieces, each is left out when nobody looks there
        k = np.arange(k[0], min(k[-1] + 2, len(s)))
        v, t = strip(line, rows[k])
        land.shape('brook_%d' % i, v, np.repeat(n[k], 3, 0), t, 'brook', col[k].reshape(-1, 4), uv[k].reshape(-1, 2))


def water(land, pond):
    """the pond's sheet, as deep as its picture says"""
    a, b = np.arange(-132, -11, 4.), np.arange(-92, 61, 4.)
    gx, gz = np.meshgrid(a, b)
    v = np.stack([gx.ravel(), 0 * gx.ravel(), gz.ravel()], 1)
    i = np.arange(gx.size).reshape(gx.shape)
    t = np.concatenate([np.stack([i[:-1, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:]], -1).reshape(-1, 3)])
    d = pond(v[:, [0, 2]])
    t = t[(d[t] > -4).any(1)]
    if np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1].sum() < 0:
        t = t[:, ::-1]
    u, back = np.unique(t, return_inverse=True)
    c = np.stack([step(.3, 9., d), 0 * d, 0 * d, 0 * d + 1], 1)
    land.shape('pond', v[u], np.tile([0, 1., 0], (len(u), 1)), back.reshape(-1, 3), 'pond', c[u])


def bridge(land, where, along, deck, low):
    """logs laid side by side over the brook, with earth, moss and leaves on them, as wide as the way. No rails: nothing here stands across anything"""
    g = np.random.default_rng(4)
    side = np.array([-along[1], along[0]])
    logs = []
    for i in range(9):
        o = (i - 4) * .42 + g.normal(0, .02)
        logs.append((o, .19 + .03 * g.random(), g.uniform(2.75, 3.15), g.uniform(2.75, 3.15), g.normal(0, .02), i))

    def f(p):                                                  # x along the way, z across it, y over the deck
        o = np.full(p.shape[:-1], 9.)
        for off, r, a, b, tip, i in logs:
            k = np.hypot(p[..., 1] + .34 + tip * p[..., 0], p[..., 2] - off) - r - .02 * noise(np.stack([p[..., 0] * .3, p[..., 1], p[..., 2]], -1), .3, 60 + i, 2)
            o = np.minimum(o, np.maximum(k, np.maximum(p[..., 0] - b, -a - p[..., 0])))
        top = .00 + .05 * noise(p, .8, 71, 3) - .10 * np.exp(-((np.abs(p[..., 2]) - .75) / .2) ** 2) * .5
        rag = 1.74 + .30 * noise(p * [1, 0, 1], 1.1, 72, 3) - .5 * np.maximum(p[..., 1] + .10, 0) - .25 * np.maximum(np.abs(p[..., 0]) - 2.6, 0)
        earth = np.maximum(np.maximum(p[..., 1] - top, -.34 - p[..., 1]), np.maximum(np.abs(p[..., 2]) - rag, np.abs(p[..., 0]) - 3.3))
        o = smin(o, earth, .05)
        for x0 in (-2.5, 2.5):                                 # one thick log under each end
            o = np.minimum(o, np.maximum(np.hypot(p[..., 0] - x0, p[..., 1] + .72) - .24, np.abs(p[..., 2]) - 2.15))
        return o
    v, n, t = carve(f, (-3.5, -1.1, -2.4), (3.5, .3, 2.4), .055, None)
    t = np.asarray(t)
    grass = step(.15, .7, n[:, 1] + .5 * noise(v, .5, 73, 3)) * step(1.05, 1.5, np.abs(v[:, 2]) + .15 * noise(v, .5, 74, 2)) * (v[:, 1] > -.36)
    side_ = step(-.02, -.10, v[:, 1]) * (v[:, 1] > -.36) * (np.abs(v[:, 2]) > 1.4) * (.5 + .5 * noise(v, .4, 75, 2))
    leaf = step(.5, .8, n[:, 1]) * (v[:, 1] > -.2) * (.60 + .55 * noise(v, .7, 76, 3)) * step(1.9, 1.2, np.abs(v[:, 2]))
    c = np.stack([.30 + .70 * nooks(f, v, n, .5, 4), np.clip(np.maximum(grass, side_), 0, 1), np.clip(leaf, 0, 1), np.clip((v[:, 1] + deck - low) / 24, 0, 1)], 1)
    out = []
    for off in (.020, .06):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        w = lambda a: np.stack([a[:, 0] * along[0] + a[:, 2] * side[0], a[:, 1], a[:, 0] * along[1] + a[:, 2] * side[1]], 1)
        m, mn = w(v2) + [where[0], deck, where[1]], w(n2)
        if np.cross([along[0], 0, along[1]], [0, 1, 0]) @ [side[0], 0, side[1]] < 0:      # its own axes may be mirrored
            t2 = t2[:, ::-1]
        out.append([(m, mn, t2, 'bridge', c2)])
    land.lone('bridge', (where[0], deck, where[1]), out, [20, 200])


def log(land, where, turn, floor_at):
    """a trunk that fell years ago, grown over with moss, and flat mushrooms along it like shelves"""
    g = np.random.default_rng(6)
    long, r0, r1 = 7.4, .56, .17
    shelves = [(g.uniform(-2.9, 2.9), g.uniform(.10, .55), g.uniform(.10, .21)) for _ in range(15)]

    def f(p):
        k = np.clip(p[..., 0] / long + .5, 0, 1)
        r = r0 + (r1 - r0) * k
        q = p * [.22, 1, 1]
        mid = np.stack([.34 - .05 * p[..., 0] + .13 * np.sin(p[..., 0] * .9), .46 * np.sin(p[..., 0] * .55 + .3)], -1)
        o = np.linalg.norm(p[..., 1:] - mid, axis=-1) - r + .10 * noise(q, .42, 50, 3, kind='lump')
        a, b = np.array([1.0, .3, .5]), np.array([1.9, 1.02, .62])      # a bough that broke off long ago
        t_ = np.clip((p - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        o = kit.smin(o, np.linalg.norm(p - a - t_[..., None] * (b - a), axis=-1) - .17 + .09 * t_, .12)
        end = np.abs(p[..., 0]) - long / 2 + .30 * noise(p * [0, 1, 1], .30, 51, 2)
        o = np.maximum(o, end)
        o = np.maximum(o, -(np.hypot(p[..., 1] - .22, p[..., 2] + .10) - .27 + .05 * noise(p, .3, 52, 2) + 2.2 * np.maximum(-2.4 - p[..., 0], -1.3 + 0 * o) * 0 + np.maximum(p[..., 0] + 2.3, 0) * .5))
        for x0, h, w in shelves:
            c = np.array([x0, .30 - .05 * x0 + h * .55, .46 * np.sin(x0 * .55 + .3) + (r0 + (r1 - r0) * (x0 / long + .5)) * .84 + .02])
            e = np.linalg.norm((p - c) / [w, w * .26, w * .95], axis=-1) - 1
            o = np.minimum(o, np.maximum(e * w * .26, -(p[..., 1] - c[1] + w * .05)))
        return o
    v, n, t = carve(f, (-4.2, -.5, -1.3), (4.2, 1.5, 1.3), .05, None)
    shelf = np.zeros(len(v))
    for x0, h, w in shelves:
        c = np.array([x0, .30 - .05 * x0 + h * .55, .46 * np.sin(x0 * .55 + .3) + (r0 + (r1 - r0) * (x0 / long + .5)) * .84 + .02])
        shelf = np.maximum(shelf, (np.linalg.norm((v - c) / [w * 1.15, w * .42, w * 1.15], axis=-1) < 1) * 1.)
    moss = step(.05, .60, n[:, 1] + .9 * noise(v, .8, 53, 3)) * (1 - shelf)
    leaf = step(.7, .95, n[:, 1] + .3 * noise(v, .5, 54, 3)) * .60 * (1 - shelf)
    c = np.stack([.30 + .70 * nooks(f, v, n, .4, 4), moss, leaf, 0 * moss + .02], 1)
    ca, sa = np.cos(turn), np.sin(turn)
    out = []
    for off in (.010, .035, .10):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        w = lambda a: np.stack([a[:, 0] * ca + a[:, 2] * sa, a[:, 1], -a[:, 0] * sa + a[:, 2] * ca], 1)
        m = w(v2) + [where[0], 0, where[1]]
        ends = floor_at(where[None] + np.array([[ca, -sa], [-ca, sa]]) * 3.)
        m[:, 1] += (ends[0] + ends[1]) / 2 + (ends[0] - ends[1]) / 6 * v2[:, 0] - .12
        out.append([(m, w(n2), t2, 'log', c2)])
    land.lone('log', (where[0], float(floor_at(where[None])[0]) + .3, where[1]), out, [9, 26, 150])

"""The valley's walls: limestone three hundred metres high as tables that stand on their side (along the wall, and up it). Real ones break along joints into slabs,
each a little further out than its neighbour and tilted its own way; soft layers become ledges where grass and trees stand; gullies come down from notches in the rim;
black streaks run down from every place that drips, and where a slab has fallen the stone is still warm and pale."""
import numpy as np
from numba import njit, prange
from scipy import ndimage

from landkit import _hash, few, noise, sky_seen, step, unit

DOTS = 513
OVER = 1.32                                                   # how far a table goes on over the rim, in heights of the wall


@njit(cache=True, parallel=True)
def slabs(a, b, seed):
    """torn into cells one wide: how far each stands out (with its own tilt), how near the next joint is, and a lucky number"""
    h, w = a.shape
    out = np.empty((3, h, w), np.float32)
    for i in prange(h):
        for j in range(w):
            x, y = a[i, j], b[i, j]
            ix, iy = int(np.floor(x)), int(np.floor(y))
            f1 = f2 = 1e9
            k = 0
            dx = dy = 0.
            for u in range(-1, 2):
                for v in range(-2, 3):
                    c, r = ix + u, iy + v
                    h0 = _hash(c, r, 7, seed)
                    px = c + .15 + .7 * (h0 & 1023) / 1023.
                    py = r + (_hash(c, 0, 3, seed) & 1023) / 1023. + .1 + .8 * ((h0 >> 10) & 1023) / 1023.      # every column has its own floors
                    e = max(abs(x - px) * 1.15, abs(y - py) * .9) + .35 * (abs(x - px) + abs(y - py))      # corners, not bubbles
                    if e < f1:
                        f2, f1, k, dx, dy = f1, e, h0, x - px, y - py
                    elif e < f2:
                        f2 = e
            r0 = ((k >> 4) & 1023) / 1023. * 2 - 1
            tx = ((_hash(k & 65535, 1, 5, seed)) & 1023) / 1023. * 2 - 1
            ty = ((_hash(k & 65535, 2, 5, seed)) & 1023) / 1023. * 2 - 1
            out[0, i, j] = r0 + 1.1 * tx * dx + .55 * ty * dy
            out[1, i, j] = f2 - f1
            out[2, i, j] = ((k >> 14) & 1023) / 1023.
    return out


def wall(land, name, base, tops, seed, falls, first, tol, wide=512, many=8, hollow=None):
    """base: a line (k, 2), a point every metre, that has the valley on its left, tops: how high its rim is over y = 0 at each of them (gets notches here).
    falls: [(where along it, how wide the water is)]. first: the number of its first picture. tol(s, y): how many metres the triangles may be off.
    Gives the pictures (two for each piece: how it faces, and what the stone is like), how far the rock stands out at the rim, and the rim"""
    long = len(base) - 1
    s1 = np.arange(long + 1.)
    g = np.random.default_rng(seed)
    along = unit(np.gradient(ndimage.gaussian_filter1d(base, 12, axis=0, mode='nearest'), axis=0))
    side = np.stack([along[:, 1], -along[:, 0]], 1)
    line = lambda q, l, k, o=2: noise(np.stack([q, np.zeros_like(q)], -1), l, seed + k, o)
    notches = [(s0, 5 + w * .5, 15., 13.) for s0, w in falls]
    s0 = 30.
    while s0 < long:
        if min([abs(s0 - q[0]) for q in notches] + [99]) > 38:
            notches.append((s0, g.uniform(4, 11), g.uniform(2, 24), g.uniform(4, 15)))
        s0 += g.uniform(48, 150)
    tops = tops + 7 * line(s1, 34, 1, 3)
    for a, w, low, _ in notches:
        tops = tops - low * np.exp(-((s1 - a) / (w * 1.7)) ** 2)

    v = np.linspace(0, OVER, DOTS)[:, None]
    s = np.broadcast_to(s1[None], (DOTS, long + 1))
    up = np.minimum(v, 1) * tops[None]                         # metres up the wall
    over = np.maximum(v - 1, 0) * tops[None]
    k = np.minimum(v, 1.)
    a = np.stack([s, up], -1)
    ws = s + 7 * noise(a, 64, seed + 2, 3) + 1.6 * noise(a, 13, seed + 3, 2)
    wy = up + 16 * line(s1, 210, 4)[None] + 3 * noise(a, 30, seed + 5, 2)

    d = 30 * noise(a * [1, .10], 215, seed + 6, 2) + 13 * noise(a * [1, .22], 84, seed + 7, 2) - .085 * up
    ledge = np.zeros_like(d)
    drip = np.full_like(d, 1e3) + 0.                           # how far above the next ledge or the rim is
    drip = np.minimum(drip, np.where(k < 1, tops[None] - up, 0) * 1.)
    for i, at_ in enumerate((.17, .36, .55, .70, .86)):        # soft layers: none of them goes on for ever
        y0 = at_ * 300 + 17 * line(s1, 170, 10 + i)[None] - wy + up
        w = 15 * np.clip(.18 + 1.5 * line(s1, 125, 20 + i, 3), 0, 1)[None]
        d = d - w * step(-1.2, 1.6, up - y0)
        ledge = np.maximum(ledge, step(3., 7., w) * np.exp(-((up - y0 - 1.5) / 3.4) ** 2))
        drip = np.where((y0 > up) & (w > 2.5), np.minimum(drip, y0 - up), drip)
    one = slabs(ws / 41, wy / 92, seed + 30)
    two = slabs(ws / 15.5, wy / 33, seed + 31)
    three = slabs(ws / 5.6, wy / 10, seed + 32)
    calm = .35 + .65 * step(-.25, .25, noise(a, 120, seed + 33, 2))      # big smooth faces beside broken ones
    d = d + 3.4 * ndimage.gaussian_filter(one[0], 2.2) + 2.0 * two[0] * calm + .66 * three[0] * calm
    broken = step(-.3, .3, noise(a, 38, seed + 36, 3))          # a joint is never open all along
    d = d - (.7 * np.exp(-one[1] / .030) + .8 * np.exp(-two[1] / .05) * calm) * broken
    d = d + 1.0 * noise(a * [1, 1.6], 8, seed + 34, 4, .55, kind='lump') * calm
    for a0, w, low, deep in notches:                           # a gully winds down from its notch and gets lost
        mid = a0 + 9 * noise(np.stack([up * 0 + a0, up], -1), 95, seed + 35, 2) * (1 - k) * 2
        w_ = w * (.45 + .75 * k ** 3)
        d = d - deep * (.12 + .88 * k ** 2.4) * np.exp(-(np.abs(s - mid) / w_) ** 1.6)
    for a0, w in falls:                                        # where water leaps off, the rock below has been eaten away
        q = np.exp(-((s - a0) / (w * 1.6 + 22)) ** 2)
        d = d - q * 13 * step(.93, .70, k) * step(.0, .2, k)
    if hollow is not None:
        d = d - hollow(s, up, k)
    d = d + 9 * np.exp(-up / 11)
    soft = ndimage.gaussian_filter1d(d, 9, axis=1, mode='nearest')
    d = d - 11 * step(.86, 1., k) ** 2.2
    rim = step(.94, 1., k)
    i1 = int(np.searchsorted(v[:, 0], 1.))
    d = d * (1 - rim) + (soft - 11) * rim
    for a0, w in falls:                                        # and nothing of the wall stands in the water's way
        q = np.exp(-(np.abs(s - a0) / (w * 1.3 + 15)) ** 2.6)
        c0 = int(round(a0))
        cap = d[i1 - 14, max(c0 - 3, 0):c0 + 4].max() - 1.5 - 8 * step(.97, .75, k) + 9 * np.exp(-up / 9)
        d = d + (np.minimum(d, cap + 1.2 * noise(a, 9, seed + 37, 3)) - d) * q * (v < .985)
    # over the rim it goes back into the land behind, as far as that begins
    t_ = over / ((OVER - 1) * tops[None])
    end = -(land.behind + 3.)
    i0 = max(i1 - 1, 0)
    reach = land.over_at(np.stack([base[:, 0] + side[:, 0] * end, base[:, 1] + side[:, 1] * end], 1)) + 1.2
    d = np.where(v > 1, d[i0][None] * (1 - t_) + end * t_, d)
    y = np.where(v > 1, tops[None] + (np.maximum(reach, tops + 4) - tops)[None] * np.minimum(t_ * 1.22, 1) ** .9, up)
    dy = np.gradient(np.broadcast_to(y, d.shape), axis=0) + 1e-3
    gs = np.gradient(d, axis=1)
    gy = np.gradient(d, axis=0) / dy
    n = unit(np.stack([-gs, -gy, np.ones_like(d)], -1))
    seen = np.clip(sky_seen(d, float(long), (1, 2, 4, 8, 16, 32)) * 1.22 - .14, 0, 1) if long + 1 == DOTS else _seen(d, dy)
    # what the stone is like: wet and black, fresh and warm, green, and how light its slab is
    st = lambda l, h, k_: noise(np.stack([ws / l, up / h], -1), 1., seed + k_, 2)
    run = .62 * st(3.4, 170, 40) + .42 * st(1.4, 100, 41) + .55 * st(26, 190, 42)
    wet = step(.02, .34, run + .62 * np.exp(-drip / 75) - .30 - .30 * step(.2, .5, noise(a, 90, seed + 43, 2)))
    for a0, w in falls:
        wet = np.maximum(wet, np.exp(-(np.abs(s - a0) / (w * 1.3 + 9)) ** 2.4) * (.55 + .5 * st(2.2, 80, 44)))
    warm = np.where(one[2] > .66, 1., 0.) * step(.0, .22, two[1] + .15) * (.45 + .8 * step(-.2, .3, noise(a, 44, seed + 45, 3)))
    warm = np.maximum(ndimage.gaussian_filter(warm, 1.2), .55 * step(.1, .5, noise(a, 130, seed + 46, 3))) * (1 - .8 * wet)
    flat = ndimage.gaussian_filter(n[..., 1], (1, 2))
    green = np.maximum(step(.48, .76, flat + .16 * noise(a, 16, seed + 47, 3)), .95 * ledge * step(-.5, .1, noise(a, 21, seed + 48, 3)))
    green = np.maximum(green, step(.16, .5, noise(a * [1, .55], 24, seed + 49, 4) + .55 * np.exp(-up / 42) - .30 * k) * .8)      # bushes that hold on to cracks
    green = np.maximum(green, step(.955, .985, k))
    pics, more = [], []
    a_, b_ = np.array(base), side
    for i in range(int(round(long / wide))):
        j = slice(i * wide, (i + 1) * wide + 1)
        t_ = np.broadcast_to(tol(s[:, j], y[:, j]), (DOTS, DOTS)).copy()
        vt, t = few(d[:, j], 1., t_)
        q = np.round((vt[:, [0, 2]] + .5) * (DOTS - 1)).astype(int)
        r, c = q[:, 1], q[:, 0]
        cc = c + i * wide
        p = np.stack([a_[cc, 0] + b_[cc, 0] * d[r, cc], y[r, cc], a_[cc, 1] + b_[cc, 1] * d[r, cc]], 1)
        o = np.stack([b_[cc, 0], 0 * r, b_[cc, 1]], 1)
        w = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        if (w * o[t].mean(1)).sum() < 0:
            t = t[:, ::-1]
        # along in the shader is up x out
        flip = -1. if np.mean(along[:, 0] * -side[:, 1] + along[:, 1] * side[:, 0]) > 0 else 1.
        f = np.stack([n[:, j, 0] * flip * .5 + .5, n[:, j, 1] * .5 + .5, seen[:, j], np.zeros((DOTS, DOTS))], -1)
        m = np.stack([wet[:, j], warm[:, j], green[:, j], .5 * one[2][:, j] + .3 * two[2][:, j] + .2 * three[2][:, j]], -1)
        pics.append((np.clip(f, 0, 1) * 255 + .5).astype(np.uint8))
        more.append((np.clip(m, 0, 1) * 255 + .5).astype(np.uint8))
        col = np.zeros((len(p), 4))
        col[:, 0] = (first + i) / 255
        col[:, 1:3] = 1
        col[:, 3] = np.clip(p[:, 1] - np.interp(cc, s1, land.floor_at(base + side * 9)), 0, 400) / 400
        u, back = np.unique(t, return_inverse=True)
        land.shape('%s_%d' % (name, i), p[u], o[u], back.reshape(-1, 3), 'wall', col[u], np.stack([c / (DOTS - 1), r / (DOTS - 1)], 1)[u])
    return pics, more, d, y, tops, side


def _seen(d, dy):
    """how much of the sky each spot of the wall sees, when its dots are not square"""
    out = np.zeros_like(d, np.float32)
    e = float(np.median(dy))
    for k in range(8):
        a = 2 * np.pi * (k + .5) / 8
        t = np.zeros_like(d, np.float32)
        for r in (1, 2, 4, 8, 16, 32):
            q = ndimage.shift(d, (-np.sin(a) * r / e, -np.cos(a) * r), order=1, mode='nearest')
            t = np.maximum(t, (q - d) / r)
        out += 1 - t / np.sqrt(1 + t * t)
    return np.clip(out / 8 * 1.22 - .14, 0, 1)

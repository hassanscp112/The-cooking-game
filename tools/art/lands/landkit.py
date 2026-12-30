"""What every land is made with: hills and mountains as tables of heights, worn by rain; cliffs, towers and arches as closed shapes; few triangles where
nobody is near; and how high the shade stands over every spot at each hour. Metres, Y up, z runs away from north (the sun is highest over -z).

Two tables of heights lie over each other: `far` is 4096 m wide with a point every 4 m, `near` 512 m with one every half metre, both round (0, 0)."""
import os
import sys

import numpy as np
from numba import njit, prange
from scipy import ndimage

sys.path[:0] = [os.path.dirname(os.path.dirname(os.path.abspath(__file__))), os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'place')]
import thin                                                    # noqa: E402
from sdfkit import Glb, smin, smax, step                       # noqa: E402,F401

FAR, NEAR = 4096., 512.                                       # how wide each table is
N = 1025                                                       # points along each side of both
CELL_FAR, CELL_NEAR = FAR / (N - 1), NEAR / (N - 1)
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# ------------------------------------------------------------ noise
@njit(cache=True)
def _hash(i, j, k, s):
    h = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 974634777) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
    return (h ^ (h >> 16)) & 0xffffffff


@njit(cache=True)
def _grad(h, x, y, z):
    h &= 15
    u = x if h < 8 else y
    v = y if h < 4 else (x if h == 12 or h == 14 else z)
    return (u if h & 1 == 0 else -u) + (v if h & 2 == 0 else -v)


@njit(cache=True)
def _noise1(x, y, z, s):
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
    x, y, z = x - i, y - j, z - k
    u, v, w = x * x * x * (x * (x * 6 - 15) + 10), y * y * y * (y * (y * 6 - 15) + 10), z * z * z * (z * (z * 6 - 15) + 10)
    r = 0.
    for a in range(2):
        for b in range(2):
            for c in range(2):
                r += ((u if a else 1 - u) * (v if b else 1 - v) * (w if c else 1 - w)) * _grad(_hash(i + a, j + b, k + c, s), x - a, y - b, z - c)
    return r


@njit(cache=True, parallel=True)
def _fbm(p, s, o, gain, lac, kind):
    out = np.empty(len(p))
    for i in prange(len(p)):
        x, y, z = p[i, 0], p[i, 1], p[i, 2]
        a, t, r, w = 1., 0., 0., 1.
        for k in range(o):
            n = _noise1(x, y, z, s + k)
            if kind == 1:                                      # sharp crests, and the small ones only grow where the big one is high
                n = 1 - abs(n) * 1.35
                n = n * n * w
                w = min(max(n * 1.6, 0.), 1.)
            elif kind == 2:                                    # round lumps with sharp valleys
                n = abs(n) * 2 - .5
            r += a * n
            t += a
            a *= gain
            x, y, z = x * lac + 17.3, y * lac + 5.1, z * lac + 9.7
        out[i] = r / t
    return out


def noise(p, long, seed=1, o=4, gain=.5, lac=2.03, kind='soft'):
    """p: (..., 2 or 3) metres, long: the size of the biggest lumps in metres (a number or one for each axis). About -1 to 1; kind 'crest': 0 to 1"""
    p = np.asarray(p, float) / long
    if p.shape[-1] == 2:
        p = np.concatenate([p, np.zeros(p.shape[:-1] + (1,)) + .37], -1)
    return _fbm(p.reshape(-1, 3), seed * 101, o, gain, lac, {'soft': 0, 'crest': 1, 'lump': 2}[kind]).reshape(p.shape[:-1])


def table(wide=FAR, n=N):
    """the places (x, z) of a table of heights: [row = z, column = x]"""
    a = np.linspace(-wide / 2, wide / 2, n)
    x, z = np.meshgrid(a, a)
    return np.stack([x, z], -1)


# ------------------------------------------------------------ rain
@njit(cache=True)
def _drops(h, hard, seed, many, cell, carries, bites, drops_it, steps):
    np.random.seed(seed)
    n = h.shape[0]
    for _ in range(many):
        x, y = np.random.random() * (n - 3) + 1, np.random.random() * (n - 3) + 1
        dx = dy = 0.
        v, water, load = 1., 1., 0.
        for _s in range(steps):
            i, j = int(y), int(x)
            fy, fx = y - i, x - j
            a, b, c, d = h[i, j], h[i, j + 1], h[i + 1, j], h[i + 1, j + 1]
            gx, gy = (b - a) * (1 - fy) + (d - c) * fy, (c - a) * (1 - fx) + (d - b) * fx
            here = a * (1 - fx) * (1 - fy) + b * fx * (1 - fy) + c * (1 - fx) * fy + d * fx * fy
            dx, dy = dx * .10 - gx * .90, dy * .10 - gy * .90
            q = np.sqrt(dx * dx + dy * dy)
            if q < 1e-9:
                break
            dx, dy = dx / q, dy / q
            x, y = x + dx, y + dy
            if x < 1 or y < 1 or x > n - 3 or y > n - 3:
                break
            i2, j2 = int(y), int(x)
            fy2, fx2 = y - i2, x - j2
            there = h[i2, j2] * (1 - fx2) * (1 - fy2) + h[i2, j2 + 1] * fx2 * (1 - fy2) + h[i2 + 1, j2] * (1 - fx2) * fy2 + h[i2 + 1, j2 + 1] * fx2 * fy2
            fall = (there - here) / cell
            most = max(-fall, .01) * v * water * carries
            if load > most or fall > 0:
                put = min(there - here, load) if fall > 0 else (load - most) * drops_it
                load -= put
                h[i, j] += put * (1 - fx) * (1 - fy)
                h[i, j + 1] += put * fx * (1 - fy)
                h[i + 1, j] += put * (1 - fx) * fy
                h[i + 1, j + 1] += put * fx * fy
            else:
                take = min((most - load) * bites, (here - there)) * (1 - hard[i, j])
                load += take
                for r in range(-1, 3):                         # a wide soft bite, no needles
                    for s in range(-1, 3):
                        w = max(0., 1.8 - np.sqrt((r - fy) ** 2 + (s - fx) ** 2))
                        if 0 <= i + r < n and 0 <= j + s < n:
                            h[i + r, j + s] -= take * w / 7.6
            v = np.sqrt(max(v * v - fall * 4., .01))
            water *= .985
    return h


def rain(h, cell, many=220000, hard=None, seed=3, carries=3., bites=.30, drops_it=.25, steps=70):
    """drops run down, take earth along and leave it where it gets flat: valleys, ribs and fans as real mountains have them"""
    return _drops(np.array(h, float), np.zeros_like(h) if hard is None else np.asarray(hard, float), seed, many, cell, carries, bites, drops_it, steps)


@njit(cache=True)
def _slide(h, cell, most, rounds, hard):
    n = h.shape[0]
    for r in range(rounds):
        for i in range(1, n - 1):
            for j in range(1, n - 1):
                if hard[i, j] > .5:
                    continue
                for a, b in ((0, 1), (1, 0), (0, -1), (-1, 0)):
                    d = h[i, j] - h[i + a, j + b] - most * cell
                    if d > 0:
                        h[i, j] -= d * .22
                        h[i + a, j + b] += d * .22
    return h


def slide(h, cell, most, rounds=20, hard=None):
    """loose stuff does not stand steeper than `most`"""
    return _slide(np.array(h, float), cell, most, rounds, np.zeros_like(h) if hard is None else np.asarray(hard, float))


def at(h, xz, wide):
    """the height at places (.., 2) in metres"""
    n = h.shape[0]
    q = (np.asarray(xz, float) / wide + .5) * (n - 1)
    return ndimage.map_coordinates(h, [q[..., 1], q[..., 0]], order=1, mode='nearest')


def finer(far):
    """the middle of the far table, as fine as the near one"""
    q = (table(NEAR) / FAR + .5) * (N - 1)
    return ndimage.map_coordinates(far, [q[..., 1], q[..., 0]], order=3, mode='nearest')


def rim(wide=NEAR, soft=56.):
    """1 inside, 0 along the edge of a table"""
    p = np.abs(table(wide)).max(-1)
    return step(wide / 2 - 4, wide / 2 - 4 - soft, p)


def line_far(p, line):
    """how far from a bent line, where along it (metres), and on which side: for places (.., 2)"""
    p, line = np.asarray(p, float), np.asarray(line, float)
    flat = p.reshape(-1, 2)
    d, s, k = _line(flat, line)
    return d.reshape(p.shape[:-1]), s.reshape(p.shape[:-1]), k.reshape(p.shape[:-1])


@njit(cache=True, parallel=True)
def _line(p, l):
    n = len(p)
    d, s, side = np.empty(n), np.empty(n), np.empty(n)
    run = np.zeros(len(l))
    for i in range(1, len(l)):
        run[i] = run[i - 1] + np.sqrt((l[i, 0] - l[i - 1, 0]) ** 2 + (l[i, 1] - l[i - 1, 1]) ** 2)
    for k in prange(n):
        best = 1e18
        for i in range(len(l) - 1):
            ax, ay = l[i, 0], l[i, 1]
            bx, by = l[i + 1, 0] - ax, l[i + 1, 1] - ay
            q = bx * bx + by * by
            t = min(max(((p[k, 0] - ax) * bx + (p[k, 1] - ay) * by) / q, 0.), 1.)
            ox, oy = p[k, 0] - ax - t * bx, p[k, 1] - ay - t * by
            e = ox * ox + oy * oy
            if e < best:
                best = e
                s[k] = run[i] + t * np.sqrt(q)
                side[k] = 1. if bx * oy - by * ox > 0 else -1.
        d[k] = np.sqrt(best)
    return d, s, side


def curve(points, gap=1.):
    """a soft line through all points, with one every `gap` metres"""
    p = np.asarray(points, float)
    q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        t = np.linspace(0, 1, 40, endpoint=False)[:, None]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    out = np.concatenate(out + [p[-1:]])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    want = np.linspace(0, s[-1], max(2, int(round(s[-1] / gap)) + 1))
    return np.stack([np.interp(want, s, out[:, k]) for k in range(p.shape[1])], 1)


# ------------------------------------------------------------ few triangles (right-angled halves of halves, after Evans' RTIN)
@njit(cache=True)
def _errors(h, tol, must):
    n = h.shape[0]
    tile = n - 1
    err = np.where(must, 1e18, 0.)
    many = tile * tile * 2 - 2
    parents = many - tile * tile
    for i in range(many - 1, -1, -1):
        k = i + 2
        ax = ay = bx = by = cx = cy = 0
        if k & 1:
            bx = by = cx = tile
        else:
            ax = ay = cy = tile
        k >>= 1
        while k > 1:
            mx, my = (ax + bx) >> 1, (ay + by) >> 1
            if k & 1:
                bx, by, ax, ay = ax, ay, cx, cy
            else:
                ax, ay, bx, by = bx, by, cx, cy
            cx, cy = mx, my
            k >>= 1
        mx, my = (ax + bx) >> 1, (ay + by) >> 1
        cx, cy = mx + my - ay, my + ax - mx
        e = abs((h[ay, ax] + h[by, bx]) / 2 - h[my, mx]) / tol[my, mx]
        if e > err[my, mx]:
            err[my, mx] = e
        if i < parents:
            lx, ly, rx, ry = (ax + cx) >> 1, (ay + cy) >> 1, (bx + cx) >> 1, (by + cy) >> 1
            err[my, mx] = max(err[my, mx], err[ly, lx], err[ry, rx])
    return err


@njit(cache=True)
def _cut(err, n):
    tile = n - 1
    out = []
    stack = [(0, 0, tile, tile, tile, 0), (tile, tile, 0, 0, 0, tile)]
    while stack:
        ax, ay, bx, by, cx, cy = stack.pop()
        mx, my = (ax + bx) >> 1, (ay + by) >> 1
        if abs(ax - cx) + abs(ay - cy) > 1 and err[my, mx] > 1.:
            stack.append((cx, cy, ax, ay, mx, my))
            stack.append((bx, by, cx, cy, mx, my))
        else:
            out.append((ay * n + ax, by * n + bx, cy * n + cx))
    return np.array(out)


def few(h, wide, tol, must=None, hole=None):
    """h: heights, tol: how many metres it may be off at each point. must: points that have to be corners. hole: half the side of a square that is left out.
    Gives corners (n, 3) and triangles that look up"""
    n = h.shape[0]
    err = _errors(h, np.array(np.broadcast_to(np.maximum(tol, 1e-6), h.shape), float), np.zeros_like(h, bool) if must is None else must)
    t = _cut(err, n)
    a = np.linspace(-wide / 2, wide / 2, n)
    if hole is not None:
        q = np.stack([a[t % n].mean(1), a[t // n].mean(1)], 1)
        t = t[~(np.abs(q) < hole).all(1)]
    k, back = np.unique(t, return_inverse=True)
    v = np.stack([a[k % n], h[k // n, k % n], a[k // n]], 1)
    t = back.reshape(-1, 3)
    up = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1] < 0      # Godot and glTF: seen against the clock
    t[up] = t[up][:, ::-1]
    return v, t


def join_tables(far, near):
    """the edge of the near table gets exactly the heights between the far table's points, so that no gap opens there"""
    k = int(CELL_FAR / CELL_NEAR)
    for side in (near[0], near[-1], near[:, 0], near[:, -1]):
        side[:] = np.interp(np.arange(N), np.arange(0, N, k), side[::k])
    a = N // 2 - (N - 1) // k // 2
    far[a:a + (N - 1) // k + 1, a:a + (N - 1) // k + 1] = near[::k, ::k]
    return far, near


# ------------------------------------------------------------ the sun
SUN_STEPS = [.05, .16, .28, .42, .58, .72, .84, .95]            # places on its way over the land, 0 it rises, 1 it is gone: STEPS in game/lands/land.gd


def sun_to(way):
    """the same way as look/sun.gd"""
    down, noon = np.array([-.866, 0, .5]), np.array([-.5, 0, -.866])
    a = np.pi * way
    up = np.sin(a) * np.radians(57)
    d = down * -np.cos(a) + noon * np.sin(a)
    d = d / np.linalg.norm(d) * np.cos(up)
    return np.array([d[0], np.sin(up), d[2]])


@njit(cache=True, parallel=True)
def _further(s, out, dx, dz, down):
    n = s.shape[0]
    for i in prange(n):
        for j in range(n):
            y, x = i + dz, j + dx
            v = s[i, j]
            if 0 <= y < n - 1 and 0 <= x < n - 1:
                a, b = int(y), int(x)
                f, g = y - a, x - b
                q = (s[a, b] * (1 - g) + s[a, b + 1] * g) * (1 - f) + (s[a + 1, b] * (1 - g) + s[a + 1, b + 1] * g) * f - down
                v = max(v, q)
            out[i, j] = v


def shade_top(h, wide, to, far=900.):
    """how high the shade stands at every point, in metres over h: whatever is lower than that sees no sun. Reaches `far` metres"""
    cell = wide / (h.shape[0] - 1)
    flat = np.hypot(to[0], to[2])
    dx, dz, fall = to[0] / flat, to[2] / flat, to[1] / flat
    s = h.astype(np.float64)
    d = cell
    while d < far:                                             # each round looks twice as far as the one before
        out = np.empty_like(s)
        _further(s, out, dx * d / cell, dz * d / cell, d * fall)
        s = out
        d *= 2
    return np.maximum(s - h, 0)


SHADE_MOST = 400.                                             # metres of shade that the picture can hold; stored as a root, so that the low ones are fine


def shade_pictures(h, wide, blur=0., base=None, more=None):
    """two pictures with four hours each. base: over which ground the heights count, when h also holds trees and towers.
    more(way to the sun): heights up to which some other shade stands already"""
    base = h if base is None else base

    def one(w):
        s = shade_top(h, wide, sun_to(w)) + h
        if more is not None:
            s = np.maximum(s, more(sun_to(w)))
        s = s - base
        s[s < .02] = 0
        s = np.where(h - base > .4, np.where(s > h - base + .05, s, 0), s)            # what stands there does not shade itself
        s = ndimage.gaussian_filter(np.sqrt(np.clip(s / SHADE_MOST, 0, 1)), blur) if blur else np.sqrt(np.clip(s / SHADE_MOST, 0, 1))
        return (s * 255 + .5).astype(np.uint8)
    k = [one(w) for w in SUN_STEPS]
    return np.dstack(k[:4]), np.dstack(k[4:])


@njit(cache=True, parallel=True)
def _sky(h, cell, rounds, ways):
    n, m = h.shape
    out = np.empty((n, m), np.float32)
    for i in prange(n):
        for j in range(m):
            s = 0.
            for k in range(ways):
                a = 2 * np.pi * (k + .5) / ways
                dy, dx = np.sin(a), np.cos(a)
                t = 0.
                for r in rounds:
                    y, x = min(max(i + dy * r, 0.), n - 1.), min(max(j + dx * r, 0.), m - 1.)
                    u, v = min(int(y), n - 2), min(int(x), m - 2)
                    f, g = y - u, x - v
                    q = (h[u, v] * (1 - g) + h[u, v + 1] * g) * (1 - f) + (h[u + 1, v] * (1 - g) + h[u + 1, v + 1] * g) * f
                    t = max(t, (q - h[i, j]) / (r * cell))
                s += 1 - t / np.sqrt(1 + t * t)
            out[i, j] = s / ways
    return out


def sky_seen(h, wide, rounds=(1, 2, 4, 8, 16, 32), ways=8):
    """how much of the sky each point sees, 0 to 1"""
    return _sky(np.asarray(h, float), wide / (h.shape[0] - 1), np.array(rounds, float), ways)


def slope_picture(h, wide, seen):
    """which way each spot faces (x in r, z in g), how much sky it sees (b)"""
    cell = wide / (h.shape[0] - 1)
    gz, gx = np.gradient(h, cell)
    n = unit(np.stack([-gx, np.ones_like(h), -gz], -1))
    return (np.clip(np.stack([n[..., 0] * .5 + .5, n[..., 2] * .5 + .5, seen], -1), 0, 1) * 255 + .5).astype(np.uint8)


# ------------------------------------------------------------ closed shapes
def carve(f, lo, hi, cell, off, smooth=True):
    """the skin of a distance function f(p (.., 3)) < 0, with corners that may be `off` metres wrong. Gives corners, how they face, triangles"""
    from skimage import measure
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    vol = np.empty(n, np.float32)
    for i in range(0, n[0], 32):
        vol[i:i + 32] = f(np.stack(np.meshgrid(ax[0][i:i + 32], ax[1], ax[2], indexing='ij'), -1))
    for a in range(3):                                         # closed at the edges of the box
        for e in (0, -1):
            s = [slice(None)] * 3
            s[a] = e
            vol[tuple(s)] = np.maximum(vol[tuple(s)], .01)
    v, t, g, _ = measure.marching_cubes(vol, 0., spacing=(cell,) * 3)
    v = v + lo
    if off:
        c = np.zeros((len(v), 1), np.float32)
        t = thin.thinner(v, np.zeros((len(v), 2)), c, t.astype(np.uint32), off, crumbs=True)
        t, v = thin.used(t, v)
    t = np.asarray(t, np.int64)
    e = cell * .5
    n = unit(np.stack([f(v + np.eye(3)[i] * e) - f(v - np.eye(3)[i] * e) for i in range(3)], -1))
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, n, t


def nooks(f, v, n, reach=6., steps=5):
    """how open each corner of such a shape lies, 0 deep in a crack, 1 free"""
    o = 0
    for i in range(1, steps + 1):
        d = reach * i / steps
        o = o + np.clip((d - f(v + n * d)) / d, 0, 1) / steps
    return np.clip(1 - o, 0, 1)


def thin_more(v, n, c, t, off):
    t = thin.thinner(v, np.zeros((len(v), 2)), c, t, off, crumbs=True)
    return thin.used(t, v, n, c)


# ------------------------------------------------------------ strewing
def strew(wide, gap, how_many, seed, tries=1., over=None):
    """places (x, z) at least gap(p) metres apart (a number or a table), how_many: a table of 0 to 1 that says how likely something grows there.
    wide: how wide the square is that gets some, over: how wide the tables are (by itself NEAR or FAR, whichever `wide` fits into)"""
    over = over or (NEAR if wide <= NEAR else max(FAR, wide))
    g = np.random.default_rng(seed)
    n = how_many.shape[0]
    least = float(np.min(gap))
    many = int(tries * (wide / least) ** 2)
    p = (g.random((many, 2)) - .5) * wide
    ij = lambda q: np.clip(((q / over + .5) * (n - 1)).round().astype(int), 0, n - 1)
    k = ij(p)
    p = p[g.random(many) < how_many[k[:, 1], k[:, 0]]]
    k = ij(p)
    r = np.full(len(p), float(gap)) if np.isscalar(gap) else gap[k[:, 1], k[:, 0]]
    keep = _apart(p, r, wide, least)
    return p[keep]


@njit(cache=True)
def _apart(p, r, wide, least):
    most = r.max() if len(r) else 1.
    m = int(wide / most) + 2
    head = -np.ones((m, m), np.int64)
    after = -np.ones(len(p), np.int64)
    keep = np.zeros(len(p), np.bool_)
    for i in range(len(p)):
        a, b = int((p[i, 0] + wide / 2) / most), int((p[i, 1] + wide / 2) / most)
        ok = True
        for u in range(max(a - 1, 0), min(a + 2, m)):
            for w in range(max(b - 1, 0), min(b + 2, m)):
                j = head[u, w]
                while j >= 0 and ok:
                    d = (p[i, 0] - p[j, 0]) ** 2 + (p[i, 1] - p[j, 1]) ** 2
                    if d < max(r[i], r[j]) ** 2:
                        ok = False
                    j = after[j]
        if ok:
            keep[i] = True
            after[i] = head[a, b]
            head[a, b] = i
    return keep


def stamp(h, base, wide, places, tops, wides, bottom=0.):
    """puts round crowns on a table of heights, for the shade: tops metres high, wides metres across"""
    n = h.shape[0]
    cell = wide / (n - 1)
    for (x, z), top, w in zip(places, tops, wides):
        r = w / 2 / cell
        cx, cz = (x / wide + .5) * (n - 1), (z / wide + .5) * (n - 1)
        a, b, c, d = int(max(cz - r, 0)), int(min(cz + r + 2, n)), int(max(cx - r, 0)), int(min(cx + r + 2, n))
        if a >= b or c >= d:
            continue
        zz, xx = np.mgrid[a:b, c:d]
        q = ((zz - cz) ** 2 + (xx - cx) ** 2) / max(r * r, .3)
        i, j = min(max(int(round(cz)), 0), n - 1), min(max(int(round(cx)), 0), n - 1)
        h[a:b, c:d] = np.where(q < 1, np.maximum(h[a:b, c:d], base[i, j] + top * (1 - q) ** .45), h[a:b, c:d])
    return h

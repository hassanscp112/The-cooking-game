"""Cloth that really falls: a net of points on threads that hang, lean, lie over edges and on themselves until they are still. Only for the bake, nothing
of it runs in the game. Sheets, towels, hoods, aprons and shirts of cloth.py get their folds from here. What has been worked out once is kept in the
machine's own temporary folder."""
import hashlib
import os
import pickle
import tempfile

import numpy as np

KEPT = os.path.join(tempfile.gettempdir(), 'village_cloth')


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def edges_of(ids, wrap=False, far=2):
    """threads of a net. ids (rows, columns): number of each point, below zero: not there. (pairs, how stiff): along, across, slanting, and longer ones against sharp bends"""
    n, m = ids.shape
    out = []

    def take(di, dj, k):
        a = ids[:n - di]
        b = np.roll(ids, -dj, 1)[di:] if wrap else None
        if not wrap:
            lo, hi = max(0, -dj), min(m, m - dj)
            a, b = ids[:n - di, lo:hi], ids[di:, lo + dj:hi + dj]
        q = np.stack([a.reshape(-1), b.reshape(-1)], 1)
        q = q[(q >= 0).all(1)]
        out.append((q, np.full(len(q), k)))
    take(0, 1, 1.), take(1, 0, 1.), take(1, 1, .35), take(1, -1, .35)
    for f in range(2, far + 1):
        take(0, f, -1.), take(f, 0, -1.)
    return np.concatenate([q for q, _ in out]), np.concatenate([k for _, k in out])


def paint(e):
    """threads that share no point can be pulled at the same time"""
    last = {}
    c = np.zeros(len(e), int)
    for i, (a, b) in enumerate(e.tolist()):
        used = last.setdefault(a, set()) | last.setdefault(b, set())
        k = 0
        while k in used:
            k += 1
        c[i] = k
        last[a].add(k), last[b].add(k)
    return c


def fall(rest, start, e, k, pins=(), at=None, solid=(), bend=.05, steps=260, pulls=10, weight=9.8, near=.012, air=0., faces=None, slow=.985, seed=0, noise=.004, grip=.5, sew=()):
    """rest (n,3): lengths are taken from here. start (n,3): where it begins. pins: points that are held, at: where they are brought to.
    k: how stiff each thread is, below zero: it only keeps the cloth from bending (times `bend`). solid: things it can't go through, each fn(points) -> points.
    near: how near two layers may come. air: how much the wind stands in it (needs faces). sew: pairs that are pulled together. Gives the points when they are still"""
    key = hashlib.sha1(pickle.dumps([np.round(rest, 5), np.round(start, 5), e, k, list(pins), None if at is None else np.round(at, 5), [getattr(s, 'key', 0) for s in solid], bend, steps, pulls, weight, near, air, slow, seed, noise, grip, np.asarray(sew), 5])).hexdigest()
    path = os.path.join(KEPT, key + '.npy')
    if os.path.exists(path):
        return np.load(path)
    r = np.random.default_rng(seed)
    x = start + r.normal(0, noise, start.shape)
    v = np.zeros_like(x)
    long = np.linalg.norm(rest[e[:, 0]] - rest[e[:, 1]], axis=1)
    if len(sew):
        sew = np.asarray(sew)
        e, k, long = np.concatenate([e, sew]), np.concatenate([k, np.ones(len(sew))]), np.concatenate([long, np.full(len(sew), .004)])
    free = np.ones(len(x))
    pins = np.asarray(pins, int)
    if len(pins):
        free[pins] = 0
        goal = np.asarray(at, float) if at is not None else x[pins].copy()
        p0 = x[pins].copy()
    c = paint(e)
    sets = [np.nonzero(c == q)[0] for q in range(c.max() + 1)]
    sets = [(e[i, 0], e[i, 1], long[i], np.where(k[i] > 0, k[i], -k[i] * bend), k[i] < 0) for i in sets]
    kin = None
    if near:
        from scipy.sparse import coo_matrix
        a = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(x), len(x))).tocsr()
        a = a + a.T
        kin = a + a @ a
        kin.sort_indices()
        far = lambda i, j: np.asarray(kin[i, j]).reshape(-1) == 0
    dt = .014
    for s in range(steps):
        old = x.copy()
        v[:, 1] -= weight * dt
        if air and faces is not None:
            n = np.cross(x[faces[:, 1]] - x[faces[:, 0]], x[faces[:, 2]] - x[faces[:, 0]])
            f = np.zeros_like(x)
            for q in range(3):
                np.add.at(f, faces[:, q], n)
            v += unit(f) * air * dt
        v *= slow if s < steps * .7 else .93
        x = x + v * dt * free[:, None]
        if len(pins):
            t = min(1., (s + 1) / (steps * .35))
            x[pins] = p0 + (goal - p0) * t * t * (3 - 2 * t)
        for it in range(pulls):
            for a, b, l, kk, soft in sets:
                d = x[b] - x[a]
                n = np.linalg.norm(d, axis=1)
                g = n - l
                g = np.where(soft & (g > 0), 0, g)                # these only push
                wa, wb = free[a], free[b]
                w = np.maximum(wa + wb, 1e-9)
                m = (g / np.maximum(n, 1e-9) * kk / w)[:, None] * d
                x[a] += m * wa[:, None]
                x[b] -= m * wb[:, None]
            if near and it in (pulls // 2, pulls - 1) and s % 2 == 0:
                from scipy.spatial import cKDTree
                q = cKDTree(x).query_pairs(near, output_type='ndarray')
                if len(q):
                    q = q[far(q[:, 0], q[:, 1])]
                if len(q):
                    d = x[q[:, 1]] - x[q[:, 0]]
                    n = np.linalg.norm(d, axis=1)
                    m = ((n - near) / np.maximum(n, 1e-6) * .45)[:, None] * d
                    np.add.at(x, q[:, 0], m * free[q[:, 0]][:, None])
                    np.add.at(x, q[:, 1], -m * free[q[:, 1]][:, None])
            for fn in solid:
                y = fn(x)
                hit = (np.abs(y - x).sum(1) > 1e-7) & (free > 0)
                x[hit] = y[hit]
                if grip and it == pulls - 1:                      # what lies on something doesn't slide
                    y = x.copy()
                    y[hit] = old[hit] + (x[hit] - old[hit]) * (1 - grip)
                    x[hit] = fn(y)[hit]
        v = (x - old) / dt
        q = np.linalg.norm(v, axis=1)
        v *= np.minimum(1, 4. / np.maximum(q, 1e-6))[:, None]
    os.makedirs(KEPT, exist_ok=True)
    np.save(path, x)
    return x


# ------------------------------------------------------------ what cloth can't go through
def _named(fn, *key):
    fn.key = repr(key)
    return fn


def wall(z=0.):
    """stands at z, everything stays in front of it"""
    return _named(lambda x: np.stack([x[:, 0], x[:, 1], np.maximum(x[:, 2], z)], 1), 'wall', z)


def floor(y=0.):
    return _named(lambda x: np.stack([x[:, 0], np.maximum(x[:, 1], y), x[:, 2]], 1), 'floor', y)


def rod(a, b, r):
    """a line, a pole or a peg from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    ll = d @ d

    def fn(x):
        t = np.clip((x - a) @ d / ll, 0, 1)
        o = x - a - t[:, None] * d
        n = np.linalg.norm(o, axis=1)
        k = n < r
        y = x.copy()
        y[k] = (a + t[:, None] * d + o / np.maximum(n, 1e-6)[:, None] * r)[k]
        return y
    return _named(fn, 'rod', a.tolist(), b.tolist(), r)


def block(mid, half, round_=.01):
    """a table's top, a bench, a stool seen from any side"""
    mid, half = np.asarray(mid, float), np.asarray(half, float)

    def fn(x):
        q = x - mid
        core = np.clip(q, -(half - round_), half - round_)
        o = q - core
        n = np.linalg.norm(o, axis=1)
        y = x.copy()
        k = (n < round_) & (n > 1e-9)
        y[k] = (mid + core + o / np.maximum(n, 1e-9)[:, None] * round_)[k]
        k = n <= 1e-9                                            # deep inside: out by the nearest side
        if k.any():
            g = half - np.abs(q[k])
            i = g.argmin(1)
            z = q[k].copy()
            s = np.sign(z[np.arange(len(z)), i])
            z[np.arange(len(z)), i] = np.where(s == 0, 1, s) * half[i]
            y[k] = mid + z
        return y
    return _named(fn, 'block', mid.tolist(), half.tolist(), round_)

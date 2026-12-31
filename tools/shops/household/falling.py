"""Cloth that falls by its own weight on whatever stands below it, and stays there with its folds. For quilts, towels, cloths over a table, clothes over a chair.
    X = fall(flat(2.0, 1.6, .045, (0, .9, 0)), [box((0, .3, 0), (.9, .3, .6), .05), floor(0)])
    sheet(b, X, .008, ['linen', 'indigo'])
A solid is a function that says for places (n,3) how far they are outside of it, in metres. Takes about two seconds for a bed."""
import math

import numpy as np

UP = np.array([0., 1., 0.])


def box(mid, half, r=.02, turn=0.):
    mid, half = np.asarray(mid, float), np.maximum(np.asarray(half, float) - r, 1e-4)
    c, s = math.cos(turn), math.sin(turn)

    def far(p):
        q = p - mid
        q = np.stack([q[:, 0] * c - q[:, 2] * s, q[:, 1], q[:, 0] * s + q[:, 2] * c], 1)
        q = np.abs(q) - half
        return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r
    return far


def rod(a, c, r):
    a, c = np.asarray(a, float), np.asarray(c, float)
    d = c - a

    def far(p):
        t = np.clip((p - a) @ d / (d @ d), 0, 1)
        return np.linalg.norm(p - a - t[:, None] * d, axis=1) - r
    return far


def egg(mid, half):
    """a lump: a body under a quilt, a loaf under a towel"""
    mid, half = np.asarray(mid, float), np.asarray(half, float)
    return lambda p: (np.linalg.norm((p - mid) / half, axis=1) - 1) * half.min()


def floor(y):
    return lambda p: p[:, 1] - y


def side(at, out):
    """a wall through `at`; what is in front of it, towards `out`, is free"""
    at, out = np.asarray(at, float), np.asarray(out, float) / np.linalg.norm(out)
    return lambda p: (p - at) @ out


def soft(solids, k=.03):
    """several solids melted into one, so that cloth does not find the gap between them"""
    def far(p):
        d = np.stack([s(p) for s in solids])
        return -k * np.log(np.exp(-np.clip(d / k, -40, 40)).sum(0))
    return far


def flat(wide, deep, every, mid, turn=0., tilt=0.):
    """a sheet before it falls: (rows along z, columns along x, 3)"""
    nx, nz = max(3, int(round(wide / every)) + 1), max(3, int(round(deep / every)) + 1)
    x, z = np.meshgrid(np.linspace(-wide / 2, wide / 2, nx), np.linspace(deep / 2, -deep / 2, nz))
    c, s = math.cos(turn), math.sin(turn)
    return np.stack([x * c + z * s, x * 0 + z * tilt, -x * s + z * c], -1) + np.asarray(mid, float)


def fall(P, solids, steps=260, stiff=.12, grip=.55, held=None, off=.010, seed=0, rounds=7, like=None):
    """P (rows, columns, 3): where the sheet begins, a little above everything. held: (rows, columns) True where it hangs fast. off: how far its middle stays from
    what it lies on. stiff: 0 silk, .3 a heavy quilt. like: the same sheet laid flat, when P is not (for how long its threads are)"""
    P = np.asarray(P, float)
    n, m = P.shape[:2]
    g = np.random.default_rng(seed)
    F = P if like is None else np.asarray(like, float)
    X = P.reshape(-1, 3) + g.normal(0, .002, (n * m, 3))
    F = F.reshape(-1, 3)
    at = np.arange(n * m).reshape(n, m)
    fast = np.zeros(n * m, bool) if held is None else np.asarray(held).reshape(-1)
    X[fast] = P.reshape(-1, 3)[fast]
    lines = []

    def add(a, c, k):
        a, c = a.reshape(-1), c.reshape(-1)
        if len(a):
            L = np.linalg.norm(F[a] - F[c], axis=1)
            wa, wc = (~fast[a]).astype(float), (~fast[c]).astype(float)
            w = np.maximum(wa + wc, 1e-9)
            lines.append((a, c, L, (k * wa / w)[:, None], (k * wc / w)[:, None], k < .5))
    for o in (0, 1):
        add(at[:, o:-1:2], at[:, o + 1::2], 1.)
        add(at[o:-1:2], at[o + 1::2], 1.)
        add(at[o:-1:2, :-1], at[o + 1::2, 1:], .22)
        add(at[o:-1:2, 1:], at[o + 1::2, :-1], .22)
    for o in (0, 1):
        for q in (0, 1):
            i = np.arange(o * 2 + q, m - 2, 4)
            add(at[:, i], at[:, i + 2], stiff)
            i = np.arange(o * 2 + q, n - 2, 4)
            add(at[i], at[i + 2], stiff)
    V = np.zeros_like(X)
    dt = .016
    e = np.eye(3) * .002
    for k in range(steps):
        old = X.copy()
        V = V * (.985 if k < steps * .6 else .93)
        V[:, 1] -= 9.8 * dt
        X = X + V * dt * (~fast)[:, None]
        for q in range(rounds):
            for a, c, L, wa, wc, weak in lines:
                d = X[c] - X[a]
                l = np.maximum(np.sqrt(np.einsum('ij,ij->i', d, d)), 1e-9)
                f = ((l - L) / l)[:, None] * d
                X[a] += f * wa
                X[c] -= f * wc
            if q % 3 == 2 or q == rounds - 1:
                for s in solids:
                    d = s(X) - off
                    i = np.nonzero((d < 0) & ~fast)[0]
                    if len(i):
                        x = X[i]
                        out = np.stack([s(x + e[j]) - s(x - e[j]) for j in range(3)], 1)
                        out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-9)
                        x = x - out * d[i][:, None]
                        go = x - old[i]
                        go = go - out * np.sum(go * out, 1)[:, None]
                        X[i] = x - go * grip
        V = (X - old) / dt
        v = np.linalg.norm(V, axis=1, keepdims=True)
        V *= np.minimum(1, 3. / np.maximum(v, 1e-9))
    return X.reshape(n, m, 3)


def normals(X):
    a, c = np.gradient(X, axis=1), np.gradient(X, axis=0)
    n = np.cross(a, c)
    return n / np.maximum(np.linalg.norm(n, axis=2, keepdims=True), 1e-9)


class Laid:
    """a fallen sheet one can ask for any place of it: rows and cols from 0 to 1. back: (row, col, towards row, towards col, r): from the line through that place on, square to that
    direction, the sheet is turned back over itself, as somebody leaves a quilt when getting up"""
    def __init__(self, X, back=None):
        self.X, self.back = X, back
        self.long, self.wide = lengths(X)

    def _on(self, R, C):
        from scipy.ndimage import map_coordinates
        n, m = self.X.shape[:2]
        q = np.stack([np.clip(R, 0, 1) * (n - 1), np.clip(C, 0, 1) * (m - 1)])
        return np.stack([map_coordinates(self.X[..., k], q, order=3, mode='nearest') for k in range(3)], -1)

    def __call__(self, R, C):
        R, C = np.asarray(R, float), np.asarray(C, float)
        if self.back is None:
            return self._on(R, C)
        r0, c0, dr, dc, r = self.back
        d = np.array([dr, dc], float) / math.hypot(dr, dc)          # in metres of cloth
        s = (R - r0) * self.long * d[0] + (C - c0) * self.wide * d[1]
        turn = np.clip(s / r, 0, math.pi)
        to = np.where(s <= 0, s, np.where(s < math.pi * r, r * np.sin(turn), -(s - math.pi * r)))
        lift = np.where(s <= 0, 0, r * (1 - np.cos(turn)))
        R2, C2 = R + (to - s) * d[0] / self.long, C + (to - s) * d[1] / self.wide
        P = self._on(R2, C2)
        e = .004
        n = np.cross(self._on(R2, C2 + e) - self._on(R2, C2 - e), self._on(R2 + e, C2) - self._on(R2 - e, C2))
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
        n = n * (1 if n[..., 1].mean() > 0 else -1)
        rest = np.clip((s - math.pi * r) / .10, 0, 1)
        return P + n * (lift * (1 - .30 * rest))[..., None]


def lengths(X):
    """how long the sheet is along its columns and its rows"""
    return np.linalg.norm(np.diff(X, axis=0), axis=2).sum(0).mean(), np.linalg.norm(np.diff(X, axis=1), axis=2).sum(1).mean()


def sheet(b, X, thick=.004, tiles=('linen',), widths=None, hem=None, every=.045, puff=None, thread=None, back=None, seed=0, hemmed=None, turned_back=None, stitch=.026):
    """a fallen sheet as real cloth: two sides, a hem all round, so it is never open or thin as paper.
    tiles: its strips, side by side along its rows (each a tile name), widths: how wide each is compared to the others. puff: (metres between two seams, how fat between them): a quilt.
    thread: tile of the stitches one sees along the seams and the hem; stitch: metres from one stitch to the next; hem: tile of its hem; back: tile of its other side"""
    g = np.random.default_rng(seed)
    cloth = Laid(X, turned_back)
    long, wide = cloth.long, cloth.wide
    tiles = list(tiles)
    w = np.ones(len(tiles)) if widths is None else np.asarray(widths, float)
    at = np.concatenate([[0], np.cumsum(w)]) / w.sum()
    cols, seams = [0.], [0.]
    for a, c in zip(at[:-1], at[1:]):                           # every strip has whole seams of its own
        k = max(1, int(round((c - a) * wide / puff[0]))) if puff else 1
        per = 6 if puff else max(1, int(round((c - a) * wide / every)))
        for i in range(k):
            u0, u1 = a + (c - a) * i / k, a + (c - a) * (i + 1) / k
            f = np.linspace(0, 1, per + 1)[1:]
            cols += list(u0 + (u1 - u0) * (.5 - .5 * np.cos(math.pi * f)) if puff else u0 + (u1 - u0) * f)
            seams.append(u1)
    cols, seams = np.array(cols), np.array(seams)
    nr = max(4, int(round(long / (every * (.75 if puff else 1.)))))
    rows = np.linspace(0, 1, nr + 1)
    Y = cloth(*np.meshgrid(rows, cols, indexing='ij'))
    N = normals(Y)
    if (N if turned_back is None else normals(X))[..., 1].mean() < 0:
        N = -N
    fat = np.zeros(Y.shape[:2])
    if puff:
        k = np.clip(np.searchsorted(seams, cols, 'right') - 1, 0, len(seams) - 2)
        f = np.clip((cols - seams[k]) / (seams[k + 1] - seams[k]), 0, 1)
        arch = np.sqrt(np.clip(np.sin(math.pi * f), 0, 1))
        draw = np.array([np.interp(rows, np.linspace(0, 1, nr // 2 + 1), g.uniform(-1, 1, nr // 2 + 1)) for _ in range(len(seams))])      # the thread draws the cloth together, now more, now less
        near = draw[k].T * (1 - f) + draw[np.minimum(k + 1, len(seams) - 1)].T * f
        fat = puff[1] * arch * (1 + .45 * near)
        ends = np.clip(np.minimum(rows, 1 - rows) * long / .03, 0, 1) ** .5
        fat = fat * ends[:, None]
    top, low = Y + N * (thick + fat)[..., None], Y - N * (thick + fat * .25)[..., None]
    o = g.random(2) * 2
    U = np.stack(np.meshgrid(cols * wide, rows * long), -1) + o
    turned = np.sum(np.cross(Y[0, 1] - Y[0, 0], Y[1, 0] - Y[0, 0]) * N[0, 0]) < 0
    s = b.group()
    for j, t in enumerate(tiles):
        i = np.nonzero((cols >= at[j] - 1e-9) & (cols <= at[j + 1] + 1e-9))[0]
        b.grid(top[:, i], U[:, i], t, s, flip=turned)
    q = np.unique(np.concatenate([np.arange(0, len(cols), 3 if puff else 1), [len(cols) - 1]]))
    j = np.unique(np.concatenate([np.arange(0, nr + 1, 2 if puff else 1), [nr]]))      # one hardly sees a quilt from below
    b.grid(low[j][:, q], U[j][:, q], back or tiles[0], b.group(), flip=not turned)
    r = thick + .0025
    ring = np.concatenate([Y[0, :-1], Y[:-1, -1], Y[-1, :0:-1], Y[:0:-1, 0]])
    keep = np.concatenate([[True], np.linalg.norm(np.diff(ring, axis=0), axis=1) > .012])
    b.ring(ring[keep], max(r, .004), 5, hem or tiles[0])
    if thread:
        def dash(p, d, n, half=min(stitch / 4, .010), fine=.0016):
            e = np.cross(n, d)
            e = e / np.maximum(np.linalg.norm(e, axis=1, keepdims=True), 1e-9)
            p = p + n * .0022
            q = np.stack([p - d * half - e * fine, p + d * half - e * fine, p + d * half + e * fine, p - d * half + e * fine], 1)
            b.quads(q, np.stack([q[..., 0], q[..., 2]], -1), thread)
        for u in (seams[1:-1] if puff else []):
            many = max(2, int(long / stitch))
            v = (np.arange(many) + .5 + g.uniform(-.12, .12, many)) / many
            d = cloth(np.minimum(v + .002, 1), u + 0 * v) - cloth(np.minimum(v + .002, 1) - .002, u + 0 * v)
            c = int(np.argmin(np.abs(cols - u)))
            nn = np.stack([np.interp(v, rows, N[:, c, i]) for i in range(3)], 1)
            nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
            y = np.stack([np.interp(v, rows, top[:, c, i]) for i in range(3)], 1)
            dash(y, d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9), nn)
        if hemmed is None or hemmed:                            # a stitch over the hem, every three centimetres
            for line, inn, over in ((Y[0], Y[1], N[0]), (Y[-1], Y[-2], N[-1]), (Y[:, 0], Y[:, 1], N[:, 0]), (Y[:, -1], Y[:, -2], N[:, -1])):
                L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
                x = np.arange(.02, L[-1] - .01, stitch + .004)
                on = lambda F: np.stack([np.interp(x, L, F[:, i]) for i in range(3)], 1)
                p, nn = on(line), on(over)
                d = on(inn) - p
                d /= np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9)
                dash(p + d * .006 + nn * r, d, nn, .008, .0018)
    return top

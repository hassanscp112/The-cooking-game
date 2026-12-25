"""Rods, rings and turned things: what the soup tripod, the roast and the oven are put together from.
Metres, Y up. Vertex colours: r shade, g second tile, b third tile, a what the fire sees (see game/look/scan.gdshader)."""
import math

import numpy as np

TILE = 2.                                            # a 256 px tile is two metres, like everywhere in the place
V = lambda *a: np.array(a, float)


def unit(v):
    return v / np.linalg.norm(v)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Part:
    """a mesh put together from pieces; every piece says whether it is round (soft) or cut flat"""
    def __init__(self):
        self.v, self.n, self.u, self.c, self.t, self.k = [], [], [], [], [], 0

    def add(self, v, n, u, c, t):
        self.v.append(v), self.n.append(n), self.u.append(u), self.c.append(c), self.t.append(np.asarray(t, int) + self.k)
        self.k += len(v)

    def flat(self, tris, uv, col):
        """tris: (n, 3, 3)"""
        tris = np.asarray(tris, float)
        n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
        L = np.linalg.norm(n, axis=1)
        ok = L > 1e-10
        n = np.repeat(n[ok] / L[ok, None], 3, 0)
        self.add(tris[ok].reshape(-1, 3), n, np.asarray(uv, float)[ok].reshape(-1, 2), np.asarray(col, float)[ok].reshape(-1, 4), np.arange(ok.sum() * 3).reshape(-1, 3))

    def grid(self, P, U, C, closed=True, soft=True, flip=False):
        """P: rows x around x 3. A closed grid has its first column again at the end (own picture place, same normal)."""
        r, k = P.shape[:2]
        t = []
        for i in range(r - 1):
            for j in range(k - 1):
                a, b, c, d = i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j
                t += [(a, b, c), (a, c, d)]
        t = np.array(t)
        if flip:
            t = t[:, ::-1]
        p, u, c = P.reshape(-1, 3), U.reshape(-1, 2), C.reshape(-1, 4)
        fn = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        good = np.linalg.norm(fn, axis=1) > 1e-11
        t, fn = t[good], fn[good]
        if not soft:
            q = t.reshape(-1)
            self.add(p[q], np.repeat(fn / np.linalg.norm(fn, axis=1, keepdims=True), 3, 0), u[q], c[q], np.arange(len(q)).reshape(-1, 3))
            return
        n = np.zeros_like(p)
        for i in range(3):
            np.add.at(n, t[:, i], fn)
        n = n.reshape(r, k, 3)
        if closed:
            s = n[:, 0] + n[:, -1]
            n[:, 0] = n[:, -1] = s
        for i in (0, r - 1):                          # a ring drawn together to a point
            if np.ptp(P[i], axis=0).max() < 1e-6:
                n[i] = n[i].sum(0)
        n = n.reshape(-1, 3)
        self.add(p, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12), u, c, t)

    def moved(self, M, at):
        """everything so far turned by M and moved"""
        self.v = [v @ np.asarray(M).T + at for v in self.v]
        self.n = [n @ np.asarray(M).T for n in self.n]
        return self

    def join(self, o, M=np.eye(3), at=(0, 0, 0), col=None):
        for v, n, u, c, t in zip(o.v, o.n, o.u, o.c, o.t):
            c = c if col is None else col(v @ M.T + at, n @ M.T, c)
            self.v.append(v @ M.T + at), self.n.append(n @ M.T), self.u.append(u), self.c.append(c), self.t.append(t + self.k)
        self.k += o.k

    def paint(self, f):
        self.c = [f(v, n, c) for v, n, c in zip(self.v, self.n, self.c)]

    def put(self, glb, name, mat):
        v, n, u, c, t = (np.concatenate(x) for x in (self.v, self.n, self.u, self.c, self.t))
        glb.add(name, v, n, u, t, mat, colours=c)
        print('%-10s %5d triangles   %s .. %s' % (name, len(t), v.min(0).round(3), v.max(0).round(3)))
        return len(t)


def rods(path, rad, sides, u_scale, start=None, around=None, turn=0., rough=0., seed=0, cap=False, closed=False):
    """rings of a bent rod: points, picture places. rad(i, angle) or a number; the picture runs along the rod"""
    path = np.asarray(path, float)
    g = np.random.default_rng(seed)
    m = len(path)
    dist = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    P, U = np.zeros((m, sides + 1, 3)), np.zeros((m, sides + 1, 2))
    a0 = start
    for i in range(m):
        if closed:
            d = unit(path[(i + 1) % (m - 1)] - path[(i - 1) % (m - 1)])
        else:
            d = unit(path[min(i + 1, m - 1)] - path[max(i - 1, 0)])
        if a0 is None:
            a0 = unit(np.cross(d, [0, 1, 0] if abs(d[1]) < .9 else [1, 0, 0]))
        a0 = unit(a0 - (a0 @ d) * d)
        b0 = np.cross(d, a0)
        w = 1 + rough * (g.random(sides) - .5) * 2
        for k in range(sides + 1):
            an = 2 * math.pi * (k % sides) / sides + turn
            r = (rad(i, an) if callable(rad) else rad) * w[k % sides]
            P[i, k] = path[i] + (a0 * math.cos(an) + b0 * math.sin(an)) * r
            U[i, k] = (k / sides * (around if around else 1), dist[i] / u_scale)
    return P, U


def ends(part, ring, out, col, centre=None):
    """closes a ring with a flat fan that looks towards `out`"""
    r = np.asarray(ring[:-1])
    m = r.mean(0) if centre is None else centre
    k = len(r)
    a = unit(np.cross(out, [0, 1, 0] if abs(out[1]) < .9 else [1, 0, 0]))
    b = np.cross(out, a)
    size = np.linalg.norm(r - m, axis=1).max()
    uv = [(.5 + .47 * (q - m) @ a / size, .5 + .47 * (q - m) @ b / size) for q in r]
    T, W = [], []
    for i in range(k):
        j = (i + 1) % k
        t, w = [m, r[i], r[j]], [(.5, .5), uv[i], uv[j]]
        if np.cross(t[1] - t[0], t[2] - t[0]) @ out < 0:
            t, w = [t[0], t[2], t[1]], [w[0], w[2], w[1]]
        T.append(t), W.append(w)
    part.flat(T, W, [[col] * 3] * k)


def iron(p, n, shade=1., rust=0., soot=0., see=1.):
    s = np.broadcast_to
    k = p.shape[:-1]
    return np.stack([s(shade, k), s(rust, k), s(soot, k), s(see, k)], -1)


def rod(part, path, rad, sides=6, shade=1., rust=.2, see=1., caps=True, start=None, turn=0., closed=False):
    P, U = rods(path, rad, sides, TILE * .5, start=start, around=.25, turn=turn, closed=closed)
    mid = np.asarray(path)[:, None]
    n = (P - mid) / np.maximum(np.linalg.norm(P - mid, axis=-1, keepdims=True), 1e-9)
    part.grid(P, U, iron(P, n, shade * (.72 + .28 * smooth(-.8, .5, n[..., 1])), rust, 0, see))
    if caps and not closed:
        for k, j in ((0, 1), (-1, -2)):
            ends(part, P[k], unit(np.asarray(path[k]) - np.asarray(path[j])), (.8, rust, 0, see))


def lathe(part, prof, around, col, u=1.25, v0=0., flip=False, soft=True, wob=0.):
    """the picture runs `u` tiles round and in true length up the side, so the dots stay square on the belly"""
    prof = np.asarray(prof, float)
    an = np.arange(around + 1) * 2 * math.pi / around
    w = 1 + wob * np.array([math.sin(2 * a + .7) + .6 * math.sin(3 * a + 2.) + .35 * math.sin(7 * a) for a in an])
    w[-1] = w[0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    P = np.stack([prof[:, :1] * np.cos(an) * w, np.repeat(prof[:, 1:], around + 1, 1), prof[:, :1] * np.sin(an) * w], -1)
    U = np.stack(np.broadcast_arrays(np.arange(around + 1) / around * u, (v0 - L)[:, None] / TILE * 1.0), -1)
    part.grid(P, U, col(P, L), soft=soft, flip=flip)
    return P

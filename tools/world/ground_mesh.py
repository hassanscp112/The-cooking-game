"""The same laws as ground_flow.py on loose points instead of a square table. Streams on a square table like to run along its lines; on loose points no direction is special.
Rivers are points of the mesh themselves."""
import heapq

import numpy as np
from numba import njit, prange
from scipy.spatial import Delaunay, cKDTree
import ground_flow as gf


class Mesh:
    def __init__(s, x0, z0, x1, z1, d, seed, rivers=None):
        """points about d metres apart between the corners. rivers: ground_rivers.Rivers"""
        I, J = np.arange(int(np.floor(z0 / d)), int(np.ceil(z1 / d)) + 1), np.arange(int(np.floor(x0 / d)), int(np.ceil(x1 / d)) + 1)
        a, b = gf.dice(I[0], J[0], len(I), len(J), 1, seed), gf.dice(I[0], J[0], len(I), len(J), 1, seed + 1)
        p = np.stack([(J[None] + (a - .5) * .8 + .5 * (I[:, None] % 2)) * d, (I[:, None] + (b - .5) * .8) * d], -1).reshape(-1, 2).astype('f8')
        rim = np.array([[x0 - 3 * d, z0 - 3 * d], [x1 + 3 * d, z0 - 3 * d], [x0 - 3 * d, z1 + 3 * d], [x1 + 3 * d, z1 + 3 * d]])
        s.river = np.zeros(0, int)
        if rivers is not None and len(rivers.p):
            rp, rz, ra = rivers.points(d * .9); m = (rp[:, 0] > x0) & (rp[:, 1] > z0) & (rp[:, 0] < x1) & (rp[:, 1] < z1); rp, s.rz, s.ra = rp[m], rz[m], ra[m]
            if len(rp): p = p[cKDTree(rp).query(p)[0] > .62 * d]
            s.river = np.arange(len(p), len(p) + len(rp)); p = np.concatenate([p, rp])
        s.p = np.concatenate([p, rim]); s.d = d; s.tri = Delaunay(s.p); t = s.tri.simplices.astype(np.int64); n = len(s.p)
        e = np.concatenate([t[:, [1, 2]], t[:, [2, 0]], t[:, [0, 1]]]); A, B, C = (s.p[t[:, k]] for k in range(3)); c2 = np.abs((B - A)[:, 0] * (C - A)[:, 1] - (B - A)[:, 1] * (C - A)[:, 0]); c2 = np.maximum(c2, 1e-3)
        cot = np.concatenate([((B - A) * (C - A)).sum(1), ((C - B) * (A - B)).sum(1), ((A - C) * (B - C)).sum(1)]) / np.tile(c2, 3) / 2
        s.own = np.bincount(t.ravel(), np.repeat(c2 / 6, 3), n); a, b = np.concatenate([e[:, 0], e[:, 1]]), np.concatenate([e[:, 1], e[:, 0]]); k = a * n + b; u, i = np.unique(k, return_inverse=True); w = np.bincount(i, np.tile(cot, 2))
        a, b = u // n, u % n; s.ptr = np.concatenate([[0], np.cumsum(np.bincount(a, minlength=n))]).astype('i4'); s.nb = b.astype('i4'); s.far = np.hypot(*(s.p[a] - s.p[b]).T); s.w = np.maximum(w, 0)
        s.open = np.zeros(n, bool); s.open[np.unique(s.tri.convex_hull)] = True; s.open |= (s.p[:, 0] < x0) | (s.p[:, 1] < z0) | (s.p[:, 0] > x1) | (s.p[:, 1] > z1)
        s.own = np.minimum(s.own, 4 * d * d)

    def at(s, v, q):
        """values of the points at loose places, nan outside"""
        i = s.tri.find_simplex(q); out = i < 0; i[out] = 0; T = s.tri.transform[i]; b = np.einsum('ijk,ik->ij', T[:, :2], q - T[:, 2]); r = (v[s.tri.simplices[i]] * np.column_stack([b, 1 - b.sum(1)])).sum(1); r[out] = np.nan; return r

    def to(s, v, X, Z):
        """values of the points on a table of places, straight between them"""
        q = np.stack(np.meshgrid(X, Z), -1).reshape(-1, 2); i = s.tri.find_simplex(q); i[i < 0] = 0; T = s.tri.transform[i]; b = np.einsum('ijk,ik->ij', T[:, :2], q - T[:, 2]); b = np.column_stack([b, 1 - b.sum(1)])
        return (v[s.tri.simplices[i]] * b).sum(1).reshape(len(Z), len(X))


@njit(cache=True)
def flood(z, fixed, ptr, nb):
    N = len(z); f = np.full(N, np.inf); order = np.empty(N, np.int32); k = 0; done = np.zeros(N, np.uint8); heap = [(0., np.int64(0))]; heap.pop(); pit = np.empty(N, np.int64)
    for p in range(N):
        if fixed[p]: f[p] = z[p]; done[p] = 1; heap.append((z[p], np.int64(p)))
    heapq.heapify(heap); a = b = 0
    while heap or a < b:
        if a < b: p = pit[a]; a += 1
        else: _, p = heapq.heappop(heap); a = b = 0
        order[k] = p; k += 1; lift = f[p] + 1e-4
        for e in range(ptr[p], ptr[p + 1]):
            q = np.int64(nb[e])
            if done[q]: continue
            done[q] = 1
            if z[q] <= lift: f[q] = lift; pit[b] = q; b += 1
            else: f[q] = z[q]; heapq.heappush(heap, (z[q], q))
    return f, order[:k]


@njit(cache=True, parallel=True)
def down(f, fixed, ptr, nb, far):
    N = len(f); to = np.empty(N, np.int32); L = np.ones(N)
    for p in prange(N):
        to[p] = p
        if fixed[p]: continue
        best = 0.
        for e in range(ptr[p], ptr[p + 1]):
            s = (f[p] - f[nb[e]]) / far[e]
            if s > best: best = s; to[p] = nb[e]; L[p] = far[e]
    return to, L


@njit(cache=True, parallel=True)
def creep(z, D, own, steep, fixed, ptr, nb, far, w, rounds):
    a = z.copy(); b = z.copy()
    for r in range(rounds):
        for p in prange(len(z)):
            if fixed[p]: continue
            s = 0.; k = 0.
            for e in range(ptr[p], ptr[p + 1]):
                g = a[nb[e]] - a[p]; t = g / far[e] / steep[p]; t = t * t; v = w[e] * (1 / (1 - t) if t < .5 else 2.); s += g * v; k += v
            c = D[p] / (own[p] * rounds)
            b[p] = a[p] + s * min(c, .4 / max(k, 1e-9))
        a, b = b, a
    return a

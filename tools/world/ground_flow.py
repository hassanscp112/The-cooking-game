"""The fast loops of ground.py: where water runs on a table of heights, how it cuts, how slopes creep and slide. Tables are [row = z, column = x], flat in memory."""
import heapq

import numpy as np
from numba import njit, prange

DR = np.array([-1, -1, -1, 0, 0, 1, 1, 1])
DC = np.array([-1, 0, 1, -1, 1, -1, 0, 1])


@njit(cache=True)
def _hash(i, j, s):
    h = (i * 374761393 + j * 668265263 + s * 974634777) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177 + 1013904223) & 0xffffffff
    h = ((h ^ (h >> 15)) * 1597334677) & 0xffffffff
    return ((h ^ (h >> 16)) & 0xffffff) / 0x1000000


@njit(cache=True, parallel=True)
def dice(i0, j0, n, m, step, seed):
    """a number from 0 to 1 for every point of a table, the same one whoever asks: i0, j0 the place of its first point, step between points, in whole units"""
    out = np.empty((n, m), np.float32)
    for i in prange(n):
        for j in range(m): out[i, j] = _hash(i0 + i * step, j0 + j * step, seed)
    return out


@njit(cache=True)
def noise_one(x_, z_, long, seed, octaves, gain):
    a, f, r, t = 1., 1. / long, 0., 0.
    for o in range(octaves):
        x, y = x_ * f + 31.7 * o, z_ * f + 17.3 * o
        i0, j0 = int(np.floor(y)), int(np.floor(x)); fy, fx = y - i0, x - j0
        v = 0.
        for p in range(2):
            for q in range(2):
                w = _hash(i0 + p, j0 + q, seed + o) * 6.2831853
                u = 1 - abs(fy - p); u = u * u * u * (u * (u * 6 - 15) + 10)
                k = 1 - abs(fx - q); k = k * k * k * (k * (k * 6 - 15) + 10)
                v += u * k * (np.cos(w) * (fx - q) + np.sin(w) * (fy - p))
        r += a * v * 1.5; t += a * a; a *= gain; f *= 2.03
    return r / np.sqrt(t)


@njit(cache=True, parallel=True)
def noise(x0, z0, n, m, dx, long, seed, octaves=4, gain=.5):
    """soft noise, about -1 to 1, that belongs to places and not to tables. long: size of its biggest lumps in metres"""
    out = np.empty((n, m), np.float32)
    for i in prange(n):
        for j in range(m): out[i, j] = noise_one(x0 + j * dx, z0 + i * dx, long, seed, octaves, gain)
    return out


@njit(cache=True, parallel=True)
def noise_at(x, z, long, seed, octaves=3, gain=.5):
    """the same noise at loose places"""
    out = np.empty(len(x))
    for i in prange(len(x)): out[i] = noise_one(x[i], z[i], long, seed, octaves, gain)
    return out


@njit(cache=True)
def flood(z, fixed, open_edge=True):
    """Water level of every point if all hollows were full, and the points in the order in which water reaches them from below.
    fixed: points that take any water (rivers, sea). open_edge: water may leave over the table's edge."""
    n, m = z.shape; N = n * m
    f = np.full(N, np.inf, np.float64); order = np.empty(N, np.int32); k = 0
    done = np.zeros(N, np.uint8); heap = [(0., 0)]; heap.pop()
    pit = np.empty(N, np.int32)
    for i in range(n):
        for j in range(m):
            p = i * m + j
            if fixed[i, j] or (open_edge and (i == 0 or j == 0 or i == n - 1 or j == m - 1)):
                f[p] = z[i, j]; done[p] = 1; heap.append((f[p], p))
    heapq.heapify(heap); a = b = 0
    while heap or a < b:
        if a < b: p = pit[a]; a += 1
        else: _, p = heapq.heappop(heap); a = b = 0
        order[k] = p; k += 1; i, j = p // m, p % m; h = f[p]
        for d in range(8):
            r, c = i + DR[d], j + DC[d]
            if r < 0 or c < 0 or r >= n or c >= m: continue
            q = r * m + c
            if done[q]: continue
            done[q] = 1; lift = h + 1e-4
            if z[r, c] <= lift: f[q] = lift; pit[b] = q; b += 1
            else: f[q] = z[r, c]; heapq.heappush(heap, (f[q], q))
    return f.reshape(n, m), order


@njit(cache=True, parallel=True)
def down(f, fixed, ox, oz, dx, open_edge=True):
    """For every point the neighbour it runs to (itself: nowhere) and how far that is. Points stand a little beside the square grid (ox, oz in cells), so no stream follows its lines."""
    n, m = f.shape; to = np.empty(n * m, np.int32); far = np.empty(n * m, np.float32)
    for i in prange(n):
        for j in range(m):
            p = i * m + j; to[p] = p; far[p] = dx
            if fixed[i, j] or (open_edge and (i == 0 or j == 0 or i == n - 1 or j == m - 1)): continue
            best = 0.
            for d in range(8):
                r, c = i + DR[d], j + DC[d]
                if r < 0 or c < 0 or r >= n or c >= m: continue
                u, v = DR[d] + oz[r, c] - oz[i, j], DC[d] + ox[r, c] - ox[i, j]
                w = np.sqrt(u * u + v * v) * dx; s = (f[i, j] - f[r, c]) / w
                if s > best: best = s; to[p] = r * m + c; far[p] = w
    return to, far


@njit(cache=True)
def gather_all(to, own):
    """like `gather`, but nothing gets lost on flat ground: a point passes its water on only when all from above has come in. For the finished ground; slower"""
    a = own.ravel().astype(np.float64).copy(); n = len(to); wait = np.zeros(n, np.int32); row = np.empty(n, np.int64); k = 0
    for p in range(n):
        if to[p] != p: wait[to[p]] += 1
    for p in range(n):
        if wait[p] == 0: row[k] = p; k += 1
    j = 0
    while j < k:
        p = row[j]; j += 1; q = to[p]
        if q == p: continue
        a[q] += a[p]; wait[q] -= 1
        if wait[q] == 0: row[k] = q; k += 1
    return a.reshape(own.shape)


@njit(cache=True)
def gather(order, to, own):
    """everything that comes past a point: own rain and what runs in from above"""
    a = own.ravel().astype(np.float64).copy()
    for k in range(len(order) - 1, -1, -1):
        p = order[k]
        if to[p] != p: a[to[p]] += a[p]
    return a.reshape(own.shape)


@njit(cache=True)
def cut(z, order, to, far, area, rise, K, m_, steep, fixed, start):
    """One step of time: the ground rises, streams cut by water and slope (implicit, so steps may be long), and nothing stays steeper than its rock can stand.
    start: a stream begins where its ground (m2) times the square of its slope is more than this (Montgomery and Dietrich 1988); above that only soil creeps"""
    h = z.ravel(); A = area.ravel(); U = rise.ravel(); k_ = K.ravel(); S = steep.ravel(); F = fixed.ravel(); B = start.ravel()
    for p in order:
        if F[p]: continue
        q = to[p]; v = h[p] + U[p]
        if q != p:
            s = max((h[p] - h[q]) / far[p], .02); x = A[p] * s * s / B[p]; x = x * x; e = k_[p] * A[p] ** m_ / far[p] * x / (1 + x)
            if v > h[q]: v = (v + e * h[q]) / (1 + e)
            top = h[q] + S[p] * far[p]
            if v > top: v = top
        h[p] = v
    return z


@njit(cache=True, parallel=True)
def creep(z, D, dx, steep, fixed, rounds):
    """Soil creeps downhill, faster the nearer a slope comes to the steepest it can be: round hilltops, straight sides. D in square metres for all rounds together"""
    n, m = z.shape; a = z.copy(); b = z.copy()
    for r in range(rounds):
        for i in prange(1, n - 1):
            for j in range(1, m - 1):
                if fixed[i, j]: b[i, j] = a[i, j]; continue
                h = a[i, j]; s = 0.; c = 1. / (dx * steep[i, j])
                for d in range(4):
                    g = a[i + (1 if d == 0 else -1 if d == 1 else 0), j + (1 if d == 2 else -1 if d == 3 else 0)] - h
                    t = g * c; t = t * t
                    s += g / (1 - t) if t < .5 else g * 2.
                b[i, j] = h + s * min(D[i, j] / (dx * dx * rounds), .04)
        for j in prange(m): b[0, j] = b[1, j]; b[n - 1, j] = b[n - 2, j]
        for i in prange(n): b[i, 0] = b[i, 1]; b[i, m - 1] = b[i, m - 2]
        a, b = b, a
    return a


@njit(cache=True, parallel=True)
def round_tops(z, most, fixed, dx, rounds):
    """Takes off ridges and corners that are sharper than soil leaves them. most: the strongest curve a ridge may have (1/m)"""
    n, m = z.shape; a = z.copy(); b = z.copy()
    for r in range(rounds):
        for i in prange(1, n - 1):
            for j in range(1, m - 1):
                c = (a[i - 1, j] + a[i + 1, j] + a[i, j - 1] + a[i, j + 1] - 4 * a[i, j]) / (dx * dx) + most[i, j]
                b[i, j] = a[i, j] + .22 * dx * dx * c if c < 0 and not fixed[i, j] else a[i, j]
        a, b = b, a
    return a

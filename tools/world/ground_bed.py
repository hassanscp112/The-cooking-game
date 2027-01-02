"""The small forms in finished ground: flat valley floors, river beds with bends, pools, steps and banks, shores, lake beds, layers of rock, the unevenness of natural ground."""
import numpy as np
from numba import njit, prange
from scipy import ndimage
from scipy.spatial import cKDTree
import ground_flow as gf
from ground_rivers import apart, depth, ends, pieces, soft_step, uncross, untie, wander, width

BAR = .7                                                        # the bank of gravel and sand inside a bend, in widths of its river


@njit(cache=True)
def _bed(a, b, wa, wb, R, x0, y0, dx, n, m):
    """for every place the piece of river whose edge is nearest: its number, where along it, and how far from the middle (left of the stream: minus)"""
    who = np.full((n, m), -1, np.int32); at = np.zeros((n, m), np.float32); off = np.zeros((n, m), np.float32); best = np.full((n, m), 1e9)
    for k in range(len(a)):
        W = max(wa[k], wb[k]) / 2 + R[k]; dxs, dys = b[k, 0] - a[k, 0], b[k, 1] - a[k, 1]; l2 = max(dxs * dxs + dys * dys, 1e-9)
        j0, j1 = int((min(a[k, 0], b[k, 0]) - W - x0) / dx), int((max(a[k, 0], b[k, 0]) + W - x0) / dx) + 2; i0, i1 = int((min(a[k, 1], b[k, 1]) - W - y0) / dx), int((max(a[k, 1], b[k, 1]) + W - y0) / dx) + 2
        for i in range(max(i0, 0), min(i1, n)):
            for j in range(max(j0, 0), min(j1, m)):
                x, y = x0 + j * dx - a[k, 0], y0 + i * dx - a[k, 1]; t = min(max((x * dxs + y * dys) / l2, 0.), 1.); d = np.hypot(x - t * dxs, y - t * dys); w = wa[k] + t * (wb[k] - wa[k]); g = d - w / 2
                if g < best[i, j] and g < R[k]: best[i, j] = g; who[i, j] = k; at[i, j] = t; off[i, j] = d if dxs * y - dys * x > 0 else -d
    return who, at, off, best


@njit(cache=True)
def _sides(a, b, wa, wb, la, lb, ba, bb, ta, tb, pa, pb, calm, more, wild, steep, R, x0, y0, dx, n, m):
    """how high the ground may stand at the most beside all rivers, so that no bank is a wall: from the water's edge up the bank, flat and wide inside a bend where the river lays down its gravel, short outside of it; then as steep as soil holds, and beside a brook that falls steeply as steep as its slope.
    b: banks (m), t: turns, p: pools, each at both ends of a piece; calm: 0 where the brook falls over steps; more: m by which the flat ground stands higher than the bank, a gravel bank climbs up to it; wild: how the water's edge wavers"""
    low = np.full((n, m), 1e9)
    for k in range(len(a)):
        W = max(wa[k], wb[k]) / 2 + R[k]; dxs, dys = b[k, 0] - a[k, 0], b[k, 1] - a[k, 1]; l2 = max(dxs * dxs + dys * dys, 1e-9)
        j0, j1 = int((min(a[k, 0], b[k, 0]) - W - x0) / dx), int((max(a[k, 0], b[k, 0]) + W - x0) / dx) + 2; i0, i1 = int((min(a[k, 1], b[k, 1]) - W - y0) / dx), int((max(a[k, 1], b[k, 1]) + W - y0) / dx) + 2
        for i in range(max(i0, 0), min(i1, n)):
            for j in range(max(j0, 0), min(j1, m)):
                x, y = x0 + j * dx - a[k, 0], y0 + i * dx - a[k, 1]; t = min(max((x * dxs + y * dys) / l2, 0.), 1.); o = np.hypot(x - t * dxs, y - t * dys); w = wa[k] + t * (wb[k] - wa[k]); d = o - .5 * w
                if d >= R[k]: continue
                f = 1 / (1 - (max(d, 0.) / R[k]) ** 4); w += .16 * min(w, 12.) * wild[i, j] - .1 * w * calm[k] * (pa[k] + t * (pb[k] - pa[k])); d = max(o - .5 * w, 0.); side = (1 if dxs * y - dys * x > 0 else -1) * (ta[k] + t * (tb[k] - ta[k])); bank = ba[k] + t * (bb[k] - ba[k]); inner = max(-side, 0.) ** 1.5 * calm[k]
                r = max(bank * min(max(1.6 - 1.1 * side, .5), 4.) + .3, 1.5) + BAR * w * inner; u = min(d / r, 1.); bank += more[k] * min(2. * inner, 1.); h = la[k] + t * (lb[k] - la[k]) + bank * (.35 * u + .65 * u * u * (3 - 2 * u)) + steep[k] * max(d - r, 0.) * f + 2 * (f - 1) + .03       # steeper and steeper, so that it always meets the slope it is cut into
                if h < low[i, j]: low[i, j] = h
    return low


@njit(cache=True)
def _longest(order, to, use, flat):
    """for every point of a brook how many points long the brook is that it belongs to; 0 if it is born on flat ground. order: what has little ground above it first"""
    n = len(to); up = np.zeros(n); born = np.zeros(n, np.bool_)
    for p in order:
        if not use[p]: continue
        if up[p] == 0: born[p] = not flat[p]
        q = to[p]
        if q != p and use[q]:
            if born[p] and (up[p] + 1 > up[q] or not born[q]): up[q] = up[p] + 1; born[q] = True
            elif not born[q]: up[q] = max(up[q], up[p] + 1)
    for p in order[::-1]:                                      # the longest brook above gives its length to all below; a short arm keeps its own
        q = to[p]
        if use[p] and q != p and use[q] and up[q] == up[p] + 1: up[p] = up[q]
    return np.where(born, up, 0.)


@njit(cache=True)
def _rows(to):
    """all points in an order in which every one comes before the one it runs to"""
    n = len(to); above = np.zeros(n, np.int64); row = np.empty(n, np.int64); k = 0
    for i in range(n):
        if to[i] >= 0: above[to[i]] += 1
    for i in range(n):
        if above[i] == 0: row[k] = i; k += 1
    j = 0
    while j < k:
        t = to[row[j]]; j += 1
        if t >= 0:
            above[t] -= 1
            if above[t] == 0: row[k] = t; k += 1
    return row[:k]


@njit(cache=True)
def _meet(p, to, up, w, row, most=120.):
    """No river ties a knot: one that touches itself again goes straight on there, and a side stream that touches the bigger one runs into it there, not further down. Points that are left over lose their link"""
    n = len(to); gone = np.zeros(n, np.bool_); goes = np.arange(n)
    near = lambda a, b, more: np.hypot(p[a, 0] - p[b, 0], p[a, 1] - p[b, 1]) < .5 * (w[a] + w[b]) + more
    for i in row:
        if gone[i] or to[i] < 0: continue
        l = 0.; a = i; best = -1
        while to[a] >= 0 and l < most:
            b = to[a]; l += np.hypot(p[a, 0] - p[b, 0], p[a, 1] - p[b, 1]); a = b
            if l > 2.5 * (.5 * (w[i] + w[a]) + 1.5) + 2 and near(i, a, 1.5): best = a
        if best >= 0 and up[best] >= 0:
            a = i; on = up[to[i]] == i; main = True
            while a != best: main &= up[to[a]] == a; a = to[a]
            if on and main:
                a = to[i]
                while a != best: gone[a] = True; goes[a] = best; a = to[a]
                to[i] = best; up[best] = i
    for i in range(n):
        if not gone[i] and to[i] >= 0: to[i] = goes[to[i]]
    for i in row[::-1]:
        q = to[i]
        if gone[i] or q < 0 or up[q] == i or up[q] < 0: continue
        main = np.empty(80, np.int64); k = 0; a = q; l = 0.
        while up[a] >= 0 and k < 80 and l < most: b = up[a]; l += np.hypot(p[a, 0] - p[b, 0], p[a, 1] - p[b, 1]); a = b; main[k] = a; k += 1
        a = i; l = 0.; cut = meet = -1
        while l < most:
            for m in range(k):
                if near(a, main[m], 1.): cut = a; meet = main[m]
            if up[a] < 0: break
            b = up[a]; l += np.hypot(p[a, 0] - p[b, 0], p[a, 1] - p[b, 1]); a = b
        if cut >= 0:
            a = to[cut]; to[cut] = meet
            while a != q and a >= 0: b = to[a]; gone[a] = True; goes[a] = meet; a = b
    for i in range(n):
        if gone[i]: to[i] = -1; up[i] = -1
        elif to[i] >= 0:
            for _ in range(99):                                 # what took its place may be left over as well
                if goes[to[i]] == to[i]: break
                to[i] = goes[to[i]]
    for i in range(n):
        if up[i] >= 0 and (gone[up[i]] or to[up[i]] != i): up[i] = -1
    return gone


SILT = 34.                      # m: so near to a river that runs an old bend keeps no water
STUB = 45.                      # m: a side stream shorter than this is none


@njit(cache=True)
def _stubs(p, to, up, row, keep):
    """side streams that are only a stump lose their links"""
    n = len(to); long = np.zeros(n); gone = np.zeros(n, np.bool_)
    for i in row:
        q = to[i]
        if keep[i]: long[i] = 1e9
        if q >= 0: long[q] = max(long[q], long[i] + np.hypot(p[i, 0] - p[q, 0], p[i, 1] - p[q, 1]))
    for i in row[::-1]:
        q = to[i]
        if q >= 0 and (gone[q] or (up[q] >= 0 and up[q] != i and long[i] + np.hypot(p[i, 0] - p[q, 0], p[i, 1] - p[q, 1]) < STUB)): gone[i] = True
    for i in range(n):
        if gone[i]: to[i] = -1; up[i] = -1
    return gone


def _crowd(p, to, up, big, gap=30.):
    """Bends can bring two mouths together again that `apart` has moved away from each other. Where two side streams still come in from both banks within gap metres, the smaller brook goes, with all that runs into it"""
    me = np.arange(len(p)); at = {}; step = np.where(to >= 0, np.hypot(*(p[to] - p).T), 0.); drop = []
    for i in np.flatnonzero((to >= 0) & (up[np.maximum(to, 0)] != me)): at.setdefault(int(to[i]), []).append(int(i))

    def bank(i):
        q = to[i]; a, b = up[q] if up[q] >= 0 else q, to[q] if to[q] >= 0 else q; l = 0.; x = i
        while up[x] >= 0 and l < 25: x = up[x]; l += step[x]
        t, v = p[b] - p[a], p[x] - p[q]; return t[0] * v[1] > t[1] * v[0]

    for q in sorted(at):
        near = list(at[q]); x, l = q, 0.
        while to[x] >= 0 and up[to[x]] == x and l + step[x] <= gap: l += step[x]; x = int(to[x]); near += at.get(x, [])
        for i in at[q]:
            for j in near:
                if i != j and i not in drop and j not in drop and max(i, j) >= big and bank(i) != bank(j): drop.append(max(i, j) if min(i, j) < big else min(i, j, key=lambda k: (_long(up, step, k), k)))
    gone = np.zeros(len(p), bool); gone[drop] = True
    for i in _rows(to)[::-1]:
        if to[i] >= 0 and gone[to[i]]: gone[i] = True
    to[gone] = -1; up[gone] = -1; return len(drop)


def _long(up, step, i):
    l = step[i]
    while up[i] >= 0: i = up[i]; l += step[i]
    return l


@njit(cache=True)
def _fall(level, to, row):
    for i in row:
        if to[i] >= 0 and level[to[i]] > level[i]: level[to[i]] = level[i]


class Bed:
    """the rivers of a spot with all their brooks, ready to be laid into the ground"""
    def __init__(s, R, spot, g, seed, brook):
        """R: ground_rivers.Rivers, g: what ground.grow gives, brook: m3/s of the Earth from which on a stream has a bed of its own"""
        s.R, s.settled, s.row = R, False, None; P, Z, Q, A, to = (R.p, R.z, R.q, R.a, R.to) if len(R.p) else (np.zeros((0, 2)), np.zeros(0), np.zeros(0), np.zeros(0), np.zeros(0, int)); big = len(P)
        q = g['flow'].ravel(); f = g['fixed'].ravel(); m = g['z'].shape[1]; use = (q >= brook) & ~f; use &= ~g['rim'].ravel(); near = s.near_rivers(R, g).ravel(); use &= ~near; use = s.long(use, g, 80. / g['dx']); more = np.flatnonzero(use & (g['area'].ravel() > 3 * R.least)) if big else []
        if len(more): use[more[cKDTree(P).query(np.stack([g['X'][more % m], g['Z'][more // m]], 1))[0] < 80]] = False       # so much water only comes out of a river that is there already
        idx = np.flatnonzero(use); new = np.full(len(q), -1); new[idx] = np.arange(len(idx)) + big; t = g['to'][idx]
        pts = np.stack([g['X'][idx % m], g['Z'][idx // m]], 1) + g['jitter'][idx]; T = new[t]; end = T < 0
        if end.any() and big: d, i = cKDTree(P).query(pts[end]); T[end] = np.where(d < np.where(near[t[end]] | (g['area'].ravel()[t[end]] >= 3 * R.least), 90, 11 + .8 * R.w[i]), i, -1)                # the others end in the sea or a lake
        s.big = big; s.p = np.concatenate([P, pts]).astype('f8'); s.z = np.concatenate([Z, g['z'].ravel()[idx]]); s.q = np.concatenate([np.maximum(Q, .05), q[idx]]); s.a = np.concatenate([A, g['area'].ravel()[idx]]); s.to = np.concatenate([to, T]).astype(np.int64)
        far = np.flatnonzero(end) + big; far = far[s.to[far] >= 0]; k = np.maximum(np.ceil(np.hypot(*(s.p[s.to[far]] - s.p[far]).T) / 2.).astype(int) - 1, 0); own = np.repeat(far, k); at = np.arange(len(own)) - np.repeat(np.cumsum(k) - k, k) + 1     # the last stretch down to the river has points of its own, so that it runs down the slope and not through the air
        if len(own): p = s.p[own] + (s.p[s.to[own]] - s.p[own]) * (at / (np.repeat(k, k) + 1))[:, None]; new = np.arange(len(own)) + len(s.p); last = at == np.repeat(k, k); on = np.where(last, s.to[own], new + 1); s.to[far[k > 0]] = new[at == 1]; s.p = np.concatenate([s.p, p]); s.z = np.concatenate([s.z, s.z[own]]); s.q = np.concatenate([s.q, s.q[own]]); s.a = np.concatenate([s.a, s.a[own]]); s.to = np.concatenate([s.to, on])
        n = len(s.p)
        if not n: return
        s.up = np.full(n, -1, np.int64); o = np.argsort(s.q + np.where(np.arange(n) < big, 1e6, 0), kind='stable'); o = o[s.to[o] >= 0]; s.up[s.to[o]] = o
        k = (s.to >= 0) & (s.up >= 0); small = k & (np.arange(n) >= big)
        for _ in range(8): y = s.p.copy(); y[small] = .5 * s.p[small] + .25 * s.p[s.to[small]] + .25 * s.p[s.up[small]]; s.p = y
        b = np.flatnonzero(np.arange(n) >= big); s.z[b] = np.minimum(s.z[b], ndimage.map_coordinates(g['z'], [(s.p[b, 1] - g['Z'][0]) / g['dx'], (s.p[b, 0] - g['X'][0]) / g['dx']], order=1, mode='nearest'))
        same = s.up[s.to[small]] == np.flatnonzero(small)      # where a brook meets a bigger one it stays as it is
        for _ in range(20): y = s.q.copy(); y[small] = .5 * s.q[small] + .25 * np.where(same, s.q[s.to[small]], s.q[small]) + .25 * s.q[s.up[small]]; s.q = np.where(s.to >= 0, np.minimum(y, 1.5 * s.q), s.q)
        mine = np.arange(n) >= big; size = s.q + np.where(mine, 0, 1e6); keep = np.zeros(n, bool)
        if big: keep[:big] = R.born

        def tie():                                    # who is the bigger one at every meeting
            o = np.argsort(size, kind='stable'); o = o[s.to[o] >= 0]; s.up[:] = -1; s.up[s.to[o]] = o

        def ground(p): return ndimage.map_coordinates(g['z'], [(p[:, 1] - g['Z'][0]) / g['dx'], (p[:, 0] - g['X'][0]) / g['dx']], order=1, mode='nearest')

        def lie(go):                                           # a brook that has moved lies on the ground of its new place, and still runs down
            if go is None: return
            far = np.hypot(*go.T) > .3; may = mine | far; far &= (s.p[:, 0] > g['X'][0]) & (s.p[:, 1] > g['Z'][0]) & (s.p[:, 0] < g['X'][-1]) & (s.p[:, 1] < g['Z'][-1]); s.z[far] = ground(s.p[far]); row = _rows(s.to)
            for i in row:
                if s.to[i] >= 0 and may[s.to[i]]: s.z[s.to[i]] = min(s.z[s.to[i]], s.z[i])
            for i in row[::-1]:
                if s.to[i] >= 0 and may[i]: s.z[i] = max(s.z[i], s.z[s.to[i]] + .002)

        def tidy(): untie(s.p, s.z, s.to, s.w, size); tie(); _stubs(s.p, s.to, s.up, _rows(s.to), keep); _crowd(s.p, s.to, s.up, big); tie()

        lie(apart(s.p, s.z, s.to, s.up, width(s.q), s.q, ~mine)); wander(s, ~mine, seed + 70); s.turn[:big] = R.turn; s.pools[:big] = R.pools; _meet(s.p, s.to, s.up, s.w, _rows(s.to)); tie()
        for _ in range(3): tidy()
        go = uncross(s.p, s.z, s.to, s.up, s.w, ground)
        if go is not None: lie(go); tidy()
        stair = soft_step((s.S - .03) / .05); l = s.w * np.minimum(2.5, .25 / np.maximum(s.S, .02)); r = s.steps % 1.; s.level = s.z - s.bank; s.stair = stair; s.lift = stair * s.S * l * (soft_step((r - .72) / .28) - r)

    def fall(s, level):
        """no water runs up: every point is as low as the lowest before it"""
        if s.row is None: s.row = _rows(s.to)
        _fall(level, s.to, s.row)

    def near_rivers(s, R, g):
        """places so near to one of the world's rivers that no brook has room beside it"""
        if not len(R.p): return np.zeros(g['z'].shape, bool)
        i, j, t, u = pieces(R, 6.); mix = lambda v, t: v[i] + (v[j] - v[i]) * (t if v.ndim == 1 else t[:, None]); n, m = g['z'].shape; w = R.w[i]; who, *_ = _bed(mix(R.p, t), mix(R.p, u), w, w, np.full(len(i), 5.) + .25 * w, g['X'][0], g['Z'][0], g['dx'], n, m); return who >= 0

    def long(s, use, g, least):
        """only brooks that come from further up than this many points, and that are born outside the flat ground of a river"""
        o = _longest(np.argsort(g['area'].ravel(), kind='stable'), g['to'], use, (g['floor'] > .2).ravel()); return use & (o >= least)

    def old(s, z, h, floor, X, Z, dx, still, seed):
        """old beds in flat valley floors: shallow bends the river has left, here and there with water. Gives ground, where ponds are, and their level"""
        n, m = z.shape; no = np.zeros((n, m), bool); b = s.R
        if not len(b.p): return z, no, z
        i, j, t, u = pieces(b, 4.); on = (b.flat[i] > .35) & (b.w[i] > 5); i, j, t, u = i[on], j[on], t[on], u[on]
        if not len(i): return z, no, z
        mix = lambda v, t: v[i] + (v[j] - v[i]) * (t if v.ndim == 1 else t[:, None]); w = .7 * b.w[i]; who, at, off, far = _bed(mix(b.past, t), mix(b.past, u), w, w, np.full(len(i), 6.), X[0], Z[0], dx, n, m); k = who >= 0; W = np.zeros((n, m)); W[k] = w[who[k]]; x = np.clip(np.abs(off) / np.maximum(W / 2 + 3, 1), 0, 1); i, j, t, u = pieces(s, 6.); dry = _bed(mix(s.p, t), mix(s.p, u), mix(s.w, t), mix(s.w, u), np.full(len(i), SILT + 2), X[0], Z[0], dx, n, m)[3]          # m to the next river that runs; the ends of an old bend silt up first
        N = gf.noise(X[0], Z[0], n, m, dx, 150., seed + 77, 2)
        D = np.where(k, (.12 * W ** .7 + .15) * (1 - x * x) ** 1.5 * soft_step(N * 2.2 + .45), 0) * soft_step(floor * 2 - .8) * ~still * soft_step(dry / SILT); return z - D, k & (N > .28) & (floor > .8) & (dry > SILT), h - .22 * np.maximum(W, 1) ** .5 * .7 - .1

    def beds(s, z, x0, y0, dx, still, seed, only=False):
        """the bed itself. Gives ground, water level (nan: dry), flow, how far from the water's edge. only: nothing but the levels of the brooks are set"""
        n, m = z.shape; water = np.full((n, m), np.nan, 'f4'); flow = np.zeros((n, m), 'f4')
        if not len(s.p): return z, water, flow, np.full((n, m), 1e9)
        i, j, t, u = pieces(s, 1.5); mix = lambda v, t: v[i] + (v[j] - v[i]) * (t if v.ndim == 1 else t[:, None]); R = np.minimum(2. + 6. * s.bank[i], 14.) + BAR * s.w[i] * np.maximum(np.abs(s.turn[i]), np.abs(s.turn[j])); we, be = ends(s, s.w), ends(s, s.bank); wa, wb = s.w[i] + (we[i] - s.w[i]) * t, s.w[i] + (we[i] - s.w[i]) * u; at_ = lambda v, p: v[np.clip(((p[:, 1] - y0) / dx + .5).astype(int), 0, n - 1), np.clip(((p[:, 0] - x0) / dx + .5).astype(int), 0, m - 1)]; level = s.level.copy(); here = (s.p[:, 0] > x0) & (s.p[:, 1] > y0) & (s.p[:, 0] < x0 + (m - 1) * dx) & (s.p[:, 1] < y0 + (n - 1) * dx)
        if not s.settled:                                      # water that stood higher than the ground on one of its sides would leave its bed there
            a, b = np.where(s.up >= 0, s.up, np.arange(len(s.p))), np.where(s.to >= 0, s.to, np.arange(len(s.p))); c = s.p[b] - s.p[a]; c = np.stack([-c[:, 1], c[:, 0]], 1) / np.maximum(np.hypot(*c.T), 1e-6)[:, None]; dry = np.where(still, 1e9, z)
            for far in (-4., -2., 0., 2., 4.): level[here] = np.minimum(level, at_(dry, s.p + c * (far + np.sign(far) * s.w / 2)[:, None]) + .1)[here]
            s.fall(level)
        wild = gf.noise(x0, y0, n, m, dx, 13., seed + 91, 2)
        for _ in range(2):                                     # a brook that comes to a deeper river comes down to it in time
            la, lb = mix(level, t), mix(level, u); over = at_(ndimage.maximum_filter(z, int(9 / dx)), mix(s.p, .5 * (t + u))) - np.minimum(la, lb); low = _sides(mix(s.p, t), mix(s.p, u), wa, wb, la, lb, s.bank[i] + (be[i] - s.bank[i]) * t, s.bank[i] + (be[i] - s.bank[i]) * u, mix(s.turn, t), mix(s.turn, u), mix(s.pools, t), mix(s.pools, u), 1 - s.stair[i], np.clip(over - s.bank[i], 0, 1.5), wild, .9 + s.S[i], np.clip(1.4 * over / (.9 + s.S[i]) + 3, 2. + 6. * s.bank[i], 40.) + 1.2 * BAR * s.w[i] * np.maximum(np.abs(s.turn[i]), np.abs(s.turn[j])) ** 1.5 * (1 - s.stair[i]), x0, y0, dx, n, m)
            if s.settled: break                             # found once for a whole land: the same for all its pieces
            level[here] = np.minimum(level, at_(low, s.p))[here]
            s.fall(level)
        if only: s.level = level; s.settled = True; return
        who, at, off, far = _bed(mix(s.p, t), mix(s.p, u), wa, wb, R, x0, y0, dx, n, m)
        on = who >= 0; k = who[on]; f = at[on]; f = t[k] + f * (u[k] - t[k]); a, b = i[k], j[k]; v = lambda q: q[a] + (q[b] - q[a]) * f; w, lev, turn, bank = s.w[a] + (we[a] - s.w[a]) * f, v(level), v(s.turn), s.bank[a] + (be[a] - s.bank[a]) * f; d = np.abs(off[on]); side = np.sign(off[on]) * turn; stair = v(s.stair); pool = v(s.pools) * (1 - stair); w = w + .16 * np.minimum(w, 12.) * wild[on] - .1 * w * pool
        x = np.minimum(2 * d / w, 1.); r = v(s.steps) % 1.; deep = depth(w) * (.4 + 1.3 * np.clip(.5 + .5 * pool, 0, 1) ** 1.5) * (1 - x ** np.clip(1.5 + w / 6, 2, 5)) * np.clip(1 + .8 * side * x, .15, 2.) * (1 + stair * (1.2 * np.exp(-((r - .55) / .2) ** 2) - .45)) + .04 * (1 - x)
        edge = np.maximum(d - w / 2, 0); inner = np.maximum(-side, 0) ** 1.5 * (1 - stair); wide = np.maximum(bank * np.clip(1.6 - 1.1 * side, .5, 4.) + .3, 1.5) + BAR * w * inner; lev = lev + v(s.lift); bed = lev - deep
        y = np.minimum(soft_min(z, low, .12), z); y[on] = np.where(d < w / 2, np.minimum(bed, z[on]), y[on]); wet = np.zeros((n, m), bool); wet[on] = (edge < wide * .6) & (y[on] < lev - .01); wet &= ~still; s.bar = np.zeros((n, m)); s.bar[on] = soft_step(inner * 2.5 - .3) * soft_step((1 - edge / wide) * 3) * (y[on] > lev - .3); s.bar[still] = 0
        y = np.where(still, z, y); L = np.zeros((n, m), 'f4'); L[on] = lev; water[wet] = L[wet]; Q = np.zeros((n, m), 'f4'); Q[on] = v(s.q); flow[wet] = Q[wet]; return y, water, flow, np.where(on, far, 1e9)


def feet(z, h, w, e, steep, still, dx=1.):
    """the flat ground beside rivers, and the slopes that run out onto it in a hollow curve (soil washed down)"""
    d = e * w; over = np.maximum(d - w, 0); R = np.maximum(1.5 * w, np.minimum(14., 3 + 4 * w)); on = (over < R) & (e < 1e8) & ~still; f = h + ndimage.gaussian_filter(.008 * np.minimum(d, w), 12 / dx); top = f + .1 * over + over ** 2 / (18 + over) * .9 * steep; fade = 1 - soft_step((over / R - .3) / .7)
    return np.where(on & (e < 1), f, np.where(on, z + (np.maximum(soft_min(z, top, .5), f) - z) * fade, z)), np.where(on, 1 - soft_step((e - .85) / .5), 0)


def shore(z, lie, level, sea, bed, hard, mud, X, Z, dx, seed):
    """Where land meets standing water. Waves (sea, big lakes) eat high hard land into cliffs with a stony foot, and lay sand where the land comes down flat. Gives ground with the bed of the water, and beach 0 to 1.
    sea: 0 to 1, how strong the waves are; bed: how deep the water is out there (m, more than 0); mud: 0 to 1, still shallow water"""
    n, m = z.shape; out, near = ndimage.distance_transform_edt(~lie, sampling=dx, return_indices=True); inn = ndimage.distance_transform_edt(lie, sampling=dx) if not lie.all() else np.full((n, m), 999.); i, j = np.mgrid[0:n, 0:m]; L = np.where(lie, level, level[tuple(near)]) if np.ndim(level) else np.full((n, m), float(level)); sea = ndimage.gaussian_filter(sea * 1., 12 / dx)
    d = ndimage.gaussian_filter(out - inn, 2 / dx); gz, gx = np.gradient(d, dx); g = np.maximum(np.hypot(gx, gz), .2); gx, gz = gx / g, gz / g
    back = ndimage.map_coordinates(z, [i + gz * 26 / dx, j + gx * 26 / dx], order=1, mode='nearest') - L; back = ndimage.gaussian_filter(np.where(np.abs(d) < 60, back, 0), 14 / dx)      # how high the land stands a little way in
    wild = gf.noise(X[0], Z[0], n, m, dx, 130., seed + 81, 2); cliff = soft_step((back * (.5 + hard) - 3.5 + 1.5 * wild) / 3.5) * sea * (1 - mud)
    far = 17 * cliff * (1 - soft_step(d / 45.)) * (d > -1); y = ndimage.map_coordinates(z, [i + gz * far / dx, j + gx * far / dx], order=1, mode='nearest')        # the waves have taken away the foot of the slope: what stood further in now stands at the edge
    foot = L + .12 + .16 * np.maximum(d, 0) + 1.5 * np.maximum(d - 2.5 - 2 * wild, 0) ** 1.35; y = np.where((d > 0) & (cliff > .02), np.minimum(y, np.maximum(foot, z * 0 + L + .1)) * cliff + y * (1 - cliff), y)
    wide = (9 + 7 * wild) * sea * (1 - cliff) * np.clip(1.4 - back / 9, .15, 1) + 2.; u = np.maximum(d, 0); berm = L + .05 + .075 * np.minimum(u, wide) + np.where(u > wide, .25 * (u - wide) + .04 * (u - wide) ** 2, 0) + .25 * np.exp(-((u - wide) / 2.2) ** 2) * sea; y = np.where(d > 0, soft_min(y, berm, .3) * (1 - cliff) + y * cliff, y); y = np.where(d > 0, np.maximum(y, L + .04 + .01 * u - .6 * np.maximum(u - 22, 0)), y)      # the land holds the water in; further away it may lie lower than the lake
    v = np.maximum(-d, 0); v = v / np.maximum(1 - (v / 150.) ** 2, .001); deep = np.maximum(ndimage.gaussian_filter(bed, 20 / dx), .6);      # 150 m out the floor is as deep as the world says: no piece needs to know a shore further away
    fall = .05 + .16 * cliff - .03 * mud + .05 * (1 - sea); b = deep * (1 - np.exp(-fall * v / deep)) + .12 * np.minimum(v, 1.5) + cliff * .9 * (1 - np.exp(-v / 1.5)); stones = cliff * np.maximum(gf.noise(X[0], Z[0], n, m, dx, 7., seed + 83, 2) - .15, 0) * 2.2 * np.exp(-np.abs(d - 1) / 9.)
    y = np.where(d > 0, y, L - b) + stones; return y, np.where(d > 0, 1 - soft_step((u - wide) / 4.), np.exp(-v / 30.)) * (1 - cliff) * sea, cliff


def soft_min(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)


def layers(z, X, Z, dx, bands, thick, tilt, seed):
    """Hard and soft layers in the rock: hard ones stand out as ledges, soft ones lie back as benches. Only where the slope is steep enough to lay them bare"""
    n, m = z.shape; s = ndimage.gaussian_filter(z, 3 / dx); gz, gx = np.gradient(s, dx); g = np.hypot(gx, gz); k = bands * soft_step((g - .25) / .45) * np.clip(.55 + .8 * gf.noise(X[0], Z[0], n, m, dx, 170., seed + 33, 2), 0, 1)
    if k.max() < .02: return z, np.zeros(z.shape)
    a, b = gf.noise(X[0], Z[0], n, m, dx, 900., seed + 31, 2), gf.noise(X[0], Z[0], n, m, dx, 140., seed + 32, 3); h = z + tilt * 45. * a + .25 * thick * b; u = h / thick; u = u + .35 * np.sin(6.2832 * u * .382 + 1.3) / 2.4; i = np.floor(u); r = u - i     # layers of uneven thickness
    hard = .35 + .3 * ((i * .618034) % 1.); e = np.where(r < 1 - hard, r * .45 / (1 - hard), .45 + .55 * soft_step((r - (1 - hard)) / hard)); ledge = (e - r) * thick * .7
    return z + k * ledge, k * (r > 1 - hard)


def uneven(X, Z, n, m, dx, seed, slope, floor):
    """what the laser sees on natural ground between the big forms: hummocks of fallen trees, tussocks, stones. Metres"""
    return ((.17 * gf.noise(X[0], Z[0], n, m, dx, 9., seed + 41, 2) + .2 * gf.noise(X[0], Z[0], n, m, dx, 2.6, seed + 42, 1)) * (.35 + 1.3 * np.minimum(slope, .8)) * (1 - .6 * floor)).astype('f4')

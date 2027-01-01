"""The small forms in finished ground: flat valley floors, river beds with bends, pools, steps and banks, shores, lake beds, layers of rock, the unevenness of natural ground."""
import numpy as np
from numba import njit, prange
from scipy import ndimage
from scipy.spatial import cKDTree
import ground_flow as gf
from ground_rivers import depth, pieces, soft_step, wander, width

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


class Bed:
    """the rivers of a spot with all their brooks, ready to be laid into the ground"""
    def __init__(s, R, spot, g, seed, brook):
        """R: ground_rivers.Rivers, g: what ground.grow gives, brook: m3/s of the Earth from which on a stream has a bed of its own"""
        P, Z, Q, A, to = (R.p, R.z, R.q, R.a, R.to) if len(R.p) else (np.zeros((0, 2)), np.zeros(0), np.zeros(0), np.zeros(0), np.zeros(0, int)); big = len(P)
        q = g['flow'].ravel(); f = g['fixed'].ravel(); m = g['z'].shape[1]; use = (q >= brook) & ~f; use &= ~g['rim'].ravel(); idx = np.flatnonzero(use); new = np.full(len(q), -1); new[idx] = np.arange(len(idx)) + big; t = g['to'][idx]
        pts = np.stack([g['X'][idx % m], g['Z'][idx // m]], 1) + g['jitter'][idx]; T = new[t]; end = (T < 0) & f[t]
        if end.any() and big: T[end] = cKDTree(P).query(pts[end])[1]
        s.big = big; s.p = np.concatenate([P, pts]).astype('f8'); s.z = np.concatenate([Z, g['z'].ravel()[idx]]); s.q = np.concatenate([np.maximum(Q, brook), q[idx]]); s.a = np.concatenate([A, g['area'].ravel()[idx]]); s.to = np.concatenate([to, T]).astype(np.int64); n = len(s.p)
        if not n: return
        s.up = np.full(n, -1, np.int64); o = np.argsort(s.q + np.where(np.arange(n) < big, 1e6, 0), kind='stable'); o = o[s.to[o] >= 0]; s.up[s.to[o]] = o
        k = (s.to >= 0) & (s.up >= 0); small = k & (np.arange(n) >= big)
        for _ in range(8): y = s.p.copy(); y[small] = .5 * s.p[small] + .25 * s.p[s.to[small]] + .25 * s.p[s.up[small]]; s.p = y
        for _ in range(20): y = s.q.copy(); y[small] = .5 * s.q[small] + .25 * s.q[s.to[small]] + .25 * s.q[s.up[small]]; s.q = np.where(s.to >= 0, np.minimum(y, 1.5 * s.q), s.q)
        wander(s, np.arange(n) < big, seed + 70); s.turn[:big] = R.turn
        stair = soft_step((s.S - .03) / .05); l = s.w * np.minimum(2.5, .25 / np.maximum(s.S, .02)); r = s.steps % 1.; s.level = s.z - s.bank; s.stair = stair; s.lift = stair * s.S * l * (soft_step((r - .72) / .28) - r)

    def beds(s, z, x0, y0, dx, still, seed):
        """the bed itself. Gives ground, water level (nan: dry), flow, how far from the water's edge"""
        n, m = z.shape; water = np.full((n, m), np.nan, 'f4'); flow = np.zeros((n, m), 'f4')
        if not len(s.p): return z, water, flow, np.full((n, m), 1e9)
        i, j, t, u = pieces(s, 1.5); mix = lambda v, t: v[i] + (v[j] - v[i]) * (t if v.ndim == 1 else t[:, None]); R = np.minimum(2. + 6. * s.bank[i], 14.); wa, wb = mix(s.w, t), mix(s.w, u); who, at, off, far = _bed(mix(s.p, t), mix(s.p, u), wa, wb, R, x0, y0, dx, n, m)
        on = who >= 0; k = who[on]; f = at[on]; f = t[k] + f * (u[k] - t[k]); a, b = i[k], j[k]; v = lambda q: q[a] + (q[b] - q[a]) * f; w, lev, turn, bank = v(s.w), v(s.level), v(s.turn), v(s.bank); d = np.abs(off[on]); side = np.sign(off[on]) * turn
        x = np.minimum(2 * d / w, 1.); pool = np.sin(6.2832 * v(np.stack([s.pools, s.pools]).T[:, 0])); r = v(s.steps) % 1.; stair = v(s.stair); deep = depth(w) * (1 + .45 * pool * (1 - stair)) * (1 - x ** np.clip(1.5 + w / 6, 2, 5)) * np.clip(1 + .8 * side * x, .15, 2.) * (1 + stair * (1.2 * np.exp(-((r - .55) / .2) ** 2) - .45)) + .04 * (1 - x)
        edge = np.maximum(d - w / 2, 0); wide = bank * np.clip(1.6 - 1.1 * side, .5, 4.) + .3; up = np.minimum(edge / wide, 1); q = lev + bank * (up * .35 + .65 * up * up * (3 - 2 * up)) + .9 * np.maximum(edge - wide, 0) + .05; lev = lev + v(s.lift); bed = np.where(d < w / 2, lev - deep, q)
        y = z.copy(); y[on] = np.where(d < w / 2, np.minimum(bed, z[on]), np.minimum(soft_min(z[on], q, .12), z[on])); wet = np.zeros((n, m), bool); wet[on] = (edge < wide * .6) & (y[on] < lev - .01); wet &= ~still
        y = np.where(still, z, y); L = np.zeros((n, m), 'f4'); L[on] = lev; water[wet] = L[wet]; Q = np.zeros((n, m), 'f4'); Q[on] = v(s.q); flow[wet] = Q[wet]; return y, water, flow, np.where(on, far, 1e9)


def feet(z, h, w, e, steep, still):
    """the flat ground beside rivers, and the slopes that run out onto it in a hollow curve (soil washed down)"""
    d = e * w; over = np.maximum(d - w, 0); on = (e < 2.5) & ~still; f = h + .008 * np.minimum(d, w); top = f + .1 * over + over ** 2 / (18 + over) * .9 * steep + 100. * soft_step((e - 1.7) / .8) ** 2
    return np.where(on & (e < 1), f, np.where(on, np.maximum(soft_min(z, top, .5), f), z)), np.where(on, 1 - soft_step((e - .85) / .5), 0)


def soft_min(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)


def layers(z, X, Z, dx, bands, thick, tilt, seed):
    """Hard and soft layers in the rock: hard ones stand out as ledges, soft ones lie back as benches. Only where the slope is steep enough to lay them bare"""
    n, m = z.shape; s = ndimage.gaussian_filter(z, 3 / dx); gz, gx = np.gradient(s, dx); g = np.hypot(gx, gz); k = bands * soft_step((g - .22) / .4)
    if k.max() < .02: return z, np.zeros(z.shape)
    a, b = gf.noise(X[0], Z[0], n, m, dx, 900., seed + 31, 2), gf.noise(X[0], Z[0], n, m, dx, 140., seed + 32, 3); h = z + tilt * 45. * a + .25 * thick * b; u = h / thick; u = u + .35 * np.sin(6.2832 * u * .382 + 1.3) / 2.4; i = np.floor(u); r = u - i     # layers of uneven thickness
    hard = .35 + .3 * ((i * .618034) % 1.); e = np.where(r < 1 - hard, r * .45 / (1 - hard), .45 + .55 * soft_step((r - (1 - hard)) / hard)); ledge = (e - r) * thick * .8
    return z + k * ledge, k * (r > 1 - hard)


def uneven(X, Z, n, m, dx, seed, slope, floor):
    """what the laser sees on natural ground between the big forms: hummocks of fallen trees, tussocks, stones. Metres"""
    return ((.13 * gf.noise(X[0], Z[0], n, m, dx, 9., seed + 41, 2) + .05 * gf.noise(X[0], Z[0], n, m, dx, 2.6, seed + 42, 1)) * (.35 + 1.3 * np.minimum(slope, .8)) * (1 - .6 * floor)).astype('f4')

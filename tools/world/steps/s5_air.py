"""Water in the air (part of s5_water): how the wind carries it, where it falls. Any grid of n x 2n cells on the globe.

    X     water above 1 m2 if the ground lay at the height of the sea (mm)
    phi X what is really there: the ground stands in the way of the lowest and dampest air. phi = exp(-height / damp_height)
    The wind comes in three layers (500, 1500, 3500 m). Each can climb a few times its own height, so low hills hold what blows at the ground and only high ranges hold the rest. Downhill nothing is held.

A month is long against the 9 days a drop stays up, so every month is in balance: what the wind brings in + what evaporates = what the wind takes out + rain.
It rains in three ways:
1. By itself. The damper the air, the faster, exponential in water / water the column could hold (Bretherton 2004). Over the sea gently and early, more where winds meet and where it is warmer
   than all around, less where winds part and the air sinks. Over land the ground is hot and the clouds begin high up, so the air must be much damper, but then it pours.
2. Storms wring out a share of the water every day, none from dry air, and more where the wind climbs toward a mountain range, less where it comes down behind it.
3. Slopes: air that is pushed up has to drop what no longer fits (Smith 2004 without the waves), also when only gusts push it, from all sides.
Warm sea under cold air makes clouds tower, also over the coast beside it; cold sea under warm air makes fog and no rain. Both change the first two ways.
Storms also mix the water to and fro. A swing of pressure blows the harder the less the turning Earth bends the wind, so the mixing is largest between 30 and 45 degrees, not where the storms are deepest."""
import numpy as np
from math import erf
from numba import njit, prange
from scipy.ndimage import gaussian_filter1d, distance_transform_edt
from world import *

RAD, TURN, G, RD = 6.371e6, 7.292e-5, 9.81, 287.0
DAYS = np.array([31, 28.25, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31], 'f4')


def vapour(t): return 6.112 * np.exp(17.62 * t / (243.12 + t))                                        # hPa, air full of water at t C


def full(t, h):
    """mm of water that the whole column above ground of heat t (C) and height h (m) can hold. In great cold the air above is warmer than the ground."""
    return vapour(t) * np.exp(-h / 8000) * (2.02 + .022 * np.maximum(-t - 4, 0) ** 1.5)


def shrink(a, n):
    k = a.shape[-2] // n; return a if k == 1 else np.asarray(a, 'f4').reshape(a.shape[:-2] + (n, k, 2 * n, k)).mean((-3, -1))


def grow(a, n):
    """Smooth, onto a finer grid."""
    from scipy.ndimage import map_coordinates
    k = n // a.shape[-2]; a = np.asarray(a, 'f4')
    if k == 1: return a
    Y, X = np.meshgrid(np.clip((np.arange(n) + .5) / k - .5, 0, a.shape[-2] - 1), (np.arange(2 * n) + .5) / k - .5 + 2, indexing='ij')
    return np.stack([map_coordinates(np.pad(b, ((0, 0), (2, 2)), mode='wrap'), [Y, X], order=1) for b in a.reshape(-1, *a.shape[-2:])]).reshape(a.shape[:-2] + (n, 2 * n))


@njit(parallel=True, fastmath=True, cache=True)
def _uplift(pass_, pe, ps, u, v, gust, phi, dxf, dx, area, dy):
    """Share of a cell's water that slopes lift out of it, 1/s: mean of the wind against the slope, with gusts from all sides, times what doesn't fit over the pass."""
    M, H_, W_ = u.shape; up = np.zeros(u.shape, np.float32)
    for row in prange(H_):
        j = np.int64(row)
        for m in range(M):
            for i in range(W_):
                for side in range(4):
                    if side == 0: jj = j; i2 = i + 1 if i < W_ - 1 else 0; p = pe[j, i]; wide = dy; q = .5 * (u[m, j, i] + u[m, jj, i2])
                    elif side == 1: jj = j; i2 = i - 1 if i > 0 else W_ - 1; p = pe[j, i2]; wide = dy; q = -.5 * (u[m, j, i] + u[m, jj, i2])
                    elif side == 2:
                        if j == 0: continue
                        jj = j - 1; i2 = i; p = ps[jj, i]; wide = dxf[j]; q = .5 * (v[m, j, i] + v[m, jj, i2])
                    else:
                        if j == H_ - 1: continue
                        jj = j + 1; i2 = i; p = ps[j, i]; wide = dxf[j + 1]; q = -.5 * (v[m, j, i] + v[m, jj, i2])
                    if p < pass_[j, i]:
                        g = .5 * (gust[m, j, i] + gust[m, jj, i2]); z = q / g
                        up[m, j, i] += max(g * (.39894228 * np.exp(-.5 * z * z) + z * .5 * (1 + erf(z * .70710678))), 0.) * wide * (pass_[j, i] - p) / area[j] / phi[j, i]
    return up


@njit(parallel=True, fastmath=True, cache=True)
def _carry(X, cap, phi, ea, eb, em, sa, sb, sm, K, e0, e1, a, r0, storm, dry, fit, damper, up, lift_damp, dxf, dx, area, dy, sweeps, good):
    """Sweeps in four directions until nothing changes. What leaves a cell enters the next one: no drop gets lost on the way.
    Returns the rain from slopes, mm a second."""
    M, H_, W_ = X.shape; S = np.zeros(X.shape, np.float32); count = np.zeros(M); wd = 1 - lift_damp
    for m in prange(M):
        for it in range(sweeps):
            big = 0.; all_ = 1e-9
            js = range(H_) if it % 2 == 0 else range(H_ - 1, -1, -1); back = (it // 2) % 2 == 1
            for j in js:
                A = area[j]; kx = .5 * dy / dx[j]
                for ii in range(W_):
                    i = W_ - 1 - ii if back else ii
                    ie = i + 1 if i < W_ - 1 else 0; iw = i - 1 if i > 0 else W_ - 1; f = phi[j, i]; k0 = K[m, j, i]
                    k = (k0 + K[m, j, ie]) * kx * em[j, i]; o = ea[m, j, i] * dy + k; s = (eb[m, j, i] * dy + k) * X[m, j, ie]
                    k = (k0 + K[m, j, iw]) * kx * em[j, iw]; o += eb[m, j, iw] * dy + k; s += (ea[m, j, iw] * dy + k) * X[m, j, iw]
                    if j > 0: k = .5 * (k0 + K[m, j - 1, i]) * dxf[j] / dy * sm[j - 1, i]; o += sb[m, j - 1, i] * dxf[j] + k; s += (sa[m, j - 1, i] * dxf[j] + k) * X[m, j - 1, i]
                    if j < H_ - 1: k = .5 * (k0 + K[m, j + 1, i]) * dxf[j + 1] / dy * sm[j, i]; o += sa[m, j, i] * dxf[j + 1] + k; s += (sb[m, j, i] * dxf[j + 1] + k) * X[m, j + 1, i]
                    o = o / A / f + e1[m, j, i]; s = s / A + e0[m, j, i]; c = cap[m, j, i]; x = X[m, j, i] * f; old = x; h = up[m, j, i]; dr = damper[m, j, i] - lift_damp; l = 0.
                    for _ in range(2):
                        z = np.exp(min(a[m, j, i] * (x / c - r0[m, j, i]), 30.)) / 86400; y = (x / c + dr) / wd; q = (x / c - dry) / (fit - dry); st = storm[m, j, i] * min(max(q, 0.), 1.)
                        l = h * min(max(y, 0.), 1.2); dl = l + (h * x / c / wd if 0 < y < 1.2 else 0.) + st + (storm[m, j, i] * x / c / (fit - dry) if 0 < q < 1 else 0.)
                        x = max(x - ((o + z + st + l) * x - s) / (o + z * (1 + a[m, j, i] * x / c) + dl), .2 * x)
                    X[m, j, i] = x / f; S[m, j, i] = l * x; big += abs(x - old) * A; all_ += x * A
            if big < good * all_: break
        count[m] = it + 1
    return S, count


class Air:
    def __init__(s, w, n, knobs):
        s.n, s.k, s.days = n, knobs, DAYS; s.lat = np.radians(lats(n)); s.dy = np.pi * RAD / n; s.dx = np.pi * RAD / n * np.cos(s.lat)
        s.dxf = np.pi * RAD / n * np.abs(np.cos(np.pi / 2 - np.arange(n + 1) * np.pi / n)); s.area = s.dx * s.dy; s.f = (2 * TURN * np.sin(s.lat))[:, None]
        h = np.maximum(w.get('height'), 0) * (w.get('land') > 0); s.h = shrink(h, n); s.L = shrink(w.get('land') > 0, n); s.phi, s.pe, s.ps = s.passes(h); s.hx, s.hy = s.slope(s.smooth(s.h, 200))

    def passes(s, h):
        """phi in the cells, over their east sides, over their south sides. The height of a pass: the highest ground between two middles, row by row, then the mean of the rows."""
        k = H // s.n; n = s.n; low = s.k['damp_height']; phi = shrink(np.exp(-h / low), n); low = s.k['pass_height']; s.pass_ = shrink(np.exp(-h / low), n)
        e = np.exp(-np.roll(h, -(k // 2), 1).reshape(n, k, 2 * n, k).max(3) / low).mean(1) if k > 1 else np.exp(-np.maximum(h, np.roll(h, -1, 1)) / low)
        d = np.concatenate([h[max(k // 2, 1):], np.repeat(h[-1:], max(k // 2, 1), 0)])
        o = np.exp(-d.reshape(n, k, 2 * n, k).max(1) / low).mean(2) if k > 1 else np.exp(-np.maximum(h, d) / low)
        return phi, np.minimum(e, 1), np.minimum(o, 1)

    def walls(s, u, v):
        """What gets over the passes: from each cell to the east, from there to the west, to and fro; the same to the south, to the north, to and fro. u, v: the three layers that carry water (3, 12, n, 2n).
        To and fro only that gets across which lies higher than the pass."""
        k = s.k; he, hs = (-k['pass_height'] * np.log(np.maximum(b, 1e-6)) for b in (s.pe, s.ps)); h = -k['pass_height'] * np.log(np.maximum(s.pass_, 1e-6)); F = s.phi
        up1 = lambda b: np.concatenate([b[..., 1:, :], b[..., -1:, :]], -2); f4 = lambda b: np.asarray(b, 'f4'); out = []
        for b, hp, nb in ((u, he, lambda q: np.roll(q, -1, -1)), (-v, hs, up1)):
            there = back = 0.
            for l, z_ in enumerate((500., 1500., 3500.)): m = .5 * (b[l] + nb(b[l])); there = there + m * np.exp(-np.maximum(hp - h, 0) / (k['climbs'] * z_)); back = back + m * np.exp(-np.maximum(hp - nb(h), 0) / (k['climbs'] * z_))
            out += [f4(np.maximum(there, 0) * F), f4(np.maximum(-back, 0) * nb(F)), f4(np.exp(-hp / k['damp_height']))]
        return out

    def smooth(s, a, km):
        c = np.maximum(np.cos(s.lat), .02)[:, None]; d = km * 1e3 / 2.355
        g = gaussian_filter1d(a * c, d / s.dy, axis=-2, mode='nearest') / gaussian_filter1d(np.broadcast_to(c, a.shape[-2:]).copy(), d / s.dy, axis=0, mode='nearest')
        F = np.fft.rfft(g, axis=-1); k = np.arange(F.shape[-1]) / (RAD * c); return np.fft.irfft(F * np.exp(-.5 * (k * d) ** 2), 2 * s.n, axis=-1)

    def slope(s, a):
        b = np.pad(a, [(0, 0)] * (a.ndim - 2) + [(1, 1), (0, 0)], mode='edge'); return (np.roll(a, -1, -1) - np.roll(a, 1, -1)) / (2 * s.dx[:, None]), (b[..., :-2, :] - b[..., 2:, :]) / (2 * s.dy)

    def above(s, air, wide):
        """Heat the free air would have at the sea's height: it knows nothing of a small cold sea below it."""
        a = s.k['aloft']; return np.maximum((1 - a) * air + a * wide, wide - s.k['cold_skin'])

    def carry(s, X, air, u, v, storms, warm, e0, e1, high, layers, sweeps=300, good=1e-4):
        """X of the year before (or a guess), heat of the air at the sea's height (C), wind that carries (u, v: all of it; layers: its three parts; high: what blows at 3000 m), storms (hPa), warm: sea less air (C, 0 on land), evaporation e0 - e1 * water (mm a second).
        Gives back X, rain by month, the share of it that slopes made, dampness 0 to 1, number of sweeps."""
        k = s.k; c = lambda a: np.broadcast_to(np.asarray(a, 'f4'), (len(s.days), s.n, 2 * s.n)).copy()
        wide = s.smooth(air, k['wide']); t = s.above(air, wide); cap = c(full(t - .006 * s.h, s.h)); st = np.minimum(storms, 9); gust = k['gust0'] + k['gust1'] * storms
        cos = np.cos(s.lat)[:, None]; x, _ = s.slope(u); _, y = s.slope(v * cos); meet = np.tanh(-s.smooth(x + y / cos, 300) / 4e-6)           # -1 the winds part and the air sinks, 1 they meet and it rises
        K = c((k['mix0'] + k['mix1'] * storms / np.maximum(np.abs(np.sin(s.lat)), .5)[:, None]) * 1e5)   # the same swing of pressure blows harder nearer the equator, where the earth turns the wind less
        near = np.maximum(s.smooth(1 - s.L, 250), .25); tower = k['tower'] * s.smooth(np.clip(warm, -3, 8), 250) / near / 5; climbs = np.clip((u * s.hx + v * s.hy) * 86.4, -4, 4)              # km a day
        a, b = high[:, 0], high[:, 1]; z = np.hypot(a, b) + 2; against = np.maximum((a / z) * s.hx + (b / z + np.clip(s.lat / np.radians(20), -1, 1)[:, None]) * s.hy, 0) * 700   # m per km that the land rises against the wind of the storms
        wrung = k['storm_rain'] * np.maximum(storms - .8, 0) / 4 * np.exp(tower) * (np.where(climbs > 0, 1 + k['climb'] * climbs, np.exp(k['climb'] * np.minimum(climbs, 0))) + k['storm_climb'] * against) / 86400
        L = s.L; steep = c(k['sea_steep'] * (1 - L) + k['land_steep'] * L)                                                               # rain by itself: exp(steep (dampness - r0)) of the water a day
        r0 = c((k['sea_steep'] * k['sea_damp'] * (1 - L) + k['land_steep'] * k['land_damp'] * L - tower - (k['meet'] * meet + k['warmer'] * np.clip(air - wide, -5, 5) / 5) * (1 - s.L) - s.L * k['beside'] * s.smooth(np.clip(air - wide, -5, 5) / 5 * (1 - s.L), 300)) / steep)
        fl = [np.asarray(a, 'f4') for a in (s.phi, s.pass_, s.pe, s.ps)]; u, v = c(u), c(v)
        up = _uplift(fl[1], fl[2], fl[3], u, v, c(gust), fl[0], s.dxf, s.dx, s.area, s.dy)
        up = np.maximum(s.smooth(up, k['front']), 0).astype('f4')                                     # the air begins to rise before it reaches the slope
        over = s.walls(layers[:, :, 0], layers[:, :, 1])
        X = c(X); S, count = _carry(X, cap, fl[0], *over, K, c(e0), c(e1), steep, r0, c(wrung), k['storm_dry'], k['storm_damp'], c(k['lift_storm'] * st), k['lift'] * up, k['lift_damp'], s.dxf, s.dx, s.area, s.dy, sweeps, good)
        x = X * s.phi; r = x / cap; d = s.days[:, None, None]; rise = S * 86400 * d
        rain = x * (np.exp(np.minimum(steep * (r - r0), 30)) + wrung * 86400 * np.clip((r - k['storm_dry']) / (k['storm_damp'] - k['storm_dry']), 0, 1)) * d + rise
        return X, s.spill(rain), rise, r, count

    def spill(s, rain, most=1600.):
        """No month on the Earth brings more than about 1600 mm to 80 km of land or sea: where so much falls, the air piles up and it pours far in front of the mountain too. What is over three quarters of that goes more and more to the country around."""
        c = np.cos(s.lat)[:, None]; rest = most / 4
        for _ in range(8):
            over = np.maximum(rain - most + rest, 0); over = over - rest * (1 - np.exp(-over / rest))
            if over.max() < 1: break
            far = s.smooth(over, 200); rain = rain - over + far * ((over * c).sum((1, 2)) / np.maximum((far * c).sum((1, 2)), 1e-9))[:, None, None]     # no drop gets lost
        return rain

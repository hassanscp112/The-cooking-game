"""Tides, for step 3: the pull of moon and sun on the real shape of the sea. Makes the layer tide (m between low and high water at spring tide).

Way: Laplace's tidal equations, a thin sheet of water on the turning globe, stepped through 26 days for the two strongest half-day tides (moon M2, sun S2) and the two strongest day tides
(K1, O1) together on 0.35 degrees; then the moon's half-day tide once more on the fine grid (0.18 degrees), so that bays and narrow seas can swing it up. Friction at the bottom grows with the
square of the flow; over rough deep ground the tide also loses strength to waves inside the sea (after Jayne and St. Laurent 2001). Water's own weight is taken in as a tenth (after Accad and Pekeris).
East to west the step is implicit, so the narrow cells near the poles do no harm."""
import numpy as np
from numba import njit, prange

G, R, OMEGA = 9.81, 6.371e6, 7.292e-5
#          degrees an hour, pull in m, how much the solid Earth gives way, times a day
WAVES = {'M2': (28.984104, .242334, .693, 2), 'S2': (30., .112841, .693, 2), 'K1': (15.041069, .141565, .736, 1), 'O1': (13.943036, .100514, .695, 1)}
BOTTOM = .003                  # -       friction at the bottom
INSIDE = 1.0                   # -       strength of the loss to waves inside the sea
OWN = .1                       # -       the water's own pull and the bending of the sea floor under it
SHALLOW = 8.                   # m       no cell counts as shallower


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def along(E, U, V, Hu, wet, ring, f, rough, dx, dt, c1, s1, c2, s2, p1, p2, cl, sl, c2l, s2l, keep):
    """Flow to the east and the heights it makes, all of a row at once (implicit). c1..: the pull at this time, as factors of cos and sin of the longitude and of twice the longitude."""
    n, m = E.shape
    for j in prange(n):
        a = np.empty(m, np.float32); b = np.empty(m, np.float32); d = np.empty(m, np.float32); q = np.empty(m, np.float32); us = np.empty(m, np.float32)
        r = np.float32(dt / dx[j]); g = np.float32(G * (1 - OWN)); cc1, ss1, cc2, ss2 = np.float32(c1 * p1[j]), np.float32(s1 * p1[j]), np.float32(c2 * p2[j]), np.float32(s2 * p2[j])
        last = 0
        for i in range(m):                                        # flow without the new height
            e = i + 1 if i + 1 < m else 0; h = Hu[j, i]
            if h <= 0: us[i] = 0.; q[i] = 0.; continue
            v = .25 * (V[j, i] + V[j, e] + (V[j - 1, i] + V[j - 1, e] if j else 0.)); u = U[j, i]
            k = np.float32(1.) / (np.float32(1.) + dt * (rough[j, i] + BOTTOM * np.sqrt(u * u + v * v) / h))
            pull = (cc1 * (cl[e] - cl[i]) - ss1 * (sl[e] - sl[i]) + cc2 * (c2l[e] - c2l[i]) - ss2 * (s2l[e] - s2l[i]))
            us[i] = k * (u + dt * f[j] * v + G * r * pull); q[i] = k * g * r                  # U = us - q (E[e] - E[i])
        # heights: E' = E - r (Hu U)[i] + r (Hu U)[i-1]
        start = -1
        for i in range(m):
            if not wet[j, i]: start = i; break
        if start < 0:                                                # a row of water all round: two passes of the ring (Sherman and Morrison)
            lo = np.empty(m, np.float32); hi = np.empty(m, np.float32); di = np.empty(m, np.float32); z = np.empty(m, np.float32); y = np.empty(m, np.float32); w = np.empty(m, np.float32)
            for i in range(m):
                b_ = i - 1 if i else m - 1; hi[i] = -r * Hu[j, i] * q[i]; lo[i] = -r * Hu[j, b_] * q[b_]; di[i] = 1. - hi[i] - lo[i]; d[i] = E[j, i] - r * (Hu[j, i] * us[i] - Hu[j, b_] * us[b_]); z[i] = 0.
            ga = -di[0]; al, be = hi[m - 1], lo[0]; di[0] -= ga; di[m - 1] -= al * be / ga; z[0] = ga; z[m - 1] = al
            c = di[0]; y[0] = d[0] / c; z[0] = z[0] / c
            for i in range(1, m): w[i] = hi[i - 1] / c; c = di[i] - lo[i] * w[i]; y[i] = (d[i] - lo[i] * y[i - 1]) / c; z[i] = (z[i] - lo[i] * z[i - 1]) / c
            for i in range(m - 2, -1, -1): y[i] -= w[i + 1] * y[i + 1]; z[i] -= w[i + 1] * z[i + 1]
            fa = (y[0] + be * y[m - 1] / ga) / (1. + z[0] + be * z[m - 1] / ga)
            for i in range(m): E[j, i] = y[i] - fa * z[i]
        else:                                                        # start behind land: a simple chain
            cp = np.float32(0.); dp = np.float32(0.)
            for o in range(1, m + 1):
                i = (start + o) % m; b_ = i - 1 if i else m - 1
                if not wet[j, i]: a[i] = 0.; d[i] = 0.; cp = np.float32(0.); dp = np.float32(0.); continue
                hi_ = -r * Hu[j, i] * q[i]; lo_ = -r * Hu[j, b_] * q[b_]; c = 1. - hi_ - lo_ - lo_ * cp
                cp = hi_ / c; dp = (E[j, i] - r * (Hu[j, i] * us[i] - Hu[j, b_] * us[b_]) - lo_ * dp) / c; a[i] = cp; d[i] = dp
            x = np.float32(0.)
            for o in range(m - 1, -1, -1):
                i = (start + o) % m; x = d[i] - a[i] * x if wet[j, i] else np.float32(0.); E[j, i] = x
        for i in range(m):
            e = i + 1 if i + 1 < m else 0; U[j, i] = us[i] - q[i] * (E[j, e] - E[j, i])


@njit(parallel=True, fastmath=True, error_model='numpy', cache=True)
def across(E, U, V, Hv, wet, fv, roughv, dx, dxv, dy, dt, c1, s1, c2, s2, p1, p2, cl, sl, c2l, s2l):
    """Flow to the north, then the heights it makes."""
    n, m = E.shape; g = np.float32(G * (1 - OWN)); r = np.float32(dt / dy)
    for j in prange(n - 1):
        a1, b1, a2, b2 = np.float32(c1 * (p1[j + 1] - p1[j])), np.float32(s1 * (p1[j + 1] - p1[j])), np.float32(c2 * (p2[j + 1] - p2[j])), np.float32(s2 * (p2[j + 1] - p2[j]))
        for i in range(m):
            h = Hv[j, i]
            if h <= 0: V[j, i] = 0.; continue
            b = i - 1 if i else m - 1; u = np.float32(.25) * (U[j, i] + U[j, b] + U[j + 1, i] + U[j + 1, b]); v = V[j, i]
            pull = a1 * cl[i] - b1 * sl[i] + a2 * c2l[i] - b2 * s2l[i]
            V[j, i] = (v - dt * fv[j] * u - g * r * (E[j + 1, i] - E[j, i]) + G * r * pull) / (np.float32(1.) + dt * (roughv[j, i] + BOTTOM * np.sqrt(u * u + v * v) / h))
    for j in prange(n):
        kn = np.float32(dxv[j] / dx[j] * r); ks = np.float32(dxv[j - 1] / dx[j] * r) if j else np.float32(0.)
        for i in range(m):
            if wet[j, i]: E[j, i] += (ks * Hv[j - 1, i] * V[j - 1, i] if j else np.float32(0.)) - kn * Hv[j, i] * V[j, i]


@njit(parallel=True, fastmath=True, cache=True)
def listen(E, A, B, c, s):
    for j in prange(E.shape[0]):
        for k in range(len(c)):
            for i in range(E.shape[1]): A[k, j, i] += E[j, i] * c[k]; B[k, j, i] += E[j, i] * s[k]


class Sheet:
    def __init__(self, depth, rough, n):
        """depth: m, 0 on land, rows from the south. rough: m, unevenness of the sea floor."""
        m = 2 * n; f4 = np.float32; self.n, self.m = n, m; self.wet = depth > 0; D = np.where(self.wet, np.maximum(depth, SHALLOW), 0); p = np.pi / n; phi = (np.arange(n) + .5) * p - np.pi / 2; pv = phi + p / 2
        self.Hu = np.where(self.wet & np.roll(self.wet, -1, 1), np.minimum(D, np.roll(D, -1, 1)) * .5 + .25 * (D + np.roll(D, -1, 1)), 0).astype(f4); N = np.zeros_like(D); N[:-1] = D[1:]; self.Hv = np.where(self.wet & (N > 0), np.minimum(D, N) * .5 + .25 * (D + N), 0).astype(f4)
        self.dx, self.dxv, self.dy = R * np.cos(phi) * p, np.maximum(R * np.cos(pv) * p, 0), R * p; self.f, self.fv = (2 * OMEGA * np.sin(phi)).astype(f4), (2 * OMEGA * np.sin(pv)).astype(f4)
        buoy = 5.24e-3 * np.exp(-D / 1300.); k = np.where(D > 500, INSIDE * .5 * 2 * np.pi / 1e4 * rough ** 2 * buoy / np.maximum(D, 1), 0)          # 1/s
        self.ru, self.rv = (.5 * (k + np.roll(k, -1, 1))).astype(f4), k.astype(f4)
        lam = (np.arange(m) + .5) * p - np.pi; self.cl, self.sl, self.c2, self.s2 = (x.astype(f4) for x in (np.cos(lam), np.sin(lam), np.cos(2 * lam), np.sin(2 * lam)))
        self.p1, self.p2 = np.sin(2 * phi).astype(f4), (np.cos(phi) ** 2).astype(f4); self.E, self.U, self.V = (np.zeros((n, m), f4) for _ in range(3)); self.time = 0.; self.dt = f4(.62 * self.dy / np.sqrt(G * D.max()))

    def run(self, hours, waves, hear=0, ramp=0):
        """Steps through time. The last `hear` hours are taken apart into their waves -> {wave: height (complex)}."""
        N = int(hours * 3600 / self.dt); first = N - int(hear * 3600 / self.dt); k = len(waves); A, B = np.zeros((k, self.n, self.m), 'f4'), np.zeros((k, self.n, self.m), 'f4'); M = np.zeros((2 * k, 2 * k))
        w = [np.radians(WAVES[x][0]) / 3600 for x in waves]; every = max(1, int(600 / self.dt))
        for q in range(N):
            self.time += float(self.dt); t = self.time; c = [0., 0.]; s = [0., 0.]; r = min(1., t / (ramp * 3600)) if ramp else 1.
            for x, o in zip(waves, w): _, a, g, d = WAVES[x]; c[d - 1] += r * a * g * np.cos(o * t); s[d - 1] += r * a * g * np.sin(o * t)
            force = (c[0], s[0], c[1], s[1], self.p1, self.p2, self.cl, self.sl, self.c2, self.s2)
            along(self.E, self.U, self.V, self.Hu, self.wet, None, self.f, self.ru, self.dx, self.dt, *force, None); across(self.E, self.U, self.V, self.Hv, self.wet, self.fv, self.rv, self.dx, self.dxv, self.dy, self.dt, *force)
            if q >= first and q % every == 0:
                cs = np.array([np.cos(o * t) for o in w]), np.array([np.sin(o * t) for o in w]); listen(self.E, A, B, cs[0].astype('f4'), cs[1].astype('f4')); v = np.concatenate(cs); M += np.outer(v, v)
        if not hear: return {}
        x = np.tensordot(np.linalg.inv(M), np.concatenate([A, B]).astype('f8'), 1); return {y: x[i] - 1j * x[k + i] for i, y in enumerate(waves)}


def floor(height, land, n):
    """Depth and unevenness on n rows from the south; narrow land bridges stay shut when more than half of a cell is land."""
    from scipy.ndimage import uniform_filter
    h = np.asarray(height, 'f8')[::-1]; sea = (land == 0)[::-1]; z = np.where(sea, np.maximum(-h, 1), 0); k = h.shape[0] // n; box = lambda a: a.reshape(n, k, 2 * n, k).mean((1, 3))
    q = np.where(sea, -h, 0); mean = uniform_filter(q, (3, 5), mode=('nearest', 'wrap')); var = uniform_filter(q * q, (3, 5), mode=('nearest', 'wrap')) - mean ** 2; rough = np.sqrt(np.maximum(var, 0)) * .5
    share = box(sea * 1.); return np.where(share >= .5, box(z) / np.maximum(share, .01), 0), np.sqrt(box(rough ** 2))


def grow(a, k=2): return np.repeat(np.repeat(a, k, 0), k, 1)


def tides(height, land, fine=True, tell=None):
    """-> range at spring tide on grid f (rows from the north), {wave: amplitude} on the same grid."""
    n = height.shape[0] // 2; S = Sheet(*floor(height, land, n), n); four = list(WAVES); a = S.run(26 * 24, four, hear=15 * 24, ramp=48)
    from scipy.ndimage import distance_transform_edt
    def fill(x, wet): i = distance_transform_edt(~np.pad(wet, ((0, 0), (64, 64)), mode='wrap'), return_distances=False, return_indices=True); return np.pad(x, ((0, 0), (64, 64)), mode='wrap')[tuple(i)][:, 64:-64]
    amp = {k: fill(np.abs(v), S.wet) for k, v in a.items()}
    if fine:
        c = Sheet(*floor(height, land, n), n); c.run(7 * 24, ['M2'], ramp=36); F = Sheet(*floor(height, land, 2 * n), 2 * n); F.time = c.time; F.E, F.U, F.V = (grow(x) for x in (fill(c.E, c.wet), c.U, c.V)); F.E *= F.wet; F.U *= F.Hu > 0; F.V *= F.Hv > 0
        p = 360 / WAVES['M2'][0]; c1 = c.run(p, ['M2'], hear=p); m = np.abs(F.run(5 * p, ['M2'], hear=p)['M2']); m0 = fill(np.abs(c1['M2']), c.wet); gain = np.clip(m / np.maximum(grow(m0), .02), .3, 4); wet = F.wet
        out = {'M2': m * np.clip(grow(amp['M2']) / np.maximum(grow(m0), .02), .5, 1.2), 'S2': grow(amp['S2']) * gain, 'K1': grow(amp['K1']), 'O1': grow(amp['O1'])}; out = {k: fill(v, wet) for k, v in out.items()}
    else: out = {k: grow(v) for k, v in amp.items()}
    return 2 * np.hypot(out['M2'] + out['S2'], out['K1'] + out['O1'])[::-1], {k: v[::-1] for k, v in out.items()}

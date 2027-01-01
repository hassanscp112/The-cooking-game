"""Helper of s2_mountains: lengths, distances and grains on the map, the same words for our flat worlds (square cells) and for the Earth (cells get narrow to the poles)."""
import numpy as np
from numba import njit, prange
from scipy.ndimage import distance_transform_edt, gaussian_filter1d, map_coordinates
from world import *


class Ground:
    def __init__(s, w):
        s.w, s.flat = w, w.flat; s.dy, s.dx = w.cell(); s.dx = np.maximum(s.dx, s.dy * .08); s.area = np.repeat(w.area()[:, None], W, 1); s._tree = None
        la, lo = np.meshgrid(np.radians(lats(H)), np.radians(lons(W)), indexing='ij'); s.ball = np.stack([np.cos(la) * np.cos(lo), np.cos(la) * np.sin(lo), np.sin(la)], -1).astype('f4')
        s.k = np.fft.rfftfreq(W) * 2 * np.pi

    def blur(s, a, km, mask=None):
        """Soft mean, km is the spread (sigma). mask: only these cells count."""
        if mask is not None: m = mask.astype('f4'); return s.blur(np.where(mask, a, 0), km) / np.maximum(s.blur(m, km), 1e-3)
        a = gaussian_filter1d(np.asarray(a, 'f4'), km / s.dy, axis=0, mode='nearest'); return np.fft.irfft(np.fft.rfft(a, axis=1) * np.exp(-.5 * (s.k[None] * (km / s.dx)[:, None]) ** 2), W, axis=1).astype('f4')

    def far(s, mask):
        """km to the nearest cell of mask, and its row and column."""
        if not mask.any(): return np.full((H, W), 1e5, 'f4'), np.zeros((H, W), int), np.zeros((H, W), int)
        if s.flat:
            p = W // 2; d, i = distance_transform_edt(~np.pad(mask, ((0, 0), (p, p)), mode='wrap'), return_indices=True); return (d[:, p:-p] * s.dy).astype('f4'), i[0][:, p:-p], (i[1][:, p:-p] - p) % W
        from scipy.spatial import cKDTree
        rim = mask & ~(np.roll(mask, 1, 1) & np.roll(mask, -1, 1) & np.pad(mask, ((1, 0), (0, 0)), mode='edge')[:-1] & np.pad(mask, ((0, 1), (0, 0)), mode='edge')[1:]); i = np.argwhere(rim); out = ~mask; d, k = cKDTree(s.ball[rim]).query(s.ball[out], workers=-1, eps=.02)
        r, c = np.meshgrid(np.arange(H), np.arange(W), indexing='ij'); r[out], c[out] = i[k].T; o = np.zeros((H, W), 'f4'); o[out] = 2 * np.arcsin(np.minimum(d / 2, 1)) * ROUND / 2 / np.pi; return o, r, c

    def slope(s, a):
        """Rise per km to the east and to the north."""
        return (np.roll(a, -1, 1) - np.roll(a, 1, 1)) / (2 * s.dx[:, None]), -np.gradient(a, axis=0) / s.dy

    def strike(s, a, km):
        """The way a belt runs (unit vector east, north) out of the slopes of the field a, looked at over km. Also how clearly it runs (0 to 1)."""
        e, n = s.slope(a); ee, nn, en = (s.blur(q, km) for q in (e * e, n * n, e * n)); t = .5 * np.arctan2(2 * en, ee - nn) + np.pi / 2; return np.cos(t).astype('f4'), np.sin(t).astype('f4'), np.sqrt((ee - nn) ** 2 + 4 * en ** 2) / np.maximum(ee + nn, 1e-9)

    def grain(s, e, n, seed, across, along):
        """Noise drawn out along the way (e, n): hills `across` km wide that run on for about `along` km. Spread 1."""
        r = np.random.default_rng(seed).normal(size=(H, W)).astype('f4'); a = s.blur(r, across * .22) - s.blur(r, across * .45); a = _draw(a, e, n, (s.dx / s.dy).astype('f4'), np.int32(along / s.dy * 1.5)); return s.even(a, 400)

    def even(s, a, km):
        """The same strength everywhere (spread 1)."""
        return a / np.sqrt(np.maximum(s.blur(a * a, km), 1e-12))

    def noise(s, seed, sizes, fall=.5):
        """Uneven ground out of hills of these sizes (km), each `fall` as strong as the one before. Spread about 1."""
        r = np.random.default_rng(seed); o = np.zeros((H, W), 'f4')
        for i, k in enumerate(sizes): a = s.blur(r.normal(size=(H, W)), k * .25) if k > 40 else r.normal(size=(H, W)).astype('f4'); a = s.even(a - a.mean(), 3000); o += a * fall ** i
        return o / np.sqrt(sum(fall ** (2 * i) for i in range(len(sizes))))


@njit(cache=True, parallel=True)
def _draw(a, e, n, ratio, steps):
    """Means of a along lines that follow (e, n) for `steps` cells to both sides; the lines turn with the field."""
    h, w = a.shape; o = np.empty_like(a)
    for y in prange(h):
        for x in range(w):
            v = a[y, x]; k = 1.
            for way in (1., -1.):
                py, px = float(y), float(x); de, dn = e[y, x] * way, n[y, x] * way
                for t in range(steps):
                    iy = int(py + .5); ix = int(np.floor(px + .5)) % w; ce, cn = e[iy, ix], n[iy, ix]
                    if ce * de + cn * dn < 0: ce, cn = -ce, -cn
                    de, dn = ce, cn; py -= dn; px += de / ratio[iy]
                    if py < 0 or py > h - 1: break
                    y0 = int(py); fy = py - y0; x0 = int(np.floor(px)); fx = px - x0; x0 %= w; x1 = (x0 + 1) % w; y1 = min(y0 + 1, h - 1); g = np.exp(-2. * (t / steps) ** 2)
                    v += g * ((a[y0, x0] * (1 - fx) + a[y0, x1] * fx) * (1 - fy) + (a[y1, x0] * (1 - fx) + a[y1, x1] * fx) * fy); k += g
            o[y, x] = v / k
    return o


def steps(x, a, b):
    """0 below a, 1 above b, soft between."""
    x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)

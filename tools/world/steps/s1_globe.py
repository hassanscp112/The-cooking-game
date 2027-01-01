"""The globe under step 1: cells of equal size (HEALPix, ring order), their neighbours, distances, parts, and the way to and from the map.
Equal cells because on a grid of degrees plates would grow fat at the equator and thin at the poles."""
import os
import numpy as np
from numba import njit, prange
from scipy.spatial import cKDTree

KM = 6371.0
CACHE = os.path.expanduser('~/.cache/worlds')


@njit(cache=True, inline='always')
def pix(x, y, z, n):
    """Number of the cell a direction lies in."""
    za = abs(z); tt = np.arctan2(y, x) / (np.pi / 2)
    if tt < 0: tt += 4.0
    if tt >= 4.0: tt -= 4.0
    if za <= 2 / 3:
        a = n * (.5 + tt); b = n * z * .75; jp = int(np.floor(a - b)); jm = int(np.floor(a + b)); ir = n + 1 + jp - jm; k = 1 - (ir & 1)
        ip = ((jp + jm - n + k + 1) // 2) % (4 * n)
        return 2 * n * (n - 1) + (ir - 1) * 4 * n + ip
    tp = tt - np.floor(tt); t = n * np.sqrt(3 * (1 - za)); jp = int(tp * t); jm = int((1 - tp) * t); ir = jp + jm + 1; ip = int(tt * ir) % (4 * ir)
    return 2 * ir * (ir - 1) + ip if z > 0 else 12 * n * n - 2 * ir * (ir + 1) + ip


@njit(cache=True, parallel=True)
def centres(n):
    N = 12 * n * n; out = np.empty((N, 3)); cap = 2 * n * (n - 1)
    for p in prange(N):
        if p < cap:
            i = int((1 + np.sqrt(1 + 2 * p)) / 2); j = p - 2 * i * (i - 1)
            while j < 0: i -= 1; j = p - 2 * i * (i - 1)
            while j >= 4 * i: i += 1; j = p - 2 * i * (i - 1)
            z = 1 - i * i / (3. * n * n); f = (j + .5) * np.pi / (2 * i)
        elif p < N - cap:
            q = p - cap; i = q // (4 * n) + n; j = q % (4 * n); z = (2 * n - i) * 2 / (3. * n)
            s = .5 if (i + n) % 2 == 0 else 0.
            f = (j + s) * np.pi / (2 * n)
        else:
            q = N - p - 1; i = int((1 + np.sqrt(1 + 2 * q)) / 2); j = q - 2 * i * (i - 1)
            while j < 0: i -= 1; j = q - 2 * i * (i - 1)
            while j >= 4 * i: i += 1; j = q - 2 * i * (i - 1)
            z = -1 + i * i / (3. * n * n); f = (4 * i - j - .5) * np.pi / (2 * i)
        r = np.sqrt(max(0., 1 - z * z)); out[p, 0] = r * np.cos(f); out[p, 1] = r * np.sin(f); out[p, 2] = z
    return out


@njit(cache=True, parallel=True)
def pixels(v, n):
    o = np.empty(len(v), np.int64)
    for i in prange(len(v)): o[i] = pix(v[i, 0], v[i, 1], v[i, 2], n)
    return o


class Globe:
    """n cells along one of the 12 sides: 12 n n cells in all. n = 256: 25 km a cell, 128: 51 km."""
    kept = {}

    def __new__(cls, n):
        if n not in cls.kept: cls.kept[n] = object.__new__(cls); cls.kept[n]._make(n)
        return cls.kept[n]

    def _make(self, n):
        self.n, self.N = n, 12 * n * n; self.x = centres(n); self.cell = (4 * np.pi / self.N) ** .5 * KM; self.area = self.cell ** 2
        p = f'{CACHE}/globe{n}.npy'
        if os.path.exists(p): self.near = np.load(p)
        else:
            self.near = cKDTree(self.x).query(self.x, 9, workers=-1)[1][:, 1:].astype('i4'); os.makedirs(CACHE, exist_ok=True); np.save(p, self.near)
        self.lat = np.degrees(np.arcsin(self.x[:, 2])); self.lon = np.degrees(np.arctan2(self.x[:, 1], self.x[:, 0]))

    def from_map(self, a):
        h, w = a.shape[-2:]
        return a[..., np.clip(((90 - self.lat) / 180 * h).astype(int), 0, h - 1), ((self.lon + 180) / 360 * w).astype(int) % w]

    def to_map(self, a, h=1024):
        return np.asarray(a)[pixels(directions(h).reshape(-1, 3), self.n)].reshape(h, 2 * h)

    def distance(self, mask, limit=np.inf):
        """km from every cell to the nearest cell of the mask."""
        if not mask.any(): return np.full(self.N, 2e4)
        d = cKDTree(self.x[mask]).query(self.x, distance_upper_bound=2 * np.sin(min(limit / KM, np.pi) / 2) if np.isfinite(limit) else np.inf, workers=-1)[0]
        return np.where(np.isfinite(d), 2 * KM * np.arcsin(np.clip(d / 2, 0, 1)), limit)

    def parts(self, mask):
        """Joined parts of a mask: number of the part for every cell (-1 outside), sizes in km2, greatest first."""
        from scipy.sparse import coo_matrix
        from scipy.sparse.csgraph import connected_components
        i = np.repeat(np.arange(self.N), 8); j = self.near.ravel(); k = mask[i] & mask[j]
        lab = connected_components(coo_matrix((np.ones(k.sum(), 'i1'), (i[k], j[k])), (self.N, self.N)), directed=False)[1]
        lab = np.where(mask, lab, -1); u, c = np.unique(lab[mask], return_counts=True); o = np.argsort(-c, kind='stable')
        new = np.full(lab.max() + 2, -1); new[u[o]] = np.arange(len(u)); return np.where(mask, new[lab], -1), c[o] * self.area


def directions(h):
    la = np.radians(90 - (np.arange(h) + .5) * 180 / h)[:, None]; lo = np.radians((np.arange(2 * h) + .5) * 180 / h - 180)[None]
    return np.stack([np.cos(la) * np.cos(lo), np.cos(la) * np.sin(lo), np.broadcast_to(np.sin(la), (h, 2 * h))], -1)

"""Cloth that really falls: a net of threads over a body, worked out once on the computer that builds the figures.
A garment is a grid of points (rows x columns). It is let go above the body, falls, folds and comes to rest; what is under it is a
block of distances (`Under`), and every finished garment is added to that block, so the next one lies on top of it.
Centimetres and seconds, Y up."""
import numpy as np
from numba import njit
from scipy import ndimage
from scipy.spatial import cKDTree


class Under:
    """how far every spot is from the body and all the clothes that are on already"""
    def __init__(self, f, lo, hi, cell=1.):
        self.lo, self.cell = np.asarray(lo, float), float(cell)
        n = np.ceil((np.asarray(hi, float) - self.lo) / cell).astype(int) + 1
        g = np.stack(np.meshgrid(*[self.lo[i] + np.arange(n[i]) * cell for i in range(3)], indexing='ij'), -1)
        self.d = np.empty(n, np.float32)
        for i in range(0, n[0], 16):
            self.d[i:i + 16] = f(g[i:i + 16])

    def solid(self, f):
        n = self.d.shape
        g = np.stack(np.meshgrid(*[self.lo[i] + np.arange(n[i]) * self.cell for i in range(3)], indexing='ij'), -1)
        for i in range(0, n[0], 16):
            self.d[i:i + 16] = np.minimum(self.d[i:i + 16], f(g[i:i + 16]))

    def cloth(self, P, closed=False, thick=.6):
        """a garment that is finished"""
        Q = thicker(P, closed, self.cell * .7)
        i = np.floor((Q - self.lo) / self.cell + .5).astype(int)
        ok = ((i >= 0) & (i < self.d.shape)).all(1)
        i, Q = i[ok], Q[ok]
        m = np.ones(self.d.shape, bool)
        m[i[:, 0], i[:, 1], i[:, 2]] = False
        near = ndimage.binary_dilation(~m, iterations=4)
        k = np.argwhere(near)
        r, _ = cKDTree(Q).query(k * self.cell + self.lo, workers=-1)
        v = self.d[near]
        self.d[near] = np.minimum(v, r - thick)

    def at(self, p):
        return ndimage.map_coordinates(self.d, ((np.asarray(p, float) - self.lo) / self.cell).T, order=1, mode='nearest')


def thicker(P, closed, gap):
    """points close together all over a net"""
    if closed:
        P = np.concatenate([P, P[:, :1]], 1) if np.linalg.norm(P[:, 0] - P[:, -1], axis=1).max() > 1e-6 else P
    du = np.linalg.norm(np.diff(P, axis=1), axis=-1).max()
    dv = np.linalg.norm(np.diff(P, axis=0), axis=-1).max()
    a, b = max(1, int(np.ceil(dv / gap))), max(1, int(np.ceil(du / gap)))
    nv, nu = P.shape[:2]
    y, x = np.meshgrid(np.linspace(0, nv - 1, (nv - 1) * a + 1), np.linspace(0, nu - 1, (nu - 1) * b + 1), indexing='ij')
    return np.stack([ndimage.map_coordinates(P[..., k], [y, x], order=1) for k in range(3)], -1).reshape(-1, 3)


@njit(cache=True, fastmath=True)
def _look(d, lo, cell, x, y, z):
    a, b, c = (x - lo[0]) / cell, (y - lo[1]) / cell, (z - lo[2]) / cell
    n0, n1, n2 = d.shape
    if a < 0 or b < 0 or c < 0 or a >= n0 - 1 or b >= n1 - 1 or c >= n2 - 1:
        return 9., 0., 0., 0.
    i, j, k = int(a), int(b), int(c)
    u, v, w = a - i, b - j, c - k
    p000, p100, p010, p110 = d[i, j, k], d[i + 1, j, k], d[i, j + 1, k], d[i + 1, j + 1, k]
    p001, p101, p011, p111 = d[i, j, k + 1], d[i + 1, j, k + 1], d[i, j + 1, k + 1], d[i + 1, j + 1, k + 1]
    x00, x10, x01, x11 = p000 + (p100 - p000) * u, p010 + (p110 - p010) * u, p001 + (p101 - p001) * u, p011 + (p111 - p011) * u
    y0, y1 = x00 + (x10 - x00) * v, x01 + (x11 - x01) * v
    gx = ((p100 - p000) * (1 - v) + (p110 - p010) * v) * (1 - w) + ((p101 - p001) * (1 - v) + (p111 - p011) * v) * w
    gy = (x10 - x00) * (1 - w) + (x11 - x01) * w
    gz = y1 - y0
    return y0 + (y1 - y0) * w, gx, gy, gz


@njit(cache=True, fastmath=True)
def _pull(X, a0, a1, b0, b1, rest, soft, only, W):
    """one thread between two points. only: 0 both ways, 1 it only pushes apart"""
    dx, dy, dz = X[b0, b1, 0] - X[a0, a1, 0], X[b0, b1, 1] - X[a0, a1, 1], X[b0, b1, 2] - X[a0, a1, 2]
    l = (dx * dx + dy * dy + dz * dz) ** .5
    if l < 1e-6 or (only == 1 and l > rest):
        return
    wa, wb = W[a0, a1], W[b0, b1]
    s = wa + wb
    if s <= 0:
        return
    k = (l - rest) / l / (s + soft)
    X[a0, a1, 0] += wa * k * dx
    X[a0, a1, 1] += wa * k * dy
    X[a0, a1, 2] += wa * k * dz
    X[b0, b1, 0] -= wb * k * dx
    X[b0, b1, 1] -= wb * k * dy
    X[b0, b1, 2] -= wb * k * dz


@njit(cache=True, fastmath=True)
def _apart(X, W, r, skip, closed):
    """keeps folds from going through each other"""
    nv, nu = X.shape[:2]
    n = nv * nu
    size = 2 * n + 1
    head = -np.ones(size, np.int64)
    nxt = -np.ones(n, np.int64)
    for q in range(n):
        i, j = q // nu, q % nu
        a, b, c = int(np.floor(X[i, j, 0] / r)), int(np.floor(X[i, j, 1] / r)), int(np.floor(X[i, j, 2] / r))
        h = ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) % size
        nxt[q] = head[h]
        head[h] = q
    for q in range(n):
        i, j = q // nu, q % nu
        a, b, c = int(np.floor(X[i, j, 0] / r)), int(np.floor(X[i, j, 1] / r)), int(np.floor(X[i, j, 2] / r))
        for da in range(-1, 2):
            for db in range(-1, 2):
                for dc in range(-1, 2):
                    h = (((a + da) * 73856093) ^ ((b + db) * 19349663) ^ ((c + dc) * 83492791)) % size
                    o = head[h]
                    while o >= 0:
                        if o > q:
                            k, l = o // nu, o % nu
                            e = abs(l - j)
                            if closed:
                                e = min(e, nu - e)
                            if max(e, abs(k - i)) > skip:
                                dx, dy, dz = X[k, l, 0] - X[i, j, 0], X[k, l, 1] - X[i, j, 1], X[k, l, 2] - X[i, j, 2]
                                d2 = dx * dx + dy * dy + dz * dz
                                if 1e-9 < d2 < r * r:
                                    d = d2 ** .5
                                    s = W[i, j] + W[k, l]
                                    if s > 0:
                                        f = .5 * (d - r) / d / s
                                        X[i, j, 0] += W[i, j] * f * dx
                                        X[i, j, 1] += W[i, j] * f * dy
                                        X[i, j, 2] += W[i, j] * f * dz
                                        X[k, l, 0] -= W[k, l] * f * dx
                                        X[k, l, 1] -= W[k, l] * f * dy
                                        X[k, l, 2] -= W[k, l] * f * dz
                        o = nxt[o]


@njit(cache=True, fastmath=True)
def _fall(X, W, goal, hold, closed, ru, rv, d, lo, cell, thick, frames, sub, g, bend_u, bend_v, shear, damp, rub, r_self, wind):
    nv, nu = X.shape[:2]
    V = np.zeros_like(X)
    old = X.copy()
    dt = 1. / 60. / sub
    su, sv, ss = bend_u / dt / dt, bend_v / dt / dt, shear / dt / dt
    last = nu if closed else nu - 1
    for f in range(frames):
        ease = min(1., (f + 1) / 20.)
        calm = damp * (1. if f < frames * .7 else 6.)
        for s in range(sub):
            keep = np.exp(-calm * dt)
            for i in range(nv):
                for j in range(nu):
                    if W[i, j] <= 0:
                        old[i, j] = X[i, j]
                        continue
                    for k in range(3):
                        old[i, j, k] = X[i, j, k]
                        V[i, j, k] *= keep
                    V[i, j, 1] -= g * dt * ease
                    if f < frames * .4:
                        V[i, j, 0] += wind * np.sin(i * .31 + j * 1.7 + f * .11) * dt
                        V[i, j, 2] += wind * np.cos(i * .27 + j * 1.3 + f * .13) * dt
                    v = (V[i, j, 0] ** 2 + V[i, j, 1] ** 2 + V[i, j, 2] ** 2) ** .5
                    top = min(400., .8 * cell / dt)
                    m = 1. if v < top else top / v
                    for k in range(3):
                        X[i, j, k] += V[i, j, k] * m * dt
            # threads down, across, slanting; then what keeps it from creasing too sharply
            back = s % 2 == 1
            for i_ in range(nv):
                i = nv - 1 - i_ if back else i_
                for j_ in range(nu):
                    j = nu - 1 - j_ if back else j_
                    n = j + 1
                    if n >= nu:
                        n = n - nu if closed else -1
                    if i + 1 < nv:
                        _pull(X, i, j, i + 1, j, rv[i, j], 0., 0, W)
                        if n >= 0:
                            a, b = ru[i, j], rv[i, j]
                            dg = (.25 * (ru[i, j] + ru[i + 1, j]) ** 2 + .25 * (rv[i, j] + rv[i, n]) ** 2) ** .5
                            _pull(X, i, j, i + 1, n, dg, ss, 0, W)
                            _pull(X, i, n, i + 1, j, dg, ss, 0, W)
                    if n >= 0:
                        _pull(X, i, j, i, n, ru[i, j], 0., 0, W)
                        n2 = n + 1
                        if n2 >= nu:
                            n2 = n2 - nu if closed else -1
                        if n2 >= 0:
                            _pull(X, i, j, i, n2, ru[i, j] + ru[i, n], su, 1, W)
                    if i + 2 < nv:
                        _pull(X, i, j, i + 2, j, rv[i, j] + rv[i + 1, j], sv, 1, W)
            for i in range(nv):
                for j in range(nu):
                    h = hold[i, j]
                    if h > 0 and W[i, j] > 0:
                        e = 1. - (1. - h) ** (1. / sub)
                        for k in range(3):
                            X[i, j, k] += (goal[i, j, k] - X[i, j, k]) * e
            if r_self > 0 and s % 3 == 0:
                _apart(X, W, r_self, 2, closed)
            for i in range(nv):
                for j in range(nu):
                    if W[i, j] <= 0:
                        continue
                    a, gx, gy, gz = _look(d, lo, cell, X[i, j, 0], X[i, j, 1], X[i, j, 2])
                    if a < thick:
                        l = (gx * gx + gy * gy + gz * gz) ** .5
                        if l > 1e-6:
                            m = min(thick - a, 1.5 * cell) / l
                            X[i, j, 0] += gx * m
                            X[i, j, 1] += gy * m
                            X[i, j, 2] += gz * m
                            nx, ny, nz = gx / l, gy / l, gz / l
                            tx, ty, tz = X[i, j, 0] - old[i, j, 0], X[i, j, 1] - old[i, j, 1], X[i, j, 2] - old[i, j, 2]
                            q = tx * nx + ty * ny + tz * nz
                            X[i, j, 0] -= (tx - q * nx) * rub
                            X[i, j, 1] -= (ty - q * ny) * rub
                            X[i, j, 2] -= (tz - q * nz) * rub
            for i in range(nv):
                for j in range(nu):
                    for k in range(3):
                        V[i, j, k] = (X[i, j, k] - old[i, j, k]) / dt
    return X


def drape(P, under, closed=False, wide=None, long=None, pin=None, hold=None, goal=None, gap=1., frames=220, sub=12, bend=.0006, bend_v=None,
          shear=2e-6, damp=1.5, rub=.35, own=1.4, wind=60., g=981.):
    """P: where the cloth is let go (closed: without a doubled last column). wide, long: how much more cloth there is across and down
    than P shows (a number or one per point). pin: these points stay; hold: 0..1, how strongly a point is drawn to `goal`"""
    P = np.array(P, float)
    nv, nu = P.shape[:2]
    ru = np.linalg.norm(np.roll(P, -1, 1) - P, axis=-1) * (1. if wide is None else wide)
    rv = np.zeros((nv, nu))
    rv[:-1] = np.linalg.norm(np.diff(P, axis=0), axis=-1)
    rv = rv * (1. if long is None else long)
    W = np.ones((nv, nu))
    if pin is not None:
        W[pin] = 0
    H = np.zeros((nv, nu)) if hold is None else np.broadcast_to(np.asarray(hold, float), (nv, nu)).copy()
    G = P.copy() if goal is None else np.asarray(goal, float)
    return _fall(P, W, G, H, closed, ru, rv, under.d, under.lo, under.cell, float(gap), int(frames), int(sub), float(g), float(bend),
                 float(bend if bend_v is None else bend_v), float(shear), float(damp), float(rub), float(own), float(wind))


# ------------------------------------------------------------ few points that keep the folds
def choose(P, n, closed=False, keep=(), longest=None):
    """which columns of a net to keep, so that the folds stay: the cheapest way through all of them"""
    if closed:
        P = np.concatenate([P, P[:, :1]], 1)
    nu = P.shape[1]
    if n >= nu - 1:
        return np.arange(nu)
    far = min(nu - 1, int(longest or np.ceil((nu - 1) / n * 2.4)))
    cost = np.full((nu, far + 1), np.inf)
    for a in range(nu - 1):
        for l in range(1, min(far, nu - 1 - a) + 1):
            if l == 1:
                cost[a, 1] = 0
                continue
            q = P[:, a:a + l + 1]
            k = np.linspace(0, 1, l + 1)[1:-1, None]
            c = q[:, :1] * (1 - k) + q[:, -1:] * k
            cost[a, l] = ((q[:, 1:-1] - c) ** 2).sum()
    must = set(keep)
    best = np.full((n + 1, nu), np.inf)
    come = np.zeros((n + 1, nu), int)
    best[0, 0] = 0
    for k in range(1, n + 1):
        for b in range(1, nu):
            for l in range(1, min(far, b) + 1):
                a = b - l
                if best[k - 1, a] == np.inf or any(a < m < b for m in must):
                    continue
                v = best[k - 1, a] + cost[a, l] + .02 * l * l
                if v < best[k, b]:
                    best[k, b], come[k, b] = v, a
    out = [nu - 1]
    for k in range(n, 0, -1):
        out.append(come[k, out[-1]])
    return np.array(out[::-1])


def feel(P, closed):
    """normals and folds of a net: fold > 0 where it stands out, < 0 where it goes in"""
    if closed:
        Q = np.concatenate([P[:, -3:], P, P[:, :3]], 1)
    else:
        Q = np.concatenate([P[:, :1]] * 3 + [P] + [P[:, -1:]] * 3, 1)
    du = Q[:, 4:-2] - Q[:, 2:-4]
    dv = np.gradient(P, axis=0)
    n = np.cross(du, dv)
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    R = np.concatenate([Q[:1]] * 3 + [Q] + [Q[-1:]] * 3, 0)
    m = sum(R[3 + a:R.shape[0] - 3 + a, 3 + b:R.shape[1] - 3 + b] for a, b in ((-3, 0), (3, 0), (0, -3), (0, 3), (-2, -2), (2, 2), (-2, 2), (2, -2))) / 8
    return n, ((P - m) * n).sum(-1)

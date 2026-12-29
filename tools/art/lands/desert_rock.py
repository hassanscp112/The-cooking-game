"""Sandstone for the desert: walls and towers as real volumes. First a plan from above (which joints split the rock, how high each block stands), then what wind and
water did to it up the wall: beds that bulge, soft ones that are eaten out, flutes like run wax, rows of holes. Out of the volume come few triangles, fewer the
further away nobody can go, and for every corner how much sky it sees and at which of eight hours the sun reaches it, so that towers, arches and caves throw real shade."""
import numpy as np
from numba import njit, prange
from scipy import ndimage
from skimage import measure

from landkit import SUN_STEPS, noise, smax, sun_to, thin, unit

step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def axis(*knots):
    """places along an axis, fine here and coarse there: (from, cell), (to, cell), ..."""
    out = [knots[0][0]]
    for (a, ca), (b, cb) in zip(knots[:-1], knots[1:]):
        while out[-1] < b - 1e-6:
            out.append(min(out[-1] + ca + (cb - ca) * np.clip((out[-1] - a) / (b - a), 0, 1), b + .5 * cb))
    return np.array(out)


# ------------------------------------------------------------ the plan from above
class Plan:
    """a rock from above as a picture: how far every place is from its edge (negative inside) and how high the rock may grow there"""

    def __init__(self, lo, hi, cell=1.):
        self.lo, self.cell = np.asarray(lo, float), cell
        n = np.ceil((np.asarray(hi, float) - lo) / cell).astype(int) + 1
        x, z = np.meshgrid(lo[0] + np.arange(n[0]) * cell, lo[1] + np.arange(n[1]) * cell)
        self.p = np.stack([x, z], -1)
        self.m = np.zeros(x.shape, bool)
        self.high = np.zeros(x.shape)
        self.jump = np.zeros(x.shape)                          # beds never go on at the same height behind a joint: a joint and a bed never cross

    def add(self, points, high, ragged=9., long=70., seed=1, round_=0.):
        """a block with these corners. ragged: how far its edge wanders"""
        q = self.p + ragged * np.stack([noise(self.p, long, seed, 4, .55), noise(self.p, long, seed + 1, 4, .55)], -1)
        m = inside(q, np.asarray(points, float))
        if round_:
            d = _edt(m, self.cell) - round_
            m = d > 0
            m = ndimage.distance_transform_edt(~m) * self.cell < round_
        self.high = np.where(m, np.maximum(self.high, high), self.high)
        self.m |= m
        return self

    def split(self, turn, gap, wide, seed, deep=1e9, bend=5., some=1.):
        """a set of joints that run the same way, gap metres apart, wide: (from, to) metres. deep: how far they go in from the edge"""
        g = np.random.default_rng(seed)
        n = np.array([np.cos(turn), np.sin(turn)])
        q = self.p @ n + bend * noise(self.p, 110, seed + 7, 3)
        along = self.p @ np.array([-n[1], n[0]])
        d0 = _edt(self.m, self.cell)
        at = q.min() + g.uniform(.2, .8) * gap
        while at < q.max():
            w = g.uniform(*wide) ** 1.0 * (1 if g.random() > .25 else 1.8)
            if g.random() < some:
                a, b = np.sort(g.uniform(along.min(), along.max(), 2))
                if g.random() < .6:
                    a, b = along.min(), along.max()
                k = -np.sign(np.median(self.jump[self.m & (q > at)]) + g.normal(0, .1)) if (self.m & (q > at)).any() else 1
                self.jump += np.where(q > at, k * g.uniform(3.5, 9), 0)
                self.m &= ~((np.abs(q - at) < w / 2) & (along > a) & (along < b) & (d0 < deep * g.uniform(.4, 1.2)))
            at += gap * g.uniform(.55, 1.5)
        return self

    def cut(self, line, wide):
        """a way through, for people"""
        from landkit import line_far
        d, s, _ = line_far(self.p, line)
        w = np.interp(s, np.linspace(0, s.max(), len(wide)), wide) if np.ndim(wide) else wide
        self.m &= d > w / 2
        return self

    def done(self, soft=.8, least=0., broad=0., thin=0.):
        if thin:                                               # no fin narrower than twice this stays between two cuts
            self.m = _edt(~(_edt(self.m, self.cell) > thin), self.cell) < thin
        if least:                                              # blocks smaller than this (square metres) have long fallen
            name, n = ndimage.label(self.m)
            size = np.bincount(name.ravel()) * self.cell ** 2
            self.m &= size[name] >= least
        if broad:                                              # nor thin needles and blades: far off they read as figures
            name, n = ndimage.label(self.m)
            wide = ndimage.maximum(_edt(self.m, self.cell), name, np.arange(n + 1))
            self.m &= np.asarray(wide)[name] >= broad
        d = np.where(self.m, -_edt(self.m, self.cell) + .5 * self.cell, _edt(~self.m, self.cell) - .5 * self.cell)
        self.d = ndimage.gaussian_filter(d, soft / self.cell)
        far = ndimage.distance_transform_edt(~self.m, return_distances=False, return_indices=True)
        self.high = ndimage.gaussian_filter(self.high[far[0], far[1]], 5 / self.cell)
        self.jump = ndimage.gaussian_filter(self.jump, 1. / self.cell)
        from scipy.special import ndtr
        w = 4.
        self.nook = ndimage.gaussian_filter(self.m.astype(float), w / self.cell) - ndtr(-self.d / w)      # above 0 in a corner that goes in
        self.deep = ndimage.gaussian_filter(_swell(self.m, self.cell), 1.2 / self.cell)
        return self

    def at(self, xz, what=None, out=60.):
        t = self.d if what is None else what
        q = (xz - self.lo) / self.cell
        r = _flat(t, q[..., 0].ravel(), q[..., 1].ravel()).reshape(xz.shape[:-1])
        if what is None:                                       # outside the picture it just gets further
            e = np.maximum(np.maximum(-q, q - np.array([t.shape[1] - 1, t.shape[0] - 1])), 0)
            r = r + np.hypot(e[..., 0], e[..., 1]) * self.cell
        return r


def _edt(m, cell):
    return ndimage.distance_transform_edt(m) * cell


def _swell(m, cell):
    """how far in a place lies, but as a soap skin over the plan would swell: round in the middle of a block, never a ridge or a point"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.linalg import spsolve
    k = max(int(round(2.4 / cell)), 1)
    h, w = m.shape[0] // k, m.shape[1] // k
    c = m[:h * k, :w * k].reshape(h, k, w, k).mean((1, 3)) > .5
    c = np.pad(c, 1)
    name = -np.ones(c.shape, int)
    name[c] = np.arange(c.sum())
    i = name[c]
    rows, cols, val = [i], [i], [np.full(len(i), 4.)]
    for a, b in ((0, 1), (0, -1), (1, 1), (1, -1)):
        o = np.roll(name, b, a)[c]
        g = o >= 0
        rows.append(i[g]); cols.append(o[g]); val.append(np.full(g.sum(), -1.))
    u = np.zeros(c.shape)
    if len(i):
        u[c] = spsolve(coo_matrix((np.concatenate(val), (np.concatenate(rows), np.concatenate(cols)))).tocsc(), np.full(len(i), (cell * k) ** 2))
    u = np.sqrt(2 * np.maximum(u[1:-1, 1:-1], 0))
    y, x = np.mgrid[0:m.shape[0], 0:m.shape[1]]
    return ndimage.map_coordinates(u, [(y + .5) / k - .5, (x + .5) / k - .5], order=1, mode='nearest') * ndimage.uniform_filter(m.astype(float), 3)


@njit(cache=True, parallel=True)
def _flat(t, x, y):
    h, w = t.shape
    out = np.empty(len(x))
    for k in prange(len(x)):
        a, b = min(max(x[k], 0.), w - 1.001), min(max(y[k], 0.), h - 1.001)
        j, i = int(a), int(b)
        f, g = a - j, b - i
        out[k] = (t[i, j] * (1 - f) + t[i, j + 1] * f) * (1 - g) + (t[i + 1, j] * (1 - f) + t[i + 1, j + 1] * f) * g
    return out


@njit(cache=True, parallel=True)
def _in(p, l):
    out = np.zeros(len(p), np.bool_)
    for k in prange(len(p)):
        x, y = p[k, 0], p[k, 1]
        c = False
        j = len(l) - 1
        for i in range(len(l)):
            if (l[i, 1] > y) != (l[j, 1] > y) and x < (l[j, 0] - l[i, 0]) * (y - l[i, 1]) / (l[j, 1] - l[i, 1]) + l[i, 0]:
                c = not c
            j = i
        out[k] = c
    return out


def inside(p, corners):
    return _in(p.reshape(-1, 2), corners).reshape(p.shape[:-1])


# ------------------------------------------------------------ up the wall
class Beds:
    """the layers of the whole land, the same in every rock: for every height how far the rock stands out (in parts of its strength), how soft it is, and its colour"""
    TOP = 420.
    N = 4200

    def __init__(self, seed=5):
        g = np.random.default_rng(seed)
        y = np.arange(self.N) / self.N * self.TOP - 20
        self.out, self.soft, self.tone, self.edge = np.zeros(self.N), np.zeros(self.N), np.zeros((self.N, 3)), np.zeros(self.N)
        at, k = -20., 0
        while at < self.TOP:
            hard = k % 2 == 0
            t = (g.uniform(7, 15) if g.random() < .45 else g.uniform(16, 36)) if hard else g.uniform(1.0, 3.6)
            if at < 14:
                t = min(t, 7.5) if hard else t
            m = (y >= at) & (y < at + t)
            f = (y[m] - at) / t
            if hard:
                self.out[m] = np.sqrt(np.clip(1 - np.abs(2 * f - 1) ** 3.2, 0, 1)) * g.uniform(.55, 1.)
                self.edge[m] = 1 - f                           # 1 at the lower rim, where water hangs drips
                c = np.array([g.uniform(.86, 1.06), 0, 0])
                self.tone[m] = [c[0] * g.uniform(.98, 1.03), c[0] * g.uniform(.95, 1.04), c[0] * g.uniform(.93, 1.06)]
            else:
                self.soft[m] = np.sin(np.pi * np.clip(f, .02, .98)) ** .5 * g.uniform(.45, 1.)
                self.tone[m] = np.array([.80, .70, .70]) * g.uniform(.85, 1.15) if g.random() < .6 else np.array([1.12, 1.06, .98])
            for _ in range(int(t / 1.6)):                      # thin lines inside a bed
                a = at + g.random() * t
                q = np.exp(-((y - a) / g.uniform(.12, .5)) ** 2) * m
                self.tone *= 1 + (g.uniform(-.16, .11) * q)[:, None]
                self.out -= .10 * q * g.random()
            at += t
            k += 1
        self.y = y

    def get(self, what, y):
        return np.interp(y, self.y, what)

    def picture(self, dots=1024, top=320.):
        """the colours as a strip, lowest first: 0 to `top` metres"""
        y = (np.arange(dots) + .5) / dots * top
        return np.stack([np.interp(y, self.y, self.tone[:, i]) for i in range(3)] + [np.interp(y, self.y, self.soft)], -1)


BEDS = Beds()


def lie(xz):
    """how much the layers rise and sink over the land, in metres"""
    return 7 * noise(xz, 520, 71, 2) + .018 * xz[..., 0] + 1.6 * noise(xz, 90, 72, 2)


class Jebel:
    """a rock from its plan"""

    def __init__(self, plan, foot, seed, dome=55., strong=1., fine=4, wax=1., upright=.42):
        self.plan, self.foot, self.seed, self.dome, self.strong, self.fine, self.wax, self.upright = plan, foot, seed, dome, strong, fine, wax, upright

    def layer(self, p):
        """in which layer of the land a place lies, in metres"""
        return p[..., 1] - lie(p[..., [0, 2]]) - self.plan.at(p[..., [0, 2]], self.plan.jump)

    def __call__(self, p):
        xz, y = p[..., [0, 2]], p[..., 1]
        s, k = self.seed, self.strong
        d = self.plan.at(xz)
        o = np.full(d.shape, 9.)
        go = d < 14 * k                                        # nothing but air further out
        if not go.any():
            return d
        all_ = d
        p, xz, y, d = p[go], xz[go], y[go], d[go]
        high = self.plan.at(xz, self.plan.high)
        deep = self.plan.at(xz, self.plan.deep)
        q = 1 - np.clip(deep / self.dome, 0, 1)
        slim = np.clip(deep / (self.dome * .36), 0, 1)
        slim = slim * (2 - slim)
        top = high * slim * (self.upright + (1 - self.upright) * np.sqrt(1 - q * q)) + .05 * high * noise(xz, 1.1 * self.dome, s + 9, 3)      # wide blocks stand high, slim ones stay low, all are round on top
        f = smax(d + .045 * np.maximum(y - self.foot, 0), (y - top) * .62, .17 * self.dome)
        h = self.layer(p)
        t = np.clip(y / high, 0, 1)
        three = lambda sx, sy: np.stack([p[:, 0] * sx, p[:, 1] * sy, p[:, 2] * sx], 1)
        sheer = step(.10, .24, t) * step(.86, .62, t)          # the high dark wall between the ledges at its foot and the round tops
        big = noise(three(1, .07), 34 * k ** .5, s, 3, .5, kind='lump')      # gullies from top to bottom, round ribs between them
        f = f - 5.5 * k * (big - .15) * (.55 + .45 * sheer)
        f = f - 2.2 * k * noise(three(1, .55), 19, s + 3, 3, .5)
        here = step(-.15, .45, noise(np.stack([xz[:, 0], h * 2.2, xz[:, 1]], 1), 46, s + 4, 2))      # no bed shows all along the wall
        nook = self.plan.at(xz, self.plan.nook)
        calm = step(.13, .03, nook) * step(-.22, -.08, nook) * step(-.12, .12, big)      # a ledge ends before it comes to a gully or an inner corner: their shades never cross. Nor does it cut under a sharp spur, that leaves a thin lip in the air
        much = (.25 + .75 * here) * (1 - .55 * sheer) * (.25 + .75 * calm)
        wavy = h + .8 * noise(xz, 30, s + 6, 2)
        soft = BEDS.get(BEDS.soft, h + .9 * noise(three(1, .3), 9, s + 5, 2)) * np.maximum(here - .15, 0) / .85 * calm
        edge = BEDS.get(BEDS.edge, h)
        f = f - 1.7 * k * BEDS.get(BEDS.out, wavy) * much
        if self.fine >= 2:
            pipe = noise(three(1, .10), 5.6, s + 11, 2, .5, kind='lump')
            f = f - self.wax * 1.15 * (pipe - .1) * (.35 + .65 * np.maximum(sheer, edge ** 2 * here))
        f = f + 2.6 * k * soft * (.35 + .65 * step(.9, .3, t))
        if self.fine >= 3:
            drip = noise(three(1, .20), 1.9, s + 21, 2, .5, kind='lump')
            f = f - self.wax * .40 * (drip - .1) * (.3 + .7 * edge ** 3 * here)
            f = f - .35 * noise(p, 3.1, s + 31, 3)
        if self.fine >= 2:                                     # holes in rows, where the rock is a little softer
            row = step(.45, .70, noise(np.stack([p[:, 0] * .3, h, p[:, 2] * .3], 1), 13., s + 41, 2) * .5 + .5) * step(.1, .4, noise(xz, 60, s + 42, 2))
            hole = noise(p * [1, 1.4, 1], 5.2, s + 43, 1)
            f = f + 6. * np.clip(hole - .25, 0, 1) * row * self.wax
        o[go] = f
        return np.where(go, o, all_)


# ------------------------------------------------------------ the volume
class Volume:
    def __init__(self, f, ax, ay, az, closed=True):
        self.ax = [np.asarray(a, float) for a in (ax, ay, az)]
        v = np.empty([len(a) for a in self.ax], np.float32)
        ch = 12
        for i in range(0, len(ax), ch):
            v[i:i + ch] = f(np.stack(np.meshgrid(self.ax[0][i:i + ch], self.ax[1], self.ax[2], indexing='ij'), -1))
        name, n = ndimage.label(v < 0)                         # what hangs in the air has fallen down
        low = np.unique(name[:, :2, :])
        if n > len(low) - 1:
            keep = np.zeros(n + 1, bool)
            keep[low] = True
            v[~keep[name]] = .3 * self.gap(ax, az)
        self.v = v
        self.closed = closed
        self.lo = np.array([a[0] for a in self.ax])
        self.hi = np.array([a[-1] for a in self.ax])
        fine = [np.diff(a).min() * .5 for a in self.ax]        # to find a place's cell quickly
        self.look = [np.interp(np.arange(a[0], a[-1] + q, q), a, np.arange(len(a))) for a, q in zip(self.ax, fine)]
        self.fine = np.array(fine)

    @staticmethod
    def gap(*axes):
        return min(np.diff(a).min() for a in axes)

    def at(self, p):
        return _sample(self.v, *self.look, self.lo, 1 / self.fine, np.ascontiguousarray(p, float))

    def skin(self):
        v = self.v.copy() if self.closed else self.v
        if self.closed:
            for a in range(3):
                for e in ((0, -1) if a != 1 else (-1,)):
                    s = [slice(None)] * 3
                    s[a] = e
                    v[tuple(s)] = np.maximum(v[tuple(s)], .01)
        c, t, _, _ = measure.marching_cubes(v, 0.)
        p = np.stack([np.interp(c[:, i], np.arange(len(self.ax[i])), self.ax[i]) for i in range(3)], 1)
        t = t.astype(np.int64)
        e = self.fine.min() * 1.6
        n = unit(np.stack([self.at(p + np.eye(3)[i] * e) - self.at(p - np.eye(3)[i] * e) for i in range(3)], -1) + 1e-9)
        w = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        if (w * n[t].mean(1)).sum() < 0:
            t = t[:, ::-1]
        return p, n, t

    def bake(self, p, n, tops=None, wide=4096., rays=40, reach=70., off=None):
        """how much sky each corner sees, and the sun at eight hours (0 to 1). tops: a table of everything's heights, for what lies outside this volume"""
        off = self.fine.min() * 2.5 if off is None else off
        g = np.arange(rays) + .5
        up = 1 - 2 * g / rays
        a = g * 2.399963
        d = np.stack([np.sqrt(1 - up * up) * np.cos(a), up, np.sqrt(1 - up * up) * np.sin(a)], 1)
        suns = np.stack([sun_to(w) for w in SUN_STEPS])
        tops = np.zeros((2, 2)) if tops is None else tops
        return _bake(self.v, *self.look, self.lo, self.hi, 1 / self.fine, p.astype(float), n.astype(float), d, suns, off, reach, tops.astype(np.float64), wide)


@njit(cache=True, fastmath=True)
def _one(v, lx, ly, lz, lo, inv, x, y, z):
    a, b, c = int((x - lo[0]) * inv[0]), int((y - lo[1]) * inv[1]), int((z - lo[2]) * inv[2])
    if a < 0 or b < 0 or c < 0 or a >= len(lx) or b >= len(ly) or c >= len(lz):
        return 9.
    # the place between two entries of the finder counts, too
    x, y, z = (x - lo[0]) * inv[0] - a, (y - lo[1]) * inv[1] - b, (z - lo[2]) * inv[2] - c
    fx = lx[a] + (lx[min(a + 1, len(lx) - 1)] - lx[a]) * x
    fy = ly[b] + (ly[min(b + 1, len(ly) - 1)] - ly[b]) * y
    fz = lz[c] + (lz[min(c + 1, len(lz) - 1)] - lz[c]) * z
    i, j, k = min(int(fx), v.shape[0] - 2), min(int(fy), v.shape[1] - 2), min(int(fz), v.shape[2] - 2)
    fx, fy, fz = fx - i, fy - j, fz - k
    return (((v[i, j, k] * (1 - fx) + v[i + 1, j, k] * fx) * (1 - fy) + (v[i, j + 1, k] * (1 - fx) + v[i + 1, j + 1, k] * fx) * fy) * (1 - fz)
            + ((v[i, j, k + 1] * (1 - fx) + v[i + 1, j, k + 1] * fx) * (1 - fy) + (v[i, j + 1, k + 1] * (1 - fx) + v[i + 1, j + 1, k + 1] * fx) * fy) * fz)


@njit(cache=True, parallel=True, fastmath=True)
def _sample(v, lx, ly, lz, lo, inv, p):
    out = np.empty(len(p))
    for i in prange(len(p)):
        out[i] = _one(v, lx, ly, lz, lo, inv, p[i, 0], p[i, 1], p[i, 2])
    return out


@njit(cache=True, fastmath=True)
def _free(v, lx, ly, lz, lo, hi, inv, x, y, z, dx, dy, dz, start, reach, soft, tops, wide):
    """0: something stands in the way, 1: free. soft: how blurred the rim of a shade is"""
    t = start
    best = 1.
    n = tops.shape[0]
    while t < reach:
        a, b, c = x + dx * t, y + dy * t, z + dz * t
        if b > hi[1] or b < lo[1] or a < lo[0] or a > hi[0] or c < lo[2] or c > hi[2]:
            break
        f = _one(v, lx, ly, lz, lo, inv, a, b, c)
        if f < -.02:
            return 0.
        best = min(best, .35 + f / t * soft)
        t += max(f * .55, start * .6)
    if n > 2 and dy > 0:
        t = max(t, 6.)
        while t < 2600.:
            a, b, c = x + dx * t, y + dy * t, z + dz * t
            if b > 460.:
                break
            fx, fz = (a / wide + .5) * (n - 1), (c / wide + .5) * (n - 1)
            if fx < 0 or fz < 0 or fx >= n - 1 or fz >= n - 1:
                break
            i, j = int(fz), int(fx)
            if (a < lo[0] or a > hi[0] or c < lo[2] or c > hi[2]) and tops[i, j] > b:
                return 0.
            t += 5. + t * .02
    return max(min(best, 1.), 0.)


@njit(cache=True, parallel=True, fastmath=True)
def _bake(v, lx, ly, lz, lo, hi, inv, p, n, dirs, suns, off, reach, tops, wide):
    none = np.zeros((2, 2))
    sky, sun = np.empty(len(p)), np.empty((len(p), len(suns)))
    for i in prange(len(p)):
        x, y, z = p[i, 0] + n[i, 0] * off, p[i, 1] + n[i, 1] * off, p[i, 2] + n[i, 2] * off
        s = w = 0.
        for k in range(len(dirs)):
            c = dirs[k, 0] * n[i, 0] + dirs[k, 1] * n[i, 1] + dirs[k, 2] * n[i, 2]
            if c > .05:
                w += c
                s += c * _free(v, lx, ly, lz, lo, hi, inv, x, y, z, dirs[k, 0], dirs[k, 1], dirs[k, 2], off, reach, 3., none, wide)
        sky[i] = s / max(w, 1e-6)
        for k in range(len(suns)):
            sun[i, k] = 0. if suns[k] @ n[i] < -.25 else _free(v, lx, ly, lz, lo, hi, inv, x, y, z, suns[k, 0], suns[k, 1], suns[k, 2], off, 500., 14., tops, wide)
    return sky, sun


# ------------------------------------------------------------ few triangles, and fewer where nobody comes near
def lighter(p, t, may, least=.03, colour=None):
    """may: how many metres each corner may be off. Goes from fine to coarse; what must stay finer is held"""
    c = np.zeros((len(p), 1), np.float32) if colour is None else colour
    off, most = least, float(may.max())
    t = t.astype(np.uint32)
    first = True
    while True:
        hold = None if first else (may < off).astype(np.uint8)
        t = thin.thinner(p, np.zeros((len(p), 2)), c, t, off, hold, crumbs=True)
        first = False
        if off >= most:
            break
        off = min(off * 1.7, most)
        t, p, may, c = thin.used(t, p, may, c)
    return thin.used(t, p)


def seen_from(p, t, lo, hi):
    """only the triangles that face at least one corner of the box somebody may stand in"""
    c = np.array([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])], float)
    m = p[t].mean(1)
    w = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    w = unit(w)
    return t[np.max([((q - m) * w).sum(1) / np.linalg.norm(q - m, axis=1) for q in c], axis=0) > -.03]


def tops_of(meshes, wide, n):
    """a table of the highest thing over every place"""
    out = np.full((n, n), -1e9)
    for p, t in meshes:
        q = np.stack([(p[:, 0] / wide + .5) * (n - 1), (p[:, 2] / wide + .5) * (n - 1), p[:, 1]], 1)
        _high(q, np.asarray(t, np.int64), out)
    return out


@njit(cache=True)
def _high(q, t, out):
    n = out.shape[0]
    for k in range(len(t)):
        a, b, c = q[t[k, 0]], q[t[k, 1]], q[t[k, 2]]
        area = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
        for e in (a, b, c):
            i, j = int(round(e[1])), int(round(e[0]))
            if 0 <= i < n and 0 <= j < n:
                out[i, j] = max(out[i, j], e[2])
        if abs(area) < 1e-9:
            continue
        x0, x1 = max(int(np.ceil(min(a[0], b[0], c[0]))), 0), min(int(max(a[0], b[0], c[0])), n - 1)
        y0, y1 = max(int(np.ceil(min(a[1], b[1], c[1]))), 0), min(int(max(a[1], b[1], c[1])), n - 1)
        for i in range(y0, y1 + 1):
            for j in range(x0, x1 + 1):
                u = ((b[0] - j) * (c[1] - i) - (b[1] - i) * (c[0] - j)) / area
                w = ((c[0] - j) * (a[1] - i) - (c[1] - i) * (a[0] - j)) / area
                r = 1 - u - w
                if u >= -1e-6 and w >= -1e-6 and r >= -1e-6:
                    out[i, j] = max(out[i, j], u * a[2] + w * b[2] + r * c[2])

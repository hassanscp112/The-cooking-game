"""A cave as a real volume. From above first: rooms and passages as blobs, each with its floor and its roof (tables, a point every quarter metre), then lumps, runnels
and columns in the round. Out of the volume come few triangles, and for each corner how much daylight finds its way there: from the sky through every hole and mouth,
from the sun at eight hours after it has jumped from wall to wall, and from the lamps. The same light goes into a coarse grid of the air, for all that stands in it."""
import numpy as np
from numba import njit, prange
from scipy import ndimage
from skimage import measure

from landkit import SUN_STEPS, curve, line_far, noise, smax, smin, step, sun_to, thin, unit


# ------------------------------------------------------------ from above
class Plan:
    """tables over a part of the land: [row = z, column = x]"""

    def __init__(self, lo, hi, cell=.25):
        self.lo, self.cell = np.asarray(lo, float), cell
        n = np.round((np.asarray(hi, float) - lo) / cell).astype(int) + 1
        self.hi = self.lo + (n - 1) * cell
        x, z = np.meshgrid(lo[0] + np.arange(n[0]) * cell, lo[1] + np.arange(n[1]) * cell)
        self.p = np.stack([x, z], -1)
        self.x, self.z = x, z
        self.inside = np.full(x.shape, -60.)                   # how far inside the cave a place lies (metres, below 0 it is rock)
        self.roof = np.full(x.shape, -60.)                     # how high over the floor the roof is
        self.rooms = {}

    def room(self, name, w, high, round_, flat=2.):
        """w: how far inside this room each place lies, high: how high it is in the middle, round_: over how many metres from the wall the roof still rises"""
        t = 1 - np.clip(w / round_, 0, 1)
        roof = np.where(w > 0, high * (1 - t ** flat) ** (1 / flat), w)
        self.rooms[name] = w
        self.inside = np.maximum(self.inside, w)
        self.roof = smax(self.roof, roof, .8)
        return w

    def egg(self, at, r, turn=0., ragged=1.6, seed=1, long=13.):
        """how far inside an egg with radii r"""
        c, s = np.cos(turn), np.sin(turn)
        d = self.p - np.asarray(at, float)
        a, b = d[..., 0] * c + d[..., 1] * s, -d[..., 0] * s + d[..., 1] * c
        q = np.sqrt((a / r[0]) ** 2 + (b / r[1]) ** 2) + 1e-6
        near = np.hypot(a, b) / q                             # how long the radius is in that direction
        return (1 - q) * near * .92 + ragged * noise(self.p, long, seed, 3)

    def pipe(self, line, half, ragged=.8, seed=2, long=9.):
        """how far inside a passage along a line, half: how wide it is to each side at evenly spaced places"""
        d, s, _ = line_far(self.p, line)
        long_ = np.linalg.norm(np.diff(line, axis=0), axis=1).sum()
        w = np.interp(s, np.linspace(0, long_, len(half)), half)
        return w - d + ragged * noise(self.p, long, seed, 3)

    def at(self, t, xz):
        q = np.atleast_2d((np.asarray(xz, float) - self.lo) / self.cell)
        r = ndimage.map_coordinates(t, [q[..., 1], q[..., 0]], order=1, mode='nearest')
        return r if np.ndim(xz) > 1 else float(r[0])


# ------------------------------------------------------------ the volume
class Volume:
    """F at the corners of cubes: below 0 is rock. order x, y, z"""

    def __init__(self, lo, hi, cell):
        self.lo, self.cell = np.asarray(lo, float), cell
        self.n = np.ceil((np.asarray(hi, float) - lo) / cell).astype(int) + 1
        self.ax = [self.lo[i] + np.arange(self.n[i]) * cell for i in range(3)]
        self.v = None

    def places(self, m):
        i = np.argwhere(m)
        return self.lo + i * self.cell

    def at(self, p):
        return _sample(self.v, self.lo, 1 / self.cell, np.ascontiguousarray(p, float))

    def skin(self):
        v, t, _, _ = measure.marching_cubes(self.v, 0., spacing=(self.cell,) * 3)
        v = v + self.lo
        t = t.astype(np.int64)
        return v, self.faces(v), self.turned(v, t)

    def faces(self, v, e=None):
        e = self.cell * .9 if e is None else e
        return unit(np.stack([self.at(v + np.eye(3)[i] * e) - self.at(v - np.eye(3)[i] * e) for i in range(3)], -1) + 1e-9)

    def turned(self, v, t):
        w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        return t[:, ::-1] if (w * self.faces(v[t].mean(1))).sum() < 0 else t


@njit(cache=True, fastmath=True, inline='always')
def _one(v, lo, inv, x, y, z):
    a, b, c = (x - lo[0]) * inv, (y - lo[1]) * inv, (z - lo[2]) * inv
    a = min(max(a, 0.), v.shape[0] - 1.001)
    b = min(max(b, 0.), v.shape[1] - 1.001)
    c = min(max(c, 0.), v.shape[2] - 1.001)
    i, j, k = int(a), int(b), int(c)
    f, g, h = a - i, b - j, c - k
    return (((v[i, j, k] * (1 - f) + v[i + 1, j, k] * f) * (1 - g) + (v[i, j + 1, k] * (1 - f) + v[i + 1, j + 1, k] * f) * g) * (1 - h)
            + ((v[i, j, k + 1] * (1 - f) + v[i + 1, j, k + 1] * f) * (1 - g) + (v[i, j + 1, k + 1] * (1 - f) + v[i + 1, j + 1, k + 1] * f) * g) * h)


@njit(cache=True, parallel=True, fastmath=True)
def _sample(v, lo, inv, p):
    out = np.empty(len(p))
    for i in prange(len(p)):
        out[i] = _one(v, lo, inv, p[i, 0], p[i, 1], p[i, 2])
    return out


# ------------------------------------------------------------ light
@njit(cache=True, fastmath=True)
def _go(v, lo, hi, inv, x, y, z, dx, dy, dz, t, most):
    """follows a ray: -1 it has left the volume (the sky, or open land), else how far it came until it met rock"""
    cell = 1 / inv
    while t < most:
        a, b, c = x + dx * t, y + dy * t, z + dz * t
        if a < lo[0] or b < lo[1] or c < lo[2] or a > hi[0] or b > hi[1] or c > hi[2]:
            return -1.
        f = _one(v, lo, inv, a, b, c)
        if f < 0:
            return t
        t += max(f * .7, cell * .5)
    return most


@njit(cache=True, parallel=True, fastmath=True)
def _look(v, lo, hi, inv, p, n, dirs, sided, off, bl, bn, bc):
    """for each place and each way: how much it counts there, and which box of the coarse grid it meets (-1 sky, -2 dark ground outside)"""
    m, k = len(p), len(dirs)
    hit = np.empty((m, k), np.int32)
    w = np.empty((m, k), np.float32)
    for i in prange(m):
        for j in range(k):
            dx, dy, dz = dirs[j]
            c = 1.
            if sided:
                c = dx * n[i, 0] + dy * n[i, 1] + dz * n[i, 2]
            if c <= .02:
                w[i, j] = 0
                hit[i, j] = -2
                continue
            w[i, j] = c
            x, y, z = p[i, 0] + n[i, 0] * off, p[i, 1] + n[i, 1] * off, p[i, 2] + n[i, 2] * off
            t = _go(v, lo, hi, inv, x, y, z, dx, dy, dz, 0., 200.)
            if t < 0:
                hit[i, j] = -1 if dy > -.05 else -2
            else:
                a, b, d = int((x + dx * t - bl[0]) / bc), int((y + dy * t - bl[1]) / bc), int((z + dz * t - bl[2]) / bc)
                if a < 0 or b < 0 or d < 0 or a >= bn[0] or b >= bn[1] or d >= bn[2]:
                    hit[i, j] = -2
                else:
                    hit[i, j] = (a * bn[1] + b) * bn[2] + d
    return hit, w


@njit(cache=True, parallel=True, fastmath=True)
def _straight(v, lo, hi, inv, p, n, ways, off, sided):
    """the sun itself at each hour, softened a little"""
    out = np.empty((len(p), len(ways)), np.float32)
    for i in prange(len(p)):
        x, y, z = p[i, 0] + n[i, 0] * off, p[i, 1] + n[i, 1] * off, p[i, 2] + n[i, 2] * off
        for k in range(len(ways)):
            c = ways[k, 0] * n[i, 0] + ways[k, 1] * n[i, 1] + ways[k, 2] * n[i, 2] if sided else 1.
            out[i, k] = 0. if c <= 0 else c * (_go(v, lo, hi, inv, x, y, z, ways[k, 0], ways[k, 1], ways[k, 2], 0., 260.) < 0)
    return out


@njit(cache=True, parallel=True, fastmath=True)
def _lamps(v, lo, hi, inv, p, n, lamps, off, sided):
    out = np.zeros(len(p), np.float32)
    for i in prange(len(p)):
        x, y, z = p[i, 0] + n[i, 0] * off, p[i, 1] + n[i, 1] * off, p[i, 2] + n[i, 2] * off
        for k in range(len(lamps)):
            dx, dy, dz = lamps[k, 0] - x, lamps[k, 1] - y, lamps[k, 2] - z
            d = np.sqrt(dx * dx + dy * dy + dz * dz) + 1e-6
            if d > 26:
                continue
            dx, dy, dz = dx / d, dy / d, dz / d
            c = (dx * n[i, 0] + dy * n[i, 1] + dz * n[i, 2]) * .85 + .15 if sided else .6
            if c <= 0:
                continue
            t = _go(v, lo, hi, inv, x, y, z, dx, dy, dz, 0., max(d - .35, .01))
            if t >= max(d - .35, .01) or t < 0:
                out[i] += lamps[k, 3] * c / (.35 + d * d) * max(1 - d / 26, 0.) ** 2
    return out


@njit(cache=True, parallel=True)
def _gather(hit, w, box, sky):
    """box: (boxes, channels) how bright the rock in each box is. sky: what a ray that gets out brings, for each channel"""
    m, k = hit.shape
    c = box.shape[1]
    out = np.zeros((m, c), np.float32)
    for i in prange(m):
        s = 0.
        for j in range(k):
            q = w[i, j]
            s += q
            h = hit[i, j]
            if q <= 0:
                continue
            if h >= 0:
                for a in range(c):
                    out[i, a] += q * box[h, a]
            elif h == -1:
                for a in range(c):
                    out[i, a] += q * sky[a]
        for a in range(c):
            out[i, a] /= max(s, 1e-6)
    return out


def ways(many):
    g = np.arange(many) + .5
    up = 1 - 2 * g / many
    a = g * 2.399963
    return np.stack([np.sqrt(1 - up * up) * np.cos(a), up, np.sqrt(1 - up * up) * np.sin(a)], 1)


class Light:
    """how much light each corner of a skin gets, in parts of what it would get under the open sky (0), from the sun at eight hours by way of other rock (1 to 8),
    and from the lamps (9). own: the sun itself, straight, at the eight hours"""

    def __init__(self, vol, v, n, lamps, pale=.62, rays=110, turns=5, box=1., ready=None):
        self.vol = vol
        lo, hi, inv = vol.lo, vol.lo + (vol.n - 1) * vol.cell, 1 / vol.cell
        self.args = (vol.v, lo, hi, inv)
        self.lamps = np.asarray(lamps, float).reshape(-1, 4)
        self.suns = np.stack([sun_to(w) for w in SUN_STEPS])
        self.bl, self.bc = lo.copy(), box
        self.bn = np.ceil((hi - lo) / box).astype(int) + 1
        off = vol.cell * .55
        d = ways(rays)
        hit, w = _look(*self.args, v, n, d, True, off, self.bl, self.bn, box)
        self.own = _straight(*self.args, v, n, self.suns, off, True)
        lamp = _lamps(*self.args, v, n, self.lamps, off, True)
        first = np.column_stack([np.zeros(len(v)), self.own, lamp]).astype(np.float32)
        self.sky = np.array([1.] + [0.] * 9, np.float32)
        q = np.clip(((v + n * .05 - self.bl) / box).astype(int), 0, self.bn - 1)
        key = (q[:, 0] * self.bn[1] + q[:, 1]) * self.bn[2] + q[:, 2]
        many = np.bincount(key, minlength=int(np.prod(self.bn))).astype(np.float32)
        self.box = np.zeros((len(many), 10), np.float32) if ready is None else ready.box      # ready: the light of the rock itself is worked out already
        got = np.zeros_like(first) if turns else _gather(hit, w, self.box, self.sky)
        for _ in range(turns):                                 # light jumps from wall to wall
            out = (first + got) * pale
            for a in range(10):
                self.box[:, a] = np.bincount(key, out[:, a], minlength=len(many)) / np.maximum(many, 1)
            got = _gather(hit, w, self.box, self.sky)
        self.got = got
        self.got[:, 9] += lamp

    def air(self, cell):
        """the same for places in the air, as a grid: (x, y, z, 10)"""
        lo, hi = self.args[1], self.args[2]
        n = np.ceil((hi - lo) / cell).astype(int) + 1
        ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
        p = np.stack(np.meshgrid(*ax, indexing='ij'), -1).reshape(-1, 3)
        free = self.vol.at(p) > .15
        out = np.zeros((len(p), 10), np.float32)
        none = np.zeros((free.sum(), 3))
        hit, w = _look(*self.args, p[free], none, ways(90), False, 0., self.bl, self.bn, self.bc)
        out[free] = _gather(hit, w, self.box, self.sky)
        out[free, 9] += _lamps(*self.args, p[free], none, self.lamps, 0., False)
        out = out.reshape(*n, 10)
        near = ndimage.distance_transform_edt(~free.reshape(n), return_distances=False, return_indices=True)      # in the rock: what the nearest air has
        self.grid = out[near[0], near[1], near[2]], cell
        return self.grid[0]

    def sky_at(self, p):
        """how much of the sky's light the air has at places"""
        q = ((p - self.args[1]) / self.grid[1]).T
        return ndimage.map_coordinates(self.grid[0][..., 0], q, order=1, mode='nearest')


def lighter(v, t, may, least=.02):
    """fewer triangles. may: how many metres each corner may be off, 0: it stays where it is"""
    off, most = least, float(may.max())
    t = t.astype(np.uint32)
    first = True
    while True:
        hold = (may <= 0 if first else may < off).astype(np.uint8)
        t = thin.thinner(v, np.zeros((len(v), 2)), np.zeros((len(v), 1), np.float32), t, off, hold, crumbs=True)
        first = False
        if off >= most:
            break
        off = min(off * 1.7, most)
        t, v, may = thin.used(t, v, may)
    return thin.used(t, v)


def flipped(vol, v, t, rounds=8):
    """long thin triangles that stand askew draw ink lines on a smooth wall: where two neighbours fit the rock better with their common edge turned, it gets turned"""
    t = np.asarray(t, np.int64).copy()
    way = lambda q: unit(np.cross(v[q[:, 1]] - v[q[:, 0]], v[q[:, 2]] - v[q[:, 0]]) + 1e-12)
    off = lambda q: 1 - (way(q) * vol.faces(v[q].mean(1), .5)).sum(1)
    big = lambda e: np.minimum(e[:, 0], e[:, 1]) * len(v) + np.maximum(e[:, 0], e[:, 1])
    for _ in range(rounds):
        n = len(t)
        e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
        tip, f, k = np.concatenate([t[:, 2], t[:, 0], t[:, 1]]), np.tile(np.arange(n), 3), big(e)
        o = np.argsort(k, kind='stable')
        k_ = k[o]
        s = np.nonzero(k_[1:] == k_[:-1])[0]
        s = s[(np.searchsorted(k_, k_[s], 'right') - np.searchsorted(k_, k_[s])) == 2]
        i, j = o[s], o[s + 1]
        a, b, c, d = e[i, 0], e[i, 1], tip[i], tip[j]
        new = np.column_stack([np.minimum(c, d) * len(v) + np.maximum(c, d)])[:, 0]
        now = off(t)
        one, two = np.column_stack([c, a, d]), np.column_stack([d, b, c])
        best = np.maximum(now[f[i]], now[f[j]]) - np.maximum(off(one), off(two))
        ok = np.nonzero((best > .02) & ~np.isin(new, k) & (c != d))[0]
        if not len(ok):
            break
        ok = ok[np.argsort(-best[ok])]
        used, made = np.zeros(n, bool), set()
        for q in ok:
            x, y = f[i[q]], f[j[q]]
            if used[x] or used[y] or new[q] in made:
                continue
            used[x] = used[y] = True
            made.add(new[q])
            t[x], t[y] = one[q], two[q]
    return t

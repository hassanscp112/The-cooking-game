"""How a tree of the great world grows: a skeleton that fills its crown, and real wood round it.
Places are metres, y is up, north is -z (the map's z grows to the south), (0, 0, 0) is where the trunk leaves the ground."""
import numpy as np
from numba import njit, prange
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates
from skimage.measure import marching_cubes
import fast_simplification

UP = np.array([0., 1., 0.])
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
step = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))


def waves(shape, size, seed, stretch=(1, 1, 1)):
    """soft noise that repeats, about -1 to 1. size: how many dots one wave is long"""
    g = np.random.default_rng(seed)
    f = np.fft.rfftn(g.normal(0, 1, shape))
    k = np.meshgrid(*([np.fft.fftfreq(n) for n in shape[:-1]] + [np.fft.rfftfreq(shape[-1])]), indexing='ij')
    q = sum((a * s) ** 2 for a, s in zip(k, stretch)) * size ** 2
    f *= q * np.exp(-q * 1.2)
    o = np.fft.irfftn(f, shape)
    return o / o.std() / 2


class Room:
    """noise in space: ask it at any place"""
    def __init__(self, seed, n=48):
        self.a = waves((n, n, n), 8, seed)
        self.n = n

    def __call__(self, p, size):
        return map_coordinates(self.a, (np.asarray(p) / size * 8).T % self.n, order=1, mode='grid-wrap')


def smooth_way(points, gap):
    """a soft line through a few points, a point every `gap` metres"""
    p = np.asarray(points, float)
    q = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(q) - 2):
        n = max(1, int(round(np.linalg.norm(q[i + 1] - q[i]) / gap)))
        t = np.arange(n)[:, None] / n
        a, b, c, d = q[i - 1:i + 3]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return np.vstack(out + [p[-1:]])


class Skeleton:
    def __init__(self):
        self.p, self.up = [], []                               # places, and the number of the one each grows from

    def line(self, points, parent=-1):
        ids = []
        for q in points:
            self.p.append(np.asarray(q, float))
            self.up.append(parent)
            parent = len(self.p) - 1
            ids.append(parent)
        return ids

    def fill(self, air, gap=.34, reach=3.2, near=.62, lift=.16, rounds=90, first=0, seed=1):
        """boughs grow towards the free air around them until all of it is taken. air: places that want leaves. first: nothing older than this may sprout"""
        g = np.random.default_rng(seed)
        air = air.copy()
        for r in range(rounds):
            p = np.array(self.p)
            d, i = cKDTree(p[first:]).query(air, distance_upper_bound=reach)
            ok = np.isfinite(d)
            if not ok.any():
                break
            i = i[ok] + first
            way = unit(air[ok] - p[i])
            pull = np.zeros_like(p)
            np.add.at(pull, i, way)
            new = np.unique(i)
            w = unit(pull[new])
            old = np.array([p[k] - p[self.up[k]] if self.up[k] >= 0 else UP for k in new])
            w = unit(w + .55 * unit(old) + UP * lift + g.normal(0, .10, w.shape))
            q = p[new] + w * gap
            far = cKDTree(p).query(q)[0] > gap * .55
            for k, place in zip(new[far], q[far]):
                self.p.append(place)
                self.up.append(int(k))
            air = air[cKDTree(np.array(self.p)).query(air)[0] > near]
            if not far.any() or len(air) < 3:
                break

    def finish(self, soften=3, fixed=0):
        self.p, self.up = np.array(self.p), np.array(self.up)
        n = len(self.p)
        self.kids = [[] for _ in range(n)]
        for i, u in enumerate(self.up):
            if u >= 0:
                self.kids[u].append(i)
        for _ in range(soften):
            q = self.p.copy()
            for i in range(fixed, n):
                if self.up[i] >= 0 and self.kids[i]:
                    c = np.mean([self.p[k] for k in self.kids[i]], 0)
                    q[i] = self.p[i] * .5 + (self.p[self.up[i]] + c) * .25
            self.p = q

    def thickness(self, at, wanted, tip=.006, least=None):
        """a bough is as thick as all it carries: r^n = the sum of theirs. n is found so that node `at` gets its `wanted` radius"""
        order = range(len(self.p) - 1, -1, -1)                 # the young ones always stand behind the old ones
        lo, hi = 1.25, 4.
        for _ in range(26):
            n = (lo + hi) / 2
            s = np.zeros(len(self.p))
            for i in order:
                s[i] = max(s[i], tip ** n)
                if self.up[i] >= 0:
                    s[self.up[i]] += s[i]
            if s[at] ** (1 / n) > wanted:
                lo = n
            else:
                hi = n
        self.r = s ** (1 / n)
        self.power = n
        if least is not None:
            self.r = np.maximum(self.r, least)

    def chains(self):
        """every bough from where it leaves its parent to its end: always on along the thickest child"""
        out, todo = [], [(i, -1) for i, u in enumerate(self.up) if u < 0]
        while todo:
            i, u = todo.pop()
            c = [u, i] if u >= 0 else [i]
            while self.kids[i]:
                k = sorted(self.kids[i], key=lambda j: -self.r[j])
                todo += [(j, i) for j in k[1:]]
                i = k[0]
                c.append(i)
            out.append(c)
        return out


@njit(parallel=True, cache=True)
def _carve(grid, lo, h, a, b, ra, rb, chain, blend):
    """chains melt into each other, the pieces of one chain don't (or there were rings round it)"""
    nx, ny, nz = grid.shape
    m = len(a)
    for ix in prange(nx):
        x = lo[0] + ix * h
        s = 0
        while s < m:
            e = s
            pad = 0.
            while e < m and chain[e] == chain[s]:
                pad = max(pad, ra[e], rb[e])
                e += 1
            pad += .30
            k = blend[chain[s]]
            x0 = y0 = z0 = 1e9
            x1 = y1 = z1 = -1e9
            for q in range(s, e):
                x0 = min(x0, a[q, 0], b[q, 0]); x1 = max(x1, a[q, 0], b[q, 0])
                y0 = min(y0, a[q, 1], b[q, 1]); y1 = max(y1, a[q, 1], b[q, 1])
                z0 = min(z0, a[q, 2], b[q, 2]); z1 = max(z1, a[q, 2], b[q, 2])
            if x0 - pad < x < x1 + pad:
                for iy in range(max(0, int((y0 - pad - lo[1]) / h)), min(ny, int((y1 + pad - lo[1]) / h) + 1)):
                    y = lo[1] + iy * h
                    for iz in range(max(0, int((z0 - pad - lo[2]) / h)), min(nz, int((z1 + pad - lo[2]) / h) + 1)):
                        z = lo[2] + iz * h
                        d = 9.
                        for q in range(s, e):
                            vx, vy, vz = b[q, 0] - a[q, 0], b[q, 1] - a[q, 1], b[q, 2] - a[q, 2]
                            wx, wy, wz = x - a[q, 0], y - a[q, 1], z - a[q, 2]
                            t = min(1., max(0., (vx * wx + vy * wy + vz * wz) / (vx * vx + vy * vy + vz * vz + 1e-12)))
                            dx, dy, dz = wx - t * vx, wy - t * vy, wz - t * vz
                            d = min(d, (dx * dx + dy * dy + dz * dz) ** .5 - ra[q] - t * (rb[q] - ra[q]))
                        o = grid[ix, iy, iz]
                        u = max(0., k - abs(o - d)) / k
                        grid[ix, iy, iz] = min(o, d) - u * u * k * .25
            s = e


def carve(chains, h=.05, away=None, after=()):
    """chains: [(points, radii, blend)]. Gives the skin of all of them as one body: places and triangles.
    away(x, y, z): how deep a place lies in what was cut off or broke off, metres, below 0 what stays. after: chains that are put on when that is done"""
    def pieces(chains):
        a, b, ra, rb, c = [], [], [], [], []
        for i, (p, r, _) in enumerate(chains):
            a.append(p[:-1]); b.append(p[1:]); ra.append(r[:-1]); rb.append(r[1:]); c.append(np.full(len(p) - 1, i))
        return [*map(np.concatenate, (a, b, ra, rb, c)), np.array([x[2] for x in chains], float)]
    a, b, ra, rb, c, _ = pieces(list(chains) + list(after))
    most = max(ra.max(), rb.max()) + .35
    lo = np.minimum(a, b).min(0) - most
    hi = np.maximum(a, b).max(0) + most
    grid = np.full(np.ceil((hi - lo) / h).astype(int) + 1, .28, np.float32)
    _carve(grid, lo, h, *pieces(chains))
    if away is not None:
        x, y, z = (lo[i] + np.arange(grid.shape[i]) * h for i in range(3))
        np.maximum(grid, np.minimum(away(*np.meshgrid(x, y, z, indexing='ij', sparse=True)), .28), out=grid)
        if len(after):
            _carve(grid, lo, h, *pieces(after))
    v, t, _, _ = marching_cubes(grid, 0., spacing=(h, h, h))
    v, t = v + lo, t.astype(np.int64)
    if (v[t[:, 0]] * np.cross(v[t[:, 1]], v[t[:, 2]])).sum() < 0:      # seen from outside all triangles run against the clock
        t = t[:, ::-1]
    return v, t


def faces_out(v, t):
    n = np.zeros_like(v)
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for i in range(3):
        np.add.at(n, t[:, i], f)
    return unit(n)


def plainer(v, t, many):
    if len(t) <= many:
        return v, t
    for agg in (3, 5, 7, 8, 9, 9, 9, 9):                       # it stops early where the skin is narrow: then again, and less careful
        v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_count=many, agg=agg)
        if len(t) < many * 1.05:
            break
    return v.astype(float), t.astype(np.int64)


def tube(p, r, sides):
    """a thin bough. Gives places, normals, (round, along) and triangles seen from outside"""
    d = unit(np.gradient(p, axis=0))
    e = unit(np.cross(d[0], [.3, .2, .9]))
    v, n, uv = [], [], []
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for i in range(len(p)):
        e = unit(e - d[i] * (e @ d[i]))
        f = np.cross(d[i], e)
        w = np.arange(sides + 1) / sides * 2 * np.pi
        o = np.cos(w)[:, None] * e + np.sin(w)[:, None] * f
        v.append(p[i] + o * r[i]); n.append(o); uv.append(np.stack([w / (2 * np.pi), np.full(sides + 1, far[i])], 1))
    m = sides + 1
    q = (np.arange(len(p) - 1)[:, None] * m + np.arange(sides)).ravel()
    t = np.concatenate([np.stack([q, q + 1, q + m], 1), np.stack([q + 1, q + m + 1, q + m], 1)])
    v, n = np.vstack(v), np.vstack(n)
    if (np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * n[t[:, 0]]).sum() < 0:
        t = t[:, ::-1]
    return v, n, np.vstack(uv), t


class Shade:
    """how much sky is seen from a place in the crown: leaves and wood stand in boxes of `h` metres, and the light comes down through them from many sides"""
    def __init__(self, at, much, h=.5, thick=.42):
        self.h = h
        self.lo = at.min(0) - 2 * h
        n = np.ceil((at.max(0) - self.lo) / h).astype(int) + 3
        self.g = np.zeros(n)
        np.add.at(self.g, tuple(((at - self.lo) / h).astype(int).T), much / h ** 3)
        self.thick = thick

    def sky(self, p, many=22, far=16.):
        o = np.zeros(len(p))
        all_ = 0
        for i in range(many):
            y = .12 + .88 * (i + .5) / many
            a = i * 2.39996
            d = np.array([np.cos(a) * np.sqrt(1 - y * y), y, np.sin(a) * np.sqrt(1 - y * y)])
            s = np.zeros(len(p))
            for k in np.arange(.6, far, self.h):
                s += map_coordinates(self.g, ((p + d * k - self.lo) / self.h - .5).T, order=1, mode='constant') * self.h
            o += y * np.exp(-s * self.thick)
            all_ += y
        return o / all_


def save_glb(path, parts):
    """parts: [(name, places, normals, uv, colours 0..1, triangles)]. Nothing but shapes: the paints are the game's"""
    import json, struct
    blob, views, acc, meshes, nodes = b'', [], [], [], []

    def put(x, kind, comp, norm=False, ends=False):
        nonlocal blob
        blob += b'\0' * (-len(blob) % 4)
        views.append(dict(buffer=0, byteOffset=len(blob), byteLength=x.nbytes))
        blob += x.tobytes()
        o = dict(bufferView=len(views) - 1, componentType=comp, count=len(x) if kind != 'SCALAR' else x.size, type=kind)
        if norm:
            o['normalized'] = True
        if ends:
            o |= dict(min=x.min(0).tolist(), max=x.max(0).tolist())
        acc.append(o)
        return len(acc) - 1
    for name, v, n, uv, c, t in parts:
        at = dict(POSITION=put(v.astype('<f4'), 'VEC3', 5126, ends=True), NORMAL=put(n.astype('<f4'), 'VEC3', 5126), TEXCOORD_0=put(uv.astype('<f4'), 'VEC2', 5126),
                  COLOR_0=put((np.clip(c, 0, 1) * 255 + .5).astype('u1'), 'VEC4', 5121, True))
        meshes.append(dict(name=name, primitives=[dict(attributes=at, indices=put(t.astype('<u4').ravel(), 'SCALAR', 5125))]))
        nodes.append(dict(name=name, mesh=len(meshes) - 1))
    blob += b'\0' * (-len(blob) % 4)
    j = json.dumps(dict(asset=dict(version='2.0'), scene=0, scenes=[dict(nodes=list(range(len(nodes))))], nodes=nodes, meshes=meshes, accessors=acc, bufferViews=views, buffers=[dict(byteLength=len(blob))])).encode()
    j += b' ' * (-len(j) % 4)
    with open(path, 'wb') as f:
        f.write(struct.pack('<4sII', b'glTF', 2, 28 + len(j) + len(blob)) + struct.pack('<I4s', len(j), b'JSON') + j + struct.pack('<I4s', len(blob), b'BIN\0') + blob)

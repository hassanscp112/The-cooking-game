"""Tools of the bread oven's builder: a thing is written as a distance function in metres, becomes a mesh with few triangles, and everything finer than those
triangles (every joint, crack and crust) is baked into two pictures: its colour and which way its skin looks.
All things share one picture and one mesh, so the whole oven is one drawing. A thing that lies there many times is only painted once."""
import hashlib
import json
import os
import sys

import fast_simplification
import numpy as np
import xatlas
from scipy import ndimage
from scipy.spatial import cKDTree
from skimage import measure

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..', '..', 'place'), os.path.join(HERE, '..', '..')]
import thin  # noqa: E402
from scans import Scan  # noqa: E402
from sdfkit import Glb, Noise, smax, smin, step  # noqa: E402,F401

V = lambda *a: np.array(a, float)
mix = lambda a, b, t: np.asarray(a, float) * (1 - np.asarray(t, float)[..., None]) + np.asarray(b, float) * np.asarray(t, float)[..., None]
grey = lambda c: c @ V(.3, .59, .11)
KEEP = os.environ.get('KEEP', os.path.join(__import__('tempfile').gettempdir(), 'bread_oven_cache'))         # meshes that did not change are not made again


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def slope(f, p, e=.002):
    g = np.stack([f(p + np.eye(3)[i] * e) - f(p - np.eye(3)[i] * e) for i in range(3)], -1)
    return unit(g)


def settle(f, p, rounds=3, most=.03):
    """from near the skin onto it"""
    q = p
    for _ in range(rounds):
        q = q - slope(f, q) * np.clip(f(q), -most, most)[..., None]
    far = np.linalg.norm(q - p, axis=-1) > most * 1.6
    return np.where(far[..., None], p, q)


def open_(f, p, n, reach, k=1.):
    """how open the place is: 1 free, 0 in a corner"""
    o = 0
    for i in range(1, 6):
        h = reach * i / 5
        o = o + (h - f(p + n * h)) / 2 ** i
    return np.clip(1 - k * o / reach * 1.9, 0., 1.)


def box(p, c, h, r=0.):
    q = np.abs(p - np.asarray(c, float)) - (np.asarray(h, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


def egg(p, c, r):
    r = np.asarray(r, float)
    q = (p - np.asarray(c, float)) / r
    k0 = np.linalg.norm(q, axis=-1)
    return k0 * (k0 - 1) / np.maximum(np.linalg.norm(q / r, axis=-1), 1e-6)


def rod(p, a, b, ra, rb=None):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + ((ra if rb is None else rb) - ra) * t)


def bent(p, pts, rad, k=.02):
    """a crooked branch through these points"""
    d = rod(p, pts[0], pts[1], rad[0], rad[1])
    for i in range(1, len(pts) - 1):
        d = smin(d, rod(p, pts[i], pts[i + 1], rad[i], rad[i + 1]), k)
    return d


class Rubble:
    """field stones laid by hand on a wall that has been rolled out flat: s along it (it closes after `long` metres), y up. Three joints meet, never four, so no joints cross"""

    def __init__(self, long, high, wide=.30, tall=.19, seed=1, joint=.013, round_=.05, out=.035, low=-.3):
        g = np.random.default_rng(seed)
        self.long, self.low, self.high = long, low, high
        rows = int(round((high - low) / tall))
        c = []
        for r in range(rows + 2):
            n = max(3, int(round(long / wide)))
            x = (np.arange(n) + .5 * (r % 2) + .30 * (g.random(n) - .5) + .1) * long / n
            y = low + (r - .5 + .42 * (g.random(n) - .5)) * (high - low) / rows
            c.append(np.stack([x % long, y], 1))
        c = np.concatenate(c)
        c = c[g.random(len(c)) > .10]                              # some grow into the gap: big ones between small ones
        k = wide / tall * .9                                       # flat stones lie flat
        dots = .005
        nx, ny = int(long / dots), int((high - low) / dots)
        X, Y = np.meshgrid((np.arange(nx) + .5) * long / nx, low + (np.arange(ny) + .5) * dots)
        w = Noise(seed + 9)
        an = X / long * 2 * np.pi
        P = np.stack([np.cos(an) * long / 6.28, Y, np.sin(an) * long / 6.28], -1).reshape(-1, 3)
        q = np.stack([X.ravel() + .05 * (w.fbm(P, 5., 3) - .5) * 1.4, (Y.ravel() + .05 * (w.fbm(P + 7.7, 5., 3) - .5) * 1.4) * k], 1)
        all_ = np.concatenate([c + [d, 0] for d in (-long, 0, long)]) * [1, k]
        of = np.tile(np.arange(len(c)), 3)
        d, i = cKDTree(all_).query(q, 5)
        edge = np.full(len(q), 9.)
        for j in range(1, 5):
            gap = np.linalg.norm(all_[i[:, j]] - all_[i[:, 0]], axis=1)
            e = (d[:, j] ** 2 - d[:, 0] ** 2) / (2 * np.maximum(gap, 1e-6))
            edge = np.where(j == 1, e, smin(edge, e, .02)) if j > 1 else e
        self.edge = edge.reshape(ny, nx).astype(np.float32)
        self.id = of[i[:, 0]].reshape(ny, nx)
        t = np.clip((self.edge - joint) / round_, 0, 1)
        own = g.random(len(c))
        lean = g.normal(size=(len(c), 2)) * .05
        rel = (q - all_[i[:, 0]]).reshape(ny, nx, 2)
        self.h = (out * np.sqrt(1 - (1 - t) ** 2) * (1 + .5 * (own[self.id] - .5)) + t * (rel * lean[self.id]).sum(-1) + t * .012 * (own[self.id] - .3)).astype(np.float32)
        self.many, self.dots = len(c), dots

    def _at(self, img, s, y, order=1):
        ny, nx = img.shape
        a = np.stack([np.clip((np.asarray(y) - self.low) / self.dots - .5, 0, ny - 1), ((np.asarray(s) % self.long) / self.long * nx - .5) % nx])
        return ndimage.map_coordinates(img, a, order=order, mode='grid-wrap' if order else 'nearest')

    def up(self, s, y):
        return self._at(self.h, s, y)

    def gap(self, s, y):
        """1 in the joint, 0 on a stone"""
        return step(.022, .006, self._at(self.edge, s, y))

    def which(self, s, y):
        ny, nx = self.id.shape
        j = np.clip(((np.asarray(y) - self.low) / self.dots).astype(int), 0, ny - 1)
        return self.id[j, ((np.asarray(s) % self.long) / self.long * nx).astype(int) % nx]


_job = [None]


def _do(i):
    return _job[0](i)


def many(f, over):
    """the same work on all the machine's cores"""
    import multiprocessing as mp
    _job[0] = f
    with mp.get_context('fork').Pool() as pool:
        return pool.map(_do, over, 1)


def skin(f, lo, hi, cell, tris, focus=None):
    """marching cubes in slabs, then fewer triangles"""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    vol = np.empty(n, np.float32)
    slab = lambda i: f(np.stack(np.meshgrid(ax[0][i:i + 8], ax[1], ax[2], indexing='ij'), -1)).astype(np.float32)
    if n.prod() < 4e5:
        for i in range(0, n[0], 8):
            vol[i:i + 8] = slab(i)
    else:
        for i, part in zip(range(0, n[0], 8), many(slab, range(0, n[0], 8))):
            vol[i:i + 8] = part
    v, t, _, _ = measure.marching_cubes(vol, 0., spacing=(cell,) * 3)
    v = v + lo
    v = settle(f, v, 2, cell)
    if len(t) > tris:
        a, b = v.astype(np.float32), t.astype(np.int32)
        for k in range(10):
            a, b = fast_simplification.simplify(a, b, target_count=int(tris), agg=min(4 + k, 10))
            if len(b) <= tris * 1.04:
                break
        v, t = a.astype(float), b
        v = settle(f, v, 2, cell)
    p = v[t]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    m = p.mean(1)
    turn = (n * slope(f, m, .01)).sum(1).sum() < 0
    t = np.asarray(t, np.int64)
    return v, t[:, ::-1] if turn else t


class Thing:
    """f(p): the distance in the thing's own frame. paint(p, n, a) -> colours, a: how open each place is"""
    all = []

    def __init__(self, name, f, lo, hi, cell, tris, paint, dots=1., reach=.08, key='', cut=None, fine=.002):
        self.name, self.f, self.paint, self.dots, self.reach, self.fine = name, f, paint, dots, reach, fine
        mark = hashlib.md5(json.dumps([name, list(map(float, lo)), list(map(float, hi)), cell, tris, key]).encode()).hexdigest()[:12]
        path = os.path.join(KEEP, name + '_' + mark + '.npz')
        os.makedirs(KEEP, exist_ok=True)
        if os.path.exists(path) and name not in os.environ.get('REDO', '').split(','):
            z = np.load(path)
            self.v, self.t = z['v'], z['t']
        else:
            self.v, self.t = skin(f, lo, hi, cell, tris)
            np.savez(path, v=self.v, t=self.t)
        if cut is not None:                                          # faces nobody ever sees
            self.t = self.t[~cut(self.v[self.t].mean(1))]
        self.places = []
        Thing.all.append(self)

    def put(self, x=0., y=0., z=0., turn=0., tip=0., roll=0., R=None, size=1., dim=1.):
        """turn round Y first, then tip round Z and roll round X, all in the thing's own frame"""
        if R is None:
            c, s = np.cos(turn), np.sin(turn)
            A = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
            c, s = np.cos(tip), np.sin(tip)
            B = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
            c, s = np.cos(roll), np.sin(roll)
            C = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
            R = A @ B @ C
        self.places.append((np.asarray(R, float), V(x, y, z), size, dim))
        return self


def upright(d, side=(1, 0, 0)):
    """a frame whose +y looks along d"""
    y = unit(d)
    x = unit(np.asarray(side, float) - (np.asarray(side, float) @ y) * y)
    return np.stack([x, y, np.cross(x, y)], 1)


def unwrap(things, size, pad=2):
    """all skins in one picture. size: (wide, high). Each thing gets .idx (corner of v for every corner of the picture), .tt and .uv"""
    a = xatlas.Atlas()
    for k in things:
        n = np.cross(k.v[k.t[:, 1]] - k.v[k.t[:, 0]], k.v[k.t[:, 2]] - k.v[k.t[:, 0]])
        k.t = k.t[np.linalg.norm(n, axis=1) > 1e-10]
        dots = k.dots(k.v) if callable(k.dots) else k.dots
        a.add_mesh((k.v * dots).astype(np.float32), k.t.astype(np.uint32))
    co, po = xatlas.ChartOptions(), xatlas.PackOptions()
    co.max_iterations = 2
    co.max_cost = 5.
    po.padding, po.bilinear, po.create_image = pad, True, False
    lo, hi = 20., 900.                                              # texels for a metre: as many as fit
    a.generate(co, po)
    for _ in range(11):
        po.texels_per_unit = (lo + hi) / 2
        po.resolution = 0
        a.generate(co, po)
        if a.atlas_count == 1 and a.height <= size[1] and a.width <= size[0]:
            lo = po.texels_per_unit
            best = [(m.astype(int), i.astype(int), uv * [a.width, a.height] / size) for m, i, uv in (a[j] for j in range(len(things)))]
        else:
            hi = po.texels_per_unit
    print('the picture has %.0f dots for a metre' % lo)
    for k, (m, i, uv) in zip(things, best):
        k.idx, k.tt, k.uv = m, i, uv


def bake(things, size):
    """colour and skin of every dot of the picture"""
    W, H = size
    col, nor, on = np.zeros((H, W, 3)), np.zeros((H, W, 3)) + [0, 1, 0], np.zeros((H, W), bool)
    jobs = []
    for k in things:
        P = k.uv * [W, H]
        own, bar = np.full((H, W), -1, int), None
        rows = []
        for j, tri in enumerate(k.tt):
            a, b, c = P[tri]
            x0, y0 = np.floor(np.minimum(np.minimum(a, b), c) - 1).astype(int).clip(0)
            x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c) + 1).astype(int)
            x1, y1 = min(x1, W), min(y1, H)
            d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
            if x1 <= x0 or y1 <= y0 or abs(d) < 1e-12:
                continue
            X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
            l0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d
            l1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d
            m = (l0 >= -.001) & (l1 >= -.001) & (l0 + l1 <= 1.001) & (own[y0:y1, x0:x1] < 0)
            own[y0:y1, x0:x1][m] = j
            yy, xx = np.nonzero(m)
            rows.append(np.stack([yy + y0, xx + x0, l0[m], l1[m], np.full(len(yy), j)], 1))
        r = np.concatenate(rows)
        y, x, j = r[:, 0].astype(int), r[:, 1].astype(int), r[:, 4].astype(int)
        w = np.stack([r[:, 2], r[:, 3], 1 - r[:, 2] - r[:, 3]], 1)
        p = np.einsum('ij,ijk->ik', w, k.v[k.idx][k.tt[j]])
        jobs.append((k, y, x, p))
    cuts = [(i, c) for i, j in enumerate(jobs) for c in np.array_split(np.arange(len(j[3])), max(1, len(j[3]) // 20000))]

    def one(c):
        k, _, _, p = jobs[cuts[c][0]]
        q = settle(k.f, p[cuts[c][1]], 3)
        n = slope(k.f, q, k.fine)
        a = open_(k.f, q, n, k.reach)
        return np.concatenate([np.clip(k.paint(q, n, a), 0, 1), n], 1)
    for (i, c), r in zip(cuts, many(one, range(len(cuts)))):
        k, y, x, _ = jobs[i]
        col[y[c], x[c]], nor[y[c], x[c]], on[y[c], x[c]] = r[:, :3], r[:, 3:], True
    near = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True)
    return col[near[0], near[1]], nor[near[0], near[1]]


ROOMY = ('Loaf', 'Round', 'Embers', 'Log', 'Branch')
KIND = {'Dome': 0., 'Foot': 0., 'Shelf': 0., 'Embers': .5, 'Sheaf': .75}            # what the paint treats in its own way


def nv(k):
    """normals at the corners"""
    c = k.v[k.t]
    f = np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0])
    n = np.zeros_like(k.v)
    for i in range(3):
        np.add.at(n, k.t[:, i], f)
    return unit(n)


def join(glb, name, mat, things, inside, day=None, far=(.03, .10)):
    """everything as one mesh. NORMAL and TANGENT are the thing's own y and x, and the picture says how its skin looks in that frame.
    COLOR: r how much light of the day gets there, g inside the oven, b dim, a what it is, see KIND"""
    v, n, g, u, c, t = [], [], [], [], [], []
    at = 0
    for k in things:
        p = k.v[k.idx]
        for R, o, size, dim in k.places:
            w = p @ R.T * size + o
            v.append(w), u.append(k.uv), t.append(k.tt + at)
            n.append(np.tile(R[:, 1], (len(p), 1))), g.append(np.tile([*R[:, 0], 1.], (len(p), 1)))
            inn = np.zeros(len(p))
            if k.name == 'Dome':
                f = k.tt
                inn[np.unique(f[inside(p[f].mean(1))])] = 1.
            else:
                inn[:] = float((np.abs(o[[0, 2]]) < 1.3).all() and .95 < o[1] < 1.6 and k.name in ROOMY)      # what lies in there
            sky = np.ones(len(p)) if day is None else day(w + R[:, 1] * .02, unit(nv(k)[k.idx] @ R.T))
            c.append(np.stack([sky, inn, np.full(len(p), dim), np.full(len(p), KIND.get(k.name, 1.))], 1))
            at += len(p)
    v, n, g, u, c, t = (np.concatenate(x) for x in (v, n, g, u, c, t))
    glb.add(name, v, n, u, t, mat, colours=c)
    at_ = glb.j['meshes'][-1]['primitives'][0]['attributes']
    at_['TANGENT'] = glb.acc(g.astype(np.float32), 'VEC4', 34962)
    many_ = [len(t)]
    for k, off in enumerate(far):
        less = thin.thinner(v, u * 0, c, t, off)
        less, *a = thin.used(less, v, n, u, c, g)
        glb.add('%s_L%d' % (name, k + 1), a[0], a[1], a[2], less, mat, colours=a[3])
        glb.j['meshes'][-1]['primitives'][0]['attributes']['TANGENT'] = glb.acc(a[4].astype(np.float32), 'VEC4', 34962)
        many_.append(len(less))
    print(name, 'triangles', *many_)

"""Small shape kit: write a thing as a distance function, get a painted, light, game-ready mesh.
Shapes are in centimetres while modelling and are saved in metres, Y up, -Z forward (Godot's way)."""
import json
import struct

import fast_simplification
import numpy as np
import xatlas
from PIL import Image
from scipy import ndimage
from skimage import measure

rng = np.random.default_rng(7)


# ------------------------------------------------------------ distance functions
def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def smax(a, b, k):
    return -smin(-a, -b, k)


def sphere(p, c, r):
    return np.linalg.norm(p - np.asarray(c, float), axis=-1) - r


def ellipsoid(p, c, r):
    r = np.asarray(r, float)
    q = (p - np.asarray(c, float)) / r
    k0 = np.linalg.norm(q, axis=-1)
    k1 = np.linalg.norm(q / r, axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)


def cone(p, a, b, ra, rb):
    """round cone from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


def box(p, c, h, r=0.):
    q = np.abs(p - np.asarray(c, float)) - (np.asarray(h, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r


# ------------------------------------------------------------ paint helpers
class Noise:
    """soft lattice noise, the same every time"""
    def __init__(self, seed=1, n=48):
        g = np.random.default_rng(seed).random((n, n, n))
        self.g, self.n = g, n

    def __call__(self, p, scale=1.):
        q = np.asarray(p, float) * scale
        if q.ndim == 1:
            return self(q[None] / scale, scale)[0]
        return ndimage.map_coordinates(self.g, np.moveaxis(q, -1, 0) % self.n, order=1, mode='grid-wrap')

    def fbm(self, p, scale=1., o=4):
        s, a, t = 0, 1, 0
        for i in range(o):
            s = s + a * self(p, scale * 2 ** i)
            t += a
            a *= .55
        return s / t


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255.


# ------------------------------------------------------------ meshing
def mesh(f, lo, hi, cell, tris, smooth=0):
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    vol = np.empty(n, np.float32)
    for i in range(0, n[0], 24):                 # slabs, so big shapes fit in memory
        g = np.stack(np.meshgrid(ax[0][i:i + 24], ax[1], ax[2], indexing='ij'), -1)
        vol[i:i + 24] = f(g)
    v, t, _, _ = measure.marching_cubes(vol, 0., spacing=(cell,) * 3)
    v = v + lo
    if len(t) > tris:
        v, t = v.astype(np.float32), t.astype(np.int32)
        for k in range(8):                       # one round often stops early
            v, t = fast_simplification.simplify(v, t, target_count=int(tris), agg=min(5 + k, 10))
            if len(t) <= tris * 1.04:
                break
    v = np.asarray(v, float)
    for _ in range(3):                           # settle back on the true surface
        v = v - normals_of(f, v) * f(v)[:, None]
    return v, np.asarray(t, np.int64)


def normals_of(f, v, e=.03):
    g = np.stack([f(v + np.eye(3)[i] * e) - f(v - np.eye(3)[i] * e) for i in range(3)], -1)
    return g / np.maximum(np.linalg.norm(g, axis=-1, keepdims=True), 1e-9)


def occlusion(f, p, n, reach=2.2, k=1.):
    o = 0
    for i in range(1, 6):
        h = reach * i / 5
        o = o + (h - f(p + n * h)) / 2 ** i
    return np.clip(1 - k * o / reach * 1.9, 0., 1.)


def unwrap(v, t, pad=3, res=512):
    a = xatlas.Atlas()
    a.add_mesh(v.astype(np.float32), t.astype(np.uint32))
    co, po = xatlas.ChartOptions(), xatlas.PackOptions()
    co.max_iterations = 4
    po.padding, po.resolution, po.bilinear = pad, res, False
    a.generate(co, po)
    m, idx, uv = a[0]
    return m.astype(int), idx.astype(int), uv


def bake(size, uv, idx, attrs, paint):
    """fills every texel with paint(attributes at that point); attrs: {name: per-vertex array}"""
    W, H = size if isinstance(size, tuple) else (size, size)
    owner = np.full((H, W), -1, int)
    bar = np.zeros((H, W, 3))
    P = uv * [W, H]
    for k, tri in enumerate(idx):
        a, b, c = P[tri]
        x0, y0 = np.floor(np.minimum(np.minimum(a, b), c) - 1).astype(int).clip(0)
        x1, y1 = np.ceil(np.maximum(np.maximum(a, b), c) + 1).astype(int)
        x1, y1 = min(x1, W), min(y1, H)
        if x1 <= x0 or y1 <= y0:
            continue
        X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5)
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-12:
            continue
        l0 = ((b[1] - c[1]) * (X - c[0]) + (c[0] - b[0]) * (Y - c[1])) / d
        l1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / d
        l2 = 1 - l0 - l1
        m = (l0 >= -.001) & (l1 >= -.001) & (l2 >= -.001)
        o = owner[y0:y1, x0:x1]
        m &= o < 0
        o[m] = k
        bar[y0:y1, x0:x1][m] = np.stack([l0, l1, l2], -1)[m]
    on = owner >= 0
    tr = idx[owner[on]]
    at = {n: np.einsum('ij,ij...->i...', bar[on], a[tr]) for n, a in attrs.items()}
    c = paint(at)
    img = np.zeros((H, W, c.shape[-1]))
    img[on] = c
    near = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True)
    return img[near[0], near[1]]                 # colours run on past the seams


def picture(path, img):
    Image.fromarray((np.clip(np.nan_to_num(img), 0, 1) * 255 + .5).astype(np.uint8)).save(path, optimize=True)


# ------------------------------------------------------------ glTF (pictures are saved beside it)
class Glb:
    def __init__(self, grid=None):
        """grid 2048: corners lie on whole 2048ths of a metre. One can't see it, and the file in the finished game is a quarter smaller. Not for a hand or an eye"""
        self.b, self.grid = b'', grid
        self.j = dict(asset=dict(version='2.0', generator='the-cooking-game tools/art'), scene=0, scenes=[dict(nodes=[])], nodes=[], meshes=[],
                      accessors=[], bufferViews=[], materials=[], skins=[])

    def view(self, raw, target=None):
        self.b += b'\0' * (-len(self.b) % 4)
        v = dict(buffer=0, byteOffset=len(self.b), byteLength=len(raw))
        if target:
            v['target'] = target
        self.b += raw
        self.j['bufferViews'].append(v)
        return len(self.j['bufferViews']) - 1

    def acc(self, a, kind, target=None):
        a = np.ascontiguousarray(a)
        ct = {'f': 5126, 'H': 5123, 'I': 5125, 'B': 5121}[a.dtype.char]
        d = dict(bufferView=self.view(a.tobytes(), target), componentType=ct, count=len(a), type=kind)
        if ct == 5121 and kind == 'VEC4':
            d['normalized'] = True                   # colours, 0..255
        if kind == 'VEC3':
            d['min'], d['max'] = a.min(0).tolist(), a.max(0).tolist()
        self.j['accessors'].append(d)
        return len(self.j['accessors']) - 1

    def material(self, name):
        self.j['materials'].append(dict(name=name))
        return len(self.j['materials']) - 1

    def add(self, name, v, n, uv, t, mat, skin=None, joints=None, weights=None, at=(0, 0, 0), colours=None, uv2=None):
        if self.grid:
            v, n, uv = np.round(v * self.grid) / self.grid, np.round(n * 128) / 128, np.round(uv * 2048) / 2048
        at_ = dict(POSITION=self.acc(v.astype(np.float32), 'VEC3', 34962), NORMAL=self.acc(n.astype(np.float32), 'VEC3', 34962),
                   TEXCOORD_0=self.acc(uv.astype(np.float32), 'VEC2', 34962))
        if uv2 is not None:
            at_['TEXCOORD_1'] = self.acc(uv2.astype(np.float32), 'VEC2', 34962)
        if colours is not None:
            at_['COLOR_0'] = self.acc((np.clip(colours, 0, 1) * 255 + .5).astype(np.uint8), 'VEC4', 34962)
        if joints is not None:
            at_['JOINTS_0'] = self.acc(joints.astype(np.uint16), 'VEC4', 34962)
            at_['WEIGHTS_0'] = self.acc(weights.astype(np.float32), 'VEC4', 34962)
        self.j['meshes'].append(dict(name=name, primitives=[dict(attributes=at_, indices=self.acc(t.reshape(-1).astype(np.uint32), 'SCALAR', 34963), material=mat)]))
        nd = dict(name=name, mesh=len(self.j['meshes']) - 1)
        if skin is not None:
            nd['skin'] = skin
        elif any(at):
            nd['translation'] = list(map(float, at))
        self.j['nodes'].append(nd)
        self.j['scenes'][0]['nodes'].append(len(self.j['nodes']) - 1)

    def again(self, name, like, matrix):
        """the mesh called `like` once more, somewhere else; matrix: 4 x 4, rows"""
        m = next(i for i, x in enumerate(self.j['meshes']) if x['name'] == like)
        self.j['nodes'].append(dict(name=name, mesh=m, matrix=[float(v) for v in np.asarray(matrix, float).T.reshape(-1)]))
        self.j['scenes'][0]['nodes'].append(len(self.j['nodes']) - 1)

    def skeleton(self, names, parents, pos):
        """bones that only move, never turn, at rest: every bone's axes are the hand's axes"""
        base = len(self.j['nodes'])
        for i, n in enumerate(names):
            q = pos[i] - (pos[parents[i]] if parents[i] >= 0 else 0)
            d = dict(name=n, translation=[float(x) for x in q])
            c = [base + k for k in range(len(names)) if parents[k] == i]
            if c:
                d['children'] = c
            self.j['nodes'].append(d)
        ib = np.tile(np.eye(4, dtype=np.float32), (len(names), 1, 1))
        ib[:, 3, :3] = -np.asarray(pos)          # column-major
        self.j['skins'].append(dict(joints=[base + i for i in range(len(names))], inverseBindMatrices=self.acc(ib.reshape(-1, 16), 'MAT4'), skeleton=base))
        self.j['scenes'][0]['nodes'].append(base)
        return len(self.j['skins']) - 1

    def save(self, path):
        j = {k: v for k, v in self.j.items() if v != []}
        self.b += b'\0' * (-len(self.b) % 4)
        j['buffers'] = [dict(byteLength=len(self.b))]
        s = json.dumps(j, separators=(',', ':')).encode()
        s += b' ' * (-len(s) % 4)
        with open(path, 'wb') as f:
            f.write(struct.pack('<III', 0x46546C67, 2, 28 + len(s) + len(self.b)) + struct.pack('<II', len(s), 0x4E4F534A) + s + struct.pack('<II', len(self.b), 0x004E4942) + self.b)

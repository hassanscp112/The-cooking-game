"""Puts a finished land into game/assets/lands/NAME/ : everything game/lands/land.gd reads."""
import json
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from numba import njit
from PIL import Image
from scipy import ndimage

from landkit import unit, CELL_NEAR, FAR, N, NEAR, few, join_tables, shade_pictures, shade_top, sky_seen, slope_picture, table
from sdfkit import Glb

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, '../../../game/assets/lands')
GLB_IMPORT = '''[remap]

importer="scene"
type="PackedScene"

[params]

nodes/use_name_suffixes=false
nodes/use_node_type_suffixes=false
meshes/ensure_tangents=false
meshes/generate_lods=false
meshes/create_shadow_meshes=false
meshes/light_baking=0
meshes/force_disable_compression=true
animation/import=false
'''
PILE_IMPORT = '''[remap]

importer="2d_array_texture"
type="CompressedTexture2DArray"

[params]

compress/mode=0
mipmaps/generate=false
slices/horizontal=1
slices/vertical=%d
'''
PNG_IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
mipmaps/generate=%s
process/fix_alpha_border=false
detect_3d/compress_to=0
'''


class Land:
    def __init__(self, name):
        self.name = name
        self.where = os.path.join(GAME, name)
        os.makedirs(self.where, exist_ok=True)
        self.glb, self.kinds = Glb(), Glb()
        self.mats = {}, {}
        self.crowds, self.rows, self.many = [], [], 0
        self.told = dict(spots={}, crowds=self.crowds)
        self.tris = {}
        self.big = {}                                            # how far each shape's furthest point lies from its foot
        self.hands, self.busy = ThreadPoolExecutor(4), []

    def file(self, f):
        return os.path.join(self.where, f)

    def picture(self, f, a, mips=False):
        self.busy.append(self.hands.submit(Image.fromarray(a).save, self.file(f), compress_level=7))
        self.png_import(f, mips)

    def pile(self, f, them):
        """pictures of the same size, one behind the other"""
        Image.fromarray(np.concatenate(them, 0)).save(self.file(f), compress_level=7)
        open(self.file(f) + '.import', 'w').write(PILE_IMPORT % len(them))

    def png_import(self, f, mips=False):
        if not os.path.exists(self.file(f) + '.import'):
            open(self.file(f) + '.import', 'w').write(PNG_IMPORT % ('true' if mips else 'false'))

    def shape(self, name, v, n, t, paint, c=None, uv=None, kind=False):
        """a shape that stands in the land (kind: or one of a crowd). paint: its name in lands/looks/NAME.gd"""
        g, m = (self.kinds if kind else self.glb), self.mats[1 if kind else 0]
        if paint not in m:
            m[paint] = g.material(paint)
        g.add(name, v, n, np.zeros((len(v), 2)) if uv is None else uv, np.asarray(t, np.int64), m[paint], colours=np.ones((len(v), 4)) if c is None else c)
        self.tris[name] = len(t)
        self.big[name] = float(np.linalg.norm(v, axis=1).max())

    def ground(self, far, near, tol_far, tol_near, must_near=None, pieces=(8, 6), gone=None, gone_far=None):
        """both tables of heights as few triangles, cut into square pieces that can be left out one by one. gone, gone_far: tables that are True where nobody can see
        the ground (inside a cliff): no triangles there. Let the height of a cliff's upper edge go on under the rock, so that the jump lies in the hidden part"""
        for h, wide, tol, must, hole, name, k, off in ((near, NEAR, tol_near, must_near, None, 'near', pieces[0], gone), (far, FAR, tol_far, None, NEAR / 2, 'far', pieces[1], gone_far)):
            if off is not None:
                tol = np.where(off, 1e4, tol)
            m = np.zeros((N, N), bool) if must is None else must.copy()
            if name == 'near':
                m[[0, -1], ::8] = m[::8, 0] = m[::8, -1] = True
            else:
                a, b = (N - 1) // 2 - 64, (N - 1) // 2 + 64
                m[a:b + 1, a] = m[a:b + 1, b] = m[a, a:b + 1] = m[b, a:b + 1] = True
            v, t = few(h, wide, tol, m, hole)
            gz, gx = np.gradient(h, wide / (N - 1))
            q = np.round((v[:, [0, 2]] / wide + .5) * (N - 1)).astype(int)
            if off is not None:
                t = t[~off[q[:, 1], q[:, 0]][t].all(1)]
            n = np.stack([-gx[q[:, 1], q[:, 0]], np.ones(len(v)), -gz[q[:, 1], q[:, 0]]], 1)
            n /= np.linalg.norm(n, axis=1, keepdims=True)
            c = ((v[t][:, :, [0, 2]].mean(1) / wide + .5) * k).astype(int).clip(0, k - 1)
            for i in range(k * k):
                mine = t[(c[:, 0] + c[:, 1] * k) == i]
                if len(mine):
                    u, back = np.unique(mine, return_inverse=True)
                    self.shape('%s_%d' % (name, i), v[u], n[u], back.reshape(-1, 3), name)
            self.tris[name] = len(t)

    def pictures(self, far, near, lies_far, lies_near, top_far=None, top_near=None, dark_far=1., dark_near=1.):
        """what lies where, how the ground faces, and the shade for eight hours. top_...: the heights with trees and rocks on them"""
        for h, wide, lies, top, dark, name in ((far, FAR, lies_far, top_far, dark_far, 'far'), (near, NEAR, lies_near, top_near, dark_near, 'near')):
            top = h if top is None else top
            seen = sky_seen(h, wide) * (.25 + .75 * np.clip(sky_seen(top, wide, (2, 4, 8, 16)) + (top > h + .3) * .5, 0, 1)) * dark
            self.picture(name + '_faces.png', slope_picture(h, wide, seen))
            self.picture(name + '_lies.png', (np.clip(lies, 0, 1) * 255 + .5).astype(np.uint8))
        full = far if top_far is None else top_far
        for k, s in zip('ab', shade_pictures(full, FAR, .7, far)):
            self.picture('shade_far_%s.png' % k, s)
        a = (N - 1) // 2 - 64                                  # over the near ground the mountains round it throw their shade, too
        out = full.copy()
        out[a + 1:a + 128, a + 1:a + 128] = -1000
        z, x = np.meshgrid(*[np.linspace(a, a + 128, N)] * 2, indexing='ij')

        def mountains(to):
            return ndimage.map_coordinates(shade_top(out, FAR, to, 2500.) + out, [z, x], order=1)
        for k, s in zip('ab', shade_pictures(near if top_near is None else top_near, NEAR, .5, near, mountains)):
            self.picture('shade_near_%s.png' % k, s)

    def crowd(self, name, p, lods, until, size=1., yaw=None, lean=None, luck=None, sprite=None, paint=None, cell=32., seed=5, squash=1., rise=None, **more):
        """many of a kind. p: feet (n, 3), lods: for each fineness the names of its shapes, or 'sprite', until: metres each goes. sprite: its cell in the picture.
        rise: how much its own x runs uphill, for walls that follow the ground. more: goes to throng.gd as it is"""
        g = np.random.default_rng(seed)
        n = len(p)
        if n == 0:
            return
        size = np.broadcast_to(size, n)
        yaw = g.random(n) * 2 * np.pi if yaw is None else np.broadcast_to(yaw, n)
        lean = np.zeros((n, 2)) if lean is None else lean
        c, s = np.cos(yaw), np.sin(yaw)
        turn = np.zeros((n, 3, 3))
        turn[:, 0, 0], turn[:, 0, 2], turn[:, 1, 1], turn[:, 2, 0], turn[:, 2, 2] = c, s, 1, -s, c
        tilt = np.tile(np.eye(3), (n, 1, 1))                  # leans with the slope
        tilt[:, 0, 1], tilt[:, 2, 1] = lean[:, 0], lean[:, 1]
        tilt[:, 1, 0], tilt[:, 1, 2] = -lean[:, 0], -lean[:, 1]
        m = tilt @ turn * size[:, None, None]
        m[:, :, 1] *= np.broadcast_to(squash, n)[:, None]
        if rise is not None:
            m[:, 1, 0] = rise
        r = np.ones((n, 20), np.float32)
        r[:, [0, 1, 2]], r[:, [4, 5, 6]], r[:, [8, 9, 10]] = m[:, 0], m[:, 1], m[:, 2]
        r[:, [3, 7, 11]] = p
        r[:, 16:18] = g.random((n, 2)) if luck is None else luck
        r[:, 18:] = 0
        if sprite is not None:
            r[:, 18:] = np.broadcast_to(np.asarray(sprite, float), (n, 2)) / 255
        k = np.floor(p[:, [0, 2]] / cell).astype(int)
        order = np.lexsort((k[:, 0], k[:, 1]))
        r, k = r[order], k[order]
        cut = np.concatenate([[0], np.nonzero((np.diff(k, axis=0) != 0).any(1))[0] + 1, [n]])
        cells = []
        for a, b in zip(cut[:-1], cut[1:]):
            q = r[a:b, [3, 7, 11]]
            mid = (q.min(0) + q.max(0)) / 2
            cells.append([*np.round(mid, 1).tolist(), round(float(np.linalg.norm(q - mid, axis=1).max()), 1), self.many + int(a), int(b - a)])
        self.rows.append(r)
        self.many += n
        self.crowds.append(dict(name=name, lods=lods, until=until, paint=paint, cell=cell, cells=cells, **more))

    def lone(self, name, where, lods, until):
        """one big thing that gets plainer further away. where: its middle (x, y, z), lods: [[(v, n, t, paint, c[, uv]), ...], ...] in the land's own places"""
        names = []
        for i, l in enumerate(lods):
            names.append([])
            for j, (v, n, t, paint, c, *uv) in enumerate(l):
                k = '%s_%d_%d' % (name, i, j)
                self.shape(k, np.asarray(v) - np.asarray(where), n, t, paint, c, uv[0] if uv else None, kind=True)
                names[-1].append(k)
        reach = max(float(np.linalg.norm(np.asarray(l[0]) - np.asarray(where), axis=1).max()) for l in lods[0])
        self.crowd(name, np.array([where], float), names, until, 1., 0., luck=np.array([[0, .5]]))
        self.crowds[-1]['cells'][0][3] = round(reach, 1)
        self.crowds[-1]['cell'] = 0

    def reaches(self, big):
        """how far each square of a crowd reaches: its feet, and what stands on them. A hall must not go when its middle lies behind one's back"""
        for c, r in zip(self.crowds, self.rows):
            shapes = max([1.2 if n == 'sprite' else big[n] for l in c['lods'] for n in l] + [0])
            scale = np.sqrt((r[:, [0, 1, 2]] ** 2 + r[:, [4, 5, 6]] ** 2 + r[:, [8, 9, 10]] ** 2).max(1))
            for one in c['cells']:
                a = one[4] - c['cells'][0][4]
                one[3] = round(one[3] + .2 + shapes * float(scale[a:a + one[5]].max()), 1)

    def save(self, near):
        self.reaches(self.big)
        near.astype(np.float32).tofile(self.file('heights.bin'))
        for b in self.busy:
            b.result()
        if self.rows:
            np.concatenate(self.rows).tofile(self.file('places.bin'))
        json.dump(self.told, open(self.file('places.json'), 'w'), separators=(',', ':'))
        for g, f in ((self.glb, 'land.glb'), (self.kinds, 'kinds.glb')):
            if g.j['meshes']:
                g.save(self.file(f))
                if not os.path.exists(self.file(f) + '.import'):
                    open(self.file(f) + '.import', 'w').write(GLB_IMPORT)
        print({k: v for k, v in self.tris.items() if not k.startswith(('near_', 'far_', 'far0_', 'far1_'))}, self.many, 'in crowds')


def wall(land, name, base, tops, push, green, first, paint='wall', wide=512., n=513, tol=lambda s, y: .8, far_v=1.32, dark=None):
    """a cliff as a table of its own that stands on its side: along it and up. base: a line (k, 2) that has the valley on its left, one point every metre,
    tops: how high its rim is over y = 0 at each of those metres. push(s, y): how far the rock stands out at places along and up it, green: the same for grass on ledges.
    first: the number of its first picture. Returns the pictures (n, n, 4), one for every `wide` metres. Over the rim it bends back and lies on the land behind"""
    from landkit import few, sky_seen
    out = []
    long = len(base) - 1
    along = unit(np.gradient(ndimage.gaussian_filter1d(base, 12, axis=0, mode='nearest'), axis=0))
    side = np.stack([along[:, 1], -along[:, 0]], 1)
    for i in range(int(round(long / wide))):
        s = i * wide + np.linspace(0, wide, n)
        k = np.clip(s, 0, long)
        top = np.interp(k, np.arange(long + 1), tops)
        v = np.linspace(0, far_v, n)[:, None]                  # 0 to 1: up to the rim, then back over it
        ss = np.broadcast_to(s[None], (n, n))
        y = np.minimum(v, 1) * top[None]
        over = np.maximum(v - 1, 0) * top[None]
        d = push(ss, y, top[None]) - over * 1.6
        y = y + over * .22
        t_ = np.broadcast_to(tol(ss, y), (n, n)).copy()
        vt, t = few(d, 1., t_)
        q = np.round((vt[:, [0, 2]] + .5) * (n - 1)).astype(int)
        a, b = q[:, 1], q[:, 0]
        px = lambda j: np.interp(k, np.arange(long + 1), j)
        bx, bz, ox, oz = px(base[:, 0]), px(base[:, 1]), px(side[:, 0]), px(side[:, 1])
        p = np.stack([bx[b] + ox[b] * d[a, b], y[a, b], bz[b] + oz[b] * d[a, b]], 1)
        o = np.stack([ox[b], 0 * ox[b], oz[b]], 1)
        w = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        if (w * o[t].mean(1)).sum() < 0:
            t = t[:, ::-1]
        gy_, gs = np.gradient(d)
        step_y = np.gradient(np.broadcast_to(y, (n, n)), axis=0) + 1e-3
        nn = unit(np.stack([-gs / (wide / (n - 1)), -gy_ / step_y, np.ones_like(d)], -1))
        # along in the shader is up x out
        flip = -1. if np.mean(along[:, 0] * -side[:, 1] + along[:, 1] * side[:, 0]) > 0 else 1.
        seen = sky_seen(d, wide, (1, 2, 4, 8, 16, 32))
        pic = np.stack([nn[..., 0] * flip * .5 + .5, nn[..., 1] * .5 + .5, np.clip(seen * 1.15 - .1, 0, 1), np.clip(green(ss, y, top[None], nn), 0, 1)], -1)
        out.append((np.clip(pic, 0, 1) * 255 + .5).astype(np.uint8))
        c = np.zeros((len(p), 4))
        c[:, 0] = (first + i) / 255
        c[:, 1:3] = 1
        c[:, 3] = np.clip(p[:, 1] - np.interp(k, np.arange(long + 1), land.floor_at(base + side * 9))[b], 0, 400) / 400
        half = p[t].mean(1)[:, 1] > 0
        t = t[half]
        u, back = np.unique(t, return_inverse=True)
        uv = np.stack([b / (n - 1), a / (n - 1)], 1)
        land.shape('%s_%d' % (name, i), p[u], o[u], back.reshape(-1, 3), paint, c[u], uv[u])
    return out


# ------------------------------------------------------------ a picture of a shape from the side, for far away
@njit(cache=True)
def _draw(v, a, t, w, h, out, deep, uv, there):
    for i in range(len(t)):
        p, q, r = v[t[i, 0]], v[t[i, 1]], v[t[i, 2]]
        area = (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
        if abs(area) < 1e-9:
            continue
        x0, x1 = max(int(min(p[0], q[0], r[0])), 0), min(int(max(p[0], q[0], r[0])) + 1, w - 1)
        y0, y1 = max(int(min(p[1], q[1], r[1])), 0), min(int(max(p[1], q[1], r[1])) + 1, h - 1)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                u = ((q[0] - x) * (r[1] - y) - (q[1] - y) * (r[0] - x)) / area
                s = ((r[0] - x) * (p[1] - y) - (r[1] - y) * (p[0] - x)) / area
                w_ = 1 - u - s
                if u < 0 or s < 0 or w_ < 0:
                    continue
                light = -1.
                if len(uv):                                    # a card: only where its picture has something
                    j = min(int((u * uv[t[i, 0], 0] + s * uv[t[i, 1], 0] + w_ * uv[t[i, 2], 0]) * there.shape[1]), there.shape[1] - 1)
                    m = min(int((u * uv[t[i, 0], 1] + s * uv[t[i, 1], 1] + w_ * uv[t[i, 2], 1]) * there.shape[0]), there.shape[0] - 1)
                    light = there[m, j]
                    if light < 0:
                        continue
                z = u * p[2] + s * q[2] + w_ * r[2]
                if z > deep[y, x]:
                    deep[y, x] = z
                    for k in range(a.shape[1]):
                        out[y, x, k] = u * a[t[i, 0], k] + s * a[t[i, 1], k] + w_ * a[t[i, 2], k]
                    if light >= 0:
                        out[y, x, 0] *= light


def sprite(parts, turn=0., dots=128, sheet=None):
    """parts: [(v, n, t, how much of the second stuff per corner[, uv: cards with holes in them])], a shape 1 m high and at most 1 m wide.
    sheet: the picture those cards have; how light it is goes into the second stuff. Returns (dots, dots, 4) for game/lands/sprite.gdshader"""
    there = np.zeros((1, 1))
    if sheet is not None:
        g = sheet[..., :3] @ [.3, .59, .11]
        most = np.percentile(g[sheet[..., 3] > 100], 92)
        there = np.where(sheet[..., 3] > 100, np.clip(g / most, 0, 1), -1.)
    k = 3
    out, deep = np.zeros((dots * k, dots * k, 4)), np.full((dots * k, dots * k), -1e9)
    c, s = np.cos(turn), np.sin(turn)
    for v, n, t, much, *uv in parts:
        r = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
        v, n = v @ r.T, n @ r.T
        q = np.stack([(v[:, 0] + .5) * dots * k, (1 - v[:, 1]) * dots * k, v[:, 2] * dots * k], 1)
        a = np.stack([much, n[:, 0] * .5 + .5, n[:, 1] * .5 + .5, np.ones(len(v))], 1)
        _draw(q, a, np.asarray(t, np.int64), dots * k, dots * k, out, deep, uv[0].astype(float) if uv else np.zeros((0, 2)), there)
    out[deep < -1e8] = 0
    out = out.reshape(dots, k, dots, k, 4)
    a = out[..., 3].sum((1, 3))
    c = out[..., :3].sum((1, 3)) / np.maximum(a, 1e-6)[..., None]
    alpha = a / k / k
    far, idx = ndimage.distance_transform_edt(alpha < .2, return_indices=True)      # colour goes on beyond the rim, so that small copies have no dark seam
    c = c[idx[0], idx[1]]
    return (np.clip(np.dstack([c, alpha]), 0, 1) * 255 + .5).astype(np.uint8)


def clump(singles, seed, many=9, high=.52, dots=128):
    """a small wood in one picture: `singles` side by side and behind each other"""
    g = np.random.default_rng(seed)
    out = np.zeros((dots, dots, 4), float)
    for k in range(many):
        s = singles[g.integers(len(singles))]
        q = high * g.uniform(.66, 1.) * (.86 + .14 * k / many)
        d = max(int(dots * q), 8)
        a = np.asarray(Image.fromarray(s).resize((d, d), Image.BOX)).astype(float)
        x, y = int((dots - d * .5) * (k * .618 % 1) - d * .25), dots - d - int(dots * .05 * (1 - k / many))
        for c in range(max(x, 0), min(x + d, dots)):
            m = a[:, c - x, 3] > 110
            out[y:y + d, c][m] = a[:, c - x][m]
            out[y:y + d, c, 3][m] = 255
    k = ndimage.distance_transform_edt(out[..., 3] < 100, return_distances=False, return_indices=True)
    out[..., :3] = out[..., :3][k[0], k[1]]
    return out.astype(np.uint8)

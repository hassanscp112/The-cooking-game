"""Puts a finished land into game/assets/lands/NAME/ : everything game/lands/land.gd reads."""
import json
import os
from concurrent.futures import ThreadPoolExecutor

import numpy as np
from numba import njit
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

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


SPREAD = np.array([(i / 6, j / 6, (6 - i - j) / 6) for i in range(7) for j in range(7 - i)])      # 28 places spread over a triangle


def low_cards(v, t):
    """the upright cards of a plant no higher than one's eyes as lines on the map: [((x, z), (x, z)), ...]"""
    v, t = np.asarray(v, float), np.asarray(t, int)
    if not len(t) or v[:, 1].max() > 2.3:
        return []
    on = coo_matrix((np.ones(3 * len(t)), (np.repeat(t[:, 0], 3), t.ravel())), shape=(len(v), len(v)))
    part = connected_components(on, directed=False)[1][t[:, 0]]
    lines = []
    for k in np.unique(part):
        u = t[part == k]
        q = v[np.unique(u)]
        n = np.cross(v[u[:, 1]] - v[u[:, 0]], v[u[:, 2]] - v[u[:, 0]]).sum(0)
        if len(q) > 12 or q[:, 1].min() > 1.5 or abs(n[1]) > .45 * np.linalg.norm(n) + 1e-9:
            continue
        flat = q[:, [0, 2]] - q[:, [0, 2]].mean(0)
        way = np.linalg.svd(flat)[2][0]
        s = flat @ way
        lines.append((q[:, [0, 2]].mean(0) + way * s.min(), q[:, [0, 2]].mean(0) + way * s.max()))
    return lines if len(lines) <= 14 else []                   # in a crown of many leaves no two stand out


@njit(cache=True)
def _cross(a, b, c, d, rim):
    """do the lines a to b and c to d go through each other, not near their ends"""
    ux, uz, wx, wz = b[0] - a[0], b[1] - a[1], d[0] - c[0], d[1] - c[1]
    det = ux * wz - uz * wx
    if abs(det) < .5 * np.sqrt((ux * ux + uz * uz) * (wx * wx + wz * wz)):
        return False
    s = ((c[0] - a[0]) * wz - (c[1] - a[1]) * wx) / det
    r = ((c[0] - a[0]) * uz - (c[1] - a[1]) * ux) / det
    return rim < s < 1 - rim and rim < r < 1 - rim


def cross_from_above(v, t):
    """places (x, z) where two upright cards of a plant no higher than one's eyes go through each other: whoever looks down on them sees a cross. A third one through the same place does
    not help, because the card that stands in line with the eye is not seen"""
    lines = low_cards(v, t)
    return [((a + b + c + e) / 4).round(2).tolist() for i, (a, b) in enumerate(lines) for c, e in lines[i + 1:] if _cross(a, b, c, e, .2)]


@njit(cache=True)
def _turn_apart(p, m, first, many, lines, turned, tries, room):
    """turns every plant until its cards cross none of those that stand already. p: feet, m: (x to x, z to x, x to z, z to z), its lines: first and how many. Returns the crossings before and after"""
    lo = np.array([p[:, 0].min(), p[:, 1].min()])
    w = int((p[:, 0].max() - lo[0]) / room) + 3
    deep = int((p[:, 1].max() - lo[1]) / room) + 3
    head = np.full(w * deep, -1)
    after = np.full(len(p), -1)
    here, there = np.zeros((14, 2, 2)), np.zeros((2, 2))
    before = left = 0
    for i in range(len(p)):
        cx, cz = int((p[i, 0] - lo[0]) / room) + 1, int((p[i, 1] - lo[1]) / room) + 1
        best, least = 0., 1 << 30
        for k in range(tries if turned[i] else 1):
            a = k * 2.399963
            c, s = np.cos(a), np.sin(a)
            for l in range(many[i]):
                for e in range(2):
                    x, z = lines[first[i] + l, e]
                    x, z = c * x + s * z, -s * x + c * z
                    here[l, e, 0], here[l, e, 1] = p[i, 0] + m[i, 0] * x + m[i, 1] * z, p[i, 1] + m[i, 2] * x + m[i, 3] * z
            bad = 0
            for gz in range(cz - 1, cz + 2):
                for gx in range(cx - 1, cx + 2):
                    j = head[gz * w + gx]
                    while j >= 0:
                        for q in range(many[j]):
                            for e in range(2):
                                x, z = lines[first[j] + q, e]
                                there[e, 0], there[e, 1] = p[j, 0] + m[j, 0] * x + m[j, 1] * z, p[j, 1] + m[j, 2] * x + m[j, 3] * z
                            for l in range(many[i]):
                                bad += _cross(here[l, 0], here[l, 1], there[0], there[1], .12)
                        j = after[j]
            if k == 0:
                before += bad
            if bad < least:
                best, least = a, bad
            if bad == 0:
                break
        left += least
        c, s = np.cos(best), np.sin(best)
        m0, m1, m2, m3 = m[i]
        m[i, 0], m[i, 1], m[i, 2], m[i, 3] = m0 * c - m1 * s, m0 * s + m1 * c, m2 * c - m3 * s, m2 * s + m3 * c
        turned[i] = best
        after[i] = head[cz * w + cx]
        head[cz * w + cx] = i
    return before, left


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
        self.low, self.free = {}, []                             # each small plant's cards seen from above; which crowds may be turned, see apart
        self.big = {}                                            # each shape: its lowest and highest point, how far it goes to the sides, how far its furthest point is from its foot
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
        if kind:
            self.low[name] = low_cards(v, t)
        if kind and cross_from_above(v, t):
            print('CROSS FROM ABOVE:', name, cross_from_above(v, t)[:3], '(plants.side_of sets cards so that they make none)')
        self.big[name] = tuple(map(float, (v[:, 1].min(), v[:, 1].max(), np.linalg.norm(v[:, [0, 2]], axis=1).max(), np.linalg.norm(v, axis=1).max())))

    def ground(self, far, near, tol_far, tol_near, must_near=None, pieces=(8, 6), gone=None, gone_far=None):
        """both tables of heights as few triangles, cut into square pieces that can be left out one by one. gone, gone_far: tables that are True where nobody can see
        the ground (inside a cliff; ask the rock itself, not its plan): no triangles there. Let the height of a cliff's upper edge go on under the rock, so that the jump lies in the hidden part"""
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
                inner = np.round(np.einsum('ki,tic->tkc', SPREAD, q[t].astype(float))).astype(int)      # its corners alone do not tell: the middle of a big one may lie open
                t = t[~ndimage.binary_erosion(off, border_value=1)[inner[..., 1], inner[..., 0]].all(1)]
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
        self.keep(far=far, near=near, lies_far=lies_far, lies_near=lies_near, top_far=far if top_far is None else top_far, top_near=near if top_near is None else top_near)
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

    def keep(self, **them):
        """LANDS_KEEP=FOLDER: the tables themselves, for whoever joins lands (world.py). Pictures and shapes are only made from them"""
        if os.environ.get('LANDS_KEEP'):
            os.makedirs(os.environ['LANDS_KEEP'], exist_ok=True)
            np.savez(os.path.join(os.environ['LANDS_KEEP'], self.name.replace('/', '_')), **{k: np.asarray(v, np.float32) for k, v in them.items()})

    def crowd(self, name, p, lods, until, size=1., yaw=None, lean=None, luck=None, sprite=None, paint=None, cell=32., seed=5, squash=1., rise=None, **more):
        """many of a kind. p: feet (n, 3), lods: for each fineness the names of its shapes, or 'sprite', until: metres each goes. sprite: its cell in the picture.
        rise: how much its own x runs uphill, for walls that follow the ground. more: goes to throng.gd as it is"""
        g = np.random.default_rng(seed)
        n = len(p)
        if n == 0:
            return
        size = np.broadcast_to(size, n)
        free = yaw is None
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
        self.free.append(free)

    def lone(self, name, where, lods, until):
        """one big thing that gets plainer further away. where: its middle (x, y, z), lods: [[(v, n, t, paint, c[, uv]), ...], ...] in the land's own places"""
        names = []
        for i, l in enumerate(lods):
            names.append([])
            for j, (v, n, t, paint, c, *uv) in enumerate(l):
                k = '%s_%d_%d' % (name, i, j)
                self.shape(k, np.asarray(v) - np.asarray(where), n, t, paint, c, uv[0] if uv else None, kind=True)
                names[-1].append(k)
        self.crowd(name, np.array([where], float), names, until, 1., 0., luck=np.array([[0, .5]]))
        self.crowds[-1]['cell'] = 0

    def apart(self, low, tries=16):
        """turns the small plants so that their cards do not cross their neighbours' either, seen from above. Only those whose builder did not say which way they look"""
        who = [(r, f, low[c['lods'][0][0]]) for c, r, f in zip(self.crowds, self.rows, self.free) if c['lods'] and len(c['lods'][0]) == 1 and low.get(c['lods'][0][0])]
        if not who:
            return
        k = np.concatenate([[0], np.cumsum([len(l) for _, _, l in who])])
        all_ = np.concatenate([r for r, _, _ in who])
        n = [len(r) for r, _, _ in who]
        m = all_[:, [0, 2, 8, 10]].astype(float)
        lines = np.concatenate([np.array(l, float) for _, _, l in who])
        a = np.repeat([float(f) for _, f, _ in who], n)
        size = np.sqrt((m ** 2).sum(1).max() / 2)
        got = _turn_apart(all_[:, [3, 11]].astype(float), m, np.repeat(k[:-1], n), np.repeat(np.diff(k), n), lines, a, tries, 2 * size * max(.3, float(np.linalg.norm(lines, axis=-1).max())))
        c, s = np.cos(a)[:, None], np.sin(a)[:, None]
        x, z = all_[:, [0, 4, 8]].copy(), all_[:, [2, 6, 10]].copy()
        all_[:, [0, 4, 8]], all_[:, [2, 6, 10]] = x * c - z * s, x * s + z * c
        for (r, _, _), i in zip(who, np.cumsum([0] + n)):
            r[:] = all_[i:i + len(r)]
        print('crossings among %d small plants, seen from above: %d, now %d' % (len(a), *got))

    def reaches(self, big):
        """how much room each square of a crowd takes: its feet, and what stands on them. A hall must not go when its middle lies behind one's back, and a wood of tall trees beside one must not
        come because it is tall: so how thick it is and how tall are kept apart"""
        for c, r in zip(self.crowds, self.rows):
            shapes = np.array([(0, 1, .6, 1.2) if n == 'sprite' else big[n] for l in c['lods'] for n in l] or [(0, 0, 0, 0)])
            scale = np.sqrt((r[:, [0, 1, 2]] ** 2 + r[:, [4, 5, 6]] ** 2 + r[:, [8, 9, 10]] ** 2).max(1))
            ends = r[None][:, :, [3, 7, 11]] + np.array([shapes[:, 0].min(), shapes[:, 1].max()])[:, None, None] * r[None][:, :, [1, 5, 9]]
            side = shapes[:, 2].max() * scale
            for one in c['cells']:
                a = one[4] - c['cells'][0][4]
                i = slice(a, a + one[5])
                if not c['cell']:                              # a lone thing gets plainer by how far one is from this ball
                    one[3] = round(one[3] + .2 + float(shapes[:, 3].max() * scale[i].max()), 1)
                    continue
                low, top = ends[:, i, 1].min(), ends[:, i, 1].max()
                thick = (np.linalg.norm(ends[:, i][:, :, [0, 2]] - [one[0], one[2]], axis=-1) + side[i]).max()
                far = np.hypot(np.linalg.norm(ends[:, i][:, :, [0, 2]] - [one[0], one[2]], axis=-1) + side[i], ends[:, i, 1] - (low + top) / 2).max()
                one[3] = round(float(far) + .2, 1)             # the ball round them, from halfway up
                one += [round(float(low + top) / 2 - one[1], 1), round(float(thick) + .2, 1), round(float(top - low) / 2 + .2, 1)]

    def save(self, near):
        self.apart(self.low)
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

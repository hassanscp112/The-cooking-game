"""Many squares of land side by side, 512 m each, with one far land round them all: everything game/lands/country.gd reads.
Everything is asked at places of the whole (x, z in metres), never at places of a square, so that two squares have the same answer where they meet.
A square's tables go on for HALO points over its edges, so that what is soft, bright or shady there is right, too; `inner` cuts them to size.

    c = Country('border', [(-1, 0, 'snow'), (0, 0, 'border')], lands=['snow', 'green'])       # x, z, look: the square from 512 x to 512 (x + 1)
    p = c.table()                       places of the far table
    for s in c.squares: q = c.places(s) places of a square's table;  c.fine(far, q)  the far table, as fine as that
    sow(box, gap, thick, seed)          places with room between them, the same ones whoever asks
    plot = c.plot(s); plot.ground(...); plot.pictures(...); plot.crowd(...); plot.done(near)
    c.ground(...); c.pictures(...); c.trees(...); c.light(...); c.done(far)"""
import json
import os
import shutil

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree

from landbuild import GAME, GLB_IMPORT, Land
from landkit import CELL_NEAR, FAR, N, NEAR, few, shade_pictures, shade_top, sky_seen, slope_picture, table

HALO = 128
ENDS = 480.                                                    # beyond this far trees are clumps. The single ones go 6 m further, because both may be sorted a few frames apart
PIECE = (N - 1) // 8                                          # points of the far table along a square, if it is 4096 m wide
inner = lambda a: a[HALO:-HALO, HALO:-HALO]
WIDE = NEAR * (N - 1 + 2 * HALO) / (N - 1)                      # how wide a square's table is with its halo


def _dice(i, j, k):
    """four numbers from 0 to 1 for each place of an endless table"""
    h = (i.astype(np.int64) * 374761393 + j.astype(np.int64) * 668265263 + k * 974634777) & 0xffffffff
    out = []
    for _ in range(4):
        h = ((h ^ (h >> 13)) * 1274126177 + 1013904223) & 0xffffffff
        h = h ^ (h >> 16)
        out.append((h & 0xffffff) / 0x1000000)
    return out


def sow(box, gap, thick, seed, least=None, most=None):
    """places (x, z) in box (x0, z0, x1, z1) that lie at least gap metres apart (a number or gap(places)); thick(places): 0 to 1, how likely something grows there.
    Every place on the land has one answer, whichever box it is asked for. least, most: of gap"""
    least, most = least or gap, most or gap
    c, pad = least * .8, most * 4
    i, j = np.meshgrid(np.arange(np.floor((box[0] - pad) / c), np.ceil((box[2] + pad) / c)), np.arange(np.floor((box[1] - pad) / c), np.ceil((box[3] + pad) / c)))
    a, b, luck, first = _dice(i.ravel(), j.ravel(), seed)
    p = np.stack([(i.ravel() + a) * c, (j.ravel() + b) * c], 1)
    m = luck < thick(p)
    p, first = p[m], first[m]
    if not len(p):
        return p
    r = gap(p) if callable(gap) else np.full(len(p), float(gap))
    t = cKDTree(p).query_pairs(most, output_type='ndarray')
    t = t[np.linalg.norm(p[t[:, 0]] - p[t[:, 1]], axis=1) < np.maximum(r[t[:, 0]], r[t[:, 1]])]
    keep, open_ = np.zeros(len(p), bool), np.ones(len(p), bool)
    while len(t):                                              # whoever comes first among its neighbours stays, and they go
        lose = np.where(first[t[:, 0]] < first[t[:, 1]], t[:, 1], t[:, 0])
        beaten = np.zeros(len(p), bool)
        beaten[lose] = True
        won = open_ & ~beaten
        keep |= won
        gone = np.zeros(len(p), bool)
        gone[t[won[t[:, 0]], 1]] = gone[t[won[t[:, 1]], 0]] = True
        open_ &= ~won & ~gone
        t = t[open_[t[:, 0]] & open_[t[:, 1]]]
    keep |= open_
    return p[keep & (p[:, 0] >= box[0]) & (p[:, 0] < box[2]) & (p[:, 1] >= box[1]) & (p[:, 1] < box[3])]


def way_far(line):
    """how far places are from a way, much quicker than landkit.line_far for a long one. line: a point every metre or so"""
    t = cKDTree(line)

    def far(p):
        p = np.asarray(p, float)
        q = p.reshape(-1, 2)
        d, k = t.query(q, workers=-1)
        for a, b in ((np.maximum(k - 1, 0), k), (k, np.minimum(k + 1, len(line) - 1))):
            s = line[b] - line[a]
            u = np.clip(((q - line[a]) * s).sum(1) / np.maximum((s * s).sum(1), 1e-9), 0, 1)
            d = np.minimum(d, np.linalg.norm(q - line[a] - s * u[:, None], axis=1))
        return d.reshape(p.shape[:-1])
    return far


def at(h, p, middle=(0., 0.), wide=WIDE):
    """a table's value at places (.., 2)"""
    q = ((np.asarray(p, float) - middle) / wide + .5) * (h.shape[0] - 1)
    return ndimage.map_coordinates(h, [q[..., 1], q[..., 0]], order=1, mode='nearest')


def skirt(v, t, on, deep):
    """a strip that hangs down along the edge, so that no crack shows where two pieces meet that were made plain in different ways. on(v): which corners lie on the edge (k, sides)"""
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]])
    o = on(v)
    e = e[(o[e[:, 0]] & o[e[:, 1]]).any(1)]
    k, back = np.unique(e, return_inverse=True)
    back = back.reshape(-1, 2)
    low = v[k] - [0, deep, 0]
    n = len(v)
    a, b, a2, b2 = e[:, 0], e[:, 1], back[:, 0] + n, back[:, 1] + n
    return np.concatenate([v, low]), np.concatenate([t, np.stack([b, a, a2], 1), np.stack([b, a2, b2], 1)]), k


def same_edge(h, tol=.05):
    """a square's four edges are straight between points that only the edge itself decides. The neighbour has the same edge and so gets the same points: no step between them, which the ink
    would draw as a thin line over the ground. Gives the heights and those points"""
    h, must = h.copy(), np.zeros(h.shape, bool)
    n = len(h)
    for side, keep in ((h[0], must[0]), (h[-1], must[-1]), (h[:, 0], must[:, 0]), (h[:, -1], must[:, -1])):
        need = np.zeros(n, bool)
        need[[0, -1]] = True
        s = 2
        while s < n:                                       # the halves of halves in which `few` cuts, the smallest first
            mid = np.arange(s // 2, n, s)
            need[mid] = np.abs(side[mid] - (side[mid - s // 2] + side[mid + s // 2]) / 2) > tol
            if s > 2:
                need[mid] |= need[mid - s // 4] | need[mid + s // 4]
            s *= 2
        side[:] = np.interp(np.arange(n), np.flatnonzero(need), side[need])
        keep |= need
    return h, must


class Plot(Land):
    def __init__(self, country, s):
        self.country, self.square = country, s
        super().__init__('%s/%d_%d' % (country.name, s[0], s[1]))
        self.middle = country.middle(s)
        self.told = dict(crowds=self.crowds)

    def ground(self, near, tol, pieces=4, must=None):
        """near: with its halo. tol: a table without one, or a number"""
        h, m = same_edge(inner(near))
        if must is not None:
            m |= must
        k = (N - 1) // pieces
        m[::k, ::32] = m[::32, ::k] = True
        v, t = few(h, NEAR, tol, m)
        c = ((v[t][:, :, [0, 2]].mean(1) / NEAR + .5) * pieces).astype(int).clip(0, pieces - 1)
        edge = lambda v: np.stack([v[:, 0] <= -NEAR / 2 + .01, v[:, 0] >= NEAR / 2 - .01, v[:, 2] <= -NEAR / 2 + .01, v[:, 2] >= NEAR / 2 - .01], 1)
        for i in range(pieces * pieces):
            u, back = np.unique(t[(c[:, 0] + c[:, 1] * pieces) == i], return_inverse=True)
            w, f, _ = skirt(v[u], back.reshape(-1, 3), edge, .8)
            self.shape('near_%d' % i, w + [self.middle[0], 0, self.middle[1]], np.tile([0, 1., 0], (len(w), 1)), f, 'near')
        self.tris['near'] = len(t)

    def pictures(self, near, lies, top, far_top, dark=1.):
        """near, lies, top (heights with trees and rocks on them): all with their halo. far_top: the far table with everything on it, for the shade that comes from further away"""
        seen = sky_seen(near, WIDE) * (.25 + .75 * np.clip(sky_seen(top, WIDE, (2, 4, 8, 16)) + (top > near + .3) * .5, 0, 1)) * dark
        self.picture('near_faces.png', inner(slope_picture(near, WIDE, seen)))
        self.picture('near_lies.png', (np.clip(inner(lies), 0, 1) * 255 + .5).astype(np.uint8))
        wide = self.country.wide
        out = far_top.copy()
        p = self.country.table()
        out[(np.abs(p - self.middle) < WIDE / 2 - 2).all(-1)] = -1000
        q = self.country.places(self.square)

        def beyond(to):
            return at(shade_top(out, wide, to, 2500.) + out, q, wide=wide)
        for k, s in zip('ab', shade_pictures(top, WIDE, .5, near, beyond)):
            self.picture('shade_near_%s.png' % k, inner(s))

    def done(self, near):
        self.apart(self.country.low)
        self.reaches(self.country.big)
        inner(near).astype(np.float32).tofile(self.file('heights.bin'))
        for b in self.busy:
            b.result()
        np.concatenate(self.rows).tofile(self.file('places.bin'))
        json.dump(self.told, open(self.file('places.json'), 'w'), separators=(',', ':'))
        self.glb.save(self.file('land.glb'))
        if not os.path.exists(self.file('land.glb.import')):
            open(self.file('land.glb.import'), 'w').write(GLB_IMPORT)
        return dict(near=self.tris['near'], things=self.many)


class Country(Land):
    def __init__(self, name, squares, lands, look, wide=FAR):
        """look: whose paints the far land and the far trees have (marked `everywhere`). lands: whose light there is, in the order in which one turns into the other"""
        super().__init__(name)
        self.squares, self.wide = squares, wide
        self.told = dict(squares=[list(s) for s in squares], lands=lands, look=look, wide=wide, crowds=self.crowds)
        for f in os.listdir(self.where):                       # squares that are no more
            if os.path.isdir(self.file(f)) and f not in ['%d_%d' % s[:2] for s in squares] and os.path.exists(self.file(f + '/near_lies.png')):
                shutil.rmtree(self.file(f))

    def middle(self, s):
        return np.array([(s[0] + .5) * NEAR, (s[1] + .5) * NEAR])

    def box(self, s):
        return s[0] * NEAR, s[1] * NEAR, (s[0] + 1) * NEAR, (s[1] + 1) * NEAR

    def table(self):
        return table(self.wide)

    def places(self, s):
        return table(WIDE, N + 2 * HALO) + self.middle(s)

    def fine(self, h, q):
        """the far table at the places of a square, soft between its points"""
        k = ((q / self.wide) + .5) * (N - 1)
        return ndimage.map_coordinates(h, [k[..., 1], k[..., 0]], order=3, mode='nearest')

    def off(self, p):
        """how far a place is from the nearest square"""
        return np.min([np.linalg.norm(np.maximum(np.abs(p - self.middle(s)) - NEAR / 2, 0), axis=-1) for s in self.squares], 0)

    def plot(self, s):
        return Plot(self, s)

    def ground(self, far, fine=1.2, plain=4., grows=(.005, .012)):
        """the whole far land twice, cut into squares: fine for those one is not far from, plain for the others"""
        off = self.off(self.table())
        k = int(NEAR / (self.wide / (N - 1)))
        many = (N - 1) // k
        a = np.linspace(-self.wide / 2, self.wide / 2, many + 1)
        for j, (tol, g) in enumerate(zip((fine, plain), grows)):
            m = np.zeros((N, N), bool)
            m[::k, ::k // 8] = m[::k // 8, ::k] = True
            v, t = few(far, self.wide, tol + g * off, m)
            c = ((v[t][:, :, [0, 2]].mean(1) / self.wide + .5) * many).astype(int).clip(0, many - 1)
            for i in range(many * many):
                x, z = i % many, i // many
                u, back = np.unique(t[(c[:, 0] == x) & (c[:, 1] == z)], return_inverse=True)
                edge = lambda v: np.stack([np.abs(v[:, 0] - a[x]) < .01, np.abs(v[:, 0] - a[x + 1]) < .01, np.abs(v[:, 2] - a[z]) < .01, np.abs(v[:, 2] - a[z + 1]) < .01], 1)
                w, f, _ = skirt(v[u], back.reshape(-1, 3), edge, 6. + 10 * j)
                self.shape('far%d_%d_%d' % (j, x - many // 2, z - many // 2), w, np.tile([0, 1., 0], (len(w), 1)), f, 'far')
            self.tris['far%d' % j] = len(t)

    def pictures(self, far, colour, wood, top):
        """colour (N, N, 3): what the ground looks like from far away, wood: how much of it is trees, top: heights with trees on them"""
        seen = sky_seen(far, self.wide) * (.25 + .75 * np.clip(sky_seen(top, self.wide, (2, 4, 8, 16)) + (top > far + .3) * .5, 0, 1))
        self.picture('far_faces.png', slope_picture(far, self.wide, seen))
        self.picture('far_colours.png', (np.clip(np.dstack([np.sqrt(np.clip(colour, 0, 1)), wood]), 0, 1) * 255 + .5).astype(np.uint8))
        for k, s in zip('ab', shade_pictures(top, self.wide, .7, far)):
            self.picture('shade_far_%s.png' % k, s)

    def trees(self, single, clumps):
        """what stands on the far land as pictures. single, clumps: (feet, size, sprite cell). The first are the very trees of the squares, so that nothing changes when a square comes;
        beyond ENDS metres the clumps take over, also from the squares: a square's own far trees need `ends=ENDS + 6`"""
        self.crowd('far_single', single[0], [['sprite']], [ENDS + 6], single[1], 0., sprite=single[2], paint='far_trees', cell=128, gives_way=True)
        self.crowd('far_clumps', clumps[0], [[], ['sprite']], [ENDS, 9000], clumps[1], 0., sprite=clumps[2], paint='far_trees', cell=128)

    def light(self, shares):
        """how much each place of the far table belongs to each land's light: (lands, N, N), 0 to 1"""
        np.stack([(np.clip(s[::8, ::8], 0, 1) * 255 + .5).astype(np.uint8) for s in shares]).tofile(self.file('whose.bin'))

    def steps(self):
        """neighbours must have the same heights where they meet, or the ink draws a line there"""
        h = {tuple(s[:2]): np.fromfile(self.file('%d_%d/heights.bin' % tuple(s[:2])), np.float32).reshape(N, N) for s in self.squares}
        for (x, z), a in h.items():
            for to, mine, theirs in (((x + 1, z), a[:, -1], lambda b: b[:, 0]), ((x, z + 1), a[-1], lambda b: b[0])):
                if to in h and np.abs(mine - theirs(h[to])).max() > .01:
                    print('STEP OF %.2f m between the squares %s and %s' % (np.abs(mine - theirs(h[to])).max(), (x, z), to))

    def done(self, far):
        super().save(far)
        self.steps()
        json.dump(self.told, open(self.file('country.json'), 'w'), separators=(',', ':'))
        if os.path.exists(self.file('places.json')):
            os.remove(self.file('places.json'))


def means():
    """what each shared tile looks like from far away"""
    p = np.asarray(Image.open(os.path.join(GAME, 'tiles.png')).convert('RGB')).astype(float) / 255
    return p.reshape(-1, p.shape[1] * p.shape[1], 3).mean(1)

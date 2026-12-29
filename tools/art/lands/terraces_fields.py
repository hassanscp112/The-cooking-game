"""Terraced fields out of any hillside: every field lies level and is dug into the slope, with a low bank of mud before it that keeps the water in.
Give it the hillside as a table of heights and where there shall be fields. It gives the banks and the water as shapes and the true heights with all the steps in them."""
import mapbox_earcut
import numpy as np
import shapely
from numba import njit
from scipy import ndimage
from scipy.spatial import cKDTree
from skimage import measure

from landkit import CELL_NEAR, NEAR, N, at, noise, step, table, unit

BUND = .27                                                    # how high a bank stands over the water


@njit(cache=True)
def _plain(p, tol):
    """leaves out points that lie on the way anyway (Douglas and Peucker), with its own tolerance at every point"""
    n = len(p)
    keep = np.zeros(n, np.bool_)
    keep[0] = keep[-1] = True
    stack = [(0, n - 1)]
    while stack:
        a, b = stack.pop()
        if b - a < 2:
            continue
        dx, dy = p[b, 0] - p[a, 0], p[b, 1] - p[a, 1]
        l = np.sqrt(dx * dx + dy * dy)
        most, k = 0., -1
        for i in range(a + 1, b):
            ex, ey = p[i, 0] - p[a, 0], p[i, 1] - p[a, 1]
            d = abs(ex * dy - ey * dx) / l if l > 1e-6 else np.sqrt(ex * ex + ey * ey)
            d /= tol[i]
            if d > most:
                most, k = d, i
        if most > 1.:
            keep[k] = True
            stack.append((a, k))
            stack.append((k, b))
    return keep


def rings_of(s, high):
    """the lines at one height, closed, in metres"""
    a = np.pad(s, 1, constant_values=-1e3)
    return [np.clip((c[:, ::-1] - 1) * CELL_NEAR - NEAR / 2, -NEAR / 2, NEAR / 2) for c in measure.find_contours(a, high)]


def region(s, high):
    p = shapely.Polygon()
    for c in rings_of(s, high):
        if len(c) > 5:
            p = p.symmetric_difference(shapely.make_valid(shapely.Polygon(c)))
    return p


def ear(poly):
    """a flat piece as triangles"""
    p = [np.asarray(poly.exterior.coords)[:-1]] + [np.asarray(r.coords)[:-1] for r in poly.interiors]
    v = np.concatenate(p)
    return v, mapbox_earcut.triangulate_float64(v, np.cumsum([len(x) for x in p]).astype(np.uint32)).reshape(-1, 3)


class Fields:
    def __init__(self, s, inside, seed=4, low=None, tall=(.85, 1.65), close=None, long=34., tall_at=None):
        """s: the hillside (near table), inside: how many metres from the edge of the fields' land (> 0 in it), close: how far each spot is from where people walk"""
        self.s, self.inside, self.close = s, inside, close
        g = self.g = np.random.default_rng(seed)
        h = [float(s[inside > 0].min()) if low is None else low]
        while h[-1] < s.max():
            h.append(h[-1] + g.uniform(*tall) * (tall_at(h[-1]) if tall_at else 1.))
        self.h = np.array(h)
        gz, gx = np.gradient(ndimage.gaussian_filter(s, 1.5), CELL_NEAR)
        self.down = unit(np.stack([-gx, -gz], -1))
        self.steep = np.maximum(np.hypot(gx, gz), .03)
        k = np.clip(np.searchsorted(self.h, s, 'right') - 1, 0, len(h) - 2)
        self.k = k
        self.out = (s - self.h[k]) / self.steep               # metres to the field's outer edge, and to the next one up
        self.up = (self.h[k + 1] - s) / self.steep
        self.water = self.h[k]
        self.long = long
        self._cut_across()

    # -------------------------------------------------- where one field ends and the next on the same step begins
    def _cut_across(self):
        g = self.g
        m = shapely.unary_union([shapely.make_valid(shapely.Polygon(c)) for c in rings_of(np.where(self.inside > -.5, 1., 0.), .5) if len(c) > 5]) if (self.inside > -.5).any() else shapely.Polygon()
        self.where = shapely.box(-NEAR / 2, -NEAR / 2, NEAR / 2, NEAR / 2).intersection(m)
        for c in rings_of(np.where(self.inside > -.5, 0., 1.)[1:-1, 1:-1], .5) if False else []:
            pass
        near_tol = .15
        regs = [region(self.s, h).simplify(near_tol) for h in self.h]
        self.pieces, lines = [], []
        for k in range(len(self.h) - 1):
            ring = shapely.make_valid(regs[k].buffer(-.42).difference(regs[k + 1].buffer(.05)).intersection(self.where))
            if ring.is_empty or ring.area < 4:
                continue
            many = max(int(ring.length / 2 / self.long), 1)
            b = ring.bounds
            pts = []
            for part in shapely.get_parts(ring):
                if part.geom_type != 'Polygon' or part.area < 3:
                    continue
                l = part.exterior.length
                a = g.uniform(0, self.long)
                while a < l:                                    # places along its outer edge, never evenly
                    pts.append(part.exterior.interpolate(a).coords[0])
                    a += self.long * g.uniform(.55, 1.9)
            if len(pts) < 2:
                cells = [ring]
            else:
                pts = np.array(pts)
                pts = pts[_far_apart(pts, self.long * .5)]
                cells = [ring] if len(pts) < 2 else [c.intersection(ring) for c in shapely.get_parts(shapely.voronoi_polygons(shapely.MultiPoint(pts), extend_to=ring))]
                if len(pts) > 1:
                    e = shapely.voronoi_polygons(shapely.MultiPoint(pts), extend_to=ring, only_edges=True).intersection(ring)
                    for x in shapely.get_parts(shapely.line_merge(e) if e.geom_type == 'MultiLineString' else e):
                        if x.geom_type == 'LineString' and .8 < x.length < 60:
                            lines.append((k, np.asarray(x.coords)))
            for c in cells:
                for part in shapely.get_parts(c):
                    if part.geom_type == 'Polygon' and part.area > 2:
                        self.pieces.append((k, part))
        self.lines = lines
        pts = np.concatenate([np.stack([np.interp(t, [0, 1], l[:, i]) for i in (0, 1)], 1) for _, x in lines for l in zip(x[:-1], x[1:]) for l in [np.array(l)] for t in [np.linspace(0, 1, max(int(np.linalg.norm(l[1] - l[0]) / .3), 2))]])
        q = table(NEAR)
        self.across = np.minimum(cKDTree(pts).query(q.reshape(-1, 2), distance_upper_bound=12.)[0], 12.).reshape(N, N)

    # -------------------------------------------------- the true heights
    def heights(self, ground):
        """the steps cut into the ground around them"""
        y = self.water - .16
        bank = step(1.0, .55, self.out)
        cross = step(.62, .25, self.across)
        y = np.maximum(y, self.water - .16 + (BUND + .13) * np.maximum(bank, cross))
        y = y + (self.h[self.k + 1] + BUND - y) * step(.45, .05, self.up) * .85
        on = step(.1, .7, self.inside)
        return np.where(self.inside > .7, y, ground * (1 - on) + np.minimum(y, ground + .3) * on)

    def edge(self):
        """how far each spot is from the nearest bank, in metres"""
        return np.minimum(np.minimum(self.out - .6, self.up - .2), self.across - .4)

    # -------------------------------------------------- banks
    def banks(self, colour, tol, fine=26., mid=80.):
        """strips along every edge. colour(p (n, 3), how far down the bank 0..1, inside) -> corner colours. Gives v, n, c, t"""
        V, C, T, k0 = [], [], [], 0

        def strip(line, nrm, prof, base):
            """prof: (m, 2) or (points, m, 2): outwards and up"""
            nonlocal k0
            m = prof.shape[-2]
            prof = np.broadcast_to(prof, (len(line), m, 2))
            v = np.empty((len(line), m, 3))
            v[..., 0] = line[:, None, 0] + nrm[:, None, 0] * prof[..., 0]
            v[..., 2] = line[:, None, 1] + nrm[:, None, 1] * prof[..., 0]
            v[..., 1] = np.asarray(base)[..., None] + prof[..., 1] if np.ndim(base) else base + prof[..., 1]
            i = np.arange((len(line) - 1) * m).reshape(-1, m)[:, :-1].ravel()
            t = np.concatenate([np.stack([i, i + 1, i + m + 1], 1), np.stack([i, i + m + 1, i + m], 1)])
            w = np.cross(v.reshape(-1, 3)[t[:, 1]] - v.reshape(-1, 3)[t[:, 0]], v.reshape(-1, 3)[t[:, 2]] - v.reshape(-1, 3)[t[:, 0]])
            if w[:, 1].sum() < 0:
                t = t[:, ::-1]
            V.append(v.reshape(-1, 3))
            C.append(np.tile(np.linspace(0, 1, m), len(line)))
            T.append(t + k0)
            k0 += len(line) * m
        low = np.concatenate([[self.h[0] - 1.2], self.h[:-1]])
        for k in range(len(self.h) - 1):
            for c in rings_of(self.s, self.h[k]):
                c = c[(np.abs(c) < NEAR / 2 - .01).all(1)] if (np.abs(c) >= NEAR / 2 - .01).any() else c
                if len(c) < 6:
                    continue
                on = at(self.inside, c, NEAR) > -1.2
                on[1:] &= np.linalg.norm(np.diff(c, axis=0), axis=1) < 3
                on = ndimage.binary_opening(on, iterations=2) if len(on) > 8 else on
                lab, many = ndimage.label(on)
                for i in range(1, many + 1):
                    p = c[lab == i]
                    if len(p) < 5:
                        continue
                    d = at(self.close, p, NEAR)
                    p = p[_plain(p, tol(d))]
                    p = _no_long(p, np.clip(at(self.close, p, NEAR) * .09, 1.6, 9.))
                    d = at(self.close, p, NEAR)
                    nrm = unit(np.stack([at(self.down[..., 0], p, NEAR), at(self.down[..., 1], p, NEAR)], 1))
                    t_ = np.gradient(p, axis=0)
                    q = unit(np.stack([-t_[:, 1], t_[:, 0]], 1))
                    q = q * np.sign((q * nrm).sum(1) + 1e-9)[:, None]
                    fade = step(-1.0, .6, at(self.inside, p, NEAR))
                    a = noise(p, 3.4, 60 + k, 2) * step(70, 30, d)
                    b = noise(p, 2.1, 61 + k, 2) * step(70, 30, d)
                    drop = self.h[k] - low[k]
                    one = np.ones(len(p))
                    y1 = BUND * fade * (1 + .35 * b) - .5 * (1 - fade)
                    full = np.stack([np.stack([-1.05 + .25 * a, -.20 * one], -1), np.stack([-.74 + .22 * a, y1 * .55], -1), np.stack([-.42 + .10 * b, y1], -1), np.stack([-.06 + .08 * b, y1 * .9], -1),
                                     np.stack([.12 * drop + .10 * a, -.45 * drop * one], -1), np.stack([.26 * drop + .14 * b + .08, -(drop + .22) * one], -1)], 1)
                    lod = np.where(d < fine, 0, np.where(d < mid, 1, 2))
                    lod = ndimage.minimum_filter1d(lod, 3)
                    start = 0
                    while start < len(p) - 1:
                        end = start + 1
                        while end < len(p) - 1 and lod[end] == lod[start]:
                            end += 1
                        w = slice(start, end + 1)
                        strip(p[w], q[w], full[w] if lod[start] == 0 else full[w][:, [0, 2, 3, 5]] if lod[start] == 1 else full[w][:, [1, 3, 5]], self.h[k])
                        start = end
        for k, l in self.lines:                                # the low banks across
            d = at(self.close, l.mean(0)[None], NEAR)[0]
            e = unit(l[-1] - l[0])
            l = l + 0.
            l[0] -= e * .5
            l[-1] += e * .5
            q = np.tile([-e[1], e[0]], (len(l), 1))
            if d < fine * 1.6:
                m = max(int(np.linalg.norm(l[-1] - l[0]) / 1.2), 2)
                l = np.stack([np.linspace(l[0, i], l[-1, i], m) for i in (0, 1)], 1)
                a, b = noise(l, 2.4, 70, 2), noise(l, 2.4, 71, 2)
                l = l + np.array([-e[1], e[0]]) * (.35 * a)[:, None]
                q = np.tile([-e[1], e[0]], (m, 1))
                strip(l, q, np.stack([np.stack([x + s_ * .1 * b, y * (1 + .3 * a)], -1) for x, y, s_ in ((-.62, -.18, 1), (-.26, .19, -1), (.24, .20, 1), (.62, -.18, -1))], 1), self.h[k])
            else:
                strip(l, q, np.array([[-.5, -.12], [0, .24], [.5, -.12]]) if d < mid else np.array([[-.5, -.12], [0, .24], [.5, -.12]]), self.h[k])
        v, r, t = np.concatenate(V), np.concatenate(C), np.concatenate(T)
        n = np.zeros_like(v)
        w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        for i in range(3):
            np.add.at(n, t[:, i], w)
        n = unit(n)
        return v, n, colour(v, n, r), t

    # -------------------------------------------------- the water itself
    def pools(self, kind):
        """level pieces of water. kind(middle, area, level number, luck) -> what grows in it, 0 to 3. Gives v, n, c, t and the list of fields"""
        V, C, T, told, k0 = [], [], [], [], 0
        for k, p in self.pieces:
            mid = p.representative_point().coords[0]
            d = at(self.close, np.array([mid]), NEAR)[0]
            q = p.simplify(np.clip(d * .003, .03, .35))
            if q.is_empty or q.geom_type != 'Polygon':
                q = p
            v, t = ear(q)
            if not len(t):
                continue
            luck = self.g.random()
            what = kind(np.array(mid), p.area, k, luck)
            dn = np.array([at(self.down[..., i], np.array([mid]), NEAR)[0] for i in (0, 1)])
            row = (np.arctan2(dn[0], -dn[1]) / np.pi) % 1.          # rows of plants run along the slope
            V.append(np.column_stack([v[:, 0], np.full(len(v), self.h[k]), v[:, 1]]))
            C.append(np.tile([(what + .5) / 4, luck, row, 1.], (len(v), 1)))
            a, b, c = (V[-1][t[:, i]] for i in range(3))
            t = np.where((np.cross(b - a, c - a)[:, 1] < 0)[:, None], t[:, ::-1], t)
            T.append(t + k0)
            k0 += len(v)
            told.append(dict(k=k, y=self.h[k], p=p, what=what, luck=luck, row=row, mid=np.array(mid)))
        v = np.concatenate(V)
        return v, np.tile([0, 1., 0], (len(v), 1)), np.concatenate(C), np.concatenate(T), told


def _no_long(p, most):
    """no piece of a line longer than that"""
    out = []
    for i in range(len(p) - 1):
        m = max(int(np.ceil(np.linalg.norm(p[i + 1] - p[i]) / most[i])), 1)
        out.append(p[i] + (p[i + 1] - p[i]) * (np.arange(m) / m)[:, None])
    return np.concatenate(out + [p[-1:]])


def _far_apart(p, least):
    keep = []
    for i, a in enumerate(p):
        if all(np.hypot(*(a - p[j])) >= least for j in keep):
            keep.append(i)
    return np.array(keep, int)

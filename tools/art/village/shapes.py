"""What the village's houses are put together from: walls with openings, hoods of straw, boards, stone. Metres, Y up, in the house's own frame."""
import numpy as np
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator

import plan as at
from kit import Shape, step, tube, unit

TILES = ('straw', 'plaster', 'field', 'wood', 'beam', 'cobble', 'earth', 'grass', 'iron', 'copper', 'cloth', 'glow', 'bark', 'moss', 'pale', 'stone', 'green', 'blue', 'end', 'wicker', 'fleece', 'clay', 'sack', 'reed', 'ends', 'hay')      # one below the other, game/village/village.gd knows them in this order
DYES = ('', 'red', 'ochre', 'blue', 'sage', 'pumpkin', 'cream', 'mauve', 'leaf', 'cabbage', 'onion', 'dark', 'char', 'brown', 'snow', 'room')      # what a thing is dyed or painted with, DYES in village.gdshader. room: a window, dark when its people sleep
ONE = np.array([1., 0., 0., 0.])
PLAIN = [False]                                                  # True: a house as one sees it from far away, without all the small things. The builder makes both


def wears(a, b=None, c=None):
    """three tiles: the first, the one the second corner colour brings, the one the third brings. 'cloth:red': dyed"""
    a, _, dye = a.partition(':')
    return [TILES.index(a) + 32 * TILES.index(b or a), DYES.index(dye) + 16 * TILES.index(c or a)]      # small numbers: the engine keeps them in 16 bits


class Pile:
    """a thing out of many stuffs: one Shape for each"""

    def __init__(self):
        self.of = {}
        self.lamps = []                                              # [place, how strong]: what gives warm light at night
        self.stops = []                                              # what feet run into: [place on its foot, radius, how high its top is or None] or a low thing one climbs over: [end, end, radius]
        self.smoke = []                                              # [mouth of a chimney, how much]
        self.stood = []                                              # what stands on something: [stuff -> (from, to) in that stuff's lists, from, to in stops], see settle.py
        self.panes = []                                              # craft.glass: [its middle, the way out, wide, high, is there no real room behind it]
        self.flap = None                                             # of a shop: the lid of its hatch, see houses.flap
        self.low = []                                                # skins that hang so low that a head may meet them

    def __getitem__(self, stuff):
        return self.of.setdefault(stuff, Shape())

    def bend(self, how):
        for s in self.of.values():
            s.v = [how(v) for v in s.v]
        self.lamps = [(how(np.array([m]))[0], f) for m, f in self.lamps]
        self.smoke = [[how(np.array([m]))[0], f] for m, f in self.smoke]

    def into(self, other, m):
        at = {k: len(other[k].v) for k in self.of}
        n = len(other.stops)
        other.stood += [[{k: (a + at[k], b + at[k]) for k, (a, b) in q.items()}, i + n, j + n] for q, i, j in self.stood]
        for k, s in self.of.items():
            other[k].take(s, m)
        w = lambda q: m[:3, :3] @ np.asarray(q, float) + m[:3, 3]
        other.stops += [[w(e[0]), w(e[1]), e[2]] if np.ndim(e[1]) else [w(e[0]), e[1], None if e[2] is None else e[2] + m[1, 3]] for e in self.stops]
        other.low += [v @ m[:3, :3].T + m[:3, 3] for v in self.low]
        other.lamps += [(m[:3, :3] @ q + m[:3, 3], f) for q, f in self.lamps]
        other.smoke += [[w(q), f] for q, f in self.smoke]
        other.panes += [[w(q), m[:3, :3] @ o, *e] for q, o, *e in self.panes]


def quad(s, p, uv, c=ONE, to=None):
    """p: four corners in a round, its front where they run against the clock, or the way `to` points"""
    if to is not None and np.cross(np.subtract(p[1], p[0]), np.subtract(p[3], p[0])) @ to < 0:
        p, uv = p[::-1], uv[::-1]
    s.mesh(np.asarray(p, float), [[0, 1, 2], [0, 2, 3]], np.asarray(uv, float), np.tile(c, (4, 1)) if np.ndim(c) == 1 else c)


def sheet(s, P, to, tile=2., c=None, uv=None):
    """a skin from a table of places (n, m, 3). to: the way its front looks, one direction or a table of them"""
    n, m = P.shape[:2]
    face = np.cross(P[:-1, 1:] - P[:-1, :-1], P[1:, 1:] - P[:-1, :-1])
    flip = (face * np.broadcast_to(to, P.shape)[:-1, :-1]).sum() < 0
    i, k = np.meshgrid(np.arange(n - 1), np.arange(m - 1), indexing='ij')
    q = (i * m + k).ravel()
    t = np.concatenate([np.stack([q, q + 1, q + m + 1], 1), np.stack([q, q + m + 1, q + m], 1)])
    if flip:
        t = t[:, ::-1]
    if uv is None:
        a = np.concatenate([np.zeros((n, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1)
        b = np.concatenate([np.zeros((1, m)), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)], 0)
        uv = np.stack([b, a], 2) / tile
    s.mesh(P.reshape(-1, 3), t, uv.reshape(-1, 2), np.tile(ONE, (n * m, 1)) if c is None else np.asarray(c).reshape(-1, 4))


class Hood:
    """a roof as a hood: a thick skin of straw, P(u, v) its outside. u: from front to back or from end to end, v: from eave over the ridge to eave.
    under(x, z): how high its inside is there, for the walls that end below it. thick: of the straw. eave: how thick it is where it is cut off, a good hand more than on the way there"""

    def __init__(self, P, nu=15, nv=17, thick=.30, rough=.05, seed=1, us=None, vs=None, eave=None):
        from scipy.interpolate import RectBivariateSpline
        u, v = np.meshgrid(np.linspace(0, 1, nu) if us is None else us, np.linspace(-1, 1, nv) if vs is None else vs, indexing='ij')
        out = np.stack(np.broadcast_arrays(*P(u, v)), 2).astype(float)
        g = np.random.default_rng(seed)
        n = unit(np.cross(np.gradient(out, axis=0), np.gradient(out, axis=1)))
        self.sign = -1. if n[nu // 2, nv // 2][1] < 0 else 1.
        n = n * self.sign
        out = out + n * (g.random(out.shape[:2])[..., None] - .5) * 2 * rough
        k = step(.6, 1., np.abs(v))
        wide = np.linalg.norm(np.diff(out, axis=1), axis=2).sum(1)[:, None] / 2      # where it runs out into a tip there is no room for a thick edge
        self.inn = out - n * np.minimum(thick * (1 - .35 * k), .42 * wide)[..., None]
        self.eave = min(max(thick * 1.22, .16), .42) if eave is None else eave
        self.out = out + n * (np.maximum(self.eave - .65 * thick, 0) * step(.45, 1., np.abs(v)) * step(.3, 1.6, wide))[..., None]
        a = self.inn.reshape(-1, 3)
        self._y, self._near = LinearNDInterpolator(a[:, [0, 2]], a[:, 1]), NearestNDInterpolator(a[:, [0, 2]], a[:, 1])
        self.n = n
        gu, gv = np.linspace(0, 1, nu), np.linspace(-1, 1, nv)
        self._out, self._inn = ([RectBivariateSpline(gu, gv, t[:, :, k], kx=min(3, nu - 1), ky=min(3, nv - 1)) for k in range(3)] for t in (self.out, self.inn))

    def skin(self, u, v, inner=False):
        """places on its outside (or its inside) and which way is away from it there: soft between the points it was made of"""
        u, v = (np.clip(q, lo, 1.) for q, lo in zip(np.broadcast_arrays(np.asarray(u, float), np.asarray(v, float)), (0., -1.)))
        f = self._inn if inner else self._out
        p = np.stack([k.ev(u, v) for k in f], -1)
        n = np.cross(np.stack([k.ev(u, v, dx=1) for k in f], -1), np.stack([k.ev(u, v, dy=1) for k in f], -1)) * self.sign
        return p, unit(n)

    def under(self, x, z):
        q = np.stack(np.broadcast_arrays(np.asarray(x, float), np.asarray(z, float)), -1)
        y = self._y(q)
        y = np.where(np.isnan(y), self._near(q), y)
        return float(y.ravel()[0]) if np.ndim(x) == 0 and np.ndim(z) == 0 else y

    def put(self, s, rim=None, shade=None):
        """rim: the Shape for its cut edge"""
        c = None if shade is None else shade(self.out)
        sheet(s, self.out, self.n, c=c)
        dark = np.tile([.62, 0, 0, 0], (*self.inn.shape[:2], 1))
        sheet(s, self.inn, -self.n, c=dark)
        rim = rim or s
        for a, b, o in ((self.out[0], self.inn[0], self.out[1]), (self.out[-1], self.inn[-1], self.out[-2]), (self.out[:, 0], self.inn[:, 0], self.out[:, 1]), (self.out[:, -1], self.inn[:, -1], self.out[:, -2])):
            sheet(rim, np.stack([a, b], 1), np.stack([a - o, a - o], 1), c=np.tile([.86, 0, 0, 0], (len(a), 2, 1)))

    def thatch(self, p, stuff='straw', rows=4, lift=.075, rag=.05, seed=0, cap=.42, fringe=(.05, .15), per=1, inside='straw', wild=0., cap_stuff=None, rafters=.95, fine=.36, ropes=True):
        """straw as it is laid, all one closed skin: courses from the eave up that swell softly over each other, a cap with a scalloped edge and two bindings over the ridge, an eave
        that is rounded above, cut off below and full of loose ends. rows: courses on each side. lift: how much a course stands out. rag: how uneven its edge runs. cap: half as wide,
        in metres, 0: none. fringe: how long the loose ends are. wild: how much single bundles stick out. rafters: poles under the eaves, so many metres up from the edge (99: up to
        the ridge, for a roof one stands under). fine: metres between its corners"""
        if PLAIN[0]:
            self.put(p[stuff], p['ends'])
            return
        g = np.random.default_rng(seed + 500)
        mid = np.linalg.norm(np.diff(self.out, axis=0), axis=2).sum(0)
        self.big = float(np.clip(mid.max() / 10.5, 1, 1.5))                # a very long roof has wider bows and fewer loose straws, so that it doesn't cost more than its house may
        nu = max(int(np.ceil(mid.max() / fine / self.big)), 6) + 1
        U = np.linspace(0, 1, nu)
        s = p[stuff]
        soft = np.clip(np.minimum(U, 1 - U) / .05, .2, 1.)                # at both ends the courses lie flatter
        noise = lambda many: np.interp(U, np.linspace(0, 1, many), g.random(many) * 2 - 1)
        t = np.linspace(0, 1, 40)
        R = p['ends']
        for sg in (-1, 1):
            q = self.skin(U[:, None], t[None] * sg)[0]
            far = np.concatenate([np.zeros((nu, 1)), np.cumsum(np.linalg.norm(np.diff(q, axis=1), axis=2), 1)], 1)      # metres down from the ridge
            L = far[:, -1]
            k = int(nu * .3)
            a = np.interp(np.linspace(0, L[k], rows + 1), far[k], t)
            P, N, C, V, W = [], [], [], [], []
            def row(v, up, dark):
                v = np.clip(v, 0, 1)
                q, n = self.skin(U, v * sg)
                P.append(q + n * np.broadcast_to(up, (nu,))[:, None]), N.append(n), C.append(np.broadcast_to(dark, (nu,))), V.append(np.array([np.interp(k, t, f) for k, f in zip(np.broadcast_to(v, (nu,)), far)]))
            def lay():                                                # what has been collected becomes one soft piece; the next begins on the very same points
                p_, n_, c_, v_ = np.stack(P, 1), np.stack(N, 1), np.stack(C, 1), np.stack(V, 1)
                run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p_[:, -1], axis=0), axis=1))])
                z = 0 * c_
                sheet(s, p_, n_, uv=np.stack([np.repeat(run[:, None], p_.shape[1], 1) + .37 * len(W), v_ + .23 * len(W)], 2) / 2., c=np.stack([c_, z, z, z], 2))
                W.append(1)
                last = P[-1], N[-1], C[-1], V[-1]
                for k, x in zip((P, N, C, V), last):
                    k[:] = [x]
            row(np.zeros(nu), 0., 1.)
            for j in range(rows - 1):
                swell = .62 * lift * soft * (1 + .35 * noise(max(nu // 2, 3)) + wild * np.maximum(g.normal(size=nu), 0))
                lo = np.clip(a[j + 1] + (rag * noise(max(nu // 3, 3)) + .5 * rag * noise(nu)) / L, a[j] + .3 * (a[j + 1] - a[j]), 1)
                row(a[j] + (lo - a[j]) * .45, swell * .55, .93), row(lo - .07 / L, swell * .98, 1.), row(lo, swell * .80, .92)
                slope = unit(P[-1] - P[-2])
                lay()                                                 # a crease here: the edge of the course
                self._loose(s, P[-1] + N[-1] * .004, slope, N[-1], np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[-1], axis=0), axis=1))]), (.03, .07), g, L, wild, .36, False)
                C[-1] = np.full(nu, .74)
                row(lo + .030 / L, 0., .70)
                lay()
                C[-1] = np.full(nu, .78)
            e = self.eave * step(.3, 1.2, L)                          # the last one runs out over the edge, round, and is cut off
            swell = lift * soft * (.8 + .3 * noise(max(nu // 2, 3)) + wild * np.maximum(g.normal(size=nu), 0))
            row(a[rows - 1] + (1 - a[rows - 1]) * .5, swell * .7, .94), row(1 - .20 / np.maximum(L, .4), swell, 1.), row(1 - .06 / np.maximum(L, .4), swell * .8 - .03 * e, .98)
            edge, away = self.skin(U, np.full(nu, 1. * sg))
            inn, _ = self.skin(U, np.full(nu, 1. * sg), True)
            down = unit(edge - self.skin(U, np.full(nu, .96 * sg))[0])
            down = unit(down + .0 * away)
            lip = edge + down * (.10 * e)[:, None] - away * (.30 * e)[:, None] + down * (rag * .5 * noise(nu) * soft)[:, None]
            P.append(lip), N.append(unit(away + down)), C.append(np.full(nu, .86)), V.append(L + .06)
            lay()
            back = inn - down * (.05 * e)[:, None] - away * 0.
            m = lip * .5 + back * .5 + down * (.02 * e)[:, None]
            run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(lip, axis=0), axis=1))])
            deep = np.linalg.norm(lip - back, axis=1)
            F = np.stack([lip, m, back], 1)
            sheet(R, F, np.stack([down * .6 - away] * 3, 1), uv=np.stack([np.repeat(run[:, None], 3, 1), np.stack([0 * deep, deep / 2, deep], 1)], 2) / 2., c=np.tile(np.array([.92, .80, .55])[None, :, None] * [1, 0, 0, 0], (nu, 1, 1)))
            if fringe:
                self._loose(s, lip, down, away, run, fringe, g, L, wild)
                self._loose(s, m, down, away, run, (fringe[0] * .5, fringe[1] * .8), g, L, wild, .26)
            if rafters:
                self._rafters(p['bark'], U, sg, L, run, rafters)
            # the inside, from the ridge down to this edge
            v = np.concatenate([np.linspace(0, 1, max(4, int(self.inn.shape[1] // 3) + 1))])
            q, n = self.skin(U[:, None], v[None] * sg, True)
            q[:, -1] = back
            sheet(p[inside], q, -n, c=np.tile(np.interp(v, [0, .7, 1.], [.62, .74, .60])[None, :, None] * [1, 0, 0, 0], (nu, 1, 1)))
            for i in (0, -1):                                         # and both ends: the straw is cut here too
                v = np.linspace(0, 1, 19)
                w = np.full(19, U[i])
                (a_, n_), (b_, _) = self.skin(w, v * sg), self.skin(w, v * sg, True)
                o = unit(a_ - self.skin(np.full(19, U[1 if i == 0 else -2]), v * sg)[0])
                a_ = a_ + n_ * np.interp(v, [0, .8, 1], [.022, .022, .0])[:, None] - o * .004
                b_ = b_ - n_ * .02 - o * .004                    # its rims stand over those of the skins
                a_[-1], b_[-1] = lip[i] - o[-1] * .004, back[i] - o[-1] * .004
                w = np.linalg.norm(a_ - b_, axis=1)
                r_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(a_, axis=0), axis=1))])
                sheet(R, np.stack([a_, b_], 1), np.stack([o] * 2, 1), uv=np.stack([np.repeat(r_[:, None], 2, 1), np.stack([0 * w, w], 1)], 2) / 2., c=np.tile(np.array([.90, .62])[None, :, None] * [1, 0, 0, 0], (19, 1, 1)))
        if cap:
            self._cap(p, p[cap_stuff or stuff], cap, lift, g, ropes and not wild)

    def _loose(self, s, line, down, away, run, long, g, L, wild=0., often=1., under=True):
        """single straws and thin bundles that stick out of an edge, each one its own length"""
        x = .02
        while x < run[-1] - .02:
            w = (.016 + .026 * g.random()) * (1 + .5 * wild)
            i = min(np.searchsorted(run, x), len(run) - 1)
            if L[i] > .35 and (often >= 1 or g.random() < often * .5):
                f = lambda T, q: np.array([np.interp(q, run, T[:, k]) for k in range(3)])
                m, d, o = f(line, x + w / 2), f(down, x), f(away, x)
                a, b = f(line, x + w * .22), f(line, x + w * .78)          # slim, or an eave seen from below has teeth
                h = long[0] + (long[1] - long[0]) * g.random() ** 2.2
                d = unit(d + [0, -.45, 0] + unit(b - a) * .5 * (g.random() - .5) + o * .2 * (g.random() - .3))
                a, b, t = a - d * .035, b - d * .035, m + d * h
                if often < 1:
                    a, b = m + (a - m) * .6, m + (b - m) * .6
                u0 = g.random()
                uv = np.array([[u0, 0], [u0 + w / 2, 0], [u0 + w / 4, h / 2]])
                c = np.array([[.80, 0, 0, 0]] * 2 + [[1., 0, 0, 0]]) * [.80 + .28 * g.random(), 1, 1, 1]
                if np.cross(b - a, t - a) @ o < 0:
                    a, b = b, a
                s.tris([[a, b, t]], [uv], [c])
                if under:
                    s.tris([[b, a, t]], [uv[[1, 0, 2]]], [c * [.85, 1, 1, 1]])
            x += w * (.85 + .7 * g.random()) * self.big

    def _rafters(self, s, U, sg, L, run, long, gap=.78):
        """poles under the straw, a hand's breadth of them deep in it. Those of one side never meet those of the other, and nothing lies across them"""
        many = max(1, int(round(run[-1] / gap)))
        for k in range(many):
            u = np.interp((k + (.30 if sg < 0 else .70)) * run[-1] / many, run, U)
            l = np.interp(u, U, L)
            if l < 1.1 or not .02 < u < .98:
                continue
            v = 1 - np.linspace(.09, min(long, l * .97), 7 if long > 2 else 4) / l
            q, n = self.skin(np.full(len(v), u), v * sg, True)
            tube(s, q - n * .055, np.linspace(.056, .048, len(v)), 5, 2., lambda p, t, k: np.tile(ONE * [.72, 1, 1, 1], (len(p), 1)), .06, k, close=True)

    def _cap(self, p, s, cap, lift, g, ropes):
        """a second layer over the ridge, its lower edge cut in bows. It goes down into the straw all round, so that nothing shows through"""
        long = np.linalg.norm(np.diff(self.out[:, self.out.shape[1] // 2], axis=0), axis=1).sum()
        bows = max(3, int(round(long / .62 / self.big)))
        n = bows * 4 + 1
        W = np.linspace(0, 1, n)
        t = np.linspace(0, 1, 30)
        up = min(lift * .8 + .035, cap * .2)
        sides = []
        for sg in (-1, 1):
            q = self.skin(W[:, None], t[None] * sg)[0]
            far = np.concatenate([np.zeros((n, 1)), np.cumsum(np.linalg.norm(np.diff(q, axis=1), axis=2), 1)], 1)
            c = cap * (1 + .26 * np.abs(np.sin(np.pi * bows * W + (.0 if sg < 0 else np.pi / 2))) ** .8)
            sides.append([np.array([np.interp(min(q_ * c[i], far[i, -1] * .74), far[i], t) for i in range(n)]) * sg for q_ in (1.0, .93, .5)])
        A, B = sides
        z0 = np.zeros(n)
        P, N, C = [], [], []
        for v, o, dark in ((A[0] * 1.02, -.03, .48), (A[0], up * .85, .88), (A[1], up * 1.15, 1.), (A[2], up * 1.15, .95), (z0, up * 1.3, 1.), (B[2], up * 1.15, .95), (B[1], up * 1.15, 1.), (B[0], up * .85, .88), (B[0] * 1.02, -.03, .48)):
            q, m = self.skin(W, v)
            P.append(q + m * o), N.append(m), C.append(np.full(n, dark))
        P, N, C = np.stack(P, 1), np.stack(N, 1), np.stack(C, 1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, 4], axis=0), axis=1))])
        w = np.concatenate([np.zeros((n, 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1)
        uv = np.stack([np.repeat(run[:, None], 9, 1), np.abs(w - w[:, 4:5])], 2) / 2.
        for i0, i1 in ((0, 2), (1, 8), (7, 9)):                          # the cut edge is a crease
            sheet(s, P[:, i0:i1], N[:, i0:i1], uv=uv[:, i0:i1] + .31 * i0, c=np.stack([C, 0 * C, 0 * C, 0 * C], 2)[:, i0:i1])
        for i, o in ((0, 1), (-1, -2)):
            q = np.stack([P[i, 1:8], self.skin(np.full(7, W[i]), np.array([A[0][i], A[1][i], A[2][i], 0, B[2][i], B[1][i], B[0][i]]))[0] - N[i, 1:8] * .03], 1)
            sheet(p['ends'], q, np.stack([P[i, 1:8] - P[o, 1:8]] * 2, 1), c=np.tile([.85, 0, 0, 0], (7, 2, 1)))
        if ropes:
            k = np.arange(2, n - 2, 2)
            for v in (A, B):                                          # two bindings that hold it, side by side with the ridge
                q, m = self.skin(W[k], (v[0] * .62)[k])
                tube(p['wicker'], q + m * (up * 1.15 + .008), np.full(len(k), .020), 4, 2., lambda p, t, k: np.tile(ONE * [.8, 1, 1, 1], (len(p), 1)), .0, 3, close=True)

    def on(self, u, v, up=0.):
        """a place on its outside, and which way is away from it there"""
        p, n = self.skin(u, v)
        return p + n * up, n

    def hem(self, s, r=.15, back=False):
        """the rim of a hood is rolled and bound: a fat rope of straw all along its opening. It is as thick as the straw there, so nothing shows behind it. r: at least"""
        if PLAIN[0]:
            v = np.linspace(-1, 1, 11)
        else:
            many = int(np.linalg.norm(np.diff(self.out[-1 if back else 0], axis=0), axis=1).sum() / .26)
            v = np.linspace(-1, 1, 2 * (many // 2) + 1)
        u = np.full(len(v), 1. if back else 0.)
        a, b = self.skin(u, v)[0], self.skin(u, v, True)[0]
        q = self.skin(np.abs(u - .03), v)[0]
        m = (a + b) / 2 + unit(q - a) * r * .35
        end = np.minimum(1, (1 - np.abs(v)) / .02 + .80)
        rr = np.maximum(np.linalg.norm(a - b, axis=1) / 2 + .025, r) * end
        rr = rr * (1 + .07 * (np.arange(len(v)) % 2 == 0))            # bound every two hands' breadths
        tube(s, m, rr, 8, 2., lambda p, t, k: np.tile(ONE, (len(p), 1)), .03, 3, ends=s, start=[0, 0, 1])


def wall(s, a, b, low, top, thick, holes=(), inner=True, tile=2., wavy=0., seed=0, jambs=None):
    """a wall from a to b, its outer face on the left hand of whoever walks that way. top(t): how high, t metres along. holes: (from, to, low, high) along it.
    jambs: the Shape for the sides of the openings"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L, d = np.linalg.norm(b - a), unit(b - a)
    n = np.array([d[1], -d[0]])                                   # outwards
    cuts = sorted({0., L, *[x for h in holes for x in h[:2]]})
    xs = []
    for x0, x1 in zip(cuts[:-1], cuts[1:]):
        k = max(1, int(np.ceil((x1 - x0) / .62)))
        xs += list(np.linspace(x0, x1, k, endpoint=False))
    xs.append(L)
    at_ = lambda t, y, o: np.array([a[0] + d[0] * t - n[0] * o, y, a[1] + d[1] * t - n[1] * o])
    tops = top(np.array(xs))
    jambs = jambs or s
    for i in range(len(xs) - 1):
        x0, x1 = xs[i], xs[i + 1]
        m = (x0 + x1) / 2
        spans, y = [], low
        for h in sorted((h for h in holes if h[0] < m < h[1]), key=lambda h: h[2]):
            if h[2] > y:
                spans.append((y, y, h[2], h[2]))
            y = h[3]
        spans.append((y, y, tops[i], tops[i + 1]))
        for y0, y1, y2, y3 in spans:                              # lower left, lower right, upper left, upper right
            if min(y2 - y0, y3 - y1) < .01:
                continue
            for o, flip in ((0., False), (thick, True)) if inner else ((0., False),):
                many = max(1, int(np.ceil(max(y2 - max(y0, -.1), y3 - max(y1, -.1)) / .62)))
                for r in range(many):
                    f = lambda a, b, r: a if r == 0 else max(a, -.1) + (b - max(a, -.1)) * r / many
                    p = [at_(x0, f(y0, y2, r), o), at_(x1, f(y1, y3, r), o), at_(x1, f(y1, y3, r + 1), o), at_(x0, f(y0, y2, r + 1), o)]
                    uv = [[x / tile, -q[1] / tile] for x, q in zip((x0, x1, x1, x0), p)]
                    quad(s, p, uv, ONE if not flip else ONE * [.9, 1, 1, 1], at_(0, 0, 1.) - at_(0, 0, 0) if flip else at_(0, 0, 0) - at_(0, 0, 1.))
    for h in holes:                                               # the sides of the openings
        x0, x1, y0, y1 = h
        most = float(top(np.array([(x0 + x1) / 2]))[0])
        y0_, y1_ = max(y0, low), min(y1, most)
        for a0, a1, b0, b1 in ((x0, x0, y0_, y1_), (x1, x1, y0_, y1_), (x0, x1, y1, y1), (x0, x1, y0, y0)):
            if b0 == b1 and not low < b0 < most:
                continue
            p = [at_(a0, b0, 0), at_(a1, b1, 0), at_(a1, b1, thick), at_(a0, b0, thick)]
            quad(jambs, p, [[0, 0], [0, 1], [.2, 1], [.2, 0]], ONE * [.8, 1, 1, 1], at_((x0 + x1) / 2, (y0 + y1) / 2, thick / 2) - np.mean(p, 0))


def rect_walls(s, h, under, holes=None, inner=True, low=-.7, over=.12, jambs=None, foot=None):
    """the four walls of a house as layout.json has them. under(x, z): the inside of its roof. holes: per side, on top of the file's own openings.
    foot: a Shape for the stone it stands on"""
    w, d = np.array(h['inside']) / 2 + h['wall']
    t = h['wall']
    holes = dict(holes or {})
    for o in h.get('openings', ()):
        holes.setdefault(o['side'], []).append((o['from'], o['to'], o['low'], o['high']))
    # side: from, to, and how a place along the wall in the house's own x or z becomes metres from its start
    sides = {'front': ((w, d), (-w, d), lambda x: w - x), 'back': ((-w, -d), (w, -d), lambda x: x + w), 'left': ((-w, d), (-w, -d), lambda z: d - z), 'right': ((w, -d), (w, d), lambda z: z + d)}
    for name, (a, b, along) in sides.items():
        a, b = np.array(a), np.array(b)
        L, dr = np.linalg.norm(b - a), unit(b - a)
        inside = np.array([-dr[1], dr[0]]) * t * .5
        top = lambda x: under(*(a + dr * np.asarray(x)[:, None] + inside).T) + over
        cut = [(min(along(x0), along(x1)), max(along(x0), along(x1)), y0, y1) for x0, x1, y0, y1 in holes.get(name, [])]
        wall(s, a, b, low, top, t, cut, inner, jambs=jambs)
        if foot is not None:                                      # a course of stones that stands out a little
            wall(foot, a - inside / t * 2 * .07 - dr * .07, b - inside / t * 2 * .07 + dr * .07, low - .1, lambda x: np.full(len(x), .34), .1, [(x0 + .07, x1 + .07, -9., 9.) for x0, x1, y0, _ in cut if y0 <= 0], False)


def slab(s, m, size, turn=0., c=ONE, tile=2., tip=0.):
    """a board or a block, m its middle; turn round Y, tip round Z, in radians"""
    ct, st, cp, sp = np.cos(turn), np.sin(turn), np.cos(tip), np.sin(tip)
    R = np.array([[ct, 0, st], [0, 1, 0], [-st, 0, ct]]) @ np.array([[cp, -sp, 0], [sp, cp, 0], [0, 0, 1]])
    beam_box(s, m, R[:, 0], R[:, 1], R[:, 2], size, c, tile)


def beam_box(s, m, x, y, z, size, c=ONE, tile=2.):
    m, ax = np.asarray(m, float), [unit(a) for a in (x, y, z)]
    h = np.asarray(size, float) / 2
    for k in range(3):
        a, b = [i for i in range(3) if i != k]
        for sign in (-1, 1):
            p = [m + ax[k] * h[k] * sign + ax[a] * h[a] * i + ax[b] * h[b] * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            if np.cross(p[1] - p[0], p[2] - p[0]) @ ax[k] * sign < 0:
                p = p[::-1]
            quad(s, p, [((q - m) @ ax[1 if k == 0 else (b if a == 0 else a)] / tile + m[0] * 3.1, (q - m) @ ax[0 if k else 2] / tile + m[2] * 1.7) for q in p], c)


def beam(s, a, b, wide=.18, high=None, c=ONE):
    """a hewn timber from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = unit(b - a)
    up = np.array([0., 1, 0]) if abs(d[1]) < .9 else np.array([1., 0, 0])
    side = unit(np.cross(d, up))
    beam_box(s, (a + b) / 2, d, np.cross(side, d), side, [np.linalg.norm(b - a), high or wide, wide], c)


def post(s, a, b, r=.09, seed=0, sides=7):
    """a round, slightly crooked pole"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    g = np.random.default_rng(seed)
    m = (a + b) / 2 + g.normal(size=3) * [1, .2, 1] * .012 * np.linalg.norm(b - a)
    tube(s, [a, m, b], [r, r * .95, r * .86], sides, 2., lambda p, t, k: np.tile(ONE, (len(p), 1)), .06, seed, close=True)


def stack(s, at_, low, high, r0, r1, seed=0, lean=(0, 0), sides=8):
    """a chimney of field stones"""
    n = max(4, int((high - low) / .34))
    y = np.linspace(low, high, n)
    k = (y - low) / (high - low)
    path = np.stack([at_[0] + lean[0] * k ** 1.5, y, at_[1] + lean[1] * k ** 1.5], 1)
    r = r0 + (r1 - r0) * k ** .7
    r[-1] *= 1.22
    ring = tube(s, path, r, sides, 2., lambda p, t, a: np.tile(ONE, (len(p), 1)), .09, seed)
    top = ring[-1][:sides]
    m = top.mean(0) - [0, .12, 0]
    for i in range(sides):
        s.tris([[m, top[(i + 1) % sides], top[i]]], [[[.5, .5], [0, 0], [1, 0]]], [np.tile(ONE * [.15, 1, 1, 1], (3, 1))])


def door(s, x, w, h, z, wood='wood', y=0., arch=.22):
    """a plank door in a front wall, a hand deep in it, with a round top"""
    n = max(4, int(round(w / .22)))
    e = np.linspace(-w / 2, w / 2, n + 1)
    top = lambda t: h - arch * (np.abs(t) / (w / 2)) ** 2
    for i in range(n):
        p = [[x + e[i] + .008, y, z], [x + e[i + 1] - .008, y, z], [x + e[i + 1] - .008, y + top(e[i + 1]), z], [x + e[i] + .008, y + top(e[i]), z]]
        quad(s[wood], p, [[i * .11, 0], [i * .11 + .1, 0], [i * .11 + .1, -h / 2], [i * .11, -h / 2]], ONE * [.8 + .2 * ((i * 7) % 3) / 2, 1, 1, 1])


def pane(s, x, y, w, h, z, side='front'):
    """a lit window of horn, one piece, no bars"""
    s.lamps.append((np.array([x, y, z + .5]), .45))
    quad(s['glow'], [[x - w / 2, y - h / 2, z], [x + w / 2, y - h / 2, z], [x + w / 2, y + h / 2, z], [x - w / 2, y + h / 2, z]], [[0, 0], [.2, 0], [.2, .2], [0, .2]])

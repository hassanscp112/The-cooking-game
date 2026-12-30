"""What the village's houses are put together from: walls with openings, hoods of straw, boards, stone. Metres, Y up, in the house's own frame."""
import numpy as np
from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator

import plan as at
from kit import Shape, step, tube, unit

TILES = ('straw', 'plaster', 'field', 'wood', 'beam', 'cobble', 'earth', 'grass', 'iron', 'copper', 'cloth', 'glow', 'bark', 'moss', 'pale', 'stone', 'green', 'blue', 'end', 'wicker', 'fleece', 'clay', 'sack', 'reed', 'hay')      # one below the other, game/village/village.gd knows them in this order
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
        for k, s in self.of.items():
            other[k].take(s, m)
        w = lambda q: m[:3, :3] @ np.asarray(q, float) + m[:3, 3]
        other.stops += [[w(e[0]), w(e[1]), e[2]] if np.ndim(e[1]) else [w(e[0]), e[1], None if e[2] is None else e[2] + m[1, 3]] for e in self.stops]
        other.low += [v @ m[:3, :3].T + m[:3, 3] for v in self.low]
        other.lamps += [(m[:3, :3] @ q + m[:3, 3], f) for q, f in self.lamps]
        other.smoke += [[w(q), f] for q, f in self.smoke]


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
    under(x, z): how high its inside is there, for the walls that end below it"""

    def __init__(self, P, nu=15, nv=17, thick=.30, rough=.05, seed=1, us=None, vs=None):
        u, v = np.meshgrid(np.linspace(0, 1, nu) if us is None else us, np.linspace(-1, 1, nv) if vs is None else vs, indexing='ij')
        out = np.stack(np.broadcast_arrays(*P(u, v)), 2).astype(float)
        g = np.random.default_rng(seed)
        n = unit(np.cross(np.gradient(out, axis=0), np.gradient(out, axis=1)))
        if n[nu // 2, nv // 2][1] < 0:
            n = -n
        out = out + n * (g.random(out.shape[:2])[..., None] - .5) * 2 * rough
        self.out, self.inn = out, out - n * thick * (1 - .35 * step(.6, 1., np.abs(v)))[..., None]
        a = self.inn.reshape(-1, 3)
        self._y, self._near = LinearNDInterpolator(a[:, [0, 2]], a[:, 1]), NearestNDInterpolator(a[:, [0, 2]], a[:, 1])
        self.n = n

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

    def thatch(self, p, stuff='straw', rows=4, lift=.075, rag=.05, seed=0, cap=.42, fringe=(.05, .15), per=1, inside='straw', wild=0., cap_stuff=None):
        """straw as it is laid: in courses from the eave up, the lower edge of each one thick and ragged, a cap with a scalloped edge over the ridge, and loose ends that hang from the
        eaves. rows: courses on each side. lift: how thick an edge is. rag: how uneven. cap: half as wide, in metres. wild: how much single bundles stick out"""
        if PLAIN[0]:
            self.put(p[stuff])
            return
        from scipy.interpolate import RegularGridInterpolator
        g = np.random.default_rng(seed + 500)
        nu, nv = self.out.shape[:2]
        U = np.linspace(0, 1, (nu - 1) * per + 1)
        grid = np.linspace(0, 1, nu), np.linspace(-1, 1, nv)
        at_, n_ = RegularGridInterpolator(grid, self.out), RegularGridInterpolator(grid, self.n)
        long = np.linalg.norm(np.diff(self.out, axis=1), axis=2)
        s = p[stuff]
        soft = np.clip(np.minimum(U, 1 - U) / .04, .35, 1.)                # at both ends the courses lie flatter
        for sg in (-1, 1):
            half_ = nv // 2
            l = long[:, half_:] if sg > 0 else long[:, :nv - 1 - half_][:, ::-1]
            c = np.concatenate([np.zeros((nu, 1)), np.cumsum(l, 1)], 1)
            L = np.interp(U, grid[0], c[:, -1])
            mid = c[int(nu * .3)]
            a = np.interp(np.linspace(0, mid[-1], rows + 1), mid, np.abs(grid[1][half_:]))
            for j in range(rows):
                jag = rag * (g.random(len(U)) * 2 - 1) / L if j < rows - 1 else 0 * U
                fat = lift * soft * (1 + .5 * (g.random(len(U)) - .5) + wild * np.maximum(g.normal(size=len(U)), 0))
                lo = np.clip(a[j + 1] + jag, 0, 1)
                P, N, C, V = [], [], [], []
                for v, o, dark in ((np.full(len(U), a[j]), .012 + 0 * U, .74), ((a[j] + lo) / 2, fat * .62, .95), (lo, fat, 1.), (lo, .004 + 0 * U, .50)):
                    q = np.stack([U, np.clip(v, 0, 1) * sg], 1)
                    P.append(at_(q) + n_(q) * o[:, None]), N.append(n_(q)), C.append(np.full(len(U), dark)), V.append(v * L)
                P, N, C = np.stack(P, 1), np.stack(N, 1), np.stack(C, 1)
                run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, 2], axis=0), axis=1))])
                uv = np.stack([np.repeat(run[:, None], 4, 1) + .37 * j, np.stack(V, 1) + .61 * j], 2) / 2.
                sheet(s, P, N, uv=uv, c=np.stack([C, 0 * C, 0 * C, 0 * C], 2))
                for e, o in ((0, 1), (-1, -2)):                      # the ends of the courses
                    q = np.stack([np.full(3, U[e]), np.array([a[j], (a[j] + lo[e]) / 2, lo[e]]) * sg], 1)
                    E = np.stack([P[e, :3], at_(q)], 1)
                    sheet(s, E, np.stack([P[e, :3] - P[o, :3]] * 2, 1), c=np.tile([.7, 0, 0, 0], (3, 2, 1)))
            if fringe:
                e = (self.out[:, -1 if sg > 0 else 0] * .6 + self.inn[:, -1 if sg > 0 else 0] * .4)
                run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(e, axis=0), axis=1))])
                away = unit((self.out[:, -1] - self.out[:, -2]) if sg > 0 else (self.out[:, 0] - self.out[:, 1]))
                x = 0.
                while x < run[-1] - .1:
                    w = .10 + .13 * g.random()
                    q = np.stack([np.interp([x, x + w, x + w * (.55 + .4 * g.random()), x + w * .1], run, e[:, k]) for k in range(3)], 1)
                    d = np.stack([np.interp(x, run, away[:, k]) for k in range(3)]) * .55 + [0, -.75, 0]
                    b = (fringe[0] + (fringe[1] - fringe[0]) * g.random()) * d
                    q[2:] += b
                    q[2] += b * .3 * g.random()
                    q[:2] -= d * .06
                    t = [[x / 2, 0], [(x + w) / 2, 0], [(x + w) / 2, .1], [x / 2, .1]]
                    c = np.array([[.62, 0, 0, 0]] * 2 + [[.98, 0, 0, 0]] * 2)
                    quad(s, q, t, c), quad(s, q[::-1], t[::-1], c[::-1] * [.7, 1, 1, 1])
                    x += w * (.85 + .5 * g.random())
        if cap:
            s = p[cap_stuff or stuff]
            W = np.linspace(0, 1, (nu - 1) * 2 + 1)
            L = np.interp(W, grid[0], long.sum(1) / 2)
            c = np.minimum(cap * (1 + .30 * np.where(np.arange(len(W)) % 2, 1, -1)) / L, .72)
            P, N, C = [], [], []
            for v, o, dark in ((-c, .02, .5), (-c, .12, 1.), (-c * .5, .15, .96), (0 * c, .17, 1.), (c * .5, .15, .96), (c, .12, 1.), (c, .02, .5)):
                q = np.stack([W, v], 1)
                P.append(at_(q) + n_(q) * o), N.append(n_(q)), C.append(np.full(len(W), dark))
            P, N, C = np.stack(P, 1), np.stack(N, 1), np.stack(C, 1)
            sheet(s, P, N, c=np.stack([C, 0 * C, 0 * C, 0 * C], 2))
            for e, o in ((0, 1), (-1, -2)):
                q = np.stack([np.full(5, W[e]), np.array([-c[e], -c[e] * .5, 0, c[e] * .5, c[e]])], 1)
                sheet(s, np.stack([P[e, 1:6], at_(q)], 1), np.stack([P[e, 1:6] - P[o, 1:6]] * 2, 1), c=np.tile([.8, 0, 0, 0], (5, 2, 1)))
        sheet(p[inside], self.inn, -self.n, c=np.tile([.80, 0, 0, 0], (nu, nv, 1)))
        for a, b, o in ((self.out[0], self.inn[0], self.out[1]), (self.out[-1], self.inn[-1], self.out[-2]), (self.out[:, 0], self.inn[:, 0], self.out[:, 1]), (self.out[:, -1], self.inn[:, -1], self.out[:, -2])):
            sheet(p['reed'], np.stack([a, b], 1), np.stack([a - o, a - o], 1), c=np.tile([.86, 0, 0, 0], (len(a), 2, 1)))

    def on(self, u, v, up=0.):
        """a place on its outside, and which way is away from it there"""
        nu, nv = self.out.shape[:2]
        i, k = np.clip(u * (nu - 1), 0, nu - 1.001), np.clip((v + 1) / 2 * (nv - 1), 0, nv - 1.001)
        a, b, s, t = int(i), int(k), i % 1, k % 1
        f = lambda T: (T[a, b] * (1 - s) + T[a + 1, b] * s) * (1 - t) + (T[a, b + 1] * (1 - s) + T[a + 1, b + 1] * s) * t
        n = unit(f(self.n))
        return f(self.out) + n * up, n

    def hem(self, s, r=.15, back=False):
        """the rim of a hood is rolled and bound: a rope of straw along its opening"""
        a = (self.out[-1] + self.inn[-1]) / 2 if back else (self.out[0] + self.inn[0]) / 2
        a = np.stack([np.interp(np.linspace(0, 1, 2 * len(a) - 1), np.linspace(0, 1, len(a)), a[:, k]) for k in range(3)], 1)
        n = len(a)
        rr = r * (1 + .22 * (np.arange(n) % 2 == 0))                  # bound every hand's breadth
        tube(s, a, rr, 7, 2., lambda p, t, k: np.tile(ONE, (len(p), 1)), .03, 3, close=True, start=[0, 0, 1])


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

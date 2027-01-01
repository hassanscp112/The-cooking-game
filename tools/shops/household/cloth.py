"""Everything of cloth and everything one cleans with, for all houses of the village: sheets, towels, clothes, hoods, aprons, folded piles; buckets, tubs,
brooms, brushes, soap. Made by the washer's house. Cloth has really fallen into its folds (drape.py), it is as thick as cloth and has a hem.
Every function takes a Bag (hand.py), a place, a turn (degrees of a circle in radians, 0: it looks along +z) and a seed. Colours are names of tiles.py; a
colour the room's own pile of tiles doesn't have is taken from the nearest one it has. NEVER a white or cream hood, and a hood's tip always flops over.
Look at them all: python3 near.py OUT_DIR cloth"""
import math

import numpy as np

import hand
from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3

from . import drape

NEAREST = {'red': ('wool', 'indigo'), 'ochre': ('sack',), 'sage': ('wool2', 'sack'), 'brown': ('leather', 'sack'), 'mauve': ('wool', 'indigo'), 'pumpkin': ('wool', 'sack'), 'undyed': ('linen', 'sack'),
           'linen': ('undyed', 'sack'), 'indigo': ('blue', 'sack'), 'wool': ('red', 'sack'), 'soap': ('foam', 'flour'), 'water': ('iron',), 'foam': ('flour',), 'leather': ('brown', 'dark')}
WHITE = ('undyed', 'linen', 'flour', 'foam')
PALE = WHITE + ('sack', 'soap', 'straw')


def has(tile):
    """this tile, or the nearest one there is in the pile of this room"""
    for t in (tile, *NEAREST.get(tile, ())):
        if t in hand.NAMES:
            return t
    return 'sack'


def _hood_colour(t):
    """hoods, and whatever hangs to a point from one peg, are never white, cream or pale, also not where a colour is missing in a room's tiles"""
    if t not in WHITE and has(t) not in PALE:
        return t
    return 'brown' if has('brown') not in PALE else 'indigo'


# ============================================================ a net of cloth becomes a thing
def _cat(P, U, fine):
    """softens the net between its points: fine more of it"""
    if fine < 2:
        return P, U
    from scipy.interpolate import CubicSpline
    for ax in (0, 1):
        n = P.shape[ax]
        t, q = np.arange(n), np.linspace(0, n - 1, (n - 1) * fine + 1)
        P, U = CubicSpline(t, P, axis=ax)(q), CubicSpline(t, U, axis=ax)(q)
    return P, U


def _lines(at, ws):
    """puts more lines into a net along its first way: at: where (in points), ws: the net"""
    n = len(ws[0])
    i = np.clip(np.floor(at).astype(int), 0, n - 2)
    f = at - i
    return [w[i] * (1 - f)[:, None, None] + w[i + 1] * f[:, None, None] for w in ws]


def skin(b, P, U, tile, thick=.006, hem=(1, 1, 1, 1), wide=.022, bands=(), wrap=False, inside=None, holes=None, trim=None, plump=None, inside_from=None):
    """P (rows, columns, 3): the middle of the cloth, rows go down, U (rows, columns, 2): the same net laid flat, in metres. It gets a front, a back and an edge.
    hem: which of its edges (first row, last row, first column, last column) are turned over and sewn. bands: ((from, to, tile), ...) stripes, metres of U's second.
    wrap: its last column is its first one again (a sleeve). holes: cells (rows, columns) that are left out. inside: another colour behind, inside_from: only further down than this (U's second)"""
    P, U = np.asarray(P, float), np.asarray(U, float)
    n, m = P.shape[:2]
    F = np.full((n, m), 1.) if plump is None else np.broadcast_to(np.asarray(plump, float), (n, m)).copy()
    mask = np.zeros((n - 1, m - 1), bool) if holes is None else holes

    def rows(P, U, F, mask, first, last):
        k = len(P)
        d = np.linalg.norm(np.diff(U, axis=0), axis=2).mean(1)
        at, fat = list(range(k)), [0.] * k
        if first:
            fat[0] = 1.
            at += [wide / d[0], (wide + .004) / d[0]]
            fat += [1., 0.]
        if last:
            fat[k - 1] = 1.
            at += [k - 1 - wide / d[-1], k - 1 - (wide + .004) / d[-1]]
            fat += [1., 0.]
        for a, c, _ in (bands if first is not None and rows.bands else ()):      # a stripe has straight edges
            y = np.concatenate([[0], np.cumsum(d)]) + U[0, :, 1].mean()
            for q in (a, c):
                if y[0] < q < y[-1]:
                    at.append(float(np.interp(q, y, np.arange(k)))), fat.append(0.)
        o = np.argsort(at, kind='stable')
        at, fat = np.array(at, float)[o], np.array(fat)[o]
        ok = np.concatenate([[True], np.diff(at) > .02])
        ok[-1] = True
        at, fat = at[ok], fat[ok]
        fat = np.where((at < (wide * 1.01) / d[0]) & bool(first), 1., np.where((at > k - 1 - (wide * 1.01) / d[-1]) & bool(last), 1., fat))
        P, U, F = _lines(at, [P, U, F[..., None]])
        mid = np.clip(np.floor((at[:-1] + at[1:]) / 2).astype(int), 0, k - 2)
        return P, U, np.maximum(F[..., 0], 1 + 1.5 * fat[:, None]), mask[mid]
    rows.bands = True
    P, U, F, mask = rows(P, U, F, mask, hem[0], hem[1])
    rows.bands = False
    t = lambda a: np.swapaxes(a, 0, 1)
    P, U, F, mask = rows(t(P), t(U), t(F), t(mask), hem[2] and not wrap, hem[3] and not wrap)
    P, U, F, mask = t(P), t(U), t(F), t(mask)
    if wrap:
        P[:, -1] = P[:, 0]
        F[:, -1] = F[:, 0]
    n, m = P.shape[:2]
    di = np.gradient(P, axis=0)
    dj = np.gradient(P, axis=1)
    if wrap:
        dj[:, 0] = dj[:, -1] = (P[:, 1] - P[:, -2]) / 2
    N = unit(np.cross(di, dj))                                  # rows down, columns to the right: towards whoever looks at its front
    front, back = P + N * (F * thick / 2)[..., None], P - N * (F * thick / 2)[..., None]
    mid = lambda a: (a[:-1, :-1] + a[1:, 1:]) / 2
    y = mid(U[..., 1])
    use = np.full(y.shape, 0)
    kinds = [has(tile)]
    for a, c, what in bands:
        kinds.append(has(what))
        use[(y > a) & (y < c)] = len(kinds) - 1
    g, g2, g3 = b.group(), b.group(), b.group()
    for k, what in enumerate(kinds):
        go = mask | (use != k)
        if go.all():
            continue
        it = iter(go.reshape(-1))
        b.grid(front, U, what, g, flip=True, hole=lambda _: next(it))
        deep = np.full(y.shape, bool(inside)) if inside_from is None or not inside else y > inside_from
        for part, colour in ((deep, inside), (~deep, what)):
            if (part & ~go).any():
                it = iter((go | ~part).reshape(-1))
                b.grid(back, U, has(colour), g2, flip=False, hole=lambda _: next(it))
    edge = has(trim) if trim else kinds[0]

    def side(f, k, u, flip, gone):
        q = np.stack([f, k])
        w = np.stack([u, u + .01])
        it = iter(gone)
        b.grid(q, w, edge, g3, flip=flip, hole=lambda _: next(it))
    side(front[0], back[0], U[0], False, mask[0]), side(front[-1], back[-1], U[-1], True, mask[-1])
    if not wrap:
        side(front[:, 0], back[:, 0], U[:, 0], True, mask[:, 0]), side(front[:, -1], back[:, -1], U[:, -1], False, mask[:, -1])
    return front, N


def net(w, h, cell):
    """a flat piece of cloth, w wide and h long: its net and the number of every point"""
    m, n = max(4, int(round(w / cell))) + 1, max(4, int(round(h / cell))) + 1
    X, Y = np.meshgrid(np.linspace(-w / 2, w / 2, m), np.linspace(0, h, n))
    return X, Y, np.arange(n * m).reshape(n, m)


def _tris(ids):
    a, b, c, d = (q.reshape(-1) for q in (ids[:-1, :-1], ids[1:, :-1], ids[1:, 1:], ids[:-1, 1:]))
    return np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])


def _into(b, q, at, turn, tilt=0., roll=0.):
    b.take(q, place(at, turn, tilt, roll))


def clothes_peg(b, at, along=(1, 0, 0), tile='grey'):
    """a split wooden peg over a line: two legs, a round head, and a band of willow that keeps them together. at: the line"""
    f = unit(np.asarray(along, float))
    o = unit(np.cross(f, UP))
    q = np.asarray(at, float)
    t = has(tile)
    for s in (-1, 1):
        b.tube([q + UP * .030 + o * s * .0055, q - UP * .010 + o * s * .0085, q - UP * .052 + o * s * .0125], [.0070, .0062, .0045], 6, t, up=f, flat=1.25)
    b.lathe([(.001, -.006), (.0105, -.004), (.0125, .004), (.0095, .012), (.001, .015)], 8, q + UP * .034, t, .02)
    b.lathe([(.0125, -.004), (.0140, -.002), (.0140, .003), (.0125, .005)], 8, q + UP * .018, has('rope'), 0)


# ============================================================ cloth that hangs and lies
def sheet(b, at, w=.8, h=.7, tile='undyed', turn=0., seed=0, over=.16, pegs=True, bands=(), cell=.045, tight=.86, thick=.006, line=.008, fringe=None, askew=0.):
    """over a line, a pole or a rail that runs from left to right through `at`: hangs down in front by h and behind by `over`. bands: stripes, from its front edge up.
    pegs: with clothes pegs. tight: how far the pegs are pulled apart (1: no folds)"""
    r = np.random.default_rng(seed)
    X, Y, ids = net(w, h + over, cell)
    v = Y - over - askew * X                                     # below zero: behind
    rest = np.stack([X, -Y, 0 * X], -1).reshape(-1, 3)
    start = np.stack([X * (tight + .02), -np.abs(v) + line, np.where(v < 0, -1, 1) * np.minimum(np.abs(v) * .3 + .006, .02) + .012 * np.sin(X * 23 + seed) * np.minimum(np.abs(v) * 6, 1)], -1).reshape(-1, 3)
    e, k = drape.edges_of(ids)
    row = np.abs(v).argmin(0)                                    # which point of each column lies on the line
    m = ids.shape[1]
    many = max(2, int(round(w / .42)) + 1) if pegs else m
    cols = np.unique(np.round(np.linspace(1 if pegs else 0, m - 2 if pegs else m - 1, many)).astype(int))
    held = ids[row[cols], cols]
    goal = np.stack([X[0, cols] * (tight if pegs else .955), np.full(len(cols), line + thick / 2), 0. * cols], 1)
    side = np.where(np.abs(v) < line * 2, 0, np.sign(v)).reshape(-1)

    def apart(x):                                                # what hangs behind stays behind
        z = np.where(side > 0, np.maximum(x[:, 2], thick), np.where(side < 0, np.minimum(x[:, 2], -thick), x[:, 2]))
        return np.stack([x[:, 0], x[:, 1], z], 1)
    apart.key = ('apart', thick)
    x = drape.fall(rest, start, e, k, held, goal, [drape.rod((-3, 0, 0), (3, 0, 0), line + thick * .5), apart], bend=.03 + .05 * r.random(), near=.016, seed=seed, steps=240)
    P = x.reshape(*ids.shape, 3)
    q = Bag(seed + 1)
    L = h + over
    skin(q, *_cat(P, np.stack([X, Y], -1), 2), tile, thick, (1, 1, 1, 1), bands=[(L - z, L - a, t) for a, z, t in bands])
    if fringe:
        low = P[-1]
        for i in np.linspace(0, m - 1, int(w / .022)):
            p = low[int(i)] * (1 - i % 1) + low[min(int(i) + 1, m - 1)] * (i % 1)
            q.tube([p, p - UP * .02 + v3(*r.normal(0, .003, 3)), p - UP * .045 + v3(*r.normal(0, .006, 3))], [.0042, .0036, .0024], 4, has(fringe), caps=False)
    if pegs:
        for c in goal:
            clothes_peg(q, c - UP * line)
    _into(b, q, at, turn)
    return P


def towel(b, at, w=.42, h=.62, tile='undyed', turn=0., seed=0, bands=((.05, .075, 'red'), (.09, .10, 'red')), askew=None, **more):
    """over a rail, with woven stripes and a fringe"""
    return sheet(b, at, w, h, tile, turn, seed, over=h * .55, pegs=False, bands=bands, fringe=more.pop('fringe', tile), cell=.036, askew=(.16 * math.sin(seed * 2.4 + 1) if askew is None else askew), **more)


def on_peg(b, at, w=.45, h=.60, tile='indigo', turn=0., seed=0, bands=(), cell=.042, loop=True, thick=.006, corner=.5):
    """a cloth hung up on one peg or hook at the wall, by the loop at its edge (corner .5: in the middle, 0: by its corner). at: the peg, turn: away from the wall"""
    tile = _hood_colour(tile)
    X, Y, ids = net(w, h, cell)
    rest = np.stack([X, -Y, 0 * X], -1).reshape(-1, 3)
    m = ids.shape[1]
    c = int(round(corner * (m - 1)))
    squeeze = .55
    start = np.stack([(X - X[0, c]) * squeeze, -Y - np.abs(X - X[0, c]) * .75, .05 + .035 * np.cos((X - X[0, c]) * 34)], -1).reshape(-1, 3)
    e, k = drape.edges_of(ids)
    x = drape.fall(rest, start, e, k, [ids[0, c]], np.array([[0, -.035 if loop else -.01, .018]]), [drape.wall(.006)], bend=.05, near=.014, seed=seed, steps=300)
    P = x.reshape(*ids.shape, 3)
    q = Bag(seed + 2)
    skin(q, *_cat(P, np.stack([X, Y], -1), 2), tile, thick, bands=[(h - z, h - a, t) for a, z, t in bands])
    if loop:
        q.tube(q.bend([v3(-.008, -.040, .018), v3(-.010, -.012, .018), v3(0, .010, .018), v3(.010, -.012, .018), v3(.008, -.040, .018)], 3), .0028, 5, has(tile))
    _into(b, q, at, turn)
    return P


def over_edge(b, at, w=.5, h=.7, tile='undyed', turn=0., seed=0, lies=.4, deep=.6, bands=(), cell=.036, thick=.006, askew=.15, wrinkled=.02):
    """thrown over the edge of a table, a bench or a tub: `lies` of its length lies on top, the rest hangs down in front. at: the middle of that edge, on top; turn: outwards"""
    r = np.random.default_rng(seed)
    X, Y, ids = net(w, h, cell)
    rest = np.stack([X, -Y, 0 * X], -1).reshape(-1, 3)
    on = h * lies
    c, s = math.cos(askew), math.sin(askew)
    A, B = X * c - (Y - on) * s, X * s + (Y - on) * c
    no = Noise(seed + 3, 16)
    start = np.stack([A * .80, .03 + .035 * np.cos(A * 46 + seed) * (.6 + .4 * np.cos(B * 9)) + wrinkled * (1 + no(np.stack([A, B, 0 * A], -1), .11)) + .03, B * .93], -1).reshape(-1, 3)
    e, k = drape.edges_of(ids)
    m = ids.shape[1]                                             # what lies on top holds it: a few places stay where they are
    held = [ids[1, 1], ids[1, m // 2], ids[1, m - 2], ids[max(2, int(on / h * len(ids) * .55)), m // 3], ids[max(2, int(on / h * len(ids) * .6)), m * 2 // 3]]
    goal = start[held] * [1.03, 0, 1] + [0, thick * 1.1, 0]
    goal[1, 1] += .018
    x = drape.fall(rest, start, e, k, held, goal, [drape.block((0, -.4 + thick, -deep / 2 + thick), (w * 3, .4, deep / 2), .014)], bend=.10, near=.014, seed=seed, steps=260, grip=.93)
    P, U = _cat(x.reshape(*ids.shape, 3), np.stack([X, Y], -1), 2)
    P = drape.block((0, -.4 + thick * 1.6, -deep / 2 + thick * 1.6), (w * 3, .4, deep / 2), .003)(P.reshape(-1, 3)).reshape(P.shape)      # also between the points
    q = Bag(seed + 3)
    skin(q, P, U, tile, thick, bands=[(h - z, h - a, t) for a, z, t in bands])
    _into(b, q, at, turn)
    return P


def heap(b, at, r=.22, tile='red', seed=0, size=None, cell=.036, turn=0., high=.18):
    """a cloth dropped as it is, into a basket or a tub (r: how wide that is there) or on the floor. at: what it lies on. Use two or three of different colours in one basket"""
    rr = np.random.default_rng(seed)
    w = size or r * 3.4
    X, Y, ids = net(w, w * .9, cell)
    rest = np.stack([X, -Y, 0 * X], -1).reshape(-1, 3)
    a = X * TAU / w
    d = np.hypot(X, Y - w * .45)
    an = np.arctan2(Y - w * .45, X)
    f = r / (w * .62)
    start = np.stack([X * f * .9, high * (1.25 - d / w) + .05 * np.sin(an * 5 + seed) * d / w * 3 + .03, (Y - w * .45) * f * .9], -1).reshape(-1, 3)

    def tub(x):
        n = np.hypot(x[:, 0], x[:, 2])
        k = np.minimum(1, r / np.maximum(n, 1e-6))
        return np.stack([x[:, 0] * k, np.maximum(x[:, 1], .004), x[:, 2] * k], 1)
    tub.key = ('tub', r)
    e, k = drape.edges_of(ids)
    x = drape.fall(rest, start, e, k, (), None, [tub], bend=.07, near=.030, seed=seed, steps=260, grip=.6, noise=.004)
    P = x.reshape(*ids.shape, 3)
    q = Bag(seed + 4)
    skin(q, *_cat(P, np.stack([X, Y], -1), 2), tile, .007)
    _into(b, q, at, turn)
    return float(P[..., 1].max())


def bundle(b, at, r=.20, tile='red', turn=0., seed=0, knot=None):
    """somebody's washing, tied up in a cloth: pleats run up into the knot, its corners stick out of it and flop over"""
    rr = np.random.default_rng(seed + 900)
    q = Bag(seed + 900)
    many = int(rr.integers(8, 12))
    ph, am = rr.uniform(0, TAU, 5), rr.uniform(.5, 1., 5)
    lump = lambda A, h: .10 * np.sin(A * 2 + ph[0]) * am[0] + .06 * np.sin(A * 3 + ph[1])

    def folds(A, h):
        t = np.clip(h / (1.40 * r), 0, 1)
        a = A + .25 * np.sin(A * 2 + ph[2])
        return 1 + lump(A, h) * (1 - t) + (.03 + .26 * t ** 2.2) * (np.abs(np.sin(a * many / 2 + ph[3])) - .6) + .03 * np.sin(A * 5 + h / r * 3 + ph[4])
    prof = [(.001, .002), (.55 * r, 0), (.80 * r, .06 * r), (.97 * r, .28 * r), (1.0 * r, .52 * r), (.90 * r, .78 * r), (.70 * r, .98 * r), (.46 * r, 1.14 * r), (.27 * r, 1.27 * r), (.17 * r, 1.36 * r), (.15 * r, 1.42 * r)]
    q.lathe(prof, many * 4, (0, 0, 0), has(tile), 0., 0., shape=folds)
    top = v3(0, 1.40 * r, 0)
    an = np.linspace(0, TAU, 13)[:-1]
    for k in range(2):                                           # the knot: one corner round the others, twice
        q.ring(np.array([top + v3(math.cos(a) * .15 * r, (.03 - .10 * k) * r + .05 * r * math.sin(a + k * 2.4), math.sin(a) * .15 * r) for a in an]), .068 * r, 8, has(knot or tile))
    n = 3 if seed % 3 else 4
    for k in range(n):
        a = TAU * k / n + rr.uniform(-.35, .35)
        o, s = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a))
        long, up = r * rr.uniform(.75, 1.15), rr.uniform(.35, .8)
        t = np.linspace(0, 1, 6)
        w = r * np.array([.11, .24, .33, .30, .19, .03])
        mid = top + UP * .03 * r + t[:, None] * long * .75 * o + (np.sin(t * 2.5) * up * r * .55 - t ** 2 * r * .55)[:, None] * UP
        x = np.linspace(-1, 1, 5)
        P = np.array([[m + s * w_ * e + UP * (abs(e) ** 1.5 * .55 * w_ * (1 if k % 2 else -1) * (.4 + tt)) for e in x] for m, w_, tt in zip(mid, w, t)])
        U = np.array([[(w_ * e + .5 + k, tt * long) for e in x] for w_, tt in zip(w, t)])
        skin(q, *_cat(P, U, 2), has(tile), .006)
    _into(b, q, at, turn)


# ------------------------------------------------------------ folded
def fold(b, at, w=.34, d=.26, layers=4, tile='red', turn=0., seed=0, thick=.011, band=None, soft=1.):
    """one piece, folded as a washer folds: a round fold in front, the layers show at its sides. at: the middle of its foot. Gives how high it is"""
    r = np.random.default_rng(seed)
    q = Bag(seed + 5)
    t = thick
    # its middle line, seen from the side: to and fro
    path = []
    for k in range(layers):
        y = t * (k + .5)
        z0, z1 = -d / 2 + t * .8 + r.uniform(0, .012), d / 2 - t * .6 - r.uniform(0, .008)
        s = 1 if k % 2 == 0 else -1
        zs = np.linspace(z0, z1, 6)[::s]
        path += [(z, y) for z in zs]
        if k < layers - 1:                                      # the bend up into the next one
            zc = z1 if s > 0 else z0
            for a in np.linspace(-math.pi / 2, math.pi / 2, 5)[1:-1]:
                path.append((zc + s * math.cos(a) * t * .62, y + t / 2 + math.sin(a) * t * .5))
    path = np.array(path)
    n = 9
    xs = np.linspace(-.5, .5, n)
    no = Noise(seed + 9, 16)
    X = xs[None] * w * (1 + .02 * no(np.stack([path[:, :1] * 0 + path[:, 1:] * 60, path[:, :1] * 3, path[:, :1] * 0], -1), 1.))
    high = layers * t
    lift = (path[:, 1:] / high) ** 1.5                           # the pile is loose: upper layers lie softly on the lower ones
    Yy = path[:, 1:] * (1 - .26 * soft * np.abs(xs[None] * 2) ** 3) + lift * soft * .010 * no(np.stack([X * 9, path[:, :1] * 9 + 0 * X, 0 * X + seed], -1), 1.)
    P = np.stack([X, Yy, path[:, :1] + 0 * X + .006 * np.sin(xs[None] * 9 + seed)], -1)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    U = np.stack([X, L[:, None] + 0 * X], -1)
    skin(q, P, U, tile, t * .80, (0, 0, 0, 0), bands=[(L[-1] - z, L[-1] - a, c) for a, z, c in (band or ())])
    # a hem along its last layer, where one sees it
    _into(b, q, at, turn)
    return high * (1 + .02 * soft)


def pile(b, at, w=.34, d=.26, tiles=('red', 'ochre', 'sage'), turn=0., seed=0, layers=None, bands=True):
    """folded pieces on each other, none quite over the other. Gives how high it is"""
    r = np.random.default_rng(seed)
    y = 0.
    for k, t in enumerate(tiles):
        n = layers or int(r.integers(3, 6))
        other = tiles[(k + 1) % len(tiles)]
        y += fold(b, np.asarray(at, float) + UP * y + v3(r.uniform(-.008, .008), 0, r.uniform(-.006, .006)), w * r.uniform(.88, 1.), d * r.uniform(.9, 1.), n, t, turn + r.uniform(-.10, .10), seed * 31 + k, r.uniform(.009, .0125), [(.02, .035, other)] if bands and k % 3 == 1 and other != t else None) - .001
    return y


def roll(b, at, long=.40, r=.055, tile='indigo', turn=0., seed=0, turns=3.2, tied=True):
    """rolled up, a cord round it; one sees at its ends how it is rolled. at: its middle on the ground, long along x of its own"""
    q = Bag(seed + 6)
    n = int(turns * 11)
    a = np.linspace(0, turns * TAU, n)
    rad = np.linspace(.008, r - .004, n)
    path = np.stack([np.cos(a) * rad, np.sin(a) * rad * .94], 1)
    xs = np.linspace(-.5, .5, 7) * long
    no = Noise(seed + 2, 16)
    P = np.array([[(x + .004 * float(no(v3(k * .1, x * 3, 0), 1.)) + .010 * math.sin(k * .25) * (abs(x) > long * .4), y, z) for x in xs] for k, (z, y) in enumerate(path)])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    U = np.stack([np.repeat(xs[None], n, 0), np.repeat(L[:, None], 7, 1)], -1)
    skin(q, P, U, tile, r / turns * .72, (0, 1, 0, 0), wide=.014)
    if tied:
        for x in (-long * .22, long * .24):
            t = np.linspace(0, TAU, 15)[:-1]
            q.ring(np.stack([0 * t + x + .004 * np.sin(t), np.sin(t) * (r + .002) * .95, np.cos(t) * (r + .002)], 1), .0035, 5, has('rope'))
    _into(b, q, np.asarray(at, float) + UP * r * .95, turn)
    return r * 1.9


def rag(b, at, tile='undyed', turn=0., seed=0, size=.30):
    """a wiping cloth, wrung out and put down"""
    q = Bag(seed + 7)
    r = np.random.default_rng(seed)
    n = 15
    t = np.linspace(-1, 1, n)
    line = np.stack([t * size * .5, .017 + .006 * np.sin(t * 5 + seed), .03 * np.sin(t * 2.4 + seed)], 1)
    a = np.linspace(0, TAU, 13)
    P = np.array([line[k] + np.stack([0 * a, np.maximum(np.sin(a) * rr * .8, -line[k, 1] + .001), np.cos(a) * rr], 1) for k, rr in enumerate(.022 * (1 + 1.1 * np.abs(t) ** 4) * (1 + .0 * t))])
    tw = (t * 2.6)[:, None]
    lob = 1 + .24 * np.cos(a[None] * 4 + tw * 3)
    P = line[:, None] + (P - line[:, None]) * lob[..., None]
    P[..., 1] = np.maximum(P[..., 1], .002)
    U = np.stack([np.repeat(a[None] * .03, n, 0), np.repeat(t[:, None] * size / 2, 13, 1)], -1)
    skin(q, P, U, tile, .004, (0, 0, 0, 0), wrap=True)
    _into(b, q, at, turn)


# ============================================================ hoods
HOOD_ROWS = 23
_HOLE = (5, 12)                                                  # rows between which the face hole lies


def _hood_net(cols, tail=None, side_=1):
    """a hood as somebody would wear it, zero at its hem below, looking along +z. Rows go up from the hem over the head into the tip"""
    n = HOOD_ROWS
    from scipy.interpolate import PchipInterpolator
    s = np.linspace(0, 1, n)
    key = [0, .10, .20, .28, .38, .50, .60, .70, .80, .90, 1.]
    f = lambda v: PchipInterpolator(key, v)(s)
    way = {None: (([.375, .420, .435, .425, .395]), ([-.045, -.110, -.180, -.250, -.315]), 0.), 'fore': ([.385, .425, .400, .330, .255], [-.030, .010, .045, .065, .075], 2.0), 'up': ([.390, .455, .525, .595, .660], [-.030, -.040, -.045, -.045, -.045], .5),
           'out': ([.390, .455, .520, .575, .610], [-.030, -.030, -.020, -.005, .010], 1.6)}[tail]
    cy = f([0, .055, .115, .165, .235, .315, *way[0]])
    cz = f([0, 0, -.004, -.008, -.010, -.016, *way[1]])
    cx = f([0, 0, 0, 0, 0, 0, 0, .02, .05, .085, .12]) * way[2] * side_
    rx = f([.232, .222, .185, .128, .122, .124, .100, .064, .040, .024, .008])
    rz = f([.165, .158, .135, .118, .138, .142, .105, .064, .040, .024, .008])
    C = np.stack([cx, cy, cz], 1)
    d = unit(np.gradient(C, axis=0))
    d[:5] = UP
    a = np.linspace(0, TAU, cols + 1)                            # 0: at the back, half way: the face
    P = np.zeros((n, cols + 1, 3))
    for i in range(n):
        x = unit(v3(1, 0, 0) - d[i] * d[i][0])
        z = np.cross(x, d[i])
        P[i] = C[i] + np.outer(-np.sin(a) * rx[i], x) + np.outer(-np.cos(a) * rz[i], z)
    P[:3, :, 1] -= (np.array([.014, .008, .003])[:, None] * np.cos(a * 2)[None])      # the cape is longer in front and behind
    # the hole: the cells there go, and the points at their edge lie on an egg shape
    r0, r1 = _HOLE
    half = max(3, int(round(cols * .155)))
    c0, c1 = cols // 2 - half, cols // 2 + half
    I, J = np.meshgrid(np.arange(n), np.arange(cols + 1), indexing='ij')
    A, B = (J - cols / 2) / half, (I - (r0 + r1) / 2) / ((r1 - r0) / 2)
    rho = np.maximum(np.abs(A), np.abs(B))
    ang = np.stack([A, B], -1) / np.maximum(np.hypot(A, B), 1e-9)[..., None]
    w = np.clip((rho - 1) / 1.3, 0, 1)[..., None]
    q = ang * rho[..., None] * [1.0, 1.0] * (1 - w) + np.stack([A, B], -1) * w
    from scipy.interpolate import RegularGridInterpolator
    look = RegularGridInterpolator((np.arange(n), np.arange(cols + 1)), P)
    k = (rho > .6) & (rho < 2.3)
    Pn = P.copy()
    Pn[k] = look(np.stack([np.clip(q[..., 1] * (r1 - r0) / 2 + (r0 + r1) / 2, 0, n - 1), np.clip(q[..., 0] * half + cols / 2, 0, cols)], -1)[k])
    hole = np.zeros((n - 1, cols), bool)
    hole[r0:r1, c0:c1] = True
    loop = [(r0, j) for j in range(c0, c1)] + [(i, c1) for i in range(r0, r1)] + [(r1, j) for j in range(c1, c0, -1)] + [(i, c0) for i in range(r1, r0, -1)]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))])
    U = np.stack([a[None] * np.maximum(rx, .05)[:, None] * 0 + a[None] * .15, np.repeat(-L[:, None], cols + 1, 1)], -1)
    return Pn, U, hole, loop


_WORN = {}


def _hood_fall(how, seed, cols=24):
    """the hood when it has fallen: 'peg' (by a loop inside its crown), 'line' (head down, by its hem), 'lies' (on a table, on its back), 'side' (thrown down)"""
    key = (how, seed, cols)
    if key in _WORN:
        return _WORN[key]
    r = np.random.default_rng(seed + 11)
    P, U, hole, loop = _hood_net(cols)
    n = len(P)
    ids = np.arange(n * cols).reshape(n, cols)
    inner = np.zeros((n, cols), bool)                             # points in the middle of the hole are not there
    r0, r1 = _HOLE
    c0, c1 = loop[0][1], loop[0][1] + (len(loop) - 2 * (r1 - r0)) // 2
    inner[r0 + 1:r1, c0 + 1:c1] = True
    ids2 = np.where(inner, -1, ids)
    e, k = drape.edges_of(ids2, wrap=True, far=2)
    # no thread runs across the hole
    row, col = e // cols, e % cols
    inside = lambda i, j: (i > r0) & (i < r1) & (j > c0) & (j < c1)
    mi, mj = row.mean(1), col.mean(1)
    near_ = np.abs(col[:, 0] - col[:, 1]) < cols / 2
    keep = ~(near_ & inside(mi, mj))
    e, k = e[keep], k[keep]
    rest = P[:, :-1].reshape(-1, 3)
    # the rolled seam round the face keeps its round shape better than the cloth: longer threads along it
    lp = np.array([ids[i, j % cols] for i, j in loop])
    m = len(lp)
    more = np.concatenate([np.stack([lp, np.roll(lp, -q)], 1) for q in (2, 3)] + [np.stack([lp[:m // 2], lp[m // 2:m // 2 * 2]], 1)])
    e, k = np.concatenate([e, more]), np.concatenate([k, np.full(len(more), .30)])
    faces = np.concatenate([np.stack([ids[:-1], ids[1:], np.roll(ids, -1, 1)[1:]], -1).reshape(-1, 3), np.stack([ids[:-1], np.roll(ids, -1, 1)[1:], np.roll(ids, -1, 1)[:-1]], -1).reshape(-1, 3)])
    faces = faces[~inner.reshape(-1)[faces].any(1)]
    flip = r.choice([-1, 1])
    begin = _hood_net(cols, {'peg': 'fore', 'line': 'up', 'lies': 'out', 'side': 'out'}[how], flip)[0][:, :-1].reshape(-1, 3)
    x = begin.copy()
    if how == 'peg':
        c = begin.reshape(n, cols, 3)[14, 0]                       # at the back of the crown, where the loop is
        i = np.argsort(np.linalg.norm(begin - c, axis=1))[:4]
        x[:, 2] += -begin[:, 2].min() + .03                      # in front of the wall
        goal = x[i] * [.5, 1, .55]
        goal[:, 2] = np.maximum(goal[:, 2] * .0 + .035, .02) + np.linspace(-.006, .006, 4)
        goal[:, 0] = np.linspace(-.008, .008, 4)
        got = drape.fall(rest, x, e, k, i, goal, [drape.wall(.007)], bend=.16, air=2.6, faces=faces, near=.020, seed=seed, steps=300)
        got = got - goal.mean(0) * [1, 1, 0] - [0, .004, 0]
    elif how == 'line':
        x = begin * [-1, -1, 1]                                    # head down, the face still looks at whoever comes
        cc = [int(round(cols * q)) % cols for q in (.25, .75)]
        i = np.array([ids[0, (q + o) % cols] for q in cc for o in (0,)])
        i = np.concatenate([i, [ids[0, int(cols * q)] for q in (.18, .32, .68, .82)]])
        goal = x[i].copy()
        wide = .205 * r.uniform(.93, 1.)
        goal[:, 0] = np.sign(goal[:, 0]) * np.array([wide, wide, wide - .02, wide - .02, wide - .02, wide - .02])
        goal[:, 1] = -.004
        goal[:, 2] = np.sign(goal[:, 2]) * np.array([0, 0, .006, .006, .006, .006])
        got = drape.fall(rest, x, e, k, i, goal, [], bend=.14, air=1.9, faces=faces, near=.020, seed=seed, steps=300)
    else:
        a = math.radians(-88 if how == 'lies' else 0)
        x = begin - begin.mean(0)
        if how == 'side':
            b_ = math.radians(80) * flip
            x = x @ np.array([[math.cos(b_), -math.sin(b_), 0], [math.sin(b_), math.cos(b_), 0], [0, 0, 1]]).T
        x = x @ np.array([[1, 0, 0], [0, math.cos(a), -math.sin(a)], [0, math.sin(a), math.cos(a)]]).T
        x[:, 1] += -x[:, 1].min() + .01
        # its face stays above its back: from the back of the head both ways round to the seam
        under = np.array([(i, j) for i in range(int(n * .60)) for j in range(cols) if math.cos(TAU * j / cols) > .05])
        lower, upper = ids[under[:, 0], under[:, 1]], ids[under[:, 0], (cols // 2 - under[:, 1]) % cols]
        there = ~inner.reshape(-1)[upper] & ~inner.reshape(-1)[lower]
        lower, upper = lower[there], upper[there]

        def apart(x):
            y = x.copy()
            d = np.maximum(0, .012 - (x[upper, 1] - x[lower, 1]))
            y[upper, 1] += d
            return y
        apart.key = 'face up, tail free'
        got = drape.fall(rest, x, e, k, (), None, [drape.floor(.006), apart], bend=.20, air=1.3, faces=faces, near=.022, seed=seed, steps=240, grip=.8)
        got[:, [0, 2]] -= got[~inner.reshape(-1)].mean(0)[[0, 2]]
    Q = got.reshape(n, cols, 3)
    Q = np.concatenate([Q, Q[:, :1]], 1)
    out = (Q, U, hole, loop, how)
    _WORN[key] = out
    return out


def _hood(b, how, s, tile, trim, lining, seed, thick, patch, cols):
    Q, U, hole, loop, _ = _hood_fall(how, seed, cols)
    mirror = how == 'line'
    tile = _hood_colour(tile)
    P = Q * s
    u = U * s + np.random.default_rng(seed).random(2)
    # rows downwards for `skin`: from the tip to the hem
    A, V, H = P[::-1], u[::-1], hole[::-1]
    if mirror:
        A, V, H = A[:, ::-1], V[:, ::-1], H[:, ::-1]
    A = _patched(A, H)
    Ha = H if COARSE[0] else np.repeat(np.repeat(H, 2, 0), 2, 1)
    A2, V2 = (A, V) if COARSE[0] else _round(A, V)
    front, N = skin(b, A2, V2, tile, thick, (0, 1, 0, 0), wide=.024 * s, wrap=True, inside=lining, holes=Ha, trim=trim, inside_from=V[int(len(V) * .33), 0, 1])      # nobody looks into its tail
    P2 = A2[::-1] if not mirror else A2[::-1, ::-1]
    # a cord sewn round the face
    ring = np.array([P2[i, j] for i, j in _twice(loop)])
    b.ring(ring, .0085 * s, 6, has(trim or tile))
    # the very tip: a small knot, so that it hangs
    tip = P[-1].mean(0)
    d = unit(tip - P[-3].mean(0))
    b.lathe([(.001, -.012), (.0105, -.007), (.0125, .002), (.008, .011), (.001, .014)], 9, tip + d * .004, has(trim or tile), .05, axis=d)
    return P


COARSE = [False]                                              # for a weak phone, see plainer.py


def _twice(loop):
    """the same way round the hole in a net of twice as many points"""
    if COARSE[0]:
        return loop
    out = []
    for (i, j), (k, l) in zip(loop, loop[1:] + loop[:1]):
        out += [(2 * i, 2 * j), (i + k, j + l)]
    return out


def _round(P, U):
    """twice as many points, softly bent, its last column is its first"""
    from scipy.interpolate import CubicSpline
    n, m = P.shape[:2]
    P = P.copy()
    P[:, -1] = P[:, 0]
    a, b = np.linspace(0, n - 1, 2 * n - 1), np.linspace(0, m - 1, 2 * m - 1)
    Q = CubicSpline(np.arange(m), P, axis=1, bc_type='periodic')(b)
    Q = CubicSpline(np.arange(n), Q, axis=0)(a)
    V = CubicSpline(np.arange(m), U, axis=1)(b)
    return Q, CubicSpline(np.arange(n), V, axis=0)(a)


def _patched(A, H):
    """points in the middle of the hole are nowhere: they get the middle of the others, so that nothing bends towards them"""
    A = A.copy()
    n, m = H.shape
    use = np.zeros((n + 1, m + 1), bool)
    for di in (0, 1):
        for dj in (0, 1):
            use[di:n + di, dj:m + dj] |= ~H
    lost = ~use
    for _ in range(60):
        q = (np.roll(A, 1, 0) + np.roll(A, -1, 0) + np.roll(A, 1, 1) + np.roll(A, -1, 1)) / 4
        A[lost] = q[lost]
    return A


def hood(b, at, tile='red', turn=0., s=1., seed=0, trim=None, lining=None, peg=False, thick=.007, cols=24):
    """somebody's hood on a peg at the wall, its tip flopped over. at: where the peg leaves the wall, turn: away from the wall. peg: with a wooden peg.
    lining: another colour inside. 0.42 m high at s = 1, a child's is .7"""
    q = Bag(seed + 20)
    _hood(q, 'peg', s, tile, trim, lining, seed % 7, thick, None, cols)
    if peg:
        wooden_peg(q, (0, -.012, 0))
    _into(b, q, at, turn)


def hood_on_line(b, at, tile='red', turn=0., s=1., seed=0, trim=None, lining=None, pegs=True, thick=.007, cols=24):
    """head down on the washing line, by its hem, as it dries best. at: the line, that runs from left to right"""
    q = Bag(seed + 40)
    P = _hood(q, 'line', s, tile, trim, lining, seed % 7, thick, None, cols)
    if pegs:
        for x in (P[0, :, 0].min() + .012 * s, P[0, :, 0].max() - .012 * s):
            clothes_peg(q, (x, 0, 0))
    _into(b, q, at, turn)
    return P


def hood_lying(b, at, tile='red', turn=0., s=1., seed=0, trim=None, lining=None, side=False, thick=.007, cols=24):
    """on a table, a shelf or the floor. side: another five ways of lying. It is lined with a darker wool, so that one sees where one looks into it"""
    q = Bag(seed + 60)
    lining = lining or dict(brown='indigo', mauve='indigo').get(_hood_colour(tile), 'brown')
    _hood(q, 'lies', s, tile, trim, lining, seed % 5 + (5 if side else 0), thick, None, cols)
    _into(b, q, at, turn)


def wooden_peg(b, at, long=.095, tile='grey', out=(0, 0, 1), r=.011):
    """a turned peg in a wall or a board, a little upwards, with a round head. at: where it leaves the wall"""
    o = unit(np.asarray(out, float) + UP * .16)
    b.lathe([(.001, -.02), (r * .95, -.02), (r, long * .3), (r * .8, long * .72), (r * 1.25, long * .86), (r * 1.35, long * .94), (r * .8, long), (.001, long)], 10, at, has(tile), .02, axis=o)


# ============================================================ clothes
def apron(b, at, tile='brown', turn=0., seed=0, s=1., pocket='indigo', spots=None):
    """hung up by its neck band. at: the peg, turn: away from the wall"""
    tile = _hood_colour(tile)
    cell = .045
    W, H = .62, .84
    X, Y, ids = net(W, H, cell)
    half = np.interp(Y[:, 0], [0, .24, .33, H], [.13, .15, .29, .31])      # the bib is narrow, below the waist it goes round
    Xr = X / (W / 2) * half[:, None]
    rest = np.stack([Xr, -Y, 0 * X], -1).reshape(-1, 3)
    m = ids.shape[1]
    start = np.stack([Xr * .82, -Y - .10, .030 + .016 * np.cos(Xr * 30 + seed)], -1).reshape(-1, 3)
    e, k = drape.edges_of(ids)
    x = drape.fall(rest, start, e, k, [ids[0, 0], ids[0, -1], ids[0, 1], ids[0, -2]], np.array([[-.108, -.150, .016], [.108, -.150, .016], [-.090, -.153, .019], [.090, -.153, .019]]), [drape.wall(.006)], bend=.16, near=.013, seed=seed, steps=300)
    P = x.reshape(*ids.shape, 3)
    q = Bag(seed + 80)
    skin(q, *_cat(P, np.stack([Xr, Y], -1), 2), tile, .006)
    # its neck band over the peg, and the two strings
    a, c = P[0, 0], P[0, -1]
    q.tube(q.bend([a - UP * .01, a * [.62, .5, 1], v3(-.012, .010, .018), v3(.012, .010, .018), c * [.62, .5, 1], c - UP * .01], 3), .0075, 6, has(tile), flat=.35, up=(0, 0, 1))
    w = int(np.abs(Y[:, 0] - .34).argmin())
    r = np.random.default_rng(seed)
    for j, sg in ((0, -1), (m - 1, 1)):
        p = P[w, j]
        q.tube(q.bend([p, p + v3(sg * .018, -.05, .008), p + v3(sg * .012, -.20, .004), p + v3(sg * .030, -.34 - r.uniform(0, .06), .006)], 4), .005, 5, has(tile), flat=.4, up=(0, 0, 1))
    if pocket:                                                  # sewn on where one's hands are
        i0, i1 = int(.46 / H * (len(P) - 1)), int(.66 / H * (len(P) - 1))
        j0, j1 = m // 2 - 2, m // 2 + 3
        di, dj = np.gradient(P, axis=0), np.gradient(P, axis=1)
        N = unit(np.cross(di, dj))
        piece = (P + N * .010)[i0:i1 + 1, j0:j1 + 1].copy()
        piece[0] += N[i0, j0:j1 + 1] * .010
        skin(q, piece, np.stack([Xr, Y], -1)[i0:i1 + 1, j0:j1 + 1], pocket, .006, wide=.014)
    _into(b, q, at, turn, 0, 0)


def _tube_net(rings, cols):
    """rings [(middle, half wide, half deep)] from above to below"""
    a = np.linspace(0, TAU, cols + 1)
    P = np.array([np.asarray(c, float) + np.stack([-np.sin(a) * w, 0 * a, -np.cos(a) * d], 1) for c, w, d in rings])
    return P


def _tube_fall(P, pins, goal, solid, seed, bend=.10, air=1.2, steps=260, near=.013, start=None):
    n, m = P.shape[0], P.shape[1] - 1
    ids = np.arange(n * m).reshape(n, m)
    e, k = drape.edges_of(ids, wrap=True)
    rest = P[:, :-1].reshape(-1, 3)
    f = np.concatenate([np.stack([ids[:-1], ids[1:], np.roll(ids, -1, 1)[1:]], -1).reshape(-1, 3), np.stack([ids[:-1], np.roll(ids, -1, 1)[1:], np.roll(ids, -1, 1)[:-1]], -1).reshape(-1, 3)])[:, ::-1]
    x = drape.fall(rest, rest if start is None else start[:, :-1].reshape(-1, 3), e, k, [ids[i, j % m] for i, j in pins], goal, solid, bend=bend, air=air, faces=f, near=near, seed=seed, steps=steps)
    Q = x.reshape(n, m, 3)
    return np.concatenate([Q, Q[:, :1]], 1)


def _tube_uv(P, r):
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P.mean(1), axis=0), axis=1))])
    m = P.shape[1]
    w = np.linalg.norm(np.diff(P[len(P) // 2], axis=0), axis=1).sum()
    return np.stack(np.meshgrid(np.linspace(0, w, m), L), -1) + r.random(2)


def shirt(b, at, tile='sage', turn=0., seed=0, s=1., pegs=False, trim=None, wall=True, length=.74):
    """a tunic. Its sleeves hang straight down beside it. wall: on a peg at the wall by the band in its neck, else on a line by both shoulders. at: peg or line"""
    r = np.random.default_rng(seed)
    q = Bag(seed + 100)
    cols = 24
    ys = np.linspace(0, length, 16)
    tile = _hood_colour(tile) if wall else tile
    hw = np.interp(ys, [0, .03, .08, .25, .45, length], [.115, .185, .225, .225, .235, .275])
    hd = np.interp(ys, [0, .03, .08, .25, length], [.075, .085, .100, .105, .12])
    P = _tube_net([((0, -y - .02 * (y < .01), 0), w, d) for y, w, d in zip(ys, hw, hd)], cols)
    P[0, :, 1] -= .035 * (1 + np.cos(np.linspace(0, TAU, cols + 1) - math.pi)) / 2      # the neck is lower in front
    if wall:
        start = P * [.92, 1, .55] + v3(0, -.03, .085)
        pins = [(0, 0), (0, 1), (0, cols - 1)]
        goal = np.array([[0, -.028, .020], [-.014, -.031, .021], [.014, -.031, .021]])
        solid = [drape.wall(.007)]
    else:
        start = P * [1, 1, .4]
        left, right = cols // 4, cols * 3 // 4
        pins = [(1, left), (1, right), (1, left - 1), (1, right + 1)]
        goal = np.array([[-.165, -.004, 0], [.165, -.004, 0], [-.155, -.006, -.006], [.155, -.006, -.006]])
        solid = []
    Q = _tube_fall(P, pins, goal, solid, seed, start=start, air=1.0)
    U = _tube_uv(P, r)
    trim = trim or tile
    skin(q, *_round(Q, U), tile, .007, (1, 1, 0, 0), wrap=True, bands=[(U[-1, 0, 1] - .052, U[-1, 0, 1] - .030, trim)] if trim != tile else ())
    # the sleeves: their upper rings are sewn to the body where the arms would come out
    for sg, c in ((-1, cols // 4), (1, cols * 3 // 4)):
        hub = Q[1:5, [(c - 1) % cols, c, (c + 1) % cols]].reshape(-1, 3).mean(0)
        out = unit(np.array([sg, 0, 0.]) + 0)
        k = 12
        a = np.linspace(0, TAU, k + 1)
        rings = []
        for i, t in enumerate(np.linspace(0, 1, 11)):
            rings.append((hub + v3(sg * (.012 + .055 * math.sin(min(t * 3, 1) * math.pi / 2)), .035 - t * .50 - .02, 0), .062 - .018 * t, .060 - .018 * t))
        S = _tube_net(rings, k)
        t0 = S[0].copy()                                         # its first ring stands upright in the shoulder
        S[0] = hub + np.stack([0 * a - sg * .004, .020 + np.cos(a) * .062 - .02, -np.sin(a) * .05 * sg], 1)
        d = [np.linalg.norm(np.roll(S[0][:-1], j, 0) - t0[:-1], axis=1).sum() for j in range(k)]
        j = int(np.argmin(d))
        S[0] = np.concatenate([np.roll(S[0][:-1], j, 0), np.roll(S[0][:-1], j, 0)[:1]])
        T = _tube_fall(S, [(0, j) for j in range(k)], S[0][:-1], solid, seed + 3 + sg, air=.9, bend=.12, steps=200)
        skin(q, *_round(T, _tube_uv(S, r)), tile, .006, (0, 1, 0, 0), wrap=True)
    if pegs and not wall:
        for x in (-.165, .165):
            clothes_peg(q, (x, 0, 0))
    if wall:
        q.tube(q.bend([v3(-.012, -.034, .016), v3(-.008, -.006, .016), v3(0, .008, .016), v3(.008, -.006, .016), v3(.012, -.034, .016)], 3), .003, 5, has(trim))
    b.take(q, place(at, turn, size=s))


def trousers(b, at, tile='brown', turn=0., seed=0, s=1., long=.80, patch='indigo'):
    """on the line by their waist, wide ones, tied below with a string. at: the line"""
    r = np.random.default_rng(seed)
    q = Bag(seed + 120)
    cols, k = 24, 15
    # the seat: one ring that becomes two
    ys = np.linspace(0, .24, 6)
    P = _tube_net([((0, -y, 0), w, .075 + .03 * y) for y, w in zip(ys, np.interp(ys, [0, .24], [.205, .222]))], cols)
    left, right = cols // 4, cols * 3 // 4
    Q = _tube_fall(P, [(0, left), (0, right), (0, left + 1), (0, right - 1)], np.array([[-.190, -.004, 0], [.190, -.004, 0], [-.18, -.006, .006], [.18, -.006, .006]]), [], seed, start=P * [1, 1, .5], air=1.2)
    skin(q, *_round(Q, _tube_uv(P, r)), tile, .007, (1, 0, 0, 0), wrap=True)
    low = Q[-1][:-1]
    for sg in (-1, 1):
        half = low[(np.arange(cols // 2 + 1) + (0 if sg < 0 else cols // 2)) % cols]      # its half of the ring, and back along the middle
        mid_a, mid_b = half[0], half[-1]
        n2 = 6
        seam = np.array([mid_b + (mid_a - mid_b) * t + v3(sg * .004, -.05 * math.sin(math.pi * t), 0) for t in np.linspace(0, 1, n2 + 1)[1:-1]])
        top = np.concatenate([half, seam, half[:1]])
        c = top[:-1].mean(0)
        a = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(top, axis=0), axis=1))])
        a = a / a[-1] * TAU
        base = 0. if sg < 0 else math.pi
        rings = [top]
        for t in np.linspace(0, 1, 13)[1:]:
            w = .118 - .040 * t
            round_ = np.stack([-np.sin(a + base) * w, 0 * a, -np.cos(a + base) * w * .8], 1)
            f = min(1., t * 3.)
            y = -t * (long - .24)
            rings.append((c + (top - c) * [1, .4, 1]) * (1 - f) + (c + v3(sg * .012, 0, 0) + round_) * f + v3(0, y, 0))
        S = np.array(rings)
        T = _tube_fall(S, [(0, j) for j in range(len(top) - 1)], top[:-1], [], seed + 7 + sg, air=.8, bend=.12, steps=220)
        skin(q, *_round(T, _tube_uv(S, r)), tile, .007, (0, 1, 0, 0), wrap=True)
        if sg > 0 and patch:                                      # the knee has been mended
            i = 6
            j = int(T[i, :-1, 2].argmax())
            jj = [(j + o) % (len(top) - 1) for o in (-1, 0, 1)]
            di = np.gradient(T, axis=0)
            c0 = T[i].mean(0)
            pc = np.array([[T[ii, x] + unit((T[ii, x] - T[ii, :-1].mean(0)) * [1, 0, 1]) * .017 for x in jj] for ii in (i - 1, i, i + 1)])
            u = np.stack(np.meshgrid([0, .05, .10], [0, .06, .12]), -1)
            skin(q, pc if np.cross(pc[2, 1] - pc[0, 1], pc[1, 2] - pc[1, 0]) @ (pc[1, 1] - c0) > 0 else pc[:, ::-1], u, patch, .004, wide=.010)
    for x in (-.190, .190):
        clothes_peg(q, (x, 0, 0))
    b.take(q, place(at, turn, size=s))


def sock(b, at, tile='ochre', turn=0., seed=0, s=1., toe='red', pegged=True):
    """a long knitted sock on the line, by its cuff. at: the line, its foot looks to the right"""
    q = Bag(seed + 140)
    r = np.random.default_rng(seed)
    p = q.bend([(0, -.002, 0), (.004, -.10, .004), (-.002, -.20, 0), (.004, -.262, .002), (.040, -.305, .006), (.098, -.318, .004), (.140, -.316, 0)], 4)
    n = len(p)
    t = np.linspace(0, 1, n)
    wide = np.interp(t, [0, .08, .3, .5, .62, .72, .9, .97, 1], [.046, .043, .047, .040, .050, .042, .040, .026, .004])
    d = unit(np.gradient(p, axis=0))
    a = np.linspace(0, TAU, 13)
    f = np.interp(t, [0, .1, .6, 1], [.22, .34, .55, .7])
    P = np.array([p[i] + np.outer(np.cos(a) * wide[i], np.cross(d[i], [0, 0, 1])) + np.outer(np.sin(a) * wide[i] * f[i], [0, 0, 1]) for i in range(n)])
    P[..., 2] += .006 * np.sin(np.linspace(0, 9, n) + seed)[:, None]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    U = np.stack(np.meshgrid(a * .045, L), -1)
    skin(q, P, U, tile, .007, (1, 0, 0, 0), wide=.030, wrap=True, bands=[(L[-1] - .05, L[-1] + .01, toe), (.05, .066, toe), (.08, .096, toe)])
    if pegged:
        clothes_peg(q, (0, 0, 0))
    b.take(q, place(at, turn, size=s))


def mitten(b, at, tile='red', turn=0., seed=0, s=1., cuff='undyed', pegged=True, left=False):
    """on the line by its cuff, thumb and all. at: the line"""
    q = Bag(seed + 160)
    a = np.linspace(0, TAU, 13)

    def finger(p, wide, flat, open_, tile, bands=()):
        p = q.bend(p, 3)
        t = np.linspace(0, 1, len(p))
        w = np.interp(t, np.linspace(0, 1, len(wide)), wide)
        d = unit(np.gradient(p, axis=0))
        P = np.array([p[i] + np.outer(np.cos(a) * w[i], np.cross(d[i], [0, 0, 1])) + np.outer(np.sin(a) * w[i] * flat, [0, 0, 1]) for i in range(len(p))])
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        skin(q, P, np.stack(np.meshgrid(a * .04, L), -1), tile, .007, (open_, 0, 0, 0), wide=.024, wrap=True, bands=bands)
    k = -1 if left else 1
    finger([(0, -.002, 0), (0, -.05, 0), (0, -.10, .002), (.002, -.16, .003), (.002, -.205, .002), (.002, -.228, 0)], [.044, .040, .046, .056, .058, .054, .046, .034, .004], .42, 1, tile, [(-.01, .044, cuff)])
    finger([(k * .030, -.090, 0), (k * .055, -.118, .002), (k * .076, -.150, .002), (k * .083, -.172, 0)], [.020, .024, .023, .018, .003], .72, 0, tile)
    if pegged:
        clothes_peg(q, (0, 0, 0))
    b.take(q, place(at, turn, size=s))


# ============================================================ buckets and tubs
def _staves(b, at, r0, r1, h, n, thick, tile, seed, lean=0., tall=(), dip=.012, belly=0.):
    """a round thing of single boards. tall: {number: how much higher}. Gives angles of the boards' middles"""
    r = np.random.default_rng(seed)
    at = np.asarray(at, float)
    w = r.uniform(.86, 1.14, n)
    e = np.concatenate([[0], np.cumsum(w / w.sum())]) * TAU
    gap = .0016 / max(r1, .05)
    t = has(tile)
    rr = lambda y: r0 + (r1 - r0) * y / h + belly * math.sin(math.pi * min(y / h, 1.))
    for k in range(n):
        a0, a1 = e[k] + gap, e[k + 1] - gap
        top = h + tall.get(k, r.uniform(-.004, .004)) if tall else h + r.uniform(-.004, .004)
        an = np.linspace(a0, a1, 3 if n > 11 else 4)
        push = r.uniform(-.0014, .0014)
        ys = [0, h * .5, h, top] if k in tall else [0, h * .33, h * .66, top - .003] if belly else [0, h * .5, top - .003]
        off = r.random(2) * 2
        out = np.array([[(math.cos(a) * (rr(y) + push), y, -math.sin(a) * (rr(y) + push)) for a in an] for y in ys] + [[(math.cos(a) * (rr(h) + push - .003), top, -math.sin(a) * (rr(h) + push - .003)) for a in an]])
        ins = np.array([[(math.cos(a) * (rr(h) - thick + .003), top, -math.sin(a) * (rr(h) - thick + .003)) for a in an]] + [[(math.cos(a) * (rr(y) - thick), y, -math.sin(a) * (rr(y) - thick)) for a in an] for y in ys[::-1]])
        P = np.concatenate([out, ins]) + at
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, 0], axis=0), axis=1))])
        U = np.stack(np.meshgrid((an - a0) * r1, -L), -1) + off
        b.grid(P, U, t, 0)
        for j, fl in ((0, False), (-1, True)):                       # its narrow sides, where a tall one stands out or two don't meet
            m = len(out)
            A, B = P[:m, j], P[m:, j][::-1]
            q = np.stack([A, np.concatenate([B[:m - 1], B[-1:]])], 1)
            b.grid(q[:, ::-1] if not fl else q, np.stack(np.meshgrid([0, thick], -L[:m]), -1) + off, t, 0)
    return (e[:-1] + e[1:]) / 2, rr


def _hoop(b, at, rad, y, wide, tile='iron', th=.0035, turn=0., slope=0., rivet=True, n=36):
    """a band round it, its end lies over its beginning and is riveted there"""
    at = np.asarray(at, float)
    t = has(tile)
    rad = rad * 1.004 + .0015                                    # round, while the boards under it are flat
    q = [(rad - .008, -wide / 2), (rad + th, -wide / 2 + .001), (rad + th + slope * wide, wide / 2 - .001), (rad - .008 + slope * wide, wide / 2)]
    b.lathe(q, n, at + UP * y, t, 0, turn)
    if rivet:
        o, s = v3(math.cos(turn), 0, -math.sin(turn)), v3(math.sin(turn), 0, math.cos(turn))
        arc = np.linspace(-.035, .035, 4) / rad + turn
        P = np.array([[(math.cos(a) * (rad + th * 1.8), y + z, -math.sin(a) * (rad + th * 1.8)) for a in arc] for z in (-wide / 2, wide / 2)]) + at
        P[1] += (P[1] - at) * [1, 0, 1] * slope * wide / rad
        b.grid(P, np.stack(np.meshgrid(arc * rad, [0, wide]), -1), t, 0)
        for j, k in ((0, 1), (-1, -1)):
            e = P[:, j]
            i = np.stack([e, e - unit((e - at) * [1, 0, 1]) * th], 1)
            b.grid(i if k < 0 else i[:, ::-1], np.array([[(0, 0), (th, 0)], [(0, wide), (th, wide)]]), t, 0)
        for a in (turn - .016 / rad, turn + .016 / rad):
            p = at + v3(math.cos(a) * (rad + th * 1.8), y, -math.sin(a) * (rad + th * 1.8))
            b.lathe([(.0050, -.001), (.0042, .0024), (.001, .0034)], 7, p, t, 0, axis=unit((p - at) * [1, 0, 1]))


def bucket(b, at, r=.150, h=.27, tile='grey', turn=0., seed=0, full=None, level=.72, handle='down', hoop='iron', n=14, wet=True):
    """staves, two hoops, two longer staves with a hole, and through them a bent handle ('down': fallen to its side, 'up', None).
    full: a tile that lies in it (water: 'water'); in a room with moving water leave it out and lay yours at level * h. r: at its rim"""
    q = Bag(seed + 200)
    r0 = r * .80
    tall = {0: .055, n // 2: .055}
    an, rr = _staves(q, (0, 0, 0), r0, r, h, n, .013, tile, seed, tall=tall)
    slope = (r - r0) / h
    for k, y in enumerate((h * .16, h * .80)):
        _hoop(q, (0, 0, 0), rr(y - .011) - .0005, y, .024, hoop, turn=1.1 + 2.1 * k + seed, slope=slope)
    q.lathe([(.001, .030), (rr(.03) - .012, .030)][::-1], n, (0, 0, 0), has(tile), 0, 0., up_grain=False)
    q.lathe([(rr(.012) - .012, .012), (.001, .012)][::-1], n, (0, 0, 0), has(tile), 0, 0.)
    ears = [v3(math.cos(a), 0, -math.sin(a)) for a in (an[0], an[n // 2])]
    pts = [o * (r - .0065) + UP * (h + .030) for o in ears]
    for o, p in zip(ears, pts):                                    # an iron eye round each hole
        for sg in (-1, 1):
            q.lathe([(.0155, 0), (.0145, .0022), (.0085, .0026), (.0070, -.001)] , 10, p + o * sg * .0072, has(hoop), 0, axis=o * sg)
    if handle:
        A, B = pts
        mid = (A + B) / 2
        x = (A - B) / 2
        L = np.linalg.norm(x)
        lie = UP if handle == 'up' else unit(unit(np.cross(x, UP)) * (1 if seed % 2 else -1) - UP * .022 / r)
        t = np.linspace(0, math.pi, 15)
        high = L * .86 if handle == 'up' else r + .012
        arch = mid + np.outer(np.cos(t), x * 1.0) + np.outer(np.sin(t) ** .8, lie * high)
        ends = [A + unit(x) * .024, A + unit(x) * .012], [B - unit(x) * .012, B - unit(x) * .024]
        q.tube(np.concatenate([ends[0], arch, ends[1]]), .0048, 7, has(hoop))
        g = slice(6, 9)
        q.tube(arch[5:10], [.0105, .0125, .0130, .0125, .0105], 9, has('warm'), wob=.02)      # a wooden grip, turned
        for p, s in ((A + unit(x) * .024, 1), (B - unit(x) * .024, -1)):
            q.lathe([(.001, -.004), (.0085, -.002), (.0085, .003), (.001, .005)], 8, p, has(hoop), 0, axis=unit(x) * s)
    if full:
        y = h * level
        q.lathe([(rr(y) - .013, y), (.001, y)], n, (0, 0, 0), has(full), 0, 0.)
    if wet:
        q.soil(lambda p, f, t: (None, .55 * step(.10, .0, p[:, 1])), None, 'moss')
    _into(b, q, at, turn)
    return h * level, rr(h * level) - .014


def tub(b, at, r=.36, h=.36, tile='wood', turn=0., seed=0, full=None, level=.72, hoop='iron', n=None, ears=True, legs=False, belly=0., wet=True, thick=.020):
    """a wash tub: staves, hoops, a floor, two long staves with a hole for a hand. Gives how high and how wide the water in it is"""
    n = n or max(16, int(r * 58))
    q = Bag(seed + 220)
    r0 = r * .90
    tall = {0: .085, 1: .085, n // 2: .085, n // 2 + 1: .085} if ears else {}
    an, rr = _staves(q, (0, 0, 0), r0, r, h, n, thick, tile, seed, tall=tall, belly=belly)
    slope = (r - r0) / h
    for k, y in enumerate((h * .14, h * .82) if h < .5 else (h * .10, h * .42, h * .84)):
        _hoop(q, (0, 0, 0), rr(y) - slope * .017 - .0005, y, .034, hoop, .0045, turn=.9 + 2.3 * k + seed, slope=slope if not belly else 0, n=40)
    q.lathe([(rr(.05) - thick + .001, .05), (.001, .05)], n, (0, 0, 0), has(tile), 0, 0.)
    q.lathe([(rr(.015) - thick + .001, .015), (.001, .015)][::-1], n, (0, 0, 0), has(tile), 0, 0.)
    if ears:                                                      # a bar across each pair of long staves, thick enough for a hand
        for i in (0, n // 2):
            a = (an[i] + an[i + 1]) / 2
            o, s = v3(math.cos(a), 0, -math.sin(a)), v3(math.sin(a), 0, math.cos(a))
            w = TAU * r / n * 1.55
            c = o * (r - thick / 2) + UP * (h + .072)
            q.tube([c - s * w * .62, c - s * w * .3, c, c + s * w * .3, c + s * w * .62], [.015, .017, .0175, .017, .015], 9, has('warm'), wob=.03)
    if full:
        y = h * level
        q.lathe([(rr(y) - thick, y), (.001, y)], n, (0, 0, 0), has(full), 0, 0.)
    if wet:
        q.soil(lambda p, f, t: (None, .6 * step(.13, .0, p[:, 1])), None, 'moss')
    _into(b, q, at, turn)
    return h * level, rr(h * level) - thick


def dolly(b, at, turn=0., seed=0, long=.95, lean=(.10, .06)):
    """the washer's three-legged stick one turns the washing with"""
    q = Bag(seed + 230)
    q.tube([(0, .10, 0), (0, long * .5, 0), (0, long, 0)], [.018, .016, .015], 9, has('grey'), wob=.02)
    q.lathe([(.001, -.01), (.024, 0), (.030, .018), (.022, .036), (.001, .042)], 12, (0, long, 0), has('warm'), .02)
    q.lathe([(.001, .085), (.085, .085), (.095, .095), (.095, .108), (.085, .118), (.001, .118)], 16, (0, 0, 0), has('grey'), .01)
    for k in range(5):
        a = TAU * k / 5
        q.tube([(math.cos(a) * .070, .10, math.sin(a) * .070), (math.cos(a) * .076, 0, math.sin(a) * .076)], [.013, .010], 8, has('grey'))
    b.take(q, place(at, turn, lean[0], lean[1]))


def washboard(b, at, turn=0., seed=0, w=.34, h=.56, lean=.22):
    """ribbed wood in a frame with two feet. at: between its feet, it leans back by `lean`"""
    q = Bag(seed + 240)
    t = has('grey')
    for s in (-1, 1):
        q.plank((s * (w / 2 - .018), 0, 0), (s * (w / 2 - .018), h, 0), .036, .030, (0, 0, 1), t, 2, .004, wob=.04)
    q.plank((-w / 2, h - .012, 0), (w / 2, h - .012, 0), .055, .034, (0, 0, 1), t, 2, .006, wob=.04)
    q.plank((-w / 2 + .03, .13, 0), (w / 2 - .03, .13, 0), .045, .024, (0, 0, 1), t, 1, .004)
    q.plank((-w / 2 + .03, h - .10, 0), (w / 2 - .03, h - .10, 0), .10, .016, (0, 0, 1), t, 1, .003)
    y0, y1 = .15, h - .15
    n = int((y1 - y0) / .024)
    ys = np.linspace(y0, y1, n * 4 + 1)
    zs = .007 * np.sin((ys - y0) / (y1 - y0) * n * TAU)
    x = w / 2 - .034
    P = np.array([[(s * x, y, z + .006) for s in (-1, 0, 1)] for y, z in zip(ys, zs)])
    q.grid(P, np.stack(np.meshgrid([0, x, 2 * x], -ys), -1), t, q.group())
    q.grid(P - [0, 0, .014], np.stack(np.meshgrid([0, x, 2 * x], -ys), -1), t, q.group(), flip=True)
    b.take(q, place(at, turn, -lean))


# ============================================================ brooms, brushes, soap
def broom(b, at, turn=0., seed=0, long=1.35, lean=.16, roll=.0, tile='straw'):
    """a flat broom of straw, sewn three times, on a smooth stick. at: where its straw stands, it leans back (against a wall behind it)"""
    q = Bag(seed + 260)
    r = np.random.default_rng(seed)
    q.tube([(0, .36, 0), (.004, long * .6, .003), (0, long, 0)], [.0145, .0135, .0125], 9, has('grey'), wob=.02)
    q.lathe([(.001, 0), (.0135, .002), (.0125, .014), (.001, .018)], 9, (0, long, 0), has('grey'), 0)
    n = 34
    for layer in range(3):
        for k in range(n // 3 + layer % 2):
            u = ((k + .5) / (n // 3 + layer % 2) - .5) * 2
            z = (layer - 1) * .011
            f = r.uniform(-.02, .02)
            y0 = .012 * abs(r.normal()) + .012 * abs(u)
            q.tube([(u * .016, .43, z * .8), (u * .040, .34, z * 1.1), (u * .085, .20, z * 1.1), (u * (.118 + f), y0, z * 1.3 + r.uniform(-.008, .008))], [.0075, .0105, .0105, .0055], 5, has(tile), caps=True, wob=.05)
    a = np.linspace(0, TAU, 17)[:-1]
    for y, w, d, rad in ((.405, .026, .021, .0050), (.392, .029, .022, .0050), (.379, .032, .023, .0050), (.300, .060, .024, .0036), (.250, .078, .024, .0036), (.200, .096, .024, .0036)):
        q.ring(np.stack([np.cos(a) * w, 0 * a + y, np.sin(a) * d], 1), rad, 5, has('rope' if y > .35 else 'indigo'))
    b.take(q, place(at, turn, -lean, roll))


def brush(b, at, turn=0., seed=0, long=.19, handle=0., tile='warm', on_back=False):
    """for floors and clothes: a wooden back, rounded, and real tufts. handle: how long. at: what it lies on"""
    q = Bag(seed + 270)
    r = np.random.default_rng(seed)
    w, y = .058, .034
    n = 16
    a = np.linspace(0, TAU, n + 1)[:-1]
    e = .62
    out = np.stack([np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e * long / 2, np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e * w / 2], 1)
    t = has(tile)
    P = np.array([[(x * f, yy, z * f) for x, z in np.concatenate([out, out[:1]])] for f, yy in ((.94, y), (1., y + .006), (1., y + .018), (.92, y + .026), (.55, y + .030), (.01, y + .031))])
    q.grid(P, np.stack([P[..., 0], P[..., 2] + P[..., 1]], -1), t, q.group(), flip=True)
    i = np.array([(0, k, k + 1) for k in range(1, n - 1)])
    q.tris(P[0, :-1][i], P[0, :-1][i][..., [0, 2]], t)
    for i in range(12):
        for j in range(4):
            x, z = (i - 5.5) / 5.5 * long * .42, (j - 1.5) * w * .215
            d = v3(r.normal(0, .004), 0, r.normal(0, .004))
            q.tube([v3(x, y + .004, z), v3(x * 1.03, y * .5, z * 1.1) + d * .5, v3(x * 1.06, .001, z * 1.25) + d], [.0032, .0044, .0058], 6, has('straw'), wob=.1)
    if handle:
        q.tube(q.bend([(long * .42, y + .015, 0), (long * .5 + handle * .3, y + .022, 0), (long * .5 + handle, y + .012, 0)], 4), np.interp(np.linspace(0, 1, 9), [0, .3, .8, 1], [.017, .011, .013, .010]), 9, t)
    b.take(q, place(np.asarray(at, float) + UP * (y + .031 if on_back else 0), turn, 0, math.pi if on_back else 0))


def soap(b, at, turn=0., seed=0, tile='soap', s=1., used=.5):
    """a cut piece, its corners washed round, hollow in the middle from many hands"""
    q = Bag(seed + 280)
    r = np.random.default_rng(seed)
    n = 16
    a = np.linspace(0, TAU, n + 1)[:-1]
    e = .45 + .35 * used
    lx, lz, h = .046 * r.uniform(.9, 1.1), .031 * r.uniform(.9, 1.1), .030 * (1.15 - .4 * used)
    out = np.stack([np.sign(np.cos(a)) * np.abs(np.cos(a)) ** e * lx, np.sign(np.sin(a)) * np.abs(np.sin(a)) ** e * lz], 1)
    out = np.concatenate([out, out[:1]])
    P = np.array([[(x * f, y, z * f) for x, z in out] for f, y in ((.86, 0), (.98, h * .18), (1., h * .5), (.98, h * .80), (.88, h), (.60, h * (1 - .08 * used)), (.30, h * (1 - .22 * used)), (.01, h * (1 - .26 * used)))]) * s
    t = has(tile)
    q.grid(P, np.stack([P[..., 0], P[..., 2] + P[..., 1]], -1) + r.random(2), t, q.group(), flip=True)
    _into(b, q, at, turn)


def soap_dish(b, at, turn=0., seed=0, tile='warm'):
    """a hollowed board with a piece in it"""
    q = Bag(seed + 285)
    q.lathe([(.040, 0), (.062, .008), (.070, .022), (.066, .024), (.052, .013), (.001, .010)], 18, (0, 0, 0), has(tile), .01, 0, (1.15, .80))
    soap(q, (0, .0105, 0), .2, seed, used=.6 + .1 * (seed % 4))
    _into(b, q, at, turn)


def soap_stack(b, at, turn=0., seed=0, rows=3):
    """fresh pieces set up to dry with air between them, each row across the other"""
    q = Bag(seed + 290)
    r = np.random.default_rng(seed)
    y = 0.
    for k in range(rows):
        for j in range(3 if k < rows - 1 else 2):
            o = (j - 1) * .060 + (.03 if k == rows - 1 else 0)
            across = k % 2
            soap(q, (o if not across else r.uniform(-.004, .004), y, o if across else r.uniform(-.004, .004)), (0 if across else math.pi / 2) + r.uniform(-.06, .06), seed * 9 + k * 3 + j, used=.12, s=1.)
        y += .0325
    _into(b, q, at, turn)
    return y


def sponge(b, at, turn=0., seed=0, tile='ochre', s=1.):
    """a lump of felt to wash with"""
    no = Noise(seed + 5, 16)
    b.lathe([(.030, 0), (.047, .010), (.050, .024), (.040, .038), (.018, .045), (.001, .046)], 14, at, has(tile), .02, turn, (1.2 * s, .9 * s), shape=lambda A, h: 1 + .16 * no(np.stack([np.cos(A), h * 20, np.sin(A)], -1), .6))


ALL = dict(bundle=lambda b: bundle(b, (0, 0, 0)), 
    sheet=lambda b: sheet(b, (0, .85, 0), .8, .7, 'indigo', bands=((.06, .12, 'undyed'),)), towel=lambda b: towel(b, (0, .7, 0)), on_peg=lambda b: on_peg(b, (0, .75, 0), tile='ochre'),
    over_edge=lambda b: (b.box((0, .30, -.25), (.4, .30, .25), 'warm'), over_edge(b, (0, .60, 0), .5, .7, 'red', deep=.5)), heap=lambda b: heap(b, (0, 0, 0), .24, 'sage', 1), pile=lambda b: pile(b, (0, 0, 0), tiles=('red', 'ochre', 'sage', 'indigo')),
    roll=lambda b: roll(b, (0, 0, 0)), rag=lambda b: rag(b, (0, 0, 0)), hood=lambda b: hood(b, (0, .55, 0), 'red', trim='ochre', peg=True), hood_on_line=lambda b: hood_on_line(b, (0, .85, 0), 'sage', trim='brown'), hood_lying=lambda b: hood_lying(b, (0, 0, 0), 'indigo', trim='red'),
    hood_side=lambda b: hood_lying(b, (0, 0, 0), 'ochre', side=True), apron=lambda b: apron(b, (0, 1.0, 0)), shirt=lambda b: shirt(b, (0, .85, 0), 'sage', trim='ochre'), shirt_line=lambda b: shirt(b, (0, .85, 0), 'mauve', wall=False, pegs=True),
    trousers=lambda b: trousers(b, (0, .9, 0)), sock=lambda b: sock(b, (0, .4, 0)), mitten=lambda b: mitten(b, (0, .3, 0)), bucket=lambda b: bucket(b, (0, 0, 0), full='water'), bucket_up=lambda b: bucket(b, (0, 0, 0), handle='up', seed=3, tile='wood'),
    tub=lambda b: tub(b, (0, 0, 0), full='water'), washboard=lambda b: washboard(b, (0, 0, 0)), dolly=lambda b: dolly(b, (0, 0, 0)), broom=lambda b: broom(b, (0, 0, 0)), brush=lambda b: (brush(b, (0, 0, 0)), brush(b, (.0, 0, .12), handle=.16, on_back=True, seed=2)),
    soap=lambda b: (soap_dish(b, (-.1, 0, 0)), soap_stack(b, (.08, 0, 0)), sponge(b, (0, 0, .12))),
)

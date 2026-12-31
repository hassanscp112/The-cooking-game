"""Furniture for every house of the village: chairs, stools, tables, benches, shelves, chests, cupboards and beds with pillows, blankets and quilts.
Every function takes a Bag (hand.py), where the thing stands (the middle of its feet; for what hangs on a wall the middle of its back), its turn (radians; its front looks to +z
when turn is 0) and a seed. It says what stops feet by itself (stop=False: it does not), and returns where one can put things: places in the room and the 4 x 4 matrix of the piece.
    from household import furniture as F
    t = F.table(b, (1, 0, -2), 0, 1.6, .8, seed=3)         t['top'] is the height of its top
    s = F.dresser(b, (0, 0, -2.7), 0, seed=4)               s['shelves'] = [(left, right, front and back edge in the room, height), ...]
    F.bed(b, (3, 0, -1), 0, seed=5, strips=['linen', 'indigo', 'wool'])
Tiles are names of tiles.py, a room that can dye may say 'wool:red' wherever a cloth is asked for. Look at one alone: python3 household/see.py furniture chair
pip install shapely mapbox_earcut scipy

How it is made. Nobody here has a saw that cuts straight: boards waver, their edges are broken and have dents, each has its own piece of the photo and end grain at its ends. Legs go
through the seat, one sees their round ends. Nothing has upright and level lines that go through each other: rungs end at the legs, and backs are boards or ladders."""
import math

import numpy as np

from hand import TAU, UP, Bag, place, unit, v3

from . import throws

WOODS = ('wood', 'warm', 'grey', 'dark')


# ------------------------------------------------------------ the ways of a carpenter
def _wander(g, n, k=4):
    """a line that wavers softly between -1 and 1"""
    return np.interp(np.linspace(0, 1, n), np.linspace(0, 1, k), g.uniform(-1, 1, k))


def beam(b, path, wide, thick, up=UP, tile='wood', edge=.005, g=None, every=.16, rough=1., dents=None, aside=None, ends='end', shut=(True, True), soft=2):
    """a hewn board, straight or bent. path: places along its middle (2 are enough). wide, thick: one number or one for each place; thick lies towards `up`.
    aside: how far it moves sideways at each place (for a board with one straight edge). edge: how broken its edges are. dents: how many"""
    g = g or b.r
    path = np.asarray(path, float)
    m0 = len(path)
    L0 = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    L = L0[-1]
    f = np.unique(np.concatenate([L0 / L, np.linspace(0, 1, max(2, int(round(L / every)) + 1)), [min(edge / L, .3), 1 - min(edge / L, .3)]]))
    dents = int(round(L * 2.2 * rough)) if dents is None else dents
    hurt = []
    for _ in range(dents):
        c, w = g.uniform(.04, .96), g.uniform(.006, .022)
        hurt.append((c, w / L, int(g.integers(4)), g.uniform(.3, 1.) * edge * 1.1))
        f = np.concatenate([f, [c - w / L, c, c + w / L]])
    f = np.unique(np.clip(f, 0, 1))
    f = f[np.concatenate([[True], np.diff(f) > .0012 / L])]
    f[-1] = 1.
    n = len(f)
    on = lambda v: np.interp(f, L0 / L, np.broadcast_to(np.asarray(v, float), (m0,)))
    P = np.stack([on(path[:, k]) for k in range(3)], 1)
    w, t = on(wide), on(thick)
    s0 = on(0. if aside is None else aside)
    d = unit(np.gradient(P, f, axis=0)) if m0 > 2 else np.repeat(unit(path[1:] - path[:1]), n, 0)
    ups = np.broadcast_to(np.asarray(up, float), (n, 3))
    nn = unit(ups - d * np.sum(ups * d, 1)[:, None])
    s = np.cross(d, nn)
    k = max(3, int(L / .3) + 2)
    a = .0022 * rough
    left, right = w / 2 + a * _wander(g, n, k), w / 2 + a * _wander(g, n, k)
    low, high = t / 2 + a * .5 * _wander(g, n, k), t / 2 + a * .5 * _wander(g, n, k)
    e = np.minimum(edge * (1 + .35 * _wander(g, n, k + 1)), np.minimum(w, t) * .45)
    arc = np.linspace(0, math.pi / 2, soft + 1)
    rows, per = [], []
    close = np.minimum(np.minimum(f, 1 - f) * L / max(edge, 1e-6), 1)      # the ends are broken too
    for q, (sx, sy, a0) in enumerate(((1, -1, -math.pi / 2), (1, 1, 0.), (-1, 1, math.pi / 2), (-1, -1, math.pi))):
        r = e.copy()
        for c, wd, who, deep in hurt:
            if who == q:
                r = r + deep * 1.6 * np.clip(1 - np.abs(f - c) / wd, 0, 1)
        r = np.minimum(r, np.minimum(w, t) * .48)
        X = (right if sx > 0 else left) - (1 - close) * edge * .7
        Y = (high if sy > 0 else low) - (1 - close) * edge * .7
        for v in arc:
            x = sx * (X - r) + np.cos(a0 + v) * r
            y = sy * (Y - r) + np.sin(a0 + v) * r
            rows.append(P + s * (x + s0)[:, None] + nn * y[:, None])
            per.append((float(np.mean(x)), float(np.mean(y))))
    R = np.stack(rows, 1)
    skew = g.uniform(-.02, .02, 2) * rough
    R[0] += d[0] * ((R[0] - P[0]) @ s[0])[:, None] * skew[0]
    R[-1] += d[-1] * ((R[-1] - P[-1]) @ s[-1])[:, None] * skew[1]
    per = np.array(per)
    around = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(per, -1, 0) - per, axis=1))])
    o = g.random(2) * 2
    b.grid(np.concatenate([R, R[:, :1]], 1), np.stack(np.meshgrid(around + o[0], f * L + o[1]), -1), tile, b.group(), flip=True)
    cap = (ends if tile in WOODS else tile) if ends == 'end' else ends
    m = R.shape[1]
    for q, on_, turn in ((R[0], shut[0], True), (R[-1], shut[1], False)):
        if on_:
            i = np.array([(0, j, j + 1) for j in range(1, m - 1)])
            i = i[:, ::-1] if turn else i
            b.tris(q[i], (per + o)[i], cap)
    return R


def cut(b, line, thick, m, tile='wood', edge=.005, holes=(), g=None, grain=1, soft=2):
    """a shape sawn from a board: line (n,2) is its outline, thick goes along z, m (4 x 4) puts it into the room. holes: outlines cut out of it. grain: 1 runs along y, 0 along x"""
    import mapbox_earcut as ear
    g = g or b.r
    area = lambda q: np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]) / 2
    loops = [np.asarray(line, float)] + [np.asarray(h, float) for h in holes]
    loops = [q if (area(q) > 0) == (i == 0) else q[::-1] for i, q in enumerate(loops)]
    o = g.random(2) * 2
    uv = (lambda q: q + o) if grain else (lambda q: np.stack([-q[..., 1], q[..., 0]], -1) + o)
    put = lambda q, z: np.concatenate([q, np.broadcast_to(np.asarray(z, float), (len(q),))[:, None]], 1) @ m[:3, :3].T + m[:3, 3]
    h = thick / 2
    face = []
    for q in loops:
        a, c = unit(q - np.roll(q, 1, 0)), unit(np.roll(q, -1, 0) - q)
        n = unit(a + c)
        n = np.stack([n[:, 1], -n[:, 0]], 1)                     # away from the wood
        c_ = np.clip(np.sum(n * np.stack([a[:, 1], -a[:, 0]], 1), 1), .5, 1)
        e = edge * (1 + .3 * np.interp(np.arange(len(q)), np.linspace(0, len(q), 5), np.append(x := g.uniform(-1, 1, 4), x[0])))
        # from the front face over the edge to the back face
        rim = [(q - n * ((1 - math.cos(v)) * e / c_)[:, None], h - e + e * math.sin(v)) for v in np.linspace(math.pi / 2, 0, soft + 1)]
        rim += [(p, -z) for p, z in rim[::-1]]
        G = np.stack([np.concatenate([put(p, z), put(p, z)[:1]]) for p, z in rim])
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(q, -1, 0) - q, axis=1))])
        z = np.array([float(np.mean(z)) for p, z in rim])
        U = np.stack([np.repeat(z[:, None], len(L), 1), np.repeat(L[None], len(z), 0)], -1) + o
        b.grid(G, U, tile, b.group(), flip=True)
        face.append(rim[0])
    q = np.concatenate([p for p, _ in face])
    z = np.concatenate([np.broadcast_to(z, (len(p),)) for p, z in face])
    i = ear.triangulate_float64(q, np.cumsum([len(p) for p, _ in face]).astype(np.uint32)).reshape(-1, 3)
    if len(i):
        c = q[i]
        i = np.where(((c[:, 1, 0] - c[:, 0, 0]) * (c[:, 2, 1] - c[:, 0, 1]) - (c[:, 1, 1] - c[:, 0, 1]) * (c[:, 2, 0] - c[:, 0, 0]) < 0)[:, None], i[:, ::-1], i)
        A, B = put(q, z), put(q, -z)
        b.tris(A[i], uv(q)[i], tile)
        b.tris(B[i[:, ::-1]], uv(q)[i[:, ::-1]] + .37, tile)


def smooth(points, n=6, shut=True):
    """a soft outline through these places"""
    p = np.asarray(points, float)
    q = np.concatenate([p[-1:], p, p[:2]]) if shut else np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]])
    out = []
    for i in range(1, len(q) - 2):
        a, c, d, e = q[i - 1:i + 3]
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(.5 * (2 * c + (d - a) * t + (2 * a - 5 * c + 4 * d - e) * t ** 2 + (3 * c - a - 3 * d + e) * t ** 3))
    return np.concatenate(out + ([] if shut else [p[-1:]]))


def turned(b, foot, top, prof, n=14, tile='wood', g=None, through=None, wedge=None, hewn=0., along=(0, 0, 1)):
    """a round leg or post from foot to top. prof: [(share of its length, radius), ...]. through: the height of a seat it comes through; there one sees its end.
    wedge: tile of the wedge in it, only where no ink is drawn: with the shadow of the round end it looks like an anchor. along: how the seat's grain runs"""
    g = g or b.r
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    d = unit(top - foot)
    x = unit(np.cross(d, [0, 0, 1] if abs(d[2]) < .8 else [1, 0, 0]))
    y = np.cross(x, d)
    prof = np.asarray(prof, float)
    L = np.linalg.norm(top - foot)
    an = np.linspace(0, TAU, n + 1) + g.random() * TAU
    f = 1 + (g.random(n + 1) - .5) * 2 * hewn
    f[-1] = f[0]
    R = foot + d * (prof[:, 0] * L)[:, None]
    P = R[:, None] + (np.cos(an)[None, :, None] * x + np.sin(an)[None, :, None] * y) * (prof[:, 1:2] * f)[:, :, None]
    if through is not None:
        P[-1] += d * ((through - P[-1][:, 1]) / d[1])[:, None]
    if abs(d[1]) > .5 and foot[1] < .02:                         # it stands flat on the floor
        P[0] += d * ((foot[1] - P[0][:, 1]) / d[1])[:, None]
        k = P[1][:, 1] < foot[1] + .001
        P[1][k] = P[0][k] + d * .001
    along = np.concatenate([[0], np.cumsum(np.hypot(np.diff(prof[:, 0]) * L, np.diff(prof[:, 1])))])
    o = g.random(2) * 2
    r = prof[:, 1].max()
    b.grid(P, np.stack(np.meshgrid((an - an[0]) * r, along), -1) + o, tile, b.group(), flip=True)
    i = np.array([(0, j, j + 1) for j in range(1, n - 1)])
    flat = lambda k: np.stack([np.cos(an[:n]), np.sin(an[:n])], 1) * prof[k, 1] + o
    b.tris(P[0][:n][i[:, ::-1]], flat(0)[i[:, ::-1]], 'end' if tile in WOODS else tile)
    b.tris(P[-1][:n][i], flat(-1)[i], ('end' if through is None else 'warm') if tile in WOODS else tile)
    if through is not None and wedge:
        a = math.atan2(along[2], along[0]) + g.uniform(-.15, .15)
        c, r = P[-1][:n].mean(0), prof[-1, 1]
        v = v3(math.cos(a), 0, math.sin(a))
        beam(b, [c - v * r * .93 + UP * .001, c + v * r * .93 + UP * .001], r * .26, .004, UP, wedge, .0008, g, rough=0, soft=1)
    return P


def _peg(b, at, out, g, r=.008, tile='dark'):
    """the end of a wooden nail"""
    at, out = np.asarray(at, float), unit(out)
    turned(b, at - out * .004, at + out * .0025, [(0, r), (.7, r), (1, r * .75)], 8, tile, g, hewn=.06)


class _Piece:
    """a piece is made standing at zero, then put into the room"""
    def __init__(self, b, at, turn, seed):
        self.b, self.m, self.turn = b, place(at, turn), turn
        self.q = Bag(1000 + seed)
        self.g = np.random.default_rng(1000 + seed)

    def put(self, stops=(), **more):
        self.b.take(self.q, self.m)
        for mid, half in stops:
            self.b.stop(self.at(mid), half, self.turn)
        return dict(m=self.m, **more)

    def at(self, p):
        return self.m[:3, :3] @ np.asarray(p, float) + self.m[:3, 3]


def _boards(g, wide, about):
    """how wide each board is, that lie side by side: no two the same"""
    n = max(1, int(round(wide / about)))
    w = g.uniform(.75, 1.3, n)
    return w / w.sum() * wide


# ------------------------------------------------------------ what one sits on
def _seat(q, g, half, h, thick, tile, kind):
    """a thick seat, a little hollow where one sits. half: x and z"""
    n = 28
    a = np.linspace(0, TAU, n, endpoint=False)
    x, z = half
    p = {'round': 2.0, 'square': 5.0, 'soft': 2.9}[kind]
    c, s = np.cos(a), np.sin(a)
    r = (np.abs(c) ** p + np.abs(s) ** p) ** (-1 / p) * (1 + .012 * np.sin(a * 2 + g.random() * 6) + .006 * np.sin(a * 5 + g.random() * 6))
    line = np.stack([c * r * x, s * r * z], 1)
    e = thick * .28
    k = lambda f, y: np.stack([line[:, 0] * f, np.full(n, y), line[:, 1] * f], 1)
    dish = lambda f: h - .010 * (1 - f ** 2) ** 1.5
    rows = [k(.80, h - thick), k(.94, h - thick + .004), k(.985, h - thick + .013), k(1., h - thick * .5), k(1., h - e), k(1 - .3 * e / x, h - e * .32), k(1 - e / x, h)]
    rows += [k(f, dish(f / (1 - e / x))) for f in (.70, .42, .16)]
    o = g.random(2) * 2
    P = np.stack(rows)
    P = np.concatenate([P, P[:, :1]], 1)
    around = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.concatenate([line, line[:1]]), axis=0), axis=1))])
    up = np.array([q_[0][1] for q_ in rows])
    side = np.stack(np.broadcast_arrays(-up[:, None], around[None]), -1) + o
    over = P[..., [0, 2]] + o
    s1 = q.group()
    q.grid(P[1:5], side[1:5], 'wood' if tile == 'warm' else tile, s1, flip=True)
    q.grid(P[4:], over[4:], tile, s1, flip=True)
    i = np.array([(0, j, j + 1) for j in range(1, n - 1)])
    q.tris(P[-1][:n][i[:, ::-1]], over[-1][:n][i[:, ::-1]], tile, s1)
    q.grid(P[:2], over[:2], tile, 0, flip=True)
    q.tris(P[0][:n][i], over[0][:n][i], tile)
    fs, hs = (0, .16, .42, .70, 1 - e / x), [dish(k / (1 - e / x)) for k in (.16, .16, .42, .70, 1 - e / x)]
    return lambda px, pz: float(np.interp((abs(px / x) ** p + abs(pz / z) ** p) ** (1 / p), fs, hs))      # how high its face is there


def _leg_prof(kind, r, f=1.):
    """how a leg swells: a carpenter's leg, a turner's leg, or only a stick"""
    if kind == 'turned':
        return [(0, r * .72), (.03, r * .80), (.10, r * .74), (.13, r * 1.0), (.155, r * 1.05), (.18, r * .82), (.34, r * 1.08), (.50, r * 1.22), (.62, r * 1.05), (.70, r * .84), (.725, r * 1.12), (.755, r * 1.12), (.78, r * .84), (.90, r * .92), (1, r * .86)]
    if kind == 'hewn':
        return [(0, r * .80), (.015, r * .88), (.25, r * 1.04), (.55, r * 1.16), (.80, r * 1.02), (.90, r * .92), (1, r * .86)]
    return [(0, r * .92), (.02, r), (.5, r * 1.04), (.98, r), (1, r * .9)]


def stool(b, at, turn=0., high=.44, wide=.34, seed=0, deep=None, legs=None, tile='wood', kind=None, leg=None, rungs=None, stop=True):
    """a stool on three or four legs that go through its seat. kind: 'round', 'soft' or 'square'"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    kind = kind or ('round', 'soft', 'round')[int(g.integers(3))]
    legs = legs or (3 if kind == 'round' and g.random() < .7 else 4)
    leg = leg or ('hewn', 'turned')[int(g.integers(2))]
    deep = deep or (wide if kind == 'round' else wide * g.uniform(.76, .88))
    x, z, t = wide / 2, deep / 2, min(.045, high * .13)
    dish = _seat(q, g, (x, z), high, t, tile, kind)
    a = np.arange(legs) * TAU / legs + (math.pi / 4 if legs == 4 else math.pi / 2) + g.uniform(-.05, .05, legs)
    splay = 1.42 if high > .3 else 1.25
    ends = []
    for k in a:
        o = v3(math.cos(k) * x, 0, math.sin(k) * z)
        c, s = o * (.62 if legs == 3 else .74), o * splay * (.66 if legs == 3 else .76)
        top = dish(c[0], c[2]) + .0016
        turned(q, s, c + UP * high, _leg_prof(leg, .0185), 14, 'wood', g, through=top, hewn=.03 if leg == 'hewn' else 0)
        ends.append((s, c + UP * high))
    if rungs if rungs is not None else high > .5 or (legs == 4 and g.random() < .5):
        on = lambda k, y: ends[k][0] + (ends[k][1] - ends[k][0]) * y / high
        if legs == 3:
            for k in range(3):
                turned(q, on(k, high * (.30 + .05 * k)), on((k + 1) % 3, high * (.30 + .05 * k)), [(0, .009), (.5, .013), (1, .009)], 10, 'wood', g)
        else:
            for i, j in ((0, 3), (1, 2)):
                turned(q, on(i, high * .32), on(j, high * .32), [(0, .009), (.5, .013), (1, .009)], 10, 'wood', g)
            m = [(on(i, high * .32) + on(j, high * .32)) / 2 for i, j in ((0, 3), (1, 2))]
            turned(q, *m, [(0, .008), (.5, .012), (1, .008)], 10, 'wood', g)
    return p.put([((0, high / 2, 0), (x, high / 2, z))] if stop else [], top=p.m[1, 3] + high)


def _woven(q, g, x0, x1, x2, z0, z1, h, tile='straw'):
    """a seat of twisted straw: cords from the front rail to the back rail and round underneath. x0: half its width in front, x1: behind. h: height of its rails' middle"""
    n = max(8, int(round(x0 * 2 / .021)))
    per = 5
    f = np.linspace(-1, 1, n * per + 1)
    k = np.clip((np.arange(n * per + 1) % per) / per, 0, 1)
    cord = np.sin(math.pi * k)
    each = np.repeat(g.uniform(-.002, .002, n + 1), per)[:n * per + 1]
    r = .020
    s = np.linspace(0, 1, 9)[1:-1]
    way = [(z1, h - r), (z1 + r * .8, h - r * .6), (z1 + r, h), (z1 + r * .7, h + r * .7), (z1 - .004, h + r)]
    way += [(z1 + (z0 - z1) * v, h + r - .024 * math.sin(math.pi * v)) for v in s]
    way += [(z0 + .004, h + r), (z0 - r * .7, h + r * .7), (z0 - r, h), (z0 - r * .8, h - r * .6), (z0, h - r)]
    way += [(z0 + (z1 - z0) * v, h - r - .012 * math.sin(math.pi * v)) for v in s] + [(z1, h - r)]
    way = np.array(way)
    d = unit(np.gradient(way, axis=0))
    d[0] = d[-1] = (0, 1) if False else unit(d[0] + d[-1])
    out = np.stack([d[:, 1], -d[:, 0]], 1)
    mid = way.mean(0)
    out *= np.sign(np.sum(out * (way - mid), 1))[:, None]
    out[5:12], out[17:24] = (0, 1), (0, -1)
    wide = np.interp(way[:, 0], [z0, z1], [x1, x0])
    P = np.zeros((len(way), len(f), 3))
    lift = .0075 * cord + each
    P[..., 0] = wide[:, None] * f[None]
    P[..., 2] = way[:, :1] + out[:, :1] * lift[None]
    P[..., 1] = way[:, 1:] + out[:, 1:] * lift[None]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
    q.grid(P, np.stack(np.meshgrid(f * x0 * 1.6, L), -1) + g.random(2), tile, q.group())
    for e in (0, -1):                                            # the last cord is wound round the side rail
        o = [P[j, e] for j in range(len(way) - 1)]
        i = np.array([(0, j, j + 1) for j in range(1, len(o) - 1)])
        o = np.array(o)
        q.tris(o[i[:, ::-1]] if e == 0 else o[i], o[:, [2, 1]][i[:, ::-1]] if e == 0 else o[:, [2, 1]][i], tile)


def chair(b, at, turn=0., seed=0, high=.45, wide=.45, deep=.42, back=.98, kind=None, arms=False, tile='wood', seat=None, stop=True):
    """kind 'ladder': two bent posts with curved boards between them and a seat of twisted straw. kind 'board': a thick seat on four legs, its back one carved board.
    seat: tile of the straw, or a wood for a seat of boards. arms: rests for the arms"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    kind = kind or ('ladder', 'board')[int(g.integers(2))]
    x, z = wide / 2, deep / 2
    if kind == 'board':
        dish = _seat(q, g, (x, z), high, .042, seat or tile, 'soft')
        for sx, sz in ((-1, 1), (1, 1), (1, -1), (-1, -1)):
            c = v3(sx * x * .66, high, sz * z * .62)
            turned(q, v3(sx * x * .90, 0, sz * z * (.88 if sz > 0 else 1.05)), c, _leg_prof('turned' if g.random() < 2 and seed % 2 else 'hewn', .019), 14, tile, g, through=dish(c[0], c[2]) + .0016, hewn=.02)
        w, t = x * g.uniform(.62, .74), x * g.uniform(.84, .96)
        H = back - high
        crown = g.choice(['round', 'wave', 'flat'])
        top = {'round': [(t, H * .74), (t * .86, H * .90), (t * .5, H * .98), (0, H)], 'wave': [(t, H * .78), (t * .93, H * .92), (t * .62, H * .93), (t * .34, H * .97), (0, H * 1.01)], 'flat': [(t * .98, H * .80), (t * .97, H * .93), (t * .84, H * .985), (0, H)]}[crown]
        half = [(w * .80, -.03), (w * .82, .03), (w * .70, H * .20), (w * .86, H * .45)] + top
        pts = half + [(-a, c) for a, c in half[-2::-1]]
        k = np.linspace(0, TAU, 18, endpoint=False)
        hole = np.stack([np.cos(k) * t * .30, H * .80 + np.sin(k) * H * .055 + np.cos(k) ** 2 * H * .02], 1)      # a hand goes in there
        M = place((0, high, -z * .74), 0, -.17)
        cut(q, smooth(pts, 5), .022, M, tile, .0055, [hole], g)
        for sx in (-1, 1):                                       # the feet of the back go through the seat too
            _peg(q, (M @ [sx * w * .55, H * .10, .0115, 1])[:3], M[:3, 2], g)
        stops = [((0, high / 2, 0), (x, high / 2, z)), ((0, (back + high) / 2, -z * 1.0), (x * .9, (back - high) / 2, .05))]
        return p.put(stops if stop else [], top=p.m[1, 3] + high)
    r = .0195
    bx, lean = x * .86, .10
    posts = {}
    for sx in (-1, 1):
        way = q.bend([v3(sx * bx, 0, -z - .045), v3(sx * bx, high * .55, -z + .002), v3(sx * bx, high * 1.02, -z), v3(sx * bx * .99, (high + back) / 2, -z - lean * .38), v3(sx * bx * .97, back, -z - lean)], 5)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
        rad = np.interp(L / L[-1], [0, .02, .4, .9, .93, .945, .97, .99, 1], [r * .85, r * .95, r * 1.08, r * .92, r * .80, r * 1.12, r * 1.15, r * .8, r * .35])
        extra = np.array([.905, .925, .94, .955, .97, .985, .995])
        F = np.unique(np.concatenate([L / L[-1], extra]))
        q.tube(np.stack([np.interp(F, L / L[-1], way[:, j]) for j in range(3)], 1), np.interp(F, [0, .02, .4, .90, .915, .93, .96, .985, 1], [r * .85, r * .95, r * 1.08, r * .92, r * .78, r * 1.05, r * 1.16, r * .85, r * .35]), 14, tile, up=v3(1, 0, 0))
        posts[sx] = (way, L)
        f = v3(sx * x, 0, z)
        turned(q, f, f + UP * (high + (.21 if arms else .012)), [(0, r * .85), (.02, r * .95), (.5, r * 1.08), (.96, r), (1, r * .7)], 14, tile, g)
    on = lambda sx, y: v3(*[np.interp(y, posts[sx][0][:, 1], posts[sx][0][:, j]) for j in range(3)])
    n = 3 if back - high < .6 else 4
    for k in range(n):                                           # the boards of the back: bent, a little wider the higher they are
        y = high + (back - high) * (.20 + .66 * k / (n - 1))
        a, c = on(-1, y), on(1, y)
        f = np.linspace(0, 1, 9)
        way = a + (c - a) * f[:, None] - np.array([0, 0, 1]) * (.030 * np.sin(math.pi * f))[:, None]
        h = .046 + .010 * k / n
        w = h * (.62 + .38 * np.sin(math.pi * np.clip(f, .0, 1.)) ** .6)
        up = unit(np.cross(v3(1, 0, 0), on(1, y + .1) - on(1, y - .1)))
        beam(q, way, w, .012, up * [1, 1, 1], tile, .004, g, aside=-(w - h * .62) / 2, rough=.5, dents=1)
    y = high - .022
    if seat and seat in WOODS:
        for w, zz in zip(*(lambda ws: (ws, z - np.cumsum(ws) + ws / 2))(_boards(g, deep + .03, .13))):
            beam(q, [(-np.interp(zz, [-z, z], [bx, x]) - .012, high + .002, zz), (np.interp(zz, [-z, z], [bx, x]) + .012, high + .002, zz)], w - .003, .018, UP, seat, .005, g)
    for a, c in ((v3(-x, y, z), v3(x, y, z)), (v3(-bx, y, -z), v3(bx, y, -z)), (v3(-x, y, z), v3(-bx, y, -z)), (v3(x, y, z), v3(bx, y, -z))):
        turned(q, a, c, [(0, .012), (.5, .015), (1, .012)], 10, tile, g)
    if not (seat and seat in WOODS):
        _woven(q, g, x - .020, x - .020, bx - .020, -z, z, y, seat or 'straw')
    for sx in (-1, 1):
        for h in (.36, .66):
            a = on(sx, high * h)
            turned(q, v3(sx * x, high * h, z), a, [(0, .009), (.5, .0135), (1, .009)], 10, tile, g)
        if arms:
            ya = high + .215
            e = on(sx, ya + .02)
            way = q.bend([e + v3(0, 0, .0), v3(sx * (x + bx) / 2 + sx * .012, ya + .012, 0), v3(sx * (x + .004), ya, z + .045)], 5)
            w = np.interp(np.linspace(0, 1, len(way)), [0, .35, .8, .95, 1], [.030, .040, .058, .056, .036])
            beam(q, way, w, .020, UP, tile, .007, g, rough=.6)
    turned(q, v3(-x, high * .52, z), v3(x, high * .52, z), [(0, .010), (.08, .012), (.12, .017), (.16, .012), (.5, .019), (.84, .012), (.88, .017), (.92, .012), (1, .010)], 12, tile, g)
    turned(q, on(-1, high * .5), on(1, high * .5), [(0, .009), (.5, .0135), (1, .009)], 10, tile, g)
    stops = [((0, high / 2, 0), (x, high / 2, z)), ((0, (back + high) / 2, -z - .05), (x, (back - high) / 2, .05))]
    return p.put(stops if stop else [], top=p.m[1, 3] + high + (.0 if seat in WOODS else -.02))


def _slab_top(q, g, x, z, h, t, tile, boards=.24, gap=.004, live=.5, edge=.007):
    """boards side by side, along x, each a little longer or shorter than its neighbours"""
    ws = _boards(g, 2 * z, boards)
    at = z
    for k, w in enumerate(ws):
        out = k in (0, len(ws) - 1)
        n = 9
        f = np.linspace(-1, 1, n)
        wide, aside = np.full(n, w - gap), np.zeros(n)
        if out and live:                                         # the outer edge follows the tree
            d = .011 * live * np.interp(f, np.linspace(-1, 1, 5), g.uniform(-1, 1, 5))
            wide, aside = wide + d, (d if k else -d) / 2
        c = at - w / 2
        e = x + g.uniform(-.008, .008, 2)
        y = h - t / 2 + g.uniform(-.0012, .0012)
        way = np.stack([np.interp(f, [-1, 1], [-e[0], e[1]]), y + .0015 * np.sin(f * 2 + g.random() * 6), np.full(n, c)], 1)
        beam(q, way, wide, t, UP, tile if isinstance(tile, str) else tile[k % len(tile)], edge, g, aside=-aside)
        at -= w
    return ws


def bench(b, at, turn=0., long=1.2, seed=0, high=.44, deep=.30, kind=None, tile='wood', stop=True):
    """kind 'slab': half a trunk on four legs that go through. kind 'board': one board on two sawn feet, with a rail under it"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    kind = kind or ('slab', 'board')[int(g.integers(2))]
    x, z = long / 2, deep / 2
    if kind == 'slab':
        n = 11
        f = np.linspace(-1, 1, n)
        d = np.interp(f, np.linspace(-1, 1, 6), g.uniform(-.012, .012, 6))
        way = np.stack([f * x, high - .031 - .004 * (1 - f * f), .3 * d], 1)
        beam(q, way, deep + d * .8, .062, UP, tile, .012, g, rough=1.4, soft=3)
        for sx in (-1, 1):
            for sz in (-1, 1):
                turned(q, v3(sx * (x - .10), 0, sz * z * .92), v3(sx * (x - .19), high, sz * z * .48), _leg_prof('hewn', .024), 14, tile, g, through=high + .0012 - .004 * (1 - (1 - .19 / x) ** 2), hewn=.04, along=(1, 0, 0))
    else:
        _slab_top(q, g, x, z, high, .036, tile, 9., live=.6)
        foot = [(-z * .98, 0), (-z * .52, 0), (-z * .36, .055), (0, .085), (z * .36, .055), (z * .52, 0), (z * .98, 0), (z * .86, .10), (z * .70, high * .5), (z * .80, high - .037), (-z * .80, high - .037), (-z * .70, high * .5), (-z * .86, .10)]
        for sx in (-1, 1):
            cut(q, foot, .034, place((sx * (x - .16), 0, 0), math.pi / 2), tile, .005, g=g)
            for sz in (-1, 1):
                q.box((sx * (x - .16), high - .0010, sz * z * .42), (.0185, .002, .0275), 'coal', wob=0)
                q.box((sx * (x - .16), high + .0002, sz * z * .42), (.017, .002, .026), 'warm', bev=.0008, wob=.02, ends='warm')
        beam(q, [(-x + .175, high * .60, 0), (x - .175, high * .60, 0)], .075, .024, v3(0, 0, 1), tile, .005, g)
    return p.put([((0, high / 2, 0), (x, high / 2, z))] if stop else [], top=p.m[1, 3] + high)


def settle(b, at, turn=0., long=1.4, seed=0, high=.44, deep=.46, back=1.25, tile='wood', stop=True):
    """a bench with a high back against the draught, between two sawn cheeks. Under its seat is a box"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    x, z = long / 2, deep / 2
    cheek = [(-z, 0), (z * .96, 0), (z, .03), (z, high + .04), (z * .94, high + .15), (z * 1.0, high + .24), (z * .84, high + .285), (z * .45, high + .27), (z * .02, high + .36), (-z * .30, back * .80), (-z * .36, back - .06), (-z * .62, back), (-z, back)]
    line = np.concatenate([cheek[:3], smooth(cheek[3:], 4, False)])
    for sx in (-1, 1):
        cut(q, line * [-1, 1], .032, place((sx * x, 0, 0), math.pi / 2), tile, .007, g=g)
    ws = _boards(g, back - high + .10, .21)
    y = high - .10
    for w in ws:
        k = (y + w / 2 - high) / (back - high)
        beam(q, [(-x + .012, y + w / 2, -z + .030 - 0 * k), (x - .012, y + w / 2, -z + .030)], w - .004, .020, v3(0, 0, 1), tile, .005, g)
        y += w
    beam(q, [(-x - .03, back + .012, -z + .055), (x + .03, back + .012, -z + .055)], .13, .026, UP, tile, .008, g)
    sub = Bag(int(g.integers(1e9)))
    _slab_top(sub, g, x - .017, (deep - .015) / 2, high, .028, 'warm', .24, live=0)
    q.take(sub, place((0, 0, .012)))
    beam(q, [(-x + .014, high / 2 + .01, z - .035), (x - .014, high / 2 + .01, z - .035)], high - .055, .022, v3(0, 0, 1), tile, .005, g)
    return p.put([((0, high / 2, 0), (x, high / 2, z)), ((0, (back + high) / 2, -z + .04), (x, (back - high) / 2, .05))] if stop else [], top=p.m[1, 3] + high)


# ------------------------------------------------------------ tables
def table(b, at, turn=0., long=1.5, deep=.78, high=.74, seed=0, kind=None, tile='wood', top='warm', stop=True):
    """kind 'legs': four legs, a frame, wooden nails. 'sawn': two sawn feet with a rail between them. 'round': long is how wide it is, three or four legs"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    kind = kind or ('legs', 'sawn')[int(g.integers(2))]
    x, z = long / 2, deep / 2
    t = .036
    if kind == 'round':
        from shapely.geometry import Polygon, box as rect
        a = np.linspace(0, TAU, 44, endpoint=False)
        disc = Polygon(np.stack([np.cos(a), np.sin(a)], 1) * (x * (1 + .006 * np.sin(a * 3 + g.random() * 6)))[:, None])
        at_ = -x
        M = np.eye(4)
        M[:3, :3] = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]]).T @ np.eye(3)
        for w in _boards(g, 2 * x, .24):
            c = disc.intersection(rect(-9, at_ + .0018, 9, at_ + w - .0018))
            M[:3, 3] = (0, high - t / 2 + g.uniform(-.001, .001), 0)
            cut(q, np.array(c.exterior.coords)[:-1], t, M, top, .007, g=g, grain=0)
            at_ += w
        n = 3 if x < .5 else 4
        for k in range(n):
            o = v3(math.cos(TAU * k / n + .5), 0, math.sin(TAU * k / n + .5))
            turned(q, o * x * .82, o * x * .52 + UP * (high - t), _leg_prof('turned' if seed % 2 else 'hewn', .026), 16, tile, g, hewn=.0 if seed % 2 else .025)
        for k in (-1, 1):
            beam(q, [(k * x * .40, high - t - .016, -x * .80), (k * x * .40, high - t - .016, x * .80)], .07, .034, UP, tile, .006, g)
        out = p.put([], top=p.m[1, 3] + high)
        if stop:
            b.drum(p.at((0, high / 2, 0)), x * .97, high / 2)
        return out
    _slab_top(q, g, x, z, high, t, top, .23)
    if kind == 'legs':
        lx, lz = x - .11, z - .09
        w = .066
        for sx in (-1, 1):
            for sz in (-1, 1):
                f = np.array([0, .02, .60, .70, 1.])
                r = np.array([.040, .044, .060, w, w])
                way = np.stack([sx * (lx - (w - r) / 2 * 0), f * (high - t), sz * (lz * np.ones(5))], 1) if False else np.stack([np.full(5, sx * lx) + sx * (w - r) / 2 * -1, f * (high - t), np.full(5, sz * lz) + sz * (w - r) / 2 * -1], 1)
                beam(q, way, r, r, v3(0, 0, 1), tile, .008, g, dents=2)
                for dy in (.035, .085):
                    _peg(q, (sx * lx - sx * .008, high - t - dy, sz * (lz + w / 2)), (0, 0, sz), g)
                    _peg(q, (sx * (lx + w / 2), high - t - dy - .012, sz * lz - sz * .008), (sx, 0, 0), g)
        y = high - t - .062
        for sz in (-1, 1):
            f = np.linspace(-1, 1, 11)
            h = .118 - .034 * np.clip(1 - np.abs(f) ** 4, 0, 1)        # hollow below, for the knees
            beam(q, np.stack([f * (lx - w / 2 + .004), 0 * f + y, 0 * f + sz * (lz + .010)], 1), h, .022, v3(0, 0, sz), tile, .004, g, aside=sz * -(.118 - h) / 2 * -1)
        for sx in (-1, 1):
            beam(q, [(sx * (lx + .010), y, -lz + w / 2 - .004), (sx * (lx + .010), y, lz - w / 2 + .004)], .116, .022, v3(sx, 0, 0), tile, .004, g)
            beam(q, [(sx * (lx - .004), .13, -lz + .02), (sx * (lx - .004), .13, lz - .02)], .034, .046, UP, tile, .007, g)
        beam(q, [(-lx + .016, .13, 0), (lx - .016, .13, 0)], .034, .040, UP, tile, .007, g)
    else:
        lx = x - long * .16
        s = z * .86
        hh = high - t
        foot = [(-s, 0), (-s * .62, 0), (-s * .46, .035), (s * .46, .035), (s * .62, 0), (s, 0), (s * .97, .055), (s * .62, .085), (s * .36, .14), (s * .27, hh * .42), (s * .40, hh * .70), (s * .74, hh - .09), (s * .94, hh - .055), (s * .95, hh), (-s * .95, hh), (-s * .94, hh - .055), (-s * .74, hh - .09), (-s * .40, hh * .70), (-s * .27, hh * .42), (-s * .36, .14), (-s * .62, .085), (-s * .97, .055)]
        parts = [np.array(foot[:6]), smooth(foot[5:13], 4, False)[1:], np.array(foot[13:14]), np.array(foot[14:15]), smooth(foot[15:22] + [foot[0]], 4, False)[:-1]]
        for sx in (-1, 1):
            cut(q, np.concatenate(parts), .046, place((sx * lx, 0, 0), math.pi / 2), tile, .008, g=g)
            _peg(q, (sx * (lx + .023), .245, -.022), (sx, 0, 0), g, .010), _peg(q, (sx * (lx + .023), .245, .022), (sx, 0, 0), g, .010)
        beam(q, [(-lx + .015, .245, 0), (lx - .015, .245, 0)], .11, .034, v3(0, 0, 1), tile, .007, g)
    return p.put([((0, high / 2, 0), (x, high / 2, z))] if stop else [], top=p.m[1, 3] + high)


# ------------------------------------------------------------ what holds things
def shelf(b, at, turn=0., wide=1.2, high=1.7, deep=.30, heights=None, seed=0, tile='wood', back=True, foot=.10, stop=True):
    """boards between two sawn sides, standing at a wall: `at` is on the floor under the middle of its back. heights: of the boards' upper faces. Returns shelves:
    (x0, x1, y, z0, z1) of each board in the piece's own frame, and at(): a place in it put into the room"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    x = wide / 2
    if heights is None:
        n = max(2, int(round((high - foot) / .40)))
        heights = [foot + (high - foot - .30) * k / (n - 1) + g.uniform(-.02, .02) * (k > 0) for k in range(n)]
    side = [(0, 0), (.055, 0), (.075, .035), (deep - .085, .035), (deep - .065, 0), (deep, 0), (deep, high * .55), (deep * .96, high * .80), (deep * .80, high * .90), (deep * .72, high * .95), (deep * .42, high * .985), (.02, high), (0, high)]
    line = np.concatenate([np.array(side[:7]), smooth(side[6:12], 5, False)[1:], np.array(side[12:])])
    for sx in (-1, 1):
        cut(q, line * [-1, 1], .028, place((sx * (x - .014), 0, 0), math.pi / 2), tile, .006, g=g)
    out = []
    edge = lambda y: float(np.interp(y, *zip(*[(c, a) for a, c in line[6:]][::1]))) if y > high * .55 else deep
    for y in heights:
        d = min(deep, edge(y)) - .012
        f = np.linspace(-1, 1, 7)
        ws = _boards(g, d, .20)
        zz = 0.
        sag = g.uniform(.002, .006) * wide
        for w in ws:
            beam(q, np.stack([f * (x - .022), y - .013 - sag * (1 - f * f), 0 * f + zz + w / 2 + .004], 1), w - .003, .026, UP, tile, .005, g)
            zz += w
        for sx in (-1, 1):                                       # two wooden nails hold each board
            for dz in (.28, .72):
                _peg(q, (sx * x, y - .013, d * dz), (sx, 0, 0), g)
        out.append((-x + .036, x - .036, y - sag * .6, .02, d - .01))
    if back:
        y = foot - .06
        for w in _boards(g, high - .02 - y, .24):
            beam(q, [(-x + .010, y + w / 2, .007), (x - .010, y + w / 2, .007)], w + .006, .012 + .003 * (y * 1000 % 2 > 1), v3(0, 0, 1), tile, .003, g)
            y += w
    return p.put([((0, high / 2, deep / 2), (x, high / 2, deep / 2))] if stop else [], shelves=out, at=p.at)


def _bracket(q, g, x, y, deep, tile):
    h = deep * .95
    pts = [(0, 0), (deep * .92, 0), (deep * .94, -.022), (deep * .70, -.040), (deep * .42, -h * .30), (deep * .30, -h * .62), (deep * .20, -h * .86), (.03, -h), (0, -h)]
    line = np.concatenate([np.array(pts[:3]), smooth(pts[2:8], 4, False)[1:], np.array(pts[8:])])
    cut(q, line * [-1, 1], .026, place((x, y, 0), math.pi / 2), tile, .005, g=g)


def wall_shelf(b, at, turn=0., wide=.9, deep=.20, seed=0, tile='wood', pegs=0):
    """one board on two sawn brackets. `at`: the middle of its upper face, at the wall. pegs: so many hooks of wood under it (returned as hooks, places in the room)"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    x = wide / 2
    f = np.linspace(-1, 1, 7)
    beam(q, np.stack([f * x, -.015 - .003 * (1 - f * f), 0 * f + deep / 2 + .002], 1), deep, .030, UP, tile, .007, g)
    for sx in (-1, 1):
        _bracket(q, g, sx * (x - .11 - g.uniform(0, .03)), -.030, deep, tile)
    hooks = []
    if pegs:
        beam(q, [(-x + .13, -.075, .009), (x - .13, -.075, .009)], .06, .018, v3(0, 0, 1), tile, .005, g)
        for k in range(pegs):
            h = v3(-x + .13 + (2 * x - .26) * (k + .5) / pegs, -.075, .016)
            hooks.append(p.at(_hook(q, g, h, tile)))
    return p.put([], hooks=hooks, shelves=[(-x + .02, x - .02, -.002, .01, deep - .01)], at=p.at)


def _hook(q, g, h, tile):
    e = h + v3(g.uniform(-.004, .004), .022, .075)
    q.tube([h - v3(0, 0, .01), h + v3(0, .004, .02), h + v3(0, .012, .048), e, e + v3(0, .004, .006)], [.0085, .0085, .0095, .0125, .006], 10, tile)
    return e - v3(0, .006, .022)


def rail(b, at, turn=0., wide=1., pegs=4, seed=0, tile='wood'):
    """a board on the wall with wooden pegs. `at`: its middle, at the wall. Returns hooks: where a loop hangs"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    x = wide / 2
    beam(q, [(-x, 0, .011), (x, 0, .011)], .085, .022, v3(0, 0, 1), tile, .007, g)
    hooks = [p.at(_hook(q, g, v3(-x + wide * (k + .5) / pegs + g.uniform(-.01, .01), -.004, .020), tile)) for k in range(pegs)]
    for sx in (-1, 1):
        _peg(q, (sx * (x - .035), .012, .022), (0, 0, 1), g)
    return p.put([], hooks=hooks)


def _knob(q, g, at, tile='dark', r=.015):
    q.lathe([(r * .55, 0), (r * .50, r * .5), (r * .85, r * .9), (r * 1.05, r * 1.35), (r * .9, r * 1.8), (r * .45, r * 2.05), (.0005, r * 2.1)], 14, at, tile, .01, axis=v3(0, 0, 1))


def _door(q, g, x0, x1, y0, y1, z, tile, hinge=-1, open_=0.):
    """a frame with a panel in it, a knob, two small hinges. It turns round its hinge side by open_ (radians)"""
    s = Bag(int(g.integers(1e9)))
    w, h = x1 - x0, y1 - y0
    f, t = min(.062, w * .2), .022
    a, c = place((0, h / 2, 0)), None
    for xx in (f / 2, w - f / 2):
        beam(s, [(xx, .001, 0), (xx, h - .001, 0)], f, t, v3(0, 0, 1), tile, .004, g)
    for yy, ff in ((f * .55, f * 1.1), (h - f / 2, f)):
        beam(s, [(f - .002, yy, 0), (w - f + .002, yy, 0)], ff - .002, t * .96, v3(0, 0, 1), tile, .004, g, shut=(False, False))
    x, y = w / 2 - f + .003, (h - f * 2.1) / 2 + .003
    m = v3(w / 2, f * 1.1 + y - .003, 0)
    o = g.random(2) * 2
    for sz in (1, -1):                                           # the panel, slanting at its rim
        e = min(.026, x * .35)
        P = [m + v3(sx * (x - k), sy * (y - k), sz * zz) for k, zz in ((0, .002), (e, .0075), (e + .003, .0085)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1), (-1, -1))]
        P = np.array(P).reshape(3, 5, 3)
        s.grid(P, P[..., :2] + o, tile, 0, flip=sz < 0)
        s.quads([P[-1][:4]], [P[-1][:4, :2] + o], tile, 0, flip=sz < 0)
    k = w - f / 2 if hinge < 0 else f / 2
    _knob(s, g, (k, h * .52, t / 2))
    for yy in (.16, .84):
        hx = 0 if hinge < 0 else w
        s.tube([(hx, h * yy - .028, t / 2 + .001), (hx, h * yy + .028, t / 2 + .001)], .0055, 10, 'iron')
        s.box((hx + (.016 if hinge < 0 else -.016), h * yy, t / 2 + .0008), (.016, .022, .0018), 'iron', bev=.0008)
    hx = 0 if hinge < 0 else w
    q.take(s, place((x0 + hx, y0, z), open_ * hinge) @ place((-hx, 0, 0)))


def cupboard(b, at, turn=0., wide=.9, high=.88, deep=.42, seed=0, tile='wood', top='warm', doors=None, open_=0., stop=True, _more=None):
    """a cupboard with doors of frame and panel, standing at a wall: `at` is on the floor under the middle of its back. open_: how far its left door stands open (radians); then there is
    a shelf inside. Returns top and inside: (x0, x1, y, z0, z1) of what is free, in its own frame"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    x = wide / 2
    doors = doors or (1 if wide < .6 else 2)
    foot = .085
    side = [(0, 0), (.06, 0), (.085, .045), (deep - .095, .045), (deep - .07, 0), (deep - .012, 0), (deep - .012, high - .03), (0, high - .03)]
    for sx in (-1, 1):
        cut(q, np.array(side) * [-1, 1], .024, place((sx * (x - .012), 0, 0), math.pi / 2), tile, .005, g=g)
    z = deep - .012
    ys = [foot + .012, foot + (high - foot) * .52] if open_ else [foot + .012]
    for y in ys:
        beam(q, [(-x + .02, y - .010, deep / 2 - .012), (x - .02, y - .010, deep / 2 - .012)], deep - .05, .020, UP, tile, .003, g)
    y = foot
    for w in _boards(g, high - .03 - foot, .26):
        beam(q, [(-x + .010, y + w / 2, .008), (x - .010, y + w / 2, .008)], w + .006, .012 + .003 * (y * 1000 % 2 > 1), v3(0, 0, 1), tile, .003, g)
        y += w
    f = np.linspace(-1, 1, 13)                                   # a board below the doors, sawn hollow
    h = foot - .046 * np.clip(1 - np.abs(f) ** 5, 0, 1)
    beam(q, np.stack([f * (x - .001), 0 * f + foot / 2, 0 * f + z - .010], 1), h, .020, v3(0, 0, 1), tile, .004, g, aside=-(foot - h) / 2)
    beam(q, [(-x + .001, high - .052, z - .010), (x - .001, high - .052, z - .010)], .044, .020, v3(0, 0, 1), tile, .004, g)
    y0, y1 = foot + .004, high - .078
    n = doors
    w = (wide - .008) / n
    for k in range(n):
        a = -x + .004 + w * k
        hinge = -1 if k < (n + 1) // 2 else 1
        _door(q, g, a + .002, a + w - .002, y0, y1, z + .011, tile, hinge, open_ if k == 0 else 0.)
    sub = Bag(int(g.integers(1e9)))
    _slab_top(sub, g, x + .025, (deep + .035) / 2, high, .030, top, .24, live=0)
    q.take(sub, place((0, 0, (deep + .035) / 2)))
    if _more:
        _more(p, q, g)
    return p.put([((0, high / 2, deep / 2), (x, high / 2, deep / 2 + .01))] if stop else [], top=p.m[1, 3] + high, at=p.at,
                 inside=[(-x + .03, x - .03, y, .02, deep - .05) for y in ys], shelves=[(-x, x, high, .02, deep)])


def dresser(b, at, turn=0., wide=1.25, high=1.95, deep=.46, seed=0, tile='wood', top='warm', open_=0., rows=2, stop=True):
    """a cupboard below, open boards for plates above. Returns shelves from below to above, the first is the cupboard's top"""
    low, d = .88, .24
    x = wide / 2
    more = []

    def upper(p, q, g):
        H = high - low
        side = [(0, 0), (d * 1.25, 0), (d * 1.2, .05), (d * .80, .16), (d * .78, H * .35), (d, H * .48), (d, H - .03), (0, H - .03)]
        line = np.concatenate([np.array(side[:1]), smooth(side[1:6], 4, False), np.array(side[6:])])
        for sx in (-1, 1):
            cut(q, line * [-1, 1], .024, place((sx * (x - .03), low, 0), math.pi / 2), tile, .005, g=g)
        y = low
        for w in _boards(g, H - .03, .24):
            beam(q, [(-x + .03, y + w / 2, .007), (x - .03, y + w / 2, .007)], w + .006, .012 + .003 * (y * 1000 % 2 > 1), v3(0, 0, 1), tile, .003, g)
            y += w
        for k in range(rows):
            y = low + H * (.42 + .52 * k / rows) + (0 if k else 0)
            dd = d - .018
            beam(q, [(-x + .040, y - .012, dd / 2 + .010), (x - .040, y - .012, dd / 2 + .010)], dd, .024, UP, tile, .005, g)
            beam(q, [(-x + .042, y + .010, dd - .012), (x - .042, y + .010, dd - .012)], .014, .012, v3(0, 0, 1), tile, .003, g, dents=0)      # so that plates do not slide off
            more.append((-x + .05, x - .05, y, .022, dd - .02))
        f = np.linspace(-1, 1, 11)
        beam(q, np.stack([f * (x + .02), 0 * f + high - .015, 0 * f + d / 2 + .012], 1), d + .05, .032, UP, tile, .010, g, soft=3)
        h = .075 - .032 * np.sin(math.pi * np.abs(f)) ** 2
        beam(q, np.stack([f * (x - .045), 0 * f + high - .069, 0 * f + d - .012], 1), h, .016, v3(0, 0, 1), tile, .004, g, aside=(.075 - h) / 2)
    r = cupboard(b, at, turn, wide, low, deep, seed, tile, top, None, open_, stop, upper)
    if stop:
        b.stop(r['at']((0, (low + high) / 2, d / 2)), (x, (high - low) / 2, d / 2), turn)
    r['shelves'] = [(-x + .05, x - .05, low, .02, deep)] + more
    return r


def chest(b, at, turn=0., wide=.95, deep=.46, high=.50, seed=0, tile='wood', open_=0., round_=False, stop=True, rope='rope'):
    """boards joined at the corners with swallowtails, a lid with a rim, an iron lock, rope to carry it. open_: how far its lid stands open (radians). round_: its lid is arched.
    `at`: the middle of its feet. Returns inside: (x0, x1, y, z0, z1), what one can lay into it when it is open"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    x, z, t = wide / 2, deep / 2, .024
    foot, H = .055, high - (.032 if not round_ else .12)
    for sz in (-1, 1):
        beam(q, [(-x, (foot + H) / 2, sz * (z - t / 2)), (x, (foot + H) / 2, sz * (z - t / 2))], H - foot, t, v3(0, 0, 1), tile, .003, g)
    for sx in (-1, 1):
        beam(q, [(sx * (x - t / 2), (foot + H) / 2, -z + t - .002), (sx * (x - t / 2), (foot + H) / 2, z - t + .002)], H - foot, t, v3(1, 0, 0), tile, .002, g, shut=(False, False))
        n = max(3, int((H - foot) / .10))
        for k in range(n):                                       # the end grain of the side boards, shaped like a swallow's tail
            y = foot + (H - foot) * (k + .5) / n
            a, c = (H - foot) / n * .19, (H - foot) / n * .31
            for sz in (-1, 1):
                w = [(sx * (x - .0005), y - a), (sx * (x - t), y - c), (sx * (x - t), y + c), (sx * (x - .0005), y + a)]
                w = np.array([(u, v, sz * (z + .0014)) for u, v in w])
                q.quads([w], [w[:, :2] * 1. + g.random(2)], 'warm', 0, flip=(np.cross(w[1] - w[0], w[2] - w[0])[2] * sz) < 0)
    beam(q, [(-x + .01, foot + .012, 0), (x - .01, foot + .012, 0)], deep - .02, .020, UP, tile, .003, g)
    for sz in (-1, 1):                                           # a plinth, sawn hollow between its feet
        f = np.linspace(-1, 1, 13)
        h = .085 - .052 * np.clip(1 - np.abs(f) ** 6, 0, 1)
        beam(q, np.stack([f * (x + .014), 0 * f + .0425, 0 * f + sz * (z + .006)], 1), h, .018, v3(0, 0, 1), tile, .005, g, aside=-(.085 - h) / 2)
    for sx in (-1, 1):
        beam(q, [(sx * (x + .006), .0425, -z + .002), (sx * (x + .006), .0425, z - .002)], .085, .018, v3(1, 0, 0), tile, .005, g)
    L = Bag(int(g.integers(1e9)))                                # the lid, turning round its back edge
    lx, lz = x + .018, deep + .030
    if round_:
        k = 6
        an = np.linspace(.16, math.pi - .16, k + 1)
        r = lz / 2 / math.cos(.16)
        cy = -r * math.sin(.16)
        for i in range(k):
            u, v = (np.array([math.cos(a) * r + lz / 2, math.sin(a) * r * .72 + cy * .72 + .012]) for a in (an[i], an[i + 1]))
            m, d = (u + v) / 2, u - v
            up = unit(v3(0, d[0], -d[1]))
            beam(L, [(-lx, m[1], m[0]), (lx, m[1], m[0])], np.linalg.norm(d) + .001, .020, up if up[1] > 0 else -up, tile, .003, g)
        for sx in (-1, 1):
            a = np.linspace(.10, math.pi - .10, 13)
            line = np.stack([np.cos(a) * (r - .008) + lz / 2, np.sin(a) * (r - .008) * .72 + cy * .72 + .012], 1)
            line = np.concatenate([[(lz - .012, .002)], line, [(.012, .002)]])
            cut(L, line * [-1, 1], .020, place((sx * (lx - .018), 0, 0), math.pi / 2), tile, .003, g=g, grain=0)
        rim = .0
    else:
        sub = Bag(int(g.integers(1e9)))
        _slab_top(sub, g, lx, lz / 2, .032, .028, tile, .26 if deep > .5 else 9., live=0, edge=.009)
        L.take(sub, place((0, 0, lz / 2)))
        for sx in (-1, 1):
            beam(L, [(sx * (lx - .012), -.010, .03), (sx * (lx - .012), -.010, lz - .02)], .034, .016, v3(1, 0, 0), tile, .004, g)
    # iron: a plate with a keyhole, the tongue of the lid over it
    q.slab(np.array([(-.034, -.040), (.034, -.040), (.034, .012), (.020, .034), (0, .044), (-.020, .034), (-.034, .012)]) * [1, 1], 0, .003, 'iron', bev=.0012)
    plate = q
    for s_ in ('p', 'u', 't', 'b', 's'):
        pass
    hp = place((0, H - .052, z + .0008), 0, math.pi / 2)
    _last_onto(q, hp)
    q.lathe([(.0052, 0), (.0045, .0006), (.0005, .0008)], 12, (0, H - .050, z + .0042), 'coal', 0, axis=v3(0, 0, 1))
    q.box((0, H - .060, z + .0044), (.0022, .009, .0005), 'coal')
    L.box((0, -.012 + (.012 if round_ else 0), lz - .012 + .006), (.016, .030, .0022), 'iron', bev=.001)
    q.take(L, place((0, H + .001, -z - .012), 0, -open_))
    for sx in (-1, 1):                                           # rope handles hang from two holes
        y = foot + (H - foot) * .66
        a, c = v3(sx * (x + .002), y, -.07), v3(sx * (x + .002), y, .07)
        s_ = np.linspace(0, math.pi, 11)
        way = np.stack([sx * (x + .010 + .012 * np.sin(s_)), y - .055 * np.sin(s_), -.07 * np.cos(s_)], 1)
        way = np.concatenate([[a - v3(sx * .006, 0, 0)], way, [c - v3(sx * .006, 0, 0)]])
        q.tube(way, .0085, 9, rope, wob=.05)
    return p.put([((0, high / 2, 0), (x, high / 2, z))] if stop else [], top=p.m[1, 3] + high, inside=[(-x + t + .01, x - t - .01, foot + .025, -z + t + .01, z - t - .01)], at=p.at)


def _last_onto(q, m):
    """moves what was made by the last slab (its pieces share no older corners)"""
    k = 3
    for i in range(len(q.p) - k, len(q.p)):
        q.p[i] = q.p[i] @ m[:3, :3].T + m[:3, 3]


# ------------------------------------------------------------ soft things
def pillow(b, m, wide=.58, deep=.38, fat=.13, tile='linen', seed=0, dent=0., piping=None, back=None, round_=False):
    """a pillow full of feathers: pinched corners, folds that run to them. m: 4 x 4 matrix of the middle of its underside, or a place. dent: where a head was (0 to 1)"""
    m = m if np.shape(m) == (4, 4) else place(m)
    g = np.random.default_rng(3000 + seed)
    q = Bag(int(g.integers(1e9)))
    n = 23
    e = np.sin(np.linspace(-math.pi / 2, math.pi / 2, n))
    U, V = np.meshgrid(e, e)
    if round_:                                                   # the square is bent into a disc
        X, Z = U * np.sqrt(1 - V * V / 2), V * np.sqrt(1 - U * U / 2)
        full = np.clip(1 - (X * X + Z * Z), 0, 1) ** .42
    else:
        pull = .075
        X, Z = U * (1 - pull * (1 - V * V)), V * (1 - pull * 1.3 * (1 - U * U))
        full = (np.clip(1 - U ** 2, 0, 1) * np.clip(1 - V ** 2, 0, 1)) ** .31
    wrinkle = np.zeros_like(U)
    if round_:
        A = np.arctan2(Z, X)
        R = np.hypot(X, Z)
        wrinkle = np.sin(A * 13 + g.random() * 6) * np.clip(R - .45, 0, 1) * np.clip(1 - R, 0, 1) * 1.6 + .5 * np.sin(A * 7 + g.random() * 6) * np.clip(R - .3, 0, 1) * (1 - R)
    else:
        for sx in (-1, 1):
            for sz in (-1, 1):
                dx, dz = 1 - sx * U, 1 - sz * V
                r = np.hypot(dx, dz)
                wrinkle += np.sin(np.arctan2(dz, dx) * g.uniform(9, 12) + g.random() * 6) * np.exp(-((r - .42) / .30) ** 2)
        wrinkle += .7 * np.sin(U * g.uniform(8, 11) + g.random() * 6) * np.exp(-((1 - np.abs(V)) / .22) ** 2) + .5 * np.sin(V * g.uniform(8, 11) + g.random() * 6) * np.exp(-((1 - np.abs(U)) / .22) ** 2)
    lump = .06 * np.sin(U * 2.3 + g.random() * 6) * np.sin(V * 2.1 + g.random() * 6)
    y = fat * full * (1 + lump) + .0075 * wrinkle * (full > .02) * np.clip(full * 1.6, 0, 1)
    if dent:
        y = y - dent * fat * .55 * np.exp(-((U - g.uniform(-.15, .15)) ** 2 / .16 + (V - .1) ** 2 / .22))
    low = fat * .40
    s = q.group()
    top = np.stack([X * wide / 2, low + y * (1 - low / fat) , -Z * deep / 2], -1)
    bot = np.stack([X * wide / 2, low * (1 - np.clip(full * 1.12, 0, 1)), -Z * deep / 2], -1)
    uv = np.stack([X * wide / 2, Z * deep / 2], -1) + g.random(2) * 2
    q.grid(top, uv, tile, s)
    q.grid(bot, uv + .4, back or tile, q.group(), flip=True)
    ring = np.concatenate([top[0, :-1], top[:-1, -1], top[-1, :0:-1], top[:0:-1, 0]])
    keep = np.concatenate([[True], np.linalg.norm(np.diff(ring, axis=0), axis=1) > .008])
    q.ring(ring[keep], .0046 if piping else .0036, 7, piping or tile)
    b.take(q, m)


def folded(b, m, wide=.42, deep=.30, tiles=('wool', 'linen'), thick=.022, seed=0, hem=None):
    """blankets folded and laid on each other, one tile for each. m: matrix or place under the middle of the pile; the folds look to +z. Returns how high the pile is"""
    m = m if np.shape(m) == (4, 4) else place(m)
    g = np.random.default_rng(4000 + seed)
    y = 0.
    q = Bag(int(g.integers(1e9)))
    for i, tile in enumerate(tiles):
        s = Bag(int(g.integers(1e9)))
        layers = int(g.integers(2, 4))
        w, d, t = wide * g.uniform(.90, 1.0), deep * g.uniform(.90, 1.0), thick * g.uniform(.85, 1.2) / 2
        nx = 9
        fx = np.linspace(-1, 1, nx)
        # seen from the side: a cloth laid to and fro, every bend a round one
        pts = []
        for k in range(layers):
            yy = t + 2 * t * 1.03 * k
            z0, z1 = (d / 2, -d / 2) if k % 2 else (-d / 2, d / 2)
            z1 += g.uniform(-.006, .006)
            for v in np.linspace(0, 1, 7)[:-1 if k < layers - 1 else None]:
                pts.append((z0 + (z1 - z0) * v, yy + .0025 * math.sin(v * 6 + i + k)))
        way = q.bend(np.array([(0, yy, zz) for zz, yy in pts]), 3)
        dd = unit(np.gradient(way, axis=0))
        nn = np.stack([0 * dd[:, 0], dd[:, 2], -dd[:, 1]], 1)
        r = t * .93
        bow = 1 + .010 * np.sin(np.arange(len(way)) * .7 + g.random() * 6)
        def side(o):
            return np.stack([np.stack([fx * w / 2 * k, way[j, 1] + nn[j, 1] * o * r + .002 * np.cos(fx * 3 + i), way[j, 2] + nn[j, 2] * o * r + .003 * np.cos(fx * 2 + j * .1)], 1) for j, k in enumerate(bow)])
        A, B = side(1.), side(-1.)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
        U = np.stack(np.meshgrid(fx * w / 2, L), -1) + g.random(2) * 2
        s.grid(A, U, tile, s.group(), flip=True)
        s.grid(B, U, tile, s.group())
        rim = np.concatenate([(A[:, 0] + B[:, 0]) / 2]), np.concatenate([(A[:, -1] + B[:, -1]) / 2])
        for e in rim:
            s.tube(e, r * 1.03, 7, hem or tile, up=v3(1, 0, 0))
        for e in (0, -1):
            s.tube((A[e] + B[e]) / 2, r * 1.03, 7, hem or tile, up=UP)
        q.take(s, place((g.uniform(-.012, .012), y, g.uniform(-.008, .008)), g.uniform(-.05, .05)))
        y += 2 * t * 1.03 * layers + .001
    b.take(q, m)
    return y


def throw(b, wide, deep, at, solids, seed=0, turn=0., tiles=('wool',), widths=None, puff=None, thread=None, thick=.0045, every=.045, hem=None, back=None, stiff=.10, steps=240, m=None, **more):
    """a cloth or a quilt that falls on things and stays as it lands. solids: from throws.py, in the frame of m (the room if m is None)"""
    X = throws.fall(throws.flat(wide, deep, every, at, turn), solids, steps, stiff, off=thick + .003, seed=seed, **more)
    q = Bag(5000 + seed)
    throws.sheet(q, X, thick, tiles, widths, hem, every, puff, thread, back, seed)
    b.take(q, m)
    return X


def mattress(b, m, wide, deep, thick=.14, tile='linen', stripe=None, seed=0):
    """a sack of straw with rounded edges, not quite even. stripe: tile of the narrow stripes in it"""
    m = m if np.shape(m) == (4, 4) else place(m)
    g = np.random.default_rng(6000 + seed)
    q = Bag(int(g.integers(1e9)))
    x, z, r = wide / 2, deep / 2, thick * .42
    nx = max(8, int(wide / .07))
    f = np.linspace(-1, 1, nx * 2 + 1)
    a = np.concatenate([np.linspace(-math.pi / 2, math.pi / 2, 7)])
    prof = [(z - r + math.cos(k) * r, thick / 2 + math.sin(k) * (thick / 2)) for k in a]
    zs = np.linspace(z - r, -z + r, 12)[1:-1]
    prof += [(k, thick) for k in zs] + [(-(z - r) - math.cos(k) * r, thick / 2 + math.sin(k) * thick / 2) for k in a[::-1]] + [(k, 0) for k in zs[::-1]]
    prof = np.array(prof + prof[:1])
    close = np.clip((1 - np.abs(f)) * x / r, 0, 1)
    close = np.sqrt(1 - (1 - close) ** 2)
    P = np.zeros((len(prof), len(f), 3))
    P[..., 0] = f * x
    P[..., 2] = prof[:, :1] * (1 - (1 - close) * r / z)[None]
    P[..., 1] = thick / 2 + (prof[:, 1:] - thick / 2) * np.maximum(close, .02)[None]
    lump = drape_noise(P[..., 0], P[..., 2], g)
    P[..., 1] += np.where(prof[:, 1:] > thick * .6, .012 * lump, 0) * close[None]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    U = np.stack(np.meshgrid(f * x, L), -1) + g.random(2)
    s = q.group()
    if stripe:
        for i in range(0, len(f) - 1, 2):
            q.grid(P[:, i:i + 3], U[:, i:i + 3], tile if (i // 2) % 3 else stripe, s)
    else:
        q.grid(P, U, tile, s)
    b.take(q, m)


def drape_noise(x, z, g):
    out = 0.
    for k in range(5):
        a = g.uniform(0, TAU)
        out = out + np.sin((x * math.cos(a) + z * math.sin(a)) * g.uniform(6, 14) + g.random() * 6)
    return out / 3


def bed(b, at, turn=0., wide=1.0, long=1.95, seed=0, high=.36, tile='wood', kind=None, sheet='linen', strips=('indigo', 'sack', 'wool', 'sack', 'indigo'), widths=None, thread='linen', hem=None, back='sack',
        pillows=1, puff=(.095, .010), made=1., wall=None, blanket=None, stop=True):
    """a bed as one gets up from it: straw mattress, sheet, pillow with a dent, a quilt that hangs over its sides. `at`: the middle of its feet, its head is at -z.
    kind: 'posts' (turned posts, boards between them) or 'board' (one sawn board at the head and one at the foot). high: of the frame. made: 1 the quilt lies straight, 0 it is thrown back.
    wall: 'left' or 'right', that side stands at a wall. blanket: tile of a blanket folded over the foot. Returns top: where one lies"""
    p = _Piece(b, at, turn, seed)
    q, g = p.q, p.g
    x, z = wide / 2, long / 2
    kind = kind or ('posts', 'board')[int(g.integers(2))]
    H, F = g.uniform(.92, 1.02), g.uniform(.60, .66)
    for sx in (-1, 1):
        beam(q, [(sx * (x - .002), high - .085, -z + .02), (sx * (x - .002), high - .085, z - .02)], .17, .030, v3(1, 0, 0), tile, .007, g)
    crown = lambda w, h, k: [(-w, 0), (w, 0), (w, h - k), (w * .86, h - k * .92), (w * .60, h - k * .22), (w * .30, h), (0, h * 1.0 + .006), (-w * .30, h), (-w * .60, h - k * .22), (-w * .86, h - k * .92), (-w, h - k)]
    for zz, hh, rise in ((-z, H, .13), (z, F, .08)):
        if kind == 'posts':
            for sx in (-1, 1):
                a = v3(sx * (x + .004), 0, zz)
                c = hh + .05
                f = lambda y: y / c
                turned(q, a, a + UP * c, [(0, .022), (f(.02), .027), (f(.07), .021), (f(.09), .030), (f(.11), .030), (f(.13), .024), (f(high - .20), .031), (f(high - .19), .035), (f(high + .02), .035), (f(high + .03), .029),
                                           (f(high + .06), .024), (f((high + hh) / 2), .028), (f(hh - .06), .024), (f(hh - .045), .031), (f(hh - .03), .031), (f(hh - .015), .018), (f(hh + .005), .026), (f(hh + .025), .029), (f(hh + .042), .018), (1, .004)], 16, tile, g)
            line = crown(x - .008, hh - high + .10, rise)
            line = np.concatenate([np.array(line[:3]), smooth(line[2:], 4, False)[1:]])
            cut(q, line, .024, place((0, high - .10, zz)), tile, .006, g=g, grain=0)
        else:
            w = x + .028
            line = [(-w, 0), (-w + .09, 0), (-w + .13, .07), (w - .13, .07), (w - .09, 0), (w, 0), (w, hh - rise), (w * .86, hh - rise * .9), (w * .55, hh - rise * .2), (0, hh), (-w * .55, hh - rise * .2), (-w * .86, hh - rise * .9), (-w, hh - rise)]
            line = np.concatenate([np.array(line[:6]), smooth(line[6:], 4, False)])
            cut(q, line, .036, place((0, 0, zz)), tile, .009, g=g, grain=0)
    thick = .15
    y = high - .055
    mattress(q, (0, y, 0), wide - .045, long - .05, thick, sheet, None, seed)
    top = y + thick
    beam(q, [(0, y - .012, -z + .02), (0, y - .012, z - .02)], wide - .05, .020, UP, tile, .003, g, dents=0)
    for k in range(pillows):
        px = 0 if pillows == 1 else (k - .5) * wide * .47
        pillow(q, place((px + g.uniform(-.02, .02), top + .004, -z + .25), g.uniform(-.10, .10), -.10), min(.62, wide * .74 / pillows * (1 if pillows == 1 else 1.3)), .38, .14, sheet, seed * 7 + k, dent=.8, piping=hem)
    solids = [throws.box((0, top - .10, 0), (x - .020, .10, z - .02), .055), throws.box((0, high - .085, 0), (x + .013, .085, z), .02), throws.box((0, F / 2, z), (x + .04, F / 2, .022), .015), throws.floor(.012)]
    if pillows:
        solids.append(throws.egg((0, top + .05, -z + .25), (x * .72, .085, .20)))
    if wall:
        s_ = -1 if wall == 'left' else 1
        solids.append(throws.side((s_ * (x + .05), 0, 0), (-s_, 0, 0)))
    over = .27
    W, D = wide + 2 * over, long - .52 + .05
    mid = v3((0 if not wall else (.10 if wall == 'left' else -.10)), top + .13, z - .05 - D / 2)
    flat = throws.flat(W, D, .05, mid, g.uniform(-.035, .035))
    start = mid + (flat - mid) * [.965, 1, .97]                    # a little more cloth than room: so it lies in folds
    X = throws.fall(start, solids, 260, .16, .5, off=.016, seed=seed, like=flat)
    over = None
    if made < 1:                                                 # somebody threw it back when getting up
        c = 0 if wall == 'right' or (not wall and g.random() < .5) else 1
        k = .60 + .25 * made
        over = (k, .5, .95, (.75 if c else -.75) * (1 - made * .4), .026)
    s = Bag(int(g.integers(1e9)))
    throws.sheet(s, X, .007, strips, widths, hem or strips[0], .05, puff, thread, back, seed, turned_back=over)
    q.take(s)
    if blanket:
        solids2 = [throws.box((0, top - .10, 0), (x + .010, .115 + puff[1], z - .02), .06)] + solids[1:]
        Y = throws.fall(throws.flat(wide + .40, .46, .045, (0, top + .16, z - .36), g.uniform(-.06, .06)), solids2, 200, .10, .6, off=.014, seed=seed + 1)
        s = Bag(int(g.integers(1e9)))
        throws.sheet(s, Y, .006, [blanket], None, hem or blanket, .045, None, thread, None, seed + 1)
        q.take(s)
    return p.put([((0, (top + .05) / 2, 0), (x + .02, (top + .05) / 2, z + .02)), ((0, H / 2, -z), (x + .03, H / 2, .035))] if stop else [], top=p.m[1, 3] + top, at=p.at)


# ------------------------------------------------------------ to look at: python3 household/see.py furniture
def _in_chest(b, seed, **k):
    r = chest(b, (0, 0, 0), 0, seed=seed, **k)
    x0, x1, y, z0, z1 = r['inside'][0]
    folded(b, (x0 + .22, y, 0), .36, .30, ('wool', 'linen', 'indigo', 'wool', 'sack'), .024, 3)
    folded(b, (x1 - .22, y, 0), .34, .30, ('linen', 'indigo', 'linen'), .022, 4)


SHOW = dict(
    chair=lambda b: (chair(b, (-.45, 0, 0), .5, 1, kind='ladder'), chair(b, (.45, 0, 0), -.4, 3, kind='board')),
    chair2=lambda b: (chair(b, (-.45, 0, 0), 2.6, 2, kind='board'), chair(b, (.45, 0, 0), -.4, 5, kind='ladder', arms=True, seat='warm')),
    stool=lambda b: (stool(b, (-.5, 0, 0), .2, seed=1, kind='round'), stool(b, (0, 0, .1), .2, seed=2, kind='soft', leg='turned'), stool(b, (.45, 0, 0), .2, .26, .30, seed=3, kind='square')),
    table=lambda b: table(b, (0, 0, 0), .25, 1.5, seed=1, kind='legs'),
    table2=lambda b: table(b, (0, 0, 0), .35, 1.5, seed=2, kind='sawn'),
    table3=lambda b: table(b, (0, 0, 0), .2, .95, seed=3, kind='round', high=.62),
    bench=lambda b: (bench(b, (0, 0, -.3), .2, 1.3, 1, kind='slab'), bench(b, (0, 0, .4), .2, 1.1, 2, kind='board')),
    settle=lambda b: settle(b, (0, 0, 0), .3, seed=1),
    shelf=lambda b: shelf(b, (0, 0, -.3), .2, seed=1),
    small=lambda b: (wall_shelf(b, (-.45, 1.0, -.6), 0, .8, seed=1), wall_shelf(b, (.5, 1.1, -.6), 0, .8, seed=2, pegs=3), rail(b, (0, .6, -.6), 0, 1., 4, 3)),
    cupboard=lambda b: cupboard(b, (0, 0, -.3), .3, seed=1, open_=1.3),
    dresser=lambda b: dresser(b, (0, 0, -.4), .2, seed=2),
    chest=lambda b: chest(b, (0, 0, 0), .4, seed=1),
    chest2=lambda b: _in_chest(b, 2, open_=1.75),
    chest3=lambda b: chest(b, (0, 0, 0), -.4, seed=3, round_=True),
    bed=lambda b: bed(b, (0, 0, 0), .5, seed=1, kind='posts', blanket='wool'),
    bed2=lambda b: bed(b, (0, 0, 0), .9, 1.15, seed=2, kind='board', made=.2, strips=('wool', 'sack', 'indigo', 'linen')),
    pillow=lambda b: (pillow(b, (-.35, 0, 0), seed=1, dent=.8), pillow(b, (.35, 0, .1), .42, .42, .13, 'indigo', 2, piping='linen'), pillow(b, (0, 0, .45), .40, .40, .10, 'wool', 3, round_=True)),
    folded=lambda b: (folded(b, (-.3, 0, 0), tiles=('wool', 'linen', 'indigo'), seed=1), folded(b, (.3, 0, .1), .36, .28, ('linen', 'sack', 'wool', 'linen'), .018, 2)),
)

"""What comes from bees, for every room of the village: candles in every state with what they stand in, honey in glasses and pots, honeycomb, blocks of wax,
hives of straw. By the beekeeper's thread. Metres; `at` is where a thing stands; `seed` makes it another one, so never use the same number twice side by side.

    from household import wax
    wax.lit(b, (x, y, z), 'pan', seed=3)                    a burning candle in its stick, with its flame and the mark for it. Returns the tip of the wick
    wax.candle(b, at, r, h, seed, burnt=0..1, burns=True)   only the candle. burnt 0: new, .5: half, 1: a stump that drowns in its own puddle
    wax.stick(b, at, kind, seed, turn)                      only the stick: 'pan' 'turned' 'iron' 'cup' 'stone' 'wall'. Returns (top, widest candle)
    wax.taper(b, at, h, seed)    wax.bunch(b, m, n, h, seed)    wax.dipped(b, at, h, seed)      thin new ones: standing, a tied bunch lying, a pair on its wick
    wax.glass(b, at, r, h, seed, age, lid)                  honey in a glass. age 0 light to 1 nearly black. lid: 'cloth' 'cork' 'wood' None (open, full)
    wax.pot(b, at, r, h, seed, lid, dipper)                 a honey pot of clay, turned like a hive
    wax.dipper(b, a, z, seed)                               from its head to the end of its handle
    wax.comb(b, m, wide, high, seed, both)                  a piece of honeycomb with real cells. m: 4 x 4, it lies in x and z, its face up
    wax.dish(b, at, r, seed)                                comb in a bowl, in its own honey
    wax.cake(b, at, r, h, seed, cut)    wax.bar(b, at, half, turn, seed)    clean wax, turned out of a bowl or poured into a mould
    wax.skep(b, at, r, h, seed, turn, door, made)           a hive of straw rope, sewn. made .5: half done, open on top

A burning candle leaves a mark flame_N (its wick) in b.marks and says itself how bright it is: add b.lamps.append(Lamp(tip + UP * .05, .10, .03)) for its light.
After light.shine call wax.glow(p, t, l, marks): wax and honey let light through, that is what makes them look like wax and honey."""
import math

import numpy as np

from hand import TAU, UP, Bag, Noise, place, step, unit, v3
from tiles import NAMES

NO = Noise(77, 24)
AGES = ('light', 'amber', 'dark')
FIELD = {'clean': (.5, .5), 'lid': (1.5, .5), 'honey': (.5, 1.5), 'old': (1.5, 1.5), 'full': (1.5, 1.84), 'plain': (.5, 1.84)}      # their middles on the pages


PLAIN = [False]                                                 # True while a room for weak phones is made: the same things, whole and closed, with fewer sides and without strings, stitches and drips
few = lambda n, least=7: max(least, int(round(n * .36))) if PLAIN[0] else n


# ------------------------------------------------------------ help
def _rows(b, P, tile, U=None, flip=False, smooth=True, group=None):
    """a grid closed all round, rows from below to above, seen from outside; its picture runs round it"""
    P = np.asarray(P, float)
    if U is None:
        ring = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[len(P) // 2], axis=0), axis=1))])
        up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))])
        U = np.stack(np.meshgrid(ring, -up), -1) + b.r.random(2) * 2
    b.grid(P, U, tile, group if group is not None else b.group() if smooth else 0, flip=flip)
    return P


def _round(prof, n, at, shape=None, lean=(0., 0.), turn=0., squash=(1., 1.)):
    """corners of something turned: (rows, n + 1, 3). shape(angle, height) -> how much wider"""
    prof = np.asarray(prof, float)
    a = np.linspace(0, TAU, n + 1) + turn
    A, R = np.meshgrid(a, prof[:, 0])
    H = np.repeat(prof[:, 1:], n + 1, 1)
    W = R if shape is None else R * shape(A, H)
    P = np.stack([np.cos(A) * W * squash[0] + H * lean[0], H, -np.sin(A) * W * squash[1] + H * lean[1]], -1)
    P[:, -1] = P[:, 0]
    return P + np.asarray(at, float)


def _cap(b, ring, mid, tile, uv=None, down=False, group=0):
    """closes a ring with a fan"""
    ring = np.asarray(ring, float)
    n = len(ring) - 1
    q = np.stack([np.repeat(np.asarray(mid, float)[None], n, 0), ring[:-1], ring[1:]], 1)
    w = q[..., [0, 2]] + 0.
    if uv is not None:
        w = w - w.reshape(-1, 2).mean(0) + np.asarray(uv)
    if down:
        q, w = q[:, ::-1], w[:, ::-1]
    b.tris(q, w, tile, group)


def _field(name, xy, turn=0.):
    """a place on the pages honey and comb: xy in metres from the middle of that field"""
    xy = np.asarray(xy, float)
    m = {'full': .13, 'plain': .13}.get(name, .44)
    return np.clip(xy, -m, m) + FIELD[name]


def _drop(b, path, rad, tile, n=8, uv=None, flat=1.):
    b.tube(np.asarray(path, float), rad, n, tile, flat=flat)


def _fire(b, tip):
    k = sum(x.startswith('flame_') for x in b.marks)
    b.mark('flame_%d' % k, tip)


# ------------------------------------------------------------ candles
def candle(b, at, r=.022, h=.16, seed=0, burnt=.3, burns=False, tile='wax', foot=True, n=18, most=9.):
    """h is how high it stands now. foot: wax that has run down stands round it, never wider than `most`. Returns the tip of the wick"""
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    lean = q.normal(size=2) * .018 * min(1, h / .1)
    if burnt <= .02:
        return taper(b, at, h, seed, r, tile)
    n = few(n)
    low, turn, deep = q.uniform(0, TAU), q.uniform(0, TAU), min(.45 * r + .006 * burnt, h * .45)
    a = np.linspace(0, TAU, n + 1)
    rim = h - (.10 + .30 * burnt) * r * (1 + np.cos(a - low)) - .10 * r * np.sin(3 * a + turn) - .05 * r * np.sin(5 * a + 2 * turn)
    rim[-1] = rim[0]
    wide = 1 + .035 * np.sin(2 * a + turn) + .02 * np.sin(5 * a)
    wide[-1] = wide[0]
    P = []
    for f, w, d in ((0, 1.03, 0), (.10, 1.0, 0), (.40, .99, 0), (.72, .975, 0), (1, .965, -.10 * r), (1, .90, .03 * r), (1, .78, .0), (1, .62, -.40 * deep), (1, .40, -.86 * deep), (1, .12, -deep)) if not PLAIN[0] else ((0, 1.03, 0), (1, .965, -.10 * r), (1, .78, .0), (1, .12, -deep)):
        y = rim * f + d if f < 1 else rim + d if d > -.35 * deep else (h - .2 * r) * 1. + d + (rim - h) * max(0, 1 + d / deep) * .6
        x = np.cos(a) * r * wide * w + lean[0] * y
        z = -np.sin(a) * r * wide * w + lean[1] * y
        P.append(np.stack([x, y, z], -1) + at)
    _rows(b, P, tile)
    floor = P[-1][:-1].mean(0)
    _cap(b, P[-1], floor, tile)
    # what has run over: most where the rim is lowest
    k = 0 if PLAIN[0] else int(round(2 + 4 * burnt + q.integers(0, 2)))
    used = []
    for i in range(k):
        w = low + (q.normal() * .9 if i < k - 1 else math.pi + q.normal() * .4)
        if any(abs((w - x + math.pi) % TAU - math.pi) < .42 for x in used):
            continue
        used.append(w)
        y1 = np.interp((w % TAU), a, rim) - .02 * r
        l = y1 * q.uniform(.30, .72) if i else y1 * .90
        c = r * q.uniform(.13, .20)
        ys = np.array([y1 + c * .3, y1 - l * .10, y1 - l * .45, y1 - l * .80, y1 - l * .94, y1 - l - c * .2])
        o = v3(math.cos(w), 0, -math.sin(w))
        side = np.cross(o, UP)
        path = at + o * (r * .985)[None] if False else np.array([at + o * r * .975 + UP * y + v3(lean[0], 0, lean[1]) * y + side * (.10 * r * math.sin(y * 60 + i)) for y in ys])
        path[0] = path[0] - o * r * .10
        _drop(b, path, c * np.array([.75, 1., .72, .85, 1.22, .55]), tile, 8)
    if foot and burnt > .25 and not PLAIN[0]:                                   # a puddle that has set, with a round lip
        w = max(r * 1.08, min(r * (1.25 + .50 * burnt), most / 1.24))
        s = lambda A, H: 1 + .13 * np.sin(2 * A + turn) + .08 * np.sin(3 * A + low) + .05 * np.sin(5 * A)
        t = .0035 + .003 * burnt
        P = _round([(w, .0003), (w * 1.02, t * .5), (w * .97, t), (w * .80, t * 1.1), (r * .9, t * 1.6 + .001)], n, at, s)
        _rows(b, P, tile)
    tip = wick(b, floor, .010 + .05 * r + deep * .55, seed, burns)
    if burns:
        _fire(b, tip)
    return tip


def wick(b, at, l, seed=0, burns=False, new=False):
    """a twisted thread; where it has burnt it is black and bends over"""
    q = np.random.default_rng(seed + 90)
    a = q.uniform(0, TAU)
    o = v3(math.cos(a), 0, math.sin(a))
    e = (0, .0, .1, .32) if not new else (0, .05, .1, .14)
    path = np.array([at - UP * .004 + o * l * e[0], at + UP * l * .38 + o * l * e[1], at + UP * l * .72 + o * l * e[2], at + UP * l + o * l * e[3]])
    if PLAIN[0]:
        b.tube(path[[0, 3]], .0022, 3, 'linen' if new else 'coal')
        return path[-1]
    b.tube(path[:2], .0016, 6, 'linen' if new else 'coal', caps=False)
    b.tube(path[1:], [.0017, .0018, .0015], 6, 'linen' if new else 'coal')
    return path[-1]


def taper(b, at, h=.22, seed=0, r=.012, tile='wax', n=16):
    """a new one, dipped: slimmer towards its top, with the shoulder every dipping leaves"""
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    s = lambda A, H: 1 + .025 * np.sin(H * 70 + A + seed) + .02 * np.sin(2 * A + seed)
    lean = q.normal(size=2) * .008
    P = _round([(r * .94, 0), (r, .03 * h), (r * .985, .25 * h), (r * .95, .55 * h), (r * .88, .82 * h), (r * .78, .93 * h), (r * .52, .975 * h), (r * .16, h)] if not PLAIN[0] else [(r, 0), (r * .88, .86 * h), (r * .16, h)], few(n, 6), at, s, lean)
    _rows(b, P, tile)
    _cap(b, P[0], P[0][:-1].mean(0), tile, down=True)
    top = P[-1][:-1].mean(0)
    return wick(b, top, .016 + .3 * r, seed, new=True)


def bunch(b, m, n=7, h=.22, seed=0, r=.0105, tile='wax'):
    """a handful of new ones tied together, lying along x"""
    q = np.random.default_rng(seed)
    s = Bag(int(q.integers(1e6)))
    where = [(0, 0), (1, 0), (-1, 0), (.5, .87), (-.5, .87), (0, 1.73), (2, 0), (1.5, .87), (-2, 0)][:n]
    low = r * 1.02
    for i, (x, y) in enumerate(where):
        t = Bag(int(q.integers(1e6)))
        taper(t, (0, 0, 0), h * q.uniform(.94, 1.04), seed + i, r, tile, 14)
        k = place((0, 0, 0), 0, 0, -math.pi / 2)
        k[:3, 3] = (-h / 2 + q.normal() * .004, low + y * r * 1.98, x * r * 2.02)
        s.take(t, k)
    zs, ys = np.array([w[0] for w in where]) * r * 2.02, np.array([w[1] for w in where]) * r * 1.98 + low
    a = np.linspace(0, TAU, few(18, 8) + 1)[:-1]
    far = np.array([max((zs * math.cos(w) + (ys - ys.mean()) * math.sin(w)).max() + r, 0) for w in a]) + .0015
    for x in (.001,) if PLAIN[0] else (-.004, .001, .0055):
        ring = np.stack([0 * a + x, ys.mean() + np.sin(a) * far, np.cos(a) * far], 1)
        s.ring(np.maximum(ring, [-9, .0018, -9]), .0055 if PLAIN[0] else .0021, 4 if PLAIN[0] else 6, 'rope')
    if PLAIN[0]:
        return b.take(s, m)
    k = [np.array([.001, ys.max() + r + .001, .004]), np.array([.02, ys.max() + r * 1.2, .02]), np.array([.035, ys.max() * .8, .034]), np.array([.045, ys.max() * .3 + .004, .042])]
    s.tube(s.bend(k, 4), .0017, 6, 'rope')
    k = [np.array([.001, ys.max() + r + .001, .004]), np.array([-.012, ys.max() + r * 1.3, .02]), np.array([-.024, ys.max() * .9, .036])]
    s.tube(s.bend(k, 4), .0017, 6, 'rope')
    b.take(s, m)


def dipped(b, at, h=.20, seed=0, r=.0105, gap=.034, turn=0., tile='wax'):
    """two on one wick, as they hang to cool. at: where the wick lies over its rod"""
    at = np.asarray(at, float)
    q = np.random.default_rng(seed)
    o = v3(math.cos(turn), 0, -math.sin(turn))
    ends = []
    for s in (-1, 1):
        l = h * q.uniform(.95, 1.05)
        top = at + o * s * gap / 2 - UP * (.055 + .01 * q.random())
        sh = lambda A, H: 1 + .03 * np.sin(H * 80 + A + seed)
        P = _round([(r * .15, -l - .006), (r * .55, -l - .001), (r * .92, -l + .010), (r, -l * .80), (r * .97, -l * .45), (r * .86, -l * .15), (r * .66, -.012), (r * .30, -.003), (r * .12, .004)] if not PLAIN[0] else [(r * .15, -l - .006), (r * .95, -l + .008), (r * .86, -l * .15), (r * .12, .004)], few(16, 6), top, sh)
        _rows(b, P, tile)
        ends.append(top)
    way = b.bend([ends[0], at + UP * .001, ends[1]], 1) if PLAIN[0] else b.bend([ends[0], at + o * -gap * .30 - UP * .012, at + UP * .001, at + o * gap * .30 - UP * .012, ends[1]], 4)
    b.tube(way, .0014, 4 if PLAIN[0] else 6, 'linen', caps=False)


# ------------------------------------------------------------ what they stand in
def stick(b, at, kind='pan', seed=0, turn=0., tile=None, size=1.):
    """returns (where the candle stands, how thick it may be). wall: `at` is on the wall, +z of `turn` looks into the room"""
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    c, s = math.cos(turn), math.sin(turn)
    X, Z = v3(c, 0, -s), v3(s, 0, c)
    k = size
    if kind == 'pan':                                          # a saucer with a ring for one finger
        t = tile or ('copper', 'iron', 'clay')[seed % 3]
        w = (.0045 if t == 'clay' else .0022) * k
        R = q.uniform(.060, .070) * k
        P = _round([(R * .74, 0), (R * .80, .0015), (R * .93, .009 * k), (R, .017 * k), (R + w * .4, .0185 * k), (R - w * .5, .0195 * k), (R - w * 1.6, .0165 * k), (R * .90 - w, .009 * k), (R * .78, .004 * k), (.020 * k, .0035 * k)], few(22, 9), at)
        _rows(b, P, t)
        _cap(b, P[0], at, t, down=True)
        P = _round([(.0205 * k, .0035 * k), (.0175 * k, .008 * k), (.0165 * k, .024 * k), (.019 * k, .028 * k), (.0185 * k, .030 * k), (.0145 * k, .0295 * k), (.0135 * k, .012 * k)], few(18), at)
        _rows(b, P, t)
        _cap(b, P[-1], at + UP * .012 * k, t)
        a = np.linspace(-2.35, 2.35, 13)
        m = at + X * (R + .013 * k) + UP * .021 * k
        b.tube(np.array([m + X * math.cos(w_) * .0155 * k + UP * math.sin(w_) * .0155 * k for w_ in (a[::3] if PLAIN[0] else a)]), .0030 * k, few(8, 4), t)
        if not PLAIN[0]:
            b.plank(m - X * .010 * k + UP * .0165 * k, m + X * .013 * k + UP * .0205 * k, .014 * k, .003 * k, UP, t, 2, .001, wob=.02)
        return at + UP * .012 * k, .0135 * k
    if kind == 'turned':                                       # turned of wood on a lathe
        t = tile or ('warm', 'wood', 'dark')[seed % 3]
        h = q.uniform(.10, .19) * k
        f = np.array([(.92, 0), (1., .02), (.98, .06), (.70, .11), (.46, .15), (.40, .18), (.52, .22), (.54, .25), (.38, .29), (.27, .40), (.25, .55), (.30, .70), (.42, .76), (.44, .79), (.34, .83), (.38, .88), (.72, .94), (.78, .965), (.74, .985), (.52, .985), (.50, .90)])
        f = f[[0, 2, 5, 7, 10, 13, 15, 17, 18, 20]] if PLAIN[0] else f
        P = _round(f * [.044 * k, h], few(20), at)
        _rows(b, P, t)
        _cap(b, P[0], at, t, down=True)
        _cap(b, P[-1], at + UP * h * .90, t)
        return at + UP * h * .90, .021 * k
    if kind == 'iron':                                         # three bent feet, a plate, a spike
        t = tile or 'iron'
        h = q.uniform(.07, .13) * k
        for i in range(3):
            w = TAU * i / 3 + turn + .3
            o = v3(math.cos(w), 0, math.sin(w))
            b.tube(b.bend([at + UP * h * .93, at + o * .010 * k + UP * h * .60, at + o * .034 * k + UP * h * .22, at + o * .052 * k + UP * .0035, at + o * .062 * k + UP * .0035, at + o * .065 * k + UP * .009], 3), .0034 * k, few(8, 4), t)
        _rows(b, _round([(.006 * k, h * .45), (.0075 * k, h * .5), (.006 * k, h * .55)], few(12, 5), at), t)
        P = _round([(.008 * k, h * .92), (.030 * k, h * .95), (.036 * k, h + .003), (.036 * k, h + .0055), (.0335 * k, h + .0055), (.028 * k, h * .95 + .0045)], few(20), at)
        _rows(b, P, t)
        _cap(b, P[-1], at + UP * (h * .95 + .003), t)
        return at + UP * (h * .95 + .0035), .024 * k
    if kind == 'cup':                                          # an old cup without its handle
        t = tile or ('clay', 'glaze')[seed % 2]
        R, h = .034 * k, .045 * k
        P = _round([(R * .62, 0), (R * .70, .002), (R * .92, h * .35), (R, h * .75), (R * 1.03, h), (R * .97, h + .0015), (R * .90, h * .97), (R * .87, h * .62)], few(20), at)
        _rows(b, P, t)
        _cap(b, P[0], at, t, down=True)
        s_ = lambda A, H: 1 + .0 * A
        P = _round([(R * .88, h * .60), (R * .60, h * .64), (.0205 * k, h * .66)], few(20), at, s_)
        _rows(b, P, 'wax')
        _cap(b, P[-1], at + UP * h * .66, 'wax')
        return at + UP * h * .60, .021 * k
    if kind == 'stone':                                        # a flat stone from the brook
        a = np.linspace(0, TAU, 15)[:-1]
        R = .060 * k * (1 + .10 * np.sin(2 * a + seed) + .06 * np.sin(3 * a + 2 * seed))
        P = [np.stack([np.cos(a) * R * w, 0 * a + y, -np.sin(a) * R * w * .82], 1) + at for w, y in ((.86, 0), (1., .006), (1.02, .013), (.95, .020), (.80, .0235))]
        P = [np.concatenate([p, p[:1]]) for p in P]
        _rows(b, P, tile or 'slab')
        _cap(b, P[-1], at + UP * .024 * k, tile or 'slab')
        return at + UP * .0235 * k, .036 * k
    if kind == 'wall':                                         # a round plate on a nail, an arm, a pan
        t = tile or ('iron', 'copper')[seed % 2]
        R = .052 * k
        P = _round([(R * .97, 0), (R, .002), (R * .94, .0045), (R * .82, .0025), (R * .4, .0040), (R * .1, .0055)], few(20), (0, 0, 0))
        M = np.stack([X, Z, np.cross(X, Z)])
        P = P @ M + at
        _rows(b, P, t)
        _cap(b, P[-1], at + Z * .0055 * k, t)
        top = at + Z * .105 * k + UP * .0 * k
        b.tube(b.bend([at + Z * .003 - UP * .018 * k, at + Z * .040 * k - UP * .040 * k, at + Z * .085 * k - UP * .034 * k, top - UP * .002], 4), .0042 * k, few(8, 4), t)
        P = _round([(.008 * k, -.004 * k), (.024 * k, -.002 * k), (.036 * k, .006 * k), (.0375 * k, .009 * k), (.035 * k, .0095 * k), (.024 * k, .001 * k)], few(20), top)
        _rows(b, P, t)
        _cap(b, P[-1], top + UP * .001 * k, t)
        return top + UP * .001 * k, .021 * k
    raise ValueError(kind)


def lit(b, at, kind='pan', seed=0, turn=0., burnt=None, h=None, r=None, burns=True, tile=None, size=1.):
    """a candle in its stick. Returns the tip of the wick"""
    q = np.random.default_rng(seed + 400)
    top, most = stick(b, at, kind, seed, turn, tile, size)
    burnt = q.uniform(.3, .9) if burnt is None else burnt
    r = min(most * .97, r or most * .97)
    if h is None:
        h = r * np.interp(burnt, [0, .3, .6, 1], [16, 10, 5.5, 2.4]) if r < .016 else r * np.interp(burnt, [0, .3, .6, 1], [7, 5.2, 3.4, 1.5])
    return candle(b, top, r, h, seed, burnt, burns, foot=kind in ('stone', 'iron', 'wall') and burnt > .3, most={'stone': .044, 'iron': .032, 'wall': .031}.get(kind, 1) * size)


# ------------------------------------------------------------ honey
def glass(b, at, r=.055, h=.13, seed=0, age=None, lid='cloth', n=22):
    """honey in a blown glass"""
    n = few(n, 7)
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    age = q.random() if age is None else age
    k = min(int(age * 3), 2)
    kind = int(q.integers(3))                                  # belly, straight, shouldered
    f = ([(.80, 0), (.90, .012), (.985, .16), (1., .34), (.985, .52), (.93, .66), (.80, .775)],
         [(.88, 0), (.965, .014), (1., .10), (1., .34), (.995, .58), (.955, .70), (.80, .775)],
         [(.86, 0), (.95, .012), (.97, .12), (.985, .34), (1., .56), (.97, .68), (.80, .775)])[kind]
    if PLAIN[0]:
        f = [f[1], f[3], f[5], f[6]]
    f = np.array(f) * [r, h]
    turn = q.uniform(0, TAU)
    s = lambda A, H: 1 + .008 * np.sin(2 * A + seed) + .006 * np.sin(3 * A)
    P = _round(f, n, at, s, turn=turn)
    v = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(f, axis=0), axis=1))])
    v = (1 - v / v[-1]) * .992 + .004
    U = np.stack(np.meshgrid(np.linspace(0, 2, n + 1), (k + v) * 72 / 128), -1)
    b.grid(P, U, 'honey', b.group())
    _cap(b, P[0], at, 'honey', FIELD['plain'], down=True)
    top, w = h * .775, .80 * r                                 # the neck, and a thick lip
    lip = [(w, top), (w * .955, top + .012 * h), (w * .95, top + .06 * h), (w * 1.05, top + .075 * h), (w * 1.09, top + .105 * h), (w * 1.04, top + .135 * h), (w * .95, top + .13 * h), (w * .90, top + .05 * h), (w * .90, top - .01 * h)]
    if PLAIN[0]:
        lip = [lip[0], lip[4], lip[5], lip[8]] if lid is None else [lip[0], (w * 1.07, top + .12 * h)]
    G = _round(lip, n, at, s, turn=turn)
    a = np.linspace(-.12, .12, n + 1)
    U = np.stack([np.repeat(a[None], len(G), 0), np.repeat(np.linspace(.10, -.10, len(G))[:, None], n + 1, 1)], -1) + FIELD['plain']
    b.grid(G, U, 'honey', b.group())
    y = top + .135 * h
    if lid is None:
        P = _round([(w * .905, top + .035 * h), (w * .84, top + .022 * h), (w * .4, top + .020 * h)], n, at, turn=turn)
        U = P[..., [0, 2]] - at[[0, 2]]
        b.grid(P, _field('full', U), 'honey', b.group())
        _cap(b, P[-1], at + UP * (top + .02 * h), 'honey', FIELD['full'])
    elif lid == 'cloth' and PLAIN[0]:                          # the same cloth, its hem in soft waves, the string only a waist
        t = ('linen', 'indigo', 'wool', 'sack')[int(q.integers(4))]
        tie, hang, g = top + .045 * h, .125 * h, q.uniform(0, TAU)
        P = _round([(w * 1.38, tie - hang), (w * 1.06, tie), (w * 1.14, top + .11 * h), (w * .92, y + .024 * h)], 8, at, lambda A, H: 1 + .07 * (H < tie - .5 * hang) * np.sin(4 * A + .4))
        _rows(b, P, t)
        _cap(b, P[-1], at + UP * (y + .031 * h), t)
        _cap(b, P[0], at + UP * tie, t, down=True)
    elif lid == 'cloth':
        t = ('linen', 'indigo', 'wool', 'sack')[int(q.integers(4))]
        folds = 9 + int(q.integers(4))
        g = q.uniform(0, TAU)
        tie = top + .045 * h
        m = 3 * folds
        s1 = lambda A, H: 1 + np.interp(H, [tie - .16 * h, tie - .02 * h, tie, tie + .05 * h, y], [.13, .07, .015, .02, .0]) * (np.sin(folds * A + g) + .4 * np.sin(2 * A + g))
        hang = q.uniform(.10, .15) * h
        P = _round([(w * 1.33, tie - hang), (w * 1.36, tie - hang + .001), (w * 1.26, tie - hang * .5), (w * 1.045, tie - .012 * h), (w * 1.02, tie), (w * 1.05, tie + .014 * h), (w * 1.135, top + .10 * h), (w * 1.10, y + .012 * h), (w * .96, y + .024 * h), (w * .5, y + .030 * h)], m, at, s1)
        P[:4, :, 1] += (.022 * h * np.sin(np.linspace(0, TAU, m + 1) * 4 + g))[None] * np.array([1, 1, .5, .1])[:, None]      # its hem is a square's
        P[:, -1] = P[:, 0]
        _rows(b, P, t)
        _cap(b, P[-1], at + UP * (y + .031 * h), t)
        I = P[:3][::-1]                                        # and from below
        _rows(b, I - 0, t, flip=False)
        c = np.linspace(0, TAU, 17)[:-1]
        for dy in (-.0022, .0022):
            b.ring(np.stack([np.cos(c) * w * 1.055, 0 * c + tie + dy, -np.sin(c) * w * 1.055], 1) + at, .0022, 5, 'rope')
        o = v3(math.cos(g), 0, -math.sin(g))                     # a bow
        s_ = np.cross(UP, o)
        c0 = at + o * w * 1.09 + UP * tie
        for sg in (-1, 1):
            b.tube(b.bend([c0, c0 + s_ * sg * .012 + UP * .008 + o * .003, c0 + s_ * sg * .022 + UP * .001 + o * .004, c0 + s_ * sg * .012 - UP * .005 + o * .005, c0 + o * .002], 2), .0016, 5, 'rope')
            b.tube(b.bend([c0, c0 + s_ * sg * .006 - UP * .012 + o * .006, c0 + s_ * sg * .010 - UP * .026 + o * .006], 2), .0015, 5, 'rope')
    elif lid == 'cork':
        P = _round([(w * .93, y - .03 * h), (w * .97, y + .05 * h), (w * .99, y + .085 * h), (w * .93, y + .10 * h), (w * .5, y + .104 * h)][::3 if PLAIN[0] else 1], n, at, lambda A, H: 1 + .012 * np.sin(5 * A + seed), lean=(.02, .01))
        _rows(b, P, 'end')
        _cap(b, P[-1], P[-1][:-1].mean(0), 'end')
    else:
        P = _round([(w * 1.02, y), (w * 1.20, y + .002), (w * 1.24, y + .025 * h), (w * 1.20, y + .055 * h), (w * .9, y + .066 * h), (w * .30, y + .072 * h), (w * .20, y + .085 * h), (w * .22, y + .10 * h), (w * .30, y + .125 * h), (w * .27, y + .15 * h), (w * .12, y + .16 * h)] if not PLAIN[0] else [(w * 1.12, y), (w * 1.24, y + .03 * h), (w * .30, y + .075 * h), (w * .30, y + .13 * h), (w * .12, y + .16 * h)], n, at)
        _rows(b, P, 'warm')
        _cap(b, P[0], at + UP * y, 'warm', down=True)
        _cap(b, P[-1], P[-1][:-1].mean(0), 'warm')


def dipper(b, a, z, seed=0, size=1., wet=True, tile='warm'):
    """a: the end of its head, z: the end of its handle"""
    a, z = np.asarray(a, float), np.asarray(z, float)
    y = unit(z - a)
    x = unit(np.cross(y, [0, 0, 1] if abs(y[2]) < .8 else [1, 0, 0]))
    M = np.stack([x, y, np.cross(x, y)])
    k, L = size, float(np.linalg.norm(z - a))
    f = [(.004, 0), (.010, .002)]
    for i, w in enumerate((.0135, .0155, .016, .0150, .0125)):
        y0 = .0035 + i * .0072
        f += [(w * .96, y0), (w, y0 + .0018), (w * .96, y0 + .0040), (.0085, y0 + .0046), (.0085, y0 + .0068)]
    f += [(.009, .040), (.0058, .046), (.0046, .060)]
    f = np.array(f) * k
    f = np.concatenate([f, [(.0043 * k, L * .7), (.0052 * k, L - .012), (.0062 * k, L - .006), (.0045 * k, L - .001)]])
    if PLAIN[0]:
        f = np.array([(.006, 0), (.0155, .004), (.0155, .030), (.0055, .046), (.0045, L / k * .7), (.0055, L / k - .008), (.0045, L / k - .001)]) * k
    P = _round(f, few(16, 6), (0, 0, 0)) @ M + a
    _rows(b, P, tile)
    _cap(b, P[-1], P[-1][:-1].mean(0), tile)
    _cap(b, P[0], P[0][:-1].mean(0), tile, down=True)
    if wet and not PLAIN[0]:                                   # honey between its rings
        P = _round(np.array([(.006, -.003), (.0125, .003), (.0148, .012), (.0150, .024), (.0128, .034), (.0088, .039)]) * k, 16, (0, 0, 0), lambda A, H: 1 + .06 * np.sin(3 * A + H * 200)) @ M + a
        b.grid(P, _field('full', (P[..., [0, 1]] - a[[0, 1]])), 'honey', b.group())


def pot(b, at, r=.075, h=.13, seed=0, lid=True, dip=True, tile='clay', n=22):
    """turned in rings like a hive. Without its lid one sees the honey, and what has run over the rim"""
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    n = few(n, 8)
    rings = 2 if PLAIN[0] else 6
    f = [(r * .74, 0), (r * .78, .003)]
    wide = lambda t: r * (.80 + .20 * math.sin(math.pi * min(1, .12 + t * .80)) ** .8)
    for i in range(rings):
        t0, t1 = (i + .08) / rings, (i + .92) / rings
        for t, o in ((t0, 0), ((t0 + t1) / 2, 0)) if PLAIN[0] else ((t0, -.0025), (t0 * .72 + t1 * .28, .0018), (t0 * .28 + t1 * .72, .0018), (t1, -.0025)):
            f.append((wide(t) + o * r / .07, .004 + (h * .86 - .004) * t))
    w = wide(1.)
    f += [(w * .92, h * .875), (w * .96, h * .90), (w * .95, h * .915), (w * .84, h * .912), (w * .82, h * .84), (w * .84, h * .76)]
    if PLAIN[0]:
        f = f[1:-6] + ([(w * .97, h * .91), (w * .82, h * .905), (w * .84, h * .76)] if not lid else [(w * .97, h * .91), (w * .82, h * .905)])
    P = _round(f, n, at)
    _rows(b, P, tile)
    _cap(b, P[0], at, tile, down=True)
    P = _round([(w * .845, h * .80), (w * .75, h * .788), (w * .3, h * .786)], n, at)
    b.grid(P, _field('full', P[..., [0, 2]] - at[[0, 2]]), 'honey', b.group())
    _cap(b, P[-1], at + UP * h * .785, 'honey', FIELD['full'])
    a = q.uniform(0, TAU)
    o, s = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a))
    if lid:
        lid_ = [(w * .80, h * .90), (w * 1.0, h * .918), (w * 1.04, h * .935), (w * 1.0, h * .955), (w * .80, h * 1.02), (w * .52, h * 1.075), (w * .20, h * 1.10), (w * .11, h * 1.115), (w * .115, h * 1.135), (w * .19, h * 1.165), (w * .18, h * 1.20), (w * .08, h * 1.215)]
        if PLAIN[0]:
            lid_ = [lid_[2], lid_[4], lid_[6], lid_[9], lid_[11]]
        P = _round(lid_, n, at, turn=.1)
        _rows(b, P, tile)
        _cap(b, P[0], at + UP * h * .90, tile, down=True)
        _cap(b, P[-1], P[-1][:-1].mean(0), tile)
    elif dip:
        dipper(b, at + o * -w * .42 + UP * h * .70, at + o * (w * 1.05) + UP * (h * .925 + .105), seed)
    if not lid and not PLAIN[0]:                               # it has run over
        for i in range(2 + int(q.integers(2))):
            c = a + .9 + i * 1.5 + q.normal() * .3
            e = v3(math.cos(c), 0, math.sin(c))
            l = h * q.uniform(.25, .55)
            ys = np.array([h * .905, h * .922, h * .90, h * .84, h * .90 - l * .55, h * .90 - l, h * .90 - l - .004])
            rr = np.array([w * .84, w * .92, w * .985] + [np.interp(y / h, [z[1] / h for z in f[2:2 + 4 * rings]], [z[0] for z in f[2:2 + 4 * rings]]) + .0012 for y in ys[3:]])
            path = np.array([at + e * x + UP * y for x, y in zip(rr, ys)])
            T = b.tube(path, np.array([.0045, .0055, .0050, .0036, .0034, .0052, .0022]), 8, 'honey', caps=False)
            b.u[-1] = _field('full', (b.u[-1] - b.u[-1].reshape(-1, 2).mean(0)) * .5)
            _ = T


HEX = np.array([(math.cos(math.pi / 6 + k * math.pi / 3), math.sin(math.pi / 6 + k * math.pi / 3)) for k in range(7)])


def comb(b, m, wide=.14, high=.10, seed=0, both=False, cell=.0125, thick=.022, full=.45, lids=.30, torn=.35):
    """honeycomb with real cells, face up. full, lids: how many hold honey, and how many are shut. torn: how ragged its outline is. both: the other side has cells too"""
    q = np.random.default_rng(seed)
    s = Bag(int(q.integers(1e6)))
    if PLAIN[0]:                                               # one waxy slab with a ragged outline; its cells are in the picture
        t, m_ = thick / 2, 12
        a = np.linspace(0, TAU, m_ + 1)[:-1]
        e = 1 - torn * (.25 + .5 * np.array([NO(np.array([[math.cos(x) + seed, math.sin(x), 0]]), .55)[0] for x in a]))
        k = e / np.maximum(np.abs(np.cos(a)) ** 4 + np.abs(np.sin(a)) ** 4, 1e-6) ** .25
        o = np.stack([np.cos(a) * k * wide / 2, np.sin(a) * k * high / 2], 1)
        n1 = (np.arange(m_) + 1) % m_
        S = lambda y: np.stack([o[:, 0], 0 * a + y, o[:, 1]], 1)
        T, B = S(t), S(-t)
        z = np.zeros((m_, 3))
        w = _field('honey', o)
        s.tris(np.stack([z + UP * t, T[n1], T], 1), np.stack([np.repeat(_field('honey', o[:1] * 0), m_, 0), w[n1], w], 1), 'comb', s.group())
        s.quads(np.stack([B[n1], B, T, T[n1]], 1), np.stack([_field('clean', o)[n1], _field('clean', o), _field('clean', o * .9)[:], _field('clean', o * .9)[n1]], 1), 'comb', 0)
        if both:
            s.tris(np.stack([z - UP * t, B, B[n1]], 1), np.stack([np.repeat(_field('honey', o[:1] * 0), m_, 0), w, w[n1]], 1), 'comb', s.group())
        b.take(s, m)
        return {}
    R = cell / math.sqrt(3)                                     # middle to corner; the cells stand on their points
    nx, nz = int(wide / cell) + 2, int(high / (R * 1.5)) + 2
    cells = {}
    for j in range(-nz // 2, nz // 2 + 1):
        for i in range(-nx // 2, nx // 2 + 1):
            x, z = (i + .5 * (j % 2)) * cell, j * R * 1.5
            a = math.atan2(z / high, x / wide)
            edge = 1 - torn * (.25 + .5 * NO(np.array([[math.cos(a) + seed, math.sin(a), 0]]), .55)[0])
            if max(abs(x) / (wide / 2), abs(z) / (high / 2)) ** 1. < edge and (abs(x) / (wide / 2)) ** 3 + (abs(z) / (high / 2)) ** 3 < 1.15 * edge ** 2:
                cells[i, j] = (x, z)
    t = thick / 2
    near = lambda i, j: [(i + 1, j), (i + (j % 2), j + 1), (i - 1 + (j % 2), j + 1), (i - 1, j), (i - 1 + (j % 2), j - 1), (i + (j % 2), j - 1)]
    bend = lambda x, z: .010 * NO(np.stack([x / 1., 0 * x + seed, z / 1.], -1), .09)
    P3 = lambda xz, y: np.stack([xz[..., 0], y + bend(xz[..., 0], xz[..., 1]), xz[..., 1]], -1)
    k = np.arange(6)
    for side in ((1, -1) if both else (1,)):
        for (i, j), (x, z) in cells.items():
            c = np.array([x, z])
            o = c + HEX * R
            w = c + HEX * R * .80
            v = NO(np.array([[x * 1., z * 1. + 3 * side, seed * 1.7]]), .05)[0] * .8 + q.normal() * .22
            shut = v > .55 - lids
            wet = not shut and v > .30 - full - lids + .1
            H = side * t * (1 + .06 * q.normal())
            top = np.repeat(np.array([side * t]), 7)
            fl = side < 0
            uv = lambda p: p - c
            g = s.group()
            if shut:                                           # a thin lid, a little domed
                mid = P3(c[None], np.array([H + side * .0016]))[0]
                A, B = P3(o, top - side * .0008), P3(c + HEX * R * .62, top + side * .0010)
                f = lambda x_: _field('lid', x_ * 1. + (c * 3))
                s.quads(np.stack([A[k + 1], A[k], B[k], B[k + 1]], 1), np.stack([f(o[k + 1] - c), f(o[k] - c), f((HEX * R * .62)[k]), f((HEX * R * .62)[k + 1])], 1), 'comb', g, flip=fl)
                s.tris((lambda T: T if not fl else T[:, ::-1])(np.stack([np.repeat(mid[None], 6, 0), B[k + 1], B[k]], 1)), np.stack([np.repeat(f(0 * c)[None], 6, 0), f((HEX * R * .62)[k + 1]), f((HEX * R * .62)[k])], 1), 'comb', g)
                continue
            deep = t * (.22 if wet else .86) * q.uniform(.85, 1.1)
            A, B, D = P3(o, top), P3(w, top), P3(c + HEX * R * .76, top - side * deep)
            f = lambda n_, x_: _field(n_, x_ + c * 3)
            s.quads(np.stack([A[k + 1], A[k], B[k], B[k + 1]], 1), np.stack([f('clean', (o - c)[k + 1]), f('clean', (o - c)[k]), f('clean', (w - c)[k]), f('clean', (w - c)[k + 1])], 1), 'comb', 0, flip=fl)
            nm = 'clean' if wet else 'old'
            s.quads(np.stack([B[k + 1], B[k], D[k], D[k + 1]], 1), np.stack([f(nm, (w - c)[k + 1]), f(nm, (w - c)[k]), f(nm, (w - c)[k] * .4), f(nm, (w - c)[k + 1] * .4)], 1), 'comb', 0, flip=fl)
            i6 = np.array([(0, 2, 1), (0, 3, 2), (0, 4, 3), (0, 5, 4)])
            e = (HEX * R * .76)[i6]
            T = D[i6]
            s.tris(T if not fl else T[:, ::-1], f('honey' if wet else 'old', e if not fl else e[:, ::-1]), 'comb', 0)
    # its cut edge, and what it lies on
    low = -t
    for (i, j), (x, z) in cells.items():
        c = np.array([x, z])
        o = c + HEX * R
        for e, nb in enumerate(near(i, j)):
            if nb in cells:
                continue
            # the side towards that neighbour lies between two corners
            d = np.array([math.cos(e * math.pi / 3), math.sin(e * math.pi / 3)])
            kk = [q_ for q_ in range(6) if (HEX[q_] + HEX[q_ + 1]) @ d > 1.7][0]
            a_, b_ = o[kk], o[kk + 1]
            q4 = np.stack([P3(b_[None], np.array([low]))[0], P3(a_[None], np.array([low]))[0], P3(a_[None], np.array([t]))[0], P3(b_[None], np.array([t]))[0]])
            nm = 'clean' if NO(np.array([[x, z, 5.]]), .04)[0] > -.25 else 'honey'
            u4 = _field(nm, np.array([[0, thick], [.007, thick], [.007, 0], [0, 0]]) + c * 3)
            s.quads(q4[None], u4[None], 'comb', 0)
        if not both:
            lo = P3(o, np.repeat(low, 7))
            i6 = np.array([(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 5)])
            s.tris(lo[i6], _field('clean', (o - c)[i6] + c * 3), 'comb', 0)
    b.take(s, m)
    return cells


def dish(b, at, r=.10, seed=0, tile='clay', n=24):
    """a shallow bowl, honey in it, a piece of comb in the honey"""
    at = np.asarray(at, float)
    q = np.random.default_rng(seed)
    n = few(n, 9)
    P = _round([(r * .50, 0), (r * .54, .004), (r * .52, .006), (r * .74, .014), (r * .93, .028), (r, .041), (r * 1.005, .0445), (r * .975, .0455), (r * .95, .042), (r * .88, .030), (r * .80, .0225)] if not PLAIN[0] else [(r * .52, 0), (r * .74, .014), (r, .044), (r * .95, .044), (r * .80, .0225)], n, at)
    _rows(b, P, tile)
    _cap(b, P[0], at, tile, down=True)
    P = _round([(r * .84, .0245), (r * .74, .0222), (r * .3, .0220)], n, at)
    b.grid(P, _field('full', P[..., [0, 2]] - at[[0, 2]]), 'honey', b.group())
    _cap(b, P[-1], at + UP * .022, 'honey', FIELD['full'])
    comb(b, place(at + v3(.004, .031, -.004), q.uniform(0, TAU), .07, .05), r * 1.18, r * .92, seed, full=.55)


# ------------------------------------------------------------ wax
def cake(b, at, r=.08, h=.05, seed=0, cut=0., n=24, tile='wax'):
    """poured into a bowl and turned out: round below... now above. cut: how much of it somebody has cut away, 0 to .5"""
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    turn = q.uniform(0, TAU)
    n = few(n, 9)
    f = np.array([(.985, 0), (1., .06), (.985, .22), (.93, .50), (.84, .74), (.74, .90), (.66, .965), (.60, .985), (.55, .955), (.30, .945), (.0005, .95)]) * [r, h]
    if PLAIN[0]:
        f = f[[0, 3, 5, 7, 8, 10]]
    arc = TAU * (1 - cut)
    m = max(6 if PLAIN[0] else 8, int(round(n * (1 - cut))))
    a = np.linspace(0, arc, m + 1) + turn
    s = 1 + .012 * np.sin(2 * a + seed) + .008 * np.sin(5 * a)
    if not cut:
        s[-1] = s[0]
    P = np.array([np.stack([np.cos(a) * w * s, 0 * a + y + .0012 * np.sin(3 * a + seed) * (y > h * .8) * (w > r * .1), -np.sin(a) * w * s], -1) for w, y in f]) + at
    if not cut:
        P[:, -1] = P[:, 0]
    _rows(b, P, tile)
    if cut:                                                    # two clean faces, a knife has been here
        for k, fl in ((0, True), (m, False)):
            e = P[:, k]
            mid = at + UP * h * .4
            T = np.stack([np.repeat(mid[None], len(e) - 1, 0), e[:-1], e[1:]], 1)
            T = np.concatenate([T, [[mid, e[-1], at], [mid, at, e[0]]]])
            u = np.stack([np.linalg.norm((T - at)[..., [0, 2]], axis=-1), -T[..., 1] + at[1]], -1) + .3 + k * .01
            b.tris(T if fl else T[:, ::-1], u if fl else u[:, ::-1], tile)


def bar(b, at, half=(.085, .022, .045), turn=0., seed=0, tile='wax'):
    """out of a wooden mould: rounded edges, slightly narrower above, sunk in the middle where it cooled last"""
    q = np.random.default_rng(seed)
    x, y, z = half
    s = Bag(seed + 5)
    a = np.linspace(0, TAU, 25)
    e = lambda w, o: np.stack([np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .28 * (x - o) * w, -np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .28 * (z - o) * w], 1)
    P = []
    for w, o, h in ((1., .002, 0), (1., 0, .003), (.985, 0, y), (.965, 0, 2 * y - .006), (.955, .003, 2 * y - .0015), (.95, .008, 2 * y), (.90, .012, 2 * y - .0015), (.55, .01, 2 * y - .0045)):
        c = e(w, o)
        P.append(np.stack([c[:, 0], 0 * a + h, c[:, 1]], 1))
    P = np.array(P)
    P[:, -1] = P[:, 0]
    _rows(s, P, tile)
    _cap(s, P[-1], v3(0, 2 * y - .005, 0), tile)
    b.take(s, place(at, turn + q.normal() * .02))


# ------------------------------------------------------------ hives of straw
def skep(b, at, r=.20, h=.28, seed=0, turn=0., door=True, made=1., n=26, rope=.034, lean=(0., 0.), tile='straw', sewn='bark'):
    """one long rope of straw wound up and sewn with split bramble. turn: where its door looks, 0 is +z. made: how much of it is done; under 1 one looks in from above"""
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    if PLAIN[0]:
        n, rope = few(n, 10), rope * 1.9
        # the middle of each turn of rope lies on a bell
    t = np.linspace(0, 1, 400)
    bell = np.stack([np.where(t < .5, 1 - .045 * (1 - t / .5) ** 2, np.sqrt(np.clip(1 - (np.maximum(t - .5, 0) / .5) ** 2.3, 0, 1))) * (r - rope / 2), t * (h - rope * .8)], 1)
    way = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(bell, axis=0), axis=1))])
    many = max(4, int(round(way[-1] / (rope * .84))))
    k = many if made >= 1 else max(2, int(round(many * made)))
    at_ = lambda x: np.array([np.interp(x * way[-1], way, bell[:, i]) for i in (0, 1)])
    a = np.linspace(0, TAU, n + 1) + turn - math.pi / 2 + math.pi / n * (0 if n % 2 else 0)
    face = math.pi * 1.5 + turn                                 # in this frame -sin(a) is z: the door looks to +z when a = 3/2 pi
    hole = [i for i in range(n) if door and abs(((a[i] + a[i + 1]) / 2 - face + math.pi) % TAU - math.pi) < .050 / r + .01]
    R2 = rope * .5
    inner = []
    turns = []
    for i in range(k):
        c = at_(i / many + .5 / many * .6)
        d = at_(min(1, (i + 1) / many)) - at_(max(0, (i - .4) / many))
        d = d / max(np.linalg.norm(d), 1e-6)
        out = np.array([d[1], -d[0]])                            # away from the middle
        turns.append((c, d, out))
    for i, (c, d, out) in enumerate(turns):
        w = 1 + .05 * q.normal()
        f = [c + out * R2 * w * math.cos(x) * 1.0 + d * R2 * math.sin(x) * 1.10 + (UP[1] * np.array([0, R2])) for x in ((-1.25, 0, 1.25) if PLAIN[0] else (-1.25, -.62, 0, .62, 1.25))]
        shape = lambda A, H: 1 + .010 * np.sin(3 * A + i * 2.1 + seed) + .006 * np.sin(9 * A + i)
        P = _round(f, n, at, shape, lean, turn=a[0])
        rad = max(c[0], .02)
        run = np.round(TAU * rad * 2) / 2 * np.linspace(0, 1, n + 1)
        m_ = len(f)
        U = np.stack([np.repeat(np.linspace(0, .055 if m_ > 3 else .11, m_)[:, None], n + 1, 1) + .37 * i, np.repeat(run[None], m_, 0) + q.random()], -1)
        g = b.group()
        cut = hole if i in (0, 1) else []
        for x0, x1 in _spans(n, cut):
            b.grid(P[:, x0:x1 + 1], U[:, x0:x1 + 1], tile, g)
        if made < 1 or cut:
            f = [c - out * R2 * .8 * math.cos(x) + d * R2 * math.sin(x) * 1.10 + np.array([0, R2]) for x in ((-1.25, 0, 1.25) if PLAIN[0] else (-1.25, -.4, .4, 1.25))]
            I = _round(f, n, at, shape, lean, turn=a[0])
            inner.append(I)
            for x0, x1 in _spans(n, cut):
                b.grid(I[:, x0:x1 + 1], U[:len(I), x0:x1 + 1], tile, g, flip=True)
            if made < 1 and i == k - 1:                          # over the edge from outside to inside
                top = np.stack([P[-1], (P[-1] + I[-1]) / 2 + UP * R2 * .22, I[-1]])
                b.grid(top, np.stack([U[0], U[len(U) // 2], U[-1]]), tile, g)
        # stitches: they go over one turn and into the one below
        s = 0 if PLAIN[0] else max(5, int(TAU * c[0] / .062))
        for j in range(s):
            w_ = (j + .5 * (i % 2) + q.uniform(-.12, .12)) / s * TAU + a[0]
            if cut and abs((w_ - face + math.pi) % TAU - math.pi) < .062 / r + .03:
                continue
            slant = .012 / max(c[0], .03)
            path = []
            for x, e in ((-1.35, 0), (-.5, .33), (.5, .67), (1.35, 1.)):
                z = c + out * (R2 * math.cos(x) + .0016) + d * R2 * math.sin(x) * 1.10 + np.array([0, R2])
                A = w_ + slant * (e - .5)
                m = z[0] * (1 + .010 * math.sin(3 * A + i * 2.1 + seed) + .006 * math.sin(9 * A + i))
                path.append((math.cos(A) * m + z[1] * lean[0], z[1], -math.sin(A) * m + z[1] * lean[1]))
            path = np.array(path) + at
            side = v3(-math.sin(w_), 0, -math.cos(w_)) * .0036
            G = np.stack([path - side, path + side], 1)
            b.grid(G, np.stack(np.meshgrid([0, .008], np.linspace(0, .05, 4)), -1) + q.random(2), sewn, b.group())
    if made >= 1:                                              # the rope's beginning: a small knob, and a loop to lift it by
        c = turns[-1][0]
        top = at + v3(lean[0] * h, 0, lean[1] * h)
        y = c[1] + R2 * 1.3
        P = _round([(c[0] + R2 * .3, y - R2 * .6), (c[0] * .8, y + R2 * .35), (c[0] * .35 + .006, y + R2 * .62), (.003, y + R2 * .66)], n, top)
        U = P[..., [0, 2]] * 1.
        b.grid(P, U, tile, b.group())
        l = [top + v3(-.030, y + R2 * .2, .0), top + v3(-.026, y + .030, .004), top + v3(0, y + .044, .006), top + v3(.026, y + .030, .004), top + v3(.030, y + R2 * .2, .0)]
        b.tube(b.bend(l, 1 if PLAIN[0] else 4), .0085, few(9, 5), tile)
        for e in () if PLAIN[0] else (-1, 1):
            b.ring(np.stack([np.cos(np.linspace(0, TAU, 11)[:-1]) * .0105 + e * .0285, 0 * np.linspace(0, TAU, 11)[:-1] + y + .013, np.sin(np.linspace(0, TAU, 11)[:-1]) * .0105 + .002], 1) + top, .0022, 6, sewn)
    else:                                                      # the end of the rope: it runs out over the last turn and hangs ready
        c, d, out = turns[-1]
        e = np.linspace(0, 1.15, 10)
        A = a[0] + .8 + e
        y = c[1] + R2 * (1.4 + 1.6 * np.clip(e / .5, 0, 1))
        rr = c[0] * np.ones(10)
        path = np.stack([np.cos(A) * rr, y, -np.sin(A) * rr], 1) + at
        tail = np.array([path[-1] + unit(path[-1] - path[-2]) * x + UP * z for x, z in ((.05, -.004), (.10, -.03), (.135, -.07))])
        b.tube(np.concatenate([path, tail]), np.concatenate([np.full(10, R2 * .98) * np.clip(.35 + e * 2.2, 0, 1), [R2 * .95, R2 * .8, R2 * .62]]), few(12, 6), tile, wob=.03)
        for z in range(0 if PLAIN[0] else 7):                                     # loose straws at its end
            v = unit(tail[-1] - tail[-2]) + q.normal(size=3) * .22
            b.tube([tail[-1] - v * .01, tail[-1] + v * q.uniform(.03, .06)], [.0022, .0012], 5, tile)
        ground = turns[0][0]
        P = _round([(ground[0] + .004, .004), (.002, .004)], n, at)
        b.grid(P, P[..., [0, 2]] * 1., tile, 0)
    if door:                                                   # round the door a thin rope, so its edges are whole; behind it dark
        o = v3(math.sin(turn), 0, math.cos(turn))
        s_ = v3(math.cos(turn), 0, -math.sin(turn))
        half = len(hole) * math.pi / n * (turns[0][0][0] + R2)
        hi = turns[1][0][1] + R2 * 2.05 if k > 1 else rope * 1.9
        far = turns[0][0][0] + R2 * .75
        arch = [(-half * 1.03, .004), (-half * 1.05, hi * .45), (-half * .82, hi * .86), (-half * .38, hi * 1.02), (0, hi * 1.05), (half * .38, hi * 1.02), (half * .82, hi * .86), (half * 1.05, hi * .45), (half * 1.03, .004)]
        push = lambda x: math.sqrt(max(far ** 2 - x ** 2, 0))
        way_ = np.array([at + s_ * x + o * (push(x) + .002) + UP * y for x, y in arch])
        b.tube(b.bend(way_, 1 if PLAIN[0] else 3), R2 * (.35 if PLAIN[0] else .52), few(9, 5), tile)
        q5 = np.array([at + s_ * x * 1.02 + o * (push(x) - rope * 1.15) + UP * y for x, y in arch])
        _cap(b, np.concatenate([q5, q5[:1]]), q5[[1, 7]].mean(0), 'coal', down=False)
        dark = Bag(1)
        _cap(dark, np.concatenate([q5, q5[:1]]), q5[[1, 7]].mean(0), 'coal', down=True)
        b.take(dark)


def _spans(n, cut):
    """the stretches of 0..n that are not cut out"""
    out, x = [], 0
    for c in sorted(cut) + [n]:
        if c > x:
            out.append((x, c))
        x = c + 1
    return out


# ------------------------------------------------------------ light
def glow(p, t, l, marks=None, s=None):
    """light goes into wax and honey and comes out on the other side: evens out what each lump gets, and lights the top of a candle that burns. Changes l (n,3,3) in place"""
    ids = [NAMES.index(x) for x in ('honey', 'comb', 'wax') if x in NAMES]
    k = np.isin(t[:, 0], ids)
    if not k.any():
        return l
    m = p[k].mean(1)
    key = np.floor(m / .11).astype(int)
    _, of = np.unique(key, axis=0, return_inverse=True)
    of = of.reshape(-1)
    n = np.bincount(of)
    q = l[k].mean(1)
    mean = np.stack([np.bincount(of, q[:, i]) / n for i in range(3)], 1)[of]
    wax = (t[k, 0] == ids[-1])[:, None, None]
    far = np.where(wax, .22, .55)
    l[k] = l[k] * (1 - far) + mean[:, None] * far * 1.05
    for name, (at, _) in (marks or {}).items():
        if name.startswith('flame_'):
            d = np.linalg.norm((p[k] - at) * [1, 1, 1], axis=2)
            l[k, :, 0] += np.where(wax[..., 0], .55, .25) * np.exp(-d / .020)
    return l


# ------------------------------------------------------------ to look at them: python household/look_in_game.py wax
def show():
    """name -> (what puts it before the eye, how far away one looks from, how high over the table one looks at)"""
    def f(fn):
        b = Bag(3)
        fn(b)
        return b
    return {
        'burning': f(lambda b: (lit(b, (-.16, 0, .02), 'pan', 0, .4, .35), lit(b, (.0, 0, -.03), 'turned', 1, 0, .45), lit(b, (.15, 0, .03), 'iron', 2, 0, .7))),
        'sticks': f(lambda b: (lit(b, (-.17, 0, .02), 'pan', 4, 2.6, .8, burns=False), lit(b, (-.02, 0, .0), 'cup', 5, 0, 1., burns=False), lit(b, (.12, 0, .04), 'stone', 6, 0, .95), lit(b, (.18, .16, -.14), 'wall', 7, 0, .5))),
        'candles': f(lambda b: (taper(b, (-.19, 0, 0), .22, 1), candle(b, (-.12, 0, .02), .024, .15, 2, .3), candle(b, (-.02, 0, 0), .032, .10, 3, .6), candle(b, (.09, 0, .02), .030, .030, 4, 1.), bunch(b, place((.08, 0, -.12), .5), 7, .22, 5), dipped(b, (.22, .24, 0), .18, 6))),
        'glasses': f(lambda b: (glass(b, (-.17, 0, 0), .055, .14, 1, .1, 'cloth'), glass(b, (-.04, 0, .03), .046, .11, 2, .5, 'cork'), glass(b, (.08, 0, -.01), .056, .15, 5, .9, 'wood'), glass(b, (.19, 0, .05), .045, .09, 4, .2, None))),
        'pots': f(lambda b: (pot(b, (-.12, 0, 0), .075, .13, 1), pot(b, (.08, 0, .02), .07, .12, 2, lid=False), dipper(b, (.16, .016, .10), (.02, .006, .16), 3))),
        'comb': f(lambda b: (dish(b, (-.12, 0, 0), .11, 1), comb(b, place((.12, .013, .02), .4), .16, .12, 5))),
        'wax': f(lambda b: (cake(b, (-.14, 0, 0), .085, .055, 1), cake(b, (-.135, .053, .0), .072, .048, 2), cake(b, (.05, 0, .02), .08, .05, 3, .22), bar(b, (.19, 0, -.02), turn=.4, seed=4), bar(b, (.185, .043, -.025), turn=.55, seed=5))),
        'skep': f(lambda b: skep(b, (0, 0, 0), .20, .30, 1, .35)),
        'skep_making': f(lambda b: skep(b, (0, 0, 0), .20, .30, 2, 0, False, .55)),
    }

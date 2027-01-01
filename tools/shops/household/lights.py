"""Everything that gives light in the village's rooms, made by the bridge keeper: lanterns, oil lamps, wicks, chains and hooks.

    from household import lights
    lights.hang(b, (x, y, z), 'horn', size=1., seed=3, lit=.8)       (x, y, z): the hook it hangs from. drop: how much chain or cord lies between
    lights.stand(b, (x, y, z), 'clay', size=1., seed=4, lit=0)       (x, y, z): what it stands on
    lights.oil(b, (x, y, z), turn, size, lit)                        a saucer of clay with a wick in its spout
    lights.bracket(b, (x, y, z), turn, out)                          an arm of iron on a wall; returns the hook at its end
    lights.beam_hook(b, (x, y, z))                                   a hook driven into a beam from below; returns where to hang something
    lights.chain(b, a, c)    lights.cord(b, a, c)    lights.flame(b, at, size)

KINDS: 'horn'   a round of bent horn between two pans of metal, under a hood of straw. The keeper's own
       'cage'   six-sided, iron, open glass, a candle in it, a flared roof with a chimney
       'clay'   a pot with windows cut into it before it was fired
       'copper' beaten thin, a long onion full of drops, throws spots of light
       'brim'   an oil burner in a bent-wire basket below a broad hat of tin
       'box'    to carry: four posts of wood, panes of horn, a little roof
lit: 0 or how strong its light is (as in light.Lamp, .3 a small one, 1 a big one). bare=True: without its roof, for a workbench. metal: tile for its metal.
Every one is closed on all sides, below too: most are seen from there.

Light: whoever burns stands in b.lamps, and in b.burn with what it takes to paint the glow. A bake calls  lights.glow(b, p, t, l)  after light.shine: flames
and lit horn get their light from within, brightest before the flame. Without that call lit horn is evenly bright (make.py does that), which is right too, only plainer."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from hand import TAU, UP, Bag, place, unit, v3
from light import Lamp
from tiles import NAMES

KINDS = ('horn', 'cage', 'clay', 'copper', 'brim', 'box')
LIT, COLD = 'horn', 'flour'                                    # horn with a flame behind it, and without
cs = lambda a, r=1., y=0.: v3(math.cos(a) * r, y, -math.sin(a) * r)


# ------------------------------------------------------------ small parts
def _faces(b, q, u, tile, to, smooth=0):
    """quads that look towards `to` (n, 3), whichever way round they were given"""
    q, u, to = np.asarray(q, float), np.asarray(u, float), np.broadcast_to(np.asarray(to, float), (len(q), 3))
    n = np.cross(q[:, 2] - q[:, 0], q[:, 3] - q[:, 1])
    w = np.sum(n * to, 1) < 0
    q[w], u[w] = q[w][:, ::-1], u[w][:, ::-1]
    b.quads(q, u, tile, smooth)


WHOLE = 2.                                                     # metres a photo tile is wide (tiles.py)


def round_(b, prof, n, at, tile, wob=.004, turn=0., smooth=True, axis=None, shape=None):
    """like Bag.lathe, but one skin from the first ring to the last, and the picture lies on it a whole number of times: there is no seam to see, and a baked room needs half as many
    corners. Never run it to the far side and back again: a photo that is the same left and right makes faces out of spots. Only what is thinner than a thumb does that"""
    n += n % 2
    prof = np.asarray(prof, float)
    an = np.linspace(0, TAU, n + 1) + turn
    f = 1 + (b.r.random(n + 1) - .5) * 2 * wob
    f[-1] = f[0]
    A, R = np.meshgrid(an, prof[:, 0])
    H = np.repeat(prof[:, 1:], n + 1, 1)
    W = R * f[None] * (1 if shape is None else shape(A, H))
    P = np.stack([np.cos(A) * W, H, -np.sin(A) * W], -1)
    if axis is not None:
        y = unit(axis)
        x = unit(np.cross(y, [0, 0, 1] if abs(y[2]) < .8 else [1, 0, 0]))
        P = P @ np.stack([x, y, np.cross(x, y)])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    w = prof[:, 0].max()
    much = WHOLE / (w * TAU) if .03 < w < WHOLE / TAU else 1.
    a = (an - turn) * w * much if much > 1 else np.minimum(an - turn, TAU - (an - turn)) * w * .9
    b.grid(P + np.asarray(at, float), np.stack(np.meshgrid(a, -L * much), -1) + b.r.random(2), tile, b.group() if smooth else 0)


_lathe = round_


def flame(b, at, s=1., wick=True):
    """at: where the wick ends"""
    at = np.asarray(at, float)
    if wick:
        b.tube([at - UP * .010 * s, at + UP * .004 * s, at + v3(.002, .010, 0) * s], .0018 * s, 5, 'coal')
    lean = (b.r.uniform(-.10, .10), b.r.uniform(-.10, .10))
    b.lathe([(.001, 0), (.0055 * s, .004 * s), (.0082 * s, .013 * s), (.0070 * s, .024 * s), (.0035 * s, .037 * s), (.001, .050 * s)], 10, at + UP * .002 * s, LIT, .02, 0, lean=lean)


def candle(b, at, r=.016, h=.09, lit=True):
    """half burned, its rim run down on one side"""
    at = np.asarray(at, float)
    t = b.r.random() * TAU
    _lathe(b, [(r * 1.25, 0), (r * 1.05, .006), (r, h * .5), (r * .98, h), (r * .72, h + .002), (r * .5, h - .005), (.001, h - .006)], 14, at, 'flour', .02, t)
    for k in range(3):
        o = cs(t + k * 1.9, r * .98)
        l = h * b.r.uniform(.25, .7)
        b.tube([at + o + UP * h, at + o * 1.06 + UP * (h - l * .6), at + o * 1.08 + UP * (h - l)], [.0022, .003, .0042], 6, 'flour')
    if lit:
        flame(b, at + UP * h, 1.)
    else:
        b.tube([at + UP * (h - .006), at + UP * (h + .008), at + v3(.003, h + .012, 0)], .0018, 5, 'coal')
    return at + UP * (h + .020)


def link(b, at, along, side, long, r):
    """one link of a chain: an oval of wire"""
    along, side = unit(along), unit(side)
    t = np.linspace(0, TAU, 11)[:-1]
    b.ring([at + along * math.sin(a) * long * .5 + side * math.cos(a) * long * .30 for a in t], r, 5, 'iron')


def chain(b, a, c, long=.034, r=.0028, tile=None):
    """hangs straight from a to c, each link through the next"""
    a, c = np.asarray(a, float), np.asarray(c, float)
    L = np.linalg.norm(c - a)
    n = max(1, round((L - .2 * long) / (long * .78)))
    d = unit(c - a)
    s = unit(np.cross(d, [0, 0, 1] if abs(d[2]) < .8 else [1, 0, 0]))
    w = np.cross(d, s)
    b.tube([a, c], r * .5, 3, 'iron', caps=False)                # a wire within, nobody sees it: from afar, where the links are left out, it is the chain
    for k in range(n):
        link(b, a + (c - a) * (k + .5) / n, d, s if k % 2 else w, L / n * 1.28, r)


def cord(b, a, c, r=.0045):
    """twisted, with a knot below"""
    a, c = np.asarray(a, float), np.asarray(c, float)
    b.tube([a, a + (c - a) * .5 + v3(.002, 0, .001), c], r, 6, 'rope', caps=False)
    q = c + unit(a - c) * .022
    b.lathe([(.001, -.010), (r * 1.9, -.006), (r * 2.2, .0), (r * 1.8, .006), (.001, .010)], 8, q, 'rope', .06)


def beam_hook(b, at, s=1.):
    """at: the underside of the beam. Returns the bend something hangs in"""
    at = np.asarray(at, float)
    _lathe(b, [(.001, -.004), (.013 * s, -.004), (.015 * s, 0)], 12, at, 'iron')
    t = np.linspace(math.pi * .5, -math.pi * .95, 9)
    c = at - UP * .040 * s
    b.tube([at + UP * .01, at - UP * .012 * s] + [c + v3(math.cos(a) * .016 * s, math.sin(a) * .016 * s, 0) + (v3(0, .004, 0) if k == 0 else 0) for k, a in enumerate(t)], np.array([.0044] * 9 + [.0036, .0022]) * s, 7, 'iron')
    return c - UP * .012 * s


def bracket(b, at, turn=0., out=.30, s=1.):
    """an arm forged in one piece: a plate on the wall, a bar that comes out of it, a scroll below that carries it, a turned-up end. turn: which way it points (0: +z)"""
    q = Bag(7)
    q.box((0, -.05 * s, .005), (.017 * s, .105 * s, .005), 'iron', 0, .003)
    for y in (.035, -.135):
        q.lathe([(.001, .006), (.005, .005), (.007, 0)][::-1], 9, (0, y * s, .010), 'iron', axis=(0, 0, 1))
    q.tube(q.bend([(0, 0, .004), (0, .004, out * .5), (0, .002, out * .92), (0, .012, out), (0, .034, out + .010), (0, .040, out - .004)], 3), .0065 * s, 8, 'iron')
    t = np.linspace(0, 1, 15)
    q.tube([(0, -.120 * s + .115 * s * x ** .8, .008 + out * .62 * x ** 1.7) for x in t[:-2]] + [(0, -.012 * s, out * .56), (0, -.005, out * .62)], .0050 * s, 7, 'iron')
    a = np.linspace(-.3, TAU * 1.15, 16)
    q.tube([(0, -.050 * s + math.sin(x) * .020 * s * (1 - x / 11), .034 * s + math.cos(x) * .020 * s * (1 - x / 11)) for x in a], np.linspace(.0044, .0026, 16) * s, 6, 'iron')
    m = place(at, turn)
    b.take(q, m)
    return (m @ np.array([0, .004, out * .93, 1]))[:3]


def _ring(b, at, r=.018, wire=.0032, turn=0.):
    d = v3(math.cos(turn), 0, math.sin(turn))
    b.ring([np.asarray(at) + d * math.cos(a) * r + UP * math.sin(a) * r for a in np.linspace(0, TAU, 15)[:-1]], wire, 6, 'iron')


def _rivet(b, at, out, r=.0042, tile='iron'):
    b.lathe([(r, -.001), (r * .9, .0014), (.001, .0024)], 8, at, tile, 0, axis=out)


# ------------------------------------------------------------ walls with holes
def pierced(b, r, bands, m, tile, thick=.006, inner=None, turn=0., fine=16):
    """a round wall with openings. r(y): its outer radius. bands: from below to above (y0, y1, hole or None, shift), hole(t in 0..TAU) -> (x, y) from -1 to 1 within its field, m of them all round.
    shift: how many fields the row is turned. Outside, inside and the edge of every hole. fine: corners of a hole, 8, 12 or 16"""
    inner = inner or tile
    P = lambda a, y, d=0.: np.stack([np.cos(a) * (r(y) - d), y, -np.sin(a) * (r(y) - d)], -1)
    half = math.pi / m
    k, e_ = np.arange(fine + 1) % fine, fine // 4                                      # round the edge of a field, from its lower right corner on
    side, f = k // e_, (k % e_) / e_ * 2 - 1
    X = np.select([side == 0, side == 1, side == 2], [f, 1 + 0 * f, -f], -1 + 0 * f)
    Y = np.select([side == 0, side == 1, side == 2], [-1 + 0 * f, f, 1 + 0 * f], -f)
    t = np.arctan2(Y, X)
    g, h = b.group(), b.group()
    R0 = max(float(r(e)) for q in bands for e in q[:2])
    much = WHOLE / (R0 * TAU)                                   # the photo once round it, see round_
    round_u = lambda A: (A - turn) / TAU * WHOLE
    for y0, y1, hole, shift in bands:
        if hole is None:
            n = 4 * m
            a = np.linspace(0, TAU, n + 1) + turn + shift * 2 * half
            A, H = np.meshgrid(a, [y0, y1])
        for j in range(m if hole else 1):
            for d, gr, s, ti in ((0., g, 1, tile), (thick, h, -1, inner)):
                if hole is None:
                    Q = P(A, H, d)
                    U = np.stack([round_u(A), -H * much], -1)
                else:
                    c = turn + (2 * j + 1 + 2 * shift) * half
                    hx, hy = hole(t)
                    A = np.stack([c + X * half, c + hx * half])
                    H = np.stack([(y0 + y1) / 2 + Y * (y1 - y0) / 2, (y0 + y1) / 2 + hy * (y1 - y0) / 2])
                    Q = P(A, H, d)
                    U = np.stack([round_u(A), -H * much], -1)
                q = np.stack([Q[:-1, :-1], Q[:-1, 1:], Q[1:, 1:], Q[1:, :-1]], 2).reshape(-1, 4, 3)
                u = np.stack([U[:-1, :-1], U[:-1, 1:], U[1:, 1:], U[1:, :-1]], 2).reshape(-1, 4, 2)
                _faces(b, q, u, ti, q.mean(1) * [s, 0, s], gr)
                if hole and d:                                  # the edge one cuts through
                    O = P(A[1], H[1], 0.)
                    I = Q[1]
                    e = np.stack([O[:-1], O[1:], I[1:], I[:-1]], 1)
                    mid = P(np.array(c), np.array((y0 + y1) / 2 + float(np.mean(hy[:-1])) * (y1 - y0) / 2))
                    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(O, axis=0), axis=1))])
                    _faces(b, e, np.stack([np.stack([L[:-1], 0 * L[1:]], -1), np.stack([L[1:], 0 * L[1:]], -1), np.stack([L[1:], 0 * L[1:] + thick], -1), np.stack([L[:-1], 0 * L[1:] + thick], -1)], 1), tile, mid - e.mean(1))


def _drop(w, h):
    """an opening like a drop: round below, pointed above"""
    def f(t):
        s = np.sin(t)
        return np.cos(t) * w * np.where(s > 0, (1 - np.abs(s) ** 1.5 * .55), 1), np.where(s > 0, s * h, s * h * .62) - .12
    return f


def _arch(w, h):
    """a window: flat below, round above"""
    def f(t):
        c, s = np.cos(t), np.sin(t)
        k = np.where(s < 0, 1 / np.maximum(np.maximum(np.abs(c), np.abs(s)), 1e-6), 1)
        return c * k * w, np.where(s < 0, s * k * h * .8, s * h)
    return f


# ------------------------------------------------------------ roofs
def straw_hood(b, at, r, h, seed=0, flop=.35, n=26):
    """a hood of straw: laid on in two rows, cut below, bound twice, its tip fallen over. at: the middle of its brim"""
    q = np.random.default_rng(seed + 900)
    at = np.asarray(at, float)
    n += n % 2
    f = q.uniform(0, TAU)
    ph = q.uniform(0, TAU, 3)
    lump = lambda a, k: 1 + .020 * np.sin(7 * a + ph[0]) + .014 * np.sin(12 * a + ph[1]) + k * q.uniform(-.018, .018, len(a))
    an = np.linspace(0, TAU, n + 1)
    fall = lambda y: flop * h * max(0., y - .72) ** 1.3 * 3.2

    def skin(rows, group, inside=False):
        P = []
        for x, y, rag in rows:
            w = lump(an, rag)
            w[-1] = w[0]
            c = at + cs(f, fall(y)) + UP * h * (y - max(0., y - .80) * .75)
            P.append(c + np.stack([np.cos(an) * r * x * w, -(w - 1) * h * .5 * (rag > 0), -np.sin(an) * r * x * w], 1))
        P = np.array(P)
        L = np.array([-y * h * 1.35 for _, y, _ in rows])
        a = np.minimum(an, TAU - an) * r * .9
        b.grid(P, np.stack(np.meshgrid(a, L), -1) + q.random(2), 'straw', group, flip=inside)
        return P
    g = b.group()
    skin([(.90, .045, 0), (1.0, -.030, 1), (1.02, .000, 1), (.86, .20, 0), (.68, .42, 0)], g)                    # the lower row, thick at the cut
    skin([(.66, .43, 0), (.74, .345, 1), (.755, .375, 1), (.56, .56, 0), (.34, .78, 0), (.17, .96, 0), (.10, 1.12, 0), (.07, 1.24, 0), (.012, 1.30, 0)], b.group())   # the upper one, over it
    skin([(.90, .045, 0), (.55, .34, 0), (.20, .60, 0), (.01, .70, 0)], b.group(), True)                          # and what one sees from below
    for y, x in ((.80, .325), (1.0, .155)):
        c = at + cs(f, fall(y)) + UP * h * (y - max(0., y - .80) * .75)
        b.ring([c + cs(a, r * x * 1.03) for a in np.linspace(0, TAU, 15)[:-1]], .0042, 5, 'rope')
    return at + cs(f, fall(.86)) * .6 + UP * h * .92


# ------------------------------------------------------------ the lanterns. Each stands on y = 0; returns flame, its ring's height, and what of it glows: (radius, height) of the flame's room
def _horn(b, lit, q, metal, bare):
    w, h = q.uniform(.070, .080), q.uniform(.150, .185)
    y0 = .038
    _lathe(b, [(.001, .010), (w * .70, .010), (w * .78, 0), (w * .90, .001), (w * .93, .010), (w * 1.12, .018), (w * 1.18, .026), (w * 1.18, .034), (w * 1.10, .038), (w * .9, y0), (.001, y0)], 22, (0, 0, 0), metal)
    prof = [(w * (.93 + .11 * math.sin(math.pi * (.12 + .80 * x))), y0 + h * x) for x in np.linspace(0, 1, 7)]
    t = q.uniform(0, TAU)
    _lathe(b, prof, 24, (0, 0, 0), LIT if lit else COLD, .002, t)
    if bare:
        _lathe(b, [(prof[-1][0], y0 + h), (prof[-1][0] - .004, y0 + h), (prof[0][0] - .004, y0 + .002)], 24, (0, 0, 0), LIT if lit else COLD, .002, t)
    top = y0 + h
    _lathe(b, [(w * .92, top - .008), (w * 1.09, top - .008), (w * 1.11, top), (w * 1.09, top + .009), (w * .82, top + .010)], 22, (0, 0, 0), metal)
    for k in range(3):                                          # three ribs that follow it, each with a rivet at both ends
        a = t + TAU * k / 3 + .3
        b.tube([cs(a, r + .0045, y) for r, y in prof], .0042, 6, metal, caps=False)
        for y in (.030, top + .001):
            _rivet(b, cs(a, w * (1.18 if y < .1 else 1.11), y), cs(a), .0048, metal)
        a += .62                                                # where one sheet of horn lies over the next: a seam, laced
        b.tube([cs(a, r + .0012, y) for r, y in prof], .0020, 5, 'leather', caps=False)
    candle(b, (0, y0, 0), .015, .055, bool(lit)) if bare else None
    f = v3(0, y0 + h * .42, 0)
    if bare:
        return f, top, w, None
    e = straw_hood(b, v3(0, top + .012, 0), w * 1.95, .155, int(q.integers(1e6)))
    b.tube([v3(0, top + .04, 0), e + UP * .004], .0036, 6, 'iron')
    _ring(b, e + UP * .020, .017, .0032, q.uniform(0, 3))
    return f, e[1] + .034, w, e + UP * .034


def _cage(b, lit, q, metal, bare):
    n, w, h, y0 = 6, .078, q.uniform(.17, .20), .030
    hexa = lambda prof, tile=metal, wob=0.: b.lathe(prof, n, (0, 0, 0), tile, wob, 0., smooth=False)
    hexa([(.001, .012), (w * .55, .012), (w * .62, 0), (w * .80, 0), (w * .86, .012), (w * 1.16, .016), (w * 1.20, .022), (w * 1.20, .034), (w * 1.12, .034), (w * 1.10, .027), (.001, .027)])
    W = w * 1.03
    for k in range(n):                                          # a rib in every corner: an angle of iron
        a = TAU * k / n
        d = cs(a)
        b.plank(d * W + UP * .024, d * W * .97 + UP * (y0 + h), .0095, .0070, d, metal, bev=.002, wob=.01)
        m = cs(a + math.pi / n)
        for y, x in ((.028, 1.0), (y0 + h - .004, .97)):        # and the edge the glass sits in, above and below
            p, c = cs(a, W * x, y + .006), cs(a + TAU / n, W * x, y + .006)
            b.tube([p, c], .0034, 6, metal, caps=False)
        _rivet(b, d * w * 1.20 * .995 + UP * .028, d, .0040, metal)
    _lathe(b, [(.001, .0), (.030, .0), (.034, .010), (.031, .010), (.027, .003), (.020, .003), (.021, .018), (.0165, .018)], 14, (0, .027, 0), 'copper')      # the cup the candle stands in
    f = candle(b, (0, .031, 0), .0155, h * q.uniform(.30, .48), bool(lit))
    # its door: a latch on one rib, two hinges on the next
    a = TAU / n * int(q.integers(n))
    d = cs(a)
    b.box(d * W * 1.06 + UP * (y0 + h * .48), (.006, .009, .004), metal, a, .002)
    b.tube([d * W * 1.10 + UP * (y0 + h * .48), d * W * 1.10 + UP * (y0 + h * .48) + cs(a + 1.57, .020)], [.0036, .0028], 6, 'copper')
    for y in (.22, .78):
        e = cs(a + TAU / n) * W * 1.05
        b.tube([e + UP * (y0 + h * y - .010), e + UP * (y0 + h * y + .010)], .0046, 7, metal)
    top = y0 + h
    if bare:
        return f, top, w, None
    # roof: flared, folded at the corners, a chimney with a cap of its own
    hexa([(w * .90, top - .002), (w * 1.02, top - .002), (w * 1.36, top - .012), (w * 1.38, top - .006), (w * 1.06, top + .018), (w * .72, top + .046), (w * .44, top + .072), (w * .36, top + .076)])
    hexa([(w * .34, top + .070), (.001, top + .064)][::-1] if 0 else [(.001, top + .030), (w * .6, top + .020), (w * .90, top - .002)][::-1])
    for k in range(n):
        a = TAU * k / n
        b.tube([cs(a, w * 1.375, top - .008), cs(a, w * 1.06, top + .019), cs(a, w * .72, top + .047), cs(a, w * .42, top + .074)], .0030, 5, metal)
        b.lathe([(.001, -.005), (.0045, -.002), (.0045, .002), (.001, .005)], 8, cs(a, w * 1.39, top - .010), metal, 0)
    _lathe(b, [(w * .36, top + .072), (w * .34, top + .096), (w * .31, top + .096), (w * .31, top + .074)], 16, (0, 0, 0), metal)
    for k in range(4):
        b.tube([cs(TAU * k / 4 + .4, w * .325, top + .094), cs(TAU * k / 4 + .4, w * .325, top + .108)], .0026, 5, metal, caps=False)
    _lathe(b, [(.001, top + .104), (w * .40, top + .104), (w * .50, top + .101), (w * .51, top + .105), (w * .30, top + .121), (.010, top + .130), (.008, top + .136), (.001, top + .138)], 18, (0, 0, 0), metal)
    _ring(b, (0, top + .152, 0), .0165, .0034, q.uniform(0, 3))
    return f, top + .166, w, None


def _clay(b, lit, q, metal, bare):
    w, h, m = q.uniform(.090, .102), q.uniform(.20, .23), 11     # eleven slender openings side by side and nothing over them: two holes and one below look back at you like a face
    ys = np.array([0, .10, .26, .46, .64, .80, .92, 1.]) * h
    rs = np.array([.62, .80, .97, 1.0, .90, .70, .50, .42]) * w
    from scipy.interpolate import PchipInterpolator
    R = PchipInterpolator(ys, rs)
    r = lambda y: R(np.clip(y, 0, h))
    tile = ('clay', 'copper', 'glaze')[int(q.integers(3))] if metal == 'iron' else metal
    # a foot, its floor
    _lathe(b, [(.001, .008), (w * .48, .008), (w * .52, 0), (w * .62, 0), (w * .66, .010), (float(r(.006)), .012)], 20, (0, 0, 0), tile)
    b.lathe([(w * .78, .020), (.001, .018)], 20, (0, 0, 0), tile, 0, 0)
    y = [.010, h * .14, h * .22, h * .66, h * .72, h * .88, h]
    pierced(b, r, [(y[0], y[1], None, 0), (y[1], y[2], None, 0), (y[2], y[3], _arch(.66, .86), 0), (y[3], y[4], None, 0), (y[4], y[5], None, 0), (y[5], y[6], None, 0)], m, tile, .0075, tile, q.uniform(0, 6), 12)
    _lathe(b, [(w * .355, h - .012), (w * .345, h), (w * .40, h + .007), (w * .47, h + .003), (w * .46, h - .006), (w * .42, h - .010)][::-1], 20, (0, 0, 0), tile)       # a lip
    for y in (h * .185, h * .69):                               # two lines pressed in with a cord
        b.ring([cs(a, float(r(y)) + .0005, y) for a in np.linspace(0, TAU, 25)[:-1]], .0030, 5, tile)
    # inside a small saucer of oil with a wick
    _lathe(b, [(.001, .0), (.024, .0), (.036, .012), (.033, .013), (.022, .005), (.001, .005)], 16, (0, .020, 0), 'clay')
    b.lathe([(.029, .0095), (.001, .0095)], 14, (0, .020, 0), 'mud', 0, 0)
    f = v3(0, .058, 0)
    b.tube([(.018, .026, 0), (.008, .031, .002), (0, .044, 0)], .0026, 6, 'linen')
    if lit:
        flame(b, f - UP * .014, 1.15, False)
    top = h
    if bare:
        return f, top, w, None
    # three cords through its neck, knotted together above
    e = v3(0, h + .15, 0)
    for k in range(3):
        a = TAU * k / 3 + .5
        p = cs(a, w * .44, h - .004)
        b.tube([cs(a, w * .36, h - .016), cs(a, w * .47, h + .010), p * .8 + UP * (h * .2 + .045), e], .0036, 6, 'rope', caps=False)
        b.lathe([(.001, -.007), (.0075, -.003), (.0075, .003), (.001, .007)], 8, cs(a, w * .47, h + .006), 'rope', .05)
    b.lathe([(.001, -.014), (.008, -.009), (.010, 0), (.007, .009), (.001, .014)], 9, e, 'rope', .06)
    _ring(b, e + UP * .022, .013, .0036, q.uniform(0, 3))
    return f, e[1] + .034, w, None


def _copper(b, lit, q, metal, bare):
    w, h, m = q.uniform(.078, .088), q.uniform(.27, .31), 11
    from scipy.interpolate import PchipInterpolator
    R = PchipInterpolator(np.array([0, .06, .18, .34, .52, .70, .84, .94, 1.]) * h, np.array([.30, .52, .84, 1.0, .93, .66, .40, .25, .20]) * w)
    r = lambda y: R(np.clip(y, 0, h))
    tile = 'copper' if metal == 'iron' else metal
    t = q.uniform(0, 6)
    leaf = _drop(.62, .86)                                      # long leaves one over the other, never one between two: that would be a face
    ys = [0, .08, .10, .53, .56, .88, 1.]
    ys = [y * h for y in ys]
    pierced(b, r, [(ys[0], ys[1], None, 0), (ys[1], ys[2], None, 0), (ys[2], ys[3], leaf, 0), (ys[3], ys[4], None, 0), (ys[4], ys[5], leaf, 0), (ys[5], ys[6], None, 0)], m, tile, .0028, tile, t, 12)
    # below a boss with a drop of its own, bands round it, above a cap like a small hood
    _lathe(b, [(.001, -.034), (.005, -.029), (.0065, -.022), (.004, -.014), (.010, -.010), (w * .30, -.004), (w * .34, .002), (w * .31, .008)], 18, (0, 0, 0), tile)
    b.lathe([(w * .50, .012), (.001, .008)], 18, (0, 0, 0), tile, 0, 0)
    for y in (.09, .545, .895):
        b.ring([cs(a, float(r(y * h)) + .0008, y * h) for a in np.linspace(0, TAU, 29)[:-1]], .0030, 5, tile)
    f = v3(0, h * .36, 0)
    _lathe(b, [(.001, 0), (.014, .001), (.022, .012), (.020, .026), (.009, .032), (.008, .042), (.001, .042)], 14, (0, f[1] - .066, 0), 'iron')
    for k in range(3):
        b.tube([cs(k * TAU / 3, .019, f[1] - .050), cs(k * TAU / 3, float(r(f[1] - .055)) - .001, f[1] - .055)], .0024, 5, 'iron', caps=False)
    if lit:
        flame(b, f - UP * .020, 1.1)
    if bare:
        return f, h, w, None
    _lathe(b, [(w * .17, h - .012), (w * .34, h - .010), (w * .36, h - .003), (w * .25, h + .010), (w * .15, h + .030), (.006, h + .044), (.0065, h + .052), (.001, h + .054)], 18, (0, 0, 0), tile)
    _ring(b, (0, h + .066, 0), .015, .0032, q.uniform(0, 3))
    return f, h + .079, w, None


def _brim(b, lit, q, metal, bare):
    w, h = q.uniform(.066, .074), q.uniform(.15, .175)
    pot = 'copper'
    # the oil in a flat pot with a filler cap, a burner with a knob
    _lathe(b, [(.001, .003), (w * .80, .003), (w * .86, 0), (w * .94, .003), (w * 1.02, .016), (w * 1.0, .034), (w * .80, .046), (w * .42, .052), (w * .36, .056), (w * .36, .066), (w * .30, .070), (.010, .071)], 22, (0, 0, 0), pot)
    a0 = q.uniform(0, 6)
    c = cs(a0, w * .70, .046)
    _lathe(b, [(.009, 0), (.009, .007), (.011, .008), (.011, .013), (.001, .015)], 12, c, pot)
    b.tube([cs(a0 + 2., w * .34, .061), cs(a0 + 2., w * .72, .061)], .0024, 6, 'iron')
    b.lathe([(.001, -.003), (.0085, -.003), (.0085, .003), (.001, .003)], 11, cs(a0 + 2., w * .74, .061), 'iron', .0, axis=cs(a0 + 2.))
    b.box((0, .075, 0), (.0085, .006, .003), 'iron', a0, .001)
    f = v3(0, .098, 0)
    if lit:
        flame(b, f - UP * .017, 1.35, False)
    y0, top = .036, .046 + h
    # wires that bow out round it, held above by a hoop
    for k in range(5):
        a = TAU * k / 5 + a0 + .5
        b.tube(b.bend([cs(a, w * .99, y0 - .010), cs(a, w * 1.10, y0 + .010), cs(a, w * 1.30, y0 + h * .45), cs(a, w * .92, top), cs(a, w * .60, top + .012)], 3), .0032, 6, metal, caps=False)
        _rivet(b, cs(a, w * 1.015, .024), cs(a), .0040, metal)
    b.ring([cs(a, w * .96, top - .002) for a in np.linspace(0, TAU, 21)[:-1]], .0034, 6, metal)
    if bare:
        return f, top, w, None
    # the hat: broad, beaten, its edge rolled, a small dome with a gap under it
    n = 26
    dent = lambda A, H: 1 + .006 * np.sin(5 * A + 1) * (H < top + .03)
    _lathe(b, [(w * .50, top + .020), (w * 1.90, top - .004), (w * 1.96, top - .006), (w * 1.99, top - .001), (w * 1.95, top + .004), (w * 1.35, top + .017), (w * .74, top + .034), (w * .56, top + .044), (w * .54, top + .062), (w * .58, top + .066), (w * .50, top + .080), (w * .28, top + .092), (.006, top + .096), (.006, top + .102), (.001, top + .103)], n, (0, 0, 0), metal, .003, 0, shape=dent)
    b.lathe([(w * .50, top + .020), (.001, top + .034)], n, (0, 0, 0), metal, 0, 0, inside=False) if 0 else _lathe(b, [(.001, top + .030), (w * .50, top + .020)], n, (0, 0, 0), metal)
    _lathe(b, [(w * .562, top + .0485), (w * .558, top + .0575)], n, (0, 0, 0), 'coal')            # the smoke leaves through one gap all round: single holes under a dome are eyes in a head
    e = v3(0, top + .13, 0)                                     # its handle: a wire from one side to the other
    d = cs(a0)
    b.tube(b.bend([d * w * .60 + UP * (top + .046), d * w * .86 + UP * (top + .062), d * w * .72 + UP * (top + .120), UP * (top + .150), -d * w * .72 + UP * (top + .120), -d * w * .86 + UP * (top + .062), -d * w * .60 + UP * (top + .046)], 4), .0030, 6, 'iron')
    b.tube([UP * (top + .149) - d * .022, UP * (top + .151), UP * (top + .149) + d * .022], [.0065, .0080, .0065], 9, 'warm')
    return f, top + .158, w, None


def _box(b, lit, q, metal, bare):
    w, h, y0 = .074, q.uniform(.185, .215), .030
    wood = ('warm', 'dark', 'grey')[int(q.integers(3))]
    b.box((0, .013, 0), (w * 1.18, .013, w * 1.18), wood, 0, .006, .01), b.box((0, y0 + h + .009, 0), (w * 1.14, .010, w * 1.14), wood, 0, .005, .01)
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.lathe([(.001, -.006), (.010, -.005), (.012, 0)], 10, (sx * w * .92, .001, sz * w * .92), wood, 0)      # round feet
            b.plank((sx * w * .94, .024, sz * w * .94), (sx * w * .94, y0 + h + .002, sz * w * .94), .017, .017, (0, 0, 1), wood, bev=.003, wob=.02)
    g = b.group()
    for k in range(4):                                          # panes: horn, bent a little, in a groove
        m = place((0, 0, 0), TAU * k / 4)[:3, :3]
        s, t = np.meshgrid(np.linspace(-1, 1, 5), np.linspace(0, 1, 6))
        P = np.stack([s * w * .84, .026 + (h + .004) * t, w * .92 + .005 * (1 - s * s) * np.sin(math.pi * t)], -1) @ m.T
        U = np.stack([s * w, -h * t], -1) + k * .3
        b.grid(P, U, LIT if lit else 'sack', b.group())
        for y, e in ((.029, 1), (y0 + h - .003, -1)):
            b.tube([m @ v3(-w * .84, y, w * .965), m @ v3(w * .84, y, w * .965)], .0042, 6, wood, caps=False)
        if k == 0:                                              # one of them is the door: hinges of leather, a peg to turn
            for y in (.25, .75):
                b.box(m @ v3(-w * .90, y0 + h * y, w * 1.075), (.013, .008, .0022), 'leather', 0, .001)
                _rivet(b, m @ v3(-w * .97, y0 + h * y, w * 1.10), m @ v3(0, 0, 1), .0032), _rivet(b, m @ v3(-w * .82, y0 + h * y, w * 1.10), m @ v3(0, 0, 1), .0032)
            b.box(m @ v3(w * .90, y0 + h * .5, w * 1.09), (.004, .014, .004), 'copper', 0, .0015)
    f = v3(0, y0 + h * .40, 0)
    top = y0 + h + .019
    if bare:
        return f, top, w, None
    # a roof of tin with four folds, a gap for the smoke under its cap, a bow of wood to carry it by
    b.lathe([(w * 1.50, top - .001), (w * 1.76, top - .003), (w * 1.78, top + .001), (w * 1.20, top + .026), (w * .60, top + .052), (w * .52, top + .054)], 4, (0, 0, 0), metal, 0, math.pi / 4, smooth=False)
    b.lathe([(.001, top + .004), (w * 1.76, top - .003)], 4, (0, 0, 0), metal, 0, math.pi / 4, smooth=False)
    for k in range(4):
        a = math.pi / 4 + k * TAU / 4
        b.tube([cs(a, w * 1.78, top), cs(a, w * 1.20, top + .027), cs(a, w * .54, top + .055)], .0030, 6, metal)
    _lathe(b, [(w * .40, top + .050), (w * .40, top + .070), (w * .52, top + .070), (w * .53, top + .074), (w * .30, top + .086), (.001, top + .090)], 18, (0, 0, 0), metal)
    _lathe(b, [(w * .408, top + .0565), (w * .408, top + .0655)], 18, (0, 0, 0), 'coal')
    b.tube(b.bend([(-w * 1.16, y0 + h + .008, 0), (-w * 1.42, y0 + h + .020, 0), (-w * 1.30, top + .095, 0), (-w * .62, top + .150, 0), (0, top + .163, 0), (w * .62, top + .150, 0), (w * 1.30, top + .095, 0), (w * 1.42, y0 + h + .020, 0), (w * 1.16, y0 + h + .008, 0)], 3), .0052, 8, 'warm')
    for s in (-1, 1):
        b.lathe([(.001, -.004), (.009, -.004), (.009, .004), (.001, .006)], 10, (s * w * 1.20, y0 + h + .009, 0), 'iron', 0, axis=(s, 0, 0))
    return f, top + .168, w, None


MAKE = dict(horn=_horn, cage=_cage, clay=_clay, copper=_copper, brim=_brim, box=_box)


# ------------------------------------------------------------ what a room calls
def _put(b, kind, size, seed, lit, metal, bare, where):
    q = np.random.default_rng(seed * 7919 + 13)
    s = Bag(seed + 50)
    f, top, w, e = MAKE[kind](s, lit, q, metal or ('iron', 'iron', 'copper')[int(q.integers(3))] if kind in ('horn', 'cage') else metal or 'iron', bare)
    e = v3(0, top, 0) if e is None else e
    m = where(e * size, q)
    m[:3, :3] = m[:3, :3] * size
    b.take(s, m)
    at = (m @ np.append(f, 1))[:3]
    if lit:
        b.lamps = getattr(b, 'lamps', [])
        b.lamps.append(Lamp(at, lit, .02 * size))
        b.burn = getattr(b, 'burn', [])
        b.burn.append((at, w * 1.7 * size, kind))
    return at


def hang(b, hook, kind='horn', size=1., seed=0, lit=0., drop=.0, metal=None, by=None):
    """hook: where it hangs from. drop: so much chain ('chain') or cord ('cord') in between. Returns where its flame is"""
    hook = np.asarray(hook, float)
    if drop > .02:
        (cord if (by or ('cord' if kind in ('clay', 'horn') else 'chain')) == 'cord' else chain)(b, hook, hook - UP * drop)

    def where(e, q):
        t = place((0, 0, 0), q.uniform(0, TAU))
        return place(hook - UP * drop - (t[:3, :3] @ e), 0.) @ t
    return _put(b, kind, size, seed, lit, metal, False, where)


def stand(b, at, kind='box', size=1., seed=0, lit=0., turn=None, metal=None, bare=False):
    """at: what it stands on. bare: roof off, as on a workbench. Returns where its flame is"""
    if kind == 'copper':
        at = np.asarray(at, float) + UP * .034 * size
    return _put(b, kind, size, seed, lit, metal, bare, lambda e, q: place(at, q.uniform(0, TAU) if turn is None else turn))


def oil(b, at, turn=0., size=1., lit=0., tile='clay'):
    """a saucer of clay, pinched to a spout where the wick lies, a thumb's handle behind"""
    s = Bag(int(b.r.integers(1e6)))
    def shape(A, H):
        d = np.abs((A + math.pi) % TAU - math.pi)
        return 1 + .42 * np.exp(-(d / .34) ** 2) * np.clip(H / .02, 0, 1) - .07 * np.exp(-((d - .75) / .35) ** 2)
    _lathe(s, [(.001, .003), (.030, .003), (.033, 0), (.040, .002), (.056, .016), (.064, .031), (.061, .034), (.057, .032), (.048, .016), (.030, .008), (.001, .008)], 28, (0, 0, 0), tile, .004, 0, shape=shape)
    s.lathe([(.053, .023), (.001, .023)], 28, (0, 0, 0), 'mud', 0, 0, shape=lambda A, H: shape(A, H * 0 + .03))
    s.tube(s.bend([(-.056, .026, 0), (-.082, .034, 0), (-.090, .020, 0), (-.070, .008, 0), (-.046, .010, 0)], 4), .0062, 9, tile)
    s.tube([(.030, .024, .004), (.060, .028, .001), (.084, .034, 0), (.092, .040, 0)], [.0032, .0034, .0032, .0022], 7, 'linen')
    f = v3(.093, .052, 0)
    if lit:
        flame(s, f - UP * .013, 1., False)
    m = place(at, turn)
    m[:3, :3] = m[:3, :3] * size
    b.take(s, m)
    p = (m @ np.append(f, 1))[:3]
    if lit:
        b.lamps = getattr(b, 'lamps', [])
        b.lamps.append(Lamp(p + UP * .02, lit, .02))
        b.burn = getattr(b, 'burn', [])
        b.burn.append((p, .05 * size, 'oil'))
    return p


def glow(b, p, t, l):
    """after light.shine: l (n, 3, 3) of the same triangles gets the light that comes from within flames and lit horn"""
    on = np.flatnonzero(t[:, 0] == NAMES.index(LIT))
    if not len(on) or not getattr(b, 'burn', None):
        return l
    q = p[on]
    m = q.mean(1)
    A = np.array([x[0] for x in b.burn])
    R = np.array([x[1] for x in b.burn])
    d = np.linalg.norm(m[:, None] - A[None], axis=2)
    k = d.argmin(1)
    near = d[np.arange(len(on)), k] < R[k] * 1.6 + .06
    a = A[k]
    y = q[..., 1] - a[:, None, 1]
    side = np.hypot(q[..., 0] - a[:, None, 0], q[..., 2] - a[:, None, 2])
    fire = (side.max(1) < .018) & (np.abs(y).max(1) < .075)
    g = .014 + .100 * np.exp(-(np.abs(y + .012) / (R[k][:, None] * .30)) ** 1.5)      # brightest before the flame, brown towards the rims
    g = np.where(fire[:, None], .55, g)
    l[on[near]] = 0
    l[on[near], :, 0] = g[near]
    return l


def show(b):
    """for household/look.py: every kind from 40 cm, a cold one and a burning one"""
    from light import Door
    b.quads([[(-9, 0, -1.2), (-9, 0, 1), (9, 0, 1), (9, 0, -1.2)]], [[(0, 0), (0, 2), (18, 2), (18, 0)]], 'warm')
    b.quads([[(-9, 0, -.5), (9, 0, -.5), (9, 2, -.5), (-9, 2, -.5)]], [[(0, 2), (18, 2), (18, 0), (0, 0)]], 'plaster')
    b.doors.append(Door((0, 1.4, 2.2), (4, 0, 0), (0, .7, 0), (0, 0, -1), 2.))
    out = []
    for k, kind in enumerate(KINDS):
        x = k * .9 - 2.25
        stand(b, (x, 0, 0), kind, seed=k), hang(b, (x + .42, .72, 0), kind, seed=k + 20, lit=.12, drop=.12)
        out += [((x + .22, .36, .62), (x + .20, .30, 0), 72), ((x + .30, .22, .40), (x + .42, .42, 0), 62)]
    x = 3.6
    oil(b, (x, 0, 0), .6, 1., .1), oil(b, (x + .22, 0, .02), 2.2), stand(b, (x + .5, 0, 0), 'horn', seed=9, bare=True)
    bracket(b, (x + .25, .52, -.5), 0, .3), beam_hook(b, (x, .7, 0))
    hang(b, bracket(b, (x + .75, .62, -.5), 0, .26), 'cage', seed=33, lit=.12)
    out += [((x + .12, .26, .34), (x + .10, .03, 0), 50), ((x + .2, .5, .4), (x + .45, .32, -.3), 70), ((x + .9, .3, .3), (x + .7, .40, -.3), 60), ((-1.85, .15, .30), (-1.83, .45, 0), 60)]
    return out

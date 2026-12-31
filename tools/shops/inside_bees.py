"""The inside of the beekeeper's house: a room like the inside of a hive. Wild bees have built their combs from the top of the roof down over the middle of the
room, nobody had the heart to move them, so the beekeeper put a pot under it. Bed, hearth and bench stand round it against the wall.
Metres in the frame of the house, as in tools/art/village/house_bees.py: zero on the floor in the middle, +z out of the door, angles from +x (0) over +z (the door).
python make_bees.py builds it."""
import json
import math
import os
import sys
import types

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place'), os.path.join(HERE, '..', 'art', 'village')]
from hand import SOFT, TAU, UP, Bag, place, step, unit, v3
from light import Door, Lamp
from household import field, lights, wax
from parts import stones
if 'plan' not in sys.modules:                                 # the whole land takes long to work out, and only the measures of this house are needed
    import kit
    sys.modules['plan'] = types.SimpleNamespace(curve=kit.curve, HOUSES={'bees': json.load(open(os.path.join(HERE, '..', 'art', 'village', 'house_bees.json')))})
import house_bees as out

IN, DOOR = out.IN, out.DOOR
PLAIN = [False]                                                 # True while the room for weak phones is made: the same things in the same places, without what is finer than a finger
HONEY = ('honey', 'capped', 'empty', 'syrup', 'wax')           # pages of game/village/bees/comb.png, for the bags of `combs`


def there(a, r, y=0.):
    """stands at angle a, r from the middle, and looks into the middle: its +z points there, its +x to the right of somebody who looks at it"""
    return place((math.cos(a) * r, y, math.sin(a) * r), math.atan2(-math.cos(a), -math.sin(a)))


class Skin:
    """lets the shapes of the outside be written into a bag of the inside"""
    def __init__(self, b, tile):
        self.b, self.tile = b, tile

    def mesh(self, p, t, uv, c):
        self.b.tris(p[t], uv[t] * 2., self.tile, self.b.group())

    def tris(self, p, uv, c):
        self.b.tris(p, np.asarray(uv, float) * 2., self.tile)


def wound(path, fat, low=.0):
    """the profile of something wound of rope along a line of (r, y): one bump after the other. low: how deep the seams are, 0 to .5"""
    p = np.asarray(path, float)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    k = max(2, int(round(run[-1] / fat)))
    f = lambda x: np.stack([np.interp(x, run, p[:, i]) for i in (0, 1)], -1)
    out = []
    for i in range(k):
        for t, h in ((.02, low), (.22, .36), (.5, .5), (.78, .36)):
            x = (i + t) / k * run[-1]
            d = unit(f(min(x + .004, run[-1])) - f(max(x - .004, 0)))
            out.append(f(x) + np.array([d[1], -d[0]]) * h * run[-1] / k)
    return np.array(out + [f(run[-1])])


def coil(b, path, fat, n, at=(0, 0, 0), tile='straw', M=None, both=False, squash=(1., 1.), shape=None):
    """wound straw: its grain runs along the rope. M: 3 x 3, turns it first"""
    f = wound(path, fat)
    P = wax._round(f, n, (0, 0, 0), shape, squash=squash)
    if M is not None:
        P = P @ np.asarray(M, float).T
    P = P + np.asarray(at, float)
    a = np.linspace(0, 1, n + 1)
    U = np.stack([np.repeat((np.arange(len(f)) * fat / 4 * 1.15)[:, None], n + 1, 1), a[None] * np.round(TAU * np.maximum(f[:, :1].mean(), .04) * 2) / 2 * np.ones((len(f), 1))], -1) + b.r.random(2)
    b.grid(P, U, tile, b.group())
    if both:
        b.grid(P, U, tile, b.group(), flip=True)
    return P


def board(b, a, z, w, t, up=UP, tile='wood', seg=3, bow=0., wob=.06):
    """a hewn board whose edges are broken"""
    b.plank(a, z, w, t, up, tile, seg, min(w, t) * .22, bow, wob)


def room():
    b = Bag(21)
    r = np.random.default_rng(9)
    b.w = b.d = IN
    b.h = dict(door=(-.60, .60, 0, 2.1), hatch=(-.60, .60, 0, 2.1), high=2.7, ridge=6.4)
    b.lamps, b.doors, b.show, b.tops, b.water = [], [], [], {}, None
    walls(b)
    dome(b)
    floor(b, r)
    hearth(b, r)
    shelves(b, r)
    bed(b, r)
    bench(b, r)
    b.mark('wheel', trunk(1.55) - UP * .10)
    table(b, r)
    corner(b, r)
    b.mark('hinge', out.hinge()), b.mark('door', (0, 0, 3.95))
    return b


# ------------------------------------------------------------ what holds it all
def walls(b):
    rows = np.array([-.06, .08, .52, .98, 1.44, 1.90, 2.36, 2.72])
    out.wall(Skin(b, 'plaster'), IN, rows, .08, -1., bulge=.03, seed=5, over=.38)
    dirt = lambda p, f, t: (.85 * step(.34, .02, p[:, 1] + .10 * SOFT(p, .5) + .05 * SOFT(p, .14)), .75 * step(2.0, 3.0, p[:, 1] + .5 * SOFT(p, .7)))
    b.soil(dirt, 'mud', 'coal')                                 # trodden low, smoked high
    b.soil(lambda p, f, t: (.92 * step(-.02, .30, SOFT(p + 3, .75) + .35 * SOFT(p, .22)) * step(.50, .75, p[:, 1]) * step(2.75, 2.4, p[:, 1]), None), 'flour')      # mended with lime, a little every spring
    for a0, a1, what in out.pieces():
        if what is None:
            continue
        m0, sd, o, _ = out.panel(a0, a1, out.OUT)
        m1 = out.panel(a0, a1, IN)[0]
        deep = out.IN_FROM if what == 'door' else .10
        full = float((m0 - m1) @ o)
        q0, q1 = out.outline(what, 0.), out.outline(what, .08)
        s = m0 - o * deep
        P = np.stack([s + q0[:, :1] * sd + q0[:, 1:] * UP, m1 + q1[:, :1] * sd + q1[:, 1:] * UP], 1)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q0, axis=0), axis=1))])
        mid = (s + m1) / 2 + UP * (1.1 if what == 'door' else what[0])
        out.sheet(Skin(b, 'plaster'), P, mid - P, uv=np.stack([np.stack([run, 0 * run], 1), np.stack([run, 0 * run + full], 1)], 1) / 2.)
        # a frame of bent wood on this side too: it goes back to where the outer one ends
        wide = .08 + (out.FRAME if what == 'door' else .02)
        e = out.outline(what, .08, 13 if what == 'door' else 17)
        if what == 'door':
            e[[0, -1], 1] -= .03
        out.bow(Skin(b, 'dark' if what == 'door' else 'wood'), e, m1, -sd, -o, wide, .035, -(full - deep) if what == 'door' else -.10, seed=4, foot=0 if what == 'door' else None)
        if what == 'door':
            b.doors.append(Door(m1 + UP * 1.05 + o * .1, sd * .5, UP * 1.0, -o, 2.6))
            b.slab(np.array([(-.64, 3.60), (.64, 3.60), (.64, 4.02), (-.64, 4.02)]), -.06, .012, 'slab', bev=.012)
        else:
            y, w = what
            b.doors.append(Door(m1 + UP * y + o * .05, sd * w * .8, UP * w * .8, -o, 2.9))
            sill = m1 + UP * (y - w - .055) - o * .03
            b.plank(sill - sd * w * 1.12, sill + sd * w * 1.12, .25, .055, UP, 'wood', 3, .012, wob=.06)
            b.sills = getattr(b, 'sills', []) + [(sill + UP * .028, sd, -o, w)]
    panels(b)


def panels(b):
    """split boards stand round the foot of the wall, as high as a chair's back, and a bent rail holds them. Not behind the fire"""
    r = np.random.default_rng(23)
    a0, a1 = DOOR + .245, DOOR + TAU - .245
    fire = math.atan2(HEARTH[1], HEARTH[0]) % TAU
    free = lambda a: abs((a - fire + math.pi) % TAU - math.pi) > .36
    a = a0
    while a < a1 - .01:
        w = r.uniform(.105, .185) * (1.45 if PLAIN[0] else 1)
        d = w / (IN - .03)
        if a + d > a1:
            d = a1 - a
        m = a + d / 2
        if free(m) and d > .012:
            o, t = v3(math.cos(m), 0, math.sin(m)), v3(-math.sin(m), 0, math.cos(m))
            h, k = .93 + r.uniform(-.012, .012), IN - .035 - r.uniform(0, .010)
            p = o * k
            tile = ('wood', 'warm', 'wood', 'grey', 'wood')[int(r.integers(5))]
            b.plank(p - UP * .04 + t * r.normal() * .002, p + UP * h, w * .975, .038, -o, tile, *((1, 0) if PLAIN[0] else (2, .007)), wob=.05, nick=.05)
        a += d
    # the rail: bent of one long piece, with a round edge
    for u0, u1 in ((a0 - .005, fire + TAU * (fire < a0) - .345), (fire + TAU * (fire < a0) + .345, a1 + .005)):
        n = int((u1 - u0) * 9)
        u = np.linspace(u0, u1, n + 1)
        prof = np.array([(IN + .03, .905), (IN - .075, .905), (IN - .092, .918), (IN - .096, .936), (IN - .090, .952), (IN - .072, .962), (IN + .03, .964)])
        wob_ = .004 * np.sin(u * 7) + .003 * np.sin(u * 17)
        P = np.array([np.stack([np.cos(u) * (x + wob_), 0 * u + y, np.sin(u) * (x + wob_)], -1) for x, y in prof])
        U = np.stack([np.repeat(np.array([0, .10, .12, .14, .16, .18, .29])[:, None], n + 1, 1), np.repeat((u * IN)[None], len(prof), 0)], -1)
        b.grid(P, U, 'warm', b.group())
        for k, fl in ((0, False), (n, True)):
            q = P[:, k]
            i = np.array([(0, j, j + 1) for j in range(1, len(q) - 1)])
            b.tris(q[i[:, ::-1] if fl else i], (q @ np.array([[1, 0], [0, 1], [0, 0]]))[i[:, ::-1] if fl else i], 'end')


def trunk(x):
    """the middle of the crooked tree that lies from wall to wall, there where one hangs up what has to dry"""
    return v3(x, 2.64 + .44 * math.cos(x / 3.9 * math.pi / 2) ** 1.5 + .05 * math.sin(2.1 * x), 1.30 + .24 * math.sin(.85 * x + .4))


def dome(b):
    """the roof from inside: one rope above the other, darker the higher one looks"""
    n = 16 if PLAIN[0] else 36
    a = np.linspace(0, TAU, n + 1)
    t0 = out._t_at(IN + .30)
    k = 15
    lift = lambda t: -out.THICK * .80 - .05 * step(t0, t0 + .1, t)
    top = .965
    ts = np.linspace(t0, top, k + 1)
    for i in range(k):
        u, w = ts[i], ts[i + 1]
        rows = [out.bell(a, x + (w - u) / k * 0, lift(x) - d) for x, d in (((u, .0), (u + (w - u) * .5, .085), (w, .0)) if PLAIN[0] else ((u, .0), (u + (w - u) * .30, .075), (u + (w - u) * .72, .075), (w, .0)))]
        P = np.array(rows)
        rad = np.hypot(P[1][:, 0], P[1][:, 2]).mean()
        run = np.round(TAU * rad / 2) * 2 * a / TAU
        m_ = len(rows)
        U = np.stack([np.broadcast_to((np.array([0, .17, .34]) if m_ == 3 else np.array([0, .10, .24, .34]))[:, None] + .37 * i, (m_, n + 1)), np.broadcast_to(run[None], (m_, n + 1))], -1)
        b.grid(P, U, 'straw', b.group(), flip=False)
        if i < k - 2 and not PLAIN[0]:                         # bramble stitches
            many = max(6, int(rad * TAU / .80))
            for j in range(many):
                x = (j + .5 * (i % 2) + b.r.uniform(-.15, .15)) / many * TAU
                d = .016 / rad
                L = [[out.bell(x + s * d + .05 * f / rad, u + (w - u) * f, lift(u) - dd - .006) for s in (-1, 1)] for f, dd in ((.02, .01), (.30, .075), (.72, .075), (.98, .01))]
                b.grid(np.array(L), np.stack(np.meshgrid([0, .03], [0, .1, .2, .3]), -1), 'bark')
    m = out.bell(np.linspace(0, TAU, 9)[:-1], top, lift(top)).mean(0)
    e = out.bell(np.linspace(0, TAU, n + 1), top, lift(top))
    b.tris(np.stack([np.repeat(m[None], n, 0) - UP * .05, e[:-1], e[1:]], 1), np.stack([np.repeat(m[None, [0, 2]], n, 0), e[:-1][:, [0, 2]], e[1:][:, [0, 2]]], 1), 'coal')
    b.soil(lambda p, f, t: (None, np.where(p[:, 1] > 2.9, .70 * step(4.6, 6.6, p[:, 1] + .6 * SOFT(p, .8)) + .42 * step(1.5, .4, np.hypot(p[:, 0] - 1.65, p[:, 2] + 2.05) + .3 * SOFT(p, .4)), 0)), None, 'coal')
    # one beam, for everything that wants to hang
    x = math.sqrt((IN + .28) ** 2 - 1.3 ** 2)
    way = [trunk(q) for q in np.linspace(-x, x, 13)]
    b.tube(b.bend(way, 3), np.interp(np.linspace(0, 12, 37), np.arange(13), np.linspace(.135, .085, 13) * (1 + .10 * np.sin(np.arange(13) * 2.3))), 16, 'bark', wob=.05)
    for q, d, l in ((-1.55, v3(.42, .50, .55), .55), (1.75, v3(-.55, .62, -.30), .48)):      # stumps of its branches
        o = trunk(q)
        b.tube([o, o + d * l * .5, o + d * l + UP * .03], [.060, .046, .036], 12, 'bark', wob=.05)
    y, z = trunk(0)[1:]
    b.mark('beam', (0, y - .1, z))


class Six:
    """stands before a bag while stones are laid: no stone has more than six corners"""
    def __init__(self, b):
        self.b = b

    def slab(self, q, *a, **k):
        q = [np.asarray(x, float) for x in q]
        while len(q) > 6:                                      # the flattest corner goes
            e = [abs(np.cross(np.append(q[i] - q[i - 1], 0), np.append(q[(i + 1) % len(q)] - q[i], 0))[2]) for i in range(len(q))]
            q.pop(int(np.argmin(e)))
        self.b.slab(np.array(q), *a, **k)


def floor(b, r):
    b.lathe([(4.1, -.035), (.001, -.03)], 24, (0, 0, 0), 'mud', 0)
    stones(Six(b) if PLAIN[0] else b, -4.0, 4.0, -4.0, 4.0, .95 if PLAIN[0] else .56, 'flag', 11, .035, .0, .05, .016, rows=False, keep=lambda m: np.hypot(*m) < 3.98 and not (abs(m[0]) < .5 and m[1] > 3.7))
    b.soil(lambda p, f, t: (.8 * step(3.1, 3.7, np.hypot(p[:, 0], p[:, 2]) + .5 * SOFT(p, .6)) * (p[:, 1] < .05) * (f[:, 1] > .5), None), 'mud')
    # a rug: one braid of rags, wound up like everything else in here, before the bed
    m = v3(-1.72, 0, -.35)
    rags = ('wool', 'linen', 'indigo', 'wool', 'sack', 'linen', 'wool', 'indigo', 'linen', 'wool', 'sack', 'indigo', 'wool')
    for i in range(13):
        R = .72 - .055 * i
        n = max(8, int(R * 22)) if PLAIN[0] else max(14, int(R * 44))
        g = b.group()
        a = np.linspace(0, TAU, n + 1)
        x = np.array([.0275, .018, 0, -.018, -.0275])
        y = np.array([.004, .021, .028, .021, .004])
        if PLAIN[0]:
            x, y = x[[0, -1]] * 1.06, np.array([.012, .026])
        P = np.array([np.stack([np.cos(a) * (R + q), 0 * a + h + .0025 * np.sin(a * n / 2 * 1.0 + 2 * k), -np.sin(a) * (R + q) * .88], -1) for k, (q, h) in enumerate(zip(x, y))])
        P[:, -1] = P[:, 0]
        U = np.stack(np.meshgrid(a * R + i, np.linspace(0, .08, len(x))), -1)
        U[..., 1] += np.arange(n + 1)[None] % 2 * .012
        b.grid(P + m + UP * .002, U, rags[i], g)


# ------------------------------------------------------------ round the wall
HEARTH = 1.62, -2.02


def rock(b, at, size, seed, tile='fieldstone', turn=0., n=14):
    """a stone from the field: round, a little flat, no two alike. size: half of x, y, z"""
    a = np.linspace(0, TAU, (7 if PLAIN[0] else n) + 1) + turn
    v = np.linspace(-1, 1, 5 if PLAIN[0] else 9) * math.pi / 2
    A, V = np.meshgrid(a, v)
    D = np.stack([np.cos(A) * np.cos(V), np.sin(V), -np.sin(A) * np.cos(V)], -1)
    no = wax.NO
    k = 1 + .20 * no(D + seed * 1.37, .9) + .09 * no(D + seed * 2.11, .35)
    e = np.sign(D) * np.abs(D) ** .82
    P = e * k[..., None] * np.asarray(size, float)
    P[:, -1] = P[:, 0]
    P = P + np.asarray(at, float)
    U = np.stack([A * max(size) * 1.0, -V * max(size)], -1) + b.r.random(2) * 2
    b.grid(P, U, tile, b.group())


def log(b, a, z, r, seed, split=False, bark='bark', n=14):
    """a piece of firewood: bark round it, rings at its ends. split: only a wedge of it"""
    q = np.random.default_rng(seed)
    a, z = np.asarray(a, float), np.asarray(z, float)
    if not split:
        p = [a + (z - a) * t + q.normal(size=3) * .003 for t in (0, .33, .67, 1.)]
        b.tube(p[::3] if PLAIN[0] else p, r * np.array([1., .97, 1.02, .98])[::3 if PLAIN[0] else 1], n, bark, wob=.05)
        return
    d = unit(z - a)
    u = unit(np.cross(d, UP if abs(d[1]) < .8 else [1, 0, 0]))
    w = np.cross(u, d)
    t0 = q.uniform(0, TAU)
    an = t0 + np.linspace(-.95, .95, 8)
    ring = np.concatenate([np.stack([np.cos(an), np.sin(an)], 1) * 1.15, [[-.35 * math.cos(t0) + .04, -.35 * math.sin(t0)]]]) * r
    ring = ring - ring.mean(0)
    for i0, i1, t in ((0, 7, bark), (7, 8, 'wood'), (8, 9, 'wood')):
        R = np.concatenate([ring, ring[:1]])[i0:i1 + 1]
        P = np.array([[a + (z - a) * f + u * x + w * y for x, y in R] for f in (0, .5, 1.)])
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(R, axis=0), axis=1))])
        U = np.stack(np.meshgrid(run, np.array([0, .5, 1.]) * np.linalg.norm(z - a)), -1) + q.random(2)
        g = b.group()
        m = P.reshape(-1, 3).mean(0) - (a + z) / 2
        nrm = np.cross(P[0, -1] - P[0, 0], P[1, 0] - P[0, 0])
        b.grid(P, U, t, g, flip=nrm @ m < 0)
    k = np.array([(8, j, j + 1) for j in range(7)])
    for c, sg in ((a, -1), (z, 1)):
        T = np.array([[c + u * x + w * y for x, y in ring[i]] for i in k])
        nrm = np.cross(T[0, 1] - T[0, 0], T[0, 2] - T[0, 0]) @ d
        T, U = (T, ring[k]) if nrm * sg > 0 else (T[:, ::-1], ring[k][:, ::-1])
        b.tris(T, U + q.random(2), 'end')


def hearth(b, r):
    """a low round table of clay with a hollow for the fire, over it a hood like a bell. Wax melts in the small pan"""
    x, z = HEARTH
    f = [(.80, -.02), (.795, .06), (.755, .20), (.745, .34), (.765, .46), (.785, .515), (.79, .545), (.775, .572), (.74, .586), (.52, .590), (.475, .592), (.445, .578), (.42, .545), (.36, .515), (.001, .505)]
    wob = lambda A, H: 1 + .010 * np.sin(2 * A + 1) + .007 * np.sin(5 * A + H * 9)
    b.lathe(f, 40, (x, 0, z), 'clay', .0, .2, shape=wob)
    for k in range(11):                                         # stones from the brook in the clay round its foot
        a = TAU * k / 11 + .3 + r.uniform(-.06, .06)
        o = v3(math.cos(a), 0, math.sin(a))
        h = .13 + .10 * r.random() + .06 * (k % 2)
        w = r.uniform(.085, .125)
        rock(b, (x + o[0] * .735, h, z + o[2] * .735), (w, w * r.uniform(.62, .85), w), k + 3, ('fieldstone', 'slab', 'flag')[k % 3], a)
    b.heap((x, .50, z), .40, .40, .085, 'coal', 2, 22, 7, .034)
    for k in range(5):                                          # sticks burn from their ends
        a = k * TAU / 5 + .5 + r.uniform(-.2, .2)
        o = v3(math.cos(a), 0, math.sin(a))
        p = np.array([v3(x, .628 + .012 * k, z) + o * .43, v3(x, .612 + .010 * k, z) + o * .27, v3(x, .600 + .012 * k, z) + o * .10])
        b.tube(p, [.029, .027, .022], 12, 'bark', wob=.08)
        b.tube([p[1] * .55 + p[2] * .45, p[2] - o * .012], [.0275, .0215], 12, 'coal', wob=.10)
    way = out.at.curve(np.array([[x, 1.62, z], [x, 2.1, z], [x + .02, 3.0, z - .02], [x + .02, 4.2, z - .03], [x + .05, 6.35, z - .06]]), .40 if PLAIN[0] else .22)
    wide = lambda y: np.interp(y, [1.62, 1.74, 1.9, 2.05, 2.25, 2.5, 3.2, 4.7, 5.1, 5.4, 6.4], [.755, .755, .69, .60, .51, .44, .365, .375, .42, .535, .55])
    rad = wide(way[:, 1])
    b.tube(way, rad * (1 + .012 * np.sin(np.arange(len(way)) * 1.9)), 32, 'plaster', wob=.0, caps=False)
    n = len(b.p)                                               # its inside, black with soot
    k = 5 if PLAIN[0] else 8
    b.tube(way[:k], rad[:k] - .055, 32, 'coal', wob=.0, caps=False)
    for i in range(n, len(b.p)):
        b.p[i], b.u[i], b.b[i] = b.p[i][:, ::-1], b.u[i][:, ::-1], b.b[i][:, ::-1]
    b.lathe([(.690, 1.640), (.700, 1.612), (.730, 1.598), (.775, 1.600), (.800, 1.622), (.804, 1.655), (.788, 1.685), (.752, 1.700), (.735, 1.712)], 36, (x, 0, z), 'clay', .0, .0, shape=wob)
    b.lathe([(.735, 1.60), (.715, 1.62), (.690, 1.66)], 36, (x, 0, z), 'coal', .0, .0)
    # where it leaves through the straw: a collar of clay, pressed against the roof
    a = math.atan2(z - .06, x + .05)
    t = out._t_at(math.hypot(x + .05, z - .06))
    ring, lay = [], []
    m_ = 17 if PLAIN[0] else 33
    for q in np.linspace(0, TAU, m_):
        for R, L in ((.525, ring), (.76, lay)):
            p = v3(x + .045 + math.cos(q) * R, 0, z - .055 - math.sin(q) * R)
            ts = np.linspace(.3, 1, 200)
            s_ = out.bell(np.full(200, math.atan2(p[2], p[0])), ts, -out.THICK * .8 - .05)
            j = np.argmin(np.hypot(s_[:, 0] - p[0], s_[:, 2] - p[2]))
            L.append(v3(p[0], s_[j, 1], p[2]))
    ring, lay = np.array(ring), np.array(lay)
    P = np.array([lay + UP * .05, lay - UP * .05, lay * .45 + ring * .55 - UP * .15, ring - UP * .20, ring - UP * .17])
    k = np.array([0, .1, .25, .38, .42])
    b.grid(P, np.stack(np.meshgrid(np.linspace(0, 3, m_), -k), -1), 'clay', b.group(), flip=True)
    for a in (.35, 2.35, 4.4):                                 # three thin trees carry it, their bark peeled off
        o = v3(math.cos(a), 0, math.sin(a))
        p = [v3(x, .57, z) + o * .66, v3(x, .95, z) + o * .672 + v3(.008, 0, -.006), v3(x, 1.32, z) + o * .70 + v3(-.006, 0, .008), v3(x, 1.635, z) + o * .725]
        b.tube(b.bend(p, 3), np.interp(np.arange(10), [0, 1, 6, 9], [.052, .043, .037, .046]), 14, 'warm', wob=.03)
        b.lathe([(.075, .570), (.078, .588), (.066, .604), (.047, .612)], 14, (x + o[0] * .66, 0, z + o[2] * .66), 'clay', .03)
    b.soil(lambda p, f, t: (None, .62 * step(1.05, .45, np.hypot(p[:, 0] - x, p[:, 2] - z) + .3 * SOFT(p, .3)) * ((p[:, 1] < 1.0) | ((p[:, 1] > 1.55) & (p[:, 1] < 2.3))) * step(.45, .62, p[:, 1])), None, 'coal')
    b.soil(lambda p, f, t: (None, 1.1 * step(.30, .02, np.hypot(p[:, 0] - x, p[:, 2] - z) + .10 * SOFT(p, .05)) * (np.abs(p[:, 1] - .57) < .07) * (t == out_tile('coal'))), None, 'horn')
    b.drum((x, .30, z), .79, .30)
    b.mark('embers', (x, .57, z), 0)
    # a trivet of iron, the copper pan on it, wax in the pan
    p = v3(x - .13, .735, z + .13)
    t = np.linspace(0, TAU, 25)[:-1]
    b.ring(np.stack([np.cos(t) * .115, 0 * t - .007, np.sin(t) * .115], 1) + p, .007, 8, 'iron')
    for a in (.2, 2.3, 4.4):
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube(b.bend([p + o * .10 - UP * .008, p + o * .128 - UP * .03, p + o * .140 - UP * .10, p + o * .158 - UP * .175], 3), .007, 8, 'iron')
    b.lathe([(.105, 0), (.122, .006), (.134, .022), (.140, .07), (.142, .100), (.149, .106), (.149, .111), (.141, .112), (.136, .105), (.133, .065), (.130, .058)], 28, p, 'copper', .003)
    b.lathe([(.134, .070), (.10, .068), (.001, .068)], 28, p, 'wax', .0)
    o = unit(v3(-.75, 0, .66))
    b.tube(b.bend([p + o * .136 + UP * .092, p + o * .20 + UP * .108, p + o * .30 + UP * .128, p + o * .385 + UP * .130], 3), np.interp(np.arange(10), [0, 9], [.010, .012]), 10, 'iron')
    b.tube([p + o * .30 + UP * .128, p + o * .40 + UP * .1305, p + o * .43 + UP * .128], [.0155, .0165, .011], 12, 'warm')
    b.tube([p + v3(-.05, .06, 0), p + v3(.06, .19, .05), p + v3(.14, .30, .09)], [.011, .009, .010], 10, 'wood')
    b.mark('steam', p + UP * .12)
    # its wood: a pile of logs against the wall, laid by hand, some of them split
    M = there(5.92, 3.30)
    s = Bag(6)
    y, laid = 0., 0
    for row, n in enumerate((5, 4, 5, 4, 3)):
        for i in range(n):
            q = r.uniform(.064, .073)
            x0 = (i - (n - 1) / 2) * .150 + r.uniform(-.004, .004)
            log(s, (x0, y + q * 1.0, -.19 + r.uniform(-.03, .03)), (x0 + r.uniform(-.006, .006), y + q, .20 + r.uniform(-.05, .04)), q, laid, split=False)
            laid += 1
        y += .127
    for x0, ye, t in ((-.12, .665, .3), (.07, .662, -.4)):
        log(s, (x0 - .2 * math.sin(t), ye, -.17), (x0 + .2 * math.sin(t), ye + .01, .17), .075, laid, split=True)
        laid += 1
    b.take(s, M)
    b.stop(M[:3, 3] + UP * .36, (.40, .36, .24), math.atan2(M[0, 2], M[2, 2]))


def out_tile(n):
    from tiles import NAMES
    return NAMES.index(n)


def curved(b, a0, a1, r0, r1, y, thick, tile='wood', n=9):
    """a board that follows the wall"""
    a, c = np.linspace(a0, a1, n), np.linspace(a1, a0, n)
    q = np.concatenate([np.stack([np.cos(a) * r1, np.sin(a) * r1], 1), np.stack([np.cos(c) * r0, np.sin(c) * r0], 1)])
    k = n
    # as strips: a slab with one middle would fold over itself
    for i in range(n - 1):
        e = np.array([q[i], q[i + 1], q[2 * k - 2 - i], q[2 * k - 1 - i]])
        s = b.group()
        P = np.stack([e[:, 0], 0 * e[:, 0], e[:, 1]], 1)
        run = lambda j: np.stack([np.array([0, 0, r1 - r0, r1 - r0]) + .1, (np.array([a[i], a[i + 1], a[i + 1], a[i]]) - a0) * r1], 1)
        for yy, turn in ((y, True), (y - thick, False)):
            t = P + UP * yy
            f = np.array([t[0], t[1], t[2], t[3]])
            nrm = np.cross(f[1] - f[0], f[2] - f[0])[1]
            up = yy == y
            b.quads(f[None], run(0)[None], tile, 0, flip=(nrm < 0) == up)
        for u, v, toward in ((2, 3, -1),):                       # the front edge
            f = np.array([P[u] + UP * (y - thick), P[v] + UP * (y - thick), P[v] + UP * y, P[u] + UP * y])
            nrm = np.cross(f[1] - f[0], f[2] - f[0])
            r2, r3 = (a[i + 1] - a0) * r0 + .7, (a[i] - a0) * r0 + .7      # the grain runs through
            b.quads(f[None], np.array([[[.4, r2], [.4, r3], [.4 + thick, r3], [.4 + thick, r2]]]), tile, 0, flip=nrm @ (-f.mean(0) * [1, 0, 1]) < 0)
    for a_, s in ((a0, -1), (a1, 1)):
        e = np.array([[math.cos(a_) * x, yy, math.sin(a_) * x] for x, yy in ((r0, y - thick), (r1, y - thick), (r1, y), (r0, y))])
        nrm = np.cross(e[1] - e[0], e[2] - e[0])
        b.quads(e[None], np.array([[[0, 0], [.2, 0], [.2, .04], [0, .04]]]), 'end', 0, flip=nrm @ (np.array([-math.sin(a_), 0, math.cos(a_)]) * s) < 0)


def bracket(b, a, y, long=.30, tile='dark'):
    """a crooked branch let into the wall, it carries a shelf"""
    o = v3(math.cos(a), 0, math.sin(a))
    b.tube(b.bend([o * (IN + .06) + UP * (y - .20), o * (IN - .05) + UP * (y - .165), o * (IN - long * .62) + UP * (y - .085), o * (IN - long) + UP * (y - .012)], 3), np.interp(np.arange(10), [0, 9], [.030, .019]), 12, tile, wob=.05)


def shelves(b, r):
    """opposite the door: the honey of every summer there was, few of each. The oldest is nearly black, nobody opens it. A candle stands behind"""
    a0, a1 = 4.40, 5.02
    on = lambda a, y, d=3.54: v3(math.cos(a) * d, y, math.sin(a) * d)
    ys = (1.06, 1.46, 1.84)
    for i, y in enumerate(ys):
        s0, s1 = a0 + (.0, .05, .02)[i], a1 - (.02, .0, .07)[i]
        curved(b, s0, s1, 3.36, 3.74, y, .042, 'wood' if i % 2 else 'warm', 15)
        for a in (s0 + .09 + .03 * i, s1 - .11 + .02 * i):
            bracket(b, a, y - .042)
    G = lambda a, y, R, h, seed, age, lid, d=3.54: wax.glass(b, on(a, y, d), R, h, seed, age, lid, 20 if y < 1.7 else 14)
    # this summer's, light; the big one is open for every day
    y = ys[0]
    G(4.445, y, .062, .150, 11, .10, 'cloth'), G(4.487, y, .050, .118, 12, .15, 'cloth', 3.50), G(4.528, y, .060, .142, 14, .05, 'wood', 3.57)
    wax.pot(b, on(4.600, y, 3.52), .078, .135, 21, lid=False)
    wax.dish(b, on(4.672, y, 3.50), .098, 9, 'glaze')
    wax.pot(b, on(4.905, y, 3.54), .082, .150, 22)
    G(4.958, y, .052, .125, 15, .2, 'cork')
    # amber: the lime trees' and the heather's
    y = ys[1]
    G(4.500, y, .058, .150, 31, .42, 'cloth'), G(4.541, y, .048, .110, 33, .5, 'cork', 3.50), G(4.580, y, .060, .160, 34, .55, 'cloth', 3.57)
    G(4.80, y, .064, .125, 36, .62, 'wood'), G(4.846, y, .052, .150, 37, .45, 'cloth'), G(4.945, y, .058, .140, 39, .6, 'cloth', 3.52)
    # the old ones, high up
    y = ys[2]
    G(4.485, y, .060, .155, 41, .95, 'cloth'), G(4.530, y, .054, .125, 42, .8, 'wood', 3.52), G(4.660, y, .070, .180, 43, .98, 'cloth'), G(4.845, y, .056, .140, 45, .9, 'cork'), G(4.888, y, .062, .160, 46, .75, 'cloth', 3.56)
    tip = wax.lit(b, on(4.772, ys[0], 3.49), 'pan', 3, 1.9, .45)
    b.lamps.append(Lamp(tip + UP * .05 + v3(0, 0, .05), .085, .03))
    M = there(4.71, 3.54)
    b.stop(M[:3, 3] + UP * 1.45, (1.02, .53, .20))
    b.stop(there(4.695, 3.46)[:3, 3] + UP * .46, (.92, .46, .28))      # the big jars stand further out than the boards above them
    # below them the big ones, too heavy to lift
    wax.pot(b, on(4.50, 0, 3.40), .215, .44, 51, n=28)
    crock(b, on(4.700, 0, 3.38), .165, .40, 52, 'glaze')
    wax.pot(b, on(4.885, 0, 3.40), .20, .48, 53, n=28)


def crock(b, at, R, h, seed, tile, cloth='linen'):
    """a tall stone jar, a cloth tied over it"""
    at = np.asarray(at, float)
    n = 30
    f = [(R * .80, 0), (R * .84, .006), (R * .93, h * .12), (R, h * .38), (R * .99, h * .62), (R * .90, h * .78), (R * .76, h * .86), (R * .72, h * .89), (R * .74, h * .92), (R * .82, h * .945), (R * .83, h * .97), (R * .80, h * .985)]
    b.lathe(f, n, at, tile, .004)
    for s in (-1, 1):                                          # two ears
        p = [at + v3(s * R * .84, h * .82, 0), at + v3(s * R * 1.12, h * .83, 0), at + v3(s * R * 1.24, h * .74, 0), at + v3(s * R * 1.14, h * .62, 0), at + v3(s * R * .98, h * .58, 0)]
        b.tube(b.bend(p, 4), .017, 12, tile)
    w, g, folds = R * .80, seed * 1., 5 if PLAIN[0] else 13
    m = 15 if PLAIN[0] else folds * 3
    y = h * .985
    wave = lambda A, H: 1 + np.interp(H, [h * .80, h * .895, h * .905, h * .95, y], [.085, .02, .015, .015, .0]) * (np.sin(folds * A + g) + .4 * np.sin(3 * A + g))
    P = wax._round([(w * 1.16, h * .800), (w * 1.18, h * .802), (w * 1.10, h * .855), (w * 1.0, h * .895), (w * 1.0, h * .905), (w * 1.06, h * .945), (w * 1.07, h * .975), (w * .99, y + .006), (w * .5, y + .011)], m, at, wave)
    P[:3, :, 1] += (.012 * np.sin(np.linspace(0, TAU, m + 1) * 4 + g))[None] * np.array([1, 1, .4])[:, None]
    P[:, -1] = P[:, 0]
    wax._rows(b, P, cloth)
    wax._cap(b, P[-1], at + UP * (y + .012), cloth)
    wax._rows(b, P[:3][::-1], cloth)
    c = np.linspace(0, TAU, 25)[:-1]
    for d in () if PLAIN[0] else (-.004, .004):
        b.ring(np.stack([np.cos(c) * w * 1.03, 0 * c + h * .90 + d, -np.sin(c) * w * 1.03], 1) + at, .0044, 6, 'rope')


def bed(b, r):
    """under the left wall: a bed of round logs, a sack of straw, a quilt of six-sided patches. At its head half a hive, so that the night is quiet"""
    a = 3.40
    M = there(a, 2.98)
    s = Bag(14)
    L, W = 1.02, .47
    for x in (-L, L):                                          # posts of whole wood, their heads rounded by many hands
        for z in (-W, W):
            h = .60 if x > 0 else .56
            s.lathe([(.060, 0), (.062, .02), (.056, .20), (.058, h - .06), (.056, h - .025), (.044, h - .008), (.020, h), (.001, h + .001)], 18, (x, 0, z), 'warm', .02)
        s.tube([(x, .20, -W), (x, .20, W)], .036, 14, 'wood', wob=.03)
        board(s, (x, .36, -W + .02), (x, .36, W - .02), .040, .19, UP, 'warm', 4)
        s.tube(s.bend([(x, .49, -W), (x, .505, -W * .4), (x, .505, W * .4), (x, .49, W)], 3), .031, 14, 'wood', wob=.03)
    for z in (-W, W):
        board(s, (-L, .305, z), (L, .305, z), .050, .20, UP, 'wood', 6)
    for k in range(7):                                         # boards the sack lies on
        x = -L + .16 + k * (2 * L - .32) / 6
        board(s, (x, .335, -W + .01), (x, .335, W - .01), .13, .022, UP, 'wood', 1)
    # straw sack, bulging over the boards, a seam round it
    nx, nz = (11, 9) if PLAIN[0] else (27, 17)
    X, Z = np.meshgrid(np.linspace(-L + .045, L - .045, nx), np.linspace(-W + .030, W - .030, nz), indexing='ij')
    e = np.minimum(np.minimum(L - .045 - np.abs(X), W - .030 - np.abs(Z)) / .11, 1)
    Y = .40 + .125 * np.sqrt(np.clip(e, 0, 1)) + .016 * SOFT(np.stack([X, X * 0, Z], -1), .25) * e
    P = np.stack([X, Y, Z], -1)
    s.grid(P, np.stack([X, Z], -1), 'sack', s.group(), flip=False)
    edge = np.concatenate([P[:, 0], P[-1, 1:], P[::-1, -1][1:], P[0, ::-1][1:]])
    low = edge * [1, 0, 1] + UP * .345
    U = np.stack([np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(edge, axis=0), axis=1))])] * 2, 0)
    s.grid(np.stack([edge, low]), np.stack([U, np.repeat([[0], [.06]], len(edge), 1)], -1), 'sack', s.group(), flip=False)
    quilt(s, L, W)
    # pillow: full of chaff, a dent where the head was, a seam round it
    n, m = (11, 7) if PLAIN[0] else (25, 13)
    u, v = np.linspace(-1, 1, m), np.linspace(-1, 1, n)
    Up, V = np.meshgrid(u, v, indexing='ij')
    k = np.clip((1 - np.abs(Up) ** 3.2) * (1 - np.abs(V) ** 4), 0, 1) ** .5
    corner = 1 - .055 * np.abs(Up) ** 6 * 0 + .05 * (np.abs(Up) * np.abs(V)) ** 3
    px, pz = .735 + Up * .185 * corner, V * .335 * corner
    lay = .530 + .012 * SOFT(np.stack([px, 0 * px, pz], -1), .2)
    top = lay + .006 + .118 * k * (1 - .32 * np.exp(-((Up + .1) / .5) ** 2 - ((V - .1) / .45) ** 2)) + .006 * np.sin(V * 9 + Up * 4) * k
    T = np.stack([px, top, pz], -1)
    B = np.stack([px, lay - .002, pz], -1)
    s.grid(T, np.stack([px, pz], -1), 'linen', s.group(), flip=False)
    s.grid(B, np.stack([px, pz], -1), 'linen', s.group(), flip=True)
    rim = np.concatenate([T[:, 0], T[-1, 1:], T[::-1, -1][1:], T[0, ::-1][1:-1]])
    s.ring(rim - UP * .004, .0055, 6, 'indigo')
    # the half hive over the pillow, wound and sewn like the others
    n, k = (11, 5) if PLAIN[0] else (23, 10)
    w = np.linspace(-.16, math.pi + .16, n)
    shell = lambda f, d: np.stack([L + .14 - (.70 + d * .5) * (1 - math.sin(f)) + 0 * w, .50 + np.sin(w) * (.62 * math.cos(f) ** .75 + d), np.cos(w) * (.62 * math.cos(f) ** .75 + d) * .84], -1)
    for i in range(k):
        f0, f1 = i / k * math.pi * .495, (i + 1) / k * math.pi * .495
        for sg, g in ((1, s.group()), (-1, s.group())):
            rows = np.array([shell(f0 * (1 - t) + f1 * t, .030 * h * sg) for t, h in ((-.02, 0.), (.25, .82), (.75, .82), (1.02, 0.))])
            Q = np.stack([np.broadcast_to(np.array([0, .025, .065, .085])[:, None] + i * .3, (4, n)), np.broadcast_to(w * .6, (4, n))], -1)
            s.grid(rows, Q, 'straw', g, flip=sg > 0)
        if i < k - 2 and not PLAIN[0]:
            for j in range(9 - i // 2):                       # its stitches
                c = -.05 + (j + .5 * (i % 2) + .25) / (9 - i // 2) * (math.pi + .1)
                pts = []
                for t, h in ((-.02, .10), (.25, .85), (.5, 1.08), (.75, .85), (1.02, .10)):
                    q = shell(f0 * (1 - t) + f1 * t, .030 * h + .002)
                    cc = c + .03 * (t - .5)
                    pts.append([np.array([np.interp(cc + d, w, q[:, x]) for x in range(3)]) for d in (.008, -.008)])
                s.grid(np.array(pts), np.stack(np.meshgrid([0, .008], np.linspace(0, .06, 5)), -1), 'bark', s.group(), flip=False)
    s.tube(shell(0, .0)[::1] + [-.006, 0, 0], .034, 12, 'straw')      # its front edge is one more turn of rope
    b.take(s, M)
    t = math.atan2(M[0, 2], M[2, 2])
    b.stop(M[:3, 3] + UP * .28, (1.10, .28, .52), t)


def quilt(s, L, W):
    """six-sided patches, every one stuffed and sewn to the next. It hangs over the front edge, and its upper end is turned back: somebody has just got up"""
    q = np.random.default_rng(8)
    x0, x1, wide, hang = -L + .075, .34, 2 * W - .075, .235
    total = wide + hang

    def lie(u, v, up=0.):
        """u along the bed, v from the wall over the bed and down before it"""
        u, v = np.asarray(u, float), np.asarray(v, float)
        z0 = -W + .085
        r = .055
        flat = wide - r
        y = .541 + .014 * SOFT(np.stack([u, 0 * u, v], -1), .24) + .010 * np.sin(u * 11 + v * 5) * np.exp(-((v - .5) / .3) ** 2)
        a = np.clip((v - flat) / r, 0, math.pi / 2)
        down = np.maximum(v - flat - r * math.pi / 2, 0)
        fold = .020 * np.sin(u * 13) * np.clip(down / .12, 0, 1)
        z = z0 + np.minimum(v, flat) + np.sin(a) * r + fold + .012 * np.clip(down / .05, 0, 1)
        y = y - (1 - np.cos(a)) * r - down
        n = np.stack([0 * u, np.cos(a), np.sin(a)], -1)
        return np.stack([u, y, z], -1) + n * np.asarray(up)[..., None]
    R = .084 if PLAIN[0] else .058
    hx = np.array([(math.cos(math.pi / 6 + k * math.pi / 3), math.sin(math.pi / 6 + k * math.pi / 3)) for k in range(7)])
    dx, dy = R * math.sqrt(3), R * 1.5
    k = np.arange(6)
    for j in range(-1, int(total / dy) + 2):
        for i in range(-1, int((x1 - x0) / dx) + 2):
            c = np.array([x0 + (i + .5 * (j % 2)) * dx, j * dy])
            o = c + hx * R
            o = np.stack([np.clip(o[:, 0], x0, x1), np.clip(o[:, 1], 0, total)], 1)
            if np.ptp(o[:, 0]) < .012 or np.ptp(o[:, 1]) < .012:
                continue
            c = o[:6].mean(0)
            w = c + (o - c) * .62
            kind = ((i - (j - j % 2) // 2) - j) % 3
            t = ('linen', ('wool', 'wool', 'leather')[int(q.integers(3))], ('indigo', 'indigo', 'sack', 'glaze')[int(q.integers(4))])[kind]
            if PLAIN[0]:
                s.tris(lie(o[[0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4], 0], o[[0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4], 1], .006), o[[0, 2, 1, 0, 3, 2, 0, 4, 3, 0, 5, 4]] + c * 3, t, s.group())
                continue
            A, B, C = lie(o[:, 0], o[:, 1], 0.), lie(w[:, 0], w[:, 1], .0085), lie(c[0], c[1], .0100)
            tw = q.uniform(0, TAU)
            m = np.array([[math.cos(tw), -math.sin(tw)], [math.sin(tw), math.cos(tw)]])
            f = lambda p: (p - c) @ m + c * 3
            g = s.group()
            s.quads(np.stack([A[k + 1], A[k], B[k], B[k + 1]], 1), np.stack([f(o[k + 1]), f(o[k]), f(w[k]), f(w[k + 1])], 1), t, g)
            s.tris(np.stack([np.repeat(C[None], 6, 0), B[k + 1], B[k]], 1), np.stack([np.repeat(f(c)[None], 6, 0), f(w[k + 1]), f(w[k])], 1), t, g)
    # a hem of cloth all round, and the turned back end: it is lined with linen
    u, v = np.linspace(x0, x1, 9 if PLAIN[0] else 25), np.linspace(0, total, 13 if PLAIN[0] else 31)
    for line in (np.stack([u, 0 * u], 1), np.stack([0 * v + x0, v], 1), np.stack([u, 0 * u + total], 1)):
        s.tube(lie(line[:, 0], line[:, 1], .001), .0085, 9, 'indigo')
    f = np.array([0, .1, .2, .3, 1.]) if PLAIN[0] else np.linspace(0, 1, 9)
    V, F = np.meshgrid(v, f)
    ang = np.clip(F / .30, 0, 1) * math.pi
    back = np.clip((F - .30) / .70, 0, 1) * (.17 + .018 * np.sin(V * 6))
    U_ = x1 + np.sin(ang) * .024 - back
    H = .024 * (1 - np.cos(ang)) + .004
    s.grid(lie(U_, V, H), np.stack([V, F * .25], -1), 'linen', s.group(), flip=True)
    e = lie(U_[-1], V[-1], H[-1] - .004)
    s.tube(e, .0085, 9, 'indigo')
    for x in (0, -1):                                          # the two ends of the fold
        P = lie(U_[:, x], V[:, x], H[:, x])
        s.tube(P, .0060, 8, 'indigo')


def sheaf(b, m, h=1.15, seed=0, r=.13):
    """straw as it comes from the field, tied twice, every stalk one can see a stalk of its own"""
    q = np.random.default_rng(seed)
    s = Bag(int(q.integers(1e6)))
    wide = lambda y: np.interp(y / h, [0, .2, .42, .62, .84, 1.], [1., .86, .60, .78, 1.0, 1.16]) * r
    y = np.linspace(0, h * .97, 6 if PLAIN[0] else 12)
    no = lambda A, H: 1 + .05 * np.sin(9 * A + seed) + .04 * np.sin(17 * A + 2 * seed + H * 3)
    s.lathe([(wide(v) * .93, v) for v in y] + [(wide(h) * .5, h * .955), (.001, h * .94)], 26, (0, 0, 0), 'straw', .02, shape=no)
    n = 0 if PLAIN[0] else 60
    for k in range(n):
        a = TAU * k / n + q.normal() * .03
        c = a + q.normal() * .05
        t = np.array([0, .22, .42, .66, 1.]) * h * q.uniform(.95, 1.06)
        k_ = q.uniform(.97, 1.06)
        p = np.array([[math.cos(a + (c - a) * v / h) * wide(v) * k_, v + .002, math.sin(a + (c - a) * v / h) * wide(v) * k_] for v in t])
        field.strand(s, p, [.0052, .0052, .0050, .0045, .0032], v3(math.cos(a), .1, math.sin(a)), 'straw')
    for k in range(12 if PLAIN[0] else 40):                    # cut ends and broken ones on top
        a, d = q.uniform(0, TAU), wide(h) * math.sqrt(q.random()) * .95
        p = v3(math.cos(a) * d, h * .94, math.sin(a) * d)
        w = q.uniform(0, TAU)
        field.strand(s, [p, p + v3(math.cos(a) * .03, q.uniform(.04, .10), math.sin(a) * .03)], [.0050, .0038], v3(math.cos(w), .1, math.sin(w)), 'straw')
    for v in (.42,):
        for d in (-.008, .008):
            c = np.linspace(0, TAU, 11 if PLAIN[0] else 21)[:-1]
            s.ring(np.stack([np.cos(c) * (wide(v * h) * 1.05 + .004), 0 * c + v * h + d + .004 * np.sin(c), np.sin(c) * (wide(v * h) * 1.05 + .004)], 1), .0085, 6, 'straw')
    b.take(s, m)


def bench(b, r):
    """under the right window: where hives are wound. One is half done, its rope hangs ready"""
    a = .40
    M = there(a, 3.02)
    s = Bag(17)
    s.plank((-.94, .825, .115), (.92, .825, .125), .285, .078, UP, 'warm', 8, .014, wob=.05, nick=.12)
    s.plank((-.90, .825, -.175), (.95, .825, -.170), .285, .074, UP, 'wood', 8, .014, wob=.05, nick=.12)
    for x in (-.70, .70):
        board(s, (x, .755, -.27), (x, .755, .24), .085, .062, UP, 'dark', 3)
        for z, k in ((.165, .055), (-.205, -.035)):
            s.tube([(x, .74, z), (x * 1.05, .38, z + k * .5), (x * 1.08, 0, z + k)], [.044, .040, .036], 14, 'dark', wob=.03)
        s.tube([(x * 1.055, .205, -.23), (x * 1.055, .205, .205)], .022, 12, 'dark')
    for k in range(3):
        board(s, (-.80, .240, -.145 + .135 * k), (.80, .240, -.150 + .135 * k), .128, .026, UP, ('wood', 'grey', 'wood')[k], 4)
    wax.skep(s, (-.40, .864, -.01), .185, .27, 3, 0, False, .50, n=24, rope=.038)
    t = np.linspace(0, TAU * 3.6, 24 if PLAIN[0] else 58)                          # split bramble, wound up
    s.tube(np.stack([.30 + np.cos(t) * (.074 + .004 * np.sin(t * .37)), .870 + t * .00085, -.13 + np.sin(t) * (.074 + .004 * np.cos(t * .29))], 1), .0042, 7, 'bark')
    s.tube([(-.06, .871, .13), (.01, .872, .155), (.10, .871, .185)], [.0062, .0058, .0012], 9, 'flour')      # a needle of bone, threaded
    s.tube(s.bend([(-.052, .872, .133), (-.09, .870, .10), (-.05, .869, .04), (.06, .869, .02), (.18, .869, -.04), (.226, .872, -.12)], 5), .0018, 6, 'bark')
    # a knife with a short blade
    s.tube([(.42, .874, .16), (.50, .876, .125), (.525, .876, .114)], [.0095, .0125, .010], 12, 'warm', flat=.72, up=UP)
    s.plank((.522, .875, .1155), (.640, .871, .064), .022, .0032, UP, 'iron', 3, .001, taper=.35, wob=0)
    # a horn full of straw: the ring that keeps the rope even
    s.lathe([(.020, 0), (.023, .004), (.026, .030), (.029, .052), (.026, .052), (.022, .030), (.018, .006)], 16, (.56, .864, -.02), 'horn' if False else 'flour', .01)
    q = np.random.default_rng(4)
    for k in range(0 if PLAIN[0] else 16):                     # loose stalks
        p, w, l = v3(q.uniform(-.12, .30), .8665 + .0015 * k * .3, q.uniform(.0, .22)), q.normal() * .5, q.uniform(.10, .22)
        field.strand(s, [p, p + v3(math.cos(w) * l, .0005, math.sin(w) * l * .6)], [.0030, .0022], UP, 'straw')
    basket(s, (.22, .254, -.01), .175, .19, 7)
    s.heap((.22, .395, -.01), .158, .158, .045, 'straw', 5, 22, 5, .022)
    for k in range(0 if PLAIN[0] else 18):
        w, d = q.uniform(0, TAU), q.uniform(.02, .12)
        p = v3(.22 + math.cos(w) * d, .425, -.01 + math.sin(w) * d)
        field.strand(s, [p, p + v3(math.cos(w) * .09, q.uniform(.02, .06), math.sin(w) * .09)], [.0036, .0022], UP, 'straw')
    wax.skep(s, (-.42, .254, .0), .175, .27, 5, -.25, n=20, rope=.045)
    f0 = v3(.76, .863, -.15)
    s2 = Bag(3)
    tip = wax.lit(s2, f0, 'turned', 4, 0, .35)
    s2.marks = {'flame_1': s2.marks['flame_0']}                 # 0 is the one on the shelf
    s.take(s2)
    b.take(s, M)
    turn = math.atan2(M[0, 2], M[2, 2])
    b.stop(M[:3, 3] + UP * .43, (.95, .43, .33), turn)
    f = M[:3, :3] @ tip + M[:3, 3]
    b.lamps.append(Lamp(f + UP * .05 + M[:3, 2] * .05, .12, .03))
    stool(b, M[:3, :3] @ v3(-.12, 0, .62) + M[:3, 3], .44, 2)
    for i, (aa, tilt) in enumerate(((.875, .15), (.985, .11))):       # sheaves of straw lean against the wall
        N = there(aa, 3.30)
        sheaf(b, N @ place((0, 0, 0), .8 * i, 0) @ place((0, .0, 0), 0, 0) if False else N @ place((0, 0, 0), 0, -tilt), 1.18 - .07 * i, 30 + i)
        b.drum(N[:3, 3] + UP * .55, .15, .55)


def basket(b, at, r, h, seed=0, tile='wicker', n=18):
    """really woven: willow goes over one rod and under the next"""
    at = np.asarray(at, float)
    m = n * 2
    a = np.linspace(0, TAU, m + 1)
    rows = 0 if PLAIN[0] else int(h / .017)
    wide = lambda y: r * (.84 + .16 * (y / h) ** .8)
    for k in range(rows):
        y0 = .008 + k * (h - .012) / rows
        c = (h - .012) / rows
        g = b.group()
        wave = .0052 * np.sin(a * n / 2 + (k % 2) * math.pi)
        P = np.array([np.stack([np.cos(a) * (wide(y0) + wave + o), 0 * a + y0 + d * c, -np.sin(a) * (wide(y0) + wave + o)], -1) for d, o in ((-.05, -.001), (.5, .0050), (1.05, -.001))]) + at
        P[:, -1] = P[:, 0]
        b.grid(P, np.stack(np.meshgrid(a * r, [0, .009, .018]), -1)[..., ::-1] + b.r.random(2), tile, g)
    b.lathe([(wide(h) - .008, h * 1.0), (wide(h * .5) - .009, h * .5), (wide(0) - .008, .012), (.001, .010)], n, at, tile, .0)
    if PLAIN[0]:
        b.lathe([(wide(v), v) for v in (0, h * .5, h)], n, at, tile, .0)
    b.lathe([(wide(0) * .5, .001), (wide(0) - .004, .004), (wide(0) + .002, .012)], n, at, tile, .0)
    for e in range(1 if PLAIN[0] else 2):                      # its rim, two rods twisted round each other
        c = np.linspace(0, TAU, 15 if PLAIN[0] else 41)[:-1]
        k = c * 10 + e * math.pi
        R = wide(h) + np.cos(k) * .0055
        b.ring(np.stack([np.cos(c) * R, h + .002 + np.sin(k) * .0055, -np.sin(c) * R], 1) + at, .0074, 6, tile)


def stool(b, at, h=.44, seed=0):
    """a round seat, worn in the middle, on three legs that stand apart, their ends come through it"""
    at = np.asarray(at, float)
    q = np.random.default_rng(seed)
    turn = q.uniform(0, TAU)
    b.lathe([(.05, h - .052), (.150, h - .050), (.166, h - .042), (.173, h - .026), (.171, h - .010), (.160, h - .001), (.140, h + .001), (.07, h - .007), (.001, h - .009)], 28, at, 'warm', .006)
    ends = []
    for k in range(3):
        a = TAU * k / 3 + turn
        o = v3(math.cos(a), 0, math.sin(a))
        top, foot = at + o * .092 + UP * (h + .0005), at + o * .185
        b.tube([top, top * .75 + foot * .25, top * .35 + foot * .65, foot], [.0155, .021, .0195, .0155], 14, 'wood', wob=.02)
        ends.append(top * .38 + foot * .62)
    b.tube([ends[0], ends[1]], .0105, 10, 'wood'), b.tube([(ends[0] + ends[1]) / 2, ends[2]], .0105, 10, 'wood')
    b.drum(at + UP * h / 2, .17, h / 2)


def loaf(b, at, r=.125, h=.095, seed=0, cut=.22):
    """a round loaf, scored with a knife before it went into the oven, and already begun"""
    at = np.asarray(at, float)
    q = np.random.default_rng(seed)
    n = 24 if PLAIN[0] else 46
    arc = TAU * (1 - cut)
    a = np.linspace(0, arc, n + 1) + q.uniform(0, TAU)
    f = np.array([(.80, 0), (.93, .06), (1., .22), (.985, .42), (.95, .54), (.90, .64), (.83, .735), (.74, .82), (.64, .885), (.52, .94), (.40, .97), (.26, .99), (.13, .998), (.001, 1.)]) * [r, h]
    lump = 1 + .03 * np.sin(2 * a + seed) + .02 * np.sin(5 * a)
    P = np.array([np.stack([np.cos(a) * w * lump, 0 * a + y, -np.sin(a) * w * lump], -1) for w, y in f])
    m = a.mean()
    U = P[..., [0, 2]] + [0, 1] * P[..., 1:2]
    k = len(b.p)
    b.grid(P + at, U + 1, ('leather', 'end', 'flour'), b.group())
    x = b.p[k] - at                                            # paler where the cuts opened, floury between them
    line = (x[..., 0] * math.cos(m) - x[..., 2] * math.sin(m)) / .052
    b.b[k][..., 0] = np.clip(1.25 - np.abs((line + .5) % 1 - .5) * 6.0, 0, 1) * step(.45 * h, .75 * h, x[..., 1]) + .50 * step(.40 * h, .0, x[..., 1])
    b.b[k][..., 1] = .22 * step(.5 * h, 1. * h, x[..., 1])
    for c, fl in ((0, True), (n, False)):                      # the crumb
        e = P[:, c] + at
        T = np.stack([np.repeat((at + UP * h * .45)[None], len(e) - 1, 0), e[:-1], e[1:]], 1)
        T = np.concatenate([T, [[at + UP * h * .45, e[-1], at], [at + UP * h * .45, at, e[0]]]])
        u = np.stack([np.linalg.norm((T - at)[..., [0, 2]], axis=-1), T[..., 1]], -1) * 1.5
        b.tris(T if fl else T[:, ::-1], u if fl else u[:, ::-1], ('flour', 'end'), 0, np.stack([np.full(u.shape[:2], .30), np.zeros(u.shape[:2])], -1))


def bowl(b, at, r, h, tile='wood', n=26):
    b.lathe([(.44 * r, 0), (.47 * r, .004), (.45 * r, .008), (.72 * r, h * .26), (.92 * r, h * .62), (r, h * .97), (.985 * r, h), (.95 * r, h), (.93 * r, h * .95), (.84 * r, h * .62), (.62 * r, h * .30), (.30 * r, h * .17), (.001, h * .16)], n, at, tile, .004)


def cup(b, at, r, h, tile, turn=0., n=22):
    """with something warm in it, and an ear"""
    at = np.asarray(at, float)
    b.lathe([(.70 * r, 0), (.76 * r, .003), (.93 * r, h * .28), (r, h * .55), (.97 * r, h * .85), (r * 1.0, h * .98), (.985 * r, h), (.92 * r, h), (.90 * r, h * .92), (.90 * r, h * .80)], n, at, tile, .004)
    b.lathe([(.905 * r, h * .80), (.5 * r, h * .797), (.001, h * .796)], n, at, 'leather', .0)
    o = v3(math.cos(turn), 0, math.sin(turn))
    b.tube(b.bend([at + o * r * .95 + UP * h * .84, at + o * r * 1.42 + UP * h * .86, at + o * r * 1.62 + UP * h * .58, at + o * r * 1.36 + UP * h * .28, at + o * r * .94 + UP * h * .24], 4), .0062, 10, tile, flat=1.)


def table(b, r):
    """between bed and door: breakfast, begun and left"""
    a = 2.56
    at = v3(math.cos(a) * 2.86, 0, math.sin(a) * 2.86)
    edge = lambda A, H: 1 + .012 * np.sin(3 * A + 1) + .008 * np.sin(7 * A)
    b.lathe([(.12, .662), (.402, .660)], 44, at, 'end', .0, shape=edge)
    m_ = 17 if PLAIN[0] else 45
    A, Rr = np.linspace(0, TAU, m_), np.array([.424, .13, .012] if PLAIN[0] else [.396, .26, .13, .04, .012])      # its top: the rings of the tree, the grain of a board bent round and round
    P = np.stack([np.cos(A)[None] * Rr[:, None] * edge(A, 0), 0 * A[None] + .722 - .0006 * (Rr[:, None] < .39), -np.sin(A)[None] * Rr[:, None] * edge(A, 0)], -1) + at
    U = np.stack([np.repeat(Rr[:, None] * 1.0, m_, 1), np.repeat(A[None] / math.pi, len(Rr), 0)], -1)
    g = b.group()
    b.grid(P, U, 'wood', g), b.round([g]), wax._cap(b, P[-1], P[-1][:-1].mean(0), 'dark')
    b.lathe([(.400, .660), (.4225, .668), (.4325, .684), (.4305, .703), (.421, .7135), (.408, .719), (.394, .7215)][:4 if PLAIN[0] else 7], 44, at, 'bark', .0, shape=edge)
    root = lambda A, H: 1 + (.24 * np.cos(5 * A + .6) + .10 * np.cos(3 * A)) * np.clip(1 - H / .30, 0, 1) ** 1.5 + .045 * np.sin(7 * A + H * 5) + .03 * np.sin(13 * A)
    b.lathe([(.245, -.01), (.215, .05), (.175, .14), (.150, .28), (.146, .42), (.158, .56), (.190, .665)], 32, at, 'bark', .01, shape=root)
    b.drum(at + UP * .36, .42, .36)
    y = .7225
    e = lambda x, z: at + v3(x, y, z)
    loaf(b, e(-.15, -.14), .118, .092, 3)
    p = place(e(.005, -.215) + UP * .0095, .5, 0)              # a slice of it, honey on it
    s = Bag(8)
    c = np.linspace(0, TAU, 25)[:-1]
    form = np.stack([np.cos(c) * .062, np.sin(c) * .040 * (1 + .18 * np.cos(2 * c))], 1)
    s.slab(form, -.0095, .0065, 'flour', 'leather', bev=.0025)
    s.slab(form * .80, .006, .0092, 'honey', bev=.0015)
    k = len(s.p) - 3
    for i in range(k, len(s.p)):
        q = s.p[i][..., [0, 2]]
        s.u[i] = wax._field('full', q)
    b.take(s, p)
    wax.dish(b, e(-.135, .15), .098, 4)
    wax.pot(b, e(.165, .125), .068, .115, 6, lid=False)
    cup(b, e(.215, -.095), .040, .072, 'glaze', 2.4)
    s = Bag(9)                                                  # a knife for the bread
    s.tube([(-.10, .010, 0), (-.045, .0105, .002), (-.012, .0095, .002)], [.0085, .0110, .0085], 12, 'warm', flat=.7, up=UP)
    s.plank((-.014, .0085, .002), (.125, .0045, -.004), .021, .0026, UP, 'iron', 4, .0008, taper=.55, wob=0)
    b.take(s, place(e(.12, -.275), 2.75))
    tip = wax.lit(b, e(.015, .015), 'iron', 7, .4, .6)
    b.lamps.append(Lamp(tip + UP * .05, .12, .03))
    stool(b, at + v3(.36, 0, -.52), .42, 1)


def hat(b, m, R, seed, veil=True):
    """a broad straw hat on its peg, wound and sewn. Its veil of blue net is gathered under the brim and hangs down in folds. m: +z looks out of the wall"""
    q = np.random.default_rng(seed)
    s = Bag(int(q.integers(1e6)))
    s.tube([(0, .0, -.10), (0, .012, .10), (0, .024, .155)], [.017, .014, .0165], 12, 'dark')
    T = np.array([[1., 0, 0], [0, .06, -1.], [0, 1., .06]])      # its axis looks into the room
    T = np.stack([unit(T[:, 0]), unit(T[:, 1]), np.cross(unit(T[:, 0]), unit(T[:, 1]))], 1)
    warp = lambda A, H: 1 + .020 * np.sin(2 * A + seed) + .008 * np.sin(5 * A)
    path = [(R, .012), (R * .97, .022), (R * .80, .034), (R * .56, .046), (R * .50, .062), (R * .485, .10), (R * .44, .135), (R * .32, .160), (R * .16, .172), (.002, .174)]
    T = np.array([[1., 0, 0], [0, 0, 1.], [0, 1., 0]]) @ np.diag([1., 1., 1.])
    T = np.stack([v3(1, 0, 0), v3(0, .07, 1.) / np.linalg.norm([.07, 1.]), np.cross(v3(1, 0, 0), v3(0, .07, 1.) / np.linalg.norm([.07, 1.]))], 1)
    coil(s, path, .09 if PLAIN[0] else .026, 16 if PLAIN[0] else 32, (0, 0, .0), 'straw', T, shape=warp)
    P = wax._round([(R, .012), (R * .9, .010), (R * .5, .026), (R * .47, .02)], 16 if PLAIN[0] else 32, (0, 0, 0), warp) @ T.T
    s.grid(P, np.stack(np.meshgrid(np.linspace(0, 1.4, P.shape[1]), [0, .03, .1, .12]), -1), 'straw', s.group(), flip=True)      # the brim's other side
    band = wax._round([(R * .545, .050), (R * .528, .060), (R * .520, .078), (R * .510, .092), (R * .470, .094)][::2 if PLAIN[0] else 1], 16 if PLAIN[0] else 32, (0, 0, 0), warp) @ T.T
    wax._rows(s, band, 'indigo')
    if veil:                                                   # a hanging bag of net: closed all round, folds that get deeper on the way down
        n, folds = (18, 6) if PLAIN[0] else (72, 12)
        a = np.linspace(0, TAU, n + 1)
        rows, us = [], []
        L = .50 - .05 * (seed % 2)
        for h, w, d, k in ((0, .93, .020, .02), (.05, .90, .030, .10), (.14, .80, .040, .22), (.26, .74, .045, .32), (.38, .76, .050, .40), (.94, .80, .055, .46), (1., .81, .056, .46)):
            if h < 1:
                h = h * 1.
            f = 1 + k * .42 * (np.sin(folds * a + seed) + .35 * np.sin(5 * a + 2 * seed))
            x = np.cos(a) * R * w * (1 + .10 * k * np.sin(folds * a + seed))
            z = .020 + d * .9 + np.sin(a) * d * .85 * f
            top = -R * .30 - np.abs(np.cos(a)) ** 2 * 0 - .0
            y = top - h * (L + .012 * np.sin(3 * a + seed)) - .10 * R * (1 - h) * (1 - np.cos(a) ** 2)
            rows.append(np.stack([x, y, np.maximum(z, .006)], -1))
        P = np.array(rows)[::-1]
        P[:, -1] = P[:, 0]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[2], axis=0), axis=1))])
        U = np.stack(np.meshgrid(run, -np.array([1., .94, .38, .26, .14, .05, 0]) * L), -1)
        s.grid(P, U, 'indigo', s.group(), flip=True), s.grid(P, U, 'indigo', s.group())
        if not PLAIN[0]:
            s.ring(P[0][:-1], .0042, 6, 'indigo')
        c = P[-2][:-1]
        s.ring(c + [0, 0, .001], .0035, 6, 'rope')
    b.take(s, m)


def broom(b, m, seed=0):
    """birch twigs bound round a stick"""
    q = np.random.default_rng(seed)
    s = Bag(3)
    s.tube(s.bend([(0, .34, 0), (.006, .75, .004), (-.006, 1.15, -.003), (.004, 1.50, 0)], 3), np.interp(np.arange(10), [0, 8, 9], [.0165, .0145, .011]), 14, 'warm', wob=.02)
    s.lathe([(.075, .06), (.070, .20), (.045, .38), (.032, .47), (.018, .52), (.015, .53)], 20, (0, 0, 0), 'bark', .02, None, (1.15, .72))
    for k in range(0 if PLAIN[0] else 64):
        a = TAU * k / 64 + q.normal() * .05
        o = v3(math.cos(a) * 1.15, 0, math.sin(a) * .72)
        w = q.uniform(.85, 1.15)
        e = q.uniform(.0, .05)
        p = [o * .024 + UP * q.uniform(.49, .54), o * .036 + UP * .42, o * .060 * w + UP * .24, o * .086 * w + UP * (.10 + e), o * .100 * w + UP * (.012 + e)]
        field.strand(s, p, [.0036, .0044, .0042, .0034, .0020], o + UP * .1, 'bark')
    for y, r in ((.475, .036), (.485, .0345), (.415, .044), (.425, .0425)):
        c = np.linspace(0, TAU, 11 if PLAIN[0] else 21)[:-1]
        s.ring(np.stack([np.cos(c) * r * 1.13, 0 * c + y, np.sin(c) * r * .82], 1), .0050, 7, 'rope')
    b.take(s, m)


def chest(b, m):
    """boards with iron bands, its lid a little round"""
    s = Bag(46)
    X, Z, H = .43, .235, .44
    for sx in (-1, 1):
        for sz in (-1, 1):
            board(s, (sx * (X - .012), 0, sz * (Z - .012)), (sx * (X - .012), H, sz * (Z - .012)), .062, .058, (0, 0, 1), 'dark', 2)
    for k in range(3):
        y = .115 + .135 * k
        t = ('wood', 'warm', 'wood')[k]
        for sg in (-1, 1):
            board(s, (-X, y, sg * (Z - .012)), (X, y, sg * (Z - .012)), .131, .026, (0, 0, sg), t, 4)
            board(s, (sg * (X - .012), y, -Z), (sg * (X - .012), y, Z), .131, .026, (sg, 0, 0), t, 2)
    for k in range(4):                                         # the lid: four boards on a bow
        z = -Z - .012 + (k + .5) * (2 * Z + .024) / 4
        y = H + .018 + .030 * (1 - (z / Z) ** 2)
        n = unit(v3(0, 1, .060 * z / Z ** 2 * 1.0))
        s.plank((-X - .025, y, z), (X + .025, y, z), (2 * Z + .030) / 4, .030, n, ('warm', 'wood', 'warm', 'wood')[k], 4, .006, wob=.03)
    for x in (-.27, .27):                                       # iron bands over the lid and down before it, with nails
        path = [(-Z - .020, H - .10), (-Z - .020, H + .012), (-Z * .55, H + .058 - .012), (0, H + .067), (Z * .55, H + .058 - .012), (Z + .020, H + .012), (Z + .0215, H - .12)]
        P = np.array([[v3(x + d, yy, zz) for d in (-.020, -.017, .017, .020)] for zz, yy in path])
        out_ = np.array([v3(0, 0, -1), unit(v3(0, .6, -.8)), unit(v3(0, 1, -.3)), UP, unit(v3(0, 1, .3)), unit(v3(0, .6, .8)), v3(0, 0, 1)])
        P[:, 1:3] += out_[:, None] * .0045
        s.grid(P, np.stack(np.meshgrid([0, .005, .038, .043], np.linspace(0, .75, 7)), -1), 'iron', 0, flip=False)
        s.grid(P, np.stack(np.meshgrid([0, .005, .038, .043], np.linspace(0, .75, 7)), -1), 'iron', 0, flip=True)
        for y in () if PLAIN[0] else (H - .025, H - .085):
            s.lathe([(.0085, 0), (.0075, .003), (.004, .0052), (.0005, .0056)], 10, (x, y, Z + .0255), 'iron', 0, axis=(0, 0, 1))
    c = v3(0, H - .035, Z + .004)
    board(s, c + UP * .055, c - UP * .045, .075, .010, (0, 0, 1), 'iron', 1)
    t = np.linspace(-.3, math.pi + .3, 11)
    s.tube(np.stack([np.cos(t) * .021, H - .055 - np.sin(t) * .028, 0 * t + Z + .017], 1), .0048, 8, 'iron')
    s.lathe([(.010, 0), (.008, .004), (.001, .005)], 12, c + v3(0, .035, .005), 'iron', 0, axis=(0, 0, 1))
    b.take(s, m)
    return H + .06


def smoker(b, at, turn=0.):
    """a clay pot with a nose: smouldering moss goes in, one blows, and the bees get sleepy"""
    at = np.asarray(at, float)
    b.lathe([(.040, 0), (.044, .003), (.062, .025), (.070, .055), (.064, .088), (.046, .108), (.040, .118), (.045, .128), (.044, .133), (.037, .132), (.033, .118), (.036, .105), (.02, .100), (.001, .100)], 24, at, 'clay', .004)
    b.heap(at + UP * .098, .036, .036, .016, 'moss', 3, 16, 3, .010)
    o = v3(math.cos(turn), 0, math.sin(turn))
    P = b.tube(b.bend([at + o * .052 + UP * .060, at + o * .085 + UP * .074, at + o * .118 + UP * .100, at + o * .135 + UP * .122], 3), np.interp(np.arange(10), [0, 9], [.019, .0115]), 14, 'clay', caps=False)
    wax._cap(b, P[-1], P[-1][:-1].mean(0) - UP * .004, 'coal'), wax._cap(b, P[-1], P[-1][:-1].mean(0) - UP * .004, 'coal', down=True)
    b.tube(b.bend([at - o * .062 + UP * .088, at - o * .100 + UP * .092, at - o * .112 + UP * .062, at - o * .094 + UP * .034, at - o * .064 + UP * .030], 4), .0072, 10, 'clay')


def corner(b, r):
    """beside the door: what a beekeeper puts on, on pegs. And a broom"""
    for i, (a, y, R) in enumerate(((2.06, 1.72, .225), (2.235, 1.62, .205))):
        hat(b, there(a, IN - .035, y), R, 40 + i)
    broom(b, there(1.945, 3.555) @ place((0, .0, 0), .3, 0) @ place((0, 0, 0), 0, -.045), 4)
    # a chest under the small window, on it the hives of last winter and the pot for the smoke
    M = there(4.10, 3.18)
    top = chest(b, M)
    s = Bag(47)
    wax.skep(s, (-.20, top - .008, .0), .165, .25, 8, .2, n=22, rope=.040)
    wax.skep(s, (.10, top - .008, -.05), .110, .17, 10, -.3, n=18, rope=.036)
    smoker(s, (.315, top - .014, .02), .7)
    b.take(s, M)
    b.stop(M[:3, 3] + UP * .26, (.47, .26, .26), math.atan2(M[0, 2], M[2, 2]))
    # over the sheaves a board: clean wax, and the candles that are done
    y, y0 = 1.62, 1.578
    curved(b, .72, 1.16, 3.40, 3.74, y, .042, 'wood', 11)
    for a in (.80, 1.06):
        bracket(b, a, y0)
    on = lambda a, d=3.56: v3(math.cos(a) * d, y, math.sin(a) * d)
    wax.cake(b, on(.765), .080, .052, 1), wax.cake(b, on(.765) + UP * .0495, .070, .046, 2)
    wax.cake(b, on(.825, 3.53), .078, .050, 3, .24)
    wax.bar(b, on(.895), turn=-.7, seed=4), wax.bar(b, on(.897) + UP * .043, turn=-.62, seed=5)
    N = there(.985, 3.55, y)
    wax.bunch(b, N @ place((0, .0, .03), .10), 7, .22, 6), wax.bunch(b, N @ place((-.02, .0, -.06), -.12), 5, .20, 7)
    for k, (a, d) in enumerate(((1.075, 3.60), (1.092, 3.54), (1.110, 3.59))):
        wax.taper(b, on(a, d), .17 + .02 * k, 60 + k, .0135)
    # from the beam: herbs and flowers for the bees' winter tea, a lantern
    for x, l, kind in ((-2.78, .36, 'leaf'), (-2.45, .44, 'lavender'), (-2.10, .38, 'yarrow'), (.62, .36, 'lavender'), (2.42, .40, 'yarrow'), (2.78, .36, 'leaf')):
        herbs(b, trunk(x) - UP * .24, l, kind, int(abs(x) * 10))
    lights.hang(b, lights.beam_hook(b, trunk(-.98) - UP * .118), 'horn', 1.25, 3, .36, .16)
    # a glass of honey on each sill, where the light comes through it
    for k, (p, sd, n, w) in enumerate(b.sills):
        wax.glass(b, p + sd * w * (-.45, .40, .30)[k] + n * .02, .050, .118, 70 + k, (.12, .40, .06)[k], ('cloth', 'cork', None)[k])


def herbs(b, at, l, kind, seed):
    """a bunch hung up to dry, heads down, tied with a string, a loop over the beam. As big as they really are when one dries a whole summer: few things, but whole ones"""
    r = np.random.default_rng(seed)
    at = np.asarray(at, float)
    plain = PLAIN[0]
    dry, first = b.fluff(), len(b.fluff().p)                                            # without ink: lines round every stalk would make one black blot of it
    b.tube([at + UP * .15, at + UP * .02], .0036, 6, 'rope', caps=False)
    # where they are tied they are one: a wisp of stalks
    ridge = lambda A, H: 1 + .10 * np.sin(7 * A + seed) + .06 * np.sin(11 * A)
    dry.lathe([(.001, .062), (.013, .058), (.019, .040), (.0165, .012), (.0165, 0), (.024, -.05), (.030, -.10), (.024, -.15), (.001, -.17)][::-1], 14, at, 'moss', .0, shape=ridge)
    n = {'lavender': 14, 'yarrow': 11, 'leaf': 11}[kind] // (2 if plain else 1)
    turned = lambda y: (lambda x: np.stack([x, y, np.cross(x, y)]))(unit(np.cross(y, [0, 0, 1] if abs(y[2]) < .8 else [1, 0, 0])))
    for k in range(n):
        a = TAU * k * .381966 + r.normal() * .1
        d = math.sqrt((k + .6) / n)
        o, t = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a))
        h, fan = l * (1.04 - .30 * d * r.uniform(.5, 1.)), d * l * r.uniform(.30, .38)
        way = np.array([at + o * d * .014 - UP * .02, at + o * fan * .42 - UP * h * .45, at + o * fan - UP * h])
        field.strand(b, way, [.0032, .0028, .0024], o + UP * .05, 'moss', r.uniform(.75, 1.15))
        f = lambda x: np.array([np.interp(x, [0, .45, 1], way[:, i]) for i in range(3)])
        down = unit(way[-1] - way[-2])
        if kind == 'lavender':                                 # an ear of small flowers, whorl under whorl
            pr = [(.0010, -.062)]
            for i in range(3):
                w = (.0095, .0118, .0104)[i]
                pr += [(w * .60, -.055 + i * .023), (w, -.046 + i * .023)]
            P = wax._round(pr + [(.0008, .020)], 6, (0, 0, 0))
            wax._rows(dry, P @ turned(down) + way[-1], 'indigo')
        elif kind == 'yarrow':                                 # flat heads of many small ones, yellow gone brown
            m = 1 if plain else 5
            for i in range(m):
                q = way[-1] + (t * math.cos(i * TAU / 4) + np.cross(down, t) * math.sin(i * TAU / 4)) * (.0205 if i else 0) - down * (.004 if i else 0)
                w = (.0135 if m > 1 else .030) * r.uniform(.88, 1.1)
                P = wax._round([(w * .8, -.007), (w, .001), (.0006, .009)], 6, (0, 0, 0))
                wax._rows(dry, P @ turned(down) + q, ('wax', 'amber', 'wax')[(i + k) % 3])
        for i in range({'lavender': 1, 'yarrow': 3, 'leaf': 6}[kind] // (3 if plain else 1)):      # leaves, bent, seen from both sides
            x = r.uniform(.35, .75) if kind != 'leaf' else .30 + .70 * i / 5
            q, s = f(x), unit(o * r.uniform(.2, 1) + t * (1 if i % 2 else -1) * r.uniform(.6, 1.3) + down * .9)
            L = {'lavender': .055, 'yarrow': .065, 'leaf': .088}[kind] * r.uniform(.8, 1.1) * (1 - .25 * x)
            w = L * {'lavender': .13, 'yarrow': .20, 'leaf': .27}[kind]
            side = unit(np.cross(s, o + down * .3))
            up = np.cross(side, s)
            G = np.array([[q + s * L * c + side * w * m * e + up * (abs(e) * w * m * .35 - L * .22 * c * c) for e in (-1, 0, 1)] for c, m in ((0, .12), (.45, 1.), (1., .04))])
            U = np.array([[[e * w + .1, L * c] for e in (-1, 0, 1)] for c in (0, .45, 1.)]) + r.random(2)
            dry.grid(G, U, ('leaf', 'leaf', 'moss')[(i + k) % 3], dry.group())
    c = np.linspace(0, TAU, 11)[:-1]
    for i in range(first, len(dry.p)):                          # in the loose things the first blend says how light each one is
        if not dry.b[i].any():
            dry.b[i][..., 0] = r.uniform(.42, .62)
    for y in () if plain else (.010, .001):
        b.ring(np.stack([np.cos(c) * .0190, 0 * c + y, np.sin(c) * .0190], 1) + at, .0048, 5, 'rope')


# ------------------------------------------------------------ what the bees have made, in tiles of their own
SCALE = 1.85                                                    # how much smaller the picture of comb lies on the combs than it is painted
CELL = 2 / 16 / SCALE                                            # how wide a cell of the wild bees is: the page of comb.png has sixteen side by side


def combs(b):
    """seven tongues of comb side by side, the longest in the middle. b: a bag whose tiles are HONEY. Where one can come close every cell is there, open, full or shut;
    higher up the page of the picture goes on with cells of the same size at the same places. Returns where it drips from"""
    r = np.random.default_rng(31)
    m = v3(-.20, 0, -.12)
    turn = .42
    X, Z = v3(math.cos(turn), 0, -math.sin(turn)), v3(math.sin(turn), 0, math.cos(turn))
    low = None
    k6 = np.arange(6)
    hx = np.array([(math.cos(math.pi / 6 + k * math.pi / 3), math.sin(math.pi / 6 + k * math.pi / 3)) for k in range(7)])
    row = 2 / 18 / SCALE                                         # rows of the page
    hx = hx * [CELL / math.sqrt(3), row / 1.5]
    for i, (o, wide, down) in enumerate(((-.82, .34, 4.15), (-.55, .56, 3.36), (-.28, .74, 2.78), (.0, .82, 2.36), (.27, .70, 2.66), (.54, .58, 3.22), (.80, .32, 4.05))):
        up = 6.12 - .5 * abs(o) ** 2
        n, k = ((7, 5) if PLAIN[0] else (16, 9)) if wide < .5 or PLAIN[0] else (30, 19)

        def half(F):
            w = wide * np.sqrt(np.clip(1 - np.clip((F - .30) / .70, 0, 1) ** 2.4, 0, 1)) * (.82 + .18 * np.clip(F / .3, 0, 1))
            return w * (1 + .06 * np.sin(5 * F + i))

        def skin(x, y, sg, more=0.):
            """x: along the tongue from its middle line, y: height. sg: which side"""
            x, y = np.asarray(x, float), np.asarray(y, float)
            F = np.clip((up - y) / (up - down), 0, 1)
            T = np.clip(x / np.maximum(half(F), .02), -1, 1)
            wave = .055 * np.sin(3.2 * F + i) + .045 * np.sin(5.2 * x + i * 1.7 + F)
            t = (.078 + .014 * np.sin(6 * F + 3 * T + i)) * np.sqrt(np.clip(1 - np.abs(T) ** 5, 0, 1)) * np.sqrt(np.clip(1 - np.clip((F - .8) / .2, 0, 1) ** 3, 0, 1))
            return m + X * (o + wave + sg * (t + .004 + more))[..., None] + Z * x[..., None] + UP * y[..., None]
        f = 1 - (1 - np.linspace(0, 1, n)) ** 1.25              # from the top down, closer together at the tip
        t = np.sin(np.linspace(-1, 1, k) * math.pi / 2)
        F, T = np.meshgrid(f, t, indexing='ij')
        x, y = T * half(F), up + (down - up) * F
        shift = np.array([r.integers(16) * CELL, r.integers(9) * 2 * row])
        fine_ = 2.92                                              # from here on down there are real cells
        for sg in (-1, 1):
            q = skin(x, y, sg, .0115 * step(.88, .95, np.abs(T)) * (down <= fine_) * (y < fine_))
            U = np.stack([x, -y], -1) + shift
            old = np.clip(1.15 - F * 1.35 + .35 * SOFT(q, .5), 0, 1)        # dark and empty high up
            cap = np.clip(1.5 * np.exp(-((F - .52) / .20) ** 2) - .45 + .5 * SOFT(q + 7, .35), 0, 1)
            idx = np.arange(n * k).reshape(n, k)
            quads = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
            tr = quads[:, [0, 2, 1, 0, 3, 2] if sg > 0 else [0, 1, 2, 0, 2, 3]].reshape(-1, 3)
            V, UV, B = q.reshape(-1, 3)[tr], U.reshape(-1, 2)[tr], np.stack([cap, old], -1).reshape(-1, 2)[tr]
            real = (V[..., 1].max(1) < fine_ + .02) & (down <= fine_) & (not PLAIN[0])
            rim = real & (np.abs(T.reshape(-1)[tr]).min(1) > .87)
            g = b.group()
            b.tris(V[~real], UV[~real], ('honey', 'capped', 'empty'), g, B[~real])
            b.tris(V[real & ~rim], UV[real & ~rim], ('capped', 'empty'), g, np.stack([.20 + 0 * B[real & ~rim][..., 0], 0 * B[real & ~rim][..., 0]], -1))
            b.tris(V[rim], UV[rim], ('wax', 'capped'), g, np.stack([.45 + 0 * B[rim][..., 0], 0 * B[rim][..., 0]], -1))
            if down > fine_ or PLAIN[0]:
                continue
            cells = {}
            for jj in range(int((-fine_ + shift[1]) / row) - 1, int((-down + shift[1]) / row) + 2):
                for ii in range(int((shift[0] - wide * 1.1) / CELL) - 1, int((shift[0] + wide * 1.1) / CELL) + 2):
                    c = np.array([(ii + .5 + .5 * (jj % 2)) * CELL, (jj + .5) * row]) - shift
                    e = c + hx * 1.0
                    yy = -e[:, 1]
                    if yy.max() > fine_ + row * .8 or (np.abs(e[:, 0]) > half(np.clip((up - yy) / (up - down), 0, 1)) * .945 + .006).any() or yy.min() < down + .004:
                        continue
                    cells[ii, jj] = c
            for (ii, jj), c in cells.items():
                S = lambda a, h: skin(a[..., 0], -a[..., 1], sg, h)
                e, w = c + hx, c + hx * .80
                v = SOFT(v3(c[0] + i, c[1], sg * 3.) * 1., .30) + r.normal() * .22
                F_ = (up + c[1]) / (up - down)
                g = b.group()
                fl = sg < 0
                shut = v > .10
                H = .013
                put = lambda A, B_, ua, ub, tile, gg=0: b.quads(np.stack([A[k6], A[k6 + 1], B_[k6 + 1], B_[k6]], 1), np.stack([ua[k6], ua[k6 + 1], ub[k6 + 1], ub[k6]], 1) + shift, tile, gg, flip=fl)
                fan = lambda M_, A, um, ua, tile, gg=0: b.tris((lambda q_: q_[:, ::-1] if fl else q_)(np.stack([np.repeat(M_[None], 6, 0), A[k6], A[k6 + 1]], 1)), (lambda q_: q_[:, ::-1] if fl else q_)(np.stack([np.repeat(um[None], 6, 0), ua[k6], ua[k6 + 1]], 1)) + shift, tile, gg)
                if shut:
                    A, B_ = S(e, H - .003), S(c + hx * .66, H + .002)
                    put(A, B_, e, c + hx * .66, 'capped', g), fan(S(c[None], H + .0035)[0], B_, c, c + hx * .66, 'capped', g)
                else:
                    A, B_ = S(e, H), S(w, H)
                    put(A, B_, e, c + hx * .92, 'capped')
                    deep = -.002 if v > -.42 else -.022
                    D = S(c + hx * .74, deep)
                    tile = 'honey' if deep > -.01 else 'empty'
                    put(B_, D, c + hx * .90, c + hx * .78, tile)
                    fan(S(c[None], deep - .001)[0], D, c, c + hx * .74, tile, g)
                near = ((ii + 1, jj), (ii + jj % 2, jj + 1), (ii - 1 + jj % 2, jj + 1), (ii - 1, jj), (ii - 1 + jj % 2, jj - 1), (ii + jj % 2, jj - 1))
                for z, nb in enumerate(near):                  # the outermost ones have a side
                    if nb in cells:
                        continue
                    d = np.array([math.cos(z * math.pi / 3), math.sin(z * math.pi / 3)])
                    kk = [h for h in range(6) if unit(hx[h] + hx[h + 1]) @ d > .9][0]
                    P, Q = S(e[[kk, kk + 1]], H - (.003 if shut else 0)), S(e[[kk, kk + 1]] * 1.0, -.012)
                    q4 = np.array([P[1], P[0], Q[0], Q[1]])
                    b.quads(q4[None], np.array([[[0, 0], [.02, 0], [.02, .01], [0, .01]]]) + c + shift, 'capped', 0, flip=fl)
        if low is None or down < low[1]:
            tip = lambda x_, F_=np.linspace(.5, 1, 400), half=half, skin=skin, up=up, down=down: (lambda y_: (skin(np.array([x_]), np.array([y_]), 1)[0] + skin(np.array([x_]), np.array([y_]), -1)[0]) / 2)(up + (down - up) * F_[np.nonzero(half(F_) >= abs(x_))[0].max()])
            sides = [(tip(.135), .085), (tip(-.115), .06)]
            low = ((skin(np.zeros(1), np.array([down]), 1)[0] + skin(np.zeros(1), np.array([down]), -1)[0]) / 2, down)
    drip = low[0]
    # the drop that never quite falls: threads of honey under the longest tongue
    for q, l in [(drip, .16)] + sides:                          # where the comb is widest, honey gathers at its lowest rim
        f = [(.001, -l - .013), (.008, -l - .011), (.0125, -l - .002), (.0115, -l + .008), (.007, -l + .024), (.0042, -l * .62), (.0052, -l * .35), (.009, -.008), (.022, .018), (.036, .045)]
        b.lathe(f, 14, q - UP * (0 if l > .1 else .006), 'syrup', 0)
    b.mark('drip', drip - UP * .17)
    return drip


def pot(b, c, drip):
    """the big pot under it: b takes what is made of copper and stone, c the honey"""
    x, z = drip[0], drip[2]
    f = [(.10, .118), (.24, .122), (.330, .142), (.405, .190), (.452, .262), (.470, .340), (.466, .420), (.450, .485), (.436, .528), (.434, .545), (.448, .560), (.472, .572), (.482, .582), (.482, .592), (.472, .598), (.452, .592), (.428, .572), (.420, .545), (.424, .48), (.426, .44)]
    b.lathe(f, 48, (x, 0, z), 'copper', .003)
    b.lathe([(.474, .322), (.4765, .326), (.4775, .338), (.4765, .350), (.473, .354)], 48, (x, 0, z), 'copper', .0)      # where its two halves meet
    for k in range(0 if PLAIN[0] else 20):                     # and are riveted
        a = TAU * k / 20
        o = v3(math.cos(a), 0, math.sin(a))
        b.lathe([(.0085, 0), (.0072, .004), (.0035, .0062), (.0004, .0066)], 9, v3(x, .338, z) + o * .4765, 'copper', 0, axis=o)
    r = np.random.default_rng(3)
    for k in range(6):
        a = TAU * k / 6 + .4
        w = r.uniform(.105, .135)
        rock(b, (x + math.cos(a) * .315, .065, z + math.sin(a) * .315), (w, .095, w * .85), 60 + k, ('fieldstone', 'slab')[k % 2], a)
    # honey, and the rings of the last drop
    c.lathe([(.4275, .506), (.415, .501), (.30, .500), (.15, .5015), (.145, .5045), (.128, .5045), (.123, .5005), (.07, .500), (.064, .504), (.050, .505), (.044, .501), (.02, .506), (.001, .5125)], 48, (x, 0, z), 'syrup', 0)
    for s in (-1, 1):                                          # two rings to lift it by. Nobody has, for years
        o = v3(s, 0, 0)
        for dz in (-.075, .075):
            b.lathe([(.020, 0), (.018, .010), (.010, .016), (.001, .017)], 12, (x + s * .452, .455, z + dz), 'iron', 0, axis=(s, .1, dz * 1.6))
        t = np.linspace(0, math.pi, 13)
        b.tube(np.stack([x + s * (.468 + .034 * np.sin(t)), .455 - .070 * np.sin(t), z + np.cos(t) * .077], 1), .0105, 12, 'iron')
    # a ladle leans in it
    a, h = v3(x + .16, .492, z + .10), v3(x + .47, .90, z + .235)
    b.tube([a, a * .5 + h * .5 + UP * .004, h], [.0115, .0125, .0145], 12, 'warm')
    d = unit(h - a)
    b.lathe([(.0145, -.004), (.0185, .006), (.0165, .018), (.004, .024), (.001, .024)], 14, h, 'warm', .02, axis=d)
    b.lathe([(.001, -.046), (.030, -.040), (.052, -.018), (.057, .004), (.052, .004), (.046, -.014), (.028, -.032), (.001, -.036)], 22, a + v3(-.035, .004, -.02), 'warm', .0, lean=(.25, .1))
    # what has run over the rim: it follows the copper down
    F = np.array(f[3:14])
    F = F[np.argsort(F[:, 1])]
    for a, l, w in ((.3, .22, .013), (1.15, .10, .010), (2.2, .15, .012), (3.9, .29, .015), (4.25, .12, .009), (5.0, .18, .012)):
        o = v3(math.cos(a), 0, math.sin(a))
        ys = np.concatenate([[.586, .5995], np.array([.592, .572]), np.linspace(.550, .550 - l, 7)])
        rs = np.concatenate([[.436, .462], [.484, .4745], np.interp(np.linspace(.550, .550 - l, 7), F[:, 1], F[:, 0]) + .001])
        p = np.array([v3(x, y, z) + o * q for q, y in zip(rs, ys)])
        c.tube(p, w * np.array([.7, .95, 1., .95, .85, .74, .66, .62, .72, 1.0, .55]), 12, 'syrup')
    b.drum((x, .30, z), .49, .30)
    b.mark('pot', (x, .5125, z))


def wheel():
    """a hoop that hangs from the beam with candles by their wicks, two on a thread, so that they cool. It is a thing of its own: it swings when somebody walks by"""
    b = Bag(50)
    n = 14 if PLAIN[0] else 32
    a = np.linspace(0, TAU, n + 1)[:-1]
    b.ring(np.stack([np.cos(a) * .33, 0 * a - .42 + .004 * np.sin(2 * a), np.sin(a) * .33], 1), .0125, 8, 'warm')
    for k in range(3):
        w = TAU * k / 3 + .2
        o = v3(math.cos(w), 0, math.sin(w))
        b.tube([o * .33 - UP * .408, o * .16 - UP * .23, -UP * .055], .0035, 7, 'rope', caps=False)
        t = np.linspace(0, TAU, 9)[:-1]
        for d in () if PLAIN[0] else (-.0045, .0045):
            s = np.cross(o, UP)
            b.ring(np.stack([np.cos(t) * .0155, np.sin(t) * .0155, 0 * t + d], 1) @ np.stack([o, UP, s]) + o * .33 - UP * .42, .0042, 5, 'rope')
    b.lathe([(.003, -.072), (.0085, -.066), (.0100, -.056), (.0075, -.046), (.003, -.040)], 12, (0, 0, 0), 'rope', .04)
    b.tube([(0, -.05, 0), (0, .03, 0)], .0045, 8, 'rope', caps=False)
    for k in range(10):
        w = TAU * k / 10 + .33
        wax.dipped(b, v3(math.cos(w) * .33, -.4065, math.sin(w) * .33), .185, k, .0115, .034, math.pi - w if False else -w)
    return b

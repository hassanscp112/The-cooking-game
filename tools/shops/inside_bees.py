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
from parts import bundle, lantern, stones
if 'plan' not in sys.modules:                                 # the whole land takes long to work out, and only the measures of this house are needed
    import kit
    sys.modules['plan'] = types.SimpleNamespace(curve=kit.curve, HOUSES={'bees': json.load(open(os.path.join(HERE, '..', 'art', 'village', 'house_bees.json')))})
import house_bees as out

IN, DOOR = out.IN, out.DOOR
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


def skep(b, at, r, h, coils, n=13, seed=0, top=True, lean=(0., 0.)):
    """a hive wound of straw rope. top: closed, else it is still being made"""
    q = np.random.default_rng(seed)
    f = np.linspace(0, 1, coils + 1)
    R = lambda x: r * (np.where(x < .45, 1 - .10 * (x / .45 - .55) ** 2, np.sqrt(np.clip(1 - ((x - .45) / .62) ** 2, 0, 1)) * .98))
    prof = []
    for i in range(coils):
        a, c = f[i], f[i + 1]
        w = .012 + .006 * q.random()
        prof += [(R(a) - .006, h * a), (R((a + c) / 2) + w, h * (a * .6 + c * .4)), (R(c) + .001, h * (a * .1 + c * .9))]
    if top:
        prof += [(R(1.) * .55, h * 1.02), (.001, h * 1.03)]
    else:
        prof += [(R(1.) - .03, h), (R(.75) - .05, h * .72), (.001, h * .5)]
    b.lathe(prof, n, at, 'straw', .012, None, lean=lean)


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
        e = out.outline(what, .08, 7 if what == 'door' else 8)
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
            b.plank(sill - sd * w * 1.05, sill + sd * w * 1.05, .20, .05, UP, 'wood', 2, .01, wob=.10)


def trunk(x):
    """the middle of the crooked tree that lies from wall to wall, there where one hangs up what has to dry"""
    return v3(x, 2.64 + .44 * math.cos(x / 3.9 * math.pi / 2) ** 1.5 + .05 * math.sin(2.1 * x), 1.30 + .24 * math.sin(.85 * x + .4))


def dome(b):
    """the roof from inside: one rope above the other, darker the higher one looks"""
    n = 34
    a = np.linspace(0, TAU, n + 1)
    t0 = out._t_at(IN + .30)
    k = 15
    lift = lambda t: -out.THICK * .80 - .05 * step(t0, t0 + .1, t)
    top = .965
    ts = np.linspace(t0, top, k + 1)
    for i in range(k):
        u, w = ts[i], ts[i + 1]
        rows = [out.bell(a, x + (w - u) / k * 0, lift(x) - d) for x, d in ((u, .0), (u + (w - u) * .30, .075), (u + (w - u) * .72, .075), (w, .0))]
        P = np.array(rows)
        rad = np.hypot(P[1][:, 0], P[1][:, 2]).mean()
        run = np.round(TAU * rad / 2) * 2 * a / TAU
        U = np.stack([np.broadcast_to(np.array([0, .10, .24, .34])[:, None] + .37 * i, (4, n + 1)), np.broadcast_to(run[None], (4, n + 1))], -1)
        b.grid(P, U, 'straw', b.group(), flip=False)
        if i < k - 2:                                          # bramble stitches
            many = max(6, int(rad * TAU / .62))
            for j in range(many):
                x = (j + .5 * (i % 2) + b.r.uniform(-.15, .15)) / many * TAU
                d = .016 / rad
                L = [[out.bell(x + s * d + .05 * f / rad, u + (w - u) * f, lift(u) - dd - .006) for s in (-1, 1)] for f, dd in ((.02, .01), (.30, .075), (.72, .075), (.98, .01))]
                b.grid(np.array(L), np.stack(np.meshgrid([0, .03], [0, .1, .2, .3]), -1), 'bark')
    m = out.bell(np.linspace(0, TAU, 9)[:-1], top, lift(top)).mean(0)
    e = out.bell(np.linspace(0, TAU, n + 1), top, lift(top))
    b.tris(np.stack([np.repeat(m[None], n, 0) - UP * .05, e[:-1], e[1:]], 1), np.stack([np.repeat(m[None, [0, 2]], n, 0), e[:-1][:, [0, 2]], e[1:][:, [0, 2]]], 1), 'coal')
    b.soil(lambda p, f, t: (None, np.where(p[:, 1] > 2.9, .70 * step(4.6, 6.6, p[:, 1] + .6 * SOFT(p, .8)) + .7 * step(1.1, .4, np.hypot(p[:, 0] - 1.65, p[:, 2] + 2.05)), 0)), None, 'coal')
    # one beam, for everything that wants to hang
    x = math.sqrt((IN + .28) ** 2 - 1.3 ** 2)
    way = [trunk(q) for q in np.linspace(-x, x, 13)]
    b.tube(way, np.linspace(.135, .085, 13) * (1 + .10 * np.sin(np.arange(13) * 2.3)), 8, 'bark', wob=.06)
    for q, d, l in ((-1.55, v3(.42, .50, .55), .55), (1.75, v3(-.55, .62, -.30), .48)):      # stumps of its branches
        o = trunk(q)
        b.tube([o, o + d * l * .5, o + d * l + UP * .03], [.060, .046, .036], 6, 'bark', wob=.05)
    y, z = trunk(0)[1:]
    b.mark('beam', (0, y - .1, z))


def floor(b, r):
    b.lathe([(4.1, -.035), (.001, -.03)], 24, (0, 0, 0), 'mud', 0)
    stones(b, -4.0, 4.0, -4.0, 4.0, .56, 'flag', 11, .035, .0, .05, .016, rows=False, keep=lambda m: np.hypot(*m) < 3.98 and not (abs(m[0]) < .5 and m[1] > 3.7))
    b.soil(lambda p, f, t: (.8 * step(3.1, 3.7, np.hypot(p[:, 0], p[:, 2]) + .5 * SOFT(p, .6)) * (p[:, 1] < .05) * (f[:, 1] > .5), None), 'mud')
    # a rug wound like everything else in here, before the bed
    m = v3(-1.72, 0, -.35)
    n = 22
    rr = np.linspace(.70, .04, 12)
    for i, (q, w) in enumerate(zip(rr, rr[1:])):
        y = .022 + .004 * (i % 2)
        prof = [(q, y - .010), ((q + w) / 2, y + .012), (w, y - .010)]
        b.lathe(prof if i else [(q + .012, .0)] + prof, n if i < 7 else 12, m, ('wool', 'linen', 'wool', 'indigo', 'sack', 'wool', 'linen', 'indigo', 'wool', 'sack', 'wool')[i], .012, .1, (1., .86))


# ------------------------------------------------------------ round the wall
HEARTH = 1.62, -2.02


def hearth(b, r):
    """a low round table of clay with a hollow for the fire, over it a hood like a bell. Wax melts in the small pot"""
    x, z = HEARTH
    b.lathe([(.80, 0), (.78, .10), (.74, .34), (.77, .50), (.76, .56), (.70, .585), (.44, .585), (.40, .55), (.001, .50)], 15, (x, 0, z), 'clay', .018, .2)
    for k in range(9):                                         # stones in the clay round its foot
        a = TAU * k / 9 + .3
        e = np.array([(math.cos(q) * .17, math.sin(q) * .13) for q in np.linspace(0, TAU, 8)[:-1]]) * r.uniform(.85, 1.15, (7, 1))
        o = v3(math.cos(a), 0, math.sin(a))
        s = Bag(k)
        s.slab(e, -.05, .055, 'fieldstone', bev=.025)
        m = place((x + o[0] * .755, .20 + .05 * r.random(), z + o[2] * .755), math.atan2(o[0], o[2]), math.pi / 2)
        b.take(s, m)
    b.heap((x, .50, z), .39, .39, .10, 'coal', 2, 11, 3, .035)
    for k in range(4):                                         # sticks burn from their ends
        a = k * 1.7 + .5
        b.tube([(x + math.cos(a) * .52, .635, z + math.sin(a) * .52), (x + math.cos(a) * .12, .615 + .02 * k, z + math.sin(a) * .12)], [.030, .026], 6, 'bark', wob=.1)
    way = out.at.curve(np.array([[x, 1.62, z], [x, 2.1, z], [x + .02, 3.0, z - .02], [x + .02, 4.2, z - .03], [x + .05, 5.3, z - .06]]), .28)
    rad = np.interp(way[:, 1], [1.62, 1.72, 2.05, 2.5, 3.2, 4.6], [.76, .76, .60, .44, .36, .40])
    b.tube(way, rad, 14, 'plaster', wob=.02, caps=False)
    b.tube(way[:3], rad[:3] - .05, 14, 'coal', wob=.0, caps=False)
    n = len(b.p) - 1                                           # that one is seen from inside
    b.p[n], b.u[n], b.b[n] = b.p[n][:, ::-1], b.u[n][:, ::-1], b.b[n][:, ::-1]
    b.lathe([(.70, 1.625), (.79, 1.60), (.80, 1.66), (.765, 1.70)], 14, (x, 0, z), 'clay', .01, .0)
    for a in (.35, 2.35, 4.4):                                 # three thin posts carry it
        o = v3(math.cos(a), 0, math.sin(a))
        b.plank((x + o[0] * .66, .56, z + o[2] * .66), (x + o[0] * .72, 1.64, z + o[2] * .72), .075, .075, o, 'dark', 2, .012, .01)
    b.soil(lambda p, f, t: (None, .8 * step(1.05, .45, np.hypot(p[:, 0] - x, p[:, 2] - z) + .3 * SOFT(p, .3)) * ((p[:, 1] < 1.0) | ((p[:, 1] > 1.55) & (p[:, 1] < 2.3))) * step(.45, .62, p[:, 1])), None, 'coal')
    b.soil(lambda p, f, t: (None, 1.1 * step(.30, .02, np.hypot(p[:, 0] - x, p[:, 2] - z) + .10 * SOFT(p, .05)) * (np.abs(p[:, 1] - .57) < .07) * (t == out_tile('coal'))), None, 'horn')
    b.drum((x, .30, z), .79, .30)
    b.mark('embers', (x, .57, z), 0)
    # the pot on three legs, wax in it
    p = v3(x - .16, .70, z + .14)
    b.jar(p, .15, .19, 'copper', 11, .86, .98, full='flour')
    for a in (.2, 2.3, 4.4):
        b.tube([p + v3(math.cos(a) * .10, .04, math.sin(a) * .10), p + v3(math.cos(a) * .15, -.14, math.sin(a) * .15)], .010, 4, 'iron')
    b.tube([p + v3(-.05, .10, 0), p + v3(.16, .46, .10)], .012, 5, 'wood')
    b.mark('steam', p + UP * .2)
    # its wood: a pile of split logs against the wall, laid by hand
    M = there(5.92, 3.36)
    s = Bag(6)
    y = 0.
    for row, n in enumerate((5, 4, 5, 4, 3, 2)):
        for i in range(n):
            q = r.uniform(.058, .076)
            x0 = (i - (n - 1) / 2) * .15 + r.uniform(-.01, .01)
            s.tube([(x0, y + .07, -.20 + r.uniform(-.03, .03)), (x0 + r.uniform(-.01, .01), y + .07, .20 + r.uniform(-.05, .05))], q, 6, 'bark' if r.random() < .7 else 'wood', wob=.12, smooth=False)
        y += .125
    b.take(s, M)
    b.stop(M[:3, 3] + UP * .36, (.40, .38, .24), math.atan2(M[0, 2], M[2, 2]))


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
            b.quads(f[None], np.array([[[0, 0], [0, .3], [.05, .3], [.05, 0]]]), tile, 0, flip=nrm @ (-f.mean(0) * [1, 0, 1]) < 0)
    for a_, s in ((a0, -1), (a1, 1)):
        e = np.array([[math.cos(a_) * x, yy, math.sin(a_) * x] for x, yy in ((r0, y - thick), (r1, y - thick), (r1, y), (r0, y))])
        nrm = np.cross(e[1] - e[0], e[2] - e[0])
        b.quads(e[None], np.array([[[0, 0], [.2, 0], [.2, .04], [0, .04]]]), 'end', 0, flip=nrm @ (np.array([-math.sin(a_), 0, math.cos(a_)]) * s) < 0)


JARS = []                                                       # jars of honey: (place, radius, height, how old it is)


def shelves(b, r):
    """opposite the door: honey of every summer there ever was, the oldest is nearly black. A candle stands behind it"""
    JARS.clear()
    a0, a1 = 4.40, 5.02
    for i, y in enumerate((.62, 1.06, 1.48, 1.88)):
        s0, s1 = a0 + (.02, .05, .0, .09)[i], a1 - (.0, .06, .02, .08)[i]
        curved(b, s0, s1, 3.36, 3.72, y, .045, 'wood' if i % 2 else 'warm')
        for a in (s0 + .10 + .04 * i, s1 - .13 + .03 * i):       # pegs in the wall under it, never one above the other
            q = v3(math.cos(a), 0, math.sin(a))
            b.tube([q * 3.72 + UP * (y - .16), q * 3.45 + UP * (y - .045)], [.026, .020], 5, 'dark')
        a = s0 + .05
        while a < s1 - .04:
            R = r.uniform(.058, .098)
            a += R / 3.5
            h = min(R * r.uniform(1.7, 2.5), (.36, .34, .32, .30)[i] - .05)
            at = v3(math.cos(a) * 3.53, y, math.sin(a) * 3.53)
            if not (i == 1 and abs(a - 4.70) < .09):
                glass(b, at, R, h, r)
            a += R / 3.5 + r.uniform(.006, .022)
            if r.random() < .13:
                a += .05
    at = v3(math.cos(4.70) * 3.50, 1.06, math.sin(4.70) * 3.50)
    candle(b, at, .035, .11)
    b.lamps.append(Lamp(at + UP * .16 + v3(0, 0, .06), .085, .03))
    M = there(4.71, 3.54)
    b.stop(M[:3, 3] + UP * 1.0, (1.02, .98, .20))
    # below them the big stone jars, too heavy to lift
    for a, R, h in ((4.50, .20, .44), (4.70, .17, .36), (4.88, .21, .47)):
        b.jar((math.cos(a) * 3.42, 0, math.sin(a) * 3.42), R, h, 'clay' if R != .17 else 'glaze', 12, .66, .74, lid='wood')


def glass(b, at, R, h, r):
    """a jar of honey with a cloth tied over it"""
    n = 9
    at = np.asarray(at, float)
    JARS.append((at, R, h, float(np.clip(r.beta(1.2, 1.3), .0, 1))))
    c = ('linen', 'sack', 'indigo', 'wool')[int(r.integers(4))]
    b.lathe([(1.02 * R, h * .80), (.98 * R, h * .86), (.78 * R, h * .89), (.80 * R, h * .97), (.5 * R, h * 1.02), (.001, h * 1.03)], n, at, c, .05)
    b.lathe([(.80 * R, h * .865), (.86 * R, h * .885), (.80 * R, h * .905)], n, at, 'rope', .01)


def candle(b, at, R, h, dish=True):
    at = np.asarray(at, float)
    if dish:
        b.lathe([(R * 1.7, 0), (R * 2.3, .018), (R * 2.2, .022), (R * 1.2, .010), (.001, .010)], 9, at, 'clay', .02)
    b.lathe([(R, .008), (R * .96, h * .6), (R * .92, h), (R * .6, h - .006), (.001, h - .012)], 8, at, 'flour', .05)
    b.tube([at + UP * (h - .01), at + UP * (h + .016)], .003, 3, 'coal', caps=False)
    k = sum(x.startswith('flame_') for x in b.marks)
    b.mark('flame_%d' % k, at + UP * (h + .012))


def bed(b, r):
    """under the left wall: a bed of split logs, straw in it, a quilt of six-sided patches. At its head half a hive, so that the night is quiet"""
    a = 3.40
    M = there(a, 3.02)
    s = Bag(14)
    L, W = 1.02, .47
    for x in (-L, L):                                          # its ends: half logs
        s.plank((x, .0, -W), (x, .0 + .001, W), .10, .10, UP, 'dark', 1, .02)
        s.tube([(x, .05, -W - .02), (x, .05, W + .02)], .06, 6, 'bark', wob=.05)
        s.plank((x, .30, -W - .03), (x, .30, W + .03), .07, .30, UP, 'warm', 3, .02, wob=.10)
        for z in (-W, W):
            s.tube([(x, 0, z), (x, .52, z)], [.062, .055], 7, 'wood', wob=.06)
    for z in (-W, W):
        s.plank((-L, .32, z), (L, .32, z), .06, .22, UP, 'wood', 4, .015, wob=.10)
    # straw sack, bulging over the boards
    nx, nz = 13, 9
    X, Z = np.meshgrid(np.linspace(-L + .05, L - .05, nx), np.linspace(-W + .03, W - .03, nz), indexing='ij')
    e = np.minimum(np.minimum(L - .05 - np.abs(X), W - .03 - np.abs(Z)) / .13, 1)
    Y = .36 + .16 * np.sqrt(np.clip(e, 0, 1)) + .014 * SOFT(np.stack([X, X * 0, Z], -1), .25)
    s.grid(np.stack([X, Y, Z], -1), np.stack([X, Z], -1), 'linen', s.group(), flip=False)
    # the quilt: patches, one row shifted against the next. It hangs over the front edge and somebody has just got up
    nx, nz = 13, 9
    u, v = np.linspace(-L + .08, .42, nx), np.linspace(0, 1, nz)
    c = ('wool', 'linen', 'indigo', 'sack', 'wool', 'wicker', 'linen')
    P = np.zeros((nx, nz, 3))
    for i, x in enumerate(u):
        for k, q in enumerate(v):
            back = .16 * step(.1, .42, x) * (1 - q)              # thrown back towards the wall side
            z = -W + .10 + back + q * (2 * W + .02)
            y = .535 + .02 * SOFT(v3(x * 1., 0, z), .22) + .05 * math.exp(-((x - .40) / .10) ** 2) * (1 - .3 * q)
            over = max(0., z - (W - .03))
            if over > 0 or k == nz - 1:
                z, y = W + .075 + .02 * math.sin(x * 9), .53 - .30 - .03 * math.sin(x * 7)
            elif k == nz - 2:
                z, y = W + .045 + .012 * math.sin(x * 9), .50
            P[i, k] = x, y, z
    for i in range(nx - 1):
        for k in range(nz - 1):
            t = c[(i + 3 * k + (k % 2) * 2) % 7]
            q = P[i:i + 2, k:k + 2]
            s.grid(q, np.stack([q[..., 0], q[..., 2] + q[..., 1]], -1), t, 901, flip=False)
    s.lathe([(.001, -.015), (.75, -.01), (1., .05), (.93, .10), (.55, .135), (.001, .14)], 11, (.74, .50, .0), 'linen', .05, .2, (.20, .33))      # pillow
    n = 13                                                     # the half hive over the pillow
    for i in range(9):
        f0, f1 = i / 9 * math.pi * .5, (i + 1) / 9 * math.pi * .5
        g = s.group()
        w = np.linspace(-.12, math.pi + .12, n)
        rows = []
        for f, d in ((f0, 0.), (f0 * .7 + f1 * .3, .022), (f0 * .25 + f1 * .75, .022), (f1, 0.)):
            R = .60 * math.cos(f) ** .8 + d
            rows.append(np.stack([L + .10 - (math.sin(f) * .001 + .66 * (1 - math.sin(f)) ** 1.) + 0 * w, .52 + np.sin(w) * R, np.cos(w) * R * .86], -1))
        P = np.array(rows)
        U = np.stack([np.broadcast_to(np.array([0, .05, .12, .17])[:, None] + i * .3, (4, n)), np.broadcast_to(w * .6, (4, n))], -1)
        s.grid(P, U, 'straw', g, flip=True), s.grid(P, U, 'straw', g, flip=False)
    b.take(s, M)
    t = math.atan2(M[0, 2], M[2, 2])
    b.stop(M[:3, 3] + UP * .28, (1.10, .28, .52), t)
    # between bed and wall: nothing a broom would reach, so straw lies there
    b.heap(M[:3, :3] @ v3(-.1, 0, -.58) + M[:3, 3], .55, .16, .30, 'straw', 3, 10, 3, .03)


def bench(b, r):
    """under the right window: where hives are wound. One is half done, the rope's end lies ready"""
    a = .40
    M = there(a, 3.06)
    s = Bag(17)
    s.plank((-.92, .83, .10), (.90, .83, .11), .30, .075, UP, 'warm', 4, .014, wob=.07, nick=.2)
    s.plank((-.88, .83, -.19), (.93, .83, -.19), .27, .072, UP, 'wood', 4, .014, wob=.07, nick=.2)
    for x in (-.70, .70):
        for z, k in ((.16, .06), (-.22, -.04)):
            s.plank((x, .80, z), (x * 1.08, 0, z + k), .085, .075, (1, 0, 0), 'dark', 1, .012)
    s.plank((-.72, .22, -.05), (.72, .22, -.05), .40, .035, UP, 'wood', 2, .006)
    skep(s, (-.34, .87, .0), .205, .20, 5, 14, 3, top=False)
    q = s.bend([(-.14, 1.045, .06), (.02, .99, .12), (.16, .895, .16), (.40, .885, .12), (.62, .885, .20), (.80, .885, .08), (.98, .80, .10), (1.03, .55, .13)], 4)
    s.tube(q, np.interp(np.arange(len(q)), [0, len(q) * .7, len(q) - 1], [.024, .024, .006]), 6, 'straw', wob=.10)
    t = np.linspace(0, TAU * 2.6, 26)                          # split bramble, wound up
    s.tube(np.stack([.42 + np.cos(t) * .085, .875 + t * .0022, -.17 + np.sin(t) * .085], 1), .007, 4, 'bark', caps=False)
    s.plank((.02, .876, -.06), (.17, .876, -.10), .016, .012, UP, 'flour', 1, .003, taper=.3)      # a needle of bone
    s.basket((.10, .24, -.04), .19, .20, 12)
    s.heap((.10, .30, -.04), .17, .17, .14, 'straw', 5, 10, 3, .03)
    skep(s, (-.42, .24, -.04), .20, .30, 7, 11, 5)
    b.take(s, M)
    turn = math.atan2(M[0, 2], M[2, 2])
    b.stop(M[:3, 3] + UP * .43, (.95, .43, .36), turn)
    f = M[:3, :3] @ v3(.62, .87, -.20) + M[:3, 3]
    candle(b, f, .030, .15)
    b.lamps.append(Lamp(f + UP * .20 + M[:3, 2] * .05, .12, .03))
    # a stool, and sheaves of straw against the wall
    k = M[:3, :3] @ v3(-.12, 0, .62) + M[:3, 3]
    stool(b, k)
    for i, (aa, tilt) in enumerate(((.86, .16), (.98, .10))):
        N = there(aa, 3.40)
        q = Bag(30 + i)
        q.lathe([(.16, .0), (.14, .20), (.075, .50), (.10, .80), (.155, 1.12), (.11, 1.16), (.001, 1.10)], 11, (0, 0, 0), 'straw', .06)
        q.lathe([(.080, .47), (.094, .50), (.080, .53)], 9, (0, 0, 0), 'rope', .02)
        q2 = place((0, 0, 0), 0, -tilt * .8)
        b.take(q, N @ q2)
        b.drum(N[:3, 3] + UP * .55, .16, .55)


def stool(b, at, h=.44):
    at = np.asarray(at, float)
    b.lathe([(.155, h - .045), (.17, h - .03), (.168, h - .005), (.13, h), (.001, h - .012)], 11, at, 'warm', .03)
    for k in range(3):
        a = TAU * k / 3 + .5
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([at + o * .10 + UP * (h - .03), at + o * .19], [.022, .018], 5, 'wood')
    b.drum(at + UP * h / 2, .17, h / 2)


def table(b, r):
    """between bed and door: breakfast"""
    a = 2.56
    at = v3(math.cos(a) * 2.88, 0, math.sin(a) * 2.88)
    b.lathe([(.40, .665), (.425, .68), (.42, .715), (.36, .722), (.001, .720)], 15, at, 'end', .02)
    b.tube([at, at + UP * .30, at + UP * .67], [.20, .13, .16], 9, 'bark', wob=.05)
    b.drum(at + UP * .36, .42, .36)
    y = .722
    b.bowl(at + v3(-.16, y, .10), .10, .06, 'wood')
    b.bowl(at + v3(.12, y, -.17), .085, .055, 'clay')
    glass(b, at + v3(.17, y, .12), .070, .15, r)
    JARS[-1] = JARS[-1][:3] + (.25,)
    b.lathe([(.10, .0), (.125, .035), (.115, .07), (.06, .095), (.001, .10)], 11, at + v3(-.13, y, -.15), 'food1', .06)      # a round loaf
    candle(b, at + v3(.02, y, .0), .026, .13)
    b.lamps.append(Lamp(at + v3(.02, y + .19, .0), .12, .03))
    stool(b, at + v3(.36, 0, -.52), .42)


def corner(b, r):
    """beside the door: what a beekeeper puts on. Broad straw hats with a blue veil, on pegs. And a broom"""
    for i, (a, y) in enumerate(((2.06, 1.66), (2.24, 1.56))):
        M = there(a, 3.585, y)
        s = Bag(40 + i)
        R = (.235, .215)[i]
        s.tube([(0, .02, -.12), (0, .03, .02)], [.018, .014], 5, 'dark')
        # its crown looks into the room, the brim lies at the wall
        s.lathe([(R * .98, .0), (R * 1.02, .020), (R * .74, .050), (R * .50, .062), (R * .47, .130), (R * .30, .172), (.001, .182)], 13, (0, 0, .012), 'straw', .025, None, axis=(0, .10, 1))
        s.lathe([(R * .55, .058), (R * .54, .100), (R * .47, .104)], 13, (0, .003, .012), 'indigo', .01, None, axis=(0, .10, 1))
        x = np.linspace(-1, 1, 9)                                  # the veil hangs down in folds from under it
        G = np.array([[(q * w * R, -h, .028 + .030 * math.sin(q * 8 + i + h * 4) * f) for q in x] for h, w, f in ((R * .30, .92, .2), (R * 1.02, .80, .7), (.34, .74, 1.), (.47 - .03 * i, .84, 1.2))])
        U = np.stack(np.meshgrid(x * R, [0, .16, .30, .44]), -1)
        s.grid(G, U, 'indigo', s.group(), flip=False), s.grid(G, U, 'indigo', s.group(), flip=True)
        b.take(s, M)
    N = there(1.98, 3.50)                                      # the broom leans in its corner
    s = Bag(44)
    s.tube([(0, .42, 0), (.03, 1.42, -.03)], .021, 6, 'wood')
    s.lathe([(.12, .0), (.11, .16), (.05, .38), (.028, .46), (.001, .46)], 9, (0, 0, .02), 'straw', .08, None, (1.2, .5))
    s.lathe([(.056, .34), (.062, .37), (.050, .40)], 9, (0, 0, .02), 'rope', .02, None, (1.2, .6))
    b.take(s, N)
    # a chest under the small window, and on it the hives of last winter, one put over the other
    M = there(4.10, 3.22)
    s = Bag(46)
    for k in range(3):
        s.plank((-.42, .10 + .15 * k, .22), (.42, .10 + .15 * k, .22), .145, .03, (0, 0, 1), 'wood', 2, .006, wob=.08)
    for x in (-.42, .42):
        s.plank((x, .24, -.22), (x, .24, .235), .44, .035, (1, 0, 0), 'wood', 1, .006)
    s.plank((-.47, .485, .0), (.47, .485, .0), .52, .045, UP, 'warm', 3, .012, wob=.06)
    s.plank((.0, .40, .245), (.0, .53, .245), .07, .014, (0, 0, 1), 'iron')
    skep(s, (-.17, .51, .0), .20, .27, 6, 11, 8)
    skep(s, (-.16, .665, .01), .195, .26, 6, 11, 9, lean=(.06, 0))
    skep(s, (.25, .51, .05), .15, .22, 5, 10, 10)
    b.take(s, M)
    b.stop(M[:3, 3] + UP * .26, (.47, .26, .26), math.atan2(M[0, 2], M[2, 2]))
    # over the sheaves a board with cakes of wax and candles that are done
    curved(b, .72, 1.12, 3.40, 3.72, 1.62, .045, 'wood', 6)
    for a in (.80, 1.03):
        q = v3(math.cos(a), 0, math.sin(a))
        b.tube([q * 3.72 + UP * 1.46, q * 3.47 + UP * 1.575], [.026, .020], 5, 'dark')
    for k in range(9):
        a = .90 + .022 * k
        h = .15 + .05 * r.random()
        b.lathe([(.015, 0), (.013, h), (.001, h + .01)], 6, (math.cos(a) * (3.52 + .05 * (k % 2)), 1.62, math.sin(a) * (3.52 + .05 * (k % 2))), 'flour', .02)
    # from the beam: herbs, a lantern
    for x, l, tile in ((-2.75, .34, 'moss'), (-2.42, .42, 'straw'), (-2.12, .36, 'amber'), (.62, .30, 'amber'), (2.45, .40, 'moss'), (2.78, .34, 'straw')):
        herbs(b, trunk(x) - UP * .20, l, tile, int(abs(x) * 10))
    at = trunk(-.98) - UP * .62
    lantern(b, at, 1.15, .40)
    b.lamps.append(Lamp(at, .34, .05))


def herbs(b, at, l, tile, seed):
    """a bunch hung up to dry: every stalk a thin blade of its own, tied with a thread, the leaves low and wide"""
    r = np.random.default_rng(seed)
    at = np.asarray(at, float)
    b.tube([at + UP * .10, at], .004, 3, 'rope', caps=False)
    b.lathe([(.020, -.035), (.026, -.02), (.020, .0)], 6, at, 'rope', .02)
    for k in range(17):
        a = TAU * k / 17 + r.normal() * .2
        o, t = v3(math.cos(a), 0, math.sin(a)), v3(-math.sin(a), 0, math.cos(a))
        fan, h = r.uniform(.03, .125), l * r.uniform(.72, 1.05)
        w = r.uniform(.018, .034)
        p = [at + o * .012 - UP * .01, at + o * fan * .55 - UP * h * .5, at + o * fan - UP * h]
        G = np.array([[p[0] - t * .003, p[0] + t * .003], [p[1] - t * w, p[1] + t * w], [p[2] - t * .004, p[2] + t * .004]])
        U = np.array([[0, 0], [.03, 0], [-.02, h * .5], [.05, h * .5], [.01, h], [.02, h]]).reshape(3, 2, 2) + r.random(2)
        for flip in (False, True):
            b.grid(G, U, (tile, 'straw', 'straw') if k % 4 == 0 else tile, b.group(), flip=flip)


def honey(c):
    """what is in the jars, into the bag of the bees' own tiles"""
    for at, R, h, old in JARS:
        c.lathe([(.86 * R, .0), (R, .02), (R, h * .74), (.80 * R, h * .88)], 9, at, 'syrup', .01)


def cakes(c):
    """clean wax, poured into bowls and turned out: on the board over the sheaves"""
    for a, q0, y, h in ((.77, .080, 0, .05), (.77, .072, .05, .045), (.83, .088, 0, .06)):
        c.lathe([(q0, 0), (q0 * .90, h * .8), (q0 * .78, h), (.001, h)], 9, (math.cos(a) * 3.55, 1.62 + y, math.sin(a) * 3.55), 'wax', .02)


# ------------------------------------------------------------ what the bees have made, in tiles of their own
def combs(b):
    """seven tongues of comb side by side, the longest in the middle. b: a bag whose tiles are HONEY. Returns where it drips from"""
    r = np.random.default_rng(31)
    m = v3(-.20, 0, -.12)
    turn = .42
    X, Z = v3(math.cos(turn), 0, -math.sin(turn)), v3(math.sin(turn), 0, math.cos(turn))
    low = None
    for i, (o, wide, down) in enumerate(((-.82, .34, 4.15), (-.55, .56, 3.36), (-.28, .74, 2.78), (.0, .82, 2.36), (.27, .70, 2.66), (.54, .58, 3.22), (.80, .32, 4.05))):
        n, k = (13, 11) if wide > .5 else (9, 6)
        up = 6.12 - .5 * abs(o) ** 2
        f = np.linspace(0, 1, n)                               # from the top down
        t = np.linspace(-1, 1, k)
        F, T = np.meshgrid(f, t, indexing='ij')
        w = wide * np.sqrt(np.clip(1 - np.clip((F - .30) / .70, 0, 1) ** 2.4, 0, 1)) * (.82 + .18 * np.clip(F / .3, 0, 1))
        w = w * (1 + .06 * np.sin(5 * F + i))
        y = up + (down - up) * F + .05 * np.sin(4 * T + i) * F
        wave = .055 * np.sin(3.2 * F + i) + .045 * np.sin(2.6 * T * wide * 2 + i * 1.7 + F)
        thick = (.075 + .012 * np.sin(6 * F + 3 * T + i)) * np.sqrt(np.clip(1 - np.abs(T) ** 5, 0, 1)) * np.sqrt(np.clip(1 - np.clip((F - .8) / .2, 0, 1) ** 3, 0, 1))
        side = m + X * (o + wave)[..., None] + Z * (T * w)[..., None] + UP * y[..., None]
        P = [side + X * (sg * (thick + .004))[..., None] for sg in (-1, 1)]
        U = np.stack([T * w, -y], -1) + r.random(2)
        g = b.group()
        old = np.clip(1.15 - F * 1.35 + .35 * SOFT(side, .5), 0, 1)        # dark and empty high up
        cap = np.clip(1.5 * np.exp(-((F - .52) / .20) ** 2) - .45 + .5 * SOFT(side + 7, .35), 0, 1)
        for q, sg in zip(P, (-1, 1)):
            a, c = len(b.p), None
            b.grid(q, U, ('honey', 'capped', 'empty'), g, flip=sg > 0)
            idx = np.arange(n * k).reshape(n, k)
            quads = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
            tr = quads[:, [0, 2, 1, 0, 3, 2] if sg > 0 else [0, 1, 2, 0, 2, 3]].reshape(-1, 3)
            B = np.stack([cap, old], -1).reshape(-1, 2)[tr]
            area = np.linalg.norm(np.cross(q.reshape(-1, 3)[tr][:, 1] - q.reshape(-1, 3)[tr][:, 0], q.reshape(-1, 3)[tr][:, 2] - q.reshape(-1, 3)[tr][:, 0]), axis=1) > 1e-9
            b.b[a] = B[area]
        if low is None or down < low[1]:
            low = (side[-1].mean(0), down)
    drip = low[0]
    # the drop that never quite falls: threads of honey under the longest tongue
    for d, l in ((v3(0, 0, 0), .16), (v3(.02, .02, .13), .08), (v3(-.01, .015, -.11), .06)):
        b.lathe([(.001, -l - .012), (.013, -l), (.010, -l + .018), (.004, -l * .6), (.007, -.01), (.018, .03)], 6, drip + d, 'syrup', 0)
    b.mark('drip', drip - UP * .17)
    return drip


def pot(b, c, drip):
    """the pot under it: b takes what is made of copper and stone, c the honey"""
    x, z = drip[0], drip[2]
    b.lathe([(.26, .10), (.40, .16), (.47, .32), (.45, .50), (.43, .55), (.475, .575), (.47, .59), (.42, .575), (.42, .45), (.001, .40)], 17, (x, 0, z), 'copper', .008)
    r = np.random.default_rng(3)
    for k in range(5):
        a = TAU * k / 5 + .4
        e = np.array([(math.cos(q) * .15, math.sin(q) * .11) for q in np.linspace(0, TAU, 8)[:-1]]) * r.uniform(.85, 1.15, (7, 1))
        t = a + math.pi / 2
        e = e @ np.array([[math.cos(t), math.sin(t)], [-math.sin(t), math.cos(t)]]) + [x + math.cos(a) * .33, z + math.sin(a) * .33]
        b.slab(e, -.03, .15 + .02 * r.random(), 'fieldstone', bev=.03)
    c.lathe([(.421, .500), (.3, .502), (.15, .506), (.001, .512)], 16, (x, 0, z), 'syrup', 0)
    for s in (-1, 1):                                          # two rings to lift it by. Nobody has, for years
        t = np.linspace(-.35, math.pi + .35, 8)
        b.tube(np.stack([x + s * (.465 + np.sin(t) * .075), .46 - .03 * np.sin(t), z + np.cos(t) * .085], 1), .013, 5, 'iron')
    b.tube([(x + .24, .47, z + .08), (x + .50, .86, z + .17)], [.020, .014], 6, 'wood')                    # a ladle leans in it
    # what has run over the rim
    for a, l in ((.3, .22), (2.2, .13), (3.9, .30), (5.0, .16)):
        o = v3(math.cos(a), 0, math.sin(a))
        s = np.cross(o, UP)
        p = [(.462, .590), (.482, .572), (.478, .55), (.480, .55 - l * .5), (.484, .55 - l)]
        w = [.030, .032, .020, .014, .017]
        p = [(q + (.0 if j < 3 else np.interp(h, [.16, .32, .50], [-.075, .0, -.026])), h) for j, (q, h) in enumerate(p)]
        G = np.array([[v3(x, h, z) + o * (q + .006) + s * d * e for d in (1, -1)] for (q, h), e in zip(p, w)])
        c.grid(G, np.stack(np.meshgrid([0, .05], [0, .03, .06, .15, .25]), -1), 'syrup', c.group(), flip=False)
    b.drum((x, .30, z), .49, .30)
    b.mark('pot', (x, .512, z))


def wheel():
    """a hoop that hangs from the beam with candles by their wicks, two on a thread, so that they cool. It is a thing of its own: it swings when somebody walks by"""
    b = Bag(50)
    n = 14
    a = np.linspace(0, TAU, n + 1)[:-1]
    b.ring(np.stack([np.cos(a) * .33, 0 * a - .42, np.sin(a) * .33], 1), .016, 5, 'warm')
    for k in range(3):
        w = TAU * k / 3 + .2
        b.tube([(math.cos(w) * .33, -.42, math.sin(w) * .33), (0, -.06, 0)], .005, 4, 'rope', caps=False)
    b.tube([(0, -.06, 0), (0, .02, 0)], .007, 4, 'rope', caps=False)
    r = np.random.default_rng(2)
    for k in range(11):
        w = TAU * k / 11 + .1
        o = v3(math.cos(w), 0, math.sin(w))
        for s in (-1, 1):
            l = .17 + .03 * r.random()
            p = o * (.33 + .030 * s) - UP * (.47 + .02 * r.random())
            b.tube([o * (.33 + .017 * s) - UP * .42, p], .003, 3, 'rope', caps=False)
            b.lathe([(.001, -l), (.013, -l + .008), (.0125, -l * .5), (.009, -.01), (.001, .0)], 6, p, 'flour', .03)
    return b

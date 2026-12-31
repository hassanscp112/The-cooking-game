"""The bridge keeper's house from the inside: below, the workshop where the lanterns of the road are mended, and dozens of them under the beams, every one with a little hood of straw;
up the stairs, under the big hood, a chamber with a seat in the window over the road, the winch that lets the great lantern down, and a bed that is a lantern itself.
Metres in the house's own frame, measures and roof from tools/art/village/keeper_form.py. Out comes game/village/keeper/keeper.glb, and game/shops/keeper.json for
what stands in the way (village_land.gd reads that) and for keeper.gd.
python inside_keeper.py [--quick]"""
import json
import math
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
sys.path.append(os.path.join(HERE, '..', 'art', 'village'))
import keeper_form as form
from hand import SOFT, TAU, UP, Bag, place, step, unit, v3
from keeper_form import BU, D, F, JET, M, OPEN, W, WU
from light import Door, Lamp
from parts import stones, wall
from tiles import NAMES

OUT = os.path.join(HERE, '..', '..', 'game', 'village', 'keeper')
CEIL = M['walls_high'] + .06                                   # under the boards of the upper floor
XU, ZB, ZF = WU - .22, -(BU - .22), JET - .22                   # the upper room's walls, inside
ST = M['stairs']
SX0, SX1 = ST['x']
WELL = M['well']
RUN, RISE = (ST['from'] - ST['to']) / ST['steps'], F / ST['steps']
stair = lambda z: float(np.clip((ST['from'] - z) / (ST['from'] - ST['to']) * F, 0, F))


class Home(Bag):
    def __init__(self):
        super().__init__(31)
        self.lamps, self.doors, self.fine, self.lit, self.hooks = [], [], [], [], []


# ------------------------------------------------------------ lanterns
def straw_hat(b, at, r, h, flop=(.0, .0), n=7, tile='straw', thick=.012):
    """the little hood a lantern wears: its brim ragged, its tip flopped over"""
    at = np.asarray(at, float)
    t = b.r.random() * TAU
    an = np.linspace(0, TAU, n + 1) + t
    rag = 1 + (b.r.random(n + 1) - .5) * .16
    rag[-1] = rag[0]
    rows = [(.80, .06, 0), (1.0, -.05, 0), (.98, .06, 0), (.62, .42, .05), (.26, .80, .35), (.07, 1.0, 1.)]
    P = np.array([[at + v3(math.cos(a) * r * f * (q if i < 4 else 1) + flop[0] * k, h * y - (.10 * h * (q - 1) / .08 if i == 1 else 0), -math.sin(a) * r * f * (q if i < 4 else 1) + flop[1] * k) for a, q in zip(an, rag)] for i, (f, y, k) in enumerate(rows)])
    U = np.stack([np.repeat(((an - t) / TAU * max(.5, round(r * TAU * 4) / 4))[None], 6, 0), np.repeat(-np.array([.1, 0, .05, .45, .85, 1.1])[:, None] * h * 1.3, n + 1, 1)], -1) + b.r.random(2)
    b.grid(P, U, tile, b.group())


def light(b, at, size=1., rope=None, lit=0., tile='iron', hat=True, kind=0):
    """a lantern: horn between two plates and three thin uprights, under a hood of straw. at: the flame. rope: up to where it hangs. kind: slim, round or squat"""
    at, s = np.asarray(at, float), size
    w, h = ((.060, .085), (.078, .070), (.092, .055))[kind]
    w, h = w * s, h * s
    b.lathe([(w * .72, -h), (w, -h * .10), (w * .66, h)], 7, at, 'horn', 0, .3)
    b.lathe([(.001, -h - .030 * s), (w * .9, -h - .026 * s), (w * 1.12, -h - .004 * s), (.7 * w, -h + .004)], 7, at, tile, 0, .3)
    for k in range(3):
        a = .3 + TAU * (k + .5) / 3
        o = v3(math.cos(a), 0, -math.sin(a)) * w * 1.10
        b.tube([at + o - UP * h * 1.05, at + o + UP * h * 1.1], .0055 * s, 3, tile, caps=False)
    f = b.r.uniform(0, TAU)
    if hat:
        straw_hat(b, at + UP * h * 1.02, w * 1.75, .150 * s, (.045 * s * math.cos(f), .045 * s * math.sin(f)))
    top = at + UP * (h * 1.02 + (.13 if hat else .03) * s)
    if rope is not None:
        b.tube([top, v3(top[0], rope, top[2])], .006, 3, 'rope', caps=False)
        b.hooks.append((top[0], top[2], w * 2.1 + .05 * s, at[1] - h - .04 * s, rope))
    if lit:
        b.lit.append(at)
        b.lamps.append(Lamp(at, lit))


# ------------------------------------------------------------ the ground floor
def hearth(b):
    """stones up both sides, a long one over them, and above that a breast that leans back into the wall. The fire has burned low, a kettle hangs over it"""
    x, _, z = M['hearth']
    half, out, high = .52, .42, .98
    r = np.random.default_rng(8)
    for s in (-1, 1):
        y, k = -.02, 0
        while y < high - .02:
            h = min(r.uniform(.20, .30), high - y)
            w = (.34, .26)[k % 2] * r.uniform(.95, 1.1)
            b.box((x + out / 2 - .05, y + h / 2, z + s * (half + w / 2)), (out / 2 + .05 + r.uniform(-.015, .02), h / 2 - .006, w / 2), 'fieldstone', 0, .03, .03)
            y, k = y + h, k + 1
    b.box((x + out / 2, high + .11, z), (out / 2 + .06, .115, half + .33), 'slab', 0, .03, .03, along=2)
    b.plank((x + out / 2 + .03, high + .262, z - half - .42), (x + out / 2 + .03, high + .262, z + half + .42), out + .20, .065, UP, 'warm', 3, .012, 0, .05)      # the shelf over it
    P = np.array([[(x - .02, y, z - w), (x + o, y, z - w * .97), (x + o, y, z + w * .97), (x - .02, y, z + w)] for y, w, o in ((high + .28, half + .26, out - .03), (1.75, half + .10, out - .12), (2.30, half - .06, out - .17), (CEIL + .02, half - .12, out - .18))])
    U = np.stack(np.meshgrid([0, .4, 1.5, 1.9], [0, -.5, -1.0, -1.5]), -1)
    b.grid(P, U, 'fieldstone', flip=True)
    # the hole behind: goes far into the wall, black with soot
    xb = x - .33
    q = lambda *c: [np.array(c, float)]
    b.quads(q((xb, 0, z + half), (xb, 0, z - half), (xb, high, z - half), (xb, high, z + half)), [[(0, 0), (1, 0), (1, -1), (0, -1)]], 'coal')
    for s in (-1, 1):
        b.quads(q((xb, 0, z + s * half), (x + .02, 0, z + s * half), (x + .02, high, z + s * half), (xb, high, z + s * half)), [[(0, 0), (.5, 0), (.5, -1), (0, -1)]], 'coal', flip=s > 0)
    b.quads(q((xb, high, z - half), (x + .1, high, z - half), (x + .1, high, z + half), (xb, high, z + half)), [[(0, 0), (.5, 0), (.5, 1), (0, 1)]], 'coal', flip=True)
    b.slab([(xb, z - half), (x + .1, z - half), (x + .1, z + half), (xb, z + half)], -.03, .035, 'slab')
    b.slab([(x + .05, z - half - .34), (x + out + .34, z - half - .28), (x + out + .37, z + half + .26), (x + .05, z + half + .36)], -.03, .05, 'slab', bev=.02, dip=.012)      # its hearthstone, worn
    c = v3(x - .05, .05, z)
    b.heap(c, .26, .34, .10, 'coal', 4, 14, 4, .05)
    for a, l, y, t in ((.35, .30, .10, .0), (1.9, .27, .12, .1), (2.8, .26, .17, .0)):
        o = v3(math.cos(a), 0, math.sin(a)) * l
        b.tube([c + UP * y - o + UP * t * .5, c + UP * (y + .02), c + UP * (y + t) + o], [.05, .055, .045], 7, 'bark', wob=.1)
    b.mark('embers', c + UP * .08), b.mark('fire', c + UP * .13)
    b.lamps.append(Lamp(c + v3(.10, .26, 0), .85, .12, 'ember'))
    # an arm of iron with a kettle on it
    a, t = v3(x + .05, .84, z + half - .04), v3(x - .08, .84, z + .02)
    b.tube([a - UP * .5, a + UP * .04], .013, 5, 'iron'), b.tube([a, (a + t) / 2 + UP * .015, t], .011, 4, 'iron')
    b.tube([t, t - UP * .10, t - UP * .16 + v3(0, 0, .02)], .007, 4, 'iron')
    k = t - UP * .42
    b.lathe([(.06, 0), (.115, .03), (.125, .10), (.09, .17), (.045, .19), (.04, .21), (.001, .225)], 11, k, 'copper', .02)
    b.tube(b.bend([k + v3(.0, .06, -.11), k + v3(0, .12, -.18), k + v3(0, .19, -.20)], 3), [.022] * 3 + [.014] * 4, 5, 'copper')
    b.tube(b.bend([k + v3(0, .15, -.09), k + v3(0, .27, 0), k + v3(0, .15, .09)], 4), .007, 4, 'iron')
    b.stop((x + out / 2, .7, z - half - .17), (out / 2, .7, .18)), b.stop((x + out / 2, .7, z + half + .17), (out / 2, .7, .18)), b.stop((x + .05, .40, z), (.20, .40, half))
    # on the shelf: jugs, a tin of wicks, a sleeping stone with a string round it
    y = high + .296
    for dz, what in ((-.78, 0), (-.52, 1), (-.22, 2), (.10, 3), (.44, 4), (.74, 5)):
        p = v3(x + out * .5, y, z + dz)
        if what in (0, 4):
            b.jar(p, .085 - .004 * what, .20 + .01 * what, ('clay', '', '', '', 'clay')[what], 10, lid='wood' if what else 'linen')
        elif what == 1:
            b.bowl(p, .10, .06, 'copper', 11), b.heap(p + UP * .035, .08, .08, .02, 'linen', 5, 9, 2, .012)
        elif what == 2:
            light(b, p + UP * .118, 1.05, None, .55, kind=1)
        elif what == 3:
            for j in range(4):
                b.tube([p + v3(.02 * (j % 2), .02 + .036 * (j // 2), -.10 + .01 * j), p + v3(.02 * (j % 2), .02 + .036 * (j // 2), .10 + .01 * j)], .018, 6, 'linen')
        else:
            b.lathe([(.05, 0), (.052, .09), (.044, .09), (.040, .01), (.001, .01)], 9, p, 'wood', .02), b.tube(b.bend([p + v3(0, .075, .05), p + v3(0, .06, .085), p + v3(0, .02, .052)], 3), .008, 4, 'wood')


def ceiling(b):
    """boards of the upper floor on eight beams that all run the same way, dark from the smoke of so many wicks"""
    r = np.random.default_rng(12)
    hole = lambda x, z: WELL['x'][0] < x and WELL['z'][0] < z < WELL['z'][1]
    x = -W - .02
    while x < W:                                                # seen from below
        w = min(r.uniform(.20, .30), W + .02 - x)
        if x < WELL['x'][0] < x + w:
            w = WELL['x'][0] - x
        m = x + w / 2
        for a, c in ([(-D - .02, WELL['z'][0]), (WELL['z'][1], D + .02)] if m > WELL['x'][0] else [(-D - .02, D + .02)]):
            y = CEIL + .025 + r.uniform(0, .008)
            u = r.random(2)
            b.quads([[(x + .003, y, a), (x + w - .003, y, a), (x + w - .003, y, c), (x + .003, y, c)]], [[(u[0], u[1]), (u[0] + w, u[1]), (u[0] + w, u[1] + c - a), (u[0], u[1] + c - a)]], 'wood')
        x += w
    b.beams = [-2.72, -2.08, -1.42, -.72, -.02, .68, 1.36, 2.02, 2.68]
    for i, z in enumerate(b.beams):
        end = WELL['x'][0] - .02 if WELL['z'][0] - .06 < z < WELL['z'][1] + .06 else W + .05
        b.plank((-W - .05, CEIL - .075, z), (end, CEIL - .075, z + r.uniform(-.02, .02)), .15, .19, UP, 'dark', 4, .022, -.012, .12)
    b.plank((WELL['x'][0] - .04, CEIL - .03, WELL['z'][0] - .05), (WELL['x'][0] - .04, CEIL - .03, WELL['z'][1] + .05), .13, .26, UP, 'dark', 3, .02, 0, .08)      # along the well


def stairs(b):
    """half a log for every step, hollow in the middle from many feet, and what is kept below them"""
    r = np.random.default_rng(14)
    n = ST['steps']
    for i in range(n):
        y, z = RISE * (i + 1), ST['from'] - RUN * (i + .5)
        if i < n - 1:
            b.plank((SX0 - .03, y - .035, z), (SX1 + .03, y - .035, z), RUN + .045, .07, UP, 'warm', 2, .014, -.010, .05)
        b.quads([[(SX0 + .03, y - RISE - .01, z + RUN / 2 - .02), (SX1, y - RISE - .01, z + RUN / 2 - .02), (SX1, y - .05, z + RUN / 2 - .02), (SX0 + .03, y - .05, z + RUN / 2 - .02)]], [[(i * .3, 0), (i * .3, 1.05), (i * .3 + .2, 1.05), (i * .3 + .2, 0)]], 'dark')
        b.quads([[(SX1, y - RISE - .03, z - RUN / 2 - .02), (SX0 + .03, y - RISE - .03, z - RUN / 2 - .02), (SX0 + .03, y - .05, z - RUN / 2 - .02), (SX1, y - .05, z - RUN / 2 - .02)]], [[(0, 0), (0, 1.05), (.2, 1.05), (.2, 0)]], 'dark') if i > 4 else None
    a, c = v3(SX0 - .02, -.02, ST['from'] + .02), v3(SX0 - .02, F - .10, ST['to'] + .06)
    b.plank(a + UP * .02, c + UP * .00, .30, .055, (1, 0, 0), 'dark', 5, .015, 0, .05)      # its string
    # a rail for the hand, from the foot to the upper floor: a branch as it grew
    g0, g1 = v3(SX0 - .02, .92, ST['from'] - .05), v3(SX0 - .02, F - .30, ST['to'] + 1.30)
    b.plank(v3(SX0 - .02, 0, ST['from'] - .02), v3(SX0 - .02, 1.05, ST['from'] - .02), .085, .085, (0, 0, 1), 'dark', 2, .015, .01, .1)
    line = b.bend([v3(SX0 - .02, 1.0, ST['from'] - .02), v3(SX0 - .035, 1.55, 1.25), v3(SX0 - .015, 2.02, .62), v3(SX0 - .02, 2.42, .16)], 4)
    b.tube(line, np.linspace(.030, .024, len(line)), 6, 'warm', wob=.05)
    for z in (1.36, .72):
        y = stair(z)
        b.tube([v3(SX0 - .02, y + .02, z), v3(SX0 - .025, y + .93, z)], .018, 5, 'warm', caps=False)
    b.stop((SX0 - .02, .55, 1.3), (.05, .55, .70)), b.stop((SX0 - .02, 1.4, -.2), (.05, 1.4, 1.35))
    # below them: barrels of oil, bundles of straw for the hoods, a chest, a cat's old basket
    zc = ST['to'] + .30
    b.barrel((2.05, .24, -1.18), .24, .60, 12, 'wood', open_=False), b.barrel((1.98, .24, -.55), .22, .55, 12, 'grey', open_=False)
    for x in (1.80, 2.30):
        b.plank((x, .12, -1.55), (x, .12, -.20), .09, .24, UP, 'dark', wob=.08)
    b.tube([v3(1.83, .30, -.55), v3(1.70, .29, -.55)], [.022, .018], 6, 'copper'), b.tube([v3(1.74, .27, -.55), v3(1.74, .35, -.55)], .010, 4, 'copper')
    b.bowl((1.66, .0, -.55), .12, .07, 'clay', 11)
    for k, (z, y, l) in enumerate(((.10, .09, .9), (.28, .10, .85), (.18, .25, .8))):
        q = v3(2.0, y, z)
        b.tube([q - v3(l / 2, 0, .02), q - v3(l / 4, 0, 0), q, q + v3(l / 4, 0, 0), q + v3(l / 2, .01, .03)], [.105, .085, .062, .085, .11], 8, 'straw', wob=.08)
        b.ring([q + v3(.0, math.cos(t) * .064, math.sin(t) * .064) for t in np.linspace(0, TAU, 7)[:-1]], .009, 3, 'rope')
    b.crate((1.98, .0, .72), (.34, .17, .20), 0, 0, 'grey', straw=False)
    for k in range(7):
        b.lathe([(.001, 0), (.045, .004), (.050, .05), (.001, .055)], 7, (1.76 + .10 * (k % 5), .03 + .055 * (k // 5), .66 + .10 * (k % 2)), 'horn', .02)
    # on the wall over the barrels: hoops for lanterns, from big to small, a sickle for the straw, a coil of cord. In the corner straw as long as it grew
    for k, (z, y, rr) in enumerate(((-2.62, 1.62, .27), (-2.05, 1.72, .20), (-1.62, 1.66, .15), (-1.28, 1.74, .11))):
        q = v3(W - .045, y, z)
        for j in range(2 + (k == 0)):
            b.ring([q + v3(-.018 * j, math.cos(t) * (rr - .02 * j) - rr, math.sin(t) * (rr - .02 * j)) for t in np.linspace(0, TAU, 15)[:-1]], .009, 4, ('iron', 'rust')[(k + j) % 2])
        b.tube([q + v3(.05, .0, 0), q + v3(-.06, .02, 0)], .011, 5, 'dark')
    for k in range(6):
        a = v3(2.32 - .15 * (k % 3), .0, -2.86 + .16 * (k // 3) + .05 * (k % 2))
        h = r.uniform(1.25, 1.6)
        b.tube([a, a + v3(.03, h * .32, -.02), a + v3(.06, h * .7, -.05), a + v3(.08, h, -.06)], [.085, .055, .075, .12], 7, 'straw', wob=.10)
        b.ring([a + v3(.03 + math.cos(t) * .062, h * .32, math.sin(t) * .062 - .02) for t in np.linspace(0, TAU, 8)[:-1]], .009, 3)
    b.stop((2.18, .6, -2.80), (.30, .6, .26))
    b.stop((2.0, .7, -.9), (.5, .7, .78)), b.stop((2.0, .3, .35), (.5, .3, .62))
    b.stop((2.0, .16, 1.20), (.5, .16, .28))


def bench(b):
    """the bench under the back window: a lantern lies open on it, its horn beside it"""
    z, x0, x1, y = -D + .36, -1.62, 1.18, .90
    b.plank((x0, y - .035, z), (x1, y - .035, z), .68, .075, UP, 'warm', 5, .018, -.012, .05)
    for x in (x0 + .12, x1 - .12):
        for s in (-1, 1):
            b.plank((x, 0, z + s * .25), (x, y - .06, z + s * .24), .10, .10, (0, 0, 1), 'dark', 1, .015, 0, .08)
    b.plank((x0 + .14, .20, z), (x1 - .14, .20, z), .52, .04, UP, 'grey', 3, .008, -.01, .05)
    b.stop(((x0 + x1) / 2, y / 2, z), ((x1 - x0) / 2, y / 2, .35))
    # below: a basket of cut straw, a crate of horn, jars
    b.basket((-1.15, .22, z + .02), .22, .26, 12, flare=1.15), b.heap((-1.15, .40, z + .02), .19, .19, .10, 'straw', 2, 11, 3, .04)
    b.crate((-.45, .22, z + .02), (.28, .16, .20), 0, 0, 'wood'), b.heap((-.45, .30, z + .02), .22, .15, .07, 'wool', 4, 10, 3, .03)
    b.jar((.12, .22, z), .13, .32, 'clay', 11, lid='linen', ears=2), b.jar((.44, .22, z + .04), .11, .26, 'clay', 11, lid='wood'), b.jar((.76, .22, z - .04), .12, .36, 'glaze', 11, lid='wood')
    # above: the patient
    p = v3(-.12, y + .035, z + .06)
    c = p + v3(-.02, .07, 0)
    b.lathe([(.001, 0), (.12, .004), (.13, .03), (.10, .04), (.001, .042)], 9, p + v3(-.28, 0, -.02), 'iron', .01)
    for k in range(3):
        a = TAU * k / 3 + .4
        q = p + v3(-.28, .03, -.02) + v3(math.cos(a), 0, math.sin(a)) * .11
        b.tube([q, q + v3(.01 * k, .24, .0)], .008, 4, 'iron')
    b.lathe([(.001, .0), (.05, .004), (.055, .03), (.03, .05), (.012, .055), (.012, .09)], 8, p + v3(-.28, .045, -.02), 'copper', .01)
    straw_hat(b, p + v3(.10, .02, .12), .17, .20, (.05, .04), 10)
    for k, (dx, dz, w) in enumerate(((.34, -.05, .16), (.42, .04, .14), (.36, .11, .12))):     # panes of horn, thin and bent
        q = p + v3(dx, .004 + .006 * k, dz)
        t = .5 * k
        X, Z = v3(math.cos(t), 0, math.sin(t)) * w / 2, v3(-math.sin(t), 0, math.cos(t)) * .10
        s = np.linspace(-1, 1, 5)
        P = np.array([[q + X * a + Z * e + UP * .02 * (1 - a * a) for a in s] for e in (1, -1)])
        b.grid(P, np.stack(np.meshgrid(s * w / 2, [0, .2]), -1), 'horn', b.group())
    for k, (a, l, t) in enumerate((((.60, .06), (.86, .10), 'iron'), ((.62, .16), (.84, .20), 'iron'), ((.64, -.10), (.80, -.16), 'warm'))):      # shears, an awl, a small hammer
        A, L = p + v3(a[0], .012, a[1]), p + v3(l[0], .012, l[1])
        b.tube([A, L], [.011, .006], 5, t), b.tube([A, A - (L - A) * .55], [.013, .016], 5, 'wood')
    A = p + v3(.66, .02, -.12)
    b.box(A, (.035, .018, .016), 'iron', .4)
    b.bowl(p + v3(-.72, 0, .08), .11, .06, 'wood', 11), b.heap(p + v3(-.72, .03, .08), .09, .09, .03, 'linen', 9, 9, 2, .02)
    b.jar(p + v3(-1.10, 0, -.06), .07, .20, 'copper', 10, neck=.4, mouth=.35, ears=1, turn=1.2)
    b.lathe([(.05, 0), (.055, .02), (.02, .03), (.018, .12), (.05, .13), (.045, .14), (.001, .14)], 8, p + v3(-.94, 0, .16), 'iron', .01)
    b.lathe([(.022, 0), (.020, .10), (.001, .105)], 7, p + v3(-.94, .14, .16), 'linen', .06)
    light(b, p + v3(1.12, .155, -.05), 1.25, None, .75, kind=0)
    b.mark('work', p + v3(-.1, 0, .1), 180)
    # a stool with three legs before it, pushed back a little
    s = v3(-.30, 0, z + .80)
    b.lathe([(.001, .43), (.17, .43), (.185, .45), (.18, .475), (.001, .468)], 11, s, 'warm', .03)
    for k in range(3):
        a = TAU * k / 3 + .6
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([s + o * .10 + UP * .43, s + o * .19], [.020, .016], 5, 'wood', caps=False)
    b.drum((s[0], .24, s[2]), .17, .24)
    b.mark('keeper', (-.30, 0, z + .80), 180)
    # tools on the wall to both sides of the window, each on its own nail
    zz = -D + .03
    for k, (x, y0, l, t, bl) in enumerate(((-1.52, 1.72, .30, 'warm', 'iron'), (-1.30, 1.80, .24, 'wood', 'copper'), (-1.08, 1.70, .34, 'warm', 'iron'), (.86, 1.78, .28, 'wood', 'iron'), (1.08, 1.70, .36, 'warm', 'copper'))):
        q = v3(x, y0, zz + .02)
        b.tube([q + v3(0, .02, -.03), q + v3(0, .03, .03)], .008, 4, 'iron')
        b.tube([q, q - UP * l * .55], [.014, .012], 5, t)
        if k % 2:
            b.lathe([(.012, 0), (.045, -.03), (.05, -.09), (.03, -.13), (.001, -.135)][::-1], 7, q - UP * l * .5, bl, .01, squash=(1, .35))
        else:
            b.plank(q - UP * l * .52, q - UP * l, .035, .010, (0, 0, 1), bl, taper=.5, wob=.04)


def pebbles(b):
    """shelves on the left wall: a jar for every year and in it a pebble for everybody who came over the bridge. The newest stands by the door and is not full"""
    x = -W
    r = np.random.default_rng(23)
    for k, y in enumerate((.62, 1.02, 1.42, 1.80)):
        b.plank((x + .145, y, .42), (x + .145, y, 2.02), .29, .036, UP, 'warm', 3, .006, -.012, .05)
        for z in (.62, 1.80):
            b.plank((x + .02, y - .17, z), (x + .23, y - .02, z), .045, .035, UP, 'dark')
        z = .56
        while z < 1.95:
            rr = r.uniform(.065, .095)
            h = r.uniform(.17, .26) if k < 3 else r.uniform(.15, .20)
            if z + rr > 1.97:
                break
            full = r.random() < .8
            q = v3(x + .15 + r.uniform(-.01, .02), y + .018, z + rr)
            t = ('clay', 'clay', 'horn', 'horn', 'horn', 'horn', 'glaze')[int(r.integers(7))]
            if t == 'horn':                                      # one sees what is in it: grey and brown stones to the brim
                b.lathe([(rr * .8, 0), (rr * .95, .015), (rr, h * .7), (rr * .82, h * .86), (rr * .88, h * .92), (.001, h * .93)], 9, q, 'flag' if r.random() < .6 else 'mud', .06)
                b.lathe([(rr * .9, h * .90), (rr * .97, h * .94), (rr * .90, h * 1.0), (.001, h * 1.03)], 9, q, 'linen', .05)
                b.ring([q + v3(math.cos(a) * rr * .90, h * .87, math.sin(a) * rr * .90) for a in np.linspace(0, TAU, 9)[:-1]], .006, 3, 'rope')
            else:
                b.jar(q, rr, h, t, 9, .62, .70, lid=('wood', 'linen')[int(r.integers(2))])
            z += 2 * rr + r.uniform(.02, .05)
    b.stop((x + .15, .95, 1.22), (.16, .95, .82))
    # below them sacks and a pail
    b.sack((x + .27, 0, .72), .20, .38, 'mud', .06, 3, 'sack', 1., None, slump=(.05, .02))
    b.basket((x + .26, 0, 1.24), .21, .22, 12, flare=1.12), b.heap((x + .26, .14, 1.24), .18, .18, .06, 'flag', 6, 12, 3, .05)
    b.barrel((x + .25, 0, 1.74), .18, .32, 11, 'wood', open_=True, belly=1.04)
    # the bowl by the window: whoever passes takes a pebble from the road and lays it in here
    q = v3(.80, .985, D - .20)
    b.plank((.22, .955, D - .17), (1.38, .955, D - .17), .36, .05, UP, 'warm', 2, .012, 0, .04)
    b.bowl(q, .17, .085, 'copper', 13), b.heap(q + UP * .04, .14, .14, .035, 'flag', 3, 11, 3, .035)
    for k in range(9):
        a, d = k * 2.4, .03 + .011 * k
        b.lathe([(.001, 0), (.020, .008), (.018, .020), (.001, .026)], 6, q + v3(math.cos(a) * d, .070 - .1 * d, math.sin(a) * d), ('flag', 'slab', 'mud', 'rust')[k % 4], .12, squash=(1.2, .9))
    b.mark('pebbles', q + UP * .09)
    b.stop((.80, .5, D - .17), (.60, .5, .18))
    b.jar((.42, .98, D - .18), .07, .17, 'copper', 9), b.jar((1.22, .98, D - .20), .055, .13, 'glaze', 9, lid='wood')


def workshop(b):
    r = np.random.default_rng(17)
    d = OPEN['front'][0]
    holes = [(W - o['to'], W - o['from'], o['low'], o['high']) for o in OPEN['front']]
    wall(b, (-W, 0, -D), (1, 0, 0), 2 * W, CEIL, 'plaster', [(o['from'] + W, o['to'] + W, o['low'], o['high']) for o in OPEN['back']], bulge=.03, seed=1)
    wall(b, (W, 0, -D), (0, 0, 1), 2 * D, CEIL, 'plaster', bulge=.02, seed=2)
    hz = M['hearth'][2]
    wall(b, (-W, 0, D), (0, 0, -1), 2 * D, CEIL, 'plaster', [(D - hz - .53, D - hz + .53, -.1, .98)], bulge=.03, seed=3)
    wall(b, (W, 0, D), (-1, 0, 0), 2 * W, CEIL, 'plaster', holes, bulge=.03, seed=4)
    dirt = lambda p, f, t: (.85 * step(.34, .02, p[:, 1] + .12 * SOFT(p, .5) + .05 * SOFT(p, .14)) * (np.abs(f[:, 1]) < .5),
                           .9 * step(.95, .15, np.hypot(p[:, 2] - hz, (p[:, 1] - 1.5) * .7) + .25 * SOFT(p, .4)) * (p[:, 0] < -W + .1) * (p[:, 1] > .9))
    b.soil(dirt, 'mud', 'coal')
    b.quads([[(-W, -.03, D), (W, -.03, D), (W, -.03, -D), (-W, -.03, -D)]], [[(-W, D), (W, D), (W, -D), (-W, -D)]], 'mud')
    stones(b, -W, W, -D, D + .02, .62, 'flag', 5, .03, 0., .05, .015, rows=False, uneven=.006)
    a, c = d['from'], d['to']
    b.slab([(a, D - .02), (c, D - .02), (c, D + .42), (a, D + .42)], -.05, .012, 'slab', dip=.012)      # the doorstep
    ceiling(b), hearth(b), bench(b), stairs(b), pebbles(b)
    # ---- the lanterns under the beams: where one walks they hang high, over bench and window lower
    k = 0
    lit = {(1, 2): .55, (4, 4): .95, (6, 1): .85, (7, 5): .5}
    for i, z in enumerate(b.beams):
        end = WELL['x'][0] - .16 if WELL['z'][0] - .1 < z < WELL['z'][1] + .1 else W - .25
        xs = np.arange(-W + .30 + .24 * (i % 2), end, .50)
        for j, x in enumerate(xs):
            if r.random() < .16 and (i, j) not in lit:
                continue
            if x < -W + .75 and abs(z - hz) < .8:                # not into the chimney
                continue
            if z > 1.9 and x > 1.3 or (z > 1.0 and x > SX0 - .2):   # over the foot of the stairs
                continue
            s = r.uniform(.85, 1.25)
            low = z < -2.0 and x < 1.2
            y = CEIL - .17 - .19 * s - (r.uniform(.18, .42) if low else r.uniform(.0, .10))
            light(b, (x + r.uniform(-.04, .04), y, z + r.uniform(-.02, .02)), s, CEIL - .12, lit.get((i, j), 0.), ('iron', 'copper', 'iron', 'rust')[k % 4], kind=int(r.integers(3)))
            k += 1
    b.hung = k
    # ---- a rug before the hearth, a chair of bent branches with a fleece on it, a basket of wool beside it
    rug(b, (-.62, .004, .38), .78, .56, .12)
    chair(b, (-1.28, 0, .62), math.radians(205))
    b.basket((-.86, 0, 1.12), .17, .17, 11, flare=1.12)
    for q, t in ((v3(-.90, .15, 1.09), 'wool'), (v3(-.80, .15, 1.17), 'indigo'), (v3(-.87, .22, 1.16), 'linen')):
        b.lathe([(.001, -.06), (.05, -.035), (.062, 0), (.048, .04), (.001, .06)], 8, q, t, .03)
    b.drum((-.86, .1, 1.12), .17, .1)
    # ---- by the door: a peg board with coat, scarf and rope, boots under it, the long pole
    zz = D - .03
    b.plank((-.58, 1.62, zz), (.12, 1.62, zz), .11, .03, (0, 0, 1), 'warm', wob=.05)
    for x in (-.48, -.26, -.02):
        b.tube([v3(x, 1.62, zz), v3(x, 1.65, zz - .09)], .012, 5, 'dark')
    coat(b, v3(-.46, 1.60, zz - .07), 'indigo', .9), coat(b, v3(-.04, 1.60, zz - .06), 'leather', .72)
    q = v3(-.26, 1.64, zz - .07)
    b.tube(b.bend([q + v3(-.03, -.55, .0), q + v3(-.025, -.1, 0), q + v3(0, .015, -.01), q + v3(.03, -.1, 0), q + v3(.035, -.45, 0)], 3), .026, 5, 'wool', flat=.6)
    for x, lies in ((.36, 0), (.60, 1)):
        q = Bag(5 + lies)
        q.tube([v3(0, .03, -.02), v3(0, .10, 0), v3(.0, .20, .0)], [.055, .050, .060], 8, 'leather', wob=.03, caps=False)
        q.tube([v3(0, .04, .0), v3(.01, .035, -.09), v3(.012, .03, -.15)], [.05, .045, .03], 7, 'leather')
        b.take(q, place((x, .055 * lies, D - .22 - .05 * lies), .3 - .9 * lies, 0, 1.45 * lies))
    b.tube([v3(-2.36, .02, 2.72), v3(-2.42, 2.45, 2.98)], [.020, .014], 6, 'warm')            # the pole that lights the lamps
    b.tube([v3(-2.42, 2.45, 2.98), v3(-2.42, 2.56, 2.97), v3(-2.36, 2.60, 2.93)], [.012, .010, .006], 5, 'iron')
    b.tube([v3(-2.16, .02, 2.86), v3(-2.20, 2.0, 3.04)], [.018, .015], 6, 'grey')              # and a broom
    b.tube([v3(-2.16, .36, 2.88), v3(-2.155, .22, 2.86), v3(-2.15, .0, 2.84)], [.03, .07, .12], 8, 'straw', wob=.10)
    b.mark('door', ((d['from'] + d['to']) / 2, 0, D), 0)


def rug(b, at, rx, rz, turn, tiles=('sack', 'leather', 'sack', 'mud', 'leather', 'sack', 'wool', 'sack', 'leather')):
    """rings of plaited rags, each its own colour"""
    at = np.asarray(at, float)
    n, c, s = 26, math.cos(turn), math.sin(turn)
    an = np.linspace(0, TAU, n + 1)
    e = np.linspace(1, .12, len(tiles) + 1)
    ring = lambda k, y: np.stack([(np.cos(an) * rx * k) * c + (np.sin(an) * rz * k) * s, 0 * an + y + .006 * np.sin(an * 5 + k * 3), -(np.cos(an) * rx * k) * s + (np.sin(an) * rz * k) * c], 1) + at
    for i, t in enumerate(tiles):
        P = np.stack([ring(e[i] - .005, .020), ring(e[i + 1], .022)])[:, ::-1]
        b.grid(P, np.stack(np.meshgrid(an * rx * e[i], [0, rx * (e[i] - e[i + 1])]), -1), t)
    b.grid(np.stack([ring(1.0, .0), ring(.995, .020)])[:, ::-1], np.stack(np.meshgrid(an * rx, [0, .03]), -1), tiles[0])
    b.grid(np.stack([ring(e[-1], .022), ring(.001, .022)])[:, ::-1], np.stack(np.meshgrid(an * .1, [0, .1]), -1), tiles[-1])


def coat(b, at, tile, k=1.):
    """hangs from its peg: narrow at the collar, folds below"""
    at = np.asarray(at, float)
    n = 11
    an = np.linspace(0, TAU, n + 1)
    f = np.array([0, 1, 0, 1, .2, .9, 0, 1, .1, .8, .3, 0])
    rows = [(.05, .03, 0), (.13, .06, -.07), (.17, .075, -.22), (.17, .08, -.50), (.21, .10, -.80)]
    P = np.array([[at + v3(math.cos(a) * (x + .03 * q * i / 4), y * k, -math.sin(a) * (z + .02 * q * i / 4) - z * .2) for a, q in zip(an, f)] for i, (x, z, y) in enumerate(rows)])[::-1]
    b.grid(P, np.stack(np.meshgrid(an * .15, [0, .3, .58, .73, .82]), -1), tile, b.group())
    for s in (-1, 1):
        q = at + v3(s * .14, -.10 * k, -.02)
        b.tube([q, q + v3(s * .045, -.25 * k, -.01), q + v3(s * .05, -.50 * k, -.02)], [.05, .048, .05], 6, tile)


def chair(b, at, turn):
    """a low chair bent out of branches, a fleece over it"""
    s = Bag(int(b.r.integers(1e6)))
    for x in (-.25, .25):
        s.tube(s.bend([(x, 0, .26), (x * 1.02, .25, .25), (x * 1.08, .44, .22), (x * 1.12, .60, .06), (x * 1.05, .66, -.20)], 3), .023, 6, 'warm', wob=.06)
        s.tube(s.bend([(x, 0, -.24), (x, .35, -.22), (x * .95, .75, -.30), (x * .7, 1.08, -.36)], 3), .023, 6, 'warm', wob=.06)
    s.tube(s.bend([(-.175, 1.06, -.355), (0, 1.15, -.37), (.175, 1.06, -.355)], 3), .022, 6, 'warm')
    for k in range(5):
        x = -.18 + .09 * k
        s.tube([(x * 1.1, .38, -.21), (x, .72, -.305), (x * .7, 1.09, -.36)], .011, 4, 'warm', caps=False)
    s.slab([(-.28, -.25), (.28, -.25), (.30, .26), (-.30, .26)], .37, .41, 'warm', bev=.01)
    U = np.linspace(-1, 1, 6)
    P = np.array([[(x * w * (1 + .06 * math.sin(k * 2.1 + x * 3)), y - .03 * x * x, z) for x in U] for k, (w, y, z) in enumerate(((.30, .16, .31), (.27, .40, .30), (.28, .46, .10), (.27, .45, -.14), (.24, .60, -.21), (.22, .85, -.26), (.19, 1.02, -.30)))])
    s.grid(P, np.stack(np.meshgrid(U * .3, np.linspace(0, 1.2, 7)), -1), 'linen', s.group())
    m = place(at, turn)
    b.take(s, m)
    b.stop((at[0], .3, at[2]), (.27, .3, .27), turn)


# ------------------------------------------------------------ under the hood
def between(y, holes, m):
    out = []
    for h in sorted((h for h in holes if h[0] < m < h[1]), key=lambda h: h[2]):
        out.append((y, h[2]))
        y = h[3]
    return out + [(y, None)]


LOW = .085                                                     # so far under the roof's own inner side hangs the straw one sees from the bed


def shell(b):
    """boards all round, straw over them and the rafters that carry it, in pairs from front to back"""
    r = np.random.default_rng(41)
    top = lambda x, z: float(np.nan_to_num(form.inner(np.clip(x, -2.74, 2.74), np.clip(z, -3.36, 3.80), LOW), nan=5.)) + .20
    walls = {'up_front': ((lambda s: v3(XU - s, 0, ZF)), v3(-1, 0, 0), 2 * XU, lambda o: (XU - o['to'], XU - o['from'])), 'up_back': ((lambda s: v3(s - XU, 0, ZB)), v3(1, 0, 0), 2 * XU, None),
             'up_right': ((lambda s: v3(XU, 0, ZB + s)), v3(0, 0, 1), ZF - ZB, lambda o: (o['from'] - ZB, o['to'] - ZB)), 'left': ((lambda s: v3(-XU, 0, ZF - s)), v3(0, 0, -1), ZF - ZB, None)}
    for name, (P, dx, L, turn) in walls.items():
        n = np.cross(dx, UP)
        holes = [(*turn(o), o['low'], o['high']) for o in OPEN[name]] if turn else []
        s = 0.
        while s < L - .01:
            w = min(r.uniform(.20, .32), L - s)
            for e in sorted(h_ for h in holes for h_ in h[:2]):
                if s + .02 < e < s + w + .06:
                    w = e - s
            if L - s - w < .1:
                w = L - s
            m = s + w / 2
            t = ('wood', 'wood', 'warm', 'wood', 'dark')[int(r.integers(5))]
            for lo, hi in between(F - .02, holes, m):
                hh = [top(*(P(q) - n * 0)[[0, 2]]) if hi is None else hi for q in (s, s + w)]
                q = [P(s + .004), P(s + w - .004)]
                o = n * r.uniform(0, .014)
                u = r.random(2)
                ys = np.linspace(0, 1, 4 if hi is None else 2)
                G = np.array([[q[k] + o + UP * (lo + (hh[k] - lo) * y) for k in (0, 1)] for y in ys])
                b.grid(G, np.array([[(u[0] + w * k, u[1] + (hh[k] - lo) * y) for k in (0, 1)] for y in ys]), t)
                for k in (0, 1):                                 # its edge, dark: one feels the gap
                    e = [q[k] + o + UP * lo, q[k] + o - n * .05 + UP * lo, q[k] + o - n * .05 + UP * hh[k], q[k] + o + UP * hh[k]]
                    b.quads([e], [[(0, 0), (.05, 0), (.05, 1), (0, 1)]], 'dark', flip=k == 0)
                e = [P(s + w - .012) - n * .045, P(s + w + .012) - n * .045]      # and behind the gap it is dark, not day
                b.quads([[e[0] + UP * lo, e[1] + UP * lo, e[1] + UP * hh[1], e[0] + UP * hh[1]]], [[(0, 0), (.02, 0), (.02, 1), (0, 1)]], 'coal')
            s += w
    # the straw
    X, Z = np.concatenate([np.linspace(-2.80, .05, 9), np.linspace(.40, 2.80, 8)]), np.linspace(ZB - .06, ZF + .06, 14)
    G = np.array([[(x, float(form.inner(np.clip(x, -2.74, 2.74), np.clip(z, -3.36, 3.80), LOW)), z) for x in X] for z in Z])
    # at the sides it goes on past the wall
    G[..., 1] += .05 * SOFT(G, .5)
    U = np.stack([G[..., 2], np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(G[5], axis=0), axis=1))])[None].repeat(len(Z), 0)], -1)
    b.grid(G, U, 'straw', b.group())
    at = lambda x, z: float(form.inner(np.clip(x, -2.74, 2.74), np.clip(z, -3.36, 3.80), LOW))
    for i, z in enumerate(np.linspace(ZB + .25, ZF - .20, 9)):       # rafters: bent like the hood. They meet at the ridge, nothing runs across them
        for s in (-1, 1):
            xs = np.array([s * 2.78, s * 2.35, s * 1.75, s * 1.1, .10 + s * .10])
            pts = [v3(x, at(x, z) - .06, z + .012 * math.sin(i * 3 + x)) for x in xs]
            b.tube(b.bend(pts, 2), np.linspace(.062, .048, 9), 6, 'dark', wob=.08, caps=False)
    for x in (-2.0, -1.2, 1.35, 2.1):                                # the thin poles the straw is tied to, between straw and rafters
        b.tube([v3(x, at(x, z) - .012, z) for z in np.linspace(ZB, ZF, 6)], .022, 4, 'warm', caps=False)
    # the floor, boards from wall to wall, round the well
    z = ZB - .02
    x0, z0, z1 = WELL['x'][0], *WELL['z']
    while z < ZF - .005:
        w = min(r.uniform(.19, .29), ZF + .02 - z)
        for e in (z0, z1):
            if z + .03 < e < z + w + .06:
                w = e - z
        m = z + w / 2
        parts = [(-XU - .02, x0)] if z0 < m < z1 else [(-XU - .02, XU + .02)]
        for a, c in parts:
            j = r.uniform(-.9, .9) if c > x0 else r.uniform(-1.6, .3)
            for p, q in ((a, j), (j, c)):
                b.plank((p + .002, F - .025 + r.uniform(-.002, .002), m), (q - .002, F - .025 + r.uniform(-.002, .002), m), w - .006, .05, UP, ('warm', 'warm', 'wood')[int(r.integers(3))], wob=.015)
        z += w
    b.plank((x0 + .02, F - .09, z0), (x0 + .02, F - .09, z1), .05, .19, UP, 'dark', 2, .008, 0, .05)
    b.plank((x0, F - .09, z1 - .02), (XU, F - .09, z1 - .02), .05, .19, UP, 'dark', 1, .008, 0, .05)
    b.plank((SX1 + .13, F - .06, z0), (SX1 + .13, F - .06, z1), .28, .12, UP, 'dark', 2, .008, 0, .03)      # the ledge over the stone wall
    b.plank((SX0 - .05, F - .02, ST['to'] - .02), (SX1 + .05, F - .02, ST['to'] - .02), .10, .05, UP, 'dark', 1, .01)


def rail(b):
    """round the well: posts and two ropes that hang through a little, a lantern on the corner"""
    x, z0, z1 = WELL['x'][0] - .07, WELL['z'][0] + .10, WELL['z'][1] + .07
    posts = [v3(x, F, z0), v3(x, F, (z0 + z1) / 2 - .1), v3(x, F, z1), v3(2.64, F, z1)]
    for i, p in enumerate(posts):
        h = (1.08, .98, 1.22, .98)[i]
        b.plank(p - UP * .05, p + UP * h, .085, .085, (0, 0, 1), 'warm', 2, .016, .008, .10)
    for a, c in zip(posts, posts[1:]):
        for y, s in ((.88, .06), (.46, .07)):
            b.rope(a + UP * y, c + UP * y, s, .017, 6, n=5)
    for a, c in ((posts[0], posts[2]), (posts[2], posts[3])):
        m = (a + c) / 2
        b.stop((m[0], F + .5, m[2]), (max(abs(c[0] - a[0]) / 2, .05), .5, max(abs(c[2] - a[2]) / 2, .05)))
    p = posts[2]
    light(b, p + v3(0, 1.22 + .10, 0), 1.0, None, .6, kind=1)


def bed(b):
    """an old lantern of a size nobody can say any more what for: ribs of wood, panes of horn, a hood of straw. Somebody has put a mattress in and it hangs from the ridge, a hand over the floor"""
    c = v3(-1.52, F, -2.06)
    R, y0, y1, n = 1.06, .34, 2.02, 9
    A = [TAU * (k + .5) / n + .62 for k in range(n + 1)]
    p = lambda a, y, k=1.: c + v3(math.cos(a) * R * k, y, math.sin(a) * R * k)
    open_ = (n - 1, 0, 1)                                      # these stay free: towards the window and the stairs
    ring = lambda k, m=2 * n: [(math.cos(TAU * i / m + .62) * R * k, math.sin(TAU * i / m + .62) * R * k) for i in range(m)]
    b.slab(np.array(ring(1.05)) + c[[0, 2]], F + y0 - .12, F + y0, 'warm', 'dark', .02, bottom=True)
    b.lathe([(.001, y0 - .30), (.10, y0 - .28), (.42, y0 - .20), (.80, y0 - .11)], 12, c, 'dark', .01)
    for k in range(n):
        b.plank(p(A[k], y0 - .02), p(A[k], y1), .085, .07, unit(v3(math.cos(A[k]), 0, math.sin(A[k]))), 'dark', 3, .012, .035, .08)
        if k in open_:
            continue
        a = np.linspace(A[k] + .035, A[k + 1] - .035, 3)
        ys = np.array([y0 + .02, (y0 + y1) / 2, y1 - .02])
        G = np.array([[p(t, y, 1.0 + .035 * (i == 1)) for t in a] for i, y in enumerate(ys)])
        U = np.stack(np.meshgrid((a - a[0]) * R, -ys), -1)
        g = b.group()
        b.grid(G, U, 'horn', g)
        G = np.array([[p(t, y, 1.018 + .035 * (i == 1)) for t in a] for i, y in enumerate(ys)])      # as thick as horn is
        b.grid(G, U, 'horn', b.group(), flip=True)
    m = 2 * n                                                    # its upper ring and its hood, thick, with a tip that has flopped over
    b.lathe([(R * 1.05, y1 - .03), (R * 1.07, y1 + .07), (R * .93, y1 + .07), (R * .93, y1 - .03), (R * 1.05, y1 - .03)], m, c, 'dark', .0, .0)
    b.lathe([(R * .93, y1 + .02), (R * 1.13, y1 - .10), (R * 1.19, y1 - .05), (R * 1.10, y1 + .10), (R * .72, y1 + .46), (R * .40, y1 + .92), (R * .17, y1 + 1.38), (.045, y1 + 1.66)], m, c, 'straw', .03, .1)
    b.lathe([(R * .93, y1 + .03), (R * .66, y1 + .38), (R * .34, y1 + .84), (.001, y1 + 1.1)], 12, c, 'linen', .02, .1, inside=True)
    top = c + UP * (y1 + 1.60)
    b.ring([top + v3(math.cos(t) * .07, .0, math.sin(t) * .07) for t in np.linspace(0, TAU, 8)[:-1]], .022, 4)
    ridge = float(form.inner(.12, c[2])) - .10
    b.tube([top - UP * .1, v3(c[0] + .1, F + 4.35, c[2]), v3(.06, ridge, c[2])], .032, 6, 'rope')
    # mattress, quilt in patches, pillows, one toy: a lantern as small as a nut
    q = c + UP * y0
    b.lathe([(R * .80, 0), (R * .88, .05), (R * .87, .15), (R * .78, .20), (.001, .215)], m, q, 'linen', .015, .2)
    N, K = 9, 8
    s, t = np.meshgrid(np.linspace(-1, 1, N), np.linspace(-1, 1, K))
    qx, qz = c[0] + .06 + s * .66 * np.sqrt(1 - .42 * t * t), c[2] + .24 + t * .60
    H = F + y0 + .235 + .07 * (1 - s ** 2) * (1 - (t * .8) ** 2) + .022 * SOFT(np.stack([qx, qz * 0, qz], -1), .22)
    G = np.stack([qx, H, qz], -1)[::-1]
    pal = ('leather', 'indigo', 'linen', 'sack', 'wool', 'green')
    g = b.group()
    for i in range(K - 1):
        for j in range(N - 1):
            f = pal[(j // 2 * 2 + i // 2 * 3 + (i // 2 * j // 2) % 2 + (j // 2) % 3) % 5]
            b.grid(G[i:i + 2, j:j + 2], np.stack(np.meshgrid([j * .16, j * .16 + .16], [i * .16, i * .16 + .16]), -1), f, g)
    edge = np.concatenate([G[0], G[1:, -1], G[-1, ::-1][1:], G[::-1, 0][1:-1]])
    low = edge * [1, 0, 1] + UP * (F + y0 + .16) + unit(edge - G.mean((0, 1))) * [.05, 0, .05]
    k = len(edge)
    P = np.stack([np.concatenate([low, low[:1]]), np.concatenate([edge, edge[:1]])])
    b.grid(P, np.stack(np.meshgrid(np.arange(k + 1) * .15, [0, .1]), -1), 'wool', b.group())
    for dx, dz, t, f in ((-.26, -.60, .25, 'linen'), (.22, -.62, -.2, 'sack')):
        b.lathe([(.001, 0), (.17, .02), (.21, .07), (.16, .12), (.001, .14)], 11, q + v3(dx, .20, dz), f, .05, t, squash=(1.15, .72))
    b.lit.append(c + UP * 1.3)
    f = p(A[4], 1.70, .52)
    light(b, c + v3(-.10, y1 - .16, -.18), 1.15, F + y1 + .75, 1.1, 'copper', kind=1)
    b.lamps[-1].r = .10
    for t in np.linspace(0, TAU, 7)[:-1]:                         # to stand on when one climbs in
        pass
    s0 = p((A[0] + A[1]) / 2 - .0, 0, 1.33)
    s0[1] = F
    b.lathe([(.17, 0), (.18, .17), (.19, .19), (.001, .20)], 11, s0, 'bark', .05)
    b.drum((c[0], F + 1., c[2]), R * 1.03, 1.0), b.drum((s0[0], F + .1, s0[2]), .19, .1)
    b.mark('bed', q + UP * .3)
    for d, tl in ((-.10, 'leather'), (.12, 'leather')):           # slippers before it
        w = p((A[0] + A[1]) / 2 + .42, 0, 1.30) + v3(d, 0, .03)
        w[1] = F
        b.tube([w + v3(0, .025, .09), w + v3(0, .035, 0), w + v3(0, .03, -.10)], [.030, .042, .030], 7, 'wool', wob=.04)


def seat(b):
    """in the window over the road: a bench with cushions and a blanket somebody has just got up from, a cup still on the sill"""
    x0, x1, z, y = -1.42, 1.20, ZF - .30, F + .44
    b.plank((x0, y - .03, z), (x1, y - .03, z), .62, .06, UP, 'warm', 3, .012, 0, .04)
    n = 9
    for k in range(n):
        w = (x1 - x0) / n
        b.plank((x0 + w * (k + .5), F, z - .27), (x0 + w * (k + .5), y - .05, z - .27), w - .008, .03, (0, 0, -1), ('wood', 'green', 'wood')[0], wob=.05)
    for x in (x0 + .02, x1 - .02):
        b.plank((x, F + .2, z - .27), (x, F + .2, z + .28), .42, .035, (1, 0, 0), 'wood', wob=.02)
    b.stop(((x0 + x1) / 2, F + .22, z), ((x1 - x0) / 2, .22, .31))
    for a, c, f in ((x0 + .06, -.36, 'leather'), (-.32, .34, 'sack'), (.38, x1 - .06, 'indigo')):
        m, w = (a + c) / 2, (c - a) / 2
        N, K = 6, 4
        s, t = np.meshgrid(np.linspace(-1, 1, N), np.linspace(-1, 1, K))
        G = np.stack([m + s * w, y + .095 * (1 - .55 * np.abs(s) ** 5) * (1 - .55 * np.abs(t) ** 5) - .03 * np.exp(-((s / .5) ** 2 + (t / .6) ** 2)), z + .01 + t * .27], -1)[::-1]
        b.grid(G, np.stack(np.meshgrid(np.linspace(0, 2 * w, N), np.linspace(0, .5, K)), -1), f, b.group())
        e = np.concatenate([G[0], G[1:, -1], G[-1, ::-1][1:], G[::-1, 0][1:]])
        b.grid(np.stack([e * [1, 0, 1] + UP * (y - .005), e]), np.stack(np.meshgrid(np.linspace(0, 2, len(e)), [0, .08]), -1), f, b.group())
    q = v3(x0 + .16, y + .22, ZF - .12)                           # a pillow in the corner
    b.lathe([(.001, -.06), (.16, -.045), (.19, 0), (.15, .05), (.001, .065)], 11, q, 'wool', .04, axis=(.4, .3, -1), squash=(1, .85))
    P = np.array([[(x, yy + .015 * math.sin(k * 1.9 + i), zz) for k, x in enumerate(np.linspace(.52, 1.02, 6))] for i, (yy, zz) in enumerate(((F + .10, z - .325), (F + .30, z - .33), (y + .03, z - .325), (y + .112, z - .22), (y + .125, z - .02), (y + .115, z + .14)))])
    b.grid(P, np.stack(np.meshgrid(np.linspace(0, .5, 6), np.linspace(0, .9, 6)), -1), 'linen', b.group())
    o = OPEN['up_front'][0]
    s = v3(.50, o['low'] + .012, ZF + .05)
    b.lathe([(.034, 0), (.040, .075), (.034, .075), (.030, .012), (.001, .012)], 9, s, 'clay', .02)
    b.tube(b.bend([s + v3(.036, .06, 0), s + v3(.066, .045, 0), s + v3(.038, .015, 0)], 3), .006, 4, 'clay')
    b.mark('seat', (0, y + .10, z), 0)
    b.basket((-1.88, F, ZF - .30), .24, .30, 13, flare=1.12, handle=None), b.drum((-1.88, F + .15, ZF - .30), .24, .15)
    for k in range(9):                                            # finished little hoods, waiting for their lanterns
        a = k * 2.4
        straw_hat(b, v3(-1.88 + math.cos(a) * .09, F + .22 + .035 * k * .6, ZF - .30 + math.sin(a) * .09), .12, .14, (.03, .02), 7)


def winch(b):
    """lets the great lantern down to the road: a drum between two pairs of legs, a wheel of five spokes, a rope that goes up and out through the small hole in the gable"""
    c = v3(-2.12, F + .86, 1.95)
    ax = v3(1, 0, 0)
    for x in (-.34, .34):
        for e in (-1, 1):                                         # two legs that lean on each other, and nothing across them
            b.plank(c + v3(x + .02 * e, -.88, .33 * e), c + v3(x + .02 * e, .10, -.035 * e), .11, .055, (1, 0, 0), 'dark', 2, .014, 0, .08)
    b.tube([c - ax * .44, c + ax * .52], .026, 7, 'iron')
    b.lathe([(.001, -.27), (.125, -.27), (.125, -.25), (.09, -.24), (.09, .24), (.125, .25), (.125, .27), (.001, .27)], 11, c, 'warm', .01, axis=ax)
    for k in range(9):                                            # rope on it, turn beside turn
        x = -.20 + .042 * k
        b.ring([c + v3(x + .021 * i / 9, math.cos(t) * .112, math.sin(t) * .112) for i, t in enumerate(np.linspace(0, TAU, 10)[:-1])], .021, 4)
    w = c + ax * .50
    R = .36
    b.ring([w + v3(0, math.cos(t) * R, math.sin(t) * R) for t in np.linspace(0, TAU, 21)[:-1]], .026, 6, 'warm')
    for k in range(5):
        a = TAU * k / 5 + .3
        o = v3(0, math.cos(a), math.sin(a))
        b.tube([w + o * .03, w + o * (R + .13)], [.021, .017], 5, 'warm')
    b.lathe([(.001, -.05), (.06, -.05), (.065, .04), (.001, .05)], 9, w, 'dark', .02, axis=ax)
    s = OPEN['up_front'][1]
    out = v3((s['from'] + s['to']) / 2, (s['low'] + s['high']) / 2 + .02, ZF)
    ridge = out + v3(0, .16, -.55)
    b.tube([c + v3(.12, .10, .05), ridge + v3(-.02, .0, 0)], .017, 5, 'rope', caps=False)
    b.tube([ridge, out + v3(0, 0, .30)], .017, 5, 'rope', caps=False)
    b.lathe([(.02, -.03), (.075, -.028), (.055, 0), (.075, .028), (.02, .03)], 10, ridge - UP * .055, 'warm', .0, axis=ax)       # the roller it runs over
    top = float(form.inner(ridge[0], ridge[2]))
    for x in (-.045, .045):
        b.plank(ridge + v3(x, -.10, 0), v3(ridge[0] + x, top, ridge[2]), .05, .018, ax, 'iron')
    b.stop((c[0] + .05, F + .55, c[2]), (.50, .55, .34))
    b.mark('winch', w, 90)
    coil = v3(-2.44, F, 2.75)
    for k in range(4):
        b.ring([coil + v3(math.cos(t) * (.17 - .012 * k), .025 + .042 * k, math.sin(t) * (.17 - .012 * k)) for t in np.linspace(0, TAU, 13)[:-1]], .024, 5)


def chamber(b):
    shell(b), rail(b), bed(b), seat(b), winch(b)
    r = np.random.default_rng(55)
    at = lambda x, z: float(form.inner(x, z))
    m, x = place((.30, F + .004, 2.15), .16), -1.05                  # a woven runner, its stripes as the wool came
    sub = Bag(77)
    for w, t in ((.10, 'leather'), (.22, 'sack'), (.05, 'indigo'), (.16, 'sack'), (.12, 'wool'), (.07, 'sack'), (.12, 'leather'), (.30, 'sack'), (.05, 'indigo'), (.20, 'sack'), (.10, 'wool'), (.22, 'sack'), (.10, 'leather')):
        G = np.array([[(x + w * i, .012 + .007 * math.sin(3.1 * z + 5 * (x + w * i)), z) for i in (0, 1)] for z in (.46, .15, -.15, -.46)])
        sub.grid(G, np.array([[(z * 1., x + w * i) for i in (0, 1)] for z in (.46, .15, -.15, -.46)]), t)
        x += w
    for e in (-1.05, x):
        for k in range(9):
            z = -.42 + .105 * k
            sub.tube([(e, .010, z), (e + (.07 if e > 0 else -.07), .006, z + .012)], .008, 3, 'sack', caps=False)
    b.take(sub, m)
    # at the head of the stairs: a stand with bowl and jug, a towel, a bent piece of polished tin
    c = v3(1.85, F, ZB + .30)
    b.plank(c + v3(-.48, .76, 0), c + v3(.48, .76, 0), .46, .045, UP, 'warm', 2, .01, 0, .04)
    for x in (-.40, .40):
        for z in (-.17, .17):
            b.tube([c + v3(x, 0, z), c + v3(x, .74, z)], [.022, .026], 6, 'dark', caps=False)
    b.plank(c + v3(-.40, .24, 0), c + v3(.40, .24, 0), .36, .03, UP, 'wood')
    b.stop(c + v3(0, .40, 0), (.48, .40, .23))
    b.bowl(c + v3(-.14, .782, .02), .19, .10, 'glaze', 14), b.lathe([(.001, .06), (.155, .062)][::-1], 12, c + v3(-.14, .782, .02), 'horn', .0)
    b.jar(c + v3(.27, .782, -.02), .10, .27, 'glaze', 11, .45, .52, ears=1, turn=2.4)
    b.basket(c + v3(-.18, .256, 0), .15, .16, 11), b.heap(c + v3(-.18, .38, 0), .12, .12, .06, 'linen', 5, 9, 2, .03)
    for k in range(3):
        b.box(c + v3(.20, .285 + .05 * k, .01 * k), (.13 - .01 * k, .024, .12), ('linen', 'sack', 'wool')[k], .06 * k, .012)
    b.lathe([(.001, -.008), (.13, -.006), (.14, .0), (.12, .006), (.001, .012)], 14, c + v3(-.10, 1.36, -.24), 'copper', .01, axis=(0, 0, 1))
    t = c + v3(.42, 1.20, -.25)
    b.tube([t + v3(0, 0, -.03), t + v3(0, .02, .05)], .011, 5, 'dark')
    P = np.array([[t + v3(x, y, .04 + .012 * math.sin(i * 1.6)) for i, x in enumerate(np.linspace(-.08, .08, 5) * (1 if y < -.05 else .35))] for y in (-.46, -.2, .02)])
    b.grid(P, np.stack(np.meshgrid(np.linspace(0, .2, 5), [0, .26, .48]), -1), 'linen', b.group())
    # a chest along the right wall behind the rail, letters and a pressed leaf on it, books of who came over
    c = v3(2.40, F, 2.30)
    b.box(c + UP * .21, (.27, .19, .50), 'green', 0, .012, .02, along=2)
    for z in (-.38, .38):
        b.plank(c + v3(-.285, .02, z), c + v3(-.285, .42, z), .06, .018, (1, 0, 0), 'iron')
    n = 7
    a = np.linspace(0, math.pi, n)
    P = np.array([[c + v3(-math.cos(t) * .285, .41 + math.sin(t) * .11, z) for t in a] for z in (-.52, .52)])
    b.grid(P, np.stack(np.meshgrid(a * .2, [0, 1.04]), -1), 'green', b.group(), flip=True)
    for z, f in ((-.52, True), (.52, False)):
        q = np.array([c + v3(-math.cos(t) * .285, .41 + math.sin(t) * .11, z) for t in a])
        i = np.array([(0, k, k + 1) for k in range(1, n - 1)])
        i = i if f else i[:, ::-1]
        b.tris(q[i[:, ::-1]], np.stack([-np.cos(a) * .28, np.sin(a) * .11], 1)[i[:, ::-1]], 'green')
    b.stop(c + v3(0, .26, 0), (.29, .26, .53))
    # shelf on the left wall under the low eave: rolled maps, jars, small lanterns that never got a hook
    y = F + .95
    b.plank((-XU + .13, y, -.72), (-XU + .13, y, 1.10), .26, .035, UP, 'warm', 3, .006, -.012, .04)
    for z in (-.50, .88):
        b.plank((-XU + .01, y - .18, z), (-XU + .21, y - .02, z), .045, .035, UP, 'dark')
    for k, z in enumerate((-.60, -.47, -.40, -.33)):
        b.box((-XU + .13, y + .018 + (.12, .135, .11, .125)[k], z + .02 * (k == 0)), (.085, (.12, .135, .11, .125)[k], (.030, .024, .032, .022)[k]), ('leather', 'indigo', 'wool', 'green')[k], 0, .004)
    for k in range(5):
        q = v3(-XU + .14, y + .045 + .05 * (k > 2), -.06 + .062 * (k % 3) + .03 * (k > 2))
        b.tube([q - v3(.10, 0, 0), q + v3(.12, 0, .01)], .027, 6, 'linen')
    b.jar((-XU + .13, y + .018, .30), .085, .19, 'clay', 10, lid='wood')
    light(b, (-XU + .13, y + .115, .54), .95, None, .5, 'copper', kind=2), light(b, (-XU + .13, y + .125, .80), 1., kind=0)
    b.jar((-XU + .13, y + .018, 1.0), .06, .15, 'glaze', 9)
    # beneath it sheaves of straw for the hoods stand against the wall
    for k, z in enumerate((-.45, -.16, .16, .50, .82)):
        q, l = v3(-XU + .24, F, z), r.uniform(.60, .82)
        b.tube([q, q + v3(-.03, l * .45, 0), q + v3(-.07, l, .02)], [.13, .072, .13], 8, 'straw', wob=.10)
        b.ring([q + v3(-.03 + math.cos(t) * .078, l * .45, math.sin(t) * .078) for t in np.linspace(0, TAU, 8)[:-1]], .010, 3)
    b.stop((-XU + .22, F + .4, .18), (.22, .4, .78))
    # a small round table where the evening is spent: soup, a game with pebbles, two stools
    c = v3(-.62, F, .62)
    b.lathe([(.001, .66), (.40, .66), (.425, .68), (.42, .705), (.001, .70)], 14, c, 'warm', .02)
    b.lathe([(.16, 0), (.12, .06), (.055, .16), (.05, .50), (.11, .62), (.16, .66)], 9, c, 'dark', .02)
    b.bowl(c + v3(-.16, .70, .10), .10, .06, 'clay', 11), b.tube([c + v3(-.20, .72, .10), c + v3(-.05, .775, .16)], [.012, .007], 5, 'warm')
    b.slab([(c[0] + .02, c[2] - .24), (c[0] + .30, c[2] - .20), (c[0] + .26, c[2] + .06), (c[0] - .01, c[2] + .02)], F + .70, F + .716, 'grey', bev=.004)
    for k in range(10):
        q = c + v3(.05 + .055 * (k * 3 % 5) - .01 * (k // 5), .716, -.19 + .05 * (k * 2 % 5) + .012 * (k // 5))
        b.lathe([(.001, 0), (.014, .005), (.012, .013), (.001, .016)], 6, q, ('coal', 'slab')[k % 2], .12)
    light(b, c + v3(.02, .80, -.31) + v3(0, .012, 0), .95, None, .7, 'copper', kind=1)
    b.drum((c[0], F + .35, c[2]), .40, .35)
    for a in (2.5, 5.3):
        q = c + v3(math.cos(a) * .72, 0, -math.sin(a) * .72)
        b.lathe([(.15, 0), (.17, .02), (.135, .20), (.17, .40), (.16, .43), (.001, .435)], 10, q, 'bark' if a < 3 else 'wicker', .04), b.drum(q + UP * .2, .16, .2)
        b.lathe([(.001, .43), (.16, .435), (.165, .47), (.10, .49), (.001, .49)], 9, q, ('sack', 'leather')[a > 3], .05)
    # a cupboard against the back wall: one of its doors never shuts
    c = v3(.52, F, ZB + .27)
    b.box(c + v3(0, .10, 0), (.50, .06, .24), 'dark', wob=.02)
    b.plank(c + v3(-.49, 1.0, 0), c + v3(-.49, 1.001, 0) + v3(.03, 0, 0), 1.75, .48, (0, 0, 1), 'dark', wob=.01) if 0 else None
    for x in (-.485, .485):
        b.plank(c + v3(x, .12, 0), c + v3(x, 1.86, 0), .46, .035, (1, 0, 0), 'warm', wob=.02)
    b.plank(c + v3(0, .12, -.22), c + v3(0, 1.86, -.22), .96, .02, (0, 0, 1), 'dark', wob=.02)
    b.plank(c + v3(-.55, 1.88, 0), c + v3(.55, 1.88, 0), .54, .05, UP, 'warm', 2, .01, 0, .04)
    for y in (.20, .72, 1.24):
        b.plank(c + v3(-.47, y, 0), c + v3(.47, y, 0), .42, .025, UP, 'wood')
    b.plank(c + v3(-.245, .16, .235), c + v3(-.245, 1.84, .235), .46, .030, (0, 0, 1), 'green', wob=.03)
    o = c + v3(.48, 0, .235)
    e = o + v3(-math.cos(1.05) * .46, 0, math.sin(1.05) * .46)
    b.plank((o + e) / 2 + UP * .16, (o + e) / 2 + UP * 1.84, .46, .030, np.cross(unit(e - o), UP), 'green', wob=.03)
    b.lathe([(.016, 0), (.026, .02), (.001, .034)], 7, c + v3(-.05, .98, .25), 'copper', axis=(0, 0, 1))
    for k, (x, y, t) in enumerate(((.20, .735, 'linen'), (.22, .785, 'sack'), (.19, .835, 'wool'), (.21, 1.255, 'leather'), (.20, 1.31, 'linen'))):
        b.box(c + v3(x, y + .024, .02), (.19, .024, .15), t, .04 * k - .06, .012)
    b.jar(c + v3(.12, .213, .03), .10, .28, 'clay', 10, lid='wood'), b.bowl(c + v3(.32, .213, .03), .09, .06, 'clay', 10)
    b.basket(c + v3(-.22, 1.905, 0), .19, .20, 11), b.jar(c + v3(.24, 1.905, .02), .11, .24, 'clay', 10, lid='linen')
    b.stop(c + v3(0, .95, 0), (.52, .95, .26))
    # little hoods of straw on a line along the left wall, not one like the other
    a, e = v3(-XU + .10, F + 1.62, 1.25), v3(-XU + .10, F + 1.58, -.85)
    b.rope(a, e, .07, .009, 6)
    for k in range(6):
        t = (k + .6) / 6.2
        straw_hat(b, a + (e - a) * t + UP * (-.28 * t * (1 - t) - .19) + v3(.04, 0, 0), .10 + .012 * (k * 3 % 4), .17, (.03, .02 * (-1) ** k), 7)
    # high up, where the smoke would go: lanterns that nobody has come back for, herbs, the longest braid of dried apple rings
    for i in range(17):
        x, z = r.uniform(-1.9, 1.95), r.uniform(-2.6, 3.0)
        t = at(x, z)
        if math.hypot(x + 1.5, z + 2.06) < 1.5 or t < 6.2 or abs(x + .9) < .35 and z > 1.7:
            continue
        y = r.uniform(max(5.45, t - 2.6), t - .5)
        light(b, (x, y, z), r.uniform(.9, 1.5), t - .02, .8 if i == 5 else 0, ('iron', 'copper')[i % 2], kind=int(r.integers(3)))
    from parts import bundle
    for i, (x, z) in enumerate(((1.95, -2.3), (2.2, -1.9), (2.1, -2.75), (1.7, -2.6))):
        bundle(b, (x, at(x, z) - .55, z), .38, .11, ('leaf', 'moss', 'amber', 'leaf')[i], i)


def make():
    b = Home()
    workshop(b), chamber(b)
    for o in M['openings'] + M['openings_above']:
        k, up = o['side'].replace('up_', ''), o['side'].startswith('up_')
        m, half, y, h = (o['from'] + o['to']) / 2, (o['to'] - o['from']) / 2, (o['low'] + o['high']) / 2, (o['high'] - o['low']) / 2
        at, side, into = {'front': ((m, y, ZF if up else D), (half, 0, 0), (0, 0, -1)), 'back': ((m, y, ZB if up else -D), (half, 0, 0), (0, 0, 1)), 'right': ((XU if up else W, y, m), (0, 0, half), (-1, 0, 0))}[k]
        b.doors.append(Door(np.array(at) - np.array(into) * .03, side, (0, h, 0), into, 2.8 if o['kind'] != 'slot' else 2.0))
    NAMES_ = {'wool': .52, 'indigo': .40, 'glaze': .50, 'copper': .34}
    for name, much in NAMES_.items():
        i = NAMES.index(name)
        b.soil(lambda p, f, t: (np.where(t == i, much + .20 * SOFT(p, .13), 0.), None), 'sack' if name in ('wool', 'indigo') else 'mud', None)
    return b


def main(quick):
    import foods
    import light as li
    import make as mk
    from hand import fine
    from sdfkit import Glb
    t0 = time.time()
    b = make()
    p, u, t, bl, s = b.all()
    raw = len(p)
    p, u, bl, t, s = fine(p, u, bl, t, s, .70 if quick else .40)
    l = li.shine(p, u, t, bl, s, b.lamps, b.doors, 24 if quick else 96, 1 if quick else 3)
    m = p.mean(1)
    horn = t[:, 0] == NAMES.index('horn')
    near = np.zeros(len(p), bool)
    for q in b.lit:
        near |= np.linalg.norm(m - q, axis=1) < .16
    l[horn & ~near] *= .42
    l[horn & near] = (.17, 0, 0)
    c = b.lit[[i for i, q in enumerate(b.lit) if q[1] > F + 1.2 and q[2] < -2][0]]
    pane = horn & (np.hypot(m[:, 0] + 1.52, m[:, 2] + 2.06) > .9) & (np.hypot(m[:, 0] + 1.52, m[:, 2] + 2.06) < 1.15) & (m[:, 1] > F + .3)
    l[pane, :, 0] = .050 + .035 * np.exp(-((p[pane][..., 1] - F - 1.75) / .55) ** 2)      # the bed glows through its panes
    e = b.marks['embers'][0]
    k = (t[:, 0] == NAMES.index('coal')) & (np.linalg.norm(m - e, axis=1) < .30)
    l[k, :, 2] += .15 + 1.0 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .26, 0, 1) * np.random.default_rng(5).uniform(.3, 1.3, (k.sum(), 1))
    full = len(p)
    k = seen(p, b) | pane
    v, uv, c, w, tri = mk.corners(p[k], u[k], bl[k], t[k], s[k], l[k])
    v, uv, c, w, tri = mk.thin(v, uv, c, w, tri, float(os.environ.get('THIN', .027)), pane[k])
    n = np.zeros((len(v), 3)) - [0, 1, 0]                          # what hangs says in its normal from where, see keeper.gd's paint
    for x, z, far, lo, hi in b.hooks:
        on = (np.hypot(v[:, 0] - x, v[:, 2] - z) < far) & (v[:, 1] > lo) & (v[:, 1] < hi + .001)
        q = form.lean(v3(x, hi, z))
        n[on] = unit(v3(q[0] / 4, 1, q[2] / 4))
    v = form.lean(v)
    os.makedirs(OUT, exist_ok=True)
    g = Glb(2048)
    up = v[tri].mean(1)[:, 1] > CEIL + .03
    for name, on in (('Below', ~up), ('Above', up)):               # two pieces, so that from one floor the other is not drawn
        i, back = np.unique(tri[on], return_inverse=True)
        g.add(name, v[i], n[i], uv[i], back.reshape(-1, 3), g.material('room'), colours=c[i], uv2=w[i])
    far = Bag(1)                                                   # what one sees in the upper windows from so far away that nothing of all this is drawn
    for o in M['openings_above']:
        a, c, y0, y1 = o['from'], o['to'], o['low'], o['high']
        q = [(a, y0, ZF), (c, y0, ZF), (c, y1, ZF), (a, y1, ZF)] if o['side'] == 'up_front' else [(XU, y0, c), (XU, y0, a), (XU, y1, a), (XU, y1, c)]
        far.quads([form.lean(np.array(q, float))], [[(0, 0), (1, 0), (1, 1), (0, 1)]], 'linen')
    P, U, T_, B_, S_ = far.all()
    V, UV, C, W_, TR = mk.corners(P, U, B_, T_, S_, np.zeros((len(P), 3, 3)) + [.030, .02, 0])
    g.add('Far', V, np.zeros_like(V) - [0, 1, 0], UV, TR, g.material('room'), colours=C, uv2=W_)
    g.save(os.path.join(OUT, 'keeper.glb'))
    fl = lambda a: [round(float(x), 4) for x in form.lean(np.asarray(a, float))]
    json.dump(dict(marks={k: [fl(a), round(d, 2)] for k, (a, d) in b.marks.items()}, solid=[[o[0], fl(o[1]), *o[2:]] for o in b.solid],
                   lamps=[dict(at=fl(q.at), power=float(q.power), kind=q.kind, real=bool(q.power > .8)) for q in b.lamps], upper=round(CEIL + .03, 3), hooks=round(CEIL - .12, 3), floors=floors()), open(os.path.join(HERE, '..', '..', 'game', 'shops', 'keeper.json'), 'w'), separators=(',', ':'))
    print('%d lanterns below. %d made, %d for the light, %d ever seen, %d left (%d above), %d corners, %.0f s' % (b.hung, raw, full, k.sum(), len(tri), up.sum(), len(v), time.time() - t0))
    if '-v' in sys.argv:
        q = np.bincount(w[tri[:, 0], 0].astype(int) % 64, minlength=len(NAMES))
        print('left:', {NAMES[i]: int(q[i]) for i in np.argsort(-q) if q[i]})
        n = np.bincount(t[:, 0], minlength=len(NAMES))
        print({NAMES[i]: int(n[i]) for i in np.argsort(-n) if n[i]})


def floors():
    """what things fall on: the upper floor round the well, the stairs"""
    x0, x1, (z0, z1) = -XU, XU, WELL['z']
    out = []
    for a, c, e, g in ((x0, WELL['x'][0], ZB, ZF), (WELL['x'][0], x1, ZB, z0), (WELL['x'][0], x1, z1, ZF), (SX1, x1, z0, z1)):
        out.append(['box', [round(float(v), 3) for v in form.lean(v3((a + c) / 2, F - .05, (e + g) / 2))], [round((c - a) / 2, 3), .05, round((g - e) / 2, 3)], 0.])
    t = math.atan2(F, ST['from'] - ST['to'])
    m = v3((SX0 + SX1) / 2, F / 2, (ST['from'] + ST['to']) / 2) - v3(0, math.cos(t), math.sin(t)) * .05
    out.append(['box', [round(float(v), 3) for v in form.lean(m)], [(SX1 - SX0) / 2, .05, round(F / math.sin(t) / 2, 3)], 0., round(t, 4)])
    return out


def seen(p, b):
    """what somebody can see who walks through both floors, up the stairs, or looks in from the road"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(2)
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    f = unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]))
    m = p.mean(1)
    dots = np.stack([m] + [m + (p[:, k] - m) * .86 for k in range(3)] + [(p[:, k] + p[:, (k + 1) % 3]) / 2 * .9 + m * .1 for k in range(3)], 1) + f[:, None] * .0015
    eyes = []
    def free(e):
        return not any((o[0] == 'box' and np.all(np.abs(e - o[1]) < np.array(o[2]) + .04)) or (o[0] == 'drum' and np.hypot(*(e - o[1])[[0, 2]]) < o[2] + .04 and abs(e[1] - o[1][1]) < o[3]) for o in b.solid)
    for low, x0, x1, z0, z1 in ((0, -W, SX0, -D, D), (0, SX0, W, 2., D), (F, -XU, XU, ZB, ZF)):
        for x in np.arange(x0 + .25, x1 - .15, .52):
            for z in np.arange(z0 + .25, z1 - .15, .52):
                for y in (.7, 1.3, 1.7, 2.1):
                    e = v3(x, low + y, z) + r.uniform(-.12, .12, 3)
                    if free(e):
                        eyes.append(e)
    for z in np.arange(ST['to'], ST['from'], .3):
        for y in (1., 1.6):
            eyes.append(v3(2.0, stair(z) + y, z))
    for o in OPEN['front']:
        for k in range(14):
            eyes.append(v3(r.uniform(o['from'] - .8, o['to'] + .8), r.uniform(1.1, 2.0), D + r.uniform(.6, 1.8)))
    for k in range(30):
        eyes.append(v3(r.uniform(-3, 3), r.uniform(1.4, 3.6), JET + r.uniform(1, 6)))
    r.shuffle(eyes)
    see = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) > .24
    for e in eyes:
        i = np.nonzero(~see & (np.sum((e - m) * f, 1) > 0))[0]
        o = dots[i].reshape(-1, 3)
        q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
        see[i] = (q < 0).reshape(len(i), -1).any(1)
    return see


if __name__ == '__main__':
    main('--quick' in sys.argv)

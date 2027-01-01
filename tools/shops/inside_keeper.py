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
from household import cloth as Cl, crocks as Kr, field, furniture, home, lights, metal as M_, wax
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


class Round(Bag):
    """nothing that is round has so few sides that one sees them from half a metre. What is too much for its size goes when the room is baked"""
    def lathe(self, prof, n, *a, **k):
        w = max(q[0] for q in prof)
        n = max(n, 16 if w > .07 else 12 if w > .03 else 8)
        if w < .16 and not (set(k) - {'wob', 'turn', 'axis', 'smooth'}) and len(a) < 5 and k.get('smooth', True):
            at, tile, wob, turn = [x if i >= len(a) else a[i] for i, x in enumerate(((0, 0, 0), 'clay', k.get('wob', .02), k.get('turn')))]
            return lights.round_(self, prof, n, at, tile, wob, self.r.random() * TAU if turn is None else turn, axis=k.get('axis'))
        return super().lathe(prof, n, *a, **k)

    def tube(self, path, rad, n=5, *a, **k):
        w = float(np.max(rad))
        return super().tube(path, rad, max(n, 11 if w > .05 else 8 if w > .015 else 5), *a, **k)

    def heap(self, at, rx, rz, high, tile, seed=0, n=12, *a, **k):
        return super().heap(at, rx, rz, high, tile, seed, max(n, 16), *a, **k)

    def basket(self, at, r, h, n=12, *a, **k):
        return super().basket(at, r, h, max(n, 16), *a, **k)


class Home(Round):
    def __init__(self):
        super().__init__(31)
        self.lamps, self.doors, self.big, self.burn, self.hooks = [], [], [], [], []
        self.simple, self.instead = Bag(7), []                     # what a weak phone gets for the things made between these two numbers: closed, with eight sides

    def house(self, fn, *a):
        """what the house itself is made of, not the things in it: big faces that may be simplified more"""
        i = len(self.p)
        fn(self, *a)
        self.big.append((i, len(self.p)))


# ------------------------------------------------------------ lanterns
def hung(b, x, z, high, kind, size, seed, lit=0., drop=0., by=None, hook=True):
    """a lantern on a hook in the beam (high: its underside), and what the game needs to let it sway"""
    top = lights.beam_hook(b, (x, high, z)) if hook else v3(x, high, z)
    at = lights.hang(b, top, kind, size, seed, lit, drop, by=by)
    b.hooks.append((x, z, .22 * size + .02, at[1] - .26 * size, high - .004))
    return at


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
    b.plank((x + out / 2, high + .11, z - half - .34), (x + out / 2, high + .115, z + half + .33), out + .10, .22, UP, 'dark', 5, .012, .006, .03, ends='dark')      # an old beam over the fire, hewn, black on its underside
    b.plank((x + out / 2 + .03, high + .262, z - half - .42), (x + out / 2 + .03, high + .262, z + half + .42), out + .20, .065, UP, 'warm', 3, .012, 0, .05)      # the shelf over it
    P = np.array([[(x - .02, y, z - w), (x + o, y, z - w * .97), (x + o, y, z + w * .97), (x - .02, y, z + w)] for y, w, o in ((high + .28, half + .26, out - .03), (1.75, half + .10, out - .12), (2.30, half - .06, out - .17), (CEIL + .02, half - .12, out - .18))])
    U = np.stack(np.meshgrid([0, .4, 1.5, 1.9], [0, -.5, -1.0, -1.5]), -1)
    P[:, :, 0] -= .06
    P[:, 0, 2], P[:, 1, 2], P[:, 2, 2], P[:, 3, 2] = P[:, 0, 2] + .05, P[:, 1, 2] + .05, P[:, 2, 2] - .05, P[:, 3, 2] - .05
    b.grid(P, U, 'mud', flip=True)                                 # what holds them together, behind the stones
    y, k = high + .295, 0
    while y < CEIL - .02:
        h = min(r.uniform(.15, .23), CEIL + .03 - y)
        if CEIL - y - h < .08:
            h = CEIL + .03 - y
        w, o = np.interp(y + h / 2, [high + .28, 1.75, 2.30, CEIL], [half + .26, half + .10, half - .06, half - .12]), np.interp(y + h / 2, [high + .28, 1.75, 2.30, CEIL], [out - .03, out - .12, out - .17, out - .18])
        n = 3 + (k % 2) if w > .52 else 2 + (k % 2)
        c = np.concatenate([[0], np.cumsum(r.uniform(.7, 1.35, n))])
        c = z - w + 2 * w * c / c[-1]
        for a, e in zip(c[:-1], c[1:]):
            b.box((x + o / 2 + r.uniform(-.012, .012), y + h / 2, (a + e) / 2), (o / 2 + .02, h / 2 - .007, (e - a) / 2 - .007), ('fieldstone', 'flag', 'slab', 'flag')[int(r.integers(4))], 0, .022, .05)
        y, k = y + h, k + 1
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
    for k, (a, l) in enumerate(((.5, .30), (1.75, .27), (3.0, .29), (4.3, .26), (5.45, .28))):      # like a star, heads together: none goes on behind another
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([c + o * l + UP * .055, c + o * l * .55 + UP * .085, c + o * (.055 + .02 * (k % 2)) + UP * (.15 + .02 * (k % 2))], [.046, .050, .036], 11, 'bark', wob=.1)
    b.mark('embers', c + UP * .08), b.mark('fire', c + UP * .13)
    b.lamps.append(Lamp(c + v3(.10, .26, 0), .85, .12, 'ember'))
    # an arm of iron with a kettle on it
    a, t = v3(x + .05, .84, z + half - .04), v3(x - .08, .84, z + .02)
    b.tube([a - UP * .5, a + UP * .04], .013, 5, 'iron'), b.tube([a, (a + t) / 2 + UP * .015, t], .011, 4, 'iron')
    b.tube([t, t - UP * .10, t - UP * .125 + v3(0, 0, .010), t - UP * .115 + v3(0, 0, .026)], .0055, 7, 'iron')
    M_.kettle(b, None, .115, 4, math.pi / 2, 'copper', hangs=t - UP * .122 + v3(0, 0, .010))
    b.stop((x + out / 2, .7, z - half - .17), (out / 2, .7, .18)), b.stop((x + out / 2, .7, z + half + .17), (out / 2, .7, .18)), b.stop((x + .13, .40, z), (.27, .40, half))
    # on the shelf: jugs, a tin of wicks, a sleeping stone with a string round it
    y = high + .296
    for dz, what in ((-.78, 0), (-.52, 1), (-.22, 2), (.10, 3), (.44, 4), (.74, 5)):
        p = v3(x + out * .5, y, z + dz)
        if what in (0, 4):
            Kr.jug(b, p, .082 - .004 * what, .21 + .01 * what, seed=11 + what)
        elif what == 1:
            Kr.bowl(b, p, .095, .055, seed=3), [home.spool(b, p + v3(.030 * math.cos(q), .030, .030 * math.sin(q)), .014, .038, f, 5 + i, q, True) for i, (q, f) in enumerate(((.3, 'linen'), (2.4, 'sack'), (4.4, 'linen')))]
        elif what == 2:
            lights.stand(b, p, 'clay', .82, 31, .22)
        elif what == 3:
            wax.lit(b, p, 'pan', 6, .5, burns=False)
        else:
            Kr.cup(b, p, .036, .08, seed=6, turn=.8)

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
    for z in (-D + .05, D - .05):
        b.plank((-W, CEIL - .02, z), (W, CEIL - .02, z), .13, .13, UP, 'dark', 4, .012, 0, .08)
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
    b.tube(line, np.linspace(.038, .032, len(line)), 8, 'warm', wob=.05)
    for z in (1.36, .72):
        y = stair(z)
        b.tube([v3(SX0 - .02, y + .02, z), v3(SX0 - .025, y + .93, z)], .026, 7, 'warm', caps=False)
    b.plank((SX0 - .02, .06, 1.95), (SX0 - .02, .06, ST['to'] - .05), .13, .12, UP, 'dark', 3, .016, 0, .05)      # a sill along the foot of it all: up to here one walks
    b.stop((SX0 - .02, .55, 1.3), (.05, .55, .70)), b.stop((SX0 - .02, 1.4, -.2), (.05, 1.4, 1.35))
    # below them: barrels of oil, bundles of straw for the hoods, a chest, a cat's old basket
    zc = ST['to'] + .30
    M_.barrel(b, (2.05, .24, -1.18), .235, .60, 3, .4), M_.barrel(b, (1.98, .24, -.55), .215, .55, 8, 1.2, wood='grey')
    for x in (1.80, 2.30):
        b.plank((x, .12, -1.55), (x, .12, -.20), .09, .24, UP, 'dark', wob=.08)
    b.tube([v3(1.83, .30, -.55), v3(1.70, .29, -.55)], [.022, .018], 6, 'copper'), b.tube([v3(1.74, .27, -.55), v3(1.74, .35, -.55)], .010, 4, 'copper')
    Kr.bowl(b, (1.62, .0, -.55), .115, .065, look='clay' if 'clay' in Kr.LOOKS else 'wood', seed=8)
    field.bundle(b, (2.0, 0, .17), (.80, .30, .42), .06, 5)
    Kr.crate(b, (1.98, .0, .72), (.34, .17, .20), 0, 0, 'grey', seed=4)
    for k, (x, y, t) in enumerate(((1.80, .045, .1), (2.10, .045, -.12), (1.95, .105, .05))):      # candles for the winter, by the handful
        m_ = np.eye(4)
        c_, s_ = math.cos(t), math.sin(t)
        m_[:3, :3], m_[:3, 3] = [[c_, 0, s_], [0, 1, 0], [-s_, 0, c_]], (x, y, .72)
        wax.bunch(b, m_, 7, .24, 5 + k, .013)
    # on the wall over the barrels: hoops for lanterns, from big to small, a sickle for the straw, a coil of cord. In the corner straw as long as it grew
    for k, (z, y, rr) in enumerate(((-2.62, 1.62, .27), (-2.05, 1.72, .20), (-1.62, 1.66, .15), (-1.28, 1.74, .11))):
        q = v3(W - .045, y, z)
        for j in range(2 + (k == 0)):
            b.ring([q + v3(-.018 * j, math.cos(t) * (rr - .02 * j) - rr, math.sin(t) * (rr - .02 * j)) for t in np.linspace(0, TAU, 25)[:-1]], .009, 5, ('iron', 'rust')[(k + j) % 2])
        b.tube([q + v3(.05, .0, 0), q + v3(-.06, .02, 0)], .011, 5, 'dark')
    for k, (x, z, h) in enumerate(((2.30, -2.80, 1.50), (2.02, -2.86, 1.34), (2.24, -2.55, 1.22))):
        field.sheaf(b, (x, 0, z), h, .115, 3 + k, (.03, -.03), ears=True)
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
    Kr.basket(b, (-1.15, .22, z + .02), .22, .26), b.heap((-1.15, .40, z + .02), .19, .19, .10, 'straw', 2, 11, 3, .04)
    Kr.crate(b, (-.45, .22, z + .02), (.28, .14, .19), 0, 0, 'wood', seed=6)
    for k in range(5):                                            # what is left over of old lanterns: hoops, a chain, a pan
        q = v3(-.60 + .075 * k, .26 + .010 * (k % 3), z + .02 * (-1) ** k)
        b.ring([q + v3(math.cos(t) * (.085 - .006 * k), .014 * math.sin(2 * t + k), math.sin(t) * (.085 - .006 * k)) for t in np.linspace(0, TAU, 21)[:-1]], .0045, 6, ('iron', 'copper', 'rust')[k % 3])
    Kr.jug(b, (.12, .22, z), .12, .32, seed=21), Kr.jug(b, (.44, .22, z + .04), .10, .27, seed=22), Kr.crock(b, (.76, .22, z - .04), .12, .30, seed=23)
    # above: the patient
    p = v3(-.12, y + .035, z + .06)
    lights.stand(b, p + v3(-.28, 0, -.02), 'cage', 1.05, 12, 0, 1.2, bare=True)
    lights.straw_hood(b, p + v3(.10, .012, .10), .155, .17, 5)
    for k, (dx, dz, w) in enumerate(((.34, -.05, .16), (.42, .04, .14), (.36, .11, .12))):     # panes of horn, thin and bent
        q = p + v3(dx, .004 + .006 * k, dz)
        t = .5 * k
        X, Z = v3(math.cos(t), 0, math.sin(t)) * w / 2, v3(-math.sin(t), 0, math.cos(t)) * .10
        s = np.linspace(-1, 1, 5)
        P = np.array([[q + X * a + Z * e + UP * (.034 - .012 * k) * (1 - a * a) for a in np.linspace(-1, 1, 8)] for e in (1, -1)])
        cloth(b, P, np.stack(np.meshgrid(np.linspace(-1, 1, 8) * w / 2, [0, .2]), -1), 'wax', .005)
    M_.pliers(b, M_.lie(p + v3(.70, 0, .12), 1.2), .20, 3), M_.file(b, M_.lie(p + v3(.72, 0, .02), 1.75), .20, 4, 'half'), M_.hammer(b, M_.lie(p + v3(.78, 0, -.14), 1.3), 'round', .25, .032, 6)
    home.scissors(b, p + v3(.10, 0, -.16), .16, 3, .7), home.spool(b, p + v3(-.02, 0, -.12), .017, .045, 'sack', 2), M_.peg_nails(b, p + v3(.55, 0, -.20), 5, 9, .035, .035)
    Kr.bowl(b, p + v3(-.70, 0, .06), .10, .055, seed=9), wax.bunch(b, place(p + v3(-.70, .035, .06), .6, 0, 1.45), 5, .15, 4) if 0 else b.heap(p + v3(-.70, .022, .06), .078, .078, .024, 'linen', 9, 16, 4, .012)
    Kr.pitcher(b, p + v3(-1.16, 0, -.08), .068, .19, 2.2, seed=12), wax.lit(b, p + v3(-.96, 0, .13), 'pan', 9, 2.0, burns=False)
    lights.stand(b, p + v3(1.10, 0, -.05), 'horn', 1.1, 8, .50, metal='copper')
    b.mark('work', p + v3(-.1, 0, .1), 180)
    # a stool with three legs before it, pushed back a little
    s = v3(-.30, 0, z + .80)
    furniture.stool(b, s, .5, .46, .34, 5, kind='round', legs=3, stop=False)
    b.drum((s[0], .24, s[2]), .17, .24)
    b.mark('keeper', (-.30, 0, z + .80), 180)
    for x0_, x1_ in ((-1.72, -.86), (.66, 1.30)):                    # boards on the wall to both sides of the window, tools on them, each on its own nail
        n_ = round((x1_ - x0_) / .17)
        for k in range(n_):
            x = x0_ + (x1_ - x0_) * (k + .5) / n_
            b.plank((x, 1.22 + .012 * (k * 5 % 3), -D + .022), (x, 2.02 - .015 * (k * 3 % 4), -D + .022), (x1_ - x0_) / n_ - .005, .030, (0, 0, 1), ('warm', 'dark', 'wood')[k * 2 % 3], 2, .005, 0, .03)
    n_, zz = (0, 0, 1), -D + .038
    M_.saw(b, M_.hang((-1.52, 1.90, zz), n_, .05), .34, 2), M_.pliers(b, M_.hang((-1.25, 1.84, zz), n_, -.04), .24, 5), M_.hammer(b, M_.hang((-1.02, 1.88, zz), n_, .03), 'ball', .30, .042, 3)
    M_.shears(b, M_.hang((.80, 1.88, zz), n_, .04), .32, 4), M_.file(b, M_.hang((.98, 1.84, zz), n_, -.02), .24, 7), M_.hammer(b, M_.hang((1.16, 1.90, zz), n_, -.05), 'mallet', .28, .050, 8)


def pebble(b, at, r, rnd):
    """worn round by the brook"""
    b.lathe([(.001, -r * .62), (r * .75, -r * .42), (r, 0), (r * .70, r * .45), (.001, r * .60)], 7, at, ('flag', 'slab', 'mud', 'rust', 'plaster')[int(rnd.integers(5))], .10, squash=(1.2, .9))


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
            i = len(b.p)
            t = ('clay', 'buff', 'horn', 'horn', 'horn', 'horn', 'pour')[int(r.integers(7))]
            t_ = t == 'horn'
            if t_:                                      # open: one sees the pebbles, to the brim and over it
                h *= .86
                t = ('clay', 'buff', 'honeyed', 'clay')[int(r.integers(4))]
                b.jar(q, rr, h, t, 18, .80, .86, full='flag')
                for j in range(9):
                    a, d = j * 2.4, rr * .54 * math.sqrt(j / 9)
                    pebble(b, q + v3(math.cos(a) * d, h * .90 + .020 - .10 * d, math.sin(a) * d), r.uniform(.014, .021), r)
            else:
                b.jar(q, rr, h, t, 18, .62, .70, lid=('wood', 'linen')[int(r.integers(2))])
                if r.random() < .6:                              # a cord round its neck, with a knot
                    b.ring([q + v3(math.cos(a) * rr * .66, h * .885, math.sin(a) * rr * .66) for a in np.linspace(0, TAU, 13)[:-1]], .006, 4, 'rope')
                    b.tube([q + v3(rr * .68, h * .885, 0), q + v3(rr * .92, h * .80, .012), q + v3(rr * 1.02, h * .62, .010)], .004, 4, 'rope')
            b.instead.append((i, len(b.p)))
            k_ = top = .80 if t_ else .62
            lights.round_(b.simple, [(.001, .001), (.62 * rr, 0), (rr, h * .42), (.70 * rr, h * .80), (k_ * rr, h * .88), (top * rr * 1.08, h)], 8, q, t, 0, .2)
            b.simple.lathe([(top * rr * 1.08, h - .001), (.001, h + (.012 if t_ else .034))], 8, q, 'flag' if t_ else 'linen', 0, .2)
            z += 2 * rr + r.uniform(.02, .05)
    b.stop((x + .15, .95, 1.22), (.16, .95, .82)), b.stop((x + .23, .40, 1.22), (.24, .40, .72))
    # below them sacks and a pail
    Kr.shut_sack(b, (x + .27, 0, .72), .19, .40, 3, (.04, .02))
    Kr.basket(b, (x + .26, 0, 1.24), .21, .22), b.heap((x + .26, .14, 1.24), .18, .18, .06, 'flag', 6, 12, 3, .05)
    i = len(b.p)
    Cl.bucket(b, (x + .25, 0, 1.74), .165, .29, 'wood', 1.1, 6)
    b.instead.append((i, len(b.p)))
    b.simple.lathe([(.001, .002), (.13, 0), (.148, .15), (.149, .15), (.165, .29), (.148, .29), (.118, .03), (.001, .03)], 10, (x + .25, 0, 1.74), 'wood', 0, .1)
    # the bowl by the window: whoever passes takes a pebble from the road and lays it in here
    q = v3(.80, .985, D - .20)
    b.plank((.22, .955, D - .17), (1.38, .955, D - .17), .36, .05, UP, 'warm', 2, .012, 0, .04)
    b.bowl(q, .17, .085, 'copper', 13), b.heap(q + UP * .04, .14, .14, .035, 'flag', 3, 11, 3, .035)
    for k in range(9):
        a, d = k * 2.4, .03 + .011 * k
        pebble(b, q + v3(math.cos(a) * d, .082 - .1 * d, math.sin(a) * d), .021, r)
    b.mark('pebbles', q + UP * .09)
    for x in (.34, 1.26):
        b.plank((x, .72, D - .03), (x, .93, D - .28), .05, .04, UP, 'dark')
    for j, (m_, y) in enumerate(((6, .078), (5, .206), (6, .334), (4, .462))):      # below it wood for the fire, split and round
        for i in range(m_):
            q_ = v3(.80 + (i - (m_ - 1) / 2) * .158 + r.uniform(-.008, .008), y, D - .19)
            b.tube([q_ + v3(0, 0, .16), q_ + v3(0, 0, r.uniform(-.17, -.13))], r.uniform(.070, .079), 9, 'bark', wob=.09)
    b.stop((.80, .5, D - .17), (.60, .5, .18))
    Kr.jug(b, (.42, .98, D - .18), .068, .18, seed=31), home.plant(b, (1.22, .98, D - .19), .062, 'sage', 4)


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
    b.big.append((0, len(b.p)))
    b.house(ceiling), hearth(b), bench(b), stairs(b), pebbles(b)
    # ---- the lanterns under the beams: where one walks they hang high, over bench and window lower
    k = 0
    high = CEIL - .168                                           # the underside of the beams
    # x, beam, kind, size, how strong it burns, how much chain. Over the bench they hang low, where one walks high
    for x, i, kind, size, lit, drop in (
            (-2.05, 0, 'cage', .95, 0, .16), (-1.50, 0, 'horn', 1.0, 0, .30), (.86, 0, 'clay', .90, 0, .10), (1.36, 0, 'brim', .95, 0, .20),
            (-1.78, 1, 'brim', .95, .12, .10), (-1.18, 1, 'clay', .92, 0, .03), (.10, 1, 'cage', .92, 0, 0), (.72, 1, 'copper', .95, 0, .06), (1.30, 1, 'horn', .90, 0, .10),
            (-1.30, 2, 'cage', .90, 0, 0), (.02, 2, 'box', .84, 0, 0), (.80, 2, 'brim', .90, 0, 0),
            (-.98, 3, 'horn', .95, 0, 0), (.42, 3, 'clay', .85, 0, 0),
            (-1.42, 4, 'clay', .84, 0, 0), (-.30, 4, 'brim', .90, 0, 0), (.62, 4, 'horn', 1.0, .62, 0),
            (-1.96, 5, 'box', .84, 0, 0), (.16, 5, 'copper', .88, 0, 0), (1.04, 5, 'clay', .86, 0, 0),
            (-2.10, 6, 'horn', .96, .55, 0), (-.46, 6, 'box', .82, 0, 0), (.72, 6, 'cage', .90, .16, 0),
            (-2.22, 7, 'brim', .92, 0, 0), (.34, 7, 'horn', .92, 0, 0), (1.02, 7, 'copper', .85, 0, 0)):
        hung(b, x, b.beams[i], high, kind, size, 100 + 7 * k, lit, drop)
        k += 1
    b.hung = k
    # ---- a rug before the hearth, a chair of bent branches with a fleece on it, a basket of wool beside it
    rug(b, (-.62, .012, .38), .78, .56, .12)
    chair(b, (-1.28, 0, .62), math.radians(205))
    Kr.basket(b, (-.62, 0, 1.22), .17, .17)
    for i, (q, t) in enumerate(((v3(-.67, .085, 1.19), 'wool'), (v3(-.56, .085, 1.27), 'indigo'), (v3(-.61, .150, 1.22), 'linen'))):
        home.wool_ball(b, q, .058, t, 3 + i, i * 2., tail=False)
    b.drum((-.62, .1, 1.22), .17, .1)
    # ---- by the door: a peg board with coat, scarf and rope, boots under it, the long pole
    zz = D - .03
    b.plank((-.58, 1.62, zz), (.12, 1.62, zz), .11, .03, (0, 0, 1), 'warm', wob=.05)
    for x in (-.48, -.02):
        b.tube([v3(x, 1.62, zz), v3(x, 1.65, zz - .09)], .012, 5, 'dark')
    coat(b, v3(-.46, 1.60, zz - .07), 'indigo', .92, 'leather'), coat(b, v3(-.04, 1.60, zz - .06), 'leather', .78, 'sack')
    for x, z_, turn, lies in ((-.50, .20, .25, 0), (-.36, .22, -.10, 0), (-.08, .24, .5, 1)):      # one has fallen over
        q = Round(5 + lies)
        boot(q)
        b.take(q, place((x, .064 * lies, D - z_), turn, 0, 1.52 * lies))
    b.tube([v3(-2.36, .02, 2.72), v3(-2.42, 2.45, 2.98)], [.020, .014], 6, 'warm')            # the pole that lights the lamps
    b.tube([v3(-2.42, 2.45, 2.98), v3(-2.42, 2.56, 2.97), v3(-2.36, 2.60, 2.93)], [.012, .010, .006], 5, 'iron')
    Cl.broom(b, (-2.13, 0, D - .16), math.pi, 4, 1.35, .10)
    b.stop((-2.28, .6, D - .20), (.20, .6, .20)), b.stop((-.24, .5, D - .13), (.36, .5, .15))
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


def coat(b, at, tile, k=1., trim='leather'):
    """a thick coat on its peg: shoulders, folds that grow towards the hem, sleeves with cuffs, toggles down the front"""
    at = np.asarray(at, float)
    n = 26
    an = np.linspace(0, TAU, n + 1)
    rows = [(.040, .030, .005, 0), (.075, .046, -.030, 0), (.135, .060, -.065, .05), (.178, .070, -.125, .15), (.182, .078, -.26, .35), (.190, .086, -.46, .7), (.215, .098, -.68, 1.), (.240, .108, -.90, 1.25)]
    ph = b.r.random() * 6
    f = lambda i: rows[i][3] * (.017 * np.sin(6 * an + ph + .25 * i) + .008 * np.sin(11 * an + 2 * ph))
    P = np.array([np.stack([np.cos(an) * (x + f(i)), 0 * an + y * k + .012 * q * np.sin(3 * an + ph), -np.sin(an) * (z + f(i)) - z * .35], 1) + at for i, (x, z, y, q) in enumerate(rows)])[::-1]
    P[..., 2] = np.minimum(P[..., 2], at[2] + .055)               # flat against the wall behind it
    b.grid(P, np.stack(np.meshgrid(an * .17, [-y * k for _, _, y, _ in rows][::-1]), -1), tile, b.group())
    q = P[0].mean(0) + UP * .03                                   # dark inside
    b.tris(np.array([[q, q + (P[0][j] - q) * .97 + UP * .03 * 0, q + (P[0][j + 1] - q) * .97] for j in range(n)])[:, ::-1], np.zeros((n, 3, 2)), 'coal')
    front = lambda y: np.interp(-y, [-w[2] * k for w in rows], [-w[1] * 1.35 for w in rows])
    ys = np.linspace(-.05 * k, -.88 * k, 9)
    b.grid(np.array([[at + v3(x + .010 * math.sin(4 * y), y, front(y) - .016 - .004 * (x == 0)) for x in (.022, 0, -.022)] for y in ys[::-1]])[:, ::-1], np.stack(np.meshgrid([0, .02, .04], ys[::-1]), -1), trim, b.group())
    for y in (-.16, -.30, -.44, -.58):
        q = at + v3(.010 * math.sin(4 * y * k), y * k, front(y * k) - .028)
        b.tube([q - v3(.030, .003, 0), q, q + v3(.030, .003, 0)], [.006, .010, .006], 6, 'warm')
    for s in (-1, 1):
        q = at + v3(s * .150, -.105 * k, -.030)
        b.tube(b.bend([q + v3(-s * .040, .020, .004), q + v3(s * .020, -.030, 0), q + v3(s * .054, -.13 * k, -.008), q + v3(s * .066, -.28 * k, -.020), q + v3(s * .060, -.50 * k, -.040)], 3), [.018, .034, .044, .050, .054, .056, .056, .055, .054, .053, .051, .049, .047], 10, tile, wob=.05, caps=False)
        e = q + v3(s * .060, -.50 * k, -.040)
        b.lathe([(.001, -.012), (.040, -.014), (.056, -.022), (.057, .045), (.046, .050)], 11, e, trim, .03)
    b.ring([at + v3(math.cos(t) * .050, -.004, -math.sin(t) * .036 - .012) for t in np.linspace(0, TAU, 13)[:-1]], .015, 6, trim)      # its collar


def boot(q, tile='leather'):
    """a boot of its own height, sole and turned-down top"""
    sole = [(math.sin(t) * (.044 if math.cos(t) > 0 else .040) * (1 + .12 * math.cos(2 * t)), -.055 - math.cos(t) * -.110) for t in np.linspace(0, TAU, 15)[:-1]]
    q.slab([(x, z) for x, z in sole][::-1], 0, .022, 'dark', bev=.003)
    q.tube([v3(0, .050, .045), v3(0, .056, .015), v3(0, .056, -.040), v3(0, .050, -.095), v3(0, .044, -.140), v3(0, .038, -.160)], [.030, .043, .044, .043, .034, .016], 10, tile, wob=.02)
    q.tube([v3(0, .050, .005), v3(0, .11, .008), v3(.002, .19, .006), v3(.004, .265, .002)], [.044, .043, .050, .056], 11, tile, wob=.03, caps=False)
    q.lathe([(.056, -.050), (.064, -.052), (.066, -.004), (.058, .006), (.050, .002), (.046, -.05), (.001, -.05)], 12, (.004, .268, .002), 'sack', .03)
    q.tube([v3(-.040, .085, -.030), v3(-.020, .102, -.045), v3(.020, .102, -.045), v3(.040, .085, -.030)], .005, 4, 'rope')


def folded(b, at, half, tile, turn=0., n=3):
    """linen, folded: as many layers as one sees, soft at the fold"""
    for k in range(n):
        b.box(np.asarray(at, float) + v3(.004 * math.sin(3 * k + turn * 40), .011 + .021 * k, .003 * math.cos(5 * k)), (half[0], .0112, half[1]), tile, turn + .012 * math.sin(k * 2.1), .009)


def book(b, at, deep, high, thick, tile, lean=0., flat=False):
    """bound: two boards, a round back with bands, the paper set in a little. It stands, its back to the room (+x)"""
    q = Round(int(b.r.integers(1e6)))
    for e in (-1, 1):
        q.box((0, high, e * (thick - .003)), (deep, high, .0035), tile, 0, .001)
    q.box((-.004, high, 0), (deep - .006, high - .006, thick - .006), 'linen', 0, 0, .0)
    q.tube([v3(deep - .002, .001, 0), v3(deep - .002, 2 * high - .001, 0)], thick, 9, tile, flat=.45, up=v3(1, 0, 0))
    for y in (.25, .75):
        q.tube([v3(deep - .001, 2 * high * y - .005, 0), v3(deep - .001, 2 * high * y + .005, 0)], thick + .0025, 9, 'dark', flat=.5, up=v3(1, 0, 0))
    b.take(q, place(at, 0, 0 if flat else lean, 0) @ (place((0, thick, 0), 0, -math.pi / 2) if flat else np.eye(4)))


def herbs(b, at, long, r, tile, seed):
    """a bunch hung up to dry, heads down: stems, each with its leaves"""
    q = np.random.default_rng(seed)
    at = np.asarray(at, float)
    b.ring([at + v3(math.cos(t) * .017, -.02, math.sin(t) * .017) for t in np.linspace(0, TAU, 9)[:-1]], .006, 4, 'rope')
    for k in range(13):
        a = TAU * k / 13 + q.uniform(-.2, .2)
        o, w = v3(math.cos(a), 0, math.sin(a)), r * q.uniform(.35, 1.1)
        l = long * q.uniform(.8, 1.1)
        line = [at + o * .010 + UP * .05, at + o * .012 - UP * .03, at + o * w * .55 - UP * l * .5, at + o * w - UP * l]
        b.tube(line, .0035, 3, 'straw', caps=False)
        for j in range(5):
            t = .42 + .145 * j
            c = (line[2] + (line[3] - line[2]) * (t - .5) * 2) if t > .5 else (line[1] + (line[2] - line[1]) * t * 2)
            f = a + (-1) ** j * q.uniform(.6, 1.6)
            d = unit(v3(math.cos(f), -1.1, math.sin(f)))
            side = unit(np.cross(d, UP)) * .017
            m = q.uniform(.055, .085)
            P = np.array([[c - side * .2, c + side * .2], [c + d * m * .5 - side, c + d * m * .5 + side], [c + d * m - side * .1, c + d * m + side * .1]])
            U = np.stack(np.meshgrid([0, .035], [0, m * .5, m]), -1) + q.random(2)
            g = b.group()
            b.grid(P, U, tile, g), b.grid(P, U, tile, g, flip=True)


def cloth(b, P, U, tile, thick):
    """something woven or a fleece, with two sides and an edge all round. P (rows, columns, 3): seen from its outer side columns run to the right, rows up"""
    P = np.asarray(P, float)
    n = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)))
    soft = np.ones(P.shape[:2])
    soft[[0, -1]], soft[:, [0, -1]] = .55, .55
    A, B = P + n * (thick / 2 * soft)[..., None], P - n * (thick / 2 * soft)[..., None]
    g = b.group()
    b.grid(A, U, tile, g), b.grid(B, U, tile, g, flip=True)
    rim = lambda Q: np.concatenate([Q[0], Q[1:, -1], Q[-1, ::-1][1:], Q[::-1, 0][1:]])
    a, c = rim(A), rim(B)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(a, axis=0), axis=1))])
    b.grid(np.stack([c, a]), np.stack(np.meshgrid(L, [0, thick]), -1), tile, g)


def pillow(b, m, half, high, tile, turn=0., n=7, tilt=0.):
    """stuffed, sewn all round: closed above and below"""
    s, t = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, n))
    full = np.clip((1 - s ** 4) * (1 - t ** 4), 0, 1) ** .5
    x, z = s * half[0] * (1 - .07 * (1 - t * t)), t * half[1] * (1 - .07 * (1 - s * s))
    sub = Bag(int(b.r.integers(1e6)))
    g = sub.group()
    U = np.stack([x, z], -1)[::-1]
    for up in (1, -1):
        sub.grid(np.stack([x, up * high * full * (1 if up > 0 else .55), z], -1)[::-1], U, tile, g, flip=up < 0)
    b.take(sub, place(m, turn, tilt))


def chair(b, at, turn):
    """a rocking chair somebody made to last: two heavy runners, posts as thick as a wrist, broad arms worn round, a back of five bent slats. A stuffed seat, a fleece over the back"""
    s = Round(int(b.r.integers(1e6)))
    run = lambda z: .035 + .125 * (z / .52) ** 2                     # how high the runner's middle is
    for e in (-1, 1):
        x = .265 * e
        line = [v3(x, run(z), z) for z in np.linspace(-.56, .50, 10)]
        s.tube(line, [.026, .032, .034, .034, .034, .034, .034, .034, .032, .026], 6, 'dark', wob=.03, up=v3(1, .9, 0))
        s.tube(s.bend([(x, run(.24) + .01, .24), (x * 1.02, .30, .245), (x * 1.04, .48, .24), (x * 1.05, .665, .235)], 2), [.030, .031, .027, .030, .026, .026, .028], 8, 'warm', wob=.04)      # front post, up to the arm
        s.tube(s.bend([(x, run(-.22) + .01, -.22), (x, .42, -.235), (x * .97, .80, -.335), (x * .93, 1.17, -.46)], 3), np.linspace(.032, .024, 10), 8, 'warm', wob=.04)                     # back post
        s.lathe([(.001, -.03), (.030, -.024), (.036, .0), (.028, .026), (.001, .036)], 8, (x * .93, 1.19, -.465), 'warm', .02)                                                                 # its knob
        s.plank((x * 1.03, .69, -.325), (x * 1.09, .682, .325), .095, .036, UP, 'warm', 4, .013, .012, .05, ends='warm')
        s.tube([(x, .22, -.215), (x, .20, .235)], .017, 6, 'dark', caps=False)
    s.tube([(-.265, .27, .243), (.265, .27, .243)], .019, 6, 'dark', caps=False)
    s.slab([(-.30, -.265), (.30, -.265), (.315, .29), (-.315, .29)], .385, .43, 'warm', 'warm', .012, bottom=True)
    back = lambda y: np.interp(y, [.42, .80, 1.17], [-.235, -.335, -.46])                     # how far back it leans at that height
    s.plank((-.255, 1.085, back(1.085)), (.255, 1.085, back(1.085)), .036, .135, UP, 'warm', 4, .012, .022, .04)   # the crest, wide enough for a head
    for k in range(5):
        x = -.18 + .09 * k
        ys = np.linspace(.42, 1.06, 5)
        P = [v3(x * (1 - .06 * (y - .42)), y, float(back(y)) - .018 * math.sin((y - .42) / .64 * math.pi)) for y in ys]
        s.tube(P, [.020, .026, .027, .026, .020], 6, 'warm', wob=.03, flat=.5, up=v3(0, 0, 1), caps=False)
    pillow(s, (0, .475, .02), (.265, .245), .060, 'leather', 0, 8)
    # the fleece: over the crest, down in front to the seat, behind it half as far
    path = np.array([(y, back(y) + o) for y, o in ((.545, .085), (.66, .075), (.84, .065), (1.00, .062), (1.12, .062), (1.195, .035), (1.195, -.040), (1.10, -.066), (.95, -.062), (.80, -.060))])
    U = np.linspace(-1, 1, 7)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    r = np.random.default_rng(12)
    P = np.array([[v3(q * w * (1 + .04 * math.sin(3 * k + 4 * q)), y + (.05 * (r.random() - .5) if k in (0, len(path) - 1) else 0), z + .010 * math.sin(5 * q + k)) for q in U] for k, ((y, z), w) in enumerate(zip(path, (.17, .20, .205, .20, .205, .21, .21, .205, .20, .17)))])
    cloth(s, P, np.stack(np.meshgrid(U * .4, L * 2), -1), 'ochre', .040)
    b.take(s, place(at, turn))
    q = place(at, turn) @ np.array([0, .4, -.09, 1])
    b.stop((q[0], .4, q[2]), (.29, .4, .39), turn)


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
                    e = [q[k] + o + UP * lo, q[k] + o - n * .014 + UP * lo, q[k] + o - n * .014 + UP * hh[k], q[k] + o + UP * hh[k]]
                    b.quads([e], [[(0, 0), (.05, 0), (.05, 1), (0, 1)]], 'dark', flip=k == 0)
                e = [P(s + w - .012) - n * .013, P(s + w + .012) - n * .013]      # and behind the gap it is dark, not day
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
    for s in (-1, 1):                                                # and a beam along the top of each wall, where straw and boards meet
        b.tube([v3(s * (XU - .045), at(s * (XU - .045), z) - .045, z) for z in np.linspace(ZB, ZF, 7)], .085, 7, 'dark', wob=.05, caps=False)
        for z in (ZB + .045, ZF - .045):
            xs = np.array([s * 2.70, s * 2.35, s * 1.75, s * 1.1, .10 + s * .06])
            b.tube(b.bend([v3(x, at(x, z) - .05, z) for x in xs], 2), .075, 7, 'dark', wob=.05, caps=False)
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
                b.plank((p + .002, F - .025 + r.uniform(-.002, .002), m), (q - .002, F - .025 + r.uniform(-.002, .002), m), w + .001, .05, UP, ('warm', 'warm', 'wood')[int(r.integers(3))], wob=.015)
        z += w
    b.plank((x0 + .02, F - .09, z0), (x0 + .02, F - .09, z1), .05, .19, UP, 'dark', 2, .008, 0, .05)
    b.plank((x0, F - .09, z1 - .02), (XU, F - .09, z1 - .02), .05, .19, UP, 'dark', 1, .008, 0, .05)
    b.plank((SX1 + .13, F - .06, z0), (SX1 + .13, F - .06, z1), .28, .12, UP, 'dark', 2, .008, 0, .03)      # the ledge over the stone wall
    b.plank((SX0 - .05, F - .02, ST['to'] - .02), (SX1 + .05, F - .02, ST['to'] - .02), .10, .05, UP, 'dark', 1, .01)


def rail(b):
    """round the well a parapet of boards, a broad rail on it that many hands have worn. On its corner stands a lantern"""
    x, z0, z1 = WELL['x'][0] - .06, WELL['z'][0] - .03, WELL['z'][1] + .06
    x1, H = XU - .02, .94
    for a, c in ((v3(x, F, z0), v3(x, F, z1)), (v3(x, F, z1), v3(x1, F, z1))):
        L, d = np.linalg.norm(c - a), unit(c - a)
        n = v3(-d[2], 0, d[0])
        m = max(3, round(L / .155))
        for k in range(m):                                        # each board as long as it was, all of them under the rail
            q = a + d * L * (k + .5) / m
            b.plank(q + UP * .0, q + UP * (H - .035), L / m - .004, .034, n, ('warm', 'wood', 'warm', 'dark')[int(b.r.integers(4))], 1, .006, 0, .03)
        for y in (.13,):
            b.plank(a + UP * y - n * .034, c + UP * y - n * .034, .034, .09, UP, 'dark', 2, .008, 0, .04)
        b.plank(a - d * .055 + UP * H, c + d * (.055 if c[0] == x else .0) + UP * H, .125, .055, UP, 'warm', 5, .017, 0, .04)
        m_, half = (a + c) / 2, np.abs(c - a) / 2
        b.stop((m_[0], F + H / 2, m_[2]), (max(half[0], .05), H / 2, max(half[2], .05)))
    for p in (v3(x, F, z0 - .02), v3(x, F, z1)):                  # a thick post at the free end and one in the corner, both under the rail
        b.plank(p, p + UP * (H - .02), .105, .105, (0, 0, 1), 'dark', 2, .016, 0, .05)
    lights.stand(b, v3(x, F + H + .028, z1), 'horn', 1.05, 41, .6)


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
        pillow(b, q + v3(dx, .262, dz), (.23, .155), .085, f, t, 9, -.10)
    f = p(A[4], 1.70, .52)
    at = lights.hang(b, c + v3(-.10, y1 + .72, -.18), 'copper', 1.15, 43, 1.1, .50)
    b.lamps[-1].r = .10
    b.lamps.append(Lamp(at - UP * .30, .5, .10))                  # thin copper lets it through below
    b.lamps[-2].power = .6
    for t in np.linspace(0, TAU, 7)[:-1]:                         # to stand on when one climbs in
        pass
    s0 = p((A[0] + A[1]) / 2 - .0, 0, 1.33)
    s0[1] = F
    b.lathe([(.17, 0), (.18, .17), (.186, .19)], 18, s0, 'bark', .04, .3), b.lathe([(.186, .19), (.17, .20), (.001, .20)], 18, s0, 'end', .04, .3)
    b.drum((c[0], F + 1., c[2]), R * 1.03, 1.0), b.drum((s0[0], F + .1, s0[2]), .19, .1)
    b.mark('bed', q + UP * .3)
    for d, tl in ((-.10, 'leather'), (.12, 'leather')):           # slippers before it
        w = p((A[0] + A[1]) / 2 + .42, 0, 1.30) + v3(d, 0, .03)
        w[1] = F
        z_ = Round(9)
        z_.slab([(math.sin(t) * .042, -math.cos(t) * .115) for t in np.linspace(0, TAU, 15)[:-1]], 0, .014, 'leather', bev=.002)
        z_.tube([v3(0, .024, .010), v3(0, .034, -.030), v3(0, .032, -.075), v3(0, .022, -.112)], [.040, .042, .040, .018], 10, 'wool', wob=.02, up=v3(1, 0, 0))
        z_.tube([v3(-.040, .030, .005), v3(-.038, .034, .060), v3(-.022, .036, .100), v3(.0, .037, .110), v3(.022, .036, .100), v3(.038, .034, .060), v3(.040, .030, .005)], .012, 6, 'sack')
        b.take(z_, place(w, A[0] + d * 2))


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
    pillow(b, (x0 + .16, y + .262, z + .04), (.20, .19), .080, 'wool', math.pi / 2 + .12, 9, 1.22)
    P = np.array([[(x, yy + .015 * math.sin(k * 1.9 + i), zz) for k, x in enumerate(np.linspace(.52, 1.02, 6))] for i, (yy, zz) in enumerate(((F + .10, z - .325), (F + .30, z - .33), (y + .03, z - .325), (y + .112, z - .22), (y + .125, z - .02), (y + .115, z + .14)))])
    cloth(b, P[:, ::-1] if np.cross(P[2, 1] - P[2, 0], P[3, 0] - P[2, 0])[1] < 0 else P, np.stack(np.meshgrid(np.linspace(0, .9, 6), np.linspace(0, 1.6, 6)), -1), 'sage', .022)
    o = OPEN['up_front'][0]
    s = v3(.50, o['low'] + .012, ZF + .05)
    Kr.cup(b, s, .036, .075, seed=17, turn=.4)
    b.mark('seat', (0, y + .10, z), 0)
    Kr.basket(b, (-1.88, F, ZF - .30), .24, .30), b.drum((-1.88, F + .15, ZF - .30), .24, .15)
    for k in range(6):                                            # finished little hoods, waiting for their lanterns
        a = k * 2.4
        lights.straw_hood(b, v3(-1.88 + math.cos(a) * .10, F + .21 + .034 * k, ZF - .30 + math.sin(a) * .10), .11, .12, 60 + k)


def winch(b):
    """lets the great lantern down to the road: a drum as thick as a trunk between two trestles that stand on a frame of beams, a wheel with seven grips, a rope that goes up and out
    through the small hole in the gable"""
    c = v3(-2.06, F + .88, 1.95)
    ax = v3(1, 0, 0)
    X = (-.36, .36)
    for x in X:
        foot = v3(c[0] + x, F + .055, c[2])
        b.plank(foot - v3(0, 0, .46), foot + v3(0, 0, .46), .13, .11, UP, 'dark', 2, .014, 0, .05)                    # what it stands on
        for e in (-1, 1):
            b.plank(v3(c[0] + x, F + .09, c[2] + .34 * e), c + v3(x, .03, .045 * e), .105, .10, ax, 'warm', 3, .014, 0, .06)
        b.box(c + v3(x, .03, 0), (.062, .115, .125), 'dark', 0, .022, .04, along=2)                                 # the block both lean on, the axle runs in it
        b.lathe([(.034, -.075), (.052, -.075), (.052, .075), (.034, .075)], 10, c + v3(x, 0, 0), 'iron', .0, axis=ax)
    for e in (-1, 1):                                             # and between the two feet
        b.plank(v3(c[0] + X[0] + .06, F + .045, c[2] + .30 * e), v3(c[0] + X[1] - .06, F + .045, c[2] + .30 * e), .10, .08, UP, 'dark', 1, .012, 0, .05)
    b.tube([c + ax * -.46, c + ax * .60], .032, 8, 'iron')
    R0 = .115
    b.lathe([(.034, -.285), (.215, -.285), (.225, -.270), (.215, -.250), (R0, -.245), (R0 - .004, 0), (R0, .245), (.215, .250), (.225, .270), (.215, .285), (.034, .285)], 14, c, 'warm', .01, axis=ax)
    n, q = 9, .023                                                # the rope, really wound: turn beside turn
    ts = np.linspace(0, TAU * n, n * 11 + 1)
    rr = R0 + q * .85
    d = OPEN['up_front'][1]
    out = v3((d['from'] + d['to']) / 2, (d['low'] + d['high']) / 2 + .02, ZF)
    ridge = out + v3(0, .16, -.55)
    up = ridge + v3(0, .065, 0) - c
    a1 = math.atan2(up[1], up[2]) + math.acos(rr / math.hypot(up[1], up[2]))      # where it leaves the drum, straight towards the roller
    coil = np.array([c + v3(-.215 + .43 * t / ts[-1], math.sin(a1 - ts[-1] + t) * rr, math.cos(a1 - ts[-1] + t) * rr) for t in ts])
    b.tube(coil, q, 5, 'rope')
    b.tube([coil[-1], (coil[-1] + ridge + v3(0, .065, 0)) / 2 - UP * .02, ridge + v3(0, .065, -.02)], .021, 6, 'rope', caps=False)
    b.tube([ridge + v3(0, .065, -.02), ridge + v3(0, .055, .05), out + v3(0, .02, .30)], .021, 6, 'rope', caps=False)
    # the wheel: felloes, seven spokes that go on as grips
    w = c + ax * .565
    b.lathe([(.335, -.030), (.425, -.030), (.435, -.018), (.435, .018), (.425, .030), (.335, .030), (.330, 0), (.335, -.030)], 21, w, 'warm', .004, axis=ax)
    for k in range(7):
        a = TAU * k / 7 + .22
        o = v3(0, math.cos(a), math.sin(a))
        b.plank(w + o * .05, w + o * .345, .050, .038, ax, 'dark', 1, .009, 0, .05)
        b.tube([w + o * .43, w + o * .455, w + o * .51, w + o * .56], [.017, .015, .022, .018], 7, 'warm')
        b.lathe([(.013, -.004), (.013, .004), (.001, .007)], 6, w + o * .38 + ax * .031, 'iron', axis=ax)
    b.lathe([(.034, -.070), (.080, -.065), (.090, -.045), (.090, .040), (.070, .060), (.001, .066)], 12, w, 'dark', .015, axis=ax)
    # a wedge on a cord that keeps it from turning
    b.box(v3(w[0] - .02, F + .05, c[2] + .20), (.05, .05, .11), 'grey', .3, .012)
    b.lathe([(.020, -.050), (.095, -.046), (.062, -.016), (.062, .016), (.095, .046), (.020, .050)], 12, ridge, 'warm', .0, axis=ax)       # the roller it runs over
    b.tube([ridge - ax * .085, ridge + ax * .085], .016, 6, 'iron')
    top = float(form.inner(ridge[0], ridge[2]))
    for x in (-.068, .068):
        b.plank(ridge + v3(x, -.045, 0), v3(ridge[0] + x, top, ridge[2]), .060, .020, ax, 'iron', wob=.02)
    b.stop((c[0], F + .5, c[2]), (.44, .5, .40)), b.stop((w[0], F + .5, w[2]), (.05, .5, .40))
    b.mark('winch', w, 90)
    k = np.linspace(0, TAU * 4.6, 60)                             # what is left of the rope lies in a coil
    flat = np.array([v3(-2.38, F, 2.86) + v3(math.cos(t) * (.075 + .034 * (t / TAU) if t < TAU * 3.6 else .165), .022 + (.040 if t > TAU * 3.6 else 0), math.sin(t) * (.075 + .034 * (t / TAU) if t < TAU * 3.6 else .165)) for t in k])
    b.tube(flat, .021, 5, 'rope')


def chamber(b):
    b.house(shell), rail(b), bed(b), seat(b), winch(b)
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
    b.bowl(c + v3(-.14, .782, .02), .19, .10, 'glaze', 20), b.lathe([(.001, .06), (.155, .062)][::-1], 14, c + v3(-.14, .782, .02), 'iron', .0)
    Kr.pitcher(b, c + v3(.27, .782, -.02), .085, .26, 2.4, seed=5)
    Kr.basket(b, c + v3(-.18, .256, 0), .15, .16), b.heap(c + v3(-.18, .38, 0), .12, .12, .06, 'linen', 5, 9, 2, .03)
    for k in range(3):
        folded(b, c + v3(.20, .256 + .064 * k, .01 * k), (.13 - .01 * k, .12), ('linen', 'sack', 'wool')[k], .06 * k)
    b.lathe([(.001, -.008), (.13, -.006), (.14, .0), (.12, .006), (.001, .012)], 14, c + v3(-.10, 1.36, -.24), 'copper', .01, axis=(0, 0, 1))
    t = c + v3(.26, 1.22, -.17)                                      # a towel over its rod
    for x in (-.17, .17):
        b.tube([t + v3(x, 0, -.10), t + v3(x, 0, .012)], .012, 6, 'dark')
    b.tube([t + v3(-.20, 0, 0), t + v3(.20, 0, 0)], .012, 8, 'warm')
    path = [(-.44, .020), (-.30, .024), (-.12, .020), (-.02, .017), (.016, .008), (.016, -.008), (-.02, -.017), (-.14, -.018), (-.30, -.020)]
    X_ = np.linspace(-1, 1, 7)
    P = np.array([[t + v3(e * .125, y, z + .007 * math.sin(4 * e + 1) * min(1, -y * 5 if y < 0 else 0)) for e in X_] for y, z in path])
    cloth(b, P, np.stack(np.meshgrid(X_ * .125, np.linspace(0, .8, 9)), -1), 'linen', .009)
    for y in (-.40, -.375):                                        # its two woven stripes
        P = np.array([[t + v3(e * .124, y + d_, .0285 + .007 * math.sin(4 * e + 1)) for e in X_] for d_ in (0, .012)])
        b.grid(P, np.stack(np.meshgrid(X_ * .125, [0, .012]), -1), 'indigo')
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
    b.box(c + v3(-.290, .375, 0), (.008, .050, .040), 'iron', 0, .003), b.box(c + v3(-.292, .440, 0), (.007, .035, .022), 'iron', 0, .003)      # its lock, and a handle at each end
    b.lathe([(.001, -.006), (.012, -.004), (.012, .004), (.001, .006)], 8, c + v3(-.299, .368, 0), 'coal', axis=(1, 0, 0))
    for e in (-1, 1):
        b.tube(b.bend([c + v3(-.075, .30, e * .505), c + v3(-.060, .245, e * .535), c + v3(.060, .245, e * .535), c + v3(.075, .30, e * .505)], 3), .010, 6, 'rope')
    b.stop(c + v3(0, .26, 0), (.29, .26, .53))
    # shelf on the left wall under the low eave: rolled maps, jars, small lanterns that never got a hook
    y = F + .95
    b.plank((-XU + .13, y, -.72), (-XU + .13, y, 1.10), .26, .035, UP, 'warm', 3, .006, -.012, .04)
    for z in (-.50, .88):
        b.plank((-XU + .01, y - .18, z), (-XU + .21, y - .02, z), .045, .035, UP, 'dark')
    z = -.68
    for k, (h, w, f) in enumerate(((.105, .022, 'green'), (.120, .030, 'leather'), (.098, .018, 'indigo'), (.132, .026, 'wool'), (.110, .024, 'mud'), (.124, .020, 'green'))):
        z += w + .002
        book(b, (-XU + .12 + .008 * math.sin(k * 5), y + .018, z), .080, h, w, f)
        z += w + .002
    book(b, (-XU + .13, y + .018, z + .115), .080, .105, .024, 'indigo', flat=True), book(b, (-XU + .125, y + .067, z + .110), .074, .092, .019, 'leather', flat=True)
    for k in range(5):
        q = v3(-XU + .14, y + .045 + .05 * (k > 2), .02 + .062 * (k % 3) + .03 * (k > 2))
        b.tube([q - v3(.10, 0, 0), q + v3(.12, 0, .01)], .027, 6, 'linen')
    Kr.crock(b, (-XU + .13, y + .018, .325), .078, .16, seed=41)
    lights.stand(b, (-XU + .13, y + .018, .55), 'clay', .82, 17, .5), lights.stand(b, (-XU + .14, y + .018, .79), 'cage', .80, 18, metal='copper')
    home.ink(b, (-XU + .13, y + .018, 1.01), 3, .5)
    # beneath it sheaves of straw for the hoods stand against the wall
    for k, z in enumerate((-.42, -.08, .30, .72)):
        field.sheaf(b, (-XU + .22, F, z), r.uniform(.62, .84), .105, 21 + k, (-.05, .01 * k), ears=True)
    b.stop((-XU + .22, F + .4, .18), (.22, .4, .78))
    # a small round table where the evening is spent: soup, a hood to bind, two stools
    c = v3(-.62, F, .62)
    b.lathe([(.001, .66), (.40, .66), (.425, .68), (.42, .705), (.001, .70)], 32, c, 'grey', .012)
    b.lathe([(.16, 0), (.12, .06), (.055, .16), (.05, .50), (.11, .62), (.16, .66)], 16, c, 'dark', .02)
    Kr.bowl(b, c + v3(-.18, .704, .12), .085, .052, seed=14), Kr.cup(b, c + v3(-.02, .704, .28), .034, .07, seed=9, turn=1.)
    lights.straw_hood(b, c + v3(.17, .712, -.06), .12, .13, 71)          # a hood half bound, its cord and the needle
    q = c + v3(.10, .742, .18)
    b.lathe([(.001, -.036), (.028, -.024), (.038, 0), (.028, .024), (.001, .036)], 11, q, 'rope', .03)
    b.tube(b.bend([q + v3(.03, -.02, 0), q + v3(.09, -.032, -.03), q + v3(.13, -.033, -.09), q + v3(.10, -.02, -.15)], 4), .0045, 4, 'rope')
    b.tube([c + v3(-.02, .710, -.10), c + v3(-.13, .712, -.05)], [.0045, .002], 5, 'iron')
    lights.stand(b, c + v3(.02, .704, -.27), 'brim', .92, 21, .7)
    b.drum((c[0], F + .35, c[2]), .40, .35)
    for a in (2.5, 5.3):
        q = c + v3(math.cos(a) * .72, 0, -math.sin(a) * .72)
        b.lathe([(.15, 0), (.17, .02), (.135, .20), (.17, .40), (.16, .43), (.001, .435)], 18, q, 'bark' if a < 3 else 'wicker', .04), b.drum(q + UP * .2, .16, .2)
        b.lathe([(.001, .43), (.16, .435), (.165, .47), (.10, .49), (.001, .49)], 18, q, ('sack', 'leather')[a > 3], .05)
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
    o = c + v3(.48, 0, .235)
    e = o + v3(-math.cos(.50) * .46, 0, math.sin(.50) * .46)
    for a, z_ in ((c + v3(-.48, 0, .235), c + v3(-.012, 0, .235)), (o, e)):      # from the hinge to where it opens
        d, l = unit(z_ - a), float(np.linalg.norm(z_ - a))
        n_ = np.cross(d, UP) * (1 if a is not o else -1)
        for j in range(3):
            m_ = a + d * l * (j + .5) / 3
            b.plank(m_ + UP * (.16 + .004 * j), m_ + UP * (1.84 - .005 * (j == 1)), l / 3 - .004, .024, n_, 'green', wob=.03)
        for y in (.40, 1.58):
            b.plank(a + d * .03 - n_ * .022 + UP * y, z_ - d * .03 - n_ * .022 + UP * y, .024, .08, UP, 'wood', ends='wood')
            b.plank(a + n_ * .015 + UP * y, a + d * l * .62 + n_ * .015 + UP * y, .008, .030, UP, 'iron')
    b.lathe([(.016, 0), (.026, .02), (.001, .034)], 7, c + v3(-.05, .98, .25), 'copper', axis=(0, 0, 1))
    for k, (x, y, t) in enumerate(((.20, .734, 'linen'), (.22, .798, 'sack'), (.19, .862, 'wool'), (.21, 1.254, 'indigo'), (.20, 1.318, 'linen'))):
        folded(b, c + v3(x, y, .02), (.19 - .008 * (k % 3), .15 - .006 * (k % 2)), t, .04 * k - .06)
    Kr.jug(b, c + v3(.12, .213, .03), .10, .28, seed=51), Kr.bowls(b, c + v3(.32, .213, .03), .08, .05, 3, 5)
    Kr.basket(b, c + v3(-.22, 1.905, 0), .19, .20), Kr.crock(b, c + v3(.24, 1.905, .02), .11, .24, seed=52)
    q = (o + e) / 2
    b.stop(c + v3(0, .95, 0), (.52, .95, .26)), b.stop((q[0], F + 1., q[2]), (.23, .85, .03), -math.atan2(e[2] - o[2], e[0] - o[0]))
    # little hoods of straw on a line along the left wall, not one like the other
    a, e = v3(-XU + .10, F + 1.62, 1.25), v3(-XU + .10, F + 1.58, -.85)
    b.rope(a, e, .07, .009, 6)
    for k in range(6):
        t = (k + .6) / 6.2
        lights.straw_hood(b, a + (e - a) * t + UP * (-.28 * t * (1 - t) - .16) + v3(.04, 0, 0), .10 + .010 * (k * 3 % 4), .13 + .012 * (k % 3), 80 + k)
    # high up, where the smoke would go: lanterns that nobody has come back for, herbs, the longest braid of dried apple rings
    for i, (x, z, y, kind, size, lit) in enumerate(((1.55, .55, 5.75, 'horn', 1.25, .8), (.95, -1.30, 6.05, 'copper', 1.2, 0), (-1.25, .95, 5.70, 'cage', 1.15, 0), (.30, 1.95, 6.20, 'brim', 1.2, 0),
                                                     (1.20, 2.60, 5.75, 'clay', 1.15, 0), (-.45, -.55, 6.35, 'horn', 1.1, 0), (1.05, -.10, 6.45, 'cage', 1.1, 0), (.55, .75, 5.95, 'copper', 1.0, .6))):
        t = at(x, z) - .03
        hung(b, x, z, t, kind, size, 300 + 11 * i, lit, max(.1, t - y - .45 * size), 'chain' if kind == 'cage' else 'cord', False)
    for i, (x, z) in enumerate(((1.95, -2.02), (2.12, -1.62), (1.62, -2.42), (1.45, -2.02), (2.0, -1.2))):      # each on its cord from a rafter
        t = at(x, z) - .05
        y = min(t - .10, F + 2.35 + .1 * (i % 3))
        b.tube([v3(x, t, z), v3(x, y, z)], .005, 4, 'rope', caps=False)
        herbs(b, (x, y, z), .40, .11, ('leaf', 'moss', 'amber', 'leaf', 'moss')[i], i)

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
    ours = sys.modules['tiles']
    import rooms  # noqa: F401  (the washer's room puts its own pile of tiles in the place of ours)
    sys.modules['tiles'] = ours
    import make as mk
    from hand import fine
    from sdfkit import Glb
    from thin import lengths, thickness, thinner
    t0 = time.time()
    b = make()
    p, u, t, bl, s = b.all()
    raw = len(p)
    big = np.zeros(len(b.p), bool)
    for i, j in b.big:
        big[i:j] = True
    big = np.repeat(big, [len(x) for x in b.p])
    other = np.zeros(len(b.p), bool)
    for i, j in b.instead:
        other[i:j] = True
    other = np.repeat(other, [len(x) for x in b.p])
    parts_ = [fine(p[k], u[k], bl[k], t[k], s[k], (.70 if quick else .40)) for k in (big, other, ~big & ~other)]
    big, other = (np.repeat(k, [len(x[0]) for x in parts_]) for k in ([True, False, False], [False, True, False]))
    p, u, bl, t, s = (np.concatenate(x) for x in zip(*parts_))
    l = li.shine(p, u, t, bl, s, b.lamps, b.doors, 24 if quick else 96, 1 if quick else 3)
    m = p.mean(1)
    horn = t[:, 0] == NAMES.index('horn')
    l[horn] *= .36
    l = lights.glow(b, p, t, l)
    pane = horn & (np.hypot(m[:, 0] + 1.52, m[:, 2] + 2.06) > .9) & (np.hypot(m[:, 0] + 1.52, m[:, 2] + 2.06) < 1.15) & (m[:, 1] > F + .3)
    l[pane, :, 0] = .011 + .013 * np.exp(-((p[pane][..., 1] - F - 1.75) / .55) ** 2)      # the bed glows through its panes
    e = b.marks['embers'][0]
    k = (t[:, 0] == NAMES.index('coal')) & (np.linalg.norm(m - e, axis=1) < .30)
    l[k, :, 2] += .15 + 1.0 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .26, 0, 1) * np.random.default_rng(5).uniform(.3, 1.3, (k.sum(), 1))
    full = len(p)
    print('light %.0f s' % (time.time() - t0), flush=True)
    see = seen(p, b, ~big)                                         # from below, from above, from the road
    long = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) > .24
    see[0] |= pane & (m[:, 1] < 0)
    see[1] |= pane
    print('seen %.0f s' % (time.time() - t0), flush=True)
    lost = long & ~see[0] & ~see[1]
    see[0] |= big & (m[:, 1] < CEIL + .02)                         # and of the house itself nothing may be missing, or one looks out through the hole
    see[1] |= big & (m[:, 1] >= F - .02)
    see[:2] |= lost & ~big                                                # so big that a corner of it may show where nobody looked
    k = see.any(0)
    v, uv, c, w, tri = mk.corners(p[k], u[k], bl[k], t[k], s[k], l[k])
    other = other[k]
    a, big, see, near_ = np.concatenate([c, w[:, 1:]], 1), big[k], see[:, k], (m[k, 1] < 1.98) | (m[k, 1] > CEIL + .03)
    # pieces, so that nobody has to draw what they can't see: from below only, from both floors, from above only. And all that shows from the road once more, plainer
    pieces = dict(Low=see[0] & ~see[1], Both=see[0] & see[1], High=see[1] & ~see[0], WeakLow=see[0] | see[2] & (m[k, 1] < CEIL), WeakHigh=see[1] | see[2] & (m[k, 1] >= CEIL))      # the last two: for weak phones, and for who stands outside
    use = sum((np.bincount(np.unique(tri[pieces[x]]), minlength=len(v)) for x in ('Low', 'Both', 'High')))
    sure = (use > 1).astype(np.uint8)                              # where two pieces meet nothing moves
    LIGHT_, HOUSE = np.array([.40, .28, .30, .30, .40]), float(os.environ.get('THIN', .010))
    size, thick = lengths(v, tri), thickness(v, tri)
    if os.environ.get('KEEP'):                                     # to try how plain it may get, without waiting for the light again
        np.savez(os.environ['KEEP'], v=v, uv=uv, c=c, w=w, tri=tri, big=big, near=near_, size=size, see=see)

    def fair(at, off, light_, photo, long=9., wide=9., most=9., least=.0007):
        """nothing may be off by more than its share of its own length and thickness (as in thin.fairly), and where two pieces meet by nothing at all"""
        may = np.clip(np.minimum(size[at] * long, np.where(thick[at] < 9, np.minimum(thick[at] * wide, most), 9.)), least, off)
        may = least * 1.35 ** np.floor(np.log(may / least) / np.log(1.35) + 1e-6)
        out = []
        for o in np.unique(may):
            i, q = np.unique(tri[at][may == o], return_inverse=True)
            out.append(i[np.asarray(thinner(v[i], uv[i] * photo * (o / off), a[i] * light_ * (o / off), q.reshape(-1, 3), float(o), sure[i])).reshape(-1, 3)])
        return np.concatenate(out)

    P, U, T_, B_, S_ = b.simple.all()                              # these take their light from what they stand for
    simple = list(mk.corners(P, U, B_, T_, S_, np.zeros((len(P), 3, 3))))
    from scipy.spatial import cKDTree
    i = np.unique(tri[other])
    i = i[cKDTree(v[i]).query(simple[0], 6)[1]]
    simple[2][:, :2] = c[i][:, :, :2].mean(1)
    parts_, sharp = {}, ('Low', 'Both', 'High')
    for name, on in pieces.items():
        o = []
        if name not in sharp:                                      # with all its things, only rougher
            parts_[name] = plain(v, uv, c, w, tri[on & big], tri[on & ~big & ~other], simple if name == 'WeakLow' else None)
            print('%-8s %6d' % (name, len(parts_[name][-1])))
            continue
        for of, *how in ((big, HOUSE, LIGHT_ * 2.5, .5), (~big & near_, .004, .05, .05, .016, .05, .0035, .0014), (~big & ~near_, .008, .08, .05, .03, .12, .008, .002)):      # what hangs over one's head may be plainer than what lies before one's nose
            q = on & of
            if q.any():
                o.append(fair(q, *how))
        parts_[name] = np.concatenate(o)
        print('%-5s %6d corners' % (name, len(np.unique(parts_[name]))), end=' ')
        print('%-5s %6d of %6d, house %d' % (name, len(parts_[name]), on.sum(), len(o[0])))
    n = np.zeros((len(v), 3)) - [0, 1, 0]                          # what hangs says in its normal from where, see keeper.gd's paint
    for x, z, far, lo, hi in b.hooks:
        on = (np.hypot(v[:, 0] - x, v[:, 2] - z) < far) & (v[:, 1] > lo) & (v[:, 1] < hi + .001)
        q = form.lean(v3(x, hi, z))
        n[on] = unit(v3(q[0] / 4, 1, q[2] / 4))
    v = form.lean(v)
    os.makedirs(OUT, exist_ok=True)
    g = Glb(2048)
    for name, tri in parts_.items():
        if isinstance(tri, tuple):                                 # the plain ones have corners of their own
            V, U, C, W_, T_ = tri
            g.add(name, form.lean(V), np.zeros_like(V) - [0, 1, 0], U, T_, g.material('room'), colours=C, uv2=W_)
            continue
        i, back = np.unique(tri, return_inverse=True)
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
                   lamps=[dict(at=fl(q.at), power=float(q.power), kind=q.kind, real=bool(q.power >= .6)) for q in b.lamps], upper=round(CEIL + .03, 3), hooks=round(CEIL - .168, 3), floors=floors()), open(os.path.join(HERE, '..', '..', 'game', 'shops', 'keeper.json'), 'w'), separators=(',', ':'))
    print('%d lanterns below. %d made, %d for the light, %d ever seen, %.0f s' % (b.hung, raw, full, k.sum(), time.time() - t0))


def plain(v, uv, c, w, house, things, more=None, crumb=.04, knot=150):
    """the same rooms for a weak phone and for who looks in from the road: the house keeps its places on the photos, and every thing becomes one skin without seams, so that it can lose
    nearly all its corners and is still that thing. After that it gets its photo anew, from the side it is seen from, the grain along its length. crumb: what has less skin (m2) is left out,
    knot: what still has more triangles than that (a lantern full of holes) is made anew from its outline"""
    import ctypes as C
    from meshoptimizer.simplifier import lib
    from thin import lengths, pieces, thinner
    from tiles import METRES
    a = np.concatenate([c, w[:, 1:]], 1)
    long = lengths(v, things) > 1.                                 # beams, shelves, table tops: they keep their photo too
    for o in (.006, .012):
        house = thinner(v, uv * .3, a * .12, np.concatenate([house, things[long]]) if o < .01 else house, o)
    things = things[~long]
    p, of = v[things], pieces(v, things)
    skin = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
    t = things[np.bincount(of, skin)[of] > crumb]
    k, back = np.unique(t, return_inverse=True)
    _, first, one = np.unique(np.concatenate([np.round(v[k] * 1000), w[k][:, :1]], 1), axis=0, return_index=True, return_inverse=True)
    whole = lambda t: t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]
    t = whole(k[first][one.reshape(-1)][back.reshape(-1)].reshape(-1, 3))
    for o in (.006, .010, .015, .02):
        t = thinner(v, uv * 0, a * .15, t, o, crumbs=True)
    go = lib.meshopt_simplifySloppy
    go.restype, go.argtypes = C.c_size_t, [C.c_void_p, C.c_void_p, C.c_size_t, C.c_void_p, C.c_size_t, C.c_size_t, C.c_size_t, C.c_float, C.c_void_p]
    of = pieces(v, t)
    many = np.bincount(of)
    out = [t[many[of] <= knot]]
    for i in np.flatnonzero(many > knot):
        k, q = np.unique(t[of == i], return_inverse=True)
        P, q = np.ascontiguousarray(v[k], np.float32), np.ascontiguousarray(q, np.uint32).reshape(-1)
        r = np.empty_like(q)
        n = go(r.ctypes.data, q.ctypes.data, len(q), P.ctypes.data, len(P), 12, knot * 3, .5, None)
        out.append(k[r[:n]].reshape(-1, 3))
    t = whole(np.concatenate(out))
    # its photo: from the side its face looks to, the grain (upwards on the photo) along the longest way of the thing
    p, of = v[t], pieces(v, t)
    side = np.abs(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])).argmax(1)
    lo, hi = np.full((of.max() + 1, 3), 1e9), np.full((of.max() + 1, 3), -1e9)
    np.minimum.at(lo, of, p.min(1)), np.maximum.at(hi, of, p.max(1))
    size = (hi - lo)[of]
    size[np.arange(len(t)), side] = -1
    up = size.argmax(1)
    key, back = np.unique(np.stack([t.reshape(-1), np.repeat(up, 3), np.repeat(3 - side - up, 3)], 1), axis=0, return_inverse=True)
    i = key[:, 0]
    u = np.stack([v[i, key[:, 2]], v[i, key[:, 1]]], 1) / METRES
    k, q = np.unique(house, return_inverse=True)
    out = [np.concatenate([v[k], v[i]]), np.concatenate([uv[k], u]), np.concatenate([c[k], c[i]]), np.concatenate([w[k], w[i]]), np.concatenate([q.reshape(-1, 3), back.reshape(-1, 3) + len(k)])]
    if more:
        more = [*more[:4], more[4] + len(out[0])]
        out = [np.concatenate(x) for x in zip(out, more)]
    return tuple(out)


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


def seen(p, b, things):
    """what somebody can see: (3, n), from below, from above, and who looks in from the road. things: these get many more looks, from close by, so that nothing small loses a side"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(2)
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    f = unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]))
    m = p.mean(1)
    dots = np.stack([m] + [m + (p[:, k] - m) * .86 for k in range(3)] + [(p[:, k] + p[:, (k + 1) % 3]) / 2 * .9 + m * .1 for k in range(3)], 1) + f[:, None] * .0015
    def free(e):
        return not any((o[0] == 'box' and np.all(np.abs(e - o[1]) < np.array(o[2]) + .04)) or (o[0] == 'drum' and np.hypot(*(e - o[1])[[0, 2]]) < o[2] + .04 and abs(e[1] - o[1][1]) < o[3]) for o in b.solid)
    def eyes(gap, heights):
        low_, up_ = [], []
        for low, x0, x1, z0, z1 in ((0, -W, SX0, -D, D), (0, SX0, W, 2., D), (F, -XU, XU, ZB, ZF)):
            for x in np.arange(x0 + .22, x1 - .15, gap):
                for z in np.arange(z0 + .22, z1 - .15, gap):
                    for y in heights:
                        e = v3(x, low + y, z) + r.uniform(-.12, .12, 3)
                        if free(e):
                            (up_ if low else low_).append(e)
        return low_, up_
    low, up = eyes(.52, (.7, 1.3, 1.7, 2.1))
    near, near_up = eyes(.30, (.45, .95, 1.55))
    for z in np.arange(ST['to'], ST['from'], .3):
        for y in (1., 1.6):
            for es in ((low, up) if abs(stair(z) + y - F - .5) < .45 else (low,) if stair(z) + y < F + .5 else (up,)):
                es.append(v3(2.0, stair(z) + y, z))
    out = []
    for o in OPEN['front']:
        for k in range(30):
            out.append(v3(r.uniform(o['from'] - 1.2, o['to'] + 1.2), r.uniform(1.1, 2.0), D + r.uniform(1.2, 5.)))
    for k in range(40):
        out.append(v3(r.uniform(-3, 3), r.uniform(1.4, 3.6), JET + r.uniform(1, 9)))
    for k in range(20):
        out.append(v3(W + r.uniform(1.5, 7), r.uniform(1.4, 3.), r.uniform(-3, 3)))
        out.append(v3(r.uniform(-2, 2), r.uniform(1.4, 2.4), -D - r.uniform(1.2, 6)))
    def look(es, see, of, far=99.):
        np.random.default_rng(3).shuffle(es)
        for e in es:
            i = np.flatnonzero(of & ~see)
            d = e - m[i]
            i = i[(np.sum(d * f[i], 1) > 0) & (np.sum(d * d, 1) < far * far)]
            if len(i):
                o = dots[i].reshape(-1, 3)
                q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
                see[i] = (q < 0).reshape(len(i), -1).any(1)
        return see
    every, none = np.ones(len(p), bool), lambda: np.zeros(len(p), bool)
    jobs = (lambda: look(near, look(low, none(), every), things, 1.7), lambda: look(near_up, look(up, none(), every), things, 1.7), lambda: look(out, none(), every))
    ways = []
    for job in jobs:                                              # each on a processor of its own
        a, c = os.pipe()
        if os.fork() == 0:
            os.close(a)
            with os.fdopen(c, 'wb') as w:
                w.write(np.packbits(job()).tobytes())
            os._exit(0)
        os.close(c)
        ways.append(a)
    got = [np.unpackbits(np.frombuffer(os.fdopen(a, 'rb').read(), np.uint8))[:len(p)].astype(bool) for a in ways]
    for _ in ways:
        os.wait()
    assert all(len(g) == len(p) for g in got)
    return np.array(got)


if __name__ == '__main__':
    main('--quick' in sys.argv)

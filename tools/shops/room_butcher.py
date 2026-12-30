"""The butcher: a high hall under a hull of boards, warm at its left end where the smoking oven glows, cold at its right end where an arch leads into the stone room the brook runs
through. One long counter, all that is for sale lies on it in one row at hand height. What hangs swings when somebody walks into it (Room.swing)."""
import json
import math
import os

import numpy as np

import camp
import foods
import meat

from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3
from light import Door, Lamp
from parts import braid, bundle, lantern, leaf, seesaw, stones, string_of, tag, wall
from room import HOUSES, Room, feet
from tiles import NAMES

HOUSES['butcher'] = dict(inside=(9.6, 8.6), high=3.0, ridge=5.2, door=(-4.2, -1.7, 0, 2.6), hatch=(-.5, 4.1, .95, 2.4), keeper=(.35, -.62, 0))
WET, SLOT = (-4.12, -3.82), (-3.55, -2.95, 1.45, 2.15)                                  # where the brook comes through the walls, and the hole on the cold side that lets in some day
Z0, Z1, X1 = -.20, .40, 3.25                                                          # the counter: its butcher's edge, its edge to whoever buys, its right end
WALL, THICK = -2.50, .26                                                             # the wall behind the butcher
ARCH = (1.35, 4.40, 2.05, 2.62)                                                       # its opening into the cold room: from, to, where it begins to bend, its top
LOFT = 2.95


def build():
    b = Room('butcher', 12)
    b.swung = Bag(5)                                          # what hangs on hooks is a piece of its own: it swings (game/village/butcher)
    b.hooks = []                                              # where each of them hangs, and how long it is
    b.dim = lambda p, t: 1 - .30 * ((t == NAMES.index('dark')) & (p[:, 1] < .9) & (p[:, 2] < Z1 + .05))      # ox blood is a deep red
    w, d, h, crown = b.w, b.d, b.h['high'], b.h['ridge']
    r = np.random.default_rng(6)
    hull = lambda x: h + (crown - h) * np.clip(1 - (np.abs(x) / w) ** 2, 0, 1) ** .6
    shell(b, hull)
    floor(b)
    counter(b, r)
    cold(b, r)
    oven(b, r)
    behind(b, r)
    over(b)
    front(b, r)
    s = Bag(3)                                                # the last one does not hang: the tail of the mouse, it slips into the wall
    s.tube([(.02, .016, 0), (-.03, .010, .006), (-.075, .007, .030), (-.105, .007, .018), (-.135, .008, -.012)], [.0075, .0068, .0055, .004, .0022], 5, 'leather')
    swing(b, s, (w - .035, 0, .775))
    for x, y, z, s, p in ((.35, 2.30, .05, 1.3, 1.7), (-2.6, 2.35, .10, 1.3, 1.7), (2.3, 2.75, 2.1, 1.3, 1.6), (-3.0, 2.80, 2.3, 1.2, 1.4), (2.5, 2.05, -3.2, 1.0, .75)):
        lantern(b, (x, y, z), s, (hull(x) if z > WALL else 2.42) - y - .05)
        b.lamps.append(Lamp((x, y, z), p))
    return b


def shell(b, hull):
    """walls whitened with lime over field stone, and over it a hull of boards on bent ribs, like a boat upside down"""
    w, d, h = b.w, b.d, b.h['high']
    stone = 'plaster'
    side = lambda q: (q[2], q[3])
    wall(b, (-w, 0, d), (0, 0, -1), 2 * d, h, stone, bulge=.03, seed=3, holes=[(d - WET[1], d - WET[0], .84, 1.14)], cell=.6)
    wall(b, (w, 0, -d), (0, 0, 1), 2 * d, h, stone, bulge=.03, seed=2, holes=[(d + WET[0], d + WET[1], .78, 1.08), (d + SLOT[0], d + SLOT[1], SLOT[2], SLOT[3])], cell=.6)
    for z, dx, hol, s in ((-d, 1, [], 1), (d, -1, b.holes(), 4)):
        wall(b, (-w * dx, 0, z), (dx, 0, 0), 2 * w, h, stone, hol, bulge=.03, seed=s, cell=.6)
        xs = np.sin(np.linspace(-1, 1, 17) * np.pi / 2) * w      # the same corners as the hull has, else the sky looks in
        for x0, x1 in zip(xs, xs[1:]):
            q = [(x0, h, z), (x1, h, z), (x1, hull(x1 * .985) + .10, z), (x0, hull(x0 * .985) + .10, z)]
            b.quads([q], [[(p[0] * dx + w + s * .37, -p[1]) for p in q]], stone, flip=dx < 0)
    bare = lambda p: step(-.05, .25, SOFT(p, 1.1) + .5 * SOFT(p, .33) - .18)              # where the lime has come off
    b.soil(lambda p, f, t: (np.maximum(np.maximum(.95 * bare(p), .95 * step(.75, .35, p[:, 1] + .35 * SOFT(p, .5))), 1. * (p[:, 2] < WALL - .1) * (p[:, 1] < LOFT)), None), 'fieldstone')
    # the hull
    n, m = 17, 9
    a = np.linspace(-1, 1, n)
    X = np.sin(a * np.pi / 2) * w
    Z = np.linspace(-d - .02, d + .02, m)
    P = np.array([[(x * (1 + .03 / w), hull(x) - .04 * (abs(x) > w * .99), z) for x in X] for z in Z])
    L = np.concatenate([[0], np.cumsum(np.hypot(np.diff(X), np.diff(hull(X))))])
    b.grid(P, np.stack(np.meshgrid(-L, Z), -1), 'dark', b.group())
    for z in (-3.3, -1.55, .2, 1.95, 3.75):                                              # its ribs, each out of short pieces
        q = np.stack([X * .985, hull(X) - .07, 0 * X + z], 1)
        for i in range(0, n - 1, 2):
            b.plank(q[i], q[i + 2] + unit(q[i + 2] - q[i]) * .03, .17, .15, unit(np.array([0, 1.8, z]) - (q[i] + q[i + 2]) / 2), 'wood', 1, .02, -.0, .08)


def paint(b, where, much=.60):
    """ox blood and oil on dark boards, rubbed off where hands and knees come"""
    dark = NAMES.index('dark')
    b.soil(lambda p, f, t: ((t == dark) * where(p) * np.clip(much + .22 * SOFT(p, .35) + .10 * SOFT(p, .09), 0, 1), None), 'wool')


crown_of = lambda b: b.h['ridge']


def floor(b):
    w, d = b.w, b.d
    b.quads([[(-w, -.03, d), (w, -.03, d), (w, -.03, -d), (-w, -.03, -d)]], [[(-w, d), (w, d), (w, -d), (-w, -d)]], 'mud')
    stones(b, -w, w, WALL - THICK, d, .84, 'slab', 8, .024, 0., .05, .012, rows=True, uneven=.004, long=1.45)
    b.soil(lambda p, f, t: (None, 1.05 * step(.62, .25, np.abs(p[:, 2] - Z1 - .30) + .35 * SOFT(p, .5)) * (p[:, 0] < X1 + .3 + .3 * SOFT(p, .4)) * (p[:, 1] < .05) * (f[:, 1] > .5)), None, 'end')      # sawdust
    stones(b, -w, w, -d, WALL - THICK, .62, 'flag', 9, .040, -.015, .05, .014, rows=False, uneven=.006)


def counter(b, r):
    """red boards under one long stone, everything for sale on it in one row"""
    w, mid = b.w, (Z0 + Z1) / 2
    top = .975
    b.quads([[(-w, 0, Z1 - .06), (X1 - .05, 0, Z1 - .06), (X1 - .05, .9, Z1 - .06), (-w, .9, Z1 - .06)], [(X1 - .06, 0, Z1), (X1 - .06, 0, Z0), (X1 - .06, .9, Z0), (X1 - .06, .9, Z1)], [(X1 - .05, 0, Z0 + .06), (-w, 0, Z0 + .06), (-w, .9, Z0 + .06), (X1 - .05, .9, Z0 + .06)]], [[(0, 0), (4, 0), (4, .9), (0, .9)]] * 3, 'coal')
    x = -w
    k = 0
    while x < X1 - .02:                                        # upright boards, painted
        q = min(r.uniform(.17, .27), X1 - x)
        b.plank((x + q / 2, .10, Z1 - .035 + .008 * (k % 2)), (x + q / 2, .87, Z1 - .035 + .008 * (k % 2)), q - .010, .03, (0, 0, 1), 'dark', 1, .004, wob=.04, ends='dark')
        x, k = x + q, k + 1
    z = Z1
    while z > Z0 + .02:
        q = min(r.uniform(.17, .25), z - Z0)
        b.plank((X1 - .035, .10, z - q / 2), (X1 - .035, .87, z - q / 2), q - .010, .03, (1, 0, 0), 'dark', 1, .004, wob=.04, ends='dark')
        z -= q
    paint(b, lambda p: (p[:, 1] < .9) & (p[:, 2] > Z0 - .05) & (p[:, 2] < Z1 + .03) & (p[:, 0] < X1 + .05))
    b.plank((-w, .06, Z1 - .02), (X1 + .01, .06, Z1 - .02), .13, .07, (0, 0, 1), 'wood', 4, .012, wob=.05)
    b.plank((X1 - .02, .06, Z1), (X1 - .02, .06, Z0), .13, .07, (1, 0, 0), 'wood', 1, .012, wob=.05)
    b.plank((-w, .845, Z1 - .01), (X1 + .01, .845, Z1 - .01), .09, .06, (0, 0, 1), 'wood', 4, .012, wob=.05)
    xs = np.array([-w, -3.05, -1.25, .95, X1 + .06])
    for x0, x1 in zip(xs, xs[1:]):
        b.slab([(x0 + .002, Z0 - .04), (x1 - .002, Z0 - .04), (x1 - .002, Z1 + .05), (x0 + .002, Z1 + .05)], .875, top, 'slab', bev=.018)
    b.stop(((-w + X1) / 2, .487, mid), ((w + X1) / 2, .487, (Z1 - Z0) / 2 + .02))
    zs = .085
    seesaw(b, (.35, 0, zs), 0, top, (.68, 0, .03))
    b.mark('counter', (.35, top, zs), 0)
    b.mark('slate', (1.42, top, zs), 0)
    b.mark('bell', (1.0, top, -.10), 0)
    price = lambda k, x: b.mark('price_' + k, (x, .80, Z1 + .035), 0)
    # boards with ferns under the lamb and the chicken
    for x, half, kind, many, t in ((-3.62, (.36, .19), 'lamb', 8, .04), (-2.62, (.34, .19), 'chicken', 7, -.05)):
        s = Bag(int(x * -100))
        s.plank((-half[0], .014, 0), (half[0], .014, 0), half[1] * 2, .028, UP, 'warm', 1, .006, wob=.05)
        for k in (-1, 1):
            s.plank((-half[0], .034, k * (half[1] - .008)), (half[0], .034, k * (half[1] - .008)), .030, .016, (0, 0, 1), 'wood', wob=.1)
        for k in range(12):
            leaf(s, v3(r.uniform(-.8, .8) * half[0], .030, r.uniform(-.7, .7) * half[1]), v3(r.normal(), .02, r.normal()), UP, .17, .06, 'leaf', .12)
        b.take(s, place((x, top, .09), t))
        b.pile(kind, (x, top + .045, .09), (half[0] * .66, half[1] * .36), many, t, lies='z' if kind == 'chicken' else None)
        price(kind, x)
    # today's cut: a round block under its own lamp
    b.lathe([(.215, 0), (.232, .02), (.228, .064), (.21, .076), (.001, .074)], 16, (-1.72, top, .09), 'warm', .02, squash=(1.45, 1.))
    b.mark('ware_cut', (-1.72, top + .075, .09), 0), price('cut', -1.72)
    # a wide pot of tail fat
    rr, hh, x = .150, .14, -.98
    b.lathe([(.7 * rr, 0), (rr, .04), (rr * 1.04, hh * .7), (rr * .98, hh), (rr * .98 - .012, hh), (rr * .98 - .012, hh * .55), (.001, hh * .55)], 13, (x, top, .09), 'clay', .015)
    b.pile('tail_fat', (x, top + .085, .09), (.035, .035), 4, round_=True, lies='x', up=.05), price('tail_fat', x)
    # bones for soup in a flat basket
    x = 2.30
    b.basket((x, top, .11), .27, .13, 13, flare=1.12)
    b.heap((x, top + .05, .11), .235, .235, .015, 'straw', 1, 11, 2, .012)
    b.pile('bone', (x, top + .09, .11), (.13, .13), 14, round_=True), price('bone', x)
    b.jar((3.02, top, -.06), .075, .17, 'glaze', 10, lid='wood'), b.jar((2.86, top, -.10), .055, .20, 'clay', 9, lid='linen')


def over(b):
    """a pole over the left end of the counter: what is dry already, for whoever wants to take some along"""
    y, z = 2.42, .12
    x0, x1 = -4.35, -.62
    b.tube([(x0, y + .02, z), (-2.5, y - .01, z), (x1, y + .02, z)], .024, 6, 'wood', wob=.06)
    for x in (x0 + .12, x1 - .10):
        b.tube([(x, y - .02, z), (x, crown_of(b) - 2.2 + 1.9 * (1 - (x / b.w) ** 2) ** .6, z)], .011, 4, 'rope')
    for k, x in enumerate((-4.08, -3.86, -3.62, -3.20, -2.96, -2.28, -2.06, -1.84, -1.40, -1.16, -.90)):
        t = .15 * math.sin(k * 2.3)
        if k in (2, 7):
            s = Bag(30 + k)
            braid(s, (0, -.02, 0), .52, 'garlic', .034, 11, k)
            swing(b, s, (x, y, z), t)
        elif k in (4, 8):
            s = Bag(30 + k)
            bundle(s, (0, -.04, 0), .42, .11, 'leaf' if k == 4 else 'moss', k)
            swing(b, s, (x, y, z), t)
        else:
            hung(b, basturma(60 + k) if k in (5, 10) else sausages(50 + k), (x, y, z), t, 0, 1.15, .05)


def hung(b, piece, at, turn=0., lean=0., size=1., hook=.10, seed=0):
    """something on an iron hook from a rail at `at`"""
    s = Bag(int(b.r.integers(1e6)))
    s.tube(s.bend([(0, .014, -.014), (0, .013, .018), (0, -.05, .020), (0, -.05 - hook, .004), (0, -.08 - hook, -.02), (0, -.055 - hook, -.04)], 2), .0085, 4, 'iron')
    s.take(piece, place((0, -.062 - hook, -.012), 0., 0., lean, size))
    swing(b, s, at, turn)


def swing(b, s, at, turn=0.):
    b.hooks.append([*[round(float(v), 3) for v in at], round(float(-min(p[..., 1].min() for p in s.p)), 3)])
    for q in s.b:
        q[..., 1] = len(b.hooks) / 255.
    b.swung.take(s, place(at, turn))


def sausages(seed, long=.36, wide=.085):
    """sujuk: beef with garlic in a horseshoe, dark and dry"""
    s = Bag(seed)
    t = np.linspace(-1, 1, 9)
    pts = np.stack([wide * t * (1 + .15 * (1 - t * t)), -(1 - t * t) ** .55 * long, .012 * np.sin(t * 3 + seed)], 1)
    s.tube(pts, np.array([.008, .020, .024, .025, .0245, .025, .024, .020, .008]), 6, 'leather', wob=.05)
    s.tube([(-wide, 0, 0), (0, .05, 0), (wide, 0, 0)], .004, 3, 'rope')
    return s


def basturma(seed, long=.42):
    """a flat piece of beef dried under a crust of red pepper"""
    s = Bag(seed)
    q = np.array([(-.055, -.02), (.05, 0), (.085, -.14), (.08, -.32), (.03, -long), (-.045, -long * .98), (-.085, -.30), (-.08, -.12)]) * [1.05, 1]
    for z, f in ((.022, False), (-.022, True)):
        m = np.array([0, -long * .5, z * 1.35])
        T = np.array([[m, (*q[i], z), (*q[(i + 1) % 8], z)] for i in range(8)])
        T = T if f else T[:, ::-1]
        s.tris(T, T[..., :2] + .3, 'rust', 1 + 0 * s.group() + Bag.count[0])
    for i in range(8):
        a, c = q[i], q[(i + 1) % 8]
        s.quads([[(*a, -.022), (*a, .022), (*c, .022), (*c, -.022)]], [[(0, 0), (.044, 0), (.044, .15), (0, .15)]], 'rust', Bag.count[0], flip=False)
    s.tube([(-.02, -.02, 0), (0, .06, 0), (.02, -.01, 0)], .004, 3, 'rope')
    return s


def behind(b, r):
    """the wall behind the butcher: a blue cloth, before it what hangs to dry and to be cut. The block. A shelf"""
    w = b.w
    z = WALL
    zr, yr = z + .34, 2.28
    x0, x1 = -3.15, .95
    b.tube([(x0, yr, zr), (-1.8, yr + .01, zr), (-.4, yr, zr), (x1, yr + .008, zr)], .017, 6, 'iron')
    for x in (x0 + .12, -1.12, x1 - .12):
        b.tube(b.bend([(x, yr + .24, z - .01), (x, yr + .20, zr - .10), (x, yr + .03, zr - .01), (x, yr - .02, zr)], 2), .013, 5, 'iron')
    n = 31
    X, Y = np.linspace(x0 + .02, x1 - .02, n), np.array([2.26, 1.95, 1.55, 1.16])
    fold = np.array([.35, .8, 1., 1.15])[:, None] * (.030 * np.sin(X * 11 + .8 * np.sin(X * 3))[None] + .012 * np.sin(X * 27)[None]) + .055
    sag = np.array([0, .012, .02, .03])[:, None] * np.abs(np.sin(X * 2.1))[None] - np.array([1., .5, .1, 0])[:, None] * .045 * np.abs(np.sin((X - x0) * TAU / 1.36))[None]
    b.grid(np.stack([np.repeat(X[None], 4, 0), Y[:, None] + sag, z + fold], -1)[::-1], np.stack(np.meshgrid(X, -Y), -1)[::-1], 'indigo', b.group())
    leg, rack = meat.leg, meat.rack
    for x, piece, t, lean, size in ((-2.92, sausages(1), .1, 0, 1.15), (-2.70, sausages(2), -.2, 0, 1.15), (-2.38, leg(1, .40), -.25, .04, 1.45), (-1.92, rack(2, 7, .33, .35), .20, -.03, 1.5), (-1.42, basturma(3), .15, 0, 1.2), (-1.16, basturma(4), -.1, 0, 1.2),
                                    (-.78, leg(5, .37, -1), .30, -.03, 1.4), (-.22, rack(6, 6, .31, .30, -1), -.20, .04, 1.5), (.36, sausages(7), .2, 0, 1.15), (.58, sausages(8), 0, 0, 1.15)):
        hung(b, piece, (x, yr, zr), t, lean, size)
    s = Bag(8)
    braid(s, (0, -.03, 0), .62, 'garlic', .034, 13, 3)
    swing(b, s, (.80, yr, zr))
    # the block
    bx, bz = -1.45, -1.62
    b.lathe([(.50, 0), (.475, .08), (.455, .40), (.46, .78), (.45, .84)], 16, (bx, 0, bz), 'bark', .03)
    b.lathe([(.45, .84), (.42, .855), (.22, .846), (.001, .84)], 16, (bx, 0, bz), 'end', .03)
    b.lathe([(.463, .66), (.469, .665), (.469, .715), (.463, .72)], 16, (bx, 0, bz), 'iron', .012)
    b.drum((bx, .425, bz), .46, .425)
    b.mark('work', (bx + .10, .855, bz + .05), 0)
    b.mark('tool', (bx - .20, .855, bz - .12), 0)
    b.soil(lambda p, f, t: (None, .8 * step(1.25, .35, np.hypot(p[:, 0] - bx - .2, (p[:, 2] - bz) * 1.2) + .3 * SOFT(p, .25)) * (p[:, 1] < .03) * (f[:, 1] > .7)), None, 'straw')
    # under the cloth a long low chest with what is not needed every day
    b.plank((-.70, .56, z + .24), (1.18, .56, z + .24), .40, .06, UP, 'warm', 2, .010, wob=.05)
    for x in (-.60, .24, 1.08):
        b.plank((x, 0, z + .24), (x, .53, z + .24), .36, .06, (1, 0, 0), 'wood')
    b.stop((.24, .295, z + .22), (.95, .295, .21))
    for x, rr, hh, t, l in ((-.52, .12, .28, 'glaze', 'wood'), (-.22, .10, .34, 'clay', None), (.10, .13, .24, 'clay', 'linen'), (.42, .09, .22, 'glaze', 'linen'), (.72, .12, .32, 'clay', 'wood'), (1.02, .09, .22, 'glaze', None)):
        b.jar((x, .59, z + .22), rr, hh, t, 10, lid=l)
    for x, k in ((-.20, 6), (.66, 7)):
        b.basket((x, 0, z + .24), .22, .24, 11, flare=1.12)
        b.heap((x, .18, z + .24), .19, .19, .08, 'straw', k, 10, 2, .02)
    # over the wall is a loft: what the winter needs
    b.slab([(-w, WALL + .30), (w, WALL + .30), (w, -b.d), (-w, -b.d)], LOFT - .10, LOFT, 'warm', side='wood', bottom=True)
    for x in np.arange(-4.4, 4.7, 1.1):
        b.plank((x, LOFT - .17, WALL - .02), (x, LOFT - .17, WALL + .27), .13, .14, UP, 'wood', 1, .012)
    for k, x in enumerate((-4.2, -3.55, -2.3, 1.7, 2.35, 4.1)):
        if k % 3 == 1:
            b.barrel((x, LOFT, WALL - .10), .27, .62, 11, 'wood', open_=False)
        elif k % 3 == 2:
            b.sack((x, LOFT, WALL - .10), .28, .50, 'sack', .10, k)
        else:
            b.basket((x, LOFT, WALL - .06), .30, .34, 11, flare=1.12), b.heap((x, LOFT + .26, WALL - .06), .26, .26, .10, 'straw', k, 10, 2, .02)
    for k in range(7):
        b.tube([(-1.75 + .15 * k + (.07 if k > 3 else 0) - (.6 if k > 3 else 0), LOFT + (.07 if k < 4 else .19), WALL + .16), (-1.75 + .15 * k + (.07 if k > 3 else 0) - (.6 if k > 3 else 0), LOFT + (.07 if k < 4 else .19), WALL - .7)], .072, 7, 'bark', wob=.05)


def arch_wall(b, x0, x1, z, q, low, high, tile, dx, seed):
    """a wall with one opening that is round at its top"""
    a, c, bend, top = q
    n = 10
    t = np.linspace(-1, 1, n + 1)
    xs = (a + c) / 2 + t * (c - a) / 2
    ys = bend + (top - bend) * np.sqrt(np.clip(1 - t ** 2, 0, 1))
    k = lambda x: (x - x0 if dx > 0 else x1 - x) + seed * .37
    put = lambda p: b.quads([[(*u, z) for u in p]], [[(k(u[0]), -u[1]) for u in p]], tile, flip=dx < 0)
    for e0, e1 in ((x0, a), (c, x1)):
        if e1 - e0 > .02:
            m = max(1, int(round((e1 - e0) / .8)))
            for i in range(m):
                for y0, y1 in ((low, 1.0), (1.0, bend), (bend, high)):
                    put([(e0 + (e1 - e0) * i / m, y0), (e0 + (e1 - e0) * (i + 1) / m, y0), (e0 + (e1 - e0) * (i + 1) / m, y1), (e0 + (e1 - e0) * i / m, y1)])
    for i in range(n):
        put([(xs[i], ys[i]), (xs[i + 1], ys[i + 1]), (xs[i + 1], high), (xs[i], high)])
    return xs, ys


def cold(b, r):
    """behind the arch: bare stone, water, big quarters of beef on a rail that comes through the arch"""
    w, d = b.w, b.d
    z0, z1 = WALL - THICK, WALL
    xl = -3.05                                                 # left of here is the oven
    xs, ys = arch_wall(b, xl, w, z1, ARCH, -.05, LOFT - .05, 'plaster', 1, 5)
    arch_wall(b, -w, w, z0, ARCH, -.05, 2.75, 'fieldstone', -1, 6)
    # the arch is of cut stones, they stand out a little
    m = 15
    t = np.linspace(-1, 1, m + 1)
    ax, ay = (ARCH[0] + ARCH[1]) / 2 + t * (ARCH[1] - ARCH[0]) / 2, None
    an = np.linspace(math.pi, 0, m + 1)
    c0 = (ARCH[0] + ARCH[1]) / 2
    e = np.stack([c0 + np.cos(an) * (ARCH[1] - ARCH[0]) / 2, ARCH[2] + np.sin(an) * (ARCH[3] - ARCH[2])], 1)
    o = np.stack([c0 + np.cos(an) * ((ARCH[1] - ARCH[0]) / 2 + .24), ARCH[2] + np.sin(an) * (ARCH[3] - ARCH[2] + .26)], 1)
    def voussoir(a0, a1, o1, o0):
        s0, s1 = z0 - .02, z1 + .035 + r.uniform(-.008, .012)
        q = np.array([a0, a1, o1, o0])
        q = q + (q.mean(0) - q) * .03
        P = lambda k, z: (*q[k], z)
        u = q + r.random(2)
        b.quads([[P(0, s1), P(1, s1), P(2, s1), P(3, s1)]], [u], 'slab')
        b.quads([[P(1, s0), P(0, s0), P(3, s0), P(2, s0)]], [u], 'slab')
        for i in range(4):
            k = (i + 1) % 4
            b.quads([[P(k, s1), P(i, s1), P(i, s0), P(k, s0)]], [[(0, 0), (.2, 0), (.2, .3), (0, .3)]], 'slab')
    for i in range(m):
        voussoir(e[i], e[i + 1], o[i + 1], o[i])
    for x, sg in ((ARCH[0], -1), (ARCH[1], 1)):                    # its sides, big stones one on the other
        y = 0
        for hh in (.44, .36, .48, .38, ARCH[2] - 1.66):
            q = .24 + (.12 if hh > .4 else 0) + r.uniform(-.02, .02)
            q = min(q, w - ARCH[1] - .01) if sg > 0 else q
            a, c = (x, x + sg * q) if sg > 0 else (x - q, x)
            voussoir((a, y), (c, y), (c, y + hh), (a, y + hh))
            y += hh
    b.stop(((xl + ARCH[0]) / 2, 1.2, (z0 + z1) / 2), ((ARCH[0] - xl) / 2, 1.2, THICK / 2))
    b.stop(((w + ARCH[1]) / 2, 1.2, (z0 + z1) / 2), ((w - ARCH[1]) / 2, 1.2, THICK / 2))
    # its own low vault
    a = np.linspace(0, math.pi, 8)
    zz, yy = (z0 - d) / 2 - np.cos(a) * (z0 + d) / 2, 2.20 + np.sin(a) * .42
    X = np.linspace(-w - .02, w + .02, 9)
    P = np.array([[(x, y, z) for x in X] for y, z in zip(yy, zz)])
    P[1:-1, :, 1] += .05 * SOFT(P[1:-1], .6)
    b.grid(P[::-1], np.stack(np.meshgrid(X, np.linspace(0, 2.2, 8)), -1)[::-1], 'fieldstone', b.group(), flip=True)
    wet = lambda p, f, t: (.95 * step(.7, .0, p[:, 1] + .4 * SOFT(p, .4)) * (p[:, 2] < z0 + .01) * (np.abs(f[:, 1]) < .6) + .6 * step(.0, .4, SOFT(p, .5)) * (p[:, 2] < z0 - .01) * (p[:, 1] < .05), None)
    # the brook in its trough of stone along the back wall
    zc = sum(WET) / 2
    n = 7
    xs = np.linspace(-w, w, n + 1) + np.concatenate([[0], r.uniform(-.15, .15, n - 1), [0]])
    front_ = WET[1] + .10
    wall(b, (-w, 0, front_), (1, 0, 0), 2 * w, .80, 'fieldstone', bulge=.02, seed=7, free=True, cell=.6)
    for k in range(n):
        x0, x1 = xs[k] + .003, xs[k + 1] - .003
        y = .985 + r.uniform(-.005, .005)
        b.slab([(x0, WET[1]), (x1, WET[1]), (x1, front_ + .05), (x0, front_ + .05)], .78, y, 'slab', bev=.016)
        b.slab([(x0, -d), (x1, -d), (x1, WET[0]), (x0, WET[0])], .84, y + .02, 'slab', bev=.014)
    b.quads([[(-w, .845, WET[1]), (w, .845, WET[1]), (w, .845, WET[0]), (-w, .845, WET[0])]], [[(-w, 0), (w, 0), (w, .3), (-w, .3)]], 'flag')
    b.water = Bag(7)
    X, zz = np.linspace(-w - .04, w + .04, 25), np.array([WET[1], zc, WET[0]])
    b.water.grid(np.array([[(x, .915, z) for x in X] for z in zz]), np.stack(np.meshgrid(X, zz), -1), 'glaze', 1)
    b.stop((0, .49, (front_ - d) / 2), (w, .49, (front_ + d) / 2 + .03))
    b.mark('water', (0, .915, zc), 0), b.mark('boats', (0, .915, zc), 0)
    b.soil(wet, 'moss')
    # a shelf over it with crocks
    b.slab([(.2, -d - .02), (3.3, -d - .02), (3.3, -d + .26), (.2, -d + .26)], 1.50, 1.56, 'slab', bev=.012, bottom=True)
    for x in (.6, 2.9):
        b.slab([(x - .08, -d - .02), (x + .08, -d - .02), (x + .08, -d + .18), (x - .08, -d + .18)], 1.32, 1.50, 'slab', bottom=True)
    for x, rr, hh, t, l in ((.42, .11, .26, 'glaze', 'wood'), (.74, .10, .34, 'clay', 'linen'), (1.10, .12, .22, 'clay', 'wood'), (1.48, .09, .20, 'glaze', 'linen'), (1.90, .12, .30, 'clay', 'wood'), (2.28, .10, .24, 'glaze', 'wood'), (2.62, .08, .30, 'clay', None), (3.02, .11, .22, 'clay', 'linen')):
        b.jar((x, 1.56, -d + .13), rr, hh, t, 10, lid=l)
    # the rail and its quarters
    x, y = 3.80, 2.30
    b.tube([(x, y, -4.0), (x, y, -2.6), (x, y + .01, -1.4), (x, y, -.75)], .024, 6, 'iron')
    for z in (-3.55, -2.35, -.85):
        b.tube([(x, y - .01, z), (x, y + .12, z), (x, (2.55 if z < WALL else 3.65), z)], .012, 5, 'iron')
    leg, rack = meat.leg, meat.rack
    for z, piece, t, size, lean in ((-3.55, leg(11, .40), 1.2, 2.5, .03), (-3.10, rack(12, 8, .36, .40), 1.5, 2.4, .0), (-2.05, leg(13, .40, -1), 1.75, 2.5, -.03), (-1.45, rack(14, 8, .36, .42, -1), 1.35, 2.3, .03)):
        hung(b, piece, (x, y, z), t, lean, size, .13)
    b.doors.append(Door((w - .02, (SLOT[2] + SLOT[3]) / 2, (SLOT[0] + SLOT[1]) / 2), (0, 0, (SLOT[1] - SLOT[0]) / 2), (0, (SLOT[3] - SLOT[2]) / 2, 0), (-1, 0, 0), 9.))
    b.doors.append(Door((w - .02, .99, zc), (0, 0, .15), (0, .09, 0), (-1, 0, 0), 6.))


def oven(b, r):
    """the smoking oven in the corner: stone, embers under it, sausages in the smoke. It keeps the left end of the shop warm"""
    w = b.w
    x0, x1, z1 = -w, -3.02, WALL + .28
    q = (-4.45, -3.42, 1.30, 1.82)
    xs, ys = arch_wall(b, x0, x1, z1, q, -.05, LOFT - .05, 'fieldstone', 1, 8)
    b.quads([[(x1, -.05, z1), (x1, -.05, WALL - .02), (x1, LOFT - .05, WALL - .02), (x1, LOFT - .05, z1)]], [[(0, 0), (.3, 0), (.3, -2.9), (0, -2.9)]], 'fieldstone')
    back = z1 - .95
    b.quads([[(q[0] - .1, .3, back), (q[1] + .1, .3, back), (q[1] + .1, 2.2, back), (q[0] - .1, 2.2, back)]], [[(0, 0), (1.2, 0), (1.2, -1.9), (0, -1.9)]], 'coal')
    for x, f in ((q[0] - .1, False), (q[1] + .1, True)):
        b.quads([[(x, .3, z1 - .22), (x, .3, back), (x, 2.2, back), (x, 2.2, z1 - .22)]], [[(0, 0), (.9, 0), (.9, -1.9), (0, -1.9)]], 'coal', flip=f)
    b.quads([[(q[0] - .1, 2.2, z1), (q[1] + .1, 2.2, z1), (q[1] + .1, 2.2, back), (q[0] - .1, 2.2, back)]], [[(0, 0), (1.2, 0), (1.2, .9), (0, .9)]], 'coal', flip=True)
    n = len(xs) - 1                                              # how thick its front is
    ring = [(q[0], .42)] + list(zip(xs, ys)) + [(q[1], .42)]
    for (a, y0), (c, y1) in zip(ring, ring[1:]):
        b.quads([[(a, y0, z1), (c, y1, z1), (c, y1, z1 - .22), (a, y0, z1 - .22)]], [[(0, y0), (0, y1 + .1), (.22, y1 + .1), (.22, y0)]], 'fieldstone', flip=True)
    b.slab([(q[0] - .16, z1 - .24), (q[1] + .16, z1 - .24), (q[1] + .16, z1 + .12), (q[0] - .16, z1 + .12)], .30, .43, 'slab', bev=.016)
    b.quads([[(q[0] - .1, .40, z1 - .2), (q[1] + .1, .40, z1 - .2), (q[1] + .1, .40, back), (q[0] - .1, .40, back)]], [[(0, 0), (1.2, 0), (1.2, .8), (0, .8)]], 'coal')
    c = ((q[0] + q[1]) / 2, .40, z1 - .55)
    b.heap(c, .36, .26, .13, 'coal', 9, 12, 4, .05)
    b.mark('embers', (c[0], .50, c[2]), 0)
    b.lamps.append(Lamp((c[0], .62, c[2] + .05), .55, .10, 'ember'))
    b.lamps.append(Lamp((c[0], .75, z1 + .02), .14, .10, 'ember'))
    for z, k in ((z1 - .42, 0), (z1 - .70, 3)):                    # two poles in the smoke
        b.tube([(q[0] - .1, 1.66, z), (q[1] + .1, 1.66, z)], .016, 5, 'wood')
        for i in range(4):
            b.take(sausages(20 + i + k, .30), place((q[0] + .14 + .25 * i, 1.63, z), r.uniform(-.3, .3)))
    b.stop(((x0 + x1) / 2, 1.2, (z1 + WALL - THICK) / 2), ((x1 - x0) / 2, 1.2, (z1 - WALL + THICK) / 2))
    # split wood beside it, and what one needs
    for k in range(9):
        i, j = (k, 0) if k < 4 else ((k - 4, 1) if k < 7 else (k - 7, 2))
        x, y = -4.62 + .15 * (i + .5 * j) + .06, .075 + .13 * j
        b.tube([(x, y, z1 + .10), (x + r.uniform(-.02, .02), y, z1 + .52)], [.070, .064], 7, 'bark', wob=.06)
    b.stop((-4.33, .19, z1 + .30), (.33, .19, .24))


def mouse(b, x, z):
    """somebody else has a shop in here: a hole in the foot of the right wall, before it a block out of a twig's end, a cleaver as long as a nail, and half a bone"""
    n = 8
    a = np.linspace(0, math.pi, n + 1)
    e = np.stack([0 * a + x - .012, .055 + np.sin(a) * .048, z + np.cos(a) * .048], 1)
    e = np.concatenate([[[x - .012, 0, z + .048]], e, [[x - .012, 0, z - .048]]])
    m = np.array([x - .012, .05, z])
    T = np.array([[m, e[k], e[k + 1]] for k in range(len(e) - 1)])
    b.tris(T, T[..., 1:] * 1., 'coal'), b.tris(T[:, ::-1], T[:, ::-1, 1:] * 1., 'coal')
    b.tube(e - v3(.006, 0, 0), .008, 5, 'wood')
    b.lathe([(.022, 0), (.020, .028), (.001, .029)], 8, (x - .10, .0, z + .06), 'end', .03)
    b.quads([[(x - .108, .026, z + .050), (x - .092, .026, z + .068), (x - .088, .045, z + .064), (x - .104, .045, z + .046)]], [[(0, 0), (.03, 0), (.03, .02), (0, .02)]], 'slab')
    b.quads([[(x - .092, .026, z + .068), (x - .108, .026, z + .050), (x - .104, .045, z + .046), (x - .088, .045, z + .064)]], [[(0, 0), (.03, 0), (.03, .02), (0, .02)]], 'slab')
    b.plank((x - .088, .042, z + .066), (x - .074, .052, z + .082), .006, .006, UP, 'wood')


def front(b, r):
    """the side of whoever buys: the window full of meat, a bench, the knives from one for a mouse to one for a giant"""
    w, d = b.w, b.d
    a, c, lo, hi = b.h['hatch']
    b.slab([(a - .10, d - .50), (c + .10, d - .50), (c + .10, d + .02), (a - .10, d + .02)], lo - .13, lo - .02, 'slab', bev=.016, bottom=True)
    for x in (a + .2, (a + c) / 2, c - .2):
        b.plank((x, 0, d - .28), (x, lo - .13, d - .28), .14, .34, (0, 0, 1), 'wood', 1, .012)
    b.stop(((a + c) / 2, (lo - .02) / 2, d - .24), ((c - a) / 2 + .10, (lo - .02) / 2, .26))
    y, z = hi - .06, d - .26
    b.tube([(a - .05, y, z), ((a + c) / 2, y + .01, z), (c + .05, y, z)], .017, 6, 'iron')
    for x in (a + .02, (a + c) / 2 + .1, c - .02):
        b.tube(b.bend([(x, y + .24, d + .01), (x, y + .20, z + .10), (x, y + .03, z + .01), (x, y - .02, z)], 2), .013, 5, 'iron')
    leg, rack = meat.leg, meat.rack
    for x, piece, t, lean, size in ((a + .28, sausages(31), .1, 0, 1.2), (a + .52, sausages(32), -.1, 0, 1.2), (a + .95, leg(33, .40), 2.9, .03, 1.5), (a + 1.50, rack(34, 7, .33, .35), 3.3, 0, 1.6), (a + 2.02, basturma(35), 3.0, 0, 1.2), (a + 2.28, basturma(36), 3.2, 0, 1.2),
                                    (a + 2.80, leg(37, .39, -1), 3.4, 0, 1.5), (a + 3.32, rack(38, 6, .33, .33, -1), 2.9, 0, 1.6), (a + 3.85, sausages(39), 0, 0, 1.2), (a + 4.10, sausages(40), .2, 0, 1.2)):
        hung(b, piece, (x, y, z), t, lean, size, .06)
    for x, rr, hh, t, l in ((a + .25, .11, .20, 'glaze', 'wood'), (c - .3, .12, .24, 'clay', 'linen'), (c - .6, .09, .18, 'glaze', 'wood')):
        b.jar((x, lo - .02, d - .24), rr, hh, t, 10, lid=l)
    b.bowl((a + 1.5, lo - .02, d - .25), .22, .10, 'wood', 13), b.heap((a + 1.5, lo + .03, d - .25), .19, .19, .07, 'flour', 4, 12, 3, .008)
    # the bench on the right with a fleece on it
    zb = 2.15
    b.plank((w - .26, .44, zb - .95), (w - .26, .44, zb + .95), .36, .06, UP, 'warm', 2, .012, -.01, .06)
    for z in (zb - .75, zb + .75):
        for s in (-1, 1):
            b.plank((w - .26 + s * .08, .43, z), (w - .26 + s * .14, 0, z + .03), .06, .05, (0, 0, 1), 'wood')
    b.stop((w - .24, .24, zb), (.20, .235, .95))
    b.heap((w - .26, .455, zb + .3), .185, .42, .06, 'linen', 5, 12, 3, .035, flat=.6)
    # the knives over it, and at its foot the hole of the one the smallest belongs to
    z0, yk = .62, 2.12
    b.plank((w - .03, yk + .06, z0 - .10), (w - .03, yk + .06, 3.55), .13, .045, (-1, 0, 0), 'warm', 3, .006)
    z = z0
    for k, s in enumerate((.09, .15, .24, .40, .62, .92)):
        z += s * .55
        cleaver(b, (w - .070, yk - .03 - s * .62, z), s)
        b.tube([(w - .078 - s * .007, yk - .04, z - s * .10), (w - .05, yk + .08, z - s * .10)], .006, 4, 'iron')
        z += s * .55 + .05
    mouse(b, w - .035, .78)
    # a stump for a table, on it a plate with dried beef and a glass of tea somebody has left
    tx, tz = w - 1.02, zb + .15
    b.lathe([(.27, 0), (.235, .06), (.225, .40), (.21, .43), (.001, .43)], 12, (tx, 0, tz), 'bark', .04)
    b.lathe([(.222, .425), (.205, .437), (.001, .434)], 12, (tx, 0, tz), 'end', .03)
    b.drum((tx, .215, tz), .24, .215)
    b.lathe([(.001, .436), (.06, .437), (.10, .452), (.098, .456), (.055, .444), (.001, .443)], 11, (tx - .03, 0, tz - .06), 'clay', .01)
    for k in range(5):
        b.plank((tx - .07 + .022 * k, .449 + .004 * k, tz - .10), (tx - .055 + .022 * k, .455 + .003 * k, tz - .02), .034, .005, UP, 'wool', wob=.2)
    b.lathe([(.022, .437), (.018, .455), (.017, .475), (.026, .502), (.024, .502), (.015, .476), (.001, .476)], 8, (tx + .09, 0, tz + .08), 'amber', .0)
    # a hide on the left wall, stretched to dry
    q = np.array([(-.95, .50), (-.62, .42), (-.25, .52), (.25, .50), (.62, .40), (.98, .52), (.86, .16), (.80, -.20), (1.0, -.58), (.60, -.46), (.10, -.56), (-.40, -.50), (-.98, -.62), (-.80, -.22), (-.84, .14)])
    yh, zh = 1.92, 2.45
    P = np.stack([np.full(len(q), -w + .05), q[:, 1] * 1.05 + yh, zh - q[:, 0]], 1)
    m = np.array([-w + .075, yh, zh])
    T = np.array([[m, P[k], P[(k + 1) % len(P)]] for k in range(len(P))])
    b.tris(T[:, ::-1], np.stack([T[..., 2], T[..., 1]], -1)[:, ::-1], 'leather', b.group())
    patch = lambda p: step(.10, .16, SOFT(p + 7.7, .26)) * (np.abs(p[:, 0] + w - .06) < .03) * (np.hypot(p[:, 1] - yh, (p[:, 2] - zh) * .6) < 1.)
    lt = NAMES.index('leather')
    b.soil(lambda p, f, t: (patch(p) * (t == lt), None), 'linen')
    for k in range(len(P)):
        if k % 2 == 0 or k in (5, 9):
            e = P[k] + unit(P[k] - m) * .10
            b.tube([P[k] - unit(P[k] - m) * .02, e], .004, 3, 'rope')
            b.tube([e - v3(.06, 0, 0), e + v3(.035, 0, 0)], .011, 5, 'wood')
    # bay and thyme between window and corner
    for k, (z, y) in enumerate(((3.72, 2.42), (3.98, 2.36))):
        b.tube([(w + .01, y + .10, z), (w - .16, y + .12, z)], .010, 5, 'wood')
        bundle(b, (w - .15, y, z), .40, .11, ('leaf', 'moss')[k], 3 + k)
    # beside the way in the shop's own baskets: one is lent to whoever comes
    b.plank((-1.60, .32, d - .27), (-.68, .32, d - .27), .40, .06, UP, 'warm', 1, .012, wob=.05)
    for x in (-1.50, -.78):
        b.plank((x, 0, d - .27), (x, .30, d - .27), .34, .06, (1, 0, 0), 'wood')
    b.stop((-1.14, .175, d - .26), (.46, .175, .22))
    b.mark('basket', (-.92, .35, d - .27), 0)
    for k in range(3):
        b.basket((-1.38 + .008 * k, .35 + .075 * k, d - .27), .185, .19, 11, flare=1.2, turn=.7 * k, rows=1, floor=.03)
    # left of the way in: salt, hides, baskets
    b.barrel((-w + .36, 0, 1.45), .29, .78, 13, 'wood', full='flour', heap=.05, hoops=(.14, .32, .70, .88)), b.drum((-w + .36, .39, 1.45), .32, .39)
    b.barrel((-w + .33, 0, 2.12), .25, .60, 12, 'wood', open_=False, hoops=(.14, .32, .70, .88)), b.drum((-w + .33, .30, 2.12), .28, .30)
    b.basket((-w + .33, .58, 2.12), .20, .20, 11, flare=1.12)



def boat(b, at, long, turn, laden=True):
    """a walnut-brown boat cut from one piece of bark, a piece of beef on leaves in it"""
    s = Bag(int(b.r.integers(1e6)))
    n = 7
    x = np.linspace(-1, 1, n)
    half = (1 - np.abs(x) ** 2.4) * long * .27 + .003
    rim = .030 + .020 * np.abs(x) ** 2
    rows = [np.stack([x * long / 2, rim, half * k], 1) for k in (-1,)] + [np.stack([x * long * .42, rim * 0 - .012, half * .35 * -1], 1), np.stack([x * long * .42, rim * 0 - .012, half * .35], 1), np.stack([x * long / 2, rim, half], 1)]
    P = np.array(rows)
    U = np.stack(np.meshgrid(x * long / 2, [0, .05, .08, .13]), -1)
    g = s.group()
    s.grid(P, U, 'bark', g, flip=False), s.grid(P * [.94, 1, .84] + [0, .006, 0], U, 'warm', g, flip=True)
    if laden:
        for a, x in ((.35, -.05), (1.9, -.10), (3.3, .06), (4.6, .08), (5.7, .02)):
            d = v3(math.cos(a), .34, math.sin(a) * .8)
            leaf(s, v3(x * long, .008, 0), d, UP, long * .40, long * .26)
        p = foods.model('meat')[0]
        k = long * .54 / np.ptp(p, axis=0).max()
        mid = (p.min(0) + p.max(0)) / 2
        foods.into(s, 'meat', place((0, .032, 0), 1.45) @ place(-mid * k, 0, 0, 0, k))
    b.take(s, place(at, turn))


def cleaver(b, at, s):
    """hangs with its back to the wall, blade down: a broad blade with a ground edge and a hole. s: how long the blade is"""
    at = np.asarray(at, float)
    t = .008 + s * .016
    # along z and y: the back of the blade is straight, its edge a little round, the lower corner cut off
    q = np.array([(-.27, .0), (.20, -.02), (.255, -.12), (.285, -.40), (.285, -.72), (.24, -.99), (-.17, -1.0), (-.27, -.90)]) * s
    e = np.array([(.20, -.02), (.255, -.12), (.285, -.40), (.285, -.72), (.24, -.99)]) * s                      # the edge, ground bright
    inner = e - np.array([.055, 0]) * s
    put = lambda k, x: np.stack([np.zeros(len(k)) + x, k[:, 1], k[:, 0]], 1) + at
    g = b.group()
    b.fine = getattr(b, 'fine', []) + [g]
    face = np.array([q[0], *inner, q[6], q[7]])
    m = face.mean(0)
    tri = lambda a, c, x: np.array([[*put(np.array([a]), x), *put(np.array([m]), x), *put(np.array([c]), x)]])
    for k in range(len(face)):
        a, c = face[k], face[(k + 1) % len(face)]
        b.tris(tri(a, c, -t), np.array([[a, m, c]]) + .3, 'slab', g)
    for k in range(4):
        b.quads([[*put(np.array([inner[k], inner[k + 1]]), -t), *put(np.array([e[k + 1], e[k]]), -t * .45)]], [[inner[k], inner[k + 1], e[k + 1], e[k]]], 'plaster', g)
    for k in range(len(q)):
        a, c = q[k], q[(k + 1) % len(q)]
        x0 = -t if k in (0, 5, 6, 7) else -t * .45
        b.quads([[*put(np.array([a, c]), 0), *put(np.array([c, a]), x0)]], [[a, c, c + .01, a + .01]], 'iron', g)
    if s > .2:
        n = 7
        o = np.array([-.17, -.90]) * s
        ring = o + .035 * s * np.stack([np.cos(np.arange(n) * TAU / n), np.sin(np.arange(n) * TAU / n)], 1)
        P = put(ring, -t - .002)
        b.tris(np.array([[P[0], P[j], P[j + 1]] for j in range(1, n - 1)]), np.array([[ring[0], ring[j], ring[j + 1]] for j in range(1, n - 1)]), 'coal', g)
    m = at + v3(-t * .5, 0, -s * .10)
    b.tube([m - UP * .03 * s, m + UP * s * .30, m + UP * s * .62], [.010 + s * .042, .008 + s * .034, .011 + s * .046], 7, 'wood')
    for y in (.12, .40):
        b.tube([m + UP * s * y - v3(.012 + s * .045, 0, 0), m + UP * s * y], .004 + s * .008, 5, 'iron')

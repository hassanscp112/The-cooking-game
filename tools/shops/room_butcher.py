"""The butcher: a high hall under a hull of boards. Whoever comes in sees all of it at once: the counter with everything for sale in one row, behind it the wall where the day's meat
hangs and the block, at its left end the smoking oven, closed all round, with sausages behind its open doors, over the wall the loft where they dry afterwards, and at the right a
wide arch into the cold room: a real room of 7.2 by 2.8 m, where quarters of beef hang over running water. What hangs swings when somebody walks into it (swing)."""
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

HOUSES['butcher'] = dict(inside=(9.6, 8.6), high=3.0, ridge=5.2, door=(-4.2, -1.7, 0, 2.6), hatch=(-.5, 4.1, .95, 2.4), keeper=(.35, .26, 0))
WET, SLOT = (-4.12, -3.82), (-3.35, -2.25, 1.45, 2.15)                                  # where the brook comes through the walls, and the hole on the cold side that lets in some day
Z0, Z1, X1 = .68, 1.28, 3.25                                                          # the counter: its butcher's edge, its edge to whoever buys, its right end
ZC = .97                                                                              # what lies on it lies round this line
WALL, THICK = -1.25, .26                                                             # the wall behind the butcher
ARCH = (1.35, 4.40, 2.05, 2.62)                                                       # its opening into the cold room: from, to, where it begins to bend, its top
LOFT = 2.95
SMOKE, FRONT = -2.70, WALL + .20                                                      # the smoking oven: its right side, its front
COLD = SMOKE + .26                                                                    # the left end of the cold room
RAIL = (2.38, -3.95)                                                                  # what the quarters hang from: height, z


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
    loft(b, r)
    front(b, r)
    s = Bag(3)                                                # the last one does not hang: the tail of the mouse, it slips into the wall
    s.tube([(.02, .016, 0), (-.03, .010, .006), (-.075, .007, .030), (-.105, .007, .018), (-.135, .008, -.012)], [.0075, .0068, .0055, .004, .0022], 5, 'leather')
    swing(b, s, (w - .035, 0, .775))
    for x, y, z, s, p in ((.35, 2.35, ZC, 1.3, 1.7), (-2.6, 2.40, ZC, 1.3, 1.7), (2.3, 2.75, 2.5, 1.3, 1.6), (-3.0, 2.80, 2.7, 1.2, 1.4), (-.75, 2.12, -2.75, 1.15, 1.15), (2.9, 2.14, -2.65, 1.15, 1.15)):
        lantern(b, (x, y, z), s, (hull(x) if z > WALL else LOFT - .10) - y - .03)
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
    b.soil(lambda p, f, t: (np.maximum(.95 * bare(p), .95 * step(.75, .35, p[:, 1] + .35 * SOFT(p, .5))), None), 'fieldstone')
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
    stones(b, COLD, w, -3.52, WALL - THICK, .74, 'flag', 9, .030, 0., .05, .014, rows=False, uneven=.005)
    b.quads([[(COLD, -.022, -3.50), (w, -.022, -3.50), (w, -.022, -3.74), (COLD, -.022, -3.74)]], [[(0, 0), (7, 0), (7, .24), (0, .24)]], 'slab')      # a gutter before the trough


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
    zs = ZC
    seesaw(b, (.35, 0, zs), 0, top, (.68, 0, .03))
    b.mark('counter', (.35, top, zs), 0)
    b.mark('slate', (1.42, top, zs), 0)
    b.mark('bell', (1.0, top, ZC - .18), 0)
    price = lambda k, x: b.mark('price_' + k, (x, .80, Z1 + .035), 0)
    # boards with ferns under the lamb and the chicken
    for x, half, kind, many, t in ((-3.62, (.36, .19), 'lamb', 8, .04), (-2.62, (.34, .19), 'chicken', 7, -.05)):
        s = Bag(int(x * -100))
        s.plank((-half[0], .014, 0), (half[0], .014, 0), half[1] * 2, .028, UP, 'warm', 1, .006, wob=.05)
        for k in (-1, 1):
            s.plank((-half[0], .034, k * (half[1] - .008)), (half[0], .034, k * (half[1] - .008)), .030, .016, (0, 0, 1), 'wood', wob=.1)
        for k in range(12):
            leaf(s, v3(r.uniform(-.8, .8) * half[0], .030, r.uniform(-.7, .7) * half[1]), v3(r.normal(), .02, r.normal()), UP, .17, .06, 'leaf', .12)
        b.take(s, place((x, top, ZC), t))
        b.pile(kind, (x, top + .045, ZC), (half[0] * .66, half[1] * .36), many, t, lies='z' if kind == 'chicken' else None)
        price(kind, x)
    # today's cut: a round block under its own lamp
    b.lathe([(.215, 0), (.232, .02), (.228, .064), (.21, .076), (.001, .074)], 16, (-1.72, top, ZC), 'warm', .02, squash=(1.45, 1.))
    b.mark('ware_cut', (-1.72, top + .075, ZC), 0), price('cut', -1.72)
    # a wide pot of tail fat
    rr, hh, x = .150, .14, -.98
    b.lathe([(.7 * rr, 0), (rr, .04), (rr * 1.04, hh * .7), (rr * .98, hh), (rr * .98 - .012, hh), (rr * .98 - .012, hh * .55), (.001, hh * .55)], 13, (x, top, ZC), 'clay', .015)
    b.pile('tail_fat', (x, top + .085, ZC), (.035, .035), 4, round_=True, lies='x', up=.05), price('tail_fat', x)
    # bones for soup in a flat basket
    x = 2.30
    b.basket((x, top, ZC + .02), .27, .13, 13, flare=1.12)
    b.heap((x, top + .05, ZC + .02), .235, .235, .015, 'straw', 1, 11, 2, .012)
    b.pile('bone', (x, top + .09, ZC + .02), (.13, .13), 14, round_=True), price('bone', x)
    b.jar((3.02, top, ZC - .15), .075, .17, 'glaze', 10, lid='wood'), b.jar((2.86, top, ZC - .19), .055, .20, 'clay', 9, lid='linen')


def hung(b, piece, at, turn=0., size=1., hook=.10, r=.03, lean=0.):
    """something on an iron hook from a rail at `at`. The hook goes through it from behind, 4 cm under its top, and its point looks out in front. r: how thick it is there"""
    s = Bag(int(b.r.integers(1e6)))
    r = r * size
    y = -.055 - hook
    s.tube(s.bend([(0, -.012, .017), (0, .013, .016), (0, .013, -.014), (0, -.05, -.020), (0, y, -r - .010), (0, y - .045, -r * .7), (0, y - .058, 0), (0, y - .040, r * .8), (0, y - .004, r + .014), (0, y + .022, r + .020)], 2), .0075, 5, 'iron')
    s.take(piece, place((0, y, 0), 0., lean, 0., size))
    swing(b, s, at, turn)


def swing(b, s, at, turn=0.):
    b.hooks.append([*[round(float(v), 3) for v in at], round(float(-min(p[..., 1].min() for p in s.p)), 3)])
    for q in s.b:
        q[..., 1] = len(b.hooks) / 255.
    b.swung.take(s, place(at, turn))


def sausages(seed, long=.36, wide=.085, many=9, n=6):
    """sujuk: beef with garlic in a horseshoe, dark and dry"""
    s = Bag(seed)
    t = np.linspace(-1, 1, many)
    pts = np.stack([wide * t * (1 + .15 * (1 - t * t)), -(1 - t * t) ** .55 * long, .012 * np.sin(t * 3 + seed)], 1)
    s.tube(pts, np.interp(t, np.linspace(-1, 1, 9), [.008, .020, .024, .025, .0245, .025, .024, .020, .008]), n, 'leather', wob=.05)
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


def frame_of(b, q, z, r, wide=.17, out=.035, tile='slab', sill=True, deep=.24):
    """cut stones round an opening in a wall that looks to +z. q: from, to, low, high"""
    a, c, lo, hi = q
    f = lambda x0, x1, y0, y1, o: b.box(((x0 + x1) / 2, (y0 + y1) / 2, z + o - deep / 2), ((x1 - x0) / 2 - .003, (y1 - y0) / 2 - .003, deep / 2), tile, bev=.014, wob=.03, along=0 if x1 - x0 > y1 - y0 else 1)
    f(a - wide * 1.2, c + wide * 1.1, hi, hi + wide * 1.15, out + .008)
    for x, s in ((a, -1), (c, 1)):
        n = max(1, int(round((hi - lo) / .30)))
        for k in range(n):
            q_ = wide * (1.25 if k % 2 else .85)
            f(min(x, x + s * q_), max(x, x + s * q_), lo + (hi - lo) * k / n, lo + (hi - lo) * (k + 1) / n, out + r.uniform(-.006, .006))
    if sill:
        f(a - wide, c + wide, lo - .10, lo, out + .05)


def hole(b, q, z, deep, tile, floor_=None):
    """the inside of a box in a wall, seen from +z"""
    a, c, lo, hi = q
    e = z - deep
    w, h = c - a, hi - lo
    b.quads([[(a, lo, e), (c, lo, e), (c, hi, e), (a, hi, e)]], [[(0, 0), (w, 0), (w, -h), (0, -h)]], tile)
    for x, f in ((a, False), (c, True)):
        b.quads([[(x, lo, z), (x, lo, e), (x, hi, e), (x, hi, z)]], [[(0, 0), (deep, 0), (deep, -h), (0, -h)]], tile, flip=f)
    b.quads([[(a, hi, e), (c, hi, e), (c, hi, z), (a, hi, z)]], [[(0, 0), (w, 0), (w, deep), (0, deep)]], tile)
    b.quads([[(a, lo, z), (c, lo, z), (c, lo, e), (a, lo, e)]], [[(0, 0), (w, 0), (w, deep), (0, deep)]], floor_ or tile)


def knife(b, at, long, wide=.030, hook=True):
    """hangs flat on a wall that looks to +z, blade down"""
    x, y, z = at
    g = b.group()
    b.fine = getattr(b, 'fine', []) + [g]
    q = np.array([(-wide / 2, 0), (wide / 2, 0), (wide / 2, -long * .62), (-wide * .12, -long), (-wide / 2, -long * .9)])
    P = np.stack([q[:, 0] + x, q[:, 1] + y, np.full(5, z + .012)], 1)
    b.tris(np.array([[P[0], P[k + 1], P[k]] for k in range(1, 4)]), np.array([[q[0], q[k + 1], q[k]] for k in range(1, 4)]), 'slab', g)
    b.quads([[P[1], P[1] - v3(0, 0, .010), P[2] - v3(0, 0, .010), P[2]]], [[(0, 0), (.01, 0), (.01, .1), (0, .1)]], 'plaster', g)
    b.tube([(x, y - .008, z + .010), (x, y + .055, z + .011), (x, y + .115, z + .010)], [.011, .013, .015], 6, 'wood')


def saw(b, at, long=.52):
    """a bone saw: a bow of iron, a thin blade in it, a wooden grip"""
    x, y, z = at
    b.tube([(x - long / 2, y - .15, z), (x - long / 2, y - .03, z), (x - long * .42, y, z), (x + long * .42, y, z), (x + long / 2, y - .03, z), (x + long / 2, y - .17, z)], .009, 5, 'iron')
    g = b.group()
    b.fine = getattr(b, 'fine', []) + [g]
    b.quads([[(x - long / 2, y - .165, z + .004), (x + long / 2, y - .165, z + .004), (x + long / 2, y - .125, z + .004), (x - long / 2, y - .125, z + .004)]], [[(0, 0), (long, 0), (long, .04), (0, .04)]], 'slab', g)
    b.tube([(x + long / 2, y - .02, z + .004), (x + long / 2 + .055, y - .045, z + .004), (x + long / 2 + .065, y - .10, z + .004), (x + long / 2 + .01, y - .155, z + .004)], .016, 6, 'wood')


def behind(b, r):
    """the wall behind the butcher, from top to bottom: today's meat on a rail, sorted by kind; the tools on a board; the table where sausages are being made just now. Before it the block"""
    z = WALL
    zr, yr = z + .32, 2.30
    x0, x1 = -2.58, 1.12
    b.tube([(x0, yr, zr), (-1.4, yr + .004, zr), (0, yr, zr), (x1, yr + .004, zr)], .017, 6, 'iron')
    for x in (x0 + .10, -1.20, x1 - .10):                            # brackets, each with a plate on the wall and a strut
        b.box((x, yr + .06, z + .010), (.035, .13, .012), 'iron', bev=.004, along=1)
        b.tube([(x, yr + .13, z), (x, yr + .10, zr - .10), (x, yr + .02, zr)], .012, 5, 'iron')
        b.tube([(x, yr - .05, z + .01), (x, yr + .06, z + .17)], .010, 5, 'iron')
    for x, piece, t, size, rr in ((-2.36, meat.shin(1), .5, 1.22, .022), (-2.08, meat.shin(2, .44, -1), -.4, 1.18, .022), (-1.62, meat.roast(3, 5, .30), .55, 1.22, .055), (-.78, meat.roast(4, 5, .30, -1), -.50, 1.22, .055),
                                  (-.32, meat.roast(5, 6, .27), .5, .92, .055), (.06, meat.roast(6, 6, .27), -.42, .92, .055)):
        hung(b, piece, (x, yr, zr), t, size, .09, rr)
    for x, piece, t in ((.36, basturma(3), .15), (.58, basturma(4), -.2), (.80, sausages(7), .25), (.98, sausages(8), -.1)):
        hung(b, piece, (x, yr, zr), t, 1.12, .05, .018)
    # the board with the tools
    b.plank((-2.50, 1.44, z + .025), (1.10, 1.44, z + .025), .12, .045, (0, 0, 1), 'warm', 4, .008, wob=.05)
    for x in (-2.35, -.95, .95):
        b.lathe([(.013, 0), (.013, .010), (.001, .014)], 6, (x, 1.44, z + .046), 'iron', axis=(0, 0, 1))
    saw(b, (-2.10, 1.40, z + .075)), b.tube([(-2.10, 1.47, z + .04), (-2.10, 1.415, z + .10)], .008, 5, 'wood')
    for x, l, wd in ((-1.62, .26, .036), (-1.50, .21, .030), (-1.39, .17, .026), (-1.29, .13, .022)):
        knife(b, (x, 1.36, z + .045), l, wd)
    b.tube([(-1.17, 1.46, z + .06), (-1.17, 1.38, z + .062)], [.015, .013], 6, 'wood'), b.tube([(-1.17, 1.38, z + .062), (-1.17, 1.10, z + .06)], [.008, .005], 6, 'iron')      # the steel
    s = Bag(5)                                                     # two cleavers: the shape is made for the right wall, so it is turned
    s.fine = []
    cleaver(s, (-.07, 0, 0), .20), cleaver(s, (-.07, -.02, .36), .25)
    b.take(s, place((-.86, 1.24, z + .005), -math.pi / 2))
    b.fine = getattr(b, 'fine', []) + s.fine
    for x in (-.18, -.02):                                         # a ladle and a skimmer
        b.tube([(x, 1.46, z + .07), (x, 1.12, z + .06)], .007, 5, 'iron')
        b.lathe([(.001, -.02), (.035, -.012), (.046, .012), (.040, .012), (.001, -.008)], 9, (x, 1.10, z + .075), 'iron', axis=unit((0, .35, 1)))
    s = Bag(8)
    braid(s, (0, -.02, 0), .42, 'garlic', .032, 9, 3)
    swing(b, s, (.30, 1.44, z + .09))
    # the table: a bowl of minced beef, red pepper, garlic, a horn to fill the skins with, and what is finished in a coil
    ty = .90
    b.plank((-.66, ty - .03, z + .235), (1.18, ty - .03, z + .235), .44, .06, UP, 'warm', 3, .010, wob=.03)
    for x in (-.54, 1.06):
        for q in (.07, .40):
            b.plank((x, 0, z + q), (x, ty - .06, z + q), .075, .075, (1, 0, 0), 'wood', 1, .008)
        b.plank((x, .20, z + .05), (x, .20, z + .42), .09, .035, UP, 'wood')
    b.plank((-.60, .235, z + .235), (1.12, .235, z + .235), .38, .035, UP, 'wood', 3, .006, wob=.05)
    b.stop((.26, .45, z + .22), (.93, .45, .23))
    b.bowl((-.36, ty, z + .24), .19, .11, 'wood', 14), b.heap((-.36, ty + .075, z + .24), .165, .165, .065, 'food0', 4, 11, 3, .012)
    _on_page(b, meat.CUT)
    b.bowl((.02, ty, z + .16), .095, .06, 'clay', 11), b.heap((.02, ty + .040, z + .16), .078, .078, .030, 'rust', 6, 9, 2, .006)
    b.bowl((.02, ty, z + .37), .075, .05, 'clay', 11), b.heap((.02, ty + .034, z + .37), .060, .060, .020, 'flour', 7, 9, 2, .005)
    b.lathe([(.013, 0), (.016, .06), (.045, .13), (.060, .15), (.055, .15), (.040, .13), (.001, .10)], 9, (.21, ty + .035, z + .14), 'horn', axis=unit((.95, .10, .3)))
    q = np.linspace(0, 1, 26)
    a = q * TAU * 2.6
    b.tube(np.stack([.60 + np.cos(a) * (.055 + .13 * q), np.full(26, ty + .022) , z + .24 + np.sin(a) * (.055 + .13 * q) * .95], 1), np.where(np.arange(26) % 5 == 0, .013, .022), 6, 'leather', wob=.03)
    b.jar((.98, ty, z + .15), .075, .17, 'glaze', 11, lid='linen'), b.jar((.99, ty, z + .35), .055, .12, 'clay', 10, lid='wood')
    for x, rr, hh, t, l in ((-.36, .13, .30, 'clay', 'wood'), (-.05, .11, .24, 'glaze', 'linen'), (.88, .13, .32, 'clay', 'linen')):
        b.jar((x, .253, z + .23), rr, hh, t, 11, lid=l)
    b.basket((.42, .253, z + .24), .19, .19, 12, flare=1.12), b.heap((.42, .40, z + .24), .165, .165, .05, 'linen', 6, 10, 3, .02)
    # the block, worn hollow, with a band of iron, chips and sawdust round it
    bx, bz = -1.42, -.66
    b.lathe([(.44, 0), (.42, .06), (.405, .40), (.41, .78), (.40, .835)], 18, (bx, 0, bz), 'bark', .03)
    b.lathe([(.40, .835), (.385, .85), (.30, .846), (.16, .834), (.001, .828)], 18, (bx, 0, bz), 'end', .02)
    b.lathe([(.413, .67), (.420, .675), (.420, .725), (.413, .73)], 18, (bx, 0, bz), 'iron', .008)
    b.drum((bx, .42, bz), .41, .42)
    b.mark('work', (bx + .10, .842, bz + .05), 0)
    b.mark('tool', (bx - .20, .845, bz - .10), 0)
    b.soil(lambda p, f, t: (None, .8 * step(1.05, .35, np.hypot(p[:, 0] - bx - .2, (p[:, 2] - bz) * 1.2) + .3 * SOFT(p, .25)) * (p[:, 1] < .03) * (f[:, 1] > .7)), None, 'straw')
    # beside the arch a leather apron, and the birch broom under it
    ax, y = 4.60, 1.86
    b.tube([(ax, y, z), (ax, y + .015, z + .08)], .010, 5, 'iron')
    b.ring(np.stack([ax + .05 * np.cos(np.linspace(0, TAU, 9)[:-1]), y - .06 + .07 * np.sin(np.linspace(0, TAU, 9)[:-1]), np.full(8, z + .055)], 1), .006, 4, 'leather')
    v, X = np.linspace(0, 1, 6), np.linspace(-1, 1, 7)
    P = np.array([[(ax + t * np.interp(k, [0, .22, .34, 1], [.075, .085, .155, .165]), y - .12 - .80 * k, z + .050 + .018 * math.sin(t * 5 + k * 3) * (.3 + k)) for t in X] for k in v])
    U = np.stack(np.meshgrid(X * .16, v * .8), -1)
    g = b.group()
    b.grid(P[::-1], U[::-1], 'leather', g)
    # it is not all one brown: what the work left on it
    b.soil(lambda p, f, t: (.62 * step(.15, .45, SOFT(p + 3.1, .16)) * (t == NAMES.index('leather')) * (np.abs(p[:, 0] - ax) < .2) * (p[:, 1] < y - .3), None), 'rust')


def _on_page(b, box):
    """the last thing that was made wears a box of the meat's own picture"""
    u = b.u[-1]
    lo, hi = u.min((0, 1)), u.max((0, 1))
    k = (u - lo) / np.maximum(hi - lo, 1e-6)
    b.u[-1] = meat.at(box, k[..., 0], k[..., 1])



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
    """behind the arch: a room one can turn round in. Along its back runs the brook in a trough of stone, over it hang the quarters; upstream stand crocks in the water.
    Opposite the salting table, at the left end shelves. It stays cool: thick stone, running water, a hole to the north"""
    w, d = b.w, b.d
    z0, z1 = WALL - THICK, WALL
    top = LOFT - .06
    arch_wall(b, SMOKE, w, z1, ARCH, -.05, top, 'plaster', 1, 5)
    arch_wall(b, COLD, w, z0, ARCH, -.05, top, 'plaster', -1, 6)
    # the arch is of cut stones, they stand out a little
    m = 15
    an = np.linspace(math.pi, 0, m + 1)
    c0 = (ARCH[0] + ARCH[1]) / 2
    e = np.stack([c0 + np.cos(an) * (ARCH[1] - ARCH[0]) / 2, ARCH[2] + np.sin(an) * (ARCH[3] - ARCH[2])], 1)
    o = np.stack([c0 + np.cos(an) * ((ARCH[1] - ARCH[0]) / 2 + .24), ARCH[2] + np.sin(an) * (ARCH[3] - ARCH[2] + .24)], 1)

    def voussoir(a0, a1, o1, o0):
        s0, s1 = z0 - .03, z1 + .035 + r.uniform(-.008, .012)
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
    b.stop(((SMOKE + ARCH[0]) / 2, 1.2, (z0 + z1) / 2), ((ARCH[0] - SMOKE) / 2, 1.2, THICK / 2))
    b.stop(((w + ARCH[1]) / 2, 1.2, (z0 + z1) / 2), ((w - ARCH[1]) / 2, 1.2, THICK / 2))
    # the left end: the back of the oven's block, closed, whitened like the rest. Out of a mouth in it comes the brook
    zc = sum(WET) / 2
    n = 6
    cuts = [-d, WET[0], WET[1], -3.2, -2.6, -2.0, z0]
    for za, zb in zip(cuts, cuts[1:]):
        for ya, yb in ((-.05, .66), (.66, 1.16), (1.16, 2.0), (2.0, top)):
            if za == WET[0] and ya == .66:
                continue
            b.quads([[(COLD, ya, zb), (COLD, ya, za), (COLD, yb, za), (COLD, yb, zb)]], [[(-zb, -ya), (-za, -ya), (-za, -yb), (-zb, -yb)]], 'plaster')
    b.quads([[(COLD - .5, .66, WET[1]), (COLD - .5, .66, WET[0]), (COLD - .5, 1.16, WET[0]), (COLD - .5, 1.16, WET[1])]], [[(0, 0), (.3, 0), (.3, .5), (0, .5)]], 'coal')
    for z, f in ((WET[0], False), (WET[1], True)):
        b.quads([[(COLD - .5, .66, z), (COLD, .66, z), (COLD, 1.16, z), (COLD - .5, 1.16, z)]], [[(0, 0), (.5, 0), (.5, -.5), (0, -.5)]], 'fieldstone', flip=f)
    b.quads([[(COLD - .5, 1.16, WET[0]), (COLD, 1.16, WET[0]), (COLD, 1.16, WET[1]), (COLD - .5, 1.16, WET[1])]], [[(0, 0), (.5, 0), (.5, .3), (0, .3)]], 'fieldstone')
    b.box((COLD, 1.25, zc), (.05, .09, .27), 'slab', bev=.014, wob=.03, along=2)
    # the brook in its trough of stone along the back wall
    n = 6
    xs = np.linspace(COLD, w, n + 1) + np.concatenate([[0], r.uniform(-.15, .15, n - 1), [0]])
    front_, bed = WET[1] + .10, .66
    wall(b, (COLD, 0, front_), (1, 0, 0), w - COLD, .82, 'fieldstone', bulge=.012, seed=7, free=True, cell=.6)
    for k in range(n):
        xa, xb = xs[k] + .003, xs[k + 1] - .003
        y = .985 + r.uniform(-.005, .005)
        b.slab([(xa, WET[1]), (xb, WET[1]), (xb, front_ + .05), (xa, front_ + .05)], .80, y, 'slab', bev=.016)
        b.slab([(xa, -d), (xb, -d), (xb, WET[0]), (xa, WET[0])], .84, y + .02, 'slab', bev=.014)
    L = w - COLD + .5
    b.quads([[(COLD - .5, bed, WET[1]), (w, bed, WET[1]), (w, bed, WET[0]), (COLD - .5, bed, WET[0])]], [[(0, 0), (L, 0), (L, .3), (0, .3)]], 'flag')
    b.quads([[(COLD, bed, WET[0]), (w, bed, WET[0]), (w, .9, WET[0]), (COLD, .9, WET[0])]], [[(0, 0), (L, 0), (L, -.25), (0, -.25)]], 'slab')
    b.quads([[(w, bed, WET[1]), (COLD, bed, WET[1]), (COLD, .9, WET[1]), (w, .9, WET[1])]], [[(0, 0), (L, 0), (L, -.25), (0, -.25)]], 'slab')
    b.water = Bag(7)
    X, zz = np.linspace(COLD - .45, w + .04, 21), np.array([WET[1], zc, WET[0]])
    b.water.grid(np.array([[(x, .915, z) for x in X] for z in zz]), np.stack(np.meshgrid(X, zz), -1), 'glaze', 1)
    b.stop(((w + COLD) / 2, .49, (front_ - d) / 2), ((w - COLD) / 2, .49, (front_ + d) / 2 + .05))
    b.mark('water', (0, .915, zc), 0)
    for x, rr, hh, t, l in ((-2.10, .115, .46, 'clay', 'linen'), (-1.80, .125, .40, 'glaze', 'wood'), (-1.47, .115, .48, 'clay', 'wood'), (-1.17, .12, .42, 'clay', 'linen')):      # they stand in the water up to their necks
        b.jar((x, bed, zc), rr, hh, t, 12, lid=l)
    # the rail over the water, irons down from the beams, six quarters, fore and hind by turns
    y, z = RAIL
    b.tube([(-.95, y, z), (1.0, y, z), (2.9, y, z), (w - .10, y, z)], .024, 6, 'iron')
    for x in (-.70, .90, 2.50, 4.05):
        b.tube([(x, y + .01, z), (x, y + .20, z), (x, top + .02, z)], .013, 5, 'iron')
        b.box((x, top - .010, z), (.05, .012, .05), 'iron')
    for x, piece, t, size, rr, h in ((-.28, meat.hind(11), .30, 1., .030, .05), (.38, meat.fore(12), 2.75, 1., .050, .07), (1.22, meat.hind(13, 1.05, -1), -.35, 1., .030, .05), (1.92, meat.fore(14, .88, -1), .35, 1., .050, .07), (2.92, meat.hind(15, 1.07), 3.45, .98, .030, .05), (3.58, meat.fore(16, .84), -.30, .98, .050, .07)):
        hung(b, piece, (x, y, z), t, size, h, rr)
    # the salting table under a shelf
    ta, tb, tz = -1.02, .92, z0 - .30
    b.slab([(ta, z0 - .02), (tb, z0 - .02), (tb, z0 - .60), (ta, z0 - .60)], .80, .90, 'slab', bev=.016, bottom=True)
    for x in (ta + .16, tb - .16):
        b.box((x, .40, tz), (.11, .40, .24), 'fieldstone', bev=.012, wob=.03, along=1)
    b.stop(((ta + tb) / 2, .45, tz), ((tb - ta) / 2, .45, .30))
    q = (-.42, .90, tz)                                            # a flat chest of salt, beef lies in it half covered
    for s in (-1, 1):
        b.plank((q[0] - .46, .98, tz + s * .20), (q[0] + .46, .98, tz + s * .20), .16, .026, (0, 0, 1), 'wood', 1, .004, wob=.04)
        b.plank((q[0] + s * .45, .98, tz - .19), (q[0] + s * .45, .98, tz + .19), .16, .026, (1, 0, 0), 'wood', 1, .004, wob=.04)
    b.heap((q[0], .99, tz), .435, .185, .035, 'flour', 14, 14, 4, .016, flat=.75)
    b.quads([[(q[0] - .44, .985, tz + .19), (q[0] + .44, .985, tz + .19), (q[0] + .44, .985, tz - .19), (q[0] - .44, .985, tz - .19)]], [[(0, 0), (.9, 0), (.9, .4), (0, .4)]], 'flour')
    for x, t, k in ((-.66, .25, 21), (-.20, -.35, 22)):
        b.take(meat.roast(k, 4, .24), place((x, 1.045, tz + .06), math.pi + t, -1.45, 0, .85))
    b.bowl((.30, .90, tz + .05), .14, .09, 'wood', 13), b.heap((.30, .955, tz + .05), .12, .12, .05, 'flour', 4, 10, 3, .008)
    b.plank((.33, 1.01, tz + .02), (.44, 1.10, tz - .10), .05, .012, UP, 'warm')                        # a scoop in it
    b.jar((.62, .90, tz + .10), .085, .20, 'glaze', 11, lid='wood'), b.jar((.76, .90, tz - .08), .065, .15, 'clay', 11, lid='linen')
    b.sack((-.05, 0, tz + .02), .20, .46, 'flour', .06, 3), b.barrel((.42, 0, tz + .02), .20, .52, 12, 'wood', open_=False)
    b.plank((ta + .05, 1.66, z0 - .13), (tb - .05, 1.66, z0 - .13), .24, .045, UP, 'warm', 3, .008, wob=.05)
    for x in (ta + .25, tb - .25):
        b.plank((x, 1.63, z0 - .02), (x, 1.63, z0 - .22), .05, .05, UP, 'wood'), b.plank((x, 1.40, z0 - .015), (x, 1.61, z0 - .19), .045, .04, (0, 0, -1), 'wood')
    for x, rr, hh, t, l in ((-.80, .10, .26, 'clay', 'linen'), (-.54, .09, .21, 'glaze', 'wood'), (-.28, .105, .30, 'clay', 'wood'), (.02, .08, .18, 'clay', 'linen'), (.26, .10, .25, 'glaze', 'linen'), (.52, .085, .28, 'clay', 'wood'), (.76, .08, .19, 'clay', 'linen')):
        b.jar((x, 1.683, z0 - .13), rr, hh, t, 11, lid=l)
    # two barrels of beef in brine in the corner, a stone holds each lid down
    for x, z, rr, hh in ((COLD + .36, z0 - .36, .29, .74), (COLD + .98, z0 - .32, .25, .62)):
        b.barrel((x, 0, z), rr, hh, 14, 'wood', open_=False, hoops=(.12, .30, .70, .88)), b.drum((x, hh / 2, z), rr * 1.1, hh / 2)
        b.lathe([(rr * .84, hh - .03), (rr * .84, hh + .005), (.001, hh + .008)], 14, (x, 0, z), 'warm', .01)
        b.lathe([(.10, hh), (.125, hh + .04), (.10, hh + .10), (.001, hh + .115)], 9, (x + .02, 0, z - .01), 'flag', .10)
    # stone shelves at the left end: tubs of fat under cloth, small casks
    for y, hh in ((.42, .05), (1.02, .05), (1.62, .05)):
        b.slab([(COLD - .01, -3.42), (COLD + .36, -3.42), (COLD + .36, -2.36), (COLD - .01, -2.36)], y - hh, y, 'slab', bev=.012, bottom=True)
    for z in (-3.36, -2.42):
        b.box((COLD + .16, .82, z), (.15, .82, .045), 'slab', bev=.010, along=1)
    b.stop((COLD + .18, .83, -2.89), (.19, .83, .53))
    for y, row in ((.42, ((-3.12, .13, .34, 'clay', 'linen'), (-2.82, .12, .30, 'clay', 'wood'), (-2.56, .10, .36, 'glaze', 'wood'))), (1.02, ((-3.16, .10, .24, 'glaze', 'linen'), (-2.90, .115, .28, 'clay', 'linen'), (-2.62, .10, .22, 'clay', 'wood'))), (1.62, ((-3.10, .11, .30, 'clay', 'wood'), (-2.60, .10, .26, 'glaze', 'linen')))):
        for z, rr, hh, t, l in row:
            b.jar((COLD + .19, y, z), rr, hh, t, 11, lid=l)
    b.lathe([(.10, -.14), (.125, 0), (.10, .14), (.001, .14)], 12, (COLD + .20, 1.62 + .12, -2.86), 'wood', .01, axis=(1, 0, .12))
    # under the light a bucket and a birch broom
    b.lathe([(.115, 0), (.15, .26), (.135, .26), (.105, .03), (.001, .03)], 13, (w - .30, 0, -2.10), 'wood', .008)
    for y in (.05, .20):
        b.lathe([(.118 + y * .135, y - .015), (.123 + y * .135, y - .012), (.123 + y * .135, y + .012), (.118 + y * .135, y + .015)], 13, (w - .30, 0, -2.10), 'iron', 0)
    b.drum((w - .30, .13, -2.10), .15, .13)
    p, q = v3(w - .22, .05, -1.78), v3(w - .06, 1.42, -1.70)
    b.tube([p + (q - p) * .28, q], .014, 6, 'wood')
    for k in range(9):
        a = k * TAU / 9
        o = v3(math.cos(a), 0, math.sin(a))
        b.tube([p + (q - p) * .36 + o * .012, p + (q - p) * .16 + o * .035, p + o * .075 * r.uniform(.8, 1.2)], [.008, .010, .004], 4, 'bark')
    b.tube([p + (q - p) * .29, p + (q - p) * .32], .030, 7, 'rope')
    # wet stone, moss where the water splashes; bare stone at the foot of the white walls
    fs, pl = NAMES.index('fieldstone'), NAMES.index('plaster')
    here = lambda p: (p[:, 2] < z0 + .01) & (p[:, 0] > COLD - .02)
    b.soil(lambda p, f, t: (here(p) * (t == pl) * .95 * step(1.25, .75, p[:, 1] + .45 * SOFT(p, .5)), None), 'fieldstone')
    b.soil(lambda p, f, t: (None, here(p) * (.9 * step(.62, .0, np.abs(p[:, 1] - .95) + .5 * SOFT(p, .35)) * (p[:, 2] < front_ + .06) * (p[:, 1] > .1) * (t != NAMES.index('clay')) * (t != NAMES.index('glaze')) * (t < NAMES.index('food0')) * (t != NAMES.index('linen')) + .55 * step(.05, .4, SOFT(p, .4)) * (p[:, 1] < .05) * (p[:, 2] < -3.3))), None, 'moss')
    b.doors.append(Door((w - .02, (SLOT[2] + SLOT[3]) / 2, (SLOT[0] + SLOT[1]) / 2), (0, 0, (SLOT[1] - SLOT[0]) / 2), (0, (SLOT[3] - SLOT[2]) / 2, 0), (-1, 0, 0), 9.))
    b.doors.append(Door((w - .02, .99, zc), (0, 0, .15), (0, .09, 0), (-1, 0, 0), 6.))


def loft(b, r):
    """over the wall it is warm and dry: here the sausages hang in rows until they are hard. Further back stands what the winter needs"""
    w = b.w
    b.slab([(-w, WALL + .26), (w, WALL + .26), (w, -b.d), (-w, -b.d)], LOFT - .06, LOFT, 'warm', side='wood', bottom=True)
    b.plank((-w, LOFT - .16, WALL + .17), (w, LOFT - .16, WALL + .17), .20, .17, UP, 'wood', 4, .014, wob=.04)
    for x in np.arange(-1.75, 4.7, 1.05):
        b.plank((x, LOFT - .13, -b.d), (x, LOFT - .13, WALL - THICK), .13, .14, UP, 'wood', 2, .010, wob=.05)
    k = 0
    for z, y, half in ((WALL - .10, 4.16, 2.55), (WALL - .72, 4.22, 2.40)):
        b.tube([(-half, y, z), (0, y - .02, z), (half, y, z)], .024, 6, 'wood', wob=.06)
        for x in (-half + .14, half - .14):
            b.tube([(x, y, z), (x, 5.2, z)], .010, 4, 'rope')
        for x in np.linspace(-half + .32, half - .32, 15 if z > WALL - .2 else 9):
            k += 1
            if z > WALL - .2 and k % 5 == 0:
                b.take(basturma(80 + k), place((x, y - .075, z), r.uniform(-.3, .3), 0, 0, 1.15))
            else:
                b.take(sausages(80 + k, .36 + .03 * (k % 3), many=7, n=5), place((x, y - .045, z), r.uniform(-.35, .35), 0, 0, 1.15))
    for x, kind in ((-2.35, 0), (-1.70, 1), (3.0, 1), (3.62, 0)):
        if kind:
            b.sack((x, LOFT, WALL - .55), .27, .55, 'sack', .08, int(x * 7) % 9)
        else:
            b.barrel((x, LOFT, WALL - .55), .25, .62, 12, 'wood', open_=False)
    # the chimney of the smoking oven goes up through it
    x0, x1, z1, z0, top = -4.50, -3.22, WALL - .25, WALL - 1.25, 4.75
    f = lambda a, c, u: b.quads([[(*a, LOFT - .02), (*c, LOFT - .02), (*c, top), (*a, top)]], [[(0, 0), (u, 0), (u, -1.8), (0, -1.8)]], 'fieldstone')
    for a, c in (((x0, z1), (x1, z1)), ((x1, z1), (x1, z0))):
        n = 2
        b.quads([[(a[0], LOFT - .02, a[1]), (c[0], LOFT - .02, c[1]), (c[0], top, c[1]), (a[0], top, a[1])]], [[(0, 0), (1.2, 0), (1.2, -1.8), (0, -1.8)]], 'fieldstone')
    b.slab([(x0 - .06, z0), (x1 + .06, z0), (x1 + .06, z1 + .06), (x0 - .06, z1 + .06)], LOFT, LOFT + .10, 'slab', bev=.012)


def oven(b, r):
    """the smoking oven: a closed block of stone in the corner. Below the fire, above it a cupboard full of smoke with two doors, beside the fire the wood that feeds it"""
    w = b.w
    x0, x1, z = -w, SMOKE, FRONT
    fire, cup, logs = (-4.40, -3.66, .20, .72), (-4.42, -3.44, 1.12, 2.10), (-3.42, -2.94, .04, .80)
    hol = lambda q: (q[0] - x0, q[1] - x0, q[2], q[3])
    wall(b, (x0, 0, z), (1, 0, 0), x1 - x0, LOFT - .06, 'fieldstone', [hol(q) for q in (fire, cup, logs)], cell=.5, bulge=.012, seed=8, free=True)
    b.quads([[(x1, -.05, z), (x1, -.05, WALL - .02), (x1, LOFT - .06, WALL - .02), (x1, LOFT - .06, z)]], [[(0, 0), (.24, 0), (.24, -2.9), (0, -2.9)]], 'fieldstone')
    for k in range(7):                                             # its free corner is of cut stones
        q = .15 if k % 2 else .24
        b.box((x1 - q / 2 + .012, .205 + .41 * k, z - .08), (q / 2, .20, .10), 'slab', bev=.014, wob=.03, along=1)
    frame_of(b, fire, z, r, .15), frame_of(b, cup, z, r, .13, .03), frame_of(b, logs, z, r, .11, .02, sill=False)
    hole(b, fire, z - .02, .80, 'coal'), hole(b, cup, z - .02, .74, 'coal'), hole(b, logs, z - .02, .60, 'fieldstone', 'slab')
    b.slab([(fire[0] - .22, z), (fire[1] + .20, z), (fire[1] + .20, z + .34), (fire[0] - .22, z + .34)], -.02, .055, 'slab', bev=.014)      # the hearth stone
    c = ((fire[0] + fire[1]) / 2, fire[2], z - .30)
    b.heap(c, .31, .24, .12, 'coal', 9, 12, 4, .045)
    b.tube([c + v3(-.24, .10, .06), c + v3(.02, .15, .02), c + v3(.24, .12, -.04)], [.050, .054, .046], 7, 'bark', wob=.08)
    b.tube([c + v3(-.16, .12, -.14), c + v3(.18, .18, -.10)], [.045, .050], 7, 'bark', wob=.08)
    b.mark('embers', (c[0], c[1] + .11, c[2] + .02), 0)
    b.lamps.append(Lamp((c[0], c[1] + .30, c[2] + .10), .42, .10, 'ember'))
    b.lamps.append(Lamp((c[0], c[1] + .34, z + .14), .15, .10, 'ember'))
    b.lamps.append(Lamp((c[0], cup[2] + .16, z - .36), .34, .10, 'ember'))
    # the cupboard: a grate through which the smoke comes, two poles, sausages
    for k in range(6):
        x = cup[0] + .09 + .16 * k
        b.tube([(x, cup[2] + .03, z - .06), (x, cup[2] + .03, z - .74)], .012, 5, 'iron')
    for zz, m in ((z - .26, 5), (z - .54, 4)):
        b.tube([(cup[0], cup[3] - .14, zz), (cup[1], cup[3] - .14, zz)], .016, 6, 'wood')
        for i in range(m):
            b.take(sausages(20 + i + m, .40), place((cup[0] + .10 + (.80 / (m - 1)) * i, cup[3] - .185, zz), r.uniform(-.3, .3), 0, 0, 1.1))
    # its doors, planks on two straps, both open
    hh, wd = cup[3] - cup[2] - .01, (cup[1] - cup[0]) / 2
    for x, s, a in ((cup[0] - .01, 1, 1.72), (cup[1] + .01, -1, 1.95)):
        d = Bag(int(40 + s))
        for k in range(3):
            xx = wd * (k + .5) / 3
            d.plank((xx, .004, .02), (xx, hh, .02), wd / 3 - .006, .036, (0, 0, 1), 'dark', 1, .004, wob=.03, ends='dark')
        for y in (.16, hh - .16):
            for zz in (.042, -.002):
                d.plank((-.02, y, zz), (wd * .88, y, zz), .045, .008, (0, 0, 1), 'iron', 1, .002)
        d.tube([(wd * .82, hh * .52, .04), (wd * .82, hh * .56, .075), (wd * .82, hh * .64, .075), (wd * .82, hh * .68, .04)], .008, 5, 'iron')
        m = place((x, cup[2] + .005, z + .035), -a if s > 0 else a)
        if s < 0:
            m = m @ np.diag([-1., 1, 1, 1])
            d.p = [q[:, ::-1] for q in d.p]
            d.u, d.b = [q[:, ::-1] for q in d.u], [q[:, ::-1] for q in d.b]
        b.take(d, m)
        for y in (.16, hh - .16):
            b.tube([(x, cup[2] + y - .035, z + .04), (x, cup[2] + y + .035, z + .04)], .014, 6, 'iron')
    # split wood in its niche
    for j in range(4):
        for i in range(3):
            x, y = logs[0] + .085 + .150 * i + (.035 if j % 2 else 0), logs[2] + .078 + .142 * j
            if x < logs[1] - .05:
                b.tube([(x, y, z - .02 - r.uniform(0, .07)), (x, y, z - .5)], [.072, .070], 7, 'bark', wob=.07)
    # shovel and poker on their hooks, over the wood
    for x, long in ((-3.10, .62), (-2.96, .70)):
        b.tube([(x, 1.92, z), (x, 1.93, z + .07)], .008, 5, 'iron')
        b.tube([(x, 1.93, z + .055), (x, 1.93 - long, z + .045)], .010, 5, 'iron')
        b.tube([(x, 1.97, z + .055), (x, 1.80, z + .055)], .017, 6, 'wood')
    b.quads([[(-3.155, 1.13, z + .050), (-3.045, 1.13, z + .050), (-3.055, 1.32, z + .056), (-3.145, 1.32, z + .056)]], [[(0, 0), (.11, 0), (.10, .19), (.01, .19)]], 'iron')
    sm = NAMES.index('fieldstone'), NAMES.index('slab')            # soot over both openings
    b.soil(lambda p, f, t: (None, .9 * np.isin(t, sm) * (np.abs(p[:, 2] - z) < .09) * (p[:, 0] < x1) * np.maximum(step(.55, .10, np.abs(p[:, 0] - c[0]) + .8 * np.abs(p[:, 1] - .90) + .2 * SOFT(p, .2)), step(.62, .15, np.abs(p[:, 0] + 3.93) + .9 * np.abs(p[:, 1] - 2.36) + .2 * SOFT(p, .2)))), None, 'coal')
    b.stop(((x0 + x1) / 2, 1.45, (z - b.d) / 2), ((x1 - x0) / 2, 1.5, (z + b.d) / 2))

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
    for x, piece, t, size, rr in ((a + .26, sausages(31), .1, 1.15, .018), (a + .48, sausages(32), -.15, 1.15, .018), (a + .92, meat.shin(33), .3, 1.15, .022), (a + 1.22, meat.shin(34, .44, -1), 2.9, 1.10, .022), (a + 1.76, meat.roast(35, 5, .30), .45, 1.15, .055), (a + 2.62, meat.roast(36, 5, .30, -1), 2.70, 1.15, .055),
                                (a + 3.12, basturma(37), 3.0, 1.12, .018), (a + 3.36, basturma(38), .2, 1.12, .018), (a + 3.72, meat.roast(39, 6, .27), 2.6, .92, .055), (a + 4.18, sausages(40), .2, 1.15, .018)):
        hung(b, piece, (x, y, z), t, size, .05, rr)
    for x, rr, hh, t, l in ((a + .25, .11, .20, 'glaze', 'wood'), (c - .3, .12, .24, 'clay', 'linen'), (c - .6, .09, .18, 'glaze', 'wood')):
        b.jar((x, lo - .02, d - .24), rr, hh, t, 10, lid=l)
    b.bowl((a + 1.5, lo - .02, d - .25), .22, .10, 'wood', 13), b.heap((a + 1.5, lo + .03, d - .25), .19, .19, .07, 'flour', 4, 12, 3, .008)
    # the bench on the right with a fleece on it
    zb = 2.45
    b.plank((w - .26, .44, zb - .80), (w - .26, .44, zb + .80), .36, .06, UP, 'warm', 2, .012, -.01, .06)
    for z in (zb - .62, zb + .62):
        for s in (-1, 1):
            b.plank((w - .26 + s * .08, .43, z), (w - .26 + s * .14, 0, z + .03), .06, .05, (0, 0, 1), 'wood')
    b.stop((w - .24, .24, zb), (.20, .235, .80))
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
    yh, zh = 1.92, 2.62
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
    b.barrel((-w + .36, 0, 1.80), .29, .78, 13, 'wood', full='flour', heap=.05, hoops=(.14, .32, .70, .88)), b.drum((-w + .36, .39, 1.80), .32, .39)
    b.barrel((-w + .33, 0, 2.46), .25, .60, 12, 'wood', open_=False, hoops=(.14, .32, .70, .88)), b.drum((-w + .33, .30, 2.46), .28, .30)
    b.basket((-w + .33, .58, 2.46), .20, .20, 11, flare=1.12)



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

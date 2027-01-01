"""The butcher: a high hall under a hull of boards. Whoever comes in sees all of it at once: the counter with everything for sale in one row, behind it the wall where the day's meat
hangs and the block, at its left end the smoking oven, closed all round, with sausages behind its open doors, over the wall the loft where they dry afterwards, and at the right a
wide arch into the cold room: a real room of 7.2 by 2.8 m, where quarters of beef hang over running water. What hangs swings when somebody walks into it (swing)."""
import json
import math
import os

import numpy as np

import camp
import foods
from household import cloth, crocks, furniture, lights, meat, metal

from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3
from light import Door, Lamp
from parts import braid, bundle, lantern, leaf, seesaw, stones, string_of, tag, wall
from room import HOUSES, Room, feet
from tiles import NAMES

HOUSES['butcher'] = dict(weak=44000, jars=.013, weak_swung=8000, inside=(9.6, 8.6), high=3.0, ridge=5.2, door=(-4.2, -1.7, 0, 2.6), hatch=(-.5, 4.1, .95, 2.4), keeper=(.35, .26, 0))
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
    rounder(b)
    b.stocked = True                                           # every piece on the counter can be bought and is gone then: stock.py
    b.near = True                                             # one looks at them from half a metre
    b.swung = Bag(5)                                          # what hangs on hooks is a piece of its own: it swings (game/village/butcher)
    b.hooks = []                                              # where each of them hangs, and how long it is
    b.steel = []                                               # where blades hang: from, to. There the iron is ground bright
    b.dim = lambda p, t: (1 - .30 * ((t == NAMES.index('dark')) & (p[:, 1] < .9) & (p[:, 2] < Z1 + .05) & (p[:, 2] > Z1 - .12))) * (1 - .30 * ((t == NAMES.index('leaf')) & (p[:, 1] > .9) & (p[:, 1] < 1.1))) * (1 + .15 * ((t == NAMES.index('iron')) & np.any([np.all((p > lo) & (p < hi), 1) for lo, hi in b.steel], 0)))      # ox blood is a deep red
    w, d, h, crown = b.w, b.d, b.h['high'], b.h['ridge']
    r = np.random.default_rng(6)
    hull = lambda x: h + (crown - h) * np.clip(1 - (np.abs(x) / w) ** 2, 0, 1) ** .6
    shell(b, hull)
    corbels(b)
    floor(b)
    counter(b, r)
    cold(b, r)
    oven(b, r)
    behind(b, r)
    loft(b, r)
    front(b, r)
    s = Own(3)                                                # the last one does not hang: the tail of the mouse, it slips into the wall
    s.tube([(.02, .016, 0), (-.03, .010, .006), (-.075, .007, .030), (-.105, .007, .018), (-.135, .008, -.012)], [.0075, .0068, .0055, .004, .0022], 5, 'leather')
    swing(b, s, (w - .035, 0, .775))
    for x, y, z, s, p in ((.35, 2.35, ZC, 1.3, .32), (-2.6, 2.40, ZC, 1.3, .28), (2.3, 2.75, 2.5, 1.3, .32), (-3.0, 2.80, 2.7, 1.2, .19), (-1.2, 2.14, -2.75, 1.15, .75), (2.9, 2.14, -2.65, 1.15, .55)):
        up = hull(x) - .02 if z > WALL or y > LOFT else LOFT - .06
        lights.hang(b, (x, up, z), 'horn', s, int(x * 10) % 17, p, max(.03, up - y - .20 * s), by='cord')
    lights.oil(b, (.75, LOFT, WALL - .30), .6, 1.5, .30)           # up in the loft only a saucer of oil
    return b


def rounder(b):
    """what is turned, woven or drawn gets enough corners to look round from half a metre"""
    lathe, heap, tube, basket = b.lathe, b.heap, b.tube, b.basket
    b.basket = lambda at, r, h, n=12, *a, **k: basket(at, r, h, max(n, 20), *a, **k)
    b.lathe = lambda prof, n, *a, **k: lathe(prof, max(n, 20 if max(q[0] for q in prof) > .085 else 14 if max(q[0] for q in prof) > .03 else 10), *a, **k)
    b.heap = lambda at, rx, rz, high, tile, seed=0, n=12, rings=4, *a, **k: heap(at, rx, rz, high, tile, seed, max(n, 20), max(rings, 5), *a, **k)
    b.tube = lambda path, rad, n=5, *a, **k: tube(path, rad, max(n, 12 if np.max(rad) > .03 else 8 if np.max(rad) > .011 else 6), *a, **k)
    return b


def Own(seed):
    """a Bag for one thing made apart, as round as the room's"""
    return rounder(Bag(seed))


def shell(b, hull):
    """walls whitened with lime over field stone, and over it a hull of boards on bent ribs, like a boat upside down"""
    w, d, h = b.w, b.d, b.h['high']
    stone = 'plaster'
    side = lambda q: (q[2], q[3])
    wall(b, (-w, 0, d), (0, 0, -1), 2 * d, h, stone, bulge=.03, seed=3, holes=[(d - WET[1], d - WET[0], .84, 1.14)], cell=.4)
    wall(b, (w, 0, -d), (0, 0, 1), 2 * d, h, stone, bulge=.03, seed=2, holes=[(d + WET[0], d + WET[1], .78, 1.08), (d + SLOT[0], d + SLOT[1], SLOT[2], SLOT[3])], cell=.4)
    for z, dx, hol, s in ((-d, 1, [], 1), (d, -1, b.holes(), 4)):
        wall(b, (-w * dx, 0, z), (dx, 0, 0), 2 * w, h, stone, hol, bulge=.03, seed=s, cell=.4)
        xs = np.sin(np.linspace(-1, 1, 17) * np.pi / 2) * w      # the same corners as the hull has, else the sky looks in
        for x0, x1 in zip(xs, xs[1:]):
            q = [(x0, h, z), (x1, h, z), (x1, hull(x1 * .985) + .10, z), (x0, hull(x0 * .985) + .10, z)]
            b.quads([q], [[(p[0] * dx + w + s * .37, -p[1]) for p in q]], stone, flip=dx < 0)
    bare = lambda p: step(-.02, .22, SOFT(p, 1.3) + .5 * SOFT(p, .33) - .12)              # where the lime has come off
    b.soil(lambda p, f, t: (np.maximum(.95 * bare(p), .95 * step(1.20, .30, p[:, 1] + .60 * SOFT(p, .7))), None), 'fieldstone')
    plinth(b)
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


def plinth(b):
    """the walls stand on big stones that look out a little"""
    r = np.random.default_rng(17)
    w, d = b.w, b.d
    a, c = b.h['door'][:2]
    runs = [((-w, d), (0, -1), d - Z1 - .06), ((w, .86), (0, 1), d - .86), ((c + .16, d), (1, 0), w - c - .16), ((-w, d), (1, 0), a + w - .16)]
    for (x, z), (dx, dz), long in runs:
        nx, nz = (-np.sign(x), 0) if dx == 0 else (0, -1)
        q = 0
        while q < long - .02:
            l = min(r.uniform(.34, .72), long - q)
            l = long - q if long - q - l < .2 else l
            hh, out = r.uniform(.20, .36), r.uniform(.045, .085)
            m = np.array([x + dx * (q + l / 2) + nx * (out - .06), hh / 2 - .02, z + dz * (q + l / 2) + nz * (out - .06)])
            b.box(m, (l / 2 - .006, hh / 2 + .02, .06), 'slab', 0 if dz == 0 else math.pi / 2, bev=.022, wob=.05)
            q += l


def under(b, top):
    """the butcher's side of the counter: open, with a shelf, and on it what one wants at hand"""
    w = b.w
    back, r = Z1 - .10, np.random.default_rng(23)
    x = -w
    while x < X1 - .08:                                        # boards at its back
        q = min(r.uniform(.24, .36), X1 - .07 - x)
        b.plank((x + q / 2, .03, back), (x + q / 2, .87, back), q - .006, .022, (0, 0, -1), 'warm', 1, .003, wob=.03)
        x += q
    for y in (.09, .47):
        b.plank((-w, y, Z0 + .23), (X1 - .07, y, Z0 + .23), .44, .036, UP, 'warm', 6, .006, wob=.03)
    for x in (-3.60, -2.42, -1.24, -.06, 1.12, 2.24, X1 - .11):
        b.plank((x, 0, Z0 + .06), (x, .875, Z0 + .06), .085, .085, (0, 0, -1), 'wood', 1, .010, wob=.05)
        b.plank((x, .30, Z0 + .10), (x, .30, back - .01), .50, .03, (1, 0, 0), 'wood', 1, .004)
    b.plank((-w, .845, Z0 + .03), (X1, .845, Z0 + .03), .08, .06, (0, 0, -1), 'wood', 5, .010, wob=.05)
    along = lambda q, y, z: (q, y, z)
    zz = Z0 + .27
    pots(b, .488, ((-2.12, 'crock', .12, .25), (-1.60, 'tub', .13, .20), (.90, 'linen', .10, .24), (2.02, 'tub', .14, .22)), along, zz)
    aside(b, lambda b: pots(b, .108, ((-2.10, 'tub', .16, .27), (-1.60, 'wood', .13, .30), (.34, 'crock', .14, .29)), along, zz))
    crocks.bowls(b, (-.88, .488, zz), .135, .085, 3, 3, 'wood'), crocks.bowls(b, (-.46, .488, zz - .02), .10, .07, 2, 5)
    cloth.pile(b, (.32, .488, zz), .32, .24, ('undyed', 'linen'), .02, 7)      # to wrap the meat in
    b.lathe([(.045, 0), (.058, .02), (.062, .05), (.058, .08), (.045, .10), (.012, .10), (.001, .09)], 14, (.62, .488, zz), 'rope', .01)      # twine
    crocks.basket(b, (1.52, .488, zz), .17, .16), crocks.mound(b, (1.52, .60, zz), .15, .05, 'straw', seed=5, rough=.015)
    aside(b, lambda b: crocks.basket(b, (-.78, .108, zz), .19, .22)), crocks.mound(b, (-.78, .27, zz), .165, .05, 'straw', seed=6, rough=.015)
    aside(b, lambda b: (crocks.basket(b, (1.66, .108, zz), .19, .20), crocks.basket(b, (1.66, .17, zz), .19, .20, turn=.4)))
    b.box((2.62, .20, zz), (.16, .09, .13), 'wood', .05, bev=.008)
    b.box((2.62, .298, zz), (.17, .010, .14), 'warm', .05, bev=.004)


def corbels(b):
    for z in (.2, 1.95, 3.75):
        for s in (-1, 1):
            b.slab([(s * b.w, z - .12), (s * (b.w - .17), z - .10), (s * (b.w - .17), z + .10), (s * b.w, z + .12)], b.h['high'] - .22, b.h['high'] - .02, 'slab', bev=.014, bottom=True)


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
    b.quads([[(-w, 0, Z1 - .06), (X1 - .05, 0, Z1 - .06), (X1 - .05, .9, Z1 - .06), (-w, .9, Z1 - .06)], [(X1 - .06, 0, Z1), (X1 - .06, 0, Z0), (X1 - .06, .9, Z0), (X1 - .06, .9, Z1)]], [[(0, 0), (4, 0), (4, .9), (0, .9)]] * 2, 'coal')
    under(b, top)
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
    # everything for sale, in one row: each piece of it is one that can be bought, and then it is gone (stock.py). Under it a board or a dish that looks right when it is empty
    def sell(kind, x, many, half, up=.05, t=0., lies=None, round_=False, rows=None, out=.06):
        b.pile(kind, (x, top + up, ZC), half, many, t, lies=lies, round_=round_, out=out, rows=rows)
        b.mark('price_' + kind, (x, .80, Z1 + .035), 0)
    board(b, r, -4.47, top, (.235, .225), .05, 'dark')
    sell('sausage', -4.47, 6, (.098, .095), .045, .05, rows=(2, 2))
    board(b, r, -3.93, top, (.25, .225), -.03, 'warm', ferns=12)
    sell('lamb', -3.93, 8, (.140, .085), .05, -.03, rows=(3, 2))
    board(b, r, -3.38, top, (.245, .23), .04, 'grey', ferns=7)
    sell('lamb_shank', -3.38, 7, (.150, 0), .05, .04, rows=(4, 1))
    board(b, r, -2.85, top, (.235, .225), -.05, 'warm', ferns=11)
    sell('chicken', -2.85, 6, (.115, .088), .04, -.05, rows=(3, 2), out=.10)
    dish(b, (-2.33, top, ZC), .205, 'brown', 3)
    sell('chicken_fillet', -2.33, 6, (.105, 0), .02, .08, rows=(3, 1))
    # today's cut: a round block under its own lamp
    b.lathe([(.215, 0), (.232, .02), (.228, .064), (.21, .076), (.001, .074)], 16, (-1.75, top, ZC), 'warm', .02, squash=(1.40, 1.))
    b.mark('ware_cut', (-1.75, top + .075, ZC), 0), b.mark('price_cut', (-1.75, .80, Z1 + .035), 0)
    crocks.bowl(b, (-1.20, top, ZC), .165, .11, look='green', seed=2, t=.012)
    sell('tail_fat', -1.20, 6, (.055, .055), .06, lies='x', round_=True)
    dish(b, (-.74, top, ZC), .215, 'milk', 4)
    sell('liver', -.74, 4, (.080, 0), .02, -.10, rows=(2, 1), out=.10)
    board(b, r, 1.95, top, (.235, .23), .04, 'warm', ferns=9)
    sell('meat', 1.95, 8, (.148, .095), .05, .04, rows=(3, 2))
    board(b, r, 2.47, top, (.235, .23), -.04, 'dark')
    sell('beef_shank', 2.47, 8, (.145, .080), .05, -.04, rows=(3, 2))
    # bones for soup in a flat basket
    crocks.basket(b, (2.98, top, ZC), .245, .12, 1.10)
    crocks.mound(b, (2.98, top + .035, ZC), .215, .015, 'straw', seed=1, rough=.012)
    sell('bone', 2.98, 9, (.08, .08), .06, round_=True, out=.13)


def board(b, r, x, top, half, t, tile, ferns=0, z=ZC):
    """a board with a low rim all round, so that nothing rolls off, and ferns on it under what is pale or red"""
    s = Own(int(x * -100) % 997)
    s.plank((-half[0], .014, 0), (half[0], .014, 0), half[1] * 2, .028, UP, tile, 1, .006, wob=.05)
    for k in (-1, 1):
        s.plank((-half[0], .036, k * (half[1] - .009)), (half[0], .036, k * (half[1] - .009)), .030, .018, (0, 0, 1), 'wood', wob=.1)
        s.plank((k * (half[0] - .009), .035, -half[1] + .019), (k * (half[0] - .009), .035, half[1] - .019), .026, .018, (1, 0, 0), 'wood', wob=.1)
    for k in range(ferns):
        a = r.uniform(0, TAU)
        d = v3(math.cos(a), .02, math.sin(a))
        leaf(s, v3(r.uniform(-1, 1) * (half[0] - .085), .030, r.uniform(-1, 1) * (half[1] - .105)) - d * .085, d, UP, .17, .06, 'leaf', .12)
    b.take(s, place((x, top, z), t))


def dish(b, at, r, look, seed):
    """a wide platter of glazed clay with a flat floor, longer than it is deep"""
    clay, pour = crocks._look(look, seed)
    p = [(r * .80, 0), (r * .84, .004), (r * .93, .020), (r, .036), (r * 1.005, .041), (r * .985, .043), (r * .95, .036), (r * .88, .019), (r * .82, .0125), (r * .5, .0115), (.001, .0115)]
    crocks.turned(b, p, at, clay, scale=4., squash=(1.12, .98), glaze=pour and (pour, .0075, .0015), wob=.003)


def hung(b, piece, at, turn=0., size=1., hook=.10, r=.03, lean=0.):
    """something on an iron hook from a rail at `at`. The hook goes through it from behind, 4 cm under its top, and its point looks out in front. r: how thick it is there"""
    s = Own(int(b.r.integers(1e6)))
    r = r * size
    y = -.055 - hook
    s.tube(s.bend([(0, -.012, .017), (0, .013, .016), (0, .013, -.014), (0, -.05, -.020), (0, y, -r - .010), (0, y - .045, -r * .7), (0, y - .058, 0), (0, y - .040, r * .8), (0, y - .004, r + .014), (0, y + .022, r + .020)], 2), .0068, 5, 'iron')
    s.take(piece, place((0, y, 0), 0., lean, 0., size))
    swing(b, s, at, turn)


def swing(b, s, at, turn=0.):
    b.hooks.append([*[round(float(v), 3) for v in at], round(float(-min(p[..., 1].min() for p in s.p)), 3)])
    for q in s.b:
        q[..., 1] = len(b.hooks) / 255.
    b.swung.take(s, place(at, turn))


def nth(b):
    """a new seed for every thing: never the same shape twice"""
    b.many = getattr(b, 'many', 0) + 1
    return b.many


def aside(b, make):
    """things nobody comes close to (the loft, the lowest shelf): they may be thinned like walls"""
    s = rounder(Room('butcher', 12))
    s.many = getattr(b, 'many', 0)
    make(s)
    b.many = s.many
    for k in range(len(s.s)):
        new = {g: b.group() for g in np.unique(s.s[k]) if g}
        s.s[k] = np.array([new.get(g, 0) for g in s.s[k]])
    b.take(s)


def crock(b, at, r, h, turn=0.):
    """a pot with a cloth tied over it"""
    k = nth(b)
    crocks.crock(b, at, r, h, top='cloth', look=('pale', 'white', 'milk', 'honey')[k % 4], seed=k)


def tub(b, at, r, h, turn=0., full=None):
    """a small tub of staves with two hoops and a lid with a grip"""
    at = np.asarray(at, float)
    b.lathe([(r * .88, 0), (r, h), (r - .014, h), (r - .02, h - .02), (.001, h - .02)], 14, at, 'wood', .006, turn)
    for k in (.16, .78):
        q = r * (.88 + .12 * k) + .004
        b.lathe([(q - .005, h * k - .013), (q, h * k - .011), (q + .001, h * k + .011), (q - .005, h * k + .013)], 14, at, 'iron', 0, turn)
    if full:
        b.heap(at + UP * (h - .025), r - .02, r - .02, .03, full, int(turn * 10) + 3, 12, 3, .008)
    else:
        b.lathe([(r - .016, h - .012), (r - .018, h + .004), (.001, h + .005)], 14, at, 'warm', .004, turn)
        b.box(at + UP * (h + .014), (r * .55, .011, .018), 'wood', turn, bev=.004)


def pots(b, y, row, along, cross):
    """a row of things on a shelf. row: (place along it, kind, radius, height)"""
    for k, (q, kind, r, h) in enumerate(row):
        at = along(q, y, cross)
        if kind == 'crock':
            crock(b, at, r, h, k)
        elif kind == 'tub':
            tub(b, at, r, h, k * .7)
        else:
            crocks.jug(b, at, r, h, 'cork' if kind == 'wood' else 'cloth', look=('red', 'milk', 'brown', 'leek')[k % 4], seed=nth(b))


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


def saw(b, at, long=.52):
    """a bone saw: a bow of iron, a thin blade stretched in it with bright teeth, a grip of wood with two pins"""
    x, y, z = at
    q = Own(77)
    h = long / 2
    q.tube(q.bend([(-h, -.158, 0), (-h, -.04, 0), (-h * .84, -.004, 0), (0, .002, 0), (h * .84, -.004, 0), (h, -.04, 0), (h, -.172, 0)], 2), .0078, 9, 'iron')
    n = int(long / .017)
    xs = np.linspace(-h - .012, h + .012, 2 * n + 1)
    o = 0 * xs
    tip = -.178 + np.where(np.arange(len(xs)) % 2, .009, 0)
    for s in (1, -1):
        P = np.stack([np.stack([xs, v, o + s * w], -1) for v, w in ((tip, .0004), (o - .156, .0014), (o - .122, .0018))])
        U = np.stack([np.stack([xs, v], -1) for v in (tip, o - .156, o - .122)]) + .3
        a, c = q.group(), q.group()
        q.round([a, c])
        q.grid(P[:2], U[:2], 'slab', a, flip=s < 0), q.grid(P[1:], U[1:], 'iron', c, flip=s < 0)
    q.grid(np.stack([np.stack([xs, o - .122, o + .0018], -1), np.stack([xs, o - .122, o - .0018], -1)]), np.stack([np.stack([xs, o], -1), np.stack([xs, o + .004], -1)]), 'iron')
    for v in (-h, h):                                              # a pin with a wing nut's flat head holds each end
        q.lathe([(.011, 0), (.011, .006), (.007, .010), (.001, .011)], 10, (v, -.143, .004), 'iron', axis=(0, 0, 1))
    metal.haft(q2 := Own(78), 0, .135, .0170, .0135, 4, 'warm', pins=2, ferrule=False)
    q.take(q2, np.array([[1, 0, 0, h + .032], [0, 1, 0, -.172], [0, 0, 1, 0], [0, 0, 0, 1.]]) @ place((0, 0, 0), 0, 0, .10))
    for v in (-.035, -.160):
        q.box((h + .018, v, 0), (.020, .008, .006), 'iron', bev=.002)
    b.take(q, place((x, y, z)))


def behind(b, r):
    """the wall behind the butcher, from top to bottom: today's meat on a rail, sorted by kind; the tools on a board; the table where sausages are being made just now. Before it the block"""
    z = WALL
    zr, yr = z + .32, 2.30
    x0, x1 = -2.58, 1.12
    meat.rail(b, x0, x1, yr, z, .32, posts=(-2.50, -1.24, 1.06))
    for x, piece, t, size, rr in ((-2.36, meat.shin.alone(1), .5, 1.22, .022), (-2.08, meat.shin.alone(2, .44, -1), -.4, 1.18, .022), (-1.60, meat.roast.alone(3, 5, .30), .95, 1.22, .055), (-.86, meat.roast.alone(4, 5, .30, -1), -1.0, 1.22, .055),
                                  (-.34, meat.roast.alone(5, 6, .27), .8, .92, .055), (.04, meat.roast.alone(6, 6, .27), -.70, .92, .055)):
        hung(b, piece, (x, yr, zr), t, size, .09, rr)
    for x, piece, t in ((.36, meat.dried.alone(3), .15), (.58, meat.dried.alone(4, cut=True), -.2), (.80, meat.links.alone(7, 6), .15), (1.00, meat.links.alone(8, 5), -.1)):
        hung(b, piece, (x, yr, zr), t, 1.12, .05, .018)
    # the board with the tools
    b.plank((-2.50, 1.44, z + .025), (1.10, 1.44, z + .025), .12, .045, (0, 0, 1), 'warm', 4, .008, wob=.05)
    for x in (-2.35, -.95, .95):
        b.lathe([(.013, 0), (.013, .010), (.001, .014)], 6, (x, 1.44, z + .046), 'iron', axis=(0, 0, 1))
    b.steel.append((v3(-2.5, .9, z), v3(-1.24, 1.335, z + .12))), b.steel.append((v3(-1.1, .9, z), v3(-.45, 1.30, z + .12)))
    saw(b, (-2.10, 1.40, z + .075)), b.tube([(-2.10, 1.47, z + .04), (-2.10, 1.415, z + .10)], .008, 5, 'wood')
    for k, (x, kind, z_) in enumerate(((-1.62, 'slicer', 1.3), (-1.49, 'kitchen', 1.35), (-1.37, 'bread', 1.05), (-1.26, 'boning', 1.3), (-1.17, 'paring', 1.2))):
        b.tube([(x, 1.455, z + .040), (x, 1.448, z + .072), (x, 1.462, z + .078)], .0035, 7, 'iron')
        metal.knife(b, metal.hang((x, 1.452, z + .055), (0, 0, 1), .02 * (-1) ** k), kind, 11 + k, z_)
    s = Own(5)                                                     # two cleavers: the shape is made for the right wall, so it is turned
    cleaver(s, (-.07, 0, 0), .20), cleaver(s, (-.07, -.02, .36), .25)
    b.take(s, place((-.86, 1.24, z + .005), -math.pi / 2))
    for x, make in ((-.20, metal.ladle), (-.05, metal.skimmer)):
        b.tube([(x, 1.455, z + .040), (x, 1.448, z + .072), (x, 1.462, z + .078)], .0035, 7, 'iron')
        make(b, metal.hang((x, 1.452, z + .055), (0, 0, 1), .03), .055, .34, 7, 'iron' if make is metal.skimmer else 'copper')
    metal.saw(b, metal.hang((.13, 1.452, z + .055), (0, 0, 1), -.02), .40, 4)
    s = Own(8)
    crocks.braid(s, (0, -.02, 0), .42, 'garlic', 3)
    swing(b, s, (.36, 1.44, z + .09))
    # the table: a bowl of minced beef, red pepper, garlic, a horn to fill the skins with, and what is finished in a coil
    ty = .90
    b.plank((-.66, ty - .03, z + .235), (1.18, ty - .03, z + .235), .44, .06, UP, 'warm', 3, .010, wob=.03)
    for x in (-.54, 1.06):
        for q in (.07, .40):
            b.plank((x, 0, z + q), (x, ty - .06, z + q), .075, .075, (1, 0, 0), 'wood', 1, .008)
        b.plank((x, .20, z + .05), (x, .20, z + .42), .09, .035, UP, 'wood')
    b.plank((-.60, .235, z + .235), (1.12, .235, z + .235), .38, .035, UP, 'wood', 3, .006, wob=.05)
    b.stop((.26, .45, z + .22), (.93, .45, .23))
    crocks.bowl(b, (-.36, ty, z + .24), .20, .11, seed=4, t=.012), b.heap((-.36, ty + .055, z + .24), .160, .160, .01, 'food0', 4, 16, 6, .002)
    _on_page(b, meat.MINCE), meat.mince(b, (-.36, ty + .055, z + .24), 1.10, 4)
    crocks.bowl(b, (.02, ty, z + .15), .095, .06, 'amber', .025, 'milk', 6), crocks.bowl(b, (.02, ty, z + .37), .075, .05, 'flour', .02, 'green', 7)
    b.lathe([(.013, 0), (.016, .06), (.045, .13), (.060, .15), (.055, .15), (.040, .13), (.001, .10)], 11, (.21, ty + .035, z + .14), 'sack', axis=unit((.95, .10, .3)))
    meat.coil(b, (.62, ty, z + .235), 1.0, 9, 1.2, dark=True)
    crock(b, (.98, ty, z + .15), .075, .17), crocks.jug(b, (.99, ty, z + .35), .055, .13, seed=12)
    aside(b, lambda b: pots(b, .253, ((-.36, 'crock', .13, .31), (-.06, 'tub', .125, .22), (.88, 'linen', .13, .32)), lambda q, y, z: (q, y, z), z + .23))
    aside(b, lambda b: crocks.basket(b, (.42, .253, z + .24), .19, .19)), crocks.mound(b, (.42, .40, z + .24), .165, .05, 'straw', seed=9, rough=.015)
    # the block, worn hollow, with a band of iron, chips and sawdust round it
    bx, bz = -1.42, -.66
    meat.block(b, (bx, 0, bz), 1., 17, .4)
    meat.chop(b, (bx + .22, .834, bz - .20), 1.2, 3, .9), meat.chop(b, (bx + .30, .834, bz - .06), 1.2, 4, 1.4), meat.marrow(b, (bx - .30, .832, bz + .08), 1., 5)
    b.drum((bx, .42, bz), .41, .42)
    b.mark('work', (bx + .10, .842, bz + .05), 0)
    b.mark('tool', (bx - .20, .845, bz - .10), 0)
    b.soil(lambda p, f, t: (None, .8 * step(1.05, .35, np.hypot(p[:, 0] - bx - .2, (p[:, 2] - bz) * 1.2) + .3 * SOFT(p, .25)) * (p[:, 1] < .03) * (f[:, 1] > .7)), None, 'straw')
    # beside the arch a leather apron, and the birch broom under it
    ax, y = 4.60, 1.86
    cloth.wooden_peg(b, (ax - .10, y, z), .10)
    aside(b, lambda b: cloth.apron(b, (ax - .10, y, z + .06), 'brown', 0., 5, .95, 'leather'))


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
    q = (ARCH[0] - .012, ARCH[1] + .012, ARCH[2], ARCH[3] + .012)
    arch_wall(b, SMOKE, w, z1, q, -.05, top, 'plaster', 1, 5)
    arch_wall(b, COLD, w, z0, q, -.05, top, 'plaster', -1, 6)
    # the arch is of cut stones, they stand out a little
    m = 15
    an = np.linspace(math.pi, 0, m + 1)
    c0 = (ARCH[0] + ARCH[1]) / 2
    e = np.stack([c0 + np.cos(an) * (ARCH[1] - ARCH[0]) / 2, ARCH[2] + np.sin(an) * (ARCH[3] - ARCH[2])], 1)
    o = np.stack([c0 + np.cos(an) * ((ARCH[1] - ARCH[0]) / 2 + .24), ARCH[2] + np.sin(an) * (ARCH[3] - ARCH[2] + .24)], 1)

    def voussoir(a0, a1, o1, o0):
        s0, s1 = z0 - .03, z1 + .035 + r.uniform(-.008, .012)
        q = np.array([a0, a1, o1, o0])
        q = q + (q.mean(0) - q) * .012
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
    aside(b, lambda b: pots(b, bed, ((-2.12, 'crock', .115, .44), (-1.82, 'wood', .125, .46), (-1.50, 'crock', .12, .40), (-1.18, 'tub', .125, .42)), lambda q, y, z: (q, y, z), zc))      # they stand in the water up to their necks
    # the rail over the water, irons down from the beams, six quarters, fore and hind by turns
    y, z = RAIL
    b.tube([(-.95, y, z), (1.0, y, z), (2.9, y, z), (w - .10, y, z)], .024, 6, 'iron')
    for x in (-.75, 1.10, 2.36, 4.40):
        b.tube([(x, y + .01, z), (x, y + .20, z), (x, top + .02, z)], .013, 5, 'iron')
        b.box((x, top - .010, z), (.05, .012, .05), 'iron')
    for x, piece, t, rr, h in ((-.42, meat.hind.alone(11), .30, .030, .03), (.16, meat.fore.alone(12), 2.80, .055, .05), (.80, meat.hind.alone(13, 1.16, -1), -.35, .030, .03), (1.38, meat.hind.alone(17, 1.20), 3.4, .030, .03), (2.00, meat.fore.alone(14, 1.04, -1), .30, .055, .05), (2.70, meat.hind.alone(15, 1.18), 3.40, .030, .03), (3.30, meat.fore.alone(16, 1.0), -.25, .055, .05), (3.90, meat.hind.alone(18, 1.14, -1), .25, .030, .03)):
        hung(b, piece, (x, y, z), t, 1., h, rr)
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
    for x, t, k in ((-.62, .25, 21), (-.24, -.35, 22)):
        b.take(meat.fore.alone(k, .84), place((x + .13 * (-1 if k == 21 else 1), 1.006, tz + .01), (1 if k == 21 else -1) * math.pi / 2 + t * .3, -math.pi / 2, 0, .33))
    crocks.bowl(b, (.30, .90, tz + .05), .14, .09, 'flour', .04, seed=8)
    b.plank((.33, 1.01, tz + .02), (.44, 1.10, tz - .10), .05, .012, UP, 'warm')                        # a scoop in it
    crock(b, (.62, .90, tz + .10), .085, .20), crocks.jug(b, (.76, .90, tz - .08), .065, .16, 'cloth', seed=15)
    crocks.sack(b, (-.05, 0, tz + .02), .20, .46, 'flour', 3), aside(b, lambda b: crocks.jug(b, (.42, 0, tz + .02), .19, .50, 'cloth', look='pale', seed=31))
    b.plank((ta + .05, 1.66, z0 - .13), (tb - .05, 1.66, z0 - .13), .24, .045, UP, 'warm', 3, .008, wob=.05)
    for x in (ta + .25, tb - .25):
        b.plank((x, 1.63, z0 - .02), (x, 1.63, z0 - .22), .05, .05, UP, 'wood'), b.plank((x, 1.40, z0 - .015), (x, 1.61, z0 - .19), .045, .04, (0, 0, -1), 'wood')
    pots(b, 1.683, ((-.80, 'crock', .11, .24), (-.50, 'linen', .10, .26), (-.14, 'tub', .11, .19), (.38, 'crock', .10, .22), (.68, 'wood', .10, .25)), lambda q, y, z: (q, y, z), z0 - .13)
    # two barrels of beef in brine in the corner, a stone holds each lid down
    for x, z, rr, hh in ((COLD + .36, z0 - .36, .29, .74), (COLD + .98, z0 - .32, .25, .62)):
        metal.barrel(b, (x, 0, z), rr, hh, 5 + int(rr * 100)), b.drum((x, hh / 2, z), rr * 1.1, hh / 2)
        b.lathe([(.10, hh - .02), (.125, hh + .03), (.10, hh + .09), (.001, hh + .105)], 14, (x + .02, 0, z - .01), 'flag', .10)
    # stone shelves at the left end: tubs of fat under cloth, small casks
    for y, hh in ((.42, .05), (1.02, .05), (1.62, .05)):
        b.slab([(COLD - .01, -3.42), (COLD + .36, -3.42), (COLD + .36, -2.36), (COLD - .01, -2.36)], y - hh, y, 'slab', bev=.012, bottom=True)
    for z in (-3.36, -2.42):
        b.box((COLD + .16, .82, z), (.15, .82, .045), 'slab', bev=.010, along=1)
    b.stop((COLD + .18, .83, -2.89), (.19, .83, .53))
    for y, row in ((.42, ((-3.12, 'tub', .15, .30), (-2.66, 'crock', .13, .34))), (1.02, ((-3.14, 'crock', .115, .28), (-2.64, 'tub', .13, .22))), (1.62, ((-3.14, 'linen', .11, .29), (-2.58, 'crock', .10, .25)))):
        pots(b, y, row, lambda q, y, x: (x, y, q), COLD + .19)
    metal.keg(b, (COLD + .20, 1.62, -2.86), .10, .28, 2, .1)
    # under the light a bucket and a birch broom
    cloth.bucket(b, (w - .30, 0, -2.10), .15, .27, turn=.6, seed=2)
    b.drum((w - .30, .13, -2.10), .15, .13)
    cloth.broom(b, (w - .27, 0, -1.72), -math.pi / 2, 3)
    # wet stone, moss where the water splashes; bare stone at the foot of the white walls
    fs, pl = NAMES.index('fieldstone'), NAMES.index('plaster')
    here = lambda p: (p[:, 2] < z0 + .01) & (p[:, 0] > COLD - .02)
    b.soil(lambda p, f, t: (here(p) * (t == pl) * .95 * step(1.25, .75, p[:, 1] + .45 * SOFT(p, .5)), None), 'fieldstone')
    b.soil(lambda p, f, t: (None, here(p) * (.62 * step(.40, .0, np.abs(p[:, 1] - .93) + .45 * SOFT(p, .30) + .12) * (p[:, 2] < front_ + .06) * (p[:, 1] > .1) * (t != NAMES.index('clay')) * (t != NAMES.index('glaze')) * (t < NAMES.index('food0')) * (t != NAMES.index('linen')) + .55 * step(.05, .4, SOFT(p, .4)) * (p[:, 1] < .05) * (p[:, 2] < -3.3))), None, 'moss')
    for za, zb, ya, yb in ((SLOT[0] - .20, SLOT[1] + .20, SLOT[3], SLOT[3] + .20), (SLOT[0] - .18, SLOT[1] + .18, SLOT[2] - .15, SLOT[2]), (SLOT[0] - .17, SLOT[0], SLOT[2], SLOT[2] + .36), (SLOT[0] - .11, SLOT[0], SLOT[2] + .36, SLOT[3]), (SLOT[1], SLOT[1] + .11, SLOT[2], SLOT[2] + .33), (SLOT[1], SLOT[1] + .18, SLOT[2] + .33, SLOT[3])):
        b.box((w - .01, (ya + yb) / 2, (za + zb) / 2), (.05 + .02 * (yb == SLOT[2]), (yb - ya) / 2 - .003, (zb - za) / 2 - .003), 'slab', bev=.012, wob=.04, along=2 if zb - za > .5 else 1)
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
                b.take(meat.dried.alone(80 + k), place((x, y - .075, z), r.uniform(-.3, .3), 0, 0, 1.15))
            else:
                b.take(meat.horseshoe.alone(80 + k, .36 + .03 * (k % 3), near=False), place((x, y - .052, z), r.uniform(-.35, .35), 0, 0, 1.15))
    for x, kind in ((-2.35, 0), (-1.70, 1), (3.0, 1), (3.62, 0)):
        if kind:
            aside(b, lambda b: crocks.shut_sack(b, (x, LOFT, WALL - .55), .27, .60, int(x * 7) % 9))
        else:
            b.barrel((x, LOFT, WALL - .55), .25, .62, 14, 'wood', open_=False)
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
    b.lamps.append(Lamp((c[0], c[1] + .30, c[2] + .02), .26, .10, 'ember'))
    b.lamps.append(Lamp((c[0], c[1] + .34, z + .14), .010, .10, 'ember'))
    b.lamps.append(Lamp((c[0], cup[2] + .16, z - .36), .34, .10, 'ember'))
    # the cupboard: a grate through which the smoke comes, two poles, sausages
    for k in range(6):
        x = cup[0] + .09 + .16 * k
        b.tube([(x, cup[2] + .03, z - .06), (x, cup[2] + .03, z - .74)], .012, 5, 'iron')
    for zz, m in ((z - .26, 4), (z - .54, 2)):
        b.tube([(cup[0], cup[3] - .14, zz), (cup[1], cup[3] - .14, zz)], .016, 6, 'wood')
        for i in range(m):
            b.take(meat.links.alone(20 + i + m, 7, .135, near=False), place((cup[0] + .10 + (.80 / (m - 1)) * i, cup[3] - .150, zz), math.pi / 2 + r.uniform(-.3, .3), 0, 0, 1.0))
    # its doors, planks on two straps, both open
    hh, wd = cup[3] - cup[2] - .01, (cup[1] - cup[0]) / 2
    for x, s, a in ((cup[0] - .01, 1, 1.72), (cup[1] + .01, -1, 1.95)):
        d = Own(int(40 + s))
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
    for x, make, long in ((-3.12, metal.shovel, .66), (-2.96, metal.poker, .74)):
        metal.hook(b, (x, 1.92, z), (0, 0, 1), .06)
        make(b, metal.hang((x, 1.905, z + .045), (0, 0, 1), .02), long, 3)
    sm = NAMES.index('fieldstone'), NAMES.index('slab')            # soot over both openings
    b.soil(lambda p, f, t: (None, .9 * np.isin(t, sm) * (np.abs(p[:, 2] - z) < .09) * (p[:, 0] < x1) * step(.55, .10, np.abs(p[:, 0] - c[0]) + .8 * np.abs(p[:, 1] - .90) + .2 * SOFT(p, .2))), None, 'coal')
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
    for x, piece, t, size, rr in ((a + .24, meat.horseshoe.alone(31), .1, 1.1, .010), (a + .50, meat.horseshoe.alone(32, .40), -.15, 1.1, .010), (a + .92, meat.shin.alone(33), .3, 1.15, .022), (a + 1.22, meat.shin.alone(34, .44, -1), 2.9, 1.10, .022), (a + 1.76, meat.roast.alone(35, 5, .30), .45, 1.15, .055), (a + 2.62, meat.roast.alone(36, 5, .30, -1), 2.70, 1.15, .055),
                                (a + 3.12, meat.dried.alone(37), 3.0, 1.12, .018), (a + 3.36, meat.dried.alone(38), .2, 1.12, .018), (a + 3.72, meat.roast.alone(39, 6, .27), 2.6, .92, .055), (a + 4.16, meat.links.alone(40, 6), .2, 1.1, .010)):
        hung(b, piece, (x, y, z), t, size, .05, rr)
    crock(b, (a + .22, lo - .02, d - .22), .10, .24), crock(b, (a + .45, lo - .02, d - .26), .08, .17, 1), tub(b, (c - .30, lo - .02, d - .24), .12, .20, .4), crocks.jug(b, (c - .62, lo - .02, d - .23), .10, .25, 'cloth', look='milk', seed=9)
    meat.parcel(b, (a + 2.86, lo - .02, d - .25), 1., 21, .2)
    for k, x in enumerate((1.68, 3.02)):                         # in the window, for what a trader brings from far away
        board(b, r, x, lo - .02, (.24, .185), (.03, -.04)[k], ('dark', 'warm')[k], 8, d - .265)
        b.mark('free_%d' % (k + 1), (x, lo + .008, d - .265), 180), b.mark('price_free_%d' % (k + 1), (x, lo - .075, d - .53), 180)
    crocks.bowl(b, (a + 1.5, lo - .02, d - .25), .20, .10, 'flour', .05, seed=11, t=.012)
    # the bench on the right with a fleece on it
    zb = 2.45
    furniture.bench(b, (w - .26, 0, zb), math.pi / 2, 1.6, 4, .47, .36, 'slab', stop=False)
    b.stop((w - .24, .24, zb), (.20, .235, .80))
    meat.fleece(b, (w - .30, .468, zb + .30), 1., 16, 0., wide=.50, deep=.78, over=lambda x, z: 1.1 * np.maximum(0, -x - .145) ** 1. + 6 * np.maximum(0, -x - .145) ** 2)
    # the knives over it, and at its foot the hole of the one the smallest belongs to
    z0, yk = .62, 2.12
    b.steel.append((v3(w - .14, .8, .5), v3(w, 2.08, 4.0)))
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
    crocks.plate(b, (tx - .04, .436, tz - .05), .105, 'milk', 3), b.lathe([(.050, .442), (.066, .455), (.066, .474), (.048, .492), (.001, .498)], 16, (tx - .04, 0, tz - .05), 'end', .04)      # a small round loaf
    crocks.cup(b, (tx + .12, .436, tz + .07), .034, .07, 'green', 4, full='amber')
    chart(b, (-w + .035, 1.72, 2.62))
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
        crocks.basket(b, (-1.38 + .008 * k, .35 + .075 * k, d - .27), .195, .19, 1.2, turn=.7 * k, floor=.03)
    # left of the way in: salt, hides, baskets
    metal.barrel(b, (-w + .36, 0, 1.80), .29, .78, 21, open_=True, full='flour'), b.drum((-w + .36, .39, 1.80), .32, .39)
    metal.barrel(b, (-w + .33, 0, 2.46), .25, .60, 22), b.drum((-w + .33, .30, 2.46), .28, .30)
    crocks.basket(b, (-w + .33, .59, 2.46), .20, .20, handle=.16)
    for k, (x, y, t) in enumerate(((.17, 0, .04), (.38, 0, -.03), (.27, .165, .02))):      # rolled hides
        aside(b, lambda b: meat.hide(b, (-w + x, y, 3.32), 1., 40 + k, math.pi / 2 + t))
    b.stop((-w + .26, .17, 3.32), (.22, .17, .42))



# the same board cow as on the gable (tools/art/village/house_butcher.py), from the side, head to the left, without a face
COW = np.array([(-1.42, .47), (-1.36, .60), (-1.20, .73), (-1.10, .76), (-1.17, .86), (-1.20, .99), (-1.11, .92), (-1.02, .82), (-.90, .84), (-.74, .84), (-.45, .90), (-.10, .86), (.35, .84), (.80, .88), (1.02, .86), (1.13, .76),
                     (1.19, .52), (1.20, .20), (1.17, .00), (1.24, -.22), (1.19, -.55), (1.21, -.76), (1.03, -.76), (1.01, -.52), (.93, -.24), (.72, -.10), (.60, -.20), (.48, -.12), (.10, -.18), (-.30, -.18), (-.46, -.10),
                     (-.48, -.38), (-.46, -.76), (-.64, -.76), (-.66, -.40), (-.74, -.06), (-.88, .10), (-.96, .34), (-1.10, .40), (-1.30, .38)])


def ears(q):
    """cuts an outline into triangles"""
    q = np.asarray(q, float)
    area = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    i = list(range(len(q)))
    if sum(area(q[0], q[k], q[k + 1]) for k in range(1, len(q) - 1)) < 0:
        i = i[::-1]
    out = []
    while len(i) > 3:
        for k in range(len(i)):
            a, b, c = i[k - 1], i[k], i[(k + 1) % len(i)]
            if area(q[a], q[b], q[c]) <= 1e-9:
                continue
            if any(min(area(q[a], q[b], q[p]), area(q[b], q[c], q[p]), area(q[c], q[a], q[p])) >= 0 for p in i if p not in (a, b, c)):
                continue
            out.append((a, b, c))
            i.pop(k)
            break
        else:
            break
    return out + [tuple(i)]


def chart(b, at, size=.50):
    """the butcher's board on the left wall: a flat cow sawn out of wood on dark planks, red lines part its cuts. They end where they meet another, so none cross"""
    at = np.asarray(at, float)
    X, O = v3(0, 0, -1), v3(1, 0, 0)
    P = lambda q, o: at + np.asarray(q, float)[..., :1] * X + np.asarray(q, float)[..., 1:] * UP + O * o
    for k in range(4):                                             # four planks one over the other, on two battens
        y = -.375 + .25 * k
        b.plank(P((-.80 + .012 * (k % 2), y), 0), P((.80 - .010 * (k % 3), y), 0), .243, .030, O, 'dark', 2, .006, wob=.03, ends='dark')
    for x in (-.62, .62):
        b.plank(P((x, -.46), -.022), P((x, .46), -.022), .07, .025, O, 'wood')
        for y in (-.375, .375):
            b.box(P((x, y), .017), (.006, .011, .011), 'iron', bev=.003)
    q = COW * size + [.05, -.02]
    T = np.array(ears(q))
    b.tris(P(q[T], .034), q[T] + 2, 'buff')
    n = np.roll(q, -1, 0)
    a = np.sum(q[:, 0] * n[:, 1] - n[:, 0] * q[:, 1]) > 0
    side = np.stack([P(q, .012), P(n, .012), P(n, .034), P(q, .034)], 1)
    b.quads(side, np.stack([np.stack([k * 0 + o, k], 1) for k, o in ((q.sum(1), 0), (n.sum(1), 0), (n.sum(1), .02), (q.sum(1), .02))], 1), 'wood', flip=not a)
    for l in ([(-.80, .82), (-.72, .30), (-.80, .02)], [(-.20, .86), (-.26, .28)], [(.22, .82), (.20, .30)], [(.66, .84), (.56, .30), (.66, -.10)], [(-.72, .30), (-.26, .28), (.20, .30), (.56, .30)], [(-.02, .27), (-.06, -.15)], [(.61, .52), (1.16, .44)], [(-.44, .02), (-.05, .03)]):
        l = np.array(l) * size + [.05, -.02]
        for u, e in zip(l, l[1:]):
            d = unit(e - u)
            m = np.array([-d[1], d[0]]) * .009
            r = np.array([u - m - d * .005, e - m + d * .005, e + m + d * .005, u + m - d * .005])
            b.quads([P(r, .0365)], [r + 2], 'red')


def cleaver(b, at, s):
    """hangs with its back to the wall, blade down. Forged: a thick spine, the upper part dark and dented by the hammer, from the grinding line on a second slope down to the bright edge.
    s: how long the blade is"""
    at = np.asarray(at, float)
    q = Own(int(s * 1000) + 7)
    k = s / .25                                                    # made as one of 25 cm, then as large as it is wanted
    T = .0125 / k ** .35                                           # a giant's is not as thick for its size
    big = s > .3
    rows, cols = (27, 13) if s > .6 else (19, 9) if big else (9, 5) if s > .18 else (4, 3)
    y = np.concatenate([[0, .006, .02], np.linspace(.05, .97, rows), [.992, 1.]])
    edge = np.interp(y, [0, .02, .12, .40, .72, .97, 1.], [.20, .205, .255, .285, .285, .247, .240])
    spine = np.interp(y, [0, .88, .95, 1.], [-.27, -.27, -.245, -.17])
    line = edge - .085 + .006 * np.sin(y * 9 + s * 20)              # where the grindstone began, by eye
    u = np.concatenate([[0, .025], np.linspace(.09, 1, cols)])
    Z_ = (spine[:, None] + (line - spine)[:, None] * u) * .25
    Y_ = np.repeat(-y[:, None] * .25, len(u), 1)
    deep = T * (1 - .30 * u) * np.interp(u, [0, .025, 1], [.80, 1, 1])      # the spine's own corner is broken
    deep = np.repeat(deep[None], len(y), 0) * np.interp(y, [0, .006, .99, 1], [.8, 1, 1, .8])[:, None]
    # the hammer's marks: shallow round hollows, close by each other, fewer towards the grinding line
    r = .066 / k if big else .030
    c = np.array([(yy + .3 * r * q.r.uniform(-1, 1), zz + (r * .85 if m % 2 else 0) + .4 * r * q.r.uniform(-1, 1)) for m, yy in enumerate(np.arange(-.25, 0, r * 1.5)) for zz in np.arange(-.07, .06, r * 1.7)])
    d2 = ((Y_[..., None] - c[:, 0]) ** 2 + (Z_[..., None] - c[:, 1]) ** 2) / r ** 2
    deep = deep - .080 * r * np.clip(1 - d2.min(-1), 0, 1) * np.clip((1 - u) * 5, 0, 1) * (u > .03)
    front = np.stack([-deep, Y_, Z_], -1)
    g, h, e = q.group(), q.group(), q.group()

    def skin(P, U, tile, smooth, out):                             # a grid that looks towards `out`
        n = np.cross(P[:-1, 1:] - P[:-1, :-1], P[1:, 1:] - P[:-1, :-1]).sum((0, 1))
        q.grid(P, U, tile, smooth, flip=n @ np.array(out) < 0)
    U = np.stack([Z_, Y_], -1) * k + .3
    skin(front, U, 'iron', g, (-1, 0, 0))
    black = lambda p, f, t: (.95 * step(.62, .30, (p[:, 2] + .0675) / .115 + .34 * SOFT(p + s * 7, .045) + .20 * SOFT(p + s * 3, .018)) * (f[:, 0] < -.5), None)
    q.soil(black, 'coal')                                          # scale from the forge, black, worn off towards the edge
    # the ground part: a slope of its own, then the very edge once more steeper
    mid = edge - .020
    skin(np.stack([np.stack([-deep[:, -1], Y_[:, 0], line * .25], -1), np.stack([-T * .38 - T * .06 * np.ones(len(y)), Y_[:, 0], mid * .25], -1)], 1), np.stack([np.stack([line, y], 1), np.stack([mid, y], 1)], 1) * s, 'slab', h, (-1, 0, 0))
    skin(np.stack([np.stack([-T * .44 * np.ones(len(y)), Y_[:, 0], mid * .25], -1), np.stack([-T * .20 * np.ones(len(y)), Y_[:, 0], edge * .25], -1)], 1), np.stack([np.stack([mid, y], 1), np.stack([edge, y], 1)], 1) * s, 'slab', e, (-1, 0, 0))
    # its sides: the spine one sees when one stands beside it, the lower end, the shoulder
    o = 0 * y
    rim = lambda x0, z0, x1, z1: np.stack([np.stack([x0 + o, Y_[:, 0], z0 * .25 + o], -1), np.stack([x1 + o, Y_[:, 0], z1 * .25 + o], -1)], 1)
    skin(rim(0, spine, -deep[:, 0], spine), np.stack([np.stack([o, y], 1), np.stack([o + .05, y], 1)], 1) * s, 'iron', q.group(), (0, 0, -1))
    skin(rim(-T * .20, edge, 0, edge - .03), np.stack([np.stack([o, y], 1), np.stack([o + .03, y], 1)], 1) * s, 'slab', 0, (0, 0, 1))
    for n, turn in ((0, False), (-1, True)):
        a = np.concatenate([front[n], [[-T * .44, Y_[n, 0], mid[n] * .25], [-T * .20, Y_[n, 0], edge[n] * .25]]])
        w_ = a * [0, 1, 1]
        q.quads(np.stack([w_[:-1], w_[1:], a[1:], a[:-1]], 1), np.stack([np.stack([v[:, 2] * k, v[:, 0] * k], 1) for v in (w_[:-1], w_[1:], a[1:], a[:-1])], 1), 'iron', flip=turn)
    if big:                                                        # the hole to hang it by when it is wet
        ring = np.array([(-T - .0006, -.225 + .0088 * math.cos(x), -.0425 + .0088 * math.sin(x)) for x in np.arange(12) * TAU / 12])
        q.tris(np.array([[ring[0], ring[n], ring[n + 1]] for n in range(1, 11)])[:, ::-1], np.zeros((10, 3, 2)) + .2, 'coal')
    grip = Own(int(s * 100) + 3)
    metal.haft(grip, -.004, .160, .0165, .0125, int(s * 50), ('warm', 'dark', 'wood')[int(s * 50) % 3], pins=3 if s > .18 else 0, ferrule=s > .18)
    q.take(grip, np.array([[0, 0, -1, -T * .5], [0, 1, 0, 0], [1, 0, 0, -.025], [0, 0, 0, 1.]]))
    for n in range(len(q.p)):
        q.p[n] = q.p[n] * k
    if s > .18:
        q.round([g, h, e])
    b.take(q, place(at))

"""The three shops of the first village, from the inner wall face inwards. Metres in the house's own frame: zero on the floor in the middle, +z out of
the front door, +x to the right for somebody who looks at the front from the street. Walls and openings come from tools/art/village/layout.json (or, until
that is joined, from HOUSES below, the same numbers).
grocery   pale plaster and straw, an old living tree carries half of what is sold
butcher   a cool vault of field stone, a brook runs along the counter and keeps the pots cold
gear      a tall dark barn, the stations hang from its beams on ropes"""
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

HOUSES = {
    'grocery': dict(inside=(6.4, 5.0), high=2.6, ridge=4.15, door=(-2.9, -1.4, 0, 2.35), hatch=(.5, 2.9, .9, 2.1), tree=(2.45, -1.75, .35), keeper=(1.45, 1.0, -90)),
    'butcher': dict(inside=(5.4, 4.6), high=1.95, ridge=3.05, door=(-2.3, -.8, 0, 2.35), hatch=(.2, 2.0, .9, 2.1), keeper=(.2, -1.42, 0)),
    'gear': dict(inside=(9.0, 7.0), high=3.4, ridge=5.6, door=(-2.4, .6, 0, 2.8), hatch=(1.8, 3.6, .9, 2.1), keeper=(3.55, .8, -90)),
}


class Room(Bag):
    def __init__(self, name, seed):
        super().__init__(seed)
        self.heaps, self.water = [], None
        self.name, self.h = name, HOUSES[name]
        self.w, self.d = self.h['inside'][0] / 2, self.h['inside'][1] / 2
        self.lamps, self.doors, self.piles, self.show, self.tops = [], [], [], [], {}
        k = self.h['keeper']
        self.mark('keeper', (k[0], 0, k[1]), k[2])
        a, c, lo, hi = self.h['door']
        self.mark('door', ((a + c) / 2, 0, self.d), 0)
        for q in (self.h['door'], self.h['hatch']):
            self.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, self.d + .02), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, -1), 2.6))

    def holes(self):
        """the front wall as one sees it from inside: its left is +x"""
        return [(self.w - q[1], self.w - q[0], q[2], q[3]) for q in (self.h['door'], self.h['hatch'])]

    def pile(self, kind, at, half, many, turn=0., round_=False, layers=None, ware=True, up=.10, lies=None):
        """so many of a food let go over a box of `half` (x, z) round `at`: they fall and come to lie, see piles.py. ware: the topmost one can be taken"""
        self.piles.append(dict(kind=kind, at=[float(v) for v in at], half=[float(v) for v in half], many=many, turn=float(turn), round=round_, ware=ware, up=up, lies=lies))

    def model(self, file, mesh, at, turn=0., tilt=0., roll=0., size=1., paint=None):
        """something the game has already, hung or laid here only to be looked at"""
        m = place(at, turn, tilt, roll, size)
        self.show.append(dict(file=file, mesh=mesh, paint=paint, m=[round(float(v), 4) for v in m[:3].T.reshape(-1)]))

    def walls(self, tile, gable='x', bulge=.02, front=True):
        """gable: the ridge runs along this axis, so the two other walls are pointed"""
        w, d, h, r = self.w, self.d, self.h['high'], self.h['ridge']
        up = lambda half: (lambda s: h + (r - h) * (1 - abs(s - half) / half))
        side = up(d) if gable == 'x' else None
        end = up(w) if gable == 'z' else None
        wall(self, (-w, 0, -d), (1, 0, 0), 2 * w, h, tile, bulge=bulge, top=end, seed=1)
        wall(self, (w, 0, -d), (0, 0, 1), 2 * d, h, tile, bulge=bulge, top=side, seed=2)
        wall(self, (-w, 0, d), (0, 0, -1), 2 * d, h, tile, bulge=bulge, top=side, seed=3)
        if front:
            wall(self, (w, 0, d), (-1, 0, 0), 2 * w, h, tile, self.holes(), bulge=bulge, top=end, seed=4)


def feet(p, f, tile, low=.22, much=.8):
    """how dirty a wall is near the floor"""
    return much * step(low, .02, p[:, 1] + .10 * SOFT(p, .5) + .05 * SOFT(p, .14)) * (np.abs(f[:, 1]) < .5)


# ============================================================ the grocery
def _grocery():
    b = Room('grocery', 11)
    w, d, h, ridge = b.w, b.d, b.h['high'], b.h['ridge']
    r = np.random.default_rng(4)
    b.walls('plaster', 'z', .035)
    roof = lambda x: h + (ridge - h) * (1 - abs(x) / w)
    b.soil(lambda p, f, t: (feet(p, f, t, .30, .75), None), 'mud')
    # the floor: field stones, moss and earth between them
    b.quads([[(-w, -.03, d), (w, -.03, d), (w, -.03, -d), (-w, -.03, -d)]], [[(-w, d), (w, d), (w, -d), (-w, -d)]], 'mud')
    tx, tz, tr = b.h['tree']
    stones(b, -w, w, -d, d, .74, 'flag', 3, .035, 0., .05, .016, rows=False, uneven=.007, keep=lambda m: math.hypot(m[0] - tx, m[1] - tz) > .62)
    # straw above, held by pairs of rafters, its ridge from front to back like the big roof over it. No beam runs across them
    n = 7
    for s in (-1, 1):
        Z, T = np.meshgrid(np.linspace(-d - .05, d + .05, 11), np.concatenate([[-.05], np.linspace(0, 1, 7)]))
        P = np.stack([s * w * (1 - T), h + (ridge - h) * T, Z], -1)
        P[..., 1] += .05 * SOFT(P, .5) + .02
        b.grid(P, np.stack([Z, -T * 3.5], -1), 'straw', b.group(), flip=s < 0)
    at_ = [-d + .30 + (2 * d - .60) * i / (n - 1) for i in range(n)]
    for z in at_:
        for s in (-1, 1):
            b.plank((s * (w + .02), h - .04, z + r.uniform(-.03, .03)), (s * .02, ridge - .09, z + r.uniform(-.02, .02)), .11, .13, unit((s * (ridge - h), w, 0)), 'wood', 3, 0, -.03, .16)
    for x in (-w + .07, w - .07):                              # the plates the rafters stand on, along the walls
        b.plank((x, h - .03, -d), (x, h - .03, d), .15, .13, UP, 'wood', 4, .02, 0, .14)
    ties = (at_[2], at_[5])
    for z in ties:
        b.plank((-w, h - .02, z), (w, h - .02, z), .15, .17, UP, 'wood', 6, .025, .05, .14)

    # ---- the tree
    trunk = b.bend([(tx + .02, -.25, tz), (tx, .35, tz + .02), (tx - .06, 1.1, tz + .05), (tx - .02, 1.8, tz + .02), (tx - .12, 2.5, tz + .12), (tx - .06, 3.0, tz + .10), (tx + .02, 3.5, tz + .02)], 3)
    k = np.linspace(0, 1, len(trunk))
    rad = np.interp(k, [0, .10, .2, .4, .6, .75, 1], [.62, .47, .37, .33, .36, .28, .22]) * tr / .35
    b.tube(trunk, rad, 11, 'bark', wob=.09, caps=False)
    for a, l, low in ((.5, 1.15, 0), (1.75, .95, 0), (2.75, 1.35, .0), (3.9, 1.0, 0), (5.2, .8, 0)):          # roots that lift the stones
        o = v3(math.cos(a), 0, -math.sin(a))
        q = v3(-o[2], 0, o[0]) * r.uniform(-.2, .2)
        pts = b.bend([v3(tx, .34, tz) + o * .24, v3(tx, .17, tz) + o * .50, v3(tx, .055, tz) + o * .50 * (1 + l) * .55 + q, v3(tx, .02, tz) + o * (.35 + l) * .85 + q * 1.5, v3(tx, -.07, tz) + o * (.45 + l)], 3)
        b.tube(pts, np.linspace(.15, .03, len(pts)), 6, 'bark', wob=.12, caps=False, flat=1.)
    limb = b.bend([(tx - .10, 2.02, tz + .05), (1.75, 2.32, -1.62), (1.05, 2.58, -1.40), (.25, 2.70, -1.05), (-.60, 2.79, -.98), (-1.35, 2.88, -.80), (-2.05, 2.90, -.45)], 3)
    b.tube(limb, np.linspace(.19, .045, len(limb)), 8, 'bark', wob=.10)
    limb2 = b.bend([(tx - .08, 2.20, tz + .10), (2.38, 2.62, -1.05), (2.25, 2.74, -.35), (2.02, 2.80, .30), (1.92, 2.90, .95)], 3)
    b.tube(limb2, np.linspace(.15, .035, len(limb2)), 7, 'bark', wob=.10)
    twigs = []
    for base, to, l in ((limb[6], (-.3, .7, .9), .8), (limb[9], (-.5, .5, -1), .75), (limb[12], (.1, .7, 1), .9), (limb[15], (-.6, .3, -.9), .7), (limb[17], (-.8, .2, .8), .6), (limb[-1], (-1, .1, .2), .5),
                        (limb2[4], (-.9, .5, .2), .7), (limb2[7], (.5, .5, .8), .6), (limb2[-1], (-.3, .3, 1), .55), (limb2[9], (-.9, .3, .6), .7), (trunk[-6], (-.2, .5, 1), .8)):
        q = b.bend([base, base + unit(to) * l * .5 + v3(0, .05, 0), base + unit(to) * l + v3(0, -.04, 0)], 2)
        b.tube(q, np.linspace(.032, .008, len(q)), 4, 'bark')
        twigs.append(q)
    for q in twigs:                                            # leaves, most of them green still, some turned
        for _ in range(17):
            t = r.uniform(.25, 1.08)
            p = q[0] + (q[-1] - q[0]) * min(t, 1) + r.normal(size=3) * [.10, .06, .10]
            p[1] = min(p[1], roof(p[0]) - .14)
            leaf(b, p, unit(q[-1] - q[0]) * .5 + r.normal(size=3) * .6 + v3(0, -.55, 0), UP + r.normal(size=3) * .3, r.uniform(.11, .17), r.uniform(.07, .10), 'leaf' if r.random() < .72 else 'amber')
    # somebody has knitted the tree a scarf
    c = trunk[7]
    prof = [(.345, -.19), (.385, -.18), (.405, -.10), (.392, -.05), (.41, .02), (.395, .07), (.405, .14), (.38, .19), (.345, .20)]
    b.lathe([(a * .97, y) for a, y in prof], 13, c + v3(.0, .06, 0), 'wool', .02, .4)
    for a, l, s in ((3.75, .62, 0), (3.35, .50, .02)):
        o, w_ = v3(math.cos(a), 0, -math.sin(a)), v3(math.sin(a), 0, math.cos(a))
        top = c + o * .39 + UP * (.06 - s)
        q = [top, top + o * .035 - UP * l * .5 + w_ * .03, top + o * .015 - UP * l + w_ * (.05 if s else -.03)]
        b.plank(q[0], q[1], .15, .024, o, 'wool', wob=.1), b.plank(q[1], q[2], .15, .024, o, 'wool', wob=.1)
        for j in range(5):
            z = q[2] + w_ * (j - 2) * .032
            b.tube([z + UP * .01, z - UP * .075 + o * .006], [.009, .005], 3, 'wool')

    # ---- the counter: one huge plank with its bark still on, on a body of old green doors
    cx, z0, z1 = .60, -.30, 2.02
    for x, s in ((cx - .27, -1), (cx + .27, 1)):
        z = z0 + .06
        while z < z1 - .10:
            q = min(r.uniform(.17, .26), z1 - .06 - z)
            b.plank((x, .02, z + q / 2), (x, .89, z + q / 2), q - .008, .026, (s, 0, 0), 'green' if s < 0 else 'wood', wob=.05)
            z += q
    for z in (z0 + .055, z1 - .055):
        b.plank((cx - .26, .45, z), (cx + .26, .45, z), .86, .028, (0, 0, 1), 'green', wob=.03)
    m = 9
    zs = np.linspace(z0 - .09, z1 + .10, m)
    e = Noise(21)(np.stack([zs * 0, zs, zs * 0], 1), .45)
    left = np.stack([cx - .37 - .045 * e, zs], 1)
    right = np.stack([cx + .36 + .04 * Noise(22)(np.stack([zs * 0, zs, zs * 0], 1), .5), zs], 1)[::-1]
    b.slab(np.concatenate([left, right]), .885, .95, 'warm', 'bark', .012, turn_uv=0, bottom=True)
    b.stop((cx, .475, (z0 + z1) / 2), (.35, .475, (z1 - z0) / 2 + .08))
    seesaw(b, (cx, 0, .98), -math.pi / 2, .95)
    b.mark('counter', (cx, .95, .98), -90)
    b.mark('slate', (cx + .05, .95, 1.75), -90)
    b.mark('work', (cx + .10, .95, .35), -90)
    b.mark('tool', (cx + .12, .95, .10), -90)
    # ---- small drawers behind the grocer
    x, z0, z1, high = w - .20, .05, 2.25, 1.62
    b.plank((x, .02, (z0 + z1) / 2), (x, high, (z0 + z1) / 2), z1 - z0, .36, (1, 0, 0), 'dark', wob=.01)
    b.plank((x - .015, high + .02, z0 - .05), (x - .015, high + .02, z1 + .05), .44, .045, UP, 'warm', 2, .01, wob=.03)
    WIDE = ([0.245, 0.156, 0.198, 0.244, 0.157],
            [0.141, 0.148, 0.166, 0.19, 0.123, 0.119, 0.113],
            [0.215, 0.175, 0.188, 0.255, 0.166],
            [0.156, 0.16, 0.217, 0.166, 0.183, 0.119],
            [0.205, 0.158, 0.261, 0.198, 0.178],
            [0.17, 0.154, 0.139, 0.11, 0.158, 0.162, 0.107])
    TALL = np.cumsum([0, .335, .285, .245, .225, .205, .185]) + .03      # the big ones at the bottom
    rows = 6                                   # every row is cut up in its own way: joints that run through would draw crosses
    for i in range(rows):
        parts = np.array(WIDE[i])
        cols, ends = len(parts), np.concatenate([[0], np.cumsum(parts) / parts.sum()]) * (z1 - z0 - .08) + z0 + .04
        for j in range(cols):
            y, z = .10 + (TALL[i] + TALL[i + 1]) / 2, (ends[j] + ends[j + 1]) / 2
            hh, ww = TALL[i + 1] - TALL[i] - .024, ends[j + 1] - ends[j] - .028
            out = .10 if (i, j) in ((3, 1), (4, 3)) else r.uniform(0, .008)
            b.plank((x - .19 - out, y, z - ww / 2), (x - .19 - out, y, z + ww / 2), hh, .024, (-1, 0, 0), ('wood', 'grey', 'green', 'warm', 'wood', 'grey')[int(r.integers(6))], wob=.03)
            if out > .05:
                for s in (-1, 1):
                    b.plank((x - .18 - out, y - .01, z + s * (ww / 2 - .012)), (x - .17, y - .01, z + s * (ww / 2 - .012)), hh * .8, .012, (0, 0, 1), 'wood')
                b.heap((x - .185 - out * .45, y + hh * .15, z), .055, ww * .42, .03, ('amber', 'flour')[j % 2], 2, 8, 2, .006)
            b.lathe([(.014, 0), (.026, .020), (.001, .036)], 6, (x - .200 - out, y, z), 'iron', axis=(-1, 0, 0))
    b.stop((x, high / 2, (z0 + z1) / 2), (.19, high / 2 + .02, (z1 - z0) / 2 + .04))
    for k, (rr, hh, t, z) in enumerate(((.10, .26, 'glaze', .30), (.075, .19, 'clay', .56), (.12, .22, 'glaze', .92), (.085, .28, 'clay', 1.24))):
        b.jar((x - .02, high + .043, z), rr, hh, t, 11, lid='wood' if k % 2 else 'linen')
    b.basket((x - .02, high + .043, 1.80), .19, .16, 11, squash=(.9, 1.1))

    # ---- left wall: stairs for vegetables
    xl = -w
    steps = ((.40, .56, .10), (.86, .44, .04), (1.26, .34, 0))              # how high, how deep, how far it leans
    z0, z1 = -2.05, 1.20
    at = xl
    fronts = []
    for i, (y, deep, _) in enumerate(steps[::-1]):
        b.plank((at + deep / 2, y, z0), (at + deep / 2, y, z1), deep, .035, UP, 'green', 3, .006, -.006, .03)
        b.plank((at + deep - .012, y - .055, z0 + .02), (at + deep - .012, y - .055, z1 - .02), .085, .024, (1, 0, 0), 'green', 3, wob=.05)
        fronts.append((at, at + deep, y + .018))
        at += deep
    fronts = fronts[::-1]
    for z in (z0 + .03, (z0 + z1) / 2 - .2, z1 - .03):          # their sides, sawn in steps
        x = xl
        for i, (y, deep, _) in enumerate(steps[::-1]):
            b.plank((x + deep / 2, 0, z), (x + deep / 2, y - .02, z), deep - .03, .036, (0, 0, 1), 'wood', wob=.02)
            x += deep
    for i, (y, deep, _) in enumerate(steps):
        a = fronts[i]
        b.stop(((a[0] + a[1]) / 2, y / 2, (z0 + z1) / 2), (deep / 2, y / 2 + .018, (z1 - z0) / 2))
    lowx, midx, topx = [(f[0] + f[1]) / 2 for f in fronts]
    y0, y1, y2 = [f[2] for f in fronts]
    q = math.pi / 2                                             # everything here looks to +x
    # lowest: potatoes in half a barrel, beetroot in a flat basket, tomatoes in a crate, cucumbers in a hollowed log
    b.barrel((lowx + .02, y0, -1.70), .245, .21, 12, 'wood', full=None, hoops=(.22, .78), belly=1.05)
    b.heap((lowx + .02, y0 + .13, -1.70), .22, .22, .02, 'straw', 1, 11, 2, .012)
    b.pile('potato', (lowx + .02, y0 + .16, -1.70), (.17, .17), 24, round_=True)
    m = b.crate((lowx + .01, y0 + .035, -1.06), (.30, .15, .22), q, .12, 'wood')
    b.pile('tomato', (lowx + .01, y0 + .12, -1.06), (.24, .16), 30, q)
    b.basket((lowx, y0, -.36), .27, .13, 13, flare=1.10, squash=(.92, 1.12), floor=.065)
    b.pile('beetroot', (lowx, y0 + .11, -.36), (.16, .18), 21, round_=True)
    trough(b, (lowx, y0, .52), .80, .22, q)
    b.pile('cucumber', (lowx, y0 + .10, .52), (.28, .09), 18, q, lies='x')
    # middle: lemons, peppers, garlic, chili, each in another thing
    b.bowl((midx + .02, y1, -1.72), .20, .13, 'glaze', 13)
    b.pile('lemon', (midx + .02, y1 + .07, -1.72), (.12, .12), 17, round_=True)
    b.crate((midx, y1 + .02, -1.16), (.24, .12, .18), q, .08, 'grey')
    b.pile('pepper', (midx, y1 + .08, -1.16), (.19, .13), 13, q)
    b.basket((midx + .02, y1, -.58), .19, .12, 12, floor=.075)
    b.pile('garlic', (midx + .02, y1 + .11, -.58), (.12, .12), 26, round_=True)
    b.bowl((midx + .02, y1, -.06), .19, .075, 'wood', 12, .5)
    b.pile('chili', (midx + .02, y1 + .06, -.06), (.10, .11), 26, round_=True, lies='x')
    b.crate((midx, y1 + .02, .52), (.26, .12, .18), q, .08, 'wood')
    b.pile('mushroom', (midx, y1 + .08, .52), (.20, .13), 24, q)
    # highest: what stands in jars
    b.jar((topx, y2, -1.78), .135, .34, 'glaze', 12, .42, .50, ears=3, turn=.5)
    b.jar((topx + .01, y2, -1.44), .115, .28, 'glaze', 12, .42, .50, ears=3, turn=1.1)
    b.mark('ware_oil', (topx + .05, y2, -1.14), 90)
    b.jar((topx, y2, -.72), .125, .20, 'clay', 12, .78, .84, lid='wood')
    b.jar((topx - .01, y2, -.42), .110, .24, 'clay', 12, .78, .84, lid='linen')
    b.mark('ware_honey', (topx + .05, y2, -.14), 90)
    b.mark('ware_black_pepper', (topx + .06, y2, .22), 90)
    b.mark('ware_turmeric', (topx + .06, y2, .48), 90)
    b.basket((topx - .01, y2, .90), .15, .20, 11, flare=1.2)
    for name, x, y, z in (('potato', lowx + .285, y0, -1.70), ('tomato', lowx + .285, y0, -1.06), ('beetroot', lowx + .285, y0, -.36), ('cucumber', lowx + .285, y0, .52)):
        b.mark('price_' + name, (x, y - .055, z), 90)
    for name, z in (('lemon', -1.72), ('pepper', -1.16), ('garlic', -.58), ('chili', -.06)):
        b.mark('price_' + name, (fronts[1][1] + .012, y1 - .055, z), 90)
    for name, z in (('oil', -1.14), ('honey', -.14), ('black_pepper', .22), ('turmeric', .48)):
        b.mark('price_' + name, (fronts[2][1] + .012, y2 - .055, z), 90)

    # ---- back wall: open sacks, a shelf with tins and jars over them
    zb = -d
    for k, (kind, inside, x, rr, hh, sl) in enumerate((('lentils', 'amber', -1.72, .25, .50, (.02, .05)), ('peas', 'leaf', -1.10, .23, .44, (-.03, .06)), ('flour', 'flour', -.42, .29, .58, (.03, .04)), (None, 'straw', .28, .24, .40, (.04, .05)))):
        b.sack((x, 0, zb + .42 - .03 * (k % 2)), rr, hh, inside, .07, k, 'sack', k * 1.7, (.07, .06, .07, .05), slump=sl)
        b.drum((x, hh * .5, zb + .42), rr * 1.03, hh * .5)
        if kind:
            b.mark('ware_' + kind, (x + hh * sl[0], hh * .84 + .05, zb + .42 + hh * sl[1]), 0)
            b.mark('price_' + kind, (x, hh * .52, zb + .42 + rr * 1.06 + hh * sl[1] * .6), 0)
    for y, dp in ((1.22, .26), (1.68, .22)):
        b.plank((-2.10, y, zb + dp / 2 + .01), (1.25, y, zb + dp / 2 + .01), dp, .034, UP, 'warm', 3, .006, -.012, .04)
        for x in (-1.80, -.42, .95):
            b.plank((x, y - .02, zb + .015), (x, y - .20, zb + .03), .05, .04, (0, 0, 1), 'wood'), b.plank((x, y - .19, zb + .03), (x, y - .025, zb + dp - .04), .045, .035, UP, 'wood')
    kit = (('jar', .10, .24, 'clay'), ('jar', .075, .19, 'glaze'), ('box', .11, .13, 'green'), ('jar', .115, .17, 'glaze'), ('bas', .14, .13, 'wicker'), ('jar', .08, .26, 'clay'), ('jar', .10, .15, 'clay'), ('box', .10, .16, 'warm'), ('jar', .085, .22, 'glaze'), ('bas', .12, .16, 'wicker'))
    for y, dp, xs, o in ((1.237, .26, np.linspace(-1.98, 1.10, 11), 0), (1.697, .22, np.linspace(-1.90, 1.02, 9), 4)):
        for k, x in enumerate(xs):
            what, rr, hh, t = kit[(k * 3 + o) % len(kit)]
            z = zb + dp * .5 + r.uniform(-.01, .02)
            x += r.uniform(-.03, .03)
            if what == 'jar':
                b.jar((x, y, z), rr * .92, hh, t, 8, lid=('wood', 'linen', None)[k % 3], ears=0)
            elif what == 'bas':
                b.basket((x, y, z), rr * .85, hh, 9)
            else:
                b.plank((x, y, z), (x, y + hh, z), rr * 1.8, .16, (0, 0, 1), t, wob=.04), b.plank((x, y + hh, z), (x, y + hh + .02, z), rr * 1.9, .175, (0, 0, 1), 'wood', wob=.04)

    # ---- between door and hatch: tubs of water with green in them, and the pumpkins, from the biggest to the smallest
    zf = d
    for x, kind, rr, hh in ((-1.08, 'spinach', .19, .40), (-.62, 'parsley', .17, .34)):
        b.barrel((x, 0, zf - .30), rr, hh, 12, 'wood', full=None, hoops=(.2, .82), belly=1.04)
        b.heap((x, hh * .84, zf - .30), rr - .02, rr - .02, .045, 'leaf', 1, 10, 2, .03)
        for i in range(30):                                    # full to the brim: leaves that hang out over the edge all round, and some that stand up
            a, q = i * 2.399963, math.sqrt((i + .6) / 30)
            o = v3(math.cos(a), 0, math.sin(a))
            big = (.135, .085) if kind == 'spinach' else (.085, .060)
            leaf(b, v3(x, hh * .84 + .045, zf - .30) + o * rr * .80 * q, o * (.35 + .9 * q) + UP * (1.1 - .75 * q) + r.normal(size=3) * .12, UP + r.normal(size=3) * .25, big[0] * r.uniform(.8, 1.15), big[1] * r.uniform(.8, 1.15), 'leaf' if r.random() < .75 else 'moss')
        b.drum((x, hh / 2, zf - .30), rr + .01, hh / 2)
        b.pile(kind, (x, hh * .82, zf - .30), (rr * .5, rr * .5), 7, round_=True, lies='stand', up=.135)
        b.mark('price_' + kind, (x, hh * .45, zf - .30 - rr - .02), 180)
    b.basket((-.02, 0, zf - .40), .31, .15, 15, flare=1.12, rim=.024)
    b.heap((-.02, .06, zf - .40), .27, .27, .02, 'straw', 1, 11, 2, .015)
    b.drum((-.02, .08, zf - .40), .32, .08)
    b.pile('pumpkin', (-.02, .11, zf - .40), (.17, .17), 12, round_=True)
    b.mark('price_pumpkin', (-.02, .09, zf - .74), 180)

    # ---- hung up: under limb, ties and rafters
    under = lambda q, p: v3(p[0], p[1], p[2])
    braid(b, limb[8] - UP * .10, .62, 'garlic', .034, 13, 1)
    braid(b, limb[10] - UP * .08, .55, 'garlic', .032, 12, 2)
    b.tube([v3(-.32, 2.29, d + .05), v3(-.32, 2.31, d - .10), v3(-.32, 2.36, d - .21)], .021, 6, 'dark')            # onions on a peg between door and hatch
    braid(b, (-.32, 2.31, d - .16), .74, 'onion', .040, 12, 3)
    string_of(b, (-.95, h - .10, ties[1]), (.10, h - .10, ties[1]), .26, 13, .115, .021, 'wool', 5)
    for k, x in enumerate((-2.55, -2.20, -1.85, -.55)):
        bundle(b, (x, h - .20, ties[0] + .02 * k), .34 + .04 * (k % 2), .10, ('leaf', 'moss', 'leaf', 'moss')[k], k)
    for k, x in enumerate((-2.60, 2.30, 2.62)):
        bundle(b, (x, h - .19, ties[1] - .02 * k), .32, .10, ('moss', 'leaf', 'moss')[k], 7 + k)
    # two baskets on ropes from the limb, onions and carrots: the cart has those from the beginning
    for p, rr, kind, many, y in ((limb[13], .21, 'onion', 9, 1.92), (limb[11], .0, None, 0, 0)):
        if not kind:
            continue
        c = v3(p[0], y, p[2] + .10)
        b.basket(c, rr, .13, 12, flare=1.25)
        for a in (.4, 2.5, 4.6):
            b.rope(c + v3(math.cos(a) * rr, .13, -math.sin(a) * rr), p + UP * .04, 0, .012, 2)
        b.pile(kind, c + UP * .06, (rr * .5, rr * .5), many + 4, round_=True, ware=False)
    lantern(b, (cx - .05, 1.98, at_[3]), 1.25, roof(cx - .05) - .14 - 1.98)
    lantern(b, (-1.20, 2.05, ties[0]), 1.1, h - .10 - 2.05)
    lantern(b, (-1.75, 2.10, ties[1]), 1.0, h - .10 - 2.10)
    b.lamps += [Lamp(b.marks['lamp_0'][0], 1.15), Lamp(b.marks['lamp_1'][0], 1.0), Lamp(b.marks['lamp_2'][0], .75)]
    b.soil(lambda p, f, t: (None, .75 * step(1.0, .35, np.hypot(p[:, 0] - tx, p[:, 2] - tz) + .3 * SOFT(p, .3)) * step(.9, .1, p[:, 1])), None, 'moss')
    b.stop((tx, 1.3, tz), (.34, 1.3, .34), .4)
    return b


def trough(b, at, long, wide, turn, tile='warm', high=.15):
    """a log hollowed out: half a tube, thick, its bark outside"""
    s = Bag(int(b.r.integers(1e6)))
    n = 6
    t = np.linspace(math.pi, TAU, n + 1)
    out = np.stack([np.cos(t) * wide, np.sin(t) * high + high], 1)
    ins = np.stack([np.cos(t) * (wide - .03), np.sin(t) * (high - .035) + high], 1)
    xs = np.array([-long / 2, 0, long / 2])
    for q, tl, f in ((out, 'bark', False), (ins, tile, True)):
        P = np.array([[(x, y, z) for z, y in q] for x in xs])
        U = np.stack(np.meshgrid(t * wide, xs), -1)
        s.grid(P, U, tl, s.group(), flip=not f)
    for k in (0, n):
        s.quads([[(xs[0], out[k, 1], out[k, 0]), (xs[-1], out[k, 1], out[k, 0]), (xs[-1], ins[k, 1], ins[k, 0]), (xs[0], ins[k, 1], ins[k, 0])]], [[(0, 0), (.03, long), (.0, long), (.03, 0)]], tile, flip=k == 0)
    for x, f in ((xs[0], False), (xs[-1], True)):
        i = np.array([(0, k, k + 1) for k in range(1, n)])
        for a, g in ((0., f), (.025 if x < 0 else -.025, not f)):
            q = np.stack([np.full(n + 1, x + a), out[:, 1], out[:, 0]], 1)
            s.tris(q[i[:, ::-1] if g else i], out[i[:, ::-1] if g else i], 'end')
    b.take(s, place(at, turn))


# ============================================================ the butcher
def _butcher():
    b = Room('butcher', 12)
    w, d, h, crown = b.w, b.d, b.h['high'], b.h['ridge']
    r = np.random.default_rng(6)
    arch = lambda x: h + (crown - h) * np.sqrt(np.clip(1 - (x / w) ** 2, 0, 1))
    # walls and vault in one, the stones run up and over
    wall(b, (-w, 0, d), (0, 0, -1), 2 * d, h, 'fieldstone', bulge=.03, seed=3, holes=[(d - q[1], d - q[0], q[2], q[3]) for q in [(-.46, -.19, .84, 1.12)]])
    wall(b, (w, 0, -d), (0, 0, 1), 2 * d, h, 'fieldstone', bulge=.03, seed=2, holes=[(d + q[0], d + q[1], q[2], q[3]) for q in [(-.46, -.19, .78, 1.06)]])
    a = np.linspace(math.pi, 0, 15)
    X, Z = np.cos(a) * w, np.linspace(-d, d, 11)
    P = np.array([[(x * (1 + .035 / w), h - .03 * (t in (a[0], a[-1])) + (crown - h) * math.sin(t), z * 1.02) for x, t in zip(X, a)] for z in Z])
    e = np.minimum(np.minimum(np.arange(15), 14 - np.arange(15)), 1)[None] * np.minimum(np.minimum(np.arange(11), 10 - np.arange(11)), 1)[:, None]
    P[..., 1] += SOFT(P, .7) * .05 * e
    L = np.concatenate([[0], np.cumsum(np.hypot(np.diff(X), np.diff(h + (crown - h) * np.sin(a))))])
    G = np.stack(np.meshgrid(Z, -L), -1).transpose(1, 0, 2)
    b.grid(P, G, 'fieldstone', b.group(), flip=False)
    for z, dx, hol, s in ((-d, 1, [], 1), (d, -1, b.holes(), 4)):        # the two ends: straight up to the vault
        k = 2.36
        wall(b, (-w * dx, 0, z), (dx, 0, 0), 2 * w, h, 'fieldstone', [q for q in [(q[0], q[1], q[2], min(q[3], h)) for q in hol]], bulge=.03, seed=s)
        xs = np.unique(np.round(np.concatenate([np.linspace(-w, w, 19), [v for q in ([b.h['door']] if hol else []) for v in (q[0], q[1])], [v for q in ([b.h['hatch']] if hol else []) for v in (q[0], q[1])]]), 3))
        for x0, x1 in zip(xs, xs[1:]):
            m = (x0 + x1) / 2
            low = h
            for q in ([b.h['door'], b.h['hatch']] if hol else []):
                if q[0] < m < q[1]:
                    low = max(low, q[3])
            q = [(x0, low, z), (x1, low, z), (x1, max(arch(x1 * .97) + .10, low), z), (x0, max(arch(x0 * .97) + .10, low), z)]
            u = [(p[0] * dx + w + s * .37, -p[1]) for p in q]
            b.quads([q], [u], 'fieldstone', flip=dx < 0)
    b.soil(lambda p, f, t: (.9 * step(.5, .0, p[:, 1] + .35 * SOFT(p, .4) - .9 * np.exp(-((p[:, 2] + .32) / .5) ** 2) * (np.abs(p[:, 0]) > w - .15)), None), 'moss')
    # floor: big worn slabs in rows, damp earth between
    b.quads([[(-w, -.03, d), (w, -.03, d), (w, -.03, -d), (-w, -.03, -d)]], [[(-w, d), (w, d), (w, -d), (-w, -d)]], 'mud')
    stones(b, -w, w, -d, d, .66, 'slab', 8, .022, 0., .05, .012, rows=True, uneven=.005, long=1.45)

    # ---- the counter: field stones up to the hip, on it a channel cut in stone where the brook runs, and one long slab on the butcher's side
    z0, z1 = -.95, -.15
    for z, dx, x in ((z1, 1, -w), (z0, -1, w)):
        wall(b, (x, 0, z), (dx, 0, 0), 2 * w, .80, 'fieldstone', bulge=.022, seed=5 + dx, free=True)
    q0, q1, qz = 1.62, 2.46, -.735                              # a basin beside the brook, for what has to stay cold
    n = 6
    xs = np.linspace(-w, w, n + 1) + np.concatenate([[0], r.uniform(-.12, .12, n - 1), [0]])
    for k in range(n):                                         # the channel: six stones, each hollowed
        x0, x1 = xs[k] + .003, xs[k + 1] - .003
        y = .965 + r.uniform(-.004, .004)
        b.slab([(x0, z1 - .055), (x1, z1 - .055), (x1, z1 + .025), (x0, z1 + .025)], .775, y, 'slab', bev=.014, turn_uv=0)
        for a, c in ((x0, min(x1, q0)), (max(x0, q1), x1)):    # the inner edge, left out where the pots stand
            if c - a > .05:
                b.slab([(a, z1 - .355), (c, z1 - .355), (c, z1 - .300), (a, z1 - .300)], .84, y, 'slab', bev=.014, turn_uv=0)
        b.quads([[(x0, .845, z1 - .055), (x1, .845, z1 - .055), (x1, .845, z1 - .30), (x0, .845, z1 - .30)]], [[(x0, 0), (x1, 0), (x1, .25), (x0, .25)]], 'flag')
    for x0, x1, z in ((-w, -.75, z1 - .356), (-.747, q0, z1 - .356), (q0 + .003, q1, qz), (q1 + .003, w, z1 - .356)):
        b.slab([(x0, z0 - .03), (x1, z0 - .03), (x1, z), (x0, z)], .84, .975, 'slab', bev=.016)
    b.quads([[(q0, .845, z1 - .30), (q1, .845, z1 - .30), (q1, .845, qz), (q0, .845, qz)]], [[(q0, 0), (q1, 0), (q1, .25), (q0, .25)]], 'flag')
    b.water = Bag(7)
    X = np.linspace(-w - .04, w + .04, 25)
    zz = np.array([z1 - .054, z1 - .18, z1 - .301])
    b.water.grid(np.array([[(x, .905, z) for x in X] for z in zz]), np.stack(np.meshgrid(X, zz), -1), 'glaze', 1)
    X, zz = np.linspace(q0, q1, 5), np.array([z1 - .301, qz])
    b.water.grid(np.array([[(x, .905, z) for x in X] for z in zz]), np.stack(np.meshgrid(X, zz), -1), 'glaze', 1)
    b.soil(lambda p, f, t: (.85 * step(.05, .0, np.abs(p[:, 1] - .86) - .02) * step(.03, .0, np.abs(p[:, 2] - z1 + .18) - .135), None), 'moss')
    b.stop((0, .485, (z0 + z1) / 2), (w, .485, (z1 - z0) / 2 + .02))
    b.mark('water', (0, .905, z1 - .1775), 0)                  # the brook: from wall to wall, 0.245 wide
    seesaw(b, (.62, 0, -.735), 0, .975, (.68, 0, .03))
    b.mark('counter', (.62, .975, -.735), 0)
    b.mark('slate', (1.47, .975, -.74), 0)
    # in the basin: a wide pot and a crock, cold up to their bellies
    zc = z1 - .1775
    zp = (z1 - .30 + qz) / 2 + .02
    for x, z, rr, hh, kind, t in ((1.84, zp + .01, .150, .15, 'tail_fat', 'clay'), (2.24, zp - .02, .112, .19, None, 'glaze')):
        b.lathe([(.7 * rr, 0), (rr, .05), (rr * 1.04, hh * .7), (rr * .98, hh), (rr * .98 - .012, hh), (rr * .98 - .012, hh * .55), (.001, hh * .55)] if kind else [(.7 * rr, 0), (rr, .05), (rr * 1.04, hh * .7), (rr * .98, hh), (rr * .6, hh + .012), (.001, hh + .014)], 12, (x, .85, z), t, .015)
        if not kind:
            b.lathe([(rr * .9, hh + .008), (rr * .92, hh + .022), (.02, hh + .030), (.022, hh + .052), (.001, hh + .056)], 10, (x, .85, z), 'wood', .01)
    b.pile('tail_fat', (1.84, .85 + .085, zp + .01), (.035, .035), 4, round_=True, lies='x', up=.05)
    # on the slab: a board with ferns under the lamb, the chicken on another
    for x, half, kind, many, t in ((-2.05, (.32, .17), 'lamb', 7, .04), (-1.28, (.31, .17), 'chicken', 6, -.05)):
        m = place((x, .975, -.735), t)
        s = Bag(int(x * -100))
        s.plank((-half[0], .014, 0), (half[0], .014, 0), half[1] * 2, .028, UP, 'warm', 1, .006, wob=.05)
        for k in (-1, 1):                                      # a low rim, or everything rolls down
            s.plank((-half[0], .034, k * (half[1] - .008)), (half[0], .034, k * (half[1] - .008)), .030, .016, (0, 0, 1), 'wood', wob=.1)
        for k in range(12):
            q = v3(r.uniform(-.8, .8) * half[0], .030, r.uniform(-.7, .7) * half[1])
            leaf(s, q, v3(r.normal(), .02, r.normal()), UP, .17, .06, 'leaf', .12)
        b.take(s, m)
        b.pile(kind, (x, 1.02, -.735), (half[0] * .66, half[1] * .36), many, t, lies='z' if kind == 'chicken' else None)
        b.mark('price_' + kind, (x, .80, z1 + .035), 0)
    b.mark('price_tail_fat', (1.84, .80, z1 + .035), 0)
    # today's cut: the best place, a round block under its own lamp
    b.lathe([(.196, 0), (.212, .02), (.208, .058), (.19, .070), (.001, .068)], 16, (-.42, .975, -.735), 'warm', .02, squash=(1.45, 1.))
    b.mark('ware_cut', (-.42, 1.044, -.735), 0)
    b.mark('price_cut', (-.42, .80, z1 + .035), 0)
    b.mark('boats', (0, .905, zc), 0)                          # small boats of bark go along with the brook: this is how a cut gets to the other end
    # ---- in front, on the floor: bones in a basket, for soup
    b.basket((1.78, 0, .42), .26, .30, 13, flare=1.14)
    b.drum((1.78, .15, .42), .26, .15)
    b.heap((1.78, .20, .42), .225, .225, .02, 'straw', 1, 11, 2, .015)
    b.pile('bone', (1.78, .24, .42), (.13, .13), 14, round_=True)
    b.mark('price_bone', (1.78, .10, .70), 0)
    # ---- behind: the block, a slice of a very old trunk with an iron band
    bx, bz = -.88, -1.55
    b.lathe([(.44, 0), (.415, .08), (.40, .40), (.405, .78), (.395, .84)], 15, (bx, 0, bz), 'bark', .03)
    b.lathe([(.395, .84), (.37, .855), (.20, .846), (.001, .84)], 15, (bx, 0, bz), 'end', .03)
    b.lathe([(.408, .66), (.414, .665), (.414, .715), (.408, .72)], 15, (bx, 0, bz), 'iron', .012)
    b.drum((bx, .425, bz), .41, .425)
    b.mark('work', (bx + .10, .855, bz + .05), 0)
    b.mark('tool', (bx - .18, .855, bz - .12), 0)
    # the rail over it: iron, held by three hooks from the wall, hams never: leg and ribs of lamb, hens
    yr, zr = 1.98, -d + .30
    b.tube([(-2.2, yr, zr), (-.8, yr + .01, zr), (.8, yr, zr), (2.2, yr + .008, zr)], .016, 6, 'iron')
    for x in (-1.95, 0, 1.95):
        b.tube(b.bend([(x, yr + .24, -d - .01), (x, yr + .20, zr - .10), (x, yr + .03, zr - .01), (x, yr - .02, zr)], 2), .013, 5, 'iron')
    before = Bag.count[0]
    for k, (x, l) in enumerate(((-1.62, .10), (-1.20, .10), (-.52, .10), (-.18, .10), (.55, .10), (.95, .10), (1.42, .10))):
        b.tube(b.bend([(x, yr + .012, zr - .012), (x, yr + .011, zr + .016), (x, yr - .05, zr + .018), (x, yr - .05 - l, zr + .004), (x, yr - .08 - l, zr - .02), (x, yr - .055 - l, zr - .04)], 2), .0085, 4, 'iron')
        b.mark('hook_%d' % k, (x, yr - .075 - l, zr - .012), 0)
    b.fine = range(before + 1, Bag.count[0] + 1)               # so thin that they would be lost when the shapes are made simpler
    n = 25                                                     # behind it a cloth dyed blue, so that the meat hangs before something clean
    X, Y = np.linspace(-2.28, .26, n), np.array([1.96, 1.72, 1.36, 1.02])
    fold = np.array([.35, .8, 1., 1.15])[:, None] * (.030 * np.sin(X * 11 + .8 * np.sin(X * 3))[None] + .012 * np.sin(X * 27)[None]) + .055
    sag = np.array([0, .012, .02, .03])[:, None] * np.abs(np.sin(X * 2.1))[None] - np.array([1., .5, .1, 0])[:, None] * .045 * np.abs(np.sin((X + 2.28) * TAU / 1.27))[None]
    b.grid(np.stack([np.repeat(X[None], 4, 0), Y[:, None] + sag, -d + fold], -1)[::-1], np.stack(np.meshgrid(X, -Y), -1)[::-1], 'indigo', b.group())
    for k in range(5):
        x = -2.28 + 2.54 * k / 4
        b.tube([(x, 1.965, -d - .01), (x, 1.965, -d + .09)], .014, 5, 'wood')
    # knives on the right wall, from one for a mouse to one for a giant
    b.plank((w - .03, 1.42, -2.05), (w - .03, 1.42, -1.02), .10, .035, (-1, 0, 0), 'warm', 2, .006)
    for k, s in enumerate((.10, .15, .21, .29, .40)):
        z = -1.10 - [0, .10, .235, .41, .64][k]
        cleaver(b, (w - .062, 1.335 - s * .62, z), s)              # all of it under the board: a handle over it would draw a cross
        b.tube([(w - .070 - s * .007, 1.32, z - s * .10), (w - .050, 1.44, z - s * .10)], .006, 4, 'iron')
    # sawdust round the block, straw by the bones
    b.soil(lambda p, f, t: (None, .8 * step(.95, .25, np.hypot(p[:, 0] - bx - .2, (p[:, 2] - bz) * 1.2) + .3 * SOFT(p, .25)) * (p[:, 1] < .03) * (f[:, 1] > .7)), None, 'straw')
    # sheep's fleece on a stool by the hatch, buckets, a bench to wait on
    b.plank((.35, .44, d - .30), (1.85, .44, d - .30), .30, .05, UP, 'warm', 2, .012, -.01, .06)
    b.slab([(.42, d - .43), (.98, d - .44), (.99, d - .16), (.43, d - .17)], .462, .505, 'indigo', bev=.022)
    for x in (.50, 1.70):
        for s in (-1, 1):
            b.plank((x, .43, d - .30 + s * .07), (x + .02, 0, d - .30 + s * .13), .055, .05, (1, 0, 0), 'wood')
    b.stop((1.10, .23, d - .30), (.75, .235, .15))
    b.heap((1.36, .455, d - .30), .36, .185, .055, 'linen', 5, 12, 3, .035, flat=.6)       # with a fleece on it
    # what hangs on the rail: legs and ribs of lamb, a string of garlic between them, bay leaves
    for k, piece, t, lean in ((0, meat.leg(1, .40), -.25, .04), (1, meat.rack(2, 7, .33, .35), .22, -.03), (3, meat.leg(5, .37, -1), .30, -.03), (5, meat.rack(6, 5, .31, .27, -1), -.20, .04)):
        b.take(piece, place(b.marks['hook_%d' % k][0] + UP * (.055 if k in (1, 5) else .012), t, 0, lean))
    braid(b, b.marks['hook_2'][0] + UP * .02, .52, 'garlic', .032, 11, 3)
    bundle(b, b.marks['hook_4'][0] - UP * .05, .34, .10, 'leaf', 3)
    bundle(b, b.marks['hook_6'][0] - UP * .05, .30, .10, 'moss', 4)
    # a ledge of stone on the back wall: salt, herbs, crocks
    b.slab([(.45, -d - .02), (2.45, -d - .02), (2.45, -d + .27), (.45, -d + .27)], 1.08, 1.15, 'slab', bev=.014, bottom=True)
    for x in (.75, 2.15):
        b.slab([(x - .09, -d - .02), (x + .09, -d - .02), (x + .09, -d + .20), (x - .09, -d + .20)], .90, 1.08, 'slab', bottom=True)
    for x, rr, hh, t, l in ((.62, .10, .22, 'glaze', 'wood'), (.90, .085, .30, 'clay', None), (1.42, .12, .20, 'clay', 'linen'), (1.74, .075, .17, 'glaze', 'linen'), (2.02, .10, .27, 'clay', 'wood'), (2.29, .08, .19, 'glaze', None)):
        b.jar((x, 1.15, -d + .135), rr, hh, t, 10, lid=l)
    b.bowl((1.15, 1.15, -d + .14), .11, .06, 'wood', 11)
    b.heap((1.15, 1.18, -d + .14), .09, .09, .045, 'flour', 4, 10, 2, .006)
    # and under it what is not needed every day
    b.barrel((2.32, 0, -d + .30), .25, .62, 12, 'wood', full=None, hoops=(.14, .32, .70, .88), open_=False)
    b.basket((1.72, 0, -d + .28), .24, .26, 12, flare=1.15)
    b.heap((1.72, .20, -d + .28), .20, .20, .08, 'straw', 6, 11, 2, .02)
    b.stop((2.05, .31, -d + .28), (.52, .31, .26))
    for k, (x, y) in enumerate(((.62, .065), (.80, .070), (.98, .062), (.70, .180), (.89, .185))):       # logs for the smoking oven, some day
        b.tube([(x, y, -d + .03), (x + r.uniform(-.02, .02), y, -d + .43)], [.066, .060], 8, 'bark', wob=.05)
    b.stop((.80, .12, -d + .22), (.27, .12, .21))
    b.barrel((-2.36, 0, .62), .22, .46, 12, 'wood', full='flour', heap=.03, hoops=(.18, .80))
    b.drum((-2.36, .23, .62), .24, .23)
    for k, (x, z) in enumerate(((-1.55, -1.0), (0, 1.0), (1.4, -1.6))):
        pass
    lantern(b, (.62, 1.98, -.50), 1.15, arch(.62) - 1.98 + .02)
    lantern(b, (-1.42, 1.94, -.62), 1.15, arch(-1.42) - 1.94 + .02)
    lantern(b, (1.92, 1.80, -.40), .95, arch(1.92) - 1.80 + .02)
    b.lamps += [Lamp(b.marks['lamp_0'][0], 1.5), Lamp(b.marks['lamp_1'][0], 1.5), Lamp(b.marks['lamp_2'][0], 1.0)]
    return b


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
    """hangs with its back to the wall, blade down. s: how long the blade is"""
    at = np.asarray(at, float)
    hh = s * .62
    pts = [(0, 0), (s * .52, -.02 * s), (s * .55, -s * .98), (0, -s)]
    q = np.array([(0, a, c) for c, a in pts])
    z = v3(-.006 - s * .015, 0, 0)
    P = np.stack([np.zeros(4), [p[1] for p in pts], [-s * .27 + p[0] for p in pts]], 1) + at - UP * .02
    u = np.array([(p[0], p[1]) for p in pts])
    b.quads([P + z], [u], 'iron', flip=False), b.quads([P], [u], 'iron', flip=True)
    for k in range(4):
        j = (k + 1) % 4
        b.quads([[P[k], P[j], P[j] + z, P[k] + z]], [[u[k], u[j], u[j] + .01, u[k] + .01]], 'iron')
    m = at + v3(-.004 - s * .007, 0, -s * .10)
    b.tube([m - UP * .03, m + UP * s * .30, m + UP * s * .62], [.012 + s * .05, .010 + s * .04, .014 + s * .055], 6, 'wood')


# ============================================================ the gear barn
def _gear():
    b = Room('gear', 13)
    w, d, h, ridge = b.w, b.d, b.h['high'], b.h['ridge']
    r = np.random.default_rng(9)
    roof = lambda x: h + (ridge - h) * (1 - abs(x) / w)
    # behind the boards the day waits, so that every crack shines a little
    def boards(o, dx, long, top, holes=(), seed=0):
        q = np.random.default_rng(seed)
        o, dx = np.asarray(o, float), unit(dx)
        n = np.cross(dx, UP)
        s = 0.
        marks = sorted({m for a in holes for m in a[:2]})
        while s < long - 1e-3:
            ww = q.uniform(.20, .34)
            nxt = [m for m in marks if m > s + 1e-3]
            if nxt and s + ww > nxt[0] - .10:
                ww = nxt[0] - s
            if long - s - ww < .12:
                ww = long - s
            m = s + ww / 2
            parts = [(0, top(m))]
            for a in holes:
                if a[0] < m < a[1]:
                    parts = [(0, a[2]), (a[3], top(m))]
            t = q.choice(['wood', 'dark', 'dark', 'grey', 'wood'])
            out, gap = q.choice([-.012, .0, .012, .024]), q.choice([0, 0, 0, .022])         # most stand close, some let the day in
            for lo, hi in parts:
                if hi - lo > .02:
                    a, c = o + dx * m + UP * lo, o + dx * m + UP * (hi + .02)
                    b.plank(a - n * .015 + n * out, c - n * .015 + n * (out + q.uniform(-.004, .004)), ww - gap, .03, n, t, 2 if hi - lo > 2 else 1, wob=.03, ends='dark')
            s += ww
    boards((-w, 0, -d), (1, 0, 0), 2 * w, lambda s: roof(s - w) + .12, seed=1)
    boards((w, 0, -d), (0, 0, 1), 2 * d, lambda s: h + .16, seed=2)
    boards((-w, 0, d), (0, 0, -1), 2 * d, lambda s: h + .16, seed=3)
    boards((w, 0, d), (-1, 0, 0), 2 * w, lambda s: roof(s - w) + .12, b.holes(), seed=4)
    for o, dx, long, top in (((-w, 0, -d), (1, 0, 0), 2 * w, lambda s: roof(s - w)), ((w, 0, -d), (0, 0, 1), 2 * d, lambda s: h), ((-w, 0, d), (0, 0, -1), 2 * d, lambda s: h)):
        o, dx = np.asarray(o, float), unit(dx)                 # what one sees through the cracks: `glow` that only the day lights
        n = np.cross(dx, UP)
        S = np.linspace(0, long, 7)
        P = np.array([[o + dx * s + UP * (y * top(s)) - n * .045 for s in S] for y in (0, 1)])
        b.grid(P, np.stack(np.meshgrid(S, [0, 1]), -1), 'glow')
    # roof boards, five frames of posts, beams and rafters
    for s in (-1, 1):
        zz = np.linspace(-d, d, 8)
        P = np.array([[(s * w * (1 - t), h + (ridge - h) * t + .10, z * 1.02) for z in zz] for t in np.linspace(-.04, 1, 5)])
        b.grid(P, np.stack(np.meshgrid(np.linspace(0, 5, 5) * .0 + 0, zz), -1).transpose(1, 0, 2)[: 5] if False else np.stack([np.repeat(np.linspace(0, 5, 5)[:, None], 8, 1), np.repeat(zz[None], 5, 0)], -1), 'dark', 0, flip=s < 0)
    frames = (-d + .12, -2.5, -.4, 1.75, d - .12)
    for i, z in enumerate(frames):
        for s in (-1, 1):
            b.plank((s * (w - .10), 0, z), (s * (w - .10), h + .02, z), .21, .20, (0, 0, 1), 'wood', 3, .025, 0, .12)
            b.plank((s * (w + .02), h - .02, z), (s * .03, ridge - .02, z), .15, .19, unit((-s * (ridge - h) * -1, w, 0)) if False else unit((s * (ridge - h), w, 0)), 'wood', 3, .02, -.02, .12)
        if 0 < i < 4:
            b.plank((-w + .02, h - .02, z), (w - .02, h - .02, z), .22, .27, UP, 'wood', 7, .03, .05, .12)
            for s in (-1, 1):
                b.plank((s * (w - .17), h - .92, z), (s * (w - .95), h - .14, z), .13, .14, UP, 'wood', 2, .015, .03, .1)
    beam = h - .16
    # the floor: trodden earth with chaff, a carpet of field stones where the gate lets carts in, and round the hearth
    X, Z = np.meshgrid(np.linspace(-w, w, 19), np.linspace(-d, d, 15))
    Y = .018 * SOFT(np.stack([X, X * 0, Z], -1), .8) * np.minimum(1, np.minimum(w - np.abs(X), d - np.abs(Z)) / .6)
    b.grid(np.stack([X, Y, Z], -1)[::-1], np.stack([X, Z], -1)[::-1], 'mud', b.group())
    b.soil(lambda p, f, t: (None, np.where((p[:, 1] < .05) & (f[:, 1] > .8), .30 + .55 * SOFT(p, .8), 0)), None, 'straw')
    stones(b, -2.55, .75, d - 1.0, d, .46, 'flag', 5, .03, .012, .05, .014, rows=False)

    # ---- the seller's bench: planks as thick as a hand, on trestles
    bx, z0, z1 = 2.68, -.42, 2.02
    for k in range(3):
        x = bx - .215 + .215 * k
        b.plank((x, .905, z0 - r.uniform(0, .05)), (x, .905, z1 + r.uniform(0, .06)), .208, .09, UP, ('warm', 'wood', 'warm')[k], 3, .010, -.004, .04)
    for z in (z0 + .22, z1 - .22):
        for s in (-1, 1):
            b.plank((bx + s * .19, .86, z), (bx + s * .25, 0, z), .13, .12, (0, 0, 1), 'wood', 1, .015)
        b.plank((bx - .23, .32, z), (bx + .23, .32, z), .11, .07, UP, 'wood')
    b.plank((bx, .30, z0 + .10), (bx, .30, z1 - .10), .40, .035, UP, 'wood', 2, .005)
    b.stop((bx, .475, (z0 + z1) / 2), (.33, .475, (z1 - z0) / 2 + .03))
    seesaw(b, (bx, 0, .78), -math.pi / 2, .95)
    b.mark('counter', (bx, .95, .78), -90), b.mark('slate', (bx, .95, 1.60), -90)
    for z, rr, hh, t in ((-.12, .16, .24, 'copper'), (.62, .20, .20, 'iron'), (1.45, .14, .26, 'copper')):     # under it, half mended
        b.jar((bx + .02, .32, z), rr, hh, t, 11, .8, .86)
    # ---- the stump with a small anvil, in the shine of the hearth
    ax, az = 3.62, -.12
    b.lathe([(.27, 0), (.245, .10), (.235, .55), (.24, .68), (.225, .70)], 13, (ax, 0, az), 'bark', .03)
    b.lathe([(.225, .70), (.001, .70)], 13, (ax, 0, az), 'end', .03)
    b.lathe([(.105, 0), (.10, .03), (.055, .06), (.05, .10), (.085, .14), (.095, .17), (.075, .195), (.001, .205)], 9, (ax, .70, az), 'iron', .01)
    b.drum((ax, .45, az), .26, .45)
    b.mark('work', (ax, .905, az), -90), b.mark('tool', (ax - .02, .705, az + .16), -90)
    # ---- the hearth: a table of stones, embers in a hollow, a clay hood that goes up through the roof, bellows beside it
    hx, hz = w - .82, -d + .74
    wall(b, (hx - .78, 0, hz + .70), (1, 0, 0), 1.56, .72, 'fieldstone', bulge=.02, seed=8, free=True)
    wall(b, (hx - .78, 0, hz - .70), (0, 0, 1), 1.40, .72, 'fieldstone', bulge=.02, seed=9, free=True)
    ring = np.array([(hx - .80, hz - .72), (hx + .80, hz - .72), (hx + .80, hz + .73), (hx - .80, hz + .73)])
    b.slab(ring, .70, .78, 'flag', bev=.02)
    b.lathe([(.40, .0), (.41, .07), (.36, .10), (.31, .085), (.27, .02)], 11, (hx, .78, hz), 'fieldstone', .06)
    b.heap((hx, .785, hz), .30, .30, .07, 'coal', 2, 11, 3, .03)
    hood = [(.74, 1.62), (.70, 1.70), (.44, 2.35), (.30, 2.75), (.27, 3.3), (.27, 5.2)]
    b.lathe(hood, 10, (hx + .02, 0, hz - .02), 'clay', .015, .31, inside=False)
    b.lathe([(a - .04, y) for a, y in hood[:4]], 10, (hx + .02, 0, hz - .02), 'coal', .015, .31, inside=True)
    b.lathe([(.70, 1.62), (.74, 1.62)], 10, (hx + .02, 0, hz - .02), 'clay', .0, .31, inside=True)
    for s in ((-.66, .62), (-.66, -.60)):
        b.plank((hx + s[0], .78, hz + s[1]), (hx + s[0] * .94, 1.68, hz + s[1] * .92), .08, .08, (1, 0, 0), 'iron')
    b.soil(lambda p, f, t: (None, 1.1 * step(.30, .02, np.hypot(p[:, 0] - hx, p[:, 2] - hz) + .10 * SOFT(p, .05)) * (np.abs(p[:, 1] - .83) < .06)), None, 'horn')      # where they glow through
    b.stop((hx, .39, hz), (.80, .39, .72))
    b.mark('embers', (hx, .85, hz), 0)
    s = Bag(3)                                                 # bellows: two boards, leather folds between, an iron nose
    for y, t in ((-.10, .10), (.12, -.10)):
        q = np.array([(-.46, .03), (-.40, .16), (-.10, .23), (.22, .17), (.34, .05), (.34, -.05), (.22, -.17), (-.10, -.23), (-.40, -.16), (-.46, -.03)])
        s.slab(q, y - .014, y + .014, 'warm', bev=.004, tilt=(-t * 1.4, 0), bottom=True)
    q = np.array([(-.38, .14), (-.10, .20), (.20, .15), (.32, .04), (.32, -.04), (.20, -.15), (-.10, -.20), (-.38, -.14)])
    q = np.concatenate([q, q[:1]])
    rows = [np.stack([q[:, 0] * k, y0 + (q[:, 0] - 0) * sl, q[:, 1] * k], 1) for k, y0, sl in ((1.0, -.09, -.13), (.86, -.05, -.07), (1.02, -.01, -.02), (.86, .04, .05), (1.0, .10, .13))]
    s.grid(np.array(rows), np.stack(np.meshgrid(np.linspace(0, 1.2, 9), np.linspace(0, .3, 5)), -1), 'leather', 0, flip=True)
    s.tube([(.30, .005, 0), (.50, .0, 0), (.62, -.01, 0)], [.045, .032, .022], 7, 'iron')
    s.plank((-.45, .15, 0), (-.74, .20, 0), .05, .035, UP, 'wood')
    b.take(s, place((hx - .05, .82, hz + 1.42), math.pi / 2))
    for sx in (-.22, .22):
        b.plank((hx - .05, 0, hz + 1.50 - sx), (hx - .05, .72, hz + 1.50 - sx), .30, .09, (0, 0, 1), 'wood', 1, .01)
    b.stop((hx - .05, .42, hz + 1.5), (.24, .42, .38))

    # ---- the stations, on ropes over a landing of straw and boards. The game hangs the real ones there
    hang = {                                                   # the middle of what hangs there (its lower edge), half its landing, turned
        'flour_table': ((-3.17, .50, -2.5), (.92, .46), 0), 'manqal': ((-.95, .52, -2.5), (.98, .40), 0), 'mortar': ((1.42, .50, -2.5), (.78, .62), 180),
    }
    for id_, x, z, y, half in (('tea', -3.62, 1.75, .92, (.27, .46)), ('pan', -3.62, -.4, .90, (.27, .42))):      # the small ones stand on a board that swings
        b.plank((x, y, z - half[1]), (x, y, z + half[1]), 2 * half[0], .05, UP, 'warm', 3, .008, -.008, .05, nick=.2)
        for s in (-1, 1):
            for q in (-1, 1):
                b.rope((x + q * half[0] * .86, y - .03, z + s * half[1] * .84), (x + q * .05, h - .12, z + s * half[1] * .5), 0, .010, 1)
            b.tube([(x - half[0] * .92, y - .035, z + s * half[1] * .84), (x + half[0] * .92, y - .035, z + s * half[1] * .84)], .016, 5, 'wood')
        b.mark('rope_' + id_, (x, y + .025, z), 90)
        b.mark('tag_' + id_, (x + half[0] + .012, y - .07, z + .02), 90)
        b.mark('price_' + id_, (x + half[0] + .01, y - .07, z - .25), 90)
        b.stop((x, y, z), (half[0], .10, half[1]))
    b.barrel((-4.12, 0, .72), .24, .66, 12, 'wood', full='straw', heap=.10, hoops=(.14, .32, .72, .88))
    b.drum((-4.12, .33, .72), .27, .33)
    for id_, (p, half, turn) in hang.items():
        p = v3(*p)
        t = math.radians(turn)
        m = place((p[0], 0, p[2]), t)
        s = Bag(int(r.integers(1e6)))
        for k in range(2):
            z = (k * 2 - 1) * half[1] * .62
            s.plank((-half[0], .05, z), (half[0], .05, z), .10, .10, UP, 'wood', 1, .012)
        n = max(3, int(round(half[0] * 2 / .24)))
        for k in range(n):
            x = -half[0] + (k + .5) * 2 * half[0] / n
            s.plank((x, .115, -half[1]), (x, .115, half[1]), 2 * half[0] / n - .012, .03, UP, ('wood', 'grey', 'dark')[k % 3], 1, 0, 0, .06, nick=.2)
        s.heap((0, .125, 0), half[0] * .86, half[1] * .84, .07, 'straw', int(r.integers(99)), 14, 3, .03)
        # the tag hangs on a stick beside it, at the hand's height
        q = v3(half[0] + .06, 0, half[1] - .05) if turn < 90 else v3(-half[0] - .06, 0, -half[1] + .05)
        s.plank(q, q + v3(.03, 1.12, 0), .045, .045, (0, 0, 1), 'wood', 2, .008, .02)
        s.tube([q + v3(.03, 1.07, .015), q + v3(.03, 1.08, .075), q + v3(.03, 1.10, .085)], .006, 4, 'iron')
        b.take(s, m)
        b.stop((p[0], .07, p[2]), (half[0], .07, half[1]), t)
        b.stop((p[0], .9, p[2]), (half[0] * .92, .8, half[1] * .92), t)
        b.mark('rope_' + id_, p, turn)
        b.mark('tag_' + id_, m[:3, :3] @ (q + v3(.03, 1.075, .078)) + m[:3, 3], 0)
        b.mark('price_' + id_, v3(p[0] + half[0] * .3, .20, p[2] + half[1] + .02), 0)
        b.mark('beam_' + id_, v3(p[0], beam - .02, p[2]), turn)
    # ---- in the middle: their own camp, carved small
    camp.table(b, (-.55, 0, -.15))
    # ---- by the gate, left: wooden bowls in stacks on half a wheel, and right: what leans and waits
    tx, tz = -3.35, d - .50
    b.lathe([(.44, .68), (.46, .70), (.45, .745), (.43, .755), (.001, .752)], 15, (tx, 0, tz), 'warm', .015)
    b.lathe([(.17, 0), (.12, .06), (.08, .20), (.09, .45), (.16, .69)], 9, (tx, 0, tz), 'wood', .03)
    b.drum((tx, .377, tz), .45, .377)
    for id_, px, pz in (('bowls', tx - .20, tz - .06), ('bowls_2', tx + .16, tz + .08)):        # the game puts the bowls there, and a tag leans on each pile
        a = math.radians(150)
        b.mark('pile_' + id_, (px, .756, pz), 0), b.mark('tag_' + id_, (px + math.sin(a) * .104, .756 + .056, pz + math.cos(a) * .104), 150)
    b.mark('price_bowls', (tx - .09, .756, tz - .27), 150), b.mark('price_bowls_2', (tx + .27, .756, tz - .13), 150)
    wheel(b, (1.22, .50, d - .16), .49, 0.)
    b.barrel((4.02, 0, d - .42), .25, .70, 13, 'wood', full=None, hoops=(.12, .30, .72, .88), open_=False)
    b.drum((4.02, .35, d - .42), .28, .35)
    b.jar((4.02, .70, d - .42), .15, .26, 'copper', 12, .75, .82)
    # ---- the wall of copper behind the seller, small to big
    x = w - .06
    # each bay between the posts has its rails at another height, so that no rail runs on behind a post
    r0 = [.235, .195, .165, .14, .12, .10, .085, .07, .055]
    for (za, zc_), low, high_, pans, spoons in (((-.28, 1.63), 1.50, 2.34, (.195, .160, .235, .125), ((.12, 's'), (.10, 'l'), (.15, 's'), (.085, 'l'), (.12, 's'))),
                                                ((1.87, 3.24), 1.62, 2.22, (.062, .085, .110, .140), ((.05, 'l'), (.06, 's'), (.07, 'l'), (.085, 's')))):
        for y in (low, high_):
            b.plank((x + .02, y, za), (x + .02, y, zc_), .085, .04, (-1, 0, 0), 'wood', 2, .006, wob=.05)
        room = (zc_ - za - .16 - 2 * sum(pans)) / (len(pans) - 1)
        z = za + .08
        for k, rr in enumerate(pans[::-1]):
            pan(b, (x - .02, low - .02, z + rr), rr, 'copper' if k % 3 != 1 else 'iron')
            z += 2 * rr + room
        z = za + .16
        for k, (rr, what) in enumerate(spoons[::-1]):
            ladle(b, (x - .02, high_ - .02, z), rr, .30 + rr, what == 's')
            z += (zc_ - za - .32) / (len(spoons) - 1)
    # high under the ridge: the pots nobody has bought yet
    for (px, py, pz), rr, hh, t in (((-1.25, 3.72, .25), .42, .52, 'copper'), ((.35, 3.95, .95), .30, .40, 'iron'), ((1.35, 3.60, -.55), .34, .36, 'copper'), ((-.35, 4.10, -.75), .22, .34, 'copper')):
        b.jar((px, py, pz), rr, hh, t, 13, .86, .92, wob=.008)
        b.lathe([(.001, .001), (rr * .62, 0)], 13, (px, py, pz), t, 0)
        for a in (.5, .5 + TAU / 3, .5 + 2 * TAU / 3):
            o = v3(math.cos(a), 0, -math.sin(a)) * rr * .92
            b.rope(v3(px, py + hh * .97, pz) + o, (px, min(roof(px) + .02, py + hh + .9), pz), 0, .009, 1)
    for at, k in (((2.30, 2.08, 1.75), 1.2), ((2.42, 2.14, -.4), 1.25), ((-2.15, 2.22, -.4), 1.35), ((-1.95, 2.30, 1.75), 1.25)):
        lantern(b, at, k, beam - at[1])
    b.lamps += [Lamp(b.marks['lamp_0'][0], 1.2), Lamp(b.marks['lamp_1'][0], 1.2), Lamp(b.marks['lamp_2'][0], 1.7), Lamp(b.marks['lamp_3'][0], 1.4), Lamp((hx - .05, 1.12, hz + .05), 1.7, .16, 'ember')]
    return b


def pan(b, at, r, tile):
    """hangs flat against the wall by its handle, one looks into it from -x"""
    at = np.asarray(at, float)
    c = at - UP * (r * 1.9 + .06)
    b.lathe([(r * .82, 0), (r, r * .30), (r - .008, r * .30), (r * .80 - .004, .008), (.001, .008)], 12, c, tile, .008, axis=(-1, 0, 0))
    b.plank(c + UP * r * .97 - v3(r * .22, 0, 0), at + v3(-.012, .03, 0), .022 + r * .08, .010, (-1, 0, 0), 'iron')


def ladle(b, at, r, long, holes):
    at = np.asarray(at, float)
    c = at - UP * long
    b.plank(c + UP * r * .5 - v3(.012, 0, 0), at + v3(-.012, .03, 0), .018, .009, (-1, 0, 0), 'iron', 2, 0, .01)
    if holes:                                                  # flat, for taking out of the fat
        b.lathe([(r, 0), (r, .010), (.001, .006)], 11, c, 'copper', .01, axis=(-1, 0, 0))
    else:
        b.lathe([(.001, 0), (r * .6, .10 * r), (r * .95, .45 * r), (r, r * .70), (r - .006, r * .70), (r * .5, .20 * r), (.001, .12 * r)], 10, c, 'copper', .01, axis=(-1, 0, 0))


def wheel(b, at, r, lean, spokes=11):
    """leans on the wall, its face to -z. An uneven number of spokes, so that none runs on into another"""
    at = np.asarray(at, float)
    n = 22
    t = np.linspace(0, TAU, n + 1)
    ring = lambda q, z: np.stack([np.cos(t) * q, np.sin(t) * q, t * 0 + z], 1) + at
    o, i = r, r - .075
    rows = np.array([ring(i, .03), ring(o, .035), ring(o, -.035), ring(i, -.03), ring(i, .03)])
    U = np.stack(np.meshgrid(t * r, [0, .07, .14, .21, .27]), -1)[..., ::-1]
    b.grid(rows[:2], U[:2], 'wood', flip=True), b.grid(rows[1:3], U[1:3], 'iron', flip=True), b.grid(rows[2:], U[2:], 'wood', flip=True)
    for k in range(spokes):
        a = TAU * (k + .3) / spokes
        q = v3(math.cos(a), math.sin(a), 0)
        b.plank(at + q * .07, at + q * (i + .01), .045, .032, (0, 0, 1), 'warm', wob=.1)
    b.lathe([(.001, -.09), (.06, -.085), (.09, -.04), (.09, .04), (.06, .06), (.001, .06)], 10, at, 'wood', .01, axis=(0, 0, 1))


def finished(make, name):
    def f(with_heaps=True):
        b = make()
        file = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'heaps_%s.json' % name)
        if with_heaps and os.path.exists(file):
            from scipy.spatial.transform import Rotation
            for h in json.load(open(file)):
                for i, q in enumerate(h['at']):
                    m = np.eye(4)
                    m[:3, :3], m[:3, 3] = Rotation.from_quat(q[3:]).as_matrix(), q[:3]
                    last = i == len(h['at']) - 1 and h['ware']
                    if last:                                   # the topmost one is a real one, the game puts it there
                        b.tops[h['kind']] = [round(float(x), 4) for x in m[:3].T.reshape(-1)]
                        b.mark('ware_' + h['kind'], q[:3])
                    else:
                        foods.into(b, h['kind'], m)
        return b
    return f


ALL = {'grocery': finished(_grocery, 'grocery'), 'butcher': finished(_butcher, 'butcher'), 'gear': finished(_gear, 'gear')}

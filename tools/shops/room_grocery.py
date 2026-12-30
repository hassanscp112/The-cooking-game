"""The grocery: pale plaster and straw, an old living tree carries half of what is sold."""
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

HOUSES['grocery'] = dict(inside=(6.4, 5.0), high=2.6, ridge=4.15, door=(-2.9, -1.4, 0, 2.35), hatch=(.5, 2.9, .9, 2.1), tree=(2.45, -1.75, .35), keeper=(1.45, 1.0, -90))


def build():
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

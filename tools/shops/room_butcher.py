"""The butcher: a cool vault of field stone, a brook runs along the counter and keeps the pots cold."""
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

HOUSES['butcher'] = dict(inside=(5.4, 4.6), high=1.95, ridge=3.05, door=(-2.3, -.8, 0, 2.35), hatch=(.2, 2.0, .9, 2.1), keeper=(.2, -1.42, 0))


def build():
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

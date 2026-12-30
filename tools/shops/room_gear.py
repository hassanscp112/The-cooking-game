"""The cooking gear barn: tall and dark, the stations hang from its beams on ropes."""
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

HOUSES['gear'] = dict(inside=(9.0, 7.0), high=3.4, ridge=5.6, door=(-2.4, .6, 0, 2.8), hatch=(1.8, 3.6, .9, 2.1), keeper=(3.55, .8, -90))


def build():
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

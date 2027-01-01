"""The trader's handcart: a low open box of planks on two beams that bend up into the shafts, two wheels with seven spokes, and a board that is pulled out behind
it when it is a shop.   python tools/art/trader.py game/trader/art
Writes trader.glb (Cart, Disc, Board), painted with game/wood/barrow.png. Metres, Y up, zero is the ground under its axle; who pulls it stands at -Z and looks to -Z.
What the game knows of it stands at the top of game/trader/handcart.gd: change both. Nothing on it may form a cross."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from planks import BEAMS, END, IRON, PLANKS, Mesh, bar, slab, unit, wheel  # noqa
from sdfkit import Glb  # noqa

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
r = np.random.default_rng(31)
glb = Glb()
glb.j['materials'] = [dict(name='Cart')]

R, AX = .430, .430                        # the wheel, and how high its axle is
WHEEL = .560                              # its middle, from the middle of the cart
BEAM = .385                               # the two long beams
Y = .505                                  # how high they lie under the box
BW, BH = .025, .031
Z0, Z1 = -.630, .760                      # the box, inside: front and back
FLOOR = .600
WIDE = .420                               # half of it, inside
HIGH, LEAN = .165, .16                    # its boards, and how much they lean out
T = .021

car = Mesh()
for e in (1, -1):
    way = [(e * BEAM, Y, Z1 + .050), (e * BEAM, Y, .05), (e * BEAM, Y, Z0), (e * (BEAM - .002), Y + .030, -.800), (e * (BEAM - .008), Y + .125, -.960),
           (e * (BEAM - .014), Y + .225, -1.120), (e * (BEAM - .018), Y + .285, -1.280), (e * (BEAM - .019), Y + .300, -1.430), (e * (BEAM - .019), Y + .300, -1.560)]
    bar(car, way, [(BW, BH, 0), (BW, BH, 0), (BW, BH, 0), (BW, BH, 0), (.0235, .0285, .1), (.0220, .0255, .35), (.0195, .0205, 1.), (.0180, .0185, 1.), (.0200, .0205, 1.)], BEAMS[0 if e > 0 else 1])
    # a leg under each shaft: when they are let down it stands on it
    hip, foot = np.array([e * (BEAM + BW + .022), Y + .020, -.700]), np.array([e * (BEAM + .050), .004, -.820])
    bar(car, [hip + np.array([0, .035, .009]), hip + (foot - hip) * .5, foot], [(.023, .028, 0), (.023, .026, 0), (.019, .021, 0)], BEAMS[1], up=(0, 0, -1), shade=.92)
    # its brace runs back to the beam
    knee = hip + (foot - hip) * .55
    bar(car, [knee, np.array([e * (BEAM + .004), Y - BH + .006, -.360])], [(.014, .019, 0)] * 2, BEAMS[0], shade=.80)
    # the block between axle and beam, and its iron
    slab(car, (e * (BEAM + BW + .004), AX - .040, -.120), (e * (BEAM + BW + .004), AX - .040, .120), (e * (BEAM + BW + .004), Y - BH + .002, .080), (e * (BEAM + BW + .004), Y - BH + .002, -.080), (e, 0, 0), 2 * BW + .008, BEAMS[0], (.2, .5), (0, 1), .85)
    x = e * (BEAM + BW + .008)
    slab(car, (x, AX - .046, -.030), (x, AX - .046, .030), (x, Y + .020, .030), (x, Y + .020, -.030), (e, 0, 0), .003, IRON, (.05, .5), (.1, .9), 1.05)
# the axle, and what holds the legs apart
bar(car, [(-WHEEL - .060, AX, 0), (WHEEL + .060, AX, 0)], [(.024, .024, .4)] * 2, BEAMS[1], shade=.72)
for e in (1, -1):                                                                 # the pin before the nave
    bar(car, [(e * (WHEEL + .100), AX, 0), (e * (WHEEL + .118), AX, 0)], [(.023, .023, 1.)] * 2, IRON, (.2, .8), 1.1, end=IRON)
bar(car, [(-BEAM - .030, .190, -.780), (BEAM + .030, .190, -.780)], [(.015, .019, 0)] * 2, BEAMS[0], shade=.80)
# three bearers over the beams. Between them and the bed the board for the counter slides in
for z in (Z0 + .060, .060, Z1 - .050):
    bar(car, [(-WIDE - .035, Y + BH + .012, z), (WIDE + .035, Y + BH + .012, z)], [(.026, .014, 0)] * 2, BEAMS[1], shade=.82)
for i in range(7):                                                                # the bed: planks all along
    a, b = -1 + i * 2 / 7, -1 + (i + 1) * 2 / 7
    h = FLOOR + r.uniform(-.0015, .0015)
    a_, b_ = a * (WIDE + .012) + .0012, b * (WIDE + .012) - .0012
    z0, z1 = Z0 - .018 + r.uniform(-.004, .004), Z1 + .018 + r.uniform(-.004, .004)
    slab(car, (a_, h, z0), (a_, h, z1), (b_, h, z1), (b_, h, z0), (0, 1, 0), T, PLANKS[(i * 2 + 1) % 6], (0, 1) if i % 2 else (1, 0), shade=r.uniform(.80, .94), back=.55)


def wall(lo0, lo1, hi0, hi1, out, first, cut=(0., .52, 1.)):
    """boards one over the other between these corners, on the inside"""
    w = unit(out)
    for k in range(len(cut) - 1):
        o = w * (T + (.0018 if k % 2 else 0.))
        s, t = cut[k] + (.004 if k else 0), cut[k + 1] - .004
        q = [lo0 + (hi0 - lo0) * s, lo1 + (hi1 - lo1) * s, lo1 + (hi1 - lo1) * t, lo0 + (hi0 - lo0) * t]
        slab(car, *[p + o for p in q], w, T, PLANKS[(first + k) % 6], (0, 1) if (first + k) % 2 else (1, 0), shade=r.uniform(.94, 1.04), back=.84)


P = lambda e, z, h: np.array([e * (WIDE + LEAN * h), FLOOR + h, z + (np.sign(z) * LEAN * .5 * h)])
for e in (1, -1):
    a, b, A, B = P(e, Z0, 0), P(e, Z1, 0), P(e, Z0, HIGH), P(e, Z1, HIGH)
    n = np.cross(b - a, A - a)
    n *= np.sign(n[0]) * e
    far = (b - a) * .020
    wall(a - far, b + far, A - far, B + far, n, 0 if e > 0 else 3)
    n = unit(n)
    for t in (.040, .960):                                                        # the posts at its ends go down to the bearer
        p0, p1 = a + (b - a) * t, A + (B - A) * t
        w = unit(p1 - p0)
        s_ = np.cross(n, w)
        lo, hi = p0 - w * .050 + n * (T + .0190), p1 + w * .022 + n * (T + .0190)
        slab(car, lo - s_ * .022, hi - s_ * .022, hi + s_ * .022, lo + s_ * .022, n, .017, BEAMS[0], (.1, .45), (0, 1), .90)
for z, first in ((Z0, 1), (Z1, 4)):
    a, b, A, B = P(-1, z, 0), P(1, z, 0), P(-1, z, HIGH * (1. if z < 0 else .62)), P(1, z, HIGH * (1. if z < 0 else .62))      # the back one is lower: there one buys
    n = np.cross(b - a, A - a)
    n *= np.sign(n[2]) * np.sign(z)
    wall(a, b, A, B, n, first, (0., .52, 1.) if z < 0 else (0., 1.))
    n = unit(n)
    for e in (1, -1):                                                             # iron round the corners, along the boards
        for h in (.045, .125) if z < 0 else (.050,):
            c = P(e, z, h)
            w = unit(A - a)
            s_ = np.array([e, 0, 0.])
            q = c + n * (T + .0045) + s_ * .030
            slab(car, q - s_ * .110 - w * .012, q - w * .012, q + w * .012, q - s_ * .110 + w * .012, n, .003, IRON, (.05, .8), (.55, .85), 1.1)
            slab(car, q - w * .012, q - w * .012 - n * .040, q + w * .012 - n * .040, q + w * .012, s_, .003, IRON, (.05, .3), (.55, .85), 1.0)
car.put(glb, 'Cart')

disc = Mesh()
wheel(disc, R - .002, .066, .028, 7, 28, (.098, .062))
disc.put(glb, 'Disc')

board = Mesh()                                                                    # the counter: zero is the middle of its top
for i in range(4):
    x0, x1 = -.340 + .170 * i + .0015, -.340 + .170 * (i + 1) - .0015
    h = [0, -.001, .0005, -.0005][i]
    slab(board, (x0, h, -.270), (x0, h, .262), (x1, h, .262), (x1, h, -.270), (0, 1, 0), .017, PLANKS[(i * 2) % 6], (.1, .9) if i % 2 else (.9, .1), shade=.98 - .03 * (i % 3), back=.6)
bar(board, [(-.345, -.006, .274), (.345, -.006, .274)], [(.012, .015, 0)] * 2, BEAMS[0], shade=.95)      # a worn strip across its front edge
bar(board, [(-.300, -.027, .190), (.300, -.027, .190)], [(.018, .010, 0)] * 2, BEAMS[1], shade=.7)
board.put(glb, 'Board')
glb.save(os.path.join(OUT, 'trader.glb'))

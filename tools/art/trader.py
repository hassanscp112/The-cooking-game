"""The two carts with goods, after Hassan's picture of 2027-01-01: open boxes in rows, each tilted towards whoever buys, on a low frame of beams with one pair of
spoked wheels.   python tools/art/trader.py SCANS_DIR game/trader/art
  Small, Disc_small      the trader's: two rows of five, two long shafts somebody walks between, legs, and planks behind for the scale
  Foot, Scale             that scale: a beam on a foot, a brass plate for the goods and a little brass bowl for the coins. Zero of Scale is where it turns
  Big, Disc_big          the farmer's: two tiers on each side, seven boxes long, two shafts for a horse
(Not "Small_Wheel": the engine makes a wheel of its own out of everything called so.)
Writes trader.glb, painted with game/wood/barrow.png, and brass.png for the scale's plates. Metres, Y up. Zero is the ground under the axle, and -Z is where it goes.
The boxes are the game's own crates (Pantry._box) and what is in them is real. Where they stand and all other measures stand at the top of game/trader/goods_cart.gd
too: change both. Nothing on it may form a cross: an uneven number of spokes, and no post over a beam."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans  # noqa
from planks import BEAMS, END, IRON, PLANKS, Mesh, bar, slab, unit, wheel  # noqa
from sdfkit import Glb  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
r = np.random.default_rng(31)
glb = Glb()
glb.j['materials'] = [dict(name='Cart')]
BOX = .190                                # half a box, across the cart
NEXT = .325                               # from one to the next along it
T = .016


def shelf(m, e, cx, y, tilt, z0, z1, first):
    """what a row of boxes stands on: boards all along, tilted. e: to which side it is low"""
    at = lambda s: (e * (cx + s * math.cos(tilt)), y - s * math.sin(tilt))
    up = (e * math.sin(tilt), math.cos(tilt), 0)
    for k in range(3):
        a, b = at(-BOX - .006 + (2 * BOX + .012) * k / 3 + .002), at(-BOX - .006 + (2 * BOX + .012) * (k + 1) / 3 - .002)
        slab(m, (*a, z0), (*a, z1), (*b, z1), (*b, z0), up, T, PLANKS[(first + k) % 6], (0, 1) if k % 2 else (1, 0), shade=r.uniform(.74, .86), back=.6)


def ends(m, poly, z, out, first, cuts):
    """the board that closes the steps at an end: upright boards side by side, cut along the slope. poly: height over x"""
    for k in range(len(cuts) - 1):
        a, b = cuts[k] + .0016, cuts[k + 1] - .0016
        lo = poly[0]
        slab(m, (a, lo, z), (b, lo, z), (b, poly[1](b), z), (a, poly[1](a), z), (0, 0, out), T, PLANKS[(first + k) % 6], (.2, .5), (0, 1), shade=r.uniform(.90, 1.02), back=.8)


def board(m, p, q, high, out, which, shade=1.):
    """a board on its edge from p to q"""
    p, q = np.array(p, float), np.array(q, float)
    slab(m, p, q, q + (0, high, 0), p + (0, high, 0), out, T, PLANKS[which % 6], (0, 1), shade=shade)


def strap(m, x, y0, y1, z, e):
    slab(m, (x, y0, z - .016), (x, y0, z + .016), (x, y1, z + .016), (x, y1, z - .016), (e, 0, 0), .003, IRON, (.05, .5), (.1, .9), 1.05)


# ------------------------------------------------------------------ the small one
R, WHEEL = .330, .475
BEAM, Y = .385, .545
Z0, ZM, Z1 = -1.405, .250, .985           # the front of the boxes, where they end, and the end of the planks behind
BED = .585
TILT, ROWS = .20, [(.205, .632), (-.195, .767)]      # seen from the side it is low to (that is -X): how far out, and how high the middle of a box stands
m = Mesh()
for e in (1, -1):
    way = [(e * BEAM, Y, Z1 - .01), (e * BEAM, Y, -.2), (e * BEAM, Y, Z0), (e * .380, Y + .030, -1.560), (e * .366, Y + .100, -1.740), (e * .350, Y + .175, -1.910),
           (e * .338, Y + .228, -2.060), (e * .333, Y + .252, -2.190), (e * .331, Y + .258, -2.300), (e * .331, Y + .258, -2.380)]
    bar(m, way, [(.024, .030, 0)] * 3 + [(.023, .028, .1), (.0215, .0255, .3), (.0200, .0225, .7), (.0185, .0195, 1.), (.0175, .0180, 1.), (.0178, .0182, 1.), (.0200, .0205, 1.)], BEAMS[0 if e > 0 else 1])
    hip, foot = np.array([e * (BEAM + .045), Y + .012, -1.190]), np.array([e * (BEAM + .075), .004, -1.285])      # legs, and their braces of iron
    bar(m, [hip + np.array([0, .030, .005]), hip + (foot - hip) * .5, foot], [(.020, .025, 0), (.019, .023, 0), (.016, .018, 0)], BEAMS[1], up=(0, 0, -1), shade=.95)
    knee = hip + (foot - hip) * .60
    bar(m, [knee + (0, 0, .018), (knee + np.array([e * (BEAM + .016), Y - .026, -.800])) / 2 + (0, -.012, 0), np.array([e * (BEAM + .016), Y - .026, -.800])], [(.007, .009, .6)] * 3, IRON, (.1, .5), 1.05, end=IRON)
    slab(m, (e * (BEAM + .026), R - .034, -.085), (e * (BEAM + .026), R - .034, .085), (e * (BEAM + .026), Y - .026, .125), (e * (BEAM + .026), Y - .026, -.125), (e, 0, 0), .052, BEAMS[0], (.2, .5), (0, 1), .88)
    strap(m, e * (BEAM + .029), R - .042, Y + .024, 0, e)
    bar(m, [(e * (WHEEL + .072), R, 0), (e * (WHEEL + .090), R, 0)], [(.019, .019, 1.)] * 2, IRON, (.2, .8), 1.1, end=IRON)      # the pin before the nave
bar(m, [(-WHEEL - .050, R, 0), (WHEEL + .050, R, 0)], [(.019, .019, .4)] * 2, BEAMS[1], shade=.72)
bar(m, [(-BEAM - .055, .175, -1.262), (BEAM + .055, .175, -1.262)], [(.012, .016, 0)] * 2, BEAMS[0], shade=.80)
for z in (Z0 + .05, -.62, ZM - .04, Z1 - .09):                                     # bearers between the beams
    bar(m, [(-BEAM, BED - .034, z), (BEAM, BED - .034, z)], [(.024, .018, 0)] * 2, BEAMS[1], shade=.72)
for (cx, y), first in zip(ROWS, (0, 3)):
    shelf(m, -1, cx, y, TILT, Z0 + .004, ZM - .004, first)
low = lambda s: ROWS[0][1] - (-s - ROWS[0][0]) * math.tan(TILT) + .024 if s < -.002 else ROWS[1][1] + (s + ROWS[1][0]) * math.tan(TILT) + .024      # the slope over x, and a lip
for z, out, first in ((Z0, -1, 1), (ZM, 1, 4)):
    ends(m, (BED - .020, low), z, out, first, (-.404, -.262, -.130, -.002))
    ends(m, (BED - .020, low), z, out, first + 1, (-.002, .130, .264, .396))
board(m, (-.404, .520, Z0 - .010), (-.404, .520, ZM + .010), .078, (-1, 0, 0), 2, 1.04)      # along its sides
board(m, (.398, .520, Z0 - .010), (.398, .520, ZM + .010), .150, (1, 0, 0), 5)
board(m, (.400, .673, Z0 - .010), (.400, .673, ZM + .010), .150, (1, 0, 0), 3, .97)
board(m, (-.003, .640, Z0 + .002), (-.003, .640, ZM - .002), .094, (-1, 0, 0), 0, .92)      # the step between the two rows
for e in (-1, 1):
    for z in (Z0 + .07, ZM - .07):
        strap(m, e * .4075 if e < 0 else .4045, .532, .590 if e < 0 else .800, z, e)
n = 6
for i in range(n):                                                                # the planks behind, across, sawn off as they came
    a, b = ZM + .020 + (Z1 - ZM - .020) * i / n + .002, ZM + .020 + (Z1 - ZM - .020) * (i + 1) / n - .002
    w0, w1, h = .415 + r.uniform(-.016, .016), .415 + r.uniform(-.016, .016), .600 + r.uniform(-.0012, .0012)
    slab(m, (-w0, h, b), (w1, h, b), (w1, h, a), (-w0, h, a), (0, 1, 0), .020, PLANKS[(i * 2 + 1) % 6], (0, 1) if i % 2 else (1, 0), shade=r.uniform(.92, 1.04), back=.6)
m.put(glb, 'Small')
d = Mesh()
wheel(d, R - .002, .050, .022, 9, 30, (.075, .050))
d.put(glb, 'Disc_small')

# ------------------------------------------------------------------ its scale. The beam lies over the post: a T, and nothing stands up over it
f = Mesh()
slab(f, (-.075, .020, .070), (.075, .020, .070), (.075, .020, -.070), (-.075, .020, -.070), (0, 1, 0), .020, PLANKS[2], (.1, .4), shade=1.05)
for e in (1, -1):
    slab(f, (e * .030, .020, -.032), (e * .030, .020, .032), (e * .030, .098, .016), (e * .030, .098, -.016), (e, 0, 0), .012, PLANKS[4], (.5, .8), shade=.95)
f.put(glb, 'Foot')
s = Mesh()
PLATE, BOWL = -.190, .205                                                          # along the beam from where it turns
bar(s, [(0, -.012, PLATE - .03), (0, -.011, PLATE + .165), (0, .004, PLATE + .172), (0, .006, 0), (0, .004, BOWL - .082), (0, -.011, BOWL - .075), (0, -.012, BOWL + .02)], [(.010, .007, .3), (.012, .008, .2), (.014, .012, .2), (.016, .015, .1), (.014, .012, .2), (.012, .008, .2), (.010, .007, .3)], BEAMS[0], shade=1.05)
s.put(glb, 'Scale')


def dish(m, z, y, prof, sides=18, shade=1.0):
    """prof: (radius, height) from the middle inside over the rim to the middle below"""
    wide = max(q[0] for q in prof)
    for (r0, h0), (r1, h1) in zip(prof, prof[1:]):
        for k in range(sides):
            a, b = 2 * math.pi * k / sides, 2 * math.pi * (k + 1) / sides
            p = [(r0 * math.cos(a), y + h0, z + r0 * math.sin(a)), (r1 * math.cos(a), y + h1, z + r1 * math.sin(a)), (r1 * math.cos(b), y + h1, z + r1 * math.sin(b)), (r0 * math.cos(b), y + h0, z + r0 * math.sin(b))]
            c = (a + b) / 2
            n_ = np.array([(h0 - h1) * math.cos(c), r1 - r0, (h0 - h1) * math.sin(c)])
            away = n_ if np.linalg.norm(n_) > 1e-9 else np.array([0, 1., 0])
            uv = [(q[0] * .49 / wide + .5, (q[2] - z) * .49 / wide + .5) for q in p]      # the whole picture once over it
            sh = [shade * (.82 if r_ < .03 else 1.) for r_ in (r0, r1, r1, r0)]
            m.face(p, uv, sh, away)


b = Mesh()
dish(b, PLATE, .010, [(0, .004), (.150, .004), (.166, .009), (.172, .014), (.176, .012), (.168, .003), (.150, -.002), (0, -.002)])
dish(b, BOWL, .010, [(0, .004), (.046, .004), (.068, .014), (.082, .034), (.086, .033), (.072, .010), (.048, -.002), (0, -.002)])
b.put(glb, 'Brass')
K = 96
brass = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'brass_dull')), .80, .50, (1.14, .96, .70)), K)
gx, gz = np.meshgrid((np.arange(K) + .5) / K * 2 - 1, (np.arange(K) + .5) / K * 2 - 1)
far, round_ = np.hypot(gx, gz), np.arctan2(gz, gx)                                 # beaten round and round from the middle, worn bright at the rim, dark in the groove before it
dents = np.cos(round_ * np.maximum(6, np.round(far * 9) * 6) + np.round(far * 9) * 1.7) * np.cos((far * 9 - np.round(far * 9)) * math.pi)
shine = np.exp(-((np.abs(np.angle(np.exp(1j * (round_ + 2.2)))) / .55) ** 2)) * np.exp(-((far - .55) / .22) ** 2)      # where the sky lies in it
light = .84 + .06 * dents + .55 * shine + .34 * np.exp(-((far - .965) / .030) ** 2) - .26 * np.exp(-((far - .865) / .035) ** 2) - .10 * np.exp(-(far / .22) ** 2)
Image.fromarray((np.clip((.25 * brass + .75 * brass.mean((0, 1))) * light[..., None] * 1.25, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'brass.png'))

# ------------------------------------------------------------------ the big one
R, WHEEL = .560, .835
BEAM, Y = .470, .690
Z0, Z1 = -1.165, 1.165
BED = .735
TILT, ROWS = .28, [(.545, .800), (.178, .980)]
m = Mesh()
for e in (1, -1):
    bar(m, [(e * BEAM, Y, Z1 + .06), (e * BEAM, Y, 0), (e * BEAM, Y, Z0 - .02), (e * (BEAM - .012), Y + .030, -1.42), (e * (BEAM - .040), Y + .130, -1.75), (e * (BEAM - .060), Y + .225, -2.15),
            (e * (BEAM - .066), Y + .280, -2.60), (e * (BEAM - .066), Y + .298, -3.00), (e * (BEAM - .060), Y + .300, -3.16)],
        [(.034, .040, 0)] * 3 + [(.033, .038, .1), (.031, .035, .4), (.029, .032, .7), (.027, .029, 1.), (.0255, .027, 1.), (.0265, .028, 1.)], BEAMS[0 if e > 0 else 1])
    for z in (-3.055, -2.915):                                                    # iron round the shaft: between them the collar's strap lies
        bar(m, [(e * (BEAM - .0655), Y + .299, z - .012), (e * (BEAM - .0655), Y + .299, z + .012)], [(.0285, .030, 1.)] * 2, IRON, (.1, .9), 1.1, end=IRON)
    slab(m, (e * (WHEEL - .135), R - .060, -.150), (e * (WHEEL - .135), R - .060, .150), (e * (WHEEL - .135), BED - .020, .210), (e * (WHEEL - .135), BED - .020, -.210), (e, 0, 0), .090, BEAMS[0], (.1, .5), (0, 1), .85)
    strap(m, e * (WHEEL - .131), R - .066, BED - .014, 0, e)
    bar(m, [(e * (WHEEL + .108), R, 0), (e * (WHEEL + .130), R, 0)], [(.027, .027, 1.)] * 2, IRON, (.2, .8), 1.1, end=IRON)
    for (cx, y), first in zip(ROWS, (0, 3)):
        shelf(m, e, cx, y, TILT, Z0 + .004, Z1 - .004, first)
    lo = lambda x: ROWS[0][1] - (abs(x) - ROWS[0][0]) * math.tan(TILT) + .028 if abs(x) > .3615 else ROWS[1][1] - (abs(x) - ROWS[1][0]) * math.tan(TILT) + .028
    for z, out, first in ((Z0, -1, 1), (Z1, 1, 4)):
        c1, c2 = (.3625, .490, .615, .738), (0, .120, .242, .3605)
        for c in (c1, c2):
            ends(m, (BED - .040, lo), z, out, first, sorted(e * q for q in c))
            first += 2
    board(m, (e * .738, BED - .050, Z0 - .010), (e * .738, BED - .050, Z1 + .010), .084, (e, 0, 0), 2 if e > 0 else 5, 1.03)
    board(m, (e * .362, .835, Z0 + .002), (e * .362, .835, Z1 - .002), .116, (e, 0, 0), 1, .92)
    for z in (Z0 + .09, -.40, .40, Z1 - .09):
        strap(m, e * .7415, BED - .040, BED + .024, z, e)
bar(m, [(-WHEEL - .080, R, 0), (WHEEL + .080, R, 0)], [(.030, .030, .4)] * 2, BEAMS[1], shade=.70)
for z in (Z0 + .07, -.55, .55, Z1 - .07):
    bar(m, [(-.725, BED - .034, z), (.725, BED - .034, z)], [(.034, .022, 0)] * 2, BEAMS[1], shade=.74)
for i in range(8):                                                                # its bed: one sees it from behind and from below
    a_, b_ = -.72 + 1.44 * i / 8 + .002, -.72 + 1.44 * (i + 1) / 8 - .002
    slab(m, (a_, BED, Z0), (a_, BED, Z1), (b_, BED, Z1), (b_, BED, Z0), (0, 1, 0), .018, PLANKS[(i * 2 + 1) % 6], (0, 1) if i % 2 else (1, 0), shade=.7, back=.7)
bar(m, [(-.720, BED + .034, Z0 - .050), (.720, BED + .034, Z0 - .050)], [(.030, .024, 0)] * 2, BEAMS[0], shade=.95)      # across its front
m.put(glb, 'Big')
d = Mesh()
wheel(d, R - .002, .066, .030, 9, 36, (.110, .078))
d.put(glb, 'Disc_big')
glb.save(os.path.join(OUT, 'trader.glb'))

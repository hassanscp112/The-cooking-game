"""Everything that stands at the rice and dolma table:   python tools/dolma/make.py TILES_DIR game/dolma/kit
Sack, scoop, washing bowl, wide pot with its cloth lid, tray, weight, turner, dish, rolling board, basket, cup, plate and the clay stove.
Made in the cart's workshop (tools/table/shop.py). Blender's -y is the cook's side (+z in the game)."""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'table'))
import shop
from cartlib import RNG, Part, ngon, rect, unit, v3
from mathutils import Vector, noise
import scene as S

S.reset()
RNG.seed(23)
X, Y, Z = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)
parts = []


def new(name, x):
    p = Part(name, (x, 0, 0), 'Kit')
    p.at = v3(x, 0, 0)
    parts.append(p)
    return p


def skin(p, fn, nu, prof, mat, uv=None, smooth=True, cut=None, tone=.5):
    """a closed skin round the upright axis: fn(angle, k) -> point, k counts the rows. cut(i, k): leave this cell out"""
    V, F, UV = [], [], []
    for k in range(prof):
        for i in range(nu):
            V.append(p.at + v3(*fn(2 * math.pi * i / nu, k)))
    for k in range(prof - 1):
        for i in range(nu):
            if cut and cut(i, k):
                continue
            j = (i + 1) % nu
            q = [k * nu + i, k * nu + j, (k + 1) * nu + j, (k + 1) * nu + i]
            keep = [n for n in range(4) if np.linalg.norm(V[q[n]] - V[q[(n + 1) % 4]]) > 1e-6]
            if len(keep) < 3:
                continue
            c = [(i, k), (i + 1, k), (i + 1, k + 1), (i, k + 1)]
            F.append([q[n] for n in keep])
            UV.append([(c[n][0] / nu * .8, c[n][1] * .03) if uv is None else uv(*c[n]) for n in keep])
    p.add(V, F, UV, mat, None, smooth, RNG.random(), tone)


def n3(a, b, c, s=0.):
    return noise.noise(Vector((a + s, b - s, c + 2 * s)))


# ---------------------------------------------------------------- a sack of rice, its rim rolled down
p = new('Rice_Sack', 0)
prof = [(0, .002), (.090, 0), (.122, .010), (.142, .050), (.148, .105), (.141, .160), (.128, .205), (.119, .232), (.128, .226), (.143, .232), (.149, .248), (.141, .264), (.125, .268), (.112, .260), (.108, .240), (.110, .200), (.113, .150), (.108, .096), (0, .096)]


def sack(a, k):
    r, h = prof[k]
    out = k < 8
    roll = 8 <= k <= 13
    fold = math.cos(13 * a + 2 * math.sin(3 * a)) * (.0035 if out and h > .12 else .0045 if roll else .002)
    b = n3(2.2 * math.cos(a), 2.2 * math.sin(a), h * 9) * (.012 if out else .006)
    r = max(0, r + (fold + b if r > .02 else 0))
    sag = .008 * math.sin(a * 2 + 1) + .006 * math.sin(3 * a) if (k > 6 and k < 15) else 0
    if out and h < .02:
        r *= 1 + .03 * math.sin(4 * a + 1)
    return r * math.cos(a) * 1.03, r * math.sin(a) * .97, h + sag


skin(p, sack, 34, len(prof), 'burlap')
for a in (.5, .56):                                       # a cord hangs from it
    pass

# ---------------------------------------------------------------- the wooden scoop
p = new('Rice_Scoop', .5)
prof = [(0, 0), (.022, 0), (.043, .010), (.056, .030), (.061, .056), (.0605, .0595), (.056, .058), (.051, .034), (.039, .016), (.020, .0075), (0, .0065)]
p.lathe(prof, 26, p.at, Z, 'bowl', True, seed=.3, grain='planar')
p.sweep([p.at + v3(0, -.050, .034), p.at + v3(0, -.085, .046), p.at + v3(0, -.135, .057), p.at + v3(0, -.190, .066), p.at + v3(0, -.215, .069)], ngon(.0125, 8, 1.08, .86), Z, 'bowl',
        scale=lambda t: (1.15 - .35 * math.sin(math.pi * min(1, t * 1.25)) + .10 * t, 1.05 - .22 * math.sin(math.pi * min(1, t * 1.25))), smooth=True, cap=.004, seed=.3)

# ---------------------------------------------------------------- the wide clay bowl: rice is washed in it, filling is mixed in it
p = new('Wash_Bowl', 1)
prof = [(0, 0), (.080, 0), (.084, .010), (.080, .014), (.128, .032), (.163, .070), (.176, .100), (.183, .104), (.183, .114), (.175, .117), (.166, .110), (.153, .076), (.122, .040), (.074, .0185), (0, .0165)]
p.lathe(prof, 40, p.at, Z, 'clay', True, seed=.62, grain='round')

# ---------------------------------------------------------------- the wide pot, straight sides, and its lid tied into a cloth
p = new('Wide_Pot', 2)
prof = [(0, 0), (.150, 0), (.164, .005), (.169, .018), (.170, .090), (.170, .158), (.174, .164), (.183, .167), (.184, .173), (.176, .176), (.163, .172), (.1605, .160), (.1595, .090), (.158, .022), (.150, .0115), (0, .010)]
p.lathe(prof[:11], 44, p.at, Z, 'sooty', True, seed=.7)            # black from the fire outside, tinned inside
p.lathe(prof[10:], 44, p.at, Z, 'tin', True, seed=.7)
p.lathe([(.1685, .118), (.1735, .121), (.1735, .129), (.1685, .132)], 44, p.at, Z, 'brass', True)
for s in (-1, 1):
    a = p.at
    p.sweep([a + v3(s * .165, -.052, .100), a + v3(s * .200, -.050, .108), a + v3(s * .220, -.026, .113), a + v3(s * .220, .026, .113), a + v3(s * .200, .050, .108), a + v3(s * .165, .052, .100)], ngon(.0082, 6), Z, 'brass', smooth=True, cap=.001)
    for yy in (-.052, .052):
        p.lathe([(.017, 0), (.013, .006), (0, .009)], 8, a + v3(s * .166, yy, .100), X * s, 'brass', True)

p = new('Cloth_Lid', 3)


def lid(a, k):
    # rows: under, over the rim, up the dome, gathered at the top, a bun
    prof = [(0, .001), (.150, .001), (.168, -.012), (.180, -.010), (.187, .004), (.184, .016), (.168, .024), (.135, .040), (.095, .055), (.055, .066), (.030, .072), (.020, .078), (.022, .086), (.034, .094), (.038, .106), (.030, .118), (.014, .124), (0, .122)]
    r, h = prof[k]
    f = math.cos(16 * a + 1.5 * math.sin(2 * a))
    if 3 <= k <= 10:
        r += f * (.0035 if k < 7 else .0045 * (r / .10 + .15))
        h += f * .0022 * (1 if k > 5 else .5) + (.004 * math.sin(3 * a + 1) if k in (3, 4) else 0)
    if 11 <= k <= 16:
        r *= 1 + .16 * math.cos(5 * a + k * .5) + .06 * math.cos(9 * a)
        h += .003 * math.sin(3 * a + .6)
    return r * math.cos(a), r * math.sin(a), h


skin(p, lid, 42, 18, 'linen')
p.ring(p.at + v3(0, 0, .0785), Z, .0215, .0042, 16, 5, 'rope')

# ---------------------------------------------------------------- the big tray
p = new('Big_Tray', 4)
prof = [(0, .001), (.225, 0), (.236, .002), (.262, .020), (.274, .026), (.278, .029), (.275, .032), (.262, .0265), (.234, .0075), (.222, .0055), (.219, .0070), (.210, .0070), (.207, .0052), (0, .0050)]
p.lathe(prof[:7], 52, p.at, Z, 'copper', True, seed=.21)
p.lathe(prof[6:], 52, p.at, Z, 'tin', True, seed=.21, grain='planar')     # tinned: food shines on it, and nobody takes it for the pot

# ---------------------------------------------------------------- a plate that keeps everything down in the pot
p = new('Weight', 5)
p.lathe([(0, 0), (.132, 0), (.138, .004), (.138, .012), (.133, .016), (.060, .0165), (.057, .020), (.057, .026), (.050, .0275), (.044, .025), (.040, .0175), (0, .0165)], 34, p.at, Z, 'clay', True, seed=.33, grain='round')

# ---------------------------------------------------------------- the turner: a flat round spoon with holes
p = new('Turner', 6)
p.lathe([(0, 0), (.046, .0008), (.057, .0052), (.0585, .0068), (.0565, .0070), (.045, .0028), (0, .0020)], 26, p.at, Z, 'tool', True, seed=.5, grain='planar')
for r, n in ((.0, 1), (.019, 6), (.037, 11)):             # the holes, dark
    for i in range(n):
        a = 2 * math.pi * i / n + r * 40
        p.lathe([(.0034, .0002), (0, .0002)], 6, p.at + v3(r * math.cos(a), r * math.sin(a), .0024 + (.0006 if r > .03 else 0)), Z, 'soot', False)
p.sweep([p.at + v3(0, -.050, .006), p.at + v3(0, -.075, .018), p.at + v3(0, -.120, .038), p.at + v3(0, -.200, .070), p.at + v3(0, -.255, .092)], rect(.013, .005, .0015), Z, 'tool', cap=.001)
p.sweep([p.at + v3(0, -.215, .076), p.at + v3(0, -.260, .094), p.at + v3(0, -.325, .120), p.at + v3(0, -.345, .128)], ngon(.0125, 8), Z, 'dark', scale=lambda t: (.92 + .22 * math.sin(math.pi * t), .92 + .22 * math.sin(math.pi * t)), smooth=True, cap=.004)

# ---------------------------------------------------------------- a flat dish: leaves lie in it, or ribs
p = new('Dish', 7)
p.lathe([(0, 0), (.080, 0), (.086, .006), (.112, .020), (.126, .034), (.131, .036), (.130, .041), (.123, .040), (.108, .026), (.080, .0125), (0, .0115)], 34, p.at, Z, 'jug', True, seed=.82, grain='round')

# ---------------------------------------------------------------- the board the leaves are rolled on
p = new('Roll_Board', 8)
W, D, r = .335, .135, .022
out = []
for (qx, qy, a0) in ((W - r, D - r, 0), (-W + r, D - r, math.pi / 2), (-W + r, -D + r, math.pi), (W - r, -D + r, 1.5 * math.pi)):
    out += [(qx + r * math.cos(a0 + t * math.pi / 2), qy + r * math.sin(a0 + t * math.pi / 2)) for t in (0, .5, 1)]
p.prism(out, .022, p.at + v3(0, 0, .011), X, Y, 'board', .004, seed=.27)

# ---------------------------------------------------------------- a flat basket for vegetables
p = new('Flat_Basket', 9)
p.lathe([(0, .003), (.120, .003), (.124, .008), (0, .010)], 34, p.at, Z, 'straw', True, grain='round')
for i in range(4):
    r = .125 + .010 * i + .003 * math.sin(i)
    p.sweep([p.at + v3(math.cos(a) * r, math.sin(a) * r, .013 + i * .0165) for a in np.linspace(0, 2 * math.pi, 34, endpoint=False)], ngon(.0105 if i < 3 else .0125, 6), Z, 'straw', closed=True, smooth=True, cap=0, tone=RNG.random())

# ---------------------------------------------------------------- a small copper cup: saffron water, oil
p = new('Cup', 10)
p.lathe([(0, 0), (.026, 0), (.029, .004), (.035, .030), (.037, .055), (.0395, .057), (.0385, .060), (.0345, .056), (.0325, .030), (.026, .0065), (0, .005)], 22, p.at, Z, 'copper', True, seed=.12)

# ---------------------------------------------------------------- a plate
p = new('Plate', 11)
p.lathe([(0, 0), (.052, 0), (.056, .005), (.090, .011), (.112, .021), (.1155, .024), (.113, .0265), (.088, .0165), (.058, .0105), (0, .0095)], 32, p.at, Z, 'bowl', True, seed=.44, grain='planar')

# ---------------------------------------------------------------- the clay stove: a round body, a mouth for the wood, a hole for the pot
p = new('Stove', 12)
HI, N = .64, 40
mouth = lambda a: abs((a + math.pi / 2 + math.pi) % (2 * math.pi) - math.pi)        # angle away from the cook's side
hs = [0, .03, .075, .115, .15, .19, .235, .285, .33, .36, .42, .49, .55, .60, .63, .64, .636, .62, .55, .42, .36, .33, .285, .235, .19, .15, .115, .10]
rs = [.232, .232, .226, .222, .220, .218, .216, .214, .212, .211, .208, .206, .206, .212, .210, .198, .150, .142, .150, .160, .163, .165, .166, .168, .170, .170, .170, .170]
WIDE = .44


def wall(a, k):
    r, h = rs[k], hs[k]
    m = mouth(a)
    b = n3(1.7 * math.cos(a), 1.7 * math.sin(a), h * 5, 3.) * .010 if 0 < k < 16 else 0
    if k < 14 and .10 < h < .40 and WIDE * .6 < m < .85:  # a lip round the mouth
        b += .010 * max(0, 1 - abs(m - WIDE - .10) / .16)
    if 0.33 < h < .43 and m < .75 and k < 14:
        b += .010
    return (r + b) * math.cos(a), (r + b) * math.sin(a), h


def hole(i, k):
    a = 2 * math.pi * (i + .5) / N
    h = (hs[k] + hs[k + 1]) / 2
    return mouth(a) < WIDE and .115 < h < (.36 if mouth(a) < .30 else .33)


skin(p, wall, N, len(hs), 'clay', uv=lambda i, k: (i / N * 1.3, sum(math.dist((rs[q], hs[q]), (rs[q + 1], hs[q + 1])) for q in range(k))), cut=hole)
# the reveal of the mouth: from the outside of the wall to its inside
cells = {(i, k) for k in range(15) for i in range(N) if hole(i, k)}
back = {hs[k]: k for k in range(17, len(hs))}
V, F, UV = [], [], []


def quad(a, b, c, d):
    o = len(V)
    V.extend([p.at + v3(*q) for q in (a, b, c, d)])
    F.append([o, o + 1, o + 2, o + 3]); UV.append([(0, 0), (.05, 0), (.05, .05), (0, .05)])


def two(i, k):
    a = 2 * math.pi * i / N
    return wall(a, k), wall(a, back[hs[k]])


for (i, k) in cells:
    if (i - 1) % N not in {c[0] for c in cells if c[1] == k}:
        (a, b), (c, d) = two(i, k), two(i, k + 1); quad(a, b, d, c)
    if (i + 1) % N not in {c[0] for c in cells if c[1] == k}:
        (a, b), (c, d) = two(i + 1, k), two(i + 1, k + 1); quad(b, a, c, d)
    if (i, k - 1) not in cells:
        (a, b), (c, d) = two(i, k), two(i + 1, k); quad(b, a, c, d)
    if (i, k + 1) not in cells:
        (a, b), (c, d) = two(i, k + 1), two(i + 1, k + 1); quad(a, b, d, c)
p.add(V, F, UV, 'clay', None, False, .5)
p.lathe([(.172, .10), (0, .10)][::-1], N, p.at, Z, 'soot', True)                      # its floor
for i in range(3):                                       # three lugs carry the pot
    a = 2 * math.pi * i / 3 + math.pi / 2
    d = v3(math.cos(a), math.sin(a), 0)
    p.sweep([p.at + d * .118 + Z * (HI + .010), p.at + d * .200 + Z * (HI + .010)], [(-.026, -.022), (.026, -.022), (.022, .006), (.012, .013), (-.012, .013), (-.022, .006)], Z, 'clay', cap=.005, smooth=True)

p = new('Stove_Door', 13)                                 # an iron plate that slides up and down before the mouth; its middle is the mouth's middle
R = .236
arc = lambda u, h: (R * math.cos(-math.pi / 2 + u), R * math.sin(-math.pi / 2 + u), h)
V, F, UV = [], [], []
nu, hh = 10, (-.125, .125)
p.cloth(lambda a, b: tuple(p.at + v3(*arc(-.50 + a * 1.0, -.125 + b * .25))), nu, 3, .006, 'iron', uv=lambda a, b: (a * .24, b * .25), smooth=True)
p.sweep([p.at + v3(*arc(-.13, .075)) * v3(1, 1, 1), p.at + v3(-.030, -R - .040, .075), p.at + v3(.030, -R - .040, .075), p.at + v3(*arc(.13, .075))], ngon(.0062, 6), Z, 'iron', smooth=True, cap=.001)

# ---------------------------------------------------------------- the stump the big tray waits on, and where the pot is turned over
p = new('Stump', 14)
prof = [(.300, -.03), (.292, .03), (.262, .12), (.246, .28), (.241, .46), (.246, .62), (.249, .700), (.243, .717), (.236, .7195)]


def stump(a, k):
    r, h = prof[k]
    root = max(0, math.cos(5 * a + .6)) ** 2 * .055 * max(0, 1 - h / .16)
    r += root + n3(1.6 * math.cos(a), 1.6 * math.sin(a), h * 1.2, 4) * .022 + math.cos(17 * a + 3 * h) * .0035
    return r * math.cos(a), r * math.sin(a), h


skin(p, stump, 40, len(prof), 'bark')
rim = [p.at + v3(*stump(2 * math.pi * i / 40, len(prof) - 1)) for i in range(40)]
mid = [p.at + (q - p.at) * v3(.45, .45, 1) for q in rim]
V = rim + mid + [p.at + Z * .7185]
p.add(V, [[i, (i + 1) % 40, 40 + (i + 1) % 40, 40 + i] for i in range(40)] + [[40 + i, 40 + (i + 1) % 40, 80] for i in range(40)], [[(0, 0)] * 4] * 40 + [[(0, 0)] * 3] * 40, 'rings', None, False, .5)

own = {'tin': shop.scan_mat('tin', 'copper_pot-stained', .95, (1.12, 1.07, .97), .22, .55, relief=.30, middle=(.25, .25), crop=(.03, .60, .43, .98)), 'sooty': shop.scan_mat('sooty', 'copper_pot-stained', .30, (.40, .32, .27), .70, .7, relief=.4, crop=(.03, .60, .43, .98)),
       'burlap': shop.scan_mat('burlap', 'cloth_burlap-open', .30, (1.02, .84, .62), .75, .70, relief=.3), 'linen': shop.scan_mat('linen', 'cloth_linen', .20, (.80, .70, .55), 0., .70),
       'bark': shop.scan_mat('bark', 'bark_dark-rough', .62, (.80, .70, .60), .8, .6, relief=.4), 'rings': shop.scan_mat('rings', 'wood_end-grain-cracked', .56, (.80, .64, .46), .8, .5, relief=.3, middle=(.51, .52))}
shop.make(parts, sys.argv[2], 1024, sys.argv[1], own)

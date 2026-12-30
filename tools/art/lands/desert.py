"""The desert: a wide floor of red sand between sandstone walls 200 m high, a dune with an edge like a knife, a stone bridge the sun goes down behind,
a gorge one can walk into, a dry lake, and a spring with palms where a crack in the great wall drips.
The real place it was looked at from: Wadi Rum in Jordan (its joints, layers, run-wax flutes and round pale tops, its broom and saxaul bushes)."""
import hashlib
import os
import pickle
import sys
import tempfile
import time

import numpy as np
from numba import njit, prange
from scipy import ndimage

import clouds
import desert_plants as plants
import landkit as kit
from desert_rock import BEDS, Jebel, Plan, Volume, axis, lighter, seen_from, tops_of
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, rim, smax, smin, stamp, step, strew, table, unit

T = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True)
DRAFT = 'draft' in sys.argv                                    # coarse rocks, for a quick look at where things stand
land = Land('desert')


def kept(name, key, make):
    """what takes long is made only once, until something it depends on changes"""
    f = os.path.join(tempfile.gettempdir(), 'desert_%s_%s.pickle' % (name, hashlib.md5(repr((DRAFT, key)).encode()).hexdigest()[:12]))
    if not os.path.exists(f):
        for o in os.listdir(tempfile.gettempdir()):
            if o.startswith('desert_%s_' % name):
                os.remove(os.path.join(tempfile.gettempdir(), o))
        with open(f + '.part', 'wb') as o:
            pickle.dump(make(), o, 4)
        os.rename(f + '.part', f)
    return pickle.load(open(f, 'rb'))


ME = open(__file__).read()
HOW = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'desert_rock.py')).read()
part = lambda a, b: ME[ME.index('# <' + a + '>'):ME.index('# <' + b + '>')]
g = np.random.default_rng(8)

# ------------------------------------------------------------ where things are
WAY = curve([(34, 250), (30, 214), (14, 172), (6, 128), (14, 82), (20, 34), (8, -14), (-2, -60), (-12, -112), (-34, -172), (-46, -250)], 1.)
CREST = curve([(40, 214), (52, 192), (70, 172), (82, 146), (102, 128), (118, 104), (140, 92), (168, 84)], 1.)      # the great dune's edge
GORGE = curve([(120, -14), (138, -20), (152, -13), (163, -26), (178, -31), (186, -19), (200, -17), (216, -28)], .5)
BRIDGE = np.array([-60., 10.])
SPRING = np.array([139., -128.])
LAKE = np.array([-128., -152.])


# ------------------------------------------------------------ the rocks: plans first
# <plans>
def all_plans():
    wall = Plan((60, -420), (420, 330), 1.)
    wall.add([(150, -400), (142, -330), (156, -260), (142, -210), (150, -165), (163, -140), (161, -118), (146, -100), (152, -64), (136, -28), (134, 4), (146, 40), (150, 84), (166, 124), (178, 176), (200, 236),
              (250, 300), (400, 310), (400, -400)], 205, ragged=9, long=80, seed=3)
    wall.add([(190, -420), (176, -300), (190, -210), (215, -150), (400, -150), (400, -420)], 262, ragged=12, long=90, seed=5)
    wall.split(.35, 58, (2, 6), 4, deep=60).split(1.75, 62, (2, 7), 5, deep=74, some=.8)
    wall.cut(GORGE, [17, 11, 7, 5.6, 5.2, 4.8, 5.2, 9]).cut(np.array([[214, -30], [222, -24.]]), 22)
    wall.done(least=420, thin=4.)
    knolls = Plan((-230, -120), (110, 170), .8)
    knolls.add([(-206, 28), (-176, 10), (-142, 18), (-130, 44), (-148, 74), (-184, 78)], 34, ragged=7, long=40, seed=11)
    knolls.add([(-64, -86), (-40, -92), (-24, -80), (-34, -66), (-60, -68)], 7, ragged=5, long=24, seed=12)
    knolls.add([(66, 26), (78, 20), (88, 30), (80, 44), (68, 40)], 11, ragged=4, long=20, seed=13)
    knolls.split(.5, 34, (1.5, 3.5), 14, deep=14).split(1.9, 40, (1.5, 3.5), 15, deep=12).done(.8, least=60)
    FARS = [  # corners seen from the middle: x, z, half long, half wide, turn, high, seed
        (330, -760, 210, 330, .1, 300, 41), (-190, -980, 260, 150, .5, 235, 42), (70, -1650, 420, 190, .15, 330, 43), (-760, -760, 240, 190, .9, 260, 44), (-1420, -380, 330, 170, 1.2, 280, 45),
        (-690, 60, 190, 110, 1.3, 150, 46), (-1650, 700, 260, 150, .6, 220, 47), (-520, 860, 170, 110, .2, 135, 48), (330, 780, 260, 170, -.3, 270, 49), (-120, 1500, 420, 160, .1, 240, 50),
        (-420, -330, 90, 60, .6, 62, 51), (-330, 400, 74, 42, .3, 40, 52), (1000, -1300, 500, 300, .4, 380, 53), (1100, 200, 420, 700, 0, 330, 54), (-1150, -1500, 420, 200, -.4, 340, 55), (900, 1300, 400, 300, .2, 300, 56)]
    fars = []
    for x0, z0, a, b, turn, high, seed in FARS:
        r = 1.25 * max(a, b) + 60
        pl = Plan((x0 - r, z0 - r), (x0 + r, z0 + r), 3. if a > 100 else 1.5)
        k = np.random.default_rng(seed)
        th = np.linspace(0, 2 * np.pi, 11)[:-1]
        c = np.stack([np.cos(th) * a, np.sin(th) * b], 1) * k.uniform(.72, 1.15, (10, 1))
        rot = np.array([[np.cos(turn), -np.sin(turn)], [np.sin(turn), np.cos(turn)]])
        pl.add(c @ rot.T + [x0, z0], high * .90, ragged=.10 * min(a, b), long=1.1 * min(a, b), seed=seed)
        q = c * k.uniform(.62, .84, (10, 1)) + [k.normal(0, a * .15), 0]
        pl.add(q @ rot.T + [x0, z0], high, ragged=.10 * min(a, b), long=min(a, b), seed=seed + 3)
        s = .5 + .5 * high / 250
        pl.split(turn + .3, 70 * s, (5, 14 * s), seed, deep=90 * s).split(turn + 1.8, 80 * s, (5, 15 * s), seed + 1, deep=90 * s).done(2.5 if a > 100 else 1.2, least=.012 * a * b, broad=.19 * min(a, b))
        fars.append((pl, high, seed))
    return wall, knolls, fars


# <floor>
wall, knolls, fars = kept('plans', (part('plans', 'floor'), HOW, GORGE.tolist()), all_plans)
say('plans')

# ------------------------------------------------------------ the floor
p = table(FAR)
x, z = p[..., 0], p[..., 1]
rock_far = np.minimum.reduce([wall.at(p)] + [pl.at(p) for pl, _, _ in fars])      # how far it is to the next rock
wind = unit(np.array([.90, -.44]))                           # it mostly blows from the evening sun
u, w = p @ wind, p @ np.array([.44, .90])


def dunes(q, long, seed, sharp=1.5):
    """crests across the wind with one steep side"""
    a, b = q @ wind, q @ np.array([.44, .90])
    a = a + 9 * long / 40 * noise(q, long * 2.2, seed + 3, 3)
    n = noise(np.stack([a, b * .42], -1), long, seed, 3, .42, kind='crest')
    return np.maximum(n - .22, 0) ** sharp


sea = step(.05, .45, noise(p, 900, 61, 2) + .55 * step(100, -900, x) * step(-300, 300, z)) * step(330, 600, np.hypot(x, z)) * step(20, 140, rock_far)
far = 5 * noise(p, 900, 62, 3) + 1.2 * noise(p, 200, 63, 3) - 1.
far += 24 * dunes(p, 170, 64) * sea + 2.2 * dunes(p, 60, 66) * step(30, 120, rock_far)
far += (15 * np.exp(-np.maximum(rock_far, 0) / 26) + 7 * np.exp(-np.maximum(rock_far, 0) / 75)) * (.55 + .45 * noise(p, 130, 65, 3))      # sand and rubble lean on every wall
q = table(NEAR)
near = finer(ndimage.gaussian_filter(far, 1.5)) * .35
d_wall, d_knoll = wall.at(q), knolls.at(q)
near += .55 * noise(q, 120, 71, 3)
lean = np.exp(-np.maximum(d_wall, 0) / 13) * (6.5 + 5 * noise(q, 46, 72, 3)) + 3.2 * np.exp(-np.maximum(d_wall, 0) / 40)
d_g = np.minimum(line_far(q, GORGE)[0], np.maximum(np.hypot(q[..., 0] - 218, q[..., 1] + 27) - 11, 0))
SPRING[0] = q[0, np.nonzero(d_wall[int(round((SPRING[1] / NEAR + .5) * (N - 1)))] < 0)[0][0], 0]
lean *= .10 + .90 * step(10, 60, d_g) * step(12, 46, np.hypot(*(q - SPRING).T).T)
near += lean + np.exp(-np.maximum(d_knoll, 0) / 6) * (1.5 + .8 * noise(q, 14, 73, 2))
# the great dune: a long back to the wind, a steep lee side, between them an edge that winds
d, s, side = line_far(q, CREST)
long_ = s.max()
tall = ndimage.gaussian_filter(36 * np.clip(s / long_, 0, 1) ** .80 * step(0, 26, s), 9)      # where two places on the edge are equally near, no step stays
off = d * side                                               # > 0: the lee
wide_ = np.maximum(tall, .01) / np.tan(np.radians(19)) * 1.5
back = tall * np.clip(1 - np.maximum(-off, 0) / np.maximum(wide_, 1), 0, 1) ** 1.55
lee = np.maximum(tall - np.maximum(off, 0) * np.tan(np.radians(31.5)), 0)
lee = smax(lee, tall * .30 * np.exp(-np.maximum(off, 0) / np.maximum(tall * 1.6, 1)), 1.2) - .3
big = np.where(off < 0, back, np.maximum(lee, 0))
near = np.maximum(near, near * .4 + big + .55 * noise(q, 38, 74, 3) * step(2, 9, big) * step(5, 20, d))
d_way, s_way, _ = line_far(q, WAY)
low = dunes(q, 26, 75, 1.4) * 2.1 * step(.0, .4, noise(q, 95, 76, 2) + .25) + dunes(q, 9, 77, 1.3) * .42
e_lake = np.hypot((q[..., 0] - LAKE[0]) / 92, (q[..., 1] - LAKE[1]) / 60) + .20 * noise(q, 50, 78, 3)
lake = step(1.0, .90, e_lake)
calm = step(1.4, .95, e_lake)
near += low * (1 - calm) * step(3, 26, big * 0 + d_wall) * (1 - .75 * step(9, 3, d_way)) * step(12, 2, big)
near = near * (1 - calm) + (-.9 + .02 * noise(q, 30, 79, 2)) * calm
soft = ndimage.gaussian_filter(near, 7)
near = near * (1 - .6 * step(7, 2, d_way)) + soft * .6 * step(7, 2, d_way)
near -= .10 * step(2.4, 1.0, d_way) * (.6 + .4 * noise(q, 5, 80, 2))
near = near * step(2, 34, d_g) + (.5 + .25 * noise(q, 12, 81, 2)) * (1 - step(2, 34, d_g))
k = rim()
near = near * k + finer(far) * (1 - k)
say('floor')


# <shapes>
# ------------------------------------------------------------ rocks with a shape of their own
def bridge(p):
    """a leaning pillar and a hump, and between them a thin bow of stone that has stayed when the rest fell"""
    c = unit(np.array([.5, .866]))
    a, y, b = (p[..., 0] - BRIDGE[0]) * c[0] + (p[..., 2] - BRIDGE[1]) * c[1], p[..., 1] + .4, (p[..., 0] - BRIDGE[0]) * c[1] - (p[..., 2] - BRIDGE[1]) * c[0]
    n1 = noise(p, 7, 131, 3)
    b = b + 1.2 * noise(np.stack([a, y], -1), 14, 130, 2)
    egg = lambda ca, cy, cb, ra, ry, rb: (np.sqrt(((a - ca) / ra) ** 2 + ((y - cy) / ry) ** 2 + ((b - cb) / rb) ** 2) - 1) * min(ra, ry, rb)
    hump = egg(17, -3, 0, 17, 14.5, 10)
    f = smin(hump, egg(27, -4, 5, 15, 9, 13), 3.)
    pillar = np.hypot(a + 11.5 + .16 * y, b * .9) - (5.3 - .17 * y)      # broad below and slim above: never a cap on a neck
    pillar = smax(pillar, y - 13.6, 2.)
    f = smin(f, smin(pillar, egg(-15, -2, 1, 9, 6, 8), 2.), 2.)
    bow_y = 12.4 - .010 * (a + 2) ** 2 + .05 * a
    thick = 1.25 + .06 * np.abs(a + 1)
    beam = np.maximum(np.sqrt(((y - bow_y) / thick) ** 2 + (b / 1.9) ** 2) - 1, 0) * 1.3 - .0
    beam = (np.sqrt(((y - bow_y) / thick) ** 2 + (b / 1.9) ** 2) - 1) * 1.25
    beam = np.maximum(beam, np.maximum(a - 15, -13.5 - a))
    f = smin(f, beam, 1.6)
    h = p[..., 1] * 3.3 + 40
    f = f - .55 * BEDS.get(BEDS.out, h) * step(11, 9, y) + .8 * BEDS.get(BEDS.soft, h) * step(-.2, .3, n1) * step(10.5, 8.5, y)
    f = f - .75 * n1 - .32 * noise(p, 2.3, 132, 3) - .35 * (noise(p * [1, .22, 1], 2.6, 133, 2, kind='lump') - .1)
    return f


ROOF = np.array([-46., 122.])                                # the middle of a long low rock whose side is eaten out: shade for a camp


def roof(p):
    c = unit(np.array([.18, .98]))
    a, y, b = (p[..., 0] - ROOF[0]) * c[0] + (p[..., 2] - ROOF[1]) * c[1], p[..., 1] + .3, (p[..., 0] - ROOF[0]) * c[1] - (p[..., 2] - ROOF[1]) * c[0]
    b = b + 2.6 * noise(np.stack([a, 0 * a], -1), 26, 140, 2)
    n1 = noise(p, 9, 141, 3)
    egg = lambda ca, cy, cb, ra, ry, rb: (np.sqrt(((a - ca) / ra) ** 2 + ((y - cy) / ry) ** 2 + ((b - cb) / rb) ** 2) - 1) * min(ra, ry, rb)
    f = smin(egg(2, -2, -3, 27, 14.5, 12.5), egg(-19, -3, -1, 14, 11.5, 11), 4.)
    f = smin(f, egg(22, -3, -4, 13, 9, 10), 3.)
    f = smax(f, y - 11.4 - 1.2 * noise(np.stack([a, b], -1), 17, 142, 2), 2.5)
    drip = noise(np.stack([a, y * .10, b], -1), 2.1, 143, 2, .5, kind='lump')
    hole = egg(1, 1.2, 8.8, 19, 5.0 + 0 * 1, 8.2)            # the hollow under it, a lip that hangs over with drips along it
    f = smax(f, -(hole + 1.5 * np.clip(drip - .05, 0, 1) * step(2., 5., y)), .5)
    for ca, cy, r in ((-22, 6.6, 1.3), (-17.8, 7.3, .9), (-14.6, 6.9, 1.1), (22, 5.0, 1.0), (24.6, 5.6, .7), (9, 8.6, .9), (12.2, 8.2, .6)):      # holes in a row, big and small
        f = smax(f, -(np.sqrt((a - ca) ** 2 + ((y - cy) * 1.2) ** 2 + np.maximum(6 - b, 0) ** 2 * .25) - r), .3)
    h = p[..., 1] * 2.4 + 62
    f = f - .7 * BEDS.get(BEDS.out, h) + .9 * BEDS.get(BEDS.soft, h) * step(-.1, .4, n1)
    f = f - .8 * n1 - .32 * noise(p, 2.4, 144, 3) - .5 * (noise(p * [1, .16, 1], 3.0, 145, 2, kind='lump') - .1)
    return f


# <rocks>
c = 2.2 if DRAFT else 1.
walls = {'wall': Jebel(wall, 0, 31), 'knolls': Jebel(knolls, 0, 61, dome=13, strong=.42, wax=.8, upright=.25)}
layers = {'wall': walls['wall'].layer, 'knolls': walls['knolls'].layer, 'bridge': lambda p: p[..., 1] * 3.3 + 40, 'roof': lambda p: p[..., 1] * 2.4 + 62}
for i, (pl, high, seed) in enumerate(fars):
    walls['far%d' % i] = Jebel(pl, -4, seed, dome=.24 * high, strong=1.15 if high > 100 else .6, upright=.72, fine=1 if high > 100 else 2)
    layers['far%d' % i] = walls['far%d' % i].layer


def volumes():
    out = {'wall': Volume(walls['wall'], axis((84, .8 * c), (158, .8 * c), (176, 1. * c), (232, 1. * c), (280, 5), (420, 9)), axis((-4, .6 * c), (14, .7 * c), (50, 1.1 * c), (290, 2.8)),
                          axis((-420, 5), (-280, 1.5 * c), (-150, 1. * c), (-66, .8 * c), (-44, .45 * c), (4, .45 * c), (30, 1. * c), (190, 1.4 * c), (330, 5))),
           'knolls': Volume(walls['knolls'], axis((-230, .6 * c), (110, .6 * c)), axis((-4, .6 * c), (42, .8 * c)), axis((-120, .6 * c), (100, .6 * c))),
           'bridge': Volume(bridge, axis((-104, .28 * c), (-16, .28 * c)), axis((-3, .28 * c), (18, .28 * c)), axis((-36, .28 * c), (60, .28 * c))),
           'roof': Volume(roof, axis((-72, .3 * c), (-20, .3 * c)), axis((-3, .28 * c), (15, .3 * c)), axis((76, .3 * c), (168, .3 * c)))}
    for i, (pl, high, seed) in enumerate(fars):
        e = (1.8 if high < 100 else 5.5) * c ** .5
        hi = pl.lo + np.array(pl.m.shape[::-1]) * pl.cell
        out['far%d' % i] = Volume(walls['far%d' % i], axis((pl.lo[0], e), (hi[0], e)), axis((-14, e), (high * 1.1, e)), axis((pl.lo[1], e), (hi[1], e)))
    return {n: (V, V.skin()) for n, V in out.items()}


rocks = kept('volumes', (part('plans', 'floor'), part('shapes', 'growing'), HOW, GORGE.tolist()), volumes)
say('volumes', {n: len(v[1][2]) for n, v in rocks.items() if not n.startswith('far')})
# <growing>
NEAR_ROCKS = ('wall', 'knolls', 'bridge', 'roof')


def rock_at(p):
    """how far a place is from the next rock one can walk to, negative inside"""
    out = np.full(p.shape[:-1], 9.)
    for n in NEAR_ROCKS:
        V = rocks[n][0]
        m = ((p >= V.lo) & (p <= V.hi)).all(-1)
        out[m] = np.minimum(out[m], V.at(p[m]))
    return out


solid = rock_at(np.stack([q[..., 0], near + 1.0, q[..., 1]], -1)) < 0
d_solid = ndimage.distance_transform_edt(~solid) * CELL_NEAR

# ------------------------------------------------------------ the spring, at the foot of the wall
row = int(round((SPRING[1] / NEAR + .5) * (N - 1)))
foot = q[row, np.nonzero(solid[row] & (q[row, :, 0] > 118))[0][0], 0]
POOL = np.array([foot - 6.4, SPRING[1]])
e_pool = np.hypot((q[..., 0] - POOL[0]) / 5.6, (q[..., 1] - POOL[1]) / 4.6) + .16 * noise(q, 4.5, 201, 2)
g0 = float(at(ndimage.gaussian_filter(near, 12), POOL[None] - [26, 0], NEAR)[0]) + .1
round_pool = step(34, 13, np.hypot(*(q - POOL).T).T)
near = near * (1 - round_pool) + (g0 + .22 * noise(q, 7, 202, 3) + .10 * np.maximum(e_pool - 1.6, 0)) * round_pool
near -= .75 * step(1.35, .55, e_pool)
LEVEL = g0 - .20

# ------------------------------------------------------------ where things grow; every bush holds a heap of sand together
open_ = (1 - calm) * step(1.2, 3.0, d_solid) * step(2.5, 5.0, d_way) * step(3.5, 1.2, big) * step(8, 13, np.hypot(*(q - POOL).T).T) * step(5, 9, d_g)
feet_of = lambda s_, h=0.: np.column_stack([s_[:, 0], at(near, s_, NEAR) + h, s_[:, 1]])
cush = strew(NEAR - 12, 4.2, open_ * (.05 + .55 * step(.0, .45, noise(q, 62, 211, 3)) + .25 * step(30, 10, d_solid)), 5, .8, over=NEAR - 12)
broom = strew(NEAR - 12, 9., open_ * (.05 + .50 * step(26, 9, d_solid) * step(.0, .3, noise(q, 40, 212, 2))), 6, .9, over=NEAR - 12)
sax = strew(NEAR - 12, 12., open_ * (.03 + .60 * step(.12, .42, noise(q, 85, 213, 2)) * step(6, 12, d_solid)), 7, .9, over=NEAR - 12)
apart = lambda a, b, r: a[(np.linalg.norm(a[:, None] - b[None], axis=-1) > r).all(1)]
ACACIAS = np.array([[31., 40.], [84., -66.], [-44., -128.], [-98., 96.], [219., -27.]])
sax = apart(sax, ACACIAS, 9)
broom = apart(apart(broom, sax, 3.5), ACACIAS, 6)
cush = apart(apart(apart(cush, broom, 2.6), sax, 3.0), ACACIAS, 4)
s_cush, s_broom, s_sax = g.uniform(.45, 1.05, len(cush)), g.uniform(.95, 1.75, len(broom)), g.uniform(.75, 1.30, len(sax))
heap = np.zeros_like(near)
for them, high, r in ((cush, s_cush * .42, s_cush * 2.1 + .3), (broom, s_broom * .26, s_broom * 1.7), (sax, s_sax * .36, s_sax * 2.6)):
    for (x0, z0), h, w in zip(them, high, r):
        i, j, n_ = int((z0 / NEAR + .5) * (N - 1)), int((x0 / NEAR + .5) * (N - 1)), int(w * 7)
        sl = slice(max(i - n_, 0), i + n_ + 1), slice(max(j - n_, 0), j + n_ + 1)
        o = q[sl] - [x0, z0]
        a_, b_ = o @ wind, o @ np.array([.44, .90])
        a_ = np.where(a_ > 0, a_ * .42, a_ * 1.15)             # a long tail behind it, where the wind goes
        heap[sl] = np.maximum(heap[sl], h * np.exp(-(a_ ** 2 + (b_ * (1 + .25 * np.maximum(a_, 0) / w)) ** 2) / (w * .62) ** 2))
near += heap * rim()
far, near = join_tables(far, near)
np.save(os.path.join(tempfile.gettempdir(), 'desert_solid.npy'), solid) if 'look' in sys.argv else None
say('floor', len(cush), 'cushions', len(broom), 'broom', len(sax), 'saxaul')

# ------------------------------------------------------------ triangles for the rocks, and light for their corners
GAP = .0043
top_far = np.maximum(far, tops_of([(v[1][0], v[1][2]) for v in rocks.values()], FAR, N))
top_near = np.maximum(near, tops_of([(rocks[n][1][0], rocks[n][1][2]) for n in NEAR_ROCKS], NEAR, N))


ALL_ROUND = bool(os.environ.get('ALL_ROUND'))                # for the big map: there one also rides past behind the wall


# <light>
def lit():
    out = {}
    for n, (V, (v, _, t)) in rocks.items():
        away_ = n.startswith('far')
        floor_ = lambda v: at(far, v[:, [0, 2]], FAR) if away_ else at(near, v[:, [0, 2]], NEAR)
        t = t[~(v[:, 1] < floor_(v) - 1.5)[t].all(1)]        # nothing under the sand
        t, v = kit.thin.used(t, v)
        home = np.stack([np.clip(v[:, 0], -150, 104), 0 * v[:, 0] + 2, np.clip(v[:, 2], -236, 236)], 1)
        away = np.linalg.norm(v - home, axis=1)
        if n == 'wall':                                      # one can go into the gorge
            away = np.minimum(away, 3 + np.linalg.norm(np.column_stack([line_far(v[:, [0, 2]], GORGE)[0], np.maximum(v[:, 1] - 2, 0)]), axis=1))
        t, v = lighter(v, t.astype(np.int64), np.clip(away * (GAP if not away_ else GAP * 1.35), {'wall': .09, 'knolls': .15}.get(n, .09), 10), .06)
        if away_:                                            # nobody gets behind them in this scene: leave this out when they stand in a map
            t, v = kit.thin.used(seen_from(v, np.asarray(t, np.int64), (-250, 0, -250), (130, 90, 250)), v)
        elif n == 'wall' and not ALL_ROUND:
            g_ = line_far(v[t].mean(1)[:, [0, 2]], GORGE)[0] < 45
            t = np.asarray(t, np.int64)
            t, v = kit.thin.used(np.concatenate([t[g_], seen_from(v, t[~g_], (-250, 0, -250), (130, 90, 250))]), v)
        e = V.fine.min() * 1.6
        nn = unit(np.stack([V.at(v + np.eye(3)[i] * e) - V.at(v - np.eye(3)[i] * e) for i in range(3)], -1) + 1e-9)
        sky, sun = V.bake(v, nn, top_far, reach=70 if n == 'wall' else 25 if not away_ else 160)
        out[n] = v, nn, t, sky, sun, v[:, 1] - floor_(v)
    return out


light = kept('light', (part('plans', 'floor'), part('shapes', 'growing'), part('light', 'ground'), HOW, near.tobytes(), far.tobytes(), GAP) + (('all round',) if ALL_ROUND else ()), lit)
squares = {}
for n, (v, nn, t, sky, sun, up) in light.items():
    away_, h = n.startswith('far'), layers[n](v)
    small = n in ('bridge', 'roof')
    flat = step(.80, .95, nn[:, 1] + .16 * noise(v, 2.2, 151, 2)) if not (away_ or n == 'wall') else step(.66, .88, nn[:, 1] + .22 * noise(v, 6, 151, 2))
    pale = step(.52, .80, v[:, 1] / 215 + .16 * noise(v, 60, 152, 3)) if away_ or n == 'wall' else step(.45, .85, nn[:, 1] * .8 + .35 * noise(v, 4, 153, 3)) * .85
    sandy = np.maximum(flat * step(.35, .7, sky) * (.62 if small else .9), step(.9, .1, up + .6 * noise(v, 3, 154, 2)) * step(-.1, .25, nn[:, 1]))
    inner = step(15, 7, np.minimum(line_far(v[:, [0, 2]], GORGE)[0], np.maximum(np.hypot(v[:, 0] - 218, v[:, 2] + 27) - 12, 0))) * step(136, 143, v[:, 0]) if n == 'wall' else 0 * sky      # between the walls of the gorge
    col = np.stack([sky, pale, sandy, inner], 1)
    uv = np.stack([h / 320, 0 * h], 1)
    paint = 'tower' if away_ else 'rock' if n == 'wall' else 'low'
    mid = v[t].mean(1)
    if away_:                                                # what lies in the same direction is drawn in one go
        keys = np.full(len(t), int(((np.degrees(np.arctan2(mid[:, 0].mean(), -mid[:, 2].mean())) + 360) % 360) // 60))
    elif n == 'wall':
        keys = np.clip(np.floor((mid[:, 2] + 420) / 84), 1, 8).astype(int) * 2 + (mid[:, 0] > 190)
    else:
        keys = np.floor((mid[:, 0] + 230) / 170).astype(int) if n == 'knolls' else np.zeros(len(t), int)
    for m in np.unique(keys):
        t2, *rest = kit.thin.used(t[keys == m], v, nn, col, uv, sun)
        squares.setdefault(('far' if away_ else n, int(m), paint), []).append((*rest, t2))
    say(n, len(t), 'triangles')
for (n, m, paint), them in squares.items():
    k, ts = 0, []
    for x_ in them:
        ts.append(x_[-1].astype(np.int64) + k)
        k += len(x_[0])
    v2, n2, c2, uv2, s2 = (np.concatenate([x_[i] for x_ in them]) for i in range(5))
    land.shape('%s_%d' % (n, m), v2, n2, np.concatenate(ts), paint, c2, uv2)
    a = land.glb.j['meshes'][-1]['primitives'][0]['attributes']
    for i in range(4):
        a['TEXCOORD_%d' % (2 + i)] = land.glb.acc(s2[:, 2 * i:2 * i + 2].astype(np.float32), 'VEC2', 34962)


# ------------------------------------------------------------ the light on the ground, through all volumes
# <ground>
def on_ground():
    gy, gx = np.gradient(near, CELL_NEAR)
    gn = unit(np.stack([-gx, np.ones_like(near), -gy], -1)).reshape(-1, 3)
    gp = np.column_stack([q[..., 0].ravel(), near.ravel(), q[..., 1].ravel()])
    sky, sun = np.ones(len(gp)), np.ones((len(gp), 8))
    for n, reach in (('wall', 60), ('knolls', 25), ('bridge', 25), ('roof', 25)):
        a, b = rocks[n][0].bake(gp, gn, np.where(top_far > far + 3, top_far, far - 6) if n == 'wall' else None, rays=24, reach=reach, off=.35)
        sky *= a
        sun *= b
    sky = .34 + .66 * sky ** .75                              # light that comes down from wall to wall
    return sky.reshape(near.shape).astype(np.float32), sun.reshape(near.shape + (8,)).astype(np.float32)


sky_near, sun_near = kept('ground', (part('plans', 'floor'), part('shapes', 'growing'), part('ground', 'plants'), HOW, near.tobytes()), on_ground)
sun_near = np.dstack([ndimage.median_filter(sun_near[..., i], 3) for i in range(8)])      # one dark place all alone is a slip of the rays, and shows as a square
say('light on the ground')


def hamada_of(q_, d_, rim_bare):
    """where dark gravel lies, the same near and far"""
    return step(.10, .32, noise(q_, 105, 94, 4)) * step(10, 24, d_) * rim_bare


def pictures(lies_far, lies_near, plants_far=None, plants_near=None):
    """like Land.pictures, but the shade on the near ground comes out of the volumes, so that light falls through the bridge and none into the hollow"""
    from landkit import SHADE_MOST, SUN_STEPS, shade_pictures, shade_top, sky_seen, slope_picture, sun_to
    seen = sky_seen(far, FAR) * (.3 + .7 * sky_seen(np.where(top_far > far + 3, far, top_far), FAR, (2, 4, 8, 16)))
    land.picture('far_faces.png', slope_picture(far, FAR, seen))
    land.keep(far=far, near=near, lies_far=lies_far, lies_near=lies_near, top_far=np.maximum(top_far, far if plants_far is None else plants_far), top_near=top_near)
    land.picture('far_lies.png', (np.clip(lies_far, 0, 1) * 255 + .5).astype(np.uint8))
    land.picture('near_faces.png', slope_picture(near, NEAR, sky_near * np.maximum(sky_seen(near, NEAR), step(16, 6, d_g)) * (1 - feet_dark)))
    land.picture('near_lies.png', (np.clip(lies_near, 0, 1) * 255 + .5).astype(np.uint8))
    for k, s_ in zip('ab', shade_pictures(top_far if plants_far is None else np.maximum(top_far, plants_far), FAR, .7, far)):
        land.picture('shade_far_%s.png' % k, s_)
    green = near if plants_near is None else plants_near
    out = []
    for i, w_ in enumerate(SUN_STEPS):
        s_ = shade_top(green, NEAR, sun_to(w_), 40.) + green - near
        s_ = np.where(green - near > .01, np.where(s_ > green - near + .05, s_, 0), s_)
        s_ = np.maximum(s_, ndimage.gaussian_filter(shade_top(low_shade, NEAR, sun_to(w_), 40.) + low_shade - near, .7))
        block = shade_top(top_near, NEAR, sun_to(w_)) + top_near - near
        block = np.where(top_near - near > .4, 3., block)
        free = sun_near[..., i]
        s_ = np.maximum(s_, np.where(free < .02, np.maximum(block, 2.5), (1 - free) * .16))
        out.append((np.sqrt(np.clip(ndimage.gaussian_filter(s_, .5) / SHADE_MOST, 0, 1)) * 255 + .5).astype(np.uint8))
    land.picture('shade_near_a.png', np.dstack(out[:4]))
    land.picture('shade_near_b.png', np.dstack(out[4:]))


# <plants>
# ------------------------------------------------------------ what grows
sheet = plants.sheet()
flat_shade = near.copy()                                     # the near ground with what throws shade on it
trees = {}


def plant(name, one, wood='wood', leaves='twigs'):
    """one kind: wood and leaves, fine and plain"""
    out = [[], []]
    for j in (0, 1):
        w, l = one[2 * j], one[2 * j + 1]
        if w is not None:
            v, n, uv, t = w
            sh = np.ones((len(v), 4)) * [.8, 0, 0, 1]
            land.shape('%s_w%d' % (name, j), v, n, t, wood, sh, uv, kind=True)
            out[j].append('%s_w%d' % (name, j))
        if l is not None:
            v, n, uv, c_, t = l
            land.shape('%s_l%d' % (name, j), v, n, t, leaves, c_, uv, kind=True)
            out[j].append('%s_l%d' % (name, j))
    return out


def side_picture(one):
    """for far away: its picture from the side, and how much larger its square is than the plant is high"""
    w, l = one[0], one[1]
    everything = np.concatenate([x[0] for x in (w, l) if x is not None])
    s_ = max(everything[:, 1].max(), 2 * np.abs(everything[:, [0, 2]]).max()) * 1.02
    parts = [(w[0] / s_, w[1], w[3], np.full(len(w[0]), .25))] if w is not None else []
    parts.append((l[0] / s_, l[1], l[4], np.full(len(l[0]), .95), l[2]))
    return kit_sprite(parts, .3, 128, sheet.a), s_


from landbuild import sprite as kit_sprite                     # noqa: E402

cells_ = []
kinds = {}
for name, one, wood in [('cush0', None, None), ('cush1', None, None), ('broom0', None, None), ('sax0', plants.saxaul(3, 2.4, sheet), 'wood'), ('sax1', plants.saxaul(8, 2.0, sheet), 'wood'),
                        ('palm0', plants.palm(1, 7.4, sheet), 'palmwood'), ('acacia0', plants.acacia(2, 5.2, sheet), 'wood'), ('acacia1', plants.acacia(5, 4.6, sheet), 'wood'),
                        ('palm1', plants.palm(4, 9.6, sheet), 'palmwood'), ('palm2', plants.palm(9, 5.0, sheet), 'palmwood'), ('palm3', plants.palm(12, 1.5, sheet), 'palmwood'), ('dead0', plants.saxaul(21, 2.5, sheet, True), 'bone')]:
    if name.startswith('cush') or name == 'broom0':
        a_, b_ = plants.brush(len(name) * 7 + int(name[-1]), sheet.box(*{'cush0': (1, 1), 'cush1': (3, 1), 'broom0': (0, 1)}[name]), *((17, .12, .95, 9) if name != 'broom0' else (24, .30, .85, 10)))
        one = (None, a_, None, b_)
    kinds[name] = plant(name, one, wood or 'wood', 'fronds' if name.startswith('palm') else 'twigs')
    if len(cells_) < 8:
        cells_.append(side_picture(one))
land.picture('far_plants.png', np.concatenate([np.concatenate([c_[0] for c_ in cells_[i:i + 4]], 1) for i in (0, 4)], 0), True)


def grow(name, p_, size, until=(30, 85), cell=32, seed=1, k=None, far_seed=0):
    """a crowd of plants near by, and their pictures beyond"""
    land.crowd(name, p_, kinds[name], list(until), size, seed=seed, cell=cell)
    if k is not None:
        land.crowd(name + '_far', p_, [[], ['sprite']], [until[-1], 9000], size * cells_[k][1], 0., sprite=(k % 4, k // 4), paint='far_plants', cell=cell, seed=seed)


dry = g.random(len(cush)) < .34
grow('cush0', feet_of(cush[~dry], -.05), s_cush[~dry], (22, 70), 32, 1, 0)
grow('cush1', feet_of(cush[dry], -.05), s_cush[dry], (22, 70), 32, 2, 1)
grow('broom0', feet_of(broom, -.05), s_broom, (30, 90), 32, 3, 2)
odd = np.arange(len(sax)) % 2 == 0
grow('sax0', feet_of(sax[odd], -.05), s_sax[odd], (32, 100), 48, 4, 3)
grow('sax1', feet_of(sax[~odd], -.05), s_sax[~odd], (32, 100), 48, 5, 4)
grow('acacia0', feet_of(ACACIAS[[0, 2, 4]]), np.array([1.05, .92, .8]), (45, 130), 64, 6, 6)
grow('acacia1', feet_of(ACACIAS[[1, 3]]), np.array([1.08, 1.]), (45, 130), 64, 7, 7)
P_ = POOL + np.array([[1.0, 7.4], [-5.4, 7.6], [-5.6, -6.6], [-9.4, 9.6], [4.4, 6.8], [-10.2, -8.0], [-3.4, 11.6], [.4, -7.8], [-14.6, -7.6], [-7.0, -11.2], [-2.4, 6.4], [-12.4, 8.6], [-3.6, -8.2]])
kind_ = np.array([1, 0, 2, 0, 0, 1, 2, 0, 2, 2, 3, 3, 3])
P_[:, 0] -= np.maximum(1.6 - at(d_solid, P_, NEAR), 0) * 1.4      # none grows in the rock, and who comes from the west sees the water between them
s_palm = np.array([1., .95, 1., 1.05, .9, .86, .9, 1.1, 1.1, .8, 1., .8, .9])
for k in range(4):
    grow('palm%d' % k, feet_of(P_[kind_ == k], -.05), s_palm[kind_ == k], (38, 140), 64, 10 + k, 5 if k < 3 else None)
DEADS = np.array([[-14., 98.], [52., -20.], [-70., -70.], [10., 172.]])
grow('dead0', feet_of(DEADS), np.array([1., .85, 1.1, .8]), (40, 300), 64, 15)
tall_ = [6.2, 8.6, 4.4, 1.6]
low_shade = near.copy()                                      # what stands on the ground: its shade begins at its foot
feet_dark = np.zeros_like(near)                              # and round every foot less of the sky is seen


def foot_shade(where, wides, much=.42):
    """a soft dark spot under each. The shade table has a place every half metre, too rough for anything small"""
    n = near.shape[0]
    for (x0, z0), w in zip(where, wides):
        cx, cz, r = (x0 / NEAR + .5) * (n - 1), (z0 / NEAR + .5) * (n - 1), max(w / 2 / CELL_NEAR, .8)
        a, b, c, d_ = int(max(cz - 2 * r - 1, 0)), int(min(cz + 2 * r + 2, n)), int(max(cx - 2 * r - 1, 0)), int(min(cx + 2 * r + 2, n))
        if a < b and c < d_:
            zz, xx = np.mgrid[a:b, c:d_]
            feet_dark[a:b, c:d_] = np.maximum(feet_dark[a:b, c:d_], much * np.exp(-((zz - cz) ** 2 + (xx - cx) ** 2) / (r * r)))


stamp(low_shade, near, NEAR, sax, s_sax * 2.0, s_sax * 2.4)
stamp(low_shade, near, NEAR, broom, s_broom * .95, s_broom * 1.6)
big_ = s_cush > .8
stamp(low_shade, near, NEAR, cush[big_], s_cush[big_] * .75, s_cush[big_] * 1.5)
foot_shade(sax, s_sax * 1.7, .35)
foot_shade(broom, s_broom * 1.6)
foot_shade(cush, s_cush * 1.7)
for (x0, z0), h, w in [(a_, 4.9, 6.5) for a_ in ACACIAS] + [(p_, tall_[k] * s_, 4.6) for p_, k, s_ in zip(P_, kind_, s_palm)]:
    stamp(flat_shade, near, NEAR, [(x0, z0)], [h], [w])
# the same bushes go on over the wide land
rock_ = rock_far
fb = strew(1500., 11., np.clip(ndimage.map_coordinates(step(12, 30, rock_) * (1 - .8 * sea) * (.05 + .6 * step(.0, .4, noise(p, 160, 221, 3))), [((np.linspace(-750, 750, N)[:, None] + 0 * np.ones(N)) / FAR + .5) * (N - 1), ((np.linspace(-750, 750, N)[None] + 0 * np.ones((N, 1))) / FAR + .5) * (N - 1)], order=1), 0, 1), 9, .6, over=1500.)
fb = fb[np.abs(fb).max(1) > NEAR / 2 + 4]
fk = g.choice(5, len(fb), p=[.42, .22, .14, .13, .09])
size_ = np.array([.62, .6, 1.35, 1., 1.])[fk] * g.uniform(.7, 1.3, len(fb)) * np.array([c_[1] for c_ in cells_])[fk]
land.crowd('far_bushes', np.column_stack([fb[:, 0], at(far, fb, FAR) - .1, fb[:, 1]]), [['sprite']], [9000], size_, 0., sprite=np.stack([fk % 4, fk // 4], 1), paint='far_plants', cell=250)

# dry grass, bitter apples on their vines, reeds and a fig at the spring
v, n, uv, c_, t = plants.tuft([sheet.box(2, 1)] * 2, .42, .62)
land.shape('straw', v, n, t, 'grass', c_, uv, kind=True)
straw = strew(NEAR - 12, 1.1, open_ * (.02 + .55 * step(.25, .55, noise(q, 17, 231, 3)) * step(.0, .3, noise(q, 70, 232, 2)) + .25 * (heap > .06)), 12, .5, over=NEAR - 12)
land.crowd('straw', feet_of(straw), [['straw']], [44], g.uniform(.45, 1.15, len(straw)), seed=16, cell=24)
gourds = []
GARDENS = np.array([[11., 112.], [16., 63.], [1., 20.], [-20., 78.], [12., -32.], [98., -78.], [-26., 146.]])
for i, (x0, z0) in enumerate(GARDENS):
    (v, n, uv, c_, t), fruit = plants.runners(31 + i, sheet.box(1, 2), 6)
    a_ = v[:, [0, 2]] + [x0, z0]
    v = np.column_stack([a_[:, 0], at(near, a_, NEAR) + v[:, 1] + .03, a_[:, 1]])
    land.shape('vine%d' % i, v, n, t, 'vine', c_, uv)
    gourds.append(np.column_stack([fruit[:, :2] + [x0, z0], fruit[:, 2]]))
gourds = np.concatenate(gourds)
v, n, t = plants.ball(1., 2, .05)
land.shape('gourd', v, n, t, 'gourd', np.ones((len(v), 4)) * [.95, 0, 0, 1], np.stack([np.arctan2(v[:, 0], v[:, 2]) / 6.283 + .5, v[:, 1] * .5 + .5], 1), kind=True)
land.crowd('gourds', feet_of(gourds[:, :2], .05), [['gourd']], [38], gourds[:, 2] * .088, seed=17, cell=64)
v, n, uv, c_, t = plants.tuft([sheet.box(0, 2)] * 2, .40, 1.5)
land.shape('reed', v, n, t, 'grass', c_, uv, kind=True)
v, n, uv, c_, t = plants.tuft([sheet.box(0, 3)] * 2, .45, .7)
land.shape('sedge', v, n, t, 'grass', c_, uv, kind=True)
ring = strew(NEAR - 12, .42, step(1.55, 1.25, e_pool) * step(.85, 1.0, e_pool) * step(-.25, .15, noise(q, 3.4, 233, 2)) * (near > LEVEL - .30) * ~solid * step(-.1, .35, np.abs(np.arctan2(q[..., 1] - POOL[1] - 1.5, -(q[..., 0] - POOL[0]))) - .55), 13, .9, over=NEAR - 12)      # open towards the one who comes to drink
land.crowd('reeds', feet_of(ring), [['reed']], [90], g.uniform(.55, 1.15, len(ring)), seed=18, cell=24)
ring = strew(NEAR - 12, .60, step(2.3, 1.25, e_pool) * step(.95, 1.1, e_pool) * .6 * step(-.3, .3, noise(q, 5, 234, 2)) * ~solid, 14, .9, over=NEAR - 12)
land.crowd('sedges', feet_of(ring), [['sedge']], [60], g.uniform(.5, 1.1, len(ring)), seed=19, cell=24)


def on_wall(z0, y0):
    """the rock's face at that height, seen from the pool"""
    xs = np.arange(POOL[0] - 4, POOL[0] + 26, .1)
    f_ = rocks['wall'][0].at(np.stack([xs, 0 * xs + y0, 0 * xs + z0], 1))
    k = np.nonzero(f_ < 0)[0]
    return np.array([xs[k[0]] if len(k) else xs[-1], y0, z0])


green = plants.Cards()
deepest = max(np.arange(POOL[1] - 9, POOL[1] + 9, .5), key=lambda z0: on_wall(z0, 5.)[0])      # the figs sit in the crack the water comes out of
for i in range(34):                                          # a fig that grows out of a crack
    f_ = on_wall(deepest + g.normal(0, 1.5), g0 + 3.4 + abs(g.normal(0, 1.9)))
    o = unit(np.array([-1., g.uniform(-.1, .9), g.normal(0, .7)]))
    x_ = unit(np.cross(o, [0, 1, .2]))
    green.add(f_ + [.15, 0, 0], x_ * .75, o * g.uniform(1.2, 1.9), sheet.box(2, 2), face=unit(o + [0, .8, 0]), col=(.45, .1, 0, 1), top=(1, .4, 0, 1))
for i in range(40):                                          # and green hair where it seeps
    f_ = on_wall(POOL[1] + g.normal(0, 4.2), g0 + g.uniform(1.0, 5.5))
    green.hang(f_ - [.10, 0, 0], np.array([0, 0, g.uniform(.4, .75)]), [-.12, -g.uniform(.6, 1.5), 0], sheet.box(1, 3), face=unit(np.array([-1, .5, 0])), col=(.75, .02, 0, 1), top=(.9, .15, 0, 1))
v, n, uv, c_, t = green.got()
land.shape('seep', v, n, t, 'twigs', c_, uv)
th = np.linspace(0, 2 * np.pi, 33)[:-1]
v = np.concatenate([[[POOL[0], LEVEL, POOL[1]]], np.stack([POOL[0] + np.cos(th) * 8.0, 0 * th + LEVEL, POOL[1] + np.sin(th) * 6.8], 1)])
land.shape('pool', v, np.tile([0., 1, 0], (33, 1)), np.array([[0, 1 + (i + 1) % 32, 1 + i] for i in range(32)]), 'pool')
land.picture('plants.png', sheet.done(), True)
say(len(straw), 'straw', len(fb), 'bushes far away')

# ------------------------------------------------------------ what the wind blows over the dune's edge
e_ = CREST[24::3]
long_e = np.arange(24, len(CREST), 3) * 1.
y_ = ndimage.maximum_filter1d(at(near, e_, NEAR), 3)
rows_ = [np.column_stack([e_[:, 0] + wind[0] * o, y_ + h, e_[:, 1] + wind[1] * o]) for o, h in ((-.6, -1.1), (1.2, .30), (5.0, 1.15), (9.5, 1.1))]
k = len(e_)
fade_ = step(0, 20, long_e - 24) * step(long_e[-1], long_e[-1] - 14, long_e)
land.shape('plume', np.concatenate(rows_), np.tile([0., 1, 0], (4 * k, 1)), np.array([[a_ * k + i, a_ * k + i + 1, (a_ + 1) * k + i] for a_ in range(3) for i in range(k - 1)] + [[a_ * k + i + 1, (a_ + 1) * k + i + 1, (a_ + 1) * k + i] for a_ in range(3) for i in range(k - 1)]),
           'plume', np.tile(np.column_stack([fade_, fade_, fade_, 0 * fade_ + 1]), (4, 1)), np.concatenate([np.column_stack([long_e, 0 * long_e + a_ / 3]) for a_ in range(4)]))

# ------------------------------------------------------------ fallen blocks, and small dark stones
for i in range(4):
    k = np.random.default_rng(300 + i)
    half = np.array([[1.0, .72, .8], [1.3, .52, .9], [.75, .85, .7], [1.1, .40, 1.0]][i])
    planes = [(unit(k.normal(0, 1, 3) * [1, .7, 1]), k.uniform(.62, .86)) for _ in range(7)]      # corners broken off

    def f(p_, i=i, half=half, planes=planes):
        d_ = np.abs(p_) - half * .80
        o = np.linalg.norm(np.maximum(d_, 0), axis=-1) + np.minimum(d_.max(-1), 0) - .07
        for w_, r_ in planes:
            o = smax(o, p_ @ w_ - r_ * np.abs(half * w_).sum() * .80, .025)
        lay = p_[..., 1] + .05 * noise(p_, 1.2, 310 + i, 2)
        return o + .055 * noise(p_, .55, 320 + i, 3) + .022 * np.clip(np.sin(lay * 15 + i) * 1.6, -1, 1) * step(-.2, .4, noise(p_, .9, 330 + i, 2)) + .06 * np.minimum(noise(p_, 1.3, 340 + i, 2), 0)
    v, n, t = kit.carve(f, (-1.7, -1.2, -1.5), (1.7, 1.3, 1.5), .06, .012)
    top_ = step(.55, .95, n[:, 1] + .3 * noise(v, .5, 350 + i, 2))
    c_ = np.stack([.45 + .55 * kit.nooks(f, v, n, .5, 4), .55 * step(.0, .5, noise(v, .8, 360 + i, 2)), top_ * .55, 0 * top_ + 1], 1)
    for j, off in enumerate((.022, .10)):
        t2, v2, n2, c2 = kit.thin_more(v, n, c_, t, off)
        land.shape('block%d_%d' % (i, j), v2, n2, t2, 'block', c2, kind=True)
foot_ = step(26, 3, d_solid) * step(.8, 2.4, d_solid) * step(3, 6, d_way) * step(4, 7, d_g) * step(9, 13, np.hypot(*(q - POOL).T).T)
blocks = strew(NEAR - 12, 2.3, foot_ ** 2 * (.06 + .5 * step(.05, .4, noise(q, 30, 371, 2))) * step(9, 4, big) + .004 * open_, 21, .7, over=NEAR - 12)
size_ = np.clip(.34 * g.pareto(1.9, len(blocks)) + .28, .25, 2.7) * (.7 + .5 * at(foot_, blocks, NEAR))
bk = g.choice(4, len(blocks))
lean_ = g.normal(0, .16, (len(blocks), 2))
for i in range(4):
    j = bk == i
    land.crowd('block%d' % i, feet_of(blocks[j]) + np.array([0, .20, 0]) * size_[j][:, None], [['block%d_0' % i], ['block%d_1' % i]], [24, 230], size_[j], lean=lean_[j], seed=30 + i, cell=48)
stamp(low_shade, near, NEAR, blocks[size_ > .55], size_[size_ > .55] * .95, size_[size_ > .55] * 1.9)
foot_shade(blocks, size_ * 2.3, .5)
v, n, t = plants.ball(1., 1, .30, 4)
v = v * [1, .55, .8]
land.shape('pebble', v, unit(n * [1, 1.6, 1]), t, 'pebble', np.ones((len(v), 4)) * [.95, 0, 0, 1], kind=True)
hamada = hamada_of(q, np.minimum(d_wall, d * .5), rim_bare=np.clip(1 - calm - step(.5, 2, big), 0, 1)) * step(5, 14, d_way)
peb = strew(NEAR - 12, .50, np.clip(hamada * .60 + .16 * foot_ + .012 * open_, 0, 1) * step(70, 40, np.minimum(d_way, 200)), 22, .55, over=NEAR - 12)
land.crowd('pebbles', feet_of(peb, .01), [['pebble']], [26], .035 + .05 * g.pareto(2.6, len(peb)).clip(0, 4), seed=40, cell=16)
say(len(blocks), 'blocks', len(peb), 'stones')

# ------------------------------------------------------------ what lies where: 1 dark gravel, 2 cracked mud, 3 pale sand, 4 coarse sand and grit; steep: rubble
PALE = lambda q_: step(.05, .4, noise(q_, 85, 95, 3)) * .8
lies_far = np.dstack([hamada_of(p, rock_far, 1 - sea) * .85, 0 * far, np.maximum(PALE(p) * (1 - sea), step(-.1, .35, noise(p, 700, 92, 3) + .25 * step(0, -900, x)) * .7 * step(300, 700, np.hypot(x, z))), step(30, 6, rock_far) * (.5 + .3 * noise(p, 40, 93, 3))])
bare = np.clip(1 - calm - step(1.5, 6, big), 0, 1)
lies_near = np.dstack([hamada * .85, lake, np.maximum(PALE(q) * bare, step(1.55, 1.05, e_lake) * .9) * (1 - lake), np.maximum(step(14, 2, d_solid) * (.55 + .4 * noise(q, 9, 96, 3)), .62 * step(2.6, .8, d_way) + .3 * step(.2, .5, noise(q, 20, 97, 3)) * bare)])
pictures(lies_far, lies_near, None, flat_shade)
say('pictures')
away = np.maximum(np.hypot(x, z) - 100, 60)
land.ground(far, near, .0055 * away * np.where(rock_far < -12, 60, 1), np.clip(.03 + .0050 * np.maximum(np.minimum(d_way, d_g) - 3, 0), .03, .34) * np.where(solid & (d_wall < -4), 60, 1), pieces=(5, 4))
clouds.puffs(land.file('puffs.png'), low=3800, high=4600, cover=.40, long=4200, flat=.35, seed=22, dense=.0016)
land.png_import('puffs.png')
from desert_sky import horizon                                # noqa: E402
horizon(land.file('horizon.png'))
land.png_import('horizon.png')
import desert_tiles                                            # noqa: E402
desert_tiles.make(land)
for name, (a_, b_) in dict(way=(30, 214), dune=(40, 206), roof=(-22, 122), bridge=(-28, -9), gorge=(122, -14), spring=(POOL[0] - 18, POOL[1] + 3), pool=POOL, lake=(-90, -140)).items():
    land.told['spots'][name] = [float(a_), float(at(near, np.array([[a_, b_]], float), NEAR)[0]), float(b_)]
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(near)
say('done')

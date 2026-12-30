"""The rainforest: red earth, giants on roots like walls, a roof of leaves with holes the sun falls through, and a river the colour of tea that comes down
over ledges. Real places it was looked at from: the lowland forest and the Maliau falls in Borneo, and the root bridges people grow in Meghalaya."""
import sys
import time

import numpy as np
from numba import njit
from PIL import Image
from scipy import ndimage

import clouds
import landkit as kit
import rainforest_plants as rp
import rainforest_things as things
import tiles
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, rain, rim, stamp, step, strew, table, unit
from plants import Cards, side_of
from rainforest_plants import Leafage, ring, stalked

SCANS = ['/mnt/project-files/cc0/scans-rainforest', '/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('rainforest')
one = lambda v, long, seed, o=3: noise(np.stack([np.asarray(v, float), 0 * np.asarray(v, float)], -1), long, seed, o)

STUFF = tiles.pile(SCANS, {
    'litter': ('ground_leaves-small-dark', .72, .78, (1.14, .90, .66), None, .5),
    'red': ('red_mud_stones', .92, .66, (1.04, .90, .84), None, .6),
    'wet': ('red_laterite_soil_stones', .95, .66, (1.12, .88, .74), None, .6),
    'sprouts': ('brown_mud_leaves_01', .72, .62, (.98, 1.0, .80), None, .4),
    'pebble': ('river_small_rocks', .55, .70, (1.10, .92, .74), None, .4),
    'ledge': ('mossy_rock', .60, .82, (1.14, .94, .76), None, .4),
    'moss': ('moss_ground', .66, .62, (.80, 1.0, .58), None, .5),
    'redbark': ('eucalyptus_bark', .95, 1.02, (1.14, .92, .78), None, .2),
    'palebark': ('bark_pale-rough', .45, .92, (1.0, 1.0, .90), None, .3),
    'mossbark': ('jolcham_oak_bark_01', .60, .86, (.96, 1.0, .82), None, .2),
    'figbark': ('bark_bluegum', .60, 1.02, (1.04, .98, .86), None, .3),
    'rot': ('bark_dead-trunk', .70, .66, (1.08, .92, .76), None, .2),
    'beach': ('sand_01', .7, .84, (1.06, .95, .80), None, .7),
}, land.file('tiles.png'), {'crowns': tiles.crowns(4, (.075, .115, .055), (.17, .235, .095), None, 560, (9, 20))}, '/tmp/scr/tiles_rf.jpg')
say('tiles', STUFF)

# ------------------------------------------------------------ the lie of the land
SCARP = lambda z: -182 + 20 * one(z, 150, 3) + 9 * one(z, 40, 4)                       # west of it lies the low land, and then the sea
COAST = lambda z: -900 + 150 * one(z, 620, 5) + 46 * one(z, 170, 6) + 400 * np.exp(-((z + 190) / 340) ** 2)      # a bay before the lookout
STAIR = lambda z: 36 + .85 * np.maximum(z - 46, 0) + .55 * np.maximum(-34 - z, 0)      # the step in the land the river falls over
POOL = 22.
LOOK = np.array([-157., -142.])


def ground(p):
    x, z = p[..., 0], p[..., 1]
    h = 25.5 + 4.5 * noise(p, 95, 11, 3) + 13 * noise(p, 420, 12, 3) * step(120, 420, np.hypot(x, z))
    h = h + 20 * step(-5, 27, x - STAIR(z)) + 60 * step(180, 1050, x) * (1 + .7 * noise(p, 330, 13, 4)) + 34 * step(160, 900, np.abs(z)) * (.6 + noise(p, 300, 14, 4)) * step(-400, 100, x)
    h = h + 16 * np.exp(-((x + 138) ** 2 + (z + 150) ** 2) / 78 ** 2)
    # the basin's rim far in the east, a wall with a flat top, and ridges in the north and south that go down to the sea
    rim_ = 1330 + 190 * noise(np.stack([z, 0 * z], -1), 700, 15, 4) + .10 * np.abs(z + 200)
    e = x - rim_
    h = h + (330 * step(-60, 46, e) + 250 * step(-560, -40, e) ** 1.8 + 70 * noise(p, 260, 16, 4) * step(0, 160, e))
    crest = noise(p + 90 * noise(p, 500, 17, 2)[..., None], 620, 18, 6, .5, kind='crest')
    h = h + step(-620, -1500, z) * step(-1250, -300, x) * step(900, 100, x) * (60 + 430 * crest) + step(760, 1600, z) * step(-1200, -350, x) * (30 + 300 * crest)
    low = 5.2 + 2.6 * noise(p, 160, 19, 3) + 9 * step(-420, 0, x - SCARP(z)) ** 2
    west = step(13, -15, x - SCARP(z)) * (1 - step(-700, -1250, z) * .9) * (1 - step(860, 1350, z) * .9)
    h = h * (1 - west) + low * west
    sea = step(40, -130, x - COAST(z) + 420 * step(-1200, -1700, z) + 420 * step(1200, 1700, z))
    return h * (1 - sea) - 9 * sea


p = table(FAR)
x, z = p[..., 0], p[..., 1]
far = ground(p)
hard = 1 - .8 * step(60, 260, far) * (np.hypot(x, z) > 420)
far = rain(far, CELL_FAR, 200000, hard, 3, carries=2.2, bites=.28, steps=80)
q = table(NEAR)
X, Z = q[..., 0], q[..., 1]
say('land', far.max())

WAY = curve([(70, 268), (60, 225), (41, 190), (47, 155), (30, 122), (15, 92), (12, 64), (3, 40), (-7, 20), (-10, 8), (-15, -5), (-34, -27), (-62, -39), (-90, -62), (-106, -92), (-127, -118), (-148, -139), (-151, -174), (-124, -214), (-112, -268)], 1.)
arc = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(WAY, axis=0), axis=1))])
where = lambda a, b: arc[np.linalg.norm(WAY - [a, b], axis=1).argmin()]
WAY_H = ndimage.gaussian_filter1d(np.interp(arc, [0, where(41, 190), where(30, 122), where(12, 64), where(-7, 20), where(-15, -5), where(-62, -39), where(-106, -92), where(-148, -139), where(-151, -174), arc[-1]],
                                            [31, 30, 28.4, 26.2, 24.05, 24.1, 28.6, 35.2, 41.2, 40.2, 34.]), 5, mode='nearest')
STREAM = curve([(268, 40), (200, 20), (140, 26), (106, 8), (86, -4), (68, 3), (52, 8), (40, 5.2), (31, 4.6), (18, 4), (0, 8), (-12, 9), (-28, 12), (-48, 22), (-78, 34), (-110, 34), (-140, 44), (-172, 46), (-190, 50), (-228, 60), (-268, 66)], 1.)
arc_s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(STREAM, axis=0), axis=1))])
s_at = lambda a, b: arc_s[np.linalg.norm(STREAM - [a, b], axis=1).argmin()]
TIERS = things.TIERS                                          # (how far behind the front it stands, how high its top is)
LEVEL = np.interp(arc_s, [0, s_at(140, 26), s_at(49.6, 8), s_at(49, 8), s_at(39.6, 5), s_at(39, 5), s_at(31, 5), s_at(30.4, 5), s_at(-31, 13), s_at(-48, 22), s_at(-110, 34), s_at(-172, 46), s_at(-187, 50), s_at(-191, 50), arc_s[-1]],
                  [50, 47.5, TIERS[2][1] + .15, TIERS[1][1] + .15, TIERS[1][1] + .1, TIERS[0][1] + .15, TIERS[0][1] + .1, POOL, POOL, 20.6, 18.0, 15.4, 14.6, 4.0, 2.6])

# ------------------------------------------------------------ the ground one walks on
d, s, side = line_far(q, WAY)
dr, sr, _ = line_far(q, STREAM)
lev = np.interp(sr, arc_s, LEVEL)
near = finer(far)
near = near * rim(NEAR, 60.) + finer(far) * (1 - rim(NEAR, 60.))
near += (.8 * noise(q, 26, 41, 3) + .22 * noise(q, 6.5, 42, 3)) * rim(NEAR, 30.)
scarp = X - SCARP(Z)
open_look = np.exp(-(np.linalg.norm(q - LOOK, axis=-1) / 13.) ** 4)
near = near + (41.2 + .12 * noise(q, 5, 43, 2) - near) * open_look * step(-4, 3, scarp)
wh = np.interp(s, arc, WAY_H)
on = step(15, 2.6, d) ** 1.25
near = near + (wh - near) * on * step(-6, 4, scarp)
near = near + .10 * noise(q, 2.6, 44, 3) * step(1.2, 2.6, d) - .13 * step(1.7, .9, d) - .10 * np.exp(-((d - .74) / .20) ** 2) * (.6 + .8 * noise(q, 9, 45, 2)) + .16 * np.exp(-((d - 2.3) / .5) ** 2)
# roots push up under the way: low steps across it
hump = np.abs(noise(np.stack([s, side * d * .35], -1), 7.5, 46, 2))
near += .10 * step(.05, .0, hump) * step(3.2, 1.0, d) * (noise(q, 24, 47, 2) > 0)
# the river's bed, the pool, the ledges
front = things.front(q)
tier = things.steps(q)                                        # the ledges behind the carved cliff's face
near = near * (1 - things.mask(q)) + tier * things.mask(q)
w = 2.6 + .9 * noise(np.stack([sr, 0 * sr], -1), 22, 48, 2) + 2.4 * step(s_at(8, 6), s_at(-4, 8), sr) * step(s_at(-52, 24), s_at(-34, 14), sr)
pool = np.minimum(np.hypot((X - 14) / 1.05, Z - 4) - 14.2 - 1.6 * noise(q, 12, 49, 2), 99)
wet = np.minimum(dr - w, np.where(X < 34, pool, 99))           # under 0: under water
lev = np.where((X < 33) & (X > -34) & (wet < 9), POOL, lev)
gorge = step(14, .3, wet) ** 1.6 * (X < 32) + step(5, .3, wet) * (X >= 32)
near = near + (np.minimum(near, lev + .42 + .30 * noise(q, 7, 50, 3) + .09 * np.maximum(wet, 0)) - near) * gorge * (1 - .92 * on * step(1, 4, wet))
near = np.where(wet < .6, np.minimum(near, lev + .35 * step(-.6, .8, wet) - (.25 + .55 * step(0, 3, -wet) + 1.5 * step(3, 10, -wet) * (pool < 0)) * step(.8, -.5, wet)), near)
k = rim(NEAR, 24.)
near = near * k + finer(far) * (1 - k)
far, near = join_tables(far, near)
land.floor_at = lambda xz: np.where(np.abs(xz).max(1) < NEAR / 2 - 1, at(near, xz, NEAR), at(far, xz, FAR))
h_at = lambda a, b: float(at(near, np.array([[a, b]], float), NEAR)[0])
up = lambda s_, dy=0.: np.column_stack([s_[:, 0], at(near, s_, NEAR) + dy, s_[:, 1]])
say('near', h_at(*LOOK), h_at(12, 4))

# ------------------------------------------------------------ the big single things: ledges, gate of roots, bridge, fallen giant
gate_i = int(np.argmin(np.linalg.norm(WAY - [29, 119], axis=1)))
bridge_i = int(np.argmin(np.linalg.norm(WAY - [-10, 8.5], axis=1)))
log_i = int(np.argmin(np.linalg.norm(WAY - [-46, -33], axis=1)))
solid = things.build(land, near, WAY, WAY_H, gate_i, bridge_i, POOL, say, log_i)

# ------------------------------------------------------------ the giants
pic = rp.sheet()
land.picture('plants.png', pic, True)
C = rp.CELLS
say('leaves')
crowns = [C['crown0'], C['crown1'], C['crown2']]
GIANTS = [rp.giant(1, 50., 1.25, 6, 5.6, 6.0, 30., None, boxes=[crowns[0], crowns[2]], crown=11.5, card=6.2, cards=7),
          rp.giant(2, 60., .92, 5, 3.4, 3.6, 41., None, boxes=[crowns[1], crowns[0]], crown=10.5, card=5.8, mossy=.18, thick=.15),
          rp.giant(3, 42., .74, 5, 3.2, 3.3, 24., None, boxes=[crowns[2], crowns[1]], crown=9.5, card=5.6, cards=7, thick=.14, mossy=.75),
          rp.giant(4, 47., 1.55, 7, 6.6, 7.4, 27., None, boxes=[crowns[2], crowns[0]], crown=12.5, card=6.4, cards=8, thick=.21, lean=.035, mossy=.65)]
SLIMS = [rp.slim(11, 17., .12, 3.4, [crowns[1]], card=2.5, cards=6),
         rp.slim(12, 12., .085, 2.8, [crowns[2], crowns[0]], heaps=3, card=2.2, cards=6, bend=.09),
         rp.slim(13, 22., .17, 4.4, [crowns[0]], heaps=5, card=2.9, cards=6),
         rp.slim(14, 15., .13, 3.2, [crowns[1], crowns[2]], heaps=4, card=2.5, cards=5, stilts=9, stilt=2.3),      # on tiptoe
         rp.slim(15, 5.4, .045, 1.5, [C['palmate']], heaps=4, card=1.9, cards=2, bend=.08, lift=.35)]
pics_, sizes = [], []


def tree(name, o, bark, sprite_too=True):
    for i in range(3):
        v, n, t, c = o['trunk'][i]
        land.shape('%s_%d' % (name, i), v, n, t, bark, c, kind=True)
        v, n, t, c, uv = o['leaves'][i]
        land.shape('%s_l%d' % (name, i), v, n, t, 'crown', c, uv, kind=True)
    if sprite_too:
        v, n, t, c = o['trunk'][1]
        lv, ln, lt, lc, luv = o['leaves'][0]
        big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
        pics_.append(sprite([(v / big, n, t, np.full(len(v), .04)), (lv / big, ln, lt, lc[:, 0] * .72 + .28, luv)], .5, 128, pic))
        sizes.append(big)


for i, b in enumerate(('redtrunk', 'paletrunk', 'mosstrunk', 'redtrunk')):
    tree('giant%d' % i, GIANTS[i], b)
for i in range(5):
    tree('slim%d' % i, SLIMS[i], 'slimtrunk', i == 2)
# crowns from outside, for the slopes far away: heaps without a trunk
for k_, sd in ((0, 1), (1, 2)):
    g = np.random.default_rng(sd)
    cd = Cards()
    for j in range(64):
        y = 1 - 1.15 * (j + .5) / 64
        a = j * 2.39996
        r_ = np.sqrt(max(1 - y * y, 0))
        o = np.array([np.cos(a) * r_, y, np.sin(a) * r_])
        c_ = o * [.40, .40, .40] * g.uniform(.80, 1.10) + [0, .47, 0]
        e = unit(np.cross(o, g.normal(0, 1, 3)))
        s_ = .115 * g.uniform(.8, 1.3)
        cd.add(c_ - np.cross(o, e) * s_, e * s_, np.cross(o, e) * s_ * 2, crowns[(j + k_) % 3], face=unit(o + [0, .3, 0]), col=(np.clip(.45 + .5 * y, .15, 1), 0, 0, 1))
    lv, ln, luv, lc, lt = cd.got()
    pics_.append(sprite([(lv, ln, lt, lc[:, 0] * .72 + .28, luv)], .4, 128, pic))
    sizes.append(20. + 3 * k_)
pics_.append(clump(pics_[5:7], 4, 7, .62))
sizes.append(40.)
while len(pics_) < 8:
    pics_.append(pics_[-1])
    sizes.append(sizes[-1])
land.picture('trees.png', np.concatenate([np.concatenate(pics_[:4], 1), np.concatenate(pics_[4:8], 1)], 0), True)
sizes = np.array(sizes)
say('trees', sizes.round(1))

# ------------------------------------------------------------ where they stand
g = np.random.default_rng(8)
HERO = np.array([(34., 176, 3), (54, 171, 1), (30, 150, 0), (60, 146, 2), (18, 137, 1), (45, 112, 2), (4, 104, 0), (27, 82, 3), (-4, 72, 1), (24, 58, 2), (-14, 42, 0), (20, 34, 2),
                 (-28, 22, 1), (-27, -8, 3), (4, -24, 0), (-22, -48, 0), (-52, -24, 1), (-60, -58, 3), (-86, -40, 0), (-104, -62, 2), (-84, -84, 1), (-124, -92, 0), (-104, -122, 3), (-132, -140, 1),
                 (-136, -168, 0), (52, 210, 0), (76, 196, 3), (30, 215, 1), (-170, -168, 1)])
free = step(7.5, 9.5, d) * step(3, 6, wet) * (1 - things.mask(q) * step(-7, 0, front)) * step(3, 9, np.abs(scarp + 3)) * (np.linalg.norm(q - LOOK, axis=-1) > 15)
free = free * (np.linalg.norm(q - WAY[gate_i], axis=-1) > 11)
west_ = np.arctan2(np.abs(Z - LOOK[1]), np.maximum(LOOK[0] + 6 - X, .1))
open_view = step(1.10, .95, west_) * step(-84, -66, scarp) * (X < LOOK[0] + 6)            # what stood right before the lookout has slid down with the slope
free = free * (1 - open_view)
view = (scarp > -70) & (scarp < 0) & (np.abs(Z - LOOK[1]) < 60)                         # before the lookout only low ones
places = strew(NEAR - 8, 11.5, free, 21, 3., over=NEAR - 8)
places = places[np.linalg.norm(places[:, None] - HERO[None, :, :2], axis=-1).min(1) > 9.5]
kind = g.choice(4, len(places), p=[.27, .20, .36, .17])
places, kind = np.concatenate([HERO[:, :2], places]), np.concatenate([HERO[:, 2].astype(int), kind])
size = g.uniform(.82, 1.12, len(places))
size[:len(HERO)] = 1
low_wood = at(scarp, places, NEAR) < 0
kind[low_wood & (kind != 2)] = np.where(g.random((low_wood & (kind != 2)).sum()) < .75, 2, 0)
size *= 1 - .46 * step(5, -14, at(scarp, places, NEAR))     # the wet woods of the low land are lower, one looks out over them
yaw = g.random(len(places)) * 2 * np.pi
feet = up(places, -.10)
for i in range(4):
    m = kind == i
    for part in ('giant%d_%d', 'giant%d_l%d'):                 # trunk and crown apart: beside one the crown is far above the picture
        land.crowd(part[:-2].rstrip('_') % i, feet[m], [[part % (i, j)] for j in range(3)], [17, 44, 100], size[m], yaw[m], seed=i, cell=16)
tall_ = size * np.array([o['tall'] for o in GIANTS])[kind]
wide_ = size * np.array([o['wide'] for o in GIANTS])[kind]
apart = lambda a, r_: np.linalg.norm(a[:, None] - places[None], axis=-1).min(1) > r_ if len(a) else np.zeros(0, bool)

sl_free = step(3.4, 4.6, d) * step(1.6, 3.2, wet) * (1 - things.mask(q) * step(-5, 1, front) * .9) * step(2, 6, np.abs(scarp + 3)) * (np.linalg.norm(q - LOOK, axis=-1) > 11) * (np.linalg.norm(q - WAY[gate_i], axis=-1) > 5.5)
dry_low = step(1, 4, wet) * (near > 1.)
sl_free = np.where(scarp < -14, dry_low * step(-14, -20, scarp), sl_free * (1 - open_view))      # a closed roof of lower trees at the foot of the slope
sp = strew(NEAR - 8, 3.7 + 1.0 * (scarp < -14), sl_free * np.where(scarp < -14, 1, step(130, 80, d) * .85), 22, 2., over=NEAR - 8)
sp = sp[apart(sp, 2.6)]
sk = g.choice(5, len(sp), p=[.24, .22, .14, .12, .28])
ss = g.uniform(.75, 1.2, len(sp))
low_ = at(scarp, sp, NEAR) < -10
sk[low_ & (sk == 4)] = 0
ss[low_] *= 1.22
for i in range(5):
    m = sk == i
    for part in ('slim%d_%d', 'slim%d_l%d'):
        land.crowd(part[:-2].rstrip('_') % i, up(sp[m], -.05), [[part % (i, j)] for j in range(3)], [[13, 34, 85], [13, 34, 85], [13, 34, 95], [14, 34, 85], [11, 26, 60]][i], ss[m], seed=30 + i, cell=16)
say(len(places), 'giants', len(sp), 'slim ones')

away = np.hypot(x, z)
outside = np.maximum(np.abs(x), np.abs(z)) > NEAR / 2
dry = far > 1.2
lowland = step(0, -20, x - SCARP(z))
fp = strew(FAR - 60, 11.5 - 3.4 * lowland * step(700, 500, away) + 5 * step(330, 560, away) * (1 - .5 * lowland) + 11 * step(560, 1100, away), np.where(outside & dry, step(1250, 950, away + 260 * step(0, 700, x) + 300 * step(300, 700, z)), 0), 13, 2.2, over=FAR - 60)
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .5, fp[:, 1]])
away_p = np.hypot(fp[:, 0], fp[:, 1])
fk = np.where(g.random(len(fp)) < step(560, 760, away_p), 7, np.where(g.random(len(fp)) < .22 - .13 * at(lowland, fp, FAR), g.integers(0, 4, len(fp)), g.integers(5, 7, len(fp))))
fs = g.uniform(.78, 1.18, len(fp)) * np.where(fk > 4, 1.05, .82) * (1 - .40 * step(5, -40, fp[:, 0] - SCARP(fp[:, 1]))) * (1 - .62 * step(330, 70, fp[:, 0] - COAST(fp[:, 1])))
ff[:, 1] += np.where((fk > 4) & (fk < 7), 9 * fs, 0)                # crowns without a trunk hang as high as the others' crowns
in_cells = np.stack([kind % 4, kind // 4], 1)
land.crowd('far_in', feet, [[], ['sprite']], [100, 9000], size * sizes[kind], 0., sprite=in_cells, paint='far_trees', cell=16)
land.crowd('far_trees', ff, [['sprite']], [9000], fs * sizes[fk], 0., sprite=np.stack([fk % 4, fk // 4], 1), paint='far_trees', cell=256)
# between the giants of the near ground, seen from the lookout: the lower crowns that close the roof
fill = strew(NEAR - 8, 5.6, step(-12, -26, scarp) * dry_low, 23, 1.5, over=NEAR - 8)          # only down there: from below one would see that they hang in the air
fk2 = g.integers(5, 7, len(fill))
fs2 = g.uniform(.50, .75, len(fill))
fy = 4. + 7 * g.random(len(fill))
land.crowd('fill', up(fill) + np.column_stack([0 * fy, fy, 0 * fy]), [[], ['sprite']], [6, 9000], fs2 * sizes[fk2], 0., sprite=np.stack([fk2 % 4, fk2 // 4], 1), paint='far_trees', cell=16)
say(len(fp), 'trees far', len(fill), 'crowns between')

# ------------------------------------------------------------ the roof of leaves: where the sun comes through
GAPS = [(40, 160, 3.4), (22, 118, 2.4), (32, 100, 3.6), (2, 88, 2.6), (14, 70, 3.2), (-2, 52, 3.0), (-22, -34, 3.4), (-44, -52, 3.), (-72, -66, 3.6), (-100, -88, 3.), (-118, -122, 3.4), (50, 190, 3.2), (36, 136, 2.6), (6, 38, 2.4), (-34, -46, 2.2)]
lid = np.zeros((N, N))
for (a_, b_), w_ in zip(np.concatenate([places, fill, sp[ss > .9]]), np.concatenate([wide_ * .56, 12 * fs2 / .7, np.full((ss > .9).sum(), 3.2)])):
    r_ = w_ * 1.0 / CELL_NEAR
    cx, cz = (a_ / NEAR + .5) * (N - 1), (b_ / NEAR + .5) * (N - 1)
    i0, i1, j0, j1 = int(max(cz - r_, 0)), int(min(cz + r_ + 2, N)), int(max(cx - r_, 0)), int(min(cx + r_ + 2, N))
    zz, xx = np.mgrid[i0:i1, j0:j1]
    e = np.hypot(zz - cz, xx - cx) / r_
    lid[i0:i1, j0:j1] = 1 - (1 - lid[i0:i1, j0:j1]) * (1 - .80 * step(1.02, .62, e))
open_ = 1 - lid
for a_, b_, r_ in GAPS:
    e = np.hypot(X - a_, Z - b_) / r_
    open_ = np.maximum(open_, step(1.25, .70, e + .30 * noise(q, 2.4, 71, 2)))
open_ = np.maximum(open_, step(5.5, -5, pool) * .96)
open_ = np.maximum(open_, step(24, 13, np.linalg.norm(q - LOOK, axis=-1)))
open_ = np.maximum(open_, step(-1, 7, 12 - np.abs(scarp + 6)) * .8)
sky = np.clip(ndimage.gaussian_filter(open_, 7 / CELL_NEAR) * 1.35 - .06, 0, 1)
sky = np.maximum(sky, step(20, 9, np.linalg.norm(q - LOOK, axis=-1)))
sky = np.maximum(sky, .92 * step(4, -4, pool))


@njit(cache=True)
def _seen(h, eye, level, i, j, goals, k):
    """does somebody at (i, j) see any of the goals over the ground between"""
    y = h[i, j] + eye
    for a, b in goals:
        n = max(abs(a - i), abs(b - j), 1)
        if n * k > 16:
            continue
        for s in range(1, n):
            f = s / n
            if h[int(i + (a - i) * f + .5), int(j + (b - j) * f + .5)] > y + (level - y) * f:
                break
        else:
            return True
    return False


# from where one sees the pool: elsewhere it needs no mirror (blue in roof.png). From more than 16 m the plants on its banks hide it, looked at along the whole way
few = max(1, round(2. / CELL_NEAR))
low_h = ndimage.minimum_filter(near, few)[::few, ::few].copy()
goals_ = np.argwhere(((wet < -.3) & (X < 34) & (X > -34) & (np.abs(Z) < 45))[::few, ::few])[::7]
mirror_ = np.array([[_seen(low_h, 2.2, float(POOL), i, j, goals_, few * CELL_NEAR) for j in range(low_h.shape[1])] for i in range(low_h.shape[0])])
mirror_ = ndimage.binary_dilation(mirror_, iterations=2)
mirror_ = np.kron(mirror_, np.ones((few, few)))[:N, :N]
say('the pool is seen from %.1f %% of the ground' % (100 * mirror_.mean()))
land.picture('roof.png', (np.dstack([np.clip(open_, 0, 1), sky, mirror_]) * 255 + .5).astype(np.uint8))
# the widest holes get a beam of their own: x, y of the leaves there, z, radius
soft = ndimage.gaussian_filter(open_, 1.3 / CELL_NEAR)
tops = (soft == ndimage.maximum_filter(soft, int(7 / CELL_NEAR))) & (soft > .50) & (d < 46) & (pool > 7) & (np.linalg.norm(q - LOOK, axis=-1) > 24) & (scarp > 14)
beams = [[a_, h_at(a_, b_), b_, r_] for a_, b_, r_ in GAPS]
for i_, j_ in np.argwhere(tops):
    if min(np.hypot(X[i_, j_] - b[0], Z[i_, j_] - b[2]) for b in beams) > 5:
        beams.append([float(X[i_, j_]), h_at(X[i_, j_], Z[i_, j_]), float(Z[i_, j_]), .9 + 1.6 * float(soft[i_, j_] - .5) * 2])
for a_, b_ in ((8, -4), (16, 12), (22, 0), (10, 8)):
    beams.append([a_, POOL, b_, 2.2])
land.told['beams'] = np.round(np.array(beams, float), 2).tolist()
say(len(beams), 'beams; open', round(float(open_[(d < 30)].mean()), 3), 'sky', round(float(sky[d < 4].mean()), 3))

exec(open(kit.os.path.join(kit.os.path.dirname(kit.os.path.abspath(__file__)), 'rainforest_floor.py')).read())

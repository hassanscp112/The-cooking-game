"""The cliffs by a cold sea: green tops with heather, walls of level layers, a cove, a great bay with a waterfall that the storm blows back up, stacks, and waves.
Real places it was looked at from: the layered cliffs of Moher, the stack Dun Briste and the blowhole beside it (Ireland), the falls that go over the edge of Skye (Scotland)."""
import sys
import time

import numpy as np
from PIL import Image
from scipy import ndimage

import cliffs_clouds
import cliffs_plants as plants
import cliffs_rock as rock
import cliffs_shape as shape
import cliffs_stones as stones_
import cliffs_things as things
import clouds
import landkit as kit
import sea
import tiles
import landbuild
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, N, NEAR, at, finer, join_tables, line_far, noise, rim, step, strew, table, unit

SCANS = ['/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('cliffs')

# ------------------------------------------------------------ stuffs of its own
TILES = {
    'turf': ('leafy_grass', .62, .62, (.86, 1.04, .72), None, .8),
    'grass': ('Ground037', .66, .56, (.84, 1.04, .66), None, .75),
    'path': ('coast_sand_01', .55, .86, (1.02, .98, .92), None, .6),
    'flag': ('Rock023', .55, .84, (1.05, 1.0, .92), None, .4),
    'shale': ('Rock050', .6, 1.10, (.98, 1., 1.02), None, .3),
    'lichen': ('mossy_rock', .70, .95, (1.02, 1., .84), None, .3),
    'black': ('Rock030', .6, .80, (.94, 1., 1.02), None, .3),
    'shingle': ('gray_rocks', .5, .80, (1.0, 1.0, .98), None, .3),
    'weed': ('coast_sand_rocks_02', .6, .80, (.96, 1., .84), None, .4),
    'peat': ('ground_mud-dark', .7, .80, (1.05, .95, .86), None, .5),
}
IS = tiles.pile(SCANS, TILES, land.file('tiles.png'), {'heath': plants.heath_tile(), 'wood': tiles.crowns(4, (.09, .13, .09), (.17, .22, .13), None, 640, (8, 17))}, '/tmp/lands_cliffs_tiles.jpg')
say(IS)

# ------------------------------------------------------------ the land from far
p = table(FAR)
x, z = p[..., 0], p[..., 1]
e, _ = shape.coast(p)
whole = np.concatenate([shape.ROAD_FAR[0][::-1], shape.ROAD[::4], shape.ROAD_FAR[1]])
d, _, side = line_far(p, whole)
tops = np.minimum(shape.top(p, e, d, -side), shape.cove(p))
under = shape.bed(p, e)
walk_far = np.where(e > 0, tops, under)
far = np.where(e > -40, tops, under)
say('far', walk_far.max())

# ------------------------------------------------------------ and near
q = table(NEAR)
en, sn, tn = rock.field(q)
dr, sr, _ = line_far(q, shape.ROAD)
ds, ss, _ = line_far(q, shape.STAIR)
db, sb, _ = line_far(q, shape.BROOK)
wall_there = tn > 3.0
band = (np.abs(en) < 16) & wall_there
flat = q[band]
high_ = np.maximum(tn[band] - .8, 0)
out_top, out_foot = np.zeros(q.shape[:2]), np.zeros(q.shape[:2])
out_top[band] = rock.push(np.stack([flat[:, 0], high_, flat[:, 1]], 1), sn[band], tn[band])
out_foot[band] = rock.push(np.stack([flat[:, 0], 0 * high_ + .3, flat[:, 1]], 1), sn[band], tn[band])
bed = shape.bed(q, en)
shingle = 1.6 + .095 * np.minimum(en, 0) + .22 * noise(q, 6, 81, 3) + .5 * np.exp(-((en + 7) / 2.6) ** 2)
in_cove = np.linalg.norm(q - np.array([-18, 152]), axis=-1)
bed = np.maximum(bed, np.where(en < 0, shingle * step(56, 34, in_cove) + bed * step(34, 56, in_cove), bed))
# the land itself: road, path, brook
h = tn.copy()
soft = ndimage.gaussian_filter(h, 9)
h = h + (soft - h) * step(7, 1.6, dr)
h -= .14 * step(1.8, .8, dr) - .08 * np.exp(-((dr - 2.1) / .5) ** 2) + .06 * np.exp(-((dr - .75) / .2) ** 2)
hs = np.interp(ss, *(lambda s_: (s_, ndimage.gaussian_filter1d(at(h, shape.STAIR, NEAR), 6, mode='nearest')))(np.arange(len(shape.STAIR)) * .5))
h = h + (hs - h) * step(2.2, .7, ds)
over_ = line_far(shape.ROAD, shape.BROOK)[0] > 8.0           # how high the road lies at each of its metres: over the brook's hollow it goes straight on
road_y = np.interp(np.arange(len(shape.ROAD)), np.nonzero(over_)[0], at(h, shape.ROAD, NEAR)[over_])
road_ = np.interp(sr, np.arange(len(shape.ROAD)), road_y)
h, _ = shape.groove(q, h)
bu, bw = stones_.on_bridge(q)
h = np.where(np.abs(bu) > 1.45, h + (road_ - h) * step(4.5, 1.7, dr) * step(1.45, 1.75, np.abs(bu)) * step(14, 9, np.abs(bu)), h)      # the road runs level up to the slabs that lie over the brook
i_ = int(np.argmin(np.linalg.norm(shape.ROAD - stones_.crossing()[0], axis=1)))
bridge_y, bridge_up = road_y[i_] + .03, (road_y[i_ + 3] - road_y[i_ - 3]) / 6
cam = stones_.in_camp(q)
camp_y = float(at(h, shape.CAMP[None], NEAR)[0])
h = h + (camp_y - h) * step(5.5, 3., cam) * .85             # people sit there, so it is nearly level
pillars, pillar_tops = stones_.columns()
land_ = en > 0
walk = np.where((en + np.where(band, out_top, 0) > .6) & (land_), h, np.where(en > 0, h, bed))
walk = np.where(wall_there, np.where(en + np.where(band, out_top, 0) > .3, h, bed), np.where(en > 0, h, bed))
near = np.where(en > 0, h, bed)                              # the jump between them lies inside the rock and is left out: see `off`
near = near - np.where(wall_there, .4 * step(4.2, 3.5, en) * (en > 0), 0)      # its edge dives under the rock's own top
k = rim(NEAR, 30.)
near = np.where(np.abs(near - finer(far)) < 12, near * k + finer(far) * (1 - k), near)
near = np.where((k <= 0) & (en > 7), finer(far), near)
walk = np.where((en > 4) & (near > 0), near, walk)
far, near = join_tables(far, near)
sea_near = np.where(wall_there, np.where(en + np.where(band, out_foot, 0) > 0, np.maximum(tn, 1.), bed), walk)
under_arch = (np.abs(q[..., 0] - rock.ARCH[0]) < rock.ARCH[2] + 1.5 + .4 * np.maximum(np.abs(q[..., 1] - 66) - 4, 0)) & (q[..., 1] > 30) & (q[..., 1] < 100)
for cx, cz, w_, _, deep_ in rock.CAVES:
    under_arch |= ((q[..., 0] - cx) / deep_) ** 2 + ((q[..., 1] - cz) / w_) ** 2 < 1.1
sea_near = np.where(under_arch, -5., sea_near)
sea_near = stones_.stand_on(pillar_tops, q, sea_near)
walk = stones_.stand_on(pillar_tops, q, walk)
sea_far = walk_far.copy()
inner = np.abs(p).max(-1) < NEAR / 2
ij = lambda a: ((a / NEAR + .5) * (N - 1)).round().astype(int).clip(0, N - 1)
sea_far[inner] = sea_near[ij(p[inner][:, 1]), ij(p[inner][:, 0])]
say('near')

# ------------------------------------------------------------ the rock
tops_of_rock = []
for i, (mid, lods) in enumerate(rock.build()):
    v, n, t, *_ = lods[0]
    tops_of_rock.append(v[t][(n[t][:, :, 1] > .55).all(1) & (v[t][:, :, 1] > 6).all(1)])
    land.lone('rock%d' % i, mid, [[(v, n, t, 'cliff', c, uv)] for v, n, t, c, uv in lods], [42, 120, 9000])
say('rock', [sum(v for k_, v in land.tris.items() if k_.startswith('rock') and k_.endswith('_%d_0' % i)) for i in range(3)])
for i, m in enumerate((shape.LINE[:, 1] > 292, shape.LINE[:, 1] < -292)):
    l = shape.LINE[m]
    e1, _ = shape.coast(l)
    g_ = unit(np.gradient(l, axis=0))
    inn = l + np.stack([-g_[:, 1], g_[:, 0]], 1) * 16. * (1 if shape.coast(l[:1] + np.array([[-g_[0, 1], g_[0, 0]]]) * 16.)[0][0] > 0 else -1)
    hh = lambda w: shape.top(w, np.maximum(shape.coast(w)[0], 0), line_far(w, whole)[0], np.ones(len(w)))
    cut_ = np.linspace(0, len(l), 9).astype(int)
    for j in range(8):
        a, b = cut_[j], min(cut_[j + 1] + 1, len(l))
        v, n, t, c, uv = rock.far_wall(l[a:b], hh(l[a:b]), hh(inn[a:b]), 110 + i, gap=7. if (j < 3) == (i == 1) or (j > 4) == (i == 0) else 14.)
        land.shape('coast%d_%d' % (i, j), v, n, t, 'cliff', c, uv)
strip = np.zeros((1024, 4))
strip[:, 0] = np.convolve(np.concatenate([rock.OUT[-6:], rock.OUT, rock.OUT[:6]]), np.ones(5) / 5, 'same')[6:-6] * .5 + .5
strip[:, 1] = rock._luck(rock.WHICH, 0 * rock.WHICH, 21)
strip[:, 2] = np.clip(.5 + (np.roll(rock.OUT, 1) - np.roll(rock.OUT, -1)) * 1.2, 0, 1)      # over 1/2: the upper side of a ledge, under: its belly
strip[:, 3] = rock._luck(rock.WHICH, 0 * rock.WHICH, 22)
land.picture('beds.png', (np.tile(strip[:, None], (1, 4, 1)) * 255 + .5).astype(np.uint8), True)

# ------------------------------------------------------------ what lies where
slope = lambda h_, c: np.hypot(*np.gradient(h_, c))
sl = slope(np.where(e > 0, tops, tops), CELL_FAR)
def heather(p, e, d):
    """where it grows: in big fields with small bays, not on the trodden grass by the road and along the edge"""
    return step(-.03, .10, .8 * noise(p, 150, 120, 2) + .55 * noise(p, 34, 126, 4) + .30 * step(10, 60, d) - .20 - .30 * step(26, 6, e))


heath_f = heather(p, e, d) * step(4, 9, d) * step(5, 14, e)
wood_f = step(.12, .30, noise(p, 420, 121, 4) + .5 * step(500, 1300, x) - .30) * step(300, 460, np.hypot(x, z)) * step(60, 200, e) * step(.7, .5, sl)
lies_far = np.dstack([heath_f * (1 - wood_f), wood_f, step(.05, .3, noise(p, 70, 122, 3)) * .8 * (1 - wood_f), (e < 2).astype(float)])
sn_ = slope(h, CELL_NEAR)
dc, _, _ = line_far(q, shape.TO_CAMP)
path_ = np.maximum(step(1.9, .8, dr) * (.82 + .5 * noise(q, 2.2, 123, 3)) - .45 * np.exp(-(dr / .30) ** 2) * (noise(q, 7, 124, 2) > -.1), step(1.0, .45, ds) * (.9 + .5 * noise(q, 1.6, 125, 3)))
path_ = np.maximum(path_, np.maximum(step(.9, .4, dc) * (.8 + .5 * noise(q, 1.8, 144, 3)), step(3.2, 2.0, cam) * (.75 + .5 * noise(q, 1.5, 145, 3))))
heath = heather(q, en, dr) * step(4, 9, dr) * step(5, 14, en) * step(2.5, 5, db) * step(4, 8, ds) * step(5, 9, cam) * step(1.5, 3, dc)
long_ = np.clip(.5 + .9 * noise(q, 15, 127, 3) - .5 * step(12, 4, en), 0, 1) * step(2, 3.4, dr)
stones = np.maximum((en < .5).astype(float), np.maximum(step(3.4, 1.6, tn), step(1.4, .7, db)))
lies_near = np.dstack([path_, long_, heath, stones])

# what grows: how much heather (r), how high the grass (g), sea pinks and vetch (b), wet ground with cotton grass and rushes (a)
rim_ = step(15, 5, en) * step(.5, 1.5, en)
bare = np.maximum(path_ * 1.4, stones)
wet = step(.10, .32, noise(q, 40, 128, 3) + .55 * step(16, 3, db) - .12) * step(1.2, 2.4, db) * step(14, 30, en) * step(3, 6, dr)
tall = np.clip(.16 + .30 * step(3, 9, dr) * step(3, 14, en) * (1 + 1.3 * noise(q, 13, 129, 3)) + .34 * step(.55, .8, long_) * step(6, 16, en) * step(3, 8, dr) + .25 * wet, 0, 1) * step(3.3, 4.4, cam) * step(.5, 1.2, dc)
pinks = np.clip((rim_ * 1.0 + .35 * step(40, 15, en)) * step(.02, .22, noise(q, 9, 130, 3) + .10 * rim_), 0, 1) * step(1.5, 3, dr)
land.picture('grows.png', (np.clip(np.dstack([heath * (1 - bare), tall * (bare < .4), pinks * (bare < .4), wet * (bare < .4)]), 0, 1) * 255 + .5).astype(np.uint8))
plants.sheet(land)

top_near = walk.copy()
top_far = walk_far.copy()
land.pictures(np.where(e > 0, tops, under), np.where(near > 0, near, walk), lies_far, lies_near, top_far, top_near)
say('shade')
dist = np.maximum(np.hypot(x, z) - 60, 40)
near_tol = np.clip(.03 + .006 * np.maximum(np.minimum(dr, ds * 1.5) - 3, 0), .03, .45)
near_tol = np.where(near < 0, .35, np.minimum(near_tol, .06 + .3 * step(8, 20, en)))
off = {NEAR: (wall_there & (np.abs(en - 1.2) < 2.2)) | (bed < -5.2) & (en < 0), FAR: e < 3}
few = landbuild.few
GROUND = []


def few_up_to_the_edge(h_, wide, tol, must, hole):
    """the ground ends under the rock's own top: a step down there makes corners along that line, and what lies beyond is left out"""
    o = off[wide]
    v, t = few(h_ - 25. * o, wide, np.where(ndimage.binary_erosion(o, iterations=3), 1e4, tol), must & ~o if must is not None else None, hole)
    i = np.round((v[:, [0, 2]] / wide + .5) * (N - 1)).astype(int)
    t = t[~o[i[:, 1], i[:, 0]][t].any(1)]
    if wide == NEAR:
        GROUND.append(v[t])
    return v, t


landbuild.few = few_up_to_the_edge
off[FAR] = np.where(np.abs(z) < 316, e < 5, off[FAR])
land.ground(far, near, .0052 * dist, near_tol)
say('triangles', land.tris['near'], land.tris['far'])
things.brook(land)
things.fall(land)
things.surf(land, sea_near)
land.told['line'] = np.round(np.column_stack([shape.ROAD[:, 0], at(near, shape.ROAD, NEAR), shape.ROAD[:, 1]]), 2).tolist()
sea.lay(land, sea_far, sea_near, high=1.7, long=62., comes=-9.)
say('sea')
clouds.puffs(land.file('puffs.png'), low=900, high=1700, cover=.42, long=2100, flat=.8, seed=12, dense=.012)
land.png_import('puffs.png')
cliffs_clouds.fleet(land.file('fleet.png'))
land.png_import('fleet.png')
clouds.horizon(land.file('horizon.png'), [(.95, .004, 5, .5)], 12, 9.)
land.png_import('horizon.png')

# ------------------------------------------------------------ what stands on it
ground_at = lambda p: at(near, p, NEAR)
(fine_, plain_) = stones_.camp(ground_at)
mid = np.array([shape.CAMP[0], camp_y, shape.CAMP[1]])
land.lone('camp', mid, [[(v, n, t, 'stone', c)] for v, n, t, c in (fine_, plain_)], [34, 300])
v, n, t, c = stones_.bridge(bridge_y, bridge_up)
land.lone('bridge', np.array([*stones_.crossing()[0]])[[0, 0, 1]] * [1, 0, 1] + [0, bridge_y, 0], [[(v, n, t, 'stone', c)]], [160])
v, n, t, c = pillars
land.lone('pillars', np.array([-30., 2., 171.]), [[(v, n, t, 'pillar', c)]], [9000])
g = np.random.default_rng(77)
rocks = []
for i in range(3):
    for j, (t, v, n, c) in enumerate(stones_.boulder(150 + i * 7, ((1., .62, .8), (1.05, .5, .72), (.8, .7, .85))[i])):
        land.shape('boulder%d_%d' % (i, j), v, n, t, 'boulder', c, None, kind=True)
beach = step(-1.5, .3, sea_near) * step(2.6, 1.4, near) * step(60, 40, in_cove) * (en < 0) * (np.linalg.norm(q - stones_.STEPS[40], axis=-1) > 9)
foot_ = (en < -1.0) & (en > -6) & wall_there & ~under_arch & (sea_near < 1.2)
b1 = kit.strew(NEAR - 20, 1.5, beach * .30, 151)
b2 = kit.strew(NEAR - 20, 2.6, foot_ * .55 * (noise(q, 24, 152, 2) > .02), 153)
b3 = kit.strew(NEAR - 40, 21., ((en > 9) & (dr > 5) & (db > 4) & (cam > 9)) * .5, 154)
size_ = np.concatenate([g.uniform(.3, .95, len(b1)), g.uniform(.9, 2.1, len(b2)), g.uniform(.35, .9, len(b3))])
bp = np.concatenate([b1, b2, b3])
by = np.concatenate([at(near, b1, NEAR), np.full(len(b2), -.35), at(near, b3, NEAR)]) - .16 * size_
kind_ = g.integers(0, 3, len(bp))
for i in range(3):
    j = kind_ == i
    land.crowd('boulder%d' % i, np.stack([bp[j, 0], by[j], bp[j, 1]], 1), [['boulder%d_%d' % (i, k_)] for k_ in range(3)], [7, 24, 190], size_[j], seed=155 + i, cell=32)
leaf_ = stones_.leaf_sheet(land)
yaw_ = -np.arctan2(stones_.WIND[1], stones_.WIND[0])
for i, (tall, wide_, where) in enumerate(((3.5, 4.0, [(24, 27), (92, -88), (76, 236)]), (2.8, 3.4, [(58, -34), (88, 150), (66, -243)]))):
    names = stones_.thorn(land, 'thorn%d' % i, 160 + i, tall, wide_, leaf_)
    w = np.array(where, float)
    land.crowd('thorn%d' % i, np.stack([w[:, 0], at(near, w, NEAR) - .06, w[:, 1]], 1), names, [22, 420], g.uniform(.86, 1.12, len(w)), yaw_ + g.normal(0, .10, len(w)), seed=162 + i, cell=64)
for i, l, hh, m, h_ in stones_.isles():
    v, n, t, c, uv = rock.far_wall(np.concatenate([l, l[:3]]), np.concatenate([hh, hh[:3]]), np.full(len(l) + 3, h_), 170 + i, gap=12. if i == 0 else 6., rows=6)
    land.shape('isle%d' % i, v, n, t, 'cliff', c, uv)
    k_ = len(l) // 40
    ring = np.stack([l[::k_, 0], hh[::k_], l[::k_, 1]], 1)
    inner_ = np.stack([m[0] + (ring[:, 0] - m[0]) * .45, 0 * ring[:, 0] + h_ * 1.10 + 3 * noise(ring[:, [0, 2]], 40, 171, 2), m[1] + (ring[:, 2] - m[1]) * .45], 1)
    cap = np.concatenate([ring, inner_, [[m[0], h_ * 1.12, m[1]]]])
    q_ = len(ring)
    a_ = np.arange(q_)
    b_ = (a_ + 1) % q_
    t = np.concatenate([np.stack([a_, b_, b_ + q_], 1), np.stack([a_, b_ + q_, a_ + q_], 1), np.stack([a_ + q_, b_ + q_, 0 * a_ + 2 * q_], 1)])
    t = things.upward(cap, t)
    land.shape('isle%d_top' % i, cap, np.tile([0, 1., 0], (len(cap), 1)), t, 'cliff', np.tile([.95, 1., 0, .5], (len(cap), 1)), np.stack([cap[:, 0] / 64, cap[:, 1] / 64], 1))
walk = np.where((np.abs(bu) < stones_.LONG) & (np.abs(bw) < stones_.OVER), np.maximum(walk, bridge_y + bridge_up * bu), walk)
say('stones')
feet = plants.lay(np.where(off[NEAR], -90, walk), np.concatenate(GROUND))
feet = plants.lay(feet, np.concatenate(tops_of_rock), True)
feet = np.where(feet < -50, walk, feet)
solid = (stones_.stand_on(pillar_tops, q, np.full_like(walk, -99.)) > -90) | (np.abs(bu) < stones_.LONG) & (np.abs(bw) < stones_.OVER)      # slabs and columns: one stands on them, not on the ground under them
land.save(np.where((np.abs(feet - walk) < 2.5) & ~solid, feet, walk))       # people, carts and grass stand on the triangles one sees
land.tris = {k_: v for k_, v in land.tris.items() if not k_.startswith(('rock', 'coast'))}
say('done')

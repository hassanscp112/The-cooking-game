"""The red canyon: a cart's way along a dry river between striped walls seventy metres high, a gate with a boulder stuck in it, and behind it a green place.
Real places it was looked at from: Charyn canyon in Kazakhstan (its shape), the red and the rose valley of Cappadocia (its stripes), the Dades valley (trees between red walls)."""
import os
import sys
import time

import numpy as np
from scipy import ndimage
from scipy.spatial.distance import cdist

import canyon_rock as rock
import canyon_things as things
import clouds
import landkit as kit
import tiles
import landbuild
from landbuild import Land
from landkit import FAR, NEAR, at, curve, finer, join_tables, line_far, noise, rim, stamp, step, strew, table, unit

SCANS, LANDS = '/mnt/project-files/cc0/scans', '/mnt/project-files/cc0/scans-lands'
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
QUICK = 'quick' in sys.argv                                    # coarse walls, to try the shape of the land
land = Land('canyon')

# ------------------------------------------------------------ its stuffs
TILES = {
    'earth': ('red_laterite_soil_stones', .62, 1.75, (1.06, .98, .90), None, .6),
    'gravel': ('gray_rocks', .55, .92, (1.12, .98, .86), None, .4),
    'track': ('Ground079S', .75, .78, (1.08, .86, .74), None, .5),
    'mud': ('mud_cracked_dry_03', .62, .78, (1.06, .86, .74), None, .5),
    'dry': ('grass_path_2', .70, .86, (1.16, .98, .66), None, .6),
    'hard': ('Rock023', .25, 1.0, (1., 1., 1.), None, .5),
    'soft': ('rock_04', .30, .9, (1., 1., 1.), None, .5),
    'green': ('Ground037', .62, .66, (.94, 1.02, .66), None, .7),
    'bark': ('bark_dark-rough', .55, 1.05, (1.05, .98, .88), None, 0.),
    'drift': ('bark_dead-trunk', .30, 1.05, (1.05, .98, .88), None, .2),
    'scree': ('terrain_red_01', .55, 1.9, (1.16, .88, .74), None, .4),
}
rock.once('tiles', (TILES, os.path.exists(land.file('tiles.png'))), lambda: tiles.pile([SCANS, LANDS], TILES, land.file('tiles.png')), False)
land.picture('layers.png', rock.picture(), True)
say('tiles')

# ------------------------------------------------------------ far land
p = table(FAR)
x, z = p[..., 0], p[..., 1]
FLOOR = lambda p: .9 + .5 * noise(p, 90, 5, 2)
h, e, q_ = rock.once('far', 0, lambda: rock.high(p))
floor_far = FLOOR(p) + 4 * step(-12, 3, e) ** 2
far = np.maximum(ndimage.gaussian_filter(np.maximum(h, floor_far), .75), floor_far)      # no saw teeth where a cliff falls between two points
top_flat = step(rock.CUT + 4, rock.CUT + 60, e)
far += top_flat * (4.5 * noise(p, 240, 6, 3) + 1.2 * noise(p, 60, 7, 3)) * step(rock.CUT + rock.BENCH, rock.CUT + rock.BENCH - 40, e)
say('far', far.max())

# ------------------------------------------------------------ the ground one walks on
q = table(NEAR)
RIVER = curve([(34, 330), (12, 262), (22, 214), (-2, 176), (-26, 146), (-4, 112), (24, 84), (24, 52), (19, 24), (14, 6), (-4, -20), (-14, -44), (-2, -72), (8, -98), (34, -126), (30, -152), (44, -186), (24, -226), (8, -262), (-46, -370)], 1.)
WAY = curve([(26, 330), (0, 262), (4, 214), (-22, 182), (-6, 146), (12, 118), (2, 94), (12, 66), (20, 40), (17, 14), (6, -10), (-4, -34), (-14, -58), (-18, -84), (0, -112), (16, -140), (22, -172), (36, -204), (4, -246), (-6, -300)], 1.)
hn, en, qn = rock.once('near', 0, lambda: rock.high(q, True))
pil = np.max(np.stack(rock.pillars(q)), 0)
zs = q[:, 0, 1]                                                # the walls do not stand quite where their line was drawn: look where the middle between them is
soft_ = ndimage.gaussian_filter(np.maximum(en, pil * (pil > -3) - 9 * (pil <= -3)), 2)
about = np.abs(q[..., 0] - np.interp(-zs, -rock.MAIN[:, 1], rock.MAIN[:, 0])[:, None])
middle = ndimage.gaussian_filter1d(q[0, np.where(about < 24, ndimage.gaussian_filter(en, 2), 99).argmin(1), 0], 9)


def keep_off(line, by, off):
    """in the gate the line runs `by` metres beside the middle, and nowhere nearer to the rock than `off`"""
    m = np.interp(line[:, 1], zs, middle)
    g = step(-104, -82, line[:, 1]) * step(40, 18, line[:, 1]) * (np.abs(line[:, 1]) < 250)
    x = line[:, 0] + (m + by - line[:, 0]) * g
    for _ in range(40):
        close = step(-off - .6, -off + .6, at(soft_, np.column_stack([x, line[:, 1]]), NEAR)) * (np.abs(line[:, 1]) < 250) * (1 - g)
        x = x + (m - x) * .12 * ndimage.gaussian_filter1d(close, 4)
    return np.column_stack([ndimage.gaussian_filter1d(x, 3), line[:, 1]])


WAY, RIVER = keep_off(WAY, -1.1, 3.6), keep_off(RIVER, 1.0, 6.5)
inside = np.maximum(en, pil)                                   # over 0: rock stands here
d, s, side = line_far(q, WAY)
dr, sr, _ = line_far(q, RIVER)
cone = noise(np.stack([q[..., 0], q[..., 1]], -1), 24, 8, 2)
floor = FLOOR(q) + step(-13, 3, inside) ** 2.2 * (2.6 + 2.6 * cone) + .22 * noise(q, 11, 9, 3) + .07 * noise(q, 2.4, 10, 2) * step(1.6, 4, d)
floor += step(-7, 1, inside) * .6 * noise(q, 4, 11, 2, kind='lump')
river_wide = lambda s, z: 4.6 + 1.7 * noise(np.stack([s, 0 * s], -1), 42, 12, 2) - 1.6 * step(40, 10, z) * step(-60, -30, z)
w = river_wide(sr, q[..., 1])
bank = step(w + .9, w - .5, dr + .5 * noise(q, 5, 13, 2))      # the river has cut its bed into the ground: a step as high as a knee
bars = noise(np.stack([sr / 2.4, dr], -1), 8, 14, 2)
floor = floor - bank * (.78 + .20 * np.cos(np.clip(dr / np.maximum(w, .1), 0, 1) * np.pi) - .22 * bars)
even = ndimage.gaussian_filter(floor, 5)
way_long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(WAY, axis=0), axis=1))])
way_high = ndimage.gaussian_filter1d(at(even, WAY, NEAR), 5)
level = even + (np.interp(s, way_long, way_high) - even) * step(3.6, 1.9, d)      # a cart must stand upright on it
floor += (level - floor) * step(4.6, 1.5, d) * .95
floor -= (.10 * step(1.7, .8, d) - .09 * np.exp(-((d - 2.0) / .45) ** 2) + .07 * np.exp(-((d - .75) / .2) ** 2))
# behind the gate a little water still runs, and seeps away between the stones before it gets there
wet = RIVER[(RIVER[:, 1] < -108) & (RIVER[:, 1] > -262)]
wet = wet + np.stack([noise(np.column_stack([wet[:, 1], 0 * wet[:, 1]]), 17, 31, 2) * 2.6, 0 * wet[:, 1]], 1)
wet_long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(wet, axis=0), axis=1))])
wet_wide = (.95 + .45 * noise(np.column_stack([wet_long, 0 * wet_long]), 13, 32, 2)) * step(0, 16, wet_long) + .12
wet_high = ndimage.gaussian_filter1d(at(floor, wet, NEAR), 6)
wet_high = np.minimum.accumulate(wet_high[::-1])[::-1] - .16
dt, st, _ = line_far(q, wet)
far_ = dt / np.interp(st, wet_long, wet_wide)
here = step(1, 4, st) * step(-262, -258, q[..., 1])
floor = np.where(far_ < 3, np.minimum(floor, np.interp(st, wet_long, wet_high) - .22 + .24 * far_ ** 2 + 9 * (1 - here)), floor)
EDGE = rock.CUT * qn
over = en > EDGE + 2.4                                         # the flat land over the rim
plain = finer(far)
top = np.where(over, np.maximum(hn, 0) - .95 * step(EDGE + 7.5, EDGE + 3.4, en) + step(EDGE + 2.4, EDGE + 40, en) * (1.1 * noise(q, 34, 15, 3) + .3 * noise(q, 6, 16, 2)), 0)
near = np.where(over, top, floor)
k = rim(NEAR, 36.)
near = near * k + np.where(over, plain, FLOOR(q)) * (1 - k)
far, near = join_tables(far, near)
land.floor_at = lambda xz: at(near, xz, NEAR)
# the net of the ground: what lies wholly inside the rock is thrown away, and the edge up on the rim is carried on inwards so that no net has to climb the cliff
past = en - EDGE
there = ndimage.distance_transform_edt(~over, return_distances=False, return_indices=True)
sure = k > .99
carried = ~over & sure & (en > np.maximum((4 + EDGE) * .5, EDGE - 4))
mesh = np.where(carried, near[there[0], there[1]] - 1.4 * np.clip((2.4 - past) / 2, 0, 1), near)
gone = ~over & (en > 4.6) & (past < .6) & sure
foot = gone & ~carried
ij_ = np.argwhere(foot)                                        # the foot of a wall can stand further back than the plan says: only what the rock itself covers may go
p_ = q[foot]
deep = np.min([rock.solid(np.column_stack([p_[:, 0], mesh[foot] + up, p_[:, 1]])) for up in (0, .4)], 0)
gone[ij_[:, 0], ij_[:, 1]] = deep > .35
buried = gone
gone = np.where(carried, gone, ndimage.binary_erosion(gone, iterations=1))
say('hidden ground', gone.mean())
SPREAD = np.array([(i / 6, j / 6, (6 - i - j) / 6) for i in range(7) for j in range(7 - i)])
_few = landbuild.few


def few_seen(h, wide, tol, must=None, hole=None):
    v, t = _few(h, wide, tol, must, hole)
    if wide == NEAR:
        ij = np.round((v[:, [0, 2]] / NEAR + .5) * (len(h) - 1)).astype(int)
        inner = np.round(np.einsum('ki,tic->tkc', SPREAD, ij[t].astype(float))).astype(int)
        t = t[~gone[inner[..., 1], inner[..., 0]].all(1)]
        climbs = (np.ptp(v[t][..., 1], axis=1) > 8) & carried[ij[t][..., 1], ij[t][..., 0]].any(1)      # none goes up from the floor to the rim: the rock stands there
        say('ground that climbed the cliffs', climbs.sum())
        t = t[~climbs]
    return v, t


landbuild.few = few_seen
say('near', near.max())

# ------------------------------------------------------------ the walls
cell, offs = (.8, (.25, .6, 1.6)) if QUICK else (.42, (.075, .30, 1.0))
pieces = rock.walls(-256, 256, 32., cell, offs)
say('carved', len(pieces))
B = near                                                       # the ground that the shade is measured from: at the walls' feet it goes on into the rock


def painted(v, n, o):
    flat = v[:, [0, 2]] + n[:, [0, 2]] * 1.4
    return np.stack([.22 + .78 * o, 0 * o, 0 * o, np.clip((v[:, 1] - at(B, flat, NEAR)) / 120, 0, 1)], 1)


much, whole = [0, 0, 0], {}
for name, lods in pieces:                                      # two slabs and both their halves make one piece: fewer draws
    z0, side = name.split('_')
    whole.setdefault('%d_%s' % (int(z0) // 64, side), []).append(lods)
for name, them in sorted(whole.items()):
    lods = []
    for l in zip(*them):
        n_ = np.cumsum([0] + [len(a[0]) for a in l])
        lods.append([np.concatenate([a[i] for a in l]) for i in range(3)] + [np.concatenate([a[3] + b for a, b in zip(l, n_)])])
    if len(lods[0][3]) < 60:
        continue
    v0 = lods[0][0]
    land.lone('wall_' + name, (v0.min(0) + v0.max(0)) / 2, [[(v, n, t, 'wall', painted(v, n, o))] for v, n, o, t in lods], [16, 80, 9000])
    for i, l in enumerate(lods):
        much[i] += len(l[3])
say('walls', len(whole), much)

# ------------------------------------------------------------ what grows, and what has fallen down
g = np.random.default_rng(77)


def kinds(to):
    sheet = things.sheet()
    pic = sheet.done()
    to.picture('plants.png', pic, True)
    out = things.trees(to, sheet, pic)
    things.low_plants(to, sheet)
    things.stones(to)
    things.driftwood(to)
    return out


names, sizes = things.again(land, 'kinds', kinds)
say('kinds')
stand = lambda p, down=0.: np.column_stack([p[:, 0], at(near, p, NEAR) - down, p[:, 1]])
free = (inside < -1.2) & (d > 3.4)
lush = step(-92, -112, q[..., 1])                              # behind the gate it is green
by_water = np.where(lush > 0, step(1.6, 2.6, dt) * step(16, 6, dt), 0)
rows = strew(NEAR - 6, 2.7, np.clip(free * lush * by_water * step(-.18, .05, noise(q, 34, 61, 2)) * step(-.02, .10, noise(q, 11, 60, 1)), 0, 1), 61, 2.)
rows = np.column_stack([rows, g.choice(3, len(rows))])
orchard = strew(NEAR - 6, 6.6, np.clip(free * lush * step(5, 8, dt) * (inside < -3.5) * .55 * step(-.1, .2, noise(q, 40, 62, 2)), 0, 1), 62, 1.5)
orchard = orchard[np.linalg.norm(orchard[:, None] - rows[None, :, :2], axis=-1).min(1) > 3.2]
orchard = np.column_stack([orchard, 3 + g.choice(2, len(orchard))])
upon = strew(NEAR - 10, 11., np.where(over, .42 * step(-.1, .3, noise(q, 50, 63, 2)) * step(EDGE + 3.4, EDGE + 5, en), .10 * free * (lush < .1) * (inside < -3) * (dr > w + 2) * step(.0, .3, noise(q, 30, 64, 2))), 63, 1.2)
upon = np.column_stack([upon, 5 + g.choice(2, len(upon))])
places = np.concatenate([rows, orchard, upon])
kind = places[:, 2].astype(int)
size = np.where(kind < 3, g.uniform(.62, 1.10, len(kind)), np.where(kind < 5, g.uniform(.75, 1.12, len(kind)), g.uniform(.60, 1.20, len(kind))))
feet = stand(places[:, :2], .12)
yaw = g.random(len(kind)) * 6.28
for i, name in enumerate(names):
    j = kind == i
    land.crowd(name, feet[j], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], [15, 50], size[j], yaw[j], seed=i, cell=16)
woods = step(26, 12, line_far(p, rock.MAIN)[0]) * (e < -5) * (np.maximum(np.abs(x), np.abs(z)) > NEAR / 2) * (z < -200) * (z > -1100)
far_places = strew(FAR - 60, 8., np.clip(woods * .8, 0, 1), 64, 2.)
heath = strew(FAR - 60, 26., .22 * (e > rock.CUT + 6) * (np.maximum(np.abs(x), np.abs(z)) > NEAR / 2) * step(420, 330, np.hypot(x, z)) * step(-.1, .3, noise(p, 170, 65, 3)), 65, 1.2)
fp = np.concatenate([far_places, heath])
fk = np.concatenate([np.where(g.random(len(far_places)) < .45, 7, g.choice(5, len(far_places), p=[.28, .24, .24, .12, .12])), 5 + g.choice(2, len(heath))])
fs = g.uniform(.7, 1.15, len(fp))
cells = lambda k: np.stack([k % 4, k // 4], 1)
land.crowd('far_trees_in', feet, [[], ['sprite']], [50, 9000], size * sizes[kind], 0., sprite=cells(kind), paint='far_trees', cell=16)
land.crowd('far_trees', np.column_stack([fp[:, 0], at(far, fp, FAR) - .4, fp[:, 1]]), [['sprite']], [9000], fs * sizes[fk], 0., sprite=cells(fk), paint='far_trees', cell=256)
say(len(rows), 'poplars', len(orchard), 'apricot trees', len(upon), 'junipers', len(fp), 'far')


stood = []


def low(name, gap, much, seed, small, large, until, cell=16, tries=.9, sink=.02, lies=False, **more):
    a = strew(NEAR - 24, gap, np.clip(much, 0, 1), seed, tries)
    if lies:                                                   # flat leaves lie as the ground lies, or a slope cuts through them
        more['lean'] = np.stack([at(near, a - o, NEAR) - at(near, a + o, NEAR) for o in (np.array([.6, 0]), np.array([0, .6]))], 1) / 1.2
    size = g.uniform(small, large, len(a))
    if name in things.BROAD:                                   # two tufts that stand in each other cross, for whoever looks down on them
        r = things.BROAD[name] * size
        ok = np.ones(len(a), bool)
        for b, r2 in stood + [(a, r)]:
            i, j = (x.ravel() for x in np.nonzero(cdist(a, b) < r[:, None] + r2 + .04))
            ok[i[j < i] if b is a else i] = False
        a, size = a[ok], size[ok]
        stood.append((a, r[ok]))
    land.crowd(name, stand(a, sink), [[name]], [until], size, seed=seed, cell=cell, **more)
    return len(a)


off_way = step(2.0, 3.2, d) * (inside < -.4)
dry = off_way * (1 - lush)
patch = lambda long, seed, a=.05, b=.35: step(a, b, noise(q, long, seed, 3))
count = [
    low('feather', 1.5, np.where(over, .62 * patch(18, 70, -.1, .3) * step(150, 60, d), .34 * dry * (1 - bank) * patch(12, 71)), 71, .85, 1.45, 30),
    low('tuft', 1.3, np.where(over, .3 * patch(9, 72), .55 * off_way * lush * patch(9, 73, -.25, .1) + .16 * dry * patch(9, 74)) * step(110, 50, d), 72, .8, 1.35, 30),
    low('rush', .55, off_way * step(2.1, 1.3, far_) * (far_ > .95) * here * patch(7, 75, -.35, 0), 73, .6, 1.1, 46),
    low('wormwood', 3.0, np.where(over, .45 * patch(30, 76), .42 * dry * (1 - bank) * patch(20, 77, -.05, .3)) * step(170, 80, d), 74, .7, 1.5, 70),
    low('thyme', 2.0, np.where(over, .35 * patch(12, 78), .16 * dry * (inside > -9)) * step(100, 50, d), 75, .6, 1.2, 44),
    low('thorn', 5.0, .32 * dry * (1 - bank) * patch(26, 79, -.1, .3) * ~over + .10 * over, 76, .7, 1.35, 64),
    low('rhubarb', 4.6, .34 * dry * patch(17, 80, 0, .3) * (inside < -2.5) * ~over, 77, .55, 1.0, 60, lies=True),
]
v = np.concatenate([l[0][0] for _, l in pieces])               # capers hang out of cracks in the cliffs
n = np.concatenate([l[0][1] for _, l in pieces])
e_ = at(en, v[:, [0, 2]], NEAR)
m = (np.abs(n[:, 1]) < .25) & (v[:, 1] > 3.5) & (v[:, 1] < 30) & (e_ < 16) & (at(d, v[:, [0, 2]], NEAR) < 46) & (g.random(len(v)) < .5)
v, n = v[m], n[m]
pick, have = [], np.zeros((0, 3))
for i in g.permutation(len(v))[:3000]:
    if len(pick) < 56 and (len(have) == 0 or np.linalg.norm(have - v[i], axis=1).min() > 4.5):
        pick.append(i)
        have = np.vstack([have, v[i]])
land.crowd('caper', v[pick] - n[pick] * .10, [['caper']], [46], g.uniform(.6, 1.25, len(pick)), np.arctan2(n[pick, 0], n[pick, 2]), seed=78, cell=32)
say('low plants', count, len(pick))
foot = step(-9, -1.5, inside) * (inside < .5) * ~over          # what has broken off lies at the walls' feet, a little of it further out
br = strew(NEAR - 12, 1.7, np.clip(foot * .30 * patch(22, 81, -.2, .2) + .035 * ~over * (inside < -4), 0, 1) * step(2.4, 3.4, d), 81, 1.6)
bs = .28 + 2.5 * g.random(len(br)) ** 4.2
ok = at(d, br, NEAR) > 2. + bs * 1.1
br, bs = br[ok], bs[ok]
bk = g.integers(0, 3, len(br))
bow = g.normal(0, .16, (len(br), 2))
for i in range(3):
    j = bk == i
    land.crowd('block%d' % i, stand(br[j]) - np.column_stack([0 * bs[j], bs[j] * .20, 0 * bs[j]]), [['block%d_%d' % (i, l)] for l in range(3)], [9, 30, 120], bs[j], lean=bow[j], seed=82 + i, cell=32)
co = strew(NEAR - 20, .75, np.clip(bank * .55 * patch(8, 86, -.2, .2) + .10 * ~over * (inside < 0) * step(1.7, 1.9, d) * step(3.2, 2.4, d), 0, 1) * step(1.5, 1.9, d) * step(90, 40, d), 86, 1.)
ck = g.integers(0, 2, len(co))
cs = .06 + .20 * g.random(len(co)) ** 2.5
for i in range(2):
    j = ck == i
    land.crowd('cobble%d' % i, stand(co[j], .02), [['cobble%d' % i]], [26], cs[j], seed=88 + i, cell=16)
logs = np.array([(-17., 128.), (14., -104.), (27., 72.)])
land.crowd('log0', stand(logs[:2], .10), [['log0_0'], ['log0_1']], [14, 120], [1., .85], np.array([.5, 2.3]), seed=91)
land.crowd('log1', stand(logs[2:], .05), [['log1_0'], ['log1_1']], [14, 90], 1., np.array([1.2]), seed=92)
say(len(br), 'blocks', len(co), 'cobbles')

# ------------------------------------------------------------ the boulder in the gate, the trickle, and what comes when it pours
gz = -31.
gx = np.arange(-40, 40, .1)
hy = np.arange(10, 17, .5)
air_ = (rock.solid(np.stack(np.broadcast_arrays(gx[:, None], hy[None], gz), -1)) < 0).mean(1) > .5
mid = np.interp(-gz, -rock.MAIN[:, 1], rock.MAIN[:, 0])
c = np.argmin(np.abs(gx - mid) + 99 * ~air_)
lo, hi = c, c
while air_[lo - 1]:
    lo -= 1
while air_[hi + 1]:
    hi += 1
told = [round(float(at(inside, WAY, NEAR)[np.abs(WAY[:, 1]) < 250].max()), 1)]
mid = things.boulder(land, near, ((gx[lo], gz), (gx[hi], gz + 1.4)), 9.2)
say('boulder', np.round(mid, 1), 'the gate is', round(gx[hi] - gx[lo], 1), 'wide there; the way comes as near to the rock as', told[0])
v, uv, t = things.ribbon(wet, wet_wide * 1.12, wet_high, 4)
land.shape('trickle', v, np.tile([0, 1., 0], (len(v), 1)), t, 'trickle', np.column_stack([1 - np.abs(uv[:, 0]), step(0, 14, uv[:, 1]), 0 * v[:, 0], 0 * v[:, 0] + 1]), uv)
m = (RIVER[:, 1] < 256) & (RIVER[:, 1] > -258)
line = RIVER[m][::3]
s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(RIVER, axis=0), axis=1))])[m][::3]
w_ = river_wide(s_, line[:, 1])
al = unit(np.gradient(line, axis=0))
al = np.stack([-al[:, 1], al[:, 0]], 1) * (w_ + 1.3)[:, None]
brim = np.minimum(at(near, line + al, NEAR), at(near, line - al, NEAR)) - .10
v, uv, t = things.ribbon(line, w_ + .7, ndimage.gaussian_filter1d(ndimage.minimum_filter1d(brim, 3), 2), 4)
land.shape('flood', v, np.tile([0, 1., 0], (len(v), 1)), t, 'flood', np.column_stack([1 - np.abs(uv[:, 0]), 0 * v[:, 0] + 1, 0 * v[:, 0], 0 * v[:, 0] + 1]), uv)
say('water', things.cascades(land, line, w_ + .7, en, EDGE))

# ------------------------------------------------------------ what lies where. far: dry grass, gravel, woods, scree. near: way, gravel, mud, grass
slope = lambda h, c: np.hypot(*np.gradient(h, c))
flat_top = step(rock.CUT, rock.CUT + 12, e)
df, _, _ = line_far(p, rock.MAIN)
lies_far = np.dstack([flat_top * (.62 + .5 * noise(p, 130, 21, 3)), step(9, 4, df) * (z < 330), step(34, 8, df) * step(-90, -200, z) * (e < -3) * .9, step(-9, -1, e) * (e < 4) * .8])
way = step(1.9, .9, d) * (.80 + .5 * noise(q, 2.2, 22, 3)) - .5 * np.exp(-(d / .34) ** 2) * (noise(q, 7, 23, 2) > -.1)
low = ndimage.gaussian_filter(floor, 6) - floor
mud = (1 - lush) * bank * step(-.05, .28, noise(np.stack([sr / 1.6, dr], -1), 13, 24, 2)) * step(w - .6, w - 2, dr)
grass = np.where(over, .62 + .5 * noise(q, 40, 25, 3) + .3 * noise(q, 8, 26, 2), .20 * step(.1, .4, noise(q, 26, 27, 3)) * (1 - lush) + lush * step(26, 9, dt) * (.50 + .55 * noise(q, 9, 28, 3) + .3 * step(7, 2, dt)) * (inside < 0))
lies_near = np.dstack([way, np.clip(bank * 1.1, 0, 1), mud, grass])

# ------------------------------------------------------------ and write it all
top_near = np.where(over, near, np.maximum(near, hn))
top_far = far.copy()
stamp(top_near, near, NEAR, places[:, :2], size * sizes[kind] * .95, size * np.array([3.1, 2.7, 2.9, 6.4, 5., 5., 5.])[kind])
stamp(top_near, near, NEAR, br[bs > .7], bs[bs > .7] * .55, bs[bs > .7] * 1.15)      # narrower than the block, so that its shadow begins under it
stamp(top_far, far, FAR, far_places, fs[:len(far_places)] * sizes[fk[:len(far_places)]] * .8, np.full(len(far_places), 6.))
dist = np.maximum(np.hypot(x, z) - 60, 40)
dist_way = np.minimum(d, 60)
tol = np.clip(.045 + .015 * np.maximum(np.minimum(d, 60) - 3, 0), .045, .7)
tol = np.where(~over & (en > 1.5), np.maximum(tol, .5), tol)
tol = np.where(over, np.clip(.30 + .014 * (np.minimum(d, 150) - 20), .30, 1.6), tol)
tol = np.where((past > -1) & (past < 9) & (en > 4.6), .22, tol)      # the edge of the flat land must stay under the rock's lip
tol = np.where(buried, 1e4, tol)
land.ground(far, mesh, .0125 * dist * np.where(e > rock.CUT + 9, 2., 1), tol)
say('triangles', land.tris['near'], land.tris['far'])
land.pictures(far, near, lies_far, lies_near, top_far, top_near)
say('shade')
clouds.puffs(land.file('puffs.png'), low=2600, high=3300, cover=.42, long=3000, flat=.28, seed=41, dense=.004)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.92, .055, 5, .3), (.75, .045, 7, .2)], 45, 1.2)
land.png_import('horizon.png')
m = np.abs(WAY[:, 1]) < 225
a_ = unit(np.gradient(WAY, axis=0))
o_ = np.stack([-a_[:, 1], a_[:, 0]], 1)
lies_ = np.degrees(np.arctan((at(near, WAY + o_, NEAR) - at(near, WAY - o_, NEAR)) / 2))[m]
goes_ = np.gradient(ndimage.gaussian_filter1d(at(near, WAY, NEAR), 3), way_long)[m]
say('the way leans sideways', np.abs(lies_).mean().round(1), 'to', np.abs(lies_).max().round(1), 'degrees, climbs up to', (np.abs(goes_).max() * 100).round(1), 'per cent')
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(np.where((inside > 0) & ~over, np.maximum(near, hn), near))
say('done')

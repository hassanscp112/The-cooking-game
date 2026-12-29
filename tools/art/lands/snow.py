"""The snow land: spruces swallowed by snow above a frozen lake, and behind it a wall of torn mountains.
Real places it was looked at from: the snow spruces of Riisitunturi in Finland, the winter ice of Lake Baikal, the peaks of Lofoten and the Dolomites."""
import sys
import time

import numpy as np
from scipy import ndimage

import clouds
import landkit as kit
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, carve, curve, finer, join_tables, line_far, noise, nooks, rain, rim, slide, stamp, step, strew, table, thin_more, unit
import snow_things
from plants import Sheet, bare_shrub, finer_and_plainer, grass_tuft, snow_spruce, spruce_twig

T = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True)
land = Land('snow')
ICE = 0.

# ------------------------------------------------------------ the shape of it
p = table(FAR)
x, z = p[..., 0], p[..., 1]
bend = noise(p, 900, 3, 3)
shore = -38 + 26 * noise(p, 260, 5, 3) + 14 * noise(p, 70, 6, 2)      # the lake lies between two lines
other = -430 - 60 * noise(p, 420, 7, 3) + .10 * np.abs(x)
wide_ = np.minimum(shore - z, z - other)                      # > 0 on the lake
ends = 760 + 130 * noise(p, 300, 8, 2) - np.abs(x + 60)
lake = np.minimum(wide_, ends)
near_hill = np.maximum(-lake, 0)
h = 10. * (near_hill / 60) ** .9 + 34 * step(20, 200, z - shore) * step(-400, -100, z) + 60 * step(200, 900, z)
h += (10 * noise(p, 210, 11, 4) + 22 * noise(p, 480, 12, 3)) * step(0, 160, near_hill)
warp = np.stack([x + 160 * noise(p, 700, 21, 3), z + 160 * noise(p, 700, 22, 3)], -1)


def peak(cx, cz, high, wide, seed, edges=4, turn=0.):
    """one mountain with a few long ridges, that gets steeper towards its top"""
    d = warp - np.array([cx, cz])
    r = np.hypot(d[..., 0], d[..., 1])
    a = np.arctan2(d[..., 1], d[..., 0]) + turn
    s = .5 + .5 * np.cos(a * edges + 1.4 * noise(p, 420, seed, 3))
    q = r / (wide * (.66 + .50 * s ** 1.5))
    return high * np.where(q < 1, (1 - q) ** 1.42 * (1 + .18 * q), 0)


mount = np.zeros_like(h)
for args in ((420, -1560, 760, 820, 31, 3, .5), (-480, -1650, 600, 860, 32, 4, 1.2), (-1250, -1250, 610, 900, 33, 3, 2.), (1150, -1300, 640, 880, 34, 4, .2), (-20, -1950, 560, 700, 35, 3, .9),
             (1650, -500, 520, 900, 36, 3, 0.), (-1750, -300, 560, 950, 37, 4, .7), (1500, 900, 330, 1000, 38, 4, 1.), (-1500, 1100, 360, 1000, 39, 3, 0.), (100, 1750, 300, 1100, 40, 4, .3)):
    mount = kit.smax(mount, peak(*args), 60.)
crest = noise(warp, 560, 41, 6, .52, kind='crest')
fine = noise(warp, 230, 44, 5, .55, kind='crest')
mount = mount * (.50 + .62 * crest + .34 * fine) + 60 * noise(warp, 260, 43, 6, .55) * step(40, 260, mount)
h = h + mount * step(10, 420, near_hill) ** 1.3
h = np.where(lake > 0, -3 * step(0, 40, lake), np.maximum(h, .1))
hard = np.where(lake > -30, 1., 0.)
say('raw')
h = rain(h, CELL_FAR, 420000, hard, 3, carries=2.6, bites=.34, steps=90)
h = slide(h, CELL_FAR, 1.75, 8, hard)
h += (15 * noise(warp, 92, 45, 5, .55, kind='crest') - 6 + 5 * noise(p, 30, 46, 3)) * step(90, 260, mount) * (lake < -60)      # ribs and gullies the drops are too big for
h = np.where(lake > 0, h, np.minimum(h, kit.smin(h, .10 + .50 * near_hill + 3 * np.maximum(near_hill - 14, 0), 3.)))      # the shore is no wall
h = np.where(lake > 0, h, np.maximum(h, .08))
say('worn', h.max())

# ------------------------------------------------------------ the ground one walks on
far = ndimage.gaussian_filter(h, .8)
near = finer(far)
q = table(NEAR)
WAY = curve([(-34, 262), (-18, 214), (12, 176), (10, 140), (-14, 108), (-20, 78), (2, 48), (26, 18), (22, -14), (6, -44), (4, -70)], 1.)
d, s, side = line_far(q, WAY)
soft = ndimage.gaussian_filter(near, 14)
near = soft * (1 - step(30, 4, d)) + ndimage.gaussian_filter(near, 24) * step(30, 4, d)
lake_near = finer(lake)
wind = np.array([.86, -.5])
u, w = q @ wind, q @ np.array([.5, .86])
bent = 5 * noise(q, 30, 51, 2)
ridge = noise(np.stack([u / 3.2, w + bent], -1), 7.5, 52, 3, .45, kind='crest')      # long low waves with one sharp side
big = noise(np.stack([u / 1.8, w + 2 * bent], -1), 34, 53, 3, .45)
land_ = step(0, 6, -lake_near)
drift = (.55 * ridge ** 1.8 + 1.9 * np.maximum(big, -.2) + .10 * noise(q, 2.6, 54, 2)) * land_
track = step(2.6, 1.1, d)
bank = np.exp(-((d - 2.7) / .7) ** 2)
near = near + drift * (1 - .92 * step(4.5, 1.4, d)) + (.20 + .12 * noise(q, 3., 55, 2)) * bank * land_ - .24 * track * land_
ruts = np.exp(-((d - .72) / .22) ** 2) * land_
near -= .10 * ruts
near = np.where(lake_near > 0, np.minimum(near, .05), np.maximum(kit.smin(near, .10 + .55 * np.maximum(-lake_near, 0) + .25 * drift, 1.2), .05))
near = np.where(lake_near > 1.5, -1.2 * step(1.5, 12, lake_near) - .05, near)
k = rim()
near = near * k + finer(far) * (1 - k)
far, near = join_tables(far, near)
say('near')

# ------------------------------------------------------------ what lies where: crust, needles, snowy rock, bare rock; steep: rock
slope = lambda h, c: np.hypot(*np.gradient(h, c))
sf = slope(ndimage.gaussian_filter(far, 1), CELL_FAR)
lane = far - ndimage.gaussian_filter(far, 9)                  # avalanches come down the hollows and leave white lanes
woods = step(-.12, .06, noise(p, 420, 61, 4) + .16) * step(215, 120, far + 90 * noise(p, 170, 62, 3)) * step(.95, .7, sf) * step(6, 22, -lake) * step(-5.5, -2.5, lane + 1.5 * noise(p, 60, 69, 2))
lies_far = np.dstack([.22 * noise(p, 130, 63, 3) + .1, woods * step(230, 420, np.hypot(x, z)) * .95, np.zeros_like(far),
                      step(.95, 1.45, slope(far, CELL_FAR) + .55 * noise(p, 60, 64, 4) + .22 * np.sin(far / 13 + 2 * noise(p, 150, 65, 2))) * step(70, 200, far)])
open_ = step(16, 5, d) * .85 + .55 * step(.10, .45, noise(q, 40, 65, 3))      # nothing grows on the way, and there are clearings
sn = slope(near, CELL_NEAR)
grows = np.clip(1 - open_, 0, 1) * step(4, 12, -lake_near) * step(.8, .5, sn)
lies_near = np.dstack([track * .72 * land_ + .30 * step(.2, .7, noise(np.stack([u / 4, w], -1), 5, 66, 3)) * land_, ruts * (.75 + .3 * noise(q, 4, 69, 2)), np.zeros_like(near), np.zeros_like(near)])

# ------------------------------------------------------------ what grows
sheet = Sheet(4, 2)
green = [(38, 52, 40), (30, 43, 35), (48, 63, 46), (25, 35, 30), (56, 70, 52)]
for i in range(3):
    sheet.cell(i, 0, spruce_twig(green, snow=None))
straw = [(120, 104, 78), (98, 84, 64), (140, 124, 94), (84, 70, 54)]
sheet.cell(3, 0, grass_tuft(straw, 22, .85, .25, heads=[(110, 92, 68), (130, 112, 84)]))
sheet.cell(0, 1, bare_shrub((74, 60, 52), (196, 208, 220), 9))
sheet.cell(1, 1, bare_shrub((66, 52, 46), (196, 208, 220), 6))
land.picture('plants.png', sheet.done(), True)
twigs = [sheet.box(i, 0) for i in range(3)]
TREES = [(101, 7.6, .150, .05), (102, 6.2, .175, .09), (103, 9.2, .130, .03), (104, 4.4, .20, .07), (105, 5.6, .18, .17), (106, 2.4, .27, .10)]
pics = []
sizes = []
for i, (seed, tall, wide, bow) in enumerate(TREES):
    one = snow_spruce(seed, tall, wide, bow, twigs=twigs)
    for j, (v, n, c, t) in enumerate(((lambda r: (r[1], r[2], r[3], r[0]))(r) for r in finer_and_plainer(one, (.020, .062, .13)))):
        land.shape('spruce%d_%d' % (i, j), v, n, t, 'spruce', c, kind=True)
    v, n, uv, c, t = one['fringe']
    land.shape('spruce%d_leaf' % i, v, n, t, 'twigs', c, uv, kind=True)
    few_ = np.random.default_rng(i).random(len(t) // 2) < .45
    t2 = t.reshape(-1, 2, 3)[few_].reshape(-1, 3)
    kk, back = np.unique(t2, return_inverse=True)
    land.shape('spruce%d_leaf1' % i, v[kk], n[kk], back.reshape(-1, 3), 'twigs', c[kk], uv[kk], kind=True)
    # its picture for far away, 1 high
    top = one['v'][:, 1].max()
    fv, fn = v / top, n
    pics.append(sprite([(one['v'] / top, one['n'], one['t'], one['c'][:, 1]), (fv, fn, t, np.zeros(len(v)))], .7 * i, 128))
    sizes.append(top)
    say('tree', i, len(one['t']))
pics += [clump(pics[:5], 1), clump(pics[:5], 2, 12)]
land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0), True)

g = np.random.default_rng(7)
gap = 3.4 + 5 * step(-.1, .5, noise(q, 60, 67, 3)) + 4 * step(60, 140, d)
# over=: the places are those of the pictures Hassan said yes to, a few metres nearer the middle than the tables say. A new land leaves it out
trees = strew(NEAR - 8, gap, grows * (.25 + .75 * step(-.35, .25, noise(q, 28, 68, 3))), 11, 2.2, over=NEAR - 8)
hero = np.array([(-7.5, 128), (-9.5, 121), (-5., 117.5), (18., 132), (21., 124), (16.5, 119), (24, 116), (-29, 96), (-33, 90), (-12, 70), (-9.5, 64), (14, 62), (36, 34), (40, 28), (33, 22), (12, 8)], float)
trees = np.concatenate([hero, trees[np.linalg.norm(trees[:, None] - hero[None], axis=-1).min(1) > 3.2]])
dt, _, _ = line_far(trees, WAY)
trees = trees[dt > 3.6]
k0 = int(np.argmin(np.linalg.norm(WAY - [-13, 69], axis=1)))
ROOTS = [(k0, -4.3, 3.2, 4.3, .25), (k0 + 4, -4.0, 2.6, 3.9, .1), (k0 + 7, -4.7, 3.7, 4.7, .3), (k0 + 11, -3.9, 3.0, 4.1, .2), (k0 + 15, -4.5, 3.4, 4.5, .15), (k0 + 18, -4.1, 2.4, 3.8, .25)]
stand = snow_things.birches(land, near, WAY, ROOTS, [sheet.box(0, 1), sheet.box(1, 1)])
crag = snow_things.Crag((35, -47), (-.86, -.5))
trees = trees[(np.linalg.norm(trees[:, None] - stand[None], axis=-1).min(1) > 2.6) & (np.linalg.norm(trees - [35, -47], axis=1) > 17)]
kind = g.choice(6, len(trees), p=[.22, .2, .16, .16, .12, .14])
for i_, k_ in zip(range(16), [2, 0, 4, 0, 1, 3, 2, 0, 2, 1, 5, 0, 2, 0, 4, 1]):
    kind[np.linalg.norm(trees - hero[i_], axis=1) < .01] = k_
size = g.uniform(.82, 1.18, len(trees))
feet = np.column_stack([trees[:, 0], at(near, trees, NEAR) - .12, trees[:, 1]])
away = np.hypot(x, z)
gapf = 8 + 7.5 * step(300, 620, away) + 5 * step(900, 1500, away)
outside = np.maximum(np.abs(x), np.abs(z)) > NEAR / 2
front = step(-60, 20, -z) + step(620, 520, away)                                   # behind the hill nobody sees the far woods
ft = strew(FAR - 60, gapf, np.where(outside, np.clip(woods * 1.15, 0, 1) * step(1750, 1300, away) * np.clip(front, 0, 1), 0), 12, 2.4, over=FAR - 60)
ff = np.column_stack([ft[:, 0], at(far, ft, FAR) - .3, ft[:, 1]])
fk = np.where(g.random(len(ft)) < step(380, 520, np.hypot(ft[:, 0], ft[:, 1])), g.integers(6, 8, len(ft)), g.choice(5, len(ft)))
sizes += [17., 18.]
fs = g.uniform(.85, 1.3, len(ft)) * np.where(fk > 5, 1 + .25 * step(700, 1300, np.hypot(ft[:, 0], ft[:, 1])), 1)
say(len(trees), 'trees near', len(ft), 'far')
for i in range(6):
    m = kind == i
    land.crowd('spruce%d' % i, feet[m], [['spruce%d_0' % i, 'spruce%d_leaf' % i], ['spruce%d_1' % i, 'spruce%d_leaf1' % i], ['spruce%d_2' % i]], [9, 24, 46], size[m], seed=i, cell=12)
allp, alls, allk = np.concatenate([feet, ff]), np.concatenate([size * np.array(sizes)[kind], fs * np.array(sizes)[fk]]), np.concatenate([kind, fk])
near_ = np.arange(len(allp)) < len(feet)
yaw = np.zeros(len(allp))
cells_ = np.stack([allk % 4, allk // 4], 1)
land.crowd('far_trees_in', allp[near_], [[], ['sprite']], [46, 9000], alls[near_], yaw[near_], sprite=cells_[near_], paint='far_trees', cell=12)
land.crowd('far_trees', allp[~near_], [['sprite']], [9000], alls[~near_], yaw[~near_], sprite=cells_[~near_], paint='far_trees', cell=256)

# ------------------------------------------------------------ boulders with a cap of snow, tufts and shrubs
for i in range(3):
    flat = np.array([1.2, .8, 1.]) * [1, 1.25, .8][i]
    f = lambda p, i=i, flat=flat: np.maximum((np.linalg.norm(p / flat, axis=-1) - 1) * .7 + .30 * noise(p, 1.1, 80 + i, 3, kind='lump'), -.45 - p[..., 1])
    cap = lambda p, f=f, i=i: kit.smin(f(p), np.maximum(f(p - np.array([0, .16, 0])) - .05, -(p[..., 1] - .12 - .1 * noise(p, .8, 85 + i, 2))), .06)
    v, n, t = carve(cap, (-2, -.5, -2), (2, 1.6, 2), .07, .015)
    white = step(.25, .6, n[:, 1] + .25 * noise(v, .5, 88, 2)) * step(-.05, .25, v[:, 1])
    c = np.stack([.4 + .6 * nooks(cap, v, n, .7, 4), white, 0 * white, 0 * white + 1], 1)
    for j, o in enumerate((.02, .10)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, o)
        land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
stones = strew(NEAR - 20, 9., np.clip(step(4, 9, d) * .30 * step(0, .3, noise(q, 50, 71, 2)) + .5 * step(6, 2, np.abs(lake_near + 1)), 0, 1) * step(6, 2, lake_near), 13, .5, over=NEAR - 20)
sk = g.choice(3, len(stones))
for i in range(3):
    m = sk == i
    land.crowd('stone%d' % i, np.column_stack([stones[m, 0], at(near, stones[m], NEAR) - .05, stones[m, 1]]), [['stone%d_0' % i], ['stone%d_1' % i]], [22, 130], g.uniform(.35, 1.5, m.sum()) ** 1.3, seed=20 + i, cell=32)

from plants import Cards                                       # noqa: E402
for name, boxes, wide, tall in (('tuft', [sheet.box(3, 0)], .30, .62), ('shrub', [sheet.box(0, 1), sheet.box(1, 1)], .62, 1.25)):
    k = Cards()
    for i in range(3):
        a = np.pi * i / 3 + .3
        k.add((0, -.03, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(.6, 0, 0, 1), top=(1, 1, 1, 1))
    v, n, uv, c, t = k.got()
    land.shape(name, v, n, t, 'dry', c, uv, kind=True)
tufts = strew(NEAR - 40, 1.6, land_ * step(3., 5.5, d) * step(60, 20, d) * .55 * step(.05, .4, noise(q, 16, 72, 3)), 14, .9, over=NEAR - 40)
land.crowd('tufts', np.column_stack([tufts[:, 0], at(near, tufts, NEAR), tufts[:, 1]]), [['tuft']], [40], g.uniform(.6, 1.25, len(tufts)), seed=31, cell=16)
shrubs = strew(NEAR - 40, 6., land_ * step(3.5, 7, d) * step(120, 40, d) * .5 * step(0, .4, noise(q, 34, 73, 3)), 15, .9, over=NEAR - 40)
land.crowd('shrubs', np.column_stack([shrubs[:, 0], at(near, shrubs, NEAR), shrubs[:, 1]]), [['shrub']], [70], g.uniform(.7, 1.5, len(shrubs)), seed=32, cell=32)

# ------------------------------------------------------------ the ice, and the torn seam in it where slabs stand up
v, t, depth = [], [], []
a = np.unique(np.concatenate([np.arange(-1000, 1001, 40.), np.arange(-80, 121, 10.)]))
gx, gz = np.meshgrid(a, np.unique(np.concatenate([np.arange(-620, 60, 40.), np.arange(-140, 21, 10.)])))
v = np.stack([gx.ravel(), np.full(gx.size, ICE), gz.ravel()], 1)
i = np.arange(gx.size).reshape(gx.shape)
t = np.concatenate([np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 3)])
deep = step(0, 60, at(lake, v[:, [0, 2]], FAR))
on = at(np.where(lake > -30, 1., 0.), v[:, [0, 2]], FAR)
t = t[(on[t] > 0).any(1)]
swept = np.exp(-(np.linalg.norm(v[:, [0, 2]] - [27, -52], axis=1) / 24) ** 4)      # the wind keeps the ice before the cave clear
c = np.stack([.55 + .45 * deep, 0 * deep, np.clip(.60 - .28 * step(6, 60, at(lake, v[:, [0, 2]], FAR)) - .50 * swept, 0, 1), 0 * deep + 1], 1)
land.shape('ice', v, np.tile([0, 1., 0], (len(v), 1)), t[:, ::-1], 'ice', c)
seam = curve([(-210, -150), (-130, -122), (-70, -134), (-10, -112), (50, -122), (120, -146), (210, -132)], 1.7)
sv, sn_, st, sc, k = [], [], [], [], 0
for i, (px, pz) in enumerate(seam):
    for _ in range(g.integers(1, 3)):
        w, l, th = g.uniform(.6, 2.2), g.uniform(.6, 1.9), g.uniform(.12, .30)
        n_ = g.integers(6, 10)
        ring = (np.arange(n_) + g.uniform(-.35, .35, n_)) / n_ * 2 * np.pi
        a_ = np.stack([np.cos(ring) * w, np.sin(ring) * l], 1) * g.uniform(.62, 1.08, (n_, 1))
        lucky = g.random()
        yaw_, tip = g.random() * 6.3, g.choice([-1, 1]) * g.uniform(.35, 1.2)
        ry = np.array([[np.cos(yaw_), 0, np.sin(yaw_)], [0, 1, 0], [-np.sin(yaw_), 0, np.cos(yaw_)]])
        rx = np.array([[1, 0, 0], [0, np.cos(tip), -np.sin(tip)], [0, np.sin(tip), np.cos(tip)]])
        off = np.array([px + g.normal(0, .7), g.uniform(-.1, .35) * (1 + .6 * np.sin(i * .11)), pz + g.normal(0, .7)])
        ringed = np.concatenate([np.column_stack([a_[:, 0], np.full(n_, th / 2), a_[:, 1]]), np.column_stack([a_[:, 0], np.full(n_, -th / 2), a_[:, 1]]) * [1.06, 1, 1.06] + [g.normal(0, .04), 0, g.normal(0, .04)]])
        for f_ in [list(range(n_))] + [[j, (j + 1) % n_, (j + 1) % n_ + n_, j + n_] for j in range(n_)] + [list(range(2 * n_ - 1, n_ - 1, -1))]:
            m = ringed[f_]
            nn = unit(np.cross(m[1] - m[0], m[2] - m[0]))
            if nn @ (m.mean(0)) < 0:
                nn, m = -nn, m[::-1]
            m, nn = m @ rx.T @ ry.T + off, nn @ rx.T @ ry.T
            tr = [[0, j, j + 1] for j in range(1, len(m) - 1)]
            # which way round: seen against the clock from outside
            q3 = m[[0, 1, 2]]
            if np.cross(q3[1] - q3[0], q3[2] - q3[0]) @ nn < 0:
                tr = [[x_, z_, y_] for x_, y_, z_ in tr]
            sv.append(m); sn_.append(np.tile(nn, (len(m), 1))); st.append(np.array(tr) + k)
            sc.append(np.column_stack([np.full(len(m), .62 + .38 * (nn[1] > -.2)), np.full(len(m), .7 if len(f_) == 4 else .0), np.full(len(m), lucky), np.clip(m[:, 1] / 24, 0, 1)]))
            k += len(m)
land.shape('seam', *(np.concatenate(x_) for x_ in (sv, sn_, st)), 'slab', np.concatenate(sc))
snow_things.tracks(land, near, [([(-30, 118), (-16, 112), (-6, 104), (4, 92), (3, 78), (9, 62), (7, 48)], .33, .035, .10), ([(26, 60), (17, 48), (12, 32), (14, 14), (10, -4), (13, -24), (12, -34)], .55, .10, .17),
                                ([(22, 150), (13, 138), (4, 128), (-1, 120), (-12, 116)], .33, .035, .10)])
say('things')

# ------------------------------------------------------------ and write it all
top_near = near.copy()
top_near = np.maximum(top_near, crag.build(land, near))
stamp(top_near, near, NEAR, trees, size * np.array(sizes)[kind] * .94, size * np.array(sizes)[kind] * .36)
top_far = far.copy()
stamp(top_far, far, FAR, ft, fs * np.where(fk > 5, 7.5, np.array(sizes)[fk] * .8), np.where(fk > 5, 15., 6.))
reach = np.maximum(np.hypot(x, z) - 60, 40)
land.ground(far, near, .0060 * reach * np.where(lake > 40, 40, 1) * np.where(z > 300, 2.5, 1), np.clip(.026 + .0075 * np.maximum(d - 3, 0), .026, .55) * np.where(lake_near > 6, 20, 1))
say('triangles')
land.pictures(far, near, lies_far, lies_near, top_far, top_near, dark_near=crag.darkness())
say('shade')
clouds.puffs(land.file('puffs.png'), low=1500, high=2150, cover=.50, long=2600, flat=.36, seed=22, dense=.006)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.92, .115, 6, .9), (.72, .085, 7, .8), (.5, .06, 9, .6)], 21, .3)
land.png_import('horizon.png')
clouds.drifting(kit.os.path.join(land.where, '../drifting.png'))
land.told['water'] = ICE
flags = []                                                    # the wind tears snow off the peaks
tops = (far == ndimage.maximum_filter(far, 61)) & (far > 330) & (z < 500)
for i_, (a_, b_) in enumerate(np.argwhere(tops)[:14]):
    px, py, pz = x[a_, b_], far[a_, b_], z[a_, b_]
    wd = 260 + 200 * ((i_ * .618) % 1)
    flags.append([round(float(v_), 2) for v_ in (px + .86 * wd * .47, py + 8, pz, wd, wd * .34, (i_ * .37) % 1, 1.5, 0)])
print(len(flags), 'flags')
land.told['veils'] = flags
for name, (a_, b_) in dict(way=(12, 150), eye=(2, 126), shore=(16, -30), lake=(4, -66)).items():
    land.told['spots'][name] = [a_, float(at(near, np.array([[a_, b_]], float), NEAR)[0]), b_]
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(near)
say('done')

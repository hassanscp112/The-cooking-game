"""How two lands meet: 200 m on foot from the snow into dark spruces, over cold gravel. Not a place of the game but a bench to try borders on:
what changes first, how the patches lie, and what it costs. Walk along -z, the middle is at z = 0.
`f` is how much snow land a spot is: 1 behind you, 0 ahead. Everything asks only f and its own noise, so the same few lines do for any other pair."""
import time

import numpy as np
from scipy import ndimage

import clouds
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, nooks, rain, rim, slide, smin, stamp, step, strew, table, thin_more, carve
import landkit as kit
from plants import Cards, Sheet, finer_and_plainer, grass_tuft, snow_spruce, spruce_twig

T = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True)
WIDE = 200.
land = Land('border')
p, q = table(FAR), table(NEAR)
r = np.hypot(p[..., 0], p[..., 1])
h = 60 + 16 * noise(p, 300, 1, 4) + 5 * noise(p, 90, 2, 4)
h += step(420, 1500, r) * (120 + 520 * noise(np.stack([p[..., 0] + 120 * noise(p, 500, 3, 3), p[..., 1] + 120 * noise(p, 500, 4, 3)], -1), 620, 5, 6, .52, kind='crest'))
h = slide(rain(h, CELL_FAR, 200000, np.zeros_like(h), 3, carries=2.2, bites=.3, steps=70), CELL_FAR, 1.5, 6, np.zeros_like(h))
far = ndimage.gaussian_filter(h, .8)
WAY = curve([(6, 262), (-10, 190), (14, 120), (0, 60), (-16, 0), (6, -60), (-8, -130), (14, -200), (0, -262)], 1.)
d, _, _ = line_far(q, WAY)
near = finer(far)
near = ndimage.gaussian_filter(near, 18) * step(26, 5, d) + near * (1 - step(26, 5, d))


def share(p):
    """how much a spot belongs to the snow: never a straight line, tongues of 30 to 60 m"""
    return np.clip((p[..., 1] + 44 * noise(p, 110, 11, 3) + 12 * noise(p, 26, 12, 3)) / WIDE + .5, 0, 1)


f = share(q)
hollow = ndimage.gaussian_filter(near, 9) - near               # snow stays longest in the hollows
track = step(2.6, 1.1, d)
patch = noise(q, 15, 13, 4) + .35 * noise(q, 3.2, 14, 2)
snow = step(-.06, .10, f - .50 + .34 * patch + .10 * np.clip(hollow, -1.5, 1.5) - .10 * track)
green = step(-.10, .14, .46 - f + .30 * noise(q, 13, 15, 4) - .30 * track)                 # needles and moss come out of the gravel
near = near + .16 * ndimage.gaussian_filter(snow, 1.5) + .5 * snow * step(.6, 1., f) * noise(q, 22, 16, 3) - .12 * track
k = rim()
near = near * k + finer(far) * (1 - k)
far, near = join_tables(far, near)
F = share(p)
slope = lambda h, c: np.hypot(*np.gradient(h, c))
steep = step(.75, 1.2, slope(far, CELL_FAR) + .4 * noise(p, 60, 17, 4))
high = step(170, 260, far + 60 * noise(p, 200, 18, 3))         # up there snow lies everywhere
snow_far = np.maximum(step(-.06, .10, F - .5 + .34 * noise(p, 60, 19, 4)), high)
woods = step(-.15, .1, noise(p, 380, 20, 4) + .2) * step(230, 150, far) * (1 - steep)
lies_far = np.dstack([snow_far, 0 * F, (1 - snow_far) * step(.6, .4, F), steep])
lies_near = np.dstack([snow, snow * track * .8, green * (1 - snow), track * (1 - snow) * .55])
say('ground')

# ------------------------------------------------------------ one tree for both sides: under snow, half thawed, green. Only its paint and its snow differ
sheet = Sheet(4, 2)
needles = [(38, 52, 40), (30, 43, 35), (48, 63, 46), (25, 35, 30), (56, 70, 52)]
for i in range(3):
    sheet.cell(i, 0, spruce_twig(needles, snow=None))
sheet.cell(3, 0, grass_tuft([(120, 104, 78), (98, 84, 64), (140, 124, 94)], 22, .85, .25, heads=[(110, 92, 68)]))
sheet.cell(0, 1, grass_tuft([(74, 84, 48), (60, 72, 42), (92, 96, 56), (112, 104, 70)], 34, .8, .34))
land.picture('plants.png', sheet.done(), True)
twigs = [sheet.box(i, 0) for i in range(3)]
pics, tops, SIDES = [], [], (('snowy', 1.), ('thawed', .42), ('green', .0))
for i, (seed, tall, wide, bow) in enumerate(((101, 8.6, .150, .05), (103, 10.2, .130, .03), (104, 4.4, .20, .07))):
    one = snow_spruce(seed, tall, wide, bow, twigs=twigs)
    top = one['v'][:, 1].max()
    lods = finer_and_plainer(one, (.020, .062, .13))
    v2, n2, uv2, c2, t2 = one['fringe']
    for name, white in SIDES:
        thaw = lambda v, c: np.column_stack([c[:, 0], c[:, 1] * step(1 - white - .2, 1 - white + .2, .5 + .5 * noise(v, .8, 21, 2)) if white < 1 else c[:, 1], c[:, 2:]])
        for j, (t, v, n, c) in enumerate(lods):
            land.shape('%s%d_%d' % (name, i, j), v, n, t, 'spruce', thaw(v, c), kind=True)
        land.shape('%s%d_leaf' % (name, i), v2, n2, t2, 'twigs', c2, uv2, kind=True)
        pics.append(sprite([(one['v'] / top, one['n'], one['t'], thaw(one['v'], one['c'])[:, 1]), (v2 / top, n2, t2, np.zeros(len(v2)))], .7 * i, 128))
    tops.append(top)
order = [0, 3, 6, 1, 4, 7, 2, 5, 8]                             # snowy 0 to 2, thawed 3 to 5, green 6 to 8
pics = [pics[i] for i in order]
pics += [clump(pics[:3], 1), clump(pics[6:9], 2), pics[8]]
land.picture('trees.png', np.concatenate([np.concatenate(pics[i:i + 4], 1) for i in (0, 4, 8)], 0), True)
say('trees')

g = np.random.default_rng(3)
fewer = 1 - .45 * np.exp(-((f - .5) / .2) ** 2)                 # the middle is the emptiest part
trees = strew(NEAR - 8, 3.8 + 4 * step(-.1, .5, noise(q, 60, 22, 3)), step(4.5, 8, d) * fewer * (.45 + .55 * step(-.35, .25, noise(q, 28, 23, 3))), 24, 2.4)
ft = strew(FAR - 60, 9 + 12 * step(300, 900, r), np.where(np.abs(p).max(-1) > NEAR / 2, np.clip(woods * 1.1, 0, 1) * step(1500, 1100, r), 0), 25, 2.4)


def side(m, much):
    """which of the three a tree is: trees change later than the ground, and one by one"""
    s = much + g.normal(0, .09, len(m))
    return np.where(s > .60, 0, np.where(s > .36, 1, 2))


kind, big = g.choice(3, len(trees), p=[.4, .35, .25]), g.uniform(.8, 1.25, len(trees))
which = side(trees, at(f, trees, NEAR))
feet = np.column_stack([trees[:, 0], at(near, trees, NEAR) - .12, trees[:, 1]])
for i in range(3):
    for j, (name, _) in enumerate(SIDES):
        m = (kind == i) & (which == j)
        s = '%s%d_' % (name, i)
        land.crowd(name + str(i), feet[m], [[s + '0', s + 'leaf'], [s + '1', s + 'leaf'], [s + '2']], [9, 24, 46], big[m], seed=i, cell=16)
cell_of = lambda n: np.stack([n % 4, n // 4], 1)
land.crowd('far_in', feet, [[], ['sprite']], [46, 9000], big * np.array(tops)[kind], 0., sprite=cell_of(which * 3 + kind), paint='far_trees', cell=16)
fs = side(ft, np.maximum(at(F, ft, FAR), at(high, ft, FAR)))
away = np.hypot(ft[:, 0], ft[:, 1])
fk = np.where((g.random(len(ft)) < step(400, 560, away)) & (fs != 1), 9 + (fs == 2), fs * 3 + g.choice(3, len(ft)))
land.crowd('far_trees', np.column_stack([ft[:, 0], at(far, ft, FAR) - .3, ft[:, 1]]), [['sprite']], [9000], np.where(fk > 8, 17., 8.) * g.uniform(.85, 1.3, len(ft)), 0., sprite=cell_of(fk), paint='far_trees', cell=256)
for name, box in (('straw', sheet.box(3, 0)), ('grass', sheet.box(0, 1))):
    c_ = Cards()
    for i in range(3):
        a = np.pi * i / 3 + .3
        c_.add((0, -.03, 0), np.array([np.cos(a), 0, np.sin(a)]) * .32, (0, .6, 0), box, face=(0, 1, 0), col=(.6, 0, 0, 1), top=(1, 1, 1, 1))
    v, n, uv, c, t = c_.got()
    land.shape(name, v, n, t, 'dry', c, uv, kind=True)
bare = (1 - snow) * step(2., 3.2, d)
for i, (name, where) in enumerate((('straw', bare * step(.05, .3, f) * step(.95, .6, f) + .10 * step(3, 5, d) * step(.6, .9, f)), ('grass', bare * step(.55, .25, f)))):
    m = strew(NEAR - 30, 1.1, where * step(70, 25, d) * step(-.35, .25, noise(q, 12, 26 + i, 3)), 27 + i, .6)
    land.crowd(name, np.column_stack([m[:, 0], at(near, m, NEAR), m[:, 1]]), [[name]], [30], g.uniform(.6, 1.25, len(m)), seed=31 + i, cell=16)
for i in range(2):
    s_ = lambda p, i=i: np.maximum((np.linalg.norm(p / np.array([1.2, .8 + .3 * i, 1.]), axis=-1) - 1) * .7 + .30 * noise(p, 1.1, 80 + i, 3, kind='lump'), -.45 - p[..., 1])
    v, n, t = carve(s_, (-2, -.5, -2), (2, 1.6, 2), .08, .015)
    c = np.stack([.4 + .6 * nooks(s_, v, n, .7, 4), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    for j, o in enumerate((.02, .10)):
        t3, v3, n3, c3 = thin_more(v, n, c, t, o)
        land.shape('stone%d_%d' % (i, j), v3, n3, t3, 'boulder', c3, kind=True)
    m = strew(NEAR - 20, 6., step(3.4, 6, d) * .5 * step(-.1, .3, noise(q, 40, 28 + i, 2)), 29 + i, .5)
    land.crowd('stone%d' % i, np.column_stack([m[:, 0], at(near, m, NEAR) - .05, m[:, 1]]), [['stone%d_0' % i], ['stone%d_1' % i]], [22, 130], g.uniform(.3, 1.3, len(m)) ** 1.3, seed=20 + i, cell=32)
say('things', len(trees), len(ft))

land.ground(far, near, .008 * np.maximum(r, 200), .03 + .008 * np.maximum(d - 3, 0))
say('triangles')
top_n, tall = near.copy(), np.array(tops)[kind] * big
stamp(top_n, near, NEAR, trees, tall * .94, tall * .36)
land.pictures(far, near, lies_far, lies_near, top_near=top_n)
clouds.puffs(land.file('puffs.png'), low=1500, high=2150, cover=.50, long=2600, flat=.36, seed=23, dense=.006)
clouds.horizon(land.file('horizon.png'), [(.92, .115, 6, .9), (.72, .085, 7, .8), (.5, .06, 9, .6)], 22, .3)
for f_ in ('puffs.png', 'horizon.png'):
    land.png_import(f_)
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(near)
say('done')

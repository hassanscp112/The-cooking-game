"""How two lands meet, and how many squares of land become one: two kilometres on foot from the snow into dark spruces, over cold gravel, on eight squares
(country.py) with one far land round them. Not a place of the game but a bench to try borders and joining on. Walk along -z, the border's middle is at z = 0.
`share` is how much snow land a spot is: 1 behind you, 0 ahead. Everything asks only that and its own noise, so the same few lines do for any other pair."""
import time

import numpy as np
from scipy import ndimage

import clouds
from country import ENDS, NEAR, WIDE, Country, at, inner, means, sow, way_far
from landbuild import clump, sprite
from landkit import FAR, N, carve, curve, noise, nooks, rain, slide, stamp, step, thin_more
from plants import Cards, Sheet, finer_and_plainer, grass_tuft, snow_spruce, spruce_twig

T = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True)
BORDER = 200.
CELL = FAR / (N - 1)
land = Country('border', [(x, z, 'snow' if z == 1 else 'border') for z in (1, 0, -1, -2) for x in (-1, 0)], ['snow', 'green'], 'border')
p = land.table()
off = land.off(p)
h = 60 + 16 * noise(p, 300, 1, 4) + 5 * noise(p, 90, 2, 4)
h += step(60, 900, off) * (110 + 520 * noise(np.stack([p[..., 0] + 120 * noise(p, 500, 3, 3), p[..., 1] + 120 * noise(p, 500, 4, 3)], -1), 620, 5, 6, .52, kind='crest'))
h = slide(rain(h, CELL, 200000, np.zeros_like(h), 3, carries=2.2, bites=.3, steps=70), CELL, 1.5, 6, np.zeros_like(h))
far = ndimage.gaussian_filter(h, .8)
WAY = curve([(6, 1000), (-24, 860), (30, 700), (-14, 540), (12, 400), (-10, 260), (14, 120), (0, 60), (-16, 0), (6, -60), (-8, -130), (20, -260), (-30, -420), (24, -600), (-12, -800), (10, -1000)], 1.)
from_way = way_far(WAY)
way = from_way(p)
flat = ndimage.gaussian_filter(far, 5)
far = flat * step(30, 6, way) + far * (1 - step(30, 6, way))


def share(p):
    """how much a spot belongs to the snow: never a straight line, tongues of 30 to 60 m"""
    return np.clip((p[..., 1] + 44 * noise(p, 110, 11, 3) + 12 * noise(p, 26, 12, 3)) / BORDER + .5, 0, 1)


patch = lambda p: noise(p, 15, 13, 4) + .35 * noise(p, 3.2, 14, 2)
F = share(p)
slope = np.hypot(*np.gradient(far, CELL))
steep = step(.75, 1.2, slope + .4 * noise(p, 60, 17, 4))
high = step(170, 260, far + 60 * noise(p, 200, 18, 3))         # up there snow lies everywhere
snow_far = np.maximum(step(-.06, .10, F - .5 + .34 * noise(p, 60, 19, 4)), high)
say('far land')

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
for name, box in (('straw', sheet.box(3, 0)), ('grass', sheet.box(0, 1))):
    c_ = Cards()
    for i in range(3):
        a = np.pi * i / 3 + .3
        c_.add((0, -.03, 0), np.array([np.cos(a), 0, np.sin(a)]) * .32, (0, .6, 0), box, face=(0, 1, 0), col=(.6, 0, 0, 1), top=(1, 1, 1, 1))
    v, n, uv, c, t = c_.got()
    land.shape(name, v, n, t, 'dry', c, uv, kind=True)
for i in range(2):
    s_ = lambda p, i=i: np.maximum((np.linalg.norm(p / np.array([1.2, .8 + .3 * i, 1.]), axis=-1) - 1) * .7 + .30 * noise(p, 1.1, 80 + i, 3, kind='lump'), -.45 - p[..., 1])
    v, n, t = carve(s_, (-2, -.5, -2), (2, 1.6, 2), .08, .015)
    c = np.stack([.4 + .6 * nooks(s_, v, n, .7, 4), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    for j, o in enumerate((.02, .10)):
        t3, v3, n3, c3 = thin_more(v, n, c, t, o)
        land.shape('stone%d_%d' % (i, j), v3, n3, t3, 'boulder', c3, kind=True)
say('trees')

# ------------------------------------------------------------ where what grows, for any place of the whole
woods = lambda p: np.where(at(steep, p, wide=FAR) + step(230, 300, at(far, p, wide=FAR)) > .5, 0, 1)
fewer = lambda p: 1 - .45 * np.exp(-((share(p) - .5) / .2) ** 2)      # the middle of a border is its emptiest part
gap = lambda p: 3.8 + 4 * step(-.1, .5, noise(p, 60, 22, 3))
thick = lambda p: step(4.5, 8, from_way(p)) * fewer(p) * (.45 + .55 * step(-.35, .25, noise(p, 28, 23, 3))) * woods(p)


def mine(p, seed):
    """what luck gives to each place, the same whoever asks"""
    q = np.floor(p * 100).astype(np.int64)
    from country import _dice
    return _dice(q[:, 0], q[:, 1], seed)


def which_tree(p):
    """which of the three kinds, how big, and which state: trees change later than the ground, and one by one"""
    a, b, c, d = mine(p, 77)
    s = share(p) + .16 * (c + d - 1)
    return np.where(a < .4, 0, np.where(a < .75, 1, 2)), .8 + .45 * b, np.where(s > .60, 0, np.where(s > .36, 1, 2))


tops = np.array(tops)
cell_of = lambda n: np.stack([n % 4, n // 4], 1)
stand = {s: sow(land.box(s), gap, thick, 24, 3.8, 7.8) for s in land.squares}
say('trees stand', sum(map(len, stand.values())))
every = np.concatenate(list(stand.values()))
kind, big, state = which_tree(every)
top_far = stamp(far.copy(), far, FAR, every, tops[kind] * big * .8, np.full(len(every), 7.))
lone = sow((-FAR / 2 + 30, -FAR / 2 + 30, FAR / 2 - 30, FAR / 2 - 30), 11., lambda p: woods(p) * step(-.35, .1, noise(p, 380, 20, 4) + .2 + step(200, 0, land.off(p))), 25)
top_far = stamp(top_far, far, FAR, lone[land.off(lone) > 0], np.full(len(lone), 9.), np.full(len(lone), 12.))

for s in land.squares:
    plot, q, m0 = land.plot(s), land.places(s), land.middle(s)
    near, d, f = land.fine(far, q), from_way(q), share(q)
    near = near + .8 * noise(q, 24, 6, 4) * step(4, 14, d)
    hollow = ndimage.gaussian_filter(near, 9) - near           # snow stays longest in the hollows
    track = step(2.6, 1.1, d)
    snow = step(-.06, .10, f - .50 + .34 * patch(q) + .10 * np.clip(hollow, -1.5, 1.5) - .10 * track)
    green = step(-.10, .14, .46 - f + .30 * noise(q, 13, 15, 4) - .30 * track)             # needles and moss come out of the gravel
    near = near + .16 * ndimage.gaussian_filter(snow, 1.5) + .5 * snow * step(.6, 1., f) * noise(q, 22, 16, 3) - .12 * track
    if s[2] == 'snow':
        lies = np.dstack([track * .8, 0 * f, 0 * f, 0 * f])
    else:
        lies = np.dstack([snow, snow * track * .8, green * (1 - snow), track * (1 - snow) * .55])
    trees = stand[s]
    kind, big, state = which_tree(trees)
    on = lambda p: at(near, p, m0)
    feet = np.column_stack([trees[:, 0], on(trees) - .12, trees[:, 1]])
    turn = mine(trees, 78)
    for i in range(3):
        for j, (name, _) in enumerate(SIDES):
            m, k = (kind == i) & (state == j), '%s%d_' % (name, i)
            plot.crowd(name + str(i), feet[m], [[k + '0', k + 'leaf'], [k + '1', k + 'leaf'], [k + '2']], [4, 18, 46], big[m], turn[0][m] * 6.283, seed=i, cell=16)
    plot.crowd('far_in', feet, [[], ['sprite']], [46, 9000], big * tops[kind], 0., luck=np.stack(turn[1:3], 1), sprite=cell_of(state * 3 + kind), paint='far_trees', cell=16, ends=ENDS + 6)
    bare = lambda p: 1 - at(snow, p, m0)
    for i, (name, where) in enumerate((('straw', lambda p: bare(p) * step(.05, .3, share(p)) * step(.95, .6, share(p)) + .10 * step(3, 5, from_way(p)) * step(.6, .9, share(p))),
                                       ('grass', lambda p: bare(p) * step(.55, .25, share(p))))):
        m = sow(land.box(s), 1.1, lambda p: np.where(from_way(p) < 70, where(p) * step(2., 3.2, from_way(p)) * step(70, 25, from_way(p)) * step(-.35, .25, noise(p, 12, 26 + i, 3)) * .6, 0), 27 + i)
        plot.crowd(name, np.column_stack([m[:, 0], on(m), m[:, 1]]), [[name]], [30], .6 + .65 * mine(m, 31)[0], seed=31 + i, cell=16)
    for i in range(2):
        m = sow(land.box(s), 6., lambda p: step(3.4, 6, from_way(p)) * .25 * step(-.1, .3, noise(p, 40, 28 + i, 2)), 29 + i)
        plot.crowd('stone%d' % i, np.column_stack([m[:, 0], on(m) - .05, m[:, 1]]), [['stone%d_0' % i], ['stone%d_1' % i]], [11, 130], (.3 + mine(m, 20)[0]) ** 1.3, seed=20 + i, cell=32)
    plot.ground(near, .03 + .008 * np.clip(inner(d) - 3, 0, 40))
    top_n = stamp(near.copy(), near, WIDE, trees - m0, tops[kind] * big * .94, tops[kind] * big * .36)
    for o in land.squares:                                     # the neighbours' trees throw their shade over the edge
        if o != s:
            t_ = stand[o]
            t_ = t_[(np.abs(t_ - m0) < WIDE / 2).all(1)]
            if len(t_):
                k_, b_, _ = which_tree(t_)
                top_n = stamp(top_n, near, WIDE, t_ - m0, tops[k_] * b_ * .94, tops[k_] * b_ * .36)
    plot.pictures(near, lies, top_n, top_far)
    say(s, plot.done(near))

# ------------------------------------------------------------ the far land
kind, big, state = which_tree(every)
one = (np.column_stack([every[:, 0], at(far, every, wide=FAR) - .1, every[:, 1]]), big * tops[kind], cell_of(state * 3 + kind))
many = sow((-FAR / 2 + 30, -FAR / 2 + 30, FAR / 2 - 30, FAR / 2 - 30), 13., lambda p: .8 * woods(p) * step(-.35, .1, noise(p, 380, 20, 4) + .2 + step(200, 0, land.off(p))), 26)
_, big, state = which_tree(many)
land.trees(one, (np.column_stack([many[:, 0], at(far, many, wide=FAR) - .3, many[:, 1]]), 16. * big, cell_of(9 + (state == 2))))
stuff = means()
colour = np.where((snow_far > .5)[..., None], stuff[0] * (.92, .95, 1.), np.where((F < .4)[..., None], stuff[5] * (.90, .80, .92), stuff[18] * (.95, 1.38, 1.96)))
colour = colour * (1 - steep[..., None]) + steep[..., None] * stuff[4] * (.62, .68, .80)
wood = woods(p) * step(-.15, .1, noise(p, 380, 20, 4) + .2 + step(200, 0, off)) * (1 - steep)
colour = colour * (1 - .75 * wood[..., None]) + .75 * wood[..., None] * np.where((F > .5)[..., None], stuff[22] * (.52, .64, .72), stuff[23] * (.80, .92, .84))
land.ground(far)
land.pictures(far, colour, wood, top_far)
turned = step(-150, 40, p[..., 1])
land.light([turned, 1 - turned])
clouds.horizon(land.file('horizon.png'), [(.92, .115, 6, .9), (.72, .085, 7, .8), (.5, .06, 9, .6)], 22, .3)
land.png_import('horizon.png')
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(far, WAY, wide=FAR), WAY[:, 1]]), 2).tolist()
land.done(far)
say('done')

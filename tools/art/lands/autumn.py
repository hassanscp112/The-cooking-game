"""The autumn land: a still pond in an old wood of beech, birch and maple, a hill that burns red behind it, a brook over mossy stones, an old bridge of logs,
a slope of silver grass, and a mountain in three colours: snow on top, red in the middle, green at its foot.
Real places it was looked at from: the pond Tsutanuma, the brook Oirase and the slopes of Mount Kurikoma, all in the north of Japan."""
import time

import numpy as np
from scipy import ndimage

import autumn_art as art
import autumn_things as things
import autumn_trees as grow
import clouds
import landkit as kit
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, rain, rim, slide, stamp, step, strew, table, unit
from plants import Cards

T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('autumn')
bump = lambda p, c, r: np.exp(-((p[..., 0] - c[0]) ** 2 + (p[..., 1] - c[1]) ** 2) / (r * r))

inside = np.abs(table(NEAR)).max(-1) < NEAR / 2 - 6
sow = lambda gap, much, seed, tries=1.: strew(NEAR, gap, much * inside, seed, tries)      # the whole table, or everything would stand a little beside its place

# ------------------------------------------------------------ where things are
WAY = curve([(96, 262), (86, 214), (62, 176), (46, 142), (50, 108), (34, 78), (10, 56), (-8, 30), (-13, 2), (-9, -26), (-9, -58), (4, -90), (30, -114), (62, -130), (86, -160), (94, -192), (114, -224), (150, -262)], 1.)
BROOK = curve([(-46, -51), (-28, -53), (-9, -57), (8, -56), (26, -64), (44, -82), (66, -92), (92, -100), (122, -118), (160, -130), (200, -150), (262, -170)], .5)
LOOKOUT = (112, -208)


def pond(p):
    """> 0 on the water, about in metres"""
    x, z = p[..., 0] + 74, p[..., 1] + 16
    r = np.hypot(x / 43, z / 60)
    a = np.arctan2(z / 60, x / 43)
    r = r * (1 + .10 * np.sin(2 * a + 1.) + .07 * np.sin(3 * a + 2.4)) + .13 * noise(p, 34, 5, 3) + .035 * noise(p, 7, 6, 2)
    return (1 - r) * 46


# ------------------------------------------------------------ the shape of it
p = table(FAR)
x, z = p[..., 0], p[..., 1]
r0 = np.hypot(x, z)
lake = pond(p)
off = np.maximum(-lake, 0)
warp = np.stack([x + 120 * noise(p, 620, 21, 3), z + 120 * noise(p, 620, 22, 3)], -1)
h = 1.2 + .055 * np.minimum(off, 260) + 9 * noise(p, 210, 11, 4) * step(20, 150, off) + (30 * noise(p, 520, 12, 3) + 26) * step(150, 700, off)
# the hill that burns: along the whole west shore, with a gap in it for the mountain behind
foot = -126 + 12 * noise(p, 120, 13, 2)
crest_x = -335 + 36 * noise(p, 260, 14, 2)
t = np.clip((foot - x) / (foot - crest_x), 0, 4)
tall = 128 - 94 * np.exp(-((z + 262) / 96) ** 2) - 60 * step(250, 520, z) - 45 * step(-420, -620, z) + 14 * noise(p, 170, 15, 3)
spurs = noise(np.stack([x * .30, z + .25 * x], -1), 92, 16, 3, kind='crest')
hill = tall * np.where(t < 1, .5 - .5 * np.cos(np.pi * np.clip(t, 0, 1)) + .10 * np.sin(np.pi * np.clip(t, 0, 1)), 1 - .16 * np.clip(t - 1, 0, 3)) * (.76 + .34 * spurs * np.clip(t * 1.6, 0, 1))
h = np.maximum(h, h * .3 + hill)
h = h + 52 * bump(p, (205, -330), 170) + 16 * bump(p, (130, -215), 70) + 34 * bump(p, (260, 40), 130) + 24 * bump(p, (-60, 300), 120)


def peak(cx, cz, high, wide, seed, edges=4, turn=0.):
    d = warp - np.array([cx, cz])
    r = np.hypot(d[..., 0], d[..., 1])
    s = .5 + .5 * np.cos((np.arctan2(d[..., 1], d[..., 0]) + turn) * edges + 1.4 * noise(p, 420, seed, 3))
    q = np.minimum(r / (wide * (.66 + .50 * s ** 1.5)), 1)
    return high * (1 - q) ** 1.25 * (1 + .10 * q) * (1 - .10 * np.exp(-(q / .10) ** 2))


mount = np.zeros_like(h)
for a in ((-1390, -1130, 900, 900, 31, 3, .5), (-820, -1700, 500, 800, 32, 4, 1.2), (-1800, -300, 470, 800, 33, 3, 2.), (60, -1850, 380, 800, 34, 4, .2), (900, -1600, 330, 800, 35, 3, .9), (1650, -800, 300, 850, 36, 3, 0.),
          (1700, 500, 260, 800, 37, 4, .7), (700, 1700, 230, 800, 38, 4, 1.), (-900, 1500, 280, 900, 39, 3, 0.)):
    mount = kit.smax(mount, peak(*a), 60.)
mount = mount * (.70 + .34 * noise(warp, 560, 41, 5, .48, kind='crest') + .16 * noise(warp, 230, 44, 4, .5, kind='crest'))
h = h + mount * step(330, 700, r0)
hard = np.maximum(step(420, 330, r0), .25)
h = rain(h, CELL_FAR, 260000, hard, 3, carries=2.4, bites=.32, steps=80)
h = slide(h, CELL_FAR, .95, 26, (hard > .9) * 1.)
h += (15 * noise(warp, 130, 45, 4, .5, kind='crest') - 5) * step(90, 300, mount)
h = np.maximum(ndimage.gaussian_filter(h, .7), 1.1)
say('land', h.max())

# ------------------------------------------------------------ the ground one walks on
far = h
near = finer(far)
q = table(NEAR)
d, s, side = line_far(q, WAY)
db, sb, _ = line_far(q, BROOK)
sb = ndimage.gaussian_filter(sb, 1.5)
run = np.arange(len(BROOK)) * np.linalg.norm(np.diff(BROOK, axis=0), axis=1).mean()
SLOPE = lambda s: np.interp(s, [0, 12, 40, 58, 80, 120, 160, 340], [0, .10, .42, .95, 3.6, 10.0, 15.5, 44.])
steps, a = [], 44.
g = np.random.default_rng(8)
while a < run[-1]:                                             # the water goes down in steps, over stones
    b = a + g.uniform(2.6, 7.5)
    steps.append((a + .3, SLOPE(b) - SLOPE(a)))
    a = b
fine = np.arange(0, run[-1] + 2, .1)
fall = SLOPE(np.minimum(fine, 44)) + sum(k * step(a, a + min(.30 + .35 * k, .9), fine) for a, k in steps)
WATER = lambda s: np.interp(s, fine, fall)                     # how high the brook stands
sy = ndimage.gaussian_filter1d(fall, 30, mode='nearest')
lowly = np.interp(sb, fine, sy)
near = near + (lowly + 1.0 + .20 * db + 2.2 * noise(q, 22, 47, 3) * step(3, 14, db) - near) * step(46, 9, db)
near += 1.1 * noise(q, 30, 42, 3) * step(4, 22, d) + .38 * noise(q, 8.5, 43, 3) * step(2.5, 7, d) + .10 * noise(q, 2.6, 44, 3) * step(1.3, 3.2, d)
soft = ndimage.gaussian_filter(near, 12)
sway = np.arange(len(WAY)) * np.linalg.norm(np.diff(WAY, axis=0), axis=1).mean()
road = ndimage.gaussian_filter1d(at(soft, WAY, NEAR), 9, mode='nearest')
kb = int(np.argmin(np.linalg.norm(WAY[:, None] - BROOK[None], axis=-1).min(1)))      # where the bridge is
BRIDGE = WAY[kb]
sbridge = float(line_far(BRIDGE[None], BROOK)[1][0])
deck = float(WATER(sbridge)) + 1.28
free_ = np.maximum(np.abs(sway - sway[kb]) - 5, 0)
road = np.clip(road, deck - .068 * free_, deck + .068 * free_)
for _ in range(2):                                             # no cart climbs more than 8 metres in a hundred
    road = np.minimum.reduce([np.min(road[None] + .072 * np.abs(sway[:, None] - sway[None]), 1), road])
road = np.maximum(ndimage.gaussian_filter1d(road, 5, mode='nearest'), 1.0)
road[abs(sway - sway[kb]) < 4] = deck
on = np.interp(s, sway, road)
near = on + (near - on) * step(2.6, 17, d)
steeply = (.34 - .20 * np.clip(1.6 * bump(q, (108, -214), 60), 0, 1)) * np.maximum(d - 2.6, 0) + 5e-4 * np.maximum(d - 20, 0) ** 2.4      # beside the way the land goes up and down gently, most of all where one looks out
near = on + np.sign(near - on) * kit.smin(np.abs(near - on), steeply + .02, .2 + 0 * d)
print('steepest', round(float(np.abs(np.gradient(road, sway)).max()), 3), 'bridge at', BRIDGE.round(1), round(deck, 2), 'road ends', road[0].round(1), road[-1].round(1))
near += .16 * np.exp(-((d - 2.5) / .6) ** 2) * (1 + .6 * noise(q, 3., 55, 2)) - .13 * step(1.9, 1.0, d) - .07 * np.exp(-((d - .75) / .22) ** 2)
wet = pond(q)
shore = .16 + .30 * np.maximum(-wet, 0) ** .82 + 1.6 * np.maximum(-wet - 11, 0) + .05 * noise(q, 2.2, 56, 2)
near = np.where(wet < 0, np.maximum(np.minimum(near, kit.smin(near, shore, .5)), .07), near)
near = np.where(wet >= 0, np.minimum(.05 - .05 * wet - .9 * step(2, 16, wet) + .05 * noise(q, 3., 57, 2), .05 - .10 * wet), near)
w = 1.45 + .40 * noise(np.stack([sb, 0 * sb], -1), 9, 45, 2) + .5 * step(26, 6, sb)
level = np.interp(sb, fine, fall)
bank = level + .16 + .36 * np.maximum(db - w, 0) + .16 * noise(q, 1.6, 46, 2)
inland = wet < -.5
near = np.where((db < 9) & inland, np.minimum(near, kit.smin(near, bank, .4)), near)
near = np.where((db < 6) & (db >= w) & inland, np.maximum(near, level + .10 + .05 * noise(q, 1.2, 48, 2)), near)
near = np.where((db < w) & inland, level - .10 - .24 * np.sqrt(np.clip(1 - db / w, 0, 1)) + .04 * noise(q, .8, 49, 2), near)
ub, vb = (q - BRIDGE) @ unit(WAY[kb + 2] - WAY[kb - 2]), (q - BRIDGE) @ (unit(WAY[kb + 2] - WAY[kb - 2])[::-1] * [-1, 1])
near = np.maximum(near, deck - .14 - 2.4 * np.maximum(np.maximum(2.5 - np.abs(ub), np.abs(vb) - 2.3 - .2 * noise(q, 1.5, 58, 2)), 0) - 9 * (np.abs(ub) > 9))      # the banks carry the bridge
near += .17 * step(7., 3.4, np.abs(ub)) * step(2.3, 2.7, np.abs(ub)) * step(2.7, 1.9, np.abs(vb))      # and the way meets it without a step
k = rim(NEAR, 40.)
near = near * k + finer(far) * (1 - k)
far, near = join_tables(far, near)
slope = lambda h, c: np.hypot(*np.gradient(h, c))
sn, sf = slope(ndimage.gaussian_filter(near, 1.5), CELL_NEAR), slope(ndimage.gaussian_filter(far, 1), CELL_FAR)
say('near')


# ------------------------------------------------------------ which trees stand where, and how far each has turned
def moods(p):
    """how red the wood is, how much of it is birch, how many firs, how open it is"""
    red = .50 + .75 * noise(p, 230, 71, 3) + .38 * noise(p, 62, 72, 3)
    red = red + 1.0 * bump(p, (40, 104), 62) - 1.5 * bump(p, (82, 214), 74) + .45 * bump(p, (-30, -10), 50) + .5 * bump(p, (-190, -20), 100) + .6 * bump(p, (30, -72), 36) - .3 * bump(p, (60, -140), 50)
    birch = step(.34, .10, red) + .9 * bump(p, (84, 212), 70)
    firs = step(.24, .46, noise(p, 150, 73, 3) + .25 * noise(p, 40, 74, 2)) * .55 + .02
    firs = firs * (1 - np.clip(1.3 * bump(p, (40, 104), 74) + 1.2 * bump(p, (82, 214), 84), 0, 1))
    free = np.maximum(1.25 * bump(p, LOOKOUT, 40), .9 * step(.36, .5, noise(p, 90, 75, 3)))
    return np.clip(red, 0, 1), np.clip(birch, 0, 1), firs, np.clip(free, 0, 1)


KINDS = ['fan0', 'fan1', 'fan2', 'beech0', 'beech1', 'birch0', 'birch1', 'aspen0', 'fir0', 'fir1']
TONE = dict(fan=(.05, .56), beech=(.33, .69), birch=(.58, .73), aspen=(.63, .73), fir=(1., 1.))      # from which to which tone each kind turns


def choose(p, g):
    red, birch, firs, _ = moods(p)
    m = step(.40, .85, red) * .80 + .08
    b = birch * .85
    w = np.stack([m * .46, m * .40, m * .14, (1 - m) * (1 - b) * .55, (1 - m) * (1 - b) * .45, (1 - m) * b * .38, (1 - m) * b * .30, (1 - m) * b * .32, firs * .5, firs * .5], -1)
    w[..., :8] *= (1 - firs)[..., None]
    c = np.cumsum(w, -1)
    kind = np.minimum((g.random(len(p))[:, None] * c[:, -1:] > c).sum(1), 9)
    lo, hi = np.array([TONE[KINDS[i].rstrip('012')] for i in kind]).T
    k = np.clip(.5 + .95 * noise(p, 46, 76, 2) + g.normal(0, .20, len(p)) - .5 * (red - .55), 0, 1)
    return kind, lo + (hi - lo) * k


sheet, box = np.zeros((512, 1024, 4), np.uint8), {}
for i, (name, im) in enumerate(art.plants().items()):
    c, r = i % 8, i // 8
    k = ndimage.distance_transform_edt(im[..., 3] < 100, return_distances=False, return_indices=True)
    im = np.dstack([im[..., :3][k[0], k[1]], im[..., 3]])
    sheet[r * 128:(r + 1) * 128, c * 128:(c + 1) * 128] = im
    e = .5 / 128
    box[name] = ((c + e) / 8, (r + e) / 4, (c + 1 - e) / 8, (r + 1 - e) / 4)
land.picture('plants.png', sheet, True)
B = lambda n, many: [box[n + str(i)] for i in range(many)]
MODELS = {
    'fan0': (grow.fan_maple(1, 8.2, 10.4, B('maple', 4), size=2.3), 'bark'), 'fan1': (grow.fan_maple(12, 7.0, 8.6, B('maple', 4), stems=2, size=2.1), 'bark'),
    'fan2': (grow.fan_maple(23, 3.6, 4.2, B('maple', 4), 2, .3, .06, 3, 1.35), 'bark'),
    'beech0': (grow.crown_tree(3, 17.5, 11., B('beech', 2), trunk=.30, limbs=15, cards=168), 'bark'), 'beech1': (grow.crown_tree(33, 14.5, 9.4, B('beech', 2), trunk=.24, bare=.30, limbs=14, cards=160), 'bark'),
    'birch0': (grow.crown_tree(4, 13.5, 6.4, B('birch', 2), .145, .34, 12, 105, 1.8, 1.5, .45, stems=2, moss=.85, stretch=.5, sides=((7, 4, 0, 0), (5, 0, 0, 0))), 'white'),
    'birch1': (grow.crown_tree(44, 15., 5.6, B('birch', 2), .16, .38, 11, 90, 1.8, 1.5, .45, moss=.85, sides=((7, 4, 0, 0), (5, 0, 0, 0))), 'white'),
    'aspen0': (grow.crown_tree(5, 15.5, 5.0, B('aspen', 2), .15, .46, 12, 95, 1.7, 1.1, .2, moss=.75, sides=((7, 4, 0, 0), (5, 0, 0, 0))), 'pale'),
    'fir0': (grow.fir(6, 19., .150, B('fir', 2)), 'rough'), 'fir1': (grow.fir(7, 13., .175, B('fir', 2)), 'rough')}
pics, sizes = [], []
for name in KINDS:
    lods, bark = MODELS[name]
    leaf = 'needles' if name.startswith('fir') else 'trembling' if name.startswith('aspen') else 'golden' if name.startswith('birch') else 'leaves'
    for j, ((v, n, c, t, uv), (lv, ln, luv, lc, lt)) in enumerate(lods):
        land.shape('%s_%d' % (name, j), v, n, t, bark + '_' * j, c, uv, kind=True)
        land.shape('%s_l%d' % (name, j), lv, ln, lt, leaf + '_' * j, lc, luv, kind=True)
    (v, n, c, t, uv), (lv, ln, luv, lc, lt) = lods[0]
    big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
    parts = [(v / big, n, t, np.full(len(v), .02)), (lv / big, ln, lt, lc[:, 0] * .88 + .12, luv)]
    for a in ((2.1,) if 'fir' not in name and 'fan' not in name else ()):      # so few twigs look like one big leaf from afar: the picture gets a second crown, turned and darker, behind the first
        r = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
        parts.append((lv @ r.T / big - [0, .012, .16], ln @ r.T, lt, (lc[:, 0] * .88 + .12) * .66, luv))
    pics.append(sprite(parts, .5, 128, sheet))
    sizes.append(big)
    print(name, [(len(a[3]), len(b[4])) for a, b in lods], round(big, 1))


def wood(singles, seed, many, high):
    """a small wood that goes uphill: one row of trees before two others, so that far slopes are no stripes"""
    out = clump(singles, seed, many, high)
    for k, up_ in ((1, .17), (2, .33)):
        back, d_ = clump(singles, seed + 20 * k, many - 2 * k, high), int(128 * up_)
        back = np.concatenate([back[d_:], back[-1:].repeat(d_, 0) * [1, 1, 1, 0]]).astype(np.uint8)
        back[..., 0] = back[..., 0] * (1 - .10 * k)
        out = np.where((out[..., 3:] > 100), out, back)
    y, x_ = np.mgrid[0:128, 0:128]
    on_ = np.nonzero((out[..., 3] > 100).any(1))[0]
    tall_ = np.clip((127 - y) / (127 - on_[0]), 0, 1)
    lumps = noise(np.stack([x_, y], -1).astype(float), 15, 300 + seed, 2) + .5 * noise(np.stack([x_, y], -1).astype(float), 5, 310 + seed, 1)
    round_ = np.abs(x_ - 63.5) / 64 < .90 - .42 * tall_ ** 2.2 + .22 * lumps      # no straight sides and no flat top, or it is a coloured box from afar
    out = np.where(round_[..., None], out, out * [1, 1, 1, 0])
    e = ndimage.distance_transform_edt(out[..., 3] < 100, return_distances=False, return_indices=True)
    return np.dstack([out[..., :3][e[0], e[1]], out[..., 3]]).astype(np.uint8)


pics += [wood(pics[:2], 1, 9, .46), wood(pics[3:5], 2, 8, .54), wood(pics[3:5] + pics[8:9], 3, 9, .54), wood(pics[8:10], 4, 12, .54), wood(pics[5:8], 5, 11, .54), pics[0]]
land.picture('trees.png', np.concatenate([np.concatenate(pics[i:i + 4], 1) for i in range(0, 16, 4)], 0), True)
sizes = np.array(sizes + [24., 32., 34., 34., 28., 1.])
say('trees')

g = np.random.default_rng(7)
red, birch, firs, free = moods(q)
OLD = np.array([-30.5, -13.])                                  # the great old maple on the shore
CAMP = np.array([-21., 16.])                                   # an open spot on the shore
grows = (wet < -2.0) * step(2.6, 3.6, db) * (1 - free) * step(1.8, 1.5, sn) * (np.linalg.norm(q - OLD, axis=-1) > 9) * (np.linalg.norm(q - CAMP, axis=-1) > 8)
view = (np.linalg.norm(q - [-26, 2], axis=-1) > 11)            # one sees the water from the way
hero = np.array([  # x, z, kind, size, tone: the red hollow, the first birches, the brook
    (43.0, 128, 0, 1.30, .10), (56.5, 121, 0, 1.25, .22), (44.6, 113, 1, 1.45, .30), (55.4, 105, 0, 1.28, .08), (39.0, 98, 0, 1.22, .20), (51.5, 92, 1, 1.42, .40), (31.5, 88, 0, 1.30, .14), (39.8, 74, 0, 1.24, .28), (22.5, 73, 1, 1.40, .10),
    (24.0, 55, 0, 1.26, .36), (9.6, 65, 0, 1.22, .18), (38.0, 141, 1, 1.42, .34), (53.4, 146, 0, 1.24, .16), (-1.4, 46, 1, 1.35, .26), (5.5, 38, 0, 1.2, .44),
    (92.0, 232, 5, 1.05, .72), (80.6, 226, 6, 1.0, .71), (92.8, 219, 7, 1.0, .70), (77.4, 212, 5, 1.1, .71), (89.4, 205, 6, 1.1, .68), (71.0, 199, 7, 1.05, .71), (83.5, 194, 5, 1.0, .72), (64.6, 187, 6, 1.0, .71), (74.0, 183, 7, 1.1, .70), (56.0, 175, 5, 1.0, .71),
    (-3.0, -50, 0, 1.15, .12), (14.5, -50, 0, 1.2, .24), (21.0, -71, 1, 1.35, .08), (35.0, -66, 0, 1.15, .34), (40.0, -92, 1, 1.3, .16), (56.0, -80, 0, 1.2, .28), (-22.0, -45, 1, 1.2, .30), (-20.5, -63, 0, 1.1, .20)])
apart = lambda a, b, r: np.linalg.norm(a[:, None] - b[None], axis=-1).min(1) > r
gap = 6.4 + 2.2 * step(-.1, .4, noise(q, 50, 77, 2)) + 1.6 * step(50, 120, d)
trees = sow(gap, grows * view * step(3.6, 4.4, d), 11, 2.4)
trees = trees[apart(trees, hero[:, :2], 5.4)]
kind, tone = choose(trees, g)
size = g.uniform(.80, 1.18, len(trees))
close = at(d, trees, NEAR) < 6.5                               # whatever stands at the way lets a cart pass under it
size[close & (kind < 2)] = 1.28
kind[(kind > 4) & (kind < 8) & (np.linalg.norm(trees - [48, 100], axis=1) < 46)] = 0      # no white trunks in the red hollow
kind[close & (kind == 2)] = 1
size[close & (kind == 2)] = 1.28
low = sow(9., grows * step(4.5, 6.5, d) * step(110, 60, d) * .45, 12, .8)      # young maples under the big ones
low = low[apart(low, trees, 3.) & apart(low, hero[:, :2], 3.5) & (np.linalg.norm(low - [-30, 8], axis=1) > 24)]
trees = np.concatenate([hero[:, :2], trees, low])
kind = np.concatenate([hero[:, 2].astype(int), kind, np.full(len(low), 2)])
size = np.concatenate([hero[:, 3], size, g.uniform(.7, 1.25, len(low))])
tone = np.concatenate([hero[:, 4], tone, np.clip(.30 + .8 * noise(low, 60, 78, 2) + g.normal(0, .12, len(low)), .04, .74)])
feet = np.column_stack([trees[:, 0], at(near, trees, NEAR) - .10, trees[:, 1]])
luck = np.column_stack([tone, g.random(len(trees))])
for i, name in enumerate(KINDS):
    m = kind == i
    land.crowd(name, feet[m], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], [9, 58], size[m], luck=luck[m], seed=i, cell=12)

# further away: single trees, then small woods in one picture, then only what the ground is painted with
away = np.hypot(x + 20, z)
high_ = far + 60 * noise(p, 170, 62, 3)
bald = step(500, 640, high_)
outside = np.maximum(np.abs(x), np.abs(z)) > NEAR / 2
gapf = 7.6 + 9 * step(330, 560, away) + 6 * step(620, 900, away)
fp = strew(FAR, gapf, np.where(outside, step(940, 760, away) * (1 - bald) * step(1.4, 1.1, sf), 0), 13, 2.2)
fk, ft = choose(fp, g)
many = g.random(len(fp)) < step(340, 540, np.hypot(fp[:, 0] + 20, fp[:, 1]))
fk = np.where(many, np.array([10, 10, 10, 11, 12, 14, 14, 14, 13, 13])[fk], fk)
fs = g.uniform(.84, 1.2, len(fp))
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .4, fp[:, 1]])
allp, alls, allk = np.concatenate([feet, ff]), np.concatenate([size * sizes[kind], fs * sizes[fk]]), np.concatenate([kind, fk])
in_ = np.arange(len(allp)) < len(feet)
allt = np.column_stack([np.concatenate([tone, ft]), g.random(len(allp))])
cells_ = np.stack([allk % 4, allk // 4], 1)
land.crowd('far_trees_in', allp[in_], [[], ['sprite']], [58, 9000], alls[in_], 0., luck=allt[in_], sprite=cells_[in_], paint='far_trees', cell=12)
land.crowd('far_trees', allp[~in_], [['sprite']], [9000], alls[~in_], 0., luck=allt[~in_], sprite=cells_[~in_], paint='far_trees', cell=256)
say(len(trees), 'trees near', len(fp), 'far')

old = grow.old_maple(B('maple', 4))
names = []
for j, ((v, n, c, t, uv), (lv, ln, luv, lc, lt)) in enumerate(old):
    land.shape('old_%d' % j, v, n, t, 'oldbark', c, uv, kind=True)
    land.shape('old_l%d' % j, lv, ln, lt, 'leaves_', lc, luv, kind=True)
    names.append(['old_%d' % j, 'old_l%d' % j])
old_y = float(at(near, OLD[None], NEAR)[0]) - .10
land.crowd('old_maple', np.array([[OLD[0], old_y, OLD[1]]]), names, [16, 48, 9000], 1., np.pi * .96, luck=np.array([[.17, .6]]))
land.crowds[-1]['cells'][0][3] = 12.
land.crowds[-1]['cell'] = 0

# ------------------------------------------------------------ what lies where
crown = np.where(kind < 2, 5.2, np.where(kind == 2, 2.4, np.where(kind < 5, 5., 3.2))) * size
under = np.zeros((2, N, N))
ij = lambda a: np.clip(((a / NEAR + .5) * (N - 1)).round().astype(int), 0, N - 1)
for who, m in enumerate((tone < .47, (tone >= .47) & (tone < .9))):      # every tree stands on a carpet of its own colour
    for lo, hi in ((0, 3), (3, 4.5), (4.5, 6), (6, 9)):
        j = m & (crown >= lo) & (crown < hi)
        if j.any():
            k = ij(trees[j])
            a = np.zeros((N, N))
            np.add.at(a, (k[:, 1], k[:, 0]), 1.)
            r = (lo + hi) / 2 * .62 / CELL_NEAR
            under[who] += ndimage.gaussian_filter(a, r) * 2 * np.pi * r * r
under[0] += 1.6 * bump(q, OLD, 9.)
patch = noise(q, 7., 81, 3)
redfall = np.clip(.95 * under[0] / (.75 + under.sum(0)) + .34 * patch * (under[0] > .1), 0, 1)
goldfall = np.clip(.95 * under[1] / (.75 + under.sum(0)) + .34 * noise(q, 6., 82, 3) * (under[1] > .1), 0, 1)
moss = np.clip(step(6.5, 1.4, db) * (.44 + 1.0 * noise(q, 2.4, 83, 3)) + .75 * step(.26, .5, noise(q, 15, 84, 3)) * step(.1, .5, firs + .3 * step(30, 8, np.abs(wet))), 0, 1) * step(1.6, 2.8, d)
worn = np.exp(-((d - .78) / .34) ** 2) + .55 * step(1.9, 1.1, d)      # two ruts where wheels have pressed the leaves into the earth, and between them leaves lie
track = np.clip(worn, 0, 1) * (.95 + .5 * noise(q, 2.6, 85, 3)) - .38 * np.exp(-(d / .26) ** 2)
redfall, goldfall = redfall * (1 - .62 * np.clip(worn, 0, 1)), goldfall * (1 - .5 * np.clip(worn, 0, 1))
bare = np.maximum(step(1.2, .2, np.abs(wet + .4)), step(w + .5, w - .1, db) * inland)      # wet earth along the water
lies_near = np.dstack([np.maximum(track, bare * (.75 + .3 * noise(q, 2., 86, 2))), redfall * (1 - .5 * free), goldfall, moss])
snow = step(520, 640, far + 70 * noise(p, 130, 63, 4)) * step(1.7, 1.0, sf)
fred, fbirch, ffirs, _ = moods(p)
foot_ = step(330, 210, far + 70 * noise(p, 190, 64, 3)) * step(700, 1050, away)      # the mountain's foot is still green
woodred = step(.42, .60, fred + .25 * noise(p, 40, 65, 3)) * (1 - snow)
woodgreen = np.maximum(foot_, ffirs * 1.2)
lies_far = np.dstack([woodred, woodgreen, snow, step(1.15, 1.6, sf + .5 * noise(p, 60, 66, 4)) * step(330, 470, far)])

# ------------------------------------------------------------ what grows on the ground
def tuft(name, boxes, wide, tall, paint, cards=2, low_=.45, sway_=1.):
    k = Cards()
    for i in range(cards):
        a = np.pi * i / cards + .4
        k.add((0, -.04, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(low_, 0, .5, 1), top=(1, sway_, .5, 1))
    v, n, uv, c, t = k.got()
    land.shape(name, v, n, t, paint, c, uv, kind=True)


up = lambda a, deep=0.: np.column_stack([a[:, 0], at(near, a, NEAR) - deep, a[:, 1]])
seen = step(70, 30, np.minimum(d, np.maximum(db, 0) + 12))
dry = (wet < -.6) & (db > w + .5)
k = Cards()                                                    # a fern: six fronds that bow out from the middle
for i in range(6):
    a = 2 * np.pi * i / 6 + .3 * (i % 2)
    e = np.array([np.cos(a), 0, np.sin(a)])
    k.add((0, 0, 0), np.cross([0, 1, 0], e) * .24, e * .52 + [0, .44, 0], box['fern%d' % (i % 2)], face=(0, 1, 0), col=(.4, 0, .5, 1), top=(1, .5, .5, 1))
v, n, uv, c, t = k.got()
land.shape('fern', v, n, t, 'dry', c, uv, kind=True)
tuft('sasa', B('sasa', 2), .46, .78, 'sasa', 2)
for i in range(2):                                             # near: blades, and every plume on a card of its own
    k, e = Cards(), np.random.default_rng(50 + i)
    for j in range(2):
        a = np.pi * j / 2 + .4 + i
        k.add((0, -.04, 0), np.array([np.cos(a), 0, np.sin(a)]) * .72, (0, 1.35, 0), box['susuki2'], face=(0, 1, 0), col=(.4, 0, .5, 1), top=(1, 1.2, .5, 1))
    for j in range(4 + i):
        a, r, b = 2.4 * j + e.uniform(0, 1), .10 + .05 * j, e.normal(.5, .55)
        o, w_ = np.array([np.cos(a) * r, e.uniform(1.00, 1.42), np.sin(a) * r]), np.array([np.cos(b), 0, np.sin(b)]) * .27
        k.add(o + w_ * .60, w_, (0, .54, 0), box['plume%d' % (j % 2)], face=(0, 1, 0), col=(.8, 1.4, .5, 1), top=(1, 2.2, .5, 1))
    v, n, uv, c, t = k.got()
    land.shape('susuki%d' % i, v, n, t, 'silver', c, uv, kind=True)
tuft('susuki_', [box['susuki3'], box['susuki3']], .86, 1.95, 'silver', 2, .30, 2.)
tuft('straw', B('straw', 2), .40, .42, 'straw', 2, .5, .8)
for i, name in enumerate(('red', 'gold', 'brown')):
    tuft('heap_' + name, [box['heap_' + name]], .55, .42 if i < 2 else .36, 'dry', 2, .55, 0.)
fern = sow(1.5, dry * seen * step(2.8, 4, d) * step(.05, .4, noise(q, 24, 91, 3) + .5 * step(16, 5, db)) * .55 * (1 - free), 21, .8)
land.crowd('fern', up(fern), [['fern']], [38], g.uniform(.7, 1.5, len(fern)), seed=31, cell=12)
sasa = sow(.85, dry * seen * step(3., 5, d) * step(.12, .34, noise(q, 34, 92, 3)) * .8 * (1 - free) * (1 - bump(q, (40, 104), 40)) * step(16, 26, np.linalg.norm(q - [-26, 6], axis=-1)), 22, .7)
land.crowd('sasa', up(sasa, .20), [['sasa']], [42], g.uniform(.65, 1.25, len(sasa)), seed=32, cell=12)
lea = np.clip(bump(q, LOOKOUT, 46) * 1.7, 0, 1)
silver = sow(.66, dry * step(3.2, 4.6, d) * np.clip(step(.35, .75, lea + .4 * noise(q, 14, 93, 3)) + .45 * step(3.4, .8, np.abs(wet + 2.6)) * step(.05, .35, noise(q, 18, 94, 2)) * step(12, 16, np.linalg.norm(q - [-26, 2], axis=-1))
              + .5 * step(9, 3, d) * step(.12, .4, noise(q, 30, 95, 2)) * bump(q, (88, 222), 60), 0, 1), 23, .9)
m = g.random(len(silver)) < .5
for i in range(2):
    a = silver[m == bool(i)]
    land.crowd('susuki%d' % i, up(a), [['susuki%d' % i], ['susuki_']], [9, 75], g.uniform(.72, 1.2, len(a)), seed=33 + i, cell=16)
straw = sow(.72, dry * np.clip(step(5.5, 2.6, d) * step(1.7, 2.3, d) * step(-.05, .4, noise(q, 9, 96, 2)) * .7 + .8 * step(.3, .7, lea) + .5 * step(3, .8, np.abs(wet + 1.8)), 0, 1), 24, .9)
land.crowd('straw', up(straw), [['straw']], [26], g.uniform(.6, 1.3, len(straw)), seed=35, cell=12)
heaps = sow(1.9, dry * step(1.9, 2.5, d) * step(6.5, 3., d) * .55 * step(-.25, .3, noise(q, 12, 97, 2)), 25, .8)
hr, hg = at(redfall, heaps, NEAR), at(goldfall, heaps, NEAR)
hk = np.where(np.maximum(hr, hg) < .38, 2, np.where(hr > hg, 0, 1))
for i, name in enumerate(('red', 'gold', 'brown')):
    a = heaps[hk == i]
    land.crowd('heap_' + name, up(a, .02), [['heap_' + name]], [28], g.uniform(.6, 1.3, len(a)), seed=36 + i, cell=16)
for i in range(2):                                             # shrubs that have turned dark red, along the water and where it is light
    b0, b1 = grow.bush(60 + i, (1.35, .95)[i], (1.7, 1.5)[i], B('bush', 2))
    for j, ((v, n, c, t, uv), (lv, ln, luv, lc, lt)) in enumerate((b0, b1)):
        land.shape('bush%d_%d' % (i, j), v, n, t, 'bark' + '_' * j, c, uv, kind=True)
        land.shape('bush%d_l%d' % (i, j), lv, ln, lt, 'leaves' + '_' * j, lc, luv, kind=True)
    a = sow(3.4, dry * (db > w + 1.6) * step(3.6, 5., d) * step(80, 40, d) * np.clip(.40 * step(.1, .4, noise(q, 26, 98 + i, 3)) + .55 * step(5, 1.4, np.abs(wet + 2.)) * step(-.1, .3, noise(q, 15, 87 + i, 2)) + .5 * step(.2, .5, lea) * step(.95, .6, lea), 0, 1), 26 + i, .7)
    a = a[apart(a, trees, 1.6) & (np.linalg.norm(a - CAMP, axis=1) > 6) & (np.linalg.norm(a - [-32, 4], axis=1) > 13) & (np.linalg.norm(a - OLD, axis=1) > 5)]
    land.crowd('bush%d' % i, up(a), [['bush%d_0' % i, 'bush%d_l0' % i], ['bush%d_1' % i, 'bush%d_l1' % i]], [10, 85], g.uniform(.7, 1.35, len(a)), luck=np.column_stack([np.clip(g.normal(.24, .09, len(a)), .10, .5), g.random(len(a))]), seed=40 + i, cell=16)
say(len(fern), 'ferns', len(sasa), 'sasa', len(silver), 'silver grass', len(straw), 'straw', len(heaps), 'heaps')

# ------------------------------------------------------------ stones, the brook, the bridge, a fallen trunk
things.pile(land)
things.stones(land)
st = sow(1.25, np.clip(.80 * step(w + 2.6, w + .3, db) * inland + .30 * step(2.2, .3, np.abs(wet + .2)) * step(-.1, .35, noise(q, 20, 67, 2)) + .035 * step(5, 9, d) * step(.05, .4, noise(q, 40, 68, 3)), 0, 1) * (np.linalg.norm(q - BRIDGE, axis=-1) > 3.6) * step(2.6, 3.4, d), 14, .9)
big = np.where(at(db, st, NEAR) < 5, g.uniform(.28, .95, len(st)) ** 1.2, g.uniform(.25, 1.25, len(st)) ** 1.5)
sp, ss = [], []
al = unit(np.gradient(BROOK, axis=0))
for a, k in steps:                                             # each step of the brook is a row of stones it runs over
    i = int(np.clip(a / run[-1] * (len(BROOK) - 1), 0, len(BROOK) - 1))
    if np.abs(BROOK[i]).max() > NEAR / 2 - 16:
        break
    o = np.array([-al[i, 1], al[i, 0]])
    for u in (-1.9, -1.15, -.45, .35, 1.1, 1.8):
        c = BROOK[i] + o * (u + g.normal(0, .12)) + al[i] * (.10 + g.normal(0, .16) + .16 * abs(u))
        lift = (.02 if abs(u) < .8 else .26) + g.normal(0, .05)
        sp.append([c[0], WATER(a) + k * .5 + lift - .20 - .1 * k, c[1]])
        ss.append((.34 + .42 * min(k, 1.1)) * g.uniform(.85, 1.25))
sp, ss = np.concatenate([up(st, .10), np.array(sp)]), np.concatenate([big, np.array(ss)])
sk = g.integers(0, 3, len(sp))
for i in range(3):
    m = sk == i
    land.crowd('stone%d' % i, sp[m], [['stone%d_0' % i], ['stone%d_1' % i], ['stone%d_2' % i]], [8, 20, 95], ss[m], seed=20 + i, cell=16)
things.brook(land, BROOK, run, WATER, steps, pond)
things.bridge(land, BRIDGE, unit(WAY[kb + 2] - WAY[kb - 2]), deck, float(WATER(sbridge)))
LOG = np.array([1.5, 71.5])
things.log(land, LOG, .5, lambda a: at(near, a, NEAR))
things.water(land, pond)
swim = sow(.95, (wet > .25) * np.clip(1.0 * step(3.6, .4, wet) * step(-.25, .25, noise(q, 11, 88, 2)) + .10 * step(-.1, .3, noise(q, 24, 89, 2)) + 1.1 * bump(q, OLD + [-6, 1], 7) + .8 * bump(q, (-40, -51), 6), 0, 1), 28, .9)
k = Cards()
k.add((0, 0, .5), (.5, 0, 0), (0, 0, -1.), (0, 0, 1, 1), face=(0, 1, 0))
v, n, uv, c, t = k.got()
land.shape('swims', v, n, t, 'swims', c, uv, kind=True)
near_red = at(redfall, swim, NEAR)
which = np.where(g.random(len(swim)) < .30, 2, np.where(g.random(len(swim)) < .68, 0, 1))
where = np.array([[list(box).index(n_) % 8, list(box).index(n_) // 8] for n_ in ('swim_red', 'swim_gold', 'swim_few')])
land.crowd('swims', np.column_stack([swim[:, 0], np.full(len(swim), .016), swim[:, 1]]), [['swims']], [85], g.uniform(.8, 1.5, len(swim)), sprite=where[which], seed=44, cell=24)
say('things')

# ------------------------------------------------------------ and write it all
falls = np.dstack([np.clip(under.sum(0) * .9, 0, 1), under[0] / np.maximum(under.sum(0), .05), np.zeros((N, N))])[::4, ::4]
land.picture('falls.png', (np.clip(falls, 0, 1) * 255).astype(np.uint8))
top_near = near.copy()
ts = size * sizes[kind]
stamp(top_near, near, NEAR, trees, ts * .93, np.array([9.6, 8.2, 4., 9.6, 8.4, 5.4, 4.8, 4.6, 4.4, 3.8])[kind] * size)
stamp(top_near, near, NEAR, OLD[None] - [[1.5, 0]], [9.], [14.])
holes = step(-.02, .10, noise(q, 2.3, 111, 2) + .10)                # a crown is no lid: the sun comes through in flecks
top_near = near + (top_near - near) * np.where(top_near > near + .5, holes, 1)
top_far = far.copy()
stamp(top_far, far, FAR, fp, fs * np.where(fk > 9, 16., sizes[fk] * .8), np.where(fk > 9, 24., 9.))
dist = np.maximum(np.hypot(x + 20, z) - 60, 40)
land.ground(far, near, 0.0066 * dist * np.where(z > 420, 1.8, 1), np.where(wet > 3, 3., np.clip(.045 + .011 * np.maximum(np.minimum(d - 3, db * 1.2), 0), .045, .42)), pieces=(9, 6))
say('triangles', land.tris['near'], land.tris['far'])
crowns = np.clip(under.sum(0), 0, 1)
land.pictures(far, near, lies_far, lies_near, top_far, top_near, dark_near=1.45 + 1.1 * crowns)      # under leaves it is not dark, they let light through
say('shade')
clouds.puffs(land.file('puffs.png'), low=2300, high=2700, cover=.50, long=900, flat=.55, seed=26, dense=.006)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.93, .085, 6, .6), (.76, .060, 8, .5), (.55, .040, 9, .4)], 27, 2.)
land.png_import('horizon.png')
clouds.drifting(kit.os.path.join(land.where, '../drifting.png'))
veils = []
for i in range(18):                                            # mist that lies on the water in the morning
    a, r = i * 2.39996, np.sqrt((i + .5) / 18)
    veils.append([-74 + np.cos(a) * r * 38, .9 + .8 * g.random(), -16 + np.sin(a) * r * 54, g.uniform(26, 48), g.uniform(2.2, 4.2), g.random(), g.uniform(.35, .7), 0])
for i in range(12):                                            # and hangs in the gap and along the hill
    veils.append([-200 - 90 * g.random(), 34 + 50 * g.random(), -300 + 420 * g.random(), g.uniform(90, 170), g.uniform(18, 34), g.random(), g.uniform(.22, .5), 0])
land.told['veils'] = np.round(np.array(veils, float), 3).tolist()
land.told['water'] = 0.
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
for name, a in dict(old=OLD, camp=CAMP, bridge=BRIDGE, lookout=LOOKOUT).items():
    land.told['spots'][name] = [float(a[0]), float(at(near, np.array([a], float), NEAR)[0]), float(a[1])]
walk = near.copy()                                             # feet go over the bridge, not through the brook
along = unit(WAY[kb + 2] - WAY[kb - 2])
u, v_ = (q - BRIDGE) @ along, (q - BRIDGE) @ np.array([-along[1], along[0]])
walk = np.where((np.abs(u) < 3.4) & (np.abs(v_) < 1.9), np.maximum(walk, deck + .02), walk)
land.save(walk)
say('done')

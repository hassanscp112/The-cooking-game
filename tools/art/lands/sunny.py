"""The sunny dry hills: a chalk road that swings from hill to hill between cypresses, ripe wheat, rows of lavender, olive trees a thousand years old on terraces,
and a hill of bare clay that the rain has cut into knife edges.
Real places it was looked at from: the Val d'Orcia and the Crete Senesi south of Siena in Tuscany, and the old olive groves of eastern and southern Spain."""
import os
import sys
import time

import numpy as np
from scipy import ndimage

import clouds
import landkit as kit
import sunny_ground as ground
import sunny_plants as grow
import tiles
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, line_far, noise, stamp, step, strew, table, thin_more, unit
from plants import Sheet, fewer_cards, flowers, grass_tuft, leaf_clump
from sunny_ground import FALLOW, GROVE, LAVENDER, MEADOW, PITCH, STUBBLE, TURNED, WAY, WAY2, WHEAT

SCANS = '/mnt/project-files/cc0/scans'
LANDS = '/mnt/project-files/cc0/scans-lands'
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('sunny')
g = np.random.default_rng(3)

# ------------------------------------------------------------ the stuffs: numbers for `which` in the look
MINE = {
    'gold': ('withered_grass', .45, .95, (1.04, .98, .76), None, .5),                 # 0 dry grass
    'chalk': ('stadium_limestone_gravel_floor', .55, .98, (1.05, 1., .92), None, .5),   # 1 the road
    'clay': ('mud_cracked_dry_riverbed_002', .34, 1.52, (1.05, 1.00, .90), None, .6),   # 2 bare clay
    'green': ('rocky_terrain_02', .55, 1.20, (1.02, 1., .84), None, .6),              # 3 what is still green
    'soil': ('dry_ground_rocks', .34, 1.30, (1.04, 1., .92), None, .6),               # 4 dust and small stones
    'lime': ('rock_boulder_dry', .40, 1.06, (1.06, 1., .90), None, .4),                # 5 limestone
    'straw': ('reed_thatch', .55, 2.05, (1.16, .98, .60), None, .5),                  # 6 ripe wheat
    'clods': ('farm_soil', .42, 1.75, (1.04, .98, .92), None, .5),                    # 7 turned earth
    'bloom': ('moss_ground', .10, .98, (.90, .82, 1.22), None, .5),                  # 8 lavender
    'leaf': ('moss_ground', .55, .62, (.86, 1., .82), None, .5),                      # 9 dense dark leaves
    'bark': ('bark_willow_02', .45, .80, (1.04, 1., .92), None, .3),                  # 10 olive bark
    'red': ('bark_pine', .85, .90, (1.10, .94, .82), None, .2),                       # 11 pine bark
    'lichen': ('moss_rock-lichen', .55, .92, (1.04, 1.02, .86), None, .3),            # 12
    'laid': ('broken_wall', .62, 1.12, (1.05, 1., .89), None, .5),                   # 13 a wall of loose stones
}
if 'tiles' in sys.argv or not os.path.exists(land.file('tiles.png')):
    print(tiles.pile([LANDS, SCANS], MINE, land.file('tiles.png'), None, '/tmp/out/sunny_tiles.jpg'))

# ------------------------------------------------------------ the ground
r = ground.make(say)
far, near, d, dl, on, bn = r['far'], r['near'], r['d'], r['dl'], r['on'], r['bare_near']
kn, tn, sn, kf, tf, sf = (r[k] for k in ('kind_near', 'turn_near', 'seam_near', 'kind_far', 'turn_far', 'seam_far'))
p, q = table(FAR), table(NEAR)
x, z = p[..., 0], p[..., 1]
qx, qz = q[..., 0], q[..., 1]
slope = lambda h, c: np.hypot(*np.gradient(h, c))
sl, sn_ = slope(ndimage.gaussian_filter(far, .8), CELL_FAR), slope(ndimage.gaussian_filter(near, 1.2), CELL_NEAR)
near_at = lambda s_, low=0.: np.column_stack([s_[:, 0], at(near, s_, NEAR) - low, s_[:, 1]])
far_at = lambda s_, low=0.: np.column_stack([s_[:, 0], at(far, s_, FAR) - low, s_[:, 1]])
pick = lambda t, s_, wide=NEAR: t[np.clip(((s_[:, 1] / wide + .5) * (N - 1)).round().astype(int), 0, N - 1), np.clip(((s_[:, 0] / wide + .5) * (N - 1)).round().astype(int), 0, N - 1)]

# fields: the kind in r, the way of its rows in g
kn = np.where((d < 2.7) | (dl < 2.4) | (on > .1) | (bn > .4), MEADOW, kn)
part, _ = ndimage.label(kn == LAVENDER)                     # what the road has cut off from the lavender hill is meadow
kn = np.where((kn == LAVENDER) & (part != np.bincount(part[part > 0]).argmax()) & (np.hypot(qx - ground.DOME[0], qz - ground.DOME[1]) < 130), MEADOW, kn)
inside = np.maximum(np.abs(x), np.abs(z)) < NEAR / 2 - 6
dw = np.minimum(line_far(p, WAY)[0], line_far(p, WAY2)[0])
kf = np.where((r['bare_far'] > .4) | (dw < 5), MEADOW, kf)
for k, t, f in ((kn, tn, 'near_fields.png'), (kf, tf, 'far_fields.png')):
    land.picture(f, np.dstack([k, (t / np.pi * 255 + .5) % 256, np.zeros_like(k)]).astype(np.uint8))

scrub = noise(p, 120, 201, 4)
creek = step(.30, .10, r['crease'] + .16 * scrub)
lies_far = np.dstack([step(4.6, 2.4, dw), r['bare_far'] * step(-.5, .1, noise(p, 70, 202, 3) + .5) * 1.0, np.maximum(creek * .85, (kf == FALLOW) * (.55 + .5 * noise(p, 60, 203, 3))),
                      np.where(kf == GROVE, .62 + .35 * noise(p, 40, 204, 3), .20 + .5 * noise(p, 90, 205, 3))])
dusty = noise(q, 9, 206, 3)
lies_near = np.dstack([np.maximum(step(2.9, 1.7, d) * (.86 + .4 * dusty) - .42 * np.exp(-(d / .30) ** 2) * (noise(q, 7, 207, 2) > -.12), step(1.5, .7, dl) * step(.5, .9, np.abs(dl - 0) + .3) * .45),
                       bn * (.62 + .75 * step(.25, .9, sn_) + .25 * dusty),
                       np.clip(.30 * noise(q, 26, 208, 3) + .12 + .5 * step(3.4, 2.3, d) * step(1.9, 2.5, d) * .6 + .35 * step(4, 1.6, dl) * (dl > 1.2) - .3 * on, 0, 1),
                       np.clip(on * (.46 + .75 * noise(q, 6, 209, 3)) + .55 * step(3.6, 2.2, d) * (.5 + dusty) + .34 * step(.2, .6, noise(q, 11, 210, 3)) * (kn == MEADOW), 0, 1)])
say('fields')


def grown(wide, gap, how_many, seed, tries=1., rim_=10.):
    """strew, but nothing on the outermost metres"""
    e = np.maximum(np.abs(x if wide == FAR else qx), np.abs(z if wide == FAR else qz)) < wide / 2 - rim_
    return strew(wide, gap, np.where(e, how_many, 0), seed, tries)



# ------------------------------------------------------------ small pictures of all plants

@grow.kept
def draw_plants():
    sheet = Sheet(4, 4)
    OL = [(88, 106, 82), (76, 94, 72), (100, 118, 94), (64, 80, 62), (112, 128, 108), (126, 140, 124)]
    sheet.paste(0, 0, grow.clump(1, OL, .15, .018, 190, .36, stem=(96, 88, 74)))
    sheet.paste(1, 0, grow.clump(2, OL, .17, .018, 130, .34, back=.5, stem=(96, 88, 74)))
    CY = [(46, 58, 40), (38, 49, 36), (56, 68, 44), (32, 42, 32), (66, 76, 48)]
    sheet.cell(2, 0, grow.flames(CY, 30))
    PI = [(58, 74, 46), (48, 64, 42), (70, 86, 52), (40, 54, 38), (82, 96, 58)]
    sheet.paste(3, 0, grow.clump(3, PI, .15, .006, 74, .35, tuft=9, back=.42))
    GO = [(150, 132, 84), (138, 120, 74), (162, 144, 96), (124, 108, 68), (172, 154, 106)]
    sheet.cell(0, 1, grow.oats(GO, [(168, 150, 104), (156, 138, 90), (180, 164, 120)]))
    sheet.cell(1, 1, grow.wheat([(144, 120, 70), (132, 108, 62), (156, 132, 80)], [(168, 140, 84), (156, 128, 74), (180, 152, 96)]))
    sheet.cell(2, 1, grow.oats([(152, 142, 88), (136, 128, 78), (166, 154, 98), (122, 118, 72)], [(176, 160, 110), (164, 146, 96)], 16, .8))
    sheet.cell(3, 1, grass_tuft([(150, 142, 86), (132, 128, 76), (166, 156, 100), (176, 164, 110)], 34, .7, .5))
    LV = [(84, 74, 138), (72, 62, 124), (96, 86, 150), (62, 54, 110), (108, 98, 158)]
    GR = [(104, 112, 88), (90, 98, 78), (118, 124, 100)]
    sheet.cell(0, 2, grow.spikes(LV, (106, 112, 88), 26, .95, .52, .10, GR))
    sheet.cell(1, 2, grow.spikes(LV, (106, 112, 88), 22, .92, .70, .14, GR))
    sheet.cell(2, 2, grow.broom([(84, 98, 48), (72, 86, 42), (98, 110, 56)], [(176, 142, 46), (164, 128, 38), (188, 156, 64)]))
    sheet.cell(3, 2, grow.poppies([(176, 44, 34), (160, 36, 30), (190, 56, 38)], (104, 112, 66)))
    sheet.paste(0, 3, leaf_clump(SCANS, 'leaves_oak-green', 4, many=60, sat=.42, bright=(.26, .56), tint=(.94, 1., .74), size=.15))
    sheet.paste(1, 3, leaf_clump(SCANS, 'leaves_oak-green', 5, many=46, sat=.40, bright=(.24, .62), tint=(.96, 1., .76), size=.16))
    RO = [(92, 104, 76), (78, 90, 66), (108, 118, 86), (66, 78, 58)]
    sheet.paste(2, 3, grow.clump(6, RO, .075, .012, 260, .38, back=.5))
    sheet.cell(3, 3, flowers([(150, 112, 146), (134, 98, 134), (166, 130, 156)], (104, 104, 74), (96, 102, 70), .62, 14, 'umbel'))
    return sheet, sheet.done()


sheet, pic = draw_plants()
land.picture('plants.png', pic, True)
say('leaves')
BOX = lambda i, j: sheet.box(i, j)

# ------------------------------------------------------------ trees
pics, sizes, wides = [], [], []


def tree(name, one, paint, leaf, offs=(.022, .06, .14), few=((.55, 1.28), (.30, 1.72)), dark=.02):
    """trunk and leaves in three finenesses, and the picture for far away"""
    v, n, c, t = one['v'], one['n'], one['c'], one['t']
    lv, ln, luv, lc, lt = one['leaves']
    for i, off in enumerate(offs):
        t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, one['uv'], c, t, off, crumbs=True), v, n, c, one['uv'])
        land.shape('%s_%d' % (name, i), v1, n1, t1, paint, c1, u1, kind=True)
        a = (lv, ln, luv, lc, lt) if i == 0 else fewer_cards(one['leaves'], *few[i - 1])
        land.shape('%s_l%d' % (name, i), a[0], a[1], a[4], leaf, a[3], a[2], kind=True)
    a = np.concatenate([v, lv])
    w = np.abs(a[:, [0, 2]]).max() * 2
    big = max(a[:, 1].max(), w)
    pics.append(sprite([(v / big, n, t, np.full(len(v), dark)), (lv / big, ln, lt, lc[:, 0] * .9 + .1, luv)], .5, 128, pic))
    sizes.append(big)
    wides.append(w)


ob = [BOX(0, 0), BOX(1, 0)]
tree('olive0', grow.olive(301, 5.6, 6.2, .75, 1.35, 6, ob), 'bark', 'silver')
tree('olive1', grow.olive(302, 4.9, 5.6, .60, 1.05, 5, ob, fork=.24, twist=-1.4, lumps=12, cards=12), 'bark', 'silver')
tree('cypress0', grow.cypress(311, 14.5, 3.1, [BOX(2, 0)], 130), 'leafy', 'leaves', (.03, .09, .18), dark=.5)
tree('cypress1', grow.cypress(312, 11., 2.7, [BOX(2, 0)], 110), 'leafy', 'leaves', (.03, .09, .18), dark=.5)
tree('pine0', grow.umbrella(321, 12.5, 11.5, [BOX(3, 0)]), 'red', 'leaves', (.03, .07, .15))
tree('oak0', grow.oak(331, 6.4, 7.6, [BOX(0, 3), BOX(1, 3)]), 'red', 'leaves', (.03, .08, .16))


def flame(seed, wide, dots=128):
    """a cypress as eighteen dots of a far picture still show it: broad low down, one clean tip"""
    e = np.random.default_rng(seed)
    y = 1 - (np.arange(dots)[:, None] + .5) / dots
    x_ = ((np.arange(dots) + .5) / dots - .5)[None]
    w = wide / 2 * np.clip(y / .16, .45, 1) ** .6 * np.clip((1 - y) / .74, 0, 1) ** .55 * (1 + .13 * np.sin(y * 21 + seed)) + .003
    w = w * (1 + ndimage.gaussian_filter(e.normal(0, 1, (dots, 1)), (1.6, 0)) * .22)
    f_x = np.clip(x_ / w, -1, 1)
    lit = ndimage.gaussian_filter(e.normal(0, 1, (dots, dots)), (2.6, 1.1)) * 1.6
    there = (np.abs(x_) < w) & (y < .985)
    a_ = np.stack([np.clip(.42 + lit + .25 * (y - .4), 0, 1), f_x * .42 + .5, np.clip(.5 + .22 + .1 * lit, 0, 1) * np.ones_like(f_x), there * 1.], -1)
    return (a_ * 255 + .5).astype(np.uint8)


pics[2], pics[3] = flame(1, .27), flame(2, .30)
pics += [clump([pics[5]], 1, 8, .50), clump([pics[0], pics[1]], 2, 6, .46)]
sizes += [15., 12.]
land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0), True)
sizes = np.array(sizes)
say('trees')

# the oldest of them all, with a trunk one can look into
one = grow.olive(300, 7.2, 10.5, 1.45, 3.3, 7, ob, fork=.31, twist=1.7, lumps=21, cards=17, card=1.35, cell=.065, off=.020, gap=.20, limbs=8, lean=.45)
i = int(np.argmin(np.linalg.norm(WAY - [6, 138], axis=1)))
al = unit(np.gradient(WAY, axis=0))
OLD = WAY[i] + np.array([-al[i, 1], al[i, 0]]) * -6.6
OLD_YAW = .9
say('the old one stands at', OLD, 'road at', WAY[i], i)

V = {k: [] for k in ('olive0', 'olive1', 'cypress0', 'cypress1', 'pine0', 'oak0', 'oaks', 'olives')}         # [x, z, size]
ORDER = list(V)
put = lambda k, xz, s=1.: V[k].append((xz[0], xz[1], s))
side = lambda i, s: WAY[i] + np.array([-al[i, 1], al[i, 0]]) * s
idx = lambda x_, z_: int(np.argmin(np.linalg.norm(WAY - [x_, z_], axis=1)))

# cypresses keep the road company: on its lower side all the way up, on both sides in the bends
bend = np.abs(np.gradient(np.unwrap(np.arctan2(al[:, 1], al[:, 0]))))
bend = ndimage.maximum_filter1d(ndimage.gaussian_filter1d(bend, 4), 13)
a = idx(-10, -6) + 16
k = a
while k < len(WAY) - 3:
    s_ = 1 if WAY[k, 1] < 40 else -1
    lower = 1 if at(near, side(k, 6)[None], NEAR)[0] < at(near, side(k, -6)[None], NEAR)[0] else -1
    if g.random() < .93:
        put('cypress0' if g.random() < .7 else 'cypress1', side(k, lower * g.uniform(4.0, 4.5)), g.uniform(.72, 1.08))
    if bend[k] > .045 and g.random() < .8:
        put('cypress1', side(k + 2, -lower * g.uniform(4.0, 4.5)), g.uniform(.7, 1.0))
    k += int(g.uniform(8.5, 11.5))
for x_, z_, s_ in ((-9.5, 128, 1.0), (-13., 122, .86), (-8., 119.5, .72), (62, 101, .95), (57, 108, .8), (-55, 70, .92), (-60, 63, .78), (43, 15, 1.0), (47, 21, .85)):
    put('cypress0', (x_, z_), s_)
put('pine0', (30, 66), 1.0)
put('pine0', (64, 58), .86)
put('pine0', (72, 66), .98)
put('oak0', (ground.DOME[0] - 6, ground.DOME[1] - 4), 1.05)            # alone on top of the lavender
taken = np.array([v_[:2] for k_ in V.values() for v_ in k_])

# olives on the terraces, one row on each
t = r['level']
f_ = t - np.floor(t)
places = grown(NEAR, 7.4, np.where((on > .97) & (f_ > .30) & (f_ < .72) & (np.hypot(qx - OLD[0], qz - OLD[1]) > 9) & (d > 7), 1., 0), 31, 5.)
for i_, (a_, b_) in enumerate(places):
    put('olive0' if g.random() < .55 else 'olive1', (a_, b_), g.uniform(.80, 1.18))
# oaks and olives that nobody planted
wild = grown(NEAR, 15., np.where((kn == MEADOW) & (d > 8) & (on < .05) & (bn < .1) & (dl > 5), .20 * step(.0, .35, noise(q, 60, 211, 3)), 0), 32, 1.2)
wild = wild[np.linalg.norm(wild[:, None] - taken[None], axis=-1).min(1) > 9]
wild = wild[(np.hypot(wild[:, 0], wild[:, 1] - 130) > 34)]
for a_, b_ in wild:
    put('oak0' if g.random() < .6 else 'olive1', (a_, b_), g.uniform(.6, 1.05))
n_near = {k: len(v_) for k, v_ in V.items()}

# far away: groves in their rows, oaks along the water's creases, cypresses along the road and on two hilltops
seen = (z < 330) & (np.hypot(x, z) < 1500) & ~(np.maximum(np.abs(x), np.abs(z)) < NEAR / 2)
flat_kind, flat_turn = kf.ravel(), tf.ravel()
for turn in np.unique(tf[(kf == GROVE) & seen]):
    m = (kf == GROVE) & (tf == turn) & seen
    zz, xx = np.nonzero(m)
    c = np.array([x[0, xx].mean(), z[zz, 0].mean()])
    rr = 230
    a_ = np.arange(-rr, rr, PITCH[GROVE] * (1 if np.hypot(*c) < 700 else 1.35))
    u, w = np.meshgrid(a_, a_)
    u, w = u.ravel() + g.normal(0, .5, u.size), w.ravel() + g.normal(0, .5, u.size)
    o = np.array([np.cos(turn), np.sin(turn)])
    s_ = c + u[:, None] * o + w[:, None] * np.array([-o[1], o[0]])
    s_ = s_[(np.abs(s_) < FAR / 2 - 8).all(1)]
    s_ = s_[pick(m, s_, FAR) & (pick(sf, s_, FAR) > 7) & (g.random(len(s_)) < .94)]
    for a_, b_ in s_:
        put('olive0' if g.random() < .5 else 'olive1', (a_, b_), g.uniform(.78, 1.1))
w = np.where(seen & (r['bare_far'] < .3), creek * step(-.25, .25, scrub) * .9 + .55 * (sf < 4.5) * step(0, .3, noise(p, 170, 212, 2)), 0)
oaks = grown(FAR, 13. + 6 * step(500, 1200, np.hypot(x, z)), w, 33, 2., 30)
for a_, b_ in oaks[pick(dw, oaks, FAR) > 9]:
    if g.random() < .5:
        put('oaks', (a_, b_), g.uniform(.6, 1.05))
    else:
        put('oak0', (a_, b_), g.uniform(.7, 1.25))
al2 = unit(np.gradient(WAY2, axis=0))
for k in range(2, len(WAY2) - 1, 3):
    for s_ in (-1, 1):
        if g.random() < .8:
            put('cypress0' if g.random() < .6 else 'cypress1', WAY2[k] + np.array([-al2[k, 1], al2[k, 0]]) * s_ * 5.5, g.uniform(.75, 1.08))


def hilltop(cx, cz, r_):
    m = (np.hypot(x - cx, z - cz) < r_)
    k = np.argmax(np.where(m, far, -1))
    return np.array([x.ravel()[k], z.ravel()[k]])


RINGS = [hilltop(-210, -400, 130), hilltop(330, -560, 120)]
for c, many in zip(RINGS, (34, 22)):                           # a round wood of cypresses, all alone on its hill
    for i_ in range(many):
        a_ = i_ * 2.39996
        rr = 11.5 * np.sqrt((i_ + .5) / many) * (many / 34) ** .5
        put('cypress0' if i_ % 3 else 'cypress1', c + rr * np.array([np.cos(a_), np.sin(a_)]) + g.normal(0, .4, 2), g.uniform(.82, 1.1))
say('rings at', RINGS)
top_near, top_far = near.copy(), far.copy()
allv = []
for k_, (name, v_) in enumerate(V.items()):
    v_ = np.array(v_).reshape(-1, 3)
    if not len(v_):
        continue
    in_ = np.arange(len(v_)) < n_near[name]
    low = .12 if name.startswith('olive') else .2
    yaw = g.random(len(v_)) * 2 * np.pi
    if in_.any():
        w = v_[in_]
        feet = near_at(w[:, :2], low)
        land.crowd(name, feet, [[name + '_%d' % j, name + '_l%d' % j] for j in range(3)], [10, 26, 58], w[:, 2], yaw[in_], seed=k_, cell=24)
        land.crowd(name + '_f', feet, [[], ['sprite']], [58, 9000], w[:, 2] * sizes[k_], 0., sprite=(k_ % 4, k_ // 4), paint='far_silver' if name.startswith('olive') else 'far_dark', cell=24, seed=k_)
    allv.append(np.column_stack([v_, np.full(len(v_), k_), in_]))
    hh = sizes[k_] * v_[:, 2] * (.94 if k_ < 4 or k_ == 5 else .9)
    ww = sizes[k_] * v_[:, 2] * {2: .22, 3: .25}.get(k_, .9)
    stamp(top_near, near, NEAR, v_[in_][:, :2], hh[in_], ww[in_])
    stamp(top_far, far, FAR, v_[~in_][:, :2], hh[~in_], np.maximum(ww[~in_], 5.))
allv = np.concatenate(allv)
for paint, them in (('far_silver', (0, 1, 7)), ('far_dark', (2, 3, 4, 5, 6))):
    m = np.isin(allv[:, 3], them) & (allv[:, 4] == 0)
    v_ = allv[m]
    kk = v_[:, 3].astype(int)
    land.crowd(paint, far_at(v_[:, :2], .3), [['sprite']], [9000], v_[:, 2] * sizes[kk], 0., sprite=np.stack([kk % 4, kk // 4], 1), paint=paint, cell=256)
    say(paint, len(v_))

# the old one in three finenesses
c_, s_ = np.cos(OLD_YAW), np.sin(OLD_YAW)
turn = np.array([[c_, 0, s_], [0, 1, 0], [-s_, 0, c_]])
at_ = np.array([OLD[0], at(near, OLD[None], NEAR)[0] - .28, OLD[1]])
lods = []
for off, much, big in ((.024, 1., 1.), (.06, .6, 1.25), (.14, .34, 1.62)):
    v, n, c, t, uv = one['v'], one['n'], one['c'], one['t'], one['uv']
    if off:
        t, v, n, c, uv = kit.thin.used(kit.thin.thinner(v, uv, c, t, off, crumbs=True), v, n, c, uv)
    lv, ln, lu, lc, lt = one['leaves'] if much == 1 else fewer_cards(one['leaves'], much, big)
    lods.append([(v @ turn.T + at_, n @ turn.T, t, 'bark', c, uv), (lv @ turn.T + at_, ln @ turn.T, lt, 'silver', lc, lu)])
land.lone('old', at_ + [0, 2.5, 0], lods, [11, 30, 400])
stamp(top_near, near, NEAR, [OLD], [6.], [8.])
say('planted')

# ------------------------------------------------------------ walls that hold the terraces
from skimage import measure                                     # noqa: E402
for i in range(3):
    for j, fine in enumerate((True, False)):
        f_1, s_1 = grow.laid(400 + i, fine)
        land.shape('laid%d_%d' % (i, j), f_1[0], f_1[1], f_1[4], 'wall', f_1[3], f_1[2], kind=True)
        land.shape('laid%d_%d_s' % (i, j), s_1[0], s_1[1], s_1[4], 'slab', s_1[3], s_1[2], kind=True)
v = np.array([(-1.5, -.3, .23), (1.5, -.3, .23), (-1.5, 1.33, .07), (1.5, 1.33, .07), (-1.5, 1.36, -1.1), (1.5, 1.36, -1.1)])      # and only its face and its top, for far away
land.shape('laid_2', v, unit(np.array([(0, .1, 1.)] * 2 + [(0, .6, 1.)] * 2 + [(0, 1., 0)] * 2)), np.array([(0, 1, 3), (0, 3, 2), (2, 3, 5), (2, 5, 4)]), 'wall', np.tile([.85, .0, 0, 1.], (6, 1)),
           np.column_stack([v[:, 0], -v[:, 1] - v[:, 2]]) / 2.4, kind=True)
wp, wy, wt = [], [], []
lev = np.where(on > .97, r['level'], np.nan)
soft = np.nan_to_num(lev, nan=-9)
for l in range(int(np.nanmin(lev)) + 1, int(np.nanmax(lev)) + 1):
    m = np.where(np.isnan(lev), np.nan, lev)
    for line in measure.find_contours(m, l - .045):
        xy = (line[:, ::-1] / (N - 1) - .5) * NEAR
        xy = np.stack([ndimage.gaussian_filter1d(xy[:, i_], 3, mode='nearest') for i_ in (0, 1)], 1)
        s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(xy, axis=0), axis=1))])
        if s_[-1] < 9:
            continue
        for a_ in np.arange(1.4, s_[-1] - 1.4, 2.82):
            p0, p1 = (np.array([np.interp(a_ + e, s_, xy[:, i_]) for i_ in (0, 1)]) for e in (-1.4, 1.4))
            v_ = unit(p1 - p0)
            mid_ = (p0 + p1) / 2
            up_ = np.array([-v_[1], v_[0]])
            if at(near, (mid_ + up_ * 1.2)[None], NEAR)[0] < at(near, (mid_ - up_ * 1.2)[None], NEAR)[0]:
                v_, up_ = -v_, -up_
            foot = at(near, (mid_ - up_ * .8)[None], NEAR)[0]
            head = at(near, (mid_ + up_ * 1.2)[None], NEAR)[0]
            if head - foot < .7:
                continue
            wp.append((mid_[0] - up_[0] * .22, foot, mid_[1] - up_[1] * .22))
            wy.append(np.arctan2(v_[1], -v_[0]))                # so that its face looks down the hill
            wt.append((head - foot) / 1.30)
wp, wy, wt = np.array(wp), np.array(wy), np.array(wt)
say(len(wp), 'pieces of wall', wt.min(), wt.max())
wk = g.integers(0, 3, len(wp))
for i in range(3):
    j = wk == i
    land.crowd('laid%d' % i, wp[j], [['laid%d_0' % i, 'laid%d_0_s' % i], ['laid%d_1' % i, 'laid%d_1_s' % i], ['laid_2']], [16, 60, 260], 1., wy[j], seed=61 + i, cell=24, squash=np.clip(wt[j], .7, 1.35))

# ------------------------------------------------------------ lavender in its rows, ripe wheat, grass, bushes, stones
lb = [BOX(0, 2), BOX(1, 2)]
for i in range(3):
    (v, n, t, c), cards = grow.lavender_row(500 + i, lb)
    land.shape('lav%d_0' % i, v, n, t, 'mound', c, kind=True)
    land.shape('lav%d_c' % i, cards[0], cards[1], cards[4], 'bloom', cards[3], cards[2], kind=True)
(v, n, t, c), _ = grow.lavender_row(510, lb, fine=False)
land.shape('lav_1', v, n, t, 'mound', c, kind=True)
turn = tn[(kn == LAVENDER) & (np.hypot(qx - ground.DOME[0], qz - ground.DOME[1]) < 40)][0]
turn = round(turn / np.pi * 255) / 255 * np.pi              # as the picture has it, so that both run together
o = np.array([np.cos(turn), np.sin(turn)])
c = np.array([-o[1], o[0]])
u = np.arange(-260, 260, 2.)
w = (np.arange(-150, 150) + .5) * PITCH[LAVENDER]            # in the middle of a row
uu, ww = np.meshgrid(u, w)
uu = uu + (np.arange(len(w)) % 2)[:, None] * 1.
s_ = uu.ravel()[:, None] * o + ww.ravel()[:, None] * c
s_ = s_[(np.abs(s_) < NEAR / 2 - 4).all(1)]
lav = ndimage.minimum_filter(((kn == LAVENDER) & (sn > 1.2)).astype(np.uint8), 5)
s_ = s_[(pick(lav, s_) > 0) & (g.random(len(s_)) < .985)]
lk = g.integers(0, 3, len(s_))
e = o * 1.
rise = (at(near, s_ + e, NEAR) - at(near, s_ - e, NEAR)) / 2
for i in range(3):
    j = lk == i
    land.crowd('lav%d' % i, near_at(s_[j]), [['lav%d_0' % i, 'lav%d_c' % i], ['lav_1']], [34, 120], g.uniform(.88, 1.12, j.sum()), np.arctan2(-o[1], o[0]) + np.pi * g.integers(0, 2, j.sum()) * 0, seed=70 + i, cell=12, rise=rise[j])
say(len(s_), 'pieces of lavender row')


def cards(name, got, paint):
    v, n, uv, c, t = got
    land.shape(name, v, n, t, paint, c, uv, kind=True)


cards('wheat', grow.tuft([BOX(1, 1)], .46, .92, 2, .45), 'grass')
cards('oats0', grow.tuft([BOX(0, 1), BOX(2, 1)], .42, .74, 2, .55), 'grass')
cards('oats1', grow.tuft([BOX(2, 1), BOX(3, 1)], .40, .46, 2, .55), 'grass')
cards('poppy', grow.tuft([BOX(3, 2)], .34, .66, 2, .6), 'grass')
road = np.maximum(np.maximum(step(46, 14, d), .6 * step(26, 9, dl)), .55 * (on > .1))
ww = grown(NEAR, .56, np.where((kn == WHEAT) & (d > 2.6), np.maximum(step(40, 20, d), .8 * step(24, 10, dl)), 0), 41, 1.6)
land.crowd('wheat', near_at(ww), [['wheat']], [38], g.uniform(.82, 1.12, len(ww)), seed=81, cell=12)
gg = grown(NEAR, .42, np.where((kn == MEADOW) & (d > 1.75) & (bn < .2), road * (.55 + .45 * step(-.35, .15, noise(q, 7, 213, 3))) * np.where(on > .1, .55, 1.), 0), 42, 2.2)
gk = noise(gg, 13, 214, 2) + g.normal(0, .25, len(gg)) + .5 * step(4.5, 2, pick(d, gg)) > .10
land.crowd('oats0', near_at(gg[~gk]), [['oats0']], [36], g.uniform(.6, 1.2, (~gk).sum()), seed=82, cell=12)
land.crowd('oats1', near_at(gg[gk]), [['oats1']], [36], g.uniform(.7, 1.3, gk.sum()), seed=83, cell=12)
pp = grown(NEAR, .9, np.where((d > 2.2) & (bn < .2) & (kn != LAVENDER), step(26, 6, d) * .5 * step(.16, .42, noise(q, 17, 215, 3)), 0), 43, .8)
land.crowd('poppy', near_at(pp), [['poppy']], [40], g.uniform(.75, 1.2, len(pp)), seed=84, cell=12)
say(len(ww), 'wheat', len(gg), 'grass', len(pp), 'poppies')
for name, seed, boxes, wide, tall, many, paint in (('broom', 601, [BOX(2, 2)], 1.9, 1.7, 9, 'leaves'), ('thyme', 602, [BOX(3, 3)], .85, .34, 6, 'leaves'), ('rosemary', 603, [BOX(2, 3)], 1.25, .85, 10, 'silver')):
    body, cc = grow.cushion(seed, wide, tall, boxes, many)
    if name == 'rosemary':
        land.shape(name + '_b', body[0] * [1, .75, 1], body[1], body[2], 'mound_green', body[3], kind=True)
    cards(name + '_c', cc, paint)
    cards(name + '_c1', fewer_cards(cc, .5, 1.35), paint)
free = np.where((kn == MEADOW) & (d > 3.2) & (bn < .25), 1., 0)
for name, gap, much, long, reach, until, s0, s1, i in (('broom', 3.4, .75, 34, 130, 90, .6, 1.25, 1), ('thyme', 1.5, .8, 15, 34, 40, .6, 1.5, 2), ('rosemary', 2.6, .6, 27, 80, 70, .6, 1.3, 3)):
    s_ = grown(NEAR, gap, free * much * step(reach, reach * .5, d) * step(.08, .40, noise(q, long, 220 + i, 3)) * np.where(on > .1, .35, 1), 50 + i, .9)
    if name == 'broom':                                     # not before the best views
        s_ = s_[np.hypot(s_[:, 0] + 3, s_[:, 1] - 128) > 13]
    land.crowd(name, near_at(s_), [[name + '_b'] * (name == 'rosemary') + [name + '_c'], [name + '_b'] * (name == 'rosemary') + [name + '_c1']], [18, until], g.uniform(s0, s1, len(s_)), seed=90 + i, cell=16 if i > 1 else 24)
    say(len(s_), name)
for i in range(3):
    v, n, c, t = grow.boulder(i)
    for j, off in enumerate((.02, .11)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'stone', c2, kind=True)
st = grown(NEAR, 2.4, np.where((d > 2.9) & (kn == MEADOW), .20 * step(.12, .4, noise(q, 30, 216, 3)) * step(60, 10, d) + .10 * step(5, 3, d) + .25 * step(.35, .6, sn_) * (bn < .2) * (on < .5), 0), 44, .8)
sk = g.choice(3, len(st))
for i in range(3):
    j = sk == i
    land.crowd('stone%d' % i, near_at(st[j], .10), [['stone%d_0' % i], ['stone%d_1' % i]], [18, 110], g.uniform(.16, .75, j.sum()) ** 1.2 * 1.2, seed=100 + i, cell=24)
say('things')

# ------------------------------------------------------------ fog in the hollows at dawn: sheets that face the eye, how thick they are says the hour (lands/sunny/sunny.gd)
hollow = ndimage.gaussian_filter(far, 40) - ndimage.gaussian_filter(far, 5)
w = np.where((z < 240) & (z > -1500) & (np.abs(x) < 1100) & (hollow > 5), step(5, 16, hollow), 0)
fs = grown(FAR, 95 + .06 * np.hypot(x, z), w, 71, 3., 200)
fs = fs[(pick(dw, fs, FAR) > 26) & (np.hypot(fs[:, 0], fs[:, 1] - 130) > 90)]
fw = g.uniform(110, 230, len(fs)) * (1 + np.hypot(*fs.T) / 2200)
land.told['veils'] = np.round(np.column_stack([fs[:, 0], at(far, fs, FAR) + 7, fs[:, 1], fw, fw * g.uniform(.13, .20, len(fs)), g.random(len(fs)), g.uniform(.55, 1., len(fs)), 0 * fw]), 2).tolist()
say(len(fs), 'sheets of fog')

# ------------------------------------------------------------ and write it all
dist = np.maximum(np.hypot(x, z - 60) - 60, 40)
back = np.where(z > 300, 2.5, 1)
wall_near = ndimage.maximum_filter((np.abs(f_ - .98) < .05) & (on > .5), 3)
near_tol = np.maximum(np.clip(.052 + .012 * np.maximum(d - 3, 0), .052, .5), np.maximum(np.clip(.10 + .003 * d, .1, .3) * (on > .5), .42 * (bn > .2)))
near_tol = np.where((d > 60) & (bn < .2) & (on < .5), .7, near_tol)
land.ground(far, near, .0052 * dist * back, near_tol)
say('triangles', land.tris['near'], land.tris['far'])
land.pictures(far, near, lies_far, lies_near, top_far, top_near)
say('shade')
clouds.puffs(land.file('puffs.png'), low=1100, high=1400, cover=.42, long=1000, flat=.9, seed=89, dense=.011)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.95, .062, 3, .35), (.82, .046, 5, .25), (.66, .034, 8, .2)], 44, 9.)
land.png_import('horizon.png')
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
for name, (a_, b_) in dict(old=OLD, dome=ground.DOME, ring=RINGS[0]).items():
    land.told['spots'][name] = [float(a_), float(at(near if max(abs(a_), abs(b_)) < 250 else far, np.array([[a_, b_]]), NEAR if max(abs(a_), abs(b_)) < 250 else FAR)[0]), float(b_)]
land.save(near)
say('done')

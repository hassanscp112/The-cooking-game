"""The land of the misty rice terraces: a hillside of water fields like steps that hold the sky, a round ringed hill, bamboo, rows of tea, and a valley full of mist.
Real places it was looked at from: Yuanyang in Yunnan in the months when the fields stand full of water, and the round hill Mam Xoi of Mu Cang Chai.
Besides what README.md names it needs: pip install shapely mapbox_earcut. The trees, houses and stones are kept in /tmp/lands_cache (or LANDS_CACHE) and take a minute the first time."""
import sys
import time

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree
from PIL import Image
from skimage.draw import polygon

import clouds
import landkit as kit
import terraces_shape as shape
import terraces_stuffs as stuffs
import terraces_things as things
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, finer, join_tables, line_far, noise, rim, stamp, step, strew, table, unit
from terraces_fields import Fields
from plants import green_spruce, leafy_tree
from terraces_shape import HOUSES, KNOLL, TEA, U, W, uw

T0 = time.time()
sown = lambda wide, *a: (lambda p_: p_[np.abs(p_).max(1) < wide / 2])(strew(NEAR if wide <= NEAR else FAR, *a))      # strew wants the whole table, the last metres stay empty
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('terraces')
# clumps of bamboo that stand at the way on purpose: metres along it, metres to its right
VIEW = [(132, 3.6), (128, 6.), (150, -4.2), (171, -4.6), (176, 3.8), (236, -4.), (318, 4.2), (404, -4.4), (408, -6.5)]
PLUMES = [(140, 2.9), (143, 3.4), (160, 3.0), (163, 3.6), (188, 2.9), (352, 3.1), (356, 3.4), (430, -3.1), (434, -3.3), (470, 3.)]
STUFF = stuffs.make(land)
say('stuffs', STUFF)

# ------------------------------------------------------------ the hillside before anybody dug into it
p, q = table(FAR), table(NEAR)
x, z = p[..., 0], p[..., 1]
far = shape.whole()
s = shape.hill(q) + shape.mountains(q)
k = rim(NEAR, 40.)
s = s * k + finer(far) * (1 - k)
say('land', far.max())
WAY = shape.way(s)
d, along, side = line_far(q, WAY)
hs = ndimage.gaussian_filter1d(at(s, WAY, NEAR), 7, mode='nearest')
flat = np.interp(along, np.arange(len(WAY)), hs)
base = s + (flat - s) * step(4.2, 1.3, d)                     # the way lies level across, cut into the slope
u, w = q @ U, q @ W
out_ = np.abs(q).max(-1)
rk, rt, rh = (np.linalg.norm(q - c, axis=-1) for c in (KNOLL, TEA, HOUSES))

# ------------------------------------------------------------ where wood, tea, houses and fields are
wood_edge = noise(q, 60, 31, 3) * 26
grove = np.interp(along, [0, 20, 88, 104, 140], [40, 34, 26, -14, -40]) - d + wood_edge * .5      # the bamboo one comes out of
up_there = (s - 122 + wood_edge * .55) * 1.2                  # the wood over the highest fields, where the water comes from
patches = (noise(q, 78, 32, 2) - .50) * 60                     # small woods left between the fields
patches = np.where(d < 14, -9, patches)
tea = 47 - rt + wood_edge * .18
yard = 21 - rh + wood_edge * .1
crown = 7.5 - rk
low = (5.2 - s) * 4
wild = np.maximum.reduce([grove, up_there, patches, tea, yard, crown, low])
inside = np.minimum.reduce([d - 2.5 - .5 * noise(q, 5, 33, 2), 247 - out_, -wild])
f = Fields(s, inside, close=d, tall_at=lambda h: 1 + .45 * step(48, 85, h))
true = f.heights(base)
say(len(f.h), 'levels', len(f.pieces), 'fields')

# ------------------------------------------------------------ banks and water
near = base + .10 * noise(q, 3.1, 44, 3) * step(1.2, 3., d) + .35 * noise(q, 11, 45, 2) * step(2., 6., d) * step(1., -3., inside)
near -= .07 * np.exp(-((d - .72) / .2) ** 2) - .06 * np.exp(-(d / .3) ** 2)
off_way = step(3.4, 5.4, d)
near += (ndimage.gaussian_filter(f.water, 1.6) + .22 - near) * step(-3.2, -.3, inside) * off_way * step(248, 244, out_)      # woods and yards meet the fields at the fields' own height
stony = step(.12, .30, noise(q, 90, 34, 2) + .5 * step(40, 15, rh) - .2 * step(0, 30, rk - 30))


def bank_colour(v, n, r):
    a = np.stack([v[:, 0], v[:, 2]], 1)
    k_ = noise(a, 7, 41, 3)
    grass = step(1.10, .55, r + .30 * k_) * (.72 + .5 * step(-.3, .3, noise(a, 19, 42, 2)))
    stone = at(stony, a, NEAR) * step(.45, .62, r) * 0.
    open_ = np.interp(r, [0, .2, .5, .8, 1.], [.8, .95, 1., .74, .42])
    over = np.clip(v[:, 1] - at(true, a, NEAR), 0, 24) / 24
    return np.stack([open_, np.clip(grass, 0, 1), stone, over], 1)


banks_ = []
for coarse in (False, True):                                  # squares of 64 m, fine near by, plain further off
    bv, bn, bc, bt = f.banks(bank_colour, lambda d: np.clip(.10 + .0020 * d, .12, .45), 0., 0.) if coarse else f.banks(bank_colour, lambda d: np.clip(.02 + .0017 * d, .02, .42))
    a = bv[:, [0, 2]]
    i_, o_ = at(inside, a, NEAR), at(off_way, a, NEAR)
    bv[:, 1] += (np.minimum(at(near, a, NEAR) - .3, bv[:, 1]) - bv[:, 1]) * (step(1.5, .3, i_) * (1 - o_) + step(.1, -.7, i_) * o_)      # their ends sink into the ground beside them
    banks_.append((bv, bn, bc, bt, ((bv[bt][:, :, [0, 2]].mean(1) / NEAR + .5) * 8).astype(int).clip(0, 7)))
for i in range(64):
    names_ = []
    mid = np.array([i % 8 - 3.5, 0, i // 8 - 3.5]) * NEAR / 8
    mid[1] = at(near, mid[None, [0, 2]], NEAR)[0]
    for w_, (bv, bn, bc, bt, c) in enumerate(banks_):
        mine = bt[(c[:, 0] + c[:, 1] * 8) == i]
        if len(mine):
            j, back = np.unique(mine, return_inverse=True)
            names_.append('bank_%d_%d' % (i, w_))
            land.shape(names_[-1], bv[j] - mid, bn[j], back.reshape(-1, 3), 'bank', bc[j], kind=True)
    if len(names_) == 2:
        land.crowd('bank_%d' % i, mid[None], [[names_[0]], [names_[1]]], [34, 9000], 1., 0., seed=110 + i, cell=64)
say('banks', *(len(b_[3]) for b_ in banks_))


def grows(mid, area, k, luck):
    r = f.g.random()
    if np.linalg.norm(mid - [-140., 8.]) < 27:                # where one steps out of the bamboo the fields stand empty and show the sky
        return 0
    n_ = noise(mid[None], 95, 43, 2)[0]
    if r < .66 - .25 * n_:
        return 0
    return 1 if r < .86 else 2 if r < .92 else 3


pv, pn, pc, pt, POOLS = f.pools(grows)
c = ((pv[pt][:, :, [0, 2]].mean(1) / NEAR + .5) * 6).astype(int).clip(0, 5)
for i in range(36):
    mine = pt[(c[:, 0] + c[:, 1] * 6) == i]
    if len(mine):
        j, back = np.unique(mine, return_inverse=True)
        land.shape('water_%d' % i, pv[j], pn[j], back.reshape(-1, 3), 'water', pc[j])
say('water', len(pt))

# ------------------------------------------------------------ the ground beside and under them
true = np.where(inside > .7, true, true + (near - base) * step(.7, .1, inside))
# under the fields the ground lies a hand below their steps, so that no hole shows beside the end of a bank; further in it is out of the way
close_ = step(44, 34, d)
wet = np.zeros((N, N), bool)                                  # where water covers the ground for sure
for k_, p_ in f.pieces:
    c_ = (np.asarray(p_.exterior.coords) / NEAR + .5) * (N - 1)
    wet[polygon(c_[:, 1], c_[:, 0], wet.shape)] = True
wet = ndimage.gaussian_filter(ndimage.binary_closing(np.pad(wet, 8), iterations=5)[8:-8, 8:-8].astype(float), 2.)       # the banks between two of them belong to it
wet = step(.80, .97, wet) * step(2.2, 2.9, inside)
under = near + close_ * (np.minimum(near, ndimage.minimum_filter(true, 3) - .22) - near) * np.clip(inside / 1.9, 0, 1) ** .8 - 3.6 * np.where(close_ > 0, wet, step(.15, 2.4, inside))
k = rim(NEAR, 10.)
far, under = join_tables(far, under * k + finer(far) * (1 - k))
true = np.where(out_ > 246, under, true)
slope = lambda h, c_: np.hypot(*np.gradient(h, c_))
sl = slope(far, CELL_FAR)
fields_far = step(-.20, -.06, noise(p, 300, 51, 3) - .4 * step(120, 230, far + 50 * noise(p, 200, 52, 2)) - .5 * step(.62, .8, sl)) * step(7, 12, far) * step(.045, .08, sl) * step(1900, 1500, np.hypot(x, z))
fields_far *= step(-.05, .06, np.abs(noise(p, 120, 53, 2)) - .035)
fields_far = np.maximum(fields_far, step(13, 7, far + 5 * noise(p, 90, 56, 3)) * step(1900, 1500, np.hypot(x, z)))      # and the flat valley floor is one wide water field beside the other
woods = np.clip(1 - fields_far - step(12, 5, far) * .8, 0, 1)
lies_far = np.dstack([woods, 0 * far, .5 + .5 * noise(p, 90, 54, 3), fields_far])
wild_ = step(-2, 2.5, np.maximum.reduce([grove, up_there, patches]))
lies_near = np.dstack([wild_ * step(.9, .1, inside) * (.75 + .4 * noise(q, 6, 55, 3)),
                       np.clip(step(2.0, 1.0, d) * (.86 + .5 * noise(q, 2.4, 56, 3)) + step(-2, 3, yard) * (.62 + .5 * noise(q, 5, 57, 3)) + .7 * step(1.6, .6, np.abs(inside)) * (.5 + noise(q, 4, 58, 2)) + step(-1, 2, tea) * (.74 + .5 * noise(q, 3, 60, 3)), 0, 1),
                       np.clip(.42 + .75 * noise(q, 14, 59, 3) + .4 * step(9, 5, s), 0, 1),
                       np.maximum(step(240, 252, out_), step(6.5, 5.2, s)) * at(fields_far, q, FAR)])
say('ground')

# ------------------------------------------------------------ what grows
g = np.random.default_rng(7)
up = lambda a, by=0.: np.column_stack([a[:, 0], at(true, a, NEAR) + by, a[:, 1]])
grow = things.Growth(land)
b2 = [grow.sheet.box(2, 0), grow.sheet.box(3, 0)]
for i, (n_, tall, wide) in enumerate(((9, 11.5, 1.15), (6, 9.0, .85))):
    grow.tree('bamboo%d' % i, (things.bamboo, 31 + i, n_, tall, wide, b2, (.55, -.25), 5, 18, 7), paint='pole', plain=(things.bamboo, 31 + i, n_, tall, wide, b2, (.55, -.25), 3, 7, 3), turn=0.)
b1 = [grow.sheet.box(0, 0), grow.sheet.box(1, 0)]
grow.tree('broad0', (leafy_tree, 301, 12.5, 12., b1, .40, 16, 13, 2.1, .28), .38, 1.6)
grow.tree('broad1', (leafy_tree, 302, 8.5, 9.5, b1[::-1], .30, 13, 12, 1.8, .34, .5), .38, 1.6)
bb = [grow.sheet.box(3, 2)]
grow.tree('fir', (green_spruce, 303, 15., .16, bb, 16, 6), .42, 1.45)
grow.picture()
KINDS, SIZES = grow.names, np.array(grow.sizes + [26., 28., 24.])
say('trees', SIZES.round(1))

deep = lambda m: step(.5, 4, m)
places, kind = [], []


def plant(a, k, least=None):
    """k: which kinds, or for each its own"""
    if least is not None and places:
        have = np.concatenate(places)
        a = a[np.linalg.norm(a[:, None] - have[None], axis=-1).min(1) > least]
    places.append(a)
    kind.append(np.full(len(a), k) if np.isscalar(k) else g.choice(k, len(a)))


along_way = lambda i, off: WAY[i] + off * np.array([-(WAY[min(i + 3, len(WAY) - 1)] - WAY[i - 3])[1], (WAY[min(i + 3, len(WAY) - 1)] - WAY[i - 3])[0]]) / np.linalg.norm(WAY[min(i + 3, len(WAY) - 1)] - WAY[i - 3])
plant(np.array([KNOLL + [0, 0]]), 3)                           # the one tree on the round hill
plant(np.array([along_way(i, o) for i, o in VIEW] + [np.array([-153.2, 16.6])]), 0)
clear = step(2.7, 3.3, d)
plant(sown(NEAR - 14, 2.75 + 1.5 * step(8, 24, d), deep(grove) * clear, 11, 2.4), [0, 0, 1], 2.2)
wood_ = np.maximum(patches, up_there)
plant(sown(NEAR - 14, 5.2 + 2.6 * step(30, 90, d), deep(wood_) * step(4, 8, d) * (grove < -3), 12, 2.0), [2, 2, 3, 3, 3], 4.)
rim_ = np.clip(step(-7, -1, wood_) * step(1, -1, wood_) * .4 + .5 * step(0, 3, yard + 7) * step(1, -2, yard) + .16 * step(3.4, 4.5, d) * step(8, 5, d) * (s < 92) + .10 * (np.abs(f.across) < 1) * (inside > 3), 0, 1)
plant(sown(NEAR - 14, 6.5, rim_ * step(3.4, 4.5, d) * (rk > 60) * (rt > 50), 13, 1.), [0, 1, 1], 5.)
places, kind = np.concatenate(places), np.concatenate(kind)
ok = np.linalg.norm(places - HOUSES, axis=1) > 12
places, kind = places[ok], kind[ok]
size = g.uniform(.80, 1.14, len(places))
size[0] = 1.25
stay = (kind > 1) | (at(d, places, NEAR) < 10) | (np.random.default_rng(8).random(len(places)) < .55)      # deep in the grove one sees no gap, but every pole costs
places, kind, size = places[stay], kind[stay], size[stay]
feet = up(places, -.1)
gapf = 8.0 + np.clip((np.hypot(x, z) - 260) / 42, 0, 16)
fp = sown(FAR - 60, gapf, np.where((np.abs(p).max(-1) > NEAR / 2) & (np.hypot(x, z) < 1100), woods * step(1100, 800, np.hypot(x, z)) * step(5, 10, far), 0), 13, 1.5)
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .5, fp[:, 1]])
fk = np.where(g.random(len(fp)) < step(330, 520, np.hypot(fp[:, 0], fp[:, 1])), g.integers(5, 8, len(fp)), g.choice([0, 2, 2, 3, 4], len(fp)))
fs = g.uniform(.82, 1.2, len(fp))
say(len(places), 'trees near', len(fp), 'far')
for i, name in enumerate(KINDS):
    j = kind == i
    pole = name.startswith('bamboo')
    land.crowd(name, feet[j], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], [8, 26] if pole else [18, 95], size[j], yaw=g.normal(0, .16, j.sum()) if pole else None, seed=i, cell=12 if pole else 32)
for i, name in enumerate(KINDS):                                # far away only their pictures. They change place at the same step as the shapes: same squares, same reach
    j = kind == i
    if j.any():
        land.crowd('far_' + name, feet[j], [[], ['sprite']], [26 if i < 2 else 95, 9000], (size * SIZES[kind])[j], 0., sprite=np.tile([i % 4, i // 4], (j.sum(), 1)), paint='far_bamboo' if i < 2 else 'far_trees', cell=12 if i < 2 else 32)
allp, alls, allk = ff, fs * SIZES[fk], fk
cells_ = np.stack([allk % 4, allk // 4], 1)
pole = allk < 2
land.crowd('far_trees', allp[~pole], [['sprite']], [9000], alls[~pole], 0., sprite=cells_[~pole], paint='far_trees', cell=256)
land.crowd('far_bamboo_out', allp[pole], [['sprite']], [9000], alls[pole], 0., sprite=cells_[pole], paint='far_bamboo', cell=256)

# ------------------------------------------------------------ rice in its water
grow.patch('young', grow.sheet.box(0, 1), (.42, .34), (3, 3), .13, .34, 5)
grow.patch('thick', grow.sheet.box(1, 1), (.42, .42), (2, 2), .21, .74, 6, .02, True)
edge = f.edge()
ricy = []
for name, what, (gx, gz), far_ in (('young', 1, (1.26, 1.02), 42.), ('thick', 3, (.84, .84), 34.)):
    P, Y = [], []
    for o in POOLS:
        near_ = at(d, o['mid'][None], NEAR)[0]
        if o['what'] != what or near_ > far_ + 30:
            continue
        r = o['row'] * np.pi
        e1, e2 = np.array([np.cos(r), np.sin(r)]), np.array([-np.sin(r), np.cos(r)])
        c_ = np.asarray(o['p'].exterior.coords)
        a_, b_ = c_ @ e1, c_ @ e2
        i, j = np.meshgrid(np.arange(np.floor(a_.min() / gx), np.ceil(a_.max() / gx) + 1), np.arange(np.floor(b_.min() / gz), np.ceil(b_.max() / gz) + 1))
        m = np.outer(((i + .5) * gx).ravel(), e1) + np.outer(((j + .5) * gz).ravel(), e2)
        import shapely
        m = m[shapely.contains_xy(o['p'], m[:, 0], m[:, 1])]
        m = m[(at(edge, m, NEAR) > (.35 if what == 1 else .1)) & (at(d, m, NEAR) < far_)]
        P.append(np.column_stack([m[:, 0], np.full(len(m), o['y']), m[:, 1]]))
        Y.append(np.full(len(m), -r))
    P, Y = np.concatenate(P), np.concatenate(Y)
    ricy.append(P[:, [0, 2]])
    land.crowd(name, P, [[name]], [far_ - 4], g.uniform(.92, 1.08, len(P)), yaw=Y, seed=40 + what, cell=8)
    say(len(P), name)

# ------------------------------------------------------------ tea
round_ = rt + 9 * noise(q, 70, 61, 2) + 2 * noise(q, 26, 62, 2)
tea_ = [things.tea_rows(true, np.minimum(tea - 1., d - 3.4), round_, d, coarse=c_) for c_ in (False, True)]
hedges = tea_[0][5]
for i in range(16):                                           # squares of 30 m, each fine near by and plain further off
    mid = TEA - 60 + 30 * (np.array([i % 4, i // 4]) + .5)
    mid = np.array([mid[0], at(true, mid[None], NEAR)[0] + .5, mid[1]])
    names_ = []
    for w_, (tv, tn, tc, tt, tb, _) in enumerate(tea_):
        c = ((tv[tt][:, :, [0, 2]].mean(1) - TEA + 60) / 30).astype(int).clip(0, 3)
        mine = tt[(c[:, 0] + c[:, 1] * 4) == i]
        if len(mine):
            j, back = np.unique(mine, return_inverse=True)
            names_.append('tea_%d_%d' % (i, w_))
            land.shape(names_[-1], tv[j] - mid, tn[j], back.reshape(-1, 3), 'tea', tc[j], tb[j], kind=True)
    if len(names_) == 2:
        land.crowd('tea_%d' % i, mid[None], [[names_[0]], [names_[1]]], [58, 9000], 1., 0., seed=90 + i, cell=30)
hp = np.concatenate(hedges)
grow.tuft('sprig', [grow.sheet.box(2, 2)], .21, .20, 2, .5, 'sprigs')     # young shoots that break the smooth back of the hedges
long_ = lambda p_: np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p_, axis=0), axis=1))])
near_ = np.concatenate([np.stack([np.interp(np.arange(.95, long_(p_)[-1] - .95, .075), long_(p_), p_[:, i]) for i in (0, 1)], 1) for p_ in hedges])
near_ = near_[at(d, near_, NEAR) < 75]
off_ = g.uniform(-1, 1, len(near_))
turn_ = g.random(len(near_)) * 2 * np.pi
ways = near_ + .56 * off_[:, None] * np.stack([np.cos(turn_), np.sin(turn_)], 1)
hx = np.linalg.norm(ways[:, None] - near_[None, ::4], axis=-1).min(1) if len(near_) < 4000 else cKDTree(near_).query(ways)[0]
lift = at(true, ways, NEAR) + .72 - .50 * np.clip(hx / .6, 0, 1) ** 2 + .01
land.crowd('sprig', np.column_stack([ways[:, 0], lift, ways[:, 1]]), [['sprig']], [22], g.uniform(.55, 1.15, len(ways)), seed=48, cell=8)
say(len(ways), 'sprigs')
say('tea', *(len(t_[3]) for t_ in tea_))

# ------------------------------------------------------------ grass, ferns, silver grass, stones
for i, (box, wide, tall) in enumerate((((2, 1), .46, .44), ((3, 1), .42, .74))):
    grow.tuft('grass%d' % i, [grow.sheet.box(*box)], wide, tall)
grow.tuft('fern', [grow.sheet.box(0, 2)], .62, .62, 3)
grow.tuft('silver', [grow.sheet.box(1, 2), grow.sheet.box(1, 3), grow.sheet.box(1, 3)], 1.15, 2.2, 3, paint='plume')      # feathers on one side only: on three they lay across each other
grow.tuft('reed', [grow.sheet.box(0, 3)], .55, 1.7, 2)
on_bank = (inside > .5) * (true > f.water + .12) * (step(1.1, .5, f.out) + step(.5, .1, f.across) * .7)
side_ = step(1.55, 2.4, d) * (inside < .4)
gg = sown(NEAR - 20, .60, np.clip(on_bank * .55 * step(17, 5, d) + .5 * step(0, 1, crown) + side_ * step(26, 8, d) * (.45 + .5 * step(-.2, .3, noise(q, 7, 63, 3))) * (1 - .75 * wild_), 0, 1), 21, .9)
gk = g.random(len(gg)) < .30 + .3 * noise(gg, 20, 64, 2)
yb = at(true, gg, NEAR) - .02
gp = np.column_stack([gg[:, 0], yb, gg[:, 1]])
fe = sown(NEAR - 20, 1.25, np.clip(wild_ * step(1.9, 2.8, d) * step(26, 8, d) * .62 + .10 * side_ * step(20, 6, d), 0, 1), 22, .8)
sv = sown(NEAR - 20, 1.7, np.clip(side_ * step(2.2, 2.9, d) * step(5.5, 4., d) * step(.05, .30, noise(q, 32, 65, 2)) * (1 - wild_) + .5 * step(-3, 0, crown) * step(1.5, 0, crown) + .45 * (np.abs(inside + .3) < .8) * step(.1, .3, noise(q, 40, 66, 2)), 0, 1) * step(130, 90, d), 23, .8)
sv = np.concatenate([np.array([along_way(i, o) for i, o in PLUMES]), sv])
gs = np.empty(len(gg))
gs[~gk], gs[gk] = g.uniform(.6, 1.25, (~gk).sum()), g.uniform(.55, 1.1, gk.sum())
fs_, vs_ = g.uniform(.6, 1.35, len(fe)), g.uniform(.65, 1.2, len(sv))


def roomy(p_, r_, others, first=0):
    """which of these stand clear of the others (places, how wide) and of those before them in the list, so that no blade goes through another"""
    ok = np.ones(len(p_), bool)
    for o_, ro in others:
        o_, ro = np.asarray(o_), np.broadcast_to(ro, len(o_))
        far_, near__ = cKDTree(o_).query(p_, k=min(8, len(o_)))
        ok &= (far_ > r_[:, None] + ro[near__]).all(1)
    ok[:first] = True
    mates = cKDTree(p_).query_ball_point(p_, 2 * r_.max())
    for i_ in np.nonzero(ok)[0]:
        for j_ in mates[i_]:
            if j_ < i_ and ok[j_] and np.hypot(*(p_[i_] - p_[j_])) < r_[i_] + r_[j_] and i_ >= first:
                ok[i_] = False
                break
    return ok


rice_ = [(ricy[0], .52), (ricy[1], .40)]
k = roomy(sv, vs_ * .95, rice_, len(PLUMES))
sv, vs_ = sv[k], vs_[k]
k = roomy(fe, fs_ * .5, rice_ + [(sv, vs_ * .95)])
fe, fs_ = fe[k], fs_[k]
k = roomy(gg, gs * .30, rice_ + [(sv, vs_ * .95), (fe, fs_ * .5)])
gg, gs, gk, gp = gg[k], gs[k], gk[k], gp[k]
land.crowd('grass0', gp[~gk], [['grass0']], [26], gs[~gk], seed=51, cell=10)
land.crowd('grass1', gp[gk], [['grass1']], [30], gs[gk], seed=52, cell=10)
land.crowd('fern', up(fe), [['fern']], [40], fs_, seed=53, cell=12)
land.crowd('silver', up(sv), [['silver']], [120], vs_, yaw=-.70 + np.random.default_rng(54).uniform(-.45, .45, len(sv)), seed=54, cell=24)      # all bow with the wind
things.stones(land)
st = sown(NEAR - 20, 2.4, np.clip(.16 * step(2.1, 2.6, d) * step(5, 3, d) + .10 * wild_ * step(3, 5, d) * step(60, 30, d) + .3 * step(3, 0, np.abs(yard)), 0, 1), 24, .8)
sk = g.choice(3, len(st))
for i in range(3):
    j = sk == i
    land.crowd('stone%d' % i, up(st[j], -.06), [['stone%d_0' % i], ['stone%d_1' % i]], [18, 130], g.uniform(.16, .46, j.sum()) * (1 + .8 * g.random(j.sum()) ** 4), seed=25 + i, cell=32)
say(len(gg), 'tufts', len(fe), 'ferns', len(sv), 'silver', len(st), 'stones')

# ------------------------------------------------------------ water from field to field
things.spouts(land)
things.smoke(land)
S = []
for o in POOLS:
    c_ = np.asarray(o['p'].exterior.coords)[:-1]
    if at(d, o['mid'][None], NEAR)[0] > 46 or o['k'] == 0:
        continue
    c_ = c_[(at(d, c_, NEAR) > 2.8) & (at(inside, c_, NEAR) > 2.5) & (np.abs(at(s, c_, NEAR) - f.h[o['k']]) < .22) & (at(f.across, c_, NEAR) > 1.2)]
    if len(c_) and g.random() < .62:
        c_ = c_[g.integers(len(c_))]
        v_ = unit(np.array([at(f.down[..., 0], c_[None], NEAR)[0], at(f.down[..., 1], c_[None], NEAR)[0]]))
        fall = f.h[o['k']] - f.h[o['k'] - 1]
        end = c_ + v_ * (.42 + .82)
        if at(true, end[None], NEAR)[0] < f.h[o['k'] - 1] + .25:                # it must not hit the bank
            S.append([*(c_ + v_ * .42), o['y'], fall, np.arctan2(v_[0], v_[1])])
S = np.array(S)
land.crowd('spout', np.column_stack([S[:, 0], S[:, 2] + .06, S[:, 1]]), [['spout']], [45], 1., yaw=S[:, 4], seed=61, cell=24)
land.crowd('spill', np.column_stack([S[:, 0], S[:, 2] - S[:, 3], S[:, 1]]), [['spill']], [60], 1., yaw=S[:, 4], seed=62, cell=24, squash=S[:, 3] + .06)
say(len(S), 'spouts')

# ------------------------------------------------------------ houses
HOME = []
for j, (a, b, turn, big) in enumerate(((0, 0, 1.25, 1.), (-9.5, -3.5, 1.8, .9), (8.8, 3.6, .8, .94), (-2.5, 9.5, .25, .86), (-12, 7.5, 1.5, .8))):
    HOME.append((HOUSES + a * W + b * U, np.arctan2(U[0], U[1]) + turn, big))
for i in range(2):
    fine, plain = things.house(land, 'house%d' % i, 400 + i, *((2.5, 2.0, 2.35, 3.0), (2.1, 1.85, 2.1, 2.6))[i])
    j = [n_ for n_ in range(len(HOME)) if n_ % 2 == i]
    at_ = np.array([HOME[n_][0] for n_ in j])
    land.crowd('house%d' % i, np.column_stack([at_[:, 0], at(true, at_, NEAR), at_[:, 1]]), [fine, plain], [30, 9000], np.array([HOME[n_][2] for n_ in j]), yaw=np.array([HOME[n_][1] for n_ in j]), seed=71 + i, cell=64)
land.crowd('smoke', np.array([[*(HOME[j][0] + .4 * W), 0] for j in (0, 3)])[:, [0, 2, 1]] + np.array([[0, float(at(true, np.array(HOME[j][0])[None], NEAR)[0]) + 5.2 * HOME[j][2], 0] for j in (0, 3)]), [['smoke']], [400], 1., 0., seed=77, cell=64)
say('houses')

# ------------------------------------------------------------ and write it all
top_near, top_far = true.copy(), far.copy()
ts = size * SIZES[kind]
stamp(top_near, true, NEAR, places, ts * .92, ts * np.where(kind < 2, .55, np.where(kind == 4, .33, .84)))
stamp(top_near, true, NEAR, np.array([h_[0] for h_ in HOME]), np.array([5.2 * h_[2] for h_ in HOME]), np.array([7.2 * h_[2] for h_ in HOME]))
stamp(top_near, true, NEAR, hp, np.full(len(hp), .75), np.full(len(hp), 1.3))
stamp(top_far, far, FAR, fp, fs * SIZES[fk] * .75, np.where(fk > 4, 22., 8.))
dist = np.maximum(np.hypot(x, z) - 90, 60)
land.ground(far, under, .0075 * dist * np.where((np.abs(p) < 250).all(-1), 40, 1), np.clip(.03 + .011 * np.maximum(d - 3, 0), .03, .8) * np.where((inside > 3.) & ((wet > .5) | (close_ == 0)), 40, np.where(inside > .3, 2., 1)))
say('triangles', land.tris['near'], land.tris['far'])
land.pictures(far, np.where((inside > 0) & (inside < 2.2) & (close_ > 0), np.minimum(true, under), true), lies_far, lies_near, top_far, top_near, dark_near=1 + 1.1 * step(-2, 6, grove))      # bamboo lets a lot of light through
for b in land.busy:
    b.result()                                               # the pictures are written beside the work
seen = np.array(Image.open(land.file('near_faces.png')))      # a narrow notch beside the way must not look like a hole
lean_ = np.hypot(seen[..., 0] / 127.5 - 1, seen[..., 1] / 127.5 - 1)
low = 105. + 95 * step(.35, .7, lean_) - seen[..., 2]
seen[..., 2] = np.where(low > 0, seen[..., 2] + low * .8 * step(8, 4, d), seen[..., 2]).astype(np.uint8)
land.picture('near_faces.png', seen)
say('shade')

above = np.where((lies_near[..., :1] > .5), [.10, .12, .055], [.17, .19, .085]) * (.8 + .4 * noise(q, 4, 71, 3))[..., None]
above = np.where((step(2.0, 1.4, d) > .5)[..., None], [.26, .19, .13], above)
above = np.where(((inside > .5) & (f.up < .45))[..., None], [.20, .17, .10], above)
tall_ = top_near - true
above = np.where((tall_ > 2)[..., None], [.10, .125, .055], above)
above = np.where(((tall_ > 2) & (grove > -2))[..., None], [.17, .19, .085], above)
above = np.where(((tall_ > .3) & (tea > -1))[..., None], [.12, .155, .06], above)
above = np.where(((tall_ > 1) & (yard > -2))[..., None], [.20, .17, .12], above)
land.picture('from_above.png', (np.clip(above, 0, 1) * 255).astype(np.uint8))
land.picture('edges.png', (np.clip(np.where(inside > 0, f.edge(), 0) / 6, 0, 1) * 255 + .5).astype(np.uint8))
np.maximum(top_near, true).astype(np.float32).tofile(land.file('tops.bin'))
shape.all_round(land, far)
far[::2, ::2].astype(np.float32).tofile(land.file('far.bin'))
clouds.puffs(land.file('puffs.png'), low=1500, high=2350, cover=.56, long=2500, flat=.55, seed=46, dense=.006)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.93, .075, 5, .35), (.80, .06, 6, .4), (.62, .05, 7, .35)], 27, 9.)
land.png_import('horizon.png')
g = np.random.default_rng(9)
veils = []
for i in range(46):                                           # clouds that hang on the mountains
    a, r = g.random() * 2 * np.pi, g.uniform(420, 1250)
    c = np.array([[np.cos(a) * r, np.sin(a) * r]])
    y = float(at(far, c, FAR)[0])
    if y < 60:
        continue
    hh = g.uniform(26, 58) * (.7 + r / 1400)
    veils.append([c[0, 0], y + hh * g.uniform(.15, .5), c[0, 1], hh * g.uniform(3.2, 6.), hh, g.random(), g.uniform(.55, 1.), 0])
land.told['veils'] = np.round(np.array(veils, float), 3).tolist()
floor = np.where(inside > .7, np.maximum(true, f.water), true)
a_, b_ = HOME[0][0], HOME[0][1]
yard_ = a_ + 4.4 * np.array([np.sin(b_), np.cos(b_)])
land.told['spots'] = dict(window=[float(yard_[0]), float(at(true, yard_[None], NEAR)[0]) + 1.5, float(yard_[1])])
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(true, WAY, NEAR), WAY[:, 1]]), 2).tolist()
for n in [*land.low]:                                         # Land.apart shall look at grass and rice alone: 40,000 shoots in a hedge and whole tea gardens take it minutes
    if n.startswith(('sprig', 'smoke', 'spill', 'tea_', 'house', 'bank')):
        land.low.pop(n)
land.save(floor)
say('done')

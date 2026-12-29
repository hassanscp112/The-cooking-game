"""The green flower hills: soft round hills, one behind the other, whole hillsides red, yellow, white and blue with wild flowers, wind that runs over them in waves,
an old blossom tree on the highest one, a spring between them. Real place it was looked at from: spring in the hills of Iraqi Kurdistan.
Where hills and flowers lie: bloom_hills.py. Plants, trees and stones: bloom_things.py. Parts that take long are kept in /tmp/lands_bloom and only made again when what makes them has changed."""
import concurrent.futures as cf
import hashlib
import inspect
import os
import pickle
import time

import numpy as np
from PIL import Image
from scipy import ndimage

import bloom_hills as B
import bloom_sky as sky
import bloom_things as T
import clouds
import landkit as kit
import plants
import tiles
from landbuild import Land, clump, sprite
from landkit import FAR, N, NEAR, at, finer, join_tables, line_far, noise, rim, stamp, step, strew, table, thin_more, unit

SCANS = ['/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
KEPT = '/tmp/lands_bloom'
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)


def kept(name, f, *a, needs=(T,)):
    """makes it once, and again when the code it comes from or its numbers have changed"""
    os.makedirs(KEPT, exist_ok=True)
    note = hashlib.md5(repr((name, a, [m if isinstance(m, str) else open(m.__file__).read() for m in needs])).encode()).hexdigest()
    path = '%s/%s_%s' % (KEPT, name, note[:12])
    if not os.path.exists(path):
        out = f(*a)
        with open(path + '.new', 'wb') as o:
            pickle.dump(out, o)
        os.replace(path + '.new', path)
        return out
    return pickle.load(open(path, 'rb'))


# its own pile of tiles, in this order: the numbers in game/lands/looks/bloom.gd. After them comes 'turf', which is drawn
TILES = {
    'lawn': ('Ground037', .66, .76, (.90, 1.0, .66), None, .85),
    'way': ('grass_path_2', .55, 1.02, (1.08, .98, .82), None, .7),
    'soil': ('farm_soil', .72, .92, (1.06, .98, .84), None, .5),
    'pale': ('worn_rock_natural_01', .50, .98, (1.02, 1.0, .92), None, .5),
    'mossy': ('mossy_rock', .60, .92, (1.0, 1.02, .82), None, .4),
    'pebbles': ('gray_rocks', .45, .86, (1.05, 1.0, .90), None, .3),
    'bark': ('bark_dark-rough', .50, .92, (1.02, .98, .92), None, 0.),
}
LAWN, WAY, SOIL, PALE, MOSSY, PEBBLES, BARK, TURF = range(8)


def turf(seed=6, size=256):
    """spring grass from above: young blades that lie over each other, fresh, blue and yellow green, with the dark between them"""
    g = np.random.default_rng(seed)
    out = np.ones((size, size, 3)) * np.array((.13, .185, .075))
    tones = np.array([(.33, .455, .165), (.40, .50, .20), (.29, .42, .19), (.46, .53, .235), (.35, .43, .24)])
    k_ = np.arange(-14, 15)
    for i in range(3800):
        c, a, k = g.random(2) * size, g.normal(.6, .9), i / 3800
        long, w = g.uniform(4, 11), g.uniform(.7, 1.4)
        y, x = int(c[1]) + k_, int(c[0]) + k_
        dx, dy = np.meshgrid(x - c[0], y - c[1])
        at_ = np.ix_(y % size, x % size)
        u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        v = v + .016 * u * u
        m = (np.abs(u) < long) & (np.abs(v) < w * (1 - np.abs(u) / long * .7))
        out[at_] = np.where(m[..., None], tones[g.choice(5, p=(.32, .26, .2, .12, .10))] * (.62 + .44 * k) * g.uniform(.90, 1.10), out[at_])
    return np.clip(out, 0, 1)


def make_tiles():
    out = KEPT + '/tiles.png'
    tiles.pile(SCANS, TILES, out, {'turf': turf()}, KEPT + '/tiles.jpg')
    return [open(f, 'rb').read() for f in (out, out + '.import', out.replace('.png', '.json'))]


def plant_sheet():
    return kept('plant_sheet', T.plant_sheet, needs=(''.join(inspect.getsource(o) for o in (T.plant_sheet, T.blossom, T.fennel_ball, T.feathers, T.bells, T.blades)),))


def jobs():
    """every shape that does not know where it will stand"""
    sheet, pic = plant_sheet()
    b = lambda *c: [sheet.box(i, j) for i, j in c]
    pink, oak, thorn, white = b((0, 0), (1, 0)), b((2, 0), (3, 0)), b((3, 1)), b((3, 1), (0, 2), (0, 2))
    leafy = plants.leafy_tree
    return pic, {
        'pear': (T.old_blossom, pink),
        'plum': (leafy, 411, 5.4, 5.2, pink, .17, 13, 12, 1.25, .26, .72),
        'plum2': (leafy, 412, 4.2, 4.8, pink, .15, 11, 12, 1.15, .24, .66),
        'oak': (leafy, 413, 9.2, 10.4, oak, .36, 18, 14, 1.9, .26, .66),
        'oak2': (leafy, 414, 7.0, 7.6, oak, .28, 14, 13, 1.7, .24, .70),
        'thorn': (T.bush, thorn, 421, 1.7, 2.5),
        'white': (T.bush, white, 422, 2.3, 2.9),
        'fennel0': (T.fennel, b((0, 1), (1, 1), (2, 2)), 431, 2.6), 'fennel1': (T.fennel, b((0, 1), (1, 1), (2, 2)), 432, 3.1), 'fennel2': (T.fennel, b((0, 1), (1, 1), (2, 2)), 433, 2.1),
        'stone0': (T.boulder, 441), 'stone1': (T.boulder, 442, .5), 'stone2': (T.boulder, 443, .74),
    }


def make(name):
    f, *a = jobs()[1][name]
    out = lambda *a: (lambda o: {k: v for k, v in o.items() if k != 'f'} if isinstance(o, dict) else o)(f(*a))
    return name, kept(name, out, *a, needs=(''.join(inspect.getsource(o) for o in (f, T.crown, T.wood_of)), plants))


def main():
    os.makedirs(KEPT, exist_ok=True)
    land = Land('bloom')
    for f, d in zip(('tiles.png', 'tiles.png.import', 'tiles.json'), kept('tiles', lambda *_: make_tiles(), sorted(TILES.items()), [inspect.getsource(turf)], needs=(tiles,))):
        open(land.file(f), 'wb').write(d)
    pic, them = jobs()
    with cf.ProcessPoolExecutor(4) as pool:
        made = dict(pool.map(make, list(them)))
    say('shapes made')

    # ------------------------------------------------------------ hills and way
    p, q = table(FAR), table(NEAR)
    x, z = p[..., 0], p[..., 1]
    d_far, s_far, _ = line_far(p, B.WAY)
    h = kept('hills', lambda *_: B.worn(B.hills(p, d_far)), needs=(B, kit))
    y_way = B.level_of_way(h)
    k = step(32, 4, d_far)
    h = h * (1 - k) + np.interp(s_far, np.arange(len(B.WAY)), y_way) * k
    low = finer(h).min() - 1.
    h, y_way = h - low, y_way - low                            # the lowest hollow lies at about 1 m, so that the morning's mist finds it
    far = h
    d, s, _ = line_far(q, B.WAY)
    near = finer(h)
    near += .22 * noise(q, 17, 41, 3) * step(5, 20, d) + .045 * noise(q, 2.4, 43, 3) * step(1.8, 3.5, d)
    yl = np.interp(s, np.arange(len(B.WAY)), y_way)
    k = step(9, 2.2, d)
    near = near * (1 - k) + yl * k
    near += -.12 * step(2.0, 1.2, d) - .07 * np.exp(-((d - .74) / .20) ** 2) + .035 * np.exp(-(d / .3) ** 2) + .018 * noise(q, 1.1, 45, 2) * step(3, 1, d)
    # the spring: a round pool on the lowest ground, its water stands level with the lowest side of its rim, and beside it, a little higher, level ground to camp on
    a = np.arctan2(q[..., 1] - B.SPRING[1], q[..., 0] - B.SPRING[0])
    r_pool = np.hypot(q[..., 0] - B.SPRING[0], (q[..., 1] - B.SPRING[1]) * 1.25) / (1 + .10 * np.sin(2 * a + 1) + .07 * np.sin(3 * a) + .05 * np.sin(5 * a + 2))
    ring = near[(r_pool > 6.) & (r_pool < 7.)]
    level = float(np.percentile(ring, 25)) - .10
    r_camp = np.hypot(q[..., 0] - B.CAMP[0], q[..., 1] - B.CAMP[1])
    k = step(22., 7., r_camp) * step(1.8, 7., d)
    near = near * (1 - k) + (level + 1.0 + .10 * noise(q, 9, 46, 2)) * k
    k = step(17., 6.4, r_pool)
    near = near * (1 - k) + np.maximum(near * .25 + (level + .26) * .75, level + .12) * k
    k = step(6.0, 3.2, r_pool)
    near = near * (1 - k) + (level - .85 + .10 * noise(q, 2.2, 47, 2)) * k
    # a trodden path from the way up to the old tree
    foot = B.climb(near)
    d_foot, s_foot, _ = line_far(q, foot)
    near -= .07 * step(.75, .3, d_foot) * step(1.8, 3., d)
    k = rim(NEAR, 30.)
    near = near * k + finer(h) * (1 - k)
    far, near = join_tables(far, near)
    top = B.TREE
    say('ground', round(near.min(), 1), round(near.max(), 1), 'pool', round(level, 2), 'tree', np.round(top, 1), at(near, top[None], NEAR))
    feet = lambda c, low_=0.: np.column_stack([c[:, 0], at(near, c, NEAR) - low_, c[:, 1]])

    # ------------------------------------------------------------ what grows where
    def faces(h_, wide):
        gz, gx = np.gradient(h_, wide / (N - 1))
        return 1 / np.sqrt(1 + gx * gx + gz * gz), gx, gz
    up_far, _, _ = faces(far, FAR)
    up_near, _, _ = faces(ndimage.gaussian_filter(near, 3), NEAR)
    fold = step(.4, 3.2, ndimage.gaussian_filter(far, 9) - ndimage.gaussian_filter(far, 1.5))        # 1 down in a fold, where water keeps and trees grow
    fold_near = finer(fold)
    f_far = B.drifts(p, far + low, up_far, d_far)
    f_near = B.drifts(q, finer(far) + low, up_near, d)
    clear = np.clip(1 - B.spot(q, B.CAMP, 11., 6.) * .85, 0, 1) * step(1.5, 3.2, d) * step(.4, 1.0, d_foot) * step(6.2, 7.6, r_pool)
    f_near = f_near * clear[..., None]
    land.picture('bloom_near.png', (f_near * 255 + .5).astype(np.uint8))
    land.picture('bloom_far.png', (f_far * 255 + .5).astype(np.uint8))
    grass_mid = np.exp(-(d / .34) ** 2) * (noise(q, 5, 58, 2) > -.3)
    way = np.clip(step(1.75, 1.0, d) * (.84 + .4 * noise(q, 1.7, 57, 3)) - .62 * grass_mid + .20 * step(3.4, 1.4, d) * noise(q, 2.5, 59, 2), 0, 1)
    way = np.maximum(way, step(.62, .22, d_foot) * (.60 + .5 * noise(q, 1.9, 60, 3)))
    shore = step(6.6, 5.4, r_pool)
    stones = np.maximum(shore * (.80 + .3 * noise(q, 1.5, 61, 2)), .34 * step(8.2, 7., r_pool) * (noise(q, 3., 62, 2) > -.15))
    shorn = np.maximum.reduce([step(3.2, 1.7, d + .9 * noise(q, 6, 69, 2)), B.spot(q, B.CAMP, 13., 5.) * (.72 + .5 * noise(q, 4, 70, 2)), step(1.9, .7, d_foot), .8 * B.spot(q, top, 9., 4.)])
    lies_near = np.dstack([way, np.clip(stones, 0, 1), np.clip(shorn, 0, 1), np.zeros_like(d)])
    lies_far = np.dstack([step(3.4, 1.4, d_far) * .9, np.zeros_like(d_far), step(7, 3, d_far), np.zeros_like(d_far)])
    say('flowers', np.round(f_near.mean((0, 1)), 3), np.round(f_far.mean((0, 1)), 3))

    # ------------------------------------------------------------ trees
    pics, sizes = [], {}

    def tree(name, few_part, bigger, off=.13):
        one = made[name]
        v, n, c, t, uv = one['v'], one['n'], one['c'], one['t'], one['uv']
        lv, ln, luv, lc, lt = one['leaves']
        leaf = 'blossom' if name in ('pear', 'plum', 'plum2') else 'leaves'
        t0, v0, n0, c0, u0 = kit.thin.used(kit.thin.thinner(v, uv, c, t, .035 if name == 'pear' else .03, crumbs=True), v, n, c, uv)
        land.shape(name + '_0', v0, n0, t0, 'bark', c0, u0, kind=True)
        land.shape(name + '_l0', lv, ln, lt, leaf, lc, luv, kind=True)
        t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, uv, c, t, off, crumbs=True), v, n, c, uv)
        land.shape(name + '_1', v1, n1, t1, 'bark', c1, u1, kind=True)
        fv, fn, fu, fc, ft = plants.fewer_cards(one['leaves'], few_part, bigger)
        land.shape(name + '_l1', fv, fn, ft, leaf, fc, fu, kind=True)
        big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
        sizes[name] = big
        pics.append(kept('sprite_' + name, lambda *_: sprite([(v / big, n, t, np.full(len(v), .02)), (lv / big, ln, lt, lc[:, 0] * .9 + .1, luv)], .5, 128, pic), big, hashlib.md5(v.tobytes() + lv.tobytes()).hexdigest(), needs=()))
    names = ['pear', 'plum', 'plum2', 'oak', 'oak2', 'thorn', 'white']
    for nme in names[:5]:
        tree(nme, .42, 1.5, .2 if nme == 'pear' else .1)
    for nme in names[5:]:                                      # bushes: leaves only
        one = made[nme]
        lv, ln, luv, lc, lt = one
        paint = 'may' if nme == 'white' else 'bush'
        land.shape(nme + '_l0', lv, ln, lt, paint, lc, luv, kind=True)
        fv, fn, fu, fc, ft = plants.fewer_cards(one, .45, 1.45)
        land.shape(nme + '_l1', fv, fn, ft, paint, fc, fu, kind=True)
        big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
        sizes[nme] = big
        pics.append(sprite([(lv / big, ln, lt, lc[:, 0] * .9 + .1, luv)], .5, 128, pic))
    pics.append(clump([pics[3], pics[4], pics[3]], 1, 8, .60))
    land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0), True)
    land.picture('plants.png', pic, True)
    land.picture('stand.png', kept('stand_sheet', T.stand_sheet, needs=(''.join(inspect.getsource(o) for o in (T.stand_sheet, T.blades, T.herbs, T.bloomer)),)), True)
    size_of = np.array([sizes[k_] for k_ in names] + [22.])
    g = np.random.default_rng(3)
    away = lambda c, m: (line_far(c, B.WAY)[0] > m) & (np.hypot(*(c - B.CAMP).T) > 13 + m * .3) & (np.hypot(*(c - B.SPRING).T) > 10) & (line_far(c, foot)[0] > 2.2)
    trees = [(top[0], top[1], 0, 1., .6)]
    for (cx, cz, many, wide_) in B.GROVES:                     # small groups in blossom on the hillsides
        c = np.array([cx, cz]) + g.normal(0, wide_, (many * 4, 2))
        c = c[away(c, 6.)][: many * 2]
        keep = []
        for o in c:
            if len(keep) < many and all(np.hypot(*(o - e)) > 4.4 for e in keep):
                keep.append(o)
        trees += [(o[0], o[1], g.choice([1, 1, 2]), g.uniform(.8, 1.2), g.random() * 6.28) for o in keep]
    c = strew(NEAR - 14, 9.5, np.clip(step(.45, .95, fold_near) * .42 * (noise(q, 60, 63, 2) > .0) * step(12, 24, d), 0, 1), 21, 1.)
    c = c[away(c, 10.) & (np.hypot(*(c - top).T) > 45) & (np.hypot(*(c - B.TALL).T) > 30)]
    trees += [(o[0], o[1], g.choice([3, 3, 4]), g.uniform(.78, 1.14), g.random() * 6.28) for o in c]
    c = strew(NEAR - 14, 6., np.clip(.012 + .10 * step(.3, .8, fold_near) + .03 * (noise(q, 40, 64, 2) > .25), 0, 1) * step(4, 9, d), 22, 1.)
    c = c[away(c, 5.) & (np.hypot(*(c - top).T) > 22)]
    trees += [(o[0], o[1], g.choice([5, 5, 6]), g.uniform(.7, 1.25), g.random() * 6.28) for o in c]
    trees = np.array(trees, float)
    tt = trees[:, 2].astype(int)
    tf = feet(trees[:, :2], .10)
    say(np.bincount(tt), 'trees near')
    for i, nme in enumerate(names):
        j = tt == i
        if j.any():
            lods = [['%s_l0' % nme], ['%s_l1' % nme]] if i > 4 else [[nme + '_0', nme + '_l0'], [nme + '_1', nme + '_l1']]
            land.crowd(nme, tf[j], lods, [(60, 24, 24, 26, 26, 18, 18)[i], (190, 80, 80, 90, 90, 60, 60)[i]], trees[j, 3], trees[j, 4], seed=i, cell=40)
    cells = np.stack([tt % 4, tt // 4], 1)
    big = trees[:, 3] * size_of[tt]
    for lo, who in ((190, tt == 0), (80, (tt == 1) | (tt == 2)), (90, (tt == 3) | (tt == 4)), (60, tt > 4)):
        land.crowd('far_in_%d' % lo, tf[who], [[], ['sprite']], [lo, 9000], big[who], 0., sprite=cells[who], paint='far_trees', cell=40)
    # far away: oaks in the folds, groups in blossom, thorns
    out = step(NEAR / 2 + 1, NEAR / 2 + 2, np.maximum(np.abs(x), np.abs(z))) * step(1960, 1500, np.hypot(x, z)) * step(8, 20, d_far)
    woods = step(.0, .35, noise(p, 420, 65, 2))
    fo = strew(FAR - 60, 11., np.clip(step(.5, 1., fold) * (.12 + .75 * woods) * out, 0, 1), 23, 1.2)
    fk = g.choice([3, 3, 4, 7], len(fo))
    pk = strew(FAR - 60, 9., np.clip(step(.30, .55, noise(p, 90, 66, 2)) * step(.35, .1, fold) * .30 * out * step(1300, 900, np.hypot(x, z)), 0, 1), 24, 1.2)
    th = strew(FAR - 60, 12., np.clip((.02 + .10 * fold) * out * step(900, 500, np.hypot(x, z)), 0, 1), 25, 1.)
    fp = np.concatenate([fo, pk, th])
    fk = np.concatenate([fk, g.choice([1, 2], len(pk)), g.choice([5, 5, 6], len(th))])
    fs = g.uniform(.8, 1.2, len(fp)) * np.where(np.isin(fk, (1, 2)), 1.15, 1.)
    land.crowd('far_trees', np.column_stack([fp[:, 0], at(far, fp, FAR) - .35, fp[:, 1]]), [['sprite']], [9000], fs * size_of[fk], 0., sprite=np.stack([fk % 4, fk // 4], 1), paint='far_trees', cell=256)
    say(np.bincount(fk), 'trees far')

    # ------------------------------------------------------------ giant fennel, crown imperials, stones, the swing
    c = np.concatenate([strew(NEAR, 1.25, np.clip(B.spot(q, B.TALL, 27., 15.) * .8 * step(1.0, 1.9, line_far(q, B.TUNNEL)[0]), 0, 1), 26, 1.),
                        strew(NEAR, 2.2, np.clip(.10 * step(.35, .55, noise(q, 34, 67, 2)) * step(5, 12, d) * step(.55, .2, fold_near), 0, 1), 27, .8)])
    c = c[away(c, 3.4)]
    fkind = g.integers(0, 3, len(c))
    for i in range(3):
        one = made['fennel%d' % i]
        for j_, (lv, ln, luv, lc, lt) in enumerate((one['whole'], plants.fewer_cards(one['leaves'], .55, 1.2))):
            if j_:                                             # further off: fewer cards on one bare stalk
                a_ = one['stalks']
                lv, ln, luv, lc, lt = (*(np.concatenate([u, w]) for u, w in zip(a_[:4], (lv, ln, luv, lc))), np.concatenate([a_[4], lt + len(a_[0])]))
            land.shape('fennel%d_%d' % (i, j_), lv, ln, lt, 'herb', lc, luv, kind=True)
        j = fkind == i
        land.crowd('fennel%d' % i, feet(c[j], .04), [['fennel%d_0' % i], ['fennel%d_1' % i]], [20, 120], g.uniform(.72, 1.15, j.sum()), seed=60 + i, cell=24)
    tall = c
    sheet = plant_sheet()[0]
    lv, ln, luv, lc, lt = T.imperial(sheet.box(2, 1), None, 3)
    land.shape('imperial', lv, ln, lt, 'herb', lc, luv, kind=True)
    c = np.concatenate([np.array(o) + g.normal(0, w_, (m_, 2)) for o, w_, m_ in B.IMPERIALS])
    c = c[(line_far(c, B.WAY)[0] > 2.4) & (line_far(c, foot)[0] > .9) & (np.hypot(*(c - B.CAMP).T) > 8)]
    land.crowd('imperials', feet(c, .02), [['imperial']], [70], g.uniform(1.05, 1.35, len(c)), seed=64, cell=32)
    for i in range(3):
        one = made['stone%d' % i]
        for j, off in enumerate((.015, .05, .12)):
            t2, v2, n2, c2 = thin_more(one['v'], one['n'], one['c'], one['t'], off)
            land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
    st, ss = [], []
    for (cx, cz, many, wide_, lo, hi) in B.STONES:
        o = np.array([cx, cz]) + g.normal(0, wide_, (many, 2))
        st.append(o), ss.append(g.uniform(lo, hi, many))
    o = strew(NEAR - 20, 7., np.clip(.05 * step(.93, .87, up_near) + .004, 0, 1), 28, 1.)
    st.append(o), ss.append(g.uniform(.25, 1.0, len(o)))
    a = np.linspace(0, 2 * np.pi, 17)[:-1] + g.normal(0, .12, 16)        # stones round the water, with a gap to step down to it
    o = B.SPRING + np.stack([np.cos(a), np.sin(a) / 1.25], 1) * g.uniform(5.6, 6.9, 16)[:, None]
    o = o[np.cos(a - np.arctan2(*(B.CAMP - B.SPRING)[::-1])) < .8]
    st.append(o), ss.append(g.uniform(.28, .75, len(o)))
    st, ss = np.concatenate(st), np.concatenate(ss)
    ok = (line_far(st, B.WAY)[0] > 2.6 + ss) & (line_far(st, foot)[0] > .7 + ss) & (np.hypot(*(st - B.CAMP).T) > 7.5) & (np.abs(st).max(1) < NEAR / 2 - 3) & (np.hypot(*(st - top).T) > 2.2)
    st, ss = st[ok], ss[ok]
    sk = g.integers(0, 3, len(st))
    for i in range(3):
        j = sk == i
        land.crowd('stone%d' % i, feet(st[j]) - np.array([0, .16, 0]) * ss[j, None], [['stone%d_%d' % (i, m)] for m in range(3)], [12, 34, 170], ss[j], seed=80 + i, cell=40, squash=g.uniform(.8, 1.1, j.sum()))
    # the swing hangs under the arm of the old tree that reaches out over the slope; the game's side lets it move (lands/bloom/bloom.gd)
    turn = trees[0, 4]
    world = lambda o: np.stack([o[..., 0] * np.cos(turn) + o[..., 2] * np.sin(turn), -o[..., 0] * np.sin(turn) + o[..., 2] * np.cos(turn)], -1)
    v = made['pear']['v']
    arm = v[(np.abs(v[:, 0] - 4.6) < .5) & (v[:, 1] > 3.2) & (v[:, 1] < 6.5) & (np.arctan2(v[:, 2], v[:, 0]) > -.25) & (np.arctan2(v[:, 2], v[:, 0]) < .6)]
    o = np.median(arm, 0)
    o[1] = np.percentile(arm[:, 1], 60)
    c = top + world(o)
    under = float(at(near, c[None], NEAR)[0])
    hang = float(tf[0, 1] + o[1])
    one = T.swing(hang - under - .50)
    land.shape('swing', one['v'], one['n'], one['t'], 'swing', one['c'], kind=False)
    land.told['spots']['swing'] = [float(c[0]), hang, float(c[1])]
    land.told['swing_turn'] = float(turn)
    say('the swing hangs', np.round(o, 2), 'rope', round(hang - under - .5, 2))
    say(len(tall), 'giant fennels', len(st), 'stones')

    # ------------------------------------------------------------ the water of the spring
    ring_ = np.linspace(0, 2 * np.pi, 33)[:-1]
    v = np.concatenate([[[0, 0]], np.stack([np.cos(ring_), np.sin(ring_)], 1) * 3.2, np.stack([np.cos(ring_), np.sin(ring_)], 1) * 7.2]) * [1, .82] + B.SPRING
    j = np.arange(32)
    i2 = (j + 1) % 32
    t = np.concatenate([np.stack([0 * j, i2 + 1, j + 1], 1), np.stack([j + 1, i2 + 1, i2 + 33], 1), np.stack([j + 1, i2 + 33, j + 33], 1)])
    v3 = np.column_stack([v[:, 0], np.full(len(v), level), v[:, 1]])
    if np.cross(v3[t[:, 1]] - v3[t[:, 0]], v3[t[:, 2]] - v3[t[:, 0]])[:, 1].sum() < 0:
        t = t[:, ::-1]
    land.shape('pool', v3, np.tile([0., 1., 0.], (len(v), 1)), t, 'pool', np.ones((len(v), 4)), v - B.SPRING)

    # ------------------------------------------------------------ shade, pictures, and write it all
    top_near = near.copy()
    fallen = near * 0 - 5
    pinks = tt < 3
    for off, r in ((0., 1.), (3.2, .9), (6.4, .7)):            # petals lie where the wind has carried them
        stamp(fallen, near * 0, NEAR, trees[pinks, :2] + np.array([.86, .50]) * off * (trees[pinks, 3:4] * size_of[tt[pinks], None] / 14), np.ones(pinks.sum()), big[pinks] * r * 1.05)
    lies_near[..., 3] = np.clip(fallen, 0, 1) * np.clip(.55 + .8 * noise(q, 3.2, 68, 3), 0, 1)
    full = np.array([.94, .92, .95, .94, .94, .98, .98])[tt]
    stamp(top_near, near, NEAR, trees[:, :2], big * .92 * np.array([.70, 1., .92, .95, .95, .72, .80])[tt], big * full)
    stamp(top_near, near, NEAR, st, ss * .55, ss * 1.9)
    top_far = far.copy()
    stamp(top_far, far, FAR, fp, fs * size_of[fk] * .85, np.where(fk == 7, 22., np.where(np.isin(fk, (3, 4)), 9., 5.)))
    dist = np.maximum(np.hypot(x - 10, z - 20) - 60, 40)
    tol = np.clip(.028 + .0050 * np.maximum(d - 3, 0), .028, .30)
    tol = np.where(r_pool < 9, np.minimum(tol, .05), np.where(d_foot < 1.5, np.minimum(tol, .06), tol))
    land.ground(far, near, .0050 * dist + np.where(np.hypot(x, z) > 1700, 4, 0), tol)
    say('triangles', land.tris['near'], land.tris['far'])
    land.pictures(far, near, lies_far, lies_near, top_far, top_near)
    say('shade')
    Image.fromarray(kept('sky', sky.heaps, B.SKY, needs=(sky,)), 'RGBA').save(land.file('puffs.png'))
    land.png_import('puffs.png')
    clouds.horizon(land.file('horizon.png'), [(.86, .27, 8, .55), (.70, .17, 11, .45)], 27, .95)
    land.png_import('horizon.png')
    line = lambda l: np.round(np.column_stack([l[:, 0], at(near, l, NEAR), l[:, 1]]), 2).tolist()
    land.told['line'] = line(B.WAY)
    land.told['foot'] = line(foot)
    spot = lambda c, up_=0.: [round(float(c[0]), 2), round(float(at(near, np.array(c)[None], NEAR)[0]) + up_, 2), round(float(c[1]), 2)]
    land.told['blossom'] = [[*spot(o[:2], big[i] * (.62 if tt[i] == 0 else .60)), round(float(big[i]) * .40, 2)] for i, o in enumerate(trees) if tt[i] < 3]
    land.told['spots'].update(tree=spot(top), camp=spot(B.CAMP), spring=[float(B.SPRING[0]), level, float(B.SPRING[1])], fennel=spot(B.TALL))
    land.save(near)
    say('done')


if __name__ == '__main__':
    main()

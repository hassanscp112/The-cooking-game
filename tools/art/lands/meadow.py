"""The farm meadow: soft hills, a lane that winds between ripe wheat and a meadow full of flowers down to a ford, strips of fields that bend like a drawn-out S,
hedges, walls of honey-coloured stone, an oak a thousand years old, and a big sky. Real place it was looked at from: the Cotswolds in England, and the
fields of Laxton, where people still farm in long strips. Parts that take long are kept in /tmp and only made again when what makes them has changed."""
import concurrent.futures as cf
import hashlib
import inspect
import os
import pickle
import time

import numba
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import Delaunay, cKDTree

import clouds
import landkit as kit
import meadow_fields as F
import meadow_things as T
import tiles
from landbuild import Land, clump, sprite
from landkit import FAR, N, NEAR, at, finer, join_tables, line_far, noise, rim, stamp, step, strew, table, thin_more, unit
from plants import fewer_cards

HERE = os.path.dirname(os.path.abspath(__file__))
SCANS = ['/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
KEPT = '/tmp/lands_meadow'
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)


def kept(name, f, *a, needs=(T,)):
    """makes it once, and again when the file it comes from or its numbers have changed"""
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


# its own pile of tiles: PASTURE and so on, numbers in game/lands/meadow/meadow.gd
TILES = {
    'pasture': ('Ground037', .60, .92, (.92, 1.0, .66), None, .8),
    'dry': ('withered_grass', .80, .70, (1.0, 1.0, .74), None, .85),
    'soil': ('farm_soil', .70, .92, (1.08, .98, .86), None, .5),
    'lane': ('grass_path_2', .50, 1.12, (1.08, 1.0, .84), None, .6),
    'honey': ('worn_rock_natural_01', .60, .98, (1.06, 1.0, .86), None, .5),
    'mossy': ('mossy_rock', .60, .95, (1.02, 1.02, .84), None, .4),
    'pebbles': ('gray_rocks', .5, .84, (1.06, 1.0, .88), None, .3),
    'litter': ('leaves_forest_ground', .55, .62, (1.0, 1.0, .80), None, .5),
    'bark': ('bark_dark-rough', .55, .92, (1.04, .98, .88), None, 0.),
    'straw': ('thatch_roof_angled', .30, 1.45, (1.30, 1.06, .66), None, .3),
    'hay': ('withered_grass', .90, .82, (1.10, 1.0, .62), None, .7),
}


def patch(c, r, size):
    """the dots round a spot of a picture that goes on over its edges, and how far each lies from it"""
    r = int(np.ceil(r)) + 1
    k = np.arange(-r, r + 1)
    y, x = int(c[1]) + k, int(c[0]) + k
    dx, dy = np.meshgrid(x - c[0], y - c[1])
    return np.ix_(y % size, x % size), dx, dy


def eared(seed=4, size=256):
    """a field of ripe corn from above, ear by ear: some light, some in the shade of the others"""
    g = np.random.default_rng(seed)
    out = np.ones((size, size, 3)) * np.array((.25, .19, .105))
    for i in range(2600):
        c, a, k = g.random(2) * size, g.normal(.6, .9), i / 2600
        long, w = g.uniform(5, 9), g.uniform(1.0, 1.7)
        w_, dx, dy = patch(c, long, size)
        u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        m = (u / long) ** 2 + (v / w) ** 2 < 1
        t = np.array((.76, .635, .39)) * (.50 + .56 * k) * g.uniform(.86, 1.10)
        out[w_] = np.where(m[..., None], t * (.90 + .16 * (np.floor(u / 1.6) % 2))[..., None], out[w_])
    return np.clip(out, 0, 1)


def sward(seed=6, size=256):
    """tall grass from above: blades that lie over each other, green, straw and grey, and the dark between them"""
    g = np.random.default_rng(seed)
    out = np.ones((size, size, 3)) * np.array((.17, .19, .09))
    tones = np.array([(.40, .45, .21), (.47, .49, .26), (.55, .52, .31), (.36, .43, .22), (.62, .57, .37)])
    for i in range(3400):
        c, a, k = g.random(2) * size, g.normal(.5, .8), i / 3400
        long, w = g.uniform(5, 12), g.uniform(.6, 1.3)
        w_, dx, dy = patch(c, long, size)
        u, v = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        v = v + .014 * u * u
        m = (np.abs(u) < long) & (np.abs(v) < w * (1 - np.abs(u) / long * .7))
        out[w_] = np.where(m[..., None], tones[g.choice(5, p=(.3, .28, .16, .18, .08))] * (.58 + .48 * k) * g.uniform(.88, 1.12), out[w_])
    return np.clip(out, 0, 1)


def canopy(seed=8, size=256):
    """a leafy wood from above: round heaps of leaves, light on one side"""
    g = np.random.default_rng(seed)
    out = np.ones((size, size, 3)) * np.array((.09, .115, .06))
    high = np.zeros((size, size))
    for _ in range(330):
        r, c = g.uniform(6, 15), g.random(2) * size
        w_, dx, dy = patch(c, r * 1.2, size)
        a = np.arctan2(dy, dx)
        d = np.hypot(dx, dy) / (r * (1 + .10 * np.sin(3 * a + g.random() * 6) + .08 * np.sin(8 * a + g.random() * 6)))
        h = np.where(d < 1, np.sqrt(np.clip(1 - d * d, 0, 1)) * r + g.uniform(0, 6), 0)
        m = h > high[w_]
        t = np.array([(.30, .34, .16), (.26, .32, .16), (.35, .36, .17), (.24, .29, .15)][g.integers(4)])
        lean = np.clip(.72 + .34 * (-dx - .6 * dy) / r, .35, 1.2)
        out[w_] = np.where(m[..., None], t * lean[..., None], out[w_])
        high[w_] = np.maximum(high[w_], h)
    leaf = ndimage.gaussian_filter(g.standard_normal((size, size)), .8, mode='wrap')
    return np.clip(out * (1 + .16 * leaf / leaf.std())[..., None], 0, 1)


def make_tiles():
    got = {'leafage': T.leafage(SCANS[1], 'leaves_beech', 5), 'eared': eared(), 'wood': canopy(), 'sward': sward()}
    out = '/tmp/lands_meadow/tiles.png'
    tiles.pile(SCANS, TILES, out, got, '/tmp/lands_meadow/tiles.jpg')
    return [open(f, 'rb').read() for f in (out, out + '.import', out.replace('.png', '.json'))]


def trees_and_things():
    """every shape that does not know where it will stand"""
    sheet, pic = kept('leaf_sheet', T.leaf_sheet, needs=(inspect.getsource(T.leaf_sheet),))
    b = lambda *c: [sheet.box(i, j) for i, j in c]
    oak, beech, withy, thorn = b((0, 0), (1, 0)), b((2, 0), (3, 0)), b((0, 1), (1, 1)), b((2, 1), (2, 1), (3, 1))
    from plants import leafy_tree
    jobs = {
        'oldoak': (T.old_oak, oak),
        'oak': (leafy_tree, 301, 15., 16., oak, .46, 20, 15, 2.3),
        'oak2': (leafy_tree, 302, 11.5, 12., oak, .34, 16, 14, 2.0, .28),
        'beech': (leafy_tree, 303, 21., 17.5, beech, .50, 24, 15, 2.6, .24, .70),
        'elm': (T.elm, beech, 304, 23., 13.),
        'elm2': (T.elm, beech, 305, 17., 9.5, .32),
        'willow': (T.willow, withy, 306, 10., 11.),
        'hedge0': (T.hedge, thorn, 311),
        'hedge1': (T.hedge, thorn, 312, 3.2, 1.9, .5),
        'hedge2': (T.hedge, thorn, 313, 3.2, 1.55),
        'cock0': (T.haycock, 331, None),
        'cock1': (T.haycock, 332, None),
        'hurdle': (T.hurdle, 341),
        'slabs': (T.slabs,),
        'stone0': (T.boulder, 351), 'stone1': (T.boulder, 352), 'stone2': (T.boulder, 353),
    }
    return pic, jobs


STAND = (8, 4)


def stand_box(i, j, d=128):
    e = .5 / d
    return (i + e) / STAND[0], (j + e) / STAND[1], (i + 1 - e) / STAND[0], (j + 1 - e) / STAND[1]


def make(name, job):
    f, *a = job
    if f is T.haycock:
        a[-1] = stand_box(3, 3)
    return name, kept(name, lambda *a: {k: v for k, v in f(*a).items() if k != 'f'}, *a, needs=(''.join(inspect.getsource(g) for g in (f, T.crown, T.wood_of, T.tube)), __import__('plants')))


def job(name):
    return make(name, trees_and_things()[1][name])


def main():
    land = Land('meadow')
    for f, d in zip(('tiles.png', 'tiles.png.import', 'tiles.json'), kept('tiles', lambda *_: make_tiles(), sorted(TILES.items()), [inspect.getsource(f) for f in (eared, sward, canopy, make_tiles, T.leafage)], needs=(tiles,))):
        open(land.file(f), 'wb').write(d)
    pic, jobs = trees_and_things()
    with cf.ProcessPoolExecutor(4) as pool:
        made = dict(pool.map(job, list(jobs)))
    say('shapes made')

    # ------------------------------------------------------------ hills, lane, brook
    p, q = table(FAR), table(NEAR)
    x, z = p[..., 0], p[..., 1]
    h = F.heights(p)
    y_lane, y_2, y_3 = F.profile(h, F.LANE, 1., ford=F.FORD), None, None
    y_2, y_3 = F.profile(h, F.LANE2, 4.), F.profile(h, F.LANE3, 4.)
    y_2 += (y_lane[-1] - y_2[0]) * np.exp(-np.arange(len(y_2)) * 4. / 50)
    y_3 += (y_lane[0] - y_3[0]) * np.exp(-np.arange(len(y_3)) * 4. / 50)
    df, _, _ = line_far(p, F.BROOK)
    h = h * step(3.5, 9., df) - 1.1 * step(8.5, 4.5, df)
    for l, y in ((F.LANE2, y_2), (F.LANE3, y_3)):
        d_, s_, _ = line_far(p, l)
        k = step(26, 4, d_)
        h = h * (1 - k) + np.interp(s_, np.arange(len(l)) * 4., y) * k
    far = h
    d, s, side = line_far(q, F.LANE)
    dr, sr, _ = line_far(q, F.BROOK)
    fields = F.Fields()
    w_n, t_n, l_n, e_n, _ = fields.crops(fields.p_near)
    hand = fields.hand(fields.p_near)
    w_n, _, _, _ = fields.finish(fields.p_near, w_n, False)
    say('fields near')
    up = lambda a, o=1: ndimage.map_coordinates(a.astype(float), [(q[..., 1] / NEAR + .5) * 1024 - .5, (q[..., 0] / NEAR + .5) * 1024 - .5], order=o, mode='nearest')
    near = finer(h)
    near += .26 * noise(q, 19, 41, 3) * step(6, 22, d) + .05 * noise(q, 2.6, 43, 3) * step(1.8, 3.5, d)
    # pasture in ridges: what a plough leaves when it has gone the same way for five hundred years, long after the last corn
    in4 = ndimage.gaussian_filter((up(hand == 3, 1) > .5).astype(float), 9) * step(7, 14, d) * step(9, 16, dr)
    u = q[..., 0] + 9 * np.sin((q[..., 1] + 20) / 52.) + 2.5 * noise(q, 90, 44, 2)
    near += .27 * np.cos(u / 7.6 * 2 * np.pi) * in4
    strip = ndimage.gaussian_filter(((up(hand, 0) >= 4)).astype(float), 5)
    near -= .16 * np.exp(-(np.minimum(up(e_n), 9) / .55) ** 2) * strip * step(4, 8, d) * step(8, 12, dr)
    yl = np.interp(s, np.arange(len(F.LANE)), y_lane)
    sunk = step(205, 232, s) * step(352, 322, s)                # between the bend and the flat it runs below the fields: a thousand years of wheels
    k = step(11, 2.4, d)
    near = near * (1 - k) + yl * k
    near += sunk * (1.25 * step(1.8, 3.6, d) * step(12, 5, d)) - .30 * sunk * step(2.6, 1.6, d)
    near += -.13 * step(2.0, 1.2, d) - .085 * np.exp(-((d - .74) / .20) ** 2) + .035 * np.exp(-(d / .3) ** 2) + .02 * noise(q, 1.1, 45, 2) * step(3, 1, d)
    wide = 1.9 + .55 * noise(np.stack([sr, 0 * sr], -1), 34, 46, 2)
    ford = np.exp(-(np.hypot(q[..., 0] - F.FORD[0], q[..., 1] - F.FORD[1]) / 6.) ** 2)
    wide = wide + 1.6 * ford
    bank = step(wide + 1.7 + 3 * ford, wide - .9, dr)
    near = np.where(dr > wide + 1.7, np.maximum(near, .34 * (1 - .75 * ford * step(3.2, 1.8, d))), near)
    near = near * (1 - bank) + (-.52 - .16 * noise(q, 5, 47, 3) + .40 * ford) * bank
    k = rim(NEAR, 30.)
    near = near * k + finer(h) * (1 - k)
    far, near = join_tables(far, near)
    say('ground', near.min(), near.max())

    # ------------------------------------------------------------ hedges and walls: lines of pieces
    g = np.random.default_rng(3)
    lane_at = lambda a, b, off: np.stack([F.LANE[i] + off * np.array([-al[i, 1], al[i, 0]]) for i in np.arange(a, b).astype(int)])
    al = unit(np.gradient(F.LANE, axis=0))
    L = lambda pt: int(np.hypot(*(F.LANE - pt).T).argmin())
    ford_s, start_s = L(F.FORD), L([104, 262])
    inside = lambda l: l[np.abs(l).max(1) < NEAR / 2 - 3]
    hedges = [(inside(F.E1), 0., 0.), (inside(F.E2)[14:], 0., 0.), (inside(F.E3[F.E3[:, 0] < 56]), 0., 0.), (inside(F.E3[F.E3[:, 0] > 78]), 0., 0.),
              (lane_at(214, 344, 4.7), 1., 0.), (lane_at(222, 306, -4.7), 1., 0.), (lane_at(ford_s + 22, ford_s + 98, 4.4), 0., 0.)]
    gone = [(np.array([-140., 54.]), 4.), (np.array([92., 22.]), 4.5), (np.array([150., 8.]), 3.2), (np.array([-60., -268.]), 5.)]      # gates and gaps
    hp, hy = [], []
    for l, _, _ in hedges:
        if len(l) < 4:
            say('a hedge lies outside')
            continue
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(l, axis=0), axis=1))])
        m = np.arange(1.4, run[-1] - 1, 2.75)
        c = np.stack([np.interp(m, run, l[:, 0]), np.interp(m, run, l[:, 1])], 1)
        a = unit(np.gradient(c, axis=0))
        ok = np.ones(len(c), bool)
        for o, r in gone:
            ok &= np.linalg.norm(c - o, axis=1) > r
        ok &= (line_far(c, F.BROOK)[0] > 6.5) & (line_far(c, F.LANE)[0] > 3.9)
        hp.append(c[ok])
        hy.append(np.arctan2(-a[ok, 1], a[ok, 0]))
    hp, hy = np.concatenate(hp), np.concatenate(hy)
    wp, wy = [], []
    for a_, b_, s_ in ((start_s - 60, L([44, 150]) - 4, -1), (L([44, 150]) + 6, 204, -1), (ford_s + 26, ford_s + 150, -1)):
        l = F.LANE + s_ * 3.6 * np.stack([-al[:, 1], al[:, 0]], 1)
        l = l[max(a_, 0):b_]
        if len(l) < 4:
            continue
        # measured along the wall itself, so that no piece leaves a gap in a bend
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(l, axis=0), axis=1))])
        m = np.arange(0, run[-1], T.WALL)
        l = np.stack([np.interp(m, run, l[:, 0]), np.interp(m, run, l[:, 1])], 1)
        o = unit(np.diff(l, axis=0))
        wp += list((l[1:] + l[:-1]) / 2)
        wy += list(np.arctan2(-o[:, 1], o[:, 0]))
    wp, wy = np.array(wp), np.array(wy)
    ok = np.abs(wp).max(1) < NEAR / 2 - 3
    wp, wy = wp[ok], wy[ok]
    feet = lambda c, low=0.: np.column_stack([c[:, 0], at(near, c, NEAR) - low, c[:, 1]])
    slope = lambda c, y, r=1.: (at(near, c + r * np.stack([np.cos(y), -np.sin(y)], 1), NEAR) - at(near, c - r * np.stack([np.cos(y), -np.sin(y)], 1), NEAR)) / 2 / r

    # ------------------------------------------------------------ what grows where
    w_f, t_f, l_f, _, _ = fields.crops(fields.p_far)
    w_f, _, _, _ = fields.finish(fields.p_far, w_f, True)
    # grass and herbs at the foot of every hedge and wall, no corn that grows out of the stones
    foot = np.minimum(cKDTree(hp).query(fields.p_near.reshape(-1, 2), distance_upper_bound=6)[0] / 1.75, cKDTree(wp).query(fields.p_near.reshape(-1, 2), distance_upper_bound=6)[0] / 1.7).reshape(1024, 1024)
    w_n = np.where((foot < 1.) & (w_n != F.PATH), F.VERGE, w_n)
    code = lambda w, l, t: np.dstack([(w + 16 * (l % 8)).astype(np.uint8), np.clip(t % np.pi / np.pi * 250, 0, 250).astype(np.uint8)])
    land.picture('fields_near.png', code(w_n, l_n, t_n))
    land.picture('fields_far.png', code(w_f, l_f, t_f))
    say('fields far')
    grass_mid = np.exp(-(d / .36) ** 2) * (noise(q, 5, 58, 2) > -.25)
    lies_near = np.dstack([np.clip(step(1.75, 1.0, d) * (.86 + .4 * noise(q, 1.7, 57, 3)) - .62 * grass_mid + .22 * step(3.4, 1.4, d) * noise(q, 2.5, 59, 2), 0, 1),
                           np.maximum(step(wide + .5, wide - .8, dr) * (.8 + .5 * noise(q, 2.4, 60, 3)), step(.55, .8, ford) * step(3.2, 1.6, d)),
                           np.clip(step(wide + 2.2, wide + .2, dr) * (.62 + .6 * noise(q, 2.2, 61, 3)), 0, 1), np.zeros_like(d)])

    # ------------------------------------------------------------ trees
    pics, sizes = [], {}

    def tree(name, few_part, bigger, bark='bark', leaves='leaves', off=.13):
        one = made[name]
        v, n, c, t, uv = one['v'], one['n'], one['c'], one['t'], one['uv']
        lv, ln, luv, lc, lt = one['leaves']
        land.shape(name + '_0', v, n, t, bark, c, uv, kind=True)
        land.shape(name + '_l0', lv, ln, lt, leaves, lc, luv, kind=True)
        t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, uv, c, t, off, crumbs=True), v, n, c, uv)
        land.shape(name + '_1', v1, n1, t1, bark, c1, u1, kind=True)
        fv, fn, fu, fc, ft = fewer_cards(one['leaves'], few_part, bigger)
        land.shape(name + '_l1', fv, fn, ft, leaves, fc, fu, kind=True)
        big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
        sizes[name] = big
        pics.append(kept('sprite_' + name, lambda *_: sprite([(v / big, n, t, np.full(len(v), .02)), (lv / big, ln, lt, lc[:, 0] * .9 + .1, luv)], .5, 128, pic), big, hashlib.md5(v.tobytes() + lv.tobytes()).hexdigest(), needs=()))
    names = ['oak', 'oak2', 'beech', 'elm', 'elm2', 'willow', 'oldoak']
    for nme in names:
        tree(nme, .40, 1.55, leaves='withy' if nme == 'willow' else 'leaves', off=.2 if nme == 'oldoak' else .13)
    pics += [clump([pics[0], pics[2], pics[2], pics[3]], 1, 9, .56)]
    land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0), True)
    land.picture('plants.png', pic, True)
    land.picture('stand.png', kept('stand_sheet', T.stand_sheet, needs=(''.join(inspect.getsource(g) for g in (T.stand_sheet, T.ears, T.blades, T.field_flowers)),)), True)
    size_of = np.array([sizes[k] for k in names] + [36.])
    hero = [(F.OAK[0], F.OAK[1], 6, 1., .0)]                    # x, z, which, size, turn
    for a_ in ((-128, 57, 3), (-196, 43, 0), (-236, 52, 4), (62, 19, 1), (120, 14, 3), (182, 9, 0), (232, 20, 4), (-92, -270, 0), (-190, -258, 3), (120, -274, 4), (204, -284, 0), (-24, 14, 1),
               (-104, 34, 4), (150, 150, 0), (196, 78, 1), (-206, 214, 0), (128, 226, 3), (18, -216, 1)):
        hero.append((a_[0], a_[1], a_[2], g.uniform(.86, 1.1), g.random() * 6.28))
    # willows and small ones along the brook
    b = F.BROOK[np.abs(F.BROOK).max(1) < NEAR / 2 - 4]
    ba = unit(np.gradient(b, axis=0))
    i = 6
    while i < len(b) - 4:
        s_ = g.choice([-1, 1])
        c = b[i] + s_ * g.uniform(5.2, 7.2) * np.array([-ba[i, 1], ba[i, 0]])
        if np.hypot(*(c - F.FORD)) > 13 and line_far(c[None], F.LANE)[0][0] > 8:
            hero.append((c[0], c[1], 5, g.uniform(.72, 1.12), g.random() * 6.28))
        i += int(g.uniform(4, 13))
    hero = np.array(hero, float)
    ht = hero[:, 2].astype(int)
    hf = feet(hero[:, :2], .12)
    say(len(hero), 'trees near')
    for i, nme in enumerate(names):
        j = ht == i
        if j.any():
            land.crowd(nme, hf[j], [[nme + '_0', nme + '_l0'], [nme + '_1', nme + '_l1']], [48 if nme == 'oldoak' else 30, 150 if nme == 'oldoak' else 105], hero[j, 3], hero[j, 4], seed=i, cell=40)
    cells = np.stack([ht % 4, ht // 4], 1)
    far_in = ht != 6
    land.crowd('far_trees_in', hf[far_in], [[], ['sprite']], [105, 9000], (hero[:, 3] * size_of[ht])[far_in], 0., sprite=cells[far_in], paint='far_trees', cell=40)
    land.crowd('far_oldoak', hf[~far_in], [[], ['sprite']], [150, 9000], (hero[:, 3] * size_of[ht])[~far_in], 0., sprite=cells[~far_in], paint='far_trees', cell=40)
    # far ones: in the hedges, along the brook, the ring of beeches on the hill, the woods
    lines = [l for l in fields.edges()]
    hand_far = fields.hand(fields.p_far) >= 0
    in_hand = lambda c: hand_far[np.clip(((c[:, 1] / FAR + .5) * 2048).astype(int), 0, 2047), np.clip(((c[:, 0] / FAR + .5) * 2048).astype(int), 0, 2047)]
    what_far = lambda c: w_f[np.clip(((c[:, 1] / FAR + .5) * 2048).astype(int), 0, 2047), np.clip(((c[:, 0] / FAR + .5) * 2048).astype(int), 0, 2047)]
    fp, fk, fs = [], [], []

    def add(c, kinds, much=1., size=(.8, 1.15)):
        c = np.asarray(c).reshape(-1, 2)
        c = c[(np.maximum(np.abs(c[:, 0]), np.abs(c[:, 1])) > NEAR / 2 + 1) & (np.abs(c).max(1) < 1980) & (g.random(len(c)) < much)]
        fp.append(c), fk.append(g.choice(kinds, len(c))), fs.append(g.uniform(*size, len(c)))
    for l in lines:
        run = np.linalg.norm(l[-1] - l[0])
        for _ in range(g.poisson(run / 62)):
            i = g.integers(len(l))
            if not in_hand(l[i:i + 1])[0] and what_far(l[i:i + 1])[0] != F.WOOD:
                add(l[i] + g.normal(0, 1, 2), [0, 0, 1, 1, 2, 3, 4])
    for i in range(0, len(F.BROOK), 6):
        o = unit(F.BROOK[min(i + 2, len(F.BROOK) - 1)] - F.BROOK[max(i - 2, 0)])
        add(F.BROOK[i] + g.choice([-1, 1]) * g.uniform(6, 11) * np.array([-o[1], o[0]]), [5, 5, 5, 1], .7 * (abs(F.BROOK[i][0]) < 1500))
    for many, lo, hi, size in ((23, 35, 44, (.62, .95)), (15, 20, 31, (.98, 1.2)), (8, 0, 15, (1.2, 1.42))):
        a, r = np.linspace(0, 2 * np.pi, many + 1)[:-1] + g.normal(0, .06, many), g.uniform(lo, hi, many)
        add(F.CROWN + np.stack([np.cos(a) * r, np.sin(a) * r / 1.15], 1), [2, 2, 2, 0], 1., size)
    wood = (w_f == F.WOOD) & (np.hypot(fields.p_far[..., 0] - F.CROWN[0], fields.p_far[..., 1] - F.CROWN[1]) > 60)
    deep = ndimage.distance_transform_edt(wood) * 2
    wood = at(np.where(wood, np.where(deep < 26, 1., .30), 0.), p, FAR)
    add(strew(FAR - 60, 13., np.clip(wood * step(1900, 1500, np.hypot(x, z)), 0, 1), 13, 1.3), [0, 2, 2, 3, 7, 7])
    fp, fk, fs = np.concatenate(fp), np.concatenate(fk), np.concatenate(fs)
    ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .4, fp[:, 1]])
    land.crowd('far_trees', ff, [['sprite']], [9000], fs * size_of[fk], 0., sprite=np.stack([fk % 4, fk // 4], 1), paint='far_trees', cell=256)
    say(len(fp), 'trees far')

    # ------------------------------------------------------------ the pieces
    def three(name, paint, offs, leaves=None, share=(.6, .3), grow=(1.25, 1.7)):
        one = made[name]
        for j, off in enumerate(offs):
            t2, v2, n2, c2 = thin_more(one['v'], one['n'], one['c'], one['t'], off)
            land.shape('%s_%d' % (name, j), v2, n2, t2, paint, c2, kind=True)
            if leaves and j < 1 + len(share):
                v3, n3, u3, c3, t3 = one['leaves'] if j == 0 else fewer_cards(one['leaves'], share[j - 1], grow[j - 1])
                land.shape('%s_l%d' % (name, j), v3, n3, t3, leaves, c3, u3, kind=True)
    hk = g.integers(0, 3, len(hp))
    for i in range(3):
        three('hedge%d' % i, 'hedge', (.05, .14, .24), 'thorn')
        j = hk == i
        land.crowd('hedge%d' % i, feet(hp[j], .10), [['hedge%d_%d' % (i, m), 'hedge%d_l%d' % (i, m)] for m in range(3)], [16, 48, 9000], 1., hy[j] + np.pi * (g.random(j.sum()) < .5), seed=70 + i, cell=32,
                   squash=g.uniform(.84, 1.18, j.sum()), rise=None)
    wk = g.integers(0, 2, len(wp))
    land.picture('wall.png', kept('wall_sheet', T.wall_sheet, SCANS[0], needs=(''.join(inspect.getsource(g) for g in (T.wall_sheet, T.wall_plan, T.cope_plan)),)), True)
    for i in range(2):
        for m in range(3):
            one = T.stone_wall(i, m)
            land.shape('wall%d_%d' % (i, m), one['v'], one['n'], one['t'], 'wall', one['c'], one['uv'], kind=True)
        j = wk == i
        land.crowd('wall%d' % i, feet(wp[j], .03), [['wall%d_%d' % (i, m)] for m in range(3)], [4, 30, 9000], 1., wy[j], seed=74 + i, cell=12, rise=slope(wp[j], wy[j]))
    # haycocks in rows on the flat by the water
    a_ = np.array([np.cos(.22), np.sin(.22)])
    cp = np.array([a_ * i * 15.5 + np.array([-a_[1], a_[0]]) * j * 17 + [96, -34] for i in range(-7, 12) for j in range(-3, 4)]) + g.normal(0, 1.7, (19 * 7, 2))
    cp = cp[np.abs(cp).max(1) < NEAR / 2 - 6]
    m = lambda c, a: a[np.clip(((c[:, 1] / NEAR + .5) * 1024).astype(int), 0, 1023), np.clip(((c[:, 0] / NEAR + .5) * 1024).astype(int), 0, 1023)]
    cp = cp[(m(cp, hand) == 2) & (line_far(cp, F.E2)[0] > 5) & (line_far(cp, F.LANE)[0] > 7) & (line_far(cp, F.BROOK)[0] > 11) & (g.random(len(cp)) < .84)]
    ck = g.integers(0, 2, len(cp))
    for i in range(2):
        three('cock%d' % i, 'hay', (.025, .07, .16), 'wisps', (.5,), (1.3,))
        j = ck == i
        land.crowd('cock%d' % i, feet(cp[j], .06), [['cock%d_0' % i, 'cock%d_l0' % i], ['cock%d_1' % i, 'cock%d_l1' % i], ['cock%d_2' % i]], [24, 60, 9000], g.uniform(.86, 1.14, j.sum()), seed=76 + i, cell=40)
    # gates of woven hazel in the gaps, one left leaning on the wall
    three('hurdle', 'hazel', (.004, .02))
    gate = np.array([[-140., 54., 0.], [92., 22., 0.]])
    for r_, l in zip(gate, (F.E1, F.E2)):
        i = int(np.hypot(*(l - r_[:2]).T).argmin())
        o = unit(l[i + 2] - l[i - 2])
        r_[:2], r_[2] = l[i], np.arctan2(-o[1], o[0])
    gp, gy = [], []
    for r_ in gate:
        e = np.array([np.cos(r_[2]), -np.sin(r_[2])])
        for k_ in (-1, 0, 1):
            gp.append(r_[:2] + e * k_ * 1.95), gy.append(r_[2] + g.normal(0, .05))
    gp, gy = np.array(gp), np.array(gy)
    land.crowd('hurdle', feet(gp, -.02), [['hurdle_0'], ['hurdle_1']], [22, 200], 1., gy, seed=79, cell=24, rise=slope(gp, gy))
    # flat stones over the brook beside the ford
    i = int(np.hypot(*(F.BROOK - F.FORD).T).argmin()) + 3
    o = unit(F.BROOK[i + 1] - F.BROOK[i - 1])
    three('slabs', 'laid', (.015, .05, .12))
    where = F.BROOK[i]
    land.crowd('slabs', np.array([[where[0], .20, where[1]]]), [['slabs_%d' % m] for m in range(3)], [20, 60, 9000], 1.1, np.arctan2(-o[0], -o[1]) , luck=np.array([[.3, .5]]), cell=24)
    land.told['spots']['slabs'] = [float(where[0]), .8, float(where[1])]
    # stones: in the brook, at the foot of the wall, by the oak
    for i in range(3):
        three('stone%d' % i, 'boulder', (.02, .09))
    sm = .30 * step(wide + 1.0, wide - .1, dr) * step(wide - 1.6, wide - .6, dr) + .12 * step(wide - .6, wide - 1.3, dr) + .10 * step(3.0, 3.5, d) * step(4.6, 3.9, d)
    st = strew(NEAR - 20, 1.3, np.clip(sm, 0, 1), 14, .9)
    st = np.concatenate([st, F.OAK + np.array([[4.6, 3.2], [-5.2, 1.4], [-3.9, 4.8], [2.2, -5.6]])])
    st = st[(line_far(st, F.LANE)[0] > 2.7) & ((line_far(st, F.LANE)[0] > 9) | (line_far(st, F.BROOK)[0] < 9)) & (np.hypot(*(st - F.FORD).T) > 4.2) & (np.hypot(*(st - where).T) > 3.2)]
    sk, ss = g.choice(3, len(st)), g.uniform(.16, .52, len(st)) ** 1.0
    ss[-4:] = (.72, .55, .62, .5)
    for i in range(3):
        j = sk == i
        land.crowd('stone%d' % i, feet(st[j], .05), [['stone%d_0' % i], ['stone%d_1' % i]], [10, 80], ss[j], seed=80 + i, cell=32)
    say('things', len(hp), 'hedges', len(wp), 'walls', len(cp), 'haycocks', len(st), 'stones')

    # ------------------------------------------------------------ standing crops: a closed body with the ears over it
    v_, n_, t_, c_ = [], [], [], []
    k0 = 0
    tall_n = np.zeros((1024, 1024))
    from skimage import measure
    for crop, high in F.TALL.items():
        mask = ndimage.binary_opening(w_n == crop, iterations=2)
        tall_n[mask] = high
        mask = ndimage.binary_erosion(mask)                    # single stalks stand before it
        lab, many = ndimage.label(mask)
        for i in range(1, many + 1):
            one = lab == i
            if one.sum() < 160:
                continue
            soft = ndimage.gaussian_filter(np.pad(one, 1).astype(float), 1.2)
            edge = []
            for c in measure.find_contours(soft, .5):
                if len(c) < 20:
                    continue
                c = (c[:, ::-1] - 1 + .5) / 1024 * NEAR - NEAR / 2
                run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
                close = np.interp(run, run, np.clip(line_far(c, F.LANE)[0], 0, 200))
                want = [0.]
                while want[-1] < run[-1] - 1.2:
                    want.append(want[-1] + np.clip(1.4 + .05 * np.interp(want[-1], run, close), 1.4, 9))
                m_ = np.array(want[:-1] if len(want) > 4 else want)
                edge.append(np.stack([np.interp(m_, run, c[:, 0]), np.interp(m_, run, c[:, 1])], 1))
            if not edge:
                continue
            rim_ = np.concatenate(edge)
            deep_ = ndimage.distance_transform_edt(one) / 2
            inner = strew(NEAR, 5.5 + np.clip(d - 25, 0, 90) * .10, up(np.where(deep_ > 3.0, 1., 0.), 0), 5, 3.)
            pts = np.concatenate([rim_, inner])
            tri = Delaunay(pts).simplices
            mid = pts[tri].mean(1)
            ij = np.clip(((mid / NEAR + .5) * 1024).astype(int), 0, 1023)
            tri = tri[one[ij[:, 1], ij[:, 0]]]
            y = at(near, pts, NEAR)
            vv = np.column_stack([pts[:, 0], y + high * (1 + .10 * noise(pts, 9, 91, 2)), pts[:, 1]])
            up_ = np.cross(vv[tri[:, 1]] - vv[tri[:, 0]], vv[tri[:, 2]] - vv[tri[:, 0]])[:, 1] < 0
            tri[up_] = tri[up_][:, ::-1]
            e_ = 1.
            nn = unit(np.stack([-(at(near, pts + [e_, 0], NEAR) - at(near, pts - [e_, 0], NEAR)) / 2 / e_, np.ones(len(pts)), -(at(near, pts + [0, e_], NEAR) - at(near, pts - [0, e_], NEAR)) / 2 / e_], 1))
            v_.append(vv), n_.append(nn), t_.append(tri + k0)
            c_.append(np.tile([crop / 255, 1., 0, 1.], (len(vv), 1)))
            k0 += len(vv)
            a0 = 0
            for ee in edge:                                    # its sides, down to the ground
                m_ = len(ee)
                y_ = at(near, ee, NEAR)
                next_ = np.roll(ee, -1, 0)
                out = unit(np.stack([(next_ - ee)[:, 1], -(next_ - ee)[:, 0]], 1))
                probe = np.clip((((ee + next_) / 2 + out * 1.2) / NEAR + .5) * 1024, 0, 1023).astype(int)
                if one[probe[:, 1], probe[:, 0]].mean() > .5:
                    out = -out
                topv = vv[a0:a0 + m_]
                lowv = np.column_stack([ee[:, 0], y_ - .12, ee[:, 1]])
                nv = np.column_stack([out[:, 0], .35 * np.ones(m_), out[:, 1]])
                idx = np.arange(m_)
                nx = (idx + 1) % m_
                tr = np.concatenate([np.stack([idx, idx + m_, nx], 1), np.stack([nx, idx + m_, nx + m_], 1)])
                vs = np.concatenate([topv, lowv])
                w0 = np.cross(vs[tr[:, 1]] - vs[tr[:, 0]], vs[tr[:, 2]] - vs[tr[:, 0]])
                if (w0 * np.concatenate([nv, nv])[tr[:, 0]]).sum() < 0:
                    tr = tr[:, ::-1]
                v_.append(vs), n_.append(unit(np.concatenate([nv, nv]))), t_.append(tr + k0)
                c_.append(np.concatenate([np.tile([crop / 255, 1., 1, 1.], (m_, 1)), np.tile([crop / 255, 0., 1, 1.], (m_, 1))]))
                k0 += 2 * m_
                a0 += m_
    v_, n_, t_, c_ = np.concatenate(v_), np.concatenate(n_), np.concatenate(t_), np.concatenate(c_)
    c = ((v_[t_][:, :, [0, 2]].mean(1) / NEAR + .5) * 5).astype(int).clip(0, 4)
    total = 0
    for i in range(25):
        mine = t_[(c[:, 0] + c[:, 1] * 5) == i]
        if len(mine):
            u_, back = np.unique(mine, return_inverse=True)
            land.shape('crop_%d' % i, v_[u_], n_[u_], back.reshape(-1, 3), 'crop', c_[u_])
            total += len(mine)
    say('crops', total)

    # ------------------------------------------------------------ hedges far away: soft dark ribbons
    v_, n_, t_, c_, k0 = [], [], [], [], 0
    out_l = [l for l in lines]
    for l in (F.E1, F.E2, F.E3):
        for a_ in (l[l[:, 0] < -NEAR / 2 + 2], l[l[:, 0] > NEAR / 2 - 2]):
            if len(a_) > 4:
                out_l.append(a_[::5])
    for l in out_l:
        c = l[::2] if len(l) > 5 else l
        bad = (np.abs(c).max(1) < NEAR / 2 - 1) | (np.hypot(*c.T) > 1250) | (what_far(c) == F.WOOD) | (in_hand(c) & (np.abs(c).max(1) < NEAR / 2 + 40)) | (line_far(c, F.BROOK)[0] < 9) | (np.hypot(*(c - F.CROWN).T) < 105)
        for piece in np.split(np.arange(len(c)), np.nonzero(bad)[0]):
            piece = piece[~bad[piece]]
            if len(piece) < 2:
                continue
            cc = c[piece]
            a_ = unit(np.gradient(cc, axis=0))
            o = np.stack([-a_[:, 1], a_[:, 0]], 1)
            y = at(far, cc, FAR)
            tall = 2.3 + 1.0 * noise(cc, 26, 92, 2)
            rows = []
            for w0, h0 in ((-1.5, -.4), (-1.2, .8), (0, 1.02), (1.2, .8), (1.5, -.4)):
                rows.append(np.column_stack([cc[:, 0] + o[:, 0] * w0, y + np.where(h0 < 0, h0, tall * h0), cc[:, 1] + o[:, 1] * w0]))
            nr = [np.column_stack([o[:, 0] * s0, 0 * y + u0, o[:, 1] * s0]) for s0, u0 in ((-1, .1), (-.8, .5), (0, 1), (.8, .5), (1, .1))]
            m_ = len(cc)
            v_.append(np.concatenate(rows)), n_.append(unit(np.concatenate(nr)))
            c_.append(np.concatenate([np.tile([a0, 0, 0, b0], (m_, 1)) for a0, b0 in ((.45, 0), (.85, .01), (1, .02), (.85, .01), (.45, 0))]))
            idx = np.arange(m_ - 1)
            tr = np.concatenate([np.concatenate([np.stack([idx + r_ * m_, idx + 1 + r_ * m_, idx + (r_ + 1) * m_], 1), np.stack([idx + 1 + r_ * m_, idx + 1 + (r_ + 1) * m_, idx + (r_ + 1) * m_], 1)]) for r_ in range(4)])
            vs, ns = v_[-1], n_[-1]
            if (np.cross(vs[tr[:, 1]] - vs[tr[:, 0]], vs[tr[:, 2]] - vs[tr[:, 0]]) * ns[tr].mean(1)).sum() < 0:
                tr = tr[:, ::-1]
            t_.append(tr + k0)
            k0 += len(vs)
    v_, n_, t_, c_ = np.concatenate(v_), np.concatenate(n_), np.concatenate(t_), np.concatenate(c_)
    c = ((v_[t_][:, :, [0, 2]].mean(1) / 2600 + .5) * 5).astype(int).clip(0, 4)
    for i in range(25):
        mine = t_[(c[:, 0] + c[:, 1] * 5) == i]
        if len(mine):
            u_, back = np.unique(mine, return_inverse=True)
            land.shape('row_%d' % i, v_[u_], n_[u_], back.reshape(-1, 3), 'far_hedge', c_[u_])
    say('far hedges', len(t_))

    # ------------------------------------------------------------ the brook
    line = F.BROOK[np.abs(F.BROOK[:, 0]) < 1300]
    a_ = unit(np.gradient(line, axis=0))
    o = np.stack([-a_[:, 1], a_[:, 0]], 1)
    wild = noise(np.stack([np.arange(len(line)) * 3., np.zeros(len(line))], -1), 22, 48, 3)
    by_ford = np.exp(-(np.linalg.norm(line - F.FORD, axis=1) / 5.) ** 2)
    keep = np.nonzero((np.abs(line).max(1) < 300) | (np.arange(len(line)) % 4 == 0))[0]
    rv, rn, ru, rc = [], [], [], []
    half = np.where(np.abs(line).max(1) < NEAR / 2, 3.3, 6.5) + 3.0 * by_ford
    for i in keep:
        for u in (-1., -.55, 0, .55, 1.):
            q_ = line[i] + o[i] * u * half[i]
            rv.append([q_[0], 0., q_[1]])
            rn.append([o[i, 0], 0, o[i, 1]])                   # which way is across: the shader looks for the bank's picture in the water there
            ru.append([u * half[i], i * 3.])
            rc.append([np.clip(1 - abs(u) * half[i] / 2.3, 0, 1) * (1 - .8 * by_ford[i]), np.clip(.02 + .34 * wild[i] + .40 * by_ford[i], 0, .6), .5 * (np.abs(line[i]).max() < NEAR / 2) + .5 * by_ford[i], 1])
    m_ = 5
    i = np.arange((len(keep) - 1) * m_).reshape(-1, m_)[:, :-1].ravel()
    rt = np.concatenate([np.stack([i, i + 1, i + m_ + 1], 1), np.stack([i, i + m_ + 1, i + m_], 1)])
    rv = np.array(rv)
    if np.cross(rv[rt[:, 1]] - rv[rt[:, 0]], rv[rt[:, 2]] - rv[rt[:, 0]])[:, 1].sum() < 0:
        rt = rt[:, ::-1]
    land.shape('brook', rv, np.array(rn), rt, 'brook', np.array(rc), np.array(ru))

    # ------------------------------------------------------------ shade, pictures, and write it all
    top_near = near + up(tall_n, 0) * .92
    stamp(top_near, near, NEAR, hp, np.full(len(hp), 1.75), np.full(len(hp), 3.3))
    stamp(top_near, near, NEAR, wp, np.full(len(wp), 1.02), np.full(len(wp), 2.0))
    stamp(top_near, near, NEAR, cp, np.full(len(cp), 1.35), np.full(len(cp), 2.6))
    big = hero[:, 3] * size_of[ht]
    full = np.array([.90, .90, .84, .52, .52, .95, 1.6])[ht]
    litter = near * 0 - 5
    stamp(litter, near * 0, NEAR, hero[:, :2], np.ones(len(hero)), big * full * .8)
    stamp(litter, near * 0, NEAR, hp, np.ones(len(hp)), np.full(len(hp), 3.6))
    lies_near[..., 3] = np.clip(litter, 0, 1) * (.55 + .7 * noise(q, 4, 62, 3)) * step(1.2, 2., d) * step(wide + .5, wide + 2, dr)
    stamp(top_near, near, NEAR, hero[:, :2], big * np.where(ht == 6, .93, .95), big * full)
    top_far = far.copy()
    stamp(top_far, far, FAR, fp, fs * size_of[fk] * .85, np.where(fk == 7, 30., 13.))
    dist = np.maximum(np.hypot(x - 30, z - 90) - 60, 40)
    tol = np.clip(.03 + .0065 * np.maximum(d - 3, 0), .03, .5)
    tol = np.where(dr < wide + 4, np.minimum(tol, .07), tol)
    land.ground(far, near, .0060 * dist + np.where(np.hypot(x, z) > 1500, 4, 0), tol)
    say('triangles', land.tris['near'], land.tris['far'])
    land.pictures(far, near, np.zeros((N, N, 4)), lies_near, top_far, top_near)
    say('shade')
    kept_clouds(land)
    land.told['line'] = np.round(np.column_stack([F.LANE[:, 0], at(near, F.LANE, NEAR), F.LANE[:, 1]]), 2).tolist()
    land.told['spots'].update(oak=[*np.round(F.OAK, 2).tolist()[:1], round(float(at(near, F.OAK[None], NEAR)[0]), 2), float(F.OAK[1])], ford=[float(F.FORD[0]), .1, float(F.FORD[1])])
    land.save(near)
    say('done')


@numba.njit(parallel=True, cache=True, fastmath=True)
def _heaps(w, h, balls, first, box, wob):
    """what one sees in every direction of heaps that are made of balls and flat below: to the right, up, how deep it lies, how much, which heap"""
    out = np.zeros((h, w, 5), np.float32)
    for i in numba.prange(h):
        up0 = (1 - (i + .5) / h) * np.pi / 2
        for j in range(w):
            az0 = (j + .5) / w * 2 * np.pi
            for c in range(len(box)):                          # the nearest one first
                far, mid, wide, lo, hi, base, tall = box[c]
                da = (az0 - mid + 3 * np.pi) % (2 * np.pi) - np.pi
                if abs(da) > wide or up0 < lo or up0 > hi:
                    continue
                k = wob[(i * 3 + c * 97) % wob.shape[0], (j * 3 + c * 211) % wob.shape[1]]
                m = wob[(i + c * 31) % wob.shape[0], (j + c * 57) % wob.shape[1]]
                size = tall / far
                az = az0 + (k[0] * .03 + m[0] * .05) * size / max(np.cos(up0), .3)
                up = up0 + (k[1] * .02 + m[1] * .025) * size
                dx, dy, dz = np.cos(az) * np.cos(up), np.sin(up), np.sin(az) * np.cos(up)
                best, at = 1e9, -1
                under = base / max(dy, 1e-4)                   # where the look comes through the flat underside
                flat = False
                for b in range(first[c], first[c + 1]):
                    x, y, z, r = balls[b, 0], balls[b, 1], balls[b, 2], balls[b, 3]
                    t = x * dx + y * dy + z * dz
                    q = r * r - (x * x + y * y + z * z - t * t)
                    if q <= 0:
                        continue
                    q = np.sqrt(q)
                    if t - q > under:
                        if t - q < best:
                            best, at, flat = t - q, b, False
                    elif t + q > under and under < best:
                        best, at, flat = under, b, True
                if at < 0:
                    continue
                px, py, pz = dx * best, dy * best, dz * best
                if flat:
                    nx, ny, nz, deep = 0., -1., 0., 1.
                else:
                    nx, ny, nz = 0., 0., 0.
                    for (l, g) in ((0, .55), (4, .65), (8, .45)):      # its own small ball, the bigger one it sits on, the whole heap
                        ox, oy, oz = px - balls[at, l], py - balls[at, l + 1], pz - balls[at, l + 2]
                        s = g / (np.sqrt(ox * ox + oy * oy + oz * oz) + 1e-6)
                        nx, ny, nz = nx + ox * s, ny + oy * s, nz + oz * s
                    deep = min(max(1.05 - (py - base) / tall * 1.5, 0.), 1.)
                s = 1 / (np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6)
                nx, ny, nz = nx * s, ny * s, nz * s
                out[i, j, 0] = -np.sin(az) * nx + np.cos(az) * nz
                out[i, j, 1] = -np.cos(az) * np.sin(up) * nx + np.cos(up) * ny - np.sin(az) * np.sin(up) * nz
                out[i, j, 2] = deep
                out[i, j, 3] = 1.
                out[i, j, 4] = c + 1
                break
    return out


def heaps(seed=7, base=900., wide=2048, many=170, near=2900., out=21000.):
    """the fair-weather clouds of a summer noon: broad heaps like cauliflowers, all of them flat below at the same height, with much blue between them.
    Never a single ball on a neck (a head), never two dark hollows in a light one (a face), never a smooth cone (a hood)"""
    g = np.random.default_rng(seed)
    who = []
    for _ in range(9000):
        r, a = np.sqrt(g.uniform(near ** 2, out ** 2)), g.uniform(0, 2 * np.pi)
        size = g.uniform(700, 1750) * (1 if g.random() < .7 else .45)
        x, z = r * np.cos(a), r * np.sin(a)
        if len(who) == many or size > r * .46 or any(np.hypot(x - q[0], z - q[1]) < 1.12 * (size + q[2]) for q in who):
            continue
        # no heap stands straight over another one: a broad one on a stalk is a mushroom of smoke, a small one on top of others a head
        if r > 9500 or all(np.hypot(q[0], q[1]) > 9500 or np.abs((a - np.arctan2(q[1], q[0]) + 3 * np.pi) % (2 * np.pi) - np.pi) > .98 * (size / r + q[2] / np.hypot(q[0], q[1])) for q in who):
            who.append((x, z, size))
    who.sort(key=lambda q: np.hypot(q[0], q[1]) - q[2])
    balls, first, box = [], [0], []
    for x, z, size in who:
        turn, slim = g.uniform(0, np.pi), g.uniform(.5, .8)
        tall = size * g.uniform(.40, .66)
        mine = []
        for k in range(24):
            rho, a = .84 * np.sqrt((k + .5) / 24), k * 2.4 + g.uniform(-.4, .4)
            r = size * g.uniform(.19, .32) * (1 - .38 * rho)
            u, v = size * rho * np.cos(a), size * rho * slim * np.sin(a)
            c = np.array([x + u * np.cos(turn) - v * np.sin(turn), base + r * .2 + tall * .75 * (1 - rho ** 2) * g.uniform(.25, 1.), z + u * np.sin(turn) + v * np.cos(turn)])
            whole = (x, base + tall * .2, z)
            mine.append((*c, r, *c, r, *whole))
            for _ in range(11):
                o = g.normal(size=3)
                o[1] = abs(o[1]) * .9
                o /= np.linalg.norm(o)
                mine.append((*(c + o * r * .80), r * g.uniform(.28, .46), *c, r, *whole))
        balls += mine
        first.append(len(balls))
        m = np.array(mine)
        far = np.hypot(x, z)
        top = (m[:, 1] + m[:, 3]).max()
        box.append((far, np.arctan2(z, x) % (2 * np.pi), 1.35 * size / max(far - size, 300), np.arctan2(base, far + 1.4 * size) - .02, np.arctan2(top, max(far - 1.3 * size, 200)) + .05, base, top - base))
    n = 512
    wob = np.stack([_round(n, i, g) for i in range(2)], -1)
    p = _heaps(wide * 2, wide // 2, np.array(balls), np.array(first), np.array(box), wob).astype(float)
    a = p[..., 3:4]
    q = np.concatenate([p[..., :3] * a, a], -1)
    q = (q[::2, ::2] + q[1::2, ::2] + q[::2, 1::2] + q[1::2, 1::2]) / 4
    soft = ndimage.gaussian_filter(q, (1.1, 1.1, 0), mode=('nearest', 'wrap', 'nearest'))
    n = soft[..., :3] / np.maximum(soft[..., 3:], 1e-3)
    n[..., :2] += g.normal(0, .05, n.shape[:2] + (2,))         # its steps of light end in dots and not in lines like on a map
    a = np.floor(np.clip((soft[..., 3] - .22) / .5, 0, 1) * 4 + .5) / 4
    n[..., 2] *= step(.0, 1., ndimage.gaussian_filter(a, 5, mode=('nearest', 'wrap'))) * .9         # thin at its rim, there the sun comes through
    out_ = np.dstack([np.clip(n[..., :2] * .5 + .5, 0, 1), np.clip(n[..., 2], 0, 1), a])
    return (out_ * 255 + .5).astype(np.uint8)


def _round(n, i, g):
    """noise that goes on over its edges, about -1 to 1"""
    out = np.zeros((n, n))
    for s, k in ((26, 1.), (11, .6), (5, .35)):
        q = ndimage.gaussian_filter(g.normal(size=(n, n)), s, mode='wrap')
        out += k * q / q.std()
    return out / 1.6


def kept_clouds(land):
    Image.fromarray(kept('heaps', lambda _: heaps(), inspect.getsource(heaps) + inspect.getsource(_round) + inspect.getsource(_heaps), needs=()), 'RGBA').save(land.file('puffs.png'))
    land.png_import('puffs.png')
    clouds.horizon(land.file('horizon.png'), [(.94, .030, 5, .1), (.80, .020, 7, .1)], 25, 9.)
    land.png_import('horizon.png')


if __name__ == '__main__':
    main()

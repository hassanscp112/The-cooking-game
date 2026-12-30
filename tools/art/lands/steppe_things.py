"""What stands and grows on the steppe: granite the wind has worn into heaps of cushions, one elm that leans away from it, tufts of grass, bushes, and the river."""
import functools
import os
import pickle

import numpy as np
from numba import njit
from PIL import Image
from scipy import ndimage, spatial

import landkit as kit
from landkit import CELL_NEAR, FAR, N, NEAR, at, carve, noise, nooks, smin, smax, step, strew, table, thin_more, unit
from plants import Cards, Sheet, _line, bare_shrub, leaf_clump, seg, side_of

WAY = [(40, 270), (30, 214), (8, 166), (-6, 126), (0, 88), (30, 58), (76, 40), (122, 22), (152, -8), (146, -42), (108, -66), (54, -82), (0, -98), (-56, -116), (-104, -138), (-122, -168), (-98, -194), (-52, -204), (-44, -236), (-58, -270)]
SCANS = '/mnt/project-files/cc0/scans'


@njit(cache=True)
def _lay(h, t):
    n = h.shape[0]
    for k in range(len(t)):
        ax, ay, az, bx, by, bz, cx, cy, cz = t[k, 0, 0], t[k, 0, 1], t[k, 0, 2], t[k, 1, 0], t[k, 1, 1], t[k, 1, 2], t[k, 2, 0], t[k, 2, 1], t[k, 2, 2]
        det = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
        if abs(det) < 1e-9:
            continue
        for i in range(max(int(np.ceil(min(az, bz, cz) - 1e-4)), 0), min(int(np.floor(max(az, bz, cz) + 1e-4)), n - 1) + 1):
            for j in range(max(int(np.ceil(min(ax, bx, cx) - 1e-4)), 0), min(int(np.floor(max(ax, bx, cx) + 1e-4)), n - 1) + 1):
                u = ((bz - cz) * (j - cx) + (cx - bx) * (i - cz)) / det
                v = ((cz - az) * (j - cx) + (ax - cx) * (i - cz)) / det
                if u > -1e-4 and v > -1e-4 and u + v < 1.0001:
                    h[i, j] = u * ay + v * by + (1 - u - v) * cy


def lay(near, tris):
    """the near table of heights as the triangles (k, 3, 3) of its mesh lie"""
    out, t = near.astype(np.float64).copy(), tris.astype(np.float64).copy()
    t[..., [0, 2]] = (t[..., [0, 2]] / NEAR + .5) * (N - 1)
    _lay(out, t)
    return out


def kept(f):
    """shapes that hang on nothing else than their own words are made once: the next build takes them out of /tmp"""
    @functools.wraps(f)
    def g(land):
        told = open(__file__).read().split('# ---')            # its own chapter, and what every chapter uses
        told = told[0] + next(c for c in told if 'def %s(' % f.__name__ in c)
        note = '/tmp/lands_steppe_%s.pkl' % f.__name__
        if os.path.exists(note):
            old = pickle.load(open(note, 'rb'))
            if old[0] == told:
                for name, a, k in old[1]:
                    getattr(land, name)(*a, **k)
                return old[2]
        said = []

        class Ear:
            def __getattr__(self, name):
                def call(*a, **k):
                    said.append((name, a, k))
                    return getattr(land, name)(*a, **k)
                return call
        out = f(Ear())
        pickle.dump((told, said, out), open(note, 'wb'))
        return out
    return g


# ------------------------------------------------------------ granite
def cushions(seed, half, tall, layer=1.75, split=4.2):
    """a heap of worn granite: wide layers that lie on each other like cushions, with a few clefts from top to bottom. Always wider than high, and torn at its edge:
    it must never look like a figure or like a wall somebody has built"""
    g = np.random.default_rng(seed)
    lumps = []
    for i in range(6):                                         # the whole mass: some flat heaps that run into each other
        a, r = g.random() * 6.28, g.uniform(.0, .62)
        w = g.uniform(.42, .66) * (1 - .25 * r)
        lumps.append((np.array([np.cos(a) * r * half[0], 0, np.sin(a) * r * half[1]]), np.array([half[0] * w, tall * g.uniform(.50, 1.) * (1.12 - .75 * r), half[1] * w])))
    lumps[0] = (np.zeros(3), np.array([half[0] * .62, tall, half[1] * .60]))
    roof = tall * .86                                          # flat on top: a small last cushion up there would look like a hat
    yaw = g.random() * 3.14
    c, s = np.cos(yaw), np.sin(yaw)

    def f(p):
        w = 1.15 * np.stack([noise(p, 4.2, seed + i, 2) for i in range(3)], -1)
        o = np.full(p.shape[:-1], 99.)
        for m, r in lumps:
            k = np.linalg.norm((p - m + w * .6) / r, axis=-1)
            o = smin(o, (k - 1) * r.min(), .5)
        y = p[..., 1] + .75 * noise(p * [1, .25, 1], 8.5, seed + 5, 2) + .13 * p[..., 0] * np.sin(seed)
        l = y / layer + .52 * np.sin(y * 1.15 + seed)           # layers of different height
        row = np.floor(l + .5)
        e = np.clip(np.abs(l - row) * 2, 0, 1)                  # 0 in the middle of a layer, 1 at the seam between two
        o = o + .52 * layer * (1 - (1 - e ** 3.2) ** (1 / 3.2)) * (.12 + .88 * step(-.30, .30, noise(p * [1, .3, 1], 4.4, seed + 6, 2)))      # each a cushion of its own
        o = o + 1.35 * noise(np.stack([p[..., 0], row * 23.7, p[..., 2]], -1), 5.2, seed + 4, 2)      # that stands out here and back there
        a, b = p[..., 0] * c + p[..., 2] * s + 1.1 * w[..., 0], -p[..., 0] * s + p[..., 2] * c + 1.1 * w[..., 2]
        qa = a / split + .37 * np.sin(row * 2.3 + seed)       # clefts: other ones in each layer, and the short ones end at the long ones, so no two ever cross
        qb = b / (split * 1.35) + .41 * np.sin(np.floor(qa) * 2.6 + row * 1.9 + seed)
        for q, m in ((qa, split), (qb, split * 1.35)):
            o = o + .55 * np.exp(-((np.abs(q - np.round(q)) * m) / .20) ** 2) * step(.06, .36, noise(p * [1, .4, 1], 4.2, seed + 7, 2))
        o = o + .07 * noise(p, .9, seed + 8, 3) + .02 * noise(p, .28, seed + 9, 2)
        o = smax(o, p[..., 1] - roof - .9 * noise(p * [1, 0, 1], 5.5, seed + 3, 2), .5)
        return np.maximum(o, -1.2 - p[..., 1])
    return f


def _colours(f, v, n, seed, green=.0):
    """how open it lies, lichen on what looks at the sky and away from the noon sun, and turf round its foot"""
    lichen = step(.05, .55, .55 * n[:, 1] + .35 * n[:, 2] + .9 * noise(v, 1.5, seed + 11, 3) - .34)
    return np.stack([.40 + .60 * nooks(f, v, n, 1.5, 5), lichen * .85, green * step(.5, -.2, v[:, 1]), np.ones(len(v))], 1)


BIG = (-30., 74.)


@kept
def tor_shapes(land):
    """four heaps in up to three finenesses. Gives how high each is over its own ground, every half metre"""
    f = cushions(411, (10.5, 7.5), 6.9)
    v, n, t = carve(f, (-14, -1.2, -11), (14, 10, 11), .20, 0)
    c = _colours(f, v, n, 411)
    lods = []
    for off in (.035, .11, .34):
        t1, v1, n1, c1 = thin_more(v, n, c, t.astype(np.uint32), off)
        print('tor', off, len(t1))
        lods.append((v1, n1, t1, c1))
    grid = np.arange(-14, 14.01, .5)
    gx, gz = np.meshgrid(grid, grid)
    ys = np.arange(-1, 10, .25)
    vol = f(np.stack(np.broadcast_arrays(gx[..., None], ys, gz[..., None]), -1)) < 0
    top = np.where(vol.any(-1), ys[len(ys) - 1 - np.argmax(vol[..., ::-1], -1)] + .2, 0.)
    shapes = [(lods, top)]
    for i, (seed, half, tall, layer) in enumerate(((421, (6.5, 4.6), 4.2, 1.35), (431, (4.4, 3.8), 2.4, 1.15), (441, (1.7, 1.3), 1.05, .95))):
        f = cushions(seed, half, tall, layer, 3.1)
        big = i < 2
        v, n, t = carve(f, (-9, -1.2, -8) if big else (-2.7, -.8, -2.4), (9, 7, 8) if big else (2.7, 1.8, 2.4), .15 if big else .075, 0)
        c = _colours(f, v, n, seed)
        them = []
        for off in ((.04, .12, .34) if big else (.022, .07)):
            t1, v1, n1, c1 = thin_more(v, n, c, t.astype(np.uint32), off)
            them.append((v1, n1, t1, c1))
        print('stone', i, [len(k[2]) for k in them])
        vol = f(np.stack(np.broadcast_arrays(gx[..., None], ys, gz[..., None]), -1)) < 0
        shapes.append((them, np.where(vol.any(-1), ys[len(ys) - 1 - np.argmax(vol[..., ::-1], -1)] + .15, 0.)))
    for k, (them, _) in enumerate(shapes):
        for j, (v1, n1, t1, c1) in enumerate(them):
            land.shape('tor%d_%d' % (k, j), v1, n1, t1, 'granite', c1, kind=True)
    return [(len(them), top) for them, top in shapes]


def tors(land, near, far, red):
    """the heap by the way and the ones on the far crests. Gives where they stand, how high the ground is with them, and where they leave no room for grass"""
    shapes = tor_shapes(land)
    q = table(NEAR)
    tops = np.zeros((N, N)) - 1e3
    lift = np.zeros((N, N))
    stones = []                                                # (which shape, x, z, size, yaw)

    way = kit.curve(WAY, 1.)

    def put(which, xx, zz, size, yaw):
        if which == 3 and np.hypot(way[:, 0] - xx, way[:, 1] - zz).min() < 3.4 + 1.7 * size:
            return                                             # not on the way, and no shade of it there either
        stones.append((which, xx, zz, size, yaw))
        cz, cx = np.cos(yaw), np.sin(yaw)
        r = 14 * size
        i0, i1 = [int(np.clip((k + NEAR / 2) / CELL_NEAR, 0, N - 1)) for k in (zz - r, zz + r)]
        j0, j1 = [int(np.clip((k + NEAR / 2) / CELL_NEAR, 0, N - 1)) for k in (xx - r, xx + r)]
        if i1 <= i0 or j1 <= j0:
            return
        px, pz = q[i0:i1, j0:j1, 0] - xx, q[i0:i1, j0:j1, 1] - zz
        lx, lz = (px * cz - pz * cx) / size, (px * cx + pz * cz) / size
        m = ndimage.map_coordinates(shapes[which][1], [(lz + 14) / .5, (lx + 14) / .5], order=1, mode='nearest') * size
        base = float(at(near, np.array([[xx, zz]]), NEAR)[0]) - .25 * size
        tops[i0:i1, j0:j1] = np.where(m > .1, np.maximum(tops[i0:i1, j0:j1], base + m), tops[i0:i1, j0:j1])
        lift[i0:i1, j0:j1] = np.maximum(lift[i0:i1, j0:j1], step(-.2, .5, m))
    put(0, *BIG, 1., 0.)
    for a in ((1, -47., 63., .8, 1.1), (2, -17.5, 83.5, .8, 2.), (1, 71., 70., .62, .4), (2, 82., 62., .9, 2.8), (1, -122, 34, 1.15, 2.2), (2, -108, 45, 1.1, .3), (0, 176, 92, .9, 2.), (2, 158, 84, 1.3, 1.), (1, -176, 150, 1.1, .9), (2, 60, 178, .8, .3), (0, -96, 212, .7, 1.4)):
        put(*a)
    g = np.random.default_rng(17)
    for (xx, zz), r, m in (((-32., 76.), 17., 22), ((74., 67.), 9., 9), ((-118., 38.), 15., 12), ((172., 90.), 17., 12), ((-52, -178), 10, 7)):
        for _ in range(m):
            a, b = g.random() * 6.28, r * g.uniform(.55, 1.15)
            put(3, xx + np.cos(a) * b, zz + np.sin(a) * b * .8, g.uniform(.22, 1.) ** 1.3, g.random() * 6.28)
    for _ in range(46):
        put(3, *(g.uniform(-235, 235, 2)), g.uniform(.2, .75) ** 1.2, g.random() * 6.28)
    for k in range(4):
        mine = [s for s in stones if s[0] == k]
        xz = np.array([[s[1], s[2]] for s in mine])
        size = np.array([s[3] for s in mine])
        feet = np.column_stack([xz[:, 0], at(near, xz, NEAR) - .25 * size, xz[:, 1]])
        yaws = np.array([s[4] for s in mine])
        land.crowd('tor%d' % k, feet, [['tor%d_%d' % (k, j)] for j in range(shapes[k][0])], [26, 80, 9000] if k < 3 else [20, 160], size, -yaws, seed=60 + k, cell=48)
    land.told['stones'] = [[round(float(s[1]), 1), round(float(s[2]), 1), round([9.5, 6., 4., 1.5][s[0]] * float(s[3]), 1)] for s in stones if s[0] < 3 or s[3] > .45] + [[46., 84., .7]]      # what rolls goes round them
    # and on the crests far away, as dark crumbs against the sky
    crest = far - ndimage.gaussian_filter(far, 22)
    p = table(FAR)
    out = np.hypot(p[..., 0], p[..., 1])
    much = step(7, 15, crest) * step(45, 80, far) * (red < -40) * (np.maximum(np.abs(p[..., 0]), np.abs(p[..., 1])) > NEAR / 2 + 20) * .25
    xz = strew(FAR - 80, 58., much, 21, 1.3, over=FAR - 80)
    xz = np.concatenate([xz, [(-420, 190), (-300, -20), (380, 250), (-520, 520), (330, 640), (-150, 760), (700, 420)]])
    print(len(xz), 'far tors')
    which = g.integers(0, 3, len(xz))
    for k in range(3):
        m = which == k
        land.crowd('far_tor%d' % k, np.column_stack([xz[m, 0], at(far, xz[m], FAR) - .8, xz[m, 1]]), [['tor%d_2' % k]], [9000], g.uniform(1.1, 2.2, m.sum()), seed=70 + k, cell=512)
    return stones, np.where(tops > -900, tops, near), np.clip(ndimage.gaussian_filter(lift, 2.5) * 1.7, 0, 1)


# ------------------------------------------------------------ the elm
def elm(land, near):
    where = np.array([46., 84.])
    foot = np.array([[where[0], float(at(near, where[None], NEAR)[0]) - .05, where[1]]])
    tall, m = elm_shape(land)
    land.crowd('elm', foot, [['elm_0', 'elm_l0'], ['elm_1', 'elm_l1']], [60, 9000], 1., 0., luck=np.array([[.3, .5]]), seed=3)
    land.told['spots']['elm'] = foot[0].round(2).tolist()
    return dict(at=where + m[[0, 2]], tall=tall + .6, wide=8.4)


@kept
def elm_shape(land):
    """an old elm alone on the plain. The wind has always come from the same side: it leans, and its crown has grown away from it"""
    g = np.random.default_rng(77)
    go = np.array([.894, 0, .447])
    side = np.array([-.447, 0, .894])
    up = np.array([0, 1., 0])
    tall = 8.6
    bend = lambda k: go * (3.1 * k ** 1.7) + side * .5 * np.sin(k * 5.) + up * tall * k * (1 - .10 * k)
    sticks = []
    pts = [bend(k) for k in np.linspace(0, .52, 7)]
    pts[0] = pts[0] - up * .5
    fat = np.array([.66, .54, .47, .42, .38, .35, .31])
    for i in range(6):
        sticks.append((pts[i], pts[i + 1], fat[i], fat[i + 1]))
    for i in range(7):
        a = 2 * np.pi * (i + g.random() * .6) / 7
        r = g.uniform(1.1, 1.8)
        sticks.append((np.array([np.cos(a) * r, -.28, np.sin(a) * r]), np.array([np.cos(a) * .2, .55, np.sin(a) * .2]), .06, .30))
    heaps = []
    for i in range(24):                                        # leaves: flat clouds, close together downwind, few to windward
        y = 1 - 1.55 * (i + .5) / 24
        r = np.sqrt(max(1 - y * y, 0))
        a = i * 2.39996 + g.normal(0, .3)
        lee = np.cos(a)
        reach = 3.3 * (1 + .42 * lee)
        c = bend(.80) + go * lee * r * reach + side * np.sin(a) * r * 3.3 + up * (y * 1.95 + .26 * lee * r) + go * .25
        heaps.append((c, g.uniform(.95, 1.35) * (1 + .12 * lee)))
    for i in range(9):
        c, r = heaps[(i * 5 + 2) % 24]
        a = pts[3 + i % 4]
        b = a + (c - a) * .5 + up * g.uniform(-.1, .55) - go * .2
        m = b + (c - b) * .55 + g.normal(0, .18, 3)
        sticks += [(a, b, .22, .15), (b, m, .15, .09), (m, c, .09, .05)]
    for i in range(2):                                         # two dead boughs to windward
        a = pts[4 + i]
        b = a - go * g.uniform(.9, 1.3) + up * g.uniform(.5, .9) + side * (.8 * i - .5)
        sticks += [(a, b, .15, .09), (b, b - go * .7 + up * .25 + side * .3 * (-1) ** i, .09, .04)]

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            lo, hi = np.minimum(a, b) - .9, np.maximum(a, b) + .9
            m = ((p > lo) & (p < hi)).all(-1)
            if m.any():
                o[m] = smin(o[m], seg(p[m], a, b, ra, rb), .10)
        k = np.concatenate([p[..., :1], p[..., 1:2] * .22, p[..., 2:]], -1)
        return o + .055 * noise(k, .42, 78, 2, kind='lump')
    v, n, t = carve(f, (-3.2, -.45, -4.2), (7.4, tall + 1.6, 4.6), .095, 0)
    c = np.stack([.45 + .55 * step(.1, 1.2, v[:, 1]), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    ang = np.arctan2(v[:, 0] - np.interp(v[:, 1], [q[1] for q in pts], [q[0] for q in pts]), v[:, 2] - np.interp(v[:, 1], [q[1] for q in pts], [q[2] for q in pts]))
    uv = np.stack([ang / np.pi, v[:, 1] * .5], 1)
    sheet = Sheet(4, 2)
    for i in range(3):
        sheet.paste(i, 0, leaf_clump(SCANS, 'leaves_beech', 40 + i, many=62, sat=.42, bright=(.26, .62), tint=(.98, 1.02, .66), size=.155, spread=.40))
    sheet.cell(3, 0, bare_shrub((62, 52, 42), None, 8))
    olive = [(86, 90, 52), (72, 78, 46), (100, 102, 60), (60, 66, 40)]
    sheet.cell(0, 1, caragana(olive, (84, 66, 46)))
    sheet.cell(1, 1, caragana(olive[:3], (84, 66, 46), blossoms=[(176, 146, 66), (160, 130, 58)]))
    sheet.cell(2, 1, iris())
    pic = sheet.done()
    land.picture('plants.png', pic, True)
    boxes = [sheet.box(i, 0) for i in range(3)]
    k = Cards()
    mid = bend(.80)
    room = np.array([4.5, 2.25, 3.9])
    for c0, r in heaps:
        for j in range(17):
            y = 1 - 1.8 * (j + .5) / 17
            a = j * 2.39996 + g.random() * .6
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y, np.sin(a) * q])
            p = c0 + d * r * np.array([1.05, .52, 1.05]) * g.uniform(.5, 1.0)
            far_ = np.linalg.norm((p - mid) / room)
            p = mid + (p - mid) * min(1., 1. / far_)           # no twig hangs in the air beside the crown
            out = unit(d * .6 + (p - mid) / 9. + g.normal(0, .55, 3))      # they look every way: a crown of tiles would show its edges
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            s = g.uniform(.95, 1.40) * .5
            deep = np.clip(np.linalg.norm((p - mid) / room), 0, 1)
            k.add(p - w * s, e * s, w * s * 2, boxes[g.integers(3)], face=unit(d + (p - mid) / 5. + [0, .4, 0]), col=(np.clip(.20 + .62 * deep ** 1.6 + .30 * d[1], .14, 1), .5 + .4 * deep, 0, 1))
    lv, ln, luv, lc, lt = k.got()
    for j, off in enumerate((.018, .06)):
        t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, uv, c, t.astype(np.uint32), off, crumbs=True), v, n, c, uv)
        land.shape('elm_%d' % j, v1, n1, t1, 'bark', c1, u1, kind=True)
        print('elm', off, len(t1), len(lt))
    land.shape('elm_l0', lv, ln, lt, 'leaves', lc, luv, kind=True)
    from plants import fewer_cards
    fv, fn, fu, fc, ft = fewer_cards((lv, ln, luv, lc, lt), .42, 1.5)
    land.shape('elm_l1', fv, fn, ft, 'leaves', fc, fu, kind=True)
    return tall, bend(.8)


def caragana(tones, wood, blossoms=None):
    """a thorny low bush: many thin stems from one foot, small leaves close along them"""
    def draw(d, n, g):
        for i in range(17):
            a = g.normal(0, .52)
            p, v = np.array([n * (.5 + g.normal(0, .07)), n - 1.]), np.array([np.sin(a), -np.cos(a)])
            long = n * g.uniform(.45, .90)
            s = 0
            while s < long:
                q = p + v * 3
                _line(d, p, q, np.array(wood) * g.uniform(.7, 1.1), 1)
                if s > n * .12:
                    for _ in range(3):
                        t = np.array(tones[g.integers(len(tones))]) * (.62 + .55 * s / long)
                        w = q + g.normal(0, 3.0, 2)
                        d.ellipse([w[0] - 1.6, w[1] - 1.2, w[0] + 1.6, w[1] + 1.2], fill=tuple(int(k) for k in t) + (255,))
                    if blossoms and g.random() < .16:
                        w = q + g.normal(0, 3.4, 2)
                        d.ellipse([w[0] - 1.7, w[1] - 1.7, w[0] + 1.7, w[1] + 1.7], fill=blossoms[g.integers(len(blossoms))] + (255,))
                p, s = q, s + 3
                v = unit(v + g.normal(0, .09, 2) + [0, .012])
    return draw


def iris():
    """a stiff fan of narrow leaves with a few dusty violet blossoms, as round blots"""
    def draw(d, n, g):
        for i in range(30):
            a = g.normal(0, .40)
            h = n * g.uniform(.5, .92)
            x = n * (.5 + g.normal(0, .07))
            tip = np.array([x + np.sin(a) * h, n - h * np.cos(a)])
            mid = np.array([x + np.sin(a) * h * .42, n - h * .55])
            t = np.array([(92, 104, 62), (78, 92, 56), (108, 116, 72)][g.integers(3)])
            _line(d, (x, n - 1), mid, t * .7, 3)
            _line(d, mid, tip, t, 2)
        for i in range(5):
            x, y = n * (.5 + g.normal(0, .17)), n * g.uniform(.16, .45)
            _line(d, (n * .5 + (x - n * .5) * .3, n * .8), (x, y), (84, 94, 58), 2)
            for _ in range(9):
                q = np.array([x, y]) + g.normal(0, 3.2, 2)
                c = np.array([(104, 88, 138), (122, 104, 152), (88, 74, 120)][g.integers(3)])
                d.ellipse([q[0] - 2.4, q[1] - 2.8, q[0] + 2.4, q[1] + 2.4], fill=tuple(int(k) for k in c) + (255,))
    return draw


def shrubs(land, near, q, d, dr, wr, wet, bare, stones):
    """bushes in the hollows and round the stones, iris where it is damp. No dry stalks: thin ones with side twigs fall into signs and crosses from a few steps away"""
    sheet = Sheet(4, 2)
    for name, boxes, wide, tall in (('bush2', [sheet.box(0, 1), sheet.box(1, 1)], .85, 1.0), ('iris', [sheet.box(2, 1)], .40, .52)):
        k = Cards()
        cards = 3
        for i in range(cards):                                 # they meet at their ends and never go through each other
            k.add(*side_of(i, cards, wide), (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(.38, 0, 0, 1), top=(1, 1, 1, 1))
        v, n, uv, c, t = k.got()
        land.shape(name, v, n, t, 'bush', c, uv, kind=True)
    for name, rings in (('bush0', ((7, .98, .50, 1.02, .10), (3, .26, .46, 1.02, .05))), ('bush1', ((7, .80, .52, 1.05, .08),))):
        k = Cards()                                            # close by: seven boughs that lean out of one foot all round, and three upright ones in the middle. No sharp edge from any side, no cross from above
        g = np.random.default_rng(12)
        for many, lean, wide, long, out in rings:
            for i in range(many):
                a = 2 * np.pi * (i + .22 * g.normal()) / many + .5 * (many == 3)
                l = lean * g.uniform(.82, 1.14)
                o, s = np.array([np.sin(a), 0, -np.cos(a)]), np.array([np.cos(a), 0, np.sin(a)])
                k.add(o * out - [0, .05, 0], s * wide, (o * np.sin(l) + np.array([0, 1, 0]) * np.cos(l)) * long * g.uniform(.86, 1.08),
                      [sheet.box(0, 1), sheet.box(1, 1)][i % 2], face=unit(o * .5 + [0, 1, 0]), col=(.34, 0, 0, 1), top=(.80 + .2 * (many == 3), 1, 1, 1))
        v, n, uv, c, t = k.got()
        land.shape(name, v, n, t, 'bush', c, uv, kind=True)
    up = lambda s: np.column_stack([s[:, 0], at(near, s, NEAR), s[:, 1]])
    g = np.random.default_rng(9)
    apart = lambda p, others, room: spatial.cKDTree(others).query(p)[0] > room      # none grows into another kind
    free = step(2.6, 5, d) * (dr > wr + 5) * (bare < .5)
    slope = np.hypot(*np.gradient(near, CELL_NEAR))
    spots = step(.16, .42, noise(q, 34, 101, 3)) * step(.10, .24, slope) + .9 * step(.02, .25, bare) * step(.5, .2, bare) + .10 * step(.3, .5, noise(q, 60, 102, 3))
    b = strew(NEAR - 16, 2.3, np.clip(free * spots * .55, 0, 1), 41, .9)
    land.crowd('bushes', up(b), [['bush0'], ['bush1'], ['bush2']], [16, 60, 230], g.uniform(.45, 1.15, len(b)), seed=42, cell=32)
    i = strew(NEAR - 16, 1.15, np.clip(free * step(.35, .7, wet + .5 * noise(q, 12, 103, 3)) * step(.05, .4, noise(q, 26, 104, 3)) * .7, 0, 1), 43, .8)
    i = i[apart(i, b, 1.3)]
    land.crowd('irises', up(i), [['iris']], [70], g.uniform(.7, 1.25, len(i)), seed=44, cell=16)
    print(len(b), 'bushes', len(i), 'irises')


# ------------------------------------------------------------ tufts of grass (game/lands/steppe/grass.gdshader sets them)
def grass_picture(land):
    """eight kinds side by side, each 128 dots wide and 128 high: 0, 1 short turf, 2 turf with ears, 3, 4 feather grass, 5 green, 6 wormwood, 7 sedge by the water"""
    n = 128
    straw = [(142, 130, 88), (128, 118, 80), (156, 144, 100), (112, 104, 70), (134, 128, 86)]
    green = [(110, 112, 74), (98, 102, 68), (122, 122, 82), (88, 92, 62), (132, 126, 86)]
    silver = [(176, 166, 136), (188, 178, 148), (164, 152, 122), (196, 188, 160)]
    sheet = Sheet(4, 2, n, seed=8)

    def turf(tones, many, low, high, foot=.13, open_=.52, ears=None):
        """a bunch: all blades out of one small foot, fanned out and bowed by their own weight. Never a strip: it would lie on the plain like a log"""
        def draw(d, n, g):
            for i in range(many):
                a = np.clip(g.normal(0, open_), -1.25, 1.25)
                x = n * (.5 + np.clip(g.normal(0, foot), -.3, .3) + .05 * a)
                h = n * g.uniform(low, high) * (1 - .30 * abs(a))
                p = np.array([x, n - 1.])
                t = np.array(tones[g.integers(len(tones))], float)
                m = 10
                for k in range(m):
                    f = (k + 1) / m
                    w = np.array([np.clip(x + np.sin(a) * h * (.55 * f + .30 * f ** 2.4), 1, n - 2), n - 1 - h * np.cos(a * .8) * (f - .22 * abs(a) * f ** 2.5)])
                    _line(d, p, w, t * (.70 + .38 * f), 2 if k < 6 else 1)
                    p = w
                if ears and g.random() < ears[0]:
                    c = ears[1][g.integers(len(ears[1]))]
                    for k in range(6):
                        w = p + [g.normal(0, 1.2), k * 1.8 - 3]
                        _line(d, w, w + [g.normal(0, 1.4), -2], c)
        return draw

    def feather(seed_lean):
        def draw(d, n, g):
            turf([(144, 132, 92), (130, 120, 82), (154, 142, 102)], 30, .22, .48, .07, .5)(d, n, g)
            for i in range(19):                                # a stalk each, that ends in one long soft hair
                x = n * (.5 + g.normal(0, .12))
                lean = seed_lean + g.normal(0, .34)
                h = n * g.uniform(.62, .97)
                p = np.array([x, n - 1.])
                for k in range(22):
                    f = (k + 1) / 22
                    w = np.array([np.clip(x + lean * n * .46 * f ** 2.1, 1, n - 2), n - 1 - h * (f - .34 * abs(lean) * f ** 2.6)])
                    c = np.array(silver[g.integers(4)], float) if f > .42 else np.array((150, 134, 92), float)
                    _line(d, p, w, c * (.80 + .22 * f), 1)
                    if f > .46 and k % 2:                      # and the hair has down on both sides
                        v = unit(w - p + 1e-6)
                        o = np.array([-v[1], v[0]])
                        r = 2.4 * np.sin(np.pi * min((f - .42) / .60, 1)) + .6
                        _line(d, w - o * r + v * 1.2, w + o * r + v * 1.2, c * .90, 1)
                    p = w
        return draw
    sheet.cell(0, 0, turf(straw, 74, .45, .98))
    sheet.cell(1, 0, turf(straw[:3] + green[:2], 60, .40, .92, .17, .60))
    sheet.cell(2, 0, turf(straw, 54, .45, .98, .10, .42, (.42, [(120, 102, 68), (134, 114, 78), (104, 88, 58)])))
    sheet.cell(3, 0, feather(.55))
    sheet.cell(0, 1, feather(-.5))
    sheet.cell(1, 1, turf(green, 92, .40, .95, .22, .58))
    worm = [(136, 138, 98), (122, 126, 86), (148, 148, 108), (106, 110, 74)]

    def wormwood(d, n, g):
        for i in range(12):
            a = g.normal(0, .40)
            h = n * g.uniform(.5, .9)
            x = n * (.5 + g.normal(0, .08))
            tip = np.array([x + np.sin(a) * h, n - h * np.cos(a)])
            for k in range(26):
                f = (k + 1) / 26
                w = np.array([x, n - 1.]) + (tip - [x, n - 1.]) * f
                for s in (-1, 1):
                    c = np.array(worm[g.integers(4)], float) * (.62 + .5 * f)
                    _line(d, w, w + np.array([s * g.uniform(3, 8) * (1.1 - f * .7), -g.uniform(2, 6)]), c, 1)
    sheet.cell(2, 1, wormwood)
    sheet.cell(3, 1, turf([(102, 108, 66), (92, 98, 60), (116, 118, 74)], 50, .6, .98, .12, .26, (.2, [(98, 76, 50), (84, 64, 44)])))
    land.picture('grass.png', sheet.done(), True)


# ------------------------------------------------------------ stuffs that no scan has
def bunches(folder, seed=6, size=256):
    """turf from above: straw out of a scan, in bunches with bare dark earth between them. It goes on over the edges"""
    from scans import grade, read, small
    c = grade(read(folder, (0, 0, .52, .52)), .55, .84, (.97, 1.0, .80))
    n = c.shape[0]
    k = n // 6                                                 # a piece of a scan has seams: each side runs over into the other one
    for ax in (0, 1):
        c = np.moveaxis(c, ax, 0)
        w = np.linspace(0, 1, k)[:, None, None]
        c[:k] = c[:k] * w + c[-k:] * (1 - w)
        c = np.moveaxis(np.concatenate([c[:n - k]], 0), 0, ax)
    c = small(c, size)
    g = np.random.default_rng(seed)
    zz, xx = np.mgrid[:size, :size]
    up = np.zeros((size, size))
    tone = np.zeros((size, size))
    for _ in range(330):
        a, r, k = g.random(2) * size, g.uniform(6, 14), g.normal(0, 1)
        d = np.hypot((xx - a[0] + size / 2) % size - size / 2, (zz - a[1] + size / 2) % size - size / 2) / r
        h = np.clip(1.15 - d ** 1.6, 0, 1) * g.uniform(.75, 1)
        tone = np.where(h > up, k, tone)
        up = np.maximum(up, h)
    up = np.clip(up + .20 * g.standard_normal(up.shape), 0, 1)[..., None]
    tone = tone[..., None]
    earth = np.array([.345, .300, .235]) * (.80 + 1.2 * (c @ [.3, .59, .11])[..., None] * .8)
    straw = c * (1 + .09 * tone) * np.where(tone > .7, [.93, .99, .90], [1., 1., 1.]) * (.74 + .36 * up)
    m = np.clip((up - .10) * 3.2, 0, 1)
    return np.clip(earth * (1 - m) + straw * m, 0, 1)


def crowns(seed, dark, light, many=560, wide=(9, 17), size=256):
    """a larch wood from far above, crown by crown, all of them round"""
    g = np.random.default_rng(seed)
    out = np.ones((size, size, 3)) * np.array(dark) * .62
    zz, xx = np.mgrid[:size, :size]
    for _ in range(many):
        r, c = g.uniform(*wide) / 2, g.random(2) * size
        dx, dz = (xx - c[0] + size / 2) % size - size / 2, (zz - c[1] + size / 2) % size - size / 2
        d = np.hypot(dx, dz) / (r * (1 + .10 * np.sin(np.arctan2(dz, dx) * 3 + g.random() * 6)))
        t = np.array(dark) + (np.array(light) - dark) * g.random()
        m = d < 1
        out[m] = (t * (1.25 - .55 * d[..., None] - .22 * (dz[..., None] / r)))[m]
    return np.clip(out + g.normal(0, .012, out.shape[:2])[..., None], 0, 1)


def larches(land, far, woods):
    """the woods on the shaded slopes far away: pictures of small groups of larches, so that a wood on a crest has tops and is no black line"""
    n = 128
    sheet = np.zeros((n, 4 * n, 4))
    g = np.random.default_rng(5)
    yy, xx = np.mgrid[:n, :n]
    for i in range(4):
        for k in range(9 + i):
            mid, tall = n * (.16 + .68 * ((k * .618 + .13 * i) % 1)), n * g.uniform(.52, .97) * (.80 + .20 * k / 9)
            foot = n - 1 - g.integers(0, 5)
            up = (foot - yy) / tall                            # 0 at the foot, 1 at the tip
            jag = .5 + .5 * np.sin(up * g.uniform(38, 52) + g.random() * 6 + 1.5 * np.sin(xx * .45))
            half = tall * .165 * np.clip(1.05 - up, 0, 1) ** .72 * np.clip((up - .07) * 7, .12, 1) * (.72 + .36 * jag)
            there = (np.abs(xx - mid) < np.maximum(half, .8)) & (up > 0) & (up < 1)
            side = np.clip((xx - mid) / np.maximum(half, 1), -1, 1)
            one = np.dstack([.18 + .30 * g.random((n, n)) * (up > .1) + .10 * g.random(), side * .42 + .5, .55 + .30 * jag, np.ones((n, n))])
            sheet[:, i * n:(i + 1) * n][there] = one[there]
    for i in range(4):
        c = sheet[:, i * n:(i + 1) * n]
        k = ndimage.distance_transform_edt(c[..., 3] < .5, return_distances=False, return_indices=True)
        c[..., :3] = c[..., :3][k[0], k[1]]
    land.picture('trees.png', (np.clip(sheet, 0, 1) * 255 + .5).astype(np.uint8), True)
    rim = np.clip(woods * 1.6 - .5, 0, 1) * (1 - .72 * np.clip(ndimage.gaussian_filter(woods, 5) * 1.4 - .4, 0, 1))      # close along the edge of a wood, looser in the middle
    a = strew(FAR - 120, 15., np.clip(rim, 0, 1) * .8, 91, 1.)
    print(len(a), 'groups of larches')
    land.crowd('larches', np.column_stack([a[:, 0], at(far, a, FAR) - .9, a[:, 1]]), [['sprite']], [9000], g.uniform(13, 21, len(a)), 0., sprite=np.column_stack([g.integers(0, 4, len(a)), 0 * a[:, 0]]), paint='larches', cell=512)


def tumbleweed(land):
    """a dry bush that has let go of the ground: bowed twigs, all from one middle and all curling the same way round"""
    def draw(d, n, g):
        for i in range(74):
            a = 2 * np.pi * (i + g.random()) / 74
            long, curl = n * g.uniform(.30, .49), g.uniform(.5, 2.4)
            tone = np.array([(126, 104, 74), (142, 120, 88), (106, 86, 62), (154, 134, 100)][g.integers(4)], float)
            p = np.array([n / 2, n / 2]) + g.normal(0, 2, 2)
            for k in range(13):
                f = (k + 1) / 13
                r = long * np.sin(f * 1.75) / np.sin(1.75) if f < .9 else long * (1.02 - .1 * (f - .9))
                w = np.array([n / 2 + np.cos(a + curl * f * f) * r, n / 2 + np.sin(a + curl * f * f) * r])
                _line(d, p, w, tone * (.60 + .48 * f), 1)
                p = w
    sheet = Sheet(1, 1, 64, seed=14)
    sheet.cell(0, 0, draw)
    land.picture('tumble.png', sheet.done(), True)


# ------------------------------------------------------------ the river
def river(land, line, half):
    """a ribbon that lies on its bed. Fine where one can stand beside it, plain where it is far away"""
    pick, i = [0], 0
    while i < len(line) - 1:
        r = np.abs(line[i]).max()
        turn = 2 if r < NEAR / 2 + 20 else 5 if r < 700 else 9
        i = min(i + turn, len(line) - 1)
        pick.append(i)
    p, w = line[pick], half[pick]
    al = unit(np.gradient(p, axis=0))
    o = np.stack([-al[:, 1], al[:, 0]], 1)
    cols = np.array([-1., -.62, 0, .62, 1.])
    near = np.abs(p).max(1) < NEAR / 2 + 24
    wild = noise(np.stack([np.arange(len(p)) * 1., 0. * np.arange(len(p))], -1), 9., 131, 2)
    r = np.abs(p).max(1)
    lift = 1.0 * step(300, 800, r) + 1.6 * step(700, 1500, r)                # far away the ground is drawn too coarse to have a bed: the water lies on it there, or only scraps of it would show
    v, c = [], []
    for i in range(len(p)):
        for u in cols:
            reach = w[i] + (4.5 if near[i] else 1.2 + 9 * step(600, 1600, r[i]))      # and wider, or it is thinner than one dot and falls into dashes
            v.append([p[i, 0] + o[i, 0] * u * reach, lift[i], p[i, 1] + o[i, 1] * u * reach])
            c.append([np.clip(1.05 - abs(u) * 1.15, 0, 1) * .9, np.clip(.08 + .30 * wild[i], 0, .3) * (abs(u) < .9), 0, 1])
    m = len(cols)
    k = np.arange((len(p) - 1) * m).reshape(-1, m)[:, :-1].ravel()
    t = np.concatenate([np.stack([k, k + 1, k + m + 1], 1), np.stack([k, k + m + 1, k + m], 1)])
    v = np.array(v)
    if np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1].sum() < 0:
        t = t[:, ::-1]
    land.shape('river', v, np.tile([0, 1., 0], (len(v), 1)), t, 'river', np.array(c))

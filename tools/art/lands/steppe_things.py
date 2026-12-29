"""What stands and grows on the steppe: granite the wind has worn into heaps of cushions, one elm that leans away from it, tufts of grass, bushes, and the river."""
import numpy as np
from PIL import Image
from scipy import ndimage

import landkit as kit
from landkit import CELL_NEAR, FAR, N, NEAR, at, carve, noise, nooks, smin, smax, step, strew, table, thin_more, unit
from plants import Cards, Sheet, _line, bare_shrub, leaf_clump, seg

SCANS = '/mnt/project-files/cc0/scans'


# ------------------------------------------------------------ granite
def cushions(seed, half, tall, layer=1.05, split=3.4):
    """a heap of worn granite: wide layers that lie on each other like cushions, with a few clefts from top to bottom. Always wider than high, and torn at its edge:
    it must never look like a figure or like a wall somebody has built"""
    g = np.random.default_rng(seed)
    lumps = []
    for i in range(6):                                         # the whole mass: some flat heaps that run into each other
        a, r = g.random() * 6.28, g.uniform(.0, .62)
        w = g.uniform(.42, .66) * (1 - .25 * r)
        lumps.append((np.array([np.cos(a) * r * half[0], 0, np.sin(a) * r * half[1]]), np.array([half[0] * w, tall * g.uniform(.50, 1.) * (1.12 - .75 * r), half[1] * w])))
    lumps[0] = (np.zeros(3), np.array([half[0] * .58, tall, half[1] * .56]))
    yaw = g.random() * 3.14
    c, s = np.cos(yaw), np.sin(yaw)

    def f(p):
        w = 1.15 * np.stack([noise(p, 4.2, seed + i, 2) for i in range(3)], -1)
        o = np.full(p.shape[:-1], 99.)
        for m, r in lumps:
            k = np.linalg.norm((p - m + w * .6) / r, axis=-1)
            o = smin(o, (k - 1) * r.min(), .5)
        y = p[..., 1] + .55 * noise(p * [1, .25, 1], 7.5, seed + 5, 2) + .10 * p[..., 0] * np.sin(seed)
        l = y / layer + .30 * np.sin(y * 1.9 + seed)           # layers of different height
        e = np.abs(l - np.round(l)) * layer                    # how far from the next seam between two of them
        row = np.floor(l + .5)
        o = o + .36 * np.exp(-(e / .19) ** 2) * (.45 + .55 * step(-.4, .3, noise(p * [1, .3, 1], 3.1, seed + 6, 2))) + .16 * np.sin(row * 2.4 + seed)
        a, b = p[..., 0] * c + p[..., 2] * s + 1.1 * w[..., 0], -p[..., 0] * s + p[..., 2] * c + 1.1 * w[..., 2]
        for q, m in ((a, split), (b, split * 1.35)):           # clefts, not the same in each layer
            q = q / m + .37 * np.sin(np.floor(row / 2) * 1.7 + seed)
            o = o + .55 * np.exp(-((np.abs(q - np.round(q)) * m) / .20) ** 2) * step(-.25, .15, noise(p * [1, .4, 1], 5., seed + 7, 2))
        o = o + .07 * noise(p, .9, seed + 8, 3) + .02 * noise(p, .28, seed + 9, 2)
        return np.maximum(o, -1.2 - p[..., 1])
    return f


def _colours(f, v, n, seed, green=.0):
    """how open it lies, lichen on what looks at the sky and away from the noon sun, and turf round its foot"""
    lichen = step(.05, .55, .55 * n[:, 1] + .35 * n[:, 2] + .8 * noise(v, 1.5, seed + 11, 3) - .12)
    return np.stack([.26 + .74 * nooks(f, v, n, 1.5, 5), lichen * .85, green * step(.5, -.2, v[:, 1]), np.ones(len(v))], 1)


BIG = (-30., 74.)


def tors(land, near, far):
    """the heap by the way and the ones on the far crests. Gives where they stand, how high the ground is with them, and where they leave no room for grass"""
    f = cushions(411, (10.5, 7.5), 7.4)
    y0 = float(at(near, np.array([BIG]), NEAR)[0]) - .25
    v, n, t = carve(f, (-14, -1.2, -11), (14, 10, 11), .20, 0)
    c = _colours(f, v, n, 411)
    c[:, 3] = 1
    lods = []
    for off in (.035, .11, .34):
        t1, v1, n1, c1 = thin_more(v, n, c, t.astype(np.uint32), off)
        print('tor', off, len(t1))
        lods.append((v1, n1, t1, c1))
    q = table(NEAR)
    grid = np.arange(-14, 14.01, .5)
    gx, gz = np.meshgrid(grid, grid)
    ys = np.arange(-1, 10, .25)
    vol = f(np.stack(np.broadcast_arrays(gx[..., None], ys, gz[..., None]), -1)) < 0
    top = np.where(vol.any(-1), ys[len(ys) - 1 - np.argmax(vol[..., ::-1], -1)] + .2, 0.)
    tops = np.zeros((N, N)) - 1e3
    lift = np.zeros((N, N))
    stones = []                                                # (which shape, x, z, size, yaw)

    def put(which, xx, zz, size, yaw):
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
    shapes = [(lods, top)]
    for i, (seed, half, tall, layer) in enumerate(((421, (6.5, 4.6), 4.2, .85), (431, (4.4, 3.8), 2.3, .7), (441, (1.7, 1.3), 1.05, .62))):
        f = cushions(seed, half, tall, layer, 2.6)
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
    way = np.array([(40, 270), (30, 214), (8, 166), (-6, 126), (0, 88), (26, 56), (64, 34), (104, 12), (128, -20), (118, -54), (74, -78), (22, -92), (-32, -112), (-66, -142), (-68, -176), (-52, -204)], float)
    dw, _, _ = kit.line_far(np.array([[s[1], s[2]] for s in stones]), kit.curve(way, 1.))
    stones = [s for s, k in zip(stones, dw) if k > 3.4 + 1.7 * s[3] * (s[0] == 3) or s[0] != 3]
    for k in range(4):
        them, _ = shapes[k]
        for j, (v1, n1, t1, c1) in enumerate(them):
            land.shape('tor%d_%d' % (k, j), v1, n1, t1, 'granite', c1, kind=True)
        mine = [s for s in stones if s[0] == k]
        xz = np.array([[s[1], s[2]] for s in mine])
        size = np.array([s[3] for s in mine])
        feet = np.column_stack([xz[:, 0], at(near, xz, NEAR) - .25 * size, xz[:, 1]])
        yaws = np.array([s[4] for s in mine])
        land.crowd('tor%d' % k, feet, [['tor%d_%d' % (k, j)] for j in range(len(them))], [26, 80, 9000] if k < 3 else [20, 160], size, -yaws, seed=60 + k, cell=48)
    # and on the crests far away, as dark crumbs against the sky
    crest = far - ndimage.gaussian_filter(far, 22)
    p = table(FAR)
    out = np.hypot(p[..., 0], p[..., 1])
    much = step(7, 15, crest) * step(45, 80, far) * (np.maximum(np.abs(p[..., 0]), np.abs(p[..., 1])) > NEAR / 2 + 20) * .25
    xz = strew(FAR - 80, 58., much, 21, 1.3)
    xz = np.concatenate([xz, [(-420, 190), (-300, -20), (380, 250), (-520, 520), (330, 640), (-150, 760), (700, 420)]])
    print(len(xz), 'far tors')
    which = g.integers(0, 3, len(xz))
    for k in range(3):
        m = which == k
        land.crowd('far_tor%d' % k, np.column_stack([xz[m, 0], at(far, xz[m], FAR) - .8, xz[m, 1]]), [['tor%d_2' % k]], [9000], g.uniform(1.1, 2.2, m.sum()), seed=70 + k, cell=512)
    return stones, np.where(tops > -900, tops, near), np.clip(ndimage.gaussian_filter(lift, 2.5) * 1.7, 0, 1)


# ------------------------------------------------------------ the elm
def elm(land, near):
    """an old elm alone on the plain. The wind has always come from the same side: it leans, and its crown has grown away from it"""
    where = np.array([46., 84.])
    y0 = float(at(near, where[None], NEAR)[0])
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
    sheet.cell(3, 1, thistle())
    pic = sheet.done()
    land.picture('plants.png', pic, True)
    boxes = [sheet.box(i, 0) for i in range(3)]
    k = Cards()
    mid = bend(.80)
    for c0, r in heaps:
        for j in range(15):
            y = 1 - 1.8 * (j + .5) / 15
            a = j * 2.39996 + g.random() * .6
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y, np.sin(a) * q])
            p = c0 + d * r * np.array([1.12, .52, 1.12]) * g.uniform(.6, 1.05)
            out = unit(d + (p - mid) / 7.)
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            s = g.uniform(.85, 1.3) * .5
            deep = np.clip(np.linalg.norm((p - mid) / [4.4, 2.5, 3.9]), 0, 1)
            k.add(p - w * s, e * s, w * s * 2, boxes[g.integers(3)], face=unit(out + [0, .4, 0]), col=(np.clip(.20 + .62 * deep ** 1.6 + .30 * d[1], .14, 1), .5 + .4 * deep, 0, 1))
    lv, ln, luv, lc, lt = k.got()
    for j, off in enumerate((.018, .06)):
        t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, uv, c, t.astype(np.uint32), off, crumbs=True), v, n, c, uv)
        land.shape('elm_%d' % j, v1, n1, t1, 'bark', c1, u1, kind=True)
        print('elm', off, len(t1), len(lt))
    land.shape('elm_l0', lv, ln, lt, 'leaves', lc, luv, kind=True)
    from plants import fewer_cards
    fv, fn, fu, fc, ft = fewer_cards((lv, ln, luv, lc, lt), .42, 1.5)
    land.shape('elm_l1', fv, fn, ft, 'leaves', fc, fu, kind=True)
    from landbuild import sprite
    foot = np.array([[where[0], y0 - .05, where[1]]])
    land.crowd('elm', foot, [['elm_0', 'elm_l0'], ['elm_1', 'elm_l1']], [60, 9000], 1., 0., luck=np.array([[.3, .5]]), seed=3)
    land.told['spots']['elm'] = foot[0].round(2).tolist()
    m = bend(.8)
    return dict(at=where + m[[0, 2]], tall=tall + .6, wide=8.4)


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


def thistle():
    """dry stalks with round brown heads that last year has left"""
    def draw(d, n, g):
        for i in range(8):
            a = g.normal(0, .26)
            h = n * g.uniform(.45, .93)
            x = n * (.5 + g.normal(0, .06))
            p, tip = np.array([x, n - 1.]), np.array([x + np.sin(a) * h, n - h])
            m = (p + tip) / 2 + [g.normal(0, 4), 0]
            _line(d, p, m, (92, 74, 52), 2)
            _line(d, m, tip, (108, 88, 62), 1)
            r = g.uniform(2.6, 4.6)
            d.ellipse([tip[0] - r, tip[1] - r, tip[0] + r, tip[1] + r], fill=(98, 76, 54, 255))
            d.ellipse([tip[0] - r * .6, tip[1] - r, tip[0] + r * .5, tip[1]], fill=(134, 108, 78, 255))
            for k in (.45, .65):
                q = m + (tip - m) * k
                _line(d, q, q + [g.choice([-1, 1]) * g.uniform(5, 11), -g.uniform(3, 8)], (104, 86, 60), 1)
    return draw


def shrubs(land, near, q, d, dr, wr, wet, bare, stones):
    """bushes in the hollows and round the stones, iris where it is damp, dry stalks along the way"""
    sheet = Sheet(4, 2)
    for name, boxes, wide, tall in (('bush0', [sheet.box(0, 1), sheet.box(1, 1)], .85, 1.15), ('iris', [sheet.box(2, 1)], .40, .52), ('stalk', [sheet.box(3, 1)], .32, .72)):
        k = Cards()
        for i in range(3 if name != 'stalk' else 2):
            a = np.pi * i / 3 + .3
            k.add((0, -.04, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(.38, 0, 0, 1), top=(1, 1, 1, 1))
        v, n, uv, c, t = k.got()
        land.shape(name, v, n, t, 'bush', c, uv, kind=True)
    up = lambda s: np.column_stack([s[:, 0], at(near, s, NEAR), s[:, 1]])
    g = np.random.default_rng(9)
    free = step(2.6, 5, d) * (dr > wr + 5) * (bare < .5)
    slope = np.hypot(*np.gradient(near, CELL_NEAR))
    spots = step(.16, .42, noise(q, 34, 101, 3)) * step(.10, .24, slope) + .9 * step(.02, .25, bare) * step(.5, .2, bare) + .10 * step(.3, .5, noise(q, 60, 102, 3))
    b = strew(NEAR - 16, 2.3, np.clip(free * spots * .55, 0, 1), 41, .9)
    land.crowd('bushes', up(b), [['bush0']], [230], g.uniform(.45, 1.15, len(b)), seed=42, cell=32)
    i = strew(NEAR - 16, 1.15, np.clip(free * step(.35, .7, wet + .5 * noise(q, 12, 103, 3)) * step(.05, .4, noise(q, 26, 104, 3)) * .7, 0, 1), 43, .8)
    land.crowd('irises', up(i), [['iris']], [70], g.uniform(.7, 1.25, len(i)), seed=44, cell=16)
    s = strew(NEAR - 16, 1.7, np.clip(free * (step(9, 4, d) * .45 + .10) * step(.0, .4, noise(q, 15, 105, 3)), 0, 1), 45, .8)
    land.crowd('stalks', up(s), [['stalk']], [55], g.uniform(.6, 1.2, len(s)), seed=46, cell=16)
    print(len(b), 'bushes', len(i), 'irises', len(s), 'stalks')


# ------------------------------------------------------------ tufts of grass (game/lands/steppe/grass.gdshader sets them)
def grass_picture(land):
    """eight kinds side by side, each 128 dots wide and 128 high: 0, 1 short turf, 2 turf with ears, 3, 4 feather grass, 5 green, 6 wormwood, 7 sedge by the water"""
    n = 128
    straw = [(150, 128, 82), (136, 116, 74), (166, 144, 96), (120, 102, 64), (142, 126, 78)]
    green = [(104, 110, 62), (90, 98, 54), (118, 120, 70), (80, 88, 50), (130, 122, 74)]
    silver = [(196, 184, 152), (210, 198, 168), (182, 168, 136), (220, 210, 184)]
    sheet = Sheet(4, 2, n, seed=8)

    def turf(tones, many, low, high, wide=.46, bow=.30, ears=None):
        def draw(d, n, g):
            for i in range(many):
                x = n * (.5 + g.uniform(-wide, wide))
                e = 1 - (abs(x / n - .5) / .5) ** 3
                h = n * g.uniform(low, high) * (.55 + .45 * e)
                lean = g.normal(0, bow)
                p = np.array([x, n - 1.])
                t = np.array(tones[g.integers(len(tones))], float)
                m = 9
                for k in range(m):
                    f = (k + 1) / m
                    w = np.array([np.clip(x + lean * n * .42 * f ** 2, 1, n - 2), n - 1 - h * f * (1 - .16 * abs(lean) * f)])
                    _line(d, p, w, t * (.58 + .52 * f), 2 if k < 5 else 1)
                    p = w
                if ears and g.random() < ears[0]:
                    c = ears[1][g.integers(len(ears[1]))]
                    for k in range(6):
                        w = p + [g.normal(0, 1.2), k * 1.8 - 3]
                        _line(d, w, w + [g.normal(0, 1.4), -2], c)
        return draw

    def feather(seed_lean):
        def draw(d, n, g):
            turf([(148, 134, 92), (134, 120, 80), (160, 146, 104)], 34, .22, .48, .30, .5)(d, n, g)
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
    sheet.cell(0, 0, turf(straw, 88, .35, .92))
    sheet.cell(1, 0, turf(straw[:3] + green[:2], 80, .30, .85, .47, .42))
    sheet.cell(2, 0, turf(straw, 62, .35, .98, .44, .26, (.42, [(120, 98, 62), (138, 112, 72), (104, 84, 54)])))
    sheet.cell(3, 0, feather(.55))
    sheet.cell(0, 1, feather(-.5))
    sheet.cell(1, 1, turf(green, 92, .40, .95, .46, .34))
    worm = [(138, 142, 118), (124, 130, 106), (152, 154, 130), (108, 114, 92)]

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
    sheet.cell(3, 1, turf([(96, 108, 56), (84, 98, 50), (110, 118, 62)], 54, .55, .98, .40, .22, (.2, [(98, 76, 50), (84, 64, 44)])))
    land.picture('grass.png', sheet.done(), True)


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
    v, c = [], []
    for i in range(len(p)):
        for u in cols:
            reach = w[i] + (4.5 if near[i] else 1.2)
            v.append([p[i, 0] + o[i, 0] * u * reach, 0., p[i, 1] + o[i, 1] * u * reach])
            c.append([np.clip(1.05 - abs(u) * 1.15, 0, 1) * .9, np.clip(.08 + .30 * wild[i], 0, .3) * (abs(u) < .9), 0, 1])
    m = len(cols)
    k = np.arange((len(p) - 1) * m).reshape(-1, m)[:, :-1].ravel()
    t = np.concatenate([np.stack([k, k + 1, k + m + 1], 1), np.stack([k, k + m + 1, k + m], 1)])
    v = np.array(v)
    if np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1].sum() < 0:
        t = t[:, ::-1]
    land.shape('river', v, np.tile([0, 1., 0], (len(v), 1)), t, 'river', np.array(c))

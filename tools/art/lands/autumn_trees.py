"""The trees of the autumn land: fan maples whose boughs lie in floors over each other, birches with thin hanging twigs, aspens, tall beeches, firs,
and one great old maple. Each is a list of limbs (bent sticks) and of sprays (flat pictures from autumn_art.py) that go on where the limbs end.
Corner colours of the sprays: how open they lie (r), how much they sway (g), how far their tone goes up or down the row of tones (b, .5: not at all)."""
import numpy as np

import landkit as kit
from landkit import carve, noise, nooks, smin, step, unit
from plants import Cards, fewer_cards, green_spruce, seg

UP = np.array([0, 1., 0])


def way(points, n=7):
    """a soft line through a few points"""
    return kit.curve(points, 1e9 if len(points) < 2 else max(np.linalg.norm(np.diff(np.asarray(points, float), axis=0), axis=1).sum() / (n - 1), .02))


def stick(path, r0, r1, sides=6, flare=0., moss=0., stretch=.5, thin=.75):
    """a limb with its bark round it: corners, faces, colours, triangles, uv"""
    path = np.asarray(path, float)
    m = len(path)
    t = unit(np.gradient(path, axis=0))
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    k = s / s[-1]
    r = r0 + (r1 - r0) * k ** thin
    r = r * (1 + flare * np.exp(-s / max(r0 * 2.2, .05)))
    x = np.zeros((m, 3))
    a = np.array([1., 0, 0]) if abs(t[0, 0]) < .8 else np.array([0, 0, 1.])
    for i in range(m):                                         # it does not twist
        a = a - t[i] * (a @ t[i])
        a = a / np.linalg.norm(a)
        x[i] = a
    y = np.cross(t, x)
    an = np.linspace(0, 2 * np.pi, sides + 1)
    v = path[:, None] + (x[:, None] * np.cos(an)[None, :, None] + y[:, None] * np.sin(an)[None, :, None]) * r[:, None, None]
    n = x[:, None] * np.cos(an)[None, :, None] + y[:, None] * np.sin(an)[None, :, None]
    around = max(1, round(2 * np.pi * r0 / 1.6))
    uv = np.stack(np.broadcast_arrays(an[None] / (2 * np.pi) * around, (path[0, 1] + s)[:, None] * stretch), -1)
    i, j = np.meshgrid(np.arange(m - 1), np.arange(sides), indexing='ij')
    q = (i * (sides + 1) + j).ravel()
    tr = np.concatenate([np.stack([q, q + sides + 1, q + 1], 1), np.stack([q + 1, q + sides + 1, q + sides + 2], 1)])
    v, n, uv = v.reshape(-1, 3), n.reshape(-1, 3), uv.reshape(-1, 2)
    w = np.cross(v[tr[:, 1]] - v[tr[:, 0]], v[tr[:, 2]] - v[tr[:, 0]])
    if (w * n[tr].mean(1)).sum() < 0:
        tr = tr[:, ::-1]
    c = np.ones((len(v), 4))
    c[:, 0] = .62 + .38 * step(0, 1.2, v[:, 1])
    c[:, 1] = np.clip(moss * step(1.9, .1, v[:, 1] + .5 * noise(v, .7, 3, 2)) * step(-.5, .5, n[:, 2] * .7 + n[:, 1] + .5), 0, 1)
    c[:, 2] = 0
    return v, n, c, tr, uv


def joined(parts):
    k, out = 0, [[], [], [], [], []]
    for v, n, c, t, uv in parts:
        for o, x in zip(out, (v, n, c, t + k, uv)):
            o.append(x)
        k += len(v)
    return [np.concatenate(o) for o in out]


class Tree:
    def __init__(self, seed):
        self.g = np.random.default_rng(seed)
        self.limbs, self.cards = [], Cards()

    def limb(self, path, r0, r1, level, **k):
        self.limbs.append((np.asarray(path), r0, r1, level, k))

    def spray(self, at, along, long, wide, box, roll=0., open_=1., tone=.5, sway=1., face=None):
        """a spray that begins at `at` and points `along`; roll 0: it lies flat like a hand held out"""
        along = unit(np.asarray(along, float))
        flat = np.cross(along, UP)
        flat = unit(flat if np.linalg.norm(flat) > .05 else np.array([1., 0, 0]))
        over = np.cross(flat, along)
        right = flat * np.cos(roll) + over * np.sin(roll)
        n = np.cross(right, along)
        n = n * np.sign(n[1] + 1e-6)
        n = unit(n * .55 + UP * .55) if face is None else unit(face)
        self.cards.add(np.asarray(at) - along * long * .06, right * wide * .5, along * long, box, face=n, col=(open_ * .86, sway * .25, tone, 1), top=(open_, sway, tone, 1))

    def done(self, sides=((8, 5, 4, 3), (5, 3, 0, 0)), plain=.40, bigger=1.52):
        """two finenesses: [(trunk, leaves), ...]"""
        out = []
        for k, sd in enumerate(sides):
            parts = []
            for path, r0, r1, level, kw in self.limbs:
                if sd[level]:
                    p = path if k == 0 else path[np.unique(np.linspace(0, len(path) - 1, max(3, len(path) // 2)).round().astype(int))]
                    parts.append(stick(p, r0, r1, sd[level], **kw))
            leaves = self.cards.got()
            out.append((joined(parts), leaves if k == 0 else fewer_cards(leaves, plain, bigger, 3)))
        return out


def fan_maple(seed, tall, wide, boxes, stems=3, first=.40, trunk=.17, floors=5, size=2.2, lean=(0., 0.), dense=1.):
    """several stems out of one foot that arch apart, and boughs that reach out level, one floor of leaves over the other with light between them"""
    t = Tree(seed)
    g = t.g
    turn = g.random() * 6
    top_r = wide * .5
    for i in range(stems):
        a = turn + 2 * np.pi * (i + g.normal(0, .10)) / stems
        d = np.array([np.cos(a), 0, np.sin(a)])
        reach = top_r * g.uniform(.34, .55) * (1 if stems > 1 else .35)
        h = tall * g.uniform(.80, .98)
        ln = np.array([lean[0], 0, lean[1]])
        bow = np.cross(UP, d) * g.normal(0, .25)
        p = way([d * trunk * .5 - UP * .35, d * (trunk + reach * .16) + UP * h * .22 + ln * .1, d * reach * .45 + bow + UP * h * .52 + ln * .4, d * reach * .80 - bow * .5 + UP * h * .80 + ln * .75, d * reach + UP * h + ln], 9)
        r = trunk * g.uniform(.80, 1.05)
        t.limb(p, r, r * .16, 0, flare=.7, moss=.95)
        for f in range(floors):
            k = first + (.97 - first) * (f + .35 + g.random() * .3) / floors
            foot = np.array([np.interp(k * 8, range(9), p[:, m][:9] if len(p) >= 9 else np.interp(np.linspace(0, 1, 9), np.linspace(0, 1, len(p)), p[:, m])) for m in range(3)])
            for q in range(2 if f < floors - 1 else 3):
                b = a + (q - .5) * 1.9 + g.normal(0, .28) + (f % 2) * .5
                e = np.array([np.cos(b), 0, np.sin(b)])
                long = top_r * (1.02 - .62 * k) * g.uniform(.72, 1.05)
                rise = .34 - .22 * (1 - k)
                tip = foot + e * long + UP * long * (rise - .20)
                mid = foot + e * long * .5 + UP * long * rise * .78 + np.cross(UP, e) * long * g.normal(0, .10)
                bp = way([foot, mid, tip], 5)
                t.limb(bp, r * (.52 - .30 * k), .018, 1 if long > 1.6 else 2)
                n = max(3, int(round(long * 2.3 * dense)))
                for j in range(n):
                    u = .30 + .70 * (j + g.random() * .7) / n
                    at = foot * (1 - u) ** 2 + 2 * mid * u * (1 - u) + tip * u * u      # close enough to the bough
                    s = (1 if j % 2 else -1) * (1.25 - 1.0 * u) + g.normal(0, .25)
                    w = e * np.cos(s) + np.cross(UP, e) * np.sin(s)
                    lg = size * g.uniform(.72, 1.08) * (1.05 - .25 * k)
                    rim = np.linalg.norm((at + w * lg * .5)[[0, 2]] - ln[[0, 2]]) / top_r
                    hh = np.clip(at[1] / tall, 0, 1)
                    t.spray(at + UP * g.normal(0, .10), w - UP * (.08 + .42 * rim ** 2 + g.uniform(-.05, .30)), lg, lg * .98, boxes[3 if rim > .95 and g.random() < .45 else g.integers(3)], roll=g.normal(0, .48),
                            open_=np.clip(.30 + .52 * hh + .30 * rim ** 2, .25, 1), tone=np.clip(.5 + .30 * (.62 - hh) + .22 * (.6 - rim) + g.normal(0, .09), 0, 1))
        for j in range(4):                                     # its top
            b = g.random() * 6.28
            w = np.array([np.cos(b), .22, np.sin(b)])
            t.spray(p[-1] - UP * .2, w, size * .85, size * .85, boxes[g.integers(3)], roll=g.normal(0, .4), open_=1., tone=.40 + g.normal(0, .06))
    return t.done(((6, 4, 3, 3), (4, 3, 0, 0)))


def crown_tree(seed, tall, wide, boxes, trunk=.26, bare=.36, limbs=11, cards=150, size=2.5, steep=.9, sag=.25, clear=.0, top=1., round_=1., stems=1, sides=((8, 5, 4, 3), (5, 3, 0, 0)), lean=.25, stretch=.5, moss=.7):
    """beech, birch or aspen: a trunk that goes through to the top, limbs that rise from it, and a crown of sprays round them"""
    t = Tree(seed)
    g = t.g
    for m in range(stems):
        a0 = g.random() * 6.28 if stems == 1 else 2 * np.pi * m / stems + g.normal(0, .3)
        d0 = np.array([np.cos(a0), 0, np.sin(a0)])
        h = tall * (1 if m == 0 else g.uniform(.72, .93))
        out = lean * (1 if stems == 1 else 2.6)
        bend = np.cross(UP, d0) * g.normal(0, .30)
        p = way([d0 * trunk * (0 if stems == 1 else 1.3) - UP * .35, d0 * out * .35 + UP * h * .28 + bend * .4, d0 * out * .85 + UP * h * .60 - bend * .4, d0 * out * 1.2 + UP * h * .96], 9)
        r = trunk * (1 if m == 0 else g.uniform(.66, .88))
        t.limb(p, r, .03, 0, flare=.55, moss=moss, stretch=stretch)
        on = lambda k: np.array([np.interp(k, np.linspace(0, 1, len(p)), p[:, c]) for c in range(3)])
        half = wide * .5 * (1 if stems == 1 else .72)
        n = max(4, int(limbs / stems ** .6))
        ends = []
        for i in range(n):
            k = bare + (.93 - bare) * (i + g.random() * .6) / n
            a = i * 2.39996 + g.normal(0, .25)
            e = np.array([np.cos(a), 0, np.sin(a)])
            q = (k - bare) / (1 - bare)
            long = half * (np.sin(np.pi * np.clip(q * .82 + .20, 0, 1)) ** round_) * g.uniform(.78, 1.05)
            foot = on(k)
            mid = foot + e * long * .52 + UP * long * steep * .62
            tip = foot + e * long + UP * long * steep * (.95 - sag)
            t.limb(way([foot, mid, tip], 5), r * (.46 - .28 * k), .016, 1 if k < .72 else 2, stretch=stretch)
            ends.append((foot, mid, tip, e, long, q))
        many = int(cards / stems)
        weight = np.array([x[4] for x in ends])
        for j in range(many):
            foot, mid, tip, e, long, q = ends[g.choice(n, p=weight / weight.sum())]
            u = .28 + .72 * g.random() ** .7
            at = foot * (1 - u) ** 2 + 2 * mid * u * (1 - u) + tip * u * u
            b = g.normal(0, .85) * (1.2 - .6 * u)
            w = e * np.cos(b) + np.cross(UP, e) * np.sin(b)
            lg = size * g.uniform(.72, 1.1) * (1.08 - .3 * q)
            rim = np.clip(np.linalg.norm((at - on(.6))[[0, 2]]) / half, 0, 1.1)
            hh = np.clip(at[1] / tall, 0, 1)
            t.spray(at, w + UP * (steep * .30 - sag * 1.9 * g.uniform(.4, 1.25)), lg, lg * .96, boxes[g.integers(len(boxes))], roll=g.normal(0, .62),
                    open_=np.clip(.22 + .62 * hh + .28 * rim ** 2 - .12 * (1 - q), .22, 1), tone=np.clip(.5 + .24 * (.72 - hh) + .16 * (.6 - rim) + g.normal(0, .09), 0, 1),
                    face=unit((at - on(np.clip(bare + .15, 0, 1))) * [1, .6, 1] + UP * .8))
        for j in range(5):
            b = j * 1.257 + g.random()
            t.spray(p[-1] - UP * size * .35, np.array([np.cos(b) * .7, .75 * top, np.sin(b) * .7]), size * .8, size * .75, boxes[g.integers(len(boxes))], roll=g.normal(0, .5), open_=1., tone=.42)
    return t.done(sides)


def fir(seed, tall, wide, boxes):
    one = green_spruce(seed, tall, wide, boxes, max(9, int(tall * .85)), 6)
    v, n, t, c, uv = one['v'], one['n'], one['t'], one['c'], one['uv']
    lv, ln, luv, lc, lt = one['leaves']
    lc = lc.copy()
    v = v * [1, .74, 1]
    lc[:, 1] *= .35
    lc[:, 2] = .5
    leaves = (lv, ln, luv, lc, lt)
    return [((v, n, c, t, uv), leaves), ((v, n, c, t, uv), fewer_cards(leaves, .42, 1.45))]


def bush(seed, tall, wide, boxes, cards=34):
    """a round shrub that has turned red down to the ground"""
    t = Tree(seed)
    g = t.g
    for i in range(5):
        a = 2 * np.pi * i / 5 + g.random()
        t.limb(way([[0, -.1, 0], [np.cos(a) * wide * .16, tall * .4, np.sin(a) * wide * .16], [np.cos(a) * wide * .34, tall * .78, np.sin(a) * wide * .34]], 4), .022, .008, 2)
    for i in range(cards):
        y = 1 - 1.15 * (i + .5) / cards
        a = i * 2.39996 + g.normal(0, .2)
        r = np.sqrt(max(1 - y * y, 0))
        d = np.array([np.cos(a) * r, y, np.sin(a) * r])
        at = d * [wide * .5, tall * .52, wide * .5] * g.uniform(.45, .70) + UP * tall * .42
        long = tall * .55 * g.uniform(.8, 1.15)
        t.spray(at - d * long * .4, d + g.normal(0, .3, 3) + UP * .25, long, long, boxes[g.integers(len(boxes))], roll=g.normal(0, .8), open_=np.clip(.45 + .5 * y + .25 * r, .3, 1), tone=np.clip(.5 + .22 * (.3 - y) + g.normal(0, .08), 0, 1), sway=.35, face=d + UP * .6)
    return t.done(((0, 0, 3, 0), (0, 0, 3, 0)), .42, 1.5)


def old_maple(boxes, seed=77):
    """the great old maple that leans over the water: a hollow-backed trunk on roots that hold a rock, three heavy arms, twelve metres of leaves.
    It leans towards +x"""
    g = np.random.default_rng(seed)
    t = Tree(seed)
    t.g = g
    trunk = [np.array(p, float) for p in ((-.25, -.5, 0), (.05, .9, .06), (.62, 2.1, -.05), (1.42, 3.1, .10))]
    radii = [.82, .60, .52, .47]
    arms = [([(1.35, 3.0, .1), (2.9, 4.1, .5), (4.7, 4.7, .3), (6.6, 4.9, .7)], .36), ([(1.2, 2.9, 0), (1.5, 4.6, -1.2), (2.2, 6.1, -2.6), (2.6, 7.2, -3.7)], .32),
            ([(1.0, 2.7, .1), (.5, 4.4, 1.2), (-.4, 5.9, 2.2), (-1.0, 7.0, 3.0)], .31), ([(1.45, 3.2, .1), (1.9, 5.0, .4), (2.2, 6.9, .3), (2.5, 8.5, .5)], .30), ([(.7, 2.2, 0), (-1.0, 3.6, -.6), (-2.7, 4.6, -1.3), (-3.9, 5.0, -1.7)], .25)]
    sticks = [(trunk[i], trunk[i + 1], radii[i], radii[i + 1]) for i in range(3)]
    for a_ in range(8):                                         # roots that creep out and go under
        a = 2 * np.pi * a_ / 8 + g.normal(0, .2)
        d = np.array([np.cos(a), 0, np.sin(a)])
        e = np.cross(UP, d) * g.normal(0, .5)
        long = g.uniform(1.5, 2.6)
        q = [d * .45 + UP * .65, d * long * .50 + e * .4 + UP * .16, d * long + e - UP * .30]
        sticks += [(q[0], q[1], .30, .19), (q[1], q[2], .19, .08)]
    for pts, r in arms:
        q = way(pts, 5)
        for i in range(2):
            sticks.append((q[i], q[i + 1], r * (1 - .13 * i), r * (1 - .13 * (i + 1))))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), .16)
        q = np.concatenate([p[..., :1], p[..., 1:2] * .30, p[..., 2:]], -1)
        o = o + .11 * noise(q, .62, seed, 3, kind='lump') + .02 * noise(q, .16, seed + 1, 2)
        hole = np.linalg.norm((p - np.array([.30, 1.45, .62])) / [.17, .36, .30], axis=-1) - 1      # a hollow, long healed over
        return np.maximum(o, -hole * .17)
    v, n, tr = carve(f, (-3.1, -.55, -3.1), (4.4, 6., 3.6), .085, None)
    c = np.zeros((len(v), 4))
    c[:, 3] = 1
    c[:, 0] = np.clip(.30 + .70 * nooks(f, v, n, .5, 4), 0, 1)
    c[:, 1] = step(.05, .55, n[:, 1] + .5 * noise(v, .55, 5, 3) + .35 * step(1.6, .1, v[:, 1])) * step(4.6, 2., v[:, 1] + .8 * noise(v, .9, 6, 2))
    uv = np.stack([np.arctan2(v[:, 0] - .55 * np.clip(v[:, 1], 0, 3), v[:, 2]) / (2 * np.pi) * 2, v[:, 1] * .5], 1)
    skins = []
    for off in (.026, .06, .15):
        t2, v2, n2, c2, u2 = kit.thin.used(kit.thin.thinner(v, np.zeros((len(v), 2)), c, tr, off, crumbs=True), v, n, c, uv)
        skins.append((v2, n2, c2, t2, u2))
    mid = np.array([1.2, 0, 0])
    for pts, r in arms:
        q = way(pts, 9)
        t.limb(q[1:], r * .84, .05, 0)
        d_ = unit(q[-1] - q[0])
        for i in range(2, 9):
            for s in (-1, 1):
                d = unit(q[min(i + 1, 8)] - q[i - 1]) * [1, .25, 1]
                e = unit(d * g.uniform(.35, .9) + np.cross(UP, d) * s * g.uniform(.7, 1.1))
                long = g.uniform(1.7, 3.0) * (1.1 - .3 * i / 8)
                foot = q[i]
                m_, tip = foot + e * long * .5 + UP * long * .20, foot + e * long + UP * long * .04
                t.limb(way([foot, m_, tip], 5), .085, .018, 1)
                n_ = int(round(long * 2.9))
                for j in range(n_):
                    u = .22 + .78 * (j + g.random() * .7) / n_
                    at = foot * (1 - u) ** 2 + 2 * m_ * u * (1 - u) + tip * u * u
                    k = (1 if j % 2 else -1) * (1.25 - 1.0 * u) + g.normal(0, .25)
                    w = e * np.cos(k) + np.cross(UP, e) * np.sin(k)
                    lg = 2.0 * g.uniform(.72, 1.08)
                    rim = np.linalg.norm((at + w * lg * .5 - mid)[[0, 2]]) / 6.4
                    hh = np.clip((at[1] - 2.) / 6.5, 0, 1)
                    t.spray(at + UP * g.normal(0, .1), w - UP * (.10 + .34 * rim ** 2 + g.uniform(0, .18)), lg, lg * .98, boxes[3 if rim > .85 and g.random() < .5 else g.integers(3)], roll=g.normal(0, .48),
                            open_=np.clip(.34 + .5 * hh + .28 * rim ** 2, .3, 1), tone=np.clip(.5 + .30 * (.5 - hh) + .2 * (.6 - rim) + g.normal(0, .09), 0, 1))
    leaves = t.cards.got()
    limbs = lambda sd: joined([stick(p if sd[0] > 5 else p[::2], r0, r1, sd[level], **kw) for p, r0, r1, level, kw in t.limbs if sd[level]])
    return [(joined([skins[0], limbs((8, 4))]), leaves), (joined([skins[1], limbs((5, 3))]), fewer_cards(leaves, .55, 1.32, 3)), (joined([skins[2], limbs((4, 0))]), fewer_cards(leaves, .26, 1.85, 4))]

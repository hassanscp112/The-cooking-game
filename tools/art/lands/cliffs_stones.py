"""What is made of stone and wood on the cliffs: the low round wall one camps in, the slabs over the brook, the columns that walk into the sea, boulders, thorn trees the wind has bent,
the flat island far out. Shapes come as (corners, how they face, triangles, corner colour) in the land's own metres; corner colour as in rock.gdshader."""
import numpy as np
from scipy.spatial import Voronoi

import cliffs_shape as shape
import plants
from landkit import carve, curve, line_far, noise, nooks, smax, step, thin_more, unit

WIND = np.array([.97, -.24])                                  # which way it blows, and so which way the trees lean


class Heap:
    """triangles that are put together piece by piece"""

    def __init__(self):
        self.v, self.n, self.t, self.c, self.m = [], [], [], [], 0

    def face(self, p, open_, second=0., tall=1.):
        """a flat piece with any number of corners, seen from where they run against the clock"""
        p = np.asarray(p, float)
        n = np.cross(p[1] - p[0], p[2] - p[0])
        k = len(p)
        self.v.append(p)
        self.n.append(np.tile(n / max(np.linalg.norm(n), 1e-9), (k, 1)))
        self.c.append(np.stack([np.broadcast_to(open_, k), np.broadcast_to(second, k), np.zeros(k), np.broadcast_to(tall, k)], 1))
        self.t.append(np.array([(0, i, i + 1) for i in range(1, k - 1)]) + self.m)
        self.m += k

    def lid(self, p, open_, rim, second, tall):
        """a flat top that is darker along its edge, where the next one stands against it"""
        k = len(p)
        m = p.mean(0)
        q = m + (p - m) * .84
        self.v += [p, q]
        self.n.append(np.tile([0, 1., 0], (2 * k, 1)))
        self.c.append(np.stack([np.repeat([rim, open_], k), np.full(2 * k, second), np.zeros(2 * k), np.full(2 * k, tall)], 1))
        a = np.arange(k)
        b = (a + 1) % k
        self.t.append(np.concatenate([np.stack([a, b, b + k], 1), np.stack([a, b + k, a + k], 1), np.array([(k, k + i, k + i + 1) for i in range(1, k - 1)])]) + self.m)
        self.m += 2 * k

    def block(self, mid, right, half, g, rough=.06, low=.5, high=1., second=0., tall=1., below=True, bevel=0.):
        """a stone with six sides, none of them quite straight. right: which way it is long (x, z), half: half as long, high, deep"""
        r = np.array([right[0], 0, right[1]])
        d = np.array([-right[1], 0, right[0]])
        k = np.array([(x, y, z) for y in (-1, 1) for x, z in ((-1, -1), (1, -1), (1, 1), (-1, 1))], float)
        k = k * half + g.uniform(-1, 1, (8, 3)) * np.asarray(half) * rough * [1, .7, 1.6]
        p = np.asarray(mid) + k[:, :1] * r + k[:, 1:2] * [0, 1, 0] + k[:, 2:] * d
        for q in ((0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            self.face(p[list(q)][::-1], [high, high, low, low], second, tall)
        self.face(p[[4, 5, 6, 7]][::-1], high * .74, np.minimum(np.asarray(second) + .25, 1), tall)
        if below:
            self.face(p[[0, 1, 2, 3]], low * .6, 0, tall)

    def got(self):
        return np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.t), np.clip(np.concatenate(self.c), 0, 1)


# ------------------------------------------------------------ the camp: a wall one sits behind and looks over, open on the side the wind does not come from
RING, THICK = 3.5, .46
OPEN = .80                                                    # half of the gap, as an angle


def camp(ground):
    """low flat stones laid in courses, no gap ever over another. Gives the fine and the plain shape"""
    g = np.random.default_rng(4)
    way = np.arctan2(WIND[1], WIND[0])
    a0, a1 = way + OPEN, way + 2 * np.pi - OPEN
    fine, plain = Heap(), Heap()
    c = shape.CAMP
    before = np.array([a0, a1])
    y = np.zeros(400)                                         # how high it stands so far
    ang = np.linspace(a0, a1, 400)
    foot = ground(np.stack([c[0] + np.cos(ang) * RING, c[1] + np.sin(ang) * RING], 1))
    tall = lambda a: .60 + .26 * np.sin((a - a0) / (a1 - a0) * np.pi) ** .5 + .07 * np.sin(a * 5.3) - .30 * step(.30, .0, np.minimum(a - a0, a1 - a))
    row = 0
    while row < 9:
        cuts, a = [a0], a0
        while a < a1 - .05:
            for _ in range(30):
                b = min(a + g.uniform(.085, .21), a1)
                if a1 - b < .06:
                    b = a1
                if np.abs(before[1:-1] - b).min(initial=9) > .028 or b == a1:
                    break
            cuts.append(b)
            a = b
        high = g.uniform(.095, .15)
        for a, b in zip(cuts[:-1], cuts[1:]):
            m = (a + b) / 2
            here = (ang >= a) & (ang <= b)
            under = y[here].max(initial=y[np.argmin(np.abs(ang - m))])
            if under > tall(m) - .04:
                continue
            hh = high * g.uniform(.82, 1.12)
            base = np.interp(m, ang, foot) - .08 + under
            r = RING + g.normal(0, .02)
            fine.block((c[0] + np.cos(m) * r, base + hh / 2, c[1] + np.sin(m) * r), (-np.sin(m), np.cos(m)), (r * (b - a) / 2 - .006, hh / 2 - .004, THICK / 2 * (1 - .035 * row) + g.uniform(-.03, .03)), g,
                       low=.92, high=g.uniform(.90, 1.), second=g.uniform(0, .42), tall=(under + hh) / 4, below=row > 0)
            y[here] = under + hh
        before = np.array(cuts)
        row += 1
    for k in range(0, 399, 21):                                # from afar one wall in long pieces
        l = min(k + 21, 399)
        m = (ang[k] + ang[l]) / 2
        hh = y[k:l + 1].mean()
        plain.block((c[0] + np.cos(m) * RING, np.interp(m, ang, foot) - .08 + hh / 2, c[1] + np.sin(m) * RING), (-np.sin(m), np.cos(m)), (RING * (ang[l] - ang[k]) / 2 + .01, hh / 2, THICK / 2), g, .03, .6, .95, .2, hh / 4, False)
    for a, r, l in ((2.45, 1.95, .52), (3.75, 2.05, .46), (4.85, 1.90, .40)):      # three flat stones to sit on, not one like the other
        p = np.array([c[0] + np.cos(a) * r, c[1] + np.sin(a) * r])
        for h in (fine, plain):
            h.block((p[0], ground(p[None])[0] + .10, p[1]), (-np.sin(a + .1), np.cos(a + .1)), (l, .17, .24), np.random.default_rng(int(a * 9)), .16, .6, 1., .25, .08)
    return fine.got(), plain.got()


def in_camp(p):
    """0 inside to 1 outside the wall: no tall grass where people sit"""
    return np.linalg.norm(p - shape.CAMP, axis=-1)


# ------------------------------------------------------------ the bridge: three long slabs beside each other
def crossing():
    """where the road goes over the brook, and which way the road runs there"""
    d, s, _ = line_far(shape.ROAD, shape.BROOK)
    i = int(np.argmin(d + 99 * (np.abs(shape.ROAD[:, 1]) > 120)))
    return shape.ROAD[i], unit(shape.ROAD[i + 2] - shape.ROAD[i - 2])


LONG, OVER = 2.35, 1.32                                       # half as long as the slabs are, half as wide as all three


def on_bridge(p):
    """along the road and across it, from its middle"""
    m, way = crossing()
    q = p - m
    return q @ way, q @ np.array([-way[1], way[0]])


def bridge(y, up):
    """y: how high its upper side lies, up: how much the road climbs there"""
    g = np.random.default_rng(9)
    m, way = crossing()
    side = np.array([-way[1], way[0]])
    h = Heap()
    for k, (o, w, l, s) in enumerate(((-.90, .40, 1.0, .10), (-.02, .43, .94, -.12), (.87, .41, 1.04, .05))):
        p = m + side * o + way * s
        h.block((p[0], y - .13 + (-.012, .010, -.004)[k], p[1]), way, (LONG * l, .13, w), g, .05, .45, 1., .12, .10)
    for e in (-1, 1):                                          # what they rest on: two rows of big stones at each bank
        for row in range(4):
            a = -1.55
            while a < 1.5:
                w = g.uniform(.24, .42)
                p = m + side * (a + w) + way * e * (1.55 + .10 * g.random() - .08 * row)
                h.block((p[0], y - .27 - .15 - .29 * row, p[1]), side, (w - .012, .145, .34), g, .10, .4, .8, .35, .05)
                a += 2 * w
    v, n, t, c = h.got()
    v[:, 1] += up * ((v[:, [0, 2]] - m) @ way)
    return v, n, t, c


# ------------------------------------------------------------ columns of dark stone that go down into the sea like stairs. Cooled lava cracks like this; the real ones: Antrim and Staffa
STEPS = curve([(-9, 181), (-18, 177), (-30, 171), (-42, 167), (-55, 166)], .5)
WIDE = 1.12


def columns():
    g = np.random.default_rng(12)
    lo, hi = STEPS.min(0) - 12, STEPS.max(0) + 12
    nx, nz = ((hi - lo) / [WIDE, WIDE * .866]).astype(int)
    p = np.array([(lo[0] + (i + .5 * (j % 2)) * WIDE, lo[1] + j * WIDE * .866) for j in range(nz) for i in range(nx)])
    p += g.normal(0, .125, p.shape)
    d, s, side = line_far(p, STEPS)
    long = len(STEPS) * .5
    u = s * .5 / long
    d = d + 1.6 * noise(p, 7, 141, 2)
    half = 6.2 - 1.8 * u
    h = np.interp(u, [0, .12, .3, .55, .8, 1.], [8.6, 6.4, 3.9, 2.1, .7, -1.8]) - .055 * np.maximum(d, 0) ** 1.75
    h += .9 * noise(p, 5, 142, 2) + g.normal(0, .11, len(p))
    h = np.round(h / .42) * .42 + g.normal(0, .025, len(p))
    there = (d < half) & (h > -2.6) & (u < .995)
    vor = Voronoi(p)
    heap = Heap()
    tops = []
    for _ in range(4):                                         # none stands alone
        near_ = np.zeros(len(p))
        for a, b in vor.ridge_points:
            near_[a] += there[b]
            near_[b] += there[a]
        there &= near_ >= 3
    near = {}
    for (a, b), r in zip(vor.ridge_points, vor.ridge_vertices):
        near.setdefault(a, []).append((b, r))
        near.setdefault(b, []).append((a, r))
    for i in np.nonzero(there)[0]:
        ring = vor.regions[vor.point_region[i]]
        if -1 in ring:
            continue
        q = vor.vertices[ring]
        q = q[np.argsort(np.arctan2(*(q - p[i]).T[::-1]))][::-1]      # so that its top looks up
        tops.append((*p[i], h[i]))
        lean = g.normal(0, .03, 2)
        y = h[i] + (q - p[i]) @ lean
        bright = g.uniform(.86, 1.)
        lichen = np.clip(step(2.2, 4.6, h[i]) * (.35 + .6 * noise(p[i:i + 1], 4, 143, 2)[0] + g.uniform(-.12, .12)), 0, .9)
        heap.lid(np.stack([q[:, 0], y, q[:, 1]], 1), bright, .50 * bright, lichen, .5)
        for b, r in near[i]:
            low = h[b] if there[b] else -5.
            if -1 in r or low >= h[i] - .03:
                continue
            e = vor.vertices[r]
            if (e[1, 0] - e[0, 0]) * (p[i, 1] - e[0, 1]) - (e[1, 1] - e[0, 1]) * (p[i, 0] - e[0, 0]) < 0:
                e = e[::-1]
            y2 = h[i] + (e - p[i]) @ lean
            drop = h[i] - low
            o = float(np.clip(1 - .16 * drop, .45, .8))
            heap.face([(e[0, 0], y2[0], e[0, 1]), (e[1, 0], y2[1], e[1, 1]), (e[1, 0], low - .05, e[1, 1]), (e[0, 0], low - .05, e[0, 1])], [bright * .85, bright * .85, o * .6, o * .6], 0., .5)
    return heap.got(), np.array(tops)


def stand_on(tops, q, h, lift=0.):
    """the columns' tops put into a table of heights"""
    from scipy.spatial import cKDTree
    lo, hi = tops[:, :2].min(0) - 1, tops[:, :2].max(0) + 1
    m = (q[..., 0] > lo[0]) & (q[..., 0] < hi[0]) & (q[..., 1] > lo[1]) & (q[..., 1] < hi[1])
    d, i = cKDTree(tops[:, :2]).query(q[m])
    out = h.copy()
    out[m] = np.where(d < WIDE * .62, np.maximum(h[m], tops[i, 2] + lift), h[m])
    return out


# ------------------------------------------------------------ boulders
def boulder(seed, size=(1., .62, .8)):
    """a block that fell from the wall and that the sea has rounded"""
    g = np.random.default_rng(seed)
    cuts = [(unit(g.normal(0, 1, 3) * [1, .5, 1]), g.uniform(.60, .84)) for _ in range(6)]

    def f(p):
        q = p / np.array(size)
        o = (np.linalg.norm(q, axis=-1) - 1) * .7
        for n_, d_ in cuts:
            o = smax(o, (q @ n_ - d_) * .7, .07)
        return np.maximum(o + .09 * noise(p, .9, seed, 3), -.35 - p[..., 1])
    v, n, t = carve(f, (-1.3, -.45, -1.3), (1.3, 1.1, 1.3), .075, 0)
    col = lambda v, n: np.stack([.42 + .58 * nooks(f, v, n, .8), step(.55, .95, n[:, 1] + .5 * noise(v, .5, seed + 2, 2)), 0 * v[:, 0], 0 * v[:, 0] + .1], 1)
    out = []
    for off in (.02, .06, .13):
        out.append(thin_more(v, n, col(v, n), t, off))         # triangles, corners, how they face, colour
    return out


# ------------------------------------------------------------ thorn trees
def leaf_sheet(land):
    def leaves(tones, many, berries):
        def draw(d, n, g):
            for _ in range(9):                                 # thin twigs under it
                a = g.uniform(-2.9, -.2)
                r = g.uniform(.25, .46) * n
                d.line([(n * .5, n * .62), (n * .5 + np.cos(a) * r, n * .62 + np.sin(a) * r * .9)], (58, 50, 44, 255), 2)
            for i in range(many):
                a, r = g.random() * 2 * np.pi, g.random() ** .55 * n * .46
                x, y = n * .5 + np.cos(a) * r, n * .5 + np.sin(a) * r * .86
                w = g.uniform(1.8, 3.6)
                c = np.array(tones[g.integers(len(tones))]) * (.62 + .5 * i / many) * (1.08 - .3 * y / n)
                d.polygon([(x - w, y), (x - w * .1, y - w * .8), (x + w, y + g.uniform(-1, 1)), (x, y + w * .8)], tuple(int(q) for q in np.clip(c, 0, 255)) + (255,))
            for _ in range(berries):
                a, r = g.random() * 2 * np.pi, g.random() ** .6 * n * .40
                x, y = n * .5 + np.cos(a) * r, n * .5 + np.sin(a) * r * .86
                d.rectangle([x, y, x + 1.5, y + 1.5], (126, 46, 38, 255))
        return draw
    s = plants.Sheet(2, 1, 128, seed=31)
    s.cell(0, 0, leaves([(84, 98, 50), (72, 86, 44), (98, 108, 58), (62, 74, 40)], 620, 26))
    s.cell(1, 0, leaves([(92, 100, 54), (80, 90, 46), (108, 108, 62), (66, 76, 42)], 430, 12))
    land.picture('thorn.png', s.done(), True)
    return s


def thorn(land, name, seed, tall, wide, s):
    """an old hawthorn: the wind from the sea has combed all of it to one side. Leans along +x; `yaw` turns that with the wind"""
    one = plants.leafy_tree(seed, tall, wide, [s.box(0, 0), s.box(1, 0)], trunk=.17, lumps=15, cards=9, card=wide * .24, fork=.34, flat=.55)

    def bend(v):
        k = np.clip(v[:, 1] / tall, 0, 1.3)
        w = v.copy()
        w[:, 0] = v[:, 0] * (1 + .28 * k) + tall * .62 * k ** 1.5
        w[:, 1] = v[:, 1] * (1 - .16 * k) - .20 * np.maximum(-v[:, 0] - .1 * wide, 0) * k + .05 * v[:, 0] * k      # and cut it off slantwise on the side it comes from
        return w
    v, n, uv, c, t = one['leaves']
    names = []
    for i, (off, part, big) in enumerate(((.02, 1., 1.), (.07, .45, 1.45))):
        t2, v2, n2, c2 = thin_more(one['v'], one['n'], one['c'], one['t'], off)
        land.shape('%s_wood%d' % (name, i), bend(v2), n2, t2, 'thornwood', c2, None, kind=True)
        l = (v, n, uv, c, t) if part == 1. else plants.fewer_cards((v, n, uv, c, t), part, big)
        land.shape('%s_leaves%d' % (name, i), bend(l[0]), l[1], l[4], 'thorn', l[3], l[2], kind=True)
        names.append(['%s_wood%d' % (name, i), '%s_leaves%d' % (name, i)])
    return names


# ------------------------------------------------------------ a flat island far out, and a rock beside it
def isles():
    """nobody goes there: a wall all round and a green back. Gives for each: its number, the line round it, how high its edge is there, its middle, how high that is"""
    for k, (x, z, a, b, turn, h, seed) in enumerate(((-1660., -560., 235., 64., 1.25, 44., 3), (-1500., -905., 34., 21., .4, 26., 5))):
        w = np.linspace(0, 2 * np.pi, 400)
        r = 1 + .16 * noise(np.stack([np.cos(w), np.sin(w)], 1), .7, seed, 3) + .05 * noise(np.stack([np.cos(w), np.sin(w)], 1), .16, seed + 1, 2)
        q = np.stack([np.cos(w) * a * r, -np.sin(w) * b * r], 1)
        c, s = np.cos(turn), np.sin(turn)
        l = np.array([x, z]) + np.stack([q[:, 0] * c - q[:, 1] * s, q[:, 0] * s + q[:, 1] * c], 1)
        top = h * (.72 + .30 * step(-1, 1, q[:, 0] / a) + .10 * noise(l, 60, seed + 2, 2))
        yield k, l, top, np.array([x, z]), h

"""What stands in the black volcanic land: a wall of basalt columns, blocks of lava, pillows of moss, small plants, a turf hut, plank ways, and the skins of the pools."""
import cv2
import mapbox_earcut as earcut
import numpy as np
from scipy.spatial import Voronoi

import volcanic_shape as shape
from landbuild import Land                                      # noqa: F401
from landkit import NEAR, at, carve, line_far, nooks, noise, smin, step, thin_more, unit
from plants import Cards, Sheet, _line, grass_tuft

UP = np.array([0., 1, 0])


class Heap:
    """flat faces, one after the other"""

    def __init__(self):
        self.v, self.n, self.c, self.t, self.k = [], [], [], [], 0

    def face(self, m, n, c):
        """m: corners round a flat face, n: which way it looks, c: a colour, or one for each corner"""
        m = np.asarray(m, float)
        tr = [[0, j, j + 1] for j in range(1, len(m) - 1)]
        w = sum(np.cross(m[b] - m[a], m[c_] - m[a]) for a, b, c_ in tr)
        if w @ n < 0:                                           # which way round: like the shared shapes, against the clock from outside
            tr = [[a, c_, b] for a, b, c_ in tr]
        self.v.append(m)
        self.n.append(np.tile(n, (len(m), 1)))
        self.c.append(np.broadcast_to(np.asarray(c, float), (len(m), 4)))
        self.t.append(np.array(tr) + self.k)
        self.k += len(m)

    def slab(self, mid, half, col, turn=np.eye(3), skip=()):
        """a plank: its middle, half its sizes, its own axes as columns"""
        mid, half = np.asarray(mid, float), np.asarray(half, float)
        for a in range(3):
            for s in (-1, 1):
                if (a, s) in skip:
                    continue
                e = np.eye(3)
                b, d = e[(a + 1) % 3], e[(a + 2) % 3]
                q = np.array([e[a] * s * half + b * i * half + d * j * half for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
                self.face(q @ turn.T + mid, turn @ (e[a] * s), col)

    def got(self):
        return np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.t), np.concatenate(self.c)


# ------------------------------------------------------------ basalt
def columns(land, ground, seed=5, pitch=1.5):
    """the wall of columns: six-sided pillars as cooling lava breaks, each solid from a bottom to a top. Only faces are made that a neighbour does not hide. In the
    bay with the waterfall the front ones hang, and what fell from them stands in broken steps at the foot. Gives (x, z, top) of all, for the shade"""
    g = np.random.default_rng(seed)
    a, b = shape.CLIFF
    lo, hi = np.array([128., -128]), np.array([206., 34])
    rows = np.arange(lo[1], hi[1], pitch * .866)
    p = np.concatenate([np.stack([np.arange(lo[0], hi[0], pitch) + (i % 2) * pitch / 2, np.full(len(np.arange(lo[0], hi[0], pitch)), z)], 1) for i, z in enumerate(rows)])
    p += g.normal(0, pitch * .15, p.shape)
    d, s, k = line_far(p, shape.FRONT)
    t = d * k
    m = (t > -9.5) & (t < 5.2) & (s > a - 14) & (s < b + 14)
    p, t, s = p[m], t[m], s[m]
    vor = Voronoi(p)
    fall_s = shape.along_front(*shape.FALL)
    ends = np.clip(np.minimum(s - (a - 14), (b + 14) - s) / 16, 0, 1)      # to both ends the wall sinks into the loose lava
    low = at(ground, p, NEAR)
    base = shape.basin(p)
    high = shape.lava_top(p) + .35 + .55 * noise(p, 7, 301, 3) + g.uniform(-.35, .35, len(p))
    bay = np.exp(-((s - fall_s) / 17) ** 4)
    top = np.where(t > .9 + 1.1 * noise(p, 5, 302, 2), high, -99.)
    front = (t <= 2.4) & (top > 0)
    top = np.where(front, top - g.choice([0, 0, .5, 1.1, 2.4], len(p)) * (1 - bay * .7), top)
    # broken ones before it, like steps
    reach = np.clip(1 + t / (3.2 + 4.2 * (1 - bay) * (.6 + .5 * noise(p, 11, 303, 2))), 0, 1)
    stump = base - .6 + (high - base) * .62 * reach ** 1.7 * g.uniform(.55, 1.0, len(p)) + g.uniform(0, .5, len(p))
    path = np.exp(-((s - fall_s) / 4.2) ** 4) * step(-9, -4.5, t)
    top = np.where(top < 0, np.where(reach > .02, stump * (1 - path) + (base - .9) * path, -99.), top)
    notch = np.exp(-((s - fall_s) / 1.9) ** 4)
    top -= np.where(t > .3, notch * 1.1, 0)
    top = np.where(t > .3, base + (top - base) * (.25 + .75 * ends), top)
    bottom = np.full(len(p), -99.)
    hang = (t > -.9) & (t < 2.0) & (bay > .35)
    bottom = np.where(hang, base + 6.5 + 4.2 * noise(p, 6, 304, 2) + g.uniform(-1.4, 1.4, len(p)) + (1 - bay) * -6 + 2.5 * np.clip(t, -1, 1), bottom)
    top = np.where(hang & (t < .9), high - g.uniform(0, 2.2, len(p)), top)
    top[top < low - .2] = -99
    tone = g.uniform(.76, 1.0, len(p))
    inner = np.zeros(len(p), bool)
    parts = [Heap() for _ in range(5)]
    piece = np.clip(((s - s.min()) / (s.max() - s.min()) * 5).astype(int), 0, 4)
    cells = {}
    for (i, j), r in zip(vor.ridge_points, vor.ridge_vertices):
        if -1 in r:
            inner[i] = inner[j] = True                         # at the edge of the net: no cell
            continue
        cells.setdefault(i, []).append((j, r))
        cells.setdefault(j, []).append((i, r))
    made = np.zeros(len(p), bool)
    for i in range(len(p)):
        if inner[i] or top[i] < -50 or i not in cells:
            continue
        ring = [r for _, r in cells[i]]
        q = vor.vertices[vor.regions[vor.point_region[i]]]
        if len(q) < 3 or np.abs(q - p[i]).max() > 4:
            continue
        made[i] = True
        h = parts[piece[i]]
        ti, bi = top[i], bottom[i]
        for j, r in cells[i]:
            e = vor.vertices[r]
            tj, bj = (top[j], bottom[j]) if not inner[j] else (-99., -99.)
            foot = min(at(ground, e, NEAR).min(), low[i]) - .5
            spans = []
            if ti > tj:
                spans.append((max(tj, bi, foot), ti))
            if bj > bi and bj > foot and tj > -50:
                spans.append((max(bi, foot), min(bj, ti)))
            o = e.mean(0) - p[i]
            n = np.array([-(e[1] - e[0])[1], 0, (e[1] - e[0])[0]])
            n = unit(n * np.sign(n[0] * o[0] + n[2] * o[1]))
            back = np.clip(1 - (1.6 - t[i]) * 0, .4, 1)
            for y0, y1 in spans:
                if y1 - y0 < .05:
                    continue
                dark = lambda y: tone[i] * back * (.62 + .38 * step(0, 5, y - base[i])) * (1 - .40 * bay[i] * step(1.6, 2.6, t[i]) * step(3.5, -1, y - (base[i] + 6.5)))
                if y1 - y0 > 3 and t[i] > -1:                    # moss hangs over the upper edge
                    ym = y1 - g.uniform(.4, 1.2)
                    h.face([(e[0, 0], ym, e[0, 1]), (e[1, 0], ym, e[1, 1]), (e[1, 0], y1, e[1, 1]), (e[0, 0], y1, e[0, 1])], n, [[dark(ym), .10, 0, 1], [dark(ym), .10, 0, 1], [dark(y1), .72, 0, 1], [dark(y1), .72, 0, 1]])
                    y1 = ym
                c0, c1 = [dark(y0), 0, 0, 1], [dark(y1), .10 if t[i] > -1 else .3 * (g.random() < .3), 0, 1]
                h.face([(e[0, 0], y0, e[0, 1]), (e[1, 0], y0, e[1, 1]), (e[1, 0], y1, e[1, 1]), (e[0, 0], y1, e[0, 1])], n, [c0, c0, c1, c1])
        moss = .95 if t[i] > 1.2 else (.75 if g.random() < .45 else .15)
        h.face(np.column_stack([q[:, 0], np.full(len(q), ti), q[:, 1]]), UP, (min(tone[i] * 1.1, 1), moss, 0, 1))
        if bi > -50:
            h.face(np.column_stack([q[:, 0], np.full(len(q), bi), q[:, 1]]), -UP, (.46, 0, 0, 1))
    for i, h in enumerate(parts):
        if h.k:
            v, n, t_, c = h.got()
            c = np.array(c)
            c[:, 3] = np.clip((v[:, 1] - at(ground, v[:, [0, 2]], NEAR)) / 40, 0, 1)
            land.shape('columns_%d' % i, v, n, t_, 'basalt', c)
    return np.column_stack([p[made], top[made]])


def prisms(land):
    """a piece of a fallen column, lying"""
    for i, (long, r) in enumerate(((1.5, .62), (.8, .66))):
        g = np.random.default_rng(40 + i)
        a = (np.arange(6) + g.uniform(-.16, .16, 6)) / 6 * 2 * np.pi
        ring = np.stack([np.cos(a), np.sin(a)], 1) * r * g.uniform(.86, 1.1, (6, 1))
        h = Heap()
        e = [np.column_stack([np.full(6, s * long + (g.uniform(-.12, .12, 6))), ring[:, 1] + r * .55, ring[:, 0]]) for s in (-1, 1)]
        for k in range(6):
            j = (k + 1) % 6
            m = np.array([e[0][k], e[0][j], e[1][j], e[1][k]])
            n = unit(np.array([0, ring[k, 1] + ring[j, 1], ring[k, 0] + ring[j, 0]]))
            h.face(m, n, (.6 + .4 * step(-.4, .5, n[1]), .8 * step(.55, .9, n[1]), 0, 1))
        for s, q in zip((-1, 1), e):
            h.face(q, np.array([s, 0, 0.]), (.8, 0, 0, 1))
        v, n, t, c = h.got()
        land.shape('prism%d' % i, v, n, t, 'boulder', c, kind=True)


def blocks(land):
    """lava that froze while it was still being pushed: jagged lumps with holes (block0 to 2), and cushions of moss that have grown over such lumps (pillow0 to 2)"""
    for i in range(3):
        flat = np.array([[1.15, .95, 1.], [.95, 1.25, .8], [1.4, .7, 1.05]][i])
        g = np.random.default_rng(60 + i)
        cuts = [(unit(g.normal(0, 1, 3) * [1, .8, 1]), g.uniform(.62, .88)) for _ in range(7)]

        def f(p, i=i, flat=flat, cuts=cuts):
            q = p / flat
            o = (np.linalg.norm(q, axis=-1) - 1) * .75
            for n, d in cuts:
                o = np.maximum(o, (q @ n - d) * .8)
            return np.maximum(o + .16 * noise(p, .8, 60 + i, 3, kind='lump') + .04 * noise(p, .2, 65 + i, 2), -.55 - p[..., 1])
        v, n, t = carve(f, (-1.9, -.6, -1.9), (1.9, 1.7, 1.9), .075, .02)
        c = np.stack([.35 + .65 * nooks(f, v, n, .7, 4), step(.45, .95, n[:, 1] + .5 * noise(v, .7, 68, 3)) * .9, 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
        for j, off in enumerate((.035, .11, .30)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('block%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
    for i in range(3):                                         # what a lava front is made of: a heap of such lumps, as wide as a cart is long
        g = np.random.default_rng(160 + i)
        parts = []
        for k, a in enumerate(np.arange(9) * 2.4 + i):
            c = np.array([np.cos(a), 0, np.sin(a)]) * .82 * np.sqrt(k) + [0, g.uniform(-.25, .25) + .42 * np.exp(-k / 3), 0]
            parts.append((c, g.uniform(.72, 1.25), [(unit(g.normal(0, 1, 3)), g.uniform(.58, .86)) for _ in range(6)]))

        def f(p, parts=parts, i=i):
            o = np.full(p.shape[:-1], 9.)
            for c, r, cuts in parts:
                q = (p - c) / r
                b = (np.linalg.norm(q, axis=-1) - 1) * .8
                for n, d in cuts:
                    b = np.maximum(b, q @ n - d)
                o = np.minimum(o, b * r)
            return np.maximum(o + .20 * noise(p, .9, 164 + i, 3, kind='lump'), -.75 - p[..., 1])
        v, n, t = carve(f, (-3.6, -.8, -3.6), (3.6, 2.2, 3.6), .13, .03)
        c = np.stack([.25 + .75 * nooks(f, v, n, 1.0, 4), step(.62, .97, n[:, 1] + .5 * noise(v, 1.1, 168, 3)) * .9, 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
        for j, off in enumerate((.08, .24, .62)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('rubble%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
    for i in range(3):
        g = np.random.default_rng(70 + i)
        lumps = [(np.array([np.cos(a) * r, g.uniform(-.1, .22), np.sin(a) * r]), g.uniform(.42, .74)) for a, r in zip(np.arange(6) * 2.4 + g.random() * 3, np.linspace(.0, .95, 6) * g.uniform(.8, 1.1, 6))]

        def f(p, lumps=lumps, i=i):
            o = np.full(p.shape[:-1], 9.)
            for c, r in lumps:
                o = smin(o, np.linalg.norm((p - c) * [1, 1.35, 1], axis=-1) - r, .10)
            o = o + .10 * noise(p, .75, 74 + i, 3) + .02 * noise(p, .18, 77 + i, 2)
            return np.maximum(o, -.4 - p[..., 1])
        v, n, t = carve(f, (-1.9, -.45, -1.9), (1.9, 1.2, 1.9), .07, .016)
        o = nooks(f, v, n, .7, 4)
        c = np.stack([.22 + .78 * o, step(-.35, .15, n[:, 1] + .25 * noise(v, .4, 79, 2)), 0 * o, 0 * o + 1], 1)
        for j, off in enumerate((.026, .10, .30)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('pillow%d_%d' % (i, j), v2, n2, t2, 'pillow', c2, kind=True)


# ------------------------------------------------------------ small plants
def cotton(d, n, g):
    """cottongrass: thin stalks with a tuft of white wool that the wind pulls to one side"""
    for _ in range(26):
        x = n * (.5 + g.normal(0, .13))
        _line(d, (x, n - 1), (x + g.normal(0, 13), n * (1 - g.uniform(.18, .42))), np.array((92, 96, 52)) * g.uniform(.7, 1.2), 2)
    for i in range(11):
        x = n * (.12 + .76 * (i + .5) / 11) + g.normal(0, 3)
        h = n * g.uniform(.58, .90)
        e = np.array([x + g.uniform(0, 8), n - h])
        _line(d, (n * .5 + (x - n * .5) * .45, n - 1), e, (104, 98, 62), 2)
        for k in range(14):
            q = e + [g.uniform(-1, 6) + k * .12, g.normal(2, 2.0)]
            c = np.array((206, 204, 192)) * g.uniform(.78, 1.02)
            d.ellipse([q[0] - 1.9, q[1] - 1.4, q[0] + 1.9, q[1] + 1.4], fill=tuple(int(v) for v in np.clip(c, 0, 255)) + (255,))


def willow(leaf, stem=(70, 58, 48)):
    """a knee-high bush that crouches from the wind"""
    def draw(d, n, g):
        for i in range(15):
            a = g.uniform(-1.25, 1.25)
            p, v = np.array([n * .5 + g.normal(0, 5), n - 1.]), np.array([np.sin(a), -np.cos(a)])
            for k in range(int(g.uniform(9, 16))):
                q = p + v * n * .040
                if q[1] > n - 2:
                    break
                _line(d, p, q, np.array(stem) * g.uniform(.8, 1.2), 2 if k < 5 else 1)
                p, v = q, unit(v + g.normal(0, .16, 2) + [0, .02])
                if k > 1:
                    for _ in range(4):
                        o = p + g.normal(0, 4.4, 2)
                        c = np.array(leaf[g.integers(len(leaf))]) * g.uniform(.72, 1.15)
                        d.ellipse([o[0] - 2.4, o[1] - 1.7, o[0] + 2.4, o[1] + 1.7], fill=tuple(int(x) for x in np.clip(c, 0, 255)) + (255,))
    return draw


def cushion(dots, leaf, many=150):
    """a mat of small round flowers, seen from above"""
    def draw(d, n, g):
        a = np.linspace(0, 2 * np.pi, 40, endpoint=False)
        rag = .40 + .035 * np.sin(a * 3 + g.random() * 6) + .03 * np.sin(a * 7 + g.random() * 6) + g.normal(0, .012, 40)
        d.polygon([(n * (.5 + np.cos(q) * r), n * (.5 + np.sin(q) * r)) for q, r in zip(a, rag)], fill=tuple(int(v * .8) for v in leaf[0]) + (255,))
        for i in range(760):
            q, r = g.random() * 2 * np.pi, .42 * np.sqrt(g.random())
            o = n * (.5 + np.array([np.cos(q), np.sin(q)]) * r)
            c = np.array(leaf[g.integers(len(leaf))]) * g.uniform(.65, 1.15)
            d.ellipse([o[0] - 2.2, o[1] - 2.2, o[0] + 2.2, o[1] + 2.2], fill=tuple(int(v) for v in np.clip(c, 0, 255)) + (255,))
        for i in range(many):
            q, r = g.random() * 2 * np.pi, .39 * g.random() ** .62
            o = n * (.5 + np.array([np.cos(q), np.sin(q)]) * r)
            c = np.array(dots[g.integers(len(dots))]) * g.uniform(.80, 1.08)
            d.ellipse([o[0] - 2.3, o[1] - 2.3, o[0] + 2.3, o[1] + 2.3], fill=tuple(int(v) for v in np.clip(c, 0, 255)) + (255,))
    return draw


def mat(box, wide, tall):
    """a low round heap that wears such a picture"""
    u0, v0, u1, v1 = box
    v, uv, n = [[0, tall, 0]], [[(u0 + u1) / 2, (v0 + v1) / 2]], [[0, 1., 0]]
    for r, y in ((.55, .80), (1., -.10)):
        for a in np.arange(9) / 9 * 2 * np.pi:
            c, s = np.cos(a), np.sin(a)
            v.append([c * r * wide, y * tall, s * r * wide])
            uv.append([(u0 + u1) / 2 + c * r * (u1 - u0) * .45, (v0 + v1) / 2 + s * r * (v1 - v0) * .45])
            n.append([c * r * .8, 1., s * r * .8])
    t = [[0, 1 + i, 1 + (i + 1) % 9] for i in range(9)]
    for i in range(9):
        a, b, c, e = 1 + i, 1 + (i + 1) % 9, 10 + i, 10 + (i + 1) % 9
        t += [[a, c, e], [a, e, b]]
    c = np.tile([1., 0, .5, 1.], (19, 1))
    c[10:, 0] = .6
    return np.array(v, float), unit(np.array(n)), np.array(uv), c, np.array(t)


def plants(land):
    s = Sheet(4, 2)
    s.cell(0, 0, cotton)
    s.cell(1, 0, grass_tuft([(104, 112, 44), (84, 94, 38), (128, 130, 56), (70, 80, 36)], 30, .80, .42))
    s.cell(2, 0, grass_tuft([(112, 108, 86), (92, 88, 68), (128, 124, 102), (76, 73, 57)], 30, .85, .40, heads=[(120, 115, 94), (100, 94, 76)]))
    s.cell(3, 0, willow([(108, 116, 82), (86, 96, 64), (128, 134, 104), (72, 82, 54)]))
    s.cell(0, 1, cushion([(176, 108, 136), (152, 88, 118), (190, 130, 152)], [(70, 84, 40), (54, 68, 34), (88, 98, 48)]))
    s.cell(1, 1, cushion([(126, 92, 138), (106, 76, 120), (146, 112, 152)], [(62, 70, 42), (50, 58, 36), (80, 78, 46)]))
    s.cell(2, 1, willow([(92, 74, 54), (84, 84, 54), (98, 84, 58), (70, 72, 46)], (60, 48, 44)))
    land.picture('plants.png', s.done(), True)
    # three pictures stand like the sides of a triangle: from above there is never a cross
    for name, cell, wide, tall in (('pink', (0, 1), .21, .10), ('thyme', (1, 1), .26, .07)):
        v, n, uv, c, t = mat(s.box(*cell), wide, tall)
        land.shape(name, v, n, t, 'plants', c, uv, kind=True)
    for name, cell, wide, tall, out in (('cotton', (0, 0), .27, .52, .08), ('sedge', (1, 0), .27, .42, .08), ('straw', (2, 0), .30, .50, .09), ('willow', (3, 0), .62, .80, .20),
                                        ('birch', (2, 1), .58, .72, .18)):
        k = Cards()
        for i in range(3):
            a = 2 * np.pi * i / 3 + .3
            o, e = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
            k.add(o * out + (0, -.03, 0), e * wide, (o[0] * .10 * tall, tall, o[2] * .10 * tall), s.box(*cell), face=(o[0] * .3, 1, o[2] * .3), col=(.55, 0, 0, 1), top=(1, 1, 1, 1))
        v, n, uv, c, t = k.got()
        land.shape(name, v, n, t, 'plants', c, uv, kind=True)


# ------------------------------------------------------------ made by people: planks, a hut
def planks(land):
    """two metres of a plank way: boards laid across two beams that one hardly sees"""
    for j in range(3):
        g = np.random.default_rng(130 + j)
        h, plain = Heap(), Heap()
        for i in range(7):
            x = -1 + (i + .5) * 2 / 7
            a = g.normal(0, .018)
            turn = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
            h.slab((x + g.normal(0, .006), g.normal(0, .007), g.normal(0, .035)), (.128, .024, .66 + g.normal(0, .03)), (g.uniform(.62, 1.0), 0, 0, 1), turn, skip=((1, -1),))
        for s in (-.42, .42):
            h.slab((0, -.10, s), (1.02, .075, .06), (.34, 0, 0, 1), skip=((1, 1), (1, -1)))
        plain.slab((0, -.02, 0), (1.0, .045, .66), (.8, 0, 0, 1), skip=((1, -1),))
        for name, q in (('plank%d_0' % j, h), ('plank%d_1' % j, plain)):
            v, n, t, c = q.got()
            land.shape(name, v, n, t, 'planks', c, np.stack([v[:, 0] * .5 + j * .3, v[:, 2] * .5], 1), kind=True)


def hut(land, name='hut', wide=2.0, deep=3.0, tall=1.80, seed=7):
    """a turf house: walls as thick as an arm is long, of stones below and cut turf above, a grass roof that grows down to them, and a front of old tarred boards with a
    low door and one small pane. The front looks to +z. Gives where its window and its chimney are"""
    ridge = tall + 1.55

    def body(p):
        x, y, z = p[..., 0], p[..., 1], p[..., 2]
        out = wide + .95 - .16 * y                            # the walls lean in
        o = np.maximum(np.abs(x) - out, np.maximum(np.abs(z + .25) - deep - .55 + .10 * y, y - tall - .1))
        roof = np.maximum((y - ridge + (np.abs(x) * .80 - .10 * np.exp(-(x / .5) ** 2))) * .78, np.abs(z + .25) - deep - .45 + .05 * y)
        roof = np.maximum(roof, np.abs(x) - out - .12)
        o = smin(o, roof, .30)
        o = o + .10 * noise(p, 1.1, seed, 3) + .035 * noise(p, .30, seed + 1, 2)
        o = np.maximum(o, -.5 - y)
        front = np.maximum(np.abs(x) - wide, (y - ridge + .30 + np.abs(x) * .80) * .78)      # the hollow in which the boards stand
        return np.maximum(o, -np.maximum(front, 2.05 - z))
    v, n, t = carve(body, (-wide - 1.5, -.6, -deep - 1.4), (wide + 1.5, ridge + .5, deep + 1.0), .085, .016)
    o = nooks(body, v, n, .9, 4)
    stones = step(.75, .5, n[:, 1]) * step(1.15, .85, v[:, 1] + .25 * noise(v, .8, seed + 3, 2))
    grass = np.clip(step(1.0, 1.35, v[:, 1] + .25 * noise(v, .8, seed + 3, 2)) + step(.5, .8, n[:, 1]), 0, 1)
    c = np.stack([.30 + .70 * o, np.clip(grass - stones, 0, 1), 0 * o, np.clip(v[:, 1] / 40, 0, 1)], 1)
    names = []
    for j, off in enumerate((.022, .10)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('%s_b%d' % (name, j), v2, n2, t2, 'turf', c2, kind=True)
    h = Heap()
    g = np.random.default_rng(seed)
    z0 = 2.14
    door, win = -.62, .72
    many = 15
    for i in range(many):                                     # upright boards, tarred nearly black
        x0, x1 = -wide - .05 + (2 * wide + .1) * i / many, -wide - .05 + (2 * wide + .1) * (i + 1) / many
        x = (x0 + x1) / 2
        y1 = [ridge - .22 - abs(q) * .80 for q in (x0 + .008, x1 - .008)]
        y0 = 1.62 if abs(x - door) < .42 else (1.42 if abs(x - win) < .30 else -.3)
        z = z0 + g.normal(0, .008)
        col = (g.uniform(.55, .95), 0, 0, 1)
        spans = [(y0, None)] + ([(-.3, .86)] if abs(x - win) < .30 else [])
        for a, b in spans:
            ya, yb = (y1 if b is None else (b, b))
            h.face([(x0 + .008, a, z), (x1 - .008, a, z), (x1 - .008, yb, z), (x0 + .008, ya, z)], np.array([0, 0, 1.]), col)
            h.face([(x0 + .008, a, z), (x0 + .008, a, z - .05), (x0 + .008, ya, z - .05), (x0 + .008, ya, z)], np.array([-1., 0, 0]), (.4, 0, 0, 1))
    h.face([(-wide, -.3, z0 - .06), (wide, -.3, z0 - .06), (0, ridge, z0 - .06)], np.array([0, 0, 1.]), (.16, 0, 0, 1))
    pale = lambda: (g.uniform(.8, 1.), 1, 0, 1)
    for i in range(4):                                         # the door, of paler boards
        h.slab((door - .315 + i * .21, .76, z0 - .035), (.100, .84, .02), pale())
    for s in (-1, 1):
        h.slab((door + s * .47, .78, z0 + .03), (.055, .90, .045), pale())
        h.slab((win + s * .30, 1.14, z0 + .03), (.045, .32, .04), pale())
    h.slab((door, 1.70, z0 + .045), (.56, .065, .06), pale())
    h.slab((win, 1.45, z0 + .04), (.38, .05, .05), pale())
    h.slab((win, .84, z0 + .06), (.40, .045, .08), pale())
    h.slab((door + .27, .80, z0 + .01), (.02, .07, .02), (.5, 0, 0, 1))
    for s in (-1, 1):                                          # boards along the gable
        a = np.arctan2(.80, 1.) * -s
        turn = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1.]])
        long = (wide + .1) / np.cos(a) / 2
        h.slab((s * (wide + .06) / 2, ridge - .20 - (wide + .1) * .40, z0 + .05), (long, .085, .03), pale(), turn)
    h.slab((door, -.02, z0 + .42), (.62, .10, .34), (.9, 0, 1, 1))      # a flat stone before the door
    # a bench by the window: one thick board on two stones
    h.slab((win + .62, .43, z0 + .30), (.70, .030, .17), (.75, .6, 0, 1))
    for s in (-1, 1):
        h.slab((win + .62 + s * .46, .19, z0 + .29), (.13, .21, .13), (.8, 0, 1, 1), skip=((1, 1), (1, -1)))
    v, n, t, c = h.got()
    land.shape(name + '_f', v, n, t, 'boards', c, kind=True)
    q = np.array([(win - .27, .87, z0 - .03), (win + .27, .87, z0 - .03), (win + .27, 1.42, z0 - .03), (win - .27, 1.42, z0 - .03)])
    land.shape(name + '_l', q, np.tile([0, 0, 1.], (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), 'lamp', np.ones((4, 4)), np.array([[0, 0], [1, 0], [1, 1], [0, 1.]]), kind=True)
    h = Heap()                                                 # a chimney: a barrel of turf and stones, open above
    ring = np.stack([np.cos(np.arange(7) / 7 * 2 * np.pi), np.sin(np.arange(7) / 7 * 2 * np.pi)], 1)
    for i in range(7):
        a, b = ring[i] * .30, ring[(i + 1) % 7] * .30
        n_ = unit(np.array([a[0] + b[0], .2, a[1] + b[1]]))
        cy, cz = ridge - .35, -.9
        h.face([(a[0], cy, a[1] + cz), (b[0], cy, b[1] + cz), (b[0] * .8, cy + .95, b[1] * .8 + cz), (a[0] * .8, cy + .95, a[1] * .8 + cz)], n_, (.8, 0, 0, .1))
        h.face([(a[0] * .8, cy + .95, a[1] * .8 + cz), (b[0] * .8, cy + .95, b[1] * .8 + cz), (b[0] * .5, cy + .92, b[1] * .5 + cz), (a[0] * .5, cy + .92, a[1] * .5 + cz)], UP, (1., 1, 0, .1))
    h.face(np.column_stack([ring[:, 0] * .15, np.full(7, ridge + .5), ring[:, 1] * .15 - .9]), UP, (.05, 0, 0, .1))
    v, n, t, c = h.got()
    land.shape(name + '_c', v, n, t, 'turf', c, kind=True)
    return ['_b0', '_f', '_l', '_c'], ['_b1', '_f', '_l', '_c'], np.array([win, 1.15, z0 + .5]), np.array([0, ridge + .55, -.9])


# ------------------------------------------------------------ the skins of the water
def skins(mask, level, wide, mid, grow=2, off=.35):
    """flat pieces of water where `mask` says so, a little larger than it so that their rims lie under the ground. Gives corners (y up) and triangles"""
    n = mask.shape[0]
    m = mask.astype(np.uint8)
    if grow:
        m = cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2 * grow + 1,) * 2))
    lines, tree = cv2.findContours(m, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)
    if tree is None:
        return np.zeros((0, 3)), np.zeros((0, 3), int)
    v, t, k = [], [], 0
    for i, l in enumerate(lines):
        if tree[0][i][3] >= 0 or cv2.contourArea(l) < 12:
            continue
        rings = [cv2.approxPolyDP(l, off, True)[:, 0]]
        j = tree[0][i][2]
        while j >= 0:
            h = cv2.approxPolyDP(lines[j], off, True)[:, 0]
            if len(h) > 2 and cv2.contourArea(lines[j]) > 12:
                rings.append(h)
            j = tree[0][j][0]
        if len(rings[0]) < 3:
            continue
        p = np.concatenate(rings).astype(float)
        tr = earcut.triangulate_float64(p, np.cumsum([len(r) for r in rings]).astype(np.uint32)).reshape(-1, 3).astype(int)
        q = (p / (n - 1) - .5) * wide + np.asarray(mid)
        q = np.column_stack([q[:, 0], np.full(len(q), level), q[:, 1]])
        w = np.cross(q[tr[:, 1]] - q[tr[:, 0]], q[tr[:, 2]] - q[tr[:, 0]])[:, 1]
        tr[w < 0] = tr[w < 0][:, ::-1]
        v.append(q)
        t.append(tr + k)
        k += len(q)
    return (np.concatenate(v), np.concatenate(t)) if v else (np.zeros((0, 3)), np.zeros((0, 3), int))

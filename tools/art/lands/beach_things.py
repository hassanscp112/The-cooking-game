"""What stands on a warm coast besides plants: old coral turned to stone with the sea's groove round its foot, an arch in it, flat islets like wide mushrooms, corals under the water,
boats of planks, a way of planks over the mud, a roof of palm leaves, driftwood, shells and coconuts. Closed shapes: (v, n, c, t) or with uv. Corner colours for lands/beach/coast.gdshader:
how open it lies (r), how much of the second (g) and third stuff (b)."""
import numpy as np

from landkit import carve, curve, line_far, nooks, noise, smax, smin, step, thin_more, unit

rag_groove = lambda y: 2.0 * np.exp(-((y - .45) / .95) ** 2) - .35 * np.exp(-((y - 2.5) / .7) ** 2)      # the sea eats deepest a little over its own level, above that a lip hangs out


class Rag:
    """a tongue of old coral stone along a line. at(q): the top's height there, f: its distance function"""

    def __init__(self, line, wide, seed, high=4.2, arch=None, blunt=.5):
        self.line, self.wide, self.seed, self.high, self.arch = curve(line, 2.), wide, seed, high, arch
        self.long = 2. * (len(self.line) - 1)

    def plan(self, q):
        """how far outside its upper edge a place (x, z) lies, inside negative"""
        d, s, _ = line_far(q, self.line)
        w = self.wide(s / self.long) if callable(self.wide) else self.wide
        return d - w - 2.6 * noise(q, 13., self.seed, 2) - 1.5 * noise(q, 5.5, self.seed + 1, 2, kind='lump') + 1.5 * step(.72, .98, noise(q, 7., self.seed + 12, 2, kind='crest'))      # clefts

    def top(self, q):
        h = self.high + .8 * noise(q, 24., self.seed + 2, 2) + .55 * noise(q, 6., self.seed + 3, 2, kind='lump') + .95 * (noise(q, 3.4, self.seed + 13, 3, kind='crest') - .45)
        if self.arch:                                          # higher and smooth over the arch
            a = np.asarray(self.arch[0], float)
            h = h + 1.25 * np.exp(-((q - a) ** 2).sum(-1) / 9. ** 2)
        return h

    def f(self, p):
        q = p[..., [0, 2]]
        y = p[..., 1]
        e = self.plan(q)
        side = e + rag_groove(y) + .55 * noise(p * [1, .5, 1], 2.6, self.seed + 4, 2, kind='lump')
        over = y - self.top(q) - .30 * noise(q, 1.5, self.seed + 5, 2, kind='crest')
        o = smax(side * .85, over * .9, .28)
        if self.arch:
            a, way, half, tall = self.arch
            way = np.asarray(way, float) / np.linalg.norm(way)
            r = q - np.asarray(a, float)
            u = r @ np.array([-way[1], way[0]]) + .9 * noise(p, 5., self.seed + 7, 2)
            hole = (np.sqrt((u / half) ** 2 + (np.maximum(y + .6, 0) / (tall + .6)) ** 2) - 1) * min(half, tall)
            o = smax(o, -hole, .7)
        return o + .19 * noise(p, 1.15, self.seed + 6, 3, kind='lump') + .10 * noise(p, 2.6, self.seed + 14, 2, kind='crest')

    def made(self, cell=.42, offs=(.05, .16, .40)):
        """finenesses: [(v, n, t, c), ...]"""
        lo = np.array([self.line[:, 0].min(), -1.7, self.line[:, 1].min()])
        hi = np.array([self.line[:, 0].max(), self.high + 3.2, self.line[:, 1].max()])
        w = max(self.wide(np.linspace(0, 1, 40)).max() if callable(self.wide) else self.wide, 1.) + 4.5
        v, n, t = carve(self.f, lo - [w, 0, w], hi + [w, 0, w], cell, .03)
        return shaded(self, v, n, t, offs)


def shaded(one, v, n, t, offs):
    y = v[:, 1]
    o = nooks(one.f, v, n, 2.4, 5)
    under = step(-.15, -.7, n[:, 1])
    c = np.ones((len(v), 4))
    c[:, 0] = np.clip(.22 + .82 * o, 0, 1) * (1 - .30 * under)
    c[:, 1] = np.clip(step(2.0, 3.6, y) * (.30 + .75 * noise(v * [1, .35, 1], 2.2, one.seed + 8, 3)) + .15 * under, 0, 1)      # black where the rain stands
    c[:, 2] = np.clip(step(1.15, .35, y + .35 * noise(v, 1.6, one.seed + 9, 3)), 0, 1)                       # green and brown as high as the sea reaches
    out = []
    for off in offs:
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        out.append((v2, n2, t2, c2))
    return out


# ------------------------------------------------------------ corals (all under the water)
def coral_head(seed, kind):
    g = np.random.default_rng(seed)
    if kind == 'brain':
        b = [((0, .0, 0), .62), ((.50, -.10, .22), .40), ((-.36, -.12, .38), .36), ((.10, -.14, -.52), .38)]
        f0 = lambda p: np.minimum.reduce([np.linalg.norm((p - np.array(c)) * [1, 1.25, 1], axis=-1) - r for c, r in b])
        f = lambda p: f0(p) + .030 * noise(p, .16, seed, 1, kind='lump') + .05 * noise(p, .5, seed + 1, 2)
        box, cell, off = ((-1.2, -.3, -1.2), (1.2, .9, 1.2)), .05, .014
    elif kind == 'table':
        plates = [((0, .46, 0), .92), ((.52, .26, .40), .55), ((-.50, .18, -.32), .50)]

        def f(p):
            o = np.full(p.shape[:-1], 9.)
            for c, r in plates:
                q = p - np.array(c)
                d = np.hypot(q[..., 0], q[..., 2]) * (1 + .12 * noise(p, .7, seed, 2))
                o = np.minimum(o, np.maximum(d - r, np.abs(q[..., 1] - .10 * (d / r) ** 2) - .055))
                o = smin(o, np.maximum(d - .10 - .30 * np.clip(q[..., 1] + .25, 0, 1), np.maximum(q[..., 1], -q[..., 1] - 1.)), .10)
            return o * .8 + .018 * noise(p, .12, seed + 2, 1, kind='lump')
        box, cell, off = ((-1.3, -.3, -1.3), (1.3, .8, 1.3)), .045, .020
    else:                                                      # a lump of old reef with holes, grown over
        f = lambda p: (np.linalg.norm(p / [1.0, .62, .8], axis=-1) - 1) * .55 + .26 * noise(p, .75, seed, 3, kind='lump') + .05 * noise(p, .2, seed + 1, 2)
        box, cell, off = ((-1.6, -.35, -1.4), (1.6, 1.1, 1.4)), .07, .02
    v, n, t = carve(f, *box, cell, off)
    c = np.ones((len(v), 4))
    c[:, 0] = .35 + .65 * nooks(f, v, n, .35, 4)
    c[:, 1] = step(-.1, .5, noise(v, .5, seed + 3, 2) + .3 * n[:, 1]) * .9
    c[:, 2] = 0
    return [(lambda r: (r[1], r[2], r[0], r[3]))(thin_more(v, n, c, t, o)) for o in (off, off * 4.5)]


# ------------------------------------------------------------ boats
def boat(seed, long=6.4, wide=1.55, deep=.72, rise=.52, planks=6, m=25):
    """a hull of planks that overlap a little, sharp at both ends, both ends drawn up; ribs and three seats inside. The bow looks along +x. Gives (v, n, t, c, uv, paint) parts"""
    k = planks
    s = np.linspace(-1, 1, m)
    half = lambda s: wide / 2 * np.maximum(1 - np.abs(s) ** 2.5, 0) ** .82
    keel = lambda s: -deep * (1 - .10 * s ** 2) + (deep * .74 + rise * .55) * np.maximum(np.abs(s) - .55, 0) ** 1.7 * 3.0
    edge = lambda s: rise * np.abs(s) ** 2.6 * (1 + .18 * (s > 0))
    along = lambda s, f: s * long / 2 * (1 - .10 * (1 - f) * np.abs(s) ** 2)
    parts = []

    def skin(inside):
        v, uv, col, t = [], [], [], []
        g = np.random.default_rng(seed)
        for side in (-1, 1):
            for j in range(k):
                f0, f1 = j / k, (j + 1) / k
                base = len(v)
                for i, a in enumerate(s):
                    for f, lap in ((f0, .016), (f1, .0)):
                        w = np.sin(f * np.pi / 2) ** .72
                        y = keel(a) + (edge(a) - keel(a)) * f ** 1.35
                        z = half(a) * w + (lap if not inside else -.035) * (1 if abs(a) < .99 else 0)
                        v.append([along(a, f), y, side * (max(z, 0.012) if f > 0 else 0)])
                        uv.append([(along(a, f) / 1.3 + j * .37 + side * .2), f * 1.4 + j * .31])
                        col.append([(.62 if inside else .72 + .28 * f) * (1 if not inside else .55 + .45 * f), 1. if (not inside and j == k - 1) else 0, 0 if inside else step(.45, .1, f) * .8, 1])
                for i in range(m - 1):
                    q = base + i * 2
                    t += [[q, q + 1, q + 2], [q + 1, q + 3, q + 2]]
        v, t = np.array(v), np.array(t)
        n = np.zeros_like(v)
        w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        mid = v[t].mean(1)
        out = np.stack([0 * mid[:, 0], 0 * mid[:, 0] - .25, np.sign(mid[:, 2])], 1) * (-1 if inside else 1)
        flip = (w * out).sum(1) < 0
        t[flip] = t[flip][:, ::-1]
        w[flip] *= -1
        for a in range(3):
            np.add.at(n, t[:, a], w)
        return v, unit(n), t, np.array(col), np.array(uv)
    parts.append(skin(False))
    parts.append(skin(True))
    rail_ = []
    for side in (-1, 1):                                       # the gunwale: a square strip along the upper edge
        line = np.array([[along(a, 1.), edge(a) + .015, side * max(half(a) - .005, .012)] for a in s])
        rail_.append(strip(line, .060, .055))
    parts += rail_
    for e in (-1, 1):                                          # stem and stern post
        line = np.array([[along(e * a, f), keel(e * a) + (edge(e * a) - keel(e * a)) * f, 0] for a, f in ((.90, .0), (.955, .22), (.985, .55), (1., 1.), (1.012, 1.12))])
        line[:, 0] += e * .02
        parts.append(strip(line, .085, .075))
    for x in (-.42, .02, .46):                                 # seats
        w = half(x) * .93
        y = keel(x) + (edge(x) - keel(x)) * .74
        parts.append(box_((x * long / 2, y, 0), (.13, .022, w), seed + int(x * 100)))
    for x in np.linspace(-.72, .72, 9):                        # ribs
        line = np.array([[along(x, f), keel(x) + (edge(x) - keel(x)) * f ** 1.35 + .03, u * max(half(x) * np.sin(f * np.pi / 2) ** .72 - .06, 0)] for u, f in [(-1, .92), (-1, .6), (-1, .3), (-1, .08), (1, .08), (1, .3), (1, .6), (1, .92)]])
        parts.append(strip(line, .036, .036, .6))
    return joined5(parts)


def strip(line, wide, high, dark=.85):
    """a squared stick along a line"""
    p = np.asarray(line, float)
    d = unit(np.gradient(p, axis=0))
    a = unit(np.cross(d, [0, 1., .001]))
    b = np.cross(a, d)
    v, n, uv, t = [], [], [], []
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    for j, (o, w, u) in enumerate(((a, wide, b), (b, high, a), (-a, wide, b), (-b, high, a))):
        k = len(v)
        h = high if j % 2 == 0 else wide
        for i in range(len(p)):
            for e in (-1, 1):
                v.append(p[i] + o[i] * w / 2 + u[i] * e * h / 2)
                n.append(o[i])
                uv.append([s[i] / 1.3, e * h / 2 / 1.3 + j * .23])
        for i in range(len(p) - 1):
            q = k + i * 2
            t += [[q, q + 1, q + 2], [q + 1, q + 3, q + 2]]
    for e, i in ((-1, 0), (1, -1)):
        k = len(v)
        for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            v.append(p[i] + a[i] * x * wide / 2 + b[i] * y * high / 2)
            n.append(d[i] * e)
            uv.append([x * wide / 2, y * high / 2])
        t += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
    v, n, t = np.array(v), np.array(n), np.array(t)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    f = (w * n[t].mean(1)).sum(1) < 0
    t[f] = t[f][:, ::-1]
    return v, n, t, np.tile([dark, 0, 0, 1.], (len(v), 1)), np.array(uv)


def box_(at, half, seed=1, turn=0., dark=.9, along=0, tilt=(0, 0)):
    """a plank. along: which of its sides the grain runs"""
    v, n, uv, t = [], [], [], []
    g = np.random.default_rng(abs(seed))
    off = g.random(2) * 3
    h = np.asarray(half, float)
    for a in range(3):
        for e in (-1, 1):
            u, w = [i for i in range(3) if i != a]
            k = len(v)
            for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.zeros(3)
                p[a], p[u], p[w] = e * h[a], x * h[u], y * h[w]
                q = np.zeros(3)
                q[a] = e
                v.append(p)
                n.append(q)
                l_ = int(np.argmax(h))
                other = p[u] if w == l_ else p[w]
                uv.append([p[l_] / 1.3 + off[0], other / 1.3 + off[1]])
            t += [[k, k + 1, k + 2], [k, k + 2, k + 3]]
    v, n, t = np.array(v), np.array(n), np.array(t)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    f = (w * n[t].mean(1)).sum(1) < 0
    t[f] = t[f][:, ::-1]
    v[:, 1] += v[:, 0] * tilt[0] + v[:, 2] * tilt[1]
    c, s = np.cos(turn), np.sin(turn)
    r = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    return v @ r.T + np.asarray(at), n @ r.T, t, np.tile([dark, 0, 0, 1.], (len(v), 1)), np.array(uv)


def joined5(parts):
    k, out = 0, [[], [], [], [], []]
    for v, n, t, c, uv in parts:
        for o, x in zip(out, (v, n, np.asarray(t) + k, c, uv)):
            o.append(x)
        k += len(v)
    return tuple(np.concatenate(x) for x in out)


def boards(seed, long=3., wide=1.5):
    """three metres of the way over the mud: planks side by side on two beams, short posts outside that end just over the planks"""
    g = np.random.default_rng(seed)
    parts = []
    for s in (-1, 1):
        parts.append(box_((0, -.15, s * wide * .33), (long / 2 + .02, .06, .05), seed + s + 5, dark=.55))
    x = -long / 2
    i = 0
    while x < long / 2 - .02:
        w = min(g.uniform(.17, .25), long / 2 - x)
        parts.append(box_((x + w / 2, -.055 + g.normal(0, .006), g.normal(0, .035)), (w / 2 - .008, .026, wide / 2 * g.uniform(.94, 1.04)), seed * 31 + i, g.normal(0, .018), g.uniform(.72, 1.0), tilt=(g.normal(0, .02), g.normal(0, .008))))
        x += w
        i += 1
    for s in (-1, 1):                                          # its posts stand under water and lean a little
        lean = g.normal(0, .04, 2)
        line = np.array([[0, .10 + g.uniform(0, .10), 0], [0, -.9, 0], [0, -2.2, 0]]) + np.array([g.uniform(-.7, .7), 0, s * (wide / 2 + .10)])
        line[:, 0] += (line[:, 1] - .1) * lean[0]
        line[:, 2] += (line[:, 1] - .1) * lean[1]
        v, n, uv, t = _tube(line, [.062, .068, .075], 6)
        parts.append((v, n, t, np.tile([.85, 0, 0, 1.], (len(v), 1)), uv))
    return joined5(parts)


def _tube(line, r, sides):
    from beach_plants import tube
    return tube(line, r, sides, 1.3)


def log_(p0, p1, r0, r1, seed, sides=8, bend=.0):
    """a trunk that lies about, with its cut ends"""
    p0, p1 = np.asarray(p0, float), np.asarray(p1, float)
    f = np.linspace(0, 1, 7)[:, None]
    line = p0 + (p1 - p0) * f + np.array([0, 1, 0]) * bend * np.sin(f * np.pi)
    v, n, uv, t = _tube(line, r0 + (r1 - r0) * f[:, 0], sides)
    parts = [(v, n, t, np.tile([.9, 0, 0, 1.], (len(v), 1)), uv[:, ::-1])]
    for e, i in ((-1, 0), (1, -1)):
        d = unit(p1 - p0) * e
        a = unit(np.cross(d, [.1, 1, .2]))
        b = np.cross(d, a)
        th = np.linspace(0, 2 * np.pi, sides + 1)[:-1]
        r = r0 if i == 0 else r1
        ring = line[i] + (np.cos(th)[:, None] * a + np.sin(th)[:, None] * b) * r
        q = np.concatenate([[line[i]], ring])
        tt = np.array([[0, k + 1, (k + 1) % sides + 1] for k in range(sides)])
        w = np.cross(q[tt[:, 1]] - q[tt[:, 0]], q[tt[:, 2]] - q[tt[:, 0]])
        if (w @ d).sum() < 0:
            tt = tt[:, ::-1]
        parts.append((q, np.tile(d, (len(q), 1)), tt, np.tile([.95, 0, 0, 1.], (len(q), 1)), np.concatenate([[[0, 0]], np.stack([np.cos(th), np.sin(th)], 1) * r])))
    return joined5(parts)


def roof(s, seed=4, wide=4.6, deep=3.6, high=3.1, eave=1.95):
    """a roof of palm leaves on crooked posts. It comes down so low on all sides that one never sees two of its beams meet. Gives wood, thatch, fringe cards"""
    from plants import Cards
    g = np.random.default_rng(seed)
    wood, thatch, fringe = [], [], Cards()
    for x in (-1, 0, 1):
        for z in (-1, 1):
            p = np.array([x * wide * .36, 0, z * deep * .34])
            line = np.array([p + [0, -.5, 0], p + [g.normal(0, .05), .9, g.normal(0, .05)], p + [g.normal(0, .05), eave + .35, 0]])
            v, n, uv, t = _tube(line, [.085, .075, .065], 7)
            wood.append((v, n, t, np.tile([.8, 0, 0, 1.], (len(v), 1)), uv[:, ::-1]))
    # four sides in three overlapping steps each, a bit uneven, thick at the edge
    ridge = wide * .20
    rows = 4
    for side in range(4):
        long = side % 2 == 0
        for j in range(rows):
            f0, f1 = max(j / rows - .07, 0), (j + 1) / rows
            m = 9 if long else 7
            v, uv, c, t = [], [], [], []
            for i in range(m):
                u = i / (m - 1) * 2 - 1
                for f, lift in ((f0, 0.), (f1, .055), (f1, -.03)):
                    y = high + (eave - high) * f ** .92 + lift + .03 * np.sin(u * 7 + j * 2 + side) + g.normal(0, .010)
                    hx, hz = ridge + (wide / 2 + .15 - ridge) * f, (deep / 2 + .15) * f
                    x, z = (u * hx, hz) if long else (hx, u * hz)
                    if side >= 2:
                        x, z = -x, -z
                    v.append([x, y, z])
                    uv.append([(u * (hx if long else hz)) / 1.3 + side * .4, f * 1.6 + j * .13])
                    c.append([(.62 + .38 * (f == f0)) if lift < 0 else (.70 + .30 * f), 0, 0, 1])
            for i in range(m - 1):
                q = i * 3
                t += [[q, q + 3, q + 1], [q + 1, q + 3, q + 4], [q + 1, q + 4, q + 2], [q + 2, q + 4, q + 5]]
            v, t = np.array(v), np.array(t)
            o = unit(np.array([[0, .8, 1], [1, .8, 0], [0, .8, -1], [-1, .8, 0]][side], float))
            w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
            if (w @ o).sum() < 0:
                t = t[:, ::-1]
            thatch.append((v, np.tile(o, (len(v), 1)), t, np.array(c), np.array(uv)))
            under = t[:, ::-1]                                 # seen from below
            c2 = np.array(c) * [.42, 1, 1, 1]
            thatch.append((v - [0, .06, 0], np.tile(-o, (len(v), 1)), under, c2, np.array(uv)))
            w_ = (wide if long else deep) * f1 + .3
            for i in range(int(round(w_ / .85))):
                u = (i + .5) / round(w_ / .85) * 2 - 1
                hx, hz = ridge + (wide / 2 + .15 - ridge) * f1, (deep / 2 + .15) * f1
                x, z = (u * hx, hz) if long else (hx, u * hz)
                if side >= 2:
                    x, z = -x, -z
                y = high + (eave - high) * f1 ** .92
                a = np.array([1, 0, 0]) if long else np.array([0, 0, 1])
                out = o * [1, 0, 1]
                l_ = .26 if j < rows - 1 else .42
                fringe.hang([x, y + .05, z] + out * .02, a * .50, out * .12 - np.array([0, l_, 0]), s.box('fringe'), face=o, col=(.9, .10, 0, 1), top=(.75, .5, 0, 1))
    x = np.linspace(-1, 1, 6)[:, None] * [ridge + .22, 0, 0] + [0, high + .04, 0]
    v, n, uv, t = _tube(x, .11, 7)
    thatch.append((v, n, t, np.tile([1., 0, 0, 1.], (len(v), 1)), uv))
    return joined5(wood), joined5(thatch), fringe.got()


def driftwood(seed, long=4.2):
    """a tree the sea has carried here: bleached, its roots broken short, two stumps of boughs on the same side"""
    g = np.random.default_rng(seed)
    axis = lambda u: np.stack([u, .17 + .10 * np.sin(u * .9 + seed), .16 * np.sin(u * 1.1 + seed * 2)], -1)
    stubs = [(axis(np.array(long * .18)), unit(np.array([.75, .62, .25])), .75, .075), (axis(np.array(long * .34)), unit(np.array([.85, .42, -.12])), .55, .055)]
    foot = axis(np.array(-long * .48))
    roots = [(foot, unit(np.array([-1., g.uniform(-.1, .5), np.sin(a) * .9])), g.uniform(.35, .75), .085) for a in np.linspace(-1.4, 1.4, 5)]
    from plants import seg

    def f(p):
        u = np.clip(p[..., 0], -long * .5, long * .5)
        d = p - axis(u)
        r = .205 - .10 * (u / long + .5)
        o = np.linalg.norm(d, axis=-1) - r
        for a, w, l_, k in stubs + roots:
            o = smin(o, seg(p, a, a + w * l_, k * 1.4, k * .5), .10)
        return o + .022 * noise(p * [.25, 1, 1], .14, seed, 2, kind='lump') + .03 * noise(p, .6, seed + 1, 2)
    v, n, t = carve(f, (-long * .5 - 1.1, -.25, -1.0), (long * .5 + .6, 1.1, 1.0), .05, .012)
    c = np.stack([.4 + .6 * nooks(f, v, n, .3, 4), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    uv = np.stack([v[:, 0] / 1.3, np.arctan2(v[:, 1] - .2, v[:, 2]) / np.pi * .5], 1)
    out = []
    for off in (.014, .05):
        import thin
        t2, v2, n2, c2, u2 = thin.used(thin.thinner(v, uv, c, t, off, crumbs=True), v, n, c, uv)
        out.append((v2, n2, t2, c2, u2[:, ::-1]))
    return out


def small(seed, kind):
    """things as big as a hand: coconut, a wound shell, half a mussel, a piece of coral"""
    if kind == 'nut':
        f = lambda p: (np.linalg.norm((p - [0, .09, 0]) / [.155, .115, .115], axis=-1) - 1) * .11 + .010 * np.cos(np.arctan2(p[..., 1] - .09, p[..., 2]) * 3) + .006 * noise(p, .06, seed, 2)
        box, cell, off = ((-.2, -.06, -.16), (.2, .24, .16)), .018, .005
    elif kind == 'shell':                                      # wound up to a side, lying down
        from plants import seg
        def f(p):
            o = np.full(p.shape[:-1], 9.)
            for i in range(26):
                a = i * .62
                r = .082 * .93 ** i
                c = np.array([-.11 + .010 * i * (1 + .010 * i), .07 + np.sin(a) * r * .62, np.cos(a) * r * .62])
                o = smin(o, np.linalg.norm(p - c, axis=-1) - r * .62, .008)
            return o
        box, cell, off = ((-.24, -.06, -.16), (.26, .22, .16)), .012, .0035
    elif kind == 'mussel':
        f = lambda p: np.maximum(np.abs(np.linalg.norm((p - [0, -.045, 0]) / [.13, .10, .105], axis=-1) - 1) * .10 - .012, -p[..., 1]) + .004 * np.cos(np.arctan2(p[..., 2], p[..., 0] + .13) * 34)
        box, cell, off = ((-.17, -.02, -.15), (.17, .10, .15)), .011, .003
    else:
        # all to one side, thick and of three lengths: a broken twig of coral, never arms round a middle
        sticks = [((-.13, .035, .01), (.0, .045, 0), .040), ((0, .045, 0), (.15, .05, -.075), .032), ((.02, .045, 0), (.10, .075, .085), .028)]
        from plants import seg

        def f(p):
            o = np.full(p.shape[:-1], 9.)
            for a, c, r in sticks:
                o = smin(o, seg(p, a, c, r * 1.3, r), .012)
            return o + .004 * noise(p, .03, seed, 1)
        box, cell, off = ((-.24, -.03, -.24), (.24, .18, .24)), .014, .004
    v, n, t = carve(f, *box, cell, off)
    c = np.ones((len(v), 4))
    c[:, 0] = .5 + .5 * nooks(f, v, n, .06, 3)
    c[:, 1:3] = 0
    return v, n, t, c


def far_sail(seed, tall=7.):
    """a boat far out: a hull and one sail that hides its mast, a single leaning triangle with a belly"""
    m = 7
    a, b, c = np.array([2.6, .75, 0]), np.array([-2.9, 1.15, .5]), np.array([-1.1, tall + 1.2, .1])
    v, t = [], []
    for i in range(m + 1):
        for j in range(m + 1 - i):
            u, w = i / m, j / m
            p = a * (1 - u - w) + b * w + c * u
            p = p + np.array([0, 0, 1.]) * 1.1 * (27 * u * w * (1 - u - w)) ** .6 * .8
            v.append(p)
    idx = {}
    k = 0
    for i in range(m + 1):
        for j in range(m + 1 - i):
            idx[i, j] = k
            k += 1
    for i in range(m):
        for j in range(m - i):
            t.append([idx[i, j], idx[i + 1, j], idx[i, j + 1]])
            if (i + 1, j + 1) in idx:
                t.append([idx[i + 1, j], idx[i + 1, j + 1], idx[i, j + 1]])
    v, t = np.array(v), np.array(t)
    n = np.tile(unit(np.array([.25, .1, 1.])), (len(v), 1))
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w @ [0, 0, 1]).sum() < 0:
        t = t[:, ::-1]
    col = np.tile([1., 0, 0, 1.], (len(v), 1))
    uv = np.stack([v[:, 0], v[:, 1]], 1) / 1.6
    front = (v, n, t, col, uv)
    back = (v - [0, 0, .02], -n, t[:, ::-1], col * [.8, 1, 1, 1], uv)
    return joined5([front, back])


def crab(seed):
    """a hermit crab: a shell that walks on six bent legs. No eyes, no face: whoever lives in it stays inside. It walks along +x. b: how much a part is a leg"""
    v, n, t, c = small(seed, 'shell')
    v = v @ np.array([[.9, .25, 0], [-.25, .9, 0], [0, 0, 1.]]) + [0, .045, 0]
    out, k = [(v, n, t, np.column_stack([c[:, 0], 0 * c[:, 0], 0 * c[:, 0], 0 * c[:, 0] + 1]))], len(v)
    for i in range(6):
        s, x = (-1 if i % 2 else 1), (i // 2 - 1) * .030 + .02
        p = np.array([[x, .035, s * .015], [x + .012, .060, s * .060], [x + .010, -.004, s * .092]])
        for a, b, r0, r1 in ((p[0], p[1], .009, .008), (p[1], p[2], .008, .003)):
            d = unit(b - a)
            e = unit(np.cross(d, [1, 0, .2]))
            f = np.cross(d, e)
            th = np.arange(3) * 2 * np.pi / 3
            o = np.cos(th)[:, None] * e + np.sin(th)[:, None] * f
            q = np.concatenate([a + o * r0, b + o * r1])
            tt = np.concatenate([[[j, (j + 1) % 3, j + 3], [(j + 1) % 3, (j + 1) % 3 + 3, j + 3]] for j in range(3)])
            w = np.cross(q[tt[:, 1]] - q[tt[:, 0]], q[tt[:, 2]] - q[tt[:, 0]])
            if (w * np.concatenate([o, o])[tt].mean(1)).sum() < 0:
                tt = tt[:, ::-1]
            out.append((q, np.concatenate([o, o]), tt + k, np.tile([.7, 0, 1, (i % 3) / 2.], (6, 1))))
            k += 6
    return tuple(np.concatenate([x[j] for x in out]) for j in range(4))


def fish():
    """a small fish as a plain shape, a spindle and a tail, without eyes. It swims along +x. g: the yellow stripe on its back"""
    s = np.linspace(0, 1, 6)
    h = np.array([.004, .038, .050, .040, .020, .010])
    v, n = [], []
    for x, r in zip(s, h):
        for a in (np.pi / 2, np.pi, 3 * np.pi / 2, 0):
            v.append([.17 - .30 * x, np.sin(a) * r, np.cos(a) * r * .42])
            n.append([0, np.sin(a) * .5, np.cos(a)])
    t = [q for i in range(5) for j in range(4) for a, b in [(i * 4 + j, i * 4 + (j + 1) % 4)] for q in ([a, b, a + 4], [b, b + 4, a + 4])]
    k = len(v)
    v += [[-.125, 0, 0], [-.20, .048, 0], [-.18, 0, 0], [-.20, -.048, 0]] * 2
    n += [[0, 0, 1.]] * 4 + [[0, 0, -1.]] * 4
    t += [[k, k + 1, k + 2], [k, k + 2, k + 3], [k + 4, k + 6, k + 5], [k + 4, k + 7, k + 6]]
    v, n, t = np.array(v, float), unit(np.array(n, float)), np.array(t)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    m = (w * n[t].mean(1)).sum(1) < 0
    t[m] = t[m][:, ::-1]
    c = np.ones((len(v), 4))
    c[:, 1] = (v[:, 1] > .015)
    return v, n, t, c

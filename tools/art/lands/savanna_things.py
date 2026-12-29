"""What stands in the savanna: flat-topped thorn trees, baobabs, heaps of old granite, clay hills of the termites, a fallen tree, and its small pictures of
twigs and straw. Metres, Y up."""
import numpy as np
from numba import njit, prange
from PIL import Image, ImageDraw
from scipy import ndimage

from landkit import carve, nooks, noise, step, unit
from plants import Cards, Sheet, _line


# ------------------------------------------------------------ boughs as pipes
class Pipes:
    """round boughs that get thinner; v, n, t, uv (goes round in whole tiles), one after the other in one shape"""

    def __init__(self):
        self.v, self.n, self.t, self.uv, self.k = [], [], [], [], 0

    def add(self, p, r, sides, tiles=1, start=0.):
        p, r = np.asarray(p, float), np.asarray(r, float)
        way = unit(np.gradient(p, axis=0))
        side = unit(np.cross(way[0], [0.31, .17, 1.]))
        a = np.linspace(0, 2 * np.pi, sides + 1)
        run = start + np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        for i in range(len(p)):
            side = unit(side - way[i] * (side @ way[i]))      # goes along without twisting
            up = np.cross(way[i], side)
            d = np.cos(a)[:, None] * side + np.sin(a)[:, None] * up
            self.v.append(p[i] + d * r[i])
            self.n.append(d)
            self.uv.append(np.stack([a / (2 * np.pi) * tiles, np.full(sides + 1, run[i] * .5)], 1))
        q = np.arange(len(p) - 1)[:, None] * (sides + 1) + np.arange(sides)[None]
        q = q.ravel() + self.k
        s = sides + 1
        self.t.append(np.concatenate([np.stack([q, q + s + 1, q + 1], 1), np.stack([q, q + s, q + s + 1], 1)]))
        self.k += len(p) * s

    def got(self):
        v, n, t, uv = (np.concatenate(x) for x in (self.v, self.n, self.t, self.uv))
        w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        t = np.where(((w * n[t].mean(1)).sum(1) < 0)[:, None], t[:, ::-1], t)
        return v, n, t, uv


def bent(a, b, c, k):
    """from a over b (not through it) to c"""
    t = np.linspace(0, 1, k)[:, None]
    a, b, c = (np.asarray(x, float) for x in (a, b, c))
    return a * (1 - t) ** 2 + 2 * b * t * (1 - t) + c * t * t


def wobble(p, g, much):
    out = p + g.normal(0, much, p.shape)
    out[0] = p[0]
    return out


def acacia(seed, tall, wide, boxes, trunk=.30, limbs=4, pads=19, fork=.24, tiers=.12, thin=1.):
    """a flat-topped thorn tree. Its few boughs go up and out like the ribs of an umbrella and carry a flat, torn, airy roof.
    boxes: (from the side, from the side, from above, from above) in the picture. Returns two finenesses: [(pipes, cards), ...]"""
    g = np.random.default_rng(seed)
    roof = tall - .75
    lean = g.normal(0, .5, 2)
    foot = np.array([0, -.45, 0.])
    top = np.array([lean[0], tall * fork, lean[1]])
    stem = wobble(bent(foot, [g.normal(0, .3), tall * fork * .5, g.normal(0, .3)], top, 6), g, trunk * .16)
    spots = []                                                # where the roof's pieces lie: a sunflower's spiral, flat, a little lower at the rim
    for i in range(pads):
        r = np.sqrt((i + .55) / pads)
        a = i * 2.39996 + g.normal(0, .22)
        r_ = wide * .5 * r * g.uniform(.86, 1.06) * (.84 + .2 * np.cos(a * 2 + seed))
        low = tiers * tall if g.random() < .24 and r > .55 else 0
        spots.append([np.cos(a) * r_ + lean[0], roof - .055 * tall * r ** 2.5 - low + g.normal(0, .10), np.sin(a) * r_ + lean[1]])
    spots = np.array(spots)
    a0 = g.random() * 6.28
    main = []
    for i in range(limbs):
        a = a0 + 2 * np.pi * i / limbs + g.normal(0, .25)
        r = wide * .5 * g.uniform(.42, .60)
        d = np.array([np.cos(a), 0, np.sin(a)])
        end = top + d * r + [0, (roof - .55 - top[1]) * g.uniform(.84, .95), 0]
        mid = top + d * r * g.uniform(.24, .40) + [0, (roof - top[1]) * g.uniform(.50, .66), 0]
        main.append(wobble(bent(top - [0, trunk * .8, 0], mid, end, 8), g, trunk * .20))
    out = []
    for fine in (0, 1):
        p = Pipes()
        r = trunk * np.array([1.75, 1.18, 1.02, .98, .98, 1.05])
        p.add(stem if fine == 0 else stem[[0, 1, 3, 5]], r if fine == 0 else r[[0, 1, 3, 5]], 9 if fine == 0 else 5, 1)
        for m in main:
            r = trunk * np.linspace(.70, .20, len(m))
            k = slice(None) if fine == 0 else [0, 2, 4, 7]
            p.add(m[k], r[k], 6 if fine == 0 else 4, 1, 1.)
        h = np.random.default_rng(seed + 50)
        for s in spots:
            best = min(range(limbs), key=lambda i: np.linalg.norm((main[i][-1] - s)[[0, 2]]))
            m = main[best]
            far = np.linalg.norm((m[-1] - s)[[0, 2]])
            j = max(3, min(6, 7 - int(far / wide * 9)))
            a_, c_ = m[j], s - [0, .22, 0]
            if fine and h.random() < .35:
                continue
            q = bent(a_, a_ + (c_ - a_) * [.55, .30, .55] + h.normal(0, .12, 3), c_, 5 if fine == 0 else 3)
            p.add(q, trunk * np.linspace(.27, .07, len(q)), 4 if fine == 0 else 3, 1, 3.)
            if fine == 0:                                      # it splits once more under its piece of the roof
                for e in range(2):
                    b = h.random() * 6.28
                    w = np.array([np.cos(b), .22, np.sin(b)]) * wide * h.uniform(.05, .09)
                    p.add(np.stack([q[2], q[2] + w * .5 + [0, .06, 0], q[2] + w + [0, (s[1] - q[2][1]) * .9, 0]]), trunk * np.array([.12, .08, .04]), 3, 1, 5.)
        k = Cards()
        h = np.random.default_rng(seed + 90)
        size = wide / np.sqrt(pads) * .74 * thin
        for s in spots:
            rim = np.linalg.norm((s - top)[[0, 2]]) / (wide * .5)
            for e in range(3 if fine == 0 else 1):             # lying: what one sees from under it, and from a hill
                a = h.random() * 6.28
                d, o = np.array([np.cos(a), h.normal(0, .13), np.sin(a)]), np.array([-np.sin(a), h.normal(0, .13), np.cos(a)])
                w = size * h.uniform(.95, 1.25) * (1 if fine == 0 else 1.35)
                at = s + h.normal(0, .14, 3) * [2, 1, 2] + [0, (e - 1) * .14, 0]
                k.add(at - o * w, d * w, o * w * 2, boxes[2 + h.integers(2)], face=(0, 1, 0), col=(.62 + .19 * e if fine == 0 else .85, .55, 0, 1))
            n = 6 if fine == 0 else 3
            for e in range(n):                                 # standing: its torn rim, flat above and hanging below
                a = 2 * np.pi * (e + h.random()) / n
                d = np.array([np.cos(a), 0, np.sin(a)])
                o = np.array([-d[2], 0, d[0]])
                w = size * h.uniform(.60, .82) * (1 if fine == 0 else 1.45)
                hh = w * h.uniform(.62, .80) * (1 if fine == 0 else .82)
                at = s + d * size * h.uniform(.35, .80) - [0, hh * .56, 0]
                k.add(at, o * w, unit(np.array([0, 1, 0]) + d * h.normal(0, .16)) * hh, boxes[h.integers(2)], face=unit(d * .55 + [0, .75, 0]), col=(.42 + .15 * rim, .35, 0, 1), top=(1., .6, 0, 1))
        out.append((p.got(), k.got()))
    return out, main, spots


# ------------------------------------------------------------ closed shapes out of many sticks or lumps, fast
@njit(cache=True, parallel=True)
def _sticks(p, s, k):
    out = np.empty(len(p))
    for i in prange(len(p)):
        o = 1e9
        for j in range(len(s)):
            ax, ay, az = s[j, 0], s[j, 1], s[j, 2]
            bx, by, bz = s[j, 3] - ax, s[j, 4] - ay, s[j, 5] - az
            x, y, z = p[i, 0] - ax, p[i, 1] - ay, p[i, 2] - az
            t = min(max((x * bx + y * by + z * bz) / (bx * bx + by * by + bz * bz), 0.), 1.)
            x, y, z = x - t * bx, y - t * by, z - t * bz
            d = np.sqrt(x * x + y * y + z * z) - (s[j, 6] + (s[j, 7] - s[j, 6]) * t)
            q = k * min(s[j, 6], 1.5) / 1.5
            h = min(max(.5 + .5 * (o - d) / q, 0.), 1.) if o < 1e8 else 1.
            o = o + (d - o) * h - q * h * (1 - h) if o < 1e8 else d
        out[i] = o
    return out


def sticks(p, s, k):
    p = np.asarray(p, float)
    return _sticks(p.reshape(-1, 3), np.asarray(s, float), k).reshape(p.shape[:-1])


@njit(cache=True, parallel=True)
def _lumps(p, c, r, m, k, seam):
    """rounded blocks: c middle, r half sizes, m how each is turned. Between two of them stays an open joint of `seam` metres"""
    out = np.empty(len(p))
    for i in prange(len(p)):
        a, b = 1e9, 1e9
        for j in range(len(c)):
            x, y, z = p[i, 0] - c[j, 0], p[i, 1] - c[j, 1], p[i, 2] - c[j, 2]
            u = abs(m[j, 0, 0] * x + m[j, 0, 1] * y + m[j, 0, 2] * z) / r[j, 0]
            v = abs(m[j, 1, 0] * x + m[j, 1, 1] * y + m[j, 1, 2] * z) / r[j, 1]
            w = abs(m[j, 2, 0] * x + m[j, 2, 1] * y + m[j, 2, 2] * z) / r[j, 2]
            q = (u ** 2.7 + v ** 2.7 + w ** 2.7) ** (1 / 2.7)
            d = (q - 1) * min(r[j, 0], min(r[j, 1], r[j, 2]))
            if d < a:
                b, a = a, d
            elif d < b:
                b = d
        h = max(k - abs(a - b), 0.) / k
        out[i] = a + seam * h * h                             # a groove where they meet
    return out


def baobab(seed, tall, thick, boxes, arms=8, leafy=.35, cell=.15):
    """a trunk like a barrel, of a few columns grown into one, and above it short crooked arms like roots"""
    g = np.random.default_rng(seed)
    shoulder = tall * .46
    s, ends = [], []

    def go(at, way, r, long, deep):
        at, way = np.asarray(at, float), np.asarray(way, float)
        for i in range(3):                                     # crooked: every piece turns a little
            way = unit(way + g.normal(0, .20, 3) + [0, .05, 0])
            b = at + way * long / 3
            s.append([*at, *b, r * (1 - .20 * i), r * (1 - .20 * (i + 1))])
            at = b
            if deep < 2 and i < 2 and (deep == 0 or i == 1):
                side = unit(np.cross(way, g.normal(0, 1, 3)))
                go(at, unit(way * .70 + side * .80 + [0, .10, 0]), r * .50, long * .62, deep + 1)
        if deep < 2:
            go(at, way, r * .42, long * .50, deep + 1)
        else:
            ends.append((at, way, deep, r * .25))

    n = 5
    for i in range(n):                                         # the columns, each goes on as an arm
        a = 2 * np.pi * i / n + g.normal(0, .22)
        d = np.array([np.cos(a), 0, np.sin(a)])
        r = thick * .5
        h = shoulder * g.uniform(.80, 1.12)
        top = d * r * .52 + [0, h, 0]
        s.append([*(d * r * .62 - [0, .9, 0]), *(d * r * .50 + [0, h * .55, 0]), r * .62, r * .54])
        s.append([*(d * r * .50 + [0, h * .55, 0]), *top, r * .54, r * .34])
        go(top, unit(d * g.uniform(.55, .95) + [0, 1, 0]), r * .30, tall * g.uniform(.25, .32), 0)
        for e in (-.3, .3):                                    # and their feet
            b = np.array([np.cos(a + e), 0, np.sin(a + e)])
            s.append([*(b * r * g.uniform(1.45, 1.85) - [0, .75, 0]), *(b * r * .72 + [0, r * .70, 0]), r * .13, r * .30])
    s.append([0, -.5, 0, 0, shoulder * .74, 0, thick * .38, thick * .24])
    for i in range(arms - n):                                  # a few lower ones to the side
        a = 2.39996 * i + 1.1 + g.normal(0, .2)
        d = np.array([np.cos(a), 0, np.sin(a)])
        go(d * thick * .30 + [0, shoulder * g.uniform(.70, .92), 0], unit(d + [0, .35, 0]), thick * .085, tall * g.uniform(.17, .23), 1)
    s = np.array(s)
    s[:, 6:] = np.maximum(s[:, 6:], .055)

    def f(p):
        q = p * [1, .16, 1]
        near = step(tall * .62, tall * .35, p[..., 1])
        a = np.arctan2(p[..., 2], p[..., 0])
        folds = np.sin(a * 9 + 2.2 * noise(p * [.6, .25, .6], 2.2, seed, 2) + p[..., 1] * .12)
        return sticks(p, s, .62) + (.075 * folds * step(0, 1.2, np.hypot(p[..., 0], p[..., 2])) + .16 * noise(q, 1.1, seed + 1, 3, kind='lump')) * near * thick / 5.5 + .03 * noise(p, .5, seed + 2, 2)
    w = np.abs(s[:, [0, 2, 3, 5]]).max() + .5
    v, n, t = carve(f, [-w, -1.0, -w], [w, s[:, [1, 4]].max() + .5, w], cell, 0)
    o = nooks(f, v, n, 1.0, 4)
    c = np.stack([.40 + .60 * o, .75 * step(2.4, .1, v[:, 1] + 1.1 * noise(v, 1.6, seed + 3, 2)), 0 * o, 0 * o + 1], 1)
    k = Cards()
    for at, way, deep, r in ends:
        for j in range(4):
            d = unit(way + g.normal(0, .55, 3) + [0, .10, 0])
            long = tall * g.uniform(.075, .125)
            e = unit(np.cross(d, g.normal(0, 1, 3))) * long * .5
            leaf = g.random() < leafy
            k.add(at - d * long * .10, e, d * long, boxes[1 if leaf else 0], face=unit(d * .4 + [0, .8, 0]), col=(.75, .1, 0, 1), top=(1, .5, 0, 1))
    return dict(v=v, n=n, c=c, t=t, leaves=k.got(), ends=ends, f=f, sticks=s)


def kopje(seed, them, wide, tall, cell=.42):
    """a heap of granite: whale backs and rounded blocks, split along old joints. them: (x, y, z, half sizes, yaw, tip)"""
    c = np.array([b[0] for b in them], float)
    r = np.array([b[1] for b in them], float)
    m = []
    for _, _, yaw, tip in them:
        a, b = np.radians(yaw), np.radians(tip)
        ry = np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]])
        rz = np.array([[np.cos(b), np.sin(b), 0], [-np.sin(b), np.cos(b), 0], [0, 0, 1]])
        m.append(rz @ ry)
    m = np.array(m)

    def f(p):
        p = np.asarray(p, float)
        q = p.reshape(-1, 3)
        w = q + .55 * np.stack([noise(q, 6., seed + i, 2) for i in range(3)], -1)
        o = _lumps(w, c, r, m, .55, .42)
        o = o + .30 * noise(q, 4.2, seed + 5, 3) + .10 * noise(q * [1, 2.2, 1], 1.1, seed + 6, 3, kind='lump')
        # shells that come off it like an onion's
        s = noise(q, 7., seed + 7, 2)
        return (o + .16 * step(.05, .09, s) - .10 * step(-.12, -.16, s)).reshape(p.shape[:-1])
    v, n, t = carve(f, [-wide / 2, -3, -wide / 2], [wide / 2, tall, wide / 2], cell, .05)
    o = nooks(f, v, n, 3.2, 5)
    streak = noise(v * [1, .14, 1], 1.5, seed + 9, 3)          # rain and lichen have drawn dark lines down from every top
    dark = np.clip(step(.05, .34, streak) * step(.80, .15, n[:, 1]) * .95 + step(.60, .25, o) * .8, 0, 1)
    flat = step(.80, .93, n[:, 1]) * step(.12, .30, noise(v, 3.4, seed + 11, 3) + .35 * (1 - o)) * .95
    return v, n, np.stack([.30 + .70 * o, dark, flat, 0 * o + 1], 1), t, f


def mound(seed, tall, wide):
    """the clay hill of the termites: broad as it is tall, with blunt fused buttresses, no spire"""
    g = np.random.default_rng(seed)
    s = [[0, -.4, 0, 0, tall * .42, 0, wide * .50, wide * .30]]
    for i in range(7):
        a = 2.39996 * i
        d = np.array([np.cos(a), 0, np.sin(a)]) * wide * g.uniform(.16, .30)
        s.append([*(d * 1.7 - [0, .3, 0]), *(d * g.uniform(.6, .95) + [0, tall * g.uniform(.40, .92), 0]), wide * .20, wide * g.uniform(.085, .13)])
    f = lambda p: sticks(p, s, .55) + .10 * noise(p, .8, seed, 3, kind='lump') + .035 * noise(p, .22, seed + 1, 2)
    v, n, t = carve(f, [-wide, -.4, -wide], [wide, tall * 1.15, wide], .085, .02)
    o = nooks(f, v, n, .8, 4)
    return v, n, np.stack([.35 + .65 * o, .8 * step(.5, .0, v[:, 1] + .3 * noise(v, .7, seed + 2, 2)), 0 * o, 0 * o + 1], 1), t


def fallen(seed, long=8.5, r=.42):
    """an old trunk that has lain here for years, bark gone, a few stumps of boughs"""
    g = np.random.default_rng(seed)
    s = []
    x = np.linspace(-long / 2, long / 2, 7)
    y = r * .72 + .10 * np.sin(x * .9) + np.maximum(x - 1, 0) * .10
    z = .35 * np.sin(x * .55 + 1)
    for i in range(6):
        s.append([x[i], y[i], z[i], x[i + 1], y[i + 1], z[i + 1], r * (1 - .10 * i), r * (1 - .10 * (i + 1))])
    for i, (a, l) in enumerate(((.9, 1.6), (2.3, 1.1), (1.5, 2.1), (.5, 1.2))):
        j = 2 + i
        s.append([x[j], y[j], z[j], x[j] + .5 * l, y[j] + np.sin(a) * l, z[j] + np.cos(a) * l * .9, r * .36, r * .14])
    for a in np.linspace(.2, 5.9, 6):                          # torn roots
        s.append([x[0] + .1, y[0], z[0], x[0] - .55, y[0] + np.sin(a) * .85, z[0] + np.cos(a) * .85, r * .40, r * .10])
    f = lambda p: sticks(p, s, .30) + .06 * noise(p * [.25, 1, 1], .34, seed, 3, kind='lump')
    v, n, t = carve(f, [-long / 2 - 1, -.3, -2.4], [long / 2 + 1.6, 3.2, 2.4], .075, .018)
    o = nooks(f, v, n, .5, 4)
    return v, n, np.stack([.4 + .6 * o, 0 * o, 0 * o, 0 * o + 1], 1), t


# ------------------------------------------------------------ pictures, dot by dot
def _dots(d, x, y, c, r=1):
    d.rectangle([x, y, x + r, y + r - 1], fill=tuple(int(max(0, min(255, k))) for k in c) + (255,))


def feathers(tones, wood, seed_=1, lying=False, many=300, holes=.34):
    """thorn tree leaves are so small that one only sees a mist of dots on fine twigs. From the side: flat above, hanging below; lying: a torn round spray"""
    def draw(d, n, g):
        soft = ndimage.gaussian_filter(g.standard_normal((n, n)), 5)
        soft /= soft.std()
        if lying:
            mid = np.array([n * .5, n * .5])
            for i in range(9):
                a = i * .698 + g.normal(0, .2)
                p = mid + g.normal(0, 3, 2)
                for _ in range(int(n * .42 / 3)):
                    q = p + np.array([np.cos(a), np.sin(a)]) * 3
                    _line(d, p, q, np.array(wood) * g.uniform(.8, 1.2), 1)
                    p, a = q, a + g.normal(0, .13)
        else:
            for i in range(7):
                x = n * (.5 + g.normal(0, .05))
                p, a = np.array([x, n * .92]), -np.pi / 2 + (i - 3) * .36 + g.normal(0, .1)
                for _ in range(int(n * .56 / 3)):
                    q = p + np.array([np.cos(a), np.sin(a) * .62]) * 3
                    if q[1] < n * .22:
                        break
                    _line(d, p, q, np.array(wood) * g.uniform(.8, 1.2), 1)
                    p, a = q, a + g.normal(0, .10)
        for _ in range(many):                                  # small flat sprays
            if lying:
                r = np.sqrt(g.random()) * .47
                a = g.random() * 6.28
                x, y = n * (.5 + np.cos(a) * r), n * (.5 + np.sin(a) * r)
                if r > .30 and g.random() < (r - .30) * 4:
                    continue
                shade = g.uniform(.62, 1.12)
            else:
                x = n * (.5 + g.uniform(-.46, .46))
                u = abs(x / n - .5) * 2
                if g.random() < (u - .70) * 2.6:
                    continue
                top = .16 + .10 * u ** 3
                h = g.random() ** 1.5
                y = n * (top + h * (.52 - .22 * u))
                shade = 1.16 - .72 * h
            if soft[min(max(int(y), 0), n - 1), min(max(int(x), 0), n - 1)] < -holes * 1.6:
                continue
            t = np.array(tones[g.integers(len(tones))], float) * shade
            w = g.integers(4, 9)
            for k in range(int(w * 2.4)):
                qx, qy = x + g.normal(0, w * .60), y + g.normal(0, w * .26)
                if 1 <= qx < n - 3 and 1 <= qy < n - 3:
                    _dots(d, int(qx), int(qy), t * g.uniform(.80, 1.18), 1 if g.random() < .6 else 2)
    return draw


def bare_twigs(wood, tones=None, many=5, spread=.55):
    """the last twigs of a baobab: thick and short, a few with small hands of leaves"""
    def draw(d, n, g):
        def go(p, a, long, w):
            while long > 0:
                q = p + np.array([np.sin(a), -np.cos(a)]) * 4
                _line(d, p, q, np.array(wood) * g.uniform(.80, 1.15), w)
                p, long = q, long - 4
                a += g.normal(0, .16)
                if g.random() < .16 and long > 12:
                    go(p, a + g.choice([-1, 1]) * g.uniform(.5, .9), long * .65, max(w - 1, 1))
            if tones and g.random() < .85:
                for _ in range(26):
                    e = p + g.normal(0, n * .040, 2) * [1.25, 1]
                    t = np.array(tones[g.integers(len(tones))], float) * g.uniform(.72, 1.15)
                    if 1 < e[0] < n - 4 and 1 < e[1] < n - 4:
                        _dots(d, int(e[0]), int(e[1]), t, 2)
        for i in range(many):
            go(np.array([n * .5 + g.normal(0, 2), n - 1.]), (i - (many - 1) / 2) * spread / many * 2 + g.normal(0, .12), n * g.uniform(.55, .86), 3 if i % 2 == 0 else 2)
    return draw


def thorn_bush(wood, tones, leaves=260):
    def draw(d, n, g):
        def go(p, a, long, w):
            while long > 0:
                q = p + np.array([np.sin(a), -np.cos(a)]) * 3
                _line(d, p, q, np.array(wood) * g.uniform(.75, 1.2), w)
                if tones:
                    for _ in range(3):
                        e = q + g.normal(0, 3.2, 2)
                        if 1 < e[0] < n - 3 and 1 < e[1] < n * .86 and g.random() < leaves / 400:
                            _dots(d, int(e[0]), int(e[1]), np.array(tones[g.integers(len(tones))], float) * g.uniform(.7, 1.15) * (1.15 - .5 * e[1] / n), 1 if g.random() < .5 else 2)
                p, long = q, long - 3
                a += g.normal(0, .14)
                if g.random() < .17 and long > 8:
                    go(p, a + g.choice([-1, 1]) * g.uniform(.4, .9), long * .7, 1)
        for i in range(13):
            go(np.array([n * (.5 + g.normal(0, .045)), n - 1.]), g.uniform(-1.05, 1.05), n * g.uniform(.45, .78), 2 if i % 3 == 0 else 1)
    return draw


def straw(tones, heads, blades=34, tall=.94, spread=.13, bend=.30, much=.55, nods=1.):
    """a tuft of long dry grass: thin blades that bow, dark at the foot, some with a hanging head of seeds"""
    def draw(d, n, g):
        for i in range(blades):
            x = n * (.5 + g.normal(0, spread))
            h = n * tall * g.uniform(.42, 1) ** .8
            lean = (x / n - .5) * 1.1 + g.normal(0, bend)
            p = np.array([x, n - 1.])
            t = np.array(tones[g.integers(len(tones))], float) * g.uniform(.85, 1.12)
            for k in range(16):
                u = (k + 1) / 16
                q = np.array([x + lean * n * .46 * u ** 2.1, n - 1 - h * u * (1 - .16 * abs(lean) * u ** 2)])
                _line(d, p, q, t * (.40 + .56 * u), 1)
                p = q
            if g.random() < much:
                s = np.sign(lean) if lean else 1
                c = np.array(heads[g.integers(len(heads))], float)
                for k in range(8):                             # the head hangs over to its side, thin
                    u = k / 8
                    q = p + np.array([s * (1 + 7 * u) * nods, -2 + 9 * u ** 2 * nods])
                    if 1 < q[0] < n - 3 and 1 < q[1] < n - 3 and g.random() < .8:
                        _dots(d, int(q[0]), int(q[1]), c * g.uniform(.8, 1.12), 1)
    return draw


def rows(tones, wide, tall, seed, many, head=None, dark=.50):
    """many tufts in one low wide picture, for further away, one dot there is one dot of the game's picture"""
    g = np.random.default_rng(seed)
    a = np.zeros((tall, wide, 4), np.uint8)
    for _ in range(many):
        x = g.integers(0, wide)
        h = int(tall * g.uniform(.45, 1.) ** .9 * min(1., 1.25 * (1 - (2 * x / wide - 1) ** 2) ** .5 + .05))      # lower towards both ends, so that no picture ends like a wall
        if h < 1:
            continue
        t = np.array(tones[g.integers(len(tones))], float)
        lean = g.normal(0, .22)
        for k in range(h):
            u = k / max(tall - 1, 1)
            q = int(round(x + lean * k)) % wide
            c = t * (dark + (.96 - dark) * u) * g.uniform(.92, 1.08)
            if head is not None and k >= h - 2 and g.random() < .5:
                c = np.array(head, float)
            a[tall - 1 - k, q] = [*np.clip(c, 0, 255), 255]
    k = ndimage.distance_transform_edt(a[..., 3] < 100, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][k[0], k[1]]
    return a

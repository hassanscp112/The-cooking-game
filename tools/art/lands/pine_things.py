"""What stands in the pine forest: the pines with their orange upper trunks, birches, dead silver pines, the boulder that balances on a rock,
a fallen spruce with its root plate, ant hills, and the granite wall over the lake."""
import numpy as np

from scipy import ndimage

import landkit as kit
from landkit import NEAR, at, carve, noise, nooks, smax, smin, step, thin_more, unit
from plants import Cards, _line, seg

UP = np.array([0, 1., 0])


def tube(line, thick, sides, close=True):
    """a round thing along a line (k, 3), with bark that goes round it. thick: half its width at each point"""
    line, thick = np.asarray(line, float), np.asarray(thick, float)
    k = len(line)
    d = unit(np.gradient(line, axis=0))
    s = unit(np.cross(d, [.31, .17, .93]))
    r = np.cross(d, s)
    a = np.linspace(0, 2 * np.pi, sides + 1)
    o = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * r[:, None]
    v = (line[:, None] + o * thick[:, None, None]).reshape(-1, 3)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    uv = np.stack(np.broadcast_arrays(a[None] / (2 * np.pi), run[:, None] * .5), -1).reshape(-1, 2)
    i = np.arange(k * (sides + 1)).reshape(k, sides + 1)
    t = np.concatenate([np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 3)])
    n = o.reshape(-1, 3)
    if close:                                                  # its upper end, so that nobody looks into it
        t = np.concatenate([t, [[i[-1, 0], i[-1, j], i[-1, j + 1]] for j in range(1, sides - 1)]])
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    turned = (w * n[t].mean(1)).sum(1) < -1e-12
    t[turned] = t[turned][:, ::-1]
    return v, n, uv, t


class Heap:
    """several shapes with bark, as one"""

    def __init__(self):
        self.p, self.k = [[], [], [], [], []], 0

    def add(self, v, n, uv, t, c):
        c = np.broadcast_to(np.asarray(c, float), (len(v), 4))
        for q, x in zip(self.p, (v, n, uv, np.asarray(t) + self.k, c)):
            q.append(x)
        self.k += len(v)

    def got(self):
        v, n, uv, t, c = (np.concatenate(x) for x in self.p)
        return dict(v=v, n=n, uv=uv, t=t, c=c)


# ------------------------------------------------------------ small pictures
def pine_tuft(tones, wood=(112, 78, 54), bunches=7):
    """the end of a pine bough: a few twigs that turn up, each with a brush of long stiff needles"""
    def draw(d, n, g):
        ends = []
        for i in range(bunches):
            a = (i / (bunches - 1) - .5) * 1.75 + g.normal(0, .07)
            far = n * (.44 + .24 * (i % 2)) * g.uniform(.88, 1.1) * (1 - .20 * abs(a))
            p0, p1 = np.array([n * .5, n - 1.]), np.array([n * .5 + np.sin(a) * far, n * .97 - np.cos(a) * far])
            m = (p0 + p1) / 2 + [0, n * .05]
            _line(d, p0, m, wood, 2)
            _line(d, m, p1, wood, 2)
            ends.append((p1, a * .7))
        for p, a in sorted(ends, key=lambda e: e[0][1]):
            for k in range(34):                                # few and strong, so that one still sees from afar that it is a brush
                b = a + ((k * .618) % 1 - .5) * 3.5
                long = n * g.uniform(.13, .185) * (1.18 if k % 3 == 0 else .92)
                q = p + np.array([-np.sin(a), np.cos(a)]) * n * .06 * g.random()
                e = q + np.array([np.sin(b), -np.cos(b)]) * long
                t = np.array(tones[g.integers(len(tones))], float) * (.62 + .50 * (1 - p[1] / n) + .22 * np.cos(b) * (k / 34))
                _line(d, q, (q + e) / 2, np.clip(t * .85, 0, 255), 3)
                _line(d, (q + e) / 2, e, np.clip(t, 0, 255), 2)
    return draw


def birch_twigs(tones, wood=(66, 48, 42)):
    """the end of a birch bough: thin twigs that hang, each with small leaves on both sides"""
    def draw(d, n, g):
        for i in range(9):
            x = n * (.14 + .72 * i / 8) + g.normal(0, 2)
            p = np.array([n * .5 + (x - n * .5) * .35, n * (.93 - .16 * abs(i - 4) / 4 * g.uniform(.6, 1.3))])
            v = unit(np.array([(x - n * .5) / n * 2.2 + g.normal(0, .1), -1.]))
            many = int(g.uniform(11, 17))
            for j in range(many):
                e = p + v * n * .048
                _line(d, p, e, wood, 1)
                for s in (-1, 1):
                    if g.random() < .16:
                        continue
                    w = unit(np.array([-v[1], v[0]]) * s * g.uniform(.7, 1.2) + v * .5 + [0, .35])
                    m = e + w * g.uniform(3.2, 5.2)
                    r = g.uniform(2.6, 3.8)
                    c = np.array([-w[1], w[0]]) * r * .78
                    t = np.array(tones[g.integers(len(tones))], float) * g.uniform(.78, 1.16) * (.75 + .4 * (1 - e[1] / n))
                    d.polygon([tuple(m - w * r), tuple(m + c), tuple(m + w * r * 1.35), tuple(m - c)], fill=tuple(int(min(z, 255)) for z in t) + (255,))
                p, v = e, unit(v + np.array([v[0] * .10, .055]) + g.normal(0, .06, 2))
    return draw


def spruce_top(tones, wood=(70, 54, 44)):
    """a spruce bough from above: side twigs that lie forward and close together, thick with short needles"""
    def draw(d, n, g):
        for y in np.arange(n - 4, n * .10, -5.2):
            k = 1 - y / n
            reach = n * .44 * np.sin(min(k * 1.06 + .13, 1) * np.pi) ** .85 * g.uniform(.66, 1.12)
            for q in (-1, 1):
                p, v = np.array([n * .5, float(y)]), unit(np.array([q * 1., -.62 - .7 * k + g.normal(0, .08)]))
                many = int(reach / 2)
                for i in range(many):
                    w = (4.6 if i < many * .7 else 3.) * g.uniform(.8, 1.2)
                    t = np.array(tones[g.integers(len(tones))], float) * (.66 + .62 * i / max(many, 1)) * g.uniform(.85, 1.15)
                    for s in (-1, 1):
                        _line(d, p, p + v * 2.2 + s * np.array([-v[1], v[0]]) * w, np.clip(t, 0, 255), 2)
                    p = p + v * 2.
        _line(d, (n * .5, n - 1), (n * .5, n * .14), wood, 2)
    return draw


def spruce_side(tones, wood=(70, 54, 44)):
    """the same from the side: the bough runs up the picture, its twigs hang to the right like a curtain"""
    def draw(d, n, g):
        for y in np.arange(n - 3, n * .05, -5.5):
            k = 1 - y / n
            x0 = n * (.10 + .10 * np.sin(k * 2.6))
            reach = n * .80 * (1 - k) ** .55 * (.45 + .55 * np.sin(min(k * 2.2 + .35, 1.57))) * g.uniform(.55, 1.12)
            p, v = np.array([x0, float(y)]), unit(np.array([1., -.30 + g.normal(0, .10)]))
            many = int(reach / 2) + 2
            for i in range(many):
                w = (4.4 if i < many * .7 else 2.8) * g.uniform(.8, 1.2)
                t = np.array(tones[g.integers(len(tones))], float) * (1.10 - .45 * i / many) * g.uniform(.85, 1.15)
                for s in (-1, 1):
                    _line(d, p, p + v * 2.2 + s * np.array([-v[1], v[0]]) * w, np.clip(t, 0, 255), 2)
                p = p + v * 2.
                v = unit(v + [0, .006])
        for a in np.linspace(0, .93, 24):
            _line(d, (n * (.10 + .10 * np.sin(a * 2.6)), n * (1 - a) - 1), (n * (.10 + .10 * np.sin((a + .04) * 2.6)), n * (1 - a - .04) - 1), wood, 2)
    return draw


def beard(tones):
    """beard lichen: thin grey-green threads that hang from a dead twig"""
    def draw(d, n, g):
        for i in range(34):
            x = n * (.5 + g.normal(0, .17))
            long = n * g.uniform(.35, .97) * np.exp(-((x / n - .5) / .30) ** 2)
            p = np.array([x, 0.])
            t = np.array(tones[g.integers(len(tones))], float) * g.uniform(.8, 1.15)
            while p[1] < long:
                q = p + [g.normal(0, .9), 3.2]
                _line(d, p, q, np.clip(t, 0, 255), 2 if p[1] < long * .5 else 1)
                p = q
        _line(d, (n * .1, 1), (n * .9, 2), (92, 84, 76), 3)
    return draw


def berry_shrub(leaf, stem, berry=None, many=120, tall=.80):
    """bilberry or lingonberry: a low cushion of small leaves"""
    def draw(d, n, g):
        for i in range(26):
            x = n * (.5 + g.normal(0, .15))
            _line(d, (x, n - 1), (x + (x - n * .5) * .8 + g.normal(0, 5), n * (1 - tall * g.uniform(.4, .9))), stem, 1)
        for i in range(many):
            x = g.uniform(-1, 1)
            y = g.random() ** .8 * np.sqrt(max(1 - x * x, 0))
            px, py = n * (.5 + .47 * x), n * (1 - tall * y) - 2
            r = n * g.uniform(.020, .034)
            t = np.clip(np.array(leaf[g.integers(len(leaf))], float) * (.55 + .60 * y) * g.uniform(.85, 1.12), 0, 255)
            d.ellipse([px - r * 1.35, py - r * .8, px + r * 1.35, py + r * .8], fill=tuple(int(v) for v in t) + (255,))
            if berry is not None and g.random() < .13:
                r = n * .016
                d.ellipse([px - r, py - r + 3, px + r, py + r + 3], fill=tuple(int(v) for v in np.array(berry) * g.uniform(.8, 1.1)) + (255,))
    return draw


def frond(tones):
    """one leaf of a fern, foot at the lower edge: feathers side by side that get shorter towards both ends"""
    def draw(d, n, g):
        for y in np.arange(n * .90, n * .03, -7.2):
            k = 1 - y / n
            w = n * .43 * np.sin(np.pi * min(k * .92 + .10, 1)) ** .75 * (1.06 - .45 * k)
            for q in (-1, 1):
                p, t = np.array([n * .5, float(y)]), np.array(tones[g.integers(len(tones))], float) * g.uniform(.88, 1.1)
                e = p + np.array([q * w, -w * .34])
                side = np.array([0, 3.1 * (.5 + .5 * w / (n * .4))])
                d.polygon([tuple(p - side), tuple((p + e) / 2 - side * .9), tuple(e), tuple((p + e) / 2 + side * .9), tuple(p + side)], fill=tuple(int(v) for v in t) + (255,))
                _line(d, p, e, t * .72)
        _line(d, (n * .5, n - 1), (n * .5, n * .06), (92, 88, 48), 2)
    return draw


def cotton(stem, white):
    """cotton grass: a few thin stalks with a torn white tuft"""
    def draw(d, n, g):
        for i in range(30):
            x = n * (.5 + g.normal(0, .12))
            _line(d, (x, n - 1), (x + g.normal(0, 14), n * g.uniform(.45, .8)), np.array(stem) * g.uniform(.7, 1.1), 1)
        for i in range(8):
            x = n * (.5 + g.normal(0, .13))
            e = np.array([x + g.normal(0, 12), n * g.uniform(.08, .40)])
            _line(d, (x, n - 1), e, stem, 1)
            for k in range(16):
                q = e + [g.normal(1.5, 2.6), g.normal(2.5, 2.8)]
                d.ellipse([q[0] - 1.6, q[1] - 1.6, q[0] + 1.6, q[1] + 1.6], fill=tuple(int(v) for v in np.array(white) * g.uniform(.8, 1.04)) + (255,))
    return draw


# ------------------------------------------------------------ pines and birches
def pine(seed, tall, r0, boxes, crown=.56, wide=6., lean=0., bow=0., boughs=12, card=1.75, birch=False, flat=.42, cards=6):
    """a tall trunk that turns orange half way up, dead stubs under the crown, and needles in flat clouds at the ends of crooked boughs.
    Gives {trunk fine, trunk plain, needles}"""
    g = np.random.default_rng(seed)
    a0 = g.random() * 2 * np.pi
    side = np.array([np.cos(a0), 0, np.sin(a0)])
    wob = lambda h: tall * (lean * h + bow * np.sin(np.pi * h) + .012 * np.sin(h * 9 + seed) * np.minimum(h * 4, 1))
    mid = lambda h: np.asarray(h)[..., None] * UP * tall + wob(np.asarray(h))[..., None] * side + (.007 * tall * np.sin(np.asarray(h) * 13 + seed * 2))[..., None] * np.cross(side, UP)
    rad = lambda h: r0 * (1 - .86 * np.asarray(h) ** 1.15) * (1 + .55 * np.exp(-np.asarray(h) * tall / .30))
    fine, plain = Heap(), Heap()

    def bark(v, h, up_=0.):
        """how open, how orange, silver"""
        o = step(.30, .52, h + .10 * noise(v * [1, .25, 1], .9, seed, 2)) if not birch else 0 * h
        return np.stack([.62 + .38 * step(0, .12, h), o, 0 * h + up_, 0 * h + 1], 1)
    for heap, hs, sides in ((fine, np.array([-.02, .008, .03, .14, .30, .46, .62, .76, .88, .985]), 8), (plain, np.array([-.02, .03, .35, .68, .98]), 5)):
        v, n, uv, t = tube(mid(hs), rad(np.maximum(hs, 0)), sides)
        heap.add(v, n, uv, t, bark(v, v[:, 1] / tall))
    k = Cards()
    clouds, turn = [], g.random() * 6
    for i in range(boughs):
        q = (i + .5) / boughs                                  # 0 lowest, 1 top
        h = crown + (.97 - crown) * q ** .92
        turn += 2.39996 + g.normal(0, .22)
        d = np.array([np.cos(turn), 0, np.sin(turn)])
        long = wide * .5 * (.52 + .55 * np.sin(np.pi * min(q * .86 + .16, 1))) * g.uniform(.72, 1.18) * (1 if q < .85 else .62)
        rise = (-.05 + .62 * q) if not birch else (.75 - .2 * q)
        p0 = mid(np.array(h))
        p1 = p0 + (d + UP * (rise - .02)) * long * .45
        p2 = p0 + (d + UP * (rise + (.16 if not birch else -.10))) * long * .98 + np.cross(d, UP) * g.normal(0, .12) * long
        rr = max(float(rad(h)) * .42, .022)
        v, n, uv, t = tube(np.array([p0, p1, p2]), [rr, rr * .72, rr * .3], 4, False)
        fine.add(v, n, uv, t, np.stack([.62 + 0 * v[:, 0], 0 * v[:, 0] + (0 if birch else .9), 0 * v[:, 0], 0 * v[:, 0] + 1], 1))
        v, n, uv, t = tube(np.array([p0, p2]), [rr, rr * .4], 3, False)
        plain.add(v, n, uv, t, np.stack([.62 + 0 * v[:, 0], 0 * v[:, 0] + (0 if birch else .9), 0 * v[:, 0], 0 * v[:, 0] + 1], 1))
        clouds.append((p2 + UP * .1, long * g.uniform(.34, .44) + .25, q, d))
        if long > wide * .30:
            s = np.cross(d, UP) * g.choice([-1, 1])
            clouds.append((p1 + (p2 - p1) * .35 + s * long * .15 + UP * .12, long * g.uniform(.26, .34) + .2, q * .8, unit(d + s)))
    clouds.append((mid(np.array(.985)), wide * .17 + .2, 1., UP * .2 + side))
    clouds.append((mid(np.array(.93)) - side * wide * .08, wide * .16 + .2, .95, UP * .2 - side))
    top = tall * 1.02
    for c0, r, q, d0 in clouds:
        for j in range(cards):
            a = j * 2.39996 + g.random()
            u = (j + .5) / cards
            d = np.array([np.cos(a), 0, np.sin(a)])
            foot = c0 + d * r * (.15 + .62 * u) + UP * (r * flat * (.55 - .9 * u) - (.2 if not birch else 0))
            out = unit(d * (.35 + .85 * u) + UP * ((.95 - .55 * u) if not birch else (.3 - 1.1 * u)) + d0 * .25)
            e = unit(np.cross(out, g.normal(0, 1, 3) + UP * .6))
            s = card * g.uniform(.78, 1.16) * (.72 + .28 * min(r / 1.4, 1.2))
            open_ = np.clip(.46 + .30 * q + .22 * out[1] + .10 * u, .3, 1)
            k.add(foot - out * s * .22, e * s * .5, out * s, boxes[g.integers(len(boxes))], face=unit(out * .5 + d * .4 + [0, .7, 0]), col=(open_ * .62, .35, 0, 1), top=(open_, .9, 0, 1))
    if not birch:                                              # dead stubs: short, hanging, each on its own side and at its own height, so that none makes a cross with the trunk
        for i in range(5):
            h = .24 + (crown - .28) * (i + g.random() * .6) / 5
            a = i * 2.39996 + g.random()
            d = unit(np.array([np.cos(a), g.uniform(-1.5, -.8), np.sin(a)]))
            p0 = mid(np.array(h))
            v, n, uv, t = tube(np.array([p0, p0 + d * (float(rad(h)) * 1.3 + g.uniform(.18, .55))]), [.032, .012], 3, False)
            fine.add(v, n, uv, t, (.8, 0, 1, 1))
    return dict(trunk=fine.got(), plain=plain.got(), leaves=k.got(), tall=top)


def spruce(seed, tall, wide, top_, side_, beards=None, rows=22, each=5, bare=.05):
    """a narrow northern spruce whose boughs hang and turn up again at the tips, down to the ground. top_, side_: a bough's picture from above and from the side.
    beards: lichen on its lower dead twigs"""
    g = np.random.default_rng(seed)
    k = Cards()
    turn = 0.
    lean = g.normal(0, .012, 2) * tall
    mid = lambda h: np.array([lean[0] * h * h, tall * h, lean[1] * h * h])
    for i in range(rows):
        q = (i + .5) / rows
        h = bare + (.975 - bare) * q ** .88
        r = tall * wide * ((1 - h) ** .80 * (.74 + .26 * step(0, .16, h)) + .040) * g.uniform(.84, 1.12)
        turn += 1.05
        n = each if h < .72 else max(each - 1, 3)
        for j in range(n):
            if g.random() < .06 and h < .7:                    # a gap here and there
                continue
            a = turn + 2 * np.pi * j / n + g.normal(0, .22)
            d = np.array([np.cos(a), 0, np.sin(a)])
            e = np.cross(UP, d)
            drop = .74 - .95 * h + g.normal(0, .08)
            way = unit(d - UP * drop)
            long = r * g.uniform(.84, 1.20)
            o = .54 + .30 * h
            k.add(mid(h), unit(e + np.cross(way, e) * g.normal(0, .25)) * long * .40, way * long, top_[g.integers(len(top_))], face=unit(d * .7 + UP * .7), col=(o * .7, .05, 0, 1), top=(min(o + .40, 1), .4, 0, 1))
            down = unit(np.cross(way, e)) * (1 if np.cross(way, e)[1] < 0 else -1)
            w = min(long * .30, 1.05)
            k.add(mid(h) + down * w * .62, down * w, way * long * 1.02, side_[g.integers(len(side_))], face=unit(d + UP * .25), col=(o * .62, .05, 0, 1), top=(min(o + .30, 1), .4, 0, 1))
            if beards and h < .60 and g.random() < .20:
                foot = mid(h) + way * long * g.uniform(.45, .85)
                b = unit(e + d * g.normal(0, .5))
                s = g.uniform(.45, .95)
                k.hang(foot, b * s * .32, -UP * s, beards[g.integers(len(beards))], face=unit(d + UP * .4), col=(.75, .1, 0, 1), top=(.95, .9, 0, 1))
    k.add(mid(.93), (tall * .020, 0, 0), UP * tall * .085, top_[0], face=UP, col=(.7, .1, 0, 1), top=(1, .5, 0, 1))
    heap, plain = Heap(), Heap()
    hs = np.array([-.02, .02, .3, .7, .985])
    r0 = tall * .0125 + .04
    for hp, s in ((heap, 7), (plain, 4)):
        v, n, uv, t = tube(np.array([mid(h) if h > 0 else UP * h * tall for h in hs]), r0 * (1 - .93 * np.maximum(hs, 0)) * (1 + .5 * np.exp(-np.maximum(hs, 0) * tall / .3)), s)
        hp.add(v, n, uv, t, np.stack([.50 + 0 * v[:, 0], step(.5, .1, v[:, 1]) * .7, 0 * v[:, 0], 0 * v[:, 0] + 1], 1))
    return dict(trunk=heap.got(), plain=plain.got(), leaves=k.got(), tall=tall)


# ------------------------------------------------------------ carved things
def skin(f, lo, hi, cell, reach, offs, paint_, big=None):
    """carves f and gives it in several finenesses: [(v, n, t, c), ...]"""
    v, n, t = carve(f, lo, hi, cell, 0. if big is None else big)
    c = paint_(v, n, nooks(f, v, n, reach, 4))
    out = []
    for o in offs:
        t2, v2, n2, c2 = thin_more(v, n, c, t, o)
        out.append((v2, n2, t2, c2))
    return out


def snag(seed, tall=11., r0=.30):
    """a pine that died long ago and still stands: silver, twisted, its top broken off, a few crooked arms"""
    g = np.random.default_rng(seed)
    b = g.normal(0, .5, 2)
    mid = lambda h: np.array([b[0] * h * h + .16 * np.sin(h * 7 + seed), h * tall, b[1] * h * h + .16 * np.cos(h * 6 + seed)])
    hs = np.linspace(-.04, 1, 9)
    sticks = [(mid(p), mid(q), r0 * (1 - .62 * max(p, 0)), r0 * (1 - .62 * q)) for p, q in zip(hs[:-1], hs[1:])]
    for i in range(6):                                         # roots
        a = 2 * np.pi * (i + g.random() * .5) / 6
        sticks.append(((np.cos(a) * r0 * 2.6, -.22, np.sin(a) * r0 * 2.6), (0, r0 * 1.6, 0), r0 * .16, r0 * .55))
    turn = g.random() * 6
    for i in range(6):                                         # arms, each at its own height, all of them rising steeply and bent, so that none lies across the trunk
        h = .42 + .50 * (i + g.random() * .5) / 6
        turn += 2.39996 + g.normal(0, .3)
        d = unit(np.array([np.cos(turn), g.uniform(.9, 1.5), np.sin(turn)]))
        long = g.uniform(1.0, 2.3) * (1.1 - .5 * h)
        p0 = mid(h)
        p1 = p0 + d * long * .55
        p2 = p1 + unit(d + np.array([g.normal(0, .5), g.uniform(.0, .8), g.normal(0, .5)])) * long * .5
        sticks += [(p0, p1, r0 * .30, r0 * .20), (p1, p2, r0 * .20, r0 * .07)]
    top = mid(1.)

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b_, ra, rb in sticks:
            lo, hi = np.minimum(a, b_) - .5, np.maximum(a, b_) + .5
            m = ((p > lo) & (p < hi)).all(-1)
            if m.any():
                o[m] = smin(o[m], seg(p[m], a, b_, ra, rb), .06)
        ang = np.arctan2(p[..., 2], p[..., 0])
        o = o + .028 * np.sin(ang * 7 + p[..., 1] * 2.2 + 2 * noise(p, 1.6, seed, 2)) * step(.0, .1, r0 - o * 0)
        broke = p[..., 1] - top[1] + .30 + .9 * noise(p * [1, .1, 1], .17, seed + 1, 2)
        return smax(o, broke, .03)
    w = 2.6
    pt = lambda v, n, o: np.stack([.45 + .55 * o, step(.5, .05, v[:, 1] + .3 * noise(v, .4, seed, 2)) * .8, 0 * o, 0 * o + 1], 1)
    return skin(f, (-w, -.35, -w), (w, tall + .3, w), .072, .5, (.016, .055), pt)


def boulder(seed, flat, moss=.0):
    """a block the ice has carried here: round shoulders, one or two flat sides, moss on its back"""
    g = np.random.default_rng(seed)
    cuts = [(unit(g.normal(0, 1, 3) * [1, .6, 1]), g.uniform(.62, .86)) for _ in range(5)]

    def f(p):
        q = p / flat
        o = (np.linalg.norm(q, axis=-1) - 1) * .75
        for n_, d_ in cuts:
            o = smax(o, (q @ n_ - d_) * .8, .10)
        o = o + .13 * noise(p, 1.2, seed + 3, 3) + .03 * noise(p, .3, seed + 4, 2)
        return np.maximum(o, -.5 - p[..., 1])

    def pt(v, n, o):
        m = step(.35, .80, n[:, 1] + .40 * noise(v, .55, seed + 5, 3) + moss)
        return np.stack([.4 + .6 * o, m, 0 * o, 0 * o + 1], 1)
    return skin(f, (-2.1, -.6, -2.1), (2.1, 1.9, 2.1), .085, .8, (.022, .10), pt)


def balancing(seed=7):
    """a boulder seven metres long that lies on a round rock and touches it in one place no bigger than a table. The real one is in Finland. x: along it"""
    def dome(p):                                               # the smooth rock under it
        q = p - np.array([.35, -1.2, .1])
        o = (np.linalg.norm(q / np.array([5.0, 3.0, 3.9]), axis=-1) - 1) * 3.0
        return o + .28 * noise(p, 3.4, seed, 3) + .04 * noise(p, .6, seed + 1, 2)

    def stone(p):
        q = p - np.array([-.25, 3.62, 0])
        a = .115                                               # it lies a little askew
        q = np.stack([q[..., 0] * np.cos(a) + q[..., 1] * np.sin(a), -q[..., 0] * np.sin(a) + q[..., 1] * np.cos(a), q[..., 2]], -1)
        x_ = q[..., 0]
        tall = 1.34 + .20 * np.sin(x_ * .55 + .6)
        o = ((np.abs(x_ / 3.75) ** 2.8 + np.abs(q[..., 1] / tall) ** 2.6 + np.abs(q[..., 2] / (2.60 - .13 * x_)) ** 2.7) ** (1 / 2.7) - 1) * 1.55
        o = smax(o, (q @ unit(np.array([.55, .62, .55])) - 2.45) * .9, .22)
        o = smax(o, (q @ unit(np.array([-.75, -.62, .20])) - 2.55) * .9, .25)
        o = smax(o, (q @ unit(np.array([.70, -.72, -.10])) - 2.45) * .9, .25)
        o = smax(o, (q @ unit(np.array([-.15, .30, -.95])) - 2.25) * .9, .18)
        belly = q[..., 1] + 1.20 - .085 * x_ ** 2                # its underside is a shallow keel, so that daylight comes through on both sides
        o = smax(o, -belly * .95, .18)
        return o + .16 * noise(p, 2.3, seed + 3, 3) + .035 * noise(p, .5, seed + 4, 2)
    a = np.stack(np.meshgrid(np.arange(-2.5, 2.6, .1), np.arange(-1.6, 6, .02), np.arange(-1.6, 1.7, .1), indexing='ij'), -1)
    y = a[0, :, 0, 1]
    under, over = stone(a) < 0, dome(a) < 0
    low = np.where(under.any(1), y[np.argmax(under, 1)], 9.)       # the stone's lowest and the rock's highest point over every spot
    high = np.where(over.any(1), y[len(y) - 1 - np.argmax(over[:, ::-1], 1)], -9.)
    sinks = (low - high).min() + .045                              # so far down until it lies
    f = lambda p: np.minimum(dome(p), stone(p + np.array([0, sinks, 0])))

    def pt(v, n, o):
        on_top = v[:, 1] > 2.6 - sinks
        m = step(.45, .85, n[:, 1] + .45 * noise(v, .9, seed + 5, 3) + np.where(on_top, .10, -.05))
        wet = 0 * o
        return np.stack([.30 + .70 * o, m, wet, 0 * o + 1], 1)
    return skin(f, (-5.4, -.9, -4.6), (5.8, 5.7, 4.6), .105, 1.4, (.018, .05, .16), pt), f


def fallen(seed=11, long=13., r0=.34):
    """a spruce the wind has laid down, with the plate of earth and roots it has torn out standing up at its foot. Lies along +x, the plate at x = 0"""
    g = np.random.default_rng(seed)
    sticks = [((-.1, 1.05, 0), (long * .5, .95, .25), r0, r0 * .74), ((long * .5, .95, .25), (long, .66, -.1), r0 * .74, r0 * .30)]
    for i in range(15):                                        # roots, all from the middle outwards, bent
        a = 2 * np.pi * (i + g.random() * .7) / 15
        long_ = g.uniform(.9, 1.75)
        y, z = np.cos(a) * long_, np.sin(a) * long_
        p1 = (g.uniform(-.30, .05), 1.05 + y * .55, z * .55)
        sticks += [((0, 1.05, 0), p1, .17, .10), (p1, (g.uniform(-.28, .30), 1.05 + y, z), .10, .028)]

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), .07)
        q = p - np.array([-.05, 1.05, 0])
        r = np.hypot(q[..., 1], q[..., 2])
        plate = np.maximum(np.abs(q[..., 0] + .10 * noise(p, .9, seed, 2)) - .20 * step(1.5, .4, r), r - 1.18 - .34 * noise(p, .8, seed + 1, 3))
        return smin(o, plate, .08) + .035 * noise(p, .3, seed + 2, 2)

    def pt(v, n, o):
        plate = step(.55, .25, v[:, 0])
        m = step(.20, .65, n[:, 1] + .5 * noise(v, .5, seed + 3, 3)) * (1 - plate * .7)
        return np.stack([.35 + .65 * o, m, plate * step(1.55, 1.1, np.hypot(v[:, 1] - 1.05, v[:, 2])), 0 * o + 1], 1)
    k = Cards()
    return skin(f, (-.9, -.9, -2.), (long + .3, 3.2, 2.), .085, .5, (.016, .06), pt), k


def log(seed, long=7., r0=.24):
    """an old trunk on the ground, moss on its back, both ends broken"""
    g = np.random.default_rng(seed)
    b = g.normal(0, .18, 2)

    def f(p):
        h = p[..., 0] / long
        c = np.stack([p[..., 1] - r0 * .55, p[..., 2] - b[0] * np.sin(h * 3) - b[1] * h], -1)
        o = np.linalg.norm(c, axis=-1) - r0 * (1 - .30 * h) + .03 * noise(p * [.3, 1, 1], .25, seed, 2)
        ends = np.abs(p[..., 0] - long / 2) - long / 2 + .5 * noise(p * [.05, 1, 1], .14, seed + 1, 2)
        o = smax(o, ends, .04)
        for i in range(3):
            x_ = long * (.25 + .22 * i)
            o = smin(o, seg(p, (x_, r0, 0), (x_ + .22, r0 * 2.0 + .12, .25 * (-1) ** i), .05, .025), .03)
        return o

    def pt(v, n, o):
        return np.stack([.35 + .65 * o, step(.05, .55, n[:, 1] + .6 * noise(v, .45, seed + 3, 3)), 0 * o, 0 * o + 1], 1)
    return skin(f, (-.7, -.35, -.9), (long + .7, .9, .9), .055, .3, (.014, .05), pt)


def ant_hill(seed, wide=1.15, tall=.72):
    """a heap of needles as ants build it, against the sunny side of a trunk"""
    def f(p):
        r = np.hypot(p[..., 0], p[..., 2])
        return (p[..., 1] - tall * np.exp(-(r / (wide * .86)) ** 3.) + .05) * .7 + .05 * noise(p, .5, seed, 3) + .02 * noise(p, .13, seed + 1, 2)
    pt = lambda v, n, o: np.stack([.55 + .45 * o, step(.3, .7, noise(v, .4, seed + 2, 2) + .5 * step(.35, .0, v[:, 1])) * .7, 0 * o, 0 * o + 1], 1)
    return skin(f, (-1.7, -.3, -1.7), (1.7, tall + .3, 1.7), .07, .4, (.012, .05), pt)


def cushion(seed):
    """reindeer lichen: a few pale spongy lumps grown together"""
    g = np.random.default_rng(seed)
    b = [(np.array([g.normal(0, .17), .02, g.normal(0, .17)]), g.uniform(.07, .15)) for _ in range(9)]

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for c, r in b:
            o = smin(o, np.linalg.norm((p - c) * [1, 1.25, 1], axis=-1) - r, .03)
        return o + .02 * noise(p, .06, seed, 2)
    pt = lambda v, n, o: np.stack([.5 + .5 * o, 0 * o, 0 * o, 0 * o + 1], 1)
    return skin(f, (-.6, -.06, -.6), (.6, .3, .6), .035, .12, (.014, .045), pt)


def _luck(i, j, seed):
    """a number between 0 and 1 for every pair of whole numbers"""
    v = np.sin(i * 127.1 + j * 311.7 + seed * 74.7) * 43758.5453
    return v - np.floor(v)


class Wall:
    """the granite wall that comes straight out of the lake. a, b: where its foot begins and ends, with the water on the left of the way from a to b"""

    def __init__(self, a, b, tall=46.):
        self.a, self.b = np.array(a, float), np.array(b, float)
        self.long = float(np.linalg.norm(self.b - self.a))
        self.al = (self.b - self.a) / self.long
        self.out = np.array([self.al[1], -self.al[0]])
        self.tall = tall

    def so(self, xz):
        """how far along it, and how far out over the water"""
        d = np.asarray(xz, float) - self.a
        return d @ self.al, d @ self.out

    def top(self, s):
        k = s / self.long
        q = np.stack([np.asarray(s, float), 0 * np.asarray(s, float)], -1)
        return self.tall * step(-.04, .30, k) ** .8 * (1 - .95 * step(.62, 1.04, k)) + 3.4 * noise(q, 38, 301, 3) * step(0, .15, k) * step(1, .85, k)

    def face(self, s, y):
        """how far the rock stands out: sheets that have come off one behind the other, long upright cracks, a hollow under a roof"""
        s, y = np.broadcast_arrays(np.asarray(s, float), np.asarray(y, float))
        a = np.stack([s, y], -1)
        big = 5.5 * noise(a * [1, .6], 58, 311, 3) + 1.2 * noise(a, 15, 317, 2)
        out = big - .075 * y
        # granite breaks into upright blocks, and those into smaller ones. No crack goes on beyond the block it is in: the breaks of two neighbours always lie at
        # different heights, and the splits of a block never stand over those of the block below, so nowhere do two cracks cross
        u = (s + 2.4 * noise(a, 24, 312, 2) + .07 * y) / 15.
        i = np.floor(u)
        t = (y + 4.6 * noise(a, 21, 313, 2) - .16 * s) / 21. + i * .381966
        j = np.floor(t)
        many = np.where(j % 2 == 0, 2, 3)
        k = np.floor((u - i) * many)
        t2 = (y + 1.4 * noise(a, 9, 314, 2) - .12 * s) / 9. + np.where(k == 0, .75, np.where(k == many - 1, .25, .5))
        out = out + 3.2 * (_luck(i, j, 4) - .5) + 1.3 * (_luck(i * 7 + k, j * 13 + np.floor(t2), 44) - .5)
        return out

    def back(self, s):
        """how far back the land behind it must end, so that it never looks out of the face"""
        if not hasattr(self, 'row'):
            self.ss = np.arange(-40, self.long + 40, .5)
            a, y = np.meshgrid(self.ss, np.arange(0, self.tall + 2, .7), indexing='ij')
            self.row = ndimage.gaussian_filter1d(ndimage.minimum_filter1d(self.face(a, y).min(1), 13), 4) - 1.6
        return np.minimum(np.interp(s, self.ss, self.row), -3.5)

    def f(self, p):
        s, o = self.so(p[..., [0, 2]])
        y = p[..., 1]
        d1 = (o - self.face(s, y)) * .72
        d2 = y - self.top(s) - .5 * noise(p, 7, 318, 2) + .045 * np.maximum(-o - 6, 0) ** 1.1
        d3 = np.maximum(-o - 24, np.abs(s - self.long / 2) - self.long / 2 - 9 - 4 * noise(np.stack([y, 0 * y], -1), 20, 319, 2))
        return smax(smax(d1, d2, 1.6), d3, 2.)

    def build(self):
        k = np.array([self.a + self.al * s + self.out * o for s in (-16, self.long + 16) for o in (-26, 17)])
        lo, hi = np.array([k[:, 0].min(), -5, k[:, 1].min()]), np.array([k[:, 0].max(), self.tall + 9, k[:, 1].max()])

        def pt(v, n, o):
            s, d = self.so(v[:, [0, 2]])
            m = step(.62, .90, n[:, 1] * .62 + .85 * noise(v, 8, 320, 3) + .25 * step(self.tall * .55, self.tall * .2, v[:, 1]))
            run = noise(np.stack([s, v[:, 1] * .05], -1), 7., 321, 3)                    # where water runs down it after rain, from the rim, each run as long as it likes
            down = (self.top(s) - v[:, 1]) / self.tall
            wet = step(.02, .40, run - .55 * step(.25, 1.1, down + .5 * noise(np.stack([s, 0 * s], -1), 9, 324, 2))) * step(.6, .3, n[:, 1])
            wet = np.maximum(wet, step(1.0, .25, v[:, 1] + .5 * noise(v, 3, 323, 2)))
            return np.stack([.50 + .50 * o, m, wet, np.clip(v[:, 1] / 60, 0, 1)], 1)
        return skin(self.f, lo, hi, .56, 5., (.12, .36), pt, big=.05)

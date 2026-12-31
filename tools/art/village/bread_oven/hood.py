"""The straw hood over the oven, and what carries it: six forked trunks on flat stones, a bent beam from fork to fork, nine thin rafters that begin at the beam.
The straw is one round skin about the chimney: no ridges, no tip. A trunk ends in a fork, and no rafter stands over a trunk, so nothing up there makes a cross."""
import os

import numpy as np

from carve import V, Noise, Scan, Thing, grey, mix, rod, smax, smin, step, unit

N, M = Noise(29), Noise(71)
C = V(0, 0, 1.17)                                              # it goes round the chimney
APEX, COLLAR = 5.02, .36
TH = np.linspace(-np.pi, np.pi, 65)                            # round it: 0 looks to the front
POSTS = [(-2.95, 2.30), (2.95, 2.36), (3.28, .02), (1.95, -2.62), (-1.90, -2.66), (-3.26, -.06)]
RAFTERS = np.radians([-157, -118, -92, -64, -20, 21, 66, 95, 121, 158])


def _reach(th):
    """how far from the chimney the eave is"""
    x, z = np.sin(th), np.cos(th)
    lo, hi = np.zeros_like(th), np.full_like(th, 9.)
    for _ in range(40):
        m = (lo + hi) / 2
        q = (np.abs(m * x) / 3.92) ** 2.5 + (np.abs(C[2] + m * z + .02) / 3.52) ** 2.5
        lo, hi = np.where(q < 1, m, lo), np.where(q < 1, hi, m)
    return lo * (1 + .012 * np.sin(5 * th + 1) + .010 * np.sin(8 * th))


def _eave(th):
    """how high the straw's outer edge is: raised over the mouth like the brim of a hood, low behind"""
    return 2.62 + .62 * np.exp(-(th / .62) ** 2) - .10 * np.cos(th + np.pi) * -1 * (np.abs(th) > 9) - .10 * step(1.9, 3.0, np.abs(th)) + .035 * np.sin(3 * th + .6)


def top(th, s):
    """the outside; s: 0 at the chimney, 1 at the eave"""
    r = COLLAR + (_reach(th) - COLLAR) * s
    y = _eave(th) + (APEX - _eave(th)) * (1 - s ** 1.28) - .05 * np.exp(-((1 - s) / .08) ** 2)
    return np.stack([r * np.sin(th), y + .03 * np.sin(2 * th + 5 * s) * s, C[2] + r * np.cos(th)], -1)


def normal(th, s):
    e = 1e-3
    return unit(np.cross(top(th, np.minimum(s + e, 1.)) - top(th, np.maximum(s - e, 0)), top(th + e, s) - top(th - e, s)))


thick = lambda s: .24 + .07 * s
under = lambda th, s: top(th, s) - normal(th, s) * thick(s)[..., None]


def under_at(x, z):
    """height of the inside of the straw over a place; 99 where there is none"""
    x, z = np.asarray(x, float), np.asarray(z, float)
    th, r = np.arctan2(x, z - C[2]), np.hypot(x, z - C[2])
    s = (r - COLLAR) / (_reach(th) - COLLAR)
    y = _eave(th) + (APEX - _eave(th)) * (1 - np.clip(s, 0, 1) ** 1.28)
    return np.where(s < 1.0, y - thick(np.clip(s, 0, 1)) * 1.18, 99.)


def daylight(p, n, up=.5):
    """how much of the sky a place under the roof still sees, 0 to 1"""
    g = np.random.default_rng(4)
    k = 40
    y = (np.arange(k) + .5) / k
    a = np.arange(k) * 2.39996
    d = np.stack([np.sqrt(1 - y * y) * np.cos(a), y, np.sqrt(1 - y * y) * np.sin(a)], 1)
    free, all_ = np.zeros(len(p)), np.zeros(len(p))
    for v in d:
        w = np.clip(n @ v, 0, 1) + .25
        hit = np.zeros(len(p), bool)
        for t in (.3, .6, 1., 1.5, 2., 2.6, 3.2, 4., 5., 6.):
            q = p + v * t
            hit |= (q[:, 1] > under_at(q[:, 0], q[:, 2])) & (q[:, 1] < 5.2)
        free, all_ = free + w * ~hit, all_ + w
    f = free / all_
    return .34 + .66 * f                                           # the ground outside throws some back


# ------------------------------------------------------------ the wood
def curve(a, b, bow, n=6):
    t = np.linspace(0, 1, n)[:, None]
    return a * (1 - t) + b * t + np.asarray(bow) * (4 * t * (1 - t))


def tubes():
    """every trunk, branch and pole: a line of points and how thick it is there"""
    out, tops = [], []
    g = np.random.default_rng(8)
    for x, z in POSTS:
        tops.append(V(x, float(under_at(x, z)) - .27, z))
    for i, t in enumerate(tops):
        foot = V(t[0] * 1.02, .05, t[2] * 1.02)
        out.append(('post', curve(foot, t, (.07 * g.normal(), 0, .07 * g.normal()), 7), np.array([.155, .135, .122, .115, .118, .125, .105])))
    for i, a in enumerate(tops):
        b = tops[(i + 1) % len(tops)]
        front = i == 0
        n = 9
        w = np.linspace(-.04, 1.04, n)[:, None]
        L = a * (1 - w) + b * w
        bow = 4 * w[:, 0] * (1 - w[:, 0])
        out_ = unit(V((a + b)[0], 0, (a + b)[2])) * (.18 if not front else .25)
        L = L + bow[:, None] * out_
        L[:, 1] = np.minimum(under_at(L[:, 0], L[:, 2]) - .235, np.maximum(a[1], b[1]) + (.9 if front else .12) * bow)
        out.append(('beam', L, .090 + .012 * np.sin(np.arange(n) * 1.7 + i)))
        for end, m in ((a, 2), (b, n - 3)):                         # the arms of the fork: from the trunk up to the beam
            q = V(end[0] * 1.01, end[1] * .66, end[2] * 1.01)
            e = L[m] - V(0, .03, 0)
            out.append(('arm', curve(q, e, unit(end - e) * .10 - V(0, .07, 0), 6), np.array([.085, .078, .070, .066, .062, .060])))
    for i, th in enumerate(RAFTERS):
        s = np.linspace(.0, .93, 7)
        L = under(np.full(7, th), s) - normal(np.full(7, th), s) * .055
        L[:, [0, 2]] += .03 * g.normal(size=(7, 2))
        out.append(('pole', L, np.linspace(.040, .056, 7)))
    return out


def tube_mesh(line, rad, sides):
    d = np.gradient(line, axis=0)
    y = unit(d)
    x = unit(np.cross(y, V(.31, .2, .93)))
    z = np.cross(x, y)
    a = np.arange(sides) * 2 * np.pi / sides
    r = rad[:, None, None]
    v = line[:, None] + (x[:, None] * np.cos(a)[None, :, None] + z[:, None] * np.sin(a)[None, :, None]) * r
    n = len(line)
    v = np.concatenate([v.reshape(-1, 3), line[[0, -1]]])
    t = []
    for i in range(n - 1):
        for j in range(sides):
            k = (j + 1) % sides
            q = [i * sides + j, i * sides + k, (i + 1) * sides + k, (i + 1) * sides + j]
            t += [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
    for j in range(sides):
        k = (j + 1) % sides
        t += [[n * sides, j, k], [n * sides + 1, (n - 1) * sides + k, (n - 1) * sides + j]]
    t = np.array(t)
    c = v[t]
    if np.einsum('ij,ij->i', np.cross(c[:, 1] - c[:, 0], c[:, 2] - c[:, 0]), c.mean(1) - line[len(line) // 2]).mean() < 0:
        t = t[:, ::-1]
    return v, t


def wood(src):
    S = lambda n, *a, **k: Scan(src + '/' + n, *a, size=512, **k)
    bark, bare, end = S('bark_dark-rough', .6, 1.05, (1.06, .97, .86)), S('wood_grey-raw', .5, .95, (1.08, .97, .84)), S('wood_end-grain-cracked', .62, .72, (1.05, .94, .78), crop=(.15, .15, .85, .85))
    moss = S('moss_ground', .7, .52, (.95, 1., .66))
    T = tubes()

    def one(kind, line, rad, i):
        def f(p):
            d = np.full(p.shape[:-1], 9.)
            for a, b, r, q in zip(line[:-1], line[1:], rad[:-1], rad[1:]):
                d = np.minimum(d, rod(p, a, b, r, q))
            return d + .010 * (N.fbm(p, 7., 3) - .5) * 2 * (rad.mean() / .1)

        def paint(p, n, a):
            seg = np.linalg.norm(p[:, None] - line[None], axis=-1).argmin(1)
            ax = unit(np.gradient(line, axis=0))[seg]
            s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])[seg] + np.einsum('ij,ij->i', p - line[seg], ax)
            x = unit(np.cross(ax, V(.31, .2, .93)))
            q = p - line[seg]
            an = np.arctan2(np.einsum('ij,ij->i', q, np.cross(x, ax)), np.einsum('ij,ij->i', q, x))
            u = an * rad.mean()
            off = i * .37
            b = bark.at(u / .55 + off, s / .75 + off)
            w = bare.at(u / .30 + off, s / .9 + off)
            k = step(.40, .60, N.fbm(p + i, 1.6, 3) + {'post': -.02, 'arm': .10, 'beam': .12, 'pole': .25}[kind])        # where hands and ropes have worn the bark away
            c = mix(b, w, k) * (.92 + .22 * np.sin(i * 2.1))
            if kind == 'post':
                c = mix(c, moss.on(p, n, .6), step(.52, .66, N.fbm(p, 3., 3) + .30 * step(.7, .0, p[:, 1])) * .7)
                c = c * (.55 + .45 * step(.0, .35, p[:, 1]))[:, None]
            c = np.where((np.abs(np.einsum('ij,ij->i', n, ax)) > .8)[:, None], end.at(np.cos(an) * .4 + .5, np.sin(an) * .4 + .5), c)
            return c * (.45 + .55 * a)[:, None]
        k = object.__new__(Thing)
        k.name, k.f, k.paint, k.dots, k.reach, k.fine = kind.title(), f, paint, {'post': .75, 'arm': .6, 'beam': .6, 'pole': .5}[kind], .06, .003
        k.v, k.t = tube_mesh(line, rad, {'post': 8, 'arm': 6, 'beam': 7, 'pole': 4}[kind])
        k.places = []
        Thing.all.append(k)
        k.put()
    for i, (kind, line, rad) in enumerate(T):
        one(kind, line, rad, i)

    # each trunk stands on a flat stone, so that it does not rot
    rock, lichen = S('stone_blocks-worn', .45, .92, (1.03, 1., .95), crop=(.04, .28, .30, .42)), S('moss_rock-lichen', .30, 1.0, (1.05, 1., .90))

    def pad(p):
        e = np.hypot(p[..., 0] / 1.12, p[..., 2])
        a = np.arctan2(p[..., 2], p[..., 0])
        return smax(e - .27 - .03 * np.sin(3 * a + 1) - .015 * np.sin(5 * a), np.abs(p[..., 1] - .02) - .085, .04) - .012 * (N.fbm(p, 6., 3) - .5) * 2
    k = Thing('Pad', pad, (-.38, -.12, -.36), (.38, .16, .36), .016, 90, lambda p, n, a: mix(rock.on(p, n, .8), lichen.on(p, n, .7), step(.45, .6, N.fbm(p, 4., 3))) * (.4 + .6 * a)[..., None] * step(-.12, .06, p[..., 1])[..., None], cut=lambda m: m[:, 1] < -.04)
    for i, (x, z) in enumerate(POSTS):
        k.put(x * 1.02, .015, z * 1.02, i * 1.3, dim=.85 + .06 * (i % 4))
    return T


def straw_picture(src, px=256):
    """one picture for all the straw, it repeats sideways. From above: three quarters stalks that run down, then their cut ends, then loose ones with nothing behind them"""
    from PIL import Image
    s = Scan(src + '/reed_thatch', .5, 1.0, (1.24, 1.05, .74), size=512)
    y, x = np.mgrid[0:px, 0:px] / px
    a = s.at(x * 1.0, y * 1.0)
    a = a * (.86 + .28 * M(np.stack([x * 1., y * .0, 0 * x], -1) * 1., 37.))[..., None]
    g = np.random.default_rng(3)
    e0, f0 = int(px * .75), int(px * .875)
    ends = np.zeros((f0 - e0, px, 3))
    base = grey(a).mean()
    cell = g.random(((f0 - e0) // 2 + 1, px // 2))
    cell = np.kron(cell, np.ones((2, 2)))[:f0 - e0, :px]
    ends[:] = V(.62, .47, .27) * (base / .45) * (.34 + .95 * cell[..., None] ** 1.5)
    a[e0:f0] = ends
    al = np.ones((px, px))
    loose = np.zeros((px - f0, px))
    for i in range(0, px, 1):
        h = (px - f0) * np.clip(.35 + .30 * np.sin(i * 2 * np.pi / px * 7) * .5 + .45 * g.random() ** 2, .1, 1) * (g.random() < .80)
        loose[:int(h), i] = 1
        a[f0:, i] = a[f0:, i] * 0 + V(.60, .46, .26) * (base / .45) * (.45 + .75 * g.random())
    al[f0:] = loose
    a = np.clip(a, 0, 1)
    return Image.fromarray((np.dstack([a, al]) * 255 + .5).astype(np.uint8), 'RGBA')


class Sheet:
    def __init__(self):
        self.v, self.n, self.u, self.c, self.t, self.k = [], [], [], [], [], 0

    def grid(self, P, n, u, c, flip=False):
        a, b = P.shape[:2]
        i = np.arange(a * b).reshape(a, b) + self.k
        q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
        t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        self.t.append(t[:, ::-1] if flip else t)
        self.v.append(P.reshape(-1, 3)), self.n.append(np.broadcast_to(n, P.shape).reshape(-1, 3)), self.u.append(u.reshape(-1, 2)), self.c.append(c.reshape(-1, 4))
        self.k += a * b

    def done(self):
        return [np.concatenate(x) for x in (self.v, self.n, self.u, self.t, self.c)]


def straw(th, courses, rows, inner):
    """COLOR: r light of the day, g green and grey of age, b 1 inside, a how bright"""
    s = Sheet()
    g = np.random.default_rng(6)
    long = 4.3
    cut = np.linspace(0, 1, courses + 1) ** .92
    wave = lambda j: 0 * th if j in (0, courses) else .016 * np.sin(th * (7 + j) + j * 2.) + .010 * np.sin(th * (13 + 2 * j) + j)
    age = lambda P: np.clip(step(.40, .68, N.fbm(P * V(1, .6, 1), 1.1, 4)) * (.55 + .45 * step(1., -2., P[..., 2])), 0, 1)
    for j in range(courses):
        a, b = cut[j] + wave(j), cut[j + 1] + wave(j + 1)
        w = np.linspace(0, 1, rows)[:, None]
        q = a * (1 - w) + b * w
        T_ = np.broadcast_to(th, q.shape)
        n = normal(T_, np.clip(q, .002, 1))
        lift = (.012 + .068 * w ** 1.2) * (1 if courses > 3 else .6)
        P = top(T_, np.clip(q, 0, 1)) + n * lift[..., None]
        tiles = max(2, round(2 * np.pi * np.interp((cut[j] + cut[j + 1]) / 2, [0, 1], [.5, 3.6]) / 1.55))
        u = np.stack([T_ / (2 * np.pi) * tiles + j * .31, .03 + (q - cut[j] + .02) * long / 1.55 * .9 + .06 * (j % 3)], -1)
        u[..., 1] = np.clip(u[..., 1], .01, .74)
        tone = (.94 + .10 * np.sin(j * 2.3)) + .10 * (N.fbm(P, 1.7, 2) - .5) * 2
        dark = 1 - .34 * np.exp(-(w * (1 / courses) * long / .10)) if j else 0 * w + 1           # in the shade of the course above
        s.grid(P, n, u, np.stack([0 * tone + dark, age(P), 0 * tone, tone], -1), flip=True)
        if j < courses - 1:                                          # the thick edge of the course
            E = np.stack([P[-1], top(th, np.clip(b, 0, 1)) + n[-1] * .006 - V(0, .01, 0)], 0)
            uu = np.stack([np.stack([u[-1, :, 0], 0 * th + .755], -1), np.stack([u[-1, :, 0], 0 * th + .81], -1)], 0)
            o = unit(E[0] - top(th, np.clip(b - .02, 0, 1)) * V(1, 1, 1))
            s.grid(E, np.stack([o, o]), uu, np.stack([np.stack([0 * th + .95, 0 * th, 0 * th, 0 * th + .95], -1), np.stack([0 * th + .6, 0 * th, 0 * th, 0 * th + .7], -1)], 0), flip=True)
    # the eave: straw cut off straight, as thick as an arm is long
    one = np.ones_like(th)
    n = normal(th, one)
    up, lo = top(th, one) + n * .078, under(th, one)
    o = unit(np.stack([np.sin(th), 0 * th - .25, np.cos(th)], -1))
    P = np.stack([up, up * .5 + lo * .5 + o * .045, lo], 0)
    tl = round(2 * np.pi * 3.7 / 1.1)
    uu = np.stack([np.stack([th / (2 * np.pi) * tl, 0 * th + k], -1) for k in (.757, .81, .868)], 0)
    s.grid(P, np.stack([unit(o + n * .6), o, unit(o - V(0, .6, 0))]), uu, np.stack([np.stack([0 * th + r, .25 * age(k), 0 * th, 0 * th + b], -1) for r, k, b in ((1., up, 1.), (.85, up, .92), (.6, up, .75))], 0), flip=True)
    # its inside
    w = np.linspace(.0, 1, inner)[:, None]
    T_ = np.broadcast_to(th, (inner, len(th)))
    w_ = np.broadcast_to(w, T_.shape)
    P = under(T_, w_)
    u = np.stack([T_ / (2 * np.pi) * 10, .02 + np.abs(((w_ * long / 1.55) % 1.4) - .7)], -1)
    n = -normal(T_, np.clip(w_, .002, 1))
    d = np.clip((daylight((P + n * .03).reshape(-1, 3), n.reshape(-1, 3)) - .20).reshape(P.shape[:2]), .05, 1) * .75 + .24 * w_ ** 2 + .10
    s.grid(P, n, u, np.stack([d, 0 * d, 0 * d + 1, .80 + .12 * (N.fbm(P, 2.2, 2) - .5) * 2], -1))
    return s


def fringe(s, th):
    """loose stalks that hang out of the eave"""
    for k, (off, long, sh) in enumerate(((.012, .13, 0.), (-.09, .11, .37))):
        lo = under(th, np.ones_like(th)) + np.stack([np.sin(th), 0 * th, np.cos(th)], -1) * off + V(0, .02, 0)
        dn = lo - V(0, long, 0) + np.stack([np.sin(th), 0 * th, np.cos(th)], -1) * .015
        n = unit(np.stack([np.sin(th), 0 * th - .1, np.cos(th)], -1))
        tl = round(2 * np.pi * 3.7 / 1.1)
        u = np.stack([np.stack([th / (2 * np.pi) * tl + sh, 0 * th + v], -1) for v in (.882, .995)], 0)
        s.grid(np.stack([lo, dn]), np.stack([n, n]), u, np.stack([np.stack([0 * th + r, 0 * th, 0 * th, 0 * th + b], -1) for r, b in ((.6, .75), (.75, .95))], 0), flip=True)


def make(glb, src, out):
    straw_picture(src).save(os.path.join(out, 'straw.png'), optimize=True)
    m = glb.material('Straw')
    many = []
    for k, (seg, courses, rows, inner) in enumerate(((57, 5, 3, 5), (33, 4, 2, 3), (19, 2, 2, 2))):
        th = np.linspace(-np.pi, np.pi, seg)
        s = straw(th, courses, rows, inner)
        if k < 2:
            fringe(s, th)
        v, n, u, t, c = s.done()
        glb.add('Straw' + ('_L%d' % k if k else ''), v, n, u, t, m, colours=c)
        many.append(len(t))
    print('Straw triangles', *many)

"""The wider land round the camp: the pond's water, the jetty, the rock wall, the storm's fallen trunks, the gates of the road, and what the game has to know of it."""
import base64

import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import ConvexHull, Delaunay

import layout as at
import pond_map
from kit import Shape, curve, step, stone, tube, unit

GRID = .25                                       # the table of where feet may go
LO, HI = np.array([-58., -34.]), np.array([38., 36.])
r3 = lambda v: [round(float(x), 3) for x in v]
flat3 = lambda q, y: np.array([q[0], y, q[1]])


# ------------------------------------------------------------ the pond
def pond_skin():
    """its surface, like water.skin(): corner colour shade, depth, foam, seen by the fire"""
    g = np.random.default_rng(3)
    rim = at.POND
    out = unit(np.stack([np.gradient(rim[:, 1]), -np.gradient(rim[:, 0])], 1))
    out = out * np.sign(at.pond(rim + out * .5) - at.pond(rim - out * .5))[:, None]
    p = np.concatenate([(rim + out * r)[k % 3::e] for k, (r, e) in enumerate([(.55, 6), (.1, 5), (-.5, 5), (-1.4, 6), (-3., 9)])])
    q = g.random((900, 2)) * [36, 28] + [-52, -19]
    q = q[at.pond(q) < -4]
    keep = []
    for i in range(len(q)):
        if all(np.hypot(*(q[i] - q[j])) > 2.4 for j in keep):
            keep.append(i)
    p = np.concatenate([p, q[keep]])
    t = Delaunay(p).simplices
    t = t[at.pond(p[t].mean(1)) < .45]
    y = np.full(len(p), at.POND_LEVEL)
    v = np.stack([p[:, 0], y, p[:, 1]], 1)
    up = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1]
    t = np.where((up < 0)[:, None], t[:, ::-1], t)
    deep = np.clip((y - at.height(p, feet=False)) / .5, 0, 1)
    mouth = at.stream.point(at._mouth - .2)
    foam = .5 * step(1.8, .5, np.hypot(*(p - mouth).T))
    near = np.hypot(p[:, 0], p[:, 1] - 4) < 30
    see = np.zeros(len(p))
    see[near] = at.seen(v[near] + [0, .03, 0])
    s = Shape()
    s.mesh(v, t, p, np.stack([.7 + .3 * step(.5, 4., -at.pond(p)), deep, foam, see], 1))
    return s


# ------------------------------------------------------------ things made of wood
def box(s, m, x, y, z, size, colour=(1., 0., 0., 0.), tile=2.):
    """a board. x, y, z: its directions, size: along each of them; the picture's grain runs along x"""
    m, ax = np.asarray(m, float), [unit(a) for a in (x, y, z)]
    h = np.asarray(size, float) / 2
    for k in range(3):
        a, b = [i for i in range(3) if i != k]
        for sign in (-1, 1):
            c = [m + ax[k] * h[k] * sign + ax[a] * h[a] * i + ax[b] * h[b] * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            n = np.cross(c[1] - c[0], c[2] - c[0])
            if n @ ax[k] * sign < 0:
                c = c[::-1]
            uv = [((p - m) @ ax[1 if k == 0 else (b if a == 0 else a)] / tile + m[0] * 3.1, (p - m) @ ax[0 if k else 2] / tile + m[2] * 1.7) for p in c]
            s.mesh(c, [[0, 1, 2], [0, 2, 3]], uv, np.tile(colour, (4, 1)))


def jetty():
    """planks all one way, on round posts that end under them"""
    s, g = Shape(), np.random.default_rng(12)
    a, b = at.JETTY
    j = at.L['jetty']
    d = unit(b - a)
    side = np.array([-d[1], d[0]])
    L = np.linalg.norm(b - a)
    x = 0.
    while x < L - .1:
        w = .19 + .05 * g.random()
        q = a + d * (x + w / 2) + side * g.normal() * .03
        turn = g.normal() * .02
        along = side + d * turn
        box(s, flat3(q, j['top'] - .03 + g.normal() * .006), flat3(along, g.normal() * .01), [0, 1, 0], flat3(d, 0), [j['width'] + .10 * (g.random() - .5), .055, w - .018], (.72 + .28 * g.random(), .3 * (g.random() < .3), .5 * (g.random() < .25), 0.))
        x += w
    for u in np.linspace(.12, .98, 4):
        for k in (-1, 1):
            q = a + d * L * u + side * k * (j['width'] / 2 - .09)
            y = float(at.height([q], feet=False)[0])
            tube(s, [flat3(q, y - .3), flat3(q + g.normal(size=2) * .02, j['top'] - .055)], [.075, .07], 7, 2., lambda p, t, k_: np.stack([.45 + .4 * step(at.POND_LEVEL, at.POND_LEVEL + .15, p[:, 1]), 0 * t, .8 * step(at.POND_LEVEL + .2, at.POND_LEVEL, p[:, 1]), 0 * t], 1), .08, int(g.integers(1e6)))
    return s


def windfall(bark, ends):
    """what the storm threw down, all the same way; and the one that fell into the pond"""
    bars = []
    for k, w in enumerate(at.L['windfall'] + [at.L['sunken']]):
        a, b, r = np.array(w['from']), np.array(w['to']), w['thick'] / 2
        n = 9
        u = np.linspace(0, 1, n)
        q = a + (b - a) * u[:, None]
        h = at.height(q)
        if k < 3:
            y = np.maximum(np.linspace(h[0], h[-1], n), h - .15) + r * .86
        else:
            y = np.linspace(h[0] + r * .8, at.POND_LEVEL - .12, n)
        path = np.stack([q[:, 0], y, q[:, 1]], 1)
        rad = r * (1 - .28 * u)
        paint = lambda p, t, a_: np.stack([.45 + .55 * step(-.6, .3, np.cos(a_)), 0 * t, np.clip(step(.45, .65, at.N1.fbm(p + 11, .9, 2) + .3 * np.cos(a_)), 0, 1), 0 * t], 1)
        tube(bark, path, rad, 10, 2., paint, .05, 40 + k, start=(0, 1, 0), ends=ends)
        for i in range(0, n - 1, 4):
            bars.append(dict(a=r3(path[i]), b=r3(path[min(i + 4, n - 1)]), r=round(float(rad[i + 2]) * .95, 3)))
    return bars


# ------------------------------------------------------------ what ends the land
def square(q, cell=16.):
    """the name of the square of the land it stands in"""
    return '%d_%d' % tuple(np.floor(np.asarray(q, float) / cell).astype(int) + 9)


def boulder(s, m, along, out, size, seed, base, green):
    """an angular block of rock: a box with broken corners, turned to face the land (`out` points away from it). base: how high its foot stands"""
    if at.past([m[[0, 2]]])[0] > at.BEYOND['ground']:
        return
    g = np.random.default_rng(seed)
    box = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)])
    q = np.repeat(box, 2, 0)
    q *= 1 - np.stack([g.random(16) * k for k in (.34, .30, .42)], 1) * (g.random((16, 3)) < .7)
    q = np.concatenate([q, [[g.normal() * .2, g.normal() * .15, -.5 - .16 * g.random()], [g.normal() * .15, .5 + .08 * g.random(), g.normal() * .1]]])
    tip = g.normal(size=3) * [.10, .07, .13]
    q = q @ np.array([[1, tip[2], tip[1]], [-tip[2], 1, tip[0]], [-tip[1], -tip[0], 1]]).T * size
    e = np.stack([flat3(along, 0.), [0., 1., 0.], flat3(out, 0.)])
    p = q @ e + m
    h, c, off = ConvexHull(p), p.mean(0), g.random(2)
    dull = .86 + .14 * g.random()
    for f in h.simplices:
        t = p[f]
        n = np.cross(t[1] - t[0], t[2] - t[0])
        if n @ (t.mean(0) - c) < 0:
            t, n = t[::-1], -n
        n = unit(n)
        if n @ e[2] > .45 or n[1] < -.8:                            # nobody sees its back
            continue
        ax = np.abs(n).argmax()
        uv = [(x[[2, 0, 0][ax]] / 2. + off[0], -x[[1, 2, 1][ax]] / 2. + off[1]) for x in t]
        low = (t[:, 1] - c[1]) / size[1] + .5
        shade = dull * (.34 + .66 * step(-.05, .55, low)) * (.62 + .38 * step(-.1, .6, t[:, 1] - base))
        moss = np.clip(step(.45, .85, n[1]) * (.35 + .65 * green) + .55 * green * step(.55, .9, low), 0, 1)
        s.tris([t], [uv], [np.stack([shade, moss, 0 * shade, 0 * shade], 1)])


def _rim():
    """along the end of the land: places, the way out of it, metres from the start"""
    b = at.BOUNDS
    out = unit(np.stack([np.gradient(b[:, 1]), -np.gradient(b[:, 0])], 1))
    out = out * np.sign(at.bounds(b[:, :2] + out * .5) - at.bounds(b[:, :2] - out * .5))[:, None]
    return b, out, np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(b[:, :2], axis=0), axis=1))])


def cliff():
    """the rock wall: rows of broken blocks that lean back, mossy on top, in the same squares as the ground. The road's bank only has a few that look out of the earth"""
    g = np.random.default_rng(31)
    parts, n = {}, 0
    b, out, s = _rim()
    for row in range(5):
        x = 1.3 * g.random()
        while x < s[-1]:
            long = 1.15 + 1.5 * g.random() ** 1.4
            i = min(int(np.searchsorted(s, x + long / 2)), len(b) - 1)
            x += long * .74
            high = b[i, 2]
            q0 = b[i, :2]
            bank = abs(at.road.at([q0])[1][0]) < 9
            rows = max(1, int(round(high / 1.1)))
            if high < 1.0 or row >= rows or g.random() < (.72 + .1 * row if bank else .05 + .05 * row):
                continue
            tall = high / rows * (1.22 + .35 * g.random())
            q = q0 + out[i] * (1.02 + .40 * row + g.normal() * .15 - .3 * (g.random() < .15))
            if abs(at.road.at([q])[1][0]) < at.HALF + 1.0 + long / 2 or at.brim([q])[0][0] < long * .5 or at.pond([q])[0] < .5:
                continue
            foot = float(at.height([q0])[0])
            a = np.array([out[i][1], -out[i][0]])
            green = float(step(.42, .62, at.N2.fbm(at.lift(np.array([q]), 21.), .35, 2)[0]))
            boulder(parts.setdefault(square(q), Shape()), flat3(q, foot - .22 + (row + .45) * high / rows), a, out[i], np.array([long, tall, 1.5]), 3000 + n, foot, green)
            n += 1
    # the stream comes over the wall between big ones
    for k, (d, w, h, up, back) in enumerate(((-1.55, 1.9, 1.5, 0, -.30), (-1.42, 1.5, 1.7, 1.05, .15), (-1.75, 2.1, 1.5, 2.35, .60), (1.75, 2.2, 1.1, 0, -.45), (1.45, 1.5, 1.9, .75, .05), (1.85, 2.0, 1.4, 2.40, .50), (2.6, 1.2, .8, 0, -1.1), (-2.7, 1.3, .7, 0, -.9))):
        q = at.stream.point(at._rock - .1 - back, d)
        i = int(np.argmin(np.hypot(*(b[:, :2] - q).T)))
        foot = float(at.height([b[i, :2]])[0])
        boulder(parts.setdefault(square(q), Shape()), flat3(q, foot - .3 + up + h / 2), unit(np.array([out[i][1], -out[i][0]]) + out[i] * g.normal() * .22), out[i], np.array([w, h, 1.6]), 3900 + k, foot, 1.)
    # what broke off lies at its foot
    for _ in range(420):
        i = int(g.integers(len(b)))
        q = b[i, :2] + out[i] * (.15 - 2.2 * g.random() ** 2) + g.normal(size=2) * .2
        w = .22 + .55 * g.random() ** 2.2
        if b[i, 2] < 1.8 or abs(at.road.at([q])[1][0]) < at.HALF + .5 + w or at.brim([q])[0][0] < w or at.pond([q])[0] < .3 or at.trail([q])[0] < w * .6 or (at.bounds([q])[0] < -.1 - w / 2 and w > .5):
            continue
        pebble(parts.setdefault(square(q), Shape()), q, w, 5000 + n)
        n += 1
    return parts


def pebble(s, q, w, seed, moss=.5):
    if at.past([q])[0] > at.BEYOND['ground']:
        return
    y = float(at.height([q], feet=False)[0])
    g = np.random.default_rng(seed)
    near = np.hypot(q[0], q[1] - 4) < 20
    see = float(at.seen(np.array([[q[0], y + w * .3, q[1]]]))[0]) if near else 0.
    dull = .7 + .3 * g.random()
    stone(s, flat3(q, y), np.array([w, w * (.45 + .35 * g.random()), w * (.7 + .4 * g.random())]), seed, 2., lambda p, n_: np.stack([dull * (.5 + .5 * step(-.02, w * .22, p[:, 1] - y)), np.full(3, step(.5, .9, n_[1]) * moss * (g.random() < .7)), np.zeros(3), np.full(3, see)], 1), .22, 9)


def stones():
    """small ones where feet and water have washed them out: round the pond, along the paths, in the hollow. Low enough to step over"""
    g = np.random.default_rng(37)
    parts, n = {}, 0
    rim = at.POND
    j = np.array(at.L['jetty']['from'])
    for _ in range(330):
        i = int(g.integers(len(rim)))
        q = rim[i] + g.normal(size=2) * .55
        p, w = at.pond([q])[0], .14 + .42 * g.random() ** 2.4
        if not -1.1 < p < 1.3 or at.beside(at.L['bank'][0], at.L['bank'][-1], [q])[0] < 1.6 and w > .22 or on_jetty([q])[0] or np.hypot(*(q - j)) < 1.2 or at.brim([q])[0][0] < .3 or at.bounds([q])[0] > .5:
            continue
        pebble(parts.setdefault(square(q), Shape()), q, w, 7000 + n, .35)
        n += 1
    lines = [(c, w) for c, w in at.TRAILS.values()]
    for _ in range(520):
        c, half = lines[int(g.integers(len(lines)))]
        i = int(g.integers(1, len(c) - 1))
        t = unit(c[i + 1] - c[i - 1])
        q = c[i] + np.array([-t[1], t[0]]) * (half + .10 + .5 * g.random() ** 2) * (1 if g.random() < .5 else -1)
        w = .10 + .32 * g.random() ** 2.6
        if at.outside([q])[0] < .5 or at.pond([q])[0] < .3 or at.brim([q])[0][0] < .3 or at.trail([q])[0] < .03 or abs(at.road.at([q])[1][0]) < at.HALF + .3 or at.bounds([q])[0] > .3:
            continue
        pebble(parts.setdefault(square(q), Shape()), q, w, 8000 + n, .8)
        n += 1
    x, z, w = at.L['islet']
    for k in range(9):
        a = k * .7 + g.random() * .3
        q = np.array([x, z]) + np.array([np.cos(a), np.sin(a)]) * w * (.62 + .25 * g.random())
        pebble(parts.setdefault(square(q), Shape()), q, .35 + .45 * g.random(), 9000 + k, .8)
    return parts


def stumps(bark, ends):
    """what somebody sawed off long ago: one can sit on it, chop on it, and mushrooms like it"""
    g = np.random.default_rng(43)
    for x, z, thick, tall in at.L['stumps']:
        q = np.array([x, z], float)
        y = float(at.height([q])[0])
        r = thick / 2
        turn = g.random() * 6.28
        k = 11
        flare = 1 + .30 * np.clip(np.cos(np.arange(k) / k * 6.283 * 4 + g.random() * 6), 0, 1)
        rad = np.stack([r * 1.42 * flare, r * 1.10 * (1 + (flare - 1) * .45), r * np.ones(k), r * .97 * np.ones(k)])
        path = np.array([flat3(q, y - .16), flat3(q, y + tall * .28), flat3(q, y + tall * .8), flat3(q + g.normal(size=2) * .02, y + tall)])
        tube(bark, path, rad, k, 2., lambda p, t, a, y=y: np.stack([.45 + .55 * step(0, .3, p[:, 1] - y), .9 * step(.55, .2, t) * (np.sin(a * 2 + x) > -.3), 0 * t, 0 * t], 1), .05, int(g.integers(1e6)), turn, ends=ends)


def gate(k):
    """a wall of pointed trunks side by side across the road, no bar on it anywhere: two leaves that hang between two thicker posts and swing out of the land.
    Returns (what stands, [left leaf, right leaf], where): a leaf's zero is its hinge, at the height of the road"""
    s, g = Shape(), np.random.default_rng(50 + k)
    m = at.L['gates'][k]
    s0 = float(at.road.at([m['near']])[0][0])
    mid = at.road.point(s0)
    e = at.road.point(s0 + .5) - at.road.point(s0 - .5)
    way = unit(e) * (1 if np.hypot(*(mid + e - [0, 6])) > np.hypot(*(mid - e - [0, 6])) else -1)       # out of the land
    side = np.array([-way[1], way[0]])
    y0 = float(at.height([mid])[0])
    paint = lambda y: lambda p, t, a: np.stack([.5 + .5 * step(0, .6, p[:, 1] - y), 0 * t, .75 * step(.75, .1, p[:, 1] - y) * (np.sin(a * 2 + y * 9) > -.5), 0 * t], 1)
    HALF_WAY = 1.72
    for sign in (-1, 1):                                              # the palings beside it, up to the rock
        x = HALF_WAY + .46
        while x < 3.6:
            r = .125 + .035 * g.random()
            q = mid + side * sign * (x + r) + way * g.normal() * .02
            y = float(at.height([q], feet=False)[0])
            top = y0 + 2.15 - .16 * (x - HALF_WAY) + .16 * g.random()
            if top > y + .4:
                tube(s, [flat3(q, y - .2), flat3(q, (y + top) / 2), flat3(q + g.normal(size=2) * .015, top)], [r, r * .97, r * .90], 7, 2., paint(y), .05, int(g.integers(1e6)), close=True)
            x += 2 * r - .005
        q = mid + side * sign * (HALF_WAY + .22)
        y = float(at.height([q], feet=False)[0])
        tube(s, [flat3(q, y - .3), flat3(q, y0 + 1.4), flat3(q, y0 + 3.0), flat3(q, y0 + 3.12)], [.235, .215, .205, .15], 8, 2., paint(y), .04, int(g.integers(1e6)), close=True)
    leaves = []
    for sign in (-1, 1):
        l = Shape()
        x = .015
        while x < HALF_WAY - .06:
            r = min(.105 + .04 * g.random(), (HALF_WAY - x) / 2)
            u = HALF_WAY - (x + r)                                      # metres from the middle of the road
            q = -side * sign * (x + r) + way * g.normal() * .008
            top = 2.35 + .32 * np.cos(u * 1.0) + .10 * g.random()
            low = .07 + max(0., float(at.height([mid + side * sign * u])[0]) - y0)
            tube(l, [flat3(q, low), flat3(q, 1.3), flat3(q, top)], [r, r * .97, r * .90], 7, 2., paint(0.), .05, int(g.integers(1e6)), close=True)
            x += 2 * r - .008
        leaves.append(l)
    hinge = [r3(flat3(mid + side * sign * HALF_WAY, y0)) for sign in (-1, 1)]
    lamp = [r3(flat3(mid + side * sign * (HALF_WAY + .20) - way * .34, y0 + 2.38)) for sign in (-1, 1)]
    return s, leaves, dict(at=r3(flat3(mid, y0)), out=r3(flat3(way, 0)), name=m['name'], wide=2 * HALF_WAY, hinges=hinge, lamps=lamp, behind=r3(flat3(at.road.point(s0 + 3. * np.sign(e @ way)), 0)))


def lantern():
    """hangs on the gate's posts: (iron and wood, the glowing horn panes), zero where it hangs. Four panes, no bars over them"""
    s, l = Shape(), Shape()
    dark = lambda p, t, a: np.tile([.55, 0, 0, 0], (len(p), 1))
    ring = lambda y, r: [[np.cos(a) * r, y, np.sin(a) * r] for a in (np.pi / 4 + np.arange(4) * np.pi / 2)]
    def cone(o, y0, r0, y1, r1, c):
        a, b = ring(y0, r0), ring(y1, r1)
        for i in range(4):
            j = (i + 1) % 4
            v = [a[i], a[j], b[j], b[i]]
            n = np.cross(np.subtract(v[1], v[0]), np.subtract(v[2], v[0]))
            if n @ np.mean(v, 0) * 1. < 0 and abs(n[1]) < np.linalg.norm(n) * .99:
                v = v[::-1]
            o.mesh(v, [[0, 1, 2], [0, 2, 3]], [[0, 0], [.12, 0], [.12, .15], [0, .15]], np.tile(c, (4, 1)))
    cone(s, -.12, .15, -.02, .02, [.8, 0, 0, 0])                         # its little roof
    cone(s, -.125, .152, -.12, .15, [.6, 0, 0, 0])
    cone(l, -.36, .092, -.125, .105, [1, 0, 0, 0])
    cone(s, -.40, .115, -.36, .115, [.7, 0, 0, 0])
    s.mesh(ring(-.36, .115)[::-1], [[0, 1, 2], [0, 2, 3]], [[0, 0], [.1, 0], [.1, .1], [0, .1]], np.tile([.7, 0, 0, 0], (4, 1)))
    tube(s, [[0, -.03, 0], [0, .16, 0]], [.012, .012], 4, 2., dark)
    return s, l


# ------------------------------------------------------------ for the game
def walk(gates, wade=False):
    """how far feet are from where they must not go, minus where they are there already: a table the game looks up. Trunks and logs are not in it.
    wade: for cooks, who go through the pool and the whole pond too. Everybody else keeps out of deep water"""
    fine = GRID / 2
    n = ((HI - LO) / fine).astype(int) + 1
    x, z = np.meshgrid(LO[0] + fine * np.arange(n[0]), LO[1] + fine * np.arange(n[1]))
    q = np.stack([x.ravel(), z.ravel()], 1)
    ok = at.bounds(q) < -.12
    if not wade:
        b, _, pool = at.brim(q)
        x0, x1, zd = at.DIP
        ok &= at.pond(q) > -at.WADE
        ok &= ~(pool & (b < .10)) & ~((np.abs(q[:, 0] - (x0 + x1) / 2) < 1.1) & (q[:, 1] < zd) & (q[:, 1] > zd - 2.4))
    for g in gates:
        d = q - np.array(g['at'])[[0, 2]]
        ok &= ~((d @ np.array(g['out'])[[0, 2]] > -.55) & (np.hypot(*d.T) < 9))
    for x_, z_, w in [] if wade else [at.L['islet']]:
        ok &= np.hypot(q[:, 0] - x_, q[:, 1] - z_) > w + 3
    a, e = at.JETTY
    d, L = unit(e - a), np.linalg.norm(e - a)
    u, side = (q - a) @ d, np.abs((q - a) @ np.array([-d[1], d[0]]))
    ok |= (u > -.3) & (u < L - .16) & (side < at.L['jetty']['width'] / 2 - .14)
    ok = ok.reshape(n[1], n[0])
    far = distance_transform_edt(ok) - distance_transform_edt(~ok)
    far = (far - .5 * np.sign(far)) * fine
    far = gaussian_filter(far, .7)[::2, ::2]
    return dict(cell=GRID, x=LO[0], z=LO[1], wide=far.shape[1], long=far.shape[0], unit=1 / 40, d=base64.b64encode((np.clip(far * 40, -127, 127)).round().astype(np.int8).tobytes()).decode()), far


def on_jetty(q):
    a, e = at.JETTY
    d, L = unit(e - a), np.linalg.norm(e - a)
    u, side = (q - a) @ d, np.abs((q - a) @ np.array([-d[1], d[0]]))
    return (u > -.05) & (u < L + .05) & (side < at.L['jetty']['width'] / 2 + .06)


def table(high, bed, lo, cell, size):
    """how high things lie and, under water, how much deeper feet go"""
    x, z = np.meshgrid(lo[0] + cell * np.arange(size[0]), lo[1] + cell * np.arange(size[1]))
    q = np.stack([x.ravel(), z.ravel()], 1)
    top, low = high(q), bed(q)
    j = on_jetty(q)
    top[j] = low[j] = at.L['jetty']['top']
    mm = (np.clip(top, -30, 30) * 1000).round().astype('<i2')
    cm = np.clip((top - low) * 100, 0, 255).round().astype(np.uint8)
    b = lambda a: base64.b64encode(a.tobytes()).decode()
    return dict(cell=cell, x=float(lo[0]), z=float(lo[1]), wide=int(size[0]), long=int(size[1]), mm=b(mm), wet=b(cm))


SMALL = ('dip', 'windfall', 'thyme', 'garlic', 'mint', 'penny_bun', 'mushroom', 'sorrel', 'walnut')      # low things that a bush or a root would hide


def spots(far, green=()):
    """for the gathering: in every place a handful of spots that are free and within reach, and sticks along the paths.
    green: the ferns and bushes, see leaves.green_places. What is small never grows under one of them, nor between the roots of a tree"""
    g = np.random.default_rng(19)
    look = lambda q: map_coordinates(far, [[(q[1] - LO[1]) / GRID], [(q[0] - LO[0]) / GRID]], order=1)[0]
    trunk = np.array([[*t['at'], t['solid']] for t in at.TREES] + [[x, z, w * .6] for x, z, w, _ in at.L['stumps']])
    logs = at.L['windfall'] + [at.L['fallen'], at.L['sunken']]
    clear = lambda q, r: look(q) > r and (np.hypot(trunk[:, 0] - q[0], trunk[:, 1] - q[1]) - trunk[:, 2]).min() > r and min(at.beside(w['from'], w['to'], [q])[0] - w['thick'] / 2 for w in logs) > r * .6
    leafy = np.array([[x, z, (.60 * s + .30) if what == 'Bush' else (.60 * s + .20)] for what, x, z, s, _ in green]).reshape(-1, 3)
    gs = np.random.default_rng(191)
    def seen(q, much):                                           # much: 1 all of that room, less where the place is overgrown
        roots = np.hypot(trunk[:, 0] - q[0], trunk[:, 1] - q[1]) - trunk[:, 2]
        return roots.min() > .75 * much and (np.hypot(leafy[:, 0] - q[0], leafy[:, 1] - q[1]) - leafy[:, 2] * much).min() > 0
    out, all_ = [], []
    for p in at.L['gather']:
        got, r = [], .5 if p['kind'] in ('hazel', 'sumac') else .22
        for _ in range(4000):
            a, d = g.random() * 6.283, p['r'] * g.random() ** .5
            q = np.array(p['at']) + d * np.array([np.cos(a), np.sin(a)])
            if clear(q, r) and all(np.hypot(*(q - o)) > (2.2 if r > .3 else .75) for o in got):
                got.append(q)
            if len(got) == p['spots']:
                break
        if len(leafy) and p['kind'] in SMALL:                     # the others stay where they were
            got, old = [], got
            for much in (1., .85, .7, .55):
                for _ in range(3000):
                    a, d = gs.random() * 6.283, p['r'] * gs.random() ** .5
                    q = np.array(p['at']) + d * np.array([np.cos(a), np.sin(a)])
                    if len(got) < p['spots'] and clear(q, r) and seen(q, much) and all(np.hypot(*(q - o)) > .75 for o in got + all_):
                        got.append(q)
            got += old[len(got):]
            all_ += got                                          # and not in among what grows next to it
        out.append(dict(kind=p['kind'], at=r3(p['at']), r=p['r'], spots=[r3([*q, r]) for q in got]))
    got = []
    for _ in range(20000):
        q = LO + (HI - LO) * g.random(2)
        d = at.trail([q])[0]
        if .1 < d < 5 and at.outside([q])[0] > .4 and at.pond([q])[0] > .6 and clear(q, .3) and all(np.hypot(*(q - o)) > 2.4 for o in got):
            got.append(q)
        if len(got) == at.L['sticks']:
            break
    out.append(dict(kind='stick', at=[0., 0.], r=60., spots=[r3([*q, .3]) for q in got]))
    x, z, r = at.L['wood_place']
    out.append(dict(kind='wood_place', at=[x, z], r=r, spots=[[x, z, r]]))
    return out


def facts():
    j = at.L['jetty']
    return dict(pond=dict(map=pond_map.FACTS, middle=at.L['pond']['middle'], level=at.POND_LEVEL, outline=[r3(p) for p in at.POND[::4]], wade=at.WADE, islet=at.L['islet']),
                jetty={'from': j['from'], 'to': j['to'], 'width': j['width'], 'top': j['top']}, bank=at.L['bank'],
                trails={k: [r3(p) for p in c[::4]] for k, (c, w) in at.TRAILS.items()})

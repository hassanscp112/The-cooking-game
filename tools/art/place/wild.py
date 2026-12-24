"""The wider land round the camp: the pond's water, the jetty, the rock wall, the storm's fallen trunks, the gates of the road, and what the game has to know of it."""
import base64

import numpy as np
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import Delaunay, cKDTree

import layout as at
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
def cliff():
    """boulders on the face of the rock wall and at its foot, in the same squares as the ground"""
    g = np.random.default_rng(31)
    parts = {}
    b = at.BOUNDS
    out = unit(np.stack([np.gradient(b[:, 1]), -np.gradient(b[:, 0])], 1))
    out = out * np.sign(at.bounds(b[:, :2] + out * .5) - at.bounds(b[:, :2] - out * .5))[:, None]
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(b[:, :2], axis=0), axis=1))])
    x, n = 0., 0
    while x < s[-1]:
        i = int(np.searchsorted(s, x))
        high = b[min(i, len(b) - 1), 2]
        x += .75 + .6 * g.random()
        if high < 1.8:
            continue
        for row, (d, y0) in enumerate([(.55, 0.), (1.2, .45), (2.1, .85)]):
            if g.random() < .30 + .12 * row:
                continue
            q = b[i, :2] + out[i] * (d + g.normal() * .22) + g.normal(size=2) * .25
            w = (1.0 + 1.3 * g.random() ** 1.6) * (high / 4.6) ** .5
            if abs(at.road.at([q])[1][0]) < at.HALF + 1.2 + w / 2 or at.brim([q])[0][0] < w * .5 or at.pond([q])[0] < .3:
                continue
            y = float(at.height([q])[0])
            c = '%d_%d' % tuple(np.floor(q / 16.).astype(int) + 9)
            stone(parts.setdefault(c, Shape()), np.array([q[0], y, q[1]]), np.array([w, w * (.8 + .5 * g.random()), w * .85]), 3000 + n, 2.,
                  lambda p, m, y=y: np.stack([.45 + .55 * step(0, .5, p[:, 1] - y), np.full(3, step(.55, .9, m[1]) * .8), np.zeros(3), np.zeros(3)], 1), .3, 13)
            n += 1
    # the stream comes over the wall between two big ones
    for k, d in enumerate((-1.25, 1.2, -1.5, 1.55)):
        q = at.stream.point(at._rock - (.1 if k < 2 else -.9), d)
        c = '%d_%d' % tuple(np.floor(q / 16.).astype(int) + 9)
        w = 1.7 if k < 2 else 1.1
        stone(parts.setdefault(c, Shape()), np.array([q[0], float(at.height([q])[0]) - .3, q[1]]), np.array([w, w * 1.4, w]), 3900 + k, 2., lambda p, m: np.stack([.8 + 0 * p[:, 0], np.full(3, step(.5, .9, m[1]) * .9), np.zeros(3), np.zeros(3)], 1), .2, 16)
    return parts


def gate(k):
    """a wall of pointed trunks side by side across the road, no bar on it anywhere: two leaves between two thicker posts. Returns the shape and where it stands"""
    s, g = Shape(), np.random.default_rng(50 + k)
    m = at.L['gates'][k]
    s0 = float(at.road.at([m['near']])[0][0])
    mid = at.road.point(s0)
    e = at.road.point(s0 + .5) - at.road.point(s0 - .5)
    way = unit(e) * (1 if np.hypot(*(mid + e - [0, 6])) > np.hypot(*(mid - e - [0, 6])) else -1)       # out of the land
    side = np.array([-way[1], way[0]])
    x = -2.9
    while x < 2.9:
        r = .135 + .03 * g.random()
        post = abs(abs(x + r) - 1.85) < .17
        r = .22 if post else r
        q = mid + side * (x + r) + way * g.normal() * .02
        y = float(at.height([q], feet=False)[0])
        top = (3.1 if post else 2.35 + .25 * np.cos((x + r) * 1.1) + .12 * g.random()) + float(at.height([mid])[0])
        tube(s, [flat3(q, y - .2), flat3(q, (y + top) / 2), flat3(q + g.normal(size=2) * .015, top)], [r, r * .97, r * .92], 7, 2., lambda p, t, a, y=y: np.stack([.5 + .5 * step(0, .6, p[:, 1] - y), 0 * t, .7 * step(.7, .1, p[:, 1] - y), 0 * t], 1), .05, int(g.integers(1e6)), close=not post)
        x += 2 * r + .005
    return s, dict(at=r3(flat3(mid, float(at.height([mid])[0]))), out=r3(flat3(way, 0)), name=m['name'], wide=3.4)


# ------------------------------------------------------------ for the game
def walk(gates):
    """how far feet are from where they must not go, minus where they are there already: a table the game looks up. Trunks and logs are not in it"""
    fine = GRID / 2
    n = ((HI - LO) / fine).astype(int) + 1
    x, z = np.meshgrid(LO[0] + fine * np.arange(n[0]), LO[1] + fine * np.arange(n[1]))
    q = np.stack([x.ravel(), z.ravel()], 1)
    ok = (at.bounds(q) < -.12) & (at.pond(q) > -at.WADE)
    b, _, pool = at.brim(q)
    x0, x1, zd = at.DIP
    ok &= ~(pool & (b < .10)) & ~((np.abs(q[:, 0] - (x0 + x1) / 2) < 1.1) & (q[:, 1] < zd) & (q[:, 1] > zd - 2.4))
    for g in gates:
        d = q - np.array(g['at'])[[0, 2]]
        ok &= ~((d @ np.array(g['out'])[[0, 2]] > -.55) & (np.hypot(*d.T) < 9))
    for x_, z_, w in [at.L['islet']]:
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


def spots(far):
    """for the gathering: in every place a handful of spots that are free and within reach, and sticks along the paths"""
    g = np.random.default_rng(19)
    look = lambda q: map_coordinates(far, [[(q[1] - LO[1]) / GRID], [(q[0] - LO[0]) / GRID]], order=1)[0]
    trunk = np.array([[*t['at'], t['solid']] for t in at.TREES])
    logs = at.L['windfall'] + [at.L['fallen'], at.L['sunken']]
    clear = lambda q, r: look(q) > r and (np.hypot(trunk[:, 0] - q[0], trunk[:, 1] - q[1]) - trunk[:, 2]).min() > r and min(at.beside(w['from'], w['to'], [q])[0] - w['thick'] / 2 for w in logs) > r * .6
    out = []
    for p in at.L['gather']:
        got, r = [], .5 if p['kind'] in ('hazel', 'sumac') else .22
        for _ in range(4000):
            a, d = g.random() * 6.283, p['r'] * g.random() ** .5
            q = np.array(p['at']) + d * np.array([np.cos(a), np.sin(a)])
            if clear(q, r) and all(np.hypot(*(q - o)) > (2.2 if r > .3 else .75) for o in got):
                got.append(q)
            if len(got) == p['spots']:
                break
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
    return dict(pond=dict(middle=at.L['pond']['middle'], level=at.POND_LEVEL, outline=[r3(p) for p in at.POND[::4]], wade=at.WADE, islet=at.L['islet']),
                jetty={'from': j['from'], 'to': j['to'], 'width': j['width'], 'top': j['top']}, bank=at.L['bank'],
                trails={k: [r3(p) for p in c[::4]] for k, (c, w) in at.TRAILS.items()})

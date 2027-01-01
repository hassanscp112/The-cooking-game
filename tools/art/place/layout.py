"""Reads layout.json and answers questions about the place: how high is the ground here, how far is the road, does the fire see this spot."""
import json
import os

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

from kit import Noise, curve, step, unit

HERE = os.path.dirname(os.path.abspath(__file__))
L = json.load(open(os.path.join(HERE, 'layout.json')))
N1, N2, N3 = Noise(2), Noise(17), Noise(33)
FIRE = np.array([L['fire'][0], 0., L['fire'][1]])
FLAME = FIRE + [0, .55, 0]
CAMP_FIRE = np.array([L['camp_fire'][0], 0., L['camp_fire'][1]])       # the travelers' own, before the cart; FIRE is the cooks', under the tripod behind it
RING = L['fire_ring']
COOK = L['fire_ring_cook']                                      # and only so far out towards the cart
EMBERS = np.array([L['embers'][0], 0., L['embers'][1]])         # raked out of the ring: here the kettle stands
ROAD = curve(L['road'], .2)


def _on(a, b, more):
    p = curve([a, b, *more], .2)
    return p[np.argmin(np.hypot(*(p - b).T)) + 1:]


_west = _on(L['road'][1], L['road'][0], L['road_on']['West'])[::-1]
ROAD = np.concatenate([_west, ROAD, _on(L['road'][-2], L['road'][-1], L['road_on']['East'])])
TRACK = curve(L['cart_track'], .2)
HALF, TRACK_HALF = L['road_half'], L['track_half']
WHEEL = 1.02                                    # half the distance between the cart's wheels
CLEARING = curve(L['clearing'] + L['clearing'][:1], .25)[:-1]
OAK = L['great_oak']
WHEELS = [(-1.03, .262, .30), (.93, .262, .40), (-1.03, -.262, .30), (.93, -.262, .40)]      # x, z, radius of the cart's wheels
# ------------------------------------------------------------ the wider map: a hollow between rocks, the road's bank and a pond
X0, Z0, X1, Z1 = -76., -50., 54., 54.             # the ground is made in here
_ring = lambda p: curve(np.concatenate([np.asarray(p, float), np.asarray(p[:1], float)]), .25)[:-1]
BOUNDS = _ring(L['bounds'])                       # x, z, how high the rock or the bank rises there
POND = _ring(L['pond']['outline'])
POND_LEVEL, WADE = L['pond']['level'], L['wade']
TRAILS = {k: (curve(t['line'], .25), t['wide'] / 2) for k, t in L['trails'].items()}


class Field:
    """how far it is to the rim of a closed line, plus outside and minus inside, looked up in a table"""
    CELL = .25

    def __init__(self, poly):
        self.size = int((Z1 - Z0) / self.CELL) + 1, int((X1 - X0) / self.CELL) + 1
        x, z = np.meshgrid(X0 + self.CELL * np.arange(self.size[1]), Z0 + self.CELL * np.arange(self.size[0]))
        q = np.stack([x.ravel(), z.ravel()], 1)
        d, i = cKDTree(poly[:, :2]).query(q)
        self.d = np.where(inside(poly[:, :2], q), -d, d).reshape(self.size)
        self.extra = gaussian_filter(poly[i, 2].reshape(self.size), 3.) if poly.shape[1] > 2 else None

    def look(self, table, q):
        q = np.atleast_2d(q)
        return map_coordinates(table, [(q[:, 1] - Z0) / self.CELL, (q[:, 0] - X0) / self.CELL], order=1, mode='nearest')

    def __call__(self, q):
        return self.look(self.d, q)




class Line:
    """distance to a bent line: how far along (m) and how far beside it (left is minus, right is plus)"""
    def __init__(self, p, zero=0):
        self.p, self.t = p, cKDTree(p)
        self.s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        self.s = self.s - self.s[zero]
        d = unit(np.gradient(p, axis=0))
        self.d, self.n = d, np.stack([-d[:, 1], d[:, 0]], 1)

    def at(self, q):
        q = np.asarray(q, float)
        _, i = self.t.query(q)
        off = q - self.p[i]
        beside = (off * self.n[i]).sum(-1)
        along = (off * self.d[i]).sum(-1)
        far = np.hypot(beside, np.where((i == 0) | (i == len(self.p) - 1), along, 0))
        return self.s[i] + along, np.copysign(far, beside)

    def point(self, s, beside=0.):
        x = np.stack([np.interp(s, self.s, self.p[:, k]) for k in (0, 1)], -1)
        n = unit(np.stack([np.interp(s, self.s, self.n[:, k]) for k in (0, 1)], -1))
        return x + n * np.asarray(beside)[..., None]


road, track = Line(ROAD, len(_west)), Line(TRACK)          # counted from where the road once began, so the camp's stones stay as they are
BEYOND = L['beyond']
_s = float(road.at([next(g for g in L['gates'] if g['name'] == BEYOND['gate'])['near']])[0][0])
_at, _way = road.point(_s), unit(road.point(_s + .5) - road.point(_s - .5))


def past(q):
    """metres past the gate behind which the next land begins. South of the camp the forest goes on as ever, there it is far below 0"""
    q = np.atleast_2d(q)
    return np.where((q[:, 0] > 9.) & ((q[:, 1] > 20.) | (q[:, 0] > 40.)), (q - _at) @ _way, -99.)


def banks(q):
    """where the road runs between the steep banks behind that gate"""
    return past(q) > -3


_edge = cKDTree(CLEARING)


def inside(poly, q):
    q = np.atleast_2d(q)
    a, b = poly, np.roll(poly, -1, 0)
    hit = np.zeros(len(q), int)
    for (x0, z0), (x1, z1) in zip(a, b):
        c = (z0 > q[:, 1]) != (z1 > q[:, 1])
        with np.errstate(divide='ignore', invalid='ignore'):
            hit += c & (q[:, 0] < (x1 - x0) * (q[:, 1] - z0) / (z1 - z0) + x0)
    return hit % 2 == 1


def outside(q):
    """metres out of the clearing, negative inside"""
    q = np.atleast_2d(q)
    d = _edge.query(q)[0]
    return np.where(inside(CLEARING, q), -d, d)


bounds, pond = Field(BOUNDS), Field(POND)          # metres out of the walkable land, metres from the pond's water


def trail(q):
    """metres from the edge of the nearest trodden path, negative on it"""
    q = np.atleast_2d(q)
    return np.min([t.query(q)[0] - w for t, w in _trails], 0)


_trails = [(cKDTree(p), w) for p, w in TRAILS.values()]
JETTY = [np.array(L['jetty'][k], float) for k in ('from', 'to')]


def beside(a, b, q):
    """distance from places to a straight line between two points"""
    a, b, q = np.asarray(a, float), np.asarray(b, float), np.atleast_2d(q)
    u = np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
    return np.linalg.norm(q - a - (b - a) * u[:, None], axis=1)


def log_ends(k):
    g = L['logs'][k]
    r = g['thick'] / 2
    a, b = np.array([g['from'][0], 0, g['from'][1]]), np.array([g['to'][0], 0, g['to'][1]])
    lift = np.array([0, r * .88, 0])             # it has sunk in a little
    return a + lift, b + lift, r


# ------------------------------------------------------------ trees: the ones round the clearing by hand, the rest of the forest by dice
def forest():
    out = [dict(at=OAK[:2], size=OAK[2], turn=OAK[3], kind='Oak', solid=1.25)]
    for i, (x, z, s) in enumerate(L['trees']):
        out.append(dict(at=[x, z], size=s, turn=(i * 2.399) % 6.283, kind='Near_%d' % (i % 3), solid=.62 * s))
    g = np.random.default_rng(12)
    here = np.array([0., 6.])
    for i in range(60000):
        a, r = g.random() * 2 * np.pi, 9 + 32 * g.random() ** .75
        q = here + [np.cos(a) * r, np.sin(a) * r]
        s = .7 + .8 * g.random() ** 1.4
        if abs(road.at(q)[1]) < HALF + 1.0 + .75 * s or abs(track.at(q)[1]) < TRACK_HALF + 1. + .7 * s or outside(q)[0] < 1.7 + .7 * s:
            continue
        far = np.hypot(*q - here)
        if any(np.hypot(*(q - o['at'])) < (1.35 + .035 * far) * (.55 + .5 * (s + min(o['size'], 1.6))) for o in out):
            continue
        near = far < 17
        k = int(g.integers(0, 3))
        out.append(dict(at=[float(q[0]), float(q[1])], size=float(s), turn=float(g.random() * 6.283), kind=('Mid_%d' if near else 'Far_%d') % k, solid=.62 * s))
        if len(out) == 230:
            break
    return out


# ------------------------------------------------------------ the water behind the cart
STREAM = curve(L['stream'], .2)
stream = Line(STREAM)
POOL, LEVEL, DIP = L['pool'], L['level'], L['dip']
_sp = stream.at(np.array([POOL[:2]]))[0][0]
_in, _out = _sp - POOL[3] - .02, _sp + POOL[2] * .92       # where the stream runs into the pool, and where it leaves it
FALLS = [(_in - .42, .20, .30), (_in - 2.7, .24, .32), (_in - 6.0, .30, .36), (_in - 10.5, .34, .40), (_out + 2.2, .12, .30)]       # begins at, how deep, how long


_mouth = stream.s[int(np.argmax(pond(STREAM) < .1))]        # where it runs into the pond
_rock = stream.s[int(np.argmax(bounds(STREAM) < .6))]        # where it comes over the rock wall
SPRING = (_rock - .3, 3.6, .55)
FALLS.append((_mouth - 1.1, (LEVEL - .012 * (_mouth - 1.1 - _out) - FALLS[4][1]) - POND_LEVEL, .5))


def level(s):
    """how high the water stands at a place along the stream"""
    s = np.asarray(s, float)
    y = LEVEL + .022 * np.maximum(_in - .42 - s, 0) - .012 * np.maximum(np.minimum(s, _mouth - 1.1) - _out, 0)
    for a, deep, long in FALLS + [SPRING]:
        y = y + (deep * (1 - np.clip((s - a) / long, 0, 1)) if a < _sp else -deep * np.clip((s - a) / long, 0, 1))
    return y


def brim(q):
    """metres from the water's edge, negative in the water; also how far along the stream, and whether it is the pool"""
    q = np.atleast_2d(np.asarray(q, float))
    s, d = stream.at(q)
    w = N2.fbm(lift(q, 21.), .9, 2) - .5
    run = np.abs(d) - L['stream_half'] * (1 + .5 * np.sin(s * .9)) ** .5 + .30 * w
    k = np.hypot((q[:, 0] - POOL[0]) / POOL[2], (q[:, 1] - POOL[1]) / POOL[3])
    dip = step(1.0, .5, np.abs(q[:, 0] - (DIP[0] + DIP[1]) / 2)) * step(DIP[2] - 1.1, DIP[2] - .7, q[:, 1])       # the rim is straight where one kneels
    pool = (k - 1) * min(POOL[2:]) * np.maximum(1, k ** .2) + .34 * w * (1 - dip)
    return np.minimum(run, pool), np.where(pool < run, np.clip(s, _in, _out), s), pool < run


def off_the_water(trees):
    """a tree that would stand in the stream steps back from it"""
    out = []
    for i, t in enumerate(trees):
        q = np.array(t['at'], float)
        need = t['solid'] * 1.35 + .30
        for _ in range(60):
            b = brim([q])[0][0]
            if b > need:
                break
            e = .05
            g = np.array([brim([q + [e, 0]])[0][0] - brim([q - [e, 0]])[0][0], brim([q + [0, e]])[0][0] - brim([q - [0, e]])[0][0]])
            q = q + unit(g) * .12
        moved = np.hypot(*(q - t['at'])) > .01
        if moved and i > len(L['trees']) and any(np.hypot(*(q - o['at'])) < (t['solid'] + o['solid']) * 1.3 for o in out):
            continue
        t['at'] = [float(q[0]), float(q[1])]
        out.append(t)
    return out


def lift(p, k):
    return np.stack([p[..., 0] + 40, np.full(p.shape[:-1], k), p[..., 1] + 40], -1)


def station(q):
    """metres to the nearest place that is kept for a station round the cart, negative inside it"""
    q = np.atleast_2d(np.asarray(q, float))
    out = np.full(len(q), np.inf)
    for p in L['stations']:
        t, d = np.radians(p['turn']), q - p['at']
        e = np.abs(np.stack([d[:, 0] * np.cos(t) - d[:, 1] * np.sin(t), d[:, 0] * np.sin(t) + d[:, 1] * np.cos(t)], 1)) - p['half']
        out = np.minimum(out, np.hypot(*np.maximum(e, 0).T) + np.minimum(e.max(1), 0))
    return out


def free(q, r):
    """metres of room a trunk of this radius has here: paths, places, the pond, the view from the camp to the jetty"""
    q = np.atleast_2d(np.asarray(q, float))
    out = np.minimum(np.minimum(trail(q) - .55, pond(q) - .9), station(q) - .9)
    for x, z, w in L['clear']:
        out = np.minimum(out, np.hypot(q[:, 0] - x, q[:, 1] - z) - w)
    for p in L['gather']:
        if not p['trees']:
            out = np.minimum(out, np.hypot(q[:, 0] - p['at'][0], q[:, 1] - p['at'][1]) - p['r'] - .3)
    for w in L['windfall'] + [L['fallen'], L['sunken']]:
        out = np.minimum(out, beside(w['from'], w['to'], q) - w['thick'] / 2 - .5)
    for i in L['gates']:
        out = np.minimum(out, np.hypot(q[:, 0] - i['near'][0], q[:, 1] - i['near'][1]) - 3.6)
    out = np.minimum(out, np.minimum(beside(*JETTY, q) - 3.5, beside(L['bank'][0], L['bank'][-1], q) - 2.6))
    x, z, w = L['walnut']
    out = np.minimum(out, np.hypot(q[:, 0] - x, q[:, 1] - z) - 5.)
    return out - r


def wide_forest(old):
    """the camp's trees stay where they are, but none stands in a path or in the pond. Further out new ones: room to run between them where one walks, thick beyond"""
    out = []
    room = free([t['at'] for t in old], np.array([t['solid'] for t in old]))
    limit = bounds([t['at'] for t in old])
    for i, t in enumerate(old):
        near = np.hypot(t['at'][0], t['at'][1] - 6) < 17
        south = t['at'][1] > 12 and road.at(np.array([t['at']]))[1][0] * SOUTH > 0
        if i <= len(L['trees']) or (room[i] > 0 and (near or (south and limit[i] > .4))):
            out.append(t)
    x, z, s = L['walnut']
    out.append(dict(at=[x, z], size=s, turn=1.1, kind='Walnut', solid=1.25 * s))
    g = np.random.default_rng(77)
    n = 40000
    q = np.stack([X0 + 4 + (X1 - X0 - 8) * g.random(n), Z0 + 4 + (Z1 - Z0 - 8) * g.random(n)], 1)
    size, turn = .72 + .75 * g.random(n) ** 1.5, g.random(n) * 6.283
    kind = (np.floor(q[:, 0] / 12.) * 5 + np.floor(q[:, 1] / 12.) * 7).astype(int) % 3            # one shape for each square of the forest (CELL in clearing.gd): a phone draws them all in one go
    lim = bounds(q)
    high = bounds.look(bounds.extra, q)
    room = np.minimum(free(q, .62 * size), np.minimum(np.abs(road.at(q)[1]) - HALF - .9 - .62 * size, np.minimum(np.abs(track.at(q)[1]) - TRACK_HALF - .9 - .62 * size, outside(q) - 1.6 - .62 * size)))
    room = np.minimum(room, brim(q)[0] - .62 * size * 1.35 - .30)
    ok = (room > 0) & (lim < 17) & ~((lim > -.9) & (lim < 2.9) & (high > 1.))                      # none on the face of the rock
    have, cell = {}, 6.
    for t in out:
        have.setdefault((int(t['at'][0] // cell), int(t['at'][1] // cell)), []).append((*t['at'], min(t['size'], 1.6)))
    for i in np.flatnonzero(ok):
        gap = 4.3 if lim[i] < 0 else 2.5 + .10 * lim[i]
        c = int(q[i, 0] // cell), int(q[i, 1] // cell)
        if any(np.hypot(q[i, 0] - o[0], q[i, 1] - o[1]) < gap * (.5 + .25 * (size[i] + o[2])) for a in (-1, 0, 1) for b in (-1, 0, 1) for o in have.get((c[0] + a, c[1] + b), ())):
            continue
        have.setdefault(c, []).append((q[i, 0], q[i, 1], size[i]))
        out.append(dict(at=[float(q[i, 0]), float(q[i, 1])], size=float(size[i]), turn=float(turn[i]), kind='Wild_%d' % kind[i], solid=.62 * float(size[i])))
    return out


SOUTH = np.sign(road.at(np.array([[0., 30.]]))[1][0])
TREES = wide_forest(off_the_water(forest()))
TREES.append(dict(at=[L['islet'][0] - .5, L['islet'][1] - .3], size=.62, turn=.8, kind='Wild_1', solid=.4))      # one small tree on the island
_t = np.array([t['at'] for t in TREES])
_ts = np.array([1.9 * t['size'] / OAK[2] if t['kind'] in ('Oak', 'Walnut') else t['size'] for t in TREES])
_trunk = cKDTree(_t)
FAR = np.sign(road.at(np.array([[0., 30.]]))[1][0])         # which sign of `beside` is the other side of the road
_mid = road.at(np.array([[1., 11.5]]))[0][0]       # the road right before the camp


def near_trunk(q):
    """distance to the nearest trunks in trunk widths: 0 in the middle, about 1 at the bark"""
    d, i = _trunk.query(np.atleast_2d(q), k=3)
    return (d / (_ts[i] * .62)).min(1)


# ------------------------------------------------------------ the ground
def ruts(s, d, half, deep, seed):
    """wheel tracks that wander: a main pair, and older ones beside it"""
    w = (N2.fbm(np.stack([s * .5 + 7, np.full_like(s, seed), np.zeros_like(s)], -1), .5, 2) - .5) * .5
    w2 = (N3.fbm(np.stack([s * .5 + 3, np.full_like(s, seed + 5), np.zeros_like(s)], -1), .5, 2) - .5) * .8
    out = 0.
    for x, k, wide in ((-WHEEL + w, 1., .17), (WHEEL + w, 1., .17), (-WHEEL + .42 + w2, .55, .13), (WHEEL - .38 + w2, .6, .13)):
        r = np.abs(d - x)
        out = out - deep * k * np.exp(-(r / wide) ** 2) + deep * .28 * k * np.exp(-((r - wide * 1.9) / (wide * .7)) ** 2)      # the mud it pushed up
    return out


SUNK = .055                                     # so deep the paving stones' joints are


def paved(q):
    """1 where the road has its stones, 0 beside it"""
    return step(HALF + .22, HALF - .02, np.abs(road.at(np.atleast_2d(q))[1]))


def depth(p):
    """how deep the pond is, `p` metres from its rim (minus inside): one wades in slowly, then it falls away"""
    p = np.maximum(-np.asarray(p, float), 0)
    return .35 * np.minimum(p / WADE, 1) + .85 * step(WADE, WADE + 3.5, p)


def height(q, feet=True, bed=False):
    """(n, 2) places -> (n,) metres. The clearing is flat at 0, where the cart, the fire and the logs stand.
    feet: the tops of the paving stones and the skin of the water, for all that falls; without: the earth under them.
    bed: the tops of the stones, but the bottom of the water, for all that wades"""
    q = np.atleast_2d(np.asarray(q, float))
    out = outside(q)
    s, d = road.at(q)
    ts, td = track.at(q)
    lim, rock = bounds(q), bounds.look(bounds.extra, q)
    p = pond(q)
    wild = step(0., 2.4, out)
    n = N1.fbm(lift(q, 3.), .30, 3) - .5
    h = wild * (.10 + .055 * np.clip(out, 0, 14) + 1.5 * n * step(0., 5., out))
    x, z = next(g['at'] for g in L['gather'] if g['kind'] == 'dip')
    h = h - .75 * np.exp(-(np.hypot(q[:, 0] - x, q[:, 1] - z) / 5.) ** 2)
    far = d * FAR
    along = N3(np.stack([s * .22 + 2, np.zeros_like(s), np.zeros_like(s)], -1), 1.)
    h = h + 1.0 * step(9., 27., s - _mid) * step(9., 3., np.abs(d)) + .3 * step(-10., -26., s - _mid) * step(9., 3., np.abs(d))
    h = h + (.35 + .95 * along) * step(1.7, 4.2, far) * step(11., 6., far) + .3 * step(1.7, 3.4, -far) * step(9., 5., -far) * wild
    d1, i = _trunk.query(q)
    h = h + .17 * _ts[i] * np.exp(-(d1 / (1.05 * _ts[i])) ** 2) * step(-.4, .8, out)
    # the rock wall and the road's bank: steep first, then a rough top
    rough = N2.fbm(lift(q, 8.), .55, 3) - .5
    h = h + rock * (.78 * step(.15, 1.5 + .9 * rough, lim) + .22 * step(1.2, 5., lim)) + 1.6 * rough * step(.3, 2., lim) * step(0., 1.5, rock)
    flat = 1 - step(TRACK_HALF + .35, TRACK_HALF + 1.6, np.abs(td))                # where the cart was pulled in
    h = h * (1 - flat) + flat * (ruts(ts, td, TRACK_HALF, .055, 9.) * step(2.2, 4.4, np.hypot(q[:, 0], q[:, 1])))
    r = 1 - step(HALF + .05, HALF + .95, np.abs(d))
    climb = 1.15 * step(9., 27., s - _mid) + .35 * step(-10., -26., s - _mid)      # it climbs into the mist, so one sees it go
    # the road leans a little toward the camp and is higher in its middle, so one sees its stones from behind the counter
    bed_ = climb - .02 + .055 * (1 - np.clip(np.abs(d) / HALF, 0, 1) ** 2) + .050 * far + ruts(s, d, HALF, .042, 1.) + .04 * n
    h = h * (1 - r) + bed_ * r
    calm = 1 - step(1.9, 2.6, np.minimum(np.hypot(q[:, 0] - FIRE[0], q[:, 1] - FIRE[2]), np.hypot(q[:, 0] - CAMP_FIRE[0], q[:, 1] - CAMP_FIRE[2])))
    small = (N2.fbm(lift(q, 5.), 1.1, 2) - .5) * .045 * (1 - calm) * step(1.9, 3., np.hypot(q[:, 0] / 1.5, q[:, 1]))
    h = h + small * (1 - r)
    h = h * (1 - step(1.7, .9, station(q)) * (1 - r))                                # level where a table, a stove or a horse stands
    if not feet and not bed:
        h = h - SUNK * paved(q)
    # the pond: its shore comes down gently, most of all where one fishes
    bank = step(4.5, 2., beside(L['bank'][0], L['bank'][-1], q))
    slope = .30 - .175 * bank
    shore = np.maximum(p, 0)
    h = np.minimum(h, POND_LEVEL + .05 + slope * shore + 6. * step(5., 14., p) + .10 * rough * step(.2, 1.5, p))
    h = np.maximum(h, POND_LEVEL + .04 + .02 * np.minimum(shore, 4)) * (p > 0) + (POND_LEVEL - depth(p)) * (p <= 0)
    x, z, w = L['islet']
    isle = POND_LEVEL + .55 * (1 - (np.hypot(q[:, 0] - x, q[:, 1] - z) / w) ** 2) + .12 * rough
    h = np.where(p < -3, np.maximum(h, isle), h)
    if feet and not bed:
        h = np.where((p <= 0) & (h < POND_LEVEL - .03), POND_LEVEL - .03, h)
    # the stream and its pool
    b, ws, pool = brim(q)
    y = level(ws)
    cut = np.clip(h, y + .13 * step(0, .5, b) - 3. * step(.7, 2.6, b), y + .035 + np.maximum(b, 0) * (.55 + .25 * n) + 2. * step(2.5, 6., b) + 9. * step(4., 9., b))
    deep = np.where(pool, .50 * step(.02, -.24, b), .17 * step(.02, -.30, b))
    wet = y - (.03 if feet and not bed else deep)
    return np.where(p < .02, h, np.where(b > 0, cut, wet))


# ------------------------------------------------------------ what the fire sees
def seen(p, but_trunks=False, off=(0, 0, 0)):
    """(n, 3) -> 0 to 1: how much of the light of the two fires gets to this spot. Each counts as much as it gives there, the same sum as from_fire() in
    look/evening.gdshaderinc: beside the travelers' fire only what stands before that one throws a shade. `off`: the flames stand a little aside"""
    p = np.atleast_2d(np.asarray(p, float))
    much, all_ = np.zeros(len(p)), np.zeros(len(p)) + 1e-6
    for flame in (FLAME, CAMP_FIRE + [0, .55, 0]):
        d2 = ((p - flame) ** 2).sum(1)
        w = np.clip(1 - d2 / 260, 0, 1) ** 2 / (1.15 + d2 * .048)
        near = w > 0
        if near.any():
            much[near] += w[near] * _seen_from(p[near], but_trunks, flame + np.asarray(off))
        all_ += w
    return much / all_


def _seen_from(p, but_trunks, flame):
    """0 where something stands between these flames and this spot"""
    p = np.atleast_2d(np.asarray(p, float))
    a, d = np.asarray(flame), p - flame
    out = np.ones(len(p))

    def block(lo, hi):
        with np.errstate(divide='ignore', invalid='ignore'):
            t0, t1 = (np.array(lo) - a) / d, (np.array(hi) - a) / d
        k0, k1 = np.nanmax(np.minimum(t0, t1), 1), np.nanmin(np.maximum(t0, t1), 1)
        out[(k0 < k1) & (k1 > 0) & (k0 < .985)] = 0
    block((-1.72, .93, -.37), (1.72, 1.0, .37))                                   # the cart's counter and its box, as in tools/cart/config.py
    block((-1.5, .34, -.22), (1.5, .93, .22))
    for x, z, r in WHEELS:
        with np.errstate(divide='ignore', invalid='ignore'):
            k = (z - a[2]) / d[:, 2]
        hit = a + d * k[:, None]
        q = np.hypot(hit[:, 0] - x, hit[:, 1] - r)
        spoke = np.abs(((np.arctan2(hit[:, 1] - r, hit[:, 0] - x) * 10 / (2 * np.pi)) % 1) - .5) * 2 * np.pi / 10 * q      # distance to the next of ten spokes
        out[(k > 0) & (k < .985) & (q < r) & ((q > r * .84) | (q < r * .2) | (spoke < .035))] = 0
    flat = d[:, [0, 2]]
    ln = (flat ** 2).sum(1) + 1e-9
    for t in TREES[:40] if not but_trunks else []:
        q = np.array(t['at']) - a[[0, 2]]
        r = t['solid'] * .92
        k = np.clip(flat @ q / ln, 0, 1)
        miss = np.hypot(*(q - flat * k[:, None]).T)
        own = np.hypot(p[:, 0] - t['at'][0], p[:, 2] - t['at'][1]) < r * 1.25
        out[(miss < r) & (k < .97) & ~own] = 0
    for i in range(len(L['logs'])):                                               # a log throws a long shadow outwards
        e0, e1, r = log_ends(i)
        u = np.linspace(0, 1, 15)[:, None]
        for c in e0 + (e1 - e0) * u:
            w = c - a
            k = np.clip(d @ w / ((d ** 2).sum(1) + 1e-9), 0, 1)
            miss = np.linalg.norm(w - d * k[:, None], axis=1)
            on = np.linalg.norm(p - c, axis=1) < r * 1.12
            out[(miss < r * .93) & (k < .98) & ~on] = 0
    return out

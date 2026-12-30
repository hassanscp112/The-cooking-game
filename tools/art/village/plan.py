"""Reads layout.json and answers questions about the village: how high is the ground here, how far is the street, may feet go there."""
import json
import os
import sys

import numpy as np
from scipy.interpolate import RBFInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'place'))
import layout as camp  # noqa: E402
from kit import Noise, curve, step, unit  # noqa: E402

_inside = camp.inside


def _few(poly, q):
    """the camp's question whether a place lies in an outline, for a handful of places at once"""
    q = np.atleast_2d(q)
    if len(q) > 600:
        return _inside(poly, q)
    a, b = np.asarray(poly)[:, None], np.roll(poly, -1, 0)[:, None]
    c = (a[..., 1] > q[:, 1]) != (b[..., 1] > q[:, 1])
    with np.errstate(divide='ignore', invalid='ignore'):
        return (c & (q[:, 0] < (b[..., 0] - a[..., 0]) * (q[:, 1] - a[..., 1]) / (b[..., 1] - a[..., 1]) + a[..., 0])).sum(0) % 2 == 1


camp.inside = _few
L = json.load(open(os.path.join(HERE, 'layout.json')))
for _h in L['houses']:                                         # where it stands is the village's, how big it is its own
    _h.update(json.load(open(os.path.join(HERE, 'house_%s.json' % _h['name']))))
    _h.setdefault('stands', .16)                               # so much higher than the ground round it lies its floor
    _h['open'] = _h.get('open', _h.get('shop', False))           # one can walk in
N1, N2, N3 = Noise(4), Noise(21), Noise(35)
X0, Z0, X1, Z1 = 8., -34., 212., 144.                          # the ground is made in here; further out it is only hills
CELL = .125                                                    # of the tables in this file
LOW, TOP = np.array([14., -4.]), np.array([189., 110.])          # feet go nowhere outside of this
MAP_CELL, MAP_LO, MAP_SIZE = .25, (12., -6.), (688, 480)         # the net of heights the game reads, and of what grows
Line, lift = camp.Line, camp.lift
road, lane, steps, brook, hill, ravine = (Line(curve(L[k] if k == 'road' else L[k]['line'], .2)) for k in ('road', 'lane', 'steps', 'brook', 'hill', 'ravine'))
HALF, WET = L['road_half'], L['brook']['level']
BOUNDS = camp._ring(L['bounds'])
_camp = json.load(open(os.path.join(HERE, '../../../game/assets/place/camp.json')))
GATE = next(g for g in _camp['gates'] if g['name'] == 'East')
EDGE = np.array(_camp['seam'])                                 # the last points of the camp's ground, x, height, z: this land begins with the same ones, so there is neither a gap nor an overlap
GATE_AT, OUT = np.array(GATE['at'])[[0, 2]], np.array(GATE['out'])[[0, 2]]
SEAM = 6.                                                      # so many metres behind the gate the camp's ground ends and this one begins
OURS = -1.2                                                    # and from here on feet ask the village's tables
HOUSES = {h['name']: h for h in L['houses']}


def ahead(q):
    """metres past the camp's east gate"""
    return (np.atleast_2d(q) - GATE_AT) @ OUT


def into(at, turn, q):
    """places of the world in the frame of something that stands at `at`, turned by so many degrees"""
    t, d = np.radians(turn), np.atleast_2d(q) - np.asarray(at, float)
    return np.stack([d[:, 0] * np.cos(t) - d[:, 1] * np.sin(t), d[:, 0] * np.sin(t) + d[:, 1] * np.cos(t)], 1)


def outof(at, turn, p):
    t, p = np.radians(turn), np.atleast_2d(np.asarray(p, float))
    return np.asarray(at, float) + np.stack([p[:, 0] * np.cos(t) + p[:, 1] * np.sin(t), -p[:, 0] * np.sin(t) + p[:, 1] * np.cos(t)], 1)


def box(q, at, half, turn):
    """metres from a turned rectangle, minus inside"""
    e = np.abs(into(at, turn, q)) - half
    return np.hypot(*np.maximum(e, 0).T) + np.minimum(e.max(1), 0)


def of_house(q, h, more=0.):
    """metres from the outer face of its walls, minus inside"""
    if 'round' in h:
        return np.hypot(*(np.atleast_2d(q) - h['at']).T) - h['round'] - h['wall'] - more
    return box(q, h['at'], np.array(h['inside']) / 2 + h['wall'] + more, h['turn'])


def prof(line, table):
    """how high a way lies, metres along it -> height, from a list of [x, z, height] beside it"""
    t = np.array(table, float)
    s = line.at(t[:, :2])[0]
    i = np.argsort(s)
    return lambda x: np.interp(x, s[i], t[i, 2])


road_high, lane_high, steps_high, hill_high = prof(road, L['road_high']), prof(lane, L['lane']['high']), prof(steps, L['steps']['high']), prof(hill, L['hill']['high'])
BR = L['bridge']
_a, _b = np.array(BR['from']), np.array(BR['to'])
BR_LONG, BR_DIR = np.linalg.norm(_b - _a), unit(_b - _a)
BR_SIDE = np.array([-BR_DIR[1], BR_DIR[0]])
_ends = [float(road_high(road.at([e])[0][0])) for e in (_a, _b)]


def on_bridge(q):
    """along it and beside its middle"""
    d = np.atleast_2d(q) - _a
    return d @ BR_DIR, d @ BR_SIDE


def _ford():
    """flat stones where the hill path crosses the brook: [x, z, half as wide]"""
    s = np.linspace(0, hill.s[-1], 900)
    m = np.argmin(np.abs(brook.at(hill.point(s))[1]))
    return [[*hill.point(s[m] + k * .82, .10 * (-1) ** i), .40] for i, k in enumerate((-1.5, -.5, .5, 1.5))]


FORD, FORD_HIGH = _ford(), WET + .16


def on_ford(q):
    q = np.atleast_2d(q)
    return np.min([np.hypot(q[:, 0] - x, q[:, 1] - z) - r for x, z, r in FORD], 0)


def deck(u):
    """how high its planks lie: a gentle hump"""
    t = np.clip(u / BR_LONG, 0, 1)
    return _ends[0] + (_ends[1] - _ends[0]) * t + .42 * np.sin(np.pi * t)


# ------------------------------------------------------------ the ground: a soft skin through everything whose height is given, then each thing levels its own place
def _known():
    p, y = [], []
    def add(q, h):
        q = np.atleast_2d(q)
        p.append(q), y.append(np.broadcast_to(np.asarray(h, float), (len(q),)).copy())
    for line, h, half in ((road, road_high, 2.2), (lane, lane_high, 1.3), (steps, steps_high, 1.1), (hill, hill_high, 1.2)):
        s = np.arange(0, line.s[-1], 2.)
        for b in (-half, half):
            add(line.point(s, np.full(len(s), b)), h(s))
    for f in L['places']:
        add(outof(f['at'], f['turn'], [[x * f['half'][0], z * f['half'][1]] for x in (-1, 0, 1) for z in (-1, 0, 1)]), f['high'])
    for h in L['houses']:
        o = np.array(h['inside']) / 2 + h['wall'] + 1.4
        add(outof(h['at'], h['turn'], [[x * o[0], z * o[1]] for x in (-1, 0, 1) for z in (-1, 0, 1)]), h['high'] - h['stands'])
    s = np.arange(0, brook.s[-1], 2.5)
    for b in (-2.4, 2.4):
        add(brook.point(s, np.full(len(s), b)), WET + .75 + .5 * step(60, 110, s))
    add([[93.1, 78.4], [108.1, 80.8], [123.1, 84.5], [143.1, 90.6], [158.1, 97.9]], [1.5, 2.0, 2.6, 4.2, 4.9])      # the fields slope down to the brook
    p, y = np.concatenate(p), np.concatenate(y)
    keep = []
    t = cKDTree(p)
    for i in range(len(p)):                                       # of two that lie on each other the later one counts
        if all(j <= i for j in t.query_ball_point(p[i], .6)):
            keep.append(i)
    p, y = p[keep], y[keep]
    r = BOUNDS[::12]
    far = r[cKDTree(p).query(r[:, :2])[0] > 1.5]
    rim = RBFInterpolator(p, y, neighbors=30, smoothing=.2, kernel='linear')(far[:, :2])
    return np.concatenate([p, far[:, :2]]), np.concatenate([y, rim])


def _grid(cell):
    n = int(round((X1 - X0) / cell)) + 1, int(round((Z1 - Z0) / cell)) + 1
    x, z = np.meshgrid(X0 + cell * np.arange(n[0]), Z0 + cell * np.arange(n[1]))
    return np.stack([x.ravel(), z.ravel()], 1), (n[1], n[0])


def _look(table, q, cell):
    q = np.atleast_2d(np.asarray(q, float))
    return map_coordinates(table, [(q[:, 1] - Z0) / cell, (q[:, 0] - X0) / cell], order=1, mode='nearest')


def land(q):
    """the hills all around, which nobody comes to yet: high and wooded in the north, low in the south, open and rolling behind the ravine"""
    q = np.atleast_2d(q)
    d = np.maximum(bounds(q), 0)
    a = np.degrees(np.arctan2(q[:, 1] - 56., q[:, 0] - 103.))        # 0: east, 90: south, -90: north
    n = np.interp(a, [-180, -140, -95, -50, -22, 12, 45, 100, 150, 180], [5, 9, 12, 8, 1.5, 1.5, 3, 3, 3.5, 5])
    big = N3.fbm(lift(q, 7.), .016, 3) - .5
    mid = N2.fbm(lift(q, 9.), .05, 2) - .5
    big = big * np.interp(a, [-180, -60, -25, 12, 50, 180], [1, 1, .35, .35, .8, 1])      # towards the capital the land lies open
    return 3.2 + n * step(0, 95, d) + 13. * big * step(10, 70, d) + 2.2 * mid * step(8, 40, d) + .02 * d


C1 = .75
_q, _n = _grid(C1)
_soft = gaussian_filter(RBFInterpolator(*_known(), neighbors=60, smoothing=.4, kernel='linear')(_q).reshape(_n), 1.2)
_d = cKDTree(BOUNDS[:, :2]).query(_q)
_lim = np.where(camp.inside(BOUNDS[:, :2], _q), -_d[0], _d[0]).reshape(_n)
_rise = gaussian_filter(BOUNDS[_d[1], 2].reshape(_n), 2.)
_rim = cKDTree(BOUNDS[:, :2])


def bounds(q):
    """metres out of the land where one may walk"""
    q = np.atleast_2d(np.asarray(q, float))
    d = _look(_lim, q, C1)
    far = (q[:, 0] < X0) | (q[:, 0] > X1) | (q[:, 1] < Z0) | (q[:, 1] > Z1)
    if far.any():
        d[far] = _rim.query(q[far])[0]
    return d


_px, _pz, _pool, _p0, _p1 = L['brook']['pool']                  # under the roofed bridge it is wider: where, half as wide as there, so long, and from there so many metres back to its own width
_ps = float(brook.at([[_px, _pz]])[0][0])


def brook_half(s):
    return L['brook']['half'] + (_pool - L['brook']['half']) * (1 - step(_p0, _p1, np.abs(np.asarray(s, float) - _ps)))


def water(q):
    """metres from the brook's water, minus in it"""
    s, d = brook.at(q)
    return np.abs(d) - brook_half(s) * (1 + .22 * np.sin(s * .55 + 1.)) + .5 * (N2.fbm(lift(np.atleast_2d(q), 21.), .7, 2) - .5)


def bare(q):
    """the ground before anything was built on it"""
    q = np.atleast_2d(np.asarray(q, float))
    h = _look(_soft, q, C1)
    rough = N1.fbm(lift(q, 3.), .30, 3) - .5
    fine = N2.fbm(lift(q, 5.), 1.1, 2) - .5
    lim, rock = bounds(q), _look(_rise, q, C1)
    h = h + .35 * rough + .06 * fine
    h = h + rock * (.70 * step(.1, 2.2 + 1.2 * rough, lim) + .30 * step(1.6, 7., lim)) + 1.8 * rough * step(.4, 3., lim) * np.minimum(rock, 1.)
    k = step(4., 34., lim)
    if (k > 0).any():
        h = h * (1 - k) + (land(q) + .35 * rough) * k
    d = np.abs(ravine.at(q)[1]) - L['ravine']['half'] - 1.6 * (N1.fbm(lift(q, 13.), .16, 3) - .5)      # the ravine: a flat floor between two walls
    return np.minimum(h, L['ravine']['floor'] + .8 * rough + 3.4 * np.maximum(d, 0) + 1.2 * step(1., 3., d))


def height(q, feet=True):
    """(n, 2) -> (n,). feet: on the bridge's planks and on the brook's skin; without: the earth under them"""
    q = np.atleast_2d(np.asarray(q, float))
    h = bare(q)
    def level(d, to, soft):                                       # 1 within, going over into the ground around in `soft` metres
        nonlocal h
        w = 1 - step(0., soft, d)
        h = h * (1 - w) + to * w
    s, d = lane.at(q)
    level(np.abs(d) - L['lane']['wide'] / 2 - .1, lane_high(s), 1.1)
    s, d = steps.at(q)
    level(np.abs(d) - L['steps']['wide'] / 2, steps_high(s), .7)
    s, d = hill.at(q)
    level(np.abs(d) - L['hill']['wide'] / 2, hill_high(s), 1.2)
    for f in L['places']:
        level(box(q, f['at'], np.array(f['half']) - .6, f['turn']), f['high'], 1.8)
    s, d = road.at(q)
    crown = .05 * (1 - np.clip(np.abs(d) / HALF, 0, 1) ** 2)
    past = np.where(s > road.s[-1] - .05, np.hypot(*(q - road.point(road.s[-1])).T), 0)
    level(np.abs(d) - HALF - .15 + past + 9 * (q[:, 0] > L['way_on']['at'][0] + 1.2), road_high(s) + crown, 1.0)
    for g in L['houses']:
        level(of_house(q, g, 1.2), g['high'] - g['stands'], 2.6)        # a terrace round it, and a long soft bank down or up from there
    o = L['oven']
    level(np.hypot(*(q - o['at']).T) - o['r'] - 1.2, o['high'], 1.)
    # the brook has cut itself in
    w = water(q)
    deep = .42 * step(.05, -.7, w)
    h = np.where(w < 0, WET - deep, np.minimum(h, WET + .10 + np.maximum(w, 0) * .62 + 6. * step(1.6, 4.5, w)))
    o = L['dip']                                                  # a flat stone at the brook, a bucket's reach over the water
    level(box(q, o['at'], [.50, .42], o['turn']), o['high'], .7)
    # near the camp's gate it is the camp's own ground
    a = ahead(q)
    k = 1 - step(SEAM + 1., SEAM + 7., a)
    m = k > 0
    if m.any():
        h[m] = h[m] * (1 - k[m]) + camp.height(q[m], feet=False) * k[m]
    if feet:
        h = np.where((w < 0) & (h < WET - .03), WET - .03, h)
        u, b = on_bridge(q)
        import bridge_ravine
        import bridge_roofed
        for on in (bridge_roofed.floor(u, b), bridge_ravine.floor(*bridge_ravine.own(q))):
            h = np.where(np.isnan(on), h, on)
        h = np.where(on_ford(q) < 0, FORD_HIGH, h)
        for g in L['houses']:
            if g['open']:
                h = np.where(of_house(q, g) < .02, g['high'], h)
            h = _steps(q, g, h)
    return h


def _steps(q, g, h):
    """steps, ramps and things to climb that a house gives in its own file, all in its own frame and in metres over its floor.
    steps: [x0, z0, x1, z1, height] or, for a ramp, [x0, z0, x1, z1, height at z0, height at z1]. patch: {x, z, cell, wide, long, high: [row after row]}"""
    if not g.get('steps') and not g.get('patch'):
        return h
    p = into(g['at'], g['turn'], q)
    for x0, z0, x1, z1, y0, *y1 in g.get('steps', ()):
        on = (p[:, 0] >= min(x0, x1)) & (p[:, 0] <= max(x0, x1)) & (p[:, 1] >= min(z0, z1)) & (p[:, 1] <= max(z0, z1))
        h = np.where(on, np.maximum(h, g['high'] + (y0 + ((y1[0] if y1 else y0) - y0) * np.clip((p[:, 1] - z0) / (z1 - z0), 0, 1))), h)
    t = g.get('patch')
    if t:
        a = np.array(t['high'], float).reshape(t['long'], t['wide'])
        u, v = (p[:, 0] - t['x']) / t['cell'], (p[:, 1] - t['z']) / t['cell']
        on = (u >= 0) & (u <= t['wide'] - 1) & (v >= 0) & (v <= t['long'] - 1)
        h = np.where(on, np.maximum(h, g['high'] + map_coordinates(a, [v, u], order=1, mode='nearest')), h)
    return h


def wading(q):
    """how much deeper than `height` feet go: to the brook's bottom"""
    q = np.atleast_2d(q)
    u, b = on_bridge(q)
    import bridge_roofed
    on = ~np.isnan(bridge_roofed.floor(u, b))
    return np.where((water(q) < 0) & ~on & (on_ford(q) > 0), height(q) - height(q, feet=False), 0.)


SHOULDER = .27                                                 # so near feet come to a wall


def _faces(p, half, side):
    """places in a house's frame as one of its walls sees them: along it, out through it, and how far out its inner face is"""
    return {'front': (p[:, 0], p[:, 1], half[1]), 'back': (p[:, 0], -p[:, 1], half[1]), 'right': (p[:, 1], p[:, 0], half[0]), 'left': (p[:, 1], -p[:, 0], half[0])}[side]


def solid(q):
    """metres from the nearest wall or thing one cannot get over, minus in it"""
    q = np.atleast_2d(q)
    out = np.full(len(q), 9.)
    for g in L['houses']:
        if g.get('posts'):                                       # no walls, only what its pile says
            continue
        d = of_house(q, g)
        if g['open']:                                            # only its walls, and in them the doors are open
            p, half = into(g['at'], g['turn'], q), np.array(g['inside']) / 2
            e = np.abs(p) - half
            room = np.hypot(*np.maximum(e, 0).T) + np.minimum(e.max(1), 0)
            wall = np.maximum(d, -room)
            for o in g['openings']:
                if o['low'] == 0:
                    a, b, h_ = _faces(p, half, o['side'])
                    gap = np.maximum(np.abs(a - (o['from'] + o['to']) / 2) - (o['to'] - o['from']) / 2, np.abs(b - h_ - g['wall'] / 2) - g['wall'] / 2 - .9)
                    wall = np.maximum(wall, -gap)
            for o in g['openings']:                              # the board of a hatch stands out at the height of the hip
                if o['kind'] == 'hatch':
                    a, b, h_ = _faces(p, half, o['side'])
                    wall = np.minimum(wall, np.maximum(np.abs(a - (o['from'] + o['to']) / 2) - (o['to'] - o['from']) / 2, np.abs(b - h_ - g['wall'] - .24) - .24))
            d = wall
            if 'tree' in g:
                d = np.minimum(d, np.hypot(p[:, 0] - g['tree'][0], p[:, 1] - g['tree'][1]) - g['tree'][2])
        out = np.minimum(out, d)
    o = L['oven']
    out = np.minimum(out, np.hypot(*(q - o['at']).T) - o['r'] - .1)
    u, b = on_bridge(q)
    import bridge_ravine
    import bridge_roofed
    out = np.minimum(np.minimum(out, bridge_roofed.solid(u, b)), bridge_ravine.solid(*bridge_ravine.own(q)))
    return out


def walk(cell=.25, low=None):
    """how far feet are from where they must not go, in the same form as the camp's. low: places where a roof hangs too low for a head"""
    lo, hi = LOW, TOP
    fine = cell / 2
    n = ((hi - lo) / fine).astype(int) + 1
    x, z = np.meshgrid(lo[0] + fine * np.arange(n[0]), lo[1] + fine * np.arange(n[1]))
    q = np.stack([x.ravel(), z.ravel()], 1)
    a = ahead(q)
    side = np.abs((q - GATE_AT) @ np.array([-OUT[1], OUT[0]]))
    posts = (np.abs(a) < .25 + SHOULDER) & (side > GATE['wide'] / 2 - SHOULDER)
    import bridge_ravine
    ok = ((bridge_ravine.free(*bridge_ravine.own(q)) < -.12) | ((camp.bounds(q) < -.12) & (a < 0)) | (a >= 0) & (camp.inside(BOUNDS[:, :2], q)) & (bounds(q) < -.12) | (a >= 0) & (a < 3.5) & (side < GATE['wide'] / 2 - .1)) & ~posts & (solid(q) > SHOULDER)
    if low is not None:
        ok &= cKDTree(low).query(q)[0] > .27
    ok = ok.reshape(n[1], n[0])
    far = distance_transform_edt(ok) - distance_transform_edt(~ok)
    far = (far - .5 * np.sign(far)) * fine
    return gaussian_filter(far, .7)[::2, ::2], lo, cell


# ------------------------------------------------------------ trees: the camp's own shapes
def _trees():
    """[shape, x, y, z, turn, size, 0] as in camp.json. A thick wood in the west, where the camp lies; from there on groves on the slopes, single trees at the
    houses, and open meadows between them, so that one sees far"""
    g = np.random.default_rng(31)
    out = [tuple(t) for t in L['trees']]
    n = 30000
    q = np.stack([-10 + 340 * g.random(n), -120 + 360 * g.random(n)], 1)
    size = .8 + .7 * g.random(n) ** 1.4
    lim, r, w = bounds(q), np.minimum(np.abs(road.at(q)[1]), np.abs(hill.at(q)[1]) + 1.2), water(q)
    hs = np.min([of_house(q, h) for h in L['houses']], 0)
    wood = 1 - step(40., 56., q[:, 0] + 5. * np.sin(q[:, 1] * .21))      # 1: the wood
    grove = N3.fbm(lift(q, 61.), .035, 3) + .10 * step(10, 50, lim) * (q[:, 1] < 60) - .10 * (q[:, 0] > 183)
    a = ahead(q)
    ok = (r > 3.2) & (w > 1.) & (a > 3.) & (hs > 5.) & (np.abs(ravine.at(q)[1]) > 11.) & np.where(wood > .5, (lim > -.4) & (lim < 60), (lim > 1.) & (grove > .56))
    look = np.degrees(np.arctan2(q[:, 1] - 7.6, q[:, 0] - 95.1))
    ok &= ~((look > -26) & (look < 14) & (q[:, 0] > 105))                # from the bench on the hill one sees the road and the capital
    ok &= (a > 3.) & ((camp.bounds(q) > 1.5) | (a > 0)) & (np.hypot(q[:, 0] - 103, q[:, 1] - 56) < 192)
    grid = {}
    def near(p, d):
        i, j, k = int(p[0] // 8), int(p[1] // 8), int(d // 8) + 1
        return (o for x in range(i - k, i + k + 1) for y in range(j - k, j + k + 1) for o in grid.get((x, y), ()))
    def add(p):
        grid.setdefault((int(p[0] // 8), int(p[1] // 8)), []).append(p)
    for p in out:
        add(p)
    for i in np.flatnonzero(ok):
        gap = (2.6 + .06 * max(lim[i], 0) if wood[i] > .5 else 3.6 + .05 * max(lim[i], 0)) * 1.15
        if all(np.hypot(q[i, 0] - o[0], q[i, 1] - o[1]) > gap * (.5 + .25 * (size[i] + o[2])) for o in near(q[i], gap * 1.3)):
            p = (q[i, 0], q[i, 1], size[i])
            out.append(p), add(p)
    rows = []
    c = np.array([[np.cos(a), np.sin(a)] for a in np.arange(12) * .5236])
    y = height(np.concatenate([c * .85 * s + [x, z] for x, z, s in out]), feet=False).reshape(-1, 12).min(1)
    for (x, z, s), h in zip(out, y):
        rows.append([int(np.floor(x / 12.) * 5 + np.floor(z / 12.) * 7) % 3, x, float(h) + .06, z, float(g.random() * 6.283), s, 0])
    return rows


TREES = _trees()
CROWNS = (6., -44., 200.)                                      # where the picture of the crowns begins, and how wide it is


def crowns():
    """the tree crowns from above, for the sun outside the village's own pictures: above a half the light falls through"""
    from PIL import Image
    n, (x0, z0, wide) = 768, CROWNS
    u = (np.arange(n) + .5) / n * wide
    x, z = np.meshgrid(x0 + u, z0 + u)
    p = np.stack([x.ravel(), z.ravel()], 1)
    cover = np.zeros(len(p))
    t = cKDTree(p)
    for k in TREES:
        i = t.query_ball_point([k[1], k[3]], 4.3 * k[5])
        cover[i] = np.maximum(cover[i], 1 - (np.hypot(*(p[i] - [k[1], k[3]]).T) / (4.3 * k[5])) ** 2.2)
    c = lift(p, 41.)
    f = np.clip(.5 + 3.2 * (.65 * N1.fbm(c, .55, 2) + .35 * N2.fbm(c, 1.7, 2) - .30 - .27 * step(.0, .55, cover)), 0, 1)
    f = np.where(cover > 0, f, 1.).reshape(n, n)                  # over the meadows there is only the sky
    return Image.fromarray((gaussian_filter(f, .9) * 255 + .5).astype(np.uint8), 'L')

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

L = json.load(open(os.path.join(HERE, 'layout.json')))
N1, N2, N3 = Noise(4), Noise(21), Noise(35)
X0, Z0, X1, Z1 = 8., 14., 112., 72.                            # the ground is made in here
CELL = .125                                                    # of the tables in this file
Line, lift = camp.Line, camp.lift
road, lane, steps, brook = Line(curve(L['road'], .2)), Line(curve(L['lane']['line'], .2)), Line(curve(L['steps']['line'], .2)), Line(curve(L['brook']['line'], .2))
HALF, WET = L['road_half'], L['brook']['level']
BOUNDS = camp._ring(L['bounds'])
GATE = next(g for g in json.load(open(os.path.join(HERE, '../../../game/assets/place/camp.json')))['gates'] if g['name'] == 'East')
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


prof = lambda table: (lambda s: np.interp(s, *np.array(table, float).T))
road_high, lane_high, steps_high = prof(L['road_high']), prof(L['lane']['high']), prof(L['steps']['high'])
BR = L['bridge']
_a, _b = np.array(BR['from']), np.array(BR['to'])
BR_LONG, BR_DIR = np.linalg.norm(_b - _a), unit(_b - _a)
BR_SIDE = np.array([-BR_DIR[1], BR_DIR[0]])
_ends = [float(road_high(road.at([e])[0][0])) for e in (_a, _b)]


def on_bridge(q):
    """along it and beside its middle"""
    d = np.atleast_2d(q) - _a
    return d @ BR_DIR, d @ BR_SIDE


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
    for line, h, half in ((road, road_high, 2.2), (lane, lane_high, 1.3), (steps, steps_high, 1.1)):
        s = np.arange(0, line.s[-1], 2.)
        for b in (-half, half):
            add(line.point(s, np.full(len(s), b)), h(s))
    for f in L['places']:
        add(outof(f['at'], f['turn'], [[x * f['half'][0], z * f['half'][1]] for x in (-1, 0, 1) for z in (-1, 0, 1)]), f['high'])
    for h in L['houses']:
        o = np.array(h['inside']) / 2 + h['wall'] + .5
        add(outof(h['at'], h['turn'], [[x * o[0], z * o[1]] for x in (-1, 0, 1) for z in (-1, 0, 1)]), h['high'])
    s = np.arange(0, brook.s[-1], 2.5)
    for b in (-2.4, 2.4):
        add(brook.point(s, np.full(len(s), b)), WET + .75 + .4 * (b > 0) * step(18, 28, s))
    add([[63, 57.4], [70, 58.2], [76, 58.2], [86, 57.4]], [.85, 1.5, 2.3, 4.0])      # the gardens slope down to the brook
    add([L['hay']['at']], L['hay']['high'])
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


_q, _n = _grid(.5)
_soft = gaussian_filter(RBFInterpolator(*_known(), neighbors=60, smoothing=.4, kernel='linear')(_q).reshape(_n), 1.6)
_d = cKDTree(BOUNDS[:, :2]).query(_q)
_lim = np.where(camp.inside(BOUNDS[:, :2], _q), -_d[0], _d[0]).reshape(_n)
_rise = gaussian_filter(BOUNDS[_d[1], 2].reshape(_n), 3.)


def bounds(q):
    """metres out of the land where one may walk"""
    return _look(_lim, q, .5)


def water(q):
    """metres from the brook's water, minus in it"""
    s, d = brook.at(q)
    return np.abs(d) - L['brook']['half'] * (1 + .22 * np.sin(s * .55 + 1.)) + .5 * (N2.fbm(lift(np.atleast_2d(q), 21.), .7, 2) - .5)


def bare(q):
    """the ground before anything was built on it"""
    q = np.atleast_2d(np.asarray(q, float))
    h = _look(_soft, q, .5)
    rough = N1.fbm(lift(q, 3.), .30, 3) - .5
    fine = N2.fbm(lift(q, 5.), 1.1, 2) - .5
    lim, rock = bounds(q), _look(_rise, q, .5)
    h = h + .35 * rough + .06 * fine
    return h + rock * (.70 * step(.1, 2.2 + 1.2 * rough, lim) + .30 * step(1.6, 7., lim)) + 1.8 * rough * step(.4, 3., lim)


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
    for f in L['places']:
        level(box(q, f['at'], np.array(f['half']) - .6, f['turn']), f['high'], 1.5)
    s, d = road.at(q)
    crown = .05 * (1 - np.clip(np.abs(d) / HALF, 0, 1) ** 2)
    level(np.abs(d) - HALF - .15, road_high(s) + crown, 1.0)
    for g in L['houses']:
        level(of_house(q, g, .35), g['high'] - .04, .8)
    o = L['oven']
    level(np.hypot(*(q - o['at']).T) - o['r'] - 1.2, o['high'], 1.)
    level(box(q, L['hay']['at'], np.array(L['hay']['size']) / 2, L['hay']['turn']), L['hay']['high'], 1.2)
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
        on = (u > -.1) & (u < BR_LONG + .1) & (np.abs(b) < BR['wide'] / 2 + .05)
        h = np.where(on, deck(u), h)
        for g in L['houses']:
            if g.get('shop'):
                h = np.where(of_house(q, g) < .02, g['high'], h)
    return h


def wading(q):
    """how much deeper than `height` feet go: to the brook's bottom"""
    q = np.atleast_2d(q)
    u, b = on_bridge(q)
    on = (u > -.1) & (u < BR_LONG + .1) & (np.abs(b) < BR['wide'] / 2 + .05)
    return np.where((water(q) < 0) & ~on, height(q) - height(q, feet=False), 0.)


SHOULDER = .27                                                 # so near feet come to a wall


def solid(q):
    """metres from the nearest wall or thing one cannot get over, minus in it"""
    q = np.atleast_2d(q)
    out = np.full(len(q), 9.)
    for g in L['houses']:
        d = of_house(q, g)
        if g.get('shop'):                                        # only its walls, and in them the doors are open
            p, half = into(g['at'], g['turn'], q), np.array(g['inside']) / 2
            e = np.abs(p) - half
            room = np.hypot(*np.maximum(e, 0).T) + np.minimum(e.max(1), 0)
            wall = np.maximum(d, -room)
            for o in g['openings']:
                if o['low'] == 0:
                    gap = np.maximum(np.abs(p[:, 0] - (o['from'] + o['to']) / 2) - (o['to'] - o['from']) / 2, np.abs(p[:, 1] - half[1] - g['wall'] / 2) - g['wall'] / 2 - .9)
                    wall = np.maximum(wall, -gap)
            for o in g['openings']:                              # the board of a hatch stands out at the height of the hip
                if o['kind'] == 'hatch':
                    wall = np.minimum(wall, np.maximum(np.abs(p[:, 0] - (o['from'] + o['to']) / 2) - (o['to'] - o['from']) / 2, np.abs(p[:, 1] - half[1] - g['wall'] - .24) - .24))
            d = wall
            if 'tree' in g:
                d = np.minimum(d, np.hypot(p[:, 0] - g['tree'][0], p[:, 1] - g['tree'][1]) - g['tree'][2])
        out = np.minimum(out, d)
    o = L['oven']
    out = np.minimum(out, np.hypot(*(q - o['at']).T) - o['r'] - .1)
    out = np.minimum(out, box(q, L['hay']['at'], np.array(L['hay']['size']) / 2 + .1, L['hay']['turn']))
    u, b = on_bridge(q)
    out = np.minimum(out, np.maximum(np.maximum(-u, u - BR_LONG), np.abs(np.abs(b) - BR['wide'] / 2) - .06))
    return out


def walk(cell=.25, low=None):
    """how far feet are from where they must not go, in the same form as the camp's. low: places where a roof hangs too low for a head"""
    lo, hi = np.array([14., 24.]), np.array([106., 66.])
    fine = cell / 2
    n = ((hi - lo) / fine).astype(int) + 1
    x, z = np.meshgrid(lo[0] + fine * np.arange(n[0]), lo[1] + fine * np.arange(n[1]))
    q = np.stack([x.ravel(), z.ravel()], 1)
    a = ahead(q)
    side = np.abs((q - GATE_AT) @ np.array([-OUT[1], OUT[0]]))
    posts = (np.abs(a) < .25 + SHOULDER) & (side > GATE['wide'] / 2 - SHOULDER)
    ok = (((camp.bounds(q) < -.12) & (a < 0)) | (a >= 0) & (camp.inside(BOUNDS[:, :2], q)) & (bounds(q) < -.12) | (a >= 0) & (a < 3.5) & (side < GATE['wide'] / 2 - .1)) & ~posts & (solid(q) > SHOULDER)
    if low is not None:
        ok &= cKDTree(low).query(q)[0] > .27
    w = np.array(L['way_on']['at'])                              # the way to the bigger places is shut
    s0 = float(road.at([w])[0][0])
    s, d = road.at(q)
    ok &= ~((s > s0 - .5) & (np.abs(d) < 8) & (q[:, 0] > w[0] - 3))
    ok = ok.reshape(n[1], n[0])
    far = distance_transform_edt(ok) - distance_transform_edt(~ok)
    far = (far - .5 * np.sign(far)) * fine
    return gaussian_filter(far, .7)[::2, ::2], lo, cell


# ------------------------------------------------------------ trees: the camp's own shapes
def _trees():
    """[shape, x, y, z, turn, size, 0] as in camp.json. Thick on the banks, a few along the road and between the houses"""
    g = np.random.default_rng(31)
    out, own = [], [(33.0, 45.2, 1.15), (36.5, 51.6, 1.0), (29.6, 41.6, 1.2), (41.4, 44.2, .95), (56.6, 34.8, .9), (66.6, 30.2, .95), (73.4, 27.4, .9), (90.6, 31.2, 1.0), (89.4, 57.0, .9), (76.2, 58.8, .8), (50.4, 60.0, 1.0), (98.6, 50.6, .9)]
    for x, z, s in own:
        out.append((x, z, s))
    q = np.stack([X0 + 2 + (X1 - X0 - 4) * g.random(9000), Z0 + 2 + (Z1 - Z0 - 4) * g.random(9000)], 1)
    size = .8 + .7 * g.random(9000) ** 1.4
    lim, r, w = bounds(q), np.abs(road.at(q)[1]), water(q)
    hs = np.min([of_house(q, h) for h in L['houses']], 0)
    ok = (lim > .7) & (lim < 17) & (r > 3.2) & (w > 1.) & (ahead(q) > 3.) & (hs > 2.2)
    for i in np.flatnonzero(ok):
        gap = 2.5 + .11 * lim[i]
        if all(np.hypot(q[i, 0] - o[0], q[i, 1] - o[1]) > gap * (.5 + .25 * (size[i] + o[2])) for o in out):
            out.append((q[i, 0], q[i, 1], size[i]))
    rows = []
    for x, z, s in out:
        ring = np.array([[np.cos(a), np.sin(a)] for a in np.arange(12) * .5236]) * .85 * s + [x, z]
        rows.append([int(np.floor(x / 12.) * 5 + np.floor(z / 12.) * 7) % 3, x, float(height(ring, feet=False).min()) + .06, z, float(g.random() * 6.283), s, 0])
    return rows


TREES = _trees()


def crowns():
    """the tree crowns from above, for the sun outside the village's own pictures: above a half the light falls through"""
    from PIL import Image
    n, x0, z0, wide = 512, 8., 0., 104.
    u = (np.arange(n) + .5) / n * wide
    x, z = np.meshgrid(x0 + u, z0 + u)
    p = np.stack([x.ravel(), z.ravel()], 1)
    cover = np.zeros(len(p))
    t = cKDTree(p)
    for k in TREES:
        i = t.query_ball_point([k[1], k[3]], 4.3 * k[5])
        cover[i] = np.maximum(cover[i], 1 - (np.hypot(*(p[i] - [k[1], k[3]]).T) / (4.3 * k[5])) ** 2.2)
    c = lift(p, 41.)
    f = np.clip(.5 + 3.2 * (.65 * N1.fbm(c, .55, 2) + .35 * N2.fbm(c, 1.7, 2) - .30 - .27 * step(.0, .55, cover)), 0, 1).reshape(n, n)
    return Image.fromarray((gaussian_filter(f, .9) * 255 + .5).astype(np.uint8), 'L')

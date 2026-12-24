"""Reads layout.json and answers questions about the place: how high is the ground here, how far is the road, does the fire see this spot."""
import json
import os

import numpy as np
from scipy.spatial import cKDTree

from kit import Noise, curve, step, unit

HERE = os.path.dirname(os.path.abspath(__file__))
L = json.load(open(os.path.join(HERE, 'layout.json')))
N1, N2, N3 = Noise(2), Noise(17), Noise(33)
FIRE = np.array([L['fire'][0], 0., L['fire'][1]])
FLAME = FIRE + [0, .55, 0]
RING = L['fire_ring']
ROAD = curve(L['road'], .2)
TRACK = curve(L['cart_track'], .2)
HALF, TRACK_HALF = L['road_half'], L['track_half']
WHEEL = 1.02                                    # half the distance between the cart's wheels
CLEARING = curve(L['clearing'] + L['clearing'][:1], .25)[:-1]
OAK = L['great_oak']
WHEELS = [(-1.03, .59, .31), (.93, .59, .43), (-1.03, -.59, .31), (.93, -.59, .43)]      # x, z, radius of the cart's wheels
SPAN = 46.                                      # the ground ends here, long after the fog has closed


class Line:
    """distance to a bent line: how far along (m) and how far beside it (left is minus, right is plus)"""
    def __init__(self, p):
        self.p, self.t = p, cKDTree(p)
        self.s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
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


road, track = Line(ROAD), Line(TRACK)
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


TREES = forest()
_t = np.array([t['at'] for t in TREES])
_ts = np.array([1.9 if t['kind'] == 'Oak' else t['size'] for t in TREES])
_trunk = cKDTree(_t)
FAR = np.sign(road.at(np.array([[0., 30.]]))[1][0])         # which sign of `beside` is the other side of the road
_mid = road.at(np.array([[1., 11.5]]))[0][0]       # the road right before the camp


def near_trunk(q):
    """distance to the nearest trunks in trunk widths: 0 in the middle, about 1 at the bark"""
    d, i = _trunk.query(np.atleast_2d(q), k=3)
    return (d / (_ts[i] * .62)).min(1)


# ------------------------------------------------------------ the ground
def lift(p, k):
    return np.stack([p[..., 0] + 40, np.full(p.shape[:-1], k), p[..., 1] + 40], -1)


def ruts(s, d, half, deep, seed):
    """wheel tracks that wander: a main pair, and older ones beside it"""
    w = (N2.fbm(np.stack([s * .5 + 7, np.full_like(s, seed), np.zeros_like(s)], -1), .5, 2) - .5) * .5
    w2 = (N3.fbm(np.stack([s * .5 + 3, np.full_like(s, seed + 5), np.zeros_like(s)], -1), .5, 2) - .5) * .8
    out = 0.
    for x, k, wide in ((-WHEEL + w, 1., .17), (WHEEL + w, 1., .17), (-WHEEL + .42 + w2, .55, .13), (WHEEL - .38 + w2, .6, .13)):
        r = np.abs(d - x)
        out = out - deep * k * np.exp(-(r / wide) ** 2) + deep * .28 * k * np.exp(-((r - wide * 1.9) / (wide * .7)) ** 2)      # the mud it pushed up
    return out


def height(q):
    """(n, 2) places -> (n,) metres. The clearing is flat at 0, where the cart, the fire and the logs stand."""
    q = np.atleast_2d(np.asarray(q, float))
    out = outside(q)
    s, d = road.at(q)
    ts, td = track.at(q)
    wild = step(0., 2.4, out)
    n = N1.fbm(lift(q, 3.), .30, 3) - .5
    h = wild * (.10 + .055 * np.clip(out, 0, 14) + 1.5 * n * step(0., 5., out))
    far = d * FAR
    along = N3(np.stack([s * .22 + 2, np.zeros_like(s), np.zeros_like(s)], -1), 1.)
    h = h + 1.0 * step(9., 27., s - _mid) * step(9., 3., np.abs(d)) + .3 * step(-10., -26., s - _mid) * step(9., 3., np.abs(d))
    h = h + (.35 + .95 * along) * step(1.7, 4.2, far) + .3 * step(1.7, 3.4, -far) * wild
    d1, i = _trunk.query(q)
    h = h + .17 * _ts[i] * np.exp(-(d1 / (1.05 * _ts[i])) ** 2) * step(-.4, .8, out)
    flat = 1 - step(TRACK_HALF + .35, TRACK_HALF + 1.6, np.abs(td))                # where the cart was pulled in
    h = h * (1 - flat) + flat * (ruts(ts, td, TRACK_HALF, .055, 9.) * step(2.2, 4.4, np.hypot(q[:, 0], q[:, 1])))
    r = 1 - step(HALF + .05, HALF + .95, np.abs(d))
    climb = 1.15 * step(9., 27., s - _mid) + .35 * step(-10., -26., s - _mid)      # it climbs into the mist, so one sees it go
    bed = climb - .15 + .05 * (1 - np.clip(np.abs(d) / HALF, 0, 1) ** 2) + ruts(s, d, HALF, .11, 1.) + .05 * n
    h = h * (1 - r) + bed * r
    calm = 1 - step(1.9, 2.6, np.hypot(q[:, 0] - FIRE[0], q[:, 1] - FIRE[2]))
    small = (N2.fbm(lift(q, 5.), 1.1, 2) - .5) * .045 * (1 - calm) * step(1.9, 3., np.hypot(q[:, 0] / 1.5, q[:, 1]))
    return h + small * (1 - r)


# ------------------------------------------------------------ what the fire sees
def seen(p, but_trunks=False, flame=FLAME):
    """(n, 3) -> 0 where something stands between the flames and this spot"""
    p = np.atleast_2d(np.asarray(p, float))
    a, d = np.asarray(flame), p - flame
    out = np.ones(len(p))

    def block(lo, hi):
        with np.errstate(divide='ignore', invalid='ignore'):
            t0, t1 = (np.array(lo) - a) / d, (np.array(hi) - a) / d
        k0, k1 = np.nanmax(np.minimum(t0, t1), 1), np.nanmin(np.maximum(t0, t1), 1)
        out[(k0 < k1) & (k1 > 0) & (k0 < .985)] = 0
    block((-1.72, .93, -.74), (1.72, 1.0, .74))                                   # the cart's counter and its box, as in tools/cart/config.py
    block((-1.5, .34, -.47), (1.5, .93, .47))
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

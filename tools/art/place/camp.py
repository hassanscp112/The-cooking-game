"""What people left here: the ring of stones and its fire, the two logs to sit on, firewood, the fallen tree they were sawn from, the stone by the road."""
import numpy as np

import layout as at
from kit import Shape, curve, stone, step, tube, unit

FIRE = at.FIRE
RING = at.RING


def soot(p):
    return step(.70, .40, np.hypot(p[:, 0] - FIRE[0], p[:, 2] - FIRE[2]))


def fire_stones():
    """eleven stones, sunk in, none higher than 26 cm, nothing further out than the ring: the tripod stands round them"""
    s, g = Shape(), np.random.default_rng(3)
    n = 10
    for k in range(n):
        an = 2 * np.pi * k / n + g.normal() * .05
        w = np.array([.38 + .05 * g.random(), .29 + .07 * g.random(), .27 + .03 * g.random()])
        r = RING - w[2] / 2 - .015
        c = FIRE + [np.cos(an) * r, 0, np.sin(an) * r]

        def paint(p, nn):
            face = step(-.25, .5, (FIRE - p)[:, [0, 2]] @ nn[[0, 2]] / .5)
            return np.stack([.45 + .55 * step(-.02, .10, p[:, 1]), np.clip(soot(p) * 1.2, 0, 1) * face, np.full(3, .55 * (nn[1] > .5) * (k % 3 == 0)), np.ones(3)], 1)
        stone(s, c, w, 140 + k, 1., paint, .24, 18, turn=np.pi / 2 - an + g.normal() * .12)
    return s


def fire_wood(bark, ends):
    g = np.random.default_rng(8)
    char = lambda p, t, a: np.stack([np.full(len(p), .95), step(.44, .26, np.hypot(p[:, 0] - FIRE[0], p[:, 2] - FIRE[2])), 0 * t, 1 + 0 * t], 1)
    for k in range(7):                                                 # a star of split logs that are pushed in as they burn down
        an = 2 * np.pi * (k + .75 * g.random()) / 7
        d = np.array([np.cos(an), 0, np.sin(an)])
        n = np.array([-d[2], 0, d[0]])
        r = .042 + .018 * g.random()
        L = .36 + .19 * g.random()
        y = .03 + r
        a, b = FIRE + d * L + n * g.normal() * .04 + [0, y, 0], FIRE + d * (.02 + .10 * g.random()) + n * g.normal() * .06 + [0, y + .04 + .13 * g.random(), 0]
        tube(bark, curve([a, (a + b) / 2 + [0, .012, 0], b], .14), np.linspace(r, r * .66, max(2, int(round(np.linalg.norm(b - a) / .14)) + 1))[:, None], 6, 1., char, .12, 200 + k, turn=g.random(), ends=ends)


def seats(bark, ends):
    """two pieces of a fallen tree. Their upper side is worn flat and bare by everybody who ever sat there"""
    for i, l in enumerate(at.L['logs']):
        a, b, r = at.log_ends(i)
        L = np.linalg.norm(b - a)
        n, m = int(L / .22), 14
        g = np.random.default_rng(60 + i)
        u = np.linspace(0, 1, n)
        path = a + (b - a) * u[:, None] + np.array([0, 1, 0]) * (.012 * np.sin(u * 5 + i))[:, None]
        d = unit(b - a)
        side = np.cross([0, 1, 0], d)
        an = 2 * np.pi * np.arange(m) / m
        up = np.cos(an)                                                # the ring starts on top
        rad = r * (1 + .035 * np.sin(an * 3 + i)[None] + .03 * np.sin(u * 9 + i)[:, None] + .02 * g.normal(size=(n, m)))
        rad = np.minimum(rad, np.where(up > .5, r * .90 / np.maximum(up, .5), 9))

        def paint(p, t, k):
            high = np.cos(k)
            bare = step(.86, .93, high) * step(.04, .12, t) * step(.96, .88, t)
            wet = step(-.02, .22, p[:, 1])
            green = step(.05, -.35, high) * .8 + .9 * step(.56, .66, at.N1.fbm(p + 9, 1.6, 2)) * (high < .75)
            return np.stack([(.35 + .65 * wet) * (1 + .12 * bare), bare * .95, np.clip(green, 0, 1) * (1 - bare), np.ones(len(p))], 1)
        tube(bark, path, rad, m, 1., paint, 0, start=(0, 1, 0), ends=ends)
        for k in range(3 + i):                                         # stumps of cut branches
            t, a1 = .15 + .7 * g.random(), (1 if k % 2 else -1) * (1.2 + .7 * g.random())
            v = side * np.sin(a1) * -1 + np.array([0, np.cos(a1), 0])
            c = a + (b - a) * t + v * r * .8
            q = .045 + .03 * g.random()
            tube(bark, [c, c + v * (.10 + .07 * g.random()) + d * .03], [q, q * .8], 6, 1., lambda p, t, k: np.stack([.8 + 0 * t, 0 * t, .5 + 0 * t, 1 + 0 * t], 1), .1, k, ends=ends)


def firewood(bark, ends):
    """split wood under the end of the cart, where the cook reaches it on the way to the fire"""
    g = np.random.default_rng(14)
    base = np.array([2.06, 0, .12])
    for k, (y, z, r, L) in enumerate([(.075, -.36, .078, .5), (.07, -.19, .072, .46), (.08, -.02, .082, .52), (.07, .155, .07, .47), (.075, .32, .074, .5), (.2, -.275, .07, .45), (.195, -.11, .066, .5), (.205, .065, .072, .44), (.2, .235, .068, .47), (.32, -.18, .062, .46), (.315, -.02, .06, .42), (.32, .14, .06, .45)]):
        a = base + [-L / 2 + g.normal() * .02, y, z]
        b = a + [L, g.normal() * .008, g.normal() * .02]
        tube(bark, [a, b], [r, r * .96], 6, 1., lambda p, t, _: np.stack([.35 + .65 * step(0, .35, p[:, 1]), 0 * t, 0 * t, 1 + 0 * t], 1), .13, 220 + k, turn=g.random(), ends=ends)


def fallen(bark, ends):
    """the tree the two seats were sawn from: it came down beside the road, its sawn end towards the camp, its crown lost in the fog"""
    f = at.L['fallen']
    a, b = np.array(f['from']), np.array(f['to'])
    r = f['thick'] / 2
    L = np.hypot(*(b - a))
    u = np.linspace(0, 1, 16)
    q = a + (b - a) * u[:, None]
    q = q + np.array([-(b - a)[1], (b - a)[0]]) / L * (.35 * np.sin(u * 3.0))[:, None]
    h = at.height(q)
    y = np.maximum(h, np.linspace(h[0], h[-1], 16)) + r * .72 * (1 - .15 * u)
    path = np.stack([q[:, 0], y, q[:, 1]], 1)
    m = 15
    an = 2 * np.pi * np.arange(m) / m
    rad = r * (.62 + .5 * u ** 1.4)[:, None] * (1 + .05 * np.sin(an * 4 + 1)[None] + .03 * np.sin(u * 14)[:, None])

    def paint(p, t, k):
        top = np.cos(k)
        n = at.N1.fbm(p + 20, .9, 3)
        return np.stack([.4 + .6 * step(-.7, .2, top), 0 * t, np.clip(step(.35, .62, n + .35 * top), 0, 1), at.seen(p)], 1)
    tube(bark, path, rad, m, 2., paint, .02, 5, start=(0, 1, 0), ends=ends)
    g = np.random.default_rng(31)
    d = unit(path[-1] - path[0])
    side = np.cross([0, 1, 0], d)
    for k in range(6):                                                 # broken limbs, some of them hold it up
        t = .22 + .13 * k
        c = path[int(t * 15)]
        v = unit(side * (1 if k % 2 else -1) * .8 + d * -.35 + np.array([0, .55 + .5 * g.random(), 0]))
        L2 = .7 + 1.1 * g.random()
        p = curve([c + v * r * .5, c + v * (r + L2 * .5) + [0, .1, 0], c + v * (r + L2) + g.normal(size=3) * .15], L2 / 3)
        tube(bark, p, np.linspace(.13, .03, len(p))[:, None], 6, 2., paint, .12, k, close=True)
    return path, rad.mean(1)


def rocks():
    s = Shape()
    for k, (x, z, w) in enumerate(at.L['rocks']):
        y = at.height([[x, z]])[0]
        stone(s, np.array([x, y, z]), np.array([w, w * .74, w * .86]), 400 + k, 2., lambda p, n: np.stack([.4 + .6 * step(0, .3, p[:, 1] - y), np.full(3, step(.35, .8, n[1]) * .85), np.zeros(3), at.seen(p + n * .05)], 1), .3, 22)
    return s


def road_stone():
    """An old way stone where one turns off: a hood of rough rock with nothing in it. It stands on its own so the game can turn it."""
    s = Shape()
    n, m = 9, 12
    u = np.linspace(0, 1, n)
    an = 2 * np.pi * np.arange(m) / m
    wide = np.array([.30, .31, .30, .285, .265, .245, .235, .17, .05])
    y = np.array([-.18, 0, .22, .42, .60, .78, .98, 1.13, 1.19])
    path = np.stack([0 * y, y, .02 - .05 * u ** 2], 1)
    g = np.random.default_rng(77)
    rad = wide[:, None] * (1 + .05 * g.normal(size=(n, m)))
    rad = rad * (1 + .10 * np.abs(np.cos(an)))[None]                   # a slab: wider than deep
    front = np.maximum(0, -np.sin(an - np.pi)) * 0
    paint = lambda p, t, k: np.stack([.45 + .55 * step(-.05, .2, p[:, 1]), 0 * t, np.clip(step(.52, .64, at.N2.fbm(p + 5, 2.2, 3) + .12 * (p[:, 1] < .25)), 0, 1), 1 + 0 * t], 1)
    tube(s, path, rad + front, m, 1., paint, 0, start=(1, 0, 0), close=True)
    # the hood: a thick rim of stone round a black hole, looking to +z
    c = np.array([0, .80, .29])
    k = np.linspace(0, 2 * np.pi, 11)
    rim = np.stack([.150 * np.sin(k), .80 + .195 * np.cos(k) + .02 * (np.cos(k) > .9), .275 - .03 * np.cos(k)], 1)
    tube(s, rim, [.052] * 11, 5, 1., paint, .12, 4)
    hole = Shape()
    for i in range(10):
        hole.tris([[c + [0, 0, -.015], rim[i] + [0, 0, .0], rim[i + 1] + [0, 0, .0]][::-1]], np.zeros((1, 3, 2)), np.tile([0., 0, 0, 0], (1, 3, 1)))
    s.take(hole)
    return s

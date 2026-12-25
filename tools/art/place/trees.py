"""Old broad trees: trunks as wide as a cart wheel, roots that crawl over the ground, limbs that bend over the clearing."""
import numpy as np

from kit import Shape, curve, step, tube, unit

TILE = 2.


def moss(p, side, lo=-.1, hi=1.7):
    """green at the foot and up the side that never dries"""
    a = np.arctan2(p[:, 2], p[:, 0])
    return np.clip(step(hi, lo, p[:, 1] + .9 * np.sin(a + side)) * .95 + .22 * (np.sin(a + side) > .35), 0, 1)


def tree(seed, fine=2, wide=.52, high=11.5, roots=6, limbs=5, lean=.5, first=3.3, reach=(1.7, 3.6), reach_to=None):
    """fine: 2 near, 1 in the middle, 0 far away. Returns (bark, twigs, creep): twigs = [(place, direction, size)] where leaves belong, creep = where roots leave"""
    s = Shape()
    g = np.random.default_rng(seed)
    ph = g.random(6) * 6.28
    sides = (7, 12, 22)[fine]
    hs = np.array([(-.3, .1, .8, 2.6, 5.5, high), (-.3, -.02, .2, .55, 1.2, 2.6, 4.6, 7.4, high), (-.3, -.05, .07, .18, .32, .5, .75, 1.1, 1.7, 2.5, 3.4, 4.4, 5.6, 7.2, 9.2, high)][fine])
    way = g.random() * 6.28
    d0 = np.array([np.cos(way), 0, np.sin(way)])

    def core(h):
        h = np.asarray(h, float)
        k = np.maximum(h, 0)
        x = d0[0] * lean * (k / 5) ** 1.5 + .11 * np.sin(k * .9 + ph[0]) * step(.3, 2, k) - .0
        z = d0[2] * lean * (k / 5) ** 1.5 + .11 * np.cos(k * .75 + ph[1]) * step(.3, 2, k)
        return np.stack([x, h, z], -1)

    ra = np.sort(g.random(roots) * .55 + np.arange(roots)) * 2 * np.pi / roots       # where each root leaves
    rs = .7 + .6 * g.random(roots)
    an = 2 * np.pi * np.arange(sides) / sides
    rad = np.empty((len(hs), sides))
    for i, h in enumerate(np.maximum(hs, 0)):
        t = h / high
        r = wide * (1 - .74 * t ** 1.1) + wide * .32 * np.exp(-h / 1.0)
        ridge = sum(k * np.maximum(0, np.cos(an - a)) ** 7 for a, k in zip(ra, rs))
        r = r * (1 + ridge * (.42 * np.exp(-h / .38) + .17 * np.exp(-h / 2.2)))
        r = r * (1 - .60 * step(.60, 1., t))
        r = r * (1 + .05 * np.sin(an * 5 + h * .5 + ph[2]) + .035 * np.sin(an * 9 - h * .8 + ph[3]))
        rad[i] = r

    def bark(p, t, k):
        h = p[:, 1]
        crease = 1 - .5 * np.exp(-np.maximum(h, 0) / .5) * (1 - np.minimum(1, sum(w * np.maximum(0, np.cos(k - a)) ** 7 for a, w in zip(ra, rs))))
        shade = (.5 + .5 * step(-.05, .8, h)) * crease * (1 - .45 * step(4., 9., h))
        return np.stack([shade, moss(p, ph[4]), 0 * h, 1 + 0 * h], 1)

    tube(s, core(hs), rad, sides, TILE, bark, (.02, .03, .035)[fine], seed, around=2, start=(1, 0, 0))
    creep = [(a, k, .95 + .75 * g.random(), g.normal() * .55) for a, k in zip(ra, rs)]      # how each root goes on, see roots()
    twigs = []
    if fine == 0:
        limbs = min(limbs, 3)

    def limb(p0, d, length, r0, depth, k):
        n = (4, 5, 7)[fine] if depth == 0 else (3, 3, 4)[fine]
        p, q = [np.array(p0)], np.array(d)
        for i in range(n - 1):
            t = i / (n - 1)
            q = unit(q + g.normal(size=3) * (.26 if depth == 0 else .3) + [0, (.10 if t < .4 else -.17) if depth == 0 else -.03, 0])
            p.append(p[-1] + q * length / (n - 1))
        p = np.array(p)
        r = r0 * (1 - .8 * np.linspace(0, 1, n) ** .85)
        dark = 1 - .45 * step(4., 8.5, p[:, 1].mean())
        tube(s, p, r, ((3, 5, 7), (3, 4, 4))[min(depth, 1)][fine], TILE,
             lambda w, t, a: np.stack([dark * (.62 + .38 * (np.sin(a) > -.3)), .5 * step(.6, .1, t) * (g.random() < .7), 0 * t, 1 + 0 * t], 1), .08, k, close=True)
        if depth == 0 and fine:
            last = 0
            for m in range(3 if fine == 2 else 2):
                i = 1 + int((n - 2) * (m + g.random()) / 3)
                i = last = min(max(i, last + 1), n - 2)                 # never two side branches from one spot: with the limb they would make a cross
                v = unit(p[i + 1] - p[i])
                side = unit(np.cross(v, [0, 1, 0]))
                w = side * np.cos((.35, 2.5, 1.3)[m]) + np.cross(side, v) * np.sin((.35, 2.5, 1.3)[m])      # up and outward like a V, never straight across
                limb(p[i], unit(v * .7 + w * .8 + [0, .25 * g.normal(), 0]), length * (.34 + .2 * g.random()), r[i] * .55, 1, k * 7 + m)
        twigs.append((p[-1], unit(p[-1] - p[-2]), 1.1 - .25 * depth))
        if depth == 0:
            twigs.append((p[len(p) * 2 // 3], unit(p[-1] - p[-2]), .9))

    for k in range(limbs):
        h = first + (high - first - 2.6) * ((k + .35 * g.random()) / limbs) ** 1.1
        a = way + 2.4 * k + g.normal() * .3 if reach_to is None or k else reach_to
        r = np.interp(h, hs, rad.mean(1))
        d = unit([np.cos(a), .38 + .22 * g.random(), np.sin(a)])
        limb(core(h) + d * r * .55, d, (reach[0] + (reach[1] - reach[0]) * g.random()) * (1.25 if reach_to is not None and k == 0 else 1), wide * (.40 - .035 * k), 0, seed * 31 + k)
    for m in range(6):                                                  # the top: seen from across the pond no tree ends in a bare pole
        h = 6.6 + (high - 6.5) * m / 5
        a = way + 2.4 * m + 1.
        d = unit([np.cos(a), .55 - .05 * m, np.sin(a)])
        twigs.append((core(h) + d * [.5, .2, .5] * (1.3 - .2 * m), d, 1.30 - .13 * m))
    twigs.append((core(high - .1), unit([np.cos(way + 1), .9, np.sin(way + 1)]), .85))
    return s, twigs, creep


def roots(s, at, turn, size, wide, creep, high, seed, seen, dry, lite=False, sides=6):
    """the roots of one tree that stands in the world: they crawl over this very ground, in and out of it, and their tips go under"""
    g = np.random.default_rng(seed)
    for a, k, far, bend in creep:
        a2 = a + turn                                                                # the trunk's angles run from +x to -z, as its turn does
        out, side = np.array([np.cos(a2), -np.sin(a2)]), np.array([np.sin(a2), np.cos(a2)])
        n = 5 if lite else 8
        w = wide * size
        L = far * (.75 + .5 * k) * (w / .52) ** .5 * (.95 if lite else 1.35)
        u = np.linspace(0, 1, n)[:, None]
        way = lambda L: np.asarray(at) + out * (w * .75 + L * u) + side * (bend * L * .6 * u ** 1.6 + .13 * L * np.sin(u * 7 + a) * u * (1.2 - u))
        for _ in range(12):                                                         # none reaches out over the water: it ends in the bank
            if dry(way(L)).min() > .04:
                break
            L *= .86
        q = way(L)
        r = w * (.24 * k + .13) * (1 - .84 * u[:, 0]) ** .75
        y = high(q) + r * (.30 - 1.35 * u[:, 0] ** 3) + (.62 * k * w * np.exp(-u * 5.5) + .05 * np.sin(u * 9 + a * 3) * u * (1 - u) * 4)[:, 0]
        p = np.stack([q[:, 0], y, q[:, 1]], 1)
        see = seen(p + [0, .12, 0])

        def bark(v, t, _):
            up = v[:, 1] - np.interp(t, u[:, 0], y - r)
            return np.stack([.42 + .58 * step(.05, .22, up), np.clip(1.05 - .45 * t, 0, 1) * step(.10, .24, up), 0 * t, np.interp(t, u[:, 0], see)], 1)
        tube(s, p, r[:, None], 5 if lite else sides, TILE, bark, .13 if sides < 8 else .07, int(g.integers(1e6)), close=True)


KINDS = {'Near_0': (3, 2), 'Near_1': (11, 2), 'Near_2': (24, 2), 'Mid_0': (3, 1), 'Mid_1': (11, 1), 'Mid_2': (24, 1), 'Far_0': (3, 0), 'Far_1': (11, 0), 'Far_2': (24, 0)}

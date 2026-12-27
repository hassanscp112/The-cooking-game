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
    hs = np.array([(-.3 - TILE, .1, .8, 2.6, 5.5, high), (-.3 - TILE, -.02, .2, .55, 1.2, 2.6, 4.6, 7.4, high), (-.3 - TILE, -.05, .07, .18, .32, .5, .75, 1.1, 1.7, 2.5, 3.4, 4.4, 5.6, 7.2, 9.2, high)][fine])      # the foot goes deep into the earth (by a whole tile, so the bark lies as it did): on a steep bank it would hang in the air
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
            if p0[1] < 4.:                                               # the lowest ones reach out, none hangs down into a cook's face
                q = unit([q[0], max(q[1], -.12), q[2]])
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


def ridge(s, q, wide, top, high, seen, g, m, moss, pale, join):
    """one root as a low back that lies on the ground: its sides end in the earth wherever the ground goes, and there is nothing below. q: its way (n, 2),
    wide and top: half its width and its height there, join: 1 where it comes out of the trunk: sharper there, so it runs out in a point, and as bare or green as the trunk.
    pale: its first tile is the moss and its second the pale bark, or no moss would ever hold on to anything so bright"""
    n = len(q)
    d = unit(np.gradient(q, axis=0))
    f = np.linspace(-1, 1, m + 1) * np.pi / 2
    rough = 1 + .26 * (g.random((n, m + 1)) - .5)
    x = wide[:, None] * np.sin(f) * rough
    p = q[:, None] + np.stack([-d[:, 1], d[:, 0]], 1)[:, None] * x[:, :, None]
    up = np.cos(f)
    y = high(p.reshape(-1, 2)).reshape(n, m + 1) + np.where(top > 0, top, 0)[:, None] * up ** (.8 + 1.1 * join[:, None]) * rough + np.minimum(top, 0)[:, None] - .07 * (1 - up) ** 2
    v = np.stack([p[:, :, 0], y, p[:, :, 1]], 2).reshape(-1, 3)
    u = np.linspace(0, 1, n)[:, None]
    long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    uv = np.stack(np.broadcast_arrays(np.arange(m + 1) / m * max(.2, 3.1 * wide[1:].mean() / TILE) + g.random(), -long[:, None] / TILE), 2).reshape(-1, 2)
    green = np.clip(moss * (1.1 - .75 * u) * (.35 + .65 * up) * (1 - (.75 if pale else 0) * join[:, None] ** .5), 0, 1)
    c = np.stack(np.broadcast_arrays((.46 + .54 * up ** .7) * (1 - .24 * join[:, None]) * (.84 if pale else 1), 1.05 - green if pale else green,
                                     np.clip(.85 * (1 - up) ** 1.5 + .75 * step(.55, 1., u), 0, 1), np.zeros((n, 1))), 2).reshape(-1, 4).copy()
    c[:, 3] = seen(v + [0, .12, 0])
    i, k = np.meshgrid(np.arange(n - 1), np.arange(m), indexing='ij')
    a = (i * (m + 1) + k).ravel()
    t = np.concatenate([np.stack([a, a + m + 2, a + 1], 1), np.stack([a, a + m + 1, a + m + 2], 1)])
    if np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1].sum() < 0:
        t = t[:, ::-1]
    s.mesh(v, t, uv, c)


def roots(s, at, foot, turn, size, wide, creep, high, seed, seen, dry, lite=False, pale=False):
    """the roots of one tree that stands in the world: each goes on from a bulge of the trunk, crawls over this very ground, in and out of it, some fork, and
    their tips go under. foot: how high the trunk stands. pale: see ridge()"""
    g = np.random.default_rng(seed)
    w = wide * size
    for a, k, far, bend in creep:
        a2 = a + turn                                                                # the trunk's angles run from +x to -z, as its turn does
        out, side = np.array([np.cos(a2), -np.sin(a2)]), np.array([np.sin(a2), np.cos(a2)])
        L = far * (.75 + .5 * k) * (w / .52) ** .5 * (.95 if lite else 1.35)
        u = np.linspace(0, 1, 7 if lite else 9)[:, None] ** 1.35                    # closer together where it bends out of the trunk
        way = lambda L: np.asarray(at) + out * (w * .75 + L * u) + side * (bend * L * .6 * u ** 1.6 + .13 * L * np.sin(u * 7 + a) * u * (1.2 - u))
        for _ in range(12):                                                         # none reaches out over the water: it ends in the bank
            if dry(way(L)).min() > .04:
                break
            L *= .86
        q, u = way(L), u[:, 0]
        near = np.exp(-np.maximum(L * u / w - .45, 0) / .45)                          # 1 while it is still inside the trunk's foot
        sweep = .60 * k * size * near - np.maximum(high(q) - foot, 0) * np.minimum(near * 3, 1)       # down along the trunk's own bulge, and no higher where the ground rises
        body = np.maximum(1 - u, 0) ** .5
        fat = w * ((.10 + .12 * k) * body + .24 * k * near) + .012
        top = w * ((.11 + .11 * k) * body * (1 + .40 * np.sin(u * 9 + a * 3) * step(.15, .4, u)) + .15 * k * near ** .3) + np.maximum(sweep, 0) - .05 * step(.80, 1., u)
        green = (.45 if pale else .85 if lite else 1.05) + .75 * g.random()
        ridge(s, q, fat, top, high, seen, g, 4 if lite else 5, green, pale, near)
        if k > .85 and L > 1.1:                                                      # a fork: it leaves inside its elder and thins out sooner
            i = 3 if lite else 4
            turn2 = (.55 + .3 * g.random()) * (-1 if bend > 0 else 1)
            d = unit(q[i + 1] - q[i])
            d = np.array([d[0] * np.cos(turn2) - d[1] * np.sin(turn2), d[0] * np.sin(turn2) + d[1] * np.cos(turn2)])
            t = np.linspace(0, 1, 3 if lite else 5)
            q2 = q[i] + d * (L * .42 * t)[:, None] + np.array([-d[1], d[0]]) * (.10 * L * np.sin(t * 4 + a) * t)[:, None]
            if dry(q2).min() > .04:
                ridge(s, q2, fat[i] * .62 * (1 - .85 * t) + .012, min(top[i] * .75, w * .16) * (1 - t) ** .6 - .04 * step(.7, 1., t), high, seen, g, 2 if lite else 3, green, pale, 0 * t)


KINDS = {'Near_0': (3, 2), 'Near_1': (11, 2), 'Near_2': (24, 2), 'Mid_0': (3, 1), 'Mid_1': (11, 1), 'Mid_2': (24, 1), 'Far_0': (3, 0), 'Far_1': (11, 0), 'Far_2': (24, 0)}

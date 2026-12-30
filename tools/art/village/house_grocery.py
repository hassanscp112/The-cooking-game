"""The grocery from outside. An old tree stood here first, and somebody laid a house round it: its straw has a hole through which the trunk goes out, and
the crown is a second roof. Along the front runs a lower roof on crooked trunks: under it lies what came from the fields this morning. Vegetables grow on the
sunny side of the straw. Inside: tools/shops/room_grocery.py, the numbers of both: house_grocery.json. Its own frame: see layout.json."""
import numpy as np

import craft
import plants
from craft import barrel, basket, bench, broom, bucket, bunch, climber_on, crate, ladder, pot, pumpkin, ring, rope, sack, small, tall, turned, window
from houses import flap, gable, half, hangs, lantern
from kit import tube, unit
from plants import clump
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, rect_walls, sheet, slab

up3 = lambda x, y, z: np.array([x, y, z], float)
SIDE, EAVE, RISE = .72, 2.62, 4.95


def outside(h):
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, EAVE, RISE, 2.35, .95, SIDE, 1.16, -.30, .05, (1.9, .62, -.8), .55, .03, .22, .12), 20, 21, .32, .06, 7)
    roof = Pile()
    r.thatch(roof, rows=4, seed=7, lift=.10, fine=.98, ropes=False, rafters=0, fringe=(.05, .17))
    hole(roof, r, h)
    for u in (0., 1.):                                               # behind each cut edge lies a second one, a finger wider: a slit between straw and edge shows straw, not the sky
        v = np.linspace(-1, 1, 5 if PLAIN[0] else 27)
        (a, n), (b, _), q = r.skin(np.full(len(v), u), v), r.skin(np.full(len(v), u), v, True), r.skin(np.full(len(v), abs(u - .03)), v)[0]
        o = unit(q - a)
        sheet(roof['ends'], np.stack([a + n * .035 + o * .03, b - n * .035 + o * .03], 1), -np.stack([o] * 2, 1), c=np.tile([[[.80, 0, 0, 0], [.55, 0, 0, 0]]], (len(v), 1, 1)))
    roof.into(p, np.eye(4))
    hangs(p, r)
    if not PLAIN[0]:                                                 # poles look out under the eaves at both sides, no two in line across the house
        for k in range(12):
            sg, z = (-1, 1)[k % 2], -3.9 + .70 * k
            x = w + SIDE - .10
            y = r.under(sg * (x - .12), z)
            post(p['bark'], up3(sg * (w - .06), r.under(sg * w, z) - .07, z), up3(sg * x, y - .06, z), .055, k, 5)
    rect_walls(p['plaster'], h, r.under, None, False, low=-1.4, jambs=p['beam'], foot=p['field'])
    ledge = porch(p, r, h, w, d)
    front(p, r, h, w, d)
    flap(p, h, 'green', 8)
    craft.frame(p, -3.7, -1.7, 2.45, d, h['wall'])
    lantern(p, up3(-.62, ledge(d + .95) - .28, d + .95), 1.15), lantern(p, up3(4.92, ledge(d + 1.0) - .30, d + 1.0), 1.0)
    for x, z in ((-.62, d + .95), (4.92, d + 1.0)):
        post(p['iron'], up3(x, ledge(z) - .29, z), up3(x, ledge(z), z), .012, 1, 4)
    market(p, w, d, ledge)
    beds(p, r, w, d)
    sides(p, r, h, w, d)
    crown(p, r, h)
    return p


# ------------------------------------------------------------ the hole in the straw
def hole(roof, r, h):
    """cuts the round hole out of every skin of the roof, and binds its edge"""
    x, z, _ = h['tree']
    R = h['hole'] + .05
    for k, s in roof.of.items():
        for i in range(len(s.v)):
            v, u, c = np.asarray(s.v[i], float), np.asarray(s.u[i], float), np.asarray(s.c[i], float)
            for _ in range(2):                                       # finer triangles near the edge, so that the bite is round
                q = v.reshape(-1, 3, 3)
                e = np.hypot(q[..., 0] - x, q[..., 2] - z)
                big = np.linalg.norm(q - np.roll(q, 1, 1), axis=2).max(1) > .34
                near = big & (e.min(1) < R + .5) & (e.max(1) > R - .1) & _touches(q, x, z, R)
                if not near.any():
                    break
                f = np.repeat(near, 3)
                v, u, c = (np.concatenate([a[~f], _four(a[f])]) for a in (v, u, c))
            q = v.reshape(-1, 3, 3).mean(1)
            keep = np.repeat(np.hypot(q[:, 0] - x, q[:, 2] - z) > R, 3)
            s.v[i], s.u[i], s.c[i] = v[keep], u[keep], c[keep]
    top = _outside(r)
    a = np.linspace(0, 2 * np.pi, 19)
    ring_ = np.array([up3(x + np.cos(q) * R, 0, z + np.sin(q) * R) for q in a])
    ring_[:, 1] = [top(*q[[0, 2]]) for q in ring_]
    n = len(ring_)
    tube(roof['straw'], ring_ + [0, .02, 0], .21 * (1 + .16 * (np.arange(n) % 2 == 0)), 5, 2., craft.plain, .03, 3, close=False, start=[0, 1, 0])
    inn = ring_ - [0, .50, 0]
    mid = up3(x, 0, z)
    sheet(roof['straw'], np.stack([ring_, inn], 1), np.stack([mid * [1, 0, 1] - ring_ * [1, 0, 1]] * 2, 1), c=np.tile([[[.8, 0, 0, 0], [.55, 0, 0, 0]]], (n, 1, 1)))


def _touches(q, x, z, R):
    """triangles that the circle runs through: roughly"""
    m = q.mean(1)
    far = np.linalg.norm((q - m[:, None])[..., [0, 2]], axis=2).max(1)
    return np.abs(np.hypot(m[:, 0] - x, m[:, 2] - z) - R) < far


def _four(a):
    a = a.reshape(-1, 3, a.shape[-1])
    m = (a + np.roll(a, -1, 1)) / 2
    return np.stack([a[:, 0], m[:, 0], m[:, 2], m[:, 0], a[:, 1], m[:, 1], m[:, 2], m[:, 1], a[:, 2], m[:, 0], m[:, 1], m[:, 2]], 1).reshape(-1, a.shape[-1])


def _outside(r):
    from scipy.interpolate import LinearNDInterpolator
    a = r.out.reshape(-1, 3)
    f = LinearNDInterpolator(a[:, [0, 2]], a[:, 1])
    return lambda x, z: float(f([[x, z]])[0])


# ------------------------------------------------------------ the lower roof along the front
def porch(p, r, h, w, d):
    x0, x1, z0, z1 = -5.05, 5.35, d - .02, d + 2.05
    y0, y1 = 3.86, 2.62
    g = np.random.default_rng(12)
    sag = lambda x: .07 * np.sin(x * .9 + 1) - .05 * np.cos(x * 2.1)
    lip = lambda x: .10 * np.sin(x * 1.7) + .05 * np.sin(x * 4.1 + 2)
    n = 3 if PLAIN[0] else 14
    X = np.linspace(x0, x1, n)
    at_ = lambda x, k, up=0.: up3(x, y0 + (y1 - y0) * k ** .92 + sag(x) * k + up, z0 + (z1 + lip(x) - z0) * k)
    rows = 1 if PLAIN[0] else 3
    for j in range(rows):                                            # courses, the lowest one thickest
        P, C, V = [], [], []
        jag = .035 * (g.random(n) * 2 - 1) * (j < rows - 1)
        for k, up, dark in ((j / rows, .015, .72), ((j + .5) / rows, .05, .95), ((j + 1) / rows, .085, 1.), ((j + 1) / rows, .0, .5)):
            P.append([at_(x, min(k + (jag[i] if k > j / rows else 0), 1.03), up + .04 * g.random() * (up > .05)) for i, x in enumerate(X)]), C.append(np.full(n, dark)), V.append(np.full(n, k * 2.2 + .4 * j))
        P = np.array(P).transpose(1, 0, 2)
        C = np.array(C).T
        sheet(p['straw'], P, [0, 1, .3], uv=np.stack([np.repeat(X[:, None], 4, 1) / 2 + .37 * j, np.array(V).T / 2], 2), c=np.stack([C, 0 * C, 0 * C, 0 * C], 2))
    under = np.array([[at_(x, k, -.24 + .06 * k) for k in (0, .5, 1)] for x in X])
    sheet(p['straw'], under, [0, -1, 0], c=np.tile([.62, 0, 0, 0], (n, 3, 1)))
    lip_ = np.array([at_(x, 1.03, .05) for x in X])
    sheet(p['ends'], np.stack([lip_, np.array([at_(x, 1.0, -.18) for x in X])], 1), [0, -.3, 1], c=np.tile([[[.95, 0, 0, 0], [.62, 0, 0, 0]]], (n, 1, 1)))
    for x, o in ((x0, -1), (x1, 1)):
        q = np.array([[at_(x, k, .08), at_(x, k, -.24 + .06 * k)] for k in (0, .5, 1)])
        sheet(p['ends'], q, [o, 0, 0], c=np.tile([.84, 0, 0, 0], (3, 2, 1)))
    if not PLAIN[0]:                                                 # loose ends hang from its edge
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(lip_, axis=0), axis=1))])
        r._loose(p['straw'], lip_, np.tile(unit(up3(0, -.8, .6)), (n, 1)), np.tile(up3(0, .5, .85), (n, 1)), run, (.05, .16), g, np.ones(n), 0.)
    ledge = lambda z: y0 + (y1 - y0) * np.clip((z - z0) / (z1 - z0), 0, 1) ** .92 - .16
    zp = d + 1.78
    # it lies on trunks that somebody took as they had grown, and on a pole along the wall
    beam(p['bark'], up3(x0 + .15, ledge(zp) - .06, zp), up3(x1 - .15, ledge(zp) - .06, zp), .15, .14)
    for k, (x, lean) in enumerate(((-4.72, .10), (-1.02, -.07), (5.02, -.08))):
        a, b = up3(x + lean, -.12, zp + .02), up3(x, ledge(zp) - .10, zp)
        tube(p['bark'], [a, a + [.02, .35, 0], (a + b) / 2 + [lean * .8, 0, .03], b - [0, .4, 0], b], [.17, .125, .105, .10, .12], 7, 2., craft.plain, .10, 30 + k)
        slab(p['field'], up3(a[0], -.02, a[2]), [.46, .20, .44], .3 * k)
        p.stops.append([up3(a[0], 0, a[2]), .20, None])
    # under it the ground is laid with big stones, one wide step for the whole front
    g = np.random.default_rng(6)
    for z0_, z1_, y, cut in ((d - .05, d + 1.12, -.02, .3), (d + 1.12, d + 2.30, -.02, .8), (d + 2.30, d + 2.68, -.14, .1), (d + 2.68, d + 3.04, -.26, .6)):
        x = -5.35                                                    # stones as long as somebody could find them, their joints never in one line
        while x < 5.55:
            long = min(1.15 + 1.2 * g.random() + (cut if x < -5.3 else 0), 5.65 - x)
            long = long if 5.65 - x - long > .5 else 5.65 - x
            slab(p['stone'], up3(x + long / 2, y - .20 + .012 * g.random(), (z0_ + z1_) / 2), [long - .02, .40, z1_ - z0_ - .015 + .02 * g.random()], .008 * g.normal(), ONE * [.84 + .16 * g.random(), 1, 1, 1])
            x += long
    return ledge


# ------------------------------------------------------------ the gable above it
def front(p, r, h, w, d):
    z = d + .02
    top = lambda x: float(r.under(x, d)) + .05
    for x in (-5.42, 1.16, 4.44, 5.42):                # uprights only, nothing crosses them
        beam(p['beam'], up3(x, .1, z), up3(x, min(top(x), 3.80), z), .19, .09)
    beam_box(p['beam'], up3(0, 3.84, z + .02), [1, 0, 0], [0, 1, 0], [0, 0, 1], [9.4, .20, .14])       # a sill for the gable. No upright goes on where another one ended below
    for x in (-4.35, -2.75, -1.95, 2.05, 2.80):
        beam(p['beam'], up3(x, 3.92, z), up3(x, top(x), z), .17, .08)
    # the door of the loft: two halves, one stands open and shows straw
    xl, y0, wide, high = .08, 4.36, 1.24, 1.36
    quad(p['reed'], [[xl - wide / 2, y0, z + .012], [xl + wide / 2, y0, z + .012], [xl + wide / 2, y0 + high, z + .012], [xl - wide / 2, y0 + high, z + .012]], [[0, 0], [.6, 0], [.6, .7], [0, .7]], ONE * [.30, 1, 1, 1], up3(0, 0, 1))
    for s, open_ in ((-1, 2.5), (1, .05)):
        a = up3(xl + s * wide / 2, y0 + high / 2, z + .07)
        dr = up3(-s * np.cos(open_), 0, np.sin(open_))
        n = np.cross(dr, [0, 1, 0])
        for i in range(3):
            beam_box(p['green'], a + dr * (i + .5) * wide / 6 + n * .006 * (-1) ** i, [0, 1, 0], dr, n, [high - .03 * (i % 2), wide / 6 - .012, .045], ONE * [.80 + .07 * i, 1, 1, 1])
    beam_box(p['beam'], up3(xl, y0 - .06, z + .06), [1, 0, 0], [0, 1, 0], [0, 0, 1], [wide + .5, .12, .20])
    if not PLAIN[0]:
        g = np.random.default_rng(3)
        for k in range(16):                                            # straw looks out of it
            q = up3(xl - wide / 2 + .06 + (wide / 2 - .1) * g.random(), y0 + .02 + .25 * g.random(), z + .02)
            e = q + up3(.10 * g.normal(), -.08 - .20 * g.random(), .12 + .16 * g.random())
            quad(p['straw'], [q - [.02, 0, 0], q + [.02, 0, 0], e + [.008, 0, 0], e - [.008, 0, 0]], [[0, 0], [.02, 0], [.02, .2], [0, .2]], ONE, up3(0, 0, 1))
        pumpkin(p, up3(xl - .28, y0 + .0, z + .12), .15, 4)
    climber_on(p, plants.ROSE, up3(-3.45, 5.35, z), (1, 0, 0), (0, 0, 1), 1.7, 1.55, 33), climber_on(p, plants.ROSE, up3(-4.35, 4.75, z), (1, 0, 0), (0, 0, 1), 1.0, 1.0, 34)
    climber_on(p, plants.IVY, up3(3.62, 5.15, z), (1, 0, 0), (0, 0, 1), 1.5, 1.35, 35)
    if not PLAIN[0]:
        beam(p['pale'], up3(.98, 4.42, z + .19), up3(2.62, 4.42, z + .19), .30, .05)
        for x in (1.14, 2.46):
            beam(p['wood'], up3(x, 4.40, z + .28), up3(x, 4.16, z + .02), .07)
        for k, (x, q) in enumerate(((1.20, .13), (1.52, .16), (1.87, .12), (2.16, .145), (2.45, .11))):
            craft.heap(p, up3(x, 4.44 + q * .55, z + .19), .001, 'pumpkin', 1, q, 40 + k)
        post(p['pale'], up3(-2.62, 5.62, z + .16), up3(-.92, 5.66, z + .16), .028, 8, 5)
        for k in range(5):
            bunch(p, up3(-2.42 + .33 * k, 5.62, z + .16), ('onion', 'garlic')[k % 2], .34 + .10 * (k * 3 % 4) / 3, 50 + k)
    # under the peak hangs a carrot out of wood, as long as a man: one sees from the bridge what is sold here
    top_ = float(r.under(-.02, d + 1.55))
    m = up3(-.02, top_ - .62, d + 1.55)
    rope(p, up3(-.02, top_ + .10, d + 1.55), m, 0., .016, n=2)
    tube(p['plaster:pumpkin'], [m, m - [0, .05, 0], m - [0, .24, 0], m - [0, .70, .02], m - [0, 1.16, .05], m - [0, 1.46, .08]], [.08, .185, .215, .165, .09, .012], 9, 2., craft.plain, .06, 3)
    for y in (.44, .86):                                   # rings, as a carrot has them
        q = np.interp(y, [.24, .70, 1.16], [.215, .165, .09])
        tube(p['plaster:pumpkin'], [m - [0, y - .012, .01], m - [0, y + .012, .01]], [q + .010, q + .008], 9, 2., lambda a, t, k: np.tile(ONE * [.55, 1, 1, 1], (len(a), 1)), .06, 3)
    for k in range(7):
        a = 2 * np.pi * k / 7
        o = up3(np.cos(a), 0, np.sin(a))
        tube(p['green'], [m - [0, .02, 0], m + o * .07 + [0, .15, 0], m + o * .25 + [0, .24 - .05 * (k % 2), 0]], [.028, .046, .005], 4, 2., craft.plain)


# ------------------------------------------------------------ what came from the fields this morning
@small
def market(p, w, d, ledge):
    # between door and hatch: crates on a low trestle, tipped so that one sees into them
    beam(p['pale'], up3(-.62, .40, d + .62), up3(1.02, .40, d + .62), .62, .05), beam(p['pale'], up3(-.62, .78, d + .30), up3(1.02, .78, d + .30), .40, .05)
    for x in (-.48, .90):
        slab(p['wood'], up3(x, .19, d + .60), [.06, .38, .54]), slab(p['wood'], up3(x, .38, d + .22), [.06, .76, .20])
    crate(p, up3(-.26, .44, d + .66), (.70, .22, .50), .04, 'cabbage', 5, .11, 1, .14), crate(p, up3(.62, .44, d + .66), (.76, .22, .50), -.05, 'turnip', 7, .092, 3, .14)
    basket(p, up3(-.36, .81, d + .30), .19, .17, 'onion', 5, 5, .070), basket(p, up3(.12, .81, d + .29), .17, .15, 'potato', 6, 5, .068), basket(p, up3(.66, .81, d + .30), .20, .18, 'apple', 7, 6, .064)
    p.stops.append([up3(-.40, .0, d + .55), up3(.80, .0, d + .55), .42])
    # left of the door: a barrel of rain, brooms, a bench with pots of herbs
    bench(p, up3(-5.0, 0, d + .42), up3(-4.02, 0, d + .42), .44, .36)
    for k, (x, b) in enumerate(((-4.86, plants.LAVENDER), (-4.34, plants.DAISY))):
        pot(p, up3(x, .46, d + .40 + .04 * (k % 2)), .13, .20, (b, .40, .36), k)
    p.stops.append([up3(-4.9, .0, d + .42), up3(-4.1, .0, d + .42), .24])
    broom(p, up3(-1.40, .02, d + .46), up3(-1.30, 1.55, d + .10), 3)
    # right of the hatch: sacks, and full baskets one on the other
    sack(p, up3(4.72, .0, d + .36), .25, .60, 1), sack(p, up3(5.22, .0, d + .40), .23, .50, 2)
    basket(p, up3(4.98, .0, d + .92), .29, .26, 'potato', 9, 7, .095)
    p.stops.append([up3(4.98, 0, d + .55), .50, None])
    # the biggest pumpkins of the year sit before the house, and nobody may buy them
    pumpkin(p, up3(5.72, -.10, d + 1.62), .52, 5), craft.heap(p, up3(6.30, .02, d + 1.18), .001, 'pumpkin', 1, .29, 6), craft.heap(p, up3(5.60, .0, d + 2.42), .001, 'pumpkin', 1, .24, 7), craft.heap(p, up3(6.42, -.02, d + 1.92), .001, 'pumpkin', 1, .20, 8)
    p.stops += [[up3(5.75, 0, d + 1.62), .58, .60], [up3(6.32, 0, d + 1.4), .40, .40], [up3(5.6, 0, d + 2.42), .28, .32]]
    # the board of the hatch, wide enough to lean on
    beam(p['pale'], up3(4.36, .905, d + .24), up3(1.24, .905, d + .24), .56, .09)
    for x in (1.72, 3.88):
        beam(p['wood'], up3(x, .86, d + .42), up3(x, .52, d + .03), .10)
    p.stops.append([up3(1.5, 0, d + .20), up3(4.1, 0, d + .20), .30, None][:3])
    # strings of what keeps through the winter hang along the edge of the lower roof, high enough for every hat
    for k, (x, kind, long) in enumerate(((-4.25, 'garlic', .42), (-.10, 'onion', .46), (.30, 'chilli', .42), (.72, 'garlic', .42), (4.52, 'garlic', .46), (4.74, 'onion', .40))):
        z = d + (.46 if x < 1.2 and x > -1 else .60)
        y = ledge(z)
        bunch(p, up3(x, y - .06, z), kind, long, k)


# ------------------------------------------------------------ beds on the sunny side of the straw: boards that hold earth
def beds(p, r, w, d):
    n = 0
    for u0, u1, vs in ((.15, .27, (-.66, -.40)), (.31, .43, (-.70,)), (.47, .58, (-.64,))):
        for v in vs:
            a, nn = r.on(u0, v)
            b, _ = r.on(u1, v)
            m, l = (a + b) / 2, np.linalg.norm(b - a)
            dr = (b - a) / l
            low = np.cross(dr, nn)
            low = low if low[1] < 0 else -low
            beam_box(p['earth'], m + nn * .16, dr, nn, low, [l - .06, .26, .62])
            beam_box(p['pale'], m + nn * .19 + low * .34, dr, nn, low, [l, .38, .05])
            for s in (-1, 1):
                beam_box(p['pale'], m + nn * .17 + dr * s * l / 2, low, nn, dr, [.66, .32, .045])
            for j, x in enumerate(np.linspace(-.40, .40, 5)):
                q = m + dr * l * x + nn * .29 + low * .06
                kind = n % 4
                if kind == 1:
                    plants.cabbage(p, q, .17, 60 + j + 10 * n)
                else:
                    clump(p['@'], (plants.LEEK, None, plants.CARROT, plants.PUMPKIN)[kind], q, (.44, 0, .46, .5)[kind], (.46, 0, .36, .30)[kind], j, 2, j + n, .55)
            n += 1


# ------------------------------------------------------------ its other sides
def sides(p, r, h, w, d):
    # left, the sunny one: the ladder up to the beds, rain in a barrel, tall flowers, a rose over the window
    foot, head = up3(-w - 1.25, -.10, 1.30), up3(-w + .10, 3.55, 1.22)
    ladder(p, foot, head, .44, 8)
    p.stops.append([up3(-w - 1.2, 0, 1.3), .30, None])
    barrel(p, up3(-w - .48, -.05, 2.75), .36, .86, 'water', 2)
    p.stops += [[up3(-w - .48, 0, 2.75), .40, None]]
    for z0, z1, y0, y1, x in ((-1.35, -.05, 1.78, 2.42, -w),):          # the window: its frame, its board, two shutters flat on the wall
        for z in (z0 - .04, z1 + .04):
            beam_box(p['beam'], up3(x - .02, (y0 + y1) / 2, z), [0, 1, 0], [0, 0, 1], [1, 0, 0], [y1 - y0 + .06, .10, .12])
        beam_box(p['beam'], up3(x - .02, y1 + .05, (z0 + z1) / 2), [0, 0, 1], [0, 1, 0], [1, 0, 0], [z1 - z0 + .30, .12, .14])
        beam_box(p['pale'], up3(x - .09, y0 - .03, (z0 + z1) / 2), [0, 0, 1], [0, 1, 0], [1, 0, 0], [z1 - z0 + .26, .06, .28])
        for z, s in ((z0 - .10, -1), (z1 + .10, 1)):
            for i in range(3):
                beam_box(p['green'], up3(x - .05 - .01 * (i % 2), (y0 + y1) / 2, z + s * (.10 + .20 * i)), [0, 1, 0], [0, 0, 1], [1, 0, 0], [y1 - y0, .19, .035], ONE * [.8 + .06 * i, 1, 1, 1])
    climber_on(p, plants.ROSE, up3(-w, 2.55, -2.75), (0, 0, 1), (-1, 0, 0), 2.1, 2.5, 9)
    tall(p, [(-w - .34, -.08, -.10 - .46 * k) for k in range(8)], 3, 1.55, (0, 2, 1))
    bench(p, up3(-w - .42, -.05, -3.95), up3(-w - .42, -.05, -2.95) + [0, 0, .02], .42, .36)
    p.stops.append([up3(-w - .42, .0, -3.9), up3(-w - .42, .0, -3.0), .24])
    # right, the shady one: empty crates in a pile, baskets, what was swept together; ivy to the straw
    for k, (x, y, z, turn) in enumerate(((.42, -.05, 2.45, .04), (.40, .24, 2.42, -.06), (.44, .53, 2.48, .10), (.43, -.05, 1.62, -.03))):
        crate(p, up3(w + x, y, z), (.52, .27, .74), turn, None, 0, .08, 20 + k)
    basket(p, up3(w + .44, .23, 1.64), .27, .24, None, 11)
    p.stops += [[up3(w + .42, 0, 2.45), .42, None], [up3(w + .42, 0, 1.64), .42, None]]
    climber_on(p, plants.IVY, up3(w, 2.60, -1.0), (0, 0, -1), (1, 0, 0), 2.6, 2.7, 8), climber_on(p, plants.IVY, up3(w, 2.6, -3.05), (0, 0, -1), (1, 0, 0), 1.7, 2.0, 18)
    # behind: the door to the garden stands open under a short brow of straw; the window of the nook; watering cans, a wheel that waits for its barrow
    z = -d
    q = Pile()
    craft.frame(q, 1.6, 3.0, 2.2, d, h['wall'])
    q.into(p, np.diag([-1., 1, -1, 1]))
    slab(p['stone'], up3(-2.3, -.09, z - .50), [1.7, .16, .84])
    for x in (3.0, 4.2):
        beam_box(p['beam'], up3(x, 1.85, z - .02), [0, 1, 0], [1, 0, 0], [0, 0, 1], [.86, .10, .12])
    beam_box(p['beam'], up3(3.6, 2.31, z - .02), [1, 0, 0], [0, 1, 0], [0, 0, 1], [1.5, .12, .14])
    beam_box(p['pale'], up3(3.6, 1.41, z - .09), [1, 0, 0], [0, 1, 0], [0, 0, 1], [1.4, .06, .28])
    for k, b in enumerate((plants.DAISY, plants.POPPY, plants.DAISY)):
        clump(p['@'], b, up3(3.25 + .35 * k, 1.44, z - .14), .42, .30, k, 2, k, .6)
    pot(p, up3(-.95, -.05, z - .30), .20, .30, (plants.WEED, .6, .5), 3)
    climber_on(p, plants.ROSE, up3(1.35, 2.75, z), (-1, 0, 0), (0, 0, -1), 2.2, 2.6, 21), climber_on(p, plants.ROSE, up3(-4.05, 3.35, z), (-1, 0, 0), (0, 0, -1), 1.9, 3.4, 22)
    for x in (-5.42, -.05, 2.15, 5.42):                              # uprights in the wall, as in front
        beam(p['beam'], up3(x, .1, z), up3(x, float(r.under(x, z)) + .05, z), .19, .09)
    tall(p, [(2.2 + .42 * k, -.08, z - .32) for k in range(6)], 5, 1.25, (1, 2, 0))
    p.stops += [[up3(-.7, 0, z - .28), .30, .45]]


# ------------------------------------------------------------ the tree
def crown(p, r, h):
    """its trunk stands inside, see room_grocery.py: what comes out of the straw is the limb called `out` there"""
    import leaves
    x, z, rr = h['tree']
    pts = [up3(x + .28, 4.7, z - .15), up3(x + .12, 5.4, z - .05), up3(x - .10, 6.6, z + .10), up3(x - .12, 7.8, z + .2), up3(x + .16, 9.2, z + .1), up3(x - .06, 10.7, z + .3), up3(x + .2, 12.6, z + .1), up3(x + .1, 14.0, z + .2)]
    rad = [.20, .35, .41, .37, .30, .22, .13, .05]                       # it begins inside the limb of the room and comes out of its bark little by little
    tube(p['bark'], pts, rad, 8, 2., craft.plain, .08, 5)
    g, twigs = np.random.default_rng(8), []
    ys = [q[1] for q in pts]
    at_ = lambda y: np.array([np.interp(y, ys, [q[i] for q in pts]) for i in range(3)])
    for k in range(13):                                              # limbs all round, the lowest ones longest: they reach over the ridge and over the street
        a, y = 1.25 + 2.4 * k, 8.1 + .38 * k
        f = at_(y)
        long = (5.0 - .22 * k) * (.90 + .20 * g.random())
        o = up3(np.cos(a), 0, np.sin(a))
        e = f + o * long + [0, long * (.24 + .02 * k + .10 * g.random()), 0]
        m = (f + e) / 2 + [0, .34, 0] + .18 * g.normal(size=3)
        q = .235 - .011 * k
        tube(p['bark'], [f, (f + m) / 2 + [0, .12, 0], m, e], [q, q * .8, q * .6, .035], 5, 2., craft.plain, .07, 20 + k, close=True)
        twigs += [(e, unit(e - m), 1.72), (m + [0, .1, 0], unit(e - f), 1.50)]
        if k < 9:
            s = unit(np.cross(o, [0, 1, 0])) * (-1) ** k
            b = m + (e - m) * .3 + s * 1.45 + [0, .35, 0]
            tube(p['bark'], [m + (e - m) * .05, (m + b) / 2 + [0, .12, 0], b], [q * .5, q * .34, .025], 4, 2., craft.plain, .07, 60 + k, close=True)
            twigs.append((b, unit(b - m), 1.60))
    for k in range(7):
        a = 2.4 * k + 1.
        twigs.append((pts[-1 - (k > 2)] + up3(np.cos(a) * .7, .1, np.sin(a) * .7), unit(up3(np.cos(a), .5, np.sin(a))), 1.65))
    p['@'].take(plants.moved(leaves.boughs(twigs, 41, 2)))


# ------------------------------------------------------------ the kitchen garden: out of the back door one walks between its beds to the lane
def yard(p):
    import plan as at
    import things
    h = at.HOUSES['grocery']
    g = np.random.default_rng(17)
    out = lambda *q: [[float(v) for v in e] for e in at.outof(h['at'], h['turn'], q)]
    along = -np.radians(h['turn'] - 180)
    bars = []
    for k, line in enumerate(([(5.9, -4.75), (6.15, -7.0), (5.6, -8.9), (1.5, -9.25), (-1.15, -9.2)], [(-3.45, -9.25), (-5.6, -9.3), (-7.35, -8.6), (-7.5, -6.2), (-6.9, -4.75)])):
        bars += things.wattle(p, out(*line), .62, 301 + k)
    for x in (-1.15, -3.45):                                         # the gap in the fence: two thick posts, a jug turned over on each
        q = out((x, -9.22))[0]
        y = things.high(*q)
        post(p['bark'], up3(q[0], y - .3, q[1]), up3(q[0], y + 1.05, q[1]), .085, int(x * 10) + 60)
        pot(p, up3(q[0], y + 1.02, q[1]), .13, .20, None, 5)
        p.stops.append([up3(q[0], 0, q[1]), .12, None])
    for k, (x, z, long, turn, kind) in enumerate(((2.35, -5.95, 6.0, 0., 'carrot'), (2.45, -7.05, 6.2, .02, 'leek'), (2.25, -8.18, 6.0, -.02, 'cabbage'), (-5.25, -5.95, 2.9, .05, 'flower'), (-5.35, -7.85, 3.1, -.06, 'pumpkin'))):
        things.bed(p, np.array(out((x, z))[0]), long, along + turn, kind, 40 + k)
    # flat stones lead from the door to the gap
    for k in range(7):
        q = out((-2.3 + .12 * np.sin(k * 2.1), -6.35 - .50 * k))[0]
        slab(p['stone'], up3(q[0], things.high(*q) - .03, q[1]), [.92 + .3 * g.random(), .11, .42], along + .10 * g.normal(), ONE * [.82 + .18 * g.random(), 1, 1, 1])
    # beans climb up poles that stand in a row, each alone
    for k in range(9):
        q = out((-1.0 + .78 * k, -8.95 + .10 * (k % 2)))[0]
        y = things.high(*q)
        post(p['pale'], up3(q[0], y - .2, q[1]), up3(q[0] + .05 * g.normal(), y + 1.75 + .3 * g.random(), q[1] + .05 * g.normal()), .020, 70 + k, 4)
        for j in range(3):
            clump(p['@'], plants.WEED, up3(q[0], y + .02 + .52 * j, q[1]), .42, .66, 1.1 * j + k, 2, k * 5 + j, .6)
    # work left lying: a basket half full, a watering can's bucket, the heap of last year's leaves
    q = out((-1.15, -6.5))[0]
    y = things.high(*q)
    basket(p, up3(q[0], y, q[1]), .27, .22, 'turnip', 21, 7, .085)
    q = out((-3.35, -6.9))[0]
    bucket(p, up3(q[0], things.high(*q), q[1]), .16, .28, 9)
    p.stops += [[up3(q[0], 0, q[1]), .18, .35]]
    return bars

"""What stands between the houses: the water's stone channel, walls, fences, gardens, the street, and the ground itself with all that grows on it."""
import numpy as np
from scipy.spatial import Delaunay, cKDTree

import growing
import plan as at
import plants
from craft import basket, firewood, fleece, lid, pumpkin, rope, small, turned
from houses import along, blades, gable, hangs, hood, lantern, stone_channel, up3
from kit import Shape, stone, step, tube, unit
from shapes import ONE, Hood, Pile, beam, beam_box, post, quad, sheet, slab, stack

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
high = lambda x, z: float(at.height([[x, z]])[0])


WATER = Shape()                                                # all water that runs, one skin: look/stream.gdshader wants metres across and along, and as colour shade, depth, white water


def runs(a, b, wide, deep=.26, foam=.05, k0=0.):
    """a strip of water from a down to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    d = b - a
    sd = unit(np.cross(d, [0, 1., 0])) * wide / 2
    n = max(1, int(np.linalg.norm(d) / 1.2))
    t = np.linspace(0, 1, n + 1)
    P = np.stack([[a + d * k + sd * s for s in (-1, 0, 1)] for k in t])
    c = np.tile(np.array([[.9, deep * .5, foam, 0], [.95, deep, foam, 0], [.9, deep * .5, foam, 0]]), (n + 1, 1, 1))
    uv = np.stack([np.tile(np.array([-wide / 2, 0, wide / 2]), (n + 1, 1)), np.repeat((k0 + t * np.linalg.norm(d))[:, None], 3, 1)], 2)
    sheet(WATER, P, np.array([0, 1., 0]), uv=uv, c=c)


def stands(m, r, deep=.5, sides=11):
    """water in something round"""
    a = np.linspace(0, 2 * np.pi, sides + 1)
    e = np.stack([m[0] + r * np.cos(a), 0 * a + m[1], m[2] - r * np.sin(a)], 1)
    for i in range(sides):
        q = np.array([m, e[i], e[i + 1]])
        WATER.tris([q], [q[:, [0, 2]]], [np.array([[.95, deep, .04, 0], [.7, deep * .4, .1, 0], [.7, deep * .4, .1, 0]])])


# ------------------------------------------------------------ in the world's own frame from here on
def cobbles():
    """the street's stones, laid as the camp's road is"""
    import paving
    class Mine:
        road, HALF, FAR, WHEEL, N1, N2, N3, lift, TRACK_HALF, track = at.road, at.HALF, 1, 1.02, at.N1, at.N2, at.N3, staticmethod(at.lift), 1., at.Line(np.array([[-500., -500.], [-499., -500.]]))
        height = staticmethod(lambda q, feet=True: at.height(q))
        seen = staticmethod(lambda p, **_: np.zeros(len(p)))
        banks = staticmethod(lambda p: at.ahead(p) < 14.)          # between the steep banks at the gate the stones at the edge stay flat
    paving.at = Mine
    out, g = [], np.random.default_rng(3)
    end = at.road.s[-1]
    b0, b1 = (float(at.road.at([e])[0][0]) for e in (at._a, at._b))
    part = lambda a, b, n: list(zip(np.linspace(a, b, n + 1)[:-1], np.linspace(a, b, n + 1)[1:]))
    cuts = part(.2, b0 - .1, 4) + part(b1 + .1, end - 3.6, 10)
    for part, (s0, s1) in enumerate(cuts):
        s = Shape()
        town = s0 > b0
        gap = .46 if town else .50
        for i, (q, m) in enumerate(paving.cells(s0 - .5, s1 + .5, gap, 160 + part)):
            if not s0 < m[0] < s1:
                continue
            edge = step(at.HALF - .55, at.HALF + .25, abs(m[1]))
            if g.random() < (.01 + .35 * edge ** 2 if town else .02 + .6 * edge ** 2):
                continue
            c = q.mean(0)
            q = c + (q - c) * (1 - np.minimum(.030 / np.maximum(np.linalg.norm(q - c, axis=1), .1), .4))[:, None]
            w = paving.world(q)
            y = at.height(w, feet=False)
            if Mine.banks([w.mean(0)])[0]:
                y = np.minimum(y, y.min() + .04)
            top = np.stack([w[:, 0], y.mean() + (y - y.mean()) * .8 + .035 + g.normal() * .008, w[:, 1]], 1)
            paving.slab(s, top, top - [0, .10, 0], .035, 700 + i + 1000 * part, .70 + .28 * g.random(), .4 * (g.random() < .12), .4 * edge * (g.random() < .6), np.zeros(len(q)))
        paving.kerb(s, s0, s1, 191 + part)
        out.append(s)
    return out


def channel(p):
    """two waters. One runs from the spring in the yard down beside the street and ends in a basin at the foot of it. The other comes out of the slope
    behind the gardens; a wooden trough on forked poles carries it over the beds and through the wall of the cold house, and from there it falls into the brook"""
    side = -np.sign(at.road.at([at.L['oven']['at']])[1][0])
    s0, s1 = (float(at.road.at([p])[0][0]) for p in ((119.8, 46.7), (141.6, 58.1)))
    ss = np.arange(s0, s1, 1.15)
    q = at.road.point(ss, np.full(len(ss), side * (at.HALF + .42)))
    y = at.height(q) + .02
    for a, b, ya, yb in zip(q[:-1], q[1:], y[:-1], y[1:]):
        stone_channel(p, up3(a[0], ya, a[1]), up3(b[0], yb, b[1]), .30)
        runs(up3(b[0], yb + .015, b[1]), up3(a[0], ya + .015, a[1]), .24)
    e = q[0] + unit(q[0] - q[1]) * .55                                # the basin: round, of one stone
    turned(p['stone'], up3(e[0], y[0], e[1]), [(.62, -.5), (.61, .10), (.57, .16), (.47, .16), (.42, -.06)], 11, 0., False, .015, 8)
    stands(up3(e[0], y[0] + .075, e[1]), .46)
    p.stops.append([up3(e[0], 0, e[1]), .60, y[0] + .16])
    # the spring in the yard: a trough hewn from one stone
    s = at.road.point(np.array([s1 + 1.4]), np.array([side * (at.HALF + .55)]))[0]
    t = at.road.at([s])[0][0]
    d = unit(at.road.point(t + .5) - at.road.point(t - .5))
    f = up3(s[0], high(*s), s[1])
    ax, nx = up3(d[0], 0, d[1]), up3(-d[1], 0, d[0])
    beam_box(p['stone'], f + [0, .22, 0], ax, [0, 1, 0], nx, [1.5, .46, .80])
    p.stops.append([f - ax * .4 + [0, .07, 0], f + ax * .4 + [0, .07, 0], .38])
    beam_box(p['earth:dark'], f + [0, .44, 0], ax, [0, 1, 0], nx, [1.26, .03, .58])
    runs(f - ax * .62 + [0, .465, 0], f + ax * .62 + [0, .465, 0], .56, .45, .0)
    a = f + nx * .62 * np.sign(side) + [0, .86, 0]                     # where it comes from: a wooden spout in a stone
    slab(p['field'], a + nx * .16 * np.sign(side) - [0, .42, 0], [.62, 1.25, .40], -np.arctan2(d[1], d[0]))
    p.stops.append([a + nx * .10 * np.sign(side), .38, None])
    for o, up, size in ((0, 0, [.16, .035]), (-.075, .05, [.03, .10]), (.075, .05, [.03, .10])):
        beam(p['wood'], a + ax * o + [0, up, 0], a - nx * .42 * np.sign(side) + ax * o + [0, up - .03, 0], size[0], size[1])
    q = a - nx * .43 * np.sign(side)
    runs(a + [0, .03, 0], q + [0, .01, 0], .11, .2, .3)
    fall = np.stack([[q + [0, .01, 0] - nx * np.sign(side) * .10 * k ** .5 - [0, .37 * k, 0] + ax * s * (.05 - .015 * k) for s in (-1, 0, 1)] for k in (0, .25, .6, 1.)])
    for s in (-1, 1):
        sheet(WATER, fall + nx * .004 * s, nx * s, uv=np.stack([np.tile([-.05, 0, .05], (4, 1)), np.repeat(np.array([0, .1, .25, .4])[:, None], 3, 1)], 2), c=np.tile([1., .4, .9, 0], (4, 3, 1)))
    # the water over the gardens
    h = at.HOUSES['butcher']
    w = h['inside'][0] / 2 + h['wall']
    o = next(o for o in h['openings'] if o['kind'] == 'water' and o['side'] == 'left')
    end, frm = at.outof(h['at'], h['turn'], [[-w + .1, (o['from'] + o['to']) / 2]])[0], np.array(at.L['trough']['from'])
    y1 = h['high'] + o['low'] + .06
    y0 = y1 + .02 * np.hypot(*(frm - end))
    n = 6
    bars = []
    pt = [frm + (end - frm) * k / n for k in range(n + 1)]
    ys = [y0 + (y1 - y0) * k / n for k in range(n + 1)]
    dr = unit(end - frm)
    sd = up3(-dr[1], 0, dr[0])
    for k in range(n):                                               # hollowed trunks, the end of each lies in the next one
        a, b = up3(pt[k][0], ys[k] + .03, pt[k][1]), up3(pt[k + 1][0], ys[k + 1] + .0, pt[k + 1][1])
        b = b + (b - a) * (.03 if k < n - 1 else 0)
        for o, tip, size in ((0, 0, [.30, .07]), (-.15, 1, [.07, .20]), (.15, 1, [.07, .20])):
            beam(p['wood'], a + sd * o + [0, .08 * tip, 0], b + sd * o + [0, .08 * tip, 0], size[0], size[1])
        runs(a + [0, .10, 0], b + [0, .10, 0], .25, .3, .1, k * 2.)
        bars.append([a, b, .2])
        if k:                                                        # a forked pole under each joint
            y_ = high(*pt[k])
            m = up3(pt[k][0], ys[k] - .20, pt[k][1])
            post(p['bark'], up3(pt[k][0], y_ - .3, pt[k][1]), m, .07, 70 + k, 6)
            for sg in (-1, 1):
                post(p['bark'], m - [0, .06, 0], m + sd * .22 * sg + [0, .30, 0], .045, 80 + k, 5)
    y_ = high(*frm)
    for k, r in enumerate((.86, .80, .74)):                          # the box it comes out of: three rounds of stone and a lid
        g = np.random.default_rng(60 + k)
        lo, hi = y_ - .35 + (y0 + .35 - y_ + .35) * k / 3, y_ - .35 + (y0 + .35 - y_ + .35) * (k + 1) / 3
        for i in range(8):
            an = np.arctan2(-dr[1], -dr[0]) + (i + .5 * (k % 2)) * np.pi / 4
            if k == 2 and abs(np.angle(np.exp(1j * (an - np.arctan2(dr[1], dr[0]))))) < .45:
                continue
            m = np.array(frm) - dr * .55 + np.array([np.cos(an), np.sin(an)]) * r * .8
            slab(p['field'], up3(m[0], (lo + hi) / 2, m[1]), [.36, hi - lo + .02, r * .66], -an, ONE * [.75 + .25 * g.random(), 1, 1, 1])
    m = np.array(frm) - dr * .55
    slab(p['stone'], up3(m[0], y0 + .40, m[1]), [1.5, .13, 1.4], .4)
    p.stops.append([up3(m[0], 0, m[1]), .80, y0 + .46])
    return bars


def rough_stone(s, m, along, wide, size, g, shade_, lean=0.):
    """a stone as it comes out of the field: a block with no corner where it should be. Its underside is left out"""
    e = np.array([[i, j, k] for i in (-.5, .5) for j in (-.5, .5) for k in (-.5, .5)]) + g.uniform(-.13, .13, (8, 3))
    e[:, 0] *= np.where(e[:, 1] > 0, g.uniform(.72, 1.), 1.)        # narrower at the top, on one side more
    e = e * size
    v = m + e[:, :1] * along + e[:, 1:2] * up3(0, 1, 0) + e[:, 2:] * wide + e[:, 1:2] * lean * along
    u0 = g.random(2) * 4
    for f, (a, b), to in (((0, 4, 6, 2), (0, 1), -wide), ((1, 5, 7, 3), (0, 1), wide), ((2, 6, 7, 3), (0, 2), up3(0, 1, 0)), ((0, 1, 3, 2), (2, 1), -along), ((4, 5, 7, 6), (2, 1), along)):
        f = list(f)
        quad(s, v[f], u0 + e[f][:, [a, b]] / 1.3, ONE * [shade_ * (1. if to[1] < .5 else 1.06), 1, 1, 1], to)


def dry_wall(s, line, tall, seed, thick=.44):
    """a wall of field stones without mortar along a line of places: long ones below, small ones above, and on its back a row of flat ones on edge that all lean one way"""
    g = np.random.default_rng(seed)
    c = at.curve(np.array(line, float), .1)
    L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
    pt = lambda x: np.array([np.interp(x, L, c[:, 0]), np.interp(x, L, c[:, 1])])
    body = tall - .17
    high_ = np.array([1.25, 1., .85, .8][:max(2, int(round(body / .17)))])
    high_ *= (body + .08) / high_.sum()
    y0 = -.08
    bars = []
    lay = lambda x, long: (pt(x + long / 2), pt(min(x + long, L[-1])) - pt(x))
    for r, h in enumerate(high_):
        x = .25 * g.random()
        while x < L[-1] - .12:
            long = g.uniform(.26, .58) * (1.15 - .13 * r)
            q, e = lay(x, long)
            e = unit(e)
            d = thick * (1.10 - .10 * r)
            rough_stone(s, up3(q[0], at.height([q], feet=False)[0] + y0 + h * .5, q[1]), up3(e[0], 0, e[1]), up3(-e[1], 0, e[0]), [long * .98, h * 1.10, d + .07 * g.normal()], g, g.uniform(.62, .98))
            x += long
        y0 += h
    x = .05
    while x < L[-1] - .1:
        long, h = g.uniform(.10, .19), g.uniform(.17, .27)
        q, e = lay(x, long)
        e = unit(e)
        rough_stone(s, up3(q[0], at.height([q], feet=False)[0] + y0 + h * .40, q[1]), up3(e[0], 0, e[1]), up3(-e[1], 0, e[0]), [long, h, thick * g.uniform(.78, .98)], g, g.uniform(.66, .96), .42)
        x += long * 1.06
    for a in np.arange(0, L[-1] - .2, 1.6):
        b = min(a + 1.6, L[-1])
        qa, qb = pt(a), pt(b)
        bars.append([up3(qa[0], high(*qa) + tall - .22, qa[1]), up3(qb[0], high(*qb) + tall - .22, qb[1]), .22])
    return bars


def wattle(p, line, tall, seed):
    """a fence woven of twigs, low enough to step over"""
    g = np.random.default_rng(seed)
    c = at.curve(np.array(line, float), .1)
    L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
    pt = lambda x: np.array([np.interp(x, L, c[:, 0]), np.interp(x, L, c[:, 1])])
    xs = np.linspace(0, L[-1], max(2, int(L[-1] / .55)) + 1)
    q = np.array([pt(x) for x in xs])
    y = at.height(q, feet=False)
    n = unit(np.stack([-np.gradient(q[:, 1]), np.gradient(q[:, 0])], 1))
    for i in range(len(xs)):
        post(p['bark'], up3(q[i, 0], y[i] - .2, q[i, 1]), up3(q[i, 0], y[i] + tall - .05, q[i, 1]), .035, int(g.integers(1e6)), 5)
    for r in range(4):                                               # four fat bands that wind round the stakes, first to one side, then to the other
        off = np.array([(-1) ** (i + r) * .05 for i in range(len(xs))])
        path = np.stack([q[:, 0] + n[:, 0] * off, y + .08 + (r + .5) * (tall - .08) / 4, q[:, 1] + n[:, 1] * off], 1)
        tube(p['bark'], path, np.full(len(path), tall / 9.), 5, 2., plain, .08, int(g.integers(1e6)))
    return [[up3(a[0], ya + tall - .08, a[1]), up3(b[0], yb + tall - .08, b[1]), .08] for a, b, ya, yb in zip(q[:-1:2], q[2::2] if len(q) % 2 else np.concatenate([q[2::2], q[-1:]]), y[:-1:2], y[2::2] if len(q) % 2 else np.concatenate([y[2::2], y[-1:]]))]


BEDS = 'pumpkin', 'carrot', 'cabbage', 'leek', 'flower', 'bean'      # in the order of layout.json


DUG = []                                                       # every bed there is, for the grass: x, z, how long, turned how far


def bed(p, m, long, t, kind, seed):
    """a long heap of dark earth and what grows on it"""
    DUG.append((float(m[0]), float(m[1]), long, t))
    g = np.random.default_rng(seed + 200)
    d = np.array([np.cos(t), np.sin(t)])
    e = np.array([-d[1], d[0]])
    x = np.linspace(-long / 2 - .1, long / 2 + .1, int(long / .5) + 2)
    P = []
    for i, a in enumerate(x):
        end = min(1., (min(i, len(x) - 1 - i) + .25) / 1.)
        row = []
        for b, up in ((-.56, -.10), (-.40, .10), (-.14, .20), (.14, .20), (.40, .10), (.56, -.10)):
            q = m + d * (a + .05 * g.normal()) + e * b * (.8 + .2 * end + .06 * g.normal())
            row.append(up3(q[0], high(*q) + (up * (.9 + .25 * g.random()) if up > 0 else up) * end, q[1]))
        P.append(row)
    sheet(p['earth:dark'], np.array(P), np.array([0, 1., 0]))
    n = max(1, int(round(long / 3.)))
    for i in range(n):                                               # in pieces, each lies as the ground does there
        a, b = (m + d * long * (k / n - .5) for k in (i, i + 1))
        p.stops.append([up3(a[0], high(*a) - .14, a[1]), up3(b[0], high(*b) - .14, b[1]), .34])
    place = lambda a, b: (lambda q: up3(q[0], high(*q) + .17 - .5 * abs(b) ** 2, q[1]))(m + d * a + e * b)
    row = lambda gap: np.arange(-long / 2 + gap * .5, long / 2 - gap * .2, gap)
    if kind == 'cabbage':
        for i, a in enumerate(row(.60)):
            if g.random() < .10:                                       # this one is in a soup already
                continue
            plants.cabbage(p, place(a, .10 * (-1) ** i) + [0, .07, 0], .19 + .06 * g.random(), seed * 50 + i)
    elif kind == 'leek':
        for i, a in enumerate(row(.34)):
            plants.clump(p['@'], plants.LEEK, place(a, .10 * (-1) ** i), .42, .52 + .12 * g.random(), g.random() * 3, 2, seed * 50 + i, .5, .92)
    elif kind == 'carrot':
        for i, a in enumerate(row(.30)):
            plants.clump(p['@'], plants.CARROT, place(a, .16 * (-1) ** i), .52, .40 + .1 * g.random(), g.random() * 3, 2, seed * 50 + i, .45, .9)
            if i % 3 == 0:                                            # its shoulders look out of the earth
                turned(p['plaster:pumpkin'], place(a + .1, .16 * (-1) ** i) - [0, .05, 0], [(.035, 0), (.042, .07), (.020, .10)], 6)
    elif kind == 'pumpkin':
        for i, a in enumerate(row(.55)):
            plants.clump(p['@'], plants.PUMPKIN, place(a, .22 * (-1) ** i), .95, .46 + .14 * g.random(), g.random() * 3, 2, seed * 50 + i, .36, .72)
        for i, a in enumerate(row(1.35)):
            pumpkin(p, place(a, .34 * (-1) ** (i // 2)) - [0, .06, 0], .17 + .16 * g.random(), seed * 50 + i)
    elif kind == 'bean':                                              # up on sticks that lean together in threes like tents
        for i, a in enumerate(row(.95)):
            top = place(a, 0) + [0, 1.75, 0]
            for k in range(3):
                b = 2.094 * k + i
                post(p['pale'], place(a + .30 * np.cos(b), .30 * np.sin(b)) - [0, .1, 0], top + [.02 * np.cos(b), -.03 * k, .02 * np.sin(b)], .013, i * 3 + k, 4)
            plants.clump(p['@'], plants.BUSH, place(a, 0), .66, 1.62, i, 3, seed * 50 + i, .5, .95, .5)
    else:
        what = [plants.LAVENDER] if kind == 'lavender' else [plants.POPPY, plants.DAISY]
        for i, a in enumerate(row(.36)):
            plants.clump(p['@'], what[i % len(what)], place(a, .14 * (-1) ** i), .72, .46 + .12 * g.random(), g.random() * 3, 2, seed * 50 + i, .45)


def gardens(p):
    """the kitchen garden behind the grocery, the field between lane and brook, and what each house grows for itself"""
    bars, g = [], np.random.default_rng(12)
    for i, (tall, *line) in enumerate(at.L['fences']):
        bars += wattle(p, line, tall, i + 1)
    for k, (x, z, long, t) in enumerate(at.L['beds']):
        bed(p, np.array([x, z]), long, t, BEDS[k], k)
    return bars


def risers(p):
    """the stepped passage and the lane's first metres: flat stones as treads. And the stone at the brook where water is fetched"""
    o = at.L['dip']
    slab(p['stone'], up3(o['at'][0], o['high'] - .05, o['at'][1]), [1.05, .16, .90], np.radians(o['turn']))
    for i, (x, z, r) in enumerate(at.FORD):                          # and those one crosses the brook on, up at the hill path
        turned(p['stone'], up3(x, 0, z), [(r * 1.05, at.WET - .7), (r, at.FORD_HIGH - .05), (r * .88, at.FORD_HIGH)], 9, i * .7, True, .06, 40 + i)
    s = np.arange(.3, at.steps.s[-1] - .2, .62)
    g = np.random.default_rng(9)
    for x in s:
        q = at.steps.point(x, g.normal() * .04)
        d = unit(at.steps.point(x + .3) - at.steps.point(x - .3))
        slab(p['stone'], up3(q[0], high(*q) - .03, q[1]), [.56, .16, 1.45 + .15 * g.random()], -np.arctan2(d[1], d[0]) + g.normal() * .04, ONE * [.75 + .25 * g.random(), 1, 1, 1])


FINE = 24.                                                     # so many metres past where feet end the ground is made of small pieces, then of big ones


def _far_road():
    return at.Line(at.curve(np.array(at.L['road_far'], float), 1.))


def _trod(q, rag=0.):
    """how trodden the earth is"""
    import bridge_ravine
    import bridge_roofed
    w = lambda line, a, b: 1 - step(a, b, np.abs(line.at(q)[1]) + rag)
    works = np.minimum(bridge_roofed.trod(*at.on_bridge(q)), bridge_ravine.trod(*bridge_ravine.own(q)))      # under the bridge and in the masons' yard
    return np.maximum.reduce([w(at.road, at.HALF - .1, at.HALF + 1.2), w(at.lane, .7, 1.5), w(at.steps, .6, 1.3), w(at.hill, .45, 1.1), w(_far_road(), 1.3, 2.3), 1 - step(-.15, .55, works + .5 * rag)]
                             + [1 - step(-2.0, -.1, at.box(q, f['at'], np.array(f['half']), f['turn']) + 2.6 * rag) for f in at.L['places'] if f['name'] not in ('green', 'lookout')]
                             + [1 - step(-.3, .8, at.box(at.into(at.HOUSES[n]['at'], at.HOUSES[n]['turn'], q), (x, z), (a, b), 0) + 1.4 * rag) for n, x, z, a, b in at.L['trodden']]
                             + [1 - step(.3, 1.4, at.of_house(q, h) + rag) for h in at.L['houses']])


def ground():
    """the earth: fine where one walks. Corner colour: shade, trodden earth, moss"""
    g = np.random.default_rng(2)
    def net(d, x0, x1, z0, z1):
        n = np.stack(np.meshgrid(np.arange(x0, x1, d), np.arange(z0, z1, d)), 2).reshape(-1, 2)
        return n + g.random(n.shape) * d * .55
    q = net(.6, at.LOW[0], at.TOP[0], at.LOW[1], at.TOP[1])
    lim = at.bounds(q)
    ways = np.min([np.abs(l.at(q)[1]) for l in (at.road, at.lane, at.steps, at.hill)] + [at.of_house(q, h) for h in at.L['houses']] + [np.abs(at.water(q)) - .5], 0)
    mid, far = net(1.15, at.LOW[0], at.TOP[0], at.LOW[1], at.TOP[1]), net(1.9, at.X0, at.X1, at.Z0, at.Z1)
    lm, lf = at.bounds(mid), at.bounds(far)
    q = q[(lim < 1.8) & (ways < 2.6)]
    q = np.concatenate([q, mid[(lm < 2.6) & (cKDTree(q).query(mid)[0] > .75)]])
    q = np.concatenate([q, far[(lf >= 2.2) & (lf < at_edge(far)) & (cKDTree(q).query(far)[0] > 1.1)]])
    more = []
    for line, half in ((at.road, at.HALF), (at.lane, at.L['lane']['wide'] / 2), (at.hill, at.L['hill']['wide'] / 2)):
        s = np.arange(0, line.s[-1], .6)
        more += [line.point(s, np.full(len(s), b)) for b in (-half - .9, -half - .15, -half * .5, half * .5, half + .15, half + .9)]
    s = np.arange(0, at.brook.s[-1], .7)
    more += [at.brook.point(s, b * at.brook_half(s) / 1.1) for b in (-2.2, -1.5, -1.0, -.4, .4, 1.0, 1.5, 2.2)]
    s = np.arange(0, at.ravine.s[-1], 1.2)
    half = at.L['ravine']['half']
    more += [at.ravine.point(s, np.full(len(s), b * k)) for b in (-1, 1) for k in (half - 1., half + .6, half + 2.2, half + 3.6, half + 4.8, half + 6.2)]
    for h in at.L['houses']:
        o = np.array(h['inside']) / 2 + h['wall'] + .35
        e = np.concatenate([[[x, z] for x in np.linspace(-o[0], o[0], 12) for z in (-o[1], o[1])], [[x, z] for x in (-o[0], o[0]) for z in np.linspace(-o[1], o[1], 10)]])
        more += [at.outof(h['at'], h['turn'], e), at.outof(h['at'], h['turn'], e * (1 + 1.1 / o))]
    more = np.concatenate(more)
    more = more[(more[:, 0] > at.X0) & (more[:, 0] < at.X1) & (more[:, 1] > at.Z0) & (more[:, 1] < at.Z1) & (at.bounds(more) < at_edge(more) - 1.)]
    q = np.concatenate([more, q[cKDTree(more).query(q)[0] > .3]])
    edge = at.EDGE
    q = q[(at.ahead(q) > at.SEAM + .25) & (q[:, 0] > 9) | (q[:, 0] > 41)]
    q = np.concatenate([edge[:, [0, 2]], q[cKDTree(edge[:, [0, 2]]).query(q)[0] > .3]])
    y = np.concatenate([edge[:, 1], at.height(q[len(edge):], feet=False)])
    for h in at.L['houses']:                                          # nothing of the earth looks through a floor
        if h['open']:
            y = np.where(at.of_house(q, h) < .05, np.minimum(y, h['high'] - .12), y)
    v, t = _skin(q, y, 6.)
    c = q[t].mean(1)
    t = t[(at.ahead(c) > at.SEAM) | (c[:, 0] > 41)]
    rag = .8 * (at.N1.fbm(at.lift(q, 5.), .8, 3) - .5) + .3 * (at.N2.fbm(at.lift(q, 5.), 2.4, 2) - .5)
    wet = 1 - step(.1, .9, at.water(q) + rag)
    s = Shape()
    s.mesh(v, t, np.stack([q[:, 1], q[:, 0] + y], 1) / 2., _wears(q, y, np.maximum(_trod(q, rag), wet), rag))
    return s


# (the picture lies on the ground along z and along x plus the height, so that no slope pulls it long)
def steep(q):
    e = .35
    f = lambda a, b: at.height(q + [a, b], feet=False)
    return np.hypot(f(e, 0) - f(-e, 0), f(0, e) - f(0, -e)) / (2 * e)


def _wears(q, y, trod, rag):
    """the corner colours of the meadow: light and dark patches, bare earth where it is trodden or steep, moss under the trees and along the water"""
    n = lambda k, scale, many: at.N1.fbm(at.lift(q, k), scale, many) - .5
    light = np.clip(.90 + .62 * n(41., .055, 3) + .30 * n(43., .5, 2), .66, 1.)
    slope = steep(q)
    fell = step(.75, 1.25, slope + .5 * rag)
    thin = np.clip(.16 + 1.5 * n(47., .16, 3), 0, .40)                # here and there the earth looks through
    wood = (1 - step(5., 24., at.ahead(q))) * (q[:, 0] < 60)            # where our land begins it is still the floor of the wood
    thin = np.maximum(thin, wood * np.clip(.62 + 1.6 * n(48., .22, 3), 0, .95))
    d, i = cKDTree(TRUNKS[:, :2]).query(q)
    under = 1 - step(.5, 2.6, d / TRUNKS[i, 2] + 1.6 * rag)
    damp = (1 - step(.4, 2.4, at.water(q) + 1.2 * rag)) * .8
    moss = np.maximum.reduce([under * .9, damp, np.clip(1.9 * n(53., .10, 3) - .05, 0, .62)]) * (1 - .8 * trod) * (1 - fell)
    return np.stack([light, np.maximum.reduce([trod, fell, thin]), moss, 0 * y], 1)


TRUNKS = np.array([[t[1], t[3], t[5]] for t in at.TREES])


def tufts():
    """tall grass where nobody mows and nobody walks: at walls, fences, trunks and in clumps on the meadow. Every tuft is a few blades that lean outwards"""
    g = np.random.default_rng(77)
    n = 26000
    q = np.stack([g.uniform(40, at.TOP[0], n), g.uniform(at.LOW[1], at.TOP[1], n)], 1)
    q = q[at.bounds(q) < 9.]
    rag = .8 * (at.N1.fbm(at.lift(q, 5.), .8, 3) - .5)
    lines = [np.array(l[1:], float) for l in at.L['fences'] + at.L['walls']]
    pts = np.concatenate([np.concatenate([a + (b - a) * np.linspace(0, 1, max(int(np.hypot(*(b - a)) / .4), 2))[:, None] for a, b in zip(l, l[1:])]) for l in lines])
    edge = np.min([cKDTree(pts).query(q)[0] - .1] + [np.abs(cKDTree(TRUNKS[:, :2]).query(q)[0] - .75)] + [at.of_house(q, h) - .25 for h in at.L['houses']], 0)
    near = 1 - step(.15, .75, edge)
    clump = step(.53, .66, at.N2.fbm(at.lift(q, 71.), .14, 3))
    how = np.maximum(near, clump * .75 + .035)
    how *= step(.45, .1, _trod(q, rag)) * step(.3, .9, at.water(q)) * step(1.3, .8, steep(q)) * (np.abs(at.ravine.at(q)[1]) > at.L['ravine']['half'] + 2.)
    for h in at.L['houses']:
        how *= at.of_house(q, h) > .16
        own = at.into(h['at'], h['turn'], q)
        for st in at.HOUSES[h['name']].get('steps', ()):              # paving, steps and porches: nothing grows out of a stone
            x0, x1 = sorted((st[0], st[2]))
            z0, z1 = sorted((st[1], st[3]))
            how *= ~((own[:, 0] > x0 - .06) & (own[:, 0] < x1 + .06) & (own[:, 1] > z0 - .06) & (own[:, 1] < z1 + .06))
    for b in at.L['beds']:
        how *= np.hypot(*(q - np.array(b[:2])).T) > b[2] / 2 + .2
    ok = (g.random(len(q)) < how) & (np.hypot(*(q - at.L['oven']['at']).T) > at.L['oven']['r'] + 1.4)
    q, near = q[ok], near[ok]
    y = at.height(q, feet=False)
    s = {k: Shape() for k in ('grass', 'straw')}
    for (x, z), h, nr in zip(q, y, near):
        dry = g.random() < .34
        many = (4 if g.random() < .6 else 5) if dry else 6 + int(3 * g.random())
        tall = (.20 + .22 * g.random() ** 1.5) * (1 + .7 * nr * g.random()) * (1.15 if dry else 1.25)
        a0 = g.random() * 6.283
        p, u, c = [], [], []
        for k in range(many):
            a = a0 + k * 6.283 / many + g.normal() * .3
            o = np.array([np.cos(a), 0, np.sin(a)])
            w = np.array([-o[2], 0, o[0]]) * (.022 + .016 * g.random())
            foot = np.array([x, h - .04, z]) + o * (.04 if dry else .03 + .11 * g.random())
            tip = foot + o * tall * (.25 + .5 * g.random()) + [0, tall * (.75 + .4 * g.random()), 0]
            p += [foot - w, foot + w, tip]
            v0 = g.random()
            u += [[v0, 0], [v0 + .04, 0], [v0 + .02, -tall / 2]]
            c += [[.55, 0, 0, 0], [.55, 0, 0, 0], [1., 1., 0, 0]]
        s['straw' if dry else 'grass'].mesh(np.array(p), np.arange(len(p)).reshape(-1, 3), np.array(u), np.array(c))
    print('tufts', len(q))
    return s


def frond(s, m, out, long, seed):
    """one leaf of a fern: it rises, bends over and looks to the ground"""
    g = np.random.default_rng(seed)
    b = plants.FERN[seed % 2]
    k = np.array([0, .45, .8, 1.])
    line = m + out * (k * long)[:, None] + np.array([0, 1., 0]) * (long * np.array([0, .42, .46, .30]))[:, None]
    sd = np.array([-out[2], 0, out[0]]) * (.13 + .03 * g.random()) * long
    x = b[0] + (b[2] - b[0]) * (.02 + .96 * k)
    v = np.concatenate([[q - sd, q + sd] for q in line])
    u = np.concatenate([[[a / plants.W, b[1] / plants.H], [a / plants.W, b[3] / plants.H]] for a in x])
    c = np.concatenate([np.tile([f, .5 * q, 0, 0], (2, 1)) for f, q in zip((.42, .72, .92, 1.), k)])
    s.mesh(v, np.concatenate([[[2 * i, 2 * i + 1, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 2]] for i in range(3)]), u, c)


def wild(out, crowns):
    """ferns under the trees, bushes at the edges, flowers on the meadow and green along the water: what nobody planted"""
    g, s = np.random.default_rng(303), Shape()
    ways = lambda q: np.min([np.abs(at.road.at(q)[1]) - at.HALF, np.abs(at.lane.at(q)[1]) - .95, np.abs(at.steps.at(q)[1]) - .85, np.abs(at.hill.at(q)[1]) - .75], 0)
    from fields import bare
    free = lambda q, d: (bare(q) < .35) & (ways(q) > d) & (np.min([at.of_house(q, h) for h in at.L['houses']], 0) > d + .1) & (_trod(q) < .3) & (at.bounds(q) < 12.) & (np.min([at.box(q, b[:2], (b[2] / 2 + .3, .75), np.degrees(-b[3])) for b in at.L['beds']], 0) > d)
    y = lambda q: at.height(q, feet=False)
    # ferns
    q = []
    for x, z, r in TRUNKS:
        for k in range(int(g.integers(1, 5))):
            a, d = g.random() * 6.28, .75 * r + .35 + .9 * g.random() ** 2
            q.append([x + d * np.cos(a), z + d * np.sin(a)])
    q = np.array(q)
    q = q[free(q, .25) & (at.water(q) > .4)]
    q = q[(q[:, 0] < 70) | (g.random(len(q)) < .45)]                    # the wood is full of them, the open land is not
    for i, ((x, z), h) in enumerate(zip(q, y(q))):
        n, a0, big = int(g.integers(5, 8)), g.random() * 6.28, .55 + .40 * g.random()
        for k in range(n):
            a = a0 + 6.283 * k / n + .3 * g.normal()
            frond(s, up3(x, h - .03, z), up3(np.cos(a), 0, np.sin(a)), big * (.8 + .35 * g.random()), 10 * i + k)
    ferns = len(q)
    # bushes: at fences and walls, behind houses and where the wood begins
    lines = [np.array(l[1:], float) for l in at.L['fences'] + at.L['walls']]
    pts = np.concatenate([np.concatenate([a + (b - a) * np.linspace(0, 1, max(int(np.hypot(*(b - a)) / 1.3), 2))[:, None] for a, b in zip(l, l[1:])]) for l in lines])
    q = pts + g.normal(size=pts.shape) * .25 + .55 * unit(g.normal(size=pts.shape))
    q = np.concatenate([q[g.random(len(q)) < .30], np.stack([g.uniform(40, at.TOP[0], 330), g.uniform(at.LOW[1], at.TOP[1], 330)], 1)])
    far = at.bounds(q)
    q = q[free(q, .55) & (at.water(q) > .9) & (np.arange(len(q)) < len(pts) * .30 + 0 * far) | free(q, 1.5) & (at.water(q) > 1.) & (far > .5) & (far < 6)]
    keep = []
    for m in q:                                                      # none of them in another
        if all(np.hypot(*(m - k)) > 1.3 for k in keep):
            keep.append(m)
    q = np.array(keep)
    for (x, z), h in zip(q, y(q)):
        leaves = growing.shape('bush%d' % g.integers(3))['leaves']
        a, big = g.random() * 6.28, .8 + .5 * g.random()
        v = leaves[0] @ (np.array([[np.cos(a), 0, -np.sin(a)], [0, 1, 0], [np.sin(a), 0, np.cos(a)]]) * big) + up3(x, h - .10, z)
        crowns.append((v, leaves[2], leaves[3] * [g.uniform(.82, 1.05), 1, 1, 1], leaves[4]))
    bushes = len(q)
    # flowers in swathes, each swathe of one kind
    q = np.stack([g.uniform(42, at.TOP[0], 5200), g.uniform(at.LOW[1], at.TOP[1], 5200)], 1)
    n = at.N1.fbm(at.lift(q, 91.), .13, 3)
    q = q[(g.random(len(q)) < step(.50, .62, n) * .75) & free(q, .30) & (at.water(q) > .8) & (steep(q) < .8)]
    kind = at.N2.fbm(at.lift(q, 95.), .05, 2)
    for i, ((x, z), h, k) in enumerate(zip(q, y(q), kind)):
        plants.clump(s, plants.POPPY if k > .52 else plants.DAISY, up3(x, h - .02, z), .55, .26 + .12 * g.random(), g.random() * 3, 2, 2000 + i, .66, 1.)
    flowers = len(q)
    # along the brook
    a = np.arange(1., at.brook.s[-1] - 1, .42)
    q = np.concatenate([at.brook.point(a + .3 * g.random(len(a)), sg * (at.brook_half(a) + .20 + .75 * g.random(len(a)))) for sg in (-1, 1)])
    q = q[(g.random(len(q)) < .62) & free(q, .2) & (np.hypot(*(q - at.L['dip']['at']).T) > 1.2)]
    for i, ((x, z), h) in enumerate(zip(q, y(q))):
        k = g.random()
        plants.clump(s, plants.WEED if k < .4 else plants.FLAT if k < .8 else plants.CARROT, up3(x, h - .03, z), .75, .42 + .22 * g.random(), g.random() * 3, 2, 4000 + i, .40, .85)
    print('ferns %d, bushes %d, flowers %d, bank %d' % (ferns, bushes, flowers, len(q)))
    out.append(('', s.v, s.u, s.c))


def at_edge(q):
    """the wood in the west and the ravine in the east are fine a little further out"""
    q = np.atleast_2d(q)
    return FINE + 12. * (q[:, 0] > 171)


def _skin(q, y, most):
    t = Delaunay(q).simplices
    v = np.stack([q[:, 0], y, q[:, 1]], 1)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    t = np.where((n[:, 1] < 0)[:, None], t[:, ::-1], t)
    return v, t[np.linalg.norm(q[t] - np.roll(q[t], 1, 1), axis=2).max(1) < most]


def cliffs(s):
    """the walls of the ravine: beds of rock that lie on each other a little askew, each of blocks that broke off at different places. The beds go on on the other side"""
    g = np.random.default_rng(61)
    R, half, floor = at.ravine, at.L['ravine']['half'], at.L['ravine']['floor']
    S, O = np.arange(0, R.s[-1], .8), np.arange(half - 2.5, half + 9., .1)
    beds = np.array([-.04, .15, .31, .52, .66, .85, 1.])
    tone = [.62, .80, .68, .92, .74, .98]
    mid = np.interp(70., R.point(R.s, 0 * R.s)[:, 1] if R.point(R.s[-1:], [0.])[0, 1] > R.point([0.], [0.])[0, 1] else -R.point(R.s, 0 * R.s)[:, 1], R.s)
    for b in (-1, 1):
        H = at.height(np.concatenate([R.point(S, np.full(len(S), b * o)) for o in O]), feet=False).reshape(len(O), -1)
        H = np.maximum.accumulate(H, 0)
        top = H[np.searchsorted(O, half + 4.6)] - .62
        out = lambda x, y: np.interp(y, H[:, min(int(round(x / .8)), len(S) - 1)] + 1e-4 * np.arange(len(O)), O)      # how far from the middle the ground is so high
        bed = lambda k, x: floor + (np.interp(x, S, top) - floor) * beds[k] + .30 * np.sin(x / 8.5 + .7 * k) + .16 * np.sin(x / 3.1 + 2.1 * k)
        for k in range(len(beds) - 1):
            x = -g.random() * 2
            while x < R.s[-1] - 3:
                long = (1.1 + 2.6 * g.random()) * (1 + .022 * max(abs(x - mid) - 25, 0))
                x0, x1 = max(x, 0), x + long
                x += long
                m = (x0 + x1) / 2
                y0, y1 = bed(k, m) - .25, bed(k + 1, m) + g.normal() * .15
                f = min(out(x0, y0 + .25), out(x1, y0 + .25), out(m, y0 + .25)) - .10 - .42 * g.random()      # so far it stands out
                r = max(out(x0, y1), out(x1, y1)) + .5
                a0, a1 = g.normal(size=2) * .20
                q = R.point([x0 - .04, x1 + .04, x1 + .04, x0 - .04], b * np.array([f + a0, f + a1, r, r]))
                t = R.point([x0 + .05, x1 - .05, x1 - .05, x0 + .05], b * np.array([f + a0 + .10, f + a1 + .10, r, r]))
                lo = np.stack([q[:, 0], np.full(4, y0), q[:, 1]], 1)
                hi = np.stack([t[:, 0], y1 + g.normal(size=4) * .05, t[:, 1]], 1)
                c = ONE * [tone[k] * g.uniform(.86, 1.08), 1, 1, 1]
                c[1:3] = 0, .25 * g.random()
                in_ = np.append(R.point([m], [0.])[0], y0)[[0, 2, 1]]
                w, u = np.linalg.norm(q[1] - q[0]) / 2., g.random(2)
                for i, j in ((0, 1), (1, 2), (3, 0)):
                    n = unit(np.cross(hi[i] - lo[i], lo[j] - lo[i]))
                    n = n * np.sign((n * ((lo[i] + lo[j]) / 2 - lo.mean(0))).sum() or 1)
                    l = np.linalg.norm(lo[j] - lo[i]) / 2.
                    quad(s, [lo[i], lo[j], hi[j], hi[i]], np.array([[0, 0], [l, 0], [l, (y1 - y0) / 2.], [0, (y1 - y0) / 2.]]) + u, c, n)
                quad(s, list(hi), np.array([[0, 0], [w, 0], [w, .5], [0, .5]]) + u, c, [0, 1, 0])


def hills():
    """the land nobody comes to yet, in big pieces: it begins under the edge of the fine ground"""
    g = np.random.default_rng(5)
    n = np.stack(np.meshgrid(np.arange(-70, 340, 6.5), np.arange(-160, 270, 6.5)), 2).reshape(-1, 2)
    n = n + g.random(n.shape) * 3.6
    lim = at.bounds(n)
    r = np.hypot(n[:, 0] - 103, n[:, 1] - 56)
    n = n[(lim > at_edge(n) - 6) & (r < 222) & ((r < 120) | (g.random(len(n)) < .6))]
    s = np.arange(0, 1, .008)
    f = _far_road()
    s = np.arange(0, f.s[-1], 2.4)
    way = np.concatenate([f.point(s, np.full(len(s), b)) for b in (-3.4, -1.5, 1.5, 3.4)])
    way = way[at.bounds(way) > at_edge(way) - 6]
    s = np.arange(0, at.ravine.s[-1], 1.5)                             # the rim of the ravine is a clean line, also over there
    rim = np.concatenate([at.ravine.point(s, np.full(len(s), b * (at.L['ravine']['half'] + k))) for b in (-1, 1) for k in (-1., .6, 2.2, 3.6, 4.8, 6.5)])
    rim = rim[at.bounds(rim) > at_edge(rim) - 6]
    way = np.concatenate([way, rim[cKDTree(way).query(rim)[0] > .9]])
    q = np.concatenate([way, n[cKDTree(way).query(n)[0] > 3.]])
    q = q[(at.camp.bounds(q) > 20) | (at.ahead(q) > 14) | (q[:, 0] > 41)]
    lim = at.bounds(q)
    y = at.height(q, feet=False) - .7 * step(at_edge(q) + 2, at_edge(q) - 5, lim)
    v, t = _skin(q, y, 26.)
    m = q[t].mean(1)
    t = t[at.bounds(m) > at_edge(m) - 6.5]
    d = np.abs(f.at(q)[1])
    s = Shape()
    s.mesh(v, t, np.stack([q[:, 1], q[:, 0] + y], 1) / 2., _wears(q, y, (1 - step(1.4, 2.4, d)) * (f.at(q)[0] > .1), 0 * y))
    return s


FLOWS = 1 if at.brook.point(at.brook.s[-1])[1] > at.brook.point(0.)[1] else -1      # from the hill in the north down into the wood


def brook_skin():
    s = WATER
    x = np.arange(0, at.brook.s[-1], .8)
    B = np.array([-1.9, -1.2, -.6, 0., .6, 1.2, 1.9])
    q = np.stack([at.brook.point(x, b * at.brook_half(x) / 1.1) for b in B], 1)
    P = np.stack([q[..., 0], np.full(q.shape[:2], at.WET), q[..., 1]], 2)
    deep = np.clip(-at.water(q.reshape(-1, 2)) * .62, 0, .62).reshape(q.shape[:2])
    foam = np.max([1 - step(.5, 1.5, np.hypot(q[..., 0] - f[0], q[..., 1] - f[1])) for f in at.FORD], 0) * .8      # it breaks on the stones one crosses on
    uv = np.stack([B * at.brook_half(x)[:, None] / 1.1, np.repeat(-x[:, None] if FLOWS < 0 else x[:, None], len(B), 1)], 2)
    sheet(s, P, np.array([0, 1., 0]), uv=uv, c=np.stack([0 * deep + .95, deep, foam, 0 * deep], 2))      # as look/stream.gdshader wants it: shade, depth, white water
    return s


def yard_things(p):
    """a few lanterns where no house gives light, and blocks to sit on"""
    (x0, z0, turn, tall), (x1, z1, *_) = at.L['view']                 # the bench on the hill: a thick plank on two stones, one looks over the whole village
    a, b = np.array([x0, z0]), np.array([x1, z1])
    m, e = (a + b) / 2, unit(b - a)
    y = high(*m)
    slab(p['wood'], up3(m[0], y + tall - .05, m[1]), [2.3, .10, .44], np.radians(turn))
    for k in (-.72, .72):
        slab(p['field'], up3(m[0] + e[0] * k, y + tall / 2 - .15, m[1] + e[1] * k), [.36, tall + .1, .38], np.radians(turn))
    p.stops.append([up3(*(m - e * .9)[[0]], y + tall - .22, (m - e * .9)[1]), up3((m + e * .9)[0], y + tall - .22, (m + e * .9)[1]), .24])
    for i in (3,):                                                   # the other seats belong to the oven and to the sleeper's bench
        x, z, turn, tall = at.L['seats'][i]
        y = high(x, z)
        turned(p['bark'], up3(x, y, z), [(.27, -.1), (.24, .1), (.24, tall)], 9, 0., False, .05, 90 + i)
        lid(p['end'], up3(x, y, z), .235, tall - .005, 9)
        p.stops.append([up3(x, 0, z), .24, y + tall])
    for x, z in at.L['lamps']:
        y = high(x, z)
        p.stops.append([up3(x, 0, z), .10, None])
        post(p['bark'], up3(x, y - .3, z), up3(x + .04, y + 2.45, z), .07, int(x), 6)
        beam(p['bark'], up3(x + .04, y + 2.4, z), up3(x + .42, y + 2.52, z), .06)
        lantern(p, up3(x + .40, y + 2.44, z), .85)

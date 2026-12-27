"""What stands between the houses: the roofed bridge, the bread oven, the water's stone channel, walls, fences, gardens, lines with hoods on them."""
import numpy as np
from scipy.spatial import Delaunay, cKDTree

import plan as at
from houses import along, gable, hangs, lantern, stone_channel, up3
from kit import Shape, stone, step, tube, unit
from shapes import ONE, Hood, Pile, beam, beam_box, post, quad, sheet, slab, stack

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
high = lambda x, z: float(at.height([[x, z]])[0])


def bridge():
    """in its own frame: x along it from the camp's side, z to the right. Its sides are closed boards, so no rail crosses a post"""
    p, n, W = Pile(), at.BR_LONG, at.BR['wide'] / 2
    y = lambda x: float(at.deck(np.array([x]))[0])
    k = int(n / .24)
    for i in range(k):                                               # planks across
        x = (i + .5) * n / k
        slope = np.arctan2(y(x + .1) - y(x - .1), .2)
        slab(p['wood'], up3(x, y(x) - .045 + .008 * ((i * 5) % 3), 0), [n / k - .02, .09, 2 * W + .24], 0., ONE * [.82 + .06 * ((i * 7) % 4), 1, 1, 1], tip=slope)
    for s in (-1, 1):
        for a, b in zip(np.linspace(0, n, 7)[:-1], np.linspace(0, n, 7)[1:]):      # the beams under them
            beam(p['beam'], up3(a, y(a) - .20, s * W * .8), up3(b, y(b) - .20, s * W * .8), .22, .22)
        for x in (.1, n / 3, 2 * n / 3, n - .1):                     # piles in the water, and on them the posts of the roof
            post(p['beam'], up3(x, -1.2, s * (W + .02)), up3(x, y(x) - .1, s * (W + .02)), .15, int(x * 10) + 3)
            beam(p['beam'], up3(x, y(x) - .1, s * (W + .02)), up3(x, 3.72 - .10 * abs(x - n / 2), s * (W + .10)), .15)
        for i in range(int(n / .22)):                                # boards side by side, up to the hip
            x = (i + .5) * n / int(n / .22)
            slab(p['wood'], up3(x, y(x) + .44 + .02 * ((i * 3) % 4), s * W), [.21, .98, .05], 0., ONE * [.8 + .06 * ((i * 5) % 4), 1, 1, 1])
    f = along(n / 2, W, 3.42, 3.42, 5.25, .58, .58, .62, .28, (), 0., 1.22, .35)
    def P(u, v):
        a, b, c = f(u, v)
        return a + n / 2, b, c
    r = Hood(P, 19, 15, .30, .06, 51)
    r.put(p['straw']), r.hem(p['straw'], .13), r.hem(p['straw'], .13, True)
    lantern(p, up3(n * .5, 4.55, 0), 1.15)
    hangs(p, r)
    m = np.eye(4)
    m[:3, 0], m[:3, 2], m[:3, 3] = [at.BR_DIR[0], 0, at.BR_DIR[1]], [at.BR_SIDE[0], 0, at.BR_SIDE[1]], [at._a[0], 0, at._a[1]]
    return p, m


def oven():
    """the village's one bread oven, warm day and night, with a bench round it and a hood of straw over it"""
    p, r = Pile(), at.L['oven']['r']
    an = np.linspace(0, 2 * np.pi, 19)
    ring = lambda q, y: [[q * np.sin(a), y, q * np.cos(a)] for a in an]
    P = np.array([ring(r * 1.02, -.5), ring(r, .82), ring(r - .22, .86)])
    sheet(p['field'], P, P * [1, 0, 1] + [0, .3, 0])
    dome = [(r - .18, .84), (r - .14, 1.10), (r - .22, 1.45), (r - .45, 1.78), (r - .82, 2.02), (r - 1.2, 2.12), (.12, 2.14)]
    tube(p['plaster'], [up3(0, y, 0) for _, y in dome], [q for q, _ in dome], 14, 2., plain, .015, 3, start=[1, 0, 0], close=True)
    m = [[np.sin(a) * .44, .92 + max(np.cos(a), 0) * .52 + .0, r + .03] for a in np.linspace(-np.pi / 2, np.pi / 2, 9)]      # its mouth
    for a, b in zip(m[:-1], m[1:]):
        quad(p['glow'], [[0, .92, r + .02], a, b, [0, .92, r + .02]], [[0, 0]] * 4, ONE, np.array([0, 0, 1.]))
    for i, a in enumerate(np.linspace(-np.pi / 2, np.pi / 2, 8)[:-1] + np.pi / 14):
        slab(p['stone'], up3(np.sin(a) * .54, .93 + np.cos(a) * .60, r - .08), [.24, .20, .46], 0., ONE, tip=-a + np.pi / 2)
    slab(p['stone'], up3(0, .86, r + .18), [1.2, .10, .55])
    p.lamps.append((up3(0, 1.3, r + .7), 2.4))
    tube(p['field'], [up3(0, y, -.5) for y in (1.9, 2.6, 3.4, 4.3)], [.34, .28, .25, .27], 8, 2., plain, .08, 5)
    for a in np.radians((62, 98, 134, 170, 206, 242, 278, 314)):       # the bench: flat stones on the warm side of the wall
        if np.cos(a) > .4:
            continue
        p.stops.append([up3(np.sin(a) * (r + .32), 0, np.cos(a) * (r + .32)), .34, .46])
        slab(p['wood'], up3(np.sin(a) * (r + .32), .42, np.cos(a) * (r + .32)), [1.12, .08, .44], a)
        slab(p['field'], up3(np.sin(a) * (r + .28), .10, np.cos(a) * (r + .28)), [.36, .60, .34], a)
    w, d = 2.25, 1.75
    r_ = Hood(gable(w, d, 2.75, 1.6, 1.7, .9, .4, 1.4, .2, 0., (1.5, .15, -.5), .4, .08, .15, .1), 19, 15, .30, .06, 57)
    r_.put(p['straw']), r_.hem(p['straw'], .13), hangs(p, r_)
    for x, z in ((-w, d + .3), (w, d + .3), (-w, -d), (w, -d)):
        p.stops.append([up3(x, 0, z), .15, None])
        post(p['beam'], up3(x, -.4, z), up3(x * .97, float(r_.under(x * .97, z)) + .1, z), .12, int(x * 7 + z * 3) + 90)
    return p


def hay():
    """a cap of straw on four poles that end inside the straw: a pole that stood out above would cross it"""
    p = Pile()
    w, d = np.array(at.L['hay']['size']) / 2
    for x in (-w, w):
        for z in (-d, d):
            post(p['beam'], up3(x, -.5, z), up3(x * .98, 2.96, z * .98), .11, int(x * 5 + z * 11) + 70)
    an = np.linspace(0, 2 * np.pi, 13)[:-1]
    def P(u, v):                                                     # round like a hat: four flat sides would draw two crossing ridges, seen from the hill
        a = u * 2 * np.pi
        k = .80 + .06 * np.cos(2 * a)
        o = (1 - v) / 2
        return np.cos(a) / k * (w + .60) * o ** .85, 2.92 + 1.85 * (1 - o ** 1.25) + .10 * np.cos(4 * a + np.pi) * o, np.sin(a) / k * (d + .55) * o ** .85
    u, v = np.meshgrid(np.linspace(0, 1, 25), np.linspace(-1, .98, 9), indexing='ij')
    out = np.stack(P(u, v), 2)
    inn = out * [.93, 1, .93] - [0, .34, 0]
    sheet(p['straw'], out, out * [1, 0, 1] + [0, 1, 0]), sheet(p['straw'], inn, -inn * [1, 0, 1] - [0, 1, 0], c=np.tile([.6, 0, 0, 0], (25, 9, 1)))
    P = np.stack([out[:, 0], inn[:, 0]], 1)
    sheet(p['straw'], P, P * [1, 0, 1])
    def P(u, v):                                                     # the heap: soft corners, it fills the space between the poles and has slumped to one side
        a = u * 2 * np.pi
        k = np.maximum(np.abs(np.cos(a)), np.abs(np.sin(a)))
        k = k * .72 + .28
        r = np.interp(v, [0, .25, .55, .8, .95, 1.], [.90, .98, .86, .58, .25, .02])
        return np.cos(a) / k * (w - .05) * r + .12 * v, np.interp(v, [0, .25, .55, .8, .95, 1.], [-.3, .7, 1.6, 2.2, 2.45, 2.5]) + .06 * np.sin(3 * a), np.sin(a) / k * (d - .05) * r
    u, v = np.meshgrid(np.linspace(0, 1, 17), np.linspace(0, 1, 9), indexing='ij')
    P = np.stack(P(u, v), 2)
    P[1:-1] += (np.random.default_rng(4).random(P[1:-1].shape) - .5) * .12
    sheet(p['cloth'], P, P * [1, 0, 1] + [0, .6, 0])
    return p


# ------------------------------------------------------------ in the world's own frame from here on
def cobbles():
    """the street's stones, laid as the camp's road is"""
    import paving
    class Mine:
        road, HALF, FAR, WHEEL, N1, N2, N3, lift, TRACK_HALF, track = at.road, at.HALF, 1, 1.02, at.N1, at.N2, at.N3, staticmethod(at.lift), 1., at.Line(np.array([[-500., -500.], [-499., -500.]]))
        height = staticmethod(lambda q, feet=True: at.height(q))
        seen = staticmethod(lambda p, **_: np.zeros(len(p)))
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
            top = np.stack([w[:, 0], y.mean() + (y - y.mean()) * .8 + .035 + g.normal() * .008, w[:, 1]], 1)
            paving.slab(s, top, top - [0, .10, 0], .035, 700 + i + 1000 * part, .70 + .28 * g.random(), .4 * (g.random() < .12), .4 * edge * (g.random() < .6), np.zeros(len(q)))
        paving.kerb(s, s0, s1, 191 + part)
        out.append(s)
    return out


def channel(p):
    """two waters. One runs from the spring in the yard down beside the street and ends in a basin at the foot of it. The other comes out of the slope
    behind the gardens; a wooden trough on forked poles carries it over the beds and through the wall of the cold house, and from there it falls into the brook"""
    side = -np.sign(at.road.at([at.L['oven']['at']])[1][0])
    s0, s1 = (float(at.road.at([p])[0][0]) for p in ((109.4, 48.), (126.8, 57.4)))
    ss = np.arange(s0, s1, 1.15)
    q = at.road.point(ss, np.full(len(ss), side * (at.HALF + .42)))
    y = at.height(q) + .02
    for a, b, ya, yb in zip(q[:-1], q[1:], y[:-1], y[1:]):
        stone_channel(p, up3(a[0], ya, a[1]), up3(b[0], yb, b[1]), .30)
    e = q[0] + unit(q[0] - q[1]) * .55                                # the basin: round, of one stone
    tube(p['stone'], [up3(e[0], y[0] + k, e[1]) for k in (-.5, .12, .16, .16, -.02)], [.62, .60, .56, .46, .40], 11, 2., plain, .015, 8, start=[1, 0, 0])
    tube(p['iron'], [up3(e[0], y[0] + .08, e[1]), up3(e[0], y[0] + .085, e[1])], [.46, .01], 11, 2., plain, 0., 8, start=[1, 0, 0])
    p.stops.append([up3(e[0], 0, e[1]), .60, y[0] + .16])
    # the spring in the yard: a trough hewn from one stone
    s = at.road.point(np.array([s1 + 1.4]), np.array([side * (at.HALF + .55)]))[0]
    t = at.road.at([s])[0][0]
    d = unit(at.road.point(t + .5) - at.road.point(t - .5))
    f = up3(s[0], high(*s), s[1])
    ax, nx = up3(d[0], 0, d[1]), up3(-d[1], 0, d[0])
    beam_box(p['stone'], f + [0, .22, 0], ax, [0, 1, 0], nx, [1.5, .46, .80])
    p.stops.append([f - ax * .4 + [0, .07, 0], f + ax * .4 + [0, .07, 0], .38])
    beam_box(p['iron'], f + [0, .455, 0], ax, [0, 1, 0], nx, [1.24, .02, .56])
    # the water over the gardens
    h = at.HOUSES['butcher']
    w = h['inside'][0] / 2 + h['wall']
    end, frm = at.outof(h['at'], h['turn'], [[-w + .1, -.325]])[0], np.array(at.L['trough']['from'])
    y1 = h['high'] + 1.0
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
        beam(p['iron'], a + [0, .10, 0], b + [0, .10, 0], .25, .01)      # water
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


def dry_wall(s, line, tall, seed, thick=.42):
    """a wall of stones without mortar along a line of places"""
    g = np.random.default_rng(seed)
    c = at.curve(np.array(line, float), .1)
    L = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
    pt = lambda x: np.array([np.interp(x, L, c[:, 0]), np.interp(x, L, c[:, 1])])
    rows = max(2, int(round(tall / .26)))
    bars = []
    for r in range(rows):
        x = .3 * g.random()
        while x < L[-1] - .1:
            long = .32 + .34 * g.random()
            q, e = pt(x + long / 2), pt(min(x + long, L[-1])) - pt(x)
            y = at.height([q], feet=False)[0]
            slab(s, up3(q[0], y + (r + .5) * tall / rows - .06, q[1]), [long - .02, tall / rows * (1.02 + .1 * g.random()), thick * (1 - .12 * r / rows) + .06 * g.random()], -np.arctan2(e[1], e[0]) + g.normal() * .05, ONE * [.72 + .28 * g.random(), 1, 1, 1], tip=g.normal() * .03)
            x += long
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


def gardens(p):
    """the kitchen garden behind the grocery, the field between lane and brook, and what each house grows for itself"""
    bars, g = [], np.random.default_rng(12)
    for i, (tall, *line) in enumerate(at.L['fences']):
        bars += wattle(p, line, tall, i + 1)
    for x, z, long, t in at.L['beds']:
        d = np.array([np.cos(t), np.sin(t)])
        n = max(1, int(round(long / 3.)))
        for i in range(n):                                           # in pieces, each lies as the ground does there
            a, b = (np.array([x, z]) + d * long * (k / n - .5) for k in (i, i + 1))
            ya, yb = high(*a), high(*b)
            p.stops.append([up3(a[0], ya - .10, a[1]), up3(b[0], yb - .10, b[1]), .34])
            beam(p['earth'], up3(a[0], ya + .05, a[1]), up3(b[0], yb + .05, b[1]), .80, .28)
        for k in range(int(long / .46)):
            q = np.array([x, z]) + d * (-long / 2 + .3 + k * .46)
            stone(p['moss'], up3(q[0], high(*q) + .20, q[1]), np.array([.36, .34, .36]) * (.75 + .5 * g.random()), int(g.integers(1e6)), 1., None, .1, 7)
    return bars


def lines(p):
    """the washer's lines: from the house to forked poles, and everybody's hoods on them"""
    h = at.HOUSES['washer']
    g = np.random.default_rng(6)
    d = h['inside'][1] / 2 + h['wall']
    for x0, x1, zz in ((-1.9, -2.6, 5.2), (.3, .0, 5.7), (2.3, 2.7, 5.0)):      # so high that a cook runs under them
        a, b = at.outof(h['at'], h['turn'], [[x0, -d - 2.5]])[0], at.outof(h['at'], h['turn'], [[x1, -d - zz]])[0]
        ya, yb = high(*a) + 2.85, high(*b) + 2.80
        for k, (e, y) in enumerate(((a, ya), (b, yb))):
            p.stops.append([up3(e[0], 0, e[1]), .09, None])
            post(p['bark'], up3(e[0], high(*e) - .3, e[1]), up3(e[0], y + .06, e[1]), .055, 30 + int(x0 * 3) + 7 * k, 6)
        t = np.linspace(0, 1, 9)
        path = np.stack([a[0] + (b[0] - a[0]) * t, ya + (yb - ya) * t - .16 * np.sin(np.pi * t), a[1] + (b[1] - a[1]) * t], 1)
        tube(p['cloth'], path, np.full(9, .012), 3, 2., plain)
        dr = unit(b - a)
        for k in np.linspace(.2, .8, 3):
            m = np.array([np.interp(k, t, path[:, i]) for i in range(3)])
            s = .85 + .3 * g.random()
            f = up3(dr[0], 0, dr[1])                                 # a hood hung up by its brim: a pointed bag
            sd = up3(-dr[1], 0, dr[0])
            top = [m - f * .20 * s, m + f * .20 * s]
            low = m - [0, .62 * s, 0] + sd * .05
            for sg in (-1, 1):
                o = sd * .05 * sg
                quad(p['cloth'], [top[0] + o * .3, top[1] + o * .3, m + f * .17 * s - [0, .34 * s, 0] + o * 2, m - f * .17 * s - [0, .34 * s, 0] + o * 2], [[0, 0], [.2, 0], [.2, .2], [0, .2]], ONE, sd * sg)
                quad(p['cloth'], [m - f * .17 * s - [0, .34 * s, 0] + o * 2, m + f * .17 * s - [0, .34 * s, 0] + o * 2, low, low], [[0, 0], [.2, 0], [.2, .2], [0, .2]], ONE, sd * sg)


def risers(p):
    """the stepped passage and the lane's first metres: flat stones as treads. And the stone at the brook where water is fetched"""
    o = at.L['dip']
    slab(p['stone'], up3(o['at'][0], o['high'] - .05, o['at'][1]), [1.05, .16, .90], np.radians(o['turn']))
    for i, (x, z, r) in enumerate(at.FORD):                          # and those one crosses the brook on, up at the hill path
        tube(p['stone'], [up3(x, y, z) for y in (at.WET - .7, at.FORD_HIGH - .05, at.FORD_HIGH)], [r * 1.05, r, r * .86], 8, 2., plain, .02, 40 + i, start=[1, 0, 0], close=True)
    s = np.arange(.3, at.steps.s[-1] - .2, .62)
    g = np.random.default_rng(9)
    for x in s:
        q = at.steps.point(x, g.normal() * .04)
        d = unit(at.steps.point(x + .3) - at.steps.point(x - .3))
        slab(p['stone'], up3(q[0], high(*q) - .03, q[1]), [.56, .16, 1.45 + .15 * g.random()], -np.arctan2(d[1], d[0]) + g.normal() * .04, ONE * [.75 + .25 * g.random(), 1, 1, 1])


def unfinished():
    """the road goes on, but the bridge over the ravine is still being built: both ends stand, and between them hangs one rope with a basket"""
    p, g = Pile(), np.random.default_rng(14)
    e = at.road.s[-1]
    o = at.road.point(e - 2.6)                                       # where the deck begins
    d = unit(at.road.point(e) - at.road.point(e - 1.))
    n = np.array([-d[1], d[0]])
    y0 = float(at.road_high(e))
    P = lambda x, y, z: up3(o[0] + d[0] * x + n[0] * z, y0 + y, o[1] + d[1] * x + n[1] * z)
    turn = -np.arctan2(d[1], d[0])
    wide = 1.5
    F = np.array(at.L['road_far'][0]) - o
    F = float(F @ d)                                                 # and where the far side begins
    for x0, x1, planks, s in ((-.6, 7.2, 4.6, 1), (F + .6, F - 5.0, F - 2.6, -1)):
        for z in (-wide * .72, wide * .72):                           # two trunks reach out over the edge
            post(p['beam'], P(x0, -.24, z), P(x1 - s * .5 * (z > 0), -.20, z), .17, int(z * 9) + 60)
        for i in range(int(abs(planks - x0) / .27)):
            x = x0 + s * (i + .5) * .27
            slab(p['wood'], P(x, -.02 + .008 * (i * 5 % 3), .04 * (i * 7 % 3 - 1)), [.25, .08, 2 * wide + .2], turn, ONE * [.8 + .06 * (i * 7 % 4), 1, 1, 1])
        for z in (-wide - .12, wide + .12):                           # posts that lean into the wall of the ravine and carry them
            post(p['beam'], P(x0 + s * 1.6, -6.2, z * 1.1), P(x0 + s * 4.4, -.16, z * .72), .15, int(z * 5) + 40)
        a = P(x0 + s * .5, 0, wide + .5)
        post(p['bark'], a - [0, 1., 0], a + [0, 2.5, 0], .13, 21 + s, 7)       # the rope's post
    a, b = P(-.1, 2.45, wide + .5), P(F + .1, 2.45, wide + .5)
    k = np.linspace(0, 1, 15)
    rope = np.stack([a + (b - a) * q - [0, 1.25 * np.sin(np.pi * q), 0] for q in k])
    tube(p['cloth'], rope, np.full(15, .022), 4, 2., plain)
    m = rope[5]
    for q in (-.18, .18):
        post(p['cloth'], m, m + up3(d[0] * q, -.55, d[1] * q), .012, 3, 3)
    tube(p['wood'], [m - [0, y, 0] for y in (.52, .56, .92, .94)], [.34, .36, .27, .02], 9, 2., plain, .02, 5, start=[1, 0, 0])
    tube(p['bark'], [P(-1.9, .20, -1.75), P(-1.9, .20, 0), P(-1.9, .20, 1.85)], [.21, .21, .19], 8, 2., plain, .03, 70, close=True)      # a trunk for it lies across the road
    p.stops.append([P(-1.9, .20, -1.7), P(-1.9, .20, 1.8), .21])
    for i, (z, y) in enumerate(((3.0, .22), (3.46, .21), (3.92, .22), (3.22, .60), (3.68, .60), (3.45, .97))):      # and more of them in a pile
        tube(p['bark'], [P(-6.0 + .15 * (i % 2), y, z), P(-3.6, y, z), P(-1.4 - .2 * (i % 3), y, z)], [.22, .215, .20], 8, 2., plain, .03, 71 + i, close=True)
    for z in (3.1, 3.8):
        p.stops.append([P(-5.8, .7, z), P(-1.6, .7, z), .42])
    for i in range(7):                                               # and a heap of planks beside it
        slab(p['wood'], P(-3.6 + .05 * (i * 3 % 4), .05 + .085 * i, -3.0 + .04 * (i * 5 % 3)), [2.6, .07, .9 - .05 * i], turn + .05 * (i % 3 - 1), ONE * [.75 + .06 * (i * 7 % 4), 1, 1, 1])
    p.stops.append([P(-4.6, .4, -3.0), P(-2.6, .4, -3.0), .46])
    return p


FINE = 24.                                                     # so many metres past where feet end the ground is made of small pieces, then of big ones


def _far_road():
    return at.Line(at.curve(np.array(at.L['road_far'], float), 1.))


def _trod(q, rag=0.):
    """how trodden the earth is"""
    w = lambda line, a, b: 1 - step(a, b, np.abs(line.at(q)[1]) + rag)
    return np.maximum.reduce([w(at.road, at.HALF - .1, at.HALF + 1.2), w(at.lane, .7, 1.5), w(at.steps, .6, 1.3), w(at.hill, .45, 1.1), w(_far_road(), 1.3, 2.3)]
                             + [1 - step(-.4, .7, at.box(q, f['at'], np.array(f['half']), f['turn']) + rag) for f in at.L['places'] if f['name'] not in ('green', 'lookout')]
                             + [1 - step(.3, 1.4, at.of_house(q, h) + rag) for h in at.L['houses']])


def ground():
    """the earth: fine where one walks. Corner colour: shade, trodden earth, moss"""
    g = np.random.default_rng(2)
    def net(d, x0, x1, z0, z1):
        n = np.stack(np.meshgrid(np.arange(x0, x1, d), np.arange(z0, z1, d)), 2).reshape(-1, 2)
        return n + g.random(n.shape) * d * .55
    q = net(.6, 14, 158, 4, 102)
    lim = at.bounds(q)
    ways = np.min([np.abs(l.at(q)[1]) for l in (at.road, at.lane, at.steps, at.hill)] + [at.of_house(q, h) for h in at.L['houses']] + [np.abs(at.water(q)) - .5], 0)
    mid, far = net(1.15, 14, 158, 4, 102), net(1.9, at.X0, at.X1, at.Z0, at.Z1)
    lm, lf = at.bounds(mid), at.bounds(far)
    q = q[(lim < 1.8) & (ways < 2.6)]
    q = np.concatenate([q, mid[(lm < 2.6) & (cKDTree(q).query(mid)[0] > .75)]])
    q = np.concatenate([q, far[(lf >= 2.2) & (lf < at_edge(far)) & (cKDTree(q).query(far)[0] > 1.1)]])
    more = []
    for line, half in ((at.road, at.HALF), (at.lane, at.L['lane']['wide'] / 2), (at.hill, at.L['hill']['wide'] / 2)):
        s = np.arange(0, line.s[-1], .6)
        more += [line.point(s, np.full(len(s), b)) for b in (-half - .9, -half - .15, -half * .5, half * .5, half + .15, half + .9)]
    s = np.arange(0, at.brook.s[-1], .7)
    more += [at.brook.point(s, np.full(len(s), b)) for b in (-2.2, -1.5, -1.0, -.4, .4, 1.0, 1.5, 2.2)]
    s = np.arange(0, at.ravine.s[-1], 1.8)
    half = at.L['ravine']['half']
    more += [at.ravine.point(s, np.full(len(s), b * k)) for b in (-1, 1) for k in (half - 1., half + .6, half + 2.2, half + 3.6, half + 4.8)]
    for h in at.L['houses']:
        o = np.array(h['inside']) / 2 + h['wall'] + .35
        e = np.concatenate([[[x, z] for x in np.linspace(-o[0], o[0], 12) for z in (-o[1], o[1])], [[x, z] for x in (-o[0], o[0]) for z in np.linspace(-o[1], o[1], 10)]])
        more += [at.outof(h['at'], h['turn'], e), at.outof(h['at'], h['turn'], e * (1 + 1.1 / o))]
    more = np.concatenate(more)
    more = more[(more[:, 0] > at.X0) & (more[:, 0] < at.X1) & (more[:, 1] > at.Z0) & (more[:, 1] < at.Z1) & (at.bounds(more) < at_edge(more) - 1.)]
    q = np.concatenate([more, q[cKDTree(more).query(q)[0] > .3]])
    a = at.ahead(q)
    q = q[(a > at.SEAM - 1.5) & (q[:, 0] > 9) | (q[:, 0] > 41)]
    y = at.height(q, feet=False)
    for h in at.L['houses']:                                          # nothing of the earth looks through a floor
        if h.get('shop'):
            y = np.where(at.of_house(q, h) < .05, np.minimum(y, h['high'] - .12), y)
    v, t = _skin(q, y, 6.)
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
    q = np.stack([g.uniform(40, 158, n), g.uniform(4, 102, n)], 1)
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
    for b in at.L['beds']:
        how *= np.hypot(*(q - np.array(b[:2])).T) > b[2] / 2 + .2
    ok = (g.random(len(q)) < how) & (np.hypot(*(q - at.L['oven']['at']).T) > at.L['oven']['r'] + 1.4) & (at.box(q, at.L['hay']['at'], np.array(at.L['hay']['size']) / 2, at.L['hay']['turn']) > .1)
    q, near = q[ok], near[ok]
    y = at.height(q, feet=False)
    s = {k: Shape() for k in ('grass', 'straw')}
    for (x, z), h, nr in zip(q, y, near):
        dry = g.random() < .34
        many = 4 if g.random() < .6 else 5
        tall = (.20 + .22 * g.random() ** 1.5) * (1 + .7 * nr * g.random()) * (1.15 if dry else 1.)
        a0 = g.random() * 6.283
        p, u, c = [], [], []
        for k in range(many):
            a = a0 + k * 6.283 / many + g.normal() * .3
            o = np.array([np.cos(a), 0, np.sin(a)])
            w = np.array([-o[2], 0, o[0]]) * (.022 + .016 * g.random())
            foot = np.array([x, h - .04, z]) + o * .04
            tip = foot + o * tall * (.25 + .5 * g.random()) + [0, tall * (.75 + .4 * g.random()), 0]
            p += [foot - w, foot + w, tip]
            v0 = g.random()
            u += [[v0, 0], [v0 + .04, 0], [v0 + .02, -tall / 2]]
            c += [[.55, 0, 0, 0], [.55, 0, 0, 0], [1., 1., 0, 0]]
        s['straw' if dry else 'grass'].mesh(np.array(p), np.arange(len(p)).reshape(-1, 3), np.array(u), np.array(c))
    print('tufts', len(q))
    return s


def at_edge(q):
    """the wood in the west and the ravine in the east are fine a little further out"""
    q = np.atleast_2d(q)
    return FINE + 12. * (q[:, 0] > 150)


def _skin(q, y, most):
    t = Delaunay(q).simplices
    v = np.stack([q[:, 0], y, q[:, 1]], 1)
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    t = np.where((n[:, 1] < 0)[:, None], t[:, ::-1], t)
    return v, t[np.linalg.norm(q[t] - np.roll(q[t], 1, 1), axis=2).max(1) < most]


def hills():
    """the land nobody comes to yet, in big pieces: it begins under the edge of the fine ground"""
    g = np.random.default_rng(5)
    n = np.stack(np.meshgrid(np.arange(-70, 330, 6.5), np.arange(-150, 260, 6.5)), 2).reshape(-1, 2)
    n = n + g.random(n.shape) * 3.6
    lim = at.bounds(n)
    r = np.hypot(n[:, 0] - 96, n[:, 1] - 56)
    n = n[(lim > at_edge(n) - 6) & (r < 215) & ((r < 120) | (g.random(len(n)) < .6))]
    s = np.arange(0, 1, .008)
    f = _far_road()
    s = np.arange(0, f.s[-1], 2.4)
    way = np.concatenate([f.point(s, np.full(len(s), b)) for b in (-3.4, -1.5, 1.5, 3.4)])
    way = way[at.bounds(way) > at_edge(way) - 6]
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


def brook_skin():
    s = Shape()
    x = np.arange(0, at.brook.s[-1], .8)
    P = np.stack([np.concatenate([at.brook.point(x, np.full(len(x), b))], 0) for b in (-1.7, -.6, .6, 1.7)], 1)
    P = np.stack([P[..., 0], np.full(P.shape[:2], at.WET), P[..., 1]], 2)
    sheet(s, P, np.array([0, 1., 0]))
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
    for i in (0, 3):                                                 # the other two seats are the oven's shelf and the sleeper's bench
        x, z, turn, tall = at.L['seats'][i]
        y = high(x, z)
        tube(p['bark'], [up3(x, y + k, z) for k in (-.1, .1, tall)], [.25, .23, .24], 9, 2., plain, .05, 90 + i, start=[1, 0, 0], close=True)
        p.stops.append([up3(x, 0, z), .24, y + tall])
    for x, z in at.L['lamps']:
        y = high(x, z)
        p.stops.append([up3(x, 0, z), .10, None])
        post(p['bark'], up3(x, y - .3, z), up3(x + .04, y + 2.45, z), .07, int(x), 6)
        beam(p['bark'], up3(x + .04, y + 2.4, z), up3(x + .42, y + 2.52, z), .06)
        lantern(p, up3(x + .40, y + 2.44, z), .85)

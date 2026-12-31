"""What all three shops are put together from: walls that bulge, laid stones, lanterns, the low seesaw that weighs goods against coins."""
import math

import numpy as np

import foods

from hand import SOFT, TAU, UP, Bag, place, step, unit, v3


def wall(b, o, dx, w, h, tile, holes=(), cell=.45, bulge=.018, top=None, free=False, seed=0):
    """The inside of a wall. o: its lower left corner as one looks at it, dx: to the right. holes: (from, to, low, high). top(s): how high it is there"""
    o, dx = np.asarray(o, float), unit(dx)
    n = np.cross(dx, UP)
    cut = lambda full, marks: np.unique(np.round(np.concatenate([[0, full], marks, np.linspace(0, full, max(2, int(math.ceil(full / cell)) + 1))]), 3))
    S, Y = cut(w, [x for q in holes for x in q[:2]]), cut(h, [x for q in holes for x in q[2:]])
    def clean(a, marks):                                       # no slivers beside a door
        marks = [round(float(m), 3) for m in marks]
        return np.array([x for x in a if any(abs(x - m) < 1e-6 for m in marks) or min([9] + [abs(x - m) for m in marks]) > cell * .4])
    S, Y = clean(S, [0, w] + [x for q in holes for x in q[:2]]), clean(Y, [0, h] + [x for q in holes for x in q[2:]])
    G, H = np.meshgrid(S, Y)
    if top is not None:
        T = np.array([top(s) for s in S])
        low = max([0] + [q[3] for q in holes])
        H = np.where(H > low, low + (H - low) / (h - low) * (T[None] - low), H)
    H = np.where(np.arange(len(Y))[:, None] == 0, -.06, H)       # into the floor, no crack along it
    if not free:                                               # and into the roof
        H = np.where(np.arange(len(Y))[:, None] == len(Y) - 1, H + .07, H)
    P = o + G[..., None] * dx + H[..., None] * UP
    far = np.full(G.shape, 9.)
    for q in holes:
        d = np.hypot(np.maximum(np.maximum(q[0] - G, G - q[1]), 0), np.maximum(np.maximum(q[2] - H, H - q[3]), 0))
        far = np.minimum(far, d)
    e = np.minimum(np.minimum(G, w - G), .4) / .4
    P = P + n * (SOFT(P + seed * 7.3, .9) * bulge * 1.6 * step(0, .5, far) * e)[..., None]
    U = np.stack([G + seed * .37, -H], -1)
    mid = lambda a: (a[:-1, :-1] + a[1:, 1:]) / 2
    ms, my = mid(G), mid(np.meshgrid(S, Y)[1])
    out = np.zeros(ms.shape, bool)
    for q in holes:
        out |= (ms > q[0]) & (ms < q[1]) & (my > q[2]) & (my < q[3])
    k = iter(out.reshape(-1))
    b.grid(P, U, tile, b.group(), hole=lambda m: next(k))


def stones(b, x0, x1, z0, z1, size, tile, seed=1, gap=.022, high=.0, thick=.05, bev=.014, rows=True, uneven=.008, keep=None, long=1.5):
    """A floor of laid stones between x0..x1 and z0..z1. rows: in courses, never four corners together; otherwise as they came out of the field"""
    r = np.random.default_rng(seed)
    if rows:
        z = z0
        cells = []
        last = []
        while z < z1 - 1e-6:
            d = size * r.uniform(.8, 1.2)
            if z1 - z - d < size * .5:
                d = z1 - z
            cutx = [x0]
            while cutx[-1] < x1 - 1e-6:
                w = size * long * r.uniform(.7, 1.3)
                x = cutx[-1] + w
                for l in last:
                    if abs(l - x) < .10:
                        x = l + (.13 if r.random() < .5 else -.13)
                if x1 - x < size * .5:
                    x = x1
                cutx.append(x)
            for a, c in zip(cutx, cutx[1:]):
                cells.append(np.array([(a, z), (c, z), (c, z + d), (a, z + d)]))
            last = cutx[1:-1]
            z += d
    else:
        from scipy.spatial import Voronoi
        nx, nz = int((x1 - x0) / size), int((z1 - z0) / size)
        g = np.array([[x0 + (i + .5 + (j % 2) * .5 + r.uniform(-.30, .30)) * (x1 - x0) / nx, z0 + (j + .5 + r.uniform(-.30, .30)) * (z1 - z0) / nz] for i in range(-1, nx + 1) for j in range(nz)])
        g = g[(g[:, 0] > x0) & (g[:, 0] < x1)]
        m = [g]
        for ax, lim in ((0, x0), (0, x1), (1, z0), (1, z1)):    # mirrored at the walls, so that the stones end there
            q = g.copy()
            q[:, ax] = 2 * lim - q[:, ax]
            m.append(q)
        v = Voronoi(np.concatenate(m))
        cells = [v.vertices[v.regions[v.point_region[i]]] for i in range(len(g))]
        cells = [c[np.argsort(np.arctan2(*(c - c.mean(0)).T))] for c in cells]
    for c in cells:
        m = c.mean(0)
        if keep is not None and not keep(m):
            continue
        k = len(c)
        d = np.roll(c, -1, 0) - c
        ln = np.linalg.norm(d, axis=1)
        c = c[ln > .05] if (ln > .05).sum() >= 3 else c
        q = []
        for i in range(len(c)):                                # corners knocked off
            a, p, e = c[i - 1], c[i], c[(i + 1) % len(c)]
            t = r.uniform(.03, .07) if rows else r.uniform(.10, .22) * min(np.linalg.norm(a - p), np.linalg.norm(e - p))
            l = np.linalg.norm(e - p)
            q += [p + unit(a - p) * t, p + unit(e - p) * t] if rows else [p + (unit(a - p) + unit(e - p)) * t * .5, (p + e) / 2 + unit(m - (p + e) / 2) * r.uniform(-.03, .02)][:2 if l > .30 else 1]
        q = np.array(q)
        q = q + unit(m - q) * gap * .5 + r.uniform(-.006, .006, q.shape)
        y = high + r.uniform(-uneven, uneven)
        b.slab(q, high - thick, y, tile, bev=bev, skirt=True, tilt=r.uniform(-.006, .006, 2), turn_uv=r.integers(4) * math.pi / 2 + r.uniform(-.2, .2))


def lantern(b, at, size=1., hang=None, tile='iron'):
    """horn round a flame, between three upright bars and two plates. at: the flame. hang: how far up its chain or rope goes"""
    at = np.asarray(at, float)
    s = size
    b.lathe([(.040 * s, -.075 * s), (.058 * s, -.05 * s), (.066 * s, .0), (.058 * s, .055 * s), (.040 * s, .08 * s)], 9, at, 'horn', 0, .3)
    b.lathe([(.001, -.100 * s), (.050 * s, -.098 * s), (.074 * s, -.080 * s), (.074 * s, -.070 * s), (.001, -.066 * s)], 9, at, tile, 0, .3)
    b.lathe([(.001, .070 * s), (.078 * s, .074 * s), (.082 * s, .086 * s), (.040 * s, .135 * s), (.018 * s, .150 * s), (.001, .152 * s)], 9, at, tile, 0, .3)
    for k in range(3):
        a = .3 + TAU * k / 3
        o = v3(math.cos(a), 0, -math.sin(a)) * .072 * s
        b.tube([at + o - UP * .078 * s, at + o * 1.04, at + o + UP * .08 * s], .0055 * s, 4, tile)
    t = np.linspace(0, TAU, 9)[:-1]
    b.ring(np.stack([np.cos(t) * .026 * s, .172 * s + np.sin(t) * .026 * s, 0 * t], -1) + at, .005 * s, 4, tile)
    if hang:
        b.tube([at + UP * .19 * s, at + UP * hang], .006, 4, 'rope')
    b.marks.setdefault('lamp_%d' % sum(k.startswith('lamp_') for k in b.marks), (at, 0.))


def seesaw(b, at, turn, top, purse=(.14, 0, .235)):
    """The balance: a plank over half a log, a tray at one end and a bowl at the other. Only log and marks are in the room, the plank is a thing of
    its own (`plank_part`) because it moves. at: the middle of its foot on the counter, turn: its +z looks at the customer, +x is the bowl's side"""
    m = place(np.asarray(at, float) + UP * top, turn)
    s = Bag(5)
    t = np.linspace(0, math.pi, 8)
    half = np.stack([np.cos(t) * .066, np.sin(t) * .062], 1)
    for z0, z1 in ((-.15, .15),):
        P = np.array([[(x, y, z) for x, y in half] for z in (z0, z1)])
        U = np.stack(np.meshgrid(t * .066, [z0, z1]), -1)
        s.grid(P, U, 'bark', s.group(), flip=False)
        for z, f in ((z1, False), (z0, True)):
            i = np.array([(0, k, k + 1) for k in range(1, 7)])
            q = np.concatenate([half, np.full((8, 1), z)], 1)
            s.tris(q[i[:, ::-1] if f else i], half[i[:, ::-1] if f else i], 'end')
    b.take(s, m)
    b.mark('plank', m[:3, :3] @ v3(0, .062, 0) + m[:3, 3], math.degrees(turn))
    b.mark('tray', m[:3, :3] @ v3(-.36, .098, 0) + m[:3, 3], math.degrees(turn))
    b.mark('bowl', m[:3, :3] @ v3(.40, .096, 0) + m[:3, 3], math.degrees(turn))
    b.mark('purse', m[:3, :3] @ v3(*purse) + m[:3, 3], math.degrees(turn))                 # in front, where whoever pays stands


def plank_part():
    """the part of the balance that turns, round its own (0, 0, 0)"""
    b = Bag(9)
    b.plank((-.60, .016, 0), (.56, .016, 0), .17, .030, UP, 'warm', 4, .006, wob=.10, nick=.2)
    for z in (-1, 1):                                          # the tray: boards with a low rim
        b.plank((-.61, .044, z * .125), (-.11, .044, z * .125), .240, .020, UP, 'wood', wob=.05)
        b.plank((-.61, .066, z * .243), (-.11, .066, z * .243), .042, .016, (0, 0, 1), 'wood', wob=.10)
    for x in (-.602, -.118):
        b.plank((x, .066, -.235), (x, .066, .235), .042, .016, (1, 0, 0), 'wood', wob=.10)
    b.bowl((.40, .030, 0), .135, .062, 'copper', 14, .5, .008)
    return b


def pile_of_bowls(n):
    """so many soup bowls, as big as the game's own: all but one in each other, the last has rolled off and lies on its side, so one sees into it"""
    b = Bag(30 + n)
    one = lambda: (lambda q: (q.bowl((0, 0, 0), .087, .073, 'warm', 14, .50, .009, 0, wob=.02), q)[1])(Bag(int(b.r.integers(1e6))))
    for i in range(n - 1):
        b.take(one(), place((.007 * (i % 2), .030 * i, .006 * (i % 3)), i * 1.3, .05 * (i % 2)))
    a = math.radians(80)
    b.take(one(), place((math.sin(a) * .138, .040, math.cos(a) * .138), math.radians(115), math.radians(61)))
    return b


def braid(b, at, long, what, r, n, seed=0, near=False):
    """bulbs on a plaited string, garlic or onions. what: tile"""
    r_ = np.random.default_rng(seed)
    at = np.asarray(at, float)
    b.tube([at, at - UP * long * .5, at - UP * long], .010, 4, 'straw')
    for k in range(n):
        a = k * 2.4 + r_.uniform(-.3, .3)
        y = -long * (.22 + .78 * k / (n - 1))
        d = r * r_.uniform(.88, 1.12)
        o = v3(math.cos(a), 0, math.sin(a)) * d * .85
        if what in ('onion', 'garlic'):                                    # these hang near: real ones, their necks up into the plait
            m = np.eye(4)
            y_ = unit(UP * 1.2 - o / d * .55)
            x_ = unit(np.cross(y_, v3(math.sin(k * 1.7), .1, math.cos(k * 1.7))))
            m[:3, :3] = np.stack([x_, y_, np.cross(x_, y_)], 1) * d / (.036 if what == 'onion' else .030)
            m[:3, 3] = at + o + UP * y
            foods.into(b, what, m, near)
            continue
        b.lathe([(.001, -d * .8), (d * .92, -d * .30), (d * .80, d * .50), (d * .12, d * 1.15)], 6, at + o + UP * y, what, .04, axis=unit(UP * 1.2 - o / d * .55), squash=(1, 1))


def string_of(b, a, c, sag, n, length, r, tile, seed=0):
    """chilies on a string"""
    r_ = np.random.default_rng(seed)
    a, c = np.asarray(a, float), np.asarray(c, float)
    b.rope(a, c, sag, .006, 7)
    for k in range(n):
        t = (k + .7) / (n + .4)
        p = a + (c - a) * t - UP * sag * 4 * t * (1 - t)
        w = unit(v3(r_.uniform(-.5, .5), -1.3, r_.uniform(-.5, .5)))
        l = length * r_.uniform(.8, 1.15)
        b.tube([p, p + w * l * .5, p + w * l + UP * l * .06], [r, r * .85, r * .1], 4, tile, caps=False)


def bundle(b, at, long, r, tile, seed=0, n=9):
    """herbs hung up to dry, heads down"""
    r_ = np.random.default_rng(seed)
    at = np.asarray(at, float)
    b.tube([at + UP * .10, at], .006, 4, 'rope')
    b.lathe([(.016, -.05), (.021, -.03), (.021, -.005), (.012, .03)], 6, at, 'straw')
    for k in range(n):
        a = TAU * k / n + r_.uniform(-.2, .2)
        o = v3(math.cos(a), 0, math.sin(a))
        l = long * r_.uniform(.8, 1.1)
        w = np.cross(o, UP)
        s = r * r_.uniform(.7, 1.1)
        p = [at - UP * .03, at + o * s * .45 - UP * l * .45, at + o * s - UP * l * .8, at + o * s * .8 - UP * l]
        wd = [.008, .034, .040, .006]
        L = np.array([q - w * d for q, d in zip(p, wd)])
        R = np.array([q + w * d for q, d in zip(p, wd)])
        P = np.stack([L, R], 1)
        U = np.stack(np.meshgrid([0, .08], [0, l * .45, l * .8, l]), -1) + r_.random(2)
        g = b.group()
        b.grid(P, U, tile, g), b.grid(P, U, tile, g, flip=True)


def leaf(b, at, to, up, long, wide, tile='leaf', bow=.25):
    """one leaf, folded along its rib, seen from both sides"""
    at, d = np.asarray(at, float), unit(to)
    s = unit(np.cross(d, up))
    n = np.cross(s, d)
    m = [at, at + d * long * .45 + n * long * bow * .5, at + d * long]
    e = [at + d * long * .42 + s * wide * k * .5 + n * long * bow * .15 for k in (-1, 1)]
    T = [[m[0], e[1], m[1]], [m[0], m[1], e[0]], [m[1], e[1], m[2]], [m[1], m[2], e[0]]]
    uv = {0: (.12, 0), 1: (.12, .12), 2: (.12, .25)}
    U = [[uv[0], (.22, .11), uv[1]], [uv[0], uv[1], (.02, .11)], [uv[1], (.22, .11), uv[2]], [uv[1], uv[2], (.02, .11)]]
    T, U = np.array(T), np.array(U)
    b.tris(T, U, tile), b.tris(T[:, ::-1], U[:, ::-1], tile)


def tag(b, at, turn=0., w=.17, h=.12):
    """a slate for a price, leaning on whatever stands behind it. at: the middle of its lower edge"""
    m = place(at, turn, -.30)
    s = Bag(int(b.r.integers(1e6)))
    s.plank((-w / 2, h / 2, 0), (w / 2, h / 2, 0), h, .012, (0, 0, 1), 'coal', wob=.10, ends='coal')
    b.take(s, m)

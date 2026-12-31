"""The beekeeper's house: a beehive one can live in. Its roof is one straw rope wound round and round and sewn with bramble, as a hive is, and it wears it like a hat:
over the door the brim is pushed up. Its wall is as thick as an arm is long, it stands on stones two steps above the meadow, and wild bees live in the roof above
the beekeeper: they fly in and out at a little hole over the door. The room comes from tools/shops/inside_bees.py, what moves from game/village/bees/.
In the frame of the house: zero on the floor in the middle, +z out of the door. Angles run from +x (0) over +z (the door, a quarter) on."""
import numpy as np

import plan as at
import plants
from craft import bench, broom, firewood, lid, ring, turned
from kit import step, stone, tube, unit
from shapes import ONE, PLAIN, Pile, beam_box, quad, sheet, slab

up3 = lambda x, y, z: np.array([x, y, z], float)
shade = lambda f: ONE * [f, 1, 1, 1]
even = lambda q, t, k: np.tile(ONE, (len(q), 1))
TAU = 2 * np.pi
H = at.HOUSES['bees']
IN, OUT = H['round'], H['round'] + H['wall']                 # the wall's inner and outer face
FOOT = -H['stands']                                     # the meadow lies so much lower than the floor
DOOR = np.pi / 2
W, SPRING, TOP = 1.36, 1.56, 2.24                              # the hole a cook walks through: how wide, where its arch begins, its highest point
IN_FROM = .10                                                  # so deep in the wall, from outside, the outer frame ends and that of the room begins
FRAME = .17                                                    # how thick the frame round it is
# round windows: angle, middle above the floor, radius of the hole in the wall
EYES = [(DOOR + 1.12, 1.42, .43), (DOOR - 1.12, 1.42, .43), (DOOR + 2.60, 1.50, .38)]
PANEL = .30, .19                                              # half as wide as the flat piece of wall round the door and round a window, as angles
# the roof's skin from the brim to its top: [away from the middle, height]
BELL = np.array([[5.16, 2.16], [4.82, 2.46], [4.42, 2.86], [4.12, 3.36], [3.90, 3.96], [3.60, 4.62], [3.14, 5.30], [2.50, 5.92], [1.70, 6.40], [.86, 6.70], [.30, 6.80]])
LEAN = .30                                                     # its top has sunk to one side
THICK = .34
turn_to = lambda a, b: np.angle(np.exp(1j * (np.asarray(a, float) - b)))      # from b to a, the short way


def out_of(a):
    return np.stack([np.cos(a), 0 * np.asarray(a, float), np.sin(a)], -1)


# ------------------------------------------------------------ the wall
def pieces():
    """[from, to, what is in it]: flat ones with the door and the windows, round ones between them. The room asks here too"""
    all_ = sorted([(DOOR, PANEL[0], None)] + [(a % TAU, PANEL[1], (y, r)) for a, y, r in EYES])
    out = []
    for i, (a, h, eye) in enumerate(all_):
        out.append((a - h, a + h, eye or 'door'))
        b, k = all_[(i + 1) % len(all_)][:2]
        out.append((a + h, b - k + (TAU if i == len(all_) - 1 else 0), None))
    return out


def outline(what, more=0., n=9, wide=1.):
    """the rim of a hole, (n, 2) sideways and up from the floor. The door: from its right foot over the arch to its left foot. A window: once round. more: so much wider"""
    if what == 'door':
        a = np.linspace(0, np.pi, 2 * n - 1)
        w = (W / 2 + more)
        arch = np.stack([np.cos(a) * w, SPRING + np.sin(a) * (TOP - SPRING + more)], 1)
        side = np.linspace(0, SPRING, 5)[:-1]
        return np.concatenate([np.stack([0 * side + w, side], 1), arch, np.stack([0 * side - w, side[::-1]], 1)])
    y, r = what
    a = np.linspace(0, TAU, 2 * n - 1)
    return np.stack([np.cos(a) * (r + more) * wide, y + np.sin(a) * (r + more)], 1)


def panel(a, b, r):
    """the flat piece from angle a to b of a wall at r: its middle, sideways (to the left of whoever stands before it and looks at it, +x of the door), and out"""
    m = (a + b) / 2
    o, s = out_of(m), out_of(m - np.pi / 2)
    return o * r * np.cos((b - a) / 2), s, o, r * np.sin((b - a) / 2)


ROWS = np.array([-.95, -.36, .08, .52, .98, 1.44, 1.90, 2.36, 2.70, 2.98])


def under_roof(a, r):
    """how high the roof's inner side is over the wall there"""
    return bell(a, _t_at(r), -THICK * .8)[..., 1]


def wall(s, r, rows=ROWS, more=0., away=1., bulge=.05, c=1., seed=3, dent=.022, over=.10):
    """a skin all round with a hole for the door and each window. away: 1 one looks at it from outside, -1 from inside"""
    g = np.random.default_rng(seed)
    wob = lambda a, y: r + away * (bulge * np.sin(np.pi * np.clip(y / 3., 0, 1)) + dent * (np.sin(3 * a + 2.1 * y + seed) + np.sin(5 * a - 1.7 * y) * .7))
    n = len(rows)
    up = lambda w, y: np.where(y > 2.3, 2.3 + (y - 2.3) / (rows[-1] - 2.3) * (under_roof(w, r) + over - 2.3), y)      # its upper edge follows the roof
    round_ = np.round(TAU * r / 2) / (TAU * r / 2)            # the picture meets itself after once round
    for a, b, what in pieces():
        if what is None:
            k = max(2, int(round((b - a) * r / .46)))
            A, Y = np.meshgrid(np.linspace(a, b, k + 1), rows, indexing='ij')
            f = np.sin(np.linspace(0, np.pi, k + 1))[:, None]      # at a flat piece both meet
            R = r + (wob(A, Y) - r) * f
            Y = up(A, Y)
            P = np.stack([np.cos(A) * R, Y, np.sin(A) * R], 2)
            sheet(s, P, out_of(A) * away, uv=np.stack([A * r * round_, -Y], 2) / 2., c=_bare(P, c))
            continue
        m, sd, o, half = panel(a, b, r)
        q = outline(what, more)
        raised = lambda e: np.stack([e[:, 0], up((a + b) / 2 - np.arctan2(e[:, 0], half / np.tan((b - a) / 2)), e[:, 1])], 1)
        if what == 'door':                                        # from the lower right corner up, over the top and down again
            low = rows >= -.01 if rows[0] < 0 else rows >= rows[0]
            y = np.concatenate([[0.], rows[rows > .1]])
            top = y[-1]
            t = np.linspace(half, -half, max(3, len(q) - 2 * len(y) + 2))[1:-1]
            e = np.concatenate([np.stack([0 * y + half, y], 1), np.stack([t, 0 * t + top], 1), np.stack([0 * y - half, y[::-1]], 1)])
            e = raised(e)
            q = _spread(q, len(e))
            low = rows[rows <= .1]
            if len(low) > 1:                                      # what is under the threshold
                low = np.append(low[low < 0], 0.)
                X, Y = np.meshgrid([half, 0., -half], low, indexing='ij')
                sheet(s, m + X[..., None] * sd + Y[..., None] * [0, 1., 0], o * away, uv=np.stack([(a + b) / 2 * r * round_ - round_ * X * (b - a) / 2 / np.sin((b - a) / 2), -Y], 2) / 2., c=np.tile(shade(c), (3, len(low), 1)))
        else:
            y = rows
            t = np.linspace(half, -half, 5)[1:-1]
            e = np.concatenate([np.stack([0 * y + half, y], 1), np.stack([t, 0 * t + y[-1]], 1), np.stack([0 * y - half, y[::-1]], 1), np.stack([t[::-1], 0 * t + y[0]], 1), [[half, y[0]]]])
            e = raised(e)
            w = np.arctan2(e[:, 1] - what[0], e[:, 0])
            w = np.unwrap(w)
            q = np.stack([np.cos(w) * (what[1] + more), what[0] + np.sin(w) * (what[1] + more)], 1)
        L = [q, q + (e - q) * .30, q + (e - q) * .64, e]
        flat = half / np.tan((b - a) / 2)
        curve = lambda x: np.sqrt(np.maximum(r * r - x[:, :1] ** 2, 0)) - flat      # away from the hole it is round again like the rest
        P = np.stack([m + x[:, :1] * sd + x[:, 1:] * [0, 1., 0] + o * (away * (.0, .006, .010, 0)[i] + curve(x) * (.0, .45, .85, 1.)[i]) for i, x in enumerate(L)], 1)
        uv = np.stack([np.stack([(a + b) / 2 * r * round_ - round_ * x[:, 0] * (b - a) / 2 / np.sin((b - a) / 2), -x[:, 1]], 1) for x in L], 1) / 2.
        sheet(s, P, o * away, uv=uv, c=_bare(P, c))


def _bare(P, c):
    """here and there the plaster has come off and the stones behind it look out"""
    n = np.sin(P[..., 0] * 1.9 + 1.3) * np.sin(P[..., 1] * 2.6 + P[..., 0] * .7) * np.sin(P[..., 2] * 1.7 + .4) + .5 * np.sin(P[..., 0] * 5.1 + P[..., 1] * 4.3 + P[..., 2] * 3.7)
    return np.stack([c * (.96 + .05 * n), np.clip(.55 * n - .22 + .25 * step(.6, .0, P[..., 1]), 0, .62), 0 * n, 0 * n], -1)


def _spread(q, n):
    """the same line with n places"""
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    w = np.linspace(0, s[-1], n)
    return np.stack([np.interp(w, s, q[:, k]) for k in (0, 1)], 1)


def reveals(s, more_out=0., more_in=.10, c=.86):
    """the sides of the holes, from the outer face of the wall to the inner one: they open into the room"""
    for a, b, what in pieces():
        if what is None:
            continue
        m0, sd, o, _ = panel(a, b, OUT)
        k = (IN_FROM if what == 'door' else .12) / (OUT - IN)      # deeper in it is the room's
        m1 = m0 + (panel(a, b, IN)[0] - m0) * k
        q0, q1 = outline(what, more_out), outline(what, more_in * k)
        P = np.stack([m0 + q0[:, :1] * sd + q0[:, 1:] * [0, 1., 0], m1 + q1[:, :1] * sd + q1[:, 1:] * [0, 1., 0]], 1)
        mid = (m0 + m1) / 2 + [0, 1.1 if what == 'door' else what[0], 0]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q0, axis=0), axis=1))])
        sheet(s, P, mid - P, uv=np.stack([np.stack([run, 0 * run], 1), np.stack([run, 0 * run + .5], 1)], 1) / 2., c=np.tile(shade(c), (len(q0), 2, 1)))


# ------------------------------------------------------------ the roof
def lifted(a):
    """how far the brim is pushed up over the door (much) and over the windows (a little)"""
    d = np.exp(-(np.abs(turn_to(a, DOOR)) / .40) ** 2.6)
    e = sum(np.exp(-(np.abs(turn_to(a, w)) / .22) ** 2) for w, _, _ in EYES)
    return 1.02 * d + .16 * e


def bell(a, t, off=0.):
    """a place on the roof: a round it, t from the brim (0) to the top (1), off: so far out of its skin"""
    a, t = np.broadcast_arrays(np.asarray(a, float), np.asarray(t, float))
    f = lambda x: np.stack([np.interp(x, _T, BELL_[:, k]) for k in (0, 1)], -1)
    q, d = f(np.clip(t, 0, 1)), f(np.clip(t + .02, 0, 1)) - f(np.clip(t - .02, 0, 1))
    n = unit(np.stack([d[..., 1], -d[..., 0]], -1))
    q = q + n * np.asarray(off)[..., None]
    k = lifted(a) * np.clip(1 - t / .36, 0, 1) ** 1.35
    r, y = q[..., 0] + .16 * k * np.exp(-(turn_to(a, DOOR) / .6) ** 4), q[..., 1] + k + .035 * np.sin(2 * a + 1) * (1 - t)
    sunk = LEAN * np.clip(t, 0, 1) ** 2.2
    return np.stack([np.cos(a) * r - sunk * .8, y - sunk * .25 * np.cos(a - 2.6), np.sin(a) * r - sunk * .5], -1)


BELL_ = at.curve(BELL, .08)
_T = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(BELL_, axis=0), axis=1))])
LONG = _T[-1]                                                  # metres from the brim to the top
_T = _T / LONG
ROPES = 17


def roof(p):
    """one rope of straw after the other. Straw runs along the rope; bramble sews each one to the one below"""
    g = np.random.default_rng(8)
    s = p['straw']
    n = 40
    a = np.linspace(0, TAU, n + 1)
    fat = LONG / ROPES
    for i in range(ROPES):
        wind = lambda x: (i + (x / TAU if 0 < i < ROPES - 1 else (x / TAU * (i == 0)) * 0)) / ROPES      # it climbs as it goes round
        t0 = i / ROPES
        k = n if i < 10 else n // 2 if i < 15 else n // 4
        A = np.linspace(0, TAU, k + 1)
        big = .105 * (1 + .16 * (np.random.default_rng(i).random(k + 1) - .5))
        big[-1] = big[0]
        P, N, C, V = [], [], [], []
        for v, o, dark in ((-.03, .1, .42), (.18, .86, .84), (.62, 1.0, 1.04), (1.02, .0, .60)):
            q = bell(A, t0 + v / ROPES, big * o)
            P.append(q), N.append(bell(A, t0 + v / ROPES, 1. + 0 * A) - bell(A, t0 + v / ROPES, 0 * A)), C.append(np.full(k + 1, dark)), V.append(v * fat * 1.3)
        P, N, C = np.stack(P, 1), np.stack(N, 1), np.stack(C, 1)
        r = np.hypot(P[:, 2, 0], P[:, 2, 2]).mean()
        run = np.round(TAU * r / 2) / 1. * A / TAU                 # the picture's grain lies along the rope
        uv = np.stack([np.broadcast_to(np.array(V)[None] / 2 + .173 * i, P.shape[:2]), np.repeat(run[:, None], P.shape[1], 1)], 2)
        light = (.90 + .16 * g.random((k + 1, 1)))
        light[-1] = light[0]
        sheet(s, P, N, uv=uv, c=np.stack([C * light, 0 * C, 0 * C, 0 * C], 2))
        if PLAIN[0] or r < .8:
            continue
        # the bramble: a strip over the rope every hand's breadth, slanting, never one above the other
        many = int(TAU * r / .78)
        for j in range(many):
            w = (j + .5 * (i % 2) + .22 * g.random()) / many * TAU
            d = .020 / r
            e = [(w, .02, .42), (w + .05 / r, .40, 1.14), (w + .10 / r, .99, .30)]
            L = np.array([[bell(x - d, t0 + v / ROPES, .105 * o + .012), bell(x + d, t0 + v / ROPES, .105 * o + .012)] for x, v, o in e])
            sheet(p['bark'], L, out_of(w) + [0, .4, 0], uv=np.stack(np.meshgrid([0, .02], [0, .07, .15]), 2), c=np.tile(np.array([.7, 1., .7])[:, None, None] * [1, 0, 0, 0], (1, 2, 1)))
    # its brim from below: straw, and the ends of the rafters it lies on
    under = lambda a, r: bell(a, np.interp(r, [OUT - .35, 5.16], [_t_at(OUT - .35), 0.]), -THICK * np.interp(r, [OUT - .3, 5.16], [1., .45]))
    rr = np.array([5.17, 4.95, 4.6, 4.25, OUT - .35])
    P = np.stack([bell(a, 0. * a, -.06)] + [under(a, r) for r in rr[1:]], 1)
    run = np.round(TAU * 4.6 / 2) * a / TAU
    sheet(p['reed'], P, np.array([0, -1., 0]), uv=np.stack([np.repeat(run[:, None], 5, 1), np.tile(np.array([0, .12, .3, .5, .75]), (n + 1, 1))], 2), c=np.tile(np.array([.80, .72, .62, .52, .4])[None, :, None] * [1, 0, 0, 0], (n + 1, 1, 1)))
    # here and there a loose straw hangs from the brim
    for k in range(0 if PLAIN[0] else 90):
        x, w, b = TAU * (k + g.random()) / 90, .0022 + .0016 * g.random(), .05 + .13 * g.random() ** 2
        m = bell(x, 0., .01) + [0, .02, 0]
        d = out_of(x) * b * .3 + out_of(x + np.pi / 2) * b * .5 * g.normal() + [0, -b, 0]
        t = np.array([bell(x - w, 0., .01) + [0, .02, 0], bell(x + w, 0., .01) + [0, .02, 0], m + d])
        for q in (t, t[::-1]):
            s.tris([q], [[[x, 0], [x + .01, 0], [x, .08]]], [np.array([[.7, 0, 0, 0]] * 2 + [[1.05, 0, 0, 0]])[:: 1 if q is t else -1]])
    if not PLAIN[0]:
        for i in range(22):                                        # rafters: they end under the brim
            w = (i + .5) / 22 * TAU
            e = [under(w, r) - [0, .055, 0] for r in (OUT - .08, 4.5, 4.92)]
            tube(p['beam'], e, [.062, .058, .050], 5, 2., lambda q, t, k: np.tile(shade(.62), (len(q), 1)), .10, i, close=True)
    # the end of the rope is tied into a knot on top, and the rest of it hangs over
    t = bell(0., 1.) * 0 + bell(np.linspace(0, TAU, 9)[:-1], 1.).mean(0)
    way = at.curve(np.array([t - [0, .20, 0], t + [0, .16, 0], t + [-.06, .42, -.03], t + [-.30, .56, -.14], t + [-.58, .46, -.28], t + [-.72, .16, -.36]]), .11)
    r = np.interp(np.linspace(0, 1, len(way)), [0, .18, .34, .42, .7, 1.], [.42, .30, .20, .23, .17, .05])
    tube(s, way, r, 9, 2., even, .05, 4, close=True)
    j = int(len(way) * .36)
    tube(p['bark'], way[j - 1:j + 2], [.235, .245, .235], 9, 2., even, .03, 5)
    p.low.append(np.concatenate([bell(np.linspace(0, TAU, 200), t_) for t_ in (0., .06, .12)]))


def _t_at(r):
    return float(np.interp(-r, -BELL_[:, 0], _T))


# ------------------------------------------------------------ door and windows
def bow(s, q, m, sd, o, wide, front, back, k=1.13, seed=1, foot=None):
    """a frame that follows the rim of a hole, sawn in pieces out of crooked trees: q the rim (n, 2), wide: how far it reaches into the hole. front, back: along `o`"""
    g = np.random.default_rng(seed)
    n = len(q)
    mid = q.mean(0) if foot is None else np.array([0, SPRING])
    d = np.gradient(q, axis=0)
    nor = unit(np.stack([-d[:, 1], d[:, 0]], 1))
    nor = np.where(((mid - q) * nor).sum(1, keepdims=True) < 0, -nor, nor)      # into the hole
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    P = lambda x, z: m + x[..., :1] * sd + x[..., 1:] * [0, 1., 0] + o * z
    e = [(q - nor * .035, -.05), (q - nor * .035, front - .02), (q - nor * .02, front + .035), (q + nor * (wide - .03), front + .035), (q + nor * wide, front), (q + nor * wide, back)]
    T = np.stack([P(a, z) for a, z in e], 1)
    N = np.stack([P(a, z) for a, z in ((q - nor * .3, 0), (q - nor * .3, front), (q, front + 1), (q + nor * .1, front + 1), (q + nor * 1., front), (q + nor * 1., back))], 1) - T
    v = np.array([-front - .05, 0, .05, .05 + wide, .09 + wide, .09 + wide + front - back])
    sheet(s, T, N, uv=np.stack([np.broadcast_to(v[None], (n, 6)) / 2 + .11 * seed, np.repeat(run[:, None], 6, 1) / 2], 2), c=np.tile(np.array([.45, .55, .92, 1., .9, .6])[None, :, None] * [1, 0, 0, 0], (n, 1, 1)))
    return T


def comb(p, m, sd, o, r, size=.135, thick=.016, deep=.05, stuff='beam', full=()):
    """a window like a honeycomb: thin laths round six-sided holes. Some are filled with horn, through the others one looks into the room"""
    y = np.array([0, 1., 0])
    seen = set()
    cells = [(0, 0)] + [(np.sqrt(3) * size * np.cos(k * np.pi / 3), np.sqrt(3) * size * np.sin(k * np.pi / 3)) for k in range(6)]
    for i, c in enumerate(cells):
        w = np.arange(6) * np.pi / 3 + np.pi / 6
        e = np.stack([c[0] + np.cos(w) * size, c[1] + np.sin(w) * size], 1)
        for k in range(6):
            a, b = e[k], e[(k + 1) % 6]
            key = tuple(np.round((a + b) * 50).astype(int))
            if key in seen:
                continue
            seen.add(key)
            a_, b_ = m + a[0] * sd + a[1] * y, m + b[0] * sd + b[1] * y
            d = unit(b_ - a_)
            beam_box(p[stuff], (a_ + b_) / 2, d, np.cross(o, d), o, [np.linalg.norm(b_ - a_) + thick * .6, thick * 1.7, deep], shade(.9))
        if i in full:
            for sg in (-1, 1):
                f = [m + q[0] * sd + q[1] * y + o * .004 * sg for q in e]
                k = m + c[0] * sd + c[1] * y + o * .004 * sg
                for j in range(6):
                    t = np.array([k, f[j], f[(j + 1) % 6]])
                    if np.cross(t[1] - t[0], t[2] - t[0]) @ o * sg < 0:
                        t = t[::-1]
                    p['glow:room'].tris([t], [[[.1, .1], [.13, .1], [.13, .13]]], [np.tile(shade(.8), (3, 1))])
    for k in range(6):                                              # six short laths tie the comb to its ring
        w = np.pi / 6 + k * np.pi / 3
        a, b = np.array([np.cos(w), np.sin(w)]) * 2 * size, np.array([np.cos(w), np.sin(w)]) * r
        a_, b_ = m + a[0] * sd + a[1] * y, m + b[0] * sd + b[1] * y
        if np.linalg.norm(b - a) > .02:
            d = unit(b_ - a_)
            beam_box(p[stuff], (a_ + b_) / 2, d, np.cross(o, d), o, [np.linalg.norm(b_ - a_), thick * 1.7, deep], shade(.9))


def leaf(p_, o=None, wide=None, high=None, side=-1):
    """the door itself, in a frame of its own: zero on the floor in its hinge, closed it reaches along -x, +z to the outside. Hinged on the right of who comes in"""
    g, p = np.random.default_rng(6), Pile()
    w = W / 2 - FRAME - .012
    q = outline('door', -FRAME - .012, 13)
    top = lambda x: np.interp(x, q[::-1][4:-4, 0], q[::-1][4:-4, 1]) if abs(x) < w - 1e-6 else SPRING
    e = np.array([-1, -.62, -.30, .08, .40, .72, 1.]) * w
    T = .055
    for i in range(len(e) - 1):
        a, b = e[i] + .006, e[i + 1] - .006
        xs = np.linspace(a, b, 4)
        ys = [top(x) - .004 for x in xs]
        z = T / 2 + .006 * (g.random() - .5)
        u0 = .125 * int(g.integers(8)) + .02
        f = .80 + .20 * g.random()
        for sg in (-1, 1):
            P = np.array([[[x, .025, z * sg] for x in xs], [[x, .8, z * sg] for x in xs], [[x, 1.5, z * sg] for x in xs], [[x, y, z * sg] for x, y in zip(xs, ys)]])
            uv = np.stack([np.broadcast_to(u0 + (xs - a) / (b - a) * .085, (4, 4)), -P[..., 1] / 2], 2)
            sheet(p['wood'], P, up3(0, 0, sg), uv=uv, c=np.tile(shade(f), (4, 4, 1)))
        for x, sg in ((a, -1), (b, 1)):                               # the narrow sides, dark joints between the boards
            y = top(x) - .004
            quad(p['wood'], [[x, .025, -z], [x, .025, z], [x, y, z], [x, y, -z]], [[0, 0], [.03, 0], [.03, -.9], [0, -.9]], shade(.55), up3(sg, 0, 0))
        for k in range(3):
            quad(p['wood'], [[xs[k], ys[k], -z], [xs[k + 1], ys[k + 1], -z], [xs[k + 1], ys[k + 1], z], [xs[k], ys[k], z]], [[0, 0], [.05, 0], [.05, .03], [0, .03]], shade(.6), up3(0, 1, 0))
    quad(p['wood'], [[-w, .03, 0], [w, .03, 0], [w, SPRING, 0], [-w, SPRING, 0]], [[0, 0], [.4, 0], [.4, -.8], [0, -.8]], shade(.12), up3(0, 0, 1))
    quad(p['wood'], [[-w, .03, 0], [w, .03, 0], [w, SPRING, 0], [-w, SPRING, 0]], [[0, 0], [.4, 0], [.4, -.8], [0, -.8]], shade(.12), up3(0, 0, -1))
    # two straps of iron. Each ends in a curl, like a feeler
    for y in (.42, 1.50):
        x = np.linspace(w - .01, -w * .42, 7)
        h = np.interp(np.arange(7), [0, 5, 6], [.046, .022, .016])
        z = T / 2 + .012
        P = np.array([[[a, y - b, z], [a, y + b, z]] for a, b in zip(x, h)])
        sheet(p['iron'], P, up3(0, 0, 1), c=np.tile(shade(1.15), (7, 2, 1)))
        for sd in (-1, 1):
            quad_ = np.array([[[a, y + sd * b, z], [a, y + sd * (b + .006), z - .014]] for a, b in zip(x, h)])
            sheet(p['iron'], quad_, up3(0, sd, 0), c=np.tile(shade(.7), (7, 2, 1)))
        for sd in (-1, 1):
            t = np.linspace(0, 4.4, 9)
            r = .075 * (1 - t / 6.2)
            c = np.stack([x[-1] - .010 - np.sin(t) * r, y + sd * (.082 - np.cos(t) * r), 0 * t + z], 1)
            tube(p['iron'], c, np.linspace(.014, .009, 9), 4, 2., lambda q, t_, k: np.tile(shade(1.15), (len(q), 1)))
        for a in (.86, .52, .16):
            lump(p['iron'], up3(w * a, y, z), .017, up3(0, 0, 1))
    # the board it is nailed to on the inside: only two, high and low
    for y in (.40, 1.46):
        beam_box(p['beam'], up3(.0, y, -T / 2 - .018), [1, 0, 0], [0, 1, 0], [0, 0, 1], [2 * w - .10, .15, .036], shade(.95))
    # a small six-sided eye of horn, and a ring to pull that has been pulled a thousand times
    y = 1.66
    a = np.arange(7) * np.pi / 3 + np.pi / 6
    for sg in (-1, 1):
        z = sg * (T / 2 + .008)
        e6 = np.stack([np.cos(a) * .095, y + np.sin(a) * .095, 0 * a + z], 1)
        for k in range(6):
            t = np.array([[0, y, z], e6[k], e6[k + 1]])
            p['glow:room'].tris([t if sg > 0 else t[::-1]], [[[.1, .1], [.13, .1], [.13, .13]]], [np.tile(shade(.8), (3, 1))])
            i0, i1 = e6[k], e6[k + 1]
            o0, o1 = i0 + (i0 - [0, y, z]) * .34, i1 + (i1 - [0, y, z]) * .34
            f = up3(0, 0, sg) * .020
            sheet(p['beam'], np.array([[o0, o0 + f, i0 + f, i0], [o1, o1 + f, i1 + f, i1]]), np.array([[(o0 - [0, y, z]) * 3, f * 9, f * 9, -(i0 - [0, y, z])]] * 2), c=np.tile(shade(.95), (2, 4, 1)))
        m = up3(-w * .72, 1.02, sg * (T / 2 + .012))
        lump(p['iron'], m + [0, .062, 0], .034, up3(0, 0, sg))
        r = np.linspace(0, TAU, 11)
        tube(p['iron'], m + np.stack([np.sin(r) * .066, np.cos(r) * .066 - .008, sg * (.020 + .012 * np.cos(r))], 1), np.full(11, .010), 5, 2., lambda q, t_, k: np.tile(shade(1.25), (len(q), 1)))
    m = np.eye(4)
    m[0, 3] = -w
    p.into(p_, m)
    return p_


def lump(s, m, r, n):
    """the head of a nail: a low dome"""
    n = unit(n)
    u = unit(np.cross(n, [0, 1., 0] if abs(n[1]) < .9 else [1., 0, 0]))
    v = np.cross(n, u)
    a = np.arange(6) * np.pi / 3
    e = m + (np.cos(a)[:, None] * u + np.sin(a)[:, None] * v) * r
    k = m + n * r * .55
    for i in range(5 + 1):
        t = np.array([k, e[i], e[(i + 1) % 6]])
        s.tris([t if np.cross(t[1] - t[0], t[2] - t[0]) @ n > 0 else t[::-1]], [[[0, 0], [.02, 0], [.02, .02]]], [np.tile(shade(1.2), (3, 1))])


def hinge():
    """where the door hangs, in the frame of the house (build.py works out the same from "openings" in house_bees.json)"""
    return up3(W / 2 - FRAME - .012, 0, IN + H['wall'] * .62)


# ------------------------------------------------------------ all of it
def outside(h):
    p = Pile()
    wall(p['plaster'], OUT)
    reveals(p['plaster'])
    roof(p)
    # field stones under it, each one laid: they carry the wall and keep it out of the wet grass
    g = np.random.default_rng(12)
    foot = p['stone']
    if PLAIN[0]:
        for y0, y1 in ((-1.0, .06),):
            A = np.linspace(DOOR + .2, DOOR + TAU - .2, 30)
            P = np.stack([out_of(A) * (OUT + .15) + [0, y, 0] for y in (y0, y1)] + [out_of(A) * (OUT - .02) + [0, y1 + .02, 0]], 1)
            sheet(p['field'], P, out_of(A)[:, None] + [0, .3, 0])
    else:
        A = np.linspace(DOOR + .15, DOOR + TAU - .15, 40)            # earth and small stones behind them
        P = np.stack([out_of(A) * (OUT + .06) + [0, y, 0] for y in (-1.0, .04)] + [out_of(A) * (OUT - .03) + [0, .07, 0]], 1)
        sheet(p['field'], P, out_of(A)[:, None] + [0, .3, 0], c=np.tile(shade(.55), (40, 3, 1)))
        for row, (y, tall) in enumerate(((FOOT - .06, .40), (FOOT + .27, .26))):
            x = DOOR + .19 + .05 * row
            while x < DOOR + TAU - .20:
                w = (.40 + .42 * g.random()) * (1.15 if row == 0 else .9)
                w = min(w, (DOOR + TAU - .16 - x) * OUT)
                q = x + w / 2 / OUT
                laid(foot if g.random() < .7 else p['cobble'], out_of(q) * (OUT + .07 - .03 * row) + [0, y + tall / 2, 0], q, w * .97, tall * (.92 + .14 * g.random()), .30, int(g.integers(1 << 30)))
                x += w / OUT
    # the door: its frame, its threshold, two steps worn hollow
    m, sd, o, half = panel(DOOR - PANEL[0], DOOR + PANEL[0], OUT)
    q = outline('door', .0, 7)
    q[[0, -1], 1] -= .02
    bow(p['beam'], q, m, sd, o, FRAME, .10, -IN_FROM, seed=2, foot=0)
    slab(p['stone'], m + [0, -.075, -.19], [W + .10, .15, .64])
    for y, z, w, d, a in ((FOOT * .5 - .10, .46, 1.85, .62, .015), (FOOT - .10, .98, 2.3, .66, -.03)):
        tread(p['stone'], m + [.03 * w, y, z], w, d, .22, a, int(w * 10))
    for a, b, what in pieces():                                       # the round eyes
        if what in (None, 'door'):
            continue
        m, sd, o, half = panel(a, b, OUT)
        bow(p['beam'], outline(what, .0, 9), m, sd, o, .085, .05, -.10, seed=3 + int(a * 7) % 5)
        comb(p, m + [0, what[0], 0] - o * .05, sd, o, what[1] - .08, (what[1] - .085) / 2.62 * 1.0, full=(1, 4) if a > 3 else (2, 5, 0))
        p.lamps.append((m + [0, what[0], 0] + o * .55, .5))
        ledge = m + [0, what[0] - what[1] - .05, 0] + o * .06       # a stone to lean on
        beam_box(p['stone'], ledge, sd, [0, 1, 0], o, [what[1] * 1.9, .07, .24], shade(.95))
    # a lantern on a crooked branch beside the door
    if not PLAIN[0]:
        from houses import lantern
        w = DOOR + .245
        q, o = out_of(w) * OUT, out_of(w)
        way = at.curve(np.array([q - o * .10 + [0, 2.02, 0], q + o * .16 + [0, 2.16, 0], q + o * .34 + [0, 2.40, 0], q + o * .52 + [0, 2.41, 0]]), .12)
        tube(p['bark'], way, np.linspace(.042, .014, len(way)), 5, 2., even, .06, 3, close=True)
        lantern(p, q + o * .49 + [0, 2.40, 0], .80)
    chimney(p)
    flight(p)
    p.smoke.append([CHIMNEY[-1] + [0, .1, 0], .35])
    return p


def laid(s, m, a, w, tall, deep, seed):
    """a stone in a wall: broad face outwards, its edges knocked off"""
    g = np.random.default_rng(seed)
    o, sd = out_of(a), out_of(a - np.pi / 2)
    e = np.array([[-1, -.98], [.1, -1.06], [1, -.92], [1.04, .3], [.62, 1.03], [-.5, 1.02], [-1.03, .55]]) * [w / 2, tall / 2]
    e = e * (1 + .07 * g.normal(size=e.shape))
    y = np.array([0, 1., 0])
    P = lambda q, z: m + q[:, :1] * sd + q[:, 1:] * y + o * z
    n = len(e)
    r = [P(e * 1.02, -.07), P(e * [1 - .040 / w * 2, 1 - .040 / tall * 2], .062 + .025 * g.random())]
    R = np.stack([np.concatenate([x, x[:1]]) for x in r], 1)
    off = g.random(2)
    far = unit(e)
    uv = np.stack([np.concatenate([x, x[:1]]) for x in (e + far * .11, e * .97)], 1) / 2 + off
    f = .74 + .30 * g.random()
    sheet(s, R, (R - m) + o * .2, uv=uv, c=np.tile(np.array([.50, 1.])[None, :, None] * f * [1, 0, 0, 0], (n + 1, 1, 1)))
    k = P(np.zeros((1, 2)), .085 + .03 * g.random())[0]
    for i in range(n):
        s.tris([[k, r[1][(i + 1) % n], r[1][i]][:: -1 if np.cross(r[1][(i + 1) % n] - k, r[1][i] - k) @ o < 0 else 1]], [[off, off + e[(i + 1) % n] * .48, off + e[i] * .48]], [np.tile(shade(f), (3, 1))])


def tread(s, m, w, d, tall, turn, seed):
    """a broad flat stone, worn hollow in the middle by feet"""
    g = np.random.default_rng(seed)
    a = np.linspace(0, TAU, 19)[:-1]
    e = np.stack([np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .55 * w / 2, np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .6 * d / 2], 1) * (1 + .035 * g.normal(size=(18, 1)))
    c, t = np.cos(turn), np.sin(turn)
    e = e @ np.array([[c, -t], [t, c]])
    y = lambda q, h: np.stack([q[:, 0], h + 0 * q[:, 0], q[:, 1]], 1) + m
    R = [y(e * 1.02, -tall / 2 - .3), y(e * 1.01, tall / 2 - .05), y(e * .965, tall / 2), y(e * .55, tall / 2 - .012), y(e * .02, tall / 2 - .022)]
    R = np.stack([np.concatenate([r, r[:1]]) for r in R], 1)
    uv = np.stack([np.concatenate([k * e, k * e[:1]]) for k in (1.6, 1.12, .965, .55, .02)], 1) / 2 + .3
    sheet(s, R, (R - m) * [1, 0, 1] + [0, .3, 0], uv=uv, c=np.tile(np.array([.5, .8, 1., 1., .96])[None, :, None] * [1, 0, 0, 0], (19, 1, 1)))


CHIMNEY = np.array([[1.62, 4.6, -2.02], [1.66, 5.6, -2.08], [1.72, 6.5, -2.12], [1.70, 7.0, -2.12], [1.62, 7.35, -2.08]])      # the hearth stands under it


def chimney(p):
    """clay smeared round a wicker core, its top bent a little. A straw hat keeps the rain out"""
    k = 11
    way = at.curve(CHIMNEY, .30)
    t = np.linspace(0, 1, len(way))
    r = np.interp(t, [0, .45, .85, .9, 1.], [.56, .42, .34, .40, .40])
    ring = tube(p['plaster'], way, r, k, 2., lambda q, t_, a: np.tile(shade(.88), (len(q), 1)), .06, 6)
    m = ring[-1][:k].mean(0)
    for i in range(k):                                                 # its mouth: a rim and the dark in it
        a, b = ring[-1][i], ring[-1][i + 1]
        ia, ib = m + (a - m) * .66, m + (b - m) * .66
        quad(p['clay'], [a, b, ib, ia], [[0, 0], [.1, 0], [.1, .1], [0, .1]], shade(.8), up3(0, 1, 0))
        quad(p['iron:char'], [ia, ib, ib - [0, .3, 0], ia - [0, .3, 0]], [[0, 0], [.1, 0], [.1, .1], [0, .1]], shade(.5), m - (a + b) / 2)
    q = way[0] + (way[-1] - way[0]) * .30
    for i, y in enumerate((5.78, 5.92)):                               # where it comes out of the roof straw is packed round it
        c = np.array([np.interp(y, way[:, 1], way[:, j]) for j in range(3)])
        w = np.linspace(0, TAU, 15)
        tube(p['straw'], c + np.stack([np.cos(w) * (.52 - .05 * i), .22 * np.cos(w - .9) * -1 - .05, np.sin(w) * (.52 - .05 * i)], 1), np.full(15, .11), 6, 2., even, .06, i, start=[0, 1, 0])


HOLE = (DOOR + .62, .335)                                              # where the wild bees go in and out: angle, how far up the roof


def flight(p):
    """a ring of wood in the straw, a dark hole in it, and a little board to land on"""
    a, t = HOLE
    m, n = bell(a, t, .13), unit(bell(a, t, 1.) - bell(a, t, 0.))
    n = unit(n * [1, .25, 1])
    sd = unit(np.cross([0, 1., 0], n))
    v = np.cross(n, sd)
    w = np.linspace(0, TAU, 13)
    e = lambda r, z: m + np.outer(np.cos(w) * r, sd) + np.outer(np.sin(w) * r, v) + n * z
    P = np.stack([e(.235, -.16), e(.225, .10), e(.200, .125), e(.135, .115), e(.120, .06), e(.115, -.10)], 1)
    sheet(p['pale'], P, (P - m) * 0 + n + (P - e(.17, .0)[:, None]) * 6, c=np.tile(np.array([.7, .95, 1., 1., .7, .25])[None, :, None] * [1, 0, 0, 0], (13, 1, 1)))
    for i in range(12):
        q = np.array([m - n * .06, e(.12, -.06)[i], e(.12, -.06)[i + 1]])
        p['iron:char'].tris([q if np.cross(q[1] - q[0], q[2] - q[0]) @ n > 0 else q[::-1]], [[[0, 0], [.1, 0], [.1, .1]]], [np.tile(shade(.25), (3, 1))])
    beam_box(p['pale'], m - v * .235 + n * .20, sd, unit(v - n * .12), unit(n + v * .12), [.42, .035, .26], ONE)
    p.flight = m


# ------------------------------------------------------------ the garden, for the bees
STAND = dict(at=(-6.35, 2.35), turn=1.02)                          # the long stone with the hives on it: they look into the morning
HIVES = [(-1.12, .27, .50, 1), (-.42, .31, .60, 2), (.36, .25, .44, 3), (1.05, .30, .56, 4)]      # along it, how wide, how high
LOGS = [(5.55, -2.10, .23, 1.05), (6.15, -1.40, .20, .86), (5.35, -3.0, .25, 1.22)]      # and hollow trunks, as it was done before there were ropes
BASIN = 3.95, 5.35


def hive(p, m, r, h, face, seed, hat=True):
    """a hive of straw rope, a hole low in front, a board to land on. It has a hood of its own against the rain, and the tip hangs over"""
    g = np.random.default_rng(seed)
    n, k = 5, 11
    f = np.linspace(0, 1, n + 1)
    R = lambda x: r * np.sqrt(np.clip(1 - (np.maximum(x - .35, 0) / .68) ** 2, 0, 1)) * (.94 + .06 * np.clip(x / .35, 0, 1))
    P = []
    for a, b in zip(f, f[1:]):
        P += [(R(a) - .008, h * a), (R(a * .5 + b * .5) + .020, h * (a * .5 + b * .5))]
    turned(p['straw'], m, P + [(R(.98), h)], k, seed, True, .015, seed)
    o = up3(np.cos(face), 0, np.sin(face))
    sd = np.cross([0, 1., 0], o)
    q = m + o * (r + .006) + [0, .055, 0]
    a = np.linspace(0, np.pi, 5)
    e = q + np.outer(np.cos(a) * .042, sd) + np.outer(np.sin(a) * .05 - .02, [0, 1., 0]) + o * .012
    for i in range(3):
        t = np.array([e[0], e[i + 1], e[i + 2]])
        p['iron:char'].tris([t if np.cross(t[1] - t[0], t[2] - t[0]) @ o > 0 else t[::-1]], [[[0, 0], [.1, 0], [.1, .1]]], [np.tile(shade(.2), (3, 1))])
    slab(p['pale'], m + o * (r + .06) + [0, .012, 0], [.17, .022, .13], np.pi / 2 - face)
    if hat:                                                          # a sheaf, opened over it
        w = g.random() * TAU
        lean = np.array([np.cos(w), 0, np.sin(w)]) * .05
        turned(p['reed'], m, [(r * 1.34, h * .56), (r * 1.28, h * .60), (r * .74, h * .98), (r * .30, h * 1.26), (r * .22, h * 1.32)], 10, seed, False, .07, seed, lean=lean[[0, 2]] / (h * .8))
        turned(p['straw'], m, [(r * .95, h * .60), (r * 1.33, h * .555)], 10, seed, False, .07, seed)
        t = m + lean + [0, h * 1.26, 0]
        way = np.array([t, t + [0, .09, 0], t + lean * 1.6 + [0, .15, 0], t + lean * 3.6 + [0, .13, 0], t + lean * 5.0 + [0, .03, 0]])
        tube(p['reed'], way, [r * .27, r * .24, r * .20, r * .13, .012], 6, 2., even, .06, seed, close=True)
        ring(p['bark'], t + [0, .02, 0], r * .275, .014, 7, (0, 1, 0))
    return q + o * .10


def blossom(p, m, high, r, dye, seed, petals=6, heart='beam', droop=.35, looks=None, notch=.46, of='cloth'):
    """one real flower: a stalk, petals round a heart. It turns a little to the light"""
    g = np.random.default_rng(seed)
    a0 = g.random() * TAU
    bow = np.array([np.cos(a0), 0, np.sin(a0)]) * high * .12
    way = np.array([m - [0, .05, 0], m + bow * .3 + [0, high * .55, 0], m + bow + [0, high, 0]])
    tube(p['cloth:leaf'], way, [.012 + r * .05, .010 + r * .03, .008 + r * .02], 3, 2., even)
    n = unit(up3(.25 + .5 * g.normal() * .4, 1., .55 + .4 * g.normal() * .4))
    n = n if looks is None else unit(np.asarray(looks) + [0, .25 - .3 * g.random(), 0])
    u = unit(np.cross(n, [.1, 0, 1.]))
    v = np.cross(n, u)
    k = way[-1] + n * r * .10
    a = np.arange(2 * petals + 1) * np.pi / petals + a0
    q = np.where(np.arange(2 * petals + 1) % 2, r, r * notch)
    e = k + np.outer(np.cos(a) * q, u) + np.outer(np.sin(a) * q, v) - np.outer(np.where(np.arange(2 * petals + 1) % 2, droop * r, 0), n)
    c = .86 + .2 * g.random()
    for i in range(2 * petals):
        for t, f in ((np.array([k, e[i], e[i + 1]]), c), (np.array([k, e[i + 1], e[i]]), c * .6)):
            up = np.cross(t[1] - t[0], t[2] - t[0]) @ n > 0
            p[of + ':' + dye].tris([t], [[[.3, .3], [.3 + .1 * np.cos(a[i]), .3 + .1 * np.sin(a[i])], [.3 + .1 * np.cos(a[i + 1]), .3 + .1 * np.sin(a[i + 1])]]], [np.array([[.72 * f, 0, 0, 0], [f, 0, 0, 0], [f, 0, 0, 0]])])
    lump(p[heart], k + n * .003, r * .34, n)
    return k + n * r * .2


def yard(p_):
    """what stands and blooms round the house. Also writes down where bees live and where they fly (game/village/bees/garden.json)"""
    import json
    import os
    h = H
    p = Pile()
    g = np.random.default_rng(24)
    high = lambda x, z: float(at.height(at.outof(h['at'], h['turn'], [[x, z]]), feet=False)[0]) - h['high']
    on = lambda x, z, y=0.: up3(x, high(x, z) + y, z)
    homes, blooms = [], []
    s = p['@']
    # flat stones from the steps to the road, each one where a foot falls
    for i, z in enumerate(np.arange(5.75, 9.3, .62)):
        x = .16 * np.sin(z * 1.7) - .05 * (z - 5)
        a = np.arange(8) * TAU / 8 + g.random()
        e = np.stack([np.cos(a) * (.40 + .08 * g.random()), np.sin(a) * .27], 1) * (1 + .10 * g.normal(size=(8, 1)))
        m = on(x, z)
        R = np.stack([np.concatenate([q, q[:1]]) for q in (m + np.stack([e[:, 0] * k, 0 * a + y, e[:, 1] * k], 1) for k, y in ((1.02, -.12), (1., .015), (.90, .035)))], 1)
        sheet(p['stone'], R, (R - m) * [1, 0, 1] + [0, .1, 0], c=np.tile(np.array([.5, .85, 1.])[None, :, None] * [1, 0, 0, 0], (9, 1, 1)))
        lid(p['stone'], m, 0., .035) if 0 else None
        for j in range(8):
            t = np.array([m + [0, .032, 0], R[j + 1, 2], R[j, 2]])
            p['stone'].tris([t if np.cross(t[1] - t[0], t[2] - t[0])[1] > 0 else t[::-1]], [t[:, [0, 2]] / 2.], [np.tile(shade(.92 + .1 * (i % 2)), (3, 1))])
    # the hives on their long stone
    c, t = np.cos(STAND['turn']), np.sin(STAND['turn'])
    along, out = up3(c, 0, -t), up3(t, 0, c)
    m = on(*STAND['at'])
    slab(p['stone'], m + [0, .40, 0], [3.1, .13, .74], STAND['turn'])
    for k in (-1.1, .08, 1.15):
        laid(p['field'], m + along * k + [0, .12, 0] + out * .02, np.arctan2(out[2], out[0]), .52, .52, .30, int(k * 10) + 40)
        slab(p['field'], m + along * k + [0, .14, 0] - out * .10, [.46, .46, .44], STAND['turn'], shade(.7))
    p.stops.append([m - along * 1.3 + [0, .3, 0], m + along * 1.3 + [0, .3, 0], .40])
    for x, r, tall_, k in HIVES:
        homes.append(hive(p, m + along * x + [0, .465, 0] + out * .02, r, tall_, np.arctan2(out[2], out[0]) + .06 * g.normal(), k, hat=k != 3))
    for i, (x, z, r, tall_) in enumerate(LOGS):                          # upright, a slate on top, a stone on the slate
        q = on(x, z)
        slab(p['stone'], q + [0, .04, 0], [r * 2.7, .16, r * 2.6], i * .4)
        turned(p['bark'], q, [(r * 1.08, .10), (r, .3), (r * .97, tall_)], 9, i, True, .05, 60 + i)
        slab(p['stone'], q + [0, tall_ + .03, 0], [r * 2.7, .05, r * 2.5], i * .7 + .2, tip=.05)
        turned(p['field'], q + [.04, tall_ + .05, 0], [(.10, 0), (.12, .05), (.06, .11)], 6, i, True, .12, i)
        o = unit(up3(.25 + .2 * i, 0, 1.))
        turned(p['iron:char'], q + o * (r + .004) + [0, .34, 0], [(.026, 0), (.026, .035)], 5, 0., True)
        slab(p['pale'], q + o * (r + .05) + [0, .325, 0], [.14, .02, .12], np.arctan2(o[0], o[2]))
        homes.append(q + o * (r + .12) + [0, .36, 0])
        p.stops.append([q, r * 1.2, None])
    # a stone bowl with pebbles in it, so that they can drink and not drown
    q = on(*BASIN)
    turned(p['stone'], q, [(.30, -.1), (.26, .10), (.22, .26), (.46, .42), (.50, .50), (.42, .50), (.34, .44)], 11, .2, False, .03, 5)
    lid(p['iron:blue'], q, .40, .465, 11, .2)
    for k in range(7):
        a = k * 2.4
        turned(p['field'], q + [np.cos(a) * .06 * k ** .8, .44, np.sin(a) * .06 * k ** .8], [(.055, 0), (.06, .025), (.03, .055)], 6, k, True, .15, k)
    p.stops.append([q, .50, None])
    blooms.append(q + [.05, .51, .05])
    # beside the door: a bench for the evening, and what one wants when it rains
    m = on(-1.9, 5.0)
    a, b = on(-2.75, 4.62), on(-1.55, 5.02)
    bench(p, a, b, .44, .36, 'pale')
    firewood(p, on(*(out_of(-.21) * (OUT + .13))[[0, 2]]), 1.5, .85, .42, np.pi / 2 + .21, 4)
    # beds: a ring of bloom round the wall, broader in front, with stones laid round it
    ways = [DOOR, -.21 % TAU]
    free = lambda w, z: min(abs(float(turn_to(w, k))) for k in ways) > z
    from craft import tall
    for k in range(64):
        w = TAU * (k + .5 * g.random()) / 64
        o = out_of(w)
        front = np.exp(-(float(turn_to(w, DOOR)) / 1.35) ** 2)
        if not free(w, .36) or (abs(float(turn_to(w, 2.02))) < .24):
            continue
        for row, (r, big) in enumerate(((OUT + .42, 1.15), (OUT + .78, .92), (OUT + 1.16, .74))):
            if row == 2 and g.random() > .25 + .75 * front:
                continue
            x, _, z = o * (r + .10 * g.normal())
            kind = [(plants.WEED, plants.LAVENDER, plants.LAVENDER, plants.POPPY), (plants.LAVENDER, plants.DAISY, plants.POPPY, plants.FLAT), (plants.DAISY, plants.FLAT, plants.CARROT, plants.POPPY)][row][int((k * .23 + g.random()) % 1 * 4)]
            tall_ = (.50 + .16 * g.random()) * big
            plants.clump(s, kind, on(x, z), (.60 + .2 * g.random()) * big, tall_, g.random() * 3, 3, 700 + k * 3 + row, .38)
            if kind is not plants.FLAT and kind is not plants.WEED and g.random() < .6:
                blooms.append(on(x, z, tall_ * .86))
    # flowers one could pick
    for k in range(32):
        w = DOOR + (-1) ** k * (.42 + 1.5 * g.random() ** 1.3)
        x, _, z = out_of(w) * (OUT + .50 + .85 * g.random())
        if abs(float(turn_to(w, 2.02))) < .24:
            continue
        dye, r, tall_, n = [('red', .055, .50, 5), ('cream', .050, .42, 8), ('ochre', .048, .46, 6), ('mauve', .055, .58, 5), ('blue', .042, .52, 6)][k % 5]
        blooms.append(blossom(p, on(x, z), tall_ * (.85 + .4 * g.random()), r * (.9 + .4 * g.random()), dye, k, n, 'cloth:ochre' if dye != 'ochre' else 'beam'))
    # giants at the wall, heavier than their necks
    for k, w in enumerate((.86, .72, .60, 2.62, 2.78, 5.0)):
        x, _, z = out_of(w) * (OUT + .50 + .12 * (k % 2))
        tall_ = 1.55 + .55 * g.random()
        q = blossom(p, on(x, z), tall_, .17 + .05 * g.random(), 'ochre', 90 + k, 11, 'beam:brown', .10, out_of(w + .2 * g.normal()), .74, 'fleece')
        blooms.append(q)
        for j in range(4):
            a = j * 2.3 + k
            o = out_of(a)
            plants.card(s, plants.CABBAGE, on(x, z, tall_ * (.25 + .16 * j)), np.cross([0, 1., 0], o) * .13, [[0, 0, 0], o * .16 + [0, .05, 0], o * .30 - [0, .03, 0]], .6, 1., .4)
    tall(p, [on(*(out_of(w) * (OUT + .34))[[0, 2]]) for w in (3.35, 3.5, 3.72, 5.35, 5.5, 5.62)], 7, 1.7)
    # islands of bloom in the grass before the hives and at the basin
    for k in range(34):
        c0 = [(-4.3, 5.7), (-7.9, .2), (4.9, 4.4), (6.7, .4), (-6.2, 5.9)][k % 5]
        x, z = np.array(c0) + g.normal(size=2) * [.62, .5]
        if np.hypot(x - BASIN[0], z - BASIN[1]) < .75 or np.hypot(x, z) > 9.2:
            continue
        kind = (plants.LAVENDER, plants.POPPY, plants.DAISY, plants.LAVENDER, plants.DAISY)[k % 5]
        tall_ = .42 + .16 * g.random()
        plants.clump(s, kind, on(x, z), .62, tall_, g.random() * 3, 3, 900 + k, .40)
        blooms.append(on(x, z, tall_ * .86))
    # roses climb where no window is
    for w, wide in ((5.62, 1.5), (3.42, 1.3)):
        P = lambda t_, y_: out_of(w - t_ * wide / 2 / OUT) * (OUT + .06) + up3(0, 2.25 - y_, 0)
        plants.climber(s, plants.ROSE, P, out_of(w), wide, 2.3, int(w * 10))
    m = np.eye(4)
    turn = np.radians(h['turn'])
    m[:3, :3] = [[np.cos(turn), 0, np.sin(turn)], [0, 1, 0], [-np.sin(turn), 0, np.cos(turn)]]
    m[:3, 3] = h['at'][0], h['high'], h['at'][1]
    p.into(p_, m)
    r3 = lambda q: [round(float(v), 3) for v in q]
    homes.append(p_door_hole())
    json.dump(dict(homes=[r3(q) for q in homes], blooms=[r3(q) for q in blooms]), open(os.path.join(at.HERE, '../../../game/village/bees/garden.json'), 'w'), separators=(',', ':'))
    return []


def p_door_hole():
    """where the wild ones come out, high over the door"""
    q = Pile()
    flight(q)
    return q.flight + out_of(HOLE[0]) * .15

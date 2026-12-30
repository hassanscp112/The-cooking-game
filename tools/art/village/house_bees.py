"""The beekeeper's house: a beehive one can live in. Its roof is one straw rope wound round and round and sewn with bramble, as a hive is, and it wears it like a hat:
over the door the brim is pushed up. Its wall is as thick as an arm is long, it stands on stones two steps above the meadow, and wild bees live in the roof above
the beekeeper: they fly in and out at a little hole over the door. The room comes from tools/shops/room_bees.py, what moves from game/village/bees/.
In the frame of the house: zero on the floor in the middle, +z out of the door. Angles run from +x (0) over +z (the door, a quarter) on."""
import numpy as np

import plan as at
from craft import lid, turned
from kit import step, stone, tube, unit
from shapes import ONE, PLAIN, Pile, beam_box, quad, sheet, slab

up3 = lambda x, y, z: np.array([x, y, z], float)
shade = lambda f: ONE * [f, 1, 1, 1]
even = lambda q, t, k: np.tile(ONE, (len(q), 1))
TAU = 2 * np.pi
H = at.HOUSES['bees']
IN, OUT = H['round'], H['round'] + H['wall']                 # the wall's inner and outer face
FOOT = -H.get('step', .36)                                     # the meadow lies so much lower than the floor
DOOR = np.pi / 2
W, SPRING, TOP = 1.36, 1.56, 2.24                              # the hole a cook walks through: how wide, where its arch begins, its highest point
IN_FROM = .27                                                  # so deep in the wall, from outside, the outer frame ends and that of the room begins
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


def wall(s, r, rows=ROWS, more=0., away=1., bulge=.05, c=1., seed=3, dent=.022):
    """a skin all round with a hole for the door and each window. away: 1 one looks at it from outside, -1 from inside"""
    g = np.random.default_rng(seed)
    wob = lambda a, y: r + away * (bulge * np.sin(np.pi * np.clip(y / 3., 0, 1)) + dent * (np.sin(3 * a + 2.1 * y + seed) + np.sin(5 * a - 1.7 * y) * .7))
    n = len(rows)
    up = lambda w, y: np.where(y > 2.3, 2.3 + (y - 2.3) / (rows[-1] - 2.3) * (under_roof(w, r) + .10 - 2.3), y)      # its upper edge follows the roof
    for a, b, what in pieces():
        if what is None:
            k = max(2, int(round((b - a) * r / .55)))
            A, Y = np.meshgrid(np.linspace(a, b, k + 1), rows, indexing='ij')
            f = np.minimum(1, np.minimum(np.arange(k + 1), np.arange(k + 1)[::-1]) / 1.)[:, None]      # at a flat piece both meet
            R = r + (wob(A, Y) - r) * f
            Y = up(A, Y)
            P = np.stack([np.cos(A) * R, Y, np.sin(A) * R], 2)
            sheet(s, P, out_of(A) * away, uv=np.stack([A * r, -Y], 2) / 2., c=np.tile(shade(c), (k + 1, n, 1)))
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
                sheet(s, m + X[..., None] * sd + Y[..., None] * [0, 1., 0], o * away, uv=np.stack([(a + b) / 2 * r - X * (b - a) / 2 / np.sin((b - a) / 2), -Y], 2) / 2., c=np.tile(shade(c), (3, len(low), 1)))
        else:
            y = rows
            t = np.linspace(half, -half, 5)[1:-1]
            e = np.concatenate([np.stack([0 * y + half, y], 1), np.stack([t, 0 * t + y[-1]], 1), np.stack([0 * y - half, y[::-1]], 1), np.stack([t[::-1], 0 * t + y[0]], 1), [[half, y[0]]]])
            e = raised(e)
            w = np.arctan2(e[:, 1] - what[0], e[:, 0])
            w = np.unwrap(w)
            q = np.stack([np.cos(w) * (what[1] + more), what[0] + np.sin(w) * (what[1] + more)], 1)
        L = [q, q + (e - q) * .30, q + (e - q) * .64, e]
        P = np.stack([m + x[:, :1] * sd + x[:, 1:] * [0, 1., 0] + o * away * (.0, .012, .016, 0)[i] for i, x in enumerate(L)], 1)
        uv = np.stack([np.stack([(a + b) / 2 * r - x[:, 0] * (b - a) / 2 / np.sin((b - a) / 2), -x[:, 1]], 1) for x in L], 1) / 2.
        sheet(s, P, o * away, uv=uv, c=np.tile(shade(c), (*P.shape[:2], 1)))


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
    n = 60
    a = np.linspace(0, TAU, n + 1)
    fat = LONG / ROPES
    for i in range(ROPES):
        wind = lambda x: (i + (x / TAU if 0 < i < ROPES - 1 else (x / TAU * (i == 0)) * 0)) / ROPES      # it climbs as it goes round
        t0 = i / ROPES
        k = n if i < 11 else n // 2 if i < 15 else n // 4
        A = np.linspace(0, TAU, k + 1)
        big = .105 * (1 + .16 * (np.random.default_rng(i).random(k + 1) - .5))
        big[-1] = big[0]
        P, N, C, V = [], [], [], []
        for v, o, dark in ((-.04, .1, .40), (.10, .66, .74), (.36, 1.0, .97), (.68, .92, 1.04), (.92, .38, .86), (1.04, -.1, .46)):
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
        many = int(TAU * r / .52)
        for j in range(many):
            w = (j + .5 * (i % 2) + .22 * g.random()) / many * TAU
            d = .020 / r
            e = [(w, .02, .5), (w + .035 / r, .36, 1.12), (w + .075 / r, .70, 1.06), (w + .10 / r, .99, .30)]
            L = np.array([[bell(x - d, t0 + v / ROPES, .105 * o + .012), bell(x + d, t0 + v / ROPES, .105 * o + .012)] for x, v, o in e])
            sheet(p['bark'], L, out_of(w) + [0, .4, 0], uv=np.stack(np.meshgrid([0, .02], [0, .05, .10, .15]), 2), c=np.tile(np.array([.7, 1., 1., .7])[:, None, None] * [1, 0, 0, 0], (1, 2, 1)))
    # its brim from below: straw, and the ends of the rafters it lies on
    under = lambda a, r: bell(a, np.interp(r, [OUT - .35, 5.16], [_t_at(OUT - .35), 0.]), -THICK * np.interp(r, [OUT - .3, 5.16], [1., .45]))
    rr = np.array([5.17, 4.95, 4.6, 4.25, OUT - .35])
    P = np.stack([bell(a, 0. * a, -.06)] + [under(a, r) for r in rr[1:]], 1)
    run = np.round(TAU * 4.6 / 2) * a / TAU
    sheet(p['reed'], P, np.array([0, -1., 0]), uv=np.stack([np.repeat(run[:, None], 5, 1), np.tile(np.array([0, .12, .3, .5, .75]), (n + 1, 1))], 2), c=np.tile(np.array([.80, .72, .62, .52, .4])[None, :, None] * [1, 0, 0, 0], (n + 1, 1, 1)))
    # here and there a loose straw hangs from the brim
    for k in range(0 if PLAIN[0] else 110):
        x, w, b = TAU * (k + g.random()) / 110, .0022 + .0016 * g.random(), .05 + .13 * g.random() ** 2
        m = bell(x, 0., .01) + [0, .02, 0]
        d = out_of(x) * b * .3 + out_of(x + np.pi / 2) * b * .5 * g.normal() + [0, -b, 0]
        t = np.array([bell(x - w, 0., .01) + [0, .02, 0], bell(x + w, 0., .01) + [0, .02, 0], m + d])
        for q in (t, t[::-1]):
            s.tris([q], [[[x, 0], [x + .01, 0], [x, .08]]], [np.array([[.7, 0, 0, 0]] * 2 + [[1.05, 0, 0, 0]])[:: 1 if q is t else -1]])
    if not PLAIN[0]:
        for i in range(26):                                        # rafters: they end under the brim
            w = (i + .5) / 26 * TAU
            e = [under(w, r) - [0, .055, 0] for r in (OUT - .25, 4.4, 4.92)]
            tube(p['beam'], e, [.062, .058, .050], 6, 2., lambda q, t, k: np.tile(shade(.62), (len(q), 1)), .10, i, close=True)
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
    e = [(q - nor * .035, front - .02), (q - nor * .02, front + .035), (q + nor * (wide - .03), front + .035), (q + nor * wide, front), (q + nor * wide, back)]
    T = np.stack([P(a, z) for a, z in e], 1)
    N = np.stack([P(a, z) for a, z in ((q - nor * .3, front), (q, front + 1), (q + nor * .1, front + 1), (q + nor * 1., front), (q + nor * 1., back))], 1) - T
    v = np.array([0, .05, .05 + wide, .09 + wide, .09 + wide + front - back])
    sheet(s, T, N, uv=np.stack([np.broadcast_to(v[None], (n, 5)) / 2 + .11 * seed, np.repeat(run[:, None], 5, 1) / 2], 2), c=np.tile(np.array([.55, .92, 1., .9, .6])[None, :, None] * [1, 0, 0, 0], (n, 1, 1)))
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


def leaf(p_):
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
    """where the door hangs, in the frame of the house: half way into the wall"""
    m, sd, o, _ = panel(DOOR - PANEL[0], DOOR + PANEL[0], OUT)
    return m + o * -.20 + sd * (W / 2 - FRAME - .012)


# ------------------------------------------------------------ all of it
def bees(h):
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
                w = (.34 + .34 * g.random()) * (1.15 if row == 0 else .9)
                w = min(w, (DOOR + TAU - .16 - x) * OUT)
                q = x + w / 2 / OUT
                laid(foot if g.random() < .7 else p['cobble'], out_of(q) * (OUT + .07 - .03 * row) + [0, y + tall / 2, 0], q, w * .97, tall * (.92 + .14 * g.random()), .30, int(g.integers(1 << 30)))
                x += w / OUT
    # the door: its frame, its threshold, two steps worn hollow
    m, sd, o, half = panel(DOOR - PANEL[0], DOOR + PANEL[0], OUT)
    q = outline('door', .0, 7)
    q[[0, -1], 1] -= .02
    bow(p['beam'], q, m, sd, o, FRAME, .05, -IN_FROM, seed=2, foot=0)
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
    q = np.stack([m for m in (hinge(),)])[0]
    p.lamps.append((q + [-.5, 1.6, .9], .35))
    chimney(p)
    flight(p)
    p.smoke.append([CHIMNEY[-1] + [0, .1, 0], .35])
    return p


def laid(s, m, a, w, tall, deep, seed):
    """a stone in a wall: broad face outwards, its edges knocked off"""
    g = np.random.default_rng(seed)
    o, sd = out_of(a), out_of(a - np.pi / 2)
    e = np.array([[-1, -1], [-.3, -1.06], [.35, -1.0], [1, -.92], [1.03, .1], [.94, .95], [.2, 1.05], [-.5, 1.], [-1, .90], [-1.05, -.1]]) * [w / 2, tall / 2]
    e = e * (1 + .07 * g.normal(size=e.shape))
    y = np.array([0, 1., 0])
    P = lambda q, z: m + q[:, :1] * sd + q[:, 1:] * y + o * z
    n = len(e)
    r = [P(e, -deep / 2), P(e, .02), P(e * [1 - .035 / w * 2, 1 - .035 / tall * 2], .058 + .02 * g.random()), P(e * .45, .075 + .03 * g.random())]
    R = np.stack([np.concatenate([x, x[:1]]) for x in r], 1)
    off = g.random(2)
    far = unit(e)
    uv = np.stack([np.concatenate([x, x[:1]]) for x in (e + far * .24, e + far * .07, e * .97, e * .45)], 1) / 2 + off
    f = .74 + .30 * g.random()
    sheet(s, R, (R - m) + o * .2, uv=uv, c=np.tile(np.array([.4, .72, 1., 1.])[None, :, None] * f * [1, 0, 0, 0], (n + 1, 1, 1)))
    k = P(np.zeros((1, 2)), .085 + .03 * g.random())[0]
    for i in range(n):
        s.tris([[k, r[3][(i + 1) % n], r[3][i]][:: -1 if np.cross(r[3][(i + 1) % n] - k, r[3][i] - k) @ o < 0 else 1]], [[off, off + e[(i + 1) % n] * .22, off + e[i] * .22]], [np.tile(shade(f), (3, 1))])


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

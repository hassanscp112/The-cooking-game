"""The inside of the two neighbours' house, from the inner wall face inwards. Metres in the house's own frame: zero on the floor in the middle, +z out of
the front doors, +x to the right for somebody who looks at the front from the street. Shapes with the tools of the shops (tools/shops/hand.py, parts.py).
Two people who agree about nothing live under one roof. Left everything has its place and a line drawn round it; right somebody has been building a boat
in the room for years, by now it is bigger than the door, so it hangs from the rafters and is a bed. Two homes, as one sees from the street: the wall between
them is shut from the floor to the straw, and each has a fire, a chimney, a table and a washing place of its own. Only the fires stand back to back.
    python3 make_two.py [--quick]        then import
Not a room_two.py beside the shops': here every stuff may be dyed, so it has a paint of its own (game/village/two/room.gdshader). Its openings are those in
tools/art/village/house_two.json."""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..', 'shops'), os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import hand
from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3
from tiles import NAMES

DYES = ('', 'red', 'ochre', 'blue', 'sage', 'pumpkin', 'cream', 'mauve', 'leaf', 'char', 'brown', 'snow', 'sky', 'rose', 'lime', 'night')      # DYES in game/village/two/room.gdshader


def _tris(self, p, u, tile, smooth=0, blend=None):
    """as in hand.py, but a tile may be dyed: 'linen:sage'"""
    p = np.asarray(p, float).reshape(-1, 3, 3)
    if not len(p):
        return
    n = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1)
    ok, k = n > 1e-9, len(p)
    a = (tile, tile, tile) if isinstance(tile, str) else tuple(tile) + (tile[-1],) * (3 - len(tile))
    dye = DYES.index(a[0].partition(':')[2])
    self.p.append(p[ok]), self.u.append(np.asarray(u, float).reshape(-1, 3, 2)[ok])
    self.t.append(np.tile([NAMES.index(q.partition(':')[0]) for q in a] + [dye], (k, 1))[ok])
    self.b.append((np.zeros((k, 3, 2)) if blend is None else np.asarray(blend, float).reshape(-1, 3, 2))[ok])
    self.s.append(np.full(k, smooth)[ok])


hand.Bag.tris = _tris
_lathe = hand.Bag.lathe


def _round(self, prof, n, *a, **k):
    """what is as wide as a mug or wider has at least twelve sides, wider than a plate sixteen: one sits right in front of it"""
    wide = max(q[0] for q in prof)
    return _lathe(self, prof, n if wide < .022 or n < 6 else max(n, 9 if wide < .034 else 12 if wide < .10 else 16), *a, **k)


hand.Bag.lathe = _round


def _barrel(self, at, r, h, n=12, tile='wood', hoop='iron', full=None, heap=.05, hoops=(.12, .84), open_=True, belly=1.12):
    """as in hand.py, but its hoops lie on the staves: there they sank in here and there, and looked torn"""
    Y, R = (0, .25, .5, .75, 1), np.array([1, 1 + (belly - 1) * .7, belly, 1 + (belly - 1) * .7, 1]) * r
    t = .022
    n = max(n, 16)
    self.lathe([*zip(R, np.array(Y) * h), (r - t, h), *([(r - t, h * .80), (.001, h * .80)] if open_ else [(r - t, h - .03), (.001, h - .03)])], n, at, tile, .002, 0.)
    for k in hoops:
        w = lambda y: float(np.interp(y / h, Y, R))
        y0, y1 = h * k - .06 * r - .008, h * k + .06 * r + .008
        self.lathe([(w(y0) - .004, y0), (w(y0) + .009, y0), (w(y1) + .009, y1), (w(y1) - .004, y1)], n, at, hoop, 0, 0.)
    if full:
        self.heap(np.asarray(at, float) + [0, h * .86, 0], r - t, r - t, heap, full, 3, n, 3, .012)


hand.Bag.barrel = _barrel
import foods  # noqa: E402
import rooms  # noqa: E402
from light import Door, Lamp  # noqa: E402
from household import home  # noqa: E402
from household.home import blade  # noqa: E402
from parts import braid, lantern, stones, string_of, wall  # noqa: E402

W, D, HALF, H = 7.0, 3.4, .20, 2.7                             # half as wide and half as deep as both homes together, half the wall between them, how high the walls are at the eaves
RIDGE = (5.95, 5.55)
# (from, to, low, high) along x in the front, along z in the gables
DOORS = ((-4.65, -3.35, 0, 2.15), (3.45, 4.75, 0, 2.10))
WINDOWS = dict(front=((-6.45, -5.45, 1.0, 1.95), (-2.55, -1.55, 1.0, 1.95), (1.35, 2.30, .95, 1.78), (5.75, 6.35, 1.22, 1.80)), left=((-.55, .45, 1.0, 1.95),), right=((.15, 1.15, 1.05, 1.90),))
FIRE = (-2.05, -.85, .34, 1.32)                                # the mouth of each hearth, along z. It goes a little into the wall, never through it
BACK = .06                                                     # how far from the wall's middle its back is
TABLES = ((-2.12, 1.0, 0.), (2.18, .98, .13))                  # the middle of each table, and how it is turned
DEEP = .27                                                     # so deep in the wall sits the glass, which belongs to the outside (house_two.py)


def roof(x, z):
    r = RIDGE[int(x > 0)]
    k = 1 - abs(z) / D
    return H + (r - H) * (k if x < 0 else k ** .92)


def pane(b, side, q):
    """a window seen from inside: its deep niche, open up to the glass, and what stands on the sill for both sides to see"""
    a, c, lo, hi = q
    f = {'front': lambda t, y, o: v3(t, y, D + o), 'left': lambda t, y, o: v3(-W - o, y, t), 'right': lambda t, y, o: v3(W + o, y, t)}[side]
    flip = side in ('front', 'left')
    s_left = f(a, 0, 0)[0] < 0
    plaster = 'plaster:snow' if s_left else 'plaster'
    def face(p, uv, tile, away):
        n = np.cross(np.subtract(p[1], p[0]), np.subtract(p[3], p[0]))
        if n @ away < 0:
            p, uv = p[::-1], uv[::-1]
        b.quads([p], [uv], tile)
    m = f((a + c) / 2, (lo + hi) / 2, DEEP / 2)
    for (t0, y0), (t1, y1), what in (((a, lo), (a, hi), plaster), ((c, lo), (c, hi), plaster), ((a, hi), (c, hi), 'wood')):
        p = [f(t0, y0, 0), f(t1, y1, 0), f(t1, y1, DEEP), f(t0, y0, DEEP)]
        L = math.hypot(t1 - t0, y1 - y0)
        face(p, [(0, 0), (0, L), (DEEP, L), (DEEP, 0)], what, m - np.mean(p, 0))
    s0, s1 = f(a - .06, lo - .02, 0), f(c + .06, lo - .02, 0)      # the sill comes out into the room
    out = unit(f(0, 0, 0) - f(0, 0, 1.))
    b.plank(s0 - out * DEEP / 2 + out * .05, s1 - out * DEEP / 2 + out * .05, DEEP + .14, .045, UP, 'warm' if s0[0] < 0 else 'wood', 6, .006, wob=.02 if s0[0] < 0 else .1)
    into = out
    b.doors.append(Door(f((a + c) / 2, (lo + hi) / 2, DEEP - .01), (f(c, 0, 0) - f(a, 0, 0)) / 2, (0, (hi - lo) / 2, 0), into, 2.4))
    if s_left:                                                 # half curtains, tied at the same height
        turn = math.atan2(out[0], out[2])
        home.curtains(b, f((a + c) / 2, hi + .07, -.004), c - a, hi - lo + .06, 'linen:ochre', 3, turn, cord='linen:cream')
    elif side == 'right':                                      # and here a cloth that somebody nailed up for one night
        rows = [[f(a + (c - a) * u + .05 * v * v, hi + .03 - v * (.42 + .26 * u) - .05 * math.sin(u * 3.1) * (1 - v), -.022 - .03 * v - .014 * math.sin(u * 9 + v * 2)) for u in np.linspace(-.06, 1.04, 9)] for v in np.linspace(0, 1, 5)]
        rag(b, np.array(rows), 'linen:mauve')


    y = lo + .004
    if s_left:                                                 # in the middle of each a pot with sage, one like the other
        home.plant(b, f((a + c) / 2, y, .10), .075, 'sage', 5, green='leaf:sage')
    elif side == 'right':                                      # and here what was put down for a moment
        candle(b, f(a + .16, y, .12), .05, .026, False)
        b.jar(f(a + .37, y, .13), .062, .17, 'glaze:pumpkin', 14, .5, .6)
        for i, (t, o) in enumerate(((.60, .10), (.69, .15), (.79, .08))):
            v = foods.model('onion')[0]
            foods.into(b, 'onion', place(f(a + t, y - v[:, 1].min(), o), i * 1.3))
    elif c - a > .8:
        o = Bag(12)
        o.take(small_boat(3, .42))
        b.take(o, place(f(a + .34, y + .062, .11), .22))         # the best of the small ones
        b.jar(f(c - .22, y, .12), .058, .15, 'clay', 14, .5, .62)
        for k in range(3):
            t = 2.1 * k + .4
            b.tube([f(c - .22, y + .10, .12), f(c - .22 + .05 * math.cos(t), y + .33 - .03 * k, .12 + .04 * math.sin(t))], .005, 5, 'warm')
    else:
        mug(b, f((a + c) / 2 - .08, y, .10), .040, .095, 'glaze:sky', 1.), b.lathe([(.020, 0), (.045, .006), (.052, .022), (.046, .022), (.001, .010)], 12, f((a + c) / 2 + .12, y, .12), 'wood')


def rag(b, rows, tile, back=True):
    """a cloth from a table of places"""
    if back:
        home.cloth(b, rows, tile, .003, hem=.02)
    else:
        P = np.asarray(rows, float)
        b.grid(P, np.stack([np.concatenate([np.zeros((len(P), 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1), np.concatenate([np.zeros((1, P.shape[1])), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)], 0)], -1), tile, b.group())


def pillow(b, at, half, tile, turn=0., tilt=0., roll=0., seed=0):
    """stuffed, its four corners drawn out, a seam all round. at: the middle of its underside"""
    s = Bag(seed + 9)
    hx, hy, hz = half
    q = np.sin(np.linspace(-.5, .5, 13) * math.pi)
    u, v = np.meshgrid(q, q)
    h = ((1 - u ** 4) * (1 - v ** 4)).clip(0) ** .55
    pull = .09
    X, Z = u * hx * (1 - pull * (1 - np.abs(v) ** 1.5)), -v * hz * (1 - pull * (1 - np.abs(u) ** 1.5))
    crease = 1 + .16 * SOFT(np.stack([X + seed, 0 * X, Z], -1), .09) + .10 * SOFT(np.stack([X, 0 * X + seed, Z], -1), .2)
    U = np.stack([u * hx, v * hz], -1)
    G = np.stack([X, hy + hy * h * crease, Z], -1)
    s.grid(G, U, tile, s.group()), s.grid(np.stack([X, hy - hy * h, Z], -1), U, tile, s.group(), flip=True)
    rim = np.concatenate([G[0, :-1], G[:-1, -1], G[-1, :0:-1], G[:0:-1, 0]])
    s.ring(rim[::2], .0045, 5, tile)
    b.take(s, place(at, turn, tilt, roll))


def crumple(b, at, rx, rz, high, tile, seed=0, n=30, rings=9):
    """cloth that was thrown down: ridges and hollows, no point"""
    A, R = np.meshgrid(np.linspace(0, TAU, n + 1), np.linspace(0, 1, rings + 1)[::-1])
    c = np.stack([np.cos(A), 0 * A + seed * 1.7, np.sin(A)], -1)
    wide = 1 + .20 * SOFT(c, .8) * R
    X, Z = np.cos(A) * R * rx * wide, -np.sin(A) * R * rz * wide
    p = np.stack([X + seed, 0 * X, Z], -1)
    ridge = 1 - 2 * np.abs(SOFT(p + [0, 3.1, 0], max(rx, rz) * .55))
    Y = high * (1 - R ** 2.6) * (.62 + .30 * ridge + .30 * SOFT(p, max(rx, rz) * .8)) + .10 * high * np.abs(SOFT(p, max(rx, rz) * .25)) * (R < .99)
    b.grid(np.stack([X, np.maximum(Y, 0), Z], -1) + np.asarray(at, float), np.stack([X, Z], -1) + b.r.random(2), tile, b.group())


def sack_of(b, at, r_, h, tile, seed=0, lean=0.):
    """stuffed full and tied with a cord, its mouth a ruff above it"""
    s = Bag(seed + 60)
    n = 28
    a = np.linspace(0, TAU, n + 1)
    rows = []
    for y, w, f in ((0, .74, .02), (.03, .95, .03), (.16, 1.06, .03), (.36, 1.02, .03), (.56, .88, .05), (.70, .60, .10), (.79, .27, .16), (.82, .20, .10), (.86, .30, .22), (.93, .46, .30), (.97, .50, .32), (.93, .30, .30), (.85, .06, .1)):
        q = np.stack([np.cos(a), 0 * a + y * 3 + seed, np.sin(a)], -1)
        w_ = r_ * w * (1 + f * np.sin(a * 9 + seed) + .10 * SOFT(q, .9) * (y < .7))
        rows.append(np.stack([np.cos(a) * w_, 0 * a + h * (y + (.03 * np.sin(a * 5 + seed) if y > .9 else 0)), np.sin(a) * w_ * .88], -1))
    s.grid(np.array(rows), np.stack(np.meshgrid(a * r_, np.linspace(0, -h * 1.3, len(rows))), -1), tile, s.group(), flip=True)
    t = a[:-1]
    for k in range(3):
        s.ring(np.stack([np.cos(t) * r_ * .225, 0 * t + h * .815 + .010 * (k - 1), np.sin(t) * r_ * .20], 1)[::2], .006, 5, 'rope')
    b.take(s, place(at, seed * 1.3, lean, lean * .6))
    b.drum((at[0], h * .4, at[2]), r_ * .95, h * .4)


def basket(b, at, r_, deep, tile, seed=0):
    """woven, hangs by its handle on a peg. at: the peg, on a wall that looks to +x"""
    s = Bag(seed + 80)
    n, m = 32, int(deep / .020) + 4
    q = np.linspace(0, 1, m)
    a = np.linspace(0, TAU, n + 1)
    wide = r_ * np.interp(q, [0, .12, .3, 1.], [.62, .80, .88, 1.])
    weave = np.array([[.0045 * (1 if (i + j) % 4 < 2 else -1) for j in range(n + 1)] for i in range(m)])
    for sign, off in ((1, 0.), (-1, -.012)):                   # outside and inside
        w = wide[:, None] + weave * sign + off
        P = np.stack([np.cos(a) * w, np.repeat((q * deep)[:, None], n + 1, 1) + (0 if sign > 0 else .012), np.sin(a) * w], -1)
        s.grid(P, np.stack(np.meshgrid(a * r_, q * deep), -1), tile, 0, flip=sign > 0)
    s.lathe([(r_ * .62, 0), (.001, .002)], 20, (0, 0, 0), tile, .003), s.lathe([(r_ * .61, .012), (.001, .014)], 20, (0, 0, 0), tile, .003)
    t = a[:-1:2]
    for k, y in enumerate((deep, deep - .012)):
        s.ring(np.stack([np.cos(t) * (r_ + .004 * (1 - k)), 0 * t + y, np.sin(t) * (r_ + .004 * (1 - k))], 1), .009, 6, tile, .06)
    f = np.linspace(0, math.pi, 13)                            # its handle
    s.tube(np.stack([np.cos(f) * r_, deep + np.sin(f) * r_ * .75, 0 * f], 1), .009, 6, tile)
    x, y, z = at
    top = deep + r_ * .75 - .009
    out = r_ * .74 + .02
    b.take(s, place((x + out, y + .012 - top, z), 0, 0, .03) @ np.diag([.74, 1, 1, 1.]) @ place((0, 0, 0), math.pi / 2))
    b.tube([(x - .03, y - .012, z), (x + out + .03, y + .008, z), (x + out + .055, y + .022, z)], [.014, .011, .010], 8, 'bark')
    b.stop((x + out, y - top + deep / 2, z), (out, deep / 2, r_))


def herbs(b, at, long, tile, seed=0, bloom=None):
    """a bunch hung up to dry, heads down: a dozen stalks with their leaves, a cord round them"""
    r = np.random.default_rng(300 + seed)
    at = np.asarray(at, float)
    b.tube([at + UP * .10, at + v3(.004, .05, 0), at], .0035, 5, 'rope')
    for k in range(3):
        t = np.linspace(0, TAU, 11)[:-1]
        b.ring(at + np.stack([np.cos(t) * .017, 0 * t - .012 - .006 * k, np.sin(t) * .017], 1), .0036, 5, 'rope')
    for k in range(10):
        a, f = 2.4 * k, math.sqrt((k + .5) / 10)
        o = v3(math.cos(a), 0, math.sin(a))
        l = long * r.uniform(.82, 1.08) * (1.06 - .16 * f)
        line = b.bend([at + o * .010 * f + UP * r.uniform(.02, .04), at + o * .012 * f - UP * .03, at + o * long * .16 * f - UP * l * .6, at + o * long * .27 * f - UP * l], 3)
        b.tube(line, np.linspace(.0026, .0012, len(line)), 4, 'straw')
        for j in range(7):
            q = .30 + .70 * j / 6
            i = q * (len(line) - 1)
            c = line[int(i)] + (line[min(int(i) + 1, len(line) - 1)] - line[int(i)]) * (i % 1)
            t = a + 2.4 * j
            d = unit(v3(math.cos(t) * .75, -1, math.sin(t) * .75))
            blade(b, c, d, unit(v3(math.cos(t), .4, math.sin(t))), long * .22 * r.uniform(.8, 1.15), long * .085, bloom if bloom and j > 4 else tile, .15, 2)


def hood_on_peg(b, at, out, tile, long=.52, seed=0, fat=1., opening=True):
    """a hood with its cape, hung up by its tip loop: a limp bag, dark inside, its tip flops over to one side"""
    r = np.random.default_rng(seed)
    at, out = np.asarray(at, float), unit(out)
    side = np.cross(UP, out)
    prof = ((.0, .030), (.06, .060), (.16, .095), (.27, .105), (.36, .112), (.46, .140), (long, .155))
    n = 23
    P = []
    for y, w in ((np.interp(q, *zip(*[(i, p[0]) for i, p in enumerate(prof)])), np.interp(q, *zip(*[(i, p[1]) for i, p in enumerate(prof)]))) for q in np.linspace(0, len(prof) - 1, 13)):
        a = np.linspace(-.5, .5, n) * math.pi
        k = 1 + .10 * np.sin(a * 7 + seed) * step(.2, .5, y) + .03 * np.sin(a * 3 + y * 22 + seed)
        P.append(at - UP * y + side * (np.sin(a) * w * fat * k)[:, None] + out * (np.cos(a) * w * .62 * fat * k + .012)[:, None])
    rag(b, np.array(P)[::-1], tile, False)
    if opening:                                                  # never two side by side: they would look at one
        q = at - UP * .20 + out * .078 * fat                             # where a face would look out it is dark
        t = np.linspace(0, TAU, 19)
        e = q + side * (np.sin(t) * .052)[:, None] + UP * (np.cos(t) * .075)[:, None] + out * (.012 - .012 * np.abs(np.sin(t)) ** 1.5)[:, None]
        p = np.stack([np.repeat((q + out * .008)[None], 18, 0), e[1:], e[:-1]], 1)
        if np.cross(p[0, 1] - p[0, 0], p[0, 2] - p[0, 0]) @ out < 0:
            p = p[:, ::-1]
        b.tris(p, np.zeros((18, 3, 2)) + .3, 'coal')
        b.ring(e[:-1] + out * .002, .0075, 6, tile)               # its hem
    b.tube([at - UP * .03 + out * .02, at + UP * .02 + out * .05 + side * .02, at - UP * .03 + out * .075 + side * .07, at - UP * .11 + out * .08 + side * .085], [.034, .032, .024, .006], 12, tile)      # the tip


def clog(b, at, turn, tile='warm', size=1., lie=False):
    at = np.asarray(at, float)
    kind = 'slipper' if 'wool' in tile else 'boot' if tile == 'leather' else 'clog'
    b.count_ = getattr(b, 'count_', 0) + 1
    o = v3(math.sin(turn), 0, math.cos(turn)) * .13 * size      # home.shoe wants the heel's place, here it is the middle's
    home.shoe(b, at - o + UP * (.05 if lie else 0), kind, tile, b.count_, turn, size, b.count_ % 2 == 0, 0., 1.45 if lie else 0.)


def spoon(b, top, long, r, tile='warm', out=(1, 0, 0), kind=0):
    """hangs from its nail, wooden"""
    top, out = np.asarray(top, float), unit(out)
    side = np.cross(UP, out)
    c = top - UP * long
    b.plank(top, c + UP * r * .8, .016, .010, out, tile, 1, wob=.1)
    t = np.linspace(0, TAU, 9)[:-1]
    ring = lambda q, o: c + side * (np.cos(t) * q * .8)[:, None] + UP * (np.sin(t) * q)[:, None] + out * o
    a, e = ring(r, .004), ring(r * .72, -.004)
    k, j = np.arange(8), (np.arange(8) + 1) % 8
    uv = np.zeros((8, 4, 2)) + np.stack([np.stack([t[k], 0 * k], 1), np.stack([t[k] + .1, 0 * k], 1), np.stack([t[k] + .1, 0 * k + .05], 1), np.stack([t[k], 0 * k + .05], 1)], 1) * .1
    q = np.stack([a[k], a[j], e[j], e[k]], 1)
    f = np.cross(q[0, 1] - q[0, 0], q[0, 3] - q[0, 0]) @ out > 0
    b.quads(q, uv, tile, flip=not f)
    m = np.repeat((c - out * .010)[None], 8, 0)
    tri = np.stack([m, e[k], e[j]], 1)
    f = np.cross(tri[0, 1] - tri[0, 0], tri[0, 2] - tri[0, 0]) @ out > 0
    b.tris(tri if f else tri[:, ::-1], np.zeros((8, 3, 2)) + .2, 'wood')
    b.quads(np.stack([a[k], a[j], a[j] - out * .012, a[k] - out * .012], 1), uv, tile, flip=not f)


def chalk(b, pts, r=.005, tile='flour', closed=True):
    """a line drawn on a wall or on wood"""
    p = np.asarray(pts, float)
    p = np.concatenate([p, p[:1]]) if closed else p
    for a, c in zip(p[:-1], p[1:]):                            # in short strokes: one long line would be thinned to pieces
        n = max(1, int(np.linalg.norm(c - a) / .10))
        g = unit(c - a) * .0009                                # and none touches the next
        for k in range(n):
            b.tube([a + (c - a) * (k / n) + g, a + (c - a) * ((k + 1) / n) - g], r, 4, tile, caps=False)


def plate(b, at, r, tile, lean=None):
    """lean: it stands and leans back, and looks this way"""
    band = 'glaze:cream' if tile == 'glaze:sky' else 'glaze:sky'
    for t, prof in ((tile, ((.50, 0), (.97, .20), (1., .225), (.985, .25), (.90, .215))), (band, ((.90, .215), (.80, .170))), (tile, ((.80, .170), (.66, .105), (.55, .050), (.30, .038), (.001, .036)))):
        b.lathe([(r * x, r * y) for x, y in prof], 22, at, t, 0, axis=lean)


def mug(b, at, r, h, tile, turn=0., what=None):
    b.lathe([(r * .92, 0), (r, h * .5), (r * .95, h), (r * .95 - .008, h), (r * .9 - .008, h * .3), (.001, h * .3)], 10, at, tile, .01)
    at = np.asarray(at, float)
    o = v3(math.cos(turn), 0, -math.sin(turn))
    b.tube(b.bend([at + o * r * .94 + UP * h * .82, at + o * (r + .030) + UP * h * .72, at + o * (r + .026) + UP * h * .34, at + o * r * .95 + UP * h * .22], 2), .0065, 4, tile)


def loaf(b, at, turn, size=1., cut=False):
    s = Bag(3)
    x = np.linspace(-.14, .02 if cut else .14, 8)
    k = np.sqrt(np.clip(1 - (x / .145) ** 2, 0, 1)) ** .8
    a = np.linspace(0, math.pi, 8)
    P = np.array([[(xi, .004 + math.sin(t) * .085 * q, math.cos(t) * .075 * q) for t in a] for xi, q in zip(x, k)])
    P = P + SOFT(P, .05)[..., None] * .006
    s.grid(P, np.stack(np.meshgrid(a * .08, x), -1), 'leather:ochre', s.group(), flip=True)
    if cut:
        q = P[-1]
        i = np.array([(0, j, j + 1) for j in range(1, 7)])
        s.tris(q[i], q[i][..., [2, 1]], 'flour:cream'), s.tris(q[i[:, ::-1]], q[i[:, ::-1]][..., [2, 1]], 'flour:cream')
    b.take(s, place(at, turn, 0, 0, size))


def candle(b, at, h, r=.018, lit=True):
    at = np.asarray(at, float)
    b.lathe([(r * 1.9, 0), (r * 2.0, .006), (r * 1.2, .012), (r, .03), (r * .95, h), (.001, h - .003)], 8, at, 'flour:cream', .05)
    b.tube([at + UP * (h - .004), at + UP * (h + .012)], .0025, 3, 'coal')
    if lit:
        b.lathe([(.001, h + .010), (.008, h + .022), (.006, h + .036), (.001, h + .056)], 6, at, 'horn', 0)


def shavings(b, places, tile='wood:cream'):
    """curls that fell from the plane"""
    r = b.r
    for x, y, z in places:
        n, a0 = 6, r.uniform(0, TAU)
        k = r.uniform(.012, .026)
        w = r.uniform(.010, .022)
        s = v3(math.cos(a0), 0, math.sin(a0))
        o = np.cross(s, UP)
        t = np.linspace(0, r.uniform(3.5, 6.), n)
        P = np.array([[v3(x, y, z) + o * (math.cos(q) * k * (1 - .06 * i) + .01 * i) + UP * (math.sin(q) * k * (1 - .06 * i) + k) + s * (e * w + .006 * i) for e in (-1, 1)] for i, q in enumerate(t)])
        U = np.stack(np.meshgrid([0, 2 * w], t * k), -1)
        b.grid(P, U, tile, 0), b.grid(P, U, tile, 0, flip=True)


# ============================================================ the room between the walls: shell, fires, tables
def shell(b):
    front = lambda x0, x1: [(x1 - q[1], x1 - q[0], q[2], q[3]) for q in DOORS + WINDOWS['front'] if q[0] > x0 and q[1] < x1]
    for k, (x0, x1, tile, bulge) in enumerate(((-W, -HALF, 'plaster:snow', .012), (HALF, W, 'plaster', .045))):
        s = -1 if k == 0 else 1
        up = lambda t, s=s: roof(s, D - t) if s < 0 else roof(s, t - D)
        wall(b, (x0, 0, -D), (1, 0, 0), x1 - x0, H, tile, bulge=bulge, seed=1 + 10 * k)
        wall(b, (x1, 0, D), (-1, 0, 0), x1 - x0, H, tile, front(x0, x1), bulge=bulge, seed=4 + 10 * k)
        out = [(D - q[1], D - q[0], q[2], q[3]) for q in WINDOWS['left']] if k == 0 else [(q[0] + D, q[1] + D, q[2], q[3]) for q in WINDOWS['right']]
        mid = [(q[0] + D, q[1] + D, q[2], q[3]) for q in (FIRE,)] if k == 0 else [(D - q[1], D - q[0], q[2], q[3]) for q in (FIRE,)]
        if k == 0:
            wall(b, (x0, 0, D), (0, 0, -1), 2 * D, H, tile, out, bulge=bulge, top=lambda t: roof(-1, D - t), seed=3)
            wall(b, (x1, 0, -D), (0, 0, 1), 2 * D, H, tile, mid, bulge=bulge, top=lambda t: roof(-1, t - D), seed=2)
        else:
            wall(b, (x1, 0, -D), (0, 0, 1), 2 * D, H, tile, out, bulge=bulge, top=lambda t: roof(1, t - D), seed=12)
            wall(b, (x0, 0, D), (0, 0, -1), 2 * D, H, tile, mid, bulge=bulge, top=lambda t: roof(1, D - t), seed=13)
    b.stop((0, 1.35, 0), (HALF, 1.35, D))                      # feet don't go through the wall between them, only the outer walls are known to the land
    for q in WINDOWS['front']:
        pane(b, 'front', q)
    for side in ('left', 'right'):
        for q in WINDOWS[side]:
            pane(b, side, q)
    for q in DOORS:                                              # seldom open for long: a little of the day is enough
        b.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, D + .02), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, -1), .55))
    # dirt creeps up the walls on the right, on the left somebody wipes
    b.soil(lambda p, f, t: (np.where(p[:, 0] > HALF - .01, .85, .0) * step(.34, .02, p[:, 1] + .12 * SOFT(p, .5) + .05 * SOFT(p, .14)) * (np.abs(f[:, 1]) < .5), None), 'mud')
    # straw over all of it, on rafters that stand in pairs
    for k, (x0, x1, n) in enumerate(((-W, -HALF, 8), (HALF, W, 7))):
        r = np.random.default_rng(7 + k)
        s_ = -1 if k == 0 else 1
        for s in (-1, 1):
            X, T = np.meshgrid(np.linspace(x0 - .05, x1 + .05, 12), np.concatenate([[-.06], np.linspace(0, 1, 8)]))
            P = np.stack([X, np.array([[roof(s_, s * D * (1 - max(t, 0))) - (.05 if t < 0 else 0) for _ in range(12)] for t in T[:, 0]]), s * D * (1 - T)], -1)
            P[..., 1] += (.05 if k == 0 else .16) * SOFT(P, .5) + .02
            b.grid(P, np.stack([X, -T * 4.6], -1), 'straw', b.group(), flip=s > 0)
        at_ = np.linspace(x0 + .35, x1 - .35, n) + (0 if k == 0 else r.uniform(-.12, .12, n))
        for x in at_:
            for s in (-1, 1):
                e = lambda: 0 if k == 0 else r.uniform(-.06, .06)
                a, c = v3(x + e(), H - .05, s * (D + .02)), v3(x + e(), RIDGE[k] - .12, s * .02)
                if k == 0:
                    b.plank(a, c, .11, .13, unit((0, D, s * (RIDGE[k] - H))), 'warm', 2, .008, 0, .04)
                else:                                            # on the right they are only branches, with their bark
                    m = (a + c) / 2 + v3(r.uniform(-.09, .09), .17 + r.uniform(-.03, .03), 0)
                    b.tube(b.bend([a, m, c], 3), np.linspace(.085, .055, 7), 6, 'bark', wob=.12)
        for s in (-1, 1):
            b.plank((x0, H - .02, s * (D - .07)), (x1, H - .02, s * (D - .07)), .15, .13, UP, 'warm' if k == 0 else 'wood', 4, .02, 0, .05 if k == 0 else .2)
        b.rafters.append(at_)


def floors(b):
    r = np.random.default_rng(21)
    # left: scrubbed boards, one like the other
    b.quads([[(-W, -.03, D), (HALF, -.03, D), (HALF, -.03, -D), (-W, -.03, -D)]], [[(-W, D), (HALF, D), (HALF, -D), (-W, -D)]], 'dark')
    n = 31
    e = np.linspace(-W, -HALF, n + 1)
    for i in range(n):
        x = (e[i] + e[i + 1]) / 2
        b.plank((x, -.014, -D - .02), (x, -.014, D + .02), e[i + 1] - e[i] - .007, .028, UP, 'grey:cream', 2, .004, wob=.015)
    # right: stones as they came out of the field, earth between them
    X, Z = np.meshgrid(np.linspace(HALF - .02, W, 14), np.linspace(-D, D, 14))
    b.grid(np.stack([X, -.028 + .012 * SOFT(np.stack([X, X * 0, Z], -1), .6), Z], -1)[::-1], np.stack([X, Z], -1)[::-1], 'mud', b.group())
    stones(b, HALF, W, -D, D, .66, 'flag', 5, .05, 0., .05, .018, rows=False, uneven=.010, keep=lambda m: r.random() > .06)
    for q, t in ((DOORS[0], 'grey:cream'), (DOORS[1], 'flag')):      # the thresholds, as deep as the wall
        x0, x1 = q[:2]
        if t == 'flag':
            b.slab([(x0, D), (x1, D), (x1, D + .42), (x0, D + .42)], -.05, .004, 'flag', bev=.01)
        else:
            b.plank((x0, -.012, D + .20), (x1, -.012, D + .20), .44, .034, UP, 'grey:cream', 2, .005, wob=.02)


def fires(b):
    r = np.random.default_rng(31)
    z0, z1, lo, hi = FIRE
    zm = (z0 + z1) / 2
    # two hearths, back to back with the wall between them. On the left its stones are cut and laid by the string, on the right they are what lay about
    for s, tile, out in ((-1, 'slab', .46), (1, 'fieldstone', .56)):
        x0, x1 = s * HALF, s * (HALF + out)
        for za, zb in ((z0 - .30, z0), (z1, z1 + .30)):          # the cheeks
            y = 0.
            k = 0
            b.box(((x0 + x1) / 2 - s * .03, hi / 2, (za + zb) / 2), (out / 2 - .02, hi / 2, .13), 'coal')      # nobody looks through a joint
            while y < hi - .01:
                h = min(.24 if s < 0 else r.uniform(.15, .30), hi - y)
                if hi - y - h < .10:
                    h = hi - y
                j = 0 if s < 0 else r.uniform(-.03, .03)
                b.box(((x0 + x1) / 2 + j * s, y + h / 2, (za + zb) / 2 + (0 if s < 0 else r.uniform(-.015, .015))), (out / 2, h / 2 - .004, .15 + (0 if s < 0 else r.uniform(-.01, .02))), tile, 0, .014, .02 if s < 0 else .12)
                y += h
                k += 1
        b.box(((x0 + x1) / 2 + s * .05, lo / 2, zm), (out / 2 + .05, lo / 2, (z1 - z0) / 2), tile, 0, .012, .03)      # the hearth's floor
        b.box((x1 + s * .20, .055, zm), (.24, .055, (z1 - z0) / 2 + .30), 'slab' if s < 0 else 'flag', 0, .02, .02 if s < 0 else .10)
        b.plank((x1 + s * .03, hi + .09, z0 - .40), (x1 + s * .03, hi + .09, z1 + .40), .30, .20, UP, 'warm' if s < 0 else 'wood', 3, .02, .0 if s < 0 else .05, .02 if s < 0 else .2, ends='end')      # the mantel beam
        # the hood over it, up through the roof
        prof = ((hi + .16, out - .05, .82), (2.05, out - .10, .72), (3.0, .26, .42), (4.0, .24, .36), (5.7, .24, .34))
        if s > 0:
            prof = ((hi + .16, out - .05, .86), (1.8, out - .02, .80), (2.5, .42, .56), (3.2, .34, .44), (4.2, .34, .40), (5.5, .32, .38))
        P = []
        for y, dx, hz in prof:
            c = .06 if s < 0 else .16
            q = [(x0, -hz), (x0 + s * (dx - c), -hz), (x0 + s * dx, -hz + c), (x0 + s * dx, 0), (x0 + s * dx, hz - c), (x0 + s * (dx - c), hz), (x0, hz)]
            P.append([v3(x + (0 if s < 0 else s * .035 * SOFT(v3(x, y, z) * 1., .5) * (abs(x - x0) > .1)), y, zm + z) for x, z in q])
        P = np.array(P)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[0], axis=0), axis=1))])
        U = np.stack(np.meshgrid(L, [-q[0] for q in prof]), -1)
        b.grid(P, U, 'plaster:snow' if s < 0 else 'fieldstone', b.group() if s < 0 else 0, flip=s > 0)
        b.quads([[(x0, hi, z0), (x1, hi, z0), (x1, hi, z1), (x0, hi, z1)]], [[(0, 0), (out, 0), (out, 1.2), (0, 1.2)]], 'coal', flip=s < 0)
        b.stop((s * (HALF + out / 2), 1.2, zm), (out / 2, 1.2, (z1 - z0) / 2 + .30))
        b.stop((s * (HALF + out + .20), .055, zm), (.24, .055, (z1 - z0) / 2 + .30))
    for s in (-1, 1):
        w0, w1, f = s * BACK, s * HALF, s < 0
        for z in (z0, z1):                                     # its sides and its back in the wall, black with soot
            b.quads([[(w0, lo - .05, z), (w1, lo - .05, z), (w1, hi, z), (w0, hi, z)]], [[(0, 0), (.2, 0), (.2, 1), (0, 1)]], 'coal', flip=(z == z1) != f)
        b.quads([[(w0, lo - .05, z0), (w0, lo - .05, z1), (w0, hi, z1), (w0, hi, z0)]], [[(0, 0), (1.2, 0), (1.2, 1), (0, 1)]], 'slab', flip=not f)
        b.quads([[(w0, hi, z0), (w1, hi, z0), (w1, hi, z1), (w0, hi, z1)]], [[(0, 0), (.2, 0), (.2, 1.2), (0, 1.2)]], 'coal', flip=f)
        b.quads([[(w0, lo, z1), (w1, lo, z1), (w1, lo, z0), (w0, lo, z0)]], [[(0, 0), (.2, 0), (.2, 1.2), (0, 1.2)]], 'coal', flip=f)
        x = s * .33
        b.mark('embers_' + 'l r'[s + 1], (x, lo + .06, zm), 0), b.mark('fire_' + 'l r'[s + 1], (x, lo + .07, zm), 0)
    b.soil(lambda p, f, t: (.95 * (np.abs(p[:, 0]) < HALF + .36) * (p[:, 2] > z0 - .05) * (p[:, 2] < z1 + .05) * (p[:, 1] < hi + .02) * (p[:, 1] > .2), None), 'coal')
    for s in (-1, 1):                                          # the embers after the soot, or it would lie on them too
        b.heap((s * .36, lo - .01, zm), .26, .46, .10, 'coal:brown', 4 + s, 16, 5, .03)
    # left: two logs on two iron dogs and one on top, their ends in one line
    for dx, y in ((-.075, .515), (.075, .515), (0, .625)):
        b.tube([(-.35 + dx, y, zm - .31), (-.35 + dx, y, zm + .31)], [.060, .060], 8, 'bark', wob=.05)
    for z in (zm - .22, zm + .22):
        b.plank((-.60, lo + .10, z), (-.16, lo + .10, z), .030, .026, UP, 'iron', wob=.02)
        for x in (-.58, -.18):
            b.plank((x, lo - .01, z), (x, lo + .10, z), .030, .026, (1, 0, 0), 'iron', wob=.02)
        b.tube([(-.60, lo + .09, z), (-.61, lo + .30, z)], [.013, .011], 6, 'iron'), b.lathe([(.001, 0), (.022, .012), (.022, .026), (.001, .040)], 7, (-.61, lo + .295, z), 'iron')
    # right: whatever burns, one end in the fire
    for x, y, z, a, tip, long in ((.36, .46, zm + .05, 1.35, .10, .34), (.40, .52, zm - .20, .75, .26, .30), (.38, .52, zm + .24, 2.35, .20, .27), (.30, .57, zm - .02, 1.75, .05, .24)):
        d = v3(math.cos(a), tip, -math.sin(a))
        b.tube([v3(x, y, z) - d * long, v3(x, y, z) + d * long], [.062, .050], 7, 'bark', wob=.14)
    # and dinner hangs over it, on a chain out of the chimney
    y = .82
    pot(b, (.42, y, zm), 'iron', 1.)
    b.tube(b.bend([(.42, y + .20, zm - .185), (.42, y + .33, zm - .13), (.42, y + .37, zm), (.42, y + .33, zm + .13), (.42, y + .20, zm + .185)], 3), .009, 5, 'iron')
    b.tube(b.bend([(.42, y + .37, zm + .02), (.42, y + .345, zm), (.42, y + .37, zm - .025), (.42, y + .42, zm), (.42, y + .60, zm)], 3), .011, 5, 'iron')


def pot(b, at, tile, size, ladle=None):
    """full of dinner. size 1 is as wide as two hands are long"""
    x, y, z = at
    q = size
    b.lathe([(.12 * q, .0), (.165 * q, .03 * q), (.190 * q, .11 * q), (.185 * q, .19 * q), (.172 * q, .215 * q), (.187 * q, .225 * q), (.187 * q, .24 * q), (.168 * q, .24 * q), (.160 * q, .20 * q), (.172 * q, .15 * q), (.001, .148 * q)], 16, at, tile, .006)
    b.heap((x, y + .160 * q, z), .170 * q, .170 * q, .016, 'amber:ochre', 3, 14, 3, .008)
    for i, (kind, px, pz, sz) in enumerate((('carrot', .05, .06, .75), ('mushroom', -.07, .03, .85), ('potato', .02, -.09, .65), ('carrot', -.06, -.08, .65), ('mushroom', .09, -.03, .75))):
        foods.into(b, kind, place((x + px * q, y + .172 * q, z + pz * q), i * 1.3, .4, .5, sz * q))
    if ladle:
        o = unit(v3(*ladle))
        c = v3(x, y + .24 * q, z) + o * v3(.12, 0, .12)
        b.tube([c - o * .10, c + o * .24], [.007, .008], 5, 'warm')


def tables(b):
    y = .74
    for k, make in enumerate((left_table, right_table)):
        x, z, turn = TABLES[k]
        o = Bag(33 + k)
        o.rafters = []
        make(o, y)
        m = place((x, 0, z), turn)
        b.take(o, m)
        for kind, at, *rest in o.solid:
            b.solid.append([kind, [float(q) for q in (m @ [*at, 1])[:3]], *(rest if kind == 'drum' else (rest[0], rest[1] + turn))])


def left_table(b, y):
    """five boards, square, and everything on it has its place"""
    L, half = .78, .46
    for i in range(5):
        z = -half + (i + .5) * 2 * half / 5
        b.plank((-L, y - .019, z), (L, y - .019, z), 2 * half / 5 - .003, .038, UP, 'warm', 2, .005, wob=.006)
    for s in (-1, 1):
        b.plank((-L + .08, y - .088, s * (half - .07)), (L - .08, y - .088, s * (half - .07)), .10, .028, (0, 0, 1), 'warm', 1, .003, wob=.01)
        b.plank((s * (L - .08), y - .088, -half + .07), (s * (L - .08), y - .088, half - .07), .10, .028, (1, 0, 0), 'warm', 1, .003, wob=.01)
        for x in (-L + .09, L - .09):
            b.plank((x, 0, s * (half - .08)), (x, y - .04, s * (half - .08)), .075, .075, (1, 0, 0), 'warm', 1, .006, wob=.01, taper=1.12)
    b.stop((0, y / 2, 0), (L, y / 2, half))
    x = -.40
    for s in (-1, 1):                                          # one place here, one over there, just alike
        z = s * .285
        b.box((x, y + .004, z), (.17, .003, .135), 'linen:sage', 0, 0, 0)
        plate(b, (x, y + .008, z), .105, 'glaze:cream')
        b.bowl((x, y + .020, z), .072, .050, 'glaze:cream', 13, .5, .007)
        b.plank((x + .135, y + .011, z - .08), (x + .135, y + .011, z + .08), .018, .008, UP, 'warm', wob=.02)
        mug(b, (x - .22, y, z - s * .06), .036, .085, 'glaze:cream', math.pi / 2)
    b.bowl((x, y, 0), .050, .035, 'wood', 11), b.heap((x, y + .022, 0), .038, .038, .012, 'flour:snow', 1, 9, 2, .003)      # the salt, the flowers and the pot stand in one line
    b.jar((-.08, y, 0), .055, .15, 'glaze:sky', 11, .55, .62)
    for k in range(5):
        a = TAU * k / 5
        o = v3(math.cos(a), 0, math.sin(a))
        q = v3(-.08, y + .13, 0)
        b.tube([q, q + o * .03 + UP * .10, q + o * .055 + UP * .17], .003, 3, 'leaf')
        daisy(b, q + o * .058 + UP * .175, unit(o * .5 + UP))
    b.lathe([(.16, 0), (.165, .016), (.001, .016)], 14, (.38, y, 0), 'wood', .01)
    pot(b, (.38, y + .016, 0), 'copper', .84, (1, .75, 0))
    loaf(b, (.38, y + .018, .32), 0, 1.)
    b.plank((.19, y + .010, .32), (.57, y + .010, .32), .20, .018, UP, 'wood', wob=.01)
    for k in range(3):                                         # and three bowls for tomorrow
        b.bowl((.38, y + .022 * k, -.32), .078, .052, 'glaze:cream', 13, .5, .007)
    for x in (-.40, .38):                                      # stools, pushed in as far as they go
        for z in (-.60, .60):
            b.lathe([(.165, .43), (.175, .44), (.175, .468), (.165, .475), (.001, .472)], 14, (x, 0, z), 'warm', .004)
            for k in range(3):
                a = math.pi / 2 + TAU * k / 3
                o = v3(math.cos(a), 0, -math.sin(a))
                b.tube([v3(x, .43, z) + o * .10, v3(x, 0, z) + o * .155], [.018, .015], 6, 'warm')
            b.drum((x, .235, z), .165, .235)


def right_table(b, y):
    """one slice of a tree with its bark on, on whatever was as high"""
    r = np.random.default_rng(41)
    xs = np.linspace(-1.02, 1.04, 10)
    P = np.stack([xs, 0 * xs, 0 * xs], 1)
    e, f = Noise(21)(P, .5), Noise(22)(P, .5)
    q = np.concatenate([np.stack([xs, .43 + .05 * f - .03 * xs], 1), np.stack([xs, -.42 - .05 * e - .02 * xs], 1)[::-1]])
    b.slab(q, y - .080, y, 'warm', 'bark', .014, turn_uv=math.pi / 2, bottom=True)
    for s in (-1, 1):
        b.lathe([(.10, 0), (.085, .05), (.075, .4), (.095, y - .075)], 8, (-.66, 0, s * .26), 'bark', .1)
    b.barrel((.66, 0, 0), .25, y - .080, 12, 'wood', full=None, belly=1.10)      # the fourth leg is long gone
    b.stop((0, y / 2, 0), (1.02, y / 2, .43))
    q = v3(-.40, y, .10)                                       # bowls in a leaning tower, nobody has washed them
    for k, (rr, t) in enumerate(((.105, 'glaze'), (.098, 'clay'), (.10, 'wood'), (.092, 'glaze:sky'), (.088, 'clay'), (.095, 'glaze:pumpkin'))):
        b.bowl(q + v3(.013 * k * math.sin(k), .034 * k, .010 * k * math.cos(k * 2.)), rr, .062, t, 11, .5, .008, k)
    for x, z, rr, t in ((-.84, .20, .10, 'glaze:pumpkin'), (.12, -.18, .11, 'wood')):
        b.bowl((x, y, z), rr, .06, t, 12, .5, .008)
    b.heap((-.84, y + .028, .20), .075, .075, .010, 'amber:ochre', 5, 10, 2, .004)
    b.heap((.12, y + .026, -.18), .088, .088, .014, 'flour:ochre', 8, 14, 3, .006)
    loaf(b, (-.62, y + .002, -.20), .8, 1.15, True)
    for k in range(30):                                        # crumbs
        x, z = -.62 + r.normal() * .20, -.16 + r.normal() * .14
        s = r.uniform(.005, .012)
        if abs(z) < .38 and x > -.98:
            b.lathe([(s, 0), (s * .9, s), (.001, s * 1.3)], 4, (x, y, z), 'leather:ochre' if k % 3 else 'flour:cream', .3)
    mug(b, (-.10, y, .22), .042, .10, 'clay', 2.), mug(b, (-.88, y, -.08), .038, .09, 'wood', 5.)
    s = Bag(5)
    mug(s, (0, 0, 0), .040, .095, 'glaze:sky', 0)                # this one fell over
    b.take(s, place((.37, y + .040, .20), .7, 1.57))
    candle(b, (.42, y, -.22), .09, .026), candle(b, (.52, y, -.16), .05, .022), candle(b, (.33, y, -.15), .13, .020)
    b.lathe([(.12, 0), (.11, .006), (.05, .010), (.001, .010)], 9, (.42, y, -.18), 'flour:cream', .2)
    for i, (kind, x, z) in enumerate((('onion', .72, .05), ('onion', .82, .14), ('garlic', .64, .18), ('garlic', .24, .02), ('lemon', .90, -.10), ('carrot', -.13, -.32), ('mushroom', .84, -.24), ('mushroom', .75, -.29))):
        v = foods.model(kind)[0]
        foods.into(b, kind, place((x, y - v[:, 1].min(), z), i * 1.1))
    # what one sits on
    b.barrel((-.34, 0, .76), .19, .46, 11, 'wood', full=None, open_=False), b.drum((-.34, .23, .76), .20, .23)
    b.crate((.56, 0, .84), (.24, .40, .20), .35, 0, 'grey', 2, straw=False), b.plank((.32, .41, .93), (.80, .41, .75), .40, .022, UP, 'grey', wob=.03)
    b.stop((.56, .21, .84), (.24, .21, .20), .35)
    m = place((.17, .175, -.80), .4, 0, 1.50)                  # a stool that was knocked over, some time ago
    s = Bag(8)
    s.lathe([(.165, 0), (.178, .01), (.178, .04), (.165, .045), (.001, .042)], 12, (0, 0, 0), 'wood', .02)
    for k in range(3):
        a = TAU * k / 3 + .5
        o = v3(math.cos(a), 0, -math.sin(a))
        s.tube([o * .10, o * .16 - UP * (.40 if k else .22)], [.018, .014], 5, 'wood')
    b.take(s, m)
    b.stop((-.02, .17, -.80), (.24, .17, .20), .4)


# ============================================================ where they wash up: on the wall between them, each on the own side
def washing(b):
    # left: a bench with a basin in its middle, two pails under it that stand alike, three towels over it
    x, z, y = -HALF - .235, 1.12, .78
    b.plank((x, y - .02, z - .62), (x, y - .02, z + .62), .42, .04, UP, 'warm', 2, .006, wob=.006)
    b.plank((x, .13, z - .57), (x, .13, z + .57), .36, .03, UP, 'warm', 2, .005, wob=.006)
    for e in (-.57, .57):
        for s in (-1, 1):
            b.plank((x + s * .16, 0, z + e), (x + s * .16, y - .04, z + e), .06, .06, (1, 0, 0), 'warm', wob=.01)
    b.stop((x, y / 2, z), (.21, y / 2, .62))
    b.lathe([(.10, 0), (.115, .012), (.175, .085), (.195, .092), (.195, .100), (.170, .096), (.105, .022), (.001, .018)], 18, (x, y, z), 'glaze:cream', .003)
    b.lathe([(.150, .066), (.001, .066)], 14, (x, y, z), 'glaze:sky', .0)      # water
    b.jar((x + .03, y, z - .40), .085, .24, 'glaze:cream', 13, .5, .62)
    for k in range(3):                                         # soap, cut into three equal pieces
        b.box((x - .02, y + .022, z + .30 + .085 * k), (.045, .022, .032), 'flour:cream', 0, .008, .02)
    for e in (-.28, .28):
        b.barrel((x, .145, z + e), .135, .27, 12, 'grey', full=None, belly=1.07, hoops=(.15, .82))
        b.lathe([(.110, .225), (.001, .225)], 12, (x, .145, z + e), 'glaze:sky', .0)
    X, y = -HALF - .085, 1.56                                   # a rail, the towels lie over it, edge on edge
    for e in (-.56, .56):
        b.plank((-HALF - .010, y - .06, z + e), (-HALF - .010, y + .06, z + e), .05, .022, (-1, 0, 0), 'warm', wob=.01)
        b.tube([(-HALF, y, z + e), (X, y, z + e)], .012, 6, 'warm')
    b.tube([(X, y, z - .60), (X, y, z + .60)], .012, 6, 'warm')
    for k, t in enumerate(('linen:ochre', 'linen:sage', 'linen:ochre')):
        c = z - .36 + .36 * k
        rag(b, [[(X + d + .004 * math.cos(u * 7 + dy * 3), y + dy, c + .135 * u) for u in np.linspace(-1, 1, 5)] for dy, d in ((-.40, -.026), (-.20, -.022), (-.01, -.017), (.015, 0), (-.01, .017), (-.30, .024))], t)
    # right: a tub on a stump, dishes that stick out of it, and three boxes one on the other that are the larder
    x, z = HALF + .36, .42
    b.lathe([(.20, 0), (.18, .10), (.175, .36), (.001, .36)], 10, (x, 0, z), 'bark', .04)
    b.barrel((x, .36, z), .25, .26, 13, 'wood', full=None, belly=1.04, hoops=(.2, .82))
    b.lathe([(.228, .205), (.001, .205)], 13, (x, .36, z), 'glaze:sky', .0)
    b.drum((x, .31, z), .26, .31)
    for k, (dz, q, t) in enumerate(((.03, .125, 'glaze:pumpkin'), (-.05, .11, 'glaze'), (.02, .12, 'clay'), (-.02, .10, 'glaze:sky'))):
        plate(b, (x - .13 + .075 * k, .625 - .01 * k, z + dz), q, t, unit(v3(1, .42 + .08 * (k % 2), .22 - .1 * k)))
    b.tube([(x + .08, .50, z - .13), (x + .17, .84, z - .20)], [.010, .012], 5, 'warm')
    for e, y in ((-.27, 1.50), (.24, 1.57)):                     # one rag on two nails, by two of its corners
        b.tube([(HALF, y, z + e), (HALF + .07, y + .015, z + e)], [.010, .009], 5, 'iron')
    rag(b, [[(HALF + .045 + .022 * math.cos(u * 5 + 1 + 3 * v), 1.535 + .035 * u - .10 * (1 - u * u) - .44 * v * (1 - .18 * u), z - .015 + (.255 - .03 * v) * u) for u in np.linspace(-1, 1, 7)] for v in (1, .66, .33, 0)], 'linen:mauve')
    x, z = HALF + .27, 1.34
    y = 0.
    for k, (w_, h_, d_, turn, dz) in enumerate(((.42, .40, .23, .04, 0), (.36, .36, .21, -.09, .04), (.29, .32, .19, .13, -.05))):      # they lie on their side, open to the room
        o = Bag(90 + k)
        t = ('grey', 'wood', 'warm')[k]
        for s in (-1, 1):
            o.plank((-w_, .011 if s < 0 else h_ - .011, 0), (w_, .011 if s < 0 else h_ - .011, 0), 2 * d_, .022, UP, t, 2, .003, wob=.04)
            o.plank((s * (w_ - .011), .02, 0), (s * (w_ - .011), h_ - .02, 0), 2 * d_, .022, (1, 0, 0), t, 1, .003, wob=.04)
        o.plank((-w_ + .02, h_ / 2, -d_ + .012), (w_ - .02, h_ / 2, -d_ + .012), h_ - .03, .018, (0, 0, 1), t, 1, 0, wob=.02)
        if k == 0:
            for i in range(9):
                v = foods.model('potato')[0]
                foods.into(o, 'potato', place((-.30 + .085 * (i % 5) + .04 * (i // 5), .022 - v[:, 1].min() + .062 * (i // 5), .02 + .05 * (i % 2)), i * 1.7))
            o.jar((.22, .022, .0), .10, .24, 'clay', 11, .55, .65)
        elif k == 1:
            o.jar((-.20, .022, .02), .075, .20, 'glaze', 11, .55, .65), o.jar((-.02, .022, -.04), .065, .25, 'clay', 11, .5, .6)
            o.heap((.19, .018, .02), .12, .12, .13, 'linen:ochre', 61, 10, 3, .05)
        else:
            for i in range(3):
                o.bowl((-.10, .022 + .032 * i, .02), .095 - .004 * i, .058, ('clay', 'glaze:sky', 'wood')[i], 11, .5, .008, i)
            o.jar((.14, .022, .0), .06, .17, 'glaze:pumpkin', 10, .55, .65)
        b.take(o, place((x, y, z + dz), math.pi / 2 + turn))
        y += h_ + .002
    for i, (kind, dz, turn) in enumerate((('pumpkin', -.03, .5),)):
        try:
            v = foods.model(kind)[0]
        except Exception:
            continue
        foods.into(b, kind, place((x, y - v[:, 1].min(), z + dz), turn))
    b.stop((x, .54, z), (.23, .54, .42))


def daisy(b, at, up, r=.022, tile='flour:snow'):
    x = unit(np.cross(up, [.3, .1, 1.]))
    z = np.cross(x, up)
    for k in range(9):
        a = TAU * k / 9
        blade(b, at, x * math.cos(a) + z * math.sin(a) + up * .12, up, r, r * .50, tile, .1, 2)
    b.lathe([(r * .36, -.002), (r * .36, .003), (r * .22, .006), (.001, .007)], 10, at, 'horn:ochre', axis=up)


# ============================================================ left: everything has its place
def tidy(b):
    r = np.random.default_rng(51)
    x0, x1 = -W, -HALF
    # ---- the bed: built into the corner like a cupboard, its curtains tied back at the same height
    bx, bz0, bz1 = -W + 1.18, -D, -1.22                          # its front edge, from the back wall to there
    b.plank((bx - .02, .23, bz0), (bx - .02, .23, bz1), .44, .035, (1, 0, 0), 'grey:sage', 2, .004, wob=.01)
    b.plank((x0, .23, bz1), (bx, .23, bz1), .44, .035, (0, 0, 1), 'grey:sage', 1, .004, wob=.01)
    for z in (bz0 + .74, bz0 + 1.46):                            # drawers under it, each with one round knob
        for k in (-.33, .33):
            b.lathe([(.012, 0), (.022, .018), (.001, .030)], 7, (bx, .24, z - .02 + k * .0), 'warm', axis=(1, 0, 0))
        b.plank((bx + .002, .06, z - .37 if z > -2.5 else z + .37), (bx + .002, .40, z - .37 if z > -2.5 else z + .37), .012, .006, (1, 0, 0), 'coal', wob=0)
    for z in (bz0 + .05, bz1 - .03):
        b.plank((bx - .02, 0, z), (bx - .02, 2.14, z), .09, .07, (1, 0, 0), 'grey:sage', 1, .006, wob=.01)
    b.plank((bx - .02, 2.16, bz0), (bx - .02, 2.16, bz1 + .02), .22, .05, (1, 0, 0), 'grey:sage', 2, .006, wob=.01)
    b.plank((x0, 2.16, bz1 - .01), (bx, 2.16, bz1 - .01), .22, .05, (0, 0, 1), 'grey:sage', 1, .006, wob=.01)
    b.plank((x0 + .59, 2.26, bz0), (x0 + .59, 2.26, bz1), 1.20, .03, UP, 'grey:sage', 1)
    for k in range(6):                                          # its closed end: six boards, all of one width
        x = x0 + (k + .5) * 1.12 / 6
        b.plank((x, .42, bz1 - .015), (x, 2.08, bz1 - .015), 1.12 / 6 - .006, .028, (0, 0, 1), 'grey:sage', 1, .004, wob=.004)
    X, Z = np.linspace(x0 + .02, bx - .06, 12), np.linspace(bz0 + .84, bz1 - .05, 37)
    soft = lambda x, y, hh: y + hh * np.minimum(np.minimum((x - x0) / .10, (bx - .04 - x) / .10), 1).clip(0, 1) ** .5
    puff = lambda z: .030 * abs(math.sin((z - Z[0]) / (Z[-1] - Z[0]) * math.pi * 9)) ** .6      # a quilt, sewn into nine rolls of feathers
    b.grid(np.array([[(x, soft(x, .45, .15) + puff(z) * min(1, (x - x0) / .1, (bx - .06 - x) / .1 + .25) + .006 * SOFT(v3(x, 0, z), .3), z) for x in X] for z in Z[::-1]]), np.stack(np.meshgrid(X, Z), -1), 'linen:sage', b.group())
    b.grid(np.array([[(x, soft(x, .44, .13), z) for x in X] for z in (bz0 + 1.0, bz0 + .5, bz0 + .02)]), np.stack(np.meshgrid(X, [0, .4, .9]), -1), 'linen:cream', b.group())
    t = np.linspace(0, 1, 7) * math.pi                         # the sheet, folded over by the width of a hand
    for z0_, z1_, lift in ((bz0 + .78, bz0 + 1.06, .042),):
        P = [[(x, soft(x, .458, .15) + lift * (1 if 0 < k < 5 else .1) + .004 * SOFT(v3(x * 3, k, 0), .4), z) for x in X] for k, z in enumerate((z1_, z1_ - .012, (z0_ + z1_) / 2, z0_ + .05, z0_ + .015, z0_))]
        b.grid(np.array(P), np.stack(np.meshgrid(X, np.arange(6) * .05), -1), 'linen:snow', b.group())
    pillow(b, (x0 + .58, .550, bz0 + .32), (.43, .105, .25), 'linen:snow', 0, .20, seed=3)
    for z in (bz0 + .10, bz1 - .10):                              # curtains, drawn aside and tied
        way = -1 if z < -2 else 1
        home.curtain(b, (bx + .012, 2.06, z), .36, 1.58, way, 'linen:ochre', 7 + way, math.pi / 2, .52, 5, 'linen:cream')
    b.tube([(bx + .047, 2.066, bz0 + .02), (bx + .047, 2.066, bz1 + .02)], .0105, 10, 'warm')
    b.stop((x0 + .60, 1.15, (bz0 + bz1) / 2), (.62, 1.15, (bz1 - bz0) / 2 + .02))
    # slippers, side by side
    for k in (-.055, .055):
        clog(b, (bx + .22, 0, -1.90 + k), math.pi / 2, 'wool:sage', .95)
    # ---- the loft over the back half: boards on one beam, on it the harvest from the biggest to the smallest
    zl, yl = -.58, 2.46
    b.plank((x0 - .02, yl - .10, zl), (x1 + .02, yl - .10, zl), .17, .20, UP, 'warm', 5, .015, .0, .03)
    lx1 = x1 - .74
    n = 14
    e = np.linspace(-D, zl - .02, n + 1)
    for i in range(n):
        z = (e[i] + e[i + 1]) / 2
        b.plank((x0, yl + .015, z), (lx1, yl + .015, z), e[i + 1] - e[i] - .008, .03, UP, 'grey:cream', 1, 0, wob=.015)
    for x in np.linspace(x0 + .55, lx1 - .1, 6):                   # joists: they end in the beam
        b.plank((x, yl - .055, -D), (x, yl - .055, zl - .09), .10, .11, UP, 'warm', 1, .008, wob=.02)
    x = x0 + .46
    for k, s in enumerate((2.1, 1.85, 1.65, 1.45, 1.25, 1.08, .92, .78, .66)):
        v = foods.model('pumpkin')[0]
        wide = np.ptp(v[:, 0]) * s
        foods.into(b, 'pumpkin', place((x + wide / 2, yl + .03 - v[:, 1].min() * s, zl - .26), .5, 0, 0, s))
        x += wide + .075
    for k in range(4):                                          # and baskets with lids behind
        b.basket((x0 + 1.0 + 1.25 * k, yl + .03, -1.55), .30 - .03 * k, .34 - .03 * k, 13, flare=1.08)
        b.lathe([(.31 - .03 * k, .34 - .03 * k), (.30 - .03 * k, .36 - .03 * k), (.001, .40 - .03 * k)], 13, (x0 + 1.0 + 1.25 * k, yl + .03, -1.55), 'wicker', .01)
    # ---- the dresser at the back wall
    dx, dw, dz = -4.00, 1.22, -D + .24
    b.plank((dx - dw, .43, dz), (dx + dw, .43, dz), .80, .40, (0, 0, 1), 'warm', 2, .004, wob=.004)
    b.plank((dx - dw - .04, .875, dz + .01), (dx + dw + .04, .875, dz + .01), .48, .045, UP, 'warm', 2, .008, wob=.006)
    b.plank((dx - dw + .02, .015, dz), (dx + dw - .02, .015, dz), .34, .05, UP, 'coal')
    for k in range(5):                                         # five doors, each a board with a knob on the same side
        x = dx - dw + (k + .5) * 2 * dw / 5
        b.plank((x, .07, dz + .205), (x, .83, dz + .205), 2 * dw / 5 - .022, .018, (0, 0, 1), 'grey:sage', 1, .003, wob=.004)
        b.lathe([(.010, 0), (.020, .016), (.001, .026)], 7, (x + .17, .60, dz + .214), 'copper', axis=(0, 0, 1))
    b.stop((dx, .45, dz), (dw + .04, .45, .25))
    b.quads([[(dx - dw, .9, -D + .035), (dx + dw, .9, -D + .035), (dx + dw, 2.04, -D + .035), (dx - dw, 2.04, -D + .035)]], [[(0, 0), (2.4, 0), (2.4, 1.14), (0, 1.14)]], 'warm')
    for x in (dx - dw + .015, dx + dw - .015):
        b.plank((x, .90, -D + .12), (x, 2.05, -D + .12), .22, .03, (1, 0, 0), 'warm', wob=.004)
    b.plank((dx - dw - .03, 2.065, -D + .13), (dx + dw + .03, 2.065, -D + .13), .27, .035, UP, 'warm', 2, .006, wob=.004)
    for y, rs, t in ((1.18, (.128, .118, .108, .098, .088, .078, .068, .058, .050), 'glaze:cream'), (1.62, (.05, .058, .068, .078, .088, .098, .108, .118, .128), 'glaze:sky')):
        b.plank((dx - dw + .03, y, -D + .115), (dx + dw - .03, y, -D + .115), .19, .024, UP, 'warm', 1, .004, wob=.004)
        b.plank((dx - dw + .03, y + .030, -D + .195), (dx + dw - .03, y + .030, -D + .195), .035, .014, (0, 0, 1), 'warm', wob=.004)
        x = dx - sum(rs) - .012 * len(rs)
        for q in rs:
            plate(b, (x + q + .012, y + .012 + q * .985, -D + .072), q, t, unit(v3(0, .20, 1)))
            x += 2 * q + .024
    for k in range(7):                                         # mugs under the lower board, all handles to the right
        x = dx - .99 + .33 * k
        mug(b, (x, .90, dz + .02), .042, .092, 'glaze:cream' if k % 2 == 0 else 'glaze:sky', 0)
    # ---- wood by the ruler, between dresser and fire
    fx, fz = -1.24, -D + .24
    c = 7
    for j in range(8):
        for i in range(c):
            x, y = fx + (i - (c - 1) / 2) * .122, .062 + j * .120
            b.plank((x, y, fz - .21), (x, y, fz + .19), .114, .112, UP, 'bark', 1, .030, 0, .02, ends='end')
    for x in (fx - .47, fx + .47):
        b.plank((x, 0, fz + .02), (x, 1.02, fz + .02), .36, .035, (1, 0, 0), 'warm', wob=.01)
    b.plank((fx - .49, 1.035, fz + .02), (fx + .49, 1.035, fz + .02), .40, .035, UP, 'warm', wob=.01)
    b.stop((fx, .52, fz), (.49, .52, .24))
    for k, t in enumerate(('linen:snow', 'linen:cream', 'linen:sage', 'linen:leaf')):      # cloths, folded to one size, from light to dark
        b.box((fx - .10, 1.075 + .038 * k, fz + .02), (.17, .018, .13), t, 0, .008, .01)
    # ---- by the fire: kettle, poker and shovel, spoons like the pipes of an organ
    mx = -HALF - .46
    for k in range(6):
        spoon(b, (-HALF - .012, 1.62, -.40 + .105 * k), .60 - .065 * k, .040 - .0035 * k, 'warm', (-1, 0, 0))
    b.plank((-HALF - .010, 1.625, -.48), (-HALF - .010, 1.625, .20), .05, .024, (-1, 0, 0), 'warm', 1, wob=.01)
    for k, z in enumerate((FIRE[0] - .24, FIRE[0] - .08, FIRE[0] + .08)):
        pass
    for k in range(5):                                         # jars on the mantel, five sizes
        q, r_, h = v3(mx - .09, FIRE[3] + .19, FIRE[0] - .22 + .40 * k), .070 - .008 * k, .20 - .022 * k
        b.lathe([(.6 * r_, 0), (.86 * r_, h * .18), (r_, h * .42), (.92 * r_, h * .64), (.70 * r_, h * .80), (.56 * r_, h * .88), (.62 * r_, h), (.001, h)], 16, q, 'clay', .004)
        c = .62 * r_                                           # a cloth tied over the mouth
        b.lathe([(c + .012, h - .026), (c + .003, h - .014), (c + .005, h + .002), (c * .7, h + .008), (.001, h + .010)], 16, q, 'linen:sage', .03), b.lathe([(c - .002, h - .018), (c + .009, h - .016), (c + .009, h - .010), (c - .002, h - .008)], 12, q, 'rope', 0)
    # ---- hoods and shoes by the left wall: the same one five times, and the same five times
    y, zs = 1.86, np.linspace(1.12, 2.92, 6)
    b.plank((x0 + .018, y, zs[0] - .20), (x0 + .018, y, zs[-1] + .20), .10, .030, (1, 0, 0), 'warm', 2, .004, wob=.01)
    for k, z in enumerate(zs):
        b.tube([(x0 + .02, y, z), (x0 + .10, y + .012, z), (x0 + .115, y + .03, z)], [.013, .011, .014], 6, 'warm')
        if k < 5:
            hood_on_peg(b, (x0 + .075, y - .005, z), (1, 0, 0), 'wool:sage', .54, 3)
            for s in (-.052, .052):
                clog(b, (x0 + .17, .105, z + s), math.pi / 2, 'warm')
    b.plank((x0 + .17, .085, zs[0] - .18), (x0 + .17, .085, zs[-1] + .18), .30, .03, UP, 'warm', 2, wob=.01)      # a low bench for the shoes
    for z in (zs[0] - .10, zs[-1] + .10):
        b.plank((x0 + .17, 0, z), (x0 + .17, .07, z), .26, .035, (0, 0, 1), 'warm')
    b.stop((x0 + .17, .09, (zs[0] + zs[-1]) / 2), (.16, .09, 1.1))
    # ---- between fire wall and street: the board where every tool has its outline. One is missing. It is on the other side of the wall
    X = -HALF - .014
    def board(y0, y1, z0, z1):
        n = 6
        for i in range(n):
            z = z0 + (i + .5) * (z1 - z0) / n
            b.plank((X - .008, y0, z), (X - .008, y1, z), (z1 - z0) / n + .004, .020, (-1, 0, 0), 'grey:night', 1, 0, wob=0)      # shut: the pale wall in a joint behind a tool that lies across made a cross
    board(.98, 2.02, 1.98, 3.24)
    X -= .022
    line = lambda pts: chalk(b, [(X, y, z) for z, y in pts], .0048)
    peg = lambda z, y: b.tube([(X, y, z), (X - .05, y + .008, z)], .008, 5, 'warm')
    # a sieve, a hand brush, a small sickle, scissors for the hedge, and the outline of a ladle
    z, y = 2.24, 1.72
    t = np.linspace(0, TAU, 17)[:-1]
    line([(z + .165 * math.cos(a), y + .165 * math.sin(a)) for a in t])
    b.lathe([(.140, 0), (.146, .055), (.136, .055), (.130, .012), (.001, .010)], 16, (X - .004, y, z), 'warm:cream', .004, axis=(-1, 0, 0))
    z, y = 2.24, 1.27                                           # its handle goes on in the line of its back
    line([(z - .20, y - .075), (z + .055, y - .075), (z + .055, y + .025), (z + .21, y + .025), (z + .21, y + .075), (z - .20, y + .075)])
    b.plank((X - .02, y + .04, z - .18), (X - .02, y + .04, z + .19), .036, .034, UP, 'warm', wob=.02)
    for k in range(5):
        q = z - .160 + .044 * k
        b.plank((X - .02, y + .03, q), (X - .02, y - .056, q - .004), .042, .022, (-1, 0, 0), 'straw', 1, wob=.08)
    z, y = 2.62, 1.45                                           # the empty one
    a = np.linspace(-2.0, 2.0 + math.pi * 0, 13)
    bowl_ = [(z + .088 * math.sin(q), y - .30 - .088 * math.cos(q)) for q in np.linspace(-2.75, 2.75, 15)]
    line([(z - .024, y + .40)] + bowl_[::1][:0] + [(z - .024, y - .215)] + bowl_[1:-1] + [(z + .024, y - .215), (z + .024, y + .40)])
    peg(z, y + .33)
    b.mark('missing', (X, y, z), -90)
    z, y = 2.98, 1.50                                           # a rake for the beds
    line([(z - .025, y + .44), (z - .025, y - .26), (z - .135, y - .27), (z - .135, y - .42), (z + .135, y - .42), (z + .135, y - .27), (z + .025, y - .26), (z + .025, y + .44)])
    b.plank((X - .02, y + .41, z), (X - .02, y - .29, z), .024, .022, (-1, 0, 0), 'warm:cream', wob=.02)
    b.plank((X - .022, y - .31, z - .11), (X - .022, y - .31, z + .11), .036, .026, UP, 'warm', wob=.02)
    for k in range(6):
        q = z - .10 + .04 * k
        b.tube([(X - .022, y - .32, q), (X - .022, y - .385, q)], [.007, .004], 4, 'warm:cream')
    # ---- under the window: seedlings, as far from each other as a finger is long
    tx, tz, ty = -1.70, D - .30, .80
    b.plank((tx - 1.02, ty - .025, tz), (tx + 1.02, ty - .025, tz), .52, .05, UP, 'warm', 2, .006, wob=.008)
    for x in (tx - .92, tx + .92):
        for s in (-1, 1):
            b.plank((x, 0, tz + s * .20), (x, ty - .05, tz + s * .20), .07, .07, (0, 0, 1), 'warm', wob=.01)
    b.stop((tx, ty / 2, tz), (1.02, ty / 2, .27))
    for k, (x, how) in enumerate(((tx - .66, 0), (tx, 1), (tx + .66, 2))):
        b.crate((x, ty, tz), (.28, .075, .17), 0, 0, 'grey', 1, .014, False, False)
        b.quads([[(x - .265, ty + .062, tz + .155), (x + .265, ty + .062, tz + .155), (x + .265, ty + .062, tz - .155), (x - .265, ty + .062, tz - .155)]], [[(0, 0), (.5, 0), (.5, .3), (0, .3)]], 'mud')
        for i in range(6):
            for j in range(3):
                q = v3(x - .215 + .086 * i, ty + .06, tz - .095 + .095 * j)
                h = (.045, .075, .11)[how]
                b.tube([q, q + UP * h], .003, 3, 'leaf')
                for a in ((.6, 3.7) if how < 2 else (.6, 2.7, 4.8)):
                    blade(b, q + UP * h * .95, (math.cos(a), .45, math.sin(a)), UP, .035 + .014 * how, .020 + .008 * how, 'leaf', .2, 2)
    b.lathe([(.075, 0), (.08, .10), (.06, .15), (.045, .155), (.045, .14)], 11, (tx + .30, .0, tz - .02), 'copper', .004)      # the can under the table
    for k in range(3):                                         # and pots, stacked by size
        b.lathe([(.085, 0), (.11, .13), (.12, .13), (.12, .16), (.105, .16), (.09, .03)], 12, (tx - .50 + .30 * k, 0, tz + .02), 'clay', .004)
        for j in range(3 - k):
            b.lathe([(.108, .16 + .045 * j), (.12, .16 + .045 * j), (.12, .20 + .045 * j), (.105, .20 + .045 * j)], 12, (tx - .50 + .30 * k, 0, tz + .02), 'clay', .004)
    # ---- the rug lies square with the boards
    rx, rz, rw, rd = -4.0, .55, .98, .72
    home.rug(b, (rx, 0, rz), 2 * rw, 2 * rd, ('wool:night', 'wool:cream', 'wool:night', 'wool:ochre', 'wool:night', 'wool:cream', 'wool:night'), 6, fringe='linen:cream')
    # one armchair before the fire
    ax, az, at_ = -2.62, -1.42, 1.50
    s = Bag(17)
    for sx in (-1, 1):
        s.plank((sx * .27, 0, .22), (sx * .27, .62, .22), .05, .05, (0, 0, 1), 'warm', wob=.01)
        s.plank((sx * .27, 0, -.24), (sx * .27, 1.10, -.32), .05, .05, (0, 0, 1), 'warm', wob=.01)
        s.plank((sx * .27, .64, -.27), (sx * .27, .64, .27), .07, .03, UP, 'warm', 1, .006, wob=.01)
    s.plank((-.27, .40, 0), (.27, .40, 0), .50, .04, UP, 'warm', 1, .006, wob=.01)
    pillow(s, (0, .418, .02), (.245, .045, .235), 'wool:ochre', seed=1)
    for k in range(5):
        x = -.19 + .095 * k
        s.plank((x, .42, -.265), (x, 1.02, -.315), .05, .016, (0, 0, 1), 'warm', wob=.01)
    s.plank((-.29, 1.07, -.318), (.29, 1.07, -.318), .11, .035, (0, 0, 1), 'warm', 2, .01, wob=.01)
    b.take(s, place((ax, 0, az), at_))
    b.stop((ax, .33, az), (.30, .33, .29))
    b.stop((ax - .28, .55, az), (.05, .55, .29))
    # a footstool, square before it, and what is being knitted: one sock is done, the other just as long by tomorrow
    b.box((ax + .62, .14, az), (.17, .022, .17), 'warm', 0, .006), pillow(b, (ax + .62, .160, az), (.172, .032, .172), 'wool:ochre', seed=2), home.knitting(b, (ax + .62, .222, az - .05), 'wool:sage', 2, math.pi / 2, .12, .15, False), home.wool_ball(b, (ax + .56, 0, az + .40), .055, 'wool:sage', 4, -1.2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.plank((ax + .62 + sx * .14, 0, az + sz * .14), (ax + .62 + sx * .14, .12, az + sz * .14), .035, .035, (0, 0, 1), 'warm')
    # boards up to where one leans on, all round
    def panel(a, c, out, n):
        a, c, out = v3(*a), v3(*c), v3(*out)
        for i in range(n):
            m = a + (c - a) * (i + .5) / n
            b.plank(m - UP * .02 + out * .008, m + UP * .90 + out * .008, np.linalg.norm(c - a) / n - .006, .018, out, 'grey:cream', 1, .003, wob=.004)
        b.plank(a + UP * .915 + out * .014, c + UP * .915 + out * .014, .035, .05, UP, 'grey:sage', 2, .005, wob=.005)
        b.plank(a + UP * .05 + out * .022, c + UP * .05 + out * .022, .022, .10, UP, 'grey:sage', 2, .003, wob=.005)
    panel((x0, 0, 1.0 - 2.2), (x0, 0, D), (1, 0, 0), 26)
    panel((x0, 0, D), (DOORS[0][0] - .07, 0, D), (0, 0, -1), 12)
    panel((DOORS[0][1] + .07, 0, D), (x1, 0, D), (0, 0, -1), 17)
    panel((-2.76, 0, -D), (-1.74, 0, -D), (0, 0, 1), 6)
    panel((x1, 0, D), (x1, 0, FIRE[1] + .31), (-1, 0, 0), 22)
    # pans between dresser and wood, from large to small
    b.plank((-2.70, 1.86, -D + .016), (-1.76, 1.86, -D + .016), .07, .026, (0, 0, 1), 'warm', 2, .004, wob=.004)
    for k, (x, q) in enumerate(((-2.53, .125), (-2.25, .105), (-2.02, .085), (-1.84, .062))):
        b.tube([(x, 1.86, -D + .02), (x, 1.875, -D + .07)], .007, 5, 'iron')
        b.plank((x, 1.875, -D + .055), (x, 1.62 + .1 * (.125 - q), -D + .040), .022, .010, (0, 0, 1), 'iron', wob=.01)
        b.lathe([(.001, .010), (q * .86, .010), (q, .052), (q - .008, .052), (q * .82, .018), (.001, .016)], 14, (x, 1.63 - q, -D + .018), 'copper', .003, axis=(0, 0, 1))
    # the ladder to the loft: every rung as far from the next
    lx, lz0, lz1 = -5.32, .10, -.475
    for e in (-.20, .20):
        b.plank((lx + e, 0, lz0), (lx + e, 2.43, lz1), .07, .045, (1, 0, 0), 'warm', 2, .006, wob=.02)
    for k in range(8):
        f = (k + .8) / 9
        b.tube([(lx - .20, 2.43 * f, lz0 + (lz1 - lz0) * f), (lx + .20, 2.43 * f, lz0 + (lz1 - lz0) * f)], .016, 6, 'warm:cream', caps=False)
    b.stop((lx, .8, (lz0 + lz1) / 2 + .1), (.24, .8, .16))
    # under the window in the gable a cupboard, on it wool, wound and sorted
    cz, cx = .62, x0 + .20
    b.plank((cx, .40, cz - .62), (cx, .40, cz + .62), .34, .74, UP, 'warm', 2, .006, wob=.006)
    b.plank((cx + .01, .795, cz - .66), (cx + .01, .795, cz + .66), .40, .04, UP, 'warm', 2, .006, wob=.006)
    for k in range(3):
        z = cz - .41 + .41 * k
        b.plank((cx + .175, .09, z), (cx + .175, .73, z), .385, .018, (1, 0, 0), 'grey:sage', 1, .003, wob=.004)
        b.lathe([(.010, 0), (.020, .016), (.001, .026)], 7, (cx + .184, .52, z + .14), 'copper', axis=(1, 0, 0))
    b.stop((cx, .40, cz), (.20, .41, .66))
    for k, t in enumerate(('wool:red', 'wool:pumpkin', 'wool:ochre', 'wool:lime', 'wool:sage', 'wool:sky', 'wool:night', 'wool:mauve')):
        z = cz - .53 + .151 * k
        for j, (dx, dy) in enumerate(((-.075, 0), (.070, 0), (-.003, .108))):
            q = .066
            home.wool_ball(b, (cx + dx, .815 + dy, z), q, t, 3 * k + j, 0., False, (0, 1, 2)[j])
    # herbs under the loft's beam, evenly
    for k in range(7):
        herbs(b, (x0 + 1.55 + .42 * k, yl - .22, zl + .12), .30, ('leaf', 'leaf:sage', 'leaf:sage')[k % 3], k, ('leaf:mauve' if k % 3 == 2 else None))
    for k in range(7):
        b.tube([(x0 + 1.55 + .42 * k, yl - .12, zl + .06), (x0 + 1.55 + .42 * k, yl - .12, zl + .14)], .006, 4, 'warm')
    # two lanterns, just as far from the middle
    for x in (-5.30, -2.70):
        lantern(b, (x, 1.98, 1.22), 1.15, roof(-1, 1.22) - .10 - 1.98)
    b.lamps += [Lamp((-5.30, 1.98, 1.22), .95), Lamp((-2.70, 1.98, 1.22), .95)]


# ============================================================ right: nothing has
def untidy(b):
    r = np.random.default_rng(61)
    x0, x1 = HALF, W
    # ---- the bench along the back wall, where the boat's planks are bent and dinner is forgotten
    wx0, wx1, wz, wy = 1.35, 3.55, -D + .34, .86
    b.plank((wx0, wy - .045, wz), (wx1, wy - .02, wz), .62, .09, UP, 'wood', 3, .015, -.01, .06)
    for x in (wx0 + .20, wx1 - .25):
        for s in (-1, 1):
            b.tube([(x + r.uniform(-.05, .05), 0, wz + s * .20), (x, wy - .08, wz + s * .17)], [.065, .055], 7, 'bark', wob=.1)
    b.stop(((wx0 + wx1) / 2, wy / 2, wz), ((wx1 - wx0) / 2, wy / 2, .32))
    # tools: a mallet, a plane, a knife in the wood, pegs, glue pot with brush
    b.box((1.72, wy + .055, wz + .04), (.075, .05, .05), 'warm', .5, .01), b.tube([(1.78, wy + .05, wz + .08), (1.98, wy + .02, wz + .22)], .013, 6, 'wood')
    s = Bag(3)
    s.box((0, .03, 0), (.13, .028, .032), 'warm', 0, .008), s.box((.03, .08, 0), (.018, .03, .022), 'warm'), s.plank((-.02, .05, 0), (-.05, .12, 0), .036, .006, (1, .4, 0), 'iron')
    b.take(s, place((2.35, wy, wz + .10), -.35))
    b.lathe([(.05, 0), (.065, .04), (.06, .10), (.052, .10), (.05, .07), (.001, .07)], 10, (2.72, wy, wz - .08), 'iron', .02), b.tube([(2.72, wy + .06, wz - .08), (2.78, wy + .25, wz - .13)], [.007, .009], 5, 'warm')
    for k in range(9):
        a = r.uniform(0, TAU)
        q = v3(3.05 + r.uniform(-.12, .12), wy + .012, wz + .06 + r.uniform(-.12, .12))
        b.tube([q, q + v3(math.cos(a), 0, math.sin(a)) * .085], [.010, .007], 5, 'warm:cream')
    home.papers(b, (2.02, wy - .002, wz - .12), 3, 6, .2), home.ink(b, (2.22, wy, wz - .14), 2, 1.)
    candle(b, (3.36, wy, wz - .12), .10, .022), candle(b, (1.50, wy, wz - .16), .06, .026)
    b.lamps.append(Lamp((3.36, wy + .20, wz - .10), .16, .03))
    shavings(b, [(r.uniform(wx0 + .1, wx1 - .1), wy, wz + r.uniform(-.22, .24)) for _ in range(16)])
    shavings(b, [(r.uniform(1.2, 4.2), .004, r.uniform(-2.95, -1.9) + .5 * r.random()) for _ in range(22)])
    b.basket((2.75, 0, wz), .20, .24, 11), b.heap((2.75, .14, wz), .17, .17, .11, 'wood:cream', 6, 11, 3, .06)
    for k, (x, tilt) in enumerate(((3.72, .13), (3.84, .17), (3.95, .10))):      # planks lean in the corner behind
        b.plank((x, 0, -D + .34 + .02 * k), (x + .16 - .12 * k, 1.86 - .27 * k, -D + .06 + .02 * k), .19, .026, (0, 0, 1), ('warm', 'grey', 'warm:cream')[k], 2, 0, .03)
    b.stop((3.84, 1.2, -D + .18), (.22, 1.2, .18))
    # a shelf that has let go at one end: all of it has slid down there and stays
    a, c = v3(1.45, 1.86, -D + .13), v3(3.40, 1.50, -D + .13)
    b.plank(a, c, .22, .032, UP, 'wood', 2, .005, -.012, .06)
    b.plank((1.62, 1.80, -D + .012), (1.62, 1.60, -D + .02), .05, .04, (0, 0, 1), 'wood'), b.plank((1.62, 1.61, -D + .02), (1.62, 1.80, -D + .19), .045, .035, UP, 'wood')
    b.rope((3.30, 1.52, -D + .22), (3.30, 2.42, -D + .04), 0, .009, 2)      # a rope holds the other one
    d = unit(c - a)
    up = np.cross(v3(0, 0, 1), d)
    at_ = 1.86
    for k, (rr, hh, t) in enumerate(((.075, .20, 'clay'), (.06, .15, 'glaze'), (.085, .13, 'glaze:pumpkin'), (.055, .22, 'clay'), (.09, .17, 'glaze:sky'), (.05, .12, 'clay'))):
        at_ -= rr
        q = a + d * at_ + up * .018
        at_ -= rr + .004
        s = Bag(70 + k)
        s.jar((0, 0, 0), rr, hh, t, 10, .55, .65)
        m = np.eye(4)
        m[:3, :3], m[:3, 3] = np.stack([d, up, v3(0, 0, 1)], 1), q
        b.take(s, m)
    # ---- wood by the fire: it was thrown there
    for k in range(24):
        a, q = r.uniform(-.35, .35) + (math.pi / 2 if r.random() < .2 else 0), k / 24
        x, z = .62 + r.uniform(-.30, .34) * (1 - .4 * q), -D + .42 + r.uniform(-.22, .24) * (1 - .4 * q)
        o = v3(math.cos(a), r.uniform(-.12, .12), math.sin(a)) * .21
        c_ = v3(x, .06 + .50 * q * (1 - .8 * math.hypot((x - .62) / .5, (z + D - .42) / .5) ** 2 if q > .3 else 1), z)
        b.plank(c_ - o, c_ + o, r.uniform(.09, .13), r.uniform(.07, .11), unit((r.normal() * .3, 1, r.normal() * .3)), 'bark', 1, .02, 0, .15, ends='end')
    b.stop((.62, .28, -D + .42), (.42, .28, .40))
    # ---- socks over the fire: no two of them belong together
    y = FIRE[3] + .24
    X = HALF + .56 + .21
    b.tube([(X - .22, y, FIRE[0] - .34), (X + .02, y, FIRE[0] - .34)], .012, 5, 'iron'), b.tube([(X - .22, y + .02, FIRE[1] + .34), (X + .02, y + .02, FIRE[1] + .34)], .012, 5, 'iron')
    b.rope((X, y, FIRE[0] - .34), (X, y + .02, FIRE[1] + .34), .055, .006, 8)
    for k, (t, long) in enumerate((('wool', .20), ('wool:sky', .13), ('linen:ochre', .24), ('wool:sage', .17), ('linen:mauve', .21), ('wool:pumpkin', .14))):
        z = FIRE[0] - .20 + .30 * k * 1.02
        f = (z - FIRE[0] + .34) / (FIRE[1] - FIRE[0] + .68)
        yy = y - .055 * 4 * f * (1 - f) + .02 * f
        home.sock(b, (X + .012, yy + .012, z), long + .03, t, k, math.pi / 2, ('linen:cream', 'wool:ochre', None, 'wool:red', 'linen:night', None)[k], 1 if k % 3 else -1)
    # ---- front wall, by the door: all hoods on one peg, all shoes on one heap
    px, pz = 5.22, D
    b.tube([(px, 1.86, pz), (px + .01, 1.88, pz - .14), (px + .012, 1.92, pz - .17)], [.022, .018, .02], 6, 'bark')
    for k, (t, dx, dz, f) in enumerate((('wool', -.08, .04, 1.0), ('leather', .09, .05, 1.0), ('wool:mauve', .02, .10, 1.05), ('sack', -.06, .15, 1.1), ('wool:pumpkin', .06, .19, 1.0))):
        hood_on_peg(b, (px + dx, 1.88 - .035 * k, pz - dz - .01), (0.12 * (-1) ** k, 0, -1), t, .50 + .06 * (k % 3), k, f * 1.05, k == 3)
    for k in range(17):
        q = k / 17
        a = 2.4 * k
        rr = .40 * (1 - q) ** .5
        clog(b, (px + .06 + math.cos(a) * rr, .02 + .34 * q, pz - .34 + math.sin(a) * rr * .62), r.uniform(0, TAU), ('warm', 'wood', 'leather', 'green', 'wool:sky', 'wood:ochre')[k % 6], r.uniform(.8, 1.12), k % 3 == 0)
    b.stop((px + .06, .17, pz - .32), (.40, .17, .30))
    # ---- the corner at the front right: a barrel with sticks, oars, a net
    ox, oz = 6.42, 2.86
    b.barrel((ox, 0, oz), .26, .62, 12, 'wood', full=None)
    b.drum((ox, .31, oz), .29, .31)
    for k, (dx, dz, long, t) in enumerate(((.10, .16, 2.05, 'warm'), (.16, .02, 1.85, 'warm:cream'))):      # two oars that are no pair
        a, c = v3(ox - dx * .5, .15, oz - dz * .5), v3(ox + dx, long, oz + dz)
        d = unit(c - a)
        b.tube([a, c - d * .42], .020, 6, t)
        b.plank(c - d * .45, c, .125 if k else .15, .022, (1, 0, .3), t, 2, .006, wob=.05, taper=.8)
    b.tube([(ox - .06, .3, oz + .02), (ox - .16, 1.35, oz - .10)], [.012, .010], 5, 'bark')
    # ---- a bean that somebody forgot in a pot: it has climbed the wall and is up in the straw by now
    qx, qz = 6.58, 1.62
    b.lathe([(.13, 0), (.17, .22), (.185, .22), (.185, .27), (.165, .27), (.15, .20), (.001, .20)], 12, (qx, 0, qz), 'clay', .015)
    b.drum((qx, .14, qz), .18, .14)
    stem = b.bend([(qx, .20, qz), (qx + .16, .62, qz + .06), (W - .05, 1.15, qz - .10), (W - .05, 1.95, qz + .02), (W - .04, 2.45, qz - .22), (W - .05, 2.95, qz - .55), (W - .06, 3.55, qz - .62), (W - .10, 4.15, qz - .95), (W - .45, 4.45, qz - 1.15), (W - 1.0, 4.62, qz - 1.18), (W - 1.7, 4.72, qz - 1.02)], 4)
    b.tube(stem, np.linspace(.016, .006, len(stem)), 5, 'leaf', wob=.1)
    side = b.bend([stem[14], (W - .05, 2.55, 1.10), (W - .04, 2.95, .62), (W - .05, 3.20, .10), (W - .05, 3.62, -.12)], 4)
    b.tube(side, np.linspace(.010, .005, len(side)), 4, 'leaf', wob=.1)
    for line_, n in ((stem, 64), (side, 34)):
        for k in range(n):
            f = .06 + .94 * (k + r.random()) / n
            i = f * (len(line_) - 1)
            q = line_[int(i)] + (line_[min(int(i) + 1, len(line_) - 1)] - line_[int(i)]) * (i % 1)
            d = unit(v3(-.35 - .5 * r.random(), r.uniform(-.75, .15), r.normal() * .9))
            blade(b, q, d, unit(v3(-1, .5, 0) + r.normal(size=3) * .3), r.uniform(.10, .16), r.uniform(.085, .12), 'leaf' if r.random() < .88 else 'leaf:ochre', .22, 4)
    for k in range(9):                                         # and it bears
        i = 6 + k * 4
        if i < len(stem):
            q = stem[i] + v3(-.05, -.02, r.uniform(-.06, .06))
            b.tube([q, q - UP * .08 + v3(-.01, 0, .01), q - UP * .17], [.007, .011, .004], 5, 'leaf:lime')
    # ---- a chest that doesn't shut any more, under the window
    cx, cz = 1.55, D - .36
    b.plank((cx - .48, .24, cz), (cx + .48, .24, cz), .44, .46, UP, 'wood', 2, .012, 0, .05)
    for x in (-.30, .30):
        b.plank((cx + x, .015, cz - .243), (cx + x, .455, cz - .243), .05, .010, (0, 0, -1), 'iron')
    s = Bag(23)
    s.plank((-.49, 0, -.23), (.49, 0, -.23), .10, .46, (0, 0, 1), 'wood', 2, .02, 0, .04)
    b.take(s, place((cx, .56, cz + .23), 0, .42))                 # its lid stands open by what is in it
    for k, (x, z, t, w_) in enumerate(((-.26, -.10, 'wool:mauve', .20), (.10, -.12, 'linen:ochre', .24), (.32, -.06, 'wool', .16), (-.06, .02, 'linen:sky', .22))):
        crumple(b, (cx + x, .43, cz + z), w_ * 1.1, .18, .19 + .02 * k, t, 30 + k)
    for x, t, l in ((-.20, 'linen:ochre', .26), (.18, 'wool:mauve', .34)):      # sleeves hang out
        rag(b, [[(cx + x + w_ * u, y_, cz - .265 - z_ - .012 * math.cos(u * 5)) for u in np.linspace(-1, 1, 5)] for y_, z_, w_ in ((.46 - l, .02, .055), (.46 - l * .5, .03, .06), (.47, .02, .07), (.50, -.10, .08))], t)
    b.stop((cx, .28, cz), (.50, .28, .26))
    # ---- the ladle the neighbour is looking for. In a pail of tar, by the bench
    lx, lz = 4.22, -2.72
    b.barrel((lx, 0, lz), .16, .30, 11, 'wood', full=None, belly=1.02, hoops=(.2, .85))
    b.lathe([(.138, .245), (.001, .243)], 11, (lx, 0, lz), 'coal', .01)
    b.drum((lx, .15, lz), .17, .15)
    b.tube([(lx - .02, .20, lz), (lx + .11, .86, lz + .10)], [.015, .013], 6, 'warm:blue'), b.ring(np.array([(lx + .118 + .018 * math.cos(a), .885 + .018 * math.sin(a), lz + .106) for a in np.linspace(0, TAU, 7)[:-1]]), .005, 4, 'iron')
    b.mark('ladle', (lx, .5, lz), 0)
    # ---- small boats hang from the rafters, every one a bit longer than the one before. Now one knows how it came to the big one
    for k, (x, y, z, long, turn) in enumerate(((1.35, 2.62, 1.95, .26, .4), (1.95, 2.50, 2.35, .36, .9), (2.75, 2.66, 2.05, .50, .2), (3.20, 2.86, .35, .68, .75))):
        m = place((x, y, z), turn)
        b.take(small_boat(k, long), m)
        for e in (-1, 1):
            q = (m @ [e * long * .40, long * .05, 0, 1])[:3]
            b.tube([q, (x + (q[0] - x) * .5, roof(1, z) - .06, z)], .0035, 3, 'rope')
    # one more plank for it, clamped over two stumps, half planed
    tx, tz0, tz1 = 5.62, .10, 1.72
    for z in (tz0 + .25, tz1 - .30):
        b.lathe([(.17, 0), (.155, .10), (.145, .55), (.001, .55)], 9, (tx + .02 * z, 0, z), 'bark', .02)
        b.drum((tx + .02 * z, .29, z), .16, .29)
    b.plank((tx - .03, .575, tz0 - .22), (tx + .05, .575, tz1 + .16), .21, .045, UP, 'warm:cream', 4, .006, .012, .08)
    b.stop((tx, .58, (tz0 + tz1) / 2), (.12, .03, .96))
    s = Bag(4)
    s.box((0, .035, 0), (.035, .032, .13), 'warm', 0, .008), s.box((0, .085, .03), (.020, .03, .02), 'warm')
    b.take(s, place((tx + .01, .60, .72), .12))
    shavings(b, [(tx + r.normal() * .22, .004, r.uniform(tz0 - .2, tz1 + .1)) for _ in range(24)]), shavings(b, [(tx + r.uniform(-.07, .08), .60, r.uniform(.86, 1.3)) for _ in range(9)])
    for k in range(7):                                         # offcuts
        a, x, z = r.uniform(0, TAU), tx - .55 + r.uniform(-.2, .3), r.uniform(.1, 1.6)
        q = v3(math.cos(a), 0, math.sin(a)) * r.uniform(.05, .13)
        b.plank(v3(x, .018, z) - q, v3(x, .024, z) + q, r.uniform(.05, .09), .022, UP, 'warm:cream', 1, .003)
    # its first ribs, that turned out too small: they hang one over the other from one peg
    px, py = 5.10, 2.02
    b.tube([(px, py - .03, -D), (px, py + .01, -D + .19)], [.021, .017], 10, 'bark')
    for k, w_ in enumerate((.30, .42, .56, .72)):
        u = np.linspace(-1, 1, 15)
        b.tube(np.stack([px + .01 * (-1) ** k + w_ / 2 * np.sin(u * 1.45) / math.sin(1.45), py + .028 - w_ * .62 * np.abs(u) ** 2.3, 0 * u - D + .165 - .038 * k + .01 * u], 1), np.linspace(.018, .016, 15), 7, ('warm:cream', 'wood', 'warm', 'grey')[k], wob=.05)
    # and a board on two stones that stick out of the wall: what has been read, and what was made for some child
    sx, sy = 6.36, 1.38
    for x in (sx - .34, sx + .30):
        b.box((x, sy - .045, -D + .09), (.05, .035, .12), 'fieldstone', .1, .015, .1)
    b.plank((sx - .50, sy + .004, -D + .13), (sx + .48, sy - .010, -D + .13), .22, .030, UP, 'wood', 3, .005, 0, .06)
    home.books(b, (sx - .24, sy + .017, -D + .13), .36, 11, 0., .20, tiles=('leather', 'indigo', 'wool:mauve', 'leather', 'linen:ochre', 'sack'))
    home.toy_cart(b, (sx + .20, sy + .010, -D + .15), .15, ('warm', 'linen:sky'), 4, .35)
    # rope, on two pegs
    for k, (x, y, q, n) in enumerate(((2.98, 1.62, .15, 4), (2.62, 1.50, .12, 3))):
        b.tube([(x, y + q - .02, D), (x, y + q + .01, D - .14)], [.018, .014], 6, 'bark')
        for j in range(n):
            t = np.linspace(0, TAU, 15)[:-1]
            b.ring(np.stack([x + np.sin(t) * (q - .006 * j), y - .02 * j + np.cos(t) * (q + .012 * j), 0 * t + D - .045 - .024 * j], 1), .013, 5, 'rope')
    # a mat of old rags before the fire, braided from whatever was at hand
    home.braided_rug(b, (1.80, .004, -1.36), .68, .50, ('linen:mauve', 'wool:pumpkin', 'linen:sky', 'wool:cream', 'linen:ochre', 'wool:sage', 'indigo', 'wool:red'), 5, .12)
    # chips, a heap of wool, and two lanterns wherever there was a nail
    for k, (x, z, s, t) in enumerate(((5.80, -2.98, .34, 'wool:mauve'),)):
        crumple(b, (x, -.01, z), s, s * .85, s * .62, t, 40 + k, 36, 11)
        b.drum((x, s * .3, z), s * .75, s * .3)
    sack_of(b, (6.42, 0, -2.84), .30, .74, 'sack', 1, .06), sack_of(b, (6.46, 0, -2.20), .25, .56, 'linen:ochre', 2, -.05)
    for k, (y, z, q, h, t) in enumerate(((1.98, 1.62, .17, .20, 'straw'), (1.86, 2.16, .21, .17, 'straw:brown'), (2.02, 2.72, .15, .27, 'straw:ochre'))):      # baskets, on the wall that is one's own now
        basket(b, (HALF, y, z), q, h, t, k)
    braid(b, (2.95, roof(1, -2.2) - .35, -2.2), .60, 'onion', .042, 10, 3), braid(b, (3.12, roof(1, -2.2) - .30, -2.12), .48, 'garlic', .034, 9, 4)
    string_of(b, (.36, 2.30, -2.60), (1.30, 2.58, -2.95), .22, 10, .10, .020, 'wool', 5)
    lantern(b, (1.35, 1.90, .78), 1.15, roof(1, .78) - .12 - 1.90), lantern(b, (4.75, 1.98, 1.85), 1.25, roof(1, 1.85) - .12 - 1.98)
    b.lamps += [Lamp((1.35, 1.90, .78), .85), Lamp((4.75, 1.98, 1.85), 1.05)]
    lantern(b, (5.75, 2.05, -2.55), 1.0, roof(1, -2.55) - .12 - 2.05)
    b.lamps.append(Lamp((5.75, 2.05, -2.55), .7))
    b.soil(lambda p, f, t: (None, np.where((p[:, 0] > HALF - .1) & (t == NAMES.index('plaster')) & (abs(f[:, 1]) < .5), step(.24, .40, SOFT(p + 3.1, 1.1) + .10 * SOFT(p, .3)), 0)), None, 'fieldstone')      # where plaster fell off nobody put it back
    b.soil(lambda p, f, t: (None, np.where((p[:, 0] > HALF) & (p[:, 1] < .05) & (f[:, 1] > .8), .30 + .5 * SOFT(p, .7), 0)), None, 'moss')
    # the boat itself: see boat()
    b.mark('boat', (4.55, .92, -.98), 9)
    b.solid.append(['box', [4.55, .62, -.98], [1.15, .5, .12], float(np.radians(9))])      # only its middle stops feet: whoever leans on it pushes it


# ============================================================ what moves, each round its own zero
def hull(long, wide, high, n=17, stem=.55):
    """the outside of a boat: (along -1..1, how far down from the edge 0..1) -> place. Zero in the middle of its edge"""
    def P(t, v, side, off=0.):
        a, d = np.abs(t), np.maximum(v, 0.)
        w = wide / 2 * (1 - a ** 2.6) ** .72 * (1 - .10 * (t > 0) * a)
        rise = high * (.42 * a ** 2.4 + .06 * (t > 0) * a ** 3)
        y = rise - v * (high + rise * (1 - stem * .4))
        x = t * long / 2 * (1 - .13 * d ** 1.5 * a)
        z = side * (w * (1 - d ** 2.4) ** .62 + off)
        return np.stack(np.broadcast_arrays(x, y, z), -1)
    return P


def boat():
    """3.7 m of boat, longer than the door is high. It hangs from four ropes and is a bed. Two planks at the bow are still missing. +x: the bow"""
    b = Bag(77)
    r = b.r
    L, B, T = 3.70, 1.16, .56
    P = hull(L, B, T)
    t = np.linspace(-.985, .985, 19)
    rows = np.array([0, .16, .33, .50, .68, .86, 1.0])
    for s in (-1, 1):
        for k in range(len(rows) - 1):                         # strakes: each one lies over the next like straw on a roof
            gone = s > 0 and k in (0, 1)
            q = t if not gone else t[:13 - 2 * k]
            v0, v1 = rows[k], min(rows[k + 1] + .035, 1.)
            a, c = P(q, v0, s, .004), P(q, v1, s, .026)
            G = np.stack([c, (a + c) / 2 + 0, a])
            U = np.stack(np.meshgrid(q * L / 2, [v1 * .8 + k * .37, (v0 + v1) * .4 + k * .37, v0 * .8 + k * .37]), -1)[..., ::-1]
            tile = 'warm' if (k + (s > 0)) % 3 else 'wood'
            b.grid(G, U, tile, 0, flip=s < 0)
            e = P(q, v1, s, .002)                               # the edge of a plank throws its own shade
            b.grid(np.stack([e, c]), np.stack(np.meshgrid(q * L / 2, [0, .02]), -1)[..., ::-1], 'dark', 0, flip=s < 0)
            i, j = P(q, v0, s, -.018), P(q, min(v1, .985), s, -.016)
            b.grid(np.stack([j, i]), np.stack(np.meshgrid(q * L / 2, [.2, 0]), -1)[..., ::-1], 'wood', 0, flip=s > 0)
            if gone:                                            # where it ends one looks onto its end grain
                b.quads([[P(q[-1], v1, s, .026), P(q[-1], v1, s, -.016), P(q[-1], v0, s, -.018), P(q[-1], v0, s, .004)]], [[(0, 0), (.04, 0), (.04, .1), (0, .1)]], 'end', flip=False)
                b.quads([[P(q[-1], v0, s, .004), P(q[-1], v0, s, -.018), P(q[-1], v1, s, -.016), P(q[-1], v1, s, .026)]], [[(0, 0), (.04, 0), (.04, .1), (0, .1)]], 'end', flip=False)
        for q in (.46, .62, .77, .90) if s > 0 else ():          # there one sees its ribs
            e = P(np.full(7, q), np.linspace(-.02, .55, 7), s, -.022)
            b.tube(e, .020, 5, 'warm:cream', wob=.06)
        q = t if s < 0 else t[:13]
        e = P(q, .0, s, .006) + UP * .012
        b.tube(e, .030, 6, 'wood', wob=.05)
    e = np.array([P(np.array(-.985 if k else .985), v, 1)[...] * [1.012, 1, 0] for k in (1,) for v in (-.12, 0, .3, .6, .9, 1.)])      # stem and stern post
    b.tube(e, .038, 6, 'wood', wob=.05)
    e = np.array([P(np.array(.985), v, 1) * [1.012, 1, 0] for v in (-.30, -.12, 0, .3, .6, .9, 1.)])
    e[0] += [.06, .05, 0]
    b.tube(e, [.030, .040, .040, .040, .040, .036, .03], 6, 'wood', wob=.05)
    q = np.linspace(-.95, .95, 9)
    b.tube(P(q, 1., 1) * [1, 1, 0] - UP * .012, .034, 6, 'wood', wob=.05)      # the keel
    # inside: hay, a sheet of sacking, on it far too many blankets
    def bed(x, z, y0, edge=0.):
        w = np.maximum(B / 2 * (1 - (np.abs(x) / (L / 2)) ** 2.6) ** .72 - .035 - edge, .01)
        return y0 - .10 * (np.abs(z) / w) ** 3
    X, V = np.linspace(-1.66, 1.66, 17), np.linspace(-1, 1, 7)
    G = []
    for v in V:
        row = []
        for x in X:
            w = B / 2 * (1 - (abs(x) / (L / 2)) ** 2.6) ** .72 - .045
            row.append((x, -.10 + .05 * SOFT(v3(x, 0, v * w), .25) - .10 * abs(v) ** 3 + .10 * (abs(x) / 1.7) ** 4, v * w))
        G.append(row)
    b.grid(np.array(G)[::-1], np.stack(np.meshgrid(X, V * .5), -1)[::-1], 'straw', b.group())
    # the big quilt: stripes of whatever was left over, no two as wide. It hangs down over the side one gets in
    stripes = np.cumsum([0, .17, .11, .20, .13, .19, .10, .22, .14, .18])
    cols = ('wool', 'linen:ochre', 'indigo', 'linen:cream', 'wool:sage', 'linen:pumpkin', 'wool:mauve', 'linen:sky', 'wool:ochre')
    xq = -.62
    vs = np.linspace(0, 1, 13)
    def quilt(x, v, lift=0.):
        w = B / 2 * (1 - (abs(x) / (L / 2)) ** 2.6) ** .72
        puff = .035 * abs(math.sin(v * 9.)) + .05 * SOFT(v3(x * 1.3, v * 2, 3.), .35)
        if v < .62:                                            # over whoever sleeps in it
            z = -w * .88 + v / .62 * (w * 1.93)
            y = .035 + .115 * math.sin(math.pi * min(v / .60, 1.)) ** .7 + puff
            return (x, y + .05 * max(0, v - .5) / .12, z)
        k = (v - .62) / .38                                    # down the side
        long = .40 + .07 * math.sin(x * 5.) + .05 * math.sin(x * 11 + 1)
        return (x + .02 * math.sin(k * 5 + x * 7), .075 - k * long - .02 * (1 - k), w * 1.05 + .055 + .02 * math.sin(k * 3 + x * 13) + .012 * k)
    for i in range(len(cols)):
        xs = np.linspace(xq + stripes[i], xq + stripes[i + 1], 4)
        G = np.array([[quilt(x, v) for x in xs] for v in vs])
        U = np.stack(np.meshgrid(xs, vs * 1.6), -1)
        b.grid(G[::-1], U[::-1], cols[i], b.group())
        b.grid(G[::-1] + [0, -.006, -.006], U[::-1], cols[i], b.group(), flip=True)
    for x, z, a, t, s in ((-1.24, -.10, .25, 'linen:cream', 1.), (-1.02, .16, -.35, 'wool:pumpkin', .85), (-1.40, .12, .9, 'linen:sky', .7)):      # cushions, more than one head needs
        pillow(b, (x, .0 + .05 * (s < .9), z), (.27 * s, .078 * s, .19 * s), t, a, -.12, .10, int(100 * abs(x)))
    # four ropes, made fast to its edge
    for q in (-.60, .56):
        for s in (-1, 1):
            m = P(np.array(q), .0 if s < 0 or q < 0 else .34, s, .004) + UP * .012
            an = np.linspace(0, TAU, 7)[:-1]
            b.ring(m + np.stack([0 * an, np.cos(an) * .045, np.sin(an) * .045], -1), .013, 4, 'rope')
            b.mark('tie_%d%d' % (q > 0, s > 0), m + UP * .04)
    b.lathe([(.10, 0), (.115, .012), (.10, .02), (.001, .02)], 10, (1.22, -.045, -.10), 'wood', .03)      # breakfast, in the bow
    b.bowl((1.22, -.028, -.10), .062, .045, 'glaze', 10)
    return b


def small_boat(k, long):
    """one of the first tries, on two strings. Zero in the middle of its edge"""
    b = Bag(90 + k)
    P = hull(long, long * (.40 - .02 * k), long * .20)
    n, t = 9, np.linspace(-.97, .97, 9)
    v = np.array([0, .4, .75, 1.])
    tile = ('bark', 'grey', 'warm', 'warm')[k]
    for s in (-1, 1):
        G = np.array([P(t, q, s) for q in v[::-1]])
        U = np.stack(np.meshgrid(t * long / 2, v[::-1] * .1), -1)
        b.grid(G, U, tile, b.group(), flip=s < 0), b.grid(G * [.95, 1, .88] + [0, .004, 0], U, 'wood', b.group(), flip=s > 0)
        b.tube(P(t, 0., s), long * .013 + .002, 4, 'wood')
    if k == 2:                                                 # a sail out of a sock's leg would be too much: only a mast
        b.tube([(0, -long * .15, 0), (0, long * .42, 0)], .006, 5, 'warm')
    if k == 3:                                                 # the first one with planks
        for s in (-1, 1):
            for q in (.33, .66):
                b.tube(P(t, q, s, .003), .004, 3, 'dark')
    return b


def build():
    b = Bag(71)
    b.lamps, b.doors, b.rafters = [], [], []
    shell(b), floors(b), fires(b), tables(b), washing(b), tidy(b), untidy(b)
    zm = (FIRE[0] + FIRE[1]) / 2
    for s in (-1, 1):
        b.lamps.append(Lamp((s * .30, FIRE[2] + .30, zm), .80, .10, 'ember', .12))
        b.lamps.append(Lamp((s * .62, FIRE[2] + .26, zm), .75, .10, 'ember', .20))
    for k, q in enumerate(DOORS):
        b.mark('door_%d' % k, ((q[0] + q[1]) / 2, 0, D), 0)
    return b

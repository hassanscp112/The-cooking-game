"""The inside of the long low house, from the inner wall face inwards. Metres in the house's own frame: zero on the floor in the middle, +z out of the front door, +x to the right for
somebody who looks at the front from the street. Whoever lives here knits, and has never finished anything: one scarf runs over every beam of the house and is not done yet. And
somebody sleeps on the warm bench of the stove, under all the quilts there are. One sees two socks and the tail of a nightcap, and how the quilts go up and down.
Stuffs may be dyed ('wool:red'). What moves is made in pieces(), each with its own place to turn round; game/village/sleeper/sleeper.gd moves them.
    python3 make_sleeper.py [--quick]        then godot --import"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art', 'village')]
sys.argv, _args = [sys.argv[0], 'none'], sys.argv
import one                                                     # noqa: F401,E402  the village's tools without working out its whole land
import house_sleeper as OUTSIDE  # noqa: E402
sys.argv = _args
for _m in ('tiles', 'camp', 'leaves'):                         # both tool boxes have files of these names
    sys.modules.pop(_m, None)
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
sys.path.insert(0, HERE)
import hand  # noqa: E402
from hand import SOFT, TAU, UP, Bag, place, step, unit, v3  # noqa: E402
from tiles import NAMES  # noqa: E402

DYES = ('', 'red', 'ochre', 'blue', 'sage', 'pumpkin', 'cream', 'mauve', 'leaf', 'char', 'brown', 'snow', 'sky', 'rose', 'lime', 'night', 'clay')      # DYES in game/village/sleeper/room.gdshader
WOOL = ('red', 'ochre', 'blue', 'sage', 'pumpkin', 'cream', 'mauve', 'leaf', 'sky', 'rose', 'brown')


def _tris(self, p, u, tile, smooth=0, blend=None):
    """as in hand.py, but a tile may be dyed: 'wool:sage'"""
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
from household import cloth as C, crocks as K, falling, furniture as F, home as M, lights as LI, metal as T, wax as WX  # noqa: E402
from light import Door, Lamp  # noqa: E402
from parts import wall  # noqa: E402

_has = C.has
C.has = lambda t: t if str(t).partition(':')[0] in NAMES else _has(t)      # dyed stuff is known in this house

W, D, H = 5.8, 2.8, 2.4
DEEP = .4 - OUTSIDE.DEEP - .02                                 # so deep in the wall stands the horn, seen from inside
DOOR = (.7, 2.0, 0, 2.12)
WINDOWS = [(side, s - w / 2, s + w / 2, y - h / 2, y + h / 2) for side, s, y, w, h in OUTSIDE.WINDOWS]
HOOD = OUTSIDE.roof()
roof = lambda x, z: HOOD.under(x, z) - .05
TIES = (-3.30, -.45, 2.72)                                     # the beams across the room, their lower edge 2.33 over the floor
BED = (-3.95, -1.62, -2.8, -1.62, .70)                         # x0 x1 z0 z1 and how high the warm bench is
LIES = BED[4] + .125                                           # the mattress on it
FIRE = v3(-3.98, .50, -.62)                                    # the mouth of the stove, it looks to +x


def pane(b, side, a, c, lo, hi):
    """a window seen from inside: its niche, slanting so that more light comes in, open to the glass: the glass itself comes with the outside (craft.glass)"""
    f = {'front': lambda t, y, o: v3(t, y, D + o), 'back': lambda t, y, o: v3(t, y, -D - o), 'left': lambda t, y, o: v3(-W - o, y, t), 'right': lambda t, y, o: v3(W + o, y, t)}[side]
    m = f((a + c) / 2, (lo + hi) / 2, DEEP / 2)
    DARK = ('blue', 'mauve', 'leaf', 'brown', 'red')


# ------------------------------------------------------------ what the shapes are made with
def loft(b, path, a, c, up, tile, n=16, ribs=0, deep=0., bands=(), shut=(True, True), scale=1.):
    """something soft along a line: at each place a high (towards up) and c wide. ribs: so many knitted ribs round it, deep: how deep. bands: ((from, to, tile), ...) as shares of its length"""
    p = np.asarray(path, float)
    m = len(p)
    a, c = np.broadcast_to(np.asarray(a, float), (m,)), np.broadcast_to(np.asarray(c, float), (m,))
    d = unit(np.gradient(p, axis=0))
    t = np.linspace(0, TAU, n + 1)
    f = 1 + deep * np.cos(t * ribs) if ribs else np.ones(n + 1)
    f[-1] = f[0]
    u, P = np.asarray(up, float), []
    for i in range(m):
        u = unit(u - (u @ d[i]) * d[i])
        s = np.cross(d[i], u)
        P.append(p[i] + np.outer(np.cos(t) * f * a[i], u) + np.outer(np.sin(t) * f * c[i], s))
    P = np.array(P)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    U = np.stack(np.meshgrid(t / TAU * max(.12, float((a + c).max()) * math.pi), L), -1) * scale + b.r.random(2) * 2
    g = b.group()
    of = [tile] * (m - 1)
    for lo, hi, w in bands:
        for i in range(m - 1):
            if lo <= (L[i] + L[i + 1]) / 2 / L[-1] <= hi:
                of[i] = w
    i = 0
    while i < m - 1:
        j = i
        while j < m - 1 and of[j] == of[i]:
            j += 1
        b.grid(P[i:j + 1], U[i:j + 1], of[i], g)
        i = j
    for k, on, turn in ((0, shut[0], True), (-1, shut[1], False)):
        if on:
            q, w = P[k][:-1], P[k][:-1].mean(0)
            x = np.arange(n)
            y = (x + 1) % n
            q = np.stack([np.repeat(w[None], n, 0), q[y if turn else x], q[x if turn else y]], 1)
            b.tris(q, (q - w) @ np.stack([u, np.cross(d[k], u)], 1), of[k], g)
    return P


def clew(b, at, r, tile, seed=0, bundles=4, tail=0.):
    """a ball of wool: a round body, and over it the last rounds of its thread, four threads side by side"""
    g = np.random.default_rng(seed)
    at = np.asarray(at, float)
    v = np.linspace(-1.45, 1.45, 7 if bundles else 6)
    v = np.concatenate([[-math.pi / 2 + .003], v[1:-1], [math.pi / 2 - .003]])
    b.lathe([(math.cos(q) * r * .96, math.sin(q) * r * .97) for q in v], 13 if bundles else 11, at, tile, .012, axis=unit(g.normal(size=3)))
    way = g.normal(size=3)
    for k in range(bundles):
        n = unit(way + g.normal(size=3) * 1.25)
        x = unit(np.cross(n, [.3, 1., .2]))
        y = np.cross(n, x)
        m = 9
        t = np.linspace(0, TAU * g.uniform(.55, .72), m) + g.uniform(0, TAU)
        j = np.arange(5)
        w = np.sin(np.linspace(0, math.pi, m)) ** .3
        o = (j - 2) * r * .130 * (.6 + .4 * w[:, None]) + r * g.uniform(-.25, .25)
        h = r * np.where(j % 2, 1.035 + .012 * k, .945 + .012 * k) * (.95 + .05 * w[:, None])
        q = np.sqrt(np.maximum(h * h - o * o, 0))
        P = at + (np.cos(t)[:, None] * q)[..., None] * x + (np.sin(t)[:, None] * q)[..., None] * y + o[..., None] * n
        b.grid(P, np.stack([np.repeat((j * .016)[None], m, 0), np.repeat((t * r)[:, None], 5, 1)], -1), tile, b.group(), flip=True)
    if tail:
        a = v3(math.cos(tail), 0, -math.sin(tail))
        c = np.cross(UP, a)
        f = at - UP * (r - .003)
        b.tube(b.bend([f + a * r * .75 + UP * r * .55, f + a * r * 1.15, f + a * r * 1.8 + c * r * .5, f + a * r * 2.5 - c * r * .5, f + a * r * 3.2 + c * r * .2], 4), .0028, 5, tile)


def heap_of(b, at, rx, rz, many, r, seed, dyes=WOOL, fine=2):
    """balls in a basket, each lies on the others. fine: so many of the topmost are wound in full"""
    g = np.random.default_rng(seed)
    at, lie = np.asarray(at, float), []
    first = int(g.integers(len(dyes)))
    for k in range(many):
        s = r * g.uniform(.84, 1.14)
        best = None
        for _ in range(60):                                    # it rolls to where it lies lowest
            t, q = g.uniform(0, TAU), math.sqrt(g.random())
            x, z = math.cos(t) * q * max(rx - s, 0), math.sin(t) * q * max(rz - s, 0)
            y = s
            for c, o in lie:
                f = (s + o) ** 2 * .93 - (x - c[0]) ** 2 - (z - c[2]) ** 2
                if f > 0:
                    y = max(y, c[1] + math.sqrt(f))
            if best is None or y < best[1]:
                best = (x, y, z)
        lie.append((v3(*best), s))
    order = np.argsort([-c[1] for c, _ in lie])
    for k, i in enumerate(order):
        c, s = lie[i]
        dye = 'wool:' + dyes[(first + int(i) * 4) % len(dyes)]
        clew(b, at + c, s, dye, seed * 9 + k, 3 if k < fine else 1 if k < 4 else 0)


def skein(b, top, long, dye, seed=0, wide=.034):
    """wool as it hangs to dry: five loops of thick thread, each a little longer or shorter, a string of another colour round their middle"""
    g = np.random.default_rng(seed)
    n = 18
    t = np.linspace(0, TAU, n + 1)[:-1]
    q = g.uniform(-.25, .25)
    s = v3(math.sin(q), 0, math.cos(q))
    a = np.cross(UP, s)
    top = np.asarray(top, float)
    for k in range(5):
        l = long * g.uniform(.90, 1.06)
        o = (k - 2) * .0125
        w = wide * g.uniform(.8, 1.25)
        x = np.sin(t) * w * (1 - .50 * np.cos(t)) * (1 - .62 * np.exp(-((np.cos(t) + .12) / .30) ** 2))
        p = top - UP * ((1 - np.cos(t)) * l / 2)[:, None] + s * x[:, None] + a * (o * (1 - .45 * np.exp(-((np.cos(t) + .12) / .30) ** 2)) + .005 * np.sin(t * 2 + k * 2))[:, None]
        b.ring(p, .0130, 4, 'rope:' + dye)
    c = np.linspace(0, TAU, 11)[:-1]
    y = top - UP * long * .55
    for k in range(2):
        b.ring(y + UP * .008 * k + s * (np.cos(c) * .031)[:, None] + a * (np.sin(c) * .031)[:, None], .0042, 5, 'wool:cream' if dye != 'cream' else 'wool:red')


def twist(b, a, c, r, dye, seed=0):
    """the same wool put away: two thick strands wrung round each other, a loop at one end, the other end tucked through it"""
    a, c = np.asarray(a, float), np.asarray(c, float)
    d = unit(c - a)
    s = unit(np.cross(d, UP))
    L = np.linalg.norm(c - a)
    n = 14
    f = np.linspace(0, 1, n)
    rad = r * .60 * np.interp(f, [0, .06, .2, .8, .94, 1], [.55, .85, 1., 1., .85, .5])
    for k in (0, 1):
        ph = f * TAU * 1.35 + k * math.pi + seed
        off = r * .50 * np.interp(f, [0, .15, .85, 1], [.75, 1, 1, .6])
        p = a + (c - a) * f[:, None] + UP * (np.cos(ph) * off)[:, None] + s * (np.sin(ph) * off)[:, None]
        b.tube(p, rad, 6, 'rope:' + dye)
    t = np.linspace(0, TAU, 9)[:-1]
    b.ring(c + d * .004 + UP * (np.cos(t) * r * .55)[:, None] + s * (np.sin(t) * r * .62)[:, None], r * .26, 6, 'rope:' + dye)


def log(b, a, c, r, seed=0, split=.62, bark='bark', heart='warm', n=14):
    """firewood from a to c. split: how much of its round is left: 1 a branch, .5 a half, .3 a quarter"""
    g = np.random.default_rng(seed)
    a, c = np.asarray(a, float), np.asarray(c, float)
    d = unit(c - a)
    x = unit(np.cross(d, UP) if abs(d[1]) < .9 else v3(1, 0, 0))
    y = np.cross(x, d)
    spin = g.uniform(0, TAU)
    x, y = x * math.cos(spin) + y * math.sin(spin), y * math.cos(spin) - x * math.sin(spin)
    m = 6
    w = np.linspace(0, TAU * split, n + 1) if split < .99 else np.linspace(0, TAU, n + 1)
    off = r * (.36 if split < .99 else 0)
    mid = w.mean()
    rows = []
    for i in range(m):
        k = r * (1 + .05 * SOFT(np.stack([np.cos(w) * 3, np.sin(w) * 3, 0 * w + i * .8 + seed], 1), 1.) * 2)
        if split >= .99:
            k[-1] = k[0]
        o = a + (c - a) * i / (m - 1) + (x * g.normal() + y * g.normal()) * r * .04
        q = o + np.outer(np.cos(w) * k - math.cos(mid) * off, x) + np.outer(np.sin(w) * k - math.sin(mid) * off, y)
        if split < .99:                                        # the split faces, a little torn, meet at the heart
            h = o - (x * math.cos(mid) + y * math.sin(mid)) * off * (1 + g.uniform(-.15, .15))
            in_ = [q[-1] + (h - q[-1]) * f + (x * g.normal() + y * g.normal()) * r * .03 for f in (.33, .66)] + [h] + [h + (q[0] - h) * f + (x * g.normal() + y * g.normal()) * r * .03 for f in (.33, .66)]
            q = np.concatenate([q, in_, q[:1]])
        rows.append(q)
    P = np.array(rows)
    L = np.linalg.norm(c - a)
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[0], axis=0), axis=1))])
    U = np.stack(np.meshgrid(per, np.linspace(0, L, m)), -1) + g.random(2) * 2
    b.grid(P[:, :n + 1], U[:, :n + 1], bark, b.group(), flip=True)
    if split < .99:
        k = len(w) + 3
        b.grid(P[:, n:k], U[:, n:k], heart, b.group(), flip=True), b.grid(P[:, k - 1:], U[:, k - 1:], heart, b.group(), flip=True)
    for i, turn in ((0, True), (-1, False)):
        q = P[i][:-1]
        o = q.mean(0) + d * (-.004 if i == 0 else .004)
        j = np.arange(len(q))
        e = (j + 1) % len(q)
        t = np.stack([np.repeat(o[None], len(q), 0), q[j if turn else e], q[e if turn else j]], 1)
        b.tris(t, np.stack([(t - o) @ x, (t - o) @ y], -1) + .5, 'end' if heart != 'coal' else 'coal')


def stone(b, at, half, seed=0, tile='fieldstone', turn=0.):
    """one out of the field: round, with two or three flat places"""
    g = np.random.default_rng(seed)
    n, m = 13, 8
    v = np.linspace(-math.pi / 2, math.pi / 2, m)
    t = np.linspace(0, TAU, n + 1)
    D = np.stack([np.cos(v)[:, None] * np.cos(t), np.repeat(np.sin(v)[:, None], n + 1, 1), -np.cos(v)[:, None] * np.sin(t)], -1)
    k = np.ones(D.shape[:2])
    for _ in range(9):
        o = unit(g.normal(size=3))
        k = np.minimum(k, g.uniform(.74, .90) / np.maximum(D @ o, .05))
    k = k * (1 + .06 * SOFT(D + seed, .5))
    k[:, -1] = k[:, 0]
    P = D * k[..., None] * np.asarray(half, float)
    U = np.stack([np.repeat(t[None], m, 0) * half[0], -np.repeat(v[:, None], n + 1, 1) * half[1]], -1) + g.random(2) * 2
    s = Bag(seed)
    s.grid(P, U, tile, s.group())
    b.take(s, place(at, turn))


def clay(b, f, lo, hi, cell, tile):
    """one body of clay from f(places) < 0, however its parts grow into each other"""
    from skimage.measure import marching_cubes
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    X = np.stack(np.meshgrid(*[lo[i] + np.arange(n[i]) * cell for i in range(3)], indexing='ij'), -1)
    V = f(X.reshape(-1, 3)).reshape(X.shape[:3])
    v, t, nor, _ = marching_cubes(V, 0., spacing=(cell,) * 3)
    v = v + lo
    p = v[t]
    face = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    m = p.mean(1)
    e = cell * .2
    out = np.stack([f(m + np.eye(3)[i] * e) - f(m - np.eye(3)[i] * e) for i in range(3)], 1)
    w = np.sum(face * out, 1) < 0
    p[w] = p[w][:, ::-1]
    k = (np.abs(unit(out)) * [1., .80, 1.]).argmax(1)
    e = np.sort(np.concatenate([t[:, :2], t[:, 1:], t[:, ::2]]), 1)      # one side for a whole patch: its neighbours vote
    of = np.tile(np.arange(len(t)), 3)
    o = np.lexsort(e.T)
    e, of = e[o], of[o]
    same = np.all(e[1:] == e[:-1], 1)
    a, c = of[:-1][same], of[1:][same]
    side = np.eye(3)[k]
    fit = np.abs(unit(out)) > .25
    for _ in range(24):
        v_ = side * 1.2
        np.add.at(v_, a, side[c]), np.add.at(v_, c, side[a])
        side = np.eye(3)[np.where(fit, v_, -1).argmax(1)]
    k = side.argmax(1)
    u = np.where((k == 0)[:, None, None], np.stack([p[..., 2], -p[..., 1]], -1), np.where((k == 1)[:, None, None], p[..., [0, 2]], np.stack([p[..., 0], -p[..., 1]], -1)))
    b.tris(p, u, tile, b.group())


def _box(p, mid, half, r):
    q = np.abs(p - np.asarray(mid, float)) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r


def _melt(a, c, k):
    h = np.clip(.5 + .5 * (c - a) / k, 0, 1)
    return c + (a - c) * h - k * h * (1 - h)


def _dig(a, c, k):
    return -_melt(-a, c, k)


def _arch(p, y, z, r, up, ax=2):
    """a vault: r wide to each side of z, straight up to y + up, round above"""
    d = p[:, ax] - z
    h = p[:, 1] - y
    return np.maximum(np.where(h > up, np.hypot(d, h - up) - r, np.abs(d) - r), -h)


# ------------------------------------------------------------ the house
def curtain(b, side, a, c, lo, hi, dye, seed=0):
    """two heavy curtains on wooden rings, half drawn: the day is too bright for somebody who sleeps"""
    m = {'front': place(v3((a + c) / 2, hi + .13, D), math.pi), 'back': place(v3((a + c) / 2, hi + .13, -D)), 'right': place(v3(W, hi + .13, (a + c) / 2), -math.pi / 2)}[side]
    g = np.random.default_rng(seed + 60)
    s = Bag(seed + 60)
    w = c - a
    M.rod(s, (0, 0, .023), w + .10, 0.)
    for e in (-1, 1):
        s.box((e * (w / 2 + .09), .001, .010), (.032, .045, .013), 'warm', 0, .006)
    out = .058
    long = hi + .13 - lo + .10
    for e, part in ((-1, .40), (1, .30)):
        folds = 5 if part > .35 else 4
        n = folds * 4 + 1
        x = np.linspace(0, 1, n)
        ys = np.array([-.022, -.05, -.16, -.42, -.74, -1.]) * np.array([1, 1] + [long] * 4)
        rows = []
        for i, y in enumerate(ys):
            f = i / (len(ys) - 1)
            deep = .015 + .020 * step(0, .5, f)
            ph = x * folds * TAU + .5 * np.sin(x * 5 + seed) * f + e
            wide = w * part * (1 - .10 * math.sin(f * math.pi) + .10 * f)
            xx = e * (w / 2 + .05 - x * wide) + .010 * np.sin(ph) * f
            rows.append(np.stack([xx, np.full(n, y) + .010 * np.sin(x * 9 + seed) * f, out + deep * np.cos(ph) + .008 * SOFT(np.stack([x * 3, 0 * x + f * 3, 0 * x + seed], 1), 1.)], 1))
        X = np.array(rows)[::-1]
        X = X if e < 0 else X[:, ::-1]
        nn = unit(np.cross(np.gradient(X, axis=1), np.gradient(X, axis=0)))
        V = np.stack(np.meshgrid(np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(X[2], axis=0), axis=1))]), X[:, 0, 1]), -1)
        s.grid(X, V, 'wool:' + dye, s.group())
        j, i = np.ix_(np.arange(len(X)), np.arange(n))
        s.grid((X - nn * .004)[j, i], V[j, i], 'wool:' + dye, s.group(), flip=True)
        hem = np.array(X[0])
        s.tube(hem, .0075, 4, 'wool:cream')
        for j in range(folds + 1):                             # rings of wood, one at every fold
            q = X[-1][min(j * 4, n - 1)]
            t = np.linspace(0, TAU, 9)[:-1]
            s.ring(np.stack([np.full(8, q[0]) + .004 * np.sin(t), np.cos(t) * .021 - .003, out + np.sin(t) * .021], 1), .0040, 3, 'warm')
    b.take(s, m)


def shell(b):
    holes = {}
    for side, a, c, lo, hi in WINDOWS:
        holes.setdefault(side, []).append((a, c, lo, hi))
    front = [(W - q[1], W - q[0], q[2], q[3]) for q in [DOOR] + holes.get('front', [])]
    for k, (o, dx, long, cut_, top) in enumerate((((-W, 0, -D), (1, 0, 0), 2 * W, [(q[0] + W, q[1] + W, q[2], q[3]) for q in holes.get('back', [])], lambda s: roof(s - W, -D)),
                                                 ((W, 0, -D), (0, 0, 1), 2 * D, [(q[0] + D, q[1] + D, q[2], q[3]) for q in holes.get('right', [])], lambda s: roof(W, s - D)),
                                                 ((-W, 0, D), (0, 0, -1), 2 * D, [], lambda s: roof(-W, D - s)), ((W, 0, D), (-1, 0, 0), 2 * W, front, lambda s: roof(W - s, D)))):
        wall(b, o, dx, long, H, 'plaster', cut_, cell=.19, bulge=.034, top=top, seed=k + 1)
        p, n = b.p[-1], np.cross(dx, UP)                       # put on by hand: smaller waves over the big ones, none at the edges of doors and windows
        s, y = (p - np.asarray(o, float)) @ np.asarray(dx, float), p[..., 1]
        far = np.full(s.shape, 9.)
        for q in cut_:
            far = np.minimum(far, np.hypot(np.maximum(np.maximum(q[0] - s, s - q[1]), 0), np.maximum(np.maximum(q[2] - y, y - q[3]), 0)))
        k_ = step(0, .12, far) * step(0, .15, np.minimum(s, long - s))
        d = (p - np.asarray(o, float)) @ n
        b.p[-1] = p + n * ((np.clip((d + SOFT(p + 5, .30) * .018 + SOFT(p + 9, .13) * .008) * .65 - .010, -.026, .006) * k_ - d)[..., None])      # never further out: boards and curtains stand before it
    b.soil(lambda p, f, t: (.85 * step(.30, .02, p[:, 1] + .12 * SOFT(p, .5) + .05 * SOFT(p, .14)) * (np.abs(f[:, 1]) < .5), None), 'mud')
    for q in WINDOWS:
        pane(b, *q)
    b.doors.append(Door(((DOOR[0] + DOOR[1]) / 2, 1.06, D + .02), (.65, 0, 0), (0, 1.06, 0), (0, 0, -1), .6))
    # the straw from below: bundles lying side by side down the slope, just under the inside of the real roof, and the poles that carry them
    g = np.random.default_rng(3)
    edges = [-W - .08]
    while edges[-1] < W + .08:
        edges.append(edges[-1] + g.uniform(.19, .33))
    for s in (-1, 1):
        x = np.concatenate([[a + (c - a) * f for f in (0, .22, .72)] for a, c in zip(edges, edges[1:])])
        f = np.tile([0, .92, .86], len(edges) - 1)
        own = np.repeat(g.uniform(.6, 1.25, len(edges) - 1), 3)
        zs = np.concatenate([np.linspace(-.2, s * D, 5), [s * (D + .10)]])
        P = np.empty((len(zs), len(x), 3))
        for i, z in enumerate(zs):
            xx = x + .018 * np.sin(z * 2.1 + np.floor(np.arange(len(x)) / 3) * 1.7 + s)
            y = np.array([roof(np.clip(q, -W - .06, W + .06), z) for q in xx])
            P[i] = np.stack([xx, y + .012 - .062 * f * own + .012 * SOFT(np.stack([xx, 0 * xx, 0 * xx + z], 1), .35), 0 * xx + z], 1)
        b.grid(P, np.stack([np.repeat(x[None], len(zs), 0), np.repeat(np.linspace(0, 3.6, len(zs))[:, None], len(x), 1)], -1), 'straw', b.group(), flip=s > 0)
    for k, x in enumerate(np.linspace(-W + .35, W - .35, 10)):
        for s in (-1, 1):
            j = x + (.24 if s > 0 else 0) + g.uniform(-.06, .06)
            if abs(j) > W - .05:
                continue
            z = np.linspace(-.2 + s * .06, s * (D + .02), 5)
            r = np.linspace(.050, .066, 9) * (1 + .06 * np.sin(np.linspace(0, 9, 9) + k))
            b.tube(b.bend([v3(j + g.uniform(-.03, .03), roof(j, q) - .100, q) for q in z], 1), r[::2], 7, 'bark', wob=.05)
    for k, x in enumerate(TIES):                               # nothing stands on them and nothing runs over them
        z = np.linspace(-D - .04, D + .04, 9)
        F.beam(b, np.stack([x + .02 * np.sin(z * 1.1 + k), 2.455 + .022 * np.cos(z * .55), z], 1), .215 + .012 * np.sin(z * 2 + k), .235 + .010 * np.sin(z * 3 + k), UP, 'wood', .022, np.random.default_rng(40 + k), .20, 2.)


def flag(b, poly, y, g):
    """a stone in the floor, its edge worn round by feet"""
    q = np.asarray(poly, float)
    if np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]) > 0:
        q = q[::-1]
    m = q.mean(0)
    n = len(q)
    lean = g.uniform(-.008, .008, 2)
    turn = g.uniform(0, TAU)
    R = np.array([[math.cos(turn), -math.sin(turn)], [math.sin(turn), math.cos(turn)]])
    rows = []
    for inset, drop in ((0., -.05), (.001, -.016), (.012, -.003), (.055, 0.)):
        r = q + unit(m - q) * inset
        rows.append(np.stack([r[:, 0], y + drop + (r - m) @ lean + (.004 * SOFT(np.stack([r[:, 0], 0 * r[:, 0] + y, r[:, 1]], 1), .22) if drop > -.02 else 0), r[:, 1]], 1))
    P = np.array(rows)
    P = np.concatenate([P, P[:, :1]], 1)
    off = g.random(2) * 2
    s = b.group()
    b.grid(P, (P[..., [0, 2]] - m) @ R + off, 'flag', s)
    c = v3(m[0], y - g.uniform(.0, .006), m[1])
    i = np.arange(n)
    t = np.stack([np.repeat(c[None], n, 0), P[-1][i], P[-1][i + 1]], 1)
    b.tris(t, (t[..., [0, 2]] - m) @ R + off, 'flag', s)


def floor(b):
    g = np.random.default_rng(21)
    b.quads([[(-3.52, -.045, D), (W, -.045, D), (W, -.045, -D), (-3.52, -.045, -D)]], [[(-3.5, D), (W, D), (W, -D), (-3.5, -D)]], 'dark')
    b.quads([[(-W, -.018, D), (-3.50, -.018, D), (-3.50, -.018, -D), (-W, -.018, -D)]], [[(-W, D), (-3.5, D), (-3.5, -D), (-W, -D)]], 'mud')
    z = -D - .02                                               # broad boards, their ends never side by side
    row = 0
    while z < D - .02:
        w = min(g.uniform(.21, .31), D + .02 - z)
        if D + .02 - z - w < .12:
            w = D + .02 - z
        cut = [-3.5] + sorted([g.uniform(-1.6, -.4) + (row % 2) * 1.2, g.uniform(2.2, 3.4) + (row % 2) * .9]) + [W + .02]
        for a, c in zip(cut, cut[1:]):
            y = -.016 + g.uniform(-.003, .003)
            F.beam(b, [(a + .003, y, z + w / 2), (c - .003, y, z + w / 2)], w - .007, .032, UP, ('wood', 'warm', 'wood', 'grey')[int(g.integers(4))], .006, g, .8, .8, dents=1, soft=1)
            for x in (a + .05, c - .05):
                for s in (-.28, .30):                          # two forged nails at each end
                    if -3.4 < x < W - .1:
                        o = v3(x + g.uniform(-.008, .008), y + .0166, z + w * (.5 + s))
                        r = .0075 * np.stack([np.cos(np.arange(6) * TAU / 6), 0 * np.arange(6), -np.sin(np.arange(6) * TAU / 6)], 1)
                        q = o + np.stack([r[[0] * 4], r[1:5], r[2:6]], 1)
                        b.tris(q, q[..., [0, 2]], 'iron', b.group())
        z += w
        row += 1
    from scipy.spatial import Voronoi                          # and stone where sparks may fall
    x0, x1, z0, z1, size = -W, -3.5, -D, D, .50
    nx, nz = int((x1 - x0) / size), int((z1 - z0) / size)
    pts = np.array([[x0 + (i + .5 + (j % 2) * .5 + g.uniform(-.28, .28)) * (x1 - x0) / nx, z0 + (j + .5 + g.uniform(-.28, .28)) * (z1 - z0) / nz] for i in range(-1, nx + 1) for j in range(nz)])
    pts = pts[(pts[:, 0] > x0) & (pts[:, 0] < x1)]
    many = [pts]
    for ax, lim in ((0, x0), (0, x1), (1, z0), (1, z1)):
        q = pts.copy()
        q[:, ax] = 2 * lim - q[:, ax]
        many.append(q)
    v = Voronoi(np.concatenate(many))
    for i in range(len(pts)):
        c = v.vertices[v.regions[v.point_region[i]]]
        m = c.mean(0)
        c = c[np.argsort(np.arctan2(*(c - m).T))]
        c = m + (c - m) * (1 - .013 / np.maximum(np.linalg.norm(c - m, axis=1), .1))[:, None]
        c = F.smooth(np.concatenate([[p * .80 + a * .20, p * .80 + e * .20] for a, p, e in zip(np.roll(c, 1, 0), c, np.roll(c, -1, 0))]), 2)
        flag(b, c + np.stack([SOFT(np.stack([c[:, 0], c[:, 1], 0 * c[:, 0]], 1), .16), SOFT(np.stack([c[:, 1], c[:, 0], 0 * c[:, 0] + 3], 1), .16)], 1) * .010, .001 + g.uniform(-.004, .003), g)
    b.slab([(DOOR[0], D), (DOOR[1], D), (DOOR[1], D + .42), (DOOR[0], D + .42)], -.06, .004, 'slab', bev=.012)


# ------------------------------------------------------------ fire and bed
NICHE = v3(-4.98, .66, .30)                                    # a hollow in the stove's side, towards the chair


def stove(b):
    """as big as a cart, all one piece of clay: a mouth for the fire, a hollow where things keep warm, a chimney, a ledge behind, and the bench somebody sleeps on"""
    g = np.random.default_rng(31)
    x1, z0, z1 = FIRE[0], -1.50, .30
    fz = FIRE[2]
    x0, x2, za, zb, y = BED
    cx, cz = OUTSIDE.CHIMNEY

    def f(p):
        q = p + np.stack([SOFT(p, .55), SOFT(p + 7, .55) * .6, SOFT(p + 13, .55)], 1) * .022 + np.stack([SOFT(p + 3, .20), SOFT(p + 5, .20) * .5, SOFT(p + 9, .20)], 1) * .008
        s = 1 + .035 * np.clip(q[:, 1], 0, 1.4)                # narrower above
        w = q.copy()
        w[:, 0], w[:, 2] = -W + (q[:, 0] + W) * s, -.6 + (q[:, 2] + .6) * s
        d = _box(w, ((-W - .3 + x1) / 2, .63, (z0 + z1) / 2), ((x1 + W + .3) / 2, .73, (z1 - z0) / 2), .15)
        d = _melt(d, _box(q, ((-W - .3 + x1 + .05) / 2, .03, (z0 + z1) / 2), ((x1 + .05 + W + .3) / 2, .10, (z1 - z0) / 2 + .05), .05), .06)      # its foot
        k = np.interp(q[:, 1], [1.2, 1.7, 2.3, 9.], [.70, .60, .43, .42])
        d = _melt(d, np.maximum(np.linalg.norm(np.maximum(np.abs(q[:, [0, 2]] - [cx, cz]) - k[:, None] * [1., .86] + .17, 0), axis=1) - .17, 1.1 - q[:, 1]), .30)
        d = _melt(d, _box(q, ((-W - .3 + x0) / 2, .42, (za - .3 + z0 + .1) / 2), ((x0 + W + .3) / 2 - .02, .55, (z0 + .1 - za + .3) / 2), .10), .10)      # the ledge behind
        d = _melt(d, _box(q, ((x0 - .3 + x2) / 2, y / 2 - .15, (za - .3 + zb) / 2), ((x2 - x0 + .3) / 2, y / 2 + .15, (zb - za + .3) / 2), .10), .07)
        d = _dig(d, np.maximum(_arch(p, .465, fz, .345, .055), x1 - 1.02 - p[:, 0]), .03)
        d = _dig(d, np.maximum(_arch(p, NICHE[1], NICHE[0], .21, .16, 0), NICHE[2] - .30 - p[:, 2]), .025)
        return d
    top = float(roof(cx, cz)) + .25
    clay(b, f, (-W - .06, -.06, za - .06), (x2 + .10, top, z1 + .14), .048, 'plaster:clay')
    def dirt(p, n, t):
        soot = .0 * np.exp(-(((p[:, 2] - fz + .05 * SOFT(p, .2)) / .25) ** 2)) * step(1.36, 1.10, p[:, 1]) * (np.abs(p[:, 0] - x1) < .16) * (p[:, 1] > .8)
        inn = (np.abs(p[:, 2] - fz) < .42) * (p[:, 0] < x1 - .10 - .12 * SOFT(p, .15)) * (p[:, 0] > x1 - 1.2) * (p[:, 1] < .98) * (p[:, 1] > .38)
        return None, np.maximum(soot, inn) * (t == NAMES.index('plaster'))
    b.soil(dirt, None, 'coal')
    # the mouth: hewn stones set round it, a broad one below
    m = place(v3(x1 + .012, .52, fz), math.pi / 2)
    n = 9
    a = np.linspace(-.02, math.pi + .02, n + 1)
    for i in range(n):
        t = np.linspace(a[i] + .016, a[i + 1] - .016, 4)
        out = .545 + (.055 if i == n // 2 else g.uniform(-.012, .022))
        line = np.concatenate([np.stack([np.cos(t) * .350, np.sin(t) * .350], 1), np.stack([np.cos(t[::-1]) * out, np.sin(t[::-1]) * out], 1)])
        F.cut(b, line, .155 + g.uniform(-.012, .012), m @ place((0, 0, g.uniform(-.006, .006))), 'fieldstone', .015, g=g, soft=3)
    for s in (-1, 1):
        for lo, hi in ((.035, .205), (.222, .395)):
            w = g.uniform(.085, .10)
            F.beam(b, [(x1 + .006, lo, fz + s * .452), (x1 + .006 + g.uniform(-.004, .004), hi, fz + s * .452)], 2 * w, .15, v3(1, 0, 0), 'fieldstone', .016, g, .08, 2., ends='fieldstone', soft=3)
    for k, (z, w) in enumerate(((-.235, .20), (-.005, .225), (.235, .215))):
        F.beam(b, [(x1 + .004, .04, fz + z), (x1 + .004, .395 - .01 * (k % 2), fz + z)], w, .10, v3(1, 0, 0), 'fieldstone', .015, g, .09, 2., ends='fieldstone', soft=3)
    F.beam(b, [(x1 + .035, .436, fz - .55), (x1 + .035, .436, fz + .55)], .27, .062, UP, 'slab', .013, g, .10, 1.6, ends='slab', soft=3)
    b.heap((x1 - .42, .462, fz), .33, .29, .11, 'coal', 2, 20, 7, .045)
    for k in range(16):                                        # single embers on it
        q, w = g.uniform(0, TAU), math.sqrt(g.random()) * .24
        r = g.uniform(.018, .034)
        stone(b, (x1 - .42 + math.cos(q) * w, .462 + .11 * (1 - (w / .33) ** 1.6) + r * .3, fz + math.sin(q) * w), (r, r * .8, r * .9), k + 90, 'coal', q)
    for k, (q, l, t) in enumerate(((-.12, .46, .35), (.12, .42, -.35), (.0, .44, .05))):
        o = v3(math.cos(t), .05, math.sin(t)) * l / 2
        c = v3(x1 - .44, .598 + .055 * (k == 2), fz + q)
        log(b, c - o, c + o, .048 - .004 * k, k + 3, .62 if k else 1., 'coal', 'coal')
    b.mark('embers', (x1 - .40, .56, fz), 0)
    b.lamps.append(Lamp((x1 - .10, .74, fz), 1.05, .12, 'ember', .16))
    flag(b, F.smooth([(x1 + .05, fz - .52), (x1 + .44, fz - .60), (x1 + .52, fz - .30), (x1 + .50, fz + .34), (x1 + .40, fz + .62), (x1 + .06, fz + .56)], 5), .050, g)      # a flat stone before it
    b.stop(((-W + x1) / 2, .68, (z0 + z1) / 2), ((W + x1) / 2, .68, (z1 - z0) / 2))
    b.stop(((-W + x0) / 2, .48, (za + z0) / 2), ((x0 + W) / 2, .48, (z0 - za) / 2))
    # a thick board let into the clay over the mouth, and what stands warm on it
    F.beam(b, [(x1 + .02, 1.335, z0 + .10), (x1 + .03, 1.33, z1 - .10)], .30, .055, UP, 'wood', .010, np.random.default_rng(6), .15, 1.4)
    e = v3(x1 + .06, 1.359, 0)
    K.crock(b, e + v3(-.02, 0, -.06), .075, .15, top='cloth', look='honey', seed=5), K.jug(b, e + v3(0, 0, .11), .062, .165, seed=6, look='green')
    K.crock(b, e + v3(0, 0, -1.24), .070, .115, top='lid', look='brown', seed=9)
    for i, (z, dye) in enumerate(((-.86, 'red'), (-.70, 'red'))):      # mittens put there to dry, they hang over the edge
        C.mitten(b, v3(x1 + .185, 1.352, z), 'wool:' + dye, math.pi / 2, i, .8, 'wool:cream', False, bool(i))
    K.pitcher(b, NICHE + v3(-.07, .012, -.12), .072, .16, 2.2, 'red', 3), K.cup(b, NICHE + v3(.10, .012, -.08), look='milk', seed=2)
    T.kettle(b, v3(x1 + .29, .054, fz + .40), .120, 1, -.6)
    T.poker(b, T.stuck((x1 + .16, .012, z1 + .075), (x1 + .07, .80, z1 + .068), (0, 0, 1)), .80, 2)
    # wood for the night, split, bark and all
    lay = [(0, 0), (1, 0), (2, 0), (3, 0), (.5, 1), (1.5, 1), (2.5, 1), (1, 2), (1.95, 2)]
    for i, (j, k) in enumerate(lay):
        z, h = .53 + j * .135, .062 + .108 * k
        log(b, (-W + .07 + g.uniform(-.02, .02), h, z), (-W + .66 + g.uniform(-.06, .05), h + g.uniform(-.008, .008), z + g.uniform(-.015, .015)), g.uniform(.062, .074) * (1.12 if i % 3 else .92), i + 20, (.62, .45, 1.)[i % 3])
    b.stop((-W + .35, .16, .74), (.34, .17, .28))
    # the ledge behind: what is too warm for tonight
    F.folded(b, place((-4.62, .972, -2.18), .25), .58, .42, ('wool:mauve', 'wool:blue', 'wool:ochre'), .038, 4)
    K.basket(b, (-5.32, .965, -2.10), .23, .20, seed_(3))
    heap_of(b, (-5.32, 1.00, -2.10), .20, .20, 5, .074, 12, fine=0)
    b.stop(((x0 + x2) / 2, y / 2, (za + zb) / 2), ((x2 - x0) / 2, y / 2, (zb - za) / 2))
    b.stop(((x0 + x2) / 2, .90, (za + zb) / 2 - .06), ((x2 - x0) / 2 - .08, .22, (zb - za) / 2 - .10))
    c = v3(x2 + .40, .004, zb - .14)                             # the cat's bed is empty: whoever lived there moved to the bread oven
    t = np.linspace(-.35 * math.pi, 1.30 * math.pi, 9)
    LI._lathe(b, np.stack([.205 + np.cos(t) * .066, .062 + np.sin(t) * .062], 1), 36, c, 'wool:mauve', .012, shape=lambda A, h: 1 + .012 * np.cos(A * 9))
    b.lathe([(.165, .030), (.12, .040), (.05, .034), (.001, .032)], 18, c, 'wool:sky', .03)


def seed_(k):
    return 1.10 + .02 * k


def lying():
    """who sleeps there, as the quilts feel it: shoulders, a belly, one leg straight, one knee drawn up"""
    x0, x2, za, zb, y = BED
    t, zm = LIES, (za + zb) / 2
    return falling.soft([falling.egg((x0 + .78, t + .10, zm), (.36, .17, .30)), falling.egg((x0 + 1.12, t + .11, zm - .02), (.32, .19, .25)),
                         falling.rod((x0 + 1.35, t + .11, zm - .13), (x2 - .10, t + .07, zm - .14), .080), falling.rod((x0 + 1.33, t + .13, zm + .10), (x0 + 1.60, t + .25, zm + .11), .090),
                         falling.rod((x0 + 1.60, t + .25, zm + .11), (x2 - .12, t + .06, zm + .11), .072)], .08)


def quilts():
    """the mountain of quilts over whoever sleeps, really fallen on them. Its zero is as low as the hems hang: the game stretches it upwards, once with every breath"""
    b = Bag(41)
    x0, x2, za, zb, y = BED
    zm = (za + zb) / 2
    zero = v3(x0 + .32, .46, zm)
    under = [falling.box(((x0 + x2) / 2, .3, (za + zb) / 2 - .2), ((x2 - x0) / 2 + .02, y - .3, (zb - za) / 2 + .215), .06), falling.box(((x0 + x2) / 2, LIES - .07, zm + .0), ((x2 - x0) / 2 - .04, .07, (zb - za) / 2 - .05), .05),
             lying(), falling.side((0, 0, za + .035), (0, 0, 1)), falling.floor(.02)]
    many = ((1.76, 1.52, .52, (('wool:blue', 1.), ('wool:cream', .30), ('wool:blue', 1.), ('wool:cream', .30), ('wool:blue', 1.)), .11, .006, 'wool:cream', .030),
            (1.20, 1.46, .70, (('wool:rose', 1.), ('wool:brown', .5), ('wool:rose', 1.2), ('wool:brown', .5), ('wool:rose', 1.)), .10, .010, 'wool:cream', -.050),
            (.94, 1.40, 1.00, (('wool:sage', 1.), ('wool:ochre', .4), ('wool:sage', 1.3), ('wool:ochre', .4), ('wool:sage', 1.)), .09, .013, 'wool:snow', .075))
    off = .020
    for k, (wide, deep, x, strips, seam, fat, thread, turn) in enumerate(many):
        mid = v3(x0 + x + wide / 2, LIES + .42 + .06 * k, za + .06 + deep / 2)
        flat = falling.flat(wide, deep, .05, mid, turn)
        X = falling.fall(mid + (flat - mid) * [.97, 1, .985], under, 300, .15, .6, off=off, seed=k + 4, like=flat)
        s = Bag(410 + k)
        falling.sheet(s, X, .007, [q[0] for q in strips], [q[1] for q in strips], strips[1][0], .085, (seam, fat), thread, strips[0][0], k, stitch=.040)
        b.take(s, place(-zero))
        off += .026 + fat * 1.6
    return b, zero


def foot(dye, side):
    """one knitted sock with a foot in it, toes up. Its zero is the ankle, toes point up and a little out"""
    b = Bag(43 + side)
    tip, tile = 'wool:' + ('cream' if side > 0 else 'pumpkin'), 'wool:' + dye
    leg = b.bend([(-.46, .01, 0), (-.20, .012, 0), (-.04, .006, 0), (.020, .000, 0)], 5)
    t = np.linspace(0, 1, len(leg))
    loft(b, leg, np.interp(t, [0, .6, .9, 1], [.058, .052, .048, .040]), np.interp(t, [0, .6, .9, 1], [.060, .052, .047, .036]), UP, tile, 24, 12, .05)
    P = b.bend([(.020, -.066, 0), (.024, -.052, 0), (.026, -.010, 0), (.036, .050, side * .004), (.042, .115, side * .012), (.040, .170, side * .020), (.036, .205, side * .024), (.034, .222, side * .026)], 4)
    t = np.linspace(0, 1, len(P))
    loft(b, P, np.interp(t, [0, .04, .14, .30, .46, .66, .84, .94, 1], [.004, .030, .050, .054, .044, .034, .028, .019, .003]), np.interp(t, [0, .04, .14, .30, .46, .66, .84, .94, 1], [.004, .026, .041, .042, .043, .052, .050, .034, .004]), (1, 0, 0), tile, 22, 11, .018,
         ((.78, 1., tip), (0, .20, tip)))
    if side < 0:                                               # a hole, and a darn that is worse than the hole
        for k in range(4):
            y = .095 + .012 * k
            b.tube([(.079, y, -.026), (.084, y + .002, -.012), (.0795, y, .004)], .0040, 6, 'wool:blue')
    return b


def nightcap():
    """the tail of a nightcap that hangs over the edge of the bed, striped, with a ball at its end. Its zero is where it leaves the pillow"""
    b = Bag(47)
    P = b.bend([(-.02, .010, -.36), (-.015, .045, -.24), (-.02, .030, -.10), (-.02, -.035, .06), (-.015, -.105, .175), (-.01, -.23, .255), (-.02, -.42, .258), (-.012, -.58, .262)], 5)
    t = np.linspace(0, 1, len(P))
    r = np.interp(t, [0, .15, .4, .7, 1], [.108, .100, .078, .050, .020]) * (1 + .035 * np.sin(t * 26))
    bands = [(k / 11, (k + 1) / 11, 'wool:cream') for k in range(1, 11, 2)]
    loft(b, P, r * .86, r * 1.05, UP, 'wool:red', 20, 10, .025, bands)
    clew(b, P[-1] - UP * .060, .066, 'wool:cream', 3, 4)
    return b


def lamp():
    """its zero is the flame, it swings from a knot in its cord further up"""
    s = Bag(53)
    f = LI.hang(s, (0, 1.2, 0), 'horn', 1.25, 4, .74, .92, 'copper', 'cord')
    b = Bag(54)
    b.take(s, place((-f[0], 0, -f[2])))
    b.burn = [(q[0] - [f[0], 0, f[2]], *q[1:]) for q in s.burn]
    b.flame = v3(0, f[1], 0)
    return b


def hung(dyes, seed):
    """skeins over a stick that hangs on two strings. Its zero is the knot above"""
    b = Bag(seed)
    n = len(dyes)
    w = .125 * n
    b.tube(b.bend([(-w / 2 - .09, -.352, 0), (0, -.362, .004), (w / 2 + .09, -.356, 0)], 4), .0125, 10, 'bark', wob=.05)
    for s in (-1, 1):
        b.rope((s * (w / 2 + .045), -.352, 0), (s * .006, .0, 0), 0, .0042, 1, n=6)
        t = np.linspace(0, TAU, 11)[:-1]
        for k in range(2):
            b.ring(np.stack([0 * t + s * (w / 2 + .045) + .008 * k, -.354 + np.cos(t) * .0155, np.sin(t) * .0155], 1), .0040, 5, 'rope')
    b.lathe([(.001, -.012), (.010, -.006), (.011, .004), (.001, .012)], 9, (0, 0, 0), 'rope')
    for k, d in enumerate(dyes):
        skein(b, ((k + .5 - n / 2) * .125, -.348 + .013, 0), .42 + .05 * ((k * 7) % 3), d, seed + k)
    return b


HANG_A, HANG_B = v3(TIES[2] + .62, 2.62, -1.05), v3(4.62, 2.66, 1.05)
LAMP = v3(.75, 1.92, -1.15)


def pieces():
    """[what it is, its place, how it is turned]: everything that moves. The numbers are those in sleeper.gd"""
    x0, x2, za, zb, y = BED
    zm = (za + zb) / 2
    P = lambda q, turn=0.: place(v3(*q), turn)
    mountain, zero = quilts()
    return [('quilts', mountain, P(zero)), ('foot_l', foot('red', 1), P((x2 - .10, LIES + .062, zm + .11), -.10)), ('foot_r', foot('red', -1), P((x2 - .06, LIES + .062, zm - .14), .10)),
            ('cap', nightcap(), P((x0 + .31, LIES + .235, zb - .20))), ('lamp', lamp(), P(LAMP)), ('wool_a', hung(('ochre', 'red', 'mauve', 'blue'), 61), P(HANG_A, 1.35)),
            ('wool_b', hung(('leaf', 'sky', 'cream', 'pumpkin', 'rose'), 71), P(HANG_B, .1)), ('socks', socks(), P(((TIES[0] + TIES[1]) / 2, 2.50, -1.95)))]


def bed(b):
    """what lies still there: straw mattress, pillow, the back of a head, and on the wall the things of the night"""
    x0, x2, za, zb, y = BED
    zm = (za + zb) / 2
    F.mattress(b, (((x0 + x2) / 2 - .0), y - .006, zm), x2 - x0 - .06, zb - za - .06, .13, 'linen:cream', 'wool:blue', 4)
    F.pillow(b, place((x0 + .30, LIES, zm + .01), math.pi / 2, 0., 0.), .86, .46, .17, 'linen:cream', 5, 1., 'wool:blue')
    F.pillow(b, place((x0 + .155, LIES + .02, zm - .04), math.pi / 2 + .05, -.95), .72, .42, .15, 'wool:rose', 6, .3)      # a second one leans at the board
    LI._lathe(b, K.curve([(.001, -.105), (.060, -.095), (.105, -.045), (.118, .02), (.100, .085), (.055, .122), (.001, .132)], 3), 22, (x0 + .33, LIES + .185, zm - .04), 'wool:red', .004)      # the back of a head in its cap: no face, it is turned to the wall
    line = np.concatenate([[(-.57, 0), (.57, 0)], F.smooth([(.57, .52), (.50, .60), (.30, .645), (.12, .72), (-.12, .72), (-.30, .645), (-.50, .60), (-.57, .52)], 4, False)])
    F.cut(b, line, .040, place((x0 - .005, y - .02, zm + .02), math.pi / 2), 'warm', .009, g=np.random.default_rng(3), grain=0)
    g = np.random.default_rng(14)
    h = LIES - .10                                              # boards on the wall: clay is cold at one's back
    for k, w in enumerate((.20, .235, .185, .215)):
        F.beam(b, [(x0 + .03, h + w / 2, za + .012), (x2 + .10, h + w / 2 + g.uniform(-.003, .003), za + .012)], w - .004, .024, v3(0, 0, 1), ('wood', 'warm', 'wood', 'wood')[k], .006, g, .25)
        h += w
    F.beam(b, [(x0 + .01, h + .010, za + .022), (x2 + .12, h + .010, za + .022)], .060, .026, UP, 'warm', .008, g, .3)
    s = F.wall_shelf(b, (x0 + 1.02, 1.83, za + .012), 0, 1.0, .20, 9)
    q = v3(x0 + 1.02, 1.832, za + .10)
    WX.lit(b, q + v3(-.33, 0, .01), 'pan', 2, .8, burns=False)
    K.cup(b, q + v3(-.13, 0, .02), .036, .072, 'milk', 5, 2.4)
    M.book(b, q + v3(.06, 0, .0), (.13, .17, .030), 'wool:blue', 2, .25)
    clew(b, np.asarray(q + v3(.24, 0, .015)) + UP * .042, .042, 'wool:sage', 5, 4, 1.)
    K.flask(b, q + v3(.38, 0, -.01), .042, .13, 'honey', 4)
    M.shoes(b, (x2 + .42, .002, -1.02), 'slipper', 'wool:blue', 4, 2.0, 1., .4)


def scarf(b):
    """it began at the chair, went over the first beam, over the second and the third, and down into a basket. It is not finished"""
    end = v3(3.52, 0, 1.78)
    t = np.linspace(math.radians(215), math.radians(215 + 640), 15)
    r = np.linspace(.205, .095, 15)
    coil = [tuple(end + v3(math.cos(a) * q, .345 + .034 * k / 5, -math.sin(a) * q)) for k, (a, q) in enumerate(zip(t, r))]
    way = [(-4.40, .56, 1.52), (-4.30, .585, 1.72), (-4.12, .70, 1.88), (-3.90, 1.35, 1.92), (-3.64, 2.20, 1.93), (-3.47, 2.52, 1.93), (-3.30, 2.612, 1.93), (-3.13, 2.52, 1.92), (-2.95, 2.36, 1.92), (-1.9, 2.22, 1.86), (-.80, 2.38, 1.80), (-.62, 2.53, 1.79),
           (-.45, 2.614, 1.79), (-.28, 2.53, 1.78), (-.08, 2.38, 1.77), (1.1, 2.23, 1.62), (2.37, 2.40, 1.52), (2.55, 2.54, 1.51), (2.72, 2.614, 1.50), (2.89, 2.52, 1.50), (3.02, 2.20, 1.50), (3.12, 1.50, 1.52), (3.19, .80, 1.60), (3.25, .47, 1.68)] + coil
    q = b.bend(way, 6)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    many = int(d[-1] / .075)
    s = np.linspace(0, d[-1], many + 1)
    q = np.stack([np.interp(s, d, q[:, k]) for k in range(3)], 1)
    q[1:-1] = (q[:-2] + 2 * q[1:-1] + q[2:]) / 4
    t = unit(np.gradient(q, axis=0))
    side = np.array([unit(np.cross(a, UP) if abs(a[1]) < .93 else v3(0, 0, 1)) for a in t])
    for i in range(1, len(side)):
        if side[i] @ side[i - 1] < 0:
            side[i] = -side[i]
    for _ in range(10):
        side[1:-1] = unit(side[:-2] + side[1:-1] + side[2:])
    g = np.random.default_rng(8)
    half, thick = .135, .007
    up = unit(np.cross(side, t))
    n = 7                                                       # three ribs across
    x = np.linspace(-1, 1, n)
    rib = np.where(np.arange(n) % 2, .0065, 0.)
    curl = .020 * np.sin(s * 2.3)[:, None] * x ** 3 - .018 * x ** 2
    wide = half * (1 + .05 * np.sin(s * 5.1) + .03 * np.sin(s * 11.7))
    inn = np.clip((s - (d[-1] - 2.0)) / .5, 0, 1)               # in the basket it lies narrower
    wide = wide * (1 - .30 * inn)
    P = q[:, None] + side[:, None] * (wide[:, None] * x)[..., None] + up[:, None] * curl[..., None]
    G, B = b.group(), b.group()
    i, last, one_ = 0, None, 0
    while i < many:
        k = int(g.integers(3, 7))
        dye = WOOL[(one_ * 4 + int(g.integers(2))) % len(WOOL)]
        one_ += 1
        if dye == last:
            continue
        j = many if many - i - k < 3 else i + k
        U = np.stack([np.repeat((x * half)[None], j - i + 1, 0), np.repeat(s[i:j + 1][:, None], n, 1)], -1)
        o = up[i:j + 1][:, None]
        T, L = P[i:j + 1] + o * (thick + rib)[None, :, None], P[i:j + 1] - o * (thick + (.0065 - rib))[None, :, None]
        b.grid(T, U, 'wool:' + dye, G), b.grid(L, U, 'wool:' + dye, B, flip=True)
        for e in (0, -1):
            E = np.stack([T[:, e], L[:, e]], 1)
            b.grid(E, np.stack([np.zeros((j - i + 1, 2)) + [0, .02], np.repeat(s[i:j + 1][:, None], 2, 1)], -1), 'wool:' + dye, 0, flip=e == 0)
        for w, on in ((i, i == 0), (j, j == many)):
            if on:
                E = np.stack([T[w - i], L[w - i]])
                b.grid(E, np.stack([np.repeat((x * half)[None], 2, 0), np.zeros((2, n)) + [[0], [.02]]], -1), 'wool:' + dye, 0, flip=w == 0)
        i, last = j, dye


def chair(b):
    """low, broad, by the fire. The knitting lies on it as if somebody had only gone to look at the bread"""
    at, turn = v3(-4.55, 0, 1.75), math.radians(128)
    F.chair(b, at, turn, 5, .43, .56, .50, 1.02, 'ladder', True, 'warm')
    m = place(at, turn)
    F.pillow(b, m @ place((0, .438, -.01), .06), .46, .44, .10, 'wool:ochre', 11, .55, 'wool:cream')
    M.knitting(b, (m @ [-.03, .523, .03, 1])[:3], 'wool:red', 3, turn + .5)
    c = v3(-3.92, 0, 2.36)
    K.basket(b, c, .25, .25, 1.12)
    heap_of(b, c + UP * .05, .215, .215, 11, .073, 4, fine=3)
    b.drum(c + UP * .15, .26, .16)
    clew(b, np.asarray((-3.42, 0, 1.15)) + UP * .064, .064, 'wool:red', 8, 4)      # one rolled away, its thread shows where from
    b.tube(b.bend([(-3.43, .006, 1.21), (-3.62, .005, 1.42), (-3.50, .005, 1.75), (-3.66, .006, 2.00), (-3.68, .10, 2.21), (-3.70, .262, 2.25), (-3.80, .29, 2.31)], 6), .0036, 5, 'wool:red')
    rug(b, (-2.62, 0, -.42), 1.02, .84, ('blue', 'sky', 'brown', 'pumpkin', 'red', 'sage', 'ochre', 'cream', 'mauve'), 2, 1.2)      # before the fire


def rug(b, at, rx, rz, dyes, seed=0, turn=0., wide=.052):
    """old wool, plaited and laid round and round, sewn together: every round is its own thick plait, some change colour on their way"""
    g = np.random.default_rng(seed)
    q = Bag(seed + 5)
    many = int(rz / wide - .5)
    wide = rz / (many + .5)
    dye = 0
    for k in range(many):
        r = rz - (k + .5) * wide
        s = rx - rz                                             # two half circles and what lies between them
        n = max(18, int(36 * (r + s * .6) / rx))
        t = np.linspace(0, TAU, 721)
        line = np.stack([np.cos(t) * r + np.where(np.cos(t) > 0, s, -s), -np.sin(t) * r], 1)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        x = np.linspace(0, L[-1], n + 1)
        c = np.stack([np.interp(x, L, line[:, i]) for i in range(2)], 1)
        o = np.stack([np.interp(x, L, np.cos(t)), np.interp(x, L, -np.sin(t))], 1)
        o /= np.linalg.norm(o, axis=1, keepdims=True)
        lift = .004 * np.interp(x, np.linspace(0, L[-1], 13), np.append(g.normal(size=12), 0)) * np.sin(np.pi * x / L[-1])
        rows = []
        for a, h in ((.51, .002), (.27, .0225), (-.27, .0235), (-.51, .004)):
            rows.append(np.stack([c[:, 0] + o[:, 0] * a * wide, h + lift * (h > .01), c[:, 1] + o[:, 1] * a * wide], 1))
        P = np.array(rows)
        U = np.stack([np.repeat((x / L[-1] * round(L[-1] * 5))[None], len(rows), 0), np.repeat(np.array([0, .20, .54, .74])[:, None], n + 1, 1)], -1)
        e = b.group()
        cut_ = int(n * g.uniform(.3, .7)) if k % 3 == 1 else n
        for lo, hi, d in ((0, cut_, dye), (cut_, n, dye + 1)):
            if hi > lo:
                q.grid(P[:, lo:hi + 1], U[:, lo:hi + 1], 'plait:' + dyes[d % len(dyes)], e)
        dye += 1 if k % 3 != 1 else 2
    s, m = rx - rz, 9                                           # the plait it began with, straight
    x = np.linspace(-s - wide * .1, s + wide * .1, m)
    P = np.array([np.stack([x, np.full(m, h), np.full(m, a * wide)], 1) for a, h in ((.52, .003), (.40, .017), (.15, .0255), (-.15, .0255), (-.40, .017), (-.52, .003))])
    q.grid(P, np.stack([np.repeat((x * 5)[None], 6, 0), np.repeat(np.array([0, .16, .30, .46, .62, .74])[:, None], m, 1)], -1), 'plait:' + dyes[dye % len(dyes)], q.group())
    b.take(q, place(at, turn))


def pouf(b, at, r, dye, two, seed, high=.213, stop=True):
    """a knitted cushion: fat ribs that are drawn together in its middle under a button"""
    k = 13 if r > .2 else 11
    n, h_ = k * 4, high / .213
    prof = K.curve([(r * .55, .0), (r * .90, .012 * h_), (r * 1.02, .085 * h_), (r * .99, .145 * h_), (r * .80, .195 * h_), (r * .45, .213 * h_), (r * .12, .196 * h_), (.004, .186 * h_)], 1)
    LI._lathe(b, prof[np.r_[0:len(prof):1]], n, at, 'wool:' + dye, .004, .1 * seed, shape=lambda A, h: 1 + .085 * np.abs(np.cos((A - .1 * seed) * k / 2)) * np.clip(h / .05 / h_, .3, 1) - .05)
    b.lathe([(.020, -.003), (.018, .008), (.001, .012)], 12, np.asarray(at) + UP * .192 * h_, 'wool:' + two)
    if stop:
        b.drum(np.asarray(at) + UP * .105, r, .105)


def winding(b):
    """a low round table in the wool's half where it is wound into balls, two cushions on the floor beside it, and a blanket on the wall that was meant for the bed"""
    c = v3(3.72, 0, -.25)
    rug(b, c, 1.02, .88, ('mauve', 'ochre', 'leaf', 'cream', 'rose', 'blue', 'cream', 'mauve'), 5, .4)
    h = .42
    F.table(b, c, .35, .90, high=h, seed=3, kind='round')
    t = c + UP * h
    K.basket(b, t + v3(-.14, 0, -.12), .17, .12, 1.12)
    heap_of(b, t + v3(-.14, .03, -.12), .150, .150, 7, .056, 9, fine=2)
    clew(b, np.asarray(t + v3(.17, 0, .20)) + UP * .050, .050, 'wool:pumpkin', 3, 4, 2.6), clew(b, np.asarray(t + v3(.28, 0, .06)) + UP * .042, .042, 'wool:blue', 4, 4)
    M.scissors(b, t + v3(.03, .001, .22), .16, 2, 2.2)
    K.cup(b, t + v3(.19, 0, -.22), .038, .078, 'green', 8, 1.)
    pouf(b, (2.94, .012, .40), .28, 'sage', 'cream', 1), pouf(b, (4.40, .012, .52), .25, 'rose', 'mauve', 2)
    # over a pole on the back wall: stripes across, so nothing in it can read as anything else
    x0, x1, z, y = 2.16, 3.22, -D, 2.10
    for x in (x0 - .06, x1 + .06):
        C.wooden_peg(b, (x, y - .024, z), .135, 'warm', r=.014)
    p = v3((x0 + x1) / 2, y + .006, z + .082)
    b.tube([p + v3(-(x1 - x0) / 2 - .15, 0, 0), p + v3((x1 - x0) / 2 + .15, .004, 0)], .0165, 12, 'wood', wob=.03)
    C.sheet(b, p, x1 - x0 - .04, 1.12, 'wool:brown', 0., 7, .30, False, ((.05, .12, 'wool:ochre'), (.16, .19, 'wool:cream'), (.30, .52, 'wool:blue'), (.56, .59, 'wool:cream'), (.80, .92, 'wool:ochre'), (.96, .99, 'wool:cream')), .042, .93, .0065, .0165, askew=.06)


def socks():
    """on a string between two beams, over the warm end of the room: seven of them, no two belong together. Its zero is the middle of the string"""
    b = Bag(83)
    L = TIES[1] - TIES[0]
    way = lambda x: v3(x, -.13 * (1 - (2 * x / L) ** 2), 0)
    b.tube([way(x) for x in np.linspace(-L / 2, L / 2, 21)], .0042, 6, 'rope')
    for k, (dye, two, f) in enumerate((('red', 'cream', 1.), ('blue', 'sky', .82), ('ochre', 'brown', 1.12), ('rose', 'cream', .58), ('sage', 'ochre', .95), ('mauve', 'pumpkin', .86), ('sky', 'red', 1.05))):
        C.sock(b, way(-L / 2 + L * (k + 1.05) / 8.1), 'wool:' + dye, math.pi * (k % 3 == 0) + .22 * math.sin(k * 2.), k, f, 'wool:' + two)
    return b


def teapot(b, at, turn=0., s=1.):
    q = Bag(88)
    K.turned(q, np.concatenate([[(.001, 0)], K.curve([(.050, 0), (.086, .022), (.098, .062), (.084, .104), (.050, .126), (.044, .134)], 3)]), (0, 0, 0), 'pour', 26)
    K.turned(q, K.curve([(.047, .131), (.047, .138), (.026, .148), (.009, .152), (.008, .158), (.015, .168), (.011, .177), (.001, .179)], 2), (0, 0, 0), 'pour', 20)
    p = q.bend([(.082, .045, 0), (.118, .060, 0), (.138, .096, 0), (.166, .124, 0)], 4)
    q.tube(p, np.interp(np.linspace(0, 1, len(p)), [0, .4, .85, 1], [.023, .016, .0105, .0125]), 12, 'pour')
    q.tube(q.bend([(-.074, .108, 0), (-.118, .118, 0), (-.142, .082, 0), (-.122, .040, 0), (-.088, .030, 0)], 4), .0085, 10, 'pour', flat=1.3)
    b.take(q, place(at, turn, size=s))


def table(b):
    """under the back window: supper that nobody was awake for"""
    x, z, h = .75, -2.05, .74
    F.table(b, (x, 0, z), 0., 1.72, .74, h, 1, 'legs')
    a, c = v3(.20, 0, -1.42), v3(1.42, 0, -1.40)
    F.stool(b, a, .4, .43, .36, 1, kind='round', tile='warm'), F.stool(b, c, 1.3, .44, .36, 4, kind='round')
    pouf(b, a + UP * .430, .172, 'rose', 'cream', 3, .075, False)
    pouf(b, (1.88, .004, -1.46), .172, 'leaf', 'cream', 4, .075, False)      # the other one has slid off
    t = v3(x, h, z)
    teapot(b, t + v3(-.12, 0, -.04), -.35)
    s = Bag(9)                                                  # a tea cosy that was knitted for a much bigger pot
    LI._lathe(s, K.curve([(.128, .003), (.137, .020), (.133, .090), (.104, .150), (.060, .190), (.020, .204), (.001, .206)], 3), 48, (0, 0, 0), 'wool:sky', .003, shape=lambda A, y: 1 + .035 * np.cos(A * 16) * step(.21, .12, y))
    LI._lathe(s, [(.1330, .012), (.1440, .018), (.1445, .042), (.1330, .050)], 32, (0, 0, 0), 'wool:cream', .003)
    b.take(s, place(t + v3(-.53, 0, -.10)))
    clew(b, np.asarray(t + v3(-.53, .196, -.10)) + UP * .030, .030, 'wool:pumpkin', 6, 4)
    K.cup(b, t + v3(.28, 0, .14), .037, .074, 'red', 3, .8, full='glaze:brown'), K.cup(b, t + v3(-.30, 0, .19), .036, .076, 'green', 4, 2.4, full='glaze:brown')
    K.bowl(b, t + v3(.56, 0, .10), .098, .058, 'turmeric', .004, 'honey', 5)
    p = b.bend([(.02, .046, -.04), (.05, .062, .01), (.095, .080, .09), (.118, .092, .13)], 4) + t + v3(.55, 0, .10)
    loft(b, p, np.interp(np.linspace(0, 1, len(p)), [0, .22, .34, 1], [.006, .006, .0045, .005]), np.interp(np.linspace(0, 1, len(p)), [0, .10, .24, .34, .9, 1], [.008, .020, .016, .0055, .0075, .004]), UP, 'warm', 12)
    bread(b, t + v3(.17, 0, -.14), .5)
    WX.lit(b, t + v3(.44, 0, -.20), 'turned', 5, 2., burns=False)
    C.over_edge(b, (x - .40, h, z + .372), .34, .52, 'linen:cream', 0., 4, .42, .3, ((.04, .06, 'wool:red'), (.075, .085, 'wool:red')))


def bread(b, at, turn):
    """a loaf on a board, floury, the first slice cut off: one sees its crumb"""
    s = Bag(6)
    F.cut(s, F.smooth([(-.20, -.10), (.0, -.115), (.19, -.10), (.215, 0), (.19, .10), (.0, .115), (-.20, .10), (-.215, 0)], 5), .020, place((0, .010, 0), 0, math.pi / 2), 'warm', .005, g=np.random.default_rng(2), grain=0)
    q = Bag(16)
    n, m = 24, 15
    x = np.linspace(-.150, .070, m)
    k = np.clip(1 - (np.abs(x + .012) / .140) ** 2.6, .004, 1) ** .5
    t = np.linspace(0, TAU, n + 1)
    c, h = np.cos(t), np.sin(t)
    P = np.empty((m, n + 1, 3))
    for i in range(m):
        up = 1.
        P[i] = np.stack([np.full(n + 1, x[i]), .0205 + .036 * k[i] ** .5 + np.where(h > 0, .058 * h * up, .036 * h) * k[i] ** (np.where(h > 0, 1., .5)), c * .072 * k[i]], 1)
    P = P + (SOFT(P, .05) * .003)[..., None]
    P[:, -1] = P[:, 0]
    q.grid(P, np.stack([t[None] * .072 + 0 * x[:, None], x[:, None] + 0 * t[None]], -1), 'leather:clay', q.group())
    e = P[-1][:-1]
    i = np.arange(n)
    f = np.stack([np.repeat(e.mean(0)[None], n, 0), e[i], e[(i + 1) % n]], 1)
    q.tris(f, f[..., [2, 1]], 'flour:cream')
    o = np.stack([(e[:, 1] - .058) * 1.0 + .140, 0 * e[:, 0], e[:, 2] * .95], 1)      # the slice that lies before it
    rows = np.array([o + UP * y for y in (.0205, .0330)])
    rows = np.concatenate([rows, rows[:, :1]], 1)
    q.grid(rows, np.stack([np.repeat((t * .072)[None], 2, 0), np.zeros((2, n + 1)) + [[0], [.012]]], -1), 'leather:clay', q.group())
    f = np.stack([np.repeat(rows[1][:-1].mean(0)[None], n, 0), rows[1][i], rows[1][i + 1]], 1)
    q.tris(f, f[..., [0, 2]], 'flour:cream')
    for i in range(len(q.p)):                                   # each of these is seen from outside
        p_ = q.p[i]
        nn, mm = np.cross(p_[:, 1] - p_[:, 0], p_[:, 2] - p_[:, 0]), p_.mean(1)
        out = np.sum(nn * (mm - (mm.mean(0) if i in (0, 2) else mm.mean(0) - ([.05, 0, 0] if i == 1 else [0, .05, 0])))) 
        if out < 0:
            q.p[i], q.u[i], q.b[i] = p_[:, ::-1], q.u[i][:, ::-1], q.b[i][:, ::-1]
    b.take(s, place(at, turn)), b.take(q, place(at, turn))


def workshop(b):
    """the right end belongs to the wool: it is dyed at the back, wound, and put away along the gable"""
    s = F.shelf(b, (W - .015, 0, 1.40), -math.pi / 2, 2.24, 2.02, .37, (.12, .60, 1.05, 1.47), 3)
    on = lambda k, x, z=.17: s['at']((x, s['shelves'][k][2] + .003, z))
    away = -math.pi / 2
    at = lambda k, x, z=.17, turn=0.: place(on(k, x, z), away + turn)
    K.basket(b, on(0, -.80), .165, .22, 1.10), heap_of(b, on(0, -.80) + UP * .10, .145, .145, 5, .066, 31, fine=1)      # below: what is heavy
    F.folded(b, at(0, -.32, .175), .42, .29, ('wool:brown', 'wool:sage', 'wool:cream'), .036, 7)
    K.crock(b, on(0, .10), .115, .26, top='lid', look='brown', seed=11), K.crock(b, on(0, .36), .10, .20, top='cloth', look='pale', seed=12)
    F.folded(b, at(0, .78, .175), .44, .30, ('wool:blue', 'wool:night', 'wool:sky', 'wool:blue'), .030, 9)
    F.folded(b, at(1, -.80, .17, .04), .36, .28, ('wool:red', 'wool:cream', 'wool:red', 'wool:rose'), .024, 13)      # knitted things, folded
    F.folded(b, at(1, -.38, .17, -.05), .36, .28, ('wool:ochre', 'wool:pumpkin'), .027, 14)
    for k, (x, y, dye) in enumerate(((-.05, 0, 'leaf'), (.045, 0, 'sage'), (.14, 0, 'lime'), (.235, 0, 'leaf'), (-.002, .072, 'sage'), (.093, .072, 'leaf'))):      # skeins, wrung and put side by side
        p = on(1, x)
        twist(b, p + v3(.145, .036 + y, 0), p + v3(-.145, .036 + y, .006 * (k % 3 - 1)), .036, dye, k)
    F.folded(b, at(1, .74, .17, .03), .40, .29, ('wool:mauve', 'wool:cream', 'wool:mauve'), .026, 15)
    M.sewing_box(b, on(2, -.72, .18), (.32, .10, .19), 3, away, 'warm', tuple('wool:' + q for q in ('red', 'blue', 'cream', 'sage', 'ochre')), False)
    K.crock(b, on(2, -.36), .070, .15, look='green', seed=15)      # needles in a pot, all leaning one way
    p = on(2, -.36)
    for k in range(5):
        o = v3(.012 * (k - 2), 0, .014 * ((k * 3) % 5 - 2))
        b.tube([p + o + UP * .03, p + o * 1.9 + v3(.02, .30 + .02 * (k % 3), .03)], .0036, 7, ('warm', 'grey', 'warm')[k % 3])
        clew(b, p + o * 1.9 + v3(.02, .304 + .02 * (k % 3), .03), .0085, 'wool:' + ('red', 'cream', 'blue')[k % 3], k, 0)
    for k, (x, r, dye) in enumerate(((-.12, .075, 'night'), (.045, .082, 'blue'), (.215, .070, 'sky'))):
        clew(b, np.asarray(on(2, x, .17)) + UP * r, r, 'wool:' + dye, k + 40, 4)
    twist(b, on(2, .44) + v3(.14, .038, 0), on(2, .44) + v3(-.14, .038, 0), .038, 'pumpkin', 8), twist(b, on(2, .545) + v3(.14, .038, 0), on(2, .545) + v3(-.14, .038, .01), .038, 'red', 9)
    twist(b, on(2, .492) + v3(.14, .108, .01), on(2, .492) + v3(-.14, .108, 0), .038, 'ochre', 10)
    K.crock(b, on(2, .84), .095, .19, top='clay', look='milk', seed=16)
    for k, (x, r, h, dye) in enumerate(((-.86, .058, .125, 'blue'), (-.70, .052, .105, 'red'), (-.555, .056, .12, 'ochre'))):      # above: colours in their pots, and what is light
        K.crock(b, on(3, x, .15), r, h, full='flour:' + dye, look=('pale', 'milk', 'brown')[k], seed=20 + k)
    K.basket(b, on(3, -.12, .165), .155, .17, 1.12, handle=.13), heap_of(b, on(3, -.12, .165) + UP * .07, .135, .135, 6, .060, 33, fine=1)
    F.folded(b, at(3, .36, .16, .06), .34, .26, ('wool:rose', 'wool:cream'), .026, 17)
    M.plant(b, on(3, .80, .16), .062, 'sage', 2)
    # the basket the scarf ends in: long ago it was big enough
    c = v3(3.52, 0, 1.78)
    K.basket(b, c, .34, .33, 1.16)
    LI._lathe(b, K.curve([(.30, .18), (.27, .28), (.15, .325), (.001, .335)], 3), 24, c, 'wool:sage', .02)
    b.drum(c + UP * .22, .35, .24)
    # dye: a copper on a ring of stones, three jars of colour, all of it on the floor too
    c = v3(4.75, 0, -2.02)
    g = np.random.default_rng(12)
    for k in range(9):
        a = TAU * k / 9 + .2
        r = g.uniform(.85, 1.1)
        stone(b, c + v3(math.cos(a) * .335, .095, -math.sin(a) * .335), (.105 * r, .108, .090), k + 60, turn=a + math.pi / 2)
    b.heap(c + UP * .002, .27, .27, .07, 'coal', 4, 18, 4, .02)
    out = K.curve([(.001, .175), (.16, .180), (.31, .235), (.385, .36), (.395, .50), (.392, .585)], 4)
    t = np.linspace(-.2, math.pi * 1.35, 8)
    rim = np.stack([.405 - np.cos(t) * .014, .595 + np.sin(t) * .013], 1)
    ins = np.array([(.380, .58), (.376, .50), (.372, .49)])
    LI._lathe(b, np.concatenate([out, rim[::1], ins]), 36, c, 'copper', .005)
    b.lathe([(.376, .505), (.20, .507), (.001, .506)], 30, c, 'glaze:red', .0)
    for s_ in (-1, 1):                                          # its two ears
        t = np.linspace(-.1, math.pi + .1, 11)
        a = .6 + (0 if s_ > 0 else math.pi)
        o, w = v3(math.cos(a), 0, -math.sin(a)), v3(math.sin(a), 0, math.cos(a))
        b.tube(c + UP * .54 + o * (.400 + np.sin(t) * .055)[:, None] + w * (np.cos(t) * .065)[:, None], .0085, 9, 'iron')
    p = b.bend([c + v3(.16, .36, .10), c + v3(-.02, .72, -.06), c + v3(-.24, 1.18, -.26)], 5)      # what one stirs it with
    b.tube(p, .0165, 12, 'wood', wob=.02)
    b.drum(c + UP * .30, .43, .31)
    for k, (x_, z_, r, h_, dye) in enumerate(((3.92, -2.42, .17, .40, 'blue'), (3.50, -2.50, .14, .32, 'ochre'), (5.42, -2.38, .185, .45, 'leaf'))):
        o = v3(x_, 0, z_)
        prof = np.concatenate([[(.001, 0)], K.curve([(.60 * r, 0), (.90 * r, h_ * .26), (r, h_ * .56), (.86 * r, h_ * .86), (.82 * r, h_ * .92), (.90 * r, h_ * .98), (.90 * r, h_)], 3), [(.86 * r, h_ + .006), (.80 * r, h_ - .002), (.76 * r, h_ * .90), (.78 * r, h_ * .82)]])
        K.turned(b, prof, o, 'pot', 30, seed_and(k))
        b.lathe([(.79 * r, h_ * .845), (.001, h_ * .848)], 26, o, 'glaze:' + dye, 0)
        for j in range(5):                                      # what ran down outside
            a = g.uniform(0, TAU)
            w = v3(math.cos(a), 0, math.sin(a))
            y = np.linspace(h_ * .995, h_ * g.uniform(.25, .6), 9)
            rr = np.interp(y, prof[1:-4][:, 1], prof[1:-4][:, 0]) + .001
            b.tube(o + UP * y[:, None] + w * rr[:, None], np.interp(np.linspace(0, 1, 9), [0, .7, .92, 1], [.007, .006, .009, .002]), 7, 'flour:' + dye)
        b.drum((x_, h_ / 2, z_), r, h_ / 2)
    for k in range(13):                                         # drops on the boards, all the way to the stick they hang on
        q = c + v3(g.uniform(-1.3, .3), 0, g.uniform(.5, 1.7))
        n, r = 14, g.uniform(.012, .048)
        t = np.linspace(0, TAU, n + 1)[:-1]
        e = q + np.stack([np.cos(t), 0 * t, np.sin(t)], 1) * (r * (1 + .28 * np.sin(t * 3 + k) * g.random() + .16 * np.sin(t * 5 + k)))[:, None] + UP * .0035
        j = np.arange(n)
        b.tris(np.stack([np.repeat((q + UP * .0038)[None], n, 0), e[(j + 1) % n], e[j]], 1), np.stack([np.zeros((n, 2)), np.stack([np.cos(t), np.sin(t)], 1)[(j + 1) % n], np.stack([np.cos(t), np.sin(t)], 1)], 1) * r, 'flour:' + ('red', 'blue', 'ochre')[k % 3])


def seed_and(k):
    return 3.4 + .3 * k


def front(b):
    """under the front windows: a long chest one can sit on, hooks with hoods, a broom nobody uses"""
    x = -2.15
    F.chest(b, (x, 0, D - .275), math.pi, 1.64, .50, .46, 5, 'wood')
    F.pillow(b, place((x - .48, .487, D - .30), .12), .44, .42, .13, 'wool:rose', 31, .6, 'wool:cream')
    F.pillow(b, place((x + .52, .487, D - .30), math.pi - .1), .44, .42, .13, 'wool:sage', 32, .5, 'wool:cream')
    F.pillow(b, place((x + .60, .565, D - .12), math.pi + .05, -1.12), .40, .38, .12, 'wool:sky', 33, .3, 'wool:brown')      # and one leans at the wall
    # beside the door: a board with pegs, two hoods
    r = F.rail(b, (-.065, 1.74, D), math.pi, 1.0, 3, 4, 'warm')
    hooks = sorted(r['hooks'], key=lambda q: q[0])
    C.hood(b, hooks[0], 'wool:brown', math.pi, 1.05, 1, 'wool:ochre', cols=12), C.hood(b, hooks[2], 'wool:blue', math.pi, 1., 5, 'wool:red', cols=12)
    C.broom(b, (2.30, 0, D - .235), math.pi, 2)
    M.rug(b, (1.35, 0, 2.30), 1.02, .60, ('straw', 'straw:brown', 'straw', 'straw:ochre', 'straw:brown'), 3)      # plaited straw to step on
    # a bench under the right window
    x = 4.44
    F.bench(b, (x, 0, D - .27), math.pi, 1.10, 6, .44, .34, 'slab', 'warm')
    F.pillow(b, place((x + .30, .445, D - .26), .2), .38, .36, .11, 'wool:blue', 41, .5, 'wool:cream')
    clew(b, np.asarray((x - .10, .443, D - .24)) + UP * .070, .070, 'wool:pumpkin', 21, 4, 2.8), clew(b, np.asarray((x - .29, .443, D - .20)) + UP * .060, .060, 'wool:sky', 22, 4)


def light_and_air(b):
    b.lamps.append(Lamp(LAMP + UP * lamp().flame[1], .74))
    def cord(q, drop, kind, size, seed, lit, metal=None):
        top = v3(q[0], float(roof(q[0], q[2])) - .03, q[2])
        LI.hang(b, top, kind, size, seed, lit, drop, metal, 'cord')
    y = lambda x, z: float(roof(x, z)) - .03
    cord((-2.35, 0, 1.05), y(-2.35, 1.05) - 2.22, 'brim', 1.05, 3, .42), cord((3.70, 0, -.25), y(3.70, -.25) - 2.28, 'clay', 1.25, 6, .62)
    for q in (HANG_A, HANG_B, LAMP + UP * 1.2):                 # what the swinging things are tied to
        LI.cord(b, v3(q[0], y(q[0], q[2]), q[2]), q, .0045)
    for x, wide, what in ((1.63, .48, ('parsley', 'spinach')),):      # herbs that are said to help one sleep, on pegs
        r = F.rail(b, (x, 2.08 if x < 0 else 2.02, -D), 0., wide, len(what), 8 + len(what), 'wood')
        for k, (q, w) in enumerate(zip(r['hooks'], what)):
            K.herbs(b, q, w, k + 3, 1.4, 3)


def room():
    b = Bag(17)
    b.lamps, b.doors = [], []
    for f in (shell, floor, stove, bed, chair, table, workshop, winding, front, scarf, light_and_air):
        n = b.size()
        f(b)
        print('  %-14s %7d' % (f.__name__, b.size() - n))
    for k, (q, dye) in enumerate(zip(WINDOWS, ('mauve', 'sage', 'ochre', 'blue'))):      # the same as OUTSIDE.eye hangs behind the glass for whoever is far away
        curtain(b, *q, dye, k)
    return b

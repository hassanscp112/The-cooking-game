"""The small things that say who lives here: curtains, rugs, shoes, books and paper, toys, sewing things, plants in pots. For all houses, see "Insides" in
tools/art/village/BUILDINGS.md. Each function takes a Bag, a place, a size and a seed: another seed, another piece. Metres. `turn` in radians round y, a thing's front is +z.
Every tile can be another one, and where a room can dye its stuffs ('wool:sage') that works too. Nothing here has a face, and nothing lies across another thing.
    curtains(b, at, w, h)    curtain(b, at, w, h, way)           at: the middle of the rod (one half: its outer end), it hangs down from there and looks to +z
    rug(b, at, w, d, colours)    braided_rug(b, at, rx, rz, colours)                                at: the middle, on the floor
    shoes(b, at, kind)    shoe(b, at, kind)    kind: 'clog', 'slipper', 'boot'                       at: between the heels, on the floor; toes to +z
    sock(b, at, long)    it hangs from `at`
    book(b, at, size)    books(b, at, wide)    pile_of_books(b, at)    open_book(b, at)    papers(b, at)    scroll(b, at)    ink(b, at)
    top(b, at)    blocks(b, at)    ball(b, at)    ring_tower(b, at)    toy_cart(b, at)
    wool_ball(b, at, r)    spool(b, at)    pincushion(b, at)    scissors(b, at)    sewing_box(b, at)    knitting(b, at)
    pot(b, at, r)    plant(b, at, r, kind)    kind: 'sage', 'rosemary', 'chives', 'basil', 'flowers', 'ivy', 'seedlings'
Look at them alone: python3 tools/homes/bench.py, then BENCH=1 bash game/village/two/tests/look.sh OUT 14 x,y,z,tx,ty,tz,fov"""
import math

import numpy as np

from hand import SOFT, TAU, UP, Bag, place, step, unit, v3

INK, PAGE = 'coal', 'flour'


def rng(seed):
    return np.random.default_rng(1000 + int(seed))


def _put(b, s, at, turn=0., tilt=0., roll=0., size=1.):
    b.take(s, place(at, turn, tilt, roll, size))


# ============================================================ cloth
def cloth(b, P, tile, thick=.003, hem=0., uv=None):
    """a piece of cloth from a table of places (rows upwards, columns to the right, as one looks at it). It has a back and an edge, so nothing in it can fall flat. hem: how high the turned-up edge below is"""
    P = np.asarray(P, float)
    N = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)))
    B = P - N * thick
    a = np.concatenate([np.zeros((len(P), 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=2), 1)], 1)
    c = np.concatenate([np.zeros((1, P.shape[1])), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2), 0)], 0)
    U = np.stack([a, c], -1) + b.r.random(2) if uv is None else uv
    g = b.group()
    b.grid(P, U, tile, g), b.grid(B, U, tile, b.group(), flip=True)
    for A, C, flip in ((P[0], B[0], False), (P[-1], B[-1], True), (P[:, 0], B[:, 0], True), (P[:, -1], B[:, -1], False)):
        q = np.stack([C, A])
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(A, axis=0), axis=1))])
        b.grid(q, np.stack(np.meshgrid(L, [0, .01]), -1), tile, 0, flip=flip)
    if hem:
        i = int(np.argmax(c.mean(1) >= hem)) or 1
        f = hem / max(c[i].mean(), 1e-6)
        rows = [P[0], P[0] * (1 - f) + P[i] * f] if i == 1 else [*P[:i], P[i - 1] * (1 - f) + P[i] * f]
        Q = np.array(rows) + N[:len(rows)] * .0025
        b.grid(Q, U[:len(rows)] + .37, tile, b.group())
        b.grid(np.stack([Q[-1], Q[-1] - N[0] * .003]), np.stack([U[0], U[0] + .01], 0), tile, 0), b.grid(np.stack([P[0], Q[0]]), np.stack([U[0], U[0] + .01], 0), tile, 0)


def curtain(b, at, w=.34, h=1.05, way=1, tile='linen', seed=0, turn=0., tie=.62, folds=6, cord='rope', gather=.34):
    """one half on its rings. way 1: it is drawn aside to the left, where `at` is, -1 to the right. tie: how far down it is tied back (0: it hangs free)"""
    r = rng(seed)
    s = Bag(seed + 5)
    ys = np.unique(np.concatenate([np.linspace(0, 1, 9), [tie - .05, tie, tie + .05] if tie else [], [.015, .985]]))
    u = np.linspace(0, 1, folds * 6 + 1)
    skew = r.uniform(-.25, .25, folds + 1)
    own = np.interp(u * folds, np.arange(folds + 1), skew)
    P = []
    for y in ys[::-1]:
        wide = w
        if tie:                                                  # to the tie it narrows, below it opens again
            k = step(0, tie, y) if y < tie else 1 - .62 * step(tie, 1.05, y)
            wide = w * (1 - (1 - gather) * k)
        deep = .012 + .020 * step(0, .25, y) + (.010 if tie and abs(y - tie) > .09 else 0)
        a = TAU * (u * folds + own * (.4 + .6 * y))
        z = deep * (np.sin(a) + .28 * np.sin(2 * a + own * 5)) * (1 + .25 * np.sin(u * 9 + seed))
        sag = .035 * math.sin(math.pi * min(1, y / tie)) * u if tie and y < tie else 0.
        x = u * wide + .012 * np.cos(a) * step(.02, .2, y)
        P.append(np.stack([way * x, -h * y - (sag * .6 if np.ndim(sag) else 0.) - .012 * y * np.cos(a) * (y > .9), z + .035 + (0 if not tie else .018 * (1 - abs(2 * u - 1)) * math.exp(-((y - tie) / .06) ** 2))], -1))
    P = np.array(P)
    if way < 0:
        P = P[:, ::-1]
    cloth(s, P, tile, .0035, hem=.035)
    for k in range(folds + 1):                                 # it hangs from rings
        x = way * w * min(max((k + .02) / folds, .02), .98)
        t = np.linspace(0, TAU, 13)[:-1]
        s.ring(np.stack([x + 0 * t + .004 * np.sin(t), .006 + np.cos(t) * .019, .035 + np.sin(t) * .019], 1), .0028, 5, 'iron')
    if tie:                                                    # and a cord holds it, from a peg in the wall
        g = w * gather
        t = np.linspace(0, TAU, 19)[:-1]
        q = np.stack([way * (g * .5 + np.cos(t) * (g * .5 + .012)), -h * tie + .004 * np.sin(t * 2), .035 + np.sin(t) * .040], 1)
        s.ring(q, .0065, 6, cord), s.ring(q + [0, -.013, 0], .0065, 6, cord)
        s.tube(s.bend([(way * -.012, -h * tie, .035), (way * -.040, -h * tie + .012, .022), (way * -.050, -h * tie + .020, .004)], 3), .005, 5, cord)
        s.lathe([(.010, -.010), (.010, .022), (.017, .026), (.017, .034), (.001, .040)], 12, (way * -.050, -h * tie + .020, 0), 'warm', .01, axis=(0, 0, 1))
        for e in (0, 1):                                       # the cord's two ends
            s.tube(s.bend([(way * (g + .012), -h * tie - .006, .035), (way * (g + .020 + .010 * e), -h * tie - .05, .048), (way * (g + .012 + .022 * e), -h * tie - .10 - .02 * e, .044)], 3), .0045, 5, cord)
            s.lathe([(.010, 0), (.012, .022), (.006, .030), (.005, .034)], 8, (way * (g + .012 + .022 * e), -h * tie - .128 - .02 * e, .044), cord, .05)
    _put(b, s, at, turn)


def rod(b, at, w, turn=0., tile='warm', over=.09):
    """what curtains hang on: a turned stick with a round knob at each end, on two pegs out of the wall"""
    s = Bag(3)
    L = w / 2 + over
    s.tube([(-L, .012, .035), (0, .010, .035), (L, .012, .035)], .0105, 10, tile)
    for e in (-1, 1):
        s.lathe([(.011, -.004), (.017, 0), (.017, .006), (.012, .010), (.022, .024), (.024, .034), (.018, .046), (.001, .052)], 14, (e * L, .012, .035), tile, .0, axis=(e, 0, 0))
        s.tube([(e * (L - .05), .001, -.004), (e * (L - .05), .001, .050)], .0085, 8, tile), s.lathe([(.022, 0), (.022, .008), (.012, .012), (.009, .013)], 12, (e * (L - .05), .001, 0), tile, 0, axis=(0, 0, 1))
    _put(b, s, at, turn)


def curtains(b, at, w, h, tile='linen', seed=0, turn=0., tie=.62, part=.34, **k):
    """both halves and their rod before a window that is w wide. part: how wide each half is up at its rings, as a share of w"""
    m = place(at, turn)
    rod(b, at, w, turn)
    for e in (-1, 1):
        q = (m @ [e * (w / 2 + .03), 0, 0, 1])[:3]
        curtain(b, q, w * part, h, -e, tile, seed * 7 + e + 1, turn, tie, **k)


# ============================================================ on the floor
def rug(b, at, w=1.9, d=1.2, colours=('wool', 'indigo', 'linen', 'indigo', 'wool'), seed=0, turn=0., fringe=True):
    """woven, its bands run across, its warp ends in knotted fringes left and right. colours: as many bands as one likes, mirrored to both sides of the middle"""
    r = rng(seed)
    s = Bag(seed + 11)
    c = list(colours)
    wide = np.array([r.uniform(.6, 1.) if k % 2 == 0 else r.uniform(.12, .34) for k in range(len(c))])
    wide = np.concatenate([wide, wide[::-1][1:]])
    c = c + c[::-1][1:]
    edge = np.concatenate([[0], np.cumsum(wide)]) / wide.sum() * w - w / 2
    zz = np.linspace(-1, 1, 9)
    def P(x, y):
        n = len(x)
        X, Z = np.meshgrid(x, zz * d / 2)
        pull = .010 * SOFT(np.stack([X, 0 * X, np.sign(Z)], -1), .28) * abs(Z / (d / 2)) ** 3
        lift = .010 * step(.10, .40, SOFT(np.stack([X, 0 * X + seed * 3.1, Z], -1), .45)) * (abs(X) < w * .46)
        return np.stack([X, np.broadcast_to(y, X.shape) + lift, Z + pull], -1).reshape(9, n, 3)
    for k, (t, x0, x1) in enumerate(zip(c, edge[:-1], edge[1:])):
        n = max(2, int(round((x1 - x0) / .022)))                 # its ribs
        x = np.linspace(x0, x1, 2 * n + 1)
        y = np.where(np.arange(2 * n + 1) % 2 == 1, .0115, .0088)
        q = P(x, y)[::-1]
        s.grid(q, np.stack([q[..., 0], -q[..., 2]], -1), t, s.group())
        for z, flip in ((0, False), (-1, True)):               # its selvedge
            e = q[z]
            s.grid(np.stack([e * [1, 0, 1], e]), np.stack([np.stack([e[:, 0], 0 * e[:, 0]], -1), np.stack([e[:, 0], 0 * e[:, 0] + .01], -1)]), t, 0, flip=flip)
    for e in (-1, 1):
        q = P(np.array([e * w / 2]), np.array([.0095]))[:, 0]
        s.grid(np.stack([q * [1, 0, 1], q]), np.stack(np.meshgrid(zz * d / 2, [0, .01]), -1), c[0], 0, flip=e > 0)
        if fringe:
            n = int(d / .038)
            for k in range(n):
                z = -d / 2 + .018 + (d - .036) * k / (n - 1)
                o = r.uniform(-.010, .010)
                s.lathe([(.002, 0), (.0062, .004), (.0062, .011), (.003, .016)], 6, (e * (w / 2 - .002), .0065, z), 'linen' if fringe is True else fringe, .1, axis=(e, 0, 0))
                for j in (-1, 0, 1):
                    s.tube([(e * (w / 2 + .012), .006, z), (e * (w / 2 + .035), .005, z + .005 * j + o * .5), (e * (w / 2 + r.uniform(.060, .076)), .003, z + .009 * j + o)], [.0028, .0026, .0016], 4, 'linen' if fringe is True else fringe, caps=False)
    _put(b, s, at, turn)


def braided_rug(b, at, rx=.75, rz=.52, colours=('wool', 'indigo', 'linen', 'sack', 'moss'), seed=0, turn=0., thick=.026):
    """old cloth, braided and wound from the middle outwards, coil after coil, sewn together"""
    r = rng(seed)
    s = Bag(seed + 17)
    n = max(3, int(round(min(rx, rz) / .046)))
    dx = rx - rz                                               # a long middle, so that every coil is as wide as the next
    was = None
    for k in range(n):
        q = (k + .5) * rz / n
        m = int(np.clip(round((TAU * q + 4 * abs(dx)) / .024), 14, 150))
        m += m % 2
        a = np.linspace(0, TAU, m + 1)
        c = v3(1, 0, 1) * np.stack([np.cos(a) * q + dx * np.clip(np.cos(a) * 2.2, -1, 1), 0 * a, np.sin(a) * q], -1)
        c = c + .010 * SOFT(c + seed, .4)[:, None] * unit(c + 1e-6)
        o = unit(np.stack([np.cos(a), 0 * a, np.sin(a)], -1))
        half = rz / n / 2 * 1.04
        bump = np.where(np.arange(m + 1) % 2 == 0, 1., .70)
        prof = ((-1., .15), (-.72, .72), (0., 1.), (.72, .72), (1., .15))
        P = np.array([c + o * (f * half * (1 - .10 * (bump < 1) * abs(f)))[:, None] + UP * (thick * h * (bump if j % 2 == 0 else bump[::-1]))[:, None] for j, (f, h) in enumerate(prof)])
        pick = [t for t in colours if t != was] or list(colours)
        two = [pick[r.integers(len(pick))], None]
        was = two[0]
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
        cut = r.integers(m // 4, 3 * m // 4) // 6 * 6 if k > 2 and r.random() < .6 else m      # the strip came to its end, the next one has another colour
        U = np.stack([np.repeat(L[None], 5, 0), np.repeat(np.array([0, .02, .045, .07, .09])[:, None], m + 1, 1)], -1) + r.random(2)
        for i in range(0, m, 6):                               # in short pieces: as one long thing the bake would take its braiding away
            if i == cut:
                was = [t for t in colours if t != was][r.integers(max(1, len(set(colours)) - 1))]
            e = min(i + 6, m)
            Q = P[:, i:e + 1].copy()
            Q[:, -1] -= unit(Q[:, -1] - Q[:, -2]) * .0007
            s.grid(Q, U[:, i:e + 1], was, s.group())
    _put(b, s, at, turn)


# ============================================================ shoes
def shoe(b, at, kind='clog', tile=None, seed=0, turn=0., size=1., left=False, tilt=0., roll=0., sole=None, lining='coal'):
    """one shoe, its heel at `at`, its toe to +z. size 1 fits a grown foot (26 cm)"""
    r = rng(seed)
    s = Bag(seed + 23)
    tile = tile or dict(clog='warm', slipper='wool', boot='leather')[kind]
    n = 22
    a = np.linspace(0, TAU, n + 1)
    L, W = .26, .049
    def foot(k=1.):                                              # the outline of a foot, from its toe round: broad before, narrow in the middle
        z = np.cos(a)
        x = np.sin(a)
        wide = W * (.86 + .22 * step(-.2, .55, z) - .13 * np.exp(-((z + .15) / .35) ** 2))
        lean = .012 * step(-.1, 1., z)
        point = 1 - (.22 if kind == 'clog' else .04) * step(.62, 1., z)
        return np.stack([np.sign(x) * abs(x) ** (.70 if kind == 'clog' else .60) * wide * k * point + lean, 0 * a, L / 2 + z * L / 2 * (1 + (k - 1) * .4)], -1)
    high, toe, mz, mr = dict(clog=(.066, .046, .068, (.031, .058)), slipper=(.060, .040, .066, (.034, .060)), boot=(.105, .052, .060, (.038, .050)))[kind]
    base = .014 if kind != 'clog' else .004
    F, O = foot(), np.stack([np.sin(a) * mr[0], 0 * a, mz + np.cos(a) * mr[1]], -1)
    front = np.clip(np.cos(a), 0, 1)
    rows = [foot(.985) + UP * base] if kind == 'clog' else [foot(1.045) + UP * (base + .0006), foot(1.04) + UP * (base + .0030), foot(1.0) + UP * (base + .0042)]      # its welt lies on the sole
    for f in (.12, .30, .50, .72, .90, 1.):
        q = F * (1 - f ** 1.7) + O * f ** 1.7
        out = 1 + .05 * math.sin(math.pi * min(1, f * 1.4))
        q = (q - [0, 0, L / 2]) * [out, 1, 1 + .02 * math.sin(math.pi * f)] + [0, 0, L / 2]
        y = base + (0 if kind == 'clog' else .0045) + (toe - base) * (1 - (1 - f) ** 2.6) + (high - toe) * f ** 1.6 * (.45 + .55 * (1 - front) + .35 * front)
        if kind == 'clog':
            y = y + .020 * front ** 6 * (1 - f) ** .8 * step(0, .3, f)      # its nose looks up
        rows.append(q + UP * y[:, None] if np.ndim(y) else q + UP * y)
    if kind == 'boot':
        tall = r.uniform(.225, .265)
        for f in (.25, .5, .75, 1.):
            y = high + (tall - high) * f
            k = 1 + .10 * f + .035 * math.sin(f * 9 + seed)
            wob = 1 + .05 * np.sin(a * 2 + f * 5 + seed) * f
            rows.append(np.stack([np.sin(a) * mr[0] * k * wob * 1.12, 0 * a + y + .006 * np.sin(a + seed) * f, mz - .004 - .008 * f + np.cos(a) * mr[1] * k * wob], -1))
        top = rows[-1]
        c = top.mean(0)
        rows += [c + (top - c) * [1.10, 1, 1.08] + UP * .002, c + (top - c) * [1.12, 1, 1.10] - UP * .034, c + (top - c) * [1.05, 1, 1.03] - UP * .036]      # its cuff is turned down
        rim = c + (top - c) * [1.02, 1, 1.02] + UP * .010
        rows = rows[:-3]
        cuff = [c + (top - c) * [1.05, 1, 1.03] - UP * .036, c + (top - c) * [1.15, 1, 1.12] - UP * .034, c + (top - c) * [1.12, 1, 1.09] - UP * .002, rim, c + (top - c) * [.86, 1, .90] + UP * .008, c + (top - c) * [.84, 1, .88] - UP * .06]
        _loft(s, cuff, tile, a)
        s.tris(*_fan(cuff[-1], up=True), lining)
    else:
        e = rows[-1]
        c = e.mean(0)
        t = .008 if kind == 'clog' else .006
        rows += [c + (e - c) * [1 - t / mr[0] * .5, 1, 1 - t / mr[1] * .5] + UP * .003, c + (e - c) * [1 - t / mr[0], 1, 1 - t / mr[1]], c + (e - c) * [1 - t / mr[0], 1, 1 - t / mr[1]] - UP * (high - base - .018) * [1, 1, 1]]
        s.tris(*_fan(rows[-1], up=True), lining)
    _loft(s, rows, tile, a)
    under = sole or ('dark' if kind == 'boot' else 'leather')
    if kind == 'clog':                                         # one piece of wood, hollow under the arch
        for z0, z1, k in ((.004, .085, .96), (.130, .238, .94)):
            q = foot(k)[:-1]
            z = np.clip(q[:, 2], z0, z1)
            s.slab(np.stack([q[:, 0] * np.where(abs(z - q[:, 2]) > 1e-6, .92, 1.), z], 1) + np.stack([0 * z, (q[:, 2] - L / 2) * 1e-3], 1), -.018, .0042, tile, tile, .0002)
        s.tris(*_fan(rows[0], up=False), tile)
    else:
        q = foot(1.05)[:-1]
        s.slab(q[:, [0, 2]], .0, base, under, under, .0025)
        if kind == 'boot':
            i = q[:, 2] < .075
            h = np.concatenate([q[i][:, [0, 2]]])
            h = h[np.argsort(np.arctan2(h[:, 1] - .035, h[:, 0]))]
            s.slab(h, -.016, .002, under, under, .002)
            for k in range(4):                                   # its laces, one above the other
                y = .098 + .024 * k
                z = mz + mr[1] * (.99 if k else 1.02) + .002
                s.tube(s.bend([(-.021, y - .002, z - .010), (0, y, z + .0045), (.021, y - .002, z - .010)], 3), .0026, 5, 'rope')
            for e_ in (-1, 1):
                s.tube(s.bend([(0, .172, z + .006), (.018 * e_, .160, z + .008), (.026 * e_, .136, z + .004)], 3), .0024, 5, 'rope')
        else:                                                  # a seam of thick thread round its mouth
            e = rows[-3]
            s.ring(e[:-1] + UP * .001, .0034, 5, 'rope')
    lift = .018 if kind == 'clog' else .016 if kind == 'boot' else 0.
    m = place(at, turn, tilt, roll, size)
    m2 = np.eye(4)
    m2[1, 3] = lift
    if left:
        m2[0, 0] = -1
        for q in s.p:
            q[:] = q[:, ::-1]
        for w in (s.u, s.b):
            for q in w:
                q[:] = q[:, ::-1]
    b.take(s, m @ m2)


def _loft(s, rows, tile, a):
    P = np.array(rows)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1))])
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[0], axis=0), axis=1))])
    s.grid(P, np.stack(np.meshgrid(per, L), -1) + s.r.random(2), tile, s.group())


def _fan(ring, up=True):
    q = ring[:-1]
    i = np.array([(0, k, k + 1) for k in range(1, len(q) - 1)])
    p = q[i]
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])[:, 1].sum()
    if (n < 0) == up:
        p = p[:, ::-1]
    return p, p[..., [0, 2]]


def shoes(b, at, kind='clog', tile=None, seed=0, turn=0., size=1., tidy=1., **k):
    """a pair. tidy 1: side by side, 0: as they were kicked off"""
    r = rng(seed)
    m = place(at, turn)
    for e in (-1, 1):
        q = (m @ [e * (.058 * size + (1 - tidy) * r.uniform(0, .05)), 0, (1 - tidy) * r.uniform(-.10, .10), 1])[:3]
        shoe(b, q, kind, tile, seed + (3 if e > 0 else 0), turn + (1 - tidy) * r.uniform(-.7, .7) + e * .03, size, e < 0, **k)


def sock(b, at, long=.24, tile='wool', seed=0, turn=0., band=None, way=1):
    """a knitted sock that hangs from its upper edge (`at`), its foot to +x (way -1: to -x). band: what its cuff and its tip are knitted of"""
    r = rng(seed)
    s = Bag(seed + 29)
    band = band or tile
    k = .85 + .15 * long / .24
    path = s.bend([(0, 0, 0), (.004, -long * .35, .003), (-.002, -long * .70, 0), (.004, -long * .90, .002), (.030 * k, -long * 1.0, .004), (.075 * k, -long * 1.01, .003), (.118 * k, -long * .985, 0)], 4)
    f = np.linspace(0, 1, len(path))
    wide = np.interp(f, [0, .12, .5, .66, .78, .92, 1.], [.036, .033, .030, .035, .031, .029, .010]) * k
    d = unit(np.gradient(path, axis=0))
    n = 14
    a = np.linspace(0, TAU, n + 1)
    rows = []
    for i, p in enumerate(path):
        side = unit(np.cross([0, 0, 1.], d[i]))
        fold = 1 + .10 * np.sin(a * 2 + i * .9 + seed)
        rows.append(p + side * (np.cos(a) * wide[i])[:, None] + v3(0, 0, 1) * (np.sin(a) * wide[i] * .46 * fold)[:, None])
    P = np.array(rows)
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    U = np.stack(np.meshgrid(a * .03, -L), -1) + r.random(2)
    tip = len(path) - 5
    s.grid(P[:tip + 1], U[:tip + 1], tile, s.group(), flip=True), s.grid(P[tip:], U[tip:], band, s.group(), flip=True)
    s.tris(*[q[:, ::1] for q in _cap(P[-1], d[-1])], band)
    C = np.array([P[0] + UP * .001 + (P[0] - path[0]) * e for e in (-.12, .10)] + [P[i] + (P[i] - path[i]) * .14 for i in (1, 2, 3)] + [P[3]])      # its ribbed cuff, turned down once
    s.grid(C, np.stack(np.meshgrid(a * .03, np.arange(6) * .01), -1), band, s.group(), flip=True)
    s.tris(*_cap(P[1] * .92 + path[1] * .08, UP), 'coal')
    b.take(s, place(at, turn + (math.pi if way < 0 else 0)))


def _cap(ring, out):
    q = ring[:-1]
    i = np.array([(0, k, k + 1) for k in range(1, len(q) - 1)])
    p = q[i]
    if (np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]) @ np.asarray(out, float)).sum() < 0:
        p = p[:, ::-1]
    return p, p[..., [0, 1]]


# ============================================================ books and paper
COVERS = ('leather', 'indigo', 'wool', 'leather', 'moss', 'sack')


def book(b, at, size=(.15, .21, .035), tile=None, seed=0, turn=0., tilt=0., roll=0.):
    """it lies on its back, spine to the left (-x). size: how wide, how high, how thick. Two boards, a round back with raised bands, and pages one can count"""
    r = rng(seed)
    s = Bag(seed + 31)
    w, h, t = size
    tile = tile or COVERS[r.integers(len(COVERS))]
    c = .0035
    for y in (c / 2, t - c / 2):
        s.box((w / 2 + .004, y, 0), (w / 2, c / 2, h / 2), tile, 0, .0012, .01, ends=tile)
    n = max(3, int(t / .0055))                                   # layers of pages, none quite as wide as the next, hollow before like every old book
    y = np.linspace(c, t - c, n + 1)
    for k in range(n):
        f = (k + .5) / n * 2 - 1
        x1 = w - .003 - .007 * (1 - f * f) + r.uniform(-.0010, .0010)
        s.box((x1 / 2 + .003, (y[k] + y[k + 1]) / 2, r.uniform(-.0006, .0006)), (x1 / 2 - .001, (y[1] - y[0]) / 2 - .0004, h / 2 - .005), PAGE, 0, 0, 0, ends=PAGE)
    a = np.linspace(-.5, .5, 9) * math.pi
    arch = np.stack([.004 - np.cos(a) * (t * .26 + .002), t / 2 + np.sin(a) * t / 2], 1)
    P = np.array([[(x, q, z) for x, q in arch] for z in (h / 2, -h / 2)])
    s.grid(P, np.stack(np.meshgrid(a * t / 2, [0, h]), -1), tile, s.group(), flip=True), s.grid(P + [.0025, 0, 0], np.stack(np.meshgrid(a * t / 2, [0, h]), -1), tile, s.group())
    for z in np.linspace(-.34, .34, 4 if h > .17 else 3) * h:
        s.tube([(x - .0008, q, z) for x, q in arch], .0026, 5, tile)
    if r.random() < .5:                                        # a ribbon to find the page again
        z = -h / 2 - .001
        x = w * r.uniform(.3, .6)
        cloth(s, [[(x - .003, t * .5 - .02 - .01, z - .012), (x + .003, t * .5 - .02 - .01, z - .013)], [(x - .003, t * .5, z), (x + .003, t * .5, z)]][::-1], 'wool', .0012)
    m = place(at, turn, tilt, roll)
    m2 = np.eye(4)
    m2[0, 3] = -w / 2
    b.take(s, m @ m2)


def books(b, at, wide=.5, seed=0, turn=0., high=.22, lean=True, tiles=COVERS):
    """a row on a shelf, their backs to +z. at: the middle, on the board. The last ones lean when there is room"""
    r = rng(seed)
    m = place(at, turn)
    x = -wide / 2
    k = 0
    stand = np.array([[0, 1., 0, 0], [0, 0, -1., 0], [-1., 0, 0, 0], [0, 0, 0, 1]])      # from lying to standing: its back to the front, its height up
    while True:
        t, h, w = r.uniform(.018, .048), high * r.uniform(.72, 1.), high * r.uniform(.56, .70)
        rest = wide / 2 - x
        if rest < t + (.055 if lean else .002):
            break
        s = Bag(seed + k)
        book(s, (w / 2, 0, 0), (w, h, t), tiles[(seed + k * 2 + r.integers(2)) % len(tiles)], seed * 13 + k)
        q = np.eye(4)
        q[:3, 3] = (x, h / 2 + .0006, .070 - r.uniform(0, .012))
        last = lean and rest < .105 + t
        if last:
            f = -math.asin(min(.9, .030 / h * 1.6))
            z = np.array([[math.cos(f), -math.sin(f), 0], [math.sin(f), math.cos(f), 0], [0, 0, 1]])
            q[:3, :3] = z
            q[:3, 3] = (x + .5 * h * math.sin(-f) * -1 + h * math.sin(-f) * 1.0, h / 2 * math.cos(f) + t * math.sin(-f) + .0006, .068)
            q[0, 3] = x + h * math.sin(-f) * .5 + .0
        b.take(s, m @ q @ stand)
        x += t + .0012
        k += 1
        if last or k > 40:
            break


def pile_of_books(b, at, n=4, seed=0, turn=0., tiles=COVERS):
    r = rng(seed)
    y = 0.
    for k in range(n):
        t = r.uniform(.022, .045)
        w = .17 - .012 * k + r.uniform(-.01, .01)
        book(b, np.asarray(at, float) + [r.uniform(-.008, .008), y, r.uniform(-.008, .008)], (w, w * 1.38, t), tiles[(seed + k) % len(tiles)], seed * 5 + k, turn + r.uniform(-.28, .28) + (math.pi if r.random() < .3 else 0))
        y += t + .0004
    return y


def open_book(b, at, size=(.15, .21, .03), tile='leather', seed=0, turn=0., what='words'):
    """it lies open, with lines of ink on both pages. what: 'words', or 'plant' for a drawing of a sprig on the right one"""
    r = rng(seed)
    s = Bag(seed + 37)
    w, h, t = size
    s.box((-w / 2 - .003, .002, 0), (w / 2 + .003, .002, h / 2 + .004), tile, 0, .001, .01, ends=tile), s.box((w / 2 + .003, .002, 0), (w / 2 + .003, .002, h / 2 + .004), tile, 0, .001, .01, ends=tile)
    u = np.linspace(0, 1, 11)
    part = r.uniform(.38, .62)
    for e, th in ((-1, t * part), (1, t * (1 - part))):
        y = lambda q, th=th: .004 + th * np.sqrt(np.clip(1 - (1 - np.minimum(q / .22, 1)) ** 2, 0, 1)) * (1 - .30 * q ** 2) + .0002
        X = e * u * w
        for j in range(3):                                     # some leaves lie looser than the block
            f = 1 - .10 * j
            top = np.stack([X * (1 - .012 * j), y(u) * f + .0004, 0 * X], -1)
            P = np.stack([top + [0, 0, h / 2 - .003 * j], top - [0, 0, h / 2 - .002 * j]])
            U = np.stack(np.meshgrid(X, [0, h]), -1)
            s.grid(P, U, PAGE, s.group(), flip=e < 0)
            if j == 0:
                for z, flip in ((h / 2, False), (-h / 2, True)):
                    s.grid(np.stack([top * [1, 0, 1] + [0, .004, z], top + [0, 0, z]]), U * [1, .1], PAGE, 0, flip=flip != (e < 0))
                q = np.linspace(.004, y(1.) + .0004, 5)
                for k in range(4):                             # its cut: page on page
                    s.box((e * (w - .0015 + .0012 * (k % 2)), (q[k] + q[k + 1]) / 2, 0), (.0022, (q[1] - q[0]) / 2 - .0004, h / 2 - .001), PAGE, 0, 0, 0, ends=PAGE)
        n = int(h / .0125)
        draw = what == 'plant' and e > 0
        for k in range(1, n):
            z = -h / 2 + .012 + (h - .024) * k / n
            if draw and k < n * .68 or k % 6 == 5 and r.random() < .6:
                continue
            x, end = .16, r.uniform(.78, .90) if r.random() < .8 else r.uniform(.35, .7)
            while x < end:                                       # word after word
                to = min(end, x + r.uniform(.06, .17))
                q = np.array([x, (x + to) / 2, to])
                a = np.stack([e * (q if e > 0 else 1.06 - q) * w, y(q if e > 0 else 1.06 - q) + .0013, 0 * q + z + r.uniform(-.0006, .0006)], -1)
                s.grid(np.stack([a + [0, 0, .0011], a - [0, 0, .0011]]), np.zeros((2, 3, 2)) + .3, INK, 0)
                x = to + .022
        if draw:
            c = np.array([(.52, .26), (.50, .05), (.53, -.12), (.49, -.32)])
            pt = lambda q: v3(q[0] * w, y(np.array(q[0])) + .0014, q[1] * h)
            s.tube([pt(q) for q in c], .0011, 4, INK)
            for k in range(6):
                f = k / 5
                q = np.array([.51, .16 - .42 * f])
                d = np.array([(.17 - .07 * f) * (1 if k % 2 else -1), -.07])
                for o in (-1, 1):
                    m = q + d * .5 + np.array([d[1], -d[0]]) * .22 * o
                    s.tube([pt(q), pt(m), pt(q + d)], .0009, 4, INK)
    _put(b, s, at, turn)


def papers(b, at, n=4, seed=0, turn=0., size=(.15, .20), written=True):
    """loose sheets, their corners lift. The topmost is written on"""
    r = rng(seed)
    for k in range(n):
        s = Bag(seed + k)
        w, h = size
        X, Z = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(1, -1, 7))
        c = r.choice([-1, 1], 2)
        lift = r.uniform(.010, .024) * step(.9, 2., X * c[0] + Z * c[1]) + .003 * SOFT(np.stack([X + k, 0 * X, Z], -1), 1.1) + .003
        P = np.stack([X * w / 2, lift, Z * h / 2], -1)
        cloth(s, P, PAGE, .0010)
        if written and k == n - 1:
            for j in range(9):
                z = -h * .38 + h * .75 * j / 9
                x, end = -.38, r.uniform(.20, .38)
                while x < end:
                    to = min(end, x + r.uniform(.05, .16))
                    y = [np.interp(q * 2, np.linspace(-1, 1, 7), [np.interp(z / h * 2, np.linspace(-1, 1, 7), lift[::-1][:, i]) for i in range(7)]) + .0010 for q in (x, to)]
                    s.quads([[(x * w, y[0], z + .0011), (to * w, y[1], z + .0011), (to * w, y[1], z - .0011), (x * w, y[0], z - .0011)]], np.zeros((1, 4, 2)) + .3, INK)
                    x = to + .025
        _put(b, s, np.asarray(at, float) + [r.uniform(-.02, .02), .0026 * k, r.uniform(-.02, .02)], turn + r.uniform(-.30, .30))


def scroll(b, at, long=.24, r_=.016, seed=0, turn=0., tie='wool', roll=0., tilt=0.):
    """rolled up, one sees the turns at its ends. It lies along x"""
    s = Bag(seed + 41)
    t = np.linspace(0, TAU * 3.3, 40)
    q = r_ * (.30 + .70 * t / t[-1])
    c = np.stack([np.cos(t) * q, np.sin(t) * q], 1)
    k = np.linspace(-1, 1, 3) * long / 2
    P = np.array([[(x + .006 * (1 - f) * np.sign(x), y + r_, z) for (y, z), f in zip(c[:, ::-1] * [1, 1], t / t[-1])] for x in k])
    cloth(s, P, PAGE, .0011)
    if tie:
        a = np.linspace(0, TAU, 17)[:-1]
        for o in (0, .006):
            s.ring(np.stack([0 * a + .01 + o, r_ + np.sin(a) * (r_ + .0022), np.cos(a) * (r_ + .0022)], 1), .0026, 5, tie)
        for e in (-1, 1):
            s.tube(s.bend([(.013, 2 * r_ + .003, 0), (.013 + .014 * e, 2 * r_ + .008, .012), (.013 + .024 * e, 2 * r_ - .002, .024)], 3), .0022, 5, tie)
    _put(b, s, at, turn, tilt, roll)


def ink(b, at, seed=0, turn=0., tile='glaze', quill=True):
    """an ink pot, and a feather that stands in it"""
    s = Bag(seed + 43)
    s.lathe([(.024, 0), (.030, .004), (.031, .018), (.024, .030), (.013, .036), (.013, .044), (.017, .048), (.012, .049), (.010, .040), (.001, .038)], 18, (0, 0, 0), tile, .004)
    s.lathe([(.0105, .041), (.001, .041)], 12, (0, 0, 0), INK, 0)
    if quill:
        a, c = v3(-.003, .036, 0), v3(.062, .205, -.02)
        line = s.bend([a, (a + c) / 2 + v3(-.012, .008, 0), c], 6)
        s.tube(line, np.linspace(.0021, .0008, len(line)), 6, 'horn')
        f = np.linspace(.32, 1, 12)
        m = np.array([line[int(i)] * (1 - i % 1) + line[min(int(i) + 1, len(line) - 1)] * (i % 1) for i in f * (len(line) - 1)])
        d = unit(np.gradient(m, axis=0))
        o = unit(np.cross(d, [0, 0, 1.]))
        wide = .016 * np.sin(np.clip((f - .30) / .72, 0, 1) * math.pi) ** .6
        for e in (-1, 1):
            nick = 1 - .35 * (rng(seed + e).random(12) > .75)
            tip = m + o * (e * wide * nick)[:, None] + d * .010 + [0, 0, .004]
            P = np.stack([m, tip], 1) if e > 0 else np.stack([tip, m], 1)
            cloth(s, P, 'linen', .0010)
    _put(b, s, at, turn)


# ============================================================ toys
def top(b, at, r_=.030, tiles=('warm', 'wool', 'indigo'), seed=0, turn=0., lies=True):
    """a spinning top, it lies on its side"""
    s = Bag(seed + 47)
    q = r_
    s.lathe([(.001, 0), (.10 * q, .10 * q), (.42 * q, .50 * q), (.80 * q, .95 * q)], 20, tile=tiles[0], wob=0)
    s.lathe([(.80 * q, .95 * q), (1. * q, 1.22 * q), (1. * q, 1.42 * q)], 20, tile=tiles[1], wob=0), s.lathe([(1. * q, 1.42 * q), (.86 * q, 1.62 * q), (.50 * q, 1.74 * q)], 20, tile=tiles[2], wob=0)
    s.lathe([(.50 * q, 1.74 * q), (.16 * q, 1.80 * q), (.13 * q, 2.4 * q), (.17 * q, 2.62 * q), (.12 * q, 2.72 * q), (.001, 2.74 * q)], 14, tile=tiles[0], wob=0)
    if lies:
        f = math.atan2(1.32 * q, 1. * q)
        m = place((0, 0, 0), 0, f)
        P = np.concatenate([p.reshape(-1, 3) for p in s.p]) @ m[:3, :3].T
        b.take(s, place(np.asarray(at, float) - UP * P[:, 1].min(), turn) @ m)
    else:
        _put(b, s, at, turn)


def blocks(b, at, n=6, a=.034, tiles=('warm', 'wool', 'green', 'warm', 'indigo', 'grey'), seed=0, turn=0.):
    """building blocks: a small tower that somebody began, the rest beside it"""
    r = rng(seed)
    s = Bag(seed + 53)
    y = 0.
    for k in range(n):
        h = a * (1 if r.random() < .6 else .55)
        half = (a / 2 * (1 if r.random() < .7 else 1.6), h / 2, a / 2)
        if k < (n + 1) // 2:
            at_, t = (r.uniform(-.005, .005), y + h / 2, r.uniform(-.004, .004)), r.uniform(-.25, .25)
            y += h
        else:
            q = TAU * (k * .37 + r.uniform(0, .1))
            at_, t = (math.cos(q) * a * 2.1, h / 2, math.sin(q) * a * 1.9), r.uniform(0, 3)
        s.box(at_, half, tiles[(k + seed) % len(tiles)], t, .0035, .0, ends=tiles[(k + seed) % len(tiles)])
    _put(b, s, at, turn)


def ball(b, at, r_=.055, tiles=('leather', 'sack', 'wool', 'sack'), seed=0, turn=0.):
    """sewn from eight pieces of cloth and stuffed, a button on its top"""
    s = Bag(seed + 59)
    n = 8
    v = np.linspace(-.5, .5, 11) * math.pi
    for k in range(n):
        a = np.linspace(k, k + 1, 5) * TAU / n
        fat = 1 - .045 * np.abs(np.linspace(-1, 1, 5)) ** 3          # every piece bulges between its seams
        A, V = np.meshgrid(a, v)
        R = r_ * fat[None] * np.where(abs(V) > 1.4, .96, 1.)
        P = np.stack([np.cos(A) * np.cos(V) * R, np.sin(V) * R * .97, -np.sin(A) * np.cos(V) * R], -1)
        s.grid(P, np.stack([A * r_, V * r_], -1), tiles[k % len(tiles)], s.group())
    s.lathe([(.009, 0), (.010, .002), (.007, .004), (.001, .003)], 12, (0, r_ * .965, 0), 'warm', 0)
    m = place((0, 0, 0), 0, .5, .4)
    b.take(s, place(np.asarray(at, float) + UP * r_ * .965, turn) @ m)


def ring_tower(b, at, r_=.050, n=5, tiles=('wool', 'warm', 'indigo', 'linen', 'green'), seed=0, turn=0.):
    """rings on a stick, from large to small"""
    s = Bag(seed + 61)
    s.lathe([(r_ * 1.12, 0), (r_ * 1.16, .004), (r_ * 1.10, .011), (.007, .012), (.006, .012 + .021 * n + .010), (.013, .012 + .021 * n + .014), (.014, .012 + .021 * n + .024), (.001, .012 + .021 * n + .032)], 20, tile='warm', wob=0)
    for k in range(n):
        q = r_ * (1 - .13 * k)
        c = np.linspace(0, TAU, 9)
        m = (q + .008) / 2
        s.lathe([(m + math.sin(t) * (q - .008) / 2, .012 + .021 * k + .0105 - math.cos(t) * .0104) for t in c], 20, tile=tiles[(k + seed) % len(tiles)], wob=0, at=(rng(seed + k).uniform(-.0012, .0012), 0, 0))
    _put(b, s, at, turn)


def toy_cart(b, at, long=.17, tiles=('warm', 'wool'), seed=0, turn=0., load=True):
    """to be pulled along on a string: four round wheels, a box with a low rail, small stones in it"""
    r = rng(seed)
    s = Bag(seed + 67)
    q = long
    s.plank((-q * .46, q * .20, 0), (q * .46, q * .20, 0), q * .43, q * .055, UP, tiles[0], 1, .002, wob=.01)
    for e in (-1, 1):
        s.plank((-q * .5, q * .285, e * q * .235), (q * .5, q * .285, e * q * .235), q * .22, q * .040, (0, 0, 1), tiles[1], 1, .002, wob=.01, ends=tiles[1])
        s.plank((e * q * .48, q * .285, -q * .215), (e * q * .48, q * .285, q * .215), q * .22, q * .040, (1, 0, 0), tiles[1], 1, .002, wob=.01, ends=tiles[1])
        s.tube([(e * q * .30, q * .14, -q * .31), (e * q * .30, q * .14, q * .31)], q * .024, 8, 'grey')
        for z in (-1, 1):
            s.lathe([(q * .03, -.002), (q * .135, 0), (q * .145, q * .008), (q * .145, q * .042), (q * .135, q * .050), (q * .050, q * .050), (q * .046, q * .066), (.001, q * .070)], 18, (e * q * .30, q * .145, z * q * .262), tiles[0], 0, axis=(0, 0, z))
    if load:
        for k in range(7):
            s.lathe([(.001, 0), (.7, .16), (1., .6), (.72, 1.05), (.001, 1.25)] * np.array([q * .065, q * .075]), 9, ((k % 4 - 1.5) * q * .19 + r.uniform(-.004, .004), q * .228, (k // 4 - .5) * q * .20), 'flag', .12, squash=(1., r.uniform(.8, 1.1)))
    p = s.bend([(q * .5, q * .20, 0), (q * .62, q * .05, .01), (q * .85, .003, q * .16), (q * 1.12, .003, q * .02), (q * 1.32, .003, q * .16)], 5)
    s.tube(p, .0022, 5, 'rope'), s.lathe([(.001, -.012), (.006, -.010), (.007, 0), (.006, .010), (.001, .012)], 10, p[-1] + [0, .004, 0], 'warm', 0, axis=(.4, 0, 1))
    _put(b, s, at, turn)


# ============================================================ sewing things
def wool_ball(b, at, r_=.055, tile='wool', seed=0, turn=0., tail=True, wound=6):
    """wound from one thread: one sees where it went round last"""
    r = rng(seed)
    s = Bag(seed + 71)
    v = np.linspace(-.5, .5, 9) * math.pi
    s.lathe([(math.cos(q) * r_ * .97 + 1e-3, math.sin(q) * r_ * .94) for q in v], 18, (0, 0, 0), tile, .012)
    way = r.normal(size=3)
    for k in range(wound):                                     # bundles of thread, each in its own direction
        n = unit(way + r.normal(size=3) * 1.1)
        x = unit(np.cross(n, [.3, 1., .2]))
        y = np.cross(n, x)
        a = np.linspace(0, TAU * .62, 13) + r.uniform(0, TAU)
        for j in range(4):
            o = (j - 1.5) * r_ * .125
            q = math.sqrt(max(r_ ** 2 - o ** 2, 0)) * (.985 + .008 * k)
            s.tube((x * np.cos(a)[:, None] + y * np.sin(a)[:, None]) * q + n * o, r_ * .058, 5, tile, caps=False, wob=.04)
    b.take(s, place(np.asarray(at, float) + UP * r_ * .98, turn))
    if tail:
        s = Bag(seed + 72)
        a = r.uniform(-.5, .5)
        s.tube(s.bend([(r_ * .75, r_ * .45, 0), (r_ * 1.12, .004, .01), (r_ * 1.7, .003, r_ * a), (r_ * 2.3, .003, -r_ * a * 1.4), (r_ * 2.9, .003, r_ * .1)], 5), r_ * .045, 5, tile)
        _put(b, s, at, turn)


def spool(b, at, r_=.016, h=.045, tile='wool', seed=0, turn=0., lies=False):
    """thread on a turned bobbin"""
    s = Bag(seed + 73)
    s.lathe([(.86 * r_, 0), (r_, .002), (r_, .006), (.62 * r_, .010)], 16, tile='warm', wob=0), s.lathe([(.62 * r_, h - .010), (r_, h - .006), (r_, h - .002), (.86 * r_, h), (.28 * r_, h), (.24 * r_, h - .010), (.001, h - .010)], 16, tile='warm', wob=0)
    y = np.linspace(.008, h - .008, 13)
    s.lathe([(r_ * (.80 + .05 * (k % 2) + .06 * math.sin(math.pi * k / 12)), q) for k, q in enumerate(y)], 16, tile=tile, wob=0)
    if lies:
        b.take(s, place(np.asarray(at, float) + UP * r_, turn) @ place((0, 0, -h / 2), 0, math.pi / 2))
    else:
        _put(b, s, at, turn)


def pincushion(b, at, r_=.045, tile='wool', seed=0, turn=0., pins=7):
    r = rng(seed)
    s = Bag(seed + 79)
    s.lathe([(.55 * r_, 0), (.92 * r_, .12 * r_), (1.02 * r_, .38 * r_), (.90 * r_, .68 * r_), (.55 * r_, .86 * r_), (.12 * r_, .80 * r_), (.001, .76 * r_)], 24, tile=tile, wob=0)
    s.lathe([(.12 * r_, .80 * r_), (.12 * r_, .84 * r_), (.001, .87 * r_)], 10, tile='warm', wob=0)
    for k in range(pins):
        a, q = r.uniform(0, TAU), r.uniform(.3, .75) * r_
        p = v3(math.cos(a) * q, r_ * (.90 - .35 * (q / r_) ** 2), math.sin(a) * q)
        d = unit(v3(math.cos(a) * .5, 1, math.sin(a) * .5) + r.normal(size=3) * .15)
        s.tube([p - d * .006, p + d * .016], .0007, 4, 'iron'), s.lathe([(.001, -.0024), (.0024, 0), (.001, .0024)], 8, p + d * .017, ('glaze', 'wool', 'horn')[k % 3], 0)
    _put(b, s, at, turn)


def scissors(b, at, long=.17, seed=0, turn=0.):
    """shut, as they lie on a table: two blades one on the other, two round grips"""
    s = Bag(seed + 83)
    q = long
    for e in (-1, 1):
        y = .003 + (.0022 if e > 0 else 0)
        out = np.array([(-.004 * e, -q * .02), (.0085 * e, 0), (.0075 * e, q * .25), (.001 * e, q * .56), (-.002 * e, q * .56), (-.003 * e, q * .2)])
        s.slab(out, y - .0011, y + .0011, 'iron', 'iron', .0005, bottom=True)
        s.tube(s.bend([(.003 * e, y, .0), (.006 * e, y, -q * .10), (.012 * e, y, -q * .17)], 3), .0034, 7, 'iron')
        t = np.linspace(0, TAU, 17)[:-1]
        s.ring(np.stack([e * (.0215 + np.cos(t) * .0155), 0 * t + .0036, -q * .285 + np.sin(t) * q * .125], 1), .0034, 7, 'iron')
    s.lathe([(.0050, .0045), (.0050, .0076), (.001, .0086)], 12, tile='copper', wob=0)
    _put(b, s, at, turn)


def knitting(b, at, tile='wool', seed=0, turn=0., wide=.13, long=.17, ball_=True):
    """a piece on its needle, the second one beside it, the thread goes to its ball"""
    r = rng(seed)
    s = Bag(seed + 89)
    n = 21
    X, Z = np.meshgrid(np.linspace(-.5, .5, n), np.linspace(1, 0, 9))
    y = .0045 + .0022 * (np.arange(n) % 2)[None] + .006 * step(.1, .5, SOFT(np.stack([X * wide + seed, 0 * X, Z * long], -1), .07))
    P = np.stack([X * wide * (1 + .05 * np.sin(Z * 7 + seed)), y, Z * long + .003 * np.sin(X * 30) * (Z > .95)], -1)
    cloth(s, P, tile, .0035)
    for k in range(n // 2 + 1):                                 # its stitches round the needle
        t = np.linspace(0, TAU, 8)[:-1]
        x = wide * (k / (n // 2) - .5) * .96
        s.ring(np.stack([0 * t + x, .0075 + np.cos(t) * .0052, np.sin(t) * .0052 - .003], 1), .0018, 4, tile)
    for z, y, x in ((-.003, .0075, .012), (-.024, .0032, -.02)):
        s.tube([(x - .13, y, z), (x + .12, y, z - .002)], [.0031, .0031], 8, 'warm'), s.tube([(x + .12, y, z - .002), (x + .142, y, z - .0022)], [.0031, .0006], 8, 'warm')
        s.lathe([(.001, -.004), (.0062, -.002), (.0062, .003), (.001, .005)], 10, (x - .132, y, z), 'warm', 0, axis=(1, 0, 0))
    if ball_:
        c = v3(wide * .5 + .115, 0, .05)
        s.tube(s.bend([(wide * .47, .006, -.002), (wide * .5 + .03, .003, .02), (wide * .5 + .05, .003, .055), (c[0] - .035, .012, c[2] + .015)], 5), .0022, 5, tile)
        wool_ball(s, c, .046, tile, seed, 0., False)
    _put(b, s, at, turn)


def sewing_box(b, at, size=(.30, .10, .20), seed=0, turn=0., tile='warm', threads=('wool', 'indigo', 'linen', 'moss', 'sack'), lid=True):
    """open: thread on bobbins in a row, a pincushion, scissors, buttons. Its lid lies beside it, leaning on it"""
    r = rng(seed)
    s = Bag(seed + 97)
    w, h, d = size
    t = .009
    s.box((0, t / 2, 0), (w / 2, t / 2, d / 2), tile, 0, .001, .0)
    for e in (-1, 1):
        s.plank((-w / 2, h / 2 + t / 2, e * (d / 2 - t / 2)), (w / 2, h / 2 + t / 2, e * (d / 2 - t / 2)), h - t, t, (0, 0, 1), tile, 1, .0018, wob=0)
        s.plank((e * (w / 2 - t / 2), h / 2 + t / 2, -d / 2 + t), (e * (w / 2 - t / 2), h / 2 + t / 2, d / 2 - t), h - t, t, (1, 0, 0), tile, 1, .0018, wob=0)
    s.plank((w * .10, h * .42, -d / 2 + t), (w * .10, h * .42, d / 2 - t), h * .66, .006, (1, 0, 0), tile, 1, .001, wob=0)
    n = 4
    for k in range(n * 2):
        if k != 5:                                             # one is in use
            spool(s, (-w * .5 + .032 + (w * .56 - .03) * (k % n) / n, t, -d * .20 + d * .40 * (k // n)), .0165, r.uniform(.044, .054), threads[(k * 2 + seed) % len(threads)], seed + k)
    pincushion(s, (w * .30, t + .018, -d * .17), .038, threads[0], seed), s.box((w * .30, t + .009, 0), (w * .175, .009, d * .42), tile, 0, .001, 0)
    for k in range(9):
        x, z, q = w * .30 + r.uniform(-.035, .035), d * .22 + r.uniform(-.026, .026), r.uniform(.005, .008)
        s.lathe([(q, 0), (q * 1.05, .0014), (q * .8, .0026), (q * .5, .0018), (.001, .0018)], 12, (x, t + .018 + .0014 * (k % 3), z), ('horn', 'copper', 'warm')[k % 3], 0, axis=unit(v3(r.uniform(-.2, .2), 1, r.uniform(-.2, .2))))
    if lid:
        f = 1.12
        m = place((0, .004, d / 2 + math.cos(f) * d / 2 + .012), 0, 0) @ place((0, math.sin(f) * d / 2, 0), 0, f)
        o = Bag(4)
        o.box((0, 0, 0), (w / 2 + .004, .005, d / 2 + .004), tile, 0, .002, 0), o.lathe([(.006, .004), (.005, .010), (.011, .015), (.011, .021), (.001, .024)], 14, tile='copper', wob=0)
        s.take(o, m)
    _put(b, s, at, turn)


# ============================================================ plants in pots
def blade(b, at, to, up, long, wide, tile='leaf', bow=.25, seg=3, edge=0., fold=.22):
    """one leaf with a rib, a bend and two sides. edge: how toothed"""
    at, d = np.asarray(at, float), unit(to)
    side = np.cross(d, up)
    side = unit(side) if np.linalg.norm(side) > 1e-3 else v3(1, 0, 0)
    n = np.cross(side, d)
    f = np.linspace(0, 1, seg + 1)
    w = wide / 2 * np.sin(np.clip(f * .93 + .07, 0, 1) ** .75 * math.pi) ** .8
    w[-1] = wide * .02
    mid = at + d * (f * long)[:, None] + n * (long * bow * (f - f * f * 1.6))[:, None]
    P = np.stack([mid - side * w[:, None] * (1 + edge * (np.arange(seg + 1) % 2)[:, None]) + n * (w * fold)[:, None], mid, mid + side * w[:, None] * (1 + edge * (np.arange(seg + 1) % 2)[:, None]) + n * (w * fold)[:, None]], 1)
    U = np.stack([np.repeat(np.array([.02, .12, .22])[None], seg + 1, 0), np.repeat(f[:, None] * .24, 3, 1)], -1)
    b.grid(P, U, tile, b.group()), b.grid(P - n * .0008, U, tile, b.group(), flip=True)


def pot(b, at, r_=.07, h=None, tile='clay', seed=0, saucer=True, soil='mud'):
    """a flower pot with a thick rim, earth in it, on its saucer. Returns the height of the earth"""
    r = rng(seed)
    h = h or r_ * r.uniform(1.65, 1.95)
    s = Bag(seed + 101)
    y0 = .008 if saucer else 0.
    if saucer:
        s.lathe([(.70 * r_, 0), (.98 * r_, .004), (1.10 * r_, .018), (1.05 * r_, .019), (.93 * r_, .008), (.001, .007)], 20, tile=tile, wob=.004)
    s.lathe([(.66 * r_, y0), (.70 * r_, y0 + .004), (.88 * r_, y0 + h * .74), (1.0 * r_, y0 + h * .76), (1.03 * r_, y0 + h * .80), (1.02 * r_, y0 + h * .97), (.97 * r_, y0 + h), (.88 * r_, y0 + h * .98), (.84 * r_, y0 + h * .80)], 20, tile=tile, wob=.005)
    s.heap((0, y0 + h * .80, 0), r_ * .87, r_ * .87, r_ * .10, soil, seed, 16, 3, r_ * .05)
    _put(b, s, at)
    return y0 + h * .86


def plant(b, at, r_=.07, kind='sage', seed=0, turn=0., tile='clay', green='leaf', bloom='wool', size=1., saucer=True):
    """a plant in its pot, r_: the pot's radius. size: how far it has grown"""
    r = rng(seed)
    at = np.asarray(at, float)
    y = pot(b, at, r_, None, tile, seed, saucer)
    s = Bag(seed + 103)
    q = r_ / .07 * size
    o = v3(0, y, 0)
    ang = lambda k: 2.4 * k + r.uniform(-.3, .3)
    if kind in ('sage', 'basil', 'flowers'):
        n = dict(sage=9, basil=6, flowers=7)[kind]
        for k in range(n):
            a = ang(k)
            lean = .15 + .55 * math.sqrt(k / n)
            d = unit(v3(math.cos(a) * lean, 1, math.sin(a) * lean))
            h = q * r.uniform(.11, .15) * (1.25 - .35 * k / n)
            root = o + v3(math.cos(a), 0, math.sin(a)) * r_ * .25 * k / n
            line = s.bend([root, root + d * h * .5 + UP * h * .05, root + d * h], 3)
            s.tube(line, np.linspace(.0030, .0016, len(line)) * q, 5, green)
            pairs = 4 if kind != 'flowers' else 3
            for j in range(pairs):                             # leaves in pairs, each pair turned against the one below it
                f = .35 + .62 * j / (pairs - 1)
                c = line[0] + (line[-1] - line[0]) * f
                big = q * (dict(sage=.058, basil=.052, flowers=.062)[kind]) * (1.12 - .45 * f) * r.uniform(.85, 1.15)
                for e in (0, math.pi):
                    t = a + e + j * 1.57 + r.uniform(-.25, .25)
                    l = unit(v3(math.cos(t), r.uniform(.15, .6), math.sin(t)))
                    blade(s, c, l, UP, big, big * dict(sage=.42, basil=.68, flowers=.86)[kind], green, .18, 4, .10 if kind == 'flowers' else 0.)
            if kind == 'flowers':                              # a head of blossoms on its own stalk
                top_ = line[-1] + d * q * .05
                s.tube([line[-1], top_], .0016 * q, 5, green)
                for j in range(7):
                    t = 2.4 * j
                    c = top_ + (v3(math.cos(t), 0, math.sin(t)) * .017 * math.sqrt(j / 7) + UP * .010 * (1 - j / 7)) * q
                    f_ = unit(v3(math.cos(t) * j / 9, 1, math.sin(t) * j / 9))
                    x = unit(np.cross(f_, [.3, .1, 1]))
                    z = np.cross(x, f_)
                    for i in range(5):
                        w_ = TAU * i / 5
                        blade(s, c, x * math.cos(w_) + z * math.sin(w_) + f_ * .35, f_, .0135 * q, .0125 * q, bloom, .1, 2)
                    s.lathe([(.0022 * q, 0), (.0022 * q, .0025 * q), (.0006, .0035 * q)], 6, c, 'horn', 0, axis=f_)
    elif kind == 'rosemary':
        for k in range(10):
            a = ang(k)
            lean = .08 + .42 * k / 10
            d = unit(v3(math.cos(a) * lean, 1, math.sin(a) * lean))
            h = q * r.uniform(.15, .23)
            root = o + v3(math.cos(a), 0, math.sin(a)) * r_ * .35 * k / 10
            line = s.bend([root, root + d * h * .55, root + d * h + v3(math.cos(a), .3, math.sin(a)) * h * .10], 4)
            s.tube(line, np.linspace(.0030, .0013, len(line)) * q, 5, 'bark')
            for j in range(24):
                f = .12 + .88 * j / 23
                i = f * (len(line) - 1)
                c = line[int(i)] + (line[min(int(i) + 1, len(line) - 1)] - line[int(i)]) * (i % 1)
                t = 2.4 * j
                x = unit(np.cross(d, [1, .2, 0]))
                blade(s, c, x * math.cos(t) + np.cross(x, d) * math.sin(t) + d * .8, d, .030 * q * (1.1 - .4 * f), .0078 * q, green, .1, 2, fold=.5)
    elif kind == 'chives':
        for k in range(38):
            a, f = ang(k), math.sqrt(k / 38)
            root = o + v3(math.cos(a), 0, math.sin(a)) * r_ * .45 * f
            h = q * r.uniform(.15, .24) * (1 - .15 * f)
            d = v3(math.cos(a), 0, math.sin(a)) * h * r.uniform(.12, .5) * f
            line = s.bend([root, root + d * .25 + UP * h * .55, root + d + UP * h * (1 - .25 * f)], 3)
            s.tube(line, np.linspace(.0028, .0016, len(line)) * q, 5, green)
            if k % 13 == 6:
                for j in range(12):
                    v = unit(r.normal(size=3) + UP * .4)
                    blade(s, line[-1], v, UP if abs(v[1]) < .9 else [1, 0, 0], .013 * q, .005 * q, bloom, .1, 2)
    elif kind == 'ivy':
        for k in range(6):
            a = TAU * k / 6 + r.uniform(-.3, .3)
            c_ = v3(math.cos(a), 0, math.sin(a))
            h = q * r.uniform(.10, .30)
            line = s.bend([o, o + c_ * r_ * .7 + UP * .035 * q, o + c_ * r_ * 1.18 + UP * .012 * q, o + c_ * r_ * 1.30 - UP * h * .5, o + c_ * r_ * 1.22 - UP * h], 5)
            line[:, 1] = np.maximum(line[:, 1], .006)
            s.tube(line, np.linspace(.0026, .0012, len(line)) * q, 5, green)
            for j in range(2, len(line), 1):
                t = a + (1.2 if j % 2 else -1.2)
                big = q * .046 * (1.1 - .5 * j / len(line)) * r.uniform(.85, 1.15)
                blade(s, line[j], v3(math.cos(t), r.uniform(-.1, .35), math.sin(t)), unit(c_ + UP * .6), big, big * .92, green, .15, 3, .22)
    elif kind == 'seedlings':
        for k in range(7):
            a, f = ang(k), math.sqrt((k + .3) / 7)
            root = o + v3(math.cos(a), 0, math.sin(a)) * r_ * .62 * f
            h = q * r.uniform(.035, .06)
            s.tube([root, root + UP * h + v3(.003, 0, .002)], [.0018 * q, .0013 * q], 5, green)
            for e in (0, math.pi):
                blade(s, root + UP * h, v3(math.cos(a + e), .35, math.sin(a + e)), UP, .022 * q, .014 * q, green, .15, 2)
    _put(b, s, at, turn)

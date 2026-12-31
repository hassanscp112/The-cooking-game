"""What only the washer's house has: laid stones one by one, split wood, boards sawn to a round, toothed wheels, hanks of wool, lavender. For room_washer.py"""
import math

import numpy as np

import washer_tiles
from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3

PLAIN = False                                                   # for a weak phone, see plainer.py


def masonry(b, f, L, H, courses, long=.34, seed=0, tiles=('slab', 'flag'), proud=.018, joint=.034, gaps=(), mortar='mud', ends=(False, False), n=5):
    """a wall of single stones. f(s, y, d) -> where the place s along it, y up and d out of it is in the room. gaps: (from, to) of s where there is no wall"""
    r = np.random.default_rng(400 + seed)
    hs = r.uniform(.8, 1.2, courses)
    ys = np.concatenate([[0], np.cumsum(hs)]) / hs.sum() * H
    runs, s = [], 0.
    for a, c in sorted(gaps) + [(L, L)]:
        if a - s > .06:
            runs.append((s, a))
        s = c
    w = np.array([0, .13, .5, .87, 1.]) if n == 5 else np.array([0, .22, .78, 1.])
    m = len(w)
    lift = np.array([-1, .55, 1, .55, -1]) if n == 5 else np.array([-1, .8, .8, -1])
    tri = 0
    for lo, hi in runs:
        x = np.linspace(lo, hi, max(2, int((hi - lo) / .5) + 2))
        if PLAIN:                                               # the stones are only painted
            b.grid(f(np.repeat(x[None], 2, 0), np.repeat(np.array([[-.05], [H - .01]]), len(x), 1), np.full((2, len(x)), .004)), np.stack(np.meshgrid(x, [.05, -H]), -1), 'fieldstone', b.group())
            continue
        P = f(np.repeat(x[None], 2, 0), np.repeat(np.array([[-.05], [H - .01]]), len(x), 1), np.full((2, len(x)), -joint * .62))
        b.grid(P, np.stack(np.meshgrid(x, [.05, -H]), -1), mortar, b.group())
        for k in range(courses):
            cut = [lo]
            while hi - cut[-1] > long * 1.5:
                cut.append(cut[-1] + long * r.uniform(.62, 1.38))
            if hi - cut[-1] < long * .35 and len(cut) > 1:
                cut.pop()
            cut.append(hi)
            for a, c in zip(cut[:-1], cut[1:]):
                g = .006
                S, Y = np.meshgrid(a + g + (c - a - 2 * g) * w, ys[k] + g + (ys[k + 1] - ys[k] - 2 * g) * w)
                e = np.minimum(lift[None], lift[:, None])
                q = Bag.__new__(Bag)
                D = np.where(e < 0, -joint, proud * r.uniform(-.2, 1.) * .8 + .008 * e + .006 * r.normal(size=e.shape))
                mid = (e > 0)
                S = S + np.where(mid, 0, 0) + .012 * SOFT(np.stack([S, Y, 0 * S + seed + 3.1], -1), .22) * (e > -1) + .012 * SOFT(np.stack([S, Y, 0 * S + seed + 9.1], -1), .3) * ((S > lo + .03) & (S < hi - .03))
                Y = Y + .014 * SOFT(np.stack([S, Y, 0 * S + seed + 5.7], -1), .3) * (0 < Y) * (k + (Y > ys[k] + .02) > 0) * (Y < H - .02)
                c_ = [0, 0, m - 1, m - 1], [0, m - 1, 0, m - 1]             # corners are rounder than sides
                for i, j in zip(*c_):
                    S[i, j] += (1 if j == 0 else -1) * min(.018, (c - a) * .12)
                    Y[i, j] += (1 if i == 0 else -1) * min(.014, (ys[k + 1] - ys[k]) * .12)
                U = np.stack([S, -Y], -1) + r.random(2) * 2
                if r.random() < .5:
                    U = U[..., ::-1]
                b.grid(f(S, Y, D), U, tiles[int(r.integers(len(tiles)))], b.group())
    return ys


def straight(o, dx, out=0.):
    """f for `masonry`: along a wall that begins at o and runs along dx, as one looks at it"""
    o, dx = np.asarray(o, float), unit(dx)
    n = np.cross(dx, UP)
    return lambda s, y, d: o + s[..., None] * dx + y[..., None] * UP + (d + out)[..., None] * n


def round_wall(c, R, a0):
    """f for `masonry`: once round c, seen from outside; s runs in metres, a0: where it begins"""
    c = np.asarray(c, float)

    def f(s, y, d):
        a = a0 + s / R
        return c + np.stack([np.cos(a) * (R + d), y, -np.sin(a) * (R + d)], -1)
    return f


def cut_board(b, pts, thick, m, tile='warm', bev=.006, across=True):
    """a board sawn to an outline: pts (n, 2) in its own x and z, m: 4 x 4, its upper face looks along m's y. across: its grain runs along x"""
    q = Bag(int(b.r.integers(1e9)))
    end = {'wood': 'end', 'warm': 'end', 'grey': 'grey', 'dark': 'dark'}.get(tile, tile)
    q.slab(pts, -thick / 2, thick / 2, tile, end if tile in ('warm',) else tile, bev, turn_uv=math.pi / 2 if across else 0., bottom=True)
    b.take(q, m)


def frame(at, x, y):
    """4 x 4: its own x along x, its own y along y"""
    x, y = unit(x), unit(y)
    m = np.eye(4)
    m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = x, y, np.cross(x, y), at
    return m


def disc_of_boards(b, at, axis, up, R, boards, thick, tile='warm', half=False, bev=.006, arc=6):
    """a round lid, a wheel's side or the end of a half round tub (half: only what lies below), sawn from boards that lie side by side along `up`"""
    lo, hi = -R, (0. if half else R)
    r = b.r
    w = r.uniform(.85, 1.15, boards)
    cut = lo + np.concatenate([[0], np.cumsum(w)]) / w.sum() * (hi - lo)
    x = np.cross(unit(up), unit(axis))
    for a, c in zip(cut[:-1], cut[1:]):
        a, c = a + .0015, c - .0015
        ys = np.linspace(a, c, arc)
        xs = np.sqrt(np.maximum(R * R - ys ** 2, 0))
        right = np.stack([xs, -ys], 1)
        left = np.stack([-xs, -ys], 1)[::-1]
        p = np.concatenate([right, left])
        keep = np.linalg.norm(p - np.roll(p, 1, 0), axis=1) > 1e-3
        # own x: across, own y: the axis, own z: down
        cut_board(b, p[keep], thick * r.uniform(.94, 1.04), frame(at, x, axis), tile if r.random() < .8 else 'wood', bev)


def rivet(b, at, out, r=.010, tile='iron', n=7):
    b.lathe([(r, 0), (r * .72, r * .52), (.001, r * .72)], n, at, tile, .02, axis=out)


def rolled(rad, z, w, th):
    """the section of an iron hoop w wide on something round of radius rad, for lathe, with broken edges"""
    return [(rad, z - w / 2), (rad + th * .75, z - w / 2 + .001), (rad + th, z - w / 2 + .004), (rad + th, z + w / 2 - .004), (rad + th * .75, z + w / 2 - .001), (rad, z + w / 2)]


def log(b, a, d, l, r0, kind, turn, seed=0):
    """firewood from a along d. kind: 'round', 'half' or 'quarter'. Bark outside, pale wood where the axe went through"""
    r = np.random.default_rng(seed)
    d = unit(d)
    x = unit(np.cross(d, UP))
    y = np.cross(x, d)
    if kind == 'round':
        an = np.linspace(0, TAU, 15)[:-1]
        p = np.stack([np.cos(an), np.sin(an)], 1) * (r0 * (1 + .07 * np.sin(an * 2 + seed) + .035 * r.normal(size=14)))[:, None]
        bark = np.ones(14, bool)
    else:
        w = math.pi if kind == 'half' else math.pi * .55
        n = 9 if kind == 'half' else 6
        R = r0 * (1.22 if kind == 'half' else 1.62)
        an = np.linspace(-w / 2, w / 2, n)
        p = np.stack([np.cos(an), np.sin(an)], 1) * (R * (1 + .03 * r.normal(size=n)))[:, None]
        p = np.concatenate([p, [[.012 * r.normal(), .012 * r.normal()]]] if kind == 'quarter' else [p])
        p = p - (p.min(0) + p.max(0)) / 2
        bark = np.arange(len(p)) < n - 1
    c, s = math.cos(turn), math.sin(turn)
    p = p @ np.array([[c, s], [-s, c]])
    if PLAIN:
        k = np.arange(0, len(p), 3) if kind == 'round' else np.unique([0, n // 2, *range(n - 1, len(p))])
        p, bark = p[k], bark[k] if kind == 'round' else np.arange(len(k)) < 2
    n = len(p)
    many = 2 if PLAIN else 5
    bend = r.normal(size=(many, 2)) * r0 * .05
    ts = np.linspace(0, 1, many)
    rows = np.array([np.asarray(a, float) + d * l * t + ((p * (1 + .03 * r.normal(size=(n, 1)) * (kind != 'x'))) + k) @ np.stack([x, y]) for t, k in zip(ts, bend)])
    rows[0] += d * r.normal(size=(n, 1)) * .004
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(p, -1, 0) - p, axis=1))])
    P = np.concatenate([rows, rows[:, :1]], 1)
    U = np.stack(np.meshgrid(per, ts * l), -1) + r.random(2) * 2
    g = b.group()
    for j in range(n):
        b.grid(P[:, j:j + 2], U[:, j:j + 2], 'bark' if bark[j] else 'end', g if bark[j] else b.group(), flip=True)
    for q, fl in ((rows[0], False), (rows[-1], True)):
        i = np.array([(n, j, (j + 1) % n) for j in range(n)])
        q = np.concatenate([q, q.mean(0)[None]])
        uv = np.concatenate([p, p.mean(0)[None]]) * 1.6 + r.random(2)
        b.tris(q[i[:, ::-1] if fl else i], uv[i[:, ::-1] if fl else i], 'end')


def stacked(z0, z1, high, seed=0, lo=.042, hi=.078):
    """round things thrown on a pile between two walls: [(z, y, r)], each lies on the floor or on two others"""
    r = np.random.default_rng(seed)
    out = []
    for _ in range(400):
        q = r.uniform(lo, hi)
        best = None
        spots = [(z, q) for z in np.linspace(z0 + q, z1 - q, 40)]
        for i, (a, b, c) in enumerate(out):
            for d, e, g in out[i + 1:]:
                D = math.hypot(d - a, e - b)
                R0, R1 = c + q, g + q
                if D > R0 + R1 or D < 1e-6:
                    continue
                t = (R0 * R0 - R1 * R1 + D * D) / (2 * D)
                h2 = R0 * R0 - t * t
                if h2 < 0:
                    continue
                h = math.sqrt(h2)
                for s in (-1, 1):
                    z, y = a + (d - a) * t / D - s * (e - b) * h / D, b + (e - b) * t / D + s * (d - a) * h / D
                    if min(a, d) <= z <= max(a, d) and y > max(min(b, e), q):
                        spots.append((z, y))
            for z in (z0 + q, z1 - q):                              # against the end
                dz = abs(z - a)
                if dz < c + q:
                    spots.append((z, b + math.sqrt((c + q) ** 2 - dz * dz)))
        for z, y in spots:
            if z0 + q - 1e-6 <= z <= z1 - q + 1e-6 and all(math.hypot(z - a, y - b) > c + q - .0015 for a, b, c in out):
                if best is None or y < best[1]:
                    best = (z, y, q)
        if best is None or best[1] + q > high:
            break
        out.append(best)
    return out


def gear(b, at, axis, r, teeth, w, tile='iron', turn=0., spokes=5):
    """a cast wheel with teeth, a hub, and holes between its spokes"""
    if PLAIN:
        return b.lathe([(.001, -w / 2), (r * .94, -w / 2), (r * .94, w / 2), (.001, w / 2)], 10, at, tile, 0, 0, axis=axis)
    an = np.linspace(0, TAU, teeth, endpoint=False)
    s = TAU / teeth
    pts = np.concatenate([np.stack([np.cos(a + s * k) * q, np.sin(a + s * k) * q], 0)[None] for a in an for k, q in ((-.30, r * .87), (-.14, r), (.14, r), (.30, r * .87))])
    q = Bag(5)
    n = len(pts)
    for sg in (-1, 1):
        inner = pts * .985
        ring = lambda p, y: np.stack([p[:, 0], np.full(len(p), y), p[:, 1]], 1)
        hole = np.stack([np.cos(np.linspace(0, TAU, n, endpoint=False) - s * .30) * r * .68, np.sin(np.linspace(0, TAU, n, endpoint=False) - s * .30) * r * .68], 1)
        A = np.array([ring(inner, sg * w / 2), ring(hole, sg * w / 2), ring(hole, 0)])
        A = np.concatenate([A, A[:, :1]], 1)
        q.grid(A[:2], np.stack([A[:2, :, 0], A[:2, :, 2]], -1), tile, 0, flip=sg > 0), q.grid(A[1:], np.stack([A[1:, :, 0], A[1:, :, 2] + .02], -1), tile, 0, flip=sg > 0)
    B = np.array([np.stack([pts[:, 0], np.full(n, y), pts[:, 1]], 1) for y in (-w / 2, w / 2)])
    B = np.concatenate([B, B[:, :1]], 1)
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(pts, -1, 0) - pts, axis=1))])
    q.grid(B, np.stack(np.meshgrid(per, [0, w]), -1), tile, 0, flip=True)
    for k in range(spokes):
        a = TAU * k / spokes + .3
        o = v3(math.cos(a), 0, math.sin(a))
        q.plank(o * r * .15, o * r * .72, w * .8, w * .55, UP, tile, 1, .002, taper=.8)
    q.lathe([(.001, -w * .9), (r * .20, -w * .9), (r * .22, -w * .8), (r * .22, w * .8), (r * .20, w * .9), (.001, w * .9)], 14, (0, 0, 0), tile, 0, 0)
    m = frame(at, unit(np.cross(axis, UP) if abs(unit(axis) @ UP) < .9 else v3(1, 0, 0)), axis)
    t = place((0, 0, 0), turn)
    b.take(q, m @ t)


def hank(C, at, long, tile, seed=0, strands=11, wide=.085):
    """wool to be dyed, wound to a loop and hung over the pole, thread by thread; tied once with its own thread. at: on top of the pole"""
    if PLAIN:
        return PLAIN_HANK(C, at, long, tile)
    r = np.random.default_rng(seed)
    at = np.asarray(at, float)
    t = np.linspace(0, TAU, 21)[:-1]
    tw = r.uniform(-.5, .5)
    for k in range(strands):
        u = (k + .5) / strands * 2 - 1
        lay = r.uniform(.0, 1.)
        l = long * r.uniform(.955, 1.03) - .02 * lay
        y = np.cos(t)
        z = np.sin(t)
        deep = .030 + .012 * lay + .016 * np.exp(-((y + .55) / .5) ** 2)
        x = u * wide * (.50 + .10 * y - .14 * np.exp(-((y - .35) / .22) ** 2)) + r.normal(size=20) * .0022
        yy = -l / 2 + y * l / 2
        zz = np.sign(z) * np.abs(z) ** .55 * deep + r.normal(size=20) * .002
        a = tw * np.clip(-yy / long, 0, 1) * 1.2                      # it has turned a little while it hung
        X, Z = x * np.cos(a) - zz * np.sin(a), x * np.sin(a) + zz * np.cos(a)
        C.ring(np.stack([X, yy + .010, Z], -1) + at, r.uniform(.0085, .0115), 5, tile)
    q = np.linspace(0, TAU, 13)[:-1]
    y = -long * .32
    C.ring(np.stack([np.cos(q) * wide * .43, y + .004 * np.sin(q * 2), np.sin(q) * .043], -1) + at, .006, 5, 'undyed')


def lavender(b, at, d, long=.34, many=26, seed=0, spread=.10, tie=.42):
    """a bunch: at: the end of its stalks, d: where its heads look. Each stalk by itself, a string round them"""
    r = np.random.default_rng(seed)
    d = unit(d)
    x = unit(np.cross(d, v3(.3, .2, .9)))
    y = np.cross(d, x)
    at = np.asarray(at, float)
    for k in range(many):
        a, q = r.uniform(0, TAU), math.sqrt(r.random())
        o = (x * math.cos(a) + y * math.sin(a)) * q
        l = long * r.uniform(.86, 1.08)
        p = [at + o * .020, at + o * .011 + d * l * tie, at + o * spread * .5 + d * l * .74, at + o * spread + d * l]
        b.tube(p[:3], [.0022, .0020, .0018], 4, 'leaf', caps=False)
        h = p[3] - p[2]
        b.tube([p[2], p[2] + h * .25, p[2] + h * .5, p[2] + h * .8, p[3]], np.array([.0035, .0085, .0072, .0080, .0015]) * r.uniform(.9, 1.15), 6, 'lavender', caps=False, wob=.12)
    t = np.linspace(0, TAU, 11)[:-1]
    for k in (-1, 1):
        b.ring(at + d * (long * tie + .005 * k) + (np.cos(t)[:, None] * x + np.sin(t)[:, None] * y) * .0165, .0032, 5, 'rope')
    return at


def tag(b, at, seed=0, colour=None):
    """a little board on a string, with a mark burnt in: whose it is. at: where the string is tied, it hangs in front and looks to +z"""
    r = np.random.default_rng(seed)
    q = Bag(seed + 5)
    w, h = r.uniform(.030, .040), r.uniform(.052, .066)
    y = -.055
    q.slab([(-w / 2, -h / 2 + .012), (-w / 2 + .012, -h / 2), (w / 2 - .012, -h / 2), (w / 2, -h / 2 + .012), (w / 2, h / 2), (-w / 2, h / 2)], -.003, .003, 'warm', bev=.0015, bottom=True)
    k = seed % 4
    for j in range(1 + k):                                          # one to four strokes, side by side
        q.quads([[((j - k / 2) * .007 - .0015, .0034, .018), ((j - k / 2) * .007 + .0015, .0034, .018), ((j - k / 2) * .007 + .0015, .0034, -.004), ((j - k / 2) * .007 - .0015, .0034, -.004)]], [[(0, 0), (.01, 0), (.01, .03), (0, .03)]], colour or 'coal')
    b.take(q, place(np.asarray(at, float) + v3(0, y, .006), 0, math.pi / 2, 0) @ np.eye(4))
    a = np.asarray(at, float)
    b.tube([a, a + v3(.001, -.014, .007), a + v3(0, y + h / 2 - .010, .010)], .0016, 4, 'rope', caps=False)

"""What people have built in the marsh, all of it from reeds: the great hall, small houses, bridges, boats, lanterns, a tunnel of bent reeds.
Everything wears one paint (`woven`), so a whole house costs one or two calls to draw. Corner colour: how open it lies (r), which tile (g, whole number),
which tint and how light (b, 16 of each), how high over the ground (a, 0 to 1 is 0 to 12 m)."""
import numpy as np

from landkit import NEAR, N, at, step, unit

MUD, SEDGE, CRACK, SAND, DRY, BED, TAR, WOOD, ROPE, HIDE, THATCH, BUNDLE, MAT, LITTER, STACKED, TOPS, TRODDEN, PALM = range(18)
GLOW, EMBER = 240, 241
PLAIN, PALE, OLD, RED, BLUE, OCHRE, OLIVE, BLACK, CREAM, GREY, CLAY = range(11)      # tints, the colours stand in woven.gdshader
TALL = 12.
g = np.random.default_rng(77)


# ------------------------------------------------------------ a heap of shapes
class Heap:
    def __init__(self):
        self.p, self.cards = [], []

    def add(self, v, n, uv, t, tile, tint=PLAIN, light=.5, open_=1.):
        k = len(v)
        c = np.zeros((k, 4))
        c[:, 0] = open_
        c[:, 1] = tile / 255
        c[:, 2] = (tint * 16 + np.clip(np.round(np.asarray(light) * 15), 0, 15)) / 255
        self.p.append((np.asarray(v, float), np.asarray(n, float), np.asarray(t, int), c, np.asarray(uv, float)))
        return self

    def card(self, foot, across, up, box, face, col=(1, 0, 0, 1), top=(1, 1, 1, 1), foot_wide=1.):
        foot, across, up = (np.asarray(x, float) for x in (foot, across, up))
        l, t, r, b = box
        v = np.array([foot - across * foot_wide, foot + across * foot_wide, foot + across + up, foot - across + up])
        self.cards.append((v, np.tile(unit(np.asarray(face, float)), (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), np.array([col, col, top, top], float), np.array([[l, b], [r, b], [r, t], [l, t]])))

    def put(self, other, m=np.eye(3), to=(0, 0, 0)):
        for name in ('p', 'cards'):
            for v, n, t, c, uv in getattr(other, name):
                getattr(self, name).append((v @ m.T + to, n @ m.T, t, c, uv))
        return self

    def got(self, up=None, cards=False):
        """v, n, t, c, uv; up: how high over the ground each corner is (else its own y)"""
        them = self.cards if cards else self.p
        k, out = 0, [[], [], [], [], []]
        for one in them:
            for o, x in zip(out, one):
                o.append(x + k if x is one[2] else x)
            k += len(one[0])
        v, n, t, c, uv = (np.concatenate(o) for o in out)
        if not cards:
            h = v[:, 1] if up is None else up(v)
            c = c.copy()
            c[:, 3] = np.clip(h / TALL, 0, 1)
        return v, n, t, c, uv


def turn(yaw):
    """its own +x goes to (cos, -sin) as Godot turns things"""
    c, s = np.cos(yaw), np.sin(yaw)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def even(line, gap=None, many=None):
    line = np.asarray(line, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    k = many or max(int(round(s[-1] / gap)) + 1, 2)
    w = np.linspace(0, s[-1], k)
    return np.stack([np.interp(w, s, line[:, i]) for i in range(3)], 1)


def tube(h, line, thick, sides, tile, tint=PLAIN, light=.5, open_=1., side=None, caps=False, flat=1., wrap=None):
    """a round thing along a line. side: which way its first corner looks; flat: how much thinner it is across that"""
    line = np.asarray(line, float)
    k = len(line)
    thick = np.broadcast_to(thick, k)
    d = unit(np.gradient(line, axis=0))
    ref = np.asarray([.31, .17, .93] if side is None else side, float)
    s = unit(np.broadcast_to(ref, d.shape) - (d * ref).sum(1, keepdims=True) * d)
    r = np.cross(d, s)
    a = np.arange(sides + 1) / sides * 2 * np.pi
    o = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * r[:, None] * flat
    v = (line[:, None] + o * thick[:, None, None]).reshape(-1, 3)
    n = unit((np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * r[:, None] / flat)).reshape(-1, 3)
    long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    wrap = max(2 * np.pi * thick.max() / 2 * 1.2, .16) if wrap is None else wrap
    uv = np.stack(np.broadcast_arrays(np.arange(sides + 1)[None] / sides * wrap + g.random(), long[:, None] / 2 + g.random()), -1).reshape(-1, 2)
    i = np.arange(k * (sides + 1)).reshape(k, sides + 1)
    A, B, C, D = i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]
    t = np.concatenate([np.stack([A, B, C], -1).reshape(-1, 3), np.stack([A, C, D], -1).reshape(-1, 3)])
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    op = np.repeat(np.broadcast_to(open_, k), sides + 1)
    h.add(v, n, uv, t, tile, tint, light, op)
    if caps:
        for e, sg in ((0, -1), (k - 1, 1)):
            ring = v[i[e, :-1]]
            vv = np.concatenate([[line[e]], ring])
            tt = np.array([[0, 1 + j, 1 + (j + 1) % sides] for j in range(sides)])
            nn = np.tile(d[e] * sg, (len(vv), 1))
            if (np.cross(vv[tt[0, 1]] - vv[0], vv[tt[0, 2]] - vv[0]) @ (d[e] * sg)) < 0:
                tt = tt[:, ::-1]
            uu = np.stack([(vv - line[e]) @ s[e], (vv - line[e]) @ r[e]], 1) / 2 + .3
            h.add(vv, nn, uu, tt, TRODDEN if tile in (BUNDLE, THATCH) else tile, OLD if tile in (BUNDLE, THATCH) else tint, light, np.ones(len(vv)) * .8)
    return h


def bundle(h, line, r0, r1, sides=7, ropes=.6, tint=PLAIN, light=.5, open_=1., fine=True, caps=False, side=None, rope_tint=OLD):
    """reeds tied together: swelling between the ropes"""
    line = np.asarray(line, float)
    long = np.linalg.norm(np.diff(line, axis=0), axis=1).sum()
    k = max(int(round(long / ropes)), 1)
    if fine:
        p = even(line, many=2 * k + 1)
        f = np.linspace(0, 1, 2 * k + 1)
        r = (r0 + (r1 - r0) * f) * np.where(np.arange(2 * k + 1) % 2 == 1, .90, 1.05)
        o = np.interp(f, np.linspace(0, 1, len(np.atleast_1d(open_))), np.atleast_1d(open_)) if np.ndim(open_) else open_
        tube(h, p, r, sides, BUNDLE, tint, light, o, side, caps)
        q = even(line, many=16 * k + 1)
        for j in range(k):
            m = 8 + 16 * j
            c = m / (16 * k)
            rr = (r0 + (r1 - r0) * c) * .90 + .018
            d = unit(q[m + 1] - q[m - 1])
            w = min(.05, r0 * .30)
            oo = float(np.interp(c, np.linspace(0, 1, len(np.atleast_1d(open_))), np.atleast_1d(open_))) if np.ndim(open_) else open_
            tube(h, [q[m] - d * w, q[m] + d * w], [rr, rr], sides, ROPE, rope_tint, light, oo * .9, side)
    else:
        k = max(min(int(long / 1.1), 12), 2)
        f = np.linspace(0, 1, k + 1)
        o = np.interp(f, np.linspace(0, 1, len(np.atleast_1d(open_))), np.atleast_1d(open_)) if np.ndim(open_) else open_
        tube(h, even(line, many=k + 1), r0 + (r1 - r0) * f, max(sides - 3, 4), BUNDLE, tint, light, o, side, caps)
    return h


def box(h, mid, size, tile, tint=PLAIN, light=.5, open_=1., m=np.eye(3), soft=0.):
    """soft: how much smaller its top is"""
    s = np.asarray(size, float) / 2
    for ax in range(3):
        for sg in (-1, 1):
            u, w = [(1, 2), (2, 0), (0, 1)][ax]
            q = []
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                p = np.zeros(3)
                p[ax], p[u], p[w] = sg * s[ax], a * s[u], b * s[w]
                if p[1] > 0:
                    p[[0, 2]] *= 1 - soft
                q.append(p)
            q = np.array(q)
            nn = np.zeros(3)
            nn[ax] = sg
            t = np.array([[0, 1, 2], [0, 2, 3]])
            if sg < 0:
                t = t[:, ::-1]
            uv = q[:, [u, w]] / 2 + .37
            if ax == 0:
                uv = uv[:, ::-1]
            h.add(q @ m.T + mid, np.tile(m @ nn, (4, 1)), uv, t, tile, tint, light, open_)
    return h


def sheet(h, p, tile, tint=PLAIN, light=.5, open_=1., uv=None, flip=False, turn_uv=False, scale=.5):
    """a cloth through a net of points (i, j, 3)"""
    a, b = p.shape[:2]
    du, dv = np.gradient(p, axis=1), np.gradient(p, axis=0)
    n = unit(np.cross(du, dv)).reshape(-1, 3)
    i = np.arange(a * b).reshape(a, b)
    A, B, C, D = i[:-1, :-1], i[:-1, 1:], i[1:, 1:], i[1:, :-1]
    t = np.concatenate([np.stack([A, B, C], -1).reshape(-1, 3), np.stack([A, C, D], -1).reshape(-1, 3)])
    if flip:
        n, t = -n, t[:, ::-1]
    if uv is None:
        su = np.concatenate([np.zeros((a, 1)), np.cumsum(np.linalg.norm(np.diff(p, axis=1), axis=2), 1)], 1)
        sv = np.concatenate([np.zeros((1, b)), np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=2), 0)], 0)
        uv = np.stack([sv, su] if turn_uv else [su, sv], -1) * scale + g.random(2)
    h.add(p.reshape(-1, 3), n, uv.reshape(-1, 2), t, tile, tint, light, np.broadcast_to(open_, (a, b)).reshape(-1))
    return h


# ------------------------------------------------------------ the shape all houses have: an arch of bent reeds
P = 2.25


def arch(w, h, many=49, x=0.):
    """from the left foot over the top to the right foot, in the plane across: (x, y, z)"""
    a = np.linspace(0, np.pi, 400)
    c, s = np.cos(a), np.sin(a)
    z = -w * np.sign(c) * np.abs(c) ** (2 / P)
    y = h * np.abs(s) ** (2 / P)
    return even(np.stack([np.full(400, x), y, z], 1), many=many)


def height(w, h, z):
    return h * np.clip(1 - np.abs(z / w) ** P, 0, 1) ** (1 / P)


S, R, WAVE, PITCH = .42, .068, .112, .95                      # the woven front: how far apart its bundles are, how thick, how much they wave, how long a wave is


def wavy(i, y):
    return i * S + WAVE * np.cos(np.pi * (y / PITCH + i))


def front(h, x, w, hi, out, lod, door=(.86, 2.35), low=1.05, closed=False, light=.5):
    """the wall at the end of a house: bundles that swing towards each other by turns and leave openings like lenses; they come close and never touch, so nothing in it crosses. out: which way it looks (+1, -1)"""
    big = lod == 0
    zs = np.linspace(-w, w, 13 if big else 7)
    for d in (.03, -.03):                                      # the lower part is a mat, both sides of it
        for a, b in (((-w, -door[0]), (door[0], w)) if door else ((-w, w),)):
            z = np.linspace(a, b, 13 if closed else 5)
            top = np.minimum(height(w, hi, z), hi * .98) if closed else np.full(len(z), low)
            p = np.stack([np.stack([np.full(len(z), x + d * out), np.zeros(len(z)), z], 1), np.stack([np.full(len(z), x + d * out), top * .5, z], 1), np.stack([np.full(len(z), x + d * out), top, z], 1)])
            sheet(h, p, MAT, PLAIN, light, .85 if d > 0 else .40, flip=(d * out > 0))
            if not closed:
                e = [i for i in (0, 4) if top[i] > .3]
                bundle(h, [[x, top[i] if False else low, z[i]] for i in (0, 4)] if a > -w and b < w else [[x, low, max(a, -w * .985)], [x, low, min(b, w * .985)]], .075, .075, 6 if big else 5, .8, PLAIN, light + .1, .9, fine=big)
    if closed:
        return
    for i in range(-int(w / S) - 1, int(w / S) + 2):
        y0 = low
        if door and abs(i * S) < door[0] - .05:
            y0 = door[1] * (1 - abs(i * S / door[0]) ** 2.4) ** (1 / 2.4) + .10
        y1 = height(w, hi, np.array(i * S * 1.03)) - .04
        if y1 - y0 < .25:
            continue
        ys = np.linspace(y0, y1, max(int((y1 - y0) / (PITCH / (4 if big else 2))) + 1, 3))
        z = wavy(i, ys)
        z = np.where(np.abs(z) > w * (1 - (ys / hi) ** P).clip(0, 1) ** (1 / P), i * S, z)
        tube(h, np.stack([np.full(len(ys), x), ys, z], 1), R * g.uniform(.9, 1.1), 5 if big else 3, BUNDLE, PLAIN, light + g.uniform(-.12, .12), np.linspace(.85, .6, len(ys)), wrap=.3)
    if door:
        a = np.linspace(0, np.pi, 40)
        c, s = np.cos(a), np.sin(a)
        d = np.stack([np.full(40, x), door[1] * np.abs(s) ** (2 / 2.4), door[0] * np.sign(c) * np.abs(c) ** (2 / 2.4)], 1)
        bundle(h, d, .135, .135, 7 if big else 5, .5, PALE, light, .9, fine=big, side=(1, 0, 0))


def shell(h, w, hi, xs, off, skirt, lod, courses=3, light=.5, inner=.42, fringe=None, gaps=(), old=0.):
    """mats laid over the ribs like tiles on a roof, the lower ones first; between two ribs they sag"""
    prof = arch(w, hi, 200)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    total = s[-1]
    d = unit(np.gradient(prof, axis=0))
    out = np.stack([d[:, 0] * 0, -d[:, 2], d[:, 1]], 1)        # away from the inside
    out *= np.sign((out * (prof - [0, hi * .35, 0])).sum(1, keepdims=True))

    def on(u, q, o):
        q = np.broadcast_to(np.asarray(q, float), np.broadcast(u, q).shape)
        i = np.clip(q, 0, total)
        pp = np.stack([np.interp(i, s, prof[:, k]) for k in range(3)], -1) + np.stack([np.interp(i, s, out[:, k]) for k in range(3)], -1) * np.asarray(o)[..., None]
        pp[..., 0] = u
        return pp
    gap = xs[1] - xs[0]
    sag = lambda u: -off * .62 * np.sin(np.pi * ((u - xs[0]) / gap % 1)) ** 2
    per = (2, 3) if lod == 0 else (1, 2)
    first = skirt
    ridge = .55 if hi > 4 else .38
    edges = np.linspace(first, total / 2 - ridge, courses + 1)
    for side_ in (0, 1):
        for c in range(courses):
            for b in range(len(xs) - 1):
                if (side_, c, b) in gaps:
                    continue
                a0, a1 = xs[b] - (.10 if b else .34), xs[b + 1] + (.10 if b < len(xs) - 2 else .34)
                q0, q1 = edges[c] - .10, edges[c + 1] + .12
                u = np.linspace(a0, a1, per[0] * 2 + 1)[None]
                q = np.linspace(0, 1, per[1] + 1)[:, None]
                low = q0 + g.uniform(-.09, .05) + (u - a0) / (a1 - a0) * g.uniform(-.09, .09)
                q_ = low + (q1 - low) * q
                lift = off + .10 - .085 * q + .012 * (b % 2) + sag(u) * (.55 + .45 * q)
                if side_:
                    q_ = total - q_
                p = on(np.broadcast_to(u, q_.shape), q_, np.broadcast_to(lift, q_.shape))
                old_ = g.random() < old
                op = np.clip(.72 + .28 * q_ / total * 2 if not side_ else .72 + .28 * (total - q_) / total * 2, 0, 1)
                li = light + g.uniform(-.16, .16)
                sheet(h, p, MAT if g.random() > .12 else THATCH, PLAIN if old_ else CREAM, li, op, flip=bool(side_), scale=.62)
                inn = on(np.broadcast_to(u, q_.shape), q_, np.broadcast_to(lift - .05, q_.shape))
                edge = np.stack([p[0], inn[0]])
                sheet(h, edge, ROPE, OLD, li, .6, flip=not side_)
                if fringe and lod == 0:
                    m = (p[0, 0] + p[0, -1]) / 2
                    o = unit(np.interp(q_[0, 0], s, out[:, 1]) * np.array([0, 1, 0]) + np.interp(q_[0, 0], s, out[:, 2]) * np.array([0, 0, 1]))
                    dn = np.array([0, -1., 0]) + o * .25
                    h.card(m + o * .01 - dn * 0, (p[0, -1] - p[0, 0]) / 2, -dn * -.30 * 1., (fringe[0], fringe[3], fringe[2], fringe[1]), o + [0, .4, 0], (1, 0, 0, 1), (1, .3, 0, 1))
        # the mats at its feet are rolled up, so that the air from the water goes through
        o = off + .10
        q0 = skirt - .06
        if skirt > .3:
            u = np.linspace(xs[0] - .2, xs[-1] + .2, len(xs) * 2 - 1 if lod == 0 else 4)
            line = on(u, np.full(len(u), q0 if not side_ else total - q0), np.full(len(u), o))
            tube(h, line, .135, 8 if lod == 0 else 5, MAT, PALE, light, .75, caps=True, wrap=.5)
            if lod == 0:
                for x_ in xs:
                    e = on(np.array([x_ - .05, x_, x_ + .05]), np.full(3, q0 if not side_ else total - q0), np.full(3, o))
                    tube(h, e, [.135, .16, .135], 8, ROPE, OLD, light, .8)
    # over the ridge one more row, lying on both sides
    for b in range(len(xs) - 1):
        a0, a1 = xs[b] - (.10 if b else .40), xs[b + 1] + (.10 if b < len(xs) - 2 else .40)
        u = np.linspace(a0, a1, per[0] * 2 + 1)[None]
        q = np.linspace(-1, 1, 7 if lod == 0 else 3)[:, None]
        q_ = total / 2 + (ridge + g.uniform(-.05, .12)) * q
        p = on(np.broadcast_to(u, q_.shape[:1] + u.shape[1:]), np.broadcast_to(q_, q_.shape[:1] + u.shape[1:]), off + .075 + .05 * np.abs(q) + sag(u) * .5)
        li = light + g.uniform(-.1, .14)
        sheet(h, p, MAT, CREAM, li, 1., flip=False, scale=.62)
        for r_, fl in ((0, True), (-1, False)):
            e = np.stack([p[r_], p[r_] - [0, .06, 0]])
            sheet(h, e, ROPE, OLD, li, .7, flip=fl)
    # inside one sees small bundles, one beside the other, all along
    u = np.linspace(xs[0] - .15, xs[-1] + .15, 9 if lod == 0 else 3)[None]
    q_ = np.linspace(skirt, total - skirt, 21 if lod == 0 else 9)[:, None]
    p = on(np.broadcast_to(u, (len(q_), u.shape[1])), np.broadcast_to(q_, (len(q_), u.shape[1])), np.full((len(q_), u.shape[1]), off - .01))
    sheet(h, p, BUNDLE, PLAIN, light + .05, inner, flip=True, turn_uv=False, uv=np.stack([np.broadcast_to(q_, p.shape[:2]) * .5, np.broadcast_to(u, p.shape[:2]) * .5], -1))
    return on, total


def broom(h, foot, tall, r, lod, light=.5, fray=None, lean=(0, 0)):
    """a pillar of reeds with their heads left open, like a brush"""
    foot = np.asarray(foot, float)
    top = foot + [lean[0], tall, lean[1]]
    bundle(h, [foot - [0, .1, 0], (foot + top) / 2, top], r, r * .60, 8, .85, PALE, light, np.array([.8, 1, 1]), fine=lod == 0)
    d = unit(top - foot)
    tube(h, [top - d * .05, top + d * .34], [r * .60, r * .72], 9 if lod == 0 else 6, THATCH, PLAIN, light, .9, caps=True)
    if fray:                                                   # the heads of the reeds
        for j in range(3):
            b = j / 3 * np.pi + g.uniform(0, 1)
            o = np.array([np.cos(b), 0, np.sin(b)])
            l, t = (j % 2) * .25 + .012, .022
            h.card(top + d * .10, o * r * (2.9 - .3 * j), d * (2.9 - .35 * j) + o * .10, (l, t, l + .226, t + .37), d, (.75, .1, 0, 1), (1, 1, 1, 1), foot_wide=.34)


def rug(h, x, z, lx, lz, y, bands, m=None):
    """strips of wool, one colour each"""
    s = np.cumsum([0] + [b[1] for b in bands])
    s = s / s[-1]
    for (tint, _, li), a, b in zip(bands, s[:-1], s[1:]):
        p = np.array([[[x - lx / 2 + lx * a, y, z - lz / 2], [x - lx / 2 + lx * b, y, z - lz / 2]], [[x - lx / 2 + lx * a, y, z + lz / 2], [x - lx / 2 + lx * b, y, z + lz / 2]]])
        sheet(h, p, ROPE, tint, li, .55, flip=True, scale=1.0)


def round_thing(h, foot, prof, sides, tile, tint, light, open_=.8):
    """turned on a wheel: prof (radius, height)"""
    prof = np.asarray(prof, float)
    a = np.arange(sides + 1) / sides * 2 * np.pi
    v = np.stack([np.cos(a)[None] * prof[:, :1], np.broadcast_to(prof[:, 1:], (len(prof), sides + 1)), np.sin(a)[None] * prof[:, :1]], -1)
    sheet(h, v + np.asarray(foot, float), tile, tint, light, open_, flip=True, scale=.9)


def house(w, hi, long, ribs, lod, rib, sheetbox=None, hall=False, seed=1, door_back=False, light=.5, old=0., open_front=False):
    """long axis along x, the entrance at -x"""
    global g
    g = np.random.default_rng(seed)
    h = Heap()
    xs = np.linspace(-long / 2, long / 2, ribs)
    for i, x in enumerate(xs):
        end = i in (0, ribs - 1)
        k = 1.22 if end else 1.
        line = arch(w, hi, 49, x)
        line[0, 1] = line[-1, 1] = -.15
        op = np.array([.9, .95, 1, .95, .9]) if end else np.array([.62, .5, .42, .5, .62])
        a = even(line[:25], many=25)
        b = even(line[::-1][:25], many=25)
        for half, nm in ((a, 0), (b, 1)):                      # thick at the feet, thin where both halves meet
            if lod == 2 and not end:
                continue
            bundle(h, half, rib * k, rib * k * .60, (8 if hall else 6) if lod == 0 else 6, .80 if hall else .62, PALE if end else PLAIN, light + g.uniform(-.1, .1), op[:3], fine=lod == 0, side=(1, 0, 0))
    on, total = shell(h, w, hi, xs, rib * .72, .95 if hall else (.55 if not open_front else .5), min(lod, 1), 3 if hall else 2, light, fringe=sheetbox, old=old)
    back = long / 2 - (.55 if hall else .30)
    front(h, -back, w - rib * .3, hi - rib * .5, -1, min(lod, 1), (1.05, 2.75) if hall else (.55, 1.75), 1.05 if hall else .8, light=light) if not open_front else None
    front(h, back, w - rib * .3, hi - rib * .5, 1, min(lod, 1), (1.05, 2.75) if hall else ((.5, 1.7) if door_back else None), 1.05 if hall else .8, closed=not (hall or door_back), light=light)
    if hall:
        for sx in (-1, 1):
            for sz in (-1, 1):
                broom(h, [sx * (long / 2 + .80), 0, sz * (w + .42)], hi + 2.6, .48, lod, light, sheetbox, (sx * .16, sz * .12))
    # the floor
    n = 2 if lod else 6
    p = np.stack(np.meshgrid(np.linspace(-long / 2, long / 2, n * 2 + 1), np.linspace(-w * .97, w * .97, 5 if lod == 0 else 2)), -1)
    p = np.stack([p[..., 0], np.full(p.shape[:2], .035), p[..., 1]], -1)
    edge = np.clip(1 - np.abs(p[..., 2]) / w, 0, 1)
    sheet(h, p, MAT, PLAIN, light - .06, .55 - .15 * edge, flip=True, scale=.75)
    if hall and lod == 0:
        inside(h, w, long, light)
    if not hall and lod == 0:                                  # somebody's things: a rug, jars, rolled mats
        rug(h, long * .10, -w * .45, long * .5, w * .75, .055, [(RED, 1, .45), (CREAM, .2, .55), (BLUE, .8, .4), (OCHRE, .3, .5), (BLUE, .8, .4), (CREAM, .2, .55), (RED, 1, .45)])
        cushion(h, [long * .26, .20, -w * .45], [.7, .42, .26], OCHRE, .45, .5, turn(1.4) @ np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float))
        jar = np.array([[.0, .0], [.55, .0], [.95, .55], [1.0, .95], [.62, 1.45], [.42, 1.58], [.55, 1.75], [.40, 1.72]])
        for x, z, s_ in ((long * .30, w * .52, .25), (long * .21, w * .60, .19), (long * .36, w * .30, .16)):
            round_thing(h, [x, .03, z], jar * s_, 9, SAND, CLAY, .4, .6)
        for k in range(2):
            tube(h, [[-long * .05, .16 + .20 * k, w * (.62 + .02 * k)], [long * .12, .16 + .20 * k, w * (.62 - .02 * k)]], .125, 7, MAT, PALE, .45, .5, caps=True, wrap=.5)
    if lod:                                                    # from far away one sees at night that somebody is at home
        for x in ((-long * .3, 0., long * .3) if hall else (0.,)):
            box(h, [x, hi * .30, 0], [.12, hi * .38, w * .9], GLOW, PLAIN, .5, .6)
            box(h, [x, hi * .30, 0], [long * .22, hi * .38, .12], GLOW, PLAIN, .5, .6)
    return h


def cushion(h, mid, size, tint, light, open_, m):
    a, b = np.linspace(-1, 1, 6), np.linspace(-1, 1, 5)
    u, v = np.meshgrid(a, b)
    thick = ((1 - np.abs(u) ** 3.2) * (1 - np.abs(v) ** 3.2)).clip(0) ** .5
    pinch = 1 - .07 * (1 - np.abs(u)) * (np.abs(v) > .9) - .07 * (1 - np.abs(v)) * (np.abs(u) > .9)
    for sg in (-1, 1):
        p = np.stack([u * size[0] / 2 * pinch, v * size[1] / 2 * pinch, sg * thick * size[2] / 2], -1)
        sheet(h, p @ m.T + mid, ROPE, tint, light, open_, flip=sg < 0, scale=1.)


def inside(h, w, long, light):
    side = w - .95
    wool = [[(RED, 1, .5), (CREAM, .16, .6), (BLACK, .5, .4), (CREAM, .16, .6), (RED, 1.4, .45), (OCHRE, .3, .5), (BLUE, .8, .4), (OCHRE, .3, .5), (RED, 1.4, .5), (CREAM, .16, .6), (BLACK, .5, .4), (CREAM, .16, .6), (RED, 1, .5)],
            [(BLUE, 1, .5), (CREAM, .2, .6), (RED, .7, .45), (OCHRE, .25, .5), (BLUE, 1.5, .4), (OCHRE, .25, .5), (RED, .7, .45), (CREAM, .2, .6), (BLUE, 1, .5)],
            [(OLIVE, 1, .5), (CREAM, .2, .6), (BLACK, .5, .4), (RED, 1.2, .5), (BLACK, .5, .4), (CREAM, .2, .6), (OLIVE, 1, .5)]]
    for sg in (-1, 1):
        x = -long / 2 + 2.6
        k = 0
        while x < long / 2 - 2.8:
            lx = g.uniform(2.7, 3.6)
            rug(h, x + lx / 2, sg * side, lx, 1.35, .055 + .004 * k, wool[(k + (sg > 0)) % 3])
            for c in range(2):                                # cushions to lean on, along the wall
                m = turn(g.normal(0, .08)) @ np.array([[1, 0, 0], [0, np.cos(.5 * sg), -np.sin(.5 * sg)], [0, np.sin(.5 * sg), np.cos(.5 * sg)]])
                cushion(h, [x + lx * (.28 + .45 * c), .30, sg * (side + .56)], [.88, .50, .30], [RED, BLUE, OCHRE, CREAM, OLIVE][g.integers(5)], g.uniform(.4, .55), .55, m)
            x += lx + .12
            k += 1
    # the hearth in the middle: a low rim of clay, ash, embers, pots for tea
    r = 1.05
    rim = [[-r, -.62], [r, -.62], [r, .62], [-r, .62]]
    for a, b in zip(rim, rim[1:] + rim[:1]):
        d = np.array(b) - a
        m = np.array([[1, 0, 0], [0, 1, 0], [0, 0, 1]]) if abs(d[0]) > .1 else np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]])
        box(h, [(a[0] + b[0]) / 2, .13, (a[1] + b[1]) / 2], [np.abs(d).max() + .2, .22, .2], SAND, CLAY, .5, .6, m, .06)
    p = np.stack(np.meshgrid(np.linspace(-r, r, 7), np.linspace(-.6, .6, 5)), -1)
    y = .10 + .10 * np.exp(-(p[..., 0] ** 2 + p[..., 1] ** 2) * 3)
    sheet(h, np.stack([p[..., 0], y, p[..., 1]], -1), MUD, GREY, .6, .5, flip=True)
    for i in range(16):
        a = g.uniform(0, 6.28)
        q = np.array([np.cos(a) * .34, 0, np.sin(a) * .26]) * g.uniform(.2, 1)
        box(h, q + [0, .22, 0], g.uniform(.06, .12, 3), EMBER if i % 4 else TAR, PLAIN, .5, .8, turn(a))
    pot = np.array([[.0, .0], [.75, .02], [1.0, .30], [.92, .75], [.55, 1.15], [.42, 1.30], [.52, 1.45], [.0, 1.5]])
    for x, z, s, to in ((.62, .1, .20, 1.9), (.66, -.32, .15, 2.7), (-.60, .22, .17, -1.2)):      # spouts each to its own side: seen end on, one looks like an eye
        round_thing(h, [x, .16, z], pot * s, 9, TAR, OCHRE, .55)
        spin = lambda q_: np.asarray(q_, float) @ turn(to).T + [x, .16, z]
        tube(h, spin([[s * .7, s * .7, 0], [s * 1.35, s, 0], [s * 1.65, s * 1.35, 0]]), [s * .22, s * .14, s * .09], 5, TAR, OCHRE, .55, .8)
        a = np.linspace(-.9, 1.1, 6)
        tube(h, spin(np.stack([-s * .75 - np.cos(a) * s * .5, s * .8 + np.sin(a) * s * .5, 0 * a], 1)), s * .08, 5, TAR, OCHRE, .5, .8)


# ------------------------------------------------------------ boats
def boat(long, wide, deep, prow, stern, lod, load=0, pics=None, seed=3, studs=False):
    """lies along x, its prow at +x; y = 0 is the water"""
    global g
    g = np.random.default_rng(seed)
    h = Heap()
    k = 23 if lod == 0 else 9
    t = np.linspace(-1, 1, k)
    b = wide / 2 * (1 - np.abs(t) ** 2.7) ** .85 + .014
    e = np.where(t > 0, prow, stern)
    top = deep + (e - deep) * np.abs(t) ** 4.2
    keel = np.maximum(-.13 + (e - .06 + .13) * np.clip((np.abs(t) - .52) / .48, 0, 1) ** 2.3, -.13)
    keel = np.minimum(keel, top - .045)
    x = t * long / 2 * (1 - .04 * np.abs(t) ** 6)
    if studs:
        x = x - .30 * np.clip((t - .8) / .2, 0, 1) ** 2       # the long prow leans back at its very tip
    ring = lambda q, o: np.stack([np.stack([x, y_, z_], 1) for y_, z_ in ((top, -b * q), (keel * .45 + top * .55 + o, -b * .93 * q), (keel + o + .02, -b * .60 * q), (keel + o, b * 0), (keel + o + .02, b * .60 * q), (keel * .45 + top * .55 + o, b * .93 * q), (top, b * q))], 1)
    sheet(h, ring(1., 0.), TAR, PLAIN, .5, np.array([1, .9, .6, .4, .6, .9, 1.])[None], flip=True, turn_uv=False)
    inn = ring(1 - .05 / np.maximum(b, .06)[:, None][:, 0] if False else np.clip(1 - .045 / np.maximum(b, .05), .05, 1), .035)
    inn[:, :, 1] = np.minimum(np.maximum(inn[:, :, 1], .075), np.maximum(top[:, None] - .01, .075))      # over the water, or one would see that inside
    sheet(h, inn, WOOD, OLD, .42, np.array([.9, .7, .5, .45, .5, .7, .9])[None], flip=False)
    o, i = ring(1., 0.), inn
    for s_, fl in ((0, True), (6, False)):
        sheet(h, np.stack([o[:, s_] + [0, .012, 0], i[:, s_] + [0, .012, 0]], 1), WOOD, PLAIN, .45, 1., flip=fl)
    if lod == 0:
        for f in np.linspace(-.72, .72, 9 if long < 8 else 13):   # its ribs
            j = np.interp(f, t, np.arange(k))
            r = np.stack([[np.interp(j, np.arange(k), i[:, c, a]) for a in range(3)] for c in range(7)])
            tube(h, r + [0, .012, 0], .020, 4, WOOD, PLAIN, .35, .7)
        for f in ((-.55, 0., .5) if long < 8 else (-.6, -.25, .15, .55)):
            wb = np.interp(f, t, b)
            box(h, [f * long / 2, np.interp(f, t, top) - .07, 0], [.20, .03, wb * 1.92], WOOD, PLAIN, .55, .95)
        if studs:
            for f in np.linspace(.55, .93, 9):
                for sg in (-1, 1):
                    box(h, [np.interp(f, t, x), np.interp(f, t, top) - .10, sg * (np.interp(f, t, b) * .97 + .012)], [.045, .045, .03], TAR, OCHRE, .8, 1.)
    if load:
        for c in range(9 if lod == 0 else 4):
            z = (c % 3 - 1) * wide * .26
            y = .16 + .20 * (c // 3)
            a = g.normal(0, .03)
            L = long * g.uniform(.52, .62)
            m0 = -.10 * long + g.normal(0, .12)
            d = np.array([np.cos(a), .02, np.sin(a)])
            bundle(h, [np.array([m0, y, z]) - d * L / 2, np.array([m0, y + .02, z]), np.array([m0, y, z]) + d * L / 2], .15, .115, 7, .8, [PLAIN, OLIVE, PALE][g.integers(3)], .5, .9, fine=lod == 0, caps=True)
            if pics and lod == 0:
                e_ = np.array([m0, y, z]) - d * L / 2
                h.card(e_ - [0, .16, 0], (0, 0, .2), (-.02, .34, 0), pics, (0, 1, 0)) if False else None
    else:
        tube(h, [[-.30 * long, top.min() + .05, .08 * wide], [.0, top.min() - .02, .05 * wide], [.34 * long, np.interp(.66, t, top) + .03, .02]], [.022, .024, .018], 5, WOOD, PALE, .6, 1.)
    return h


def loft(h, mids, rx, ry, ups, sides, tile, tint, light, open_=.9, flat=0.):
    """rings of their own width and height along a line"""
    mids, ups = np.asarray(mids, float), np.asarray(ups, float)
    d = unit(np.gradient(mids, axis=0))
    s = unit(np.cross(d, ups))
    u = np.cross(s, d)
    a = np.arange(sides + 1) / sides * 2 * np.pi
    p = mids[:, None] + np.cos(a)[None, :, None] * s[:, None] * np.asarray(rx)[:, None, None] + np.sin(a)[None, :, None] * u[:, None] * np.asarray(ry)[:, None, None]
    sheet(h, p, tile, tint, light, open_, flip=False, scale=.5)


def buffalo(lod, weed, seed=1):
    """lies in the water; its whole head is under a mop of water weed, so that no face shows. y = 0 is the water"""
    global g
    g = np.random.default_rng(seed)
    h = Heap()
    k = 9 if lod == 0 else 5
    n = 10 if lod == 0 else 6
    t = np.linspace(0, 1, k)
    x = -1.25 + 2.15 * t
    r = np.interp(t, [0, .06, .22, .5, .78, .93, 1], [.02, .30, .50, .55, .52, .36, .20])
    top = np.interp(t, [0, .06, .22, .42, .62, .80, .93, 1], [.0, .22, .40, .37, .40, .47, .36, .20])
    loft(h, np.stack([x, top - r * .86, .04 * np.sin(t * 5)], 1), r, r * .86, np.tile([0, 1., 0], (k, 1)), n, HIDE, GREY, .62)
    head = np.array([[.62, .26, .02], [.88, .33, .10], [1.14, .32, .20], [1.40, .22, .29], [1.56, .13, .34]])
    loft(h, head, [.25, .21, .19, .13, .08], [.24, .20, .17, .12, .07], np.tile([0, 1., 0], (5, 1)), n - 2, HIDE, GREY, .55)
    f = unit(np.array([.52, -.1, .19]))
    s = unit(np.cross(f, [0, 1, 0]))
    for sg in (-1, 1):                                         # horns: out, back and up again
        a = np.linspace(0, 1, 9 if lod == 0 else 4)
        p = head[2] + [0, .12, 0] + np.outer(np.sin(a * 2.2) * .44, s * sg) - np.outer(a ** 1.5 * .42, f) + np.outer(a ** 2 * .16 - .03 * a, [0, 1, 0])
        tube(h, p, .062 * (1 - a) ** .7 + .008, 6 if lod == 0 else 4, HIDE, CREAM, .30, 1.)
        e = head[1] + s * sg * .19 + [0, .02, 0]
        tube(h, [e, e + s * sg * .15 - [0, .05, 0] - f * .03, e + s * sg * .27 - [0, .13, 0] - f * .05], [.045, .065, .01], 5, HIDE, GREY, .45, .8, flat=.4)
    tl = np.array([[-1.2, .20, .0], [-1.36, .10, .04], [-1.42, -.1, .06]])
    tube(h, tl, [.05, .035, .03], 5, HIDE, GREY, .4)
    # the mop: wet weed on its head that hangs down on all sides, over everything before the horns
    c = head[1] + [.10, .20, .05]
    l, t, r_, b = weed
    many = 11 if lod == 0 else 6
    for j in range(many):
        q = np.linspace(-1.9, 1.9, many)[j]
        o = unit(f * [1, 0, 1] * np.cos(q) + s * np.sin(q))
        side_ = np.array([-o[2], 0, o[0]])
        out = .13 + .42 * max(np.cos(q), 0) ** 1.5
        long_ = g.uniform(.26, .46)
        wide_ = .13 + .05 * g.random()
        p0, p1, p2 = c, c + o * out - [0, .02 + .10 * max(np.cos(q), 0), 0], c + o * (out + .07) - [0, long_ + .10 * max(np.cos(q), 0), 0]
        for a_, b_, wa, wb, va, vb in ((p0, p1, .06, wide_, 0., .30), (p1, p2, wide_, wide_ * 1.05, .30, 1.)):
            v = np.array([a_ - side_ * wa, a_ + side_ * wa, b_ + side_ * wb, b_ - side_ * wb])
            ta, tb = t + (b - t) * va, t + (b - t) * vb
            h.cards.append((v, np.tile(unit(o + [0, 1.2 if vb < .5 else .3, 0]), (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), np.array([[1, 0, 0, 1], [1, 0, 0, 1], [.8, .2, .3, 1], [.8, .2, .3, 1]], float), np.array([[l, ta], [r_, ta], [r_, tb], [l, tb]])))
    return h


# ------------------------------------------------------------ lanterns, bundles, a stage of planks
def lantern(h, top, s=1., lod=0):
    """a small basket with a flame in it"""
    prof = np.array([[.03, .0], [.10, -.03], [.15, -.12], [.15, -.24], [.10, -.34], [.0, -.36]]) * s
    a = np.arange(9 if lod == 0 else 6) / (8 if lod == 0 else 5) * 2 * np.pi
    v = np.stack([np.cos(a)[None] * prof[:, :1], np.broadcast_to(prof[:, 1:], (len(prof), len(a))), np.sin(a)[None] * prof[:, :1]], -1)
    sheet(h, v + top, GLOW, PLAIN, .5, 1., flip=False, uv=np.stack(np.broadcast_arrays(np.arange(len(a))[None] / (len(a) - 1) * 1., -prof[:, 1:] * 1.6), -1))
    if lod == 0:
        for y, r in ((-.03, .115), (-.33, .115)):
            tube(h, np.asarray(top) + [[0, (y - .02) * s, 0], [0, (y + .02) * s, 0]], r * s, 8, ROPE, OLD, .4, 1.)


def pole(lod):
    """a bundle stuck into the ground that bows under its lantern"""
    h = Heap()
    a = np.linspace(0, 1, 9)
    line = np.stack([1.05 * a ** 2.6, 2.75 * a - .42 * a ** 5, 0 * a], 1)
    line[0, 1] = -.4
    if lod == 0:
        bundle(h, line, .062, .024, 5, .55, PLAIN, .45, 1.)
    else:
        tube(h, even(line, many=5), np.linspace(.062, .024, 5), 4, BUNDLE, PLAIN, .45)
    tip = line[-1]
    tube(h, [tip, tip - [0, .16, 0]], .008, 4, ROPE, OLD, .4)
    lantern(h, tip - [0, .15, 0], 1., lod)
    return h, tip - [0, .32, 0]


def log(lod, long=3.7, r=.17, bend=.05, caps=True):
    h = Heap()
    bundle(h, [[-long / 2, 0, 0], [0, .01, bend], [long / 2, 0, 0]], r, r * .94, 7, .92, PLAIN, .5, 1., fine=lod == 0, caps=caps)
    return h


def yard(lod):
    """where people cook and sit in the evening: a round hearth, an oven of clay, jars, mats, bundles to sit on"""
    global g
    g = np.random.default_rng(8)
    h = Heap()
    a = np.linspace(0, 2 * np.pi, 13 if lod == 0 else 8)
    rim = np.stack([np.cos(a) * .55, 0 * a + .09, np.sin(a) * .55], 1)
    tube(h, rim, .12, 6 if lod == 0 else 4, SAND, CLAY, .5, .9)
    for i in range(9 if lod == 0 else 3):
        b = g.uniform(0, 6.28)
        r = g.uniform(.05, .32)
        box(h, [np.cos(b) * r, .07, np.sin(b) * r], g.uniform(.09, .17, 3), EMBER if i % 3 else TAR, PLAIN, .5, .8, turn(b))
    oven = np.array([[.62, .0], [.66, .25], [.60, .62], [.44, .92], [.36, 1.0], [.30, .97], [.36, .70], [.40, .30]])
    round_thing(h, [2.35, -.03, -1.25], oven, 12 if lod == 0 else 7, SAND, CLAY, .45, .8)
    box(h, [2.35, .25, -1.25], [.45, .05, .45], GLOW, PLAIN, .5, .5)
    jar = np.array([[.0, .0], [.55, .0], [.95, .55], [1.0, .95], [.62, 1.45], [.42, 1.58], [.55, 1.75], [.40, 1.72]])
    for x, z, s_ in ((3.4, -.5, .36), (3.75, -1.15, .27), (3.15, .1, .20)):
        round_thing(h, [x, -.02, z], jar * s_, 10 if lod == 0 else 6, SAND, CLAY, .35, .9)
    for b, l_ in ((2.2, 1.7), (3.4, 1.5), (4.6, 1.8)):        # bundles to sit on, round the hearth
        m = np.array([np.cos(b), 0, np.sin(b)]) * 1.75
        d = np.array([-np.sin(b), 0, np.cos(b)]) * l_ / 2
        bundle(h, [m - d + [0, .19, 0], m + [0, .20, 0], m + d + [0, .19, 0]], .20, .20, 7, .6, PLAIN, .5, .95, fine=lod == 0, caps=True)
    if lod == 0:
        rug(h, -.4, 2.5, 2.6, 1.4, .05, [(RED, 1, .5), (CREAM, .2, .6), (BLACK, .4, .4), (OCHRE, .3, .5), (BLUE, .9, .4), (OCHRE, .3, .5), (BLACK, .4, .4), (CREAM, .2, .6), (RED, 1, .5)])
        cushion(h, [.55, .17, 2.6], [.72, .44, .28], OLIVE, .45, .9, turn(.4) @ np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]], float))
        p = np.stack(np.meshgrid(np.linspace(-3.6, -1.9, 4), np.linspace(-2.2, .6, 4)), -1)      # a mat somebody is still weaving, its reeds loose at one end
        sheet(h, np.stack([p[..., 0], .045 + .02 * np.sin(p[..., 0] * 3 + p[..., 1] * 2), p[..., 1]], -1), MAT, PLAIN, .5, .8, flip=True, scale=.75)
        for i in range(9):
            z = g.uniform(.3, 1.5)
            tube(h, [[-3.5 + .19 * i, .06, .55], [-3.5 + .19 * i + g.normal(0, .06), .07, .9 + z * .5]], .016, 3, BUNDLE, PALE, .6)
    return h


# ------------------------------------------------------------ and where it all stands
class World:
    def __init__(self, land, near, top, walk, way, along, sheet_):
        self.land, self.near, self.top, self.walk, self.way, self.along, self.sheet = land, near, top, walk, way, along, sheet_
        a = np.linspace(-NEAR / 2, NEAR / 2, N)
        self.x, self.z = np.meshgrid(a, a)
        self.lamps = []

    def ground(self, p):
        """how high the ground or the water is under points (n, 3) or (n, 2)"""
        p = np.atleast_2d(p)
        return np.maximum(at(self.near, p[:, [0, -1]], NEAR), 0.)

    def on_way(self, s):
        i = np.interp(s, self.along, np.arange(len(self.along)))
        p = np.stack([np.interp(i, np.arange(len(self.way)), self.way[:, k]) for k in (0, 1)], -1)
        q = np.stack([np.interp(i + 1., np.arange(len(self.way)), self.way[:, k]) - np.interp(i - 1., np.arange(len(self.way)), self.way[:, k]) for k in (0, 1)], -1)
        d = unit(q)
        return p, d, np.stack([-d[..., 1], d[..., 0]], -1)

    def crowd(self, name, heaps, rows, until, seed=1, cell=48, sprite=None, size=1., cards='fray'):
        """heaps: one for each fineness. rows: x, y, z, yaw"""
        lods = []
        for i, h in enumerate(heaps):
            names = []
            if h is not None:
                v, n, t, c, uv = h.got()
                self.land.shape('%s_%d' % (name, i), v, n, t, 'woven', c, uv, kind=True)
                names.append('%s_%d' % (name, i))
                if h.cards:
                    v, n, t, c, uv = h.got(cards=True)
                    self.land.shape('%s_f%d' % (name, i), v, n, t, cards, c, uv, kind=True)
                    names.append('%s_f%d' % (name, i))
            lods.append(names)
        rows = np.asarray(rows, float)
        self.land.crowd(name, rows[:, :3], lods, until, size, rows[:, 3], seed=seed, cell=cell, sprite=sprite)

    def lone(self, name, heaps, until, where):
        lods = []
        for h in heaps:
            one = []
            v, n, t, c, uv = h.got(up=lambda v_: v_[:, 1] - self.ground(v_))
            one.append((v, n, t, 'woven', c, uv))
            if h.cards:
                v, n, t, c, uv = h.got(cards=True)
                one.append((v, n, t, 'fray', c, uv))
            lods.append(one)
        self.land.lone(name, where, lods, until)

    def roof(self, x, z, yaw, w, hi, long, base):
        """the shade a house throws"""
        m = turn(yaw)
        u = (self.x - x) * m[0, 0] + (self.z - z) * m[2, 0]
        v = (self.x - x) * m[0, 2] + (self.z - z) * m[2, 2]
        on = (np.abs(u) < long / 2 + .3) & (np.abs(v) < w + .1)
        self.top[on] = np.maximum(self.top, base + height(w + .15, hi + .2, v))[on]


def bridge(w, name, a, b, base=.72):
    """a long low arch: bundles lie side by side on hoops that stand in the water, and hoops along both sides keep one from falling in"""
    global g
    g = np.random.default_rng(int(a))
    L = b - a
    rise = .75

    def deck(s):
        f = np.clip((s - a) / L, 0, 1)
        up = np.minimum(f, 1 - f) * L * .078
        return base + rise * (1 - np.exp(-(up / rise) ** 1.5))
    heaps = []
    for lod in (0, 1):
        h = Heap()
        many = int(round(L / 2.9))
        ss = np.linspace(a, b, many + 1)
        fine = np.linspace(a - .8, b + .8, many * 2 + 1 if lod == 0 else many + 1)
        p, d, s = w.on_way(fine)
        y = deck(fine)
        wide = 1.75
        for k in range(-3, 4):                                 # the deck
            q = np.column_stack([p[:, 0] + s[:, 0] * k * .52, y - .23, p[:, 1] + s[:, 1] * k * .52])
            tube(h, q, .27, 6 if lod == 0 else 4, BUNDLE, OLD if k % 2 else PLAIN, .40 + .1 * g.random(), np.where(abs(k) == 3, .8, .45), side=(0, 1, 0), caps=True)
        c = np.linspace(-wide, wide, 5)
        net = np.stack([np.column_stack([p[:, 0] + s[:, 0] * k, y + .045 + .02 * np.cos(k / wide * 1.4) + .012 * g.normal(size=len(p)), p[:, 1] + s[:, 1] * k]) for k in c], 1)
        sheet(h, net, MAT, PLAIN, .46, np.array([.85, 1, 1, 1, .85])[None], flip=False, scale=.62)
        for e, fl in ((0, True), (-1, False)):
            sheet(h, np.stack([net[:, e], net[:, e] - [0, .10, 0]], 1), ROPE, OLD, .45, .8, flip=not fl)
        p, d, s = w.on_way(ss)
        y = deck(ss)
        for i in range(many + 1):                              # hoops across, under it
            o = np.array([s[i, 0], 0, s[i, 1]])
            c_ = arch(1.95, y[i] - .42 + 1.5, 25)
            line = np.array([p[i, 0], -1.5, p[i, 1]]) + c_[:, 1:2] * [0, 1, 0] + c_[:, 2:3] * o
            for half in (line[:13], line[::-1][:13]):
                bundle(h, half, .19, .15, 7, 1.0, PALE, .45, np.array([.8, .6, .4]), fine=lod == 0, side=(d[i, 0], 0, d[i, 1]))
        for sg in (-1, 1):                                     # and along both sides, a small one in each big one; they get higher to the middle
            for i in range(many):
                f = (i + .5) / many
                hi = .80 + .42 * np.sin(np.pi * f)
                pa, pb = (np.array([p[j, 0] + s[j, 0] * sg * wide, y[j] + .02, p[j, 1] + s[j, 1] * sg * wide]) for j in (i, i + 1))
                lean = np.array([s[i, 0], 0, s[i, 1]]) * sg * .10
                for q, r in ((1., .055), (.62, .038)):
                    if lod and q < 1:
                        continue
                    c_ = arch(q * .5, hi * q, 21)
                    line = (pa + pb) / 2 + (pb - pa) * c_[:, 2:3] * (.965 if q == 1 else 1) + c_[:, 1:2] * ([0, 1, 0] + lean)
                    line[[0, -1], 1] -= .12
                    if lod == 0:
                        tube(h, even(line, many=15 if q == 1 else 10), r, 5 if q == 1 else 4, BUNDLE, PLAIN, .55, 1.)
                        e = even(line, many=41)
                        for c in (4, 20, 36) if q == 1 else (20,):
                            tube(h, [e[c - 1], e[c + 1]], r * 1.28, 5, ROPE, OLD, .5, 1.)
                    else:
                        tube(h, even(line, many=9), r * 1.15, 4, BUNDLE, PLAIN, .5)
        heaps.append(h)
    for h, l_ in zip(heaps, (True, False)):                    # a thick bundle lies across at each end, where one steps on it
        for e, o in ((a - .72, -1), (b + .72, 1)):
            p, d, s = w.on_way(np.array(e))
            y = float(deck(e))
            for k, dy, r_ in ((0., -.07, .17), (.27, -.13, .15)):
                q = [np.array([p[0] + d[0] * o * k + s[0] * c, y + dy, p[1] + d[1] * o * k + s[1] * c]) for c in (-2.15, 0, 2.15)]
                bundle(h, q, r_, r_, 7, .7, PLAIN, .5, .95, fine=l_, caps=True)
    p, d, s = w.on_way(np.array([(a + b) / 2]))
    w.lone(name, heaps, [46, 700], [p[0, 0], 0, p[0, 1]])
    # one can walk on it, and it throws shade
    i = np.argmin(((w.x[..., None] - w.way[::1, 0]) ** 2 + (w.z[..., None] - w.way[::1, 1]) ** 2)[..., :], -1) if False else None
    gaps = np.arange(a - .8, b + .8, .2)
    p, d, s = w.on_way(gaps)
    y = deck(gaps)
    for k in np.arange(-1.9, 1.91, .2):
        q = p + s * k
        j = np.round((q / NEAR + .5) * (N - 1)).astype(int)
        w.walk[j[:, 1], j[:, 0]] = np.maximum(w.walk[j[:, 1], j[:, 0]], y + .05)
        if abs(k) < 1.8:
            w.top[j[:, 1], j[:, 0]] = np.maximum(w.top[j[:, 1], j[:, 0]], y - .02)
    return deck


def stage(w, foot, way, long, wide=2.0, y=.42):
    """planks over the water, on bundles"""
    h, far = Heap(), Heap()
    way = unit(np.asarray(way, float))
    side = np.array([-way[1], way[0]])
    P3 = lambda u, v, y_: np.array([foot[0] + way[0] * u + side[0] * v, y_, foot[1] + way[1] * u + side[1] * v])
    m = np.array([[side[0], 0, way[0]], [0, 1, 0], [side[1], 0, way[1]]])
    if np.linalg.det(m) < 0:
        m[:, 0] *= -1
    k = int(long / .235)
    for i in range(k):
        L = wide * g.uniform(.94, 1.06)
        box(h, P3((i + .5) * .235, g.normal(0, .03), y - .02 + g.normal(0, .006)), [L, .05, .205], WOOD, [PLAIN, PALE, OLD][g.integers(3)], g.uniform(.38, .62), 1., m)
    box(far, P3(long / 2, 0, y - .02), [wide, .05, long], WOOD, PLAIN, .45, 1., m)
    for v in (-wide * .38, wide * .38):
        for q, l_ in ((h, True), (far, False)):
            bundle(q, [P3(-.2, v, y - .17), P3(long * .5, v, y - .17), P3(long + .12, v, y - .17)], .13, .13, 6, 1., PLAIN, .4, .6, fine=l_, caps=True)
        for u in np.arange(.8, long + .1, 1.7):
            for q, l_ in ((h, True), (far, False)):
                bundle(q, [P3(u, v * 1.32, -1.6), P3(u, v * 1.32, -.5), P3(u, v * 1.32, y + (.55 if u > long - 1.2 else .1))], .12, .10, 6, .8, PALE, .45, .85, fine=l_, caps=True)
    p = np.stack(np.meshgrid(np.arange(0, long, .2), np.arange(-wide / 2, wide / 2 + .1, .2)), -1).reshape(-1, 2)
    q = np.array(foot) + p[:, :1] * way + p[:, 1:] * side
    j = np.round((q / NEAR + .5) * (N - 1)).astype(int)
    for t_ in (w.walk, w.top):
        t_[j[:, 1], j[:, 0]] = np.maximum(t_[j[:, 1], j[:, 0]], y)
    return h, far


def build(w, HALL, SETS, HOMES, BRIDGES, TUNNEL, arid):
    global g
    fray = w.sheet.box('fray')
    land = w.land
    # the great hall: its far end looks to where the sun goes down
    yaw = np.arctan2(-SETS[1], SETS[0])
    base = float(at(w.near, np.array([HALL]), NEAR)[0])
    W, HI, LONG = 4.3, 7.0, 30.
    halls = [house(W, HI, LONG, 9, lod, .42, fray, True, 5, light=.5, old=.12) for lod in (0, 1, 2)]
    w.crowd('hall', halls, [[HALL[0], base, HALL[1], yaw]], [42, 120, 1200], cell=1)
    w.roof(HALL[0], HALL[1], yaw, W, HI, LONG, base)
    land.told['hall'] = [float(HALL[0]), base, float(HALL[1]), float(SETS[0]), float(SETS[1]), LONG / 2 - .55, W - .1, HI - .165]
    w.lamps.append([HALL[0], base + 1.3, HALL[1], 4.6])
    for u in (-9., 9.):
        w.lamps.append([HALL[0] + SETS[0] * u, base + 3.0, HALL[1] + SETS[1] * u, 3.])
    # the houses of the people here: three kinds
    kinds = [dict(w=1.75, hi=2.75, long=7.2, ribs=5, seed=11, light=.5, old=.2), dict(w=1.55, hi=2.45, long=5.6, ribs=5, seed=12, light=.42, old=.45, door_back=True), dict(w=1.95, hi=2.95, long=5.2, ribs=4, seed=13, light=.55, old=.1, open_front=True)]
    for k, o in enumerate(kinds):
        o = dict(o)
        a = [o.pop('w'), o.pop('hi'), o.pop('long'), o.pop('ribs')]
        mine = [x for x in HOMES if x[3] == k]
        rows = [[x, float(at(w.near, np.array([[x, z]], float), NEAR)[0]) + .02, z, yw] for x, z, yw, _ in mine]
        w.crowd('home%d' % k, [house(*a, lod, .15, fray, False, **o) for lod in (0, 1, 2)], rows, [30, 85, 900], cell=1, seed=40 + k)
        for x, y, z, yw in rows:
            w.roof(x, z, yw, a[0], a[1], a[2], y)
            w.lamps.append([x, y + 1.1, z, 1.1])
    for i, (a, b) in enumerate(BRIDGES):
        bridge(w, 'bridge%d' % i, a, b)


def furnish(w, HALL, SETS, HOMES, BRIDGES, TUNNEL, arid, boats, STAGES):
    """boats, lanterns, bundles along the way, stages, the tunnel"""
    global g
    fray = w.sheet.box('fray')
    land = w.land
    g = np.random.default_rng(21)
    # boats
    floats = lambda x, z, yw, L: min(float(np.minimum(at(w.wet, p_[None], NEAR)[0], -at(w.isles, p_[None], NEAR)[0]) - np.maximum(at(w.dam, p_[None], NEAR)[0], -.5) - .5) for u_ in (-.48, -.25, 0, .25, .48) for p_ in [np.array([x + np.cos(yw) * L * u_, z - np.sin(yw) * L * u_])])
    for i, (x, z, yw, k) in enumerate(boats):                  # none may lie on land: it drifts off until it floats
        L = (6.2, 6.8, 10.6)[k]
        r = np.array([(floats(x + a_, z + b_, yw + c_, L) > .35, -np.hypot(a_, b_) - abs(c_) * 2, a_, b_, c_) for a_ in np.arange(-6, 6.1, .75) for b_ in np.arange(-6, 6.1, .75) for c_ in (-.4, 0, .4)])
        ok = r[r[:, 0] > 0]
        assert len(ok), (x, z)
        b_ = ok[np.argmax(ok[:, 1])]
        if abs(b_[2:]).max() > .1:
            print('boat', i, 'moved', b_[2:].round(2))
        boats[i] = (x + b_[2], z + b_[3], yw + b_[4], k)
    kinds = [('mashoof', dict(long=6.2, wide=1.0, deep=.30, prow=.95, stern=.62)), ('loaded', dict(long=6.8, wide=1.15, deep=.32, prow=1.0, stern=.70, load=1)), ('tarada', dict(long=10.6, wide=1.25, deep=.40, prow=2.05, stern=1.15, studs=True))]
    for k, (name, o) in enumerate(kinds):
        rows = [[x, .0, z, yw] for x, z, yw, kk in boats if kk == k]
        w.crowd(name, [boat(lod=l_, **o) for l_ in (0, 1)], rows, [26, 260], seed=50 + k, cell=1, sprite=(1, 0))
    weed = w.sheet.box('weed')
    w.crowd('buffalo', [buffalo(0, weed), buffalo(1, weed)], [[x, .02 if not dry_ else float(w.ground([[x, 0, z]])[0]) + .12, z, yw] for x, z, yw, dry_ in w.buffaloes], [24, 260], seed=64, cell=1, cards='weed')
    rows = [[x, float(w.ground([[x, 0, z]])[0]), z, yw] for x, z, yw in w.yards]
    w.crowd('yard', [yard(0), yard(1)], rows, [24, 160], seed=66, cell=1)
    for x, y, z, yw in rows:
        w.lamps.append([x, y + .55, z, 1.5])
    # stages
    hs = [stage(w, *o) for o in STAGES]
    for i, (h, f) in enumerate(hs):
        w.lone('stage%d' % i, [h, f], [30, 220], [STAGES[i][0][0], 0, STAGES[i][0][1]])
    # bundles laid along both edges of the way
    rows = []
    in_bridge = lambda s: any(a - 1.4 < s < b + 1.4 for a, b in BRIDGES)
    s = 0.
    on_isle = lambda p: at(w.isles, p[None], NEAR)[0] > -1.
    for sg in (-1, 1):
        s = 6.
        while s < w.along[-1] - 6:
            p, d, o = w.on_way(np.array(s))
            q = p + o * sg * 1.98
            if not in_bridge(s) and at(arid, q[None], NEAR)[0] < -3 and not on_isle(q) and np.abs(q).max() < 250:
                y = float(at(w.near, q[None], NEAR)[0])
                rows.append([q[0], max(min(y, .62), .42) + g.normal(0, .02), q[1], np.arctan2(-d[1], d[0]) + (np.pi if g.random() < .5 else 0)])
            s += 3.45
    # and piles of them, cut and dry, waiting for a boat
    for x, z, yw, n in w.piles:
        y0 = float(w.ground([[x, 0, z]])[0])
        m = turn(yw)
        for r in range(n):
            for c in range(n - r):
                q = m @ np.array([g.normal(0, .12), .16 + .28 * r, (c - (n - r - 1) / 2) * .345])
                rows.append([x + q[0], y0 + q[1], z + q[2], yw + g.normal(0, .02)])
    w.crowd('log', [log(0), log(1)], rows, [18, 130], seed=60, cell=8)
    # lanterns: bowed over the way, never two side by side
    rows = []
    s, sg = 34., 1
    h0, hang = pole(0)
    while s < w.along[-1] - 20:
        p, d, o = w.on_way(np.array(s))
        q = p + o * sg * 2.12
        if not in_bridge(s) and np.abs(q).max() < 235 and not (TUNNEL[0] - 1 < s < TUNNEL[1] + 1):
            y = max(float(at(w.near, q[None], NEAR)[0]), .25)
            v = -o * sg
            yw = np.arctan2(-v[1], v[0]) + g.normal(0, .25)
            rows.append([q[0], y, q[1], yw])
        s += g.uniform(13, 18)
        sg = -sg
    for x, z, yw in w.poles:
        rows.append([x, float(w.ground([[x, 0, z]])[0]), z, yw])
    for x, y, z, yw in rows:
        w.lamps.append(list(np.array([x, y, z]) + turn(yw) @ hang) + [1.])
    w.crowd('pole', [h0, pole(1)[0]], rows, [24, 420], seed=61, cell=1)
    tunnel(w, TUNNEL)
    land.told['lamps'] = np.round(np.array(w.lamps, float), 2).tolist()


def tunnel(w, TUNNEL):
    """living reeds, bent over the way from both sides and tied together"""
    global g
    g = np.random.default_rng(31)
    a, b = TUNNEL
    hs = [Heap(), Heap()]
    leaves = [Heap(), Heap()]
    many = int(round((b - a) / 2.5))
    mids = np.linspace(a, b, many + 1)
    for i, s in enumerate(mids):
        p, d, o = w.on_way(np.array(s))
        wide, hi = 2.35 + g.normal(0, .06), 3.55 + .25 * np.sin(i * 1.7) + (.25 if i in (0, many) else 0)
        c = arch(wide, hi, 33)
        o3, d3 = np.array([o[0], 0, o[1]]), np.array([d[0], 0, d[1]])
        line = np.array([p[0], .30, p[1]]) + c[:, 1:2] * [0, 1, 0] + c[:, 2:3] * o3 + d3 * (.16 * np.sin(np.linspace(0, 3.1, 33)) * g.normal())[:, None]
        for half in (line[:18], line[::-1][:18]):
            for l_, h in enumerate(hs):
                bundle(h, half, .15, .075, 6, .85, OLIVE if g.random() < .45 else PLAIN, .45, np.array([.7, .5, .4]), fine=l_ == 0, side=d3)
    # sheets of leaves over them, each from one side over the top and down a little on the other
    pics = [w.sheet.box('reed%d' % k) for k in range(4)]
    s = a - .6
    k = 0
    while s < b + .6:
        for sg in (-1, 1):
            p, d, o = w.on_way(np.array(s + (.45 if sg > 0 else 0)))
            o3, d3 = np.array([o[0], 0, o[1]]) * sg, np.array([d[0], 0, d[1]])
            c = arch(2.62 + g.normal(0, .05), 3.95 + g.normal(0, .12), 60)[::-1]
            reach = g.uniform(.60, .74)
            q = even(c[:int(60 * reach)], many=7)
            line = np.array([p[0], .05, p[1]]) + q[:, 1:2] * [0, 1, 0] + q[:, 2:3] * o3
            l, t, r, bb = pics[k % 4]
            wd = d3 * g.uniform(1.05, 1.3)
            net = np.stack([line - wd, line + wd], 1)
            nrm = unit(np.cross(np.gradient(line, axis=0), d3))
            nrm *= np.sign((nrm * (line - [p[0], 1., p[1]])).sum(1, keepdims=True))
            f = np.linspace(0, 1, 7)
            uv = np.stack([np.stack([np.full(7, l), bb + (t - bb) * f], 1), np.stack([np.full(7, r), bb + (t - bb) * f], 1)], 1)
            j = np.arange(14).reshape(7, 2)
            tt = np.concatenate([np.stack([j[:-1, 0], j[:-1, 1], j[1:, 1]], -1), np.stack([j[:-1, 0], j[1:, 1], j[1:, 0]], -1)])
            col = np.stack([np.full(14, .75), np.repeat(f ** 3 * .12, 2), np.repeat(f, 2), np.ones(14)], 1)
            leaves[0].cards.append((net.reshape(-1, 3), np.repeat(nrm, 2, 0), tt, col, uv.reshape(-1, 2)))
            k += 1
        s += .92
    mid, _, _ = w.on_way(np.array((a + b) / 2))
    where = np.array([mid[0], 0, mid[1]])
    lods = []
    for h in hs:
        v, n, t, c, uv = h.got(up=lambda v_: v_[:, 1] - w.ground(v_))
        v2, n2, t2, c2, uv2 = leaves[0].got(cards=True)
        lods.append([(v, n, t, 'woven', c, uv), (v2, n2, t2, 'bent', c2, uv2)])
    w.land.lone('tunnel', where, lods, [40, 400])
    # its shade: closed, with torn places where the sun falls in
    q = np.stack([w.x, w.z], -1)
    ss = np.linspace(a, b, 160)
    p, d, o = w.on_way(ss)
    from landkit import noise
    for u in np.arange(-2.6, 2.61, .25):
        c = p + o * u
        j = np.round((c / NEAR + .5) * (N - 1)).astype(int)
        hole = noise(c * [1.0, 1.0], 2.1, 91, 2) > .17
        top = height(2.7, 3.9, np.array(u))
        w.top[j[:, 1], j[:, 0]] = np.where(hole, w.near[j[:, 1], j[:, 0]], np.maximum(w.top[j[:, 1], j[:, 0]], .3 + top))

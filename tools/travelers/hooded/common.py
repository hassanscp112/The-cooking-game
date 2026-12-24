"""What the hooded ones share: the hood with nothing in it, mitten hands, boots, sleeves, trousers, belts."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from tailor import *  # noqa

OUT = sys.argv[1] if len(sys.argv) > 1 else '.'
BRASS, IRON, ROPE, STRAW = hexc('#a98a4a'), hexc('#7d7a75'), hexc('#a08455'), hexc('#b39a5c')


# ------------------------------------------------------------ the hood
# z low, z top, y low, y wide, y top, half width, shape (1.2 a pointed window, 2 round), all seen from the head's joint
PEAKED = np.array([[-5.0, -11.0, -2.5, 15, 31.0, 11.6, 1.45],
                   [-11.6, -18.5, -3.5, 15, 32.4, 12.0, 1.30],
                   [-13.8, -22.2, -6.0, 15, 35.2, 14.0, 1.30],
                   [-11.0, -18.6, -8.0, 15, 38.2, 15.8, 1.42],
                   [-4.0, -7.0, -9.5, 14, 41.6, 17.4, 1.5],
                   [3.0, 5.0, -10.0, 13, 43.0, 18.2, 1.5],
                   [8.5, 16.0, -9.0, 12, 39.0, 17.2, 1.45],
                   [13.5, 24.0, -6.0, 11, 31.5, 14.4, 1.5],
                   [17.0, 27.5, -1.0, 10, 23.0, 10.0, 1.6],
                   [20.0, 27.0, 4.0, 10, 16.0, 5.2, 1.7],
                   [23.5, 23.6, 9.49, 9.5, 9.51, .02, 1.8]])


def ring(row, a):
    z0, z1, y0, yw, y1, rx, q = row
    s, c = np.sin(a), -np.cos(a)
    x = rx * np.sign(s) * (1 - np.abs(c) ** q) ** (1 / (1 + .5 * abs(q - 1) ** .5 * np.sign(q - 1) + .5 * (q - 1)))
    x = np.where(np.abs(s) < 1e-9, 0, x)
    y = np.where(c > 0, yw + (y1 - yw) * np.abs(c), yw - (yw - y0) * np.abs(c))
    return np.stack([x, y, z0 + (z1 - z0) * (c + 1) / 2], 1)


def hood_net(f, table=PEAKED, nu=96, nv=56, rows=None):
    """column 0 is under the chin; the first rows lie inside the opening"""
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(table[:, [1, 4, 5]], axis=0), axis=1) * .7 + 1.2)])
    Q = curve(k, table, np.linspace(0, k[-1], nv))
    a = np.arange(nu) / nu * 2 * np.pi
    P = np.stack([ring(q, a) for q in Q])
    return P * f.skull + f.where['head'], np.interp(np.linspace(0, k[-1], nv), k, np.arange(len(table)))


def horn_net(f, table, nu=96, nv=64, at='head'):
    """a hood that goes on as a horn: every row a section across it. height, depth (z) of its middle, how far it leans (0 an upright window
    that looks forward, 90 lies flat, more: goes on forward), how far down, how far up, half width, shape. Row 2 is the rim"""
    T = np.asarray(table, float)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(T[:, [0, 1, 5]], axis=0), axis=1) + 1.2)])
    Q = curve(k, T, np.linspace(0, k[-1], nv))
    a = np.arange(nu) / nu * 2 * np.pi
    s, c = np.sin(a), -np.cos(a)
    P = []
    for y, z, lean, lo, hi, rx, q in Q:
        x = rx * np.sign(s) * (1 - np.abs(c) ** q) ** (1 / max(q, 1.2))
        u = np.where(c > 0, hi, lo) * c
        P.append(np.stack([np.where(np.abs(s) < 1e-9, 0, x), y + u * np.cos(np.radians(lean)), z - u * np.sin(np.radians(lean))], 1))
    return np.array(P) * f.skull + f.where[at], np.interp(np.linspace(0, k[-1], nv), k, np.arange(len(T)))


def hood(f, paint, table=PEAKED, cols=16, rows=11, hold=.2, slack=1.05, tip=None, change=None, drape=True, frames=130, glow=1., at_='head', horn=False, **k):
    """change(P, r): bends the net into another hood before it falls; r counts the rows of the table. hold, slack: a number, or a function
    of r. at_: the bone of the head that is in it. horn: the table is one for horn_net"""
    P, r = horn_net(f, table, at=at_) if horn else hood_net(f, table)
    if at_ != 'head' and not horn:
        P = P - f.where['head'] + f.where[at_]
    hold, slack = (q(r) if callable(q) else q for q in (hold, slack))
    if change is not None:
        P = change(P, r)
    if drape:
        rim = step(3.4, 2.4, r)
        H = np.maximum(rim * .97, hold)[:, None] * np.ones(P.shape[1])
        P = f.fall('hood' + at_, P, True, hold=H, wide=(1 + (slack - 1) * (1 - rim))[:, None], long=(1 + (slack - 1) * (1 - rim))[:, None], frames=frames, bend=.00012,
                   gap=.9, own=0., wind=25., g=700.)
    P[-1] = P[-1].mean(0)
    at = np.interp
    q = f.wear(P, True, cols, rows, paint, lambda X: f.w_hood(X, None if tip is None else tip(X), at_), keep_rows=[int(np.argmin(np.abs(r - 1))), int(np.argmin(np.abs(r - 2)))],
               shade=lambda X, s, t: at(t * (len(r) - 1), np.arange(len(r)), at(r, [0, 1, 1.9, 2.4], [0, .30, .92, 1])),
               glow=lambda X, s, t: glow * at(t * (len(r) - 1), np.arange(len(r)), at(r, [0, 1, 2, 3, 4], [0, 1., .7, .14, 0])), **k)
    q.rim = float(np.interp(2.75, r, np.linspace(0, 1, len(r)))) * q.long                 # where the rolled edge is sewn down, in cm
    # what is in the hood: nothing. A black end to the lining, so that no ray of light finds the cloth behind it
    R0 = P[0][::8]
    m = R0.mean(0)
    n = len(R0)
    v = np.concatenate([m + (R0 - m) * 1.14 + (0, 0, .7), m + (R0 - m) * .6 + (0, 0, 7.), [m + (0, 0, 9.)]])
    i = np.arange(n)
    j = (i + 1) % n
    t = np.concatenate([np.stack([i, j, j + n], 1), np.stack([i, j + n, i + n], 1), np.stack([i + n, j + n, np.full(n, 2 * n)], 1)])
    if np.cross(v[t[0, 1]] - v[t[0, 0]], v[t[0, 2]] - v[t[0, 0]])[2] > 0:
        t = t[:, ::-1]
    f.parts.append(Part(v, t, np.zeros((len(v), 2)), f.weights(len(v), **{at_: 1.}), None, shade=0.))
    return q


# ------------------------------------------------------------ hands and feet
def mitten(f, colour, scan='leather', seam=.62, size=1., cuff=None, other=None):
    """one block for the fingers, one fat thumb (the same outline as the cook's hands)"""
    W, A, T = (f.where[b] for b in ('hand_R', 'finger_a_R', 'thumb_a_R'))
    d = unit(A - W)
    s = unit(np.cross(d, np.cross((0, 0, -1.), d)))                  # towards the thumb
    n = np.cross(d, s)
    n = -n if n[0] > 0 else n                                         # towards the palm
    own = lambda p: np.stack([(p - W) @ d, (p - W) @ s, (p - W) @ n], -1) / size

    def shape(p):
        q = own(p)
        palm = box(q, (5.2, 0, 0), (4.6, 4.0, 1.9), 1.7)
        fing = box(q, (11.8, -.2, .4), (4.6, 3.8, 1.7), 1.6)
        wrist = cone(q, (-5, 0, 0), (2., 0, 0), 2.4, 2.6)
        th = smin(cone(q, (2.6, 2.8, .4), (6.4, 5.2, .8), 1.6, 1.45), cone(q, (6.4, 5.2, .8), (9.4, 5.7, 1.3), 1.45, 1.25), .5)
        return smin(smin(smin(palm, fing, 1.6), wrist, 2.), th, 1.) * size

    def paint(a, colour=colour):
        q = own(a['p'] * [np.sign(a['p'][:, :1].mean()), 1, 1])
        c = leather(a['p'], a['n'], colour, scan, sq=.07)
        edge = np.abs(q[:, 2] - .3) < .42                              # sewn together along the side
        c = pick(edge & (q[:, 0] > 1), c * seam, c)
        c = over(c, np.asarray(colour) * 1.35, step(12, 17, q[:, 0]) * step(-.5, -2., q[:, 2]) * .35)
        if cuff is not None:
            c = pick(q[:, 0] < 2.2, leather(a['p'], a['n'], cuff, scan) * np.where((q[:, 0] / 1.1) % 1 < .3, .7, 1.)[:, None], c)
        return over(c, hexc('#2e2118'), step(2., -3, q[:, 0]) * .5)

    def w(v):
        q = own(v)
        th = step(3.6, 4.7, q[:, 1]) * step(1, 3.6, q[:, 0])
        fi = step(8.6, 11.4, q[:, 0]) * (1 - th)
        return f.weights(len(v), thumb_a_R=th, finger_a_R=fi, hand_R=1 - th - fi)
    r = 24 * size
    return f.both(solid(shape, W - (r, r, r * .7), W + (r, r * .6, r * .7), .42, 190, 72, w, paint, crease=50), None if other is None else lambda a: paint(a, other))


def boot(f, colour, sole='#2f211a', high=26., wide=1., toe=1., size=100, paint=None, scan='leather_old', top=1., round_=1., m=9, lip=True, other=None, **k):
    """a simple boot; high: where the leg goes in; top: how wide it is there; toe: how long; round_: how full in front"""
    F, z = f.where['foot_R'], f.foot
    x, W = F[0], wide * z
    a = np.arange(m) / m * 2 * np.pi + np.pi / m
    s, c = np.sin(a), np.cos(a)
    R = []
    H = high
    for y, r, zz in ((H, 6.3 * top, 3.2), (lerp(H, 14 * z, .45), 5.9 * lerp(top, 1, .5), 3.4), (14 * z, 5.2, 3.4), (10 * z, 5.3, 3.2)):    # the shaft
        R.append(np.stack([x + r * W * s, np.full(m, y), zz * z + r * W * 1.08 * c], 1))
    for zz, y, r, h, tilt in ((2.2, 5.6, 5.3, 4.7, 1.2), (-3.4, 5.2, 5.4, 4.6, .45), (-8.8, 4.3, 5.7, 3.6, .15), (-14.0, 3.6, 5.1, 2.8 * round_, 0), (-17.4, 2.9, 2.8, 1.5 * round_, 0)):    # and on into the foot
        R.append(np.stack([x + .3 + r * W * s, np.maximum(y - h * c, 1.) * z, np.full(m, zz * z * toe) + h * z * c * tilt], 1))
    R = np.array(R)
    v, t = rings(R)
    g = np.linspace(0, 2 * np.pi, 13)[:-1]
    out = np.stack([x + .3 + np.sin(g) * W * (6.2 + .3 * np.cos(g)), np.zeros(12), z * (-5.2 * toe - 1. + np.cos(g) * -(13.6 * toe))], 1)
    out[:, 2] += 1.6 * z
    p1, p2 = out.copy(), out.copy()
    p1[:, 1], p2[:, 1] = 0, 2.5 * z
    p2[:, 0] = x + .3 + (p2[:, 0] - x - .3) * .96
    pieces = [(v, t, 0), (*lump(np.concatenate([p1, p2]))[:2], 1)]
    if lip and high > 20:
        q = [np.stack([x + r * W * s, np.full(m, y), 3.2 * z + r * W * 1.08 * c], 1) for y, r in ((H - 5.5, 6.4 * top), (H - 5.2, 7.0 * top), (H + .6, 7.3 * top), (H + .8, 5.4 * top), (H - 2, 4.6 * top))]
        pieces.append((*rings(np.array(q)), 2))

    def base(a, colour=colour):
        p = a['p'] * [np.sign(a['p'][:, :1].mean()), 1, 1]
        q = (p - (x, 0, 0)) / z
        u, v = flat(p, a['n'])
        c = np.asarray(colour) * photo(scan, u, v, 34) ** 1.2 * (1 + .09 * (rand(np.floor(u / 2.7), np.floor(v / 2.7)) * 2 - 1))[:, None]
        c = pick(np.abs(q[:, 1] - (12.5 + .35 * q[:, 2])) < .5, c * .6, c)
        c = over(c, np.asarray(colour) * 1.4, step(6, 9, q[:, 1]) * step(-4, -9, q[:, 2]) * .45)
        if paint is not None:
            c = paint(c, q, a)
        c = pick(a['id'] > 1.5, c * 1.18, c)
        c = pick(np.abs(a['id'] - 1) < .3, hexc(sole) * (1 + .25 * (rand(np.floor(u / 1.6), 1.) - .5))[:, None], c)
        return over(c, hexc('#3b2b1d'), step(8, 1, q[:, 1] + 5 * (noise(p, .3) - .5)) * .55)

    def w(v):
        q = (v - (x, 0, 0)) / z
        t = step(-7, -11, q[:, 2]) * step(12, 8, q[:, 1])
        leg = step(10, 16, q[:, 1])
        return f.weights(len(v), toe_R=t * (1 - leg), knee_R=leg, foot_R=(1 - t) * (1 - leg))
    return f.both(made(pieces, size, w, base, crease=46), None if other is None else lambda a: base(a, other))


def bag(f, at, look, h, colour, flap, w, strap=BRASS, size=72, sag=1.15, **k):
    """a small bag that hangs: its middle, where it looks, half its size"""
    R = frame(look)
    a, b, d = h
    body = [(x * a * (sag if y < 0 else .92), y * b * (1 if abs(x) < .8 or y > 0 else .86), z * d * (sag if y < 0 else .8)) for x in (-1, -.55, .55, 1) for y in (-1, -.55, 1) for z in (-1, 1) if not (abs(x) == 1 and y == -1)]
    top = [(x * a * 1.12, y, z) for x in (-1, 1) for y, z in ((b * 1.04, -d * .9), (b * 1.10, d * .5), (b * .85, d * 1.25), (b * .05, d * 1.42), (b * .02, d * 1.05))] + [(0, -b * .22, d * 1.40), (0, -b * .22, d * 1.08)]
    s = min(a * .2, 1.3)
    tongue = [(x * s, y, z) for x in (-1, 1) for y, z in ((b * .55, d * 1.30), (b * .55, d * 1.55), (-b * .52, d * 1.55), (-b * .52, d * 1.35))]
    v = [lump(p, R, at) + (i,) for i, p in enumerate((body, top, tongue))]
    v = [(x[0], x[1], x[3], x[2]) for x in v]

    def paint(q):
        o = (q['p'] - at) @ R
        c = pick(q['id'] < .5, leather(o, q['n'] @ R, colour), leather(o, q['n'] @ R, flap))
        c = pick((np.abs(q['id'] - 1) < .3) & (o[:, 1] < b * .16 - np.abs(1 - np.abs(o[:, 0]) / a) * b * .22), c * .6, c)
        c = pick(q['id'] > 1.5, leather(o, q['n'] @ R, hexc('#3f2718')), c)
        return pick((q['id'] > 1.5) & (np.abs(o[:, 1] + b * .28) < b * .13), np.asarray(strap) * np.ones_like(c), c)
    return f.put(made(v, size, w, paint, crease=40, **k))


# ------------------------------------------------------------ sleeves and trousers
def sleeve(f, paint, rad=(5.4, 6.2, 6.0, 5.8, 5.8, 6.2), to=.86, slack=1.16, cols=9, rows=8, lays=True, other=None, cap=False, start=None, **k):
    """falls in rings over the arm; the open end is turned in and dark. cap: goes up over the shoulder, for one without a cape on it. start: only from there on, 0 the elbow, 1 the wrist, under another sleeve"""
    A, E, W = (f.where[b] for b in ('arm_R', 'elbow_R', 'hand_R'))
    a, b = E - A, W - E
    path = [A - unit(a) * 2.5, A + a * .28, A + a * .62, E, E + b * .5, E + b * to]
    if cap:
        path[0] = A + a * .04
        path, rad = [A + (-6.5, 1.0, 0), A + (-2.6, .6, 0)] + path, [rad[0] * .74, rad[0] * .97] + list(rad)
    if start is not None:
        path, rad = [E + b * lerp(start, to, x) for x in (0, .5, 1)], rad[-3:]
    P = limb(path, rad, 40, 44)
    t = np.linspace(0, 1, 44)
    H = np.maximum(step(.05, 0, t), step(.86, .95, t) * .9)[:, None] * np.ones(40)
    P = f.fall('sleeve', P, True, hold=H, long=1 + (slack - 1) * (step(.03, .2, t) * step(1, .85, t))[:, None], bend=.0002, gap=.8, frames=110, g=500., own=1.1)
    end = P[-1:]
    m = end.mean(1, keepdims=True)
    P = np.concatenate([P, m + (end - m) * .93 - unit(b) * .6, m + (end - m) * .62 - unit(b) * 3.])          # turned in
    L = len(P)
    shade = lambda X, s, u: np.interp(u * (L - 1), [0, L - 3, L - 2, L - 1], [1, 1, .55, .08])
    q = garment(P, True, cols, rows, paint, lambda X: f.w_arm(X), shade=shade, keep_rows=[L - 3, L - 2], **k)
    f.both(q, other)
    if lays:
        for x in (1, -1):
            f.under.cloth(P[:-2] * [x, 1, 1], True, .7)
    return q


def trousers(f, paint, rad=(7.6, 7.0, 6.6, 6.4, 6.0, 5.6), start=.45, low=17., slack=1.18, cols=8, rows=7, lays=True, other=None, **k):
    T, K, F = (f.where[b] for b in ('thigh_R', 'knee_R', 'foot_R'))
    e = lerp(K, F, np.clip((K[1] - low) / (K[1] - F[1]), 0, 1))
    path = [lerp(T, K, start), lerp(T, K, .8), K, lerp(K, e, .35), lerp(K, e, .7), e]
    P = limb(path, rad, 36, 40)
    t = np.linspace(0, 1, 40)
    H = np.maximum(step(.05, 0, t), step(.9, .97, t) * .9)[:, None] * np.ones(36)
    P = f.fall('leg', P, True, hold=H, long=1 + (slack - 1) * (step(.03, .2, t) * step(1, .85, t))[:, None], bend=.0002, gap=.8, frames=110, g=500., own=1.1)
    q = garment(P, True, cols, rows, paint, lambda X: f.w_leg(X), **k)
    f.both(q, other)
    if lays:
        for x in (1, -1):
            f.under.cloth(P * [x, 1, 1], True, .5)
    return q


# ------------------------------------------------------------ belts, straps, ropes
def band(f, y, rx, rf, rb, high, paint, w, thick=1.3, tilt=0., cols=16, dots=1., at=(0, 0, 0)):
    """a belt: lies on whatever is there"""
    t = np.arange(48) / 48 * 2 * np.pi
    rows = []
    for dy, g in ((high / 2, -.6), (high / 2 - .3, thick), (-high / 2 + .3, thick), (-high / 2, -.6)):
        z = np.cos(t)
        rows.append(np.stack([(rx + g) * np.sin(t), y + dy + tilt * np.sin(t), np.where(z > 0, rb + g, rf + g) * z], 1) + at)
    P = np.repeat(np.array(rows), 1, 0)
    return garment(P, True, cols, 3, paint, w, dots=dots)


def girth(P, y, high=4.):
    """how wide a fallen garment is at some height: half width, front, back"""
    q = P.reshape(-1, 3)
    q = q[np.abs(q[:, 1] - y) < high]
    return np.abs(q[:, 0]).max(), -q[:, 2].min(), q[:, 2].max()


def belt(f, P, y, high, colour, w=None, thick=.5, lay=1.3, at=None, cols=14, stitched=True):
    """a leather belt on a fallen garment. Gives where its middle in front is"""
    rx, rf, rb = girth(P, y, high * .6)
    if w is None:
        w = lambda X: f.weights(len(X), hips=.55, spine=.45)

    def paint(a):
        c = np.asarray(colour) * photo('leather', a['u'], a['v'], 30) ** .8
        if stitched:
            c = pick(stitches(a['u'], a['v'], 2.0, 2.0, .4) | stitches(a['u'], a['v'], high + .7, 2.0, .4), hexc('#8a6a42'), c)
        return c
    q = band(f, y, rx + thick, rf + thick, rb + thick, high, paint, w, thick=lay, cols=cols)
    f.put(q)
    return V3(0, y, -rf - thick - lay)


def strap(f, points, r, colour=ROPE, gap=None, n=26, m=5, paint=None, w=None, turn=2.4, size=64, close=False):
    """a rope laid over everything that is on already: through these points, drawn onto the cloth"""
    P = np.asarray(points, float)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    P = f.on(curve(k, P, np.linspace(0, k[-1], n)), r * .55 if gap is None else gap)
    P[1:-1] = (P[:-2] + P[1:-1] * 2 + P[2:]) / 4
    v, t, own = rope(P, [r] * n, m)
    f.put(made([(v, t, 0, own)], size, w or (lambda X: f.weights(len(X), chest=1.)), paint or (lambda a: twisted(a['q'], colour, turn)), crease=60))
    return P

"""What the people of the village share, on top of ../hooded/common.py: aprons, leaves, things that dangle from a belt, wooden clogs."""
import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'hooded'))
from common import *  # noqa

LINEN, STRING, WOOD, COPPER = hexc('#a89c80'), hexc('#a89468'), hexc('#8a6640'), hexc('#a3623a')


def body_cloth(f, key, table, paint, yb=None, deep=1.6, n=8, seed=1., cols=18, rows=10, nu=112, nv=64, front=0., mid=.3, **o):
    """what it wears on the body: one piece from the neck down. yb: where the belt draws it in. front: so much smoother under an apron"""
    P, Q = around(table, nu, nv)
    flat_ = P.copy()
    P = pleats(P, [(0, 0), (.45, .1), (1, deep)], n, seed)
    if front:
        under = step(.25, -.35, P[..., 2:3] / np.maximum(np.linalg.norm(P[..., [0, 2]], axis=-1, keepdims=True), 1e-6))
        P = P + (flat_ - P) * under * front
    t = np.linspace(0, 1, nv)
    H = step(.06, 0, t)
    if yb is not None:
        H = np.maximum(H, np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5)
    P = f.fall(key, P, True, hold=H[:, None] * np.ones(nu), bend=.004, gap=1.1)
    f.wear(P, True, cols, rows, paint, lambda X: f.w_trunk(X, mid), hem='bottom', tight=.2, **o)
    return P


def apron(f, net, table, paint, yb, key='apron', cols=9, rows=9, out=1.6, lap=12.5, gap=1.7, wave=.7, over_=None, **o):
    """table: height, half its width. Goes round the front of what is under it. Gives its net"""
    A = np.asarray(table, float)
    Q = curve(-A[:, 0], A, np.linspace(-A[0, 0], -A[-1, 0], 48))
    x, t = np.linspace(-1, 1, 44), np.linspace(0, 1, 48)
    P = np.zeros((48, 44, 3))
    low = net[..., 1].min() + 3.                                        # it may hang lower than what is under it
    for j, (y, half) in enumerate(Q):
        gx, gf, _ = girth(net.reshape(-1, 3), max(y, low), 3)
        g = np.linspace(-1.7, 1.7, 220)
        e = np.stack([(gx + out) * np.sin(g), -(gf + out) * np.cos(g)], 1)
        k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(e, axis=0), axis=1))])
        k -= k[-1] / 2
        P[j] = np.stack([np.interp(x * half, k, e[:, 0]), np.full(44, y), np.interp(x * half, k, e[:, 1]) - np.sin(x * 9 + 1) * step(.45, 1, t[j]) * wave], 1)
    H = np.maximum(np.maximum(step(.05, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5), .06)[:, None] * np.ones(44)
    P = f.fall(key, P, False, hold=H, bend=.004, gap=gap, frames=160)
    f.wear(P, False, cols, rows, paint, lambda X: f.w_trunk(X, .3, lap), hem='bottom sides', tight=.35, **o)
    return P


def apron_string(f, nets, yb, colour=LINEN * .92, thick=1.1, tails=True, off=1.7):
    """round the body and tied in the back"""
    rx, rf, rb = girth(np.concatenate([n.reshape(-1, 3) for n in nets]), yb, 2)
    g = np.linspace(0, 2 * np.pi, 21)
    e = f.on(np.stack([(rx + 1) * np.sin(g), np.full(21, yb), np.cos(g) * np.where(np.cos(g) > 0, rb + 1, rf + 1)], 1), off)
    bits = [(*tube(e, thick, 4, squash=.55), 0)]
    zb = e[0][2] + .8
    for s in (-1, 1) if tails else ():                                  # two loose ends, never one straight down under the knot
        bits.append((*tube([V3(s * .6, yb, zb), V3(s * 3.4, yb - 8, zb + 1.4), V3(s * 5.6, yb - 17, zb + 2.6)], [.8, 1.1, 1.25], 4, squash=.55), 1))

    def w(X):
        low = step(yb - 2, yb - 9, X[:, 1])
        return f.weights(len(X), hips=.6 * (1 - low), spine=.4 * (1 - low), tail=low)
    f.put(made(bits, 56, w, lambda a: colour * photo('linen', a['p'][:, 0], a['p'][:, 1], 30), crease=50))
    return e


def straps(f, points, wide=1.7, colour=LINEN * .92, scan='linen', w=None, n=18, off=1.2, size=48):
    """a flat band over the clothes, through these points"""
    P = np.asarray(points, float)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    P = f.on(curve(k, P, np.linspace(0, k[-1], n)), off)
    v, t = tube(P, wide, 4, squash=.45)
    return f.put(made([(v, t, 0)], size, w or (lambda X: f.w_cape(X, .4)), lambda a: colour * photo(scan, a['p'][:, 0], a['p'][:, 1], 30), crease=50))


def leaf(base, along, up, long_, wide, cup=.25, curl=.35, nu=2, nv=4, thick=.8, tip=.15, wavy=0., seed=0., shape=None):
    """a leaf with a thickness: starts at `base`, goes `along`, its face looks `up`. cup: the edges come up, curl: the end bends down (minus) or
    up; shape: how wide it is at (0 the stem .. 1 the tip). Gives points, triangles and its own places (across -1..1, along 0..1, 0)"""
    d = unit(along)
    n = unit(np.asarray(up, float) - d * (np.asarray(up, float) @ d))
    s = np.cross(d, n)
    t = np.linspace(0, 1, nv + 1)
    sh = curve(*zip(*(shape or [(0, .16), (.25, .8), (.55, 1.), (.85, .62), (1, tip)])), t)
    X, Q = [], []
    ang, p = 0., np.asarray(base, float)
    for j in range(nv + 1):
        if j:
            ang = curl * t[j]
            p = p + (d * np.cos(ang) + n * np.sin(ang)) * long_ / nv
        m = n * np.cos(ang) - d * np.sin(ang)
        for i in range(nu + 1):
            u = 2 * i / nu - 1
            w = wavy * (np.sin(5 * t[j] + 3 * u + seed) * abs(u))
            X.append(p + s * u * wide * sh[j] + m * (cup * wide * sh[j] * u * u + w)), Q.append((u, t[j], 0))
    X, Q = np.array(X), np.array(Q)
    a = nu + 1
    N = np.zeros_like(X)
    G = X.reshape(nv + 1, a, 3)
    N = np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0)).reshape(-1, 3)
    N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    if (N @ n).sum() < 0:
        N = -N
    k = len(X)                                                          # thick only in the middle: its edges are sharp and cost nothing
    inner = np.array([(0 < j < nv) * (1 - abs(2 * i / nu - 1)) for j in range(nv + 1) for i in range(a)]) if nu > 1 else np.zeros(k)
    V = np.concatenate([X, X - N * thick * inner[:, None]])
    T = []
    for j in range(nv):
        for i in range(nu):
            q = [j * a + i, j * a + i + 1, (j + 1) * a + i + 1, (j + 1) * a + i]
            T += [[q[0], q[1], q[2]], [q[0], q[2], q[3]], [q[0] + k, q[2] + k, q[1] + k], [q[0] + k, q[3] + k, q[2] + k]]
    T = np.array(T)
    f1 = np.cross(V[T[0, 1]] - V[T[0, 0]], V[T[0, 2]] - V[T[0, 0]])
    if f1 @ n < 0:
        T = T[:, ::-1]
    return V, T, np.concatenate([Q, Q - (0, 0, 1)])


def veins(q, colour, rib=None, n=5., dark=.80):
    """a leaf's paint: a pale rib down the middle and side veins that slant forward. q: its own places"""
    u, t = q[:, 0], q[:, 1]
    c = np.asarray(colour) * (1 - .16 * np.abs(u))[:, None]
    v = ((t * n - np.abs(u) * .9) % 1) < .22
    c = pick(v & (np.abs(u) > .12), c * dark, c)
    return pick(np.abs(u) < .13, np.asarray(colour) * 1.35 if rib is None else np.asarray(rib) * np.ones_like(c), c)


def clog(f, colour=hexc('#94703f'), size=96, inside='#3b2b1c', paint=None, m=10):
    """a shoe cut out of one block of wood, its nose turned up"""
    F, z = f.where['foot_R'], f.foot
    x = F[0] + .3
    a = np.arange(m) / m * 2 * np.pi
    s, c = np.sin(a), np.cos(a)
    R = []
    for zz, y0, y1, r in ((9.4, 2.5, 5.0, 1.6), (7.8, .3, 8.6, 5.0), (2.5, .1, 9.4, 6.2), (-3.5, .1, 10.2, 6.3), (-9.5, .2, 9.8, 6.7), (-15.5, 1.0, 8.4, 6.0), (-19.6, 3.0, 8.2, 3.7), (-22.2, 6.0, 9.6, 1.5)):
        cy, ry = (y0 + y1) / 2, (y1 - y0) / 2
        R.append(np.stack([x + r * np.sign(s) * np.abs(s) ** .8, cy + ry * np.sign(c) * np.abs(c) ** .8, np.full(m, zz)], 1) * [1, z, z])
    v, t = rings(np.array(R)[::-1])
    hole = np.arange(9) / 9 * 2 * np.pi                                 # the dark where the foot goes in
    top = np.stack([x + 4.4 * np.sin(hole), np.full(9, 9.9), 2.2 + 5.6 * np.cos(hole)], 1) * [1, z, z]
    low = top * [1, 1, 1] - (0, 2.2, 0)
    v2, t2, _ = lump(np.concatenate([top, low]))

    def wood_(q):
        p = q['p'] * [np.sign(q['p'][:, :1].mean()), 1, 1]
        e = wood(p[:, [0, 2, 1]], colour, 'planks', 34)
        e = over(e, np.asarray(colour) * .55, step(5, 1, p[:, 1]) * .7)
        e = pick(q['id'] > .5, hexc(inside), e)
        return over(e, hexc('#3b2b1d'), step(5., 0., p[:, 1] + 4 * (noise(p, .3) - .5)) * .6) if paint is None else paint(e, p, q)

    def w(v):
        t_ = step(-7, -13, v[:, 2])
        return f.weights(len(v), toe_R=t_ * .25, foot_R=1 - t_ * .25)
    return f.both(made([(v, t, 0), (v2, t2, 1)], size, w, wood_, crease=48))


def sock(f, colour, low=9., high=30., r=(6.2, 5.4, 5.2, 5.0), scan='burlap', stripe=None, cols=8, rows=6):
    """comes out of the shoe and has slipped down in rings"""
    K, F = f.where['knee_R'], f.where['foot_R']
    at = lambda y: lerp(K, F, np.clip((K[1] - y) / (K[1] - F[1]), 0, 1.2))
    P = limb([at(high), at(lerp(high, low, .4)), at(lerp(high, low, .75)), at(low)], r, 36, 36)
    t = np.linspace(0, 1, 36)
    P = f.fall('sock', P, True, hold=(np.maximum(step(.05, 0, t), step(.93, 1, t)))[:, None] * np.ones(36), long=1.35, bend=.0003, gap=.6, frames=110, g=600., own=1.3)

    def paint(a):
        c = worn(woven(a['u'], a['v'], colour, scan, 34), a, .35, 24, .4)
        if stripe is not None:
            c = pick((a['v'] / 4.2) % 1 < .42, np.asarray(stripe) * photo(scan, a['u'], a['v'], 34), c)
        return c
    return f.both(garment(P, True, cols, rows, paint, lambda X: f.w_leg(X)))


def kerchief(f, paint, table=None, cols=15, rows=6, key='kerchief', long_=1.5, dip=0.):
    """round the neck, so that hood and shoulders belong together"""
    Y = f.Y
    P, Q = around(table or [[Y(136), 9.6, 9.4, 9.6], [Y(133.5), 12.2, 11.4, 11.4], [Y(130), 15.0, 13.0, 13.4], [Y(124), 18, 14.4, 15.4]], 88, 30)
    c = -P[..., 2] / np.maximum(np.hypot(P[..., 0], P[..., 2]), 1e-6)     # dip: so much lower in front, or it looks into the hood
    P[..., 1] -= dip * step(-.1, .8, c) * np.linspace(1, .5, 30)[:, None]
    P = f.fall(key, P, True, hold=(step(.10, 0, np.linspace(0, 1, 30)) * .9)[:, None] * np.ones(88), wide=1.02, long=long_, bend=.0010, gap=1.2, own=1.9, frames=180, wind=60)
    f.wear(P, True, cols, rows, paint, lambda X: f.w_cape(X, .3) * .7 + f.weights(len(X), neck=.3), hem='bottom', tight=.2)
    return P


def hold_point(f, yb, x, z=0., gap=2.6):
    """where something hangs from the belt: a point on what is worn there"""
    return f.on(np.array([[x, yb, z]], float), gap)[0]


def smithed(p, n, base, scan='rust', cm=26., bright=.5):
    """beaten copper or iron: little dents side by side, light where it looks up"""
    u, v = flat(p, n)
    c = np.asarray(base) * photo(scan, u, v, cm) ** .6
    d = noise.fbm(p + 13, .42, 2)
    c = c * (.80 + .42 * step(.35, .65, d))[:, None]
    return c * (.84 + bright * .5 * np.clip(n[:, 1], -.4, 1))[:, None]


def curled(p, size=2.6, seed=0.):
    """curls side by side, on any shape: how far every dot is from the middle of its own, and how near to the next one (0 the gap)"""
    x = np.asarray(p) / size
    i = np.floor(x)
    d, e = np.full(len(x), 9.), np.full(len(x), 9.)
    for a in np.ndindex(3, 3, 3):
        j = i + np.array(a) - 1
        c = np.stack([j[:, m] + .1 + .8 * rand(j[:, 0] + 37. * j[:, 2], j[:, 1], seed + 3. * m) for m in range(3)], 1)
        r = np.linalg.norm(x - c, axis=1)
        d, e = np.minimum(d, r), np.where(r < d, d, np.minimum(e, r))
    return d, e - d


def wool(a, colour, size=2.7, seed=0.):
    """a fleece: soft little curls side by side, each lit from above, never a hard line between them (that looked like cobbles)"""
    p = a['p']
    d, gap = curled(p + 1.1 * np.stack([noise(p + 7, .5), noise(p + 17, .5), noise(p + 27, .5)], 1), size, seed)
    up = curled(p + 1.1 * np.stack([noise(p + 7, .5), noise(p + 17, .5), noise(p + 27, .5)], 1) + (0, .34 * size, 0), size, seed)[0]
    c = np.asarray(colour) * (1.02 + .42 * (d - up) - .20 * step(.34, .0, gap))[:, None]
    c = c * (.93 + .14 * noise(p + 50, .9))[:, None] * (.94 + .12 * noise.fbm(p, .10, 2))[:, None]
    return over(c, np.asarray(colour) * [.86, .72, .52], step(.50, .80, noise.fbm(p + 60, .06, 3)) * .35)


def knit(u, v, colour, size=2.2):
    """knitted: small v's one above the other"""
    x, y = np.asarray(u) / size, np.asarray(v) / size * 1.15
    s = np.abs(x % 1 - .5) * 2
    k = np.abs(((y - s * .55) % 1) - .5) * 2
    return np.asarray(colour) * photo('wool', u, v, 34) ** .6 * (.74 + .36 * k - .16 * (s > .9) - .16 * (s < .12))[:, None]


MAPLE = [(0, 1.), (24, .50), (50, .92), (80, .46), (108, .64), (146, .30), (180, .26), (214, .30), (252, .64), (280, .46), (310, .92), (336, .50)]


def maple(base, along, up, size, cup=.18, plain=False):
    """an autumn leaf: five points and a stem's end, or a plain pointed one. Gives points, triangles, its own places"""
    d = unit(along)
    n = unit(np.asarray(up, float) - d * (np.asarray(up, float) @ d))
    s = np.cross(d, n)
    o = [(0, 1.), (40, .62), (100, .42), (180, .55), (260, .42), (320, .62)] if plain else MAPLE
    a, r = np.radians([q[0] for q in o]), np.array([q[1] for q in o])
    q = np.stack([np.sin(a) * r, np.cos(a) * r], 1)
    edge = np.asarray(base) + (q[:, :1] * s + (q[:, 1:] + .3) * d + (r * r * cup)[:, None] * n) * size
    mid = np.asarray(base) + d * .3 * size
    m = len(o)
    V = np.concatenate([edge, [mid + n * .25, mid - n * .35]])
    T = [t for i in range(m) for t in ([i, (i + 1) % m, m], [(i + 1) % m, i, m + 1])]
    return V, np.array(T), np.concatenate([np.concatenate([q, np.ones((m, 1))], 1), [[0, 0, 0], [0, 0, 0]]])


def leaf_paint(q, colour):
    """dry: ribs from the stem into every point, the edge darker and curled"""
    a, r = np.arctan2(q[:, 0], q[:, 1]), np.hypot(q[:, 0], q[:, 1])
    c = np.asarray(colour) * np.ones((len(q), 3))
    rib = np.zeros(len(q), bool)
    for g in np.radians([0, 50, -50, 108, -108]):
        rib |= (np.abs(np.sin(a - g)) * r < .055) & (np.cos(a - g) > 0)
    c = c * (1.06 - .34 * step(.45, 1., r))[:, None]
    return pick(rib, c * .62, c)

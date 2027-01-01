"""The saddle of our own horse: it lies on the evening blanket, and behind the seat a bent piece of ash comes out at each side, for a basket.
    python3 tools/horse/saddle.py game/assets/horse/
One mesh on the horse's own bones, with a picture of its own (256), so the horse and its four looks stay as they are. game/ride/ride.gd puts it on.
Nothing here lies straight across anything else: girth and stirrups hang down, and the hooks are two, never one pole from side to side."""
import runpy
import tempfile

from body import *
import tailor

OUT = sys.argv[1] if len(sys.argv) > 1 else '.'
HERE = os.path.dirname(os.path.abspath(__file__))


def dressed():
    """how far every spot is from the horse with its blanket on: the horse is made once for that, and kept until its files change"""
    key = hashlib.md5(b''.join(open(os.path.join(HERE, n), 'rb').read() for n in ('body.py', 'horse.py'))).hexdigest()
    kept = os.path.join(tailor.HOLD, 'dressed_' + key + '.npy')
    if not os.path.exists(kept):
        was = sys.argv
        with tempfile.TemporaryDirectory() as T:
            sys.argv = ['horse.py', T]
            np.save(kept, runpy.run_path(os.path.join(HERE, 'horse.py'))['f'].under.d)
        sys.argv = was
    return np.load(kept)


f = Steed('saddle')
f.under.d = dressed()
tailor.SIZE = 256
LEATHER, DARKER, WOOL, ASH, IRON_ = (hexc(x) for x in ('#7a4a30', '#54341f', '#b09a6c', '#8f6d45', '#77716a'))
back = lambda z: float(curve(TRUNK[:, 0], TRUNK[:, 1], z))


def w_back(X, hangs=0.):
    """rides on the back. hangs: so much of what is down at the sides goes with the blanket there"""
    z = X[:, 2]
    T = f.weights(len(X), body=step(-30, 18, z), front=1 - step(-30, 18, z))
    d = step(118, 96, X[:, 1]) * hangs
    r = X[:, 0] > 0
    return T * (1 - d[:, None]) + f.weights(len(X), flap_R=d * r, flap_L=d * ~r)


def firm(X):
    """wood and the seat on it: in one piece"""
    return f.weights(len(X), body=.62, front=.38)


def side_net(a0, a1, z0, z1, nu, nv, gap, out=0.):
    """a piece of leather that hangs down at the right side. a: degrees from the top of the back; z0, z1: functions of 0..1 on the way down"""
    a = np.radians(np.linspace(a0, a1, nv))
    P = []
    for i, k in enumerate(a):
        t = i / (nv - 1)
        row = []
        for z in np.linspace(z0(t), z1(t), nu):
            row.append(V3(np.sin(k) * 27, back(z) - 26 + np.cos(k) * 27, z))
        P.append(row)
    P = np.array(P)
    Q = f.on(P.reshape(-1, 3), gap).reshape(P.shape)
    return smooth_net(Q, False, 1.5) + V3(out, 0, 0)


smooth_net = tailor.smooth_net


def strand(points, rad, m=5, flat=.55, side=(1, 0, 0)):
    P, r = np.asarray(points, float), np.asarray(rad, float)
    k = np.linspace(0, 1, len(P))
    T = np.gradient(P, axis=0)
    R = []
    for i in range(len(P)):
        d = unit(T[i])
        x = unit(np.asarray(side, float) - d * (np.asarray(side, float) @ d))
        y = np.cross(d, x)
        a = np.arange(m) / m * 2 * np.pi + .4
        R.append(P[i] + r[i] * (np.cos(a)[:, None] * x + np.sin(a)[:, None] * y * flat))
    v, t = rings(np.array(R))
    own = np.concatenate([np.stack([np.repeat(np.arange(len(P)) * 1., m), np.tile(np.arange(m) * 1., len(P)), np.zeros(len(P) * m)], 1), [[0, 0, 0], [len(P) - 1, 0, 0]]])
    return v, t, own


# ============================================================ the seat
def seat():
    def shape(p):
        bow = ellipsoid(p, (0, 140.5, -18), (12.5, 6.8, 5.2))                         # low and broad in front
        rim = ellipsoid(p, (0, 142.5, 27), (16.0, 7.4, 4.8))                          # and behind: one even bow
        mid = ellipsoid(p, (0, 137.6, 5), (14.5, 5.4, 24))
        pads = np.minimum(ellipsoid(p, (13, 133, 5), (6.5, 9.5, 23)), ellipsoid(p, (-13, 133, 5), (6.5, 9.5, 23)))
        d = smin(smin(smin(mid, bow, 7.), rim, 7.), pads, 5.)
        return np.maximum(d, -(f.under.at(p.reshape(-1, 3)).reshape(p.shape[:-1]) + .6))

    def paint(a):
        p, n = a['p'], a['n']
        c = leather(p, n, LEATHER, sq=.07)
        c = over(c, LEATHER * 1.45, step(5.5, 0, np.hypot(p[:, 0] * .75, (p[:, 2] - 6) * .42)) * .30 * (n[:, 1] > .3))             # rubbed light where one sits
        edge = p[:, 1] - np.interp(p[:, 2], [-20, -12, 5, 20, 30], [141, 136.5, 133.5, 135, 138])
        c = pick(edge < -1.2, leather(p, n, DARKER, sq=.06), c)
        c = pick(np.abs(edge + 1.2) < .45, c * .5, c)
        c = pick((np.abs(edge - .2) < .42) & ((p[:, 2] / 2.1) % 1 < .55), WOOL * .95, c)
        return c
    q = tailor.solid(shape, (-24, 122, -26), (24, 158, 36), .8, 620, 104, firm, paint, crease=48)
    f.put(q)


# ============================================================ at the sides
def flaps():
    wide = lambda t: np.interp(t, [0, .3, .75, 1], [15, 15.5, 15, 8.5])
    mid = lambda t: np.interp(t, [0, 1], [3., -2.])
    P = side_net(38, 104, lambda t: mid(t) - wide(t), lambda t: mid(t) + wide(t), 22, 26, 1.5, .35)

    def paint(a):
        u, v = a['u'], a['v']
        c = leather(a['p'], a['n'], LEATHER * .93, sq=.07)
        s, t = a['s'] / (P.shape[1] - 1), a['t'] / (P.shape[0] - 1)
        e = np.minimum(np.minimum(s, 1 - s) * 30, (1 - t) * 34)
        c = pick((np.abs(e - 2.0) < .5) & (((u + v) / 2.1) % 1 < .55), WOOL * .9, c)
        c = pick(e < .8, c * .6, c)
        c = over(c, hexc('#3f2f20'), step(.7, 1., t) * .3)
        return worn(c, a, light=.25)
    q = garment(P, False, 5, 7, paint, lambda X: w_back(X, .35), hem='bottom sides', lip=.7, tight=.25, dots=.9)
    f.both(q)
    f.under.cloth(P, False, .5)
    f.under.cloth(P * [-1, 1, 1], False, .5)


def girth():
    """round the belly, a hand wide. It comes out from under the blanket"""
    a = np.radians(np.linspace(121, 239, 38))
    P = []
    for k in a:
        row = []
        for z in np.linspace(-8.5, .5, 5):
            top, bot, half_ = (float(curve(TRUNK[:, 0], TRUNK[:, j], z)) for j in (1, 2, 3))
            row.append(V3(np.sin(k) * (half_ + 5), (top + bot) / 2 + np.cos(k) * ((top - bot) / 2 + 4), z))
        P.append(row)
    P = np.array(P)
    P = smooth_net(f.on(P.reshape(-1, 3), 1.2).reshape(P.shape), False, 1.0)
    P = f.on(P.reshape(-1, 3), 1.1).reshape(P.shape)                                                   # the blanket bends there: smoothing takes it under it

    def paint(a):
        s = a['s'] / 4.
        c = woven(a['v'], a['u'], WOOL * .82, 'felt', 40)
        c = pick(np.abs(s - .5) > .40, c * .62, c)
        return worn(c, a, light=.2)

    def w(X):
        d = step(126, 100, X[:, 1]) * step(80, 92, X[:, 1]) * .6
        r = X[:, 0] > 0
        return f.w_skin(X * [.9, 1, 1]) * (1 - d[:, None]) + f.weights(len(X), flap_R=d * r, flap_L=d * ~r)
    f.put(garment(P, False, 2, 13, paint, w, hem='sides', lip=.5, tight=.3, dots=.8))


# ============================================================ stirrups and hooks
TREAD = V3(30.5, 69.0, -6.0)           # the middle of where a foot stands: game/ride/ride.gd knows it too


def stirrups():
    bits = []
    for s in (1, -1):
        m = V3(s, 1, 1)
        top, low = V3(24.5, 124, -3.5), TREAD + (0, 15.0, 0)
        k = np.linspace(0, 1, 7)[:, None]
        line = top * (1 - k) + low * k
        line = f.on(line, 1.0) * [0, 1, 1] + np.maximum(f.on(line, 2.9), line) * [1, 0, 0]                # over the flap, which isn't thicker than that
        line[:, 0] = np.maximum.accumulate(line[:, 0])
        line[-1] = low
        bits.append((*flat_strap(line * m, 1.5, .35), 0))
        e = np.linspace(-.16, 1.16, 11) * np.pi                                                       # a hoop of ash, closed by the tread
        hoop = TREAD + np.stack([np.cos(e) * 6.0, 7.2 + np.sin(e) * 7.0, np.zeros(11)], 1)
        v, t = strand(hoop * m, [1.0] * 11, 5, .8, (0, 0, 1))[:2]
        bits.append((v, t, 1))
        v, t, o = tailor.board(TREAD * m, (5.9, .8, 2.7), .5)
        bits.append((v, t, 1, o))
    for s in (1, -1):                                                                                 # the hooks: out from under the seat at the side, up and round to the back. Level and high up they would make a cross with the tail
        m = V3(s, 1, 1)
        way = np.array([(14.0, 131.0, 13), (21.0, 128.2, 18.5), (28.5, 129.0, 22.5), (36.0, 132.8, 26.8), (41.2, 136.4, 32.6), (42.8, 137.6, 39.0), (42.8, 138.2, 44.0), (42.8, 140.8, 47.4), (42.8, 144.4, 48.2)], float)
        v, t = strand(way * m, (1.9, 1.9, 1.8, 1.75, 1.7, 1.6, 1.5, 1.4, 1.3), 6, .9, (0, 1, 0))[:2]
        bits.append((v, t, 1))
        v, t, o = tailor.spun([(0, -1.5), (1.5, -1.0), (1.9, .2), (1.2, 1.5), (0, 1.9)], 6, V3(42.8, 145.6, 48.3) * m)
        bits.append((v, t, 2, o))

    def paint(a):
        p, i = a['p'], a['id']
        c = leather(p, a['n'], DARKER * 1.1, 'leather_old', sq=.06)
        c = pick(i > .5, ASH * photo('planks', p[:, 0] + p[:, 1], p[:, 2] + p[:, 1], 36), c)
        return pick(i > 1.5, tailor.iron(p, a['n'], IRON_), c)

    def w(X):
        low = X[:, 1] < 127
        W = firm(X)
        W[low] = w_back(X, .35)[low]
        return W
    f.put(tailor.made([b if len(b) > 3 else (*b, b[0]) for b in bits], 112, w, paint, crease=50))


def flat_strap(line, half_, thick):
    """a strap that hangs down, its flat side to the horse"""
    line = np.asarray(line, float)
    R = np.stack([line + d for d in ((thick, 0, -half_), (thick, 0, half_), (-thick, 0, half_), (-thick, 0, -half_))], 1)
    return tailor.rings(R)


seat()
flaps()
girth()
stirrups()
f.save(OUT)

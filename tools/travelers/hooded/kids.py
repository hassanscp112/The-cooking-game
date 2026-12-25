"""The travelers' children: small hooded ones who come along with a grown-up and look as if they belonged to it.

    python3 kids.py FOLDER [egg|spoon|bee|pot|pillow|light]

They are cut in the size of a grown-up, with a big hood and short legs, and made smaller at the end (Folk's `size`)."""
from common import *

N = sys.argv[2] if len(sys.argv) > 2 else 'egg'
LOOK = dict(egg=dict(size=.575, broad=.90, fat=.86), spoon=dict(size=.64, broad=.86), bee=dict(size=.62, broad=.88), pot=dict(size=.66, broad=.90),
            pillow=dict(size=.61, broad=.86), light=dict(size=.67, leg=.95, broad=.80, fat=.74, arm=1.04))[N]
k = 1.17                                                               # hood and head
MORE = {}
P0 = dict(leg=.87, trunk=.90, broad=.87, arm=.98, foot=1.04, fat=.80, skull=k, head=(0, -1.5, 0))
P0.update(LOOK)
UP = P0['leg'] * 80 + 48 * P0['trunk'] + 8 - 1.5                       # the head's joint
if N == 'bee':
    MORE['extra'] = [('tip', 'head', (0, UP + 38 * k, 2))]
if N == 'pillow':
    TIP = V3(-27 * k, UP + 27 * k, 9)
    MORE['extra'] = [('tip', 'head', (0, UP + 42 * k, 4))]
if N == 'light':
    SIDE = np.radians(66)
    TIP = V3(-33 * np.sin(SIDE) * k, UP + 55 * k, (4 - 33 * np.cos(SIDE)) * k)
    MORE['extra'] = [('tip', 'head', (0, UP + 44 * k, 4)), ('lantern', 'tip', TIP)]
f = Folk('kid_' + N, **P0, **MORE)
w, Y = f.where, f.Y
HEAD = w['head']
GLOVE = hexc(dict(egg='#8d7f5c', spoon='#74492f', bee='#3b3029', pot='#6b5a41', pillow='#86705a', light='#7d6a52')[N])
BOOT = hexc(dict(egg='#7c6a45', spoon='#5f3d2f', bee='#33291f', pot='#4b3829', pillow='#5e4334', light='#3d3029')[N])
ones = lambda n: np.ones(n)


def top(key, table, paint, deep=1.6, n=7, seed=1., cols=16, rows=8, yb=None, nv=56, **o):
    """what it wears on the body: one piece from the neck down"""
    P, Q = around(table, 96, nv)
    P = pleats(P, [(0, 0), (.45, .1), (1, deep)], n, seed)
    t = np.linspace(0, 1, nv)
    H = step(.06, 0, t)
    if yb is not None:
        H = np.maximum(H, np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5)
    P = f.fall(key, P, True, hold=H[:, None] * ones(96), bend=.004, gap=1.1)
    f.wear(P, True, cols, rows, paint, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.3, **o)
    return P


def cape(key, paint, reach=0., deep=1.2, n=6, seed=5., cols=15, rows=6, **o):
    """round the shoulders"""
    P, Q = around([[Y(130.5), 9, 8, 9], [Y(128), 14, 10, 11.5], [Y(123), 19.5, 12.5, 14], [Y(114), 24 + reach * .4, 14.5, 17], [Y(106) - reach, 27 + reach * .6, 16, 19 + reach * .3]], 96, 40)
    P = pleats(P, [(0, 0), (.4, .3), (1, deep)], n, seed)
    t = np.linspace(0, 1, 40)
    P = f.fall(key, P, True, hold=step(.08, 0, t)[:, None] * ones(96), bend=.004, gap=1.5)
    f.wear(P, True, cols, rows, paint, f.w_cape, hem='bottom', tight=.7, **o)
    return P


def cloak(key, paint, low=40., deep=1.8, seed=6., cols=9, rows=6, **o):
    """down the back"""
    P, Q = around([[Y(117), 14, 10, 9.6, 96], [Y(106), 17, 12, 12, 97], [Y(94), 20, 12, 16, 96], [low, 25, 12, 22, 94]], 64, 48, closed=False)
    P = pleats(P, [(0, 0), (.3, .5), (1, deep)], 7, seed, False)
    t = np.linspace(0, 1, 48)
    P = f.fall(key, P, False, hold=step(.07, 0, t)[:, None] * ones(64), bend=.004, gap=1.3, frames=220)
    f.wear(P, False, cols, rows, paint, lambda X: f.w_cloak(X, under=Y(106)), hem='bottom sides', **o)
    return P


def scarf(paint, cols=15, rows=6):
    P, Q = around([[Y(133), 11.5, 10.5, 12], [Y(130.5), 13.5, 12.2, 13.4], [Y(127), 15.6, 13.6, 14.8], [Y(121), 18, 15, 15.6]], 88, 30)
    P = f.fall('scarf', P, True, wide=1.02, long=1.6, bend=.0008, gap=1.1, own=1.8, frames=180, wind=60)
    f.wear(P, True, cols, rows, paint, lambda X: f.w_cape(X, .3) * .7 + f.weights(len(X), neck=.3), hem='bottom', tight=.2)
    return P


def rimmed(q, cloth, seam=.6):
    r = q.rim
    q.paint = lambda a: pick(np.abs(a['v'] - r) < .6, cloth(a) * seam, pick(stitches(a['u'], a['v'], r - 1.6), cloth(a) * 1.35, cloth(a)))


def legs(colour, scan='burlap', **o):
    o = dict(dict(rad=(7.0, 6.6, 6.2, 5.8, 5.4, 5.2), low=14., start=.08, cols=7, rows=5, slack=1.12), **o)
    trousers(f, lambda a: worn(woven(a['u'], a['v'], hexc(colour), scan), a, .4, 32), **o)


# a tunic's rows: y, half width, front, back
TUNIC = [[Y(130), 7, 6.5, 6.5], [Y(123), 14.5, 9, 9.5], [Y(112), 16, 11, 11.5], [Y(98), 16, 12, 12], [Y(86), 17.5, 13.5, 14], [Y(71), 20.5, 16.5, 17]]

# ================================================================ hatched from one of the nest's eggs, and grown since
if N == 'egg':
    DOWN, SHELL, SPOT = hexc('#a3905a'), hexc('#aea78a'), hexc('#6f6248')

    def down(a, c=1.):
        """down: small soft tufts one above the other"""
        u, v = a['u'] / 3.4, a['v'] / 3.0
        j = np.floor(v)
        u = u + .5 * (j % 2)
        i, x, y = np.floor(u), u % 1 - .5, v % 1
        tuft = step(1.08, .55, np.hypot(x * 1.7, y - .1))
        q = DOWN * c * photo('hair', a['u'] * 1.3, a['v'], 22) ** .8 * (.66 + .50 * tuft + .16 * (rand(i, j) - .5))[:, None]
        return worn(q, a, .25, 30, .3)
    legs('#8d8266', 'thatch', low=12.)
    sleeve(f, down, rad=(6.0, 7.4, 7.8, 8.0, 8.4, 9.4), to=.84, cols=8, rows=6)
    top('down', TUNIC[:5] + [[Y(72), 21.5, 17.5, 18]], down, 1.2, 9, 3., rag=2.6)
    cape('ruff', lambda a: down(a, 1.1), 0., .8, 9, 2., cols=17, rows=5, rag=3.2)
    scarf(lambda a: down(a, 1.18))
    # the shell: broken open in front, still round and whole behind
    EGG = np.array([[-6., -9., -5, 14, 32., 12.2, 1.9], [-14., -17., -7, 14, 34.5, 13.8, 1.95], [-15.6, -19., -8.4, 14, 36.2, 15.4, 2.], [-10., -13., -11.4, 14, 41., 18.4, 2.],
                    [-2.5, -4., -13., 14.5, 45., 20.4, 2.], [5., 5.5, -13., 15, 46., 20.6, 2.], [12., 14., -10.6, 15, 42.5, 18.6, 2.], [18., 21., -5.4, 15, 35.5, 14.2, 2.],
                    [22., 24.6, 3., 15, 26.5, 8.2, 2.], [24.8, 24.9, 14.49, 14.5, 14.51, .02, 2.]])
    m = 16

    def broken(P, r):
        i = np.arange(P.shape[1]) / 6.
        # no two teeth alike and never one on every side: points all round made a star of the hole
        e = np.array([.9, -.5, .1, -.9, -.35, .25, -.15, .55, .1, -.7, -.2, .35, -.45, .15, -.85, -.1]) * 1.25
        z = np.interp(i, np.arange(m + 1), np.append(e, e[0]))
        c = P.mean(1, keepdims=True)
        out = P - c
        out /= np.maximum(np.linalg.norm(out, axis=-1, keepdims=True), 1e-6)
        much = np.interp(r, [.4, 1, 2, 2.9], [0, 1, 1, 0])[:, None, None]
        return P + much * z[None, :, None] * (V3(0, 0, -3.2) - out * 2.9)

    def shell(a):
        p = a['p']
        c = SHELL * photo('flour', a['u'], a['v'], 40) ** .5
        c = c * (.90 + .2 * noise.fbm(p, .06, 3))[:, None]
        big, small = noise.fbm(p + 40, .14, 2), noise(p + 9, .62)
        c = over(c, SPOT, step(.60, .66, big) * .62)
        c = pick(small > .80, SPOT * .8, c)
        # cracks that go on from the broken edge
        u = a['s'] / 6 + .6 * (noise(p, .35) - .5)
        d = np.abs(u - np.round(u)) * 7.6
        far = a['v'] - q.rim
        long_ = 5 + 15 * rand(np.round(u) % m, 8.)
        c = pick((np.round(u) % 2 == 1) & (d < .55) & (far < long_), SPOT * .45, c)
        return over(worn(c, a, light=.2), hexc('#5a5236'), step(.2, -.9, a['n'][:, 1]) * .35)
    q = hood(f, shell, EGG, cols=m, rows=9, change=broken, drape=False, keep=list(range(0, 96, 6)))
    # three little feathers of down stand up behind the edge
    bits = []
    for i, (x, h, lean) in enumerate(((-3.2, 9, -.5), (.4, 12, -.05), (3.8, 8, .5))):
        o = HEAD + V3(x, 45.6 * k, 1.5)
        bits.append((*tube([o - (0, 3, 0), o + V3(lean * h * .5, h * .6, -1.), o + V3(lean * h * 1.2, h, 1.5)], [.8, 1.9, .3], 4, squash=.5)[:2], 0))
    f.put(made(bits, 24, lambda X: f.weights(len(X), head=1.), lambda a: DOWN * 1.15 * photo('hair', a['p'][:, 0], a['p'][:, 1], 14), crease=60))
    boot(f, BOOT, high=15, lip=False, scan='thatch', sole='#4a3d26')
    mitten(f, GLOVE, 'wool')

# ================================================================ in the wanderer's old hood
if N == 'spoon':
    OLIVE, SLATE, RUST = hexc('#77704a'), hexc('#4d5c68'), hexc('#7a4a35')
    legs('#40372f', low=30., rad=(7.0, 6.6, 6.2, 5.6, 5., 4.8))
    sleeve(f, lambda a: worn(woven(a['u'], a['v'], hexc('#8d8468'), 'linen', 40, .8), a), rad=(5.4, 6.2, 6.2, 6.2, 6.2, 6.8), to=.92, slack=1.3, cols=8, rows=7)
    yb = Y(90)

    def tunic(a):
        x, y, z = a['p'].T
        c = worn(woven(a['u'], a['v'], RUST, 'wool', 40, 1.), a, .5, 50)
        c = pick(np.abs(55 - a['t'] - 2.6) < .45, c * .6, c)
        px, py = (x - 7.5) + .25 * (y - 62), (y - Y(80)) - .25 * (x - 7.5)          # a patch of its parent's scarf, put on askew
        m = (np.abs(px) < 4.4) & (np.abs(py) < 4.0) & (z < 0)
        e = m & ((np.abs(px) > 3.5) | (np.abs(py) > 3.1))
        return pick(e, hexc('#b0a27c') * np.where(((x + y) / 1.7) % 1 < .5, 1., .45)[:, None], pick(m, SLATE * photo('wool', x, y, 30), c))
    net = top('tunic', TUNIC, tunic, 1.5, 7, 4., yb=yb)
    belt(f, net, yb, 4.6, hexc('#4a2d1c'), cols=12, stitched=False)
    HANG = np.array([[-5.0, -10.0, -4., 15, 30.5, 11.8, 1.5], [-12., -18.0, -6., 15, 33.0, 13.0, 1.45], [-14.6, -22.6, -9., 15, 37.0, 16.2, 1.45], [-11., -18.6, -12., 15, 41.0, 18.8, 1.55],
                     [-4., -7., -14, 14, 44., 20.4, 1.6], [4., 6., -14.5, 13, 44.6, 20.6, 1.6], [11., 18., -13., 12, 40., 19.0, 1.55], [17., 28., -10, 10, 32., 15.8, 1.6],
                     [21., 35., -6., 7, 22.0, 11.2, 1.7], [25., 39., -4., 3, 11.0, 6.4, 1.8], [33., 33.1, -4.01, -4, -3.99, .02, 1.8]])
    olive = lambda a, c=1.: worn(woven(a['u'], a['v'], OLIVE * c, 'wool'), a, light=.36)
    cape('mantle', lambda a: pick(np.abs(39 - a['t'] - 2.2) < .45, olive(a, .92) * .6, olive(a, .92)), 5., 1.6, seed=9.)
    q = hood(f, olive, HANG, cols=15, rows=11, hold=lambda r: np.interp(r, [3, 5, 9], [.2, .12, .1]), slack=1.12)
    rimmed(q, olive)
    blue = lambda a: worn(woven(a['u'], a['v'], SLATE, 'wool', 40), a, light=.42)
    scarf(blue, 16, 7)
    # a cooking spoon of wood, as its parent has one of iron. (The scarf's ends don't hang down behind it: that made a cross)
    a0, a1 = V3(24, 50, 24), V3(-20, 88, 28)
    d = unit(a1 - a0)
    R = frame(V3(0, 0, 1) - d * d[2], d)
    L = np.linalg.norm(a1 - a0)
    prof = [(.16, 4.6), (.55, 4.0), (.9, 1.6), (1., -.9), (.88, -1.2), (.7, .8), (.36, 2.2), (.12, 2.5)]
    g = np.arange(10) / 10 * 2 * np.pi
    Vb, Tb = rings(np.array([np.stack([np.sin(g) * 6.6 * s, np.cos(g) * 9. * s, np.full(10, z)], 1) for s, z in prof]))
    bits = [(Vb @ R.T + a1 + d * 7, Tb, 0, Vb)]
    v, t_ = tube([a0, a0 + d * 3, a0 + d * L * .5, a1 + R[:, 2] * .4], [1.3, 2.0, 1.6, 1.7], 6, R[:, 0])
    bits.append((v, t_, 1, (v - a0) @ R))

    def ladle(a):
        c = wood(a['q'], hexc('#8a6440'))
        return over(c, hexc('#4a3220'), (a['id'] < .5) * step(-1., 2.5, a['q'][:, 2]) * .55)
    f.put(made(bits, 64, lambda X: f.weights(len(X), chest=1.), ladle, crease=46))
    boot(f, BOOT, high=33)
    mitten(f, GLOVE)

# ================================================================ the beekeeper's: a bee
if N == 'bee':
    MUSTARD, DARK = hexc('#8d6c28'), hexc('#2f2620')

    def fur(a, much=1.):
        """broad stripes, knitted"""
        x, y = a['u'] / 2.6, a['v'] / 2.4
        s = np.abs(x % 1 - .5) * 2
        knit = .82 + .30 * np.abs(((y + s * .5) % 1) - .5) * 2
        c = pick(((a['v'] + 3.4) / 10.4) % 1 < .5, MUSTARD, DARK) * photo('wool', a['u'], a['v'], 40) * (knit * much)[:, None]
        return worn(c, a, .25, 34)
    legs('#2f2822', 'wool', low=14.)
    sleeve(f, fur, rad=(5.8, 6.6, 6.6, 6.4, 6.2, 6.0), to=.90, cols=8, rows=6)
    net = top('fur', TUNIC[:4] + [[Y(88), 18.5, 15.5, 16.5], [Y(78), 18, 15.5, 16.5], [Y(73), 14.5, 12, 12.5]], fur, .5, 5, 2.)
    brown = lambda a, c=1.: worn(woven(a['u'], a['v'], hexc('#4a3a2c') * c, 'felt'), a, light=.34)
    cape('collar', lambda a: pick(np.abs(39 - a['t'] - 2.) < .5, MUSTARD * .8, brown(a)), -3., .8, cols=14, rows=5)
    ROUND = np.array([[-5.0, -10.0, -3, 14, 31.5, 12.2, 1.85], [-12.0, -17.5, -4, 14, 33.0, 12.8, 1.8], [-15.0, -21.5, -7, 14, 37.0, 16.0, 1.85], [-11.5, -17.0, -10, 14, 40.4, 18.4, 1.95],
                      [-4.0, -7.0, -11, 14, 42.0, 19.4, 2.], [3.5, 6.0, -11, 13, 42.0, 19.4, 2.], [9.5, 17.0, -9, 12, 37.6, 17.8, 1.95], [15.0, 24.0, -6, 11, 29.6, 14.4, 1.9],
                      [18.5, 27.0, -1, 10, 21.6, 9.6, 1.9], [21.0, 26.5, 4, 10, 15.0, 5.0, 1.9], [24.0, 24.1, 9.49, 9.5, 9.51, .02, 1.9]])
    q = hood(f, brown, ROUND, cols=15, rows=11, hold=.3)
    r_ = q.rim
    q.paint = lambda a: pick(a['v'] < r_, MUSTARD * 1.05 * photo('wool', a['u'], a['v'], 30) * np.where((a['u'] / 2.) % 1 < .25, .7, 1.)[:, None], pick(np.abs(a['v'] - r_ - .6) < .6, brown(a) * .55, brown(a)))
    # feelers: two wires with a ball of wool at the end
    bits = []
    for s in (-1, 1):
        o = HEAD + V3(s * 6.5, 40.2, -2.) * k
        e = [o - (0, 2.5, 0), o + V3(s * 1.6, 6, -1.6), o + V3(s * 5.2, 13, -5), o + V3(s * 10., 17.6, -10.)]
        bits.append((*tube(e, [.75, .65, .6, .6], 4)[:2], 0))
        v, t_, _ = spun([(.05, -3.3), (2.3, -2.4), (3.3, 0), (2.3, 2.4), (.05, 3.3)], 7, e[-1])
        bits.append((v, t_, 1))
    f.put(made(bits, 44, lambda X: f.weights(len(X), tip=1.), lambda a: pick(a['id'] > .5, MUSTARD * 1.1 * photo('hair', a['p'][:, 0] * 2, a['p'][:, 1] * 2, 12), DARK * 1.3 * np.ones((len(a['p']), 3))), crease=60))
    # wings: linen over a bent twig, two on each side
    bits = []
    for s in (-1, 1):
        for i, (lx, up, long_, wide) in enumerate(((.90, .16, 27, 9.), (.80, -.50, 19, 7.2))):
            o = V3(s * (5.2 + 1.4 * i), Y(112) - 4.5 * i, 19.)
            d = unit(V3(s * lx, up, .50 - .12 * i))
            R = frame(unit(np.cross(d, unit(V3(-s * .1, .9, .3))) * s), d)
            n_ = 9
            g = np.arange(n_) / n_ * 2 * np.pi
            e = np.stack([np.sin(g) * wide * (.72 + .28 * -np.cos(g)), (1 - np.cos(g)) / 2 * long_, 1.2 * np.sin(g * 2)], 1)
            rows_ = np.array([e * [.93, 1, 1] + (0, 0, -.45), e + (0, 0, -.3), e + (0, 0, .3), e * [.93, 1, 1] + (0, 0, .45)])
            v, t_ = rings(rows_)
            bits.append((v @ R.T + o, t_, i, np.concatenate([v[:, :2], np.full((len(v), 1), long_)], 1)))

    def wing(a):
        x, y, L = a['q'].T
        c = hexc('#a89f82') * photo('linen', x, y, 26)
        mid = y / L
        an = x / (3. + y * .55)
        c = pick((np.abs((an * 2.6) % 1 - .5) < .10) & (mid < .86) & (mid > .08), c * .55, c)         # its veins: they run out from the root, none across
        return c * (.72 + .35 * mid)[:, None]
    f.put(made(bits, 104, lambda X: f.weights(len(X), chest=1.), wing, crease=50))
    boot(f, BOOT, high=16, lip=False)
    mitten(f, GLOVE, 'wool')

# ================================================================ with a pot on its hood
if N == 'pot':
    SACK, GREY, TIN = hexc('#7d6b4c'), hexc('#575a58'), hexc('#6d6b68')
    legs('#463b30', low=12.)
    sleeve(f, lambda a: worn(woven(a['u'], a['v'], hexc('#5f6257'), 'wool', 40, .9), a), rad=(5.4, 6.2, 6.0, 5.8, 5.6, 5.8), to=.90, cols=8, rows=6)
    yb = Y(90)

    def sack(a):
        x, y, z = a['p'].T
        c = worn(woven(a['u'], a['v'], SACK, 'burlap', 36, 1.2), a, .5, 50)
        c = pick(np.abs(55 - a['t'] - 2.6) < .45, c * .6, c)
        return over(c, hexc('#4c3a28'), step(.56, .72, noise.fbm(a['p'] + 30, .10, 3)) * .4)
    net = top('sack', TUNIC, sack, 1.5, 8, 7., yb=yb)
    E_ = belt(f, net, yb, 5.4, hexc('#4a2f1e'), cols=12, stitched=False)
    f.put(made([(*board(E_ + (1.5, 0, 0), (3.4, 3.6, .8), .9)[:2], 0)], 24, lambda X: f.weights(len(X), hips=.55, spine=.45), lambda a: iron(a['p'], a['n'], BRASS)))
    grey = lambda a, c=1.: worn(woven(a['u'], a['v'], GREY * c, 'wool'), a, light=.36)
    cape('mantle', lambda a: pick(np.abs(39 - a['t'] - 2.2) < .45, grey(a, .95) * .6, grey(a, .95)), 0., 1.3)
    CAP = PEAKED.copy()
    CAP[:, 4] = np.minimum(CAP[:, 4], 39.5)
    CAP[:, 1] = np.where(CAP[:, 1] > 4, 4 + (CAP[:, 1] - 4) * .74, CAP[:, 1])
    q = hood(f, grey, CAP, cols=15, rows=10)
    rimmed(q, grey)
    scarf(lambda a: worn(woven(a['u'], a['v'], hexc('#6e3f33'), 'wool', 40), a, light=.42), 14, 5)
    # the saucepan: upside down, pushed back so that it can see
    Rp = frame((0, .30, -1), (-.10, 1, .3))
    c0 = HEAD + V3(0, 30.0, 2.2) * k
    r1, r2, h = 20.4 * k, 18.6 * k, 17. * k
    prof = [(.05, h - 2.0), (r2 - 1.4, h - 2.0), (r1 - 1.4, -.2), (r1 + .5, -.7), (r1 + .7, .9), (r1, 1.6), (r2 + .5, h * .72), (r2, h - 1.6), (r2 - 2.2, h), (.05, h + .15)]
    v, t_, o = spun(prof, 14)
    bits = [(v @ Rp.T + c0, t_, 0, o)]
    side = unit(V3(-.86, 0, .52))                                                # the handle: out to its left and back
    o1 = side * (r1 - 1.) + V3(0, 4.6, 0)
    path = [o1, o1 + side * 6 + V3(0, .8, 0), o1 + side * 17 + V3(0, 3.6, 0), o1 + side * 30 + V3(0, 6.2, 0)]
    v, t_ = tube(path, [2.3, 1.7, 1.9, 2.5], 6, (0, 1, 0), squash=1.35)
    bits.append((v @ Rp.T + c0, t_, 1, v))
    v, t_, o = spun([(.05, -.9), (3.2, -.8), (3.3, .8), (.05, 1.)], 8, V3(0, 4.6, 0) + side * (r1 - .4), frame(V3(0, 1, 0), side)[:, [0, 2, 1]])
    bits.append((v @ Rp.T + c0, t_, 0, v))

    def pan(a):
        q_, i = a['q'], a['id']
        an = np.arctan2(q_[:, 0], q_[:, 2]) * 22
        c = TIN * photo('leather_old', an, q_[:, 1], 30) ** 1.1 * (.92 + .22 * noise.fbm(q_, .12, 3))[:, None]
        rr = np.hypot(q_[:, 0], q_[:, 2])
        c = over(c, hexc('#241f1c'), step(5., 15., q_[:, 1] + 5 * noise.fbm(q_ + 5, .12, 3)) * .62)         # what the fire did to its bottom
        c = over(c, hexc('#5f4029'), step(.60, .72, noise.fbm(q_ + 70, .16, 3)) * .5)
        c = pick((rr < r2 - 1.5) & (q_[:, 1] < h - 1.9), c * .3, c)
        return pick(i > .5, pick(rr > r1 + 9, wood(np.stack([q_[:, 1], rr, q_[:, 1]], 1), hexc('#6b4a30')), c * .9), c)
    f.put(made(bits, 118, lambda X: f.weights(len(X), head=1.), pan, crease=40))
    # and its lid for a shield, on the back
    Rl = frame((.12, .10, 1), (0, 1, 0))
    c1 = V3(0, Y(103), 22.)
    prof = [(.05, -1.3), (14.2, -1.2), (15.2, -.2), (14.4, .8), (9., 2.0), (3., 2.8), (.05, 2.9)]
    v, t_, o = spun(prof, 13)
    v2, t2, o2 = spun([(1.3, 2.4), (1.5, 4.6), (3.0, 5.6), (2.7, 7.4), (.05, 8.)], 7)
    to = lambda v: v[:, [0, 2, 1]] @ Rl.T + c1
    f.put(made([(to(v), t_, 0, o), (to(v2), t2, 1, o2)], 64, lambda X: f.weights(len(X), chest=1.),
               lambda a: pick(a['id'] > .5, wood(a['q'], hexc('#5d3f29')), pick(np.abs(np.hypot(a['q'][:, 0], a['q'][:, 2]) - 11.2) < .7, TIN * .55, TIN * photo('leather_old', a['q'][:, 0], a['q'][:, 2], 28) ** 1.1)), crease=40))
    boot(f, BOOT, high=17)
    mitten(f, GLOVE)

# ================================================================ the sleeper's, and wide awake
if N == 'pillow':
    LINEN, BLUE, CREAM = hexc('#a09576'), hexc('#4f5d69'), hexc('#86703f')
    PATCH = np.array([hexc(x) for x in ('#86703f', '#74463a', '#525c66', '#5f6142', '#91876c', '#5e474a')])

    def shirt(a):
        c = woven(a['u'], a['v'], LINEN, 'linen', 40, .8)
        c = pick((a['u'] / 5.2) % 1 < .2, c * [.60, .68, .78], c)
        return worn(c, a, .4, 28)

    def quilt(a):
        size = 9.5
        u, v = a['u'] / size, a['v'] / size
        j = np.floor(v)
        u = u + .5 * (j % 2)                                                       # laid like bricks: seams meet, but never cross
        i = np.floor(u)
        x, y = u - i, v - j
        n = (rand(i, j, 3.) * len(PATCH)).astype(int)
        n = np.where(n == (rand(i - 1, j, 3.) * len(PATCH)).astype(int), (n + 2) % len(PATCH), n)
        c = PATCH[n] * photo('wool', a['u'], a['v'], 40)
        e = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) * size
        return worn(c * (.62 + .50 * step(0, 1.9, e))[:, None], a, light=.26)
    legs('#7a6a55', low=7., rad=(7.0, 6.6, 6.2, 5.8, 5.2, 4.2), slack=1.25, rows=6)
    sleeve(f, shirt, rad=(5.6, 6.6, 6.6, 6.8, 6.8, 7.4), to=.95, slack=1.25, cols=8, rows=7)
    top('shirt', TUNIC[:5] + [[Y(72), 19.5, 16, 16.5], [32, 22, 18.5, 20]], shirt, 2.0, 7, 2., rows=9, nv=64)
    cape('quilt', quilt, 2., 1.2, cols=16)

    def cap(a, c=1.):
        """knitted in broad bands that run round the hood"""
        s = np.abs((a['u'] / 2.6) % 1 - .5) * 2
        knit = .84 + .28 * np.abs(((a['v'] / 2.4 + s * .5) % 1) - .5) * 2
        q_ = pick(((a['v'] - rim) / 13.) % 1 < .5, BLUE, CREAM) * photo('wool', a['u'], a['v'], 40) * (knit * c)[:, None]
        return worn(q_, a, light=.34)
    LONG = [[14.5, -6, 12, 17, 17, 11.6, 1.7], [14.5, -13, 12, 18.4, 18.4, 12.6, 1.7], [14.5, -17, 13, 21.5, 21.5, 15.2, 1.75], [15, -13.5, 14, 24.5, 24.5, 17.2, 1.85], [15, -5, 20, 26, 27, 18.6, 1.9],
            [18, 2, 36, 25.5, 25, 18.8, 1.9], [30, 4, 58, 20, 17, 16.4, 1.9], [41, 4, 84, 13, 11, 12.0, 2], [47, -3, 116, 9, 7.4, 8.2, 2],
            [45, -14, 150, 6.6, 5.6, 6.0, 2], [37, -22, 172, 4.8, 4.4, 4.6, 2], [29, -25, 180, 3.4, 3.2, 3.2, 2], [25, -25.5, 180, .1, .1, .1, 2]]
    A_ = np.radians(74)

    def aside(P, r):
        t = A_ * np.interp(r, [5, 6, 7, 8], [0, .15, .65, 1])[:, None]
        z = P[..., 2] - 4 * k
        return np.stack([P[..., 0] * np.cos(t) + z * np.sin(t), P[..., 1], 4 * k + z * np.cos(t) - P[..., 0] * np.sin(t)], -1)
    rim = 0.
    q = hood(f, cap, LONG, cols=14, rows=15, horn=True, change=aside, hold=lambda r: np.interp(r, [3, 5, 7, 12], [.25, .3, .6, .95]), slack=lambda r: np.interp(r, [3, 6, 8, 12], [1.04, 1.05, 1.14, 1.08]),
             tip=lambda X: step(34 * k, 47 * k, X[:, 1] - UP + np.maximum(-X[:, 0] - 12, 0) * 2.) * step(4, 16, -X[:, 0]))
    rim = q.rim
    q.paint = lambda a: pick(a['v'] < rim, CREAM * photo('wool', a['u'], a['v'], 30) * np.where((a['u'] / 2.2) % 1 < .3, .66, 1.)[:, None], pick(np.abs(a['v'] - rim - .5) < .6, cap(a) * .5, cap(a)))
    end = q.net[0][-1].mean(0)
    v, t_, _ = spun([(.05, -5.4), (3.4, -4.2), (5.2, -1.2), (4.9, 2.), (2.8, 4.6), (.05, 5.2)], 8, end + (0, -3.4, 0))
    f.put(made([(v, t_, 0)], 34, lambda X: f.weights(len(X), tip=1.), lambda a: CREAM * 1.1 * photo('hair', a['p'][:, 0] * 2, a['p'][:, 1] * 2, 14) * (.8 + .4 * noise(a['p'], .5))[:, None], crease=70))
    # the pillow goes everywhere
    P_ = []
    for x, z, h in ((-1, 0, .7), (1, 0, .7), (-.86, -1, .5), (.86, -1, .5), (-.86, 1, .5), (.86, 1, .5), (0, -1.05, .8), (0, 1.05, .8), (-.5, 0, 1), (.5, 0, 1)):
        for y in (-1, 1):
            P_.append((x * 17, y * h * 5.4, z * 11.5))
    P_ += [(sx * 19, 0, sz * 13) for sx in (-1, 1) for sz in (-1, 1)]
    v, t_, o = lump(P_, frame((.10, 1, .22), (.06, .22, -1)), (1, Y(101), 26.))

    def pillow(a):
        q_ = a['q']
        c = hexc('#a39a80') * photo('linen', q_[:, 0], q_[:, 2], 40)
        c = pick((q_[:, 0] / 5.6) % 1 < .16, c * [.62, .70, .80], c)
        c = pick(np.abs(q_[:, 1]) < .6, c * .6, c)
        return over(c, hexc('#5a4630'), step(.52, .75, noise.fbm(q_ + 40, .08, 3)) * .4)
    f.put(made([(v, t_, 0, o)], 84, lambda X: f.weights(len(X), chest=1.), pillow, crease=50))
    boot(f, BOOT, high=13, lip=False, scan='felt')
    mitten(f, GLOVE, 'wool')

# ================================================================ the lantern's, with a small light of its own
if N == 'light':
    SOOT, ROBE, INNER, WARM = hexc('#40544e'), hexc('#5f4a38'), hexc('#7a6d56'), np.array([1.5, .74, .22])
    LAMP = TIP + V3(0, -9.6, 0)

    def lit(c, a, far=44., much=1.):
        d = LAMP - a['p']
        r = np.linalg.norm(d, axis=1)
        face = np.clip((d / r[:, None] * a['n']).sum(1) * .7 + .3, 0, 1)
        return c * (1 + much * (step(far, 6, r) ** 1.6 * face)[:, None] * WARM * 1.4)
    legs('#3f3a35', low=16.)
    sleeve(f, lambda a: lit(worn(woven(a['u'], a['v'], INNER, 'linen', 40, .8), a), a), rad=(5.0, 5.8, 5.6, 5.4, 5.2, 5.6), to=.90, cols=8, rows=6)
    yb = Y(90)

    def coat(a):
        c = worn(woven(a['u'], a['v'], ROBE * 1.05, 'herringbone', 34, .9), a, .5, 50, .36)
        c = pick(np.abs(55 - a['t'] - 2.8) < .45, c * .6, c)
        return lit(c, a, 52)
    net = top('coat', TUNIC[:5] + [[Y(76), 19, 15.5, 16], [46, 22, 18.5, 19]], coat, 1.7, 7, .7, rows=9, yb=yb, nv=60)
    E_ = belt(f, net, yb, 4.6, hexc('#4a2f1e'), cols=12, stitched=False)
    soot = lambda a, c=1.: lit(worn(woven(a['u'], a['v'], SOOT * 1.05 * c, 'wool'), a, light=.36), a)
    cape('mantle', lambda a: pick(np.abs(39 - a['t'] - 2.2) < .45, soot(a, .95) * .6, soot(a, .95)), -2., 1.1, cols=14, rows=5)
    T = [[15, -6, 12, 17, 16, 11.4, 1.4], [15, -13.5, 12, 18, 18, 11.9, 1.3], [15, -17.5, 13, 20.5, 21, 13.8, 1.3], [15, -14, 14, 22.5, 24, 15.6, 1.4], [15, -5, 20, 25, 27, 17.2, 1.5],
         [18, 2, 36, 25, 25, 17.6, 1.6], [29, 4, 58, 19, 17, 14.8, 1.8], [40, 4, 82, 12.5, 11.5, 10.4, 1.9], [49.5, 0, 108, 8, 7.2, 6.8, 2], [56, -9, 140, 5.2, 4.8, 4.4, 2],
         [58, -20, 172, 3.6, 3.4, 3.2, 2], [56.6, -28, 200, 2.4, 2.4, 2.2, 2], [55, -32, 220, .1, .1, .1, 2]]

    def aside(P, r):
        t = SIDE * np.interp(r, [5, 6, 7, 8], [0, .12, .6, 1])[:, None]
        z = P[..., 2] - 4 * k
        return np.stack([P[..., 0] * np.cos(t) + z * np.sin(t), P[..., 1], 4 * k + z * np.cos(t) - P[..., 0] * np.sin(t)], -1)
    q = hood(f, soot, T, cols=13, rows=14, horn=True, change=aside, hold=lambda r: np.interp(r, [3, 5, 7, 12], [.2, .3, .75, .96]), slack=lambda r: np.interp(r, [3, 6, 8, 12], [1.05, 1.06, 1.14, 1.08]),
             tip=lambda X: step(40 * k, 52 * k, X[:, 1] - UP) * step(8, -12, 4 + X[:, 0] * np.sin(SIDE) + (X[:, 2] - 4) * np.cos(SIDE)))
    rimmed(q, soot)
    scarf(lambda a: lit(worn(woven(a['u'], a['v'], INNER * .9, 'wool'), a, light=.4), a), 14, 5)
    # its light: a jar with a flame in it, on a string
    bits = [(*spun([(.05, -5.2), (3.8, -5.1), (4.6, -3.6), (4.6, 2.0), (3.1, 4.0), (.05, 4.1)], 9, LAMP)[:2], 1)]
    bits.append((*spun([(.05, 3.7), (3.5, 3.7), (3.6, 5.4), (.05, 5.8)], 9, LAMP)[:2], 0))
    bits.append((*tube([LAMP + (0, 5.2, 0), LAMP + (.3, 7.6, .2), TIP + (0, 1., 0)], .55, 4)[:2], 2))

    def jar(a):
        p = a['p'] - LAMP
        side = p @ V3(.7, 0, .7)
        fl = np.exp(-(side / 1.6) ** 2 - ((p[:, 1] + 1.) / 2.8) ** 2)
        c = hexc('#b8722c') * (.85 + .3 * noise(a['p'], .5))[:, None] + fl[:, None] * np.array([.5, .55, .42])
        c = pick(np.abs(a['id']) < .3, iron(a['p'], a['n'], IRON * .7), c)
        return pick(a['id'] > 1.5, ROPE * np.ones_like(c), c)
    f.put(made(bits, 56, lambda X: f.weights(len(X), lantern=1.), jar, crease=35, lamp=lambda v, i: np.where(np.abs(i - 1) < .3, .82, 0.)))
    boot(f, BOOT, high=20)
    mitten(f, GLOVE)

f.save(OUT)
if '--no-peek' not in sys.argv:
    peek(OUT, f.name, '/tmp/s/%s.png' % f.name, high=62 * f.size / .62, zoom=1.75 * .62 / f.size)

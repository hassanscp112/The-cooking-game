"""The farmer: brings the village its vegetables every morning. Under a straw hat as wide as a table, hung with onions and garlic against the flies;
something has bitten a piece out of it. It carries half the field about on its feet, and on one of them something has come up.
    python3 village/farmer.py ../../game/assets/travelers/"""
from people import *

BEET, SHIRT, HOSE, WRAP, GLOVE = hexc('#542e30'), hexc('#8c8360'), hexc('#4d4a3a'), hexc('#8a7a58'), hexc('#6f5a3c')
SOIL, CLOTH, REED, MOSS = hexc('#4a3423'), hexc('#86765a'), hexc('#8d733f'), hexc('#4f5a3a')
k = .80
HANG = (62, 104, 148, -158, -112, -68)                                                       # degrees round from its face: nothing hangs before it
f = Folk('farmer', leg=.98, trunk=1.04, broad=1.04, arm=1.06, fat=.96, skull=k, foot=1.06, extra=[('hang_' + 'abcdef'[i], 'head', (0, 150 - i, 0)) for i in range(6)])
w, Y = f.where, f.Y
HEAD = w['head']
yb = Y(92)


def hose(a):
    c = worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .3, 40)
    y = a['p'][:, 1]
    s = (y + a['u'] * .2) / 4.8                                                                # strips of sacking round the shins
    e = WRAP * photo('burlap', a['u'], a['v'], 30) * np.where(s % 1 < .18, .55, 1.)[:, None] * (.88 + .24 * rand(np.floor(s), 1.))[:, None]
    x = np.abs(a['p'][:, 0]) - 11.
    knee = (np.abs(x) < 5.4) & (np.abs(y - 43) < 5.6) & (a['p'][:, 2] < 0)                        # its knees have seen every row
    c = pick(knee, hexc('#7a5f3e') * photo('leather', a['u'], a['v'], 24), c)
    c = pick(knee & (np.maximum(np.abs(x) / 5.4, np.abs(y - 43) / 5.6) > .80) & (((x + y) / 1.6) % 1 < .5), hexc('#b39a68'), c)
    return over(pick(y < 33, e, c), SOIL * 1.1, step(34, 10, y + 9 * (noise(a['p'], .22) - .5)) * .9)


trousers(f, hose, rad=(9.4, 9.4, 9.0, 7.6, 6.4, 6.4), low=13., slack=1.2, rows=8)

# ------------------------------------------------------------ the field on its feet
F, z_ = w['foot_R'], f.foot
foot = V3(F[0] + .6, 0, 0)
LUMPS = [((0, 5.0, 2.5), (7.6, 6.6, 7.4)), ((.4, 4.6, -7.5), (8.2, 5.8, 8.6)), ((1.6, 3.6, -14.5), (6.6, 4.4, 5.6)), ((-4.6, 3.0, -10.5), (4.6, 3.4, 5.0)), ((6.2, 2.8, -3.0), (4.0, 3.2, 5.6)), ((-3.2, 3.2, 7.6), (4.6, 3.6, 3.6))]


def clod_(p):
    d = np.full(p.shape[:-1], 1e3)
    for c, r in LUMPS:
        d = smin(d, ellipsoid(p, foot + V3(*c) * z_, np.array(r) * z_), 1.6)
    d = d + (noise(p + 40, .22) - .5) * 2.6
    return np.maximum(d, .05 - p[..., 1])


def soil(a):
    p = a['p'] * [np.sign(a['p'][:, :1].mean()), 1, 1]
    c = SOIL * (.62 + .80 * noise.fbm(p, .40, 3))[:, None] * photo('moss', p[:, 0] + p[:, 1], p[:, 2], 18) ** .5
    c = over(c, SOIL * 1.7, step(.62, .78, noise(p + 9, .30)) * .5)                              # dry on top, wet below
    c = over(c, c * .55, step(4, .5, p[:, 1]))
    c = pick(noise(p + 3, 1.2) > .80, hexc('#7f6f58'), c)                                       # little stones
    return pick((rand(np.floor(p[:, 0] / .7 + p[:, 1] * .5), np.floor(p[:, 2] / 2.4 + p[:, 1] * .3), 3.) > .975) & (p[:, 1] > 3), hexc('#7c693e'), c)


f.both(solid(clod_, foot + (-14, -1, -25), foot + (14, 15, 16), .8, 230, 84, lambda X: (lambda t: f.weights(len(X), toe_R=t, foot_R=1 - t))(step(-8, -13, X[:, 2])), soil, crease=60))
bits = []
b0 = foot + V3(2.0, 8.2, -9.0) * z_
for i, (a_, l_, c_) in enumerate(((.5, 9.5, .5), (2.6, 8.0, .9), (4.5, 10.5, .25))):
    d = V3(np.sin(a_), 0, np.cos(a_))
    v, t_, o = leaf(b0 - (0, 1.5, 0), d * c_ + V3(0, 1, 0), V3(0, .5, 0) - d, l_, 2.9, cup=.25, curl=-.7, nv=3, tip=.2, shape=[(0, .18), (.35, .3), (.65, 1.), (.88, .7), (1, .1)])
    bits.append((v, t_, 0, o))
f.put(made(bits, 40, lambda X: f.weights(len(X), foot_R=1.), lambda a: veins(a['q'], hexc('#6d8a45'), hexc('#a3b072'), 4.), crease=60))

# ------------------------------------------------------------ shirt and smock
linen = lambda a: worn(woven(a['u'], a['v'], SHIRT, 'linen', 40, .8), a, .1)
sleeve(f, linen, rad=(5.8, 5.6, 5.8), start=.05, to=.93, cols=8, rows=6, slack=1.18)


def beet(a, c=1.):
    """dyed in its own beetroots, and not evenly"""
    e = worn(woven(a['u'], a['v'], BEET * c, 'linen', 36, 1.), a, .5, 58, .34)
    e = over(e, hexc('#6e4a44'), step(.52, .76, noise.fbm(a['p'] + 15, .07, 3)) * .5)
    return e


sleeve(f, beet, rad=(6.6, 7.8, 8.0, 7.6, 7.1, 7.4), to=.36, cols=9, rows=8, slack=1.22, cap=True)


def smock(a):
    x, y, z = a['p'].T
    c = beet(a)
    c = pick(np.abs(a['t'] - 63 + 2.8) < .5, c * .6, c)
    g = np.abs(((a['u'] / 2.7) + .25 * np.sin(y / 1.5)) % 1 - .5) * 2                              # gathered with pale thread at the chest: wavy lines that never meet
    c = pick((y > Y(108)) & (y < Y(121)) & (g > .80) & ((y / 1.1) % 1 < .62), hexc('#b09a80'), c)
    for x0, y0, rx, ry, col, s_ in ((-9., Y(71), 6.2, 5.4, hexc('#7a6a4a'), -1), (8.5, Y(76), 5.4, 6.0, CLOTH * 1.05, 1)):
        d = np.maximum(np.abs(x - x0 + .12 * (y - y0)) / rx, np.abs(y - y0 - .1 * (x - x0)) / ry)
        m = (d < 1) & (z * s_ > 0)
        c = pick(m, worn(woven(a['u'] + 5, a['v'], np.asarray(col), 'burlap', 26, 1.), a), c)
        c = pick(m & (d > .84) & (((x + y) / 1.7) % 1 < .5), hexc('#bda884'), c)
    return c


net = body_cloth(f, 'smock', [[Y(129), 8, 7, 7], [Y(123), 17.5, 10, 11], [Y(112), 19.5, 12.8, 13.2], [Y(100), 18, 12.8, 13.2], [Y(92), 17.4, 12.6, 13], [Y(80), 21.5, 16.5, 17.5], [56, 25, 20, 21.5]],
                 smock, yb=yb, deep=2.2, n=11, seed=11., front=.6, rows=9, cols=19, nu=132)


def sacking(a):
    """an old sack tied round it, with the earth of all those hands wiped off on it"""
    x, y, _ = a['p'].T
    c = woven(a['u'], a['v'], hexc('#8f7a52'), 'burlap', 28, 1.25, .10)
    c = pick((a['s'] < 1.6) | (a['s'] > 41.4) | (a['t'] > 45.4), c * .7, c)
    for i, (px, py, r_) in enumerate(((-9, 76, 5.), (8.5, 78, 5.6), (-11, 68, 3.6), (11.5, 69, 4.), (2, 62, 4.6))):
        for j in range(4):                                                                     # four fingers each, pulled down
            d = np.hypot((x - px - (j - 1.5) * r_ * .42) / (r_ * .17), (y - py + .5 * abs(j - 1.5)) / (r_ * .95))
            c = over(c, SOIL * 1.1, step(1.1, .6, d) * .6)
    c = over(c, SOIL, step(64, 50, y + 8 * (noise(a['p'], .2) - .5)) * .6)
    return worn(c, a, .3, 60, .3)


an = apron(f, net, [[yb - .5, 15], [Y(85), 19], [70, 22.5], [50, 23.5]], sacking, yb, rows=6, out=1.8, wave=.6, gap=1.8)
belt(f, np.concatenate([net.reshape(-1, 3), an.reshape(-1, 3)]), yb, 4.6, hexc('#4b3524'))
kerchief(f, lambda a: pick((a['v'] / 3.8) % 1 < .2, MOSS * 1.5 * photo('wool', a['u'], a['v'], 34), worn(woven(a['u'], a['v'], MOSS, 'wool', 40), a, light=.42)),
         [[Y(136), 10.6, 9.8, 10.6], [Y(133.5), 13.4, 12.0, 12.8], [Y(130), 16.6, 14.0, 15.0], [Y(124), 20, 15.8, 17.6]], cols=17, rows=6, long_=1.5, dip=4.)

# ------------------------------------------------------------ a plain cloth hood, and on it the hat
CAP = np.array([[-5., -9., -2., 15, 29.6, 11.8, 1.85], [-12., -16.4, -3., 15, 30.8, 12.4, 1.85], [-14., -18.6, -5., 15, 33., 14.6, 1.85], [-10.5, -14.6, -7., 15, 35.2, 16.6, 1.9], [-3., -5., -8.6, 14, 36.6, 18.0, 1.95],
                [5., 6., -8.6, 13, 36.6, 18.4, 1.95], [11., 14.6, -7., 12, 33., 16.8, 1.95], [16., 20.6, -3.6, 11, 25.6, 13., 1.95], [19.2, 22., 2., 10.5, 18.4, 7.6, 2.], [21.3, 21.4, 10., 10.5, 11., .02, 2.]])
q = hood(f, None, CAP, cols=15, rows=9, drape=False)
rim = q.rim
q.paint = lambda a: pick(np.abs(a['v'] - rim) < .5, CLOTH * .55, worn(woven(a['u'], a['v'], CLOTH, 'burlap', 30, 1.2), a, light=.4))

O = HEAD + V3(0, 29.5, 4.0) * k
TIP = np.radians(13)                                                                          # pushed back: the face stays free, and from behind one sees all of it
M = np.array([[1, 0, 0], [0, np.cos(TIP), np.sin(TIP)], [0, -np.sin(TIP), np.cos(TIP)]]).T
BRIM, N_ = 52., 60
g = np.arange(N_) / N_ * 2 * np.pi                                                              # 0 behind, then to its right
BITE = np.radians(38)
off = (g - BITE + np.pi) % (2 * np.pi) - np.pi
edge = BRIM * (1 + .016 * np.sin(5 * g + 1) + .012 * np.sin(11 * g) + .010 * (rand(np.arange(N_), 2.) - .5))
bite = np.sqrt(np.maximum(0, 1 - (off / .40) ** 2)) * 20. * (1 + .16 * np.abs(np.sin(off * 21)))      # two rows of teeth have been here
edge = edge - bite
rows_ = []
for r_, y_, lie in ((.02, 19.6, 0), (7.5, 19.2, 0), (14.5, 16.2, 0), (18.6, 10.0, 0), (20.4, 2.6, 0), (22.6, .6, 0), (34., 1.2, .5), (1., 0, 1), (1., -1.5, 1), (34., -.4, .5), (20.0, -1.2, 0), (17.5, 2., 0)):
    if r_ == 1.:
        R_ = edge
        h_ = y_ - 1.6 + 1.5 * np.sin(2 * g + .6) + .9 * np.sin(3 * g + 2.)
    else:
        R_ = np.minimum(np.full(N_, r_), edge - 1.5) if r_ > 25 else np.full(N_, r_)
        h_ = y_ + lie * (1.5 * np.sin(2 * g + .6) + .9 * np.sin(3 * g + 2.)) * .8
    rows_.append(np.stack([R_ * np.sin(g), h_ * np.ones(N_), R_ * np.cos(g)], 1))
rows_ = np.array(rows_)
Hat = rows_ * k @ M.T + O
lie = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rows_[:, N_ // 2], axis=0), axis=1))])


def straw_hat(a):
    """one long plait, sewn round and round"""
    p = (a['p'] - O) @ M / k
    r, an, y = np.hypot(p[:, 0], p[:, 2]), np.arctan2(p[:, 0], p[:, 2]), p[:, 1]
    along = np.where(r > 20.5, r, 20.5 + np.maximum(0, y)) + an / (2 * np.pi) * 3.4                     # a spiral
    i, t = np.floor(along / 3.4), (along / 3.4) % 1
    s = an * np.maximum(r, 6.) / 2.6
    zig = np.abs((s + np.where(t < .5, t, 1 - t) * 1.1) % 1 - .5) * 2
    c = REED * photo('thatch', an * 22, along, 30) ** .7 * (.84 + .28 * zig)[:, None] * (.90 + .20 * rand(i, 4.))[:, None]
    c = pick((t < .13), c * .58, c)
    c = over(c, hexc('#7d6a3c'), step(.50, .72, noise.fbm(a['p'] + 51, .06, 3)) * .55)
    c = over(c, hexc('#54452a'), step(.55, .78, noise(np.stack([an * 5, r * .1, r * 0], 1), 1.)) * .35)           # dark where rain ran off it
    band_ = (y > 1.6) & (y < 6.2) & (r < 23.) & (r > 16)
    c = pick(band_, worn(woven(an * 20, y, BEET * .95, 'linen', 30, 1.), a), c)
    under = (a['n'] @ M)[:, 1] < -.2
    return pick(under, c * .62, c)


f.wear(Hat, True, 40, 11, straw_hat, lambda X: f.weights(len(X), head=1.), lays=False, crease=50, keep_rows=[4, 5, 7, 8, 10])

# ------------------------------------------------------------ what hangs from it
ONION, RED, GARLIC = hexc('#a8702f'), hexc('#7c2f42'), hexc('#b9ae94')
bits = []
for i, d_ in enumerate(HANG):
    a_ = np.pi - np.radians(d_)                                                                # round from behind
    j = int(np.round((a_ % (2 * np.pi)) / (2 * np.pi) * N_)) % N_
    h = Hat[8, j] * .93 + (O + M @ V3(0, -2, 0)) * .07
    n_ = 'hang_' + 'abcdef'[i]
    w[n_] = h
    L = (15.5, 12.0, 14.0, 11.0, 15.0, 12.5)[i] * .9
    c = h - (0, L, 0)
    garlic = i in (1, 4)
    r_ = (3.7, 3.3, 4.0, 3.6, 3.2, 3.9)[i]
    prof = [(.05, -r_ * .96), (r_ * .72, -r_ * .74), (r_, -.05 * r_), (r_ * .78, r_ * .62), (r_ * .22, r_ * 1.12), (.05, r_ * 1.5)]
    v, t_, o = spun(prof, 8, c)
    bits.append((i, [(v, t_, 1 if garlic else 2 + i % 2, v - c), (*tube([h + (.2, 1, 0), lerp(h, c, .5) + (-.3, 0, .2), c + (.2, r_ * 1.2, 0)], [.62, .62, .75], 4)[:2],) + (0,)]))
all_ = [(x[0], x[1], x[2] + .1 * i, x[3] if len(x) > 3 else x[0] * 0) for i, two in bits for x in two]


def hangs_(X):
    d = np.stack([np.linalg.norm((X - w['hang_' + 'abcdef'[i]])[:, [0, 2]], axis=1) for i in range(6)], 1)
    o = np.zeros((len(X), len(f.names)))
    for i in range(6):
        o[d.argmin(1) == i, f.B['hang_' + 'abcdef'[i]]] = 1
    return o


def bulbs(a):
    i = np.floor(a['id'] + .02)
    an = np.arctan2(a['q'][:, 0], a['q'][:, 2])
    c = pick(i < .5, STRING * .9 * np.ones((len(an), 3)), pick(i < 1.5, GARLIC * np.ones((len(an), 3)), pick(i < 2.5, ONION * np.ones((len(an), 3)), RED * np.ones((len(an), 3)))))
    line = np.abs(np.sin(an * np.where(i < 1.5, 3, 5))) < np.where(i < 1.5, .22, .16)
    c = pick(line & (i > .5), c * .68, c)
    c = over(c, hexc('#8c7a58'), step(2.2, 3.8, a['q'][:, 1]) * (i > .5) * .8)
    return c * (.88 + .24 * noise(a['p'], .5))[:, None]


f.put(made(all_, 96, hangs_, bulbs, crease=60))
mitten(f, GLOVE, 'leather_old')
f.save(OUT)
peek(OUT, 'farmer', '/tmp/s/farmer.png', high=98, zoom=.94)

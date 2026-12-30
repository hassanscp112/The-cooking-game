"""The one by the bread oven: crochets a scarf and already wears the beginning of it. For a hood it took the cosy off its own teapot, with the
hole for the spout and the slit for the handle. So the tea is cold, and it is warm.
    python3 village/knitter.py ../../game/assets/travelers/"""
from people import *

OAT, BRICK, TEAL, MUST, DARK, PLUM = hexc('#a3936f'), hexc('#83402c'), hexc('#48635f'), hexc('#9c7430'), hexc('#3c3029'), hexc('#5b3b40')
k = .84
UP = .98 * 80 + 48 * .96 + 8
f = Folk('knitter', leg=.98, trunk=.96, broad=.90, arm=1.02, fat=.84, skull=k, foot=.94, extra=[('tip', 'head', (0, UP + 47 * k, 3))])
w, Y = f.where, f.Y
HEAD = w['head']

trousers(f, lambda a: worn(woven(a['u'], a['v'], DARK, 'burlap'), a, .3, 30), rad=(7.6, 7.2, 6.6, 6.0, 5.6, 5.2), low=12., slack=1.1)
boot(f, hexc('#6d5a4a'), high=12, lip=False, scan='felt', sole='#3d3028', round_=1.2, top=.80)
RINGS = [OAT, BRICK, OAT, TEAL, OAT, MUST]
sleeve(f, lambda a: worn(knit(a['u'], a['v'], hexc('#8d8162')), a, light=.36), rad=(6.2, 7.0, 7.0, 6.8, 6.6, 6.4), to=.92, cols=9, rows=8, slack=1.22)


def skirt(a):
    u, v = a['u'], a['v']
    c = woven(u, v, PLUM, 'wool', 40, 1.)
    c = pick((u / 7.5) % 1 < .12, c * .62, c)
    d = v.max() - v
    c = pick((d > 6) & (d < 8.2), hexc('#8a6d58') * photo('wool', u, v, 40), c)
    c = pick((d > 10) & (d < 11), hexc('#8a6d58') * photo('wool', u, v, 40), c)
    return worn(c, a, .45, 40)


body_cloth(f, 'skirt', [[Y(104), 14.5, 10.5, 11], [Y(96), 15.5, 11.5, 12], [Y(86), 18, 14, 14.5], [56, 22.5, 18, 19], [22, 26, 21, 22.5]], skirt, deep=2.6, n=11, seed=4., rows=9, cols=19)


def cardigan(a):
    x, y, z = a['p'].T
    c = knit(a['u'], a['v'], hexc('#8d8162'))
    d = 55 - a['t']
    c = pick(d < 5.5, hexc('#756a50') * photo('wool', a['u'], a['v'], 30) * np.where((a['u'] / 1.7) % 1 < .4, .66, 1.)[:, None], c)          # a ribbed edge
    s = np.abs(x + .8)
    c = pick((z < 0) & (s < .5), c * .4, c)
    for j in range(4):
        c = pick((z < 0) & (np.hypot(x - 2.4, y - Y(112) + j * 8.4) < 1.15), WOOD * 1.1, c)
    return worn(c, a, light=.36)


net = body_cloth(f, 'cardigan', [[Y(129), 8, 7, 7], [Y(123), 16.5, 9.5, 10.5], [Y(112), 18.5, 12.5, 13], [Y(98), 18, 13, 13.5], [Y(88), 19, 15, 15.5], [Y(80), 20, 16.5, 17]], cardigan, deep=.9, n=7, seed=6., rows=8, nv=56)

ZIG = [TEAL, OAT, BRICK, OAT, MUST, OAT]


def shawl(a):
    """zigzag stripes"""
    u, v = a['u'], a['v']
    z = np.abs((u / 7.4) % 1 - .5) * 2 * 2.4
    s = (v + z) / 3.3
    c = np.array(ZIG)[np.floor(s).astype(int) % 6] * photo('wool', u, v, 34) ** .7
    c = c * np.where((s % 1 < .14), .62, 1.)[:, None] * np.where((u / 1.25) % 1 < .24, .84, 1.)[:, None]
    return worn(c, a, light=.38)


P, Q = around([[Y(133), 8.5, 8, 8], [Y(128), 14.5, 10.5, 11.5], [Y(122), 21, 13, 15], [Y(111), 26, 15.5, 19], [Y(100), 28, 16.5, 22]], 96, 40)
P = pleats(P, [(0, 0), (.4, .4), (1, 1.4)], 7, 6.)
t = np.linspace(0, 1, 40)
P = f.fall('shawl', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.005, gap=1.7)
f.wear(P, True, 20, 7, shawl, f.w_cape, tight=.8, rag=3.0)

BANDS = [BRICK, OAT, TEAL, MUST, PLUM * 1.25]


def scarf(u, v, along):
    i = np.floor(along / 7.).astype(int)
    c = knit(u, v, np.array(BANDS)[i % 5], 2.4)
    return pick((along / 7.) % 1 < .08, c * .6, c)


kerchief(f, lambda a: worn(scarf(a['v'], a['u'], a['u']), a, light=.44), [[Y(137), 11.5, 11, 11.4], [Y(134), 15.0, 13.8, 14.2], [Y(129.5), 18, 15.6, 16.6], [Y(122.5), 21, 16.6, 18.4]], cols=18, rows=8, long_=1.9, dip=7.)
# its loose end, over the left shoulder and down, wide and flat: the place where the work goes on
L = [V3(-7, Y(131), -13), V3(-10.5, Y(122), -17), V3(-11.5, Y(108), -18), V3(-11, Y(92), -20), V3(-12, Y(78), -23), V3(-11, 64, -25)]
kk = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(L, axis=0), axis=1))])
nn = 40
PL = curve(kk, np.array(L), np.linspace(0, kk[-1], nn))
x = np.linspace(-1, 1, 14)
P = np.stack([PL + V3(1, 0, 0) * s * 6.2 + V3(0, 0, .035) * (s * 6.2) ** 2 for s in x], 1)
P = f.fall('end', P, False, hold=np.maximum(step(.10, 0, np.linspace(0, 1, nn)), .04)[:, None] * np.ones(14), bend=.006, gap=1.6, frames=160)
f.wear(P, False, 3, 9, lambda a: worn(scarf(a['u'], a['v'], a['v'] + 3), a, light=.42), lambda X: (lambda s: f.w_cape(X, .4) * (1 - s)[:, None] + f.w_trunk(X, .3, 12.) * s[:, None])(step(Y(120), Y(106), X[:, 1])), hem='bottom sides', thick=1.3, rag=1.4)

# ------------------------------------------------------------ the cosy
COSY = np.array([[-5.0, -8.0, -3, 14, 30.6, 12.0, 1.9], [-13.0, -16.6, -4.6, 14, 32.6, 13.0, 1.9], [-16.6, -20.4, -8.0, 14, 36.0, 15.8, 1.9], [-13.0, -17.0, -11.4, 14, 40.0, 19.4, 1.95],
                 [-5.0, -8.0, -13.2, 14, 44.0, 22.4, 2.05], [4., 3., -13.4, 14, 47.0, 23.6, 2.05], [12.0, 12., -12., 14, 45.0, 22.4, 2.05], [18.6, 19., -8.4, 14, 38.0, 18.4, 2.],
                 [23.0, 24., -3., 14, 29.6, 12.4, 2.], [25.6, 26., 5., 14, 21., 6., 2.], [26.6, 26.7, 13.9, 14, 14.1, .02, 2.]])
CROWN = HEAD + V3(0, 47.5, 3) * k


def gather(P, r):
    """drawn together on top in folds, standing up a little under the pompom"""
    o = P - CROWN
    d = np.hypot(o[..., 0], o[..., 2])
    g = np.arctan2(o[..., 0], o[..., 2])
    m = step(17 * k, 3 * k, d) * (o[..., 1] > -12) * step(2.8, 3.6, r)[:, None]
    P = P + V3(0, 1, 0) * (m * (3.4 + 1.6 * np.sin(g * 9)))[..., None] * k
    side = step(2.8, 4., r)[:, None] * step(9.6, 8.4, r)[:, None] * (1 - m)
    c = P.mean(1, keepdims=True)
    return P + (P - c) * (side * .020 * np.sin(np.arctan2((P - c)[..., 0], (P - c)[..., 1]) * 22))[..., None]


def cosy(a, c_=1.):
    p = a['p']
    o = (p - HEAD) / k
    g = np.arctan2(o[:, 0], -(o[:, 2] - 3)) * 21
    y = o[:, 1] + 1.4 * np.sin(g * .3) * .3
    i = np.floor((y + 14) / 5.4).astype(int)
    COLS = np.array([BRICK, BRICK, OAT, TEAL, OAT, BRICK, MUST, BRICK, OAT, TEAL, OAT, BRICK, BRICK])
    s = (y + 14) / 5.4 % 1
    c = knit(g, y, COLS[i.clip(0, 12)], 2.5)
    z = (i % 2 == 1) & (np.abs(s - .5 - .30 * np.sin(g / 5.2 * 2 * np.pi)) < .15)                      # a wavy thread through every second band
    c = pick(z, OAT * 1.12 * photo('wool', g, y, 30), c)
    c = pick(s < .10, c * .62, c)
    top = np.hypot(o[:, 0], o[:, 2] - 3)
    c = pick((o[:, 1] > 38) & (top < 11), knit(g, y, BRICK * .92, 2.5) * (.78 + .3 * np.abs(np.sin(np.arctan2(o[:, 0], o[:, 2] - 3) * 4.5)))[:, None], c)
    return worn(c, a, light=.36) * c_


q = hood(f, cosy, COSY, cols=18, rows=12, change=gather, drape=False)
rim = q.rim
rib = lambda a: OAT * 1.05 * photo('wool', a['u'], a['v'], 30) * np.where((a['u'] / 2.1) % 1 < .42, .56, 1.)[:, None]
q.paint = lambda a: pick(a['v'] < rim + 2.2, rib(a), pick(a['v'] < rim + 2.9, cosy(a, .5), cosy(a)))

# the pompom, and where the spout came out: a hole with a thick edge, nothing in it
bits = []
v, t_, o = spun([(.05, -6.4), (4.4, -5.0), (6.9, 0), (4.6, 5.0), (.05, 6.6)], 10)
v = v * (1 + .26 * (noise(v + 3, .5) - .4))[:, None]
bits.append((v + CROWN + V3(0, 9.4, 0) * k, t_, 0, o))


def pom(a):
    g = noise(a['p'], 1.1)
    c = pick(g > .56, OAT * 1.1, pick(g < .40, BRICK, MUST))
    return c * photo('hair', a['p'][:, 0], a['p'][:, 1], 14) ** .7 * (.75 + .4 * step(-6, 5, a['q'][:, 1]))[:, None]


f.put(made(bits, 50, lambda X: f.weights(len(X), tip=1.), pom, crease=80))
bits = []
for s, y0, z0, ry, rx in ((1, 11.5, 3.5, 5.6, 4.8), (-1, 13., 4.5, 9.4, 2.6)):
    g = np.linspace(0, 2 * np.pi, 11)
    near_ = q.v[(np.abs(q.v[:, 1] - HEAD[1] - y0 * k) < 5) & (np.abs(q.v[:, 2] - HEAD[2] - z0 * k) < 5) & (q.v[:, 0] * s > 0)]
    X0 = np.abs(near_[:, 0]).max() + .3
    pts = np.stack([np.full(11, s * X0) - s * .035 * (rx * np.sin(g)) ** 2 - s * .02 * (ry * np.cos(g)) ** 2, HEAD[1] + (y0 + ry * np.cos(g)) * k, HEAD[2] + (z0 + rx * np.sin(g)) * k], 1)
    v, t_ = tube(pts, 1.5, 5, (1, 0, 0))
    bits.append((v, t_, 0, v))
    m = pts[:-1].mean(0) + V3(s * .1, 0, 0)
    dv = np.concatenate([pts[:-1], [m + V3(s * .5, 0, 0)], [m - V3(s * 2, 0, 0)]])
    T_ = [[i, (i + 1) % 10, 10] for i in range(10)] + [[(i + 1) % 10, i, 11] for i in range(10)]
    bits.append((dv, np.array(T_), 1, dv))
f.put(made(bits, 60, lambda X: f.weights(len(X), head=1.), lambda a: pick(a['id'] > .5, hexc('#120d0b'), OAT * photo('wool', a['p'][:, 1], a['p'][:, 2], 26) * np.where((np.arctan2(a['p'][:, 1] - a['p'][:, 1].mean(), a['p'][:, 2] - a['p'][:, 2].mean()) * 6 / np.pi * 2) % 1 < .4, .6, 1.)[:, None]), crease=60))
mitten(f, hexc('#7d6a58'), 'wool', size=.98)
f.save(OUT)
peek(OUT, 'knitter', '/tmp/s/knitter.png', high=98, zoom=1.)

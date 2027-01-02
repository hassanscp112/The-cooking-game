"""From the sand: long and thin, a coat as pale as the ground it walks on, and wound round its head and over its mouth a cloth of the deepest blue, whose end
hangs down to its knees. A rolled carpet on its back to sit on wherever it stops, and a skin full of water."""
from far import *

BLUE, SAND, CREAM, BOOT, GLOVE, SASH = hexc('#2b3f86'), hexc('#c9ab78'), hexc('#ddd2b6'), hexc('#8a5a34'), hexc('#9b6b3f'), hexc('#7d2f2a')
f = Folk('dune', leg=1.20, trunk=1.08, broad=.86, arm=1.12, foot=.88, fat=.76, skull=.80)
w, Y = f.where, f.Y


def blue(a, k=1.):
    c = woven(a['u'], a['v'], BLUE * k, 'linen', 36, .9, .07)
    return worn(c, a, light=.55)


trousers(f, lambda a: worn(woven(a['u'], a['v'], CREAM * .9, 'linen'), a, .3, 30), rad=(8.0, 7.8, 7.4, 6.8, 6.0, 4.6), low=30., slack=1.3)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], CREAM, 'linen', 40, .8), a), rad=(4.6, 5.0, 5.2), start=.20, to=.95, cols=8, rows=5)

# the long shirt, and over it the coat, open in front
P, Q = around([[Y(128), 7.5, 7, 7], [Y(122), 14.5, 8.5, 9.5], [Y(110), 15.5, 10.5, 10.5], [Y(97), 14.5, 10.5, 10.5], [Y(88), 14.5, 10.5, 11], [Y(78), 17, 13, 13.5], [66, 21, 16, 17], [40, 24, 18, 20]], 112, 68)
t = np.linspace(0, 1, 68)
yb = Y(91)
P = pleats(P, [(0, 0), (.45, 0), (.7, .9), (1, 1.9)], 9, 5.)
H = np.maximum(step(.05, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.5) ** 2) * .5)[:, None] * np.ones(112)
net = P = f.fall('shirt', P, True, hold=H, bend=.004, gap=1.1)
f.wear(P, True, 18, 11, lambda a: worn(woven(a['u'], a['v'], CREAM, 'linen', 40, .9), a, .5, 58, .36), lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)
P, Q = around([[Y(127), 9, 8, 8, 30], [Y(122), 17, 10, 11, 32], [Y(110), 18.5, 12.5, 12.5, 34], [Y(96), 18.5, 13, 13, 36], [Y(80), 21, 16, 16.5, 38], [60, 25.5, 19, 21, 40], [30, 29, 21, 25, 44]], 96, 64, closed=False)
P = pleats(P, [(0, 0), (.4, .5), (1, 2.)], 8, 2., False)
t = np.linspace(0, 1, 64)
P = f.fall('coat', P, False, hold=step(.06, 0, t)[:, None] * np.ones(96), bend=.005, gap=1.3, frames=240)


def coat(a):
    c = worn(woven(a['u'], a['v'], SAND, 'wool', 40, 1.), a, .45, 50, .36)
    s, d = np.minimum(a['s'], 95 - a['s']), 63 - a['t']
    c = pick((s < 4.2) & (s > 1.2), BLUE * .95 * (.9 + .25 * rand(np.floor(a['v'] / 1.3), 2.))[:, None], c)
    return pick((d < 4.0) & (d > 2.0), BLUE * .95 * np.ones_like(c), c)


f.wear(P, False, 18, 11, coat, lambda X: f.w_trunk(X, .2), hem='bottom sides', tight=.2)
sleeve(f, lambda a: pick((a['t'] > 36) & (a['t'] < 40), BLUE * np.ones_like(a['p']), worn(woven(a['u'], a['v'], SAND * .97, 'wool', 40, 1.), a, light=.36)), rad=(6.2, 7.0, 7.2, 7.6, 8.2, 9.0), to=.66, cols=10, rows=7, slack=1.1, cap=True)

# the cloth round its head: wound slanting round and round, low over the brow and high over the mouth
WOUND = np.array([[-5.0, -8.0, 3.0, 14, 25.5, 10.6, 2.3], [-12.0, -14.5, 2.5, 14, 26.5, 11.2, 2.3], [-15.5, -19.0, -1.5, 13.5, 30.0, 14.6, 2.1], [-12.0, -15.0, -6.5, 13, 36.0, 17.6, 2.], [-4.5, -5.5, -9.5, 13, 39.5, 19.4, 2.],
                  [4., 6., -9.5, 13, 39.5, 19.6, 2.], [11.5, 16.5, -7.5, 13, 36., 17.6, 2.], [17, 23.5, -4, 12, 29., 13.6, 1.9], [20., 25.5, 1, 11, 21., 8.6, 1.9], [22.0, 24.0, 5, 10.5, 15., 4.0, 1.9], [23.0, 23.1, 9.49, 9.5, 9.51, .02, 1.9]])


def turns(o):
    """where on a turn of the cloth a spot is: 0 its lower edge .. 1 its upper one"""
    return ((o[..., 1] + .34 * o[..., 0] * np.where(o[..., 2] < 4, 1., -.4) + .25 * o[..., 2]) / 7.2) % 1


def wind(P, r):
    o = (P - w['head']) / f.skull
    c = V3(0, 15, 2)
    d = o - c
    d = d / np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-6)
    x = turns(o)
    m = step(1.9, 3.2, r)[:, None] * step(10.4, 8.5, r)[:, None]
    return P + d * ((2.6 * np.sin(x * np.pi) ** .7 - .8) * m)[..., None] * f.skull


def cloth_(a):
    o = (a['p'] - w['head']) / f.skull
    x = turns(o)
    c = blue(a)
    return c * (.55 + .62 * step(0., .28, x) * (1 - .35 * step(.72, 1., x)))[:, None]


hood(f, cloth_, WOUND, cols=22, rows=16, drape=False, change=wind, crease=70.)
P, Q = around([[Y(134.5), 11, 11.5, 10], [Y(131), 13.5, 13, 12], [Y(126), 16.5, 14, 14], [Y(119), 19.5, 14.5, 15.5]], 88, 34)
P = f.fall('scarf', P, True, wide=1.03, long=1.45, bend=.0008, gap=1.2, own=2., frames=180, wind=70)
f.wear(P, True, 18, 8, blue, lambda X: f.w_cape(X, .3) * .7 + f.weights(len(X), neck=.3), hem='bottom', tight=.2)
# its long end, down the back on the left
P = np.stack([np.stack([np.linspace(-20, -4, 20), np.full(20, y), np.full(20, z)], 1) for y, z in zip(np.linspace(Y(127), 62, 44), np.interp(np.linspace(0, 1, 44), [0, .12, 1], [12, 17, 23]))])
P = pleats(P, [(0, .4), (1, 1.4)], 3, 1., False)
P = f.fall('end', P, False, hold=step(.08, 0, np.linspace(0, 1, 44))[:, None] * np.ones(20), bend=.004, gap=1.6, frames=180)
f.wear(P, False, 6, 9, lambda a: pick((43 - a['t'] < 3.4) & ((a['u'] / 1.3) % 1 < .4), CREAM * np.ones_like(a['p']), pick(np.abs(43 - a['t'] - 7) < .9, CREAM * .9 * np.ones_like(a['p']), blue(a))), lambda X: f.w_cloak(X, under=Y(106)), hem='bottom sides')

# a wide sash, tied at the side
q = band(f, yb, *[x + .6 for x in girth(net, yb)], 9., lambda a: worn(woven(a['u'], a['v'], SASH, 'wool', 30), dict(a, fold=np.sin(a['v'] * 2.1) * .7), light=.3), lambda X: f.weights(len(X), hips=.55, spine=.45), thick=1.2, cols=14)
f.put(q)
rx, rf, rb = girth(net, yb)
# the skin of water: a small goatskin, sewn up, its neck tied off
c0 = V3(-rx * .98, yb - 15, -rf * .55)
Rw = frame((-.75, 0, -1))
v, t_, o = spun([(.01, -13), (3.4, -12), (6.6, -8), (7.6, -2), (6.6, 4), (3.4, 8.5), (1.7, 10), (1.5, 12.5), (2.2, 14), (.01, 14.2)], 12)
o = o * (1.05, 1, .66)
bits = [(turned_to(o, Rw, c0), t_, 0, o)]
bits.append((*spun([(.01, 9.6), (2.5, 9.7), (2.5, 11.2), (.01, 11.3)], 8, c0)[:2], 1))


def skin(a):
    q = a['q']
    c = hexc('#6e4628') * photo('leather', q[:, 0] + q[:, 2], q[:, 1], 26) ** 1.1
    c = pick(stitches(q[:, 1], q[:, 0], 0, 2.2, .5) & (q[:, 2] > 0), hexc('#d8c39a') * np.ones_like(c), c)
    return pick(a['id'] > .5, SASH * np.ones_like(c), c)


f.put(made(bits, 80, lambda X: f.weights(len(X), hips=.72, thigh_L=.28), skin, crease=50))
strap(f, [(-rx * .98, yb - 2, -rf * .7), (-13, Y(108), -14), (-2, Y(119), -14), (10, Y(127), -6), (13, Y(126), 5), (6, Y(112), 16), (-8, Y(100), 17), (-rx * 1.1, yb - 2, 2)], 1.0, hexc('#7d5a38'), n=34)

# the carpet, rolled up
L, r = 37., 8.6
zb = 24.
Rc = frame((0, .0, 1), unit(V3(.62, 1, 0)))
c1 = V3(5, Y(108), zb)
a_ = np.arange(14) / 14 * 2 * np.pi
ring_ = lambda y, k=1.: np.stack([r * k * np.sin(a_), np.full(14, y), r * k * np.cos(a_)], 1)
o, t_ = rings(np.array([ring_(-L, .84), ring_(-L), ring_(-L * .34), ring_(L * .34), ring_(L), ring_(L, .84)]))
bits = [(turned_to(o, Rc, c1), t_, 0, o)]
for y in (-L * .52, L * .52):
    o, t_ = rings(np.array([np.stack([(r + d) * np.sin(a_), np.full(14, y + e), (r + d) * np.cos(a_)], 1) for e, d in ((-1.6, -.5), (-1.4, .8), (1.4, .8), (1.6, -.5))]))
    bits.append((turned_to(o, Rc, c1), t_, 1, o))


def carpet(a):
    q = a['q']
    u, y = np.arctan2(q[:, 0], q[:, 2]) / (2 * np.pi) * 54, q[:, 1]
    i, j = np.floor(u / 1.5), np.floor(y / 1.5)
    red, dark, gold, pale = hexc('#9c2f26'), hexc('#26305e'), hexc('#d09a3e'), hexc('#e0d0aa')
    c = red * np.ones_like(q)
    m = j % 12                                                            # rows of teeth and steps, one above the other
    k = np.abs(i % 8 - 3.5)
    c = pick((m < 4) & (k + m < 4), gold * np.ones_like(c), c)
    c = pick((m >= 5) & (m < 9) & (k > m - 5.5), dark * np.ones_like(c), c)
    c = pick((m == 10), pale * np.ones_like(c), c)
    c = c * (.82 + .36 * rand(i, j))[:, None] * photo('wool', u, y, 30) ** .8
    c = pick(np.abs(y) > L - 2.6, pale * (.7 + .5 * ((u / 1.1) % 1))[:, None], c)
    rad = np.hypot(q[:, 0], q[:, 2])
    th = np.arctan2(q[:, 0], q[:, 2]) / (2 * np.pi)
    end = np.abs(a['n'] @ Rc[:, 1]) > .8
    c = pick(end, pick(((rad / 2.3 + th) % 1) < .34, hexc('#3a1a16') * np.ones_like(c), red * .9 * np.ones_like(c)), c)
    return pick(a['id'] > .5, leather(a['p'], a['n'], hexc('#5d3d25')), c)


f.put(made(bits, 140, lambda X: f.weights(len(X), chest=.95, spine=.05), carpet, crease=42))
boot(f, BOOT, high=33, toe=1.12, round_=.9)
mitten(f, GLOVE, 'wool')
f.save(OUT)
peek(OUT, 'dune', '/tmp/s/dune.png', high=108)

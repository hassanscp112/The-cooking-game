"""The leaf raker: rakes the lane behind the grocery. Its hood is a heap of leaves with somebody in it, and it loses more than it rakes.
    python3 village/raker.py ../../game/assets/travelers/"""
from people import *

SMOCK, HOSE, WRAP, BOOT, GLOVE, SHIRT = hexc('#51606a'), hexc('#4d4031'), hexc('#8b7d60'), hexc('#4b3626'), hexc('#7a5a3c'), hexc('#9a8c6c')
LEAF = [hexc(c) for c in ('#a2521f', '#b5782a', '#7d3421', '#94682c', '#6e4a26', '#b0912f', '#8a3f1c')]
k = .80
UP = 1.14 * 80 + 48 * 1.02 + 8
f = Folk('raker', leg=1.14, trunk=1.02, broad=.90, arm=1.14, fat=.80, skull=k, foot=.96,
         extra=[('tip', 'head', (3, UP + 48 * k, 4)), ('hang_a', 'hips', (17, 104, 0))])
w, Y = f.where, f.Y
HEAD = w['head']
yb = Y(92)


def hose(a):
    c = worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .5, 40)
    y = a['p'][:, 1]
    s = (y + a['u'] * .22) / 4.6                                              # bandages round the shins
    e = WRAP * photo('linen', a['u'], a['v'], 30) * np.where(s % 1 < .18, .55, 1.)[:, None] * (.9 + .2 * rand(np.floor(s), 1.))[:, None]
    return pick(y < 40, over(e, hexc('#4a3a28'), step(26, 14, y) * .5), c)


trousers(f, hose, rad=(7.6, 7.4, 6.8, 5.6, 5.0, 4.8), low=13., slack=1.12, rows=8)
boot(f, BOOT, high=17, round_=1.05)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], SHIRT, 'linen', 40, .8), a), rad=(5.4, 5.3, 5.4), start=.02, to=.92, cols=8, rows=6, slack=1.15)


def blue(a, c=1.):
    e = worn(woven(a['u'], a['v'], SMOCK * c, 'linen', 36, 1.), a, .4, 60, .34)
    return over(e, hexc('#7f8a88'), step(.54, .78, noise.fbm(a['p'] + 11, .06, 3)) * .35)                # washed out


sleeve(f, blue, rad=(6.2, 7.6, 7.8, 7.4, 6.8, 7.2), to=.34, cols=9, rows=7, slack=1.24)


def smock(a):
    x, y, z = a['p'].T
    c = blue(a)
    c = pick(np.abs(63 - a['t'] - 2.6) < .45, c * .6, c)
    m = (np.abs(x + 8.5 + .12 * (y - 70)) < 5.6) & (np.abs(y - Y(72)) < 6.4) & (z < 0)                   # a patch of sacking, sewn on askew
    e = m & ((np.abs(x + 8.5 + .12 * (y - 70)) > 4.7) | (np.abs(y - Y(72)) > 5.5))
    c = pick(m, hexc('#7d6a48') * photo('burlap', x, y, 26), c)
    return pick(e & (((x + y) / 1.8) % 1 < .5), hexc('#b5a27a'), c)


net = body_cloth(f, 'smock', [[Y(129), 8, 7, 7], [Y(123), 16, 9, 10], [Y(112), 18, 11.5, 12], [Y(100), 17, 11.5, 12], [Y(92), 16, 11.5, 12], [Y(80), 19.5, 15, 15.5], [58, 24, 19, 20]],
                 smock, yb=yb, deep=2.2, n=10, seed=8., rows=10)
belt(f, net, yb, 4.2, hexc('#5a3b24'))
P, Q = around([[Y(133), 8.5, 8, 8], [Y(128), 14.5, 10.5, 11.5], [Y(122), 20.5, 13, 14.5], [Y(113), 25, 15.5, 17.5], [Y(106), 27, 16.8, 19.5]], 96, 40)
P = pleats(P, [(0, 0), (.4, .4), (1, 1.4)], 7, 3.)
t = np.linspace(0, 1, 40)
P = f.fall('mantle', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.005, gap=1.7)
MOSS = hexc('#5b5a35')
f.wear(P, True, 17, 6, lambda a: pick(np.abs(39 - a['t'] - 2.2) < .45, .6 * worn(woven(a['u'], a['v'], MOSS, 'wool', 40), a), worn(woven(a['u'], a['v'], MOSS, 'wool', 40), a)), f.w_cape, hem='bottom', tight=.7)
MANT = P
kerchief(f, lambda a: pick((a['u'] / 4.4) % 1 < .26, hexc('#5c2f22') * photo('wool', a['u'], a['v'], 34), worn(woven(a['u'], a['v'], hexc('#9a8454'), 'wool', 40), a, light=.42)),
         [[Y(135), 10.4, 9.4, 10], [Y(132.5), 13.4, 11.8, 12.2], [Y(129), 16.5, 13.6, 14.4], [Y(122.5), 19.5, 15, 16.4]], cols=16, rows=6, dip=6.)

# ------------------------------------------------------------ the heap
HEAP = np.array([[-6., -9., -4, 14.5, 31., 12.4, 1.9], [-14., -17., -6, 14.5, 33.0, 13.6, 1.95], [-15.6, -19.0, -8.0, 14.5, 36.0, 16.0, 1.9], [-11., -14.6, -11.4, 14, 42., 20.4, 1.85],
                 [-3., -5., -13.4, 13, 48., 24.0, 1.8], [5., 4., -13.8, 12, 51.5, 25.6, 1.75], [12.5, 11., -12., 11.5, 49.0, 24.0, 1.75], [18.6, 18., -8.4, 11, 41., 20.0, 1.8],
                 [23.6, 23.6, -3., 11, 30., 13.0, 1.9], [26.4, 26.6, 5., 11, 19.0, 5., 2.], [27.4, 27.5, 11.4, 11.5, 11.6, .02, 2.]])


def heap(P, r):
    o = P - P.mean(1, keepdims=True)
    o = o / np.maximum(np.linalg.norm(o, axis=-1, keepdims=True), 1e-6)
    m = step(2.6, 4.0, r)[:, None] * step(9.8, 8.6, r)[:, None]
    return P + o * ((noise(P + 9, .17) - .5) * 7. * m)[..., None]


def litter(a):
    """leaves lying on leaves, all colours"""
    u, v, p = a['u'], a['v'], a['p']
    c = hexc('#5e3c20') * photo('autumn', u, v, 22) ** 1.5 * 1.1
    i, j = np.floor(u / 5.2 + .4 * np.sin(v * .4)), np.floor(v / 4.6 + .4 * np.sin(u * .5))
    c = lerp(c, np.array(LEAF)[(rand(i, j) * 7).astype(int).clip(0, 6)] * photo('autumn', u + 7, v, 22), .55)
    return worn(over(c, hexc('#2c1d13'), step(.45, .25, noise(p, .5)) * .6), a, light=.3)


q = hood(f, litter, HEAP, cols=15, rows=10, change=heap, drape=False)
rim = q.rim
q.paint = lambda a: pick(a['v'] < rim - .6, SMOCK * .8 * photo('linen', a['u'], a['v'], 30), litter(a))
P, r = hood_net(f, HEAP)
P = heap(P, r)
N = np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0))
N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-6)
C = HEAD + V3(0, 16, 4) * k
N = N * np.sign((N * (P - C)).sum(-1, keepdims=True))
rng = np.random.default_rng(5)
ok = (r[:, None] > 2.5) & (r[:, None] < 9.6) & (P[..., 1] > HEAD[1] - 5)
cand = np.argwhere(ok)
at_ = P[ok]
near = np.full(len(at_), 1e9)
take = [int(np.argmax(at_[:, 1]))]
for _ in range(43):                                                                          # evenly, never two in the same place
    near = np.minimum(near, np.linalg.norm(at_ - at_[take[-1]], axis=1) * (1 + .5 * rng.random()))
    take.append(int(np.argmax(near)))
bits = []
for i, j in enumerate(take):
    p, n = at_[j], N[tuple(cand[j])]
    down = unit(V3(0, -1, 0) + n * .15 + rng.normal(0, .55, 3))
    down = unit(down - n * (down @ n))
    if p[2] < HEAD[2] - 9 and np.hypot(p[0], (p[1] - HEAD[1] - 14.5 * k) * .8) < 22:           # round the face they point away from it
        down = unit(V3(p[0], p[1] - HEAD[1] - 14.5 * k, 0) + rng.normal(0, 2., 3))
        down = unit(down - n * (down @ n))
    lift = .22 + .5 * rng.random() ** 2
    size = rng.uniform(5.2, 8.2)
    v, t_, o = maple(p + n * (.7 + 1.1 * rng.random()) - down * size * .3, down + n * lift, n - down * lift, size, cup=rng.uniform(-.1, .32), plain=rng.random() < .28)
    bits.append((v, t_, i, o))
top = HEAD + V3(3, 50, 3) * k                                                               # a twig stands up in the middle
for i, (p, d, s) in enumerate(((top + (4.6, 13.0, 0), V3(.75, .55, -.2), 7.4), (top + (-2.2, 16.2, 1.), V3(-.7, .7, -.1), 8.2))):
    v, t_, o = maple(p, d, V3(-.1, .35, -1), s, cup=.2)
    bits.append((v, t_, 60 + i, o))
twig = [(*tube([top - (0, 5, 0), top + (.4, 5, 0), top + (.2, 11, .6), top + (-2.4, 17.0, 1.)], [1.0, .8, .7, .5], 5)[:2], 90), (*tube([top + (.7, 8, .3), top + (4.8, 13.6, 0)], [.6, .4], 4)[:2], 90)]
for v, t_, i in twig:
    bits.append((v, t_, i, v))
COL = np.array(LEAF)


def leaves(a):
    i = a['id'].round().astype(int)
    c = leaf_paint(a['q'], COL[(rand(i, 3.) * 7).astype(int).clip(0, 6)] * (.86 + .3 * rand(i, 7.))[:, None]) * photo('autumn', a['q'][:, 0] * 7 + i * 3, a['q'][:, 1] * 7, 26) ** .5
    c = over(c, hexc('#4a2c18'), step(.58, .75, noise(a['p'], .8)) * .5)
    return pick(i >= 90, wood(a['p'], hexc('#5a4330')), c)


f.put(made(bits, 150, lambda X: (lambda t_: f.weights(len(X), head=1 - t_, tip=t_))(step(top[1] - 1, top[1] + 4, X[:, 1]) * step(9, 4, np.hypot(X[:, 0] - top[0], X[:, 2] - top[2]) - 3)), leaves, crease=70))

# some have already come off and lie on its shoulders
bits = []
for i, (s, t0, sz) in enumerate(((20, 26, 6.4), (37, 30, 7.2), (61, 24, 5.8), (76, 31, 7.0), (52, 34, 6.2), (6, 33, 5.6), (88, 20, 5.8))):
    p, e = MANT[t0, s], MANT[t0 + 4, s] - MANT[t0 - 4, s]
    n = unit(np.cross(MANT[t0, (s + 2) % 96] - MANT[t0, s - 2], e))
    n = n * np.sign(n @ V3(p[0], 8, p[2]))
    v, t_, o = maple(p + n * 2.0, unit(e) + V3(.6 * np.sin(i * 2.), 0, .5 * np.cos(i)), n, sz, cup=.1, plain=i % 3 == 2)
    bits.append((v, t_, 100 + i, o))
f.put(made(bits, 56, f.w_cape, lambda a: leaf_paint(a['q'], COL[(rand(a['id'].round(), 5.) * 7).astype(int).clip(0, 6)]), crease=70))

# a small sickle-less belt: a ball of string
h = hold_point(f, yb, 16.5, -2)
w['hang_a'] = h
out = unit(V3(h[0], 0, h[2]))
c = h + V3(0, -7.4, 0) + out * 3.2
v, t_, o = spun([(.05, -4.4), (3.0, -3.4), (4.6, 0), (3.0, 3.4), (.05, 4.4)], 8)
bits = [(v + c, t_, 1, o), (*tube([h + (0, 1, 0), h + (0, -3, 0) + out * 1.6, c + (0, 3.8, 0)], .55, 4)[:2], 0, np.zeros((10 if False else len(tube([h + (0, 1, 0), h + (0, -3, 0) + out * 1.6, c + (0, 3.8, 0)], .55, 4)[0]), 3)))]
f.put(made(bits, 40, lambda X: f.weights(len(X), hang_a=1.), lambda a: STRING * np.where(((a['q'][:, 1] * .8 + a['q'][:, 0] * .5) / 1.1) % 1 < .3, .55, 1.)[:, None], crease=60))
mitten(f, GLOVE)
f.save(OUT)
peek(OUT, 'raker', '/tmp/s/raker.png', high=110, zoom=.92)

"""The straw one: slept in a field once and something moved in on its hood. It walks slowly since then, so that nothing falls out."""
from common import *

TUNIC, SLEEVE, WRAP, BOOT, GLOVE = hexc('#5b4a37'), hexc('#6d644c'), hexc('#8d8266'), hexc('#4b3829'), hexc('#6b5a41')
HAY = hexc('#a08a52')
f = Folk('nest', leg=1.20, trunk=1.06, broad=.96, arm=1.14, fat=.84, skull=.82)
w, Y = f.where, f.Y


def legs(a):
    c = worn(woven(a['u'], a['v'], WRAP, 'linen', 40, .9), a, .5, 44)
    k = ((a['v'] + a['u'] * .42) / 6.4) % 1                                        # cloth wound round and round
    return pick(k < .10, c * .45, c * (.80 + .28 * k)[:, None])


trousers(f, legs, rad=(7.4, 6.8, 6.0, 5.4, 5.0, 4.8), low=14., slack=1.08, rows=8)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], SLEEVE, 'burlap', 40), a), rad=(5.4, 6.0, 5.6, 5.4, 5.2, 5.4), to=.90)
P, Q = around([[Y(129), 8, 7, 7], [Y(123), 17, 9, 10], [Y(112), 18.5, 11.5, 12], [Y(98), 17, 12, 12.5], [Y(91), 16, 11.5, 12], [Y(78), 19, 15, 15.5], [58, 23, 19, 19]], 112, 64)
P = pleats(P, [(0, 0), (.5, .2), (1, 2.)], 9, 3.)
t = np.linspace(0, 1, 64)
yb = Y(92)
H = np.maximum(step(.06, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5)[:, None] * np.ones(112)
net = P = f.fall('tunic', P, True, hold=H, bend=.004, gap=1.1)


def tunic(a):
    c = worn(woven(a['u'], a['v'], TUNIC, 'burlap', 44), a, .5, 60)
    d = 63 - a['t']
    return pick(np.abs(d - 2.4) < .4, c * .6, c)


f.wear(P, True, 18, 10, tunic, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)
rx, rf, rb = girth(net, yb, 2)
g = np.linspace(0, 2 * np.pi, 21)
bits = []
for dy in (0, 2.2, 4.3):
    e = f.on(np.stack([(rx + 1) * np.sin(g), yb + dy - .8 * np.cos(g + dy), -np.cos(g) * np.where(np.cos(g) > 0, rf + 1, rb + 1)], 1), .7)
    v, t_, o = rope(e, 1.15, 4)
    bits.append((v, t_, 0, o))
kz = -rf - 1.4
for a, b in ((V3(-4, yb + 1, kz), V3(-6.5, yb - 14, kz - 1.8)), (V3(-4, yb + 1, kz), V3(-2.4, yb - 18, kz - 1.8))):
    v, t_, o = rope([a, lerp(a, b, .4) + (0, 0, -1), b], 1.1, 4)
    bits.append((v, t_, 0, o))
f.put(made(bits, 84, lambda X: f.weights(len(X), hips=.6, spine=.4), lambda a: twisted(a['q'], STRAW * .85), crease=60))


def straw(a, ends=1e9, k=1., tie=(), seed=0., mossy=.0):
    """bundles laid side by side: light on top, dark between them, the ends frayed and grey"""
    u, v = a['u'] + 1.1 * np.sin(a['v'] * .16 + seed), a['v']
    c = HAY * k * photo('thatch', u, v + 40 * rand(np.floor(u / 3.4), seed), 30) ** 1.25
    b = (u / 3.4) % 1
    c = c * (.60 + .55 * np.sin(np.pi * b) ** .7)[:, None] * (1 + .26 * (rand(np.floor(u / 3.4), 2. + seed) - .5))[:, None]
    c = over(c, c * [.74, .68, .60], step(ends - 13, ends, v))
    for y in tie:
        c = pick(np.abs(v - y - .5 * np.sin(u * .7)) < .75, twisted(np.stack([u, v * .3, v], 1), ROPE * .8), c)
        c = pick(np.abs(v - y - 1.3 - .5 * np.sin(u * .7)) < .5, c * .55, c)
    if mossy:
        m = step(.55, .66, noise.fbm(a['p'], .075, 4) + mossy * a['n'][:, 1] * .22)
        c = over(c, hexc('#59612f') * photo('moss', u, v, 24), m * .9)
    return worn(c, a, light=.22)


# straw in three rows, as roofs are made: the lowest first
def tier(key, table, op, cols, rows, deep, wf, tie, k, seed, rag, moss, nu=84, nv=44, closed=False):
    rows_ = [r + [o] for r, o in zip(table, op)] if not closed else table
    P, Q = around(rows_, nu, nv, closed=closed)
    P = pleats(P, [(0, 0), (.3, deep * .3), (1, deep)], 11, seed, closed)
    t = np.linspace(0, 1, nv)
    P = f.fall(key, P, closed, hold=np.maximum(step(.08, 0, t), .22)[:, None] * np.ones(nu), bend=.02, gap=1.4, frames=160)
    ln = np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1).sum()
    q = f.wear(P, closed, cols, rows, lambda a: straw(a, ln, k, tie, seed, moss), wf, thick=1.2, rag=rag, tight=.4)
    return q


tier('low', [[Y(96), 19, 12, 14], [Y(80), 24, 12, 20], [58, 28, 12, 25], [34, 32, 12, 30]], (94, 94, 93, 92), 15, 5, 1.6, f.w_cloak, (6,), .80, 1., 5.5, 0.)
tier('mid', [[Y(118), 17, 10, 11, ], [Y(108), 21, 12, 15], [Y(95), 26, 12, 21], [Y(76), 32, 12, 28]], (94, 92, 90, 88), 15, 5, 1.6, lambda X: f.w_cloak(X, under=Y(102)), (22,), .92, 2., 5.0, .35)
tier('top', [[Y(134), 9, 8, 8], [Y(129), 14, 10, 11], [Y(122), 22, 14, 15], [Y(112), 28.5, 18, 20], [Y(101), 33, 21.5, 24]], None, 23, 6, 1.3, f.w_cape, (20,), 1.0, 3., 4.6, .6, nu=112, closed=True)

# the hood: the same straw, combed back and sewn in rows
HUT = np.array([[-5.0, -11.0, -3, 14, 31.0, 12.0, 1.6], [-12.0, -19.0, -4, 14, 32.8, 12.6, 1.55], [-14.5, -24.0, -7, 14, 38.0, 16.4, 1.6], [-11.0, -18.5, -10.5, 14, 42.5, 19.4, 1.65],
                [-3.5, -6.0, -12, 14, 45.6, 21.0, 1.7], [4.0, 6.0, -12, 13, 46.0, 21.4, 1.7], [10.5, 17.5, -10, 12, 41.5, 20.0, 1.7], [16.0, 26.0, -7, 11, 33.0, 16.4, 1.7],
                [19.5, 29.5, -2, 10, 24.0, 11.0, 1.7], [22.0, 28.5, 4, 10, 16.0, 5.6, 1.8], [25.0, 25.1, 9.49, 9.5, 9.51, .02, 1.8]])
q = hood(f, straw, HUT, cols=16, rows=12, hold=.45, slack=1.0)
rim = q.rim


def hut(a):
    c = straw(a, k=1.04, tie=(rim, rim + 9.5, rim + 19), seed=5., mossy=.5)
    b = pick((a['u'] / 2.2) % 1 < .3, HAY * .62, HAY * 1.05) * photo('thatch', a['v'] * 2, a['u'], 24)       # bound off at the edge
    return pick(a['v'] < rim - .9, b, c)


q.paint = hut
P, Q = around([[Y(141), 11, 11, 10], [Y(136), 14.5, 13, 12.5], [Y(129), 19, 15, 16]], 96, 24)
P = f.fall('collar', P, True, long=1.25, bend=.002, gap=1.2, own=1.8, frames=170, wind=60)
f.wear(P, True, 16, 6, lambda a: worn(woven(a['u'], a['v'], hexc('#5e5138'), 'wool'), a, light=.4), lambda X: f.w_cape(X, .3), hem='bottom', tight=.2)

# the nest, three eggs in it, and the ends of straw that stand out over its forehead
k = f.skull
c0 = w['head'] + V3(1.5, 45.4, 1.5) * k
bits = []
prof = [(.02, -.5), (6.5, -1.5), (11.0, .6), (13.4, 4.4), (12.8, 7.2), (10.2, 7.4), (8.2, 4.6), (.02, 3.2)]
v, t_, o = spun(prof, 11)
n_ = np.arange(len(v))
v = v * (1 + .07 * (rand(n_, 1.) - .5))[:, None] * [1.05, 1, .95]
Rn = frame((.05, .06, -1), (.10, 1, .04))
bits.append((v @ Rn.T + c0, t_, 0, v))
for i in range(15):
    a = i / 15 * 2 * np.pi + .4 * rand(i, 4.)
    d = V3(np.sin(a), 0, np.cos(a))
    s_ = V3(np.cos(a), 0, -np.sin(a)) * (1 if i % 2 else -1)
    p0 = d * 11.0 + V3(0, 3.0 + 3.6 * rand(i, 2.), 0) - s_ * 4
    p1 = d * (14.0 + 3.6 * rand(i, 3.)) + V3(0, 5.2 + 4.6 * rand(i, 5.), 0) + s_ * 5.5
    v, t_ = tube([p0, p1], [.62, .30], 3)
    bits.append((v @ Rn.T + c0, t_, 1, v))
for i, (x, z, r) in enumerate(((-3.4, -1.6, 14), (3.2, -2.4, -20), (.3, 3.4, 5))):
    e = np.array([(0.01, -3.4), (2.2, -2.4), (2.9, -.4), (2.4, 2.0), (1.2, 3.6), (.01, 4.1)])
    v, t_, o = spun(e, 7)
    a = np.radians(r)
    v = v @ np.array([[np.cos(a), np.sin(a), 0], [-np.sin(a), np.cos(a), 0], [0, 0, 1]]).T
    bits.append(((v + V3(x, 7.0, z)) @ Rn.T + c0, t_, 2 + i, v))
for i in range(11):
    a = np.radians(-62 + 124 * i / 10 + 5 * (rand(i, 8.) - .5))
    p0 = w['head'] + V3(np.sin(a) * 15.2, 14 + np.cos(a) * 24.0, -21.5 + 5.5 * (1 - np.cos(a))) * k
    p1 = p0 + V3(np.sin(a) * 2.6, 1.4 - 2.4 * rand(i, 9.), -5.5 - 4.0 * rand(i, 6.)) * k
    v, t_ = tube([p0 + V3(0, 0, 3), p1], [1.15, .35], 3)
    bits.append((v, t_, 5, v))


def nest(a):
    i, p = a['id'], a['q']
    an = np.arctan2(p[:, 0], p[:, 2]) * 12
    c = hexc('#6e5836') * photo('thatch', p[:, 1] * 1.4 + 2.2 * np.sin(an * .5), an, 22) ** 1.6
    c = pick(((an * .35 + p[:, 1] * .9) % 1 < .25), c * .5, c)
    c = pick((np.hypot(p[:, 0], p[:, 2]) < 9) & (i < .5), c * .55, c)
    c = pick(np.abs(i - 1) < .3, hexc('#5d4a33') * photo('bark', p[:, 0], p[:, 1], 20), c)
    egg = np.array([hexc('#8fa39a'), hexc('#a59a7c'), hexc('#8c9ea6')])[np.clip(i - 2, 0, 2).astype(int)]
    egg = pick(noise(p + i[:, None] * 9, 1.1) > .72, egg * .55, egg)
    c = pick((i > 1.5) & (i < 4.5), egg, c)
    return pick(i > 4.5, HAY * 1.05 * photo('thatch', p[:, 0], p[:, 2], 20), c)


f.put(made(bits, 118, lambda X: f.weights(len(X), head=1.), nest, crease=50))
boot(f, BOOT, high=13, lip=False, top=1., round_=1.1)
mitten(f, GLOVE, 'wool')
f.save(OUT)
peek(OUT, 'nest', '/tmp/s/nest.png', high=108, zoom=.95)

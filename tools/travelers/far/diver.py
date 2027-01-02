"""From under the sea: a round copper helmet, made like a kettle, with one round window; a suit of waxed canvas, stones on the belt so that it sinks,
iron under the boots, and two glass floats in their nets that bring it up again."""
from far import *

SEA, CUFF, BOOT, GLOVE, BELT, GLASS = hexc('#33686a'), hexc('#8a4a2c'), hexc('#5a3d2b'), hexc('#8a4a2c'), hexc('#4a2d1c'), hexc('#7fb59a')
f = Folk('diver', leg=.98, trunk=.95, broad=.98, arm=1.02, foot=1.02, fat=1.0, skull=.90)
w, Y = f.where, f.Y


def canvas(a, k=1., mud=.25):
    c = woven(a['u'], a['v'], SEA * k, 'linen', 40, .9)
    c = over(c, hexc('#c9c3a4'), step(.58, .8, noise.fbm(a['p'], .11, 3)) * .35)      # salt that has dried on it
    return worn(c, a, mud, 30, .36)


trousers(f, canvas, rad=(10.2, 9.6, 8.8, 8.2, 7.6, 6.4), low=22., slack=1.3, start=.12)
sleeve(f, lambda a: pick(a['t'] > 37, leather(a['p'], a['n'], CUFF), canvas(a)), rad=(5.6, 7.4, 7.4, 7.2, 6.8, 5.6), to=.96, slack=1.25)

P, Q = around([[Y(128), 9, 8, 8], [Y(122), 17, 10, 11], [Y(110), 19.5, 13, 13.5], [Y(98), 18.5, 13.5, 13.5], [Y(89), 18, 13, 13], [Y(80), 21, 16, 16], [58, 24, 18.5, 19]], 112, 56)
P = pleats(P, [(0, 0), (.5, .3), (1, 1.3)], 8, 3.)
t = np.linspace(0, 1, 56)
yb = Y(91)
H = np.maximum(step(.06, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5)[:, None] * np.ones(112)
net = P = f.fall('suit', P, True, hold=H, bend=.006, gap=1.2)


def suit(a):
    c = canvas(a)
    x = a['p'][:, 0]
    c = pick(stitches(a['v'], x, 0., 2.6, .5) & (a['p'][:, 2] < 0), hexc('#d8c9a0') * np.ones_like(c), c)
    return pick(55 - a['t'] < 3.0, leather(a['p'], a['n'], CUFF), c)


f.wear(P, True, 20, 10, suit, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)

# the collar plate: copper, bolted down all round
P, Q = around([[Y(135), 13.5, 13, 13], [Y(132.5), 14.8, 14.2, 14.2], [Y(131), 15.5, 14.8, 14.8], [Y(127), 21.5, 15.8, 16], [Y(119), 25.5, 17.2, 17.5], [Y(111), 26.5, 17.8, 17.8]], 96, 30)


def copper(a, green=.52):
    c = COPPER * photo('leather_old', *flat(a['p'], a['n']), 30) ** .7
    c = over(c, VERDIGRIS, step(green, green + .2, noise.fbm(a['p'], .13, 4) + .16 * (1 - a['ao'])) * .75)
    return over(c, COPPER * 1.7, step(.60, .74, noise2.fbm(a['p'], .09, 3)) * .45)


def plate(a):
    c = copper(a)
    d = 29 - a['t']
    c = pick(np.abs(d - 4.4) < .35, c * .55, c)
    bolt = ((a['u'] / 9.) % 1 < .24) & (np.abs(d - 2.2) < 1.05)
    return pick(bolt, hexc('#e0b070') * np.ones_like(c), c)


f.wear(P, True, 20, 7, plate, lambda X: f.w_cape(X, .30) * .8 + f.weights(len(X), chest=.2), hem='bottom', tight=.2)

# the helmet
r_, yc, zc = 18.6, 13.0, 1.
at_ = lambda r, z: [z, z, yc - r, yc, yc + r, r, 2.]
far_ = lambda r, s: zc + s * np.sqrt(max(r_ ** 2 - r ** 2, 0))
HELM = np.array([at_(9.6, -7.5), at_(9.8, -15.2), at_(10.4, -19.2), at_(12.6, -19.0), at_(13.2, -15.0), at_(13.6, far_(13.6, -1)), at_(16.6, far_(16.6, -1)), at_(18.6, zc), at_(16.6, far_(16.6, 1)),
                 at_(12., far_(12., 1)), at_(6., far_(6., 1)), at_(.02, far_(0, 1))])


def helm(a):
    c = copper(a, .56)
    o = (a['p'] - w['head']) / f.skull - (0, yc, 0)
    rad = np.hypot(o[:, 0], o[:, 1])
    ang = np.arctan2(o[:, 0], o[:, 1])
    rim = (rad < 13.5) & (o[:, 2] < 0)
    c = pick(rim, BRASS * 1.25 * photo('leather_old', *flat(a['p'], a['n']), 24) ** .6, c)
    k = (ang / (2 * np.pi) * 11 + .5) % 1
    c = pick(rim & (np.abs(rad - 11.6) < .75) & (np.abs(k - .5) < .10), hexc('#5a3c1e') * np.ones_like(c), c)
    c = pick((np.abs(rad - 14.1) < .35) & (o[:, 2] < 0), c * .5, c)
    c = pick(np.abs(o[:, 2] - 6.) < .4, c * .58, c)                                     # where its two halves are soldered
    return pick((rad < 9.9) & (o[:, 2] < 0), c * .35, c)


hood(f, helm, HELM, cols=18, rows=12, drape=False, crease=50.)
e = w['head'] + V3(0, yc, 0) * f.skull
k = f.skull
bits = []
for s in (-1, 1):                                                                       # a small dark pane on either side
    R = frame((s, .12, -.25))
    v, t_, o = spun([(.01, -1.), (6.4, -1.), (6.4, 1.6), (5.2, 2.2), (4.9, 1.2), (.01, 1.2)], 12)
    v = v[:, [0, 2, 1]]
    bits.append((turned_to(v * k, R, e + V3(s * 17.6, 2, -3) * k), t_[:, ::-1], 1, v))
g = np.linspace(-1, 1, 7)
bits.append((*tube([e + V3(5.2 * np.sin(x * 1.45), 17.6 + 5.0 * np.cos(x * 1.45), 1.5) * k for x in g], 1.0, 6, (0, 0, 1))[:2], 0))


def trim(a):
    c = copper(a)
    r = np.hypot(a['q'][:, 0], a['q'][:, 1])
    return pick((a['id'] > .5) & (r < 5.0), hexc('#1c2a2a') * (1 + .8 * step(-2, 4, a['q'][:, 1]))[:, None], pick(a['id'] > .5, c * [1.15, 1.15, .9], c))


f.put(made(bits, 88, lambda X: f.weights(len(X), head=1.), trim, crease=40))

# a belt with stones on it
E_ = belt(f, net, yb, 5.6, BELT * 1.15)
rx, rf, rb = girth(net, yb)
bits = []
for i, x in enumerate((-132, -98, -62, -24, 24, 62, 98, 132)):
    x = np.radians(x)
    c = V3((rx + 3.4) * np.sin(x), yb - 1.2 - (i % 3) * .5, -(rf + 3.4) * np.cos(x) if np.cos(x) > 0 else -(rb + 3.4) * np.cos(x))
    rng = np.random.default_rng(i)
    q = rng.normal(size=(18, 3))
    q = q / np.linalg.norm(q, axis=1, keepdims=True) * (3.5, 4.4, 2.5) * (.9 + .25 * rng.random((18, 1)))
    bits.append((*lump(q, frame((np.sin(x), 0, -np.cos(x))), c)[:2], 0))
stone = lambda a: hexc('#8b8a84') * photo('leather_old', *flat(a['p'], a['n']), 18) ** 1.2 * (1 + .2 * (noise(a['p'], .5) - .5))[:, None]
f.put(made(bits, 84, lambda X: f.weights(len(X), hips=.6, spine=.2, thigh_R=.1 * (X[:, 0] > 0), thigh_L=.1 * (X[:, 0] < 0)), stone, crease=30))

# two glass floats on its back, each in a net of arcs
bits = []
for i, (c, r) in enumerate(((V3(-12, Y(112), 30), 13.5), (V3(13, Y(97), 29), 11.5))):
    v, t_, o = spun([(r * np.sin(x), -r * np.cos(x)) for x in np.linspace(.02, np.pi - .02, 11)], 14, c)
    bits.append((v, t_, i, o))
    bits.append((*spun([(.01, r - .8), (2.2, r - .6), (1.5, r + 2.6), (2.4, r + 4.2), (.01, r + 4.4)], 7, c)[:2], 5))


def float_(a):
    q = a['q']
    r = np.where(a['id'] < .5, 13.5, 11.5)
    n = q / np.maximum(np.linalg.norm(q, axis=1, keepdims=True), 1e-6)
    c = GLASS * (.55 + .5 * (1 - np.abs(a['n'][:, 2])) + .35 * step(.2, .9, n[:, 1]))[:, None]
    c = pick((n @ unit((-.5, .6, .62))) > .955, hexc('#e6f2e4') * np.ones_like(c), c)
    u, v = np.arctan2(n[:, 0], n[:, 2]) / (2 * np.pi) * 10, np.arcsin(np.clip(n[:, 1], -1, 1)) / np.pi * 7 + 9
    i = np.floor(v)
    x = (u + .5 * (i % 2)) % 1 - .5
    c = pick(np.abs((v - i) - 3.2 * x * x - .08) < .085, ROPE * .9 * np.ones_like(c), c)       # arcs side by side, like scales
    return pick(a['id'] > 4, ROPE * photo('hair', a['p'][:, 0] * 3, a['p'][:, 1], 14), c)


f.put(made(bits, 150, lambda X: f.weights(len(X), chest=.75, spine=.25), float_, crease=60))
for s in (-1, 1):
    strap(f, [(s * 13, Y(120), 17), (s * 15, Y(127), 4), (s * 15.5, Y(121), -14), (s * 16.5, Y(108), -17.5), (s * 19, Y(97), -6), (s * 15, Y(95), 14)], 1.25, n=20)

boot(f, BOOT, high=27, wide=1.16, top=1.12, sole='#5d6064', toe=1.06)
mitten(f, GLOVE, cuff=CUFF * .8, size=1.04)
f.save(OUT)
peek(OUT, 'diver', '/tmp/s/diver.png')

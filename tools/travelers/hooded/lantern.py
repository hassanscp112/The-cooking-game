"""The lamp-carrier: has walked at night for so long that the lantern hangs from its own hood, where it needs no hand. Very tall, very thin,
a knee-long coat, a leather belt with the oil can and a bag on it. (Not a robe with a rope round it: that is a monk.)"""
from common import *

SOOT, ROBE, INNER, BOOT, GLOVE, LEGS = hexc('#40544e'), hexc('#5f4a38'), hexc('#7a6d56'), hexc('#3d3029'), hexc('#7d6a52'), hexc('#3f3a35')
WARM = np.array([1.5, .74, .22])
k = .76
UP = 1.24 * 80 + 48 * 1.18 + 8                                       # the head's joint
SIDE = np.radians(70)                                                 # the tip hangs beside the face: in front of it, it hid the face from the cook
TIP = V3(-43 * np.sin(SIDE) * k, UP + 67.5 * k, (4 - 43 * np.cos(SIDE)) * k)
f = Folk('lantern', leg=1.24, trunk=1.18, broad=.84, arm=1.2, foot=.9, fat=.74, skull=k,
         extra=[('tip', 'head', (0, UP + 52 * k, 4)), ('lantern', 'tip', TIP)])
w, Y = f.where, f.Y
LAMP = TIP + V3(0, -10.4, 0)


def lit(c, a, far=52., much=1.):
    """the light of its own lantern on its clothes"""
    d = LAMP - a['p']
    r = np.linalg.norm(d, axis=1)
    face = np.clip((d / r[:, None] * a['n']).sum(1) * .7 + .3, 0, 1)
    return c * (1 + much * (step(far, 6, r) ** 1.6 * face)[:, None] * WARM * 1.5)


sleeve(f, lambda a: worn(woven(a['u'], a['v'], INNER, 'linen', 40, .8), a), rad=(4.2, 4.2, 4.2), start=.30, to=.94, cols=8, rows=5)

trousers(f, lambda a: worn(woven(a['u'], a['v'], LEGS, 'burlap'), a, .4, 40), rad=(7.2, 6.6, 6.2, 5.6, 4.9, 4.5), low=38.)

# the coat
P, Q = around([[Y(129), 7, 6.5, 6.5], [Y(123), 14.5, 8, 9], [Y(112), 16, 10, 10.5], [Y(100), 14.5, 10, 10.5], [Y(90), 14, 10, 10.5], [Y(78), 17.5, 13, 13.5], [76, 21, 16, 16.5], [57, 24, 18.5, 19.5]], 112, 64)
t = np.linspace(0, 1, 64)
yb = Y(92)
P = pleats(P, [(0, 0), (.5, 0), (.75, .9), (1, 1.9)], 8, .7)
H = np.maximum(step(.05, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5)[:, None] * np.ones(112)
net = P = f.fall('coat', P, True, hold=H, bend=.004, gap=1.1)


def coat(a):
    c = worn(woven(a['u'], a['v'], ROBE, 'herringbone', 34, .9), a, .5, 62, .36)
    d = 63 - a['t']
    c = pick(np.abs(d - 3.2) < .4, c * .6, c)
    return lit(c, a, 60)


f.wear(P, True, 20, 11, coat, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)

# the coat's sleeves, turned up
sleeve(f, lambda a: lit(worn(woven(a['u'], a['v'], ROBE * .94, 'herringbone', 34, .9), a, light=.36), a, 60), rad=(5.8, 6.2, 5.9, 5.7, 5.6, 5.9), to=.60, cols=9, rows=7, slack=1.1, cap=True)

# the hood runs out into a long tip that nods over to its left
T = [[15, -6, 12, 17, 16, 11.4, 1.4], [15, -13.5, 12, 18, 18, 11.9, 1.3], [15, -17.5, 13, 20.5, 21, 13.8, 1.3], [15, -14, 14, 22.5, 24, 15.6, 1.4], [15, -5, 20, 25, 28, 17.2, 1.5],
     [18, 2, 36, 25, 27, 17.6, 1.6], [30, 4, 58, 20, 18.5, 15.6, 1.8], [42, 4, 80, 14, 13, 11.6, 1.9], [54, 2, 100, 9, 8.4, 7.8, 2], [64, -5, 128, 6, 5.6, 5.2, 2],
     [70, -17, 158, 4, 4, 3.6, 2], [71.5, -28, 184, 2.8, 2.8, 2.6, 2], [69, -36.5, 208, 2., 2., 1.8, 2], [67, -39.5, 222, .1, .1, .1, 2]]


def aside(P, r):
    """drawn nodding forward, then turned to the side round the place where the tip begins"""
    t = SIDE * np.interp(r, [5, 6, 7, 8], [0, .12, .6, 1])[:, None]
    z = P[..., 2] - 4 * k
    return np.stack([P[..., 0] * np.cos(t) + z * np.sin(t), P[..., 1], 4 * k + z * np.cos(t) - P[..., 0] * np.sin(t)], -1)


def cloth_(a):
    c = worn(woven(a['u'], a['v'], SOOT * 1.05, 'wool'), a, light=.36)
    return lit(c, a)


q = hood(f, cloth_, T, cols=14, rows=16, horn=True, change=aside, hold=lambda r: np.interp(r, [3, 5, 7, 13], [.2, .3, .75, .96]), slack=lambda r: np.interp(r, [3, 6, 8, 13], [1.05, 1.06, 1.16, 1.1]),
         tip=lambda X: step(46 * k, 60 * k, X[:, 1] - UP) * step(8, -14, 4 + X[:, 0] * np.sin(SIDE) + (X[:, 2] - 4) * np.cos(SIDE)))
rim = q.rim
q.paint = lambda a: pick(np.abs(a['v'] - rim) < .5, cloth_(a) * .6, pick(stitches(a['u'], a['v'], rim - 1.4), cloth_(a) * 1.35, cloth_(a)))

# the hood's collar, tucked and wound round the neck
P, Q = around([[Y(139), 9.4, 9.8, 9], [Y(133.5), 11.6, 11.3, 10.6], [Y(127), 15, 12.5, 13], [Y(121), 18.5, 13, 14]], 88, 30)
P = f.fall('collar', P, True, wide=1.02, long=1.5, bend=.0008, gap=1.1, own=1.8, frames=180, wind=60)
f.wear(P, True, 16, 7, lambda a: lit(worn(woven(a['u'], a['v'], SOOT * 1.05, 'wool'), a, light=.4), a, 60), lambda X: f.w_cape(X, .3) * .7 + f.weights(len(X), neck=.3), hem='bottom', tight=.2)

# the belt, a can of oil and a bag
E_ = belt(f, net, yb, 4.6, hexc('#4a2f1e'))
rx, rf, rb = girth(net, yb)
beltw = lambda X: f.weights(len(X), hips=.8, thigh_R=.2)
bag(f, V3(rx * .82, yb - 7.5, -rf * .85), (.7, 0, -1), (4.8, 6.0, 2.4), hexc('#5c4a35'), hexc('#6b563c'), beltw)
c1 = f.on(np.array([[-rx * .72, yb - 5, -rf]]), 4.2)[0]
bits = [(*spun([(.05, -6), (3.6, -5.8), (3.8, -4.6), (3.7, 1.2), (1.3, 3.6), (1.2, 5.2), (.05, 5.3)], 9, c1)[:2], 0)]
bits.append((*tube([c1 + (-2.4, 0, -2.2), c1 + (-4.2, 2.4, -3.4), c1 + (-5.0, 5.0, -4.2)], [.95, .65, .5], 5)[:2], 0))
bits.append((*tube([c1 + (0, 4.4, 0), c1 + (.4, 7.4, .8), c1 + (.8, yb - c1[1] + .8, 1.6)], [.55, .5, .5], 4)[:2], 1))
f.put(made(bits, 56, lambda X: f.weights(len(X), hips=.8, thigh_L=.2), lambda a: lit(pick(a['id'] < .5, iron(a['p'], a['n'], BRASS * .8), leather(a['p'], a['n'], hexc('#4a2f1e'))), a, 60), crease=40))
v, t_ = board(E_, (3.0, 3.6, .8), .9)[:2]                                       # a plate for a buckle
f.put(made([(v, t_, 0)], 24, lambda X: f.weights(len(X), hips=.55, spine=.45), lambda a: iron(a['p'], a['n'], BRASS)))

# the lantern: bars, a small roof, four panes of horn with the flame behind
c0 = LAMP
s = 4.2
bits = []
for x in (-1, 1):
    for z in (-1, 1):
        bits.append((*board(c0 + (x * s, 0, z * s), (.75, 6.2, .75), .1)[:2], 0))
bits.append((*board(c0 + (0, -6.4, 0), (5.6, .8, 5.6), .3)[:2], 0))
bits.append((*board(c0 + (0, 6.2, 0), (5.4, .6, 5.4), .2)[:2], 0))
bits.append((*lump([(x * 5.9, 6.6, z * 5.9) for x in (-1, 1) for z in (-1, 1)] + [(x * 1.5, 10., z * 1.5) for x in (-1, 1) for z in (-1, 1)], None, c0)[:2], 0))
bits.append((*board(c0, (3.9, 5.7, 3.9), .1)[:2], 1))
h = np.linspace(0, 2 * np.pi, 8)
v, t_ = tube([c0 + (2.0 * np.sin(x), 11.6 + 2.2 * -np.cos(x), 0) for x in h], .55, 4, (0, 0, 1))
bits.append((v, t_, 0))


bits = [((v - c0) * .88 + c0, t_, i) for v, t_, i in bits]


def glass(a):
    p = (a['p'] - c0) / .88
    c = iron(a['p'], a['n'], IRON * .62)
    side = np.where(np.abs(a['n'][:, 0]) > .5, p[:, 2], p[:, 0])
    fl = np.exp(-(side / 1.5) ** 2 - ((p[:, 1] + 1.2) / 3.) ** 2)
    g_ = hexc('#b8722c') * (.85 + .3 * noise(a['p'], .5))[:, None] + fl[:, None] * np.array([.5, .55, .42])
    return pick(a['id'] > .5, g_, c)


f.put(made(bits, 72, lambda X: f.weights(len(X), lantern=1.), glass, crease=25, lamp=lambda v, i: np.where(i > .5, .82, 0.)))
# where the hood's end is bound off
v, t_, o = rope([TIP + (.9, 1.6, 1.4), TIP + (0, .2, -.2), TIP + (0, -1.0, -.3)], [1.9, 1.7, .7], 6)
f.put(made([(v, t_, 0, o)], 24, lambda X: f.weights(len(X), tip=1.), lambda a: twisted(a['q'], ROPE), crease=60))

boot(f, BOOT, high=45)
mitten(f, GLOVE)
f.save(OUT)
peek(OUT, 'lantern', '/tmp/s/lantern.png', high=112, zoom=.92)

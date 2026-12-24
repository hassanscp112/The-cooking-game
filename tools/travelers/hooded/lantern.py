"""The lamp-carrier: has walked at night for so long that the lantern hangs from its own hood, where it needs no hand. Very tall, very thin,
a robe down to the ankles, spare candles on the rope round its waist."""
from common import *

SOOT, ROBE, INNER, BOOT, GLOVE, WAX = hexc('#454a55'), hexc('#4a505b'), hexc('#6b5f4c'), hexc('#3d3029'), hexc('#7d6a52'), hexc('#c2b48f')
WARM = np.array([1.5, .74, .22])
k = .76
UP = 1.24 * 80 + 48 * 1.18 + 8                                       # the head's joint
TIP = V3(-22 * k, UP + 67.5 * k, -39 * k)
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

# the robe
P, Q = around([[Y(129), 7, 6.5, 6.5], [Y(123), 14.5, 8, 9], [Y(112), 16, 10, 10.5], [Y(100), 14.5, 10, 10.5], [Y(90), 14, 10, 10.5], [Y(78), 17, 13, 13.5], [52, 20, 17, 17], [15, 24, 21, 22]], 112, 84)
t = np.linspace(0, 1, 84)
yb = Y(92)
P = pleats(P, [(0, 0), (.36, 0), (.6, 1.1), (1, 2.6)], 9, .7)
H = np.maximum(step(.05, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5)[:, None] * np.ones(112)
net = P = f.fall('robe', P, True, hold=H, bend=.004, gap=1.1, frames=240)


def robe(a):
    c = worn(woven(a['u'], a['v'], ROBE, 'herringbone', 34, .9), a, .75, 46, .36)
    d = 83 - a['t']
    c = pick(np.abs(d - 3.2) < .4, c * .6, c)
    return lit(c, a, 60)


f.wear(P, True, 20, 13, robe, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2, big=.5)

# wide outer sleeves, cut off at the elbow's other side
sleeve(f, lambda a: lit(worn(woven(a['u'], a['v'], ROBE * .94, 'herringbone', 34, .9), a, light=.36), a, 60), rad=(5.8, 6.4, 6.4, 6.6, 7.6, 8.6), to=.56, cols=9, rows=7, slack=1.1, cap=True)

# the hood runs out into a long tip that nods forward over its face
T = [[15, -6, 12, 17, 16, 11.4, 1.4], [15, -13.5, 12, 18, 18, 11.9, 1.3], [15, -17.5, 13, 20.5, 21, 13.8, 1.3], [15, -14, 14, 22.5, 24, 15.6, 1.4], [15, -5, 20, 25, 28, 17.2, 1.5],
     [18, 2, 36, 25, 27, 17.6, 1.6], [30, 4, 58, 20, 18.5, 15.6, 1.8], [42, 4, 80, 14, 13, 11.6, 1.9], [54, 2, 100, 9, 8.4, 7.8, 2], [64, -5, 128, 6, 5.6, 5.2, 2],
     [70, -17, 158, 4, 4, 3.6, 2], [71.5, -28, 184, 2.8, 2.8, 2.6, 2], [69, -36.5, 208, 2., 2., 1.8, 2], [67, -39.5, 222, .1, .1, .1, 2]]


def aside(P, r):
    """the tip nods past the face, not in front of it"""
    return P + np.interp(r, [7, 8, 9, 10, 11, 12, 13], [0, -1, -4.2, -10, -17, -21, -22])[:, None, None] * V3(k, 0, 0)


def blue(a):
    c = worn(woven(a['u'], a['v'], SOOT * 1.05, 'wool'), a, light=.36)
    return lit(c, a)


q = hood(f, blue, T, cols=14, rows=16, horn=True, change=aside, hold=lambda r: np.interp(r, [3, 5, 7, 13], [.2, .3, .75, .96]), slack=lambda r: np.interp(r, [3, 6, 8, 13], [1.05, 1.06, 1.16, 1.1]),
         tip=lambda X: step(46 * k, 60 * k, X[:, 1] - UP) * step(8, -14, X[:, 2]))
rim = q.rim
q.paint = lambda a: pick(np.abs(a['v'] - rim) < .5, blue(a) * .6, pick(stitches(a['u'], a['v'], rim - 1.4), blue(a) * 1.35, blue(a)))

# the hood's collar, tucked and wound round the neck
P, Q = around([[Y(139), 9.4, 9.8, 9], [Y(133.5), 11.6, 11.3, 10.6], [Y(127), 15, 12.5, 13], [Y(121), 18.5, 13, 14]], 88, 30)
P = f.fall('collar', P, True, wide=1.02, long=1.5, bend=.0008, gap=1.1, own=1.8, frames=180, wind=60)
f.wear(P, True, 16, 7, lambda a: lit(worn(woven(a['u'], a['v'], SOOT * 1.05, 'wool'), a, light=.4), a, 60), lambda X: f.w_cape(X, .3) * .7 + f.weights(len(X), neck=.3), hem='bottom', tight=.2)

# a rope for a belt, and what is tied to it: candles by the wick
rx, rf, rb = girth(net, yb, 2)
g = np.linspace(0, 2 * np.pi, 25)
beltw = lambda X: f.weights(len(X), hips=.6, spine=.4)
bits = []
for dy in (0, 2.1):
    e = np.stack([(rx + 1) * np.sin(g), yb + dy - .8 * np.cos(g), -np.cos(g) * np.where(np.cos(g) > 0, rf + 1, rb + 1)], 1)
    e = f.on(e, .7)
    bits.append((*rope(e, 1.15, 5), 0))
bits = [(v, t_, i, o) for v, t_, o, i in bits]
kx, kz = 4.5, -rf - 1.6
for a, b in ((V3(kx, yb + 1, kz), V3(kx + 2.4, yb - 17, kz - 1.5)), (V3(kx, yb + 1, kz), V3(kx - 1.2, yb - 13, kz - 1.8))):
    v, t_, o = rope([a, lerp(a, b, .4) + (0, 0, -1), b], 1.0, 5)
    bits.append((v, t_, 0, o))
v, t_, o = lump([(x * 2.1, y * 1.9, z * 1.7) for x in (-1, 1) for y in (-1, 1) for z in (-.6, .6)] + [(0, 0, -2.), (0, 2.2, 0), (0, -2.2, 0)], None, (kx, yb + 1, kz))
bits.append((v, t_, 0, o))
for i, (dx, L, z) in enumerate(((-9.6, 11, 0), (-12.6, 8, .8), (-6.4, 7, -.4))):
    top = f.on(np.array([[dx, yb - 3.5, -rf]]), 2.0)[0]
    bits.append((*rope([top + (0, 4, .2), top + (0, -1.5, 0)], .5, 3), 0)[0:2] + (3, rope([top + (0, 4, .2), top + (0, -1.5, 0)], .5, 3)[2]))
    v, t_, o = spun([(1.5, -L), (1.7, -L * .5), (1.6, -.4), (.5, 0)], 6, top + (0, -1.2, 0))
    bits.append((v, t_, 1, o))


def ropes(a):
    c = twisted(a['q'], ROPE)
    wax = WAX * (1 + .35 * (noise(a['p'], .5) - .5))[:, None] * (1 - .25 * step(-1, 1, a['q'][:, 1]))[:, None]
    c = pick(np.abs(a['id'] - 1) < .3, wax, c)
    return lit(pick(a['id'] > 2.5, c * .5, c), a, 60)


f.put(made(bits, 100, beltw, ropes, crease=50))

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

boot(f, BOOT, high=24, lip=False, top=.95)
mitten(f, GLOVE)
f.save(OUT)
peek(OUT, 'lantern', '/tmp/s/lantern.png', high=112, zoom=.92)

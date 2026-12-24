"""The sleeper: never quite got up. Wears its patchwork quilt over the head and down to the calves, a long striped nightshirt, wool socks and
house shoes, and carries the mattress along, in case there is time."""
from common import *

LINEN, SOCK, SHOE, GLOVE, TICK, STRIPE = hexc('#a09576'), hexc('#7a6a55'), hexc('#5e4334'), hexc('#86705a'), hexc('#a3967a'), hexc('#5a6672')
PATCH = np.array([hexc(x) for x in ('#86703f', '#74463a', '#525c66', '#5f6142', '#91876c', '#5e474a', '#785a3e', '#565f56')])
f = Folk('sleeper', leg=1.03, trunk=.96, broad=.90, arm=1.0, fat=.86, skull=.80)
w, Y = f.where, f.Y


def shirt(a):
    c = woven(a['u'], a['v'], LINEN, 'linen', 40, .8)
    c = pick((a['u'] / 4.6) % 1 < .16, c * [.62, .70, .82], c)
    return worn(c, a, .5, 40)


trousers(f, lambda a: worn(woven(a['u'], a['v'], SOCK, 'burlap'), a, .3, 40), rad=(7.0, 6.4, 5.8, 5.4, 5.2, 5.4), start=.6, low=11., slack=1.3, cols=8, rows=9)
sleeve(f, shirt, rad=(5.4, 6.2, 6.0, 5.8, 5.6, 5.8), to=.90)

P, Q = around([[Y(129), 8, 7, 7], [Y(123), 16, 9, 10], [Y(112), 18, 11.5, 12], [Y(98), 17, 12, 12.5], [Y(82), 18, 14, 14.5], [62, 21, 17.5, 18], [36, 25, 20, 22]], 112, 72)
P = pleats(P, [(0, 0), (.25, .3), (.6, 1.0), (1, 2.0)], 8, 2.)
t = np.linspace(0, 1, 72)
net = P = f.fall('shirt', P, True, hold=step(.06, 0, t)[:, None] * np.ones(112), bend=.004, gap=1.1)
f.wear(P, True, 18, 10, shirt, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)


def quilt(a, size=10.5, s=0., k=1.):
    """squares of everything that was left over, each with its own pattern, sewn down all round so that they puff up"""
    u, v = a['u'] / size, a['v'] / size
    j = np.floor(v)
    u = u + .5 * (j % 2)                                                            # laid like bricks: seams meet, but never cross
    i = np.floor(u)
    x, y = u - i, v - j
    n = (rand(i, j, s) * len(PATCH)).astype(int)
    n = np.where(n == (rand(i - 1, j, s) * len(PATCH)).astype(int), (n + 3) % len(PATCH), n)
    c = PATCH[n] * k
    q = rand(i, j, s + 2)
    c = pick((q < .18) & ((x * 4) % 1 < .42), c * .66, c)                            # stripes
    c = pick((q > .18) & (q < .30) & (((x + y) * 3) % 1 < .5), c * .74, c)                          # slanted stripes
    c = pick((q > .30) & (q < .40) & ((((x * 3) % 1 - .5) ** 2 + ((y * 3) % 1 - .5) ** 2) < .06), c * 1.45, c)       # dots
    c = c * photo('wool', a['u'], a['v'], 40) * (1 + .14 * (rand(np.floor(a['u'] / 2.6), np.floor(a['v'] / 2.6)) - .5))[:, None]
    e = np.minimum(np.minimum(x, 1 - x), np.minimum(y, 1 - y)) * size
    c = c * (.62 + .50 * step(0, 1.9, e))[:, None]
    c = pick((np.abs(e - .8) < .32) & ((np.where(np.minimum(x, 1 - x) < np.minimum(y, 1 - y), y, x) * 7) % 1 < .5), hexc('#a89a76') * k, c)
    return worn(c, a, light=.26)


# the quilt: down the back
P, Q = around([[Y(117), 16, 10, 10.5, 96], [Y(106), 19, 12, 13, 97], [Y(97), 22, 12, 17, 98], [Y(80), 27, 12, 23, 96], [56, 29, 12, 26, 95], [24, 32, 12, 29, 94]], 72, 60, closed=False)
P = pleats(P, [(0, 0), (.3, .6), (1, 2.6)], 8, 3., False)
t = np.linspace(0, 1, 60)
P = f.fall('train', P, False, hold=step(.06, 0, t)[:, None] * np.ones(72), bend=.010, gap=1.4, frames=240)
f.wear(P, False, 11, 9, lambda a: pick((63 - a['t']) < 0, quilt(a), over(quilt(a, s=5.), hexc('#3a2a1c'), step(46, 24, a['p'][:, 1]) * .55)), lambda X: f.w_cloak(X, under=Y(92)), hem='bottom sides')

# the quilt: and over the shoulders
P, Q = around([[Y(133), 8, 7.5, 7.5], [Y(128), 14, 10, 11], [Y(122), 21, 13, 14.5], [Y(110), 27, 16, 18], [Y(98), 31, 18.5, 21], [Y(90), 32.5, 20, 23]], 96, 46)
P = pleats(P, [(0, 0), (.4, .4), (1, 1.6)], 7, 1.)
t = np.linspace(0, 1, 46)
P = f.fall('wrap', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.010, gap=1.2)
f.wear(P, True, 18, 9, lambda a: quilt(a, s=1.), f.w_cape, hem='bottom', tight=.3)
# the hood is a corner of it: round, soft, thick at the edge, and its corner stands up a little
SOFT = np.array([[-5.0, -10.0, -3, 14, 31.5, 12.2, 1.75], [-12.0, -17.5, -4, 14, 33.0, 12.8, 1.7], [-15.0, -21.5, -7, 14, 37.5, 16.2, 1.75], [-11.5, -17.0, -10, 14, 41.0, 18.6, 1.85],
                 [-4.0, -7.0, -11, 14, 42.8, 19.6, 1.9], [3.5, 6.0, -11, 13, 42.8, 19.6, 1.9], [9.5, 17.0, -9, 12, 38.0, 18.0, 1.85], [15.0, 24.0, -6, 11, 30.0, 14.6, 1.8],
                 [18.5, 27.0, -1, 10, 22.0, 9.8, 1.8], [21.0, 26.5, 4, 10, 15.0, 5.0, 1.8], [24.0, 24.1, 9.49, 9.5, 9.51, .02, 1.8]])


def corner(P, r):
    o = (P - w['head']) / f.skull
    d = np.linalg.norm(o - (0, 41, 7), axis=-1)
    m = np.exp(-(d / 7.5) ** 2)[..., None] * step(2.6, 3.6, r)[:, None, None]
    return P + m * V3(1.5, 8.5, 4.5) * f.skull


q = hood(f, quilt, SOFT, cols=16, rows=12, change=corner, hold=.25)
rim = q.rim
q.paint = lambda a: pick(np.abs(a['v'] - rim) < .5, quilt(a, s=3.) * .6, pick(a['v'] < rim, woven(a['u'], a['v'], PATCH[1] * 1.05, 'wool'), quilt(a, s=3.)))

# the mattress: striped, rolled up, tied twice; the pillow is squeezed in on top
yM = Y(122)
c0 = V3(0, yM - 5, 27.5)
m, L = 10, 31.
g = np.arange(m) / m * 2 * np.pi
R = []
for x, r in ((-L, 7.6), (-L + 1.2, 8.8), (-L * .72, 9.2), (-L * .5, 7.9), (-L * .28, 9.3), (0, 9.5), (L * .28, 9.3), (L * .5, 7.9), (L * .72, 9.2), (L - 1.2, 8.8), (L, 7.6)):
    R.append(np.stack([np.full(m, x), r * np.cos(g), r * np.sin(g)], 1))
v, t_ = rings(np.array(R))
bits = [(v + c0, t_, 0, v)]
for s in (-1, 1):
    e = np.linspace(0, 2 * np.pi, 13)
    v, t_, o = rope(np.stack([np.full(13, s * L * .5), 8.6 * np.cos(e), 8.6 * np.sin(e)], 1), 1.0, 4)
    bits.append((v + c0, t_, 1, o))


def bed(a):
    q = a['q']
    r = np.hypot(q[:, 1], q[:, 2])
    an = np.arctan2(q[:, 2], q[:, 1])
    c = TICK * photo('linen', q[:, 0], an * 9, 40) ** .9
    c = pick(((q[:, 0] + 100) / 4.4) % 1 < .30, STRIPE * photo('linen', q[:, 0], an * 9, 40), c)
    end = np.abs(q[:, 0]) > L - .7                                                      # one sees how it is rolled up
    spiral = ((r - an / (2 * np.pi) * 2.9) / 2.9) % 1
    c = pick(end, pick(spiral < .34, hexc('#3a2c1c'), hexc('#a08a52') * photo('thatch', q[:, 1], q[:, 2], 20)), c)
    c = over(c, hexc('#5a4630'), step(.52, .75, noise.fbm(q + 40, .08, 3)) * .5)
    return pick(a['id'] > .5, twisted(q, ROPE * .95), c)


f.put(made(bits, 128, lambda X: f.weights(len(X), chest=1.), bed, crease=50))
P0 = []
for x, z, h in ((-1, 0, .7), (1, 0, .7), (-.86, -1, .5), (.86, -1, .5), (-.86, 1, .5), (.86, 1, .5), (0, -1.05, .8), (0, 1.05, .8), (-.5, 0, 1), (.5, 0, 1)):
    for y in (-1, 1):
        P0.append((x * 21, y * h * 4.6, z * 9.5))
ears = [(sx * 23, 0, sz * 10.5) for sx in (-1, 1) for sz in (-1, 1)]
v, t_, o = lump(P0 + ears, frame((0, -.35, -1), (.10, 1, 0)), c0 + (4, 13.0, 1.5))
bits = [(v, t_, 0, o)]


def pillow(a):
    q = a['q']
    c = hexc('#aaa084') * photo('linen', q[:, 0], q[:, 2], 40)
    c = pick(np.abs(q[:, 1]) < .5, c * .6, c)
    return over(c, hexc('#7d6a48'), step(.5, .75, noise.fbm(q + 9, .10, 3)) * .5)


f.put(made(bits, 72, lambda X: f.weights(len(X), chest=1.), pillow, crease=55))
# the rope that holds both: across the chest and round to the back again
strap(f, [V3(17, yM + 1, 20), V3(16.5, Y(127), 8), V3(13, Y(126), -6), V3(5, Y(117), -15), V3(-6, Y(107), -18), V3(-17, Y(100), -14), V3(-25, Y(99), 0), V3(-23, Y(103), 13), V3(-17, yM - 6, 20)], 1.1, n=24, m=4, size=56, gap=1.5,
      w=lambda X: f.w_cape(X, .5))

# socks fallen down over house shoes
boot(f, SHOE, high=14.5, lip=False, top=1.0, round_=1.15, sole='#3a2c20', scan='felt', paint=lambda c, q, a: pick(q[:, 1] > 9.5, SOCK * photo('burlap', q[:, 0], q[:, 1], 20), c))
mitten(f, GLOVE, 'wool')
f.save(OUT)
peek(OUT, 'sleeper', '/tmp/s/sleeper.png')

"""The one with the door: left home long ago and took the front door along, so home is wherever it is put up. Small, in a coat cut for
somebody else, the key round its neck."""
from common import *

SUEDE, FLEECE, HOSE, BOOT, GLOVE, PAINT = hexc('#84603e'), hexc('#a8987a'), hexc('#4d4a42'), hexc('#4d3527'), hexc('#5d4a35'), hexc('#52706b')
f = Folk('door', leg=.83, trunk=.74, broad=.80, arm=.90, foot=.84, fat=.84, skull=.78)
w, Y = f.where, f.Y


def suede(a, k=1.):
    c = SUEDE * k * photo('leather', a['u'], a['v'], 30) ** .8 * photo('felt', a['u'], a['v'], 40) ** .6
    return worn(c, a, .55, 34, .34)


def fleece(a, k=1.):
    return FLEECE * k * photo('curl', a['u'], a['v'], 15) ** 1.2 * (1 + .25 * np.clip(a.get('fold', np.zeros(len(a['p']))), -1, 1))[:, None]


trousers(f, lambda a: worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .4, 30), rad=(6.4, 5.8, 5.2, 4.6, 4.2, 4.0), low=20.)


def arms(a):
    c = suede(a)
    return pick(a['t'] > 32.5, fleece(a), c)


sleeve(f, arms, rad=(5.4, 6.0, 5.8, 5.6, 5.6, 6.4), to=1.0, slack=1.35)

P, Q = around([[Y(130), 7, 6.5, 6.5], [Y(123), 14.5, 8, 9.5], [Y(110), 17.5, 11, 12], [Y(97), 18.5, 12.5, 13], [Y(80), 20, 14, 15.5], [46, 22.5, 16, 18.5], [34, 23.5, 16.5, 19.5]], 112, 60)
P = pleats(P, [(0, 0), (.3, .3), (1, 1.6)], 8, 1.5)
t = np.linspace(0, 1, 60)
net = P = f.fall('coat', P, True, hold=step(.06, 0, t)[:, None] * np.ones(112), bend=.008, gap=1.2)
front = lambda a: (a['p'][:, 2] < -3)


def coat(a):
    x = a['p'][:, 0]
    c = suede(a)
    c = pick(front(a) & (np.abs(x - 1.) < 2.6), fleece(a), c)                                # the edge where it closes
    c = pick(front(a) & (np.abs(x + 1.9) < .5), c * .4, c)
    d = 59 - a['t']
    c = pick(d < 3.4, over(fleece(a), hexc('#4a3826'), np.full(len(x), .25)), c)
    return pick(np.abs(d - 3.7) < .3, c * .55, c)


f.wear(P, True, 18, 10, coat, lambda X: f.w_trunk(X, .3, 7.5), hem='bottom', tight=.2)

# far too big a hood, lined with fleece that shows all round
WIDE = np.array([[-5.0, -9.0, -3.5, 14, 32.0, 13.0, 1.9], [-12.0, -16.5, -4.5, 14, 33.6, 13.6, 1.85], [-15.5, -20.5, -8, 14, 39.0, 18.0, 1.9], [-11.0, -15.0, -11.5, 14, 43.0, 20.8, 1.9],
                 [-3.5, -5.5, -12.5, 14, 44.6, 21.8, 1.95], [4.0, 6.5, -12, 13, 44.0, 21.6, 1.95], [11, 18, -10, 12, 38.5, 19.6, 1.9], [17, 26, -6, 11, 29.5, 15.6, 1.85],
                 [20.5, 29.5, -1, 10, 21.5, 10.4, 1.8], [23.0, 28.5, 4, 10, 15.0, 5.2, 1.8], [26.0, 26.1, 9.49, 9.5, 9.51, .02, 1.8]])


def sag(P, r):
    """its back is too heavy and hangs"""
    o = (P - w['head']) / f.skull
    m = step(8, 26, o[..., 2]) * step(2.6, 5, r)[:, None]
    return P + m[..., None] * V3(0, -6.5, 1.5) * f.skull


q = hood(f, suede, WIDE, cols=16, rows=12, change=sag, hold=.18, slack=1.10)
rim = q.rim
q.paint = lambda a: pick(a['v'] < rim, fleece(a, 1.05), pick(np.abs(a['v'] - rim - .3) < .4, suede(a) * .5, suede(a)))
P, Q = around([[Y(140), 9.5, 9.5, 8.5], [Y(135), 13, 11.5, 11], [Y(128), 17.5, 13, 14], [Y(120), 21, 14, 16]], 96, 28)
P = f.fall('collar', P, True, long=1.15, bend=.004, gap=1.4, own=1.8, frames=160)
f.wear(P, True, 16, 6, lambda a: pick(a['t'] > 23, suede(a) * .8, fleece(a)), lambda X: f.w_cape(X, .3), hem='bottom', tight=.3)

# the door: four planks with a round top, two iron bands, a ring to knock with, a keyhole
wide, y0, y1, thick = 26., 50., 171., 2.3
zd = girth(net, Y(108))[2] + 9.
lean = .05
Rd = np.stack([V3(1, 0, 0), unit(V3(0, 1, lean)), unit(V3(0, -lean, 1))], 1)
o0 = V3(0, y0, zd)
top = lambda x: (y1 - y0) - wide * .62 * (1 - np.sqrt(np.maximum(1 - (x / (wide * 1.02)) ** 2, 0)))
bits = []
xs = np.array([-1, -.52, .02, .5, 1]) * wide
for i in range(4):
    a, b = xs[i] + .28, xs[i + 1] - .28
    c = [(x, top(x)) for x in np.linspace(a, b, 4)]
    lo = (.8, 0, .4, 1.4)[i]
    pts = [(x, y, z * thick) for x, y in [(a, lo), (b, lo)] + c for z in (-1, 1)]
    v = np.array(pts)
    v, t_, own_ = lump(v, Rd, o0)
    bits.append((v, t_, i, own_))
for y in (20, 88):                                                       # bands on the outside, battens on the inside
    pts = [(x, y + s * h, thick + z) for x, h in ((-wide - .4, 2.3), (wide * .55, 1.9), (wide * .72, 3.2), (wide * .92, .3)) for s in (-1, 1) for z in (-.5, .8)]
    bits.append((*lump(pts, Rd, o0)[:2], 10, lump(pts, Rd, o0)[2]))
    v, t_, own_ = board((0, 0, 0), (wide * .9, 3., 1.5), .4)
    v = v + (0, y, -thick - 1.4)
    bits.append((v @ Rd.T + o0, t_, 11, v))
kx, ky = wide * .62, 56.
v, t_, own_ = board((0, 0, 0), (2.8, 4.6, .7), .5)
v = v + (kx, ky - 11, thick + .5)
bits.append((v @ Rd.T + o0, t_, 12, v))
v, t_, _ = spun([(.01, -.5), (3.2, -.5), (3.0, .9), (.01, 1.6)], 8)
v = v[:, [0, 2, 1]] * [1, 1, 1] + V3(0, 74, thick + .3)
bits.append((v @ Rd.T + o0, t_[:, ::-1], 13, v))
g = np.linspace(0, 2 * np.pi, 11)
v, t_ = tube([V3(5.2 * np.sin(x), 69 + 5.2 * np.cos(x), thick + 2.2 + .5 * np.cos(x)) for x in g], 1.0, 5)
bits.append((v @ Rd.T + o0, t_, 13, v))


def door(a):
    q, i = a['q'], a['id']
    n = a['n'] @ Rd
    u, v = q[:, 0] + 7.3 * i, q[:, 1]
    raw = hexc('#6e5236') * photo('planks', u * 1.4, v, 60) ** 1.1
    old = PAINT * photo('peel', u, v, 52) ** .55 * (1 + .10 * (rand(i, 3.) - .5))[:, None]
    e = np.min(np.abs(q[:, :1] - xs[None]), 1)                       # rubbed off along the edges, where hands and boots go
    off = noise.fbm(np.stack([u * 1.6, v * .55, i * 9], 1), .11, 4) + .20 * step(3, 0, e) + .28 * step(16, 0, v) + .22 * np.exp(-((q[:, 0] - kx) ** 2 + (v - ky) ** 2) / 160)
    c = pick(off > .60, raw, pick(off > .565, old * .5, old))
    c = pick(np.abs(n[:, 2]) < .6, raw * .8, c)
    c = pick((n[:, 2] < -.5), raw * .9, c)
    im = iron(a['p'], a['n'], hexc('#5b524c'))
    nail = ((q[:, 0] + 100) % 9.5 < 1.7) & (np.abs((v % 68) - 20) < .9) & (i == 10)
    im = pick(nail, im * 1.55, im)
    c = pick(i >= 10, im, c)
    c = pick(np.abs(i - 11) < .3, hexc('#5e4630') * photo('planks', v, q[:, 0], 50), c)
    hole = (np.abs(i - 12) < .3) & ((((q[:, 0] - kx) ** 2 + (v - ky + 9.8) ** 2) < 1.3) | ((np.abs(q[:, 0] - kx) < .62) & (v < ky - 9.8) & (v > ky - 13.6))) & (n[:, 2] > .5)
    c = pick(hole, hexc('#120d0a') * np.ones_like(c), c)
    c = pick(np.abs(i - 13) < .3, iron(a['p'], a['n'], BRASS * .95), c)
    return over(c, hexc('#3f3322'), step(12, 0, v + 6 * (noise(q, .2) - .5)) * .6)


f.put(made(bits, 190, lambda X: f.weights(len(X), chest=1.), door, crease=30))
# two ropes round the shoulders carry it
for s in (-1, 1):
    x = s * 10.5
    e = f.on(np.array([[x, Y(127), 6], [x, Y(126), -4], [x * 1.05, Y(117), -13], [x * 1.12, Y(106), -15], [x * 1.4, Y(98), -9], [x * 1.62, Y(95), 2]], float), 2.3)
    path = np.concatenate([[V3(x, Y(133), zd - 4.5)], e, [V3(x * 1.3, Y(97), zd - 4.5)]])
    k_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    path = curve(k_, path, np.linspace(0, k_[-1], 16))
    v, t_, o = rope(path, 1.25, 5)
    f.put(made([(v, t_, 0, o)], 46, lambda X: f.weights(len(X), chest=.8, **{'collar_' + ('R' if s > 0 else 'L'): .2}), lambda a: twisted(a['q'], ROPE), crease=60))

# the key, as long as a hand
g = np.linspace(0, 2 * np.pi, 17)
yk = Y(107)
loop = np.stack([np.sin(g) * 11.5, Y(120) + 5.5 * np.cos(g), 0 * g], 1)
cord = f.on(np.array([[-12.5, Y(127), -3], [-9, Y(120), -13], [-3.5, Y(112), -16], [0, yk + 1.5, -16], [3.5, Y(112), -16], [9, Y(120), -13], [12.5, Y(127), -3]], float), 1.1)
k_ = np.linspace(0, 6, 15)
cord = curve(np.arange(7), cord, k_)
v, t_, o = rope(cord, .62, 4)
bits = [(v, t_, 0, o)]
zk = cord[7][2] - 1.1
at_ = V3(0, yk, zk)
v, t_ = tube([at_ + (2.6 * np.sin(x), -1.6 + 2.6 * np.cos(x), 0) for x in np.linspace(0, 2 * np.pi, 9)], .85, 5, (0, 0, 1))
bits.append((v, t_, 1))
v, t_ = tube([at_ + (0, -4, 0), at_ + (0, -9, -.3), at_ + (0, -15.5, -.4)], [.95, .85, .9], 6, (0, 0, 1))
bits.append((v, t_, 1))
for dy, L in ((-14.6, 3.4), (-12.4, 2.6)):
    bits.append((*board(at_ + (L * .5 + .4, dy, -.4), (L * .5, .75, .6), .1)[:2], 1))
f.put(made(bits, 60, lambda X: f.weights(len(X), chest=1.), lambda a: pick(a['id'] < .5, a['p'] * 0 + hexc('#4a3524'), iron(a['p'], a['n'], BRASS * .9)), crease=45))

boot(f, BOOT, high=23, top=.95)
mitten(f, GLOVE, 'wool', size=.92)
f.save(OUT)
peek(OUT, 'door', '/tmp/s/door.png')

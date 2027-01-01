"""From the cliffs: as light as a goat and as hung about with rope. A thick coil over its shoulder, a ladder of rope rolled up on a tall basket, iron hooks on
the belt. Yellow as a wasp, so that those at the top see where it hangs."""
from far import *

YELLOW, BRICK, MOSS, BOOT, GLOVE, BELT, HEMP = hexc('#cf9a2e'), hexc('#8f4630'), hexc('#4f5638'), hexc('#6a4a30'), hexc('#7b5a3a'), hexc('#4a2d1c'), hexc('#c2a468')
f = Folk('cliff', leg=1.10, trunk=.98, broad=.90, arm=1.14, foot=.92, fat=.80, skull=.80)
w, Y = f.where, f.Y


def legs(a):
    c = worn(woven(a['u'], a['v'], MOSS, 'herringbone', 30, .9), a, .3, 40)
    knee = np.abs(a['p'][:, 1] - f.K - 1) < 8.5
    front_ = a['p'][:, 2] < w['knee_R'][2] - 1.5
    return pick(knee & front_, leather(a['p'], a['n'], hexc('#8a6238')), c)


trousers(f, legs, rad=(8.2, 7.8, 7.4, 7.0, 6.2, 5.2), low=28., slack=1.28, start=.15)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], YELLOW * .96, 'wool', 40, .9), a), rad=(4.9, 5.2, 5.2), start=.2, to=.94, cols=8, rows=5)

# the quilted jacket: sewn in rolls all the way down
P, Q = around([[Y(129), 8, 7, 7], [Y(123), 15.5, 9, 10], [Y(111), 17, 11.5, 11.5], [Y(99), 16, 11.5, 11.5], [Y(91), 15.5, 11, 11.5], [Y(82), 18, 13.5, 14], [Y(68), 20.5, 15.5, 16.5]], 112, 72)
t = np.linspace(0, 1, 72)
yb = Y(91)
P = f.fall('jacket', P, True, hold=np.maximum(step(.06, 0, t), .35)[:, None] * np.ones(112), bend=.03, gap=1.2)
net = P
roll = lambda y: np.abs(np.sin(y / 5.4 * np.pi))
mid = P.mean(1, keepdims=True)
d_ = (P - mid) * [1, 0, 1]
P = P + d_ / np.linalg.norm(d_, axis=-1, keepdims=True) * (1.3 * roll(P[..., 1]) ** .6)[..., None]


def jacket(a):
    c = worn(woven(a['u'], a['v'], BRICK, 'linen', 40, 1.), a, .3, 60, .2)
    c = c * (.58 + .48 * roll(a['p'][:, 1]) ** .5)[:, None]
    x = a['p'][:, 0] - 2
    return pick((np.abs(x) < 1.2) & (a['p'][:, 2] < 0), leather(a['p'], a['n'], BELT), c)


f.wear(P, True, 18, 14, jacket, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], BRICK, 'linen', 40, 1.), a, light=.2) * (.62 + .44 * np.abs(np.sin(a['v'] / 5.4 * np.pi)) ** .5)[:, None], rad=(6.4, 7.2, 6.8, 6.6, 6.4, 6.6), to=.48, cols=9, rows=7, slack=1.05, cap=True)

# the yellow hood with its short cape
P, Q = around([[Y(133), 8, 7.5, 7.5], [Y(128), 14, 10, 11], [Y(122), 20, 12.5, 13.5], [Y(113), 23.5, 14.5, 15]], 96, 36)
P = pleats(P, [(0, 0), (1, 1.)], 7, 4.)
t = np.linspace(0, 1, 36)
P = f.fall('mantle', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.004, gap=1.6)
yellow = lambda a: worn(woven(a['u'], a['v'], YELLOW, 'wool', 44, 1., .07), a, light=.36)


def mantle(a):
    d = 35 - a['t']
    k = np.abs((a['u'] / 5.2) % 1 - .5) * 2
    return pick((d > 1.5) & (d < 1.5 + 5.5 * k), BRICK * 1.05 * np.ones_like(a['p']), yellow(a))


f.wear(P, True, 18, 7, mantle, f.w_cape, hem='bottom', tight=.8)
q = hood(f, yellow)
rim = q.rim
q.paint = lambda a: pick(np.abs(a['v'] - rim) < .5, yellow(a) * .6, pick(stitches(a['u'], a['v'], rim - 1.4), BRICK * np.ones_like(a['p']), yellow(a)))

# the belt, and three hooks that hang from it
E_ = belt(f, net, yb, 5.2, BELT * 1.2, lay=2.2)
rx, rf, rb = girth(net, yb)
v, t_ = board(E_ + (0, 0, -.6), (3.2, 3.4, .8), .9)[:2]
f.put(made([(v, t_, 0)], 24, lambda X: f.weights(len(X), hips=.55, spine=.45), lambda a: iron(a['p'], a['n'], IRON)))
bits = []
for i, x in enumerate((38, 62, 84)):
    x = np.radians(x)
    c = V3((rx + 3.6) * np.sin(x), yb - 3.5, -(rf + 3.6) * np.cos(x))
    side = V3(np.cos(x), 0, np.sin(x))
    P_ = [(0, 1.5), (0, -6), (.3, -9), (2.2, -11.6), (5.0, -11.2), (6.2, -8.4), (5.8, -6.0)]
    bits.append((*tube([c + side * p + (0, q_, 0) for p, q_ in P_], [.9, .9, .95, .95, .85, .65, .25], 5)[:2], 0))
f.put(made(bits, 64, lambda X: f.weights(len(X), hips=.72, thigh_R=.28), lambda a: iron(a['p'], a['n'], IRON * 1.1), crease=60))

# the coil: round and round, from its left shoulder to its right hip
bits, n = [], 30
for i, (dx, dy, g_) in enumerate(((0, 0, 1.5), (2.7, 1.6, 1.5), (-2.7, -1.6, 1.5), (1.3, .6, 3.7), (-1.5, -1.0, 3.7), (5.2, 3.2, 1.6))):
    a_ = np.linspace(0, 2 * np.pi, n)
    s = np.sin(a_)                                                          # 1 the shoulder, -1 the hip
    path = np.stack([-3.5 - 13.5 * s + dx, Y(108) + 19.5 * s + dy, -np.cos(a_) * 20], 1)
    path = f.on(path, g_, 10)
    path[1:-1] = (path[:-2] + path[1:-1] * 2 + path[2:]) / 4
    path[-1] = path[0] = (path[1] + path[-2]) / 2
    v, t_, o = rope(path, 1.45, 5)
    bits.append((v, t_, i, o + (i * 1.7, 0, 0)))
f.put(made(bits, 170, lambda X: f.weights(len(X), chest=.62 * np.ones(len(X)) + .2 * step(Y(100), Y(112), X[:, 1]), spine=.3 - .2 * step(Y(100), Y(112), X[:, 1]), collar_L=.08 * np.ones(len(X))), lambda a: twisted(a['q'], HEMP, 3.0), crease=70))

# the basket on its back, and the ladder on top of it
zb = 31.
c0 = V3(0, Y(104), zb)
a_ = np.arange(16) / 16 * 2 * np.pi
sq = lambda y, x, z: np.stack([x * np.sign(np.sin(a_)) * np.abs(np.sin(a_)) ** .7, np.full(16, y), z * np.sign(np.cos(a_)) * np.abs(np.cos(a_)) ** .7], 1)
o, t_ = rings(np.array([sq(-29, 11, 8.5), sq(-27, 12, 9.5), sq(0, 14.5, 11), sq(20, 16, 12), sq(22, 17, 13), sq(24, 16.6, 12.6), sq(24.4, 14, 10)]))
bits = [(turned_to(o, np.eye(3), c0), t_, 0, o)]


def basket(a):
    q = a['q']
    u = np.arctan2(q[:, 0], q[:, 2]) * 13
    c = hexc('#9a7442') * photo('wicker', u, q[:, 1], 26) ** 1.1
    i, j = np.floor(u / 3.2), np.floor(q[:, 1] / 2.)
    c = c * (.78 + .34 * ((i + j) % 2))[:, None]
    c = pick(q[:, 1] > 20, hexc('#7d5a32') * (.8 + .4 * (((u - q[:, 1] * 1.3) / 2.2) % 1))[:, None], c)
    drip = q[:, 1] > 20 - 9 * np.maximum(np.sin(u * .33 + .6), 0) ** 3 * (q[:, 2] > -2)        # honey that has run over the edge
    return pick(drip & (q[:, 1] < 21.5), hexc('#d98f1e') * (1.1 + .3 * noise(q, .4))[:, None], c)


f.put(made(bits, 120, lambda X: f.weights(len(X), chest=.8, spine=.2), basket, crease=45))
# rolled up: rungs side by side on a round, tied to a rope at either end
c1 = c0 + (0, 35, -1)
bits = []
n = 11
for i in range(n):
    x = i * 2 * np.pi / 8.2
    r = 4.6 + i * .62
    p = c1 + V3(0, r * np.cos(x), r * np.sin(x))
    bits.append((*tube([p - (19, 0, 0), p + (19, 0, 0)], 1.45, 6)[:2], 0))
for s in (-1, 1):
    g = np.linspace(0, n - .4, 44)
    path = [c1 + V3(s * 19., (4.6 + i * .62) * np.cos(i * 2 * np.pi / 8.2), (4.6 + i * .62) * np.sin(i * 2 * np.pi / 8.2)) for i in g]
    path += [c1 + V3(s * 19.5, -16, 9), c1 + V3(s * 20, -24, 11)]
    v, t_, o = rope(path, 1.5, 5)
    bits.append((v, t_, 1, o))
bits = [(x[0], x[1], x[2], x[3] if len(x) > 3 else x[0]) for x in bits]
f.put(made(bits, 150, lambda X: f.weights(len(X), chest=.9, spine=.1), lambda a: pick(a['id'] < .5, hexc('#a87f4e') * photo('bark', a['p'][:, 1] * 3 + a['p'][:, 2] * 3, a['p'][:, 0], 26) ** .7, twisted(a['q'], HEMP, 2.6)), crease=60))
for s in (-1, 1):
    strap(f, [(s * 10, Y(122), 19), (s * 12, Y(128), 5), (s * 13, Y(122), -13), (s * 14.5, Y(110), -16), (s * 18, Y(99), -5), (s * 12, Y(96), 18)], 1.3, BELT, n=20, paint=lambda a: leather(a['p'], a['n'], BELT * 1.3))

boot(f, BOOT, high=30, wide=.98)
mitten(f, GLOVE)
f.save(OUT)
peek(OUT, 'cliff', '/tmp/s/cliff.png', high=108)

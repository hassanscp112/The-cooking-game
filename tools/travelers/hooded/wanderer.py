"""The wanderer: once had a sword, needed a spoon more. Closest to the hooded figure in Hassan's very first picture: olive hood, slate
scarf, leather coat, wide belt, red pouch, tall boots."""
from common import *
from common import belt as belt_

OLIVE, SLATE, COAT, CLOAK = hexc('#77704a'), hexc('#4d5c68'), hexc('#7d4e36'), hexc('#4c4a36')
SLEEVE, LEGS, BOOT, GLOVE, BELT, RED = hexc('#8d8468'), hexc('#40372f'), hexc('#6e4434'), hexc('#74492f'), hexc('#4a2d1c'), hexc('#8a3527')
f = Folk('wanderer')
w = f.where


def legs(a):
    return worn(woven(a['u'], a['v'], LEGS, 'burlap'), a, .4, 40)


trousers(f, legs, rad=(7.6, 7.0, 6.6, 6.0, 5.0, 4.6), low=36.)


def arms(a):
    return worn(woven(a['u'], a['v'], SLEEVE, 'linen', 40, .8), a)


sleeve(f, arms, rad=(5.2, 5.8, 5.4, 5.2, 5.0, 5.1), to=.90)

# the coat: leather, belted, two tails in front
Y = f.Y
P, Q = around([[Y(129), 8, 7, 7], [Y(123), 16, 9, 10], [Y(112), 18, 11.5, 12], [Y(101), 16.5, 11.5, 12], [Y(91), 15.5, 11, 11.5], [Y(80), 19, 15, 15], [66, 26, 22, 22]], 112, 64)
P = pleats(P, [(0, 0), (.5, 0), (.75, .8), (1, 1.6)], 8, 4.)
t = np.linspace(0, 1, 64)
belt = np.exp(-((P[:, 0, 1] - Y(91)) / 3.5) ** 2)
H = np.maximum(step(.06, 0, t), belt * .5)[:, None] * np.ones(112)
body_net = P = f.fall('coat', P, True, hold=H, bend=.004, gap=1.2)


def coat(a):
    u, v = a['u'], a['v']
    c = COAT * photo('leather', u, v, 34) ** 1.0 * (1 + .08 * (rand(np.floor(u / 2.7), np.floor(v / 2.7)) * 2 - 1))[:, None]
    c = worn(c, a, .55, 62, .36)
    d = 1 - a['t'] / 63
    for y in (.012, .035):
        c = pick(np.abs(d - y) < .006, c * .62, c)
    return over(c, COAT * 1.5, step(.55, .75, noise.fbm(a['p'], .10, 3)) * step(0, .5, a['fold']) * .5)


f.wear(P, True, 22, 12, coat, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)

# the cloak: from the shoulders to the calves
P, Q = around([[Y(117), 15.5, 10, 9.6, 98], [Y(106), 18, 12, 11.5, 99], [Y(97), 20, 12, 14.5, 100], [Y(80), 24, 12, 19, 98], [60, 27, 12, 23, 96], [28, 31, 12, 27, 94]], 72, 64, closed=False)
P = pleats(P, [(0, 0), (.3, .6), (1, 2.6)], 8, 6., False)
t = np.linspace(0, 1, 64)
P = f.fall('cloak', P, False, hold=step(.06, 0, t)[:, None] * np.ones(72), bend=.004, gap=1.3, frames=260)


def cloak(a):
    c = woven(a['u'], a['v'], CLOAK, 'felt')
    c = worn(c, a, .8, 60)
    return pick(np.abs(63 - a['t'] - 2) < .5, c * .65, c)


f.wear(P, False, 11, 9, cloak, f.w_cloak, hem='bottom sides')

# the hood is a short cape at the same time, as they really were
P, Q = around([[Y(133), 8, 7.5, 7.5], [Y(128), 14, 10, 11], [Y(122), 21, 13, 14], [Y(112), 25.5, 15, 16], [Y(103), 28, 16.5, 17.5]], 96, 40)
P = pleats(P, [(0, 0), (.4, .3), (1, 1.4)], 7, 5.)
t = np.linspace(0, 1, 40)
P = f.fall('mantle', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.004, gap=1.)


def olive(a, k=1.):
    c = woven(a['u'], a['v'], OLIVE * k, 'wool')
    return worn(c, a)


def mantle(a):
    c = olive(a, .92)
    d = 39 - a['t']
    return pick(np.abs(d - 2.2) < .45, c * .6, c)


f.wear(P, True, 18, 8, mantle, f.w_cape, hem='bottom', tight=.3)

q = hood(f, lambda a: olive(a))
rim = q.rim
q.paint = lambda a: pick(np.abs(a['v'] - rim) < .5, olive(a) * .6, pick(stitches(a['u'], a['v'], rim - 1.4), olive(a) * 1.35, olive(a)))

# the scarf: far too long, so it goes round twice
P, Q = around([[Y(139), 10.5, 11, 9.5], [Y(135), 12.5, 12.5, 11.5], [Y(130), 14.5, 13.5, 13.5], [Y(125), 17, 14.5, 15]], 88, 34)
P = f.fall('scarf', P, True, wide=1.03, long=1.75, bend=.0006, gap=1.2, own=2.0, frames=200, wind=90)


def scarf(a):
    c = woven(a['u'], a['v'], SLATE, 'wool', 40)
    return worn(c, a, light=.42)


f.wear(P, True, 18, 8, scarf, lambda X: f.w_cape(X, .3) * .7 + f.weights(len(X), neck=.3), tight=.2)

# belt, buckle, pouch
yb = Y(91)
E_ = belt_(f, body_net, yb, 5.4, BELT * 1.2)
rx, rf, rb = girth(body_net, yb)
beltw = lambda X: f.weights(len(X), hips=.55, spine=.45)
bits = [(*board(E_ + (dx, dy, 0), h, 0)[:2], 0) for dx, dy, h in ((-3.9, 0, (1., 4.6, .9)), (3.9, 0, (1., 4.6, .9)), (0, 3.8, (4.4, 1., .9)), (0, -3.8, (4.4, 1., .9)), (1, 0, (3.4, .6, .7)))]
bits.append((*board(E_ + (-6.5, -5, .8), (1.7, 5.5, .5), 0, frame((.04, 0, -1), (.12, 1, 0)))[:2], 1))


def metal(a):
    return pick(a['id'] < .5, iron(a['p'], a['n'], BRASS), leather(a['p'], a['n'], BELT * 1.25))


f.put(made(bits, 64, beltw, metal))
bag(f, V3(rx * .80, yb - 7, -rf * .95), (.62, 0, -1), (5.2, 6.4, 2.6), RED, RED * 1.12, lambda X: f.weights(len(X), hips=.8, thigh_R=.2), hexc('#c3a564'))

boot(f, BOOT, high=43)
mitten(f, GLOVE)

# the spoon: as long as a sword, with a sword's grip and guard
a0, a1 = V3(-17, 72, 23), V3(25, 205, 17)
d = unit(a1 - a0)
R = frame(V3(0, 0, 1) - d * d[2], d)
L = np.linalg.norm(a1 - a0)
own = lambda y, r=0: a0 + d * y
top = L
bowl = []
m = 12
g = np.arange(m) / m * 2 * np.pi
rows = []
for k, (s, z) in enumerate(((.02, 8.2), (.55, 7.0), (.88, 3.2), (1., -.9), (.90, -1.4), (.74, 2.2), (.42, 5.4), (.02, 6.6))):
    e = np.stack([np.sin(g) * 11.2 * s, np.cos(g) * 14.5 * s * np.where(np.cos(g) < 0, 1.1, 1), np.full(m, z)], 1)
    rows.append(e)
Vb = np.concatenate(rows)
Tb = []
for i in range(len(rows) - 1):
    for k in range(m):
        p, q, r, s_ = i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k
        Tb += [[p, r, q], [p, s_, r]]
Tb = np.array(Tb)
c0 = Vb.mean(0)
bent = Vb.copy()
bent[:, 2] += -.012 * (bent[:, 1] - 4) ** 2 * .3
dent = np.exp(-((bent[:, 0] - 10) ** 2 + (bent[:, 1] - 5) ** 2) / 9)
bent[:, 0] -= dent * 2.6                                              # it has been a shield, once
spoon = [(bent @ R.T + a0 + d * (L - 14), Tb, 0, bent)]
spoon.append((*rope([a0 + d * 32, a0 + d * (L - 34), a0 + d * (L - 27) + R[:, 2] * 1.5], 0, 6)[:2], 1))
v, t_ = tube([a0 + d * 30, a0 + d * 70, a0 + d * (L - 31) + R[:, 2] * .8, a0 + d * (L - 22) + R[:, 2] * 7.2], [1.9, 1.7, 1.9, 1.6], 6, R[:, 0])
spoon[-1] = (v, t_, 0)
v, t_ = tube([a0 + d * 4, a0 + d * 12, a0 + d * 22, a0 + d * 30], [1.9, 2.4, 2.4, 2.0], 7, R[:, 0])
spoon.append((v, t_, 1))
spoon.append((*board(a0 + d * 31, (10.5, 1.5, 1.6), .7, R)[:2], 2))
v, t_, _ = spun([(.01, -3.2), (2.6, -2), (3.2, 0), (2.6, 2), (.01, 3.0)], 7, a0 + d * 1.5, R)
spoon.append((v, t_, 2))


def spoonp(a):
    p, n = a['p'], a['n']
    c = iron(p, n, IRON, 'leather_old', 30)
    inside = (n @ R[:, 2] < 0) & ((p - a0) @ d > L - 30)
    deep = (p - a0) @ R[:, 2]
    c = over(c, hexc('#4d3a26'), inside * step(.4, .7, noise.fbm(p, .16, 3)) * .6)
    c = pick(inside, c * (1 - .62 * step(-1, 5.5, deep))[:, None], c)
    y = (p - a0) @ d
    wrap = BELT * 1.5 * photo('leather', y, y * 0 + p[:, 0], 24) * np.where((y / 3.2 + p[:, 0] * .12) % 1 < .22, .55, 1.)[:, None]
    c = pick(np.abs(a['id'] - 1) < .3, wrap, c)
    return pick(a['id'] > 1.5, iron(p, n, BRASS * .9), c)


f.put(made(spoon, 128, lambda X: f.weights(len(X), chest=1.), spoonp, crease=44))

# the strap that holds it
s0 = np.linspace(0, 1, 40) * 2 * np.pi
f.save(OUT)
peek(OUT, 'wanderer', '/tmp/s/wanderer.png')

"""The butcher: goes about in a fleece, hood, ears and all, so that the sheep don't get suspicious. Under it a perfectly ordinary butcher:
striped sleeves, leather apron, knives in a wooden block on the hip, big dark boots. Beef, lamb, goat, chicken; never pork.
    python3 village/butcher.py ../../game/assets/travelers/"""
from people import *

WOOL, HIDE, OX, SHIRT, BLUE = hexc('#887b62'), hexc('#6b5546'), hexc('#5a3626'), hexc('#9a917c'), hexc('#4a5a68')
HOSE, BOOT, GLOVE = hexc('#3f3b38'), hexc('#3c2c23'), hexc('#6d4a35')
k = .82
UP = 1.16 * 80 + 48 * 1.06 + 8
EAR = V3(17.4, UP + 34.0 * k, 1.)
f = Folk('butcher', leg=1.16, trunk=1.06, broad=1.02, arm=1.12, fat=.90, skull=k, foot=.94,
         extra=[('hang_ear_R', 'head', EAR), ('hang_ear_L', 'head', EAR * [-1, 1, 1]), ('hang_a', 'hips', (18, 107, 2)), ('hang_b', 'hips', (-18, 107, 0))])
w, Y = f.where, f.Y
HEAD = w['head']
yb = Y(93)

trousers(f, lambda a: worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .4, 40), rad=(8.0, 7.6, 7.2, 6.6, 5.8, 5.4), low=36., slack=1.14)
boot(f, BOOT, high=40, wide=1.04, top=1.08, round_=1.1)


def stripes(a):
    c = worn(woven(a['u'], a['v'], SHIRT, 'linen', 40, .8), a)
    return pick((a['u'] / 5.4) % 1 < .30, c * BLUE / SHIRT * .95, c)


sleeve(f, lambda a: leather(a['p'], a['n'], GLOVE * .92, 'leather_old') * np.where(np.abs((a['v'] / 5.2) % 1 - .5) < .07, .55, 1.)[:, None], rad=(5.6, 5.4, 5.3), start=.22, to=.98, cols=8, rows=5, slack=1.05)
sleeve(f, stripes, rad=(6.2, 7.4, 7.6, 7.2, 6.9, 7.2), to=.36, cols=9, rows=7, slack=1.24)


def tunic(a):
    c = worn(woven(a['u'], a['v'], SHIRT * .82, 'linen', 40, .85), a, .4, 64)
    c = pick((a['u'] / 6.2) % 1 < .30, c * BLUE / SHIRT * 1.1, c)
    return pick(np.abs(63 - a['t'] - 2.6) < .45, c * .6, c)


net = body_cloth(f, 'tunic', [[Y(129), 8, 7, 7], [Y(123), 17, 9.5, 10.5], [Y(112), 19, 12, 12.5], [Y(98), 17, 12, 12.5], [Y(91), 16.5, 12, 12.5], [Y(79), 20, 15.5, 16], [62, 24, 19.5, 20.5]],
                 tunic, yb=yb, deep=1.8, seed=5., front=.9, rows=9)


def apron_(a):
    u, v = a['u'], a['v']
    x, y, _ = a['p'].T
    c = OX * photo('leather', u, v, 34) ** 1.05 * (1 + .09 * (rand(np.floor(u / 2.7), np.floor(v / 2.7)) * 2 - 1))[:, None]
    edge = np.minimum(np.minimum(a['s'], 43 - a['s']) * 1.05, (47 - a['t']) * 1.4)
    c = pick(np.abs(edge - 1.9) < .45, pick((v / 2.2) % 1 < .55, hexc('#a5804f'), c * .7), c)
    c = over(c, OX * 1.55, step(.52, .74, noise.fbm(a['p'] + 8, .09, 3)) * .42)                       # rubbed pale
    c = over(c, hexc('#3a1f18'), step(.58, .66, noise.fbm(a['p'] + 31, .10, 4)) * .55)                # and what a butcher's apron looks like
    for i in range(4):
        px, py, r = lerp(-11, 11, rand(i, 9., 1.)), lerp(74, Y(108), rand(i, 9., 2.)), 1.4 + 2. * rand(i, 9., 3.)
        c = over(c, hexc('#4a2119'), np.exp(-((x - px) ** 2 + ((y - py) * .8) ** 2) / r ** 2) * .6)
    return worn(c, a, .3, 62, .34)


an = apron(f, net, [[Y(117), 10], [Y(106), 13.5], [Y(95), 18.5], [Y(82), 22.5], [68, 24.5], [50, 25]], apron_, yb, out=1.8, wave=.5, gap=1.9)
apron_string(f, [an, net], yb, OX * .9, 1.2, off=1.9)

# ------------------------------------------------------------ the fleece
def fleece(a, c=1.):
    e = wool(a, WOOL * c)
    e = pick(rand(np.floor(a['u'] / 1.4), np.floor(a['v'] / .8), 4.) > .988, hexc('#6d5c38'), e)        # bits of straw in it
    return worn(e, dict(a, fold=.5 * a['fold']), light=.32)


def lumpy(P, amp, freq, fade, seed=0.):
    """curls that stand out of a net"""
    c = P.mean(1, keepdims=True)
    o = P - c
    o = o / np.maximum(np.linalg.norm(o, axis=-1, keepdims=True), 1e-6)
    n_ = noise(P + seed, freq) - .35
    return P + o * (n_ * amp * fade)[..., None]


P, Q = around([[Y(118), 16, 10, 10, 93], [Y(108), 20, 12, 13.5, 95], [Y(98), 22.5, 12, 17, 94], [Y(84), 25, 12, 20.5, 92], [78, 27, 12, 22.5, 90]], 72, 48, closed=False)
P = pleats(P, [(0, 0), (.3, .5), (1, 1.5)], 7, 6., False)
t = np.linspace(0, 1, 48)
P = f.fall('cloak', P, False, hold=step(.07, 0, t)[:, None] * np.ones(72), bend=.02, gap=1.8, frames=200)
P = lumpy(P, 3.2, .26, step(0, .15, t)[:, None] * np.ones(72))
f.wear(P, False, 13, 9, lambda a: fleece(a, .92), lambda X: f.w_cloak(X, under=Y(108)), hem='bottom sides', thick=1.2, rag=2.2)

P, Q = around([[Y(133), 9, 8.5, 8.5], [Y(129), 15.5, 11.5, 12.5], [Y(123), 23.5, 15, 16.5], [Y(113), 29, 18, 20], [Y(105), 31.5, 19.5, 22.5], [Y(102), 30.5, 18.8, 21.8]], 96, 40)
P = pleats(P, [(0, 0), (.4, .5), (1, 1.4)], 6, 5.)
t = np.linspace(0, 1, 40)
P = f.fall('mantle', P, True, hold=np.maximum(step(.08, 0, t), .10)[:, None] * np.ones(96), bend=.02, gap=2.0)
P = lumpy(P, 4.2, .24, step(.05, .3, t)[:, None] * np.ones(96), 20.)
f.wear(P, True, 22, 8, fleece, f.w_cape, tight=.9, thick=1.4, rag=2.6)
kerchief(f, lambda a: fleece(a, 1.04), [[Y(134), 11.4, 9.0, 11.0], [Y(131.8), 14.6, 11.6, 13.2], [Y(128.5), 18, 13.8, 15.6], [Y(122.5), 22, 16, 18]], cols=17, rows=5, key='ruff', long_=1.4, dip=4.)

FLEECE = np.array([[-5.0, -10.0, -3, 14, 31.0, 12.0, 1.8], [-12.0, -17.5, -4, 14, 32.6, 12.6, 1.8], [-16.0, -21.0, -7.4, 14, 37.6, 17.6, 1.95], [-11.5, -16.5, -11.6, 15, 43.0, 21.6, 2.0],
                   [-4.0, -6.0, -13.0, 16, 48.0, 23.8, 2.05], [4.5, 5.5, -13.2, 16, 49.0, 24.4, 2.05], [12.5, 17.0, -11.0, 15, 44.0, 22.4, 2.0], [18.5, 25.0, -7, 14, 35.0, 18.0, 1.95],
                   [22.5, 28.5, -1, 13, 26.0, 11.6, 1.9], [25.0, 28.5, 5, 12, 18.5, 5.5, 1.9], [27.0, 27.1, 11.49, 11.5, 11.51, .02, 1.9]])


def curls(P, r):
    o = (P - HEAD) / k
    fade = step(2.0, 3.0, r)[:, None] * step(9.6, 8.6, r)[:, None] * np.ones(P.shape[1])
    q_ = lumpy(P, 6.4, .22, fade, 44.)
    lock = np.exp(-(((o[..., 0] + 1.) / 9.) ** 2 + ((o[..., 2] + 13) / 8.) ** 2)) * (o[..., 1] > 30)          # its forelock
    at_ear = np.exp(-(((o[..., 1] - 32.) / 9.) ** 2 + ((o[..., 2] - 0.) / 11.) ** 2))
    q_ = P + (q_ - P) * (1 - .8 * at_ear)[..., None]
    return q_ + (lock * fade)[..., None] * V3(0, 1.0, -7.0) * k


q = hood(f, fleece, FLEECE, cols=19, rows=13, change=curls, hold=.75, slack=1.0, frames=60)
rim = q.rim
q.paint = lambda a: pick(a['v'] < rim - .4, HIDE * .80 * photo('felt', a['u'], a['v'], 26), pick(np.abs(a['v'] - rim) < .7, fleece(a) * .5, fleece(a, 1.05)))

# the ears: hang, and swing when it chops
bits = []
near_ = q.v[(np.abs(q.v[:, 1] - EAR[1]) < 5) & (np.abs(q.v[:, 2] - EAR[2]) < 6)]
EAR = V3(near_[:, 0].max() + .8, EAR[1], EAR[2])
f.where['hang_ear_R'], f.where['hang_ear_L'] = EAR, EAR * [-1, 1, 1]
v, t_, o = leaf(EAR + V3(-3.4, .8, -.6), V3(1.0, -.50, -.14), V3(.46, .78, -.42), 28., 7.6, cup=.50, curl=-.95, nu=2, nv=5, thick=2.4, tip=.22, shape=[(0, .30), (.25, .74), (.6, 1.), (.88, .66), (1, .12)])
pt = v @ np.eye(3)
bits.append((v, t_, 0, o))


def ear(a):
    q_ = a['q']
    e = HIDE * .72 * photo('felt', q_[:, 0] * 8, q_[:, 1] * 27, 24) * (1.12 - .3 * np.abs(q_[:, 0]))[:, None]
    e = over(e, WOOL, step(.24, .10, q_[:, 1] + .1 * (noise(a['p'], .6) - .5)) * .9)
    inside = (q_[:, 2] < -.5)
    c = pick(inside & (np.abs(q_[:, 0]) < .72) & (q_[:, 1] > .1), hexc('#8b6353') * photo('leather', q_[:, 0] * 6, q_[:, 1] * 20, 20) ** .6 * (1.1 - .4 * np.abs(q_[:, 0]))[:, None], e)
    return c


f.both(made(bits, 56, lambda X: f.weights(len(X), hang_ear_R=1.), ear, crease=60))

# a short tail. It couldn't leave that out
c0 = V3(0, Y(84), 0) + V3(0, 0, girth(np.concatenate([net.reshape(-1, 3)]), Y(84))[2])
prof = [(.05, -9.5), (3.4, -8.2), (5.2, -4.0), (5.0, .5), (3.2, 4.2), (.05, 5.2)]
v, t_, o = spun(prof, 8)
v = v * (1 + .30 * (noise(v + 7, .30) - .4))[:, None]
v[:, 2] += -.03 * v[:, 1] ** 2 * .6
TAIL = c0 + V3(1., -1., 9.8)
f.put(made([(v + TAIL, t_, 0, o)], 40, lambda X: f.weights(len(X), tail=1.), lambda a: fleece(dict(a, u=a['p'][:, 0], v=a['p'][:, 1], fold=np.zeros(len(a['p']))), 1.05), crease=70))

# ------------------------------------------------------------ on the hip: a block with three knives, their handles side by side; and a horn of salt
h0 = hold_point(f, yb, 18, 1)
f.where['hang_a'] = h0
out = unit(V3(h0[0], 0, h0[2]))
R = frame(out)
side = R[:, 0]
c = h0 + out * 2.4 + V3(0, -15, 0)
bits = [(*tube([h0 + (0, 1.4, 0) - side * 2.6, h0 + (0, -5, 0) + out * 1.4 - side * 3.], .6, 4)[:2], 0), (*tube([h0 + (0, 1.4, 0) + side * 2.6, h0 + (0, -5, 0) + out * 1.4 + side * 3.], .6, 4)[:2], 0)]
v, t_, o = lump([(x * (5.4 if y > 0 else 4.0), y, z * 2.1) for x in (-1, 1) for y in (9.5, -11.5) for z in (-1, 1)], R, c)
bits.append((v, t_, 1, o))
for i, (x, h) in enumerate(((-3.4, 7.6), (0, 10.4), (3.3, 6.4))):
    b = c + side * x + V3(0, 9.0, 0)
    v, t_ = tube([b, b + V3(0, h * .5, 0) + side * x * .06, b + V3(0, h, 0) + side * x * .16], [1.15, 1.0, 1.3], 5)
    bits.append((v, t_, 2 + i, v))


def block(a):
    i = a['id']
    c_ = leather(a['p'], a['n'], OX, 'leather_old')
    c_ = pick(np.abs(i - 1) < .3, wood(a['q'], hexc('#7d5c3c'), 'planks', 34) * np.where(np.abs(a['q'][:, 1] + 4.) < .8, .5, 1.)[:, None], c_)
    return pick(i > 1.5, np.array([hexc('#3d2c20'), hexc('#8a7c62'), hexc('#5d3a24')])[np.clip(i - 2, 0, 2).round().astype(int)] * photo('horn', a['p'][:, 0], a['p'][:, 1], 20), c_)


f.put(made(bits, 78, lambda X: f.weights(len(X), hang_a=1.), block, crease=40))
h1 = hold_point(f, yb, -18, -1)
f.where['hang_b'] = h1
out = unit(V3(h1[0], 0, h1[2]))
side = np.cross((0, 1, 0), out)
p0 = h1 + out * 1.6
bits = [(*tube([h1 + (0, 1.4, 0), p0 + (0, -5, 0)], .6, 4)[:2], 0)]
horn_ = [p0 + V3(0, -5, 0) + side * 4.4, p0 + V3(0, -9, 0) + side * 3.4, p0 + V3(0, -14, 0) + side * .6, p0 + V3(0, -17.6, 0) - side * 3.6, p0 + V3(0, -18.6, 0) - side * 6.6]
v, t_ = tube(horn_, [3.7, 3.5, 2.7, 1.5, .7], 8)
bits.append((v, t_, 1, v - p0))
v, t_ = tube([horn_[0] + (V3(0, 1, 0) + side * .25) * 1.6, horn_[0]], [2.6, 3.4], 8)
bits.append((v, t_, 2, v - p0))
f.put(made(bits, 60, lambda X: f.weights(len(X), hang_b=1.), lambda a: pick(a['id'] < .5, leather(a['p'], a['n'], OX), pick(a['id'] > 1.5, wood(a['p'], WOOD * .8), lerp(hexc('#c0b08c'), hexc('#4a3a2a'), step(-10, -18, a['q'][:, 1])[:, None])
      * photo('horn', a['p'][:, 0], a['p'][:, 1], 22))), crease=50))

mitten(f, GLOVE, 'leather_old', size=1.04)
f.save(OUT)
peek(OUT, 'butcher', '/tmp/s/butcher.png', high=106, zoom=.96)

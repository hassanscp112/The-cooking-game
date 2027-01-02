"""From the rainforest, where it never stops dripping: a hat made of one enormous leaf, a cape of more leaves over a hood as dark as the ground there, and on its
back a cane as thick as an arm, in which it carries what must not get wet. The flowers have come along by themselves."""
from far import *

LEAF, DEEP, LIME, BARK, EARTH, BOOT, GLOVE, PINK = hexc('#3f8a3a'), hexc('#22402c'), hexc('#8fb83e'), hexc('#6d5136'), hexc('#7d5f3c'), hexc('#4a3a28'), hexc('#8a6a42'), hexc('#d65a86')
f = Folk('leaf', leg=.96, trunk=.92, broad=.90, arm=1.0, foot=.95, fat=.84, skull=.82)
w, Y = f.where, f.Y

trousers(f, lambda a: pick(((a['v'] + a['u'] * .5) / 4.2) % 1 < .18, EARTH * .5 * np.ones_like(a['p']), worn(woven(a['u'], a['v'], EARTH, 'burlap'), a, .5, 40)), rad=(8., 7.4, 7.0, 6.4, 5.4, 4.8), low=26., start=.15)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], hexc('#b59a68'), 'linen', 40, .8), a), rad=(5.2, 6.0, 5.8, 5.6, 5.4, 5.6), to=.90)
P, Q = around([[Y(129), 8, 7, 7], [Y(123), 15.5, 9, 10], [Y(111), 17, 11.5, 12], [Y(99), 16, 11.5, 12], [Y(90), 15.5, 11.5, 12], [Y(79), 19, 14.5, 15], [58, 22.5, 17, 18]], 112, 60)
P = pleats(P, [(0, 0), (.5, 0), (1, 1.5)], 8, 6.)
t = np.linspace(0, 1, 60)
yb = Y(90)
H = np.maximum(step(.06, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.5) ** 2) * .5)[:, None] * np.ones(112)
net = P = f.fall('tunic', P, True, hold=H, bend=.005, gap=1.2)
f.wear(P, True, 18, 10, lambda a: worn(woven(a['u'], a['v'], hexc('#b59a68'), 'burlap', 40, 1.), a, .5, 58, .36), lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)


def leaves(a, colour, wide, k=1.):
    """leaves side by side, each with its rib and its slanting veins"""
    u, v = a['u'] / wide, a['v']
    i = np.floor(u)
    x = (u - i - .5) * 2
    c = np.asarray(colour) * k * (.82 + .36 * rand(i, 4.))[:, None] * photo('peel', a['u'], v, 40) ** .25
    c = over(c, LIME * k, .35 * step(.5, .9, noise.fbm(a['p'], .09, 3)))
    vein = ((v * .55 - np.abs(x) * wide * .42) / 1.9) % 1 < .16
    c = pick(vein, c * 1.22, c)
    c = pick(np.abs(x) < .09, LIME * 1.05 * k * np.ones_like(c), c)
    return pick(np.abs(x) > .93, c * .42, c)


# three rows of leaves on its shoulders, the longest below
for i, (y0, y1, s0, s1, k, n) in enumerate(((Y(122), Y(84), .96, 1.16, .74, 18), (Y(127), Y(98), .92, 1.1, .90, 16), (Y(131), Y(111), .86, 1.02, 1.06, 14))):
    P, Q = around([[y0 + 4, 9, 8, 8], [y0, 15 * s0 + 2, 10.5, 11.5], [lerp(y0, y1, .5), 22 * s0, 14.5, 15.5], [y1, 25 * s1, 17.5, 18.5]], 96, 36)
    t = np.linspace(0, 1, 36)
    P = f.fall('leaves%d' % i, P, True, hold=np.maximum(step(.1, 0, t), .25)[:, None] * np.ones(96), bend=.02, gap=1.4)
    f.wear(P, True, 28, 5, lambda a, k=k, i=i: leaves(dict(a, u=a['u'] + i * 4.), LEAF, 9.2, k), lambda X: f.w_cape(X, .72), rag=4.5, tight=.5)

dark = lambda a: worn(woven(a['u'], a['v'], DEEP * 1.25, 'moss', 40, .9), a, light=.4)
q = hood(f, dark)
rim = q.rim
q.paint = lambda a: pick(np.abs(a['v'] - rim) < .6, LIME * .8 * np.ones_like(a['p']), dark(a))

# the hat: one leaf, its stalk at the back, its tip over the brow, a little torn
h0 = w['head'] + V3(0, 36, 3) * f.skull
nu, nv = 96, 22
a_ = np.arange(nu) / nu * 2 * np.pi
rows = []
for s in np.linspace(0, 1, nv):
    z = np.cos(a_)                                                            # 1 the back
    r = s * (30 + 2.0 * np.sin(5 * a_ + 1) + 1.4 * np.sin(9 * a_))
    long_ = np.where(z < 0, 1.10 - .10 * np.abs(np.sin(a_)), 1.16)
    x, zz = r * np.sin(a_) * 1.04, r * z * long_
    y = 11 * (1 - s ** 1.35) - 7.5 * s ** 3.0 + 1.5 * s ** 2 * np.sin(7 * a_ + .6) - .05 * np.maximum(-zz, 0) * s + 1.5 * np.exp(-(x / 3.) ** 2) * s
    rows.append(np.stack([x, y, zz], 1) + h0)
P = np.array(rows)[::-1]                                                      # from the edge up to the middle


def hat(a):
    o = a['p'] - h0
    x, z = o[:, 0], o[:, 2]
    c = LEAF * 1.08 * photo('peel', x, z, 50) ** .3 * (.9 + .25 * noise(a['p'], .14))[:, None]
    c = over(c, LIME, .5 * step(.52, .85, noise2.fbm(a['p'], .07, 3)))
    vein = ((z - np.abs(x) * .75) / 6.4) % 1
    c = pick(vein < .13, LIME * 1.1 * np.ones_like(c), pick(vein < .24, c * .72, c))
    c = pick(np.abs(x) < 1.0, hexc('#c3d36a') * np.ones_like(c), c)
    edge = np.hypot(x, z) > 29.5
    return pick(edge, over(c, hexc('#a8893a'), np.full(len(x), .55)), c)


f.wear(P, True, 26, 7, hat, lambda X: f.weights(len(X), head=1.), hem='top', tight=0., lip=.7, lays=False, crease=60.)
P2 = P - V3(0, 1.2, 0)                                                        # its pale underside
q = garment(P2, True, 20, 5, lambda a: leaves(a, LEAF, 400, .62), lambda X: f.weights(len(X), head=1.), dots=.5)
q.t = q.t[:, ::-1]
f.parts.append(q)
v, t_, o = rope([h0 + V3(0, 9, 2), h0 + V3(0, 12.5, 4), h0 + V3(1, 15.5, 8), h0 + V3(3, 16.5, 12)], [2.0, 1.5, 1.2, 1.5], 6)
f.put(made([(v, t_, 0, o)], 30, lambda X: f.weights(len(X), head=1.), lambda a: LIME * .8 * photo('hair', a['q'][:, 0], a['q'][:, 1] * 6, 16), crease=60))

# the thick cane, a vine round it, and its flowers
zb = girth(net, Y(108))[2] + 11.
R = frame((0, 0, 1), unit(V3(-.34, 1, 0)))
c0 = V3(4, Y(106), zb + 2)
prof = [(.01, -36), (6.4, -36)]
for y in (-22, -2, 18):
    prof += [(6.5, y - 1.2), (7.2, y), (6.5, y + 1.2)]
prof += [(6.4, 35), (7.4, 35.3), (7.4, 41), (6.6, 41.6), (.01, 41.8)]
v, t_, o = spun(prof, 12)
bits = [(turned_to(o, R, c0), t_, 0, o)]
g = np.linspace(-34, 40, 40)
vine = [V3(8.0 * np.sin(y * .17), y, 8.0 * np.cos(y * .17)) for y in g]
v, t_, o = rope([R @ p + c0 for p in vine], .9, 4)
bits.append((v, t_, 1, o))
rng = np.random.default_rng(5)
for i, k in enumerate((4, 9, 14, 19, 24, 29, 34)):                            # leaves of the vine
    p = vine[k]
    out = unit(V3(p[0], 0, p[2]))
    tip = unit(out + V3(rng.normal() * .5, .5, rng.normal() * .3))
    side = unit(np.cross(tip, out + V3(0, .3, .1)))
    L_ = 7.5
    pts = np.array([p, p + tip * L_ * .45 + side * 2.4, p + tip * L_ * .45 - side * 2.4, p + tip * L_, p + tip * L_ * .5 + out * .7, p + tip * L_ * .5 - out * .3])
    bits.append((*lump([R @ x + c0 for x in pts])[:2], 2))
for k, size_ in ((11, 1.15), (31, 1.3), (22, .95)):                             # five petals each, one of them a lip
    p = vine[k]
    out = unit(V3(p[0], .35, p[2] + .01))
    F = frame(out)
    c = p + out * 2.
    for j in range(5):
        x = 2 * np.pi * j / 5 + .3
        d_ = V3(np.sin(x), np.cos(x), 0)
        s_ = V3(np.cos(x), -np.sin(x), 0)
        pts = np.array([d_ * .6, d_ * 3.0 + s_ * 1.5 + (0, 0, .8), d_ * 3.0 - s_ * 1.5 + (0, 0, .8), d_ * 5.0 + (0, 0, 1.6), d_ * 3. + (0, 0, 0), d_ * 1.5 + (0, 0, 1.)]) * size_
        bits.append((*lump([R @ (F @ x_ + c) + c0 for x_ in pts])[:2], 3 + (j == 2)))
bits = [(x[0], x[1], x[2], x[3] if len(x) > 3 else x[0]) for x in bits]


def cane(a):
    q, i = a['q'], a['id']
    c = hexc('#a9a05a') * photo('bark', np.arctan2(q[:, 0], q[:, 2]) * 7, q[:, 1], 40) ** .35
    for y in (-22, -2, 18):
        c = pick(np.abs(q[:, 1] - y) < 1.3, c * .6, c)
    c = pick(q[:, 1] > 35, BARK * photo('planks', q[:, 0] + q[:, 2], q[:, 1], 30), c)
    c = pick(np.abs(i - 1) < .3, hexc('#5f7d34') * np.ones_like(c), c)
    c = pick(np.abs(i - 2) < .3, LEAF * 1.1 * (.8 + .4 * noise(a['p'], .4))[:, None], c)
    c = pick(np.abs(i - 3) < .3, hexc('#efe3b0') * np.ones_like(c), c)
    return pick(np.abs(i - 4) < .3, PINK * np.ones_like(c), c)


f.put(made(bits, 160, lambda X: f.weights(len(X), chest=.9, spine=.1), cane, crease=40))
strap(f, [(-9, Y(126), 14), (-10, Y(128), 3), (-6, Y(120), -15), (3, Y(108), -17), (13, Y(97), -13), (19, Y(92), 0), (12, Y(92), 17)], 1.3, hexc('#5f7d34'), n=30)
E_ = belt(f, net, yb, 4.6, BARK * .9)
rx, rf, rb = girth(net, yb)
bag(f, V3(-rx * .80, yb - 7.5, -rf * .98), (-.6, 0, -1), (5.0, 6.0, 2.6), hexc('#8a6a42'), LEAF, lambda X: f.weights(len(X), hips=.8, thigh_L=.2))
boot(f, BOOT, high=28)
mitten(f, GLOVE)
f.save(OUT)
peek(OUT, 'leaf', '/tmp/s/leaf.png')

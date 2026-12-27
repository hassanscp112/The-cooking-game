"""The grocer: stands in the shop from morning till evening with a potato sack over its head, against the draught, and so long that the vegetables
took root in it. It waters them when nobody buys. Sack, green apron, striped socks, clogs.
    python3 village/grocer.py ../../game/assets/travelers/"""
from people import *

SACK, CANVAS, TUNIC, SHIRT = hexc('#a08a62'), hexc('#5f6e45'), hexc('#6e4a34'), hexc('#a59a7c')
HOSE, SOIL, GLOVE = hexc('#4d4336'), hexc('#3a281b'), hexc('#7d6242')
k = .80
UP = 1.08 * 80 + 48 + 8
f = Folk('grocer', leg=1.08, trunk=1.0, broad=.92, arm=1.05, fat=.84, skull=k,
         extra=[('tip', 'head', (0, UP + 45 * k, 4)), ('hang_a', 'hips', (17.5, 99, -2)), ('hang_b', 'hips', (-17.5, 99, 3))])
w, Y = f.where, f.Y
HEAD = w['head']
yb = Y(93)

trousers(f, lambda a: worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .45, 40), rad=(7.8, 7.6, 7.4, 7.2, 7.4, 8.0), low=27., slack=1.2, rows=7)
sock(f, hexc('#8d8266'), low=8., high=30., stripe=hexc('#6d3f30'))
clog(f, m=8)

# the shirt's sleeves end in a roll above the elbow; below them wool, down to the gloves
sleeve(f, lambda a: worn(woven(a['u'], a['v'], hexc('#6b6a4c'), 'wool', 40, .9), a), rad=(5.6, 5.0, 5.0), start=-.12, to=.92, cols=8, rows=6)
sleeve(f, lambda a: pick((a['u'] / 5.0) % 1 < .16, worn(woven(a['u'], a['v'], SHIRT, 'linen', 40, .8), a) * [.74, .62, .50], worn(woven(a['u'], a['v'], SHIRT, 'linen', 40, .8), a)),
       rad=(6.0, 7.0, 7.2, 6.8, 6.6, 6.9), to=.22, cols=9, rows=7, slack=1.08)


def tunic(a):
    c = worn(woven(a['u'], a['v'], TUNIC, 'wool', 40, .95), a, .4, 60)
    return pick(np.abs(63 - a['t'] - 2.6) < .45, c * .6, c)


net = body_cloth(f, 'tunic', [[Y(129), 8, 7, 7], [Y(123), 16.5, 9, 10], [Y(112), 18, 11.5, 12], [Y(98), 16.5, 11.5, 12], [Y(91), 16, 11.5, 12], [Y(79), 19.5, 15, 15.5], [59, 23.5, 19, 20]],
                 tunic, yb=yb, deep=1.9, seed=3., front=.85, rows=8, cols=17)
yp = 84.


def apron_(a):
    u, v = a['u'], a['v']
    x, y, _ = a['p'].T
    c = woven(u, v, CANVAS, 'linen', 40, 1.)
    c = pick((a['s'] < 1.7) | (a['s'] > 41.3) | (a['t'] > 45.3), c * .74, c)
    pock = (np.abs(x) < 11.5) & (y < yp + .010 * x * x) & (y > yp - 15)                      # one wide pocket, sagging, nothing in its middle
    rim = pock & ((np.abs(x) > 10.5) | (y < yp - 14))
    c = pick(rim, c * .58, pick(pock, c * .84, c))
    c = pick(pock & (y > yp - 2.2 + .010 * x * x), CANVAS * 1.32 * photo('linen', u, v, 40), c)
    c = pick((np.abs(y - yp - .010 * x * x) < .6) & (np.abs(x) < 11.5), c * .45, c)
    c = over(c, hexc('#8c8a68'), step(.56, .78, noise.fbm(a['p'] + 70, .06, 3)) * .30)          # bleached by the sun
    for i in range(7):                                                                    # earth wiped off
        px, py, r = lerp(-13, 13, rand(i, 4., 1.)), lerp(60, Y(104), rand(i, 4., 2.)), 1.6 + 1.8 * rand(i, 4., 3.)
        c = over(c, SOIL * 1.1, np.exp(-((x - px) ** 2 + ((y - py) * .7) ** 2) / r ** 2) * .6)
    c = over(c, SOIL, step(66, 54, y + 8 * (noise(a['p'], .2) - .5)) * .5)
    return worn(c, a, .2, 60, .28)


an = apron(f, net, [[Y(115), 9.5], [Y(105), 12.5], [Y(95), 17], [Y(82), 20.5], [68, 22.5], [52, 23]], apron_, yb)
apron_string(f, [an, net], yb, CANVAS * .82)
for s in (-1, 1):                                                                         # over the shoulders and under the sack
    straps(f, [V3(s * 8.4, Y(114), -13), V3(s * 9.6, Y(122), -10), V3(s * 9.8, Y(127), 0), V3(s * 8.8, Y(121), 11)], 1.6, CANVAS * .82, n=9)

# ------------------------------------------------------------ the sack: what hangs over the shoulders is its lower end
def sack(a, c=1.):
    e = woven(a['u'], a['v'], SACK * c, 'burlap', 30, 1.25, .10)
    e = over(e, SOIL * 1.6, step(.55, .78, noise.fbm(a['p'] + 5, .07, 3)) * .32)
    return worn(e, a, light=.36)


def mantle(a):
    c = sack(a, .96)
    x, y, z = a['p'].T
    d = 39 - a['t']
    c = pick(stitches(a['u'], a['v'], a['v'].max() - 3.2, 2.6, .5), hexc('#5a4326'), c)
    px, py = x / .84, (y - Y(111.8)) / .84                                                        # on the back what was in it: a turnip, printed on
    body_ = (px / 5.4) ** 2 + ((py + .6 * np.abs(px) * (py < 0) * .0) / 4.4) ** 2 < 1
    root = (np.abs(px - .4) < np.clip(1.6 + (py + 4.2) * .45, 0, 2.4)) & (py < -3.2) & (py > -8.4)
    leaves = np.zeros(len(x), bool)
    for q in (-.62, -.05, .52):
        e = np.stack([px * np.cos(q) + (py - 3.6) * np.sin(q), -px * np.sin(q) + (py - 3.6) * np.cos(q)], 1)
        leaves |= ((e[:, 0] / 1.5) ** 2 + ((e[:, 1] - 4.4) / 4.0) ** 2 < 1)
    ink = (body_ | root | leaves) & (z > 0)
    return pick(ink, c * [.44, .40, .46], c)


P, Q = around([[Y(133), 8.5, 8, 8], [Y(128), 14.5, 10.5, 11.5], [Y(122), 21.5, 13.5, 15], [Y(112), 26.5, 16, 18.5], [Y(102), 29, 17.5, 21]], 96, 40)
P = pleats(P, [(0, 0), (.4, .4), (1, 1.6)], 7, 5.)
t = np.linspace(0, 1, 40)
P = f.fall('mantle', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.006, gap=1.7)
f.wear(P, True, 17, 6, mantle, f.w_cape, tight=.9, rag=2.4)

spots_ = lambda u, v: ((((u + 1.9 * (np.floor(v / 3.4) % 2)) % 3.8) - 1.9) ** 2 + ((v % 3.4) - 1.7) ** 2) < .75
kerchief(f, lambda a: pick(spots_(a['u'], a['v']), hexc('#c2ab70'), worn(woven(a['u'], a['v'], hexc('#8a5a2c'), 'linen', 40, .9), a, light=.42)), cols=14, rows=6, dip=3.)

T = [[14.5, -5, 10, 17, 17, 11.8, 1.8], [14.5, -13, 10, 18, 18.6, 12.6, 1.8], [14.5, -17.8, 11, 21, 22, 15.4, 1.8], [14.5, -14, 12, 23.5, 25, 17.4, 1.85], [15, -5, 18, 25.5, 28, 18.8, 1.9],
     [18, 2, 36, 25.5, 27, 19.2, 1.95], [30, 5, 62, 22, 20, 20.0, 2.1], [38, 5, 86, 19.8, 19.8, 20.2, 2.2], [44.5, 5, 90, 20.6, 20.6, 20.8, 2.2], [48.5, 5, 90, 23.0, 23.0, 23.0, 2.2], [51.5, 5, 90, 22.4, 22.4, 22.4, 2.2],
     [51.8, 5, 90, 19.6, 19.6, 19.6, 2.2], [48.4, 5, 90, 18.2, 18.2, 18.2, 2.2], [48.0, 5, 90, 9, 9, 9, 2.], [49, 5, 90, .1, .1, .1, 2]]


def bulge(P, r):
    """a sack full of something: no side like the other"""
    a = np.arange(P.shape[1]) / P.shape[1] * 2 * np.pi
    c = P.mean(1, keepdims=True)
    m = step(4.5, 7, r)[:, None] * step(12.6, 11, r)[:, None]
    q = m * (.055 * np.sin(3 * a + 1.) + .035 * np.sin(5 * a + 2.4 + .6 * r[:, None]) + .02 * np.sin(9 * a))
    o = c + (P - c) * (1 + q)[..., None]
    o[..., 1] += (step(7.5, 9.5, r) * step(12.2, 11, r))[:, None] * (1.1 * np.sin(2 * a + .7) + .8 * np.sin(5 * a))
    return o


q = hood(f, None, T, cols=16, rows=12, horn=True, change=bulge, hold=lambda r: np.interp(r, [3, 5, 6.5, 8, 14], [.22, .3, .6, .9, .98]), slack=1.03, frames=90)
rr = horn_net(f, T)[1]
rim = q.rim


def skin(a):
    v, at_ = a['v'], np.interp(a['t'], np.arange(len(rr)), rr)
    c = sack(a)
    c = pick(np.abs(v - rim) < .5, c * .6, c)
    c = pick(stitches(a['u'], v, rim - 1.5, 2.4, .5), hexc('#5a4326'), c)
    c = pick(np.abs(at_ - 8.4) < .16, c * .55, c)                                          # rolled down
    c = over(c, SOIL * 1.2, step(9.6, 10.6, at_) * step(.35, .6, noise(a['p'], .5)) * .7)
    dirt = SOIL * (.62 + .75 * noise.fbm(a['p'], .55, 2))[:, None] * photo('moss', a['p'][:, 0], a['p'][:, 2], 16) ** .5
    dirt = pick(noise(a['p'] + 3, 1.3) > .80, hexc('#6f5a42'), dirt)
    return pick(at_ > 11.7, dirt, c)


q.paint = skin

# ------------------------------------------------------------ what grows in it. Places in the measure of the head, from its joint
at = lambda x, y, z: HEAD + V3(x, y, z) * k
CAB, LET, LEEK, RED, ORANGE, PALE = hexc('#8f9f62'), hexc('#5e7a38'), hexc('#4f7048'), hexc('#8f3340'), hexc('#b5601f'), hexc('#b5b58c')
bits, late = [], []
c0 = at(-8.0, 58.5, 6.5)                                                                  # a cabbage, the biggest
v, t_, o = spun([(.05, -9.), (6.8, -7.4), (10.6, -1.6), (10.0, 3.8), (6.0, 8.0), (.05, 9.6)], 9)
bits.append((v + c0, t_, 0, o))
for i in range(5):
    a = i / 5 * 2 * np.pi + .35
    d = V3(np.sin(a), 0, np.cos(a))
    base = c0 + d * 5.4 + V3(0, -9.2, 0)
    v, t_, o = leaf(base, d * .86 + V3(0, .58, 0), V3(0, 1, 0) - d * .7, 19.5 + 3. * rand(i, 1.), 10.6, cup=.30, curl=.80 if i % 2 else .42, nv=3, wavy=.9, seed=i, tip=.40)
    bits.append((v, t_, 1, o))
c1 = at(12.0, 49.5, 9.0)                                                                  # a head of lettuce
for i in range(8):
    a = i * 2.4 + .3
    d = V3(np.sin(a), 0, np.cos(a))
    h = i / 8
    v, t_, o = leaf(c1 + d * 1.2, d * lerp(1.0, .35, h) + V3(0, lerp(.52, 1.1, h), 0), V3(0, 1, 0) - d * h, lerp(15., 12., h), lerp(7.2, 5.6, h), cup=.2, curl=lerp(-.75, -.2, h), nv=2, wavy=1.5, seed=i * 2.1, tip=.62)
    bits.append((v, t_, 2, o))
for x, z, r, h in ((2.6, -9.0, 3.6, 7.0), (11.0, -7.0, 3.1, 5.2)):                         # two carrots that look out of the earth
    b = at(x, 48., z)
    v, t_, o = spun([(r * .9, -1.), (r, h * .55), (r * .80, h * .9), (r * .3, h), (.05, h * .96)], 7)
    bits.append((v + b, t_, 3, o))
    for i in range(3):
        a = i * 2.1 + x
        d = V3(np.sin(a), 0, np.cos(a))
        v, t_, o = leaf(b + (0, h * .9, 0), d * .42 + V3(0, 1, 0), V3(0, .4, 0) - d, 17 + 5 * rand(i, x), 3.6, cup=.1, curl=-.8, nv=3, tip=.2, shape=[(0, .2), (.3, .35), (.6, 1.), (.85, .8), (1, .2)])
        late.append((v, t_, 4, o))
b = at(-6.6, 48., -9.5)                                                                    # a leek, white below, its leaves in a fan
for x, z, s in ((0, 0, 1.15), (15.5, 11.5, .95)):
    p0 = b + V3(x, 0, z)
    v, t_, o = spun([(2.2 * s, -1.), (2.1 * s, 9. * s), (2.5 * s, 13. * s), (.05, 13.4 * s)], 7)
    late.append((v + p0, t_, 5, o))
    for i, (sd, tl) in enumerate(((-1, .62), (1, .56), (-1, .26), (1, .16))):
        v, t_, o = leaf(p0 + V3(0, (8.5 + 1.3 * i) * s, 0), V3(sd * tl, 1, .12 * (i - 1.5)), V3(-sd, .5, .1), (29 - 2.5 * i) * s, 2.9 * s, cup=.5, curl=-(1.2 if i < 2 else .5), nv=3, tip=.12,
                        shape=[(0, .9), (.3, 1.), (.7, .8), (1, .1)])
        late.append((v, t_, 6, o))
b = at(-15.5, 48.8, -4.5)                                                                  # a radish
v, t_, o = spun([(1.8, -1.), (3.6, 1.4), (2.9, 4.0), (.7, 5.0), (.05, 5.0)], 7)
bits.append((v + b, t_, 7, o))
for i, a in enumerate((.6, 2.7, 4.6)):
    d = V3(np.sin(a), 0, np.cos(a))
    v, t_, o = leaf(b + (0, 4.4, 0), d * .8 + V3(0, 1, 0), V3(0, .6, 0) - d, 10., 3.2, cup=.2, curl=-.8, nv=2, tip=.5)
    bits.append((v, t_, 2, o))


def green(a):
    i, p = a['id'], a['q']
    near = lambda j: np.abs(i - j) < .3
    up = np.clip(p[:, 1], 0, 1)
    c = CAB * 1.08 * photo('leather', p[:, 0], p[:, 1], 24) ** .4
    an = np.arctan2(p[:, 0], p[:, 2])
    c = pick(near(0) & (np.abs(np.sin(an * 2.5 + p[:, 1] * .16)) < .13), CAB * 1.34, c)      # the ribs of the leaf that closes it
    l = veins(p, CAB * .92, hexc('#b9bd92'), 4.5, .84)
    l = over(l, hexc('#5c7550'), step(.55, 1., up) * .45)
    c = pick(near(1), l, c)
    l = veins(p, LET, hexc('#8d9a5c'), 4., .82)
    l = over(l, hexc('#6a3b34'), step(.72, 1., up + .22 * np.abs(p[:, 0])) * .62)
    c = pick(near(2), l, c)
    c = pick(near(3), ORANGE * (1 - .26 * ((p[:, 1] * .8 + noise(a['p'], .5)) % 1 < .25))[:, None], c)
    c = pick(near(4), hexc('#58763c') * (.72 + .55 * (((p[:, 1] * 7 + np.abs(p[:, 0])) % 1) < .55))[:, None], c)
    c = pick(near(5), lerp(PALE, LEEK * 1.25, step(3, 11, p[:, 1])[:, None]) * (1 - .12 * (np.sin(an * 7) > .4))[:, None], c)
    c = pick(near(6), LEEK * (1.02 - .22 * ((p[:, 0] * 2.2) % 1 < .3))[:, None] * lerp(1.18, .80, up[:, None]), c)
    c = pick(near(7), RED * (1 + .3 * step(2., -1., p[:, 1]))[:, None], c)
    return c * (.86 + .28 * noise(a['p'], .45))[:, None]


f.put(made(bits, 150, lambda X: f.weights(len(X), head=1.), green, crease=50))


def loose(X):
    m = step(48 * k, 62 * k, X[:, 1] - HEAD[1])
    return f.weights(len(X), head=1 - m, tip=m)


f.put(made(late, 128, loose, green, crease=50))

# ------------------------------------------------------------ on the apron's string: a bunch of radishes, and a small hand shovel
h0 = hold_point(f, yb, 17.5, -4)
f.where['hang_a'] = h0
bits = [(*tube([h0 + (0, 1.6, 0), h0 + (.4, -3, 0), h0 + (.8, -6, 0)], .55, 4)[:2], 0)]
for i, (dx, dy, dz, r) in enumerate(((-2.2, -14.5, -1.6, 2.7), (2.0, -16.0, -.6, 2.9), (.4, -19.0, -.4, 2.6))):
    c = h0 + V3(1.6 + dx, dy, dz)
    v, t_, _ = spun([(.05, -r * 1.9), (r * .8, -r * .7), (r, .1 * r), (r * .6, .85 * r), (.05, r)], 6, c)
    bits.append((v, t_, 1))
    v, t_, _ = leaf(c + (0, r * .8, 0), h0 + (.8, -4, 0) - c, V3(1, 0, .3 * i), 9.5, 2.2, cup=.2, curl=.2, nv=1, tip=.7)
    bits.append((v, t_, 2))
f.put(made(bits, 72, lambda X: f.weights(len(X), hang_a=1.), lambda a: pick(a['id'] < .5, STRING * np.ones((len(a['p']), 3)), pick(a['id'] > 1.5, LET * photo('moss', a['p'][:, 0], a['p'][:, 1], 14),
      over(RED * 1.1 * np.ones((len(a['p']), 3)), PALE, step(-.55, -.9, a['n'][:, 1]) * .8))), crease=46))
h1 = hold_point(f, yb, -17.5, 2)
f.where['hang_b'] = h1
out = unit(V3(h1[0], 0, h1[2]))
R = frame(out)
bits = [(*tube([h1 + (0, 1.6, 0), h1 + (0, -3.5, 0) + out * .6], .55, 4)[:2], 0)]
v, t_, _ = spun([(.05, -11.5), (1.5, -11.), (1.5, -5.), (1.8, -3.2), (1.0, -2.2), (.05, -2.)], 7, h1 + out * 1.2)
bits.append((v, t_, 1))
E_ = [(-3.2, -14.2), (3.2, -14.2), (3.9, -19), (2.6, -25), (0, -28.5), (-2.6, -25), (-3.9, -19)]
v, t_, _ = lump([(x, y, z + .018 * x * x * 3) for x, y in E_ for z in (0, .7)], R, h1 + out * 1.0)
bits.append((v, t_, 2))
bits.append((*tube([h1 + (0, -10.5, 0) + out * 1.2, h1 + (0, -15.5, 0) + out * 1.6], [.8, .9], 5)[:2], 2))
f.put(made(bits, 64, lambda X: f.weights(len(X), hang_b=1.), lambda a: pick(a['id'] < .5, STRING * np.ones((len(a['p']), 3)), pick(a['id'] > 1.5, over(iron(a['p'], a['n'], IRON), SOIL * 1.4, step(h1[1] - 19, h1[1] - 25, a['p'][:, 1]) * .7),
      wood(a['p'], WOOD))), crease=40))

mitten(f, GLOVE, cuff=hexc('#8f8257'))
f.save(OUT)
peek(OUT, 'grocer', '/tmp/s/grocer.png', high=108, zoom=.94)

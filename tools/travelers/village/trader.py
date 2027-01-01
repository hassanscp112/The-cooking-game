"""The trader: pulls a loaded handcart to the shops every morning. The goods may get wet, it doesn't: it wears the cover of its own cart. A kettle
swings at the back end of the cover. One boot and one clog, the other two wore out on the way.
    python3 village/trader.py ../../game/assets/travelers/"""
from people import *

OAT, INDIGO, COAT, SHIRT = hexc('#b3a27a'), hexc('#3a4a5a'), hexc('#6f5230'), hexc('#8f8a72')
HOSE, SCARF, PAD, BOOT, GLOVE = hexc('#45413a'), hexc('#6d3a35'), hexc('#5b3c25'), hexc('#4a3626'), hexc('#7a5f3e')
k = .80
f = Folk('trader', leg=1.10, trunk=1.02, broad=.92, arm=1.10, fat=.82, skull=k, foot=1.0,
         extra=[('hang_a', 'head', (0, 180, 30)), ('hang_b', 'hips', (17, 104, 0))])
w, Y = f.where, f.Y
HEAD = w['head']
yb = Y(93)

# ------------------------------------------------------------ legs: a high boot on the right, a clog and a sock that has slipped down on the left
trousers(f, lambda a: worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .5, 44), rad=(7.8, 7.5, 7.0, 6.4, 5.8, 5.6), low=33., slack=1.16)
both = f.both
f.both = lambda q, paint=None: f.put(q)
boot(f, BOOT, high=40, top=1.12, round_=1.1)


def left(q, paint=None):
    o = f.mirror(q)
    del o.like                                                                                # it has no twin whose picture it could use
    return o


f.both = left
sock(f, hexc('#9a8a62'), low=8., high=43., r=(7.4, 6.2, 5.5, 5.0), stripe=hexc('#4b5f6d'))
clog(f, m=8)
f.both = both

# ------------------------------------------------------------ shirt and coat
linen = lambda a: worn(woven(a['u'], a['v'], SHIRT, 'linen', 40, .8), a)
sleeve(f, lambda a: pick((a['v'] / 2.6) % 1 < .30, worn(woven(a['u'], a['v'], SCARF, 'wool', 40, .9), a) * .8, worn(woven(a['u'], a['v'], SCARF, 'wool', 40, .9), a)), rad=(5.4, 5.0, 5.2), start=.40, to=.94, cols=8, rows=5)
sleeve(f, linen, rad=(6.1, 7.2, 7.3, 6.9, 6.6, 7.0), to=.42, cols=9, rows=7, slack=1.22)


def coat(a):
    """no sleeves, two deep pockets, patched where the cart rubs"""
    x, y, z = a['p'].T
    c = worn(woven(a['u'], a['v'], COAT, 'herringbone', 34, .95), a, .55, 62, .34)
    c = pick(np.abs(a['t'] - 63 + 2.8) < .5, c * .6, c)
    for s in (-1, 1):
        px, py = x - s * 11.5, y - Y(74) - .03 * (x - s * 11.5)
        pock = (np.abs(px) < 6.4) & (py < 0) & (py > -14) & (z < 0)
        edge = pock & ((np.abs(px) > 5.6) | (py < -13.2))
        c = pick(pock, c * .88, c)
        c = pick(edge, c * .6, c)
        flap = (np.abs(px) < 7.0) & (py < 1.4) & (py > -3.6 + .03 * px * px) & (z < 0)
        c = pick(flap, c * 1.16, c)
        c = pick(flap & (py < -2.9 + .03 * px * px), c * .5, c)
    for x0, y0, r, col in ((9.5, Y(67), 5.2, INDIGO * 1.15), (-7.5, Y(102), 4.2, hexc('#6a5a3a'))):       # on the back: two patches, no two alike
        d = np.hypot((x - x0) * (1 + .1 * np.sin(y)), y - y0)
        m = (d < r) & (z > 0)
        c = pick(m, worn(woven(a['u'] + 9, a['v'], np.asarray(col), 'linen', 30, 1.), a), c)
        c = pick(m & (d > r - .9) & (((np.arctan2(x - x0, y - y0) * r) / 1.3) % 1 < .5), hexc('#b8a274'), c)
    return c


net = body_cloth(f, 'coat', [[Y(129), 8, 7, 7], [Y(123), 17, 9.5, 10.5], [Y(112), 18.5, 11.8, 12.3], [Y(100), 17, 11.6, 12.2], [Y(93), 16.4, 11.6, 12.2], [Y(80), 20, 15, 16], [52, 25, 20, 22]],
                 coat, yb=yb, deep=2.1, n=9, seed=5., rows=10)
belt(f, net, yb, 5.0, hexc('#46301f'))

# a short leather cape, like carters wear it, rubbed pale where the rope lies when it goes uphill
def cape(a):
    u, v, p = a['u'], a['v'], a['p']
    L = v.max()
    c = PAD * photo('leather', u, v, 34) ** .9
    c = pick(stitches(u, v, L - 2.6, 2.4, .5), hexc('#9a8050'), c)
    rub = np.exp(-((v - L * .46 - 1.6 * np.sin(u * .09)) / 2.2) ** 2)
    c = over(c, c * 1.7, rub * step(.30, .60, noise.fbm(p + 4, .14, 3)) * .7)
    return worn(c, a, light=.36)


P, Q = around([[Y(133), 8.5, 8, 8], [Y(128), 14.5, 10.5, 11.5], [Y(122), 21.0, 13.2, 15], [Y(114), 25, 15.4, 17.6], [Y(108), 26.5, 16.4, 19]], 96, 40)
P = pleats(P, [(0, 0), (.4, .2), (1, .9)], 5, 2.)
t = np.linspace(0, 1, 40)
P = f.fall('cape', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.02, gap=1.7)
f.wear(P, True, 17, 6, cape, f.w_cape, hem='bottom', tight=.8)
kerchief(f, lambda a: pick((a['v'] / 3.4) % 1 < .24, SCARF * .7 * photo('wool', a['u'], a['v'], 34), worn(woven(a['u'], a['v'], SCARF, 'wool', 40), a, light=.42)),
         [[Y(138), 10.8, 10.0, 10.8], [Y(135), 13.6, 12.2, 13.0], [Y(131), 16.8, 14.0, 15.0], [Y(124), 20, 15.4, 17.2]], cols=17, rows=7, long_=1.6, dip=4.)

# ------------------------------------------------------------ the cover of its cart: canvas over four hoops, higher at both ends, like on every wagon that goes far
T = [[14.5, -4, 8, 17, 17, 11.6, 1.9], [14.5, -11.5, 8, 18, 18.4, 12.4, 1.9], [14.5, -15.5, 10, 21, 21.4, 15.2, 1.95],
     [15, -17.6, 13, 22.4, 26.5, 18.8, 2.1], [15, -20.5, 15, 23.4, 33.0, 21.8, 2.3], [15, -17.0, 14, 23.6, 33.0, 22.4, 2.35],
     [15, -10.5, 9, 23.0, 28.6, 20.6, 2.3], [15, -3.5, 4, 23.2, 29.4, 21.9, 2.35], [15, 4.0, 0, 21.6, 26.2, 20.0, 2.3], [15, 11.5, -5, 20.8, 28.8, 21.5, 2.35],
     [15, 19.0, -10, 18.6, 27.4, 19.8, 2.3], [15, 27.0, -15, 17.6, 33.0, 21.8, 2.3], [15, 29.8, -16, 17.0, 32.6, 21.0, 2.3],
     [15, 28.0, -15, 14.4, 28.4, 17.6, 2.2], [15, 22.5, -9, 9.0, 17., 10.5, 2.1], [15, 21.5, -8, .1, .1, .1, 2]]
HOOPS = (4.6, 7., 9., 11.4)


def box_(P, r):
    """it stands on its lower edge like on a wagon: the sides go straight down and the bottom is flat"""
    m = step(3.0, 4.2, r) * step(14.6, 13.4, r)
    o = P.copy()
    for j in range(len(P)):
        if m[j] > 0:
            c = -np.cos(np.arange(P.shape[1]) / P.shape[1] * 2 * np.pi)
            x = np.abs(P[j, :, 0]).max() * np.sign(P[j, :, 0]) * (1 - np.abs(np.minimum(c, 0)) ** 4.2) ** (1 / 4.2)
            y = P[j, :, 1] + np.maximum(0, -c - .80) * 9 * k
            o[j, :, 0] = np.where(c < 0, lerp(P[j, :, 0], x, m[j]), P[j, :, 0])
            o[j, :, 1] = lerp(P[j, :, 1], y, m[j])
    return o


q = hood(f, None, T, cols=18, rows=17, horn=True, drape=False, change=box_)
rr = horn_net(f, T)[1]
rim = q.rim


def canvas(a):
    u, v = a['u'], a['v']
    r = np.interp(a['t'], np.arange(len(rr)), rr)
    x, y, z = (a['p'] - HEAD).T / k
    dark = (r > 3.4) & (r < 5.9) | (r > 8) & (r < 10.) | (r > 12.6)                            # broad stripes across, as on a market stall. They never meet anything
    c = pick(dark, INDIGO * photo('linen', u, v, 34) ** 1.1, OAT * photo('linen', u, v, 34) ** 1.1)
    c = c * (.93 + .14 * noise.fbm(a['p'], .12, 2))[:, None]
    for h in HOOPS:                                                                             # the hoops show through: light on the ridge, dirt on both sides of it
        c = over(c, c * 1.28, np.exp(-((r - h) / .16) ** 2) * .8)
    sag = np.exp(-((r - 6.1) / .4) ** 2) + np.exp(-((r - 8) / .4) ** 2) + np.exp(-((r - 10.1) / .4) ** 2)
    c = over(c, c * .66, sag * .7)
    run = step(.50, .74, noise(np.stack([v * .55, y * .05, v * 0], 1), .5))                          # rain has run down it
    c = over(c, c * [.66, .64, .58], run * step(36, 8, y) * .7)
    c = over(c, hexc('#4b4a2e') * photo('moss', a['p'][:, 2], a['p'][:, 1], 20), step(.56, .70, noise.fbm(a['p'] + 21, .10, 3) - .10 * step(2, 22, y)) * .6)
    pucker = (r < 4.) & (r > 2.5)                                                              # gathered towards the face
    c = pick(pucker, c * (.80 + .32 * np.abs(((u / 4.1) % 1) - .5) * 2)[:, None], c)
    c = pick(np.abs(v - rim) < .5, c * .6, c)
    m = (np.abs(z - 14.5 - .1 * (y - 20)) < 4.8) & (np.abs(y - 21 + .15 * (z - 14)) < 5.2) & (x > 0) & (r > 5)       # mended on its right side
    e = m & ((np.abs(z - 14.5 - .1 * (y - 20)) > 3.9) | (np.abs(y - 21 + .15 * (z - 14)) > 4.3))
    c = pick(m, hexc('#7f5a34') * photo('burlap', z, y, 22), c)
    c = pick(e & (((z + y) / 1.7) % 1 < .5), hexc('#c0ad80'), c)
    return worn(c, a, light=.34)


q.paint = canvas

# ------------------------------------------------------------ the kettle, black from many fires, under the last hoop
at = lambda x, y, z: HEAD + V3(x, y, z) * k
h = at(0, 15 + 31.0 * .97 - 5, 29.8 + 31.0 * np.sin(np.radians(16)) + 2.2)
w['hang_a'] = h
c = h + V3(0, -13.2, 0)
v, t_, _ = spun([(.05, -4.6), (4.0, -4.4), (5.4, -2.2), (5.2, .8), (3.6, 3.0), (2.6, 3.3), (2.7, 3.9), (1.2, 4.7), (.8, 5.2), (.9, 6.0), (.05, 6.4)], 9)
bits = [(v + c, t_, 0)]
bits.append((*tube([c + (4.4, -1.6, 0), c + (7.0, .2, 0), c + (7.9, 3.0, 0), c + (9.0, 3.8, 0)], [1.5, 1.0, .75, .7], 5)[:2], 0))
e = np.linspace(-1, 1, 7)
bits.append((*tube([c + (4.6 * np.sin(x * 1.45), 2.0 + 7.4 * np.cos(x * 1.35) - 1.4, 0) for x in e], .5, 4)[:2], 1))
bits.append((*tube([h + (0, 1.4, -1.), h + (0, -2.6, 0), h + (0, -5.4, 0)], .5, 4)[:2], 2))


def sooty(a):
    d = a['p'] - c
    e = smithed(a['p'], a['n'], COPPER * .95, 'rust', 22, .6)
    e = over(e, hexc('#1f1a17'), step(1.5, -2.5, d[:, 1] + 3 * (noise(a['p'], .4) - .5)) * .85)
    return pick(a['id'] > 1.5, STRING * np.ones_like(e), pick(a['id'] > .5, smithed(a['p'], a['n'], hexc('#55504a')), e))


f.put(made(bits, 84, lambda X: f.weights(len(X), hang_a=1.), sooty, crease=46))

# ------------------------------------------------------------ on the belt a purse, tied shut, and heavier every morning
h = hold_point(f, yb, 16.5, -6)
w['hang_b'] = h
out = unit(V3(h[0], 0, h[2]))
c = h + V3(0, -8.6, 0) + out * 3.0
v, t_, own = spun([(.05, -5.6), (3.4, -5.0), (4.9, -2.4), (4.2, 1.2), (1.7, 3.6), (1.5, 4.3), (3.0, 6.0), (.05, 5.4)], 9)
bits = [(v * [1, 1, .86] @ frame(out).T + c, t_, 0, own)]
g = np.linspace(0, 2 * np.pi, 8)
v2, t2 = tube([c + V3(1.95 * np.sin(x), 3.9, 1.95 * np.cos(x)) for x in g], .55, 4, caps=False)[:2]
bits.append((v2, t2, 1, v2 * 0))
v2, t2 = tube([h + (0, 1.4, 0), h + (0, -2.4, 0) + out * 1.4, c + (0, 4.0, 0)], .55, 4)[:2]
bits.append((v2, t2, 1, v2 * 0))


def purse(a):
    an = np.arctan2(a['q'][:, 0], a['q'][:, 2])
    e = leather(a['p'], a['n'], hexc('#6e4a2c'), 'leather') * (1 - .25 * (np.sin(an * 7) > .3) * step(-1, 2.5, a['q'][:, 1]))[:, None]
    return pick(a['id'] > .5, STRING * np.ones_like(e), e)


f.put(made(bits, 60, lambda X: f.weights(len(X), hang_b=1.), purse, crease=60))
mitten(f, GLOVE, 'leather_old')
f.save(OUT)
peek(OUT, 'trader', '/tmp/s/trader.png', high=108, zoom=.94)

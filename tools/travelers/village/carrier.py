"""The water carrier: one bucket has a hole, so that one it wears; the good one it carries, from the well to every door, and loses half on the
way. Waxed cape, high boots, always a little wet.
    python3 village/carrier.py ../../game/assets/travelers/"""
from people import *

WAX, SMOCK, HOSE, BOOT, GLOVE, SHIRT, CLOTH = hexc('#8a7340'), hexc('#3f5250'), hexc('#3d3a34'), hexc('#4a3a2c'), hexc('#6b5840'), hexc('#8f8568'), hexc('#5d6f6c')
STAVE, HOOP = hexc('#8d7350'), hexc('#57524c')
k = .80
f = Folk('carrier', leg=1.04, trunk=1.0, broad=.96, arm=1.10, fat=.88, skull=k, foot=1.0, extra=[('hang_a', 'hips', (17, 104, 0))])
w, Y = f.where, f.Y
HEAD = w['head']
yb = Y(92)
wet = lambda c, y, a, b: over(c, np.asarray(c) * [.50, .52, .55], step(a, b, y))

trousers(f, lambda a: worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .3, 40), rad=(8.0, 7.6, 7.2, 6.6, 6.0, 5.6), low=40., slack=1.12)
boot(f, BOOT, high=47, top=1.22, wide=1.05, round_=1.15)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], SHIRT, 'linen', 40, .8), a), rad=(5.6, 5.5, 5.6), start=.02, to=.92, cols=8, rows=6, slack=1.15)


def green(a, c=1.):
    e = worn(woven(a['u'], a['v'], SMOCK * c, 'wool', 36, .9), a, .3, 60, .36)
    return wet(e, a['p'][:, 1] + 9 * (noise(a['p'], .14) - .5), 74, 62)


sleeve(f, green, rad=(6.2, 7.2, 7.4, 7.0, 6.8, 7.1), to=.30, cols=9, rows=7, slack=1.2)
net = body_cloth(f, 'smock', [[Y(129), 8, 7, 7], [Y(123), 17, 9.5, 10.5], [Y(112), 19, 12, 12.5], [Y(100), 17.5, 12, 12.5], [Y(92), 17, 12, 12.5], [Y(80), 20.5, 15.5, 16], [57, 24, 19.5, 20.5]],
                 lambda a: pick(np.abs(63 - a['t'] - 2.6) < .45, green(a) * .6, green(a)), yb=yb, deep=1.9, seed=2., rows=9)
belt(f, net, yb, 4.6, hexc('#4f3522'))


def waxed(a, c=1.):
    """stiff with wax: cracked along the folds, dark where the water ran"""
    u, v, p = a['u'], a['v'], a['p']
    e = WAX * c * photo('leather', u, v, 40) ** .8 * photo('linen', u, v, 30) ** .5
    e = over(e, hexc('#b39a62'), step(.60, .66, np.abs(noise.fbm(p + 3, .10, 3) - .5) * 2 + .5) * .3)
    run = step(.50, .74, noise(np.stack([u * .55, v * .05, u * 0], 1), .5))
    e = over(e, e * [.55, .57, .58], run * step(.15, .5, a['t'] / 47.) * .8)
    return worn(e, a, light=.40)


P, Q = around([[Y(133), 8.5, 8, 8], [Y(128), 14.5, 10.5, 11.5], [Y(122), 21.5, 13.5, 15.5], [Y(110), 27.5, 16.5, 19.5], [Y(98), 30, 18, 22.5], [Y(90), 31, 19, 24]], 96, 48)
P = pleats(P, [(0, 0), (.4, .4), (1, 1.8)], 6, 7.)
t = np.linspace(0, 1, 48)
P = f.fall('cape', P, True, hold=np.maximum(step(.07, 0, t), .05)[:, None] * np.ones(96), bend=.03, gap=1.8)
f.wear(P, True, 18, 8, lambda a: pick(stitches(a['u'], a['v'], a['v'].max() - 3., 2.6, .5), hexc('#4f3f24'), waxed(a)), f.w_cape, hem='bottom', tight=.8)
kerchief(f, lambda a: wet(worn(woven(a['u'], a['v'], CLOTH, 'wool', 40), a, light=.42), a['v'] * 0. + noise(a['p'], .2), .5, .75),
         [[Y(138), 11.0, 10.4, 11.0], [Y(135), 14.0, 12.8, 13.4], [Y(131), 16.8, 14.4, 15.4], [Y(124.5), 20, 15.6, 17.4]], cols=17, rows=7, long_=1.7, dip=3.)

# ------------------------------------------------------------ the bucket, upside down, and worn at a slant
at = lambda x, y, z: HEAD + V3(x, y, z) * k
TILT = np.radians(-7)
M = np.array([[np.cos(TILT), -np.sin(TILT), 0], [np.sin(TILT), np.cos(TILT), 0], [0, 0, 1.]])
O = at(0, 14.5, 2.0)
own = lambda p: ((np.asarray(p) - O) @ M) / k                                                    # y -18 the open end .. 29 its bottom, now on top
LO, HI = -17., 28.
rad = lambda y: np.interp(y, [LO, HI], [24.2, 19.0])
HOOPS = (-11.5, 18.5)


def pail(p):
    q = own(p)
    y, r = q[..., 1], np.hypot(q[..., 0], q[..., 2])
    R = rad(y) + .9 * sum(step(3.2, 2.5, np.abs(y - h)) for h in HOOPS)
    wall = np.maximum(np.maximum(r - R, LO - y), y - HI)
    inside = np.maximum(r - rad(y) + 2.4, y - (HI - 5.5))
    top = np.maximum(r - 16.6, (HI - 3.0) - y)                                             # the bottom board sits deeper than the staves
    hole = (np.hypot(q[..., 0] / 12.4, (y - .2) / 15.6) - 1) * 12.4
    hole = np.maximum(hole, q[..., 2])
    return np.maximum(np.maximum(np.maximum(wall, -inside), -top), -hole) * k


def staves(a):
    q = own(a['p'])
    y, r, g = q[:, 1], np.hypot(q[:, 0], q[:, 2]), np.arctan2(q[:, 0], -q[:, 2])
    s = g * 17 / (2 * np.pi) + .5
    i = np.floor(s)
    c = wood(np.stack([g * 21, y, r], 1), STAVE, 'planks', 34) * (.80 + .40 * rand(i, 2.))[:, None]
    c = pick(np.abs(s - i - .5) > .455, c * .42, c)                                                 # a dark joint between two staves
    lid = (y > HI - 4.) & (r < 17.)
    b = np.floor(q[:, 0] / 6.4 + .3)
    c = pick(lid, wood(q[:, [0, 2, 1]], STAVE * .82, 'planks', 34) * np.where(np.abs((q[:, 0] / 6.4 + .3) % 1 - .5) > .45, .45, 1.)[:, None] * (.85 + .3 * rand(b, 8.))[:, None], c)
    c = over(c, hexc('#4f5a34') * photo('moss', a['p'][:, 0] + a['p'][:, 2], a['p'][:, 1], 20), step(.50, .62, noise.fbm(a['p'] + 14, .10, 3) + .16 * step(10, 26, y) - .12 * step(-4, -14, q[:, 2])) * .8)
    c = over(c, c * [.52, .52, .54], step(-6, -15, y + 7 * (noise(a['p'], .22) - .5)) * .8)          # and the wet edge
    inn = (r < rad(y) - 1.9) & ~lid
    c = pick(inn, c * .30, c)
    for h in HOOPS:
        m = (np.abs(y - h) < 2.9) & (r > rad(y) + .3)
        e = smithed(a['p'], a['n'], HOOP, 'rust', 22, .4)
        e = over(e, hexc('#7a4a2a'), step(.52, .66, noise.fbm(a['p'] + 2, .16, 3)) * .6)
        c = pick(m, e, c)
        c = pick(m & (np.hypot((g - 2.4) * 21, y - h) < 1.0), hexc('#9a948a'), c)                      # one rivet, where its ends meet
    edge = np.abs((np.hypot(q[:, 0] / 12.4, (y - .2) / 15.6) - 1) * 12.4)
    return pick((q[:, 2] < 0) & (edge < .9) & ~inn, STAVE * 1.25 * photo('planks', a['p'][:, 0], a['p'][:, 1], 20), c)


f.put(solid(pail, O - 28 * k * 1.2, O + 34 * k * 1.1, .62, 900, 176, lambda X: f.weights(len(X), head=1.), staves, crease=42))

# a cap in it, so that it doesn't chafe: only its padded edge shows, rolled over the edge of the hole
CAP = np.array([[-6., -8., .5, 14.5, 28.6, 10.6, 2.], [-15.5, -17., -.6, 14.5, 29.8, 11.6, 2.], [-19.4, -20.4, -1.6, 14.5, 30.8, 12.6, 2.], [-20.6, -21.6, -3.4, 14.5, 32.6, 14.4, 2.], [-16.2, -17.0, -3.8, 14.5, 32.8, 14.8, 2.],
                [-9., -9., -3., 14.5, 33., 15.4, 2.], [4., 4., -2., 14.5, 34., 16., 2.], [15., 15., 4., 14.5, 28., 9., 2.], [16., 16.1, 14.4, 14.5, 14.6, .02, 2.]])
hood(f, lambda a: worn(woven(a['u'], a['v'], CLOTH * 1.05, 'wool', 30), a, light=.4), CAP, cols=15, rows=9, drape=False)

# its handle, fallen down behind the neck
e = np.linspace(-1, 1, 9)
pts = [O + M @ (V3(s * 25.2 * np.sqrt(max(1 - (abs(s) * .0) ** 2, 0)) if abs(s) == 1 else 26.5 * np.sin(s * np.pi / 2), -13.5 - 9.5 * np.cos(s * np.pi / 2), 2 + 27.5 * np.cos(s * np.pi / 2)) * k) for s in e]
bits = [(*tube(pts, .75, 5)[:2], 0)]
for s in (-1, 1):
    c = O + M @ (V3(s * 24.8, -13.5, 2) * k)
    bits.append((*tube([c - (s * 1.4, 0, 0), c + (s * 1.6, 0, 0)], 1.7, 6)[:2], 0))
v, t_ = tube(pts[3:6], 1.5, 6)
bits.append((v, t_, 1))
f.put(made(bits, 52, lambda X: f.weights(len(X), head=1.), lambda a: pick(a['id'] > .5, wood(a['p'], WOOD), smithed(a['p'], a['n'], HOOP)), crease=50))

# a tin mug on the belt, for whoever is thirsty
h = hold_point(f, yb, 17, -3)
w['hang_a'] = h
out = unit(V3(h[0], 0, h[2]))
side = np.cross((0, 1, 0), out)
c = h + V3(0, -10.5, 0) + out * 3.0
lean = frame(out, V3(0, .9, 0) + side * .42)
v, t_, _ = spun([(.05, -4.6), (4.0, -4.4), (4.4, 4.0), (3.8, 4.0), (3.5, -3.2), (.05, -3.2)], 9)
bits = [(v @ lean.T + c, t_, 1)]
g = np.linspace(-1.2, 1.2, 5)
bits.append((*tube([c + lean @ V3(4.0 + 3.0 * np.cos(x * 1.2), 3.0 * np.sin(x * 1.25), 0) for x in g], .6, 4)[:2], 1))
bits.append((*tube([h + (0, 1.2, 0), h + (0, -4, 0) + out * 1.4, c + lean @ V3(5.6, 2.4, 0)], .55, 4)[:2], 0))
f.put(made(bits, 56, lambda X: f.weights(len(X), hang_a=1.), lambda a: pick(a['id'] < .5, leather(a['p'], a['n'], hexc('#4f3522')), smithed(a['p'], a['n'], hexc('#85827a'))), crease=44))
mitten(f, GLOVE, 'leather_old')
f.save(OUT)
peek(OUT, 'carrier', '/tmp/s/carrier.png', high=104, zoom=.96)

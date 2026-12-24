"""Two in one cloak: there was only one, so they share it, one arm and one boot each. The left one is taller and hopes for the best,
the right one is shorter and doubts it."""
from common import *

WINE, OCHRE, GREEN, HOSE = hexc('#6e322d'), hexc('#8a7142'), hexc('#5d6549'), hexc('#4a4036')
f = Folk('twins', leg=1.12, trunk=1.0, broad=1.28, arm=1.06, fat=.80, skull=.76, head=(-13, 2.8, 0),
         extra=[('head2', 'chest', (13, 140.0, -1))])
w, Y = f.where, f.Y
H2 = w['head2']
f.under.solid(lambda p: np.minimum(cone(p, V3(8, Y(123), .5), H2, 6, 5.2), ellipsoid(p, H2 + V3(0, 13, 1.5) * f.skull, V3(11.5, 16, 13.5) * f.skull)))
halves = lambda a, l, r: pick(a['p'][:, 0] < 0, l, r)


def cloth(base, scan):
    return lambda a: worn(woven(a['u'], a['v'], base, scan, 40, .9), a, .3, 40)


trousers(f, cloth(HOSE * 1.1, 'burlap'), rad=(7.4, 6.8, 6.2, 5.6, 4.8, 4.5), low=30., other=cloth(hexc('#59574f'), 'wool'))
sleeve(f, cloth(OCHRE, 'linen'), rad=(5.2, 5.8, 5.4, 5.2, 5.0, 5.1), to=.90, other=cloth(GREEN, 'wool'))

# two tunics, side by side
P, Q = around([[Y(129), 13, 7, 7], [Y(123), 22, 9, 10], [Y(112), 23, 11.5, 12], [Y(98), 21, 12, 12.5], [Y(84), 22, 14, 14.5], [58, 26, 18, 19]], 128, 64)
P = pleats(P, [(0, 0), (.3, .3), (1, 1.8)], 11, 2.)
t = np.linspace(0, 1, 64)
net = P = f.fall('tunics', P, True, hold=step(.06, 0, t)[:, None] * np.ones(128), bend=.004, gap=1.1)


def tunics(a):
    l = woven(a['u'], a['v'], GREEN, 'wool', 40, .9)
    r = woven(a['u'], a['v'], OCHRE, 'linen', 40, .9)
    r = pick((a['v'] / 5.2) % 1 < .14, r * .7, r)
    c = worn(halves(a, l, r), a, .4, 50)
    c = pick(np.abs(a['p'][:, 0]) < .7, c * .45, c)
    d = 63 - a['t']
    return pick(np.abs(d - 2.4) < .4, c * .62, c)


f.wear(P, True, 22, 10, tunics, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)


def wine(a, k=1.):
    c = woven(a['u'], a['v'], WINE * k, 'felt', 44, 1.0, .07)
    c = worn(c, a, .7, 44, .32)
    patch = (np.abs(a['p'][:, 0] - 17) < 5) & (np.abs(a['p'][:, 1] - 62) < 5.5) & (a['p'][:, 2] > 0)
    return pick(patch, OCHRE * .9 * photo('linen', a['u'], a['v'], 30), c)


# the cloak: long in the back...
P, Q = around([[Y(117), 21, 10, 10.5, 98], [Y(106), 24, 12, 13, 98], [Y(97), 26, 12, 15.5, 98], [Y(80), 31, 12, 20, 96], [52, 34, 12, 24, 95], [20, 38, 12, 28, 94]], 88, 64, closed=False)
P = pleats(P, [(0, 0), (.3, .6), (1, 2.8)], 10, 5., False)
t = np.linspace(0, 1, 64)
P = f.fall('cloak', P, False, hold=step(.06, 0, t)[:, None] * np.ones(88), bend=.004, gap=1.3, frames=240)
f.wear(P, False, 13, 9, lambda a: pick(np.abs(63 - a['t'] - 2) < .5, wine(a) * .62, wine(a)), lambda X: f.w_cloak(X, under=Y(99)), hem='bottom sides')

# ... short in front, with one wooden pin for both
P, Q = around([[Y(133), 17, 7.5, 7.5], [Y(128), 23, 10, 11], [Y(122), 29, 13.5, 14.5], [Y(111), 34, 16.5, 17.5], [Y(98), 38, 19, 21]], 112, 42)
P = pleats(P, [(0, 0), (.3, .5), (1, 1.9)], 9, 1.)
t = np.linspace(0, 1, 42)
P = capenet = f.fall('cape', P, True, hold=step(.08, 0, t)[:, None] * np.ones(112), bend=.005, gap=1.2)


def cape(a):
    c = wine(a, 1.04)
    d = 41 - a['t']
    c = pick(np.abs(d - 2.2) < .45, c * .6, c)
    slit = (a['p'][:, 2] < 0) & (np.abs(a['p'][:, 0] + .8) < 1.1)
    return pick(slit, c * .32, pick((a['p'][:, 2] < 0) & (np.abs(a['p'][:, 0] - 1.7) < .7), c * 1.25, c))


f.wear(P, True, 20, 8, cape, f.w_cape, hem='bottom', tight=.3)

# the hoods: the tall one's stands up in a soft peak, the short one's is pulled down
TALL = PEAKED.copy()


def peak(P, r):
    o = (P - w['head']) / f.skull
    d = np.linalg.norm(o - (0, 40, 8), axis=-1)
    return P + np.exp(-(d / 8.) ** 2)[..., None] * step(2.6, 3.8, r)[:, None, None] * V3(-1, 11, 8) * f.skull


LOW = PEAKED.copy()
LOW[:, 4] = 9.5 + (LOW[:, 4] - 9.5) * np.array([.93, .92, .90, .88, .87, .87, .9, .95, 1, 1, 1])
LOW[:, 5] *= 1.04
LOW[:, 6] += .3
for at_, tab, ch in (('head', TALL, peak), ('head2', LOW, None)):
    q = hood(f, lambda a: wine(a), tab, cols=14, rows=11, at_=at_, change=ch)
    q.paint = lambda a, rim=q.rim: pick(np.abs(a['v'] - rim) < .5, wine(a) * .6, pick(stitches(a['u'], a['v'], rim - 1.4), wine(a) * 1.4, wine(a)))

# the collar round both necks
P, Q = around([[Y(135.5), 19.5, 9.5, 9], [Y(131.8), 23, 11.5, 11], [Y(127), 25, 13, 13.5], [Y(122), 28, 14, 15]], 104, 28)
P[..., 1] -= P[..., 0] * .19 * step(1, 0, np.linspace(0, 1, 28))[:, None]
P = f.fall('collar', P, True, long=1.35, bend=.0012, gap=1.1, own=1.8, frames=180, wind=60)
f.wear(P, True, 20, 6, lambda a: wine(a, .92), lambda X: f.w_cape(X, .3) * .8 + f.weights(len(X), chest=.2), hem='bottom', tight=.2)

# the pin: a whittled stick through both edges, held by a loop
c0 = f.on(np.array([[0, Y(119.5), -20.]]), 3.4)[0]
R = frame((0, .15, -1), (0, 1, 0))
ax = unit(R[:, 0] + R[:, 1] * .22)
v1, t1 = tube([c0 - ax * 9.5, c0 - ax * 8.8, c0 + ax * 4, c0 + ax * 8.5, c0 + ax * 10], [.6, 1.35, 1.3, 1.5, .8], 6)
g = np.linspace(0, 2 * np.pi, 11)
v2, t2 = tube([c0 + R[:, 0] * 4.4 * np.sin(x) + R[:, 1] * 3.6 * np.cos(x) - R[:, 2] * (1.1 * np.abs(np.sin(x)) - .4) for x in g], .8, 5)
f.put(made([(v1, t1, 0, np.stack([(v1 - c0) @ R[:, 1], (v1 - c0) @ ax, (v1 - c0) @ R[:, 2]], 1)), (v2, t2, 1)], 44, lambda X: f.weights(len(X), chest=1.),
           lambda a: pick(a['id'] < .5, wood(a['q'], hexc('#8a6b45')), iron(a['p'], a['n'], BRASS * .8)), crease=50))

boot(f, hexc('#5a3e2c'), high=30, other=hexc('#6f4a35'))
mitten(f, hexc('#74573a'), 'wool', other=hexc('#59503f'))
f.save(OUT)
peek(OUT, 'twins', '/tmp/s/twins.png')

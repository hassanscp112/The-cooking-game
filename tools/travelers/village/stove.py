"""The seller of stations and cooking gear: sells stoves and has tried them all on; this one draws best. Its head is a small copper and iron stove,
the face in the stove door, a crooked pipe on top. The little door shuts when the shop does. Long sooty coat, scorched leather over the
shoulders, thick quilted mitts, and half the stock dangling from the belt.
    python3 village/stove.py ../../game/assets/travelers/"""
from people import *

SOOTY, HIDE, SCARF, HOSE, BOOT, MITT = hexc('#4a4640'), hexc('#6a4732'), hexc('#8a4a2a'), hexc('#3c3834'), hexc('#3a2d25'), hexc('#8d6c34')
BLACK, CU = hexc('#4a4744'), hexc('#92573a')
k = .80
UP = 1.22 * 80 + 48 * 1.08 + 9
HINGE = V3(-13.4, UP + 14.5 * k, -17.6 * k)
f = Folk('stove', leg=1.22, trunk=1.08, broad=.88, arm=1.16, fat=.78, skull=k, foot=.92,
         extra=[('stove_door', 'head', HINGE), ('hang_a', 'hips', (16, 112, -4)), ('hang_b', 'hips', (16, 112, 8)), ('hang_c', 'hips', (-16, 112, -4)), ('hang_d', 'hips', (-16, 112, 8))])
w, Y = f.where, f.Y
HEAD = w['head']
yb = Y(93)

trousers(f, lambda a: worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .4, 40), rad=(7.2, 6.8, 6.4, 5.8, 5.2, 4.9), low=34., slack=1.14)
boot(f, BOOT, high=37, round_=1.05)
sleeve(f, lambda a: worn(woven(a['u'], a['v'], hexc('#8a7c5e'), 'linen', 40, .8), a), rad=(5.2, 5.2, 5.6), start=.10, to=.90, cols=8, rows=6, slack=1.15)


def cloth_(a, c=1.):
    e = worn(woven(a['u'], a['v'], SOOTY * c, 'herringbone', 34, .9), a, .4, 60, .36)
    return over(e, hexc('#26221f'), step(.50, .78, noise.fbm(a['p'] + 4, .055, 3)) * .5)


sleeve(f, cloth_, rad=(5.8, 6.4, 6.3, 6.1, 6.2, 6.6), to=.26, cols=9, rows=7, slack=1.14)


def coat(a):
    c = cloth_(a)
    return pick(np.abs(63 - a['t'] - 3.) < .45, c * .6, c)


net = body_cloth(f, 'coat', [[Y(129), 7.5, 6.5, 6.5], [Y(123), 15.5, 8.5, 9.5], [Y(112), 17, 10.5, 11], [Y(100), 15.5, 10.5, 11], [Y(92), 15, 10.5, 11], [Y(80), 18.5, 14, 14.5], [78, 22, 17, 17.5], [54, 25, 19.5, 21]],
                 coat, yb=yb, deep=1.9, seed=.7, front=.5, rows=11, cols=19)
belt(f, net, yb, 5.0, hexc('#4a2f1e'))
E_ = V3(0, yb, -girth(net, yb)[1] - 2.4)
v, t_ = board(E_, (3.6, 3.4, .8), .9)[:2]                                                     # a plate for a buckle
f.put(made([(v, t_, 0)], 28, lambda X: f.weights(len(X), hips=.55, spine=.45), lambda a: smithed(a['p'], a['n'], CU)))

# ------------------------------------------------------------ leather over the shoulders against the sparks, holes burnt into it
def hide(a, c=1.):
    e = HIDE * c * photo('leather_old', a['u'], a['v'], 34) ** 1.1 * (1 + .08 * (rand(np.floor(a['u'] / 2.7), np.floor(a['v'] / 2.7)) * 2 - 1))[:, None]
    for i in range(9):
        x, y, r = lerp(a['u'].min(), a['u'].max(), rand(i, 1., 5.)), lerp(4, a['v'].max() - 2, rand(i, 2., 5.)), 1.1 + 1.2 * rand(i, 3., 5.)
        d = np.hypot(a['u'] - x, (a['v'] - y) * 1.2) / r
        e = pick(d < 1.7, e * .55, e)
        e = pick(d < 1., hexc('#1b1613'), e)
    return worn(e, a, light=.36)


def mantle(a):
    c, d = hide(a), 39 - a['t']
    return pick(stitches(a['u'], a['v'], a['v'].max() - 2.6, 2.4, .5), hexc('#a5804f'), c)


P, Q = around([[Y(133), 8, 7.5, 7.5], [Y(128), 14, 10, 11], [Y(122), 20.5, 12.5, 14], [Y(113), 25.5, 15, 17], [Y(104), 28, 16.5, 19]], 96, 40)
P = pleats(P, [(0, 0), (.4, .2), (1, 1.0)], 5, 2.)
t = np.linspace(0, 1, 40)
P = f.fall('mantle', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.012, gap=1.6)
f.wear(P, True, 17, 7, mantle, f.w_cape, hem='bottom', tight=.7)
kerchief(f, lambda a: pick((a['v'] / 5.2) % 1 < .30, worn(woven(a['u'], a['v'], SCARF * .62, 'wool', 40), a, light=.4), worn(woven(a['u'], a['v'], SCARF, 'wool', 40), a, light=.42)),
         [[Y(136.5), 9.4, 9.0, 9.2], [Y(133.5), 12.2, 11.2, 11.2], [Y(129.5), 15.2, 12.8, 13.4], [Y(122.5), 18.5, 14.2, 15.2]], cols=16, rows=7, long_=1.7, dip=4.)

# ------------------------------------------------------------ the stove: a drum that lies on its back, its end with the door in front
#     z low, z top, y low, y wide, y top, half width, shape
DRUM = np.array([[-9.0, -9.0, -1.4, 14.5, 30.4, 12.0, 2.3], [-16.4, -16.4, -1.8, 14.5, 30.8, 12.4, 2.3], [-18.2, -18.2, -2.6, 14.5, 31.6, 13.2, 2.3], [-17.6, -17.6, -4.6, 14.5, 33.6, 15.4, 2.2],
                 [-17.8, -17.8, -8.2, 14.5, 37.4, 19.8, 2.1], [-16.2, -16.2, -9.4, 14.5, 38.6, 21.2, 2.1], [-14.2, -14.2, -8.0, 14.5, 37.2, 19.6, 2.1], [-4., -4., -9.0, 14.5, 38.2, 20.8, 2.1],
                 [8., 8., -8.6, 14.5, 37.8, 20.4, 2.1], [15., 15., -7.6, 14.5, 36.8, 19.4, 2.1], [16.6, 16.6, -9.0, 14.5, 38.2, 20.8, 2.1], [18.6, 18.6, -7.6, 14.5, 36.8, 19.4, 2.1], [21.4, 21.4, -2., 14.5, 31., 13., 2.05],
                 [22.6, 22.6, 14.4, 14.5, 14.6, .02, 2.]])
bands = lambda r: ((r > 3.6) & (r < 6.)) | ((r > 9.2) & (r < 11.3))
q = hood(f, None, DRUM, cols=16, rows=15, drape=False)
rr = hood_net(f, DRUM)[1]


def drum(a):
    """beaten copper between two iron hoops, sooty where the smoke comes out"""
    at_ = np.interp(a['t'], np.arange(len(rr)), rr)
    p, n = a['p'], a['n']
    o = (p - HEAD) / k
    ang = np.arctan2(o[:, 0], o[:, 1] - 14.5)
    c = smithed(p, n, CU * 1.02)
    old = noise.fbm(p + 21, .11, 3)
    c = over(c, hexc('#4f6a58'), step(.62, .74, old) * .42)                                       # a little green where the rain sat
    c = over(c, hexc('#5a3626'), step(.42, .30, old) * .4)
    ir = smithed(p, n, BLACK, 'rust', 24, .4)
    b = bands(at_)
    c = pick(b, ir, c)
    stud_ = (np.abs(((ang * 6 / np.pi) % 1) - .5) < .085) & (np.abs(np.where(at_ < 8, at_ - 4.0, at_ - 10.4)) < .32) & b
    c = pick(stud_, CU * 1.5, c)
    edge = np.abs(at_[:, None] - [3.6, 6., 9.2, 11.3]).min(1) < .10
    c = pick(edge, c * .5, c)
    c = pick(at_ < 3.4, ir * 1.05, c)
    soot = step(-6, 10, o[:, 1] - 20 + 9 * (noise(p, .2) - .5)) * step(17, 6, np.hypot(o[:, 0], o[:, 2] - 7))
    c = over(c, hexc('#211d1b'), soot * .75)
    c = over(c, hexc('#211d1b'), step(8., 2., np.abs(o[:, 1] - 33)) * step(-15, -19, o[:, 2]) * step(9, 2, np.abs(o[:, 0])) * .7)           # and over the door
    return c


q.paint = drum
at = lambda x, y, z: HEAD + V3(x, y, z) * k

# the pipe: up, over to its left, up again, with a small roof. Three pieces that never quite fitted
path = [at(0, 34, 7), at(0, 41, 7), at(.6, 47.5, 7.2), at(4.6, 52.6, 7.8), at(9.0, 56.4, 8.4), at(11.2, 61., 8.6), at(11.6, 69., 8.4)]
v, t_ = tube(path, [6.0, 5.4, 5.5, 5.2, 5.3, 5.2, 5.0], 9, (0, 0, 1))
bits = [(v, t_, 0, v)]
for i, (a_, b_, r) in enumerate(((path[1], path[2], 6.4), (path[4], path[5], 6.1))):                 # collars where one piece sits in the next
    d = unit(b_ - a_)
    v, t_ = tube([a_ - d * .2, a_ + d * 2.6], r, 9, (0, 0, 1))
    bits.append((v, t_, 1, v))
v, t_ = tube([path[0] - (0, .4, 0), path[0] + (0, 2.4, 0)], [8.4, 6.6], 9, (0, 0, 1))
bits.append((v, t_, 1, v))
TOP = path[-1]
Rt = frame((.10, .02, 1), (.12, 1, .03))
for i in range(3):
    g_ = i * 2 * np.pi / 3 + .5
    d = V3(np.sin(g_), 0, np.cos(g_)) * 4.3
    bits.append((*tube([TOP + d - (0, 2, 0), TOP + d + (0, 4.4, 0)], .8, 4, (1, 0, 0))[:2], 1))
v, t_, o = spun([(.05, .6), (8.8, -.4), (9.2, .3), (4.4, 3.6), (1.0, 5.6), (.05, 5.8)], 9, TOP + (0, 3.2, 0), Rt)
bits.append((v, t_, 2, o))


def pipe(a):
    i, p = a['id'], a['p']
    c = smithed(p, a['n'], BLACK * 1.1, 'rust', 24, .5)
    c = over(c, hexc('#7a4326'), step(.58, .70, noise.fbm(p + 5, .13, 3)) * .5)
    c = pick(np.abs(i - 1) < .3, smithed(p, a['n'], CU * .95), c)
    c = pick(i > 1.5, smithed(p, a['n'], CU * .92), c)
    c = over(c, hexc('#1f1b19'), (i > 1.5) * step(.0, -.5, a['n'][:, 1]) * .8)
    return over(c, hexc('#1f1b19'), step(TOP[1] - 9, TOP[1], p[:, 1]) * (i < 1.5) * .7)


f.put(made(bits, 112, lambda X: f.weights(len(X), head=1.), pipe, crease=44))
f.put(Part(*[(lambda V, F: (V, F, np.zeros((len(V), 2))))(TOP + np.concatenate([[[0, -.6, 0]], np.stack([4.4 * np.sin(np.arange(7) / 7 * 2 * np.pi), np.full(7, .15), 4.4 * np.cos(np.arange(7) / 7 * 2 * np.pi)], 1)]),
      np.array([[0, i + 1, (i + 1) % 7 + 1] for i in range(7)]))][0], f.weights(8, head=1.), None, shade=0.))       # black in the pipe

# three little feet, bent iron: it once stood somewhere
bits = []
for x, z in ((-11, -9), (11, -9)):
    bits.append((*tube([at(x, -5.5, z), at(x * 1.18, -9.5, z - .5), at(x * 1.42, -11.0, z - 1.)], [1.7, 1.5, 2.0], 5)[:2], 0))
f.put(made(bits, 30, lambda X: f.weights(len(X), head=1.), lambda a: smithed(a['p'], a['n'], BLACK), crease=50))

# the door, on its hinges at the left, wide open: one lets it fall shut when the shop is closed
OPEN = np.radians(128.)
m = 12
g = np.arange(m) / m * 2 * np.pi
s, c_ = np.sin(g), np.cos(g)
sq = lambda x: np.sign(x) * np.abs(x) ** (2 / 2.3)
edge_ = np.stack([13.0 * sq(s), 16.6 * sq(c_)], 1) * k                                        # as large as the hole's rim
mid = V3(0, UP + 14.5 * k, -19.4 * k)
rows = [np.stack([edge_[:, 0] * q_, edge_[:, 1] * q_, np.full(m, z)], 1) for q_, z in ((.94, 1.0), (1., .3), (1., -.7), (.86, -1.7), (.55, -2.3))]
v, t_ = rings(np.array(rows))
bits = [(v + mid, t_, 0, v)]
c1 = V3(9.0, .5, -2.2) * k                                                                     # a coil of wire for a handle, it stays cool
v, t_, _ = spun([(.05, -2.2), (1.6, -1.8), (1.9, 0), (1.6, 1.8), (.05, 2.2)], 7)
v = v[:, [0, 2, 1]] * [1, 1, 1] + c1 + V3(0, 0, -2.4)
bits.append((v + mid, t_, 1, v))
for y in (-7.6, 7.6):
    v, t_ = tube([mid + V3(-13.6 * k, y - 2., .6), mid + V3(-13.6 * k, y + 2., .6)], 1.5, 6, (0, 0, 1))
    bits.append((v, t_, 2, v - mid))


def door(a):
    p, i = a['q'], a['id']
    c = smithed(a['p'], a['n'], BLACK * 1.12, 'rust', 24, .4)
    r_ = np.maximum(np.abs(p[:, 0]) / 13.0, np.abs(p[:, 1]) / 16.6) / k
    c = pick(np.abs(np.hypot(p[:, 0] / 13.0, p[:, 1] / 16.6) / k - .80) < .035, c * 1.4, c)
    front = p[:, 2] < -.9
    for j, y in enumerate((-4.4, -.4, 3.6)):                                                  # one row of slanting slits, all the same way
        d = np.abs(p[:, 1] - y - .35 * (p[:, 0] + 2.0))
        c = pick((i < .5) & front & (d < .75) & (np.abs(p[:, 0] + 2.0) < 4.6), hexc('#15110f'), c)
    c = pick(np.abs(i - 1) < .3, CU * 1.2 * np.where((p[:, 2] / .8) % 1 < .4, .6, 1.)[:, None], c)
    c = over(c, hexc('#211d1b'), (p[:, 2] > .2) * (i < .5) * .85)                                 # its inside is sooty
    return c


q = made(bits, 80, lambda X: f.weights(len(X), stove_door=1.), door, crease=44)
Ry = np.array([[np.cos(OPEN), 0, np.sin(OPEN)], [0, 1, 0], [-np.sin(OPEN), 0, np.cos(OPEN)]])
if (Ry @ V3(1, 0, 0))[2] > 0:
    Ry = Ry.T
q.v = (q.v - HINGE) @ Ry.T + HINGE                                                              # drawn open, so that it doesn't darken the face's rim
f.put(q)

# ------------------------------------------------------------ what dangles: a small pan, a ladle, a sieve, a copper cup
def hung(bone, x, z, build_, size=60):
    h = hold_point(f, yb, x, z, 2.4)
    f.where[bone] = h
    out = unit(V3(h[0], 0, h[2] * .8))
    R = frame(out)
    bits = [(*tube([h + (0, 1.2, 0), h + (0, -2.6, 0) + out * .5], .55, 4)[:2], 0, np.zeros((10, 3)))]
    build_(bits, h + (0, -2.6, 0) + out * .8, R, out)

    def paint(a):
        i, p, n = a['id'], a['p'], a['n']
        c = leather(p, n, hexc('#4a2f1e'))
        c = pick(np.abs(i - 1) < .3, smithed(p, n, CU * 1.1), c)
        c = pick(np.abs(i - 2) < .3, smithed(p, n, hexc('#6a6762')), c)
        c = pick(np.abs(i - 3) < .3, over(smithed(p, n, CU * .9), hexc('#1f1b19'), np.full(len(p), .55)), c)
        q_ = a['q']
        holes = (np.abs(i - 4) < .3)
        hx = (((q_[:, 0] + .9 * (np.floor(q_[:, 1] / 1.7) % 2)) % 1.8) < .75) & ((q_[:, 1] % 1.7) < .75) & (np.hypot(q_[:, 0], q_[:, 1]) < 5.2)
        return pick(holes, pick(hx, hexc('#1b1715'), smithed(p, n, hexc('#75706a'))), c)
    f.put(made(bits, size, lambda X: f.weights(len(X), **{bone: 1.}), paint, crease=42))


def pan(bits, p, R, out):
    c = p + V3(0, -17.5, 0) + out * 1.4
    v, t_ = tube([p + (0, .6, 0), p + (0, -4, 0) + out * .4, p + (0, -11.4, 0) + out * 1.0], [1.3, .8, 1.1], 5)
    bits.append((v, t_, 2, v))
    v, t_, _ = spun([(.05, -1.0), (5.6, -1.0), (7.0, 1.6), (6.4, 1.6), (5.2, -.1), (.05, -.1)], 11)
    v = v[:, [0, 2, 1]] * [1, 1, -1]
    bits.append((v @ R.T + c, t_, 1, v))


def ladle(bits, p, R, out):
    v, t_ = tube([p + (0, .8, 0), p + (0, -8, 0) + out * .3, p + (0, -17, 0) + out * .4], [1.0, .7, .9], 5)
    bits.append((v, t_, 2, v))
    v, t_, _ = spun([(.05, -3.2), (3.0, -2.2), (4.1, .6), (3.5, .6), (2.4, -1.4), (.05, -2.)], 9)
    bits.append((v + p + V3(0, -18.5, 0) + out * 3.4, t_, 2, v))


def sieve(bits, p, R, out):
    v, t_ = tube([p + (0, .6, 0), p + (0, -5, 0) + out * .3, p + (0, -10.5, 0) + out * .8], [1.2, .75, 1.0], 5)
    bits.append((v, t_, 2, v))
    v, t_, _ = spun([(.05, -.5), (5.6, -.5), (6.3, .6), (5.6, .9), (.05, .3)], 11)
    v = v[:, [0, 2, 1]] * [1, 1, -1]
    bits.append((v @ R.T + p + V3(0, -16.4, 0) + out * 1.2, t_, 4, v))


def cup_(bits, p, R, out):
    e = np.linspace(-.6, np.pi + .6, 6)
    side = R[:, 0]
    c = p + V3(0, -8.6, 0) + out * 1.6
    v, t_, _ = spun([(.05, -4.4), (3.9, -4.2), (4.3, 3.6), (3.7, 3.6), (3.4, -3.2), (.05, -3.2)], 9)
    lean = frame(out + V3(0, .0, 0), V3(0, .94, 0) + side * .34)
    bits.append((v @ lean.T + c, t_, 1, v))
    v, t_ = tube([c + side * 3.6 + V3(0, 3.0, 0), c + side * 4.2 + V3(0, 6.6, 0), p + (0, .8, 0), c - side * 1.0 + V3(0, 4.6, 0)], .6, 4)
    bits.append((v, t_, 2, v))


hung('hang_a', 14.5, -8, pan)
hung('hang_b', 14, 9.5, ladle)
hung('hang_c', -14.5, -8, sieve)
hung('hang_d', -14, 9.5, cup_)

# oven mitts, quilted in lines that all run one way
QUILT = hexc('#7d6238')
W, A = w['hand_R'], w['finger_a_R']
d_ = unit(A - W)


def mitt(a, colour=QUILT):
    p = a['p'] * [np.sign(a['p'][:, :1].mean()), 1, 1]
    y = (p - W) @ d_
    s_ = p[:, 2] + .25 * y
    c = np.asarray(colour) * photo('wool', p[:, 2], y, 30) * (.72 + .42 * np.abs(np.sin(s_ / 2.6 * np.pi)) ** .6)[:, None]
    c = over(c, hexc('#33261b'), step(13, 19, y + 4 * (noise(p, .3) - .5)) * .75)                   # scorched at the tips
    return pick(y < 1.2, hexc('#6d3a28') * photo('wool', p[:, 2], y, 30), c)


q, _ = mitten(f, QUILT, 'wool', size=1.10)
q.paint = mitt
f.save(OUT)
peek(OUT, 'stove', '/tmp/s/stove.png', high=116, zoom=.88)

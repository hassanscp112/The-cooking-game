"""From the ice: nearly as wide as it is high, in felt as pale as the sky there, a ruff of white fur round its face, red mittens so that it finds its own
hands in the snow, and a pair of snowshoes that stand up behind its shoulders."""
from far import *

ICE, WHITE, RED, NIGHT, HIDE, WOOD = hexc('#8fb0c4'), hexc('#e9e4d6'), hexc('#a8362b'), hexc('#2f4560'), hexc('#8a6b4c'), hexc('#a87b4c')
f = Folk('frost', leg=.92, trunk=.94, broad=.98, arm=.98, foot=1.05, fat=1.08, skull=.86)
w, Y = f.where, f.Y


def felt(a, k=1., mud=.2):
    return worn(woven(a['u'], a['v'], ICE * k, 'felt', 44, 1.0, .06), a, mud, 26, .34, hexc('#5d5a55'))


def border(c, d, u):
    """a woven band: teeth of two colours that reach into each other"""
    band = (d > 0) & (d < 6.)
    k = np.abs((u / 4.6) % 1 - .5) * 2
    tooth = d / 6. < k
    return pick(band, pick(tooth, RED * np.ones_like(c), NIGHT * np.ones_like(c)) * (.86 + .28 * rand(np.floor(u / .9), np.floor(d / .9)))[:, None], c)


trousers(f, lambda a: worn(woven(a['u'], a['v'], HIDE, 'felt'), a, .2, 30), rad=(9., 8.8, 8.0, 7.6, 7.0, 6.4), low=24.)


def arms(a):
    c = felt(a)
    c = border(c, a['v'] - (a['v'].max() - 15.), a['u'])
    return pick(a['t'] > 38.5, fur(a, WHITE), c)


sleeve(f, arms, rad=(6.8, 8.2, 7.8, 7.4, 7.0, 7.6), to=.96, slack=1.22)

P, Q = around([[Y(130), 9, 8, 8], [Y(122), 18, 11, 12], [Y(110), 21, 14, 15], [Y(96), 22, 15.5, 16], [Y(80), 23.5, 17, 18], [58, 26, 19.5, 20.5], [44, 27, 20, 21.5]], 112, 60)
P = pleats(P, [(0, 0), (.4, .3), (1, 1.5)], 7, 2.)
t = np.linspace(0, 1, 60)
net = P = f.fall('parka', P, True, hold=step(.06, 0, t)[:, None] * np.ones(112), bend=.010, gap=1.4)


def parka(a):
    c = felt(a)
    end = a['v'].max()
    c = border(c, a['v'] - (end - 14.5), a['u'])
    c = over(c, hexc('#0a0808'), step(6.5, 4.5, a["v"]))                                 # its collar is inside the hood
    return pick(a['v'] > end - 7.5, fur(a, WHITE), c)


f.wear(P, True, 20, 11, parka, lambda X: f.w_trunk(X, .3, 8.5), hem='bottom', tight=.3, lip=2.2)

# a wide hood, and the ruff: three rings of fur, each ragged at its edge
WIDE = np.array([[-5.0, -8.0, -3.5, 14, 31.0, 12.4, 1.95], [-12.0, -15.0, -4.5, 14, 32.0, 12.8, 1.95], [-14.5, -17.5, -7, 14, 35.0, 15.6, 1.95], [-10.0, -13.0, -10, 14, 39.0, 19.0, 1.95],
                 [-2.5, -3.5, -11.5, 14, 41.0, 20.6, 2.], [5.0, 7.0, -11, 13, 40.5, 20.4, 2.], [12, 17, -9, 12, 36., 18.4, 1.95], [18, 24, -5, 11, 28., 14.6, 1.9],
                 [21.5, 26.5, -1, 10, 20.5, 9.6, 1.9], [24.0, 26.0, 4, 10, 14.6, 5.0, 1.9], [25.5, 25.6, 9.49, 9.5, 9.51, .02, 1.9]])
q = hood(f, felt, WIDE, cols=16, rows=11, hold=.25, slack=1.05)
rim = q.rim
q.paint = lambda a: pick(a['v'] < rim + 1, fur(a, WHITE), felt(a))


# the ruff is one thick roll, as high as a hand is wide, and sits on the hood: from above, over the counter, one looks right at it. Rings with ragged edges
# looked like a saw there
AROUND, ROLL = 34, 9
TUFT = np.random.default_rng(4).random((AROUND, ROLL))


def roll():
    V, Q, T = [], [], []
    for i in range(AROUND):
        a = i / AROUND * 2 * np.pi
        for j in range(ROLL):
            g = (j + .5 * (i % 2)) / ROLL * 2 * np.pi
            k = 1 + .17 * np.sin(i * 2.4 + j * 1.9) * np.cos(i * 1.1 - j * 2.3) + .10 * (TUFT[i, j] - .5)
            inner = np.cos(g) < -.2
            r = 19.2 + 6.5 * np.cos(g) * (1. if inner else k)
            z = -10.6 - 7.0 * np.sin(g) * (1. if inner else k)
            V.append(np.array([r * np.sin(a) * .97, 14 - r * 1.07 * np.cos(a), z]) * f.skull + w['head'])
            Q.append((a, g, 0))
            m, n = ((i + 1) % AROUND) * ROLL, i * ROLL
            l = (j + 1) % ROLL
            T += [(n + j, m + j, m + l), (n + j, m + l, n + l)]
    return np.array(V), np.array(T), 0, np.array(Q)


def hair(a):
    """long hair that lies away from the face"""
    p = a['p'] - w['head'] - np.array([0, 14, 0]) * f.skull
    r, g = np.hypot(p[:, 0], p[:, 1]), np.arctan2(p[:, 0], p[:, 1])
    c = WHITE * photo('curl', g * 21., (r + .8 * p[:, 2]) * .55, 13.) ** 1.2
    c = c * (.90 + .20 * noise(a['p'], .35))[:, None]
    return over(c, hexc('#171311'), step(13.6, 11.6, r / f.skull) * step(-16., -12.5, p[:, 2] / f.skull))          # inside it gets dark


f.put(made([roll()], 128, lambda X: f.weights(len(X), head=1.), hair, crease=180))

# red mittens on a string round the neck would be for children; these have a wide cuff of fur
mitten(f, RED, 'wool', size=1.14, cuff=WHITE)

# the belt and a box of birch bark for the berries
yb = Y(90)
E_ = belt(f, net, yb, 5.0, NIGHT * .9, stitched=False)
rx, rf, rb = girth(net, yb)
c0 = V3(rx * .74, yb - 9, -rf * 1.02)
Rb = frame((.55, 0, -1))
v, t_, o = spun([(.01, -7), (6.2, -7), (6.3, 5.2), (6.9, 5.3), (6.9, 7.6), (.01, 7.9)], 12)
v2 = o * (1.15, 1, .72)
bits = [(turned_to(v2, Rb, c0), t_, 0, v2)]
bits.append((*tube([c0 + (0, 7, 0), c0 + (-.6, 10, .8), c0 + (-1.4, 11.5, 2.)], [1.2, 1.1, 1.], 5)[:2], 1))


def bark(a):
    q = a['q']
    c = hexc('#d9cdb4') * photo('bark', np.arctan2(q[:, 0], q[:, 2]) * 7, q[:, 1] * 2.4, 30) ** .5
    c = pick((rand(np.floor(np.arctan2(q[:, 0], q[:, 2]) * 3.3), np.floor(q[:, 1] * 1.1)) > .84), hexc('#4b3b30') * np.ones_like(c), c)
    c = pick(np.abs(q[:, 1] - 5.2) < .5, hexc('#7d5a3a') * np.ones_like(c), c)
    return pick(a['id'] > .5, leather(a['p'], a['n'], HIDE), c)


f.put(made(bits, 64, lambda X: f.weights(len(X), hips=.75, thigh_R=.25), bark, crease=40))

# the snowshoes: a bent stick each, laced in slanting lines that never meet
zb = girth(net, Y(112))[2] + 5.
bits = []
for s in (-1, 1):
    R = np.stack([unit(V3(1, -s * .22, 0)), unit(V3(s * .22, 1, .05)), unit(V3(0, -.05, 1))], 1)
    o = V3(s * 15.5, Y(112), zb + 1.5)
    g = np.linspace(0, 2 * np.pi, 21)
    half = lambda y: 13.6 * np.sqrt(np.clip(1 - ((y - 12) / 36.) ** 2, 0, 1)) if y > 12 else 13.6 * np.clip((y + 50) / 62., 0, 1) ** .8
    ys = np.concatenate([np.linspace(-50, 12, 8), 12 + 36 * np.sin(np.linspace(.3, np.pi / 2, 6))])
    path = [V3(half(y), y, 0) for y in ys] + [V3(-half(y), y, 0) for y in ys[::-1][1:]]
    path = [V3(0, -58, 0)] + path + [V3(0, -58.1, 0)]
    bits.append((*hoop(o, R, path, 1.35)[:2], 0, None))
    for y in np.arange(-26, 41, 7.5):
        a, b = V3(-half(y - 2.5), y - 2.5, 0), V3(half(y + 2.5), y + 2.5, 0)
        bits.append((*hoop(o, R, [a, (a + b) / 2 + (0, -.5, .3), b], .55, 3)[:2], 1, None))
bits = [x[:3] for x in bits]
f.put(made(bits, 150, lambda X: f.weights(len(X), chest=.9, spine=.1), lambda a: pick(a['id'] < .5, hexc('#a87b4c') * photo('bark', *flat(a['p'], a['n']), 30) ** .5, hexc('#cdb58a') * np.ones_like(a['p'])), crease=60))
for s in (-1, 1):
    strap(f, [(s * 12, Y(116), 18), (s * 13.5, Y(127), 4), (s * 14.5, Y(121), -15), (s * 15.5, Y(108), -19), (s * 20, Y(97), -6), (s * 15, Y(95), 17)], 1.1, RED, n=20, paint=lambda a: woven(a['p'][:, 0], a['p'][:, 1], RED, 'wool', 30))


def laced(c, q, a):
    c = pick((q[:, 1] > 9) & (((q[:, 1] + .6 * q[:, 0]) / 5.2) % 1 < .24), RED * np.ones_like(c), c)
    return c


boot(f, HIDE * 1.15, high=32, wide=1.12, top=1.22, scan='felt', paint=laced, toe=1.02)
f.save(OUT)
peek(OUT, 'frost', '/tmp/s/frost.png')

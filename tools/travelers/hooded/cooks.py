"""The cooks: how the players see each other. One slim body in an apron, four hoods made of something to eat, so that friends tell each other
apart from far away: 0 a risen dough, 1 a red pepper, 2 a pancake, 3 a pudding tied up in its cloth. On each hangs one thing that dangles.
    python3 hooded/cooks.py ../../game/assets/travelers/ 0        (0 to 3)
No arms and no hands: they come from the hands' models (game/core/). Eyes at 1.64 m, shoulders 0.17 m to each side and 0.31 m below them."""
from common import *

N = int(sys.argv[2])
COLOUR = [hexc(c) for c in ('#a67a2e', '#8a3324', '#34606f', '#566c36')][N]
TUNIC = [hexc(c) for c in ('#5d4d3d', '#4b4840', '#6b563f', '#514438')][N]
HOSE, BOOT = [hexc(c) for c in ('#4a4238', '#5b4b3a', '#40403c', '#5a5040')][N], [hexc(c) for c in ('#5a3e2c', '#4d3528', '#654533', '#4a3729')][N]
LINEN, STRING, WOOD = hexc('#a89c80'), hexc('#a89468'), hexc('#8a6640')
UP = 1.18 * 80 + 48 * .94 + 12                                                         # the head's joint
k = .78
TIP = [(0, 40.5, 5), (0, 48, 7), (1.5, 39, 6), (0, 49, 5)][N]                             # where the end of the hood begins to wobble
HIP = [(-17.5, 1, 1), (17.5, 1, -3), (-14.5, 0, 12), (17, 1, -4)][N]                      # where the thing hangs, from the apron string
yb = 94.4 + 13 * .94
f = Folk('cook_%d' % N, leg=1.18, trunk=.94, head=(0, 4, 0), skull=k, cloak=(94.4 + 39 * .94, 94.4 + 28 * .94, 94.4 + 17 * .94),
         extra=[('tip', 'head', V3(*TIP) * k + (0, UP, 0)), ('hang_a', 'hips', (HIP[0], yb + HIP[1], HIP[2]))])
w, Y = f.where, f.Y

trousers(f, lambda a: worn(woven(a['u'], a['v'], HOSE, 'burlap'), a, .4, 40), rad=(7.4, 6.9, 6.5, 6.0, 5.2, 4.8), low=33.)

# the tunic, down to the knees
P, Q = around([[Y(129), 8, 7, 7], [Y(123), 16, 9, 10], [Y(112), 17.5, 11, 11.5], [Y(98), 16, 11, 11.5], [Y(92), 15.5, 11, 11.5], [Y(79), 19, 14.5, 15], [57, 24.5, 19.5, 20.5]], 112, 64)
flat_ = P.copy()
P = pleats(P, [(0, 0), (.45, .1), (1, 1.9)], 8, 2. + N)
under = step(.25, -.35, P[..., 2:3] / np.linalg.norm(P[..., [0, 2]], axis=-1, keepdims=True))       # no deep folds under the apron
P = P + (flat_ - P) * under * .85
t = np.linspace(0, 1, 64)
H = np.maximum(step(.06, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5)[:, None] * np.ones(112)
net = P = f.fall('tunic', P, True, hold=H, bend=.004, gap=1.1)


def tunic(a):
    c = worn(woven(a['u'], a['v'], TUNIC, 'wool', 40, .9), a, .4, 66)
    return pick(np.abs(63 - a['t'] - 2.4) < .4, c * .62, c)


f.wear(P, True, 18, 9, tunic, lambda X: f.w_trunk(X, .3), hem='bottom', tight=.2)

# the apron, once white: goes round the front of the skirt
A = np.array([[Y(114), 9.], [Y(104), 12.], [Y(94), 16.5], [Y(82), 19.5], [70, 21.5], [61, 22]], float)
Q = curve(-A[:, 0], A, np.linspace(-A[0, 0], -A[-1, 0], 48))
x = np.linspace(-1, 1, 44)
t = np.linspace(0, 1, 48)
P = np.zeros((48, 44, 3))
for j, (y, half) in enumerate(Q):
    gx, gf, _ = girth(net.reshape(-1, 3), y, 3)
    g = np.linspace(-1.5, 1.5, 200)
    e = np.stack([(gx + 1.6) * np.sin(g), -(gf + 1.6) * np.cos(g)], 1)
    kk = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(e, axis=0), axis=1))])
    kk -= kk[-1] / 2
    P[j] = np.stack([np.interp(x * half, kk, e[:, 0]), np.full(44, y), np.interp(x * half, kk, e[:, 1]) - np.sin(x * 9 + 1) * step(.45, 1, t[j]) * .7], 1)
H = np.maximum(np.maximum(step(.05, 0, t), np.exp(-((P[:, 0, 1] - yb) / 3.) ** 2) * .5), .06)[:, None] * np.ones(44)
P = f.fall('apron', P, False, hold=H, bend=.004, gap=1.7, frames=160)
yp = 88.                                                                                # the pocket's upper edge: so low that nothing in it crosses the string


def apron(a):
    u, v = a['u'], a['v']
    c = woven(u, v, LINEN, 'linen', 40, .9)
    x, y, _ = a['p'].T
    c = pick((a['s'] < 1.6) | (a['s'] > 41.4) | (a['t'] > 45.4), c * .82, c)
    pock = (np.abs(x) < 9.5) & (y < yp) & (y > yp - 14)                                  # one wide pocket, without a seam in the middle
    rim = pock & ((np.abs(x) > 8.6) | (y < yp - 13.2))
    c = pick(rim, c * .60, pick(pock, c * .88, c))
    c = pick(pock & (y > yp - 2.), LINEN * 1.04 * photo('linen', u, v, 40), c)
    c = pick(((np.abs(y - yp) < .6) | (np.abs(y - yp + 2.4) < .35)) & (np.abs(x) < 9.5), c * .48, c)
    c = over(c, hexc('#7a3f22'), step(.60, .70, noise.fbm(a['p'] + 11 + 40 * N, .085, 4)) * .5)          # soup
    c = over(c, hexc('#4c3a28'), step(.55, .72, noise.fbm(a['p'] + 50 + 40 * N, .12, 3)) * .4)
    for i in range(5):                                                                   # fingers wiped off
        px, py, r = lerp(-13, 13, rand(i, N, 1.)), lerp(62, Y(104), rand(i, N, 2.)), 1.3 + 1.4 * rand(i, N, 3.)
        c = over(c, hexc('#6b4526'), np.exp(-((x - px) ** 2 + (y - py) ** 2) / r ** 2) * .55)
    return worn(c, a, .3, 66, .26)


f.wear(P, False, 9, 9, apron, lambda X: f.w_trunk(X, .6), hem='bottom sides', tight=.35)

# its string: round the body and tied in the back
everything = np.concatenate([P.reshape(-1, 3), net.reshape(-1, 3)])
rx, rf, rb = girth(everything, yb, 2)
g = np.linspace(0, 2 * np.pi, 21)
e = f.on(np.stack([(rx + 1) * np.sin(g), np.full(21, yb), np.cos(g) * np.where(np.cos(g) > 0, rb + 1, rf + 1)], 1), 2.4 if N == 2 else 1.7)
bits = [(*tube(e, 1.1, 4, squash=.55), 0)]
zb = e[0][2] + .8
for s in (-1, 1):                                                                       # (the knot is under the cloak)
    bits.append((*tube([V3(0, yb, zb), V3(s * 2.6, yb - 8, zb + 1.4), V3(s * 4.2, yb - 18, zb + 2.6)], [.8, 1.1, 1.25], 4, squash=.55), 1))


def w_string(X):
    low = step(yb - 2, yb - 9, X[:, 1])
    return f.weights(len(X), hips=.6 * (1 - low), spine=.4 * (1 - low), tail=low)


f.put(made(bits, 56, w_string, lambda a: LINEN * .92 * photo('linen', a['p'][:, 0], a['p'][:, 1], 30), crease=50))

# in the pocket: a wooden spoon, for one also a bunch of thyme
zp = -f.on(np.array([[4, yp, -30.]]), 0.)[0][2]
bits = [(*tube([V3(4.6, yp - .8, -zp - .6), V3(5.0, yp + 3, -zp - 1.2), V3(6.0, yp + 8, -zp - 1.9)], [.85, .8, .9], 5), 0)]
v, t_, o = spun([(.05, -3.6), (2.0, -2.8), (2.7, 0), (1.9, 2.8), (.05, 3.6)], 7)
bits.append((v * [1, 1.15, .42] + V3(6.4, yp + 11, -zp - 2.2), t_, 0))
for i in range(5 if N % 2 == 0 else 0):
    x = -7.5 + 1.1 * i
    bits.append((*tube([V3(-5.4, yp - .8, -zp - .6), V3(x * .9, yp + 4, -zp - 1.2), V3(x * 1.05 + .8 * rand(i, 3.), yp + 8 + 2.5 * rand(i, 1.), -zp - 1.9)], [.4, .9, .35], 3), 1))
f.put(made(bits, 64, lambda X: f.w_trunk(np.stack([X[:, 0] * 0 + 5, np.minimum(X[:, 1], yp), X[:, 2] * 0 - zp], 1), .6), lambda a: pick(a['id'] > .5, hexc('#58633a') * photo('moss', a['p'][:, 0], a['p'][:, 1], 14), wood(a['p'], WOOD)), crease=45))

# ------------------------------------------------------------ what dangles at the hip
h0 = w['hang_a']
out = unit(V3(h0[0], 0, h0[2]))
o0 = f.on(np.array([h0]), 2.6)[0]
bits = [(*tube([o0 + (0, 1.5, 0), o0 + (0, -4, 0), o0 + (0, -8, 0)], .5, 4)[:2], 0)]
c1 = o0 + (0, -8, 0)
R = frame(out)
if N == 0:                                                                               # a rolling pin on its loop
    c1 = c1 + out * 1.6
    v, t_, _ = spun([(.05, -25), (1.3, -24.6), (1.5, -23), (1.1, -21.2), (3.1, -21), (3.2, -20), (3.2, -5), (3.1, -4), (1.1, -3.8), (1.5, -1.6), (1.2, 0), (.05, .3)], 8, c1)
    bits.append((v, t_, 1))
elif N == 1:                                                                             # onions and garlic on a string
    for i, (y, r, side, kind) in enumerate(((-2, 3.4, -1, 2), (-6, 3.8, 1, 3), (-11, 4.2, -.8, 2), (-15, 3.2, 1, 3), (-20, 4.4, 0, 2))):
        c = c1 + (0, y, 0) + out * (1.8 + .4 * i) + np.cross(out, (0, 1, 0)) * side * 2.6
        v, t_, _ = spun([(.05, -.92 * r), (.62 * r, -.72 * r), (r, -.08 * r), (.72 * r, .58 * r), (.2 * r, 1.0 * r), (.12 * r, 1.5 * r)], 7, c)
        bits.append((v, t_, kind))
    bits.append((*tube([c1, c1 + (0, -10, 0) + out, c1 + (0, -20, 0) + out], .6, 4)[:2], 0))
elif N == 2:                                                                             # a small pan
    c = c1 + (0, -22, 0) + out * 2.4
    v, t_, _ = spun([(.05, -1.0), (7.0, -1.0), (8.6, 1.5), (7.9, 1.5), (6.6, -.1), (.05, -.1)], 12)
    v = v[:, [0, 2, 1]] * [1, 1, -1]
    bits.append((v @ R.T + c, t_, 4))
    bits.append((*tube([c + (0, 7.6, 0), c + (0, 15, 0) + out * .8, c + (0, 22.6, 0) + out * .4], [1.1, .9, 1.2], 5)[:2], 4))
else:                                                                                    # a bunch of carrots
    for i, (dx, a_, L) in enumerate(((-2.6, -.22, 15), (0, .02, 18), (2.7, .26, 14))):
        side = np.cross(out, (0, 1, 0))
        top = c1 + side * dx + out * (1.2 + .9 * (i == 1)) + (0, -3, 0)
        d = unit(V3(0, -1, 0) + side * a_ + out * .06)
        bits.append((*tube([top, top + d * 1.2, top + d * L * .5, top + d * L * .9, top + d * L], [.9, 2.2, 1.7, .8, .15], 6)[:2], 5))
    for i in range(5):
        s_ = (i - 2) * .32
        side = np.cross(out, (0, 1, 0))
        bits.append((*tube([c1 + (0, -3, 0) + out, c1 + (0, 2, 0) + out * 1.8 + side * s_ * 6, c1 + (0, 5.5 - abs(s_) * 5, 0) + out * 3.0 + side * s_ * 14], [.5, 1.2, .3], 3)[:2], 6))


def dangling(a):
    p, i = a['p'], a['id']
    y = p[:, 1]
    c = STRING * .8 * photo('hair', y * 3, p[:, 0], 14)
    c = pick(np.abs(i - 1) < .3, wood(p, WOOD * 1.1), c)
    ribs = (1 - .22 * (np.sin(np.arctan2(p[:, 0] - c1[0], p[:, 2] - c1[2]) * 14) > .3))[:, None]
    c = pick(np.abs(i - 2) < .3, hexc('#8f4f22') * ribs * (.8 + .4 * noise(p, .3))[:, None], c)
    c = pick(np.abs(i - 3) < .3, hexc('#b3a78c') * ribs, c)
    c = pick(np.abs(i - 4) < .3, iron(p, a['n'], hexc('#4b4642'), 'leather_old', 30), c)
    c = pick(np.abs(i - 5) < .3, hexc('#b0591f') * (1 - .25 * ((y * .7 + noise(p, .4)) % 1 < .25))[:, None], c)
    return pick(i > 5.5, hexc('#55703a') * photo('moss', p[:, 0], y, 14), c)


f.put(made(bits, 84, lambda X: f.weights(len(X), hang_a=1.), dangling, crease=42))

# ------------------------------------------------------------ the short cloak, and over it the cape
wool = lambda a, much=1.: worn(woven(a['u'], a['v'], COLOUR * much, 'wool', 40, 1.), a, light=.34)
P, Q = around([[Y(118), 14.5, 10, 9.6, 92], [Y(110), 17, 12, 12, 94], [Y(100), 19.5, 12, 15.5, 92], [Y(87), 22, 12, 19.5, 88]], 64, 40, closed=False)
P = pleats(P, [(0, 0), (.3, .5), (1, 2.0)], 7, 6. + N, False)
t = np.linspace(0, 1, 40)
P = f.fall('cloak', P, False, hold=step(.08, 0, t)[:, None] * np.ones(64), bend=.004, gap=1.3, frames=200)


def edged(n):
    def paint(a):
        c, d = wool(a), n - 1 - a['t']
        c = pick(np.abs(d - 3.) < .5, STRING * .9, c)
        return pick((np.abs(d - 1.5) < .5) & ((a['u'] / 1.9) % 1 < .5), STRING * .8, c)
    return paint


f.wear(P, False, 10, 6, edged(40), lambda X: f.w_cloak(X, under=Y(109)), hem='bottom sides')
P, Q = around([[Y(133), 8, 7.5, 7.5], [Y(128), 14, 10, 11], [Y(122), 21.5, 12.5, 14], [Y(114), 26, 14.5, 17], [Y(107), 28.5, 16, 19]], 96, 40)
P = pleats(P, [(0, 0), (.4, .3), (1, 1.3)], 7, 5. + N)
t = np.linspace(0, 1, 40)
P = f.fall('cape', P, True, hold=step(.08, 0, t)[:, None] * np.ones(96), bend=.004, gap=1.6)
f.wear(P, True, 17, 7, edged(40), f.w_cape, hem='bottom', tight=.6)

# a kerchief round the neck
P, Q = around([[Y(140.5), 9.6, 11.0, 9.6], [Y(137), 11.8, 12.2, 11.2], [Y(133), 14.5, 13.2, 13.2], [Y(126), 17.5, 14.4, 15]], 88, 30)
P = f.fall('kerchief', P, True, hold=(step(.10, 0, np.linspace(0, 1, 30)) * .9)[:, None] * np.ones(88), wide=1.02, long=1.5, bend=.0010, gap=1.2, own=1.9, frames=180, wind=60)
stripe = [0, .30, .22, .0][N]
f.wear(P, True, 15, 6, lambda a: worn(woven(a['u'], a['v'], hexc('#8d8168'), 'linen', 40, .9), a, light=.40) * (1 - stripe * ((a['v'] / 3.2) % 1 < .4))[:, None],
       lambda X: f.w_cape(X, .3) * .7 + f.weights(len(X), neck=.3), hem='bottom', tight=.2)

# ------------------------------------------------------------ the hoods. Rows as in common.horn_net
RIM = [[14.5, -5, 10, 17, 17, 11.8, 1.8], [14.5, -13, 10, 18, 18.5, 12.4, 1.75], [14.5, -17.5, 11, 20.5, 21.5, 14.6, 1.75], [14.5, -14, 12, 23, 24.5, 16.4, 1.8], [15, -5, 18, 25, 28, 17.6, 1.85],
       [18, 2, 36, 25, 27, 17.6, 1.9]]


def round_(P):
    a = np.arange(P.shape[1]) / P.shape[1] * 2 * np.pi
    c = P.mean(1, keepdims=True)
    return a, c, P - c


def risen(P, r):
    """dough over the edge of its bowl"""
    a, c, o = round_(P)
    m = step(6.6, 8.4, r)[:, None] * step(11.6, 10, r)[:, None]
    return c + o * (1 + m * (.085 * np.cos(7 * a + .6) + .03 * np.cos(11 * a)))[..., None] + V3(2.4, 0, 1.5) * (step(7, 10, r)[:, None, None])


def pepper(P, r):
    a, c, o = round_(P)
    return c + o * (1 + np.interp(r, [5, 6.5, 8, 9, 10, 13], [0, .05, .12, .10, 0, 0])[:, None] * np.cos(5 * a))[..., None]


def pancake(P, r):
    """slides down on one side"""
    a, _, _ = round_(P)
    m = step(6, 8, r)[:, None]
    o = P - w['head']
    o = o + np.stack([3.0 * m * np.ones_like(a), -m * (.20 * o[..., 0] + .010 * np.maximum(o[..., 0], 0) ** 2) + m * .5 * np.cos(5 * a), 0 * m * a], -1)
    return o + w['head']


def pudding(P, r):
    a, c, o = round_(P)
    m = np.interp(r, [5.5, 7, 8, 9, 10, 11], [0, .05, .14, .16, .15, .12])[:, None]
    return c + o * (1 + m * np.cos(7 * a + .3))[..., None] + (m * np.cos(7 * a + .3) * step(9, 10, r)[:, None] * 9)[..., None] * V3(0, 1, 0)


T, bend_ = [
    (RIM + [[31, 4, 62, 20, 18, 14.6, 1.9], [39, 4.5, 84, 16, 14.5, 13.8, 2], [43.5, 5, 90, 20.5, 18.5, 19.4, 2], [52, 5.5, 91, 21.5, 19, 20.6, 2], [59.5, 6, 92, 17, 14.5, 15.8, 2], [62.5, 6.5, 92, 8, 7, 7.5, 2], [63, 6.5, 92, .1, .1, .1, 2]], risen),
    (RIM + [[31, 5, 58, 22, 20.5, 18.4, 1.9], [40, 6, 80, 19.5, 18.5, 17.6, 2], [46.5, 6.5, 88, 14, 13.5, 13.4, 2], [48.6, 7, 90, 5.5, 5.4, 5.4, 2], [53, 7, 90, 3.7, 3.7, 3.7, 2], [60, 8, 80, 3.3, 3.3, 3.2, 2],
             [66, 11, 55, 3.2, 3.2, 3.2, 2], [69.5, 15.5, 18, 3.2, 3.2, 3.2, 2], [69.5, 21, -12, 3.3, 3.3, 3.3, 2], [69.2, 22, -15, .1, .1, .1, 2]], pepper),
    (RIM + [[31, 4, 62, 20, 18, 14.8, 1.9], [38, 5, 85, 16.5, 15.5, 14.6, 2], [40.5, 5, 90, 25, 23, 25., 2], [43, 5, 90, 28, 26, 28., 2], [45.6, 5, 90, 25, 23, 25., 2], [48, 5, 90, 12, 11, 12, 2], [48.4, 5, 90, .1, .1, .1, 2]], pancake),
    (RIM + [[31, 4, 60, 20.5, 19, 16.6, 1.9], [41, 4.5, 82, 16.5, 15, 14.8, 2], [47.5, 5, 90, 8.5, 8, 8.2, 2], [51, 5, 90, 4.4, 4.2, 4.2, 2], [56, 5, 90, 8.6, 8.4, 8.4, 2], [61, 5, 90, 12.5, 12., 12.2, 2], [59, 5, 90, .1, .1, .1, 2]], pudding)][N]


def loose(X):
    """how much goes along with the end that wobbles"""
    o = (X - w['head']) / k
    if N == 1:
        return step(47.5, 52, o[:, 1])
    return step(*[(38.5, 44), 0, (37, 42), (46, 53)][N], o[:, 1])


q = hood(f, None, T, cols=16, rows=16 if N == 1 else 14, horn=True, change=bend_, hold=lambda r: np.interp(r, [3, 5, 6.5, 12], [.2, .3, .9, .97]), slack=1.03, frames=90, tip=loose)
rr = horn_net(f, T)[1]
rim = q.rim


def skin(a):
    v, at_ = a['v'], np.interp(a['t'], np.arange(len(rr)), rr)
    c = wool(a, 1.03)
    c = pick(np.abs(v - rim) < .5, c * .6, c)
    if N == 2:
        c = pick((at_ > 8.6) & (((at_ * 1.7) % 1) < .22), c * .74, c)                      # browned in rings
    if N == 1:
        turn = np.arctan2(a['p'][:, 0], a['p'][:, 2] - w['head'][2] - 5 * k)
        c = pick((at_ > 6) & (at_ < 8.4) & (np.cos(turn * 5 + np.pi) > .80), c * .72, c)           # a pepper's ribs
        c = over(c, hexc('#6f7a3c') * photo('wool', a['u'], v, 40), step(8.5, 8.9, at_) * .95)       # and its green
    c = pick(stitches(a['u'], v, rim - 1.5, 2.2, .5), STRING * 1.05, c)
    if N in (0, 3):                                                                        # the string that ties it
        c = pick(np.abs(at_ - (7.15 if N == 0 else 9.0)) < .30, STRING * photo('hair', v * 3, a['u'], 14), c)
    return c


q.paint = skin
boot(f, BOOT, high=38, top=1.02)
f.save(OUT)

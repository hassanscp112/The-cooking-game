"""Two children who chase each other round the houses: the butcher's lamb and the grocer's sprout. Cut like the travelers' children.
    python3 village/children.py ../../game/assets/travelers/ [lamb|sprout]"""
from people import *

N = sys.argv[2] if len(sys.argv) > 2 and not sys.argv[2].startswith('-') else 'lamb'
k = 1.17
P0 = dict(leg=.87, trunk=.90, broad=.87, arm=.98, foot=1.04, fat=.80, skull=k, head=(0, -1.5, 0))
P0.update(dict(lamb=dict(size=.60, broad=.90), sprout=dict(size=.65, broad=.84, fat=.76))[N])
UP = P0['leg'] * 80 + 48 * P0['trunk'] + 8 - 1.5
EAR = V3(22, UP + 32 * k, 1.)
MORE = dict(lamb=[('hang_ear_R', 'head', EAR), ('hang_ear_L', 'head', EAR * [-1, 1, 1])], sprout=[('tip', 'head', (0, UP + 42 * k, 3))])[N]
f = Folk('kid_' + N, **P0, extra=MORE)
w, Y = f.where, f.Y
HEAD = w['head']
one = lambda n: np.ones(n)
TUNIC = [[Y(130), 7, 6.5, 6.5], [Y(123), 14.5, 9, 9.5], [Y(112), 16, 11, 11.5], [Y(98), 16, 12, 12], [Y(86), 17.5, 13.5, 14], [Y(71), 20.5, 16.5, 17]]


def cape(paint, deep=1.2, seed=5., cols=16, rows=6, change=None, **o):
    P, Q = around([[Y(130.5), 9, 8, 9], [Y(128), 14, 10, 11.5], [Y(123), 19.5, 12.5, 14], [Y(114), 24, 14.5, 17], [Y(106), 27, 16, 19]], 96, 40)
    P = pleats(P, [(0, 0), (.4, .3), (1, deep)], 6, seed)
    c = -P[..., 2] / np.maximum(np.hypot(P[..., 0], P[..., 2]), 1e-6)
    P[..., 1] -= 7. * step(-.1, .8, c) * np.linspace(1, .3, 40)[:, None]           # lower in front, or it looks into the hood
    t = np.linspace(0, 1, 40)
    P = f.fall('cape', P, True, hold=step(.08, 0, t)[:, None] * one(96), bend=.006, gap=1.5)
    if change is not None:
        P = change(P, t)
    f.wear(P, True, cols, rows, paint, f.w_cape, tight=.7, **o)
    return P


if N == 'lamb':
    WOOL, HIDE, SHIRT, BLUE = hexc('#8c7f66'), hexc('#6b5546'), hexc('#9a917c'), hexc('#4a5a68')

    def fleece(a, c=1.):
        return worn(wool(a, WOOL * c, 4.2), dict(a, fold=.5 * a.get('fold', np.zeros(len(a['p'])))), light=.32)

    def lumpy(P, amp, freq, fade, seed=0.):
        o = P - P.mean(1, keepdims=True)
        o = o / np.maximum(np.linalg.norm(o, axis=-1, keepdims=True), 1e-6)
        return P + o * ((noise(P + seed, freq) - .35) * amp * fade)[..., None]

    trousers(f, lambda a: worn(woven(a['u'], a['v'], hexc('#4a4038'), 'burlap'), a, .4, 32), rad=(7.4, 7.0, 6.6, 6.2, 5.8, 5.6), low=12., start=.08, cols=7, rows=5, slack=1.12)
    boot(f, hexc('#4a382c'), high=17)

    def stripes(a, w_=6.4):
        c = worn(woven(a['u'], a['v'], SHIRT * .92, 'linen', 40, .85), a, .3, 40)
        return pick((a['u'] / w_) % 1 < .30, c * BLUE / SHIRT * 1.05, c)
    sleeve(f, stripes, rad=(6.0, 7.2, 7.6, 7.6, 7.8, 8.4), to=.90, cols=8, rows=6, slack=1.2)
    net = body_cloth(f, 'top', TUNIC, lambda a: pick(np.abs(55 - a['t'] - 2.6) < .45, stripes(a) * .6, stripes(a)), deep=1.5, n=7, seed=2., cols=16, rows=7, nu=96, nv=56)
    cape(fleece, 1.2, 4., change=lambda P, t: lumpy(P, 5., .20, step(.05, .3, t)[:, None] * one(96), 9.), rag=2.4, thick=1.2)
    kerchief(f, lambda a: worn(woven(a['u'], a['v'], hexc('#7a3d2c'), 'wool', 40), a, light=.42), [[Y(133), 11.5, 10.5, 12], [Y(130.5), 13.5, 12.2, 13.4], [Y(127), 15.6, 13.6, 14.8], [Y(121), 18, 15, 15.6]], rows=6, dip=9.)
    FLEECE = np.array([[-5.0, -8.0, -3, 14, 31.0, 12.0, 1.9], [-13.0, -16.5, -4, 14, 32.6, 12.6, 1.9], [-16.0, -19.0, -7.4, 14, 37.0, 17.0, 1.95], [-11.5, -14.5, -11.6, 15, 42.0, 21.0, 2.0],
                       [-4.0, -6.0, -13.0, 16, 46.0, 22.8, 2.05], [4.5, 5.5, -13.2, 16, 47.0, 23.4, 2.05], [12.5, 17.0, -11.0, 15, 42.0, 21.4, 2.0], [18.5, 24.0, -7, 14, 34.0, 17.0, 1.95],
                       [22.5, 27.5, -1, 13, 26.0, 11.6, 1.9], [25.0, 27.5, 5, 12, 18.5, 5.5, 1.9], [27.0, 27.1, 11.49, 11.5, 11.51, .02, 1.9]])

    def curls(P, r):
        o = (P - HEAD) / k
        fade = step(2.0, 3.2, r)[:, None] * step(9.6, 8.6, r)[:, None] * one(P.shape[1]) * (1 - .8 * np.exp(-(((o[..., 1] - 30.) / 9.) ** 2 + (o[..., 2] / 11.) ** 2)))
        return lumpy(P, 8., .17, fade, 31.)
    q = hood(f, fleece, FLEECE, cols=17, rows=11, change=curls, drape=False)
    rim = q.rim
    q.paint = lambda a: pick(a['v'] < rim - .4, HIDE * .85 * photo('felt', a['u'], a['v'], 34), pick(np.abs(a['v'] - rim) < .7, fleece(a) * .5, fleece(a, 1.05)))
    near_ = q.v[(np.abs(q.v[:, 1] - EAR[1]) < 7) & (np.abs(q.v[:, 2] - EAR[2]) < 8)]
    EAR = V3(near_[:, 0].max() + .6, EAR[1], EAR[2])
    w['hang_ear_R'], w['hang_ear_L'] = EAR, EAR * [-1, 1, 1]
    v, t_, o = leaf(EAR + V3(-3.4, .8, -.6), V3(1.0, -.50, -.10), V3(.42, .72, -.62), 34., 10., cup=.50, curl=-1.0, nu=2, nv=5, thick=3., tip=.22, shape=[(0, .30), (.25, .74), (.6, 1.), (.88, .66), (1, .12)])

    def ear(a):
        q_ = a['q']
        e = HIDE * .80 * photo('felt', q_[:, 0] * 10, q_[:, 1] * 34, 30) * (1.12 - .3 * np.abs(q_[:, 0]))[:, None]
        e = over(e, WOOL, step(.24, .10, q_[:, 1] + .1 * (noise(a['p'], .4) - .5)) * .9)
        return pick((q_[:, 2] < -.5) & (np.abs(q_[:, 0]) < .72) & (q_[:, 1] > .1), hexc('#8b6353') * photo('leather', q_[:, 0] * 8, q_[:, 1] * 24, 26) ** .6, e)
    f.both(made([(v, t_, 0, o)], 60, lambda X: f.weights(len(X), hang_ear_R=1.), ear, crease=60))
    zb = girth(net.reshape(-1, 3), Y(80), 2)[2]
    v, t_, o = spun([(.05, -11), (4.4, -9.), (6.8, -4.0), (6.4, 1.), (4., 5.), (.05, 6.2)], 8)
    v = v * (1 + .30 * (noise(v + 7, .22) - .4))[:, None]
    f.put(made([(v + V3(1.2, Y(80), zb - .5), t_, 0, o)], 40, lambda X: f.weights(len(X), tail=1.), lambda a: fleece(dict(a, u=a['p'][:, 0], v=a['p'][:, 1]), 1.05), crease=70))
    mitten(f, hexc('#6d4a35'), 'leather_old')

if N == 'sprout':
    SACK, CANVAS, SOIL = hexc('#957f59'), hexc('#5f6e45'), hexc('#3a281b')

    def sack(a, c=1.):
        e = woven(a['u'], a['v'], SACK * c, 'burlap', 34, 1.25, .10)
        return worn(over(e, SOIL * 1.6, step(.55, .78, noise.fbm(a['p'] + 5, .06, 3)) * .32), a, light=.36)
    trousers(f, lambda a: worn(woven(a['u'], a['v'], hexc('#5a4a3a'), 'burlap'), a, .4, 32), rad=(7.2, 6.8, 6.6, 6.6, 6.8, 7.2), low=30., start=.08, cols=7, rows=5, slack=1.12)
    sock(f, hexc('#8d8266'), low=8., high=36., r=(5.6, 5.2, 5.2, 5.2), stripe=hexc('#6d3f30'), cols=7, rows=5)
    clog(f)
    ochre = lambda a: worn(woven(a['u'], a['v'], hexc('#8a6a34'), 'wool', 40, .95), a, .4, 40)
    sleeve(f, ochre, rad=(5.8, 6.6, 6.8, 6.8, 7.0, 7.6), to=.90, cols=8, rows=6, slack=1.2)
    yb = Y(92)
    net = body_cloth(f, 'top', TUNIC, lambda a: pick(np.abs(55 - a['t'] - 2.6) < .45, ochre(a) * .6, ochre(a)), yb=yb, deep=1.5, n=7, seed=3., front=.7, cols=16, rows=7, nu=96, nv=56)

    def green(a):
        c = woven(a['u'], a['v'], CANVAS, 'linen', 40, 1.)
        c = pick((a['s'] < 1.7) | (a['s'] > 41.3) | (a['t'] > 45.3), c * .7, c)
        for i in range(4):
            px, py = lerp(-10, 10, rand(i, 4., 1.)), lerp(Y(74), Y(100), rand(i, 4., 2.))
            c = over(c, SOIL * 1.2, np.exp(-((a['p'][:, 0] - px) ** 2 + (a['p'][:, 1] - py) ** 2 * .5) / 7.) * .6)
        return worn(c, a, .2, 40, .28)
    an = apron(f, net, [[Y(113), 9.5], [Y(104), 12.5], [Y(94), 17], [Y(84), 19.5], [Y(75), 20.5]], green, yb, cols=8, rows=7)
    apron_string(f, [an, net], yb, CANVAS * .82)
    cape(lambda a: pick(stitches(a['u'], a['v'], a['v'].max() - 3.2, 3., .6), hexc('#5a4326'), sack(a, .96)), 1.4, 7., rag=2.4)
    dots_ = lambda u, v: ((((u + 2.4 * (np.floor(v / 4.4) % 2)) % 4.8) - 2.4) ** 2 + ((v % 4.4) - 2.2) ** 2) < 1.2
    kerchief(f, lambda a: pick(dots_(a['u'], a['v']), hexc('#c2ab70'), worn(woven(a['u'], a['v'], hexc('#8a5a2c'), 'linen', 40, .9), a, light=.42)), [[Y(133), 11.5, 10.5, 12], [Y(130.5), 13.5, 12.2, 13.4], [Y(127), 15.6, 13.6, 14.8], [Y(121), 18, 15, 15.6]], rows=6, dip=9.)
    # a small sack, tied together on top with string: the sprout has found the way out
    BAG = np.array([[-5.0, -8.0, -3, 14, 30.6, 11.8, 1.8], [-13.0, -16.6, -4.2, 14, 32.4, 12.6, 1.8], [-15.6, -19.4, -7.4, 14, 35.4, 15.0, 1.8], [-12.0, -15.0, -11.0, 14, 38.6, 18.6, 1.85],
                    [-4.0, -5.0, -12.8, 14, 41.0, 21.0, 1.95], [5., 5., -13.0, 14, 42.0, 21.8, 2.0], [13.0, 13., -11.4, 14, 40.0, 20.4, 2.0], [19.0, 19., -7.6, 14, 33.0, 16.0, 1.95],
                    [23.0, 23.6, -2., 14, 25.0, 10.4, 1.9], [25.0, 25.4, 6., 14, 20., 5., 1.9], [26., 26.1, 13.9, 14, 14.1, .02, 1.9]])
    TOP = HEAD + V3(0, 42.0, 3) * k

    def tied(P, r):
        """drawn up into a neck, the edge above the string opens again"""
        o = P - TOP
        d, g = np.hypot(o[..., 0], o[..., 2]), np.arctan2(o[..., 0], o[..., 2])
        m = step(20 * k, 4 * k, d) * (o[..., 1] > -14) * step(2.8, 4., r)[:, None]
        return P + V3(0, 1, 0) * (m * (4.6 + 1.4 * np.sin(g * 7)))[..., None] * k
    q = hood(f, sack, BAG, cols=16, rows=11, change=tied, hold=.55, slack=1.04, frames=60)
    rim = q.rim
    q.paint = lambda a: pick(np.abs(a['v'] - rim) < .6, sack(a) * .6, pick(stitches(a['u'], a['v'], rim - 1.6, 3., .6), hexc('#5a4326'), sack(a)))
    plain = q.paint

    def patched(a):
        x, y, z = (a['p'] - HEAD).T / k                                                                # a patch behind, one at the side
        c = plain(a)
        for m, e, col, sc in (((np.abs(x - 5) < 7) & (np.abs(y - 13 - .15 * x) < 6) & (z > 0), (np.abs(x - 5) > 5.9) | (np.abs(y - 13 - .15 * x) > 4.9), hexc('#7a5638'), 'wool'),
                              ((np.abs(z - 5) < 5) & (np.abs(y - 26 + .2 * z) < 5.4) & (x < 0), (np.abs(z - 5) > 3.9) | (np.abs(y - 26 + .2 * z) > 4.3), hexc('#66704a'), 'linen')):
            c = pick(m, col * photo(sc, a['u'], a['v'], 34), c)
            c = pick(m & e & (((x + y + z) / 2.2) % 1 < .5), hexc('#b8a878'), c)
        return c
    q.paint = patched
    P = q.v[(np.hypot(q.v[:, 0] - TOP[0], q.v[:, 2] - TOP[2]) < 6) & (q.v[:, 1] > TOP[1] - 12)]
    c = V3(TOP[0], P[:, 1].max(), TOP[2])
    g = np.arange(12) / 12 * 2 * np.pi
    ring_ = lambda r, y, wob=0.: np.stack([c[0] + (r + wob * np.sin(3 * g + 1)) * np.sin(g), np.full(12, c[1] + y) + wob * np.cos(4 * g), c[2] + (r + wob * np.sin(3 * g + 1)) * np.cos(g)], 1)
    v, t_ = rings(np.array([ring_(7.4, -4.4), ring_(5.0, .4), ring_(4.8, 2.4), ring_(8.0, 7.0, .8), ring_(6.4, 6.6, .6), ring_(3.0, 2.4)]))
    bits = [(v, t_, 0, v - c)]
    f.put(made(bits, 56, lambda X: f.weights(len(X), head=1.), lambda a: pick(np.abs(a['q'][:, 1] - 1.4) < 1.0, STRING * np.where((a['q'][:, 1] / .8) % 1 < .3, .6, 1.)[:, None], pick((np.hypot(a['q'][:, 0], a['q'][:, 2]) < 5.4) & (a['q'][:, 1] > 2.2), SOIL * photo('moss', a['p'][:, 0], a['p'][:, 2], 16) ** .5,
          SACK * photo('burlap', a['p'][:, 0] + a['p'][:, 2], a['p'][:, 1], 30))), crease=60))
    s0 = c + V3(0, 4, 0)
    bits = [(*tube([s0, s0 + (1.2, 5, .4), s0 + (.4, 11, .2), s0 + (-1., 16, -.4)], [1.2, 1.0, .9, .7], 5)[:2], 0)]
    bits = [(bits[0][0], bits[0][1], 0, np.zeros((len(bits[0][0]), 3)))]
    for i, (d, l) in enumerate(((V3(1, 1.05, -.35), 17.), (V3(-1, 1.5, .25), 14.))):
        v, t_, o = leaf(s0 + (-1., 15.6, -.4), d, V3(-d[0] * .5, 1, -.5), l, l * .36, cup=.35, curl=-.5, nv=4, thick=.9)
        bits.append((v, t_, 1 + i, o))
    f.put(made(bits, 64, lambda X: (lambda s: f.weights(len(X), head=1 - s, tip=s))(step(s0[1], s0[1] + 6, X[:, 1])), lambda a: pick(a['id'] < .5, hexc('#8c9a56') * np.ones_like(a['p']), veins(a['q'], hexc('#6d8a3c') * np.where(a['q'][:, 2:3] < -.5, .8, 1.))), crease=60))
    mitten(f, hexc('#7d6242'))

f.save(OUT)
peek(OUT, 'kid_' + N, f'/tmp/s/kid_{N}.png', high=60, zoom=1.35)

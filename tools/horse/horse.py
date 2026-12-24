"""The horse: nobody has ever seen its face either. Somebody knitted it a hood, ears and all, and four socks from whatever wool was left.
    python3 tools/horse/horse.py game/assets/horse/ [PREVIEW.png]
Three meshes on one skeleton and one 512 picture: Horse, and what can be taken off: Blanket (an evening in the camp), Packs (on the road)."""
from body import *

OUT = sys.argv[1] if len(sys.argv) > 1 else '.'
OAT, RUST, WOAD, MOSS, MUSTARD = (hexc(x) for x in ('#a3957a', '#6f4133', '#46545f', '#595d3a', '#83693a'))
COAT, DARK, HAIR, HOOF = (hexc(x) for x in ('#805c3b', '#2f241c', '#2c221b', '#5b4c3c'))
f = Steed('horse')
w = f.where
A = lambda s, t, x=0.: HEAD + AXIS * s + FRONT * t + V3(x, 0, 0)            # a place on the head: from the poll to the nose, out to the front, to the side


# ============================================================ the coat
def coat(a):
    p, n = a['p'], a['n']
    y, z = p[:, 1], p[:, 2]
    leg = np.maximum(step(80, 66, y), 0)
    up = step(-46, -58, z) * step(116, 128, y)                              # hair lies along the body, down the legs, down the neck
    s1, s2 = photo('hair', y * 1.3 + p[:, 0], z, 42), photo('hair', z * 1.3 + p[:, 0], y, 42)
    c = COAT * (1 + .75 * ((s1 * (1 - np.maximum(leg, up))[:, None] + s2 * np.maximum(leg, up)[:, None]) - 1))
    c = c * (.90 + .24 * noise.fbm(p + 30, .045, 3))[:, None]
    c = over(c, COAT * [1.30, 1.28, 1.22], step(100, 84, y) * step(70, 82, y) * step(-.1, -.8, n[:, 1]) * .55)          # lighter under the belly
    c = over(c, COAT * [.62, .58, .54], step(128, 141, y) * .45)
    c = over(c, DARK * photo('hair', z * 1.4 + p[:, 0], y, 40), step(74, 46, y + 8 * (noise(p, .12) - .5)) * .92)
    rub = noise.fbm(p + 70, .07, 3)
    c = c * (1 + .16 * step(.56, .72, rub))[:, None]
    return over(c, hexc('#4b3a28'), step(34, 6, y + 7 * (noise(p, .2) - .5)) * .5)


def skin(tris=3000):
    """made whole and cut clean along the middle, so that both halves share one picture"""
    way = unit(HEAD - NECK[1])
    end = NECK[1] + way * 8                                                 # it ends just inside the hood, or it would show in the dark when the head nods
    v, t = mesh(whole, (-34, 2, -110), (34, 175, 82), .9, tris)
    v[np.abs(v[:, 0]) < 1.7, 0] = 0
    m = trimesh.Trimesh(v, t, process=False)
    for o, n in (((0, 0, 0), (1., 0, 0)), (end, -way), ((0, 9, 0), (0, 1., 0))):
        m = trimesh.intersections.slice_mesh_plane(m, n, o, cap=False)
    v, t = np.asarray(m.vertices), np.asarray(m.faces)
    t = t[~(v[t][..., 0] < 1e-4).all(1)]
    t = t[~((v[t][..., 1] > 12.) & (v[t][..., 1] < 27)).all(1)]                 # what the socks hide would only poke through them
    area = np.linalg.norm(np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]), axis=1)
    t = t[area > 1e-4]
    size = 236
    m, t, uv = unwrap(v, t, 2, size)
    v = v[m]
    if (np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * normals_of(half, v[t].mean(1))).sum() < 0:
        t = t[:, ::-1]
    q = Part(v, t, uv, f.w_skin(v), coat, crease=60)
    q.size = size
    f.both(q)


skin()


# ------------------------------------------------------------ hooves
def hoof(x, z, S, bone, size=48):
    m = 9
    a = np.arange(m) / m * 2 * np.pi
    R = [np.stack([x + r * k * np.sin(a), np.full(m, y), z + dz - r * 1.12 * np.cos(a)], 1) for y, r, dz, k in ((12.5, 4.3, 2.5, 1.), (9.5, 4.7, 1.5, 1.), (0, 6.5, -.9, .96))]
    v, t = rings(np.array(R))

    def horn(q):
        y = q['p'][:, 1]
        an = np.arctan2(q['p'][:, 0], q['p'][:, 2] - z) * 5
        c = HOOF * photo('horn', an * 1.6, y * .5, 20) * (1 + .20 * (rand(np.floor(y / 1.5), 2.) - .5))[:, None]
        c = over(c, DARK, step(8.5, 10.5, y))
        return over(c, hexc('#3a2c1e'), step(4.5, 0, y + 3 * (noise(q['p'], .4) - .5)) * .7)
    f.both(made([(v, t, 0)], size, lambda X: f.weights(len(X), **{bone + '_R': 1.}), horn, crease=44))


hoof(FORE['hoof'][0], FORE['hoof'][2] - .5, 'R', 'hoof')
hoof(HIND['hhoof'][0], HIND['hhoof'][2] - .5, 'R', 'hhoof')


# ============================================================ what was knitted
def knit(u, v, base, rib=0.):
    """rows of stitches; rib: how much of an edge it is, where the stitches run in cords"""
    c = np.asarray(base, float) * (1 + (photo('wool', u, v, 40) - 1) * 1.0)
    row = np.floor(v / 1.25)
    c = c * (1 + .13 * (rand(row, np.floor(u / 2.5 + .5 * (row % 2))) - .5) + .07 * ((row % 2) * 2 - 1) * (1 - rib))[:, None]
    return c * (1 - rib * .42 * (((u / 2.5) % 1) < .42))[:, None]


def sock(bones, path, rad, colour, side=1, stripe=None, slack=1.32, low=0., name='', cols=8, rows=8, heel=None):
    """side: 1 right, -1 left. stripe: (colour, [from, to in cm from its upper edge] ...)"""
    P = limb(path, rad, 32, 40)
    t = np.linspace(0, 1, 40)
    H = np.maximum(step(.06, .0, t), step(.92, 1, t) * .9)[:, None] * np.ones(32)
    P = f.fall('sock' + name, P, True, hold=H, long=1 + (slack - 1) * (step(.10, .3, t) * step(1, .85, t))[:, None], bend=.0002, gap=.7, frames=110, g=620., own=1.0)

    def paint(a):
        u, v = a['u'], a['v']
        rib = step(5.2, 4.6, v)
        c = knit(u, v, colour, rib)
        for lo, hi in (stripe[1] if stripe else ()):
            c = pick((v > lo) & (v < hi), knit(u, v, stripe[0]), c)
        c = pick(np.abs(v - 5.4) < .4, c * .7, c)
        return over(worn(c, a, light=.30), hexc('#3a2b1c'), step(20, 6, a['p'][:, 1] + 6 * (noise(a['p'], .3) - .5)) * .62)
    top, bot = path[0][1], path[-1][1]
    j1, j2, j3 = (w[b + '_R'][1] for b in bones[1:])

    def ww(X):
        y = X[:, 1]
        k = [step(j1 + 4, j1 - 4, y), step(j2 + 3.5, j2 - 3.5, y), step(j3 + 3.2, j3 + 1., y)]
        return f.weights(len(X), **{bones[0] + '_R': 1 - k[0], bones[1] + '_R': k[0] - k[1], bones[2] + '_R': k[1] - k[2], bones[3] + '_R': k[2]})
    q = garment(P, True, cols, rows, paint, ww, hem='top', lip=.9, crease=70, dots=.92)
    if side > 0:
        f.put(q)
    else:
        f.mirror(q)
        o = f.parts[-1]
        del o.like


F, H = {k: V3(*v) for k, v in FORE.items()}, {k: V3(*v) for k, v in HIND.items()}
fore = lambda top: [F['knee'] + (0, top - F['knee'][1], 0), lerp(F['knee'], F['fet'], .35), lerp(F['knee'], F['fet'], .72), F['fet'] + (0, 0, .6), F['hoof'] + (0, 2.4, 1.4)]
hind = lambda top: [H['hock'] + (0, top - H['hock'][1], .3), lerp(H['hock'], H['het'], .35), lerp(H['hock'], H['het'], .72), H['het'] + (0, 0, .6), H['hhoof'] + (0, 2.4, 1.4)]
FB, HB = ('elbow', 'knee', 'fet', 'hoof'), ('stifle', 'hock', 'het', 'hhoof')
sock(FB, fore(39), (4.9, 4.7, 4.9, 5.3, 5.3), MUSTARD, 1, name='a')
sock(FB, fore(27), (6.0, 5.7, 5.7, 5.7, 5.4), RUST, -1, stripe=(OAT, [(6.5, 9), (12, 14.5)]), slack=1.75, name='b')                     # has slipped down
sock(HB, hind(45), (5.4, 5.0, 5.0, 5.4, 5.4), WOAD, 1, stripe=(OAT * .9, [(7, 8.8)]), name='c')
sock(HB, hind(42), (5.3, 5.0, 5.0, 5.4, 5.4), MOSS, -1, name='d')


# ============================================================ hair, in thick strands
def strand(points, rad, m=5, flat=.55, side=(1, 0, 0)):
    P, r = np.asarray(points, float), np.asarray(rad, float)
    k = np.linspace(0, 1, len(P))
    T = np.gradient(P, axis=0)
    R = []
    for i in range(len(P)):
        d = unit(T[i])
        x = unit(np.asarray(side, float) - d * (np.asarray(side, float) @ d))
        y = np.cross(d, x)
        a = np.arange(m) / m * 2 * np.pi + .4
        R.append(P[i] + r[i] * (np.cos(a)[:, None] * x + np.sin(a)[:, None] * y * flat))
    v, t = rings(np.array(R))
    own = np.concatenate([np.stack([np.repeat(np.arange(len(P)) * 1., m), np.tile(np.arange(m) * 1., len(P)), np.zeros(len(P) * m)], 1), [[0, 0, 0], [len(P) - 1, 0, 0]]])
    return v, t, own


def hairy(along):
    def paint(a):
        p = a['p']
        u, v = (p[:, 0] * 1.2 + p[:, 2], p[:, 1]) if along == 'y' else (p[:, 1], p[:, 2])
        c = HAIR * photo('hair', u * 1.5 + a['id'] * 7, v, 34) ** 1.7 * (1 + .5 * (rand(a['id'], 4.) - .4))[:, None]
        return over(c, hexc('#6b5136'), step(.62, .8, noise.fbm(p * [1, .25, 1] + 20, .3, 2)) * .5)
    return paint


# the mane: what looks out from under the hood
r2 = np.random.default_rng(9)
mane = []
crest = [V3(0, 149.6, -48.2), V3(0, 148.4, -46.6), V3(0, 146.6, -44.0), V3(0, 144.6, -40.5), V3(0, 143.0, -37)]
for i in range(8):
    k = i / 7
    c = curve(np.linspace(0, 1, 5), np.array(crest), k)
    l = (21 - 10 * k) * (.85 + .3 * r2.random())
    side = 1 if i % 4 != 3 else -1
    z = r2.normal() * 1.0
    path = [c + (-1.8 * side, -2.5, 0), c + (0, 1.6, 0), c + (side * 5.5, -2.0, z), c + (side * 9.8, -.52 * l, z * 2 + 1.0), c + (side * 11.4, -l, z * 3 + 1.5)]
    path[2:] = list(f.on(np.array(path[2:]), 1.2))
    mane.append((*strand(path, (2.2, 3.0, 3.1, 2.3, .2), 4, .42, (0, 0, 1)), i))
f.put(made([(v, t, i, o) for v, t, o, i in mane], 96, lambda X: f.w_neck(X * [0, 1, 1]), hairy('y'), crease=62))

# ------------------------------------------------------------ the hood. Row by row: over the head, under it, half as wide above and below, shape
def Y(y, z):
    return V3(0, y, z)


HOOD = [(A(9, 3), A(55, -3), 8.8, 6.6, 2.2, 2.6), (A(4.0, 9.0), A(60.5, 3.6), 11.6, 9.0, 2.2, 2.8), (A(1.8, 13.6), A(64.0, 8.6), 13.0, 10.6, 2.2, 2.9), (A(-2.6, 14.0), A(68.6, 6.6), 14.6, 12.2, 2.2, 2.9),
        (A(-6.4, 9.8), A(70.0, -1.5), 14.8, 11.8, 2.2, 2.7), (A(-8.4, 4.0), A(63.5, -9.5), 14.4, 10.6, 2.1, 2.5), (A(-9.4, -2.6), A(48, -16.0), 13.8, 10.2, 2.1, 2.3), (A(-9.0, -9.5), Y(138.5, -96), 12.8, 10.2, 2.0, 2.1),
        (Y(166, -69), Y(129, -90), 12.4, 11.4, 2.0, 2.0), (Y(158.5, -59), Y(121, -84), 13.4, 13.2, 2.0, 2.0), (Y(151, -50), Y(113, -77.5), 15.2, 15.4, 2.0, 2.0)]


def hood():
    nu, nv = 96, 72
    T = np.array([np.concatenate([a, b, [p, q, k, l]]) for a, b, p, q, k, l in HOOD])
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(T[:, [1, 2, 4, 5]], axis=0), axis=1) * .55 + 1.4)])
    Q = curve(k, T, np.linspace(0, k[-1], nv))
    r = np.interp(np.linspace(0, k[-1], nv), k, np.arange(len(T)))
    a = np.arange(nu) / nu * 2 * np.pi
    s, c = np.sin(a), -np.cos(a)                                           # column 0 is under the chin
    P = []
    for q in Q:
        up, lo, wu, wl, eu, el = q[:3], q[3:6], *q[6:10]
        h = (c + 1) / 2
        wide = lerp(wl, wu, step(.05, .75, h))
        e = np.where(c > 0, eu, el)
        x = wide * np.sign(s) * (1 - np.abs(c) ** e) ** (1 / e)
        P.append(np.where(np.abs(s) < 1e-9, 0, x)[:, None] * V3(1, 0, 0) + lo + (up - lo) * h[:, None])
    P = np.array(P)
    # cheeks: full above the jaw, slack below it
    rim = step(3.4, 2.4, r)
    hem = step(9.2, 10., r)
    hold = np.maximum(np.maximum(rim * .97, .16), hem * .10)[:, None] * np.ones(nu)
    much = lambda k: (1 + k * (1 - rim) * step(3.2, 5.5, r))[:, None]
    P = f.fall('hood', P, True, hold=hold, wide=much(.05), long=much(.10), frames=130, bend=.00016, gap=.9, own=0., wind=25., g=640.)
    at = np.interp
    L = nv - 1
    rr = lambda t: at(t * L, np.arange(nv), r)
    edge = [float(np.interp(z, r, np.linspace(0, 1, nv))) for z in (3.1, 9.45)]

    def paint(a):
        u, v, t = a['u'], a['v'], a['t'] / L
        rib = np.maximum(step(edge[0] + .004, edge[0] - .004, t), step(edge[1] - .004, edge[1] + .004, t))
        c = knit(u, v, OAT, rib)
        low = step(edge[1] - .115, edge[1] - .110, t) * step(edge[1] - .045, edge[1] - .050, t)                  # one band round the neck
        c = pick(low > .5, knit(u, v, RUST), c)
        c = pick((np.abs(t - edge[0]) < .006) | (np.abs(t - edge[1]) < .006), c * .62, c)
        c = c * (.86 + .26 * noise.fbm(a['p'] + 9, .06, 3))[:, None]
        c = over(c, hexc('#5d4a34'), step(.60, .74, noise.fbm(a['p'] + 55, .09, 3)) * .5)                          # hay dust and old soup
        return worn(c, a, light=.34)

    def ww(X):
        # behind the poll it goes over to the neck
        N = f.w_neck(X)
        s, t = (X - HEAD) @ AXIS, (X - HEAD) @ FRONT
        on = np.maximum(step(-17, -8, t), step(26, 40, s) * step(-24, -14, t))
        W = N * (1 - on[:, None]) + f.weights(len(X), head=1.) * on[:, None]
        jaw = step(-2, -9, t + .10 * (s - 40)) * step(16, 34, s) * .8
        jaw = np.maximum(jaw, step(52, 64, s) * step(12, 4, t)) * on
        return W * (1 - jaw[:, None]) + f.weights(len(X), jaw=1.) * jaw[:, None]
    q = f.wear(P, True, 18, 15, paint, ww, hem='bottom', lip=1.6, tight=.1, dots=.95, keep_rows=[int(np.argmin(np.abs(r - z))) for z in (1, 2, 3)],
               shade=lambda X, s, t: at(rr(t), [0, 1, 1.9, 2.4], [0, .30, .92, 1]), glow=lambda X, s, t: at(rr(t), [0, 1, 2, 3, 4], [0, 1., .7, .14, 0]))
    # what is in the hood: nothing
    R0 = P[0][::8]
    m = R0.mean(0)
    n = len(R0)
    v = np.concatenate([m + (R0 - m) * 1.14 - FRONT * .7, m + (R0 - m) * .62 + FRONT * 4.2, [m + FRONT * 5.4]])
    i = np.arange(n)
    j = (i + 1) % n
    t = np.concatenate([np.stack([i, j, j + n], 1), np.stack([i, j + n, i + n], 1), np.stack([i + n, j + n, np.full(n, 2 * n)], 1)])
    if np.cross(v[t[0, 1]] - v[t[0, 0]], v[t[0, 2]] - v[t[0, 0]]) @ FRONT < 0:
        t = t[:, ::-1]
    f.parts.append(Part(v, t, np.zeros((len(v), 2)), ww(v), None, shade=0.))
    return P


hood()


# ------------------------------------------------------------ its ears, each in a sleeve of its own
def ear(side, hangs=False):
    """standing up, or fallen over to the side halfway"""
    base = A(-6.5, 3.5, 6.4)
    if hangs:
        path = [(-1.5, -2.5, 0), (1.6, 3, -.2), (4.8, 7.4, -.8), (9.0, 7.8, -1.6), (12.4, 3.4, -2.2), (13.6, -2.6, -2.4)]
        size = [(4.3, 3.4), (4.6, 3.2), (4.4, 2.6), (4.0, 2.2), (3.0, 1.8), (1.0, .9)]
    else:
        path = [(-.6, -2.5, 0), (.8, 3, 0), (2.2, 8.5, -.3), (3.4, 13.5, -.9), (4.5, 18.4, -1.8)]
        size = [(4.4, 3.4), (4.7, 3.3), (4.4, 2.8), (3.1, 2.1), (1.1, 1.0)]
    C = base + np.array(path, float)
    T = np.gradient(C, axis=0)
    m = 7
    g = np.arange(m) / m * 2 * np.pi
    R, own = [], []
    for c, d, (r, deep), h in zip(C, T, size, (-2.5, 3, 8.5, 13.5, 16.5, 20) if hangs else (-2.5, 3, 8.5, 13.5, 18.4)):
        d = unit(d)
        z = unit(V3(0, 0, -1) - d * (V3(0, 0, -1) @ d))                    # where its hollow side looks
        x = np.cross(d, z)
        R.append(c + (r * np.sin(g))[:, None] * x + (deep * np.cos(g) * np.where(np.cos(g) > .6, .45, 1.))[:, None] * z)
        own.append(np.stack([r * np.sin(g), np.full(m, h), deep * np.cos(g)], 1))
    v, t = rings(np.array(R))
    own = np.concatenate([np.concatenate(own), [[0, own[0][0, 1], 0], [0, own[-1][0, 1], 0]]])

    def wool(q):
        x, h, z = q['q'].T
        c = knit(np.arctan2(x, z) * 4.4, h, OAT)
        c = pick((z > .4) & (np.abs(x) < 2.7 - .11 * h) & (h > 1), c * [.46, .40, .37], c)
        return pick(h > 14.6, knit(x, h, RUST), c)
    q = made([(v, t, 0, own)], 58, lambda X: f.weights(len(X), ear_R=1.), wool, crease=62)
    if side > 0:
        f.put(q)
    else:
        f.mirror(q)
        del f.parts[-1].like


ear(1), ear(-1, True)


# ------------------------------------------------------------ and more hair: over the forehead, and the tail
r1 = np.random.default_rng(5)
fore_ = []
for i, x in enumerate((-4.6, 4.2, -1.6, 1.4)):
    g = .8 + .35 * r1.random()
    fore_.append((*strand([A(-7.5, 9, x * .7), A(-3.8, 15.6, x), A(3, 16.6, x * 1.35), A(10.5 * g, 14.6, x * 1.55), A(17 * g, 13.4, x * 1.4)], (1.6, 2.5, 2.3, 1.5, .15), 4, .5), i))
f.put(made([(v, t, i, o) for v, t, o, i in fore_], 62, lambda X: f.weights(len(X), head=step(9, 2, (X - HEAD) @ AXIS), forelock=1 - step(9, 2, (X - HEAD) @ AXIS)), hairy('y'), crease=62))

TAIL = np.array([(0, 129.5, 64), (0, 131.5, 72), (0, 125, 79.5), (0, 108, 83), (0, 86, 83), (0, 64, 81), (0, 46, 79)], float)
tail = [(*strand(TAIL, (2.6, 3.4, 4.6, 6.4, 7.2, 5.6, .4), 7, .8), 0)]
for i, (x, z, l, s) in enumerate(((-4.6, 1.5, 8, .15), (4.8, .5, 5, .12), (.5, 4.2, 14, .1), (-1.5, -3.5, 2, .2), (2.6, -2.0, 12, 0))):
    P = curve(np.linspace(0, 1, 7), TAIL, np.linspace(.36 + s, 1, 5)) + np.outer([.4, 1, 1.15, 1.2, 1.1], (x, 0, z)) - np.outer([0, 0, .2, .6, 1.], (0, l, 0))
    tail.append((*strand(P, (1.6, 3.2, 3.6, 2.8, .2), 4, .6), i + 1))


def w_tail(X):
    y = np.where(X[:, 2] < 71, 134, X[:, 1])
    k = [step(125, 114, y), step(106, 94, y), step(86, 72, y)]
    root = step(66, 71, X[:, 2])
    return f.weights(len(X), body=1 - root, tail_0=root * (1 - k[0]), tail_1=root * (k[0] - k[1]), tail_2=root * (k[1] - k[2]), tail_3=root * k[2])


f.put(made([(v, t, i, o) for v, t, o, i in tail], 104, w_tail, hairy('y'), crease=62))


# ============================================================ what can be taken off
def collar():
    """what it pulls the cart with: a stuffed leather ring, two bent pieces of ash on it, and the rope that goes to the cart, coiled up for the evening"""
    mid, up = V3(0, 122.5, -49), V3(0, 26.0, 10.5)
    g = np.arange(26) / 26 * 2 * np.pi
    ring = lambda g, k=1.: mid + np.cos(g)[:, None] * up * k + np.sin(g)[:, None] * V3(15.5 * k, 0, 0) * (1 - .16 * np.cos(g))[:, None]
    fat = lambda g: 3.5 + 1.5 * (1 - np.cos(g)) / 2 + .7 * np.abs(np.sin(g))
    C = f.on(ring(g), 0.)
    C = (np.roll(C, 1, 0) + 2 * C + np.roll(C, -1, 0)) / 4
    away = C - mid
    away -= np.outer(away @ unit(np.cross(up, (1, 0, 0))), unit(np.cross(up, (1, 0, 0))))
    away /= np.linalg.norm(away, axis=1, keepdims=True)
    C = C + away * (fat(g) * .62)[:, None]
    ahead = unit(np.cross(up, (1, 0, 0)))
    ahead = ahead if ahead[2] < 0 else -ahead
    m = 6
    q = np.arange(m) / m * 2 * np.pi + .5
    R = C[:, None] + fat(g)[:, None, None] * (np.cos(q)[None, :, None] * away[:, None] * .92 + np.sin(q)[None, :, None] * ahead * 1.05)
    n = len(g)
    v = R.reshape(-1, 3)
    i, k = np.meshgrid(np.arange(n), np.arange(m), indexing='ij')
    a, b, c, d = i * m + k, i * m + (k + 1) % m, (i + 1) % n * m + (k + 1) % m, (i + 1) % n * m + k
    t = np.concatenate([np.stack([a, b, c], -1).reshape(-1, 3), np.stack([a, c, d], -1).reshape(-1, 3)])
    own = np.stack([np.repeat(np.degrees(g), m), np.tile(q, n), np.zeros(n * m)], 1)
    if (np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]]) * (v[t].mean(1) - C[t[:, 0] // m])).sum() < 0:
        t = t[:, ::-1]
    bits = [(v, t, 0, own)]
    put = lambda i, x: bits.append((x[0], x[1], i, x[2]))
    for s in (1, -1):                                                      # the wood
        h = np.radians(np.linspace(8, 150, 9)) * s
        P = np.stack([np.interp(h % (2 * np.pi), np.append(g, 2 * np.pi), np.append(C[:, j], C[0, j])) for j in range(3)], 1)
        o = P - mid
        o -= np.outer(o @ ahead, ahead)
        o /= np.linalg.norm(o, axis=1, keepdims=True)
        P = P + ahead * 3.6 + o * (fat(h) * .80)[:, None]
        P[0] = P[1] + unit(up + V3(5.5 * s, 0, 0)) * 11.5                    # its end stands up beside the neck
        put(1, strand(P, (1.5, 1.9, 2.1, 2.2, 2.3, 2.3, 2.2, 2.0, 1.5), 5, .75, tuple(o[4])))
        v, t, o_ = spun([(.0, -1.9), (1.7, -1.2), (2.1, .2), (1.4, 1.6), (0, 2.1)], 6, P[0] + unit(up) * 1.4)
        put(2, (v, t, o_))
        e = np.linspace(0, 2 * np.pi, 9)
        at = P[5] + V3(2.2 * s, -1.0, 1.0)
        put(2, rope(at + np.stack([np.zeros(9) + .4 * s, 2.5 * np.cos(e), 2.5 * np.sin(e)], 1), .75, 4))
        if s > 0:                                                           # three loops of rope
            for j, (dy, dz, r) in enumerate(((-10.5, .8, 8.6), (-12.0, 2.6, 9.6), (-11.0, -1.4, 9.0))):
                e = np.linspace(0, 2 * np.pi, 15)
                put(3, rope(at + V3(1.0 + 1.1 * j, dy, dz) + np.stack([1.4 * np.sin(e * 2 + j) + 1.2 * np.cos(e), 1.12 * r * np.cos(e), .52 * r * np.sin(e)], 1), 1.0, 4))

    def paint(a):
        p, q, i = a['p'], a['q'], a['id']
        c = leather(p, a['n'], hexc('#54382a'), 'leather_old', sq=.08)
        c = pick((q[:, 0] / 6.2) % 1 < .16, c * .66, c)                      # stitched all round
        c = pick((np.abs(q[:, 0] - 222) < 11 + 4 * noise(p, .5)) & (np.sin(q[:, 1]) > .1), hexc('#a68c50') * photo('thatch', p[:, 1], p[:, 0], 20), c)      # burst open: straw
        c = pick(np.abs(i - 1) < .3, hexc('#8a6a45') * photo('planks', p[:, 0] + p[:, 2], p[:, 1], 40), c)
        c = pick(np.abs(i - 2) < .3, iron(p, a['n'], IRON_), c)
        return pick(i > 2.5, twisted(q, hexc('#a08455')), c)
    q = made(bits, 122, lambda X: lerp(f.w_neck(X), f.weights(len(X), front=1.), .72), paint, crease=50)
    q.mesh = 'Collar'
    f.put(q)


IRON_ = hexc('#77716a')
collar()


def blanket():
    nu, nv = 100, 74
    a = np.radians(np.linspace(-128, 128, nu))
    P = []
    for z in np.linspace(-32, 58, nv):
        top, bot, half_ = (float(curve(TRUNK[:, 0], TRUNK[:, k], z)) for k in (1, 2, 3))
        wide = max(half_, 20.) + 5.
        c = V3(0, top - 24, z)
        x = np.sin(a) * wide
        y = np.where(np.cos(a) > 0, np.cos(a) * 28, np.cos(a) * 30)
        P.append(np.stack([np.where(np.abs(a) > np.pi / 2, np.sign(a) * wide, x), c[1] + y, np.full(nu, z)], 1))
    P = np.array(P)
    down = np.clip((np.abs(a) - np.radians(60)) / np.radians(68), 0, 1)[None]                    # hangs in folds from the ribs on
    z = np.linspace(0, 1, nv)[:, None]
    wave = np.sin(z * 21 + 1.1 * np.sin(z * 9) + .9 * np.sign(a)[None]) + .5 * np.sin(z * 34 + 2 * np.sign(a)[None])
    P[..., 0] += np.sign(a)[None] * wave * down ** 1.5 * 3.4
    mid = np.exp(-(np.linspace(-1, 1, nu) / .10) ** 2)[None] * np.ones((nv, 1)) * .10
    P = f.fall('blanket', P, False, hold=mid, wide=1.0, long=1.10, bend=.006, gap=1.5, frames=240, g=900.)

    def paint(a):
        u, v = a['u'], a['v']                                              # u: from one side over the back to the other, v: from the neck to the tail
        c = woven(u, v, WOAD * 1.02, 'wool', 44, 1.1, check=.07)
        e = np.minimum(v, a['t'] * 0 + long - v)
        for lo, hi, k in ((5, 8, OAT * .92), (9.6, 10.8, RUST * 1.05), (12.4, 15.4, OAT * .92)):
            c = pick((e > lo) & (e < hi), woven(u, v, k, 'wool', 44), c)
        s = noise.fbm(a['p'] + 12, .05, 3)
        c = over(c, hexc('#7a6a4c'), step(.60, .78, s) * .35)
        return worn(c, a, light=.32)
    long = float(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1).sum())

    def ww(X):
        q = X.copy()
        q[:, 0] *= .93
        W = f.w_skin(q)
        d = step(112, 90, X[:, 1]) * .85
        r = X[:, 0] > 0
        return W * (1 - d[:, None]) + f.weights(len(X), flap_R=d * r, flap_L=d * ~r)
    q = garment(P, False, 16, 14, paint, ww, hem='sides', lip=1.0, tight=.3, dots=.92)
    q.mesh = 'Blanket'
    f.put(q)
    f.under.cloth(P, False, .8)


blanket()
f.save(OUT)

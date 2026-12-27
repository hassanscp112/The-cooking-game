"""What the people of the village hold: one file, every thing a mesh of its own, all on one picture.
    python3 village/things.py ../../game/assets/travelers/
Everything is given as it lies in a fist: zero in the middle of the grip, +Y out at the thumb's side, -Z where the knuckles look. Villager.fist() in
the game puts it there. Cleaver, water bucket and all food are the game's own and not made again here."""
from people import *

f = Folk('village_things')
TIN, IRON_, CU = hexc('#6f7571'), hexc('#5c5853'), hexc('#a8643a')
BRICK, OAT, TEAL, MUST, PLUM = hexc('#83402c'), hexc('#a3936f'), hexc('#48635f'), hexc('#9c7430'), hexc('#70494f')


def thing(name, bits, size, paint, crease=42):
    q = f.put(made(bits, size, lambda X: f.weights(len(X), hips=1.), paint, crease=crease))
    q.mesh = name


# ------------------------------------------------------------ the small watering can. Hangs from its handle, the spout goes ahead
Rz = np.array([[1., 0, 0], [0, 0, -1.], [0, 1., 0]])                      # what stands along Y stands along Z
low = V3(0, -1, -21)
v, t, _ = spun([(.05, 0), (6.6, 0), (6.9, .6), (6.3, 10.6), (5.0, 12.2), (3.6, 12.6), (3.3, 12.0), (.05, 9.0)], 10)
bits = [(v @ Rz.T + low, t, 0, v)]
bits.append((*tube([V3(0, -7.6, -12), V3(0, -9.6, -5), V3(0, -6.2, -.4), V3(0, 0, .3), V3(0, 5, -1.4), V3(0, 5.4, -9.0)], [.7, .75, .85, .95, .8, .7], 5, (1, 0, 0))[:2], 1))
# a neck like a goose: whoever has a garden on its own head has to reach over it
sp = [V3(0, 4.6, -18.5), V3(0, 10.8, -17), V3(0, 13.6, -6), V3(0, 13.4, 12), V3(0, 12.4, 32), V3(0, 12.2, 50), V3(0, 14.4, 59.5), V3(0, 18.4, 62.6), V3(0, 22, 59.6)]
bits.append((*tube(sp, [1.8, 1.5, 1.2, 1.1, 1.0, .95, .9, .9, .95], 6, (1, 0, 0))[:2], 2))
d = unit(V3(0, .40, -.92))
v, t, _ = spun([(.05, -1.4), (1.1, -1.2), (2.9, 1.6), (3.0, 2.3), (.05, 2.9)], 9)
bits.append((v @ frame(V3(1, 0, 0), d).T + sp[-1] + d * 1., t, 3, v))
bits.append((*tube([V3(0, 5.6, -11.0), V3(0, 13.6, -12.4)], .45, 4, (1, 0, 0))[:2], 1))


def can(a):
    i, q = a['id'], a['q']
    c = smithed(a['p'], a['n'], TIN, 'rust', 22, .45)
    c = over(c, hexc('#5d6f58'), step(.52, .70, noise.fbm(a['p'] + 3, .16, 3)) * .55)                 # green paint, most of it gone
    c = over(c, hexc('#6d4429'), step(.60, .72, noise.fbm(a['p'] + 40, .19, 3)) * .7)
    c = pick((i < .5) & (np.abs(q[:, 1] - 3.2) < .35), c * .55, c)
    c = pick((i < .5) & (q[:, 1] > 8.6) & (np.hypot(q[:, 0], q[:, 2]) < 3.3), hexc('#15181a'), c)
    c = pick(np.abs(i - 1) < .3, smithed(a['p'], a['n'], TIN * .85, 'rust', 20), c)
    r = np.hypot(q[:, 0], q[:, 2])
    holes = (np.abs(i - 3) < .3) & (q[:, 1] > 2.2) & (r < 2.6) & ((q[:, 0] % 1.1) < .5) & ((q[:, 2] % 1.1) < .5)
    c = pick(np.abs(i - 3) < .3, smithed(a['p'], a['n'], hexc('#8a7a4e'), 'rust', 20), c)
    return pick(holes, hexc('#17191a'), c)


thing('Can', bits, 132, can)

# ------------------------------------------------------------ the butcher's whetstone, worn hollow in the middle. It lies along the fingers
g = np.linspace(-1, 1, 6)
ring = [np.array([[x * w_, y_, 5.2 * z] for x, y_ in ((-1, 0), (1, 0), (1, 1.9 - .75 * (1 - z * z)), (-1, 1.9 - .75 * (1 - z * z)))]) for z in g for w_ in (1.75,)]
V_, F_ = np.concatenate(ring), [[0, 1, 2], [0, 2, 3], [20, 22, 21], [20, 23, 22]]
for i in range(5):
    for j in range(4):
        k = (j + 1) % 4
        F_ += [[i * 4 + j, i * 4 + 4 + j, i * 4 + 4 + k], [i * 4 + j, i * 4 + 4 + k, i * 4 + k]]
F_ = np.array(F_)
if np.einsum('ij,ij->', np.cross(V_[F_[:, 1]] - V_[F_[:, 0]], V_[F_[:, 2]] - V_[F_[:, 0]]), V_[F_].mean(1) - V_.mean(0)) < 0:
    F_ = F_[:, ::-1]
thing('Stone', [(V_, F_, 0)], 40, lambda a: hexc('#7d7c74') * np.where(a['p'][:, 1] > .9, 1.1, .8)[:, None] * (.8 + .4 * noise.fbm(a['p'], .5, 3))[:, None], crease=30)

# ------------------------------------------------------------ the coppersmith's mallet: a head like a pear, cut from one piece
bits = [(*tube([V3(0, -9, 0), V3(0, 0, 0), V3(0, 9, 0), V3(0, 17, 0)], [1.25, 1.1, 1.0, 1.15], 6, (1, 0, 0))[:2], 0)]
v, t, o = spun([(.05, -5.6), (2.6, -5.0), (4.3, -2.2), (4.6, .8), (3.6, 4.4), (1.9, 6.8), (.05, 7.4)], 9)
bits.append((v @ frame(V3(1, 0, 0), unit(V3(0, .42, -1))).T + V3(0, 18.6, -1.6), t, 1, v))
thing('Mallet', bits, 72, lambda a: pick(a['id'] < .5, wood(a['p'], WOOD * .8), wood(a['q'], hexc('#a07c4e'), 'planks', 26) * np.where(np.abs(a['q'][:, 1] + 3.4) < .3, .55, 1.)[:, None]))

# ------------------------------------------------------------ a copper pan with a dent in it
bits = [(*tube([V3(.3, -8.6, 0), V3(0, 0, 0), V3(.2, 8, 0), V3(1.6, 13.4, 0)], [1.05, .85, .8, 1.0], 6, (0, 0, 1), squash=.6)[:2], 0)]
v, t, _ = spun([(.05, 2.2), (9.4, 2.2), (11.0, 1.2), (12.4, -4.4), (11.8, -4.5), (10.2, .8), (.05, 1.3)], 14)
dent = np.exp(-((v[:, 0] - 3.) ** 2 + (v[:, 2] + 2.) ** 2) / 14.)
v[:, 1] -= 1.8 * dent * (v[:, 1] > .5)
Rx = np.array([[0, -1., 0], [1., 0, 0], [0, 0, 1.]])                     # its bottom looks to -X: up, when it is held from above
bits.append((v @ Rx.T + V3(1.8, 24.6, 0), t, 1, v))


def pan(a):
    q = a['q']
    c = smithed(a['p'], a['n'], CU, 'rust', 24, .55)
    r = np.hypot(q[:, 0], q[:, 2])
    c = pick((np.abs((r % 2.1) - 1.) < .28) & (q[:, 1] > 1.6), c * .84, c)
    c = over(c, hexc('#231c18'), step(6., 11.5, r) * step(2.6, -3., q[:, 1]) * .5 + .45 * step(.52, .7, noise.fbm(a['p'], .2, 2)) * (q[:, 1] > 0))
    c = pick(q[:, 1] < -.0, over(c, hexc('#b9b3a4'), np.full(len(r), .35)), c)
    return pick(a['id'] < .5, smithed(a['p'], a['n'], IRON_), c)


thing('Pan', bits, 100, pan)

# ------------------------------------------------------------ crocheting: one hook of wood, what hangs from it, and the scarf that is done already, in a basket
bits = [(*tube([V3(0, -6.4, 0), V3(0, 2, 0), V3(0, 7.6, 0), V3(0, 9.4, -.2), V3(0, 10.0, -1.1)], [.75, .62, .48, .42, .3], 5, (1, 0, 0))[:2], 0)]
thing('Hook', bits, 34, lambda a: wood(a['p'], hexc('#b08a58')))
BANDS = np.array([BRICK, OAT, TEAL, MUST, PLUM])


def bands(u, v):
    i = np.floor(v / 7.).astype(int)
    c = knit(u, v, BANDS[i % 5], 2.4)
    return pick((v / 7.) % 1 < .08, c * .6, c)


def strip(path, wide, thick=1.1, n=3, side=V3(1, 0, 0), wave=0.):
    """a knitted band along a path, flat across `side`"""
    P = np.asarray(path, float)
    k = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
    T = np.gradient(P, axis=0)
    X, Q, F = [], [], []
    for j, (p, d) in enumerate(zip(P, T)):
        nrm = unit(np.cross(d, side))
        for i in range(n + 1):
            u = 2 * i / n - 1
            for s in (0, 1):
                e = p + side * u * wide + nrm * ((s - .5) * thick * (1 - .7 * abs(u)) + wave * np.sin(j * 1.7 + u * 2.))
                X.append(e), Q.append((u * wide, k[j], s))
    a = 2 * (n + 1)
    at = lambda j, i, s: j * a + i * 2 + s
    for j in range(len(P) - 1):
        for i in range(n):
            for s in (0, 1):
                q = [at(j, i, s), at(j, i + 1, s), at(j + 1, i + 1, s), at(j + 1, i, s)]
                F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]] if s else [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
        for i in (0, n):
            q = [at(j, i, 0), at(j, i, 1), at(j + 1, i, 1), at(j + 1, i, 0)]
            F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]] if i else [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
    for j in (0, len(P) - 1):
        for i in range(n):
            q = [at(j, i, 0), at(j, i + 1, 0), at(j, i + 1, 1), at(j, i, 1)]
            F += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]] if j else [[q[0], q[2], q[1]], [q[0], q[3], q[2]]]
    return np.array(X), np.array(F), np.array(Q)


# the piece it works on hangs between its hands: Y goes across the lap to the other hand, -Z down
v, t, q = strip([V3(0, 6., .6), V3(.4, 6.4, -6), V3(-1.2, 6., -12.), V3(-4.4, 6.4, -17.5), V3(-5.6, 6.4, -23)], 6.2, side=V3(0, 1, 0))
thing('Work', [(v, t, 0, q)], 70, lambda a: worn(bands(a['q'][:, 0], a['q'][:, 1]), dict(p=a['p'])), crease=60)

# the basket stands on the ground beside it: zero below its middle
v, t, _ = spun([(.05, 0), (12.6, 0), (15.8, 6), (17.2, 12.6), (18.2, 13.6), (17.0, 14.2), (15.6, 12.), (14.6, 9.), (.05, 8.6)], 13)
bits = [(v, t, 0, v)]
for i, (x, y, z, r) in enumerate(((-6.4, 12.4, 5.0, 6.4), (6.8, 11.8, 5.6, 5.6), (.6, 13.0, -7.4, 6.0))):
    v, t, o = spun([(.05, -r), (r * .7, -r * .7), (r, 0), (r * .7, r * .7), (.05, r)], 8)
    bits.append((v @ frame(unit(V3(1, .4 * i, .7 - i))).T + V3(x, y, z), t, 1 + i, o))
path = [V3(4, 12, 1), V3(9, 16.8, -4), V3(15, 17.4, -8.6), V3(19.6, 14.6, -11.6), V3(22.0, 7.4, -13.6), V3(23.6, 1.6, -15.2), V3(29, .9, -17.8), V3(35, 1.8, -17.4), V3(38, 3.6, -14.4), V3(34, 4.0, -10.6), V3(28, 3.2, -9.8), V3(24.6, 4.6, -7.), V3(29, 6.2, -5.2), V3(35, 5.2, -5.6), V3(41, 1.4, -4.4), V3(47, .8, -1.6)]
v, t, q = strip(path, 6.0, side=unit(V3(.3, 0, 1)), n=2)
bits.append((v, t, 9, q))


def basket(a):
    i, q = a['id'], a['q']
    an = np.arctan2(q[:, 0], q[:, 2]) * 15
    y = np.where(np.abs(q[:, 1]) < .3, np.hypot(q[:, 0], q[:, 2]), q[:, 1])
    weave = np.where(((np.floor(an / 2.6) + np.floor(y / 1.7)) % 2) < .5, 1.08, .74) * np.where((y / 1.7) % 1 < .2, .6, 1.)
    c = hexc('#8a6a42') * photo('wicker', an, y, 26) ** .6 * weave[:, None]
    c = over(c, hexc('#241a12'), (np.hypot(q[:, 0], q[:, 2]) < 14.8) * (q[:, 1] > 8.) * (i < .5) * .85)
    for j, col in enumerate((BRICK, TEAL, MUST)):
        s = (q[:, 1] * .8 + q[:, 0] * .55 + q[:, 2] * .2) / 1.25
        c = pick(np.abs(i - 1 - j) < .3, col * photo('wool', q[:, 0], q[:, 1], 24) * np.where(s % 1 < .3, .58, 1.05)[:, None], c)
    return pick(i > 8.5, bands(q[:, 0], q[:, 1]), c)


thing('Basket', bits, 150, basket, crease=50)

# ------------------------------------------------------------ the leaf rake: a fan of hazel rods, spread and bent at their ends
bits = [(*tube([V3(0, -52, 0), V3(.6, -10, .5), V3(-.4, 40, 0), V3(0, 86, 0)], [1.25, 1.35, 1.2, 1.1], 6, (1, 0, 0))[:2], 0)]
for i in range(9):
    s = i / 4 - 1
    a_ = s * .62
    p0 = V3(s * .9, 80, 0)
    d_ = V3(np.sin(a_), np.cos(a_), 0)
    L_ = 33 - 3.5 * s * s
    bits.append((*tube([p0, p0 + d_ * L_ * .62, p0 + d_ * L_, p0 + d_ * (L_ + 1.4) + V3(0, 0, -4.6)], [.62, .55, .5, .28], 3, (1, 0, 0))[:2], 1))
g = np.linspace(-.60, .60, 8)
bits.append((*tube([V3(np.sin(x) * 17.4, 80 + np.cos(x) * 17.4, .8) for x in g], .55, 4, (0, 0, 1))[:2], 2))
bits.append((*tube([V3(0, 79.6, 0), V3(0, 84.4, 0)], 2.1, 7, (1, 0, 0))[:2], 2))
thing('Fan', bits, 92, lambda a: pick(a['id'] > 1.5, STRING * np.where(((a['p'][:, 0] + a['p'][:, 1]) / 1.0) % 1 < .35, .5, .85)[:, None], pick(a['id'] > .5, wood(a['p'], hexc('#7b5a36')), over(wood(a['p'], hexc('#8d6e48')), hexc('#5b452e'), np.exp(-(a['p'][:, 1] / 9.) ** 2) * .6))))

# ------------------------------------------------------------ for the children: the hoop of a barrel, rolling (it stands upright, zero in its middle, its axle along X), and a stick
g = np.linspace(0, 2 * np.pi, 25)[:-1]
s, c = np.sin(g), np.cos(g)
R_ = [np.stack([np.full(24, x), r * c, r * s], 1) for x, r in ((-1.7, 27.4), (-1.7, 28.), (1.7, 28.), (1.7, 27.4))]
V_, F_ = np.concatenate(R_), []
for a_ in range(4):
    b_ = (a_ + 1) % 4
    for i in range(24):
        j = (i + 1) % 24
        F_ += [[a_ * 24 + i, a_ * 24 + j, b_ * 24 + j], [a_ * 24 + i, b_ * 24 + j, b_ * 24 + i]]


def hoop(a):
    g_ = np.arctan2(a['p'][:, 2], a['p'][:, 1]) * 28
    e = smithed(np.stack([g_, a['p'][:, 0], a['p'][:, 0] * 0], 1), np.tile([0, 0, 1.], (len(g_), 1)), IRON_, 'rust', 24)
    e = over(e, hexc('#7d4a2a'), step(.5, .68, noise.fbm(a['p'] + 9, .12, 3)) * .7)
    return pick(np.hypot(g_ - 20, a['p'][:, 0]) < .8, hexc('#a39d92'), e)


thing('Hoop', [(V_, np.array(F_), 0)], 110, hoop, crease=40)
thing('Stick', [(*tube([V3(0, -5, 0), V3(.4, 8, .3), V3(-.3, 22, 0), V3(.2, 34, .4)], [.9, .85, .75, .6], 5, (1, 0, 0))[:2], 0)], 40, lambda a: wood(a['p'], hexc('#7f6140')))
# ------------------------------------------------------------ what the raker rakes: one leaf, and the heap it never finishes
LEAVES = [hexc(c) for c in ('#8a4a22', '#a3642a', '#7a3a26', '#9a7a34', '#6b4a2c')]


def leaves(places, size, under=()):
    bits = list(under)
    for i, (p, d, n, sz) in enumerate(places):
        v, t, o = maple(p, d, n, sz, cup=.24, plain=i % 4 == 3)
        bits.append((v, t, i, o))
    thing('Heap' if under else 'Leaf', bits, size, lambda a: pick(a['id'] < -.5, photo('autumn', a['p'][:, 0], a['p'][:, 2], 24) * [.52, .34, .20],
                                                             leaf_paint(a['q'], np.array([1., 1, 1])) * np.array(LEAVES)[np.round(a['id']).astype(int) % 5]), crease=70)


leaves([(V3(0, 0, 0), V3(0, 0, -1), V3(0, 1, 0), 5.5)], 26)
rng = np.random.default_rng(4)
places = []
for i in range(34):
    r, a_ = 27 * np.sqrt(rng.random()), rng.random() * 6.283
    h = 13.5 * (1 - (r / 29) ** 1.8)
    n = unit(V3(np.sin(a_) * r * .035 + rng.normal() * .3, 1, np.cos(a_) * r * .035 + rng.normal() * .3))
    e = rng.random() * 6.283
    places.append((V3(np.sin(a_) * r, h + .6, np.cos(a_) * r), np.cross(n, V3(np.sin(e), 0, np.cos(e))), n, rng.uniform(6.5, 9.)))
v, t, _ = spun([(29.5, -1.), (26, 3.2), (17, 9.0), (.05, 13.2)], 11)
leaves(places, 150, [(v * (1, 1, .92), t, -1, v)])
f.save(OUT)

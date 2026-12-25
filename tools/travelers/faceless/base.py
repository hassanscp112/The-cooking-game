"""The first traveler's script (archive/travelers-first-figure) without its last step, with assemble() for any list of parts in any size.

The hooded traveler, modelled after Hassan's concept picture (2026-12-24): big pointed hood with nothing but dark in it, shoulder cape
with a woven stripe, long cloak, belted tunic, bag with its own spoon, turned-up cuffs, heavy boots.
    python3 tools/travelers/traveler.py game/assets/travelers/        -> traveler.glb, traveler.png
Centimetres, Y up, looks to -Z, its right hand on +X. At rest it stands with its arms a little out; no bone is turned (see puppet.gd)."""
import sys
import os
import numpy as np
import trimesh
from kit import *  # noqa
from kit import _scan

OUT = sys.argv[1]
SMALL_FROM = {}
SIZE = 512
DOTS = 1.55                                    # dots of the picture to a centimetre
noise, noise2 = Noise(3), Noise(11)

# ------------------------------------------------------------ bones
MID = [('hips', '', (0, 80, 0)), ('spine', 'hips', (0, 91, .8)), ('chest', 'spine', (0, 105, 1.2)), ('neck', 'chest', (0, 128, .5)), ('head', 'neck', (0, 136, 0)),
       ('tip', 'head', (0, 156, 17)), ('tail', 'hips', (0, 80, 9)), ('bag', 'hips', (17.5, 88, -10.5))]
SIDE = [('collar_', 'chest', (5, 123, 0)), ('arm_', 'collar_', (19.5, 121, 1)), ('elbow_', 'arm_', (30, 98, 2)), ('hand_', 'elbow_', (39, 77, -1)),
        ('finger_a_', 'hand_', (42.6, 67.5, -2)), ('finger_b_', 'finger_a_', (44.4, 62.7, -2.5)), ('thumb_a_', 'hand_', (38.8, 73, -5.6)),
        ('thigh_', 'hips', (10.5, 78, 0)), ('knee_', 'thigh_', (11.5, 43.5, -1.5)), ('foot_', 'knee_', (12, 9.5, 3)), ('toe_', 'foot_', (12.5, 3.5, -9.5)),
        ('hem_', 'thigh_', (11.5, 44, -4))]
CLOAK_Y = (119, 88, 56)
CLOAK_X = (-19, 0, 19)

names, parents, where = [], [], {}


def bone(n, p, at):
    parents.append(names.index(p) if p else -1)
    names.append(n)
    where[n] = V3(*at)


for n, p, at in MID:
    bone(n, p, at)
for s, S in ((1, 'R'), (-1, 'L')):
    for n, p, at in SIDE:
        bone(n + S, p + S if p.endswith('_') else p, (at[0] * s, at[1], at[2]))
for c, x in enumerate(CLOAK_X):
    for r, y in enumerate(CLOAK_Y):
        bone('cloak_%d_%d' % (c, r), 'chest' if r == 0 else 'cloak_%d_%d' % (c, r - 1), (x, y, (14, 18.5, 22.5)[r] - .009 * x * x))
B = {n: i for i, n in enumerate(names)}


def weights(n, **w):
    t = np.zeros((n, len(names)))
    for k, v in w.items():
        t[:, B[k]] += v
    return t


# ------------------------------------------------------------ pieces: a grid of points becomes cloth with an outside and an inside
class Part:
    def __init__(self, v, t, uv, w, paint, at=None, shade=1., tint=0, glow=0., crease=38.):
        n = len(v)
        self.v, self.t, self.uv, self.w, self.paint = np.asarray(v, float), np.asarray(t, int), np.asarray(uv, float), w, paint
        self.at = dict(at or {})
        self.shade = np.broadcast_to(np.asarray(shade, float), n).copy()
        self.tint, self.glow = tint, np.broadcast_to(np.asarray(glow, float), n).copy()
        self.crease = crease


def grid(P, closed, out):
    """triangles of a net of points, looking away from `out` (a function: point -> direction that is outside)"""
    nv, nu = P.shape[:2]
    i = np.arange(nv * nu).reshape(nv, nu)
    a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
    Q = P.reshape(-1, 3)
    s = np.linalg.norm(Q[a] - Q[c], axis=1) <= np.linalg.norm(Q[b] - Q[d], axis=1)
    t = np.concatenate([np.stack([a, b, c], 1)[s], np.stack([a, c, d], 1)[s], np.stack([a, b, d], 1)[~s], np.stack([b, c, d], 1)[~s]])
    n = np.cross(Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]])
    keep = np.linalg.norm(n, axis=1) > 1e-6
    t, n = t[keep], n[keep]
    m = Q[t].mean(1)
    if (n * out(m)).sum() < 0:
        t = t[:, ::-1]
    return Q, t


def cloth(P, U, V, w, paint, out, closed=False, thick=.9, shade=1., inside=.34, at=None, double=True, **k):
    """P: rows x columns x 3; U, V: where each point lies on the cloth, in cm (for weave and picture). With an inside and a rim."""
    Q, t = grid(P, closed, out)
    n = normals_from(Q, t)
    o = len(Q)
    nv, nu = P.shape[:2]
    i = np.arange(o).reshape(nv, nu)
    uv = np.stack([U.ravel(), V.ravel()], 1)
    at = {a: np.broadcast_to(x, P.shape[:2]).ravel() for a, x in (at or {}).items()}
    sh = np.broadcast_to(shade, P.shape[:2]).ravel()
    if not double:                                  # nobody can look in: one side is enough
        return Part(Q, t, uv, w, paint, at, sh.copy(), glow=np.broadcast_to(k.pop('glow', 0.), P.shape[:2]).ravel().copy(), **k)
    q = Q - n * thick
    rows = [i[0], i[-1][::-1]] + ([] if closed else [i[:, 0][::-1], i[:, -1]])
    e = []
    for r in rows:
        x, y = r[:-1], r[1:]
        ok = np.linalg.norm(Q[x] - Q[y], axis=1) > 1e-4
        x, y = x[ok], y[ok]
        e.append(np.concatenate([np.stack([x, x + o, y], 1), np.stack([y, x + o, y + o], 1)]))
    T = np.concatenate([t, t[:, ::-1] + o])
    e = np.concatenate(e)
    VV = np.concatenate([Q, q])
    m = VV[e].mean(1)
    ne = np.cross(VV[e[:, 1]] - VV[e[:, 0]], VV[e[:, 2]] - VV[e[:, 0]])
    c = Q.mean(0)
    # the rim looks away from the cloth it closes
    first = {}
    for tri in t:
        for a in tri:
            first.setdefault(a, []).append(tri)
    flip = np.zeros(len(e), bool)
    for j, tri in enumerate(e):
        a = [x for x in tri if x < o]
        near = np.concatenate(first.get(a[0], [tri]))
        flip[j] = ne[j] @ (m[j] - VV[near].mean(0)) < 0
    e[flip] = e[flip][:, ::-1]
    g = k.pop('glow', 0.)
    g = np.concatenate([np.broadcast_to(g, P.shape[:2]).ravel()] * 2)
    return Part(VV, np.concatenate([T, e]), np.concatenate([uv, uv]), np.concatenate([w, w]), paint,
                {a: np.concatenate([x, x]) for a, x in at.items()}, np.concatenate([sh, sh * inside]), glow=g, **k)


def lengths(P):
    """how far each point lies along its row and down its column, in cm; rows are laid out by their own width, centred"""
    du = np.concatenate([np.zeros((P.shape[0], 1)), np.cumsum(np.linalg.norm(np.diff(P, axis=1), axis=-1), 1)], 1)
    dv = np.concatenate([np.zeros((1, P.shape[1])), np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1), 0)], 0)
    wide = du[:, -1].max()
    U = du / np.maximum(du[:, -1:], 1e-6) * wide                 # straight threads: the picture stays a rectangle
    V = np.repeat(dv.mean(1, keepdims=True), P.shape[1], 1)
    return U, V


def curve(xs, ys, x):
    """through these points without swinging over"""
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(xs, ys, axis=0)(x)


# ------------------------------------------------------------ paint
SMALL = {}


def photo(name, u, v, cm):
    """how light a scan is there around 1, already made as coarse as our dots; one repeat every `cm`"""
    k = (name, cm)
    if k not in SMALL:
        n = max(8, int(round(cm * DOTS)))
        im = Image.open(SMALL_FROM.get(name) or os.path.join(SCANS, name + '.png')).convert('RGB').resize((n, n), Image.BOX)
        a = np.asarray(im, float) / 255.
        SMALL[k] = a / a.mean((0, 1))
    a = SMALL[k]
    n = len(a)
    return a[(v / cm * n).astype(int) % n, (u / cm * n).astype(int) % n]


def flat(p, n):
    """two directions to lay a picture on a solid thing"""
    a = np.abs(n)
    k = a.argmax(-1)
    u = np.where(k == 0, p[:, 2], p[:, 0])
    v = np.where(k == 1, p[:, 2], p[:, 1])
    return u, v


def rand(i, j, s=0):
    x = np.sin(i * 127.1 + j * 311.7 + s * 74.7) * 43758.5453
    return x - np.floor(x)


def woven(u, v, base, scan='wool', cm=46., strength=1.1, check=.15, patch=2.7):
    """homespun: uneven threads in little squares, some browner, some greyer, over the photographed cloth"""
    i, j = np.floor(u / patch + .35 * rand(np.floor(v / patch), 3.)), np.floor(v / patch)
    r, r2 = rand(i, j), rand(i, j, 5.)
    c = np.asarray(base, float) * (1 + (photo(scan, u, v, cm) - 1) * strength)
    c = c * (1 + check * (r * 2 - 1))[:, None]
    warm = (r2 - .5)[:, None] * np.array([.10, 0., -.12])
    c = c * (1 + warm)
    fu, fv = u / patch - np.floor(u / patch), v / patch - np.floor(v / patch)
    seam = ((fu < .24) | (fv < .24)) & (rand(i, j, 9.) > .45)
    return c * np.where(seam, .86, 1.)[:, None]


def over(c, new, m):
    m = np.asarray(m, float)[:, None]
    return c * (1 - m) + np.asarray(new, float) * m


def worn(c, a, p, dirt=.55, high=34.):
    """light where it folds out, dark where it folds in, muddy at the bottom"""
    f = a.get('fold', 0) * np.ones(len(p))
    c = c * (1 + .30 * np.clip(f, -1, 1))[:, None]
    mud = step(high, high - 26, p[:, 1] + 9 * (noise(p, .16) - .5)) * dirt
    return over(c, hexc('#3a2a1c'), mud)


CAPE, STRIPE = hexc('#93806b'), hexc('#6b342d')
TUNIC, SLEEVE, CUFF = hexc('#64504a'), hexc('#a08470'), hexc('#ac9280')
TROUSERS, TURNUP = hexc('#7a573d'), hexc('#96764f')
BOOT, SOLE, BELT, BAG, FLAP = hexc('#664636'), hexc('#35231a'), hexc('#4a2d1c'), hexc('#94623f'), hexc('#a6704b')
SKIN, BRASS = hexc('#cf9068'), hexc('#a98a4a')


def stitches(along, across, at, gap=2.2, wide=.55):
    return (np.abs(across - at) < wide) & ((along / gap) % 1 < .55)


# ------------------------------------------------------------ the hood
def hood():
    #       z low, z top, y low, y wide, y top, half width, how straight the sides run (1.2 a pointed window, 2 round), what goes in where (folds)
    R = np.array([[-5.0, -10.0, 133.5, 151, 167.0, 11.6, 1.45, 0],            # inside, already dark
                  [-11.6, -17.0, 132.5, 151, 168.8, 12.0, 1.30, 0],           # inner edge
                  [-13.8, -20.2, 129.5, 151, 172.0, 14.3, 1.30, .0],          # the rolled rim
                  [-10.6, -15.6, 127.5, 151, 174.8, 16.6, 1.45, .3],
                  [-4.0, -5.0, 126.0, 150, 178.0, 18.8, 1.55, 1.0],
                  [3.0, 6.5, 125.5, 149, 180.6, 20.4, 1.50, 1.6],
                  [8.5, 17.0, 127.0, 148, 178.6, 19.8, 1.45, 2.0],            # pinched: here the crest falls over
                  [13.5, 26.0, 130.0, 148, 172.5, 17.2, 1.50, 1.8],
                  [17.5, 32.0, 134.5, 148, 163.5, 11.6, 1.6, 1.2],
                  [23.0, 34.5, 140.5, 147.0, 154.0, 5.6, 1.7, .3],
                  [33.0, 33.1, 145.49, 145.5, 145.51, .02, 1.8, 0]])
    m = 18
    a = np.linspace(0, 2 * np.pi, m + 1)
    s, c = np.sin(a), -np.cos(a)
    rows = []
    folds = []
    ridge = np.array([0, .3, -.7, .9, -.6, .5, -1., .9, -.7, .35, -.2, .8, -.9, .6, -.9, .8, -.6, .3])
    for k, (z0, z1, y0, yw, y1, rx, q_, fold) in enumerate(R):
        x = rx * np.sign(s) * (1 - np.abs(c) ** q_) ** (1 / (1 + .5 * (q_ - 1) ** .5 + .5 * (q_ - 1)))
        x[np.abs(s) < 1e-9] = 0
        y = np.where(c > 0, yw + (y1 - yw) * np.abs(c), yw - (yw - y0) * np.abs(c))
        z = z0 + (z1 - z0) * (c + 1) / 2 + (2.0 if 1 <= k <= 3 else 0) * np.abs(s) ** 2      # the opening is a little hollow at the cheeks
        f = np.append(ridge, ridge[0]) * fold
        q = np.stack([x, y - yw], 1)
        q = q * (1 + f / np.maximum(np.linalg.norm(q, axis=1), 5))[:, None]
        rows.append(np.stack([q[:, 0], q[:, 1] + yw, z], 1))
        folds.append(f / 1.6)
    P = np.array(rows)
    back = step(6, 24, P[..., 2])
    P[..., 0] += 4.0 * back * step(146, 172, P[..., 1])                        # the crest has flopped to one side
    F = np.array(folds)
    U, V = lengths(P)
    z, y = P[..., 2], P[..., 1]
    low = step(136, 127, y).ravel() * step(-12, 0, z).ravel()                  # sits on the shoulders at the bottom
    tip = step(11, 25, z).ravel() * .8
    w = weights(P[..., 0].size, chest=low * .45, neck=low * .25, head=(1 - low * .7) * (1 - tip), tip=(1 - low * .7) * tip)
    dark = np.array([0, .30, .92, 1, 1, 1, 1, 1, 1, 1, 1])[:, None]
    lit = np.array([.0, 1., .75, .16, 0, 0, 0, 0, 0, 0, 0])[:, None]

    def paint(a):
        p = a['p']
        panel = p[:, 2] + .10 * (p[:, 1] - 150) > 15.5                                       # the back is a piece of its own, sewn on
        c = np.where(panel[:, None], woven(*flat(p, a['n']), CAPE), woven(a['u'], a['v'], CAPE))
        c = worn(c, a, p, 0)
        c = np.where((np.abs(p[:, 2] + .10 * (p[:, 1] - 150) - 15.5) < .55)[:, None], c * .66, c)
        c = np.where((np.abs(a['v'] - 14.4) < .5)[:, None], c * .62, c)                     # the hem of the rim
        c = np.where((stitches(a['u'], a['v'], 13.2))[:, None], c * 1.35, c)
        return c
    return cloth(P, U, V, w, paint, lambda m: m - V3(0, 150, 0), closed=True, thick=.01, shade=dark, inside=0., at=dict(fold=F), tint=1, glow=lit)


def void():
    """what is in the hood: nothing. A black bag, so that no ray of light finds the cloth behind it"""
    v, t = turned([(0, -17.5), (7, -15), (11.2, -7), (12, 1), (10.5, 10), (6, 16), (0, 18)], 12, at=(0, 150, 3.5))
    v = v * [1, 1, 1]
    return Part(v, t, np.zeros((len(v), 2)), weights(len(v), head=1.), None, shade=0.)


# ------------------------------------------------------------ cape, cloak, tunic
def swing(a, n, seed, k=1.):
    """folds round a body: a few uneven waves"""
    r = np.random.default_rng(seed)
    ph = r.random(3) * 6.28
    return k * (.62 * np.sin(n * a + ph[0]) + .3 * np.sin((n * 1.7) * a + ph[1]) + .22 * np.sin(2.3 * a + ph[2]))


def cape():
    #            y, half width, front, back, half opening in front (degrees)
    R = np.array([[131.5, 10.0, 9.0, 8.0, 6], [128.6, 17.0, 11.5, 12.0, 8], [124.2, 26.5, 14.8, 15.5, 12], [116, 33.0, 17.5, 18.5, 17],
                  [106, 37.0, 20.0, 21.5, 23], [96.5, 40.5, 22.0, 24.5, 29]])
    m = 24
    rows, folds = [], []
    for k, (y, rx, rf, rb, op) in enumerate(R):
        t = np.linspace(np.radians(op), 2 * np.pi - np.radians(op), m + 1)
        f = swing(t, 6.2, 5) * [0, .15, .6, 1.1, 1.6, 2.1][k]
        r = np.where(np.cos(t) > 0, rf, rb)
        P = np.stack([(rx + f) * np.sin(t), y - .7 * f * (k / 5.) + [0, 0, 0, 0, 0, 1][k] * (3.5 * np.cos(t) - 1.5 * np.abs(np.sin(t))), -(r + f) * np.cos(t) + .6], 1)
        rows.append(P)
        folds.append(f / 2.1)
    P = np.array(rows)
    U, V = lengths(P)
    x = np.abs(P[..., 0]).ravel()
    y = P[..., 1].ravel()
    arm = step(9, 25, x) * .90 * step(129, 115, y)
    arm = arm * (1 - .55 * step(-9, -17, P[..., 2].ravel()) * step(27, 17, x))              # the corners in front stay on the chest
    right = P[..., 0].ravel() > 0
    neck = step(126, 132, y) * .5
    up = step(5, 13, x)                                                        # goes up with the shoulders
    rest = (1 - arm) * (1 - neck)
    w = weights(x.size, chest=rest * (1 - up), collar_R=rest * up * right, collar_L=rest * up * ~right, neck=neck * (1 - arm), arm_R=arm * right, arm_L=arm * ~right)
    long = V.max()

    def paint(a):
        c = woven(a['u'], a['v'], CAPE)
        c = worn(c, a, a['p'], 0)
        d = long - a['v']
        c = np.where((np.abs(d - 5.4) < 1.75)[:, None], woven(a['u'], a['v'], STRIPE, check=.2) * (1 + .3 * a['fold'])[:, None], c)
        c = np.where((stitches(a['u'], d, 1.3))[:, None], c * .7, c)
        thin = step(.62, .74, noise.fbm(a['p'], .11, 3))                      # rubbed bare on the shoulders
        return over(c, CAPE * 1.25, thin * .4)
    return cloth(P, U, V, w, paint, lambda q: q * [1, 0, 1] + V3(0, 14, 0), at=dict(fold=np.array(folds)), tint=1)


def cloak():
    R = np.array([[121, 21, 13], [104, 25, 17.5], [88, 27, 20.5], [72, 28.5, 23], [56, 30, 25], [40, 32, 27.5], [23, 34, 30]], float)
    m = 14
    rows, folds = [], []
    torn = np.array([0, -2, 3, 1, -3, 5, 0, -1, 4, -2, 1, 7, 2, -1, 0])
    for k, (y, rx, rb) in enumerate(R):
        t = np.linspace(-1.28, 1.28, m + 1)
        f = np.where(np.arange(m + 1) % 2, 1., -1.) * (.8 + .4 * np.sin(np.arange(m + 1) * 2.1)) * k / 6 * 2.3
        rows.append(np.stack([(rx + f * .3) * np.sin(t), np.full(m + 1, y) + (torn if k == 6 else 0), (rb + f) * np.cos(t)], 1))
        folds.append(f / 2.3)
    P = np.array(rows)
    U, V = lengths(P)
    x, y = P[..., 0].ravel(), P[..., 1].ravel()
    col = [step(4, -19, x), None, step(-4, 19, x)]
    col[1] = 1 - col[0] - col[2]
    r2 = step(66, 46, y)
    r1 = step(98, 78, y) - r2
    r0 = 1 - r1 - r2
    top = step(112, 120, y) * .8
    w = weights(x.size, chest=top)
    for c in range(3):
        for r, q in enumerate((r0, r1, r2)):
            w[:, B['cloak_%d_%d' % (c, r)]] += col[c] * q * (1 - top)

    def paint(a):
        c = woven(a['u'], a['v'], CAPE * [.80, .78, .80])
        c = worn(c, a, a['p'], .8, 44)
        # one honest patch
        pu, pv = a['u'] - 24, a['v'] - 55
        on = (np.abs(pu) < 6) & (np.abs(pv) < 7)
        c = np.where(on[:, None], woven(a['u'] * 1.1, a['v'], hexc('#6d5a3a'), 'burlap') * (1 + .3 * a['fold'])[:, None], c)
        edge = on & ((np.abs(np.abs(pu) - 5.2) < .5) | (np.abs(np.abs(pv) - 6.2) < .5)) & (((a['u'] + a['v']) / 2.4) % 1 < .5)
        return np.where(edge[:, None], hexc('#c2a878'), c)
    return cloth(P, U, V, w, paint, lambda q: q * [1, 0, 1], at=dict(fold=np.array(folds)), tint=1)


def tunic():
    R = np.array([[128, 11, 8], [122.5, 19, 11], [112, 21.5, 13.5], [101, 20.8, 14], [91.5, 18.6, 13], [86, 20.3, 14.6], [77, 22.8, 17], [66, 24.4, 18.8],
                  [54.5, 25.8, 20.2], [45, 27, 21.2], [38, 28, 22], [31.5, 28.8, 22.8]], float)
    m = 26
    rows, folds = [], []
    t = np.linspace(0, 2 * np.pi, m + 1)                                       # begins in the back, so the seam is under the cloak
    z = np.where(np.arange(m + 1) % 2, 1., -1.) * (.75 + .45 * np.sin(np.arange(m + 1) * 1.9 + .6))
    z[-1] = z[0] = 0
    grow = [0, .1, .15, .25, .1, .5, .9, 1.1, 1.25, 1.35, 1.5, 1.6]
    for k, (y, rx, rz) in enumerate(R):
        f = z * grow[k]
        drop = np.where(k == 11, 2.2 * np.sin(3 * t + 1) - 1.5 * np.abs(np.sin(t)), 0)
        rows.append(np.stack([(rx + f) * np.sin(t), y + drop, (rz + f) * np.cos(t) * (1 - np.where(np.cos(t) < 0, .27, .16) * step(88, 70, y)) + .4], 1))
        folds.append(f / 1.5)
    P = np.array(rows)
    U, V = lengths(P)
    x, y, zz = P[..., 0].ravel(), P[..., 1].ravel(), P[..., 2].ravel()
    right = step(-7, 7, x)
    front = step(9, -7, zz)
    side = step(10, 24, np.abs(x))
    down = step(80, 60, y)
    mid = step(9, 0, np.abs(x)) * step(-8, -16, zz)                            # sinks in between the legs
    leg = down * np.clip(front + .95 * side * (1 - front), 0, 1) * (1 - .38 * mid)
    hang = step(52, 40, y)
    tail = step(86, 70, y) * (1 - np.clip(front + .95 * side * (1 - front), 0, 1))
    hips = step(103, 88, y) * (1 - leg - tail)
    chest = step(96, 110, y)
    w = weights(x.size, chest=chest, spine=np.clip(1 - chest - step(103, 88, y), 0, 1), hips=np.clip(hips, 0, 1), tail=tail,
                thigh_R=leg * right * (1 - hang), thigh_L=leg * (1 - right) * (1 - hang), hem_R=leg * right * hang, hem_L=leg * (1 - right) * hang)

    def paint(a):
        c = woven(a['u'], a['v'], TUNIC, 'felt')
        c = worn(c, a, a['p'], .7, 38)
        d = V.max() - a['v']
        c = np.where((np.abs(d - 3.2) < .45)[:, None], c * .6, c)
        return np.where((stitches(a['u'], d, 2.0))[:, None], c * 1.4, c)
    return cloth(P, U, V, w, paint, lambda q: q * [1, 0, 1], closed=True, at=dict(fold=np.array(folds)), tint=2)


# ------------------------------------------------------------ sleeves and trousers: pipes along the limbs
def pipe(path, rad, m, seed, wrinkle, flatten=1.):
    P0 = np.array(path, float)
    T = np.gradient(P0, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    rows, folds = [], []
    r = np.random.default_rng(seed)
    a = np.linspace(0, 2 * np.pi, m + 1)
    for k in range(len(P0)):
        X = unit(np.cross((0, 0, 1), T[k]))
        Z = np.cross(T[k], X)
        f = np.append(r.normal(0, 1, m), 0) * wrinkle[k]
        f[-1] = f[0]
        q = rad[k] + f
        rows.append(P0[k] + (np.cos(a) * q)[:, None] * Z * flatten + (np.sin(a) * q)[:, None] * X)
        folds.append(np.clip(f / .8, -1, 1))
    return np.array(rows), np.array(folds)


def sleeve():
    A, E, H = where['arm_R'], where['elbow_R'], where['hand_R']
    u, f = E - A, H - E
    path = [A + (-3, -1.5, 0), A + (-1, -2.5, 0), A + u * .30, A + u * .62, A + u * .86, E + f * .10, E + f * .32, E + f * .52, E + f * .56, E + f * .58, E + f * .92, E + f * .93, E + f * .88]
    rad = [.05, 5.6, 7.4, 7.6, 7.4, 7.5, 7.9, 8.0, 8.0, 9.2, 9.8, 8.8, 5.2]
    P, F = pipe(path, rad, 10, 4, [0, .1, .5, .6, .7, .7, .6, .3, .0, .15, .2, .1, 0])
    U, V = lengths(P)
    k = np.arange(13)[:, None] * np.ones((1, 11))
    bend = np.array([0, 0, 0, 0, .2, .75, 1, 1, 1, 1, 1, 1, 1])[:, None] * np.ones((1, 11))
    w = weights(k.size, arm_R=(1 - bend).ravel(), elbow_R=bend.ravel())
    cut, band = V[5, 0], V[8, 0] + .4

    def paint(a):
        up = woven(a['u'], a['v'], TUNIC, 'felt')
        lo = woven(a['u'], a['v'], SLEEVE, 'linen', 40, .8)
        c = np.where((a['v'] < cut - 6)[:, None], up, lo)
        c = np.where((a['v'] > band)[:, None], woven(a['u'], a['v'], CUFF, 'linen', 40, .8), c)
        c = worn(c, a, a['p'], 0)
        return np.where((np.abs(a['v'] - band - 1.2) < .5)[:, None], c * .72, c)
    dark = np.array([1, 1, 1, 1, 1, 1, 1, 1, .8, 1, 1, .75, .12])[:, None]
    return cloth(P, U, V, w, paint, lambda q: q - (A + (E - A) * np.clip(((q - A) @ (E - A)) / ((E - A) @ (E - A)), 0, 2.)[:, None]), closed=True, thick=.01, shade=dark, inside=0., at=dict(fold=F))


def trousers():
    A, K, F0 = where['thigh_R'], where['knee_R'], where['foot_R']
    path = [A * .32 + K * .68, K + (0, 3, 0), K * .78 + F0 * .22, K * .55 + F0 * .45, K * .48 + F0 * .52, K * .47 + F0 * .53, K * .23 + F0 * .77, K * .24 + F0 * .76, K * .30 + F0 * .70]
    rad = [7.4, 8.0, 8.0, 7.8, 7.8, 9.0, 9.7, 8.6, 6.0]
    P, F = pipe(path, rad, 10, 9, [.2, .5, .5, .4, .2, .15, .2, .1, 0])
    U, V = lengths(P)
    bend = np.array([.06, .5, .95, 1, 1, 1, 1, 1, 1])[:, None] * np.ones((1, 11))
    w = weights(bend.size, thigh_R=(1 - bend).ravel(), knee_R=bend.ravel())
    band = V[4, 0] + .4

    def paint(a):
        c = woven(a['u'], a['v'], TROUSERS, 'burlap')
        c = np.where((a['v'] > band)[:, None], woven(a['u'], a['v'], TURNUP, 'burlap'), c)
        c = worn(c, a, a['p'], .5, 30)
        return np.where((np.abs(a['v'] - band - 1.2) < .5)[:, None], c * .72, c)
    dark = np.array([1, 1, 1, 1, .8, 1, 1, .7, .1])[:, None]
    mid = lambda q: q - np.stack([np.interp(-q[:, 1], [-78, -43.5, -9.5], [10.5, 11.5, 12]), q[:, 1], np.interp(-q[:, 1], [-78, -43.5, -9.5], [0, -1.5, 3])], 1)
    return cloth(P, U, V, w, paint, mid, closed=True, thick=.01, shade=dark, inside=0., at=dict(fold=F))


# ------------------------------------------------------------ solid things
def solid_part(f, lo, hi, cell, tris, size, w, paint, crease=38., **k):
    v, t = mesh(f, lo, hi, cell, tris)
    m, t, uv = unwrap(v, t, 2, size)
    v = v[m]
    a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (a * normals_of(f, v[t].mean(1))).sum() < 0:
        t = t[:, ::-1]
    q = Part(v, t, uv, w(v), paint, crease=crease, **k)
    q.size = size
    return q


def boot():
    def upper(p):
        d = cone(p, (12, 25, 3.6), (12, 10, 3.4), 6.3, 6.6)
        d = smin(d, cone(p, (12, 6.5, 5.6), (12.4, 6, -8), 6.6, 6.7), 3.)
        d = smin(d, ellipsoid(p, (12.6, 5.6, -11.5), (7.4, 6.4, 8.2)), 2.5)
        return smax(d, 2.6 - p[..., 1], .3)

    def sole(p):
        d = np.maximum(smin(cone(p * [1, 0, 1], (12, 0, 5.8), (12.4, 0, -8), 7.2, 7.2), sphere(p * [1, 0, 1], (12.6, 0, -11.2), 8.3), 3), np.abs(p[..., 1] - 1.6) - 1.6)
        return d
    f = lambda p: np.minimum(upper(p), sole(p))

    def paint(a):
        p = a['p']
        u, v = flat(p, a['n'])
        c = BOOT * photo('leather_old', u, v, 34) ** 1.2
        i, j = np.floor(u / 2.7), np.floor(v / 2.7)
        c = c * (1 + .12 * (rand(i, j) * 2 - 1))[:, None]
        c = np.where((np.abs(p[:, 1] - (13.5 + .35 * p[:, 2])) < .55)[:, None], c * .6, c)              # where the foot is sewn on
        c = np.where((np.abs(p[:, 2] + 6.5 + .12 * (p[:, 1] - 6)) < .5)[:, None] & (p[:, 1] > 3)[:, None], c * .62, c)
        c = over(c, BOOT * 1.45, step(9, 12.5, p[:, 1]) * step(-4, -9, p[:, 2]) * .5)
        c = np.where((p[:, 1] < 3.3)[:, None], SOLE * (1 + .25 * (rand(np.floor(u / 1.6), 1.) - .5))[:, None], c)
        return over(c, hexc('#3b2b1d'), step(9, 1, p[:, 1] + 5 * (noise(p, .3) - .5)) * .5)

    def w(v):
        toe = step(-7, -11, v[:, 2]) * step(12, 8, v[:, 1])
        leg = step(11, 19, v[:, 1])
        return weights(len(v), toe_R=toe * (1 - leg), knee_R=leg, foot_R=(1 - toe) * (1 - leg))
    return solid_part(f, (1, -1, -22), (22, 27, 15), .55, 190, 128, w, paint)


HAND = {}


def hand():
    W, A, E, T = where['hand_R'], where['finger_a_R'], where['finger_b_R'], where['thumb_a_R']
    d = unit(A - W)
    s = unit(np.cross(d, np.cross((0, 0, -1.), d)))                              # towards the thumb
    n = np.cross(d, s)                                                           # towards the palm
    if n[0] > 0:
        n = -n
    HAND.update(d=d, s=s, n=n)
    tips = []
    for k, (o, l) in enumerate(((4.05, 8.0), (1.38, 9.0), (-1.32, 8.5), (-3.95, 7.0))):
        a = A + s * o - d * 1.0
        b = E + s * o * .97 + n * .3
        c = A + s * o * .92 + d * l + n * .9
        tips.append((a, b, c))

    def f(p):
        q = p - W
        x, y, z = q @ d, q @ s, q @ n
        palm = box(np.stack([x, y, z], -1), (5.3, 0, .1), (5.0, 5.35, 2.45), 2.1)
        o = smin(palm, cone(p, W - d * 5, W + d * 2.5, 3.1, 3.3), 2.2)
        for a, b, c in tips:
            fing = np.minimum(cone(p, a, b, 1.42, 1.38), cone(p, b, c, 1.38, 1.25))
            o = smin(o, fing, .12)
        th = np.minimum(cone(p, T - d * 1.5 - s * 1.2, T + d * 3.4 + s * 1.5 + n * .8, 1.9, 1.6), cone(p, T + d * 3.4 + s * 1.5 + n * .8, T + d * 7.0 + s * 1.9 + n * 1.8, 1.55, 1.25))
        return smin(o, th, .9)

    def paint(a):
        p = a['p']
        q = p - W
        x, y = q @ d, q @ s
        u, v = flat(p, a['n'])
        c = SKIN * (1 + (photo('leather', u, v, 30).mean(-1, keepdims=True) - 1) * .35)
        c = c * (1 + .06 * (rand(np.floor(u / 1.8), np.floor(v / 1.8)) * 2 - 1))[:, None]
        gap = np.min([np.abs(y - g) for g in (2.72, .03, -2.64)], 0)
        c = np.where((x > 8.6)[:, None] & (gap < .42)[:, None], c * [.60, .50, .46], c)          # between the fingers
        out = (q @ n) < 0
        kn = (np.abs(x - 9.6) < .9) | (np.abs(x - 14.6) < .7)
        c = np.where((kn & out)[:, None], c * [1.0, .92, .88], c)
        c = over(c, hexc('#7c4c34'), step(.6, .8, noise2.fbm(p, .35, 2)) * .35)
        return over(c, hexc('#5a3a2a'), step(1.5, -3, x) * .6)

    def w(v):
        q = v - W
        x, y = q @ d, q @ s
        LA, LB = np.linalg.norm(A - W), np.linalg.norm(E - W)
        thumb = step(4.3, 5.3, y) * step(1, 3.6, x)
        a_ = step(LA - 1.6, LA + 1.0, x)
        b_ = step(LB - 1.0, LB + 1.0, x)
        return weights(len(v), thumb_a_R=thumb, finger_a_R=(a_ - b_) * (1 - thumb), finger_b_R=b_ * (1 - thumb), hand_R=(1 - a_) * (1 - thumb))
    return solid_part(f, W + (-9, -24, -12), W + (12, 8, 9), .34, 420, 128, w, paint, crease=50)


BAG_TURN = np.radians(38.)                                                      # it sits on the front of the hip and looks forward and out


def bag():
    O = where['bag'] + V3(3.6, -4.0, -2.4)
    c, s = np.cos(BAG_TURN), np.sin(BAG_TURN)
    X, Z = V3(c, 0, -s), V3(s, 0, c)                                            # away from the body, along the belt

    def own(p):
        q = p - O
        return np.stack([q @ X, q[..., 1], q @ Z], -1)

    def body(q):
        k = 1 + .013 * np.clip(-q[..., 1], 0, 20)                                # wider below
        return box(np.stack([q[..., 2] / k, q[..., 1] + 9.6, q[..., 0] / k], -1), (0, 0, 0), (7.0, 8.0, 3.4), 1.7) * .9

    def flap(q):
        return box(np.stack([q[..., 2], q[..., 1] + 5.2 - .035 * q[..., 2] ** 2, q[..., 0]], -1), (0, 0, .5), (7.9, 4.3, 4.1), 1.6)

    def strap(q):
        a = box(np.stack([q[..., 2], q[..., 1], q[..., 0]], -1), (0, -10.6, 4.5), (1.2, 3.0, .7), .3)
        b = np.minimum(box(q, (-2.2, 2.4, 5.0), (.8, 5.2, 1.1), .3), box(q, (-2.2, 2.4, -5.0), (.8, 5.2, 1.1), .3))
        return np.minimum(a, b)

    def f(p):
        q = own(p)
        return np.minimum(np.minimum(body(q), flap(q)), strap(q))

    def paint(a):
        p = a['p']
        q = own(p)
        n = np.stack([a['n'] @ X, a['n'][:, 1], a['n'] @ Z], -1)
        u, v = flat(q, n)
        is_flap = flap(q) < .25
        is_strap = strap(q) < .2
        g = photo('leather', u, v, 30)
        sq = (1 + .13 * (rand(np.floor(u / 2.4), np.floor(v / 2.4)) * 2 - 1))[:, None]
        c = np.where(is_flap[:, None], FLAP, BAG) * g ** .8 * sq
        rim = is_flap & (q[:, 1] < -8.4 + .035 * q[:, 2] ** 2)
        c = np.where(rim[:, None], c * .62, c)
        c = np.where((~is_flap & (np.abs(np.abs(q[:, 2]) - 6.4) < .5))[:, None], c * .7, c)
        c = np.where(is_strap[:, None], BELT * g ** .8, c)
        buckle = is_strap & (np.abs(q[:, 1] + 10.6) < 1.4) & (q[:, 0] > 3.6)
        c = np.where(buckle[:, None], hexc('#b9ac94'), c)
        return over(c, hexc('#3c2614'), step(.58, .8, noise.fbm(p, .2, 3)) * .5)
    return solid_part(f, O + (-13, -20, -13), O + (13, 9, 13), .42, 230, 128, lambda v: weights(len(v), bag=1.), paint)


def belt():
    t = np.linspace(0, 2 * np.pi, 21)
    rows = []
    for y, g in ((94.2, 0.0), (93.9, 1.1), (89.0, 1.4), (88.7, 0.2)):
        rows.append(np.stack([(19.3 + g) * np.sin(t), np.full(21, y) - .8 * np.cos(t), (13.8 + g) * np.cos(t) + .4], 1))
    P = np.array(rows)
    U, V = lengths(P)

    def paint(a):
        c = BELT * 1.15 * photo('leather', a['u'], a['v'], 30) ** .8
        c = np.where((stitches(a['u'], a['v'], 1.9, 2.0, .4) | stitches(a['u'], a['v'], 5.3, 2.0, .4))[:, None], hexc('#8a6a42'), c)
        return c
    return cloth(P, U, V, weights(P[..., 0].size, hips=.5, spine=.5), paint, lambda q: q * [1, 0, 1], closed=True, thick=.01, inside=0.)


def buckle():
    O = V3(0, 92.3, -15.2)

    def ring(p):
        q = p - O
        return np.maximum(box(q, (0, 0, 0), (4.1, 3.9, .8), .6), -box(q, (.2, 0, 0), (2.3, 2.3, 3), .4))

    def tongue(p):
        q = p - O
        hangs = box(q, (-5.4, -7.5, .4), (1.9, 7.5, .55), .3)
        return np.minimum(np.minimum(box(q, (1.4, 0, -.3), (2.6, .55, .55), .3), hangs), box(q, (-4.2, 0, .3), (3.4, 2.2, .6), .3))
    f = lambda p: np.minimum(ring(p), tongue(p))

    def paint(a):
        u, v = flat(a['p'], a['n'])
        r = ring(a['p']) < .15
        c = np.where(r[:, None], BRASS * photo('rust', u, v, 20) ** .6, BELT * 1.25 * photo('leather', u, v, 30) ** .8)
        q = a['p'] - O
        holes = (np.abs(q[:, 0] + 5.4) < .5) & (((q[:, 1] + 20) % 3.2) < .8) & ~r
        return np.where(holes[:, None], c * .35, c)
    return solid_part(f, O + (-9, -17, -3), O + (6, 6, 3), .35, 120, 64, lambda v: weights(len(v), hips=.6, spine=.4), paint)


def knot():
    O = V3(0, 129.2, -15.6)
    f = lambda p: np.minimum(np.minimum(ellipsoid(p, O, (2.4, 1.9, 1.8)), cone(p, O, O + (-7, 2.2, 3.2), 1.1, .9)), np.minimum(np.minimum(cone(p, O, O + (7, 2.0, 3.2), 1.1, .9),
                                 cone(p, O + (0, -.5, 0), O + (-2.2, -10.5, -2.2), .75, .95)), cone(p, O + (0, -.5, 0), O + (2.0, -8.5, -2.0), .75, .95)))

    def paint(a):
        u, v = flat(a['p'], a['n'])
        return hexc('#a08455') * photo('hair', u + v, v, 16) * np.where(((u + v) / 1.5 % 1 < .5), .8, 1.05)[:, None]
    return solid_part(f, O + (-10, -14, -6), O + (10, 5, 6), .35, 110, 48, lambda v: weights(len(v), chest=.6, neck=.4), paint)


# ------------------------------------------------------------ putting it together
def mirrored(q):
    o = Part(q.v * [-1, 1, 1], q.t[:, ::-1], q.uv, q.w.copy(), q.paint, q.at, q.shade, q.tint, q.glow, q.crease)
    for i, n in enumerate(names):
        if n.endswith('_R'):
            k = B[n[:-1] + 'L']
            o.w[:, [i, k]] = o.w[:, [k, i]]
    o.like = q
    return o


def split(v, t, crease):
    """soft normals over a gentle bend, a hard edge over a sharp one: every corner of a triangle gets its own, equal ones are joined again"""
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    a = np.linalg.norm(f, axis=1, keepdims=True)
    fn = f / np.maximum(a, 1e-9)
    key = np.unique(np.round(v / 1e-3).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    around = [[] for _ in range(key.max() + 1)]
    for i, tri in enumerate(t):
        for x in tri:
            around[key[x]].append(i)
    out, seen, T = [], {}, np.empty_like(t)
    lim = np.cos(np.radians(crease))
    for i, tri in enumerate(t):
        for c, x in enumerate(tri):
            k = np.array(around[key[x]])
            k = k[fn[k] @ fn[i] > lim]
            n = unit((fn[k] * a[k]).sum(0) + fn[i] * a[i] * .6)
            h = (x, *np.round(n * 24).astype(int))
            if h not in seen:
                seen[h] = len(out)
                out.append((x, n))
            T[i, c] = seen[h]
    return np.array([o[0] for o in out]), np.array([o[1] for o in out]), T


def shelf(parts):
    """every piece gets its own rectangle, laid in rows"""
    todo = []
    for q in parts:
        if q.paint is None or hasattr(q, 'like'):
            continue
        if hasattr(q, 'size'):
            q.uv0, q.box = q.uv * q.size, (q.size, q.size)
        else:
            q.uv0 = q.uv * DOTS + 1
            q.box = tuple(int(np.ceil(x)) + 1 for x in q.uv0.max(0))
        todo.append(q)
    x = y = h = 0
    for q in sorted(todo, key=lambda q: -q.box[1]):
        if x + q.box[0] > SIZE:
            x, y, h = 0, y + h + 1, 0
        q.at_xy = (x, y)
        x += q.box[0] + 1
        h = max(h, q.box[1])
    print('picture used to line', y + h, 'of', SIZE)
    assert y + h <= SIZE


def light_from_sky(V, T, p, n, rays=40, far=45.):
    """how much of its surroundings a spot sees, on the finished figure"""
    m = trimesh.Trimesh(V, T, process=False)
    r = np.random.default_rng(1)
    d = r.normal(size=(rays, 3))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    see = np.zeros(len(p))
    tot = np.zeros(len(p))
    for k in d:
        q = np.where((n @ k)[:, None] < 0, -k, k)
        c = np.abs(n @ k) * (.75 + .25 * q[:, 1])
        hit = m.ray.intersects_any(p + n * .35 + q * .15, q)
        see += c * ~hit
        tot += c
    return see / tot


def build():
    sl, tr, bo, ha = sleeve(), trousers(), boot(), hand()
    parts = [hood(), cape(), cloak(), tunic(), belt(), buckle(), knot(), bag(), sl, mirrored(sl), tr, mirrored(tr), bo, mirrored(bo), ha, mirrored(ha), void()]
    shelf(parts)
    VV, TT, o = [], [], 0
    for q in parts:
        VV.append(q.v), TT.append(q.t + o)
        o += len(q.v)
    whole = np.concatenate(VV), np.concatenate(TT)
    im = np.zeros((SIZE, SIZE, 3)) + .2
    out = [[] for _ in range(7)]
    o = 0
    for q in parts:
        m, n, t = split(q.v, q.t, q.crease)
        src = getattr(q, 'like', q)
        if q.paint is None:
            uv = np.zeros((len(m), 2))
        else:
            x, y = src.at_xy
            uv = (src.uv0[m] + [x, y]) / SIZE
            if src is q:
                w, h = q.box
                s = max(w, h)
                near = q.shade[m] > .5 if q.shade.max() > .5 else np.ones(len(m), bool)
                T = t[near[t].any(1)]                                       # the outside paints the picture, the inside only borrows it
                at = dict(p=q.v[m], n=n, u=q.uv[m][:, 0], v=q.uv[m][:, 1], **{k: a[m] for k, a in q.at.items()})

                def paint(a, q=q):
                    c = q.paint(a)
                    nn = a['n'] / np.maximum(np.linalg.norm(a['n'], axis=1, keepdims=True), 1e-9)
                    ao = light_from_sky(*whole, a['p'], nn)
                    return c * (.34 + .72 * ao ** .85)[:, None]
                got = bake(s, src.uv0[m] / s, T, at, paint)[:h, :w]
                im[y:y + h, x:x + w] = got
        g = np.zeros((len(m), 4))
        g[:, 0], g[:, 1], g[:, 2], g[:, 3] = q.shade[m], q.tint / 2., q.glow[m], 1
        k, w = four(q.w[m])
        for a, b in zip(out, (q.v[m] * .01, n, uv, t + o, k, w, g)):
            a.append(b)
        o += len(m)
    v, n, uv, t, k, w, g = [np.concatenate(a) for a in out]
    fig = Glb()
    skin = fig.skeleton(names, parents, [where[b] * .01 for b in names])
    fig.add('Traveler', v, n, uv, t, fig.material('Traveler'), skin, k, w, colours=g)
    fig.save(os.path.join(OUT, 'traveler.glb'))
    picture(os.path.join(OUT, 'traveler.png'), im)
    print(len(t), 'triangles', len(v), 'points', len(names), 'bones')
    for q in parts:
        pass



def assemble(name, parts, pos, fit, face=None):
    """like build(), for any list of parts and any size. A part with `loose` (a visor) moves, so it throws no painted shadow on the others.
    Parts with the same `apart` (an arm) only shade each other: the arm that hangs down here is somewhere else a moment later, and the sun would find a black patch"""
    shelf(parts)
    VV, TT, o = [], [], 0
    final = [fit(q.v, getattr(q, 'fit', q.w)) for q in parts]
    for q, fv in zip(parts, final):
        VV.append(fv), TT.append(q.t + o)
        o += len(q.v)
    whole = np.concatenate(VV), np.concatenate(TT)
    def round_it(q):
        if getattr(q, 'loose', False):
            return whole
        return whole[0], np.concatenate([x for x, r in zip(TT, parts) if not getattr(r, 'loose', False) and getattr(r, 'apart', '') == getattr(q, 'apart', '')])
    im = np.zeros((SIZE, SIZE, 3)) + .2
    out = [[] for _ in range(7)]
    o = 0
    for q, fv in zip(parts, final):
        m, n, t = split(fv, q.t, q.crease)
        src = getattr(q, 'like', q)
        if q.paint is None:
            uv = np.zeros((len(m), 2))
        else:
            x, y = src.at_xy
            uv = (src.uv0[m] + [x, y]) / SIZE
            if src is q:
                w, h = q.box
                s = max(w, h)
                near = q.shade[m] > .5 if q.shade.max() > .5 else np.ones(len(m), bool)
                T = t[near[t].any(1)]
                at = dict(p=q.v[m], pf=fv[m], n=n, u=q.uv[m][:, 0], v=q.uv[m][:, 1], **{k: a[m] for k, a in q.at.items()})

                def paint(a, q=q):
                    c = q.paint(a)
                    nn = a['n'] / np.maximum(np.linalg.norm(a['n'], axis=1, keepdims=True), 1e-9)
                    ao = light_from_sky(*round_it(q), a['pf'], nn)
                    return c * (.34 + .72 * ao ** .85)[:, None]
                im[y:y + h, x:x + w] = bake(s, src.uv0[m] / s, T, at, paint)[:h, :w]
        g = np.zeros((len(m), 4))
        g[:, 0], g[:, 1], g[:, 2], g[:, 3] = q.shade[m], q.tint / 2., q.glow[m], 1
        k, w = four(q.w[m])
        for a, b in zip(out, (fv[m] * .01, n, uv, t + o, k, w, g)):
            a.append(b)
        o += len(m)
    v, n, uv, t, k, w, g = [np.concatenate(a) for a in out]
    fig = Glb()
    skin = fig.skeleton(names, parents, [pos[b] * .01 for b in names])
    fig.add('Traveler', v, n, uv, t, fig.material('Traveler'), skin, k, w, colours=g)
    if face:
        V, N, U, TT, o = [], [], [], [], 0
        for P, u in face:
            Q, t2 = grid(P, False, lambda q: np.array([[0, 0, -1.]]) * np.ones((len(q), 1)))
            V.append((Q - pos['head']) * .01), N.append(normals_from(Q, t2)), U.append(u.reshape(-1, 2)), TT.append(t2 + o)
            o += len(Q)
        fig.add('Face', np.concatenate(V), np.concatenate(N), np.concatenate(U), np.concatenate(TT), fig.material('Face'))
        i = fig.j['scenes'][0]['nodes'].pop()                                   # it hangs on the head
        fig.j['nodes'][names.index('head')].setdefault('children', []).append(i)
    fig.save(os.path.join(OUT, name + '.glb'))
    picture(os.path.join(OUT, name + '.png'), im)
    print(name, len(t), 'triangles', len(v), 'points', len(names), 'bones')

"""What grows in the forest: the food as it lies on the table, the same as it stands in the ground, and the basket.
   python tools/art/gather.py SCANS_DIR game/gather
Every food has a picture of 256 x 256 like all others (skin above, inside below left). Herbs keep one leaf in the upper half, its upper side
on the left and its underside on the right, and the stalk below it; what grows in the ground uses the same picture.
gather.png: wicker, moss, dry earth, sumac, hazel. Metres, Y up."""
import math
import os
import sys

import numpy as np
from matplotlib.path import Path
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from foodkit import *  # noqa
from foodkit import BIG, OUT, S, Body, Noise, even, folder, glb, grade, hexc, lum, mat, mix, notes, pick, picture, quilt, read, size, step, turn, wob, write  # noqa

N = Noise(23)
ONLY = sys.argv[3:]


def ramp(g, *stops):
    g = np.clip(g, 0, 1) * (len(stops) - 1)
    s = np.array([hexc(h) for h in stops])
    i = np.minimum(g.astype(int), len(stops) - 2)
    return mix(s[i], s[i + 1], (g - i)[..., None])


def flat(name, crop=None, n=512, soft=30):
    """only the relief of a scan, about 0..1 with .5 in the middle"""
    g = lum(read(folder(name), crop, n))
    g = g - ndimage.gaussian_filter(g, soft, mode='wrap')
    return np.clip(.5 + g / g.std() * .17, 0, 1)


def fbm(h, w, a, b, seed=0., o=4):
    """soft clouds that close around the width"""
    y, x = np.meshgrid(np.arange(h) / h * a, np.arange(w) / w * 2 * np.pi, indexing='ij')
    g = N.fbm(np.stack([y + seed, 9 + np.cos(x) * b, 9 + np.sin(x) * b], -1), 1., o)
    return (g - g.min()) / np.ptp(g)


def turned(prof, K, cap=lambda i: 0., bend=lambda y: np.zeros(3), wave=lambda i, a: 0 * a, foot=lambda i, a: 0 * a, twist=0.):
    """a body turned like on a wheel, and then grown: prof is [(radius, height)] in millimetres from the foot, over the rim, to the middle of the top"""
    rings = []
    for i, (r, y) in enumerate(prof):
        a = turn(K) + twist * y
        rings.append((bend(y * .001) + [0, y * .001, 0], [1, 0, 0], [0, 0, 1], r * .001 * (1 + cap(i) * wob(a, (3, .55, 1.2), (5, .40, 2.6), (2, .45, .3), (8, .12, .5)) + foot(i, a))))
    b = Body(rings, K)
    v = b.v.reshape(len(prof), K + 1, 3)
    for i in range(1, len(prof) - 1):
        d = wave(i, turn(K)) * .001
        v[i, :, 1] += np.append(d, d[0])
    b.v = v.reshape(-1, 3)
    return b


def middle(prof, wide, n=96):
    """for the picture of the inside: distance from the axis, height, what is inside, and how far that is from the skin (metres)"""
    y, r = np.meshgrid(np.linspace(.062, -.002, n * 3), np.linspace(0, wide, n * 3), indexing='ij')
    p = np.array(prof) * .001
    on = Path(np.concatenate([p, [[0, p[-1][1]], [0, 0]]])).contains_points(np.stack([r.ravel(), y.ravel()], -1)).reshape(r.shape)
    d = ndimage.distance_transform_edt(on, sampling=(.064 / (n * 3), wide / (n * 3)))
    return r, y, on, d


along = lambda prof: (lambda run: run / run[-1])(np.concatenate([[0], np.cumsum(np.hypot(*np.diff(np.array(prof, float), axis=0).T))]))
upright = lambda bend, wide, top: (0, top, [np.array([*(bend(y)[[0, 2]]), wide]) for y in np.linspace(0, top, 16)])


# ------------------------------------------------------------ golden chanterelle: a trumpet, its ridges run down the stem
def chanterelle():
    K = 26
    prof = [(0, 0), (4.2, .4), (6.8, 4), (6.6, 12), (7.8, 20), (10.5, 28), (16, 36), (23, 43), (29, 47.5), (31.5, 50.5), (30, 52), (23, 49), (14, 43), (6.5, 37), (0, 33)]
    grow = [0, 0, .04, .05, .06, .07, .09, .12, .16, .18, .17, .13, .08, .05, 0]
    lift = [0, 0, 0, 0, 0, .2, .8, 2.2, 4.0, 4.8, 4.8, 3.4, 1.5, .4, 0]
    bend = lambda y: np.array([.0050 * step(.0, .05, y), 0, -.0030 * step(0, .05, y)])
    b = turned(prof, K, lambda i: grow[i], bend, lambda i, a: lift[i] * (np.sin(a * 3 + .4) * .6 + np.sin(a * 5 + 2) * .45 + np.sin(a * 2 + 4) * .4))
    w = along(prof)
    H, W = 256, 512
    v, u = np.meshgrid(np.arange(H) / H, np.arange(W) / W, indexing='ij')
    soft, fine = fbm(H, W, 5, 1.6), size(flat('leather_fine-brown')[..., None].repeat(3, -1), W, H)[..., 0]
    bark = size(flat('bark_dead-trunk')[..., None].repeat(3, -1), W, H)[..., 0]
    rim = w[9]
    fork = step(w[5], w[7], v)
    x = u + .012 * np.sin(v * 21 + 3 * np.sin(u * 12.6))
    ridge = (.5 + .5 * np.cos(x * 2 * np.pi * 22)) * (1 - fork) + (.5 + .5 * np.cos(x * 2 * np.pi * 44)) * fork
    ridge = ridge * step(w[2], w[4], v) + .6 * (1 - step(w[2], w[4], v))
    under = ramp(.10 + .72 * ridge ** 1.2 + .22 * (bark - .5) + .14 * (soft - .5), '#6e330a', '#ad5a10', '#dc861c', '#f0ad42')
    top = ramp(.40 + .55 * (soft - .5) + .45 * (fine - .5) + .32 * step(w[13], rim, v)[...] * 0 + .30 * step(w[12], w[10], v), '#96480a', '#cb7414', '#e79524', '#f4b750')
    c = mix(under, top, step(rim - .006, rim + .008, v)[..., None])
    c = mix(c, hexc('#f7c566'), (np.exp(-((v - rim) / .012) ** 2) * .55)[..., None])
    dirt = step(.13, .02, v + .05 * (bark - .5))
    c = mix(c, ramp(bark, '#3b2817', '#8a6238'), (dirt * .85)[..., None])
    r, y, on, d = middle(prof, .036)
    f = np.repeat(np.repeat(size(flat('wood_beam-rough')[..., None].repeat(3, -1), 96, 96), 3, 0), 3, 1)
    q = mix(hexc('#f6dc9a'), hexc('#fbeec6'), step(.001, .006, d)[..., None]) * (.88 + .22 * f)
    q = mix(q, hexc('#d98f1f'), (step(.0022, .0006, d) * .9)[..., None])
    write('Chanterelle', b, size(c, S, S // 2), size(q, 96, 96), upright(bend, .036, .0505), ', profile = true')


# ------------------------------------------------------------ penny bun: a thick pale stem under a cap like a roll
def penny_bun():
    K = 20
    prof = [(0, 0), (10, .5), (16.5, 4.5), (18.5, 12), (16.8, 21), (14, 29), (13, 33.5), (15, 35.2), (22, 33.6), (29, 32.6), (33.5, 34.2), (35.6, 38.5), (34.6, 44.5), (30, 51), (22, 56.6), (11.5, 60.4), (0, 61.6)]
    bend = lambda y: np.array([-.0035 * step(.0, .034, y), 0, .0020 * step(0, .034, y)])
    cap = lambda i: .055 if i > 8 else .05 if i < 6 else .03
    b = turned(prof, K, cap, bend, lambda i, a: (np.sin(a * 2 + 1) * 1.1 + np.sin(a * 3 + 2) * .7) * (prof[i][0] / 35) if i > 7 else 0 * a)
    w = along(prof)
    H, W = 256, 512
    v, u = np.meshgrid(np.arange(H) / H, np.arange(W) / W, indexing='ij')
    soft, hide = fbm(H, W, 4, 1.4, 3.), quilt(read(folder('leather_wrinkled')), (.02, .02, .55, .98), W, H, 120, 3)
    hide = lum(hide)
    hide = np.clip(.5 + (hide - ndimage.gaussian_filter(hide, 30, mode='wrap')) / hide.std() * .20, 0, 1)
    bark = size(flat('bark_pale-rough')[..., None].repeat(3, -1), W, H)[..., 0]
    net = np.clip(np.abs(np.sin((u * 26 + v * 9 + .10 * np.sin(v * 40)) * np.pi)) * np.abs(np.sin((u * 26 - v * 9 + 1) * np.pi)) * 1.6, 0, 1)      # a pale net over the stem
    stem = ramp(.34 + .30 * net * step(0, w[5], v) + .40 * (bark - .5) + .25 * (soft - .5) + .20 * step(0, w[5], v), '#7c5b3b', '#b7946a', '#dcc49c', '#f0e2c4')
    pores = ramp(.45 + .5 * (size(flat('fur_curly')[..., None].repeat(3, -1), W, H)[..., 0] - .5) + .3 * (soft - .5), '#a08a4c', '#cdb878', '#e4d6a2')
    rim, up = w[10], step(w[11], w[14], v)
    cap_ = ramp(.52 - .30 * up + .50 * (soft - .5) + .55 * (hide - .5) + .30 * np.exp(-((v - rim) / .035) ** 2), '#3a1c0c', '#6d3714', '#9f5a22', '#c98a44', '#e8bf84')
    c = mix(mix(stem, pores, step(w[7] - .006, w[7] + .006, v)[..., None]), cap_, step(rim - .012, rim + .004, v)[..., None])
    c = mix(c, ramp(bark, '#3b2817', '#7a5632'), (step(.10, .02, v + .05 * (bark - .5)) * .8)[..., None])
    r, y, on, d = middle(prof, .037)
    f = np.repeat(np.repeat(size(flat('wood_beam-rough')[..., None].repeat(3, -1), 96, 96), 3, 0), 3, 1)
    q = mix(hexc('#ecdfc6'), hexc('#fbf5e6'), step(.001, .006, d)[..., None]) * (.90 + .18 * f)
    under = np.interp(r, [.013, .015, .022, .029, .0335, .0356], [.0335, .0352, .0336, .0326, .0342, .0385])
    tube = step(.0128, .0145, r) * step(.0350, .0335, r) * step(.0082, .0070, y - under)
    q = mix(q, ramp(.35 + .45 * (.5 + .5 * np.cos(r / .0011 * 2 * np.pi)), '#8f8146', '#c4b472', '#ded09a'), tube[..., None])
    q = mix(q, hexc('#8a4a1f'), (step(.0016, .0005, d) * step(.034, .038, y))[..., None])
    q = mix(q, hexc('#c9b08a'), (step(.0014, .0005, d) * step(.034, .031, y) * .8)[..., None])
    b.v *= 1.2                                                                         # the biggest of them all
    spine = upright(bend, .037, .0616)
    write('Penny_Bun', b, size(c, S, S // 2), size(q, 96, 96), (0, spine[1] * 1.2, [p * 1.2 for p in spine[2]]), ', profile = true, tall = %.3f' % (BIG * 1.2))


# ------------------------------------------------------------ oyster mushroom: a shelf of fans, as it breaks off the trunk. The trunk is at -Z
class Many:
    """many closed bodies in one picture. Each brings the box of the picture it is painted with"""
    def __init__(self):
        self.v, self.n, self.t, self.m, self.k = [], [], [], [], 0

    def add(self, b, box, uv=None, move=None):
        v, n = b.v, b.n
        if move is not None:
            v, n = v @ move[0].T * move[2] + move[1], n @ move[0].T
        self.v.append(v)
        self.n.append(n)
        self.t.append(b.t + self.k)
        q = np.stack([b.u, b.w], -1) if uv is None else uv
        self.m.append(np.stack([(box[0] + 1 + q[:, 0] * (box[2] - box[0] - 2)) / S, (box[1] + 1 + q[:, 1] * (box[3] - box[1] - 2)) / S], -1))
        self.k += len(v)
        return self

    def done(self):
        self.v, self.n, self.t = np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.t)
        m = np.concatenate(self.m)
        self.uv = lambda: m
        return self


def spin(ax, deg):
    a, (x, y, z) = math.radians(deg), np.asarray(ax, float) / np.linalg.norm(ax)
    c, s, d = math.cos(a), math.sin(a), 1 - math.cos(a)
    return np.array([[c + x * x * d, x * y * d - z * s, x * z * d + y * s], [y * x * d + z * s, c + y * y * d, y * z * d - x * s], [z * x * d - y * s, z * y * d + x * s, c + z * z * d]])


def oyster_mushroom():
    K = 20
    # each ring: how wide, how far out its middle is, how high; from the stem over the gills to the rim and back over the top
    rows = [(0, -3, -9), (6, -2, -8), (7.5, 2, -3), (13, 10, 2), (24, 20, 6.5), (33, 27, 10), (35.5, 28.5, 12.5), (33, 27.5, 15), (24, 21, 16.0), (12, 11, 13.5), (0, 3, 8)]
    pic = Many()

    def fan(seed, much):
        rings = []
        for i, (r, z, y) in enumerate(rows):
            a = turn(K)
            q = much * (r / 35) ** 2
            shape = 1 + q * wob(a, (3, .075, seed), (5, .05, seed * 2), (7, .02, 1 + seed)) - .12 * (r / 35) * np.cos(a - np.pi / 2) ** 3 * -1
            rings.append((np.array([0, y, z]) * .001, [1, 0, 0], [0, 0, 1], r * .001 * shape))
        b = Body(rings, K)
        v = b.v.reshape(len(rows), K + 1, 3)
        for i, (r, z, y) in enumerate(rows[1:-1], 1):
            a = np.append(turn(K), 0)
            v[i, :, 1] += .001 * (r / 35) ** 2 * (np.sin(a * 3 + seed) * 2.0 + np.sin(a * 2 + seed * 3) * 1.6)
        b.v = v.reshape(-1, 3)
        return b

    box = (0, 0, S, S // 2)
    for yaw, at, big, seed in ((-24, (-14, 12, 2), 1.0, .5), (26, (13, 27, 0), .86, 1.9), (-6, (-4, 41, -2), .66, 3.3)):
        pic.add(fan(seed, 1.0), box, None, (spin((0, 1, 0), yaw) @ spin((1, 0, 0), -8), np.array(at) * .001, big))
    pic.done()
    low = pic.v[:, 1].min()
    pic.v[:, 1] -= low
    run = along([(r + z * .5, y) for r, z, y in rows])
    H, W = 256, 512
    v, u = np.meshgrid(np.arange(H) / H, np.arange(W) / W, indexing='ij')
    soft, fibre = fbm(H, W, 5, 1.5, 7.), size(flat('wood_beam-rough')[..., None].repeat(3, -1), W, H)[..., 0]
    felt = size(flat('leather_worn-dark')[..., None].repeat(3, -1), W, H)[..., 0]
    gill = .5 + .5 * np.cos((u + .004 * np.sin(v * 30)) * 2 * np.pi * 52)
    under = ramp(.30 + .52 * gill + .3 * (soft - .5) + .2 * (fibre - .5), '#8d7a62', '#c4b398', '#e6dac2', '#f6eedc')
    top = ramp(.40 + .60 * (soft - .5) + .45 * (felt - .5) + .30 * step(.92, .62, v) * 0 + .34 * np.exp(-((v - run[6]) / .05) ** 2), '#2f2c2e', '#4f4a4b', '#756b66', '#9c8f82', '#c6b8a4')
    rim = run[6]
    c = mix(under, top, step(rim - .01, rim + .01, v)[..., None])
    n = 128
    f = size(flat('wood_beam-rough')[..., None].repeat(3, -1), n, n)
    q = hexc('#efe6d4') * (.84 + .28 * f)
    write('Oyster_Mushroom', pic, size(c, S, S // 2), q, (0, .062, [np.array([0, .018, .055])] * 16))


# ------------------------------------------------------------ kama, the truffle of the dry earth: a knob with deep folds, sand in its cracks
def truffle():
    K = 20
    ys = [0, .4, 4, 10, 17, 24, 30, 35, 38.4, 39]
    rs = [0, 11, 21, 27, 29, 27.6, 23, 15.6, 7, 0]
    fold = lambda i, a: -(.20 * np.exp(-((a - 1.3 - ys[i] * .012) / .22) ** 2) + .15 * np.exp(-((a - 3.6 + ys[i] * .016) / .20) ** 2) + .13 * np.exp(-((a - 5.2) / .20) ** 2)) * np.sin(np.pi * i / 9) \
        + wob(a, (2, .07, .4), (3, .05, 1 + ys[i] * .05), (5, .03, ys[i] * .1))
    b = turned(list(zip(rs, ys)), K, foot=fold, bend=lambda y: np.array([.003 * np.sin(y * 90), 0, 0]))
    H, W = 256, 512
    v, u = np.meshgrid(np.arange(H) / H, np.arange(W) / W, indexing='ij')
    soft = fbm(H, W, 5, 1.6, 11.)
    earth = size(flat('ground_earth-stony')[..., None].repeat(3, -1), W, H)[..., 0]
    crack = quilt(np.repeat(flat('leather_cracked', None, 1024)[..., None], 3, -1), (0, 0, 1, 1), W, H, 130, 5, scale=.7)[..., 0]
    line = np.exp(-(np.abs(N.fbm(np.stack([v * 7, 9 + 2.6 * np.cos(u * 2 * np.pi), 9 + 2.6 * np.sin(u * 2 * np.pi)], -1), 1., 2) - .5) / .012) ** 2)
    deep = sum(np.exp(-(((u * 2 * np.pi - at) / .13) ** 2)) for at in (1.55, 3.3, 5.2)) * np.sin(np.pi * v)
    c = ramp(.50 + .55 * (soft - .5) + .50 * (earth - .5) + .30 * (crack - .5) - .42 * line - .34 * deep, '#3a2514', '#7a5530', '#ab8150', '#cda570', '#e6cb9c')
    n = 128
    y, x = np.meshgrid(np.linspace(-1.06, 1.06, n * 3), np.linspace(-1.06, 1.06, n * 3), indexing='ij')
    g = N.fbm(np.stack([x * 2.2 + 5, y * 2.2 + 5, 0 * x + 3], -1), 1., 3)
    vein = np.exp(-(np.abs(g - .50) / .020) ** 2) + .7 * np.exp(-(np.abs(g - .60) / .014) ** 2)
    q = ramp(.5 + .9 * (g - .5), '#d0ab86', '#e2c6a2', '#f0dcc0')
    q = mix(q, hexc('#a8745a'), np.clip(vein * .75, 0, 1)[..., None])
    q = mix(q, hexc('#7a5230'), step(.90, 1.0, np.hypot(x, y))[..., None])
    write('Truffle', b, size(c, S, S // 2), size(q, n, n), (0, .039, [np.array([0, 0, max(np.interp(y, ys, rs), 7) * .001]) for y in np.linspace(0, 39, 16)]))


# ------------------------------------------------------------ herbs
LEAF, STALK = (0, 0, S, 96), (0, 96, S, 128)


def leaf(L, prof, fold=.25, thick=.0009, curl=0., twist=0.):
    """a thin closed leaf from its stalk at 0 along -Z, upper side up. prof: [(where 0..1, half its width / L)]"""
    rings = []
    for i, (s, w) in enumerate(prof):
        w = w * L
        y = curl * L * (s - s * s * 1.7)
        a = twist * s
        x_, y_ = np.array([math.cos(a), math.sin(a), 0]), np.array([-math.sin(a), math.cos(a), 0])
        t = thick * (1 if 0 < i < len(prof) - 1 else 0)
        rings.append((np.array([0, y, -s * L]), x_, y_, np.array([w, t - fold * w, w, t + fold * w])))
    b = Body(rings, 4)
    lift = b.v.reshape(len(prof), 5, 3)
    for i in range(1, len(prof) - 1):
        lift[i, 0::2, 1] += 0
    b.w = np.repeat([min(max(s, 0), 1) for s, _ in prof], 5)
    if prof[0][0] > prof[1][0]:                                                         # two lobes that reach back past the stalk
        z = -(prof[0][0] + .012) * L
        for c in (1, 3):                                                                # level with what follows: a knife finds no fold in it
            ys = []
            for e in (0, 2):
                q, u, v = lift[1, e], lift[2, e] - lift[1, e], lift[2, c] - lift[1, e]
                m = np.cross(u, v)
                ys.append(q[1] - (m[0] * (0 - q[0]) + m[2] * (z - q[2])) / m[1])
            lift[1, c] = [0, np.mean(ys), z]
        lift[0] = [0, (lift[1, 1, 1] + lift[1, 3, 1]) / 2, -prof[0][0] * L]
        b.w.reshape(len(prof), 5)[1, 1::2] = prof[0][0] + .012
    return b


def sheet(L, prof, fold=.25, curl=0.):
    """the same with only one side, for what stands in the ground"""
    P, U = [], []
    for s, w in prof:
        y = curl * L * (s - s * s * 1.7)
        P.append([(-w * L, y, -s * L), (0, y - fold * w * L, -s * L), (w * L, y, -s * L)])
        U.append([(.5, s), (.25, s), (0., s)])
    P, U = np.array(P), np.array(U)
    if prof[0][0] > prof[1][0]:
        P[1, 1, 2] = -(prof[0][0] + .012) * L
        U[1, 1, 1] = prof[0][0] + .012
    t = []
    for i in range(len(P) - 1):
        for j in range(2):
            a, b, c, d = i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3
            t += [(a, b, c), (a, c, d)]
    P, U = P.reshape(-1, 3), U.reshape(-1, 2)
    t = np.array([q for q in t if np.linalg.norm(np.cross(P[q[1]] - P[q[0]], P[q[2]] - P[q[0]])) > 1e-9])
    o = Body.__new__(Body)
    o.v, o.t = P, t
    o.n = np.tile([0., 1., 0.], (len(P), 1))
    o.n[0::3, 0], o.n[2::3, 0] = .35, -.35
    o.n /= np.linalg.norm(o.n, axis=-1, keepdims=True)
    o.u, o.w = U[:, 0], U[:, 1]
    return o


def stalk(pts, r0, r1, k=4):
    pts = np.asarray(pts, float)
    d = np.gradient(pts, axis=0)
    d /= np.linalg.norm(d, axis=-1, keepdims=True)
    rings = []
    n = len(pts)
    for i, p in enumerate(pts):
        x = np.cross(d[i], [.13, .97, .2])
        x /= np.linalg.norm(x)
        rings.append((p, x, np.cross(d[i], x), np.full(k, r0 + (r1 - r0) * i / (n - 1))))
    rings = [(pts[0], rings[0][1], rings[0][2], np.full(k, .0001))] + rings + [(pts[-1], rings[-1][1], rings[-1][2], np.full(k, .0001))]
    return Body(rings, k)


def look(d, up=(0, 1, 0)):
    """turns -Z to d, and Y as near to `up` as it can be"""
    z = -np.asarray(d, float) / np.linalg.norm(d)
    x = np.cross(up, z)
    x /= max(np.linalg.norm(x), 1e-9)
    return np.stack([x, np.cross(z, x), z], -1)


OVAL = [(0, .015), (.16, .20), (.42, .31), (.72, .22), (1, .0)]
LANCE = [(0, .012), (.10, .02), (.30, .085), (.55, .115), (.80, .075), (1, .0)]
ARROW = [(.13, .0), (.0, .20), (.24, .150), (.52, .185), (.82, .09), (1, .0)]


def leaf_picture(ramp_top, ramp_under, veins='beech', crinkle=.5, edge=None):
    """one leaf, pulled straight out of the scan so that its rib is in the middle and its rim is the rim"""
    c = np.asarray(Image.open(os.path.join(folder('leaves_beech'), 'colour.jpg')).convert('RGB'), float) / 255
    n = c.shape[0]
    g = np.zeros((288, 384))
    if veins == 'beech':
        x0, y0, x1, y1 = [q * n for q in (.035, .025, .315, .335)]                     # the first leaf of nine, stalk below
        t = np.linspace(.02, .985, 288)[:, None]                                       # from the stalk to the tip
        half = np.interp(t, [0, .1, .25, .45, .65, .85, 1], [.01, .22, .40, .465, .41, .24, .02])
        x = np.linspace(-1, 1, 384)[None] * .97
        px = (x0 + x1) / 2 + x * half * (x1 - x0)
        py = y1 - t * (y1 - y0) + 0 * px
        q = lum(c)
        g = ndimage.map_coordinates(q, [py, px], order=1)
        g = g - ndimage.gaussian_filter(g, 26, mode='nearest')
        g = np.clip(.5 + g / g.std() * .20, 0, 1)
    else:                                                                              # ribs that run along it, as in grass and wild garlic
        x = np.linspace(-1, 1, 384)[None] + np.zeros((288, 1))
        f = size(np.rot90(flat('reed_thatch'))[..., None].repeat(3, -1), 384, 288)[..., 0] * 0
        rib = .5 + .5 * np.cos(np.sign(x) * np.abs(x) ** .85 * np.pi * 9)
        f = size(flat('wood_grey-raw')[..., None].repeat(3, -1), 384, 288)[..., 0]
        g = np.clip(.30 + .26 * rib + .45 * (f - .5) + .25, 0, 1)
    x = np.linspace(-1, 1, 384)[None]
    rib = np.exp(-(x / .045) ** 2) * np.linspace(1, .4, 288)[:, None]
    bumps = N.fbm(np.stack([*np.meshgrid(np.arange(288) / 26, np.arange(384) / 26, indexing='ij'), np.zeros((288, 384))], -1), 1., 3)
    bumps = (bumps - bumps.min()) / np.ptp(bumps)
    top = ramp(.30 + .40 * (g - .5) + crinkle * (bumps - .5) + .42 * rib + .10 * np.abs(x), *ramp_top)
    under = ramp(.50 + .45 * (g - .5) + .35 * rib + .2 * (bumps - .5), *ramp_under)
    if edge:
        top = mix(top, hexc(edge), (step(.80, 1., np.abs(x)) * .6)[..., None] * np.ones((288, 1, 1)))
    return np.concatenate([size(top, S // 2, 96), size(under, S // 2, 96)], 1)


def herb(name, bunch, wild, leaf_, stalk_, flesh, seed=0):
    """writes the bunch as food and what grows in the ground beside it"""
    bunch.done()
    bunch.v[:, 1] -= bunch.v[:, 1].min()
    skin = np.zeros((S // 2, S, 3))
    skin[:96] = leaf_
    f = size(np.rot90(flat('reed_thatch'))[..., None].repeat(3, -1), S, 32)[..., 0]
    skin[96:] = ramp(.45 + .8 * (f - .5), *stalk_)
    if hasattr(bunch, 'spot'):                                                         # a last corner for flowers and the thread
        skin[98:126, 200:254] = bunch.spot
    q = size(flat('wood_beam-rough')[..., None].repeat(3, -1), 128, 128)
    write(name, bunch, skin, ramp(q[..., 0], *flesh), (0, .03, [np.array([0, 0, .06])] * 16))
    wild.done()
    v = wild.v * BIG
    glb.add('Wild_' + name, v, wild.n, wild.uv(), wild.t, mat)
    print('  Wild_%-14s %4d triangles, %s to %s' % (name, len(wild.t), (v.min(0) * 1000).round(), (v.max(0) * 1000).round()))


STEM_BOX = (0, 97, 196, 127)
SPOT_BOX = (200, 98, 254, 126)


def sprig(into, base, way, L, big, n, seed, one, stalk_box=STEM_BOX):
    """a stalk with single leaves going round it, never two against each other: from above that would be a cross"""
    r = np.random.default_rng(seed)
    way = np.asarray(way, float) / np.linalg.norm(way)
    side = np.cross(way, [.2, .3, .93])
    side /= np.linalg.norm(side)
    pts = [np.asarray(base) + way * L * t + side * L * .06 * math.sin(t * 3 + seed) for t in (0, .35, .7, 1)]
    into.add(stalk(pts, .0016, .0009), stalk_box)
    up = np.cross(side, way)
    for i in range(n):
        t = .22 + .78 * i / (n - 1)
        a = i * 2.05 + seed                                                             # 117 degrees on each time: three and more, never four
        out = side * math.cos(a) + up * math.sin(a)
        d = out * (1 - .55 * t ** 3) + way * (.35 + .9 * t ** 3)
        p = np.asarray(base) + way * L * t + side * L * .06 * math.sin(t * 3 + seed)
        s = big * (1.0 - .55 * t ** 2) * r.uniform(.9, 1.1)
        into.add(one(s), LEAF, None, (look(d, way), p, 1.))


def thread(into, at, r, box):
    """a straw round the stalks"""
    b = Body([(np.asarray(at) + [0, 0, z], [1, 0, 0], [0, 1, 0], np.full(6, q)) for z, q in ((-.0032, .0001), (-.0030, r), (.0030, r * 1.05), (.0032, .0001))], 6)
    into.add(b, box)


STRAW = lambda: ramp(size(flat('reed_thatch')[..., None].repeat(3, -1), 54, 28)[..., 0], '#6f5426', '#b08c48', '#d9bc78')


def mint():
    top, under = leaf_picture(('#143014', '#2a5e24', '#4a9038', '#86bc5c'), ('#4b7440', '#7fa468', '#a9c78c'), crinkle=.75), None
    b = Many()
    for i, (x, dx, L) in enumerate(((-.007, -.26, .085), (.0, .04, .098), (.007, .30, .082))):
        sprig(b, (x * .4, .010 + .004 * (i % 2), .045), (dx, .05, -1), L, .034, 7, 1 + i * 2, lambda s: leaf(s, OVAL, .22, curl=.45))
    thread(b, (0, .011, .036), .0050, SPOT_BOX)
    b.spot = STRAW()
    w = Many()
    for i, (x, z, dx, dz, L) in enumerate(((-.018, .004, -.22, .10, .105), (.012, -.012, .12, -.20, .128), (.012, .018, .24, .20, .088))):
        sprig(w, (x, -.012, z), (dx, 1, dz), L, .038, 8, 3 + i * 2, lambda s: sheet(s, OVAL, .22, .45))
    herb('Mint', b, w, top, ('#24401c', '#4d6f30', '#7f8f4a'), ('#2c5a24', '#4f8a3c', '#7db05c'))


def wild_garlic():
    pic = leaf_picture(('#163814', '#2c6424', '#4f9238', '#86bf58'), ('#4f8038', '#7cab54', '#a5cb78'), 'long', .25)
    b = Many()
    for i, (x, a, L, c) in enumerate(((-.008, .20, .125, .30), (-.004, .10, .140, .42), (.001, -.03, .132, .34), (.005, -.14, .138, .46), (.009, -.24, .118, .30))):
        d = np.array([-math.sin(a), .06 + .02 * i, -math.cos(a)])
        p = np.array([x * .5, .006 + .0028 * (i * 2 % 5), .052])
        b.add(leaf(L, LANCE, .30, curl=c, twist=.25 * (i - 2)), LEAF, None, (look(d), p, 1.))
        b.add(stalk([p + [0, 0, .010], p - d * -.012, p + d * .030], .0022, .0013), STEM_BOX)
    thread(b, (0, .012, .046), .0056, SPOT_BOX)
    b.spot = STRAW()
    w = Many()
    for i in range(5):
        a = i * 2 * math.pi / 5 + .3 * math.sin(i * 5)
        d = np.array([math.cos(a) * .62, 1, math.sin(a) * .62])
        out = np.array([math.cos(a), 0, math.sin(a)])
        w.add(sheet(.135 - .012 * (i % 3), LANCE, .30, -.55), LEAF, None, (look(d, -out + [0, .3, 0]), out * .006 + [0, -.012, 0], 1.))
    w.add(stalk([(0, -.01, 0), (.004, .06, .002), (.006, .115, .004)], .0014, .0010, 3), STEM_BOX)
    for i in range(9):                                                                  # a ball of small white stars
        a, y = i * 2.4, 1 - 2 * (i + .5) / 9
        r = math.sqrt(1 - y * y)
        p = np.array([.006 + .011 * r * math.cos(a), .118 + .010 * y, .004 + .011 * r * math.sin(a)])
        w.add(Body([(p + [0, h, 0], [1, 0, 0], [0, 0, 1], np.full(3, q)) for h, q in ((-.004, .0001), (0, .0050), (.004, .0001))], 3), (4, 97, 5, 98), np.zeros((12, 2)))
    herb('Wild_Garlic', b, w, pic, ('#7f9a52', '#b9c98a', '#e6ebc8'), ('#3c7a2c', '#66a444', '#9cc870'))


def sorrel():
    pic = leaf_picture(('#1c4412', '#3a7420', '#649c30', '#a2c456'), ('#648a34', '#90b050', '#b8cc78'), crinkle=.35, edge='#8a4a2a')
    b = Many()
    for i, (x, a, L, c, z) in enumerate(((-.008, .34, .078, .30, 0), (-.004, .14, .090, .42, -.022), (.002, -.02, .094, .30, -.034), (.005, -.18, .086, .46, -.018), (.009, -.36, .076, .30, .002))):
        d = np.array([-math.sin(a), .04 + .02 * (i % 3), -math.cos(a)])
        p = np.array([x * .5, .006 + .0028 * (i * 2 % 5), .055])
        far = .045 - z
        b.add(stalk([p, p + d * far * .5 + [0, .003, 0], p + d * (far + .010)], .0017, .0012), STEM_BOX)
        b.add(leaf(L, ARROW, .28, curl=c, twist=.2 * (i - 2)), LEAF, None, (look(d), p + d * far, 1.))
    thread(b, (0, .012, .046), .0054, SPOT_BOX)
    b.spot = STRAW()
    w = Many()
    for i in range(7):                                                                  # seven all the way round: a full rosette, and never four that point like a cross
        a = i * 2 * math.pi * 2 / 7 + .3
        out = np.array([math.cos(a), 0, math.sin(a)])
        up = .055 + .012 * (i % 3)
        p = out * .034 + [0, up, 0]
        w.add(stalk([(0, -.012, 0), out * .012 + [0, up * .6, 0], p], .0016, .0011, 3), STEM_BOX)
        w.add(sheet(.088 - .007 * (i % 3), ARROW, .28, .20), LEAF, None, (look(out * .8 + [0, .75, 0], -out + [0, .6, 0]), p - out * .008, 1.))
    herb('Sorrel', b, w, pic, ('#5a1c12', '#93402a', '#b57a48'), ('#4a7a20', '#78a434', '#a8c860'))


def thyme():
    """thin woody twigs, set all round with leaves so small that the picture shows them, and lilac heads"""
    H, W = 96, 256
    r = np.random.default_rng(8)
    pic = np.ones((H * 3, W * 3, 3)) * hexc('#1d2a16')
    Y, X = np.mgrid[:H * 3, :W * 3]
    for _ in range(1500):
        cx, cy, a = r.uniform(0, W * 3), r.uniform(0, H * 3), r.normal(0, .7)
        dx = (X - cx + W * 1.5) % (W * 3) - W * 1.5
        dy = Y - cy
        u, v = dx * math.cos(a) + dy * math.sin(a), -dx * math.sin(a) + dy * math.cos(a)
        m = (u / 7) ** 2 + (v / 15) ** 2 < 1
        shade = r.uniform(.0, 1)
        lit = np.clip(.5 - u / 16 + shade * .4 - .2, 0, 1)
        pic[m] = ramp(lit[m], '#294a1c', '#4f7a34', '#7ea456', '#abc684')
    bloom = step(.80, .93, np.arange(H * 3) / (H * 3))[:, None]
    dots = ndimage.gaussian_filter(r.random((H * 3, W * 3)), 4)
    dots = step(dots.mean(), dots.mean() + dots.std(), dots) * bloom
    pic = mix(pic, ramp(r.random((H * 3, W * 3)) * .4 + .4, '#6e4a78', '#a77fae', '#d3b4d2'), dots[..., None])
    pic = size(pic, W, H)

    def twig(into, base, way, L, seed, k=6, n=11):
        """whorls of three small leaves, each turned against the one below, on a thread of a stalk"""
        way = np.asarray(way, float) / np.linalg.norm(way)
        side = np.cross(way, [.2, .3, .93])
        side /= np.linalg.norm(side)
        up = np.cross(side, way)
        rings, ws = [], []
        for i in range(n):
            t = i / (n - 1)
            leafy = i % 2 == 0 and t > .2
            p = np.asarray(base) + way * L * (t + (.035 if leafy else 0)) + side * L * .10 * math.sin(t * 2.6 + seed)
            a = turn(k) + seed + (i // 2) * 1.05
            r_ = np.full(k, .0015 * (1 - .3 * t))
            if leafy:
                r_ = (.0088 if k > 3 else .0098) * (1 - .45 * t) * (np.where(np.arange(k) % 2, .30, 1.) if k > 3 else 1.)
            rings.append((p, side, up, r_ * np.ones(k) if 0 < i < n - 1 else np.full(k, .0002)))
            ws.append(t)
        b = Body(rings, k)
        b.w = np.repeat(ws, k + 1)
        into.add(b, LEAF)

    b = Many()
    for i in range(7):
        a = (i - 3) * .15
        twig(b, (a * .02, .007 + .0045 * (i * 3 % 4), .050), (a, .05 + .04 * (i % 3), -1), .098 + .014 * math.sin(i * 2.3), i * 1.3)
    thread(b, (0, .012, .036), .0056, SPOT_BOX)
    b.spot = STRAW()
    w = Many()
    for i in range(13):
        a, q = i * 2.4, math.sqrt((i + .5) / 13)
        d = np.array([math.cos(a) * q * 1.1, 1, math.sin(a) * q * 1.1])
        twig(w, (math.cos(a) * q * .030, -.010, math.sin(a) * q * .030), d, .072 - .014 * q, i * 1.1, 3, 9)
    herb('Thyme', b, w, pic, ('#3a2818', '#6b4c30', '#92704a'), ('#3f5a2e', '#6d8650', '#97a878'))


# ------------------------------------------------------------ the basket, the ground under the finds, sumac: all in gather.png
T = 256
WICKER, BRAID, CONE, FROND, MOSS, EARTH, WOOD = (0, 0, 256, 72), (0, 72, 256, 96), (0, 96, 64, 160), (0, 160, 64, 256), (64, 96, 160, 192), (160, 96, 256, 192), (64, 192, 256, 224)
TH = 384                                                                               # its height
HAZEL, BARK = (0, 256, 128, 384), (128, 256, 256, 288)
FALLEN = (128, 288, 192, 384)                                                         # a yellow walnut leaf on its way down
thing = glb.material('Things')


def hazel_twig():
    """one twig with its leaves, seen flat, its foot in the middle of the lower edge: colour and what is there"""
    n = 512
    c, hole = np.ones((n, n, 3)) * hexc('#3a2a1a'), np.zeros((n, n))
    Y, X = np.mgrid[:n, :n].astype(float)
    r = np.random.default_rng(4)
    line = lambda t: (n * (.5 + .05 * math.sin(t * 4)), n * (1 - .74 * t))
    for i in range(80):
        x, y = line(i / 79)
        hole[(X - x) ** 2 + (Y - y) ** 2 < (7.5 - 4 * i / 79) ** 2] = 1
    tones = [('#20270f', '#3b461d', '#59602a', '#78753c'), ('#282d12', '#474d20', '#66672d', '#857b40'), ('#322b12', '#584c20', '#7a652e', '#96773c')]
    for i in range(8):                                                                    # left and right by turns, the last one at the tip
        t = .16 + .84 * i / 7
        x, y = line(min(t, .97))
        w = (1 if i % 2 else -1) if i < 7 else .1
        a = w * (1.18 - .35 * t) + r.uniform(-.12, .12)
        L = n * (.36 - .07 * t) * r.uniform(.92, 1.08)
        d = np.array([math.sin(a), -math.cos(a)])
        u = ((X - x) * d[0] + (Y - y) * d[1]) / L                                         # along the leaf, 0 to 1
        v = ((X - x) * -d[1] + (Y - y) * d[0]) / L
        half = np.interp(u, [0, .06, .16, .32, .52, .72, .88, 1], [.03, .05, .27, .42, .44, .34, .14, 0]) * (1 + .05 * np.sin(u * 70))
        lf = leaf_picture(tones[i % 3], ('#6f7440', '#969a5c', '#b4b27a'), crinkle=.6)[:, :S // 2]
        q = np.abs(v) / np.maximum(half, 1e-6)
        m = (u > 0) & (u < 1) & (q < 1)
        px = np.clip((v / np.maximum(half, 1e-6) * .5 + .5) * (lf.shape[1] - 1), 0, lf.shape[1] - 1).astype(int)
        py = np.clip(u * (lf.shape[0] - 1), 0, lf.shape[0] - 1).astype(int)
        shade = 1 - .35 * step(.70, 1., q) - .16 * (v > 0)
        c[m] = (lf[py, px] * shade[..., None])[m]
        hole[m] = 1
    k = n // 128
    small = hole.reshape(128, k, 128, k).mean((1, 3))
    col = (c * hole[..., None]).reshape(128, k, 128, k, 3).sum((1, 3)) / np.maximum(hole.reshape(128, k, 128, k).sum((1, 3)), 1)[..., None]
    col[small == 0] = hexc('#4d5a22')
    return np.clip(col, 0, 1), (small > .45).astype(float)


def things_picture():
    c = np.zeros((TH, T, 3))
    hole = np.ones((TH, T))

    def lay(box, q):
        c[box[1]:box[3], box[0]:box[2]] = np.clip(q, 0, 1)
    # wicker: every strand goes over one stake and under the next, the row above the other way round
    k, h, w = 4, 72, 256
    y, x = np.meshgrid((np.arange(h * k) + .5) / k, (np.arange(w * k) + .5) / k, indexing='ij')
    row = np.floor(y / 5.14)
    v = y / 5.14 - row
    wave = np.cos((x / 16. + row) * np.pi)                                                # 1: in front, -1: behind the stake
    round_ = np.sqrt(np.clip(1 - (2 * v - 1) ** 2, 0, 1))
    grain = size(flat('reed_thatch').T[..., None].repeat(3, -1), w * k, h * k)[..., 0]
    tone = N(np.stack([row * 3.7, np.floor((x / 16. + row) / 2) * 1.3, 0 * x], -1), 1.)
    g = .12 + .50 * round_ * (.62 + .38 * wave) + .26 * (grain - .5) + .34 * (tone - .5)
    stake = np.abs(((x + 8) / 16. % 1) - .5) < .17
    g = np.where((wave < -.55) & stake, .20 + .30 * (grain - .3), g)
    lay(WICKER, size(ramp(g, '#24150a', '#5a3a1c', '#93683a', '#c09a5c', '#ddbf86'), w, h))
    y, x = np.meshgrid((np.arange(24 * k) + .5) / k, (np.arange(w * k) + .5) / k, indexing='ij')
    a = (x / 14. + y / 24. * 1.) % 1
    g = .10 + .62 * np.sqrt(np.clip(1 - (2 * a - 1) ** 2, 0, 1)) + .24 * (size(flat('reed_thatch').T[..., None].repeat(3, -1), w * k, 24 * k)[..., 0] - .5)
    lay(BRAID, size(ramp(g, '#24150a', '#5a3a1c', '#8a6034', '#b58d50', '#d2b176'), w, 24))
    # sumac: hundreds of small velvet berries
    r = np.random.default_rng(3)
    n = 64 * 3
    q = np.ones((n, n, 3)) * hexc('#32070b')
    Y, X = np.mgrid[:n, :n]
    for _ in range(620):
        cx, cy, R = r.uniform(0, n), r.uniform(0, n), r.uniform(5, 7.5)
        dx, dy = (X - cx + n / 2) % n - n / 2, (Y - cy + n / 2) % n - n / 2
        m = dx * dx + dy * dy < R * R
        lit = np.clip(.42 - (dy + .5 * dx) / R * .32 + r.uniform(-.12, .16), 0, 1)
        q[m] = ramp(lit[m], '#4c0c12', '#8d1a20', '#bc3a34', '#dc7a62')
    lay(CONE, size(q, 64, 64))
    lf = leaf_picture(('#4a120c', '#94281a', '#cf5324', '#e98f3c'), ('#7a3020', '#b0603a', '#cc8a56'), crinkle=.5)
    lay(FROND, np.rot90(size(lf[:, :S // 2], 96, 64), 1))
    c[HAZEL[1]:HAZEL[3], HAZEL[0]:HAZEL[2]], hole[HAZEL[1]:HAZEL[3], HAZEL[0]:HAZEL[2]] = hazel_twig()
    b = flat('bark_dark-smooth')
    lf = leaf_picture(('#4a3210', '#80601c', '#a88430', '#c4a752'), ('#8a7440', '#ab935a', '#c4b07a'), crinkle=.7)[:, :S // 2]
    lay(FALLEN, size(lf, 64, 96))
    lay(BARK, size(ramp(.12 + .7 * b, '#1a110a', '#3b291a', '#5c4530', '#7c6349'), 128, 32))
    q = flat('moss_ground')
    n = 96 * 4
    m = size(q[..., None].repeat(3, -1), n, n)[..., 0]
    clump = ndimage.gaussian_filter(np.random.default_rng(5).random((n, n)), 7, mode='wrap')
    clump = (clump - clump.mean()) / clump.std()
    lay(MOSS, size(ramp(.12 + .52 * m + .15 * clump, '#2c3514', '#565f27', '#858a3e', '#b3ae5e'), 96, 96))
    y, x = np.mgrid[:96, :96] / 95. * 2 - 1                                                # its edge is ragged: tufts, not a line
    r, a = np.hypot(x, y), np.arctan2(y, x)
    rag = .80 + .07 * np.sin(a * 5 + 1) + .05 * np.sin(a * 11 + 2) + .10 * (size(clump[..., None].repeat(3, -1) * .25 + .5, 96, 96)[..., 0] - .5) * 2
    tuft = np.random.default_rng(9).random((96, 96)) * .16
    hole[MOSS[1]:MOSS[3], MOSS[0]:MOSS[2]] = r < rag + tuft - .06
    e = flat('ground_earth-stony')
    lay(EARTH, size(ramp(.18 + .75 * e, '#4a3420', '#87653f', '#b8925f', '#d8b98a'), 96, 96))
    b = flat('bark_dark-smooth')
    lay(WOOD, size(ramp(.10 + .7 * b, '#1f140d', '#4a3222', '#775539', '#a07a54'), 192, 32))
    Image.fromarray((np.dstack([c, hole]) * 255).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'gather.png'))


class Tris:
    """grids of points with one normal each"""
    def __init__(self):
        self.v, self.n, self.m, self.t, self.c, self.k = [], [], [], [], [], 0

    def grid(self, P, box, uv, flip=False, colour=(1, 1, 1, 1)):
        P, uv = np.asarray(P, float), np.asarray(uv, float)
        a, b = P.shape[:2]
        n = np.zeros_like(P)
        tr = []
        for i in range(a - 1):
            for j in range(b - 1):
                for q in (((i, j), (i, j + 1), (i + 1, j + 1)), ((i, j), (i + 1, j + 1), (i + 1, j))):
                    q = q[::-1] if flip else q
                    w = np.cross(P[q[1]] - P[q[0]], P[q[2]] - P[q[0]])
                    if np.linalg.norm(w) < 1e-10:
                        continue
                    for i_ in q:
                        n[i_] += w
                    tr.append([self.k + x * b + y for x, y in q])
        if np.allclose(P[:, 0], P[:, -1]):
            n[:, 0] = n[:, -1] = n[:, 0] + n[:, -1]
        for i in (0, a - 1):
            if np.allclose(P[i], P[i, 0]):
                n[i] = n[i].sum(0)
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
        self.v.append(P.reshape(-1, 3))
        self.n.append(n.reshape(-1, 3))
        self.m.append(np.stack([(box[0] + 1 + uv[..., 0] * (box[2] - box[0] - 2)) / T, (box[1] + 1 + uv[..., 1] * (box[3] - box[1] - 2)) / TH], -1).reshape(-1, 2))
        self.c.append(np.tile(np.asarray(colour, float), (a * b, 1)))
        self.t += tr
        self.k += a * b
        return self

    def tube(self, pts, r, k, box, long=1., way=None):
        """round a line of points; r: one radius for each"""
        pts = np.asarray(pts, float)
        d = np.gradient(pts, axis=0)
        d /= np.linalg.norm(d, axis=-1, keepdims=True)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=-1))])
        P = []
        for i, p in enumerate(pts):
            x = np.cross(d[i], [.13, .2, .97] if way is None else way)
            x /= np.linalg.norm(x)
            y = np.cross(d[i], x)
            P.append([p + r[i] * (x * math.cos(2 * math.pi * j / k) + y * math.sin(2 * math.pi * j / k)) for j in range(k + 1)])
        ping = lambda q: abs((q * long + 1) % 2 - 1)
        return self.grid(P, box, [[(ping(run[i]), j / k) for j in range(k + 1)] for i in range(len(pts))], flip=True)

    def put(self, name, coloured=False):
        v, n = np.concatenate(self.v), np.concatenate(self.n)
        glb.add(name, v, n, np.concatenate(self.m), np.array(self.t), thing, colours=np.concatenate(self.c) if coloured else None)
        print('  %-14s %4d triangles, %s to %s' % (name, len(self.t), (v.min(0) * 1000).round(), (v.max(0) * 1000).round()))


def basket():
    """it hangs by its handle: the arm goes through along Z, the handle stands across"""
    b = Tris()
    K, AX, AZ = 24, .150, .205
    a = np.arange(K + 1) / K * 2 * math.pi
    ping = lambda q: abs((q + 1) % 2 - 1)
    oval = lambda s, y, off=0.: [((AX * s + off) * math.cos(t), y + .010 * math.cos(2 * t) * (y / .15), (AZ * s + off) * math.sin(t)) for t in a]
    rows = [(.74, .0), (.80, .010), (.905, .045), (.965, .090), (1.0, .140)]
    uv = lambda hs: [[(ping(4 * j / K), h) for j in range(K + 1)] for h in hs]
    b.grid([oval(s, y) for s, y in rows], WICKER, uv([1 - y / .145 for _, y in rows]), flip=True)
    b.grid([oval(s, y, -.009) for s, y in [(.72, .010)] + rows[2:]], WICKER, uv([1 - y / .145 for _, y in [(0, .010)] + rows[2:]]))
    for y, q, fl in ((.010, .72, False), (.001, .74, True)):                              # the bottom, from inside and from below
        b.grid([[(0, y, 0)] * (K + 1), [(AX * q * math.cos(t), y, AZ * q * math.sin(t)) for t in a]], WICKER, [[(.5, .5)] * (K + 1), [(.5 + .3 * math.cos(t), .5 + .5 * math.sin(t)) for t in a]], flip=not fl)
    rim = [((AX - .004) * math.cos(t), .143 + .010 * math.cos(2 * t), (AZ - .004) * math.sin(t)) for t in a]
    P = []
    for j, t in enumerate(a):
        out = np.array([math.cos(t) * AZ, 0, math.sin(t) * AX])
        out /= np.linalg.norm(out)
        P.append([np.array(rim[j]) + .0095 * (out * math.cos(q) + np.array([0, 1, 0]) * math.sin(q)) for q in np.arange(6) / 5 * 2 * math.pi])
    b.grid(P, BRAID, [[(ping(4 * j / K), q / 5) for q in range(6)] for j in range(K + 1)])
    t = np.linspace(-.5, .5, 15)
    top = .372
    arch = [(math.sin(q * math.pi) * (AX - .004) * (1 if abs(q) > .49 else 1.0), .060 + (top - .060) * math.cos(q * math.pi) ** .62, .004 * math.sin(q * 9)) for q in t]
    arch[0], arch[-1] = (-(AX - .013), .040, 0), (AX - .013, .040, 0)
    b.tube(arch, np.where(np.abs(t) > .4, .0070, .0088), 6, BRAID, 4.2, way=(0, 0, 1))
    b.put('Trug')


def hook():
    """a bent twig, driven into the post"""
    b = Tris()
    b.tube([(0, .010, -.02), (0, .004, .06), (.002, .0, .15), (0, -.002, .225), (0, .012, .262), (0, .046, .278), (.002, .062, .279)], [.0165, .0150, .0135, .0125, .0115, .0100, .0002], 6, WOOD, 3.)
    b.put('Hook')


def mound():
    """moss, low and soft: the finds stand on it, so one sees that they grow there"""
    b = Tris()
    K = 14
    a = np.arange(K + 1) / K * 2 * math.pi
    rows = [(0, .030), (.045, .029), (.090, .021), (.135, .008), (.180, -.006)]
    P = [[(r * math.cos(t), y + (.006 * math.sin(3 * t + r * 40) + .003 * math.sin(5 * t + 1) if r else 0), r * math.sin(t)) for t in a] for r, y in rows]
    b.grid(P, MOSS, [[(.5 + .5 * r / .180 * math.cos(t), .5 + .5 * r / .180 * math.sin(t)) for t in a] for r, _ in rows])
    b.put('Mound')


def clods():
    """Dry earth that a truffle has lifted: broken into nine clods with dark cracks between them. The colour of each says where its middle is,
    so that they can be scraped away one after the other"""
    from scipy.spatial import Voronoi
    r = np.random.default_rng(12)
    seeds = [(.020, -.012), (-.040, .030), (.052, .058), (.092, -.026), (.018, -.082), (-.066, -.048), (-.020, .098), (-.108, .034), (.104, .040)]
    far = [(.30 * math.cos(q * 2 * math.pi / 9), .30 * math.sin(q * 2 * math.pi / 9)) for q in range(9)]
    vor = Voronoi(np.array(seeds + far))
    b = Tris()
    high = lambda p: .034 * math.exp(-(p[0] ** 2 + p[1] ** 2) / .0062) - .003
    for i, m in enumerate(seeds):
        poly = np.array([vor.vertices[q] for q in vor.regions[vor.point_region[i]]])
        poly = poly[np.argsort(np.arctan2(poly[:, 1] - m[1], poly[:, 0] - m[0]))]
        poly = np.array([p * min(1, .150 / np.linalg.norm(p)) for p in poly])
        poly = np.concatenate([[p, (p + q) / 2 * r.uniform(.97, 1.02)] for p, q in zip(poly, np.roll(poly, -1, 0))])
        m = poly.mean(0)
        poly = m + (poly - m) * .93                                                         # the cracks
        ring = np.concatenate([poly, poly[:1]])
        K = len(ring)
        P = [[(m[0], high(m) + .007, m[1])] * K, [(m[0] + (p[0] - m[0]) * .75, high(p) + .006, m[1] + (p[1] - m[1]) * .75) for p in ring], [(p[0], high(p) - .001, p[1]) for p in ring],
             [(m[0] + (p[0] - m[0]) * .8, high(p) - .030, m[1] + (p[1] - m[1]) * .8) for p in ring]]
        uv = [[(.5 + x / .34, .5 + z / .34) for x, _, z in row] for row in P]
        b.grid(P, EARTH, uv, colour=(.5 + m[0] / .3, .5 + m[1] / .3, (8 - i + .5) / 9, 1))
    b.put('Clods', True)


CONES = []


def sumac():
    c = Tris()
    K = 9
    ys = np.linspace(0, .118, 10)
    R = lambda i: [.002, .013, .0215, .0225, .0235, .0205, .0185, .0135, .0085, .0004][i]
    P = [[(R(i) * (1 + .13 * math.sin(3 * t + i * 1.9) + .07 * math.sin(5 * t + i)) * math.cos(t) + .004 * math.sin(i * .5), y, R(i) * (1 + .13 * math.sin(3 * t + i * 1.9) + .07 * math.sin(5 * t + i)) * math.sin(t)) for t in np.arange(K + 1) / K * 2 * math.pi] for i, y in enumerate(ys)]
    c.grid(P, CONE, [[(abs((2 * j / K + 1) % 2 - 1), i / 9) for j in range(K + 1)] for i in range(10)], flip=True)
    c.tube([(0, -.022, 0), (0, .004, 0)], [.0042, .0036], 5, WOOD, 1.)
    c.put('Sumac')
    b = Tris()
    r = np.random.default_rng(6)

    def frond(p, d, L):
        d = np.asarray(d, float) / np.linalg.norm(d)
        side = np.cross(d, [0, 1, 0])
        side /= max(np.linalg.norm(side), 1e-6)
        at = lambda s: np.asarray(p) + d * L * s + np.array([0, -.42 * L * s * s, 0])
        for i in range(13):                                                                  # one after the other, left and right, leaning forward: never two against each other
            s = .16 + .84 * i / 12
            w = 1 if i % 2 else -1
            o = at(s)
            on = (at(min(s + .05, 1.05)) - at(s - .02))
            on /= np.linalg.norm(on)
            q = on * (.62 if i < 12 else 1) + side * w * (.60 if i < 12 else 0) + np.array([0, -.52, 0])         # they hang, so one sees them from the side too
            l_ = L * .34 * (1 - .35 * abs(s - .5) * 2)
            across = on
            m = o + q * l_ * .5 + side * w * .008
            b.grid([[o, m - across * l_ * .20], [m + across * l_ * .20, o + q * l_]], FROND, [[(.5, 0), (.02, .5)], [(.98, .5), (.5, 1)]])
        b.grid([[p, at(.5) + side * .004, at(1.0)], [p, at(.5) - side * .004, at(1.0)]], WOOD, [[(0, 0), (.3, 0), (.6, 0)], [(0, .2), (.3, .2), (.6, .2)]])

    for i in range(6):
        a = i * 2.4 + .4
        out = np.array([math.cos(a), 0, math.sin(a)])
        high = [1.18, .92, 1.36, 1.05, .80, 1.26][i]
        spread = [.10, .52, .26, .46, .62, .40][i]
        pts = [out * .03 + [0, -.05, 0], out * spread * .30 + [0, high * .38, 0], out * spread * .72 + [0, high * .74, 0], out * spread + [0, high, 0]]
        b.tube(pts, [.017, .013, .010, .007], 5, WOOD, 1.2)
        tip = pts[-1]
        CONES.append(tip + [0, .020, 0])
        for j in range(7):
            q = a + j * 2.4 + .4 * i
            low = pts[2] + (tip - pts[2]) * (1 - .13 * j)
            frond(low + [0, -.03, 0], (math.cos(q), .50 - .05 * j, math.sin(q)), .36 + .07 * r.random())
    b.put('Sumac_Bush')


def fallen():
    """one leaflet of the walnut tree, folded along its rib and curled at the tip. It comes down aslant and spins, zero in its middle"""
    b = Tris()
    W = [.10, .62, 1., .92, .60, .04]
    P = [[(q * W[i] * .026, .010 * abs(q) * W[i] + .016 * (i / 5) ** 3, .055 - .115 * i / 5) for q in (-1, 0, 1)] for i in range(6)]
    c_, s_ = math.cos(.75), math.sin(.75)
    P = [[(1.3 * (x * c_ - y * s_), 1.3 * (x * s_ + y * c_), 1.3 * z) for x, y, z in q] for q in P]
    b.grid(P, FALLEN, [[((q * W[i] * .98 + 1) / 2, 1 - i / 5) for q in (-1, 0, 1)] for i in range(6)])
    b.put('Leaf')


def hazel():
    """an old hazel: many rods out of one root, bowing outwards, each keeping to its own side, and the kind of rod one breaks off it"""
    r = np.random.default_rng(12)

    def twig(b, foot, way, big, roll):
        """one card: it bends down at its tip. They stand one by one and never go through each other in the middle"""
        way = np.asarray(way, float) / np.linalg.norm(way)
        w = np.cross(way, [0, 1, 0])
        w /= np.linalg.norm(w)
        n_ = np.cross(w, way)
        w = w * math.cos(roll) + n_ * math.sin(roll)
        P = [[foot + way * big * t + w * big * .5 * q + np.array([0, -.30 * big * t * t - .10 * big * abs(q), 0]) for q in (-1, 0, 1)] for t in (0, .55, 1.)]
        b.grid(P, HAZEL, [[((q + 1) / 2, 1 - t) for q in (-1, 0, 1)] for t in (0, .55, 1.)])

    b = Tris()
    for i in range(9):
        a = i * 2 * math.pi / 9 + .3 * r.random()
        out = np.array([math.cos(a), 0, math.sin(a)])
        q, high, wide = .05 + .07 * (i % 3) / 2, 2.0 + .7 * ((i * 4) % 9) / 8, .45 + .40 * ((i * 5) % 9) / 8
        at = lambda s, out=out, q=q, high=high, wide=wide: out * (q + wide * s ** 1.6) + np.array([0, -.06 + high * s - .12 * s ** 3, 0])
        b.tube([at(s) for s in (0, .33, .66, 1.)], [.018, .015, .010, .004], 5, BARK, 1.2)
        for j in range(5):
            s_ = .40 + .60 * j / 4
            c = a + (j % 2 * 2 - 1) * (.9 - .12 * j) + r.uniform(-.2, .2) if j < 4 else a
            twig(b, at(s_), (math.cos(c), .55 + .25 * j / 4, math.sin(c)), .52 - .05 * j, r.uniform(-.5, .5))
    for j in range(5):                                                                    # young shoots round its foot
        c = j * 2.5 + .7
        twig(b, np.array([math.cos(c) * .13, -.02, math.sin(c) * .13]), (math.cos(c) * .8, 1, math.sin(c) * .8), .50, r.uniform(-.4, .4))
    b.put('Hazel_Bush')
    b = Tris()
    at = lambda s: np.array([.012 * math.sin(s * 5), 2.4 * s, .010 * math.sin(s * 4 + 1)])
    b.tube([at(s) for s in (0, .25, .5, .75, 1.)], [.015, .0135, .0115, .009, .005], 6, BARK, 1.2)
    for j in range(4):
        c = j * 2.4
        twig(b, at(.66 + .11 * j), (math.cos(c), .9, math.sin(c)), .34, .2)
    b.put('Hazel_Rod')


for f in (chanterelle, penny_bun, oyster_mushroom, truffle, mint, thyme, wild_garlic, sorrel):
    if not ONLY or f.__name__ in ONLY:
        f()
things_picture()
for f in (basket, hook, mound, clods, sumac, hazel, fallen):
    f()
glb.save(os.path.join(OUT, 'gather.glb'))
with open(os.path.join(OUT, 'shapes.gd'), 'w') as f:
    f.write('extends RefCounted\n## Made by tools/art/gather.py, see assets/food/shapes.gd\n\nconst ALL := {\n%s\n}\n\n## where the red cones stand on the sumac bush\nconst CONES := [%s]\n'
            % ('\n'.join(notes), ', '.join('Vector3(%.3f, %.3f, %.3f)' % tuple(c) for c in CONES)))

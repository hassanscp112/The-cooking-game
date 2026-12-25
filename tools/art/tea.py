"""Everything for the tea: kettle, teapot, glasses on their saucers, tray, the little trough of coals, sugar, leaves and spices.
   python3 tools/art/tea.py SCANS_DIR game/tea/art
Metres, Y up. Every thing's zero point is the middle of its underside. Spouts look to -X, handles to +X.
One picture for all of it (tea.png). A shape is a net of rows and columns, and every net has its own rectangle in the picture, so the
dots stay square and follow the form. The glass itself and the tea in it have no picture: their shaders work them out (game/tea/*.gdshader).
The same numbers stand in game/tea/part.gd (cards) and game/tea/glass.gd."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans  # noqa
from sdfkit import Glb, Noise  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
V = lambda *a: np.array(a, float)
N1, N2, N3 = Noise(5), Noise(23), Noise(61)
SIZE = 512
TAU = 2 * math.pi


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    t = np.asarray(t, float)[..., None]
    return np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t


def line(x, at, half, soft=.0006):
    """1 on a painted line"""
    return 1 - smooth(half, half + soft, np.abs(x - at))


# ------------------------------------------------------------ photographs
class Photo:
    def __init__(self, folder, crop, sat, bright, tint=(1, 1, 1), size=192):
        self.c = scans.small(scans.grade(scans.read(os.path.join(SCANS, folder), crop), sat, bright, tint), size)
        self.c = np.concatenate([self.c, self.c[::-1]], 0)            # mirrored, so it repeats without a seam
        self.c = np.concatenate([self.c, self.c[:, ::-1]], 1)
        self.h, self.w = self.c.shape[:2]

    def at(self, u, v):
        """u, v in repeats"""
        return self.c[(np.floor(v * self.h).astype(int)) % self.h, (np.floor(u * self.w).astype(int)) % self.w]

    def grain(self, u, v):
        g = self.at(u, v) @ [.3, .59, .11]
        return g / self.c.mean()


BRASS = Photo('brass_dull', (.32, .60, .62, .90), 1.0, .74, (1.16, .91, .60))
COPPER = Photo('copper_pot-beaten', (.02, .60, .40, .74), .80, .92, (1.12, .88, .70))
IRON = Photo('iron_worn-dark', (0, 0, .7, .7), .30, .42, (1.06, .98, .92))
RUST = Photo('iron_rust-smooth', (.1, .1, .8, .8), .70, .62, (1.05, .92, .85))
GLAZE = Photo('glaze_worn-pot', (.05, .42, .95, .62), .35, 1.0)
WOOD = Photo('wood_oiled-dark', (0, 0, .8, .8), .8, .75, (1.08, .95, .82))
LEAVES = Photo('ground_forest-floor-needles', (0, 0, .5, .5), .35, .30, (1.12, .92, .78))
SUGAR = Photo('food_flour-close', None, .25, .98, (1.02, .99, .93))
CLOTH = Photo('leather_worn-dark', (0, 0, .6, .6), .7, .62, (1.05, .92, .8))


# ------------------------------------------------------------ the sheet
class Sheet:
    def __init__(self):
        self.rects, self.x, self.y, self.row = [], 0, 0, 0
        self.jobs = []

    def take(self, w, h):
        w, h = max(3, int(round(w))), max(3, int(round(h)))
        self.jobs.append([w, h, None])
        return len(self.jobs) - 1

    def pack(self):
        x = y = row = 0
        for i in sorted(range(len(self.jobs)), key=lambda i: (-self.jobs[i][1], -self.jobs[i][0])):
            w, h, _ = self.jobs[i]
            if x + w + 2 > SIZE:
                x, y, row = 0, y + row, 0
            self.jobs[i][2] = (x + 1, y + 1)
            x += w + 2
            row = max(row, h + 2)
        assert y + row <= SIZE, 'the sheet is full: %d' % (y + row)
        print('sheet used to line', y + row)


SHEET = Sheet()
PAINTED = []                                         # [rect, function -> h x w x 3]


class Part:
    def __init__(self, name):
        self.name, self.bits = name, []

    def net(self, P, paint, dots=420., closed=False, flip=False, soft=True, size=None):
        """P: rows x columns x 3. The picture runs with the columns to the right and the rows down.
        paint(p, n, u, v) gets the place and direction of every dot, and how far along (0..1) it is"""
        P = np.asarray(P, float)
        r, k = P.shape[:2]
        wide = np.linalg.norm(np.diff(P, axis=1), axis=2).sum(1).max()
        down = np.linalg.norm(np.diff(P, axis=0), axis=2).mean(1)
        run = np.concatenate([[0], np.cumsum(down)])
        w, h = size if size else (wide * dots, run[-1] * dots)
        rect = SHEET.take(w, h)
        w, h = SHEET.jobs[rect][:2]
        N = normals(P, closed, flip)
        U = np.linspace(0, 1, k)
        W = run / run[-1]

        def bake():
            u, v = (np.arange(w) + .5) / w, (np.arange(h) + .5) / h
            fi = np.interp(v, W, np.arange(r))
            fj = u * (k - 1)
            i, j = np.minimum(fi.astype(int), r - 2), np.minimum(fj.astype(int), k - 2)
            a, b = (fi - i)[:, None, None], (fj - j)[None, :, None]
            get = lambda G: (G[i][:, j] * (1 - a) * (1 - b) + G[i + 1][:, j] * a * (1 - b) + G[i][:, j + 1] * (1 - a) * b + G[i + 1][:, j + 1] * a * b)
            uu, vv = np.meshgrid(u, v)
            return paint(get(P), unit(get(N)), uu, vv)
        PAINTED.append((rect, bake))
        self.bits.append((P, N, U, W, rect, flip, soft))
        return self

    def mesh(self):
        vs, ns, us, ts, k0 = [], [], [], [], 0
        for P, N, U, W, rect, flip, soft in self.bits:
            r, k = P.shape[:2]
            w, h, (x, y) = SHEET.jobs[rect]
            uv = np.stack(np.broadcast_arrays((x + U * w)[None, :] / SIZE, (y + W * h)[:, None] / SIZE), -1).reshape(-1, 2)
            i, j = np.meshgrid(np.arange(r - 1), np.arange(k - 1), indexing='ij')
            a = (i * k + j).ravel()
            t = np.stack([np.stack([a, a + 1, a + k + 1], 1), np.stack([a, a + k + 1, a + k], 1)], 1).reshape(-1, 3)
            p, n = P.reshape(-1, 3), N.reshape(-1, 3)
            f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
            ok = np.linalg.norm(f, axis=1) > 1e-11
            t, f = t[ok], unit(f[ok])
            if flip:
                t, f = t[:, ::-1], -f
            if not soft:                              # cut flat
                q = t.reshape(-1)
                p, uv, n = p[q], uv[q], np.repeat(f, 3, 0)
                t = np.arange(len(q)).reshape(-1, 3)
            vs.append(p), ns.append(n), us.append(uv), ts.append(t + k0)
            k0 += len(p)
        return [np.concatenate(q) for q in (vs, ns, us, ts)]


def normals(P, closed, flip):
    r, k = P.shape[:2]
    n = np.zeros_like(P)
    a, b, c, d = P[:-1, :-1], P[:-1, 1:], P[1:, 1:], P[1:, :-1]
    f1, f2 = np.cross(b - a, c - a), np.cross(c - a, d - a)
    for s, f in (((0, 0), f1 + f2), ((0, 1), f1), ((1, 1), f1 + f2), ((1, 0), f2)):
        n[s[0]:r - 1 + s[0], s[1]:k - 1 + s[1]] += f
    if closed:
        n[:, 0] = n[:, -1] = n[:, 0] + n[:, -1]
    for i in (0, r - 1):                              # a ring drawn together to a point
        if np.ptp(P[i], axis=0).max() < 1e-6:
            n[i] = n[i].sum(0)
    return unit(n) * (-1 if flip else 1)


def ring(prof, around, squash=1., lobes=0, deep=0.):
    """turned on a wheel: [(radius, height)]. Rows run along the line, columns round"""
    prof = np.asarray(prof, float)
    an = np.arange(around + 1) * TAU / around
    w = 1 + deep * np.cos(an * lobes) if lobes else np.ones(around + 1)
    w[-1] = w[0]
    return np.stack([prof[:, :1] * np.cos(an) * w, np.repeat(prof[:, 1:], around + 1, 1), prof[:, :1] * np.sin(an) * w * squash], -1)


def curve(points, n):
    """a soft line through these points (Catmull-Rom)"""
    p = np.asarray(points, float)
    p = np.concatenate([2 * p[:1] - p[1:2], p, 2 * p[-1:] - p[-2:-1]])
    out = []
    m = len(p) - 3
    for t in np.linspace(0, m, n):
        i = min(int(t), m - 1)
        f = t - i
        a, b, c, d = p[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def tube(path, rad, around, side=V(0, 0, 1), flat=1.):
    """a bent rod: rad(share along it) or a number. `flat`: thinner across `side`"""
    path = np.asarray(path, float)
    m = len(path)
    P = np.zeros((m, around + 1, 3))
    dist = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    for i in range(m):
        d = unit(path[min(i + 1, m - 1)] - path[max(i - 1, 0)])
        a = unit(side - (side @ d) * d)
        b = np.cross(d, a)
        r = rad(dist[i] / dist[-1]) if callable(rad) else rad
        for k in range(around + 1):
            t = TAU * (k % around) / around
            P[i, k] = path[i] + (a * math.cos(t) * flat + b * math.sin(t)) * r
    return P


def capped(P, out0=True, out1=True):
    """closes a tube at both ends"""
    rows = list(P)
    if out0:
        rows = [np.repeat(P[0].mean(0)[None], P.shape[1], 0)] + rows
    if out1:
        rows = rows + [np.repeat(P[-1].mean(0)[None], P.shape[1], 0)]
    return np.array(rows)


# ------------------------------------------------------------ paint
def round_uv(p, scale):
    """picture places on something turned: round it and up it"""
    a = np.arctan2(p[..., 2], p[..., 0])
    return a / TAU * max(1, round(.5 / scale * .5)), (p[..., 1] + np.hypot(p[..., 0], p[..., 2])) / scale


def brass(p, u, v, dirt=0.):
    c = BRASS.at(u, v)
    old = N1(p, 38.) * .6 + N2(p, 90.) * .4
    c = c * (.72 + .55 * old)[..., None]
    c = mix(c, c * [.62, .58, .50], smooth(.52, .72, N3(p, 26.)))                     # darker where nobody rubs it
    return mix(c, [.045, .036, .030], dirt)


def soot_on(p, top, low):
    """1 where the fire licked it: from below, with a ragged edge"""
    return smooth(top, low, p[..., 1] + (N1(p, 45.) - .5) * .030 + (N2(p, 110.) - .5) * .012)


CREAM, INDIGO = V(.60, .52, .385), V(.060, .085, .150)


def glaze(p, u, v):
    c = CREAM * (.90 + .16 * (GLAZE.grain(u, v) - 1) * 2.0)[..., None]
    c = c * (.86 + .22 * N1(p, 24.))[..., None]
    crack = np.abs(N2(p, 70.) - .5)                                                 # fine old cracks with tea in them
    return mix(c, c * [.72, .60, .46], .75 * (1 - smooth(.004, .022, crack)))


def indigo(c, p, t):
    return mix(c, INDIGO * (.85 + .5 * N2(p, 80.))[..., None], np.clip(t, 0, 1) * (.80 + .2 * N1(p, 120.)))


def petals(a, y, at, many, long, wide):
    """a row of drops round it, painted with the tip of a brush: point up, round below"""
    k = (a / TAU * many) % 1 - .5
    x = k * wide * 2
    q = (y - at) / long
    half = np.where(q > 0, 1 - q, np.sqrt(np.clip(1 - (q / .55) ** 2, 0, 1)))
    return ((np.abs(x) < half * .62) & (q > -.55) & (q < 1)).astype(float)


# ------------------------------------------------------------ the kettle: old brass, black below
def kettle():
    p = Part('Kettle')
    A = 20
    out = [(0, .003), (.062, .003), (.071, .000), (.077, .006), (.088, .030), (.0925, .056), (.0895, .082), (.0905, .086), (.0895, .090), (.078, .110), (.062, .125),
           (.0535, .131), (.0520, .137), (.0555, .143), (.0540, .1465)]

    def coat(q, n, u, v):
        a, b = round_uv(q, .12)
        y = q[..., 1]
        c = brass(q, a, b, 0)
        ring_ = line(y, .0865, .0022) * .4
        c = c * (1 + ring_ * .5 - line(y, .0808, .0010) * .55 - line(y, .0925, .0010) * .55)[..., None]
        ang = np.arctan2(q[..., 2], q[..., 0])
        band = (y > .096) & (y < .112)
        c = c * (1 - .42 * band * petals(ang, y, .1005, 22, .009, .5))[..., None]     # a chased row of drops
        c = c * (1 - .5 * smooth(.128, .134, y) * smooth(.141, .136, y))[..., None]
        s = np.clip(.97 * soot_on(q, .072, .012) + .35 * smooth(.6, .8, N3(q, 18.)) * smooth(.11, .05, y), 0, .97)
        return mix(c, V(.040, .034, .031) * (.7 + .8 * N2(q, 60.))[..., None], s)
    p.net(ring(out[::-1], A), coat, 420, closed=True)

    def inn(q, n, u, v):
        a, b = round_uv(q, .12)
        y = q[..., 1]
        c = brass(q, a, b, 0) * .55
        c = mix(c, [.42, .40, .36], .45 * smooth(.10, .02, y) * (.5 + .5 * N1(q, 60.)))      # the chalk of a thousand boiled waters
        return c * (.22 + .78 * smooth(.02, .145, y))[..., None]
    prof = [(.0540, .1465), (.0500, .1435), (.0478, .137), (.0500, .129), (.074, .107), (.0855, .082), (.0885, .056), (.084, .032), (.073, .010), (0, .009)]
    p.net(ring(prof[::-1], A), inn, 230, closed=True)

    path = curve([(-.080, .040, 0), (-.108, .058, 0), (-.128, .098, 0), (-.150, .137, 0), (-.160, .1465, 0)], 9)
    P = tube(path, lambda t: .0200 * (1 - t) ** 1.3 + .0078 + .0010 * (t > .97), 10)

    def spout(q, n, u, v):
        c = brass(q, u * 1.0, v * 1.2, 0) * (.82 + .3 * smooth(-.6, .8, n[..., 1]))[..., None]
        c = mix(c, [.040, .034, .031], .9 * soot_on(q, .085, .045))
        return c * (1 - .8 * (v > .95))[..., None]
    p.net(P, spout, 420, closed=True)
    p.net(np.array([P[-1], P[-1].mean(0) * .5 + P[-1] * .5 + V(.0040, -.0040, 0), np.repeat((P[-1].mean(0) + V(.007, -.008, 0))[None], 11, 0)]),
          lambda q, n, u, v: np.full(q.shape, .018), 200, closed=True)

    ear = curve([(.082, .100, 0), (.108, .116, 0), (.138, .108, 0), (.147, .078, 0), (.133, .046, 0), (.106, .034, 0), (.088, .036, 0)], 13)
    P = tube(ear, lambda t: .0062 + .0036 * smooth(.20, .30, t) * smooth(.82, .72, t), 8, flat=.95)

    def grip(q, n, u, v):
        on = (v > .24) & (v < .78)
        c = brass(q, u, v * 1.5, 0) * .8
        w = CLOTH.at(u * .5, v * 2.0) * (.62 + .60 * np.abs(np.sin((v * 21 + u) * math.pi)))[..., None]      # wound round with a leather strap
        return np.where(on[..., None], w, c) * (.75 + .35 * smooth(-.7, .6, n[..., 1]))[..., None]
    p.net(P, grip, 420, closed=True)
    return p


# ------------------------------------------------------------ the teapot: glazed clay that sits on the kettle like a lid
def quri():
    p = Part('Quri')
    A = 20
    out = [(0, .0025), (.036, .0025), (.0395, .0000), (.0435, .0030), (.0435, .0115), (.0520, .0190), (.0610, .0330), (.0645, .0480), (.0625, .0630), (.0530, .0770), (.0420, .0850),
           (.0375, .0880), (.0370, .0915), (.0355, .0922)]

    def coat(q, n, u, v):
        a = np.arctan2(q[..., 2], q[..., 0])
        y = q[..., 1]
        c = glaze(q, a / TAU * 3, y / .12)
        c = indigo(c, q, line(y, .0585, .0011) + line(y, .0365, .0011) + line(y, .0835, .0016) + petals(a, y, .0435, 16, .0115, .5) + line(y, .0330, .0004))
        bare = smooth(.0140, .0100, y + (N1(q, 90.) - .5) * .003)                      # the foot was never glazed
        c = mix(c, V(.30, .165, .095) * (.8 + .4 * N2(q, 60.))[..., None], bare)
        c = mix(c, [.050, .042, .036], np.clip(.95 * soot_on(q, .036, .006), 0, .95))
        drip = smooth(.55, .8, N3(q * V(1, .15, 1), 40.)) * smooth(.02, .05, y) * smooth(.090, .070, y) * smooth(-.4, -.9, np.cos(a))
        return mix(c, c * [.55, .36, .22], .7 * drip)                                   # tea has run down under the spout
    p.net(ring(out[::-1], A), coat, 460, closed=True)
    prof = [(.0355, .0922), (.0335, .0900), (.0335, .0860), (.0400, .0810), (.0500, .0735), (.0585, .0620), (.0605, .0480), (.0570, .0340), (.0480, .0215), (.0300, .0085), (0, .0080)]
    stain = lambda q, n, u, v: mix(glaze(q, u * 3, v), [.20, .075, .025], .55 + .35 * N1(q, 30.)) * (.20 + .8 * smooth(.02, .092, q[..., 1]))[..., None]
    p.net(ring(prof[::-1], A), stain, 230, closed=True)

    path = curve([(-.0560, .0360, 0), (-.0780, .0480, 0), (-.0900, .0700, 0), (-.1040, .0900, 0), (-.1125, .0960, 0)], 9)
    P = tube(path, lambda t: .0138 * (1 - t) ** 1.25 + .0052 + .0008 * (t > .97), 9)

    def spout(q, n, u, v):
        c = glaze(q, u, v) * (.80 + .3 * smooth(-.6, .8, n[..., 1]))[..., None]
        c = indigo(c, q, (v > .93).astype(float) + line(v, .84, .012, .01) + line(v, .16, .018, .01))
        return mix(c, c * [.55, .36, .22], .6 * smooth(.2, -.6, n[..., 1]) * smooth(.4, .9, v))
    p.net(P, spout, 460, closed=True)
    p.net(np.array([P[-1], np.repeat((P[-1].mean(0) + V(.005, -.004, 0))[None], 10, 0)]), lambda q, n, u, v: np.full(q.shape, .030), 200, closed=True)

    ear = curve([(.0560, .0690, 0), (.0760, .0800, 0), (.0980, .0740, 0), (.1040, .0540, 0), (.0920, .0330, 0), (.0740, .0270, 0), (.0610, .0310, 0)], 13)
    P = tube(ear, lambda t: .0066 + .0014 * math.cos((t - .5) * math.pi), 8, flat=1.1)
    p.net(P, lambda q, n, u, v: indigo(glaze(q, u, v * 2), q, line(v, .5, .20, .02) * (np.abs(u - .25) < .11)) * (.72 + .36 * smooth(-.7, .6, n[..., 1]))[..., None], 460, closed=True)
    return p


def quri_lid():
    """its zero point is the teapot's"""
    p = Part('Quri_Lid')
    prof = [(0, .0905), (.0330, .0905), (.0385, .0925), (.0385, .0950), (.0330, .0990), (.0200, .1045), (.0085, .1070), (.0062, .1095), (.0088, .1135), (.0098, .1175), (.0080, .1215), (.0040, .1235), (0, .1238)]

    def coat(q, n, u, v):
        a, y = np.arctan2(q[..., 2], q[..., 0]), q[..., 1]
        r = np.hypot(q[..., 0], q[..., 2])
        c = glaze(q, a / TAU * 3, y / .12 + r * 5)
        c = indigo(c, q, line(r, .0345, .0013) * (y > .092) + (y > .1165) + petals(a, .0290 - r, .0000, 10, .0105, .5) * (y > .096) * (r > .012))
        return c * (.55 + .45 * smooth(.0905, .0930, y))[..., None]
    p.net(ring(prof[::-1], 16), coat, 460, closed=True)
    return p


# ------------------------------------------------------------ saucer and spoon
FOOT = .0060                                         # so high stands the glass on its saucer


def saucer():
    p = Part('Saucer')
    top = [(0, FOOT), (.0290, FOOT), (.0310, .0052), (.0400, .0078), (.0490, .0120), (.0520, .0142)]
    low = [(.0520, .0142), (.0522, .0128), (.0420, .0062), (.0300, .0012), (.0270, 0), (0, .0008)]

    def coat(q, n, u, v):
        a, r = np.arctan2(q[..., 2], q[..., 0]), np.hypot(q[..., 0], q[..., 2])
        c = glaze(q, q[..., 0] / .10, q[..., 2] / .10)
        c = indigo(c, q, (r > .0497) + line(r, .0468, .0005) + petals(a, r, .0405, 18, .0055, .5))
        wet = smooth(.5, .72, N3(q, 55.)) * smooth(.042, .030, r)
        c = mix(c, c * [.66, .46, .30], .6 * wet)                                       # rings of old tea
        return c * (1 - .45 * np.exp(-((r - .0285) / .0035) ** 2))[..., None]
    p.net(ring(top, 18), coat, 400, closed=True, size=(118, 26))
    p.net(ring(low, 18), lambda q, n, u, v: glaze(q, u * 2, v) * (.45 + .3 * smooth(0, .012, q[..., 1]))[..., None], 200, closed=True, size=(60, 12))
    return p


def spoon():
    """lies on the saucer beside the glass, along X, its bowl to -X"""
    p = Part('Spoon')
    z = .0365
    path = curve([(-.0370, .0120, z), (-.0310, .0088, z), (-.0220, .0082, z), (-.0140, .0098, z), (.0100, .0135, z), (.0400, .0170, z), (.0560, .0190, z)], 12)
    wide = np.interp(np.linspace(0, 1, 12), [0, .07, .16, .26, .33, .6, .88, 1.], [.0020, .0062, .0074, .0050, .0018, .0016, .0034, .0024])
    P = []
    for q, w in zip(path, wide):
        t = .0011
        P.append([q + V(0, 0, -w), q + V(0, t, -w * .5), q + V(0, t * .6, 0), q + V(0, t, w * .5), q + V(0, 0, w), q + V(0, -t, 0), q + V(0, 0, -w)])
    P = np.array(P)
    P[1:4, 2] -= V(0, .0014, 0)                                                        # hollow
    p.net(capped(P), lambda q, n, u, v: mix(brass(q, v * .6, u * .3, 0), [.80, .77, .68], .70) * (.80 + .55 * smooth(-.2, 1., n[..., 1]))[..., None], 420, closed=True, size=(8, 46))
    return p


# ------------------------------------------------------------ the glass: only shapes, the shaders do the rest
GLASS = [(.0245, .0000), (.0278, .0030), (.0296, .0110), (.0292, .0200), (.0262, .0330), (.0228, .0470), (.0220, .0560), (.0232, .0670), (.0262, .0810), (.0296, .0920)]
INSIDE = [(.0200, .0100), (.0252, .0130), (.0268, .0200), (.0240, .0330), (.0207, .0470), (.0199, .0560), (.0211, .0670), (.0241, .0810), (.0275, .0915)]


def plain(name, P, flip=False):
    """no picture. Vertex colour: r height 0..1, g 1 on the outside"""
    r, k = P.shape[:2]
    N = normals(P, True, flip)
    i, j = np.meshgrid(np.arange(r - 1), np.arange(k - 1), indexing='ij')
    a = (i * k + j).ravel()
    t = np.stack([np.stack([a, a + 1, a + k + 1], 1), np.stack([a, a + k + 1, a + k], 1)], 1).reshape(-1, 3)
    p = P.reshape(-1, 3)
    f = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
    t = t[np.linalg.norm(f, axis=1) > 1e-12]
    if flip:
        t = t[:, ::-1]
    u = np.stack(np.broadcast_arrays(np.linspace(0, 1, k)[None], P[..., 1] / .092), -1).reshape(-1, 2)
    return name, p, N.reshape(-1, 3), u, t


def finer(line_, n):
    return curve([(a, b, 0) for a, b in line_], n)[:, :2]


# ------------------------------------------------------------ the tray: beaten copper
TRAY = .166


def tray():
    p = Part('Tray')
    top = [(0, .0030), (.060, .0030), (.110, .0030), (.1470, .0032), (.1530, .0060), (.1590, .0150), (.1625, .0168), (.1660, .0158)]
    low = [(.1660, .0158), (.1650, .0135), (.1600, .0108), (.1530, .0010), (.1500, 0), (0, .0002)]
    A = 30

    def coat(q, n):
        x, z = q[..., 0], q[..., 2]
        r, a = np.hypot(x, z), np.arctan2(z, x)
        c = COPPER.at(x / .30, z / .30)
        c = mix(c, c.mean((0, 1)), .55)                                                  # the photograph is of an old, spotted pot
        # hammer marks: every dot belongs to the nearest blow
        g = np.random.default_rng(3)
        k = np.arange(420)
        hr, ha = .163 * np.sqrt((k + .5) / 420), k * 2.399963 + g.normal(0, .10, 420)
        H = np.stack([hr * np.cos(ha), hr * np.sin(ha)], -1)
        d = np.linalg.norm(np.stack([x, z], -1)[..., None, :] - H, axis=-1)
        near = np.argmin(d, -1)
        dd = np.take_along_axis(d, near[..., None], -1)[..., 0]
        lean = ((x - H[near, 0]) * -.6 + (z - H[near, 1]) * .8) / .0055
        c = c * (1.0 + .20 * lean - .16 * smooth(.0030, .0052, dd))[..., None]
        ring_ = line(r, .1430, .0010) + line(r, .1330, .0010) + line(r, .0480, .0010) + line(r, .0400, .0010)
        ring_ = ring_ + petals(a, r, .1375, 48, .0035, .5) * .8 + petals(a, r, .0435, 16, .0030, .5) * .8
        c = c * (1 - .50 * np.clip(ring_, 0, 1))[..., None]
        old = smooth(.48, .70, N1(q, 14.)) * .6 + .5 * np.exp(-((r - .151) / .005) ** 2)
        c = mix(c, c * [.46, .42, .40], np.clip(old, 0, 1))                             # dark in the corner and where it is never rubbed
        return mix(c, [.12, .20, .155], .55 * smooth(.62, .78, N3(q, 32.)) * smooth(.120, .150, r))       # a little green at the rim
    # the flat part is painted from above, so that the dots don't run together in the middle
    P = ring(top, A)
    rect = SHEET.take(142, 142)
    R = TRAY + .001

    def bake():
        s = (np.arange(142) + .5) / 142 * 2 * R - R
        x, z = np.meshgrid(s, s)
        r = np.hypot(x, z)
        q = np.stack([x, np.interp(r, [t[0] for t in top], [t[1] for t in top]), z], -1)
        light = 1 + .30 * smooth(.156, .1625, r) - .25 * smooth(.147, .152, r) * smooth(.158, .154, r)
        return coat(q, None) * light[..., None]
    PAINTED.append((rect, bake))
    p.flat = (P, rect, R)
    p.net(ring(low, A), lambda q, n, u, v: COPPER.at(u * 4, v) * .35, 90, closed=True, size=(120, 10))
    return p


# ------------------------------------------------------------ a small iron trough of coals, like the long one for kebab
LONG, WIDE, HIGH, FEET = .160, .096, .062, .020      # half length (X), half width (Z), top edge, underside
BARS = [-.123, -.051, .055, .113]                    # flat bars from edge to edge, all the same way


def trough():
    p = Part('Trough')
    t = .004

    def iron(q, n, hot=0.):
        a = np.abs(n).argmax(-1)
        u = np.where(a == 0, q[..., 2], q[..., 0]) / .16
        v = np.where(a == 1, q[..., 2], -q[..., 1]) / .16
        c = IRON.at(u, v) * (.75 + .5 * N1(q, 40.))[..., None]
        c = mix(c, RUST.at(u, v) * .8, smooth(.52, .66, N3(q, 22.) + .25 * hot))
        return c

    def corners(lx, lz, y):
        c = .012
        pts = [(lx - c, -lz), (lx, -lz + c), (lx, lz - c), (lx - c, lz), (-lx + c, lz), (-lx, lz - c), (-lx, -lz + c), (-lx + c, -lz), (lx - c, -lz)]
        return [(x, y, z) for x, z in pts]
    out = np.array([corners(LONG - .012, WIDE - .012, FEET), corners(LONG - .001, WIDE - .001, HIGH - .006), corners(LONG + .003, WIDE + .003, HIGH - .004), corners(LONG + .003, WIDE + .003, HIGH), corners(LONG - .003, WIDE - .003, HIGH)])

    def wall(q, n, u, v):
        c = iron(q, n) * (.55 + .5 * smooth(FEET, HIGH, q[..., 1]))[..., None]
        nail = np.zeros(q.shape[:2])
        for x in np.linspace(-.13, .13, 5):
            for z in (-1, 1):
                nail = np.maximum(nail, (np.linalg.norm(q - V(x, HIGH - .012, z * (WIDE - .002)), axis=-1) < .0036).astype(float))
        return c * (1 + .8 * nail)[..., None]
    p.net(out, wall, 330, flip=True, soft=False)
    p.net(np.array([corners(LONG - .003, WIDE - .003, HIGH), corners(LONG - .016, WIDE - .016, FEET + .004), np.repeat([(0, FEET + .004, 0)], 9, 0)]),
          lambda q, n, u, v: mix(iron(q, n) * .5, [.20, .185, .17], .8 * smooth(HIGH - .006, HIGH - .030, q[..., 1])), 160, flip=True, soft=False)
    p.net(np.array([np.repeat([(0, FEET, 0)], 9, 0), corners(LONG - .012, WIDE - .012, FEET)]), lambda q, n, u, v: iron(q, n) * .35, 60, flip=True, soft=False)
    for sx in (-1, 1):                               # four feet, bent out
        for sz in (-1, 1):
            a = V(sx * (LONG - .034), FEET + .012, sz * (WIDE - .012))
            leg = tube([a, a + V(sx * .006, -.014, sz * .004), a + V(sx * .012, -.0315, sz * .009)], .0050, 5)
            p.net(capped(leg, False), lambda q, n, u, v: iron(q, n) * .7, 260, closed=True, size=(10, 9))
    for sx in (-1, 1):                               # a ring to carry it by at each end
        w = np.linspace(-.2, math.pi + .2, 8)
        ear = [V(sx * (LONG + .002 + .020 * math.sin(k)), HIGH - .012 - .004 * math.sin(k), .024 * math.cos(k)) for k in w]
        p.net(tube(ear, .0038, 6, V(0, 1, 0)), lambda q, n, u, v: iron(q, n) * .95, 300, closed=True, size=(9, 24))
    for x in BARS:                                   # what the pots stand on
        h, y0, y1, L = .0062, HIGH - .001, HIGH + .0045, WIDE + .004
        box = [[(x - h, y0, -L), (x - h, y1, -L), (x + h, y1, -L), (x + h, y0, -L), (x - h, y0, -L)], [(x - h, y0, L), (x - h, y1, L), (x + h, y1, L), (x + h, y0, L), (x - h, y0, L)]]
        P = np.array(box, float)
        P = np.concatenate([np.repeat(P[0].mean(0)[None], 5, 0)[None], P, np.repeat(P[1].mean(0)[None], 5, 0)[None]])
        p.net(P, lambda q, n, u, v: iron(q, n, .4) * (.55 + .45 * smooth(.0, .9, n[..., 1]))[..., None], 330, flip=True, soft=False, size=(12, 58))
    return p


def coals():
    """lumps for coals.gdshader. Vertex colour: r height, g its own number"""
    g = np.random.default_rng(11)
    vs, ns, us, cs, ts, k0 = [], [], [], [], [], 0
    spots = []
    for x in np.linspace(-.128, .128, 9):
        for z in np.linspace(-.062, .062, 5):
            spots.append((x + g.uniform(-.006, .006) + (.012 if round(z * 1000) % 2 else 0), g.uniform(.030, .036), z + g.uniform(-.006, .006), g.uniform(.0165, .022)))
    for x in np.linspace(-.112, .112, 7):
        for z in np.linspace(-.040, .040, 3):
            spots.append((x + g.uniform(-.01, .01), g.uniform(.040, .045), z + g.uniform(-.008, .008), g.uniform(.013, .018)))
    for x, y, z, r in spots:
        a = np.arange(6) * TAU / 6 + g.uniform(0, 1)
        lean = g.uniform(-.35, .35, 2)
        P = np.stack([np.cos(a) * r * g.uniform(.8, 1.15, 6), g.uniform(-.1, .30, 6) * r, np.sin(a) * r * g.uniform(.65, 1., 6)], -1)
        P[:, 1] += P[:, 0] * lean[0] + P[:, 2] * lean[1]
        P += V(x, y, z)
        top = V(x + g.uniform(-.3, .3) * r, y + r * g.uniform(.5, .75), z + g.uniform(-.3, .3) * r)
        mine, off = g.random(), g.random(2) * .7
        for k in range(6):
            q, w = P[k], P[(k + 1) % 6]
            q2, w2 = V(q[0], .024, q[2]), V(w[0], .024, w[2])
            for t in ((top, w, q), (q, w2, q2), (q, w, w2)):
                t = np.array(t)
                n = unit(np.cross(t[1] - t[0], t[2] - t[0]))
                if n @ (t.mean(0) - V(x, y - r * .4, z)) < 0:
                    t, n = t[::-1], -n
                vs.append(t), ns.append(np.repeat(n[None], 3, 0)), us.append(off + np.stack([t[:, 0] - x, t[:, 2] - z + t[:, 1] - y], -1) * 5.0)
                cs.append(np.stack([np.clip((t[:, 1] - .024) / .034, 0, 1) * .80, np.full(3, mine), np.zeros(3), np.ones(3)], -1))
                ts.append(np.arange(3) + k0)
                k0 += 3
    return [np.concatenate(q) for q in (vs, ns, us, ts, cs)]


# ------------------------------------------------------------ what stands beside it
def bowl(name, r, h, coat, heap, bump=0., seed=1, steep=.42):
    """a little open pot and what is heaped in it"""
    p = Part(name)
    A = 14
    out = [(0, .0010), (r * .55, .0), (r * .72, h * .10), (r * .97, h * .55), (r, h * .94), (r * .97, h), (r * .90, h * .985)]
    p.net(ring(out[::-1], A), coat, 420, closed=True)
    y = h * .80
    rows = [(r * .94, h * .97), (r * .88, y), (r * .60, y + r * steep * .55), (r * .30, y + r * steep * .90), (0, y + r * steep)]
    P = ring(rows[::-1], A)
    g = np.random.default_rng(seed)
    P[1:3, :-1] += g.normal(0, bump, P[1:3, :-1].shape)
    P[:, -1] = P[:, 0]
    p.net(P, heap, 420, closed=True, size=(max(20, TAU * r * .5 * 420), max(10, r * 1.2 * 420)))
    return p


def clay(q, n, u, v):
    c = V(.345, .190, .110) * (.75 + .5 * N1(q, 45.))[..., None] * (.8 + .4 * N2(q, 120.))[..., None]
    return c * (.60 + .45 * smooth(0, .03, q[..., 1]))[..., None]


def tin(q, n, u, v):
    a, b = round_uv(q, .09)
    y = q[..., 1]
    c = brass(q, a, b) * .80
    c = c * (1 - .45 * line(y, .050, .0012) - .45 * line(y, .014, .0012))[..., None]
    ang = np.arctan2(q[..., 2], q[..., 0])
    return c * (1 - .40 * petals(ang, y, .026, 12, .016, .5) * (y > .016) * (y < .046))[..., None]


def heap_leaves(q, n, u, v):
    c = LEAVES.at(q[..., 0] / .05, q[..., 2] / .05)
    fleck = (N2(q, 420.) > .70)[..., None]
    c = np.where(fleck, c * [2.6, 1.9, 1.3] + [.05, .030, .012], c)
    return c * (.7 + .5 * N1(q, 160.))[..., None]


def heap_sugar(q, n, u, v):
    c = SUGAR.at(q[..., 0] / .06, q[..., 2] / .06) * [.80, .77, .70]
    return c * (.86 + .22 * (N2(q, 500.) > .62))[..., None]


def lumps(p, spots, paint, size, sides=6, rows=4, dots=(12, 7)):
    """small round things on top: [(place, half size 3, turn)]"""
    for at, half, turn in spots:
        an = np.linspace(0, math.pi, rows + 1)
        P = np.zeros((rows + 1, sides + 1, 3))
        for i, b in enumerate(an):
            for k in range(sides + 1):
                t = TAU * (k % sides) / sides
                P[i, k] = (math.sin(b) * math.cos(t) * half[0], math.cos(b) * half[1], math.sin(b) * math.sin(t) * half[2])
        c, s = math.cos(turn), math.sin(turn)
        P = P @ np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]).T + at
        p.net(P, paint, closed=True, size=dots)


def spices():
    out = []
    g = np.random.default_rng(5)
    h = .034
    dark = lambda q, n, u, v: np.full(q.shape, .05) + N1(q, 90.)[..., None] * .05
    # green cardamom
    p = bowl('Cardamom', .030, h, clay, dark, .0, steep=.10)
    pod = lambda q, n, u, v: V(.40, .43, .235) * (.55 + .55 * np.abs(np.cos(u * TAU * 1.5)))[..., None] * (.85 + .3 * N1(q, 200.))[..., None]
    spots = [(V(math.cos(k * 2.4) * .0065 * math.sqrt(k), .0335 - .0011 * k ** .8 + .004, math.sin(k * 2.4) * .0065 * math.sqrt(k)), (.0078, .0042, .0042), g.uniform(0, 3.1)) for k in range(11)]
    lumps(p, spots, pod, None, 5, 3)
    out.append(p)
    # dried limes, noomi Basra
    p = bowl('Noomi', .036, h, clay, dark, .0, steep=.10)
    lime = lambda q, n, u, v: mix(V(.215, .130, .070), V(.36, .25, .14), smooth(.4, .75, N1(q, 90.))) * (.75 + .3 * smooth(.1, .5, v))[..., None]
    spots = [(V(math.cos(a) * .0165, .0360, math.sin(a) * .0165), (.0125, .0112, .0125), a) for a in (.3, 2.4, 4.5)] + [(V(.002, .0500, .001), (.0125, .0112, .0125), 1.)]
    lumps(p, spots, lime, None, 7, 4, (16, 9))
    out.append(p)
    # cinnamon: rolled bark, standing in its pot like spills, all leaning the same way
    p = bowl('Cinnamon', .026, .046, clay, dark, .0, steep=.05)
    bark = lambda q, n, u, v: V(.37, .185, .085) * (.62 + .6 * N1(q * V(1, .25, 1), 160.))[..., None] * (1 - .6 * (np.abs(u - .5) < .08))[..., None] * (.65 + .4 * smooth(.03, .06, q[..., 1]))[..., None]
    for k in range(5):
        a = k * TAU / 5 + .4
        foot = V(math.cos(a) * .008, .030, math.sin(a) * .008)
        tip = V(math.cos(a) * .017 + .012, .088 + .007 * math.sin(k * 2.7), math.sin(a) * .017 + .004)
        P = tube([foot, (foot + tip) / 2, tip], .0046, 6)
        p.net(capped(P, False), bark, closed=True, size=(10, 24))
    out.append(p)
    return out


# ------------------------------------------------------------ all of it
if __name__ == '__main__':
    parts = [kettle(), quri(), quri_lid(), saucer(), spoon(), tray(), trough(),
             bowl('Tea_Tin', .038, .058, tin, heap_leaves, .0016, 3, .30), bowl('Sugar_Bowl', .043, .044, lambda q, n, u, v: indigo(glaze(q, u * 3, v), q, line(q[..., 1], .034, .0012) + line(q[..., 1], .012, .0012) + petals(np.arctan2(q[..., 2], q[..., 0]), q[..., 1], .0195, 14, .010, .5)), heap_sugar, .0012, 4, .50)] + spices()
    SHEET.pack()
    img = np.zeros((SIZE, SIZE, 3))
    for rect, bake in PAINTED:
        w, h, (x, y) = SHEET.jobs[rect]
        c = np.nan_to_num(bake())
        c = np.pad(c, ((1, 1), (1, 1), (0, 0)), mode='edge')                           # its edge runs on, so that no seam shows
        img[y - 1:y + h + 1, x - 1:x + w + 1] = c
    Image.fromarray((np.clip(img, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'tea.png'), optimize=True)
    if not os.path.exists(os.path.join(OUT, 'tea.png.import')):
        with open(os.path.join(OUT, 'tea.png.import'), 'w') as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
    glb = Glb()
    m = {k: glb.material(k) for k in ('paint', 'glass', 'tea', 'coals')}
    all_ = 0
    for p in parts:
        v, n, u, t = p.mesh()
        if hasattr(p, 'flat'):
            P, rect, R = p.flat
            w, h, (x, y) = SHEET.jobs[rect]
            q = P.reshape(-1, 3)
            _, pv, nv, _, tv = plain('', P)
            uv = np.stack([(x + (q[:, 0] + R) / (2 * R) * w) / SIZE, (y + (q[:, 2] + R) / (2 * R) * h) / SIZE], -1)
            v, n, u, t = np.concatenate([v, pv]), np.concatenate([n, nv]), np.concatenate([u, uv]), np.concatenate([t, tv + len(v)])
        glb.add(p.name, v, n, u, t, m['paint'])
        all_ += len(t)
        print('%-10s %5d triangles   %s .. %s' % (p.name, len(t), v.min(0).round(3), v.max(0).round(3)))
    up = lambda L: [(r, y + FOOT) for r, y in L]
    shell = ring(up([(.0200, .0560), (.0211, .0670), (.0241, .0810), (.0275, .0912), (.0286, .0925)] + [tuple(q) for q in finer(GLASS, 13)][::-1]), 20)      # first the far wall, seen from inside, then the near one
    body = ring(up([tuple(q) for q in finer(INSIDE, 12)][::-1] + [(0, .0100)]), 20)
    for q in (plain('Glass', shell), plain('Tea', body)):
        glb.add(q[0], q[1], q[2], q[3], q[4], m['glass' if q[0] == 'Glass' else 'tea'])
        all_ += len(q[4])
        print('%-10s %5d triangles   %s .. %s' % (q[0], len(q[4]), q[1].min(0).round(3), q[1].max(0).round(3)))
    v, n, u, t, c = coals()
    glb.add('Coals', v, n, u, t, m['coals'], colours=c)
    print('%-10s %5d triangles' % ('Coals', len(t)))
    glb.save(os.path.join(OUT, 'tea.glb'))
    print('together', all_ + len(t))

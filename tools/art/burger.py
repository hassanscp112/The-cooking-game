"""Smash burgers: the flat iron plate, the drum of coals it stands on, the smashing iron, two halves of a bun and a block of cheese.
    python3 tools/art/burger.py SCANS_DIR game/burger/art
Metres, Y up. The plate's zero is the middle of its underside, so is the smashing iron's; the drum's is on the table, under the plate's. Bun and cheese are foods like any other, see
foodkit.py: they can be cut anywhere."""
import math
import os

import numpy as np
from PIL import Image

import pan as P_
from foodkit import *  # noqa
from pan import bar, dents, disc, ends, lathe, length, spot, tint
from sdfkit import Glb as Glb2
from tripod import Part, V, rods, smooth, unit

SIZE = 256
R = .200
INSIDE = [(.0, .0042), (.090, .0040), (.150, .0042), (.182, .0044), (.190, .0066), (.1955, .0125)]
OUTSIDE = [(.0, .0), (.180, .0), (.194, .0040), (.2005, .0120), (.2005, .0146), (.1980, .0152), (.1955, .0125)]
R_IN, R_OUT = length(INSIDE), length(OUTSIDE)
INNER, OUTER, STRAP, WOOD, FACE, EDGE = (2, 2, 100, 100), (106, 2, 100, 100), (210, 2, 16, 80), (230, 2, 20, 60), (2, 106, 52, 52), (58, 106, 80, 12)
DRUM, LIP, LEDGE = (2, 162, 160, 26), (2, 194, 44, 24), (52, 194, 44, 48)
ALL = (INNER, OUTER, STRAP, WOOD, FACE, EDGE, DRUM, LIP, LEDGE)


# ------------------------------------------------------------ iron
def plate():
    """a wide flat plate with a finger-high rim, and an eye in front and behind to lift it by"""
    p = Part()
    disc(p, OUTSIDE, OUTER, R_OUT, lambda q: tint(np.where(q[..., 1] > .010, 1., .50 + .4 * smooth(.0, .010, q[..., 1])))(q), True, .0015)
    disc(p, INSIDE, INNER, R_IN, tint(1., 1.), False, .0015)
    for z in (-1, 1):                                     # an eye of round iron in front and behind, bent outwards
        path = [V(.052 * math.cos(a), .0105 - .0025 * math.sin(a), z * (.1965 + .030 * math.sin(a))) for a in np.linspace(.02, math.pi - .02, 9)]
        q, u = rods(path, .0045, 6, 1., start=V(0, 1, 0))
        p.grid(q, spot(STRAP, u[..., 0] % 1, .3 + .4 * np.linspace(0, 1, 9)[:, None] + 0 * u[..., 0]), tint(.95)(q))
    return p


TALL = .112                                               # so high over the table the plate stands
WALL = [(.020, .160), (.034, .177), (.060, .186), (.084, .186), (.100, .182)]      # height and how wide it is there
MOUTH = math.radians(26)                                  # half as wide as the opening is


def drum():
    """a squat drum of riveted sheet iron on three feet. In front a mouth with a lip, where one sees the coals lie; behind six slits for the air;
    at the cook's right a wooden ledge for the smashing iron, at the left a ring to carry it by"""
    p = Part()
    slits = [math.radians(90 + d) for d in (-50, -30, -10, 10, 30, 50)]
    cook = -math.pi / 2
    an = [cook + MOUTH * k for k in (-1, -.94, -.75, -.4, 0, .4, .75, .94, 1)]
    for q in slits:
        an += [q - .044, q + .044]
    for q in np.radians(np.arange(-40, 241, 20)):
        if min(abs((q - o + math.pi) % (2 * math.pi) - math.pi) for o in an) > .10:
            an.append(q)
    an = np.sort((np.array(an) - cook) % (2 * math.pi)) + cook
    an = np.append(an, an[0] + 2 * math.pi)
    off = (an - cook + math.pi) % (2 * math.pi) - math.pi
    lo, hi = np.full(len(an), .034), np.full(len(an), .084)
    m = np.abs(off) < MOUTH + 1e-6
    hi[m] = .058 + .028 * np.sqrt(np.clip(1 - (off[m] / MOUTH) ** 2, 0, 1))
    hole = np.array([abs((off[i] + off[i + 1]) / 2) < MOUTH and abs(off[i] - off[i + 1]) < 1 for i in range(len(an) - 1)])
    for q in slits:
        at = np.abs(an - q) < .05
        lo[at], hi[at] = .042, .078
        hole |= at[:-1] & at[1:]
    wide = lambda y, thin: np.interp(y, [w[0] for w in WALL], [w[1] for w in WALL]) - thin

    def sheet(thin, shade, out):
        ys = [0 * lo + .020, lo, (lo + hi) / 2, hi, 0 * lo + .091, 0 * lo + .100]
        P = np.stack([np.stack([wide(y, thin) * np.cos(an), y, wide(y, thin) * np.sin(an)], -1) for y in ys])
        U = spot(DRUM, np.abs(off)[None].repeat(6, 0) / math.pi, 1 - (P[..., 1] - .020) / .080)
        p.grid(P, U, tint(shade)(P), flip=out)
        t = p.t[-1].reshape(5, len(an) - 1, 2, 3)
        keep = np.ones((5, len(an) - 1), bool)
        keep[1:3, hole] = False
        p.t[-1] = t[keep].reshape(-1, 3)
        return P
    A, B = sheet(.0, 1., True), sheet(.0045, .42, False)
    T = []
    for j in np.nonzero(hole)[0]:                          # the edges of the openings show how thick the sheet is
        for a, b in (((1, j), (1, j + 1)), ((3, j), (3, j + 1))) + tuple(((i, k), (i + 1, k)) for i in (1, 2) for k, o in ((j, j - 1), (j + 1, (j + 1) % len(hole))) if not hole[o]):
            T += [[A[a], A[b], B[b]], [A[a], B[b], B[a]], [A[b], A[a], B[b]], [B[b], A[a], B[a]]]
    p.flat(T, np.broadcast_to(spot(STRAP, .5, .2), (len(T), 3, 2)), np.broadcast_to([.55, 0, 0, 1], (len(T), 3, 4)))
    rim = np.stack([A[-1], (A[-1] + B[-1]) / 2 + V(0, .003, 0), B[-1]])
    p.grid(rim, spot(STRAP, np.array([0, .5, 1])[:, None].repeat(len(an), 1), np.abs(off)[None].repeat(3, 0) / math.pi), tint(1.15)(rim), flip=True)
    disc(p, [(.0, .012), (.120, .012), (.160, .020)], OUTER, R_OUT, tint(.45), True)
    disc(p, [(.156, .024), (.0, .024)], OUTER, R_OUT, tint(.25), True)
    way = lambda a: V(math.cos(a), 0, math.sin(a))
    for a in np.radians((90, 207, 333)):                   # three lugs carry the plate, three feet the drum
        e = V(-math.sin(a), 0, math.cos(a)) * .013
        lug = [way(a) * r + V(0, y, 0) + e * k for r, y in ((.186, .098), (.186, TALL), (.160, TALL), (.160, .092)) for k in (-1, 1)]
        T = []
        for i, j, k, l in ((0, 1, 3, 2), (2, 3, 5, 4), (4, 5, 7, 6), (0, 2, 4, 6), (1, 7, 5, 3)):
            f = [lug[n] for n in (i, j, k, l)]
            mid = np.mean(lug, 0)
            f = f if np.cross(f[1] - f[0], f[2] - f[0]) @ (np.mean(f, 0) - mid) > 0 else f[::-1]
            T += [[f[0], f[1], f[2]], [f[0], f[2], f[3]]]
        p.flat(T, np.broadcast_to(spot(STRAP, .5, .3), (len(T), 3, 2)), np.broadcast_to([.9, 0, 0, 1], (len(T), 3, 4)))
        q, u = rods([way(a) * r + V(0, y, 0) for r, y in ((.128, .020), (.158, .016), (.172, .004), (.182, .004))], .0085, 5, 1., start=V(0, 1, 0))
        p.grid(q, spot(STRAP, u[..., 0] % 1, .4 + .3 * np.linspace(0, 1, 4)[:, None] + 0 * u[..., 0]), tint(.7)(q))
        ends(p, q[-1], way(a), (.6, 0, 0, 1))
        p.u[-1][:] = spot(STRAP, .5, .5)
    for a in np.radians((-138, -122, -58, -42, -20, 0, 20, 160, 180, 200, 80, 100, 120, 60, 40, 140)):      # rivets in the band
        c, n = way(a) * .1862 + V(0, .0925, 0), way(a)
        e, h = V(-n[2], 0, n[0]), V(0, 1, 0)
        rim = [c + (e * math.cos(t) + h * math.sin(t)) * .0050 for t in np.arange(5) * 2 * math.pi / 5]
        T = [[c + n * .0036, rim[(i + 1) % 5], rim[i]] for i in range(5)]
        if np.cross(T[0][1] - T[0][0], T[0][2] - T[0][0]) @ n < 0:
            T = [[t[0], t[2], t[1]] for t in T]
        p.flat(T, np.broadcast_to(spot(STRAP, .5, .1), (5, 3, 2)), np.broadcast_to([1.1, 0, 0, 1], (5, 3, 4)))
    # the lip under the mouth
    zs = [(-.160, .078, 0.), (-.195, .078, 0.), (-.222, .072, .0), (-.234, .058, .004), (-.240, .046, .0125)]
    xs = [(-1, .015), (-.93, .003), (-.5, .0), (.0, .0), (.5, .0), (.93, .003), (1, .015)]
    for down, shade, flip in ((0, .85, True), (-.004, .6, False)):
        q = np.array([[V(x * w, .031 + max(y, up) + down, z) for x, y in xs] for z, w, up in zs])
        n = np.array([[(1, x * .5 + .5) for x, _ in xs]] * 5)[..., 1]
        p.grid(q, spot(LIP, n, np.linspace(0, 1, 5)[:, None].repeat(7, 1)), tint(shade)(q), closed=False, flip=flip)
    # the wooden ledge, cut round so that it lies against the drum
    zs = np.array([-.100, -.094, -.080, -.045, 0, .045, .080, .094, .100])
    outer = np.array([-.330, -.345, -.352, -.354, -.355, -.354, -.352, -.345, -.330])
    inner = -np.sqrt(.190 ** 2 - zs ** 2)
    x = np.stack([inner + (outer - inner) * t for t in (0, .5, 1)], 1)
    Q = {}
    for y, shade in ((.096, 1.), (.080, .5)):
        q = np.stack([x, 0 * x + y, zs[:, None].repeat(3, 1)], -1)
        Q[y] = q
        p.grid(q, spot(LEDGE, (x + .355) / .20, (zs[:, None].repeat(3, 1) + .1) / .2), tint(shade, 0, 1.)(q), closed=False, flip=y < .09)
    ring = lambda q: np.concatenate([q[:, 2], q[::-1, 0], q[:1, 2]])
    q = np.stack([ring(Q[.096]), ring(Q[.080])])
    n = q.shape[1]
    p.grid(q, spot(LEDGE, np.array([.02, .10])[:, None].repeat(n, 1), np.linspace(0, 3, n)[None].repeat(2, 0) % 1), tint(.72, 0, 1.)(q), soft=False, flip=False)
    for z in (-.060, .060):
        bar(p, [V(-.176, .036, z), V(-.20, .044, z), V(-.335, .077, z)], [.008] * 3, [.0032] * 3, STRAP, sides=4, shade=.8)
    # and the ring
    c = V(.1895, .066, 0)
    bar(p, [c + V(0, .010, -.012), c + V(.004, .010, 0), c + V(0, .010, .012)], [.003] * 3, [.009] * 3, STRAP, sides=4, shade=.9)
    path = [c + V(.004 + .010 * (1 - math.cos(t)) * .5, -.012 + .022 * math.cos(t), .024 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 12)[:-1]]
    q, u = rods(path + [path[0]], .0040, 5, 1., closed=True, start=V(1, 0, 0))
    p.grid(q, spot(STRAP, u[..., 0] % 1, .5 + 0 * u[..., 0]), tint(1.)(q))
    return p


def press():
    """the smashing iron: a thick round disc, two posts, and a round wooden bar across for the fist"""
    p = Part()
    face = [(.0, .0), (.0500, .0), (.0545, .0018), (.0560, .0050), (.0560, .0125), (.0535, .0155), (.0490, .0162), (.0, .0168)]
    disc(p, face[:4], FACE, length(face[:4]), tint(.62), True)
    lathe(p, face[3:6], EDGE, (1, 0, 0, 1), 24, True)
    disc(p, face[5:], FACE, length(face[5:]), tint(1.), True)
    for x in (-1, 1):
        path = [V(x * .034, .012, 0), V(x * .037, .026, 0), V(x * .0415, .045, 0), V(x * .0430, .0585, 0), V(x * .0420, .0660, 0)]
        q, u = rods(path, 1., 6, 1., start=V(0, 0, 1))
        mid = np.asarray(path)[:, None]
        d = q - mid
        q = mid + d * np.array([.0032, .0032, .0078]) * np.array([1.15, 1., .95, 1.1, .8])[:, None, None]
        p.grid(q, spot(STRAP, u[..., 0] % 1, .1 + .6 * np.linspace(0, 1, 5)[:, None] + 0 * u[..., 0]), tint(.95)(q))
        ends(p, q[-1], V(0, 1, 0), (1., 0, 0, 1))
        p.u[-1][:] = spot(STRAP, .5, .5)
    ts = [0, .03, .12, .35, .5, .65, .88, .97, 1.]
    rs = [.0092, .0116, .0126, .0136, .0139, .0136, .0126, .0116, .0092]
    g = [V(-.0535 + .107 * t, .0565, 0) for t in ts]
    q, u = rods(g, 1., 10, 1., start=V(0, 1, 0))
    q = np.asarray(g)[:, None] + (q - np.asarray(g)[:, None]) * np.array(rs)[:, None, None]
    p.grid(q, spot(WOOD, np.abs(np.arange(11) / 10 * 2 - 1)[None].repeat(9, 0), np.array(ts)[:, None].repeat(11, 1)), tint(1., 0., 1.)(q))
    for k, o in ((0, V(-1, 0, 0)), (-1, V(1, 0, 0))):
        ends(p, q[k], o, (.75, 0, 1, 1))
        p.u[-1][:] = spot(WOOD, .5, .03)
    return p


def iron_sheet():
    """the same irons as the pan's, but this one is used every day: black in the middle, brown where fat has baked on, a rubbed rim"""
    from scans import Scan
    img = np.zeros((SIZE, SIZE, 3)) + [.13, .12, .115]
    iron = Scan(os.path.join(SCANS, 'iron_worn-dark'), .55, 1.0, (1.04, .98, .92))
    oak = Scan(os.path.join(SCANS, 'wood_beam-rough'), .85, .80, (1.08, .90, .70))

    def metal(box, bright, contrast, hit, deep, seed):
        u, v = P_.grid(box)
        x, y = u * box[2] / 250., v * box[3] / 250.
        c = iron.at(x / .42 + seed * .13, y / .42 + seed * .37)
        g = (c @ [.3, .59, .11])[..., None]
        c = c * (1 + contrast * ((g - g.mean()) / (g.std() + 1e-6)) * .18)
        return c / (g.mean() + 1e-6) * bright * (1 + dents(box[2], box[3], hit, deep, seed)[..., None]), np.hypot(u - .5, v - .5) * 2, x, y
    c, r, x, y = metal(INNER, .165, .55, 11., .20, 3)
    L = r * R_IN
    c = c * (1 - .16 * smooth(.14, .02, L) + .55 * smooth(.186, .196, L))[..., None]
    n = P_.N1(np.stack([x, 0 * x, y], -1), 30.)
    k = (smooth(.40, .75, n) * smooth(.105, .165, L) * smooth(.200, .185, L))[..., None]
    c = c * (1 - .6 * k) + np.array([.070, .040, .021]) * .6 * k
    P_.region(img, INNER, c)
    c, r, x, y = metal(OUTER, .150, .5, 9., .5, 7)
    P_.region(img, OUTER, c * (1 - .45 * smooth(.17, .12, r * R_OUT) + .6 * smooth(R_OUT - .012, R_OUT - .003, r * R_OUT))[..., None])
    c, _, _, _ = metal(STRAP, .21, .5, 5., .6, 5)
    P_.region(img, STRAP, c)
    c, r, x, y = metal(FACE, .185, .5, 8., .35, 13)
    P_.region(img, FACE, c * (1 - .30 * smooth(.45, .0, r) + .35 * smooth(.88, .98, r))[..., None])
    c, _, _, _ = metal(EDGE, .20, .5, 6., .45, 17)
    P_.region(img, EDGE, c)
    u, v = P_.grid(WOOD)
    c = oak.at(u * .10 + .3, v * .42)
    g = (c @ [.3, .59, .11])[..., None]
    c = c * (1 + .7 * (g / g.mean() - 1)) * (.98 - .34 * smooth(.14, .0, v) - .34 * smooth(.86, 1., v) - .22 * np.exp(-((v - .5) / .22) ** 2))[..., None] * .95
    P_.region(img, WOOD, c)
    c, _, x, y = metal(DRUM, .255, .75, 13., .40, 23)      # u: from the mouth round to the back, v: from the rim down
    u, v = P_.grid(DRUM)
    rust = Scan(os.path.join(SCANS, 'iron_rust-smooth'), .55, .9, (1.0, .86, .74)).at(u * 1.4 + .2, v * .25 + .6)
    n = P_.N1(np.stack([u * 8., v * 1.4, 0 * u], -1), 3.)
    k = (np.clip(.30 + .75 * smooth(.35, .75, n) * smooth(.30, .9, v), 0, .8) * smooth(.04, .20, u))[..., None]
    c = c * (1 - k) + rust / (rust.mean() + 1e-6) * .185 * k
    c = c * (1 - .80 * smooth(.30, .12, u + .10 * n) * smooth(1.0, .15, v))[..., None]                       # soot over the mouth
    c = c * np.where((v > .165) & (v < .215), .55, np.where(v <= .165, 1.25, 1.))[..., None]      # the band that holds the rim
    P_.region(img, DRUM, c)
    c, _, _, _ = metal(LIP, .200, .5, 7., .45, 29)
    u, v = P_.grid(LIP)
    P_.region(img, LIP, c * (1 - .55 * smooth(.6, .0, v))[..., None])
    old = Scan(os.path.join(SCANS, 'wood_oiled-worn-table'), .85, .75, (1.02, .94, .84))
    u, v = P_.grid(LEDGE)
    c = old.at(u * .20 + .1, v * .20 + .35)
    g = (c @ [.3, .59, .11])[..., None]
    c = c * (1 + .8 * (g / g.mean() - 1)) / g.mean() * .20
    c = c * (1 - .40 * smooth(.40, .20, np.abs(np.hypot((u - .36) * 1.0, v - .52) - .0) + .02 * P_.N2(np.stack([u * 9, 0 * u, v * 9], -1), 2.)))[..., None]      # where the hot iron has stood for years
    c = c * (1 - .5 * (smooth(.06, .0, v) + smooth(.94, 1., v) + smooth(.05, .0, u)))[..., None]
    P_.region(img, LEDGE, c)
    near = np.zeros((SIZE, SIZE), bool)
    for x, y, w, h in ALL:
        near[y:y + h, x:x + w] = True
    i = ndimage.distance_transform_edt(~near, return_distances=False, return_indices=True)
    return img[i[0], i[1]]


# ------------------------------------------------------------ the bun
def open_end(b, first):
    """this end is a cut face: uv.x -1 shows what is inside"""
    k = round(1 / b.u[1])
    last = len(b.v) - (k + 1)
    mid, way_ = (0, -1) if first else (last, 1)
    mine = ((b.t >= mid) & (b.t < mid + k + 1)).any(1)
    fan = b.t[mine]
    at, new = np.unique(fan, return_inverse=True)
    b.t = np.concatenate([b.t[~mine], new.reshape(-1, 3) + len(b.v)])
    b.v = np.concatenate([b.v, b.v[at]])
    b.n = np.concatenate([b.n, np.tile([0, way_, 0], (len(at), 1))])
    b.extra = np.concatenate([getattr(b, 'extra', np.zeros((0, 2))), np.tile([-1.0, 0.0], (len(at), 1))])


def crumb(seed):
    """what a bun looks like inside: the crumb of real cut bread, laid out as one round slice"""
    c = raw('food_bread-slices')
    on = np.asarray(Image.open(os.path.join(folder('food_bread-slices'), 'opacity.jpg')).convert('L'), float) > 128
    lab, n = ndimage.label(ndimage.binary_opening(on, iterations=4))
    big = max(range(1, n + 1), key=lambda i: (lab == i).sum())
    m = ndimage.binary_erosion(lab == big, iterations=70)
    ys, xs = np.nonzero(m)
    s = c.shape[0]
    box = (xs.min() / s, ys.min() / s, (xs.max() + 1) / s, (ys.max() + 1) / s)
    q = quilt(c, box, 256, 256, patch=90, seed=seed, on=m.astype(float), scale=.8)
    g = lum(q)
    g = g / ndimage.gaussian_filter(g, 26, mode='wrap')
    X, Y, r, a = raster(1.06, 256)
    q = mix(hexc('#8f7448'), hexc('#ecd8a8'), L3(np.clip((g - .72) / .42, 0, 1)))
    q = mix(q, hexc('#c99a55'), L3(step(.90, .965, r + .02 * np.sin(5 * a)) * .8))
    return mix(q, hexc('#6d3a14'), L3(step(.965, .985, r + .02 * np.sin(5 * a))))


L3 = lambda q: q[..., None]


def crust(seed, light, dark, line, along):
    """the baked skin, from the cut (0) to its middle (1): pale at the seam, brown where the oven's heat fell on it"""
    q = quilt(raw('leather_fine-brown'), (0, 0, 1, 1), 512, 256, patch=110, seed=seed, scale=1.6)
    g = lum(q)
    g = g / ndimage.gaussian_filter(g, 20, mode='wrap')
    g = (g - 1) / (g.std() + 1e-6)
    t, a = around(256, 512)
    n1 = P_.N1(np.stack([np.cos(a) * 1.3, t * 2.2, np.sin(a) * 1.3], -1), 2.2)
    b = np.interp(t, along, line) + .26 * (n1 - .5) + .05 * np.clip(g, -2.5, 2.5)
    r = np.random.default_rng(seed)
    for _ in range(46):                                            # little blisters that got darker than the rest
        x, y, w = r.uniform(0, 1), r.uniform(.40, .97), r.uniform(.006, .016)
        d = np.hypot(((a / 2 / np.pi - x + .5) % 1 - .5) * (1.02 - t) * 2, (t - y) * .7) / w
        b = b + .20 * step(1.2, .5, d) * step(.30, .55, b)
    col = np.stack([np.interp(b, [0, .25, .55, .85, 1.1], [hexc(h)[i] for h in light + dark]) for i in range(3)], -1)
    return size(col, S, S // 2)


def bun_top():
    K, W, H = 28, .0470, .0300
    r = np.random.default_rng(5)
    prof = [(0, 0), (.0, .94), (.02, .972), (.10, 1.0), (.24, .995), (.42, .945), (.60, .835), (.76, .675), (.89, .46), (.965, .25), (.995, .10), (1., 0)]
    a = turn(K)
    dome = lambda t: 1 + wob(a, (2, .012, .4), (3, .010, 2.), (5, .005, 1.)) * (1 - t * .5)
    b = Body([([0, H * h, 0], [1, 0, 0], [0, 0, 1], W * w * dome(h) if w else np.zeros(K)) for h, w in prof], K)
    hs, ws = np.array([p[0] for p in prof[2:]]), np.array([p[1] for p in prof[2:]])
    n = 0
    for i in range(400):                                          # sesame, thicker towards the middle, never two on one place
        if n >= 58:
            break
        s, an = np.sqrt(r.uniform(.0, 1)) * .93, r.uniform(0, 2 * np.pi)
        h = np.interp(s, ws[::-1][:], hs[::-1][:])
        p = np.array([W * s * np.cos(an), H * h, W * s * np.sin(an)])
        if n and np.linalg.norm(np.array(put) - p, axis=1).min() < .0052:
            continue
        put = [p] if n == 0 else put + [p]
        dh = (np.interp(s + .02, ws[::-1], hs[::-1]) - np.interp(s - .02, ws[::-1], hs[::-1])) / .04 * H / W
        nn = np.array([-dh * np.cos(an), 1, -dh * np.sin(an)])
        nn /= np.linalg.norm(nn)
        d = np.cross(nn, [np.cos(q := r.uniform(0, 2 * np.pi)), 0, np.sin(q)])
        d /= np.linalg.norm(d)
        x = np.cross(d, nn)
        lay = p + nn * .0003
        seed = Body([(lay + d * k, x, nn * .62, np.full(4, w)) for k, w in ((-.0017, 0), (-.0008, .00105), (.0006, .00090), (.0017, 0))], 4)
        b.add(seed, SEED_AT if n % 3 else SEED_DARK)
        n += 1
    open_end(b, True)
    c = crust(3, ('#e2b878', '#c98a42'), ('#a55a20', '#7c3a12', '#54250c'), [.02, .02, .10, .38, .70, .86, .92], [0, .34, .40, .52, .66, .84, 1])
    b.touch = lambda sheet: _patch2(sheet)
    write('BunTop', b, c, size(crumb(1), 128, 128), (0, H, spine(W, 1.0)), '')
    return b


SEED_AT = (.60, .60, .68, .68)
SEED_DARK = (.76, .60, .84, .68)


def _patch2(sheet):
    sheet[140:190, 140:186] = hexc('#e8d19a')
    sheet[140:190, 186:230] = hexc('#cfa862')
    return sheet


def spine(w, k):
    return [np.array([0, 0, w * k])] * 16


def bun_bottom():
    K, W, H = 28, .0465, .0165
    a = turn(K)
    prof = [(0, 0), (.0, .80), (.05, .885), (.18, .965), (.42, 1.0), (.75, .99), (.97, .965), (1., .94), (1., 0)]
    b = Body([([0, H * h, 0], [1, 0, 0], [0, 0, 1], W * w * (1 + wob(a, (2, .010, 1.4), (3, .010, .3))) if w else np.zeros(K)) for h, w in prof], K)
    open_end(b, False)
    c = crust(8, ('#e2b878', '#c98a42'), ('#a55a20', '#7c3a12', '#54250c'), [.60, .66, .50, .30, .12, .02, .02], [0, .30, .40, .48, .56, .64, 1])
    write('BunBottom', b, c, size(crumb(2), 128, 128), (0, H, spine(W, 1.0)), '')


# ------------------------------------------------------------ cheese: a yellow block, square at the end, so that the knife makes square slices
def cheese():
    K, W, L = 24, .0350, .1040
    a = turn(K) + np.pi / K * 0
    sq = 1 / (np.abs(np.cos(a)) ** 9 + np.abs(np.sin(a)) ** 9) ** (1 / 9)
    zs = [(-L / 2, 0), (-L / 2, .955), (-L / 2 + .0016, .99), (-L / 2 + .004, 1.), (-.018, 1.004), (.018, 1.004), (L / 2 - .004, 1.), (L / 2 - .0016, .99), (L / 2, .955), (L / 2, 0)]
    b = Body([([0, W, z], [1, 0, 0], [0, 1, 0], W * w * sq if w else np.zeros(K)) for z, w in zs], K)
    b.cut_ends()
    r = np.random.default_rng(2)
    X, Y, _, _ = raster(1.06, 256)
    n = P_.N1(np.stack([X * .8 + 3, 0 * X, Y * .8], -1), 2.)
    k = mix(hexc('#d98d1e'), hexc('#eeac35'), L3(np.clip(n, 0, 1)))
    for _ in range(17):                                            # small eyes, scattered, no two alike
        x, y, w = r.uniform(-.88, .88), r.uniform(-.88, .88), r.uniform(.018, .055)
        d = np.hypot(X - x, (Y - y) * r.uniform(.8, 1.25)) / w
        k = mix(k, hexc('#a86412'), L3(step(1.15, .8, d)))
        k = mix(k, hexc('#f4c25a'), L3(step(.35, .0, np.hypot(X - x, Y - y - w * 1.05) / w) * .7))
    t, an = around(256, 512)
    m = P_.N2(np.stack([np.cos(an) * 1.4, t * 3., np.sin(an) * 1.4], -1), 2.4)
    c = mix(hexc('#bf7417'), hexc('#e09a2a'), L3(np.clip(.15 + .9 * m, 0, 1)))
    write('Cheese', b, size(c, S, S // 2), size(k, 128, 128), (-L / 2, L / 2, [np.array([0, W, W])] * 16), '')


bun_top()
bun_bottom()
cheese()
glb.save(os.path.join(OUT, 'foods.glb'))
print('\n'.join(notes))
Image.fromarray((iron_sheet() * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, 'iron.png'), optimize=True)
g2 = Glb2()
m2 = g2.material('iron')
print('irons', plate().put(g2, 'Plate', m2) + press().put(g2, 'Press', m2) + drum().put(g2, 'Drum', m2))
g2.save(os.path.join(OUT, 'iron.glb'))

"""The frying pan and the little bowl of coals it stands on.
   python3 tools/art/pan.py SCANS_DIR game/pan          python3 tools/art/pan.py - game/pan shapes   without the picture
Metres, Y up. The pan's zero is the middle of its underside, its handle runs along +Z. The fire bowl's zero is on the table.
One picture for all of it (pan.png), about 225 dots a metre like the rest of the gear on the cart.
Vertex colours: r shade, g 1 = the inside of the pan (fat lies there), b 1 = wood."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans
from sdfkit import Glb, Noise
from tripod import Part, V, ends, rods, smooth, unit      # the same two arguments: SCANS OUT

SCANS, OUT = sys.argv[1:3]
SIZE = 256
DOTS = 225.
N1, N2 = Noise(8), Noise(31)
AROUND = 30

# the inside line: a flat bottom, a wall that bends up like the end of a slide. That bend is what throws the food back when you flick
INSIDE = [(.0, .0055), (.060, .0052), (.098, .0058), (.114, .0085), (.127, .0150), (.138, .0250), (.146, .0360), (.151, .0480)]
OUTSIDE = [(.0, .0), (.098, .0), (.118, .0040), (.132, .0120), (.144, .0240), (.152, .0370), (.157, .0480), (.1565, .0510), (.153, .0515), (.151, .0480)]
BOWL_OUT = [(.0, .012), (.100, .010), (.150, .016), (.184, .036), (.196, .054), (.200, .0565), (.198, .0600), (.191, .0585)]
BOWL_IN = [(.191, .0585), (.176, .036), (.140, .022), (.0, .020)]
TALL = .062                                               # the pan stands this high, on three lugs

# where each piece has its place in the picture: x, y, width, height in dots
INNER, OUTER, BOWL, STRAP, WOOD, LUG = (2, 2, 72, 72), (78, 2, 84, 84), (2, 90, 112, 112), (168, 2, 16, 76), (190, 2, 20, 44), (216, 2, 32, 32)
BLADE, BRASS, SHELL, STRAW, CLAY, INSIDE_SHELL = (118, 92, 30, 48), (152, 92, 40, 40), (196, 92, 56, 40), (118, 144, 64, 40), (188, 144, 64, 40), (216, 38, 32, 32)
CRUMB, CRUST = (2, 206, 48, 48), (54, 206, 48, 48)                                         # these two repeat, see pan/falafel.gdshader
DIHN, GLAZE = (106, 206, 48, 48), (158, 206, 64, 48)
ALL = (INNER, OUTER, BOWL, STRAP, WOOD, LUG, BLADE, BRASS, SHELL, STRAW, CLAY, INSIDE_SHELL, CRUMB, CRUST, DIHN, GLAZE)


def spot(box, u, v):
    """0..1 inside a box of the picture"""
    x, y, w, h = box
    return np.stack([(x + .5 + np.clip(u, 0, 1) * (w - 1)) / SIZE, (y + .5 + np.clip(v, 0, 1) * (h - 1)) / SIZE], -1)


def disc(part, line, box, reach, col, flip, wob=.0):
    """a round thing, its picture is spread out flat: as far from the middle as it is along its line"""
    line = np.asarray(line, float)
    an = np.arange(AROUND + 1) * 2 * math.pi / AROUND
    w = 1 + wob * (np.sin(2 * an + .7) + .6 * np.sin(3 * an + 2.))
    w[-1] = w[0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    if line[0, 0] > line[-1, 0]:
        L = L[-1] - L
    P = np.stack([line[:, :1] * np.cos(an) * w, np.repeat(line[:, 1:], AROUND + 1, 1), line[:, :1] * np.sin(an) * w], -1)
    U = spot(box, .5 + L[:, None] / reach * .5 * np.cos(an), .5 + L[:, None] / reach * .5 * np.sin(an))
    part.grid(P, U, col(P), flip=flip)
    return L.max()


def tint(shade, inside=0., wood=0.):
    return lambda P: np.stack([np.broadcast_to(shade, P.shape[:-1]), np.broadcast_to(inside, P.shape[:-1]), np.broadcast_to(wood, P.shape[:-1]), np.ones(P.shape[:-1])], -1)


def bar(part, path, wide, tall, box, sides=8, shade=1., wood=0.):
    """a flat or round rod along +Z: wide and tall are half sizes at each point of the path"""
    path = np.asarray(path, float)
    P, U = rods(path, 1., sides, 1., start=V(1, 0, 0))
    mid = path[:, None]
    d = P - mid
    x = d[..., 0:1]
    rest = d * V(0, 1, 1)
    P = mid + np.concatenate([x * np.asarray(wide)[:, None, None], 0 * x, 0 * x], -1) + rest * np.asarray(tall)[:, None, None]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    U = spot(box, np.broadcast_to(np.abs(np.arange(sides + 1) / sides * 2 - 1), P.shape[:2]), np.broadcast_to((L / L[-1])[:, None], P.shape[:2]))
    n = d / np.maximum(np.linalg.norm(d, axis=-1, keepdims=True), 1e-9)
    c = tint(shade, 0, wood)(P)
    c[..., 0] = shade * (.70 + .30 * smooth(-.9, .4, n[..., 1]))
    part.grid(P, U, c)
    return P


def pan():
    p = Part()
    disc(p, OUTSIDE, OUTER, R_OUT, lambda P: tint(np.where(P[..., 1] > .046, 1.0, .55 + .45 * smooth(.0, .040, P[..., 1])))(P), True, .002)
    disc(p, INSIDE, INNER, R_IN, tint(1.0, 1.0), False, .002)
    # the handle: a flat iron strap riveted to the wall, that turns up and ends in a wooden grip, with an eye to hang it on
    path = [V(0, .016, .132), V(0, .026, .150), V(0, .040, .172), V(0, .052, .205), V(0, .0585, .238)]
    P = bar(p, path, [.020, .019, .0135, .0105, .0100], [.0040, .0045, .0050, .0052, .0055], STRAP, shade=.95)
    g0, g1 = V(0, .0580, .234), V(0, .0815, .388)
    d = unit(g1 - g0)
    ts = [0, .03, .20, .55, .85, .97, 1.]
    rs = [.0110, .0133, .0136, .0128, .0140, .0136, .0110]
    P = bar(p, [g0 + (g1 - g0) * t for t in ts], rs, rs, WOOD, wood=1.)
    for k, o in ((0, -d), (-1, d)):
        ends(p, P[k], o, (.7, 0, 1, 1))
    p.u[-1][:] = p.u[-2][:] = spot(WOOD, .5, .03)
    ring = [g1 + d * (.013 - .017 * math.cos(t)) + V(.0115 * math.sin(t), 0, 0) for t in np.linspace(0, 2 * math.pi, 10)[:-1]]
    ring.append(ring[0])
    P, U = rods(ring, .0036, 5, 1., closed=True, start=V(0, 1, 0))
    p.grid(P, spot(STRAP, U[..., 0] % 1, .5 + 0 * U[..., 0]), tint(.9)(P))
    # two rivets in the wall
    for x in (-.0105, .0105):
        c, n = V(x, .0265, .1385), unit(V(0, .55, -1))
        a, b = unit(np.cross(n, V(0, 1, 0))), None
        b = np.cross(n, a)
        rim = [c + (a * math.cos(t) + b * math.sin(t)) * .0062 for t in np.arange(7) * math.pi / 3]
        T = [[c + n * .0036, rim[i + 1], rim[i]] for i in range(6)]
        if np.cross(T[0][1] - T[0][0], T[0][2] - T[0][0]) @ n < 0:
            T = [[t[0], t[2], t[1]] for t in T]
        p.flat(T, np.broadcast_to(spot(STRAP, .5, .1), (6, 3, 2)), np.broadcast_to([1., 0, 0, 1], (6, 3, 4)))
    return p


def bowl():
    p = Part()
    disc(p, BOWL_OUT, BOWL, R_BOWL, lambda P: tint(.45 + .55 * smooth(.005, .055, P[..., 1]))(P), True, .003)
    disc(p, BOWL_IN, BOWL, R_BOWL, tint(.35), True, .003)
    g = np.random.default_rng(4)
    for i in range(3):                                    # three lugs carry the pan, three feet the bowl
        a = 2 * math.pi * i / 3 + math.pi / 2 + .55
        out, side = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a))
        lug = [out * .186 + V(0, .040, 0), out * .172 + V(0, .055, 0), out * .140 + V(0, .0585, 0), out * .112 + V(0, .0575, 0), out * .104 + V(0, .050, 0)]
        foot = [out * .128 + V(0, .018, 0), out * .150 + V(0, .012, 0), out * .168 + V(0, .004, 0), out * .182 + V(0, .0035, 0)]
        for line, w, h in ((lug, [.011, .010, .009, .0095, .007], [.0032] * 5), (foot, [.013, .012, .012, .014], [.0045, .0045, .0040, .0035])):
            P, U = rods(line, 1., 6, 1., start=side)
            mid = np.asarray(line)[:, None]
            q = P - mid
            s = (q @ side)[..., None] * side
            P = mid + s * np.asarray(w)[:, None, None] + (q - s) * np.asarray(h)[:, None, None]
            p.grid(P, spot(LUG, U[..., 0] % 1, U[..., 1] % 1), tint(.85)(P))
            for k, j in ((0, 1), (-1, -2)):
                ends(p, P[k], unit(line[k] - line[j]), (.7, 0, 0, 1))
                p.u[-1][:] = spot(LUG, .5, .5)
    return p


# ------------------------------------------------------------ what one fries with
def turner():
    """a flat iron blade with seven round holes in it, never in rows: the fat drips through. Its zero is under the middle of the blade, the handle along +Z"""
    from scipy.spatial import Delaunay
    p = Part()
    half = lambda z: .0405 - .0100 * smooth(-.030, .036, z)          # wider in front
    edge = []
    for x in np.linspace(-1, 1, 11):                                  # the front is a little round
        edge.append((x * half(-.045), -.0470 + .0060 * x * x + .004 * max(0, abs(x) - .8) / .2))
    for z in np.linspace(-.034, .028, 7):
        edge.append((half(z), z))
    for t in np.linspace(.15, 1, 5):
        edge.append((.0305 * math.cos(t * math.pi / 2) + .0095 * math.sin(t * math.pi / 2), .030 + .014 * math.sin(t * math.pi / 2)))
    edge += [(-x, z) for x, z in edge[:10:-1]]
    edge = np.array(edge)
    rounds = [(0., -.010)] + [(.0195 * math.cos(a), -.010 + .0195 * math.sin(a)) for a in np.arange(6) * math.pi / 3 + .26]
    R = .0058
    rims = [np.array([(x + R * math.cos(a), z + R * math.sin(a)) for a in np.arange(8) * math.pi / 4 + .3]) for x, z in rounds]
    q = np.concatenate([edge] + rims)
    tri = Delaunay(q).simplices
    m = q[tri].mean(1)
    a, b = edge, np.roll(edge, -1, 0)                                 # inside the outline?
    ok = np.zeros(len(m), bool)
    for (x0, z0), (x1, z1) in zip(a, b):
        if z0 != z1:
            ok ^= ((z0 > m[:, 1]) != (z1 > m[:, 1])) & (m[:, 0] < (x1 - x0) * (m[:, 1] - z0) / (z1 - z0) + x0)
    for x, z in rounds:
        ok &= np.hypot(m[:, 0] - x, m[:, 1] - z) > R * .93
    tri = tri[ok]
    lift = lambda z, y: y + .0022 * smooth(.020, .046, z)             # behind it bends up into the handle
    for y, way in ((.0026, 1), (.0004, -1)):
        P = np.stack([q[:, 0], [lift(z, y) - (.0016 * smooth(-.034, -.047, z) if way > 0 else 0) for z in q[:, 1]], q[:, 1]], -1)
        T = P[tri]
        n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])[:, 1]
        T = np.where((n * way < 0)[:, None, None], T[:, ::-1], T)
        U = spot(BLADE, T[..., 0] / .084 + .5, (T[..., 2] + .047) / .094)
        p.flat(T, U, np.broadcast_to([1. if way > 0 else .55, 0, 0, 1], T.shape[:2] + (4,)))
    for ring, out in [(edge, 1)] + [(r, -1) for r in rims]:
        T = []
        for i in range(len(ring)):
            a, b = ring[i], ring[(i + 1) % len(ring)]
            P = [V(a[0], lift(a[1], .0004), a[1]), V(b[0], lift(b[1], .0004), b[1]), V(b[0], lift(b[1], .0026), b[1]), V(a[0], lift(a[1], .0026), a[1])]
            mid = ring.mean(0)
            n = np.cross(P[1] - P[0], P[2] - P[0])
            away = V(a[0] - mid[0], 0, a[1] - mid[1]) * out
            T += [[P[0], P[1], P[2]], [P[0], P[2], P[3]]] if n @ away > 0 else [[P[0], P[2], P[1]], [P[0], P[3], P[2]]]
        T = np.array(T)
        p.flat(T, spot(BLADE, T[..., 0] / .084 + .5, (T[..., 2] + .047) / .094), np.broadcast_to([.75 if out > 0 else .45, 0, 0, 1], T.shape[:2] + (4,)))
    path = [V(0, .0030, .026), V(0, .0052, .042), V(0, .0150, .056), V(0, .0400, .080), V(0, .0700, .115), V(0, .0960, .158), V(0, .1120, .200)]
    bar(p, path, [.0085, .0090, .0085, .0062, .0056, .0056, .0056], [.0016, .0022, .0030, .0034, .0034, .0036, .0040], STRAP, shade=1.)
    g0, g1 = V(0, .1105, .196), V(0, .1420, .302)
    d = unit(g1 - g0)
    P = bar(p, [g0 + (g1 - g0) * t for t in (0, .04, .25, .6, .88, .97, 1.)], *[[.0085, .0115, .0128, .0118, .0132, .0126, .0100]] * 2, WOOD, wood=1.)
    for k, o in ((0, -d), (-1, d)):
        ends(p, P[k], o, (.7, 0, 1, 1))
        p.u[-1][:] = spot(WOOD, .5, .03)
    return p


def lathe(p, line, box, col, sides=16, flip=False, wob=0., tile=(1., 1.), axis='y'):
    line = np.asarray(line, float)
    an = np.arange(sides + 1) * 2 * math.pi / sides
    w = 1 + wob * (np.sin(2 * an + .7) + .6 * np.sin(3 * an + 2.))
    w[-1] = w[0]
    P = np.stack([line[:, :1] * np.cos(an) * w, np.repeat(line[:, 1:], sides + 1, 1), line[:, :1] * np.sin(an) * w], -1)
    P[:, -1] = P[:, 0]                                      # all the way round is the same place, to the last digit: only a closed skin can be cut
    if axis == 'z':
        P = P[..., [0, 2, 1]]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]) / length(line)
    U = spot(box, 1 - np.abs(1 - 2 * ((an / 2 / math.pi * tile[0]) % 1.0001))[None, :].repeat(len(line), 0), L[:, None].repeat(sides + 1, 1) * tile[1])
    p.grid(P, U, col(P) if callable(col) else np.broadcast_to(np.asarray(col, float), P.shape[:2] + (4,)), flip=flip)
    return P


def mould():
    """the falafel maker: a little brass cup that opens downwards, a stem to hold. Its zero is in the mouth of the cup"""
    p = Part()
    lathe(p, [(.0232, .0), (.0262, .0), (.0268, .0040), (.0262, .0150), (.0235, .0185), (.0080, .0205), (.0062, .0260), (.0055, .0760)], BRASS, (1, 0, 0, 1), 18, True)
    lathe(p, [(.0, .0150), (.0215, .0148), (.0232, .0125), (.0232, .0)], BRASS, (.45, 0, 0, 1), 18, True)
    lathe(p, [(.0060, .0740), (.0112, .0770), (.0126, .0880), (.0118, .1140), (.0132, .1390), (.0120, .1470), (.0060, .1505), (.0, .1508)], WOOD, (1, 0, 1, 1), 10, True)
    return p


def mould_lever():
    """what the thumb pushes down: the lever outside and the round plate inside the cup, one piece that slides on the stem. Same zero as the mould"""
    p = Part()
    bar(p, [V(0, .0600, 0), V(.0120, .0620, 0), V(.0260, .0690, 0), V(.0370, .0740, 0)], [.0030] * 4, [.0022, .0022, .0020, .0018], BRASS, sides=6)
    c, k = V(.0430, .0760, 0), 9                          # a round plate for the thumb
    rim = lambda y, r: [c + V(r * math.cos(a), y, r * math.sin(a)) for a in -np.arange(k + 1) * 2 * math.pi / k]
    P = np.array([rim(-.0012, .0), rim(-.0012, .0095), rim(.0012, .0100), rim(.0020, .0)])
    U = spot(BRASS, np.full(P.shape[:2], .5) + (P[..., 0] - c[0]) * 20, .5 + (P[..., 2] - c[2]) * 20)
    p.grid(P, U, np.broadcast_to([1., 0, 0, 1], P.shape[:2] + (4,)), flip=False)
    lathe(p, [(.0084, .0625), (.0084, .0575), (.0060, .0560)], BRASS, (.9, 0, 0, 1), 10, True)      # the ring it slides with
    lathe(p, [(.0, .0128), (.0222, .0128), (.0222, .0145), (.0, .0146)], BRASS, (.62, 0, 0, 1), 16, False)
    return p


def falafel():
    """a small thick cake with a domed top, as the cup makes it. Its zero is under its middle. The shader gives every one its own bumps"""
    p = Part()
    line = [(.0, .0), (.0110, .0002), (.0178, .0010), (.0212, .0036), (.0222, .0080), (.0212, .0124), (.0176, .0162), (.0120, .0186), (.0060, .0196), (.0, .0199)]
    lathe(p, line, CRUMB, (1, 0, 0, 1), 15, True)
    return p


EGG = lambda t: .0278 * np.sqrt(np.clip(1 - np.abs(2 * t - 1) ** 2.1, 0, 1)) * (1 + .13 * (1 - 2 * t))       # t runs from the blunt end to the pointed one
LONG = .0710


def egg():
    p = Part()
    ts = np.array([0, .02, .08, .18, .32, .48, .64, .78, .89, .97, 1.])
    lathe(p, [(EGG(t), (t - .47) * LONG) for t in ts], SHELL, (1, 0, 0, 1), 16, axis='z')
    return p


def shell(which):
    """half of an empty one. Both halves lie as in the whole egg, the blunt one at -Z"""
    p = Part()
    g = np.random.default_rng(3)
    k = 15
    zig = [.030 * g.uniform(-1, 1) + (.018 if i % 2 else -.018) for i in range(k)]
    zig.append(zig[0])
    an = np.arange(k + 1) * 2 * math.pi / k
    cut = .47
    ts = np.array([0, .03, .10, .20, .32, .42]) if which == 0 else np.array([1., .97, .90, .80, .68, .56])
    for inner in (0, 1):
        rows = []
        for t in list(ts) + [None]:
            tt = np.full(k + 1, t) if t is not None else cut + np.array(zig)
            r = EGG(tt) - .0011 * inner
            z = (tt - .47) * LONG
            if inner:
                z = z + (.0011 if which == 0 else -.0011) * (np.abs(tt - ts[0]) < .02)
            rows.append(np.stack([np.maximum(r, 0) * np.cos(an), np.maximum(r, 0) * np.sin(an), z], -1))
        P = np.array(rows)
        u = np.broadcast_to(1 - np.abs(1 - 2 * an / 2 / math.pi), P.shape[:2])
        v = np.broadcast_to(np.linspace(0, .47, len(rows))[:, None] if which == 0 else np.linspace(1, .47, len(rows))[:, None], P.shape[:2])
        box = INSIDE_SHELL if inner else SHELL
        out = 1 if which == 0 else 0
        p.grid(P, spot(box, u, v), np.broadcast_to([.80 if inner else 1., 0, 0, 1], P.shape[:2] + (4,)), flip=bool(out) == bool(inner))
    return p


def nest():
    """a shallow clay dish with straw, and eggs that lie deep in it: those are only for the eye"""
    p = Part()
    lathe(p, [(.0, .0), (.040, .0), (.050, .004), (.066, .020), (.078, .040), (.0800, .0440), (.0770, .0450), (.0720, .0400)], CLAY, lambda P: tint(.55 + .45 * smooth(.0, .035, P[..., 1]))(P), 20, True, .006, (2, 1))
    lathe(p, [(.0745, .0400), (.0660, .0445), (.0560, .0400), (.0400, .0270), (.0200, .0210), (.0, .0200)], STRAW, lambda P: tint(.42 + .58 * smooth(.020, .044, P[..., 1]))(P), 20, True, .02, (3, 1))
    g = np.random.default_rng(12)
    for i in range(26):                                   # single straws that stick out
        a = g.uniform(0, 2 * math.pi)
        r = g.uniform(.052, .072)
        c = V(math.cos(a) * r, .0425 + g.uniform(-.002, .004), math.sin(a) * r)
        b = a + math.pi / 2 + g.uniform(-.7, .7)
        d = V(math.cos(b), g.uniform(-.12, .20), math.sin(b)) * g.uniform(.016, .028)
        w = unit(np.cross(d, V(0, 1, 0))) * .0011
        T = [[c - d - w, c + d, c - d + w], [c - d + w, c + d, c - d - w]]
        for t in T:
            n = np.cross(np.subtract(t[1], t[0]), np.subtract(t[2], t[0]))
            if n[1] > 0:
                p.flat([t], [spot(STRAW, np.full(3, g.uniform(.1, .9)), np.array([.1, .9, .1]))], [[[g.uniform(.8, 1.15), 0, 0, 1]] * 3])
    e = egg()
    for x, z, a, y in ((-.026, .020, .5, .020), (.028, .024, 2.2, .020), (.004, -.032, 1.2, .020)):
        q = Part()
        B = np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]])
        for v, n, u, c, t in zip(e.v, e.n, e.u, e.c, e.t):
            v2 = v @ B.T * .97 + V(x, y + .024, z)
            q.add(v2, n @ B.T, u, np.concatenate([c[:, :1] * (.38 + .62 * smooth(.028, .052, v2[:, 1:2])), c[:, 1:]], 1), t)
        for v, n, u, c, t in zip(q.v, q.n, q.u, q.c, q.t):
            p.add(v, n, u, c, t)
    return p


def egg_dish():
    """the nest of a journey, where eggs run out: wide enough for twelve, with a deep bed of straw and nothing painted in it. See EGGS"""
    p = Part()
    lathe(p, [(.0, .0), (.060, .0), (.072, .004), (.092, .018), (.1060, .038), (.1080, .0420), (.1050, .0430), (.0990, .0385)], CLAY, lambda P: tint(.55 + .45 * smooth(.0, .035, P[..., 1]))(P), 24, True, .006, (3, 1))
    lathe(p, [(.1020, .0385), (.0940, .0440), (.0850, .0400), (.0640, .0230), (.0320, .0170), (.0, .0160)], STRAW, lambda P: tint(.40 + .60 * smooth(.016, .044, P[..., 1]))(P), 24, True, .02, (4, 1))
    g = np.random.default_rng(12)
    for i in range(150):                                   # single straws that stick out, and some that lie on the bottom
        a = g.uniform(0, 2 * math.pi)
        low = i >= 30
        r = .088 * math.sqrt(g.uniform(.0, 1.)) if low else g.uniform(.080, .100)
        c = V(math.cos(a) * r, (float(np.interp(r, (0, .032, .064, .085), (.0172, .0182, .0242, .0412))) + .0030 * i / 150 if low else .0425 + g.uniform(-.001, .004)), math.sin(a) * r)
        b = a + math.pi / 2 + g.uniform(-.7, .7) * (3 if low else 1)
        d = V(math.cos(b), g.uniform(-.02, .05) if low else g.uniform(-.12, .20), math.sin(b)) * g.uniform(.016, .030)
        w = unit(np.cross(d, V(0, 1, 0))) * (.0017 if low else .0011)
        for t in ([c - d - w, c + d, c - d + w], [c - d + w, c + d, c - d - w]):
            n = np.cross(np.subtract(t[1], t[0]), np.subtract(t[2], t[0]))
            if n[1] > 0:
                p.flat([t], [spot(STRAW, np.full(3, g.uniform(.1, .9)), np.array([.1, .9, .1]))], [[[g.uniform(.45, .95) if low else g.uniform(.8, 1.15), 0, 0, 1]] * 3])
    return p


def pot_open():
    """the butter's pot of a journey: one can look down into it"""
    p = Part()
    shade = lambda P: tint(.50 + .50 * smooth(.0, .040, P[..., 1]))(P)
    lathe(p, [(.0, .0), (.026, .0), (.031, .003), (.041, .016), (.0445, .029), (.0425, .040)], CLAY, shade, 18, True, .006, (2, 1))
    lathe(p, [(.0425, .040), (.0400, .0465), (.0412, .0515), (.0440, .0540), (.0425, .0560), (.0385, .0545), (.0370, .0480), (.0375, .0420)], GLAZE, (1, 0, 0, 1), 18, True, .006, (2, 1))
    lathe(p, [(.0375, .0420), (.0378, .0330), (.0350, .0215), (.0280, .0165), (.0, .0160)], CLAY, lambda P: tint(.30 + .45 * smooth(.004, .044, P[..., 1]))(P), 18, True, .006, (2, 1))
    return p


def butter_in():
    """what is in it, as it looks with a full pot; pan/store.gd lets it sink. Its zero is the middle of its top"""
    p = Part()
    an = np.arange(19) * 2 * math.pi / 18
    rs = np.array([.0375, .0345, .0285, .0215, .0140, .0070, .0])
    P = np.zeros((len(rs), 19, 3))
    for i, r in enumerate(rs):
        x, z = r * np.cos(an), r * np.sin(an)
        y = .0022 * np.sin(x * 160 + 1.) * np.cos(z * 130) * (r < .036)
        for cx, cz, rr, d in ((.012, .008, .024, .0120), (-.017, -.010, .015, .0065), (.010, -.024, .013, .0045)):
            k = np.hypot(x - cx, z - cz) / rr
            y = y - d * np.clip(1 - k ** 2, 0, 1) + d * .30 * np.exp(-((k - 1.12) / .16) ** 2)
        P[i] = np.stack([x, y * .6 + .0020 * smooth(.030, .0375, r), z], -1)
    P[:, -1] = P[:, 0]
    c = np.ones(P.shape[:2] + (4,)) * [1., 0, 0, 1]
    c[..., 0] = .72 + .28 * smooth(-.008, .002, P[..., 1])
    p.grid(P, spot(DIHN, .5 + P[..., 0] / .080, .5 + P[..., 2] / .080), c, flip=True)
    return p


def butter_pot():
    """a squat clay pot, glazed only round its mouth, full of clarified butter that a spoon has been in many times"""
    p = Part()
    shade = lambda P: tint(.50 + .50 * smooth(.0, .040, P[..., 1]))(P)
    lathe(p, [(.0, .0), (.026, .0), (.031, .003), (.041, .016), (.0445, .029), (.0425, .040)], CLAY, shade, 18, True, .006, (2, 1))
    lathe(p, [(.0425, .040), (.0400, .0465), (.0412, .0515), (.0440, .0540), (.0425, .0560), (.0385, .0545), (.0370, .0480), (.0375, .0420)], GLAZE, (1, 0, 0, 1), 18, True, .006, (2, 1))
    an = np.arange(19) * 2 * math.pi / 18
    rs = np.array([.0385, .0345, .0285, .0215, .0140, .0070, .0])
    P = np.zeros((len(rs), 19, 3))
    for i, r in enumerate(rs):
        x, z = r * np.cos(an), r * np.sin(an)
        y = .0440 + .0022 * np.sin(x * 160 + 1.) * np.cos(z * 130) * (r < .036)
        for cx, cz, rr, d in ((.012, .008, .024, .0120), (-.017, -.010, .015, .0065), (.010, -.024, .013, .0045)):      # where the spoon went in
            k = np.hypot(x - cx, z - cz) / rr
            y = y - d * np.clip(1 - k ** 2, 0, 1) + d * .30 * np.exp(-((k - 1.12) / .16) ** 2)
        P[i] = np.stack([x, y + .0030 * smooth(.030, .0385, r), z], -1)
    P[:, -1] = P[:, 0]
    c = np.ones(P.shape[:2] + (4,)) * [1., 0, 0, 1]
    c[..., 0] = .62 + .38 * smooth(.030, .046, P[..., 1])
    p.grid(P, spot(DIHN, .5 + P[..., 0] / .080, .5 + P[..., 2] / .080), c, flip=True)
    return p


def butter():
    """a spoonful of it: rolled up by the spoon, thick on one side. Its zero is under its middle, the shader melts it"""
    p = Part()
    k, rows = 14, 9
    an = np.arange(k + 1) * 2 * math.pi / k
    P = np.zeros((rows, k + 1, 3))
    for i, t in enumerate(np.linspace(0, 1, rows)):
        r = math.sin(math.pi * min(max(t, 0), 1)) ** .62
        y = -math.cos(math.pi * t)
        x, z = r * np.cos(an), r * np.sin(an)
        roll = .13 * np.sin(z * 7.5 + x * 2.2 + 1.2 * y)                                    # the furrows of the spoon run over it
        bump = 1 + .11 * np.sin(2 * an + 1.0) + .06 * np.sin(3 * an + y * 2.) + roll * (.35 + .65 * max(y, 0))
        P[i] = np.stack([x * bump * .0185, np.full(k + 1, .0088 + y * .0088) * (1 + (.20 * np.sin(an * 1. + .4) * r + .8 * roll * r) * (y > 0)), z * bump * .0142], -1)
    P[:, -1] = P[:, 0]
    U = spot(DIHN, .5 + P[..., 0] / .060 + P[..., 1] / .09, .5 + P[..., 2] / .060)
    c = np.ones(P.shape[:2] + (4,)) * [1., 0, 0, 1]
    p.grid(P, U, c, flip=True)
    return p


# ------------------------------------------------------------ the picture
def dents(w, h, size, deep, seed, round_=False):
    """hammer marks: (h, w) of light and shade, one mark every `size` dots"""
    g = np.random.default_rng(seed)
    k = 4
    W, H = w * k, h * k
    pts = []
    for y in np.arange(-size, h + size, size * .86):
        for x in np.arange(-size, w + size, size):
            pts.append((x + g.uniform(-.32, .32) * size, y + g.uniform(-.32, .32) * size, g.uniform(.85, 1.2)))
    y, x = (np.mgrid[:H, :W] + .5) / k
    best = np.full((H, W), 9.)
    for px, py, s in pts:
        best = np.minimum(best, ((x - px) ** 2 + (y - py) ** 2) / (size * s * .62) ** 2)
    z = np.minimum(best, 1.) * deep * size                # each mark is a shallow hollow
    gy, gx = np.gradient(z, 1 / k)
    light = (-gx * -.5 - gy * -.75) / np.sqrt(1 + gx ** 2 + gy ** 2)
    light = light.reshape(h, k, w, k).mean((1, 3))
    return light


def region(img, box, c):
    x, y, w, h = box
    img[y:y + h, x:x + w] = np.clip(c, 0, 1)


def grid(box):
    x, y, w, h = box
    v, u = (np.mgrid[:h, :w] + .5) / np.array([h, w]).reshape(2, 1, 1)
    return u, v


def paint():
    from scipy import ndimage
    img = np.zeros((SIZE, SIZE, 3)) + [.13, .12, .115]
    iron = scans.Scan(os.path.join(SCANS, 'iron_worn-dark'), .55, 1.0, (1.04, .98, .92))
    rust = scans.Scan(os.path.join(SCANS, 'iron_rust-smooth'), .85, .62, (1.05, .92, .85))
    oak = scans.Scan(os.path.join(SCANS, 'wood_beam-rough'), .85, .80, (1.08, .90, .70))

    def metal(box, bright, contrast, size, deep, seed, reach=None):
        u, v = grid(box)
        x, y = u * box[2] / DOTS, v * box[3] / DOTS
        c = iron.at(x / .42 + seed * .13, y / .42 + seed * .37)
        g = (c @ [.3, .59, .11])[..., None]
        c = c * (1 + contrast * ((g - g.mean()) / (g.std() + 1e-6)) * .18)
        c = c / (g.mean() + 1e-6) * bright
        return c * (1 + dents(box[2], box[3], size, deep, seed)[..., None]), np.hypot(u - .5, v - .5) * 2, (x, y)

    # inside: black and smooth where the food lies, the wall is a little lighter, the rim is rubbed bright
    c, r, (x, y) = metal(INNER, .105, .50, 7.0, .34, 3)
    L = r * R_IN
    c = c * (1 - .28 * smooth(.10, .0, L) * 1. + .42 * smooth(.112, .150, L) + .5 * smooth(R_IN - .010, R_IN - .003, L))[..., None]
    brown = N1(np.stack([x * 1., 0 * x, y], -1), 34.) * smooth(.085, .115, L) * smooth(.158, .135, L)      # where the fat of years has baked on
    c = c * (1 - .55 * brown[..., None]) + np.array([.060, .036, .020]) * .55 * brown[..., None]
    region(img, INNER, c)
    c, r, (x, y) = metal(OUTER, .120, .5, 7.0, .55, 7)
    L = r * R_OUT
    soot = smooth(.135, .10, L) * .5
    c = c * (1 - soot + .55 * smooth(R_OUT - .014, R_OUT - .004, L))[..., None]
    region(img, OUTER, c)
    c, r, (x, y) = metal(BOWL, .135, .5, 7.5, .75, 11)
    u, v = grid(BOWL)
    red = rust.at(u * .8, v * .8)
    n = N2(np.stack([u, 0 * u, v], -1), 11.)
    k = (smooth(.50, .66, n) * .75)[..., None]
    c = c * (1 - k) + red * k * (1 + .6 * dents(BOWL[2], BOWL[3], 7.5, .75, 11)[..., None])
    c = c * (1 + .5 * smooth(R_BOWL - .016, R_BOWL - .006, r * R_BOWL))[..., None]
    region(img, BOWL, c)
    for b, s in ((STRAP, 5), (LUG, 9)):
        c, _, _ = metal(b, .165, .5, 5., .6, s)
        region(img, b, c)
    u, v = grid(WOOD)
    c = oak.at(u * .10 + .3, v * .42)
    g = (c @ [.3, .59, .11])[..., None]
    c = c * (1 + .6 * (g / g.mean() - 1)) * (.92 - .30 * smooth(.12, .0, v) - .35 * smooth(.86, 1., v))[..., None] * .92
    region(img, WOOD, c)
    # what one fries with
    c, _, (x, y) = metal(BLADE, .30, .45, 9., .22, 15)                # rubbed bright by the pan
    u, v = grid(BLADE)
    c = c * (1 + .35 * smooth(.16, .0, v) - .30 * smooth(.55, 1., v))[..., None] * [1.02, 1.0, .97]
    region(img, BLADE, c)
    brass = scans.Scan(os.path.join(SCANS, 'brass_dull'), 1.0, 1.0, (1., 1., 1.))
    u, v = grid(BRASS)
    c = brass.at(u * .35, v * .35)
    g = (c @ [.3, .59, .11])[..., None]
    c = np.array([.46, .315, .125]) * (1 + .8 * (g / g.mean() - 1))
    region(img, BRASS, c * (1 - .35 * smooth(.62, .95, N2(np.stack([u, 0 * u, v], -1), 7.)))[..., None])
    u, v = grid(SHELL)
    g = np.random.default_rng(9)
    c = np.array([.70, .505, .345]) * (1 + .10 * (N1(np.stack([u, 0 * u, v], -1), 5.) - .5))[..., None] * (1 + .05 * g.standard_normal(u.shape))[..., None]
    for _ in range(46):                                               # freckles
        a, b, r = g.uniform(0, 1), g.uniform(.03, .97), g.uniform(.35, 1.05)
        k = smooth(1.25, .6, np.hypot((u - a) * SHELL[2], (v - b) * SHELL[3]) / r) * g.uniform(.35, .8)
        c = c * (1 - k[..., None]) + np.array([.36, .20, .115]) * k[..., None]
    region(img, SHELL, c)
    u, v = grid(INSIDE_SHELL)
    region(img, INSIDE_SHELL, np.array([.80, .745, .64]) * (1 + .06 * (N1(np.stack([u, 0 * u, v], -1), 6.) - .5))[..., None])
    thatch = scans.Scan(os.path.join(SCANS, 'reed_thatch'), .9, 1.0, (1.08, .98, .74))
    u, v = grid(STRAW)
    c = thatch.at(v * .8, u * .5)
    g = (c @ [.3, .59, .11])[..., None]
    region(img, STRAW, c * (1 + .5 * (g / g.mean() - 1)) / g.mean() * .40)
    fired = scans.Scan(os.path.join(SCANS, 'clay_fired-pot'), .85, .9, (1.04, .92, .82))
    u, v = grid(CLAY)
    c = fired.at(u * .6 + .1, v * .5 + .2)
    g = (c @ [.3, .59, .11])[..., None]
    region(img, CLAY, c / g.mean() * .27 * (1 + .4 * (g / g.mean() - 1)))
    # clarified butter: grains in it, ivory where the light lies and yellow in the furrows
    u, v = grid(DIHN)
    q = np.stack([u, 0 * u, v], -1)
    n = N1(q, 9.) * .6 + N2(q, 21.) * .4
    g = np.random.default_rng(21).standard_normal(u.shape)
    c = np.array([.80, .655, .325]) * (1 + .26 * (n - .5) + .045 * g)[..., None]
    k = (smooth(.60, .74, N2(q, 14.)) * .55)[..., None]
    region(img, DIHN, c * (1 - k) + np.array([.88, .79, .52]) * k)
    # a brown glaze that ran down the pot before it was fired
    u, v = grid(GLAZE)
    q = np.stack([u, 0 * u, v], -1)
    c = fired.at(u * .6 + .3, v * .4 + .5)
    g = (c @ [.3, .59, .11])[..., None]
    glaze = np.array([.255, .118, .045]) * (.75 + .5 * N1(q, 6.))[..., None]
    k = smooth(.20, .06, v - .10 * N2(np.stack([u, 0 * u, 0 * u], -1), 13.))[..., None]
    region(img, GLAZE, glaze * (1 - k) + c / g.mean() * .27 * k)
    # crumbs and crust, only light and dark: the food gives the colour. They repeat without a seam
    def loop(name, crop, soft, deep):
        im = Image.open(os.path.join(SCANS, name, 'colour.jpg')).convert('L')
        W, H = im.size
        im = im.crop((int(crop[0] * W), int(crop[1] * H), int(crop[2] * W), int(crop[3] * H))).resize((96, 96), Image.LANCZOS)
        q = np.asarray(im, float) / 255
        q = q / ndimage.gaussian_filter(q, soft, mode='nearest')
        ramp = lambda k: smooth(0, .22, np.minimum(np.arange(k) + .5, k - np.arange(k) - .5) / k)
        w = np.minimum.outer(ramp(96), ramp(96))
        q = q * w + np.roll(q, (48, 48), (0, 1)) * (1 - w)
        q = q.reshape(48, 2, 48, 2).mean((1, 3))
        q = (q - q.mean()) / q.std()
        return np.clip(.5 + deep * q, 0, 1)[..., None] * [1, 1, 1]
    region(img, CRUMB, loop('ground_gravelly-earth-grey', (.1, .1, .6, .6), 12, .20))
    region(img, CRUST, loop('ground_gravelly-earth-dark', (.3, .3, .6, .6), 16, .20))
    # the colours run on past the edges of their places
    near = np.zeros((SIZE, SIZE), bool)
    for x, y, w, h in ALL:
        near[y:y + h, x:x + w] = True
    i = ndimage.distance_transform_edt(~near, return_distances=False, return_indices=True)
    return img[i[0], i[1]]


def length(line):
    return float(np.linalg.norm(np.diff(np.asarray(line, float), axis=0), axis=1).sum())


R_IN, R_OUT, R_BOWL = length(INSIDE), length(OUTSIDE), length(BOWL_OUT)

if __name__ == '__main__':
    if 'shapes' not in sys.argv:                          # only the shapes: the picture stays as it is, and the scans aren't needed
        path = os.path.join(OUT, 'pan.png')
        Image.fromarray((paint() * 255 + .5).astype(np.uint8)).save(path, optimize=True)
    glb = Glb()
    m = glb.material('pan')
    n = 0
    for name, what in (('Pan', pan()), ('Fire_Bowl', bowl()), ('Turner', turner()), ('Mould', mould()), ('Mould_Lever', mould_lever()), ('Falafel', falafel()), ('Egg', egg()), ('Shell_A', shell(0)), ('Shell_B', shell(1)), ('Nest', nest()), ('Butter_Pot', butter_pot()), ('Butter', butter()), ('Egg_Dish', egg_dish()), ('Pot_Open', pot_open()), ('Butter_In', butter_in())):
        k = what.put(glb, name, m)
        n += k
    glb.save(os.path.join(OUT, 'pan.glb'))
    print('together', n)

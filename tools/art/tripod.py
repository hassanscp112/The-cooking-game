"""The soup station: three rough poles lashed together, a chain, the big iron pot and its long ladle.
   python3 tools/art/tripod.py SCANS_DIR game/tripod
Metres, Y up. The zero point of the tripod is on the ground in the middle of the fire; the cook stands at -Z.
The pot's zero is the middle of its underside, the chain's is the point it swings from, the ladle's is the middle of its bowl.
The pot is the cart's old cauldron (tools/cart/kit.py) grown to 70 litres; the ladle is the cart's ladle with a longer shaft.
Vertex colours: r shade, g second tile, b third tile, a what the fire sees."""
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy.spatial import ConvexHull

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans
from sdfkit import Glb, Noise

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
N1, N2 = Noise(5), Noise(23)
TILE = 2.                                            # a 256 px tile is two metres, like everywhere in the place
PIVOT = 1.93                                         # where the chain swings
CROSS = 2.0                                          # where the poles cross
FOOT = 1.05                                          # how far out they stand
TURN = (52., 160., 272.)                             # which way each pole leans out, degrees from the cook towards their left: none is in the way
BASE = .60                                           # height of the pot's underside when it hangs still
V = lambda *a: np.array(a, float)


def unit(v):
    return v / np.linalg.norm(v)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Part:
    """a mesh put together from pieces; every piece says whether it is round (soft) or cut flat"""
    def __init__(self):
        self.v, self.n, self.u, self.c, self.t, self.k = [], [], [], [], [], 0

    def add(self, v, n, u, c, t):
        self.v.append(v), self.n.append(n), self.u.append(u), self.c.append(c), self.t.append(np.asarray(t, int) + self.k)
        self.k += len(v)

    def flat(self, tris, uv, col):
        """tris: (n, 3, 3)"""
        tris = np.asarray(tris, float)
        n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
        L = np.linalg.norm(n, axis=1)
        ok = L > 1e-10
        n = np.repeat(n[ok] / L[ok, None], 3, 0)
        self.add(tris[ok].reshape(-1, 3), n, np.asarray(uv, float)[ok].reshape(-1, 2), np.asarray(col, float)[ok].reshape(-1, 4), np.arange(ok.sum() * 3).reshape(-1, 3))

    def grid(self, P, U, C, closed=True, soft=True, flip=False):
        """P: rows x around x 3. A closed grid has its first column again at the end (own picture place, same normal)."""
        r, k = P.shape[:2]
        t = []
        for i in range(r - 1):
            for j in range(k - 1):
                a, b, c, d = i * k + j, i * k + j + 1, (i + 1) * k + j + 1, (i + 1) * k + j
                t += [(a, b, c), (a, c, d)]
        t = np.array(t)
        if flip:
            t = t[:, ::-1]
        p, u, c = P.reshape(-1, 3), U.reshape(-1, 2), C.reshape(-1, 4)
        fn = np.cross(p[t[:, 1]] - p[t[:, 0]], p[t[:, 2]] - p[t[:, 0]])
        good = np.linalg.norm(fn, axis=1) > 1e-11
        t, fn = t[good], fn[good]
        if not soft:
            q = t.reshape(-1)
            self.add(p[q], np.repeat(fn / np.linalg.norm(fn, axis=1, keepdims=True), 3, 0), u[q], c[q], np.arange(len(q)).reshape(-1, 3))
            return
        n = np.zeros_like(p)
        for i in range(3):
            np.add.at(n, t[:, i], fn)
        n = n.reshape(r, k, 3)
        if closed:
            s = n[:, 0] + n[:, -1]
            n[:, 0] = n[:, -1] = s
        for i in (0, r - 1):                          # a ring drawn together to a point
            if np.ptp(P[i], axis=0).max() < 1e-6:
                n[i] = n[i].sum(0)
        n = n.reshape(-1, 3)
        self.add(p, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12), u, c, t)

    def moved(self, M, at):
        """everything so far turned by M and moved"""
        self.v = [v @ np.asarray(M).T + at for v in self.v]
        self.n = [n @ np.asarray(M).T for n in self.n]
        return self

    def join(self, o, M=np.eye(3), at=(0, 0, 0), col=None):
        for v, n, u, c, t in zip(o.v, o.n, o.u, o.c, o.t):
            c = c if col is None else col(v @ M.T + at, n @ M.T, c)
            self.v.append(v @ M.T + at), self.n.append(n @ M.T), self.u.append(u), self.c.append(c), self.t.append(t + self.k)
        self.k += o.k

    def paint(self, f):
        self.c = [f(v, n, c) for v, n, c in zip(self.v, self.n, self.c)]

    def put(self, glb, name, mat):
        v, n, u, c, t = (np.concatenate(x) for x in (self.v, self.n, self.u, self.c, self.t))
        glb.add(name, v, n, u, t, mat, colours=c)
        print('%-10s %5d triangles   %s .. %s' % (name, len(t), v.min(0).round(3), v.max(0).round(3)))
        return len(t)


def rods(path, rad, sides, u_scale, start=None, around=None, turn=0., rough=0., seed=0, cap=False, closed=False):
    """rings of a bent rod: points, picture places. rad(i, angle) or a number; the picture runs along the rod"""
    path = np.asarray(path, float)
    g = np.random.default_rng(seed)
    m = len(path)
    dist = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    P, U = np.zeros((m, sides + 1, 3)), np.zeros((m, sides + 1, 2))
    a0 = start
    for i in range(m):
        if closed:
            d = unit(path[(i + 1) % (m - 1)] - path[(i - 1) % (m - 1)])
        else:
            d = unit(path[min(i + 1, m - 1)] - path[max(i - 1, 0)])
        if a0 is None:
            a0 = unit(np.cross(d, [0, 1, 0] if abs(d[1]) < .9 else [1, 0, 0]))
        a0 = unit(a0 - (a0 @ d) * d)
        b0 = np.cross(d, a0)
        w = 1 + rough * (g.random(sides) - .5) * 2
        for k in range(sides + 1):
            an = 2 * math.pi * (k % sides) / sides + turn
            r = (rad(i, an) if callable(rad) else rad) * w[k % sides]
            P[i, k] = path[i] + (a0 * math.cos(an) + b0 * math.sin(an)) * r
            U[i, k] = (k / sides * (around if around else 1), dist[i] / u_scale)
    return P, U


def ends(part, ring, out, col, centre=None):
    """closes a ring with a flat fan that looks towards `out`"""
    r = np.asarray(ring[:-1])
    m = r.mean(0) if centre is None else centre
    k = len(r)
    a = unit(np.cross(out, [0, 1, 0] if abs(out[1]) < .9 else [1, 0, 0]))
    b = np.cross(out, a)
    size = np.linalg.norm(r - m, axis=1).max()
    uv = [(.5 + .47 * (q - m) @ a / size, .5 + .47 * (q - m) @ b / size) for q in r]
    T, W = [], []
    for i in range(k):
        j = (i + 1) % k
        t, w = [m, r[i], r[j]], [(.5, .5), uv[i], uv[j]]
        if np.cross(t[1] - t[0], t[2] - t[0]) @ out < 0:
            t, w = [t[0], t[2], t[1]], [w[0], w[2], w[1]]
        T.append(t), W.append(w)
    part.flat(T, W, [[col] * 3] * k)


# ------------------------------------------------------------ the three poles
def pole_line(i):
    """foot and direction of a pole's axis: all lean to the middle and pass each other side by side, screwed like a real lashing"""
    a = math.radians(TURN[i])
    out, side = V(math.sin(a), 0, -math.cos(a)), V(math.cos(a), 0, math.sin(a))
    foot = out * FOOT
    top = V(0, CROSS, 0) + side * PASS
    return foot, unit(top - foot), out, side


R_CROSS = .043
PASS = 0.
for PASS in np.arange(.0, .12, .0005):               # just far enough apart that the wood touches and doesn't sink in
    L = [pole_line(i) for i in range(3)]
    if min(abs((L[j][0] - L[i][0]) @ unit(np.cross(L[i][1], L[j][1]))) for i, j in ((0, 1), (1, 2), (2, 0))) > 2 * R_CROSS:
        break
print('poles pass the middle at %.3f' % PASS)
LONG = [2.52, 2.38, 2.60]                            # from the ground along the pole to its cut top


def pole_at(i, y):
    """middle and radius of the pole at a height"""
    p, d, out, side = pole_line(i)
    s = y / d[1]
    q = p + d * s
    b = BEND[i]
    q = q + (side * b[0] + unit(np.cross(d, side)) * b[1]) * math.sin(math.pi * np.clip(s / (CROSS / d[1]), 0, 1.0)) \
        + side * b[2] * math.sin(2 * math.pi * np.clip(s / (CROSS / d[1]), 0, 1.0))
    return q, .058 - .015 * np.clip(s / 2.2, 0, 1.3)


BEND = [(.016, -.012, .010), (-.020, .010, -.008), (.012, .018, .012)]


def poles():
    wood, cut, heap = Part(), Part(), Part()
    for i in range(3):
        g = np.random.default_rng(40 + i)
        p, d, out, side = pole_line(i)
        ys = np.concatenate([[-.09, -.02], np.linspace(.10, 1.80, 9), [2.0, LONG[i] * d[1]]])
        path = [pole_at(i, y)[0] for y in ys]
        rad = [pole_at(i, y)[1] for y in ys]
        knots = [(g.uniform(.5, 1.7), g.uniform(0, 6.28)) for _ in range(3)]
        sides = 8

        def r(k, an):
            q = rad[k]
            for y, a in knots:                        # where a branch was
                q += .010 * math.exp(-((ys[k] - y) / .10) ** 2) * max(0, math.cos(an - a)) ** 3
            return q * (1.05 if k == 1 else 1)
        P, U = rods(path, r, sides, TILE, start=out, around=.25, rough=.07, seed=60 + i)
        P[-1, :] += d * ((P[-1] - path[-1]) @ (side * (1 if i != 1 else -1)))[:, None] * .55          # chopped off at a slant
        U[..., 0] += .37 * i
        U[..., 1] += .21 * i + .1
        yy = P[..., 1]
        n = P - np.array(path)[:, None]
        n /= np.linalg.norm(n, axis=-1, keepdims=True)
        toward = np.clip(-(n @ out), 0, 1)            # the side that looks at the fire
        soot = .50 * smooth(1.15, .25, yy) * toward + .75 * smooth(.10, -.02, yy)
        soot += .30 * smooth(1.55, 1.9, yy) * smooth(2.02, 1.93, yy) * toward       # and where the smoke climbs
        bark = np.clip(.52 * N1(P * V(1, .35, 1) + i * 3., 6.) + .30 * (.5 - toward) + .12, 0, .62)       # strips nobody peeled off
        shade = (.70 + .30 * N2(P + i, 9.)) * (1 - .45 * smooth(1.80, 1.93, yy) * smooth(2.10, 2.02, yy)) * (.55 + .45 * smooth(-.02, .16, yy))
        see = (.42 + .58 * smooth(1.35, .80, yy)) * (.35 + .65 * smooth(.02, .22, yy)) * (1 - .4 * smooth(1.8, 1.95, yy))
        C = np.stack([shade, soot, np.where(soot > .35, 0, bark), see], -1)
        wood.grid(P, U, C, soft=True, flip=False)
        nose = unit(np.cross(P[-1, 2] - P[-1, 0], P[-1, 4] - P[-1, 0]))
        ends(cut, P[-1], nose if nose @ d > 0 else -nose, (1.0, 0, 0, .35))
        f = pole_at(i, 0)[0]                          # earth stamped round the foot
        T, W = [], []
        k = 9
        rim = [f + V(math.cos(a) * w, -.012, math.sin(a) * w) for a, w in zip(np.arange(k) * 2 * math.pi / k, g.uniform(.13, .20, k))]
        mid = [f + V(math.cos(a) * w, h, math.sin(a) * w) for a, w, h in zip(np.arange(k) * 2 * math.pi / k + .2, g.uniform(.066, .085, k), g.uniform(.030, .055, k))]
        for a in range(k):
            b = (a + 1) % k
            for t in ([rim[a], mid[a], mid[b]], [rim[a], mid[b], rim[b]], [mid[a], f + V(0, .02, 0), mid[b]]):
                T.append(t), W.append([(x[0] / TILE, x[2] / TILE) for x in t])
        T = np.array(T)
        h = T[..., 1]
        heap.flat(T, W, np.stack([.62 + .30 * smooth(-.01, .05, h), .30 + .5 * smooth(.03, -.01, h), 0 * h, .8 + 0 * h], -1))
    return wood, cut, heap


# ------------------------------------------------------------ the rope
ROPE = .0165


def hull_at(y, grow):
    """the line a rope takes round the three poles at this height, as (angle -> radius)"""
    pts = []
    for i in range(3):
        c, r = pole_at(i, y)
        s = 1 / pole_line(i)[1][1]
        _, d, _, _ = pole_line(i)
        h = unit(V(d[0], 0, d[2]))
        for a in np.arange(16) * math.pi / 8:
            e = V(math.cos(a), 0, math.sin(a))
            q = c + (e + h * (e @ h) * (s - 1)) * r
            q = q + e * grow
            pts.append((q[0], q[2]))
    pts = np.array(pts)
    pts = pts[ConvexHull(pts).vertices]

    def far(a):
        e = np.array([math.cos(a), math.sin(a)])
        best = 0
        for j in range(len(pts)):
            p, q = pts[j], pts[(j + 1) % len(pts)]
            m = np.array([e, -(q - p)]).T
            if abs(np.linalg.det(m)) < 1e-12:
                continue
            t, s = np.linalg.solve(m, p)
            if t > 0 and -1e-6 <= s <= 1 + 1e-6:
                best = max(best, t)
        return best
    return far


def wraps(y_of, turns, grow, start, step):
    """a rope laid round and round; y_of(angle since the start, share) -> height"""
    n = int(turns * step)
    line = []
    for i in range(n + 1):
        a = start + 2 * math.pi * i / step
        y = y_of(2 * math.pi * i / step, i / n)
        r = hull_at(y, grow)(a)
        line.append(V(math.cos(a) * r, y, math.sin(a) * r))
    return line


def rope(part, line, rad=ROPE, sides=6, shade=lambda p, n: 1., see=.45, taper=False):
    m = len(line)
    r = (lambda i, a: rad * (1.0 if i < m - 1 else 1.35)) if taper else rad
    P, U = rods(line, r, sides, ROPE_LONG, around=1)
    mid = np.asarray(line)[:, None]
    n = (P - mid) / np.linalg.norm(P - mid, axis=-1, keepdims=True)
    C = np.zeros(P.shape[:2] + (4,))
    C[..., 0] = shade(P, n)
    C[..., 3] = see
    part.grid(P, U, C)
    for k, o in ((0, -1), (-1, 1)):
        d = unit(np.asarray(line[k]) - np.asarray(line[k + o * -1 if k == 0 else -2]))
        ends(part, P[k], d, (.55, 0, 0, see))


ROPE_LONG = .25


def lashing():
    p = Part()
    shade = lambda P, n: .58 + .42 * smooth(-.7, .6, n[..., 1]) * 1.
    y0, step = 1.925, 11
    pitch = ROPE * 2.02
    main = wraps(lambda a, t: y0 + pitch * a / (2 * math.pi) + .010 * math.sin(a + .6), 4.35, ROPE * .95, .4, step)
    rope(p, main, shade=shade)
    # two turns on the slant over the others pull everything tight, and end in a knot at the cook's side
    slant = wraps(lambda a, t: y0 + .056 + .058 * math.sin(a * 1.0 + 2.2) + .012 * a / 6.28, 1.9, ROPE * 2.75, 1.9, step)
    rope(p, slant, shade=lambda P, n: shade(P, n) * 1.0, see=.5)
    a = -1.95                                         # the knot sits at the front, a little to the right
    r = hull_at(y0 + .05, ROPE * 2.6)(a)
    k = V(math.cos(a) * r, y0 + .035, math.sin(a) * r)
    o, s = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a))
    loop = [k + s * (.034 * math.cos(t)) + V(0, .030 * math.sin(t), 0) + o * (.018 + .012 * math.sin(2 * t)) for t in np.linspace(.3, 5.9, 8)]
    rope(p, loop, ROPE * .95, shade=shade, see=.5)
    for sx, L, w in ((1, .17, .05), (-1, .23, -.02)):
        tail = [k + o * .020 + s * sx * .012, k + o * .046 + s * sx * .040 + V(0, -.018, 0), k + o * .050 + s * (sx * .052 + w * .3) + V(0, -.018 - L * .45, 0), k + o * .046 + s * (sx * .046 + w * .8) + V(0, -.018 - L, 0)]
        rope(p, tail, ROPE * .86, shade=shade, see=.6, taper=True)
    return p


# ------------------------------------------------------------ iron
def iron(p, n, shade=1., rust=0., soot=0., see=1.):
    s = np.broadcast_to
    k = p.shape[:-1]
    return np.stack([s(shade, k), s(rust, k), s(soot, k), s(see, k)], -1)


def rod(part, path, rad, sides=6, shade=1., rust=.2, see=1., caps=True, start=None, turn=0., closed=False):
    P, U = rods(path, rad, sides, TILE * .5, start=start, around=.25, turn=turn, closed=closed)
    mid = np.asarray(path)[:, None]
    n = (P - mid) / np.maximum(np.linalg.norm(P - mid, axis=-1, keepdims=True), 1e-9)
    part.grid(P, U, iron(P, n, shade * (.72 + .28 * smooth(-.8, .5, n[..., 1])), rust, 0, see))
    if caps and not closed:
        for k, j in ((0, 1), (-1, -2)):
            ends(part, P[k], unit(np.asarray(path[k]) - np.asarray(path[j])), (.8, rust, 0, see))


LINK = (.114, .064, .0110)                          # length, width, thickness (half)


def link(a, long=LINK[0], wide=LINK[1], r=LINK[2], sides=5):
    """one link round the zero point, long along Y; `a` turns it about Y"""
    p = Part()
    w, h = wide / 2 - r, long / 2 - r
    line = []
    for t in np.arange(4) * math.pi / 3:
        line.append(V(w * math.cos(t), h - w + w * math.sin(t), 0))
    for t in np.arange(4) * math.pi / 3 + math.pi:
        line.append(V(w * math.cos(t), -(h - w) + w * math.sin(t), 0))
    line.append(line[0])
    rod(p, line, r, sides, closed=True, start=V(0, 0, 1), turn=math.pi / sides)
    c, s = math.cos(a), math.sin(a)
    return p.moved([[c, 0, s], [0, 1, 0], [-s, 0, c]], V(0, 0, 0))


APEX = .625                                          # inside of the bail's top, over the pot's zero
BAR = .0115


def chain():
    """hangs from the zero point down to the pot's bail; the hook is part of it"""
    p = Part()
    bail = BASE + APEX - PIVOT                        # the bail's middle line, from the pivot
    pitch = LINK[0] - 4 * LINK[2] + .002
    hook_top = bail + .150
    y = hook_top + LINK[0] / 2 - LINK[2]
    a, i = .35, 0
    while y < -.02:
        l = link(a)
        k = np.random.default_rng(i)
        p.join(l, at=V(0, y, 0), col=lambda v, n, c, k=k: np.concatenate([c[:, :1] * (1 - .55 * smooth(-.14, -.02, v[:, 1:2])), .16 + .30 * k.random() + 0 * c[:, :1], c[:, 2:3], .30 + .55 * smooth(-.25, -.62, v[:, 1:2])], 1))
        y += pitch
        a += math.pi / 2 + .10 * (1 if i % 2 else -1)
        i += 1
    # the hook: a bent iron bar like an S, its lower bow holds the bail (which runs along X)
    r, R = .0125, .031
    c0 = V(0, bail + (R - BAR - r), 0)
    line = [c0 + V(0, -R * math.sin(t), R * math.cos(t)) for t in np.linspace(-.65, math.pi, 7)]
    top = V(0, hook_top - .021, 0)
    line += [V(0, c0[1] + .045, -R * .82), V(0, top[1] - .02, -.006)]
    line += [top + V(0, .021 * math.sin(t), -.021 * math.cos(t) + .002) for t in np.linspace(.5, math.pi + .5, 5)]
    rod(p, line, lambda i, a: r * (.62 if i == 0 else 1.0), 6, rust=.30, see=.9)
    print('chain: %d links' % i)
    return p


HOLDS = [[.060, .016], [.130, .028], [.190, .056], [.238, .098], [.268, .146], [.280, .190], [.277, .234], [.264, .272], [.253, .298], [.256, .316], [.276, .340], [.288, .358]]
SHELL = [(.0, .0), (.110, .008), (.200, .044), (.250, .088), (.282, .140), (.295, .190), (.292, .236), (.279, .274), (.268, .298), (.292, .326), (.303, .341), (.303, .356), (.295, .3645)]


def lathe(part, prof, around, col, u=1.25, v0=0., flip=False, soft=True, wob=0.):
    """the picture runs `u` tiles round and in true length up the side, so the dots stay square on the belly"""
    prof = np.asarray(prof, float)
    an = np.arange(around + 1) * 2 * math.pi / around
    w = 1 + wob * np.array([math.sin(2 * a + .7) + .6 * math.sin(3 * a + 2.) + .35 * math.sin(7 * a) for a in an])
    w[-1] = w[0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    P = np.stack([prof[:, :1] * np.cos(an) * w, np.repeat(prof[:, 1:], around + 1, 1), prof[:, :1] * np.sin(an) * w], -1)
    U = np.stack(np.broadcast_arrays(np.arange(around + 1) / around * u, (v0 - L)[:, None] / TILE * 1.0), -1)
    part.grid(P, U, col(P, L), soft=soft, flip=flip)
    return P


def boot(at, a):
    """a stubby worn boot, toes out: the pot's three feet"""
    p = Part()
    # sections across the foot: how far out, half width, sole height, top height
    rows = [(-.034, .019, .000, .034), (-.030, .024, .000, .062), (.004, .026, .003, .060), (.030, .027, .001, .036), (.055, .026, .003, .029), (.071, .014, .012, .025)]
    P = []
    for z, w, y0, y1 in rows:
        m = (y0 + y1) / 2
        P.append([V(-w, y0, z), V(w, y0, z), V(w * 1.05, m, z), V(w * .62, y1, z), V(-w * .62, y1, z), V(-w * 1.05, m, z), V(-w, y0, z)])
    P = np.array(P)
    U = np.stack([P[..., 0] + P[..., 1], P[..., 2]], -1) / TILE
    C = iron(P, None, .72 + .28 * (P[..., 1] > .02), .10, .30, 1.)
    p.grid(P, U, C, soft=False, flip=False)
    for k, o in ((0, V(0, 0, -1)), (-1, V(0, 0, 1))):
        ends(p, P[k], o, (.8, .1, .3, 1))
    # the shaft stands up into the pot's belly, a little crumpled
    ring = lambda y, w, d, z: [V(math.cos(t) * w, y, z + math.sin(t) * d) for t in np.arange(8) * 2 * math.pi / 7 * (7 / 7)]
    S = np.array([[V(math.cos(t) * w, y, z + math.sin(t) * d) for t in list(np.arange(7) * 2 * math.pi / 7) + [0]] for y, w, d, z in ((.045, .023, .027, -.010), (.060, .029, .031, -.013), (.068, .025, .028, -.013), (.105, .029, .032, -.013))])
    p.grid(S, np.stack([S[..., 0] + S[..., 2], S[..., 1]], -1) / TILE, iron(S, None, .8, .12, .25, 1.), soft=False, flip=True)
    c, s = math.cos(a), math.sin(a)                   # +Z of the boot looks along `a`
    M = np.array([[s, 0, c], [0, 1, 0], [-c, 0, s]])
    return p.moved(M, at)


def pot():
    p = Part()
    AROUND = 24

    def out(P, L):
        y = P[..., 1]
        a = np.arctan2(P[..., 2], P[..., 0])
        drip = np.clip(np.sin(a * 5 + 1.2) + .7 * np.sin(a * 11 + .4) - .75, 0, 1) * smooth(.10, .31, y)
        rust = .02 + .42 * N1(P, 7.) + .30 * drip + .22 * smooth(.285, .30, y) * smooth(.325, .312, y)
        soot = .72 * smooth(.17, .02, y)
        shade = (.80 + .20 * N2(P, 8.)) * (1 - .38 * smooth(.274, .296, y) * smooth(.33, .312, y))
        shade = np.where(y > .335, 1.0, shade)
        return iron(P, None, shade, np.where(soot > .4, 0, rust), soot, 1.)
    lathe(p, SHELL, AROUND, out, wob=.004, flip=True)

    def inn(P, L):
        y = P[..., 1]
        crust = .8 * smooth(.225, .275, y) * smooth(.335, .30, y)                   # where the soup has stood for years
        return iron(P, None, .34 + .5 * smooth(.20, .358, y), .10 + .25 * N1(P, 9.) * (y > .3), crust, .12 + .3 * smooth(.30, .36, y))
    prof = [(.295, .3645), (.288, .3600)] + [HOLDS[k] for k in (10, 9, 7, 5, 4, 3, 2, 0)] + [(0, .014)]
    lathe(p, prof, AROUND, inn, v0=.3, flip=True)
    for y, r in ((.212, .2945),):                     # the cast band where the two halves of the mould met
        b = [(r - .004, y - .016), (r + .0075, y - .007), (r + .0075, y + .007), (r - .005, y + .016)]
        lathe(p, b, AROUND, lambda P, L: iron(P, None, .95, .30, 0., 1.), v0=y, flip=True)
    EAR = V(.296, .285, 0)
    for sx in (-1, 1):
        ear = [V(sx * (.281 + .040 * math.sin(t)), .288 + .036 * math.cos(t), 0) for t in np.linspace(-.05, math.pi + .05, 7)]
        rod(p, ear, .0115, 6, rust=.28, shade=.95, caps=False)
    # the bail: straight up from the ears, a high bow, a dent in the middle where the hook has sat for years
    x0, y0 = .312, .300
    line = [V(-x0 * math.cos(t), y0 + (APEX - y0) * math.sin(t) ** .92, 0) for t in np.linspace(0, math.pi, 13)]
    for i in (5, 7):
        line[i] = line[i] + V(0, .006, 0)
    for sx, k in ((-1, 0), (1, -1)):                  # its ends curl through the ears
        e = line[k]
        curl = [e + V(-sx * .000, -.016, .014), e + V(-sx * .004, -.030, .000), e + V(-sx * .012, -.022, -.016), e + V(-sx * .012, .004, -.022)]
        line = curl[::-1] + line if k == 0 else line + curl
    rod(p, line, BAR, 6, rust=.22, see=.75, start=V(0, 0, 1))
    for i in range(3):
        a = math.radians(90 + 120 * i + 0)
        p.join(boot(V(math.cos(a) * .150, -.046, math.sin(a) * .150), a))
    return p


# ------------------------------------------------------------ the ladle
SHAFT = (V(0, .030, .082), V(0, .515, .434))         # the old one ended at (0, .362, .323)


def ladle():
    p = Part()
    prof = [(0, -.054), (.033, -.048), (.057, -.027), (.066, 0), (.0645, .0085), (.0585, .0085), (.0535, -.022), (.030, -.0425), (0, -.0485)]

    def col(P, L):
        r = np.hypot(P[..., 0], P[..., 2])
        inside = (np.arange(P.shape[0]) >= 5)[:, None]
        return iron(P, None, np.where(inside, .62, .9), .10, 0, .9)
    P = lathe(p, prof, 16, col, u=.25, flip=True)
    a, b = SHAFT
    d = unit(b - a)
    neck = V(0, -.012, .060)
    line = [neck, V(0, .004, .071), a + d * .035, a + d * .09, a + (b - a) * .54]
    rod(p, line, lambda i, an: [.012, .013, .012, .0115, .0115][i] * (1.25 if i < 2 and abs(math.cos(an)) > .5 else 1), 8, rust=.12, see=.9)
    R = .023
    o = V(0, 0, 1)
    top = b - d * .035
    line = [a + (b - a) * .86, top] + [top + o * (R - R * math.cos(t)) + d * (R * math.sin(t)) for t in np.linspace(.4, 3.6, 7)]
    rod(p, line, lambda i, an: .0115 if i < 2 else .0085, 6, rust=.12, see=.9)
    # the grip: two oak halves with iron rings, worn thin where the hand sits
    g0, g1 = a + (b - a) * .53, a + (b - a) * .875
    ts = [0, .02, .10, .45, .80, .97, 1.]
    rs = [.0125, .0150, .0152, .0140, .0156, .0156, .0130]
    P, U = rods([g0 + (g1 - g0) * t for t in ts], lambda i, an: rs[i], 8, TILE * .5, around=.125)
    U[..., 0] += .11
    C = iron(P, None, .95, 0., 0., .9)
    C[..., 2] = 1.                                    # third tile: wood
    p.grid(P, U, C)
    for k, o_ in ((0, -d), (-1, d)):
        ends(p, P[k], o_, (.7, 0, 1, .9))
    for t in (.045, .955):
        q = g0 + (g1 - g0) * t
        P, U = rods([q - d * .006, q - d * .0055, q + d * .0055, q + d * .006], lambda i, an: .0150 if i in (0, 3) else .0172, 8, TILE * .5, around=.125)
        p.grid(P, U, iron(P, None, .9, .2, 0, .9))
    return p


# ------------------------------------------------------------ pictures
# the same list as in scans.py; wood, bark, burned wood, cut ends and earth are the place's own tiles
TILES = {
    'iron': ('iron_rust-heavy', .35, .62, (1.16, .98, .93), None),
    'rust': ('iron_rust-smooth', .80, .70, (1.05, .92, .85), None),
}


def rope_tile():
    """The only twisted thing among the CC0 scans is the bound rim of a basket. One strip of it is pulled straight and slanted until
    every strand meets the next one on the other side, so it goes round the rope without a seam."""
    c = scans.read(os.path.join(SCANS, 'wicker_basket'))
    x0, y0, y1 = 856, 190, 446
    strip = c[y0:y1, x0:x0 + 27]
    g = strip @ [.3, .59, .11]
    mid = [np.argmax(np.convolve(g[max(0, y - 12):y + 12].mean(0), np.ones(9) / 9, 'same')[6:-6]) + 6 for y in range(len(g))]
    mid = np.polyval(np.polyfit(np.arange(len(mid)), mid, 2), np.arange(len(mid)))
    wide, first, strand, many = 11., 94., 10.55, 8                                  # pixels in the scan; strands in one tile
    w, h = 16, 64
    out = np.zeros((h, w, 3))
    for i in range(w):
        t = i / w
        for k in range(h):
            y = first + strand * many * k / h - t * (strand - 3.0)                   # they lean 3 px already
            x = np.interp(y, np.arange(len(mid)), mid) + (t - .5) * wide
            yi, xi = int(np.floor(y)), int(np.floor(x))
            fy, fx = y - yi, x - xi
            out[k, i] = ((strip[yi, xi] * (1 - fx) + strip[yi, xi + 1] * fx) * (1 - fy) + (strip[yi + 1, xi] * (1 - fx) + strip[yi + 1, xi + 1] * fx) * fy)
    g = (out @ [.3, .59, .11])[..., None]
    out = np.clip((g - .30) * 1.5 + .30, .03, 1) * np.array([1.18, .86, .52]) * .92   # hemp that has hung over smoke
    return np.concatenate([out, out], 1)                                            # twice round


def save(name, c):
    path = os.path.join(OUT, name + '.png')
    Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).save(path, optimize=True)
    if not os.path.exists(path + '.import'):          # smaller copies for far away, or the dots shimmer
        with open(path + '.import', 'w') as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n')
    print('%-10s mean %3d' % (name, np.mean(c) * 255))


if __name__ == '__main__':
    save('rope', rope_tile())
    for name, (scan, sat, bright, tint, crop) in TILES.items():
        save(name, scans.small(scans.grade(scans.read(os.path.join(SCANS, scan), crop), sat, bright, tint)))
    glb = Glb()
    m = {k: glb.material(k) for k in ('wood', 'cut', 'earth', 'rope', 'iron')}
    w, c, h = poles()
    n = w.put(glb, 'Poles', m['wood']) + c.put(glb, 'Pole_Ends', m['cut']) + h.put(glb, 'Heaps', m['earth'])
    n += lashing().put(glb, 'Lashing', m['rope'])
    n += chain().put(glb, 'Chain', m['iron'])
    n += pot().put(glb, 'Pot', m['iron'])
    n += ladle().put(glb, 'Ladle', m['iron'])
    glb.save(os.path.join(OUT, 'tripod.glb'))
    print('together', n)

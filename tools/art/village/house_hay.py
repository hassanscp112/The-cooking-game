"""The village's hay barn: a big hood of straw on eight hewn posts, open on all sides. In its own frame: x along it, +z to the garden lane, zero on its floor.
Three bays: on the left the hay up to the roof, cut into steps with the hay knife, so that one can climb it; in the middle the loaded cart, drawn in from the lane; on the right the
rest of last year's hay, somebody asleep in it, tools, nests and the ladder the hens sleep on.
No crosses: a tie lies on a post and ends there, the rafters of both sides meet in turns and under them runs no beam along the ridge, wheels have an odd number of spokes."""
import json
import os

import numpy as np

import plan as at
import sdfkit as sd
from craft import plain, shade, turned
from houses import along, up3
from kit import Noise, step, tube, unit
from shapes import ONE, PLAIN, Hood, Pile, beam_box, quad, sheet

FILE = os.path.join(at.HERE, 'house_hay.json')
X = [-6.0, -2.1, 2.1, 6.0]                                       # the four frames
Z = 3.75                                                         # the posts stand so far from the middle line
TIE = 4.02                                                       # the middle of the beams across
EARTH = 'earth>hay>moss'                                           # trodden earth with hay on it, moss at its rim: the corners say how much of each
N, N5 = Noise(8), Noise(77)


def fbm(p, scale, many=3, k=0.):
    return N.fbm(np.asarray(p, float) + k * 7.31 + 40., scale, many)


# ------------------------------------------------------------ what it is made with
def hewn(s, a, b, w=.27, h=None, up=(0, 0, 1), seed=0, bow=.02, taper=.92, n=3, light=1., ends=True):
    """a timber cut square with the axe: its edges are broken, it is a little bent, and no face is quite flat"""
    a, b, up = np.asarray(a, float), np.asarray(b, float), np.asarray(up, float)
    g = np.random.default_rng(seed)
    L = np.linalg.norm(b - a)
    d = unit(b - a)
    y = unit(up - (up @ d) * d)
    x = np.cross(y, d)
    h = h or w
    if PLAIN[0]:
        beam_box(s, (a + b) / 2, d, y, x, [L, h, w])
        return
    t = np.linspace(0, 1, n)
    bend = (x * g.normal() + y * g.normal()) * bow * L / 3
    c = .24
    prof = np.array([[1, -1 + c], [1, 1 - c], [1 - c, 1], [-1 + c, 1], [-1, 1 - c], [-1, -1 + c], [-1 + c, -1], [1 - c, -1], [1, -1 + c]]) / 2
    P = []
    for k in t:
        f = 1 + (taper - 1) * k
        j = 1 + .035 * g.normal(size=(8, 1))
        q = prof * np.concatenate([j, j[:1]]) * [w * f, h * f]
        P.append(a + d * L * k + bend * np.sin(np.pi * k) + x * q[:, :1] + y * q[:, 1:])
    P = np.array(P)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof * [w, h], axis=0), axis=1))]) / 2 + g.random()
    uv = np.stack([np.broadcast_to(run, (n, 9)), np.broadcast_to((-t * L / 2 + g.random())[:, None], (n, 9))], 2)
    mid = a + d * L * t[:, None] + bend * np.sin(np.pi * t)[:, None]
    c_ = np.ones((n, 9, 4)) * [light, 0, 0, 0]
    c_[:, [1, 2, 3, 4, 5, 6, 7, 8, 0], 0] *= (1 + .05 * g.normal(size=9))
    sheet(s, P, P - mid[:, None], uv=uv, c=c_)
    for e, sg in ((0, -1), (n - 1, 1)) if ends else ():             # its cut ends
        for i in range(8):
            q = np.array([P[e, i], P[e, i + 1], mid[e]])
            s_ = q if np.cross(q[1] - q[0], q[2] - q[0]) @ d * sg > 0 else q[::-1]
            s.tris([s_], [[[.1, .1], [.2, .1], [.15, .2]]], [np.tile(ONE * [light * .9, 1, 1, 1], (3, 1))])


def bent(s, pts, w, seed=0, up=(0, 0, 1), light=1., taper=1.):
    """a timber that grew bent: a knee under a beam"""
    pts, up = np.asarray(pts, float), np.asarray(up, float)
    g = np.random.default_rng(seed)
    n = len(pts)
    if PLAIN[0]:
        d = pts[-1] - pts[0]
        beam_box(s, (pts[0] + pts[-1]) / 2, d, up, np.cross(up, d), [np.linalg.norm(d), w, w])
        return
    d = unit(np.gradient(pts, axis=0))
    y = unit(up - (d @ up)[:, None] * d)
    x = np.cross(y, d)
    c = .26
    prof = np.array([[1, -1], [1, 1 - c], [1 - c, 1], [-1 + c, 1], [-1, 1 - c], [-1, -1], [1, -1]]) / 2 * w
    f = np.linspace(1, taper, n)[:, None, None]
    P = pts[:, None] + (x[:, None] * prof[None, :, :1] + y[:, None] * prof[None, :, 1:]) * f
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))]) / 2 + g.random()
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]) / 2
    k = len(prof)
    sheet(s, P, P - pts[:, None], uv=np.stack([np.broadcast_to(run, (n, k)), np.broadcast_to(-L[:, None], (n, k))], 2), c=np.tile(ONE * [light, 1, 1, 1], (n, k, 1)))


def heaped(s, f, lo, hi, cell, many, seed=0, wisps=None, how_many=0, tall=.2, light=None):
    """a skin round everything where f(p) < 0, with about `many` triangles, the photo laid on from the side each face looks to. wisps: the Shape for loose stalks on it"""
    from scipy.ndimage import gaussian_filter
    from skimage import measure
    import fast_simplification
    cell = cell * 2.6 if PLAIN[0] else cell
    n = np.ceil((np.array(hi) - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    G = np.stack(np.meshgrid(*ax, indexing='ij'), -1)
    v = f(G.reshape(-1, 3)).reshape(n)
    v[[0, -1]] = np.maximum(v[[0, -1]], .01)
    v[:, [0, -1]] = np.maximum(v[:, [0, -1]], .01)
    v[:, :, [0, -1]] = np.maximum(v[:, :, [0, -1]], .01)
    P, T, *_ = measure.marching_cubes(gaussian_filter(v, .5), 0, spacing=(cell,) * 3)
    P = P + lo
    many = many // 8 if PLAIN[0] else many
    if len(T) > many:
        P, T = fast_simplification.simplify(P.astype(np.float32), T.astype(np.int32), 1 - many / len(T), agg=4)
    q = P[T].astype(float)
    nn = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
    e = 0.02
    m = q.mean(1)
    out = (f(m + unit(nn) * e) - f(m - unit(nn) * e)) < 0
    q[out] = q[out][:, ::-1]
    nn[out] *= -1
    keep = np.linalg.norm(nn, axis=1) > 1e-7
    q, nn, m = q[keep], unit(nn[keep]), m[keep]
    a = np.abs(nn)
    k = np.where(a[:, 1] > .62, 1, np.where(a[:, 0] > a[:, 2], 0, 2))
    U = np.array([[2, 1], [0, 2], [0, 1]])[k]
    uv = np.take_along_axis(q, np.repeat(U[:, None], 3, 1), 2) * [.5, -.5]
    c = np.ones((len(q), 3, 4)) * [1, 0, 0, 0]
    if light is not None:
        c[..., 0] = light(q.reshape(-1, 3)).reshape(-1, 3)
    s.tris(q, uv, c)
    if wisps is not None and how_many and not PLAIN[0]:
        g = np.random.default_rng(seed)
        area = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1) * (nn[:, 1] > -.3) * (m[:, 1] > .1)
        for i in g.choice(len(q), how_many, p=area / area.sum()):
            r = np.sort(g.random(2))
            wisp(wisps, q[i][0] * r[0] + q[i][1] * (r[1] - r[0]) + q[i][2] * (1 - r[1]), nn[i], tall * (.6 + .8 * g.random()), g)
    return q


def wisp(s, q, n, long, g, many=4):
    """a few loose stalks that stick out of the hay and hang over: thin, bent once"""
    P, U, C, T = [], [], [], []
    a0 = g.random() * 6.28
    X_ = unit(np.cross(n, [.3, .2, .9]))
    Y_ = np.cross(n, X_)
    for k in range(many):
        a = a0 + k * 6.28 / many + g.normal() * .4
        o = X_ * np.cos(a) + Y_ * np.sin(a)
        l = long * (.6 + .7 * g.random())
        w = unit(np.cross(o, n)) * (.0035 + .002 * g.random())
        m = q + n * l * .42 + o * l * .30
        e = m + (n * .25 + o * .62 - up3(0, .5, 0)) * l * .6
        i, v, f = len(P), g.random(), (.75 + .35 * g.random()) * (.50 + .50 * max(n[1], 0))      # what hangs on a wall is in its shade
        P += [q - n * .02, m - w, m + w, e]
        U += [[v, 0], [v, .1], [v + .02, .1], [v + .01, .2]]
        C += [[f * .7, 0, 0, 0]] + [[f, .5, 0, 0]] * 2 + [[f, 1., 0, 0]]
        T += [[i, i + 2, i + 1], [i + 1, i + 2, i + 3]]
    s.mesh(np.array(P), np.array(T), np.array(U), np.array(C))


def rounded(p, lo, hi, r):
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    q = np.abs(p - (lo + hi) / 2) - (hi - lo) / 2 + r
    return np.linalg.norm(np.maximum(q, 0), axis=1) + np.minimum(q.max(1), 0) - r


def smin(a, b, k=.15):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


# ------------------------------------------------------------ the roof
def roof():
    f = along(X[3], Z, 2.95, 2.85, 8.3, 1.45, 1.35, 1.35, .30, [(0., 2.0, 1.15)], 0., 1.42, 1.15)
    return Hood(f, *((9, 9) if PLAIN[0] else (18, 15)), .40, .05, 71)


def frame(p, r):
    B = p['beam']
    tops = {}
    for i, x in enumerate(X):
        for sg in (-1, 1):
            foot = up3(x, 0, sg * Z)
            k = i * 2 + (sg > 0)
            stone_foot(p, foot, k)
            hewn(B, foot + [0, .30, 0], foot + [.02 * (-1) ** k, TIE - .14, -sg * .03], .30, seed=100 + k, bow=.03, taper=.90, up=(0, 0, 1), n=4, ends=False)
            p.stops.append([foot, .25, None])
        hewn(B, up3(x, TIE, -Z - .15), up3(x, TIE + .02, Z + .15), .27, .30, (0, 1, 0), 120 + i, .025, 1.)
        for sg in (-1, 1):                                             # knees in the frame, grown bent
            a = np.linspace(0, np.pi / 2, 5)
            bent(B, [up3(x, TIE - .16 - 1.15 * (1 - np.sin(t)), sg * (Z - .16 - 1.05 * (1 - np.cos(t)))) for t in a], .17, 140 + i, (1, 0, 0), .92)
    for sg in (-1, 1):                                                 # the plates the rafters stand on. They follow the roof
        for i in range(3):
            a, b = X[i], X[i + 1]
            y = TIE + .28
            hewn(B, up3(a - (.16 if i == 0 else 0), y, sg * Z), up3(b + (.16 if i == 2 else 0), y, sg * Z), .24, .24, (0, 1, 0), 160 + i + 4 * sg, .02, 1., ends=i != 1)
        for i, x in enumerate(X):                                      # and knees along them: the ways in are arches
            for dr in (-1, 1):
                if (i == 0 and dr < 0) or (i == 3 and dr > 0):
                    continue
                t = np.linspace(0, np.pi / 2, 5)
                bent(B, [up3(x + dr * (.14 + 1.0 * (1 - np.cos(k))), TIE + .16 - 1.35 * (1 - np.sin(k)), sg * Z) for k in t], .16, 180 + i, (0, 0, 1), .95)
    R = p['bark']
    for sg in (-1, 1) if not PLAIN[0] else ():                                                # rafters: thin trunks, those of one side between those of the other
        for k, x in enumerate(np.arange(X[0] + .1 + (.47 if sg > 0 else 0), X[3], .94)):
            z = np.array([Z + .02, 2.2, .28])
            y = np.array([r.under(x, sg * q) for q in z]) - .10
            y[0] = max(y[0] - .02, TIE + .42)
            tube(R, np.stack([0 * z + x, y, sg * z], 1), [.075, .068, .05], 5, 2., plain, .06, 200 + k)


def stone_foot(p, m, seed):
    """a post stands on a stone, or it would rot: one block, broad below, its top worn round, and the post goes a hand deep into it"""
    n = 7 if PLAIN[0] else 18
    a = np.linspace(0, 2 * np.pi, n + 1)
    rows = [(.36, -.12), (.355, .04), (.335, .17), (.31, .28), (.275, .345), (.22, .375), (.0, .385)]
    rows = rows[::3] if PLAIN[0] else rows
    P = np.array([[m + up3(np.cos(t) * r, y, np.sin(t) * r) for t in a] for r, y in rows])
    q = P - m
    k = 1 + .30 * (fbm(q * [1, .8, 1] + seed * 3.1, 2.2, 3) - .5) + .10 * np.sign(np.cos(2 * a + seed)) * np.abs(np.cos(2 * a + seed)) ** .5      # rather four sides than round
    P[..., 0], P[..., 2] = m[0] + q[..., 0] * k, m[2] + q[..., 2] * k
    P[:, -1] = P[:, 0]
    run = np.concatenate([[0], np.cumsum([np.hypot(b[0] - c[0], b[1] - c[1]) for b, c in zip(rows, rows[1:])])])
    dark = np.concatenate([.62 + .26 * fbm(P * [1, 1.6, 1] + seed, 5., 3, 8.)[..., None], np.zeros(P.shape[:2] + (3,))], 2)      # worn, not limewashed
    t = 2 if PLAIN[0] else 4                                            # the photo goes round the sides, and lies flat on top
    sheet(p['stone'], P[:t], P[:t] - m - up3(0, .1, 0), uv=np.stack([np.broadcast_to(np.round(6.283 * .33 / 2 * 2) / 2 * a / 6.283, P[:t].shape[:2]), np.broadcast_to(run[:t, None] / 2, P[:t].shape[:2])], 2) + seed * .37, c=dark[:t])
    sheet(p['stone'], P[t - 1:], up3(0, 1, 0), uv=P[t - 1:][..., [0, 2]] / 2 + seed * .37, c=dark[t - 1:])


# ------------------------------------------------------------ the hay
STEPS = [(3.45, .44), (2.70, .86), (1.95, 1.27), (1.20, 1.67)]       # the cut steps: the middle of each along z, and its top
SEAT = (.10, 2.02)                                                    # and the hollow one comes to


def under_roof(r):
    """the inside of the roof over every place, quick"""
    x, z = np.linspace(-7, 7, 57), np.linspace(-5, 5, 41)
    X_, Z_ = np.meshgrid(x, z, indexing='ij')
    from scipy.interpolate import RegularGridInterpolator
    f = RegularGridInterpolator((x, z), r.under(X_.ravel(), Z_.ravel()).reshape(X_.shape), bounds_error=False, fill_value=3.)
    return lambda p: f(p[:, [0, 2]])


def big_hay(p, r):
    """up to the roof. The hay knife went down through it like through bread: clean walls and steps, and everywhere else it bulges"""
    top = under_roof(r)
    x0, x1 = -6.25, -2.42
    def f(q):
        lump = (fbm(q, .9, 3) - .5) * .42 + (fbm(q * [1, 2.6, 1], 1.7, 2, 3.) - .5) * .16      # it lies in layers
        back = rounded(q, [x0, -1., -4.15], [x1, 7.2, -.62], .35)
        back = np.maximum(back, (q[:, 1] - np.minimum(top(q) - .42, 5.3 - .10 * (q[:, 0] + 4.3) ** 2)) * .8)      # as far up as one can throw with a fork
        side = rounded(q, [-4.32, -1., -1.2], [x1, 2.75, 2.75], .28)
        d = smin(back, side, .18)
        cut = 9 + 0 * d
        for z, y in STEPS:
            cut = np.minimum(cut, rounded(q + np.stack([0 * q[:, 0], .05 * np.sin(q[:, 0] * 2.1 + z * 3) ** 2, 0 * q[:, 0]], 1), [x0, -1., -1.], [-4.10, y, z + .40], .13))
        seat = rounded(q, [x0, -1., -1.4], [-4.0, SEAT[1], .86], .12)
        hollow = np.linalg.norm((q - [-5.1, SEAT[1] + .95, -.05]) / [1., 1., .95], axis=1) - 1.02      # where many have sat
        tuft = (fbm(q, 3.6, 2, 13.) - .5) * .11                          # and no wall of it is flat
        d = smin(d + lump + tuft, np.minimum(cut + .45 * lump + tuft * .8, seat + .3 * lump + tuft * .5), .07)
        return np.maximum(d, -hollow * .8) * .8
    SKINS['big'] = heaped(p['hay'], f, [-6.9, -.3, -4.75], [-1.95, 6.0, 4.35], .085, 4200, 5, p['~hay'], 360, .26, lambda v: .86 + .5 * (fbm(v * [1, 3., 1], 1.4, 2, 9.) - .5))
    for z in (-3.6, -2.7, -1.8, -1.1):
        for x in (-5.75, -4.9, -4.05, -3.1):
            p.stops.append([up3(x, 0, z), .55, None])
    for z in (-.4, .4, 1.2, 2.0, 2.25):
        for x in (-3.72, -3.02):
            p.stops.append([up3(x, 2.70, z), .42, 2.70])                   # from the hollow one gets up here too
    return f


def low_hay(p):
    """what is left of last year's: it has slid down from the wall of boards, and somebody has made a bed in it"""
    def f(q):
        x, y, z = q.T
        h = 1.75 * step(-1.15, -3.5, z + .30 * np.sin(x * 1.3)) + .30 * step(-.35, -1.6, z) + .30 * np.sin(x * 1.1 + 1.) * step(-1., -3., z)
        h = h * step(2.25, 2.9, x) * (1 - .42 * step(4.8, 6.0, x)) * (1 - .22 * step(-3.0, -3.7, z))      # lower where only the boards hold it
        h -= .06 * np.exp(-((x - BED[0]) / .7) ** 2) * step(-.3, -.8, z) * step(-3.3, -2.3, z)      # where the sleeper lies
        h -= .22 * step(-.75, .30, z) + .30 * step(2.35, 2.0, x)
        d = (y - h + (fbm(q, 1.1, 3, 5.) - .5) * .34 * step(.3, -.8, z)) * .75
        return np.maximum(np.maximum(d, x - 6.0), -3.71 - z)      # and none of it goes through them
    SKINS['low'] = heaped(p['hay'], f, [1.8, -.25, -4.1], [6.25, 2.6, .55], .08, 1500, 6, p['~hay'], 170, .24, lambda v: .88 + .5 * (fbm(v, 1.4, 2, 9.) - .5))
    return f


BED = (3.75, -1.55)
SKINS = {}                                                       # the triangles of each heap, for the loose stalks in hay_near.py


def boot(p, heel, turn, seed):
    """two of them stick out of the hay, soles to the lane; hay_life.py makes them and the hill over the one who wears them, for they move. It lies on its heel, the toes up and a little
    apart. A worn sole with nails looks at whoever comes"""
    c, s_ = np.cos(turn), np.sin(turn)
    M = np.eye(4)
    M[:3, :3], M[:3, 3] = [[c, 0, s_], [0, 1, 0], [-s_, 0, c]], heel
    V = lambda *a: np.array(a, float)
    torn = seed > 3                                                    # one has a hole, and a big toe of a red sock comes out of it
    T = V(-.014, .247, .070)
    hole = lambda q: np.maximum(np.linalg.norm((q - T)[:, :2] * [1., .85], axis=1) - .021 - .004 * np.sin(np.arctan2(q[:, 1] - T[1], q[:, 0] - T[0]) * 5), .035 - q[:, 2])
    k = lambda q: sd.smin(sd.cone(q, V(.0, .052, -.02), V(.002, .20, -.004), .056, .050), sd.cone(q, V(.002, .20, -.004), V(-.004, .272, .012), .050, .038), .02)
    crease = lambda q: .0035 * np.sin(q[:, 1] * 105 + 9 * q[:, 0]) * np.exp(-((q[:, 1] - .165) / .045) ** 2) * step(.02, -.03, q[:, 2])
    def upper(q):
        leg = sd.cone(q, V(0, .055, -.03), V(0, .060, -.52), .060, .084) + .006 * np.sin(q[:, 2] * 62 + 3 * np.sin(q[:, 1] * 30)) * np.exp(-((q[:, 2] + .13) / .09) ** 2)
        d = np.maximum(sd.smin(k(q), leg, .035) + crease(q) + (fbm(q, 14., 2, 4.) - .5) * .006, q[:, 2] - .056)
        return np.maximum(d, -hole(q)) if torn else d
    def print_(q, by=0.):                                              # the outline of the foot
        e = q * [1, 1, 0]
        return sd.smin(sd.cone(e, V(0, .043, 0), V(.004, .10, 0), .043, .036), sd.cone(e, V(.004, .165, 0), V(-.004, .262, 0), .052, .050), .045) - by
    def slab_(q, z0, z1, by, r=.004):
        w = np.stack([print_(q, by) + r, np.abs(q[:, 2] - (z0 + z1) / 2) - (z1 - z0) / 2 + r], 1)
        return np.linalg.norm(np.maximum(w, 0), axis=1) + np.minimum(w.max(1), 0) - r
    def sole(q):
        d = np.minimum(slab_(q, .052, .066, .010), np.maximum(slab_(q, .060, .086, .006), q[:, 1] - .088))
        d = d + .0025 * np.exp(-((q[:, :2] - [0, .225]) ** 2).sum(1) / .03 ** 2) * (q[:, 2] > .058)      # worn hollow under the ball
        return np.maximum(d, -hole(q)) if torn else d
    def skin(stuff, f, lo, hi, cell, many, light=1.):
        t = Pile()
        heaped(t[stuff], lambda q: f(q), np.array(lo, float), np.array(hi, float), cell, many, light=lambda v: np.full(len(v), light))
        t.of[stuff].u = [u * 2.2 for u in t.of[stuff].u]
        p[stuff].take(t.of[stuff], M)
    skin('cloth:brown', upper, (-.12, -.06, -.56), (.12, .34, .09), .0075, 1000, .95)
    skin('wood', sole, (-.10, -.03, .035), (.10, .34, .10), .0055, 640, .80)
    if torn:
        skin('cloth:red', lambda q: sd.ellipsoid(q, T - [0, .004, .012], (.026, .029, .030)) + (fbm(q, 40., 2) - .5) * .003, (-.06, .19, .01), (.04, .31, .11), .006, 260)
    I = p['iron']
    for a in np.linspace(0, 2 * np.pi, 13)[:-1] if not PLAIN[0] else ():                       # nails round the ball, five in the heel
        for m, r1, r2, z in ((V(0, .222), .034, .062, .0655), (V(0, .044), .026, .026, .0858)):
            q = V(m[0] + np.cos(a) * r1, m[1] + np.sin(a) * r2, z)
            if (torn and hole(q[None])[0] < .012) or (m[1] < .1 and int(a * 2) % 2) or print_(q[None])[0] > -.006:
                continue
            t = Pile()
            turned(t['iron'], [0, 0, 0], [(.0046, -.002), (.0040, .0014), (.0, .0022)], 8, 0)
            R = np.eye(4)
            R[:3, :3], R[:3, 3] = [[1, 0, 0], [0, 0, -1], [0, 1, 0]], q
            I.take(t.of['iron'], M @ R)


def breath():
    """the hill of hay over the sleeper, a piece of its own: the game lets it go up and down. Its own zero lies under its middle"""
    p = Pile()
    def f(q):
        x, y, z = q.T
        h = .40 * np.exp(-np.abs(x / .50) ** 2.) * step(.90, .20, z) * step(-1.25, -.3, z) * (1 + .16 * np.exp(-((z + .15) / .35) ** 2)) - .34 * step(.42, 1.04, np.hypot(x, (z + .15) * .80))      # its rim goes well under the hay it lies in
        return (y - h + (fbm(q + [BED[0], 0, BED[1]], 1.6, 3, 2.) - .5) * .16) * .75
    heaped(p['hay'], f, [-1.1, -.40, -1.5], [1.1, .75, 1.2], .055, 1300, 7)
    return p, up3(BED[0], .22, BED[1])


# ------------------------------------------------------------ the cart
CART = up3(0, 0, -.75)


def stick(s, a, b, r):
    """a thin straight bar with four faces, its ends are in something"""
    tube(s, [a, b], [r, r * .9], 4, 2., plain)


def spoked(p, m, r, spokes, seed=0, wide=.085):
    """a wheel, its axle along x. An odd number of spokes: no two of them make one line"""
    if PLAIN[0]:                                                       # a disc
        q, M = Pile(), np.eye(4)
        turned(q['wood'], [0, 0, 0], [(.0, -wide / 2), (r, -wide / 2), (r, wide / 2), (.0, wide / 2)], 8, 0, False)
        M[:3, :3], M[:3, 3] = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1.]]), m
        q.into(p, M)
        return
    a = np.linspace(0, 2 * np.pi, 17 if r > .6 else 15)
    ring = lambda q, x: np.stack([0 * a + x, np.sin(a) * q, np.cos(a) * q], 1) + m
    w = wide / 2
    P = np.stack([ring(r, -w), ring(r, w)], 1)
    sheet(p['iron'], P, P - m, uv=np.stack([np.tile([0, wide / 2], (len(a), 1)), np.repeat((a * r / 2)[:, None], 2, 1)], 2))
    for sg in (-1, 1):
        F = np.stack([ring(r - .008, sg * w), ring(r - .10, sg * w)], 1)
        sheet(p['wood'], F, up3(sg, 0, 0), uv=np.stack([np.tile([0, .05], (len(a), 1)), np.repeat((a * r / 2)[:, None], 2, 1)], 2))
    I = np.stack([ring(r - .10, -w), ring(r - .10, w)], 1)
    sheet(p['wood'], I, m - I, uv=np.stack([np.tile([0, .05], (len(a), 1)), np.repeat((a * r / 2)[:, None], 2, 1)], 2), c=np.tile(shade(.7), (len(a), 2, 1)))
    for k in range(spokes):
        t = 2 * np.pi * (k + .3) / spokes + seed
        o = up3(0, np.sin(t), np.cos(t))
        tube(p['wood'], [m + o * .10, m + o * (r - .09)], [.036, .030], 4, 2., lambda p_, t_, k_: np.tile(shade(.86 + .14 * (k % 2)), (len(p_), 1)), start=[1, 0, 0], turn=np.pi / 4)
    tube(p['beam'], [m + [-.14, 0, 0], m + [-.05, 0, 0], m + [.05, 0, 0], m + [.14, 0, 0]], [.085, .115, .115, .085], 7, 2., plain, 0, 1, ends=p['end'])


def cart_wood(q, y0):
    for x in (-.52, .52):
        hewn(q['beam'], up3(x, y0 - .10, -1.95), up3(x, y0 - .08, 1.75), .13, .16, (0, 1, 0), 320 + int(x * 10), .01, 1.)
    n = 6
    for k in range(n):                                                 # its floor
        x = (k + .5) / n * 1.34 - .67
        slab(q['pale'], up3(x, y0 + .02, -.10), [1.34 / n - .012, .04, 3.76 + .05 * ((k * 5) % 3)], 0., shade(.72 + .08 * ((k * 7) % 4)))
    for z, r, spokes in ((-1.35, .66, 11), (1.15, .52, 9)):
        tube(q['beam'], [up3(-.98, r, z), up3(.98, r, z)], [.055, .055], 7, 2., plain)
        beam_box(q['beam'], up3(0, (r + y0 - .18) / 2 + .02, z), [1, 0, 0], [0, 1, 0], [0, 0, 1], [1.24, max(y0 - .16 - r, .08) + .10, .18])
        for sg in (-1, 1):
            spoked(q, up3(sg * .86, r, z), r, spokes, seed=z + sg)
            post(q['iron'], up3(sg * 1.01, r + .07, z), up3(sg * 1.01, r - .09, z), .013, 3, 4)
    for sg in (-1, 1):                                                 # the racks: bars side by side between two rails
        lo, hi = lambda z: up3(sg * .70, y0 + .06, z), lambda z: up3(sg * 1.06, y0 + .80, z)
        beam_box(q['wood'], (lo(-1.9) + lo(1.7)) / 2, [0, 0, 1], [0, 1, 0], [1, 0, 0], [3.7, .09, .07])
        tube(q['pale'], [hi(-2.15) + [0, .05, 0], hi(-1.), hi(.6), hi(1.95) + [0, .07, 0]], [.042, .046, .046, .040], 6, 2., plain, .04, 5)
        for z in np.linspace(-1.75, 1.55, 12) if not PLAIN[0] else ():
            stick(q['pale'], lo(z), hi(z) - [0, .02, 0], .020)
    for sg, z in ((-1, -2.0), (1, 1.80)):                              # a high ladder at each end keeps it from sliding off
        for x in (-.50, .50):
            post(q['pale'], up3(x, y0, z), up3(x * 1.1, y0 + 1.55, z + sg * .30), .034, int(x * 10) + 17, 6)
        for k in range(5):
            t = (k + .9) / 5.2
            m = up3(0, y0 + 1.55 * t, z + sg * .30 * t)
            stick(q['pale'], m - [.47 + .05 * t, 0, 0], m + [.47 + .05 * t, 0, 0], .019)
    for sg in (-1, 1):                                                 # the shafts lie down on the floor
        tube(q['pale'], [up3(sg * .34, .56, 1.25), up3(sg * .40, .52, 1.9), up3(sg * .46, .27, 2.9), up3(sg * .43, .05, 3.95)], [.050, .048, .042, .034], 7, 2., plain, .04, 8, close=True)
    post(q['pale'], up3(-.40, .50, 1.95), up3(.40, .50, 1.95), .032, 2, 5)


BED_HIGH = .92                                                    # the floor of the cart
ROPES = (-1.05, .80)


def load(v):
    """how far a place is outside of the load, in the cart's frame: it hangs over the racks and has settled"""
    y0 = BED_HIGH
    x, y, z = v.T
    t = np.clip((y - y0) / 2.35, 0, 1)
    wide = np.interp(t, [0, .25, .45, .75, 1.], [.58, .92, 1.28, 1.18, .62])
    long = np.interp(t, [0, .25, .5, .8, 1.], [1.75, 1.85, 2.18, 1.98, 1.1])
    k = (np.abs(x / wide) ** 3.2 + np.abs((z + .1) / long) ** 3.6) ** (1 / 3.4)
    d = np.maximum((k - 1) * .95, np.maximum(y - (y0 + 2.42 - .30 * x * x - .07 * z * z), y0 + .05 - y))
    for zz in ROPES:                                               # the ropes bite into it
        d = d + .10 * np.exp(-((z - zz) / .10) ** 2) * step(y0 + .5, y0 + 1.4, y)
    return (d + (fbm(v, 1.0, 3, 6.) - .5) * .42 + (fbm(v * [1, 2.6, 1], 1.8, 2, 7.) - .5) * .14) * .7


def load_ropes():
    """from rail to rail over the load, each lies on the hay"""
    out = []
    for zz in ROPES:
        line = []
        for a in np.linspace(-.10, np.pi + .10, 16):
            o = up3(np.cos(a), np.sin(a), 0)
            t = np.linspace(.3, 2.6, 120)
            v = up3(0, BED_HIGH + .75, zz) + t[:, None] * o
            line.append(v[np.flatnonzero(load(v) < 0)[-1]] + o * .030)
        for sg, k in ((1, 0), (-1, -1)):                             # down there it goes over the rail
            line[k] = up3(sg * max(abs(line[k][0]), 1.09), line[k][1], zz)
        out.append(np.array([up3(1.115, BED_HIGH + .79, zz)] + line[1:-1] + [up3(-1.115, BED_HIGH + .79, zz)]))
    return out


def cart(p):
    """the load of the cart and what feet run into. Its wood is in hay_near.py; from far away it is a box on wheels"""
    q = Pile()
    if PLAIN[0]:
        plain_cart(q)
    SKINS['load'] = heaped(q['hay'], load, [-1.75, .8, -2.7], [1.75, 3.7, 2.45], .09, 2600, 8, q['~hay'], 60, .28, lambda v: (.88 + .5 * (fbm(v * [1, 3, 1], 1.4, 2, 9.) - .5))) + CART
    M = np.eye(4)
    M[:3, 3] = CART
    q.into(p, M)
    for z in (-2.05, -1.2, -.35, .5, .9):
        p.stops.append([CART + [-.42, 0, z], .72, None]), p.stops.append([CART + [.42, 0, z], .72, None])
    for sg in (-1, 1):
        p.stops.append([CART + [sg * .42, 0, 1.75], .22, None])
        p.stops.append([CART + [sg * .42, .12, 2.2], CART + [sg * .44, -.05, 3.85], .10])


def plain_cart(q):
    """from far away: the load, a box and four wheels"""
    beam_box(q['wood'], up3(0, 1.05, -.1), [1, 0, 0], [0, 1, 0], [0, 0, 1], [1.5, .5, 3.8])
    for z, r in ((-1.35, .66), (1.15, .52)):
        for sg in (-1, 1):
            m, M = Pile(), np.eye(4)
            turned(m['wood'], [0, 0, 0], [(.0, -.04), (r, -.04), (r, .04), (.0, .04)], 8, 0, False)
            M[:3, :3], M[:3, 3] = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1.]]), up3(sg * .86, r, z)
            m.into(q, M)


LANTERN = (1.35, TIE + .16, Z)
PERCH = [(5.62, 1.55, 1.50), (5.28, 1.12, 1.50), (4.94, .68, 1.50)]     # the three bars hens sleep on: x, y, the middle along z


def boards(p):
    if PLAIN[0]:
        beam_box(p['wood'], up3(4., .65, -Z - .02), [1, 0, 0], [0, 1, 0], [0, 0, 1], [3.7, 1.35, .04]), beam_box(p['wood'], up3(X[3] + .05, .58, -1.3), [0, 0, 1], [0, 1, 0], [1, 0, 0], [4.5, 1.2, .04])
        return
    """a wall of boards as high as the hip at the back of the right bay and beside the nests: it keeps the hay in. Its rail lies behind the boards, nobody sees it cross them"""
    g = np.random.default_rng(12)
    def row(a, b, high):
        a, b = np.asarray(a, float), np.asarray(b, float)
        L = np.linalg.norm(b - a)
        n = int(L / .25)
        d = (b - a) / L
        for k in range(n):
            m = a + d * (k + .5) * L / n
            h = high + .10 * g.normal() * .6
            beam_box(p['wood'], m + [0, h / 2 - .06, 0], [0, 1, 0], d, np.cross(d, [0, 1, 0]), [h + .12, L / n - .015 - .02 * g.random(), .035], shade(.72 + .28 * g.random()))
    row([X[2] + .25, 0, -Z - .02], [X[3] - .2, 0, -Z - .02], 1.35)
    row([X[3] + .05, 0, -Z + .25], [X[3] + .05, 0, .98], 1.20)
    for x in np.arange(2.6, 5.9, .5):
        p.stops.append([up3(x, 0, -Z - .02), .22, None])
    for z in np.arange(-3.4, .9, .45):
        p.stops.append([up3(X[3] + .05, 0, z), .20, None])


def stops(p):
    """what feet run into of the things in hay_near.py"""
    for z in (-.35, .15, .65):
        p.stops.append([up3(5.55, 0, z), .34, None])                  # nests
    for z in (.75, 1.25, 1.75, 2.25):
        p.stops.append([up3(5.3, 0, z), .42, None])                   # the hens' ladder
    p.stops.append([up3(5.97, 0, .60), .14, None]), p.stops.append([up3(5.97, 0, 2.40), .14, None])      # and its stakes
    p.stops.append([up3(-3.35, 0, 3.35), .24, None])                  # the ladder
    p.stops.append([up3(4.55, 0, -.40), .20, .42])                    # a stool
    p.stops.append([up3(3.05, 0, 1.75), .28, .15])                    # the stone with water
    p.stops.append([up3(4.45, 0, 3.15), .28, None]), p.stops.append([up3(4.98, 0, 3.28), .25, None])      # sacks
    p.stops.append([up3(3.10, 0, 3.32), .25, .22])                    # a basket


def floor(p):
    """trodden earth a hand above the field, hay on it where the cart is loaded, and it runs out into the grass"""
    nx, nz = (9, 7) if PLAIN[0] else (23, 17)
    u, v = np.linspace(-1, 1, nx), np.linspace(-1, 1, nz)
    U, V = np.meshgrid(u, v, indexing='ij')
    k = np.maximum(np.abs(U), np.abs(V))
    r = 1 + .035 * np.sin(5 * np.arctan2(V, U) + 1) + .03 * np.sin(9 * np.arctan2(V, U))
    x, z = U * 7.3 * (1 - .10 * V ** 2) * r, V * 5.1 * (1 - .06 * U ** 2) * r
    q = np.stack([x, 0 * x, z], 2)
    w = fbm(q.reshape(-1, 3), .8, 3, 11.).reshape(nx, nz)
    y = .02 + .05 * (w - .5) - .34 * step(.86, 1.0, k)
    y -= .03 * (np.exp(-((np.abs(x) - .86) / .16) ** 2)) * step(-4., -1., z)      # where wheels went in and out
    q[..., 1] = y
    far = lambda x0, z0, a, b: np.hypot(np.maximum(np.abs(x - x0) - a, 0), np.maximum(np.abs(z - z0) - b, 0))      # metres from a pile
    fell = np.exp(-np.minimum(np.minimum(far(-4.3, -.5, 1.9, 4.2), far(4.1, -2.2, 1.9, 2.0)), far(0, -.9, 1.3, 2.3)) / .75)      # most lies where it fell down
    hay = .16 + 1.5 * (w - .45) + .85 * fell - .25 * np.exp(-((x - 3.6) / 1.5) ** 2 - ((z - 2.3) / 1.3) ** 2)      # the hens keep their corner bare
    c = np.stack([.95 + .1 * (w - .5), np.clip(hay, 0, 1) * step(1., .84, k), step(.80, .97, k), 0 * w], 2)
    sheet(p[EARTH], q, up3(0, 1, 0), uv=q[..., [0, 2]] / 2, c=c)
    if not PLAIN[0]:
        from scipy.interpolate import LinearNDInterpolator
        SKINS['floor'] = LinearNDInterpolator(q[..., [0, 2]].reshape(-1, 2), np.stack([y, c[..., 1]], 2).reshape(-1, 2), -1.)


def on_floor(x, z):
    """how high it is there, and how much hay lies on it"""
    return SKINS['floor'](x, z)


def skins(p):
    return SKINS['big'], SKINS['low'], SKINS['load']


def outside(h):
    return barn()


def barn():
    p, r = Pile(), roof()
    r.thatch(p, rows=4, seed=71, cap=.55, lift=.10, rafters=0, fine=.6)
    p.low.append(np.stack([r.inn[:, 0], r.inn[:, -1]], 1).reshape(-1, 3))
    frame(p, r)
    big_hay(p, r), low_hay(p)
    cart(p), boards(p), stops(p)
    floor(p)
    if not PLAIN[0]:                                                   # one lantern, over the way in, a good way from the hay
        m = up3(*LANTERN)                                             # its iron and glass are in hay_near.py
        p.lamps.append((m - [-.3, 1.7, .5], 1.5))                      # it hangs high: what the straw throws back lights the floor
    return p


def climb(cell=.25):
    """how high the hay is under one's feet, for house_hay.json: every step cut into it, the bed, and the one who sleeps in it"""
    p, r = Pile(), roof()
    big, low = big_hay(p, r), low_hay(p)
    x, z = np.arange(-6.5, 6.51, cell), np.arange(-4.25, 4.01, cell)
    X_, Z_ = np.meshgrid(x, z)
    top = np.zeros(X_.shape)
    for y in np.arange(0, 2.9, .03):
        q = np.stack([X_.ravel(), 0 * X_.ravel() + y, Z_.ravel()], 1)
        inside = np.where(q[:, 0] < -1.9, big(q), np.where((q[:, 0] > 2.0) & (q[:, 2] < -.05), low(q), 9.)) < 0
        top[inside.reshape(X_.shape)] = y
    on = np.hypot((X_ - BED[0]) / .45, (Z_ - BED[1] + .2) / .8) < 1
    top = np.where(on, np.maximum(top, .55), np.where(top < .05, 0, top))
    return dict(x=float(x[0]), z=float(z[0]), cell=cell, wide=len(x), long=len(z), high=[round(float(v), 2) for v in top.ravel()])


if __name__ == '__main__':                                         # after a change of the hay:  python house_hay.py
    json.dump(dict(inside=[12.0, 7.5], wall=.2, walls_high=3.4, open=True, openings=[], stands=.2, posts=True, patch=climb()), open(FILE, 'w'), separators=(', ', ': '))

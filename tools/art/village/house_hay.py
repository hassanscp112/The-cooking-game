"""The village's hay barn: a big hood of straw on eight hewn posts, open on all sides. In its own frame: x along it, +z to the garden lane, zero on its floor.
Three bays: on the left the hay up to the roof, cut into steps with the hay knife, so that one can climb it; in the middle the loaded cart, drawn in from the lane; on the right the
rest of last year's hay, somebody asleep in it, tools, nests and the ladder the hens sleep on.
No crosses: a tie lies on a post and ends there, the rafters of both sides meet in turns and under them runs no beam along the ridge, wheels have an odd number of spokes."""
import json
import os

import numpy as np

import plan as at
import sdfkit as sd
from craft import basket, bucket, ladder, lid, plain, rope, sack, shade, small, turned
from houses import along, blades, hood, lantern, up3
from kit import Noise, step, stone, tube, unit
from shapes import ONE, PLAIN, Hood, Pile, beam_box, post, quad, sheet, slab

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
        w = unit(np.cross(o, n)) * (.008 + .006 * g.random())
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
            hewn(B, foot + [0, .36, 0], foot + [.02 * (-1) ** k, TIE - .14, -sg * .03], .30, seed=100 + k, bow=.03, taper=.90, up=(0, 0, 1), n=4, ends=False)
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


@small
def stone_foot(p, m, seed):
    """a post stands on a stone, or it would rot: broad below, a neck, and a flat cap"""
    turned(p['stone'], m, [(.29, -.1), (.23, .24), (.30, .27), (.28, .37)], 7, seed * .7, False, .05, seed)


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
            cut = np.minimum(cut, rounded(q, [x0, -1., -1.], [-4.10, y, z + .40], .09))
        seat = rounded(q, [x0, -1., -1.4], [-4.0, SEAT[1], .86], .12)
        hollow = np.linalg.norm((q - [-5.1, SEAT[1] + .95, -.05]) / [1., 1., .95], axis=1) - 1.02      # where many have sat
        d = smin(d + lump, np.minimum(cut + .35 * lump, seat + .3 * lump), .07)
        return np.maximum(d, -hollow * .8) * .8
    q = heaped(p['hay'], f, [-6.9, -.3, -4.75], [-1.95, 6.0, 4.35], .11, 1600, 5, p['~hay'], 360, .26, lambda v: .86 + .5 * (fbm(v * [1, 3., 1], 1.4, 2, 9.) - .5))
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
        h = h * step(2.25, 2.9, x) * (1 - .25 * step(5.1, 6.1, x))
        h -= .16 * np.exp(-((x - BED[0]) / .55) ** 4) * step(-.3, -.8, z) * step(-3.3, -2.3, z)      # where the sleeper lies
        return (y - h + (fbm(q, 1.1, 3, 5.) - .5) * .34) * .75
    heaped(p['hay'], f, [2.0, -.25, -4.1], [6.25, 2.6, -.05], .10, 640, 6, p['~hay'], 170, .24, lambda v: .88 + .5 * (fbm(v, 1.4, 2, 9.) - .5))
    return f


BED = (3.75, -1.55)


def boot(p, heel, turn, seed):
    """two of them stick out of the hay, soles to the lane; hay_life.py makes them and the hill over the one who wears them, for they move. It lies on its heel, the toes up and a little apart. A patched sole looks at whoever comes"""
    from kit import stone
    c, s_ = np.cos(turn), np.sin(turn)
    R = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
    W = lambda x, y, z: heel + R @ np.array([x, y, z])
    L = p['cloth:brown']
    # the leg, back into the hay
    tube(L, [W(0, .05, -.52), W(0, .06, -.30), W(0, .05, -.10), W(0, .04, .0)], [.085, .088, .078, .070], 8, 2., plain, .04, seed)
    # the foot stands up from the heel
    tube(L, [W(0, .02, -.04), W(0, .10, -.02), W(0, .20, .0), W(0, .27, .015), W(0, .31, .02)], [[.060] * 8, [.070] * 8, [.066] * 8, [.060] * 8, [.03] * 8], 8, 2., plain, .03, seed + 1, close=True)
    a = np.linspace(0, 2 * np.pi, 13)
    e = np.array([W(.058 * np.cos(t) * (1 - .18 * np.sin(t - .5)), .145 + .185 * np.sin(t), .075 + .012 * np.sin(t)) for t in a])      # the sole
    m = e[:-1].mean(0)
    o = R @ np.array([0, .05, 1.])
    for i in range(12):
        q = np.array([m, e[i], e[i + 1]])
        p['pale'].tris([q if np.cross(q[1] - q[0], q[2] - q[0]) @ o > 0 else q[::-1]], [[[.5, .5], [.5 + .1 * np.cos(a[i]), .5 + .2 * np.sin(a[i])], [.5 + .1 * np.cos(a[i + 1]), .5 + .2 * np.sin(a[i + 1])]]], [np.tile(shade(.8), (3, 1))])
        quad(p['cloth:dark'], [e[i], e[i + 1], e[i + 1] - o * .035, e[i] - o * .035], [[0, 0], [.03, 0], [.03, .02], [0, .02]], shade(.6), e[i] - m)
    if seed > 3:                                                      # one has a hole, and a big toe of a red sock comes out of it
        stone(p['cloth:red'], W(-.012, .245, .085), np.array([.055, .06, .05]), 5, .5, None, .0, 12)


def breath():
    """the hill of hay over the sleeper, a piece of its own: the game lets it go up and down. Its own zero lies under its middle"""
    p = Pile()
    def f(q):
        x, y, z = q.T
        h = .50 * np.exp(-np.abs(x / .47) ** 3.2) * step(.80, .30, z) * step(-1.05, -.5, z) * (1 + .22 * np.exp(-((z + .15) / .35) ** 2))
        return (y - h + (fbm(q + [BED[0], 0, BED[1]], 1.6, 3, 2.) - .5) * .16) * .75
    heaped(p['hay'], f, [-.8, -.12, -1.1], [.8, .9, .95], .07, 260, 7)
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


def cart(p):
    """a hay cart with two pairs of wheels, its sides are racks that lean outwards. The load is higher than whoever loaded it"""
    q, W, B = Pile(), Pile, None
    y0 = .92
    if PLAIN[0]:
        plain_cart(q)
    else:
        cart_wood(q, y0)
    c = CART
    def f(v):                                                          # the load: it hangs over the racks and has settled
        x, y, z = v.T
        t = np.clip((y - y0) / 2.35, 0, 1)
        wide = np.interp(t, [0, .25, .45, .75, 1.], [.60, 1.02, 1.30, 1.18, .62])
        long = np.interp(t, [0, .25, .5, .8, 1.], [1.75, 1.85, 2.18, 1.98, 1.1])
        k = (np.abs(x / wide) ** 3.2 + np.abs((z + .1) / long) ** 3.6) ** (1 / 3.4)
        d = np.maximum((k - 1) * .95, np.maximum(y - (y0 + 2.42 - .30 * x * x - .07 * z * z), y0 + .05 - y))
        for zz in ROPES:                                               # the ropes bite into it
            d = d + .10 * np.exp(-((z - zz) / .10) ** 2) * step(y0 + .5, y0 + 1.4, y)
        return (d + (fbm(v, 1.0, 3, 6.) - .5) * .42 + (fbm(v * [1, 2.6, 1], 1.8, 2, 7.) - .5) * .14) * .7
    ROPES = (-1.05, .80)
    F = heaped(q['hay'], f, [-1.75, .8, -2.7], [1.75, 3.7, 2.45], .09, 900, 8, q['~hay'], 230, .28, lambda v: (.88 + .5 * (fbm(v * [1, 3, 1], 1.4, 2, 9.) - .5)))
    if not PLAIN[0]:
        for zz in ROPES:                                              # each lies on the hay from rail to rail
            line = []
            for a in np.linspace(-.12, np.pi + .12, 14):
                o = up3(np.cos(a), np.sin(a), 0)
                t = np.linspace(.3, 2.6, 70)
                v = up3(0, y0 + .75, zz) + t[:, None] * o
                i = np.flatnonzero(f(v) > 0)
                line.append(v[i[0]] + o * .012)
            line = np.array(line)
            ends = [up3(1.07, y0 + .80, zz)], [up3(-1.07, y0 + .80, zz)]
            tube(q['cloth:brown'], np.concatenate([ends[0], line, ends[1]]), np.full(16, .017), 3, 2., plain)
    fork(q, up3(.42, 3.95 - .1, .15), up3(.30, 2.75, .02), 1)      # stuck in on top, as one stops for the day
    for z in (-1.35, 1.15) if not PLAIN[0] else ():                    # stones under the wheels
        slab(q['field'], up3(.86, .06, z + .50), [.22, .16, .13], .3), slab(q['field'], up3(-.86, .06, z - .52), [.24, .15, .13], -.2)
    M = np.eye(4)
    M[:3, 3] = c
    q.into(p, M)
    for z in (-2.05, -1.2, -.35, .5, .9):
        p.stops.append([c + [-.42, 0, z], .72, None]), p.stops.append([c + [.42, 0, z], .72, None])
    for sg in (-1, 1):
        p.stops.append([c + [sg * .42, .12, 2.2], c + [sg * .44, -.05, 3.85], .10])


# ------------------------------------------------------------ tools
@small
def fork(p, a, b, seed=0):
    """a branch that grew with three teeth, peeled and bent over steam. From the end of its handle to where the teeth begin"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    f = unit(b - a)
    sd_ = unit(np.cross(f, [.3, .1, 1.]))
    o = np.cross(sd_, f)
    post(p['pale'], a, b, .021, seed + 3, 6)
    for k, s in enumerate((-1, 0, 1)):
        tube(p['pale'], [b - f * .05, b + f * .10 + sd_ * .075 * s, b + f * .30 + sd_ * .115 * s + o * .03, b + f * .52 + sd_ * .11 * s + o * .10], [.019, .017, .013, .004], 5, 2., plain)


@small
def rake(p, a, b, seed=0, side=(1, 0, 0)):
    """a hay rake: the head at b sits on the end of the handle, with wooden pegs"""
    a, b, side = np.asarray(a, float), np.asarray(b, float), unit(np.asarray(side, float))
    f = unit(b - a)
    post(p['pale'], a, b, .018, seed, 6)
    o = unit(np.cross(side, f))
    beam_box(p['pale'], b, side, f, o, [.74, .05, .055], shade(.85))
    for k in range(9):
        m = b + side * (k - 4) * .082
        tube(p['pale'], [m, m + o * .12], [.010, .006], 4, 2., plain)


@small
def scythe(p, m, seed=0):
    """hangs by its bent wood from a peg, blade down and turned to the post"""
    m = np.asarray(m, float)
    pts = m + np.array([[0, .10, 0], [.02, -.25, .0], [.06, -.65, .01], [.05, -1.05, .02], [-.02, -1.45, .02]])
    tube(p['pale'], pts, [.020, .022, .022, .022, .024], 6, 2., plain, .03, seed, close=True)
    for q, l in ((pts[1], .13), (pts[2] + [0, -.1, 0], .14)):
        post(p['pale'], q, q + up3(.02, .03, l), .014, 3, 5)
    t = np.linspace(0, 1, 9)
    e = pts[-1] + np.stack([-.02 + .74 * t, -.05 + .10 * t - .26 * t ** 2, .02 + 0 * t], 1)
    w = .085 * (1 - t ** 3) + .004
    P = np.stack([e, e - np.stack([.10 * w / .085 * 0 * t, w, 0 * t], 1)], 1)
    sheet(p['iron'], P + [0, 0, .004], up3(0, 0, 1)), sheet(p['iron'], P - [0, 0, .004], up3(0, 0, -1), c=np.tile(shade(.8), (9, 2, 1)))


@small
def hay_knife(p, m, turn):
    """a broad blade with a handle across its shoulder, pushed into the hay where the last piece was cut"""
    m = np.asarray(m, float)
    c, s_ = np.cos(turn), np.sin(turn)
    R = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
    W = lambda x, y, z=0.: m + R @ np.array([x + .12 * y, y, z])
    for sg in (-1, 1):
        q = [W(-.02, -.10, .004 * sg), W(.17, -.10, .004 * sg), W(.17, .26, .004 * sg), W(-.02, .32, .004 * sg)]
        quad(p['iron'], q, [[0, 0], [.1, 0], [.1, -.2], [0, -.2]], ONE, R @ np.array([0, 0, sg]))
    post(p['iron'], W(-.01, .30), W(-.03, .50), .013, 1, 5)
    tube(p['pale'], [W(-.03, .48), W(-.10, .52), W(-.24, .53)], [.020, .021, .019], 6, 2., plain, .02, 2, close=True)


@small
def nests(p):
    """three nests in a row along the boards on the right, each with a roof of its own: hens want to be alone for it"""
    x, w = 5.55, .46
    B = p['pale']
    for k in range(4):
        z = -.72 + k * w + .18
        beam_box(B, up3(x, .62, z), [0, 1, 0], [1, 0, 0], [0, 0, 1], [.56, .42, .025], shade(.75))
    beam_box(B, up3(x, .36, .15), [0, 0, 1], [1, 0, 0], [0, 1, 0], [w * 3 + .04, .44, .035], shade(.8))
    beam_box(B, up3(x + .21, .62, .15), [0, 0, 1], [0, 1, 0], [1, 0, 0], [w * 3, .54, .02], shade(.6))
    beam_box(B, up3(x - .21, .42, .15), [0, 0, 1], [0, 1, 0], [1, 0, 0], [w * 3 + .03, .10, .025], shade(.95))
    s = unit(up3(-.46, -.17, 0))
    for k in range(3):
        beam_box(p['wood'], up3(x, .955 + .012 * (k % 2), .15 + (k - 1) * w), [0, 0, 1], s, np.cross([0, 0, 1], s), [w - .01, .58, .03], shade(.8 + .1 * k))
    for sx in (-.17, .17):
        for z in (-.5, .8):
            post(p['beam'], up3(x + sx, 0, z), up3(x + sx, .36, z), .035, int(z * 7) + 20, 5)
    p.stops.append([up3(x, 0, -.35), .34, None]), p.stops.append([up3(x, 0, .15), .34, None]), p.stops.append([up3(x, 0, .65), .34, None])
    if PLAIN[0]:
        return
    from kit import stone
    for k in range(3):
        m = up3(x - .01, .385, -.72 + (k + .5) * w + .18)
        turned(p['hay'], m, [(.20, .0), (.19, .08), (.09, .05), (.0, .04)], 8, k, False, .10, k)
        for j in range(5):
            wisp(p['~hay'], m + up3(-.12 - .04 * (j % 2), .09, (j - 2) * .06), unit(up3(-.5, .8, .1 * j)), .15, np.random.default_rng(k * 9 + j))
        for j, (a, b) in enumerate((((-.03, .02), (.04, -.03), (.02, .05)), ((-.02, -.03), (.03, .03)), ())[k]):      # in the third one somebody sits
            stone(p['plaster:cream' if (j + k) % 2 else 'plaster:onion'], m + [a, .055, b], np.array([.048, .046, .060]), j + k * 3, .5, None, 0., 10)


PERCH = [(5.62, 1.55, 1.50), (5.28, 1.12, 1.50), (4.94, .68, 1.50)]     # the three bars hens sleep on: x, y, the middle along z
PERCH_LONG = 1.7


@small
def roost(p):
    """a broad ladder leans on the last posts: whoever comes first in the evening gets the highest bar"""
    for z in (.70, 2.30):
        hewn(p['pale'], up3(4.52, .02, z), up3(5.86, 1.80, z), .075, .09, (0, 0, 1), int(z * 10) + 5, .01, 1.)
    for i, (x, y, z) in enumerate(PERCH):
        tube(p['bark'], [up3(x - .02, y - .02, z - .80), up3(x, y - .035, z), up3(x - .02, y - .02, z + .80)], [.026, .029, .025], 6, 2., plain, .08, i, close=True)
    for z in (.75, 1.25, 1.75, 2.25):
        p.stops.append([up3(5.3, 0, z), .42, None])


def plain_cart(q):
    """from far away: the load, a box and four wheels"""
    beam_box(q['wood'], up3(0, 1.05, -.1), [1, 0, 0], [0, 1, 0], [0, 0, 1], [1.5, .5, 3.8])
    for z, r in ((-1.35, .66), (1.15, .52)):
        for sg in (-1, 1):
            spoked(q, up3(sg * .86, r, z), r, 9)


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


def loaf(p, m, r, turn, seed):
    """somebody's bread, with three cuts side by side"""
    q = Pile()
    stone(q['plaster:onion'], up3(0, r * .55, 0), np.array([2.9, 1.35, 1.9]) * r, seed + 70, 1., None, 0., 14)
    for k in (-1, 0, 1):
        tube(q['plaster:cream'], [up3(k * r * .55 - .02, r * 1.02, -r * .55), up3(k * r * .55, r * 1.16, 0), up3(k * r * .55 + .02, r * 1.02, r * .55)], [.006, r * .13, .006], 4, 2., plain)
    M, c, s = np.eye(4), np.cos(turn), np.sin(turn)
    M[:3, :3], M[:3, 3] = [[c, 0, s], [0, 1, 0], [-s, 0, c]], m
    q.into(p, M)


@small
def things_(p):
    """what people left here today"""
    from kit import stone
    # by the front post between cart and right bay: fork and rake lean on it, the sleeper's hood hangs from a peg
    q = up3(X[2], 0, Z)
    fork(p, q + [.52, .02, .10], q + [.24, 1.50, -.02], 5)
    rake(p, q + [.30, .02, -.75], q + [.19, 1.78, -.13], 6, unit(up3(.25, 0, 1.)))
    peg = q + [.02, 1.86, .16]
    post(p['pale'], peg - [0, .02, .02], peg + [0, .04, .13], .015, 4, 4)
    hood(p, peg + [0, .02, .10], up3(1, 0, 0), .80, 'sage', (0, 0, 1), True)
    # the scythe on the last post
    q = up3(X[3], 0, Z)
    peg = q + [-.10, 1.95, .16]
    post(p['pale'], peg - [0, .02, .02], peg + [0, .05, .12], .015, 5, 4)
    scythe(p, peg + [0, -.02, .07], 7)
    # a rope over a peg on the cart's side of the left post
    q = up3(X[1], 0, Z)
    peg = q + [.16, 1.70, 0]
    post(p['pale'], peg - [.03, 0, 0], peg + [.13, .04, 0], .016, 6, 4)
    for k in range(3):
        a = np.linspace(0, 2 * np.pi, 10)
        tube(p['cloth:brown'], np.stack([0 * a + peg[0] + .035 + .022 * k, peg[1] - .19 - .012 * k + (.20 + .012 * k) * np.cos(a), peg[2] + (.085 + .008 * k) * np.sin(a)], 1), np.full(10, .014), 3, 2., plain, start=[1, 0, 0])
    ladder(p, up3(-3.35, 0, 3.42), up3(-3.35, 2.98, 2.82), .42, 9, (6,), 12)
    p.stops.append([up3(-3.35, 0, 3.35), .24, None])
    hay_knife(p, up3(-4.72, 1.67, 1.18), .4)
    # a meal nobody finished: a stool, a cloth, bread, a jug
    m = up3(4.55, 0, -.42)
    turned(p['wood'], m, [(.17, .34), (.18, .36), (.18, .40), (.0, .405)], 9, 0, False)
    for a in (.4, 2.5, 4.6):
        post(p['wood'], m + up3(np.cos(a) * .19, 0, np.sin(a) * .19), m + up3(np.cos(a) * .10, .36, np.sin(a) * .10), .020, 3, 5)
    loaf(p, m + [.03, .405, .02], .085, .7, 4)
    turned(p['clay'], m + [.30, 0, .16], [(.06, 0), (.10, .07), (.105, .13), (.06, .20), (.05, .24), (.062, .26), (.045, .26), (.04, .18)], 9, 1, False)
    p.stops.append([m, .20, .42])
    # what the hens get: a hollow stone with water, a sack that has a hole
    m = up3(3.05, 0, 1.75)
    turned(p['stone'], m, [(.26, -.05), (.27, .10), (.24, .13), (.18, .13), (.13, .06), (.0, .055)], 9, .3, False, .05, 4)
    lid(p['iron:blue'], m, .172, .105, 9, .3)
    p.stops.append([m, .27, .13])
    m, a = up3(4.45, 0, 3.15), .27                                     # one stands open, its rim rolled down
    turned(p['sack'], m, [(a * .92, 0), (a * 1.08, .09), (a * 1.04, .26), (a * .90, .43), (a * .98, .47), (a * .93, .51), (a * .78, .49), (a * .70, .42)], 10, .4, False, .07, 4, (.05, .03))
    lid(p['straw'], m + [.02, 0, .01], a * .80, .43, 9, .2, .85)
    m, a = up3(4.98, 0, 3.28), .24                                     # and one is tied
    turned(p['sack'], m, [(a * .95, 0), (a * 1.12, .08), (a * 1.06, .22), (a * .80, .36), (a * .34, .43), (a * .26, .46), (a * .52, .54), (a * .46, .56), (a * .10, .50)], 10, 1.1, False, .10, 9, (-.10, .06))
    turned(p['cloth:brown'], m, [(a * .32, .435), (a * .40, .455), (a * .32, .475)], 7, 0, False, 0., 0, (-.10, .06))
    p.stops.append([up3(4.45, 0, 3.15), .28, None]), p.stops.append([up3(4.98, 0, 3.28), .25, None])
    g = np.random.default_rng(3)
    for k in range(16):                                               # it runs out
        a, r = g.normal() * .7 + 1.9, .24 + .34 * g.random() ** .7
        stone(p['straw'], up3(4.45 + np.cos(a) * r, .012, 3.15 + np.sin(a) * r), np.array([.024, .016, .018]), k, .5, None, 0., 6)
    bucket(p, up3(2.62, 0, 2.55), .15, .27, 3)
    basket(p, up3(3.10, 0, 3.32), .24, .20, None, 4)
    turned(p['hay'], up3(3.10, .12, 3.32), [(.20, 0), (.16, .06), (.0, .05)], 9, 0, False, .1, 3)
    for j, (a, b) in enumerate(((-.05, .02), (.05, -.04), (.02, .07), (-.02, -.08), (.09, .05))):      # collected this morning
        stone(p['plaster:cream' if j % 2 else 'plaster:onion'], up3(3.10 + a, .165, 3.32 + b), np.array([.048, .046, .060]), j + 30, .5, None, 0., 10)
    p.stops.append([up3(3.10, 0, 3.32), .25, .22])
    # swallows have built on a tie. One sees only their tails
    for z, sg, n in ((-1.1, 1, 2), (.9, -1, 1)):
        m = up3(X[2] - .15, TIE + .02, z)
        turned(p['earth'], m, [(.02, -.17), (.07, -.13), (.10, -.05), (.105, .02), (.085, .02), (.0, -.03)], 7, z, False, .10, 5)
        for j in range(n):
            o = unit(up3(-.8, .42, (j - (n - 1) / 2) * 1.1))
            s_ = unit(np.cross(o, [0, 1, 0]))
            for e in (-1, 1):
                a = m + o * .05 + [0, .03, 0]
                quad(p['cloth:char'], [a - s_ * .012 * e, a + s_ * .022 * e, a + o * .20 + s_ * .060 * e, a + o * .09 + s_ * .004 * e], [[0, 0], [.02, 0], [.02, .08], [0, .06]], ONE)
                quad(p['cloth:char'], [a - s_ * .012 * e, a + o * .09 + s_ * .004 * e, a + o * .20 + s_ * .060 * e, a + s_ * .022 * e], [[0, 0], [0, .06], [.02, .08], [.02, 0]], shade(.7))
    # hay on the ties, where the fork threw it, and hanging from the knees
    for x, z, w in ((X[1], 1.9, .5), (X[1], -.6, .4), (X[2], -2.4, .5)):
        for j in range(16):
            o = up3((g.random() - .5) * .30, TIE + .14 - .02 * g.random(), z + (g.random() - .5) * 2 * w)
            wisp(p['~hay'], [x + o[0], o[1], o[2]], unit(up3(g.normal() * .8, .35, g.normal() * .3)), .34, g)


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
        g = np.random.default_rng(15)
        n = 0
        while n < 150:
            i, j = g.integers(3, nx - 3), g.integers(3, nz - 3)
            if c[i, j, 1] > .35 * g.random() + .15:
                wisp(p['~hay'], q[i, j] + up3(g.normal() * .15, .0, g.normal() * .15), up3(0, 1, 0), .10 + .10 * g.random(), g, 3)
                n += 1


def outside(h):
    return barn()


def barn():
    p, r = Pile(), roof()
    r.thatch(p, rows=4, seed=71, cap=.55, lift=.10, rafters=0, fine=.6)
    p.low.append(np.stack([r.inn[:, 0], r.inn[:, -1]], 1).reshape(-1, 3))
    frame(p, r)
    big_hay(p, r), low_hay(p)
    cart(p), boards(p), nests(p), roost(p), things_(p)
    floor(p)
    if not PLAIN[0]:                                                   # one lantern, over the way in, a good way from the hay
        m = up3(1.35, TIE + .16, Z)
        rope(p, m, m - [0, .62, 0], 0., .010, n=2)
        lantern(p, m - [0, .60, 0], 1.1)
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

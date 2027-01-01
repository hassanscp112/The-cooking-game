"""What hangs at the butcher's, made to be looked at from an arm's length: hind and fore quarters of beef, roasts on the rib with the eye of the meat at their ends, shins with the
sawn bone. The sheep's own pieces (game/animals) are pale with thin streaks, as fresh lamb is, but on a hook they read as bacon. So here everything is dark red under one cover of
fat, thick, cut flat, with bones one can count, and nothing is round and pale at its lower end. Only beef, lamb and mutton. One picture for all of it (`page`), painted from the
lamb and the bone the game already has; it lies in tiles.png as food0, so a room with tiles of its own needs that one.

    from household import meat
    meat.steak(b, at, size=1., seed=3, turn=.4)      # set down in the room; tilt and roll as in hand.place
    meat.steak.alone(3)                              # the same as a Bag of its own, to hang it on something that swings

Hangs, (0, 0, 0) is where the hook goes through, the covered side is +z: hind fore roast shin dried horseshoe links
Over a pole: drying (a cowhide with its hair on)
Lies, (0, 0, 0) is the middle of its underside: steak chop mince coil marrow parcel hide fleece
Furniture: block (a stump), bench (upright beams on four legs), hook, rail"""
import functools
import math
import os
import sys

import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from hand import Bag, Noise, TAU, UP, place, step, unit, v3  # noqa: E402
from tiles import NAMES  # noqa: E402

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'game')
SIZE = 256
# where on the picture (dots): left, top, width, height
COVER, INNER = (0, 0, 126, 158), (128, 0, 128, 158)
STEAK, CUT, BONE, FAT, MINCE = (0, 160, 78, 96), (80, 160, 84, 96), (166, 160, 90, 46), (166, 208, 44, 48), (212, 208, 44, 48)
TILE = 'food0'


def _set(f):
    """made alone in a Bag of its own -> set down in a room"""
    @functools.wraps(f)
    def put(b, at=(0, 0, 0), size=1., seed=1, turn=0., tilt=0., roll=0., **k):
        o = f(seed, **k)
        b.take(o, place(at, turn, tilt, roll, size))
    put.alone = f
    return put


def crop(file, box, size):
    im = Image.open(os.path.join(GAME, file)).convert('RGB').crop(box).resize(size, Image.LANCZOS)
    return np.asarray(im, float) / 255


def page():
    out = np.zeros((SIZE, SIZE, 3))
    no = Noise(77, 32)

    def lay(at, c):
        out[at[1]:at[1] + at[3], at[0]:at[0] + at[2]] = c

    def grid(w, h):
        return np.meshgrid((np.arange(w) + .5) / w, (np.arange(h) + .5) / h)

    def n(x, y, size, z=0.):
        return no(np.stack([x, y, 0 * x + z], -1), size)
    red = lambda w, h: crop('kebab/lamb.png', (74, 2, 234, 126), (w, h)) * (.70, .68, .66)
    mix = lambda a, b, k: a * (1 - k[..., None]) + b * k[..., None]
    fat = lambda w, h: (np.array([.60, .51, .37]) * (.93 + .10 * n(*[q * s for q, s in zip(grid(w, h), (w, h))], 9.)[..., None] + .05 * np.random.default_rng(3).normal(size=(h, w, 1))))
    soft = lambda a, lo, hi: np.clip((a - lo) / (hi - lo), 0, 1)
    # the covered side: fat lies on it like old snow, thick along the back (left) and over the round, and the meat comes through
    x, y, w, h = COVER
    u, v = grid(w, h)
    X, Y = u * w, v * h
    r = red(w, h)
    r = r * (1 - .42 * np.exp(-((u - .52 - .10 * np.sin(v * 5) - .02 * n(X, Y, 14)) / .016) ** 2))[..., None]
    much = .02 + .80 * np.exp(-(u / .34) ** 2) + .42 * np.exp(-((v - .42) / .20) ** 2) * (u < .85) + .30 * n(X * 1.3, Y * .30, 11, 2.) + .22 * n(X * 2., Y * .35, 4, 5.)
    film = .55 * soft(much, .10, .75) + .40 * soft(much, .42, .60)          # first a haze, then a layer
    lay(COVER, mix(r, fat(w, h), film))
    # inside: a skin over dark meat, deep red to brown, some fat where the kidneys were
    x, y, w, h = INNER
    u, v = grid(w, h)
    X, Y = u * w, v * h
    r = red(w, h) * (.70, .62, .66) * (1 + .22 * n(X, Y, 22)[..., None])
    lay(INNER, mix(r, fat(w, h) * .90, .85 * soft(.55 * n(X * 1.6, Y * .5, 15, 9.) + .25 * n(X, Y, 5, 3.) + .3 * np.exp(-((u - .1) / .1) ** 2), .46, .58)))
    # the end of a roast: the eye, the cap round it, the seams between, fat on the covered side (right), where the rib was sawn (left)
    x, y, w, h = STEAK
    u, v = grid(w, h)
    X, Y = u * w, v * h
    r = red(w, h) * (1.06, .92, .92) * (1 + .16 * n(X, Y, 4)[..., None])
    eye = np.hypot((u - .50) / .30, (v - .36) / .26) + .05 * n(X, Y, 11)
    seam = np.exp(-((eye - 1.) / .055) ** 2) + .9 * np.exp(-((v - .72 - .10 * (u - .5) + .015 * n(X, Y, 8)) / .016) ** 2) * (eye > 1.05)
    marbled = soft(n(X, Y, 3.2, 1.) + .3 * n(X, Y, 9, 4.), .42, .62) * (eye < 1.) * .75
    seam = np.maximum(seam, soft(u - .84 + 1.5 * (v - .40) ** 2 + .03 * n(X, Y, 10, 2.), 0, .03))
    lay(STEAK, mix(r, fat(w, h), np.clip(seam * .9 + marbled, 0, 1)))
    # a big flat cut through a quarter: four muscles, their seams run into each other at a slant
    x, y, w, h = CUT
    u, v = grid(w, h)
    X, Y = u * w, v * h
    r = red(w, h) * (.92, .78, .80) * (1 + .16 * n(X, Y, 4)[..., None])
    p = np.array([(.22, .30), (.62, .22), (.45, .62), (.84, .70), (.12, .78)])
    d = np.sort(np.stack([np.hypot(u - a + .03 * n(X, Y, 12), v - c + .03 * n(X, Y, 12, 6.)) for a, c in p]), 0)
    lay(CUT, mix(r, fat(w, h), np.clip(1.15 - (d[1] - d[0]) / .035, 0, 1) * .85))
    lay(BONE, crop('cutting/art/bone.png', (0, 0, 180, 92), BONE[2:]) * (.84, .77, .65))
    lay(FAT, fat(*FAT[2:]))
    x, y, w, h = MINCE                                          # crumbs of red and white
    u, v = grid(w, h)
    X, Y = u * w, v * h
    r = red(w, h) * (1.10, .84, .82) * (1 + .40 * n(X, Y, 2.6, 7.)[..., None])
    lay(MINCE, mix(r, fat(w, h), .8 * soft(n(X, Y, 2.2, 3.), .38, .55)))
    return np.clip(out, 0, 1)


def at(box, u, v):
    """a place in a box of the picture, 0 to 1 -> metres on the tile (2 m)"""
    x, y, w, h = box
    u, v = np.clip(u, 0, 1), np.clip(v, 0, 1)
    return np.stack([x + 1.5 + np.asarray(u, float) * (w - 3), y + 1.5 + np.asarray(v, float) * (h - 3)], -1) * 2. / SIZE


def bone(b, path, rad, n=6, flat=1., box=None, up=None):
    """a tube with the bone's paint"""
    q = Bag(int(b.r.integers(1e6)))
    q.tube(path, rad, n, 'iron', flat=flat, wob=.05, up=up)
    p, u = np.concatenate(q.p), np.concatenate(q.u)
    u = (u - u.min((0, 1))) / np.maximum(np.ptp(u, axis=(0, 1)), 1e-6)
    b.tris(p, at(box or BONE, u[..., 0], u[..., 1]), TILE, b.group())


class Body:
    """a long piece out of rings: v 0 to 1 from the top down, a round it. In front it bulges by `front`, behind by `back` (less than nothing: hollow)"""
    def __init__(self, long, v, wide, front, back, mid=0., deep=0., lump=.04, seed=0, square=1.):
        self.long, self.v = long, np.asarray(v, float)
        f = lambda q: np.broadcast_to(np.asarray(q, float), self.v.shape)
        self.q = [f(k) for k in (wide, front, back, mid, deep)]
        self.lump, self.seed, self.square = lump, seed, square
        self.f = [PchipInterpolator(self.v, k) for k in self.q]
        self.v = np.unique(np.concatenate([self.v[[0, -1]], np.linspace(self.v[0], self.v[-1], 17)]))

    def __call__(self, v, a):
        v, a = np.broadcast_arrays(np.asarray(v, float), np.asarray(a, float))
        wide, front, back, mid, deep = (f(v) for f in self.f)
        c, s = np.cos(a), np.sin(a)
        c, s = np.sign(c) * np.abs(c) ** self.square, np.sign(s) * np.abs(s) ** self.square
        k = 1 + self.lump * (np.sin(a * 3 + self.seed + 4 * v) + .7 * np.sin(a * 2 - 9 * v + self.seed * 2)) * np.clip(v * 8, 0, 1)
        return np.stack([mid + wide * c * k, -v * self.long, deep + np.where(s > 0, front, back) * s * k], -1)

    def skin(self, b, n=20, turn=0, boxes=(COVER, INNER)):
        """turn 1: the back lies on the other side"""
        for k, box in enumerate(boxes):
            a = np.linspace(k * math.pi, (k + 1) * math.pi, n // 2 + 1)
            A, V = np.meshgrid(a, self.v)
            u = (a - a[0]) / math.pi
            u = u if turn ^ k else 1 - u
            b.grid(self(V, A), at(box, u[None].repeat(len(self.v), 0), V), TILE, self.group, flip=False)

    def cap(self, b, v, n=20, box=CUT, dome=0.):
        a = np.linspace(0, math.tau, n + 1)
        c = self(np.full(n + 1, float(v)), a)
        lo, hi = c.min(0), c.max(0)
        m = (self(v, np.linspace(0, math.tau, n, endpoint=False))).mean(0) - UP * dome * (1 if v > .5 else -1)
        uv = lambda q: at(box, .06 + .88 * (q[..., 0] - lo[0]) / (hi[0] - lo[0]), .06 + .88 * (q[..., 2] - lo[2]) / (hi[2] - lo[2]))
        f = np.array([[m, c[k + 1], c[k]] if v < .5 else [m, c[k], c[k + 1]] for k in range(n)])
        b.tris(f, uv(f), TILE, 0)


def _ribs(b, s, many, v0, v1, slant, a0, a1, r=.0095, stick=.004):
    """ribs on the hollow side: they run from the backbone's edge downwards at a slant"""
    for k in range(many):
        t = np.linspace(0, 1, 5)
        v = v0 + (v1 - v0) * k / max(1, many - 1) + slant * t
        p = s(np.minimum(v, .985), a0 + (a1 - a0) * t) - v3(0, 0, stick)
        bone(b, p, np.array([.7, 1., 1.05, .95, .6]) * r, 5, .75)


def _backbone(b, s, a, v0, v1, many, r=.021):
    """sawn through lengthwise: one half vertebra after the other"""
    v = np.linspace(v0, v1, 2 * many + 1)
    p = s(v, np.full(len(v), a)) - v3(0, 0, .012)
    bone(b, p, np.where(np.arange(len(v)) % 2, 1.12, .74) * r, 6, .8)


@_set
def hind(seed=1, long=1.20, side=1):
    """a hind quarter of beef, hung by the sinew of its shank: thin, then the thick round, then the loin, hollow on the inside, cut flat below"""
    b = Bag(seed)
    r = b.r
    j = lambda n: 1 + r.uniform(-.05, .05, n)
    v = np.array([.03, .07, .13, .21, .30, .40, .51, .63, .76, .89, 1.])
    s = Body(long, v, np.array([.028, .037, .046, .076, .140, .192, .204, .188, .180, .182, .168]) * j(11), np.array([.024, .032, .042, .068, .122, .160, .156, .122, .100, .094, .082]) * j(11),
             [.020, .028, .038, .058, .092, .108, .074, .014, -.032, -.044, -.042], side * np.array([0, .004, .004, .008, .016, .004, -.012, -.022, -.014, -.004, .0]), 0, .035, seed)
    s.group = b.group()
    s.skin(b, 20, side > 0)
    s.cap(b, 1.), s.cap(b, .03, box=FAT)
    e = math.pi if side > 0 else 0.
    _backbone(b, s, e + side * .10, .56, .985, 7)
    _ribs(b, s, 4, .70, .90, .055, e + side * .35, e + side * 2.5)
    # the shank's bone comes out at the top, a sinew runs up beside it: the hook goes between the two
    bone(b, [(0, -.10, 0), (-.004 * side, -.03, -.002), (-.010 * side, .030, -.004), (-.012 * side, .055, -.004), (-.012 * side, .075, -.004)], [.017, .015, .017, .026, .016], 7)
    bone(b, [(.026 * side, -.150, .006), (.036 * side, -.06, .004), (.022 * side, .02, .0), (-.002 * side, .050, -.002)], [.012, .008, .007, .009], 5, 1., FAT)
    return b


@_set
def fore(seed=2, long=1.02, side=1):
    """a fore quarter: broad, the chest hollow with seven ribs in it, thick at the shoulder below"""
    b = Bag(seed)
    r = b.r
    j = lambda n: 1 + r.uniform(-.05, .05, n)
    v = np.array([0, .05, .16, .30, .45, .60, .75, .88, 1.])
    s = Body(long, v, np.array([.180, .206, .232, .246, .244, .232, .214, .186, .138]) * j(9), np.array([.064, .088, .108, .118, .126, .140, .156, .150, .110]) * j(9),
             [-.018, -.034, -.050, -.058, -.052, -.030, .016, .058, .056], side * np.array([-.01, -.005, 0, 0, 0, .006, .012, .02, .03]), 0, .03, seed, .82)
    s.group = b.group()
    s.skin(b, 20, side > 0)
    s.cap(b, 1.), s.cap(b, 0.)
    e = math.pi if side > 0 else 0.
    _backbone(b, s, e + side * .10, .02, .97, 11, .022)
    _ribs(b, s, 7, .05, .62, .085, e + side * .35, e + side * 2.75, .0115)
    return b


@_set
def roast(seed=3, ribs=5, long=.30, side=1):
    """a piece of the rib, hung by its back: one sees the eye of the meat at both ends, the cover of fat in front, and the long bones below, scraped clean"""
    b = Bag(seed)
    r = b.r
    q = np.array([(.004, -.034), (.010, .010), (-.004, .058), (-.044, .092), (-.100, .100), (-.152, .082), (-.196, .050), (-.222, .020), (-.206, -.006), (-.130, -.034), (-.050, -.046)])      # height, depth
    many = 2 * ribs + 1
    xs = np.linspace(-long / 2, long / 2, many)
    rows = []
    for k, x in enumerate(xs):
        odd = k % 2
        z = q * (1 + r.uniform(-.03, .03, q.shape))
        z = z * (.97 if k in (0, many - 1) else 1.)
        z[5:9, 0] *= 1.03 if odd else .95                        # between two bones the meat ends higher
        z[8:, 1] -= .004 * odd
        rows.append(np.stack([np.full(len(q), x), z[:, 0], z[:, 1]], 1))
    P = np.array(rows).transpose(1, 0, 2)                          # round it, along it
    u = (xs - xs[0]) / long
    front, back = P[:8][::-1], np.concatenate([P[7:], P[:1]])[::-1]
    g = b.group()
    b.grid(front, at(COVER, np.linspace(.62, .02, 8)[::-1][:, None].repeat(many, 1), u[None].repeat(8, 0)), TILE, g)
    b.grid(back, at(INNER, np.linspace(.2, .9, 5)[:, None].repeat(many, 1), u[None].repeat(5, 0)), TILE, g)
    lo, hi = q.min(0), q.max(0)
    for k, turn in ((0, False), (many - 1, True)):
        c = P[:, k]
        m = c.mean(0) + v3(.004 if turn else -.004, .012, 0)
        uv = lambda t: at(STEAK, (t[..., 2] - lo[1]) / (hi[1] - lo[1]), 1 - (t[..., 1] - lo[0]) / (hi[0] - lo[0]))
        f = np.array([[m, c[i], c[(i + 1) % len(c)]] if turn else [m, c[(i + 1) % len(c)], c[i]] for i in range(len(c))])
        b.tris(f, uv(f), TILE, 0)
    for k in range(1, many, 2):
        d = r.uniform(-.008, .008)
        e = r.uniform(-.02, .012)
        bone(b, [(xs[k], -.030, -.042), (xs[k], -.115, -.040), (xs[k] + d * .4, -.195, -.012), (xs[k] + d, -.275, .024), (xs[k] + d * 1.5, -.355 + e, .046)], [.010, .0115, .0115, .0105, .0095], 6, 1.25, up=(1, 0, 0))
    bone(b, np.stack([xs, np.full(many, -.004), np.full(many, -.040)], 1), np.where(np.arange(many) % 2, .021, .013), 6, .8)
    return b


@_set
def shin(seed=4, long=.46, side=1):
    """a shin of beef: two long muscles side by side on the bone, sawn off below so that one sees into the bone"""
    b = Bag(seed)
    v = np.array([.0, .07, .18, .32, .48, .64, .80, .93, 1.])
    s = Body(long, v, [.018, .024, .036, .056, .072, .080, .082, .080, .076], [.017, .022, .032, .048, .062, .068, .068, .066, .062], [.016, .020, .028, .040, .050, .056, .058, .056, .052],
             side * np.array([0, .003, .006, .010, .010, .006, 0, -.004, -.004]), 0, .09, seed)
    s.group = b.group()
    s.skin(b, 20, side > 0, ((COVER[0] + 48, 0, 76, 158), INNER))
    s.cap(b, 1.), s.cap(b, 0., box=FAT)
    m = v3(-.004 * side, -long, .004)
    bone(b, [m + UP * .04, m - UP * .012, m - UP * .018], [.026, .025, .021], 9)
    q = np.linspace(0, math.tau, 9)
    ring = m - UP * .0185 + np.stack([np.cos(q), 0 * q, np.sin(q)], 1) * .013
    f = np.array([[m - UP * .0185, ring[k], ring[k + 1]] for k in range(8)])
    b.tris(f, at(CUT, .2 + 0 * f[..., 0], .3 + 0 * f[..., 0]), TILE, 0)
    bone(b, [(0, -.06, 0), (0, .0, 0), (0, .030, 0), (0, .046, 0)], [.014, .014, .020, .012], 7)
    return b


@_set
def dried(seed=5, long=.40, cut=False):
    """basturma: a piece of beef pressed flat and dried under a thick crust of red pepper and garlic, on a string. cut: begun, one sees the dark meat inside"""
    b = Bag(seed)
    r = b.r
    no = Noise(400 + seed, 16)
    v = np.array([0, .06, .2, .5, .8, .94, 1.])
    e = np.array([.052, .021, .021]) if cut else np.array([.030, .010, .010])
    s = Body(long * (.72 if cut else 1), v, np.array([.030, .062, .078, .086, .080, .066 if cut else .062, e[0]]) * (1 + r.uniform(-.06, .06, 7)), [.012, .022, .028, .031, .029, .024, e[1]], [.012, .022, .028, .031, .029, .024, e[2]], .012 * np.sin(v * 3 + seed), 0, .05, seed, .8)
    s.v = np.sin(np.linspace(-1, 1, 19) * math.pi / 2) / 2 + .5
    a, V = np.meshgrid(np.linspace(0, TAU, 21), s.v)
    P = s(V, a)
    rough = no(P, .022) * .0030 + no(P, .009) * .0016                # the crust is a paste, it lies in lumps
    N = np.stack([np.cos(a), 0 * a, np.sin(a)], -1)
    b.grid(P + N * rough[..., None] * np.minimum(1, 8 * np.minimum(V, 1 - V))[..., None], np.stack([a * .13, V * long * 2.4], -1) + r.random(2), 'amber', b.group())
    for q, up in ((0., True), (1., False)):
        if not up and cut:
            s.cap(b, 1., 20)
            continue
        c = s(np.full(21, q), np.linspace(0, TAU, 21))
        m = c[:-1].mean(0)
        b.tris(np.array([[m, c[k + 1], c[k]] if up else [m, c[k], c[k + 1]] for k in range(20)]), np.zeros((20, 3, 2)) + c[None, :3, :2], 'amber', 0)
    b.tube([(-.03, -.03, 0), (-.012, .03, 0), (0, .05, 0), (.012, .03, 0), (.03, -.03, 0)], .0045, 5, 'rope')
    return b


def _skin(b, path, rad, n=10, box=INNER, dark=None):
    """a sausage: a tube that wears the meat's picture, or one plain tile"""
    q = Bag(int(b.r.integers(1e6)))
    q.tube(path, rad, n, dark or 'iron', wob=.03)
    if dark:
        return b.take(q)
    p, u = np.concatenate(q.p), np.concatenate(q.u)
    u = (u - u.min((0, 1))) / np.maximum(np.ptp(u, axis=(0, 1)), 1e-6)
    b.tris(p, at(box, .15 + .7 * u[..., 0], .05 + .9 * u[..., 1]), TILE, b.group())


@_set
def horseshoe(seed=7, long=.36, wide=.095, near=True):
    """sujuk: beef with garlic in a horseshoe, dark and dry, both ends tied to one string"""
    b = Bag(seed)
    t = np.linspace(-1, 1, 19 if near else 11)
    h = (t + 1) * math.pi / 2
    pts = np.stack([-wide * np.cos(h) * (1 + .22 * np.sin(h) ** 2), -np.sin(h) ** .62 * long, .012 * np.sin(t * 3 + seed)], 1)
    rad = np.interp(t, np.linspace(-1, 1, 9), [.008, .020, .024, .025, .0245, .025, .024, .020, .008]) * (1 + .05 * np.sin(t * 17 + seed))
    _skin(b, pts, rad, 10 if near else 6, dark='leather')
    for x in (-1, 1):                                          # the ends are tied off
        b.lathe([(.009, -.006), (.011, 0), (.009, .006)], 8, (x * wide, -.004, pts[0 if x < 0 else -1][2]), 'rope')
    b.tube(b.bend([(-wide, 0, 0), (-.02, .045, 0), (0, .052, 0), (.02, .045, 0), (wide, 0, 0)], 3), .0035, 5, 'rope')
    return b


@_set
def links(seed=8, many=5, long=.125, r=.019, near=True):
    """fresh sausages of lamb and beef in a row, twisted apart, over a hook by their middle. near=False: plainer, for where nobody comes close"""
    b = Bag(seed)
    g = b.r
    side = {-1: (many + 1) // 2, 1: many // 2}
    for s, n in side.items():
        p = v3(s * .020, -.004, 0)
        for k in range(n):
            l = long * g.uniform(.92, 1.08)
            a = s * g.uniform(.02, .16)
            q = p + v3(math.sin(a) * l, -math.cos(a) * l, g.uniform(-.010, .010))
            t = np.array([.01, .07, .18, .34, .5, .66, .82, .93, .99])[slice(None, None, 1 if near else 2)]
            bow = s * .014 * np.sin(t * math.pi) * g.uniform(.4, 1.2)
            path = p + (q - p) * t[:, None] + np.stack([bow, 0 * t, .3 * bow], 1)
            _skin(b, path, r * np.array([.24, .80, .98, 1., 1.04, 1.02, .97, .78, .24])[slice(None, None, 1 if near else 2)] * g.uniform(.95, 1.05), 12 if near else 8, INNER)
            b.lathe([(.0052, -.004), (.0066, 0), (.0052, .004)], 7, q, 'rope')
            p = q
    b.tube(b.bend([(-.020, -.004, 0), (0, .014, 0), (.020, -.004, 0)], 3), .004, 6, 'rope')
    return b


@_set
def coil(seed=9, turns=2.6, r=.022, dark=False):
    """one long sausage in a round, its end lies on top"""
    b = Bag(seed)
    m = int(turns * 20)
    q = np.linspace(0, 1, m)
    a = q * TAU * turns
    R = r * 1.5 + 2.26 * r * turns * q * (1 + .03 * np.sin(a * 2 + seed))
    y = r * 1.0 + .0015 * np.sin(a * 3 + seed)
    y = y + np.maximum(0, q - .93) / .07 * r * .9
    R = R - np.maximum(0, q - .93) / .07 * r * .9
    rad = r * (1 + .05 * np.sin(q * 41 + seed)) * np.minimum(1, .35 + 12 * np.minimum(q, 1 - q))
    _skin(b, np.stack([np.cos(a) * R, y, np.sin(a) * R], 1), rad, 10, INNER, 'leather' if dark else None)
    e = v3(np.cos(a[-1]) * R[-1], y[-1], np.sin(a[-1]) * R[-1])
    t = unit(v3(-np.sin(a[-1]), 0, np.cos(a[-1])))
    b.tube([e - t * .004, e + t * .012, e + t * .030 - UP * .012], .0035, 5, 'rope')
    return b


# a slice of the rib as one sees it at the end of a roast: height, depth
RIB = np.array([(.004, -.034), (.010, .010), (-.004, .058), (-.044, .092), (-.100, .100), (-.152, .082), (-.196, .050), (-.222, .020), (-.206, -.006), (-.130, -.034), (-.050, -.046)])


@_set
def steak(seed=10, thick=.032, bone_=True, long=.36, lean=1.):
    """a rib steak on its side: the eye with its seams, a rim of fat, the bone. lean: how much smaller the lower part is"""
    b = Bag(seed)
    r = b.r
    m = len(RIB)
    t = np.linspace(0, m, 29)[:-1]
    c = np.concatenate([RIB[-3:], RIB, RIB[:3]]) * (1 + r.uniform(-.035, .035, (m + 6, 1)))
    c[:3], c[-3:] = c[m:m + 3], c[3:6]
    f = PchipInterpolator(np.arange(-3, m + 3), c)
    o = f(t)
    lo, hi = o.min(0), o.max(0)
    mid = (lo + hi) / 2
    fit = lambda q: at(STEAK, (q[..., 1] - lo[1]) / (hi[1] - lo[1]), 1 - (q[..., 0] - lo[0]) / (hi[0] - lo[0]))
    lay = lambda q, y: np.stack([q[..., 1] - mid[1], np.broadcast_to(y, q.shape[:-1]), -(q[..., 0] - mid[0])], -1)
    inn = lambda e: mid + (o - mid) * (1 - e / np.linalg.norm(o - mid, axis=1, keepdims=True))
    wave = lambda q: .0025 * np.sin(q[..., 0] * 40 + seed) + .002 * np.sin(q[..., 1] * 55 + 2 * seed)
    # both flats: a ring inside the rim, then the middle. The meat stands a little higher than its rim
    rings = [inn(.0), inn(.006), inn(.022), mid + (o - mid) * .5]
    ys = [0, .0045, .0062, .0070]
    for up in (1, -1):
        g = b.group()
        ho = lambda q, y: lay(q, thick / 2 + up * (thick / 2 - .0070 + y) + wave(q) * (up > 0))
        for q0, q1, y0, y1 in zip(rings, rings[1:], ys, ys[1:]):
            A, B, C, D = q0, np.roll(q0, -1, 0), np.roll(q1, -1, 0), q1
            P = np.stack([ho(A, y0), ho(B, y0), ho(C, y1), ho(D, y1)], 1)
            b.quads(P, np.stack([fit(k) for k in (A, B, C, D)], 1), TILE, g, flip=up > 0)
        q, c0 = rings[-1], mid[None]
        A, B = q, np.roll(q, -1, 0)
        P = np.stack([ho(A, ys[-1]), ho(B, ys[-1]), ho(np.repeat(c0, len(A), 0), ys[-1])], 1)
        U = np.stack([fit(A), fit(B), fit(np.repeat(c0, len(A), 0))], 1)
        b.tris(P[:, ::-1] if up > 0 else P, U[:, ::-1] if up > 0 else U, TILE, g)
    # its rim: fat where the back was, meat where the knife went
    g = b.group()
    A, B = o, np.roll(o, -1, 0)
    fatty = np.clip((o[:, 1] - lo[1]) / (hi[1] - lo[1]) * 1.6 - .5, 0, 1)
    y0, y1 = .0070, thick - .0070
    P = np.stack([lay(A, y0), lay(B, y0), lay(B, y1 + 0) + UP * wave(B)[:, None], lay(A, y1) + UP * wave(A)[:, None]], 1)
    for k in range(len(o)):
        box, w = (FAT, .3) if fatty[k] > .35 else (INNER, .5)
        b.quads(P[k][None], [[at(box, w, .2), at(box, w + .12, .2), at(box, w + .12, .5), at(box, w, .5)]], TILE, g, flip=True)
    if bone_:
        q = np.array([(-.030, -.042), (-.115, -.040), (-.195, -.012), (-.275, .024), (-long, .046)])
        p = lay(q, thick * .5)
        p[:, 0] -= .004
        bone(b, p, np.array([.012, .0125, .0125, .0115, .0105]), 9, 1.2, up=UP)
        bone(b, lay(np.array([(.004, -.046), (-.018, -.050), (-.040, -.046)]), thick * .5), [.015, .019, .014], 8, 1., up=UP)
    return b


@_set
def chop(seed=11):
    """a chop of lamb: small, with a long clean bone"""
    b = Bag(seed)
    b.take(steak.alone(seed, .046, True, .46), place((0, 0, 0), 0, 0, 0, .44))
    return b


@_set
def mince(seed=12, r=.15, high=.07):
    """minced beef as it falls from the knife: a heap of crumbs and short strings"""
    b = Bag(seed)
    g = b.r
    no = Noise(500 + seed, 16)
    n, m = 30, 13
    tri = lambda q: np.abs((q + 9.3) % 2 - 1)                      # to and fro on its small picture
    a, k = np.linspace(0, TAU, n + 1), np.linspace(1, 0, m)
    top = lambda x, z: high * np.clip(1 - (np.hypot(x, z) / r) ** 2, 0, 1) ** .7 * (1 + .25 * no(np.stack([x, 0 * x, z], -1), r * .5)) + .009 * no(np.stack([x, 0 * x, z], -1), .016)
    K, A = np.meshgrid(k, a, indexing='ij')
    X, Z = np.cos(A) * K * r, -np.sin(A) * K * r
    b.grid(np.stack([X, top(X, Z), Z], -1), at(MINCE, tri(X / .05), tri(Z / .05)), TILE, b.group())
    for _ in range(int(90 * (r / .15) ** 2)):
        q, w = r * .93 * math.sqrt(g.random()), g.random() * TAU
        x, z, d, l = q * math.cos(w), q * math.sin(w), g.random() * TAU, g.uniform(.010, .026)
        t = np.linspace(-1, 1, 4)
        px, pz = x + np.cos(d + t * g.uniform(-.8, .8)) * l * t, z + np.sin(d + t * g.uniform(-.8, .8)) * l * t
        _skin(b, np.stack([px, top(px, pz) + .0025 + .002 * g.random(), pz], 1), np.array([.0030, .0036, .0036, .0030]) * g.uniform(.9, 1.2), 6, FAT if g.random() < .16 else MINCE)
    return b


@_set
def marrow(seed=13, long=.07, r=.028):
    """a piece of a shin bone, sawn off at both ends, with the marrow in it. It stands"""
    b = Bag(seed)
    n = 16
    a = np.linspace(0, TAU, n + 1)
    f = r * (1 + .10 * np.cos(a * 2 + seed) + .05 * np.cos(3 * a))
    ring = lambda k, y: np.stack([np.cos(a) * f * k, np.full(n + 1, y), -np.sin(a) * f * k], 1)
    rows = np.array([ring(.97, 0), ring(1.02, .006), ring(.98, long * .5), ring(1.03, long - .006), ring(.98, long)])
    b.grid(rows, at(BONE, (a / TAU)[None].repeat(5, 0), np.array([0, .1, .5, .9, 1.])[:, None].repeat(n + 1, 1)), TILE, b.group())
    top = np.array([ring(.98, long), ring(.60, long)])
    b.grid(top, at(FAT, .5 + .4 * top[..., 0] / r, .5 + .4 * top[..., 2] / r), TILE, 0)
    inn = np.array([ring(.60, long), ring(.56, long - .004), ring(.30, long - .001), ring(.001, long + .001)])
    b.grid(inn, at(MINCE, .5 + .3 * inn[..., 0] / r, .5 + .3 * inn[..., 2] / r), TILE, b.group())
    return b


@_set
def parcel(seed=14, wide=.22, deep=.15, high=.08):
    """bought and wrapped: linen folded over, two turns of twine side by side"""
    b = Bag(seed)
    g = b.r
    no = Noise(600 + seed, 16)
    n, m = 24, 13
    a, k = np.linspace(0, TAU, n + 1), np.linspace(-1, 1, m)
    K, A = np.meshgrid(k, a, indexing='ij')
    e = (1 - np.abs(K) ** 5) ** .5
    c, s = np.cos(A), np.sin(A)
    c, s = np.sign(c) * np.abs(c) ** .55, np.sign(s) * np.abs(s) ** .55
    tied = 1 - .10 * np.exp(-((np.abs(K) - .42) / .09) ** 2)
    P = np.stack([K * wide / 2, high / 2 * (1 + s * e * tied), c * e * tied * deep / 2], -1)
    P = P + .0045 * np.stack([0 * K, no(P, .035), no(P + 3, .035)], -1)
    P[..., 1] = np.maximum(P[..., 1], 0)
    b.grid(P, np.stack([A * .06, K * wide / 2], -1), 'linen', b.group(), flip=True)
    for q in (-.42, .42):                                      # never one along and one across
        i = np.abs(k - q).argmin()
        t = P[i, :-1] * (1, 1, 1.02) + UP * .001
        t[:, 0] = q * wide / 2 + g.uniform(-.002, .002, n)
        b.ring(t, .0028, 5, 'rope')
        for d in (-1, 1):
            b.tube([(q * wide / 2, high + .001, 0), (q * wide / 2 + d * .016, high + .008, .010), (q * wide / 2 + d * .030, high * .98, .022)], .0024, 4, 'rope')
    # the last corner of the cloth, tucked in on top
    f = np.array([[(-.045, high + .0035, -.050), (.045, high + .0035, -.050), (.004, high + .0055, .030)]])[:, ::-1]
    b.tris(f, f[..., [0, 2]], 'linen', 0)
    return b


@_set
def hide(seed=15, long=.80, turns=2.3, r=.095):
    """a tanned cowhide, rolled up with its rough side in, two cords round it. It lies along x"""
    b = Bag(seed)
    no = Noise(700 + seed, 16)
    n, m = int(turns * 16), 9
    q, x = np.linspace(0, 1, n), np.linspace(-1, 1, m)
    a = -q * TAU * turns - .6
    Q, X = np.meshgrid(q, x, indexing='ij')
    A = a[:, None]
    end = long / 2 * (1 + .07 * no(np.stack([Q * 5, X * 0 + np.sign(X), 0 * Q], -1), 1.))
    R = lambda d: r * (.30 + .70 * Q) + d + .004 * no(np.stack([X * 3, np.cos(A) + 0 * X, np.sin(A) + 0 * X], -1), .8)
    P = lambda d: np.stack([X * end, r + R(d) * np.sin(A), R(d) * np.cos(A)], -1)
    o, i = P(.0035), P(-.0035)
    U = np.stack([X * long / 2, Q * turns * .4], -1)
    b.grid(o, U, 'leather', b.group(), flip=True), b.grid(i, U, 'sack', b.group())
    for k in (0, m - 1):
        b.quads(np.stack([o[:-1, k], o[1:, k], i[1:, k], i[:-1, k]], 1), np.stack([U[:-1, k], U[1:, k], U[1:, k] + .007, U[:-1, k] + .007], 1), 'sack', 0, flip=k == 0)
    b.quads(np.stack([o[-1, :-1], o[-1, 1:], i[-1, 1:], i[-1, :-1]], 1), np.stack([U[-1, :-1], U[-1, 1:], U[-1, 1:] + .007, U[-1, :-1] + .007], 1), 'sack', 0, flip=True)
    for s in (-.5, .46):
        t = np.linspace(0, TAU, 19)[:-1]
        k = 1 - ((t - a[-1]) % TAU) / TAU / turns      # the outermost turn at this angle
        o_ = r * (.30 + .70 * k) + .009
        o_ = np.maximum(o_, (np.roll(o_, 1) + np.roll(o_, -1)) / 2)
        b.ring(np.stack([np.full(18, s * long / 2), r + o_ * np.sin(t), o_ * np.cos(t)], 1), .005, 6, 'rope')
        b.lathe([(.004, -.008), (.010, 0), (.004, .008)], 8, (s * long / 2, r + o_[4] + .004, .01), 'rope')
    return b


@_set
def drying(seed=20, wide=1.35, long=.95, back=.45, r=.026, patches=.5):
    """a cowhide with its hair on, thrown over a pole to dry: (0, 0, 0) is the middle of the pole, the long side falls down in front (+z). patches: how much of it is white"""
    b = Bag(seed)
    no = Noise(1000 + seed, 32)
    n, m = 41, 36
    x = np.linspace(-1, 1, n)
    leg = np.exp(-((np.abs(x) - .80) / .13) ** 2)
    end = [long * (.80 + .10 * np.cos(x * 5 + seed) * (np.abs(x) < .8) + .34 * leg - .30 * np.clip(np.abs(x) - .90, 0, 1) * 10) , back * (.86 + .07 * np.sin(x * 4 + seed) + .30 * leg - .25 * np.clip(np.abs(x) - .90, 0, 1) * 10)]
    q = np.linspace(-1, 1, m)
    lap = r + .006
    P = np.zeros((m, n, 3))
    for i, k in enumerate(q):                                  # from behind over the pole to the front
        side = 0 if k > 0 else 1
        d = np.abs(k) * (end[side] + lap * math.pi / 2)
        t = np.minimum(d / lap, math.pi / 2)
        down = np.maximum(0, d - lap * math.pi / 2)
        fall = np.clip(down / .35, 0, 1)
        fold = (.026 * np.sin(x * 9 + seed + .8 * side) + .016 * np.sin(x * 17 + 2 * seed)) * fall
        s = 1 if side == 0 else -1
        z = s * (np.sin(t) * lap + .012 * fall) + fold * (1 if side == 0 else .35)
        P[i] = np.stack([x * wide / 2 * (1 - .06 * np.clip(down, 0, 1) ** .7 * (1 - leg)) + .010 * no(np.stack([x * 3, 0 * x + d, 0 * x], -1), .3), np.cos(t) * lap - down, z], 1)
    N = np.cross(np.gradient(P, axis=0), np.gradient(P, axis=1))
    N = unit(N * np.sign((N * (P - v3(0, -.4, 0))).sum(-1, keepdims=True).mean()))
    U = np.stack([P[..., 0], -np.abs(q)[:, None] * long + 0 * P[..., 0]], -1)
    g = b.group()
    out = P + N * .0035
    b.grid(out[::-1], U[::-1], 'brown', g)
    where = b.p[-1]                                             # white patches as cows have them, the belly's edge pale
    w = no(where * [1, 1, .0] + [seed, 0, 0], .34) + .35 * no(where * [1, 1, .0] + 7, .12)
    b.b[-1][..., 0] = np.clip((w - .62 + patches) * 9, 0, 1)
    b.t[-1][:, 1] = NAMES.index('linen')
    b.grid((P - N * .0035)[::-1], U[::-1], 'sack', b.group(), flip=True)
    a, c = out, P - N * .0035
    for A, C, turn in ((a[-1], c[-1], False), (a[0], c[0], True), (a[:, 0], c[:, 0], False), (a[:, -1], c[:, -1], True)):
        t = np.linspace(0, wide, len(A))
        b.grid(np.array([C, A]), np.stack([np.array([t, t]), np.array([0 * t, 0 * t + .007])], -1), 'sack', 0, flip=turn)
        b.grid(np.array([C, A]), np.stack([np.array([t, t]), np.array([0 * t, 0 * t + .007])], -1), 'sack', 0, flip=not turn)
    b.round([g, g + 1])
    b.tube([(-wide / 2 - .12, .003, 0), (0, 0, 0), (wide / 2 + .12, .004, 0)], [r, r * 1.05, r * .95], 12, 'bark', wob=.03)
    return b


@_set
def fleece(seed=16, wide=.50, deep=.80, thick=.034, over=None, tile='linen'):
    """a sheep's fleece to sit on: curls all over, the edge thick and round. over(x, z): how far it hangs down there"""
    b = Bag(seed)
    g = b.r
    down = (lambda x, z: 0 * x) if over is None else over
    edge = lambda a: 1 + .10 * np.cos(4 * a + .4) + .05 * np.cos(7 * a + seed)       # four stumps where the legs were
    # the skin under it, seen only from the side
    a, k = np.linspace(0, TAU, 33), np.array([.97, 1., .93, .5, .001])
    K, A = np.meshgrid(k, a, indexing='ij')
    X, Z = np.cos(A) * K * edge(A) * wide * .47, -np.sin(A) * K * edge(A) * deep * .47
    b.grid(np.stack([X, np.array([0, .008, .018, .020, .020])[:, None] - down(X, Z), Z], -1), np.stack([X, Z], -1), 'sack', b.group())
    # locks of wool, one beside the other, each a lump of its own
    c = np.stack(np.meshgrid(np.arange(-wide * .6, wide * .6, .062), np.arange(-deep * .6, deep * .6, .053)), -1)
    c[1::2, :, 0] += .031
    c = c.reshape(-1, 2) + g.uniform(-.010, .010, (c.size // 2, 2))
    q = np.hypot(c[:, 0] / wide * 2, c[:, 1] / deep * 2) / edge(np.arctan2(-c[:, 1] / deep, c[:, 0] / wide))
    for x, z in c[q < .97]:
        l, h, t = g.uniform(.042, .057), thick * g.uniform(.70, 1.1), g.uniform(0, TAU)
        a, k = np.linspace(0, TAU, 11) + t, np.array([[1., 0], [.94, .42], [.72, .76], [.38, .95], [.001, 1.]])
        r = l * k[:, :1] * (1 + .10 * np.sin(2 * a + t))
        px, pz = x + np.cos(a) * r, z - np.sin(a) * r * .92
        P = np.stack([px, .006 + h * k[:, 1:] - down(px, pz), pz], -1)
        b.grid(P, np.stack([px, pz], -1) * 1.4, tile, b.group())
    return b


def _cuts(b, many, x, z, y, box):
    """where the cleaver went in. y(x, z): how high the wood is"""
    g = b.r
    for _ in range(many):
        px, pz = x + g.normal() * box[0], z + g.normal() * box[1]
        t = g.choice([.15, .40, .65]) + g.normal() * .08
        l, w = g.uniform(.025, .075), g.uniform(.0012, .0024)
        d, e = np.array([math.cos(t), math.sin(t)]), np.array([-math.sin(t), math.cos(t)])
        q = [(px, pz) - d * l, (px, pz) + e * w, (px, pz) + d * l, (px, pz) - e * w]
        q = np.array([(p[0], y(p[0], p[1]) + .0014, p[1]) for p in q])
        b.quads([q], [q[:, [0, 2]]], 'dark', 0, flip=(q[1] - q[0])[2] * (q[2] - q[0])[0] - (q[1] - q[0])[0] * (q[2] - q[0])[2] < 0)


@_set
def block(seed=17, r=.40, high=.835, band=True, worn=.55):
    """a butcher's block: a piece of trunk with its bark, bound with iron, the top cut hollow by years of work"""
    b = Bag(seed)
    no = Noise(900 + seed, 16)
    n = 28
    bark = lambda a, h: 1 + .035 * np.cos(a * 3 + seed) + .030 * np.sin(a * 5 + 2 * seed) * (h < .3) + .012 * np.sin(a * 11)
    b.lathe([(r * 1.12, 0), (r * 1.06, .05), (r * 1.01, .22), (r, .45), (r * 1.01, high - .10), (r * .995, high - .012), (r * .97, high)], n, (0, 0, 0), 'bark', .012, 0., shape=bark)
    top = lambda x, z: high - .022 * worn * np.exp(-((x - .06) ** 2 + (z - .05) ** 2) / (r * .42) ** 2) - .010 * worn * step(.75, 1.0, np.hypot(x, z) / r) + .0022 * no(np.stack([x, 0 * x, z], -1), .05)
    a, k = np.linspace(0, TAU, n + 1), np.array([.985, .94, .82, .66, .48, .30, .14, .001])
    K, A = np.meshgrid(k, a, indexing='ij')
    f = np.where(K > .9, bark(A, high), 1 + (bark(A, high) - 1) * K)
    X, Z = np.cos(A) * K * r * f, -np.sin(A) * K * r * f
    b.grid(np.stack([X, top(X, Z), Z], -1), np.stack([X, Z], -1) + .5, 'end', b.group())
    _cuts(b, 60, .05, .05, top, (r * .28, r * .26))
    for q in range(3):                                         # it has dried and split from its rim inwards
        t = b.r.uniform(0, TAU)
        d, e = np.array([math.cos(t), math.sin(t)]), np.array([-math.sin(t), math.cos(t)])
        c = [d * r * .96 - e * .006, d * r * .96 + e * .006, d * r * b.r.uniform(.45, .65)]
        c = np.array([(p[0], top(p[0], p[1]) + .0015, p[1]) for p in c])
        b.tris([c[::-1]], [c[::-1][:, [0, 2]]], 'dark', 0)
    if band:
        for y in (high - .16, .13):
            q = 1.035 if y > .3 else 1.075
            b.lathe([(r * q - .012, y), (r * q, y + .003), (r * q, y + .047), (r * q - .012, y + .050)], n, (0, 0, 0), 'iron', .003, 0., shape=bark)
            for t in (.5, .62):                                    # riveted together
                b.lathe([(.009, 0), (.008, .005), (.001, .008)], 8, (math.cos(t) * r * q * bark(t, y), y + .025, -math.sin(t) * r * q * bark(t, y)), 'iron', axis=(math.cos(t), 0, -math.sin(t)))
    return b


@_set
def bench(seed=18, wide=.90, deep=.60, high=.85):
    """a block out of upright beams, as thick as an arm is long, bound by iron, on four legs"""
    b = Bag(seed)
    g = b.r
    thick, nx, nz = .20, round(wide / .15), round(deep / .15)
    top = lambda x, z: high - .016 * np.exp(-((x / (wide * .26)) ** 2 + (z / (deep * .28)) ** 2))
    for k in range(nz):                                        # set like bricks: nowhere do four corners meet
        cut = np.linspace(-.5, .5, nx + 1) if k % 2 else np.concatenate([[-.5], np.linspace(-.5, .5, nx + 1)[:-1] + .5 / nx, [.5]])
        for u, v in zip(cut, cut[1:]):
            x, z = (u + v) / 2 * wide, (k + .5) / nz * deep - deep / 2
            h = top(x, z) + g.uniform(-.0015, .0015)
            b.box((x, h - thick / 2, z), ((v - u) * wide / 2 - .0008, thick / 2, deep / nz / 2 - .0008), 'warm', 0., bev=.005, wob=.0, ends='end', along=1)
    _cuts(b, 44, 0, 0, lambda x, z: top(x, z) + .001, (wide * .2, deep * .2))
    for x in (-1, 1):
        for z in (-1, 1):
            px, pz = x * (wide / 2 - .075), z * (deep / 2 - .075)
            b.lathe([(.038, 0), (.044, .02), (.036, .10), (.046, .24), (.050, .34), (.040, .42), (.052, .47), (.052, high - thick + .002)], 14, (px, 0, pz), 'wood', .006)
    for y, w in ((.17, .05),):                                   # a frame between the legs, so that nothing rocks
        for z in (-1, 1):
            b.plank((-wide / 2 + .10, y, z * (deep / 2 - .075)), (wide / 2 - .10, y, z * (deep / 2 - .075)), w, .03, (0, 0, z), 'wood', 1, .005)
        for x in (-1, 1):
            b.plank((x * (wide / 2 - .075), y + .06, -deep / 2 + .10), (x * (wide / 2 - .075), y + .06, deep / 2 - .10), w, .03, (x, 0, 0), 'wood', 1, .005)
    for y in (high - .055, high - thick + .045):                 # two bands
        p, q = wide / 2 + .004, deep / 2 + .004
        for m, h in (((0, y, q), (p, .016, .003)), ((0, y, -q), (p, .016, .003)), ((p, y, 0), (.003, .016, q)), ((-p, y, 0), (.003, .016, q))):
            b.box(m, h, 'iron', bev=.0015, wob=0)
        for x in np.linspace(-p + .05, p - .05, 5):
            for z in (-1, 1):
                b.lathe([(.007, 0), (.006, .004), (.001, .006)], 8, (x, y, z * (q + .003)), 'iron', axis=(0, 0, z))
    return b


@_set
def hook(seed=19, long=.12):
    """an iron hook like an S, hung over something 34 mm thick at (0, 0, 0). Its point looks to the front"""
    b = Bag(seed)
    y = -long
    b.tube(b.bend([(0, -.014, .019), (0, .012, .019), (0, .021, 0), (0, .010, -.019), (0, -.03, -.016), (0, y * .6, -.004), (0, y + .012, -.017), (0, y - .012, -.012), (0, y - .020, .006), (0, y - .008, .022), (0, y + .016, .027)], 3),
           np.interp(np.linspace(0, 1, 31), [0, .06, .85, 1], [.0030, .0048, .0048, .0010]), 7, 'iron')
    return b


def rail(b, x0, x1, y, z, out=.32, r=.017, every=1.3, facing=1, posts=None):
    """an iron rail along a wall at z, on forged brackets `out` in front of it. facing: which way the wall looks. The hooks hang over it"""
    zr = z + facing * out
    x = np.linspace(x0, x1, max(3, int((x1 - x0) / .5)))
    b.tube(np.stack([x, y + .003 * np.sin(x * 5), np.full(len(x), zr)], 1), r, 10, 'iron')
    for e, s in ((x0, -1), (x1, 1)):                               # a knob at each end, so that no hook slides off
        b.lathe([(r, -.002), (r * 1.6, .004), (r * 1.75, .014), (r * 1.3, .026), (.001, .031)], 12, (e, y, zr), 'iron', axis=(s, 0, 0))
    n = max(2, round((x1 - x0) / every) + 1)
    for q in (np.linspace(x0 + .10, x1 - .10, n) if posts is None else posts):
        f = lambda *k: [(q, y + a, z + facing * c) for a, c in k]
        b.box((q, y + .02, z + facing * .006), (.024, .15, .006), 'iron', bev=.003, along=1, wob=.02)
        for k in (.145, -.105):
            b.lathe([(.009, 0), (.008, .004), (.001, .007)], 8, (q, y + k, z + facing * .012), 'iron', axis=(0, 0, facing))
        b.tube(b.bend(f((.10, .010), (.10, out * .55), (.085, out * .92), (.03, out), (-.012, out - .022), (-.020, out), (-.010, out + .022)), 3), .009, 8, 'iron')      # an arm that ends in a fork under the rail
        b.tube(b.bend(f((-.07, .010), (-.02, out * .30), (.095, out * .62)), 3), .0075, 8, 'iron')


if __name__ == '__main__':                                        # python3 meat.py LOOK.png: only to look at. python3 meat.py --into: the first food page of tiles.png anew, all others stay
    import sys
    if sys.argv[1] == '--into':
        f = os.path.join(GAME, 'shops', 'tiles.png')
        im = Image.open(f).convert('RGB')
        im.paste(Image.fromarray((page() * 255 + .5).astype('uint8')), (0, NAMES.index(TILE) * SIZE))
        im.save(f, optimize=True)
        m = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'mean.npy')
        a = np.load(m)
        a[NAMES.index(TILE)] = page().reshape(-1, 3).mean(0)
        np.save(m, a)
    else:
        Image.fromarray((page() * 255 + .5).astype('uint8')).resize((1024, 1024), Image.NEAREST).save(sys.argv[1])
    for q in (k.alone() for k in (hind, fore, roast, shin, dried, horseshoe, links, coil, steak, chop, mince, marrow, parcel, hide, drying, fleece, block, bench, hook)):
        print(sum(len(p) for p in q.p), 'triangles', np.ptp(np.concatenate(q.p).reshape(-1, 3), axis=0).round(3))

"""What hangs at the butcher's, made to be looked at from an arm's length: hind and fore quarters of beef, roasts on the rib with the eye of the meat at their ends, shins with the
sawn bone. The sheep's own pieces (game/animals) are pale with thin streaks, as fresh lamb is, but on a hook they read as bacon. So here everything is dark red under one cover of
fat, thick, cut flat, with bones one can count, and nothing is round and pale at its lower end. Every piece hangs down from (0, 0, 0), where the hook goes through; the covered side
is +z, the bones are behind. One picture for all of it (`page`), painted from the lamb and the bone the game already has."""
import math
import os

import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator

from hand import Bag, Noise, UP, v3

GAME = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'game')
SIZE = 256
# where on the picture (dots): left, top, width, height
COVER, INNER = (0, 0, 126, 158), (128, 0, 128, 158)
STEAK, CUT, BONE, FAT = (0, 160, 78, 96), (80, 160, 84, 96), (166, 160, 90, 46), (166, 208, 90, 48)
TILE = 'food0'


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


def dried(seed=5, long=.40):
    """basturma: a piece of beef pressed flat and dried under a crust of red pepper, on a string"""
    b = Bag(seed)
    r = b.r
    v = np.array([0, .06, .2, .5, .8, .94, 1.])
    s = Body(long, v, np.array([.030, .062, .078, .086, .080, .062, .030]) * (1 + r.uniform(-.06, .06, 7)), [.012, .022, .028, .031, .029, .022, .010], [.012, .022, .028, .031, .029, .022, .010], .012 * np.sin(v * 3 + seed), 0, .05, seed, .8)
    s.v = np.sin(np.linspace(-1, 1, 13) * math.pi / 2) / 2 + .5
    a, V = np.meshgrid(np.linspace(0, math.tau, 13), s.v)
    b.grid(s(V, a), np.stack([a * .05, V * long], -1) + r.random(2), 'rust', b.group())
    for q, up in ((0., True), (1., False)):
        c = s(np.full(13, q), np.linspace(0, math.tau, 13))
        m = c[:-1].mean(0)
        b.tris(np.array([[m, c[k + 1], c[k]] if up else [m, c[k], c[k + 1]] for k in range(12)]), np.zeros((12, 3, 2)) + c[None, :3, :2], 'rust', 0)
    b.tube([(-.03, -.03, 0), (-.012, .03, 0), (0, .05, 0), (.012, .03, 0), (.03, -.03, 0)], .0045, 4, 'rope')
    return b


if __name__ == '__main__':                                        # python3 meat.py LOOK.png: only to look at. python3 meat.py --into: the first food page of tiles.png anew, all others stay
    import sys
    from tiles import NAMES
    if sys.argv[1] == '--into':
        f = os.path.join(GAME, 'shops', 'tiles.png')
        im = Image.open(f).convert('RGB')
        im.paste(Image.fromarray((page() * 255 + .5).astype('uint8')), (0, NAMES.index(TILE) * SIZE))
        im.save(f, optimize=True)
        m = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mean.npy')
        a = np.load(m)
        a[NAMES.index(TILE)] = page().reshape(-1, 3).mean(0)
        np.save(m, a)
    else:
        Image.fromarray((page() * 255 + .5).astype('uint8')).resize((1024, 1024), Image.NEAREST).save(sys.argv[1])
    for q in (hind(), fore(), roast(), shin()):
        print(sum(len(p) for p in q.p), 'triangles', np.ptp(np.concatenate(q.p).reshape(-1, 3), axis=0).round(3))

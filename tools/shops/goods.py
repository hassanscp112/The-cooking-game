"""What stands on a grocer's shelves: turned and glazed pots, woven baskets, tied cloths, heaps of seed and spice. Made to be looked at from as near as a nose comes: everything round has
18 sides (from 16 on the ink sees a round thing), what is in a pot reaches its rim, lids sit on it. And pages(): the pictures for it, painted here, behind the scans of tiles.py.
python goods.py       puts these pictures behind the others in game/shops/tiles.png, without the scans"""
import math
import os

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
N = 18
SIZE = 256


# ------------------------------------------------------------ pictures
def _soft(r, n, cells):
    """round noise that goes on over the edges, about 0 +- 1. cells: (up, across)"""
    from PIL import Image
    g = r.normal(size=(cells[0], cells[1]))
    g = np.tile(g, (3, 3))
    c = np.asarray(Image.fromarray(g.astype('f4')).resize((n * 3, n * 3), Image.BICUBIC))[n:2 * n, n:2 * n]
    return (c - c.mean()) / c.std()


def _seeds(r, many, size, colour, vary, long=1.0, wrinkled=0., dark=.30):
    """seeds in heaps, one over the other, lit from above"""
    c = np.zeros((SIZE, SIZE, 3)) + np.array(colour) * dark
    Y, X = np.mgrid[:SIZE, :SIZE] + .5
    n = _soft(r, SIZE, (64, 64))
    for k in range(many):
        x, y, a = r.uniform(0, SIZE), r.uniform(0, SIZE), r.uniform(0, math.pi)
        s = size * r.uniform(.85, 1.15)
        dx, dy = (X - x + SIZE / 2) % SIZE - SIZE / 2, (Y - y + SIZE / 2) % SIZE - SIZE / 2
        u, v = (dx * math.cos(a) + dy * math.sin(a)) / (s * long), (-dx * math.sin(a) + dy * math.cos(a)) / s
        q = u * u + v * v
        on = q < 1
        h = np.sqrt(np.clip(1 - q, 0, 1))
        light = .50 + .42 * h - .20 * dy / s + wrinkled * n
        rim = np.clip((1 - q) / .22, .55, 1)
        me = np.array(colour) * (1 + r.normal() * vary) * (1 + r.normal(size=3) * vary * .35)
        c[on] = (me * (light * rim)[..., None])[on]
    return np.clip(c, 0, 1)


def pages():
    """in the order of GOODS in tiles.py"""
    from PIL import Image
    import foods
    out = foods.tiles(True)[0]
    assert len(out) == 2, len(out)
    r = np.random.default_rng(12)
    out.append(_seeds(r, 1500, 8.2, (.66, .30, .13), .10, 1.12))                         # lentils, the colours of grains/grain.gd
    out.append(_seeds(r, 620, 12.5, (.50, .56, .25), .08, 1.0))                          # peas
    out.append(_seeds(r, 1900, 6.4, (.21, .165, .135), .22, 1.0, .10, .35))              # peppercorns
    a, b, d = _soft(r, SIZE, (128, 128)), _soft(r, SIZE, (40, 40)), _soft(r, SIZE, (9, 9))
    out.append(np.clip(np.array([.76, .47, .10]) * (1 + .07 * a + .07 * b + .06 * d)[..., None], 0, 1))      # turmeric
    # a pot off the wheel: rings the fingers left, darker where the fire was, small chips
    rings = _soft(r, SIZE, (52, 2)) * .6 + _soft(r, SIZE, (19, 3)) * .5
    cloud, fine, chips = _soft(r, SIZE, (5, 5)), _soft(r, SIZE, (110, 90)), _soft(r, SIZE, (46, 40))
    k = (1 + .085 * rings + .10 * cloud + .05 * fine)[..., None]
    pot = np.array([.53, .305, .185]) * k
    pot = pot * (1 - .10 * np.clip(cloud, 0, 2)[..., None] * np.array([0, .5, 1]))
    pot = np.where((chips > 2.35)[..., None], np.array([.68, .50, .36]) * k, pot)
    out.append(np.clip(pot, 0, 1))
    # what was poured over it: green that ran down in streaks, brown where it is thin
    run, sag, spot = _soft(r, SIZE, (3, 46)) * .6 + _soft(r, SIZE, (7, 90)) * .4, _soft(r, SIZE, (6, 7)), _soft(r, SIZE, (90, 90))
    thin = np.clip(.5 + .34 * run + .28 * sag, 0, 1)[..., None]
    pour = (np.array([.33, .29, .14]) * (1 - thin) + np.array([.205, .335, .215]) * thin) * (1 + .10 * run + .045 * spot)[..., None]
    out.append(np.clip(pour, 0, 1))
    # willow: the weave and the plaited rim of the basket one gathers with, the same as in one's hand
    im = np.asarray(Image.open(os.path.join(foods.GAME, 'gather/gather.png')).convert('RGB'), float) / 255
    weave = im[0:48, 0:256]
    out.append(np.tile(weave, (6, 1, 1))[:SIZE])
    plait = im[49:63, 0:256]
    out.append(np.tile(np.asarray(Image.fromarray((plait * 255).astype('uint8')).resize((256, 16), Image.NEAREST), float) / 255, (16, 1, 1)))
    return out


if __name__ == '__main__':
    import sys
    sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
    from PIL import Image
    from tiles import GOODS, NAMES
    f = os.path.join(HERE, '..', '..', 'game', 'shops', 'tiles.png')
    old = np.asarray(Image.open(f).convert('RGB'))[:(len(NAMES) - len(GOODS)) * SIZE]
    pile = np.concatenate([old] + [(p * 255 + .5).astype('uint8') for p in pages()])
    Image.fromarray(pile).save(f, optimize=True)
    s = open(f + '.import').read().splitlines()
    open(f + '.import', 'w').write('\n'.join('slices/vertical=%d' % len(NAMES) if q.startswith('slices/vertical') else q for q in s) + '\n')
    m = os.path.join(HERE, 'mean.npy')
    mean = pile.reshape(len(NAMES), -1, 3).mean(1) / 255
    was = np.load(m)
    mean[:len(NAMES) - len(GOODS)] = was[:len(NAMES) - len(GOODS)]
    np.save(m, mean)
    sys.exit()

from hand import TAU, UP, Bag, Noise, place, step, unit, v3      # noqa: E402  (the pictures above want nothing of this)
from tiles import METRES                                        # noqa: E402

SOFT = Noise(41)


# ------------------------------------------------------------ round things
def turned(b, prof, at, tile='pot', n=N, scale=4., glaze=None, wob=.006, turn=None, squash=(1., 1.), shape=None, lean=(0., 0.)):
    """what comes off a wheel. prof: (radius, height) up the outside, over the rim, down the inside. scale: how often the picture lies on two metres.
    glaze: (picture, how high it begins, how far it runs up and down)"""
    r = b.r
    prof = np.asarray(prof, float)
    turn = r.random() * TAU if turn is None else turn
    an = np.linspace(0, TAU, n + 1) + turn
    seed = r.random() * 40
    ring = np.stack([np.cos(an), np.sin(an)], 1)
    ring[-1] = ring[0]
    f = 1 + wob * SOFT(np.stack([ring[:, 0], ring[:, 1], ring[:, 0] * 0 + seed], 1), .8)
    A, R = np.meshgrid(an, prof[:, 0])
    H = np.repeat(prof[:, 1:], n + 1, 1)
    W = R * f[None]
    if shape is not None:
        W = W * shape(A - turn, H)
    c, s = ring[:, 0][None], ring[:, 1][None]
    P = np.stack([c * W * squash[0] + H * lean[0], H, -s * W * squash[1] + H * lean[1]], -1) + np.asarray(at, float)
    up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    big = prof[:, 0].max()
    around = max(1, round(big * TAU * scale / METRES)) * METRES       # whole pictures round it, so there is no seam
    U = np.stack([np.repeat(((an - turn) / TAU * around)[None], len(prof), 0), np.repeat(-up[:, None] * scale, n + 1, 1)], -1) + r.random(2) * 2
    blend = np.zeros((len(prof), n + 1, 2))
    if glaze:
        line = glaze[1] + glaze[2] * (SOFT(np.stack([ring[:, 0], ring[:, 1], ring[:, 0] * 0 + seed + 9], 1), .33) + .4 * np.sin(an * 5 + seed))
        i = np.arange(len(prof))[:, None]
        blend[..., 0] = np.where(i <= np.argmax(prof[:, 1]) + 1, step(-.010, .016, H - line[None]), 1.)
    g = b.group()
    flat = np.abs(np.diff(prof[:, 1])) < np.abs(np.diff(prof[:, 0])) * .25
    q = lambda X: np.stack([X[:-1, :-1], X[:-1, 1:], X[1:, 1:], X[1:, :-1]], 2)
    PP, UU, BB = q(P), q(U), q(blend)
    for k in np.nonzero(flat)[0]:                                     # a bottom or a board: the picture lies on it
        UU[k] = q(np.stack([P[k:k + 2, :, 0], P[k:k + 2, :, 2]], -1) * scale)[0]
    i = [0, 1, 2, 0, 2, 3]
    b.tris(PP[:, :, i].reshape(-1, 3, 3), UU[:, :, i].reshape(-1, 3, 2), (tile, glaze[0], tile) if glaze else tile, g, BB[:, :, i].reshape(-1, 3, 2))


def curve(points, n=3):
    """more places on a soft line through these, so that a belly is round from the side too"""
    return Bag(0).bend([(x, y, 0) for x, y in points], n)[:, :2]


def mound(b, at, r, high, tile, scale=5., n=N, squash=(1., 1.), rough=.004, seed=0):
    """seed or spice in a pot, up to its rim and over it"""
    no = Noise(300 + seed, 16)
    rings = 4
    an = np.linspace(0, TAU, n + 1)
    A, R = np.meshgrid(an, np.linspace(1, 0, rings + 1))
    X, Z = np.cos(A) * R * r * squash[0], -np.sin(A) * R * r * squash[1]
    X[:, -1], Z[:, -1] = X[:, 0], Z[:, 0]
    Y = high * (1 - R ** 1.7) + rough * no(np.stack([X, Z * 0, Z], -1), .05) * (R < .99)
    b.grid(np.stack([X, Y, Z], -1) + np.asarray(at, float), np.stack([X, Z], -1) * scale + b.r.random(2) * 2, tile, b.group())


def cork(b, at, r, tile='end'):
    turned(b, [(r, -.004), (r * 1.12, .018), (r * .95, .026), (.001, .027)], at, tile, 10, 6., wob=.03)


def lid(b, at, r, tile='warm'):
    """a turned board with a knob. at: the middle of the pot's rim"""
    turned(b, [(r - .006, -.001), (r + .008, .004), (r + .008, .014), (r - .004, .019), (r * .30, .022), (r * .17, .030), (r * .20, .046), (r * .13, .054), (.001, .056)], at, tile, N, 2., wob=.004)


def tied(b, at, r, tile='linen', fall=.045):
    """a cloth over the mouth, tied down with a string, its hem in folds. at: the middle of the rim, r: the rim's half width"""
    k = b.r.uniform(0, TAU)
    folds = lambda A, H: 1 + np.where(H < -.022, .085, .012) * np.sin(A * 9 + k) + np.where(H < -.022, .05, 0) * np.sin(A * 5 + 2 * k)
    p = [(r + .020, -fall), (r + .010, -.032), (r + .001, -.022), (r + .005, -.010), (r + .003, .002), (r - .012, .008), (r * .5, .013), (.001, .010)]
    turned(b, p, at, tile, 24, 3., shape=folds, wob=0)
    a = np.linspace(0, TAU, N + 1)[:-1]
    b.ring(np.stack([np.cos(a) * (r + .004), 0 * a - .022, -np.sin(a) * (r + .004)], -1) + np.asarray(at, float), .0045, 5, 'rope')


def handles(b, at, a0, points, r=.012, many=2, tile='pour'):
    """ears from the neck to the shoulder. points: (radius, height) along the ear"""
    for k in range(many):
        a = a0 + TAU * k / many
        o = v3(math.cos(a), 0, -math.sin(a))
        way = b.bend([np.asarray(at, float) + o * x + UP * y for x, y in points], 3)
        b.tube(way, r, 7, tile, flat=1.35)


def jug(b, at, r, h, stop='cork', turn=0., ears=2, glaze='pour'):
    """a jar for oil: a small foot, a round belly, a neck one's hand goes round, two ears"""
    p = curve([(.52 * r, 0), (.70 * r, h * .10), (.96 * r, h * .33), (.97 * r, h * .52), (.70 * r, h * .72), (.37 * r, h * .85)])
    n = .33 * r
    p = np.concatenate([[(.50 * r, .004)], p, [(n, h * .90), (n * 1.02, h * .945), (n * 1.42, h * .975), (n * 1.42, h * .995), (n * 1.10, h), (n * .95, h * .97), (n * .9, h * .9)]])
    turned(b, p, at, 'pot', glaze=(glaze, h * .47, h * .10) if glaze else None, turn=turn)
    at = np.asarray(at, float)
    if stop == 'cork':
        cork(b, at + UP * h * .985, n * 1.0)
    elif stop:
        tied(b, at + UP * h, n * 1.42, fall=.05)
    if ears:
        handles(b, at, turn + .4, [(n * 1.02, h * .925), (r * .74, h * .93), (r * .92, h * .82), (r * .80, h * .665)], .009 + r * .03, ears, glaze or 'pot')


def litter(b, at, hx, hz, high, seed=0, turn=0.):
    """straw shaken out in a crate, into all its corners. hx, hz: half its width and depth inside, with turn = Q the other way round"""
    X, Z = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(-1, 1, 9))
    edge = np.maximum(np.abs(X), np.abs(Z))
    Y = high * (1 - .22 * edge ** 3) + .010 * SOFT(np.stack([X * hx, X * 0 + seed, Z * hz], -1), .07)
    c, s = math.cos(turn), math.sin(turn)
    if abs(s) > .7:                                            # said as it lies in the room
        c, s = 1., 0.
    P = np.stack([X * hx * c + Z * hz * s, Y, Z * hz * c - X * hx * s], -1) + np.asarray(at, float)
    b.grid(P[::-1], np.stack([X * hx, Z * hz], -1)[::-1] + b.r.random(2), 'straw', b.group())


def crock(b, at, r, h, full=None, top=None, glaze=True, turn=0., heap=.05, seed=0, tile='pour'):
    """a wide pot for a shelf. full: what one sees in it up to the rim. top: 'lid' or 'cloth'"""
    e = .011 + r * .02
    p = curve([(.70 * r, 0), (.86 * r, h * .12), (r, h * .42), (.98 * r, h * .66), (.86 * r, h * .84), (.80 * r, h * .91)])
    m = .84 * r
    p = np.concatenate([[(.68 * r, .004)], p, [(m, h * .945), (m + .006, h * .975), (m, h), (m - e * .6, h), (m - e, h * .97), (m - e, h * .80)]])
    turned(b, p, at, 'pot', glaze=(tile, h * .52, h * .09) if glaze else None, turn=turn)
    at = np.asarray(at, float)
    if top == 'lid':
        lid(b, at + UP * h, m)
    elif top:
        tied(b, at + UP * h, m + .004)
    else:
        mound(b, at + UP * h * .93, m - e + .003, heap, full or 'flour', seed=seed)


def bowl(b, at, r, h, tile='warm', t=.010, full=None, heap=.03, squash=(1., 1.), scale=2., glaze=None):
    p = curve([(.50 * r, h * .10), (.74 * r, h * .30), (.92 * r, h * .64), (r, h * .95)])
    q = curve([(r - t, h * .95), (.90 * r - t, h * .62), (.68 * r - t, h * .30), (.38 * r, h * .16)])
    p = np.concatenate([[(.44 * r, 0), (.46 * r, h * .06)], p, [(r - t * .3, h), (r - t * .8, h)], q, [(.001, h * .14)]])
    turned(b, p, at, tile, scale=scale, squash=squash, glaze=glaze and (glaze, h * .5, h * .1))
    if full:
        mound(b, np.asarray(at, float) + UP * h * .80, r * .94 - t, heap, full, squash=squash)


def basket(b, at, r, h, flare=1.14, squash=(1., 1.), turn=0., floor=.02, handle=None, n=N, rim=.013):
    """willow: a woven wall that bulges a little, a plaited rim, a foot"""
    lo = r / flare
    w = .011
    side = curve([(lo * .985, .012), (lo * 1.05, h * .33), (r * .99, h * .70), (r, h)])
    ins = curve([(r - w, h), (r * .97 - w, h * .66), (lo * 1.03 - w, h * .33), (lo - w, floor)], 2)
    turned(b, np.concatenate([[(lo * .95, 0)], side]), at, 'weave', n, 5., squash=squash, turn=turn, wob=.012)
    turned(b, np.concatenate([ins, [(.001, floor)]]), at, 'weave', n, 5., squash=squash, turn=turn, wob=.012)
    a = np.linspace(0, TAU, n + 1)[:-1] + turn
    line = lambda q, y: np.stack([np.cos(a) * q * squash[0], 0 * a + y, -np.sin(a) * q * squash[1]], -1) + np.asarray(at, float)
    plait(b, line(r - w / 2, h), rim)
    plait(b, line(lo * .97, .010), rim * .75)
    if handle:
        t = np.linspace(0, math.pi, 13)
        c, s = math.cos(turn), math.sin(turn)
        q = r - w / 2
        arch = np.stack([np.cos(t) * q * c, h - .03 + np.sin(t) ** .8 * (handle + .03), -np.cos(t) * q * s], -1) * [squash[0], 1, squash[1]] + np.asarray(at, float)
        start = len(b.p)
        b.tube(arch, .012, 7, 'plait')
        _plaited(b, start)


def _plaited(b, start):
    """tube and ring lay a picture in metres: a plait wants its strands across, and small"""
    for i in range(start, len(b.u)):
        b.u[i] = np.stack([b.u[i][..., 1] * 5, b.u[i][..., 0] * 5], -1)


def plait(b, pts, r):
    start = len(b.u)
    b.ring(pts, r, 6, 'plait')
    _plaited(b, start)


def sack(b, at, r, h, full, seed=0, slump=(0., 0.), heap=.07, scale=5., n=20):
    """an open sack, its rim rolled down, full to the top"""
    no = Noise(200 + seed, 16)
    f = .050
    belly = curve([(.74, 0), (.99, .07), (1.06, .25), (1.02, .52), (.94, .74), (.88, .87)]) * [r, h]
    y = h * .87
    m = .88 * r
    rim = [(m + f * .55, y - f * .55), (m + f * .82, y - f * .10), (m + f * .70, y + f * .42), (m + f * .20, y + f * .72), (m - f * .25, y + f * .50), (m - f * .38, y - f * .1)]
    bulge = lambda A, H: 1 + .055 * no(np.stack([np.cos(A), H / r * 1.2, np.sin(A)], -1), .7) + .016 * np.sin(A * 10 + seed) * step(h * .5, h * .9, H)
    turned(b, np.concatenate([belly, rim]), at, 'sack', n, 2., shape=bulge, lean=slump, wob=0)
    at = np.asarray(at, float) + [y * slump[0], y - f * .06, y * slump[1]]
    mound(b, at, m - f * .10, heap, full, scale, n, rough=.010, seed=seed)


def shut_sack(b, at, r, h, seed=0, slump=(0., 0.), n=20):
    """one that nobody has opened yet: a neck with a rope round it"""
    no = Noise(230 + seed, 16)
    p = curve([(.76 * r, 0), (1.0 * r, h * .08), (1.07 * r, h * .26), (1.02 * r, h * .48), (.84 * r, h * .66), (.46 * r, h * .78), (.19 * r, h * .835)])
    p = np.concatenate([p, [(.17 * r, h * .86), (.26 * r, h * .91), (.36 * r, h * .97), (.30 * r, h * 1.0), (.14 * r, h * .95), (.001, h * .93)]])
    fold = lambda A, H: 1 + .06 * no(np.stack([np.cos(A), H / r * 1.2, np.sin(A)], -1), .7) + step(h * .55, h * .80, H) * .10 * np.sin(A * 7 + seed) + step(h * .84, h * .95, H) * .14 * np.sin(A * 5 + seed)
    turned(b, p, at, 'sack', n, 2., shape=fold, lean=slump, wob=0)
    a = np.linspace(0, TAU, 13)[:-1]
    c = np.asarray(at, float) + [h * .85 * slump[0], h * .85, h * .85 * slump[1]]
    for y in (-.008, .006):
        b.ring(np.stack([np.cos(a) * (.19 * r + .003), 0 * a + y, -np.sin(a) * (.19 * r + .003)], -1) + c, .008, 5, 'rope')


def real(b, name, at, turn=0., size=1., tilt=0., roll=0.):
    """one of the game's own foods, or a pot it stands in the pantry with"""
    import foods
    foods.into(b, name, place(at, turn, tilt, roll, size), True)
    if name == 'honey_pot':
        foods.into(b, 'cloth', place(at, turn, tilt, roll, size), True)

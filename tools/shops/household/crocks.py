"""Clay, wood and willow of the village, and all that is kept in it: jugs, pitchers, flasks, crocks, bowls, plates, cups, baskets, sacks, crates, bunches of herbs, strings of onions,
garlic and chilies, every food of the game, alone or in heaps. Made to be looked at from as near as a nose comes: everything round has 20 sides, what is in a pot reaches its rim, lids sit.

    from household import crocks
    crocks.jug(b, (x, y, z), .10, .28, seed=3)            r: half its width, h: its height. at: the middle of what it stands on
Every thing of the same name with another seed is another one: other proportions, another glaze. Want it exactly so: look='green' (see LOOKS).   python household/show.py crocks   shows them all"""
import math

import numpy as np

import foods
from hand import TAU, UP, Bag, Noise, place, step, unit, v3
from tiles import METRES

N = 20
PLAINER = [False]                                              # crocks.PLAINER[0] = True: 14 sides and simpler lines, for what stands on a high shelf or behind other things


FINE = Bag.fine = []                                           # what comes off the wheel keeps its curves: make.py thins these by 1.5 mm at most, see `small` there
SOFT = Noise(41)
# what a thing is made of: (clay, what was poured over its upper half or None)
LOOKS = {'green': ('pot', 'pour'), 'red': ('pot', None), 'pale': ('buff', None), 'honey': ('buff', 'honeyed'), 'milk': ('pot', 'slip'), 'leek': ('buff', 'pour'), 'brown': ('honeyed', None), 'white': ('slip', None),
         'wood': ('warm', None), 'grey': ('grey', None), 'dark': ('dark', None)}
CLAY = ('green', 'honey', 'milk', 'red', 'leek', 'pale', 'brown')


def _look(look, seed, among=CLAY):
    return LOOKS[look or among[(seed * 5 + seed // 7) % len(among)]]


def _dice(seed):
    return np.random.default_rng(900 + seed)


# ------------------------------------------------------------ what the shapes are made with
def turned(b, prof, at, tile='pot', n=N, scale=4., glaze=None, wob=.006, turn=None, squash=(1., 1.), shape=None, lean=(0., 0.), band=None):
    """what comes off a wheel. prof: (radius, height) up the outside, over the rim, down the inside. scale: how often the picture lies on two metres.
    glaze: (picture, how high it begins, how far it runs up and down). band: (picture, from, to): a stripe painted round it"""
    r = b.r
    n = min(n, 14) if PLAINER[0] else n
    prof = np.asarray(prof, float)
    top = int(np.argmax(prof[:, 1]))
    if band:                                                       # a ring of corners at each edge of the stripe
        for y in band[1:]:
            k = next((i for i in range(top) if prof[i, 1] <= y < prof[i + 1, 1]), None)
            if k is not None:
                prof = np.insert(prof, k + 1, prof[k] + (prof[k + 1] - prof[k]) * (y - prof[k, 1]) / (prof[k + 1, 1] - prof[k, 1]), 0)
                top += 1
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
        W[:, -1] = W[:, 0]
    c, s = ring[:, 0][None], ring[:, 1][None]
    P = np.stack([c * W * squash[0] + H * lean[0], H, -s * W * squash[1] + H * lean[1]], -1) + np.asarray(at, float)
    up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
    big = prof[:, 0].max()
    around = max(1, round(big * TAU * scale / METRES)) * METRES       # whole pictures round it, so there is no seam
    U = np.stack([np.repeat(((an - turn) / TAU * around)[None], len(prof), 0), np.repeat(-up[:, None] * scale, n + 1, 1)], -1) + r.random(2) * 2
    blend = np.zeros((len(prof), n + 1, 2))
    i = np.arange(len(prof))[:, None]
    if glaze:
        line = glaze[1] + glaze[2] * (SOFT(np.stack([ring[:, 0], ring[:, 1], ring[:, 0] * 0 + seed + 9], 1), .33) + .4 * np.sin(an * 5 + seed))
        blend[..., 0] = np.where(i <= top + 1, step(-.010, .016, H - line[None]), 1.)
    g = b.group()
    if not PLAINER[0]:
        FINE.append(g)
    flat = np.abs(np.diff(prof[:, 1])) < np.abs(np.diff(prof[:, 0])) * .25
    q = lambda X: np.stack([X[:-1, :-1], X[:-1, 1:], X[1:, 1:], X[1:, :-1]], 2)
    PP, UU, BB = q(P), q(U), q(blend)
    for k in np.nonzero(flat)[0]:                                     # a bottom or a board: the picture lies on it
        UU[k] = q(np.stack([P[k:k + 2, :, 0], P[k:k + 2, :, 2]], -1) * scale)[0]
    i = [0, 1, 2, 0, 2, 3]
    y = (prof[1:, 1] + prof[:-1, 1]) / 2
    striped = (np.arange(len(y)) < top) & (y > band[1]) & (y < band[2]) if band else np.zeros(len(y), bool)
    for on, what in ((~striped, (tile, glaze[0], tile) if glaze else tile), (striped, band and band[0])):
        if on.any():
            b.tris(PP[on][:, :, i].reshape(-1, 3, 3), UU[on][:, :, i].reshape(-1, 3, 2), what, g, BB[on][:, :, i].reshape(-1, 3, 2))


def curve(points, n=2):
    n = 1 if PLAINER[0] else n
    """more places on a soft line through these, so that a belly is round from the side too"""
    return Bag(0).bend([(x, y, 0) for x, y in points], n)[:, :2]


GRAIN = {'lentils': 12., 'peas': 15., 'peppercorn': 13., 'chickpeas': 11.}      # how small the picture must lie so that a lentil is as big as the ones one buys


def mound(b, at, r, high, tile, scale=5., n=N, squash=(1., 1.), rough=.004, seed=0):
    """seed or spice in a pot, up to its rim and over it: lentils, peas, peppercorn, turmeric, flour, straw ..."""
    scale = GRAIN.get(tile, scale)
    no = Noise(300 + seed, 16)
    rings = 4
    an = np.linspace(0, TAU, n + 1)
    A, R = np.meshgrid(an, np.linspace(1, 0, rings + 1))
    X, Z = np.cos(A) * R * r * squash[0], -np.sin(A) * R * r * squash[1]
    X[:, -1], Z[:, -1] = X[:, 0], Z[:, 0]
    Y = high * (1 - R ** 2.2) + rough * no(np.stack([X, Z * 0, Z], -1), .05) * (R < .99)
    b.grid(np.stack([X, Y, Z], -1) + np.asarray(at, float), np.stack([X, Z], -1) * scale + b.r.random(2) * 2, tile, b.group())


def cork(b, at, r, tile='end'):
    turned(b, [(r, -.004), (r * 1.12, .018), (r * .95, .026), (.001, .027)], at, tile, 12, 6., wob=.03)


def lid(b, at, r, tile='warm', seed=0):
    """with a knob. at: the middle of the pot's rim, r: the rim's half width. In wood it is a turned board, in clay it rises a little"""
    if tile in ('warm', 'wood', 'grey', 'dark'):
        turned(b, [(r - .006, -.001), (r + .008, .004), (r + .008, .014), (r - .004, .019), (r * .30, .022), (r * .17, .030), (r * .20, .046), (r * .13, .054), (.001, .056)], at, tile, N, 2., wob=.004)
    else:
        e = r * (.22 + .10 * (seed % 3))
        turned(b, [(r - .008, -.002), (r + .005, .001), (r + .007, .007), (r - .004, .012), (r * .72, .012 + e * .55), (r * .34, .012 + e * .95), (r * .15, .013 + e), (r * .15, .020 + e), (r * .24, .032 + e), (r * .18, .043 + e), (.001, .046 + e)], at, tile, N, 4., wob=.004)


def tied(b, at, r, tile='linen', fall=.045):
    """a cloth over the mouth, tied down with a string, its hem in folds. at: the middle of the rim, r: the rim's half width"""
    k = b.r.uniform(0, TAU)
    folds = lambda A, H: 1 + np.where(H < -.022, .085, .012) * np.sin(A * 9 + k) + np.where(H < -.022, .05, 0) * np.sin(A * 5 + 2 * k)
    p = [(r + .020, -fall), (r + .010, -.032), (r + .001, -.022), (r + .005, -.010), (r + .003, .002), (r - .012, .008), (r * .5, .013), (.001, .010)]
    turned(b, p, at, tile, 26, 3., shape=folds, wob=0)
    a = np.linspace(0, TAU, N + 1)[:-1]
    b.ring(np.stack([np.cos(a) * (r + .004), 0 * a - .022, -np.sin(a) * (r + .004)], -1) + np.asarray(at, float), .0045, 5, 'rope')


def handles(b, at, a0, points, r=.012, many=2, tile='pour', flat=1.35):
    """ears from the neck to the shoulder. points: (radius, height) along the ear"""
    for k in range(many):
        a = a0 + TAU * k / many
        o = v3(math.cos(a), 0, -math.sin(a))
        way = b.bend([np.asarray(at, float) + o * x + UP * y for x, y in points], 3)
        b.tube(way, r, 7, tile, flat=flat)


def _band(e, h, look, lo, hi):
    """a third of them has a stripe painted round the shoulder"""
    if look[1] or e.random() > .5:
        return None
    y = h * e.uniform(lo, hi)
    return ('slip' if look[0] != 'slip' else 'honeyed', y, y + max(.010, h * .06))


# ------------------------------------------------------------ clay and wood
def jug(b, at, r, h, stop='cork', turn=None, ears=2, look=None, seed=0):
    """a jar for oil or water: a small foot, a round belly, a neck one's hand goes round, two ears. stop: 'cork', 'cloth' or None (open)"""
    e = _dice(seed)
    clay, pour = lk = _look(look, seed)
    low, neck = e.uniform(-.05, .05), e.uniform(.30, .38)
    turn = e.uniform(0, TAU) if turn is None else turn
    p = curve([(.54 * r, 0), (.72 * r, h * .10), (.96 * r, h * (.32 + low)), (.98 * r, h * (.50 + low)), (.72 * r, h * (.71 + low * .6)), (neck * 1.10 * r, h * .85)])
    n = neck * r
    lip = e.uniform(1.30, 1.50)
    p = np.concatenate([[(.50 * r, .004)], p, [(n, h * .90), (n * 1.02, h * .945), (n * lip, h * .972), (n * lip, h * .992), (n * 1.12, h), (n * .90, h * .985), (n * .84, h * .93), (n * .84, h * .80)]])
    turned(b, p, at, clay, glaze=(pour, h * e.uniform(.40, .62), h * .09) if pour else None, turn=turn, band=_band(e, h, lk, .55, .66))
    at = np.asarray(at, float)
    if stop == 'cork':
        cork(b, at + UP * h * .985, n * .94)
    elif stop:
        tied(b, at + UP * h, n * lip, fall=.05)
    else:
        turned(b, [(n * .85, 0), (.001, .001)], at + UP * h * .82, 'dark', 12)
    if ears:
        out = e.uniform(.70, .80)
        handles(b, at, turn + .4, [(n * 1.02, h * .925), (r * out, h * .93), (r * (out + .17), h * .82), (r * .80, h * (.665 + low * .6))], .008 + r * .03, ears, pour or clay)


def pitcher(b, at, r, h, turn=0., look=None, seed=0, full=None):
    """for water or milk: a mouth pulled out to pour from, one handle on the other side. turn: where the spout points. full: a tile for what is in it"""
    e = _dice(seed)
    clay, pour = lk = _look(look, seed)
    m = e.uniform(.62, .72)
    p = curve([(.66 * r, 0), (.88 * r, h * .10), (r, h * .30), (.94 * r, h * .48), (.70 * r, h * .70), (m * .92 * r, h * .82), (m * r, h * .97)])
    t = .008
    p = np.concatenate([[(.62 * r, .004)], p, [(m * r + .001, h), (m * r - t * .6, h), (m * r - t, h * .97), (m * .92 * r - t, h * .82), (.70 * r - t, h * .70), (.70 * r - t, h * .66)]])
    beak = lambda A, H: 1 + .42 * np.exp(-((np.abs((A + math.pi) % TAU - math.pi)) / .36) ** 2) * step(h * .74, h * 1.0, H) - .05 * np.exp(-((np.abs((A + math.pi) % TAU - math.pi) - .75) / .3) ** 2) * step(h * .74, h, H)
    turned(b, p, at, clay, 24, glaze=(pour, h * e.uniform(.38, .6), h * .08) if pour else None, turn=turn, shape=beak, wob=.004, band=_band(e, h, lk, .30, .42))
    at = np.asarray(at, float)
    turned(b, [(.70 * r - t + .001, 0), (.001, .001)], at + UP * h * .67, full or 'dark', N)
    handles(b, at, turn + math.pi, [(m * r * .97, h * .93), (r * 1.10, h * .97), (r * 1.36, h * .74), (r * 1.18, h * .46), (r * .95, h * .36)], .007 + r * .045, 1, pour or clay, 1.5)


def flask(b, at, r, h, look=None, seed=0, stop=True, turn=None):
    """a small one for oil or vinegar: round, a short neck with a cork, an ear for one finger"""
    e = _dice(seed)
    clay, pour = lk = _look(look, seed)
    turn = e.uniform(0, TAU) if turn is None else turn
    s = e.uniform(-.04, .06)
    n = r * e.uniform(.30, .36)
    p = curve([(.60 * r, 0), (.82 * r, h * .08), (r, h * (.30 + s)), (.93 * r, h * (.50 + s)), (.62 * r, h * (.67 + s * .5)), (n * 1.12, h * .77)])
    p = np.concatenate([[(.56 * r, .003)], p, [(n, h * .85), (n * 1.40, h * .905), (n * 1.42, h * .945), (n, h * .965), (n * .8, h * .95)]])
    turned(b, p, at, clay, glaze=(pour, h * e.uniform(.35, .6), h * .08) if pour else None, turn=turn, band=_band(e, h, lk, .42, .55))
    handles(b, at, turn + .6, [(n * .98, h * .86), (n * 2.3, h * .90), (r * .92, h * .78), (r * .74, h * (.62 + s * .5))], .0035 + r * .055, 1, pour or clay)
    if stop:
        cork(b, np.asarray(at, float) + UP * h * .96, n * .90)


def crock(b, at, r, h, full=None, top=None, turn=None, heap=.05, look=None, seed=0):
    """a wide pot for a shelf, in three shapes. full: the tile one sees in it up to its rim. top: 'lid' (wood), 'clay' (its own lid) or 'cloth'"""
    k = .011 + r * .02
    e = _dice(seed)
    clay, pour = lk = _look(look, seed)
    s = [[(.70, 0), (.86, .12), (1, .42), (.98, .66), (.86, .84), (.80, .91)],
         [(.88, 0), (.95, .06), (.98, .30), (1, .60), (.97, .82), (.82, .91)],
         [(.62, 0), (.74, .14), (.94, .46), (1, .68), (.92, .84), (.80, .91)]][int(e.integers(3))]
    p = curve(np.array(s) * [r, h])
    m = .84 * r
    p = np.concatenate([[(s[0][0] * r * .95, .004)], p, [(m, h * .945), (m + .006, h * .975), (m, h), (m - k * .6, h), (m - k, h * .97), (m - k, h * .80)]])
    turned(b, p, at, clay, glaze=(pour, h * e.uniform(.42, .66), h * .08) if pour else None, turn=turn, band=_band(e, h, lk, .55, .72))
    at = np.asarray(at, float)
    if top in ('lid', 'clay'):
        lid(b, at + UP * h, m, 'warm' if top == 'lid' else pour or clay, seed)
    elif top:
        tied(b, at + UP * h, m + .004)
    elif full:
        mound(b, at + UP * h * .93, m - k + .003, heap, full, seed=seed)
    else:
        turned(b, [(m - k + .001, 0), (.001, .001)], at + UP * h * .81, 'dark', N)


def bowl(b, at, r, h, full=None, heap=.03, look='wood', seed=0, t=.009, squash=(1., 1.), turn=None):
    """a real inside, a foot, a rim. full: a tile, up to the rim. In clay with look='green' and so on"""
    clay, pour = lk = _look(look, seed)
    e = _dice(seed)
    q = e.uniform(-.05, .05)
    p = curve([(.50 * r, h * .10), ((.76 + q) * r, h * .30), ((.93 + q * .4) * r, h * .64), (r, h * .95)])
    i = curve([(r - t, h * .95), ((.91 + q * .4) * r - t, h * .62), ((.70 + q) * r - t, h * .30), (.38 * r, h * .16)])
    p = np.concatenate([[(.44 * r, 0), (.47 * r, h * .06)], p, [(r - t * .3, h), (r - t * .8, h)], i, [(.001, h * .14)]])
    wood = clay in ('warm', 'wood', 'grey', 'dark')
    turned(b, p, at, clay, scale=2. if wood else 4., squash=squash, turn=turn, glaze=pour and (pour, h * .5, h * .1), band=None if wood else _band(e, h, lk, .62, .72))
    if full:
        mound(b, np.asarray(at, float) + UP * h * .80, r * .94 - t, heap, full, squash=squash, seed=seed)


def plate(b, at, r=.12, look=None, seed=0, tilt=None):
    """tilt: (lean, turn): it stands on its edge, leaning against something, at: where its edge touches the board"""
    clay, pour = _look(look, seed, ('milk', 'green', 'wood', 'honey', 'white', 'wood'))
    h = r * .17
    p = [(.52 * r, 0), (.55 * r, .004), (.70 * r, h * .35), (.92 * r, h * .82), (r, h * .96), (r * .995, h * 1.08), (r * .97, h * 1.06), (.76 * r, h * .72), (.60 * r, h * .42), (.30 * r, h * .36), (.001, h * .36)]
    if tilt:
        q = Bag(seed)
        turned(q, p, (0, 0, 0), clay, 24, 2. if pour is None else 4., glaze=pour and (pour, h * .5, h * .1), wob=.003)
        m = place((0, 0, 0), tilt[1]) @ place((0, r * math.cos(tilt[0]), 0), 0, math.pi / 2 - tilt[0])
        m[:3, 3] += np.asarray(at, float)
        b.take(q, m)
    else:
        turned(b, p, at, clay, 24, 2. if pour is None else 4., glaze=pour and (pour, h * .5, h * .1), wob=.003)


def plates(b, at, r=.12, many=4, seed=0):
    """one on the other, none quite in the middle"""
    e = _dice(seed)
    for k in range(many):
        plate(b, np.asarray(at, float) + [e.uniform(-.005, .005), k * r * .075, e.uniform(-.005, .005)], r * (1 - .012 * k), None, seed + k)


def bowls(b, at, r=.09, h=.055, many=3, seed=0, look=None):
    """one in the other"""
    e = _dice(seed)
    for k in range(many):
        bowl(b, np.asarray(at, float) + [e.uniform(-.004, .004), k * h * .32, e.uniform(-.004, .004)], r * (1 - .01 * k), h, look=look or ('wood', 'milk', 'green', 'honey')[(seed + k) % 4], seed=seed + k)


def cup(b, at, r=.036, h=.075, look=None, seed=0, turn=None, handle=True, full=None):
    clay, pour = lk = _look(look, seed)
    e = _dice(seed)
    turn = e.uniform(0, TAU) if turn is None else turn
    t = .004
    b_ = e.uniform(.92, 1.10)
    p = curve([(.80 * r, 0), (.96 * r * b_, h * .16), (1.02 * r * b_, h * .45), (.95 * r, h * .80), (r, h * .985)], 2)
    p = np.concatenate([[(.76 * r, .002)], p, [(r - t * .5, h), (r - t, h * .97), (.95 * r - t, h * .74), (.80 * r, h * .16), (.001, h * .12)]])
    turned(b, p, at, clay, glaze=pour and (pour, h * e.uniform(.35, .6), h * .10), turn=turn, wob=.004, band=_band(e, h, lk, .55, .70))
    if handle:
        handles(b, at, turn, [(r * .95, h * .80), (r * 1.50, h * .84), (r * 1.78, h * .56), (r * 1.45, h * .27), (r * .98, h * .24)], .0052, 1, pour or clay)
    if full:
        turned(b, [(r - t, 0), (.001, .001)], np.asarray(at, float) + UP * h * .84, full, N)


# ------------------------------------------------------------ willow, cloth, boards
def basket(b, at, r, h, flare=1.14, squash=(1., 1.), turn=0., floor=.02, handle=None, n=N, rim=.013):
    """willow: a woven wall that bulges a little, a plaited rim, a foot. handle: how high its bow stands over the rim. floor: how high what one sees in it lies"""
    lo = r / flare
    n = min(n, 14) if PLAINER[0] else n
    w = .011
    side = curve([(lo * .985, .012), (lo * 1.05, h * .33), (r * .99, h * .70), (r, h)])
    ins = curve([(r - w, h), (r * .97 - w, h * .66), (lo * 1.03 - w, h * .33), (lo - w, floor)], 2)
    turned(b, np.concatenate([[(lo * .95, 0)], side]), at, 'weave', n, 5., squash=squash, turn=turn, wob=.012)
    turned(b, np.concatenate([ins, [(.001, floor)]]), at, 'weave', n, 5., squash=squash, turn=turn, wob=.012)
    a = np.linspace(0, TAU, n + 1)[:-1] + turn
    line = lambda q, y: np.stack([np.cos(a) * q * squash[0], 0 * a + y, -np.sin(a) * q * squash[1]], -1) + np.asarray(at, float)
    plait(b, line(r - w / 2, h), rim)
    plait(b, line(lo * .97, .010), rim * .75, 4)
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


def plait(b, pts, r, n=6):
    start = len(b.u)
    b.ring(pts, r, 4 if PLAINER[0] else n, 'plait')
    _plaited(b, start)


def sack(b, at, r, h, full='flour', seed=0, slump=(0., 0.), heap=.07, scale=5., n=22, roll=.050):
    """an open sack, its rim rolled down (so thick: roll), full to the top"""
    no = Noise(200 + seed, 16)
    f = roll
    belly = curve([(.74, 0), (.99, .07), (1.06, .25), (1.02, .52), (.94, .74), (.88, .87)]) * [r, h]
    y = h * .87
    m = .88 * r
    rim = [(m + f * .55, y - f * .55), (m + f * .82, y - f * .10), (m + f * .70, y + f * .42), (m + f * .20, y + f * .72), (m - f * .25, y + f * .50), (m - f * .38, y - f * .1)]
    bulge = lambda A, H: 1 + .055 * no(np.stack([np.cos(A), H / r * 1.2, np.sin(A)], -1), .7) + .016 * np.sin(A * 10 + seed) * step(h * .5, h * .9, H)
    turned(b, np.concatenate([belly, rim]), at, 'sack', n, 2., shape=bulge, lean=slump, wob=0)
    at = np.asarray(at, float) + [y * slump[0], y - f * .06, y * slump[1]]
    mound(b, at, m - f * .10, heap, full, scale, n, rough=.010, seed=seed)


def shut_sack(b, at, r, h, seed=0, slump=(0., 0.), n=22):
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


def crate(b, at, half, turn=0., tilt=0., tile='wood', slats=2, seed=0, straw=None):
    """of thin sawn boards with broken edges, nailed on four posts inside. half: x, height, z. tilt: leaned towards +z of its own. straw: how high it lies in there. -> what turns a place in it into the room"""
    s = Bag(700 + seed)
    x, h, z = half
    t, gap = .014, .012
    w = (h - gap * (slats - 1)) / slats
    for k in range(slats):
        y = (w + gap) * k + w / 2
        for q in (-1, 1):
            s.plank((-x, y, q * (z - t / 2)), (x, y, q * (z - t / 2)), w, t, (0, 0, 1), tile, 2, .0025, wob=.09, nick=.25)
            s.plank((q * (x - t / 2), y, -z + t), (q * (x - t / 2), y, z - t), w, t, (1, 0, 0), tile, 2, .0025, wob=.09)
            for e in (-1, 1):                                  # nails
                for d in (-.22, .22):
                    s.lathe([(.0044, 0), (.0003, .0022)], 5, (e * (x - t - .013), y + d * w, q * (z - .0004)), 'iron', axis=(0, 0, q))
    for sx in (-1, 1):
        for sz in (-1, 1):
            s.plank((sx * (x - t - .014), .002, sz * (z - t - .014)), (sx * (x - t - .014), h + .010, sz * (z - t - .014)), .028, .028, (0, 0, 1), tile, 1, .003)
    n = max(2, round(2 * z / .11))
    for k in range(n):
        q = -z + t + (k + .5) * (2 * z - 2 * t) / n
        s.plank((-x + t, t / 2, q), (x - t, t / 2, q), (2 * z - 2 * t) / n - .004, t, UP, tile)
    if straw:
        litter(s, (0, t * .8, 0), x - t, z - t, straw, seed)
    m = place(at, turn, tilt)
    b.take(s, m)
    return m


def litter(b, at, hx, hz, high, seed=0):
    """straw shaken out in a crate, into all its corners. hx, hz: half its width and depth inside, as it lies in the room"""
    X, Z = np.meshgrid(np.linspace(-1, 1, 7), np.linspace(-1, 1, 9))
    edge = np.maximum(np.abs(X), np.abs(Z))
    Y = high * (1 - .22 * edge ** 3) + .010 * SOFT(np.stack([X * hx, X * 0 + seed, Z * hz], -1), .07)
    b.grid((np.stack([X * hx, Y, Z * hz], -1) + np.asarray(at, float))[::-1], np.stack([X * hx, Z * hz], -1)[::-1] + b.r.random(2), 'straw', b.group())


# ------------------------------------------------------------ foods
def food(b, name, at, turn=0., size=1., tilt=0., roll=0.):
    """one of the game's own foods, or a pot it stands in the pantry with. The names: foods.FOODS. at: where its underside stands for a tomato or a pot, see foods.model for others"""
    foods.into(b, name, place(at, turn, tilt, roll, size), True)
    if name == 'honey_pot':
        foods.into(b, 'cloth', place(at, turn, tilt, roll, size), True)


def heap(b, name, at, rx, rz, many, seed=0, size=1., square=False, turn=0.):
    """so many of a food, each lying on those below, inside rx, rz (half its width and depth) round `at`, which is where the lowest ones lie. Quick, without the falling of piles.py"""
    e = _dice(seed)
    v = foods.model(name, True)[0]
    mid, half = (v.max(0) + v.min(0)) / 2, np.ptp(v, axis=0) / 2 * size
    long = int(half.argmax())
    slim = half[long] > 1.7 * np.median(half)
    ball = float(np.sort(half)[:2].mean()) if slim else float(half.mean())
    parts = np.linspace(-1, 1, 5)[:, None] * (half[long] - ball) if slim else np.zeros((1, 1))      # a carrot is a row of balls
    put = np.zeros((0, 3))
    near = 2 * ball * (.72 if slim else .95)                          # what is pointed fits in between
    c, s = math.cos(turn), math.sin(turn)
    for k in range(many):
        best = None
        for _ in range(24):
            if square:
                x, z = e.uniform(-1, 1, 2)
            else:
                a, d = e.uniform(0, TAU), math.sqrt(e.random())
                x, z = d * math.cos(a), d * math.sin(a)
            y_ = e.normal(0, .35) if slim else e.uniform(0, TAU)
            ax = np.array([math.cos(y_), 0, math.sin(y_)])
            far = half[long] * .9 if slim else ball * .95
            p = np.array([x * max(rx - far, .001), 0, z * max(rz - ball * .95, .001)])
            q = p + parts * ax
            y = ball
            if len(put):
                d2 = ((q[:, None, [0, 2]] - put[None][:, :, [0, 2]]) ** 2).sum(-1)
                on = d2 < near ** 2
                if on.any():
                    y = max(y, float((put[None, :, 1] + np.sqrt(np.maximum(near ** 2 - d2, 0)))[on].max()))
            if best is None or y < best[0]:
                best = y, q, ax
        y, q, ax = best
        q = q + [0, y, 0]
        put = np.concatenate([put, q])
        if slim:
            m = np.eye(3)
            u = unit(v3(0, 1, 0) + e.normal(0, .3) * np.cross(ax, UP))
            u = unit(u - ax * (u @ ax))
            col = [None] * 3
            col[long], col[(long + 1) % 3] = ax * e.choice([-1, 1]), u
            col[(long + 2) % 3] = np.cross(col[long], u)
            m = np.stack(col, 1)
        else:
            m = place((0, 0, 0), e.uniform(0, TAU), e.normal(0, .5), e.normal(0, .5))[:3, :3]
        R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
        M = np.eye(4)
        M[:3, :3] = R @ m * size
        M[:3, 3] = np.asarray(at, float) + R @ q.mean(0) - M[:3, :3] @ mid
        foods.into(b, name, M, True)


REAL = foods.model                                             # plain.py puts a simpler one in its place, but what is for sale hangs where it hangs


def _cord(b, at, long, seed=0):
    """the twine that is left when what hung on it is sold: never quite straight, with a knot and a loose end"""
    t = np.linspace(0, 1, 9)
    way = np.asarray(at, float) - UP * (t * long)[:, None] + np.stack([np.sin(t * 11 + seed), t * 0, np.cos(t * 8 + seed)], -1) * (.008 * np.sin(np.pi * np.minimum(t * 1.4, 1) * .5))[:, None]
    b.tube(way, .0065, 5, 'rope')
    k = way[-2]
    b.tube([k + UP * .012, k + UP * .006, k - UP * .006, k - UP * .012], [.006, .0125, .0125, .006], 6, 'rope')


def braid(b, at, long, what='garlic', seed=0, size=1., near=1., goods=None, many=None):
    """bulbs on a plait of their own dry leaves: 'garlic' or 'onion'. at: the hook it hangs from.
    goods: every bulb is for sale, goods(what, where) lays it on the shelf, the highest first (stock.sell): then there are `many`, as large as real ones, tied to twine, which stays when they are gone"""
    if goods:
        size = .65 if what == 'garlic' else .84
    e = _dice(seed)
    at = np.asarray(at, float)
    r = (.046 if what == 'garlic' else .043) * size
    n = many or int(long / (r * 1.36))
    t = np.linspace(0, 1, 9)
    start = len(b.u)
    if goods:
        _cord(b, at, long - r, seed)
    else:
        b.tube(at - UP * (t * (long - r))[:, None] + np.stack([np.sin(t * 9 + seed), t * 0, np.cos(t * 7 + seed)], -1) * .004, .0135, 7, 'plait')
        _plaited(b, start)
    b.ring([at + v3(math.cos(a) * .020, .016 + math.sin(a) * .020, 0) for a in np.linspace(0, TAU, 11)[:-1]], .0055, 5, 'rope')
    for k in range(n):
        a = k * 2.4 + e.uniform(-.3, .3)
        y = -long * (.16 + .84 * k / (n - 1)) + r
        d = r * e.uniform(.88, 1.12)
        o = v3(math.cos(a), 0, math.sin(a)) * d * .85
        up = unit(UP * 1.2 - o / d * .55)
        x = unit(np.cross(up, v3(math.sin(k * 1.7), .1, math.cos(k * 1.7))))
        m = np.eye(4)
        m[:3, :3] = np.stack([x, up, np.cross(x, up)], 1) * d / (.036 if what == 'onion' else .030)
        m[:3, 3] = at + o + UP * y
        goods(what, m) if goods else foods.into(b, what, m, near)


def _laid(v, ax, z, x, size, end, at):
    """a food whose long way (axis ax) shall go along z, its foot (end: 'lo' or 'hi') at `at`"""
    m = np.eye(4)
    c = [0, 0, 0]
    c[ax], c[(ax + 1) % 3], c[(ax + 2) % 3] = z, x, np.cross(z, x)
    m[:3, :3] = np.stack(c, 1) * size
    foot = (v.max(0) + v.min(0)) / 2
    foot[ax] = v[:, ax].min() if end == 'lo' else v[:, ax].max()
    m[:3, 3] = np.asarray(at, float) - m[:3, :3] @ foot
    return m


def chilies(b, at, long, seed=0, near=1., goods=None, many=None):
    """threaded on a string, hanging. at: the hook. goods, many: as in braid()"""
    at = np.asarray(at, float)
    v = (REAL if goods else foods.model)('chili', True)[0]
    ax = int(np.ptp(v, axis=0).argmax())
    green = v[np.argsort(v[:, ax])]
    wide = lambda q: np.ptp(np.delete(q, ax, 1), axis=0).sum()
    end = 'hi' if wide(green[:12]) > wide(green[-12:]) else 'lo'       # its stalk is thinner than its tip
    e = _dice(seed)
    _cord(b, at, long * .97, seed) if goods else b.tube([at, at - UP * long * .5, at - UP * long], .0035, 5, 'rope')
    b.ring([at + v3(math.cos(a) * .014, .012 + math.sin(a) * .014, 0) for a in np.linspace(0, TAU, 9)[:-1]], .0035, 5, 'rope')
    n = many or int(long * .84 / .017)
    for k in range(n):
        a = k * 2.4 + e.uniform(-.25, .25)
        o = v3(math.cos(a), 0, math.sin(a))
        z = unit(o * e.uniform(.55, .85) - UP)
        z = z if end == 'lo' else -z
        x = unit(np.cross(z, v3(math.sin(a * 1.7), .2, math.cos(a))))
        m = _laid(v, ax, z, x, e.uniform(.72, .95) if not goods else .80, end, at - UP * long * (.16 + .84 * k / (n - 1)) + UP * .02 + o * .003)
        goods('chili', m) if goods else foods.into(b, 'chili', m, near)


def herbs(b, at, what='parsley', seed=0, size=1.4, many=3, near=1., goods=None):
    """a bunch hung up to dry, its leaves down, a string round the stalks: 'parsley' or 'spinach'. at: the hook"""
    v = (REAL if goods else foods.model)(what, True)[0]
    ax = int(np.ptp(v, axis=0).argmax())
    e = _dice(seed)
    at = np.asarray(at, float)
    foot = at - UP * .085
    b.tube([at + UP * .004, at - UP * .06, foot - UP * .03], .0045 if not goods else .008, 5, 'rope')
    b.ring([at + v3(math.cos(a) * .014, .012 + math.sin(a) * .014, 0) for a in np.linspace(0, TAU, 9)[:-1]], .0035, 5, 'rope')
    for k in range(many):
        a = k * TAU / many + seed
        o = v3(math.cos(a), 0, math.sin(a))
        z = unit(UP - o * (e.uniform(.12, .24) if not goods else .05 + .15 * (k % 2)))      # for sale: more of them, real ones, close together
        m = _laid(v, ax, z, unit(np.cross(z, o)), size * (e.uniform(.90, 1.10) if not goods else 1.), 'hi', foot + o * (.012 if not goods else .007))
        goods(what, m) if goods else foods.into(b, what, m, near)
    thick = .62 if goods else 1.
    turned(b, [(.018 * thick, -.046), (.031 * thick, -.038), (.025 * thick, -.028), (.031 * thick, -.018), (.018 * thick, -.010)], foot, 'rope', 10, 4.)      # wound round three times


# ------------------------------------------------------------ for show.py: (how much room it needs, how high it hangs or None, what)
def _kinds(f, n, wide, *a, **k):
    return [(wide, None, lambda b, at, i=i: f(b, at, *a, seed=i, **k)) for i in range(n)]


SHOW = (_kinds(jug, 5, .24, .095, .27) + _kinds(jug, 1, .24, .095, .27, stop='cloth') + _kinds(jug, 1, .24, .095, .27, stop=None) + _kinds(pitcher, 4, .26, .075, .21, turn=2.4)
        + _kinds(flask, 4, .15, .052, .14) + _kinds(crock, 3, .26, .11, .18, top='clay') + _kinds(crock, 2, .26, .10, .20, top='lid') + _kinds(crock, 1, .26, .10, .17, top='cloth')
        + [(.24, None, lambda b, at, q=q, i=i: crock(b, at, .09, .13, q, seed=i + 3)) for i, q in enumerate(('peas', 'turmeric', 'peppercorn', 'lentils'))]
        + _kinds(cup, 5, .13) + [(.30, None, lambda b, at: plates(b, at, .12, 5, 2)), (.24, None, lambda b, at: bowls(b, at, .09, .055, 3, 1))]
        + [(.27, None, lambda b, at, q=q, i=i: plate(b, at, .12, q, i, (.28, 0))) for i, q in enumerate(('milk', 'green', 'wood'))]
        + [(.26, None, lambda b, at, q=q, i=i: bowl(b, at, .11, .07, look=q, seed=i)) for i, q in enumerate(('wood', 'milk', 'honey'))]
        + [(.30, None, lambda b, at: (bowl(b, at, .13, .075, look='wood', seed=5), heap(b, 'lemon', np.asarray(at) + UP * .014, .118, .118, 7, 1))),
           (.42, None, lambda b, at: (basket(b, at, .18, .13, handle=.17, floor=.03, turn=.5), heap(b, 'onion', np.asarray(at) + UP * .03, .16, .16, 14, 2))),
           (.50, None, lambda b, at: (crate(b, at, (.21, .13, .15), .1, seed=1, straw=.03), heap(b, 'tomato', np.asarray(at) + UP * .04, .185, .125, 22, 3, square=True, turn=.1))),
           (.50, None, lambda b, at: (crate(b, at, (.21, .13, .15), -.1, tile='grey', seed=2, straw=.03), heap(b, 'carrot', np.asarray(at) + UP * .04, .185, .125, 20, 4, square=True, turn=-.1))),
           (.36, None, lambda b, at: (basket(b, at, .15, .09, floor=.03), heap(b, 'garlic', np.asarray(at) + UP * .03, .13, .13, 16, 5))),
           (.44, None, lambda b, at: sack(b, at, .17, .30, 'flour', 1)), (.40, None, lambda b, at: shut_sack(b, at, .16, .36, 2))]
        + [(.17, None, lambda b, at, q=q: food(b, q, at)) for q in ('onion', 'potato', 'beetroot', 'pepper', 'garlic', 'tomato', 'lemon', 'mushroom', 'cucumber', 'carrot', 'pumpkin', 'oil_cruet', 'honey_pot', 'pepper_bowl', 'turmeric_bowl')]
        + [(.20, .60, lambda b, at, q=q, i=i: braid(b, at, .50, q, i)) for i, q in enumerate(('garlic', 'onion'))]
        + [(.20, .55, lambda b, at, i=i: chilies(b, at, .46, i)) for i in range(2)] + [(.24, .42, lambda b, at, q=q, i=i: herbs(b, at, q, i)) for i, q in enumerate(('parsley', 'spinach', 'parsley'))])

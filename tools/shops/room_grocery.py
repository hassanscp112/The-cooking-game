"""The grocery from the inner wall face inwards. The tree was there first: somebody laid a house round it, left a hole in the straw where it goes out, and let
its limbs carry the roof. Rain and light fall in through that hole, on its roots. Everything that grows is on the left, on green stairs; sacks at the back,
what is precious (oil, honey, spices) in the nook behind the trunk; the grocer sells at the right, where the hatch opens to the street. From the front door
one looks straight out of the back door into the kitchen garden.
Metres in the house's own frame, see room.py; the openings are the same numbers as in tools/art/village/house_grocery.json. No beam runs from wall to wall: seen from the door it would make a cross with the trunk."""
import math

import numpy as np

import foods
import stock
from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3
from light import Door, Lamp

from room import HOUSES, Room
from room_gear import wheel
from tiles import NAMES
from household import cloth, crocks, furniture, home, lights, wax
from parts import seesaw, stones, wall

HOUSES['grocery'] = dict(weak=56000, most=124700, fair=(.012, .0130, .0140, .0155, .018), jars=.013, inside=(10.4, 8.0), high=3.0, ridge=7.0, door=(-3.7, -1.7, 0, 2.45), hatch=(1.35, 4.25, .95, 2.2), tree=(1.7, -1.1, .66), keeper=(3.22, 1.75, -90),
             back=(-3.0, -1.6, 0, 2.2), left=(-1.35, -.05, 1.78, 2.42), pane=(3.05, 4.15, 1.45, 2.25), hole=1.30)
Q = math.pi / 2
SEEDS = [NAMES.index(q) for q in ('lentils', 'peas', 'peppercorn')]
LOUD = [i for i, q in enumerate(NAMES) if q.startswith(('food', 'more')) or q in ('pot', 'pour')]


def build():
    b = Room('grocery', 11)
    b.stocked = True                                           # every food and pot for sale is a piece that can be taken away: stock.py. Nothing edible lies here that one can't buy
    b.hang = Bag(77)                                           # what hangs on strings: a piece of its own, because it sways. Its marks: from where each thing hangs
    b.hang.from_, b.hang.called = [], []
    r = np.random.default_rng(4)
    shell(b, r)
    walls(b)
    twigs = tree(b, r)
    counter(b, r)
    stairs(b, r)
    back(b, r)
    nook(b, r)
    barrow(b, r)
    front(b, r)
    above(b, r, twigs)
    lamps(b)
    tx, tz = b.h['tree'][:2]
    b.soil(lambda p, f, t: (None, .8 * step(1.9, .7, np.hypot(p[:, 0] - tx, p[:, 2] - tz) + .5 * SOFT(p, .35)) * step(1.1, .1, p[:, 1])), None, 'moss')
    for u, t in zip(b.u, b.t):                                  # the plaster's chips as big as a hand, not as a head
        u[t[:, 0] == NAMES.index('plaster')] *= 1.5
    b.dim = lambda p, t: np.where(np.isin(t, LOUD), np.where((np.abs(p[:, 0] + .87) < .48) & (p[:, 2] > 3.2) & (p[:, 1] < .75), .64, .72), np.where(np.isin(t, SEEDS), .80, 1.))                                 # sun-red clay and food as bright as the picture says would be louder than the real ones one takes out of the heap
    dim = b.dim
    water = NAMES.index('glaze')
    b.dim = lambda p, t: np.where((t == water) & (p[:, 1] < .45) & (p[:, 2] > 3.2), .42, dim(p, t))      # the water in the tubs is dark
    green, dim2 = NAMES.index('leaf'), b.dim
    b.dim = lambda p, t: np.where(t == green, 1.02 + .34 * SOFT(p * [1, 1, 1] + 3.3, .16), dim2(p, t))      # no two leaves are quite the same green
    b.off = .025                                               # walls, trunks and floor; every thing is held to its own share besides, see thin.fairly
    b.extra = dict(by_day=.25, by_night=1.6, daylight=[[-.9, 1.7, 2.5, 2.1, 2.2]])                                  # by day the lanterns only glimmer, see _process in game/shops/shops.gd
    b.plain = True                                             # for weak phones it is built a second time from simpler shapes: plain.py
    b.near = True                                              # foods with as many triangles as the real ones on top of them need for company
    return b


def roof(b, x):
    w, h, ridge = b.w, b.h['high'], b.h['ridge']
    return h + (ridge - h) * (1 - np.abs(x) / w)


# ------------------------------------------------------------ walls, floor, straw
def shell(b, r):
    w, d, h, ridge = b.w, b.d, b.h['high'], b.h['ridge']
    H = b.h
    end = lambda s: float(roof(b, s - w))
    bulge = .045
    wall(b, (-w, 0, -d), (1, 0, 0), 2 * w, h, 'plaster', [(w + q[0], w + q[1], q[2], q[3]) for q in (H['back'], H['pane'])], bulge=bulge, top=end, seed=1, cell=.5)
    wall(b, (w, 0, -d), (0, 0, 1), 2 * d, h, 'plaster', bulge=bulge, seed=2, cell=.5)
    wall(b, (-w, 0, d), (0, 0, -1), 2 * d, h, 'plaster', [(d - H['left'][1], d - H['left'][0], H['left'][2], H['left'][3])], bulge=bulge, seed=3, cell=.5)
    wall(b, (w, 0, d), (-1, 0, 0), 2 * w, h, 'plaster', b.holes(), bulge=bulge, top=end, seed=4, cell=.5)
    # near the floor the plaster is dirty; and in a few places it has come off, so that one sees what the wall is made of
    gone = ((-w, 1.05, 2.9, .62), (w, 1.9, -.35, .50), (-.9, 2.0, d, .55), (.75, 1.9, -d, .60), (-4.4, 2.75, -d, .5), (-4.45, 1.0, d, .55), (4.7, 2.7, d, .42), (.2, 4.6, -d, .8), (-.3, 4.4, d, .75))
    def worn(p, f, t):
        low = .8 * step(.34, .02, p[:, 1] + .10 * SOFT(p, .5) + .05 * SOFT(p, .14)) * (np.abs(f[:, 1]) < .5)
        off = np.zeros(len(p))
        for x, y, z, big in gone:
            off = np.maximum(off, step(big, big * .72, np.linalg.norm((p - [x, y, z]) * [1, 1.25, 1], axis=1) + .20 * SOFT(p, .33)))
        return low, off
    b.soil(worn, 'mud', 'fieldstone')
    # a course of field stones stands out at the foot of the walls: one can lean a sack on it
    for o, dx, long, holes in (((-w, 0, -d + .10), (1, 0, 0), 2 * w, [(w + H['back'][0] - .06, w + H['back'][1] + .06)]), ((w - .10, 0, -d), (0, 0, 1), 2 * d, []), ((-w + .10, 0, d), (0, 0, -1), 2 * d, []), ((w, 0, d - .10), (-1, 0, 0), 2 * w, [(w - H['door'][1] - .06, w - H['door'][0] + .06)])):
        o, dx = np.array(o, float), np.array(dx, float)
        n = np.cross(dx, UP)
        s = [0.] + [v for q in holes for v in q] + [long]
        for a, c in zip(s[::2], s[1::2]):
            k = max(2, int((c - a) / .42))
            x = np.linspace(a, c, k + 1)
            y = .36 + .05 * Noise(8)(np.stack([x, x * 0 + dx[0] * 3, x * 0 + o[0]], 1), .6)
            low, up, wal = o + x[:, None] * dx + n * .02 - UP * .05, o + x[:, None] * dx + UP * y[:, None], o + x[:, None] * dx - n * .16 + UP * (y[:, None] + .035)
            b.grid(np.stack([low, up, wal]), np.stack([np.stack([x, 0 * x], 1), np.stack([x, -.40 + 0 * x], 1), np.stack([x, -.54 + 0 * x], 1)]), 'fieldstone', b.group())
            for q, f in ((0, False), (-1, True)):
                e = np.array([low[q], up[q], wal[q], wal[q] * [1, 0, 1] - UP * .05])
                if 0 < (a if q == 0 else c) < long:
                    b.quads([e], [[(0, 0), (0, .4), (.15, .4), (.15, 0)]], 'fieldstone', flip=not f)
    # the floor: field stones, moss and earth between them; where the grocer stands all day it has boards
    b.quads([[(-w, -.03, d), (w, -.03, d), (w, -.03, -d), (-w, -.03, -d)]], [[(-w, d), (w, d), (w, -d), (-w, -d)]], 'mud')
    tx, tz, _ = H['tree']
    stones(b, -w, w, -d, d, 1.0, 'flag', 3, .035, 0., .05, .016, rows=False, uneven=.007, keep=lambda m: math.hypot(m[0] - tx, m[1] - tz) > 1.12 and not (m[0] > 2.75 and m[1] > .35))
    z = .18
    while z < d - .05:
        q = min(r.uniform(.17, .25), d - z)
        b.plank((2.42 + r.uniform(-.02, .02), .002, z + q / 2), (w - .05, .002, z + q / 2), q - .012, .05, UP, 'wood', 1, .003, wob=0)
        z += q
    # ---- straw. On the right the tree goes through it
    hole = H['hole']
    zs = np.linspace(-d - .05, d + .05, 13)
    P = np.array([[(-w * (1 - t), roof(b, w * (1 - t)), zz) for zz in zs] for t in np.concatenate([[-.03], np.linspace(0, 1, 8)])])
    b.grid(P, np.stack([P[..., 2], -(P[..., 0] + w) * 1.3], -1), 'straw', b.group(), flip=True)
    e = hole + .16
    X = np.concatenate([np.linspace(0, tx - e, 2), np.linspace(tx - e, tx + e, 6)[1:-1], np.linspace(tx + e, w * 1.03, 5)])
    Z = np.concatenate([np.linspace(-d - .05, tz - e, 4), np.linspace(tz - e, tz + e, 6)[1:-1], np.linspace(tz + e, d + .05, 6)])
    f = lambda x, zz: np.stack([x, h + (ridge - h) * (1 - x / w), zz], -1)
    GX, GZ = np.meshgrid(X[::-1], Z, indexing='ij')
    P = f(GX, GZ)
    g = b.group()
    uv = lambda p: np.stack([p[..., 2], (p[..., 0] - w) * 1.3], -1)
    b.grid(P, uv(P), 'straw', g, flip=False, hole=lambda m: abs(m[0] - tx) < e - .01 and abs(m[2] - tz) < e - .01)
    sx, sz = np.linspace(tx - e, tx + e, 6), np.linspace(tz - e, tz + e, 6)
    ring = [(x, sz[0]) for x in sx[:-1]] + [(sx[-1], q) for q in sz[:-1]] + [(x, sz[-1]) for x in sx[:0:-1]] + [(sx[0], q) for q in sz[:0:-1]]
    ring = np.array(ring + ring[:1])
    a = np.arctan2(ring[:, 1] - tz, ring[:, 0] - tx)
    inn = np.stack([tx + np.cos(a) * hole, tz + np.sin(a) * hole], 1)
    A, B = f(ring[:, 0], ring[:, 1]), f(inn[:, 0], inn[:, 1])
    T = B + UP * .62                                            # up through the thick straw
    S = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(inn, axis=0).T))])
    b.grid(np.stack([A, B]), np.stack([uv(A), uv(B)]), 'straw', g, flip=False)
    b.grid(np.stack([B, T]), np.stack([np.stack([S, 0 * S], 1), np.stack([S, 0 * S - .62], 1)]), 'straw', b.group(), flip=False)
    # its edge is bound: a thick ring of willow
    t = np.linspace(0, TAU, 33)[:-1]
    b.ring(f(tx + np.cos(t) * (hole + .02), tz + np.sin(t) * (hole + .02)) - UP * .05, .075, 8, 'wicker')
    # ---- rafters. They end at a pole halfway, and the next ones up begin between them; at the ridge left and right take turns as well. So wherever wood
    # meets wood it is a T and never a cross
    n = 11
    nn = unit((ridge - h, w, 0))
    gap = (2 * d - .56) / (n - 1)
    pole = {-1: 2.55, 1: 3.42}
    for s in (-1, 1):
        for part_ in (0, 1):
            half_ = part_ if s < 0 else 1 - part_
            for i in range(n - half_):
                z = -d + .28 + gap * (i + half_ / 2) + r.uniform(-.03, .03)
                at_ = lambda x: v3(s * x, roof(b, x) - .09, z)
                x0, x1 = (w + .03, pole[s] - .06) if part_ == 0 else (pole[s] + .06, .05)
                gone_ = math.sqrt(max(0, (hole + .10) ** 2 - (z - tz) ** 2)) if s > 0 else 0
                for q0, q1 in ([(x0, x1)] if gone_ < .3 or x1 > tx + gone_ else [(x0, tx + gone_), (tx - gone_, x1)]):
                    if q0 - q1 > .12:
                        b.plank(at_(q0), at_(q1), .11, .14, nn * [s, 1, 1], 'wood', 1, 0, 0, .10)
    for x in (-w + .08, w - .08):
        b.plank((x, h - .05, -d), (x, h - .05, d), .16, .14, UP, 'wood', 3, 0, 0, .10)
    for x in (-2.55, 3.42):
        q = [v3(x + .04 * math.sin(zz * 1.3), roof(b, x) - .17 + .02 * math.sin(zz * 2.1), zz) for zz in np.linspace(-d - .05, d + .05, 7)]
        b.tube(q, [.125, .13, .125, .135, .125, .12, .115], 14, 'bark', wob=.05)
    b.tube([(0, ridge - .10, -d), (.03, ridge - .11, 0), (0, ridge - .10, d)], .085, 14, 'bark')
    # the openings that rooms.py doesn't know yet: the back door, two small windows, and the hole over the tree
    q = H['back']
    b.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, -d - .02), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, 1), 2.6))
    q = H['pane']
    b.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, -d - .02), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, 1), 3.2))
    q = H['left']
    b.doors.append(Door((-w - .02, (q[2] + q[3]) / 2, (q[0] + q[1]) / 2), (0, 0, (q[1] - q[0]) / 2), (0, (q[3] - q[2]) / 2, 0), (1, 0, 0), 3.6))
    b.doors.append(Door((tx, roof(b, tx) + .5, tz), (hole * .89, 0, 0), (0, 0, hole * .89), (0, -1, 0), 9.))
    for x0, x1, y, z, s in ((H['pane'][0], H['pane'][1], H['pane'][2], -d, 1),):       # a deep board under the window
        b.plank((x0 - .10, y - .02, z + .07 * s), (x1 + .10, y - .02, z + .07 * s), .20, .045, UP, 'warm', 2, .008, wob=.05)
    b.plank((-w + .07, H['left'][2] - .02, H['left'][0] - .1), (-w + .07, H['left'][2] - .02, H['left'][1] + .1), .20, .045, UP, 'warm', 2, .008, wob=.05)
    b.mark('back_door', ((H['back'][0] + H['back'][1]) / 2, 0, -d), 180)
    b.mark('hole', (tx, float(roof(b, tx)), tz), 0)


def easy(b, make, *a, **k):
    """a thing of the shared set that needn't hold from a hand away: held to its share of its size like everything else, not to 1.5 mm"""
    was = list(getattr(b, 'fine', None) or ())
    out = make(b, *a, **k)
    b.fine = was
    return out


def plainly(b, kit, name, as_, make, *a, **k):
    """the same with one of its maker's tools in a plainer form, as long as it is being made: for what nobody looks at from near"""
    was = getattr(kit, name)
    setattr(kit, name, as_(was))
    try:
        return easy(b, make, *a, **k)
    finally:
        setattr(kit, name, was)


# ------------------------------------------------------------ what carries the gables, and boards where sacks and people lean
def walls(b):
    w, d = b.w, b.d
    # two bent trunks in each gable, one tree split in two: they rise in the corners and follow the straw to the ridge. Nothing runs across them
    for z in (-d + .045, d - .045):
        for sg in (-1, 1):
            path = b.bend([(sg * (w - .17), -.05, z), (sg * (w - .20), 1.2, z), (sg * (w - .34), 2.35, z), (sg * (w - 1.15), 3.45, z), (sg * (w - 2.75), 4.72, z), (sg * .16, 6.62, z)], 3)
            b.tube(path, np.interp(np.linspace(0, 1, len(path)), [0, .4, 1], [.155, .135, .095]), 12, 'bark', wob=.02, caps=False)
    # boards on edge up to the hip, a rail on top. They stop before the bent trunks and at doors
    q = np.random.default_rng(27)
    for z, s, spans in ((-d, 1, ((-1.50, 2.05),)), (d, -1, ((-1.60, 1.26),))):
        for x0, x1 in spans:
            x = x0
            while x < x1 - .06:
                wide = min(q.uniform(.13, .21), x1 - x)
                in_ = .007 * (int(round((x - x0) * 100)) % 2)
                b.plank((x + wide / 2, .30, z + s * (.115 - in_)), (x + wide / 2, 1.065, z + s * (.090 - in_)), wide + .001, .022, (0, 0, s), ('wood', 'grey', 'wood', 'warm')[int(q.integers(4))], 1, .004, wob=0)
                x += wide
            b.plank((x0 - .02, 1.075, z + s * .055), (x1 + .02, 1.075, z + s * .055), .125, .034, UP, 'warm', 3, .005, wob=.03)
    # between door and hatch: a board with pegs, the grocer's apron on it
    hooks = easy(b, furniture.rail, (-.95, 1.84, d - .035), math.pi, .80, 3, 5)['hooks']
    hooks = sorted(np.asarray(hooks, float).tolist())
    plainly(b, cloth, '_cat', lambda f: lambda P, U, n: (P, U), cloth.apron, hooks[1], 'brown', math.pi, 2, .80)
    # and a longer one beside it, for what keeps on a string. All of it is for sale, from the lowest up, and low enough for every hand
    hooks = sorted(np.asarray(easy(b, furniture.rail, (.42, 1.93, d - .035), math.pi, 1.44, 6, 8)['hooks'], float).tolist())
    for k, (at, place_, long, n) in enumerate(zip(hooks, ('garlic_2', 'onion_3', 'parsley_2', 'chili_2', 'garlic_3', 'onion_4'), (.44, .47, 0, .46, .44, .47), (10, 9, 6, 24, 10, 9))):
        strung(b, v3(*at) - UP * .02, place_, long, n, k)


def strung(b, at, place_, long, n, seed=0):
    """a string of garlic, onions or chilies, or a bunch of herbs, of which every piece can be bought. at: the nail. The stand before the door has them too"""
    what = place_.split('_')[0]
    near = 1.6 if what == 'parsley' else dict(onion=.9).get(what, .64) if foods.model is crocks.REAL else dict(onion=True).get(what, .44)      # a leaf is whole or it is nothing: more than 1 is foods.sprig() on the phone
    goods = lambda kind, m: stock.sell(b, place_, kind, m, near)
    if what == 'parsley':
        crocks.herbs(b, at, what, seed, 1.08, n, goods=goods)
    elif what == 'chili':
        crocks.chilies(b, at, long, seed, goods=goods, many=n)
    else:
        crocks.braid(b, at, long, what, seed, goods=goods, many=n)


# ------------------------------------------------------------ the tree
def tree(b, r):
    tx, tz, tr = b.h['tree']
    knots = [(tx + .02, -.25, tz), (tx, .3, tz + .02), (tx - .06, 1.0, tz + .04), (tx - .02, 1.7, tz + .02), (tx - .04, 2.35, tz + .04), (tx + .0, 2.95, tz + .02)]
    trunk = b.bend(knots, 3)
    k = np.linspace(0, 1, len(trunk))
    rad = np.interp(k, [0, .12, .22, .4, .6, .82, 1], [1.62, 1.34, 1.12, .98, .92, 1.02, .92]) * tr
    # deep furrows: the trunk is not round, it is made of what were once several stems
    top = trunk[-1]                                          # its shoulder is round: the limbs come out of it
    trunk, rad = np.concatenate([trunk, top + UP * [[.13], [.24], [.31]]]), np.concatenate([rad, rad[-1] * np.array([.86, .60, .12])])
    n = 30
    an = np.linspace(0, TAU, n + 1)
    lobes = 1 + .085 * np.sin(an * 5 + .4) + .05 * np.sin(an * 3 + 1.7)
    P = []
    for i, (c, q) in enumerate(zip(trunk, rad)):
        low = step(.9, .0, c[1])
        L = 1 + (lobes - 1) * (1 + 1.6 * low) + .02 * np.sin(an * 7 + i)
        L[-1] = L[0]
        P.append(c + np.stack([np.cos(an) * q * L, 0 * an, -np.sin(an) * q * L], 1))
    P = np.array(P)
    up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(trunk, axis=0), axis=1))])
    b.grid(P, np.stack(np.meshgrid(an / TAU * 4., -up), -1), 'bark', b.group())
    # roots that lift the stones and go under them
    for a, l, q in ((.35, 1.15, .17), (1.35, .9, .14), (2.35, 1.35, .19), (3.25, 1.2, .15), (4.05, 1.5, .18), (5.0, 1.0, .15), (5.75, .85, .13)):
        o = v3(math.cos(a), 0, -math.sin(a))
        s = v3(-o[2], 0, o[0]) * r.uniform(-.28, .28)
        c = v3(tx, 0, tz)
        pts = b.bend([c + o * .62 + UP * .52, c + o * .92 + UP * .22, c + o * (.95 + l * .45) + UP * .085 + s, c + o * (.95 + l * .8) + UP * .03 + s * 1.7, c + o * (1.0 + l) - UP * .08 + s * 1.6], 3)
        b.tube(pts, np.linspace(q, .035, len(pts)), 12, 'bark', wob=.12, caps=False)
    # up there it parts. One limb goes out through the straw, the others stay in and carry the roof
    f = v3(tx, 2.75, tz)
    limbs = {
        'out': ([f - UP * .25, f + v3(.10, .55, -.05), v3(tx + .30, 4.3, tz - .18), v3(tx + .12, 5.4, tz - .05), v3(tx - .10, 6.6, tz + .10), v3(tx - .05, 7.4, tz + .1)], .44, .27, 10),
        'left': ([f - UP * .30 - v3(.10, 0, 0), f + v3(-.42, .38, .22), v3(.35, 3.75, -.35), v3(-.75, 4.15, .05), v3(-1.75, 4.42, .35), v3(-2.55, 4.52, .75), v3(-3.05, 4.42, 1.3)], .40, .06, 9),
        'desk': ([f - UP * .30 + v3(.1, 0, .1), f + v3(.38, .35, .45), v3(2.45, 3.45, .25), v3(2.85, 3.66, 1.15), v3(3.35, 3.86, 2.0), v3(3.45, 3.95, 2.9)], .36, .055, 9),
        'loft': ([f - UP * .28 + v3(.1, 0, -.1), f + v3(.52, .22, -.42), v3(2.85, 3.18, -2.05), v3(3.45, 3.62, -2.75), v3(3.5, 3.95, -3.45)], .34, .08, 9),
        'back': ([f - UP * .28 - v3(.05, 0, .1), f + v3(-.35, .42, -.50), v3(.85, 3.75, -2.1), v3(.15, 4.05, -2.75), v3(-.75, 4.15, -3.2)], .32, .05, 9)}
    lines = {}
    for name, (pts, r0, r1, m) in limbs.items():
        q = b.bend(pts, 3)
        b.tube(q, r0 + (r1 - r0) * np.linspace(0, 1, len(q)) ** .8, m, 'bark', wob=.09, caps=name != 'out')
        lines[name] = q
    b.limbs = lines
    twigs = []
    def twig(base, to, l):
        q = b.bend([base, base + unit(to) * l * .5 + v3(0, .05, 0), base + unit(to) * l + v3(0, -.05, 0)], 2)
        q[:, 1] = np.minimum(q[:, 1], roof(b, q[:, 0]) - .16)
        b.tube(q, np.linspace(.030, .006, len(q)), 5, 'bark')
        twigs.append(q)
    L, D, F, K, O = (lines[k] for k in ('left', 'desk', 'loft', 'back', 'out'))
    for base, to, l in ((L[6], (-.2, .5, 1), 1.0), (L[8], (-.3, .3, -1), 1.1), (L[10], (-.6, -.05, .9), .9), (L[12], (-.5, .3, -.9), 1.0), (L[14], (-.6, -.1, .8), .9), (L[-1], (-.9, -.2, .5), .8), (L[-1], (-.3, -.1, 1), .9),
                        (D[6], (-1, .35, .2), 1.0), (D[8], (.7, -.05, .5), .9), (D[10], (-.8, .3, .6), .9), (D[-1], (-.5, -.1, 1), .8), (D[-1], (.6, -.2, .6), .7),
                        (F[8], (-.8, .3, -.6), .8), (F[-1], (.5, -.1, -.5), .6), (K[7], (-.4, .4, .9), .9), (K[9], (.3, .1, -1), .7), (K[-1], (-1, -.1, -.1), .9), (K[10], (-.7, .2, .8), .8),
                        (O[6], (-.7, .5, .7), .9), (O[8], (.6, .4, .9), .8)):
        twig(np.asarray(base), to, l)
    # bracket fungus on the shady side, one above the other like small shelves
    for a, y, q in ((2.75, .92, .17), (2.52, 1.08, .13), (4.35, 1.95, .13), (4.12, 2.12, .10)):
        o = v3(math.cos(a), 0, -math.sin(a))
        c = v3(tx - .04, y, tz + .03) + o * tr * .84
        b.lathe([(.001, -q * .62), (q * .45, -q * .40), (q * .86, -q * .10), (q * .97, q * .02)], 20, c, 'buff', .05)
        b.lathe([(q * .97, q * .02), (q, q * .07), (q * .90, q * .13), (q * .55, q * .20), (.001, q * .24)], 20, c, 'honeyed', .05)
    # somebody has knitted the tree a scarf: once round, its rims rolled, a knot, two ends with a fringe
    c = v3(tx - .04, 1.42, tz + .03)
    prof = [(.95, -.262), (1.03, -.285), (1.10, -.262), (1.115, -.20), (1.10, -.10), (1.115, .0), (1.10, .10), (1.115, .19), (1.10, .255), (1.03, .282), (.95, .26)]
    few = foods.model is not MODEL                             # the phone's room
    prof = [prof[i] for i in (0, 1, 3, 5, 7, 9, 10)] if few else prof
    m = np.linspace(0, TAU, 25 if few else 41)
    fit = lambda q: tr * .98 * q * (1 + .055 * np.sin(m * 5 + .4) + .045 * np.sin(m * 3 + 1.7))
    sag = lambda y: y + .035 * np.sin(m * 2 + .6) + .012 * np.sin(m * 7 + y * 9)
    soft = b.group()
    b.round([soft])
    S = np.array([c + np.stack([np.cos(m) * fit(q), 0 * m + sag(y), -np.sin(m) * fit(q)], 1) for q, y in prof])
    b.grid(S, np.stack(np.meshgrid(m / TAU * 16, [-(y + .285) / .57 * 2 for _, y in prof]), -1), 'knit', soft)
    ka = 3.58
    o, w_ = v3(math.cos(ka), 0, -math.sin(ka)), v3(math.sin(ka), 0, math.cos(ka))
    knot = c + o * tr * 1.13 + UP * .02
    bark = lambda y: tr * np.interp(y, [.13, .45, 1.03, 1.67], [1.34, 1.12, .98, .92]) * np.interp(y, [.2, 1.2], [1.24, 1.13]) - tr * 1.13        # they hang down along the trunk, which grows wider
    for l, s, k in ((.74, -.085, 0), (.60, .085, 1)):
        t = np.linspace(0, 1, 9)
        mid = np.array([knot + o * (max(.0, float(bark(1.40 - l * q))) + .035 + .035 * k * (1 - q) + .02 * math.sin(q * 5 + k)) + w_ * s * (.35 + .9 * q ** .7) - UP * (.03 + l * q) for q in t])
        half = .055 + .050 * np.minimum(t * 4, 1)
        x = np.linspace(-1, 1, 7)
        P = np.array([[mid[i] + w_ * half[i] * q + o * (.022 * (1 - q * q) + .012 * math.sin(q * 4 + i * .8)) for q in x] for i in range(9)])
        B = P - o * .022
        U = np.stack(np.meshgrid(x * .37, -t * l / .57 * 2), -1)
        g = b.group()
        b.grid(P[::-1], U[::-1], 'knit', g, flip=True), b.grid(B[::-1], U[::-1], 'knit', g)
        for e, f in ((0, False), (-1, True)):
            b.grid(np.stack([P[:, e], B[:, e]], 1)[::-1], np.stack([U[:, e], U[:, e] + [.06, 0]], 1)[::-1], 'knit', b.group(), flip=f)
        for j in range(8):
            z = P[-1, 0] + (P[-1, -1] - P[-1, 0]) * (j + .5) / 8 - o * .010
            b.tube([z + UP * .012, z - UP * .045 + o * .006 * (-1) ** j, z - UP * .10 + w_ * .006 * (-1) ** j], [.0095, .009, .005], 6, 'knit')
    t, q = np.linspace(0, TAU, 17), np.linspace(-1, 1, 9)
    R = .098 * np.sqrt(np.clip(1 - np.abs(q) ** 2.6, 0, 1))[:, None] * (1 + .07 * np.sin(t * 3 + q[:, None] * 2.5))
    K = knot + o * .03 + (np.cos(t) * R)[..., None] * o * .75 + (np.sin(t) * R)[..., None] * w_ + (q[:, None] * .105 + .012 * np.sin(t))[..., None] * UP
    b.grid(K, np.stack(np.meshgrid(-t / TAU * 2, 1 - q * .33), -1), 'knit', b.group(), flip=True)
    b.stop((tx, 1.35, tz), (.70, 1.35, .70), .4)
    return twigs


# ------------------------------------------------------------ where one pays
def counter(b, r):
    w, d = b.w, b.d
    cx, z0, z1 = 2.32, .42, 3.32
    for x, s in ((cx - .24, -1), (cx + .29, 1)):
        z = z0 + .06
        while z < z1 - .10:
            q = min(r.uniform(.17, .26), z1 - .06 - z)
            b.plank((x, .02, z + q / 2), (x, .89, z + q / 2), q - .008, .026, (s, 0, 0), 'green' if s < 0 else 'wood', wob=.05)
            z += q
    for z in (z0 + .055, z1 - .055):
        b.plank((cx - .23, .45, z), (cx + .28, .45, z), .86, .028, (0, 0, 1), 'green', wob=.03)
    b.plank((cx - .265, .07, z0 + .03), (cx - .265, .07, z1 - .03), .13, .035, (1, 0, 0), 'dark', 3, .006)       # where toes have knocked against it for years
    zs = np.linspace(z0 - .10, z1 + .10, 11)
    left = np.stack([cx - .315 - .03 * Noise(21)(np.stack([zs * 0, zs, zs * 0], 1), .45), zs], 1)
    right = np.stack([cx + .38 + .04 * Noise(22)(np.stack([zs * 0, zs, zs * 0], 1), .5), zs], 1)[::-1]
    b.slab(np.concatenate([left, right]), .875, .95, 'warm', 'bark', .014, turn_uv=0, bottom=True)
    b.stop((cx + .03, .475, (z0 + z1) / 2), (.34, .475, (z1 - z0) / 2 + .08))
    zc = 1.75
    seesaw(b, (cx, 0, zc), -Q, .95)
    b.mark('counter', (cx, .95, zc), -90)
    b.mark('slate', (cx + .05, .95, zc + 1.02), -108)       # clear of the bell, turned to whoever buys
    b.mark('bell', (cx - .14, .95, zc + .67), -90)          # beside the bowl for whoever buys, before the slate
    b.mark('work', (cx + .12, .95, zc - .66), -90)
    b.mark('tool', (cx + .14, .95, zc - .92), -90)
    # its other end: a pot of dried flowers. Green: red with a white rim it was a glass of beer from the door
    crocks.crock(b, (cx - .02, .95, z1 - .22), .080, .19, 'straw', heap=.012, look='green', seed=2)
    for i in range(9):
        a = i * 2.4
        p = v3(cx - .02, 1.12, z1 - .22) + v3(math.cos(a), 0, math.sin(a)) * .02
        q = p + v3(math.cos(a) * .10, .20 + .05 * (i % 3), math.sin(a) * .10)
        b.tube([p, (p + q) / 2 + UP * .02, q], .004, 4, 'straw')
        b.lathe([(.001, -.022), (.012, -.014), (.021, .002), (.016, .016), (.001, .012)], 9, q, ('turmeric', 'wool', 'turmeric')[i % 3], .1)
    # a ball of twine to tie bags with
    c = v3(cx + .20, .995, .56)
    b.lathe([(.001, -.045), (.030, -.036), (.046, -.012), (.047, .010), (.032, .036), (.001, .045)], 16, c, 'rope', .02)
    for k, (tilt, q) in enumerate(((.2, .0475), (1.0, .048), (1.8, .0475), (2.5, .048))):
        m = place(c, k * 1.3, tilt)
        a = np.linspace(0, TAU, 13)[:-1]
        b.ring(np.stack([np.cos(a) * q, 0 * a, np.sin(a) * q], 1) @ m[:3, :3].T + c, .0045, 4, 'rope')
    b.tube(b.bend([c + v3(.02, -.040, .03), c + v3(.05, -.043, .10), c + v3(-.02, -.043, .16), c + v3(-.09, -.043, .13)], 4), .0035, 5, 'rope')
    # ---- small drawers behind the grocer, up to where a hand reaches, and over them what one needs once a year
    x, a0, a1, high = w - .24, .30, 3.55, 1.78
    b.plank((x, .02, (a0 + a1) / 2), (x, high, (a0 + a1) / 2), a1 - a0, .42, (1, 0, 0), 'dark', wob=.01)
    b.plank((x - .02, high + .02, a0 - .06), (x - .02, high + .02, a1 + .06), .50, .05, UP, 'warm', 3, .01, wob=.03)
    TALL = np.cumsum([0, .36, .30, .265, .245, .22, .195]) + .03
    for i in range(6):                                         # every row is cut up in its own way: joints that run through would draw crosses
        many = (6, 8, 7, 9, 7, 10)[i]
        parts = r.uniform(.72, 1.35, many)
        ends = np.concatenate([[0], np.cumsum(parts) / parts.sum()]) * (a1 - a0 - .08) + a0 + .04
        for j in range(many):
            y, z = .10 + (TALL[i] + TALL[i + 1]) / 2, (ends[j] + ends[j + 1]) / 2
            hh, ww = TALL[i + 1] - TALL[i] - .016, ends[j + 1] - ends[j] - .018
            open_ = (i, j) in ((2, 1), (3, 6), (4, 4))
            out = .12 if open_ else r.uniform(0, .010)
            f = x - .215 - out
            b.plank((f, y, z - ww / 2), (f, y, z + ww / 2), hh, .024, (-1, 0, 0), ('wood', 'grey', 'green', 'warm', 'wood', 'grey')[int(r.integers(6))], 1, .004, wob=0)
            if open_:
                for s in (-1, 1):
                    b.plank((f + .01, y - .01, z + s * (ww / 2 - .012)), (x - .19, y - .01, z + s * (ww / 2 - .012)), hh * .8, .012, (0, 0, 1), 'wood')
                crocks.mound(b, (f + out * .5, y + hh * .12, z), 1., .035, ('turmeric', 'peppercorn', 'lentils')[j % 3], 5., squash=(.066, ww * .45), seed=j)
            b.lathe([(.011, 0), (.022, .017), (.019, .032), (.001, .036)], 10, (f - .011, y, z), ('warm', 'dark')[(i + j) % 2], 0, axis=(-1, 0, 0))
    b.stop((x, high / 2, (a0 + a1) / 2), (.23, high / 2 + .02, (a1 - a0) / 2 + .05))
    top = high + .045
    crocks.PLAINER[0] = True
    for k, (rr, hh, z) in enumerate(((.115, .34, .54), (.10, .29, .80), (.12, .36, 1.08))):
        crocks.jug(b, (x - .02, top, z), rr, hh, turn=k * .8, seed=(0, 9, 3)[k])
    crocks.basket(b, (x - .02, top, 1.48), .17, .19, handle=.14, turn=.7), crocks.crock(b, (x - .02, top, 1.86), .13, .24, top='cloth', look='green', seed=12)
    crocks.crock(b, (x - .02, top, 2.33), .12, .21, top='clay', look='honey', seed=1), crocks.crock(b, (x - .02, top, 2.62), .105, .18, top='cloth', look='pale', seed=4)
    crocks.basket(b, (x - .02, top, 3.10), .20, .15, squash=(.9, 1.1))

    crocks.PLAINER[0] = False
    plainly(b, furniture, 'turned', lambda f: lambda q, a, c, prof, n, *r, **k: f(q, a, c, prof, min(n, 7), *r, **k), furniture.stool, (3.72, 0, 3.42), .5, .46, .34, 6, kind='round', legs=3)
    easy(b, cloth.broom, (4.42, 0, b.d - .17), math.pi, 4)


# ------------------------------------------------------------ what grows: stairs along the whole left wall
def stairs(b, r):
    xl = -b.w + .06
    steps = ((.42, .52), (.86, .40), (1.25, .30))
    z0, z1 = -3.45, 1.75
    x, f = xl, []
    for y, deep in steps[::-1]:
        for a, c in ((z0, -1.02), (-1.0, z1)):                 # two lengths of board, their joint not in the middle
            b.plank((x + deep / 2, y, a), (x + deep / 2, y, c), deep, .038, UP, 'green', 3, .006, -.006, .03)
            b.plank((x + deep - .012, y - .058, a + .02), (x + deep - .012, y - .058, c - .02), .09, .024, (1, 0, 0), 'green', 2, wob=.05)
        f.append((x, x + deep, y + .019))
        x += deep
    f = f[::-1]
    for z in (z0 + .03, -1.85, .25, z1 - .03):                  # their sides, sawn in steps
        x = xl
        for y, deep in steps[::-1]:
            b.plank((x + deep / 2, 0, z), (x + deep / 2, y - .02, z), deep - .03, .038, (0, 0, 1), 'wood', wob=.02)
            x += deep
    for (y, deep), a in zip(steps, f):
        b.stop(((a[0] + a[1]) / 2, y / 2, (z0 + z1) / 2), (deep / 2, y / 2 + .018, (z1 - z0) / 2))
    lowx, midx, topx = [(q[0] + q[1]) / 2 for q in f]
    y0, y1, y2 = [q[2] for q in f]
    # lowest: potatoes in half a barrel, tomatoes in a crate, beetroot in a flat basket, cucumbers in a hollowed log, onions and carrots (the cart has those from the beginning, and mushrooms)
    z = -3.05
    b.barrel((lowx + .02, y0, z), .235, .22, 18, 'wood', full=None, hoops=(.22, .78), belly=1.05)
    b.heap((lowx + .02, y0 + .150, z), .216, .216, .045, 'straw', 1, 18, 4, .006, flat=.90)
    b.pile('potato', (lowx + .02, y0 + .20, z), (.15, .15), 30, round_=True, out=.06)
    bed = lambda x, y, z, rx, rz, high, seed: b.heap((x, y, z), rx, rz, high, 'straw', seed, 18, 4, .008, flat=.80)       # straw under them: so the box looks as full as it is
    crocks.crate(b, (lowx + .01, y0 + .035, -2.32), (.28, .15, .21), Q, .12, 'wood', seed=1, straw=.065)
    b.pile('tomato', (lowx + .01, y0 + .15, -2.32), (.22, .15), 38, Q, out=.045)
    crocks.basket(b, (lowx, y0, -1.50), .245, .13, flare=1.10, squash=(.92, 1.15), floor=.065)
    bed(lowx, y0 + .055, -1.50, .205, .255, .045, 3)
    b.pile('beetroot', (lowx, y0 + .13, -1.50), (.17, .21), 30, round_=True, out=.045)
    trough(b, (lowx, y0, -.55), .84, .24, Q)
    bed(lowx, y0 + .050, -.55, .165, .385, .045, 4)
    b.pile('cucumber', (lowx, y0 + .12, -.55), (.29, .09), 28, Q, lies='x')
    crocks.basket(b, (lowx, y0, .11), .212, .085, flare=1.10, squash=(1.10, 1.), floor=.03)      # eggs on straw, one by one
    bed(lowx, y0 + .030, .11, .200, .180, .030, 5)
    b.pile('egg', (lowx, y0 + .065, .11), (.16, .14), 36, round_=True, out=.05)
    crocks.crate(b, (lowx + .01, y0 + .035, .62), (.27, .14, .20), Q, .10, 'grey', seed=2, straw=.060)
    b.pile('onion', (lowx + .01, y0 + .14, .62), (.21, .14), 31, Q, out=.07)
    crocks.basket(b, (lowx, y0, 1.32), .27, .14, flare=1.12, squash=(.95, 1.1), floor=.06)
    bed(lowx, y0 + .055, 1.32, .20, .23, .045, 6)
    b.pile('carrot', (lowx, y0 + .13, 1.32), (.15, .16), 28, Q, lies='z', out=.03)
    # middle
    crocks.bowl(b, (midx + .02, y1, -3.10), .21, .13, look='green', t=.013)
    bed(midx + .02, y1 + .055, -3.10, .15, .15, .035, 7)
    b.pile('lemon', (midx + .02, y1 + .10, -3.10), (.12, .12), 30, round_=True, out=.035)
    crocks.crate(b, (midx, y1 + .02, -2.50), (.27, .12, .20), Q, .08, 'grey', seed=3, straw=.050)
    b.pile('pepper', (midx, y1 + .10, -2.50), (.21, .14), 27, Q, out=.06)
    crocks.basket(b, (midx + .02, y1, -1.82), .20, .12, floor=.075)
    bed(midx + .02, y1 + .06, -1.82, .18, .18, .030, 9)
    b.pile('garlic', (midx + .02, y1 + .12, -1.82), (.13, .13), 23, round_=True)
    crocks.bowl(b, (midx + .02, y1, -1.24), .20, .080, seed=2)
    b.pile('chili', (midx + .02, y1 + .07, -1.24), (.11, .12), 37, round_=True, lies='x')
    crocks.crate(b, (midx, y1 + .02, -.52), (.28, .12, .20), Q, .08, 'wood', seed=4, straw=.050)
    b.pile('mushroom', (midx, y1 + .10, -.52), (.22, .14), 20, Q, out=.045)
    # three places wait for what comes to be sold later or what a traveler brings: empty boxes, about 30 x 30 cm. free_N is where the lowest would lie
    crocks.crate(b, (midx, y1 + .004, .16), (.17, .11, .17), Q + .04, 0, 'grey', seed=21, straw=.040)
    crocks.basket(b, (midx + .01, y1, .70), .165, .12, floor=.05)
    crocks.crate(b, (midx, y1 + .004, 1.26), (.18, .12, .17), Q - .05, 0, 'wood', seed=23, straw=.040)
    for k, z in enumerate((.16, .70, 1.26)):
        b.mark('free_%d' % (k + 1), (midx, y1 + .055, z), 90)
    crocks.PLAINER[0] = True
    # highest: the store. Oil in big jars, seed and spice in open pots
    for k, (z, rr, hh) in enumerate(((-3.22, .13, .40), (-2.90, .11, .33), (1.52, .13, .39))):
        crocks.jug(b, (topx + r.uniform(-.015, .015), y2, z), rr, hh, 'cork' if k != 1 else 'cloth', k * .9, 2, ('green', 'honey', 'green')[k], k + (k > 1))
    b.mark('also_oil_1', (topx, y2 + .17, 1.52), 90)
    for k, (z, rr, hh, full) in enumerate(((-2.50, .125, .20, 'peas'), (-2.03, .12, .22, 'lentils'), (-1.55, .125, .18, 'flour'), (-.70, .115, .17, 'peppercorn'), (-.40, .11, .20, 'turmeric'))):
        crocks.crock(b, (topx + .01, y2, z), rr, hh, full, heap=.055, seed=k + 3, turn=k * 1.3, look=('milk', 'green', 'red', 'leek', 'honey')[k])
        b.mark('also_%s_1' % full.replace('peppercorn', 'black_pepper'), (topx + .01, y2 + hh, z), 90)      # out of these the small ones are filled
    for k, (dx, z) in enumerate(((-.06, -1.35), (-.05, -1.11), (-.06, -.89), (.065, -1.23), (.06, -.99))):
        pot(b, 'black_pepper_2', 'pepper_bowl', (topx + dx, y2, z), k * 1.7)
    for k, (dx, z) in enumerate(((-.062, -.215), (-.055, -.085), (.062, -.225), (.06, -.10))):
        pot(b, 'turmeric_2', 'turmeric_bowl', (topx + dx, y2, z), k * 2.3)
    for k, (dx, z) in enumerate(((-.065, .025), (-.060, .150), (.058, .085), (.062, .212))):
        pot(b, 'dihn', 'dihn', (topx + dx, y2, z), k * 1.9)      # butter in its small pots
    for k, (dx, z, turn) in enumerate(((.0, .48, .03), (-.01, .835, -.05), (.005, 1.19, .02))):
        stock.sell(b, 'mortar_box', 'mortar_box', place((topx + dx, y2, z), Q + turn))      # all that the mortar's bowls want, in boxes one carries by their bar
    crocks.PLAINER[0] = False
    for name, z in (('potato', -3.05), ('tomato', -2.32), ('beetroot', -1.50), ('cucumber', -.55), ('egg', .11), ('onion', .62), ('carrot', 1.32)):
        b.mark('price_' + name, (f[0][1] + .012, y0 - .058, z), 90)
    for name, z in (('lemon', -3.10), ('pepper', -2.50), ('garlic', -1.82), ('chili', -1.24), ('mushroom', -.52)):
        b.mark('price_' + name, (f[1][1] + .012, y1 - .058, z), 90)
    b.mark('price_dihn', (f[2][1] + .012, y2 - .058, .12), 90)
    b.mark('price_mortar_box', (f[2][1] + .012, y2 - .058, .835), 90)


# ------------------------------------------------------------ the back wall: open sacks and a bin with grain
def back(b, r):
    zb = -b.d + .12
    # grain stays off the damp floor: a low stage of boards, the big sacks at the back, and before each the small ones that were filled out of it
    x0, x1, hi = -1.46, .84, .20
    for k in range(6):
        z = zb - .04 + (k + .5) * 1.46 / 6
        b.plank((x0 + b.r.uniform(-.02, .02), hi - .022, z), (x1 + b.r.uniform(-.02, .02), hi - .022, z), 1.46 / 6 - .012, .044, UP, 'warm', 3, .006, wob=.05)
    for x in (x0 + .16, (x0 + x1) / 2 - .1, x1 - .18):
        b.plank((x, (hi - .044) / 2, zb - .02), (x, (hi - .044) / 2, zb + 1.38), .09, hi - .044, UP, 'wood', 2, .006, wob=.08)
    b.plank((x0 + .01, hi - .095, zb + 1.405), (x1 - .01, hi - .095, zb + 1.405), .10, .024, (0, 0, 1), 'green', 2, .004, wob=.05)
    b.stop(((x0 + x1) / 2, hi / 2, zb + .69), ((x1 - x0) / 2, hi / 2, .73))
    for k, (kind, what, x, rr, hh, sl) in enumerate((('lentils', 'lentil_sack', -1.165, .235, .50, (.02, .05)), ('peas', 'pea_sack', -.60, .22, .46, (-.02, .06)), ('chickpeas', 'chickpea_sack', -.045, .235, .53, (.02, .04)), ('flour', 'flour_sack', .53, .255, .57, (.02, .04)))):
        small = [(x + dx, dz) for dx, dz in ((-.155, .90), (.005, .89), (.16, .905), (-.08, 1.055), (.085, 1.06), (-.165, 1.215), (-.003, 1.225), (.155, 1.21))]
        z = zb + .42 - .03 * (k % 2)
        crocks.sack(b, (x, hi, z), rr, hh, kind, k, sl, .085)
        b.drum((x, hi + hh * .5, z), rr * 1.03, hh * .5)
        b.mark('also_%s_2' % kind, (x + hh * sl[0], hi + hh * .87 + .06, z + hh * sl[1]), 0)
        b.mark('price_' + kind, (x, hi - .095, zb + 1.42), 0)
        for i, (xx, zz) in enumerate(small):
            stock.sell(b, kind, what, place((xx, hi, zb + zz), i * 2.1 + k, 0, 0, SMALL))
        b.stop((x, hi + .06, zb + 1.055), (.27, .06, .24))
    for x, z, rr, hh, k in ((1.24, zb + .40, .27, .66, 5),):      # and one that waits, still tied
        crocks.shut_sack(b, (x, 0, z), rr, hh, k, (-.03, .05))
        b.drum((x, hh * .42, z), rr * 1.02, hh * .42)
    # flat baskets for sieving grain hang on the wall, no two of one size, none over the other
    for x, y, q in ((-.95, 2.50, .27), (-.28, 2.72, .20), (.28, 2.38, .235), (-3.75, 1.62, .25), (-4.05, 2.22, .19)):
        c = v3(x, y, -b.d + .02)
        sieve(b, c, q)
    crocks.PLAINER[0] = True
    # over the back door a board with what isn't needed before next autumn
    y, z = 2.62, -b.d + .17
    b.plank((-4.15, y, z), (-1.32, y, z), .30, .04, UP, 'warm', 3, .008, -.01, .04)
    for x in (-3.9, -1.55):
        b.plank((x, y - .02, z - .15), (x, y - .24, z - .14), .05, .04, (0, 0, 1), 'wood'), b.plank((x, y - .23, z - .14), (x, y - .025, z + .11), .045, .035, UP, 'wood')
    for k, (x, q, hh) in enumerate(((-3.72, .17, .20), (-3.32, .14, .15), (-2.92, .165, .24), (-1.78, .15, .19))):
        crocks.basket(b, (x, y + .02, z), q, hh, flare=1.18, handle=.15 if k == 1 else None)
    crocks.crock(b, (-2.44, y + .02, z), .13, .23, top='lid', look='pale', seed=14)
    # a shelf over them that ends where the trunk stands before it
    y, dp = 1.32, .30
    for y, x0, x1, dp in ((1.30, -1.42, 1.02, .30), (1.80, -1.30, .72, .25)):
        z = -b.d
        b.plank((x0, y, z + dp / 2 + .01), (x1, y, z + dp / 2 + .01), dp, .036, UP, 'warm', 3, .006, -.012, .04)
        for x in (x0 + .22, x1 - .20):
            b.plank((x, y - .02, z + .015), (x, y - .22, z + .03), .05, .04, (0, 0, 1), 'wood'), b.plank((x, y - .21, z + .03), (x, y - .025, z + dp - .04), .045, .035, UP, 'wood')
    z = -b.d + .16
    for k, (x, rr, hh) in enumerate(((-1.24, .100, .29), (-1.02, .085, .24))):
        crocks.jug(b, (x, 1.318, z), rr, hh, 'cork' if k % 3 else 'cloth', k * .9, seed=k + 10)
    for k, (x, rr, hh) in enumerate(((-.22, .105, .20), (.03, .090, .17), (.27, .10, .22))):
        crocks.crock(b, (x, 1.318, z), rr, hh, top=('lid', 'cloth', 'clay')[k], look=('milk', 'red', 'honey')[k], seed=k + 11)
    for k, (x, dx) in enumerate(((-.845, .03), (-.43, .03), (-.705, -.04), (-.565, .04))):
        pot(b, 'oil_2', 'oil_cruet', (x, 1.318, z + dx), k * 1.9 + .5)
    b.mark('also_oil_2', (-1.02, 1.45, z), 0), b.mark('also_honey_2', (.03, 1.42, z), 0)
    for k, (dx, x) in enumerate(((.03, .52), (.02, .84), (-.05, .68))):
        pot(b, 'honey_2', 'honey_pot', (x, 1.318, z + dx), k * 1.3)
    z = -b.d + .135
    for k, (x, rr, hh) in enumerate(((-1.05, .09, .25), (-.16, .095, .28), (.10, .08, .22))):
        crocks.jug(b, (x, 1.818, z), rr, hh, turn=k * 1.4, seed=k + 15)
    crocks.basket(b, (.50, 1.818, z), .13, .13)
    crocks.PLAINER[0] = False


SMALL = .64                                                    # as large as the bag one carries home is the sack at the cart


def pot(b, place_, kind, at, turn=0., near=True):
    """one more that can be bought. What stands there first is taken last"""
    stock.sell(b, place_, kind, place(at, turn), near)


def sieve(b, at, q):
    """a flat basket for sieving grain, hung on the wall with its hollow to the room"""
    s = Bag(int(b.r.integers(1e6)))
    was, crocks.PLAINER[0] = crocks.PLAINER[0], q < .24
    crocks.turned(s, [(q * .93, 0), (q * .99, .022), (q, .045), (q - .012, .045), (q * .95 - .012, .024), (.001, .012)], (0, 0, 0), 'weave', scale=5.)
    a = np.linspace(0, TAU, (14 if q < .24 else crocks.N) + 1)[:-1]
    crocks.plait(s, np.stack([np.cos(a) * (q - .006), 0 * a + .047, np.sin(a) * (q - .006)], -1), .010)
    crocks.PLAINER[0] = was
    b.take(s, place(at, 0, Q - .06))


# ------------------------------------------------------------ behind the tree: what is precious
def nook(b, r):
    w, d = b.w, b.d
    x, z0, z1 = w - .30, -3.55, -.35                             # a dresser along the right wall: doors below, a board at the hip, shelves over it
    top = .98
    b.plank((x, .05, (z0 + z1) / 2), (x, top - .03, (z0 + z1) / 2), z1 - z0, .50, (1, 0, 0), 'dark', wob=.01)
    z = z0 + .03
    k = 0
    while z < z1 - .1:
        q = min(r.uniform(.38, .52), z1 - .03 - z)
        b.plank((x - .262, .10, z + q / 2), (x - .262, top - .10, z + q / 2), q - .022, .026, (-1, 0, 0), ('green', 'green', 'grey')[k % 3], wob=.03)
        b.lathe([(.013, 0), (.010, .010), (.021, .017), (.024, .026), (.017, .034), (.001, .037)], 12, (x - .275, top - .22, z + q * (.80 if k % 2 else .20)), 'iron', axis=(-1, 0, 0))
        z += q
        k += 1
    b.plank((x - .02, top - .012, z0 - .06), (x - .02, top - .012, z1 + .06), .62, .05, UP, 'warm', 4, .010, wob=.03)
    b.stop((x, top / 2, (z0 + z1) / 2), (.31, top / 2, (z1 - z0) / 2 + .05))
    y = top + .013
    f = x - .10
    for name, z in (('oil', -3.10), ('honey', -2.35), ('black_pepper', -1.62), ('turmeric', -.92), ('salt', -.49)):
        b.mark('price_' + name, (x - .325, top - .055, z), -90)
    # beside each what it comes out of: big oil jars, honey in closed pots, two open ones with spice
    crocks.jug(b, (x + .02, y, -3.39), .125, .40, turn=.5, look='green', seed=2), crocks.jug(b, (x + .06, y, -2.82), .11, .34, 'cloth', 1.1, look='leek', seed=5)
    crocks.crock(b, (x + .06, y, -2.09), .12, .21, top='clay', look='honey', seed=2), crocks.crock(b, (x + .08, y, -2.60), .095, .18, top='cloth', look='pale', seed=3)
    crocks.crock(b, (x + .03, y, -1.33), .115, .13, 'peppercorn', heap=.05, seed=3), crocks.crock(b, (x + .03, y, -.60), .12, .12, 'turmeric', heap=.06, seed=4)
    for k, (what, z) in enumerate((('oil', -3.39), ('oil', -2.82), ('honey', -2.09), ('honey', -2.60), ('black_pepper', -1.33), ('turmeric', -.60))):
        b.mark('also_%s_%d' % (what, 3 + k), (x, y + .12, z), -90)
    for yy, dp, a0, a1 in ((1.52, .26, -3.45, -.62), (1.98, .22, -3.30, -.95)):
        b.plank((w - dp / 2 - .01, yy, a0), (w - dp / 2 - .01, yy, a1), dp, .034, UP, 'warm', 3, .006, -.012, .04)
        for z in (a0 + .3, a1 - .25):
            b.plank((w - .015, yy - .02, z), (w - .03, yy - .20, z), .05, .04, (1, 0, 0), 'wood'), b.plank((w - .03, yy - .19, z), (w - dp + .04, yy - .025, z), .045, .035, UP, 'wood')
        xx, y_ = w - dp * .5 - .01, yy + .018
        crocks.PLAINER[0] = True
        if yy < 1.7:
            for k, (z, rr, hh) in enumerate(((-3.31, .085, .25), (-3.09, .095, .28), (-2.86, .08, .23))):
                crocks.jug(b, (xx, y_, z), rr, hh, turn=k, seed=k + 20)
            for k, z in enumerate((-2.60, -2.44, -2.28, -2.11)):
                pot(b, 'honey', 'honey_pot', (xx + .02 * (k % 2), y_, z), k * 1.9, .7)
            for k, z in enumerate((-1.86, -1.72, -1.58, -1.44)):
                pot(b, 'black_pepper', 'pepper_bowl', (xx - .03 + .05 * (k % 2), y_, z), k * 1.7, .8)
            for k, z in enumerate((-1.20, -1.06, -.92, -.77)):
                pot(b, 'turmeric', 'turmeric_bowl', (xx - .03 + .05 * (k % 2), y_, z), k * 2.3, .8)
        else:
            for k, (z, rr, hh) in enumerate(((-3.18, .09, .18), (-2.95, .08, .15), (-2.72, .095, .20))):
                crocks.crock(b, (xx, y_, z), rr, hh, top=('cloth', 'clay', 'cloth')[k], look=('green', 'honey', 'red')[k], seed=k + 15)
            for k, (z, rr, hh) in enumerate(((-2.36, .08, .23), (-2.14, .09, .26), (-1.92, .075, .21))):
                crocks.jug(b, (xx, y_, z), rr, hh, turn=k * 1.2, seed=k + 25)
            for k, z in enumerate((-1.60, -1.44, -1.28, -1.11)):
                pot(b, 'oil', 'oil_cruet', (xx, y_, z), k * 1.4, .7)
    # and on the board at the hip, before the big ones, what one reaches for first
    for what, kind, k0, all_ in (('oil', 'oil_cruet', .4, ((.02, -3.10), (-.20, -3.38), (-.21, -2.80), (-.20, -3.19), (-.21, -2.99))),
                                 ('honey', 'honey_pot', 1., ((.0, -2.35), (-.20, -2.58), (-.21, -2.02), (-.19, -2.395), (-.21, -2.21))),
                                 ('black_pepper', 'pepper_bowl', 2., ((.0, -1.70), (.01, -1.56), (-.20, -1.76), (-.19, -1.49), (-.20, -1.625))),
                                 ('turmeric', 'turmeric_bowl', 3., ((.0, -.97), (.01, -.84), (-.20, -1.05), (-.19, -.78), (-.20, -.915))),
                                 ('salt', 'salt_cellar', 4., ((.02, -.365), (-.20, -.345), (-.205, -.635), (-.195, -.49)))):
        for k, (dx, z) in enumerate(all_):
            pot(b, what, kind, (x + dx, y, z), k0 + k * 1.7)
    crocks.PLAINER[0] = False
    # under the window a chest to sit down on, with a cushion; a candle that has run down and a pot of sage on the sill
    easy(b, furniture.chest, (3.62, 0, -d + .40), 0, 1.36, .50, .47, 4)
    easy(b, furniture.pillow, place((3.42, .474, -d + .41), .35), .48, .46, .12, 'indigo', 3, dent=.5, round_=True)
    wax.lit(b, (3.24, b.h['pane'][2] + .003, -d + .085), 'pan', 2, .8, .75, burns=False)
    q = v3(3.88, b.h['pane'][2] + .003, -d + .085)
    top = q[1] + home.pot(b, q, .060, seed=3)
    for i in range(16):
        a = i * 2.4
        sprout(b, v3(q[0], top - .004, q[2]) + v3(math.cos(a), 0, math.sin(a)) * .028 * (i / 16), v3(math.cos(a), 2.2 - .12 * i, math.sin(a)) + r.normal(size=3) * .15, UP * .4 + v3(-math.cos(a), 0, -math.sin(a)), r.uniform(.075, .10), r.uniform(.028, .036), r, 'sage', .05, stalk=0., bow=-.2, fold=.5, more=foods.model is not MODEL)
    # over the nook lies a loft on the limb: empty baskets, straw, last year's pumpkins
    y = 2.92
    zl = -2.45
    for i in range(6):
        z = -d + .12 + i * .285
        b.plank((2.72 + r.uniform(-.12, .06), y + r.uniform(-.006, .006), z), (w + .02, y, z), .265, .042, UP, 'grey', 2, .006, wob=.05)
    b.tube([(2.95, y - .09, -d - .02), (2.98, y - .10, -3.2), (2.95, y - .09, zl + .12)], [.062, .066, .06], 6, 'bark', wob=.06)
    b.tube([(4.6, y - .09, -d - .02), (4.62, y - .10, -3.2), (4.6, y - .09, zl + .12)], [.055, .06, .055], 6, 'bark', wob=.06)
    crocks.PLAINER[0] = True
    b.heap((3.9, y + .02, -3.35), 1.0, .62, .42, 'straw', 7, 14, 4, .10)
    crocks.basket(b, (3.12, y + .02, -2.78), .24, .22, handle=.20, turn=.6)
    crocks.basket(b, (3.70, y + .02, -2.66), .19, .16)
    crocks.crate(b, (4.42, y + .02, -2.76), (.30, .22, .20), .12, 0, 'wood', 3, seed=6)
    crocks.PLAINER[0] = False


# ------------------------------------------------------------ in the middle of the way: the barrow the pumpkins came on
def barrow(b, r):
    s = Bag(31)
    y = .60
    L, W = .62, .37                                             # half its length (z), half its width (x)
    for k in range(5):
        x = -W + (k + .5) * 2 * W / 5
        s.plank((x, y, -L), (x, y, L), 2 * W / 5 - .012, .034, UP, 'warm', 2, .005, wob=.04)
    for q in (-1, 1):
        s.plank((q * (W + .012), y + .11, -L - .02), (q * (W + .012), y + .11, L + .02), .20, .026, (1, 0, 0), 'green', 2, .005, wob=.05)
        s.tube([(q * (W - .10), y - .06, -L - .05), (q * (W - .10), y - .06, 0), (q * (W - .09), y - .05, L + .10), (q * (W - .10), y + .02, L + .52), (q * (W - .11), y + .01, L + .62)], [.036, .038, .036, .027, .024], 6, 'wood')
        s.tube([(q * (W - .12), y - .06, L - .22), (q * (W - .08), 0, L - .16)], [.034, .028], 5, 'wood')
    for z in (-L - .012, L + .012):
        s.plank((-W, y + .10, z), (W, y + .10, z), .18, .026, (0, 0, 1), 'green', wob=.05)
    s.tube([(-W - .10, .36, -.30), (W + .10, .36, -.30)], .03, 6, 'iron')
    for q in (-1, 1):
        u = Bag(50 + q)
        wheel(u, (0, 0, 0), .36, 0, 9)
        s.take(u, place((q * (W + .10), .36, -.30), Q))
    crocks.litter(s, (0, y + .02, 0), W, L, .085, 3)
    m = place((-.70, 0, .62), .16)
    b.take(s, m)
    to = lambda x, yy, z: m[:3, :3] @ v3(x, yy, z) + m[:3, 3]
    b.stop(tuple(to(0, .385, 0)), (W + .10, .385, L + .08), .16)
    b.pile('pumpkin', to(0, y + .13, 0), (.26, .51), 42, .16, out=.07)
    b.mark('price_pumpkin', to(W + .032, y + .11, .15), 90 + math.degrees(.16))
    # some have rolled off
    b.pile('pumpkin', to(-.10, .06, 1.62) * [1, 0, 1] + UP * .06, (.12, .12), 3, .3, ware='pumpkin_2')
    crocks.basket(b, to(.72, 0, -.98) * [1, 0, 1], .27, .24, floor=.12)
    c = to(.72, .2, -.98)
    b.drum(tuple(c * [1, 0, 1] + UP * .12), .29, .12)
    b.heap(c * [1, 0, 1] + UP * .10, .235, .235, .07, 'straw', 11, 18, 3, .010, flat=.5)
    b.pile('potato', c * [1, 0, 1] + UP * .21, (.16, .16), 20, round_=True, ware='potato_2')


# ------------------------------------------------------------ between door and hatch: tubs of water with green in them
MODEL = foods.model                                             # plain.py puts a simpler one in its place, but they stand where they stand


def bunches(b, kind, at, r, high, rings, near):
    """the game's own bunches close together in a tub: stalks down, leaves up and out over the rim, nothing through the wall. at: the middle of its foot, r: inside its wall. rings: (how many, how far out the stalks stand, how high, lean in degrees)"""
    v = MODEL(kind, 2.6)[0]
    lo, hi = v.min(0), v.max(0)
    e = np.random.default_rng(len(kind))
    for k, (n, out, foot, lean) in enumerate(rings):
        for i in range(n):
            a = (i + .5 * (k % 2) + e.uniform(-.12, .12)) * TAU / n + k
            o, l = v3(math.cos(a), 0, math.sin(a)), math.radians(lean + e.uniform(-6, 6))
            z = -unit(o * math.sin(l) + UP * math.cos(l))      # its stalks lie along +z, so that way goes down
            t = e.uniform(-.35, .35)                           # turned a little about itself
            y = unit(np.cross(z, np.cross(o, z)))
            y = y * math.cos(t) + np.cross(z, y) * math.sin(t)
            m = np.eye(4)
            m[:3, :3] = np.stack([np.cross(y, z), y, z], 1) * e.uniform(.96, 1.10)
            m[:3, 3] = np.asarray(at, float) + o * out + UP * foot - m[:3, :3] @ v3((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, hi[2])
            for _ in range(60):                                # up, until it lies on the rim and does not go through it
                p = v @ m[:3, :3].T + m[:3, 3] - at
                if not ((np.hypot(p[:, 0], p[:, 2]) > r - .004) & (p[:, 1] < high + .006)).any():
                    break
                m[1, 3] += .003
            stock.sell(b, kind, kind, m, near)


def front(b, r):
    zf = b.d - .10
    for x, kind, rr, hh in ((-1.12, 'spinach', .178, .42), (-.62, 'parsley', .155, .35)):
        z = zf - .34
        b.barrel((x, 0, z), rr, hh, 18, 'wood', full=None, hoops=(.2, .82), belly=1.04)
        crocks.turned(b, [(rr - .020, 0), (.001, .001)], (x, hh * .80 + .012, z), 'glaze', 18)      # water, seen once the green is gone
        # like shingles: the outer ones lie out over the rim, the inner ones over their stalks, and on top the one that can be taken
        rings = ((7, .04, hh - .055, 57), (4, -.03, hh - .015, 52)) if kind == 'spinach' else ((9, .035, hh - .06, 56), (5, -.022, hh - .025, 52))      # parsley has the smaller heads
        bunches(b, kind, v3(x, 0, z), rr - .022, hh, rings, 2.6 if kind == 'spinach' else 2.1)
        b.drum((x, hh / 2, z), rr + .01, hh / 2)
        b.pile(kind, (x, hh + .015, z), (.01, .01), 1, math.pi / 2, round_=True, lies='stand', up=.085)      # it leans to the wall, its face to whoever stands before it
        b.mark('price_' + kind, (x, hh * .45, z - rr - .02), 180)
    # empty baskets to carry things in, one in the other, and a crate of beetroot that nobody has carried to its place yet
    for k in range(2):
        crocks.PLAINER[0] = k < 1
        crocks.basket(b, (.22, .0 + .085 * k, zf - .36), .25 - .008 * k, .22, flare=1.2, handle=.20 if k == 1 else None, turn=.4)
    b.drum((.22, .18, zf - .36), .26, .18)
    crocks.crate(b, (.92, .0, zf - .34), (.30, .26, .22), .06, 0, 'wood', 3, seed=5, straw=.13)
    b.pile('beetroot', (.92, .20, zf - .34), (.22, .14), 22, .06, ware='beetroot_2')
    b.stop((.92, .15, zf - .34), (.31, .15, .23), .06)
    # left of the door: firewood's place in winter, now a bench with tools of the garden
    x0, x1 = -b.w + .22, -3.95
    b.plank((x0, .43, zf - .24), (x1, .43, zf - .24), .36, .06, UP, 'warm', 2, .01, wob=.05)
    for x in (x0 + .14, x1 - .14):
        b.plank((x, .0, zf - .24), (x, .40, zf - .24), .09, .30, (0, 0, 1), 'wood', wob=.05)
    b.stop(((x0 + x1) / 2, .23, zf - .24), ((x1 - x0) / 2, .23, .19))
    for k in range(3):                                           # baskets to borrow, one in the other. The next one stands beside them, the market puts it there
        crocks.PLAINER[0] = k < 2
        crocks.basket(b, (x0 + .30, .46 + .07 * k, zf - .24), .20 - .004 * k, .17, flare=1.2, turn=.3 * k, handle=.16 if k == 2 else None)
    crocks.PLAINER[0] = False
    b.mark('basket', (x1 - .30, .463, zf - .24), 180)
    # charcoal for the kebab, in the corner by the door, where it blackens nothing: four baskets on a low stand
    cx, cz, high = -b.w + .36, 3.02, .17
    for k in range(3):
        b.plank((cx + (k - 1) * .185, high - .018, cz - .30), (cx + (k - 1) * .185, high - .018, cz + .30), .175, .036, UP, 'dark', 2, wob=.05)
    for z in (-.22, .22):
        b.plank((cx - .26, (high - .036) / 2, cz + z), (cx + .26, (high - .036) / 2, cz + z), .06, high - .036, UP, 'wood', wob=.04)
    for k, (dx, dz) in enumerate(((-.135, -.14), (-.130, .135), (.130, -.125), (.135, .145))):
        stock.sell(b, 'charcoal', 'charcoal', place((cx + dx, high, cz + dz), k * 1.9))
    b.mark('price_charcoal', (cx + .285, high - .055, cz), 90)
    b.stop((cx, high / 2, cz), (.28, high / 2, .31))
    # a spade and a rake lean in the corner. Each alone, so that they don't cross
    c = v3(-b.w + .16, 0, 2.55)
    lean = lambda y, out=0., z=0.: c + v3(.115 - .080 * y + out, y, .028 * y + z)
    b.tube([lean(.24), lean(.7, .004), lean(1.20)], [.019, .0165, .0175], 10, 'warm')
    b.tube([lean(1.20, 0, -.075), lean(1.215, 0, 0), lean(1.20, 0, .075)], [.015, .019, .015], 10, 'warm')      # its grip lies across the end
    b.lathe([(.022, 0), (.028, .02), (.026, .13), (.021, .15)], 12, lean(.23), 'iron', .02, axis=unit(lean(1.) - lean(0.)))
    x = np.linspace(-1, 1, 9)
    ys = np.array([0, .025, .06, .14, .22, .285, .30])
    wide = np.array([.030, .072, .092, .100, .103, .100, .096])
    front_ = np.array([[lean(y + .012 * (1 - q * q) * (y < .03) * -1 + (.022 if y > .28 else 0) * (abs(q) > .3), .022 * (1 - q * q), q * h_) for q in x] for y, h_ in zip(ys, wide)])
    U = np.stack(np.meshgrid(x * .1, ys), -1)
    g = b.group()
    b.grid(front_, U, 'iron', g, flip=True), b.grid(front_ - [.006, 0, 0], U, 'iron', g)


SHAPES = {                                                      # a leaf's edge: how far along its rib, how wide there; and where the rib bends
    'near': (((.15, .60), (.42, 1.), (.73, .64)), .46),       # egg-shaped, as the tree's
    'high': (((.25, .86), (.62, .86)), .46),                   # the same from two metres below
    'heart': (((-.11, .44), (.06, .90), (.30, 1.), (.62, .58)), .36),      # the climber's
    'sage': (((.30, .84), (.66, .90)), .50)}


def sprout(b, at, to, face, long, wide, r, shape='near', turned=None, stalk=.022, bow=.34, fold=.36, more=0):
    """one leaf with its stalk from where it grows at the twig: pointed, its edge never quite even, folded along the rib, its tip bent down. face: where its upper side looks.
    turned: how far the year has gone in it, 0 green to 1 dry. more: every second corner that may be spared is (1: for the phone)"""
    edge, half = SHAPES['high' if more and shape == 'near' else shape]
    at, d = np.asarray(at, float), unit(to)
    s = unit(np.cross(d, face))
    n = np.cross(s, d)
    turned = r.random() ** 3 if turned is None else turned
    c = at + d * stalk - n * stalk * .25
    mid = lambda f: c + d * long * f + n * long * bow * (f - 1.45 * f * f)
    U0 = lambda f, k: (.375 + .21 * k, .62 - .46 * f)          # the tile has a leaf's own veins, its rib at .375
    T, U, B = [], [], []
    dry = lambda f, k: np.clip(1.5 * turned - .55 + .45 * abs(k) + .25 * f, 0, 1)
    for k in (1, -1):
        out = [(0., 0., mid(0))] + [(f, k * w, mid(f) + (s * k + n * fold * (1 - .5 * f)) * wide * .5 * w * r.uniform(.90, 1.10)) for f, w in edge] + [(1., 0., mid(1))]
        m = (half, 0., mid(half))
        for x, y in zip(out, out[1:]):
            q = (x, y, m) if k > 0 else (y, x, m)
            T.append([v[2] for v in q]), U.append([U0(v[0], v[1]) for v in q]), B.append([(dry(v[0], v[1]), 0) for v in q])
    if stalk > .01 and not more:
        T.append([at, c + s * .0028, c - s * .0028]), U.append([U0(0, 0)] * 3), B.append([(.2, 0)] * 3)
    T, U, B = np.array(T), np.array(U), np.array(B)
    tile = ('ochre', 'brown') if turned > .93 else ('leaf', 'ochre' if turned > .45 else 'moss')
    if turned > .93:
        B = B * [.55, 0]
    g = b.group()
    b.tris(T, U, tile, g, B), b.tris(T[:, ::-1], U[:, ::-1], tile, g, B[:, ::-1])
    b.spared = getattr(b, 'spared', []) + [g]                 # see make.py


def sprays(b, r, twigs):
    """the tree's leaves: each grows from its twig or from a thin side shoot, one left, one right, towards the light"""
    few = foods.model is not MODEL
    for q in twigs:
        way = q[-1] - q[0]
        along = lambda t: np.array([np.interp(t, np.linspace(0, 1, len(q)), q[:, i]) for i in range(3)])
        side = unit(np.cross(way, UP))
        ends = [(q[-1], unit(q[-1] - q[-2]), 3)]
        for k, t in enumerate((.42, .68)):                     # side shoots
            o = along(t)
            to = unit(unit(way) * .7 + side * (-1) ** (k + int(r.integers(2))) * .8 + UP * r.uniform(-.25, .25))
            e = o + to * r.uniform(.20, .30)
            e[1] = min(e[1], float(roof(b, e[0])) - .14)
            b.tris(*_twiglet(o, e), 'bark', b.group())
            ends += [(e, unit(e - o), 3)]
        for o, to, n in ends:
            across = unit(np.cross(to, UP) + 1e-6)
            for i in range(0, n, 2 if few else 1):
                a = (i - 1) * .95 if n > 1 else r.choice([-1, 1]) * r.uniform(.8, 1.2)
                go = to * math.cos(a) + across * math.sin(a) + UP * r.uniform(-.45, .05)
                l = r.uniform(.13, .22)
                tip = o + unit(go) * l * 1.15
                if tip[1] > float(roof(b, tip[0])) - .07:
                    go = go - UP * 1.2
                sprout(b, o, go, UP + r.normal(size=3) * .30, l, l * r.uniform(.56, .68), r, 'high', more=few)


def _twiglet(a, e, w=.006):
    """a shoot as thin as a pencil lead's pencil: three sides to a point"""
    d = unit(e - a)
    x = unit(np.cross(d, v3(.31, .9, .22)))
    y = np.cross(d, x)
    c = [a + (x * math.cos(k * TAU / 3) + y * math.sin(k * TAU / 3)) * w for k in range(3)]
    l = np.linalg.norm(e - a)
    return np.array([[c[k], c[(k + 1) % 3], e] for k in range(3)]), np.array([[(0, 0), (.03, 0), (.015, l)]] * 3)


# ------------------------------------------------------------ what hangs: from limbs, poles and rafters. It sways, so each piece says from where it hangs
def above(b, r, twigs):
    h = b.hang
    def hung(at, long, make, called='bunch'):
        q = Bag(int(r.integers(1e6)))
        q.r = np.random.default_rng(int(r.integers(1e6)))
        make(q, np.asarray(at, float))
        h.take(q)
        h.from_.append([*[float(v) for v in at], float(long), sum(len(x) for x in q.p)])
        h.called.append(called)
    L, D, F, K = (b.limbs[k] for k in ('left', 'desk', 'loft', 'back'))
    low = lambda line, i: np.array(line[i]) - UP * .06
    # no food up here: nobody could reach it (strung() has it at the front wall). Baskets on ropes: the hoist over the barrow, a smaller one, and one over the counter
    pole = lambda x, z: v3(x, float(roof(b, x)) - .33, z)
    for at, y, rr, kind in ((low(L, 11), 2.42, .30, 'straw'), (pole(-2.55, .55), 2.45, .22, 'straw'), (low(D, 11), 2.60, .21, 'straw')):
        def make(q, a, y=y, rr=rr, kind=kind):
            c = v3(a[0], y, a[2])
            crocks.PLAINER[0] = True
            crocks.basket(q, c, rr, rr * .62, flare=1.25)
            crocks.PLAINER[0] = False
            for e in (.4, 2.5, 4.6):
                q.rope(c + v3(math.cos(e) * rr, rr * .62, -math.sin(e) * rr), c + UP * (rr * .62 + .42), 0, .010, 2)
            q.rope(c + UP * (rr * .62 + .42), a, 0, .012, 2)
            if kind:
                q.heap(c + UP * rr * .42, rr * .8, rr * .8, .09, kind, 3, 14, 3, .03)
        hung(at, at[1] - y, make, 'wicker')
    # something green has come in at the left window and gone on under the straw
    way = b.bend([(-b.w + .05, 1.85, -.18), (-b.w + .05, 2.35, .06), (-b.w + .07, 2.62, .55), (-b.w + .09, 2.60, 1.5), (-b.w + .08, 2.48, 2.3), (-b.w + .06, 2.1, 2.75)], 4)
    b.tube(way, np.linspace(.018, .005, len(way)), 5, 'bark')
    few = foods.model is not MODEL                             # the phone's room
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(way, axis=0), axis=1))])
    for k, l in enumerate(np.linspace(.16, far[-1], 16 if few else 29)):      # a climber: heart-shaped leaves left and right of it, hanging, their faces to the room
        p = np.array([np.interp(l, far, way[:, i]) for i in range(3)]) + v3(.008, 0, 0)
        d = unit(np.array([np.interp(l + .05, far, way[:, i]) - np.interp(l - .05, far, way[:, i]) for i in range(3)]))
        o = np.cross(v3(1, 0, 0), d) * (-1) ** k
        size = r.uniform(.085, .15) * (1 - .35 * l / far[-1])
        sprout(b, p, o * r.uniform(.5, 1.) + v3(r.uniform(.25, .55), r.uniform(-.9, -.35), r.normal() * .15), v3(1, .35, 0) + r.normal(size=3) * .16, size, size * r.uniform(.86, 1.), r, 'heart', stalk=r.uniform(.025, .05), bow=.26, more=few)
    sprays(b, r, twigs)
    tx, tz = b.h['tree'][:2]
    # and some are on their way down through the hole, one now and then. The shader lets them fall
    for k in range(9):
        a = k * 2.4 + .5
        at = v3(tx + math.cos(a) * 1.02, 5.4, tz + math.sin(a) * 1.02)
        q = Bag(k)
        l = (.13, .15, .11)[k % 3]
        sprout(q, at + [-l * .5, -4.3, 0], v3(1, 0, 0), UP, l, l * .62, r, 'near', (.5, .97, .75)[k % 3], more=few)
        h.take(q)
        h.from_.append([*[float(v) for v in at], 0., sum(len(x) for x in q.p)])
        h.called.append('')
    # and some lie on the floor where they came down
    for k in range(21):
        a, q = r.uniform(0, TAU), 1.0 + abs(r.normal()) * .8
        p = v3(tx + math.cos(a) * q, .012, tz + math.sin(a) * q)
        if abs(p[0]) < b.w - .3 and abs(p[2]) < b.d - .3 and not (p[0] > 1.9 and p[2] > .3) and p[0] < 4.5:
            l = r.uniform(.10, .15)
            sprout(b, p, v3(r.normal(), .02, r.normal()), UP + r.normal(size=3) * .06, l, l * r.uniform(.58, .68), r, 'near', r.uniform(.5, 1.) if k % 5 else .2, bow=.22, fold=.30, more=few)


def lamps(b):
    """lanterns on cords from the nearest limb, or from the straw's poles. No two alike"""
    for at, size, power, kind, seed in ((v3(2.62, 2.28, 1.02), 1.15, .62, 'horn', 1), (v3(-1.15, 2.42, .52), 1.15, .62, 'horn', 2), (v3(-3.42, 2.30, -1.85), 1.05, .55, 'clay', 3), (v3(4.05, 2.22, -1.75), 1., .55, 'horn', 4)):
        q = np.concatenate([b.limbs[k] for k in ('desk', 'left', 'loft', 'back')])
        i = np.argmin(np.hypot(q[:, 0] - at[0], q[:, 2] - at[2]))
        if np.hypot(q[i][0] - at[0], q[i][2] - at[2]) < .45:
            hook = q[i] - UP * .02
        else:
            hook = v3(at[0], float(roof(b, at[0])) - .1, at[2])
        lights.hang(b, hook, kind, size, seed, power, hook[1] - at[1] - .22 * size, by='cord')


def trough(b, at, long, wide, turn, tile='warm', high=.15):
    """a log hollowed out: half a tube, thick, its bark outside"""
    s = Bag(int(b.r.integers(1e6)))
    n = 10
    t = np.linspace(math.pi, TAU, n + 1)
    out = np.stack([np.cos(t) * wide, np.sin(t) * high + high], 1)
    ins = np.stack([np.cos(t) * (wide - .03), np.sin(t) * (high - .035) + high], 1)
    xs = np.array([-long / 2, 0, long / 2])
    for q, tl, f in ((out, 'bark', False), (ins, tile, True)):
        P = np.array([[(x, y, z) for z, y in q] for x in xs])
        U = np.stack(np.meshgrid(t * wide, xs), -1)
        s.grid(P, U, tl, s.group(), flip=not f)
    for k in (0, n):
        s.quads([[(xs[0], out[k, 1], out[k, 0]), (xs[-1], out[k, 1], out[k, 0]), (xs[-1], ins[k, 1], ins[k, 0]), (xs[0], ins[k, 1], ins[k, 0])]], [[(0, 0), (.03, long), (.0, long), (.03, 0)]], tile, flip=k == 0)
    for x, f in ((xs[0], False), (xs[-1], True)):
        i = np.array([(0, k, k + 1) for k in range(1, n)])
        for a, g in ((0., f), (.025 if x < 0 else -.025, not f)):
            q = np.stack([np.full(n + 1, x + a), out[:, 1], out[:, 0]], 1)
            s.tris(q[i[:, ::-1] if g else i], out[i[:, ::-1] if g else i], 'end')
    b.take(s, place(at, turn))

"""The grocery from the inner wall face inwards. The tree was there first: somebody laid a house round it, left a hole in the straw where it goes out, and let
its limbs carry the roof. Rain and light fall in through that hole, on its roots. Everything that grows is on the left, on green stairs; sacks at the back,
what is precious (oil, honey, spices) in the nook behind the trunk; the grocer sells at the right, where the hatch opens to the street. From the front door
one looks straight out of the back door into the kitchen garden.
Metres in the house's own frame, see room.py; the openings are the same numbers as in tools/art/village/house_grocery.json. No beam runs from wall to wall: seen from the door it would make a cross with the trunk."""
import math

import numpy as np

from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3
from light import Door, Lamp

from room import HOUSES, Room
from room_gear import wheel
from parts import braid, bundle, lantern, leaf, seesaw, stones, string_of, wall

HOUSES['grocery'] = dict(inside=(10.4, 8.0), high=3.0, ridge=7.0, door=(-3.7, -1.7, 0, 2.45), hatch=(1.35, 4.25, .95, 2.2), tree=(1.7, -1.1, .66), keeper=(3.22, 1.75, -90),
             back=(-3.0, -1.6, 0, 2.2), left=(-1.35, -.05, 1.78, 2.42), pane=(3.05, 4.15, 1.45, 2.25), hole=1.30)
Q = math.pi / 2


def build():
    b = Room('grocery', 11)
    b.hang = Bag(77)                                           # what hangs on strings: a piece of its own, because it sways. Its marks: from where each thing hangs
    b.hang.from_, b.hang.called = [], []
    r = np.random.default_rng(4)
    shell(b, r)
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
    b.off = .042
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
        b.plank((2.42 + r.uniform(-.02, .02), .002, z + q / 2), (w - .05, .002, z + q / 2), q - .012, .05, UP, 'wood', 1, .004, wob=.02)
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
    t = np.linspace(0, TAU, 21)[:-1]
    b.ring(f(tx + np.cos(t) * (hole + .02), tz + np.sin(t) * (hole + .02)) - UP * .05, .075, 6, 'wicker')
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
                        b.plank(at_(q0), at_(q1), .11, .14, nn * [s, 1, 1], 'wood', 2 if q0 - q1 > 2 else 1, 0, -.02 if q0 - q1 > 2 else 0, .16)
    for x in (-w + .08, w - .08):
        b.plank((x, h - .05, -d), (x, h - .05, d), .16, .14, UP, 'wood', 5, .02, 0, .14)
    for x in (-2.55, 3.42):
        q = [v3(x + .04 * math.sin(zz * 1.3), roof(b, x) - .17 + .02 * math.sin(zz * 2.1), zz) for zz in np.linspace(-d - .05, d + .05, 7)]
        b.tube(q, [.125, .13, .125, .135, .125, .12, .115], 7, 'bark', wob=.06)
    b.tube([(0, ridge - .10, -d), (.03, ridge - .11, 0), (0, ridge - .10, d)], .085, 6, 'bark')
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
    n = 17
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
        b.tube(pts, np.linspace(q, .035, len(pts)), 7, 'bark', wob=.12, caps=False)
    # up there it parts. One limb goes out through the straw, the others stay in and carry the roof
    f = v3(tx, 2.75, tz)
    limbs = {
        'out': ([f - UP * .25, f + v3(.10, .55, -.05), v3(tx + .30, 4.3, tz - .18), v3(tx + .12, 5.4, tz - .05), v3(tx - .10, 6.6, tz + .10), v3(tx - .05, 7.4, tz + .1)], .44, .27, 10),
        'left': ([f - UP * .30 - v3(.10, 0, 0), f + v3(-.42, .38, .22), v3(.35, 3.75, -.35), v3(-.75, 4.15, .05), v3(-1.75, 4.42, .35), v3(-2.55, 4.52, .75), v3(-3.05, 4.42, 1.3)], .40, .06, 9),
        'desk': ([f - UP * .30 + v3(.1, 0, .1), f + v3(.38, .35, .45), v3(2.45, 3.45, .25), v3(2.85, 3.66, 1.15), v3(3.35, 3.86, 2.0), v3(3.45, 3.95, 2.9)], .36, .055, 8),
        'loft': ([f - UP * .28 + v3(.1, 0, -.1), f + v3(.52, .22, -.42), v3(2.85, 3.18, -2.05), v3(3.45, 3.62, -2.75), v3(3.5, 3.95, -3.45)], .34, .08, 8),
        'back': ([f - UP * .28 - v3(.05, 0, .1), f + v3(-.35, .42, -.50), v3(.85, 3.75, -2.1), v3(.15, 4.05, -2.75), v3(-.75, 4.15, -3.2)], .32, .05, 8)}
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
        b.tube(q, np.linspace(.036, .008, len(q)), 4, 'bark')
        twigs.append(q)
    L, D, F, K, O = (lines[k] for k in ('left', 'desk', 'loft', 'back', 'out'))
    for base, to, l in ((L[6], (-.2, .5, 1), 1.0), (L[8], (-.3, .3, -1), 1.1), (L[10], (-.6, -.05, .9), .9), (L[12], (-.5, .3, -.9), 1.0), (L[14], (-.6, -.1, .8), .9), (L[-1], (-.9, -.2, .5), .8), (L[-1], (-.3, -.1, 1), .9),
                        (D[6], (-1, .35, .2), 1.0), (D[8], (.7, -.05, .5), .9), (D[10], (-.8, .3, .6), .9), (D[-1], (-.5, -.1, 1), .8), (D[-1], (.6, -.2, .6), .7),
                        (F[8], (-.8, .3, -.6), .8), (F[-1], (.5, -.1, -.5), .6), (K[7], (-.4, .4, .9), .9), (K[9], (.3, .1, -1), .7), (K[-1], (-1, -.1, -.1), .9), (K[10], (-.7, .2, .8), .8),
                        (O[6], (-.7, .5, .7), .9), (O[8], (.6, .4, .9), .8)):
        twig(np.asarray(base), to, l)
    # bracket fungus on the shady side, one above the other like small shelves
    for a, y, q in ((2.75, .92, .17), (2.52, 1.12, .13), (2.98, 1.22, .10), (4.35, 1.75, .12), (4.15, 1.93, .09)):
        o = v3(math.cos(a), 0, -math.sin(a))
        c = v3(tx - .04, y, tz + .03) + o * tr * .93
        b.lathe([(.001, -.030), (q * .8, -.012), (q, .010), (q * .92, .028), (.001, .040)], 10, c, 'linen', .05, smooth=True, squash=(1, 1))
    # somebody has knitted the tree a scarf
    c = v3(tx - .04, 1.42, tz + .03)
    prof = [(.93, -.27), (1.05, -.26), (1.10, -.15), (1.06, -.08), (1.11, .02), (1.07, .10), (1.10, .20), (1.04, .27), (.94, .28)]
    m = np.linspace(0, TAU, 21)
    fit = lambda q: tr * .98 * q * (1 + .085 * np.sin(m * 5 + .4) + .05 * np.sin(m * 3 + 1.7))
    S = np.array([c + np.stack([np.cos(m) * fit(q), 0 * m + y + .03 * np.sin(m * 2), -np.sin(m) * fit(q)], 1) for q, y in prof])
    b.grid(S, np.stack(np.meshgrid(m / TAU * 4, [-p[1] for p in prof]), -1), 'wool', b.group())
    for a, l, s in ((3.72, .86, 0), (3.42, .66, .02)):
        o, w_ = v3(math.cos(a), 0, -math.sin(a)), v3(math.sin(a), 0, math.cos(a))
        top = c + o * tr * 1.10 + UP * (.10 - s)
        q = [top, top + o * .04 - UP * l * .5 + w_ * .03, top + o * .05 - UP * l + w_ * (.05 if s else -.03)]
        b.plank(q[0], q[1], .20, .03, o, 'wool', wob=.1), b.plank(q[1], q[2], .20, .03, o, 'wool', wob=.1)
        for j in range(5):
            z = q[2] + w_ * (j - 2) * .042
            b.tube([z + UP * .01, z - UP * .09 + o * .006], [.011, .006], 3, 'wool')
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
    # its other end: a jar of dried flowers, a bowl of nuts to help oneself, a stack of baskets below
    b.jar((cx - .02, .95, z1 - .22), .085, .20, 'glaze', 10, .5, .6)
    for i in range(9):
        a = i * 2.4
        p = v3(cx - .02, 1.13, z1 - .22) + v3(math.cos(a), 0, math.sin(a)) * .02
        q = p + v3(math.cos(a) * .10, .20 + .05 * (i % 3), math.sin(a) * .10)
        b.tube([p, (p + q) / 2 + UP * .02, q], .004, 3, 'straw')
        b.lathe([(.001, -.02), (.020, 0), (.012, .022), (.001, .026)], 5, q, ('amber', 'wool', 'straw')[i % 3], .1)
    b.bowl((cx - .12, .95, z0 + .10), .12, .06, 'wood', 12)
    b.heap((cx - .12, .985, z0 + .10), .10, .10, .035, 'bark', 6, 10, 2, .018)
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
            hh, ww = TALL[i + 1] - TALL[i] - .024, ends[j + 1] - ends[j] - .028
            open_ = (i, j) in ((2, 1), (3, 6), (4, 4))
            out = .12 if open_ else r.uniform(0, .010)
            f = x - .215 - out
            b.plank((f, y, z - ww / 2), (f, y, z + ww / 2), hh, .024, (-1, 0, 0), ('wood', 'grey', 'green', 'warm', 'wood', 'grey')[int(r.integers(6))], wob=.03)
            if open_:
                for s in (-1, 1):
                    b.plank((f + .01, y - .01, z + s * (ww / 2 - .012)), (x - .19, y - .01, z + s * (ww / 2 - .012)), hh * .8, .012, (0, 0, 1), 'wood')
                b.heap((f + out * .5, y + hh * .15, z), .062, ww * .42, .03, ('amber', 'flour', 'bark')[j % 3], 2, 8, 2, .006)
            b.lathe([(.016, 0), (.027, .024), (.001, .036)], 4, (f - .010, y, z), 'iron', axis=(-1, 0, 0))
    b.stop((x, high / 2, (a0 + a1) / 2), (.23, high / 2 + .02, (a1 - a0) / 2 + .05))
    for k, (rr, hh, t, z) in enumerate(((.12, .30, 'glaze', .56), (.085, .21, 'clay', .86), (.135, .25, 'glaze', 1.22), (.10, .32, 'clay', 1.60), (.075, .17, 'glaze', 2.45), (.12, .27, 'clay', 2.76))):
        b.jar((x - .02, high + .045, z), rr, hh, t, 11, lid='wood' if k % 2 else 'linen')
    b.basket((x - .02, high + .045, 2.06), .20, .17, 11, squash=(.9, 1.1))
    b.basket((x - .02, high + .045, 3.22), .21, .13, 11, squash=(.9, 1.15))
    # a stool, worn hollow
    b.lathe([(.155, .43), (.17, .445), (.165, .475), (.09, .468), (.001, .462)], 12, (3.72, 0, 3.42), 'warm', .02)
    for k in range(3):
        a = .5 + TAU * k / 3
        o = v3(math.cos(a), 0, -math.sin(a))
        b.tube([v3(3.72, .44, 3.42) + o * .09, v3(3.72, 0, 3.42) + o * .19], [.021, .017], 5, 'wood')
    b.drum((3.72, .235, 3.42), .18, .235)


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
    # lowest: potatoes in half a barrel, tomatoes in a crate, beetroot in a flat basket, cucumbers in a hollowed log, onions and carrots (the cart has those from the beginning)
    z = -3.05
    b.barrel((lowx + .02, y0, z), .265, .22, 13, 'wood', full=None, hoops=(.22, .78), belly=1.05)
    b.heap((lowx + .02, y0 + .13, z), .24, .24, .02, 'straw', 1, 11, 2, .012)
    b.pile('potato', (lowx + .02, y0 + .16, z), (.18, .18), 23, round_=True)
    b.crate((lowx + .01, y0 + .035, -2.32), (.34, .15, .25), Q, .12, 'wood')
    b.pile('tomato', (lowx + .01, y0 + .12, -2.32), (.27, .18), 24, Q)
    b.basket((lowx, y0, -1.50), .29, .13, 14, flare=1.10, squash=(.92, 1.15), floor=.065)
    b.pile('beetroot', (lowx, y0 + .11, -1.50), (.17, .19), 20, round_=True)
    trough(b, (lowx, y0, -.55), .95, .24, Q)
    b.pile('cucumber', (lowx, y0 + .10, -.55), (.34, .10), 22, Q, lies='x')
    b.crate((lowx + .01, y0 + .035, .62), (.32, .14, .24), Q, .10, 'grey')
    b.pile('onion', (lowx + .01, y0 + .11, .62), (.25, .17), 21, Q, ware=False)
    b.basket((lowx, y0, 1.32), .27, .14, 13, flare=1.14, squash=(.95, 1.1), floor=.06)
    b.pile('carrot', (lowx, y0 + .11, 1.32), (.15, .16), 17, Q, ware=False, lies='z')
    # middle
    b.bowl((midx + .02, y1, -3.10), .21, .13, 'glaze', 13)
    b.pile('lemon', (midx + .02, y1 + .07, -3.10), (.12, .12), 19, round_=True)
    b.crate((midx, y1 + .02, -2.50), (.27, .12, .20), Q, .08, 'grey')
    b.pile('pepper', (midx, y1 + .08, -2.50), (.21, .14), 13, Q)
    b.basket((midx + .02, y1, -1.82), .20, .12, 12, floor=.075)
    b.pile('garlic', (midx + .02, y1 + .11, -1.82), (.13, .13), 19, round_=True)
    b.bowl((midx + .02, y1, -1.24), .20, .075, 'wood', 12, .5)
    b.pile('chili', (midx + .02, y1 + .06, -1.24), (.11, .12), 24, round_=True, lies='x')
    b.crate((midx, y1 + .02, -.52), (.28, .12, .20), Q, .08, 'wood')
    b.pile('mushroom', (midx, y1 + .08, -.52), (.22, .14), 18, Q)
    b.jar((midx, y1, .10), .125, .24, 'clay', 12, .78, .84, lid='linen')
    b.basket((midx, y1, .62), .19, .15, 12, flare=1.2)
    b.heap((midx, y1 + .10, .62), .155, .155, .05, 'amber', 9, 10, 2, .03)
    b.bowl((midx + .02, y1, 1.20), .18, .10, 'clay', 12)
    b.heap((midx + .02, y1 + .055, 1.20), .145, .145, .05, 'bark', 5, 10, 2, .025)
    # highest: what stands in jars, and lamplight behind it
    for k, (z, rr, hh, t, lid, ears) in enumerate(((-3.20, .14, .36, 'glaze', None, 3), (-2.84, .12, .29, 'glaze', None, 3), (-2.42, .13, .21, 'clay', 'wood', 0), (-2.10, .10, .25, 'clay', 'linen', 0), (-1.66, .15, .30, 'glaze', 'wood', 0),
                                                  (.30, .12, .33, 'clay', 'linen', 0), (.62, .10, .22, 'glaze', 'wood', 0), (1.40, .135, .28, 'clay', None, 3))):
        b.jar((topx + r.uniform(-.02, .02), y2, z), rr, hh, t, 12, .5, .58, lid=lid, ears=ears, turn=k * .7)
    b.basket((topx, y2, 1.00), .16, .20, 11, flare=1.2)
    for name, z in (('potato', -3.05), ('tomato', -2.32), ('beetroot', -1.50), ('cucumber', -.55)):
        b.mark('price_' + name, (f[0][1] + .012, y0 - .058, z), 90)
    for name, z in (('lemon', -3.10), ('pepper', -2.50), ('garlic', -1.82), ('chili', -1.24)):
        b.mark('price_' + name, (f[1][1] + .012, y1 - .058, z), 90)


# ------------------------------------------------------------ the back wall: open sacks and a bin with grain
def back(b, r):
    zb = -b.d + .12
    for k, (kind, inside, x, rr, hh, sl) in enumerate((('lentils', 'amber', -1.02, .29, .56, (.02, .05)), ('peas', 'leaf', -.30, .26, .50, (-.03, .06)), ('flour', 'flour', .48, .33, .66, (.03, .04)))):
        z = zb + .42 - .03 * (k % 2)
        b.sack((x, 0, z), rr, hh, inside, .08, k, 'sack', k * 1.7, (.08, .06, .08, .05), slump=sl)
        b.drum((x, hh * .5, z), rr * 1.03, hh * .5)
        b.mark('ware_' + kind, (x + hh * sl[0], hh * .84 + .06, z + hh * sl[1]), 0)
        b.mark('price_' + kind, (x, hh * .52, z + rr * 1.06 + hh * sl[1] * .6), 0)
    for x, z, rr, hh, k, inside in ((1.20, zb + .36, .27, .52, 5, 'straw'), (.86, zb + .98, .22, .40, 6, 'amber')):        # and those that wait behind them
        b.sack((x, 0, z), rr, hh, inside, .07, k, 'sack', k * 1.1, slump=(-.03, .05))
        b.drum((x, hh * .5, z), rr * 1.02, hh * .5)
    # flat baskets for sieving grain hang on the wall, no two of one size, none over the other
    for x, y, q in ((-.95, 2.50, .27), (-.28, 2.72, .20), (.28, 2.38, .235), (-3.75, 1.62, .25), (-4.05, 2.22, .19)):
        c = v3(x, y, -b.d + .02)
        b.lathe([(q * .96, 0), (q, .035), (q * .93, .055), (q * .86, .022), (.001, .014)], 14, c, 'wicker', .02, axis=(0, .06, 1))
    # over the back door a board with what isn't needed before next autumn
    y, z = 2.62, -b.d + .17
    b.plank((-4.15, y, z), (-1.32, y, z), .30, .04, UP, 'warm', 3, .008, -.01, .04)
    for x in (-3.9, -1.55):
        b.plank((x, y - .02, z - .15), (x, y - .24, z - .14), .05, .04, (0, 0, 1), 'wood'), b.plank((x, y - .23, z - .14), (x, y - .025, z + .11), .045, .035, UP, 'wood')
    for k, (x, q, hh) in enumerate(((-3.72, .17, .20), (-3.32, .14, .15), (-2.92, .165, .24), (-1.78, .15, .19))):
        b.basket((x, y + .02, z), q, hh, 11, flare=1.2, handle=.15 if k == 1 else None)
    gourd2 = ((-2.52, .11), (-2.24, .085))
    for k, (x, q) in enumerate(gourd2):
        n0 = len(b.solid)
        s = Bag(60 + k)
        gourd(s, (0, 0, 0), q, k)
        b.take(s, place((x, y + .02, z), 0))
    # a shelf over them that ends where the trunk stands before it
    y, dp = 1.32, .30
    for y, x0, x1, dp in ((1.30, -1.42, 1.02, .30), (1.80, -1.30, .72, .25)):
        z = -b.d
        b.plank((x0, y, z + dp / 2 + .01), (x1, y, z + dp / 2 + .01), dp, .036, UP, 'warm', 3, .006, -.012, .04)
        for x in (x0 + .22, x1 - .20):
            b.plank((x, y - .02, z + .015), (x, y - .22, z + .03), .05, .04, (0, 0, 1), 'wood'), b.plank((x, y - .21, z + .03), (x, y - .025, z + dp - .04), .045, .035, UP, 'wood')
    kit = (('jar', .11, .26, 'clay'), ('jar', .08, .20, 'glaze'), ('box', .12, .14, 'green'), ('jar', .12, .18, 'glaze'), ('bas', .15, .14, 'wicker'), ('jar', .085, .28, 'clay'), ('jar', .105, .16, 'clay'), ('box', .11, .17, 'warm'), ('jar', .09, .24, 'glaze'), ('bas', .13, .17, 'wicker'))
    for y, dp, xs, o in ((1.318, .30, np.linspace(-1.26, .86, 8), 0), (1.818, .25, np.linspace(-1.14, .56, 6), 4)):
        for k, x in enumerate(xs):
            what, rr, hh, t = kit[(k * 3 + o) % len(kit)]
            ware(b, r, (x + r.uniform(-.03, .03), y, -b.d + dp * .5 + r.uniform(-.01, .02)), what, rr, hh, t, k)


def ware(b, r, at, what, rr, hh, t, k):
    x, y, z = at
    if what == 'jar':
        b.jar((x, y, z), rr * .92, hh, t, 9, lid=('wood', 'linen', None)[k % 3], ears=0)
    elif what == 'bas':
        b.basket((x, y, z), rr * .85, hh, 10)
    else:
        a = r.uniform(-.15, .15)
        o = v3(math.sin(a), 0, math.cos(a))
        b.plank((x, y, z), (x, y + hh, z), rr * 1.8, .16, o, t, wob=.04), b.plank((x, y + hh, z), (x, y + hh + .02, z), rr * 1.9, .175, o, 'wood', wob=.04)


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
        b.lathe([(.013, 0), (.025, .02), (.001, .033)], 4, (x - .275, top - .22, z + q * (.80 if k % 2 else .20)), 'iron', axis=(-1, 0, 0))
        z += q
        k += 1
    b.plank((x - .02, top - .012, z0 - .06), (x - .02, top - .012, z1 + .06), .62, .05, UP, 'warm', 4, .010, wob=.03)
    b.stop((x, top / 2, (z0 + z1) / 2), (.31, top / 2, (z1 - z0) / 2 + .05))
    y = top + .013
    f = x - .10
    for name, z in (('oil', -3.10), ('honey', -2.35), ('black_pepper', -1.62), ('turmeric', -.92)):
        b.mark('ware_' + name, (f, y, z), -90)
        b.mark('price_' + name, (x - .325, top - .055, z), -90)
    # beside each what it comes out of: big oil jars, combs in a bowl, two open crocks with spice
    b.jar((x + .02, y, -3.38), .125, .40, 'glaze', 12, .42, .50, ears=3, turn=.5), b.jar((x + .06, y, -2.82), .11, .34, 'glaze', 12, .42, .50, ears=3, turn=1.1)
    b.jar((x + .06, y, -2.10), .12, .22, 'clay', 12, .78, .84, lid='wood'), b.jar((x + .08, y, -2.60), .095, .19, 'clay', 12, .78, .84, lid='linen')
    b.bowl((x + .02, y, -1.32), .12, .07, 'clay', 12), b.heap((x + .02, y + .04, -1.32), .095, .095, .045, 'coal', 3, 10, 2, .012)
    b.bowl((x + .02, y, -.58), .125, .07, 'copper', 12), b.heap((x + .02, y + .04, -.58), .10, .10, .05, 'amber', 4, 10, 2, .010)
    for yy, dp, a0, a1, o in ((1.52, .26, -3.45, -.62, 2), (1.98, .22, -3.30, -.95, 7)):
        b.plank((w - dp / 2 - .01, yy, a0), (w - dp / 2 - .01, yy, a1), dp, .034, UP, 'warm', 3, .006, -.012, .04)
        for z in (a0 + .3, a1 - .25):
            b.plank((w - .015, yy - .02, z), (w - .03, yy - .20, z), .05, .04, (1, 0, 0), 'wood'), b.plank((w - .03, yy - .19, z), (w - dp + .04, yy - .025, z), .045, .035, UP, 'wood')
        kit = (('jar', .10, .25, 'glaze'), ('jar', .075, .19, 'clay'), ('jar', .115, .17, 'glaze'), ('jar', .08, .27, 'clay'), ('bas', .13, .13, 'wicker'), ('jar', .10, .15, 'clay'), ('jar', .085, .22, 'glaze'))
        for k, z in enumerate(np.linspace(a0 + .14, a1 - .14, 10 if yy < 1.7 else 8)):
            what, rr, hh, t = kit[(k * 3 + o) % len(kit)]
            ware(b, r, (w - dp * .5 - .01, yy + .018, z + r.uniform(-.03, .03)), what, rr, hh, t, k)
    # under the window a chest to sit down on, with a cushion, and a candle that has run down on the sill
    b.plank((2.95, .22, -d + .40), (4.35, .22, -d + .40), .52, .40, UP, 'wood', 2, .012, wob=.03)
    b.plank((2.90, .445, -d + .40), (4.40, .445, -d + .40), .58, .05, UP, 'warm', 2, .012, wob=.03)
    c = v3(3.45, .475, -d + .42)
    b.lathe([(.23, 0), (.27, .035), (.25, .085), (.12, .105), (.001, .098)], 12, c, 'indigo', .05, squash=(1.15, .85))
    b.stop((3.65, .235, -d + .40), (.75, .235, .29))
    q = v3(3.22, b.h['pane'][2] + .005, -d + .08)
    b.lathe([(.05, 0), (.045, .008), (.022, .014), (.020, .07), (.014, .078), (.001, .072)], 8, q, 'flour', .05)
    b.jar((3.86, b.h['pane'][2] + .005, -d + .07), .06, .10, 'clay', 9, .8, .9)
    for i in range(12):
        a = i * 2.4
        leaf(b, v3(3.86, b.h['pane'][2] + .11, -d + .07) + v3(math.cos(a), 0, math.sin(a)) * .025, v3(math.cos(a), .9, math.sin(a)) + r.normal(size=3) * .2, UP, .085, .05, 'leaf')
    # over the nook lies a loft on the limb: empty baskets, straw, last year's pumpkins
    y = 2.92
    zl = -2.45
    for i in range(6):
        z = -d + .12 + i * .285
        b.plank((2.72 + r.uniform(-.12, .06), y + r.uniform(-.006, .006), z), (w + .02, y, z), .265, .042, UP, 'grey', 2, .006, wob=.05)
    b.tube([(2.95, y - .09, -d - .02), (2.98, y - .10, -3.2), (2.95, y - .09, zl + .12)], [.062, .066, .06], 6, 'bark', wob=.06)
    b.tube([(4.6, y - .09, -d - .02), (4.62, y - .10, -3.2), (4.6, y - .09, zl + .12)], [.055, .06, .055], 6, 'bark', wob=.06)
    b.heap((3.9, y + .02, -3.35), 1.0, .62, .42, 'straw', 7, 14, 4, .10)
    b.basket((3.12, y + .02, -2.78), .24, .22, 12, flare=1.2, handle=.20, turn=.6)
    b.basket((3.70, y + .02, -2.66), .19, .16, 11, flare=1.2)
    b.crate((4.42, y + .02, -2.76), (.30, .22, .20), .12, 0, 'wood', straw=False)


# ------------------------------------------------------------ in the middle of the way: the barrow the pumpkins came on
def barrow(b, r):
    s = Bag(31)
    y = .60
    L, W = .74, .40                                             # half its length (z), half its width (x)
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
    s.heap((0, y + .06, 0), W - .02, L - .02, .05, 'straw', 3, 14, 3, .03, flat=.6)
    m = place((-.70, 0, .62), .16)
    b.take(s, m)
    to = lambda x, yy, z: m[:3, :3] @ v3(x, yy, z) + m[:3, 3]
    b.stop(tuple(to(0, .385, 0)), (W + .10, .385, L + .08), .16)
    b.pile('pumpkin', to(0, y + .13, -.06), (.27, .56), 19, .16)
    b.mark('price_pumpkin', to(W + .032, y + .11, .15), 90 + math.degrees(.16))
    # the big ones, that nobody can lift, sit on the floor
    for x, z, q, k in ((-.62, -1.02, .30, 0), (-.10, -1.30, .21, 1), (.52, -.55, .17, 2)):
        gourd(b, to(x, 0, z), q, k)
    # some have rolled off
    b.pile('pumpkin', to(-.10, .06, 1.62) * [1, 0, 1] + UP * .06, (.12, .12), 3, .3, ware=False)
    b.basket(to(.72, 0, -.98) * [1, 0, 1], .27, .24, 14, flare=1.14)
    c = to(.72, .2, -.98)
    b.drum(tuple(c * [1, 0, 1] + UP * .12), .29, .12)
    cabbages(b, r, c * [1, 0, 1] + UP * .20, .16, 5)


def gourd(b, at, q, k):
    """a big pumpkin: ribs, a dent at the top, a stalk that has dried"""
    ribs = 9 + k % 2
    f = lambda a, y: 1 + .075 * abs(np.cos(a * ribs / 2)) ** .7 - .05
    b.lathe([(q * .45, 0), (q * .88, q * .16), (q * 1.05, q * .52), (q * .92, q * .98), (q * .52, q * 1.22), (q * .14, q * 1.14), (.001, q * 1.10)], ribs * 2, np.asarray(at) * [1, 0, 1], 'clay', .015, squash=(1.05, .95), shape=f)
    a = np.asarray(at) * [1, 0, 1] + UP * q * 1.08
    b.tube([a, a + v3(.01, q * .22, .0), a + v3(q * .20, q * .36, q * .08)], [q * .11, q * .06, q * .07], 5, 'moss')
    b.drum((at[0], q * .6, at[2]), q, q * .6)


def cabbages(b, r, at, wide, many):
    """heads of cabbage: leaves round a ball"""
    for k in range(many):
        a = k * 2.4
        q = math.sqrt((k + .3) / many)
        c = np.asarray(at) + v3(math.cos(a) * wide * q, .05 * (1 - q) + .02, math.sin(a) * wide * q)
        s = .085 * r.uniform(.9, 1.15)
        b.lathe([(.001, -s * .9), (s * .75, -s * .55), (s, 0), (s * .8, s * .6), (.001, s * .92)], 8, c, 'leaf', .05)
        for i in range(7):
            e = i * 2.399963
            y = -.5 + 1.0 * i / 7
            o = v3(math.cos(e), 0, math.sin(e))
            leaf(b, c + o * s * .72 + UP * (y * s * .8 - .02), o * (.75 - .5 * y) + UP * (.9 + .4 * y), o, s * 1.5, s * 1.45, 'leaf' if i % 3 else 'moss', .5)


# ------------------------------------------------------------ between door and hatch: tubs of water with green in them
def front(b, r):
    zf = b.d - .10
    for x, kind, rr, hh in ((-1.12, 'spinach', .23, .46), (-.52, 'parsley', .20, .38)):
        z = zf - .34
        b.barrel((x, 0, z), rr, hh, 13, 'wood', full=None, hoops=(.2, .82), belly=1.04)
        b.heap((x, hh * .84, z), rr - .02, rr - .02, .045, 'leaf', 1, 10, 2, .03)
        for i in range(26):
            a, q = i * 2.399963, math.sqrt((i + .6) / 38)
            o = v3(math.cos(a), 0, math.sin(a))
            big = (.15, .095) if kind == 'spinach' else (.092, .066)
            leaf(b, v3(x, hh * .84 + .045, z) + o * rr * .80 * q, o * (.35 + .9 * q) + UP * (1.1 - .75 * q) + r.normal(size=3) * .12, UP + r.normal(size=3) * .25, big[0] * r.uniform(.8, 1.15), big[1] * r.uniform(.8, 1.15), 'leaf' if r.random() < .75 else 'moss')
        b.drum((x, hh / 2, z), rr + .01, hh / 2)
        b.pile(kind, (x, hh * .82, z), (rr * .5, rr * .5), 9, round_=True, lies='stand', up=.145)
        b.mark('price_' + kind, (x, hh * .45, z - rr - .02), 180)
    # empty baskets to carry things in, one in the other, and a crate with last apples... that nobody has sorted yet
    for k in range(3):
        b.basket((.22, .0 + .085 * k, zf - .36), .25 - .008 * k, .22, 13, flare=1.18, handle=.20 if k == 2 else None, turn=.4)
    b.drum((.22, .18, zf - .36), .26, .18)
    b.crate((.92, .0, zf - .34), (.30, .26, .22), .06, 0, 'wood')
    b.pile('beetroot', (.92, .12, zf - .34), (.22, .15), 12, .06, ware=False)
    b.stop((.92, .15, zf - .34), (.31, .15, .23), .06)
    # left of the door: firewood's place in winter, now a bench with tools of the garden
    x0, x1 = -b.w + .22, -3.95
    b.plank((x0, .43, zf - .24), (x1, .43, zf - .24), .36, .06, UP, 'warm', 2, .01, wob=.05)
    for x in (x0 + .14, x1 - .14):
        b.plank((x, .0, zf - .24), (x, .40, zf - .24), .09, .30, (0, 0, 1), 'wood', wob=.05)
    b.stop(((x0 + x1) / 2, .23, zf - .24), ((x1 - x0) / 2, .23, .19))
    for k in range(4):                                           # baskets to borrow, one in the other. The next one stands beside them, the market puts it there
        b.basket((x0 + .30, .46 + .07 * k, zf - .24), .20 - .004 * k, .17, 11, flare=1.2, turn=.3 * k, handle=.16 if k == 3 else None)
    b.mark('basket', (x1 - .30, .463, zf - .24), 180)
    # a spade and a rake lean in the corner. Each alone, so that they don't cross
    c = v3(-b.w + .16, 0, 2.55)
    b.tube([c + v3(.10, .02, 0), c + v3(.0, 1.45, .04)], [.017, .015], 5, 'wood')
    b.plank(c + v3(.115, .0, 0), c + v3(.095, .30, .008), .19, .014, (1, 0, 0), 'iron', wob=.06, taper=1.05)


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
    # over the counter and the way to it: garlic and onions
    for line, i, long, what, rr, n in ((D, 7, 1.25, 'garlic', .046, 8), (D, 9, 1.05, 'onion', .052, 7), (D, 12, 1.30, 'garlic', .046, 8), (L, 6, 1.30, 'onion', .052, 7), (L, 9, 1.10, 'garlic', .044, 7)):
        at = low(line, i)
        def make(q, a, long=long, what=what, rr=rr, n=n, i=i):
            q.tube([a, a - UP * (long - .72)], .008, 4, 'rope')
            braid(q, a - UP * (long - .74), .74, what, rr, n, i)
        hung(at, long, make)
    # herbs in rows along the two poles
    for x, zs in ((-2.55, (-3.3, -2.85, -2.35, -1.75, -1.2, 1.75, 2.35, 2.95)), (3.42, (-.55, .05, .60))):
        for k, z in enumerate(zs):
            a = v3(x, float(roof(b, x)) - .33, z)
            long = .95 + .22 * (k * 7 % 4) / 3 if x < 0 else .72
            def make(q, a, long=long, k=k):
                q.tube([a, a - UP * (long - .34)], .006, 4, 'rope')
                bundle(q, a - UP * (long - .36), .36 + .05 * (k % 2), .115, ('leaf', 'moss', 'amber', 'leaf')[k % 4], k, 7)
            hung(a, long, make)
    # chilies on strings, down from the rafters by the front wall
    for k, x in enumerate((-.75, -.35, .05)):
        a = v3(x, 3.55 + .1 * k, b.d - .30)
        def make(q, a, k=k):
            string_of(q, a, a - UP * (1.0 + .1 * k), 0, 10, .13, .026, 'wool', 5 + k)
        hung(a, 1.1, make)
    # baskets on ropes: the hoist over the barrow, and two smaller ones
    for at, y, rr, kind in ((low(L, 11), 2.42, .30, 'straw'), (low(K, 10), 2.55, .24, None), (v3(-2.55, float(roof(b, 2.55)) - .33, .55), 2.45, .22, 'amber')):
        def make(q, a, y=y, rr=rr, kind=kind):
            c = v3(a[0], y, a[2])
            q.basket(c, rr, rr * .62, 12, flare=1.25)
            for e in (.4, 2.5, 4.6):
                q.rope(c + v3(math.cos(e) * rr, rr * .62, -math.sin(e) * rr), c + UP * (rr * .62 + .42), 0, .010, 2)
            q.rope(c + UP * (rr * .62 + .42), a, 0, .012, 2)
            if kind:
                q.heap(c + UP * rr * .42, rr * .8, rr * .8, .09, kind, 3, 10, 2, .04)
        hung(at, at[1] - y, make, 'wicker')
    # something green has come in at the left window and gone on under the straw
    way = b.bend([(-b.w + .05, 1.85, -.18), (-b.w + .05, 2.35, .06), (-b.w + .07, 2.62, .55), (-b.w + .09, 2.60, 1.5), (-b.w + .08, 2.48, 2.3), (-b.w + .06, 2.1, 2.75)], 4)
    b.tube(way, np.linspace(.018, .006, len(way)), 4, 'bark')
    for k in range(78):
        t = r.uniform(.02, 1) * (len(way) - 1)
        i = min(int(t), len(way) - 2)
        p = way[i] + (way[i + 1] - way[i]) * (t - i) + v3(r.uniform(.0, .10), r.normal() * .11 - .05, r.normal() * .09)
        leaf(b, p, v3(.35, -1, r.normal() * .6), v3(1, .3, 0), r.uniform(.12, .18), r.uniform(.085, .125), 'leaf' if k % 6 else 'moss', .3)
    # leaves, most of them green still, some turned; and some lie on the floor where they came down
    for q in twigs:
        for _ in range(14):
            t = r.uniform(.2, 1.08)
            p = q[0] + (q[-1] - q[0]) * min(t, 1) + r.normal(size=3) * [.16, .09, .16]
            p[1] = min(p[1], float(roof(b, p[0])) - .16)
            leaf(b, p, unit(q[-1] - q[0]) * .5 + r.normal(size=3) * .6 + v3(0, -.55, 0), UP + r.normal(size=3) * .3, r.uniform(.18, .29), r.uniform(.115, .17), 'leaf' if r.random() < .78 else 'amber')
    tx, tz = b.h['tree'][:2]
    # and some are on their way down through the hole, one now and then. The shader lets them fall
    for k in range(9):
        a = k * 2.4 + .5
        at = v3(tx + math.cos(a) * 1.02, 5.4, tz + math.sin(a) * 1.02)
        q = Bag(k)
        leaf(q, (at + [0, -4.3, 0]), v3(1, 0, 0), UP, .15, .09, ('leaf', 'amber', 'amber')[k % 3], .3)
        h.take(q)
        h.from_.append([*[float(v) for v in at], 0., sum(len(x) for x in q.p)])
        h.called.append('')
    for _ in range(34):
        a, q = r.uniform(0, TAU), 1.0 + abs(r.normal()) * .8
        p = v3(tx + math.cos(a) * q, .012, tz + math.sin(a) * q)
        if abs(p[0]) < b.w - .3 and abs(p[2]) < b.d - .3 and not (p[0] > 1.9 and p[2] > .3) and p[0] < 4.5:
            leaf(b, p, v3(r.normal(), .06, r.normal()), UP + r.normal(size=3) * .15, r.uniform(.11, .17), r.uniform(.07, .10), 'amber' if r.random() < .8 else 'leaf', .35)


def lamps(b):
    D, L = b.limbs['desk'], b.limbs['left']
    for at, up, size, power in ((v3(2.62, 2.28, 1.02), None, 1.35, 1.35), (v3(-1.15, 2.42, .52), None, 1.35, 1.35), (v3(-3.42, 2.30, -1.85), float(roof(b, 3.42)) - .12 - 2.30, 1.2, 1.15), (v3(4.05, 2.22, -1.75), None, 1.1, 1.05), (v3(.05, 2.30, -2.95), None, 1.1, .95)):
        if up is None:                                         # from the nearest limb, or the straw's poles
            q = np.concatenate([b.limbs[k] for k in ('desk', 'left', 'loft', 'back')])
            i = np.argmin(np.hypot(q[:, 0] - at[0], q[:, 2] - at[2]))
            if np.hypot(q[i][0] - at[0], q[i][2] - at[2]) < .45:
                at = v3(q[i][0], at[1], q[i][2])
                up = q[i][1] - at[1]
            else:
                up = float(roof(b, at[0])) - .1 - at[1]
        lantern(b, at, size, up)
        b.lamps.append(Lamp(at, power * 1.3))


def trough(b, at, long, wide, turn, tile='warm', high=.15):
    """a log hollowed out: half a tube, thick, its bark outside"""
    s = Bag(int(b.r.integers(1e6)))
    n = 6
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

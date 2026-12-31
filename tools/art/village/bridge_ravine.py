"""The bridge over the ravine where the road ends, still being built: its head stands, the first arch grows on a wooden frame that already spans the gap, the pillar behind it waits.
Beside it a wheel one walks in, which lifts the stones (it turns: game/village/bridges/bridges.gd, its shape: wheel()), and a straw shelter where they are cut.
Its own frame: x on along the road from where it ends, over the ravine, z to the right, y as high as in the world.
Nothing in here may draw a cross: struts spread out from one point and never pass each other, posts end under what they carry, the wheel is boarded shut and has no spokes."""
import numpy as np

import plan as at
import plants
from craft import shade, small, turned
from kit import tube, unit
from masonry import ashlar, bent, board, cord, courses, dim, few, hewn, lamp, pail, plank, pole, prism, up3, wall_line
from shapes import ONE, PLAIN, Hood, Pile, beam, post, quad, sheet, slab

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
E = at.road.point(at.road.s[-1])
DIR = unit(np.append(at.road.point(at.road.s[-1]) - at.road.point(at.road.s[-1] - 1.), 0))[:2]
SIDE = np.array([-DIR[1], DIR[0]])
Y0 = float(at.road_high(at.road.s[-1]))
W, FACE = 2.0, 2.45                                                # half as wide as one walks, and as the stone is
deck = lambda x: Y0 - .085 * np.maximum(np.asarray(x, float) - .3, 0)
D = lambda x: float(deck(x))
AX, A, B = 7.4, 4.8, 4.0                                           # the first arch: its middle, half as wide, how high inside
SPRING = D(AX) - .80 - B
DONE, END = .40, 7.0                                               # so much of the arch stands. Where the planks end
PIER = (AX + A, AX + A + 3.0)
FAR = 17.5
FLOOR = at.L['ravine']['floor']
WHEEL, R_, DEEP = (-2.7, 4.75), 1.72, 1.24                         # middle of the wheel, its inside, how deep
MAST, TIP = (1.0, 5.75), (5.5, 3.05)
NEW = .66                                                          # how bright fresh timber is


def ground(x, z):
    w = E + DIR * x + SIDE * z
    return float(at.height([w], feet=False)[0])


WHEEL_Y = ground(*WHEEL) + R_ + .22
TIP_Y = Y0 + 5.6
HANGS = (TIP_Y - .75, D(5.5) + 1.6, FLOOR + 5.2)                    # where the stone's loops meet the rope: at most, at first, at least
BASKET = 6.4                                                       # how far along the rope over the gap the basket hangs


def line_at(x):
    """the rope over the gap, x along it"""
    a, b = up3(.7, ground(.7, -FACE - .55) + 2.4, -FACE - .55), up3(FAR + 2.4, ground(FAR + 2.4, -FACE - .55) + 2.4, -FACE - .55)
    t = (x - a[0]) / (b[0] - a[0])
    return a + (b - a) * t - [0, 1.3 * np.sin(np.pi * t), 0]


def frame_():
    m = np.eye(4)
    m[:3, 0], m[:3, 2], m[:3, 3] = [DIR[0], 0, DIR[1]], [SIDE[0], 0, SIDE[1]], [E[0], 0, E[1]]
    return m


def unfinished():
    """all that doesn't move, in metres of the world"""
    q = Pile()
    head(q), arch_(q), centring(q), pier(q), far_side(q), walk(q), crane(q), shelter(q), stores(q), line(q)
    for k in ('cobble', 'stone', 'field'):
        q.of[k] = q.of[k].dug_in(lambda v: at.height(E + v[:, :1] * DIR + v[:, 1:] * SIDE, feet=False) - .05)
    p = Pile()
    q.into(p, frame_())
    return p


# ------------------------------------------------------------ stone
round_ = lambda t, k=0.: (AX + np.cos(t) * (A + k), SPRING + np.sin(t) * (B + k))
STEPS = ((3.5, .10), (4.3, .52), (5.0, .94))                       # how far the filling over the arch has come: up to x, so far under the planks


def head(p):
    """the end of the road: a block of stone that grows out of the rock, low walls on it that are not finished"""
    def top(x):
        return D(x) - next((d for e, d in STEPS if x <= e), 9.)
    free = lambda x, h: x < AX - A or ((x - AX) / (A + .46)) ** 2 + ((h - SPRING) / (B + .46)) ** 2 > 1 and h > SPRING
    for s in (-1, 1):
        courses(p, lambda x, s=s: up3(x, 0, s * FACE), (0, 0, s), -2.2, 5.0, -4.2, top, free, 21 + s, .40)
        X = np.linspace(-2.2, 5.0, 25)
        low = lambda x: -4.2 if x < AX - A else SPRING + (B + .3) * np.sqrt(max(1 - ((x - AX) / (A + .3)) ** 2, 0))
        sheet(p['cobble'], np.array([[up3(x, h, s * (FACE - .02)) for h in (low(x), max(top(x), low(x)))] for x in X]), up3(0, 0, s), c=np.tile(dim(), (25, 2, 1)))
    courses(p, lambda z: up3(AX - A, 0, z), (1, 0, 0), -FACE, FACE, -4.2, lambda z: SPRING - .24, lambda *_: True, 27, .40)
    quad(p['cobble'], [up3(AX - A - .02, h, z) for h, z in ((-4.2, -FACE), (-4.2, FACE), (SPRING, FACE), (SPRING, -FACE))], [[0, 0], [2, 0], [2, 2], [0, 2]], dim(), up3(1, 0, 0))
    for z in np.linspace(-FACE, FACE, 6)[:-1] + FACE / 5:            # long stones that stand out: the arch and the frame both begin on them
        ashlar(p['stone'], up3(AX - A + .02, SPRING - .13, z), np.eye(3), [.60, .26, 2 * FACE / 5 - .014], shade(.86), .025)
    for (x0, x1, d) in ((3.5, 4.3, .52), (4.3, 5.0, .94)):           # the filling seen from above
        sheet(p['field'], np.array([[up3(x, D(x) - d - .04, z) for z in (-FACE + .05, 0, FACE - .05)] for x in (x0, x1)]), up3(0, 1, 0), c=np.tile(shade(.62), (2, 3, 1)))
        quad(p['cobble'], [up3(x0, D(x0) - d - .05, -FACE), up3(x0, D(x0) - d - .05, FACE), up3(x0, D(x0) - d + .42, FACE), up3(x0, D(x0) - d + .42, -FACE)], [[0, 0], [2.4, 0], [2.4, .2], [0, .2]], shade(.8), up3(1, 0, 0))
    g = np.random.default_rng(4)
    x = -3.9                                                        # flags on it, up to where the planks begin
    while x < 3.3:
        long = (.55 + .30 * g.random()) * (4 if PLAIN[0] else 1)
        e = np.concatenate([[-W], np.sort(g.uniform(-W * .55, W * .55, 1)), np.sort(g.uniform(W * .56, W * .7, 1)), [W]])
        for a, b in zip(e[:-1], e[1:]):
            t = .01 * g.normal()
            ashlar(p['stone'], up3(x + long / 2, max(D(x + long / 2), ground(x + long / 2, (a + b) / 2) + .025) - .08 + .008 * g.random(), (a + b) / 2), ([np.cos(t), -.085, np.sin(t)], [.085, 1, 0], [-np.sin(t), 0, np.cos(t)]),
                   [long - .014, .16, b - a - .014], shade(.72 + .24 * g.random()), .02, False)
        x += long
    for s in (-1, 1):                                               # the low walls: whole at the road, then two courses, then one
        z = s * (W + .22)
        for a, b, h in ((-3.7 if s < 0 else -.55, .1, .86), (.12, 1.5, .56), (1.52, 2.6 + .5 * (s > 0), .28)):
            wall_line(p, [[a, z], [(a + b) / 2, z], [b, z]], lambda q: D(q[0]) - .25, lambda t, a=a, b=b, h=h: D(a + (b - a) * t) + h, .42, 41 + int(a * 3) + s)


def wedge(s, t0, t1, thick, z0, z1, c, g):
    """one stone of the arch"""
    q = [np.array(round_(t, k)) for t, k in ((t0, 0), (t1, 0), (t1, thick), (t0, thick))]
    u, mid = g.random(2), sum(q) / 4
    P = lambda e, z: up3(e[0], e[1], z)
    for z, sg in ((z0, -1), (z1, 1)):
        quad(s, [P(e, z) for e in q], np.array([[0, 0], [.25, 0], [.25, thick / 2], [0, thick / 2]]) + u, c, up3(0, 0, sg))
    for i, f in enumerate((.7, .9, 1.05, .9)):
        a, b = q[i], q[(i + 1) % 4]
        w, l = (z1 - z0) / 2, np.linalg.norm(b - a) / 2
        n = (a + b) / 2 - mid
        quad(s, [P(a, z0), P(b, z0), P(b, z1), P(a, z1)], np.array([[0, 0], [l, 0], [l, w], [0, w]]) + u, c * [f, 1, 1, 1], up3(n[0], n[1], 0))


def arch_(p):
    """stone by stone from both sides. The last row is not full"""
    g = np.random.default_rng(6)
    n = 21 if not PLAIN[0] else 9
    an = np.linspace(np.pi, 0, n + 1)
    for i in range(n):
        t = (i + .5) / n
        if DONE < t < .86:
            continue
        cuts = np.array([-FACE, -FACE + 1.1 + .5 * (i % 2), .1 + .5 * (i % 2), FACE - 1.3 + .5 * (i % 2), FACE])
        last = t + 1 / n > DONE and t < .5 or .86 < t < .86 + 1 / n
        for k in range(4):
            if last and k in ((1, 2) if t < .5 else (0,)):
                continue
            wedge(p['stone'], an[i] - .004, an[i + 1] + .004, .52 + .05 * g.random(), cuts[k] + .008, cuts[k + 1] - .008, shade(.76 + .28 * g.random()), g)


def pier(p):
    """the pillar in the ravine, as high as it is so far, and what they stand on to build it"""
    x0, x1 = PIER
    y0 = FLOOR - .6
    top = lambda t: SPRING + (1.05 if t < x0 + 1.2 else .62 if t < x0 + 2.1 else .16)
    for s in (-1, 1):
        courses(p, lambda x, s=s: up3(x, 0, s * FACE), (0, 0, s), x0, x1, y0, top, lambda *_: True, 61 + s, .46, sides=(0, 2))
        quad(p['cobble'], [up3(x, h, s * (FACE - .02)) for x, h in ((x0, y0), (x1, y0), (x1, top(x1)), (x0, top(x1)))], [[0, 0], [1.5, 0], [1.5, 4], [0, 4]], dim(), up3(0, 0, s))
    for x, sg, t in ((x0, -1, SPRING - .24), (x1, 1, top(x1))):
        courses(p, lambda z, x=x: up3(x, 0, z), (sg, 0, 0), -FACE, FACE, y0, lambda z, t=t: t, lambda *_: True, 65 + sg, .46, sides=(0, 2))
        quad(p['cobble'], [up3(x - sg * .02, h, z) for h, z in ((y0, -FACE), (y0, FACE), (t, FACE), (t, -FACE))], [[0, 0], [2.4, 0], [2.4, 4], [0, 4]], dim(), up3(sg, 0, 0))
    for z in np.linspace(-FACE, FACE, 6)[:-1] + FACE / 5:
        ashlar(p['stone'], up3(x0 - .02, SPRING - .13, z), np.eye(3), [.60, .26, 2 * FACE / 5 - .014], shade(.86), .025)
    for a, b in ((x0 + .06, x0 + 1.2), (x0 + 1.2, x0 + 2.1), (x0 + 2.1, x1)):      # its top: rubble between the outer stones
        h = top(b - .01) - .03
        quad(p['field'], [up3(a, h, -FACE + .05), up3(b, h, -FACE + .05), up3(b, h, FACE - .05), up3(a, h, FACE - .05)], [[0, 0], [.5, 0], [.5, 2.4], [0, 2.4]], shade(.7), up3(0, 1, 0))
        quad(p['cobble'], [up3(b, h - .5, -FACE + .02), up3(b, h - .5, FACE - .02), up3(b, h, FACE - .02), up3(b, h, -FACE + .02)], [[0, 0], [2.4, 0], [2.4, .25], [0, .25]], shade(.7), up3(1, 0, 0))
    y = SPRING - .55                                                # a floor of planks along its side, on poles that stick in the stone
    zz = FACE + 1.15
    for x in (x0 + .35, x0 + 1.5, x1 - .35):
        pole(p, up3(x, y - .10, FACE - .1), up3(x, y - .10, zz + .22), .07, int(x * 5))
        pole(p, up3(x + .12, FLOOR - .2, zz + .10), up3(x + .03, y - .16, zz), .09, int(x * 7))
    for k in range(4):
        board(p['wood'], up3((x0 + x1) / 2 + .06 * (k % 2), y, FACE + .24 + .27 * k), (1, 0, 0), (0, 0, 1), [x1 - x0 + .5, .25, .05], shade(NEW + .2 + .05 * (k * 3 % 4)), k + 8)
    pail(p, up3(x1 - .5, y + .025, FACE + .5), .16, .26, 4)
    for k, (dx, dz) in enumerate(((.5, .45), (1.05, .5), (.76, .46))):
        ashlar(p['stone'], up3(x0 + dx, y + .15 + .25 * (k == 2), FACE + dz), ([np.cos(.1 * k), 0, -np.sin(.1 * k)], [0, 1, 0], [np.sin(.1 * k), 0, np.cos(.1 * k)]), [.46, .25, .38], shade(.9 - .05 * k))
    ladder_(p, up3(x0 - .9, FLOOR - .1, zz + .45), up3(x0 - .16, y + .75, zz - .25))


def ladder_(p, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    s = unit(np.cross(b - a, up3(0, 1, 0))) * .22
    for k in (-1, 1):
        pole(p, a + s * k, b + s * k, .036, k + 3, 'pale')
    for t in np.linspace(.05, .93, 1 if PLAIN[0] else 20):             # the rungs end in the rails, they don't pass them
        beam(p['wood'], a + (b - a) * t - s * .92, a + (b - a) * t + s * .92, .04, .035, shade(.8))


def far_side(p):
    """over there only the lowest courses lie. The road beyond is a promise"""
    top = lambda x: deck(FAR) * 0 + (2.5 if x < FAR + .9 else 3.25 if x < FAR + 1.7 else 3.95)
    for s in (-1, 1):
        courses(p, lambda x, s=s: up3(x, 0, s * FACE), (0, 0, s), FAR, FAR + 3.2, -3.4, top, lambda *_: True, 81 + s, .42, sides=(0, 2))
        quad(p['cobble'], [up3(x, h, s * (FACE - .02)) for x, h in ((FAR, -3.4), (FAR + 3.2, -3.4), (FAR + 3.2, 2.45), (FAR, 2.45))], [[0, 0], [1.5, 0], [1.5, 3], [0, 3]], dim(), up3(0, 0, s))
    courses(p, lambda z: up3(FAR, 0, z), (-1, 0, 0), -FACE, FACE, -3.4, lambda z: 2.5, lambda *_: True, 85, .42, sides=(0, 2))
    quad(p['cobble'], [up3(FAR + .02, h, z) for h, z in ((-3.4, -FACE), (-3.4, FACE), (2.45, FACE), (2.45, -FACE))], [[0, 0], [2.4, 0], [2.4, 3], [0, 3]], dim(), up3(-1, 0, 0))
    for a, b, h in ((FAR + .05, FAR + .9, 2.47), (FAR + .9, FAR + 1.7, 3.22), (FAR + 1.7, FAR + 3.2, 3.92)):
        quad(p['field'], [up3(a, h, -FACE + .05), up3(b, h, -FACE + .05), up3(b, h, FACE - .05), up3(a, h, FACE - .05)], [[0, 0], [.5, 0], [.5, 2.4], [0, 2.4]], shade(.75), up3(0, 1, 0))
        quad(p['cobble'], [up3(a, h - .8, -FACE + .02), up3(a, h - .8, FACE - .02), up3(a, h, FACE - .02), up3(a, h, -FACE + .02)], [[0, 0], [2.4, 0], [2.4, .4], [0, .4]], shade(.7), up3(-1, 0, 0))


# ------------------------------------------------------------ timber
def centring(p):
    """the frame the arch is laid on: from the long stones on each side struts spread out like fingers and carry three bent ribs, boards over them"""
    in_ = -.10
    an = np.linspace(np.pi, 0, few(18, 3) + 1)
    for z in (-1.95, 0., 1.95):
        bent(p['pale'], [up3(*round_(t, in_ - .12), z) for t in an], (0, 0, 1), .24, .22, .035, shade(NEW + .03))
        for sg in (-1, 1):
            foot = up3(AX + sg * (A - .22), SPRING + .06, z)
            for t in (.20, .335, .47):                               # three struts from one foot
                q = up3(*round_(np.pi * t if sg > 0 else np.pi * (1 - t), in_ - .24), z)
                hewn(p['pale'], foot, q, .19, .20, .03, shade(NEW - .06), long=.02)
    for i in range(few(34)):                                             # the boards the stones lie on
        t = np.pi * (1 - (i + .5) / few(34))
        a, b = np.array(round_(t - .03, in_ + .05)), np.array(round_(t + .03, in_ + .05))
        d = unit(up3(a[0] - b[0], a[1] - b[1], 0))
        m = round_(t, in_ + .03)
        long = np.pi * (A + B) / 2 / few(34)
        board(p['wood'], up3(m[0], m[1], .03 * (i * 7 % 3 - 1)), (0, 0, 1), d, [2 * FACE - .1, long * 1.02, .07], shade(NEW + .22 + .05 * (i * 5 % 4)), i + 60)


def walk(p):
    """planks laid out over what is built, as far as one dares: from here one looks down into the ravine and over to the other side"""
    g = np.random.default_rng(9)
    for z in (-1.35, 1.35):
        hewn(p['beam'], up3(3.0, D(3.0) - .22, z), up3(END + .03, D(END + .03) - .22, z), .24, .24, .04, ends=True)
        hewn(p['beam'], up3(END - .35, round_(np.pi / 2)[1] - .06, z), up3(END - .35, D(END) - .30, z), .20, .20, .03)      # a short leg on the frame
    n = few((END - 3.32) / .27)
    for i in range(n):
        x = 3.32 + (i + .5) * (END - 3.32) / n
        w = 2 * W - .45 + .16 * g.random()
        board(p['wood'], up3(x, D(x) - .055 + .012 * g.random(), .05 * g.normal()), (0, 0, 1), (1, -.085, 0), [w, (END - 3.32) / n - .016, .09], shade(.76 + .24 * g.random()), i * 5 + 11)
    X = (3.55, 5.2, END - .12)
    for s in (-1, 1):                                               # posts with a rope along the side
        q = [up3(x, D(x), s * (W - .30)) for x in X]
        for x, a in zip(X, q):
            pole(p, a - [0, .16, 0], a + [0, .98, 0], .055, int(x * 5) + s)
            p.stops.append([a, .10, a[1] + 1.])
        for a, b in zip(q[:-1], q[1:]):
            cord(p, [a + (b - a) * t + [0, .86 - .16 * np.sin(np.pi * t), 0] for t in np.linspace(0, 1, 11)], .017)
            for e in (a, b):                                         # it goes twice round every post
                w = np.linspace(0, 4 * np.pi, 17)
                cord(p, np.stack([e[0] + np.cos(w) * .066, e[1] + .835 + .05 * w / w[-1], e[2] + np.sin(w) * .066], 1), .015, sides=6)
            p.stops.append([a + [0, .70, 0], b + [0, .70, 0], .10])
    a, b = up3(END - .12, D(END) + 1.02, -W + .10), up3(END - .12, D(END) + 1.02, W - .10)      # a pole across: here it ends
    pole(p, a, b, .055, 5)
    p.stops.append([a - [0, .30, 0], b - [0, .30, 0], .14])
    q = b + [.02, -.05, -.62]
    w = np.linspace(-.5 * np.pi, 1.5 * np.pi, 13)
    cord(p, np.stack([q[0] + np.cos(w) * .064, q[1] + .05 + np.sin(w) * .064, q[2] + 0 * w], 1), .009)
    lamp(p, q + [0, -.045, 0], .95)                                   # and a light on it, so that nobody walks on in the dark


def quad_box(p, x, z, long, deep, low, top):
    hewn(p['beam'], up3(x - long / 2, (low + top) / 2, z), up3(x + long / 2, (low + top) / 2, z), deep, top - low, .04, shade(.9), ends=True)


def crane(p):
    """a mast with a beam that reaches out over the gap, and the stand of the wheel that pulls its rope"""
    g0 = ground(*MAST)
    top = up3(MAST[0], Y0 + 5.2, MAST[1])
    hewn(p['beam'], up3(MAST[0], g0 - .5, MAST[1]), top, .34, .34, .05, ends=True)
    p.stops.append([up3(MAST[0], g0, MAST[1]), .24, None])
    for x, z in ((-.55, 7.35), (2.3 - 2.3 + .15, 3.95)):              # two legs lean against it from behind
        a = up3(x, ground(x, z) - .25, z)
        hewn(p['beam'], a, top - [0, 1.5, 0] + unit(a - top) * [.17, 0, .17], .22, .22, .04)
        p.stops.append([a + [0, .25, 0], .20, a[1] + 1.6])
    out = unit(up3(TIP[0] - MAST[0], 0, TIP[1] - MAST[1]))
    foot, tip = up3(MAST[0], Y0 + .9, MAST[1]) + out * .06, up3(TIP[0], TIP_Y, TIP[1])
    hewn(p['beam'], foot, tip, .26, .28, .04, ends=True)
    side = up3(-out[2], 0, out[0])
    ashlar(p['beam'], up3(MAST[0], Y0 + .70, MAST[1]) + out * .24, (out, [0, 1, 0], side), [.20, .26, .30], shade(.8), .03)      # a block pegged to the mast carries its foot
    for q in (top + [0, -.18, 0] + out * .24, tip - [0, .24, 0]):       # blocks with a wheel in them, the rope runs over it
        for k in (-1, 1):
            ashlar(p['wood'], q + side * .062 * k, (out, [0, 1, 0], side), [.22, .32, .035], shade(.8), .008)
        tube(p['wood'], [q - side * .040 + [0, .02, 0], q + side * .040 + [0, .02, 0]], [.10, .10], 12, 2., plain, ends=p['end'])
        tube(p['iron'], [q - side * .095 + [0, .02, 0], q + side * .095 + [0, .02, 0]], [.018, .018], 10, 2., plain, ends=p['iron'])
    cord(p, [top + out * .16 - [0, .06, 0], tip + [0, .11, 0] - out * .10], .024)      # the rope that holds the beam up
    axle = up3(WHEEL[0] + .06, WHEEL_Y + .19, WHEEL[1] + DEEP / 2 + .32)
    b0, b1 = top + [0, -.06, 0] + out * .24, tip - [0, .12, 0]          # the rope that lifts: from the axle over both blocks
    cord(p, [axle, b0], .022), cord(p, [b0, b1], .022)
    c = up3(WHEEL[0], WHEEL_Y, WHEEL[1])
    z = WHEEL[1] + DEEP / 2 + .62                                   # behind the wheel two legs carry the end of its axle
    for sg in (-1, 1):
        x = WHEEL[0] + sg * 1.15
        a = up3(x, ground(x, z) - .3, z)
        hewn(p['beam'], a, up3(c[0] + sg * .10, c[1] + .10, z), .24, .24, .04, ends=True)
        p.stops.append([a + [0, .3, 0], .20, a[1] + 1.8])
    for zz in (WHEEL[1] - DEEP / 2 + .08, WHEEL[1] + DEEP / 2 - .08):   # under each rim two rollers in a cradle of beams
        low = WHEEL_Y - R_ - .15                                     # a heavy sill lies under it
        for sg in (-1, 1):
            g1 = ground(WHEEL[0] + sg * 1.5, zz)
            quad_box(p, WHEEL[0] + sg * .80, zz, 1.62, .34, min(g1, low) - .25, low + .10 * (sg != 0))
        for sg in (-1, 1):
            t = .42 * sg
            m = c + up3(np.sin(t), -np.cos(t), 0) * (R_ + .13 + .12)
            tube(p['bark'], [m - [0, 0, .09], m + [0, 0, .09]], [.12, .12], 14, 2., plain, .01, 5, ends=p['end'])
            for dz in (-.13, .13):
                hewn(p['beam'], up3(m[0], ground(m[0], zz) - .2, zz + dz), up3(m[0], m[1] + .02, zz + dz), .09, .20, .02)


@small
def line(p):
    """a rope over the gap with a basket on it: how bread and nails come over to the pillar"""
    a, b = up3(.7, D(.7), -FACE - .55), up3(FAR + 2.4, 3.95, -FACE - .55)
    a[1], b[1] = ground(a[0], a[2]), ground(b[0], b[2])
    for q, k in ((a, 1), (b, 2)):
        pole(p, q - [0, .8, 0], q + [0, 2.5, 0], .12, 21 + k)
    p.stops.append([a, .16, None])
    cord(p, [line_at(x) for x in np.linspace(a[0], b[0], 21)], .020, sides=5)


# ------------------------------------------------------------ the masons' things
def shelter(p):
    """a straw roof on four posts, under it the block somebody is cutting"""
    m = np.array([-8.2, 5.1])
    g0 = ground(*m)
    lx, lz = 1.75, 1.25
    def P(u, v):
        x, a, s = u * 2 - 1, np.abs(v), np.sign(v)
        ridge = 3.55 + .22 * x ** 2 + .15 * x
        k = (1 - a) + .12 * np.sin(np.pi * a)
        return m[0] + x * (lx + .45 + .25 * (1 - a)), g0 + 2.24 + (ridge - 2.24) * k - .10 * np.abs(x) ** 4 * a, m[1] + s * (lz + .55) * (a + .03 * np.sin(np.pi * a))
    r = Hood(P, 11, 11, .28, .04, 71)
    r.thatch(p, rows=3, seed=71, cap=.34, rafters=0, fine=.5)
    for sx in (-1, 1):
        for sz in (-1, 1):
            q = up3(m[0] + sx * lx, ground(m[0] + sx * lx, m[1] + sz * lz), m[1] + sz * lz)
            t = up3(q[0] - .04 * sx, float(r.under(q[0], q[2])) + .06, q[2])
            pole(p, q - [0, .4, 0], t, .095, 70 + sx + 3 * sz)
            p.stops.append([q, .14, None])
    for sz in (-1, 1):
        x = lx + .15
        h = float(r.under(m[0], m[1] + sz * (lz - .02))) - .02
        pole(p, up3(m[0] - x, h, m[1] + sz * (lz - .10)), up3(m[0] + x, h + .04, m[1] + sz * (lz - .10)), .075, 77 + sz)
    q = up3(m[0] - .55, 0, m[1])
    q[1] = float(r.under(q[0], q[2]))
    cord(p, [q + [0, .10, 0], q - [0, .24, 0]], .010)
    lamp(p, q - [0, .28, 0], 1.05)
    c = up3(m[0] + .1, g0, m[1] + .1)                                 # a rough block as a table, a stone of the arch on it, half of it done
    ashlar(p['cobble'], c + [0, .26, 0], ([1, 0, -.06], [0, 1, 0], [.06, 0, 1]), [1.15, .72, .74], shade(.74), .045, False)
    M = np.eye(4)[:3]
    M[:, 3] = c + [.05, .82, 0]
    prism(p['stone'], [(-.42, -.20), (.42, -.20), (.34, .20), (-.34, .20)], .52, M, shade(1.0), .018)
    p.stops.append([c + [-.3, .3, 0], c + [.3, .3, 0], .42])
    chips(p, c)
    for k in range(2):                                                # patterns of the stones, cut from boards, lean against the block
        t = np.radians(17 + 4 * k)
        foot = up3(c[0] - .16 + .24 * k, 0, c[2] - .37 - .24 - .05 * k)
        foot[1] = ground(foot[0], foot[2])
        M = np.stack([up3(1, 0, .10 * k), up3(0, np.cos(t), np.sin(t)), up3(0, -np.sin(t), np.cos(t)), foot + [0, .30, .09]], 1)
        prism(p['wood'], [(-.27, -.30), (.27, -.30), (.21, .30), (-.21, .30)], .030, M, shade(1.0 - .2 * k), .005)


@small
def chips(p, c):
    g = np.random.default_rng(12)
    for k in range(22):                                              # splinters round it
        a, r = g.random() * 6.28, .72 + .9 * g.random() ** 2
        x, z = c[0] + np.cos(a) * r, c[2] + np.sin(a) * r * .8
        s = .025 + .05 * g.random()
        M = np.stack([up3(np.cos(a), 0, np.sin(a)), up3(-np.sin(a), 0, np.cos(a)), up3(0, 1, 0), up3(x, ground(x, z) + s * .35, z)], 1)
        w = np.sort(g.random(5) * .9 + np.arange(5)) * 6.283 / 5
        prism(p['stone'], np.stack([np.cos(w) * s * 1.3, np.sin(w) * s * .9], 1), s * .9, M, shade(1.0), s * .2)
    k = unit(up3(.55, 0, .83))                                       # its head is a turned piece of wood, the handle goes through it
    h = c + [-.04, 1.095, -.04]
    tube(p['wood'], [h - k * .085, h - k * .06, h + k * .06, h + k * .085], [.060, .072, .072, .060], 14, 2., plain, .01, 3, ends=p['end'])
    d = up3(k[2], 0, -k[0])
    tube(p['pale'], [h - d * .085, h + d * .10, h + d * .30 - [0, .012, 0]], [.017, .016, .019], 10, 2., plain, ends=p['end'])


def stores(p):
    """stones that are done, trunks and boards: everything waits where the next step needs it"""
    g = np.random.default_rng(15)
    z0 = -3.95
    for r, n in ((0, 3), (1, 2), (2, 1)):                             # stones in a row on two poles, so that they can be lifted
        for i in range(n):
            x = -6.2 - .92 * i - .46 * r
            y = ground(x, z0) + .12 + .20 + .40 * r
            t = .02 * g.normal()
            ashlar(p['stone'], up3(x, y, z0 + .03 * g.normal()), ([np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]), [.80 + .05 * g.random(), .392, .62], shade(.84 + .22 * g.random()), .028)
    for z in (z0 - .2, z0 + .2):
        pole(p, up3(-8.7, ground(-8.7, z) + .05, z), up3(-5.6, ground(-5.6, z) + .05, z), .07, int(z * 9) + 90)
    p.stops.append([up3(-8.1, ground(-8.1, z0) + .5, z0), up3(-6.15, ground(-6.15, z0) + .5, z0), .42])
    zt = 7.9                                                         # trunks behind the wheel, two wedges keep them
    for i, (z, y) in enumerate(((0., .20), (.44, .20), (.88, .19), (.22, .57), (.66, .57))):
        y0 = ground(-4.4, zt + z)
        tube(p['bark'], [up3(-7.0 + .2 * (i % 2), y0 + y, zt + z), up3(-4.6, y0 + y + .01, zt + z), up3(-2.2 - .25 * (i % 3), ground(-2.2, zt + z) + y, zt + z)], [.215, .21, .195], few(16), 2., plain, .02, 71 + i, ends=p['end'])
    p.stops.append([up3(-6.9, ground(-6.9, zt + .4) + .4, zt + .44), up3(-2.4, ground(-2.4, zt + .4) + .4, zt + .44), .62])
    m = up3(-5.1, 0, 3.55)                                            # a trough with lime, boards beside it
    m[1] = ground(m[0], m[2])
    for dz in (-.36, .36):
        board(p['wood'], m + [0, .15, dz], (1, 0, 0), (0, 1, 0), [1.30, .30, .05], shade(.8), 31, True, True, up3(0, 0, np.sign(dz)))
    for dx in (-.63, .63):
        board(p['wood'], m + [dx, .15, 0], (0, 0, 1), (0, 1, 0), [.68, .28, .05], shade(.74), 32, True, True, up3(np.sign(dx), 0, 0))
    quad(p['plaster'], [m + [a, .19 + .02 * (a > 0), b] for a, b in ((-.62, -.34), (.62, -.34), (.62, .34), (-.62, .34))], [[0, 0], [.6, 0], [.6, .34], [0, .34]], shade(.92), up3(0, 1, 0))
    p.stops.append([m + [-.45, .1, 0], m + [.45, .1, 0], .40])
    for i in range(5):                                               # and a pile of planks for the frame
        x, z = -10.4, -3.9
        for k in range(3):
            t = .025 * (i % 3 - 1) + .01 * (k - 1)
            board(p['wood'], up3(x + .05 * (i * 3 % 4) - .04 * k, ground(x, z) + .10 + .058 * i, z + .27 * (k - 1) + .02 * (i * 5 % 3)), (np.cos(t), 0, np.sin(t)), (-np.sin(t), 0, np.cos(t)), [2.3 - .1 * ((i + k) % 2), .25, .052], shade(.78 + .07 * ((i * 7 + k * 3) % 4)), i * 7 + k)
    for x in (-11.2, -9.6):                                          # on two billets, so that they stay dry
        ashlar(p['beam'], up3(x, ground(x, -3.9) + .02, -3.9), np.eye(3), [.12, .11, .95], shade(.8), .015)
    p.stops.append([up3(-11.2, ground(-11.2, -3.9) + .2, -3.9), up3(-9.6, ground(-9.6, -3.9) + .2, -3.9), .42])
    pail(p, up3(-4.1, ground(-4.1, 3.35), 3.35), .16, .27, 6)


# ------------------------------------------------------------ what moves: shapes around their own zero, for bridges.gd
def wheel():
    """a drum one can walk in, open to the road, its back boarded shut. Its axle runs along z"""
    p = Pile()
    n = 40
    a = 2 * np.pi * np.arange(n) / n
    long = 2 * np.pi * R_ / n
    for i, t in enumerate(a):
        e = up3(np.cos(t), np.sin(t), 0)
        board(p['wood'], e * (R_ + .03), (0, 0, 1), up3(-e[1], e[0], 0), [DEEP - .10, long * 1.045, .06], shade(.70 + .06 * (i * 5 % 5)), i + 90, True, False, -e)
        if i % 2 == 0:                                               # a slat to put one's foot against
            beam(p['pale'], e * (R_ - .012) - [0, 0, DEEP / 2 - .1], e * (R_ - .012) + [0, 0, DEEP / 2 - .1], .06, .035, shade(.52))
    for z in (-DEEP / 2, DEEP / 2 - .16):                            # the two rims
        P = np.array([[up3(np.cos(t) * r, np.sin(t) * r, z + dz) for r, dz in ((R_ - .06, 0), (R_ + .13, 0), (R_ + .13, .16), (R_ - .06, .16), (R_ - .06, 0))] for t in np.append(a, 0)])
        for k in range(4):
            f = P[:, k:k + 2]
            mid = np.array([[up3(np.cos(t) * (R_ + .035), np.sin(t) * (R_ + .035), z + .08)] * 2 for t in np.append(a, 0)])
            w = np.linalg.norm(f[0, 1] - f[0, 0]) / 2
            sheet(p['beam'], f, f.mean(1, keepdims=True) - mid, c=np.tile(shade((.9, .8, .9, .7)[k]), (n + 1, 2, 1)),
                  uv=np.stack([np.tile([.1 + .21 * k, .1 + .21 * k + w], (n + 1, 1)), np.repeat(np.arange(n + 1)[:, None] * long / 2, 2, 1)], 2))      # the grain runs round it
        for k in range(8):                                           # it is made of eight bent pieces, a dowel on each side of every joint
            for dz in (-.004, .164):
                for o in (-.045, .045):
                    t = 2 * np.pi * (k + .5) / 8 + o
                    q = up3(np.cos(t) * (R_ + .035), np.sin(t) * (R_ + .035), z + dz)
                    tube(p['pale'], [q - [0, 0, .006], q + [0, 0, .006]], [.022, .022], 10, 2., plain, ends=p['end'])
            t = 2 * np.pi * (k + .5) / 8
            e = up3(np.cos(t), np.sin(t), 0)
            for zz, sg in ((z - .002, -1), (z + .162, 1)):
                a_, b_, w_ = e * (R_ - .055), e * (R_ + .125), up3(-e[1], e[0], 0) * .004
                quad(p['beam'], [a_ - w_ + [0, 0, zz], a_ + w_ + [0, 0, zz], b_ + w_ + [0, 0, zz], b_ - w_ + [0, 0, zz]], [[0, 0], [.01, 0], [.01, .1], [0, .1]], shade(.2), up3(0, 0, sg))
    m = 16                                                           # the back, boards upright beside each other
    x = np.linspace(-R_ - .02, R_ + .02, m + 1)
    h = np.sqrt(np.maximum((R_ + .02) ** 2 - x ** 2, .002))
    g = np.random.default_rng(2)
    for i in range(m):
        u, f = plank(g), shade(.62 + .26 * g.random())
        for z, sg in ((DEEP / 2 - .10, -1), (DEEP / 2 - .04, 1)):
            q = [up3(x[i], -h[i], z), up3(x[i + 1], -h[i + 1], z), up3(x[i + 1], h[i + 1], z), up3(x[i], h[i], z)]
            quad(p['wood'], q, [[u, h[i] / 2], [u + .09, h[i + 1] / 2], [u + .09, -h[i + 1] / 2], [u, -h[i] / 2]], f, up3(0, 0, sg))
    tube(p['bark'], [up3(0, 0, DEEP / 2 - .06), up3(0, 0, DEEP / 2 + .74)], [.17, .16], 18, 2., plain, .01, 4, ends=p['end'])
    t = np.linspace(0, 12 * np.pi, 97)                               # the rope lies round the axle, turn beside turn
    cord(p, np.stack([np.cos(t) * .186, np.sin(t) * .186, DEEP / 2 + .20 + .044 * t / (2 * np.pi)], 1), .022)
    return p


def stone_():
    """what hangs on the rope: a stone of the arch in two loops. Its zero is where the rope holds it"""
    p = Pile()
    y = -1.05
    ashlar(p['stone'], up3(0, y, 0), np.eye(3), [.82, .46, .60], shade(.98), .03)
    for x in (-.24, .24):
        L = [(0, 0)] + [(.12 * k, y + .25 + (1.05 - .25) * (1 - k) * .98) for k in (.5,)] + [(.30, y + .252), (.318, y + .215), (.318, y - .20), (.30, y - .242), (.26, y - .247)]
        P = [up3(x * min(1, abs(b_) / .8), b_, a_) for a_, b_ in L]
        P = P + [up3(q[0], q[1], -q[2]) for q in P[::-1]]
        cord(p, P, .018)
    a = np.linspace(0, 2 * np.pi, 13)                                # an iron ring takes all four
    tube(p['iron'], np.stack([np.cos(a) * .05, .03 + np.sin(a) * .05, 0 * a], 1), np.full(13, .012), 8, 2., plain)
    return p


def basket_():
    """a basket with bread for whoever works on the pillar. Its zero is on the rope"""
    p = Pile()
    for q in (-.18, .18):
        cord(p, [up3(0, .02, 0), up3(q * .6, -.30, 0), up3(q * 1.55, -.56, 0)], .010)
    turned(p['wicker'], up3(0, -.92, 0), [(.004, 0), (.20, 0), (.27, .16), (.30, .36), (.31, .38), (.27, .39), (.22, .10)], 16, 0., True, .015, 2)
    return p


# ------------------------------------------------------------ what the ground and the feet ask, places in its own frame
def own(q):
    d = np.atleast_2d(q) - E
    return d @ DIR, d @ SIDE


def floor(x, z):
    """how high one stands on it, nan beside it"""
    on = (x > -2.4) & (x < END) & (np.abs(z) < W + .05)
    inside = (np.abs(x - WHEEL[0]) < 1.25) & (np.abs(z - WHEEL[1]) < DEEP / 2 + .02)
    return np.where(on, deck(x), np.where(inside, WHEEL_Y - np.sqrt(np.maximum(R_ ** 2 - (x - WHEEL[0]) ** 2, 0)), np.nan))


def free(x, z):
    """metres out of what one may walk on here, minus in it: out onto the planks and into the wheel, not down the ravine. Further back the land itself says it"""
    out = np.maximum(np.maximum(x - END + .20, np.abs(z) - W + .28), -6. - x)
    yard = np.maximum(np.maximum(x + .55, 1.2 - z), np.maximum(z - WHEEL[1] - DEEP / 2, -6. - x))
    return np.minimum(out, yard)


def solid(x, z):
    """metres from the wheel's wall and its back, minus in them"""
    u, v = np.abs(x - WHEEL[0]), z - WHEEL[1]
    side = np.maximum(np.abs(u - 1.64) - .22, np.abs(v) - DEEP / 2)
    back = np.maximum(u - 1.86, np.abs(v - DEEP / 2 - .02) - .10)
    return np.minimum(side, back)


def trod(x, z):
    """metres from the masons' yard: there the earth is bare, and nothing grows through what stands in it"""
    def way(a, b, r):
        a, b = np.array(a, float), np.array(b, float)
        d = b - a
        t = np.clip(((x - a[0]) * d[0] + (z - a[1]) * d[1]) / (d @ d + 1e-9), 0, 1)
        return np.hypot(x - a[0] - d[0] * t, z - a[1] - d[1] * t) - r
    on = np.maximum(np.maximum(-3.9 - x, x - END - .3), np.abs(z) - W - .5)
    return np.minimum.reduce([on, way((-4.4, 5.0), (1.2, 5.2), 1.5), way((-9.2, 5.1), (-7.2, 5.1), 1.75), way((-7., 5.), (-4., 4.2), 1.1), way((-8.3, -3.95), (-6.0, -3.95), .62), way((-.55, 7.4), (-.55, 6.), .9), way((-11.2, -3.9), (-9.4, -3.9), .62),
                              way((-7., 8.35), (-2.2, 8.35), .8), way((-5.4, 1.4), (-5.6, 4.4), .9)])


def measures():
    """for bridges.gd: places in metres of the world"""
    m = frame_()
    w = lambda q: [round(float(k), 3) for k in m[:3, :3] @ np.asarray(q, float) + m[:3, 3]]
    return dict(at=w((0, 0, 0)), way=[round(float(k), 5) for k in DIR], planks=[3.32, END, W], wheel=dict(at=w((WHEEL[0], WHEEL_Y, WHEEL[1])), inside=R_, deep=DEEP),
                rope=w((TIP[0], TIP_Y - .34, TIP[1])), hangs=[round(float(k), 3) for k in HANGS], basket=w(line_at(BASKET)))

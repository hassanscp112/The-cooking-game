"""What the houses of the village share: how a roof is pulled over them like a hood, the lid of a hatch, lanterns, hoods on a line. Each house is a file of its own, house_NAME.py."""
import numpy as np

import plan as at
from kit import step, tube
import craft
import plants
from craft import barrel, basket, bench, bracket, broom, bucket, bunch, climber_on, cloth, crate, door, firewood, heap, ladder, lid, pot, pumpkin, ring, rope, sack, small, tall, turned, turned_disc, window
from plants import card, clump, climber
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, rect_walls, sheet, slab, stack

up3 = lambda x, y, z: np.array([x, y, z], float)


def gable(w, d, eave, rise, front=1.0, low_front=.35, side=.45, sharp=1.25, sway=0., droop=0., tail=(1.6, .35, 0.), peak=0., hump=.12, crest=.0, cowl=.0):
    """a hood whose opening is the front of the house. w, d: outer half width and half depth, eave: height of its lower rim, rise: from there to the ridge.
    front: how far its peak reaches out over the door, low_front: how far its lower corners do. sharp 1: a straight gable, 2: a round one.
    tail: how far it runs out behind the back wall, how high its end hangs (1 the ridge, 0 the eave) and how far to the side. peak: how much higher the peak in front stands
    hump: the ridge swells over the middle. crest: a fold along the ridge. cowl: the opening widens to the front"""
    B = .66
    def P(u, v):
        a = np.abs(v)
        k = np.clip((u - B) / (1 - B), 0, 1)
        f = 1 - step(0., .42, u)
        small = np.maximum((1 - k) ** .85, .07 + .10 * np.sin(np.pi * k) ** 2)
        swell = 1 + hump * np.sin(np.pi * np.minimum(u / B, 1)) + 0 * v
        end = eave + rise * tail[1]
        yr = eave + rise * swell + peak * f
        mid = eave + rise * (1.0 + (tail[1] - 1.0) * k ** 1.3)
        yr = np.where(k > 0, mid + .10 * (1 - k) * k, yr)
        ye = np.where(k > 0, eave + (end - .30 - eave) * k ** .75, eave)
        half = (w + side) * small + .10 * np.sin(np.pi * u) * (k <= 0) + cowl * f
        x = np.sign(v) * half * (a + .13 * np.sin(np.pi * a)) + sway * np.minimum(u / B, 1) ** 1.5 * (1 - a) * (1 - k) + tail[2] * k ** 1.6 + sway * k * (1 - k) * .5
        y = ye + (yr - ye) * (1 - a ** sharp) + crest * np.exp(-(a / .10) ** 2) * (1 - k) - droop * step(.55, 1., a) * np.sin(np.pi * u)
        z0 = d + low_front + (front - low_front) * (1 - a) ** .8
        zb = -d - .30
        z = np.where(k > 0, zb - tail[0] * k, z0 + (zb - z0) * np.minimum(u / B, 1))
        return x, y, z
    return P


def along(w, d, eave_f, eave_b, ridge, front=.7, back=.5, side=.5, sag=0., brows=(), rz=0., round_=1.35, ends=.75, lift=None):
    """a hood pulled over a long house: its ridge runs from side to side. brows: (x, how wide, how high) where the front rim is lifted over a door.
    sag: the ridge hangs in the middle. ends: how far down the ridge comes at both ends"""
    def P(u, v):
        x0 = (u * 2 - 1)
        a = np.abs(v)
        end = step(.62, 1., np.abs(x0))
        x = x0 * (w + side) * (1 - .06 * (1 - a) * end)
        rid = ridge - ends * end ** 1.5 - sag * np.cos(x0 * np.pi / 2) ** 2 + (0 if lift is None else lift(x))
        ef = eave_f + sum(h * np.exp(-((x - bx) / bw) ** 4) for bx, bw, h in brows)
        e = np.where(v < 0, ef, eave_b)
        y = e + (rid - e) * (1 - a ** round_)
        out = np.where(v < 0, d + front + .25 * sum(np.exp(-((x - bx) / bw) ** 4) for bx, bw, _ in brows), d + back)
        z = rz + np.where(v < 0, 1, -1) * (out - np.where(v < 0, 1, -1) * rz) * (a + .10 * np.sin(np.pi * a))
        return x, y, z
    return P


def half(h):
    return np.array(h['inside']) / 2 + h['wall']


# ------------------------------------------------------------ the three shops: their shells only. From the inner face of the walls inwards everything comes from tools/shops
def flap(p, h, stuff, seed):
    """the lid of the hatch: hinged at its upper edge. In the morning it is pushed up and is a roof for whoever stands at the counter, in the evening it comes down.
    Its own frame: zero in the middle of the hinge, hanging down, +z to the street"""
    o = next(o for o in h['openings'] if o['kind'] == 'hatch')
    q, g = Pile(), np.random.default_rng(seed)
    w, tall_ = o['to'] - o['from'] + .16, o['high'] - o['low'] + .10
    n = 5
    for k in range(n):                                               # boards that lie one over the other, so that rain runs off
        y = -(k + .5) * tall_ / n
        slab(q[stuff], up3(.02 * g.normal(), y, .035 + .012 * (k % 2)), [w + .03 * g.normal(), tall_ / n + .015, .03], 0., ONE * [.80 + .2 * g.random(), 1, 1, 1], tip=.006 * g.normal())
    for x in (-w / 2 + .16, w / 2 - .16):                            # rings the ropes are tied to
        ring(q['iron'], up3(x, -tall_ + .05, .075), .035, .009)
    p.flap = dict(pile=q, at=up3((o['from'] + o['to']) / 2, o['high'] + .06, half(h)[1] + .035), wide=w - .32, long=tall_ - .05)


@small
def leaves_of_the_door(p, h, stuff, x0, x1, high, seed, angles=(2.95, 2.95)):
    """two halves, open all day"""
    g = np.random.default_rng(seed)
    z = half(h)[1] + .07
    W = (x1 - x0) / 2 - .02
    for x, sg, a in ((x0, -1, angles[0]), (x1, 1, angles[1])):
        d = up3(-sg * np.cos(a), 0, np.sin(a))
        n = np.cross(d, [0, 1, 0])
        k = 4
        for i in range(k):
            top = high - .12 - .10 * (1 - (i + .5) / k) ** 2
            beam_box(p[stuff], up3(x, .06 + top / 2, z) + d * (i + .5) * W / k + n * .006 * (-1) ** i, [0, 1, 0], d, n, [top, W / k - .014, .05], ONE * [.78 + .22 * g.random(), 1, 1, 1])
        m = up3(x, 0, z) + d * W * .86 + (n * .04 if n[2] > 0 else -n * .04)
        ring(p['iron'], m + [0, 1.05, .01], .06, .011)


@small
def grass_on(p, r, many, seed, us=(.02, .9), vs=.92, tall_=.24):
    """blades of grass on a roof"""
    g = np.random.default_rng(seed)
    for k in range(many):
        q, n = r.on(g.uniform(*us), g.uniform(-vs, vs))
        blades(p['~grass' if g.random() < .7 else '~straw'], q, n, tall_ * (.7 + .8 * g.random()), g)


def blades(s, q, n, tall_, g):
    from kit import unit
    a0, P, U, C = g.random() * 6.28, [], [], []
    for k in range(4):
        a = a0 + k * 1.57 + g.normal() * .3
        o = np.array([np.cos(a), 0, np.sin(a)])
        w = np.array([-o[2], 0, o[0]]) * (.020 + .014 * g.random())
        foot = q + o * .03 - n * .03
        P += [foot - w, foot + w, foot + unit(np.array([0, 1, 0]) + n * .35) * tall_ * (.75 + .4 * g.random()) + o * tall_ * (.2 + .45 * g.random())]
        v = g.random()
        U += [[v, 0], [v + .04, 0], [v + .02, -tall_ / 2]]
        C += [[.6, 0, 0, 0], [.6, 0, 0, 0], [1., 1., 0, 0]]
    s.mesh(np.array(P), np.arange(12).reshape(-1, 3), np.array(U), np.array(C))


def stone_channel(p, a, b, wide=.34):
    """a trough of flat stones that carries water"""
    d = (b - a) / np.linalg.norm(b - a)
    side = np.cross(d, [0, 1, 0])
    beam_box(p['stone'], (a + b) / 2 - [0, .07, 0], d, np.cross(side, d), side, [np.linalg.norm(b - a), .08, wide])
    for k in (-1, 1):
        beam_box(p['stone'], (a + b) / 2 + side * k * wide / 2, d, np.cross(side, d), side, [np.linalg.norm(b - a), .20, .07])


def disc(s, m, n, r, thick, sides=9, turn=0.):
    n = n / np.linalg.norm(n)
    a = np.cross(n, [0, 0, 1] if abs(n[2]) < .8 else [1, 0, 0])
    a /= np.linalg.norm(a)
    b = np.cross(n, a)
    an = turn + 2 * np.pi * np.arange(sides + 1) / sides
    e = m + (a * np.cos(an)[:, None] + b * np.sin(an)[:, None]) * r
    for i in range(sides):
        s.tris([[m + n * thick, e[i], e[i + 1]]], [[[.5, .5], [0, 0], [.2, 0]]], [np.tile(ONE, (3, 1))])


# ------------------------------------------------------------ the homes


def side_window(p, x, y, z, w, h, seed=0, shut=('green', 2.8, 2.6), box=None, **more):
    """the same window in the wall on the right (x > 0) or on the left"""
    q = Pile()
    window(q, 0, y, w, h, abs(x) - .15, shut=shut, seed=seed, box=box, **more)
    m = np.eye(4)
    m[:3, 0], m[:3, 2], m[:3, 3] = ([0, 0, -1], [1, 0, 0], [0, 0, z]) if x > 0 else ([0, 0, 1], [-1, 0, 0], [0, 0, z])
    q.into(p, m)


def hangs(p, *hoods):
    from scipy.ndimage import zoom
    p.hood = hoods[0]                                                # for the shops: ALL['grocery'](HOUSES['grocery']).hood.under(x, z) is how high its roof is from inside
    p.low += [zoom(k, (4, 4, 1), order=1).reshape(-1, 3) for r in hoods for k in (r.inn, r.out)]


def lantern(p, m, size=1., burns=True):
    """hangs from m: a cage of iron round panes of horn, under a small roof"""
    s = size
    if burns:
        p.lamps.append((m - [0, .24 * s, 0], size))
    turned(p['iron'], m, [(.15 * s, -.10 * s), (.10 * s, -.045 * s), (.03 * s, -.015 * s), (.02 * s, .0)], 6, 0., True)
    turned(p['glow' if burns else 'glow:dark'], m, [(.088 * s, -.345 * s), (.106 * s, -.10 * s)], 6, 0., False)
    for k in range(6):                                                # ribs, one at each corner
        a = 2 * np.pi * k / 6
        o = np.array([np.cos(a), 0, np.sin(a)])
        post(p['iron'], m + o * .092 * s - [0, .35 * s, 0], m + o * .112 * s - [0, .10 * s, 0], .010 * s, k, 3)
    turned(p['iron'], m, [(.07 * s, -.40 * s), (.115 * s, -.385 * s), (.115 * s, -.345 * s), (.02, -.345 * s)], 6, 0., False)
    lid_down(p['iron'], m - [0, .40 * s, 0], .07 * s)


def lid_down(s, m, r, sides=6):
    a = 2 * np.pi * np.arange(sides + 1) / sides
    e = m + np.stack([np.cos(a), 0 * a, np.sin(a)], 1) * r
    for i in range(sides):
        s.tris([[m, e[i], e[i + 1]]], [[[0, 0], [.02, 0], [.02, .02]]], [np.tile(ONE * [.6, 1, 1, 1], (3, 1))])


@small
def hood(p, m, along_, s=1., dye='', out=None, up=False):
    """somebody's hood. up: it hangs on a peg by its tip, else head down from a line by its shoulders, as it dries best. The hole is where the face goes"""
    f = along_ / np.linalg.norm(along_)
    o = np.cross(f, [0, 1, 0]) if out is None else np.asarray(out, float)
    K = p['cloth' + (':' + dye if dye else '')]
    # [down, half as wide, how thick, to the side]. Its tip always flops over, and none of them is white
    rows = [(.17, .015, .012, .25), (.07, .055, .035, .19), (.03, .10, .06, .08), (.12, .16, .11, .02), (.28, .19, .14, 0), (.42, .17, .12, 0), (.52, .15, .09, 0), (.60, .21, .09, 0), (.77, .29, .07, 0)] if up else \
        [(0., .30, .03, 0), (.12, .24, .06, 0), (.23, .15, .08, 0), (.36, .19, .14, 0), (.50, .17, .12, .02), (.62, .10, .07, .08), (.68, .05, .04, .17), (.62, .012, .012, .25)]
    x = np.linspace(-1, 1, 7)
    for sg in (-1, 1):
        P = np.array([[m - [0, y * s, 0] + f * (q * b + e) * s + o * sg * (t * (1 - q * q) ** .8 + .006 + (.018 * np.sin(q * 9) if b > .2 else 0)) * s for q in x] for y, b, t, e in rows])
        sheet(K, P, o * sg, c=np.tile(np.interp(np.linspace(0, 1, len(rows)), [0, .3, .6, 1], [.70, .92, 1., .78])[:, None, None] * [1, 0, 0, 0], (1, 7, 1)))
    c = m - np.array([0, (.31 if up else .37) * s, 0])
    a = np.linspace(0, 2 * np.pi, 11)
    E = lambda k, t: c + (np.outer(np.cos(a) * .118 * k, f) + np.outer(np.sin(a) * .135 * k, [0, 1., 0])) * s + np.outer(np.full(11, t), o) * s
    sheet(K, np.stack([E(1.32, .085), E(1.12, .165), E(.92, .150)], 1), np.tile(o, (11, 3, 1)), c=np.tile(np.array([.9, 1., .6])[None, :, None] * [1, 0, 0, 0], (11, 1, 1)))
    e = E(.95, .145)
    for i in range(10):
        q = np.array([c + o * .145 * s, e[i], e[i + 1]])
        p['cloth:char'].tris([q if np.cross(q[1] - q[0], q[2] - q[0]) @ o > 0 else q[::-1]], [[[0, 0], [.1, 0], [.1, .1]]], [np.tile(ONE * [.35, 1, 1, 1], (3, 1))])


def outside(name):
    """one house from outside, each one by hand: house_NAME.py"""
    import importlib
    return importlib.import_module('house_' + name).outside(at.HOUSES[name])


def yard(name, p):
    """what stands round it, in metres of the world: yard(p) in its own file puts it into the Pile p and gives back the bars feet run into"""
    import importlib
    f = getattr(importlib.import_module('house_' + name), 'yard', None)
    return (f and f(p)) or []


def leaf(name, p, o, wide, high, side):
    """one leaf of a door, see craft.leaf. A house may cut its own: leaf(p, o, wide, high, side) in its own file"""
    import importlib
    f = getattr(importlib.import_module('house_' + name), 'leaf', None)
    if f:
        return f(p, o, wide, high, side)
    craft.leaf(p, wide, high, o.get('stuff', 'wood'), side, o.get('arch', 0.), len(name) + int(o['from'] * 10))

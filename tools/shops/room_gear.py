"""The inside of the gear maker's barn (thread "Rebuild the village cooking gear shop"). 14 x 10.4 m, open up to the ridge.
Straight ahead of the gate the forge with its copper hood glows, the big bellows beside it breathe when somebody steps on their board. Along the left
wall hang the stations, each in a bay of its own; in the middle stands the cooks' camp, carved small; at the right the long counter, and behind it the
wall of copper. Metres in the house's frame: zero on the floor in the middle, +z out of the gate, +x right as seen from the street."""
import math

import numpy as np

import camp
import slim
import wares as W
from household import cloth, crocks as C, field, furniture as U, home, lights as lights_, metal as M
from hand import SOFT, TAU, UP, Bag, place, step, unit, v3
from light import Door, Lamp
from parts import seesaw, stones, wall
from room import HOUSES, Room

HOUSES['gear'] = dict(weak=41000, inside=(14.0, 10.4), high=3.6, ridge=8.2, door=(-1.8, 1.8, 0, 3.2), hatch=(3.2, 5.8, .9, 2.3), loft=(-.10, 1.30, 4.9, 6.35), keeper=(4.75, 1.4, -90))
FRAMES = (-5.06, -2.6, 0., 2.6, 5.06)                           # where the posts and the beams over the room stand
FORGE = (2.25, -4.22)                                          # the middle of the hearth; the chimney goes up from here
PLINTH = .84
L, R, F, B = v3(1, 0, 0), v3(-1, 0, 0), v3(0, 0, -1), v3(0, 0, 1)      # what the left wall looks at, the right, the front, the back


def boards(b, o, dx, long, low, top, holes=(), seed=0, tile=('grey',), wide=(.24, .38)):
    """upright boards on the frame, no two quite in one line"""
    q = np.random.default_rng(seed)
    o, dx = np.asarray(o, float), unit(dx)
    n = np.cross(dx, UP)
    marks = sorted({m for a in holes for m in a[:2]})
    s = 0.
    k = 0
    while s < long - 1e-3:
        ww = q.uniform(*wide)
        nxt = [m for m in marks if m > s + 1e-3]
        if nxt and s + ww > nxt[0] - .12:
            ww = nxt[0] - s
        if long - s - ww < .14:
            ww = long - s
        m = s + ww / 2
        parts = [(low, top(m))]
        for a in holes:
            if a[0] < m < a[1]:
                parts = [y for lo, hi in parts for y in ((lo, min(hi, a[2])), (max(lo, a[3]), hi)) if y[1] - y[0] > .02]
        t = tile[int(q.integers(len(tile)))]
        out = q.choice([-.010, .0, .008, .018])
        for lo, hi in parts:
            a, c = o + dx * m + UP * lo, o + dx * m + UP * (hi + .02)
            b.plank(a - n * .015 + n * out, c - n * .015 + n * (out + q.uniform(-.004, .004)), ww + .010, .03, n, t, 2 if hi - lo > 2.5 else 1, .009, wob=.02, ends='dark')
            for y in (1.02, 2.14, 3.30):
                if lo + .05 < y < hi - .05:
                    for e in (-1, 1):
                        g = o + dx * (m + e * (ww / 2 - .045 + q.uniform(-.01, .01))) + UP * (y + q.uniform(-.025, .025)) + n * out
                        b.lathe([(.0085, 0), (.001, .005)], 4, g, 'iron', 0, axis=n)
        s += ww
        k += 1


def painted(b, x, za, zc, low, high, n, seed=0, wide=(.20, .30)):
    """painted boards on a wall across x, all from the whole part of the paint: a bare one behind a rail would read as a cross"""
    q = np.random.default_rng(seed)
    z, s = za, float(np.sign(n[0]))
    while z < zc - 1e-3:
        w = q.uniform(*wide)
        w = zc - z if zc - z - w < .14 else w
        o = x + s * q.uniform(0, .010)
        P = np.array([[(o, y, z + .003), (o, y, z + w - .003)] for y in np.linspace(low, high, 4)])
        u = q.uniform(*GREEN[:2])
        U = np.stack(np.meshgrid([u, u + min(w, GREEN[2])], np.linspace(low, high, 4) + q.uniform(0, 2)), -1)
        b.grid(P, U, 'green', 0, flip=s > 0)
        z += w


GREEN = (.68, .72, .26)                                       # metres into the paint, from there to there, and so wide it stays whole


def lath(b, line, wide, thick, up, tile, edge, luck=None):
    """a sawn board or bar with broken edges, straight from its first place to its last"""
    b.plank(line[0], line[-1], wide, thick, up, tile, len(line) - 1, edge, wob=.06, nick=.25)


def nails(b, places, n, r=.012):
    for p in places:
        b.lathe([(r, 0), (r * .8, r * .7), (.001, r)], 5, p, 'iron', 0, axis=n)


def build():
    b = Room('gear', 13)
    b.bed = .52                                                # how far the glow reaches from the middle of the embers
    b.eyes = .75
    b.grain = ((0, .023), (.6, .016), (2.2, .029), (3.5, .060))            # metres: how rough a shape may become, from this height on
    shell(b), roof(b), floor(b)
    forge(b)
    bellows(b)
    stations(b)
    camp.table(b, (-.62, 0, -.28))
    counter(b)
    copper_wall(b)
    corner_of_the_smith(b)
    shelves(b)
    by_the_gate(b)
    overhead(b)
    lights(b)
    swinging(b)
    slim.down(b, b.grain)
    for q, _ in b.pieces.values():
        slim.down(q, ((-9, .021),))
    b.grain = tuple((y, off) for y, off in b.grain)          # what the light leaves to do
    return b


# ------------------------------------------------------------ the house itself
def shell(b):
    w, d, h, ridge = b.w, b.d, b.h['high'], b.h['ridge']
    roof_ = lambda x: h + (ridge - h) * (1 - abs(x) / w)
    q = b.h['loft']
    b.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, d + .02), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, -1), 5.))
    for o in b.doors[:-1]:                                     # the day comes in wide and cool, so the copper has something to stand out from
        o.power *= 1.9
    holes = b.holes() + [(w - q[1], w - q[0], q[2], q[3])]
    low = PLINTH - .05
    boards(b, (-w, 0, -d), (1, 0, 0), 2 * w, low, lambda s: roof_(s - w) + .12, seed=1)
    boards(b, (w, 0, -d), (0, 0, 1), 2 * d, low, lambda s: h + .16, seed=2)
    boards(b, (-w, 0, d), (0, 0, -1), 2 * d, low, lambda s: h + .16, seed=3)
    boards(b, (w, 0, d), (-1, 0, 0), 2 * w, low, lambda s: roof_(s - w) + .12, holes, seed=4)
    # the foot of the walls: field stones a hand deep, one broad board on top where things stand
    door = b.h['door']
    for o, dx, long, seed in (((-w, 0, -d), B, 0, 0),) if False else (((-w, 0, -d + .13), (1, 0, 0), 2 * w, 5), ((w - .13, 0, -d), (0, 0, 1), 2 * d, 6), ((-w + .13, 0, d), (0, 0, -1), 2 * d, 7),
                                                            ((w, 0, d - .13), (-1, 0, 0), w - door[1] - .16, 8), ((door[0] - .16, 0, d - .13), (-1, 0, 0), w + door[0] + .16, 9)):
        wall(b, o, dx, long, PLINTH, 'fieldstone', cell=.6, bulge=.035, free=True, seed=seed)
        o, dx = np.asarray(o, float), unit(dx)
        n = np.cross(dx, UP)
        s = 0.
        g = np.random.default_rng(seed)
        while s < long - .05:                                  # hewn boards of uneven length
            e = min(long, s + g.uniform(1.7, 2.9))
            e = long if long - e < .7 else e
            b.plank(o + dx * (s + .006) + UP * (PLINTH + .015) - n * .045, o + dx * (e - .006) + UP * (PLINTH + .015) - n * .045, .24, .05, UP, 'warm', 2, .008, wob=.06)
            s = e
    for x in (door[0], door[1]):                               # the ends of the stone beside the gate
        s = np.sign(x)
        wall(b, (x + s * .10, 0, d - .15 if s > 0 else d + .01), (0, 0, s), .16, PLINTH, 'fieldstone', bulge=0, free=True)
    b.soil(lambda p, f, t: (.8 * step(.40, .03, p[:, 1] + .14 * SOFT(p, .6)) * (np.abs(f[:, 1]) < .5), None), 'mud')
    # the gate's posts and its lintel, which ends inside of them
    for x in (door[0] - .13, door[1] + .13):
        b.plank((x, 0, d - .10), (x, door[3] + .30, d - .10), .26, .24, (0, 0, 1), 'wood', 4, .03, 0, .10)
        b.stop((x, 1.6, d - .10), (.14, 1.6, .13))
    b.plank((door[0] + .01, door[3] + .13, d - .09), (door[1] - .01, door[3] + .13, d - .09), .24, .26, UP, 'wood', 5, .03, .05, .10)


def roof(b):
    w, d, h, ridge = b.w, b.d, b.h['high'], b.h['ridge']
    sl = math.hypot(w, ridge - h)
    for s in (-1, 1):                                          # the boards one sees from below run along the ridge, each row a shade of its own
        rows = 15
        g = np.random.default_rng(20 + s)
        for i in range(rows):
            t0, t1 = -.03 + 1.03 * i / rows - .004, -.03 + 1.03 * (i + 1) / rows + .004
            zz = np.linspace(-d, d, 7)
            P = np.array([[(s * w * (1 - t), h + (ridge - h) * t + up, z * 1.02) for z in zz] for t, up in ((t0, .100), (t1, .122))])
            off = g.uniform(0, 2, 2)
            b.grid(P, np.stack([np.repeat(np.array([[0.], [sl / rows]]), 7, 1) + off[0], np.repeat(zz[None], 2, 0) + off[1]], -1), ('dark', 'wood', 'dark', 'grey')[int(g.integers(4))], 0, flip=s < 0)
    for i, z in enumerate(FRAMES):
        inner = 0 < i < 4
        for s in (-1, 1):
            b.plank((s * (w - .14), 0, z), (s * (w - .14), h + .02, z), .28, .26, (0, 0, 1), 'wood', 4, .03, 0, .10)
            b.plank((s * (w + .02), h - .02, z), (s * .05, ridge - .06, z), .20, .24, unit((s * (ridge - h), w, 0)), 'wood', 4, .025, -.03, .10)
            if inner:
                b.stop((s * (w - .14), 1.8, z), (.15, 1.8, .15))
                b.plank((s * (w - .24), h - 1.10, z), (s * (w - 1.15), h - .14, z), .15, .17, UP, 'wood', 3, .02, .05, .1)
                b.plank((s * 3.0, h + .10, z), (s * 2.62, h + (ridge - h) * (1 - 2.62 / w) - .10, z), .17, .16, (1, 0, 0), 'wood', 2, .02, 0, .1)      # two struts that lean in, none in the middle
        if inner:
            b.plank((-w + .02, h - .02, z), (w - .02, h - .02, z), .26, .32, UP, 'wood', 9, .035, .06, .10)
    # no ridge beam under the rafters: from below it would run on past the point where they meet and draw a cross


def floor(b):
    """big flags where one walks, trodden earth and chaff along the walls"""
    w, d = b.w, b.d
    X, Z = np.meshgrid(np.linspace(-w, w, 15), np.linspace(-d, d, 11))
    Y = -.012 + .012 * SOFT(np.stack([X, X * 0, Z], -1), .8)
    b.grid(np.stack([X, Y, Z], -1)[::-1], np.stack([X, Z], -1)[::-1], 'mud', b.group())
    stones(b, -4.55, 5.55, -3.35, d - .02, .74, 'slab', 5, .022, .010, .04, .016, rows=True, uneven=.004, long=1.35)
    b.soil(lambda p, f, t: (.55 * step(.25, .75, SOFT(p, 1.1) + .5 * SOFT(p, .3)) * (f[:, 1] > .7) * (p[:, 1] < .04) * step(3.0, 4.3, np.abs(p[:, 0] - .5)), None), 'mud')
    b.soil(lambda p, f, t: (None, np.where((p[:, 1] < .05) & (f[:, 1] > .8), .10 + .75 * np.clip(SOFT(p, .9) + .35 * SOFT(p, .25), 0, 1) * step(1.4, 4.6, np.abs(p[:, 0] + .1)), 0)), None, 'straw')
    # a rug under the carved camp, walked on for years
    q = Bag(4)
    home.rug(q, (-.62, .004, -.28), 3.0, 2.7, ('brown', 'linen', 'indigo', 'linen', 'brown', 'ochre', 'indigo', 'linen', 'red'), 4, fringe=False)
    q.fine = []
    slim.down(q, ((-9, .02),))
    b.take(q)
    r = np.random.default_rng(3)
    for s in (-1, 1):                                          # its warp ends, knotted by the handful and trodden flat
        for k in range(22):
            a = v3(-.62 + s * 1.49, .012, -.28 - 1.30 + 2.60 * k / 21)
            e = a + v3(s * r.uniform(.07, .11), -.007, r.uniform(-.025, .025))
            b.tube([a, (a + e) / 2 + UP * .004, e], [.006, .011, .014], 5, 'linen', flat=.4)


# ------------------------------------------------------------ the fire
def forge(b):
    fx, fz = FORGE
    hw, hd, top = 1.22, .92, .80                                # half as wide, half as deep, how high its table is
    z0, z1 = -b.d + .02, fz + hd
    # the wall behind it is stone up to the beam, so that no spark gets at the boards
    wall(b, (fx - 1.62, .80, -b.d + .10), (1, 0, 0), 3.24, 2.86, 'fieldstone', cell=.6, bulge=.045, free=True, seed=11)
    for x, n in ((fx - 1.62, (0, 0, 1)), (fx + 1.62, (0, 0, -1))):
        wall(b, (x, .80, -b.d if n[2] > 0 else -b.d + .11), n, .11, 2.86, 'fieldstone', bulge=0, free=True)
    b.plank((fx - 1.70, 3.60, -b.d + .10), (fx + 1.70, 3.60, -b.d + .10), .24, .14, UP, 'slab', 4, .02, ends='slab')
    # a block of field stones with a vault for charcoal in it
    wall(b, (fx - hw, 0, z1), (1, 0, 0), 2 * hw, top - .06, 'fieldstone', [(.62, 1.70, 0, .46)], cell=.36, bulge=.03, seed=8, free=True)
    wall(b, (fx - hw, 0, z0), (0, 0, 1), z1 - z0, top - .06, 'fieldstone', cell=.4, bulge=.03, seed=9, free=True)
    wall(b, (fx + hw, 0, z1), (0, 0, -1), z1 - z0, top - .06, 'fieldstone', cell=.4, bulge=.03, seed=10, free=True)
    a, c = fx - hw + .62, fx - hw + 1.70                        # the vault: dark, and full of charcoal
    for p, q, n in (((a, 0, z1), (a, 0, z1 - .7), 0), ((c, 0, z1 - .7), (c, 0, z1), 0), ((a, 0, z1 - .7), (c, 0, z1 - .7), 0)):
        p, q = v3(*p), v3(*q)
        b.grid(np.array([[p, q], [p + UP * .46, q + UP * .46]]), np.stack(np.meshgrid([0, np.linalg.norm(q - p)], [.46, 0]), -1), 'fieldstone')
    b.grid(np.array([[(a, .46, z1 - .7), (c, .46, z1 - .7)], [(a, .46, z1), (c, .46, z1)]]), np.stack(np.meshgrid([0, c - a], [0, .7]), -1), 'fieldstone', flip=False)
    b.plank((a - .16, .54, z1 - .06), (c + .16, .54, z1 - .06), .20, .17, UP, 'slab', 3, .02, .02, .05, ends='slab')
    lumps(b, ((a + c) / 2, .0, z1 - .34), .44, .24, .26, 34, 4)
    # its table: four worn slabs, uneven, over the edge a hand wide
    for x0, x1, zz0, zz1 in ((fx - hw - .05, fx - .10, fz + .30, z1 + .06), (fx - .085, fx + hw + .06, fz + .30, z1 + .06), (fx - hw - .05, fx - .62, z0, fz + .285), (fx + .62, fx + hw + .05, z0, fz + .285), (fx - .605, fx + .605, z0, fz - .56)):
        r = b.r
        q = np.array([(x0, zz0), (x1, zz0), (x1, zz1), (x0, zz1)]) + r.uniform(-.008, .008, (4, 2))
        b.slab(q, top - .09, top + r.uniform(-.004, .004), 'slab', bev=.022, tilt=r.uniform(-.004, .004, 2))
    # the fire pit: a ring of stones, coals in a hollow, embers on top
    for k in range(11):
        t = TAU * (k + .5) / 11
        m = place((fx + math.cos(t) * .53, top - .05, fz - .03 + math.sin(t) * .50), -t + b.r.uniform(-.2, .2))
        s = Bag(int(b.r.integers(1e6)))
        x, z = b.r.uniform(.075, .10), b.r.uniform(.125, .150)
        s.slab(np.array([(-x, -z), (x, -z * .92), (x * .9, z), (-x, z * .94)]), 0, b.r.uniform(.13, .17), 'fieldstone', bev=.03)
        b.take(s, m)
    b.heap((fx, top - .04, fz - .03), .46, .44, .13, 'coal', 2, 15, 4, .05)
    lumps(b, (fx, top + .055, fz - .03), .34, .33, .05, 26, 7)
    b.mark('embers', (fx, top + .08, fz - .03), 0)
    b.soil(lambda p, f, t: (None, 1.15 * step(.40, .04, np.hypot(p[:, 0] - fx, p[:, 2] - fz + .03) + .16 * SOFT(p, .06)) * ((p[:, 1] > top - .03) & (p[:, 1] < top + .22) & (t == T('coal')))), None, 'horn')      # where they glow through
    b.stop((fx, .40, (z0 + z1) / 2), (hw, .40, (z1 - z0) / 2))
    # the hood: one huge funnel, beaten out of copper, with iron bands. It hangs from the frame and goes out through the roof as the kettle outside
    hood = [(1.26, 1.72), (1.27, 1.80), (1.20, 1.84), (1.02, 2.16), (.72, 2.62), (.47, 3.02), (.36, 3.36), (.33, 3.9), (.33, 7.2)]
    sq = (1., .80)
    dent = lambda A, H: 1 + .012 * np.sin(A * 9 + H * 5) * (H < 3.3) + .010 * np.sin(A * 5 - H * 9)
    b.lathe(hood, 40, (fx, 0, fz - .02), 'copper', .004, .1, squash=sq, shape=dent)
    b.lathe([(r - .03, y) for r, y in hood[:7]], 24, (fx, 0, fz - .02), 'coal', .004, .1, squash=sq, inside=True)
    b.lathe([(1.21, 1.72), (1.26, 1.72)], 40, (fx, 0, fz - .02), 'iron', .0, .1, squash=sq, inside=True)
    for r, y in ((1.275, 1.75), (.735, 2.62), (.375, 3.36)):
        b.lathe([(r - .02, y - .035), (r + .012, y - .032), (r + .010, y + .032), (r - .03, y + .036)], 40, (fx, 0, fz - .02), 'iron', .0, .1, squash=sq)
    b.lathe([(.36, 4.30), (.375, 4.33), (.375, 4.42), (.35, 4.45)], 20, (fx, 0, fz - .02), 'iron', .0, .1, squash=sq)
    for k in range(24):                                        # rivets along the rim
        t = .13 + TAU * k / 24
        if math.sin(t) > -.75:
            o = v3(math.cos(t) * 1.262, 0, math.sin(t) * 1.262 * sq[1])
            b.lathe([(.017, 0), (.014, .009), (.001, .013)], 8, v3(fx, 1.755, fz - .02) + o * 1.012, 'iron', 0, axis=unit(o))
    for x in (-.86, .86):                                      # two chains carry its front
        W.chain(b, (fx + x, 2.32, fz + .46), (fx + x * .92, 3.50, -2.72), size=.030, n=13)
    # on its table: what is being made warm
    M.kettle(b, (fx + .92, top + .004, fz + .40), .145, 201, -2.2, 'iron')
    M.cauldron(b, (fx - .90, top + .004, fz + .38), .19, 202, .5, 'iron')
    M.poker(b, M.stuck((fx + .10, top + .115, fz + .12), (fx + .42, top + .165, fz + .92), UP), .86, 203)      # an iron that lies in the coals
    # tongs, a poker and a shovel hang along the front edge from a rail
    b.tube([(fx - 1.18, .66, z1 + .075), (fx - .92, .664, z1 + .078), (fx - .66, .66, z1 + .075)], .009, 10, 'iron')
    for x in (-1.15, -.69):
        b.tube([(fx + x, .66, z1 - .02), (fx + x, .66, z1 + .075)], .008, 8, 'iron')
    M.tongs(b, M.hang((fx - 1.08, .655, z1 + .080), B, .02), .50, 204), M.shovel(b, M.hang((fx - .92, .655, z1 + .080), B, -.02), .54, 205), M.tongs(b, M.hang((fx - .78, .655, z1 + .080), B), .44, 206)


def T(name):
    from tiles import NAMES
    return NAMES.index(name)


def lumps(b, at, rx, rz, high, many, seed=0, tile='coal', size=(.05, .10)):
    """charcoal: broken pieces, four- and five-sided"""
    r = np.random.default_rng(seed)
    for k in range(many):
        q = math.sqrt((k + .5) / many)
        t = k * 2.4 + r.uniform(-.4, .4)
        s = r.uniform(*size)
        p = v3(at[0] + math.cos(t) * q * rx, at[1] + high * (1 - q ** 2) * r.uniform(.6, 1.) + s * .3, at[2] + math.sin(t) * q * rz)
        d = unit(r.normal(size=3) * [1, .4, 1])
        b.tube([p - d * s, p + d * s], [s * r.uniform(.42, .6), s * r.uniform(.35, .55)], int(r.integers(4, 6)), tile, smooth=False)


def bellows(b):
    """as long as a cook, lying on a trestle with its nose in the fire. What breathes is a piece of its own: `Bellows` and `Pedal`"""
    fx, fz = FORGE
    x0, y, z = fx - 1.30, 1.02, fz + .02                        # its nose at the hearth's left edge
    for x, h in ((x0 - .32, .84), (x0 - 1.12, .84)):
        for s in (-1, 1):
            b.plank((x, h, z + s * .20), (x, 0, z + s * .34), .11, .09, (1, 0, 0), 'wood', 2, .012)
        b.plank((x, h + .02, z - .34), (x, h + .02, z + .34), .12, .08, UP, 'wood', 1, .012)
    b.stop((x0 - .74, .60, z), (.72, .60, .42))
    out = belly()
    b.slab(np.stack([x0 - .30 - out[:, 0], z + out[:, 1]], 1), y - .13, y - .085, 'warm', bev=.008, bottom=True)
    b.tube([(x0 - .30, y - .06, z), (x0 - .06, y - .06, z), (x0 + .14, y - .055, z), (x0 + .52, y - .09, z)], [.105, .075, .052, .040], 18, 'iron')
    b.lathe([(.078, -.03), (.090, -.022), (.090, .022), (.078, .03)], 18, (x0 - .10, y - .06, z), 'copper', 0, axis=(1, 0, 0))
    b.mark('bellows', (x0 - .30, y - .085, z), 180)
    # the board one steps on lies across the way to the hearth, two ropes go up from it to the bellows' tail
    b.mark('pedal', (x0 - 1.62, .02, z + .30), 0)
    b.plank((x0 - 1.86, .018, z + .36), (x0 - 1.38, .018, z + .36), .07, .036, UP, 'wood', 1, .006)


def belly():
    """the outline of the bellows, from the nose to the tail"""
    e = U.smooth([(.22, .20), (.52, .335), (.82, .36), (1.02, .25), (1.10, .0), (1.02, -.25), (.82, -.36), (.52, -.335), (.22, -.20)], 4, False)
    return np.concatenate([[(0., .07)], e, [(.22, -.20)] if np.linalg.norm(e[-1] - [.22, -.20]) > .01 else np.zeros((0, 2)), [(0., -.07)]])


def bellows_part():
    """the upper board and the leather. Zero is the lower board's nose, +x to the tail, it opens upwards: the game squeezes it by its height"""
    s = Bag(3)
    out = belly()
    long = out[:, 0].max()
    rise = .52
    q = np.concatenate([out, out[:1]])
    P, V = [], []
    folds = 9
    for k in range(folds):
        t = k / (folds - 1)
        f = 1.0 if k % 2 == 0 else .88
        P.append(np.stack([q[:, 0], .0 + t * (.05 + rise * q[:, 0] / long), q[:, 1] * f], 1))
        V.append(t)
    per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    s.grid(np.array(P), np.stack(np.meshgrid(per, np.array(V) * .8), -1), 'leather', 0, flip=False)
    tilt = math.atan2(rise, long)
    m = place((0, .05, 0), 0, 0, tilt)
    t = Bag(4)
    o = out * [1.0, 1.05]
    t.slab(np.stack([o[:, 0] * (long / math.cos(tilt)) / long, o[:, 1]], 1), 0, .045, 'warm', bev=.010, bottom=True)
    t.plank((.95, .075, 0), (1.42, .10, 0), .13, .07, UP, 'wood', 2, .015)
    t.plank((.50, .07, -.25), (.50, .07, .25), .10, .05, UP, 'wood', 1, .010)
    for k, (x, z) in enumerate(o[1:-1:2] * [.96, .90]):
        t.lathe([(.011, 0), (.009, .006), (.001, .009)], 8, (x * 1.09, .045, z), 'copper', 0)
    s.take(t, m)
    return s


def pedal_part(up=1.02 - .085):
    """what one steps on: a board on a round stick, its front end up. Zero is where it turns, +z towards who steps on it"""
    s = Bag(5)
    s.plank((0, .055, -.20), (0, .055, 1.02), .34, .045, UP, 'warm', 3, .008, .0, .05, nick=.15)
    s.plank((-.19, .085, .30), (.19, .085, .30), .05, .03, UP, 'iron', ends='iron')
    s.plank((-.19, .085, .92), (.19, .085, .92), .05, .03, UP, 'iron', ends='iron')
    s.lathe([(.035, -.24), (.035, .24)], 14, (0, .02, 0), 'wood', 0, axis=(1, 0, 0))
    return s


def hung_pan(b, x, y, z, n, r, seed, t, sp=0., front='inside'):
    M.pan(b, M.hang((x, y, z), n, sp), r, seed, t, long=1.05, front=front)


def pool(b, seed):
    """another bag for one group of things, with luck of its own"""
    return np.random.default_rng(seed)


# ------------------------------------------------------------ the stations on their ropes
def stations(b):
    h = b.h['high']
    beam = h - .16
    hang = {'manqal': ((-5.45, .62, 1.3), (.98, .42), 90), 'mortar': ((-5.45, .56, -1.3), (.78, .62), 90), 'flour_table': ((-5.45, .60, -3.82), (.92, .46), 90)}
    for i, (id_, (p, half, turn)) in enumerate(hang.items()):
        p = v3(*p)
        t = math.radians(turn)
        m = place((p[0], 0, p[2]), t)
        s = Bag(400 + i)
        g = s.r
        for k in range(2):
            z = (k * 2 - 1) * half[1] * .62
            lath(s, [(-half[0], .05, z), (0, .052, z), (half[0], .05, z)], .10, .10, UP, 'wood', .012, g)
        n = max(3, int(round(half[0] * 2 / .22)))
        for k in range(n):
            x = -half[0] + (k + .5) * 2 * half[0] / n
            lath(s, [(x, .115, -half[1] - g.uniform(-.02, .03)), (x, .115, half[1] + g.uniform(-.02, .03))], 2 * half[0] / n - .010, .030, UP, ('wood', 'grey', 'warm')[k % 3], .006, g)
            for z in (-.62, .62):
                M.rivet(s, (x + g.uniform(-.03, .03), .130, z * half[1]), UP, .007, 'iron')
        field.hay(s, (0, .128, 0), half[0] * .88, half[1] * .86, .075, 10 + i, 260)
        q = v3(half[0] + .02, 0, half[1] + .10)                 # the tag hangs on a stick beside it, at the hand's height
        s.slab(np.array([(math.cos(a) * .12 * (1 + .12 * math.sin(3 * a + i)), math.sin(a) * .11) for a in np.linspace(0, TAU, 10)[:-1]]) + [q[0], q[2]], 0, .075, 'fieldstone', bev=.022)
        field.stick(s, [q + UP * .04, q + v3(.012, .55, .004), q + v3(.03, 1.12, 0)], [.026, .022, .020], 12, 'wood')
        s.tube(s.bend([q + v3(.03, 1.065, .012), q + v3(.03, 1.070, .055), q + v3(.03, 1.082, .078), q + v3(.03, 1.10, .084)], 3), .005, 7, 'iron')
        b.take(s, m)
        b.stop((p[0], .07, p[2]), (half[0], .07, half[1]), t)
        b.stop((p[0], .9, p[2]), (half[0] * .92, .8, half[1] * .92), t)
        b.mark('rope_' + id_, p, turn)
        b.mark('tag_' + id_, m[:3, :3] @ (q + v3(.03, 1.075, .078)) + m[:3, 3], turn)
        b.mark('price_' + id_, m[:3, :3] @ v3(half[0] * .3, .20, half[1] + .02) + m[:3, 3], turn)
        b.mark('beam_' + id_, v3(p[0], beam - .02, p[2]), turn)
    # poles along the bays for the ropes, their ends lie on the beams
    for z0, z1 in ((-5.0, -2.66), (-2.54, -.06), (.06, 2.54), (2.66, 5.0)):
        for x, dy in ((-5.80, 0.), (-5.10, .02)):
            b.tube([(x, beam + .06 + dy, z0), (x + .01, beam + .03 + dy, (z0 + z1) / 2), (x, beam + .06 + dy, z1)], [.060, .055, .062], 10, 'bark')
    # the small ones stand on boards that swing, in the bay beside the gate
    for i, (id_, x, z, y, half) in enumerate((('tea', -5.55, 4.34, .94, (.28, .46)), ('pan', -5.55, 3.22, .92, (.28, .42)))):
        g = np.random.default_rng(60 + i)
        for k in range(3):
            xx = x + (k - 1) * half[0] * 2 / 3
            lath(b, [(xx, y, z - half[1] + g.uniform(-.008, .008)), (xx, y - .003, z), (xx, y, z + half[1] + g.uniform(-.008, .008))], half[0] * 2 / 3 - .005, .040, UP, 'warm', .007, g)
        for s in (-1, 1):
            zz = z + s * half[1] * .84
            field.stick(b, [(x - half[0] * 1.10, y - .040, zz), (x, y - .043, zz), (x + half[0] * 1.10, y - .040, zz)], [.018, .019, .017], 12, 'wood')
            for q in (-1, 1):
                low = v3(x + q * half[0] * 1.03, y - .040, zz)
                b.tube([low + UP * .02, v3(x + q * .22, beam + .05, z + s * half[1] * .6)], .0085, 8, 'rope')
                a = np.linspace(0, TAU, 13)[:-1]
                for e in (-.008, .008):
                    b.ring(low + np.stack([0 * a + q * e, np.sin(a) * .025, np.cos(a) * .025], 1), .0085, 6, 'rope')
        b.mark('rope_' + id_, (x, y + .025, z), 90)
        b.mark('tag_' + id_, (x + half[0] + .012, y - .07, z + .02), 90)
        b.mark('price_' + id_, (x + half[0] + .01, y - .07, z - .25), 90)
        b.stop((x, y, z), (half[0], .10, half[1]))
    # along the wall behind them: what goes with each
    x = -b.w + .10
    lath(b, [(x - .02, 2.40, 2.80), (x - .02, 2.405, 3.8), (x - .02, 2.40, 4.88)], .11, .05, L, 'wood', .008)
    for k, (z, r, t, sp) in enumerate(((4.60, .19, 'iron', .05), (4.12, .15, 'copper', 0), (3.70, .12, 'iron', -.05), (3.32, .17, 'copper', 0), (2.94, .11, 'copper', .06))):
        hung_pan(b, x + .005, 2.42, z, L, r, 3 + 2 * k, t, sp)
    for k, z in enumerate((2.30, 2.21, 2.12, 2.03, 1.94, 1.85)):                      # skewers in a row, long and short
        M.skewer(b, M.hang((x - .045, 2.42, z), L, .015 * (-1) ** k), (.86, .80, .74, .84, .66, .78)[k], k)
    M.tongs(b, M.hang((x - .045, 2.42, 1.62), L, .02), .52, 3)
    M.poker(b, M.hang((x - .045, 2.42, 1.36), L), .74, 2), M.shovel(b, M.hang((x - .045, 2.42, 1.10), L, -.02), .60, 2)
    fan(b, (x - .045, 2.36, .70), 1), fan(b, (x - .045, 2.40, .36), 2)
    for k, (z, r) in enumerate(((-.46, .16), (-.90, .21), (-1.40, .17), (-1.80, .13))):         # sieves over the mortar
        M.sieve(b, M.hang((x + .005, 2.58, z), L, .05 * (-1) ** k), r, k)
    lath(b, [(x - .02, 2.56, -2.24), (x - .02, 2.565, -1.2), (x - .02, 2.56, -.32)], .11, .05, L, 'wood', .008)
    for k, (z, r, sp) in enumerate(((-.56, .10, 0), (-1.02, .13, .1), (-1.50, .09, -.05), (-1.90, .11, 0))):
        M.mould(b, M.hang((x - .045, 1.92 - .06 * (k % 2), z), L, sp), r, k + 3, ('copper', 'copper', 'iron', 'copper')[k])
    peel(b, (x + .17, PLINTH + .05, -3.02), (x + .02, 2.52, -3.06), .32, 1), peel(b, (x + .19, PLINTH + .05, -3.44), (x + .02, 2.74, -3.40), .38, 2)
    board(b, (x + .13, PLINTH + .045, -3.90), .30, .62, 'warm', 3), board(b, (x + .16, PLINTH + .045, -4.24), .24, .50, 'grey', 4)
    for k in range(4):                                         # rolling pins, each with the grips of its own maker
        z, r = -4.52 - .10 * k, (.030, .026, .033, .024)[k]
        m = M.frame((x + .13, PLINTH + .045, z), v3(0, 0, -1), unit(v3(-.17, 1, 0)), unit(v3(1, .17, 0)))
        s = Bag(80 + k)
        s.lathe([(.001, 0), (.010, .001), (.015, .014), (.015, .055), (.010, .075), (r * .92, .085), (r, .095), (r, .40), (r * .92, .41), (.010, .42), (.015, .44), (.015, .48), (.010, .494), (.001, .495)], 16, (0, 0, 0), ('warm', 'wood', 'end', 'grey')[k], .01)
        b.take(s, m)


def fan(b, at, seed=0):
    """a straw fan for the coals: a plaited round on a split stick"""
    at = np.asarray(at, float)
    s = Bag(seed + 40)
    r = .155
    t = np.linspace(0, TAU, 27)
    rows = np.linspace(.02, 1, 6)
    P = np.array([[(math.cos(a) * r * q, -.44 + math.sin(a) * r * q * .94, .012 + .012 * (1 - q * q) + .003 * math.sin(3 * a)) for a in t] for q in rows])
    U_ = np.stack([P[..., 0], P[..., 1]], -1) * 1.5
    g = s.group()
    s.grid(P, U_, 'weave', g, flip=True), s.grid(P - [0, 0, .008], U_, 'weave', g, flip=False)
    C.plait(s, P[-1][:-1] - [0, 0, .004], .009)
    field.stick(s, [(0, -.010, .004), (.003, -.2, .004), (0, -.52, .020)], [.010, .011, .007], 12, 'warm')
    a = np.linspace(0, TAU, 11)[:-1]
    s.ring(np.stack([np.cos(a) * .016, .004 + np.sin(a) * .020, 0 * a + .004], 1), .003, 6, 'rope')
    M._put(b, s, M.hang(at, L))


def peel(b, foot, top, wide, seed):
    """the baker's long shovel, its blade up, sawn from one board, thin at its edge"""
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    long = np.linalg.norm(top - foot)
    up = unit(top - foot)
    n = unit(np.cross(up, v3(0, 0, 1)))
    n = n if n[0] > 0 else -n
    m = M.frame(foot, np.cross(up, n), up, n)
    s = Bag(seed + 90)
    y0 = long - wide * 1.45
    w = wide / 2
    e = U.smooth([(-.018, y0 - .05), (-w * .55, y0 + .03), (-w * .96, y0 + .12), (-w, y0 + wide * .8), (-w * .96, long - .05), (-w * .7, long), (0, long + .008), (w * .7, long), (w * .96, long - .05), (w, y0 + wide * .8), (w * .96, y0 + .12), (w * .55, y0 + .03), (.018, y0 - .05)], 4)
    U.cut(s, e, .016, place((0, 0, .012)), 'end', .006)
    field.stick(s, [(0, .004, .012), (.006, long * .4, .014), (0, y0 + .10, .014)], [.017, .015, .013], 12, 'warm')
    b.take(s, m)


def board(b, foot, wide, long, tile, seed):
    """a cutting board with a neck and a hole to hang it by, leaning on the wall"""
    w = wide / 2
    e = U.smooth([(-w * .8, 0), (-w, .03), (-w, long * .70), (-w * .82, long * .79), (-.035, long * .83), (-.028, long * .92), (-.022, long * .985), (0, long), (.022, long * .985), (.028, long * .92), (.035, long * .83), (w * .82, long * .79), (w, long * .70), (w, .03), (w * .8, 0)], 4)
    a = np.linspace(0, TAU, 11)[:-1]
    s = Bag(seed + 90)
    U.cut(s, e, .024, place((0, 0, 0)), tile, .006, [np.stack([np.cos(a) * .009, long * .94 + np.sin(a) * .009], 1)])
    s.soil(lambda p, f, t: (.5 * step(.6, .1, np.abs(p[:, 1] / long - .4)) * (np.abs(f[:, 2]) > .7), None), 'end')      # where the knives went
    up = unit(v3(-.16, 1, 0))
    b.take(s, M.frame(foot, v3(0, 0, -1), up, np.cross(v3(0, 0, -1), up)))


# ------------------------------------------------------------ where one buys
def counter(b):
    """one tree, sawn lengthwise: a slab as thick as a hand with its bark still on the customer's side, on two crates of beams"""
    cx, z0, z1, top = 3.88, -.72, 3.42, .95
    r = np.random.default_rng(6)
    n = 26
    zz = np.linspace(z0, z1, n)
    left = cx - .36 - .035 * np.sin(zz * 2.1 + .6) - .02 * np.sin(zz * 5.3)
    right = cx + .33 + .012 * np.sin(zz * 1.7)
    b.stop((cx, .475, (z0 + z1) / 2), (.34, .475, (z1 - z0) / 2))
    U_ = lambda x, z: np.stack([x - cx, z], -1)
    line = lambda x, y: np.stack([x, np.full(n, y), zz], 1)
    e = .012                                                     # its edges are worn round
    P = np.stack([line(left + e, top), line((left + right) / 2, top), line(right - e, top)], 1)
    g = b.group()
    b.grid(P[::-1], U_(P[..., 0], P[..., 2])[::-1], 'warm', g)
    P = np.stack([line(right - e, top), line(right - e * .3, top - e * .3), line(right, top - e), line(right, top - .11)], 1)
    b.grid(P[::-1], np.stack(np.meshgrid([0, .012, .024, .12], zz), -1)[::-1], 'warm', b.group())
    P = np.stack([line(left + e, top), line(left - .006, top - .012), line(left - .026, top - .035), line(left - .032, top - .060), line(left - .020, top - .092), line(left + .004, top - .11)], 1)
    P[1:-1, 1:5, 0] += r.uniform(-.006, .006, (n - 2, 4))        # its bark, never even
    b.grid(P, np.stack(np.meshgrid([0, .02, .05, .08, .11, .14], zz), -1), 'bark', b.group())
    for k, f in ((0, False), (-1, True)):
        q = np.array([[(left[k], top - .11, zz[k]), (right[k], top - .11, zz[k])], [(left[k] + e, top, zz[k]), (right[k] - e, top, zz[k])]])
        b.grid(q, np.stack(np.meshgrid([0, .68], [.11, 0]), -1), 'end', flip=not f)
    P = np.stack([line(left, top - .11), line(right, top - .11)], 1)
    b.grid(P, U_(P[..., 0], P[..., 2]), 'dark')
    # below: painted boards on the customer's side, open shelves on the other
    z = z0 + .16
    k = 0
    while z < z1 - .16:
        ww = min(r.uniform(.17, .27), z1 - .16 - z)
        if z1 - .16 - z - ww < .10:
            ww = z1 - .16 - z
        b.plank((cx - .245 + .006 * (k % 2), .07, z + ww / 2), (cx - .245 + .006 * (k % 2), top - .11, z + ww / 2), ww - .006, .03, R, 'green', 1, .005, 0, .03)
        for y in (.17, top - .19):
            M.rivet(b, (cx - .262 + .006 * (k % 2), y, z + ww / 2 + r.uniform(-.03, .03)), R, .007, 'iron')
        z += ww
        k += 1
    lath(b, [(cx - .27, .07, z0 + .12), (cx - .272, .07, 1.3), (cx - .27, .07, z1 - .12)], .14, .06, R, 'wood', .012)
    for z in (z0 + .10, .58, 2.10, z1 - .10):
        lath(b, [(cx + .03, 0, z), (cx + .03, top - .10, z)], .50, .06, (0, 0, 1), 'wood', .008)
    for y in (.42, .06):
        lath(b, [(cx + .04, y, z0 + .12), (cx + .04, y - .002, 1.3), (cx + .04, y, z1 - .12)], .46, .035, UP, 'wood', .006)
    # what the keeper reaches for while they talk: one bay for wrapping, one for the hot, one for what goes with it
    cloth.pile(b, (cx + .06, .438, -.36), .32, .26, ('indigo', 'sack', 'wool'), math.pi / 2, 3)
    cloth.roll(b, (cx + .08, .495, .02), .36, .050, 'linen', .1, 4)
    coil(b, (cx + .06, .438, .36), .13, .010, 2)
    C.basket(b, (cx + .06, .078, -.30), .17, .20, handle=None), cloth.heap(b, (cx + .06, .12, -.30), .14, 'red', 6, cell=.055)
    C.crate(b, (cx + .06, .078, .24), (.17, .20, .22), seed=4, straw=.12)
    for k in range(3):
        M.ladle(b, M.stuck((cx + .02 + .05 * k, .16, .16 + .07 * k), (cx + .06 + .05 * k, .44, .10 + .10 * k), v3(1, 0, 0)), .040, .30, 20 + k, ('copper', 'iron', 'copper')[k])
    M.pot(b, (cx + .06, .438, .88), .16, .19, 21, 1.6, 'copper'), M.stewpan(b, (cx + .02, .438, 1.50), .12, .11, 23, 1.7)
    M.cauldron(b, (cx + .07, .078, .96), .185, 24, .3, 'iron'), M.basin(b, M.lie((cx + .06, .078, 1.62), .4), .20, 25)
    M.keg(b, (cx + .06, .438, 2.46), .10, .30, 5, math.pi / 2)
    C.crock(b, (cx + .04, .438, 2.88), .085, .13, 'iron', None, seed=8), M.peg_nails(b, (cx + .04, .438 + .115, 2.88), 5, 12, .05)
    C.jug(b, (cx + .08, .438, 3.12), .085, .24, 'cork', seed=9)
    C.crock(b, (cx + .06, .078, 2.42), .16, .27, None, 'cloth', seed=27), M.pot(b, (cx + .06, .078, 2.98), .165, .21, 28, 1.4, 'copper')
    seesaw(b, (cx - .07, 0, 1.4), -math.pi / 2, top)
    b.mark('counter', (cx, top, 1.4), -90), b.mark('slate', (cx - .02, top, 2.36), -90), b.mark('bell', (cx - .10, top, 2.06), -90)
    # a cloth over its far end, and the small things that sell themselves
    cloth.over_edge(b, (float(np.interp(-.24, zz, left)) - .042, top, -.24), .46, .82, 'indigo', -math.pi / 2, 7, .66, .70, ((.05, .07, 'linen'), (.085, .095, 'linen')), askew=.05, wrinkled=.004)
    y = top + .012
    M.dallah(b, (cx + .06, y, -.40), .078, 1, 2.6, 'copper'), M.dallah(b, (cx - .13, y, -.20), .060, 2, 2.9, 'copper')
    for k, (dx, dz) in enumerate(((.15, -.16), (.05, -.13), (.13, -.06))):
        C.cup(b, (cx + dx, y, dz), .030, .048, 'green' if k != 1 else 'honey', k, handle=False)
    M.kettle(b, (cx + .08, top, .42), .118, 4, 2.7, 'copper', 0.)
    for k in range(5):                                         # little pans by size, one in the other, by the street's end
        M.pan(b, M.lie((cx + .06, top + .002 + .0125 * k, 3.02), 2.7 + .16 * k), .118 - .014 * k, 41 + k, 'copper' if k % 2 == 0 else 'iron', long=1.2)


def copper_wall(b):
    """behind the seller: two bays of dark green boards full of copper, one with rails, one with nails; below them a long bench with shelves"""
    x = b.w - .04
    r = np.random.default_rng(31)
    bays = ((.17, 2.43), (2.77, 4.93))
    for k, (za, zc) in enumerate(bays):
        painted(b, x - .015, za, zc, PLINTH + .04, (3.30, 3.12)[k], R, 40 + k)
        lath(b, [(x - .02, (3.32, 3.14)[k], za), (x - .02, (3.32, 3.14)[k], zc)], .10, .08, R, 'wood', .012)
    n = R
    y1, y2 = (2.98, 2.78), (2.02, 1.86)
    big = (((.235, 'copper', .0), (.195, 'iron', .04), (.225, 'copper', -.03), (.160, 'copper', .0)), ((.150, 'copper', .04), (.210, 'copper', .0), (.175, 'iron', -.04), (.240, 'copper', .0)))
    small = (('ladle', .060, .40), ('skimmer', .075, .46), ('turner', .055, .42), ('ladle', .045, .34), ('fork', .032, .44), ('skimmer', .060, .38), ('ladle', .070, .43)), \
            (('skimmer', .070, .42), ('ladle', .050, .36), ('ladle', .065, .44), ('fork', .030, .40), ('turner', .050, .38), ('ladle', .038, .30))
    for k, (za, zc) in enumerate(bays):
        for y in (y1[k], y2[k]) if k == 0 else ():               # the second bay has nails: rails on both sides of the post read as a cross through the hatch
            lath(b, [(x - .035, y, za + .02), (x - .035, y - .004, (za + zc) / 2), (x - .035, y, zc - .02)], .085, .05, n, 'wood', .008)
        s = x - (.060 if k == 0 else .026)
        free = (zc - za - .12 - 2 * sum(q[0] for q in big[k])) / (len(big[k]) - 1)
        z = za + .06
        for i, (rr, t, sp) in enumerate(big[k]):
            hung_pan(b, s, y1[k] + .01, z + rr, n, rr, 11 + 2 * i + 9 * k, t, sp, 'bottom' if (k, i) in ((0, 3), (1, 1)) else 'inside')
            z += 2 * rr + free
        z = za + .16
        for i, (kind, rr, long) in enumerate(small[k]):
            getattr(M, kind)(b, M.hang((s, y2[k] + .01, z), n, r.uniform(-.04, .04)), rr, long, i + 7 * k + 1, 'copper' if kind in ('ladle', 'skimmer') and i % 4 != 3 else 'iron') if kind != 'fork' else M.fork(b, M.hang((s, y2[k] + .01, z), n), rr, long, i)
            z += (zc - za - .32) / (len(small[k]) - 1)
    # the bench below: a board as deep as an arm on the stones, shelves with what is heavy
    lath(b, [(x - .32, .90, -.02), (x - .322, .899, 2.4), (x - .32, .90, 4.96)], .58, .06, UP, 'warm', .010)
    b.stop((x - .32, .465, 2.47), (.30, .465, 2.50))
    for z in (.02, 1.24, 2.60, 3.76, 4.92):
        lath(b, [(x - .32, 0, z), (x - .32, .88, z)], .54, .06, (0, 0, 1), 'wood', .008)
    for za, zc, y in ((.06, 1.20, .40), (1.28, 2.56, .46), (2.64, 3.72, .40), (3.80, 4.88, .46)):
        for yy in (y, .06):
            lath(b, [(x - .31, yy, za), (x - .31, yy - .003, (za + zc) / 2), (x - .31, yy, zc)], .50, .035, UP, 'wood', .005)
    y = .93
    M.pot(b, (x - .29, y, .30), .19, .24, 51, 1.6, 'copper'), M.kettle(b, (x - .27, y, .80), .15, 52, 3.3, 'copper'), M.dallah(b, (x - .25, y, 1.18), .085, 53, 2.8), M.ewer(b, (x - .33, y, 1.42), .075, 54, 3.0)
    M.pot(b, (x - .27, y, 1.80), .15, .19, 55, 1.5, 'iron', 'ajar'), M.kettle(b, (x - .29, y, 2.34), .185, 56, 2.5, 'copper')
    M.pot(b, (x - .29, y, 2.94), .21, .25, 57, 1.7, 'copper', 'ajar'), M.stewpan(b, (x - .29, y, 3.42), .11, .10, 59, 3.4), M.kettle(b, (x - .27, y, 3.88), .13, 61, 3.7, 'iron')
    M.dallah(b, (x - .24, y, 4.30), .095, 63, 2.5), M.dallah(b, (x - .36, y, 4.50), .070, 64, 2.9)
    # below, each bay its own: basins one in the other, moulds, lids on edge, what is too big for a table
    for k, rr in enumerate((.21, .185)):
        M.basin(b, M.lie((x - .32, .418 + .036 * k, .36), .5 + .7 * k), rr, 70 + k)
    for k, (z, dx, rr) in enumerate(((.72, 0, .085), (.92, .05, .10), (1.08, -.08, .07))):
        M.mould(b, M.lie((x - .32 + dx, .418, z), k), rr, 74 + k, ('copper', 'copper', 'iron')[k])
    M.cauldron(b, (x - .32, .078, .60), .23, 77, .4, 'iron')
    for k in range(6):                                         # lids by size, standing in a rack
        rr = .165 - .016 * k
        z = 1.40 + .085 * k
        M.lid(b, M.lean((x - .32, .478, z), (x - .32, .478 + rr * 2, z - .055), (0, 0, 1)), rr, 80 + k, 'iron' if k in (2, 4) else 'copper')
    for zz in np.arange(1.36, 1.95, .085):
        field.stick(b, [(x - .32, .470, zz + .012), (x - .32, .560, zz + .010)], [.009, .007], 10, 'warm')
    M.stewpan(b, (x - .30, .478, 2.22), .12, .11, 87, 2.9)
    C.crate(b, (x - .32, .078, 1.66), (.24, .20, .20), seed=11, straw=.10), M.basin(b, M.lie((x - .32, .078, 2.22), .2), .22, 88)
    M.pot(b, (x - .32, .418, 3.16), .19, .22, 90, 1.5, 'iron')
    M.cauldron(b, (x - .32, .078, 3.16), .215, 92, .7, 'copper')
    M.pot(b, (x - .32, .478, 4.10), .16, .18, 93, 1.6, 'copper', 'ajar'), M.ewer(b, (x - .30, .478, 4.58), .09, 94, 2.7)
    C.crock(b, (x - .32, .078, 4.10), .17, .28, None, 'lid', seed=96), C.basket(b, (x - .32, .078, 4.56), .17, .20, handle=None)


def corner_of_the_smith(b):
    """between counter and hearth: the stump the keeper works at, the bench, coal, water to quench"""
    kx, kz, _ = b.h['keeper']
    ax, az = kx + .07, kz - .92
    stump(b, (ax, 0, az), .245, .70, 1)
    b.lathe([(.105, 0), (.107, .012), (.10, .030), (.060, .055), (.050, .085), (.055, .11), (.088, .145), (.097, .165), (.090, .185), (.060, .200), (.001, .205)], 20, (ax, .70, az), 'iron', .004)
    b.drum((ax, .45, az), .26, .45)
    b.mark('work', (ax, .905, az), -90), b.mark('tool', (ax - .02, .705, az + .16), -90)
    # the real anvil on its block, with a strap of iron
    ax, az = 4.45, -2.35
    stump(b, (ax, 0, az), .285, .56, 2)
    b.lathe([(.284, .395), (.296, .398), (.297, .452), (.284, .455)], 26, (ax, 0, az), 'iron', .0)
    M.anvil(b, (ax, .555, az), .5, 1.15, 3)
    M.hammer(b, M.lie((ax - .05, .555 + .2368 * 1.15, az + .03), 2.3), 'smith', .34, .050, 4)
    b.drum((ax, .42, az), .31, .42)
    # quenching trough: half a tree, hollowed out, water in it
    tx, tz = 4.55, -3.72
    q = Bag(8)
    a = np.linspace(math.pi, TAU, 15)
    zz = np.linspace(-.62, .62, 7)
    wob = lambda z: 1 + .02 * np.sin(z * 7 + 1)
    out = lambda z, s=1., up=0.: np.stack([np.cos(a) * .27 * s * wob(z), .31 + np.sin(a) * .27 * s + up, 0 * a + z], 1)
    P = np.array([out(z) for z in zz])
    q.grid(P, np.stack(np.meshgrid(a * .27, zz), -1), 'bark', q.group(), flip=True)
    G = np.array([out(z, .82, .012) for z in np.linspace(-.54, .54, 7)])
    q.grid(G, np.stack(np.meshgrid(a * .22, zz), -1), 'wood', q.group(), flip=False)
    for z, f in ((-.62, True), (.62, False)):                    # its ends, sawn; and the thick wood one sees from above
        i = np.array([(0, k, k + 1) for k in range(1, len(a) - 1)])
        c = out(z)
        q.tris(c[i if not f else i[:, ::-1]], c[:, :2][i if not f else i[:, ::-1]], 'end')
        c = out(math.copysign(.54, z), .82, .012)
        q.tris(c[i[:, ::-1] if not f else i], c[:, :2][i[:, ::-1] if not f else i], 'end')
        e = np.array([out(z)[[0, -1]], out(math.copysign(.54, z), .82, .012)[[0, -1]]])
        q.grid(e, np.stack(np.meshgrid([0, .5], [0, .08]), -1), 'end', flip=not f)
    for s, j in ((-1, 0), (1, -1)):
        e = np.array([[out(z)[j], out(z * .54 / .62, .82, .012)[j]] for z in zz])
        q.grid(e, np.stack(np.meshgrid([0, .05], zz), -1), 'end', flip=s > 0)
    q.grid(np.array([[(-.215, .265, .54), (.215, .265, .54)], [(-.215, .265, -.54), (.215, .265, -.54)]]), np.stack(np.meshgrid([0, .44], [0, 1.08]), -1), 'iron')
    for z in (-.40, .40):                                        # it lies in two hewn blocks
        lath(q, [(-.30, .035, z), (.30, .035, z)], .12, .07, UP, 'wood', .012)
        for s in (-1, 1):
            lath(q, [(s * .235, .06, z), (s * .285, .20, z)], .11, .07, (s, 0, 0), 'wood', .010)
    b.take(q, place((tx, 0, tz), .10))
    b.stop((tx, .18, tz), (.28, .18, .64), .10)
    M.tongs(b, M.stuck((tx - .05, .13, tz + .10), (tx + .24, .62, tz + .24), (0, 0, 1)), .50, 5)
    # coal in the corner behind boards
    x0, z1 = 5.42, -3.55
    for k, y in enumerate((.11, .33)):
        lath(b, [(x0, y, -b.d + .14), (x0 - .004, y, -4.4), (x0, y, z1)], .215, .05, R, 'wood', .008)
        lath(b, [(x0 + .02, y - .01, z1), (6.1, y - .01, z1 + .004), (b.w - .14, y - .01, z1)], .215, .05, B, 'wood', .008)
    lath(b, [(x0, 0, z1), (x0 - .004, .62, z1)], .10, .10, R, 'wood', .014)
    X, Z = np.meshgrid(np.linspace(x0 + .02, b.w - .12, 12), np.linspace(-b.d + .12, z1 - .02, 12))
    f = (X - x0) / (b.w - x0) * .55 + (z1 - Z) / (z1 + b.d) * .55
    Y = .26 + .62 * f + .10 * SOFT(np.stack([X, X * 0, Z], -1), .2) + .04 * SOFT(np.stack([X, X * 0, Z], -1), .07)
    b.grid(np.stack([X, Y, Z], -1)[::-1], np.stack([X, Z], -1)[::-1], 'coal', 0)
    g = np.random.default_rng(9)                                # and the pieces one sees one by one, on its whole slope
    for k in range(46):
        u, v = g.uniform(.05, .95), g.uniform(.05, .95)
        i, j = v * 11, u * 11
        i0, j0 = int(i), int(j)
        h = Y[i0, j0] * (1 - i + i0) * (1 - j + j0) + Y[i0 + 1, j0] * (i - i0) * (1 - j + j0) + Y[i0, j0 + 1] * (1 - i + i0) * (j - j0) + Y[i0 + 1, j0 + 1] * (i - i0) * (j - j0)
        coal(b, (x0 + .02 + u * (b.w - .14 - x0), h + .015, -b.d + .12 + v * (z1 - .14 + b.d)), g.uniform(.05, .11), g)
    b.stop(((x0 + b.w) / 2, .35, (-b.d + z1) / 2), ((b.w - x0) / 2, .35, (z1 + b.d) / 2))
    M.shovel(b, M.lean((x0 - .10, .012, z1 + .10), (x0 - .045, .98, z1 - .04), R), .98, 5)
    # the workbench under the right wall: a pot that is half mended, a row of hammers over it
    x = b.w - .04
    za, zc = -3.32, -.34
    for k in range(3):
        xx = x - .36 + (k - 1) * .22
        lath(b, [(xx, .885, za - .01 * (k == 1)), (xx, .884, (za + zc) / 2), (xx, .885, zc + .012 * (k == 2))], .216, .09, UP, 'warm', .010)
    b.stop((x - .36, .465, (za + zc) / 2), (.33, .465, (zc - za) / 2))
    for z in (za + .20, zc - .20):
        for s in (-1, 1):
            lath(b, [(x - .36 + s * .24, .85, z), (x - .36 + s * .28, 0, z)], .13, .12, (0, 0, 1), 'wood', .015)
    lath(b, [(x - .36, .26, za + .1), (x - .36, .257, -1.8), (x - .36, .26, zc - .1)], .50, .04, UP, 'wood', .006)
    C.crate(b, (x - .36, .28, za + .55), (.22, .24, .26), .05, seed=6)
    for k in range(7):                                         # iron as it comes from the hammer mill
        w = (.010, .014, .008, .012, .010, .015, .009)[k]
        p = v3(x - .50 + .045 * k, .31, za + .42 + .035 * (k * 5 % 7))
        M.loft(b, [p, p + v3(.03, .46 + .04 * (k * 3 % 4), .07)], w, w * .8, 'rust' if k % 3 == 1 else 'iron', v3(1, 0, 0), 8, 5.)
    M.cauldron(b, (x - .36, .28, zc - .62), .215, 101, .3, 'copper')
    y = .930
    cloth.heap(b, (x - .40, y, -1.86), .25, 'sack', 8, high=.10, cell=.058)
    q = Bag(12)                                                # it lies on its side in a nest of cloth, one sees the bright new patch
    M.pot(q, (0, -.13, 0), .185, .24, 103, 1.2, 'copper', False)
    M.plate(q, lambda h: .186, .02, -math.pi / 2 - .05, .062, .055, 'copper', 0)
    for k in range(9):
        a = TAU * k / 9
        t = -math.pi / 2 - .05 + math.cos(a) * .050 / .186
        o = v3(math.cos(t), 0, -math.sin(t))
        M.rivet(q, o * .189 + UP * (.02 + math.sin(a) * .044), o, .0055, 'iron')
    b.take(q, place((x - .40, y + .21, -1.86), -.5, 1.35))
    M.hammer(b, M.lie((x - .46, y, -1.24), -.9), 'ball', .30, .045, 11), M.hammer(b, M.lie((x - .22, y, -1.30), -1.3), 'mallet', .30, .065, 12)
    M.shears(b, M.lie((x - .52, y, -.92), -.4), .30, 2), M.pliers(b, M.lie((x - .24, y, -.94), .5), .22, 3)
    M.lid(b, M.lie((x - .44, y, -.58), 0), .13, 13), M.trivet(b, (x - .34, y, -2.42), .11, .07, 1)
    C.crock(b, (x - .19, y, -2.64), .070, .13, None, None, seed=12), C.jug(b, (x - .20, y, -2.88), .075, .20, 'cork', seed=3), M.peg_nails(b, (x - .44, y, -2.76), 9, 16, .08)
    C.turned(b, [(.040, 0), (.052, .006), (.054, .11), (.050, .114), (.044, .110), (.042, .02), (.001, .02)], (x - .16, y, -.70), 'warm', 18)
    for k in range(5):                                         # chisels and punches in a wooden cup
        a = TAU * k / 5
        f = v3(x - .16 + .018 * math.cos(a), y + .025, -.70 + .018 * math.sin(a))
        M.chisel(b, M.stuck(f, f + v3(.018 * math.cos(a), .15, .018 * math.sin(a)), R), .11 + .012 * (k % 3), .007 + .003 * (k % 3), k, k % 2 == 0)
    lath(b, [(x - .03, 1.78, -2.44), (x - .03, 1.784, -1.4), (x - .03, 1.78, zc - .10)], .10, .06, R, 'wood', .008)      # begins at the post: going on behind it, it was a cross
    s = x - .060
    for k, (z, long, h, kind) in enumerate(((-3.10, .34, .048, 'smith'), (-2.86, .30, .042, 'ball'))):
        M.hammer(b, M.hang((x - .005, 1.88, z), R), kind, long, h, 30 + k)
    for k, (z, long, h, kind) in enumerate(((-2.32, .36, .056, 'smith'), (-2.14, .28, .036, 'ball'), (-1.97, .32, .044, 'round'))):
        M.hammer(b, M.hang((s, 1.80, z), R), kind, long, h, 32 + k)
    M.tongs(b, M.hang((s, 1.80, -1.76), R), .52, 7), M.tongs(b, M.hang((s, 1.80, -1.58), R, .03), .44, 8), M.pliers(b, M.hang((s, 1.80, -1.42), R), .24, 9)
    M.saw(b, M.hang((s, 1.80, -1.20), R), .40, 4)
    for k, kind in enumerate(('flat', 'half', 'round')):
        M.file(b, M.hang((s, 1.80, -1.00 + .07 * k), R), .26 - .03 * k, 14 + k, kind)
    M.lid(b, M.hang((s, 1.80, -.62), R), .135, 17, 'iron')
    for z, r_, t, rounds in ((-1.86, .17, 'copper', 5), (-1.36, .20, 'iron', 4), (-.92, .15, 'copper', 4)):      # wire
        wire(b, (x - .055, 2.72, z), r_, t, rounds, int(-z * 100))
    lath(b, [(x - .02, 2.80, -2.42), (x - .02, 2.80, -.70)], .08, .05, R, 'wood', .008)
    # what a smith wears, by the coal
    cloth.apron(b, (x - .06, 1.92, -4.10), 'leather', -math.pi / 2, 3, 1.1, pocket=None)
    field.peg(b, (x - .02, 1.92, -4.10), R, .10, .012, 1)


def coal(b, at, s, g):
    """one broken piece: flat faces, sharp edges"""
    at = np.asarray(at, float)
    d = unit(g.normal(size=3) * [1, .5, 1])
    b.tube([at - d * s, at + d * s * .15, at + d * s], np.array([.42, .66, .34]) * s * g.uniform(.8, 1.1), 5, 'coal', smooth=False)


def coil(b, at, r, thick, seed):
    """a rope wound up and put down, its end over the top"""
    at, g = np.asarray(at, float), np.random.default_rng(seed)
    for k in range(5):
        a = np.linspace(0, TAU, 19)[:-1] + g.uniform(0, 1)
        q = r * (1 - .10 * (k % 2)) + g.uniform(-.006, .006)
        b.ring(at + np.stack([np.cos(a) * q, 0 * a + thick * (1 + 1.65 * k) + .002 * np.sin(2 * a + k), np.sin(a) * q * .94], 1), thick, 7, 'rope')
    b.tube(b.bend([at + v3(-r * .9, thick * 9, .02), at + v3(-r * .2, thick * 10.5, .05), at + v3(r * 1.2, thick * 8, .02), at + v3(r * 1.5, thick, .10)], 5), thick, 7, 'rope')


def stump(b, at, r, h, seed):
    """a piece of a trunk: bark with its furrows, roots that begin, the cut with its rings and one crack"""
    k = seed * 1.7
    b.lathe([(r * 1.16, 0), (r * 1.07, h * .10), (r * 1.01, h * .30), (r, h * .7), (r * .985, h - .018), (r * .95, h)], 30, at, 'bark', 0, 0., shape=lambda A, H: 1 + .035 * np.sin(A * 5 + k) * step(h * .5, 0, H) + .016 * np.sin(A * 13 + k + H * 3) + .010 * np.sin(A * 7 - k))
    b.lathe([(r * .952, h), (r * .60, h + .002), (.001, h + .002)], 30, at, 'end', 0, 0., shape=lambda A, H: 1 + .010 * np.sin(A * 7 - k) + .016 * np.sin(A * 13 + k + h * 3))
    a = np.asarray(at, float) + UP * (h + .0025)
    t = seed * 2.1
    o, s = v3(math.cos(t), 0, math.sin(t)), v3(-math.sin(t), 0, math.cos(t))
    b.tris([[a + o * r * .93 - s * .006, a + o * r * .30, a + o * r * .93 + s * .006]], [[(0, 0), (0, .1), (.01, 0)]], 'coal')


def wire(b, at, r, tile, rounds, seed):
    """a coil of drawn wire over a peg, tied in one place"""
    g = np.random.default_rng(seed)
    at = np.asarray(at, float)
    c = at - UP * (r - .02)
    for k in range(rounds):
        a = np.linspace(0, TAU, 25)[:-1]
        q = r * g.uniform(.94, 1.05)
        o = g.normal(size=2) * .010
        b.ring(c + np.stack([0 * a - .012 - .006 * (k % 3) + .003 * np.sin(a * 2 + k), np.sin(a) * q + o[0] - abs(q - r), np.cos(a) * q * .97 + o[1]], 1), .0065, 7, tile)
    field.peg(b, at + v3(.05, -.03, 0), R, .11, .011, seed)
    a = np.linspace(0, TAU, 9)[:-1]
    b.ring(c - UP * r + np.stack([-.016 + np.cos(a) * .020, np.sin(a) * .018, 0 * a], 1), .0035, 5, 'leather')


# ------------------------------------------------------------ shelves, corners, overhead
def shelves(b):
    """on the back wall under the loft: what one needs every day, from jugs to baskets. Each of the two halves has its boards at heights of its own"""
    z = -b.d + .30
    r = np.random.default_rng(17)
    xs = (-4.30, -2.86, -1.52)
    for x in xs:
        lath(b, [(x, 0, z), (x + .003, 1.3, z), (x, 2.66, z)], .42, .055, L, 'wood', .010)
    rows = ((.44, .92, 1.42, 1.94, 2.44), (.52, 1.06, 1.60, 2.08, 2.56))
    b.stop(((xs[0] + xs[2]) / 2, 1.3, z), ((xs[2] - xs[0]) / 2 + .03, 1.3, .22))
    for k in range(2):
        a, c = xs[k] + .03, xs[k + 1] - .03
        for y in rows[k]:
            for j, zz in enumerate((z - .10, z + .10)):
                lath(b, [(a, y, zz), ((a + c) / 2, y - .004, zz), (c, y, zz)], .195, .034, UP, 'warm' if y < 2 else 'wood', .006)
    seed = [100]
    def nr():
        seed[0] += 1
        return seed[0]
    jug = lambda x, y, s: C.jug(b, (x, y, z), s, s * 2.3, ('cork', 'cloth', 'cork')[seed[0] % 3], seed=nr())
    milk = lambda x, y, s: C.pitcher(b, (x, y, z), s, s * 2.1, r.uniform(-.6, .6) - 1.2, seed=nr())
    crock = lambda x, y, s: C.crock(b, (x, y, z), s, s * 1.75, None, ('lid', 'cloth', 'clay', 'lid')[seed[0] % 4], seed=nr())
    pot = lambda x, y, s: M.pot(b, (x, y, z), s, s * 1.2, nr(), r.uniform(-.4, .4), 'copper' if seed[0] % 3 else 'iron', (True, 'ajar')[seed[0] % 2])
    bowls = lambda x, y, s: C.bowls(b, (x, y, z), s, s * .62, 3, nr(), 'wood' if seed[0] % 2 else None)
    plates = lambda x, y, s: C.plates(b, (x, y, z), s, 5, nr())
    basket = lambda x, y, s: C.basket(b, (x, y, z), s, s * 1.1, squash=(1., .95), turn=r.uniform(0, 6))
    cauldron = lambda x, y, s: M.cauldron(b, (x, y, z), s * .90, nr(), r.uniform(-.3, .3), 'iron' if seed[0] % 2 else 'copper')
    kettle = lambda x, y, s: M.kettle(b, (x, y, z), s * .92, nr(), r.uniform(-.9, -.3), 'copper' if seed[0] % 2 else 'iron')
    flask = lambda x, y, s: C.flask(b, (x, y, z + r.uniform(-.05, .05)), s, s * 2.2, seed=nr())
    what = {(0, 0): ((crock, .18), (cauldron, .19), (basket, .16)), (0, 1): ((jug, .10), (milk, .10), (flask, .06), (bowls, .13)), (0, 2): ((bowls, .13), (pot, .13), (plates, .13), (milk, .08)),
            (0, 3): ((kettle, .14), (jug, .09), (jug, .11)), (0, 4): ((basket, .18), (crock, .13)),
            (1, 0): ((basket, .19), (crock, .17), (crock, .14)), (1, 1): ((crock, .13), (bowls, .12), (jug, .10), (flask, .06)), (1, 2): ((milk, .10), (plates, .12), (crock, .11), (flask, .055), (flask, .065)),
            (1, 3): ((pot, .12), (cup_row, .11), (milk, .09)), (1, 4): ((basket, .17), (jug, .12))}
    for (k, i), line in what.items():
        a, c = xs[k] + .05, xs[k + 1] - .05
        full = sum(2 * s for _, s in line)
        gap = (c - a - full) / (len(line) + 1)
        x = a + gap
        for f, s in line:
            f(b, x + s, rows[k][i] + .017, z, nr()) if f is cup_row else f(x + s, rows[k][i] + .017, s)
            x += 2 * s + gap
    for k, (x, s, top) in enumerate(((-3.94, .20, 'lid'), (-3.36, .235, 'cloth'), (-2.30, .22, 'lid'))):      # on the floor the big ones
        C.crock(b, (x, .0, z), s, min(.38, s * 1.7), None, top, seed=140 + k)
    field.ladder(b, (-2.02, 0, -3.98), (-1.96, 2.90, -4.60), 5, .42, 9, (0, 0, 1))
    b.stop((-2.0, .7, -4.18), (.24, .7, .22))
    # the loft over it: joists on the beams, boards, and what waits there for its day
    h = b.h['high']
    y = h + .20
    x0, x1 = -b.w + .02, .35
    n = 23
    for k in range(n):
        x = x0 + (k + .5) * (x1 - x0) / n
        b.plank((x, y, -b.d + .02), (x, y, -2.42 - b.r.uniform(0, .10)), (x1 - x0) / n - .008, .04, UP, ('wood', 'dark', 'wood', 'grey')[int(b.r.integers(4))], 2, .006, 0, .04)
    y += .02
    M.barrel(b, (-1.35, y, -3.05), .28, .74, 1)
    C.crate(b, (-2.55, y, -2.98), (.42, .32, .30), .12, seed=7, straw=.10)
    C.basket(b, (-2.62, y + .12, -2.98), .20, .26)
    C.crate(b, (-3.60, y, -3.05), (.46, .38, .32), -.10, seed=8, straw=.20)
    C.shut_sack(b, (-4.60, y, -3.0), .25, .52, 6)
    C.shut_sack(b, (-5.20, y, -3.0), .26, .56, 4), C.shut_sack(b, (-5.72, y, -3.3), .23, .50, 5)
    cloth.roll(b, (-.28, y + .14, -3.10), .95, .14, 'wool', math.pi / 2 - .1, 2)
    C.basket(b, (-3.05, y, -2.72), .16, .18, handle=.16)


def cup_row(b, x, y, z, seed):
    """five cups, two of them one on the other"""
    g = np.random.default_rng(seed)
    for k, (dx, dz, up) in enumerate(((-.065, .06, 0), (.030, .08, 0), (-.02, -.03, 0), (.075, -.02, 0), (-.022, -.028, .052))):
        C.cup(b, (x + dx, y + up, z + dz), .034, .066, None, seed + k, g.uniform(0, 6), handle=k != 4)


def by_the_gate(b):
    d = b.d
    # right of the gate, before the counter: wooden bowls in stacks on a round table
    tx, tz = 2.55, d - .72
    U.table(b, (tx, 0, tz), .3, .90, high=.756, seed=3, kind='round', stop=False)
    b.drum((tx, .377, tz), .45, .377)
    for id_, px, pz in (('bowls', tx - .20, tz - .10), ('bowls_2', tx + .17, tz + .04)):         # the game puts the bowls there, and a tag leans on each pile
        a = math.radians(195)
        b.mark('pile_' + id_, (px, .756, pz), 0), b.mark('tag_' + id_, (px + math.sin(a) * .104, .756 + .056, pz + math.cos(a) * .104), 195)
    b.mark('price_bowls', (tx - .25, .756, tz - .31), 195), b.mark('price_bowls_2', (tx + .12, .756, tz - .25), 195)
    # below the hatch: a crate with what has just come in
    C.crate(b, (3.75, 0, d - .42), (.38, .32, .24), .06, seed=2, straw=.12)
    M.kettle(b, (3.56, .135, d - .42), .12, 105, 1., 'copper', 1.3), M.pot(b, (3.88, .13, d - .44), .13, .15, 106, .6, 'iron')
    b.stop((3.75, .20, d - .42), (.38, .20, .24))
    M.cauldron(b, (4.60, 0, d - .46), .27, 107, .5, 'iron')
    b.drum((4.60, .22, d - .46), .28, .22)
    # left of the gate: a barrel of handles, sacks of charcoal, a wheel that waits for its cart
    bx, bz = -2.42, d - .50
    M.barrel(b, (bx, 0, bz), .255, .66, 3, open_=True)
    b.drum((bx, .34, bz), .30, .34)
    r = np.random.default_rng(8)
    for k in range(8):
        a = TAU * k / 8 + .2
        o = v3(math.cos(a), 0, math.sin(a))
        L_ = r.uniform(1.05, 1.5)
        field.stick(b, [v3(bx, .05, bz) + o * .13, v3(bx, .05 + L_ * .5, bz) + o * (.165 + .01 * (k % 3)), v3(bx, .05 + L_, bz) + o * (.20 + .03 * (k % 3))], [.017, .015, .0165], 12, ('warm', 'grey', 'wood')[k % 3])
    for x, z, rr, h_, s in ((-3.12, d - .46, .25, .50, 1), (-3.70, d - .42, .23, .46, 2), (-3.38, d - .98, .22, .42, 3)):
        C.sack(b, (x, 0, z), rr, h_, 'coal', s, heap=.03)
        g = np.random.default_rng(s)
        for k in range(11):
            q, a = math.sqrt((k + .5) / 11) * rr * .72, k * 2.4
            coal(b, (x + math.cos(a) * q, h_ - .005 + .05 * (1 - (q / rr) ** 2), z + math.sin(a) * q), g.uniform(.044, .070), g)
        b.drum((x, h_ / 2, z), rr, h_ / 2)
    field.wheel(b, (-4.32, .565, d - .24), .55, (0, 0, -1), 11, 3, .1)
    b.stop((-4.32, .5, d - .22), (.42, .5, .10))
    # first thing inside: a low bench with the baskets one takes along. The game puts the lent one on `basket`
    x, z0, z1, y = -2.44, 2.98, 4.22, .40
    U.bench(b, (x, 0, (z0 + z1) / 2), math.pi / 2, z1 - z0, 4, y, .40, 'board', stop=False)
    b.stop((x, y / 2, (z0 + z1) / 2), (.22, y / 2, (z1 - z0) / 2))
    b.mark('basket', (x, y, z0 + .34), 90)
    for k in range(4):                                         # one in the other, none quite straight
        C.basket(b, (x + .010 * (-1) ** k, y + .070 * k, z1 - .30 + .008 * k), .175 - .002 * k, .19, 1.24, (1., 1.12), .3 * k)
    # what is lost on the floor between gate and stations
    field.litter(b, (-4.4, 0, 2.2), .9, 1.4, 170, 3), field.litter(b, (-4.3, 0, -1.6), .8, 1.6, 150, 4), field.litter(b, (-3.3, 0, 4.2), .9, .8, 70, 5)
    # and on the wall by the wheel: a broom, and what one wears
    x = -4.98
    cloth.broom(b, (x - .25, 0, d - .26), math.pi, 4, 1.35, .10)


def overhead(b):
    """what hangs from the beams: pots nobody has bought yet, baskets, bundles"""
    h, ridge, w = b.h['high'], b.h['ridge'], b.w
    y = h - .16
    def on_rope(top, low, seed):
        b.tube([top, low], .010, 8, 'rope')
    for k, (x, z, kind, s, t, down) in enumerate(((-2.62, 2.6, 'cauldron', .31, 'copper', .86), (-1.75, 2.62, 'cauldron', .22, 'iron', .56), (2.48, 2.6, 'basket', .25, 0, .74), (1.72, 2.58, 'kettle', .25, 'copper', .78), (-3.1, .02, 'basket', .23, 0, .70),
              (1.62, .0, 'cauldron', .27, 'iron', .70), (5.3, -2.6, 'cauldron', .27, 'copper', .66))):
        top = v3(x, y, z)
        hook = lights_.beam_hook(b, top)
        if kind == 'basket':
            at = top - UP * down
            C.basket(b, at, s, s * .85, handle=s * .95)
            on_rope(hook + UP * .012, at + UP * (s * .85 + s * .95 - .004), k)
        else:
            low = top - UP * (down - s * 1.5 if down > s * 1.5 + .1 else .1)
            on_rope(hook + UP * .012, low + UP * .006, k)
            getattr(M, kind)(b, (0, 0, 0), s, 110 + k, .3 * k, t, hangs=low)
    # and higher, over two poles from frame to frame, long things that were put away
    for x, yy in ((1.9, 4.55), (2.6, 4.60), (-1.7, 4.60)):
        b.tube([(x, yy, -.3), (x + .02, yy + .02, 1.3), (x, yy, 2.9)], [.05, .045, .05], 9, 'bark')
    for x in (1.85, 2.62):
        b.rope((x, 4.6, .02), (x - .05, 6.4, .0), 0, .012, 1), b.rope((x, 4.6, 2.58), (x - .05, 6.4, 2.6), 0, .012, 1)
    b.rope((-1.7, 4.62, .02), (-1.72, 6.9, .0), 0, .012, 1), b.rope((-1.7, 4.62, 2.58), (-1.72, 6.9, 2.6), 0, .012, 1)
    W.rolled(b, (2.24, 4.64, 1.0), .17, .85, 'wool', math.pi / 2), W.rolled(b, (2.24, 4.64, 2.0), .14, .85, 'linen', math.pi / 2 + .1)


def lights(b):
    y = b.h['high'] - .16
    kinds = ('cage', 'copper', 'cage', 'horn', 'cage', 'cage', 'cage')
    for i, (at, k) in enumerate((((3.55, 2.30, 2.6), 1.45), ((3.50, 2.36, .0), 1.35), ((-.62, 2.42, .0), 1.55), ((-4.15, 2.34, 2.6), 1.40), ((-4.20, 2.40, .0), 1.35), ((-2.0, 2.40, -2.6), 1.40), ((6.05, 2.62, -.02), 1.25))):
        hook = lights_.beam_hook(b, (at[0], y, at[2]))
        f = lights_.hang(Bag(0), hook, kinds[i], k, i + 1, .9)    # how far below its hook the flame is: so long becomes the chain
        low = hook - UP * max(0., f[1] - at[1])
        b.tube([hook + UP * .004, low - UP * .004], .0042, 7, 'iron')      # a wrought rod: a chain of a hundred links nobody would see from below
        f = lights_.hang(b, low, kinds[i], k, i + 1, .9)
        b.mark('lamp_%d' % i, f, 0)
    power = (3.0, 2.3, 2.7, 2.8, 2.6, 3.0, 2.7)
    b.lamps += [Lamp(b.marks['lamp_%d' % k][0], q) for k, q in enumerate(power)]
    fx, fz = FORGE
    b.lamps.append(Lamp((fx, 1.22, fz + .10), 4.4, .26, 'ember'))


# ------------------------------------------------------------ what answers when one walks by
def swinging(b):
    """a row of small things on a pole over the gate, just above the hoods, and one along the counter. Each is a piece of its own that hangs from its
    nail, the game lets it swing (game/village/gear/gear.gd). extra goes into gear.json"""
    b.extra = dict(swings={})
    b.pieces = {'Bellows': (bellows_part(), 'bellows'), 'Pedal': (pedal_part(), 'pedal')}
    z, y = b.d - .52, 3.04
    b.tube([(-1.92, y + .03, z), (-.6, y + .012, z), (.7, y + .014, z), (1.92, y + .03, z)], [.036, .032, .033, .037], 12, 'bark')
    for x in (-1.93, 1.93):                                    # it lies in two forks on the gate's posts
        lath(b, [(x, y - .05, b.d - .20), (x, y - .05, z - .07)], .09, .08, UP, 'wood', .012)
    gate = ((-1.62, 'lid', .115, .22, 'copper'), (-1.22, 'ladle', .060, .58, 'copper'), (-.84, 'cup', .070, .46, 'copper'), (-.42, 'lid', .090, .34, 'iron'), (.02, 'skimmer', .078, .62, 'copper'),
            (.44, 'cup', .055, .38, 'iron'), (.82, 'lid', .120, .24, 'copper'), (1.24, 'ladle', .070, .52, 'copper'), (1.60, 'cup', .062, .44, 'copper'))
    cx, zz, yy = 3.92, (2.72, 5.0), 2.72
    b.tube([(cx, yy + .02, 2.60), (cx + .01, yy, 3.8), (cx, yy + .02, 5.12)], [.034, .030, .034], 12, 'bark')
    lath(b, [(cx, yy - .04, b.d + .0), (cx, yy - .04, b.d - .16)], .10, .09, UP, 'wood', .012)
    b.tube([(cx, yy + .03, 2.62), (cx, b.h['high'] - .1, 2.6)], .011, 8, 'rope')
    by = ((2.92, 'skimmer', .085, .50, 'copper'), (3.24, 'ladle', .065, .44, 'copper'), (3.58, 'lid', .125, .20, 'copper'), (3.94, 'ladle', .055, .52, 'iron'), (4.28, 'cup', .065, .40, 'copper'), (4.60, 'lid', .10, .26, 'iron'))
    for k, (at, what, r, long, tile) in enumerate([((x, y - .02, z), *q) for x, *q in gate] + [((cx, yy - .02, z_), *q) for z_, *q in by]):
        q = Bag(50 + k)
        q.bare = True                                          # no nail: it hangs from its rope
        n = B if k < len(gate) else R
        field.rope(q, [(0, .0, 0), (0, -long * .45 - .012, 0)], .0050, k)
        a = np.linspace(0, TAU, 17)[:-1]
        q.ring([v3(0, .010 + .038 * math.sin(t), 0) + n * .038 * math.cos(t) for t in a], .0055, 6, 'rope')
        low = v3(0, -long * .45, 0)
        if what == 'cup':
            M.stewpan(q, low - UP * r * 2.15 - v3(0, 0, 0), r, r * 1.5, 60 + k, .3, tile) if False else mug(q, low, r, 60 + k, tile)
        elif what == 'lid':
            M.lid(q, M.hang(low - n * .015, n), r, 60 + k, tile)
        else:
            getattr(M, what)(q, M.hang(low - n * .010, n), r, long * .62 + .08, 60 + k, tile)
        name = 'Swing_%d' % k
        b.mark(name.lower(), at, 0)
        b.pieces[name] = (q, name.lower())
        b.extra['swings'][name] = [round(long * 1.07 + r, 3), tile, 0 if k < len(gate) else 1]


def mug(b, at, r, seed, tile):
    """a small can with a bow, it hangs from `at`"""
    M.cauldron(b, (0, 0, 0), r * .80, seed, .4 * seed, tile, False, hangs=at)

def wheel(b, at, r, lean, spokes=11):
    """leans on the wall, its face to -z. An uneven number of spokes, so that none runs on into another"""
    at = np.asarray(at, float)
    n = 22
    t = np.linspace(0, TAU, n + 1)
    ring = lambda q, z: np.stack([np.cos(t) * q, np.sin(t) * q, t * 0 + z], 1) + at
    o, i = r, r - .075
    rows = np.array([ring(i, .03), ring(o, .035), ring(o, -.035), ring(i, -.03), ring(i, .03)])
    U = np.stack(np.meshgrid(t * r, [0, .07, .14, .21, .27]), -1)[..., ::-1]
    b.grid(rows[:2], U[:2], 'wood', flip=True), b.grid(rows[1:3], U[1:3], 'iron', flip=True), b.grid(rows[2:], U[2:], 'wood', flip=True)
    for k in range(spokes):
        a = TAU * (k + .3) / spokes
        q = v3(math.cos(a), math.sin(a), 0)
        b.plank(at + q * .07, at + q * (i + .01), .045, .032, (0, 0, 1), 'warm', wob=.1)
    b.lathe([(.001, -.09), (.06, -.085), (.09, -.04), (.09, .04), (.06, .06), (.001, .06)], 10, at, 'wood', .01, axis=(0, 0, 1))

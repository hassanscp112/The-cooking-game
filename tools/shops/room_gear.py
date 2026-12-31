"""The inside of the gear maker's barn (thread "Rebuild the village cooking gear shop"). 14 x 10.4 m, open up to the ridge.
Straight ahead of the gate the forge with its copper hood glows, the big bellows beside it breathe when somebody steps on their board. Along the left
wall hang the stations, each in a bay of its own; in the middle stands the cooks' camp, carved small; at the right the long counter, and behind it the
wall of copper. Metres in the house's frame: zero on the floor in the middle, +z out of the gate, +x right as seen from the street."""
import math

import numpy as np

import camp
import wares as W
from hand import SOFT, TAU, UP, Bag, place, step, unit, v3
from light import Door, Lamp
from parts import lantern, seesaw, stones, wall
from room import HOUSES, Room

HOUSES['gear'] = dict(inside=(14.0, 10.4), high=3.6, ridge=8.2, door=(-1.8, 1.8, 0, 3.2), hatch=(3.2, 5.8, .9, 2.3), loft=(-.10, 1.30, 4.9, 6.35), keeper=(4.75, 1.4, -90))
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
            b.plank(a - n * .015 + n * out, c - n * .015 + n * (out + q.uniform(-.004, .004)), ww + .006, .03, n, t, 3 if hi - lo > 2.5 else 1, wob=.02, ends='dark')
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


def nails(b, places, n, r=.012):
    for p in places:
        b.lathe([(r, 0), (r * .8, r * .7), (.001, r)], 5, p, 'iron', 0, axis=n)


def build():
    b = Room('gear', 13)
    b.bed = .52                                                # how far the glow reaches from the middle of the embers
    b.eyes = .75
    b.far = .055
    b.grain = ((0, .013), (2.2, .026), (3.5, .055))            # metres: how rough a shape may become, from this height on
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
    return b


# ------------------------------------------------------------ the house itself
def shell(b):
    w, d, h, ridge = b.w, b.d, b.h['high'], b.h['ridge']
    roof_ = lambda x: h + (ridge - h) * (1 - abs(x) / w)
    q = b.h['loft']
    b.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, d + .02), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, -1), 3.4))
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
    b.plank((0, ridge - .16, -d), (0, ridge - .16, d), .16, .22, UP, 'wood', 6, .02, -.04, .08)


def floor(b):
    """big flags where one walks, trodden earth and chaff along the walls"""
    w, d = b.w, b.d
    X, Z = np.meshgrid(np.linspace(-w, w, 25), np.linspace(-d, d, 19))
    Y = -.012 + .012 * SOFT(np.stack([X, X * 0, Z], -1), .8)
    b.grid(np.stack([X, Y, Z], -1)[::-1], np.stack([X, Z], -1)[::-1], 'mud', b.group())
    stones(b, -4.55, 5.55, -3.35, d - .02, .74, 'slab', 5, .022, .010, .04, .016, rows=True, uneven=.004, long=1.35)
    b.soil(lambda p, f, t: (.55 * step(.25, .75, SOFT(p, 1.1) + .5 * SOFT(p, .3)) * (f[:, 1] > .7) * (p[:, 1] < .04) * step(3.0, 4.3, np.abs(p[:, 0] - .5)), None), 'mud')
    b.soil(lambda p, f, t: (None, np.where((p[:, 1] < .05) & (f[:, 1] > .8), .10 + .75 * np.clip(SOFT(p, .9) + .35 * SOFT(p, .25), 0, 1) * step(1.4, 4.6, np.abs(p[:, 0] + .1)), 0)), None, 'straw')
    # a mat under the carved camp, in stripes, its fringe walked flat
    x0, x1, z0, z1 = -2.15, .92, -1.72, 1.16
    cuts = [0, .10, .34, .42, .92, .97, 1.02, 1.30, 1.36, 1.98, 2.12, 2.30, 2.36, 2.41, 2.46, 2.93, x1 - x0]
    g = b.group()
    for k, (a, c) in enumerate(zip(cuts, cuts[1:])):
        t = 'lislsilslsisilsl'[k]
        t = dict(l='amber', s='sack', i='indigo')[t]
        n = 7
        zz = np.linspace(z0, z1, n)
        P = np.array([[(x0 + s, .020 + .006 * math.sin(3.1 * z + x0 + s), z) for s in (a, c)] for z in zz])
        b.grid(P[::-1], np.stack(np.meshgrid([a, c], zz), -1)[::-1], t, g)
    b.soil(lambda p, f, t: ((.40 + .45 * SOFT(p, .35)) * ((p[:, 1] > .008) & (p[:, 1] < .05) & (p[:, 0] > x0 - .02) & (p[:, 0] < x1 + .02) & (p[:, 2] > z0 - .15) & (p[:, 2] < z1 + .15) & np.isin(t, [T(q) for q in ('amber', 'sack', 'indigo')])), None), 'mud')      # walked on for years
    r = np.random.default_rng(3)
    for z, s in ((z0, -1), (z1, 1)):
        for k in range(26):
            x = x0 + .06 + (x1 - x0 - .12) * k / 25
            a, c = v3(x - .022, .022, z), v3(x + .022, .022, z)
            e = v3(r.uniform(-.03, .03), -.008, s * r.uniform(.07, .12))
            q = np.array([[a, c], [a + e, c + e]])
            b.grid(q if s < 0 else q, np.stack(np.meshgrid([0, .05], [0, .1]), -1), 'sack', 0, flip=s > 0)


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
    b.lathe(hood, 22, (fx, 0, fz - .02), 'copper', .004, .1, squash=sq, shape=dent)
    b.lathe([(r - .03, y) for r, y in hood[:7]], 16, (fx, 0, fz - .02), 'coal', .004, .1, squash=sq, inside=True)
    b.lathe([(1.21, 1.72), (1.26, 1.72)], 22, (fx, 0, fz - .02), 'iron', .0, .1, squash=sq, inside=True)
    for r, y in ((1.275, 1.75), (.735, 2.62), (.375, 3.36)):
        b.lathe([(r - .02, y - .035), (r + .012, y - .032), (r + .010, y + .032), (r - .03, y + .036)], 22, (fx, 0, fz - .02), 'iron', .0, .1, squash=sq)
    b.lathe([(.36, 4.30), (.375, 4.33), (.375, 4.42), (.35, 4.45)], 12, (fx, 0, fz - .02), 'iron', .0, .1, squash=sq)
    for k in range(15):                                        # rivets along the rim
        t = .2 + TAU * k / 15
        if math.sin(t) > -.75:
            o = v3(math.cos(t) * 1.262, 0, math.sin(t) * 1.262 * sq[1])
            b.lathe([(.020, 0), (.016, .012), (.001, .017)], 5, v3(fx, 1.755, fz - .02) + o * 1.012, 'iron', 0, axis=unit(o))
    for x in (-.86, .86):                                      # two chains carry its front
        W.chain(b, (fx + x, 2.32, fz + .46), (fx + x * .92, 3.50, -2.72), size=.030, n=13)
    # on its table: what is being made warm
    W.kettle(b, (fx + .92, top, fz + .36), .155, -2.4, 'iron')
    W.cauldron(b, (fx - .90, top, fz + .34), .17, 'iron', True, None, .5)
    b.tube([(fx + .34, top + .13, fz + .50), (fx + .20, top + .10, fz + .15)], [.012, .010], 4, 'iron')      # an iron that lies in the coals
    b.tube([(fx + .34, top + .13, fz + .50), (fx + .52, top + .15, fz + .93)], [.018, .015], 6, 'warm')
    b.plank((fx - .30, top + .16, fz + .30), (fx + .06, top + .16, fz + .38), .03, .012, UP, 'iron')
    # tongs and a poker hang along the front edge from a rail
    b.tube([(fx - 1.16, .66, z1 + .085), (fx - .70, .665, z1 + .09)], .010, 5, 'iron')
    for k, x in enumerate((-1.06, -.90, -.78)):
        if k == 1:
            b.tube([(fx + x, .67, z1 + .10), (fx + x + .01, .30, z1 + .105), (fx + x + .03, .10, z1 + .11)], [.008, .008, .006], 4, 'iron')
        else:
            W.tongs(b, (fx + x, .69, z1 + .095), B, .50)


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
    b.tube([(x0 - .30, y - .06, z), (x0 - .06, y - .06, z), (x0 + .14, y - .055, z), (x0 + .52, y - .09, z)], [.105, .075, .052, .040], 9, 'iron')
    b.lathe([(.090, -.03), (.098, -.02), (.098, .02), (.090, .03)], 9, (x0 - .10, y - .06, z), 'copper', 0, axis=(1, 0, 0))
    b.mark('bellows', (x0 - .30, y - .085, z), 180)
    # the board one steps on lies across the way to the hearth, two ropes go up from it to the bellows' tail
    b.mark('pedal', (x0 - 1.62, .02, z + .30), 0)
    b.plank((x0 - 1.86, .018, z + .36), (x0 - 1.38, .018, z + .36), .07, .036, UP, 'wood', 1, .006)


def belly():
    """the outline of the bellows, from the nose to the tail"""
    return np.array([(0., .07), (.22, .20), (.52, .335), (.82, .36), (1.02, .25), (1.10, .09), (1.10, -.09), (1.02, -.25), (.82, -.36), (.52, -.335), (.22, -.20), (0., -.07)])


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
    for k, (x, z) in enumerate(o[1:-1] * [.96, .90]):
        t.lathe([(.013, 0), (.010, .008), (.001, .011)], 5, (x * 1.09, .045, z), 'copper', 0)
    s.take(t, m)
    return s


def pedal_part(up=1.02 - .085):
    """what one steps on: a board on a round stick, its front end up. Zero is where it turns, +z towards who steps on it"""
    s = Bag(5)
    s.plank((0, .055, -.20), (0, .055, 1.02), .34, .045, UP, 'warm', 3, .008, .0, .05, nick=.15)
    s.plank((-.19, .085, .30), (.19, .085, .30), .05, .03, UP, 'iron', ends='iron')
    s.plank((-.19, .085, .92), (.19, .085, .92), .05, .03, UP, 'iron', ends='iron')
    s.lathe([(.035, -.24), (.035, .24)], 7, (0, .02, 0), 'wood', 0, axis=(1, 0, 0))
    return s


# ------------------------------------------------------------ the stations on their ropes
def stations(b):
    h = b.h['high']
    beam = h - .16
    hang = {'manqal': ((-5.45, .62, 1.3), (.98, .42), 90), 'mortar': ((-5.45, .56, -1.3), (.78, .62), 90), 'flour_table': ((-5.45, .60, -3.82), (.92, .46), 90)}
    for id_, (p, half, turn) in hang.items():
        p = v3(*p)
        t = math.radians(turn)
        m = place((p[0], 0, p[2]), t)
        s = Bag(int(b.r.integers(1e6)))
        for k in range(2):
            z = (k * 2 - 1) * half[1] * .62
            s.plank((-half[0], .05, z), (half[0], .05, z), .10, .10, UP, 'wood', 1, .012)
        n = max(3, int(round(half[0] * 2 / .24)))
        for k in range(n):
            x = -half[0] + (k + .5) * 2 * half[0] / n
            s.plank((x, .115, -half[1]), (x, .115, half[1]), 2 * half[0] / n - .012, .03, UP, ('wood', 'grey', 'warm')[k % 3], 1, 0, 0, .06, nick=.2)
        s.heap((0, .125, 0), half[0] * .86, half[1] * .84, .07, 'straw', int(b.r.integers(99)), 14, 3, .03)
        q = v3(half[0] + .02, 0, half[1] + .10)                 # the tag hangs on a stick beside it, at the hand's height
        s.lathe([(.12, 0), (.115, .05), (.05, .06), (.03, .09)], 9, q, 'fieldstone', .06)
        s.plank(q, q + v3(.03, 1.12, 0), .05, .05, (0, 0, 1), 'wood', 2, .008, .02)
        s.tube([q + v3(.03, 1.07, .015), q + v3(.03, 1.08, .075), q + v3(.03, 1.10, .085)], .006, 4, 'iron')
        b.take(s, m)
        b.stop((p[0], .07, p[2]), (half[0], .07, half[1]), t)
        b.stop((p[0], .9, p[2]), (half[0] * .92, .8, half[1] * .92), t)
        b.mark('rope_' + id_, p, turn)
        b.mark('tag_' + id_, m[:3, :3] @ (q + v3(.03, 1.075, .078)) + m[:3, 3], turn)
        b.mark('price_' + id_, m[:3, :3] @ v3(half[0] * .3, .20, half[1] + .02) + m[:3, 3], turn)
        b.mark('beam_' + id_, v3(p[0], beam - .02, p[2]), turn)
        for s_ in (-1, 1):                                     # over each bay a stout pole across two beams, where the ropes go over
            pass
    # poles along the bays for the ropes, their ends lie on the beams
    for z0, z1 in ((-5.0, -2.66), (-2.54, -.06), (.06, 2.54), (2.66, 5.0)):
        for x, dy in ((-5.80, 0.), (-5.10, .02)):
            b.tube([(x, beam + .06 + dy, z0), (x + .01, beam + .03 + dy, (z0 + z1) / 2), (x, beam + .06 + dy, z1)], [.060, .055, .062], 7, 'bark')
    # the small ones stand on boards that swing, in the bay beside the gate
    for id_, x, z, y, half in (('tea', -5.55, 4.34, .94, (.28, .46)), ('pan', -5.55, 3.22, .92, (.28, .42))):
        b.plank((x, y, z - half[1]), (x, y, z + half[1]), 2 * half[0], .05, UP, 'warm', 3, .008, -.008, .05, nick=.2)
        for s in (-1, 1):
            for q in (-1, 1):
                b.rope((x + q * half[0] * .86, y - .03, z + s * half[1] * .84), (x + q * .22, beam + .05, z + s * half[1] * .6), 0, .011, 1)
            b.tube([(x - half[0] * .92, y - .035, z + s * half[1] * .84), (x + half[0] * .92, y - .035, z + s * half[1] * .84)], .018, 5, 'wood')
        b.mark('rope_' + id_, (x, y + .025, z), 90)
        b.mark('tag_' + id_, (x + half[0] + .012, y - .07, z + .02), 90)
        b.mark('price_' + id_, (x + half[0] + .01, y - .07, z - .25), 90)
        b.stop((x, y, z), (half[0], .10, half[1]))
    # along the wall behind them: what goes with each
    x = -b.w + .10
    for z, r, t, sp in ((4.62, .19, 'iron', .06), (4.10, .15, 'copper', 0), (3.66, .12, 'iron', -.05), (3.30, .17, 'copper', 0), (2.95, .11, 'copper', .08)):
        W.pan(b, (x, 2.30 + r * .5, z), L, r, t, spin=sp)
    b.plank((x - .02, 2.40, 2.80), (x - .02, 2.40, 4.88), .11, .05, L, 'wood', 3, .008, wob=.05)
    for k, z in enumerate((2.24, 2.02, 1.80, 1.58, 1.36, 1.14, .92, .70)):                      # skewers in a row, long and short
        long = (.86, .92, .74, .88, .66, .90, .80, .70)[k]
        b.tube([(x + .02, 2.38, z), (x + .025, 2.36 - long, z)], [.007, .003], 4, 'iron')
        b.ring([(x + .02, 2.40 + .028 * math.sin(a), z + .028 * math.cos(a)) for a in np.linspace(0, TAU, 7)[:-1]], .005, 3, 'iron')
        b.plank((x - .08, 2.40, z), (x + .035, 2.415, z), .030, .030, UP, 'wood', 1, .004)     # on pegs: a rail on both sides of the post was a cross
    b.plank((x - .08, 2.38, .46), (x + .035, 2.395, .46), .034, .034, UP, 'wood', 1, .004)
    fan(b, (x + .02, 2.38, .46))
    for k, (z, r) in enumerate(((-.50, .16), (-.92, .21), (-1.40, .17), (-1.82, .13))):         # sieves over the mortar
        W.sieve(b, (x, 2.52 - .06 * (k % 2), z), L, r)
    b.plank((x - .02, 2.56, -2.24), (x - .02, 2.56, -.32), .11, .05, L, 'wood', 3, .008, wob=.05)
    W.peel(b, (x + .16, PLINTH + .05, -3.02), (x + .02, 2.52, -3.08), .32, L)
    W.peel(b, (x + .18, PLINTH + .05, -3.46), (x + .02, 2.74, -3.40), .38, L)
    W.board(b, (x + .12, PLINTH + .05, -3.92), (x + .02, 2, -3.92), .30, .62, n=L)
    W.board(b, (x + .16, PLINTH + .05, -4.28), (x + .02, 2, -4.24), .24, .50, tile='grey', n=L)
    for k in range(4):                                         # rolling pins
        z = -4.60 - .07 * k
        b.lathe([(.012, 0), (.014, .06), (.030, .07), (.032, .30), (.030, .52), (.014, .53), (.011, .59)], 7, (x + .10, PLINTH + .05, z), ('warm', 'wood', 'warm', 'grey')[k], .0, lean=(-.10, 0))


def fan(b, at):
    """a straw fan for the coals"""
    at = np.asarray(at, float)
    c = at - UP * .42
    b.tube([at, c + UP * .16], [.012, .010], 5, 'warm')
    a = np.linspace(-.9, math.pi + .9, 11)
    e = np.array([c + v3(.004, math.sin(t) * .17 * -1 + .02, math.cos(t) * .15) for t in a])
    for k in range(10):
        b.tris([[c + v3(.012, .02, 0), e[k + 1], e[k]]], [[(.1, .1), (.1 + .1 * math.cos(a[k + 1]), .1 + .1 * math.sin(a[k + 1])), (.1 + .1 * math.cos(a[k]), .1 + .1 * math.sin(a[k]))]], 'straw')


# ------------------------------------------------------------ where one buys
def counter(b):
    """one tree, sawn lengthwise: a slab as thick as a hand with its bark still on the customer's side, on two crates of beams"""
    cx, z0, z1, top = 3.88, -.72, 3.42, .95
    r = np.random.default_rng(6)
    n = 12
    zz = np.linspace(z0, z1, n)
    left = cx - .36 - .035 * np.sin(zz * 2.1 + .6) - .02 * np.sin(zz * 5.3)
    right = cx + .33 + .012 * np.sin(zz * 1.7)
    b.stop((cx, .475, (z0 + z1) / 2), (.34, .475, (z1 - z0) / 2))
    g = b.group()
    U = lambda x, z: np.stack([x - cx, z], -1)
    P = np.stack([np.stack([left, np.full(n, top), zz], 1), np.stack([(left + right) / 2, np.full(n, top + .0), zz], 1), np.stack([right, np.full(n, top), zz], 1)], 1)
    b.grid(P[::-1], U(P[..., 0], P[..., 2])[::-1], 'warm', g)
    e = np.stack([np.stack([left - .030, np.full(n, top - .055), zz], 1), np.stack([left, np.full(n, top - .11), zz], 1)], 1)
    P = np.stack([P[:, 0], e[:, 0], e[:, 1]], 1)
    b.grid(P, np.stack(np.meshgrid([0, .06, .13], zz), -1), 'bark', b.group(), flip=False)
    P = np.stack([np.stack([right, np.full(n, top - .11), zz], 1), np.stack([right, np.full(n, top), zz], 1)], 1)
    b.grid(P, np.stack(np.meshgrid([0, .11], zz), -1), 'wood')
    for k, f in ((0, False), (-1, True)):
        q = np.array([[(left[k], top - .11, zz[k]), (right[k], top - .11, zz[k])], [(left[k], top, zz[k]), (right[k], top, zz[k])]])
        b.grid(q, np.stack(np.meshgrid([0, .68], [.11, 0]), -1), 'end', flip=not f)
    P = np.stack([np.stack([left, np.full(n, top - .11), zz], 1), np.stack([right, np.full(n, top - .11), zz], 1)], 1)
    b.grid(P, U(P[..., 0], P[..., 2]), 'dark')
    # below: painted boards on the customer's side, open shelves on the other
    z = z0 + .16
    k = 0
    while z < z1 - .16:
        ww = min(r.uniform(.17, .27), z1 - .16 - z)
        if z1 - .16 - z - ww < .10:
            ww = z1 - .16 - z
        b.plank((cx - .245 + .006 * (k % 2), .07, z + ww / 2), (cx - .245 + .006 * (k % 2), top - .11, z + ww / 2), ww - .006, .03, R, 'green', 1, 0, 0, .03)
        z += ww
        k += 1
    b.plank((cx - .27, .07, z0 + .12), (cx - .27, .07, z1 - .12), .14, .06, R, 'wood', 4, .012)
    for z in (z0 + .10, .58, 2.10, z1 - .10):
        b.plank((cx + .03, 0, z), (cx + .03, top - .10, z), .50, .07, (0, 0, 1), 'wood', 1, .01)
    b.plank((cx + .04, .42, z0 + .12), (cx + .04, .42, z1 - .12), .46, .035, UP, 'wood', 3, .005)
    b.plank((cx + .04, .06, z0 + .12), (cx + .04, .06, z1 - .12), .46, .035, UP, 'wood', 3, .005)
    for z, rr, hh, t in ((-.30, .17, .24, 'copper'), (.22, .13, .30, 'iron'), (.92, .19, .20, 'copper'), (1.34, .12, .26, 'copper'), (1.78, .16, .22, 'iron'), (2.42, .19, .24, 'copper'), (2.94, .14, .30, 'copper')):
        W.pot(b, (cx + .06, .44, z), rr, hh, 1.2, t, t if hh < .25 else None)
    for z, rr, t in ((-.22, .19, 'iron'), (.30, .14, 'copper'), (1.06, .22, 'iron'), (1.62, .15, 'copper'), (2.50, .20, 'iron')):
        W.cauldron(b, (cx + .08, .08, z), rr, t, False)
    seesaw(b, (cx - .07, 0, 1.4), -math.pi / 2, top)
    b.mark('counter', (cx, top, 1.4), -90), b.mark('slate', (cx - .02, top, 2.36), -90), b.mark('bell', (cx - .10, top, 2.06), -90)
    # a cloth over its far end, and small things that sell themselves
    zc, wd = -.24, .52
    g = b.group()
    x = np.array([cx + .345, cx + .33, cx, cx - .37, cx - .415, cx - .42, cx - .425])
    y = np.array([top - .26, top + .008, top + .007, top + .008, top - .02, top - .22, top - .40])
    P = np.array([[(x[i] - .012 * (i > 3) * math.sin(k * 2.2), y[i] - .01 * (i in (0, 6)) * (k % 2), zc - wd / 2 + wd * k / 6) for i in range(7)] for k in range(7)])
    S = np.concatenate([[0], np.cumsum(np.hypot(np.diff(x), np.diff(y)))])
    b.grid(P, np.stack(np.meshgrid(S, np.linspace(0, wd, 7)), -1), 'indigo', g, flip=False)
    y = top + .012
    W.dallah(b, (cx - .02, y, -.40), .075, 2.6, 'copper')
    W.dallah(b, (cx - .16, y, -.17), .058, 2.9, 'copper')
    for k, (dx, dz) in enumerate(((.16, -.13), (.05, -.10), (.13, -.02))):
        b.bowl((cx + dx, y, dz), .038, .045, 'glaze', 9, .5, .005)
    W.kettle(b, (cx + .06, top, .46), .115, 2.7, 'copper', up=True)
    # a rack of little pans by size, by the street's end
    for k in range(5):
        r_ = .11 - .015 * k
        b.lathe([(r_ * .82, 0), (r_, .035), (r_ + .004, .036), (r_ - .004, .034), (r_ * .8, .006), (.001, .005)], 12, (cx + .05, top + .004 + .022 * k, 3.05), 'copper' if k % 2 == 0 else 'iron', .006)
        b.tube([(cx + .05 - r_ * .9, top + .034 + .022 * k, 3.05 + .02 * k), (cx + .05 - r_ - .12, top + .055 + .022 * k, 3.05 + .05 * k - .06)], [.008, .010], 4, 'iron')


def peg(b, x, y, z):
    b.plank((x - .015, y, z), (x - .085, y + .012, z), .030, .030, UP, 'wood', 1, .004)


def copper_wall(b):
    """behind the seller: two bays of dark green boards full of copper, one with rails, one with pegs; below them a long bench with shelves"""
    x = b.w - .04
    r = np.random.default_rng(31)
    bays = ((.17, 2.43), (2.77, 4.93))
    for k, (za, zc) in enumerate(bays):
        painted(b, x - .015, za, zc, PLINTH + .04, (3.30, 3.12)[k], R, 40 + k)
        b.plank((x - .02, (3.32, 3.14)[k], za), (x - .02, (3.32, 3.14)[k], zc), .10, .08, R, 'wood', 3, .012)
    n = R
    y1, y2 = (2.98, 2.74), (2.02, 1.78)
    big = (((.245, 'copper', .0), (.200, 'iron', .05), (.235, 'copper', -.03), (.165, 'copper', .0)), ((.150, 'copper', .04), (.215, 'copper', .0), (.180, 'iron', -.05), (.250, 'copper', .0)))
    small = (('ladle', .060, .40), ('skimmer', .075, .46), ('turner', .055, .42), ('ladle', .045, .34), ('fork', .06, .44), ('skimmer', .060, .38), ('ladle', .070, .43)), \
            (('skimmer', .070, .42), ('ladle', .050, .36), ('ladle', .065, .44), ('fork', .06, .40), ('turner', .050, .38), ('ladle', .038, .30))
    for k, (za, zc) in enumerate(bays):
        for y in (y1[k], y2[k]) if k == 0 else ():               # the second bay has pegs: rails on both sides of the post read as a cross through the hatch
            b.plank((x - .035, y, za + .02), (x - .035, y, zc - .02), .085, .05, n, 'wood', 3, .008, wob=.05)
        free = (zc - za - .12 - 2 * sum(q[0] for q in big[k])) / (len(big[k]) - 1)
        z = za + .06
        for rr, t, sp in big[k]:
            W.pan(b, (x - .06, y1[k] - .01, z + rr), n, rr, t, spin=sp, long=.62)
            if k: peg(b, x, y1[k], z + rr)
            z += 2 * rr + free
        z = za + .16
        for kind, rr, long in small[k]:
            W.spoon(b, (x - .06, y2[k] - .01, z), n, rr, long, kind, 'copper' if kind != 'fork' else 'iron', r.uniform(-.04, .04))
            if k: peg(b, x, y2[k], z)
            z += (zc - za - .32) / (len(small[k]) - 1)
    # the bench below: a board as deep as an arm on the stones, shelves with what is heavy
    b.plank((x - .32, .90, -.02), (x - .32, .90, 4.96), .58, .06, UP, 'warm', 5, .010, 0, .04)
    b.stop((x - .32, .465, 2.47), (.30, .465, 2.50))
    for z in (.02, 1.24, 2.60, 3.76, 4.92):
        b.plank((x - .32, 0, z), (x - .32, .88, z), .54, .07, (0, 0, 1), 'wood', 1, .010)
    for za, zc, y in ((.06, 1.20, .40), (1.28, 2.56, .46), (2.64, 3.72, .40), (3.80, 4.88, .46)):
        b.plank((x - .31, y, za), (x - .31, y, zc), .50, .035, UP, 'wood', 1, .005)
        b.plank((x - .31, .06, za), (x - .31, .06, zc), .50, .035, UP, 'wood', 1, .005)
    y = .93
    for z, what, rr, t in ((.30, 'pot', .19, 'copper'), (.80, 'kettle', .15, 'copper'), (1.24, 'dallah', .085, 'copper'), (1.60, 'pot', .15, 'iron'), (2.02, 'kettle', .19, 'copper'), (2.52, 'dallah', .10, 'copper'),
                             (2.92, 'pot', .21, 'copper'), (3.42, 'pot', .13, 'copper'), (3.80, 'kettle', .13, 'iron'), (4.24, 'pot', .17, 'copper'), (4.66, 'dallah', .075, 'copper')):
        at = (x - .27 + r.uniform(-.03, .03), y, z)
        if what == 'pot':
            W.pot(b, at, rr, rr * r.uniform(1.1, 1.5), r.uniform(1.2, 1.9), t, t if r.random() < .7 else None)
        elif what == 'kettle':
            W.kettle(b, at, rr, r.uniform(2.2, 4.0), t, up=r.random() < .5)
        else:
            W.dallah(b, at, rr, r.uniform(2.4, 3.6), t)
    for z, yy, rr, t in ((.36, .42, .17, 'copper'), (.86, .42, .15, 'iron'), (1.62, .48, .15, 'copper'), (2.16, .48, .17, 'copper'), (2.96, .42, .19, 'iron'), (3.44, .42, .13, 'copper'), (4.10, .48, .16, 'copper'), (4.56, .48, .14, 'copper')):
        W.pot(b, (x - .32, yy, z), rr, rr * 1.25, 1.5, t, t)
    for z, rr, t in ((.40, .20, 'iron'), (.94, .15, 'copper'), (1.70, .19, 'copper'), (2.26, .17, 'iron'), (3.16, .21, 'copper'), (4.30, .22, 'iron')):
        W.cauldron(b, (x - .32, .08, z), rr, t, False)


def corner_of_the_smith(b):
    """between counter and hearth: the stump the keeper works at, the bench, coal, water to quench"""
    kx, kz, _ = b.h['keeper']
    ax, az = kx + .07, kz - .92
    b.lathe([(.27, 0), (.245, .10), (.235, .55), (.24, .68), (.225, .70)], 13, (ax, 0, az), 'bark', .03)
    b.lathe([(.225, .70), (.001, .70)], 13, (ax, 0, az), 'end', .03)
    b.lathe([(.105, 0), (.10, .03), (.055, .06), (.05, .10), (.085, .14), (.095, .17), (.075, .195), (.001, .205)], 9, (ax, .70, az), 'iron', .01)
    b.drum((ax, .45, az), .26, .45)
    b.mark('work', (ax, .905, az), -90), b.mark('tool', (ax - .02, .705, az + .16), -90)
    # the real anvil on its block, with a strap of iron
    ax, az = 4.45, -2.35
    b.lathe([(.32, 0), (.29, .10), (.28, .52), (.27, .56)], 13, (ax, 0, az), 'bark', .03)
    b.lathe([(.27, .56), (.001, .56)], 13, (ax, 0, az), 'end', .03)
    b.lathe([(.283, .40), (.293, .405), (.293, .455), (.283, .46)], 13, (ax, 0, az), 'iron', .0)
    W.anvil(b, (ax, .555, az), .5, 1.12)
    W.hammer(b, (ax - .02, .822, az + .16), (ax + .20, .845, az - .06), .045, n=UP)
    b.drum((ax, .42, az), .31, .42)
    # quenching trough: half a tree, water in it
    tx, tz = 4.55, -3.72
    q = Bag(8)
    a = np.linspace(math.pi, TAU, 8)
    out = np.stack([np.cos(a) * .27, .33 + np.sin(a) * .27], 1)
    P = np.array([[(x, y, z) for x, y in out] for z in (-.62, .62)])
    q.grid(P, np.stack(np.meshgrid(a * .27, [0, 1.24]), -1), 'bark', q.group(), flip=True)
    q.grid(P * [.84, 1, 1] + [0, .03, 0], np.stack(np.meshgrid(a * .27, [0, 1.24]), -1), 'wood', q.group(), flip=False)
    for z, f in ((-.62, True), (.62, False)):
        i = np.array([(0, k, k + 1) for k in range(1, 7)])
        c = np.concatenate([out, np.full((8, 1), z)], 1)
        q.tris(c[i if not f else i[:, ::-1]], out[i if not f else i[:, ::-1]], 'end')
        q.plank((-.25, .335, z * .95), (.25, .335, z * .95), .10, .02, UP, 'end')
    for s in (-1, 1):
        q.plank((s * .245, .335, -.62), (s * .245, .335, .62), .05, .02, UP, 'wood')
    q.grid(np.array([[(-.22, .27, .58), (.22, .27, .58)], [(-.22, .27, -.58), (.22, .27, -.58)]]), np.stack(np.meshgrid([0, .44], [0, 1.16]), -1), 'iron')
    b.take(q, place((tx, 0, tz), .10))
    b.stop((tx, .18, tz), (.28, .18, .64), .10)
    W.tongs(b, (tx - .27, .42, tz + .24), R, .46)
    # coal in the corner behind boards
    x0, z1 = 5.42, -3.55
    b.plank((x0, .24, -b.d + .14), (x0, .24, z1), .46, .05, R, 'wood', 2, .008)
    b.plank((x0 + .02, .22, z1), (b.w - .14, .22, z1), .42, .05, B, 'wood', 2, .008)
    b.plank((x0, 0, z1), (x0, .62, z1), .10, .10, R, 'wood', 1, .012)
    X, Z = np.meshgrid(np.linspace(x0 + .02, b.w - .12, 8), np.linspace(-b.d + .12, z1 - .02, 8))
    f = (X - x0) / (b.w - x0) * .55 + (z1 - Z) / (z1 + b.d) * .55
    Y = .26 + .62 * f + .07 * SOFT(np.stack([X, X * 0, Z], -1), .2)
    b.grid(np.stack([X, Y, Z], -1)[::-1], np.stack([X, Z], -1)[::-1], 'coal', 0)
    lumps(b, (x0 + .80, .52, -4.32), .66, .60, .16, 34, 9, size=(.06, .12))
    b.stop(((x0 + b.w) / 2, .35, (-b.d + z1) / 2), ((b.w - x0) / 2, .35, (z1 + b.d) / 2))
    b.tube([(x0 + .22, .34, z1 + .20), (x0 + .34, .95, z1 - .02), (x0 + .44, 1.42, z1 - .20)], [.020, .017, .020], 6, 'warm')
    b.plank((x0 + .215, .36, z1 + .21), (x0 + .15, .04, z1 + .33), .24, .012, (.2, .3, .9), 'iron', ends='iron')
    # the workbench under the right wall: a pot that is half mended, a row of hammers over it
    x = b.w - .04
    za, zc = -3.32, -.34
    b.plank((x - .36, .885, za), (x - .36, .885, zc), .66, .09, UP, 'warm', 4, .012, -.01, .05)
    b.stop((x - .36, .465, (za + zc) / 2), (.33, .465, (zc - za) / 2))
    for z in (za + .20, zc - .20):
        for s in (-1, 1):
            b.plank((x - .36 + s * .24, .85, z), (x - .36 + s * .28, 0, z), .13, .12, (0, 0, 1), 'wood', 1, .015)
    b.plank((x - .36, .26, za + .1), (x - .36, .26, zc - .1), .50, .04, UP, 'wood', 2, .005)
    b.crate((x - .36, .28, za + .55), (.22, .26, .26), .05, straw=False)
    for k in range(9):
        b.tube([(x - .50 + .035 * k, .34, za + .42 + .03 * (k * 5 % 7)), (x - .47 + .03 * k, .74 + .05 * (k * 3 % 4), za + .50 + .02 * k)], .011, 4, 'iron')
    W.cauldron(b, (x - .36, .28, zc - .55), .24, 'copper', False)
    W.pot(b, (x - .36, .28, -1.75), .20, .28, 0, 'iron', 'copper')
    y = .932
    m = place((x - .40, y + .20, -1.85), .4, 1.25)              # it lies on its side in a nest of cloth, one sees the bright patch
    q = Bag(12)
    q.lathe([(.18, 0), (.21, .05), (.215, .30), (.225, .31), (.205, .31), (.195, .05), (.001, .04)], 15, (0, -.16, 0), 'copper', .02)
    q.lathe([(.075, 0), (.070, .010), (.001, .012)], 7, (0, .02, .205), 'iron', .08, axis=(0, 0, 1))
    b.take(q, m)
    b.heap((x - .40, y, -1.80), .30, .26, .06, 'linen', 5, 11, 3, .03)
    W.hammer(b, (x - .58, y + .03, -1.26), (x - .30, y + .05, -1.42), .040, n=UP)
    for k in range(3):
        b.lathe([(.10 - .02 * k, 0), (.102 - .02 * k, .008), (.001, .010)], 9, (x - .52 + .03 * k, y + .010 * k, -.86 + .02 * k), ('copper', 'iron', 'copper')[k], .05)
    b.jar((x - .18, y, -2.62), .075, .15, 'clay', 9), b.jar((x - .22, y, -2.84), .06, .11, 'iron', 9)
    b.lathe([(.05, 0), (.052, .12), (.044, .12), (.042, .02), (.001, .02)], 9, (x - .16, y, -1.02), 'warm', .02)
    for k in range(5):                                         # punches in a wooden cup
        a = TAU * k / 5
        b.tube([(x - .16 + .02 * math.cos(a), y + .03, -1.02 + .02 * math.sin(a)), (x - .16 + .04 * math.cos(a), y + .20 + .02 * (k % 3), -1.02 + .045 * math.sin(a))], .007, 4, 'iron')
    b.plank((x - .03, 1.78, -2.52), (x - .03, 1.78, zc - .16), .10, .06, R, 'wood', 3, .008, wob=.05)      # begins at the post: going on behind it, it was a cross
    for k, (z, h_, s) in enumerate(((-3.02, .34, .050), (-2.82, .30, .038), (-2.38, .38, .062), (-2.19, .28, .034), (-2.02, .32, .046))):      # heads up, they lie on two nails
        W.hammer(b, (x - .10, 1.82 - h_, z), (x - .085, 1.86, z), s, n=R)
        if z < -2.6:
            peg(b, x, 1.80, z - .035), peg(b, x, 1.80, z + .035)
    for z in (-1.80, -1.56):
        W.tongs(b, (x - .06, 1.80, z), R, .52)
    W.lid(b, (x - .06, 1.80, -1.18), R, .15), W.lid(b, (x - .06, 1.80, -.80), R, .19, 'iron')
    W.coil(b, (x - .10, 2.62, -1.5), .20, 'iron', 2, .012, R), W.coil(b, (x - .10, 2.58, -2.4), .16, 'copper', 3, .009, R)
    b.plank((x - .02, 2.80, -2.68), (x - .02, 2.80, -1.18), .08, .05, R, 'wood', 2, .008)


# ------------------------------------------------------------ shelves, corners, overhead
def shelves(b):
    """on the back wall under the loft: what one needs every day, from jugs to baskets. Each of the two halves has its boards at heights of its own"""
    z = -b.d + .30
    r = np.random.default_rng(17)
    xs = (-4.30, -2.86, -1.52)
    for x in xs:
        b.plank((x, 0, z), (x, 2.62, z), .42, .06, L, 'wood', 2, .010, wob=.04)
    rows = ((.44, .92, 1.42, 1.94, 2.44), (.52, 1.06, 1.60, 2.08, 2.56))
    b.stop(((xs[0] + xs[2]) / 2, 1.3, z), ((xs[2] - xs[0]) / 2 + .03, 1.3, .22))
    for k in range(2):
        a, c = xs[k] + .03, xs[k + 1] - .03
        for y in rows[k]:
            b.plank((a, y, z), (c, y, z), .40, .035, UP, 'warm' if y < 2 else 'wood', 2, .006, -.006, .05)
    def jug(x, y, s, t):
        b.jar((x, y, z), s, s * 2.2, t, 10, .5, .62, ears=1, turn=r.uniform(0, 6))
    def crock(x, y, s, t):
        b.jar((x, y, z), s, s * 1.7, t, 11, .80, .84, lid='warm', turn=r.uniform(0, 6))
    def pot(x, y, s, t):
        W.pot(b, (x, y, z), s, s * 1.2, r.uniform(-.4, .4), t, t if r.random() < .6 else 'iron')
    def bowls(x, y, s, t):
        for i in range(3):
            b.bowl((x + .006 * i, y + .030 * i, z + .01 * i), s, s * .75, t, 11, .5, .010)
    def basket(x, y, s, t):
        b.basket((x, y, z), s, s * 1.1, 11, 'wicker')
    def cauldron(x, y, s, t):
        W.cauldron(b, (x, y, z), s, t, True)
    def kettle(x, y, s, t):
        W.kettle(b, (x, y, z), s, r.uniform(-2.2, -.9), t, up=True)
    what = {(0, 0): ((crock, .19, 'clay'), (cauldron, .19, 'iron'), (crock, .17, 'clay')), (0, 1): ((jug, .10, 'clay'), (jug, .12, 'iron'), (jug, .09, 'clay'), (bowls, .11, 'warm')), (0, 2): ((bowls, .12, 'clay'), (pot, .13, 'copper'), (bowls, .10, 'warm'), (jug, .09, 'clay')),
            (0, 3): ((kettle, .11, 'copper'), (kettle, .13, 'iron'), (jug, .10, 'clay')), (0, 4): ((basket, .19, 0), (crock, .13, 'clay'), (basket, .16, 0)),
            (1, 0): ((basket, .20, 0), (crock, .18, 'clay'), (pot, .16, 'iron')), (1, 1): ((pot, .14, 'copper'), (bowls, .12, 'warm'), (jug, .10, 'clay'), (jug, .08, 'iron')), (1, 2): ((jug, .11, 'clay'), (bowls, .10, 'clay'), (crock, .11, 'iron'), (jug, .09, 'clay')),
            (1, 3): ((pot, .13, 'copper'), (pot, .10, 'iron'), (kettle, .11, 'copper')), (1, 4): ((basket, .17, 0), (basket, .15, 0), (jug, .12, 'clay'))}
    for (k, i), line in what.items():
        a, c = xs[k] + .05, xs[k + 1] - .05
        full = sum(2 * s for _, s, _ in line)
        gap = (c - a - full) / (len(line) + 1)
        x = a + gap
        for f, s, t in line:
            f(x + s, rows[k][i] + .018, s, t)
            x += 2 * s + gap
    for x, s, t in ((-3.98, .21, 'clay'), (-3.42, .24, 'clay'), (-2.46, .22, 'clay'), (-1.92, .19, 'clay')):      # on the floor the big ones
        b.jar((x, .0, z), s, min(.40, s * 1.7), t, 12, .70, .78, lid='warm' if x > -3 else None)
    # a ladder, for what stands on top
    p, q = v3(-2.02, 0, -3.98), v3(-1.96, 2.90, -4.62)
    for s in (-.21, .21):
        b.tube([p + v3(s, 0, 0), (p + q) / 2 + v3(s * .95, 0, .01), q + v3(s * .88, 0, 0)], [.032, .028, .030], 6, 'warm')
    for k in range(9):
        m = p + (q - p) * (k + .8) / 9.6
        b.tube([m - v3(.20, 0, 0), m + v3(.20, 0, 0)], .016, 5, 'wood')
    b.stop((-2.0, .7, -4.18), (.24, .7, .22))
    # the loft over it: joists on the beams, boards, and what waits there for its day
    h = b.h['high']
    y = h + .20
    x0, x1 = -b.w + .02, .35
    n = 23
    for k in range(n):
        x = x0 + (k + .5) * (x1 - x0) / n
        b.plank((x, y, -b.d + .02), (x, y, -2.42 - b.r.uniform(0, .10)), (x1 - x0) / n - .008, .04, UP, ('wood', 'dark', 'wood', 'grey')[int(b.r.integers(4))], 2, 0, 0, .04)
    y += .02
    b.barrel((-1.05, y, -3.05), .30, .74, 12, open_=False), b.barrel((-1.72, y, -3.20), .26, .64, 12, full='straw', heap=.16)
    b.crate((-2.55, y, -2.98), (.42, .34, .30), .12, slats=2)
    b.basket((-2.62, y + .10, -2.98), .20, .30, 11)
    b.crate((-3.60, y, -3.05), (.46, .40, .32), -.10, slats=2, straw=True), b.crate((-3.55, y + .41, -3.08), (.36, .28, .28), .20, slats=2)
    W.cauldron(b, (-4.52, y, -3.02), .34, 'iron', True)
    b.sack((-5.20, y, -3.0), .26, .52, 'straw', .12, 4), b.sack((-5.68, y, -3.3), .24, .46, 'straw', .10, 5)
    W.rolled(b, (-.28, y, -3.10), .15, .95, 'wool', math.pi / 2 - .1), W.rolled(b, (-.30, y + .28, -3.12), .13, .90, 'linen', math.pi / 2 + .06)
    b.basket((-3.05, y, -2.72), .17, .20, 10, handle=.16)


def by_the_gate(b):
    d = b.d
    # right of the gate, before the counter: wooden bowls in stacks on a turned table
    tx, tz = 2.55, d - .72
    b.lathe([(.44, .68), (.46, .70), (.45, .745), (.43, .755), (.001, .752)], 17, (tx, 0, tz), 'warm', .012)
    b.lathe([(.24, 0), (.22, .05), (.10, .12), (.07, .26), (.10, .46), (.16, .69)], 10, (tx, 0, tz), 'wood', .02)
    b.drum((tx, .377, tz), .45, .377)
    for id_, px, pz in (('bowls', tx - .20, tz - .10), ('bowls_2', tx + .17, tz + .04)):         # the game puts the bowls there, and a tag leans on each pile
        a = math.radians(195)
        b.mark('pile_' + id_, (px, .756, pz), 0), b.mark('tag_' + id_, (px + math.sin(a) * .104, .756 + .056, pz + math.cos(a) * .104), 195)
    b.mark('price_bowls', (tx - .25, .756, tz - .31), 195), b.mark('price_bowls_2', (tx + .12, .756, tz - .25), 195)
    # below the hatch: crates with what has just come in
    b.crate((3.75, 0, d - .42), (.38, .34, .24), .06)
    for k, (x, r, t) in enumerate(((3.58, .11, 'copper'), (3.84, .13, 'iron'))):
        W.kettle(b, (x, .10, d - .42), r, 1. + k * 2, t)
    b.stop((3.75, .20, d - .42), (.38, .20, .24))
    W.cauldron(b, (4.55, 0, d - .46), .27, 'iron')
    b.drum((4.55, .22, d - .46), .27, .22)
    # left of the gate: a barrel of handles and brooms, sacks of charcoal, a wheel that waits for its cart
    bx, bz = -2.42, d - .50
    b.barrel((bx, 0, bz), .27, .68, 13, 'wood', hoops=(.12, .30, .72, .88), belly=1.10)
    b.drum((bx, .34, bz), .30, .34)
    r = np.random.default_rng(8)
    for k in range(8):
        a = TAU * k / 8 + .2
        o = v3(math.cos(a), 0, math.sin(a))
        L_ = r.uniform(1.05, 1.5)
        b.tube([v3(bx, .12, bz) - o * .10, v3(bx, .12 + L_ * .5, bz) + o * .06, v3(bx, .12 + L_, bz) + o * (.20 + .03 * (k % 3))], [.016, .014, .015], 5, ('warm', 'grey', 'wood')[k % 3])
    for x, z, rr, h_, s in ((-3.12, d - .46, .27, .56, 1), (-3.70, d - .42, .25, .50, 2), (-3.36, d - .98, .24, .46, 3)):
        b.sack((x, 0, z), rr, h_, 'coal', .10, s, turn=s)
        lumps(b, (x, h_ * .84, z), rr * .62, rr * .62, .08, 9, s, size=(.04, .07))
        b.drum((x, h_ / 2, z), rr, h_ / 2)
    wheel(b, (-4.32, .56, d - .22), .55, 0.)
    b.stop((-4.32, .5, d - .22), (.42, .5, .10))
    # first thing inside: a low bench with the baskets one takes along. The game puts the lent one on `basket`
    x, z0, z1, y = -2.44, 2.98, 4.22, .40
    b.plank((x, y - .03, z0), (x, y - .03, z1), .42, .06, UP, 'warm', 3, .008, wob=.05)
    for z in (z0 + .16, z1 - .16):
        for s in (-1, 1):
            b.plank((x + s * .11, y - .05, z), (x + s * .15, 0, z), .07, .07, (0, 0, 1), 'wood', 1)
    b.stop((x, y / 2, (z0 + z1) / 2), (.22, y / 2, (z1 - z0) / 2))
    b.mark('basket', (x, y, z0 + .34), 90)
    for k in range(4):                                         # one in the other, none quite straight
        b.basket((x + .010 * (-1) ** k, y + .075 * k, z1 - .30 + .008 * k), .185 - .002 * k, .20, 11, flare=1.22, squash=(1., 1.18), turn=.3 * k)


def overhead(b):
    """what hangs from the beams: pots nobody has bought yet, baskets, bundles"""
    h, ridge, w = b.h['high'], b.h['ridge'], b.w
    y = h - .16
    r = np.random.default_rng(5)
    def hangs(x, z, kind, s, t, down):
        top = v3(x, y, z)
        at = top - UP * down
        if kind == 'cauldron':
            W.cauldron(b, at, s, t, True)
            e = [v3(k * s * 1.0, s * 1.36, 0) for k in (-1, 1)]
        elif kind == 'basket':
            b.basket(at, s, s * .9, 11, handle=None)
            e = [v3(math.cos(a) * s, s * .9, math.sin(a) * s) for a in (.3, .3 + TAU / 3, .3 + 2 * TAU / 3)]
        else:
            W.pot(b, at, s, s * 1.25, .3, t)
            e = [v3(k * (s + .06), s * 1.05, 0) for k in (-1, 1)]
        for q in e:
            b.rope(at + q, top + q * [.25, 0, .25] + UP * .02, 0, .010, 1)
    for a in ((-2.62, 2.6, 'cauldron', .34, 'copper', 1.02), (-1.75, 2.62, 'pot', .24, 'iron', .72), (2.48, 2.6, 'basket', .26, 0, .74), (1.72, 2.58, 'pot', .29, 'copper', .88), (-2.75, .0, 'pot', .22, 'copper', .64), (-3.42, .02, 'basket', .24, 0, .70),
              (1.62, .0, 'cauldron', .30, 'iron', .86), (2.42, .02, 'pot', .20, 'copper', .60), (.55, -2.62, 'pot', .21, 'iron', .62), (-2.35, -2.58, 'basket', .22, 0, .60), (-3.05, -2.6, 'cauldron', .25, 'copper', .74), (5.3, -2.6, 'cauldron', .30, 'copper', .80), (5.2, .0, 'basket', .28, 0, .70)):
        hangs(*a)
    # and higher, over two poles from frame to frame, long things that were put away
    for x, yy in ((1.9, 4.55), (2.6, 4.60), (-1.7, 4.60)):
        b.tube([(x, yy, -.3), (x + .02, yy + .02, 1.3), (x, yy, 2.9)], [.05, .045, .05], 6, 'bark')
    for x in (1.85, 2.62):
        b.rope((x, 4.6, .02), (x - .05, 6.4, .0), 0, .012, 1), b.rope((x, 4.6, 2.58), (x - .05, 6.4, 2.6), 0, .012, 1)
    b.rope((-1.7, 4.62, .02), (-1.72, 6.9, .0), 0, .012, 1), b.rope((-1.7, 4.62, 2.58), (-1.72, 6.9, 2.6), 0, .012, 1)
    W.rolled(b, (2.24, 4.64, 1.0), .17, .85, 'wool', math.pi / 2), W.rolled(b, (2.24, 4.64, 2.0), .14, .85, 'linen', math.pi / 2 + .1)


def lights(b):
    y = b.h['high'] - .16
    for at, k in (((3.55, 2.30, 2.6), 1.45), ((3.50, 2.36, .0), 1.35), ((-.62, 2.42, .0), 1.55), ((-4.15, 2.34, 2.6), 1.40), ((-4.20, 2.40, .0), 1.35), ((-2.0, 2.40, -2.6), 1.40), ((6.05, 2.62, -.02), 1.25)):
        lantern(b, at, k, y - at[1])
    power = (4.6, 3.6, 4.4, 4.4, 4.0, 4.6, 4.2)
    b.lamps += [Lamp(b.marks['lamp_%d' % k][0], q) for k, q in enumerate(power)]
    fx, fz = FORGE
    b.lamps.append(Lamp((fx, 1.22, fz + .10), 6.0, .26, 'ember'))


# ------------------------------------------------------------ what answers when one walks by
def swinging(b):
    """a row of small things on a pole over the gate, just above the hoods, and one along the counter. Each is a piece of its own that hangs from its
    nail, the game lets it swing (game/village/gear/gear.gd). extra goes into gear.json"""
    b.extra = dict(swings={})
    b.pieces = {'Bellows': (bellows_part(), 'bellows'), 'Pedal': (pedal_part(), 'pedal')}
    z, y = b.d - .52, 3.04
    b.tube([(-1.92, y + .03, z), (-.6, y + .012, z), (.7, y + .014, z), (1.92, y + .03, z)], [.036, .032, .033, .037], 7, 'bark')
    for x in (-1.93, 1.93):                                    # it lies in two forks on the gate's posts
        b.plank((x, y - .05, b.d - .20), (x, y - .05, z - .07), .09, .08, UP, 'wood', 1, .012)
    gate = ((-1.62, 'lid', .115, .22, 'copper'), (-1.22, 'spoon', .060, .58, 'copper'), (-.84, 'cup', .070, .46, 'copper'), (-.42, 'lid', .090, .34, 'iron'), (.02, 'skimmer', .078, .62, 'copper'),
            (.44, 'cup', .055, .38, 'iron'), (.82, 'lid', .120, .24, 'copper'), (1.24, 'spoon', .070, .52, 'copper'), (1.60, 'cup', .062, .44, 'copper'))
    cx, zz, yy = 3.92, (2.72, 5.0), 2.72
    b.tube([(cx, yy + .02, 2.60), (cx + .01, yy, 3.8), (cx, yy + .02, 5.12)], [.034, .030, .034], 7, 'bark')
    b.plank((cx, yy - .04, b.d + .0), (cx, yy - .04, b.d - .16), .10, .09, UP, 'wood', 1, .012)
    b.rope((cx, yy + .03, 2.62), (cx, b.h['high'] - .1, 2.6), 0, .012, 1)
    by = ((2.92, 'skimmer', .085, .50, 'copper'), (3.24, 'spoon', .065, .44, 'copper'), (3.58, 'lid', .125, .20, 'copper'), (3.94, 'spoon', .055, .52, 'iron'), (4.28, 'cup', .065, .40, 'copper'), (4.60, 'lid', .10, .26, 'iron'))
    for k, (at, what, r, long, tile) in enumerate([((x, y - .02, z), *q) for x, *q in gate] + [((cx, yy - .02, z_), *q) for z_, *q in by]):
        q = Bag(50 + k)
        n = B if k < len(gate) else R
        q.tube([(0, .045, 0), (0, .0, 0), (0, -long * .45, 0)], .006, 4, 'rope')
        q.ring([v3(0, .010 + .034 * math.sin(a), 0) + np.cross(UP, n) * 0 + n * .034 * math.cos(a) for a in np.linspace(0, TAU, 8)[:-1]], .006, 4, 'rope')
        low = v3(0, -long * .45, 0)
        if what == 'lid':
            W.lid(q, low, n, r, tile, 12)
            q.lathe([(.001, 0), (r * .97, -.002)], 12, low - UP * r * .96, tile, 0, axis=n, inside=True)
        elif what == 'cup':
            W.pot(q, low - UP * r * 1.9, r, r * 1.5, 0, tile, None, False, 11)
            a = np.linspace(0, math.pi, 6)
            q.tube(np.stack([np.cos(a) * r, -r * .4 - r * 1.5 * .0 + np.sin(a) * r * .55 - r * .10, 0 * a], 1) + low, .006, 4, 'iron')
        else:
            W.spoon(q, low, n, r, long * .62 + .08, 'ladle' if what == 'spoon' else what, tile)
            if what == 'spoon':
                c = low - UP * (long * .62 + .08)
                q.lathe([(.001, .001), (r * .62, r * .10), (r * .96, r * .45), (r, r * .74)], 10, c, tile, 0, axis=n, inside=False)
        name = 'Swing_%d' % k
        b.mark(name.lower(), at, 0)
        b.pieces[name] = (q, name.lower())
        b.extra['swings'][name] = [round(long * 1.07 + r, 3), tile, 0 if k < len(gate) else 1]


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

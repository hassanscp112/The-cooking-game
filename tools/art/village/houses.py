"""The houses of the village, each one by hand. All of them wear their roof like a hood: straw pulled low over the door. A house's own frame: see layout.json."""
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


def butcher(h):
    """the cold house: thick field stone half dug into the slope, a sod of grass for a hood, pulled down so far that no sun comes in"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.15, 1.95, 1.15, .55, .42, 1.75, .25, .0, (1.5, -.1, .4), .10, .12), 15, 17, .40, .07, 3)
    r.put(p['grass'], p['earth']), r.hem(p['straw'], .17)
    hangs(p, r)
    rect_walls(p['field'], h, r.under, None, False, low=-1.6, jambs=p['field'])
    stack(p['field'], (w - .7, -d + .9), 3.0, 4.75, .46, .32, 5, (.1, -.05))
    p.smoke.append([up3(w - .6, 4.75, -d + .85), .45])
    post(p['beam'], up3(-w - .20, -.05, d + .60), up3(-w - .10, 2.35, d + .42), .11, 1)
    post(p['beam'], up3(w + .18, -.6, d + .60), up3(w + .08, 2.35, d + .42), .12, 2)
    p.stops += [[up3(-w - .20, 0, d + .60), .13, None], [up3(w + .18, 0, d + .60), .14, None]]
    beam(p['pale'], up3(2.10, .86, d + .22), up3(.10, .86, d + .22), .46, .08)      # the board of the hatch
    beam_box(p['beam'], up3(1.1, 2.24, d + .02), [1, 0, 0], [0, 1, 0], [0, 0, 1], [2.3, .20, .16])
    beam_box(p['beam'], up3(-1.55, 2.47, d + .02), [1, 0, 0], [0, 1, 0], [0, 0, 1], [2.0, .24, .18])
    lantern(p, up3(-.32, float(r.inn[0, 9][1]) - .18, d + .62))
    slab(p['stone'], up3(-1.55, -.02, d + .45), [1.9, .16, .9])
    flap(p, h, 'blue', 4), leaves_of_the_door(p, h, 'blue', -2.3, -.8, 2.35, 5)
    p.stops.append([up3(w + .42, 0, -.325), .36, None])
    stone_channel(p, up3(-w - .08, .98, -.325), up3(-w + .47, .95, -.325)), stone_channel(p, up3(w - .3, .86, -.325), up3(w + .75, .80, -.325))
    # the sign: a cleaver as long as an arm, cut out of a board
    e = bracket(p, up3(-2.75, 2.62, d), .80)
    m = e - [0, .16, 0]
    rope(p, e, m, 0., .009, n=2)
    beam_box(p['pale'], m - [0, .19, 0], [0, 1, 0], [0, 0, 1], [1, 0, 0], [.38, .075, .05], ONE * [.6, 1, 1, 1])
    b = [[0, -.36, -.06], [0, -.40, .30], [0, -.94, .28], [0, -1.0, -.10], [0, -.40, -.11]]
    for sg in (-1, 1):
        for i in (1, 2, 3):
            q = np.array([b[0], b[i], b[i + 1]], float) * [1, 1, 1] + m + [.022 * sg, 0, 0]
            q = q if np.cross(q[1] - q[0], q[2] - q[0])[0] * sg > 0 else q[::-1]
            p['stone'].tris([q], [q[:, [2, 1]] / 2.], [np.tile(ONE, (3, 1))])
    for i in range(1, 5):
        u, v = np.array(b[i % 5], float) + m, np.array(b[(i + 1) % 5], float) + m
        quad(p['stone'], [u - [.022, 0, 0], u + [.022, 0, 0], v + [.022, 0, 0], v - [.022, 0, 0]], [[0, 0], [.02, 0], [.02, .2], [0, .2]], ONE * [.8, 1, 1, 1], (u + v) / 2 - m + [0, .68, -.09])
    # the grindstone: its owner whets the cleaver out here when nobody comes
    x, z = 2.62, d + .52
    for sg in (-1, 1):
        beam_box(p['beam'], up3(x + sg * .17, .24, z), [0, 1, 0], [1, 0, 0], [0, 0, 1], [.66, .09, .16])
    slab(p['wood'], up3(x, .10, z), [.30, .09, .62])
    a = np.linspace(0, 2 * np.pi, 15)
    e = np.stack([0 * a, np.sin(a), np.cos(a)], 1) * .31 + up3(x, .56, z)
    for i in range(14):
        quad(p['stone'], [e[i] - [.06, 0, 0], e[i] + [.06, 0, 0], e[i + 1] + [.06, 0, 0], e[i + 1] - [.06, 0, 0]], [[0, i * .06], [.06, i * .06], [.06, i * .06 + .06], [0, i * .06 + .06]], ONE, e[i] - up3(x, .56, z))
    turned_disc(p['stone'], up3(x + .06, .56, z), .31, 14, (1, 0, 0)), turned_disc(p['stone'], up3(x - .06, .56, z), .31, 14, (-1, 0, 0))
    p.stops.append([up3(x, 0, z), .40, .86])
    bucket(p, up3(2.18, .0, d + .86), .15, .26, 2)
    # a fleece airs over a pole at the sunny wall
    a, b = up3(w + .62, 1.62, 1.55), up3(w + .66, 1.60, -.02)
    for q in (a, b):
        post(p['bark'], q * [1, 0, 1] - [0, .5, 0], q + [0, -.02, 0], .05, int(q[2] * 10) + 40, 6)
        p.stops.append([q * [1, 0, 1], .10, None])
    p.stops.extend([(a + (b - a) * k) * [1, 0, 1], .16, None] for k in (.2, .4, .6, .8))
    beam(p['bark'], a + [0, 0, .03], b - [0, 0, .03], .07)
    for sg, long in ((1, .88), (-1, .72)):
        craft.fleece(p, (a + b) / 2 + [sg * .05, .05, .02], (0, 0, 1), 1.05, long, 6 + sg, (sg, 0, 0))
    barrel(p, up3(-w - .52, .0, .95), .30, .74, 'stone', 3, False)
    # what grows on the sod, and what climbs out of the slope
    g = np.random.default_rng(31)
    for k in range(34):
        u, v = .06 + .78 * g.random(), g.uniform(-.86, .86)
        q, n = r.on(u, v)
        kind = [(plants.DAISY, .55, .34), (plants.WEED, .5, .30), (plants.FLAT, .5, .26), (plants.POPPY, .5, .34)][int(g.random() * 3.3)]
        clump(p['@'], kind[0], q, kind[1] * (.8 + .5 * g.random()), kind[2] * (.8 + .5 * g.random()), g.random() * 3, 2, k, .5)
    grass_on(p, r, 150, 32)
    climber_on(p, plants.IVY, up3(w, 2.0, -1.0), (0, 0, -1), (1, 0, 0), 1.9, 2.1, 3)
    climber_on(p, plants.IVY, up3(-w, 2.1, .55), (0, 0, 1), (-1, 0, 0), 1.6, 1.5, 4)
    return p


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


def grocery(h):
    """an old tree grows out of its roof, vegetables grow on it"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.30, 3.0, 1.75, .65, .5, 1.28, -.35, .05, (2.2, .55, -.9), .45, .06, .22, .10), 21, 19, .32, .06, 7)
    r.thatch(p, rows=5, seed=7), r.hem(p['straw'])
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, None, False, jambs=p['beam'], foot=p['field'])
    for x in (-3.44, -1.25, .35, 3.05, 3.42):                      # uprights only, nothing crosses them
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(r.under(x, d)) + .05, d + .02), .17, .09)
    beam(p['pale'], up3(2.95, .86, d + .24), up3(.45, .86, d + .24), .50, .08)
    slab(p['stone'], up3(-2.15, -.03, d + .45), [1.9, .16, .9])
    lantern(p, up3(-.45, 2.95, d + .75), 1.1)
    post(p['iron'], up3(-.45, 2.94, d + .75), up3(-.45, float(r.under(-.45, d + .75)), d + .75), .012, 1, 4)
    flap(p, h, 'green', 8), leaves_of_the_door(p, h, 'green', -2.9, -1.4, 2.35, 9, (2.2, 2.97))
    p.stops.append([up3(.6, .10, d + 1.05), up3(2.7, .10, d + 1.05), .32])
    for x, y, fill, many, big, turn, k in ((.78, .02, 'cabbage', 4, .12, .06, 1), (1.62, .0, 'onion', 16, .060, -.05, 2), (2.46, .03, 'turnip', 13, .070, .08, 3)):      # this morning's crates, tipped so that one sees into them
        slab(p['pale'], up3(x, y + .02, d + .90), [.62, .10, .10], turn, ONE * [.7, 1, 1, 1])
        crate(p, up3(x, y + .07, d + 1.05), (.72, .27, .52), turn, fill, many, big, k, .16)
    # the biggest pumpkin of the year is the sign of the house, and nobody may buy it
    pumpkin(p, up3(3.52, -.05, d + .78), .43, 5), pumpkin(p, up3(3.02, -.03, d + .62), .22, 6), pumpkin(p, up3(3.86, -.05, d + 1.20), .19, 7)
    p.stops.append([up3(3.5, 0, d + .78), .50, .55])
    # and over the door hangs a carrot out of wood, as long as a leg
    e = bracket(p, up3(-3.06, 2.72, d + .06), .82)
    m = e - [0, .12, 0]
    rope(p, e, m, 0., .009, n=2)
    tube(p['plaster:pumpkin'], [m, m - [0, .03, 0], m - [0, .16, 0], m - [0, .45, .01], m - [0, .78, .03], m - [0, .98, .05]], [.05, .115, .135, .105, .058, .008], 8, 2., craft.plain, .05, 3)
    for k in range(5):
        a = 1.257 * k
        o = up3(np.cos(a), 0, np.sin(a))
        tube(p['green'], [m, m + o * .05 + [0, .09, 0], m + o * .16 + [0, .13, 0]], [.018, .030, .004], 4, 2., craft.plain)
    # strings of what keeps through the winter, along the edge over the hatch
    for k, (x, kind, long) in enumerate(((.62, 'onion', .52), (.98, 'chilli', .44), (2.55, 'garlic', .50), (2.86, 'onion', .40), (-1.02, 'garlic', .46), (-.80, 'herb', .50), (.12, 'herb', .52))):
        y = 2.98 + .05 * (k % 3)
        post(p['iron'], up3(x, y, d + .02), up3(x, y + .02, d + .20), .010, k, 4)
        bunch(p, up3(x, y + .01, d + .18), kind, long, k)
    broom(p, up3(-1.02, .02, d + .42), up3(-.92, 1.52, d + .08), 3)
    # beds on the sunny side of the roof: boards that hold earth
    n = r.n
    for i in (4, 6, 8):
        for k in (3,):
            a, b = r.out[i - 1, k - 1] * .5 + r.out[i - 1, k] * .5, r.out[i + 1, k - 1] * .5 + r.out[i + 1, k] * .5
            nn = n[i, k]
            dr = (b - a) / np.linalg.norm(b - a)
            beam_box(p['earth'], (a + b) / 2 + nn * .14, dr, nn, np.cross(dr, nn), [np.linalg.norm(b - a) * .80, .26, .62])
            low = np.cross(dr, nn)
            low = low if low[1] < 0 else -low
            beam_box(p['pale'], (a + b) / 2 + nn * .16 + low * .33, dr, nn, low, [np.linalg.norm(b - a) * .86, .36, .05])
            for j, x in enumerate(np.linspace(-.36, .36, 4)):
                q = (a + b) / 2 + dr * np.linalg.norm(b - a) * x + nn * .27 + low * .08
                if i == 6:
                    clump(p['@'], plants.LEEK, q, .42, .46, j, 2, j, .6)
                elif i == 4:
                    plants.cabbage(p, q, .17, 60 + j)
                else:
                    clump(p['@'], plants.CARROT, q, .46, .34, j, 2, j, .5)
    p.stops.append([up3(-w - 1.0, 0, .6), .30, None])
    ladder(p, up3(-w - 1.15, 0, .6), up3(-w + .75, 3.80, .5), .42, 11)      # the way up to them
    barrel(p, up3(-w - .42, .0, 1.72), .33, .80, 'water', 2), bucket(p, up3(-w - .95, .0, 1.95), .15, .25, 4, water=False)
    stack(p['field'], (-w + .9, -d + .8), 3.5, 5.6, .38, .25, 9, (-.12, 0))
    p.smoke.append([up3(-w + .78, 5.6, -d + .8), .5])
    # sacks and baskets at the shady wall, and what climbs there
    sack(p, up3(w + .32, .0, 1.55), .24, .58, 1), sack(p, up3(w + .30, .0, 1.02), .22, .50, 2), sack(p, up3(w + .62, .0, 1.28), .22, .40, 3)
    p.stops.append([up3(w + .40, 0, 1.3), .48, .5])
    climber_on(p, plants.IVY, up3(w, 2.25, -.6), (0, 0, -1), (1, 0, 0), 2.3, 2.3, 8)
    climber_on(p, plants.ROSE, up3(-w, 2.2, -1.4), (0, 0, 1), (-1, 0, 0), 2.0, 2.2, 9)
    tall(p, [(-w - .30, 0, -.3 - .42 * k) for k in range(5)], 3, 1.75, (0, 2, 1))
    x, z, rr = h['tree']                                             # the tree: its trunk stands inside, the crown is over the roof
    trunk = [up3(x - .02, 3.0, z + .02), up3(x, 3.6, z + .06), up3(x + .06, 4.3, z + .10), up3(x + .25, 5.4, z + .08), up3(x + .20, 6.6, z - .10), up3(x + .32, 7.9, z - .05)]
    tube(p['bark'], trunk, [rr * .95, rr * .90, rr * .82, rr * .62, rr * .42, rr * .16], 9, 2., craft.plain, .07, 5)
    q = turned(p['straw'], up3(x + .01, 0, z + .06), [(rr * 1.9, 3.95), (rr * 1.5, 4.12), (rr * 1.05, 4.40)], 10, 1, False, .06, 3, (.08, .05))      # a collar of straw, so that no rain runs down its neck
    import leaves
    g, twigs = np.random.default_rng(8), []
    for k in range(8):
        a, y = .5 + 2.4 * k, 4.75 + .38 * k
        f = np.array([np.interp(y, [t[1] for t in trunk], [t[i] for t in trunk]) for i in range(3)])
        long = (2.5 - .19 * k) * (.85 + .3 * g.random())
        o = up3(np.cos(a), 0, np.sin(a))
        e = f + o * long + [0, long * (.42 + .2 * g.random()), 0]
        m = (f + e) / 2 + [0, .16, 0] + .12 * g.normal(size=3)
        tube(p['bark'], [f, m, e], [.15 - .011 * k, .10 - .008 * k, .035], 6, 2., craft.plain, .06, 20 + k, close=True)
        twigs += [(e, (e - m) / np.linalg.norm(e - m), 1.05), (m, (e - f) / np.linalg.norm(e - f), .95)]
    for k in range(5):
        a = 2.4 * k + 1.
        twigs.append((trunk[-1 - (k > 2)] + up3(np.cos(a) * .5, .1, np.sin(a) * .5), craft.unit(up3(np.cos(a), .5, np.sin(a))), 1.15))
    p['@'].take(plants.moved(leaves.boughs(twigs, 41, 2)))
    return p


def gear(h):
    """a dark barn for everything one cooks with. Its hood is shingled with old pans and lids, its chimney is a kettle"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.85, 3.2, 2.5, .8, .55, 1.38, .4, .0, (2.6, .20, 1.6), .75, .05, .25, .15), 21, 21, .24, .05, 11)
    r.put(p['copper'] if PLAIN[0] else p['wood'], p['wood']), r.hem(p['copper'], .13)
    hangs(p, r)
    rect_walls(p['wood'], h, r.under, None, False, jambs=p['beam'], foot=p['field'])
    for x in (-w + .1, .75, 1.65, 3.75, w - .1):
        beam(p['beam'], up3(x, .1, d + .03), up3(x, float(r.under(x, d)) + .05, d + .03), .22, .10)
    g = np.random.default_rng(4)
    for i in range(1, len(r.out) - 2):                               # pans, lids and trays, laid like shingles
        for k in range(1, r.out.shape[1] - 2):
            if g.random() < .06 or PLAIN[0]:
                continue
            m = r.out[i:i + 2, k:k + 2].mean((0, 1))
            rr = .30 + .16 * g.random()
            old = g.random()
            up = .05 + .03 * ((i + k) % 2)
            disc(p['copper' if old < .55 else 'iron' if old < .85 else 'copper:dark'], m + r.n[i, k] * up, r.n[i, k], rr, .05, 9, g.random() * 6)
            if (i * 7 + k * 3) % 5 == 0:                               # a lid still has its knob
                q = m + r.n[i, k] * (up + .05)
                tube(p['wood'], [q - r.n[i, k] * .01, q + r.n[i, k] * .05, q + r.n[i, k] * .09], [.022, .042, .036], 6, 2., craft.plain, close=True)
    m = up3(3.6, 0, -2.75)                                          # the kettle: belly, spout with the smoke, lid
    y0 = 4.35
    rings = [(.34, y0 - .35), (.36, y0), (.80, y0 + .15), (.98, y0 + .55), (.86, y0 + 1.0), (.46, y0 + 1.28), (.40, y0 + 1.34), (.50, y0 + 1.40), (.16, y0 + 1.62), (.12, y0 + 1.80)]
    turned(p['copper'], m, rings, 13, 0., True, .015, 1)
    turned(p['iron'], m, [(.80, y0 + .10), (.86, y0 + .15), (.86, y0 + .20), (.80, y0 + .22)], 13, 0., False)
    tube(p['copper'], [m + [.8, y0 + .45, .1], m + [1.35, y0 + .75, .15], m + [1.55, y0 + 1.35, .15], m + [1.8, y0 + 1.7, .15]], [.22, .17, .13, .16], 8, 2., craft.plain, 0., 2)
    a = np.linspace(.25, np.pi - .25, 9)                               # its handle, thrown back
    tube(p['iron'], [m + up3(-.18 - .35 * np.sin(q), y0 + 1.05 + .75 * np.sin(q), .86 * np.cos(q)) for q in a], np.full(9, .035), 5, 2., craft.plain)
    p.smoke.append([m + up3(1.86, y0 + 1.78, .15), .8])
    beam(p['beam'], up3(.05, float(r.under(0., d + 1.2)) - .08, d + 2.05), up3(.05, float(r.under(0., d + .2)) - .08, d - .4), .20, .24)      # the hoist: a beam under the peak
    post(p['cloth:brown'], up3(.05, 3.6, d + 1.75), up3(.05, float(r.under(0., d + 1.2)) - .1, d + 1.75), .022, 1, 4)
    turned(p['copper'], up3(.05, 0, d + 1.75), [(.12, 3.02), (.30, 3.06), (.40, 3.30), (.36, 3.52), (.41, 3.58), (.38, 3.60), (.33, 3.50)], 12, 0., False, .02, 3)
    lid(p['iron'], up3(.05, 0, d + 1.75), .35, 3.48, 12, 0., .4)
    slab(p['stone'], up3(-.9, -.03, d + .5), [3.4, .16, 1.0])
    lantern(p, up3(1.2, 2.75, d + .5), 1.2)
    beam(p['iron'], up3(1.2, 2.78, d), up3(1.2, 2.78, d + .62), .05)
    beam(p['pale'], up3(3.60, .86, d + .22), up3(1.80, .86, d + .22), .46, .08)
    flap(p, h, 'wood', 12)
    # the gate is one big board on two wheels. It hangs from a rail and covers the post behind it
    beam(p['beam'], up3(-4.62, 3.02, d + .12), up3(.62, 3.02, d + .12), .10, .20)
    for i in range(9):
        x = -4.50 + (i + .5) * .235
        beam_box(p['pale:brown' if i in (2, 6) else 'wood'], up3(x, 1.50, d + .20 + .008 * (i % 2)), [0, 1, 0], [1, 0, 0], [0, 0, 1], [2.78 - .05 * (i * 5 % 3) / 2, .222, .05], ONE * [.70 + .30 * g.random(), 1, 1, 1])
    for x in (-4.1, -2.8):
        a = 2 * np.pi * np.arange(10) / 9
        e = up3(x, 3.02, d + .24) + np.stack([np.cos(a), np.sin(a), 0 * a], 1) * .15
        for i in range(9):
            quad(p['iron'], [e[i] - [0, 0, .03], e[i] + [0, 0, .03], e[i + 1] + [0, 0, .03], e[i + 1] - [0, 0, .03]], [[0, 0], [.03, 0], [.03, .05], [0, .05]], ONE, e[i] - up3(x, 3.02, d + .24))
        turned_disc(p['iron'], up3(x, 3.02, d + .27), .15, 9)
    ring(p['iron'], up3(-2.62, 1.15, d + .26), .09, .016)
    # pots stand in each other by the wall, the smallest one on top of all. A ladle for giants leans beside them
    m = up3(4.30, 0, d + .62)
    y = 0.
    for k, (q, t) in enumerate(((.40, .44), (.33, .34), (.26, .27), (.19, .20), (.13, .14))):
        turned(p[('iron', 'copper', 'iron', 'copper', 'copper')[k]], m + up3(.03 * np.sin(k * 2.), y, .02 * np.cos(k * 3.)), [(q * .80, 0), (q * .97, t * .25), (q, t * .92), (q * 1.08, t * .94), (q * 1.08, t), (q * .94, t)], 11, k, False)
        lid(p['iron'], m + up3(.03 * np.sin(k * 2.), y, .02 * np.cos(k * 3.)), q * .95, t * .96, 11, k, .35)
        y += t * .86
    p.stops.append([m, .46, y])
    a, b = up3(-w - .52, .16, 1.2), up3(-w - .10, 2.75, 1.0)
    tube(p['wood'], [a + (b - a) * t for t in (.08, .5, 1.)], [.045, .038, .042], 6, 2., craft.plain, .04, 4, close=True)
    turned(p['copper'], a - [.05, .20, 0], [(.05, 0), (.22, .05), (.30, .18), (.31, .30), (.28, .30), (.20, .10)], 11, 0., False)
    p.stops.append([a * [1, 0, 1], .34, None])
    # tongs, ladles and lids hang in a row under the eave, where the wind makes them knock
    for side, x, n_ in ((1, w + .20, 7),):
        rail = up3(x, 2.42, 1.6), up3(x, 2.42, -1.5)
        beam(p['beam'], *rail, .06)
        for q in rail:
            post(p['iron'], q, q * [1, 0, 1] + [-.05, float(r.under(x - .05, q[2])), 0], .014, 1, 4)
        for k in range(n_):
            z = 1.3 - k * .43
            t = up3(x, 2.40, z)
            long = .42 + .10 * (k * 5 % 3)
            if k % 3 == 1:                                          # a lid
                post(p['cloth:brown'], t, t - [0, .14, 0], .008, k, 3)
                m = t - [0, .34, 0]
                disc(p['copper'], m, np.array([1., 0, 0]), .20, .05, 11), disc(p['copper'], m, np.array([-1., 0, 0]), .20, .02, 11)
            else:
                post(p['iron'], t, t - [0, long, 0], .013, k, 4)
                turned(p['copper' if k % 2 else 'iron'], t - [0, long + .08, 0], [(.02, 0), (.075, .02), (.085, .08), (.07, .08), (.05, .03)], 8, k, False)
    # coal for the hearth, and iron that still has to become something
    crate(p, up3(-w - .55, 0, -1.2), (.95, .52, .80), np.pi / 2, None, seed=8)
    q = Pile()
    g2 = np.random.default_rng(6)
    from kit import stone
    for k in range(26):
        stone(p['iron:char'], up3(-w - .55 + g2.uniform(-.30, .30), .30 + .24 * g2.random(), -1.2 + g2.uniform(-.38, .38)), np.array([.18, .15, .16]) * (.8 + .6 * g2.random()), k, .5, None, 0., 8)
    p.stops.append([up3(-w - .55, 0, -1.2), .55, .6])
    barrel(p, up3(-w - .45, 0, 2.35), .32, .82, 'water', 5)
    for k in range(5):
        post(p['iron'], up3(-w - .36 + .05 * k, .0, .20 + .07 * k), up3(-w - .10, 1.5 + .22 * (k * 3 % 4), .10 + .11 * k), .016, k, 4)
    climber_on(p, plants.IVY, up3(w, 2.6, -2.3), (0, 0, -1), (1, 0, 0), 2.0, 2.6, 12)
    return p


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
def keeper(h):
    """the bridge keeper lives high and narrow and leans over the road; the long tip of the hood carries the lantern that shows the way"""
    p, (w, d) = Pile(), half(h)
    def P(u, v):
        x, y, z = gable(w, d, 4.15, 3.1, 1.0, .55, .42, 1.2, .0, .0, (2.4, -.45, .3), .1, .10, .15, .08)(u, v)
        k = step(.50, 0., u) * (1 - np.abs(v)) ** 1.6                  # the peak runs out into a long tip that bows down again
        return x + .55 * k, y + .55 * k - 1.1 * k ** 4, z + 1.5 * k ** 1.5
    r = Hood(P, 21, 17, .28, .05, 13)
    r.thatch(p, rows=5, seed=13, cap=.34), r.hem(p['straw'], .13)
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, {'front': [(-.9, .25, 0., 2.2), (.55, 1.35, 3.0, 3.9)], 'right': [(-.5, .4, 1.1, 1.9)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -.325, 1.15, 2.2, d - .18, 'wood', hole=.10)
    window(p, .95, 3.45, .8, .9, d - .15, shut=('green', 2.9, 2.5), box=[(plants.DAISY, .5, .36), (plants.POPPY, .5, .34)], seed=2)
    side_window(p, w, 1.5, -.05, .8, .9, 5)
    for x in (-w + .09, w - .09):                                    # below the long beam only the corners, above it only over the middle of the door and beside the window: never one over the other, no crosses
        beam(p['beam'], up3(x, .2, d + .03), up3(x, 2.54, d + .03), .17, .09)
    beam(p['beam'], up3(-.33, 2.70, d + .03), up3(-.33, float(r.under(-.33, d)), d + .03), .15, .09)
    beam(p['beam'], up3(-w, 2.62, d + .06), up3(w, 2.62, d + .06), .20, .16)
    stack(p['field'], (-w + .1, -.5), -.6, 7.4, .62, .27, 15, (.35, .1))
    p.smoke.append([up3(-w + .45, 7.4, -.4), .5])
    p.stops.append([up3(-w + .1, 0, -.5), .66, None])
    # it keeps the village's lanterns: some wait on their hooks for the evening, and one of them is always being mended
    for k, x in enumerate((.62, 1.06, 1.50)):
        a = up3(x, 2.30, d)
        tube(p['iron'], [a, a + [0, .03, .12], a + [0, -.02, .20]], [.014, .012, .008], 4, 2., craft.plain)
        lantern(p, a + [0, -.03, .19], .72, k == 1)
    bench(p, up3(.62, 0, d + .36), up3(1.86, 0, d + .36), .44, .32, under=True)
    p.stops.append([up3(w + .20, 0, -d - .20), .30, None])
    lantern(p, up3(1.50, .86, d + .34), .80, False)
    pot(p, up3(.95, .44, d + .36), .10, .20, stuff='copper')            # oil
    # the long ladder for the lamps lies on pegs along the wall, planks for the bridge stand beside it
    for z in (-1.4, .2, 1.45):
        if z != .2:
            post(p['beam'], up3(w - .02, .92, z), up3(w + .22, .96, z), .035, 3, 5)
    ladder(p, up3(w + .13, .98, -1.95), up3(w + .13, .98, 1.85), .36, 10)
    for k in range(5):
        slab(p['wood'], up3(w + .10 + .07 * k, .95 + .04 * (k * 3 % 4), -d - .10 - .22 * (k % 2)), [.05, 2.5 - .2 * (k * 2 % 3), .24], .05 * k - .1, ONE * [.72 + .07 * k, 1, 1, 1], tip=-.06)
    p.stops += [[up3(w + .22, 0, -1.9), up3(w + .22, 0, 1.8), .22]]
    e = r.inn[0, 8]
    post(p['iron'], e + [0, -.42, -.1], e + [0, .05, -.1], .015, 1, 4)
    lantern(p, e + [0, -.42, -.1])
    climber_on(p, plants.IVY, up3(-w, 3.9, .75), (0, 0, 1), (-1, 0, 0), 1.7, 2.6, 6), climber_on(p, plants.IVY, up3(-w, 2.3, .95), (0, 0, 1), (-1, 0, 0), 1.6, 2.2, 7)
    climber_on(p, plants.IVY, up3(-1.42, 2.4, d + .02), (-1, 0, 0), (0, 0, 1), .8, 2.3, 8)
    tall(p, [(-w - .35, 0, .1), (-w - .30, 0, -1.4)], 5, 1.5, (1, 2))
    lean = lambda v: v + np.stack([.028 * v[:, 1], 0 * v[:, 1], .072 * v[:, 1]], 1)      # straight, so that boards stay on their wall
    p.bend(lean)
    return p


def side_window(p, x, y, z, w, h, seed=0, shut=('green', 2.8, 2.6), box=None):
    """the same window in the wall on the right (x > 0) or on the left"""
    q = Pile()
    window(q, 0, y, w, h, abs(x) - .15, shut=shut, seed=seed, box=box)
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


def sleeper(h):
    """long and low; its straw hangs down over its eyes, and only over the door it is pushed up a little"""
    p, (w, d) = Pile(), half(h)
    f = along(w, d, 1.42, .75, 4.15, .95, .85, .65, .45, [(1.35, 1.25, 1.24)], -.2, 1.45, .7)
    def P(u, v):                                                     # and one end runs out into the tip of a nightcap
        t = np.minimum(u / .74, 1)
        x, y, z = f(t, v)
        k = np.clip((u - .74) / .26, 0, 1)
        small = np.maximum((1 - k) ** .8, .10)
        cy = 2.6 + (.95 - 2.6) * k ** 1.7
        return x + 2.5 * np.sin(k * 1.9) / np.sin(1.9), np.where(k > 0, cy + (y - 2.6) * small + .35 * np.sin(np.pi * k), y), np.where(k > 0, z * small + .5 * k ** 1.5, z)
    r = Hood(P, 29, 17, .38, .07, 17)
    r.thatch(p, rows=5, lift=.085, rag=.09, seed=17, fringe=(.08, .22), cap=.46)
    hangs(p, r)
    tip = r.out[-1].mean(0)
    from kit import stone
    stone(p['fleece'], tip - [0, .30, 0], np.array([.66, .66, .66]), 5, 1., None, 0., 34)      # and on it a ball of wool
    rect_walls(p['plaster'], h, r.under, {'front': [(.75, 1.95, 0., 1.98), (-2.4, -1.5, .75, 1.35)], 'left': [(-.45, .45, .8, 1.5)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, 1.35, 1.2, 1.98, d - .18, 'green', hole=.09, hinge=1)
    window(p, -1.95, 1.05, .9, .6, d - .15, shut=('green', .55, .75), seed=3)      # its eyes are nearly closed
    side_window(p, -w, 1.15, 0., .9, .7, 6, ('green', .5, 2.6))
    lantern(p, up3(2.35, 2.06, d + .26), .8)
    post(p['iron'], up3(2.35, 2.07, d - .02), up3(2.35, 2.08, d + .28), .014, 2, 4)
    stack(p['field'], (-w + 1.6, -.35), 2.6, 5.1, .50, .34, 19, (-.15, 0))
    p.smoke.append([up3(-w + 1.45, 5.1, -.35), .28])
    p.stops += [[up3(-2.75, .23, d + .5), up3(-1.05, .23, d + .5), .22], [tip * [1, 0, 1], .36, None]]
    slab(p['wood'], up3(-1.9, .42, d + .5), [2.1, .07, .42])         # the bench under the eave
    for x in (-2.75, -1.05):
        slab(p['field'], up3(x, .17, d + .5), [.24, .46, .34])
    for x, a in ((.98, .12), (1.20, -.05)):                          # slippers before the door, as long as a forearm
        m = up3(x, .02, d + .52)
        tube(p['cloth:red'], [m + up3(0, .055, -.16), m + up3(0, .060, 0), m + up3(a * .3, .075, .13), m + up3(a * .5, .12, .20)], [.055, .072, .070, .02], 7, 2., craft.plain, 0., 1, start=[1, 0, 0], close=True)
    # a pumpkin plant has climbed up on the roof. Nobody woke up in time to stop it
    way = [(-w - .55, .0, d + .10), (-w - .35, .7, d + .32)] + [tuple(r.on(u, v, .13)[0]) for u, v in ((.10, -.80), (.17, -.52), (.26, -.40), (.36, -.46), (.45, -.34), (.50, -.12))]
    tube(p['bark:leaf'], at.curve(np.array(way), .35), np.linspace(.045, .012, len(at.curve(np.array(way), .35))), 5, 2., craft.plain, .1, 3)
    g = np.random.default_rng(18)
    for k, (u, v) in enumerate(((.08, -.84), (.12, -.68), (.17, -.56), (.23, -.38), (.29, -.46), (.35, -.40), (.41, -.50), (.46, -.32), (.50, -.14), (.32, -.30), (.20, -.70), (.44, -.58))):
        q, n = r.on(u, v, .10)
        clump(p['@'], plants.PUMPKIN, q, .85 + .3 * g.random(), .46 + .16 * g.random(), g.random() * 3, 2, 60 + k, .38, .66)
    for u, v, q in ((.145, -.62, .27), (.31, -.38, .34), (.475, -.42, .23)):
        m, n = r.on(u, v, .05)
        pumpkin(p, m - [0, q * .20, 0], q, int(u * 100), .0)
    for k in range(3):
        clump(p['@'], plants.PUMPKIN, up3(-w - .55 + .35 * k, 0, d + .20 + .1 * k), .8, .5, k, 2, 80 + k, .36, .66)
    pumpkin(p, up3(-w - .72, -.03, d + .62), .26, 12)
    # its quilt airs over the low roof behind the house, and a pillow lies on the bench
    stone(p['cloth:cream'], up3(-2.45, .46, d + .47), np.array([.52, .20, .36]), 7, 2., None, .05, 26, .15)
    firewood(p, up3(-w + 1.3, 0, -d - .02), 2.2, .62, .40, np.pi, 5, False)
    climber_on(p, plants.ROSE, up3(w - .75, 1.7, d + .02), (-1, 0, 0), (0, 0, 1), 1.4, 1.5, 11)
    tall(p, [(w + .30, 0, -.2), (w + .34, 0, -.75), (w + .28, 0, .35)], 2, 1.5, (0, 1))
    return p


def bees(h):
    """round like a hive: rope upon rope of straw. Its door has a small hood of its own"""
    p, R = Pile(), h['round'] + h['wall']
    y, path, rad = 2.02, [], []
    n = 11
    for i in range(n):                                               # each rope a bulge
        t0, t1 = i / n, (i + 1) / n
        for t, out in ((t0 + .012, -.03), ((t0 + t1) / 2, .09), (t1 - .012, -.03)):
            a = t * 1.52
            path.append(up3(.35 * t ** 2, y + 3.55 * np.sin(a), -.12 * t ** 2)), rad.append(max((R + .62) * np.cos(a) ** .8 + out, .10))
    dark = lambda q, t, k: np.stack([np.where(np.arange(len(q)) // 21 % 3 == 1, 1., .62), 0 * t, 0 * t, 0 * t], 1)
    tube(p['straw'], path, rad, 20, 2., dark, .012, 21, start=[1, 0, 0], close=True)
    p.low.append(np.array([[(R + q) * np.cos(a), y, (R + q) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 90) for q in (.1, .35, .62)]))
    rng = [[(R + .62) * np.cos(a), y + .02, (R + .62) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 21)]
    inn = [[(R - .1) * np.cos(a), y + .45, (R - .1) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 21)]
    sheet(p['straw'], np.stack([rng, inn], 1).astype(float), np.array([0, -1., 0]), c=np.tile([.6, 0, 0, 0], (21, 2, 1)))
    # its smoke comes out of the top like bees do
    turned(p['clay'], up3(.36, y + 3.40, -.12), [(.34, 0), (.24, .12), (.17, .42), (.23, .46), (.23, .54), (.15, .54)], 9, 0., False, .03, 3)
    p.smoke.append([up3(.36, y + 3.95, -.12), .35])
    a0 = np.pi / 2
    da = .62 / R
    ks = np.concatenate([np.linspace(a0 + da, a0 + 2 * np.pi - da, 29)])
    ring_ = lambda q, ys: np.stack([[[q * np.cos(k), y_, q * np.sin(k)] for y_ in ys] for k in ks]).astype(float)
    P = ring_(R, (-.7, -.1, .5, 1.1, 1.75, 2.55))
    sheet(p['plaster'], P, P * [1, 0, 1])
    P = ring_(R + .09, (-.8, -.1, .42))
    sheet(p['field'], P, P * [1, 0, 1])
    P = np.stack([ring_(R + .09, (.42,))[:, 0], ring_(R - .02, (.44,))[:, 0]], 1)
    sheet(p['field'], P, np.array([0, 1., 0]))
    door(p, 0., 1.24, 2.05, R - .22, 'wood', arch=.35, hole=.11, frame=None)
    for x in (-.70, .70):
        beam(p['beam'], up3(x, -.1, R - .02), up3(x, 2.15, R - .02), .18, .18)
    r = Hood(gable(.75, .55, 2.16, .85, .6, .3, .28, 1.5, 0, 0, (.5, .6, 0.)), 9, 9, .16, .03, 23)
    q = Pile()
    r.thatch(q, rows=2, lift=.05, rag=.03, seed=23, cap=.20, fringe=(.04, .10)), r.hem(q['straw'], .09)
    q.bend(lambda v: v + [0, 0, R - .05])
    q.into(p, np.eye(4))
    for a, sd in ((.02, 5), (2.55, 6)):                              # two round eyes
        o = up3(np.cos(a), 0, np.sin(a))
        m = o * (R + .03) + [0, 1.32, 0]
        turned_disc(p['glow:room'], m, .27, 10, o), ring(p['beam'], m + o * .02, .30, .055, 10, o)
        p.lamps.append((m + o * .5, .45))
    lantern(p, up3(.98, 2.24, R + .22), .8)
    post(p['iron'], up3(.98, 2.25, R - .25), up3(.98, 2.25, R + .24), .014, 2, 4)
    p.stops.append([up3(-R - .97, 1.2, .8), up3(-R - .1, 1.2, 2.6), .28])
    slab(p['pale'], up3(-R - .55, .62, 1.7), [.5, .07, 2.4], .45)     # a bank with three real hives
    for x, z in ((-R - .72, 1.33), (-R - .38, 2.05)):                # its legs stand between the hives, never under one: with the board that would draw a cross
        slab(p['field'], up3(x, .3, z), [.40, .60, .34], .45)
    for k, (x, z) in enumerate(((-R - .85, .95), (-R - .55, 1.7), (-R - .2, 2.4))):
        pts = []
        for i in range(6):                                           # wound of ropes like the house
            a = (i + .5) / 6 * 1.45
            b0, b1 = i / 6 * 1.45, (i + 1) / 6 * 1.45
            pts += [(.26 * np.cos(b0) ** .7, .66 + .52 * np.sin(b0)), (.275 * np.cos(a) ** .7 + .012, .66 + .52 * np.sin(a))]
        tube(p['straw'], [up3(x, y_, z) for _, y_ in pts], [q_ for q_, _ in pts], 10, 2., craft.plain, .01, 30 + k, start=[1, 0, 0], close=True)
        o = up3(-.62, 0, .78) if k < 2 else up3(-.5, 0, .85)
        turned_disc(p['iron:char'], up3(x, .725, z) + o * .272, .032, 6, o)
        slab(p['pale'], up3(x, .675, z) + o * .30, [.16, .02, .10], np.arctan2(o[0], o[2]))
    # candles of their wax hang to dry beside the door, honey stands on the step below
    a, b = up3(-1.72, 1.86, R * .86), up3(-1.02, 1.86, R * .99)
    beam(p['pale'], a, b, .035)
    for q in (a, b):
        rope(p, q, up3(q[0], 2.12, q[2] - .02), 0., .008, n=2)
    for k in range(2):
        bunch(p, a + (b - a) * (.30 + .42 * k) - [0, .02, 0], 'candle', .44, k)
    m = up3(-1.50, 0, R * .98)
    slab(p['pale'], m + [0, .40, 0], [.92, .06, .34], -.42), slab(p['field'], m + [0, .17, 0], [.5, .44, .26], -.42)
    p.stops.append([m, .40, None])
    for k in range(4):
        q = m + np.array([(k - 1.5) * .20 * np.cos(.42), .43, (k - 1.5) * .20 * np.sin(.42)])
        turned(p['clay:onion' if k % 2 else 'clay'], q, [(.05, 0), (.075, .05), (.072, .12), (.05, .15), (.058, .17)], 8, k, False)
        turned(p['cloth:cream'], q, [(.075, .15), (.068, .18), (.0, .195)], 8, k, True)
    # everything that blooms, for the bees
    g = np.random.default_rng(24)
    for k in range(26):
        a = np.radians(np.linspace(-62, 232, 26)[k]) + .04 * g.normal()
        if abs(np.angle(np.exp(1j * (a - np.pi / 2)))) < .60 or abs(np.angle(np.exp(1j * (a - 2.62)))) < .30:
            continue
        o = up3(np.cos(a), 0, np.sin(a))
        q = o * (R + .42 + .22 * g.random())
        kind = (plants.LAVENDER, plants.LAVENDER, plants.DAISY, plants.POPPY)[int(g.integers(4))]
        clump(p['@'], kind, q, .62 + .2 * g.random(), .46 + .14 * g.random(), g.random() * 3, 2, 70 + k, .45)
    tall(p, [((R + .22) * np.cos(a), 0, (R + .22) * np.sin(a)) for a in np.radians((-52, -38, -10, 6, 20, 200, 214, 226))], 7, 1.6)
    P = lambda t, y_: up3((R + .02) * np.cos(-.9 - t * .32), 2.05 - y_, (R + .02) * np.sin(-.9 - t * .32))
    climber(p['@'], plants.ROSE, P, up3(np.cos(-.9), 0, np.sin(-.9)), 0, 2.0, 5)
    return p


def two(h):
    """two neighbours under one roof who do not agree: one half combed and sharp, the other shaggy, lower and full of tufts"""
    p, (w, d) = Pile(), half(h)
    m = .4                                                           # where one ends and the other begins
    def part(x0, x1, eave, ridge, sharp, rough, seed, brow, thick, over, nu):
        W = (x1 - x0) / 2
        f = along(W, d, eave, 1.75, ridge, over, .55, .0, .0, [brow], 0., sharp, .0)
        def P(u, v):
            x, y, z = f(u, v)
            return x + (x0 + x1) / 2, y, z
        return Hood(P, nu, 15, thick, rough, seed)
    neat = part(-w - .5, m + .05, 1.95, 4.95, 1.12, .012, 31, (-2.05 - (-w - .5 + m + .05) / 2, 1.0, .45), .26, .6, 11)
    wild = part(m - .05, w + .7, 1.55, 4.45, 1.5, .10, 33, (2.55 - (w + .7 + m - .05) / 2, 1.05, .85), .46, .95, 13)
    neat.thatch(p, rows=6, lift=.045, rag=.0, seed=31, cap=.36, fringe=(.05, .06)), wild.thatch(p, rows=4, lift=.12, rag=.22, seed=33, cap=.5, fringe=(.12, .36), wild=.6), hangs(p, neat, wild)
    def under(x, z):
        y = np.where(np.asarray(x) < m, neat.under(x, z), wild.under(x, z))
        return float(y) if y.ndim == 0 else y
    rect_walls(p['plaster'], h, under, {'front': [(-2.65, -1.45, 0., 2.1), (-.85, -.15, 1.1, 1.8), (1.95, 3.15, 0., 2.05)], 'left': [(-.4, .4, 1.1, 1.9)], 'right': [(-.4, .4, 1.0, 1.7)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -2.05, 1.2, 2.1, d - .18, 'blue', arch=.10), door(p, 2.55, 1.2, 2.05, d - .18, 'wood', arch=.4, hole=.12, hinge=1)
    window(p, -.5, 1.45, .7, .7, d - .15, shut=('blue', 2.95, 2.95), box=[(plants.DAISY, .34, .30), (plants.DAISY, .34, .30)], seed=4)
    side_window(p, -w, 1.5, 0., .8, .8, 7, ('blue', 2.95, 2.95), [(plants.DAISY, .36, .30), (plants.DAISY, .36, .30)])
    side_window(p, w, 1.35, 0., .8, .7, 8, ('wood', 2.4, None))
    lantern(p, up3(1.5, 1.75, d + .35), .85)
    post(p['iron'], up3(1.5, 1.76, d - .02), up3(1.5, 1.76, d + .37), .014, 2, 4)
    for x in (-w + .09, m, w - .12):
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(under(x, d)), d + .02), .17, .09)
    stack(p['field'], (-w + 1.2, -.5), 3.2, 6.3, .36, .30, 35, (-.35, 0), 7)      # their chimneys lean away from each other
    stack(p['field'], (w - 1.0, -.6), 2.6, 5.6, .52, .30, 36, (.55, .1))
    p.smoke += [[up3(-w + .85, 6.3, -.5), .3], [up3(w - .45, 5.6, -.5), .65]]
    # on the left everything has its place: the wood by the ruler, four pots with the same flower, the broom on its nail
    firewood(p, up3(-w - .02, 0, -1.15), 1.55, 1.18, .40, -np.pi / 2, 3, True)
    for k in range(4):
        pot(p, up3(-1.22 + .36 * k, .0, d + .34), .125, .24, (plants.POPPY, .34, .36), 5)
    p.stops.append([up3(-1.2, 0, d + .34), up3(-.14, 0, d + .34), .16])
    broom(p, up3(-3.05, .42, d + .10), up3(-3.05, 1.86, d + .07), 4)
    turned_disc(p['iron'], up3(-3.05, 1.80, d + .11), .03)
    for k in range(6):                                               # a line of white stones shows where the one ends
        from kit import stone
        stone(p['plaster:snow'], up3(m + .02 * (-1) ** k, -.02, d + .34 + .27 * k), np.array([.20, .16, .20]), 5, 2., None, .15, 14, .4)
    # and on the right nothing has: the wood has slid down, a pot is broken, something grows out of the roof
    firewood(p, up3(w + .02, 0, -.95), 1.7, 1.0, .50, np.pi / 2, 4, False)
    g = np.random.default_rng(37)
    for k in range(7):
        a, q = g.random() * 6.28, up3(w + .75 + .5 * g.random(), .08, -1.6 + 1.5 * g.random())
        dr = up3(np.cos(a), 0, np.sin(a)) * .2
        tube(p['bark'], [q - dr, q + dr], [.085, .08], 6, 2., craft.plain, .1, k, close=True)
    pot(p, up3(1.40, .0, d + .40), .17, .28, (plants.WEED, .5, .5), 6), pot(p, up3(1.06, .0, d + .62), .13, .20, None, 7, 'clay', True)
    tube(p['clay'], [up3(.80, .10, d + .95), up3(.98, .11, d + 1.10)], [.12, .09], 8, 2., craft.plain, .05, 3)
    barrel(p, up3(3.62, -.02, d + .40), .30, .72, 'water', 7, True, (.10, .05))
    ladder(p, up3(w + 1.05, 0, .95), up3(w + .22, 2.75, .70), .40, 8, (2, 5))
    p.stops.append([up3(w + .9, 0, .92), .28, None])
    for k in range(9):
        q, n = wild.on(.1 + .85 * g.random(), -.75 * g.random())
        clump(p['@'], (plants.WEED, plants.DAISY, plants.FLAT)[k % 3], q, .5, .34, g.random() * 3, 2, 90 + k, .5)
    grass_on(p, wild, 60, 38, (.05, .95), .8, .28)
    for k in range(5):
        clump(p['@'], (plants.WEED, plants.WEED, plants.POPPY)[k % 3], up3(w - .1 + .42 * k * .5, 0, d + .35 + .3 * (k % 2)), .8, .62, k, 2, 100 + k, .4)
    climber_on(p, plants.IVY, up3(1.18, 1.75, d + .02), (-1, 0, 0), (0, 0, 1), .75, 1.7, 13)
    climber_on(p, plants.IVY, up3(.9, 2.0, -d), (-1, 0, 0), (0, 0, -1), 2.2, 1.9, 14), climber_on(p, plants.IVY, up3(2.9, 1.9, -d), (-1, 0, 0), (0, 0, -1), 2.2, 1.7, 15)
    return p


def washer(h):
    """washes the hoods of everybody. Its own is turned up at the front like one that got wet"""
    p, (w, d) = Pile(), half(h)
    def P(u, v):
        x, y, z = gable(w, d, 2.15, 2.6, 1.0, .65, .45, 1.42, .35, .0, (1.9, 1.35, .7), .0, .06, .12, .12)(u, v)
        k = step(.13, 0., u)
        return x * (1 + .06 * k), y + .55 * k * (1 - .35 * np.abs(v)), z + .02 * k
    r = Hood(P, 21, 17, .30, .05, 41)
    r.thatch(p, rows=5, seed=41, cap=.38), r.hem(p['straw'], .13)
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, {'front': [(-1.75, -.55, 0., 2.1), (.45, 1.25, 1.0, 1.85)], 'back': [(-.4, .5, 1.1, 1.8)], 'left': [(-.4, .4, 1.1, 1.8)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -1.15, 1.2, 2.1, d - .18, 'blue', hole=.10)
    window(p, .85, 1.42, .8, .85, d - .15, shut=('blue', 2.75, 2.95), seed=9)
    side_window(p, -w, 1.45, 0., .8, .7, 10, ('blue', 2.8, 2.9))
    for x in (-w + .09, w - .09):
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(r.under(x, d)), d + .02), .17, .09)
    stack(p['field'], (w - .5, -.9), 2.2, 5.5, .40, .27, 43, (.1, .2))
    p.smoke.append([up3(w - .4, 5.5, -.7), .5])
    p.stops.append([up3(1.6, 0, d + 1.15), .58, .58])
    m = up3(1.6, 0, d + 1.15)
    turned(p['wood'], m, [(.50, 0), (.60, .50), (.60, .58), (.55, .58), (.53, .40)], 12, 0., False)      # the tub
    for y in (.12, .44):
        q = np.interp(y, [0, .5], [.50, .60])
        turned(p['iron'], m, [(q, y - .03), (q + .018, y - .028), (q + .022, y + .028), (q, y + .03)], 12, 0., False)
    lid(p['plaster:snow'], m, .54, .47, 12, 0.)                      # foam
    g = np.random.default_rng(42)
    from kit import stone
    for k in range(9):
        a, q = 2.4 * k, .42 * np.sqrt((k + .4) / 9)
        stone(p['plaster:snow'], m + [np.cos(a) * q, .45, np.sin(a) * q], np.array([.24, .17, .22]) * (.7 + .5 * g.random()), k, 2., None, .1, 12)
    b = m + up3(-.18, .40, -.10)                                       # the ribbed board stands in it
    d_ = np.array([-.20, .95, -.25])
    d_ = d_ / np.linalg.norm(d_)
    s_ = np.cross(d_, [0, 0, 1])
    s_ = s_ / np.linalg.norm(s_)
    beam_box(p['pale'], b + d_ * .22, d_, s_, np.cross(d_, s_), [.62, .36, .03])
    for k in range(6):
        beam_box(p['pale'], b + d_ * (.05 + .07 * k) + np.cross(d_, s_) * .02, s_, d_, np.cross(d_, s_), [.30, .028, .03], ONE * [.8, 1, 1, 1])
    # pegs along the wall: whose hood hangs here is being washed today. And three pots of dye, a drop of each beside them
    for k, (x, dye, s) in enumerate(((-2.12, 'red', .9), (-.28, 'ochre', .75), (.08, 'blue', 1.0))):
        q = up3(x, 1.86, d + .06)
        post(p['pale'], q - [0, 0, .06], q + [0, .03, .08], .018, k, 5)
        hood(p, q + [0, .03, .05], up3(1, 0, 0), s, dye, (0, 0, 1), True)
    for k, (x, dye) in enumerate(((.42, 'red'), (.82, 'ochre'), (1.22, 'blue'))):
        q = up3(x, 0, d + .36)
        turned(p['iron'], q, [(.11, 0), (.17, .08), (.18, .22), (.155, .28), (.175, .30), (.150, .30), (.145, .24)], 10, k, False)
        lid(p['cloth:' + dye], q, .15, .25, 10, k)
    p.stops.append([up3(.42, 0, d + .36), up3(1.22, 0, d + .36), .20])
    basket(p, up3(2.42, 0, d + 1.30), .30, .30, None, 5)
    for k, dye in enumerate(('red', 'cream', 'ochre', 'sage')):
        stone(p['cloth:' + dye], up3(2.42 + .10 * np.sin(k * 2.), .24, d + 1.30 + .10 * np.cos(k * 2.)), np.array([.34, .22, .30]), 50 + k, 2., None, .1, 14)
    p.stops.append([up3(2.42, 0, d + 1.30), .32, .38])
    bucket(p, up3(.86, 0, d + 1.42), .16, .28, 3)
    # lavender goes into every basket
    for k in range(5):
        clump(p['@'], plants.LAVENDER, up3(w + .34, 0, 1.5 - .62 * k), .7, .55, k, 2, 110 + k, .45)
    climber_on(p, plants.ROSE, up3(w, 2.1, .7), (0, 0, -1), (1, 0, 0), 2.4, 2.1, 17)
    climber_on(p, plants.ROSE, up3(-w, 2.1, -1.45), (0, 0, 1), (-1, 0, 0), 1.4, 2.0, 18)
    return p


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


ALL = dict(butcher=butcher, grocery=grocery, gear=gear, keeper=keeper, sleeper=sleeper, bees=bees, two=two, washer=washer)

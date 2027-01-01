"""The butcher's house: a long cool hall under a hill of turf, its wide porch and its gable of ox-blood boards look at the road. On the gable the whole trade hangs as a sign, a board cow
with the cuts marked on it (no face), and beside the way in the biggest cleaver of all stands in its stump. In the frame of the house, see layout.json."""
import numpy as np

import craft
import plants
from houses import blades, flap, gable, grass_on, hangs, lantern
from craft import barrel, basket, bench, bucket, climber_on, fleece, firewood, plain, ring, rope, shade, small, turned, turned_disc
from kit import step, tube, unit
from plants import clump
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, rect_walls, slab, stack

up3 = lambda x, y, z: np.array([x, y, z], float)
PORCH = 2.3                                                      # how far the roof reaches out over whoever waits
RED, PALE, STEEL = 'pale:red', 'cloth:cream', 'stone:snow'
X, Y, Z = np.eye(3)


def outline_cow():
    """from the side, head to the left, without a face: only what one would saw out of a board. x to the right, y up, about 2.7 long"""
    return np.array([(-1.42, .47), (-1.36, .60), (-1.20, .73), (-1.10, .76), (-1.17, .86), (-1.20, .99), (-1.11, .92), (-1.02, .82), (-.90, .84), (-.74, .84), (-.45, .90), (-.10, .86), (.35, .84), (.80, .88), (1.02, .86), (1.13, .76),
                     (1.19, .52), (1.20, .20), (1.17, .00), (1.24, -.22), (1.19, -.55), (1.21, -.76), (1.03, -.76), (1.01, -.52), (.93, -.24), (.72, -.10), (.60, -.20), (.48, -.12), (.10, -.18), (-.30, -.18), (-.46, -.10),
                     (-.48, -.38), (-.46, -.76), (-.64, -.76), (-.66, -.40), (-.74, -.06), (-.88, .10), (-.96, .34), (-1.10, .40), (-1.30, .38)]) * [1.0, 1.0]


def ears(q):
    """cuts an outline into triangles"""
    q = np.asarray(q, float)
    area = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    i = list(range(len(q)))
    if sum(area(q[0], q[k], q[k + 1]) for k in range(1, len(q) - 1)) < 0:
        i = i[::-1]
    out = []
    while len(i) > 3:
        for k in range(len(i)):
            a, b, c = i[k - 1], i[k], i[(k + 1) % len(i)]
            if area(q[a], q[b], q[c]) <= 1e-9:
                continue
            if any(min(area(q[a], q[b], q[p]), area(q[b], q[c], q[p]), area(q[c], q[a], q[p])) >= 0 for p in i if p not in (a, b, c)):
                continue
            out.append((a, b, c))
            i.pop(k)
            break
        else:
            break
    return out + [tuple(i)]


def board(p, stuff, q, m, x, y, thick, side=None, c=ONE):
    """a flat shape q (n, 2) sawn out of a board: m its zero, x and y its directions, thick towards whoever looks at it"""
    q, z = np.asarray(q, float), np.cross(x, y)
    T = np.array(ears(q))
    P = lambda k, o: m + q[k][..., :1] * x + q[k][..., 1:] * y + z * o
    for o, f in ((thick, 1), (0., -1)):
        t = T if f > 0 else T[:, ::-1]
        p[stuff].tris(P(t, o), q[t][..., ::-1] / 2. + .13, [np.tile(c, (3, 1))] * len(t))
    s = p[side or stuff]
    for i in range(len(q)):
        k = (i + 1) % len(q)
        a, b = P(np.array(i), 0.), P(np.array(k), 0.)
        l = np.linalg.norm(b - a)
        d = np.cross(b - a, z)
        quad(s, [a, b, b + z * thick, a + z * thick], [[0, 0], [0, l / 2], [.05, l / 2], [.05, 0]], ONE * [.7, 1, 1, 1], d if sum_area(q) > 0 else -d)


def sum_area(q):
    return .5 * np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1])


def stripe(p, stuff, pts, m, x, y, wide, out):
    """a painted line on a board"""
    pts, z = np.asarray(pts, float), np.cross(x, y)
    for a, b in zip(pts, pts[1:]):
        d = (b - a) / np.linalg.norm(b - a)
        n = np.array([-d[1], d[0]]) * wide / 2
        q = [a - n - d * wide * .3, b - n + d * wide * .3, b + n + d * wide * .3, a + n - d * wide * .3]
        quad(p[stuff], [m + k[0] * x + k[1] * y + z * out for k in q], [[k[0] / 2, k[1] / 2] for k in q], ONE, z)


def cow(p, m, size=1.):
    """the sign. Its lines never run on over each other: every one ends where it meets another"""
    q = outline_cow() * size
    board(p, 'cloth:cream', q, m, X, Y, .07, 'pale')
    for l in ([(-.80, .82), (-.72, .30), (-.80, .02)], [(-.20, .86), (-.26, .28)], [(.22, .82), (.20, .30)], [(.66, .84), (.56, .30), (.66, -.10)], [(-.72, .30), (-.26, .28), (.20, .30), (.56, .30)], [(-.02, .27), (-.06, -.15)], [(.61, .52), (1.16, .44)], [(-.44, .02), (-.05, .03)]):
        stripe(p, 'cloth:red', np.array(l) * size, m, X, Y, .045 * size, .078)


def cleaver(p, m, long, d, up, out=ONE):
    """m: where the edge's near end stands in the wood. d: along the edge, up: from the edge to its back. The handle goes on along the back"""
    d, up = unit(np.asarray(d, float)), unit(np.asarray(up, float))
    z = np.cross(d, up)
    s = long
    q = np.array([(0, 0), (.30, -.035), (.70, -.035), (1.0, .02), (1.03, .50), (.95, .60), (.0, .56), (-.04, .30)]) * s
    board(p, 'stone', q, m - z * .035 * s, d, up, .07 * s, 'iron:snow')
    for o, zz in ((.036 * s, z), (-.036 * s, -z)):                    # the ground edge catches the light
        e = np.array([(0, 0), (.30, -.035), (.70, -.035), (1.0, .02), (.995, .12), (.70, .07), (.30, .07), (0.0, .10)]) * s
        for i in range(3):
            quad(p[STEEL], [m + e[k][0] * d + e[k][1] * up + zz * .004 + z * o for k in (i, i + 1, 6 - i, 7 - i)], [[0, 0], [.2, 0], [.2, .1], [0, .1]], ONE, zz)
        turned_disc(p['iron:char'], m + d * .86 * s + up * .44 * s + z * o + zz * .006, .05 * s, 9, zz)
    a = m + up * .46 * s
    tube(p['beam'], [a + d * .02 * s, a - d * .12 * s, a - d * .36 * s, a - d * .62 * s, a - d * .70 * s], np.array([.052, .058, .050, .066, .045]) * s, 8, 2., plain, .03, 3, close=True)
    tube(p['iron'], [a - d * .03 * s, a - d * .10 * s], [.066 * s] * 2, 8, 2., plain, close=True)


def stump(p, m, r, h, seed=0, roots=(1.1, 2.8, 4.5, 6.2)):
    """roots: which way each of them goes, in radians from +x towards +z"""
    g = np.random.default_rng(seed)
    turned(p['bark'], m, [(r * 1.30, -.3), (r * 1.18, .02), (r * 1.02, h * .3), (r, h * .7), (r * .97, h - .05), (r * .93, h)], 14, .2, False, .05, seed)
    a = .2 + 2 * np.pi * np.arange(15) / 14
    e = np.stack([np.cos(a), 0 * a, -np.sin(a)], 1) * r * .94 + m + [0, h, 0]
    for i in range(14):
        p['end'].tris([[m + [0, h + .015, 0], e[i], e[i + 1]]], [[[.5, .5], [.5 + r / 2 * np.cos(a[i]), .5 + r / 2 * np.sin(a[i])], [.5 + r / 2 * np.cos(a[i + 1]), .5 + r / 2 * np.sin(a[i + 1])]]], [np.tile(ONE, (3, 1))])
    for k, b in enumerate(roots):
        o = up3(np.cos(b), 0, np.sin(b))
        tube(p['bark'], [m + o * r * .8 + [0, .26, 0], m + o * r * 1.3 + [0, .10, 0], m + o * r * (1.75 + .2 * g.random()) - [0, .10, 0]], [.20, .13, .05], 6, 2., plain, .06, k)


def grindstone(p, m, r=.34):
    for sg in (-1, 1):
        beam_box(p['beam'], m + [sg * .19, .27, 0], Y, X, Z, [.62, .09, .16])
    slab(p['wood'], m + [0, .06, 0], [.34, .10, .74])
    c = m + [0, .60, 0]
    a = np.linspace(0, 2 * np.pi, 17)
    e = np.stack([0 * a, np.sin(a), np.cos(a)], 1) * r + c
    for i in range(16):
        quad(p['stone'], [e[i] - X * .06, e[i] + X * .06, e[i + 1] + X * .06, e[i + 1] - X * .06], [[0, i * .06], [.06, i * .06], [.06, i * .06 + .06], [0, i * .06 + .06]], ONE, e[i] - c)
    turned_disc(p['stone'], c + X * .06, r, 16, (1, 0, 0)), turned_disc(p['stone'], c - X * .06, r, 16, (-1, 0, 0))
    tube(p['iron'], [c - X * .26, c + X * .26, c + X * .30, c + X * .31 - Y * .02, c + X * .31 - Y * .20, c + X * .44 - Y * .21], [.02] * 6, 5, 2., plain, close=True)
    p.stops.append([m, .42, .92])


def sujuk(p, a, b, many, seed=0, long=.34):
    """horseshoes of sausage from beef, dark and dry, on a pole"""
    g = np.random.default_rng(seed)
    d = unit(b - a)
    for k in range(many):
        m = a + (b - a) * (k + .5 + g.normal() * .06) / many
        w, l = .075 + .02 * g.random(), long * g.uniform(.86, 1.1)
        s = unit(d + Z * g.normal() * .2 if abs(d[0]) > .5 else d + X * g.normal() * .2)
        t = np.linspace(-1, 1, 7)
        pts = [m - Y * (.02 + (1 - x * x) ** .6 * l) + s * w * x for x in t]
        tube(p['cloth:red'], pts, [.012, .022, .024, .025, .024, .022, .012], 6, 2., lambda q, t, k: np.tile(ONE * [.62, 1, 1, 1], (len(q), 1)), .06, seed + k)


def leaf(p, o, wide, high, side):
    """its door: heavy boards in the same red"""
    craft.leaf(p, wide, high, RED, side, .16, 3, .07)


def own():
    """what moves on the outside: the one sheep that has found the safest place in the village, on the butcher's roof. Its head is down in the grass or turned into its wool,
    it is black like coal and has no face. one_there.py writes it to game/village/butcher/own.glb. Zero between its feet, it looks along +z"""
    b, q = Pile(), Pile()
    g = np.random.default_rng(4)
    m, n = 9, 11
    t, a = np.linspace(0, np.pi, m), np.linspace(0, 2 * np.pi, n + 1)
    lump = 1 + .055 * g.normal(size=(m, n))
    lump = np.concatenate([lump, lump[:, :1]], 1)
    R = np.sin(t)[:, None] ** .62 * lump
    P = np.stack([.29 * R * np.cos(a), .66 + .30 * R * np.sin(a) + .03 * np.cos(t)[:, None] ** 2, -.47 * np.cos(t)[:, None] * (1 + .03 * g.normal(size=(m, n + 1)))], -1)
    P[:, -1] = P[:, 0]
    c = np.clip(.80 + .22 * (P[..., 1:2] - .6) / .27, .45, 1) * [1, 0, 0, 0]
    i, k = np.meshgrid(np.arange(m - 1), np.arange(n), indexing='ij')
    e, w = (i * (n + 1) + k).ravel(), n + 1
    uv = np.stack(np.broadcast_arrays(a / 2 / np.pi, t[:, None] * .25), -1).reshape(-1, 2)
    b['fleece'].mesh(P.reshape(-1, 3), np.concatenate([np.stack([e, e + 1, e + w + 1], 1), np.stack([e, e + w + 1, e + w], 1)]), uv, c.reshape(-1, 4))
    for x, z, bow in ((-.12, .30, .03), (.13, .33, -.02), (-.13, -.31, -.03), (.12, -.29, .02)):
        tube(b['iron'], [up3(x, .52, z), up3(x * 1.02, .26, z + bow), up3(x, .03, z), up3(x, 0, z + .03)], [.050, .034, .028, .036], 6, 2., plain)
    # the neck and the head, hung from where the neck begins (zero there)
    tube(q['fleece'], [up3(0, .03, -.10), up3(0, -.05, .06), up3(0, -.16, .15)], [.15, .125, .085], 8, 2., plain)
    tube(q['iron'], [up3(0, -.13, .13), up3(0, -.22, .185), up3(0, -.36, .235), up3(0, -.43, .25), up3(0, -.45, .25)], [.070, .078, .058, .046, .02], 7, 2., plain)
    for sg in (-1, 1):
        tube(q['iron'], [up3(sg * .06, -.17, .15), up3(sg * .13, -.185, .13), up3(sg * .19, -.215, .13)], [.022, .032, .008], 5, 2., plain)
    return dict(Sheep=b, Head=q)


def outside(h):
    p, (w, d) = Pile(), np.array(h['inside']) / 2 + h['wall']
    door, hatch = (next(o for o in h['openings'] if o['kind'] == k) for k in ('door', 'hatch'))
    r = Hood(gable(w, d, 2.62, 3.75, PORCH + .55, PORCH + .15, .55, 1.62, .30, .0, (1.9, -.12, .5), .30, .05, .10, .10), 19, 21, .46, .06, 3)
    r.put(p['grass'], p['earth']), r.hem(p['straw'], .20)
    hangs(p, r)
    rect_walls(p['field'], h, r.under, None, False, low=-1.6, jambs=p['field'])
    under = lambda x, z: float(r.under(x, z))
    g = np.random.default_rng(8)

    # ---- the gable: boards painted with ox blood and oil, over the stone
    foot = 2.86
    n = 30
    e = np.linspace(-w + .05, w - .05, n + 1)
    for i in range(n):
        x = (e[i] + e[i + 1]) / 2
        t = min(under(e[i], d + .04), under(e[i + 1], d + .04)) + .10
        if t - foot > .15:
            beam_box(p[RED], up3(x, (foot + t) / 2, d + .035 + .010 * (i % 2)), Y, X, Z, [t - foot, e[i + 1] - e[i] - .012, .05], shade(.74 + .26 * g.random()))
    beam_box(p['beam'], up3(0, foot - .06, d + .07), X, Y, Z, [2 * w - .06, .24, .16])
    cow(p, up3(.10, 4.18, d + .10), 1.22)
    if not PLAIN[0]:
        for x in (-2.35, 2.2):
            q = up3(x, 3.78, d + .06)
            e_ = craft.bracket(p, q, .46)
            lantern(p, e_, 1.15)
    # ---- the porch: two trunks painted red carry the roof, each ends in it
    zz = d + PORCH - .12
    for k, x in enumerate((-w - .16, w + .16)):
        post(p[RED], up3(x, -.7, zz - (.1 if abs(x) > w else 0)), up3(x * .985, under(x * .97, zz - .1) + .18, zz - .1), .135, k + 1, 9)
        turned(p['stone'], up3(x, 0, zz - (.1 if abs(x) > w else 0)), [(.27, -.7), (.26, .10), (.20, .24)], 9, k, True, .05, k)
        p.stops.append([up3(x, 0, zz), .20, None])
    for sg in (-1, 1):                                                # the plates the roof lies on, from the wall outwards
        beam(p['beam'], up3(sg * (w + .06), 2.50, d - .2), up3(sg * (w + .10), 2.50, zz + .25), .20, .20)
    # flagstones, dry under the roof, and one long step up to them
    slab(p['field'], up3(0, -.42, d + PORCH / 2 + .02), [2 * w + .7, .76, PORCH + .10], 0., shade(.8))
    z = d + .02
    for deep in (.58, .66, .54, .58):
        x = -w - .38
        while x < w + .34:
            l = min(g.uniform(.80, 1.40), w + .38 - x)
            if w + .38 - x - l < .45:
                l = w + .38 - x
            slab(p['stone'], up3(x + l / 2, -.035 + g.normal() * .003, z + deep / 2), [l - .03, .07, deep - .03], g.normal() * .006, shade(.84 + .16 * g.random()))
            x += l
        z += deep
    x = -w - .30
    while x < w + .25:
        l = min(g.uniform(1.0, 1.7), w + .30 - x)
        if w + .30 - x - l < .6:
            l = w + .30 - x
        slab(p['stone'], up3(x + l / 2, -.29 + g.normal() * .006, z + .20), [l - .02, .24, .46], g.normal() * .012, shade(.84 + .16 * g.random()))
        x += l

    # ---- the way in and the window
    craft.frame(p, door['from'], door['to'], door['high'], d, h['wall'], 'beam', .20, .16)
    a, b, lo, hi = hatch['from'], hatch['to'], hatch['low'], hatch['high']
    for x in (a - .08, b + .08):
        beam_box(p['beam'], up3(x, (lo + hi) / 2, d + .02), Y, X, Z, [hi - lo + .2, .18, .18])
    slab(p['stone'], up3((a + b) / 2, lo - .05, d + .10), [b - a + .5, .12, .44], 0.)
    flap(p, h, RED, 4)
    q = next(o for o in h['openings'] if o['kind'] == 'light')           # the cold room's window, to the north: glass in lead, the room behind it
    craft.glass(p, up3(w - .20, (q['low'] + q['high']) / 2, (q['from'] + q['to']) / 2), -Z, q['to'] - q['from'], q['high'] - q['low'], 'scale', .4, .8, 5)
    # ---- before it the biggest cleaver
    m = up3(3.45, -h['stands'] - .05, d + PORCH + 1.65)                 # clear of the bridge's low wall and of the porch, all roots run towards the street
    stump(p, m, .80, .74, 4, (-.10, .75, 1.75, 2.75))
    t = np.radians(-28)
    dd = up3(np.cos(t), -.16, np.sin(t))
    cleaver(p, m + [0, .68, 0] - dd * .80, 1.62, dd, unit(Y + dd * .17 + Z * .10))
    p.stops.append([m, .90, None])
    for k in range(9):                                                # chips round it
        q = m + up3(np.cos(k * 2.4), 0, np.sin(k * 2.4)) * (1.1 + .5 * g.random())
        slab(p['end'], q + [0, .055, 0], [.10 + .10 * g.random(), .03, .06], g.random() * 6, ONE, tip=g.normal() * .3)
    # ---- things
    grindstone(p, up3(w - .60, 0, d + .80))
    bucket(p, up3(w - 1.10, .02, d + .52), .16, .27, 2)
    barrel(p, up3(-w + .42, .0, d + .55), .32, .80, 'water', 3)
    # chimney of the smoking oven
    c = (-w + .9, -d + 1.2)
    stack(p['field'], c, 3.2, 6.1, .56, .38, 5, (.12, -.05))
    p.smoke.append([up3(c[0] + .12, 6.1, c[1] - .05), .6])
    # two fleeces air over a pole at the west wall
    A, B = up3(w + 1.0, 1.50, 2.6), up3(w + 1.05, 1.48, .2)
    for q in (A, B):
        post(p['bark'], q * [1, 0, 1] - [0, .5, 0], q + [0, -.02, 0], .055, int(q[2] * 10) + 40, 6)
        p.stops.append([q * [1, 0, 1], .12, None])
    p.stops.extend([(A + (B - A) * k) * [1, 0, 1], .16, None] for k in np.linspace(.12, .88, 6))
    beam(p['bark'], A + [0, 0, .05], B - [0, 0, .05], .08)
    for k, (f, lo_) in enumerate(((.27, .95), (.74, .80))):
        q = A + (B - A) * f
        for sg in (1, -1):
            fleece(p, q + [sg * .05, .06, 0], (0, 0, 1), 1.02, lo_ - .1 * (sg < 0), 6 + sg + 3 * k, (sg, 0, 0))
    firewood(p, up3(-w - .42, -h['stands'], -1.6), 2.6, 1.15, .46, np.pi / 2, 5)
    p.stops.extend([up3(-w - .42, 0, z), .30, 1.1] for z in np.linspace(-2.7, -.5, 5))
    # what grows up there
    g = np.random.default_rng(31)
    for k in range(70):
        u, v = .05 + .80 * g.random(), g.uniform(-.88, .88)
        q, nn = r.on(u, v)
        kind = [(plants.DAISY, .55, .34), (plants.WEED, .5, .30), (plants.FLAT, .5, .26), (plants.POPPY, .5, .34)][int(g.random() * 3.3)]
        clump(p['@'], kind[0], q, kind[1] * (.8 + .5 * g.random()), kind[2] * (.8 + .5 * g.random()), g.random() * 3, 2, k, .5)
    grass_on(p, r, 380, 32, tall_=.26)
    climber_on(p, plants.IVY, up3(w, 2.5, -1.8), (0, 0, -1), (1, 0, 0), 2.6, 2.4, 3)
    climber_on(p, plants.IVY, up3(-w, 2.5, 3.0), (0, 0, 1), (-1, 0, 0), 2.2, 2.0, 4)
    return p

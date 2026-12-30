"""The long low house where somebody is always asleep. It stands on a wall of field stones above its yard, its straw comes down over its windows like lids over tired eyes, is
pushed up over the door, and at one end it runs out into the tip of a nightcap that would lie on the ground if nobody had put a pole under it. Its measures are in
house_sleeper.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the floor in the middle, +z out of the front, +x to the right for whoever
looks at the front from the street. The ground lies 0.4 lower. What moves (lids, the ball of wool, the hammock) is made by game/village/sleeper/sleeper.gd, its inside by
tools/shops/make_sleeper.py: both ask here where things are."""
import numpy as np

import craft
import plan as at
import plants
from craft import barrel, bench, bucket, climber_on, firewood, frame, pumpkin, ring, shade, small, tall, turned, turned_disc
from houses import half, hangs, lantern, up3
from kit import stone, step, tube, unit
from plants import clump
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, rect_walls, sheet, slab, stack

LOW = -.4                                                        # the ground round it
DOOR = 1.35                                                      # its middle
DEEP = .22                                                       # so deep in the wall stands the horn of a window
CHIMNEY = (-4.75, -.55)
TIP = up3(7.58, 1.62, 2.30)                                       # where the nightcap ends
WINDOWS = at.HOUSES['sleeper']['windows']                       # [side, along it, how high its middle, wide, high]


def skin(u, v):
    """the outside of its straw"""
    w, d = 6.2, 3.2
    x0, a, front = u * 2 - 1, np.abs(v), v < 0
    left, right = step(-.70, -1., x0), step(.66, 1., x0)
    x = x0 * (w + .74) * (1 - .05 * (1 - a) * left)
    crest = 5.42 - .26 * np.exp(-((x + .3) / 2.3) ** 2) - .95 * left ** 1.4 - .62 * right ** 1.4 + .05 * np.sin(x * 1.9)
    brow = np.exp(-(np.abs(x - DOOR) / 1.42) ** 3.4)
    eave = np.where(front, 1.98 + .92 * brow + .05 * np.sin(x * 1.3 + 1), 1.62 + .04 * np.sin(x * 1.7))
    out = np.where(front, d + .98 + .34 * brow, d + .80)
    y = eave + (crest - eave) * (1 - a ** 1.38)
    z = -.2 + np.where(front, 1, -1) * (out - np.where(front, -.2, .2)) * (a + .10 * np.sin(np.pi * a))
    return x, y, z


def nightcap(p):
    """at one end the ridge runs on as a fat bundle of straw, bound with ropes, and falls over like the tip of a nightcap"""
    way = at.curve(np.array([(4.6, 4.05, -.2), (5.9, 3.98, -.2), (6.85, 3.95, -.02), (7.42, 3.55, .45), (7.62, 2.85, 1.10), (7.66, 2.20, 1.75), TIP]), .20)
    k = np.linspace(0, 1, len(way))
    r = np.interp(k, [0, .25, .45, .65, .85, 1], [.86, .84, .68, .46, .27, .15])
    many = 7
    bind = np.linspace(.34, .93, many)
    waist = sum(np.exp(-((k - b) / .012) ** 2) for b in bind)
    full = r * (1 + .06 * np.abs(np.sin((k - .34) / .59 * np.pi * (many - 1)))) * (1 - .10 * waist)
    out = way[:, 0] > 6.22                                          # it begins in the overhang: inside one must not see it
    tube(p['straw'], way[out], full[out], 14 if not PLAIN[0] else 7, 2., lambda q, t, a: np.tile(ONE * [.95, 1, 1, 1], (len(q), 1)), .03, 3)
    tube(p['ends'], [way[-1] - (way[-1] - way[-2]) * .2, way[-1] + (way[-1] - way[-2]) * .1], [full[-1] * .98, full[-1] * .7], 10, 2., craft.plain, .05, 4, close=True)
    if PLAIN[0]:
        return
    d = unit(np.gradient(way, axis=0))
    for b in bind:                                                 # its ropes
        q = np.array([np.interp(b, k, way[:, i]) for i in range(3)])
        n = unit(np.array([np.interp(b, k, d[:, i]) for i in range(3)]))
        ring(p['wicker'], q, np.interp(b, k, full) + .014, .028, 8, n, .8)
    g = np.random.default_rng(6)
    for _ in range(26):                                            # and straws that got loose at its end
        a = g.random() * 6.28
        o = unit(np.cross(d[-1], up3(np.cos(a), .3, np.sin(a))))
        q = way[-1] + o * full[-1] * .8
        e = q + d[-1] * g.uniform(.06, .16) + o * g.uniform(.0, .05)
        s = np.cross(o, d[-1]) * .008
        for t in ((q - s, q + s, e), (q + s, q - s, e)):
            p['straw'].tris([t], [[[0, 0], [.01, 0], [.005, .06]]], [np.tile(ONE, (3, 1))])


def roof():
    return Hood(skin, 27, 19, .36, .045, 17, eave=.40)


def at_wall(side):
    """how a place (along a wall, height, metres out of its outer face) becomes one of the house, and which way is out"""
    w, d = half(at.HOUSES['sleeper'])
    return {'front': (lambda s, y, o: up3(s, y, d + o), up3(0, 0, 1)), 'back': (lambda s, y, o: up3(s, y, -d - o), up3(0, 0, -1)),
            'right': (lambda s, y, o: up3(w + o, y, s), up3(1, 0, 0)), 'left': (lambda s, y, o: up3(-w - o, y, s), up3(-1, 0, 0))}[side]


def eye(p, side, s, y, w, h):
    """a window deep in the wall: one pane of horn, no bar in it, a hewn frame, a sill of stone. Its lid hangs on the lintel and belongs to the game"""
    f, out = at_wall(side)
    along = unit(f(1, 0, 0) - f(0, 0, 0))
    m = f(s, y, -DEEP)
    p.lamps.append((f(s, y, .45), .45))
    quad(p['glow:room'], [f(s - w / 2, y - h / 2, -DEEP), f(s + w / 2, y - h / 2, -DEEP), f(s + w / 2, y + h / 2, -DEEP), f(s - w / 2, y + h / 2, -DEEP)], [[0, 0], [.2, 0], [.2, .2], [0, .2]], ONE, out)
    dye = ('mauve', 'sage', 'ochre', 'blue')[[tuple(q) for q in WINDOWS].index((side, s, y, w, h))]      # the curtains one also sees from inside: a window with nothing in it is a black hole
    for a, b in ((-w / 2, -w / 2 + .40), (w / 2 - .34, w / 2)):
        t = np.linspace(a, b, 7)
        P = np.array([[f(s + e, y + v * h / 2, -DEEP + .035 + .020 * np.cos(i * 2.9)) for i, e in enumerate(t)] for v in (-1, 1)])
        sheet(p['cloth:' + dye], P, out, 1.)
    for k in (-1, 1):
        beam_box(p['beam'], f(s + k * (w / 2 + .03), y, -DEEP / 2 + .02), [0, 1, 0], along, out, [h + .04, .13, DEEP + .08], shade(.9))
    beam_box(p['beam'], f(s, y + h / 2 + .07, -DEEP / 2 + .03), along, [0, 1, 0], out, [w + .34, .17, DEEP + .12], shade(.95))
    beam_box(p['stone'], f(s, y - h / 2 - .05, -DEEP / 2 + .07), along, [0, 1, 0], out, [w + .34, .10, DEEP + .22])


def lids():
    """where the lids of the windows hang: the middle of the hinge, which way is out, how wide, how long"""
    return [(at_wall(side)[0](s, y + h / 2 + .02, .085), at_wall(side)[1], w + .12, h + .02) for side, s, y, w, h in WINDOWS]


def lid(wide=1.17, long=.82):
    """what hangs before a window: a mat of straw between two rods. Zero is the middle of its hinge, it hangs down, its front is +z. All windows are of one size"""
    p = Pile()
    x, y = np.linspace(-wide / 2, wide / 2, 9), np.linspace(0, -long, 6)
    for s in (1, -1):
        P = np.array([[up3(a, b + (.012 * np.sin(a * 21) if k == 5 else 0), s * (.026 + .006 * np.cos(a * 34 + k * 3.1))) for a in x] for k, b in enumerate(y)])
        sheet(p['straw'], P, up3(0, 0, s), 1.2)
    for a, b in ((-wide / 2, -1), (wide / 2, 1)):
        quad(p['straw'], [up3(a, 0, -.026), up3(a, 0, .026), up3(a, -long, .026), up3(a, -long, -.026)], [[0, 0], [.05, 0], [.05, .5], [0, .5]], ONE, up3(b, 0, 0))
    for b in (-.012, -long + .03):
        tube(p['wood'], [up3(-wide / 2 - .05, b, .0), up3(wide / 2 + .05, b, .0)], [.040, .036], 6, 2., craft.plain, .06, 3, close=True)
    return p


def leaf(p, o, wide, high, side):
    """its door: broad old planks under a bent top, with a round hole to look out through, stopped with a rag because it draws"""
    g, n = np.random.default_rng(5), 5
    e = np.linspace(0, wide, n + 1) + np.concatenate([[0], g.normal(size=n - 1) * .014, [0]])
    top = lambda t: high - .005 - o['arch'] * .63 * np.abs(2 * t / wide - 1) ** 2      # as the lintel over it bends, see craft.frame
    P = lambda x, y, z: up3(side * x, y, z)
    for q in e[1:-1]:                                              # a strip behind each joint: no light gets through
        for z in (1, -1):
            quad(p['green'], [P(q - .02, .02, .001 * z), P(q + .02, .02, .001 * z), P(q + .02, top(q) - .01, .001 * z), P(q - .02, top(q) - .01, .001 * z)], [[0, 0], [.02, 0], [.02, 1], [0, 1]], shade(.5), up3(0, 0, z))
    for i in range(n):
        a, b, m = e[i] + .004, e[i + 1] - .004, (e[i] + e[i + 1]) / 2
        c, u, z = shade(.78 + .22 * g.random()), .125 * int(g.integers(8)) + .02, .030 + .006 * g.random()
        for s in (1, -1):
            q = [P(a, .02, s * z), P(b, .02, s * z), P(b, top(b), s * z), P(m, top(m), s * z), P(a, top(a), s * z)]
            uv = [[u, 0], [u + .1, 0], [u + .1, -top(b) / 2], [u + .05, -top(m) / 2], [u, -top(a) / 2]]
            for t in ((0, 1, 2), (0, 2, 3), (0, 3, 4)):
                t = t if s * side > 0 else t[::-1]
                p['green'].tris([[q[j] for j in t]], [[uv[j] for j in t]], [np.tile(c, (3, 1))])
        for (x0, x1) in ((a, m), (m, b)):
            quad(p['green'], [P(x0, top(x0), -z), P(x1, top(x1), -z), P(x1, top(x1), z), P(x0, top(x0), z)], [[0, 0], [.1, 0], [.1, .03], [0, .03]], c, up3(0, 1, 0))
        for x, to in ((a, -1.), (b, 1.)):
            quad(p['green'], [P(x, .02, -z), P(x, .02, z), P(x, top(x), z), P(x, top(x), -z)], [[0, 0], [.03, 0], [.03, -high / 2], [0, -high / 2]], shade(.5), up3(side * to, 0, 0))
    for s in (1, -1):
        for y in (.36, 1.56):
            quad(p['iron'], [P(0, y - .055, s * .042), P(wide * .68, y - .016, s * .042), P(wide * .68, y + .016, s * .042), P(0, y + .055, s * .042)], [[0, 0], [.3, 0], [.3, .05], [0, .05]], ONE, up3(0, 0, s))
            turned_disc(p['iron'], P(wide * .68, y, s * .047), .050, 7, (0, 0, s))
        ring(p['iron'], P(wide - .16, .98, s * .062), .070, .012, 8, (0, 0, s))
        turned_disc(p['iron'], P(wide - .16, 1.05, s * .046), .036, 7, (0, 0, s))


def outside(h):
    p, (w, d) = Pile(), half(h)
    r = roof()
    r.thatch(p, rows=6, lift=.080, rag=.09, seed=17, fine=.46, fringe=(.05, .15), cap=.50)
    hangs(p, r)
    nightcap(p)
    holes = {}
    for side, s, y, wide, high in WINDOWS:
        holes.setdefault(side, []).append((s - wide / 2, s + wide / 2, y - high / 2, y + high / 2))
    rect_walls(p['plaster'], h, r.under, holes, False, LOW - .25, jambs=p['plaster'], foot=None)
    plinth(p, w, d)
    for q in WINDOWS:
        eye(p, *q)
    o = h['openings'][0]
    frame(p, o['from'], o['to'], o['high'], d, h['wall'], wide=.20, arch=o['arch'], out=.06, sill=False)
    for x0, z0, x1, z1, y in h['steps']:                         # two broad steps, worn hollow
        slab(p['stone'], up3((x0 + x1) / 2, (y + LOW) / 2 - .06, (z0 + z1) / 2), [x1 - x0, y - LOW + .12, z1 - z0], .02)
    slab(p['stone'], up3(DOOR, -.06, d - .16), [o['to'] - o['from'] + .10, .12, .52])
    # the chimney, field stones with a collar of straw where it comes out
    stack(p['field'], CHIMNEY, 5.0, 6.35, .45, .36, 19, (-.14, 0), 9)
    q = r.on(np.array([.105]), np.array([.12]))[0][0]
    p.smoke.append([up3(CHIMNEY[0] - .14, 6.35, CHIMNEY[1]), .4])
    # the pole under the nightcap: a young tree with a fork
    a, b = up3(TIP[0] + .22, LOW - .15, TIP[2] - .35), TIP + [.03, .20, -.42]
    post(p['bark'], a, b, .070, 3, 7)
    m = a + (b - a) * .80
    for k in (-1, 1):
        post(p['bark'], m, b + [.16 * k, .10, .13 * k], .046, 4 + k, 5)
    p.stops.append([a * [1, 0, 1], .16, None])
    things(p, w, d, r)
    return p


def plinth(p, w, d):
    """it stands on a wall of field stones that goes down to the yard and a little out of it, with a ledge of flat stones on top"""
    t = .13
    for a, b in (((w, d), (-w, d)), ((-w, -d), (w, -d)), ((-w, d), (-w, -d)), ((w, -d), (w, d))):
        a, b = np.array(a, float), np.array(b, float)
        L, dr = np.linalg.norm(b - a), unit(b - a)
        n = np.array([dr[1], -dr[0]])
        many = int(L / .8)
        x = np.linspace(-t, L + t, many + 1)
        gap = (w - DOOR - .85, w - DOOR + .85) if b[0] < a[0] else None      # before the door it ends at the floor
        if gap:
            x = np.unique(np.concatenate([x[(x < gap[0] - .2) | (x > gap[1] + .2)], gap]))
        for i in range(len(x) - 1):
            top = .16 if not gap or not gap[0] - .01 < (x[i] + x[i + 1]) / 2 < gap[1] else -.02
            f = lambda s, y, o: up3(*(a + dr * s + n * o)[[0]], y, (a + dr * s + n * o)[1])
            lean = .07
            for y0, y1, o0, o1 in ((LOW - .35, top, t + lean, t), ):
                quad(p['field'], [f(x[i], y0, o0), f(x[i + 1], y0, o0), f(x[i + 1], y1, o1), f(x[i], y1, o1)], [[x[i] / 2, -y0 / 2], [x[i + 1] / 2, -y0 / 2], [x[i + 1] / 2, -y1 / 2], [x[i] / 2, -y1 / 2]], ONE, up3(n[0], 0, n[1]))
            quad(p['stone'], [f(x[i], top, t + .02), f(x[i + 1], top, t + .02), f(x[i + 1], top + .07, -.02), f(x[i], top + .07, -.02)], [[x[i] / 2, 0], [x[i + 1] / 2, 0], [x[i + 1] / 2, .1], [x[i] / 2, .1]], ONE, up3(0, 1, 0))


@small
def slipper(p, m, turn, dye='red'):
    c, s = np.cos(turn), np.sin(turn)
    R = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    P = lambda x, y, z: np.asarray(m) + R @ up3(x, y, z)
    tube(p['cloth:' + dye], [P(0, .050, -.17), P(0, .052, -.10), P(0, .050, .0), P(0, .062, .10), P(0, .090, .165), P(0, .15, .19)], [.050, .062, .064, .062, .040, .010], 8, 2., craft.plain, 0., 1, start=[1, 0, 0], close=True)
    turned_disc(p['cloth:char'], P(0, .1135, -.075), .043, 8, (0, 1, 0))
    stone(p['fleece'], P(0, .165, .185), np.array([.055, .055, .055]), 3, 1., None, 0., 10)


def things(p, w, d, r):
    bench(p, up3(-3.75, LOW, d + .62), up3(-1.05, LOW, d + .62), .46, .46, under=True)
    stone(p['cloth:cream'], up3(-3.25, LOW + .53, d + .60), np.array([.56, .20, .38]), 7, 2., None, .04, 30, .15)
    slab(p['cloth:blue'], up3(-1.55, LOW + .52, d + .61), [.52, .12, .40], .06), slab(p['cloth:ochre'], up3(-1.53, LOW + .61, d + .61), [.48, .07, .38], -.05)
    slipper(p, up3(2.02, -.13, d + .30), .15), slipper(p, up3(2.20, -.13, d + .34), -.25)
    lantern(p, up3(2.62, 2.10, d + .30), .9)
    post(p['iron'], up3(2.62, 2.11, d - .02), up3(2.62, 2.12, d + .33), .014, 2, 4)
    firewood(p, up3(w + .13, LOW, -1.35), 2.1, 1.10, .46, np.pi / 2, 5, True)
    barrel(p, up3(-w - .50, LOW, d - .35), .36, .92, 'water', 3)
    bucket(p, up3(-w - .62, LOW, d + .42), .16, .27, 2, water=False)
    climber_on(p, plants.ROSE, up3(5.05, 2.0, d + .02), (1, 0, 0), (0, 0, 1), 1.1, 1.5, 11)
    climber_on(p, plants.IVY, up3(-w - .02, 2.5, -.4), (0, 0, -1), (-1, 0, 0), 2.2, 2.7, 12)
    tall(p, [(5.35 + .33 * k, LOW, d + .55 + .10 * (k % 2)) for k in range(4)], 2, 1.8, (0, 1, 2))
    pumpkins(p, w, d, r)
    behind(p, w, d)


def behind(p, w, d):
    """the back of the house: a blanket that airs under the eave and was forgotten there, flowers that sowed themselves, a bench nobody sat on for years"""
    x0, x1, z = -3.35, -1.55, -d - .20
    tube(p['wood'], [up3(x0 - .25, 1.60, z), up3(x1 + .22, 1.57, z)], [.030, .026], 6, 2., craft.plain, .05, 2, close=True)
    for x in (x0 - .12, x1 + .10):
        post(p['wood'], up3(x, 1.57, -d + .02), up3(x, 1.59, z - .02), .022, 3, 5)
    xs, ys = np.linspace(x0, x1, 9), np.array([1.63, 1.36, 1.20, .92, .76, .50, .34])
    for k in range(len(ys) - 1):                                   # stripes across it, nothing down it
        P = np.array([[up3(x, y - .03 * np.sin(1.75 * (x - x0)) * (1.63 - y), z - .036 - .035 * np.sin(x * 9 + y) * min((1.64 - y) * 1.5, 1)) for x in xs] for y in ys[k:k + 2]])
        for o in (0, .012):
            sheet(p['cloth:' + ('red', 'cream', 'blue', 'cream', 'ochre', 'cream')[k]], P + [0, 0, o], up3(0, 0, -1 if o == 0 else 1), 1.)
    tall(p, [(2.1 + .36 * k, LOW, -d - .42 - .12 * (k % 2)) for k in range(5)], 9, 1.7, (0, 1, 2))
    tall(p, [(-4.6 + .30 * k, LOW, -d - .40 - .10 * (k % 2)) for k in range(3)], 14, 1.5, (0, 1, 2))
    climber_on(p, plants.IVY, up3(w - 1.0, 1.75, -d - .02), (-1, 0, 0), (0, 0, -1), 1.7, 1.9, 15)
    bench(p, up3(-.65, LOW, -d - .45), up3(1.75, LOW, -d - .45), .40, .38)
    bucket(p, up3(1.30, LOW + .40, -d - .45), .15, .25, 5, water=True)


def pumpkins(p, w, d, r):
    """a pumpkin plant has climbed up on the roof. Nobody woke up in time to stop it"""
    way = [(-w - .75, LOW, d + .85), (-w - .80, LOW + .9, d + .95)] + [tuple(r.on(u, v, .10)[0]) for u, v in ((.045, -.93), (.075, -.74), (.13, -.60), (.19, -.66), (.26, -.52), (.33, -.58), (.39, -.42))]
    line = at.curve(np.array(way), .35)
    tube(p['bark:leaf'], line, np.linspace(.045, .012, len(line)), 5, 2., craft.plain, .1, 3)
    g = np.random.default_rng(18)
    for k, (u, v) in enumerate(((.05, -.90), (.07, -.80), (.09, -.70), (.14, -.62), (.18, -.72), (.21, -.62), (.26, -.50), (.29, -.60), (.35, -.55), (.39, -.42), (.12, -.52), (.24, -.68))):
        q, n = r.on(u, v, .10)
        clump(p['@'], plants.PUMPKIN, q, .85 + .3 * g.random(), .46 + .16 * g.random(), g.random() * 3, 2, 60 + k, .38, .66)
    for u, v, q in ((.115, -.66, .30), (.235, -.60, .38), (.345, -.50, .26)):
        m, n = r.on(u, v, .05)
        pumpkin(p, m - [0, q * .20, 0], q, int(u * 100), .0)
    for k in range(4):
        clump(p['@'], plants.PUMPKIN, up3(-w - .95 + .40 * k, LOW, d + .95 + .16 * (k % 2)), .9, .5, k, 2, 80 + k, .36, .66)
    pumpkin(p, up3(-w - .30, LOW - .03, d + 1.35), .30, 12), pumpkin(p, up3(-w + .30, LOW - .03, d + 1.30), .19, 14)
    p.stops += [[up3(-w - .30, LOW, d + 1.35), .33, LOW + .4]]

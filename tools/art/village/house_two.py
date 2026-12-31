"""Two neighbours who agree about nothing, under one roof: left it is combed, right it is shaggy. Its measures are in house_two.json, its place in layout.json, both insides in
tools/homes/two.py: the windows here are the ones there. outside(h) gives a Pile in the frame of the house: zero on the floor in the middle, +z out of the front, +x to the right for
whoever looks at the front from the street. yard(p): their two gardens and the line of white stones between them, in metres of the world."""
import numpy as np

import craft
import plan as at
import plants
from craft import barrel, basket, bench, bracket, broom, bucket, climber_on, crate, firewood, frame, heap, ladder, pot, pumpkin, ring, rope, shade, small, tall, turned, turned_disc, window
from houses import along, grass_on, half, hangs, lantern, side_window, up3
from kit import stone, step, tube, unit
from plants import clump
from sky import noise
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, sheet, slab, stack, wall

plain = craft.plain
NEAT, WILD = 'plaster:cream', 'plaster:brown'                    # what is dyed gets no weather from the builder: left nothing ever gets dirty, right we do it ourselves
BLUE = 'blue'
# (middle, half as wide, low, high): as WINDOWS in tools/homes/two.py
FRONT = ((-5.95, .50, 1.0, 1.95), (-2.05, .50, 1.0, 1.95), (1.825, .475, .95, 1.78), (6.05, .30, 1.22, 1.80))
LEFT, RIGHT = (-.05, .50, 1.0, 1.95), (.65, .50, 1.05, 1.90)
FIRE = -1.45                                                       # z of the two hearths, back to back at the wall between them


def roofs(h):
    w, d = half(h)
    def part(x0, x1, eave, back, ridge, sharp, rough, seed, brows, thick, front, nu, ends):
        c = (x0 + x1) / 2
        f = along((x1 - x0) / 2, d, eave, back, ridge, front, .75, .0, .0, [(x - c, bw, bh) for x, bw, bh in brows], 0., sharp, ends)
        def P(u, v):
            x, y, z = f(u, v)
            return x + c, y, z
        return Hood(P, nu, 15, thick, rough, seed)
    neat = part(-w - .75, .22, 2.42, 2.30, 7.05, 1.06, .008, 31, (), .34, .85, 13, .30)
    wild = part(-.42, w + .95, 2.02, 1.95, 6.62, 1.42, .085, 33, ((4.1, 1.15, .62), (1.75, .75, .20)), .50, 1.0, 15, .62)
    return neat, wild


def shell(p, h, under):
    """four walls, each neighbour's half in what they like: left smooth and pale, right loam, with the stones that look out of it"""
    w, d = half(h)
    t = h['wall']
    doors = [(o['from'], o['to'], o['low'], o['high']) for o in h['openings']]
    front = doors + [(m - a, m + a, lo, hi) for m, a, lo, hi in FRONT]
    for x0, x1, stuff in ((-w, 0., NEAT), (0., w, WILD)):
        s = p[stuff]
        had = len(s.v)
        for a, b, cut in (((x1, d), (x0, d), [(x1 - q[1], x1 - q[0], q[2], q[3]) for q in front if x0 < q[0] < x1]), ((x0, -d), (x1, -d), [])):
            wall(s, a, b, -.75, _top(under, a, b, t), t, cut, False, jambs=p['beam'])
        a, b = ((-w, d), (-w, -d)) if x0 < 0 else ((w, -d), (w, d))
        m, e, lo, hi = LEFT if x0 < 0 else RIGHT
        wall(s, a, b, -.75, _top(under, a, b, t), t, [(d - m - e, d - m + e, lo, hi) if x0 < 0 else (m - e + d, m + e + d, lo, hi)], False, jambs=p['beam'])
        for i in range(had, len(s.v)):
            v, c = s.v[i], s.c[i]
            if x0 < 0:
                c[:, 0] *= .80                                     # pale, but never as bright as the road in the sun
            else:                                                  # the loam has come off here and there, below it is green, and rain has run down it
                c[:, 0] *= .80 + .34 * noise(v, 22., 1.1)
                c[:, 1] = step(.50, .60, noise(v, 11., .75) + .14 * step(1.0, .1, v[:, 1])) * .95
                c[:, 2] = step(.55, -.15, v[:, 1] + 1.1 * (noise(v, 12., 1.3) - .5)) * .9 * (1 - .6 * c[:, 1])


def _top(under, a, b, t):
    a, b = np.array(a, float), np.array(b, float)
    dr = unit(b - a)
    into = np.array([-dr[1], dr[0]]) * t * .5
    return lambda x: under(*(a + dr * np.asarray(x)[:, None] + into).T) + .14


@small
def plinth(p, h):
    """what they stand on. Left blocks that a mason has cut, one like the other. Right whatever lay in the field"""
    w, d = half(h)
    g = np.random.default_rng(5)
    doors = [(o['from'], o['to']) for o in h['openings']]
    for a, b, n in (((0, d), (-w, d), (0, 1)), ((-w, d), (-w, -d), (-1, 0)), ((-w, -d), (0, -d), (0, -1))):
        a, b, n = np.array(a, float), np.array(b, float), np.array(n, float)
        L, dr = np.linalg.norm(b - a), unit(b - a)
        for k, (y, high_, out) in enumerate(((-.36, .28, .13), (-.07, .28, .10))):
            many = int(round(L / .62))
            for i in range(many + (k % 2)):
                x0, x1 = max(0, (i - .5 * (k % 2)) * L / many), min(L, (i + 1 - .5 * (k % 2)) * L / many)
                m = a + dr * (x0 + x1) / 2 + n * (out / 2 - .02)
                if n[1] > 0 and any(q0 - .35 < m[0] < q1 + .35 for q0, q1 in doors):
                    continue
                slab(p['stone'], up3(m[0], y, m[1]), [x1 - x0 - .012, high_, out + .04], -np.arctan2(dr[1], dr[0]), shade(.80 + .16 * g.random()))
    for a, b, n in (((w, d), (0, d), (0, 1)), ((w, -d), (w, d), (1, 0)), ((0, -d), (w, -d), (0, -1))):
        a, b, n = np.array(a, float), np.array(b, float), np.array(n, float)
        L, dr = np.linalg.norm(b - a), unit(b - a)
        x = .1
        while x < L - .1:
            s = g.uniform(.34, .74)
            m = a + dr * (x + s / 2) + n * .02
            x += s * .86
            if n[1] > 0 and any(q0 - .30 < m[0] < q1 + .30 for q0, q1 in doors) or n[1] < 0 and 2.6 < m[0] < 5.6:      # and none behind the boat
                continue
            stone(p['field'], up3(m[0], -.42, m[1]), np.array([s * (1 if n[1] else .5), g.uniform(.50, .86), s * (.5 if n[1] else 1)]), int(g.integers(1e6)), 2., None, .08, 9, 0.)
    for k in range(17):                                            # and here and there the loam has fallen off them
        f = int(g.integers(3))
        x, y, s = g.uniform(.3, w - .5), g.uniform(.3, 2.2) * g.uniform(.4, 1), g.uniform(.18, .34)
        q = [up3(x, y, d - .02), up3(w - .02, y, g.uniform(-d + .4, d - .4)), up3(x, y, -d + .02)][f]
        if f == 0 and (any(q0 - .4 < x < q1 + .4 for q0, q1 in doors) or any(abs(x - m) < e + .3 for m, e, *_ in FRONT)) or f == 1 and abs(q[2] - RIGHT[0]) < .9:
            continue
        stone(p['field'], q, np.array([s, s * .7, .15] if f != 1 else [.15, s * .7, s]), int(g.integers(1e6)), 2., None, .5, 9, 0.)


@small
def steps(p, h):
    a, b, c, e = h['steps']
    for q, bot in ((a, -.21), (b, -.45)):                          # left: two blocks, sharp and level
        slab(p['stone'], up3((q[0] + q[2]) / 2, (q[4] + bot) / 2, (q[1] + q[3]) / 2), [q[2] - q[0], q[4] - bot, q[3] - q[1]], 0., shade(.95))
    slab(p['cloth:blue'], up3(-4., a[4] + .008, 4.13), [.86, .016, .44], 0.)      # a mat, square before the door
    x0, z0, x1, z1, y = c                                           # right: slabs that broke long ago. One walks over them all the same
    for x, long, t, o in ((x0 + .52, 1.06, .02, 0.), (x1 - .38, .80, -.04, .015)):
        slab(p['field'], up3(x, y - .10 - o, (z0 + z1) / 2), [long, .20, z1 - z0 + .04], t, shade(.92))
    x0, z0, x1, z1, y = e
    for x, long, t in ((x0 + .36, .74, .05), (x0 + 1.12, .74, -.03), (x1 - .28, .60, .06)):
        slab(p['field'], up3(x, y - .14, (z0 + z1) / 2 + .02), [long, .28, z1 - z0 + .03], t, shade(.86))


def outside(h):
    p, (w, d) = Pile(), half(h)
    neat, wild = roofs(h)
    neat.thatch(p, stuff='straw:cream', rows=5, lift=.045, rag=.0, seed=31, cap=.40, fringe=None, fine=1.2, rafters=0)
    wild.thatch(p, rows=4, lift=.11, rag=.20, seed=33, cap=.55, fringe=(.12, .38), wild=.6, fine=.68, rafters=0)
    hangs(p, neat, wild)
    def under(x, z):
        y = np.where(np.asarray(x) < 0, neat.under(x, z), wild.under(x, z))
        return float(y) if y.ndim == 0 else y
    shell(p, h, under)
    plinth(p, h), steps(p, h)
    for o, a in zip(h['openings'], (0., .07)):
        frame(p, o['from'], o['to'], o['high'], d, h['wall'], 'beam', .17, a, .05, False)
    for x, z in ((-w + .10, 1), (w - .12, 1), (-w + .10, -1), (w - .12, -1)):      # corner posts, they end in the straw
        post(p['beam'], up3(x, .1, z * (d - .02)), up3(x, float(under(x, z * d)) + .05, z * (d - .02)), .12, int(abs(x) * 3 + z + 40), 6)
    post(p['beam'], up3(0, -.4, d), up3(0, float(under(-.05, d)) + .1, d), .13, 3, 6)      # and one where the one ends and the other begins
    # windows. Left they are all one size and stand open at one angle
    for k, (m, a, lo, hi) in enumerate(FRONT[:2]):
        window(p, m, (lo + hi) / 2, 2 * a, hi - lo, d - .15, shut=(BLUE, 2.95, 2.95), box=[(plants.DAISY, .36, .30)] * 3, seed=4 + k, panes='round')
    m, a, lo, hi = LEFT
    side_window(p, -w, (lo + hi) / 2, m, 2 * a, hi - lo, 7, (BLUE, 2.95, 2.95), [(plants.DAISY, .36, .30)] * 3, panes='round')
    m, a, lo, hi = FRONT[2]
    window(p, m, (lo + hi) / 2, 2 * a, hi - lo, d - .15, shut=('wood', 2.2, None), box=[(plants.WEED, .7, .55), (plants.POPPY, .5, .5)], seed=9, panes='tall')
    m, a, lo, hi = FRONT[3]
    window(p, m, (lo + hi) / 2, 2 * a, hi - lo, d - .15, shut=('green', None, 1.7), seed=10, panes='tall')
    m, a, lo, hi = RIGHT
    side_window(p, w, (lo + hi) / 2, m, 2 * a, hi - lo, 8, ('wood', 2.4, 1.2), panes='tall')
    chimneys(p, under)
    left_side(p, h, neat, under), right_side(p, h, wild, under)
    return p


def chimneys(p, under):
    """two homes, two fires, two chimneys: each comes out of the straw on its own side of the wall, and there is air between them"""
    x, z = -.72, FIRE                                              # left: cut stone, straight as a candle, a lid on four feet
    courses(p, 'stone', (x, z), 5.3, 8.10, (.36, .36), (0, 0), 0., 35, .36, 2)
    slab(p['stone'], up3(x, 8.16, z), [.90, .12, .90], 0., shade(.85))
    for a in (-.22, .22):
        for b in (-.22, .22):
            slab(p['stone'], up3(x + a, 8.31, z + b), [.12, .20, .12], 0., shade(.7))
    slab(p['stone'], up3(x, 8.45, z), [.84, .09, .84], 0., shade(.95))
    p.smoke.append([up3(x, 8.52, z), .30])
    x, z = .80, FIRE + .10                                         # right: field stones as they came. It leans away, and on it sits a pot that has slipped
    courses(p, 'field', (x, z), 5.0, 7.50, (.52, .35), (.26, .05), .20, 36, .34, 2)
    m = up3(x + .27, 7.46, z + .05)
    tube(p['clay'], [m, m + [.05, .20, 0], m + [.13, .44, .02]], [.21, .19, .22], 9, 1., plain, .02, 5), turned_disc(p['cloth:char'], m + [.131, .445, .02], .19, 9, (.33, .94, .05))
    p.smoke.append([m + [.14, .50, .02], .65])


@small
def courses(p, stuff, at_, low, high, half_, lean, turn, seed, tall_, many):
    """masonry: course on course, each a little different, their joints not over each other"""
    g = np.random.default_rng(seed)
    n = max(2, int(round((high - low) / tall_)))
    wild = stuff == 'field'
    for k in range(n):
        f = (k + .5) / n
        r = half_[0] + (half_[1] - half_[0]) * f
        y = low + (high - low) * f
        m = up3(at_[0] + lean[0] * f ** 1.4, y, at_[1] + lean[1] * f ** 1.4)
        t = turn * f + (g.normal() * .05 if wild else 0.)
        R = np.array([[np.cos(t), 0, np.sin(t)], [0, 1, 0], [-np.sin(t), 0, np.cos(t)]])
        h_ = (high - low) / n
        cut = np.linspace(-r, r, many + 1)[1:-1] + (.5 * (k % 2) - .25) * 2 * r / many
        xs = [-r, *cut, r] if many > 1 else [-r, (.35 if k % 2 else -.35) * r, r]
        for i, (a, b) in enumerate(zip(xs[:-1], xs[1:])):
            o = g.uniform(-.02, .035) if wild else 0.
            slab(p[stuff], m + R @ up3((a + b) / 2, 0, 0), [b - a - .012 + o, h_ - .014, 2 * r + o], t, shade(.70 + .28 * g.random()))


def left_side(p, h, roof, under):
    """everything has its place"""
    w, d = half(h)
    for x in (-2.7, -1.2):                              # behind the house two bushes, cut round, one like the other
        turned(p['wood'], up3(x, -.36, -d - .62), [(.24, 0), (.27, .34), (.24, .34)], 9)
        turned(p['earth:dark'], up3(x, -.36, -d - .62), [(.25, .30), (.01, .31)], 9)
        ball(p, up3(x, .36, -d - .62), .38)
        p.stops.append([up3(x, -.1, -d - .62), .30, None])
    b = bracket(p, up3(-3.02, 2.02, d), .42)
    lantern(p, b, .85)
    broom(p, up3(-4.89, .30, d + .13), up3(-4.89, 1.78, d + .08), 4), turned_disc(p['iron'], up3(-4.89, 1.72, d + .11), .03)
    for k in range(5):                                             # pots in a row, in each the same
        m = up3(-6.75 + .36 * k, -.35, d + .42)
        turned(p['clay'], m, [(.08, 0), (.12, .20), (.14, .21), (.14, .26), (.11, .25), (.004, .23)], 7, 0., False), clump(p['@'], plants.POPPY, m + [0, .22, 0], .36, .36, 0., 2, 5, .5)
    p.stops.append([up3(-6.75, -.2, d + .42), up3(-5.31, -.2, d + .42), .15])
    bench(p, up3(-2.95, -.35, d + .42), up3(-1.15, -.35, d + .42), .44, .36, 'pale')
    small_clogs(p, up3(-3.16, -.02, d + .20))
    # wood by the ruler, all along the gable, under it stones so that it stays dry
    ruled(p, w)
    hatch(p, w, 3.72)


@small
def ruled(p, w):
    """split wood, every piece as thick as the next, each in its place: a wall more than a stack"""
    for z0, z1 in ((-3.45, -1.45), (1.30, 3.45)):
        slab(p['stone'], up3(-w - .30, -.30, (z0 + z1) / 2), [.52, .16, z1 - z0], 0., shade(.8))
        p.stops.extend([up3(-w - .30, 0, z), .32, None] for z in np.linspace(z0 + .25, z1 - .25, 5))
        n, rows, d = int((z1 - z0) / .215), 7, .215
        y0, top = -.22, -.22 + d + 6 * d * .866
        slab(p['bark'], up3(-w - .24, (y0 + top) / 2, (z0 + z1) / 2), [.30, top - y0 - .05, z1 - z0 - .10], 0., shade(.22))
        t = np.arange(9) * 2 * np.pi / 9
        for r_ in range(rows):
            for k in range(n - r_ % 2):                            # round ones, each in the dip between the two below
                y, z, x = y0 + d / 2 + r_ * d * .866, z0 + (k + .5 + .5 * (r_ % 2)) * d + (z1 - z0 - n * d) / 2, -w - .47
                round_ = np.append(t, t[0]) + k
                ends = np.stack([np.full(9, x), y + np.sin(t + k) * d * .47, z + np.cos(t + k) * d * .47], 1)
                p['end'].mesh(ends, [[0, i, i + 1] for i in range(1, 8)], np.stack([.27 + np.cos(t) * .235, .27 + np.sin(t) * .235], 1), np.tile(shade(.50 + .07 * ((r_ * 2 + k) % 4)), (9, 1)))
                sheet(p['bark'], np.stack([ends[[*range(9), 0]], ends[[*range(9), 0]] + [.14, 0, 0]], 1), np.stack([np.zeros(10), np.sin(round_), np.cos(round_)], 1)[:, None], c=np.tile(shade(.62), (10, 2, 1)))
        slab(p['pale'], up3(-w - .30, top + .03, (z0 + z1) / 2), [.56, .035, z1 - z0 + .12], 0., shade(.62), tip=0.)


@small
def small_clogs(p, m):
    for k in (-.075, .075):
        tube(p['wood'], [m + [k, .03, .02], m + [k, .045, .10], m + [k, .035, .23], m + [k, .05, .28]], [.035, .042, .044, .012], 6, 2., plain, 0., 3, close=True)


@small
def hatch(p, w, y):
    """the loft's little door in the gable, a beam over it and a basket on a rope: so the pumpkins get up there"""
    x = -w
    for k in range(4):
        slab(p[BLUE], up3(x - .03, y + .02, -.33 + .22 * k), [.05, .92, .21], 0., shade(.84 + .05 * k))
    for z in (-.49, .49):
        beam_box(p['beam'], up3(x - .02, y, z), [0, 1, 0], [0, 0, 1], [1, 0, 0], [1.0, .11, .14], shade(.9))
    beam(p['beam'], up3(x - .02, y + .54, -.60), up3(x - .02, y + .54, .60), .16, .13)
    beam(p['beam'], up3(x + .3, y + .80, 0), up3(x - .82, y + .80, 0), .13, .15)
    turned(p['wood'], up3(x - .66, y + .52, 0), [(.075, 0), (.05, .04), (.075, .08)], 8)
    rope(p, up3(x - .66, y + .72, 0), up3(x - .66, y - .98, 0), 0., .010, n=2)
    basket(p, up3(x - .66, y - 1.42, 0), .24, .24, 'pumpkin', 3, 4, .09)
    for a in (0, 2.09, 4.19):
        rope(p, up3(x - .66 + .22 * np.cos(a), y - 1.19, .22 * np.sin(a)), up3(x - .66, y - .96, 0), 0., .006, n=2)


def right_side(p, h, roof, under):
    """and here nothing has"""
    w, d = half(h)
    g = np.random.default_rng(37)
    # the lantern hangs from a branch somebody stuck into the wall
    b = up3(2.98, 2.06, d)
    tube(p['bark'], [b - [0, .05, .1], b + [.02, .10, .22], b + [-.05, .13, .48], b + [-.02, .20, .66]], [.045, .038, .028, .012], 5, 2., plain, .1, 4)
    lantern(p, b + [-.04, .10, .44], .85)
    barrel(p, up3(2.72, -.36, d + .62), .32, .80, 'water', 7, True, (.10, .05))
    pot(p, up3(5.62, -.35, d + .52), .18, .30, (plants.WEED, .55, .55), 6), pot(p, up3(6.05, -.35, d + .80), .13, .20, None, 7, 'clay', True)
    crate(p, up3(.98, -.35, d + .62), (.72, .32, .46), .25, 'log', 9, .075, 5)
    # two oars, one of them repaired with half a spoon
    for k, (x, lean, long) in enumerate(((5.08, .10, 2.25), (5.26, .16, 2.05))):
        a, c = up3(x, -.35, d + .48), up3(x + lean, long - .45, d + .10)
        dr = unit(c - a)
        post(p['pale'], a, c - dr * .4, .022, 60 + k, 5)
        beam_box(p['pale' if k else 'wood'], c - dr * .2, dr, [1, 0, 0], np.cross(dr, [1, 0, 0]), [.5, .14, .025], shade(.95))
    floats(p, up3(6.95, 1.62, d + .05))
    # the wood has slid down, and it lies where it fell
    firewood(p, up3(w + .05, -.33, -2.95), 1.5, 1.05, .45, np.pi / 2, 4, False)
    logs(p, w, g)
    ladder(p, up3(w + 1.10, -.36, 2.35), up3(w + .30, 3.0, 2.15), .42, 9, (2, 5))
    p.stops.append([up3(w + .95, -.3, 2.32), .28, None])
    way_out(p, w)
    # a whole meadow has settled on the straw
    if not PLAIN[0]:
        for k in range(15):
            q, n = roof.on(.08 + .86 * g.random(), .80 * (1 - 2 * g.random()))
            clump(p['@'], (plants.WEED, plants.DAISY, plants.FLAT, plants.POPPY)[k % 4], q, .55, .38, g.random() * 3, 2, 90 + k, .5)
        grass_on(p, roof, 90, 38, (.05, .95), .86, .30)
    second_hull(p, up3(4.1, 0, -d))
    climber_on(p, plants.IVY, up3(3.0, 2.1, d + .02), (-1, 0, 0), (0, 0, 1), .75, 1.5, 13), climber_on(p, plants.IVY, up3(.62, 2.35, d + .02), (-1, 0, 0), (0, 0, 1), 1.1, 2.2, 17)
    climber_on(p, plants.IVY, up3(1.6, 2.4, -d - .02), (-1, 0, 0), (0, 0, -1), 2.6, 2.5, 14), climber_on(p, plants.IVY, up3(5.2, 2.3, -d - .02), (-1, 0, 0), (0, 0, -1), 2.8, 2.2, 15)
    climber_on(p, plants.ROSE, up3(w + .02, 2.7, 2.9), (0, 0, 1), (1, 0, 0), 1.5, 2.6, 16)


def second_hull(p, m):
    """the second try: too wide for the door it was to go in by. So it leans behind the house, and rain drums on it"""
    L, B = 3.4, 1.25
    t = np.linspace(-.985, .985, 9)
    def P(t, a):                                                   # a: from one gunwale over the keel to the other, -1 .. 1
        w = B / 2 * max(1 - abs(t) ** 2.4, 0) ** .7
        deep = .52 * (1 - .35 * abs(t) ** 3) * max(1 - abs(a) ** 2.2, 0)
        return m + [t * L / 2, .30 + a * w, -.16 - deep - (.30 - a * w) * .22]
    A = np.linspace(-1, 1, 7)
    for i in range(6):
        G = np.array([[P(q, a) for q in t] for a in (A[i], A[i + 1])])
        G[1] += [0, 0, -.018]
        sheet(p['wood' if i % 3 else 'pale'], G, G - (m + [0, .3, .5]), c=np.tile(np.array([1., .74])[:, None, None] * [1, 0, 0, 0], (1, 9, 1)))
    tube(p['wood'], [P(q, 0) + [0, 0, -.03] for q in t], np.full(9, .032), 4, 2., plain, close=True)
    for a in (-1, 1):
        tube(p['wood'], [P(q, a) for q in t], np.full(9, .034), 4, 2., plain, close=True)
    p.stops.append([m + [-1.2, 0, -.45], m + [1.2, 0, -.45], .35])


@small
def floats(p, m):
    """gourds on a cord, so that a net would swim. There is no net"""
    g = np.random.default_rng(3)
    turned_disc(p['iron'], m, .03)
    rope(p, m + [0, 0, .02], m + [.02, -.95, .03], .0, .008, n=2)
    for k in range(6):
        s = g.uniform(.10, .15)
        turned(p['plaster:onion' if k % 3 else 'clay'], m + [.05 * (-1) ** k, -.16 - .15 * k, .09], [(.02, -s * .5), (s * .5, -s * .3), (s * .55, 0), (s * .3, s * .4), (.012, s * .7)], 6, k)


@small
def logs(p, w, g):
    for k in range(7):
        a, q = g.random() * 6.28, up3(w + .85 + .6 * g.random(), -.27, -3.5 + 1.5 * g.random())
        dr = up3(np.cos(a), 0, np.sin(a)) * .2
        tube(p['bark'], [q - dr, q + dr], [.085, .08], 6, 2., plain, .1, k, close=True)


@small
def way_out(p, w):
    """how the boat is to get out one day: drawn on the wall with coal, as large as it has to be. The first stone is out already, and there it stayed"""
    z, y0 = -1.12, -.05
    t = np.linspace(0, np.pi, 12)
    pts = [(-.84, y0)] + [(-.84 * np.cos(a), 1.35 + .75 * np.sin(a)) for a in t] + [(.84, y0)]
    P = np.array([up3(w + .012, y, z + x) for x, y in pts])
    tube(p['cloth:char'], P, np.full(len(P), .020), 3, 2., plain)
    for k, (q, s) in enumerate(((up3(w + .62, -.24, -.65), .30), (up3(w + .50, -.26, -1.12), .24))):
        stone(p['field'], q, np.array([s, s * .75, s * .9]), 50 + k, 2., None, .1, 12)
    turned_disc(p['cloth:char'], up3(w + .014, .62, z - .35), .17, 7, (1, 0, 0))      # the hole it left


# ------------------------------------------------------------ the doors
def leaf(p, o, wide, high, side):
    if o['from'] < 0:                                              # five boards of one width, all blue
        return craft.leaf(p, wide, high, BLUE, side, 0., 3)
    craft.leaf(p, wide, high, 'wood', side, 0., 8)
    for z in (-.05, .05):                                          # mended with a piece of the boat, a little askew
        a, b = up3(side * .10, .52, z), up3(side * (wide - .08), .80, z)
        beam(p['pale'], a, b, .022, .19)


# ------------------------------------------------------------ their gardens
def yard(p):
    h = at.HOUSES['two']
    w, d = half(h)
    t = np.radians(h['turn'])
    def W(x, z, up=0.):
        q = at.outof(h['at'], h['turn'], [[x, z]])[0]
        return up3(q[0], float(at.height([q])[0]) + up, q[1])
    ax, az = up3(np.cos(t), 0, -np.sin(t)), up3(np.sin(t), 0, np.cos(t))      # the house's x and z in the world
    g = np.random.default_rng(77)
    bars = []
    # ---- the border: white stones, from the wall to the way, and nobody has ever moved one
    for k in range(14):
        stone(p['plaster:snow'], W(.03 * (-1) ** k, 4.35 + .34 * k, -.03), np.array([.21, .17, .21]), 5, 2., None, .15, 11, .4)
    # ---- left: a path of slabs all of one size, a bed on each side, edged with boards, and a hedge that is cut every morning
    for k in range(6):
        slab(p['stone'], W(-4., 5.36 + .64 * k, .015), [1.12, .09, .56], t, shade(.92))
    for x0, x1, kinds in ((-7.35, -4.85, ('cabbage', 'lavender')), (-3.15, -.65, ('leek', 'carrot'))):      # no gap across, or the garden has a cross in it for whoever looks down
        box_bed(p, W, t, x0, x1, 5.40, 8.10, kinds)
    for a, b in (((-8.15, 4.6), (-8.15, 8.75)), ((-8.15, 8.75), (-4.75, 8.75)), ((-3.25, 8.75), (-.42, 8.75))):
        bars += hedge(p, W, a, b)
    for x in (-4.86, -3.14):                                        # at the way in two balls, of course the same
        ball(p, W(x, 8.75, .92), .33)
    # ---- right: it grows
    for k, (x, z) in enumerate(((4.0, 5.55), (4.35, 6.2), (3.95, 6.85), (4.4, 7.5), (4.75, 8.15), (4.5, 8.8))):
        turned(p['field'], W(x, z), [(.36, -.10), (.33, .02), (.27, .035)], 7, k * 1.3, True, .08, 40 + k)
    planted_boat(p, W, ax, az, 2.15, 6.75, .42)
    if not PLAIN[0]:
        near_ = lambda x, z: abs(x - 4.3) < .62 or np.hypot((x - 2.15) / 1.7, (z - 6.75) / .9) < 1.
        for k in range(150):                                       # thick at the back, and it stops at the line as if it were cut
            x, z = g.uniform(.42, 8.5), g.uniform(4.9, 8.75)
            if near_(x, z) or z < 5.15 and 2.9 < x < 5.2:
                continue
            what, hi = ((plants.WEED, .62), (plants.DAISY, .40), (plants.POPPY, .50), (plants.FLAT, .52), (plants.WEED, .85), (plants.LAVENDER, .46))[int(g.integers(6))]
            clump(p['@'], what, W(x, z), hi * 1.15, hi * g.uniform(.8, 1.25), g.random() * 3, 2, 300 + k, .42)
        tall(p, [W(x, z) for x, z in ((.75, 4.75), (1.35, 4.62), (6.6, 4.7), (7.2, 4.62), (7.9, 5.0), (8.2, 6.1), (6.3, 6.9), (7.4, 7.6), (1.0, 8.1))], 5, 1.75)
    for k, (x, z, r) in enumerate(((6.1, 6.1, .27), (7.1, 6.75, .20), (5.75, 7.7, .23), (3.2, 8.2, .18))):      # pumpkins that went for a walk
        pumpkin(p, W(x, z, -.02), r, 20 + k, .05)
        if not PLAIN[0]:
            clump(p['@'], plants.PUMPKIN, W(x + .3, z + .1), 1.0, .48, k, 2, 500 + k, .4)
    from things import wattle
    q = lambda *pts: [list(W(x, z)[[0, 2]]) for x, z in pts]
    bars += wattle(p, q((8.6, 4.9), (8.75, 6.5), (8.6, 8.2), (7.6, 8.95), (5.4, 8.9)), .62, 61) + wattle(p, q((3.55, 8.95), (2.2, 9.0), (.42, 8.85)), .55, 62)
    return bars


def box_bed(p, W, t, x0, x1, z0, z1, kinds):
    """boards on edge, in them earth, raked in rows. On it things grow in step: one kind at the house, one towards the street"""
    for a, b in (((x0, z0), (x1, z0)), ((x0, z1), (x1, z1)), ((x0, z0), (x0, z1)), ((x1, z0), (x1, z1))):
        beam(p['pale'], W(*a, .08), W(*b, .08), .05, .30)
    n = 12
    P = np.array([[W(x, z0 + (z1 - z0) * i / n, .17 + .035 * (i % 2)) for x in np.linspace(x0, x1, 4)] for i in range(n + 1)])
    sheet(p['earth:dark'], P, np.array([0, 1., 0]))
    for z in (z0 + .55, (z0 + z1) / 2, z1 - .55):
        p.stops.append([W(x0 + .4, z, -.27), W(x1 - .4, z, -.27), .5])
    if PLAIN[0]:
        return
    m = (z0 + z1) / 2
    for kind, a, b in zip(kinds, (z0, m), (m, z1)):
        gap, rows = dict(cabbage=(.46, 2), leek=(.31, 3), carrot=(.31, 3), lavender=(.40, 3))[kind]
        for z in np.linspace(a + .25, b - .25, rows):
            for x in np.linspace(x0 + .24, x1 - .24, int((x1 - x0 - .4) / gap) + 1):
                q = W(x, z, .19)
                if kind == 'cabbage':
                    plants.cabbage(p, q + [0, .05, 0], .18, 7)
                else:
                    what, wide, hi = dict(leek=(plants.LEEK, .36, .50), carrot=(plants.CARROT, .40, .34), lavender=(plants.LAVENDER, .50, .42))[kind]
                    clump(p['@'], what, q, wide, hi, t + .8, 2, 4, .5, .95)


def hedge(p, W, a, b, tall_=.72, wide=.46):
    """a hedge like a wall: level, straight, its edges sharp"""
    a, b = np.array(a, float), np.array(b, float)
    L, dr = np.linalg.norm(b - a), unit(b - a)
    n = np.array([-dr[1], dr[0]]) * wide / 2
    g = np.random.default_rng(int(L * 10))
    many = max(2, int(L / .5))
    prof = ((-1, -.12), (-1, tall_ * .5), (-.97, tall_ - .03), (-.86, tall_), (0, tall_ + .01), (.86, tall_), (.97, tall_ - .03), (1, tall_ * .5), (1, -.12))
    e0, e1 = a - dr * wide / 2, b + dr * wide / 2
    top = np.mean([W(*a)[1], W(*b)[1]])
    P = np.array([[(lambda q: W(q[0], q[1], up))(e0 + (e1 - e0) * i / many + n * s) for s, up in prof] for i in range(many + 1)])
    P += g.normal(size=P.shape) * .008
    mid = P.mean(1, keepdims=True) - [0, .2, 0]
    c = np.tile(np.interp([q[1] for q in prof], [0, tall_], [.30, .50])[None, :, None] * [1, 0, 0, 0], (many + 1, 1, 1))
    sheet(p['moss:cabbage'], P, P - mid, .7, c=c)
    for i, o in ((0, 1), (-1, -2)):
        E = np.stack([P[i, :5], P[i, :3:-1]], 1)
        sheet(p['moss:cabbage'], E, np.tile(P[i].mean(0) - P[o].mean(0), (5, 2, 1)), .7, c=np.stack([c[i, :5], c[i, :3:-1]], 1))
    return [[W(*(a + (b - a) * k / 3), tall_ - wide / 2), W(*(a + (b - a) * (k + 1) / 3), tall_ - wide / 2), wide / 2 + .02] for k in range(3)]


def ball(p, m, r):
    s = p['moss:cabbage']
    had = len(s.v)
    turned(s, m, [(max(.01, np.cos(q)) * r, np.sin(q) * r) for q in np.linspace(-.5, .5, 7) * np.pi], 11)
    for i in range(had, len(s.v)):                                 # small leaves, and darker below
        s.u[i] = s.u[i] * 3
        s.c[i][:, 0] *= .42 + .16 * (s.v[i][:, 1] - m[1]) / r


def planted_boat(p, W, ax, az, x, z, turn):
    """the first real try. It leaked, so now it holds earth: half sunk, and full of everything"""
    L, B, T = 2.9, 1.12, .55
    c, s = np.cos(turn), np.sin(turn)
    fx, fz = ax * c - az * s, ax * s + az * c
    m = W(x, z, .30)
    def P(t, v, side):
        a = abs(t)
        w = B / 2 * (1 - a ** 2.6) ** .72
        y = T * (.42 * a ** 2.4) - v * T * 1.1
        return m + fx * (t * L / 2 * (1 - .13 * v * a)) + up3(0, y + .05 * t, 0) + fz * (side * w * (1 - max(v, 0.) ** 2.4) ** .62)
    ts = np.linspace(-.985, .985, 11)
    for sd in (-1, 1):
        for k, (v0, v1) in enumerate(((0., .30), (.27, .58), (.55, .95))):
            G = np.array([[P(t, v, sd) + fz * sd * o for t in ts] for v, o in ((v0, .0), (v1, .022))])
            sheet(p['wood' if k != 1 else 'pale'], G, fz * sd, c=np.tile(np.array([1., .8])[:, None, None] * [1, 0, 0, 0], (1, 11, 1)))
        G = np.array([[P(t, v, sd) - fz * sd * .02 for t in ts] for v in (0., .3)])
        sheet(p['wood'], G, -fz * sd, c=np.tile([.6, 0, 0, 0], (2, 11, 1)))
        tube(p['wood'], [P(t, 0., sd) for t in ts], np.full(11, .032), 4, 2., plain)
    for e in (-1, 1):
        tube(p['wood'], [P(e * .985, v, 1) * 1. for v in (-.22, 0., .5, .9)], [.032, .04, .04, .035], 5, 2., plain, close=True)
    G = np.array([[(P(t, .22, -1) * (1 - k) + P(t, .22, 1) * k) + [0, .05 * np.sin(np.pi * k), 0] for t in ts] for k in np.linspace(0, 1, 4)])
    sheet(p['earth:dark'], G, np.array([0, 1., 0]))
    p.stops += [[m + fx * -.95 + [0, -.25, 0], m + fx * .95 + [0, -.25, 0], .42]]
    if PLAIN[0]:
        return
    g = np.random.default_rng(8)
    for k in range(15):
        t = -.82 + 1.64 * k / 14
        q = P(t, .2, 1) * (.5 + .22 * (-1) ** k) + P(t, .2, -1) * (.5 - .22 * (-1) ** k)
        what, hi = ((plants.POPPY, .46), (plants.DAISY, .36), (plants.LAVENDER, .46), (plants.WEED, .55))[k % 4]
        clump(p['@'], what, q, hi * 1.2, hi * g.uniform(.85, 1.25), g.random() * 3, 2, 700 + k, .5)

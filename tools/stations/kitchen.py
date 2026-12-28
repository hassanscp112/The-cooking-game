"""The bodies that came with the big camp kitchen: the knives' bench, the stoves' long hearth of stones, the trough with water.
Shapes only, `make.py TILES kitchen` paints them into kitchen.glb and kitchen.png. Same directions as shapes.py: x along the table,
the cook stands at -z. Both tables are as high as the cart's counter, 1.00 m."""
import math

import numpy as np

from cartlib import RNG, Part, lerp, ngon, rect, unit, v3
from shapes import P, UP, carve, lantern, lid, loft, plank, rod

H = 1.0


def _round(p, x, z, r, low, high, mat, n=12, wob=.04, top=None):
    """a piece of trunk that stands upright"""
    out = [1 + RNG.uniform(-wob, wob) for _ in range(n)]
    rows = []
    for h, k in ((low, 1.16), (lerp(low, high, .22), 1.03), (lerp(low, high, .7), 1.), (high, 1.02)):
        rows.append([P(x + math.cos(-2 * math.pi * i / n) * r * k * out[i], h, z - math.sin(-2 * math.pi * i / n) * r * k * out[i]) for i in range(n)][::-1])
    loft(p, rows, mat, top=top)


def knives():
    """half of a thick trunk, split lengthwise, its flat side up: knives and boards. It lies on two rounds of the same tree"""
    p = Part('Knives')
    RNG.seed(31)
    W, D = .90, .36
    n, m = 12, 9
    wob = [[RNG.uniform(-.008, .012) for _ in range(n + 1)] for _ in range(m + 1)]
    rows = []
    for j in range(m + 1):
        x = -W + 2 * W * j / m
        deep = .325 + .018 * math.sin(j * 1.3) + (.03 if j in (0, m) else 0)
        row = []
        for i in range(n + 1):
            a = math.pi * i / n
            k = 0 if i in (0, n) else wob[j][i]
            row.append(P(x, H - .030 - (deep + k) * math.sin(a) ** .8, -math.cos(a) * (D + k)))
        rows.append(row)
    loft(p, rows, 'bark', closed=False, flip=True)
    top = lambda x, z: P(x, H, z)
    for s in (0, 1):                                         # the rim where the bark was cut away
        i = 0 if s == 0 else n
        for j in range(m):
            a, b = rows[j][i], rows[j + 1][i]
            q = [a, b, b + UP * .030, a + UP * .030]
            p.add(q, [[0, 1, 2, 3]] if s == 0 else [[3, 2, 1, 0]], [[(0, 0), (.2, 0), (.2, .03), (0, .03)]] if s == 0 else [[(0, .03), (.2, .03), (.2, 0), (0, 0)]], 'rind', tone=.5)
    for j, down in ((0, True), (m, False)):                  # the sawn ends
        ring = list(rows[j]) + [rows[j][-1] + UP * .030, rows[j][0] + UP * .030]
        lid(p, ring, 'oak', down=not down, tone=.55)
    z = -D
    for w in (.235, .262, .223):                             # worn as if it were three boards: make.py draws the cracks between
        lid(p, [top(-W, z + w), top(W, z + w), top(W, z), top(-W, z)], 'pale', tone=RNG.uniform(.35, .6))
        z += w
    _round(p, -.52, .06, .200, -.06, .735, 'bark')
    _round(p, .55, .05, .215, -.06, .735, 'bark')
    # wedges, so that it can't roll
    for x, z, s in ((-.52, -.17, -1), (-.50, .27, 1), (.55, -.19, -1), (.57, .28, 1)):
        p.board(P(x - .06, .725, z), P(x + .06, .735, z), .10, .055, UP, 'splinter', 0, 1, cap=0)
    # below, on a board between the rounds: a clay jar of water for the hands and linen to wipe the blades
    plank(p, P(-.36, .235, .05), P(.38, .235, .05), .30, .036, UP, 'dark', tone=.4)
    p.lathe([(.075, 0), (.118, .085), (.108, .170), (.070, .215), (.082, .235)], 9, P(-.16, .253, .06), UP, 'pot_clay', True)
    p.lathe([(.080, .232), (0, .205)], 9, P(-.16, .253, .06), UP, 'dark', True)
    for h, w, t in ((.274, .20, .042), (.313, .18, .036), (.348, .17, .034)):
        p.sweep([P(.06, h, .05), P(.27, h, .06 + (h - .3) * .3)], rect(w, t, .012), UP, 'linen', cap=0, tone=RNG.uniform(.3, .7))
    # a rod grown out of the far end carries the lantern
    a = [P(.80, .72, .28), P(.83, 1.02, .400), P(.855, 1.38, .430), P(.850, 1.70, .425), P(.790, 1.90, .390), P(.690, 1.955, .330), P(.590, 1.915, .285), P(.555, 1.880, .270)]
    rod(p, a, [.030, .027, .024, .021, .018, .015, .011, .005], 6, 'bark_thin', (1, 0, 0), caps=False)
    rod(p, [a[3], a[3] + v3(.05, -.05, .10), a[3] + v3(.06, -.06, .19)], [.014, .010, .003], 4, 'bark_thin', caps=False)
    lantern(p, .590, 1.615, .285, .7)
    p.sweep([P(.590, 1.915, .285), P(.590, 1.795, .285)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    return p


def _mouth(x, wide, high, foot, deep):
    """what is taken out of the stones for a fire: a low arch, open at -z"""
    t = Part('tool')
    hw = wide / 2
    line = [(-hw, foot), (hw, foot), (hw, foot + high * .55)] + [(hw * math.cos(a), foot + high * .55 + high * .45 * math.sin(a)) for a in (math.pi * k / 6 for k in range(1, 6))] + [(-hw, foot + high * .55)]
    rows = []
    for z, s in ((-.40 + deep, .90), (-.70, 1.04)):
        rows.append([P(x + a * s, foot + (b - foot) * s, z) for a, b in line][::-1])
    loft(t, rows, 'soot', top='soot', bottom=True)
    return t


def stoves():
    """a long low hearth, thrown together from field stones, with worn slabs on it: the second pot, the pan and the burger iron stand on
    their coals there. Three mouths where the ash comes out"""
    p = Part('Stoves')
    RNG.seed(44)
    W, D = 1.05, .36
    n = 7
    def row(h, out, k):
        q = []
        for a, b, m in ((( W, -D), (W, D), 3), ((W, D), (-W, D), n), ((-W, D), (-W, -D), 3), ((-W, -D), (W, -D), n)):
            for i in range(m):
                t = i / m
                x, z = lerp(a[0], b[0], t), lerp(a[1], b[1], t)
                l = math.hypot(x / W, z / D) if i == 0 else 1
                w = out + .012 * math.sin(len(q) * 2.7 + k * 1.9)
                fx = (1 if x >= W - 1e-6 else -1 if x <= -W + 1e-6 else 0)
                fz = (1 if z >= D - 1e-6 else -1 if z <= -D + 1e-6 else 0)
                q.append(P(x + fx * w, h, z + fz * w))
        return q[::-1]
    rows = [row(-.07, .075, 0), row(.18, .040, 1), row(.52, .012, 2), row(H - .072, -.008, 3)]
    loft(p, rows, 'masonry', top='masonry', bottom=True)
    carve(p, 0, [_mouth(x, w, h, .10, .46) for x, w, h in ((-.60, .40, .40), (.02, .42, .46), (.64, .40, .42))])
    # five slabs, no two alike. Their joints are drawn by make.py, the top is flat
    xs = [-W, -.66, -.27, .19, .66, W]
    for i in range(5):
        a, b, o = xs[i], xs[i + 1], RNG.uniform(.012, .028)
        lo = [P(a, H - .075, -D - o), P(b, H - .075, -D - o), P(b, H - .075, D + o), P(a, H - .075, D + o)][::-1]
        up = [v + UP * .066 for v in lo]
        ins = [P(a, H, -D), P(b, H, -D), P(b, H, D), P(a, H, D)][::-1]
        loft(p, [lo, up, ins], 'stone', top='stone', bottom=True, tone=RNG.uniform(.2, .8))
    # what burns down in them, and split wood that dries in the last one
    for x, z, h, r, turn in ((.55, -.20, .150, .050, .3), (.66, -.21, .148, .048, 1.2), (.76, -.20, .146, .044, .6), (.61, -.20, .236, .046, 2.), (.71, -.20, .232, .044, .1)):
        p.sweep([P(x, h, .02), P(x + RNG.uniform(-.01, .01), h, -.30 + RNG.uniform(-.03, .02))], ngon(r, 5, rot=turn), UP, 'splinter' if r > .045 else 'bark_thin', cap=0, tone=RNG.uniform(.2, .8))
    for x in (-.60, .02):
        for k in range(5):
            r = RNG.uniform(.028, .045)
            q = P(x + (k - 2) * .066, .098, -.20 + RNG.uniform(-.08, .08))
            p.lathe([(r, -.01), (r * .9, r * .7), (0, r * 1.05)], 5, q, UP, 'soot', False, wob=.15)
    # an iron rod let into the last stone, bent by hand, holds the lantern
    a = [P(.955, .50, .390), P(.960, 1.30, .400), P(.955, 1.72, .395), P(.915, 1.88, .372), P(.830, 1.925, .335), P(.745, 1.890, .300), P(.725, 1.850, .292)]
    rod(p, a, [.013, .012, .012, .011, .011, .010, .008], 5, 'iron', (1, 0, 0), caps=False)
    lantern(p, .745, 1.590, .300, .4)
    p.sweep([P(.745, 1.890, .300), P(.745, 1.770, .300)], ngon(.0055, 4), (1, 0, 0), 'iron', cap=0, caps=False)
    return p


def basin():
    """a hollowed trunk on two stones, full of water: for the pots at the tripod. The water itself is drawn by the game"""
    p = Part('Basin')
    RNG.seed(52)
    W, D = .55, .28
    hi = .52
    out, ins = [], []
    n = 8
    for j in range(6):
        x = lerp(-W, W, j / 5)
        q, r = [], []
        for i in range(n + 1):
            a = math.pi * i / n
            k = RNG.uniform(-.006, .010) if 0 < i < n else 0
            q.append(P(x, hi - (.40 + k) * math.sin(a) ** .75, -math.cos(a) * (D + k)))
        out.append(q)
    loft(p, out, 'bark', closed=False, flip=True)
    a, b = W - .085, D - .050
    mouth = [P(-a, hi, -b), P(a, hi, -b), P(a, hi, b), P(-a, hi, b)]
    foot = [P(-a + .03, hi - .24, -b + .07), P(a - .03, hi - .24, -b + .07), P(a - .03, hi - .24, b - .07), P(-a + .03, hi - .24, b - .07)]
    edge = [P(-W, hi, -D), P(W, hi, -D), P(W, hi, D), P(-W, hi, D)]
    edge, mouth, foot = edge[::-1], mouth[::-1], foot[::-1]
    for i in range(4):
        k = (i + 1) % 4
        l = float(np.linalg.norm(edge[k] - edge[i]))
        p.add([edge[i], edge[k], mouth[k], mouth[i]], [[0, 1, 2, 3]], [[(0, 0), (l, 0), (l - .06, .06), (.06, .06)]], 'oak', tone=.4)
        p.add([mouth[i], mouth[k], foot[k], foot[i]], [[0, 1, 2, 3]], [[(0, 0), (l, 0), (l, .25), (0, .25)]], 'dark', tone=.4)
    p.add(foot, [[0, 1, 2, 3]], [[(0, 0), (.9, 0), (.9, .3), (0, .3)]], 'dark', tone=.3)
    lid(p, out[0], 'oak', down=False, tone=.5)
    lid(p, out[-1], 'oak', down=True, tone=.5)
    for x, r in ((-.33, .17), (.35, .185)):                  # field stones under it
        p.lathe([(r * 1.1, -.06), (r * 1.05, .06), (r * .82, .15), (0, .17)], 7, P(x, .0, .0), UP, 'stone', False, wob=.10)
    return p


ALL = [knives, stoves, basin]

"""The roofed bridge at the entrance of the village: two arches of field stone, planks, and over it a straw hood so high that a loaded cart passes under it.
Its own frame: x along it from the camp's side, z to the right, y as high as in the world. In the middle a bay with a bench hangs out over the water on each side.
Nothing in here may draw a cross: a post never goes on past a rail or a beam, rafters left and right stand between each other."""
import numpy as np

import craft
import plan as at
import plants
from craft import basket, lid, shade, small, turned
from houses import hangs, hood, up3
from kit import stone, step, tube, unit
from masonry import arch, ashlar, bent, board, cord, courses, dim, few, hewn, lamp, pail, plank, pole, wall_line
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, sheet, slab

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
L, W = at.BR_LONG, at.BR['wide'] / 2                               # how long, and half of what is free between its sides
MID = L / 2
THICK = .44                                                       # of the low walls at its sides
BAY, OUT = 1.85, 1.75                                              # half as long as a bay, and how far it stands out
SILL = 1.02                                                       # so high over the planks the low walls end
HUMP, UP = .515, .085                                              # and so much higher than the road it begins and ends, so that no earth lies on its planks


def deck(u):
    """how high its planks lie, u metres along it: a hump that begins and ends softly"""
    t = np.clip(np.asarray(u, float) / L, 0, 1)
    return UP + at._ends[0] + (at._ends[1] - at._ends[0]) * t + HUMP * (.5 - .5 * np.cos(2 * np.pi * t))


y = lambda x: float(deck(x))
TOP = y(MID)
SPRING, CROWN = TOP + 2.35, TOP + 4.34                             # where the ribs under the roof begin to bend, and how high their middle is
POSTS = (.34, (.34 + MID - BAY) / 2, MID - BAY, MID + BAY, L - (.34 + MID - BAY) / 2, L - .34)
ARCHES = ((MID - 2.72, 1.92), (MID + 2.72, 1.92))                  # [middle, half as wide]
FACE = W + THICK + .10                                            # the outer face of the stone
WATER = at.WET
swell = lambda x: np.exp(-((np.asarray(x, float) - MID) / (BAY + .75)) ** 4)      # 1 over the bays


def roof():
    """from end to end. Over the bays the straw is pushed up and out like a brow"""
    def P(u, v):
        x0, a, s = u * 2 - 1, np.abs(v), np.sign(v)
        end = np.abs(x0) ** 5
        x = MID + x0 * (MID + .42 + 1.15 * (1 - a) ** .9)          # in the middle it reaches further out than at its corners
        b = swell(x)
        half = W + 1.12 + (OUT - .12) * b
        eave = TOP + 2.52 - .12 * b - .16 * end
        ridge = TOP + 5.75 - .22 * np.cos(x0 * np.pi / 2) ** 2 + .42 * end
        k = (1 - a) + .13 * np.sin(np.pi * a) - .055 * np.sin(2 * np.pi * np.clip(a - .5, 0, .5)) * (1 - b)
        return x, eave + (ridge - eave) * k, s * half * (a + .035 * np.sin(np.pi * a))
    return Hood(P, 23, 15, .34, .035, 51)


def rib(z):
    """how high the underside of the bent ribs is, beside the middle"""
    a = W + .10
    return SPRING + (CROWN - SPRING) * np.sqrt(np.maximum(1 - (np.asarray(z, float) / a) ** 2, 0))


def bridge():
    p = Pile()
    r = roof()
    foot(p)
    deck_(p)
    sides(p, r)
    frame(p, r)
    for s in (-1, 1):
        bay(p, r, s)
    r.thatch(p, rows=4, seed=51, cap=.46, rafters=0, fine=.72, ropes=False), r.hem(p['straw'], .235), r.hem(p['straw'], .235, True)
    hangs(p, r)
    ends(p, r)
    lost(p, r)
    green(p)
    for k in ('cobble', 'stone'):                                     # nothing of it lies under the earth or deep in the water
        p.of[k] = p.of[k].dug_in(lambda q: at.height(at._a + q[:, :1] * at.BR_DIR + q[:, 1:] * at.BR_SIDE, feet=False) - .05)
    m = np.eye(4)
    m[:3, 0], m[:3, 2], m[:3, 3] = [at.BR_DIR[0], 0, at.BR_DIR[1]], [at.BR_SIDE[0], 0, at.BR_SIDE[1]], [at._a[0], 0, at._a[1]]
    return p, m


# ------------------------------------------------------------ stone
def foot(p):
    """two arches, a pillar with a sharp edge against the stream, and at both ends walls that open like arms"""
    rise = [min(y(c - a), y(c + a)) - .62 - (WATER + .10) for c, a in ARCHES]
    def free(x, h):
        return all(((x - c) / (a + .30)) ** 2 + (max(h - WATER - .10, 0) / (b + .30)) ** 2 > 1 for (c, a), b in zip(ARCHES, rise))
    for s in (-1, 1):
        f = lambda x, o=0., s=s: up3(x, 0, s * (FACE + o))
        courses(p, f, (0, 0, s), -.05, L + .05, WATER - .75, lambda x: y(x) - .13, free, 11 + s, .36)
        n = few(48)                                                   # what one sees in the joints
        X = np.linspace(-.05, L + .05, n + 1)
        low = lambda x: max([WATER + .10 + b * np.sqrt(max(1 - ((x - c) / a) ** 2, 0)) if abs(x - c) < a else WATER - .8 for (c, a), b in zip(ARCHES, rise)])
        sheet(p['cobble'], np.array([[up3(x, h, s * (FACE - .06)) for h in (low(x), y(x) - .12)] for x in X]), up3(0, 0, s), c=np.tile(dim(), (n + 1, 2, 1)))
        for (c, a), b in zip(ARCHES, rise):
            arch(p, up3(c, WATER + .10, s * (FACE - .30)), (1, 0, 0), (0, 0, s), a, b, .34, .40, 13, int(c * 10) + s)
        for i, x in enumerate(np.arange(.0, L, .72 if not PLAIN[0] else 99.)):               # flat stones along the edge of the planks
            if abs(x + .36 - MID) > BAY + .1:
                t = np.arctan2(y(x + .7) - y(x), .7)
                ashlar(p['stone'], up3(x + .36, y(x + .36) - .06, s * (FACE - .10)), ([np.cos(t), np.sin(t), 0], [-np.sin(t), np.cos(t), 0], [0, 0, 1]), [.705, .13, .44], shade(.78 + .06 * (i * 5 % 4)), .02)
        q = FACE                                                    # the pillar stands out into the stream with an edge, and carries the bay
        for k, (h, w, o) in enumerate(((-.60, .92, 1.26), (-.10, .88, 1.20), (.32, .84, 1.12), (.70, .80, 1.02), (.98, .92, 1.18))):
            h1 = (-.10, .32, .70, .98, y(MID) - .42)[k] + .015
            e = [up3(MID - w, 0, s * (q - .1)), up3(MID - w, 0, s * (q + .25)), up3(MID - w * .10, 0, s * (q + o)), up3(MID + w * .10, 0, s * (q + o)), up3(MID + w, 0, s * (q + .25)), up3(MID + w, 0, s * (q - .1))]
            c = up3(MID, 0, s * q)
            g = np.random.default_rng(k + 5 * s + 9)
            for i in range(5):
                a0, a1 = e[i], e[i + 1]
                quad(p['cobble'], [a0 + [0, WATER + h, 0], a1 + [0, WATER + h, 0], a1 + [0, WATER + h1 - .02, 0], a0 + [0, WATER + h1 - .02, 0]] if k < 4 else [a0 + [0, WATER + h, 0], a1 + [0, WATER + h, 0], a1 + [0, h1, 0], a0 + [0, h1, 0]],
                     np.array([[0, 0], [np.linalg.norm(a1 - a0) / 2, 0], [np.linalg.norm(a1 - a0) / 2, .22], [0, .22]]) + g.random(2), shade(.80 + .2 * g.random()), (a0 + a1) / 2 - c)
            top = WATER + h1 - .02 if k < 4 else h1
            for i in range(1, 4):
                p['cobble'].tris([[e[0] + [0, top, 0], e[i] + [0, top, 0], e[i + 1] + [0, top, 0]][::s]], [[[0, 0], [.3, 0], [.3, .3]]], [np.tile(ONE, (3, 1))])
        for (c, a), b in zip(ARCHES, rise):                         # and the round of each arch from side to side, seen from the water
            if s > 0:
                m = few(13, 3)
                an = np.linspace(np.pi, 0, m + 1)
                Q = lambda t, z, k=0., c=c, a=a, b=b: up3(c + np.cos(t) * (a + k), WATER + .10 + np.sin(t) * (b + k), z)
                P = np.array([[Q(t, z, .02) for z in (-FACE + .1, FACE - .1)] for t in an])
                P = np.concatenate([P[:1] - [0, .9, 0], P, P[-1:] - [0, .9, 0]])
                sheet(p['cobble'], P, up3(c, WATER, 0) - P, c=np.tile(shade(.42 if not PLAIN[0] else .7), (*P.shape[:2], 1)))
                g = np.random.default_rng(int(c * 7))
                for i in range(0 if PLAIN[0] else m):                # stone beside stone, each row begins somewhere else
                    e = np.concatenate([[-FACE + .1], np.arange(-FACE + .75 + .45 * (i % 2), FACE - .5, .95), [FACE - .1]])
                    for z0, z1 in zip(e[:-1], e[1:]):
                        t0, t1, u, k = an[i] - .006, an[i + 1] + .006, g.random(2), -.02 * g.random()
                        w, l = (z1 - z0) / 2, np.linalg.norm(Q(t0, 0) - Q(t1, 0)) / 2
                        quad(p['cobble'], [Q(t0, z0 + .007, k), Q(t1, z0 + .007, k), Q(t1, z1 - .007, k), Q(t0, z1 - .007, k)], np.array([[0, 0], [l, 0], [l, w], [0, w]]) + u, shade(.62 + .30 * g.random()), up3(c, WATER, 0) - Q((t0 + t1) / 2, 0))
        for x0, sg in ((0., -1), (L, 1)):                           # the arms
            short = s * sg > 0 and sg > 0                               # towards the butcher's porch it is a stub: his chopping block and his stones stand there
            line = [[x0 - sg * .10, s * (FACE - .22)], [x0 + sg * 1.5, s * (FACE - .10)], [x0 + sg * 2.9, s * (FACE + .30)], [x0 + sg * 4.1, s * (FACE + .98)]]
            end = [x0 + sg * 4.35, s * (FACE + 1.16)]
            if s < 0 and sg > 0:                                     # the bridge keeper's doorstep is near
                line, end = [[L - .10, .22 - FACE], [L + 1.2, .14 - FACE], [L + 2.1, -FACE - .06], [L + 2.75, -FACE - .32]], [L + 3.0, -FACE - .45]
            if short:
                line, end = [[L - .10, FACE - .22], [L + .65, FACE - .18], [L + 1.34, FACE - .10]], [L + 1.60, FACE - .06]
            yb = y(x0)
            wall_line(p, line, lambda q, yb=yb: ground(q) - .5, lambda t, yb=yb, short=short: yb + 1.02 - (.30 if short else .52) * t, .46, 31 + int(x0) + s)
            q = up3(end[0], ground(end), end[1])
            guard(p, q, .27, .98, 3 + s + sg)
            guard(p, up3(x0 + sg * .30, y(x0), s * (W + .02)), .19, .70, 8 + s + sg, .07)      # wheels slide off these before they reach the post
    for x0, sg in ((0., -1), (L, 1)):                               # a sill of long stones where the road meets the planks
        for i, z in enumerate(np.linspace(-W, W, 6)[:-1] + W / 5):
            ashlar(p['stone'], up3(x0 + sg * (.22 + .02 * (i % 2)), y(x0) - .085, z), np.eye(3), [.46, .20, 2 * W / 5 - .014], shade(.8 + .05 * (i * 3 % 4)), .02, False)


def ground(q):
    w = at._a + at.BR_DIR * q[0] + at.BR_SIDE * q[1]
    return float(at.height([w], feet=False)[0])


def guard(p, m, r, h, seed, lean=0.):
    """a round stone beside the way, polished by a hundred years of wheels"""
    turned(p['stone'], m - [0, .3, 0], [(r * 1.12, 0), (r * 1.08, .3), (r * 1.03, h * .34 + .3), (r, h * .62 + .3), (r * .93, h * .80 + .3), (r * .76, h * .92 + .3), (r * .44, h * .985 + .3), (.004, h + .3)] if not PLAIN[0]
           else [(r * 1.1, .2), (r, h * .7 + .3), (.004, h + .3)], few(14, 2), seed, False, .018, seed, (0, -np.sign(m[2]) * -lean))
    p.stops.append([m, r, m[1] + h])


# ------------------------------------------------------------ wood
def deck_(p):
    """planks across, worn pale where the wheels run"""
    g = np.random.default_rng(3)
    n = few(L / .27, 6)
    for i in range(n):
        x = (i + .5) * L / n
        slope = np.arctan2(y(x + .1) - y(x - .1), .2)
        f, up = .74 + .22 * g.random(), .010 * g.random()
        z0 = 0.
        cuts = sorted(g.uniform(-W * .7, W * .7, size=1)) if i % 3 and not PLAIN[0] else []
        for a, b in zip([-W - .06] + cuts, cuts + [W + .06]):       # most are two planks end to end
            board(p['wood'], up3(x, y(x) - .05 + up, (a + b) / 2), (0, 0, 1), (np.cos(slope), np.sin(slope), 0), [b - a - .012, L / n - .018, .10], shade(f * (.92 + .16 * g.random())), i * 7 + int(a * 10) + 90, False, False)
    for s in (-1, 1):
        for z in (.80,):                                            # two broad boards along it: they take the wheels, and they rumble
            for o, cuts in () if PLAIN[0] else ((-.13, (.4, 2.6, 5.5, 8.3, 11.2, L - .4)), (.13, (.4, 3.9, 6.7, 9.9, 12.3, L - .4))):      # no two of their joints meet
                for i, (x0, x1) in enumerate(zip(cuts[:-1], cuts[1:])):
                    k = np.linspace(x0 + .008, x1 - .008, 4)
                    for a, b in zip(k[:-1], k[1:]):
                        m = (a + b) / 2
                        board(p['wood'], up3(m, y(m) + .006, s * z + o), up3(b - a, y(b) - y(a), 0), (0, 0, 1), [b - a, .25, .028], shade(.97 - .05 * (i % 3)), i * 11 + 3 * s + int(o * 40) + 50, False, False)
    X = np.linspace(.0, L, few(12) + 1)
    for z in (-W * .5, W * .5):
        for a, b in zip(X[:-1], X[1:]):
            beam(p['beam'], up3(a, y(a) - .22, z), up3(b, y(b) - .22, z), .26, .24)


def sides(p, r):
    """low walls of boards, thick enough to lean on. In between the ribs boards go up under the straw and leave round openings"""
    for s in (-1, 1):
        for a, b in ((.10, MID - BAY + .24), (MID + BAY - .24, L - .10)):
            low_wall(p, lambda t, a=a, b=b: a + (b - a) * t, b - a, s)
        for i, (a, b) in enumerate(zip(POSTS[:-1], POSTS[1:])):
            over(p, r, a, b, s, i == 2)
    for i in range(len(POSTS)):
        for s in (-1, 1):
            p.stops.append([up3(POSTS[i], 0, s * (W + THICK / 2)), .19, None])


def low_wall(p, X, long, s):
    g = np.random.default_rng(int(long * 100) + int(X(0) * 7) + s)
    if not PLAIN[0]:
        k = np.linspace(.004, .996, 6)
        for o in (-1, 1):                                            # no daylight between the boards: something dark stands in the wall
            quad_ = [[up3(X(t), y(X(t)) + h, s * (W + THICK / 2)) for h in (-.10, SILL - .06)] for t in k]
            sheet(p['wood'], np.array(quad_), up3(0, 0, s * o), c=np.tile(shade(.22), (6, 2, 1)))
        for t, d in ((0, -1), (1, 1)):                               # and its ends are shut
            for i in range(2):
                board(p['wood'], up3(X(t) - d * .02, y(X(t)) + (SILL - .05 - .10) / 2, s * (W + THICK * (.25 + .5 * i))), (0, 1, 0), (0, 0, 1), [SILL + .05, THICK / 2 + .02, .05], shade(.78 + .1 * i), i + int(long * 9), True, False, up3(d, 0, 0))
    n = few(long / .24)
    for z, o, up, low in ((W + .025, -1, 0., .04), (W + THICK - .025, 1, 0., -.30)):
        e = np.linspace(0, 1, n + 1) + np.concatenate([[0], g.normal(size=n - 1) * .10 / n, [0]])
        for i in range(n):
            x, w = X((e[i] + e[i + 1]) / 2), long * (e[i + 1] - e[i])
            d = low - (.10 * g.random() if o > 0 else 0)
            top = SILL - .05
            board(p['wood'], up3(x, y(x) + (top + d) / 2, s * (z + .012 * g.random() * o)), (.004 * g.normal(), 1, 0), (1, 0, 0), [top - d, w - .006, .05], shade(.70 + .30 * g.random()), i * 3 + int(X(0) * 50) + o + 7, False, o > 0, up3(0, 0, s * o))
    k = max(2, int(long / 1.5))
    for a, b in zip(np.linspace(0, 1, k + 1)[:-1], np.linspace(0, 1, k + 1)[1:]):      # the broad rail on them, rubbed smooth by elbows
        q0, q1 = X(a) + .004, X(b) - .004
        for u, v in ((q0, (q0 + q1) / 2), ((q0 + q1) / 2, q1)):
            hewn(p['pale'], up3(u, y(u) + SILL, s * (W + THICK / 2)), up3(v, y(v) + SILL, s * (W + THICK / 2)), THICK + .12, .10, .03, ends=True, c=shade(.52 + .05 * (int(a * k) % 2)))
        p.stops.append([up3(q0, y(q0) + SILL - .22, s * (W + THICK / 2)), up3(q1, y(q1) + SILL - .22, s * (W + THICK / 2)), .22])


def opening(x, a, b, wide):
    """the round upper edge of an opening between two posts"""
    t = np.clip(np.abs((x - (a + b) / 2) / ((b - a) / 2 - .10)), 0, 1)
    return SPRING - .15 + (1.00 if wide else .72) * np.sqrt(1 - t ** 2.4)


def over(p, r, a, b, s, wide):
    g = np.random.default_rng(int(a * 10) + s)
    z = W + THICK / 2 + .02
    n = few((b - a) / .20, 3)
    e = np.linspace(a, b, n + 1)
    for i in range(n):
        x = (e[i] + e[i + 1]) / 2
        lo = opening(np.array([e[i] + .02, e[i + 1] - .02]), a, b, wide)
        z = W + THICK / 2 + .02 + .012 * (i % 2)                      # every other board lies behind the edges of the next
        hi = float(r.under(x, s * z)) + .14
        f = shade(.62 + .26 * g.random())
        for o in (-1, 1):
            w = .010 * (i % 2)
            q = [up3(e[i] - w, lo[0], s * (z + o * .025)), up3(e[i + 1] + w, lo[1], s * (z + o * .025)), up3(e[i + 1] + w, hi, s * (z + o * .025)), up3(e[i] - w, hi, s * (z + o * .025))]
            quad(p['wood'], q, np.array([[.0, 0], [.09, 0], [.09, -(hi - lo[1]) / 2], [0, -(hi - lo[0]) / 2]]) + [plank(g), g.random()], f, up3(0, 0, s * o))
        if not PLAIN[0]:
            quad(p['wood'], [up3(e[i], lo[0], s * (z - .025)), up3(e[i + 1], lo[1], s * (z - .025)), up3(e[i + 1], lo[1], s * (z + .025)), up3(e[i], lo[0], s * (z + .025))], [[0, 0], [.1, 0], [.1, .03], [0, .03]], shade(.6), up3(0, -1, 0))
    m = 4 if PLAIN[0] else 13                                         # a bent timber follows the edge of the opening
    x = (a + b) / 2 - np.cos(np.linspace(0, np.pi, m)) * ((b - a) / 2 - .06)
    h = opening(x, a, b, wide)
    h[0] = h[-1] = SPRING - .30
    bent(p['beam'], np.stack([x, h, np.full(m, s * (W + THICK / 2 + .02))], 1), (0, 0, 1), .15, .16, .03, shade(.92))


def frame(p, r):
    """posts that stand on the low walls and bend over the way until they meet: like standing in an upturned boat"""
    for i, x in enumerate(POSTS):
        an = np.linspace(0, np.pi, few(18, 3) + 1)
        z = W + THICK / 2 - .06
        R = np.stack([np.full(len(an), x), SPRING + .12 + (CROWN - SPRING) * np.sin(an), z * np.cos(an)], 1)
        up = y(x) + SILL + .04
        R = np.concatenate([[[x, up, z], [x, (up + SPRING) / 2, z]], R, [[x, (up + SPRING) / 2, -z], [x, up, -z]]])      # one timber from the wall on the left over the way to the wall on the right
        bent(p['beam'], R, (1, 0, 0), .26, .26, .045, shade(.94 + .05 * (i % 2)))
        for s in () if PLAIN[0] else (-1, 1):                         # a shoe of oak under each foot
            t = np.arctan2(y(x + .1) - y(x - .1), .2)
            ashlar(p['pale'], up3(x, y(x) + SILL + .085, s * z), ([np.cos(t), np.sin(t), 0], [-np.sin(t), np.cos(t), 0], [0, 0, 1]), [.40, .09, .38], shade(.50), .02, False)
    if PLAIN[0]:
        return
    for s in (-1, 1):                                                # rafters under the straw, the left ones between the right ones: they never meet at the ridge
        for x in np.arange(.75 + .30 * (s > 0), L - .3, .78):
            if min(abs(x - q) for q in POSTS) < .16:
                continue
            u = float(np.interp(x, r.out[:, 7, 0], np.linspace(0, 1, len(r.out))))
            v = np.linspace(.035, .72, 9)
            q, n = r.skin(np.full(9, u), s * v, True)
            n = n * np.sign(n[:, 1:2])
            q = q - n * .10
            q = np.stack([np.polyval(np.polyfit(v, q[:, k], 2), np.linspace(.035, .72, 6)) for k in range(3)], 1)      # a pole is smoother than straw
            q[0, 1] += .13                                           # above it is bound into the straw, below it lies on the boards
            tube(p['bark'], q, np.full(6, .055), 10, 2., plain, .03, int(x * 9))


def bay(p, r, s):
    """a room for two over the water: whoever stands in it lets the carts go by. A bench along its outer wall"""
    g = np.random.default_rng(77 + s)
    z0, z1, f = W - .02, W + OUT, TOP
    n = few(2 * BAY / .24)
    for i in range(n):                                               # its floor
        x = MID - BAY + (i + .5) * 2 * BAY / n
        board(p['wood'], up3(x, f - .045 + .008 * g.random(), s * (z0 + z1) / 2), (0, 0, 1), (1, 0, 0), [z1 - z0, 2 * BAY / n - .009, .09], shade(.70 + .24 * g.random()), i * 5 + s + 300, True, False)
    for x in (-BAY + .14, -.62, .62, BAY - .14):                     # beams that reach out from the stone, and struts that lean against the pillar
        hewn(p['beam'], up3(MID + x, f - .22, s * (W - .3)), up3(MID + x, f - .22, s * (z1 + .16)), .22, .24, .04, ends=True)
    for x in (-BAY + .14, BAY - .14):
        t = np.linspace(0, 1, few(7, 3))[:, None]                     # each grows out of the pillar's side and bends up under the last beam
        a = [up3(MID + x * .40, WATER + .52, s * (FACE + .22)), up3(MID + x * .80, WATER + .86, s * (FACE + .62)), up3(MID + x, f - .30, s * (z1 - .20))]
        P = a[0] * (1 - t) ** 2 + 2 * a[1] * t * (1 - t) + a[2] * t ** 2
        bent(p['beam'], P, np.cross(a[1] - a[0], a[2] - a[1]), .20, .22, .04)
    k = few(2 * BAY / .20)
    walls = [(up3(MID - BAY, 0, s * z1), up3(MID + BAY, 0, s * z1), k)] + [(up3(MID + q * BAY, 0, s * (W + THICK - .16)), up3(MID + q * BAY, 0, s * z1), few(7)) for q in (-1, 1)]
    for a, b, n in walls:                                            # boards round it
        d, long = unit(b - a), np.linalg.norm(b - a)
        out = up3(0, 0, s) if abs(d[0]) > .5 else up3(np.sign(a[0] - MID), 0, 0)
        for i in range(n):
            m = a + (b - a) * (i + .5) / n
            low = -.42 - .12 * g.random()
            board(p['wood'], m + [0, f + (SILL - .05 + low) / 2, 0] + out * .004 * (i % 2), (0, 1, 0), d, [SILL - .05 - low, long / n - .006, .05], shade(.68 + .30 * g.random()), i * 3 + int(m[0] * 9) + 500)
        for o in () if PLAIN[0] else (-1, 1):                        # no daylight between them
            quad(p['wood'], [a + [0, f - .30, 0], b + [0, f - .30, 0], b + [0, f + SILL - .06, 0], a + [0, f + SILL - .06, 0]], [[0, 0], [.1, 0], [.1, .5], [0, .5]], shade(.22), out * o)
        hewn(p['pale'], a + [0, f + SILL, 0] - d * (.10 if abs(d[0]) > .5 else 0), b + [0, f + SILL, 0] + d * (.10 if abs(d[0]) > .5 else -.06), .24, .10, .03, shade(.54), ends=True)
    p.stops.append([up3(MID - BAY + .1, f + SILL - .15, s * z1), up3(MID + BAY - .1, f + SILL - .15, s * z1), .15])
    for q in (-1, 1):
        p.stops.append([up3(MID + q * BAY, f + SILL - .15, s * (W + THICK)), up3(MID + q * BAY, f + SILL - .15, s * (z1 - .1)), .15])
        x, z = MID + q * (BAY - .02), s * (z1 - .02)                  # a post at each outer corner, standing on the rail
        hewn(p['beam'], up3(x, f + SILL + .04, z), up3(x - q * .04, float(r.under(x - q * .04, z * .99)) + .24, z * .99), .19, .19, .04)
        p.stops.append([up3(x, 0, z), .12, None])
    q = up3(MID + .5 * s, f + 2.42, s * (W + .95))                   # a light over the bench, beside the way
    cord(p, [[q[0], float(r.under(q[0], q[2])) + .08, q[2]], q + [0, .04, 0]], .011)
    lamp(p, q, .95)
    z = s * (z1 - .30)                                               # the bench
    for i, w in enumerate((-.13, .13)):
        board(p['wood'], up3(MID, f + .44, z + w), (1, 0, 0), (0, 0, 1), [2 * BAY - .10, .25, .07], shade(1. - .08 * i), i + 40)
    for x in (-BAY + .34, 0., BAY - .34):
        ashlar(p['wood'], up3(MID + x, f + .200, z), np.eye(3), [.12, .43, .42], shade(.74), .015, False)
    p.stops.append([up3(MID - BAY + .3, f + .26, z), up3(MID + BAY - .3, f + .26, z), .22])


def ends(p, r):
    """over each entrance boards close the hood down to the rib, and before them hangs a lantern"""
    g = np.random.default_rng(8)
    for x, sg in ((POSTS[0] - .02, -1), (POSTS[-1] + .02, 1)):
        n = few(22, 3)
        e = np.linspace(-W - .32, W + .32, n + 1)
        for i in range(n):
            z = (e[i] + e[i + 1]) / 2
            lo = SPRING + .10 + (CROWN - SPRING) * np.sqrt(np.maximum(1 - (np.array([e[i], e[i + 1]]) / (W + .34)) ** 2, 0))
            hi = float(r.under(x, z)) + .12
            f = shade(.52 + .22 * g.random())
            for o in (-1, 1):
                w, xx = .012 * (i % 2), x + o * .03 + .014 * (i % 2)
                quad(p['wood'], [up3(xx, lo[0], e[i] - w), up3(xx, lo[1], e[i + 1] + w), up3(xx, hi, e[i + 1] + w), up3(xx, hi, e[i] - w)],
                     np.array([[0, 0], [.09, 0], [.09, -(hi - lo[1]) / 2], [0, -(hi - lo[0]) / 2]]) + [plank(g), g.random()], f, up3(o, 0, 0))
        q = up3(x + sg * .80, float(r.under(x + sg * .80, 0)) - .02, 0)
        b = q - [0, .30, 0]
        cord(p, [q + [0, .12, 0], b + [0, .06, 0]], .014)
        lamp(p, b, 1.55)


# ------------------------------------------------------------ what people have left here
@small
def lost(p, r):
    """lost and found: whoever finds something on the road puts it here"""
    for x, s, dye, big in ((1.35, 1, 'brown', .74), (1.95, 1, 'ochre', .46), (L - 1.5, -1, 'sage', .92), (L - 2.2, -1, 'blue', .60)):
        q = up3(x, y(x) + .93, s * (W - .02))
        pole(p, q + [0, 0, s * .06], q + [0, .03, -s * .085], .017, int(x * 9), 'pale')
        hood(p, q + [0, .02, -s * .055], up3(1, 0, 0), big, dye, (0, 0, -s), True)
    m = up3(MID - 1.15, TOP + .475, W + OUT - .32)                     # on the bench: a basket somebody will come back for, and a pair of clogs
    basket(p, m, .20, .19, None, 4)
    for k in range(9):
        t, q = 2.4 * k, 0. if k == 0 else .115 if k < 4 else .105
        apple(p, m + [np.cos(t) * q, (.150 if k == 0 else .135 if k < 4 else .205 - .012 * (k % 2)) - .02 * (k > 6), np.sin(t) * q], .047 + .004 * (k * 5 % 3), k)
    for k in (0, 1):
        clog(p, up3(MID + .95 + .17 * k, TOP + .0, W + OUT - .78), .25 + .22 * k)
    a = up3(MID + 1.12, TOP, -(W + OUT - .62))                       # the other bay is where water is fetched: a bucket, its rope over the rail
    pail(p, a, .17, .28, 5)
    turned(p['cloth:brown'], a + [-.45, .0, .10], [(.150, 0), (.178, .018), (.182, .034), (.170, .048), (.180, .062), (.176, .080), (.150, .096), (.080, .100), (.004, .092)], 16, 0., False, .012, 3)
    for k, (x, s) in enumerate(((POSTS[1], 1), (POSTS[3], -1), (POSTS[4], 1))):      # swallows have built under the ribs
        nest(p, up3(x + .17, SPRING + 1.02, s * (W - .22)), k)


def apple(p, m, r, k):
    a = .5 * np.sin(k * 2.1)
    turned(p['plaster:red'], m, [(.004, -r * .80), (r * .55, -r * .82), (r * .92, -r * .35), (r, r * .10), (r * .86, r * .55), (r * .45, r * .84), (.004, r * .66)], 10, k, False, .02, k, (a * .3, a * .2))
    tube(p['bark'], [m + [0, r * .62, 0], m + [.006, r * 1.12, .004]], [.004, .003], 4, 2., plain)


def clog(p, m, turn):
    c, s = np.cos(turn), np.sin(turn)
    f = up3(s, 0, c)
    tube(p['pale'], [m + f * a + [0, b, 0] for a, b in ((-.12, .055), (-.06, .06), (.02, .062), (.09, .055), (.145, .075))], [.040, .050, .052, .046, .012], 12, 2., plain, .02, 2, close=True, start=[0, 1, 0])
    lid(p['cloth:char'], m - f * .045, .036, .108, 12)


def nest(p, m, seed):
    """a cup of mud with a few straws in it"""
    turned(p['earth'], m, [(.02, -.13), (.09, -.08), (.13, .0), (.12, .035), (.09, .03), (.05, -.02)], 12, seed, True, .10, seed)
    g = np.random.default_rng(seed)
    for k in range(5):
        a = g.random() * 6.28
        b = m + up3(np.cos(a) * .11, .02, np.sin(a) * .11)
        post(p['straw'], b, b + up3(np.cos(a + 1) * .10, .02 - .06 * g.random(), np.sin(a + 1) * .10), .006, k, 3)


def green(p):
    """a long box of flowers on the rail of each bay"""
    for s, kinds in ((1, (plants.DAISY, plants.POPPY, plants.LAVENDER)), (-1, (plants.LAVENDER, plants.DAISY, plants.WEED))):
        z = s * (W + OUT + .20)
        if not PLAIN[0]:
            ashlar(p['wood'], up3(MID, TOP + SILL - .26, z), np.eye(3), [2.3, .22, .26], shade(.8), .015)
        for k in range(7):
            plants.clump(p['@'], kinds[k % 3], up3(MID - 1.0 + k * .33, TOP + SILL - .16, z), .46, .34, .3 * k, 2, k + 20 + 9 * s, .5)


# ------------------------------------------------------------ what the ground and the feet ask, places in its own frame
def floor(u, b):
    """how high its planks lie, nan beside them"""
    on = (u > -.05) & (u < L + .05) & (np.abs(b) < W + .10)
    bay_ = (np.abs(u - MID) < BAY) & (np.abs(b) < W + OUT)
    return np.where(on, deck(u), np.where(bay_, TOP, np.nan))


def solid(u, b):
    """metres from its walls, minus in them"""
    z = np.abs(b)
    side = np.maximum(np.maximum(-u - 1.4, u - L - 1.3), np.abs(z - W - THICK / 2) - THICK / 2)
    side = np.maximum(side, -(np.abs(u - MID) - (BAY - .20)))          # open to the bays
    d = np.maximum(np.abs(u - MID) - BAY, z - W - OUT)
    rim = np.maximum(np.abs(d) - .12, W + THICK * .6 - z)
    return np.minimum(side, rim)


def trod(u, b):
    """metres from where nothing grows: under its planks and its bays"""
    z = np.abs(b)
    arms = np.maximum(np.abs(np.abs(u - MID) - MID - 2.) - 2.5, np.abs(z - FACE - .08 - .24 * np.maximum(np.abs(u - MID) - MID - 1.5, 0)) - .40)
    return np.minimum(np.minimum(np.maximum(np.maximum(-u, u - L), z - W - .5), np.maximum(np.abs(u - MID) - BAY - .1, z - W - OUT - .1)), arms)


def measures():
    """for bridges.gd: places in metres of the world"""
    r = lambda q: [round(float(k), 5) for k in q]
    return dict(at=r(at._a), way=r(at.BR_DIR), long=round(float(L), 3), free=W, bay=[round(float(MID - BAY), 3), round(float(MID + BAY), 3), W + OUT])

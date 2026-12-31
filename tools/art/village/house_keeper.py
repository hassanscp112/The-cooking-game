"""The bridge keeper's house, outside: the first one behind the bridge. A stump of a tower out of the bridge's own stone, on it a chamber of boards that stands out over the road, and a
hood of straw pulled down on the side the weather comes from. Its long tip carries the biggest lantern of the village, so that nobody misses the bridge at night.
The keeper of the bridge looks after all lanterns: the ones that wait for the evening hang under the chamber.
Its measures are in house_keeper.json, its inside is tools/shops/inside_keeper.py. House's own frame: zero on the floor in the middle, +z out of the door."""
import numpy as np

import craft
import plan as at
import plants
from keeper_form import BU, D, DO, F, JET, M, OPEN, T, THICK, UNDER, W, WO, WU, lean, straw
from craft import barrel, bench, bucket, climber_on, firewood, ladder, pot, ring, rope, shade, small, turned, turned_disc
from kit import step, tube, unit
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, sheet, slab

up3 = lambda x, y, z: np.array([x, y, z], float)


def roof():
    r = Hood(straw, 25, 21, THICK, .045, 13)
    return r


# ------------------------------------------------------------ the stone below
def skin(s, a, b, low, top, holes=(), bulge=.05, batter=.16, seed=0, cell=.56):
    """a wall of field stones from a to b, its outer face on the left of whoever walks that way: it bulges and stands wider on its foot"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    L, d = np.linalg.norm(b - a), unit(b - a)
    n = np.array([d[1], -d[0]])
    def cut(lo, hi, marks):
        q = sorted({lo, hi, *[m for m in marks if lo < m < hi]})
        return np.concatenate([np.linspace(x, y, max(1, int(np.ceil((y - x) / cell))), endpoint=False) for x, y in zip(q[:-1], q[1:])] + [[hi]])
    X, Y = cut(0, L, [x for h in holes for x in h[:2]]), cut(low, top, [y for h in holes for y in h[2:]])
    x, y = np.meshgrid(X, Y)
    far = np.full(x.shape, 9.)
    for h in holes:
        far = np.minimum(far, np.hypot(np.maximum(np.maximum(h[0] - x, x - h[1]), 0), np.maximum(np.maximum(h[2] - y, y - h[3]), 0)))
    w = a + d * x[..., None]
    q = np.stack([w[..., 0] + 40, y, w[..., 1] + seed * 3.], -1)
    foot = batter * np.clip((1.0 - y) / 1.0, 0, 1.4) ** 1.6
    rough = (at.N1.fbm(q, .9, 2).reshape(x.shape) - .5) * 2 * bulge * step(0, .5, far) * step(0, .3, np.minimum(x, L - x)) * step(top, top - .5, y)
    out = foot + rough
    x2 = x + foot * (2 * x / L - 1)                                  # at the corner the two walls meet, also down where they are wider
    P = np.stack([a[0] + d[0] * x2 + n[0] * out, y, a[1] + d[1] * x2 + n[1] * out], -1)
    uv = np.stack([x + seed * .37, -y], -1) / 2.
    for i in range(len(Y) - 1):
        for k in range(len(X) - 1):
            m = (X[k] + X[k + 1]) / 2, (Y[i] + Y[i + 1]) / 2
            if any(h[0] < m[0] < h[1] and h[2] < m[1] < h[3] for h in holes):
                continue
            quad(s, [P[i, k], P[i, k + 1], P[i + 1, k + 1], P[i + 1, k]], [uv[i, k], uv[i, k + 1], uv[i + 1, k + 1], uv[i + 1, k]], ONE, np.array([n[0], 0, n[1]]))


def block(s, m, half, seed, turn=0., f=1.):
    """one big hewn stone, none of its corners quite where it should be"""
    g = np.random.default_rng(seed)
    c, s_ = np.cos(turn), np.sin(turn)
    R = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
    k = np.array([[x, y, z] for x in (-1, 1) for y in (-1, 1) for z in (-1, 1)], float)
    q = (k * half * (1 - .09 * g.random((8, 3)))) @ R.T + m
    off = g.random(2)
    for i in range(3):
        o, r = [j for j in range(3) if j != i]
        for sg in (0, 1):
            at_ = [int(sg * 4 // (2 ** i) + 0) for _ in range(1)][0]
            bits = [4, 2, 1]
            base = sg * bits[i]
            f4 = [base, base + bits[o], base + bits[o] + bits[r], base + bits[r]]
            n = R @ (np.eye(3)[i] * (1 if sg else -1))
            uv = [[(k[j][r if o == 1 else o] * half[r if o == 1 else o]) / 2 + off[0], -(k[j][o if o == 1 else r] * half[o if o == 1 else r]) / 2 + off[1]] for j in f4]
            quad(s, q[f4], uv, ONE * [f * (.86 + .14 * g.random()), 1, 1, 1], n)


def reveal(p, side, o, stuff, deep, face, inner=.0):
    """the four sides of an opening through a wall `deep` thick. face: where the wall's outer face lies"""
    x0, x1, y0, y1 = o['from'], o['to'], o['low'], o['high']
    f = {'front': lambda x, y, t: up3(x, y, face - t), 'back': lambda x, y, t: up3(x, y, -face + t), 'right': lambda x, y, t: up3(face - t, y, x), 'left': lambda x, y, t: up3(-face + t, y, x)}[side.replace('up_', '')]
    m = f((x0 + x1) / 2, (y0 + y1) / 2, deep / 2)
    for a, b in (((x0, y0), (x0, y1)), ((x1, y0), (x1, y1)), ((x0, y1), (x1, y1)), ((x0, y0), (x1, y0))):
        q = [f(*a, -.03), f(*b, -.03), f(*b, deep), f(*a, deep)]
        L = np.hypot(b[0] - a[0], b[1] - a[1]) / 2
        quad(p[stuff], q, [[0, 0], [0, L], [deep / 2, L], [deep / 2, 0]], ONE * [.80, 1, 1, 1], m - np.mean(q, 0))


def tower(p):
    """the ground floor: stone, with bigger ones at the corners and round door and windows"""
    s = p['field']
    holes = lambda k, along: [tuple(sorted((along(o['from']), along(o['to'])))) + (o['low'] if o['low'] > 0 else -9., o['high']) for o in OPEN[k]]
    low, top = -.9, F - .14
    skin(s, (WO, DO), (-WO, DO), low, top, holes('front', lambda x: WO - x), seed=1)
    skin(s, (-WO, -DO), (WO, -DO), low, top, holes('back', lambda x: x + WO), seed=2)
    skin(s, (-WO, DO), (-WO, -DO), low, top, seed=3)
    skin(s, (WO, -DO), (WO, DO), low, top, holes('right', lambda z: z + DO), seed=4)
    for k in ('front', 'back', 'right'):
        for o in OPEN[k]:
            reveal(p, k, o, 'stone', T, DO if k != 'right' else WO)
    if PLAIN[0]:
        return
    for i, (x, z) in enumerate(((-1, 1), (1, 1), (1, -1), (-1, -1))):   # the corners: a long one, a short one, and so on
        y, k = -.55, 0
        g = np.random.default_rng(40 + i)
        while y < top - .1:
            h = min(.25 + .13 * g.random(), top - y)
            a, b = (.34, .19) if k % 2 else (.19, .34)
            a, b = a * (.9 + .3 * g.random()), b * (.9 + .3 * g.random())
            a, b = (a, min(b, (T + .02) / 2)) if k % 2 else (min(a, (T + .02) / 2), b)      # the short side stays within the wall, or it looks into the room
            foot = .16 * np.clip(1.0 - (y + h / 2), 0, 1.4) ** 1.6
            block(p['stone'], up3(x * (WO + foot + .045 - a), y + h / 2, z * (DO + foot + .045 - b)), np.array([a, h / 2 - .008, b]), 100 * i + k, .02 * g.normal())
            y, k = y + h, k + 1
    d = OPEN['front'][0]                                             # the door: stones up its sides, an arch of wedges over it
    x0, x1, y1 = d['from'], d['to'], d['high']
    g = np.random.default_rng(9)
    for sg, x in ((-1, x0), (1, x1)):
        y, k = -.05, 0
        while y < y1 - .30:
            h = min(.27 + .14 * g.random(), y1 - .28 - y)
            w = (.15, .23)[k % 2] * (.9 + .2 * g.random())
            foot = .16 * np.clip(1.0 - (y + h / 2), 0, 1.4) ** 1.6
            block(p['stone'], up3(x + sg * (w - .015), y + h / 2, DO - .09 + foot * .8), np.array([w, h / 2 - .008, .17]), 700 + k + 50 * (sg > 0))
            y, k = y + h, k + 1
    c, w = (x0 + x1) / 2, (x1 - x0) / 2
    n = 9
    for i in range(n):
        a = np.pi * (i + .5) / n
        big = .20 + .03 * (i % 2) + .05 * (i == n // 2)
        q = np.array([[c + np.cos(e) * r * (1 if j else (w - .02) / w), y1 - .32 + np.sin(e) * r * .52 / .62 * (.62 if not j else .72), 0] for j, r in ((0, w), (1, w + big * 1.35)) for e in (a - np.pi / n / 2 + .012, a + np.pi / n / 2 - .012)])
        q = q[[0, 1, 3, 2]]
        wedge(p['stone'], q, DO - .22, DO + .085, 800 + i)
    slab(p['stone'], up3(c + .03, -.06, DO + .46), [x1 - x0 + .55, .17, .80], .03)      # the step
    for k in ('front', 'back'):                                    # windows: a long stone over them, a sill that throws the rain off
        sg = 1 if k == 'front' else -1
        for o in OPEN[k][1:] if k == 'front' else OPEN[k]:
            m, half = (o['from'] + o['to']) / 2, (o['to'] - o['from']) / 2
            block(p['stone'], up3(m + .02, o['high'] + .13, sg * (DO - .10)), np.array([half + .24, .135, .17]), 850 + int(m * 10))
            block(p['stone'], up3(m, o['low'] - .055, sg * (DO + .02)), np.array([half + .16, .06, .20]), 860 + int(m * 10))
            for e in (-1, 1):
                block(p['stone'], up3(m + e * (half + .085), (o['low'] + o['high']) / 2, sg * (DO - .10)), np.array([.10, (o['high'] - o['low']) / 2, .16]), 870 + int(m * 10) + e)


def wedge(s, q, z0, z1, seed):
    """a stone of an arch: q its face, four corners in x and y"""
    f = ONE * [.84 + .16 * np.random.default_rng(seed).random(), 1, 1, 1]
    a, b = q * [1, 1, 0] + [0, 0, z1], q * [1, 1, 0] + [0, 0, z0]
    o = np.random.default_rng(seed).random(2)
    quad(s, a, a[:, :2] / 2 + o, f, up3(0, 0, 1))
    m = q.mean(0)
    for i in range(4):
        j = (i + 1) % 4
        n = (q[i] + q[j]) / 2 - m
        quad(s, [a[i], a[j], b[j], b[i]], [[0, 0], [.12, 0], [.12, .15], [0, .15]], f * [.9, 1, 1, 1], n)


# ------------------------------------------------------------ the chamber of boards above
def between(y, holes, m):
    """what a wall leaves free of its openings at m, from below: [(from, to)], None: up to the roof"""
    out = []
    for h in sorted((h for h in holes if h[0] < m < h[1]), key=lambda h: h[2]):
        out.append((y, h[2]))
        y = h[3]
    return out + [(y, None)]


def boards(p, r):
    """boards side by side, each split and not sawn, their lower ends as long as they came. Behind them it is dark"""
    top = lambda x, z: float(r.under(x, z)) + .10
    faces = {'up_front': (lambda x, o: up3(x, 0, JET + o), up3(1, 0, 0), up3(0, 0, 1), -WU, WU), 'up_back': (lambda x, o: up3(x, 0, -BU - o), up3(1, 0, 0), up3(0, 0, -1), -WU, WU),
             'up_right': (lambda x, o: up3(WU + o, 0, x), up3(0, 0, 1), up3(1, 0, 0), -BU, JET), 'left': (lambda x, o: up3(-WU - o, 0, x), up3(0, 0, 1), up3(-1, 0, 0), -BU, JET)}
    for i, (name, (P, along, out, a, b)) in enumerate(faces.items()):
        g = np.random.default_rng(60 + i)
        holes = [(o['from'], o['to'], o['low'], o['high']) for o in OPEN[name]] if name != 'left' else []
        xs = sorted({a, b, *[x for h in holes for x in h[:2]]})
        for x0, x1 in zip(xs[:-1], xs[1:]):                          # the dark skin behind them, in strips that follow the roof
            n = max(1, int((x1 - x0) / .5))
            for q0, q1 in zip(np.linspace(x0, x1, n + 1)[:-1], np.linspace(x0, x1, n + 1)[1:]):
                m = (q0 + q1) / 2
                for lo, hi in between(UNDER + .10, holes, m):
                    t0, t1 = (top(*(P(q, -.04)[[0, 2]])) if hi is None else hi for q in (q0, q1))
                    if min(t0, t1) - lo > .02:
                        quad(p['wood'], [P(q0, -.035) + [0, lo, 0], P(q1, -.035) + [0, lo, 0], P(q1, -.035) + [0, t1, 0], P(q0, -.035) + [0, t0, 0]], [[q0 / 2, -lo / 2], [q1 / 2, -lo / 2], [q1 / 2, -t1 / 2], [q0 / 2, -t0 / 2]], ONE * [.34 if not PLAIN[0] else .8, 1, 1, 1], out)
        if PLAIN[0]:
            continue
        x, k = a - .02, 0
        while x < b - .03:
            w = min(.17 + .13 * g.random(), b + .02 - x)
            edge = [h_ for h in holes for h_ in h[:2] if x + .05 < h_ < x + w - .001]
            if edge:
                w = edge[0] - x
            near = [h_ for h in holes for h_ in h[:2] if 0 < h_ - x - w < .07]
            if near:
                w = near[0] - x
            if b - x - w < .08:
                w = b + .02 - x
            m = x + w / 2
            lo = UNDER - .02 - .11 * g.random()
            spans = between(lo, holes, m)
            o = .004 + .022 * (k % 2) + .006 * g.random()
            f = .74 + .26 * g.random()
            stuff = 'pale' if g.random() < .07 else 'wood'
            for y0, y1 in spans:
                q = P(m, o)
                y1 = top(q[0], q[2]) if y1 is None else y1
                if y1 - y0 < .05:
                    continue
                tip, a2, u = along * .004 * g.normal() * (y1 - y0), along * (w - .008) / 2, g.random(2)
                A, B = q + [0, y0, 0] - tip + out * .021, q + [0, y1, 0] + tip + out * .021
                L = (y1 - y0) / 2
                for i0, i1, n_, e in ((A - a2, A + a2, out, w / 2), (A + a2, A + a2 - out * .042, along, .021), (A - a2, A - a2 - out * .042, -along, .021)):      # nobody sees its back or its top
                    up = B - A
                    quad(p[stuff], [i0, i1, i1 + up, i0 + up], [[u[0], u[1]], [u[0] + e, u[1]], [u[0] + e, u[1] - L], [u[0], u[1] - L]], ONE * [f, 1, 1, 1], n_)
                quad(p[stuff], [A - a2, A + a2, A + a2 - out * .042, A - a2 - out * .042], [[0, 0], [w / 2, 0], [w / 2, .02], [0, .02]], ONE * [f * .7, 1, 1, 1], up3(0, -1, 0))
            x, k = x + w, k + 1
    y = UNDER + .13                                                  # the floor of the chamber where it stands out, seen from below: boards on beams
    n = 5
    for k in range(n):
        d = (JET - DO) / n
        slab(p['wood'], up3(0, F - .13, DO + (k + .5) * d), [2 * WU - .1, .05, d - .008], 0., ONE * [.55 + .08 * (k % 3), 1, 1, 1])
    for x in np.linspace(-WO + .16, WO - .16, 7):
        beam_box(p['beam'], up3(x, F - .27, (JET + DO) / 2 - .10), [0, 0, 1], [0, 1, 0], [1, 0, 0], [JET - DO + .16, .23, .19], ONE * [.8, 1, 1, 1])
    for x in (-WO + .16, WO - .16) if not PLAIN[0] else ():         # and under the outer two a knee that grew that way
        a, b = up3(x, F - 1.16, DO + .02), up3(x, F - .38, JET - .14)
        pts = [a, a + [0, .30, .06], a + [0, .56, .20], b - [0, .06, .10], b]
        tube(p['beam'], pts, [.10, .115, .12, .105, .09], 6, 2., craft.plain, .05, 7)
        block(p['stone'], a - [0, .10, -.02], np.array([.15, .10, .17]), 900 + int(x * 9))


def frame(p, side, o, face, sill=.34, shut=('green', 2.9, 2.5), box=None, seed=0):
    """a window from outside (its glass: outside()): a hewn frame, a sill, two shutters that stand open"""
    q = Pile()
    x, w, y0, y1 = 0., o['to'] - o['from'], o['low'], o['high']
    h, y = y1 - y0, (y0 + y1) / 2
    g = np.random.default_rng(seed)
    for sg in (-1, 1):
        beam_box(q['beam'], up3(sg * (w / 2 + .045), y, .0), [0, 1, 0], [sg, 0, 0], [0, 0, 1], [h + .02, .12, .26], shade(.9))
    k = 5
    t = np.linspace(-w / 2 - .20, w / 2 + .20, k + 1)                # its upper beam was bent when it was a tree
    ys = y1 + .07 + .06 * (1 - (t / t[-1]) ** 2)
    for i in range(k):
        beam(q['beam'], up3(t[i], ys[i], .02), up3(t[i + 1], ys[i + 1], .02), .28, .16, shade(.95))
    slab(q['pale'], up3(0, y0 - .045, .09), [w + .34, .08, .44], 0., ONE, tip=.01)
    for sg, open_ in ((-1, shut[1]), (1, shut[2])) if not PLAIN[0] else ():
        a = up3(sg * (w / 2 + .10), y, .12)
        dr = up3(-sg * np.cos(open_), 0, np.sin(open_))
        n = np.cross(dr, [0, 1, 0])
        k = max(3, int(w / 2 / .19))
        ww = (w / 2 + .03) / k
        for i in range(k):
            hh = h + .05 * (g.random() - .5)
            beam_box(q[shut[0]], a + dr * (i + .5) * ww + n * .008 * (-1) ** i, [0, 1, 0], dr, n, [hh, ww - .010, .038], shade(.80 + .2 * g.random()))
        for yy in (y0 + h * .2, y1 - h * .2):                        # its iron hinge, short: it ends before the next board
            beam_box(q['iron'], a + dr * ww * .55 + [0, yy - y, 0] + n * (.030 if n[2] > 0 else -.030), dr, [0, 1, 0], n, [ww * 1.2, .035, .012])
    if box and not PLAIN[0]:
        m = up3(0, y0 - .02, .33)
        for z_, hh in ((.115, .20), (-.115, .20)):
            slab(q['wood'], m + [0, .08, z_], [w * .92, hh, .025], 0., shade(.85))
        for sg in (-1, 1):
            slab(q['wood'], m + [sg * w * .45, .08, 0], [.025, .19, .21], 0., shade(.7))
        slab(q['earth'], m + [0, .13, 0], [w * .90, .03, .21])
        for sg in (-1, 1):
            tube(q['iron'], [m + [sg * w * .3, -.03, .10], m + [sg * w * .3, -.12, -.02], m + [sg * w * .3, -.24, -.16]], [.014, .014, .012], 4, 2., craft.plain)
        for k, b in enumerate(box):
            plants.clump(q['@'], b[0], m + [(k + .5) / len(box) * w * .88 - w * .44, .13, .01 * (-1) ** k], b[1], b[2], .35 * (-1) ** k, 2, seed + k, .55)
    m, c = np.eye(4), (o['from'] + o['to']) / 2
    ax = {'front': ([1, 0, 0], [0, 0, 1], [c, 0, face]), 'back': ([-1, 0, 0], [0, 0, -1], [c, 0, -face]), 'right': ([0, 0, -1], [1, 0, 0], [face, 0, c]), 'left': ([0, 0, 1], [-1, 0, 0], [-face, 0, c])}[side.replace('up_', '')]
    m[:3, 0], m[:3, 2], m[:3, 3] = ax
    q.into(p, m)


# ------------------------------------------------------------ lanterns
def great_lantern(p, m, s=1.):
    """the biggest lantern of the village. m: the hook it hangs from. Eight panes of horn between eight bars, over it a hood of straw like the house's own"""
    n, y0, y1 = 8, -1.52 * s, -.62 * s
    a = 2 * np.pi * (np.arange(n + 1) + .5) / n
    R = lambda y: s * (.30 + .13 * (y - y0) / (y1 - y0))              # wider above
    e = lambda y, k, f=1.: m + up3(np.cos(a[k]) * R(y) * f, y, np.sin(a[k]) * R(y) * f)
    for k in range(n):
        q = [e(y0, k), e(y0, k + 1), e(y1, k + 1), e(y1, k)]
        quad(p['glow'], q, [[0, 0], [.12, 0], [.12, -.4], [0, -.4]], ONE, np.mean(q, 0) - m - [0, (y0 + y1) / 2, 0])
        if not PLAIN[0]:
            post(p['iron'], e(y0 - .02, k, 1.04), e(y1 + .02, k, 1.04), .020 * s, k, 4)
    turned(p['iron'], m, [(.05 * s, y0 - .20 * s), (.16 * s, y0 - .13 * s), (.36 * s, y0 - .06 * s), (.37 * s, y0), (.05, y0 + .01)], n, a[0], False)
    turned(p['iron'], m, [(R(y1) * 1.02, y1 - .01), (R(y1) * 1.14, y1 + .02), (R(y1) * 1.14, y1 + .06 * s), (.10, y1 + .07 * s)], n, a[0], False)
    # its hood: thick, its edge ragged, its tip flopped over
    k = 10
    an = np.linspace(0, 2 * np.pi, k + 1)
    rows = [(.40, y1 + .02, .60), (.60, y1 - .10, .75), (.66, y1 - .08, .95), (.60, y1 + .06, 1.), (.40, y1 + .28 * s, .95), (.20, y1 + .46 * s, .9), (.075, y1 + .58 * s, .85), (.03, y1 + .62 * s, .8)]
    g = np.random.default_rng(3)
    j = np.append(g.random(k), 0)
    j[-1] = j[0]
    P = np.array([[m + up3(np.cos(b) * r * s * (1 + .05 * jj), y - (.07 * jj if i in (1, 2) else 0), np.sin(b) * r * s * (1 + .05 * jj)) for b, jj in zip(an, j)] for i, (r, y, _) in enumerate(rows)])
    c = np.array([[[f, 0, 0, 0]] * (k + 1) for _, _, f in rows])
    uv = np.stack(np.broadcast_arrays(an[None] / 6.28 * 2., -np.array([y for _, y, _ in rows])[:, None] / 2 - np.arange(len(rows))[:, None] * .02), 2)
    sheet(p['straw'], P, P - (m + [0, y1 - .3, 0]), uv=uv, c=c)
    if not PLAIN[0]:
        turned(p['iron'], m, [(.05 * s, y1 + .54 * s), (.055 * s, y1 + .58 * s), (.05 * s, y1 + .62 * s)], 7, 0., False)
        ring(p['iron'], m - [0, .02, 0], .045, .012, 7, (1, 0, 0))
    p.lamps.append((m + [0, (y0 + y1) / 2, 0], 2.2))


@small
def lantern(p, m, size=1., burns=True):
    from houses import lantern as one
    one(p, m, size, burns)


@small
def straw_cap(p, m, s):
    """what every lantern in this house wears"""
    turned(p['straw'], m, [(.10 * s, -.13 * s), (.20 * s, -.16 * s), (.20 * s, -.12 * s), (.11 * s, .0), (.035 * s, .10 * s)], 8, .3, True, .08, int(m[0] * 50) % 90)


def outside(h):
    """all of it, in its own frame"""
    p = Pile()
    r = roof()
    p.hood = r
    r.thatch(p, rows=4, fine=.7, rafters=0, seed=13, cap=.36), r.hem(p['straw'], .15)
    from houses import hangs
    hangs(p, r)
    tower(p), boards(p, r)
    for o in OPEN['up_front']:
        reveal(p, 'up_front', o, 'wood', .24, JET)
        frame(p, 'up_front', o, JET + .03, box=[(plants.POPPY, .5, .36), (plants.DAISY, .5, .34), (plants.WEED, .5, .34), (plants.POPPY, .5, .32), (plants.DAISY, .5, .36)], shut=('green', 2.75, 2.92), seed=2)
    for o in OPEN['up_right']:
        reveal(p, 'up_right', o, 'wood', .24, WU)
        frame(p, 'up_right', o, WU + .03, shut=('green', 2.9, 2.6), seed=5)
    for k in ('front', 'back'):
        for o in OPEN[k][k == 'front':]:
            shutters(p, k, o, DO + .06, 7 if k == 'front' else 8)
    for k in ('front', 'back', 'up_front', 'up_right'):             # glass in lead, a hand deep in the wall. The slot stays open: the great lantern's rope goes through it
        for o in OPEN[k]:
            if o['kind'] == 'window':
                m, y, w, h = (o['from'] + o['to']) / 2, (o['low'] + o['high']) / 2, o['to'] - o['from'], o['high'] - o['low']
                m, a = {'front': (up3(m, y, DO - .15), up3(1, 0, 0)), 'back': (up3(m, y, -DO + .15), up3(-1, 0, 0)), 'up_front': (up3(m, y, JET - .13), up3(1, 0, 0)), 'up_right': (up3(WU - .13, y, m), up3(0, 0, -1))}[k]
                craft.glass(p, m, a, w, h, 'brick', .35, 1., m[0] * 3 + y)
    chimney(p, r)
    things(p, r)
    # the great lantern on its chain, from the very tip
    n = len(r.vs) if hasattr(r, 'vs') else r.out.shape[1]
    e = (r.out[0, n // 2] + r.inn[0, n // 2]) / 2
    hook = e + up3(0, -.55, -.12)
    if not PLAIN[0]:
        links(p, e + [0, .02, -.12], hook)
    great_lantern(p, hook, .92)
    p.tip = hook
    p.bend(lean)
    p.stops = [[lean(q[0]), lean(q[1]), q[2]] if np.ndim(q[1]) else [lean(q[0]), q[1], q[2]] for q in p.stops]
    p.low = [lean(v) for v in p.low]
    return p


def links(p, a, b):
    """a chain: every other link turned"""
    n = max(2, int(np.linalg.norm(b - a) / .085))
    for k in range(n):
        m = a + (b - a) * (k + .5) / n
        ang = np.linspace(0, 2 * np.pi, 6)
        d = up3(1, 0, 0) if k % 2 else up3(0, 0, 1)
        tube(p['iron'], [m + d * np.cos(t) * .034 + up3(0, np.sin(t) * .056, 0) for t in ang], np.full(6, .011), 3, 2., craft.plain)


@small
def shutters(p, side, o, face, seed):
    sg = 1 if side == 'front' else -1
    g = np.random.default_rng(seed)
    w, h, c = o['to'] - o['from'], o['high'] - o['low'], (o['from'] + o['to']) / 2
    for e, open_ in ((-1, 2.95), (1, 2.80)):
        a = up3(c + e * (w / 2 + .21), (o['low'] + o['high']) / 2, sg * (face + .05))
        dr = up3(-e * np.cos(open_), 0, sg * np.sin(open_))
        n = np.cross(dr, [0, 1, 0])
        n = n if n[2] * sg > 0 else -n
        ww = w / 2 / 3
        for i in range(3):
            beam_box(p['green'], a + dr * (i + .5) * ww + n * .008 * (-1) ** i, [0, 1, 0], dr, n, [h + .04 * (g.random() - .5), ww - .01, .038], shade(.80 + .2 * g.random()))


def chimney(p, r):
    """it stands before the left wall: a broad breast for the hearth, shoulders of slanted stone, and then a thin neck that looks out over the straw"""
    z, w = M['hearth'][2], .84
    rows = [(-.9, w, .62), (1.55, w - .04, .56), (2.35, .50, .44), (3.6, .43, .40), (6.2, .40, .38), (8.35, .37, .36)]
    X = -WO + .10
    for (y0, w0, d0), (y1, w1, d1) in zip(rows[:-1], rows[1:]):
        n = max(1, int((y1 - y0) / .5))
        for k in range(n):
            t0, t1 = k / n, (k + 1) / n
            f = lambda t: (y0 + (y1 - y0) * t, w0 + (w1 - w0) * t, d0 + (d1 - d0) * t)
            (ya, wa, da), (yb, wb, db) = f(t0), f(t1)
            g = lambda y, w_, d_: [up3(X, y, z + w_), up3(X - d_, y, z + w_ * .94), up3(X - d_, y, z - w_ * .94), up3(X, y, z - w_)]
            A, B = g(ya, wa, da), g(yb, wb, db)
            if ya > 2.6:                                              # above the shoulders it stands free behind the boards too
                A[0][0] = A[3][0] = X + .02
                B[0][0] = B[3][0] = X + .02
            for i, j, n_ in ((0, 1, up3(0, 0, 1)), (1, 2, up3(-1, 0, 0)), (2, 3, up3(0, 0, -1)), (3, 0, up3(1, 0, 0))):
                if i == 3 and ya < 2.3:                               # that side is in the wall, and the hearth looks at it from inside
                    continue
                L = np.linalg.norm(A[j] - A[i])
                quad(p['field'], [A[i], A[j], B[j], B[i]], [[.3 * i, -ya / 2], [.3 * i + L / 2, -ya / 2], [.3 * i + np.linalg.norm(B[j] - B[i]) / 2, -yb / 2], [.3 * i, -yb / 2]], ONE, n_)
    y = rows[-1][0]
    m = up3(X - .18, y, z)
    g = np.random.default_rng(77)
    for k in range(2):                                               # its crown: two rounds of stones that stand out a little
        for i, (dx, dz, a, b) in enumerate(((-.20, 0, .10, .46), (.20, 0, .10, .46), (0, .37, .30, .10), (0, -.37, .30, .10))):
            block(p['stone'], m + [dx, .09 + .17 * k, dz], np.array([a + .02 * k, .085, b + .02 * k]), 950 + i + 10 * k)
    slab(p['stone'], m + [0, .02, 0], [.42, .05, .66], 0., ONE * [.12, 1, 1, 1])
    p.smoke.append([m + [0, .30, 0], .55])
    p.stops.append([up3(X - .25, 0, z + .42), .46, None]), p.stops.append([up3(X - .25, 0, z - .42), .46, None])
    if not PLAIN[0]:                                                # a collar of straw where it goes through the eave, against the rain
        y = float(r.under(-WU - .30, z)) + .38


def things(p, r):
    """what the keeper of the bridge needs, and where it is kept"""
    x0 = OPEN['front'][0]['to'] + .35
    for k, x in enumerate((-2.38, x0, 1.70, 2.45)):             # lanterns wait on hooks under the chamber for the evening
        a = up3(x, F - .30, DO + .36)
        if not PLAIN[0]:
            tube(p['iron'], [a + [0, .06, 0], a - [0, .07, 0], a + [0, -.13, .035], a + [0, -.10, .06]], [.012, .012, .010, .006], 4, 2., craft.plain)
            m = a - [0, .12, -.03]
            lantern(p, m, (.95, 1.05, .8, .95, .85)[k], k in (0, 1, 3)), straw_cap(p, m, (1.0, 1.1, .85, 1.0, .9)[k])
    # the bench below the window, with one that is being mended, a can of oil and a rag
    bench(p, up3(1.02, 0, DO + .34), up3(2.62, 0, DO + .34), .44, .36, under=True)
    lantern(p, up3(2.30, .86, DO + .33), .86, False), pot(p, up3(1.92, .45, DO + .36), .10, .19, stuff='copper')
    craft.basket(p, up3(1.28, .45, DO + .34), .17, .14, 'garlic', 4, 0)
    # the long ladder lies on two pegs on the right, the planks for the bridge stand behind it
    for z in (-2.0, 1.9):
        if not PLAIN[0]:
            post(p['beam'], up3(WO - .05, 1.22, z), up3(WO + .27, 1.27, z), .040, 3, 5)
    ladder(p, up3(WO + .17, 1.30, -2.75), up3(WO + .17, 1.30, 2.65), .38, 12)
    for k in range(6) if not PLAIN[0] else ():
        slab(p['wood'], up3(WO + .16 + .075 * k, 1.22 + .05 * (k * 3 % 4), -DO + .28 - .27 * (k % 2)), [.055, 2.75 - .2 * (k * 2 % 3), .26], .04 * k - .1, ONE * [.70 + .06 * k, 1, 1, 1], tip=.055)
    p.stops += [[up3(WO + .34, 0, -DO + .15), .36, None], [up3(WO + .20, 0, -2.4), up3(WO + .20, 0, 2.4), .24]]
    firewood(p, up3(WO + .06, 0, .3), 1.9, .72, .42, np.pi / 2, 21)
    # a coil of thick rope on a peg beside the door, the pole that lights the lamps, a boat hook
    c = up3(-2.36, 1.42, DO + .10)
    if not PLAIN[0]:
        post(p['beam'], c + [0, .16, -.10], c + [0, .20, .14], .028, 5, 5)
        for k in range(3):
            a = np.linspace(0, 2 * np.pi, 11)
            q = .20 + .016 * k
            tube(p['sack'], [c + up3(np.sin(t) * q * .82, np.cos(t) * q - .06, .035 * (k % 2) + .018 * k - .02) for t in a], np.full(11, .024), 4, 2., craft.plain)
    barrel(p, up3(-WO - .62, .0, 2.55), .36, .92, 'water', 2)       # under the low eave: rain runs into it
    bucket(p, up3(-WO - .72, .0, 1.86), .16, .27, 4, water=False)
    climber_on(p, plants.IVY, up3(-WO - .06, 2.55, 1.45), (0, 0, 1), (-1, 0, 0), 1.7, 2.5, 6)
    climber_on(p, plants.IVY, up3(-WO - .06, 2.35, -2.35), (0, 0, 1), (-1, 0, 0), 1.9, 2.3, 7)
    climber_on(p, plants.ROSE, up3(-1.9, 2.5, -DO - .06), (1, 0, 0), (0, 0, -1), 1.7, 2.5, 8)
    craft.tall(p, [(-WO - .36, 0, .35), (-WO - .33, 0, -1.75), (-1.35, 0, -DO - .36), (1.9, 0, -DO - .34), (2.3, 0, -DO - .30)], 5, 1.6, (1, 2, 0))

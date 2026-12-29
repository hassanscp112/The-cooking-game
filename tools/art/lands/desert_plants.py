"""What grows in the desert: date palms, umbrella acacias, saxaul with hanging twigs, broom like a round brush, dry cushions, bitter apples on their vines, reeds.
Every plant is wood (tubes with bark round them) and cards with drawn twigs on them. All pictures stand in one sheet of 4 x 4."""
import numpy as np

from landkit import noise, unit
from plants import Cards, Sheet, _line, fewer_cards

rot = lambda v, a: np.array([v[0] * np.cos(a) - v[1] * np.sin(a), v[0] * np.sin(a) + v[1] * np.cos(a)])
DUSTY = [(104, 112, 78), (86, 98, 66), (122, 126, 90), (74, 86, 60)]
GREY = [(118, 122, 94), (98, 106, 80), (136, 138, 108), (84, 92, 72)]
DRY = [(148, 128, 100), (128, 109, 84), (164, 146, 116), (108, 91, 71)]
DEAD = [(138, 108, 80), (116, 90, 68), (156, 128, 96), (96, 74, 58)]


# ------------------------------------------------------------ the pictures
def frond(tones, thin=0.):
    """a palm leaf, its rib up the middle"""
    def draw(d, n, g):
        for k in range(31):
            f = (k + .5) / 31
            y = n - 1 - f * (n - 26)
            long = n * .47 * (np.sin(np.pi * min(f * .86 + .16, 1.)) ** .6) * (1 if f > .10 else .35)
            for s in (-1, 1):
                if g.random() < thin:
                    continue
                a = np.radians(g.uniform(28, 46) + 22 * f)
                p = np.array([n / 2, y])
                v = np.array([s * np.cos(a), -np.sin(a)])
                t = np.array(tones[g.integers(len(tones))], float)
                m = 5
                for i in range(m):
                    q = p + v * long * g.uniform(.9, 1.05) / m
                    _line(d, p, q, t * (.74 + .36 * i / m), 3 if i < 3 else 2)
                    v = v + [0, .07]
                    p = q
        _line(d, (n / 2, n - 1), (n / 2, 25), np.array(tones[2]) * 1.12, 2)
    return draw


def spray(tones, wood):
    """a flat bough of an acacia seen from above: a twig from the lower edge to the upper one that forks again and again, fine leaves on it, much air between them"""
    def draw(d, n, g):
        def go(p, v, long, deep):
            k = 0
            while k * 4 < long:
                q = p + v * 4
                if min(q) < 5 or max(q) > n - 5:
                    return
                _line(d, p, q, wood, 2 if deep == 0 and k < 12 else 1)
                for s in (-1, 1):
                    if deep and g.random() < .74:
                        w = rot(v, s * g.uniform(.7, 1.3))
                        t = np.array(tones[g.integers(len(tones))], float)
                        for i in range(2):
                            e = q + w * (3 + i * 2.8)
                            d.ellipse([e[0] - 1.5, e[1] - 1.2, e[0] + 1.5, e[1] + 1.2], fill=tuple(int(x) for x in t * g.uniform(.8, 1.12)) + (255,))
                if deep < 2 and k > 2 and g.random() < (.42 if deep == 0 else .20):
                    go(q, rot(v, g.choice([-1, 1]) * g.uniform(.5, 1.25)), long * g.uniform(.30, .62), deep + 1)
                p = q
                v = unit(v + g.normal(0, .11, 2))
                k += 1
        for x0 in (.38, .62):
            go(np.array([n * x0, n - 6.]), unit(np.array([(x0 - .5) * 1.5, -1.])), n * 1.05, 0)
    return draw


def whips(tones, many, spread, low, high, droop=0., wide=1, from_=.05):
    """thin rods out of one foot"""
    def draw(d, n, g):
        for _ in range(many):
            a = g.normal(0, spread)
            p = np.array([n * (.5 + g.normal(0, from_)), n - 1.])
            v = np.array([np.sin(a), -np.cos(a)])
            t = np.array(tones[g.integers(len(tones))], float)
            long = n * g.uniform(low, high)
            m = int(long / 4)
            for k in range(m):
                q = p + v * 4
                _line(d, p, q, t * (.66 + .5 * k / m), wide + (k < m * .3))
                if g.random() < .10 and k > 2:
                    w = rot(v, g.choice([-1, 1]) * g.uniform(.25, .6))
                    _line(d, q, q + w * g.uniform(6, 16), t, 1)
                v = unit(v + [np.sign(v[0]) * droop * .3, droop] + g.normal(0, .05, 2))
                p = q
    return draw


def hanging(tones, wood):
    """twigs that hang down like wet hair"""
    def draw(d, n, g):
        for _ in range(30):
            x = n * g.uniform(.10, .90)
            p = np.array([x, n * g.uniform(0, .16) + 40 * abs(x / n - .5) ** 1.5])
            t = np.array(tones[g.integers(len(tones))], float)
            v = np.array([(x / n - .5) * .5, 1.])
            for k in range(int(g.uniform(8, 24))):
                q = p + v * 4
                if q[1] > n - 2:
                    break
                _line(d, p, q, t * (.7 + .02 * k), 1 if k > 5 else 2)
                if g.random() < .35:
                    _line(d, q, q + [g.choice([-1, 1]) * g.uniform(3, 7), g.uniform(4, 9)], t * .95, 1)
                v = unit(v + g.normal(0, .06, 2))
                p = q
        _line(d, (n * .1, 6), (n * .5, 1), wood, 2)
        _line(d, (n * .9, 6), (n * .5, 1), wood, 2)
    return draw


def cushion(tones):
    """a dense little brush: many thin twigs that come up side by side, fork, and are light only at their ends. No solid middle, or each card reads as a leaf"""
    def draw(d, n, g):
        for k in range(26):
            f = ((k * 11) % 26 + .5) / 26 * 2 - 1
            p = np.array([n * (.5 + .20 * f), n - 1.])
            a = f * 1.15 + g.normal(0, .09)
            v = np.array([np.sin(a), -np.cos(a)])
            t = np.array(tones[g.integers(len(tones))], float)
            m = int(n * g.uniform(.62, .95) * (1 - .22 * f * f) / 5)
            for i in range(m):
                q = p + v * 5
                light = .34 + .80 * (i / m) ** 1.3
                _line(d, p, q, t * light, 2 if i < m * .55 else 1)
                if i > m * .30 and g.random() < .55:
                    w = rot(v, g.choice([-1, 1]) * g.uniform(.4, .9))
                    r = q + w * g.uniform(5, 11)
                    _line(d, q, r, t * light * 1.08, 1)
                    if g.random() < .5:
                        _line(d, r, r + rot(w, g.uniform(-.6, .6)) * 4, t * light * 1.15, 1)
                v = unit(v + g.normal(0, .10, 2))
                p = q
    return draw


def vine(tones):
    """runners of a bitter apple on the sand, seen from above, from the lower edge upwards: lobed grey-green leaves left and right"""
    def draw(d, n, g):
        for s0 in (-.35, .05, .42):
            p = np.array([n / 2, n - 1.])
            v = unit(np.array([s0, -1.]))
            for k in range(20):
                v = unit(v + [.5 * (p[0] < n * .12) - .5 * (p[0] > n * .88), 0])      # stays inside its square
                q = p + v * 6
                if min(q) < 6 or q[0] > n - 6:
                    break
                _line(d, p, q, (124, 122, 84), 1)
                if k > 1:
                    s = 1 if k % 2 else -1
                    c = q + rot(v, s * 1.2) * 7
                    t = np.array(tones[g.integers(len(tones))], float)
                    for i in range(5):
                        e = c + rot(v, s * (.2 + (i - 2) * .55)) * g.uniform(3, 6)
                        d.ellipse([e[0] - 2.4, e[1] - 2, e[0] + 2.4, e[1] + 2], fill=tuple(int(x) for x in t * (.82 + .09 * i)) + (255,))
                v = unit(v + g.normal(0, .22, 2))
                p = q
    return draw


def fig(tones, wood):
    def draw(d, n, g):
        for _ in range(8):
            a = g.uniform(-1.2, 1.2)
            _line(d, (n / 2, n - 1), (n / 2 + np.sin(a) * n * .4, n - np.cos(a) * n * .8), wood, 2)
        for _ in range(64):
            x, y = n * g.uniform(.08, .92), n * g.uniform(.06, .90)
            if (x / n - .5) ** 2 + (y / n - .5) ** 2 > .19:
                continue
            t = np.array(tones[g.integers(len(tones))], float) * g.uniform(.72, 1.15)
            r = g.uniform(5, 8.5)
            for i in range(3):
                e = np.array([x, y]) + [(i - 1) * r * .7, abs(i - 1) * r * .3]
                d.ellipse([e[0] - r * .55, e[1] - r * .8, e[0] + r * .55, e[1] + r * .6], fill=tuple(int(v) for v in t * (1 - .10 * i)) + (255,))
            _line(d, (x, y - r * .7), (x, y + r * .7), t * 1.25, 1)
    return draw


def dates(d, n, g):
    for _ in range(26):
        a = g.normal(0, .30)
        p = np.array([n / 2, 0.])
        v = np.array([np.sin(a), np.cos(a)])
        for k in range(int(g.uniform(13, 27))):
            q = p + v * 4
            _line(d, p, q, (142, 112, 66), 1)
            if k > 5 and g.random() < .8:
                e = q + [g.choice([-1, 1]) * 2.4, 0]
                d.ellipse([e[0] - 2.2, e[1] - 2.8, e[0] + 2.2, e[1] + 2.8], fill=[(128, 76, 42), (98, 54, 34), (146, 96, 50)][g.integers(3)] + (255,))
            v = unit(v + [-v[0] * .06, .05])
            p = q


def sheet():
    s = Sheet(4, 4, 128, 17)
    s.cell(0, 0, frond([(98, 112, 74), (80, 96, 64), (116, 124, 84), (68, 84, 58)]))
    s.cell(1, 0, frond(DEAD, .25))
    s.cell(2, 0, spray([(86, 98, 62), (70, 82, 54), (104, 110, 74)], (92, 74, 58)))
    s.cell(3, 0, hanging([(116, 124, 92), (96, 106, 78), (138, 140, 106)], (150, 134, 114)))
    s.cell(0, 1, whips(GREY, 30, .40, .60, .97, .012, 2))
    s.cell(1, 1, cushion([(168, 166, 122), (142, 146, 106), (190, 182, 138), (120, 124, 92)]))
    s.cell(2, 1, whips(DRY, 34, .30, .40, .92, .045))
    s.cell(3, 1, cushion(DRY))
    s.cell(0, 2, whips([(92, 112, 66), (76, 94, 56), (118, 128, 80), (142, 130, 88)], 13, .13, .55, .97, .01, 2, .22))
    s.cell(1, 2, vine([(108, 122, 82), (92, 106, 72), (126, 136, 94)]))
    s.cell(2, 2, fig([(72, 92, 50), (58, 78, 44), (92, 108, 60)], (110, 98, 84)))
    s.cell(3, 2, dates)
    s.cell(0, 3, whips([(84, 108, 54), (66, 90, 46), (104, 122, 66)], 40, .55, .35, .75, .07, 1, .10))
    s.cell(1, 3, hanging([(82, 108, 58), (64, 90, 48), (104, 126, 70)], (70, 80, 50)))
    return s


# ------------------------------------------------------------ wood
def tube(points, r0, r1, sides=6, tile=1.3, rings=None):
    """a bough along points. rings: how many metres apart the scales of a palm sit"""
    p = np.asarray(points, float)
    n = len(p)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    r = r0 + (r1 - r0) * (s / s[-1]) ** .9 if np.isscalar(r0) else np.asarray(r0)
    d = unit(np.gradient(p, axis=0))
    a = unit(np.cross(d[0], [.3, .1, .95]))
    v, m, uv = [], [], []
    th = np.linspace(0, 2 * np.pi, sides + 1)
    for i in range(n):
        a = unit(a - d[i] * (a @ d[i]))
        b = np.cross(d[i], a)
        o = np.cos(th)[:, None] * a + np.sin(th)[:, None] * b
        v.append(p[i] + o * r[i])
        m.append(o)
        uv.append(np.stack([th / (2 * np.pi) * max(round(r0 * 6 if np.isscalar(r0) else 1), 1), np.full(sides + 1, s[i] / tile)], 1))
    t = []
    k = sides + 1
    for i in range(n - 1):
        for j in range(sides):
            q = i * k + j
            t += [[q, q + k, q + 1], [q + 1, q + k, q + k + 1]]
    v, m, uv, t = np.concatenate(v), np.concatenate(m), np.concatenate(uv), np.array(t)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * m[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, m, uv, t


def joined(them):
    k, out = 0, [[], [], [], []]
    for v, n, uv, t in them:
        for o, x in zip(out, (v, n, uv, t + k)):
            o.append(x)
        k += len(v)
    return tuple(np.concatenate(x) for x in out)


def grown(g, p, v, long, r, rules, depth=0):
    """a bough that forks. rules: how it goes on, one entry for each fork: (forks, how far they spread, part of the length, wobble, pull (x, y, z))"""
    forks, spread, part, wobble, pull = rules[depth]
    m = 4 if depth < 2 else 3
    pts = [np.asarray(p, float)]
    v = unit(np.asarray(v, float))
    for _ in range(m):
        v = unit(v + g.normal(0, wobble, 3) + np.asarray(pull) / m)
        pts.append(pts[-1] + v * long / m)
    limbs, tips = [(np.array(pts), r, r * (.62 if depth + 1 < len(rules) else .35), depth)], []
    if depth + 1 == len(rules):
        return limbs, [(pts[-1], v), (pts[-2], v)]
    side = unit(np.cross(v, [.31, .2, .9]))
    a0 = g.uniform(0, 6.3)
    for k in range(forks):
        a = a0 + 2 * np.pi * k / forks + g.normal(0, .35)
        o = side * np.cos(a) + np.cross(v, side) * np.sin(a)
        l2, t2 = grown(g, pts[-1] if k < 2 else pts[-2], v + o * spread * g.uniform(.7, 1.3), long * part * g.uniform(.75, 1.2), r * .62, rules, depth + 1)
        limbs += l2
        tips += t2
    return limbs, tips


def wood_of(limbs, sides, least=0., tile=.9):
    return joined([tube(p, a, b, max(sides - d, 3), tile) for p, a, b, d in limbs if a > least])


# ------------------------------------------------------------ the plants. Each: (wood fine, leaves fine, wood plain, leaves plain)
def palm(seed, tall, s):
    g = np.random.default_rng(seed)
    lean = np.array([g.normal(0, .16), 0, g.normal(0, .16)]) * tall
    h = np.linspace(0, 1, max(int(tall * 1.6), 6))
    pts = np.stack([lean[0] * h ** 1.7, h * tall, lean[2] * h ** 1.7], 1) - [0, .3, 0]
    r = (.215 + .10 * np.exp(-h * tall / .5) + .05 * np.exp(-((h - 1) * tall / .7) ** 2)) * g.uniform(.92, 1.1)
    trunk = tube(pts, r, 0, 9, 1.25)
    top = pts[-1]
    leaves, plain = Cards(), Cards()

    def leaf(at, a, up0, long, box, bend, col, into, parts=4, broad=.44):
        o = np.array([np.cos(a), 0, np.sin(a)])
        side = np.array([-np.sin(a), 0, np.cos(a)])
        u0, v0, u1, v1 = box
        e = up0
        p = at.copy()
        twist = g.normal(0, .35)
        row = []
        for k in range(parts + 1):
            f = k / parts
            d = o * np.cos(e) + np.array([0, np.sin(e), 0])
            up = np.cross(side, d)
            up = up if up[1] > 0 else -up
            w = side * np.cos(twist * f) + up * np.sin(twist * f)
            row.append((p.copy(), w, up, f))
            p = p + d * long / parts
            e -= bend / parts * (.5 + f)
        for (p0, w0, n0, f0), (p1, w1, n1, f1) in zip(row[:-1], row[1:]):
            for s_ in (-1, 1):                                 # two halves in a shallow V
                b = broad * long / 3
                q = np.stack([p0, p0 + (w0 * s_ + n0 * .38) * b, p1 + (w1 * s_ + n1 * .38) * b, p1])
                k = sum(map(len, into.v))
                um = (u0 + u1) / 2
                ue = u1 if s_ > 0 else u0
                y0, y1 = v1 + (v0 - v1) * f0, v1 + (v0 - v1) * f1
                into.v.append(q)
                into.n.append(np.stack([unit(n0 - w0 * s_ * .4)] * 2 + [unit(n1 - w1 * s_ * .4)] * 2))
                into.uv.append(np.array([[um, y0], [ue, y0], [ue, y1], [um, y1]]))
                into.c.append(np.array([[col, f0 * .8, 0, 1], [col, f0 * .8, 0, 1], [min(col + .25, 1), f1 * .8, 0, 1], [min(col + .25, 1), f1 * .8, 0, 1]]))
                into.t.append(np.array([[0, 1, 2], [0, 2, 3]]) + k)
    m = int(g.integers(28, 36))
    for i in range(m):
        f = (i + .5) / m
        a = i * 2.399963 + g.normal(0, .15)
        args = (top + [0, .10 - .25 * f, 0], a, np.radians(84 - 104 * f ** .85 + g.normal(0, 5)), g.uniform(2.7, 3.4) * (1 - .25 * (f < .12)), s.box(0, 0), g.uniform(.9, 1.35), .55 + .45 * (1 - f))
        leaf(*args, leaves)
        if i % 2:
            leaf(*args, plain, 2, .60)
    for i in range(int(g.integers(7, 13))):                    # the old leaves hang down round the trunk
        a = g.uniform(0, 6.3)
        args = (top - [0, .25 + g.uniform(0, .35), 0], a, np.radians(g.uniform(-62, -35)), g.uniform(1.7, 2.5), s.box(1, 0), g.uniform(.5, .9), .45)
        leaf(*args, leaves, 3)
        if i % 3 == 0:
            leaf(*args, plain, 2, .60)
    if tall > 4:
        for i in range(int(g.integers(2, 5))):
            a = g.uniform(0, 6.3)
            o = np.array([np.cos(a), 0, np.sin(a)])
            for k in (0, 1.57):
                w = np.array([np.cos(a + k + .7), 0, np.sin(a + k + .7)])
                leaves.hang(top + o * .42 + [0, -.10, 0], w * .24, [o[0] * .1, -.85, o[2] * .1], s.box(3, 2), face=unit(o + [0, .4, 0]), col=(.8, .1, 0, 1))
    h2 = np.linspace(0, 1, 4)
    p2 = np.stack([np.interp(h2, h, pts[:, i]) for i in range(3)], 1)
    return trunk, leaves.got(), tube(p2, np.interp(h2, h, r), 0, 5, 1.25), plain.got()


def acacia(seed, tall, s):
    g = np.random.default_rng(seed)
    limbs, tips = [], []
    a0 = g.uniform(0, 6.3)
    m = int(g.integers(3, 5))
    for i in range(m):
        a = a0 + 2 * np.pi * i / m + g.normal(0, .3)
        e = g.uniform(.45, .95)
        l_, t_ = grown(g, (np.cos(a) * .10, -.2, np.sin(a) * .10), (np.cos(a) * e, 1, np.sin(a) * e), tall * .55, .135 * g.uniform(.7, 1.1), [(3, .62, .58, .10, (0, .06, 0)), (3, .72, .58, .13, (0, .02, 0)), (2, .8, .62, .16, (0, -.05, 0)), (0, 0, 0, .18, (0, -.1, 0))])
        limbs += l_
        tips += t_
    flat = lambda q: np.where(q[..., 1:2] > tall * .80, np.concatenate([q[..., :1], tall * .80 + (q[..., 1:2] - tall * .80) * .34, q[..., 2:]], -1), q)      # the crown is as flat as a table
    limbs = [(flat(p), a, b, d) for p, a, b, d in limbs]
    leaves = Cards()
    for p, v in tips:
        p = flat(p)
        if p[1] < tall * .60:
            continue
        a = g.uniform(0, 6.3)
        r = tall * g.uniform(.13, .20)
        n = unit(np.array([g.normal(0, .22), 1, g.normal(0, .22)]))
        x = unit(np.cross(n, [np.cos(a), 0, np.sin(a)]))
        z = np.cross(n, x)
        leaves.add(p + [0, g.uniform(-.05, .16), 0] - z * r, x * r, z * r * 2, s.box(2, 0), face=(0, 1, 0) + .4 * n, col=(.85, .35, 0, 1))
        for _ in range(2):
            leaves.add(p + [g.normal(0, r * .6), -.10, g.normal(0, r * .6)], unit(np.array([g.normal(), 0, g.normal()])) * r * .9, np.array([0, .62, 0]) * r, s.box(2, 0), face=(0, 1, 0), col=(.6, .3, 0, 1))
    got = leaves.got()
    return wood_of(limbs, 6, .030), got, wood_of([(p[[0, 2, -1]], a, b, d) for p, a, b, d in limbs], 4, .055), fewer_cards(got, .55, 1.32)


def saxaul(seed, tall, s, dead=False):
    g = np.random.default_rng(seed)
    limbs, tips = [], []
    m = int(g.integers(3, 6))
    for i in range(m):
        a = 2 * np.pi * i / m + g.normal(0, .4)
        e = g.uniform(.35, 1.1)
        l_, t_ = grown(g, (np.cos(a) * .12, -.15, np.sin(a) * .12), (np.cos(a) * e, 1, np.sin(a) * e), tall * .42, .085 * tall / 2.4 * g.uniform(.6, 1.2), [(2, .55, .72, .26, (0, .1, 0)), (3, .6, .62, .24, (0, .05, 0)), (0, 0, 0, .22, (0, .05, 0))])
        limbs += l_
        tips += t_
    leaves = Cards()
    for p, v in tips:
        if dead and g.random() < .8 or p[1] < tall * .38:
            continue
        a = g.uniform(0, 6.3)
        x = np.array([np.cos(a), 0, np.sin(a)])
        r = tall * g.uniform(.15, .24)
        o = unit(p * [1, 0, 1] + [1e-3, 0, 0])
        if g.random() < .55:
            leaves.hang(p + [0, r * .25, 0], x * r, o * r * .4 + [0, -min(r * 2.0, p[1] * .92), 0], s.box(3, 0), face=unit(o + [0, .7, 0]), col=(.95, .4, 0, 1), top=(.6, .7, 0, 1))
        else:
            leaves.add(p - [0, r * .6, 0], x * r * .9, o * r * .3 + [0, r * 1.7, 0], s.box(0, 1), face=unit(o * .5 + [0, 1, 0]), col=(.6, .1, 0, 1), top=(1, .7, 0, 1))
    got = leaves.got()
    return wood_of(limbs, 5, .020, .7), got, wood_of([(p[[0, -1]], a, b, d) for p, a, b, d in limbs], 4, .028, .7), fewer_cards(got, .5, 1.36)


def brush(seed, box, many, low, wide, plain):
    """a round bush out of cards that all come from one foot, 1 m high"""
    g = np.random.default_rng(seed)
    out = []
    for n, big in ((many, 1.), (plain, 1.28)):
        k = Cards()
        for i in range(n):
            f = (i + .5) / n
            e = np.arcsin(1 - f * (1 - np.sin(low)))
            a = i * 2.399963 + g.normal(0, .2)
            o = np.array([np.cos(a), 0, np.sin(a)])
            v = o * np.cos(e) * wide + np.array([0, np.sin(e), 0])
            x = unit(np.cross(o, [0, 1, 0])) * .40 * big
            foot = o * .10 * wide * f - [0, .06, 0]
            face = unit(v + [0, .35, 0])
            k.add(foot, x, v * g.uniform(.86, 1.06), box, face=np.stack([face] * 4), col=(.30, 0, 0, 1), top=(1, .5, 1, 1))
        out.append(k.got())
    return out


def tuft(boxes, wide, tall, cards=2, low=.42):
    k = Cards()
    for i in range(cards):
        a = np.pi * i / cards + .4
        k.add((0, -.05, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
    return k.got()


def runners(seed, box, many=5):
    """the vines of a bitter apple, flat on the sand, and where its fruit lies"""
    g = np.random.default_rng(seed)
    k = Cards()
    fruit = []
    for i in range(many):
        a = 2 * np.pi * i / many + g.normal(0, .25)
        o = np.array([np.cos(a), 0, np.sin(a)])
        x = np.array([-np.sin(a), 0, np.cos(a)])
        long = g.uniform(.8, 1.35)
        k.add((0, .015 + .008 * i, 0), x * .36, o * long + [0, .03, 0], box, face=(0, 1, 0), col=(.9, 0, 0, 1), top=(1, 0, 0, 1))
        for _ in range(int(g.integers(0, 3))):
            fruit.append(np.append((o * long * g.uniform(.45, .95) + x * g.uniform(-.25, .25))[[0, 2]], g.uniform(.75, 1.15)))
    return k.got(), np.array(fruit).reshape(-1, 3)


def ball(r=1., n=2, bump=0., seed=1):
    """a round fruit"""
    t = (1 + 5 ** .5) / 2
    v = unit(np.array([[-1, t, 0], [1, t, 0], [-1, -t, 0], [1, -t, 0], [0, -1, t], [0, 1, t], [0, -1, -t], [0, 1, -t], [t, 0, -1], [t, 0, 1], [-t, 0, -1], [-t, 0, 1]], float))
    f = np.array([[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11], [1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8], [3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9], [4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1]])
    for _ in range(n - 1):
        k, new, v = {}, [], list(v)

        def mid(a, b):
            e = (min(a, b), max(a, b))
            if e not in k:
                k[e] = len(v)
                v.append(unit(v[a] + v[b]))
            return k[e]
        for a, b, c in f:
            x, y, z = mid(a, b), mid(b, c), mid(c, a)
            new += [[a, x, z], [b, y, x], [c, z, y], [x, y, z]]
        f, v = np.array(new), np.array(v)
    n_ = v.copy()
    return v * r * (1 + bump * noise(v, .8, seed, 2)[:, None]), n_, f

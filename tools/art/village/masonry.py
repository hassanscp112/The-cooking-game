"""Stone and timber as the two bridges are built from it: blocks in courses, arches of wedges, hewn timbers with broken edges."""
import numpy as np

from kit import tube, unit
from shapes import ONE, PLAIN, beam_box, quad, sheet

up3 = lambda x, y, z: np.array([x, y, z], float)
PLANKS = (43, 72, 101, 130, 158, 187, 216)                          # dots from the left edge of the tile 'wood' where a joint is
shade = lambda f: ONE * [f, 1, 1, 1]


def few(n, k=4):
    """how many of something: seen from far away only every k-th, each so much broader"""
    return max(1, int(n) // k) if PLAIN[0] else int(n)


def dim():
    """how bright the face behind the single stones is: in their joints it is dark, from far away it is all one sees"""
    return shade(.84 if PLAIN[0] else .44)


def hewn(s, a, b, wide, high=None, edge=.04, c=ONE, long=0., ends=False):
    """a timber from a to b whose four edges are broken with the axe. ends: whether one sees its cut faces. long: so much longer at both ends, for bent rows of them"""
    a, b, high = np.asarray(a, float), np.asarray(b, float), high or wide
    d = unit(b - a)
    a, b = a - d * long, b + d * long
    if PLAIN[0]:
        beam_box(s, (a + b) / 2, d, *_frame(d), [np.linalg.norm(b - a), high, wide], c)
        return
    u, v = _frame(d)
    h, w, e = high / 2, wide / 2, edge
    ring = [(h, -w + e), (h, w - e), (h - e, w), (-h + e, w), (-h, w - e), (-h, -w + e), (-h + e, -w), (h - e, -w)]
    P = np.array([[q + u * y + v * z for q in (a, b)] for y, z in ring])
    L = np.linalg.norm(b - a) / 2.
    off = (a[0] * 3.1 + a[2]) % 1., (a[1] * 1.7 + a[2] * .7) % 1.
    x = 0.
    for i in range(8):
        j = (i + 1) % 8
        wd = np.linalg.norm(P[j, 0] - P[i, 0]) / 2.
        f = c * [1.12 if i % 2 else 1., 1, 1, 1]
        quad(s, [P[i, 0], P[j, 0], P[j, 1], P[i, 1]], np.array([[x, 0], [x + wd, 0], [x + wd, L], [x, L]]) + off, f, (P[i, 0] + P[j, 0]) / 2 - a)
        x += wd
    for k, q in ((0, a), (1, b)) if ends else ():
        for i in range(8):
            t = np.array([q, P[i, k], P[(i + 1) % 8, k]])
            if np.cross(t[1] - t[0], t[2] - t[0]) @ (d * (2 * k - 1)) < 0:
                t = t[::-1]
            s.tris([t], [[[.5, .5], [.5 + .1, .5], [.5, .6]]], [np.tile(c * [.8, 1, 1, 1], (3, 1))])


def _frame(d):
    up = np.array([0., 1, 0]) if abs(d[1]) < .9 else np.array([1., 0, 0])
    side = unit(np.cross(d, up))
    return np.cross(side, d), side


def block(s, m, x, y, n, long, high, out, c, uv, bevel=.013, sides=(0, 1, 2, 3)):
    """the face of one stone in a wall: m its middle on the wall, x along, y up, n out of it. sides: which of its broken edges are made"""
    a = [m + x * long / 2 * i + y * high / 2 * j for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    b = [m + x * (long / 2 - bevel) * i + y * (high / 2 - bevel) * j + n * out for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    t = np.array([[0, 0], [long / 2, 0], [long / 2, -high / 2], [0, -high / 2]]) + uv
    quad(s, b, t, c, n)
    if PLAIN[0]:
        return
    for i in sides:
        f = (.62, .84, 1.08, .84)[i]
        j = (i + 1) % 4
        quad(s, [a[i], a[j], b[j], b[i]], [t[i], t[j], t[j] + .02, t[i] + .02], c * [f, 1, 1, 1], (a[i] + a[j]) / 2 - m + n * .01)


def courses(p, place, n, x0, x1, low, top, free, seed, high=.28, stuff='cobble', sides=(0, 1, 2, 3)):
    """blocks in level beds. place(x): a point on the face at height 0. top(x): where they end. free(x, y): whether there is wall. sides: (0, 2) where nobody comes near"""
    if PLAIN[0]:                                                     # whoever calls this lays a plain face behind them
        return
    g = np.random.default_rng(seed)
    n = np.array(n, float)
    most = max(top(x) for x in np.linspace(x0, x1, 30))
    y, up = low, up3(0, 1, 0)
    while y < most - .05:
        h = high * (.80 + .42 * g.random())
        x = x0
        while x < x1 - .02:
            long = min(h * (1.0 + 1.5 * g.random()), x1 - x)
            if x1 - x - long < .16:
                long = x1 - x
            m, hh = x + long / 2, h
            t = top(m)
            if y + h > t - .14:
                hh = t - y
            if hh > .07 and free(m, y + hh / 2):
                f = 1 if long * hh > .03 else .9
                block(p[stuff], place(m) + [0, y + hh / 2, 0], unit(place(m + .1) - place(m - .1)), up, n, long - .014, hh - .014, .026 + .036 * g.random(), shade(f * (.70 + .30 * g.random())), g.random(2), sides=sides)
            x += long
        y += h


def arch(p, m, x, n, a, b, thick, deep, many, seed, stuff='stone', part=(0., 1.)):
    """a round of wedges. m: the middle between its feet, on the wall. n: out of the wall. a, b: half as wide and how high inside, deep: how far each goes into the wall"""
    g = np.random.default_rng(seed)
    x, n, up = np.array(x, float), np.array(n, float), up3(0, 1, 0)
    many = few(many, 2)
    an = np.linspace(np.pi, 0, many + 1)
    pt = lambda t, k: m + x * np.cos(t) * (a + k) + up * np.sin(t) * (b + k)
    for i in range(many):
        if not part[0] <= (i + .5) / many <= part[1]:
            continue
        t0, t1 = an[i] - .008, an[i + 1] + .008
        key = i == many // 2
        o, k = deep + .02 * g.random() + (.05 if key else 0), thick * (.94 + .16 * g.random()) + (.08 if key else 0)
        q = [pt(t0, 0), pt(t1, 0), pt(t1, k), pt(t0, k)]
        c, mid = shade(.74 + .28 * g.random()), sum(q) / 4
        u = g.random(2)
        L = np.linalg.norm(q[1] - q[0]) / 2
        quad(p[stuff], [w + n * o for w in q], np.array([[0, 0], [L, 0], [L, -k / 2], [0, -k / 2]]) + u, c, n)
        for e, f in (((0, 1), .6), ((1, 2), .8), ((2, 3), 1.05), ((3, 0), .8)):
            w0, w1 = q[e[0]], q[e[1]]
            quad(p[stuff], [w0, w1, w1 + n * o, w0 + n * o], np.array([[0, 0], [np.linalg.norm(w1 - w0) / 2, 0], [np.linalg.norm(w1 - w0) / 2, o / 2], [0, o / 2]]) + u, c * [f, 1, 1, 1], (w0 + w1) / 2 - mid)


def wall_line(p, line, low, top, thick, seed, stuff='cobble', cap='stone'):
    """a wall that follows a line of [x, z]: both faces, its end, and flat stones on it. low(q), top(t): heights, t from 0 to 1 along it"""
    from plan import curve
    c = curve(np.array(line, float), .1)
    S = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
    g = np.random.default_rng(seed)
    P = lambda x: np.array([np.interp(x, S, c[:, 0]), np.interp(x, S, c[:, 1])])
    def D(x):
        d = P(min(x + .15, S[-1])) - P(max(x - .15, 0))
        return d / np.linalg.norm(d)
    L = S[-1]
    for sg in (-1, 1):
        y0 = min(low(P(x)) for x in np.linspace(0, L, 6))
        x = 0.
        while x < L - .02:                                           # in stretches that are nearly straight
            x1 = min(x + 1.05, L)
            x1 = L if L - x1 < .4 else x1
            a, b = P(x), P(x1)
            d = (b - a) / np.linalg.norm(b - a)
            n = np.array([-d[1], d[0]]) * sg
            f = lambda t, a=a, d=d, n=n, x=x: up3(*(a + d * (t - x) + n * (thick / 2 - .05))[[0]], 0, (a + d * (t - x) + n * (thick / 2 - .05))[1])
            courses(p, f, (n[0], 0, n[1]), x, x + np.linalg.norm(b - a), y0, lambda t: top(t / L) - .05, lambda *_: True, seed * 7 + int(x * 10) + sg, .24, stuff)
            quad(p[stuff], [f(x) + [0, y0, 0], f(x1) + [0, y0, 0], f(x1) + [0, top(x1 / L) - .06, 0], f(x) + [0, top(x / L) - .06, 0]], [[0, 0], [.5, 0], [.5, .5], [0, .5]], dim(), up3(n[0], 0, n[1]))
            x = x1
    for x, sg in ((0, -1), (L, 1)):
        d = D(x) * sg
        side = up3(-d[1], 0, d[0])
        m_ = max(1, int((top(x / L) - low(P(x))) / (3. if PLAIN[0] else .26)))
        e_ = (top(x / L) - low(P(x))) / m_ if PLAIN[0] else .26
        for k in range(m_):
            yy = low(P(x)) + (k + .5) * e_
            block(p[stuff], up3(P(x)[0], yy, P(x)[1]) - up3(d[0], 0, d[1]) * .03, side, up3(0, 1, 0), up3(d[0], 0, d[1]), thick - .05, e_ - .01, .05, shade(.7 + .3 * g.random()), g.random(2))
    e = [-.05]                                                       # the flat stones on it: they end with it
    while e[-1] < L + .05:
        e.append(e[-1] + (.42 + .26 * g.random()) * (3 if PLAIN[0] else 1))
        if L + .05 - e[-1] < .30:
            e[-1] = L + .05
    for a, b in zip(e[:-1], e[1:]):
        m = np.clip((a + b) / 2, 0, L)
        d, q = D(m), P(m)
        q = q + D(m) * ((a + b) / 2 - m)
        d3 = unit(up3(d[0], (top(min(m / L + .05, 1)) - top(max(m / L - .05, 0))) / (.1 * L), d[1]))
        z = up3(-d[1], 0, d[0])
        ashlar(p[cap], up3(q[0], top(m / L) + .02, q[1]), (d3, np.cross(z, d3), z), [b - a - .012, .13, thick + .12 + .03 * g.normal()], shade(.76 + .24 * g.random()), .022)
    for x in np.arange(0, L - .1, 1.2):
        x1 = min(x + 1.2, L)
        a, b = P(x), P(x1)
        p.stops.append([up3(a[0], top(x / L) - thick / 2 + .06, a[1]), up3(b[0], top(x1 / L) - thick / 2 + .06, b[1]), thick / 2])


def plank(g):
    """where in the tile 'wood' one of its planks begins"""
    return (PLANKS[int(g.integers(len(PLANKS)))] + 2.5) / 256


def board(s, m, long_, wide_, size, c=ONE, seed=0, back=True, ends=True, out=None):
    """one plank. size: how long, how wide, how thick. Its picture is one single plank of the tile 'wood', which has eight of them side by side, so no joint runs across it.
    back, ends: whether one ever sees its underside, its cut ends. out: the side its face looks to, when it stands"""
    g = np.random.default_rng(int(seed) % (1 << 31))
    m, d, w = np.asarray(m, float), unit(long_), unit(wide_)
    n = np.cross(w, d)
    n = n if (n[1] > -1e-6 if out is None else n @ np.asarray(out, float) > 0) else -n
    L, B, T = np.asarray(size, float) / 2
    u0, v0 = plank(g), g.random()
    P = lambda i, j, k: m + d * L * i + w * B * j + n * T * k
    u = [u0, u0 + min(.09, B)]
    for k in (1, -1) if back else (1,):
        quad(s, [P(-1, -1, k), P(1, -1, k), P(1, 1, k), P(-1, 1, k)], [[u[0], v0], [u[0], v0 - L], [u[1], v0 - L], [u[1], v0]], c, n * k)
    if PLAIN[0]:
        return
    for j in (-1, 1):
        quad(s, [P(-1, j, -1), P(1, j, -1), P(1, j, 1), P(-1, j, 1)], [[u[0], v0], [u[0], v0 - L], [u[0] + .02, v0 - L], [u[0] + .02, v0]], c * [.86, 1, 1, 1], w * j)
    for i in (-1, 1) if ends else ():
        quad(s, [P(i, -1, -1), P(i, 1, -1), P(i, 1, 1), P(i, -1, 1)], [[u[0], v0], [u[1], v0], [u[1], v0 + .02], [u[0], v0 + .02]], c * [.8, 1, 1, 1], d * i)


def ashlar(s, m, axes, size, c=ONE, edge=.02, below=True):
    """a stone that was cut square: its edges are broken. axes: along, up, across. below: whether one ever sees its underside"""
    m, (x, y, z), (l, h, w) = np.asarray(m, float), [unit(a) for a in axes], np.asarray(size, float) / 2
    if PLAIN[0]:
        beam_box(s, m, x, y, z, size, c)
        return
    ax, hs = (x, y, z), (l, h, w)
    off = np.array([m[0] * 3.1 + m[1], m[2] * 1.7 + m[1] * .6]) % 1.
    e = min(edge, .3 * min(hs))
    for k in range(3):
        i, j = [q for q in range(3) if q != k]
        for sg in (-1, 1):
            if k == 1 and sg < 0 and not below:
                continue
            P = [m + ax[k] * hs[k] * sg + ax[i] * (hs[i] - e) * a + ax[j] * (hs[j] - e) * b for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
            quad(s, P, np.array([[a * hs[i], b * hs[j]] for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]) / 2 + off, c * [.62 if k == 1 and sg < 0 else 1., 1, 1, 1], ax[k] * sg)
        for a in (-1, 1):                                            # the four long edges that run along this axis
            for b in (-1, 1):
                if not below and (i == 1 and a < 0 or j == 1 and b < 0):
                    continue
                q0, q1 = ax[i] * hs[i] * a + ax[j] * (hs[j] - e) * b, ax[i] * (hs[i] - e) * a + ax[j] * hs[j] * b
                t = ax[k] * (hs[k] - e)
                L = hs[k]
                quad(s, [m + q0 - t, m + q1 - t, m + q1 + t, m + q0 + t], np.array([[0, 0], [.02, 0], [.02, L], [0, L]]) + off, c * [1.14, 1, 1, 1], ax[i] * a + ax[j] * b)
    for a in (-1, 1):
        for b in (-1, 1) if below else (1,):
            for d in (-1, 1):
                t = np.array([m + x * l * a + y * (h - e) * b + z * (w - e) * d, m + x * (l - e) * a + y * h * b + z * (w - e) * d, m + x * (l - e) * a + y * (h - e) * b + z * w * d])
                t = t if np.cross(t[1] - t[0], t[2] - t[0]) @ (x * a + y * b + z * d) > 0 else t[::-1]
                s.tris([t], [np.array([[0, 0], [.01, 0], [.01, .01]]) + off], [np.tile(c * [1.1, 1, 1, 1], (3, 1))])


def bent(s, P, side, wide, high, edge=.04, c=ONE, ends=None):
    """one timber that is bent: its corners go on from stretch to stretch, so nothing shows where it turns. P: its middle line, which lies in one plane. side: across that plane.
    ends: a Shape for its two cut faces"""
    P, side = np.asarray(P, float), unit(side)
    d = np.gradient(P, axis=0)
    d = d / np.linalg.norm(d, axis=1, keepdims=True)
    n = np.cross(side, d)
    k = np.ones(len(P))                                              # in a bend the timber keeps its thickness
    for i in range(1, len(P) - 1):
        a, b = unit(P[i] - P[i - 1]), unit(P[i + 1] - P[i])
        k[i] = 1 / max(np.sqrt((1 + a @ b) / 2), .5)
    h, w, e = high / 2, wide / 2, 0. if PLAIN[0] else edge
    ring = [(h, -w + e), (h, w - e), (h - e, w), (-h + e, w), (-h, w - e), (-h, -w + e), (-h + e, -w), (h - e, -w)] if e else [(h, -w), (h, w), (-h, w), (-h, -w)]
    R = np.array([[q + m * f * y + side * z for y, z in ring] for q, m, f in zip(P, n, k)])
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]) / 2.
    off, x, m = np.array([P[0] @ [3.1, .7, 1.3], P[0] @ [1.7, .4, .9]]) % 1., 0., len(ring)
    for i in range(m):
        j = (i + 1) % m
        wd = np.linalg.norm(R[0, j] - R[0, i]) / 2.
        f = c * [1.12 if i % 2 and e else 1., 1, 1, 1]
        for q in range(len(P) - 1):
            quad(s, [R[q, i], R[q, j], R[q + 1, j], R[q + 1, i]], np.array([[x, L[q]], [x + wd, L[q]], [x + wd, L[q + 1]], [x, L[q + 1]]]) + off, f, (R[q, i] + R[q, j]) / 2 - P[q])
        x += wd
    for q, sg in ((0, -1), (-1, 1)) if ends is not None else ():
        for i in range(m):
            t = np.array([P[q], R[q, i], R[q, (i + 1) % m]])
            uv = np.array([[.5, .5]] + [[.5 + .46 * ring[u][0] / h, .5 + .46 * ring[u][1] / w] for u in (i, (i + 1) % m)])
            if np.cross(t[1] - t[0], t[2] - t[0]) @ (d[q] * sg) < 0:
                t, uv = t[::-1], uv[::-1]
            ends.tris([t], [uv], [np.tile(shade(.9), (3, 1))])


even = lambda q, t, k: np.tile(ONE, (len(q), 1))


def pole(p, a, b, r, seed=0, stuff='bark', c=1., sides=10):
    """a round pole as it grew, a little crooked, sawn off at both ends"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    g = np.random.default_rng(seed)
    t = np.linspace(0, 1, 2 if PLAIN[0] else 4)[:, None]
    m = a + (b - a) * t + np.sin(np.pi * t) * g.normal(size=3) * [1, .2, 1] * .010 * np.linalg.norm(b - a)
    tube(p[stuff], m, r * (1 - .14 * t[:, 0]), 4 if PLAIN[0] else sides, 2., lambda q, t, k: np.tile(shade(c), (len(q), 1)), .03, seed, ends=None if PLAIN[0] else p['end'])


def cord(p, P, r=.020, c=.80, sides=8):
    """a rope of hemp through the points P"""
    P = np.asarray(P, float)
    tube(p['straw'], P, np.full(len(P), r), 3 if PLAIN[0] else sides, 1., lambda q, t, k: np.tile(shade(c), (len(q), 1)), around=.12)


def lamp(p, m, size=1.):
    """a round lantern of iron and thin horn. It hangs from m by its ring; its small roof is shut from below too"""
    from craft import turned
    m, s = np.asarray(m, float), size
    p.lamps.append((m - [0, .24 * s, 0], size))
    n = 6 if PLAIN[0] else 12
    turned(p['iron'], m, [(.085 * s, -.115 * s), (.150 * s, -.120 * s), (.153 * s, -.108 * s), (.110 * s, -.070 * s), (.050 * s, -.040 * s), (.022 * s, -.030 * s), (.018 * s, .0)], n, 0., True)
    turned(p['glow'], m, [(.096 * s, -.350 * s), (.106 * s, -.235 * s), (.098 * s, -.112 * s)], n, 0., False)
    if PLAIN[0]:
        return
    for k in range(6):                                               # iron ribs before the horn
        a = 2 * np.pi * (k + .5) / 6
        o = np.array([np.cos(a), 0, np.sin(a)])
        tube(p['iron'], [m + o * q * s + [0, y * s, 0] for q, y in ((.100, -.355), (.111, -.235), (.102, -.110))], [.008 * s] * 3, 5, 2., even)
    turned(p['iron'], m, [(.004, -.402 * s), (.085 * s, -.402 * s), (.122 * s, -.385 * s), (.124 * s, -.352 * s), (.090 * s, -.345 * s)], n, 0., False)
    a = np.linspace(0, 2 * np.pi, 11)
    tube(p['iron'], m + np.stack([np.cos(a) * .026 * s, .022 * s + np.sin(a) * .026 * s, 0 * a], 1), np.full(11, .006 * s), 5, 2., even)


def pail(p, m, r=.17, h=.27, seed=0, water=True):
    """a bucket of staves with two hoops, its handle fallen to one side"""
    from craft import lid, turned
    m = np.asarray(m, float)
    n = 7 if PLAIN[0] else 14
    turned(p['wood'], m, [(r * .80, 0), (r * .90, h * .5), (r, h), (r * .88, h), (r * .80, h * .45)], n, seed, False)
    if PLAIN[0]:
        return
    lid(p['wood'], m, r * .82, h * .46, n, seed, .4)
    for y in (.20, .74):
        q = r * (.80 + .20 * y)
        turned(p['iron'], m, [(q + .001, h * y - .016), (q + .010, h * y - .014), (q + .013, h * y + .014), (q + .004, h * y + .016)], n, seed, False)
    if water:
        lid(p['iron:blue'], m, r * .90, h * .78, n, seed)
    a = np.linspace(0, np.pi, 11)
    c, s_ = np.cos(seed), np.sin(seed)
    e = np.stack([np.cos(a) * (r + .008), h - .02 + .035 * np.sin(a), np.sin(a) * r * 1.06], 1)
    e = np.stack([e[:, 0] * c - e[:, 2] * s_, e[:, 1], e[:, 0] * s_ + e[:, 2] * c], 1)
    tube(p['iron'], m + e, np.full(11, .008), 6, 2., even)


def prism(s, poly, deep, M, c=ONE, edge=.015):
    """a flat thing cut out along poly ([x, y] in a round), its two faces deep apart, edges broken. M: where: 3 x 4, its columns x, y, across and the place"""
    q = np.asarray(poly, float)
    mid = q.mean(0)
    n = len(q)
    f = 1 - edge / np.linalg.norm(q - mid, axis=1, keepdims=True)
    at_ = lambda e, z: M[:, 0] * e[0] + M[:, 1] * e[1] + M[:, 2] * z + M[:, 3]
    inn, d = mid + (q - mid) * f, deep / 2
    for sg in (-1, 1):
        F = np.array([at_(e, sg * d) for e in inn])
        for i in range(1, n - 1):
            t, u = np.array([F[0], F[i], F[i + 1]]), np.array([inn[0], inn[i], inn[i + 1]]) / 2
            if np.cross(t[1] - t[0], t[2] - t[0]) @ (M[:, 2] * sg) < 0:
                t, u = t[::-1], u[::-1]
            s.tris([t], [u], [np.tile(c, (3, 1))])
        for i in range(n):
            j = (i + 1) % n
            o = M[:, 0] * ((q[i] + q[j]) / 2 - mid)[0] + M[:, 1] * ((q[i] + q[j]) / 2 - mid)[1]
            quad(s, [at_(inn[i], sg * d), at_(inn[j], sg * d), at_(q[j], sg * (d - edge)), at_(q[i], sg * (d - edge))], [inn[i] / 2, inn[j] / 2, q[j] / 2, q[i] / 2], c * [1.12, 1, 1, 1], unit(o) + M[:, 2] * sg)
    for i in range(n):
        j = (i + 1) % n
        o = M[:, 0] * ((q[i] + q[j]) / 2 - mid)[0] + M[:, 1] * ((q[i] + q[j]) / 2 - mid)[1]
        l = np.linalg.norm(q[j] - q[i]) / 2
        quad(s, [at_(q[i], -d + edge), at_(q[j], -d + edge), at_(q[j], d - edge), at_(q[i], d - edge)], [[0, 0], [l, 0], [l, d], [0, d]], c * [.9, 1, 1, 1], o)

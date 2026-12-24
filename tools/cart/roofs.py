"""Straw and wood on the same roof frame. Both keep the outline of the cloth canopy: hipped, 4.3 m long, a deep edge at the eave.
The phone cart uses the very same shapes, so nothing here is made twice."""
import math
import numpy as np
from cartlib import Part, RNG, v3, unit, lerp
from config import C, SLOPE

Z = v3(0, 0, 1)
OUT = [v3(0, -1, 0), v3(1, 0, 0), v3(0, 1, 0), v3(-1, 0, 0)]       # front, right, back, left
ALONG = [v3(1, 0, 0), v3(0, 1, 0), v3(-1, 0, 0), v3(0, -1, 0)]     # to the right for somebody who looks at that side
UNDER = -.010                                                       # the underside rests on the rafters


def raw(p, V, F, UV, mat, end=False, smooth=False, seed=.5, tone=.5):
    """The light part simplifies whatever goes through its own calls; these shapes are light already."""
    same = lambda a, b: np.abs(np.asarray(V[a]) - np.asarray(V[b])).max() < 1e-5
    cut = [[x for x in range(len(f)) if not same(f[x], f[x - 1])] for f in F]          # a side of no length is left out
    keep = [k for k in range(len(F)) if len(cut[k]) > 2]
    Part.add(p, V, [[F[k][x] for x in cut[k]] for k in keep], [[UV[k][x] for x in cut[k]] for k in keep], mat, [end[k] if isinstance(end, list) else end for k in keep], smooth, seed, tone)


def underside(p, pt, mat, rows):
    """What the cook sees overhead: boards that lap a little, or straw."""
    for face in range(4):
        L = (lambda t: lerp(C['ridge_x'], C['roof_x'], t)) if face in (0, 2) else (lambda t: t * C['roof_y'])
        ts = np.linspace(0, 1, rows + 1)
        for k in range(rows):
            lap = .007 if mat != 'thatch' else 0
            a, b = ts[k], ts[k + 1]
            hi, lo = [pt(face, s, a, UNDER) for s in (-1, 1)], [pt(face, s, b, UNDER + lap) for s in (-1, 1)]
            nx = [pt(face, s, b, UNDER) for s in (-1, 1)]
            V = [hi[0], hi[1], lo[1], lo[0]]
            wd = (b - a) * SLOPE
            al = [(-L(a), 0), (L(a), 0), (L(b), wd), (-L(b), wd)]
            if mat == 'thatch':
                al = [(y + a * SLOPE, x + 7 * face) for x, y in al]
            raw(p, V, [[0, 1, 2, 3]], [al], mat, seed=.31 if mat == 'thatch' else RNG.random(), tone=.25 if mat == 'thatch' else RNG.uniform(.2, .7))
            if lap:
                raw(p, [lo[0], lo[1], nx[1], nx[0]], [[0, 1, 2, 3]], [[(-L(b), 0), (L(b), 0), (L(b), lap), (-L(b), lap)]], mat, seed=.5, tone=.3)


# ------------------------------------------------------------------ straw
N0, N1 = 36, 18                                                     # points along a long and a short side, multiples of 3
COUNT = 2 * (N0 + N1) + 8


def ring(pt, t, d, dz, dt=None):
    """A closed line round the roof, seen from above against the clock. d outward, dz up; round at the four corners."""
    q, i = [], 0
    for f in range(4):
        n = N0 if f in (0, 2) else N1
        for k in range(n + 1):
            q.append(pt(f, -1 + 2 * k / n, t + (dt[i] if dt is not None else 0)) + OUT[f] * d + Z * dz)
            i += 1
        q.append(pt(f, 1, t + (dt[i] if dt is not None else 0)) + unit(OUT[f] + OUT[(f + 1) % 4]) * d + Z * dz)
        i += 1
    return q


SIDE, COARSE = [], []
for f_ in range(4):
    n_ = N0 if f_ in (0, 2) else N1
    COARSE += [len(SIDE) + k for k in range(0, n_ + 1, 3)]
    SIDE += [f_] * (n_ + 1) + [f_ + .5]


def thick(H):
    return .51 * H, .86 * H                                         # outward and up, for a layer H deep on this slope


def band(p, A, B, m0, m1, seed, tone, end=False, smooth=True, flip=False):
    """Fills between a coarse line A (every third point) and a ragged line B below it. m0, m1: metres along the straw."""
    V, F, UV = list(A) + list(B), [], []
    n = len(A)

    def uv(k, f):
        q, low = V[k % n + (n if k >= n else 0)], k >= n
        al = ALONG[int(f)] if f == int(f) else unit(ALONG[int(f)] + ALONG[(int(f) + 1) % 4])
        return ((float(np.dot(q, al)) + 9 * f, float(q[2])) if end else (m1 if low else m0, float(np.dot(q, al)) + 9 * f))
    for c, i0 in enumerate(COARSE):
        i1 = COARSE[(c + 1) % len(COARSE)]
        run = [i0]
        while run[-1] != i1:
            run.append((run[-1] + 1) % n)
        m = len(run) // 2
        f = SIDE[run[1]] if len(run) > 2 else SIDE[i0]
        tri = [(i0, n + run[j], n + run[j + 1]) for j in range(m)] + [(i0, n + run[m], i1)] + [(i1, n + run[j], n + run[j + 1]) for j in range(m, len(run) - 1)]
        for t in tri:
            t = t[::-1] if flip else t
            F.append(list(t))
            UV.append([uv(k, f) for k in t])
    raw(p, V, F, UV, 'thatch', end, smooth, seed, tone)


def tuft(p, at, d, out, w, L, seed, tone):
    """A handful of straws that has slipped: a small three-sided spike."""
    d, out = unit(d), unit(out)
    s = unit(np.cross(d, out))
    at = at - out * w * .30                                         # its open end stays inside the straw
    V = [at - s * w / 2, at + s * w / 2, at + out * w * .30, at + d * L + s * w * RNG.uniform(-.35, .35) + out * L * .10]
    back = at - d * w * .8
    g = [(0, -w / 2), (0, w / 2), (0, 0), (L, 0)]
    F = [[0, 2, 3], [2, 1, 3], [1, 0, 3]]
    n = np.cross(V[2] - V[0], V[3] - V[0])
    if np.dot(n, out) < 0:
        F = [f[::-1] for f in F]
    raw(p, V, F, [[g[k] for k in f] for f in F], 'thatch', seed=seed, tone=tone)


def straw(new, pt):
    """Four courses of thatch, each ending in a ragged step, a wrapped ridge with hazel rods, and a deep cut edge that sheds loose straw."""
    c = new('Canopy_Top', (0, 0, C['eave_z']))
    jag = lambda s: np.array([RNG.uniform(-1, 1) * s + (s * 1.2 if RNG.random() < .18 else 0) for i in range(COUNT)])
    # upper end, lower end, depth above, depth at the step, height of the step
    rows = [(0, .245, .150, .172, .095), (.20, .50, .085, .145, .060), (.45, .755, .085, .145, .060), (.70, 1.025, .085, .150, None)]
    underside(c, pt, 'thatch', 5)
    top = None
    for k, (t0, t1, h0, h1, step) in enumerate(rows):
        j = jag(.017)
        seed, tone = .11 + .23 * k, [.62, .50, .56, .46][k]
        low = ring(pt, t1, *thick(h1), j)
        if k == 0:                                                  # the straw bends over the ridge
            ln, sh = ring(pt, 0, 0, .196), ring(pt, 0, .085, .160)
            band(c, ln, sh, -.09, 0, seed, tone)
            band(c, sh, low, 0, t1 * SLOPE, seed, tone)
        else:
            band(c, ring(pt, t0, *thick(h0)), low, t0 * SLOPE, t1 * SLOPE, seed, tone)
        if step:                                                    # cut ends of the course
            foot = ring(pt, t1 - .022, *thick(h1 - step))
            band(c, foot, low, 0, 0, seed, tone, True, False, True)
        else:
            foot = [q + Z * RNG.uniform(-.022, .022) for q in ring(pt, 1.0, .066, -.135)]
            V, n = low + foot, len(low)
            F, UV = [], []
            for i in range(n):
                i2 = (i + 1) % n
                f = SIDE[i] if SIDE[i] != int(SIDE[i]) else SIDE[i2]
                al = ALONG[int(f)] if f == int(f) else unit(ALONG[int(f)] + ALONG[(int(f) + 1) % 4])
                for t in ((i, n + i, n + i2), (i, n + i2, i2)):
                    F.append(list(t))
                    UV.append([(float(V[x] @ al) + 9 * f, float(V[x][2])) for x in t])
            raw(c, V, F, UV, 'thatch', True, True, seed, tone)
            inner = ring(pt, 1.0, .004, -.095)
            band(c, inner, foot, 0, .08, seed, .2, True, False, True)
            up = ring(pt, 1.0, -.030, .012)                         # ends above the underside, so nothing shines through
            W = [inner[i] for i in COARSE] + [up[i] for i in COARSE]
            m = len(COARSE)
            raw(c, W, [[i, (i + 1) % m, m + (i + 1) % m, m + i][::-1] for i in range(m)], [[(0, 0), (0, .1), (.1, .1), (.1, 0)]] * m, 'thatch', seed=seed, tone=.2)
    # loose handfuls at the eave and over the steps
    run = [(f, L) for f, L in ((0, 2 * C['roof_x']), (1, 2 * C['roof_y']), (2, 2 * C['roof_x']), (3, 2 * C['roof_y']))]
    for f, L in run:
        n = round(L / .125)
        for i in range(n):
            a = -1 + 2 * (i + .5 + RNG.uniform(-.3, .3)) / n
            at = pt(f, a, 1.0) + OUT[f] * .062 + Z * RNG.uniform(-.118, -.085)
            tuft(c, at, Z * -1 + OUT[f] * RNG.uniform(0, .30) + ALONG[f] * RNG.uniform(-.25, .25), OUT[f], RNG.uniform(.080, .150), RNG.uniform(.07, .15), .8, RNG.uniform(.35, .8))
        for t, H in ((.245, .150), (.50, .122), (.755, .122)):
            ll = L / 2 if f in (1, 3) else None
            half = t * C['roof_y'] if f in (1, 3) else lerp(C['ridge_x'], C['roof_x'], t)
            n = max(1, round(2 * half / .62))
            for i in range(n):
                a = -1 + 2 * (i + .5 + RNG.uniform(-.38, .38)) / n
                d, dz = thick(H)
                up_ = unit(OUT[f] * .51 + Z * .86)
                dn = unit(pt(f, a, t) - pt(f, a, t - .1))
                tuft(c, pt(f, a, t - .012) + OUT[f] * d + Z * dz, dn + ALONG[f] * RNG.uniform(-.35, .35), up_, RNG.uniform(.05, .09), RNG.uniform(.07, .13), .8, RNG.uniform(.45, .9))
    # hazel rods pin the ridge down: two that run round it and crossed ones between
    r = new('Canopy_Rods', (0, 0, C['ridge_z']))
    d, dz = thick(.176)

    def on(f, a, t):
        k = min(1, .85 + .15 * t / .2)
        return pt(f, a, t) + OUT[f] * d * k + Z * (dz + .004)
    loops = (.062, .196)
    P5 = [(.0115 * math.cos(q), .0115 * math.sin(q)) for q in np.linspace(0, 2 * math.pi, 6)[:-1]]
    for t in loops:
        path = []
        for f in range(4):
            path += [on(f, -1, t), on(f, 1, t), pt(f, 1, t) + unit(OUT[f] + OUT[(f + 1) % 4]) * d + Z * (dz + .004)]
        Part.sweep(r, path, P5, Z, 'rod', closed=True, cap=0, smooth=True, tone=.5)
    for f in (0, 2):
        half = lerp(C['ridge_x'], C['roof_x'], .13)
        n = 8
        for i in range(n):
            a0, a1 = -1 + 2 * (i + .06) / n, -1 + 2 * (i + .94) / n
            for x, (p0, p1) in enumerate(((a0, a1), (a1, a0))):
                lift = unit(OUT[f] * .51 + Z * .86) * (.006 + .012 * x)
                Part.sweep(r, [on(f, p0, loops[0] - .012) + lift, on(f, p1, loops[1] + .012) + lift], [(.0095, 0), (0, .0095), (-.0095, 0), (0, -.0095)], Z, 'rod', cap=0, tone=RNG.uniform(.3, .8))
    for f in (1, 3):
        for x, s in enumerate((-1, 1)):
            lift = unit(OUT[f] * .51 + Z * .86) * (.006 + .012 * x)
            Part.sweep(r, [on(f, -s * .8, loops[0] - .012) + lift, on(f, s * .8, loops[1] + .012) + lift], [(.0095, 0), (0, .0095), (-.0095, 0), (0, -.0095)], Z, 'rod', cap=0, tone=RNG.uniform(.3, .8))
    # laths under the straw, on top of the rafters
    for f in range(4):
        for t in (.16, .37, .58, .79):
            e = .985
            a, b = pt(f, -e, t, UNDER + .001), pt(f, e, t, UNDER + .001)
            if np.linalg.norm(b - a) > .25:
                r.board(a, b, .034, .016, pt(f, 0, t, 1) - pt(f, 0, t), 'dark', .003, tone=RNG.uniform(.3, .7))
    return .165


# ------------------------------------------------------------------ dark wood
def clip(poly, side, x0, m0, x1, m1):
    """Cuts an outline along the line of the hip."""
    keep = lambda q: side * ((x1 - x0) * (q[1] - m0) - (m1 - m0) * (q[0] - x0)) >= -1e-9
    out = []
    for i, q in enumerate(poly):
        z = poly[i - 1]
        if keep(q) != keep(z):
            f = lambda w: (x1 - x0) * (w[1] - m0) - (m1 - m0) * (w[0] - x0)
            s = f(z) / (f(z) - f(q))
            out.append((z[0] + (q[0] - z[0]) * s, z[1] + (q[1] - z[1]) * s))
        if keep(q):
            out.append(q)
    return out


def wood(new, pt):
    """Split boards in five rows, no two the same width, capped at the hips and the ridge; a row of rounded boards hangs at the eave."""
    c = new('Canopy_Top', (0, 0, C['eave_z']))
    rx, ry, ex = C['roof_x'], C['roof_y'], C['ridge_x']
    underside(c, pt, 'dark', 7)
    ends = np.linspace(.0, 1.045, 6)[1:]
    E = ends[0] * SLOPE                                             # what stays visible of a board
    for f in range(4):
        L = (lambda t: lerp(ex, rx, t)) if f in (0, 2) else (lambda t: t * ry)
        for k, te in enumerate(ends):
            mb = te * SLOPE
            half = L(te)
            x, last = -half - RNG.uniform(0, .10), 0
            while x < half - .02:
                w = RNG.uniform(.16, .27)
                if half - (x + w) < .07:
                    w = half - x + .01
                m1 = mb + RNG.uniform(-.026, .020)
                m0 = max(.0, mb - E * 1.32)
                skew = RNG.uniform(-.004, .004)
                poly = [(x, m0), (x, m1 - skew), (x + w, m1 + skew), (x + w, m0)]
                far = 1.3
                for s in (-1, 1):
                    poly = clip(poly, s, s * L(0), 0, s * L(far), far * SLOPE)
                step = RNG.choice([q for q in (0, .006, .012) if q != last])
                last = step
                x += w
                if len(poly) < 3:
                    continue
                area = sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly))) / 2
                if abs(area) < .0015:
                    continue
                if area > 0:
                    poly = poly[::-1]
                n = len(poly)

                def at(q, drop=0):
                    t = q[1] / SLOPE
                    lift = .046 + step - .022 * (mb - q[1]) / E
                    return pt(f, min(1, max(-1, q[0] / max(L(t), 1e-6))), t, max(lift - drop, UNDER + .012))
                top, bot = [at(q) for q in poly], [at(q, .030 + step) for q in poly]
                g = [(q[1], q[0] - x) for q in poly]
                sd, tn = RNG.random(), RNG.random()
                order = list(range(n))
                nn = np.cross(top[1] - top[0], top[2] - top[0])
                if nn[2] < 0:
                    order = order[::-1]
                F, UV, cut = [order], [[g[i] for i in order]], [False]
                for a_, b_ in zip(order, order[1:] + order[:1]):
                    if abs(poly[a_][1] - m0) < 1e-6 and abs(poly[b_][1] - m0) < 1e-6:
                        continue                                    # the upper end lies under the next row
                    if abs(abs(poly[a_][0]) - L(poly[a_][1] / SLOPE)) < 1e-6 and abs(abs(poly[b_][0]) - L(poly[b_][1] / SLOPE)) < 1e-6:
                        continue                                    # cut along the hip, under its cap
                    butt = min(poly[a_][1], poly[b_][1]) > m1 - .03
                    W = float(math.dist(poly[a_], poly[b_]))
                    F.append([a_, n + a_, n + b_, b_])
                    UV.append([(0, 0), (0, .03), (W, .03), (W, 0)])
                    cut.append(butt)
                if k == len(ends) - 1:                              # the lowest row sticks out: it is seen from below
                    F.append([n + q for q in order[::-1]])
                    UV.append([g[q] for q in order[::-1]])
                    cut.append(False)
                raw(c, top + bot, F, UV, 'shake', cut, False, sd, tn)
    # caps
    hip = [(-.095, -.064), (0, -.012), (.095, -.064), (.095, -.024), (0, .018), (-.095, -.024)]
    for f, a in ((0, 1), (0, -1), (2, 1), (2, -1)):
        for q0, q1 in zip((0, .345, .69), (.365, .71, 1.055)):      # three lengths, the lower one tucked under the next
            path = [pt(f, a, q) + Z * (.070 + (.012 if q == q1 else 0) + (.006 if f else 0)) for q in np.linspace(q0, q1, 3)]
            Part.sweep(c, path, hip, Z, 'dark', cap=0, tone=RNG.uniform(.4, .8))
    rd = [(-.125, -.108), (0, -.034), (.125, -.108), (.125, -.062), (0, .020), (-.125, -.062)]
    Part.sweep(c, [(-ex - .075, 0, C['ridge_z'] + .084), (0, 0, C['ridge_z'] + .080), (ex + .075, 0, C['ridge_z'] + .084)], rd, Z, 'dark', cap=0, tone=.6)
    for s in (-1, 1):                                               # closes the ridge at its ends, and the corners under the caps
        c.prism([(-.115, -.10), (.115, -.10), (0, -.012)], .024, (s * (ex + .046), 0, C['ridge_z'] + .080), v3(0, s, 0), Z, 'dark', 0, tone=.4)
        for f in (0, 2):
            a, b = pt(f, s, .965) + Z * .014, pt(f, s, 1.045) + Z * .020
            c.board(a, b, .125, .066, Z, 'dark', 0, tone=.4)
    # hanging edge
    e = new('Canopy_Edge', (0, 0, C['eave_z']))
    drop, z0 = C['valance'], C['eave_z']
    for f in range(4):
        half = (rx + .024) if f in (0, 2) else (ry + .005)
        base = OUT[f] * ((ry if f in (0, 2) else rx) + .014) + Z * z0
        n = round(2 * half / .215)
        w = 2 * half / n
        for i in range(n):
            x = -half + (i + .5) * w
            h = drop + RNG.uniform(-.012, .012)
            hw = w / 2
            poly = [(-hw, 0), (-hw, -h + .075), (-hw * .55, -h + .012), (0, -h), (hw * .55, -h + .012), (hw, -h + .075), (hw, 0)]
            o = base + ALONG[f] * x + OUT[f] * (.004 * (i % 2)) - Z * .006
            fr = [o + ALONG[f] * q[0] + Z * q[1] + OUT[f] * .009 for q in poly]
            bk = [q - OUT[f] * .018 for q in fr]
            g, m, sd, tn = [(q[1], q[0]) for q in poly], len(poly), RNG.random(), RNG.uniform(.2, .8)
            F, UV, cut = [list(range(m)), list(range(m, 2 * m))[::-1]], [g, g[::-1]], [False, False]
            for q in range(m - 1):
                wd = float(math.dist(poly[q], poly[q + 1]))
                F.append([q, m + q, m + q + 1, q + 1])
                UV.append([(0, 0), (0, .018), (wd, .018), (wd, 0)])
                cut.append(0 < q < m - 2)
            raw(e, fr + bk, F, UV, 'ochre', cut, False, sd, tn)
        hb = half + (.026 if f in (0, 2) else 0)
        e.board(base + OUT[f] * .026 - Z * .040 - ALONG[f] * hb, base + OUT[f] * .026 - Z * .040 + ALONG[f] * hb, .070, .026, OUT[f], 'dark', .005, tone=.6)
        for i in range(0, n, 2):
            for s in (-1, 1):
                e.nail(base + ALONG[f] * (-half + (i + .5) * w + s * .05) + OUT[f] * .039 - Z * .040, OUT[f], .009)
    return .072

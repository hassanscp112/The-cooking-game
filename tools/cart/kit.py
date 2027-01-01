"""The cook's kit: every piece is its own object, sits on a named slot, and can
be hidden, moved or swapped without touching the cart."""
import math
import numpy as np
from mathutils import noise, Vector
from cartlib import Part, RNG, v3, unit, lerp, rect, ngon
from config import C

X, Y, Z = v3(1, 0, 0), v3(0, 1, 0), v3(0, 0, 1)
parts = []
slots = {}
BAIL = -.177        # how far the big pot's handle has swung down until it rests on the belly
LOAVES = [(-.098, .0, .0485, .2, 1.0), (.098, .004, .0485, 1.3, .96), (-.004, .090, .1205, 2.2, 1.02), (.004, -.097, .1150, .7, .95)]   # two in the basket, two on top
SEG = 28            # sides of the stove holes and the soup; the phone cart uses fewer


def new(name, pivot):
    p = Part(name, pivot, 'Kit')
    parts.append(p)
    return p


def blob(p, at, size, mat, nu=10, nv=7, rough=.08, seed=0.0, smooth=True, flat=0.0, tone=.5, rot=0.0, freq=1.6):
    """Hand-shaped lump: a ball pushed about by noise, base flattened by `flat`."""
    at = np.asarray(at, float)
    sx, sy, sz = size
    V, F, UV = [], [], []
    ca, sa = math.cos(rot), math.sin(rot)
    def pt(i, j):
        th = math.pi * j / nv
        ph = 2 * math.pi * i / nu
        d = v3(math.sin(th) * math.cos(ph), math.sin(th) * math.sin(ph), -math.cos(th))
        k = 1 + rough * noise.noise(Vector(d * freq) + Vector((seed * 7.1, seed * 3.3, seed)))
        q = d * k
        q[2] = max(q[2], -1 + flat)
        q = q * v3(sx, sy, sz)
        return v3(q[0] * ca - q[1] * sa, q[0] * sa + q[1] * ca, q[2]), d
    V.append(at + pt(0, 0)[0])
    for j in range(1, nv):
        for i in range(nu):
            V.append(at + pt(i, j)[0])
    V.append(at + pt(0, nv)[0])
    def uv(i, j):
        q, d = pt(i, j)
        r = j / nv
        return (float(q[0]), float(q[1])) if True else (i / nu, r)
    idx = lambda i, j: 0 if j == 0 else (len(V) - 1 if j == nv else 1 + (j - 1) * nu + i % nu)
    for j in range(nv):
        for i in range(nu):
            q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            ids = [idx(*k) for k in q]
            keep = [k for k in range(4) if ids[k] != ids[(k + 1) % 4]]
            if len(keep) < 3:
                continue
            F.append([ids[k] for k in keep])
            UV.append([uv(*q[k]) for k in keep])
    p.add(V, F, UV, mat, None, smooth, (seed * .37) % 1, tone)


def hook(p, at, drop=.09, r=.0035, mat='iron', d=X):
    """S-hook hanging from a bar at `at`; returns the point things hang from."""
    at = np.asarray(at, float)
    path = [at + d * (.017 * math.cos(a)) + Z * (.017 * math.sin(a) + .0) for a in np.linspace(-.3, math.pi, 7)]
    low = at - Z * drop
    path += [low + d * -.012 + Z * .018]
    path += [low + d * (-.012 * math.cos(a)) - Z * (.012 * math.sin(a)) for a in np.linspace(0.2, math.pi * .95, 5)]
    p.sweep(path, ngon(r, 5), np.cross(d, Z), mat, smooth=True, cap=.001)
    return low - Z * .012


# ----------------------------------------------------------------- stove
def stove(cx, h):
    s = new('Stove', (cx, 0, h))
    hx, hy = .400, .490
    zt = h + .128
    # hidden clay tub that hangs in the bay
    s.board((cx, 0, h - .16), (cx, 0, h - .004), hx * 2 - .02, .74, Y, 'clay', .01)
    # iron plate that fills the bay and keeps the heat off the wood
    s.board((cx - .4385, 0, h - .001), (cx + .4385, 0, h - .001), 1.057, .010, Z, 'iron', .002)
    for qx in (-1, 1):
        for qy in (-1, 0, 1):
            s.nail((cx + qx * .422, qy * .505 if qy else .0, h + .004), Z, .008, .004, 6)
    # brick walls, two and a half courses, with a fire mouth front and back
    ch, gap = .056, .005
    for c in range(2):
        z = h + .008 + ch / 2 + c * (ch + gap)
        for sy in (-1, 1):
            xs = -hx + (.0 if c % 2 == 0 else -.085)
            while xs < hx - .01:
                a, b = max(xs, -hx), min(xs + .170, hx)
                xs += .176
                if b - a < .03:
                    continue
                if b > -.165 and a < .165:          # leave the fire mouth open
                    if a < -.165:
                        b = -.168
                    elif b > .165:
                        a = .168
                    else:
                        continue
                    if b - a < .03:
                        continue
                y = sy * (hy - .045 + RNG.uniform(-.003, .003))
                s.board((cx + a, y, z), (cx + b, y, z), .09, ch, Z, 'brick', .007, 1, .0012, tone=RNG.random())
        for sx in (-1, 1):
            ys = -hy + (.095 if c % 2 == 0 else .010)
            while ys < hy - .095:
                a, b = max(ys, -hy + .095), min(ys + .170, hy - .095)      # the corners belong to the front bricks
                ys += .176
                if b - a < .03:
                    continue
                x = cx + sx * (hx - .045 + RNG.uniform(-.003, .003))
                s.board((x, a, z), (x, b, z), .09, ch, Z, 'brick', .007, 1, .0012, tone=RNG.random())
        # mortar behind the bricks
    for sy in (-1, 1):
        for a, b in ((-hx + .006, -.172), (.172, hx - .006)):
            s.board((cx + a, sy * (hy - .047), h + .066), (cx + b, sy * (hy - .047), h + .066), .078, .122, Z, 'mortar', .002)
        s.board((cx - .21, sy * (hy - .040), zt - .010), (cx + .21, sy * (hy - .040), zt - .010), .050, .016, Z, 'iron', .003)   # lintel
        s.board((cx - .165, sy * (hy - .02), h + .010), (cx + .165, sy * (hy - .02), h + .010), .10, .012, Z, 'iron', .003)       # hearth lip
    for sx in (-1, 1):
        s.board((cx + sx * (hx - .047), -hy + .088, h + .066), (cx + sx * (hx - .047), hy - .088, h + .066), .078, .122, Z, 'mortar', .002)
    # inside glow bed and dark walls
    s.board((cx - hx + .08, 0, h + .012), (cx + hx - .08, 0, h + .012), hy * 2 - .16, .010, Z, 'soot', .001)

    # thick clay top with two pot holes
    holes = ((.205, .192, -.045, hy + .012), (-.265, .140, -hy - .012, -.045))
    z0, z1 = zt - .002, zt + .034
    ox = hx + .012
    for (cy, r, ya, yb) in holes:
        ang = [2 * math.pi * i / SEG for i in range(SEG)]
        for (px, py) in ((ox, ya - cy), (ox, yb - cy), (-ox, ya - cy), (-ox, yb - cy)):
            a = math.atan2(py, px) % (2 * math.pi)
            k = min(range(SEG), key=lambda i: abs((ang[i] - a + math.pi) % (2 * math.pi) - math.pi))
            ang[k] = a
        ang = sorted(ang)
        def edge(a):
            c, d = math.cos(a), math.sin(a)
            t = min((ox / abs(c)) if abs(c) > 1e-6 else 9, ((yb - cy) / d) if d > 1e-6 else 9, ((ya - cy) / d) if d < -1e-6 else 9)
            return v3(cx + c * t, cy + d * t, 0)
        n = len(ang)
        ins = lambda q: v3(cx + (q[0] - cx) * .986, cy + (q[1] - cy) * (1 if abs(q[1] + .045) < 1e-4 else .986), 0)
        O = [edge(a) for a in ang]
        rings = [[q + Z * z0 for q in O], [q + Z * (z1 - .008) for q in O], [ins(q) + Z * z1 for q in O],
                 [v3(cx + math.cos(a) * (r + .010), cy + math.sin(a) * (r + .010), z1 + .002) for a in ang],
                 [v3(cx + math.cos(a) * r, cy + math.sin(a) * r, z1 - .006) for a in ang],
                 [v3(cx + math.cos(a) * r, cy + math.sin(a) * r, z0) for a in ang]]
        V = [q for R in rings for q in R]
        F, UV = [], []
        for k in range(len(rings) - 1):
            for i in range(n):
                j = (i + 1) % n
                f = [k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i]
                F.append(f)
                UV.append([(V[q][0] + V[q][2], V[q][1] + V[q][2]) for q in f])
        s.add(V, F, UV, 'clay', None, False, .3 + cy)
        s.lathe([(r - .010, z1 - .010), (r + .020, z1 + .000), (r + .022, z1 + .006), (r + .002, z1 + .010), (r - .012, z1 + .004), (r - .012, z1 - .010)], 28, (cx, cy, 0), Z, 'iron', False)
    slots['Slot_Burner_Big'] = (cx, .205, zt + .042)
    slots['Slot_Burner_Small'] = (cx, -.265, zt + .042)

    f = new('Stove_Fire', (cx, 0, h + .02))
    for i in range(46):
        x, y = cx + RNG.uniform(-.27, .27), RNG.uniform(-.40, .40)
        r = RNG.uniform(.018, .036)
        RNG.uniform(0, .016)
        blob(f, (x, y, h + .017 + r * .42), (r, r * RNG.uniform(.7, 1.1), r * .8), 'ember' if RNG.random() < .72 else 'soot', 6, 4, .5, i * .73, False, tone=RNG.random())
    for i, (x, y0, y1, dx) in enumerate(((-.08, -.455, .10, .10), (.07, -.435, .02, -.12), (.08, .460, -.04, -.10), (-.06, .440, .05, .05))):
        s_ = np.sign(y0)
        f.lathe([(0, 0), (.022, 0), (.026, .01), (.024, .2), (.027, .36), (.022, .37), (0, .37)], 7, (cx + x, y0, h + .0425), (dx * 1.2, -s_, .035), 'bark', False, wob=.10)
    return zt + .042


def cauldron(cx, z):
    cy = .205
    base = z - .088
    p = new('Cauldron', (cx, cy, base))
    out = [(0, 0), (.070, .004), (.120, .020), (.160, .048), (.188, .082), (.2100, .120), (.2180, .155), (.2140, .190), (.2010, .222), (.1920, .240), (.1930, .252), (.2100, .270), (.2140, .282), (.2080, .289)]
    inn = [(.196, .284), (.182, .262), (.180, .244), (.189, .222), (.202, .190), (.206, .155), (.198, .122), (.176, .088), (.150, .058), (.112, .032), (.066, .017), (0, .014)]
    p.lathe(out + inn, 40, (cx, cy, base), Z, 'pot', True, seed=.2)
    for zz, r in ((.172, .2165), (.204, .2075)):
        p.lathe([(r - .004, zz - .006), (r + .0045, zz - .0035), (r + .0045, zz + .0035), (r - .006, zz + .006)], 40, (cx, cy, base), Z, 'pot', True, seed=.21)
    for sx in (-1, 1):
        p.ring((cx + sx * .222, cy, base + .238), Y, .021, .0062, 12, 6, 'pot')
    # bail handle folded down round the rim
    R = .243
    tilt = BAIL
    path = [v3(cx - .222 * math.cos(a), cy - R * math.sin(a) * math.cos(tilt), base + .2294 + R * math.sin(a) * math.sin(tilt)) for a in np.linspace(-.06, math.pi + .06, 23)]
    p.sweep(path, ngon(.0062, 6), Z, 'iron', smooth=True, cap=.001)
    for a in (.6, 2.7, 4.7):
        d = v3(math.cos(a), math.sin(a), 0)
        q = v3(cx, cy, base) + d * .105
        p.lathe([(.012, -.026), (.016, -.022), (.019, .030)], 7, q, Z, 'pot', True)
    # soup is its own object, so real liquid can replace it later
    s = new('Cauldron_Soup', (cx, cy, base + .236))
    zc = base + .236
    n, V, F, UV = SEG, [], [], []
    rr = (0, .045, .09, .135, .168, .186)
    def ht(x, y):
        return .0022 * math.sin(x * 38 + 1.0) * math.cos(y * 33) + .0015 * math.sin((x + y) * 70)
    V.append(v3(cx, cy, zc))
    for r in rr[1:]:
        for i in range(n):
            a = 2 * math.pi * i / n
            x, y = r * math.cos(a), r * math.sin(a)
            V.append(v3(cx + x, cy + y, zc + ht(x, y) + (.0022 if r > .18 else 0)))
    for k in range(len(rr) - 1):
        for i in range(n):
            j = (i + 1) % n
            if k == 0:
                f = [0, 1 + i, 1 + j]
            else:
                f = [1 + (k - 1) * n + i, 1 + k * n + i, 1 + k * n + j, 1 + (k - 1) * n + j]
            F.append(f)
            UV.append([(V[q][0] - cx, V[q][1] - cy) for q in f])
    s.add(V, F, UV, 'soup', None, True, .5)
    floating = []
    for i in range(24):
        a, r = RNG.uniform(0, 6.28), .165 * math.sqrt(RNG.random())
        q = v3(cx + r * math.cos(a), cy + r * math.sin(a), zc + .001)
        for k in range(60):                                # no two pieces swim in the same spot
            if all(np.linalg.norm(q - o) > .031 for o in floating):
                break
            a, r = a + 2.4, .165 * math.sqrt((k * .618 + .1) % 1)
            q = v3(cx + r * math.cos(a), cy + r * math.sin(a), zc + .001)
        floating.append(q)
        t = i % 4
        if t == 0:
            e = RNG.uniform(.010, .014)
            d = RNG.uniform(0, 3)
            s.board(q - v3(math.cos(d), math.sin(d), 0) * e, q + v3(math.cos(d), math.sin(d), .15) * e, e * 1.7, e * 1.3, Z, 'carrot', .003, tone=RNG.random())
        elif t == 1:
            blob(s, q, (.012, .010, .008), 'potato', 6, 4, .3, i * .9, True, tone=RNG.random())
        elif t == 2:
            s.lathe([(0, 0), (.013, .0), (.0145, .004), (.013, .007), (.0, .0065)], 9, q - Z * .002, (RNG.uniform(-.2, .2), RNG.uniform(-.2, .2), 1), 'leek', True)
        else:
            d = RNG.uniform(0, 6)
            leaf(s, q + Z * .003, v3(math.cos(d), math.sin(d), .1), Z, .020, .009, 'herb')
    # ladle rests in the pot, bowl under the soup, the shaft leaning on the rim. Its point of origin is the middle of the cup
    d = unit(v3(-.42, .52, .92))
    c = v3(cx, cy, base + .212) + unit(v3(d[0], d[1], 0)) * .0640
    l = new('Ladle', (c[0], c[1], base + .20))
    ladle(l, c, d, .44)


def ladle(l, c, d, L, mat='tool'):
    """Drawn for a hand in the game, thicker than life: cup 13 cm wide, shaft 24 mm, wooden grip 27 mm."""
    k = 1.5
    side = unit(np.cross(d, Z))
    o_ = unit(v3(d[0], d[1], 0))
    l.lathe([(0, -.036 * k), (.022 * k, -.032 * k), (.038 * k, -.018 * k), (.044 * k, 0), (.0415 * k, .001 * k), (.0355 * k, -.016 * k), (.020 * k, -.0285 * k), (0, -.0325 * k)], 18, c, Z, mat, True)
    b = c + o_ * (.042 * k)
    a0 = b + o_ * .012 + Z * .014
    path = [b - Z * .010, b + o_ * .008 + Z * .004] + [a0 + d * (L * t) for t in (.06, .16, .5, .95)]
    l.sweep(path, ngon(.012, 8), side, mat, scale=lambda t: ((.62, .95) if t < .03 else (.75, 1) if t < .12 else (1, 1)), smooth=True, cap=.002)
    top = path[-1]
    R = .021
    l.sweep([top - d * .010] + [top + o_ * (R - R * math.cos(t)) + d * (R * math.sin(t)) for t in np.linspace(0, 3.5, 9)], ngon(.0072, 6), side, mat, smooth=True, cap=.001)
    l.sweep([a0 + d * (L * t) for t in (.50, .53, .71, .89, .92)], ngon(.0136, 10), side, 'oak', scale=lambda t: ((.92, .92) if t < .02 or t > .98 else (1, 1)), smooth=True, cap=.002)


def leaf(p, at, d, n, L, w, mat, bend=.25):
    d, n = unit(d), unit(n)
    s = unit(np.cross(n, d))
    pts = [(0, 0), (.30, .75), (.62, .85), (1, 0), (.62, -.85), (.30, -.75)]
    V = [at + d * (L * a) + s * (w / 2 * b) - n * (bend * L * a * a) for a, b in pts]
    V += [q - n * .0008 for q in V]
    F = [[0, 5, 1], [1, 5, 4, 2], [2, 4, 3]]
    F += [[6 + k for k in f[::-1]] for f in F]
    UV = [[(pts[k % 6][0] * L, pts[k % 6][1] * w / 2) for k in f] for f in F]
    p.add(V, F, UV, mat, None, True, None, RNG.random())


def copper_pot(cx, z):
    cy = -.265
    b = z - .012
    p = new('Copper_Pot', (cx, cy, b))
    prof = [(0, 0), (.120, 0), (.142, .010), (.156, .035), (.160, .080), (.157, .135), (.160, .146), (.172, .152), (.172, .160), (.160, .162),
            (.150, .150), (.149, .080), (.144, .040), (.120, .014), (0, .012)]
    p.lathe(prof, 36, (cx, cy, b), Z, 'copper', True, seed=.4)
    p.lathe([(.158, .098), (.1635, .101), (.1635, .109), (.158, .112)], 36, (cx, cy, b), Z, 'brass', True)
    for sx in (-1, 1):
        path = [v3(cx + sx * .149, cy - .045, b + .115), v3(cx + sx * .185, cy - .043, b + .126), v3(cx + sx * .202, cy - .022, b + .132), v3(cx + sx * .202, cy + .022, b + .132), v3(cx + sx * .185, cy + .043, b + .126), v3(cx + sx * .149, cy + .045, b + .115)]
        p.sweep(path, ngon(.0070, 6), Z, 'brass', smooth=True, cap=.001)
        for yy in (-.045, .045):
            p.lathe([(.015, 0), (.012, .006), (0, .008)], 8, (cx + sx * .152, cy + yy, b + .115), X * sx, 'brass', True)
    l = new('Copper_Pot_Lid', (cx, cy, b + .162))
    zl = b + .1615
    l.lathe([(0, .002), (.150, .002), (.150, -.008), (.156, -.008), (.176, .001), (.176, .006), (.160, .012), (.120, .034), (.075, .050), (.030, .057), (0, .058)], 36, (cx, cy, zl), Z, 'copper', True, seed=.44)
    l.lathe([(.024, .055), (.022, .061), (.010, .066), (.009, .074), (.020, .083), (.023, .093), (.018, .103), (0, .107)], 12, (cx, cy, zl), Z, 'brass', True)


# ------------------------------------------------------------- prep, serving
def prep(cx, h):
    cy = .22
    p = new('Cutting_Board', (cx - .12, cy, h))
    out = []
    w, d, r = .23, .155, .035
    for (qx, qy, a0) in ((w - r, d - r, 0), (-w + r, d - r, math.pi / 2), (-w + r, -d + r, math.pi), (w - r, -d + r, 1.5 * math.pi)):
        for t in (0, .5, 1):
            a = a0 + t * math.pi / 2
            out.append((qx + r * math.cos(a), qy + r * math.sin(a)))
        if a0 == math.pi / 2:            # neck and round handle
            out += [(-w, .045), (-w - .025, .028)] + [(-w - .070 + .036 * math.cos(a), .036 * math.sin(a)) for a in np.linspace(.75, 2 * math.pi - .75, 9)] + [(-w - .025, -.028), (-w, -.045)]
    p.prism(out, .034, (cx - .12, cy, h + .0175), X, Y, 'board', .005, seed=.63)
    p.ring((cx - .12 - w - .070, cy, h + .0345), Z, .0125, .0028, 12, 4, 'iron')
    k = new('Kitchen_Knife', (cx - .02, cy + .02, h + .035))
    a = unit(unit(v3(.93, -.36, 0)) - Z * .052)            # lies on its grip and its tip
    b = unit(np.cross(Z, a))
    up = np.cross(a, b)
    o = v3(cx - .16, cy + .055, h + .0345 + .0149)
    blade = [(0, 0), (.02, -.004), (.150, -.006), (.200, .012), (.235, .052), (.165, .068), (0, .068)]
    k.prism(blade, .0042, o - b * .020, a, b, 'steel', .0014)
    g = o + b * .026
    k.lathe([(0, 0), (.0128, 0), (.0138, .006), (.0126, .025), (.0132, .07), (.0144, .122), (.0136, .144), (.009, .150), (0, .150)], 10, g, -a, 'dark', True)
    k.lathe([(.0146, -.005), (.0146, .007), (.0130, .009)], 10, g, -a, 'brass', False)

    m = new('Mortar', (cx + .27, .10, h))
    c = (cx + .27, .10, h + .001)
    m.lathe([(0, 0), (.058, 0), (.061, .008), (.050, .020), (.046, .030), (.062, .052), (.074, .085), (.078, .112), (.076, .118), (.066, .118), (.060, .095), (.046, .060), (.020, .044), (0, .042)], 26, c, Z, 'stone', True, seed=.8)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        m.board(v3(*c) + v3(math.cos(a), math.sin(a), 0) * .0785 + Z * .088, v3(*c) + v3(math.cos(a), math.sin(a), 0) * .0785 + Z * .114, .026, .021, v3(math.cos(a), math.sin(a), 0), 'stone', .005, seed=.8)
    q = new('Pestle', (cx + .27, .10, h + .05))
    ax = unit(v3(.50, .33, .9))
    q.lathe([(0, 0), (.018, .004), (.0265, .018), (.0245, .036), (.0150, .056), (.0132, .075), (.0132, .135), (.0160, .165), (.0172, .180), (.012, .192), (0, .194)], 12, v3(*c) + Z * .048 + ax * .003, ax, 'pale', True)

    # salt and spice box, four lidless wells
    s = new('Spice_Box', (cx + .02, -.20, h))
    x0, y0 = cx + .02, -.20
    W, D, H = .17, .085, .075
    s.board((x0 - W + .004, y0, h + .006), (x0 + W - .004, y0, h + .006), D * 2 - .008, .012, Z, 'oak', .002)
    for sy in (-1, 1):
        s.board((x0 - W, y0 + sy * (D - .006), h + H / 2 + .006), (x0 + W, y0 + sy * (D - .006), h + H / 2 + .006), .012, H, Z, 'red', .003, tone=.5)
    for i in range(5):
        x = x0 - W + .006 + i * (2 * W - .012) / 4
        s.board((x, y0 - D + .012, h + H / 2 + (.006 if i in (0, 4) else .002)), (x, y0 + D - .012, h + H / 2 + (.006 if i in (0, 4) else .002)), .012 if i in (0, 4) else .008, H if i in (0, 4) else H - .012, Z, 'red' if i in (0, 4) else 'oak', .003)
    for i, m_ in enumerate(('salt', 'pepper', 'saffron', 'herb_dry')):
        x = x0 - W + .006 + (i + .5) * (2 * W - .012) / 4
        nu = 6
        s.cloth(lambda u, v, x=x, i=i: v3(x + (u - .5) * .074, y0 + (v - .5) * .146, h + .046 + .012 * math.sin(math.pi * u) * math.sin(math.pi * v) + .003 * math.sin(u * 9 + i * 2) * math.cos(v * 8)), nu, 8, .002, m_, lambda u, v: (u * .074, v * .146), True)


def serving(cx, h):
    # coiled straw bread basket
    bx, by = cx - .10, -.20
    p = new('Bread_Basket', (bx, by, h))
    p.lathe([(0, .004), (.17, .004), (.175, .010), (0, .012)], 40, (bx, by, h), Z, 'straw', True, grain='round')
    for i in range(5):
        r = .175 + .010 * i + .004 * math.sin(i)
        p.sweep([v3(bx + math.cos(a) * r * 1.12, by + math.sin(a) * r * .92, h + .016 + i * .0195) for a in np.linspace(0, 2 * math.pi, 40, endpoint=False)],
                ngon(.0122 if i < 4 else .0145, 6), Z, 'straw', closed=True, smooth=True, cap=0, tone=RNG.random())
    for i, (dx, dy, dz, rz, sc) in enumerate(LOAVES):
        l = new(f'Bread_Loaf_{i + 1}', (bx + dx, by + dy, h + dz - .035))
        l.lathe([(0, -.034), (.060, -.034), (.082, -.026), (.092, -.006), (.090, .012), (.076, .032), (.052, .044), (.025, .050), (0, .051)], 24,
                (bx + dx, by + dy, h + dz), (.06 * math.sin(i * 2), .06 * math.cos(i * 3), 1), 'bread', True, seed=i * .23 + .1, wob=.035, grain='planar', ref=(math.cos(rz), math.sin(rz), 0), squash=(sc * 1.05, sc * .96))
    # planar map on loaves, so the baker's cuts sit on top (side by side, never a cross)
    # stack of turned bowls
    x, y = cx + .26, .24
    prof = [(0, 0), (.036, 0), (.038, .008), (.034, .012), (.058, .024), (.078, .046), (.086, .068), (.085, .073), (.080, .072), (.071, .050), (.050, .029), (.022, .020), (0, .019)]
    for i in range(4):
        b = new(f'Soup_Bowl_{i + 1}', (x, y, h + i * .0270))
        b.lathe(prof, 30, (x + RNG.uniform(-.0012, .0012), y + RNG.uniform(-.0012, .0012), h + .0005 + i * .0270), Z, 'bowl', True, seed=.15 + i * .21, tone=RNG.random(), grain='planar')
    b = new('Soup_Bowl_5', (cx + .06, .30, h))
    b.lathe(prof, 30, (cx + .06, .30, h + .0005), Z, 'bowl', True, seed=.95, grain='planar')
    # glazed jug
    x, y = cx - .24, .24
    j = new('Clay_Jug', (x, y, h))
    j.lathe([(0, 0), (.060, 0), (.064, .010), (.062, .018), (.084, .060), (.093, .105), (.086, .150), (.062, .190), (.047, .215), (.047, .245), (.056, .262), (.055, .268), (.048, .266), (.040, .245), (.040, .215), (.054, .185), (.05, .18), (0, .17)], 30, (x, y, h + .0005), Z, 'jug', True, seed=.33, grain='round')
    was = RNG.getstate()                                    # so that the rest of the gear stays exactly as it was
    j.lathe([(.0425, .2515), (.0415, .251), (0, .251)], 30, (x, y, h + .0005), Z, 'water', True, seed=.4, tone=.5)      # it holds water, and shows it
    RNG.setstate(was)
    loop = [(.042, .240), (.066, .257), (.094, .262), (.122, .254), (.143, .234), (.154, .206), (.153, .176), (.141, .147), (.121, .122), (.098, .106), (.080, .100)]
    j.sweep([v3(x + a, y, h + b) for a, b in loop], ngon(.0122, 8), Y, 'jug', smooth=True, cap=.002, seed=.33, tone=.05)


# ---------------------------------------------------------------- hanging
def lantern(name, at):
    x, y, z = at
    p = new(name, at)
    t = z - .135
    p.sweep([(x, y, z + .010), (x, y, z - .075)], ngon(.0032, 5), X, 'iron', smooth=True, cap=.001)
    p.ring((x, y, z - .092), Y, .019, .0035, 12, 5)
    c = (x, y, t - .215)
    p.lathe([(0, 0), (.066, 0), (.070, .006), (.070, .022), (.062, .028), (0, .028)], 12, c, Z, 'iron', False)
    p.lathe([(.058, .155), (.076, .155), (.079, .163), (.040, .196), (.024, .206), (.024, .220), (.010, .232), (0, .232)], 12, c, Z, 'iron', False)
    p.lathe([(.053, .027), (.056, .060), (.056, .125), (.053, .156)], 12, c, Z, 'horn', False, seed=.5)
    for i in range(6):
        a = math.pi / 6 + i * math.pi / 3
        d = v3(math.cos(a), math.sin(a), 0)
        p.board(v3(*c) + d * .060 + Z * .024, v3(*c) + d * .060 + Z * .160, .011, .006, d, 'iron', .0015)
    # upright bars only: a hoop across them would draw crosses on the panes
    for _ in range(13):                                     # the hoop that was here drew 13 numbers: the rest of the gear stays as it was
        RNG.random()


def hanging():
    zr = 1.955
    px, py = C['post_x'], C['post_y']
    rail = {}                                              # hooks belong to the rail, so a tool comes off without its hook
    for s, nm in ((-1, 'Left'), (1, 'Right')):
        r = rail[nm] = new('Hanging_Rail_' + nm, (s * px, 0, zr))
        r.sweep([(s * px, -py + .05, zr), (s * px, py - .05, zr)], ngon(.0105, 8), Z, 'iron', smooth=True, cap=.002)
        for sy in (-1, 1):
            r.lathe([(.030, 0), (.028, .006), (.016, .010), (.015, .024)], 10, (s * px, sy * (py - C['post_w'] * .455), zr), Y * -sy, 'iron', False)
        for i in range(5):
            slots[f'Slot_Rail_{nm}_{i + 1}'] = (s * px, lerp(-.44, .44, i / 4), zr)
    x = px
    # right rail: pan and skimmer, with round grips a hand can close around
    p = new('Skillet', slots['Slot_Rail_Right_2'])
    q = hook(rail['Right'], slots['Slot_Rail_Right_2'], d=X)
    c = v3(x, q[1], q[2] - .345 - LONGER)
    bend = [q - Z * .012, q - Z * .035 + X * .006, q - Z * .075 + X * .014, q - Z * .230 + X * .016, c + Z * .150 + X * .016, c + Z * .108 + X * .020]
    p.sweep(bend, ngon(.0135, 8), X, 'pot', cap=.002, smooth=True, scale=lambda t: ((.55, .55) if t < .04 else (.85, .85) if t < .14 else (1, 1) if t < .93 else (1.25, .8)))
    p.ring(q - Z * -.002, X, .015, .0045, 10, 5, 'pot')
    p.lathe([(0, -.006), (.092, -.006), (.112, .004), (.122, .030), (.126, .034), (.121, .036), (.104, .006), (.088, .001), (0, .001)], 32, c, X, 'pot', True, seed=.7)
    p = new('Skimmer', slots['Slot_Rail_Right_4'])
    q = hook(rail['Right'], slots['Slot_Rail_Right_4'], d=X)
    c = q - Z * .400 + X * .006
    p.ring(q - Z * -.002, X, .015, .0045, 10, 5, 'tool')
    p.sweep([q - Z * .012, q - Z * .035, q - Z * .070, q - Z * .250, c + Z * .085, c + Z * .062], ngon(.0130, 8), X, 'tool', cap=.002, smooth=True, scale=lambda t: ((.55, .55) if t < .05 else (.85, .85) if t < .16 else (1, 1) if t < .8 else (.8, .8) if t < .95 else (1.2, .45)))
    p.lathe([(0, -.018), (.045, -.0135), (.078, .0), (.081, .003), (.045, -.0085), (0, -.013)], 18, c, X, 'skim', True, grain='planar', ref=(0, 1, 0))

    # left rail: garlic, herbs
    x = -px
    g = new('Garlic_String', slots['Slot_Rail_Left_2'])
    q = hook(rail['Left'], slots['Slot_Rail_Left_2'], d=X)
    g.sweep([q + Z * .008, q - Z * .15, q - Z * .30], ngon(.007, 6), X, 'rope', smooth=True, cap=.002)
    for i in range(9):
        a = i * 2.3
        c = q + v3(math.cos(a) * .026, math.sin(a) * .026, -.045 - i * .030)
        ax = unit(v3(-math.cos(a), -math.sin(a), 1.1))
        g.lathe([(0, -.022), (.014, -.021), (.0235, -.012), (.025, 0), (.018, .013), (.007, .022), (.004, .036), (0, .037)], 9, c, ax, 'garlic', True, seed=i * .11, wob=.05)
    for k, slot, col in ((0, 3, 'herb'), (1, 4, 'herb_dry')):
        nm = f'Slot_Rail_Left_{slot}'
        p = new('Herb_Bundle_' + ('Green' if k == 0 else 'Dried'), slots[nm])
        q = hook(rail['Left'], slots[nm], .075, d=X)
        p.lathe([(.013, -.05), (.016, -.045), (.016, -.030), (.013, -.025)], 8, q, Z, 'rope', True)
        for i in range(17):
            a = i * 2.4 + k
            r = .006 + .030 * RNG.random()
            d = v3(math.cos(a) * r * 2.4, math.sin(a) * r * 2.4, -.24 - RNG.uniform(0, .05))
            p.sweep([q + v3(math.cos(a) * .006, math.sin(a) * .006, -.002), q + v3(math.cos(a) * .008, math.sin(a) * .008, -.04), q + d * .6 + Z * -.02, q + d], ngon(.0022, 4), X, col, smooth=True, cap=0)
            for j in range(8):
                t = .30 + .70 * j / 7
                o = q + lerp(v3(math.cos(a) * .008, math.sin(a) * .008, -.04), d, t)
                b = a + (-1) ** j * 1.3
                leaf(p, o, v3(math.cos(b), math.sin(b), -.55), v3(math.cos(b) * .5, math.sin(b) * .5, 1), RNG.uniform(.040, .058), RNG.uniform(.022, .032), col)
    # four lanterns under the long beams
    zb = C['post_top'] + .002
    for i, (lx, sy) in enumerate(((-C['lamp_x'], -1), (C['lamp_x'], -1), (-C['lamp_x'], 1), (C['lamp_x'], 1))):
        nm = f'Slot_Lantern_{i + 1}'
        slots[nm] = (lx, sy * py, zb)
        lantern(f'Lantern_{i + 1}', slots[nm])


def sign():
    x0, y0 = C['post_x'], -C['post_y']
    z = 1.86
    slots['Slot_Sign'] = (x0, y0, z)
    p = new('Shop_Sign', (x0, y0, z))
    a = x0 + C['post_w'] * .455
    p.board((a + .003, y0, z - .15), (a + .003, y0, z + .05), .034, .007, X, 'iron', .002)
    for dz in (-.13, .03):
        p.nail((a + .006, y0, z + dz), X, .008)
    p.sweep([(a, y0, z), (a + .52, y0, z)], rect(.012, .016, .003), Z, 'iron', cap=.003)
    p.sweep([v3(a + .004 + .24 * (1 - math.cos(t)), y0, z - .135 + .128 * math.sin(t)) for t in np.linspace(0, math.pi / 2, 9)], rect(.010, .012, .002), Y, 'iron', cap=.002, ups=[v3(-math.cos(t), 0, math.sin(t)) for t in np.linspace(0, math.pi / 2, 9)])
    p.sweep([v3(a + .52 + .026 * math.sin(t) * (1 - t / 9), y0, z + .026 - .026 * math.cos(t) * (1 - t / 9)) for t in np.linspace(0, 5.2, 14)], rect(.010, .008, .002), Y, 'iron', cap=.001,
            ups=[v3(math.sin(t), 0, -math.cos(t)) for t in np.linspace(0, 5.2, 14)])
    # plain board with round lower corners, not a shield, with a raised pot
    cx = a + .30
    for dx in (-.11, .11):
        p.ring((cx + dx, y0, z - .020), Y, .015, .0032, 10, 5)
        p.ring((cx + dx, y0, z - .044), X, .015, .0032, 10, 5)
    b = z - .056
    w, hh, rr = .175, .245, .070
    q = [(rr * math.sin(t), rr * (1 - math.cos(t))) for t in np.linspace(0, math.pi / 2, 5)]      # one corner, from the bottom edge up
    out = [(-w, 0)] + [(-w + rr - a_, -hh + b_) for a_, b_ in q[::-1]] + [(w - rr + a_, -hh + b_) for a_, b_ in q] + [(w, 0)] + \
          [(w * .62, .0), (w * .5, .022), (0, .034), (-w * .5, .022), (-w * .62, .0)]
    p.prism(out[::-1], .026, (cx, y0, b - .012), X, Z, 'sign', .005, seed=.5)
    ins = [(q[0] * .86, (q[1] + .115) * .84 - .115) for q in out]
    pot = [(-.082, -.075), (-.090, -.095), (-.080, -.140), (-.050, -.172), (-.034, -.192), (.034, -.192), (.050, -.172), (.080, -.140), (.090, -.095), (.082, -.075)]
    for s in (-1, 1):
        o = y0 + s * .013
        p.prism([(q[0] * s, q[1]) for q in pot], .016, (cx, o, b - .012), X * s, Z, 'copper', .004)
        p.board((cx - .098, o + s * .002, b - .082), (cx + .098, o + s * .002, b - .082), .016, .017, Z, 'copper', .003)
        for k in (-1, 0, 1):              # three curls of steam, cut from brass
            path = [v3(cx + k * .040 + .008 * math.sin(t * 5.2 + k), o, b - .066 + t * .034) for t in np.linspace(0, 1, 7)]
            p.sweep(path, rect(.007, .008, .002), Y * s, 'brass', cap=.001, scale=lambda t: (1, 1.1 - .6 * t))


def storage(z):
    # cook's shelf: split logs and a water bucket
    p = new('Firewood', (-.292, 0, z))
    k = 0
    for row, (n, zz) in enumerate(((4, .052), (3, .135), (2, .215))):
        for i in range(n):
            x = -.292 + (i - (n - 1) / 2) * .098
            r = RNG.uniform(.042, .050)
            y1 = .33 + RNG.uniform(-.03, .03)
            p.lathe([(0, 0), (r * .96, 0), (r, .008), (r * .98, .20), (r * 1.03, .42), (r * .97, .50), (0, .505)], 8, (x, y1, z + zz - .002), (RNG.uniform(-.02, .02), -1, RNG.uniform(-.01, .01)), 'bark', False, seed=k * .13, wob=.09, tone=RNG.random())
            k += 1
    x, y = .135, .20
    b = new('Water_Bucket', (x, y, z))
    n = 14
    for i in range(n):
        a = 2 * math.pi * (i + .5) / n
        d = v3(math.cos(a), math.sin(a), 0)
        lug = i in (0, n // 2)
        r0, r1 = .098, .125
        b.board(v3(x, y, z + .002) + d * r0, v3(x, y, z + (.265 if lug else .225)) + d * (r1 + (.004 if lug else 0)), 2 * math.pi * r0 / n * 1.0, .015, d, 'oak', .003, taper=(r1 / r0, 1), tone=RNG.random())
    b.lathe([(0, .020), (.096, .020), (.096, .030), (0, .030)], n, (x, y, z), Z, 'oak', False)
    for zz, r in ((.045, .1155), (.175, .1310)):
        b.lathe([(r - .006, zz - .012), (r, zz - .012), (r + .003, zz + .012), (r - .003, zz + .012)], n * 2, (x, y, z), Z, 'iron', True)
    a = 2 * math.pi * .5 / n
    d = v3(math.cos(a), math.sin(a), 0)
    path = [v3(x, y, z + .248) + d * (.134 * math.cos(t)) + v3(-d[1], d[0], 0) * (.105 * math.sin(t)) * .75 + Z * (.075 * math.sin(t)) for t in np.linspace(-.15, math.pi + .15, 13)]
    b.sweep(path, ngon(.0075, 6), Z, 'rope', smooth=True, cap=.002)
    b.lathe([(.117, .186), (.112, .185), (0, .185)], n * 2, (x, y, z), Z, 'water', True)


LONGER = .070                                              # the pan's handle, against its first length


def build(bays):
    parts.clear()
    slots.clear()
    if C['cart'] != 'wide':              # only the places: its gear is the game's own, and the lanterns are the ones that are painted already
        for k, (a, b) in bays.items():
            slots['Slot_Bay_' + k] = ((a + b) / 2, 0, C['counter_h'])
        for i, (lx, sy) in enumerate(((-C['lamp_x'], -1), (C['lamp_x'], -1), (-C['lamp_x'], 1), (C['lamp_x'], 1))):
            slots[f'Slot_Lantern_{i + 1}'] = (lx, sy * C['post_y'], C['post_top'] + .002 - C['lamp_rod'])
        l, r = C['stud_l'], C['stud_r']
        for k, x in (('Left', .75 * l + .25 * r), ('Right', .25 * l + .75 * r)) if C['mid_stud'] else (('Left', -.33), ('Right', .12)):
            slots['Slot_Shelf_' + k] = (x, .05, C['body_z0'] + .118)
        return parts, slots
    RNG.seed(C['seed'] + 40)
    h = C['counter_h']
    mid = {k: (a + b) / 2 for k, (a, b) in bays.items()}
    for k, m in mid.items():
        slots['Slot_Bay_' + k] = (m, 0, h)
        slots['Slot_Counter_' + k + '_Front'] = (m, -.36, h)
        slots['Slot_Counter_' + k + '_Back'] = (m, .36, h)
    z = stove(mid['Right'], h)
    cauldron(mid['Right'], z)
    copper_pot(mid['Right'], z)
    prep(mid['Centre'], h)
    serving(mid['Left'], h)
    hanging()
    sign()
    zf = C['body_z0'] + .118
    slots['Slot_Shelf_Left'] = (-.292, .10, zf)
    slots['Slot_Shelf_Right'] = (.135, .20, zf)
    storage(zf)
    return parts, slots

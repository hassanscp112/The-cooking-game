"""What the knife thread made for salads, the pan and the mortar: game/cutting/art/salad.glb, a sheet for each, and their lines for
game/cutting/part.gd. Shapes in metres before BIG. In no cut there may be a cross: chambers and arcs are always odd in number.
    python tools/art/salad_foods.py SCANS_DIR OUT_DIR        OUT_DIR gets salad.glb and the pictures"""
from foodkit import *  # noqa
from foodkit import _patch  # noqa

L3 = lambda q: q[..., None]
way = lambda a, b: (a - b + np.pi) % (2 * np.pi) - np.pi
SPOT = (.52, .52, .72, .72)                  # where the green of the stalks is on the sheet


def loop(q, edge=.12):
    n, m = q.shape[:2]
    ramp = lambda k: step(0, edge, np.minimum(np.arange(k) + .5, k - np.arange(k) - .5) / k)
    w = np.minimum.outer(ramp(n), ramp(m))
    return q * w + np.roll(q, (n // 2, m // 2), (0, 1)) * (1 - w)


def fine(name, soft=24, size_=512, crop=None):
    g = lum(read(folder(name), crop, size_))
    return loop(g / ndimage.gaussian_filter(g, soft, mode='nearest'))


def at(q, x, y):
    n = q.shape[0]
    return ndimage.map_coordinates(q, [y % n, x % n], order=1, mode='grid-wrap')


def stick(points, wide, k=5, flat=1.0, up=(0, 1, 0)):
    """a closed stick through these points; `flat`: so much thinner one way"""
    p = np.asarray(points, float)
    out = []
    for i, r in enumerate(wide):
        d = p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)]
        d /= np.linalg.norm(d)
        x = np.cross(up, d)
        x /= np.linalg.norm(x)
        out.append((p[i], x, np.cross(d, x) * flat, np.full(k, r)))
    return Body(out, k)


def laid(b):
    """down on its lowest place; gives how far it went"""
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    return low


def along(b, K, prof):
    """for every row of the skin's picture: where along Z that is"""
    T, A = around()
    return T, A, np.interp(T, b.w[:len(prof) * (K + 1)].reshape(-1, K + 1)[:, 0], [q[0] for q in prof])


# ------------------------------------------------------------ cucumber: a short crooked one from the garden. The cut is a photo: three chambers with seeds
def cucumber():
    K = 20
    prof = [(-.0725, 0), (-.0725, .0030), (-.0712, .0072), (-.0675, .0112), (-.0600, .0143), (-.0480, .0162), (-.0310, .0172), (-.0100, .0177), (.0120, .0176), (.0320, .0170),
            (.0480, .0158), (.0590, .0138), (.0660, .0110), (.0700, .0076), (.0716, .0046), (.0722, 0)]
    a = turn(K)
    mid = lambda z: np.array([.0085 * (np.cos(z * 24) - 1) + .0012 * np.sin(z * 60), .0010 * np.sin(z * 45 + 1), 0])
    form = lambda z: 1 + .030 * np.cos(3 * a + .5 + z * 6) + .022 * np.cos(10 * a + z * 9) + .012 * np.sin(2 * a + z * 70)
    b = Body([(mid(z) + [0, 0, z], [1, 0, 0], [0, 1, 0], r * form(z)) for z, r in prof], K)
    end = mid(.0716) + [0, 0, .0716]
    b.add(stick([end + q for q in ([0, 0, -.0022], [0, 0, -.0010], [.0006, .0008, .0060], [.0022, .0022, .0118], [.0024, .0024, .0123])], [.0002, .0040, .0026, .0034, .0002], 6), SPOT)
    low = laid(b)
    spine = [np.append((mid(z) - [0, low, 0])[:2], max(np.interp(z, [q[0] for q in prof], [q[1] for q in prof]), .006)) for z in np.linspace(-.0725, .0722, 16)]
    # skin: dark green, paler stripes that run out from the end where the flower was, and small warts
    T, A, Z = along(b, K, prof)
    pear, hide = fine('food_pear-skin', 30, 512, (.02, .45, .42, .85)), fine('leather_fine-brown', 10)
    g = at(pear, A * 163, T * 380)
    g = (g - g.mean()) / g.std()
    old = ndimage.gaussian_filter(at(fine('leather_wrinkled', 80), A * 82, T * 260), 4, mode='wrap')
    old = (old - old.mean()) / old.std()
    c = mix(hexc('#1b2f0d'), hexc('#456620'), L3(step(-2.2, 2.4, g * .6 + old * .9)))
    lane = np.cos(A * 10 + Z * 9 + .5 * np.sin(Z * 90) + .4 * np.sin(A * 3))
    far = step(.045, -.062, Z + .010 * np.sin(A * 5 + 1) + .006 * old)
    c = mix(c, hexc('#8c9c4a'), L3(step(.45, 1.0, lane + .10 * g) * far * .75))
    c = mix(c, hexc('#a3a55a'), L3(step(-.056, -.072, Z + .003 * old) * .7))                                # the yellow end
    c = mix(c, hexc('#7d8b45'), L3(step(.062, .071, Z) * .6))
    r = np.random.default_rng(4)
    wart = np.zeros(T.shape)
    for i in range(120):
        t0, a0, w = r.uniform(.07, .93), (r.integers(0, 10) + .5 + r.uniform(-.25, .25)) / 10 * 2 * np.pi, r.uniform(.7, 1.2)
        wart = np.maximum(wart, step(1.0, .35, np.hypot(way(A, a0 - .9 * (t0 - .5)) / (.060 * w), (T - t0) / (.0068 * w))))
    c = mix(c, hexc('#93a45a'), L3(wart * .75))
    c = c * L3(np.clip(.65 + .35 * at(hide, A * 163, T * 400), .82, 1.12)) * L3(1 - .22 * step(.2, 1.0, -np.cos(A * 10 + Z * 9)))
    # cut
    q = round_disc(np.asarray(Image.open(os.path.join(folder('food_cucumber-cut'), 'colour.jpg')).convert('RGB'), float) / 255, discs('food_cucumber-cut')[4], 256, .985)
    soft = ndimage.gaussian_filter(q, (22, 22, 0), mode='nearest')
    k = np.clip(soft * [1.26, 1.16, 1.42] + (q - soft) * 2.6, 0, 1)
    X, Y, s, w = raster(1.06, 256)
    k = mix(k, hexc('#e6ebb4'), L3(step(.95, .70, s) * step(.50, .72, s) * .35))
    k = mix(k, hexc('#5f8428'), L3(step(.84, .93, s + .012 * np.cos(w * 10)) * .75))
    k = mix(k, hexc('#1f370d'), L3(step(.930, .965, s)))
    k = np.clip(k * [.78, 1, 1] + L3(np.clip((lum(k) - .35) / .4, 0, 1)) * [.02, .03, .22], 0, 1)          # warm lamps take blue away: without this it looks like a squash

    b.touch = lambda sheet: _patch(sheet, grade(read(folder('bark_dark-rough'), (.1, .1, .4, .4), 64), .60, .95, (.92, 1.08, .56)), 131, 131, 60)
    write('Cucumber', b, size(c, S, S // 2), size(k, 128, 128), (-.0725, .0722, spine))


# ------------------------------------------------------------ aubergine: nearly black, lying, its hat has five points
def aubergine():
    K = 20
    small = .86
    prof = [(-.0790, 0), (-.0786, .0060), (-.0765, .0135), (-.0710, .0215), (-.0610, .0288), (-.0470, .0332), (-.0300, .0342), (-.0110, .0322), (.0080, .0284), (.0260, .0242),
            (.0420, .0208), (.0550, .0182), (.0640, .0158), (.0695, .0118), (.0715, .0060), (.0718, 0)]
    a = turn(K)
    R = lambda z: np.interp(z, [q[0] for q in prof], [q[1] for q in prof])
    # it lies on its belly and on its hat, so its middle runs downhill
    mid = lambda z: np.array([.0100 * (1 - np.cos((z + .02) * 17)), -(.0342 - R(np.clip(z, -.030, .050))) * .97 + .16 * max(z - .058, 0), 0])
    form = lambda z: 1 + .022 * np.cos(3 * a + 1 + z * 10) + .014 * np.sin(2 * a + z * 30)
    b = Body([(mid(z) + [0, 0, z], [1, 0, 0], [0, 1, 0], r * form(z)) for z, r in prof], K)
    for j in range(5):
        w = j / 5 * 2 * np.pi + .5
        d, out = np.array([np.cos(w), np.sin(w), 0]), []
        long = (.030, .024, .034, .026, .029)[j]
        for t, up in ((0, .0010), (.12, .0022), (.45, .0022), (.80, .0016), (1.0, .0004)):
            z = .0700 - long * t
            out.append(mid(z) + d * (R(z) + up if t > 0 else R(z) * .55) + np.array([-d[1], d[0], 0]) * .004 * np.sin(j * 2.1) * t * t + [0, 0, z])
        p = np.asarray(out)
        rings = []
        for i, r in enumerate((.0002, .0078, .0082, .0042, .0002)):
            f = p[min(i + 1, 4)] - p[max(i - 1, 0)]
            f /= np.linalg.norm(f)
            x = np.cross(d, f)
            x /= np.linalg.norm(x)
            rings.append((p[i], x, np.cross(f, x) * .30, np.full(6, r)))
        b.add(Body(rings, 6), SPOT)
    top = mid(.0700) + [0, 0, .0690]
    b.add(stick([top + q for q in ([0, 0, -.0010], [0, 0, 0], [.0004, .0002, .0050], [.0014, .0016, .0150], [.0040, .0050, .0250], [.0044, .0056, .0262])], [.0002, .0118, .0082, .0056, .0066, .0002], 7), SPOT)
    low = laid(b)
    spine = [np.append((mid(z) - [0, low, 0])[:2], max(R(z), .010)) for z in np.linspace(-.0790, .0718, 16)]
    T, A, Z = along(b, K, prof)
    mask = ndimage.binary_erosion(lum(raw('food_apple-skin')) > .08, iterations=6).astype(float)
    q = lum(quilt(read(folder('food_apple-skin')), (.02, .02, .98, .80), 512, 256, 100, 12, mask))
    g = q / ndimage.gaussian_filter(q, 24, mode='wrap')
    g = ndimage.gaussian_filter((g - g.mean()) / g.std(), 1.0)
    broad = ndimage.gaussian_filter(at(fine('leather_wrinkled', 80), A * 82, T * 200), 7, mode='wrap')
    broad = (broad - broad.mean()) / broad.std()
    c = mix(hexc('#130a14'), hexc('#3a1a36'), L3(step(-2.0, 2.6, g * .9 + broad * .45)))
    c = mix(c, hexc('#5a2c4e'), L3(step(.6, 2.6, .6 * broad + .8 * g) * .45))
    c = mix(c, hexc('#8a6a7c'), L3(step(.036, .058, Z + .006 * np.cos(A * 5 - 2.5) + .002 * g) * .60))          # pale where the hat kept the sun away
    r = np.random.default_rng(9)
    for _ in range(9):                                                                                       # where a branch rubbed on it
        t0, a0, w = r.uniform(.15, .75), r.uniform(0, 2 * np.pi), r.uniform(.5, 1.0)
        c = mix(c, hexc('#7d6146'), L3(step(1.0, .4, np.hypot(way(A, a0 + (T - t0) * 3) / (.030 * w), (T - t0) / (.020 * w))) * .55))
    X, Y, s, w = raster()
    v = at(fine('food_flour-close', 14), 60 + X * 190, 300 + Y * 190)
    v = (v - v.mean()) / v.std()
    v2 = at(fine('leather_cracked', 30), 200 + X * 170, 100 + Y * 170)
    v2 = (v2 - v2.mean()) / v2.std()
    k = mix(hexc('#cdc495'), hexc('#ece5c2'), L3(step(-2.0, 1.8, v * .7 + v2 * .5)))
    k = mix(k, hexc('#b9b27c'), L3(step(.86, .955, s) * .7))
    # seeds: small and flat, in three crooked arcs
    for j in range(3):
        for i in range(17):
            f = (i / 16 - .5)
            w0 = j * 2 * np.pi / 3 + .4 + f * 1.75
            for deep in (0, 1):
                s0 = .50 + .17 * deep - .34 * f * f * 2 + r.uniform(-.045, .045)
                w1 = w0 + r.uniform(-.06, .06) + deep * .05
                x0, y0 = s0 * np.cos(w1), s0 * np.sin(w1)
                e = np.hypot(((X - x0) * np.cos(w1) + (Y - y0) * np.sin(w1)) / .040, (-(X - x0) * np.sin(w1) + (Y - y0) * np.cos(w1)) / .021)
                k = mix(k, hexc('#a89a62'), L3(step(1.9, 1.1, e) * .55))
                k = mix(k, hexc('#8f6d35'), L3(step(1.05, .75, e) * .9))
    k = mix(k, hexc('#4a2040'), L3(step(.950, .985, s)))
    b.touch = lambda sheet: _patch(sheet, grade(read(folder('bark_dark-smooth'), (.1, .1, .4, .4), 64), .62, .95, (.92, 1.02, .58)), 131, 131, 60)
    b.v = b.v * small
    write('Aubergine', b, size(c, S, S // 2), size(k, 128, 128), (-.0790 * small, .0718 * small, [q * small for q in spine]))


# ------------------------------------------------------------ pomegranate: lying, with a crown of five teeth. Three bodies in one place: the whole fruit, whose cut
# is a picture; its empty rind with low crooked ribs where the walls were; and its seeds, each a closed body. The game changes from the first to the other two when somebody knocks on it
class Shell:
    """grids of places, closed round their width; each has its own part of the sheet"""
    def __init__(self):
        self.v, self.n, self.w, self.t = np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 2)), np.zeros((0, 3), int)

    def uv(self):
        return self.w

    def grid(self, P, spot, inwards=False):
        """P: rows of places round the width; first and last row are one place each. spot: left top right bottom on the sheet"""
        m, k = P.shape[:2]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1).mean(1))])
        run /= run[-1]
        Q = np.concatenate([P, P[:, :1]], 1)
        N = np.zeros_like(P)
        t = []
        for i in range(m - 1):
            for j in range(k):
                q = P[i, j], P[i, (j + 1) % k], P[i + 1, (j + 1) % k], P[i + 1, j]
                g = np.cross(q[2] - q[0], q[1] - q[3])
                for a, b in ((i, j), (i, (j + 1) % k), (i + 1, (j + 1) % k), (i + 1, j)):
                    N[a, b] += g
                a, b, c, d = i * (k + 1) + j, i * (k + 1) + j + 1, (i + 1) * (k + 1) + j + 1, (i + 1) * (k + 1) + j
                if i > 0:
                    t.append((a, b, c))
                if i < m - 2:
                    t.append((a, c, d))
        N[0], N[-1] = N[0].sum(0), N[-1].sum(0)
        t = np.array(t)
        v = Q.reshape(-1, 3)
        q = v[t]
        out = np.einsum('ij,ij->i', q[:, 0] - v.mean(0), np.cross(q[:, 1] - v.mean(0), q[:, 2] - v.mean(0))).sum() > 0
        if out == inwards:
            t = t[:, ::-1]
        g = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        N = np.concatenate([N, N[:, :1]], 1).reshape(-1, 3)
        N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-12)
        if np.einsum('ij,ij->i', g, N[t[:, 0]]).sum() < 0:
            N = -N
        x0, y0, x1, y1 = spot
        w = np.stack(np.broadcast_arrays(x0 + (x1 - x0) * np.arange(k + 1) / k, (y0 + (y1 - y0) * run)[:, None]), -1).reshape(-1, 2)
        self.t = np.concatenate([self.t, t + len(self.v)])
        self.v, self.n, self.w = np.concatenate([self.v, v]), np.concatenate([self.n, N]), np.concatenate([self.w, w])
        return run


WALLS = lambda a: np.abs(way(a, .3 + np.round((a - .3) / (2 * np.pi / 5)) * 2 * np.pi / 5)) / (np.pi / 5)      # 0 on one of the five walls .. 1 between two


# the same rooms as in game/cutting/rooms.gdshaderinc: crooked, each of another size. Five even ribs looked like a wheel
ROOM = np.array([(.09, -.07, .03), (.72, .16, .16), (.22, .66, .32), (-.52, .52, -.04), (-.70, -.20, .24), (-.10, -.72, .18), (.42, .40, -.56), (-.26, .24, -.76),
                 (-.36, -.44, -.50), (.56, -.44, -.30), (.02, -.12, .78)])


def from_wall(p):
    """how far a place is from the nearest wall between two rooms, 1 is as far as the fruit is wide; where three rooms meet there is none"""
    d = np.sort(np.linalg.norm(p[..., None, :] - ROOM, axis=-1), axis=-1)
    return (d[..., 1] - d[..., 0]) / 2 + .10 * step(.16, .02, d[..., 2] - d[..., 0])


def spread(n, seed, box, ok, rounds=60):
    """so many places, all about as far from each other"""
    r = np.random.default_rng(seed)
    pool = r.uniform(*box, (60000, len(box[0])))
    pool = pool[ok(pool)]
    p = pool[:n].copy()
    for _ in range(rounds):
        near = np.argmin(((pool[:, None] - p[None]) ** 2).sum(-1), 1)
        for i in range(n):
            if (near == i).any():
                p[i] = pool[near == i].mean(0)
    return p


def pomegranate():
    K = 20
    R0 = .0385
    a = turn(K)
    # from its bottom to the crown, down inside the crown, and closed there
    prof = [(-.0362, 0), (-.0364, .0050), (-.0345, .0140), (-.0285, .0245), (-.0190, .0328), (-.0070, .0378), (.0060, .0385), (.0180, .0345), (.0275, .0262), (.0335, .0168),
            (.0365, .0112), (.0410, .0098), (.0470, .0118), (.0528, .0152), (.0520, .0128), (.0450, .0086), (.0405, .0060), (.0402, 0)]
    OUTER = 10                                                                    # rows of the body itself, the rest is the crown
    five = lambda w: .5 + .5 * np.cos(5 * (w - .3))
    P = []
    for i, (z, r) in enumerate(prof):
        body = i < OUTER
        rr = r * (1 + (.018 * np.cos(5 * (a - .3) + np.pi) + .010 * np.sin(2 * a + z * 40)) * (1 if body else 0))
        zz = np.full(K, z)
        if i in (13, 14):                                                         # five teeth, none like the other
            tooth = five(a) ** .8 * (1 + .22 * np.sin(a * 2 + 1))
            zz = zz - .0085 * (1 - tooth)
            rr = rr * (.90 + .14 * tooth)
        P.append(np.stack([np.cos(a) * rr, np.sin(a) * rr, zz], -1))
    P = np.array(P)
    lean = lambda z: np.array([.0022 * np.sin(z * 34 + .5), .0014 * np.sin(z * 40)])
    P[..., 0] += .0022 * np.sin(P[..., 2] * 34 + .5)
    P[..., 1] += .0014 * np.sin(P[..., 2] * 40)
    low = P[..., 1].min()
    P[..., 1] -= low
    whole = Shell()
    SKIN = (.5 / S, 1.5 / S, 1 - .5 / S, .5 - 1.5 / S)
    run = whole.grid(P, SKIN)
    Rz = lambda z: np.interp(z, [q[0] for q in prof[:OUTER + 1]], [q[1] for q in prof[:OUTER + 1]])
    L0, L1 = -.0364, .0365
    spine = [np.append(lean(z) - [0, low], max(Rz(np.clip(z, -.0350, .0345)), .0125)) for z in np.linspace(L0, L1, 16)]

    # the rind: the same outside, and a room with ribs that reach in from the wall
    KI = 40
    ai = turn(KI)
    rind = Shell()
    rind.grid(P, SKIN)
    I, ribs = [], []
    zs = [-.0322, -.0320, -.0285, -.0215, -.0110, .0015, .0130, .0215, .0270, .0292, .0294]
    for i, z in enumerate(zs):
        r = (Rz(z) - .0042) * (0 if i in (0, 10) else .55 if i in (1, 9) else 1)
        n = np.stack([np.cos(ai) * r / R0, np.sin(ai) * r / R0, np.full(KI, (z - (L0 + L1) / 2) / ((L1 - L0) / 2))], -1) * .92
        rib = np.clip(1 - from_wall(n) / .105, 0, 1) ** .8 * step(.80, .35, abs(i - 5) / 5)          # none at its two ends: four of them could meet there
        ribs.append(rib)
        r = r * (1 - .27 * rib) * (1 + .02 * np.sin(ai * 7 + z * 200))
        q = np.stack([np.cos(ai) * r, np.sin(ai) * r, np.full(KI, z)], -1)
        q[:, :2] += lean(z) - [0, low]
        I.append(q)
    room_run = rind.grid(np.array(I), (.508, .508, .992, .992), True)

    # the seeds: packed between the walls, their thin ends towards the wall they grew on
    def free(p):
        w, r = np.arctan2(p[:, 1], p[:, 0]), np.hypot(p[:, 0], p[:, 1])
        side = np.sin(np.clip(WALLS(w), 0, 1) * np.pi / 5) * r
        most = np.interp(p[:, 2], [-.030, .0265], [1, 1]) * (Rz(p[:, 2]) - .0082)
        return (r < most) & (side > .0036) & (r > .0085) & (p[:, 2] > -.0280) & (p[:, 2] < .0245)
    at_ = spread(92, 4, ([-R0, -R0, -.030], [R0, R0, .027]), free)
    seeds = Shell()
    r = np.random.default_rng(3)
    for q in at_:
        d = np.append(q[:2], .35 * q[2])
        d /= np.linalg.norm(d)
        d += r.normal(size=3) * .22
        d /= np.linalg.norm(d)
        x = np.cross(d, [0, 0, 1.0])
        x /= np.linalg.norm(x)
        y = np.cross(d, x)
        big = r.uniform(.90, 1.10)
        c = np.append(q[:2] + lean(q[2]) - [0, low], q[2])
        G = []
        w = turn(5) + r.uniform(0, 6)
        for t, wide in ((-.0064, 0), (-.0036, .0039), (.0018, .0049), (.0058, 0)):
            rr = wide * big * (1 + .10 * np.cos(2 * w + 1))
            G.append(c + d * t * big + np.outer(np.cos(w) * rr, x) + np.outer(np.sin(w) * rr, y))
        seeds.grid(np.array(G), (.762, .762, .988, .988))           # not where the stalks have their colour: those are no bodies of their own

    # skin: a photo of a real one; darker and dry towards the crown
    on = lum(raw('food_pomegranate-skin')) > .10
    on[:480, :140] = False
    on = ndimage.binary_erosion(on, iterations=8).astype(float)
    c = quilt(read(folder('food_pomegranate-skin')), (.02, .02, .98, .98), 512, 256, 96, 5, on)
    T, A = around()
    Z = np.interp(T, run, [q[0] for q in prof])
    in_crown = step(run[OUTER - 1], run[OUTER], T)
    g = lum(c)
    g = (g - g.mean()) / g.std()
    c = c * [.92, .80, .74]
    c = mix(c, hexc('#8a4a22') * L3(.85 + .14 * g), L3(step(.020, .036, Z + .004 * g + .003 * np.sin(A * 5)) * .55 * (T < run[OUTER])))
    dry = mix(hexc('#4c2a17'), hexc('#a0683a'), L3(step(-1.8, 1.8, g + .8 * np.sin(A * 15 + g))))
    c = mix(c, dry, L3(in_crown * .80))
    c = mix(c, hexc('#2e1a10'), L3(step(run[14], run[16], T) * .85))
    c = mix(c, hexc('#7a5a34'), L3(step(run[2], 0, T) * .7))
    skin = size(c, S, S // 2)

    # the cut: red seeds in five rooms, thin pale walls, a pale rind
    n = 512
    X, Y, s, w = raster(1.06, n)
    v = at(fine('food_flour-close', 14), 60 + X * 190, 300 + Y * 190)
    v = (v - v.mean()) / v.std()
    pith = mix(hexc('#c9b98a'), hexc('#ece0b6'), L3(step(-2.0, 1.8, v)))
    wall = WALLS(w + .05 * np.sin(s * 9))
    near_wall = np.sin(np.clip(wall, 0, 1) * np.pi / 5) * s
    room = (s < .875 + .012 * np.sin(w * 11)) & (near_wall > .030 + .014 * np.sin(s * 12 + 1)) & (s > .13)
    pts = spread(74, 8, ([-1, -1], [1, 1]), lambda p: (np.hypot(p[:, 0], p[:, 1]) < .80) & (np.hypot(p[:, 0], p[:, 1]) > .20) &
                 (np.sin(np.clip(WALLS(np.arctan2(p[:, 1], p[:, 0]) + .05 * np.sin(np.hypot(p[:, 0], p[:, 1]) * 9)), 0, 1) * np.pi / 5) * np.hypot(p[:, 0], p[:, 1]) > .085))
    wx, wy = X + .012 * np.sin(Y * 31), Y + .012 * np.sin(X * 29)
    d = np.sqrt((wx[..., None] - pts[:, 0]) ** 2 + (wy[..., None] - pts[:, 1]) ** 2)
    two = np.partition(d, 1, axis=-1)[..., :2]
    who = d.argmin(-1)
    rim = (two[..., 1] - two[..., 0]) / 2                                         # 0 where two seeds touch
    luck = r.uniform(size=74)[who]
    e = two[..., 0]
    seed_ = mix(hexc('#7d0c18'), hexc('#b81c28'), L3(step(0, .055, rim) * (.55 + .45 * luck)))
    seed_ = mix(seed_, hexc('#d5404a'), L3(step(.030, .070, rim) * .55))
    turn_ = np.arctan2(pts[who, 1], pts[who, 0])
    qx = (wx - pts[who, 0]) * np.cos(turn_) + (wy - pts[who, 1]) * np.sin(turn_)
    qy = -(wx - pts[who, 0]) * np.sin(turn_) + (wy - pts[who, 1]) * np.cos(turn_)
    seed_ = mix(seed_, hexc('#e3a592'), L3(step(1.25, .75, np.hypot(qx / .042, qy / .024)) * .62))      # the hard pip in each
    seed_ = mix(seed_, hexc('#f0b7ae'), L3(step(1.1, .6, np.hypot((qx + .028) / .016, (qy + .030) / .014)) * .7))
    seed_ = mix(seed_, hexc('#4a0710'), L3(step(.016, .002, rim) * .75))
    k = np.where(room[..., None] & (e < .125)[..., None], seed_, mix(pith, hexc('#d9a58e'), L3(step(.17, .12, e) * room * .7)))
    k = mix(k, hexc('#d8c48c'), L3(step(.885, .915, s)))
    k = mix(k, hexc('#8c1f1c'), L3(step(.950, .975, s)))
    cut = size(k, 128, 128)

    def seed_skin(sheet):
        m = 60
        yy, xx = np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 1, m, endpoint=False), indexing='ij')
        q = mix(hexc('#8f0f1c'), hexc('#c02331'), L3(step(.1, .8, yy + .16 * np.cos(xx * 2 * np.pi * 2))))
        q = mix(q, hexc('#dd8c80'), L3(step(.22, .02, yy) * .8))                      # where it was grown on
        q = mix(q, hexc('#ee9a96'), L3(step(.13, .04, np.hypot(way(xx * 2 * np.pi, 1.3) / 5.0, (yy - .62) * .8)) * .8))
        q = mix(q, hexc('#5c0812'), L3(step(.80, 1.0, yy) * .6))
        sheet[194:194 + m, 194:194 + m] = q
        return sheet

    # the empty rind: its cut is pale all through, its room has a small hollow for every seed that was in it
    kr = mix(pith, hexc('#d8c48c'), L3(step(.885, .915, s) * .6))
    kr = mix(kr, hexc('#8c1f1c'), L3(step(.950, .975, s)))

    def inner(sheet):
        m = 124
        yy, xx = np.meshgrid(np.linspace(0, 1, m), np.linspace(0, 1, m, endpoint=False), indexing='ij')
        f = at(fine('leather_wrinkled', 12), xx * 512, yy * 330)
        q = mix(hexc('#c4b17c'), hexc('#ebdfb4'), L3(step(.75, 1.25, f)))
        gx, gy = xx * 25, yy * 13
        row = np.floor(gy)
        cx = np.floor(gx + .5 * (row % 2))
        ux, uy = gx + .5 * (row % 2) - cx - .5, gy - row - .5
        dent = np.hypot(ux, uy)
        rib = at(np.array(ribs)[:, :], xx * KI, np.clip(np.interp(yy, room_run, np.arange(len(zs))), 0, len(zs) - 1.001))
        there = step(.45, .10, rib) * step(.0, .12, yy) * step(1.0, .9, yy)
        q = mix(q, hexc('#a98a52'), L3(step(.50, .36, dent) * there * .55))
        q = mix(q, hexc('#b0523f'), L3(step(.16, .05, dent) * there * .65))
        q = mix(q, hexc('#c98f72'), L3(step(.4, 1., rib) * .18))
        sheet[130:130 + m, 130:130 + m] = q * L3(.86 + .14 * step(0, .3, yy) * step(1, .7, yy))
        return sheet
    whole.touch = seed_skin
    rind.touch = inner
    write('Pomegranate', whole, skin, cut, (L0, L1, spine))
    write('Pomegranate_Rind', rind, skin, size(kr, 128, 128), (L0, L1, spine))
    write('Pomegranate_Seeds', seeds, skin, cut, (L0, L1, spine))
    os.remove(os.path.join(OUT, 'pomegranate_seeds.png'))                         # they are on the sheet of the whole one


cucumber()
aubergine()
pomegranate()
glb.save(os.path.join(OUT, 'salad.glb'))
print('\n'.join(notes))

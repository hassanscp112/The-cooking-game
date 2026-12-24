"""The gnomes: pointed hats with only darkness under them, boots, hands like little roots, and their own tub.
    python3 tools/travelers/gnomes.py game/assets/travelers [--quick]"""
from kit import *

OUT = sys.argv[1]
V3 = lambda *a: np.array(a, float)
C = {k: hexc(v) for k, v in dict(green='#3b4230', green2='#23291d', rust='#5a3524', rust2='#33201a', slate='#434a50', slate2='#24292d', mud='#33291d', black='#030303',
                                  thread='#8d7a52', cord='#6b5a3b', moss='#454c22', root='#6d5a43', root2='#3a2d20', leather='#4a3424', leather2='#231811', sole='#17110c',
                                  wood='#5d4732', wood2='#33261a', iron='#33302d', rusty='#5c3a24', wax='#b3a37c', shell='#7a6040', slug='#5b5547', key='#4a3a2c', mush='#6b5138').items()}


# ------------------------------------------------------------ hats
def along(points, t):
    """a soft curve through the points"""
    P = np.asarray(points, float)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P[:, :3], axis=0), axis=1))])
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(s / s[-1], P)(t)


class Hat:
    def __init__(self, path, brim, folds, droop, lean, seed):
        self.path, self.brim, self.folds, self.droop, self.lean, self.seed = path, brim, folds, droop, lean, seed
        t = np.linspace(0, 1, 6)
        c = along(path, t)[:, :3]
        self.b = Bones()
        for i in range(5):
            self.b.add(f'H{i}', f'H{i - 1}' if i else None, c[i], c[i + 1], up=(0, 0, 1))
        self.c = c

    def frame(self, t):
        q = along(self.path, t)
        d = along(self.path, np.clip(t + .01, 0, 1))[:, :3] - along(self.path, np.clip(t - .01, 0, 1))[:, :3]
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        x = np.cross(d, V3(0, 0, 1))
        x /= np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-6)
        return q[:, :3], q[:, 3], d, x, np.cross(x, d)

    def at(self, u, v):
        a = u * 2 * np.pi
        lip = .13                                                    # the first bit of v runs from inside round the edge
        t = np.clip((v - lip) / (1 - lip), 0, 1)
        c, r, d, x, z = self.frame(t)
        k = np.clip(v / lip, 0, 1)
        g = self.seed
        wave = np.sin(a * 3 + g) * .7 + np.sin(a * 5 + g * 2.1) * .45 + np.sin(a * 2 - g) * .5
        flare = self.brim * np.exp(-t * 9)
        rr = r + flare
        low = np.exp(-t * 7)
        fold = (.42 * np.sin(a * 6 + 9 * t + g) + .3 * np.sin(a * 9 - 14 * t + g * 1.7)) * np.clip(r / 9, .15, 1) * (1 - low * .5)
        crump = sum(w * np.exp(-((t - m) / .022) ** 2) for m, w in self.folds) + sum(-w * .75 * np.exp(-((t - m - .034) / .02) ** 2) for m, w in self.folds)
        crump = crump * (1 + .55 * np.sin(a * 2 + g * 3) + .25 * np.sin(a * 5))
        rr = np.maximum(rr + fold + crump, .25)
        inner = v < lip
        rr = np.where(inner, rr - 1.9 * np.cos(k * np.pi / 2) - .0, rr)
        y = np.where(inner, 2.2 * (1 - np.sin(k * np.pi / 2)) - .55 * np.sin(k * np.pi), 0)
        dy = y - self.droop * low * (.55 + .45 * np.sin(a + self.lean)) + wave * low * .9
        return c + x * (np.cos(a) * rr)[:, None] + z * (np.sin(a) * rr)[:, None] + V3(0, 1, 0) * dy[:, None]

    def weights(self, v):
        lip = .13
        t = np.clip((v - lip) / (1 - lip), 0, 1) * 5
        w = np.zeros((len(v), 5))
        for i in range(5):
            w[:, i] = np.maximum(0, 1 - np.abs(t - (i + .5)))
        w[t < .5] = [1, 0, 0, 0, 0]
        w[t > 4.5] = [0, 0, 0, 0, 1]
        return four(w / w.sum(1, keepdims=True))

    def spot(self, a, t, out=0.):
        """a place on the cloth, and which way is out"""
        lip = .13
        v = lip + t * (1 - lip)
        f = lambda A, T: self.at(np.array([A / (2 * np.pi)]), np.array([T]))[0]
        p = f(a, v)
        n = unit(np.cross(f(a + .05, v) - f(a - .05, v), f(a, v + .01) - f(a, v - .01)))
        if n @ (p - self.frame(np.array([t]))[0][0]) < 0:
            n = -n
        return p + n * out, n


HATS = dict(
    Elder=Hat([(0, 0, 0, 12.6), (0, 9, 0, 11.0), (0, 19, .6, 8.6), (.6, 28, 2.2, 6.4), (2.2, 35, 6.6, 4.5), (4.2, 36.2, 12.6, 3.0), (5.2, 31.5, 17.6, 1.9), (5.2, 25, 19.2, .5)],
              4.6, ((.47, 1.0), (.60, .9), (.72, .5)), 2.4, 2.0, 1.),
    Wide=Hat([(0, 0, 0, 14.2), (0, 6, 0, 12.6), (-.6, 12.5, -.4, 9.8), (-2.4, 18.4, -.8, 6.6), (-6.2, 21.6, -.4, 4.1), (-10.2, 20.2, .8, 2.5), (-12.2, 16.2, 1.6, .5)],
             5.4, ((.36, 1.2), (.53, 1.1)), 3.0, 4.2, 2.6),
    Tall=Hat([(0, 0, 0, 10.6), (0, 11, 0, 9.4), (.2, 23, -1.0, 7.0), (1.6, 34, -1.6, 5.0), (.6, 44, .2, 3.2), (2.6, 51, 2.4, 1.7), (2.2, 55, 3.4, .45)],
             4.0, ((.30, .9), (.44, 1.0), (.62, .8), (.74, .6)), 1.8, .6, 4.4))
TINT = dict(Elder=('green', 'green2'), Wide=('rust', 'rust2'), Tall=('slate', 'slate2'))


def paint_hat(name):
    h = HATS[name]
    hi, lo = C[TINT[name][0]], C[TINT[name][1]]

    def paint(at):
        p, n, v = at['p'], at['n'], at['v']
        a = at['u'] * 2 * np.pi
        t = np.clip((v - .13) / .87, 0, 1)
        old = grey('leather_old', p, n, 31.)
        c = mix(lo, hi, step(.36, .60, old))
        c = surface('felt', p, n, 15., c, 1.6)
        c = mix(c, c * .45, step(.55, .42, grey('blotch', p, n, 24.)) * .7)           # stains
        up = step(.1, .8, n[..., 1])
        c = c * (.72 + .5 * up)[:, None]                                                # sun and rain have bleached the top
        mud = step(.13, .0, t + .16 * (old - .5))
        c = mix(c, surface('leather_old', p, n, 12., C['mud'], 1.2), mud * .85)
        # a cord round it
        k = np.abs(t - .135 - .008 * np.sin(a * 2))
        cord = step(.020, .014, k)
        c = mix(c, C['cord'] * (.55 + .5 * (np.sin(a * 46 + t * 260) > 0))[:, None], cord)
        c = c * (1 - .5 * step(.034, .020, k) * (1 - cord))[:, None]
        # the seam up the back and big stitches over it
        da = (a - 1.9 + np.pi) % (2 * np.pi) - np.pi
        c = c * (1 - .55 * step(.05, .015, np.abs(da)) * step(.16, .2, t))[:, None]
        st = step(.17, .13, np.abs(da)) * (np.abs((t * 26) % 1 - .5) < .14) * step(.18, .2, t) * step(.86, .8, t)
        c = mix(c, C['thread'] * .75, st)
        if name == 'Elder':
            q = np.maximum(np.abs(((a - 4.6 + np.pi) % (2 * np.pi) - np.pi)) * 2.1, np.abs(t - .27) * 9)
            pa = surface('burlap', p, n, 9., hexc('#5a4a33'), 1.2)
            c = mix(c, pa, step(.86, .80, q))
            c = mix(c, C['thread'], step(.09, .05, np.abs(q - .92)) * (np.sin(a * 34 + t * 170) > .2))
        if name == 'Wide':
            m = step(.44, .60, grey('blotch', p, n, 21.) + .35 * (n[..., 1] - .55))
            c = mix(c, surface('moss', p, n, 11., C['moss'], 1.4), m * step(.05, .2, t))
        if name == 'Tall':
            q = np.maximum(np.abs(((a - 4.2 + np.pi) % (2 * np.pi) - np.pi)) * 1.7, np.abs(t - .47) * 11)
            c = mix(c, surface('linen', p, n, 8., hexc('#4e4636'), 1.3), step(.8, .74, q))
            c = mix(c, C['thread'], step(.09, .05, np.abs(q - .87)) * (np.sin(a * 26 + t * 190) > .1))
        fold = np.clip((n * (p - h.frame(t)[0])).sum(-1) / np.maximum(np.linalg.norm(p - h.frame(t)[0], axis=-1), 1e-6), 0, 1)
        c = c * (.42 + .58 * fold ** 1.5)[:, None]
        return mix(c, C['black'], step(.115, .07, v))                                   # inside: nothing
    return paint


def dark(name):
    """what is under the hat"""
    h = HATS[name]
    r = h.path[0][3] + h.brim - 2.5
    prof = [(0, -3.4), (r * .35, -3.0), (r * .66, -1.9), (r * .90, .2), (r * .97, 2.4)]
    v, t = turned(prof, 14)
    return v, t[:, ::-1] if normals_from(v, t)[0][1] > 0 else t


# ------------------------------------------------------------ hand, boot, foot
def crooked(a, b, n, amp, seed):
    g = np.random.default_rng(seed)
    t = np.linspace(0, 1, n)[:, None]
    P = V3(*a) + (V3(*b) - V3(*a)) * t
    P[1:-1] += g.normal(size=(n - 2, 3)) * amp
    return P


FING = [crooked((-1.7, .2, -1.6), (-2.7, -.3, -7.4), 4, .28, 3), crooked((0, .5, -2.0), (.2, 0, -8.4), 4, .28, 5), crooked((1.6, .2, -1.6), (2.7, -.4, -7.0), 4, .28, 8)]
THUMB = crooked((-1.6, -.2, .4), (-5.0, -.9, -2.7), 4, .22, 9)
ARM = crooked((0, 0, .4), (.6, -.4, 15.0), 6, .35, 11)


def hand_f(p):
    d = ellipsoid(p, (0, 0, -.4), (2.25, 1.15, 2.2))
    for i in range(len(ARM) - 1):
        d = smin(d, cone(p, ARM[i], ARM[i + 1], .92 + .1 * (i % 2), .86 + .1 * ((i + 1) % 2)), .7)
    for f in FING + [THUMB]:
        for i in range(3):
            r0, r1 = (.74, .60, .52, .16)[i], (.74, .60, .52, .16)[i + 1]
            d = smin(d, cone(p, f[i], f[i + 1], r0, r1), .28)
            d = smin(d, sphere(p, f[i], r0 * 1.22), .25)
    d = smin(d, cone(p, ARM[2], ARM[2] + V3(1.9, .7, -.6), .34, .12), .3)             # a side shoot
    d = smin(d, cone(p, ARM[4], ARM[4] + V3(-1.5, 1.0, .4), .3, .1), .3)
    return d


HB = Bones()
HB.add('Hand', None, (0, 0, 0), (0, 0, -1))
HB.add('Finger1', 'Hand', (0, .3, -1.7), (0, .2, -5))
HB.add('Finger2', 'Finger1', (0, .2, -4.3), (0, -.2, -8))
HB.add('Thumb', 'Hand', THUMB[0], THUMB[2])


def boot_f(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    foot = smin(ellipsoid(p, (0, 2.5, -2.6), (2.75, 2.5, 5.0)), ellipsoid(p, (0, 2.6, 1.2), (2.5, 2.7, 2.9)), 1.2)
    toe = smin(cone(p, (0, 1.9, -6.0), (0, 2.8, -9.4), 1.65, .95), cone(p, (0, 2.8, -9.4), (.2, 5.0, -10.4), .95, .45), .6)
    d = smin(foot, toe, .9)
    leg = cone(p, (0, 3, 1.3), (0, 11.0, 1.7), 2.65, 3.1) + .16 * np.sin(y * 2.3 + np.sin(np.arctan2(z - 1.4, x) * 2) * 1.2) * step(4, 6, y)
    d = smin(d, leg, 1.1)
    cuff = np.maximum(cone(p, (0, 9.2, 1.6), (0, 11.4, 1.75), 3.45, 3.75), np.abs(y - 10.2 - .25 * np.sin(np.arctan2(z - 1.6, x) * 3)) - 1.25)
    d = smin(d, cuff, .15)
    d = np.maximum(d, y - 11.35 - .3 * np.sin(np.arctan2(z - 1.6, x) * 2 + 1))
    d = np.maximum(d, -cone(p, (0, 5.4, 1.5), (0, 13, 1.75), 1.9, 2.75))                 # empty inside
    sole = np.maximum(smin(ellipsoid(p, (0, .55, -3.0), (3.1, 6, 6.1)), ellipsoid(p, (0, .55, 1.6), (2.85, 6, 3.1)), 1.0), np.abs(y - .55) - .55)
    heel = box(p, (0, .4, 2.6), (2.3, .95, 1.6), .3)
    d = np.minimum(np.maximum(d, .5 - y), np.minimum(sole, np.maximum(heel, -y - .0)))
    strap = np.abs(np.linalg.norm((p - V3(0, 4.6, -.6)) * [1, 1, .9], axis=-1) - 3.6)
    return d


def foot_f(p):
    d = ellipsoid(p, (0, 1.5, -1.0), (2.2, 1.45, 3.0))
    d = smin(d, cone(p, (0, 1.6, .9), (.3, 7, 1.4), 1.35, 1.05), .9)
    d = smin(d, cone(p, (.3, 7, 1.4), (-.2, 14, 1.5), 1.1, 1.0), .5)
    for f in TOES:
        for i in range(3):
            r0, r1 = (.85, .68, .6, .2)[i], (.85, .68, .6, .2)[i + 1]
            d = smin(d, cone(p, f[i], f[i + 1], r0, r1), .3)
            d = smin(d, sphere(p, f[i], r0 * 1.16), .25)
    return d


TOES = [crooked((-1.7, 1.2, -2.4), (-4.2, .5, -6.2), 4, .2, 1), crooked((-.5, 1.4, -3.2), (-1.2, .5, -8.4), 4, .22, 2), crooked((.8, 1.3, -3.0), (1.8, .5, -7.8), 4, .22, 4),
        crooked((1.8, 1.1, -2.0), (4.4, .45, -5.2), 4, .2, 6)]
FB = Bones()
FB.add('Foot', None, (0, 1.5, 0), (0, 1.5, -1))
FB.add('Toe1', 'Foot', (0, 1.3, -2.8), (0, 1, -6))
FB.add('Toe2', 'Toe1', (0, 1.0, -5.2), (0, .6, -8))


def paint_root(at):
    p, n, ao = at['p'], at['n'], at['ao']
    g = grey('bark', p[..., [0, 2, 1]], n[..., [0, 2, 1]], 11.)
    c = mix(C['root2'], C['root'], step(.36, .62, g))
    c = surface('bark', p[..., [0, 2, 1]], n[..., [0, 2, 1]], 7., c, 1.2)
    ring = np.abs((p[..., 2] * .55 + .3 * np.sin(p[..., 0] * 1.4)) % 1 - .5)
    c = c * (1 - .38 * step(.10, .03, ring))[:, None]
    tip = step(-5.2, -8.2, p[..., 2])
    c = mix(c, C['root2'] * .6, tip * .7)
    return c * (.25 + .75 * ao)[:, None]


def paint_boot(at):
    p, n, ao = at['p'], at['n'], at['ao']
    x, y, z = p.T
    c = mix(C['leather2'], C['leather'], step(.36, .62, grey('leather_old', p, n, 13.)))
    c = surface('leather', p, n, 9., c, 1.3)
    a = np.arctan2(z - 1.6, x)
    cr = np.abs((y * .55 + .25 * np.sin(a * 2)) % 1 - .5)
    c = c * (1 - .4 * step(.12, .04, cr) * step(4.4, 6, y) * step(9, 8, y))[:, None]
    seam = step(.22, .10, np.abs(y - 3.6 - .22 * np.maximum(0, -z - 4))) * step(.0, -1, z)
    c = mix(c, C['thread'] * .7, seam * (np.sin(z * 7 + x * 7) > .1))
    lace = step(.40, .25, np.abs(np.abs((y * .8) % 2 - 1) * 2.4 - 1.2 - np.abs(x) * 0 - x)) * step(-1.2, -1.6, z) * step(4.6, 5.0, y) * step(9.0, 8.6, y) * step(1.6, 1.3, np.abs(x))
    c = mix(c, C['cord'], lace)
    mud = step(3.0, .6, y + 2.4 * (grey('blotch', p, n, 9.) - .5))
    c = mix(c, surface('leather_old', p, n, 7., C['mud'] * 1.15, 1.3), mud * .85)
    c = mix(c, C['sole'], step(1.15, 1.0, y) * .8)
    r = np.linalg.norm(p[..., [0, 2]] - [0, 1.65], axis=-1)
    c = mix(c, C['black'], step(.2, -.2, (n[..., 0] * x + n[..., 2] * (z - 1.65)) / np.maximum(r, .1)) * step(5, 6.5, y) * step(3.2, 2.9, r))
    return c * (.25 + .75 * ao)[:, None]


# ------------------------------------------------------------ the tub
STAVES, HIGH = 18, 30.


def tub():
    g = np.random.default_rng(5)
    parts = []
    for i in range(STAVES):
        a0, a1 = (i - .5) / STAVES * 2 * np.pi, (i + .5) / STAVES * 2 * np.pi
        off, top = g.uniform(-.28, .28), HIGH + g.uniform(-.7, .5)
        grip = i in (0, STAVES // 2)
        if grip:
            top = HIGH + 7.5
        hs = [0, 9, 20, top] if not grip else [0, 9, 20, 29.5, top]
        R = lambda h: 32.0 + 4.6 * np.sin(np.clip(h / 34, 0, 1.2) * 1.35) + off
        V = []
        for k, h in enumerate(hs):
            m = (a0 + a1) / 2
            w = .5 if not (grip and k == 4) else .33
            for r, s in ((R(h), -w), (R(h), w), (R(h) - 2.3, w), (R(h) - 2.3, -w)):
                a = m + s * (a1 - a0)
                V.append((np.cos(a) * r, h, np.sin(a) * r))
        V = np.array(V)
        F = []
        for k in range(len(hs) - 1):
            for q in range(4):
                A, B_, C_, D = k * 4 + q, k * 4 + (q + 1) % 4, k * 4 + 4 + (q + 1) % 4, k * 4 + 4 + q
                F += [[A, C_, B_], [A, D, C_]]
        t = (len(hs) - 1) * 4
        F += [[t, t + 2, t + 1], [t, t + 3, t + 2], [0, 1, 2], [0, 2, 3]]
        # sharp edges: every triangle its own points
        F = np.array(F)
        parts.append((V[F].reshape(-1, 3), np.arange(len(F) * 3).reshape(-1, 3), i))
    v, t = turned([(31.5, 3.2), (0, 3.2)], STAVES)
    if normals_from(v, t)[0][1] < 0:
        t = t[:, ::-1]
    parts.append((v, t, 30))
    return parts


def hard(parts, size, pad=2):
    """like lumps, but every face stays flat"""
    p = lumps(parts, size, pad)
    f = np.cross(p.v[p.t[:, 1]] - p.v[p.t[:, 0]], p.v[p.t[:, 2]] - p.v[p.t[:, 0]])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
    v, uv, i = p.v[p.t].reshape(-1, 3), p.uv[p.t].reshape(-1, 2), p.attrs['id'][p.t].reshape(-1)
    n = np.repeat(f, 3, 0)
    return Piece(v, n, uv, np.arange(len(v)).reshape(-1, 3), dict(p=v, n=n, id=i))


def hoops():
    out = []
    for h, tilt in ((6.5, .25), (22.5, -.35)):
        r = 32.0 + 4.6 * np.sin(h / 34 * 1.35) + .15
        v, t = turned([(r, -1.5), (r + .75, -1.35), (r + .95, 1.35), (r + .2, 1.5)], STAVES, (0, h, 0))
        if (normals_from(v, t)[STAVES] @ (v[STAVES] * [1, 0, 1])) < 0:
            t = t[:, ::-1]
        v = v + V3(0, 1, 0) * (tilt * np.cos(np.arctan2(v[:, 2], v[:, 0]) * 1 + h))[:, None]
        out.append((v, t, 0))
    return out


def paint_tub(at):
    p, n, i = at['p'], at['n'], np.round(at['id'])
    a = np.arctan2(p[..., 2], p[..., 0])
    r = np.linalg.norm(p[..., [0, 2]], axis=-1)
    flat = np.stack([a * 34 + i * 23.7, p[..., 1] + i * 11.3, np.zeros(len(p))], -1)
    floor = i > 29
    flat = np.where(floor[:, None], np.stack([p[..., 0], p[..., 2], p[..., 0] * 0], -1), flat)
    nn = np.zeros_like(n)
    nn[..., 2] = 1
    g = grey('planks', flat, nn, 37.)
    c = mix(C['wood2'], C['wood'], step(.34, .62, g))
    c = surface('planks', flat, nn, 37., c, 1.3)
    c = c * (.82 + .36 * ((i * 7.31) % 1))[:, None]
    wet = step(6., 1., p[..., 1] + 5 * (grey('blotch', flat, nn, 25.) - .5))
    c = mix(c, C['wood2'] * .5, wet * .6)
    inner = (n[..., 0] * np.cos(a) + n[..., 2] * np.sin(a) < -.5) | floor
    c = np.where(inner[:, None], c * .62, c)
    line = inner * step(1.6, .5, np.abs(p[..., 1] - 23.5 - 1.2 * np.sin(a * 3)))               # how high the last soup stood
    c = mix(c, hexc('#4a2d14'), line * .6 + inner * step(23, 21, p[..., 1]) * .35)
    top = step(.8, .95, n[..., 1]) * (~floor)
    c = mix(c, C['wood'] * 1.25, top * .5)
    mark = np.abs(np.abs(((a * STAVES / (2 * np.pi) + .5) % 1) - .5) - .5)
    c = c * (1 - .55 * step(.05, .015, mark) * (~floor))[:, None]
    hole = np.hypot((((a * STAVES / (2 * np.pi) + .5) % 1) - .5) * 12.5, (p[..., 1] - 33.4)) * ((i == 0) | (i == STAVES // 2)) + 99 * ~((i == 0) | (i == STAVES // 2))
    c = mix(c, C['black'], step(1.7, 1.4, hole))
    return c


def paint_hoop(at):
    p, n = at['p'], at['n']
    a = np.arctan2(p[..., 2], p[..., 0])
    flat = np.stack([a * 34, p[..., 1], a * 0], -1)
    nn = np.zeros_like(n)
    nn[..., 2] = 1
    c = mix(C['iron'], C['rusty'], step(.42, .60, grey('rust', flat, nn, 23.)))
    c = surface('rust', flat, nn, 23., c, 1.2)
    nail = np.hypot((a * 34 + 200) % 12 - 6, p[..., 1] - np.where(p[..., 1] > 14, 22.5, 6.5))
    return mix(c, C['black'] + .02, step(.75, .5, np.abs(nail - .7)) * .8)


# ------------------------------------------------------------ small things
def spoon_f(p):
    d = np.maximum(ellipsoid(p, (0, 0, 0), (3.1, 1.7, 4.0)), -ellipsoid(p, (0, 1.5, 0), (2.5, 2.2, 3.4)))
    d = np.maximum(d, p[..., 1] - .55)
    return smin(d, cone(p, (0, .1, 3.4), (.4, 1.4, 25), .95, 1.15), .8)


def paint_spoon(at):
    p, n, ao = at['p'], at['n'], at['ao']
    c = surface('planks', p[..., [0, 2, 1]], n[..., [0, 2, 1]], 21., C['wood'] * 1.15, 1.1)
    c = mix(c, C['wood2'] * .7, step(3, -2, p[..., 2]) * .55)
    return c * (.3 + .7 * ao)[:, None]


def extras(name):
    h = HATS[name]
    if name == 'Elder':                                                 # the key to something, on a string at the very tip
        tip = h.at(np.array([0.]), np.array([.985]))[0]
        q = tip + V3(0, -4.2, .3)
        P = [(*tube(np.array([tip + V3(0, .3, 0), tip + V3(.1, -1.6, .2), q]), .17, 4), 0)]
        a = np.linspace(0, 2 * np.pi, 9)
        P.append((*tube(q + np.stack([np.sin(a) * 1.25, -1.25 + np.cos(a) * 1.25, a * 0], -1), .34, 4, up=(0, 0, 1), caps=False), 1))
        P.append((*tube(np.array([q + V3(0, -2.4, 0), q + V3(0, -7.4, 0)]), .36, 5, up=(0, 0, 1)), 1))
        for y, w in ((-7.0, 1.7), (-5.7, 1.3)):
            P.append((*tube(np.array([q + V3(0, y, 0), q + V3(w, y, 0)]), .36, 4), 1))
        return P, 4
    if name == 'Wide':                                                  # a snail that has lived here for years
        p, n = h.spot(5.35, .34)
        s = unit(np.cross(n, V3(0, 1, 0)))
        u = unit(np.cross(s, n))
        P = []
        t = np.linspace(0, 1, 8)[:, None]
        body = p + n * .45 + s * (t - .45) * 7.2 + n * (.9 * np.clip(t - .78, 0, 1) * 4)
        P.append((*tube(body, [.12, .5, .72, .8, .8, .72, .62, .4], 6, up=n, squash=1.35), 2))
        for e in (-.45, .45):
            P.append((*tube(np.array([body[-1], body[-1] + n * 1.0 + s * .9 + u * e, body[-1] + n * 1.7 + s * 1.2 + u * e * 1.6]), [.17, .12, .2], 4), 2))
        c = p + n * 2.6 - s * .5
        th = np.linspace(0, 4.4 * np.pi, 26)
        r = .25 + 1.75 * (th / th[-1]) ** 1.3
        P.append((*tube(c + np.stack([np.cos(-th + 2.2) * r] * 3, -1) * s + np.stack([np.sin(-th + 2.2) * r] * 3, -1) * n + u * ((1 - th / th[-1]) * 1.1)[:, None], .22 + 1.05 * (th / th[-1]) ** 1.1, 6, up=u), 3))
        for a, tt, hh, rr in ((4.2, .055, 2.6, 1.5), (4.45, .04, 1.8, 1.0), (4.02, .035, 1.6, .9)):
            q, m = h.spot(a, tt)
            ax = unit(m + V3(0, 1.4, 0))
            P.append((*tube(np.array([q - ax * .3, q + ax * hh * .5 + m * .1, q + ax * hh]), [.34, .28, .24], 5), 4))
            P.append((*turned([(.05, 0), (rr * .6, -.1), (rr, -.3), (rr * .95, .15), (rr * .55, .75), (0, .95)], 8, q + ax * hh, ax), 5))
        return P, 1
    p, n = h.spot(4.72, .025)                                             # a candle stuck to the brim with its own wax
    p = p + V3(0, .1, 0) - n * .5
    wob = lambda a, i: 1 + .14 * np.sin(a * 3 + i * 1.7)
    v, t = turned([(2.6, -.5), (2.1, .25), (1.35, .7), (1.18, 2.2), (1.1, 5.2), (1.22, 6.0), (.8, 6.25), (.3, 5.9), (0, 5.9)], 9, p, (0, 1, 0), wob)
    P = [(v, t, 6)]
    for a, l in ((.5, 3.2), (2.6, 4.4), (4.4, 2.4)):
        o = V3(np.cos(a), 0, np.sin(a))
        P.append((*tube(np.array([p + o * 1.1 + V3(0, 5.8, 0), p + o * 1.38 + V3(0, 5.0, 0), p + o * 1.32 + V3(0, 5.6 - l, 0)]), [.2, .3, .42], 5), 6))
    P.append((*tube(np.array([p + V3(0, 5.8, 0), p + V3(.1, 6.9, 0)]), .11, 4), 7))
    h.flame = p + V3(.1, 6.8, 0)
    return P, 0


def paint_extra(at):
    p, n, i = at['p'], at['n'], np.round(at['id'])
    g = grey('leather_old', p, n, 6.)
    look = [C['cord'] * .8, None, None, None, C['mush'] * 1.1, None, None, C['black'] + .02]
    look[1] = surface('rust', p, n, 7., mix(C['iron'], C['key'], step(.4, .6, g)), 1.3)
    look[2] = surface('leather_old', p, n, 5., C['slug'], 1.4)
    look[3] = surface('horn', p, n, 5., mix(C['shell'] * .55, C['shell'], step(.38, .6, g)), 1.5)
    look[5] = surface('leather', p, n, 7., C['mush'] * .8, 1.0) * (.55 + .45 * step(-.4, .2, n[..., 1]))[:, None]
    look[6] = surface('flour', p, n, 6., C['wax'], 1.2) * (.7 + .3 * step(-.6, .4, n[..., 1]))[:, None]
    c = np.zeros((len(p), 3))
    for k, x in enumerate(look):
        c = np.where((i == k)[:, None], x, c)
    return c


def flame():
    v, t = turned([(0, -.2), (.52, .5), (.62, 1.1), (.36, 2.1), (0, 3.4)], 6)
    return v, t


def carrot():
    v, t = turned([(0, .45), (2.3, .45), (2.5, .1), (2.45, -.35), (0, -.45)], 11)
    return v, t


def paint_carrot(at):
    p, n = at['p'], at['n']
    im = np.asarray(Image.open(os.path.join(SCANS, 'carrot.png')).convert('RGB'), float) / 255.
    uv = np.clip(p[..., [0, 2]] / 5.2 + .5, 0, .999)
    c = im[(uv[..., 1] * 128).astype(int), (uv[..., 0] * 128).astype(int)] ** 1.25 * .82
    side = step(.8, .4, np.abs(n[..., 1]))
    return mix(c, hexc('#6e3312'), side)


# ------------------------------------------------------------ put together
paper = Paper(1024, 512)
g = Figure()
mat = g.material('Gnomes')
count = {}


def put(name, pc, skin=None):
    k, w = pc.w if pc.w else (None, None)
    g.add(name, pc.v * .01, pc.n, pc.uv, pc.t, mat, skin, k, w)
    count[name] = len(pc.t)


for i, name in enumerate(HATS):
    h = HATS[name]
    s = sheet(h.at, 22, 26, closed=True, inside=False)
    if (s.n * (s.v - h.frame(np.clip((s.attrs['v'] - .13) / .87, 0, 1))[0])).sum(1)[len(s.v) // 2:].mean() < 0:
        s = sheet(h.at, 22, 26, closed=True, inside=False, flip=True)
    s.w = h.weights(s.attrs['v'])
    paper.lay(s, i * 256, 0, 256, 256, paint_hat(name))
    parts, bone = extras(name)
    e = lumps(parts, 128)
    one_bone(e, bone)
    paper.lay(e, 768 + 64 * i, 448, 64, 64, paint_extra) if False else paper.lay(e, 640 + 128 * i, 384, 128, 128, paint_extra)
    d = lumps([(*dark(name), 0)], 64)
    one_bone(d, 0)
    d.uv = np.full_like(d.uv, .5) * [2 / 1024, 2 / 512] + [(1022) / 1024, 254 / 512]
    pc = Piece(*[None] * 4)
    V, N, U, T, K, W = join([s, e, d])
    pc = Piece(V, N, U, T, w=(K, W))
    put('Hat_' + name, pc, g.rig(h.b))
ha = solid(hand_f, (-8, -4, -11), (5, 4, 17), .30, 760, 256, 1.2, 2, 1.)
w = np.zeros((len(ha.v), 4))
z = ha.v[:, 2]
near_thumb = np.min([cone(ha.v, THUMB[i], THUMB[i + 1], .6, .5) for i in range(3)], 0) < np.minimum(.25, np.min([cone(ha.v, f[i], f[i + 1], .7, .5) for f in FING for i in range(3)], 0))
w[:, 2] = step(-3.7, -4.9, z)
w[:, 1] = step(-1.2, -2.3, z) * (1 - w[:, 2])
w[:, 0] = 1 - w[:, 1] - w[:, 2]
w[near_thumb] = [0, 0, 0, 1]
ha.w = four(w)
paper.lay(ha, 256, 256, 128, 128, paint_root)
put('Hand', ha, g.rig(HB))
fo = solid(foot_f, (-7, -2, -11), (7, 16, 5), .32, 620, 256, 1.2, 2, 1.)
z = fo.v[:, 2]
w = np.zeros((len(z), 3))
w[:, 2] = step(-4.6, -5.8, z)
w[:, 1] = step(-2.3, -3.4, z) * (1 - w[:, 2])
w[:, 0] = 1 - w[:, 1] - w[:, 2]
fo.w = four(w)
paper.lay(fo, 256, 384, 128, 128, paint_root)
put('Foot', fo, g.rig(FB))
bo = solid(boot_f, (-5, -2, -13), (5, 13, 7), .30, 640, 256, 1.6, 2, 1.)
paper.lay(bo, 768, 0, 256, 256, paint_boot)
put('Boot', bo)
tb = hard(tub(), 512, 1)
paper.lay(tb, 0, 256, 256, 256, paint_tub)
ho = lumps(hoops(), 256, 1)
paper.lay(ho, 384, 256, 128, 128, paint_hoop)
V = [np.concatenate(x) for x in ((tb.v, ho.v), (tb.n, ho.n), (tb.uv, ho.uv))]
g.add('Tub', V[0] * .01, V[1], V[2], np.concatenate([tb.t, ho.t + len(tb.v)]), mat)
count['Tub'] = len(tb.t) + len(ho.t)
sp = solid(spoon_f, (-5, -3, -6), (5, 4, 28), .34, 300, 128, 1.4, 1, 1.)
paper.lay(sp, 384, 384, 128, 128, paint_spoon)
put('Spoon', sp)
ca = lumps([(*carrot(), 0)], 64)
paper.lay(ca, 512, 256, 128, 128, paint_carrot)
put('Carrot', ca)
fl = lumps([(*flame(), 0)], 64)
put('Flame', fl)
paper.im[252:256, 1018:1024] = C['black']
paper.save(os.path.join(OUT, 'gnomes.png'))
g.save(os.path.join(OUT, 'gnomes.glb'))
json.dump(dict(flame=[round(float(x) * .01, 4) for x in HATS['Tall'].flame], hats={k: dict(r=round((h.path[0][3] + h.brim) * .01, 4)) for k, h in HATS.items()}),
          open(os.path.join(OUT, 'gnomes.json'), 'w'), separators=(',', ':'))
print(count, sum(count.values()))

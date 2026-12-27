"""The fish of the game: four sizes, headless and cleaned, and the big carp in two halves that fold open for masgouf.
    python make_fish.py SCANS_DIR OUT_DIR

The long side lies along z, the back is up, the tail at +z, the middle at zero. No fish has a head: the front end is a flat cut.
  Fish_Small, _Middle, _Big, _Large   one closed skin each, for the knife and for the water. uv.x -1 is a cut face
  Carp_Open                           what Carp_Fold is at the end: lying flat, for the knife to go on cutting
  Carp_Fold                           Fish_Big again, cut along the back: two halves with their insides.
                                      seafood/fold.gdshaderinc unfolds it; COLOR says how (r inner depth, g which half, b hinge height, a shade)
Pictures: fish_*.png (upper half skin, below left a steak, below right fins), carp_inside.png, carp_map.png (r seams between flakes, g ribs, b grain)
and carp_high.png (how the meat puffs up over the fire, see relief()).

Content rule: no head, no eye. Ribs slant like a feather. In a steak only the dark line is painted: with the pale one it would be a cross."""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import grade, read  # noqa
from sdfkit import Glb, hexc, picture, step  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
S = 256
scan = lambda n, crop=None, size=512: read(os.path.join(SCANS, n), crop, size)
lum = lambda c: c @ [.3, .59, .11]
mix = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
rough = lambda n, soft=24, crop=None, size=512: (lambda g: g / ndimage.gaussian_filter(g, soft, mode='wrap'))(lum(scan(n, crop, size)))
g = np.random.default_rng(5)


def size(c, w, h):
    return np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


def curve(pts):
    x, y = np.array(pts, float).T
    from scipy.interpolate import PchipInterpolator
    return PchipInterpolator(x, y)


# ------------------------------------------------------------ the three fish, metres. t: 0 the cut at the front .. 1 where the tail fin begins
FISH = dict(
    Big=dict(long=.420, tail=.096, high=curve([(0, .138), (.13, .156), (.30, .160), (.50, .143), (.70, .106), (.86, .070), (1, .056)]),
             wide=curve([(0, .034), (.15, .041), (.36, .042), (.56, .034), (.76, .021), (.90, .0125), (1, .0085)]),
             low=curve([(0, .008), (.18, .0), (.40, .002), (.60, .016), (.80, .036), (1, .049)]), fork=.36,
             dorsal=(.30, .80, .036), scales=15.0, back='#2a2616', side='#7d6330', belly='#b39d74', fin='#5f3d26'),
    Middle=dict(long=.280, tail=.066, high=curve([(0, .062), (.15, .070), (.35, .071), (.55, .062), (.75, .046), (.9, .033), (1, .029)]),
                wide=curve([(0, .019), (.18, .0225), (.40, .022), (.60, .017), (.80, .010), (1, .0050)]),
                low=curve([(0, .003), (.2, .0), (.45, .002), (.65, .009), (.85, .018), (1, .021)]), fork=.55,
                dorsal=(.34, .58, .022), scales=9.0, back='#2b2a1c', side='#80703f', belly='#b8aa80', fin='#6b4a2e'),
    Small=dict(long=.140, tail=.034, high=curve([(0, .027), (.18, .030), (.40, .030), (.60, .026), (.80, .018), (1, .0125)]),
               wide=curve([(0, .0085), (.2, .0100), (.42, .0095), (.62, .0074), (.82, .0042), (1, .0024)]),
               low=curve([(0, .002), (.22, .0), (.5, .0015), (.7, .0050), (.88, .0085), (1, .0095)]), fork=.6,
               dorsal=(.42, .60, .011), scales=4.6, back='#242d2b', side='#6d7772', belly='#acafa4', fin='#56543f'),
    # the shabbout: long and strong, silver with a breath of gold, large scales. The last one, or the dice of the others would fall another way
    Large=dict(long=.620, tail=.138, high=curve([(0, .124), (.13, .146), (.32, .154), (.52, .137), (.72, .102), (.88, .068), (1, .058)]),
               wide=curve([(0, .041), (.15, .049), (.36, .050), (.56, .041), (.76, .026), (.90, .0150), (1, .0095)]),
               low=curve([(0, .010), (.18, .001), (.40, .0), (.60, .011), (.80, .029), (1, .044)]), fork=.62,
               dorsal=(.36, .58, .050), scales=17.0, back='#2a2d24', side='#857d5c', belly='#c2b994', fin='#6a4c30'))
RINGS = np.array([0, .035, .10, .18, .27, .36, .45, .54, .62, .70, .775, .845, .91, .96, 1.0])
K = 8                                                      # places from back to belly, on one side


def section(f, t, vs=None):
    """one side of the outline at t, from the back (v 1) to the belly (v 0): v, x, y. Fuller above the middle, like a real one"""
    a = np.linspace(0, np.pi, K + 1) if vs is None else np.arccos(np.clip(np.asarray(vs) * 2 - 1, -1, 1))
    h, w, y0 = f['high'](t), f['wide'](t), f['low'](t)
    y = .5 + .5 * np.cos(a)
    x = np.sin(a) ** .80 * (1 + .10 * np.cos(a))
    x = np.where((y > 1 - 1e-9) | (y < 1e-9), 0, x)                 # both sides meet exactly there
    return y, w * x, y0 + h * y


def place(f, t):
    return -f['long'] / 2 + t * (f['long'] - f['tail'])


class Skin:
    def __init__(self):
        self.v, self.n, self.uv, self.c, self.t = [], [], [], [], []
        self.k = 0

    def grid(self, P, UV, C=None, flip=False, normal=None, one=False):
        """a sheet of places, P[i][j]"""
        P = np.asarray(P, float)
        a, b = P.shape[:2]
        if normal is None:
            du, dv = np.gradient(P, axis=0), np.gradient(P, axis=1)
            normal = np.cross(du, dv)
            bad = np.linalg.norm(normal, axis=-1) < 1e-12
            normal /= np.maximum(np.linalg.norm(normal, axis=-1, keepdims=True), 1e-12)
            if flip:
                normal = -normal
            if bad.any():
                normal[bad] = [0, 1, 0]
        i = np.arange(a * b).reshape(a, b) + self.k
        q = np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 4)
        t = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        self.put(P.reshape(-1, 3), np.asarray(normal).reshape(-1, 3), np.asarray(UV, float).reshape(-1, 2), np.ones((a * b, 4)) if C is None else np.asarray(C, float).reshape(-1, 4), t, flip, one)

    def put(self, v, n, uv, c, t, flip=False, one=False):
        """wound so that the outside is where the normals look; `one`: all of it the same way round, as most of it says"""
        v = np.asarray(v, float)
        q = v[np.asarray(t) - self.k]
        area = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
        keep = np.linalg.norm(area, axis=1) > 1e-12
        t = np.asarray(t)[keep]
        same = np.einsum('ij,ij->i', area[keep], np.asarray(n)[t - self.k].mean(1))
        same = np.full(len(t), same.sum() < 0) if one else same < 0
        t[same] = t[same][:, ::-1]
        self.v.append(v), self.n.append(n), self.uv.append(uv), self.c.append(c), self.t.append(t)
        self.k += len(v)

    def done(self):
        v, n, uv, c = (np.concatenate(x) for x in (self.v, self.n, self.uv, self.c))
        t = np.concatenate(self.t)                                  # counter-clockwise is the front
        return v, n, uv, c, t


FIN = (132, 132, 252, 252)                                          # where fins are painted on the sheet, dots
spot = lambda u, w: np.stack([(FIN[0] + (FIN[2] - FIN[0]) * np.asarray(u)) / S, (FIN[1] + (FIN[3] - FIN[1]) * np.asarray(w)) / S], -1)


def fin(s, root, tip, out, thick, part, half=None):
    """a thin solid sheet from the line `root` to the line `tip`; `out`: which way its flat side looks. part: which band of the fin picture"""
    root, tip, out = np.asarray(root, float), np.asarray(tip, float), np.asarray(out, float)
    out = out / np.linalg.norm(out)
    m = len(root)
    lines = [root, root * .45 + tip * .55, tip]
    th = [thick, thick * .6, thick * .22]
    u = np.linspace(.02, .98, m)
    P, UV, C = [], [], []
    for way in (1, -1):
        a = np.stack([l + out * way * h for l, h in zip(lines, th)])
        w = (part + np.array([.04, .52, .97])[:, None] * np.ones(m)) / 2
        uvs = spot(np.tile(u, (3, 1)), w)
        c = np.ones((3, m, 4)) if half is None else half(a)
        s.grid(a, uvs, c, normal=np.broadcast_to(out * way, a.shape))
        P.append(a), UV.append(uvs), C.append(c)
    a, b = P                                                       # the rim, all the way round, so that it is closed
    loop = [(0, j) for j in range(m)] + [(1, m - 1), (2, m - 1)] + [(2, j) for j in range(m - 2, -1, -1)] + [(1, 0), (0, 0)]
    A = np.array([a[i] for i in loop])
    B = np.array([b[i] for i in loop])
    mid = (root.mean(0) + tip.mean(0)) / 2
    nn = A - mid
    nn -= (nn @ out)[:, None] * out
    nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-9)
    U = np.array([UV[0][i] for i in loop])
    cc = np.array([C[0][i] for i in loop])
    s.grid(np.stack([A, B]), np.stack([U, U]), np.stack([cc, cc]), normal=np.stack([nn, nn]), one=True)


def fins(s, f, half=None, only=None):
    """tail, dorsal, anal, two pairs below. `half(side)` gives the colours for the fold"""
    L = f['long'] - f['tail']
    z1 = place(f, 1)
    k = f['long'] / .42
    h1, y1, w1 = f['high'](1), f['low'](1), f['wide'](1)
    side = (lambda sd: None) if half is None else half
    # tail: two lobes, longest at its edges
    m = 9
    q = np.linspace(-1, 1, m)
    c = y1 + h1 / 2
    r = np.stack([0 * q, c + q * h1 * .46, z1 - .004 * k + 0 * q], -1)
    big = f['high'](.3) * .56
    reach = f['tail'] * (1 - f['fork'] * (1 - np.abs(q) ** 1.3)) + .004 * k * np.sin(q * 9 + 1)
    t = np.stack([0 * q, c + q * big * (.84 + .16 * np.abs(q)), z1 + np.minimum(reach, f['tail'])], -1)
    fin(s, r, t, (1, 0, 0), max(w1 * .55, .0012), 1, side(0))
    # dorsal: stands up in front, runs out low behind, its edge a little torn
    a, b, high = f['dorsal']
    m = 7
    q = np.linspace(0, 1, m)
    ts = a + (b - a) * q
    top = f['low'](ts) + f['high'](ts)
    r = np.stack([0 * q, top - .0010 * k, place(f, ts)], -1)
    up = high * (1 - .62 * q ** .7) * np.array([.72, 1.0, .97, 1.03, .92, 1.05, .8])
    t = r + np.stack([0 * q, up, .30 * up + .010 * k], -1)
    fin(s, r, t, (1, 0, 0), .0016 * k + .0004, 0, side(-1))
    # the small one under its tail; whoever opens it has cut that off
    if half is None:
        q = np.linspace(0, 1, 5)
        ts = .77 + .12 * q
        r = np.stack([0 * q, f['low'](ts) + .0010 * k, place(f, ts)], -1)
        t = r + np.stack([0 * q, -.030 * k * (1 - .55 * q), .022 * k * (1 - .2 * q)], -1)
        fin(s, r, t, (1, 0, 0), .0014 * k + .0003, 0, side(-1))
    # The pairs behind the cut and under the belly are cut off too, and must stay off: lying at both sides of it they looked like eyes


SKIN = lambda t, v: np.stack([(np.asarray(t) * (S - 3) + 1.5) / S, ((1 - np.asarray(v)) * (S / 2 - 4) + 2) / S], -1)


def closed(name):
    f = FISH[name]
    s = Skin()
    out = np.zeros((len(RINGS), 2 * K + 1, 3))
    vs = np.zeros((len(RINGS), 2 * K + 1))
    for i, t in enumerate(RINGS):
        v, x, y = section(f, t)
        out[i, :, 0] = np.concatenate([x, -x[-2::-1]])
        out[i, :, 1] = np.concatenate([y, y[-2::-1]])
        out[i, :, 2] = place(f, t)
        vs[i] = np.concatenate([v, v[-2::-1]])
    n = np.cross(np.gradient(out, axis=0), np.roll(out, -1, 1) - np.roll(out, 1, 1))
    first = np.cross(np.gradient(out, axis=0), (np.roll(out[:, :-1], -1, 1) - np.roll(out[:, :-1], 1, 1))[:, [0] + list(range(1, 2 * K)) + [0]])
    n = first / np.maximum(np.linalg.norm(first, axis=-1, keepdims=True), 1e-12)
    if (n[4, K // 2, 0]) < 0:
        n = -n
    tt = np.repeat(RINGS[:, None], 2 * K + 1, 1)
    s.grid(out, SKIN(tt, vs), normal=n)
    for i, way in ((0, -1), (len(RINGS) - 1, 1)):                    # the clean cut in front, and the root of the tail
        ring = out[i, :-1]
        m = ring.mean(0)
        v = np.concatenate([[m], ring])
        t = np.array([(0, 1 + j, 1 + (j + 1) % (2 * K)) for j in range(2 * K)]) + s.k
        s.put(v, np.tile([0, 0, float(way)], (len(v), 1)), np.tile([-1., 0.], (len(v), 1)), np.ones((len(v), 4)), t)
    fins(s, f)
    return s.done()


# ------------------------------------------------------------ the carp cut along its back
DEEP = .05                                                 # COLOR.r 1 = this deep
RISE = .10                                                 # COLOR.b 1 = this high
CAVE = curve([(0, .60), (.35, .60), (.55, .50), (.68, .24), (.76, .0), (1, .0)])      # how far up the empty belly reaches
WALL = .0075
LONGWAYS = np.unique(np.concatenate([[0, .012, .03], np.linspace(.055, .945, 25), [.975, 1.0]]))      # the open fish is finer: its meat puffs up over the fire
FINE = np.array([1, .985, .955, .91, .855, .795, .73, .665, .60, .53, .45, .36, .24, .12, 0])        # places of the inside, from the back to the belly


def inner(f, t, v, x):
    """how far the inside lies from the middle plane, when the fish is closed: the empty belly"""
    cave = CAVE(t)
    if cave < .02:
        return np.zeros_like(x)
    wall = WALL + .030 * np.clip((v - cave) / .16 + 1, 0, 1) ** 2
    return np.clip(x - wall, 0, None) * np.clip(1 - (v - cave) / .04, 0, 1)


def fold():
    f = FISH['Big']
    s = Skin()
    mid = f['low'](1) + f['high'](1) / 2

    def mark(depth, sd, low, shade):
        return np.stack(np.broadcast_arrays(np.asarray(depth) / DEEP, (sd + 1) / 2, np.asarray(low) / RISE, shade), -1)
    for sd in (-1, 1):
        O, I, V, D = [], [], [], []
        for t in LONGWAYS:
            v, x, y = section(f, t)
            O.append(np.stack([sd * x, y, np.full(K + 1, place(f, t))], -1))
            V.append(v), D.append(inner(f, t, v, x))
        O, V, D = map(np.array, (O, V, D))
        T = np.repeat(LONGWAYS[:, None], K + 1, 1)
        c = co = mark(D, sd, f['low'](T), 1.0)
        n = np.cross(np.gradient(O, axis=0), np.gradient(O, axis=1))
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
        if n[4, K // 2, 0] * sd < 0:
            n = -n
        s.grid(O, SKIN(T, V), c, normal=n)
        m = len(FINE)
        V, D = [], []
        for t in LONGWAYS:
            v, x, y = section(f, t, FINE)
            xi = inner(f, t, v, x)
            I.append(np.stack([sd * xi, y, np.full(m, place(f, t))], -1))
            V.append(v), D.append(xi)
        I, V, D = map(np.array, (I, V, D))
        T = np.repeat(LONGWAYS[:, None], m, 1)
        low = f['low'](T)
        c = mark(D, sd, low, 1.0)
        n = np.cross(np.gradient(I, axis=0), np.gradient(I, axis=1))
        n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-12)
        if n[4, K // 2, 0] * sd > 0:
            n = -n
        deep = .55 + .45 * step(.030, .0, D)                        # shade in the hollow
        uv = np.stack([1 + (T * (S - 3) + 1.5) / S, ((.5 + sd * V * .5) * (S - 3) + 1.5) / S], -1)      # uv.x 1..2: the inside picture
        s.grid(I, uv, mark(D, sd, low, deep), normal=n)
        for e, way in ((0, -1.), (-1, 1.)):                         # the cut in front, and the root of the tail: from every corner of the skin to every corner of the inside
            a, b, k, j = O[e], I[e], 0, 0
            tri = []
            while k < len(a) - 1 or j < m - 1:
                if j == m - 1 or (k < len(a) - 1 and a[k + 1, 1] >= b[j + 1, 1]):
                    tri.append((k, k + 1, len(a) + j))
                    k += 1
                else:
                    tri.append((k, len(a) + j + 1, len(a) + j))
                    j += 1
            s.put(np.concatenate([a, b]), np.tile([0., 0., way], (len(a) + m, 1)), np.tile([-1., 0.], (len(a) + m, 1)), np.concatenate([co[e], c[e]]), np.array(tri) + s.k)

    def half(sd):
        def colours(a):
            t = np.clip((a[..., 2] - place(f, 0)) / (place(f, 1) - place(f, 0)), 0, 1)
            if sd == 0:                                            # the tail turns flat in one piece around its own middle
                return mark(np.zeros(a.shape[:-1]), 0., np.full(a.shape[:-1], mid), 1.0)
            return mark(np.zeros(a.shape[:-1]), sd, f['low'](t), 1.0)
        return colours
    fins(s, f, half)
    return s.done()


def unfold(v, n, c):
    """the same sums as in seafood/fold.gdshaderinc, for slit 1.25 and pressed flat"""
    f = FISH['Big']
    t = np.clip((v[:, 2] - place(f, 0)) / (f['long'] - f['tail']), 0, 1)
    s = c[:, 1] * 2 - 1
    tail = np.abs(s) < .5
    s = np.where(tail, 1., s)
    xi = c[:, 0] * DEEP
    d = v[:, 0] * s
    d = np.where(tail, d, (d - xi) * .90 + xi * .10)
    up = (v[:, 1] - c[:, 2] * RISE) * 1.05
    rest = np.where(tail, .010, f['wide'](t) * .92)
    sink = np.where((up < -.002) & ~tail, .6 * rest, 0)
    q = np.stack([s * up, np.maximum(rest - d - sink, .0012), v[:, 2]], -1)
    v = np.clip(up / 1.05 / f['high'](t), 0, 1)                    # where its head was cut off the meat draws back in the middle, and its shoulders are round
    q[:, 2] += np.where(tail, 0, (.036 * (1 - v) ** 1.3 + .030 * v ** 5 + .006 * np.sin(s * v * 9)) * np.clip(1 - t / .30, 0, 1) ** 2)
    m = np.stack([s * n[:, 1], -n[:, 0] * s, n[:, 2]], -1)
    return q, m


# ------------------------------------------------------------ pictures
def scales(w, h, dx, dy, r):
    """overlapping scales, free edge towards the tail (+x). Gives 0 at the root .. 1 at the edge of each scale, and a number for each"""
    Y, X = np.mgrid[:h, :w] + .5
    best = np.full((h, w), 1e9)
    edge = np.zeros((h, w))
    who = np.zeros((h, w))
    for i in range(-3, int(w / dx) + 3):
        for j in range(-2, int(h / dy) + 3):
            cx, cy = i * dx, (j + (i % 2) * .5) * dy
            wob = g.normal(0, .05, 2) * dx
            d = np.hypot((X - cx - wob[0]) / r, (Y - cy - wob[1]) / (r * .92))
            on = (d < 1) & (X > cx - dx * 1.2) & (i < best)
            best[on], edge[on], who[on] = i, np.clip(d[on], 0, 1), g.random()
    return edge, who


def skin(f, name):
    W, H = 512, 256
    k = W / (f['long'] - f['tail']) / 1000                          # dots for a millimetre
    v = np.linspace(1, 0, H)[:, None, None]                         # back .. belly
    x = np.linspace(0, 1, W)[None, :, None]
    dy = H / round(H / (f['scales'] * k * (f['high'](.3) * 1000 * 1.25 / H * k) ** -1 * 0 + f['scales'] * k * 1.0))
    e, who = scales(W, H, f['scales'] * k * .62, dy, f['scales'] * k * .80)
    c = mix(hexc(f['belly']), hexc(f['side']), step(.05, .42, v))
    c = mix(c, hexc(f['back']), step(.55, .93, v))
    beat = rough('iron_worn-dark', 26, None, 512)[:H, :W]
    hide = rough('leather_wrinkled', 20, None, 512)[:H, :W]
    c = c * (.80 + .36 * who)[..., None]
    c = c * (1.16 - .30 * e)[..., None]                             # the free edge of a scale lies in the shade of the next
    c = mix(c, c * .42, step(.86, .97, e)[..., None] * (.45 + .55 * step(.1, .5, v)))
    c = mix(c, c * 1.5 + .06, (np.exp(-((e - .60) / .13) ** 2) * .50)[..., None])     # and shines a little before its edge
    c = c * np.clip(.35 + .65 * beat, .6, 1.4)[..., None] * np.clip(.55 + .45 * hide, .6, 1.2)[..., None]
    line = np.exp(-((v[..., 0] - .50 - .05 * np.sin(x[..., 0] * 2.2)) * H / 2.4) ** 2)     # the line along its side
    c = mix(c, c * .55, (line * .7)[..., None])
    cut = step(.030, .0, x) * .55
    c = mix(c, hexc('#a4574a') * .8, cut)                           # raw meat shows where the head was cut off
    return size(c, S, S // 2)


def finned(f):
    """two bands: small fins above, the tail below. Rays from root to tip, torn darker edges"""
    n = 360
    u, w = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n))
    b = (w * 2) % 1
    many = np.where(w > .5, 17, 11)
    bend = (u - .5) * (1 - .10 * b) + .5
    ray = .5 + .5 * np.cos(2 * np.pi * many * bend)
    old = rough('leather_wrinkled', 18, None, n)
    c = mix(hexc(f['fin']) * .52, hexc(f['fin']) * 1.18, (ray ** 1.5)[..., None])
    c = mix(c, hexc(f['side']) * .75, step(.35, .0, b)[..., None] * .6)
    c = mix(c, c * .45, step(.80, 1., b)[..., None])
    return size(c * np.clip(.4 + .6 * old, .6, 1.3)[..., None], FIN[2] - FIN[0] + 8, FIN[3] - FIN[1] + 8)


def flesh(n, seed=0, warm=1.0):
    """raw carp: rosy, a bit glassy, with the finest grain of a real scan in it"""
    a = rough('food_flour-close', 30, None, 512)
    b = rough('leather_fine-brown', 26, None, 512)
    c = np.ones((512, 512, 3)) * mix(hexc('#c98f7e'), hexc('#dcb4a0'), .35)
    c = c * np.clip(.55 + .45 * a, .8, 1.2)[..., None] * np.clip(.5 + .5 * b, .75, 1.2)[..., None]
    return size(np.roll(c, seed, 0), n, n)


def steak(n=128):
    """what a cut across shows: flakes in nested bows, a round backbone, and a thin slit where the belly was emptied.
    No dark line and no open hole: with them every slice looked like a shouting face"""
    m = n * 3
    y, x = np.mgrid[:m, :m] / (m - 1) * 2.12 - 1.06
    y = -y
    c = flesh(m)
    r = np.hypot(x, y)
    d = np.hypot(x * .92, (y - .10) * .80)                          # flakes: coats around the backbone, a little wavy, closer together outside
    a = np.arctan2(x, y - .10)
    ring = d * 5.2 + .22 * np.sin(a * 5 + 1) + .12 * np.sin(a * 9)
    seam = step(.78, .97, np.abs((ring % 1) - .5) * 2) * step(.16, .30, d)
    c = mix(c, hexc('#f2ddcd'), (seam * .60)[..., None])
    c = mix(c, hexc('#b5695c'), (step(.80, 1.0, d) * step(1.02, .94, r) * .30)[..., None])
    w = .050 * step(-1.0, -.75, y) + .022
    slit = step(w + .02, w - .01, np.abs(x + .03 * np.sin(y * 7))) * step(-.02, -.10, y)
    c = mix(c, hexc('#c9b2a6'), (step(w + .075, w + .02, np.abs(x + .03 * np.sin(y * 7))) * step(.0, -.08, y) * .7)[..., None])
    c = mix(c, hexc('#7a3d35'), slit[..., None] * .85)
    bone = np.hypot(x * .80, y - .10)
    c = mix(c, hexc('#e4d2b8'), step(.135, .110, bone)[..., None])
    c = mix(c, hexc('#a8705f'), step(.050, .030, bone)[..., None] * .6)
    c = mix(c, hexc('#8a6a34'), step(.945, .985, r)[..., None])
    return size(c, n, n)


def opened():
    """the inside of the carp when it lies open. x: front to tail, y: one back edge over the belly to the other"""
    n = 512
    f = FISH['Big']
    Y, X = np.mgrid[:n, :n] / (n - 1)
    side = np.where(Y < .5, -1., 1.)
    v = np.abs(Y - .5) * 2
    t = X
    mm = t * (f['long'] - f['tail']) * 1000
    hh = v * f['high'](t) * 1000
    cave = np.maximum(CAVE(t), 0.)
    c = flesh(n, 40)
    grain = rough('food_bread-crust', 22, (.34, .34, .66, .66), n)
    fine = rough('leather_fine-brown', 16, None, n)
    # meat of the back: thin seams in the shape of a lying W, one flake behind the other
    # (a wave with round bends, half a step apart on both sides, so that they never meet in the middle)
    zig = 7.5 * np.sin(v * 2 * np.pi * 1.55 + .6) + 3.5 * np.sin(v * 2 * np.pi * 3.1)
    along = (mm + zig + np.where(side > 0, 6.5, 0) + 1.6 * np.sin(hh * .13) + 5 * (fine - 1)) / 13.0
    gap = np.abs((along % 1) - .5) * 2
    seam = step(.80, .97, gap)
    meat = step(-.03, .05, v - cave)
    dark = np.exp(-((v - .80 - .012 * np.sin(mm * .06) - .010 * np.sin(mm * .17)) / (.030 + .020 * fine)) ** 2) * step(1., .8, t) * np.clip(.2 + .8 * fine, 0, 1.3)      # the dark meat along the side
    c = mix(c, hexc('#f3ddcf'), (seam * meat * .62)[..., None])
    c = mix(c, hexc('#8c3a32'), (dark * meat * .55)[..., None])
    c = mix(c, c * np.array([.80, .70, .68]), (step(.62, .0, gap) * meat * .55)[..., None])      # every flake is deeper in the middle, glassy
    # the belly: a pale, silvery lining over slanting ribs
    lining = mix(hexc('#cdb0a4'), hexc('#e8d6c8'), np.clip(.5 + 1.6 * (fine - 1), 0, 1)[..., None])
    inner_ = 1 - meat
    c = mix(c, lining, (inner_ * .78)[..., None])
    lean = (mm - 40 * np.sqrt(np.clip(cave - v, 0, 1)) * 1.0 * np.where(cave > .02, 1, 0) + np.where(side > 0, 5.5, 0)) / 11.0
    off = np.abs((lean % 1) - .5) * 2
    rib = step(.74, .92, off) * inner_ * step(.02, .12, v) * step(.0, .05, t)
    c = mix(c, hexc('#f4e9da'), (rib * .75)[..., None])
    c = mix(c, hexc('#a4584c'), (step(.52, .70, off) * step(.86, .74, off) * inner_ * step(.02, .12, v) * .42)[..., None])
    # the backbone stays on one side; the other keeps its red groove
    at = curve([(0, .60), (.30, .60), (.55, .55), (.80, .50), (1, .50)])(t) + .006 * np.sin(mm * .05)
    d = np.abs(v - at) * f['high'](t) * 1000 / (1 - .58 * step(.25, 1., t))         # it gets thinner towards the tail
    knots = .5 + .5 * np.cos(mm / 8.0 * 2 * np.pi)
    bone = step(4.6 + 1.2 * knots, 3.0 + 1.0 * knots, d) * (side > 0)
    c = mix(c, hexc('#7d2a26'), (step(8.5, 4.0, d) * .62)[..., None])
    c = mix(c, mix(hexc('#c9a98f'), hexc('#efe2ca'), knots[..., None]), bone[..., None] * .95)
    c = mix(c, hexc('#6d221f'), ((side < 0) * step(2.4, 1.0, d) * step(.2, .7, knots) * .8)[..., None])
    # the middle fold and the edges
    c = mix(c, hexc('#c08e80'), (np.exp(-(v / .025) ** 2) * .6)[..., None])
    c = c * np.clip(.62 + .38 * fine, .7, 1.2)[..., None]
    c = mix(c, hexc('#8a6a34') * .8, step(.965, .995, v)[..., None])
    seam = np.maximum(seam * meat, step(.74, .92, off) * inner_ * 0)
    ridge = np.maximum(np.maximum(rib, bone), step(.90, 1.0, v) * .7)
    grit = np.clip(.5 + .62 * (grain - 1) + .35 * (fine - 1), 0, 1)
    m = np.stack([seam, ridge, grit], -1)
    return size(c, S, S), size(m, S, S)


def relief():
    """How the open fish stands up when it is grilled, the same places as opened(). r: the big puffs of meat, 1 = 32 mm.
    g: flakes that lift, crust and blisters, 1 = 9 mm. b: where it browns and chars first"""
    n = 512
    f = FISH['Big']
    r = np.random.default_rng(11)
    Y, X = np.mgrid[:n, :n] / (n - 1)
    side = np.where(Y < .5, -1., 1.)
    v = np.abs(Y - .5) * 2
    t = X
    mm = t * (f['long'] - f['tail']) * 1000
    hh = v * f['high'](t) * 1000
    cave = np.maximum(CAVE(t), 0.)

    def noise(size_mm, seed):                                      # soft lumps about this big on the real fish
        q = np.random.default_rng(seed).normal(size=(n, n))
        q = ndimage.gaussian_filter(q, (size_mm / 320 * n * .42, size_mm / 324 * n * .42), mode='nearest')
        return q / q.std()
    edge = np.sqrt(np.clip(1 - np.clip((v - .70) / .30, 0, 1) ** 2.2, 0, 1))
    deep = step(.0, .20, cave)
    rise = (1 - deep) * (.30 + .70 * step(.0, .30, v)) + deep * (.06 + .24 * step(.06, .34, v) + .70 * step(cave - .24, cave + .10, v))
    front = np.sqrt(np.clip(1 - np.clip((.075 - t) / .075, 0, 1) ** 2, 0, 1))
    amp = .12 + .80 * f['wide'](t) / .042
    lumps = np.clip(1 + .20 * noise(46, 1) + .13 * noise(20, 2), .45, 1.45)
    cracks = np.abs(noise(30, 7))                                   # it tears open along a few wandering lines
    torn = step(.17, .02, cracks) * step(.3, .6, rise) * step(1., .86, v) * step(-.1, .7, noise(34, 9))
    big = edge * rise * front * amp * lumps * (1 - .38 * torn)
    # flakes: each lies on the next like a shingle and lifts at its free end, some more, some less
    zig = 7.5 * np.sin(v * 2 * np.pi * 1.55 + .6) + 3.5 * np.sin(v * 2 * np.pi * 3.1)
    along = (mm + zig + np.where(side > 0, 6.5, 0) + 1.6 * np.sin(hh * .13)) / 13.0
    k = along % 1
    which = (np.floor(along) * 7 + np.floor(hh / 17 + .5 * (np.floor(along) % 2)) * 13 + (side > 0) * 5).astype(int) % 97
    lift = r.uniform(.25, 1., 97)[which]
    flake = k ** 1.4 * step(1., .84, k) * ndimage.gaussian_filter(lift, 3) * step(.05, .45, rise)
    blister = np.zeros((n, n))
    want = np.clip(big, 0, 1) ** 1.6 + .5 * step(.80, .95, v)
    cells = r.choice(n * n, 230, replace=False, p=(want / want.sum()).ravel())
    for c in cells:
        cy, cx = divmod(c, n)
        rad = r.uniform(2.2, 7.5)
        d = np.hypot((X - X[cy, cx]) * 324, (Y - Y[cy, cx]) * 2 * f['high'](X[cy, cx]) * 1000) / rad
        blister = np.maximum(blister, np.sqrt(np.clip(1 - d ** 2, 0, 1)) * min(1., rad / 5.5))
    crust = np.clip(.5 + .22 * noise(3.2, 3) + .16 * noise(1.6, 4), 0, 1)
    small = np.clip(.36 * flake + .38 * blister + .30 * crust * (.35 + .65 * step(.0, .5, rise)), 0, 1)
    ribs = opened()[1][..., 1]
    small = np.maximum(small, .30 * np.clip(.7 + .35 * noise(14, 12), 0, 1.3) * np.asarray(Image.fromarray((ribs * 255).astype(np.uint8)).resize((n, n), Image.BILINEAR), float) / 255 * step(.55, .35, rise))
    patch = step(.35, 1.25, noise(26, 5) + .55 * noise(11, 6))
    first = .30 * step(.35, .95, big) + .40 * patch * step(.12, .4, rise) + .52 * blister + .22 * (crust - .5) + .40 * step(.84, .98, v) + .18 * step(.10, .0, t) - .30 * torn + .10 * flake
    return size(np.stack([np.clip(big * .72, 0, 1), small, np.clip(first, 0, 1)], -1), S, S)


def sheet(name):
    f = FISH[name]
    c = np.zeros((S, S, 3)) + hexc(f['side']) * .6
    c[:S // 2] = skin(f, name)
    c[S // 2:, :S // 2] = steak(S // 2)
    p = finned(f)
    c[FIN[1] - 4:FIN[3] + 4, FIN[0] - 4:FIN[2] + 4] = p[:S - FIN[1] + 4, :S - FIN[0] + 4]
    return c


glb = Glb()
mat = glb.material('Fish')
notes = []
for name in FISH:
    f = FISH[name]
    v, n, uv, c, t = closed(name)
    mid = np.array([0, f['low'](.3) + f['high'](.3) / 2, 0])
    glb.add('Fish_' + name, v - mid, n, uv, t, mat)
    picture(os.path.join(OUT, 'fish_%s.png' % name.lower()), sheet(name))
    q = v[t]
    vol = (np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])).sum()) / 6
    ts = np.linspace(0, 1, 16)
    print('Fish_%-7s %4d triangles, %4.0f cm3, cut in front: half width %.4f, half height %.4f, its middle at y %.4f, z %.4f' % (
        name, len(t), vol * 1e6, f['wide'](0), f['high'](0) / 2, f['low'](0) + f['high'](0) / 2 - mid[1], -f['long'] / 2))
    print('   spine = [' + ', '.join('Vector3(0, %.4f, %.4f)' % (f['low'](s) + f['high'](s) / 2 - mid[1], f['high'](s) / 2) for s in ts) + '], from %.4f to %.4f' % (-f['long'] / 2, place(f, 1)))
    if name == 'Big':
        v, n, uv, c, t = fold()
        c[:, 2] += 0
        glb.add('Carp_Fold', v, n, uv, t, mat, colours=c)
        q, m = unfold(v, n, c)
        glb.add('Carp_Open', q, m, uv, t, mat)
        w = q[t]
        print('Carp_Open     %4.0f cm3' % (np.einsum('ij,ij->i', w[:, 0], np.cross(w[:, 1], w[:, 2])).sum() / 6 * 1e6), q.min(0), q.max(0))
        print('Carp_Fold     %4d triangles, %d corners; y starts at the belly, the closed one is %.4f lower' % (len(t), len(v), mid[1]))
a, m = opened()
picture(os.path.join(OUT, 'carp_inside.png'), a)
picture(os.path.join(OUT, 'carp_map.png'), m)
picture(os.path.join(OUT, 'carp_high.png'), relief())
glb.save(os.path.join(OUT, 'fish.glb'))

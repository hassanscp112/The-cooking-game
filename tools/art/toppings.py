"""What is strewn on a pizza by the handful: olives in rings, corn, basil, torn mozzarella, cloudberries from the far north (game/rare), and the shelf
behind the table with all that goes on a pizza.
   python3 tools/art/toppings.py SCANS_DIR game/pizza
toppings.glb, toppings.png. One picture for all of them. Metres; every shape lies flat on its underside at y = 0, as it comes to lie on a pizza."""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan                                        # noqa: E402
from sdfkit import Glb, Noise, picture, mix                    # noqa: E402

SCANS, OUT = sys.argv[1:3]
W, H = 256, 128
N = Noise(11)
folder = lambda n: os.path.join(SCANS, n)
glb = Glb()
mat = glb.material('toppings')
# where things are on the picture, in dots: x, y, wide, high
SKIN = {'Black': (0, 0, 32, 20), 'Green': (32, 0, 32, 20)}
FLESH = {'Black': (0, 20, 32, 32), 'Green': (32, 20, 32, 32)}
CORN, LEAF, MOZZ, WOOD, BERRY = (64, 0, 24, 24), (0, 56, 64, 40), (64, 28, 60, 60), (128, 0, 128, 128), (88, 0, 36, 26)
img = np.zeros((H, W, 3))


def put(box, u, v):
    """0..1 on that part of the picture"""
    x, y, w, h = box
    return np.stack([(x + 1 + np.asarray(u) * (w - 2)) / W, (y + 1 + np.asarray(v) * (h - 2)) / H], -1)


def add(name, tris, uvs, smooth=True, crease=.5):
    """loose triangles: joined where they meet, soft where they bend little"""
    p, uv = np.array(tris, float).reshape(-1, 3), np.array(uvs, float).reshape(-1, 2)
    f = np.repeat(np.cross(p[1::3] - p[::3], p[2::3] - p[::3]), 3, 0)
    f1 = f / np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)
    n = np.zeros_like(p)
    for i in range(len(p)):
        near = np.linalg.norm(p - p[i], axis=1) < 1e-6
        near &= f1 @ f1[i] > crease
        n[i] = f[near].sum(0)
    n /= np.linalg.norm(n, axis=1, keepdims=True)
    key = np.round(np.c_[p * 1e5, n * 50, uv * 1e4]).astype(int)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    t = back.reshape(-1, 3)
    glb.add(name, p[first], n[first], uv[first], t, mat)
    print('%-14s %4d triangles' % (name, len(t)))


def quads(P, U, close=True):
    """a net of places [line, round] with its picture"""
    T, V = [], []
    a, b = P.shape[:2]
    for i in range(a - 1):
        for j in range(b if close else b - 1):
            k = (j + 1) % b
            uk = U[:, j + 1] if close else U[:, k]
            for tri in (((i, j), (i + 1, j), (i + 1, k)), ((i, j), (i + 1, k), (i, k))):
                q = [P[c] for c in tri]
                if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) > 1e-13:
                    T.append(q), V.append([(uk[c[0]] if c[1] == k else U[c]) for c in tri])
    return T, V


def flipped(T, V, inside=None):
    """all faces look away from the middle line (or from a place)"""
    out, w = [], []
    for t, v in zip(T, V):
        t = np.array(t)
        m = t.mean(0)
        if np.cross(t[1] - t[0], t[2] - t[0]) @ inside(m) < 0:
            t, v = t[::-1], v[::-1]
        out.append(t), w.append(v)
    return out, w


# ---------------------------------------------------------------- olives, cut across, without their stone
def olive(which, n=9):
    a = np.arange(n) / n * 2 * np.pi
    R, r, h = .0076, .0027, .0044
    prof = [(r, .0), (R * .93, .0), (R, h * .5), (R * .93, h), (r, h), (r, .0)]       # hole below, edge below, belly, edge, hole, down in the hole
    P = np.array([[(np.cos(k) * q * 1.04, y, np.sin(k) * q * .97) for k in a] for q, y in prof])
    T, V = [], []
    a1 = np.r_[a, 2 * np.pi]
    flat = lambda q: put(FLESH[which], .5 + .5 * q / R * np.cos(a1), .5 + .5 * q / R * np.sin(a1))
    side = lambda v: put(SKIN[which], np.linspace(0, 1, n + 1), np.full(n + 1, v))
    for i, (u0, u1) in enumerate([(flat(r), flat(R * .93)), (side(.05), side(.5)), (side(.5), side(.95)), (flat(R * .93), flat(r)), (flat(r * .8), flat(r * .6))]):
        t, v = quads(P[i:i + 2], np.stack([u0, u1]))
        way = [lambda m: np.array([0, -1, 0]), lambda m: m * [1, 0, 1], lambda m: m * [1, 0, 1], lambda m: np.array([0, 1, 0]), lambda m: -m * [1, 0, 1]][i]
        t, v = flipped(t, v, way)
        if i > 0:                                             # nobody sees its underside
            T += t
            V += v
    add('Olive_' + which, T, V)


olive('Black')
olive('Green')


# ---------------------------------------------------------------- corn: a flat round back, narrow where it sat on the cob
def corn():
    rings = [(.0000, .0000, .0022), (.0024, .0012, .0022), (.0040, .0044, .0024), (.0036, .0074, .0024), (.0000, .0088, .0023)]    # half its width, along, height of its middle
    n = 6
    P = np.array([[(np.cos(k) * w, max(.0, y + np.sin(k) * w * .60), z - .0046) for k in np.arange(n) / n * 2 * np.pi] for w, z, y in rings])
    U = np.stack([put(CORN, np.linspace(0, 1, n + 1), np.full(n + 1, z / .0088)) for _, z, _ in rings])
    T, V = quads(P, U)
    add('Corn', *flipped(T, V, lambda m: m - np.array([0, .0022, 0])), crease=.2)


corn()


# ---------------------------------------------------------------- a leaf of basil: a spoon, with its middle rib in a fold
def leaf():
    L, along = .034, np.linspace(0, 1, 6)
    wide = np.array([.0004, .0076, .0108, .0100, .0062, .0003])
    across = np.array([-1, -.5, 0, .5, 1])
    P, U = np.zeros((6, 5, 3)), np.zeros((6, 5, 2))
    for i, s in enumerate(along):
        for j, c in enumerate(across):
            y = .0012 + .0052 * (1 - (2 * s - .9) ** 2) * (1 - .75 * c * c) - .0016 * np.exp(-(c / .25) ** 2) + .0014 * np.sin(s * 9 + c * 2)
            P[i, j] = (c * wide[i], max(y, .0003), (s - .5) * L)
            U[i, j] = put(LEAF, s, .5 + c * .5 * wide[i] / .0112)
    T, V = quads(P, U, False)
    T, V = flipped(T, V, lambda m: np.array([0, 1, 0]))
    T2, V2 = [np.array(t)[::-1] - [0, .0002, 0] for t in T], [v[::-1] for v in V]
    add('Basil', T + T2, V + V2)


leaf()


# ---------------------------------------------------------------- mozzarella, torn off by hand: a soft lump with a rough side
def lump():
    f = (1 + 5 ** .5) / 2
    v = np.array([(-1, f, 0), (1, f, 0), (-1, -f, 0), (1, -f, 0), (0, -1, f), (0, 1, f), (0, -1, -f), (0, 1, -f), (f, 0, -1), (f, 0, 1), (-f, 0, -1), (-f, 0, 1)])
    t = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    T, V = [], []
    unit = lambda q: q / np.linalg.norm(q)

    def out(d):
        k = 1 + .55 * N(d[None] * 1.3 + 7, 1.)[0] + .42 * N(d[None] * 2.7 + 2, 1.)[0]
        q = d * k * [.0118, .0074, .0092]
        q[1] = max(q[1] + .0062, 0)
        return q
    for a, b, c in t:
        a, b, c = unit(v[a]), unit(v[b]), unit(v[c])
        ab, bc, ca = unit(a + b), unit(b + c), unit(c + a)
        for tri in ((a, ab, ca), (ab, b, bc), (ca, bc, c), (ab, bc, ca)):
            q = [out(d) for d in tri]
            if max(p[1] for p in q) < 1e-5:
                continue
            T.append(q)
            V.append([put(MOZZ, .5 + d[0] * .45, .5 + d[2] * .45) for d in tri])
    add('Mozzarella', *flipped(T, V, lambda m: m - np.array([0, .005, 0])), crease=.30)


lump()


# ---------------------------------------------------------------- a cloudberry: few, large, round drops grown together, like a raspberry of amber
def cloudberry():
    T, V, r = [], [], .0100
    # where the drops sit: five below, five above between them, one on top. Five of them, never four
    at = [(r * .62 * np.cos(a), .0044, r * .62 * np.sin(a), .0047) for a in np.arange(5) * 2 * np.pi / 5] + \
         [(r * .46 * np.cos(a + .63), .0098, r * .46 * np.sin(a + .63), .0044) for a in np.arange(5) * 2 * np.pi / 5] + [(.0003, .0134, .0002, .0038)]
    for k, (x, y, z, q) in enumerate(at):
        c, n = np.array([x, y, z]), 5
        out = np.array([x, max(y - .0062, 0) * 1.2 + (.0008 if y < .006 else .002), z])
        out /= np.linalg.norm(out)
        side = np.cross(out, [.3, .9, .2])
        side /= np.linalg.norm(side)
        up = np.cross(side, out)
        P = np.array([[c + out * q * h + (side * np.cos(a) + up * np.sin(a)) * q * w for a in np.arange(n) / n * 2 * np.pi + k] for h, w in ((1.0, .0), (.55, .80), (-.35, .95))])
        P[..., 1] = np.maximum(P[..., 1], 0)
        u0 = (k % 3) / 3
        U = np.stack([put(BERRY, u0 + np.linspace(.02, .31, n + 1), np.full(n + 1, v)) for v in (.03, .48, .97)])
        t, v = quads(P, U)
        t, v = flipped(t, v, lambda m: m - c)
        T += t
        V += v
    add('Cloudberry', T, V, crease=.0)


cloudberry()


# ---------------------------------------------------------------- the shelf behind the table: the bowls, the cheese and the sauce stand on it
def shelf():
    """its zero is the middle of the table top, +z goes away from the cook. The planks are 10 cm higher, on two legs of its own"""
    T, V = [], []
    top, under, near, far, long = .100, .074, .325, .630, .640

    def face(q, uv, way):
        q, uv = np.array(q, float), np.array(uv, float)
        if np.cross(q[1] - q[0], q[2] - q[0]) @ way < 0:
            q, uv = q[::-1], uv[::-1]
        for k in range(1, len(q) - 1):
            T.append(q[[0, k, k + 1]]), V.append(uv[[0, k, k + 1]])

    def block(lo, hi, box, cut=(0, 0, 0, 0), skip=()):
        """box: u0, v0, u1, v1 on the wood, along x or y whichever is longer. cut: so much of its corners is taken off, seen from the front, up"""
        lo, hi = np.array(lo), np.array(hi)
        tall = hi[1] - lo[1] > hi[0] - lo[0]
        u0, v0, u1, v1 = box

        def uv(p, side):
            k = (np.array(p) - lo) / (hi - lo)
            a, b = (k[1], k[0]) if tall else (k[0], k[2])
            if side == 'z':
                b = k[0] if tall else k[1] * .3
            if side == 'x' and tall:
                b = k[2]
            return put(WOOD, u0 + (u1 - u0) * a, v0 + (v1 - v0) * b)
        for name, axis, at, way in (('x', 0, lo, -1), ('x', 0, hi, 1), ('y', 1, lo, -1), ('y', 1, hi, 1), ('z', 2, lo, -1), ('z', 2, hi, 1)):
            if name + '-+'[way > 0] in skip:
                continue
            a, b = [i for i in range(3) if i != axis]
            q = []
            for s, t in ((0, 0), (1, 0), (1, 1), (0, 1)):
                p = np.zeros(3)
                p[axis], p[a], p[b] = at[axis], (lo, hi)[s][a], (lo, hi)[t][b]
                q.append(p)
            n = np.zeros(3)
            n[axis] = way
            face(q, [uv(p, name) for p in q], n)
    mid = .4825
    for i, (x0, x1, z0, z1, d) in enumerate(((-long, -.010, near, mid, 0), (-.010, long - .010, near, mid, .001), (-long + .012, .172, mid, far, .0015), (.172, long, mid, far, .0005))):
        block((x0, under, z0), (x1, top + d, z1), (.02 + .03 * i, .02 + .24 * i, .98, .24 + .24 * i))                       # four planks, their joints lie apart
    # a low lip behind, so nothing rolls off
    block((-long, top - .006, far - .004), (long, top + .044, far + .016), (.0, .30, 1., .42), skip=('y-',))
    for x in (-.545, .545):                                                                                                # legs, and a cleat on the table's edge
        block((x - .024, -1.120, far - .062), (x + .024, under, far - .016), (.05, .55, .95, .75), skip=('y+', 'y-'))
        block((x - .030, .000, near + .004), (x + .030, under, near + .046), (.1, .75, .5, .95), skip=('y+',))
        block((x - .020, under - .040, near + .046), (x + .020, under, far - .062), (.1, .60, .9, .72), skip=('y+', 'z-', 'z+'))
    add('Shelf', T, V)


shelf()


# ---------------------------------------------------------------- the picture
def region(box):
    x, y, w, h = box
    v, u = (np.mgrid[:h, :w] + .5) / [[[h]], [[w]]]
    return (slice(y, y + h), slice(x, x + w)), u, v


def grain(scan, u, v, k=1.):
    g = scan.at(u, v) @ [.3, .59, .11]
    return np.clip(1 + (g / g.mean() - 1) * k, .4, 1.6)[..., None]


peel, meat, milk = Scan(folder('leather_fine-brown'), .3, .8), Scan(folder('leather_wrinkled'), .3, 1.), Scan(folder('mortar_plaster-broken'), .2, 1.)
green, wood = Scan(folder('leaves_ivy'), .8, 1.), Scan(folder('wood_grey-raw'), .9, .92, (1.30, .98, .66))
for k, skin, edge, flesh, deep in (('Black', (.085, .050, .070), (.17, .10, .13), (.30, .205, .215), (.20, .12, .13)), ('Green', (.33, .35, .085), (.46, .47, .15), (.66, .62, .31), (.50, .47, .18))):
    at, u, v = region(SKIN[k])
    img[at] = mix(np.array(skin), np.array(edge), np.clip(np.abs(v - .5) * 2, 0, 1) ** 2) * grain(peel, u * .3, v * .2, .8)
    at, u, v = region(FLESH[k])
    r = np.hypot(u - .5, v - .5) * 2
    rag = N(np.stack([u * 9, v * 9, 0 * u], -1), 1.) * .06
    c = mix(np.array(flesh), np.array(deep), np.clip((.52 - r + rag) / .16, 0, 1))
    c = mix(c, np.array(skin), np.clip((r + rag - .86) / .07, 0, 1))
    img[at] = c * grain(meat, u * .4, v * .4, .7)
at, u, v = region(CORN)
img[at] = mix(np.array([.86, .76, .46]), np.array([.93, .66, .10]), np.clip((v - .06) / .30, 0, 1)) * (1 - .22 * np.clip((v - .8) / .2, 0, 1))[..., None] * grain(milk, u * .2, v * .2, .35)
at, u, v = region(LEAF)
c = np.abs(v - .5) * 2
vein = np.maximum(np.exp(-(c / .055) ** 2), .26 * np.exp(-((((u + c * .30) * 6.0) % 1 - .5) / .10) ** 2) * np.clip(c * 6, 0, 1))
swell = .5 + .5 * np.cos((((u + c * .30) * 6.0) % 1 - .5) * 2 * np.pi)                                       # it bulges between its veins
img[at] = (mix(np.array([.150, .300, .060]), np.array([.195, .365, .078]), swell) * (1 - .25 * vein[..., None]) + np.array([.20, .26, .08]) * .55 * vein[..., None]) * grain(green, u * .3, v * .3, .35)
at, u, v = region(MOZZ)
fold = N.fbm(np.stack([u * 5, v * 5, 0 * u], -1), 1., 4)
img[at] = mix(np.array([.84, .77, .61]), np.array([.96, .92, .80]), np.clip(fold, 0, 1)) * grain(milk, u * .5, v * .5, .30)
at, u, v = region(BERRY)                                                                                     # clear as amber: light above, deep and red where the drops meet, a pale seed in some
c = mix(np.array([1., .64, .17]), np.array([.95, .40, .05]), np.clip(v * 1.5, 0, 1))
c = mix(c, np.array([.66, .22, .04]), np.clip((v - .62) / .36, 0, 1))
img[at] = mix(c, np.array([1., .88, .58]), np.exp(-(np.hypot((u * 3) % 1 - .42, (v - .16) * 1.3) / .11) ** 2) * .7) * grain(milk, u * .3, v * .3, .3)
at, u, v = region(WOOD)
img[at] = wood.at(v * .30 + .35, u * .85) * np.array([1., .90, 1.07, .94])[(v * 3.999).astype(int)][..., None]                   # four planks, along u
rim = np.minimum((v * 4) % 1, 1 - (v * 4) % 1)
img[at] *= (1 - .34 * np.clip((.14 - rim) / .14, 0, 1))[..., None]
for i, c in enumerate([(.075, .045, .055), (.13, .125, .035), (.42, .26, .035), (.040, .095, .020), (.50, .45, .35), (.42, .15, .03)]):          # the shade deep in a heap of each
    img[100:108, i * 8:i * 8 + 8] = c
picture(os.path.join(OUT, 'toppings.png'), np.clip(img, 0, 1))
glb.save(os.path.join(OUT, 'toppings.glb'))

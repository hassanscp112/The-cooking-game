"""What grows and is made in the far east: ginger, Chinese cabbage, tofu and star anise. game/east/art/foods.glb, a sheet for each, and their lines for game/east/part.gd.
    python tools/art/east_foods.py SCANS_DIR OUT_DIR MODELS_DIR
MODELS_DIR/food_ginger_01: the scanned root from Poly Haven (CC0), see game/east/SOURCES.md. No cut may show a cross: its rings and leaves are odd in number."""
import json

from foodkit import *  # noqa
from foodkit import _patch  # noqa
from scipy.spatial import cKDTree

MODELS = sys.argv[3]
L3 = lambda q: np.asarray(q)[..., None]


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


class Skin:
    """a closed body whose places know where they are on the sheet"""
    def __init__(self, v, n, uv, t):
        self.v, self.n, self.w, self.t = v, n, uv, t

    def uv(self):
        return self.w


def closed(t):
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    return (np.unique(e, axis=0, return_counts=True)[1] == 2).all()


def scanned(name):
    """a scan from Poly Haven: places, where they are on its picture, triangles, and that picture"""
    d = os.path.join(MODELS, name)
    j, raw_ = json.load(open(os.path.join(d, name + '.gltf'))), open(os.path.join(d, name + '.bin'), 'rb').read()

    def acc(i):
        a = j['accessors'][i]
        b = j['bufferViews'][a['bufferView']]
        k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(raw_, {5126: '<f4', 5123: '<u2', 5125: '<u4'}[a['componentType']], a['count'] * k, b.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    p = j['meshes'][0]['primitives'][0]
    c = np.asarray(Image.open(os.path.join(d, 'textures', name + '_diff_1k.jpg')).convert('RGB'), float) / 255
    return acc(p['attributes']['POSITION']).astype(float), acc(p['attributes']['TEXCOORD_0']).astype(float), acc(p['indices']).reshape(-1, 3).astype(int), c


def fewer(v, t, tris):
    """the same body with fewer triangles, still closed"""
    import fast_simplification
    u, i = np.unique(np.round(v, 5), axis=0, return_inverse=True)
    t = i.reshape(-1)[t]
    t = t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 2] != t[:, 0])]
    a, b = fast_simplification.simplify(u.astype(np.float32), t.astype(np.int32), target_count=tris, agg=4)
    print('  closed before: %s, after: %s, %d triangles' % (closed(t), closed(b), len(b)))
    return np.asarray(a, float), np.asarray(b, int)


def soft_normals(v, t):
    n = np.zeros_like(v)
    g = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for k in range(3):
        np.add.at(n, t[:, k], g)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def recoloured(v, t, uv, src, size_=(256, 128)):
    """the sheet of the new body, out of the colours of the scan: for every dot the nearest place of the old skin"""
    V, U, T, C = src
    r = np.random.default_rng(1)
    q = V[T]
    area = np.linalg.norm(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]), axis=1)
    i = r.choice(len(T), 260000, p=area / area.sum())
    a, b = r.random((2, 260000))
    a, b = np.where(a + b > 1, 1 - a, a), np.where(a + b > 1, 1 - b, b)
    w = np.stack([1 - a - b, a, b], 1)
    p, x = np.einsum('ij,ijk->ik', w, q[i]), np.einsum('ij,ijk->ik', w, U[T[i]])
    n = C.shape[0]
    c = pick(C, x[:, 0] % 1 * n - .5, x[:, 1] % 1 * n - .5)
    tree = cKDTree(p)

    def paint(m):
        d, k = tree.query(m['p'], k=6)
        return c[k].mean(1)
    return bake(size_, uv, t, {'p': v}, paint)


# ------------------------------------------------------------ ginger: a scanned root, lying along Z on its flat side
def ginger():
    src = scanned('food_ginger_01')
    V, U, T, C = src
    mid = V.mean(0)
    _, _, W = np.linalg.svd(V - mid, full_matrices=False)
    W[2] *= np.sign(np.linalg.det(W)) or 1
    P = (V - mid) @ W.T                                                     # 0 the longest way, 2 the flattest
    P = np.stack([P[:, 1], P[:, 2], P[:, 0]], 1)
    if np.linalg.det(np.stack([W[1], W[2], W[0]])) < 0:
        P[:, 0] *= -1
    P *= .128 / np.ptp(P[:, 2])
    P -= [(P[:, 0].min() + P[:, 0].max()) / 2, P[:, 1].min(), (P[:, 2].min() + P[:, 2].max()) / 2]
    v, t = fewer(P, T, 620)
    if np.einsum('ij,ij->i', v[t][:, 0], np.cross(v[t][:, 1], v[t][:, 2])).sum() < 0:
        t = t[:, ::-1]
    n = soft_normals(v, t)
    m, idx, uv = unwrap(v * 100, t, 2, 256)
    v, n = v[m], n[m]
    c = recoloured(v, idx, uv, (P, U, T, C))
    g = lum(c)
    fine_ = (g - ndimage.gaussian_filter(g, 9)) / g.std()
    c = mix(hexc('#665039'), hexc('#bfa582'), L3(step(.18, .80, g + .05 * fine_)))
    pale = step(.66, .86, g)
    c = mix(c, hexc('#d0bd9a'), L3(pale * .55))                             # where a knob was broken off
    uv = uv * [1, .5]
    b = Skin(v, n, uv, idx)
    L0, L1 = v[:, 2].min(), v[:, 2].max()
    spine = []
    for z in np.linspace(L0, L1, 16):                                       # wide enough for all its knobs: what is inside is the same everywhere
        near = v[np.abs(v[:, 2] - z) < .010]
        lo, hi = near[:, :2].min(0), near[:, :2].max(0)
        spine.append(np.append((lo + hi) / 2, max((hi - lo).max() / 2 * 1.15, .012)))
    # the cut: pale yellow, wet, fine threads seen from their ends, a little greener to the middle. No ring: it would be in the wrong place in a knob
    r = np.random.default_rng(4)
    N = 128
    X, Y, s, w = raster(1.06, N)
    soft = ndimage.gaussian_filter(r.random((N, N)), 7, mode='wrap')
    soft = (soft - soft.mean()) / soft.std()
    k = mix(hexc('#c0a258'), hexc('#dcc888'), L3(step(-1.8, 1.6, soft)))
    th = np.zeros((N, N))
    for _ in range(230):
        x0, y0 = r.uniform(-1, 1, 2)
        th = np.maximum(th, step(.020, .006, np.hypot(X - x0, Y - y0)) * r.uniform(.3, .9))
    k = mix(k, hexc('#94783f'), L3(th * .55))
    k = mix(k, hexc('#e8dcae'), L3(step(.72, .95, ndimage.gaussian_filter(r.random((N, N)), 1.1, mode='wrap') * 1.35) * .35))
    write('Ginger', b, c, k, (L0, L1, spine))


# ------------------------------------------------------------ Chinese cabbage: fifteen leaves, each a thin closed body, wound round each other
def cabbage():
    b_v, b_n, b_u, b_t = [], [], [], []
    count = [0]
    r = np.random.default_rng(7)

    def put(v, t, uv):
        b_v.append(v), b_n.append(soft_normals(v, t)), b_u.append(uv), b_t.append(t + count[0])
        count[0] += len(v)
    LONG = .172
    N = 15
    for i in range(N):
        f = i / (N - 1)
        outer = i >= N - 6
        nu, ns = (11, 9) if outer else (7, 5)
        phi = i * 2.39996 + .3
        R = .0040 + .0345 * f ** .86                                        # how far out this leaf is, at its widest
        half = 1.55 if outer else 1.75                                      # it reaches so far round, each way
        top = LONG * (.985 - .05 * (i % 3) * .5 - (.10 * (f - .6) if f > .6 else 0))
        bot = .006 - .004 * f
        u = np.linspace(0, 1, nu)
        s = np.linspace(-1, 1, ns)
        Ug, Sg = np.meshgrid(u, s, indexing='ij')
        # its outline: narrow and thick at the foot, broad and frilly above, closing over the heart at the top
        round_ = np.interp(Ug, [0, .10, .35, .65, .85, .95, 1], [.52, .74, .95, 1.0, .88, .66, .40 if f < .7 else .56])
        broad = np.interp(Ug, [0, .15, .45, .75, .93, 1], [.62, .70, .90, 1.0, .74, .30])
        an = Sg * half * broad
        z = bot + (top - bot) * Ug - .010 * Sg ** 2 * Ug * (1 if outer else .5)
        ph = r.uniform(0, 6, 4)
        frill = step(.35, .95, Ug) * (.25 + .75 * np.abs(Sg))
        rad = R * round_ + .0017 * frill * np.sin(an * (7 if outer else 4) + Ug * 19 + ph[0]) + .0007 * np.sin(Ug * 31 + ph[1] + Sg * 5)
        if outer and i >= N - 3:                                            # the last ones stand off a little at their tips
            rad = rad + .0065 * step(.72, 1.0, Ug) * (.4 + .6 * (i - N + 4) / 3)
        # a thick white rib down its middle that gets thinner to the tip
        rib = np.exp(-(Sg * broad / .33) ** 2)
        thick = (.0015 + (.0056 if outer else .0040) * rib * np.interp(Ug, [0, .5, 1], [1, .62, .06])) * (.75 + .25 * f)
        thick = np.where(np.abs(Sg) > .99, .0005, thick)
        sheets = []
        for way_ in (.5, -.5):
            q = np.maximum(rad + way_ * thick, .0012)
            sheets.append(np.stack([np.cos(phi + an) * q, np.sin(phi + an) * q, z], -1).reshape(-1, 3))
        v = np.concatenate(sheets)
        k = nu * ns
        t = []
        for x in range(nu - 1):
            for y in range(ns - 1):
                a_, b_, c_, d_ = x * ns + y, x * ns + y + 1, (x + 1) * ns + y, (x + 1) * ns + y + 1
                t += [(a_, b_, d_), (a_, d_, c_), (a_ + k, d_ + k, b_ + k), (a_ + k, c_ + k, d_ + k)]
        rim = [x * ns for x in range(nu)] + [(nu - 1) * ns + y for y in range(1, ns)] + [x * ns + ns - 1 for x in range(nu - 2, -1, -1)] + [y for y in range(ns - 2, 0, -1)]
        for p, q in zip(rim, rim[1:] + rim[:1]):
            t += [(p, q, q + k), (p, q + k, p + k)]
        t = np.array(t)
        if np.einsum('ij,ij->i', v[t][:, 0], np.cross(v[t][:, 1], v[t][:, 2])).sum() < 0:
            t = t[:, ::-1]
        assert closed(t)
        x = (Sg * .5 + .5).reshape(-1)
        y = (1 - Ug).reshape(-1)
        uv = np.concatenate([np.stack([(1.5 + x * 125) / 256, (1.5 + y * 124) / 256], -1), np.stack([(129.5 + x * 125) / 256, (1.5 + y * 124) / 256], -1)])
        put(v, t, uv)
    # its foot, where it was cut off: a low white cone that holds all of them
    K = 9
    o = Body([((0, 0, z), (1, 0, 0), (0, 1, 0), np.full(K, q)) for z, q in ((.0, .0002), (.0002, .0165), (.006, .0185), (.016, .0120), (.030, .0050), (.034, .0002))], K)
    put(o.v, o.t, np.stack([.52 + .18 * o.u, .52 + .18 * o.w], 1))
    v, n, uv, t = np.concatenate(b_v), np.concatenate(b_n), np.concatenate(b_u), np.concatenate(b_t)
    # it lies, its foot at +Z, a little bent
    v, n = v * [1, 1, -1], n * [1, 1, -1]
    t = t[:, ::-1]
    v[:, 2] += LONG / 2
    lean = .0035 * np.cos(v[:, 2] * 20)
    v[:, 0] += lean
    low = v[:, 1].min()
    v[:, 1] -= low
    b = Skin(v, n, uv, t)
    L0, L1 = v[:, 2].min(), v[:, 2].max()
    spine = []
    for z in np.linspace(L0, L1, 16):
        near = v[np.abs(v[:, 2] - z) < .010]
        lo, hi = near[:, :2].min(0), near[:, :2].max(0)
        spine.append(np.append([.0035 * np.cos(z * 20), -low], max((hi - lo).max() / 2, .010)))
    # the leaf: a white rib that branches, crinkled pale green between its veins, a greener frill. Top of the picture is its tip
    M = 128
    Y, X = np.meshgrid(np.linspace(0, 1, M), np.linspace(-1, 1, M), indexing='ij')
    U_ = 1 - Y
    veil = fine('leather_wrinkled', 14)
    vein = np.zeros((M, M))
    for side in (-1, 1):
        for j in range(11):                                                 # veins that leave the rib one after the other, never two across from each other
            y0 = .10 + j * .082 + (.041 if side > 0 else 0)
            d = (U_ - y0) - .36 * np.maximum(X * side, 0) ** .8 - .012 * np.sin(X * 14 + j)
            vein = np.maximum(vein, step(.020 - .007 * np.abs(X), .004, np.abs(d)) * (X * side > 0) * step(1.0, .75, np.abs(X)))
    rough = at(veil, X * 150 + 200, Y * 190)
    rough = (rough - rough.mean()) / rough.std()
    wide_ = np.interp(U_, [0, .25, .6, .9, 1], [.62, .42, .17, .05, .01])
    rib = step(wide_ * 1.25, wide_ * .70, np.abs(X + .02 * np.sin(U_ * 9)))
    pics = []
    for face in (0, 1):
        leaf_ = mix(hexc('#56702a'), hexc('#8fa64a'), L3(step(-1.8, 1.7, rough)))
        leaf_ = mix(leaf_, hexc('#b9bf78'), L3(step(.75, .15, U_) * .75))    # paler to the foot
        leaf_ = mix(leaf_, hexc('#46611f'), L3(step(.80, 1.0, np.maximum(np.abs(X), U_ * 1.02)) * .55 * step(.25, .6, U_)))
        leaf_ = mix(leaf_, hexc('#c3ca92'), L3(vein * .72))
        white = mix(hexc('#b6c2b2'), hexc('#dfebe6'), L3(step(-1.6, 1.8, rough * .5 + np.sin(X * 60) * .8)))
        c_ = mix(leaf_, white, L3(rib * .96))
        if face:
            c_ = mix(c_, hexc('#a8ad70'), .28)
        pics.append(c_)
    top_ = np.concatenate(pics, 1)
    # the cut: the heart is pale yellow, the ribs are white, outside it gets greener
    N_ = 128
    x, y, s, w = raster(1.06, N_)
    gr = ndimage.gaussian_filter(r.random((N_, N_)), 1.3, mode='wrap')
    gr = (gr - gr.mean()) / gr.std()
    k = mix(hexc('#cdce9a'), hexc('#dbe6da'), L3(step(.05, .55, s)))
    k = mix(k, hexc('#a5b06a'), L3(step(.70, 1.0, s) * .7))
    k = k * L3(1 + .05 * gr)

    def touch(sheet):
        q = mix(hexc('#a6ae9e'), hexc('#d9e3dc'), L3(step(-1.5, 1.5, rough[:60, :60])))
        return _patch(sheet, q, 130, 130, 60)
    b.touch = touch
    write('Cabbage', b, top_, k, (L0, L1, spine))


# ------------------------------------------------------------ tofu: a firm block with round edges, on its sides the cloth it was pressed in
def tofu():
    H = np.array([.0375, .0185, .0475])                                     # half of it
    e = .0042
    # a box whose edges are round: rings along Z, each a rounded rectangle
    def ring(hx, hy, rr, K=20):
        a = (np.arange(K) + .5) / K * 2 * np.pi
        # four corners of five places each
        out = []
        for c_, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for j in range(K // 4):
                g = (c_ + j / (K // 4 - 1)) * np.pi / 2
                out.append((sx * (hx - rr) + np.cos(g) * rr, sy * (hy - rr) + np.sin(g) * rr))
        return np.array(out)
    zs, rings = [], []
    for z, d in ((-H[2], e), (-H[2] + e * .30, e * .30), (-H[2] + e, 0), (-.017, -.0004), (.015, -.0006), (H[2] - e, 0), (H[2] - e * .30, e * .30), (H[2], e)):
        rings.append(ring(H[0] - d, H[1] - d, e)), zs.append(z)
    K = len(rings[0])
    P = np.array([np.concatenate([q, np.full((K, 1), z)], 1) for q, z in zip(rings, zs)])
    r = np.random.default_rng(2)
    P[..., 0] += .0006 * np.sin(P[..., 2] * 70 + P[..., 1] * 90)
    P[..., 1] += .0005 * np.sin(P[..., 2] * 55 + P[..., 0] * 80 + 1)
    n_ = len(P)
    v = np.concatenate([P.reshape(-1, 3), [P[0].mean(0)], [P[-1].mean(0)]])
    t = []
    for i in range(n_ - 1):
        for j in range(K):
            a_, b_ = i * K + j, i * K + (j + 1) % K
            t += [(a_, b_, b_ + K), (a_, b_ + K, a_ + K)]
    for j in range(K):
        t += [(len(v) - 2, (j + 1) % K, j), (len(v) - 1, (n_ - 1) * K + j, (n_ - 1) * K + (j + 1) % K)]
    t = np.array(t)
    if np.einsum('ij,ij->i', v[t][:, 0], np.cross(v[t][:, 1], v[t][:, 2])).sum() < 0:
        t = t[:, ::-1]
    assert closed(t)
    n = soft_normals(v, t)
    # every triangle takes its picture from the side it looks to
    tri = v[t]
    g = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    ax = np.abs(g).argmax(1)
    M = .0485
    uv = np.zeros((len(t), 3, 2))
    for k, (p, q, ox, oy) in {0: (2, 1, 1.5, 79.0), 1: (2, 0, 1.5, 1.5), 2: (0, 1, 130.0, 79.0)}.items():
        on = ax == k
        uv[on, :, 0] = (ox + (tri[on][..., p] + M) / (2 * M) * 124) / 256
        uv[on, :, 1] = (oy + (tri[on][..., q] + (H[1] if q == 1 else H[0])) / (2 * M) * 124) / 256
    top = (ax == 1) & (g[:, 1] < 0)
    uv[top, :, 0] += 128 / 256
    vv, nn, tt = v[t].reshape(-1, 3), n[t].reshape(-1, 3), np.arange(len(t) * 3).reshape(-1, 3)
    vv[:, 1] += H[1]
    b = Skin(vv, nn, uv.reshape(-1, 2), tt)
    Y, X = np.mgrid[0:128, 0:256]
    weave = (np.sin(X * 2 * np.pi / 5.0 + .6 * np.sin(Y * .21)) + np.sin(Y * 2 * np.pi / 5.0 + .6 * np.sin(X * .17))) * .5
    soft = ndimage.gaussian_filter(r.random((128, 256)), 9, mode='wrap')
    soft = (soft - soft.mean()) / soft.std()
    grain = ndimage.gaussian_filter(r.random((128, 256)), .9, mode='wrap')
    grain = (grain - grain.mean()) / grain.std()
    c = mix(hexc('#cbd5dc'), hexc('#e9f2fb'), L3(step(-2.2, 2.0, weave * .55 * step(-1.2, .6, soft) + soft * .6 + grain * .25)))
    pores = ndimage.gaussian_filter((r.random((128, 256)) > .9965).astype(float), .8) * 5
    c = mix(c, hexc('#8f876a'), L3(np.clip(pores, 0, 1) * .6))
    N_ = 128
    soft = ndimage.gaussian_filter(r.random((N_, N_)), 5, mode='wrap')
    soft = (soft - soft.mean()) / soft.std()
    gr = ndimage.gaussian_filter(r.random((N_, N_)), .8, mode='wrap')
    gr = (gr - gr.mean()) / gr.std()
    k = mix(hexc('#d5dfe7'), hexc('#dfe9f2'), L3(step(-2, 2, soft * .7 + gr * .5)))
    holes = ndimage.gaussian_filter((r.random((N_, N_)) > .993).astype(float), .7) * 4
    k = mix(k, hexc('#9a947a'), L3(np.clip(holes, 0, 1) * .22))
    spine = [np.array([0, H[1], H[0] * 1.15]) for _ in range(16)]
    write('Tofu', b, c, k, (-H[2], H[2], spine))


# ------------------------------------------------------------ star anise: seven boats round a middle, each open along its back with a brown seed in it. Seven, never eight: no cross
def star():
    r = np.random.default_rng(11)
    V, N_, U, T = [], [], [], []
    count = 0

    def put(v, t, u):
        nonlocal count
        if np.einsum('ij,ij->i', (v - v.mean(0))[t][:, 0], np.cross(v[t][:, 1] - v[t][:, 0], v[t][:, 2] - v[t][:, 0])).sum() < 0:
            t = t[:, ::-1]
        assert closed(t)
        V.append(v), N_.append(soft_normals(v, t)), U.append(u), T.append(t + count)
        count += len(v)
    for i in range(7):
        a = 2 * np.pi * i / 7 + r.uniform(-.07, .07)
        L = .0170 * r.uniform(.86, 1.06)
        rows = []
        up = r.uniform(.0, .0016)
        for s, w, h in ((.10, .0019, .0040), (.34, .0036, .0062), (.62, .0038, .0066), (.86, .0019, .0052)):
            # half a pointed oval with a groove along its top: keel, flank, lip, groove, lip, flank
            y0 = up * s + .0016 * s ** 2
            q = np.array([(0, 0), (w * .86, h * .42), (w * .62, h * .96), (0, h * .46), (-w * .62, h * .96), (-w * .86, h * .42)])
            rows.append(np.stack([np.full(6, s * L), y0 + q[:, 1], q[:, 0]], -1))
        P = np.array(rows)
        v = np.concatenate([P.reshape(-1, 3), [[.0006, .0022, 0]], [[L * 1.10, up + .0016 + .0058, 0]]])
        t = []
        for j in range(3):
            for k in range(6):
                a_, b_ = j * 6 + k, j * 6 + (k + 1) % 6
                t += [(a_, b_, b_ + 6), (a_, b_ + 6, a_ + 6)]
        for k in range(6):
            t += [(24, (k + 1) % 6, k), (25, 18 + k, 18 + (k + 1) % 6)]
        # on its sheet: along is from the middle to the tip, across goes round from keel to groove, both flanks the same
        across = np.array([.03, .40, .74, .97, .74, .40])
        u = np.concatenate([np.stack([np.repeat([.10, .34, .62, .86], 6), np.tile(across, 4)], -1), [[.02, .5]], [[.99, .72]]])
        u = (u * [122, 58] + [3, 3]) / 128 * [1, 1]
        c, s_ = np.cos(a), np.sin(a)
        R = np.array([[c, 0, s_], [0, 1, 0], [-s_, 0, c]])
        put(v @ R.T, np.array(t), u)
        # the seed: shiny, lies in the groove
        o = np.array([.50 * L, up * .5 + .0049, 0])
        e = np.array([[.0036, 0, 0], [0, .0014, 0], [0, 0, .0016], [-.0036, 0, 0], [0, -.0012, 0], [0, 0, -.0016]]) + o
        put(e @ R.T, np.array([(0, 1, 2), (1, 3, 2), (3, 4, 2), (4, 0, 2), (1, 0, 5), (3, 1, 5), (4, 3, 5), (0, 4, 5)]), np.stack([(66 + np.array([26, 14, 14, 2, 14, 14])) / 128, (66 + np.array([14, 8, 22, 14, 24, 6])) / 128], -1))
    # the little middle they all hang on
    k = 7
    a = np.arange(k) / k * 2 * np.pi
    v = np.concatenate([[[0, .0052, 0]], np.stack([np.cos(a) * .0030, np.full(k, .0030), np.sin(a) * .0030], -1), [[0, .0004, 0]]])
    t = np.array([(0, 1 + (i + 1) % k, 1 + i) for i in range(k)] + [(k + 1, 1 + i, 1 + (i + 1) % k) for i in range(k)])
    put(v, t, np.full((k + 2, 2), .10))
    v, n, u, t = np.concatenate(V), np.concatenate(N_), np.concatenate(U), np.concatenate(T)
    v[:, 1] -= v[:, 1].min()
    b = Skin(v, n, u * .5, t)
    M = 128
    bark = fine('bark_dark-rough', 18)
    Y, X = np.mgrid[0:M, 0:M] / M
    g = at(bark, X * 220, Y * 500)
    g = (g - g.mean()) / g.std()
    g2 = at(bark, X * 90 + 40, Y * 160)
    g2 = (g2 - g2.mean()) / g2.std()
    c = mix(hexc('#3c2114'), hexc('#7d4a28'), L3(step(-1.8, 1.9, g * .5 + g2 * .7)))
    lip_ = np.exp(-((Y * 128 - 3 - .76 * 58) / 4.5) ** 2) * (Y < .5)
    c = mix(c, hexc('#a06a3c'), L3(lip_ * .75))                              # the split edge is paler, inside it is smooth and light brown
    c = mix(c, hexc('#8a5228'), L3(step(.40, .47, Y) * (Y < .5) * .8))
    seed = mix(hexc('#4a2410'), hexc('#93551f'), L3(step(-1.5, 1.5, g2 * .5)))
    d = np.hypot((X * 128 - 76) / 6, (Y * 128 - 76) / 4)
    seed = mix(seed, hexc('#d9a468'), L3(np.exp(-d ** 2) * .8))
    on = (X > .5) & (Y > .5)
    c = np.where(on[..., None], seed, c)
    N0 = 128
    w = ndimage.gaussian_filter(r.random((N0, N0)), 2.2, mode='wrap')
    k_ = mix(hexc('#6e4020'), hexc('#a87444'), L3(step(.40, .60, w)))
    y1 = v[:, 1].max()
    spine = [np.array([0, 0, .0200]) for _ in range(16)]
    write('Star_Anise', b, np.concatenate([c, c], 1), k_, (0.0, y1, spine))


ginger()
cabbage()
tofu()
star()
glb.save(os.path.join(OUT, 'foods.glb'))
print('\n'.join(notes))

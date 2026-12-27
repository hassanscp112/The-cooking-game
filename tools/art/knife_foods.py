"""The foods the knife thread made for soup, pizza and grill: game/cutting/art/foods.glb, a sheet for each, and their lines for
game/cutting/part.gd. Shapes in metres before BIG. In no cut there may be a cross: chambers, ribs and cloves are always odd in number.
    python tools/art/knife_foods.py SCANS_DIR game/cutting/art"""
from foodkit import *  # noqa
from foodkit import _patch  # noqa
from sdfkit import cone, smax  # noqa

L3 = lambda q: q[..., None]
way = lambda a, b: (a - b + np.pi) % (2 * np.pi) - np.pi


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


SPOT = (.52, .52, .72, .72)                  # where the green of the stalks is on the sheet


def hollow(b, f, lo, hi, cell, tris, spot):
    """a room inside a body, f: a distance in centimetres, below 0 in the room. spot(middle, normal) says for every triangle which
    piece of the sheet it takes and gives a way to find the place there"""
    v, t = mesh(f, lo, hi, cell, tris)
    n = -normals_of(f, v)                    # the walls look into the room
    q = v[t]
    if np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])).sum() > 0:
        t = t[:, ::-1]
    g = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    print('  room: %d triangles, %d look the wrong way' % (len(t), (np.einsum('ij,ij->i', g, n[t].mean(1)) < 0).sum()))
    uv = spot(v[t], n[t])
    b.t = np.concatenate([b.t, np.arange(len(t) * 3).reshape(-1, 3) + len(b.v)])
    b.v, b.n = np.concatenate([b.v, v[t].reshape(-1, 3) / 100]), np.concatenate([b.n, n[t].reshape(-1, 3)])
    b.extra = np.concatenate([getattr(b, 'extra', np.zeros((0, 2))), uv.reshape(-1, 2)])


# ------------------------------------------------------------ bell pepper: lying along Z on two of its three lobes, the stalk at +Z.
# Really hollow: three ribs, a white core with the seeds. Dark green, one shoulder is just turning red
def pepper():
    K = 21
    prof = np.array([(-.0305, 0), (-.0325, .0060), (-.0360, .0130), (-.0365, .0190), (-.0325, .0250), (-.0230, .0292), (-.0090, .0318), (.0060, .0335), (.0190, .0346), (.0285, .0325),
                     (.0350, .0272), (.0375, .0200), (.0355, .0130), (.0310, .0080), (.0300, 0)])
    lobe = lambda a: np.abs(np.cos(1.5 * (a - np.pi / 2))) ** .50             # 1 on a lobe, 0 in the furrow between two
    deep = lambda z: .27 - .095 * np.exp(-((z - .004) / .018) ** 2)
    much = lambda z, a: (1 - deep(z) * (1 - lobe(a))) * (1 + .018 * np.sin(2 * a + 40 * z) + .012 * np.sin(5 * a - 60 * z + 1))
    mid = lambda z: np.array([.0022 * np.sin(z * 50 + .4), .0012 * np.sin(z * 70), 0])
    a = turn(K)
    b = Body([(mid(z) + [0, 0, z], [1, 0, 0], [0, 1, 0], r * much(z, a)) for z, r in prof], K)
    top = mid(.030) + [0, 0, .0302]
    b.add(stick([top + [0, 0, d] for d in (-.0012, -.0006, .0016, .0040, .0046)], [.0002, .0098, .0106, .0052, .0002], 10), SPOT)
    b.add(stick([top + q for q in ([0, 0, .003], [0, 0, .0036], [.0006, .0008, .011], [.0024, .0030, .019], [.0056, .0062, .0255], [.0060, .0066, .0262])], [.0002, .0046, .0036, .0034, .0045, .0002], 6), SPOT)
    # the room
    out = slice(3, 12)                                                         # the outer wall only, not the dents at both ends
    Rz = lambda z: np.interp(z, prof[out, 0], prof[out, 1])
    seedy = Noise(3)

    def room(p):
        z = p[..., 2] / 100
        m = np.stack([.0022 * np.sin(z * 50 + .4), .0012 * np.sin(z * 70)], -1) * 100
        x, y = p[..., 0] - m[..., 0], p[..., 1] - m[..., 1]
        r, w = np.hypot(x, y), np.arctan2(y, x)
        d = (r - (Rz(z) * much(z, w) * 100 - .42)) * .85
        d = smax(d, p[..., 2] - 3.02, .5)
        d = smax(d, -2.72 - p[..., 2], .5)
        inner = np.interp(p[..., 2], [-2.6, .2, 1.3], [2.9, 1.9, -1.0])        # so far in the ribs reach
        for k in range(3):
            c = np.pi / 6 + k * 2 * np.pi / 3
            u, s = x * np.cos(c) + y * np.sin(c), -x * np.sin(c) + y * np.cos(c)
            s = s + (.30, -.22, .34)[k] * np.sin(u * 1.25 + k) * step(0, .8, u)        # grown, not built
            d = smax(d, -np.maximum(np.abs(s) - .10, np.maximum(inner, 0) - u), .10)
        core = cone(np.stack([x, y, p[..., 2]], -1), (0, 0, 3.3), (0, 0, 1.45), 1.30, .55) - .55 * (seedy(p, 2.6) - .5)
        return smax(d, -core, .12)

    def place(v, n):
        c = v.mean(1)
        w = np.arctan2(v[..., 1], v[..., 0])
        far = np.hypot(c[:, 0], c[:, 1])
        inwards = (n[..., 0] * v[..., 0] + n[..., 1] * v[..., 1]).mean(1) < 0
        core = ~inwards & (c[:, 2] > .9) & (far < 1.6)
        wall = np.stack([.77 + .21 * np.abs(w) / np.pi, .53 + .43 * np.clip((v[..., 2] + 2.8) / 5.9, 0, 1)], -1)
        seed = np.stack([.53 + .18 * np.abs(w) / np.pi, .77 + .19 * np.clip((v[..., 2] - .8) / 2.3, 0, 1)], -1)
        return np.where(core[:, None, None], seed, wall)
    hollow(b, room, (-3.6, -3.6, -3.0), (3.6, 3.6, 3.4), .11, 420, place)
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    L0, L1 = -.0365, .0375
    spine = [np.append((mid(z) - [0, low, 0])[:2], max(Rz(np.clip(z, -.0345, .0360)), .010)) for z in np.linspace(L0, L1, 16)]
    # skin: apple skin without its colour; pores, long soft streaks, and where the sun was it turns
    T, A = around()
    Z = np.interp(T, b.w[::K + 1][:len(prof)], prof[:, 0])
    mask = ndimage.binary_erosion(lum(raw('food_apple-skin')) > .08, iterations=6).astype(float)
    c = quilt(read(folder('food_apple-skin')), (.02, .02, .98, .80), 512, 256, 90, 8, mask)
    g = lum(c)
    g = ndimage.gaussian_filter(g / ndimage.gaussian_filter(g, 14, mode='wrap'), 1.0)
    pores = fine('leather_fine-brown', 10)
    sun = np.exp(-(way(A, 1.0) / .80) ** 2 - ((Z - .020) / .022) ** 2) * 1.12 + .16 * (at(fine('leather_cracked', 90), A * 80, T * 200) - 1) * 3 + .10 * np.sin(A * 7 + T * 9)
    green_ = mix(hexc('#1f3a12'), hexc('#43641f'), L3(step(.62, 1.40, g + .10 * np.sin(A * 4 + T * 3))))
    red_ = mix(hexc('#76190b'), hexc('#9d3015'), L3(step(.62, 1.40, g)))
    c = mix(green_, hexc('#6b5a1c') * L3(.8 + .3 * g), L3(step(.30, .55, sun)))
    c = mix(c, red_, L3(step(.50, .85, sun)))
    c = c * L3(np.clip(.6 + .4 * at(pores, A * 163, T * 400), .82, 1.12))
    c = mix(c, c * [.62, .60, .55], L3(step(.32, .02, lobe(A)) * .65))                                 # darker down in the furrows
    c = mix(c, hexc('#7c8a3c'), L3(step(.07, .0, T) * .5))
    c = mix(c, hexc('#5c6a2c'), L3(step(.90, .97, T) * .5))
    r = np.random.default_rng(6)
    for _ in range(7):                                                                                 # a few scratches and corky dots
        t0, a0, w = r.uniform(.2, .8), r.uniform(0, 2 * np.pi), r.uniform(.5, 1.0)
        c = mix(c, hexc('#8f8650'), L3(step(1.0, .5, np.hypot(way(A, a0) / (.05 * w), (T - t0) / (.012 * w))) * .6))
    # cut: a thin dark skin, juicy flesh that gets paler to the inside, white ribs, seeds round the core
    X, Y, s, a = raster()
    v = even(lum(read(folder('leather_cracked'))), 9)
    v = at(v, 300 + X * 230, 420 + Y * 230) / v.std()
    turned_ = np.exp(-(way(a, 1.0) / .7) ** 2)
    lob = s / (1 - .18 * (1 - lobe(a)))
    flesh = mix(hexc('#c3cf7e'), hexc('#6f9434'), L3(step(.80, .96, lob + .012 * v)))
    flesh = mix(flesh, mix(hexc('#dca061'), hexc('#c04a22'), L3(step(.80, .96, lob + .012 * v))), L3(turned_ * .85))
    pith = mix(hexc('#d9d3a0'), hexc('#efe8c4'), L3(step(-1.4, 1.5, v)))
    k = mix(pith, flesh, L3(step(.66, .84, lob)))
    for j in range(17):
        w0, s0 = j * 2.39996, .17 + .17 * ((j * 7) % 5) / 4
        x0, y0 = s0 * np.cos(w0), s0 * np.sin(w0)
        q = np.hypot((X - x0) * np.cos(w0) + (Y - y0) * np.sin(w0), 1.5 * (-(X - x0) * np.sin(w0) + (Y - y0) * np.cos(w0))) / .062
        k = mix(k, hexc('#8d6f2c'), L3(step(1.35, 1.05, q) * .8))
        k = mix(k, hexc('#f1dc9c'), L3(step(1.0, .8, q)))
    k = mix(k, mix(hexc('#2c4a16'), hexc('#8f2210'), L3(turned_)), L3(step(.955, .985, lob)))

    def touch(sheet):
        stalk = grade(read(folder('bark_dark-rough'), (.1, .1, .4, .4), 64), .55, .95, (.92, 1.10, .52))
        sheet = _patch(sheet, stalk, 131, 131, 60)
        n = 60
        h, w = 122, n
        yy, xx = np.meshgrid(np.linspace(0, 1, h), np.linspace(0, 1, w), indexing='ij')
        vein = at(fine('leather_wrinkled', 12), xx * 200, yy * 330)
        wall = mix(hexc('#93ab4e'), hexc('#c6d08a'), L3(step(.75, 1.25, vein))) * L3(.80 + .20 * step(0, .35, yy))
        wall = mix(wall, hexc('#cf8a4c'), L3(np.exp(-((xx - .32) / .20) ** 2 - ((yy - .72) / .30) ** 2) * .55))
        sheet[131:131 + h, 194:194 + w] = wall
        yy, xx = np.meshgrid(np.arange(60) / 60, np.arange(60) / 60, indexing='ij')
        seeds = np.zeros((60, 60, 3)) + mix(hexc('#cfc58c'), hexc('#ebe3b8'), .5)
        rr = np.random.default_rng(8)
        for i in range(34):
            x0, y0 = (i % 6 + .5 * ((i // 6) % 2) + rr.uniform(-.15, .15)) / 6, (i // 6 + .3 + rr.uniform(-.15, .15)) / 6
            q = np.hypot(xx - x0, (yy - y0) * 1.25) / .080
            seeds = mix(seeds, hexc('#86682a'), L3(step(1.35, 1.0, q) * .8))
            seeds = mix(seeds, hexc('#f0d998'), L3(step(1.0, .75, q)))
        sheet[193:193 + 60, 131:131 + 60] = seeds
        return sheet
    b.touch = touch
    write('Pepper', b, size(c, S, S // 2), size(k, 128, 128), (L0, L1, spine))


# ------------------------------------------------------------ meat for the shawarma: big, boned, out of its marinade. It lies along Z, and the
# long knife takes one thin sheet after the other off its end
def smooth(b):
    """normals for a skin whose points were moved: one for every place"""
    at_, i = np.unique(np.round(b.v, 6), axis=0, return_inverse=True)
    i = i.reshape(-1)
    g = np.cross(b.v[b.t[:, 1]] - b.v[b.t[:, 0]], b.v[b.t[:, 2]] - b.v[b.t[:, 0]])
    n = np.zeros_like(at_)
    for k in range(3):
        np.add.at(n, i[b.t[:, k]], g)
    b.n = (n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12))[i]


def log(name, K, L, R, wide, thick, form, inside, skin):
    """thick: [how far along 0..1, how thick] from end to end; form(angle, along): its outline, 1 = round"""
    a = turn(K)
    mid = lambda t: np.array([.006 * np.sin(t * 4 + .5), R * wide[1], 0])
    rings = []
    for t, s in thick:
        r = R * s * form(a, t)
        flat = np.where(np.sin(a) < 0, np.minimum(1, .86 / np.maximum(-np.sin(a), .01)), 1)                    # it lies on a flat side
        rings.append((mid(t) + [0, 0, (t - .5) * L], [wide[0], 0, 0], [0, wide[1], 0], r * flat))
    b = Body(rings, K)
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    T, A = around()
    X, Y, s, w = raster()
    sh = np.array(thick)
    spine = [np.append((mid(t) - [0, low, 0])[:2], R * max(np.interp(t, sh[1:-1, 0], sh[1:-1, 1]), .72)) for t in np.linspace(0, 1, 16)]
    write(name, b, size(skin(T, A), S, S // 2), size(inside(X, Y, s, w), 128, 128), (-L / 2, L / 2, spine), ', wide = Vector2(%.2f, %.2f)' % wide)


def rub(T, A, dark, light, spice, seed):
    """what the marinade left on it: oily, thicker in some places, and full of ground spices"""
    v = at(fine('leather_cracked', 40), A * 160, T * 330)
    big = ndimage.gaussian_filter(at(fine('leather_wrinkled', 90), A * 80, T * 260), 5, mode='wrap')
    big = (big - big.mean()) / big.std()
    c = mix(dark, light, L3(step(-1.6, 1.8, big * .8 + (v - 1) * 4)))
    r = np.random.default_rng(seed)
    for tone, many, wide in spice:
        d = np.zeros(T.shape)
        d[r.integers(0, T.shape[0], many), r.integers(0, T.shape[1], many)] = 2 * np.pi * wide ** 2
        c = mix(c, hexc(tone), L3(step(.25, .65, ndimage.gaussian_filter(d, wide, mode='wrap')) * .85))
    return c


ENDS = [(0, 0), (0, .42), (.012, .66), (.045, .84), (.11, .95), (.20, 1.0), (.34, 1.03), (.50, 1.04), (.66, 1.02), (.80, .97), (.89, .90), (.955, .77), (.988, .58), (1, .36), (1, 0)]


def marinated_beef():
    form = lambda a, t: 1 + wob(a, (2, .035, t * 2 + .4), (3, .040, 1 + t * 2), (5, .014, t * 5))

    def inside(X, Y, s, w):
        # three muscles that grow together: the seams between them stay far from each other
        c, _, _ = beef_cut(X, Y, [([(-.80, -.40), (-.40, -.20), (-.36, .24), (-.06, .82)], .030), ([(.00, -.84), (.26, -.40), (.24, .04), (.74, .36)], .027)], 11, 20)
        c = mix(c, hexc('#36130b'), L3(step(.80, .95, s) * .80))                            # so deep the marinade went in
        return mix(c, hexc('#4e2212'), L3(step(.95, .99, s)))

    def skin(T, A):
        return rub(T, A, hexc('#33140d'), hexc('#643020'), (('#1a0d08', 420, 1.1), ('#9a5a28', 260, 1.0), ('#55521f', 150, 1.2)), 4)
    log('Marinated_Beef', 24, .210, .058, (1.16, .94), ENDS, form, inside, skin)


def threads(X, Y, lean, seed, blotch=.8):
    """light meat: fine soft fibres and short pale ends of bundles. No long dark lines, they made it look like sawn wood. lean: which way they run"""
    grain, hide = even(lum(read(folder('wood_oiled-dark'))), 9), even(lum(read(folder('leather_cracked'))), 14)
    v = at(hide, 300 + X * 230, 500 + Y * 230) / hide.std()
    x, y = X + .010 * v, Y + .010 * v
    along, over = x * np.cos(lean) + y * np.sin(lean), y * np.cos(lean) - x * np.sin(lean)
    f = at(grain, 200 + seed * 37 + along * 70, 300 + over * 300) / grain.std()
    ends = cloud((512, 512), seed, 11, 2.6)
    soft = cloud((512, 512), seed + 1, 34, 22)
    return .45 * f + .35 * v + blotch * at(soft, along * 190, over * 190), step(.9, 1.7, at(ends, along * 190, over * 190))


def marinated_chicken():
    """boned thighs, one laid over the other and pressed: every cut goes through four of them, with yellow red marinade in between. The seams run
    side by side and never meet, so they can't make a cross. Its first picture, with short dark lines and a dark even edge, looked like sawn wood"""
    form = lambda a, t: 1 + .055 * np.abs(np.sin(a * 1.5 + t * 3.0 + .5)) + wob(a, (2, .03, t * 3 + 2), (5, .018, t * 9)) - .03
    leans = np.array([.4, 2.7, .15, 2.4])
    tones = np.array([1.0, .90, 1.05, .93])

    def whose(x, y):
        rows = np.stack([-.46 + .15 * np.sin(x * 2.3 + .4) + .03 * np.sin(x * 7 + 1), .06 + .19 * np.sin(x * 1.9 + 2.5) + .03 * np.sin(x * 6 + 3), .56 + .11 * np.sin(x * 2.6 + 4.6) + .02 * np.sin(x * 8)], -1)
        off = y[..., None] - rows
        return (off > 0).sum(-1), np.abs(off).min(-1), np.where(off > 0, off, 9).min(-1)

    def inside(X, Y, s, w):
        hide = even(lum(read(folder('leather_cracked'))), 14)
        v = at(hide, 300 + X * 230, 500 + Y * 230) / hide.std()
        x, y = X + .03 * np.sin(Y * 9) + .014 * v, Y + .014 * v
        who, gap, under = whose(x, y)
        f, ends = threads(X, Y, leans[who], 5)
        c = mix(hexc('#92755a'), hexc('#c2ac88'), L3(step(-1.9, 1.9, f)))
        c = mix(c, hexc('#d9c9a6'), L3(ends * .55)) * L3(tones[who])
        c = c * L3(1 - .16 * step(.16, .0, under))                                         # each lies a little under the next
        much = step(-1.3, 1.1, np.sin(X * 4.3 + 1.9 * np.sin(Y * 3.1) + .6) + .8 * np.sin(X * 2.1 - Y * 5 + 2))      # here they lie close, there the marinade fills the gap
        c = mix(c, hexc('#b88746'), L3(step(.17, .01, gap) * (.22 + .50 * much)))            # it soaked into both sides
        c = mix(c, hexc('#7d421a'), L3(step(.012 + .040 * much, .004, gap) * (.25 + .60 * much)))
        a = np.arctan2(Y, X)
        thin = .5 + .28 * np.sin(a * 3 + 1.2) + .22 * np.sin(a * 7 + 2 * np.sin(a * 2)) + .10 * f      # the edge: here hardly any, there it went in deep
        c = mix(c, hexc('#bf8c48'), L3(step(.94 - .30 * thin, 1.0, s) * .90))
        return mix(c, hexc('#7c461c'), L3(step(.985 - .055 * thin, 1.0 - .012 * thin, s) * .92))

    def skin(T, A):
        # the same thighs from outside, each folded on itself: soft bulges with creases between them, in their marinade. Its threads run round and
        # slanting, never along: a long brown thing with long streaks is a log
        bend = cloud(T.shape, 31, 60, 40) * .16 + .24 * np.sin(T * 8 + 1) + .02 * cloud(T.shape, 32, 7, 5)
        who, gap, under = whose(np.cos(A + bend), np.sin(A + bend))
        fold = np.array([.42, .60, .38, .55])[who] + .17 * np.sin(A + who * 2.1) + .07 * np.sin(A * 2 + who * 1.3) + .022 * cloud(T.shape, 41, 14, 9)
        off = T - fold
        gap = np.minimum(gap, np.abs(off) * 3.2)
        under = np.minimum(under, np.where(off > 0, off * 3.2, 9))
        open_ = step(-1.0, 1.0, cloud(T.shape, 34, 40, 30))
        crease = step(.10, .0, gap) * (.15 + .75 * open_)
        bulge = step(.0, .42, gap)
        low = step(.34, .0, under) * (.4 + .6 * open_)
        piece = who * 2 + (off > 0)
        lean = np.array([.35, 2.7, 2.35, .2, .55, 2.9, .1, 2.5])[piece]
        f, ends = threads(A * 1.0, T * 3.4, lean, 9)
        flesh = mix(hexc('#94744e'), hexc('#c3a779'), L3(step(-1.9, 1.9, f)))
        flesh = mix(flesh, hexc('#d9c69c'), L3(ends * .6))
        sauce = mix(hexc('#70300f'), hexc('#b2672b'), L3(step(-1.9, 1.9, f + ends * .8)))
        thin = step(.2, 1.9, cloud(T.shape, 33, 16, 12) + .4 * f + .5 * bulge)
        c = mix(sauce, flesh, L3(.10 + .52 * thin))
        c = c * L3((.80 + .26 * bulge) * (1 - .34 * low) * np.array([1, .92, 1.05, .95, .90, 1.04, .96, 1.02])[piece])
        r = np.random.default_rng(9)
        for tone, many, wide in (('#4a1a0c', 260, 1.0), ('#e0b860', 60, .9), ('#454a1c', 240, 1.2)):
            d = np.zeros(T.shape)
            d[r.integers(0, T.shape[0], many), r.integers(0, T.shape[1], many)] = 2 * np.pi * wide ** 2
            c = mix(c, hexc(tone), L3(step(.25, .65, ndimage.gaussian_filter(d, wide, mode='wrap')) * .8))
        return mix(c, hexc('#3a150a'), L3(crease * .80))
    log('Marinated_Chicken', 24, .205, .056, (1.14, .92), ENDS, form, inside, skin)


# ------------------------------------------------------------ garlic: five cloves side by side in one papery skin, standing on its roots. Every clove
# is a closed body of its own: smash the bulb, and they come apart. The paper is a picture; a second one below it shows them peeled
def garlic():
    K, N = 10, 5
    prof = np.array([(0, .30), (.05, 1.05), (.45, 1.95), (1.15, 2.42), (1.95, 2.28), (2.75, 1.55), (3.35, .86), (4.05, .44), (4.75, .34), (4.95, .26)])   # height, how wide: centimetres
    half = np.pi / N
    phi = turn(K)
    b = None
    for j in range(N):
        a0 = j * 2 * half + .35
        big = (1.0, 1.05, .95, 1.03, .97)[j]
        X, Z = np.array([np.cos(a0), 0, np.sin(a0)]), np.array([-np.sin(a0), 0, np.cos(a0)])
        rings = []
        for y, R in prof:
            R = R * (1 + (big - 1) * step(.3, 1.2, y))
            c = np.array([.56 * R, 0])
            r = np.zeros(K)
            for i, f in enumerate(phi):
                d = np.array([np.cos(f), np.sin(f)])
                t = np.linspace(0, 1.3 * R, 400)
                q = c + t[:, None] * d
                rho, th = np.hypot(q[:, 0], q[:, 1]), np.arctan2(q[:, 1], q[:, 0])
                ok = (rho < R * (1 - .20 * np.clip(np.abs(th) / half, 0, 1) ** 2.6)) & (np.abs(q[:, 1]) < q[:, 0] * np.tan(half) - .012) & (q[:, 0] > .05 * R)
                r[i] = t[max(np.argmin(ok) - 1, 0)]
            r = np.minimum(ndimage.gaussian_filter1d(r, .55, mode='wrap'), r * 1.0)
            sway = np.array([.10 * np.sin(y * .8), 0, .07 * np.sin(y * 1.1 + 1)]) * step(2.4, 4.8, y)
            rings.append((np.array([0, y, 0]) + X * c[0] + sway, X, Z, r))
        rings = [(rings[0][0] - [0, .02, 0], X, Z, np.zeros(K))] + rings + [(rings[-1][0] + [0, .06, 0], X, Z, np.zeros(K))]
        o = Body([(c / 100, x, z, r / 100) for c, x, z, r in rings], K)
        if b is None:
            b = o
            b.u = b.u * .996 / N + .002 / N
        else:
            b.add(o, ((j + .002) / N, .006, (j + .998) / N, .494))
    L0, L1 = 0.0, .0495
    spine = [np.array([.0010 * np.sin(h * 80) * step(.024, .048, h), 0, .0007 * np.sin(h * 110 + 1) * step(.024, .048, h)]) for h in np.linspace(L0, L1, 16)]
    spine = [np.array([q[0], q[2], np.interp(h * 100, prof[:, 0], prof[:, 1]) / 100]) for q, h in zip(spine, np.linspace(L0, L1, 16))]
    # paper: thin, dry, drawn together at the top, with violet veins; brown where the roots were
    T, A = around()
    V = A / (2 * np.pi) * N % 1.0                                                 # round one clove; the middle of its back is at 0
    back = np.minimum(V, 1 - V) * 2                                              # 0 on its back .. 1 inside
    peel = lum(read(folder('food_onion')))
    peel = even(peel, 20) / even(peel, 20).std()
    crease = lum(read(folder('paper_creased')))
    crease = even(crease, 30) / even(crease, 30).std()
    lines = ndimage.gaussian_filter(np.random.default_rng(5).normal(size=(256, 512)), (26, .8), mode='wrap')
    lines /= lines.std()
    g = lines * .55 + at(crease, A * 90, T * 240) * .45 + at(peel, A * 80, T * 90) * .25
    c = mix(hexc('#a3937a'), hexc('#d9ccb0'), L3(step(-1.7, 1.5, g)))
    violet = step(.35, 1.7, lines * .8 + .6 * np.sin(A * 5 + 1.1) + .35 * np.sin(A * 13)) * step(.08, .3, T) * step(1.0, .55, T)
    c = mix(c, hexc('#7d4f66'), L3(violet * .55))
    c = mix(c, c * [.70, .62, .54], L3(step(.45, .85, back) * .75))
    c = mix(c, hexc('#6d5334'), L3(step(.16, .02, T + .02 * lines) * .85))
    c = mix(c, hexc('#8d7852'), L3(step(.80, .97, T) * .6))
    # inside: five pale cloves, a green shoot in the middle of each
    X, Y, s, a = raster()
    v = at(even(lum(read(folder('leather_cracked'))), 12), 300 + X * 200, 420 + Y * 200)
    v = v / v.std()
    k = mix(hexc('#cdbb86'), hexc('#e6d9ad'), L3(step(-1.6, 1.4, v)))
    rel = way(a, .35 + np.round((a - .35) / (2 * half)) * 2 * half)
    k = mix(k, hexc('#b59c62'), L3(step(.88, 1.0, np.abs(rel) / half) * step(.1, .3, s) * .7))
    k = mix(k, hexc('#a98f5c'), L3(step(.90, .985, s) * .8))
    qx, qy = s * np.cos(rel) - .56, s * np.sin(rel)
    q = np.hypot(qx / 1.0, qy / .55)
    k = mix(k, hexc('#bcae6c'), L3(step(.20, .13, q) * .8))
    k = mix(k, hexc('#8f9a45'), L3(step(.105, .06, q)))

    def touch(sheet):
        # a clove without its paper: smooth, waxy, faint lines from end to end
        n = 124
        yy, xx = np.meshgrid(np.linspace(0, 1, n), np.linspace(0, 1, n, endpoint=False), indexing='ij')
        ln = ndimage.gaussian_filter(np.random.default_rng(9).normal(size=(n, n)), (14, .8), mode='wrap')
        ln /= ln.std()
        p = mix(hexc('#c3ab71'), hexc('#ddcb98'), L3(step(-1.6, 1.5, ln * .7 + np.cos(xx * 2 * np.pi) * .9)))
        p = mix(p, hexc('#8a6c3a'), L3(step(.13, .03, yy) * .85))
        p = mix(p, hexc('#b3a45e'), L3(step(.72, .98, yy) * .7))
        sheet[130:130 + n, 130:130 + n] = p
        return sheet
    b.touch = touch
    write('Garlic', b, size(c, S, S // 2), size(k, 128, 128), (L0, L1, spine))


# ------------------------------------------------------------ bunches of leaves: every leaf and every stem is a thin closed body of its own.
# They are laid one on the other, each drapes over what lies there already, so nothing goes through anything
class Leaves:
    CELL = .0012

    def __init__(self):
        self.v, self.n, self.w, self.t = np.zeros((0, 3)), np.zeros((0, 3)), np.zeros((0, 2)), np.zeros((0, 3), int)
        self.top = np.zeros((260, 260))                                       # how high it is there already

    def uv(self):
        return self.w

    def put(self, v, t, uv):
        """a closed body. v may name a place twice, once for each side of the leaf: then the light breaks at the rim"""
        n = np.zeros_like(v)
        g = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        for k in range(3):
            np.add.at(n, t[:, k], g)
        self.t = np.concatenate([self.t, t + len(self.v)])
        self.v, self.w = np.concatenate([self.v, v]), np.concatenate([self.w, uv])
        self.n = np.concatenate([self.n, n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)])

    def grid(self, p):
        return [np.clip((q / self.CELL + 130).astype(int), 0, 259) for q in (p[..., 0], p[..., 2])]

    def under(self, p, wide=2):
        i, j = self.grid(p)
        return ndimage.maximum_filter(self.top, wide * 2 + 1)[i, j]

    def cover(self, v, t):
        k = 14
        a, b = np.meshgrid(np.arange(k + 1), np.arange(k + 1))
        on = a + b <= k
        a, b = (a[on] / k)[:, None], (b[on] / k)[:, None]
        for q in v[t]:
            p = q[0] * (1 - a - b) + q[1] * a + q[2] * b
            i, j = self.grid(p)
            np.maximum.at(self.top, (i, j), p[:, 1])

    def leaf(self, mid, faces, uv, thick, gap, stiff):
        """mid: places of the middle sheet, first the rim, then those inside. faces: triangles of one side. It sinks down until it lies on something"""
        near = [set() for _ in mid]
        for f in faces:
            for x in f:
                near[x] |= set(f) - {x}
        own = np.maximum(mid[:, 1], .0010)
        y = np.maximum(own, self.under(mid) + gap)
        for _ in range(stiff):                                                 # stiff: no sharp folds, and never through what is below
            y = np.maximum(.5 * y + .5 * np.array([y[list(q)].mean() for q in near]), np.maximum(self.under(mid) + gap, y - .0015))
        mid = np.stack([mid[:, 0], y, mid[:, 2]], 1)
        g = np.cross(mid[faces[:, 1]] - mid[faces[:, 0]], mid[faces[:, 2]] - mid[faces[:, 0]])
        if g[:, 1].sum() < 0:
            faces = faces[:, ::-1]
        k = len(mid)
        up = mid + np.array([0, .5, 0]) * thick[:, None]
        down = mid - np.array([0, .5, 0]) * thick[:, None]
        self.put(np.concatenate([up, down]), np.concatenate([faces, faces[:, ::-1] + k]), np.concatenate([uv, uv + [.5, 0]]))
        self.cover(up, faces)
        return mid


def leaf_skin(name, box, dark, light, soft):
    """one leaf of a scan pulled into a rectangle: across from rim to rim, down from the tip to the stalk; its own light and dark, new green"""
    c, on = np.asarray(read(folder(name)), float), np.asarray(Image.open(os.path.join(folder(name), 'opacity.jpg')).convert('L'), float) > 128
    n = c.shape[0]
    on = ndimage.binary_erosion(np.asarray(Image.fromarray(on).resize((n, n))), iterations=3)
    c = c[tuple(ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True))]      # its colour goes on past its rim
    x0, y0, x1, y1 = [int(q * n) for q in box]
    rows = [np.nonzero(on[y, x0:x1])[0] for y in range(y0, y1)]
    ys = np.array([y0 + k for k, r in enumerate(rows) if len(r) > 6])
    a = ndimage.gaussian_filter1d(np.array([x0 + r.min() for r in rows if len(r) > 6], float), soft)
    b = ndimage.gaussian_filter1d(np.array([x0 + r.max() for r in rows if len(r) > 6], float), soft)
    m = 127
    v, u = np.meshgrid(np.linspace(0, 1, m) * (len(ys) - 1), np.linspace(.02, .98, m), indexing='ij')
    q = pick(c, np.interp(v, np.arange(len(ys)), a) * (1 - u) + np.interp(v, np.arange(len(ys)), b) * u, np.interp(v, np.arange(len(ys)), ys))
    g = lum(q)
    g = g / ndimage.gaussian_filter(g, 22, mode='nearest')
    g = (g - g.mean()) / g.std()
    return g, mix(hexc(dark), hexc(light), L3(step(-2.0, 1.6, g)))


def greens(sheet, leafs, stem, inside):
    """top: the leaf from above and from below. Below right: the stems. Below left: a cut leaf is the same green everywhere"""
    top = np.zeros((128, 256, 3))
    for k in range(2):
        q = np.pad(leafs[k], ((0, 1), (0, 1), (0, 0)), mode='edge')
        top[:, k * 128:k * 128 + 128] = q
    return top


def bunch(name, b, leafs, stem, inside, more=''):
    v = b.v
    L0, L1 = v[:, 2].min(), v[:, 2].max()
    spine = []
    for z in np.linspace(L0, L1, 16):
        near = v[np.abs(v[:, 2] - z) < .012]
        lo, hi = near[:, :2].min(0), near[:, :2].max(0)
        spine.append(np.append((lo + hi) / 2, max((hi - lo).max() / 2, .008)))
    r = np.random.default_rng(3)
    k = mix(hexc(inside[0]), hexc(inside[1]), L3(ndimage.gaussian_filter(r.random((128, 128)), 1.2) * 6 - 2.5).clip(0, 1))

    def touch(sheet):
        q = ndimage.gaussian_filter(r.random((58, 56)), (9, .8), mode='wrap')
        q = (q - q.mean()) / q.std()
        c = mix(hexc(stem[0]), hexc(stem[1]), L3(step(-1.6, 1.6, q)))
        c = mix(c, hexc(stem[2]), L3(step(.80, 1.0, np.linspace(0, 1, 58))[:, None] * np.ones(56)))
        sheet[196:254, 198:254] = c
        return sheet
    b.touch = touch
    write(name, b, greens(None, leafs, stem, inside), k, (L0, L1, spine), more)


STEMS = (.79, .79, .97, .97)


def stem_of(b, points, r0, r1, k=4):
    p = np.array(points)
    n = len(p)
    o = stick(p, [.0002] + list(np.linspace(r0, r1, n - 2)) + [.0002], k)
    b.put(o.v, o.t, np.stack([STEMS[0] + (STEMS[2] - STEMS[0]) * o.u, STEMS[1] + (STEMS[3] - STEMS[1]) * o.w], 1))
    b.cover(o.v, o.t)


def curve(a, b, c, n):
    t = np.linspace(0, 1, n)[:, None]
    return a * (1 - t) ** 2 + b * 2 * t * (1 - t) + c * t ** 2


def ends_in(points, by=.0006):
    """a first and a last point a hair further out, where the stick closes"""
    p = list(points)
    d0, d1 = p[0] - p[1], p[-1] - p[-2]
    return [p[0] + d0 / np.linalg.norm(d0) * by] + p + [p[-1] + d1 / np.linalg.norm(d1) * by]


# spinach: nine spade-shaped leaves, puckered, their stems together at +Z
def spinach():
    r = np.random.default_rng(12)
    b = Leaves()
    U = np.array([0, .07, .20, .38, .58, .78, .92, 1.0])
    W = np.array([0, .26, .385, .400, .345, .240, .125, 0])
    order = [(-34, .070, .9), (28, .072, 1.0), (-4, .078, 1.0), (46, .058, .85), (-52, .056, .9), (14, .074, 1.05), (-20, .070, 1.0), (36, .060, .9), (2, .064, .95)]
    for i, (ang, long, much) in enumerate(order):
        a = np.radians(ang + r.uniform(-3, 3))
        go, side = np.array([np.sin(a), 0, -np.cos(a)]), np.array([np.cos(a), 0, np.sin(a)])
        base = np.array([np.sin(a) * .016 + r.uniform(-.003, .003), 0, .020 + r.uniform(-.007, .007)])
        end = np.array([((i % 5) - 2) * .0040 + r.uniform(-.0007, .0007), .0034 + (i // 5) * .0052 + (i % 2) * .0012, .073 + r.uniform(-.004, .005)])
        lift = .0022 + i * .0012
        bend = r.uniform(-.25, .25)
        mid, tuck, thick, uv, faces = [], r.uniform(-1, 1), [], [], []
        ph = r.uniform(0, 6, 3)
        for u, w in zip(U, W):
            c = base + go * u * long + side * bend * long * .35 * u ** 2
            hump = lift + .010 * np.sin(u * np.pi * .9) * much
            for s in ((0,) if w == 0 else (-1, 0, 1)):
                rim = abs(s)
                mid.append(c + side * s * w * long * much * (1 + .07 * np.sin(u * 17 + ph[0] + s)) + np.array([0, hump + rim * (.0040 * np.sin(u * 11 + ph[1] + s * 1.3) - .0030), 0]))
                thick.append(.0 if rim or w == 0 else .0030 - .0012 * u)
                uv.append((.25 + s * .237, .492 - u * .484))
        rows = [[0]] + [[1 + 3 * k + q for q in range(3)] for k in range(6)] + [[19]]
        for p, q in zip(rows[:-1], rows[1:]):
            if len(p) == 1:
                faces += [(p[0], q[0], q[1]), (p[0], q[1], q[2])]
            elif len(q) == 1:
                faces += [(p[0], q[0], p[1]), (p[1], q[0], p[2])]
            else:
                for k in range(2):
                    faces += [(p[k], q[k], q[k + 1]), (p[k], q[k + 1], p[k + 1])] if k == 0 else [(p[k], q[k], p[k + 1]), (p[k + 1], q[k], q[k + 1])]
        m = b.leaf(np.array(mid), np.array(faces), np.array(uv), np.array(thick), .0016, 6)
        tip = m[2] * .5 + m[5] * .5                                             # the stem runs a little way into the leaf
        knee = (tip + end) / 2 + [0, .003, 0]
        stem_of(b, ends_in(curve(tip, knee, end, 4)), .0014, .0024)
    g, c = leaf_skin('leaves_ivy', (.03, .345, .42, .70), '#1f3415', '#4d6b2b', 45)
    c = mix(c, hexc('#869c58'), L3(step(1.0, 2.6, g) * .55))
    under = mix(hexc('#3f5a2c'), hexc('#7c9356'), L3(step(-2, 2.2, g)))
    bunch('Spinach', b, (c, under[:, ::-1]), ('#6f8a45', '#a3b273', '#a8788a'), ('#4e6a2e', '#6f8c43'))


# parsley: flat-leaved, three small lobed leaves on every stem (never pairs across from each other)
def parsley():
    r = np.random.default_rng(5)
    b = Leaves()
    half = [(.20, .13), (.54, .27), (.37, .43), (.52, .64), (.23, .72)]
    rim = np.array([(0, 0)] + half + [(0, 1.0)] + [(-x, y) for x, y in half[::-1]])
    k = len(rim)
    order = [(-30, .046), (26, .048), (-6, .052), (48, .038), (-50, .036), (12, .050), (-20, .044), (34, .040), (-2, .040)]
    for i, (ang, out) in enumerate(order):
        a0 = np.radians(ang + r.uniform(-3, 3))
        go = np.array([np.sin(a0), 0, -np.cos(a0)])
        node = np.array([0, 0, .012]) + go * out * .55 + [0, .003 + .0010 * i, 0]
        end = np.array([((i % 5) - 2) * .0030 + r.uniform(-.0005, .0005), .0024 + (i // 5) * .0036 + (i % 2) * .0008, .074 + r.uniform(-.004, .006)])
        low = 1.0
        for turn_, big in ((-62, .82), (64, .80), (r.uniform(-6, 6), 1.0)):
            a = a0 + np.radians(turn_ + r.uniform(-7, 7))
            g, s = np.array([np.sin(a), 0, -np.cos(a)]), np.array([np.cos(a), 0, np.sin(a)])
            long = .031 * big * r.uniform(.92, 1.1)
            q = rim * [1, 1] * long
            at = node + g * .002
            far = np.hypot(rim[:, 0], rim[:, 1])
            mid = at + q[:, :1] * s + q[:, 1:] * g + np.stack([0 * far, .0055 * np.sin(far * 2.4) - .0050 * np.abs(rim[:, 0]) * 2 - .0025 * (far > .9) + r.uniform(-.0012, .0012, k), 0 * far], 1)
            c = at + g * long * .46 + [0, .0062, 0]
            mid = np.concatenate([mid, [c]])
            faces = np.array([(k, j, (j + 1) % k) for j in range(k)])
            uv = np.concatenate([np.stack([.25 + rim[:, 0] * .42, .480 - rim[:, 1] * .46], 1), [[.25, .480 - .46 * .46]]])
            m = b.leaf(mid, faces, uv, np.append(np.zeros(k), .0026), .0011, 4)
            low = min(low, m[0, 1])
        tip = np.array([node[0], low, node[2]]) + go * .004
        knee = (tip + end) / 2 + [0, .002, 0]
        stem_of(b, ends_in(curve(tip, knee, end, 4)), .0009, .0015)
    g, c = leaf_skin('leaves_beech', (.02, .33, .30, .665), '#29471a', '#6a8c35', 12)
    c = mix(c, hexc('#8fa955'), L3(step(1.2, 2.8, g) * .6))
    under = mix(hexc('#49682d'), hexc('#86a05a'), L3(step(-2, 2.2, g)))
    bunch('Parsley', b, (c, under[:, ::-1]), ('#6d8d3c', '#9cb364', '#8fa060'), ('#557831', '#7a9a48'))


# dill: threads instead of leaves. A feather is a zigzag of thin points: each one's foot is the next piece of the rib they stand on, so a whole
# feather hangs together. They stand left and right by turns, never across from each other
def dill():
    r = np.random.default_rng(21)
    b = Leaves()

    def feather(at, go, long, many, up):
        side = np.cross([0, 1, 0], go)
        p, sag = np.array(at, float), 0.0
        first = r.integers(2)
        v, t, uv = [], [], []
        hue = r.uniform(.10, .40)
        step_ = long / (many + 1.2)
        for j in range(many + 1):
            u = j / many
            last = j == many
            sgn = 1 if (j + first) % 2 else -1
            q = p + go * step_ * (1.0 - .35 * u) + [0, (up - .0035 * u) * .5, 0]
            much = long * (.62 - .34 * u) * r.uniform(.86, 1.12)
            lean = np.radians(r.uniform(38, 54)) if not last else 0
            d = go * np.cos(lean) + side * np.sin(lean) * sgn
            tip = (p + q) / 2 + d * (much if not last else long * .34) + [0, r.uniform(-.0035, .0030) - .10 * much, 0]
            mid = (p + q) / 2 + [0, .0023, 0] - d * .0004
            four = np.array([p, q, mid, tip])
            four[:, 1] = np.maximum(four[:, 1], .0008)
            v.append(four)
            f = np.array([(0, 2, 1), (0, 3, 2), (1, 2, 3), (0, 1, 3)])
            if np.einsum('ij,ij->', four[f[:, 0]], np.cross(four[f[:, 1]], four[f[:, 2]])) < 0:
                f = f[:, ::-1]
            t.append(f + 4 * j)
            x = hue + r.uniform(-.05, .05)
            uv.append(np.array([(x - .03, .46), (x + .03, .46), (x, .46), (x, .46 - .40 * r.uniform(.75, 1.1))]))
            p = q
        v, t, uv = np.concatenate(v), np.concatenate(t), np.concatenate(uv)
        v[:, 1] += max(0.0, (b.under(v, 1) + .0004 - v[:, 1]).max() * .55)
        b.put(v, t, uv)
        b.cover(v, t)

    order = [(-30, .080), (26, .084), (-7, .092), (45, .066), (-48, .064), (11, .088), (-19, .076), (33, .070)][:7]
    for i, (ang, out) in enumerate(order):
        a0 = np.radians(ang + r.uniform(-3, 3))
        go = np.array([np.sin(a0), 0, -np.cos(a0)])
        end = np.array([((i % 4) - 1.5) * .0030 + r.uniform(-.0005, .0005), .0024 + (i // 4) * .0036 + (i % 2) * .0008, .074 + r.uniform(-.005, .006)])
        base = np.array([0, .0030 + .0016 * i, .020])
        bend = np.cross([0, 1, 0], go) * r.uniform(-.012, .012)
        top = base + go * out * .80 + [0, .004, 0]
        line = lambda u: base * (1 - u) + top * u + bend * np.sin(u * np.pi) + np.array([0, .0045 * np.sin(u * np.pi), 0])
        path = [line(u) for u in (.86, .45, 0)] + [(base + end) / 2 + [0, .0015, 0], end]
        stem_of(b, ends_in(path), .0008, .0018, 3)
        flip = r.integers(2)
        for j, (u, much) in enumerate(((.12, 1.0), (.34, 1.05), (.55, .86), (.74, .66))):
            sgn = 1 if (j + flip) % 2 else -1
            a = a0 + sgn * np.radians(r.uniform(44, 58))
            feather(line(u), np.array([np.sin(a), 0, -np.cos(a)]), .036 * much * r.uniform(.92, 1.08), 5, .0022)
        feather(line(.86), go, .027, 5, .0010)
    g, c = leaf_skin('plant_fern', (.145, .16, .23, .52), '#2f4a24', '#7f9c4a', 10)
    u = np.linspace(1, 0, 127)[:, None]                                          # 0 at the foot, 1 at the tip: paler and yellower out there
    c = mix(mix(c, hexc('#33502b'), L3((1 - u) * .45 * np.ones(127))), hexc('#a3b860'), L3(step(.45, 1.0, u) * .50 * np.ones(127)))
    bunch('Dill', b, (c, c[:, ::-1]), ('#6a8a40', '#96ae62', '#8c9c60'), ('#4f7233', '#77994a'))


# ------------------------------------------------------------ chicken leg: lying on its thick end and its knuckle, the bone along Z. Three shapes in
# one: the whole leg, the meat alone with the room the bone leaves in it, and the bare bone. The same places on the sheet for all of them
LEG = [(-6.36, 0), (-6.36, .66), (-6.24, .96), (-6.16, 1.42), (-5.86, 2.06), (-5.20, 2.66), (-4.25, 3.02), (-3.05, 3.12), (-1.75, 2.92), (-.45, 2.45), (.75, 1.90),
       (1.85, 1.38), (2.75, 1.04), (3.45, .90), (3.88, .94), (4.02, .74), (4.06, .56), (4.80, .54), (5.36, .70), (5.80, .96), (6.20, .98), (6.50, .70), (6.60, 0)]     # along, how thick: centimetres
FIRST, LAST = 2, 15                                                             # from here to there it is meat
BONE = [(-6.36, 0), (-6.36, .66), (-6.20, .98), (-5.75, 1.08), (-5.10, .86), (-4.20, .60), (-2.00, .52), (1.00, .50), (4.06, .54), (4.80, .54), (5.36, .70), (5.80, .96), (6.20, .98), (6.50, .70), (6.60, 0)]
LEAN = .235                                                                    # the bone goes down so much for every centimetre
high = lambda z: 2.30 - LEAN * z


def knuckles(a, z):
    """both ends of a bone have two round heads"""
    return 1 + .13 * np.cos(2 * a) * (step(4.9, 5.7, z) + step(-4.9, -5.6, z))


def leg_form(a, z):
    meat = step(-6.2, -5.6, z) * step(3.6, 2.2, z)
    return knuckles(a, z) + meat * (.045 * np.sin(2 * a + .5) + .035 * np.sin(3 * a + z * .5 + 1) + .012 * np.sin(5 * a + z)) - meat * .10 * np.maximum(0, -np.sin(a)) ** 3


def cloud(shape, seed, wide, tall=None):
    """soft spots without any pattern, closed all round"""
    q = ndimage.gaussian_filter(np.random.default_rng(seed).normal(size=shape), (tall or wide, wide), mode='wrap')
    return (q - q.mean()) / q.std()


def bone_skin(T, A, seed, dark='#a8956e', light='#ddcfa8'):
    """smooth and dry, a little stained, with fine pores"""
    pore = at(fine('mortar_wall-smeared', 8), A * 70, T * 260)
    pore = (pore - pore.mean()) / pore.std()
    c = mix(hexc(dark), hexc(light), L3(step(-2.2, 1.0, cloud(T.shape, seed, 26, 20) * .7 + cloud(T.shape, seed + 1, 7, 9) * .45 + pore * .22)))
    return mix(c, hexc('#7d6640'), L3(step(1.5, 2.6, -pore + .5 * cloud(T.shape, seed + 2, 9)) * .55))


def chicken():
    K = 16
    a = turn(K)
    ring = lambda z, r: (np.array([0, high(z), z]) / 100, [1, 0, 0], [0, 1, 0], r * leg_form(a, z) / 100)
    b = Body([ring(z, r) for z, r in LEG], K)
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    w = b.w.reshape(-1, K + 1)[:, 0]
    T, A = around()
    z = np.interp(T, w, [q[0] for q in LEG])
    # skin: pale yellow, pimpled like a lemon's, thin where the dark meat shows through
    pimple = fine('food_lemon-skin', 9, crop=(.43, .44, .66, .67))
    p = at(pimple, A * 512 / np.pi, z * 52)
    p = (p - p.mean()) / p.std()
    big = cloud(T.shape, 11, 38, 22)
    c = mix(hexc('#a87e58'), hexc('#e2c79c'), L3(step(-2.1, 1.7, np.clip(p, -1.6, 1.6) * .38 + big * .72)))
    c = mix(c, hexc('#c48666'), L3(step(.2, 1.9, cloud(T.shape, 12, 46, 26)) * step(-5.8, -4, z) * step(2.5, 0, z) * .55))
    c = mix(c, c * [.80, .70, .60], L3(step(2.6, 3.8, z) * .35))                 # drawn together round the bone
    c = mix(c, hexc('#a67c58'), L3(step(3.86, 3.98, z) + step(-6.10, -6.20, z)))   # the raw edge
    c = mix(c, bone_skin(T, A, 3), L3(np.clip(step(4.0, 4.05, z) + step(-6.20, -6.26, z), 0, 1)))
    # inside: light, a little warm, long soft threads; the skin all round. The bone is drawn by the shader, everywhere as thick as it is
    X, Y, s, ang = raster()
    f, ends = threads(X, Y, .64, 2, .45)
    k = mix(hexc('#93785a'), hexc('#c1ac86'), L3(step(-1.9, 1.9, f)))
    k = mix(k, hexc('#d2c1a2'), L3(ends * .5))
    seam = np.exp(-((np.hypot(X - .75, Y + .95) - .95 - .03 * np.sin(ang * 7)) / .020) ** 2) + np.exp(-((np.hypot(X + 1.0, Y - .75) - .85 - .03 * np.sin(ang * 6)) / .018) ** 2)
    k = mix(k, hexc('#d6c4a2'), L3(np.clip(seam, 0, 1) * .6 * step(.95, .8, s)))
    k = mix(k, k * [.80, .67, .56], L3(step(.36, .22, s) * .55))                   # darker along the bone
    k = mix(k, hexc('#dcbd7c'), L3(step(.905, .94, s)))
    k = mix(k, hexc('#a87a4a'), L3(step(.985, 1.0, s) * .7))
    zs = np.linspace(-6.36, 6.60, 16)
    spine = [np.array([0, high(q) / 100 - low, max(np.interp(q, [e[0] for e in LEG[1:-1]], [e[1] for e in LEG[1:-1]]), .70) / 100]) for q in zs]
    line = lambda q: 'Vector3(0, %.4f, %.4f)' % ((high(q) / 100 - low) * BIG, q / 100 * BIG)
    write('Chicken', b, size(c, S, S // 2), size(k, 128, 128), (-.0636, .0660, spine))
    print('\tbone = [%s, %s, %.4f]' % (line(-6.3), line(6.5), .0053 * BIG))
    # the meat alone: outside the same skin, then back through the room the bone was in
    room = [(3.96, .60), (1.0, .555), (-2.0, .575), (-4.2, .66), (-5.10, .93), (-5.75, 1.15), (-6.16, 1.00)]
    P, N, U = [], [], []
    ring_of = lambda q, r, g: np.stack([np.cos(a) * r * g(a, q), high(q) + np.sin(a) * r * g(a, q) - low * 100, np.full(K, q)], 1) / 100
    for i in range(FIRST, LAST + 1):
        P.append(ring_of(*LEG[i], leg_form))
        N.append(b.n.reshape(-1, K + 1, 3)[i, :K])
        U.append(np.stack([(np.arange(K + 1) / K * (S - 1) + .5) / S, np.full(K + 1, (w[i] * (S / 2 - 3) + 1.5) / S)], -1))
    for q, r in room:
        P.append(ring_of(q, r, knuckles))
        N.append(np.stack([-np.cos(a), -np.sin(a), 0 * a], 1))
        U.append(np.tile([-1.0, 0.0], (K + 1, 1)))
    v_, n_, u_, t_ = [], [], [], []
    m = len(P)
    for i in range(m):                                                               # it closes in both ways, like a ring
        j = (i + 1) % m
        inside_ = i >= LAST - FIRST
        for h in range(K):
            g = (h + 1) % K
            quad = [(i, h, h), (i, g, h + 1), (j, h, h), (j, g, h + 1)]
            o = len(v_)
            for ri, hi, ui in quad:
                v_.append(P[ri][hi]); u_.append([-1.0, 0.0] if inside_ else U[ri][ui]); n_.append(N[max(ri, LAST - FIRST + 1) if inside_ and ri <= LAST - FIRST and ri else ri][hi])
            t_ += [(o, o + 1, o + 3), (o, o + 3, o + 2)]
    meat = Body([(np.zeros(3), [1, 0, 0], [0, 1, 0], np.ones(3) * r) for r in (0, 1, 0)], 3)
    meat.v, meat.n, meat.t, sheet_uv = np.array(v_), np.array(n_), np.array(t_), np.array(u_)
    q = meat.v[meat.t]
    if np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])).sum() < 0:
        meat.t = meat.t[:, ::-1]
    meat.v = np.round(meat.v * BIG, 6)
    q = meat.v[meat.t]
    print('meat alone: %d triangles, %.0f cm3' % (len(meat.t), np.einsum('ij,ij->i', q[:, 0], np.cross(q[:, 1], q[:, 2])).sum() / 6 * 1e6))
    glb.add('Chicken_Meat', meat.v, meat.n, sheet_uv, meat.t, mat)
    # the bare bone, level: it lies on its four knuckles
    bare = Body([(np.array([0, 0, q]) / 100, [1, 0, 0], [0, 1, 0], r * knuckles(turn(12), q) / 100) for q, r in BONE], 12)
    down = bare.v[:, 1].min()
    bare.v[:, 1] -= down
    c = bone_skin(T, A, 3)
    qz = np.interp(T, bare.w.reshape(-1, 13)[:, 0], [e[0] for e in BONE])
    c = mix(c, hexc('#a5815c'), L3(np.clip(step(-4.6, -5.6, qz) + step(5.0, 5.8, qz), 0, 1) * (.35 + .25 * np.sin(A * 3 + qz * 4))))      # gristle on its ends
    write('Chicken_Bone', bare, size(c, S, S // 2), size(mix(hexc('#cdbb90'), hexc('#7d4a34'), L3(step(.62, .50, raster()[2]))), 128, 128),
          (-.0636, .0660, [np.array([0, -down, max(np.interp(q, [e[0] for e in BONE[1:-1]], [e[1] for e in BONE[1:-1]]), .5) / 100]) for q in zs]))
    turn_ = np.arctan(LEAN)
    print('\tbone_at = Transform3D(Basis(Vector3.RIGHT, %.5f), Vector3(0, %.5f, %.5f))' % (turn_, ((high(0) / 100 - low) + down * np.cos(turn_)) * BIG, down * np.sin(turn_) * BIG))


# ------------------------------------------------------------ a marrow bone: sawn off at one end, two round heads at the other. No knife goes through it
def bone():
    prof = [(-5.0, 0), (-5.0, 1.92), (-4.85, 2.0), (-3.6, 1.80), (-1.8, 1.62), (0, 1.62), (1.5, 1.84), (2.7, 2.36), (3.7, 2.86), (4.5, 2.84), (5.1, 2.30), (5.42, 1.30), (5.5, 0)]
    K = 16
    a = turn(K)

    def form(z):
        two = step(1.2, 4.2, z)
        return (1 + .20 * two * np.cos(2 * a) - .10 * two * np.maximum(0, np.sin(a)) ** 2) * (1 + .03 * np.sin(3 * a + z) + .02 * np.sin(5 * a + 1))
    b = Body([(np.array([0, .25 * step(-1, 4, z), z]) / 100, [1, 0, 0], [0, .92, 0], r * form(z) / 100) for z, r in prof], K)
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    T, A = around()
    z = np.interp(T, b.w.reshape(-1, K + 1)[:, 0], [q[0] for q in prof])
    c = bone_skin(T, A, 7)
    spot = cloud(T.shape, 23, 16, 10)
    c = mix(c, hexc('#7c4a34'), L3(step(.3, 2.0, spot + .7 * np.sin(A * 2 + z)) * step(4.4, 2.0, z) * .5))         # shreds that were left on it
    c = mix(c, hexc('#b9ab8c'), L3(step(3.2, 4.4, z) * .75))                                               # smooth gristle over the heads
    X, Y, s, ang = raster()
    v = cloud(X.shape, 21, 9) * .6 + cloud(X.shape, 22, 3.5) * .5
    rim = .60 + .02 * np.sin(ang * 3 + 1) + .012 * np.sin(ang * 5)
    k = mix(hexc('#ad9a70'), hexc('#ddcfa8'), L3(step(-1.6, 1.4, v * .5 + (s - .8) * 5)))
    marrow = mix(hexc('#b07a4e'), hexc('#dcb084'), L3(step(-1.6, 1.6, v)))
    k = mix(k, hexc('#8a5a3c'), L3(step(rim + .10, rim, s) * .8))
    k = mix(k, marrow, L3(step(rim + .02, rim - .02, s)))
    zs = np.linspace(-5, 5.5, 16)
    spine = [np.array([0, .25 * step(-1, 4, q) / 100 - low, np.interp(q, [e[0] for e in prof[1:-1]], [e[1] for e in prof[1:-1]]) / 100]) for q in zs]
    b.cut_ends(ends=(0,))
    write('Bone', b, size(c, S, S // 2), size(k, 128, 128), (-.05, .055, spine))


for food in (pepper, marinated_beef, marinated_chicken, garlic, spinach, parsley, dill, chicken, bone):
    food()
glb.save(os.path.join(OUT, 'foods.glb'))
print('\n'.join(notes))

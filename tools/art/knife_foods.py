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
    hide = lum(read(folder('leather_cracked')))
    veins, soft = even(hide, 14), ndimage.gaussian_filter(hide, 26, mode='wrap')

    def inside(X, Y, s, w):
        x, y = 640 + X * 240 + 26 * np.sin(Y * 2.4 + .6), 600 + Y * 190
        v = at(veins, x, y) / veins.std()
        tone = (at(soft, x, y) - soft.mean()) / soft.std() * .7 + at(even(hide, 5), x, y) / veins.std() * .5
        c = mix(hexc('#450d0c'), hexc('#8a2a20'), L3(step(-1.7, 1.6, tone)))
        # three muscles that grow together: two crooked lines of fat that never meet
        l1 = np.exp(-((X + .30 - .16 * np.sin(Y * 2.7 + .5)) / .024) ** 2) * step(-.95, -.7, Y)
        l2 = np.exp(-((Y * .8 - .16 - .10 * np.sin(X * 4 + 1)) / .022) ** 2) * step(.0, .16, X)
        line = np.maximum(l1, l2) * step(-1.3, 1.0, ndimage.gaussian_filter(v, 5) * 4)
        vein = np.clip(np.maximum(step(.7, 2.5, ndimage.gaussian_filter(v, 1.7)), line * .9), 0, 1)
        c = mix(c, mix(hexc('#b0604a'), hexc('#dcb48a'), L3(step(.5, 1, vein))), L3(vein * .85))
        c = c * [.80, .70, .70]
        c = mix(c, hexc('#36130b'), L3(step(.80, .95, s) * .80))                            # so deep the marinade went in
        return mix(c, hexc('#4e2212'), L3(step(.95, .99, s)))

    def skin(T, A):
        return rub(T, A, hexc('#33140d'), hexc('#643020'), (('#1a0d08', 420, 1.1), ('#9a5a28', 260, 1.0), ('#55521f', 150, 1.2)), 4)
    log('Marinated_Beef', 24, .210, .058, (1.16, .94), ENDS, form, inside, skin)


def marinated_chicken():
    """boned thighs, pressed together: every cut goes through a few of them, with marinade in between"""
    form = lambda a, t: 1 + .055 * np.abs(np.sin(a * 1.5 + t * 3.0 + .5)) + wob(a, (2, .03, t * 3 + 2), (5, .018, t * 9)) - .03
    grain = even(lum(read(folder('wood_oiled-dark'))), 9)
    hide = even(lum(read(folder('leather_cracked'))), 14)
    lumps = np.array([(-.46, -.44), (.46, -.50), (.10, .16), (-.66, .40), (.44, .72)])

    def inside(X, Y, s, w):
        v = at(hide, 300 + X * 230, 500 + Y * 230) / hide.std()
        x, y = X + .09 * np.sin(Y * 4 + 1) + .03 * np.sin(Y * 11) + .014 * v, Y + .09 * np.sin(X * 3.6) + .03 * np.sin(X * 9.3 + 2) + .014 * v
        d = np.hypot(x[..., None] - lumps[:, 0], (y[..., None] - lumps[:, 1]) * 1.15)
        near = np.sort(d, -1)
        who = d.argmin(-1)
        lean = np.array([.4, 2.1, 2.8, .9, 1.7])[who]
        f = at(grain, 200 + (X * np.cos(lean) + Y * np.sin(lean)) * 90, 300 + (Y * np.cos(lean) - X * np.sin(lean)) * 330) / grain.std()
        c = mix(hexc('#b87d4c'), hexc('#dcb27f'), L3(step(-1.8, 1.6, f * .7 + v * .35)))
        c = c * L3(np.array([1.0, .88, 1.03, .92, .96])[who])
        gap = near[..., 1] - near[..., 0]
        tight_ = .5 + .5 * np.sin(X * 3.1 - 2.4 * np.sin(Y * 3.3) + 2.1)
        c = mix(c, hexc('#e6c890'), L3(np.exp(-((gap - .085) / .035) ** 2) * .55 * tight_))           # a little soft fat along each
        tight = .5 + .5 * np.sin(X * 5.1 + 1.7 * np.sin(Y * 4.3) + .6)                       # here they lie close, there the marinade fills the gap
        c = mix(c, hexc('#96531c'), L3(step(.020 + .060 * tight, .008, gap) * np.clip(1.15 * tight, .10, .9)))
        c = c * [.84, .76, .68]
        c = mix(c, hexc('#a46826'), L3(step(.80, .97, s) * .85))
        return mix(c, hexc('#824a18'), L3(step(.95, .99, s)))

    def skin(T, A):
        return rub(T, A, hexc('#7a4416'), hexc('#b07c36'), (('#7a2a10', 420, 1.1), ('#e6c27a', 160, 1.2), ('#4a4a1c', 170, 1.1)), 9)
    log('Marinated_Chicken', 24, .205, .056, (1.14, .92), ENDS, form, inside, skin)


for food in (pepper, marinated_beef, marinated_chicken):
    food()
glb.save(os.path.join(OUT, 'foods.glb'))
print('\n'.join(notes))

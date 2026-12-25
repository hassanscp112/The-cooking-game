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


for food in (pepper,):
    food()
glb.save(os.path.join(OUT, 'foods.glb'))
print('\n'.join(notes))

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


cucumber()
aubergine()
glb.save(os.path.join(OUT, 'salad.glb'))
print('\n'.join(notes))

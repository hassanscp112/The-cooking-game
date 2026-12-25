"""The foods of the complete soup system. Called by make_food.py; shapes in metres before BIG makes them a little larger than life.
In no cut there may be a cross: chambers and ribs are always odd in number."""
from foodkit import *  # noqa
from foodkit import _patch  # noqa

L3 = lambda q: q[..., None]


def loop(q, edge=.12):
    """a picture that can be laid side by side without a line: its edges fade into its own middle"""
    n, m = q.shape[:2]
    ramp = lambda k: step(0, edge, np.minimum(np.arange(k) + .5, k - np.arange(k) - .5) / k)
    w = np.minimum.outer(ramp(n), ramp(m))
    return q * w + np.roll(q, (n // 2, m // 2), (0, 1)) * (1 - w)


def fine(name, soft=24, size_=512, crop=None):
    """the relief of a scan as light and dark around 1, without its own colour"""
    g = lum(read(folder(name), crop, size_))
    return loop(g / ndimage.gaussian_filter(g, soft, mode='nearest'))


def at(q, x, y):
    n = q.shape[0]
    return ndimage.map_coordinates(q, [y % n, x % n], order=1, mode='grid-wrap')


def stubs(b, top, those, spot, k=5):
    """cut-off stalks: closed little sticks, (x, y, how far they lean out, how high, thick)"""
    for x, y, lean, h, r in those:
        a, z = top + [x, y, -.006], top + [x * lean, y * lean, h]
        d = (z - a) / np.linalg.norm(z - a)
        e = np.cross([0, 1, 0], d)
        e /= np.linalg.norm(e)
        b.add(Body([(a + (z - a) * q, e, np.cross(d, e), np.full(k, r * m)) for q, m in ((0, .1), (.02, 1), (.55, .86), (.97, .78), (1, .1))], k), spot)


# ------------------------------------------------------------ potato: lying along Z, lumpy, no two sides alike
def potato():
    K, L = 18, .080
    ts = np.array([0, .012, .05, .12, .21, .32, .44, .56, .68, .79, .88, .95, .988, 1])
    R = .0262
    fat = lambda t: np.sqrt(np.clip(1 - np.abs(2 * t - 1) ** 2.35, 0, 1)) * (1 + .07 * np.sin(t * 4.2 + .6))
    mid = lambda t: np.array([.0034 * np.sin(t * 3.6 + .5), .0016 * np.sin(t * 5 + 2), 0])
    rings = []
    for t in ts:
        a = turn(K)
        r = R * fat(t) * (1 + wob(a, (2, .035, t * 3), (3, .040, 1 + t * 5), (4, .018, t * 9), (5, .014, 2 + t * 6)))
        r = r * (1 - .10 * np.exp(-((t - .30) / .07) ** 2) * np.exp(-(((a - 1.2 + np.pi) % (2 * np.pi) - np.pi) / .5) ** 2))      # a dent
        rings.append((mid(t) + [0, 0, (t - .5) * L], [1.10, 0, 0], [0, .92, 0], r))
    b = Body(rings, K)
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    spine = [np.append((mid(t) - [0, low, 0])[:2], max(R * fat(t), .0045)) for t in np.linspace(0, 1, 16)]
    # skin: pear peel with its spots, made earthy; soil sits in the dents; the eyes are drawn
    T, A = around()
    c = quilt(read(folder('food_pear-skin')), (.02, .44, .92, .98), 512, 256, 120, 4)
    c = grade(c, .52, .82, (1.17, .94, .70))
    net = fine('leather_wrinkled', 12, crop=(.42, .02, .98, .58))
    soil = fine('ground_mud-trodden', 60, 1024)
    c = c * L3(np.clip(.35 + .65 * at(net, A * 81, T * 300), .7, 1.15))
    dirt = step(1.0, .62, at(ndimage.gaussian_filter(soil, 2), A * 163, T * 512))
    c = mix(c, c * [.52, .45, .39], L3(dirt * .8))
    r = np.random.default_rng(12)
    for _ in range(9):
        t0, a0, w = r.uniform(.12, .9), r.uniform(0, 2 * np.pi), r.uniform(.8, 1.25)
        dx = ((A - a0 + np.pi) % (2 * np.pi) - np.pi) * np.sqrt(np.clip(1 - (2 * t0 - 1) ** 2, .1, 1)) / (.17 * w)
        dy = (T - t0) / (.021 * w)
        brow = np.exp(-((dy + .9 - dx ** 2 * .55) / .5) ** 2) * step(1.5, .8, np.abs(dx))
        eye = np.exp(-(dx ** 2 * 1.4 + dy ** 2))
        c = mix(c, c * [.42, .34, .27], L3(np.clip(eye * .9, 0, 1)))
        c = mix(c, c * [1.18, 1.14, 1.05], L3(np.clip(np.exp(-((dy + 2.0 - dx ** 2 * .5) / .6) ** 2) * step(1.6, .8, np.abs(dx)) * .7, 0, 1)))
        c = mix(c, c * [.55, .46, .36], L3(brow * .8))
    # inside: dense and wet, a faint ring under the skin, watery streaks that branch out in three
    X, Y, s, a = raster()
    g = fine('food_flour-close', 30)
    v = even(lum(read(folder('leather_cracked'))), 10)
    v = at(v, 300 + X * 210, 420 + Y * 210) / v.std()
    q = s * (1 + .02 * np.sin(a * 3 + 1) + .014 * np.sin(a * 5))
    k = mix(hexc('#e4cd86'), hexc('#efdfa6'), L3(step(-1.4, 1.6, ndimage.gaussian_filter(v, 6) * 3 + .35 * v)))
    k = k * L3(np.clip(.4 + .6 * at(g, X * 240, Y * 240), .86, 1.10))
    k = mix(k, hexc('#d9c27c'), L3(step(.80, .90, q) * .55))
    k = mix(k, hexc('#c4a85e'), L3(np.exp(-((q - .845) / .022) ** 2) * .55))
    arm = np.zeros_like(s)
    for j, w in ((0, .5), (1, 2.45), (2, 4.75)):
        d = (a - w - .5 * s + np.pi) % (2 * np.pi) - np.pi
        arm = np.maximum(arm, np.exp(-(d * s / .055) ** 2) * step(.72, .25, s) * step(.0, .12, s))
    k = mix(k, hexc('#d8bf78'), L3(np.maximum(arm, np.exp(-(s / .10) ** 2)) * .32))
    k = mix(k, hexc('#8a6a3a'), L3(step(.965, .985, q) * .9))
    write('Potato', b, size(c, S, S // 2), size(k, 128, 128), (-L / 2, L / 2, spine), ', wide = Vector2(1.10, 0.92)')


# ------------------------------------------------------------ beetroot: lying on its side, the tail at -Z, cut stalks at +Z
def beetroot():
    K, L0, L1 = 20, -.052, .030
    prof = [(L0, 0), (-.0515, .0011), (-.045, .0017), (-.038, .0030), (-.0325, .0062), (-.0275, .0128), (-.021, .0205), (-.012, .0270), (-.001, .0300), (.009, .0292),
            (.0175, .0248), (.0235, .0182), (.0275, .0118), (.0292, .0085), (L1, 0)]
    zs, rs = np.array(prof).T
    mid = lambda z: np.array([.0060 * step(-.030, -.052, z) ** 1.5, -.0050 * step(-.026, -.052, z), 0])
    rings = []
    for z, r in prof:
        a = turn(K)
        rings.append((mid(z) + [0, 0, z], [1, 0, 0], [0, 1, 0], r * (1 + wob(a, (2, .022, z * 90), (3, .026, 1 + z * 60), (5, .012, z * 120)) * step(.002, .02, r))))
    b = Body(rings, K)
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    top = np.array([0, -low, L1 - .003])
    stubs(b, top, ((-.0045, .0025, 1.8, .017, .0036), (.0040, .0050, 1.7, .013, .0033), (.0010, -.0050, 1.9, .019, .0038), (.0072, -.0015, 1.8, .010, .0028), (-.0050, -.0045, 1.7, .012, .0030)), (.52, .52, .72, .72))
    ts = np.linspace(L0, L1, 16)
    spine = [np.append((mid(z) - [0, low, 0])[:2], max(np.interp(z, zs, rs), .0022)) for z in ts]
    T, A = around()
    # the skin's own measure along the body, from the tail
    mask = (lum(raw('food_pomegranate-skin')) > .10).astype(float)
    mask = ndimage.binary_erosion(mask > .5, iterations=6).astype(float)
    c = quilt(read(folder('food_pomegranate-skin')), (.02, .02, .98, .98), 512, 256, 90, 5, mask)
    c = grade(c, .62, .92, (1.04, .70, .84))
    rough = fine('bark_dead-trunk', 26)
    scars = np.clip(at(rough.T, A * 163, T * 460), .4, 1.5)
    c = c * L3(np.clip(.45 + .55 * scars, .55, 1.2))
    crown = step(.80, .93, T + .02 * np.sin(A * 5) + .015 * np.sin(A * 9 + 1))
    bark = grade(read(folder('bark_dark-rough'), (.1, .1, .5, .3), 256), .42, .9, (1.16, .82, .74))
    c = mix(c, np.stack([at(bark[..., k], T * 380, A * 60) for k in range(3)], -1), L3(crown * .42))                                       # corky rings around the stalks
    tail = step(.40, .10, T)
    c = mix(c, c * [.78, .66, .60], L3(tail * .8))
    soil = fine('ground_mud-trodden', 60, 1024)
    dirt = step(.96, .62, at(ndimage.gaussian_filter(soil, 2), A * 163 + 200, T * 512))
    c = mix(c, hexc('#4a382a') * L3(np.clip(at(soil, A * 163, T * 512), .6, 1.3)), L3(dirt * .55))
    # inside: rings, dark and light, and very wet
    X, Y, s, a = raster()
    q = s * (1 + .022 * np.sin(a * 3 + .6) + .016 * np.sin(a * 5 + 2) + .010 * np.sin(a * 9))
    edges = np.array([0, .10, .21, .36, .475, .625, .765, .885, 1.2])
    q = q + .012 * at(loop(ndimage.gaussian_filter(even(lum(read(folder('leather_cracked'))), 14), 5)), X * 160, Y * 160) / .05
    i = np.clip(np.searchsorted(edges, q.ravel(), side='right').reshape(q.shape) - 1, 0, 7)
    f = (q - edges[i]) / (edges[i + 1] - edges[i])
    v = even(lum(read(folder('leather_cracked'))), 9)
    v = at(v, X * 300 + 200, Y * 300 + 500) / v.std()
    ray = at(fine('wood_oiled-dark', 12, 512), s * 170, (a / np.pi + 1) * 512)                                       # fine rays from the middle outwards
    dark, pale = hexc('#50081c'), hexc('#a0264b')
    k = mix(dark, pale, L3(np.clip(step(.52, .80, f) * step(1.02, .90, f) * .95 + .10 * (v > 1.2), 0, 1)))
    k = k * L3(np.clip(.55 + .45 * ray, .7, 1.25)) * L3(np.clip(1 + .06 * v, .85, 1.2))
    k = mix(k, hexc('#a42d52'), L3(np.exp(-(q / .05) ** 2) * .6))
    k = mix(k, hexc('#31060f'), L3(step(.955, .985, q)))
    stalk = grade(read(folder('food_apple-skin'), (.42, .55, .52, .75), 64), .9, .85, (1.0, .62, .85))
    b.touch = lambda sheet: _patch(sheet, stalk, 131, 131, 60)
    write('Beetroot', b, size(c, S, S // 2), size(k, 128, 128), (L0, L1, spine))


potato()
beetroot()

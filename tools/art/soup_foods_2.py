"""Tomato, lemon, chili and pumpkin for the complete soup system: game/pantry/art/foods.glb, a sheet for each, and their lines for
game/pantry/part.gd. Shapes in metres before BIG. In no cut there may be a cross: chambers and ribs are always odd in number.
    python tools/art/soup_foods_2.py SCANS_DIR game/pantry/art"""
from foodkit import *  # noqa
from foodkit import _patch  # noqa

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
green = lambda tone: (lambda sheet: _patch(sheet, tone, 131, 131, 60))
dead = grade(read(folder('food_pear-skin'), (.1, .5, .4, .8), 64), .75, 1.0, (.86, 1.0, .55))


# ------------------------------------------------------------ tomato: stands on its bottom, the green star has five points
def tomato():
    K, R, H = 20, .0345, .054
    ts = np.array([0, .004, .03, .09, .18, .30, .43, .56, .68, .79, .88, .945, .982, .992, 1])
    fat = lambda t: np.interp(t, [0, .004, .03, .09, .18, .30, .43, .56, .68, .79, .88, .945, .982, .992, 1], [0, .20, .47, .72, .88, .975, 1, .985, .94, .855, .72, .52, .27, .13, 0])
    high = lambda t: H * (t - .13 * step(.93, 1.0, t))                       # the top sinks in around the stalk
    rings = []
    for t in ts:
        a = turn(K)
        lobes = .030 * np.cos(5 * a + .4) * step(.55, .95, t) + .012 * np.sin(3 * a + 1)
        rings.append(([0, high(t), 0], [1, 0, 0], [0, 0, 1], R * fat(t) * (1 + lobes)))
    b = Body(rings, K)
    top = high(1.0)
    for j in range(5):
        a = j / 5 * 2 * np.pi + .3
        d = np.array([np.cos(a), 0, np.sin(a)])
        s = np.array([-d[2], 0, d[0]])
        q = [.0018, .006, .0115, .0165, .0200]
        hi = [.0006, .0030, .0062, .0056, .0030 + .002 * (j % 2)]
        b.add(stick([d * r + s * .004 * (r / .02) ** 2 * (1 if j % 2 else -1) + [0, top + h, 0] for r, h in zip(q, hi)], [.0002, .0024, .0026, .0017, .0002], 5, .42), SPOT)
    b.add(stick([[0, top - .001, 0], [0, top + .001, 0], [.001, top + .008, .0008], [.0030, top + .0130, .0020], [.0032, top + .0134, .0021]], [.0002, .0022, .0018, .0022, .0002], 5, up=(0, 0, 1)), SPOT)
    spine = [np.array([0, 0, max(np.interp(y, [high(t) for t in ts[:-3]], [R * fat(t) for t in ts[:-3]]), .004)]) for y in np.linspace(0, top, 16)]
    # skin: apple skin made tomato red, paler and greenish round the stalk, fine cork cracks up there
    T, A = around()
    mask = (lum(raw('food_pomegranate-skin')) > .10).astype(float)
    mask = ndimage.binary_erosion(mask > .5, iterations=6).astype(float)
    c = quilt(read(folder('food_pomegranate-skin')), (.02, .02, .98, .98), 512, 256, 120, 3, mask)
    g = lum(c)
    g = ndimage.gaussian_filter(g / ndimage.gaussian_filter(g, 40, mode='wrap'), .8)
    c = mix(hexc('#9c1c0c'), hexc('#cc3a18'), L3(step(.72, 1.28, g)))
    r = np.random.default_rng(4)
    for _ in range(420):                                                      # pale dots, as on every ripe one
        t0, a0 = r.uniform(.05, .95), r.uniform(0, 2 * np.pi)
        y, x = int(t0 * 256), int(a0 / 2 / np.pi * 512)
        c[y, x] = mix(c[y, x], [.90, .50, .25], .35)
    warm = step(.70, .96, T + .03 * np.sin(5 * A + .4) + .02 * np.sin(11 * A))
    c = mix(c, hexc('#c9702a'), L3(warm * .55))
    c = mix(c, hexc('#a98a3a'), L3(step(.88, 1.0, T) * .6))
    c = mix(c, hexc('#7c4a24'), L3(step(.055, .0, T) * .7))
    # inside: a wall, three bent walls between three chambers full of jelly and seeds
    X, Y, s, a = raster()
    q = s * (1 + .02 * np.sin(3 * a + .5) + .012 * np.sin(7 * a))
    v = even(lum(read(folder('leather_cracked'))), 10)
    v = at(v, 300 + X * 210, 420 + Y * 210) / v.std()
    flesh = mix(hexc('#c23a20'), hexc('#dd6a44'), L3(step(-1.6, 1.8, ndimage.gaussian_filter(v, 1.5) * .8 + .25 * np.sin(q * 26))))
    k = flesh
    wall = np.full_like(s, 9.0)
    for j, w in enumerate((.35, 2.55, 4.55)):
        d = way(a, w + .75 * (s - .5) * (1 if j % 2 else -.8))
        wall = np.minimum(wall, np.abs(d) * np.maximum(s, .12) - (.050 + .02 * np.sin(s * 9 + j)))
    room = step(.0, .035, wall) * step(.80, .765, q) * step(.17, .24, q + .03 * np.sin(4.7 * a))
    jelly = mix(hexc('#8f2a0e'), hexc('#c85a1c'), L3(step(-1.5, 1.5, ndimage.gaussian_filter(v, 3) * 1.6)))
    k = mix(k, jelly, L3(room))
    k = mix(k, k * .62, L3(room * step(.05, .0, wall)))
    k = mix(k, hexc('#e8b088'), L3(np.exp(-(s / .13) ** 2) * .75))
    for _ in range(46):
        w0, s0 = r.uniform(0, 2 * np.pi), r.uniform(.36, .72)
        x0, y0 = s0 * np.cos(w0), s0 * np.sin(w0)
        i, j = int((y0 + 1.06) / 2.12 * 511), int((x0 + 1.06) / 2.12 * 511)
        if room[i, j] < .9 or wall[i, j] < .07:
            continue
        b_ = w0 + r.uniform(-.6, .6)
        u, w = (X - x0) * np.cos(b_) + (Y - y0) * np.sin(b_), -(X - x0) * np.sin(b_) + (Y - y0) * np.cos(b_)
        e = np.hypot(u / .062, w / .036)
        k = mix(k, hexc('#b5701e'), L3(step(1.55, 1.1, e) * .7))
        k = mix(k, hexc('#ecd08a'), L3(step(1.0, .7, e)))
    k = mix(k, hexc('#a81f0c'), L3(step(.945, .975, q)))
    b.touch = green(dead * [.62, .80, .50])
    write('Tomato', b, size(c, S, S // 2), size(k, 128, 128), (0, top, spine))


# ------------------------------------------------------------ lemon: lies along Z, a little nose at each end
def lemon():
    K, L, R = 18, .078, .0262
    ts = np.array([0, .012, .045, .085, .14, .22, .33, .45, .57, .69, .79, .865, .915, .955, .985, 1])
    fs = np.array([0, .13, .21, .34, .59, .81, .95, 1, .985, .90, .74, .55, .36, .245, .16, 0])
    a = turn(K)
    rings = [([.0012 * np.sin(t * 4), 0, (t - .5) * L], [1, 0, 0], [0, 1, 0], R * f * (1 + wob(a, (2, .015, t * 3), (3, .018, 1 + t * 4), (5, .010, t * 7)))) for t, f in zip(ts, fs)]
    b = Body(rings, K)
    low = b.v[:, 1].min()
    b.v[:, 1] -= low
    spine = [np.array([.0012 * np.sin(t * 4), -low, max(R * np.interp(t, ts, fs), .003)]) for t in np.linspace(0, 1, 16)]
    T, A = around()
    c = quilt(read(folder('food_lemon-skin')), (.03, .33, .60, .97), 512, 256, 120, 6)
    pores = fine('leather_fine-brown', 10)
    c = grade(c, .85, 1.02, (1.55, 1.04, .30))
    g = lum(c)
    c = mix(hexc('#c0920f'), hexc('#e6bd2c'), L3(step(.72, 1.18, g / ndimage.gaussian_filter(g, 14, mode='wrap'))))
    c = c * L3(np.clip(.42 + .58 * at(pores, A * 163, T * 512), .74, 1.14))
    c = mix(c, hexc('#8f8a22'), L3(step(.12, .0, T) * .55 + step(.90, 1.0, T) * .55))
    c = mix(c, hexc('#5a4a20'), L3(step(.03, .0, T) * .8))
    # inside: nine chambers, never four or eight
    X, Y, s, a = raster()
    q = s * (1 + .012 * np.sin(3 * a + 1) + .008 * np.sin(5 * a))
    N = 9
    r = np.random.default_rng(2)
    edge = np.sort((np.arange(N) + r.uniform(-.13, .13, N)) / N * 2 * np.pi)
    near = np.min([np.abs(way(a, e)) for e in edge], 0) * s
    v = even(lum(read(folder('leather_cracked'))), 9)
    v = at(v, 200 + (a / np.pi + 1) * 700, s * 90) / v.std()
    pulp = mix(hexc('#c9a01e'), hexc('#f0d560'), L3(step(-1.5, 1.7, v + .9 * np.sin(a * 63 + 3 * np.sin(s * 7)))))
    in_ = step(.026, .050, near) * step(.838, .805, q) * step(.09, .14, q)
    pith = mix(hexc('#e3d8a8'), hexc('#f3ebc6'), L3(step(-1.5, 1.5, v)))
    k = mix(pith, pulp, L3(in_))
    k = mix(k, k * [.80, .74, .52], L3(in_ * step(.085, .05, near)))
    for j in (1, 4, 6):                                                       # three pips
        m = (edge[j] + edge[(j + 1) % N]) / 2 + (np.pi if edge[(j + 1) % N] < edge[j] else 0)
        x0, y0 = .30 * np.cos(m), .30 * np.sin(m)
        u, w = (X - x0) * np.cos(m) + (Y - y0) * np.sin(m), -(X - x0) * np.sin(m) + (Y - y0) * np.cos(m)
        e = np.hypot(u / .095, w / .045 * (1 + .5 * u / .1))
        k = mix(k, hexc('#8d7a3c'), L3(step(1.25, 1.0, e) * .8))
        k = mix(k, hexc('#e6d9a4'), L3(step(.95, .75, e)))
    k = mix(k, hexc('#e0b322'), L3(step(.935, .965, q)))
    write('Lemon', b, size(c, S, S // 2), size(k, 128, 128), (-L / 2, L / 2, spine))


# ------------------------------------------------------------ chili: long and bent, the stalk at +Z
def chili():
    K, L = 12, .112
    ts = np.array([0, .01, .05, .13, .25, .40, .55, .70, .82, .90, .95, .985, 1])
    fs = np.array([0, .10, .24, .40, .58, .76, .90, 1, 1.02, .98, .86, .55, 0])
    R = .0092
    mid = lambda t: np.array([.017 * (1 - t) ** 2 - .004 * np.sin(t * 3), .0040 * np.sin(t * 6 + 1), (t - .5) * L])
    a = turn(K)
    b = Body([(mid(t), [1, 0, 0], [0, .94, 0], R * f * (1 + wob(a, (2, .05, t * 5), (3, .06, t * 7), (5, .02, t * 20)))) for t, f in zip(ts, fs)], K)
    low = b.v[:, 1].min()
    e = mid(1.0)
    cap_ = [e + [0, 0, -.0065], e + [0, 0, -.0050], e + [0, 0, -.001], e + [0, 0, .0022], e + [0, 0, .003]]
    b.add(stick(cap_, [.0002, .0090, .0076, .0034, .0002], 9), SPOT)
    b.add(stick([e + [0, 0, .001], e + [0, 0, .002], e + [-.001, .001, .011], e + [-.0045, .004, .020], e + [-.0085, .0075, .0275], e + [-.0088, .0078, .028]], [.0002, .0023, .0018, .0017, .0022, .0002], 6), SPOT)
    b.v[:, 1] -= low
    spine = [np.array([*(mid(t) - [0, low, 0])[:2], max(R * np.interp(t, ts, fs), .0016)]) for t in np.linspace(0, 1, 16)]
    T, A = around()
    mask = (lum(raw('food_apple-skin')) > .08).astype(float)
    mask = ndimage.binary_erosion(mask > .5, iterations=6).astype(float)
    c = quilt(read(folder('food_apple-skin')), (.02, .02, .98, .80), 512, 256, 90, 8, mask)
    g = lum(c)
    c = mix(hexc('#97170b'), hexc('#bd2813'), L3(step(.55, 1.45, ndimage.gaussian_filter(g / ndimage.gaussian_filter(g, 12, mode='wrap'), 1.2))))
    c = c * L3(np.clip(1 + .12 * np.sin(A * 3 + T * 5) + .08 * np.sin(A * 5 - T * 9), .8, 1.2))
    c = mix(c, hexc('#5c1208'), L3(step(.10, .0, T) * .7))
    c = mix(c, hexc('#a65a1c'), L3(step(.90, 1.0, T) * .6))
    # inside: a thin red wall, hollow, three pale ribs with flat seeds
    X, Y, s, a = raster()
    q = s * (1 + .05 * np.sin(3 * a + .4))
    k = mix(hexc('#3c0d06'), hexc('#6b1c0c'), L3(step(.0, .75, q)))
    k = mix(k, hexc('#c23c1c'), L3(step(.70, .77, q)))
    k = mix(k, hexc('#e07a48'), L3(np.exp(-((q - .76) / .045) ** 2) * .7))
    k = mix(k, hexc('#a01c0c'), L3(step(.93, .97, q)))
    r = np.random.default_rng(5)
    for j in range(3):
        w0 = .5 + j * 2.05 + r.uniform(-.2, .2)
        d = np.abs(way(a, w0 + .5 * (s - .5))) * s
        k = mix(k, hexc('#e2b98a'), L3(step(.13, .07, d) * step(.80, .74, q) * step(.18 + .1 * (j == 1), .30, s)))
        for z, o in ((.42, .26), (.55, -.27)):
            x0, y0 = z * np.cos(w0 + o / z), z * np.sin(w0 + o / z)
            e_ = np.hypot(X - x0, (Y - y0) * 1.3) / .135
            k = mix(k, hexc('#9a6a2a'), L3(step(1.2, 1.0, e_)))
            k = mix(k, hexc('#eed89c'), L3(step(1.0, .8, e_)))
    b.touch = green(dead * [.55, .78, .45])
    write('Chili', b, size(c, S, S // 2), size(k, 128, 128), (-L / 2, L / 2, spine), ', wide = Vector2(1.0, 0.94)')


# ------------------------------------------------------------ pumpkin: eleven ribs, a corky stalk with five edges
def pumpkin():
    N, R, H = 11, .0575, .070
    K = N * 4
    ts = np.array([0, .004, .03, .09, .19, .32, .46, .60, .73, .84, .92, .97, .992, 1])
    fs = np.array([0, .12, .42, .68, .87, .975, 1, .975, .89, .74, .55, .34, .14, 0])
    high = lambda t: H * (t + .10 * step(.07, .0, t) - .15 * step(.86, 1.0, t))
    a = turn(K)
    rib = np.abs(np.cos(a * N / 2)) ** .55                                    # 1 on a rib, 0 in a groove
    rings = []
    for t, f in zip(ts, fs):
        deep = .115 * step(0, .12, min(t, 1 - t) + .02)
        rings.append(([0, high(t), 0], [1, 0, 0], [0, 0, 1], R * f * (1 - deep * (1 - rib) + wob(a, (2, .015, 1), (3, .018, t * 2)))))
    b = Body(rings, K)
    top = high(1.0)
    st = np.array([[0, top - .003, 0], [0, top - .002, 0], [.0005, top + .004, 0], [.003, top + .013, .001], [.0075, top + .021, .002], [.0085, top + .0222, .0022]])
    b.add(stick(st, [.0002, .0115, .0070, .0055, .0062, .0002], 5, up=(0, 0, 1)), SPOT)
    b.v[:, 1] -= b.v[:, 1].min()
    low = -min(high(t) for t in ts)
    ys = np.array([high(t) + low for t in ts])
    i = slice(ys[:6].argmin(), ys.argmax() + 1)                               # the outer skin only, not the dents at both ends
    spine = [np.array([0, 0, max(np.interp(y, ys[i], (R * fs)[i]), .006)]) for y in np.linspace(0, ys.max(), 16)]
    T, A = around()
    c = quilt(read(folder('food_pear-skin')), (.02, .44, .92, .98), 512, 256, 120, 9)
    g = lum(c)
    g = g / ndimage.gaussian_filter(g, 40, mode='wrap')
    net = fine('leather_wrinkled', 12, crop=(.42, .02, .98, .58))
    c = mix(hexc('#a34c10'), hexc('#d47a20'), L3(step(.78, 1.22, g)))
    c = c * L3(np.clip(.5 + .5 * at(net, A * 163, T * 400), .8, 1.12))
    on = np.abs(np.cos(A * N / 2))
    c = mix(c, c * [.66, .50, .42], L3(step(.42, .05, on)))
    c = mix(c, hexc('#dc9038'), L3(step(.80, 1.0, on) * .30))
    streak = at(fine('wood_oiled-dark', 14), T * 200, A * 163)
    c = mix(c, hexc('#7a7230'), L3(np.clip(step(1.0, .78, streak) * step(.60, .97, T) * .5, 0, 1)))
    c = mix(c, hexc('#6d5a34'), L3(step(.06, .0, T) * .6))
    r = np.random.default_rng(3)
    for _ in range(16):                                                       # scabs and spots
        t0, a0, w = r.uniform(.15, .85), r.uniform(0, 2 * np.pi), r.uniform(.5, 1.3)
        d = np.hypot(way(A, a0) / (.06 * w), (T - t0) / (.020 * w))
        c = mix(c, hexc('#8b6a3c'), L3(step(1.1, .5, d) * .7))
    # inside: thick flesh, then threads and flat seeds around a hollow
    X, Y, s, a = raster()
    q = s * (1 + .03 * np.sin(3 * a + 1) + .014 * np.sin(5 * a))
    v = even(lum(read(folder('leather_cracked'))), 10)
    v = at(v, 300 + X * 210, 420 + Y * 210) / v.std()
    rays = at(fine('wood_oiled-dark', 12), s * 170, (a / np.pi + 1) * 512)
    k = mix(hexc('#cf7718'), hexc('#eda83c'), L3(step(-1.6, 1.8, v)))
    k = k * L3(np.clip(.6 + .4 * rays, .82, 1.14))
    core = step(.60, .54, q + .02 * np.sin(13 * a) + .03 * v * .4)
    strings = at(even(lum(read(folder('bark_dead-trunk'))), 8), 100 + (a / np.pi + 1) * 400 + 30 * np.sin(s * 11), s * 300)
    pulp = mix(hexc('#7d3306'), hexc('#d9821e'), L3(step(-1.1, 1.3, strings / strings.std())))
    k = mix(k, pulp, L3(core))
    k = mix(k, k * .42, L3(step(.34, .10, s)))
    for j in range(24):
        w0, s0 = j * 2.39996 + r.uniform(-.2, .2), .24 + .28 * np.sqrt((j + .5) / 24)
        x0, y0 = s0 * np.cos(w0), s0 * np.sin(w0)
        b_ = w0 + r.uniform(-.7, .7)
        u, w = (X - x0) * np.cos(b_) + (Y - y0) * np.sin(b_), -(X - x0) * np.sin(b_) + (Y - y0) * np.cos(b_)
        e = np.hypot(u / .085, w / .046 * (1 + .45 * u / .085))
        k = mix(k, hexc('#6e3a10'), L3(step(1.35, 1.05, e) * .8))
        k = mix(k, hexc('#efe0b4'), L3(step(1.0, .82, e)))
        k = mix(k, hexc('#cdb47c'), L3(step(.55, .3, e) * .5))
    k = mix(k, hexc('#a8791e'), L3(step(.925, .95, q) * .7))
    k = mix(k, hexc('#b3540f'), L3(step(.96, .985, q)))
    b.touch = green(grade(read(folder('bark_dark-rough'), (.1, .1, .4, .4), 64), .7, 1.0, (1.12, 1.05, .70)))
    write('Pumpkin', b, size(c, S, S // 2), size(k, 128, 128), (0, ys.max(), spine))


for food in (tomato, lemon, chili, pumpkin):
    food()
glb.save(os.path.join(OUT, 'foods.glb'))
print('\n'.join(notes))

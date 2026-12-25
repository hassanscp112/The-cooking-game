"""The soft inside of an aubergine that was burnt over coals: what is left when its black skin is pulled off. It has the line of the whole one in
salad_foods.py, only a little thinner, so it was in there all the time. Prints its lines for game/mortar/part.gd.
    python tools/art/aubergine_flesh.py SCANS_DIR OUT_DIR"""
from foodkit import *  # noqa

L3 = lambda q: q[..., None]
way = lambda a, b: (a - b + np.pi) % (2 * np.pi) - np.pi


def loop(q, edge=.12):
    n, m = q.shape[:2]
    ramp = lambda k: step(0, edge, np.minimum(np.arange(k) + .5, k - np.arange(k) - .5) / k)
    w = np.minimum.outer(ramp(n), ramp(m))
    return q * w + np.roll(q, (n // 2, m // 2), (0, 1)) * (1 - w)


def fine(name, soft=24, turned=False):
    g = lum(read(folder(name), None, 512))
    g = g.T if turned else g
    g = loop(g / ndimage.gaussian_filter(g, soft, mode='nearest'))
    return (g - g.mean()) / g.std()


def at(q, x, y):
    n = q.shape[0]
    return ndimage.map_coordinates(q, [y % n, x % n], order=1, mode='grid-wrap')


K, small_ = 26, .86
prof = [(-.0790, 0), (-.0786, .0060), (-.0765, .0135), (-.0710, .0215), (-.0610, .0288), (-.0470, .0332), (-.0300, .0342), (-.0110, .0322), (.0080, .0284), (.0260, .0242),
        (.0420, .0208), (.0550, .0182), (.0640, .0150), (.0690, .0090), (.0705, 0)]
a = turn(K)
R = lambda z: np.interp(z, [q[0] for q in prof], [q[1] for q in prof])
mid = lambda z: np.array([.0100 * (1 - np.cos((z + .02) * 17)), -(.0342 - R(np.clip(z, -.030, .050))) * .97 + .16 * max(z - .058, 0), 0])
r = np.random.default_rng(3)
ridge = r.uniform(-1, 1, K)                                          # soft strings along it, some thicker, some gone
ridge2 = r.uniform(-1, 1, K)


def form(z):
    t = .5 + .5 * np.sin(z * 55 + 1)
    return .895 * (1 + .075 * (ridge * t + ridge2 * (1 - t)) + .030 * np.cos(3 * a + 1 + z * 26) + .035 * np.sin(z * 118 + 2 * a) + .02 * np.sin(z * 240 - 3 * a))


b = Body([(mid(z) * [1, 1, 1] + [0, 0, z], [1, 0, 0], [0, 1, 0], q * form(z)) for z, q in prof], K)
low = b.v[:, 1].min()
b.v[:, 1] = (b.v[:, 1] - low) * .88                                 # soft: it lies there a little flat
spine = [np.append((mid(z) - [0, low, 0])[:2] * [1, .88], max(R(z) * .895, .008)) for z in np.linspace(-.0790, .0705, 16)]

T, A = around()
Z = np.interp(T, b.w[:len(prof) * (K + 1)].reshape(-1, K + 1)[:, 0], [q[0] for q in prof])
grain, grain2 = fine('wood_beam-rough', 20), fine('wood_grey-raw', 14)
if abs(np.diff(grain, axis=0)).mean() > abs(np.diff(grain, axis=1)).mean():      # the strings run along it
    grain = grain.T
if abs(np.diff(grain2, axis=0)).mean() > abs(np.diff(grain2, axis=1)).mean():
    grain2 = grain2.T
cloud = ndimage.gaussian_filter(at(fine('leather_wrinkled', 80), A * 82, T * 200), 9, mode='wrap')
cloud = (cloud - cloud.mean()) / cloud.std()
warp = ndimage.gaussian_filter(at(fine('food_flour-close', 60), A * 163, T * 90 + 30), (16, 9), mode=('nearest', 'wrap'))
wave = .055 * warp / warp.std() + .02 * np.sin(Z * 95 + 6 * A)            # the strings part and meet again, no two run alike
g = .6 * at(grain, (A + wave) * 326, T * 90) + .8 * at(grain2, (A + wave * 1.3) * 326, T * 60 + 40)
g = g - ndimage.gaussian_filter(g, (3, 10), mode=('nearest', 'wrap'))                 # no joint or knot of the wood it comes from
g = ndimage.gaussian_filter(g, (3.5, .8), mode=('nearest', 'wrap'))
g = (g - g.mean()) / g.std()
soft = ndimage.gaussian_filter(at(fine('food_flour-close', 30), A * 163, T * 200), 2.2, mode='wrap')       # soft wet lumps break them up
soft = (soft - soft.mean()) / soft.std()
g = g * step(-1.4, .9, soft + .5 * cloud) + .35 * soft
c = mix(hexc('#8b8463'), hexc('#c9c6a2'), L3(step(-2.6, 2.2, g + .45 * cloud)))
c = mix(c, hexc('#8d7850'), L3(step(.6, 2.4, cloud) * .50))                       # where the smoke went in deeper
c = mix(c, hexc('#6a5d3f'), L3(step(-1.5, -2.6, g) * .55))
c = mix(c, hexc('#e6e3c8'), L3(step(1.5, 2.6, g + .3 * soft) * .55))                # wet strings catch the light
for i in range(150):                                                               # its seeds, in three loose bands
    band = r.integers(3)
    a0, t0 = (band / 3 + .1 + r.normal(0, .055)) % 1, r.uniform(.16, .78)
    d = np.hypot(((A - a0 + .5) % 1 - .5) * 6.283 * np.maximum(R(Z), .004) / .00125, (T - t0) * .15 / .0021)
    c = mix(c, hexc('#7a5b34'), L3(step(1.25, .65, d) * r.uniform(.45, .85)))
    c = mix(c, hexc('#d9cfa2'), L3(step(.55, .1, np.hypot(d, 0) + .25 * (T - t0) / .01) * .35))
burnt = fine('ground_burned', 40)
f = at(burnt, A * 163, T * 260)
c = mix(c, hexc('#1d1511'), L3(step(2.1, 2.6, f + .3 * cloud) * .9))               # crumbs of the burnt skin that stayed on it
c = mix(c, hexc('#4a3820'), L3(step(.93, 1.0, T) * .6))

X, Y, s, w = raster(1.06, 256)
v = at(fine('food_flour-close', 14), 60 + X * 190, 300 + Y * 190)
v2 = at(fine('leather_cracked', 30), 200 + X * 170, 100 + Y * 170)
k = mix(hexc('#96906a'), hexc('#cdc9a4'), L3(step(-2.0, 1.8, v * .7 + v2 * .6)))
k = mix(k, hexc('#857a54'), L3(step(.80, .98, s) * .6))
for j in range(3):                                                                 # its seeds: brown now, in three crooked arcs
    for i in range(15):
        q = i / 14 - .5
        w0 = j * 2 * np.pi / 3 + .4 + q * 1.75
        for deep in (0, 1):
            s0 = .50 + .17 * deep - .68 * q * q + r.uniform(-.05, .05)
            w1 = w0 + r.uniform(-.07, .07) + deep * .05
            x0, y0 = s0 * np.cos(w1), s0 * np.sin(w1)
            e = np.hypot(((X - x0) * np.cos(w1) + (Y - y0) * np.sin(w1)) / .040, (-(X - x0) * np.sin(w1) + (Y - y0) * np.cos(w1)) / .021)
            k = mix(k, hexc('#6b4c25'), L3(step(1.2, .7, e) * .8))
b.v = b.v * small_
write('Aubergine_Flesh', b, size(c, S, S // 2), size(k, 128, 128), (-.0790 * small_, .0705 * small_, [q * small_ for q in spine]))
glb.save(os.path.join(OUT, 'aubergine_flesh.glb'))
print('\n'.join(notes))

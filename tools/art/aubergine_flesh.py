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


K, small_ = 30, .86
prof = [(-.0790, 0), (-.0786, .0060), (-.0765, .0135), (-.0710, .0215), (-.0610, .0288), (-.0470, .0332), (-.0300, .0342), (-.0110, .0322), (.0080, .0284), (.0260, .0242),
        (.0420, .0208), (.0550, .0182), (.0640, .0150), (.0690, .0090), (.0705, 0)]
a = turn(K)
FLAT, WIDE = .72, 1.10
R = lambda z: np.interp(z, [q[0] for q in prof], [q[1] for q in prof])
mid = lambda z: np.array([.0100 * (1 - np.cos((z + .02) * 17)), -(.0342 - R(np.clip(z, -.030, .050))) * .97 + .16 * max(z - .058, 0), 0])
r = np.random.default_rng(3)


def form(z):
    # soft hills only: every sharp fold in the body would get a line of ink, and then it looks like carved wood
    return .905 * (1 + .050 * np.cos(3 * a + 1 + z * 26) + .045 * np.sin(z * 80 + 2 * a) + .030 * np.sin(z * 120 - a) + .025 * np.cos(4 * a - z * 40))


b = Body([(mid(z) * [1, 1, 1] + [0, 0, z], [1, 0, 0], [0, 1, 0], q * form(z)) for z, q in prof], K)
low = b.v[:, 1].min()
b.v[:, 1] = (b.v[:, 1] - low) * FLAT                                # soft: it lies there flat and a little wide
b.v[:, 0] *= WIDE
b.n = b.n / [WIDE, FLAT, 1]
b.n /= np.maximum(np.linalg.norm(b.n, axis=-1, keepdims=True), 1e-9)
spine = [np.append((mid(z) - [0, low, 0])[:2] * [WIDE, FLAT], max(R(z) * .895, .008)) for z in np.linspace(-.0790, .0705, 16)]

T, A = around()
Z = np.interp(T, b.w[:len(prof) * (K + 1)].reshape(-1, K + 1)[:, 0], [q[0] for q in prof])
Y_, X_ = np.mgrid[0:256, 0:512].astype(float)


def field(long, wide, seed):
    """soft hills, longer than wide, closed round the width"""
    q = ndimage.gaussian_filter(np.random.default_rng(seed).normal(size=(256, 512)), (long, wide), mode=('nearest', 'wrap'))
    return q / q.std()


bend = field(16, 30, 1) * 13 + field(8, 12, 2) * 4
pull = lambda q, k=1.0: ndimage.map_coordinates(q, [Y_ + .7 * k * bend, (X_ + k * bend) % 512], order=1, mode='grid-wrap')
# it is all soft threads, stuck together with juice: they swing, part and melt into one another, and between them one looks into the dark
thick_, thin = pull(field(30, 12.0, 3)), pull(field(17, 4.6, 4), 1.2)
back = (1 - np.minimum(np.abs(thick_) / 1.1, 1)) ** 1.3                      # round backs, narrow gaps
gap = step(1.15, 2.1, np.abs(thick_) + .30 * thin)
soft = ndimage.gaussian_filter(at(fine('food_flour-close', 30), A * 163, T * 200), 2.0, mode='wrap')       # wet lumps break them up
soft = (soft - soft.mean()) / soft.std()
cloud = field(22, 26, 6)
melt = step(-.6, 1.2, field(12, 16, 7))                                       # and here they have melted into a mash
g = (back * 1.5 - .7) + .26 * thin
g = g * (1 - .60 * melt) + .30 * soft
c = mix(hexc('#465038'), hexc('#c3cdb2'), L3(step(-1.15, 1.25, g + .20 * cloud)))
c = mix(c, hexc('#1b1f12'), L3(gap * (1 - .5 * melt) * .9))
c = mix(c, hexc('#7d7550'), L3(step(.5, 2.0, cloud) * .50))                       # where the smoke went in deeper
c = mix(c, hexc('#fcfff2'), L3(step(.62, 1.05, back - .22 * np.abs(soft) + .10 * thin) * step(-.6, 1.0, field(7, 9, 8)) * .80))   # wet backs catch the light
for i in range(110):                                                               # its seeds, in three loose bands
    band = r.integers(3)
    a0, t0 = (band / 3 + .1 + r.normal(0, .055)) % 1, r.uniform(.16, .78)
    d = np.hypot(((A / 6.2832 - a0 + .5) % 1 - .5) * 6.283 * np.maximum(R(Z), .004) / .00125, (T - t0) * .15 / .0021)
    c = mix(c, hexc('#7d6a3a'), L3(step(1.25, .65, d) * r.uniform(.35, .75)))
burnt = fine('ground_burned', 40)
f = ndimage.gaussian_filter(at(burnt, A * 82, T * 256), 1.6, mode=('nearest', 'wrap'))
f = f / f.std()
c = mix(c, hexc('#2a1f16'), L3(step(2.7, 3.1, f + .4 * cloud) * .85))               # crumbs of the burnt skin that stayed on it
c = mix(c, hexc('#4a3820'), L3(step(.93, 1.0, T) * .6))

X, Y, s, w = raster(1.06, 256)
v = at(fine('food_flour-close', 14), 60 + X * 190, 300 + Y * 190)
v2 = at(fine('leather_cracked', 30), 200 + X * 170, 100 + Y * 170)
k = mix(hexc('#87906c'), hexc('#d0d9bc'), L3(step(-2.0, 1.8, v * .7 + v2 * .6)))
k = mix(k, hexc('#7f8252'), L3(step(.80, .98, s) * .6))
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

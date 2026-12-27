"""The skin of an aubergine that lay in the embers until it was black: dry paper in long folds, grey ash on the folds, and cracks where its brown
juice came out. A picture for the same places as aubergine.png (salad_foods.py), only how black it is comes from the game. How wet: alpha.
    python tools/art/aubergine_burnt.py SCANS_DIR OUT_DIR"""
from foodkit import *  # noqa

L3 = lambda q: q[..., None]
W, H = 256, 128
r = np.random.default_rng(11)


def loop(q, edge=.12):
    n, m = q.shape[:2]
    ramp = lambda k: step(0, edge, np.minimum(np.arange(k) + .5, k - np.arange(k) - .5) / k)
    w = np.minimum.outer(ramp(n), ramp(m))
    return q * w + np.roll(q, (n // 2, m // 2), (0, 1)) * (1 - w)


def fine(name, soft=24):
    g = lum(read(folder(name), None, 512))
    g = loop(g / ndimage.gaussian_filter(g, soft, mode='nearest'))
    return (g - g.mean()) / g.std()


def at(q, x, y):
    n = q.shape[0]
    return ndimage.map_coordinates(q, [y % n, x % n], order=1, mode='grid-wrap')


def field(long, wide, seed):
    """soft hills, longer than wide, closed round the width"""
    q = ndimage.gaussian_filter(np.random.default_rng(seed).normal(size=(H * 2, W * 2)), (long, wide), mode=('nearest', 'wrap'))
    return q / q.std()


T, A = around(H * 2, W * 2)
Y, X = np.mgrid[0:H * 2, 0:W * 2].astype(float)
bend = field(20, 26, 1) * 9 + field(9, 12, 2) * 3
pull = lambda q: ndimage.map_coordinates(q, [Y + .4 * bend, (X + bend) % (W * 2)], order=1, mode='grid-wrap')

# folds: they run along it, part and meet; each has a light back and a dark foot
f1, f2 = pull(field(34, 7.5, 3)), pull(field(15, 3.6, 4))
ridge = 1 - np.minimum(np.abs(f1) / 1.0, 1)
small_ = 1 - np.minimum(np.abs(f2) / .9, 1)
high = .66 * ridge ** 1.6 + .34 * small_ ** 1.5
grit = at(fine('ground_burned', 30), A / 6.2832 * 512, T * 256)
skin = at(fine('leather_wrinkled', 26), A / 6.2832 * 512, T * 256)
high = high + .075 * skin + .04 * grit
light = (high - ndimage.gaussian_filter(high, 5, mode=('nearest', 'wrap')))      # what stands out catches it from all sides

c = mix(hexc('#0c0c10'), hexc('#3e424c'), L3(step(-.30, .42, light)))
c = mix(c, hexc('#2a2020'), L3(step(.3, 1.6, field(24, 30, 5)) * .55))                       # not black all over: browner here and there

ash = field(11, 13, 6) + .55 * field(4, 5, 7) + 1.3 * light + .22 * grit                       # ash stays on the backs of the folds
c = mix(c, hexc('#84888e'), L3(step(.75, 1.7, ash) * .72))
c = mix(c, hexc('#b4bac0'), L3(step(1.75, 2.5, ash) * .70))

wet = np.zeros((H * 2, W * 2))
B = A + bend * 2 * np.pi / (W * 2) + .05 * skin                                             # the same bends as the folds have
for k in range(7):                                                                          # it burst: long cracks, juice at their edges
    a0, t0, long = k / 7 * 2 * np.pi + r.uniform(-.3, .3), r.uniform(.18, .66), r.uniform(.07, .19)
    s = np.clip((T - t0) / long, -1, 1)
    d = np.abs((B - a0 + np.pi) % (2 * np.pi) - np.pi) * .030 + 1.0 * (np.abs(T - t0) > long)
    w = .0024 * np.sqrt(np.maximum(1 - s * s, 0)) * r.uniform(.5, 1.15) * (1 + .35 * np.sin(T * 90 + k)) + 1e-6
    run = step(w * 3.0 + .0020, w * 1.2, d + .0007 * skin)
    c = mix(c, hexc('#2b160b'), L3(run * .8))
    wet = np.maximum(wet, run * .55)
    c = mix(c, hexc('#0d0806'), L3(step(w + .0010, w * .95, d)))
    c = mix(c, mix(hexc('#5a411f'), hexc('#94793f'), L3(step(-1, 1.6, skin + grit * .5))), L3(step(w * .85, w * .45, d)))
    wet = np.maximum(wet, step(w * .9, w * .5, d))
c = mix(c, hexc('#0e0a08'), L3(step(.92, 1.0, T) * .7))

sheet = np.zeros((S, S, 4))
half = lambda q: q.reshape(H, 2, W, 2, -1).mean((1, 3)).squeeze()
sheet[:H, :, :3], sheet[:H, :, 3] = half(c), half(wet)
g = at(fine('bark_dead-trunk', 30), *[q * 2.0 for q in np.meshgrid(np.arange(128.0), np.arange(128.0))])       # its hat: coal, with ash on its edges
hat = mix(hexc('#0e0d10'), hexc('#383a42'), L3(step(-1.2, 1.8, g)))
sheet[H:, H:, :3] = mix(hat, hexc('#868a90'), L3(step(1.2, 2.2, g) * .7))
sheet[H:, :H, :3] = hexc('#2a1a10')
sheet = np.clip(sheet, 0, 1)
Image.fromarray((sheet * 255 + .5).astype(np.uint8), 'RGBA').save(os.path.join(OUT, 'aubergine_burnt.png'))

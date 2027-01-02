"""The skin of a beech: smooth grey, with everything that has happened to it. One picture for the whole trunk, once round and from LOW to HIGH metres, painted with the
places where boughs once were, lichen, algae on the damp side, dark lines of rain and moss at the foot. Nothing round with a middle and no bow over a slit: that would be an eye."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from wood import waves, step

LOW, HIGH = -1.5, 14.5
SCANS = '/mnt/project-files/cc0/scans/'
W, H = 1024, 4096


def scars(seed):
    """[how far round 0..1, how high, half its width in metres, how deep]: where the tree closed over a lost bough it leaves a fold like a hanging moustache"""
    g = np.random.default_rng(seed + 70)
    out = []
    y = 1.15
    while y < 13:
        a = g.random()
        if all(abs((a - b[0] + .5) % 1 - .5) > .16 or abs(y - b[1]) > .7 for b in out):      # never two side by side: they would look back
            out.append((a, y, g.uniform(.22, .42) * (1 + .03 * y), g.uniform(.5, 1.)))
            y += g.uniform(.12, .48)
        y += .04
    return out


def swell(marks, u, h, wide):
    """the trunk is a little thicker over such a place, and folded in at its middle"""
    o = np.zeros(len(u))
    for a, y, s, deep in marks:
        x = ((u - a + .5) % 1 - .5) * wide
        d = (x / s) ** 2 + ((h - y) / (s * .75)) ** 2
        o += .022 * deep * np.exp(-d * 1.1)
    return o


def beech(out, marks, wide, seed):
    g = np.random.default_rng(seed + 80)
    hh = HIGH - (np.arange(H) + .5) / H * (HIGH - LOW)         # the first row is the highest
    u = (np.arange(W) + .5) / W
    px, py = wide / W, (HIGH - LOW) / H                        # metres to a dot
    U, Y = np.meshgrid(u, hh)
    n = lambda metres, k, flat=1.: waves((H, W), 1., seed * 100 + k, (metres / flat / py, metres / px)).astype(np.float32)
    big, mid, small = n(1.1, 1, .5), n(.30, 2), n(.07, 3)
    wrinkle = n(.16, 4, 9.)                                    # fine lines that go round the trunk
    wrinkle2 = n(.34, 5, 14.)
    grain = n(.018, 6)
    north = np.full((H, W), .5, np.float32)                    # where north is only the game knows: it lays algae and moss on (wood.gdshader)
    height = .17 * wrinkle + .17 * wrinkle2 + .25 * mid + .20 * small + .08 * grain
    dark = np.zeros((H, W), np.float32)
    pale = np.zeros((H, W), np.float32)
    for a, y, s, deep in marks:
        k = np.random.default_rng(int(a * 1e6))
        i0, i1 = np.searchsorted(-hh, -(y + s * 1.4)), np.searchsorted(-hh, -(y - s * 3.2))
        x = (((U[i0:i1] - a + .5) % 1 - .5) * wide + .012 * mid[i0:i1]) / s
        v = (Y[i0:i1] - y + .010 * small[i0:i1]) / s
        lean = k.normal(0, .12)
        steep = k.uniform(.75, 1.25)
        long = k.uniform(1.25, 1.9)
        bow = k.uniform(1.0, 1.2)                             # nearly straight to both sides: an arch over a slit would be a closed eye
        tip = k.uniform(.20, .45) * (1 if k.random() < .5 else -1)
        many = k.integers(1, 4)
        for j in range(many):                                  # folds under each other, hanging at both ends like a moustache, no two alike
            left, right = long * k.uniform(.40, 1.30), long * k.uniform(.40, 1.30)
            e = np.where(x < 0, left, right)
            c = .36 - j * k.uniform(.17, .26) - steep * .58 * (np.sqrt((x + lean + tip * (j - .5) * .5) ** 2 + .05) - .22) ** bow + .10 * wrinkle2[i0:i1] * .3
            w = (.036 + .030 * np.exp(-(x / .6) ** 2)) * k.uniform(.7, 1.3)
            reach = step(e, e * .30, np.abs(x))
            line = np.exp(-((v - c) / w) ** 2) * reach * (.72, .40, .26)[j] * deep * np.clip(.75 + .45 * small[i0:i1] + .3 * mid[i0:i1], 0, 1.2)
            dark[i0:i1] = np.maximum(dark[i0:i1], line)
            height[i0:i1] -= 1.9 * line
            height[i0:i1] += .8 * np.exp(-((v - c - .11) / .07) ** 2) * reach * deep * .7
    crack = step(1.0, 1.5, n(.10, 7, .12) + .3 * small) * step(2.2, .6, Y + .8 * big) * .5
    height -= crack
    # lichen: pale flat patches with sharp rims, larger and more of them higher up and on the brighter side
    li = .75 * n(.34, 8, 1.4) + .40 * n(.10, 9, 1.3) + .15 * small + .85 * n(1.9, 16, .8) - .30
    lich = step(.62, .74, li + .22 * (1 - north) - .55 * step(1.6, .4, Y)) * (.55 + .45 * step(-.4, .6, n(.05, 10)))
    li2 = step(1.25, 1.4, .7 * n(.10, 11, 1.2) + .5 * n(.04, 12) + .9 * n(1.3, 17))
    height += .22 * lich + .25 * li2
    # a film of algae where rain runs, in soft stripes
    alg = np.clip(.20 + .95 * north - .30 + .42 * n(1.6, 13, .18) + .25 * mid, 0, 1) * (1 - .5 * lich) * (.55 + .45 * step(13, 2, Y))
    wet = np.zeros((H, W), np.float32)                          # dark lines where the rain runs down
    for _ in range(17):
        a, y1, far, w = g.random(), g.uniform(3, 15), g.uniform(2, 9), g.uniform(.018, .07)
        x = ((U - a + .5) % 1 - .5) * wide + .05 * np.sin(Y * g.uniform(.6, 1.4) + a * 9) + .012 * mid
        t = (y1 - Y) / far
        wet = np.maximum(wet, np.exp(-(x / (w * (.5 + .9 * np.clip(t, 0, 1)))) ** 2) * step(0, .35, t) * step(1.15, .6, t) * g.uniform(.4, 1) * (.8 + .3 * small))
    stripe = n(.5, 18, .06)
    col = np.array([.338, .364, .384])[None, None] * (1 + .15 * stripe + .13 * big + .09 * mid + .07 * small + .06 * wrinkle + .05 * grain)[..., None]
    mix = lambda a, b, t: a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]
    col = mix(col, [.45, .42, .38], .22 * step(0, 1, n(.7, 15, 1.5)))
    col = mix(col, np.array([.560, .590, .585]) * (1 + .10 * small)[..., None], .62 * lich)
    col = mix(col, np.array([.62, .64, .60]), .60 * li2)
    col = mix(col, np.array([.300, .345, .165]) * (1 + .12 * mid + .1 * small)[..., None], .26 * alg)
    col = mix(col, [.205, .195, .170], .50 * wet)
    col = mix(col, [.125, .115, .100], 1.0 * np.clip(1.25 * dark + .8 * crack, 0, 1))
    col *= (1 - .10 * np.clip(-wrinkle - .5, 0, 1) - .08 * np.clip(-wrinkle2 - .6, 0, 1))[..., None]
    col = mix(col, [.215, .175, .125], .55 * step(.55, -.1, Y + .18 * big + .12 * mid))                 # earth the rain throws up
    moss = .5 + .175 * big + .10 * mid + .042 * small          # only how ragged; the game adds height and north
    # ready: the fourth channel makes the rims of moss and algae ragged
    Image.fromarray((np.clip(np.dstack([col, moss]), 0, 1) * 255 + .5).astype('u1')).save(out + '/beech_bark.png')
    height = gaussian_filter(height, .7, mode=('nearest', 'wrap')) * .0062
    _way(height, px, py).save(out + '/beech_bark_way.png')
    _moss(out)


def _way(height, px, py):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * px)
    dy = -np.gradient(height, axis=0) / py
    way = np.dstack([-dx, -dy, np.ones_like(dx)])
    way /= np.linalg.norm(way, axis=2, keepdims=True)
    return Image.fromarray(((way * .5 + .5) * 255 + .5).astype('u1'))


def _moss(out):
    mix = lambda a, b, t: a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]
    im = Image.open(SCANS + 'moss_ground/colour.jpg').convert('RGB').resize((512, 512), Image.LANCZOS)
    a = np.asarray(im, float) / 255
    l = a @ [.3, .59, .11]
    f = lambda x, s: gaussian_filter(x, s, mode='wrap')
    l = (l - f(l, 24)) / (l - f(l, 24)).std()
    green = np.array([.215, .245, .085])[None, None] * np.clip(1 + .34 * l, .35, 1.9)[..., None]
    green = mix(green, [.345, .345, .13], .5 * step(.9, 2.2, l))
    green = mix(green, [.085, .092, .040], .6 * step(-.6, -1.6, l))
    Image.fromarray((np.clip(np.dstack([green, np.clip(.5 + .2 * l, 0, 1)]), 0, 1) * 255).astype('u1')).save(out + '/moss.png')


def oak(out, wide, seed):
    """An oak's bark is torn open along the trunk: long ridges that part and meet again, grey on their backs, brown in their flanks, nearly black between. Rain and frost break the ridges across.
    No knots: a knot in a rim is an eye."""
    hh = HIGH - (np.arange(H) + .5) / H * (HIGH - LOW)
    u = (np.arange(W) + .5) / W
    px, py = wide / W, (HIGH - LOW) / H
    U, Y = np.meshgrid(u, hh)
    n = lambda metres, k, long=1.: waves((H, W), 1., seed * 100 + k, (metres * long / py, metres / px)).astype(np.float32)
    big, mid, small, grain = n(1.3, 1, 2.), n(.35, 2), n(.06, 3), n(.018, 4, 2.)
    wander = (.034 * n(.9, 5, 2.2) + .007 * n(.10, 6, 2.)) / px                # the ridges wander a little
    jj, ii = np.meshgrid(np.arange(W), np.arange(H))
    bend = lambda a: map_coordinates(a, [ii, (jj + wander) % W], order=1, mode='grid-wrap')
    coarse = np.abs(bend(n(.170, 7, 8.5)))                     # 0 in the middle of a crack
    fine = np.abs(bend(n(.100, 8, 6.)))
    old = step(13., 1., Y + .8 * big)                          # deep below, finer higher up
    crack = 1 - step(.02, .17 + .09 * old, coarse)
    crack2 = (1 - step(.01, .15, fine)) * (.75 - .25 * old)
    across = (1 - step(.01, .09, np.abs(n(.17, 9, .55) + .25 * small))) * step(.15, .5, coarse) * .42
    deep = np.clip(np.maximum(np.maximum(crack, crack2), across), 0, 1)
    back = step(.16, .62, coarse) * step(.06, .32, fine) * (1 - across)
    height = (1 - deep) * (.70 + .30 * old) + .22 * back + .07 * small + .05 * grain + .08 * mid
    mix = lambda a, b, t: a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]
    col = np.array([.275, .232, .180])[None, None] * (1 + .12 * big + .12 * mid + .10 * small + .10 * grain)[..., None]
    col = mix(col, np.array([.445, .430, .390]) * (1 + .10 * mid + .12 * small + .10 * grain)[..., None], .80 * back)
    col = mix(col, [.315, .235, .165], .30 * step(.1, .9, n(.45, 10, 2.)) * (1 - back))
    col = mix(col, [.072, .058, .046], np.clip(1.10 * deep ** 1.4, 0, .96))
    lich = step(.60, .78, .75 * n(.20, 11, 1.5) + .5 * n(.06, 12) + .8 * n(1.7, 13)) * back        # pale crusts on the backs only
    col = mix(col, np.array([.520, .545, .500]) * (1 + .12 * small)[..., None], .58 * lich)
    run = step(.5, 1.1, n(.55, 14, 9.))
    col = mix(col, [.150, .135, .110], .40 * run)
    col = mix(col, [.190, .155, .110], .45 * step(.50, -.1, Y + .18 * big + .12 * mid))
    moss = .5 + .175 * big + .10 * mid + .042 * small + .05 * (back - .5)
    Image.fromarray((np.clip(np.dstack([col, moss]), 0, 1) * 255 + .5).astype('u1')).save(out + '/oak_bark.png')
    _way(gaussian_filter(height, .8, mode=('nearest', 'wrap')) * .019, px, py).save(out + '/oak_bark_way.png')

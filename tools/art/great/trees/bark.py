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


def _quilt(src, good, w, h, pw, ph, ow, oh, seed):
    """A big cloth sewn out of pieces of a small one: each piece is the one that fits its neighbours best, and the seam runs where they are most alike. Closed from left to right.
    src: layers (rows, columns, n), the first two are compared. good: where a piece may begin"""
    from numba import njit

    @njit(cache=False)
    def misfit(src, ys, xs, want, weigh, step_):
        best = np.empty(len(ys))
        for k in range(len(ys)):
            e = 0.
            for i in range(0, want.shape[0], step_):
                for j in range(0, want.shape[1], step_):
                    if weigh[i, j] > 0:
                        for c in range(2):
                            d = src[ys[k] + i, xs[k] + j, c] - want[i, j, c]
                            e += d * d
            best[k] = e
        return best

    def seam(e):
        """the cheapest way from the first row to the last: for each row, where it crosses"""
        c = e.copy()
        for i in range(1, len(c)):
            p = np.pad(c[i - 1], 1, constant_values=1e18)
            c[i] += np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
        j = int(c[-1].argmin())
        way = [j]
        for i in range(len(c) - 2, -1, -1):
            a = max(0, j - 1)
            j = a + int(c[i, a:j + 2].argmin())
            way.append(j)
        return np.array(way[::-1])
    g = np.random.default_rng(seed)
    nx, ny = int(round(w / (pw - ow))), int(np.ceil(h / (ph - oh)))
    W_, H_ = nx * (pw - ow), ny * (ph - oh) + oh
    out = np.zeros((H_, W_ + ow, src.shape[2]), np.float32)
    ys, xs = np.nonzero(good)
    for r in range(ny):
        for c in range(nx):
            y, x = r * (ph - oh), c * (pw - ow)
            want, weigh = out[y:y + ph, x:x + pw].copy(), np.zeros((ph, pw))
            if r:
                weigh[:oh] = 1
            if c:
                weigh[:, :ow] = 1
            last = c == nx - 1
            if last:                                           # it has to fit the first one of its row as well
                want[:, -ow:] = out[y:y + ph, :ow]
                weigh[:, -ow:] = 1
            k = g.choice(len(ys), 1500)
            e = misfit(src, ys[k], xs[k], want.astype(np.float64), weigh, 3)
            k = k[g.choice(np.argsort(e)[:4])] if weigh.any() else k[0]
            new = src[ys[k]:ys[k] + ph, xs[k]:xs[k] + pw]
            d = ((new[..., :2] - want[..., :2]) ** 2).sum(-1)
            take = np.ones((ph, pw), np.float32)
            jj, ii = np.arange(pw)[None], np.arange(ph)[:, None]
            soft = lambda t: np.clip(t / 3 + .5, 0, 1)
            if c:
                take *= soft(jj - seam(d[:, :ow])[:, None])
            if last:
                take *= soft(pw - ow + seam(d[:, -ow:])[:, None] - jj)
            if r:
                take *= soft(ii - seam(d[:oh].T)[None])
            out[y:y + ph, x:x + pw] = want * (1 - take[..., None]) + new * take[..., None]
            if last:
                out[y:y + ph, :ow] = out[y:y + ph, W_:]
    return out[:h, :W_]


def _cracked(W, H, px, py, BIG, seed, pw=190, ph=124, ow=48, oh=34):
    """the shapes of cracked bark, sewn out of the clean parts of a real scan (Poly Haven tree_bark_03, CC0). BIG: so many metres the scan's one metre becomes. Gives how high it stands, and its fine lines"""
    f = '/mnt/project-files/cc0/scans-rainforest/tree_bark_03/'
    size = (int(BIG / px), int(BIG / py))
    c = np.asarray(Image.open(f + 'colour.jpg').convert('RGB').resize(size, Image.LANCZOS), np.float32) / 255
    d = np.asarray(Image.fromarray(np.asarray(Image.open(f + 'height.png')).astype(np.float32)).resize(size, Image.BICUBIC)) / 65535.
    soft = lambda a, m: gaussian_filter(a, (m / py, m / px), mode='wrap')
    d = d - soft(d, .10)
    d /= np.sqrt(soft(d * d, .25)) + .25 * d.std()             # as deep everywhere
    l = c @ np.array([.3, .59, .11], np.float32)
    l = np.log(l + .02) - np.log(soft(l, .12) + .02)
    src = np.dstack([np.clip(d, -3, 3), np.clip(l * 4, -4, 4)]).astype(np.float32)
    bad = np.zeros(l.shape, bool)
    bad[:, :int(.43 * size[0])] = bad[:, int(.90 * size[0]):] = True                                     # moss to both sides, a scar on the left
    bad |= soft((l < -.9).astype(np.float32), .010) > .55                                             # pits
    s = np.pad(bad.astype(np.int64).cumsum(0).cumsum(1), ((1, 0), (1, 0)))
    good = (s[ph:, pw:] - s[:-ph, pw:] - s[ph:, :-pw] + s[:-ph, :-pw]) == 0
    print('places to cut from', good.sum())
    src = np.concatenate([src, src[:, ::-1]], 1)               # and mirrored
    good = np.concatenate([np.pad(good, ((0, ph - 1), (0, pw - 1))), np.pad(good[:, ::-1], ((0, ph - 1), (pw - 1, 0)))], 1)
    q = _quilt(src, good, W, H, pw, ph, ow, oh, seed)
    q = np.dstack([np.asarray(Image.fromarray(q[..., i]).resize((W, H), Image.BICUBIC)) for i in range(2)])
    return q[..., 0], q[..., 1] / 4


def oak(out, wide, seed):
    """An oak's bark is torn open along the trunk: long ridges broken across into plates, grey on their backs, brown in their flanks, nearly black between. Sewn out of the clean parts of a real scan
    (Poly Haven tree_bark_03, CC0), with no knot in it: a knot in a rim is an eye. Light in the wood comes from everywhere, so the depth has to be in the colour as well."""
    W, H = 2048, 4096                                          # finer across than along, as the cracks are
    BIG = 2.2                                                 # so many metres the scan's one metre becomes: an old tree has wider plates
    hh = HIGH - (np.arange(H) + .5) / H * (HIGH - LOW)
    u = (np.arange(W) + .5) / W
    px, py = wide / W, (HIGH - LOW) / H
    U, Y = np.meshgrid(u, hh)
    n = lambda metres, k, long=1.: waves((H, W), 1., seed * 100 + k, (metres * long / py, metres / px)).astype(np.float32)
    h, fine = _cracked(W, H, px, py, BIG, seed)
    big, mid, small = n(1.3, 1, 2.), n(.35, 2), n(.06, 3)
    old = step(13., 1., Y + .8 * big)
    h = h + .50 * n(.27, 7, 6.)                                # some cracks are deeper than others
    crack = step(-.55 - .25 * (1 - old), -1.45 - .35 * (1 - old), h)
    back = step(-.35, .75, h)
    mix = lambda a, b, t: a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]
    col = np.array([.262, .218, .168])[None, None] * (1 + .12 * big + .12 * mid)[..., None]
    col = mix(col, np.array([.415, .400, .362]) * (1 + .10 * mid + .08 * big)[..., None], .88 * back)
    col = mix(col, [.315, .235, .165], .28 * step(.1, .9, n(.45, 10, 2.)) * (1 - back))
    lich = step(.60, .78, .75 * n(.20, 11, 1.5) + .5 * n(.06, 12) + .8 * n(1.7, 13)) * back
    col = mix(col, np.array([.520, .545, .500]) * (1 + .12 * small)[..., None], .50 * lich)
    col = mix(col, [.150, .135, .110], .30 * step(.5, 1.1, n(.55, 14, 9.)))
    col *= np.exp(np.clip(fine * 1.55, -1.8, .55))[..., None]  # the scan's own fine lines and grains
    col = mix(col, [.050, .040, .032], .90 * crack)
    col = mix(col, [.190, .155, .110], .40 * step(.50, -.1, Y + .18 * big + .12 * mid) * (1 - crack))
    moss = .5 + .175 * big + .10 * mid + .042 * small + .05 * (back - .5)
    Image.fromarray((np.clip(np.dstack([col, moss]), 0, 1) * 255 + .5).astype('u1')).save(out + '/oak_bark.png')
    high = (np.clip(h, -2.2, 1.6) * (.75 + .35 * old) + .5 * fine) * .0052
    _way(gaussian_filter(high, (.5, .9), mode=('nearest', 'wrap')), px, py).save(out + '/oak_bark_way.png')


def folds(u, y):
    """the muscles of a hornbeam's trunk: 1 on the back of one, 0 down in the fold between two. u: once round is 1. Five big ones that wind a little, and small ones on them that come and go"""
    w = 2 * np.pi * u
    a = 2.5 * w + .55 * np.sin(w + .9 * y + 1) + .42 * np.sin(2 * w - .55 * y) + .30 * np.sin(1.7 * y + 2) + .16 * y
    b = 5.5 * w - .50 * np.sin(w - 1.1 * y) + .45 * np.sin(3 * w + .8 * y + 2) + .35 * np.sin(1.3 * y) + .22 * y
    one, two = np.abs(np.sin(a)) ** .95, np.abs(np.sin(b)) ** .90
    deep = .72 + .28 * np.sin(1.1 * y + 3 * w)                  # a fold is deep here and shallow there
    return np.clip(1 - .90 * deep * (1 - one) - .34 * (1.3 - deep) * (1 - two), 0, 1)


def hornbeam(out, wide, seed):
    """A hornbeam's bark: smooth and grey as a beech's, with pale lines like a stretched net that run up along its muscles, dark in the folds. What is fine in it comes from a scan
    (Poly Haven japanese_zelkova_bark, CC0: as smooth, with the same upright strips), without its orange"""
    W, H = 1024, 4096
    BIG = 1.1
    hh = HIGH - (np.arange(H) + .5) / H * (HIGH - LOW)
    px, py = wide / W, (HIGH - LOW) / H
    U, Y = np.meshgrid((np.arange(W) + .5) / W, hh)
    n = lambda metres, k, long=1.: waves((H, W), 1., seed * 100 + k, (metres * long / py, metres / px)).astype(np.float32)
    f = '/mnt/project-files/cc0/scans-autumn/japanese_zelkova_bark/'
    size = (int(BIG / px), int(BIG / py))
    c = np.asarray(Image.open(f + 'colour.jpg').convert('RGB').resize(size, Image.LANCZOS), np.float32) / 255
    soft = lambda a, m: gaussian_filter(a, (m / py, m / px), mode='wrap')
    l = np.log(c @ np.array([.3, .59, .11], np.float32) + .02)
    red = np.clip((c[..., 0] - c[..., 2]) * 3.2 - .55, 0, 1)   # where flakes came off it is orange: only a little paler here
    l = l - soft(l, .20) - .25 * (red - soft(red, .20))
    src = np.dstack([np.clip(l * 5, -4, 4), np.clip(soft(l, .012) * 7, -4, 4)]).astype(np.float32)
    pw, ph = 200, 130
    good = np.zeros(l.shape, bool)
    good[:-ph, :-pw] = True
    q = _quilt(src, good, W, H, pw, ph, 50, 34, seed)
    fine = np.asarray(Image.fromarray(q[..., 0]).resize((W, H), Image.BICUBIC)) / 5
    big, mid, small = n(.9, 1, 2.), n(.22, 2, 2.), n(.045, 3)
    back = folds(U, Y).astype(np.float32)
    net = np.minimum(np.abs(n(.085, 4, 9.) + .25 * n(.05, 5, 4.)), np.abs(n(.060, 6, 12.) + .25 * small))      # pale lines that meet and part again
    line = step(.34, .10, net) * step(-1.2, .2, n(.5, 7, 2.)) * (.55 + .45 * step(-.6, .6, n(.05, 8, 3.)))
    mix = lambda a, b, t: a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]
    col = np.array([.300, .305, .298])[None, None] * (1 + .12 * big + .09 * mid + .05 * small)[..., None]
    col = mix(col, [.335, .320, .285], .5 * step(0, 1, n(.6, 9, 2.)))
    col = mix(col, np.array([.560, .565, .525]) * (1 + .08 * mid)[..., None], .72 * line * (.35 + .65 * back))
    lich = step(.85, 1.0, .75 * n(.11, 11, 1.2) + .5 * n(.04, 12) + .8 * n(1.3, 13))
    col = mix(col, np.array([.560, .590, .560]) * (1 + .10 * small)[..., None], .55 * lich)
    col *= np.exp(np.clip(fine * .95, -1., .5))[..., None]
    col = mix(col, [.290, .330, .170], .22 * step(5., .5, Y) * step(-.3, .9, n(.8, 14, 3.)))               # algae
    col = mix(col, [.120, .112, .098], .80 * step(.60, .08, back) * step(6.5, 3., Y))                      # no light down in the folds
    col = mix(col, [.200, .165, .120], .50 * step(.42, .0, Y + .14 * big + .08 * mid))
    moss = .5 + .175 * big + .10 * mid + .042 * small + .10 * (.5 - back)
    Image.fromarray((np.clip(np.dstack([col, moss]), 0, 1) * 255 + .5).astype('u1')).save(out + '/hornbeam_bark.png')
    high = (.55 * fine * 3 + .30 * line + .25 * mid + .12 * small) * .0016
    _way(gaussian_filter(high, (.5, .9), mode=('nearest', 'wrap')), px, py).save(out + '/hornbeam_bark_way.png')


def birch(out, wide, seed):
    """A birch's bark: paper white with short dark lines across it, black and torn at its foot, upright black tears above that, fewer and fewer. A cherry's bark has the same lines and tears, only pale on
    dark (Poly Haven sakura_bark, CC0), so that scan is turned into its opposite; the torn plates are the oak's scan. Above 12.3 m it is the red brown skin of twigs.
    A tear is always higher than wide and ragged, or it looks back at you"""
    W, H = 1024, 4096
    BIG = .80
    hh = HIGH - (np.arange(H) + .5) / H * (HIGH - LOW)
    px, py = wide / W, (HIGH - LOW) / H
    Y = np.repeat(hh[:, None], W, 1)
    n = lambda metres, k, long=1.: waves((H, W), 1., seed * 100 + k, (metres * long / py, metres / px)).astype(np.float32)
    f = '/mnt/project-files/cc0/scans-autumn/sakura_bark/'
    size = (int(BIG / px), int(BIG / py))
    c = np.asarray(Image.open(f + 'colour.jpg').convert('RGB').resize(size, Image.LANCZOS), np.float32) / 255
    soft = lambda a, m: gaussian_filter(a, (m / py, m / px), mode='wrap')
    l = np.log(c @ np.array([.3, .59, .11], np.float32) + .02)
    flat = gaussian_filter(l, (.3, .0025 / px), mode='wrap')
    flat = flat - gaussian_filter(l, (.012 / py, .0025 / px), mode='wrap')                                   # only what runs across. An upright tear through a line across it is a plus sign
    flat /= flat.std()
    src = np.dstack([np.clip(flat, -2, 4), np.clip(gaussian_filter(flat, (4, 12)) * 2, -2, 3)]).astype(np.float32)
    src = np.concatenate([src, src[::-1]], 0)
    src = np.concatenate([src, src[:, ::-1]], 1)               # turned over and mirrored, so that no line comes twice side by side
    pw, ph = 130, 40
    good = np.zeros(src.shape[:2], bool)
    good[:-ph, :-pw] = True
    q = _quilt(src, good, W, H, pw, ph, 30, 12, seed)
    fine = np.asarray(Image.fromarray(q[..., 0]).resize((W, H), Image.BICUBIC))
    h, grain = _cracked(W, H, px, py, 1.5, seed, 170, 110, 44, 30)
    big, mid, small = n(.8, 1, 2.), n(.20, 2, 1.5), n(.04, 3)
    old = np.interp(Y, [-1.5, .1, .6, 1.3, 2.6, 5., 9., 14.5], [2.6, 2.2, .9, -.05, -.62, -.95, -1.25, -1.5]).astype(np.float32)
    rough = step(-.16, .22, old + .62 * n(.085, 4, 3.6) + .40 * n(.24, 5, 2.4) - .30 + .16 * np.clip(h, -1.5, 1.5) + .12 * small)
    near = step(-.75, .1, old + .62 * n(.085, 4, 3.6) + .40 * n(.24, 5, 2.4) - .30)
    mix = lambda a, b, t: a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]
    col = np.array([.640, .622, .572])[None, None] * (1 + .045 * big + .04 * mid + .03 * small)[..., None]
    col = mix(col, [.620, .520, .415], .40 * step(.3, 1.3, n(.36, 6, .6)))                                      # where it peeled last it is warm
    col = mix(col, [.470, .470, .445], .35 * step(.4, 1.5, n(.55, 7, 1.6)))
    col = mix(col, [.400, .360, .310], .55 * near * (1 - rough))
    fine = gaussian_filter(fine, (.35, 2.5), mode=('nearest', 'wrap')) * 1.35
    many = (.10 + .90 * step(-.5, 1.0, n(.30, 8, .5))) * (1 - near)                                         # the lines across: here many, there none
    col *= np.exp(-np.clip(fine - .55, 0, 2.6) * .50 * many)[..., None]
    black = np.array([.125, .115, .105]) * (1 + .15 * mid)[..., None]
    black = mix(black, np.array([.290, .275, .250]) * (1 + .1 * small)[..., None], .75 * step(-.1, 1.1, h))
    black *= np.exp(np.clip(grain * 1.2, -1.4, .5))[..., None]
    black = mix(black, [.030, .026, .023], .85 * step(-.35, -1.2, h))
    col = mix(col, black, rough)
    col = mix(col, [.300, .340, .190], .22 * step(4., .4, Y) * step(-.2, 1., n(.7, 14, 3.)) * (1 - rough))      # algae
    twig = step(12.25, 12.5, Y)
    brown = np.array([.165, .105, .075]) * (1 + .12 * mid + .08 * small)[..., None] * np.exp(np.clip(-fine * .12, -.3, .2))[..., None]
    col = mix(col, brown, twig)
    moss = .5 + .175 * big + .10 * mid + .042 * small - .07 * (1 - rough)
    Image.fromarray((np.clip(np.dstack([col, moss]), 0, 1) * 255 + .5).astype('u1')).save(out + '/birch_bark.png')
    high = (rough * (.9 + np.clip(h, -2.2, 1.6)) * .9 - .16 * np.clip(fine, -1, 2) * (1 - rough) + .2 * mid) * .0030
    _way(gaussian_filter(high, (.5, .9), mode=('nearest', 'wrap')), px, py).save(out + '/birch_bark_way.png')


def alder(out, wide, seed):
    """An alder's bark: nearly black, torn into small upright plates no longer than a finger. The same scan as the oak's, half as big.
    Young stems are smooth: higher up the cracks close and it gets greener and lighter"""
    W, H = 1024, 4096
    BIG = 1.15
    hh = HIGH - (np.arange(H) + .5) / H * (HIGH - LOW)
    px, py = wide / W, (HIGH - LOW) / H
    Y = np.repeat(hh[:, None], W, 1)
    n = lambda metres, k, long=1.: waves((H, W), 1., seed * 100 + k, (metres * long / py, metres / px)).astype(np.float32)
    h, fine = _cracked(W, H, px, py, BIG, seed, 150, 96, 40, 26)
    big, mid, small = n(.8, 1, 2.), n(.20, 2, 1.5), n(.04, 3)
    old = step(11., 2., Y + 1.2 * big)
    h = h + .28 * n(.16, 7, 5.)
    crack = step(-.45 - .35 * (1 - old), -1.30 - .6 * (1 - old), h)
    back = step(-.3, .9, h)
    mix = lambda a, b, t: a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]
    col = np.array([.165, .145, .122])[None, None] * (1 + .12 * big + .10 * mid)[..., None]
    col = mix(col, np.array([.300, .282, .250]) * (1 + .12 * mid)[..., None], .88 * back)
    col = mix(col, np.array([.255, .245, .195]) * (1 + .10 * mid)[..., None], .50 * (1 - old))                                  # young skin, greenish grey
    lich = step(.75, .95, .75 * n(.13, 11, 1.3) + .5 * n(.04, 12) + .7 * n(1.1, 13)) * back
    col = mix(col, np.array([.440, .460, .415]) * (1 + .12 * small)[..., None], .50 * lich)
    col *= np.exp(np.clip(fine * 1.3, -1.5, .5))[..., None]
    col = mix(col, [.045, .038, .032], .88 * crack)
    col = mix(col, [.110, .088, .062], .55 * step(.55, .05, Y + .14 * big + .08 * mid) * (1 - crack))                       # wet at its foot
    moss = .5 + .175 * big + .10 * mid + .042 * small + .05 * (back - .5)
    Image.fromarray((np.clip(np.dstack([col, moss]), 0, 1) * 255 + .5).astype('u1')).save(out + '/alder_bark.png')
    high = (np.clip(h, -2.2, 1.6) * (.45 + .55 * old) + .4 * fine) * .0032
    _way(gaussian_filter(high, (.5, .9), mode=('nearest', 'wrap')), px, py).save(out + '/alder_bark_way.png')

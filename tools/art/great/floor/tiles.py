"""The pictures of the forest floor, all out of CC0 scans: fallen leaves piled up one by one as they lie in a real wood,
river gravel, earth, moss, bark. Every tile repeats without a seam and carries its own height in the fourth channel.

    python3 tiles.py            # about half a minute, writes game/assets/great/floor/*.png
"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from PIL import Image
from scipy import ndimage as nd

SCANS = os.environ.get("SCANS", "/mnt/project-files/cc0")
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../../game/assets/great/floor")
SIZE = 1024
WIDE = 1.5                                                   # metres one tile covers
GREY = np.array([.3, .59, .11], np.float32)


def scan(name, what="colour", size=None):
    im = Image.open(f"{SCANS}/{name}/{what}.jpg").convert("L" if what in ("opacity", "ao") else "RGB")
    if size:
        im = im.resize((size, size), Image.LANCZOS)
    return np.asarray(im, np.float32) / 255


def cut(name, least=.004):
    """every leaf of a sheet by itself: colour and opacity, its tip upwards"""
    c, a = scan(name), scan(name, "opacity")
    a = nd.binary_opening(a > .5, iterations=3)
    lab, n = nd.label(a)
    out = []
    for i, s in enumerate(nd.find_objects(lab)):
        m = lab[s] == i + 1
        if m.sum() < least * a.size or min(m.shape) < 30:
            continue
        out.append((c[s] * m[..., None], m.astype(np.float32)))
    return out


def dry(leaf, k, r):
    """a green scan turned into last year's leaf: its own veins and spots, in copper"""
    c, m = leaf
    g = c @ GREY
    mean = (g * m).sum() / m.sum()
    g = np.clip(g / mean, .3, 1.8)
    tone = np.array([(.45, .27, .15), (.52, .34, .20), (.36, .23, .15), (.56, .41, .27), (.30, .20, .14)][k % 5], np.float32)
    return np.clip(tone * (g[..., None] ** 2.3), 0, 1) * m[..., None], m


def worn(leaf, r, slim=.86):
    """a flat scan as it lies on the ground after a winter: narrower, drawn out to a point, bent along its rib, one half folded up against the other"""
    c, m = leaf
    h, w = m.shape
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    t = yy / h
    rib = np.polyval(np.polyfit(yy[:, 0], nd.gaussian_filter1d((m * xx).sum(1) / np.maximum(m.sum(1), 1), 12), 2, w=m.sum(1) + 1), yy[:, 0])[:, None]
    bend = r.normal() * .22
    mid = w / 2 + bend * h * ((t - .5) ** 2 - .08)
    side = (xx > mid).astype(np.float32)
    fold = np.array([1., r.uniform(.42, 1.)])[:: 1 if r.random() < .5 else -1]
    half = fold[0] * (1 - side) + fold[1] * side
    point = np.clip(t / .30, .04, 1) ** .42 * np.clip((1.02 - t) / .22, .05, 1) ** .22      # drawn out at the tip, a little at the stalk
    wave = 1 + .055 * np.sin(t * r.uniform(24, 34) + side * 2.1 + r.uniform(0, 6))
    k = slim * half * point * wave
    at = [yy, rib + (xx - mid) / k]
    c = np.stack([nd.map_coordinates(c[..., i], at, order=1) for i in range(3)], -1)
    m = (nd.map_coordinates(m, at, order=1) > .5).astype(np.float32)
    far = np.abs(xx - mid) / (w * .5 * np.maximum(slim * half, .2))
    light = 1 + (.34 * (side * 2 - 1) * (1 if r.random() < .5 else -1)) * (1.15 - min(fold)) + .16 * (far - .4) * r.choice([-1, 1])      # one half looks to the light, the other away
    return np.clip(c * np.clip(light, .55, 1.5)[..., None], 0, 1) * m[..., None], m


WORN = 4                                                     # so many ways each of the nine beech leaves lies there


def leaves():
    """(colour, opacity, length in metres), all with the stalk down"""
    r = np.random.default_rng(77)
    green = cut("scans/leaves_beech")
    beech = [worn(dry(l, i + j * 2, None), r) for j in range(WORN) for i, l in enumerate(green)]
    oak = cut("scans/leaves_oak-dry")
    long_ = [l for l in cut("scans-autumn/LeafSet011")]
    out = [(c, m, .078) for c, m in beech]
    out += [(np.rot90(c, 1).copy(), np.rot90(m, 1).copy(), .105) for c, m in oak]
    out += [(c, m, .075) for c, m in long_]
    return out


def turned(leaf, angle, px):
    c, m, _ = leaf
    z = px / max(c.shape[:2])
    small = lambda a: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype("uint8")).resize((max(2, int(a.shape[1] * z)), max(2, int(a.shape[0] * z))), Image.LANCZOS).rotate(angle, Image.BICUBIC, expand=True), np.float32) / 255
    return small(c), small(m)


def grained(shape, seed, soft):
    n = np.random.default_rng(seed).standard_normal(shape).astype(np.float32)
    n = nd.gaussian_filter(n, soft, mode="wrap")
    return (n - n.mean()) / n.std()


def lay(col, high, c, m, x, y, up, dark):
    """one thing onto the pile, over the edges of the tile, with the soft shade it throws on what lies under it"""
    h, w = m.shape
    pad = 7
    M = np.pad(m, pad)
    ys = (np.arange(h + 2 * pad) + y) % SIZE
    xs = (np.arange(w + 2 * pad) + x) % SIZE
    at = np.ix_(ys, xs)
    shade = nd.gaussian_filter(np.roll(M, (2, 2), (0, 1)), 2.6)
    col[at] *= (1 - dark * shade * (1 - M))[..., None]
    C = np.pad(c, ((pad, pad), (pad, pad), (0, 0)))
    U = np.pad(up, pad)
    M = (M > .5).astype(np.float32)[..., None]
    col[at] = col[at] * (1 - M) + C * M
    high[at] = high[at] * (1 - M[..., 0]) + U * M[..., 0]


def litter(seed, layers, tone, oak):
    """leaves of last year, the lowest ones dark, flat and half earth already, the last ones dry and curled"""
    r = np.random.default_rng(seed)
    L = leaves()
    soil = scan("scans/ground_forest-floor-dark", size=SIZE)
    col = soil * np.array([.9, .88, .9], np.float32)
    high = .10 + .05 * grained((SIZE, SIZE), seed, 9)
    n = 9 * WORN
    share = np.array([(1 - oak) / n] * n + [oak / 8] * (len(L) - n - 6) + [.02] * 6)
    share = share[:len(L)] / share[:len(L)].sum()
    for k, many in enumerate(layers):
        old = 1 - k / max(1, len(layers) - 1)
        for _ in range(many):
            i = r.choice(len(L), p=share)
            px = L[i][2] * r.uniform(.72, 1.18) * SIZE / WIDE
            c, m = turned(L[i], r.uniform(0, 360), px)
            h, w = m.shape
            yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
            a = r.uniform(0, 2 * np.pi)
            d = ((xx - w / 2) * np.cos(a) + (yy - h / 2) * np.sin(a)) / px
            e = (-(xx - w / 2) * np.sin(a) + (yy - h / 2) * np.cos(a)) / px
            curl = r.uniform(-.5, 1.0) * (1 - .6 * old)
            lean = r.uniform(-.25, .25)
            up = (.16 + .17 * k) + lean * d * .5 + curl * e * e * .8
            light = 1 - .55 * lean - 1.1 * curl * e                       # which way it bends shows even in the shade
            wet = tone[0] * old + tone[1] * (1 - old)
            c = c * (wet * r.uniform(.72, 1.22)) * light[..., None]
            grey = (c @ GREY)[..., None]
            pale = .42 * old + r.uniform(0, .28)
            c = c * (1 - pale) + grey * np.array([1.04, .97, .90], np.float32) * pale
            lay(col, high, c, m, r.integers(SIZE), r.integers(SIZE), up, .62)
    for _ in range(26):                                      # thin twigs and stalks, mostly along one another
        twig(col, high, r, .5 + r.normal() * .5)
    return finish(col, high, .9)


def twig(col, high, r, a):
    n = int(r.uniform(40, 170))
    w = r.uniform(1.0, 2.6)
    size = n + 16
    yy, xx = np.mgrid[0:size, 0:size].astype(np.float32) - size / 2
    u = xx * np.cos(a) + yy * np.sin(a)
    v = -xx * np.sin(a) + yy * np.cos(a) + 3.5 * np.sin(u / n * 4 + r.uniform(0, 6))
    m = ((np.abs(u) < n / 2) & (np.abs(v) < w)).astype(np.float32)
    k = r.uniform(.7, 1.2)
    c = np.array([.27, .21, .16], np.float32) * k * (1 - .35 * v / w)[..., None] * np.ones(3, np.float32)
    lay(col, high, np.clip(c, 0, 1), m, r.integers(SIZE), r.integers(SIZE), np.full_like(m, .8), .6)


def finish(col, high, strong):
    """colour with height, and the normals that belong to it"""
    high = (high - np.percentile(high, 1)) / (np.percentile(high, 99.5) - np.percentile(high, 1))
    high = np.clip(high, 0, 1)
    hollow = nd.gaussian_filter(high, 7, mode="wrap") - high
    col = col * np.clip(1 - .55 * np.clip(hollow, 0, 1), .4, 1)[..., None]
    s = nd.gaussian_filter(high, .8, mode="wrap") * 9 * strong
    gx = (np.roll(s, -1, 1) - np.roll(s, 1, 1)) / 2
    gy = (np.roll(s, -1, 0) - np.roll(s, 1, 0)) / 2
    n = np.stack([-gx, -gy, np.ones_like(gx)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    return np.clip(col, 0, 1), high, n


def stones(seed, sizes, tint, sunk):
    """gravel: flat worn stones of many sizes, big ones first, small ones in the gaps"""
    r = np.random.default_rng(seed)
    col = scan("scans/ground_gravelly-earth-dark", size=SIZE) * .8
    high = .1 + .03 * grained((SIZE, SIZE), seed, 3)
    skins = [scan("scans/stone_dark", size=512), scan("scans/moss_rock-lichen", size=512), scan("scans-rainforest/river_small_rocks", size=512)]
    full = np.zeros((SIZE, SIZE), bool)
    for lo, hi, many in sizes:
        for _ in range(many):
            R = r.uniform(lo, hi) * SIZE / WIDE / 2
            n = int(R * 2.6) + 4
            x, y = r.integers(SIZE, size=2)
            yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) - n / 2
            a = .5 + r.normal() * .5                         # the water has laid them all one way, like tiles
            u = (xx * np.cos(a) + yy * np.sin(a)) / R
            v = (-xx * np.sin(a) + yy * np.cos(a)) / R / r.uniform(.55, .9)
            p = r.uniform(2.0, 2.9)
            t = np.arctan2(v, u)
            wob = 1 + .07 * np.sin(2 * t + r.uniform(0, 6)) + .05 * np.sin(3 * t + r.uniform(0, 6))
            q = (np.abs(u) ** p + np.abs(v) ** p) ** (1 / p) * wob
            m = (q < 1).astype(np.float32)
            at = np.ix_((np.arange(n) + y) % SIZE, (np.arange(n) + x) % SIZE)
            if (full[at] & (m > 0)).sum() > .22 * m.sum():
                continue
            full[at] |= m > 0
            dome = np.sqrt(np.clip(1 - q ** 2.4, 0, 1))
            s = skins[r.integers(3)]
            sy, sx = r.integers(512 - min(n, 511), size=2)
            skin = s[sy:sy + n, sx:sx + n]
            if skin.shape[0] < n or skin.shape[1] < n:
                skin = np.resize(s, (n, n, 3))
            g = (skin @ GREY)[..., None]
            g = g / max(g.mean(), .05)
            c = np.array(tint[r.integers(len(tint))], np.float32) * r.uniform(.75, 1.2) * (.45 + .55 * g)
            c = c * (.55 + .45 * dome + .22 * (-u * .5 - v * .5))[..., None]
            lay(col, high, np.clip(c, 0, 1), m, x - 7, y - 7, sunk + dome * np.sqrt(R / 60) * .8, .7)
    return finish(col, high, 1.2)


def toned(name, mean, much, strong, size=SIZE, seed=1, sat=1.0):
    """a scan, brought to a colour of ours. Its height comes out of its own light and dark"""
    c = scan(name, size=size)
    g = (c @ GREY)[..., None]
    c = g + (c - g) * sat
    m = c.reshape(-1, 3).mean(0)
    c = c * (1 - much) + much * np.array(mean, np.float32) * (g / g.mean()) ** 1.15
    c *= np.array(mean, np.float32) @ GREY / (c.reshape(-1, 3).mean(0) @ GREY)
    h = nd.gaussian_filter(g[..., 0], .8, mode="wrap")
    low = nd.gaussian_filter(h, 40, mode="wrap")
    return finish(c, h - low * .8, strong)


def mosses(seed):
    """moss seen from above: cushions of small stars of leaflets, light tips over a dark ground"""
    r = np.random.default_rng(seed)
    base = scan("scans/moss_ground", size=SIZE)
    g = base @ GREY
    g = (g - nd.gaussian_filter(g, 25, mode="wrap")) / .17
    hump = grained((SIZE, SIZE), seed, 26)
    hump = np.clip(.5 + .3 * hump + .14 * grained((SIZE, SIZE), seed + 1, 9), 0, 1)
    high = hump * .8 + np.clip(.2 * g, -.2, .3)
    t = np.clip(high, 0, 1)[..., None]
    c = np.array([.085, .115, .035], np.float32) * (1 - t) + np.array([.315, .350, .125], np.float32) * t
    dry_ = np.clip(grained((SIZE, SIZE), seed + 2, 40) * .5 - .2, 0, .6)[..., None]
    c = c * (1 - dry_) + (c @ GREY)[..., None] * np.array([1.15, 1.0, .55], np.float32) * dry_
    c = c * np.clip(.85 + .30 * g[..., None], .45, 1.5)
    return finish(c, high, 1.0)


def skin_of(name, src, tone, sat, size=(512, 1024), contrast=1.0):
    """bark and rock for things that stand by themselves"""
    im = Image.open(f"{SCANS}/{src}/colour.jpg").convert("RGB").resize(size, Image.LANCZOS)
    c = np.asarray(im, np.float32) / 255
    g = (c @ GREY)[..., None]
    c = g + (c - g) * sat
    c = np.clip(c.mean((0, 1)) + (c - c.mean((0, 1))) * contrast, 0, 1)
    c *= np.array(tone, np.float32) / c.reshape(-1, 3).mean(0)
    n = Image.open(f"{SCANS}/{src}/normal_gl.jpg").convert("RGB").resize(size, Image.LANCZOS)
    save(name, np.clip(c, 0, 1), np.clip(g[..., 0], 0, 1))
    n.save(f"{OUT}/{name}_n.png")


def save(name, col, high=None):
    a = np.clip(col, 0, 1)
    if high is not None:
        a = np.dstack([a, np.clip(high, 0, 1)])
    Image.fromarray((a * 255 + .5).astype("uint8")).save(f"{OUT}/{name}.png")


def made(name, t):
    col, high, n = t
    save(name, col, high)
    save(name + "_n", n * .5 + .5)


def bark_fine():
    """what bark shows from an arm's length, 0.7 m wide: red for beech (wrinkles round the trunk and crusts of lichen), green for oak, blue where
    lichen sits. Grey in the middle: it only makes what is under it lighter or darker"""
    def part(name, cut_, turn=False):
        im = Image.open(f"{SCANS}/scans/{name}/colour.jpg").convert("RGB")
        im = im.crop((0, 0, im.size[0], im.size[0])).resize((SIZE, SIZE), Image.LANCZOS)
        g = (np.asarray(im, np.float32) / 255) @ GREY
        g = g.T if turn else g
        g = np.log(g + .02)
        g = g - nd.gaussian_filter(g, cut_, mode="wrap")
        return g / g.std()
    crust, folds, rough = part("moss_rock-lichen", 40), part("bark_cedar", 14, True), part("bark_dark-rough", 22)
    sits = np.clip((nd.gaussian_filter(crust, 1.2, mode="wrap") - .55) * 1.6, 0, 1)
    c = np.stack([.5 + .10 * np.clip(crust, -1.3, 1.6) + .08 * np.clip(folds, -2, 2), .5 + .17 * rough, sits], -1)
    save("bark_fine", np.clip(c, 0, 1))


def turf(seed):
    """short grass seen from above: some ten thousand blades laid one over the other, the lowest dark, many of them straw. Base: a scan of a worn meadow"""
    from PIL import ImageDraw
    r = np.random.default_rng(seed)
    base = scan("scans-lands/grass_ground", size=SIZE)
    col = base * np.array([.62, .62, .55], np.float32)
    high = np.zeros((SIZE, SIZE), np.float32)
    thick = np.clip(.5 + .5 * grained((SIZE, SIZE), seed, 60), .05, 1)          # tufts stand in heaps
    T = 2
    for k in range(7):
        up = k / 6
        ink, hi = Image.new("RGB", (SIZE * T, SIZE * T)), Image.new("L", (SIZE * T, SIZE * T))
        d, e = ImageDraw.Draw(ink), ImageDraw.Draw(hi)
        many = 3900
        P = r.uniform(0, SIZE, (many * 3, 2)); P = P[r.random(len(P)) < .32 + .75 * thick[P[:, 1].astype(int), P[:, 0].astype(int)] * (.4 + .6 * up)][:many]
        for x, y in P:
            a = r.uniform(0, 2 * np.pi); l = r.uniform(.04, .11) * SIZE / WIDE; bow = r.normal() * .7; n = 6
            t_ = np.linspace(0, 1, n)
            px = x + np.cumsum(np.cos(a + bow * t_)) * l / n; py = y + np.cumsum(np.sin(a + bow * t_)) * l / n
            straw = r.random() < .30 - .12 * up
            c = np.array((.58, .51, .31) if straw else (.315, .40, .145)) * r.uniform(.72, 1.22) * (.45 + .6 * up)
            c = c * (1 - .0) + np.array([.06, .03, 0]) * r.random()
            w = r.uniform(1.5, 3.2)
            for ox in (-SIZE, 0, SIZE):
                for oy in (-SIZE, 0, SIZE):
                    if not (-90 < x + ox < SIZE + 90 and -90 < y + oy < SIZE + 90):
                        continue
                    for s in range(n - 1):
                        q = [((px[s] + ox) * T, (py[s] + oy) * T), ((px[s + 1] + ox) * T, (py[s + 1] + oy) * T)]
                        f = .72 + .4 * t_[s]
                        b = max(1, int(round(w * T * (1 - .75 * t_[s] ** 2))))
                        d.line(q, tuple(int(v) for v in np.clip(c * f * 255, 1, 255)), b)
                        e.line(q, int(40 + 180 * (.35 + .5 * up + .15 * t_[s])), b)
        ink = np.asarray(ink.resize((SIZE, SIZE), Image.BOX), np.float32) / 255
        hi = np.asarray(hi.resize((SIZE, SIZE), Image.BOX), np.float32) / 255
        m = np.clip(hi / max(hi.max(), .01) * 2.2, 0, 1)
        shade = nd.gaussian_filter(np.roll(m, (2, 2), (0, 1)), 2.2, mode="wrap")
        col = col * (1 - .30 * shade * (1 - m))[..., None]
        full = np.clip(hi[..., None] * 4, 0, 1)
        col = col * (1 - full) + np.clip(ink / np.maximum(full, .05), 0, 1) * full
        high = np.maximum(high * (1 - .25 * m), hi)
    return finish(col, high + .1 * thick, .8)


def flowers():
    """heads seen from above, 4 in a row: yarrow, knapweed, hawkbit, devil's-bit. All round or with five rays and more"""
    S, T = 128, 4
    from PIL import ImageDraw
    im = Image.new("RGBA", (4 * S * T, S * T)); d = ImageDraw.Draw(im)
    r = np.random.default_rng(40)
    Z = S * T
    col = lambda c, k=1.: tuple(int(v) for v in np.clip(np.array(c) * k * 255, 0, 255)) + (255,)
    dot = lambda x, y, s, c: d.ellipse((x - s, y - s, x + s, y + s), fill=c)
    def ray(x, y, a, l, w, c, tip=.9):
        e, q = np.array([np.cos(a), np.sin(a)]), np.array([-np.sin(a), np.cos(a)]); p = np.array([x, y])
        d.polygon([tuple(p + e * l * u + q * w * v) for u, v in ((0, -.35), (.6, -1), (1, -tip), (1.04, 0), (1, tip), (.6, 1), (0, .35))], fill=c)
    for k in range(64):                                      # yarrow: many small heads, each with five white rays
        rad = Z * .43 * np.sqrt((k + .5) / 64); a = k * 2.39996 + r.normal() * .15; x, y = Z / 2 + rad * np.cos(a), Z / 2 + rad * np.sin(a); f = r.uniform(.82, 1.0); s = Z * .052
        for j in range(5):
            b = j * 1.2566 + k
            dot(x + np.cos(b) * s * .62, y + np.sin(b) * s * .62, s * .52, col((.86, .84, .78), f * (1 if j % 2 else .93)))
        dot(x, y, s * .42, col((.66, .60, .40), f))
    for ring, (many, l) in enumerate(((34, .47), (30, .38), (26, .28), (18, .17))):      # knapweed
        for j in range(many):
            a = j / many * 6.2832 + r.normal() * .06; L = Z * l * r.uniform(.86, 1.05)
            ray(Z * 1.5, Z / 2, a, L, Z * .016, col((.50, .20, .45), [.92, 1.12, .9, .72][ring] * r.uniform(.8, 1.2)), .5)
    for ring, (many, l) in enumerate(((21, .47), (17, .36), (12, .23))):                 # hawkbit
        for j in range(many):
            a = (j + ring * .4) / many * 6.2832 + r.normal() * .04
            ray(Z * 2.5, Z / 2, a, Z * l * r.uniform(.92, 1.03), Z * .034, col((.84, .64, .10), [1.0, .92, .80][ring] * r.uniform(.9, 1.08)), .9)
    for k in range(70):                                      # devil's-bit: a cushion of small lilac bells
        rad = Z * .43 * np.sqrt((k + .5) / 70); a = k * 2.39996; f = r.uniform(.75, 1.15)
        x, y = Z * 3.5 + rad * np.cos(a), Z / 2 + rad * np.sin(a); dot(x, y, Z * .042, col((.40, .33, .62), f)); dot(x - Z * .008, y - Z * .008, Z * .018, col((.58, .50, .76), f))
    a = np.asarray(im.resize((4 * S, S), Image.LANCZOS), np.float32) / 255
    a = a.copy(); a[..., :3] /= np.maximum(a[..., 3:], .2); a = a.clip(0, 1)
    bleed(a)
    save("flower", a[..., :3], a[..., 3])


def job(k):
    if k == 10:
        made("ground_7", turf(21))                                                                                    # closed turf under an open sky
    elif k == 11:
        flowers()
    elif k == 8:
        bark_fine()
    elif k == 9:
        made("ground_6", toned("scans/ground_earth-stony", (.285, .240, .185), .40, 1.0))                             # a road: packed dry earth with small stones pressed in
    elif k == 0:
        made("ground_0", toned("scans/ground_forest-floor-dark", (.150, .112, .080), .45, .8))                       # earth under the leaves
    elif k == 1:
        made("ground_1", litter(5, [900, 620, 300], (.62, .98), .16))                                                 # dry leaves, mostly beech
    elif k == 2:
        made("ground_2", litter(11, [900, 700, 120], (.40, .62), .34))                                                # wet old ones in the hollows
    elif k == 3:
        made("ground_3", mosses(3))
    elif k == 4:
        made("ground_4", stones(8, [(.11, .17, 14), (.06, .10, 90), (.03, .055, 420), (.012, .028, 2600)], [(.34, .32, .29), (.27, .27, .27), (.40, .36, .29), (.30, .25, .21), (.43, .42, .39)], .25))
    elif k == 5:
        made("ground_5", toned("scans/ground_mud-trodden", (.215, .170, .125), .5, 1.0))                              # bare bank, trodden earth
    elif k == 6:
        sheet()
    elif k == 7:
        skin_of("beech", "scans/bark_dark-smooth", (.34, .34, .31), .25, contrast=.75)
        skin_of("oak", "scans/bark_dark-rough", (.27, .23, .18), .55)
        skin_of("dead", "scans/bark_dead-trunk", (.27, .22, .155), .55)
        skin_of("rock", "scans/moss_rock-lichen", (.31, .31, .285), .45, (1024, 1024))


def sheet():
    """the single leaves that lie on top, 4 x 4 on one picture: eight beech, six oak, two others. Green ivy has its own"""
    L = leaves()
    pick = [L[i + 9 * (i % WORN)] for i in range(8)] + L[9 * WORN:9 * WORN + 6] + L[-6:-4]
    S = 256
    im = np.zeros((4 * S, 4 * S, 4), np.float32)
    for i, (c, m, _) in enumerate(pick):
        a = Image.fromarray((np.dstack([c, m]) * 255).clip(0, 255).astype("uint8"))
        k = (S - 12) / max(a.size)
        a = a.resize((int(a.size[0] * k), int(a.size[1] * k)), Image.LANCZOS)
        y, x = i // 4 * S, i % 4 * S
        at = (y + (S - a.size[1]) // 2, x + (S - a.size[0]) // 2)
        im[at[0]:at[0] + a.size[1], at[1]:at[1] + a.size[0]] = np.asarray(a, np.float32) / 255
    bleed(im)
    save("leaf", im[..., :3], im[..., 3])
    ivy = cut("scans/leaves_ivy")[:6]
    im = np.zeros((2 * S, 3 * S, 4), np.float32)
    for i, (c, m) in enumerate(ivy):
        g = (c @ GREY)[..., None]
        c = np.clip(np.array([.15, .22, .085], np.float32) * (g / (g.sum() / m.sum())) ** .9, 0, 1)
        a = Image.fromarray((np.dstack([c, m]) * 255).clip(0, 255).astype("uint8"))
        k = (S - 12) / max(a.size)
        a = a.resize((int(a.size[0] * k), int(a.size[1] * k)), Image.LANCZOS)
        y, x = i // 3 * S, i % 3 * S
        at = (y + (S - a.size[1]) // 2, x + (S - a.size[0]) // 2)
        im[at[0]:at[0] + a.size[1], at[1]:at[1] + a.size[0]] = np.asarray(a, np.float32) / 255
    bleed(im)
    save("ivy", im[..., :3], im[..., 3])


def bleed(im):
    """the colour runs on under the cut-out, or the rims turn black far away"""
    m = im[..., 3] > .6
    i = nd.distance_transform_edt(~m, return_distances=False, return_indices=True)
    im[..., :3] = im[..., :3][tuple(i)]


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as p:
        list(p.map(job, [int(k) for k in sys.argv[1:]] or [1, 2, 4, 3, 6, 7, 0, 5, 8, 9, 10, 11]))

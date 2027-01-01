"""What grows in the village: one picture (game/assets/village/plants.png, on its left half the camp's own leaves) and the cards that show it.
Every leaf and every petal is cut out of a CC0 photo scan of a leaf.     python plants.py SCANS_DIR OUT.png [LOOK.png]"""
import os
import sys

import numpy as np
from PIL import Image

import plan as at
from kit import Shape, step, unit

W, H = 1024, 512
box = lambda x, y, w, h: (512 + x, y, 512 + x + w, y + h)      # left, top, right, bottom in dots
IVY, ROSE = box(0, 0, 192, 192), box(192, 0, 192, 192)
HOLLY = [box(384 + 42 * k, 0, 42, 192) for k in range(3)]
CABBAGE, PUMPKIN = box(0, 192, 96, 96), box(96, 192, 160, 96)
LAVENDER, DAISY = box(256, 192, 128, 96), box(384, 192, 128, 96)
CARROT, WEED = box(0, 288, 128, 96), box(128, 288, 160, 128)
BUNCH, POPPY = box(288, 288, 64, 128), box(352, 288, 160, 96)
LEEK, FLAT = box(0, 384, 128, 128), box(128, 416, 160, 96)
SPRIG, SHOOT, ROSY = box(288, 416, 88, 96), box(376, 416, 44, 96), box(420, 416, 92, 96)      # a handful of ivy, the end of a shoot, a handful of rose
OAK, FERN = [(0, 0, 256, 256), (256, 0, 512, 256)], [(0, 256, 320, 306), (0, 306, 320, 356)]      # the camp's, see ../place/leaves.py
BUSH = (0, 356, 256, 512)


# ------------------------------------------------------------ the picture
def sheet(src, path):
    from leaves import cut, lay, no_stem, tone, twig
    g = np.random.default_rng(12)
    ivy, beech, oak, maple = (cut(src, n, least=.006) for n in ('leaves_ivy', 'leaves_beech', 'leaves_oak-green', 'leaves_maple-autumn'))
    fern = sorted(cut(src, 'plant_fern', least=.02), key=lambda m: -m.height)
    lively = sorted((no_stem(m) for m in maple), key=lambda m: (np.asarray(m, float)[..., 0] - np.asarray(m, float)[..., 1])[np.asarray(m)[..., 3] > 0].mean())
    petal = [no_stem(m) for m in beech[:6]]
    out = Image.new('RGBA', (W, H))
    out.paste(Image.open(os.path.join(at.HERE, '../../../game/assets/place/leaves.png')).convert('RGBA'), (0, 0))
    K = 4
    of = lambda l: l[int(g.integers(len(l)))]

    def canvas(b):
        return Image.new('RGBA', ((b[2] - b[0]) * K, (b[3] - b[1]) * K))

    def put(im, b):
        w, h = b[2] - b[0], b[3] - b[1]
        a = np.asarray(im, float)
        q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(h, K, w, K, 4).mean((1, 3))
        hard = q[..., 3] > 100
        hard[0], hard[:, 0], hard[:, -1] = False, False, False
        rgb = np.clip(np.where(hard[..., None], q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0), 0, 255)
        out.paste(Image.fromarray(np.dstack([rgb, hard * 255]).astype(np.uint8), 'RGBA'), b[:2])

    def leaf(kind, y=0.):
        """y: how much it has turned to autumn"""
        if kind == 'ivy':
            return tone(of(ivy), .80, .42 + .26 * g.random(), (.92 + .2 * y, 1., .72))
        if kind == 'beech':
            return tone(of(petal), .60, .44 + .26 * g.random(), (.92 + .5 * y, .98, .74))
        if kind == 'maple':
            return tone(lively[int(g.random() * 2.4)], .62, .40 + .26 * g.random(), (.86 + .2 * y, 1., .72))
        return tone(of(oak), .60, .44 + .24 * g.random(), (.92 + .3 * y, .98, .74))

    def bloom(im, q, r, colour, heart=(196, 150, 60), many=5):
        """a flower: petals round a heart, each petal a small leaf in another colour"""
        a0 = g.random() * 6.28
        for k in range(many):
            m = tone(of(petal), .0, 1., (1, 1, 1))
            a = np.asarray(m, float)
            grey = a[..., :3].mean(-1, keepdims=True) / 118.
            a[..., :3] = np.clip(np.array(colour) * grey * (.86 + .28 * g.random()), 0, 255)
            lay(im, Image.fromarray(a.astype(np.uint8), 'RGBA'), q, a0 + k * 6.283 / many, r)
        from PIL import ImageDraw
        d, s = ImageDraw.Draw(im), r * .28
        d.ellipse([q[0] - s, q[1] - s, q[0] + s, q[1] + s], fill=heart + (255,))

    RED, PINK, MAUVE, CREAM, YELLOW, LILA = (128, 46, 36), (150, 96, 90), (106, 70, 104), (170, 160, 134), (170, 128, 54), (90, 80, 124)

    # two things that climb: they hang from the top and thin out below and at the sides
    for b, kinds in ((IVY, ('ivy',)), (ROSE, ('beech', 'beech', 'oak'))):
        im = canvas(b)
        w, h = im.size
        stems = []
        for i in range(7):
            x = w * (.12 + .76 * (i + .3 * g.random()) / 6.5)
            long = h * (.62 + .36 * g.random()) * (1 - .30 * abs(i - 3) / 3)
            t = np.linspace(0, 1, 12)
            stems.append(np.stack([x + w * .05 * np.sin(t * 5 + i) + (x - w / 2) * .10 * t, long * t + 3], 1))
        for s in stems:
            twig(im, s[::-1], 9, (50, 40, 30))
        spots = [(s[j] + g.normal(size=2) * 9, i, j) for i, s in enumerate(stems) for j in range(12) for _ in range(5 if j < 9 else 3)]
        g.shuffle(spots)
        for q, i, j in spots:
            lay(im, leaf(of(kinds), .4 * g.random() ** 2), q, -np.pi / 2 + g.normal() * .75, h * (.105 + .045 * g.random()) * (1 - .022 * j))
        if b is ROSE:
            for q, i, j in spots[::13]:
                bloom(im, q + g.normal(size=2) * 14, h * .052, CREAM if g.random() < .7 else PINK)
        put(im, b)
    # tall stalks with a flower at every leaf
    for b, colour in zip(HOLLY, (RED, CREAM, MAUVE)):
        im = canvas(b)
        w, h = im.size
        t = np.linspace(0, 1, 14)
        s = np.stack([w * (.5 + .06 * np.sin(t * 4)), h - 2 - (h * .95) * t], 1)
        twig(im, s, 9, (62, 70, 34))
        for j in range(1, 8):
            for sd in (-1, 1):
                lay(im, leaf('maple'), s[j], np.pi / 2 - sd * (1.15 - .05 * j), w * (.62 - .055 * j))
        for j in np.arange(4, 13.6, .62):
            q = np.array([np.interp(j, range(14), s[:, k]) for k in (0, 1)])
            r = w * (.26 - .014 * j)
            bloom(im, q + [(-1) ** int(j / .62) * w * .16, 0], r, colour, (90, 76, 40))
        put(im, b)
    im = canvas(CABBAGE)                                             # one leaf of it, stem below: broad, bluish, with pale veins
    w, h = im.size
    for a, q, long, dim in ((np.pi / 2 + .5, (.40, .97), .72, .80), (np.pi / 2 - .5, (.60, .97), .72, .86), (np.pi / 2, (.5, .99), .93, 1.)):
        m = tone(ivy[2], .42, .86 * dim, (.80, 1.04, .84))
        m = m.resize((int(m.width * 1.05), m.height))
        lay(im, m, (q[0] * w, q[1] * h), a, long * h)
    put(im, CABBAGE)

    def clump(b, many, how, spread=.42, rise=(.5, .95), fan=.9, colour=(66, 74, 36), wide=5):
        """stalks that rise from the middle of the lower edge and fan out. how(im, line, k): what is on each"""
        im = canvas(b)
        w, h = im.size
        lines = []
        for k in range(many):
            u = (k + .5 + .5 * g.normal() * .6) / many * 2 - 1
            long = h * (rise[0] + (rise[1] - rise[0]) * g.random()) * (1 - .25 * abs(u))
            t = np.linspace(0, 1, 8)
            a = np.pi / 2 - u * fan
            lines.append(np.stack([w * (.5 + u * spread * .55) + np.cos(a) * long * t + u * w * .05 * t ** 2, h - 2 - np.sin(a) * long * t + h * .10 * abs(u) * t ** 2], 1))
        g.shuffle(lines)
        for l in lines:
            if wide:
                twig(im, l, wide, colour)
        for k, l in enumerate(lines):
            how(im, l, k)
        put(im, b)

    ang = lambda l, j: np.arctan2(-(l[j] - l[j - 1])[1], (l[j] - l[j - 1])[0])

    def leafy(kind, size, from_=1, to_=7, y=0.):
        def how(im, l, k):
            for j in range(from_, to_):
                for sd in (-1, 1):
                    if g.random() < .86:
                        lay(im, leaf(kind, y * g.random()), l[j], ang(l, j) + sd * (.95 + .2 * g.normal()), im.height * size * (1.15 - .07 * j) * (.8 + .4 * g.random()))
        return how

    def pump(im, l, k):
        lay(im, leaf('maple', .3 * g.random()), l[-1], np.pi / 2 + g.normal() * .7, im.height * (.38 + .14 * g.random()))
    clump(PUMPKIN, 17, pump, .85, (.28, .70), .8, wide=6)

    def lav(im, l, k):
        for j in np.linspace(4.2, 7, 7):
            q = np.array([np.interp(j, range(8), l[:, i]) for i in (0, 1)])
            for sd in (-1, 1):
                m = np.asarray(tone(of(petal), 0, 1., (1, 1, 1)), float)
                m[..., :3] = np.clip(np.array(LILA) * m[..., :3].mean(-1, keepdims=True) / 118. * (.8 + .4 * g.random()), 0, 255)
                lay(im, Image.fromarray(m.astype(np.uint8), 'RGBA'), q, np.pi / 2 + sd * .8, im.height * .085)
    clump(LAVENDER, 22, lav, .55, (.55, .95), .62, (92, 104, 74), 4)

    def flowers(colours, r, low):
        def how(im, l, k):
            for j in (1, 2, 3, 4):
                lay(im, leaf(low), l[j], ang(l, j) + (-1) ** (j + k) * .9, im.height * .20)
            bloom(im, l[-1], im.height * r * (.8 + .4 * g.random()), of(colours), of([(186, 140, 50), (70, 56, 40)]), 7)
        return how
    clump(DAISY, 17, flowers((CREAM, CREAM, YELLOW), .085, 'beech'), .9, (.45, .92), .5)
    clump(POPPY, 15, flowers((RED, RED, PINK, LILA), .10, 'oak'), .9, (.45, .92), .5)

    def ferny(im, l, k):
        m = tone(fern[k % 4], .8, .92 + .3 * g.random(), (.84, 1.02, .60))
        lay(im, m.resize((int(m.width * 1.5), m.height)), l[0], ang(l, 3), np.hypot(*(l[-1] - l[0])) * 1.05)
    clump(CARROT, 13, ferny, .6, (.55, .95), .8, wide=0)
    clump(WEED, 12, leafy('beech', .16, 1, 8, .5), .75, (.45, .96), .45)
    clump(FLAT, 15, leafy('oak', .20, 1, 6, .4), .9, (.30, .85), .9)

    im = canvas(BUNCH)                                               # herbs tied together, hung up by their stalks
    w, h = im.size
    for k in range(9):
        u = (k - 4) / 4
        t = np.linspace(0, 1, 8)
        l = np.stack([w * .5 + u * w * .30 * t ** .8, 6 + h * (.80 + .12 * g.random()) * t], 1)
        twig(im, l[::-1], 5, (84, 76, 46))
        for j in range(3, 8):
            for sd in (-1, 1):
                lay(im, leaf('beech', .5), l[j], -np.pi / 2 + u * .4 + sd * .7, h * .12)
    put(im, BUNCH)
    im = canvas(LEEK)                                                # long blades that stand up and fold over
    w, h = im.size
    for k in range(11):
        u = (k - 5) / 5 + .1 * g.normal()
        m = tone(ivy[1] if k % 2 else ivy[5], .35, .62 + .2 * g.random(), (.78, 1.04, .84))
        m = m.crop((int(m.width * .36), 0, int(m.width * .64), m.height)).resize((m.width // 7, m.height))
        lay(im, m, (w * (.5 + .10 * u), h - 2), np.pi / 2 - u * .75, h * (.92 - .28 * abs(u)))
    put(im, LEEK)
    # what climbers are put together from. Their leaves are as big as real ones, and no edge is straight
    for b, kind in ((SPRIG, 'ivy'), (ROSY, 'beech')):
        im = canvas(b)
        w, h = im.size
        for k in range(3):                                           # stems, from below in the middle
            a = np.pi / 2 + (k - 1) * .24
            t = np.linspace(0, 1, 6)[:, None]
            twig(im, np.array([w / 2, h - 4]) + np.array([np.cos(a), -np.sin(a)]) * h * .70 * t, 5, (58, 46, 33))
        spots = sorted(((r, a) for r, a in zip(g.random(64) ** .62, g.random(64) * 6.283)), key=lambda q: -q[0])
        for r, a in spots:                                           # from the rim inwards, each leaf points away from the stem's end
            q = np.array([w * (.5 + .36 * r * np.cos(a)), h * (.53 + .37 * r * np.sin(a))])
            up = np.arctan2(h * .92 - q[1], q[0] - w / 2)
            lay(im, leaf(kind, .35 * g.random() ** 2), q, up + g.normal() * .55, h * (.165 + .07 * g.random()) * (1.05 - .25 * r))
        if kind == 'beech':
            for x, y, r in ((.36, .36, .085), (.64, .60, .075)):
                bloom(im, (w * x, h * y), h * r, CREAM if y < .5 else PINK, many=8)
        put(im, b)
    im = canvas(SHOOT)
    w, h = im.size
    t = np.linspace(0, 1, 16)
    q = np.stack([w * (.5 + .10 * np.sin(t * 5)), h * (.98 - .90 * t)], 1)
    twig(im, q, 7, (62, 54, 34))
    for j in range(1, 15):
        sd = 1 if j % 2 else -1
        lay(im, leaf('ivy', .3 * g.random()), q[j], np.pi / 2 - sd * (1.05 - .03 * j), h * (.185 - .0075 * j))
    put(im, SHOOT)
    # the colour goes on under the holes, so that no dark or light rim shows from far away
    from scipy import ndimage
    a = np.asarray(out).copy()
    i = ndimage.distance_transform_edt(~(a[..., 3] > 0), return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][tuple(i)]
    Image.fromarray(a, 'RGBA').save(path, optimize=True)


# ------------------------------------------------------------ cards
def uv(b, u, v, pad=.5):
    x0, y0, x1, y1 = b
    return np.stack([(x0 + pad + (x1 - x0 - 2 * pad) * np.asarray(u, float)) / W, (y0 + pad + (y1 - y0 - 2 * pad) * np.asarray(v, float)) / H], -1)


def card(s, b, foot, side, up, dark=.45, light=1., sway=1., n=1):
    """b from foot - side to foot + side, and up from there. Darker at its foot. n: bent in so many pieces, `up` is then a list of places above the foot"""
    foot, side = np.asarray(foot, float), np.asarray(side, float)
    ups = [np.zeros(3), np.asarray(up, float)] if np.ndim(up) == 1 else [np.asarray(u, float) for u in up]
    k = np.linspace(0, 1, len(ups))
    v = np.concatenate([[foot - side + u, foot + side + u] for u in ups])
    m = np.concatenate([uv(b, [0, 1], [1 - t, 1 - t]) for t in k])
    c = np.concatenate([np.tile([dark + (light - dark) * t, t * sway, 0, 0], (2, 1)) for t in k])
    t = np.concatenate([[[2 * i, 2 * i + 1, 2 * i + 3], [2 * i, 2 * i + 3, 2 * i + 2]] for i in range(len(ups) - 1)])
    s.mesh(v, t, m, c)


def clump(s, b, m, wide, high, turn=0., cards=2, seed=0, dark=.40, light=1., sway=1.):
    """a plant that stands: two or three cards side by side that open a little like a book. They never run through each other: seen from above that would be a cross"""
    g = np.random.default_rng(seed)
    m = np.asarray(m, float)
    for k in range(cards):
        e = 2 * k / (cards - 1) - 1 if cards > 1 else 0.            # -1 to 1
        a = turn + .30 * e + g.normal() * .04
        d, o = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(turn), 0, np.cos(turn)])
        h = high * (.86 + .28 * g.random())
        f = m - o * wide * (.21 if cards < 3 else .26) * e - [0, .03, 0]
        card(s, b, f, d * wide / 2 * (.9 + .2 * g.random()), -o * wide * .16 * e + [0, h, 0], dark, light * (.88 + .2 * g.random()), sway)


def climber(s, b, at_, out, wide, high, seed=0, hug=.03):
    """something that climbs a wall: stems from the foot of the wall that fan out, hands of leaves along them that lift from the wall, and at the ends shoots that try the next stones.
    b: IVY or ROSE. at_(t, y): the place on the wall, t from -1 to 1 over its width, y in metres down from its upper edge. out: away from the wall"""
    g = np.random.default_rng(seed)
    out = unit(np.asarray(out, float))
    n = max(5, int(round(wide / .21)))
    foot = g.uniform(-.35, .35)
    spots = []
    for k in range(n):
        e = 2 * (k + .5) / n - 1 + g.normal() * .06                 # where it wants to go
        top = high * (.02 + .30 * abs(e) ** 1.5 + .38 * g.random() ** 1.6)
        m = max(3, int(np.hypot(high - top, (e - foot * .5) * wide / 2 * 1.15) / .17))
        r = np.linspace(0, 1, m)
        t = foot * .5 + (e - foot * .5) * r ** .75 + np.cumsum(g.normal(size=m)) * .030
        y = high - (high - top) * r
        for i in range(m):
            spots.append((t[i], y[i], i == m - 1, r[i]))
    place = lambda t, y: np.asarray(at_(t, y), float)
    for t, y, last, r in spots:
        if not last and g.random() < .10:                            # a gap where one sees the wall
            continue
        m = place(t + g.normal() * .10 / wide, y + g.normal() * .05)
        right, up = place(t + .02, y) - place(t - .02, y), place(t, y - .05) - place(t, y + .05)
        right, up = unit(right), unit(up)
        a = g.normal() * .55 + .45 * (t - foot) * r
        d, q = up * np.cos(a) + right * np.sin(a), right * np.cos(a) - up * np.sin(a)
        end = b is IVY and (last or g.random() < .10)
        what = SHOOT if end else SPRIG if b is IVY else ROSY
        h = g.uniform(.34, .46) * (1.05 if end else 1.)
        w = h * (what[2] - what[0]) / (what[3] - what[1])
        lift = g.uniform(.015, .085) if not end else .02
        near = m + out * (hug + lift)
        lean = out * h * (g.uniform(.02, .22) if not end else .06) + q * h * g.normal() * .05
        light = (.40 + 4.2 * lift) * g.uniform(.84, 1.10) * (.92 if b is IVY else 1.05)            # what lies behind is darker
        card(s, what, near - d * h * .5, q * w / 2, d * h + lean, light * .80, light, .30 * g.random())


def cabbage(p, m, r, seed):
    """a head and its leaves round it"""
    from kit import stone
    g = np.random.default_rng(seed)
    m = np.asarray(m, float)
    stone(p['moss:cabbage'], m, np.array([1.1, 1.0, 1.1]) * r, seed, 1., None, .12, 9)
    n = 5
    for k in range(n):
        a = 6.283 * (k + .4 * g.random()) / n
        o = np.array([np.cos(a), 0, np.sin(a)])
        side = np.array([-o[2], 0, o[0]]) * r * .92
        card(p['@'], CABBAGE, m + o * r * .32, side, [[0, 0, 0], o * r * .62 + [0, r * .46, 0], o * r * 1.42 + [0, r * (.52 + .3 * g.random()), 0]], .5, 1., .25)


def moved(b):
    """the camp's own cards have their numbers for a picture half as wide"""
    s = Shape()
    s.v, s.u, s.c = b.v, [u * [.5, 1.] for u in b.u], [c * [1, 1, 1, 0] for c in b.c]
    return s


if __name__ == '__main__':
    src, out = sys.argv[1:3]
    sheet(src, out)
    if len(sys.argv) > 3:
        a = Image.open(out)
        b = Image.new('RGB', a.size, (88, 92, 120))
        b.paste(a, mask=a.getchannel('A'))
        b.crop((512, 0, 1024, 512)).resize((1536, 1536), 0).save(sys.argv[3])

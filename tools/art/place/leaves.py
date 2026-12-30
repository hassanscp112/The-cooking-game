"""Everything with leaves: oak boughs, ferns, low bushes and what has fallen. All cut out of CC0 photo scans.
sheet() paints one picture with all of them, the rest hangs cards with that picture into the trees and onto the ground."""
import os

import numpy as np
from PIL import Image
from scipy import ndimage

import layout as at
from kit import Shape, step, unit

SIZE = 512
# where each thing lies on the sheet: left, top, right, bottom in dots
OAK = [(0, 0, 256, 256), (256, 0, 512, 256)]
FERN = [(0, 256, 320, 306), (0, 306, 320, 356)]
BUSH = (0, 356, 256, 512)
FALLEN = [(320 + 64 * (k % 3), 256 + 64 * (k // 3), 384 + 64 * (k % 3), 320 + 64 * (k // 3)) for k in range(6)] + [(256 + 64 * k, 384, 320 + 64 * k, 448) for k in range(4)] + [(256 + 64 * k, 448, 320 + 64 * k, 512) for k in range(4)]


# ------------------------------------------------------------ the picture
def cut(src, folder, turn=0, least=.004, box=None):
    """single leaves out of a scan, stem down, as RGBA pictures"""
    get = lambda n, m: Image.open(os.path.join(src, folder, n)).convert(m)
    c, a, n = get('colour.jpg', 'RGB'), get('opacity.jpg', 'L'), None
    p = os.path.join(src, folder, 'normal_gl.jpg')
    if os.path.exists(p):                                            # the relief of the veins, pressed into the colour
        n = np.asarray(get('normal_gl.jpg', 'RGB').resize(c.size), float) / 127.5 - 1
        k = np.clip(.62 + .55 * (n @ [-.45, .5, .72]), .4, 1.3)[..., None]
        c = Image.fromarray(np.clip(np.asarray(c, float) * k, 0, 255).astype(np.uint8))
    on = np.asarray(a.resize(c.size)) > 110
    lab, k = ndimage.label(on)
    out = []
    for i, s in enumerate(ndimage.find_objects(lab)):
        m = lab[s] == i + 1
        if m.sum() < least * on.size:
            continue
        rgba = np.dstack([np.asarray(c)[s], m * 255]).astype(np.uint8)
        out.append(Image.fromarray(rgba, 'RGBA').rotate(turn, expand=True))
    return out


def no_stem(im):
    """without the thin stem, which is less than a dot wide"""
    a = np.asarray(im).copy()
    k = max(5, im.width // 14)
    fat = ndimage.binary_opening(a[..., 3] > 110, np.ones((k, k)))
    a[..., 3] = 255 * (ndimage.binary_dilation(fat, iterations=k) & (a[..., 3] > 110))
    im = Image.fromarray(a, 'RGBA')
    return im.crop(im.getchannel('A').getbbox())


def tone(im, sat, bright, tint):
    a = np.asarray(im, float)
    g = (a[..., :3] @ [.3, .59, .11])[..., None]
    a[..., :3] = np.clip((g + (a[..., :3] - g) * sat) * bright * np.array(tint), 0, 255)
    return Image.fromarray(a.astype(np.uint8), 'RGBA')


def lay(on, leaf, foot, angle, long, dim=1.):
    """puts a leaf with the end of its stem at `foot`, pointing along `angle` (0 = right, turning up), with a dark rim below it"""
    s = long / leaf.height
    m = leaf.resize((max(2, int(leaf.width * s)), max(2, int(long))), Image.LANCZOS)
    big = Image.new('RGBA', (int(long * 2.4),) * 2)
    big.alpha_composite(m, (big.width // 2 - m.width // 2, big.height // 2 - m.height))
    big = big.rotate(np.degrees(angle) - 90, Image.BICUBIC)
    if dim != 1:
        big = tone(big, 1, dim, (1, 1, 1))
    x, y = int(foot[0] - big.width / 2), int(foot[1] - big.height / 2)
    x0, y0, x1, y1 = max(x, 0), max(y, 0), min(x + big.width, on.width), min(y + big.height, on.height)
    if x1 <= x0 or y1 <= y0:
        return
    top = np.asarray(big.crop((x0 - x, y0 - y, x1 - x, y1 - y)), float)
    a = top[..., 3] / 255
    near = ndimage.gaussian_filter(np.roll(a, (5, 2), (0, 1)), 5)       # its shadow falls only on leaves that are already there
    b = np.asarray(on.crop((x0, y0, x1, y1)), float).copy()
    b[..., :3] *= (1 - .62 * near * (1 - a))[..., None]
    b = Image.fromarray(b.astype(np.uint8), 'RGBA')
    b.alpha_composite(Image.fromarray(top.astype(np.uint8), 'RGBA'))
    on.paste(b, (x0, y0))


def twig(on, pts, wide, colour=(58, 42, 30)):
    from PIL import ImageDraw
    d = ImageDraw.Draw(on)
    for k in range(len(pts) - 1):
        d.line([tuple(pts[k]), tuple(pts[k + 1])], fill=colour + (255,), width=max(2, int(wide * (1 - .8 * k / len(pts)))))


def sheet(src, path):
    g = np.random.default_rng(4)
    green, dry = cut(src, 'leaves_oak-green'), cut(src, 'leaves_oak-dry', -90)
    maple, fallen = cut(src, 'leaves_maple-autumn', least=.006), cut(src, 'leaves_maple-fallen', 90, .006)
    fern = sorted(cut(src, 'plant_fern', least=.02), key=lambda m: -m.height)
    out = Image.new('RGBA', (SIZE, SIZE))
    K = 3                                                            # painted three times as large, then made small

    def put(im, box):
        w, h = box[2] - box[0], box[3] - box[1]
        a = np.asarray(im, float)
        q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(h, im.height // h, w, im.width // w, 4)
        a = q.mean((1, 3))
        hard = a[..., 3] > 96
        rgb = np.clip(np.where(hard[..., None], a[..., :3] / np.maximum(a[..., 3:], 1) * 255, 0), 0, 255)
        out.paste(Image.fromarray(np.dstack([rgb, hard * 255]).astype(np.uint8), 'RGBA'), box[:2])

    for which, box in enumerate(OAK):
        W = (box[2] - box[0]) * K
        im = Image.new('RGBA', (W, W))
        spine = np.array([[u * .80 * W, W * (.5 + .05 * np.sin(u * 5 + which * 2))] for u in np.linspace(0, 1, 9)])
        arms = []
        for i in range(2, 8):                                        # side twigs, by turns up and down
            s = 1 if i % 2 else -1
            a = s * (.75 + .25 * g.random())
            n = (.33 - .022 * i) * W * (.85 + .3 * g.random())
            arms.append((spine[i], a, n))
        ends = []
        for p, a, n in arms:
            q = p + np.array([np.cos(a), -np.sin(a)]) * n
            twig(im, [p, (p + q) / 2 + [4, 0], q], 9)
            ends.append((q, a, .95)), ends.append(((p + q) / 2, a + .4 * np.sign(a), .7))
        twig(im, spine, 16)
        ends.append((spine[-1], 0., 1.1)), ends.append((spine[5], .5, .8)), ends.append((spine[3], -.5, .75))
        todo = [(e, k) for e in ends for k in range(4)]
        g.shuffle(todo)
        for (q, a, big), k in sorted(todo, key=lambda t: t[0][2]):       # oak leaves sit in bunches at the ends of the twigs
            turn = a + (-1.25, .95, -.45, .3)[int(k)] + g.normal() * .16
            old = g.random()
            if old < (.10, .42)[which]:
                leaf = tone(dry[g.integers(len(dry))], .95, .55 + .22 * g.random(), (1.06, .86, .55))
            else:
                y = g.random() * (.6 + .4 * which)                   # some have begun to turn
                leaf = tone(green[g.integers(len(green))], .62 + .2 * y, .34 + .22 * g.random() + .10 * y, (.88 + .34 * y, .98, .74 - .16 * y))
            lay(im, leaf, q, turn, W * (.145 + .055 * g.random()) * (.85 + .25 * big))
        put(im, box)
    for k, box in enumerate(FERN):
        m = tone(fern[k * 2], .72, 1.02 + .1 * k, (1.10, .96, .62))
        m = m.rotate(-90, expand=True).resize(((box[2] - box[0]) * K, (box[3] - box[1]) * K), Image.LANCZOS)     # the stem on the left, the tip on the right
        put(m, box)
    w, h = (BUSH[2] - BUSH[0]) * K, (BUSH[3] - BUSH[1]) * K
    im = Image.new('RGBA', (w, h))
    stems = []
    for i in range(9):
        a = np.pi / 2 + (i - 4) * .30 + g.normal() * .06
        n = h * (.50 + .28 * g.random()) * (1 + .13 * abs(i - 4))
        f = np.array([w * (.5 + .035 * (i - 4)), h - 2.])
        t = np.linspace(0, 1, 6)[:, None]
        stems.append(f + np.array([np.cos(a), -np.sin(a)]) * n * t + np.array([(i - 4) * .045 * h, .05 * h]) * t ** 2)
    lively = sorted((no_stem(m) for m in maple), key=lambda m: (np.asarray(m, float)[..., 0] - np.asarray(m, float)[..., 1])[np.asarray(m)[..., 3] > 0].mean())      # the greenest first
    order = [(i, j) for i in range(9) for j in range(1, 6)]
    for s in stems:
        twig(im, s, 8, (48, 46, 28))
    for i, j in sorted(order, key=lambda o: (o[1] < 3, abs(o[0] - 4)), reverse=True):
        d = stems[i][j] - stems[i][j - 1]
        a = np.arctan2(-d[1], d[0])
        for s in ((-1, 1) if j < 5 else (0,)):
            if g.random() < .22:
                continue
            src_leaf = lively[int(g.random() * 2.4)]
            y = g.random()
            leaf = tone(src_leaf, .6, .38 + .26 * g.random(), (.90 + .24 * y, .98, .75))
            lay(im, leaf, stems[i][j], a + s * (.95 + .2 * g.normal()), h * (.175 + .06 * g.random()))
    put(im, BUSH)
    for k, box in enumerate(FALLEN):
        n = (box[2] - box[0]) * K
        im = Image.new('RGBA', (n, n))
        if k < 6:
            leaf = tone(dry[k], 1., .82, (1.08, .86, .60))
        elif k < 10:
            leaf = tone(maple[(0, 2, 3, 8)[k - 6]], .82, .78, (1.12, .86, .66))
            leaf = no_stem(leaf)
        else:
            leaf = tone(fallen[(2, 3, 7, 9)[k - 10] % len(fallen)], .86, .80, (1.08, .82, .62))
            leaf = no_stem(leaf)
        m = leaf.resize((int(leaf.width * (n - 8) / max(leaf.size)), int(leaf.height * (n - 8) / max(leaf.size))), Image.LANCZOS)
        im.alpha_composite(m, ((n - m.width) // 2, (n - m.height) // 2))
        put(im, box)
    # the colour goes on under the holes, so that no dark or light rim shows from far away
    a = np.asarray(out).copy()
    on = a[..., 3] > 0
    i = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][tuple(i)]
    Image.fromarray(a, 'RGBA').save(path, optimize=True)


# ------------------------------------------------------------ cards
def uv(box, u, v, pad=.5):
    x0, y0, x1, y1 = box
    return np.stack([(x0 + pad + (x1 - x0 - 2 * pad) * np.asarray(u, float)) / SIZE, (y0 + pad + (y1 - y0 - 2 * pad) * np.asarray(v, float)) / SIZE], -1)


def strip(s, box, spine, side, wide, shade, see=1., sway=1.):
    """a band along `spine` that shows `box`, its left end at the start. shade: one number or one per point"""
    p, n = np.asarray(spine, float), len(spine)
    side = np.broadcast_to(np.asarray(side, float), (n, 3)) * np.broadcast_to(wide, n)[:, None] / 2
    v = np.concatenate([p + side, p - side])
    t = np.linspace(0, 1, n)
    m = np.concatenate([uv(box, t, np.zeros(n)), uv(box, t, np.ones(n))])
    k = np.broadcast_to(shade, n)
    c = np.stack([k, t * sway, 0 * t, np.broadcast_to(see, n)], 1)
    i = np.arange(n - 1)
    s.mesh(v, np.concatenate([np.stack([i, i + 1, i + n], 1), np.stack([i + 1, i + n + 1, i + n], 1)]), m, np.concatenate([c, c]))


def boughs(twigs, seed, fine, plain=False):
    """leaves for one tree: at every end of a limb a few sprays that hang out and down. plain: the very same sprays, but none is bent"""
    s, g = Shape(), np.random.default_rng(seed)
    for p, d, big in twigs:
        for k in range((1, 2, 3)[fine]):
            a = np.arctan2(d[2], d[0]) + (k - (fine > 0) * .5 * fine) * 1.05 + g.normal() * .3
            L = (1.55 + .55 * g.random()) * big * (1.45 if fine == 0 else 1.15 if fine == 1 else 1.)
            out = np.array([np.cos(a), 0, np.sin(a)])
            t = np.linspace(0, 1, 3 if fine else 2)[:, None]
            up = .16 + .22 * g.random()
            line = np.asarray(p) - out * L * .18 + out * L * t + np.array([0, 1, 0]) * (up * t - (.42 + .25 * g.random()) * t ** 2) * L
            line[:, 1] += max(0, 2.85 - line[:, 1].min())                # nobody walks into leaves
            side = np.cross([0, 1, 0], out)
            roll = g.normal() * .35
            dark = np.clip(1.02 - .06 * max(p[1] - 3, 0) + .12 * g.normal(), .5, 1.1)
            box = OAK[int(g.random() < .42)]
            if not fine:
                for m, fall in ((1, .35), (-1, 1.05)):                      # far off: the same little roof with as few faces as it takes
                    hang = side * m * np.cos(fall) - np.array([0, np.sin(fall), 0])
                    strip(s, box, line + [0, L * .16, 0] + hang * L * .42, hang, L * .84, dark * np.linspace(.62, 1., len(t)) * (1 if m > 0 else .82))
                continue
            wide = L * .82                                             # near trees: two bands that hang down left and right of the twig like a roof, so it has
            for m, fall in ((1, .42 + .3 * abs(roll)), (-1, .95)):       # a body from every side. They only meet at the top: two bands through each other look like a cross from the end
                hang = side * m * np.cos(fall) - np.array([0, np.sin(fall), 0])
                band = line + [0, wide * .22, 0] + hang * wide / 2
                if plain:                                              # straight through the middle of the bend, so it is nowhere far off
                    band = band[[0, 2]] + (band[1] - (band[0] + band[2]) / 2) / 2
                strip(s, box, band, hang, wide, dark * np.linspace(.62, 1., len(band)) * (1 if m > 0 else .82))
    return s


def fern(seed):
    """one fern: a ring of fronds that rise and bend over"""
    s, g = Shape(), np.random.default_rng(seed)
    n = 8
    for k in range(n):
        a = 2 * np.pi * (k + .5 * g.random()) / n
        out = np.array([np.cos(a), 0, np.sin(a)])
        L = .62 + .25 * g.random()
        t = np.linspace(0, 1, 5)[:, None]
        high = .52 + .22 * g.random()
        line = out * L * (t * .55 + t ** 2 * .42) + np.array([0, 1, 0]) * L * (high * 1.7 * t - high * 1.45 * t ** 2.2)
        side = unit(np.cross([0, 1, 0], out) + [0, .25 * g.normal(), 0])
        strip(s, FERN[k % 2], line, side, .19 + .04 * g.random(), np.array([.35, .62, .85, 1., 1.05]) * (.82 + .3 * g.random()))
    return s


def bush(seed):
    s, g = Shape(), np.random.default_rng(seed)
    for k in range(4):
        a = np.pi * (k + .35 * g.random()) / 4
        side = np.array([np.cos(a), 0, np.sin(a)])
        w, h = 1.05 + .25 * g.random(), .62 + .14 * g.random()
        o = np.array([g.normal() * .08, -.05, g.normal() * .08])
        lean = np.array([-side[2], 0, side[0]]) * g.normal() * .16
        v = np.array([o - side * w / 2, o + side * w / 2, o + side * w / 2 + [0, h, 0] + lean, o - side * w / 2 + [0, h, 0] + lean])
        c = np.array([[.35, 0, 0, 1], [.35, 0, 0, 1], [1, 1, 0, 1], [1, 1, 0, 1]], float)
        c[:, 0] *= .8 + .3 * g.random()
        s.mesh(v, [[0, 1, 2], [0, 2, 3]], uv(BUSH, [0, 1, 1, 0], [1, 1, 0, 0]), c)
    return s


# ------------------------------------------------------------ where they grow
def green_places():
    """[(what, x, z, size, turn)]: in groups at the edge of the clearing and the road, at the feet of trees and along the fallen one. Never where people walk."""
    g = np.random.default_rng(21)
    out = []
    here = np.array([0., 6.])
    q = here + (g.random((9000, 2)) * 2 - 1) * 19
    d_road, d_track = np.abs(at.road.at(q)[1]), np.abs(at.track.at(q)[1])
    o, trunk = at.outside(q), at.near_trunk(q)
    group = at.N2.fbm(at.lift(q, 9.), .55, 2)
    want = step(.47, .60, group) * step(.25, .9, o) * step(9.5, 3., o) + .75 * step(2.3, 1.35, trunk) * step(.3, .9, o)
    want = want * (d_road > at.HALF + .55) * (d_track > at.TRACK_HALF + .75) * (trunk > 1.12)
    rim = at.brim(q)[0]
    want = np.maximum(want, .55 * step(2.0, .8, rim) * step(.2, .9, o)) * (rim > .42)                  # ferns like wet feet
    want = want * (at.trail(q) > .35) * (at.pond(q) > .3) * (at.station(q) > 1.1) * (np.hypot(q[:, 0] - at.L['wood_place'][0], q[:, 1] - at.L['wood_place'][1]) > 1.8) * (np.min([np.hypot(q[:, 0] - x, q[:, 1] - z) - w for x, z, w in at.L['clear']], 0) > -.6)
    fell = at.L['fallen']
    a, b = np.array(fell['from'], float), np.array(fell['to'], float)
    for i in np.flatnonzero(g.random(len(q)) < want * .55):
        k = np.clip((q[i] - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
        if np.hypot(*(q[i] - a - (b - a) * k)) < fell['thick'] * .62:
            continue
        what = 'Fern' if g.random() < .62 else 'Bush'
        size = .75 + .55 * g.random()
        if all(np.hypot(*(q[i] - [x, z])) > .52 * (size + s) for _, x, z, s, _ in out):
            out.append((what, q[i][0], q[i][1], size, g.random() * 6.28))
    return out


def litter(high):
    """fallen leaves, one by one: many where the wind leaves them, few where feet go"""
    s, g = Shape(), np.random.default_rng(33)
    here = np.array([0., 5.5])
    q = here + (g.random((26000, 2)) * 2 - 1) * 12
    o = at.outside(q)
    d, td = np.abs(at.road.at(q)[1]), np.abs(at.track.at(q)[1])
    fire = np.minimum(np.hypot(q[:, 0] - at.FIRE[0], q[:, 1] - at.FIRE[2]), np.hypot(q[:, 0] - at.CAMP_FIRE[0], q[:, 1] - at.CAMP_FIRE[2]))
    cart = np.hypot(np.maximum(np.abs(q[:, 0]) - 1.6, 0), np.maximum(np.abs(q[:, 1]) - .3, 0))
    heap = at.N1.fbm(at.lift(q, 11.), .7, 3)
    want = .030 + .10 * step(-1.2, 1., o) + .10 * step(.52, .66, heap)
    for i in range(len(at.L['logs'])):                               # blown against the logs from outside
        a, b, r = at.log_ends(i)
        ab = (b - a)[[0, 2]]
        u = np.clip(((q - a[[0, 2]]) @ ab) / (ab @ ab), 0, 1)
        n = np.linalg.norm(q - (a[[0, 2]] + ab * u[:, None]), axis=1)
        want = want + .25 * (n < r + .34) * (fire > 1.9)
        want = want * (n > r * .82)
    want = want * step(1.0, 2.2, fire) * (cart > .35) * (1 - .55 * step(at.HALF, at.HALF - .5, d)) * (at.near_trunk(q) > 1.05) * (at.brim(q)[0] > .06)
    q = q[g.random(len(q)) < want]
    y = high(q)
    see = at.seen(np.stack([q[:, 0], y + .05, q[:, 1]], 1))
    e = .10
    nx, nz = (high(q + [e, 0]) - high(q - [e, 0])) / (2 * e), (high(q + [0, e]) - high(q - [0, e])) / (2 * e)
    for i in range(len(q)):
        if not np.isfinite(y[i] + nx[i] + nz[i]):
            continue
        up = unit([-nx[i] + g.normal() * .10, 1, -nz[i] + g.normal() * .10])
        a = g.random() * 6.28
        x = unit(np.cross(up, [np.cos(a), 0, np.sin(a)]))
        z = np.cross(x, up)
        k = int(g.integers(0, 6)) if g.random() < .62 else int(g.integers(6, 14))
        w = (.075 if k < 6 else .10) * (.8 + .5 * g.random())
        c = np.array([q[i][0], y[i] + .014 + .012 * g.random(), q[i][1]])
        v = [c - x * w - z * w, c + x * w - z * w, c + x * w + z * w, c - x * w + z * w]
        s.mesh(v, [[0, 1, 2], [0, 2, 3]], uv(FALLEN[k], [0, 1, 1, 0], [1, 1, 0, 0]), np.tile([.62 + .38 * g.random(), 0, 0, see[i]], (4, 1)))
    # a few on the pool, against its far side, never where the bucket goes in
    n = 0
    while n < 11:
        q = np.array([at.POOL[0] + 1.5 * (g.random() * 2 - 1), at.POOL[1] + 1.1 * (g.random() * 2 - 1)])
        if not -.42 < at.brim([q])[0][0] < -.05 or (q[1] > -4.3 and abs(q[0] - .65) < .75):
            continue
        a, k, w = g.random() * 6.28, int(g.integers(6, 14)), .085 + .04 * g.random()
        x, z = np.array([np.cos(a), 0, np.sin(a)]) * w, np.array([-np.sin(a), 0, np.cos(a)]) * w
        c = np.array([q[0], at.LEVEL + .006, q[1]])
        s.mesh([c - x - z, c + x - z, c + x + z, c - x + z], [[0, 1, 2], [0, 2, 3]], uv(FALLEN[k], [0, 1, 1, 0], [1, 1, 0, 0]), np.tile([.75 + .25 * g.random(), 0, 0, .3], (4, 1)))
        n += 1
    return s


# ------------------------------------------------------------ the wider forest and the pond
def _free(q):
    """how far these places are from everything that has to stay clear, in metres (below 0: not here)"""
    x, z, r = at.L['wood_place']
    d = np.min([at.trail(q) - .30, at.pond(q) - .25, at.brim(q)[0] - .42, np.abs(at.road.at(q)[1]) - at.HALF - .45, np.abs(at.track.at(q)[1]) - at.TRACK_HALF - .7,
                np.hypot(q[:, 0] - x, q[:, 1] - z) - r - .6, at.outside(q) - .5], 0)
    d = np.minimum(d, np.min([np.hypot(q[:, 0] - x, q[:, 1] - z) - w * .6 for x, z, w in at.L['clear']], 0))
    d = np.minimum(d, at.beside(at.L['bank'][0], at.L['bank'][-1], q) - 2.6)
    d = np.minimum(d, at.beside(*at.JETTY, q) - 1.6)
    for w in at.L['windfall'] + [at.L['fallen'], at.L['sunken']]:
        d = np.minimum(d, at.beside(w['from'], w['to'], q) - w['thick'] * .62)
    for x, z, w, _ in at.L['stumps']:
        d = np.minimum(d, np.hypot(q[:, 0] - x, q[:, 1] - z) - w * .75)
    for p in at.L['gather']:                                         # what one picks must be seen: only a few ferns between it
        if p['kind'] in ('thyme', 'truffle', 'sumac'):
            d = np.minimum(d, np.hypot(q[:, 0] - p['at'][0], q[:, 1] - p['at'][1]) - p['r'] * .85)
    return d


def wild_green(have):
    """ferns and bushes in the whole land: in groups at the feet of trees, below the rock wall, in the hollow, along the stream"""
    g = np.random.default_rng(22)
    q = g.random((42000, 2)) * [96, 72] + [-58, -36]
    q = q[(at.bounds(q) < 1.6) & (np.hypot(q[:, 0], q[:, 1] - 6) > 15)]
    free = _free(q)
    q, free = q[free > 0], free[free > 0]
    trunk, group, lim = at.near_trunk(q), at.N2.fbm(at.lift(q, 9.), .40, 2), at.bounds(q)
    x, z, r = at.L['pale_trees']
    dip = step(r, r * .5, np.hypot(q[:, 0] - x, q[:, 1] - z))
    want = .85 * step(.52, .62, group) + .8 * step(2.4, 1.35, trunk) + .75 * step(-2.6, -.6, lim) + .45 * dip + .6 * step(2.2, .8, at.brim(q)[0]) + .5 * step(1.3, .2, at.trail(q)) * step(.46, .56, group)
    want = np.clip(want, .03, 1) * (trunk > 1.12) * step(0., .5, free)
    out, near = [], {}
    for x, z, s in [(x, z, s) for _, x, z, s, _ in have]:
        near.setdefault((int(x // 2), int(z // 2)), []).append((x, z, s))
    for i in np.flatnonzero(g.random(len(q)) < want * .5):
        size = .75 + .65 * g.random() ** 1.3
        c = (int(q[i][0] // 2), int(q[i][1] // 2))
        if any(np.hypot(q[i][0] - x, q[i][1] - z) < .56 * (size + s) for a in (-1, 0, 1) for b in (-1, 0, 1) for x, z, s in near.get((c[0] + a, c[1] + b), ())):
            continue
        near.setdefault(c, []).append((q[i][0], q[i][1], size))
        out.append(('Fern' if g.random() < .52 + .35 * dip[i] else 'Bush', q[i][0], q[i][1], size, g.random() * 6.28))
    return out


def on_the_banks(have):
    """and between the steep banks behind the east gate, where everybody walks by on the way to the next land"""
    g = np.random.default_rng(23)
    q = at._at + g.random((900, 2)) @ np.array([[6.6, 0.], [0., 9.6]]) @ np.stack([at._way, [-at._way[1], at._way[0]]]) + at._way * -.3 - np.array([-at._way[1], at._way[0]]) * 4.8
    d = np.abs(at.road.at(q)[1])
    want = .9 * step(at.HALF + .30, at.HALF + .45, d) * (.25 + .75 * step(4.6, 2.2, d)) * (at.near_trunk(q) > 1.1)
    want = want * ~((at.past(q) < .9) & (d < 3.9))                        # the gate swings there
    out = []
    for i in np.flatnonzero(g.random(len(q)) < want):
        size = .55 + .55 * g.random()
        if all(np.hypot(q[i][0] - x, q[i][1] - z) > .62 * (size + s) for _, x, z, s, _ in have + out):
            out.append(('Fern' if g.random() < .7 else 'Bush', q[i][0], q[i][1], size, g.random() * 6.28))
    return out


def drifts(q):
    """what floats moves a little to and fro, neighbours nearly together (look/leaf.gdshader): never 0, that means it lies on land"""
    return .2 + .7 * float(at.N1.fbm(at.lift(np.array([q]), 71.), .10, 2)[0])


def wild_litter(high):
    """fallen leaves out there, in the squares of the ground, and some that float on the pond"""
    g = np.random.default_rng(34)
    q = g.random((60000, 2)) * [96, 72] + [-58, -36]
    q = q[(at.bounds(q) < .4) & (np.maximum(np.abs(q[:, 0]), np.abs(q[:, 1] - 5.5)) > 11.6)]
    p, group = at.pond(q), at.N1.fbm(at.lift(q, 11.), .6, 3)
    want = .045 + .20 * step(.50, .64, group) + .10 * step(3.2, 1.5, at.near_trunk(q))
    want = np.where(p < .1, .10 * step(-7., -.5, p) * step(.48, .58, group) * (p < -.35), want) * (at.brim(q)[0] > .06) * (at.near_trunk(q) > 1.05) * (at.beside(*at.JETTY, q) > 1.)
    q = q[g.random(len(q)) < want]
    wet = at.pond(q) < 0
    y = np.where(wet, at.POND_LEVEL - .008, high(q))
    e = .12
    nx, nz = (high(q + [e, 0]) - high(q - [e, 0])) / (2 * e) * ~wet, (high(q + [0, e]) - high(q - [0, e])) / (2 * e) * ~wet
    parts = {}
    for i in range(len(q)):
        n = .10 * (not wet[i])
        up = unit([-nx[i] + g.normal() * n, 1, -nz[i] + g.normal() * n])
        a = g.random() * 6.28
        x = unit(np.cross(up, [np.cos(a), 0, np.sin(a)]))
        z = np.cross(x, up)
        k = int(g.integers(0, 6)) if g.random() < .5 else int(g.integers(6, 14))
        w = (.085 if k < 6 else .12) * (.8 + .5 * g.random())
        c = np.array([q[i][0], y[i] + .016 + .012 * g.random(), q[i][1]])
        v = [c - x * w - z * w, c + x * w - z * w, c + x * w + z * w, c - x * w + z * w]
        parts.setdefault('%d_%d' % tuple(np.floor(q[i] / 16.).astype(int) + 9), Shape()).mesh(v, [[0, 1, 2], [0, 2, 3]], uv(FALLEN[k], [0, 1, 1, 0], [1, 1, 0, 0]), np.tile([.62 + .38 * g.random(), 0, drifts(q[i]) if wet[i] else 0, 0], (4, 1)))
    return parts


REEDS = (256, 352)                                                   # the pond's own picture: two bunches of reeds, below them four lily pads, and three petals and the yellow middle of a water lily
REED = [(0, 0, 128, 256), (128, 0, 256, 256)]
PAD = [(64 * k, 256, 64 * k + 64, 320) for k in range(4)]
PETAL = [(32 * k, 320, 32 * k + 32, 352) for k in range(4)]


def reed_sheet(src, path):
    from PIL import ImageDraw
    g = np.random.default_rng(6)
    straw = Image.open(os.path.join(src, 'reed_thatch', 'colour.jpg')).convert('RGB').resize((768, 768), Image.LANCZOS)
    leaf = max(cut(src, 'leaves_ivy'), key=lambda m: m.width * m.height)
    K = 4
    out = Image.new('RGBA', REEDS)

    def put(im, box):
        w, h = box[2] - box[0], box[3] - box[1]
        a = np.asarray(im, float)
        q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(h, im.height // h, w, im.width // w, 4).mean((1, 3))
        hard = q[..., 3] > 92
        rgb = np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255) * hard[..., None]
        out.paste(Image.fromarray(np.dstack([rgb, hard * 255]).astype(np.uint8), 'RGBA'), box[:2])

    for which, box in enumerate(REED):
        W, H = 128 * K, 256 * K
        im = Image.new('RGBA', (W, H))
        todo = [(g.random(), k) for k in range(19)]
        for old, k in sorted(todo, reverse=True):                    # the dry ones stand behind
            x0 = W * (.5 + .34 * (k / 18 * 2 - 1) + .03 * g.normal())
            lean = (x0 / W - .5) * .55 + g.normal() * .13
            tall = H * (.50 + .47 * g.random()) * (1 - .25 * abs(x0 / W - .5))
            wide = K * (3.0 + 2.2 * g.random())
            t = np.linspace(0, 1, 14)
            cx, cy = x0 + W * lean * t ** 1.8, H - tall * (t - .10 * abs(lean) * t ** 3)
            w = wide * np.clip(1.15 * (1 - t ** 2.6), 0, 1) * (.75 + .25 * np.minimum(t * 5, 1))
            m = Image.new('L', (W, H))
            ImageDraw.Draw(m).polygon([(a, b) for a, b in zip(cx - w, cy)] + [(a, b) for a, b in zip((cx + w)[::-1], cy[::-1])], fill=255)
            x, y = int(g.integers(0, 768 - 200)), int(g.integers(0, 60))
            fill = straw.crop((x, y, x + 200, y + 700)).resize((W, H), Image.LANCZOS).convert('RGBA')
            green = old < .62
            fill = tone(fill, .8, (.62 + .30 * g.random()), (.98, 1.10, .58) if green else (1.45, 1.18, .74))
            dark = np.asarray(fill, float)
            dark[..., :3] *= (.45 + .55 * np.clip((H - np.mgrid[:H, :W][0]) / (H * .45), 0, 1))[..., None]
            dark[..., :3] *= np.where((np.mgrid[:H, :W][1] - np.interp(np.arange(H), cy[::-1], cx[::-1])[:, None]) > 0, .78, 1.12)[..., None]      # folded along its middle
            im.paste(Image.fromarray(np.clip(dark, 0, 255).astype(np.uint8), 'RGBA'), (0, 0), m)
            if old > .80:                                            # its brown head
                d = ImageDraw.Draw(im)
                a, b = np.interp(.80, t, cx), np.interp(.80, t, cy)
                r = K * 3.4
                d.rounded_rectangle([a - r, b - K * 15, a + r, b + K * 13], int(r), fill=(70, 45, 28, 255))
                d.rounded_rectangle([a - r * .9, b - K * 14, a - r * .1, b + K * 11], int(r * .4), fill=(98, 65, 40, 255))
        put(im, box)
    for k, box in enumerate(PAD):
        n = 64 * K
        m = Image.new('L', (n, n))
        a = np.linspace(.20, 6.283 - .20, 40)
        r = n * .46 * (1 + .03 * np.sin(a * 5 + k))
        turn = k * 1.4
        ImageDraw.Draw(m).polygon([(n / 2, n / 2)] + [(n / 2 + np.cos(b + turn) * c, n / 2 + np.sin(b + turn) * c) for b, c in zip(a, r)], fill=255)
        s = leaf.width // 4
        skin = leaf.crop((leaf.width // 2 - s, leaf.height // 2 - s, leaf.width // 2 + s, leaf.height // 2 + s)).convert('RGB').resize((n, n), Image.LANCZOS)
        c = np.asarray(skin, float)
        c = c.mean((0, 1)) + (c - c.mean((0, 1))) * .8
        y, x = np.mgrid[:n, :n] - n / 2
        b, c0 = np.arctan2(y, x) - turn, np.hypot(x, y) / (n * .46)
        vein = np.abs(np.sin(b * 6.5)) * np.maximum(c0, .1) * 6
        c = c * (.72 + .34 * np.clip(1.3 - vein, 0, 1))[..., None] * (1 - .35 * np.clip((c0 - .84) / .16, 0, 1))[..., None]
        old = (0, .5, 0, 1)[k]
        c = c * np.array([.70 + .45 * old, .80 + .02 * old, .52])
        im = Image.new('RGBA', (n, n))
        im.paste(Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).convert('RGBA'), (0, 0), m)
        put(im, box)
    for k, box in enumerate(PETAL):                                  # its base below, its tip above; the skin of a real leaf, bleached
        n = 32 * K
        y, x = np.mgrid[:n, :n] / (n - 1.)
        t = 1 - y
        half = .46 * np.sin(np.pi * np.clip(t * .80 + .16, 0, 1)) ** .8 * (t < .985)
        skin = np.asarray(leaf.crop((leaf.width // 2 - 40 + 9 * k, leaf.height // 2 - 60, leaf.width // 2 + 24 + 9 * k, leaf.height // 2 + 60)).convert('L').resize((n, n), Image.LANCZOS), float)
        skin = ndimage.uniform_filter(skin, (n * 3 // 4, 3))                    # only streaks along it, no veins across
        skin = 1 + (skin / skin.mean() - 1) * .45
        fold = 1 - .22 * np.abs(x - .5) / np.maximum(half, .05)
        rose = (np.clip((t - .30) / .7, 0, 1) ** 1.3 * (.45, .62, .30, 0)[k])[..., None]
        c = np.array([246, 238, 222.]) * (1 - rose) + np.array([222, 128, 142.]) * rose
        if k == 3:
            c = np.array([236, 176, 52.]) * (.72 + .40 * t)[..., None]
        c = c * (skin * fold * (.66 + .34 * np.clip(t * 2.2, 0, 1)))[..., None]
        put(Image.fromarray(np.dstack([np.clip(c, 0, 255), (np.abs(x - .5) < half) * 255.]).astype(np.uint8), 'RGBA'), box)
    a = np.asarray(out).copy()
    on = a[..., 3] > 0
    i = ndimage.distance_transform_edt(~on, return_distances=False, return_indices=True)
    a[..., :3] = a[..., :3][tuple(i)]
    Image.fromarray(a, 'RGBA').save(path, optimize=True)


def lily(shape, c, r, turn, g, u, drift):
    """a water lily, open: twelve petals outside, eight steeper ones inside and a yellow middle. Never few petals: four or five in the wrong place look like a sign"""
    up = np.array([0, 1., 0])
    for many, long, wide, rise, base, kinds, light in ((12, 1., .40, .42, .10, (0, 1), .86), (8, .74, .36, .95, .06, (0, 2), 1.), (7, .26, .16, 1.0, .02, (3,), 1.)):
        for i in range(many):
            a = turn + (i + .5 * (many == 8)) / many * 6.283 + g.normal() * .06
            out, side = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
            lean = rise + g.normal() * .07
            way = out * np.cos(lean) + up * np.sin(lean)
            o = c + out * base * r + up * .004
            tip = o + way * long * r * (.92 + .16 * g.random())
            w = side * wide * r / 2
            v = [o - w * 1.0, o + w * 1.0, tip + w * 1.0, tip - w * 1.0]
            shade = .74 * light * (.88 + .12 * g.random())
            shape.mesh(v, [[0, 1, 2], [0, 2, 3]], u(PETAL[kinds[i % len(kinds)]], [0, 1, 1, 0], [1, 1, 0, 0]), [[shade * .8, 0, drift, 0]] * 2 + [[shade, 0, drift, 0]] * 2)


def pond_plants():
    """reeds in belts round the pond's ends and lily pads before them, never where one fishes or where the stream comes in"""
    g = np.random.default_rng(29)
    u = lambda box, a, b: np.stack([(box[0] + .5 + (box[2] - box[0] - 1) * np.asarray(a, float)) / REEDS[0], (box[1] + .5 + (box[3] - box[1] - 1) * np.asarray(b, float)) / REEDS[1]], -1)
    parts, spots, pads = {}, [], []
    q = g.random((30000, 2)) * [37, 28] + [-53, -19]
    x, z, w = at.L['islet']
    isle = np.hypot(q[:, 0] - x, q[:, 1] - z) - w * .92
    p = at.pond(q)
    fish = np.minimum(at.beside(at.L['bank'][0], at.L['bank'][-1], q) - 3.4, at.beside(*at.JETTY, q) - 4.2)
    mouth = np.hypot(*(q - at.stream.point(at._mouth)).T) - 2.2
    sunk = at.beside(at.L['sunken']['from'], at.L['sunken']['to'], q) - .7
    ok = np.min([fish, mouth, sunk], 0) > 0
    belt = at.N2.fbm(at.lift(q, 17.), .22, 2)
    edge = np.minimum(np.abs(p + .45), np.where(p < -3, np.abs(isle - .15), 9.))
    round_ = np.arctan2(q[:, 1] - z, q[:, 0] - x)
    tuft = np.minimum(np.abs(np.angle(np.exp(1j * (round_ - .5)))) - .75, np.abs(np.angle(np.exp(1j * (round_ + 2.5)))) - .5) < 0          # two tufts at the island, not a fence round it
    for i in np.flatnonzero(ok & (edge < .75) & np.where(p < -3, tuft, belt > .49) & (g.random(len(q)) < .5)):
        if all(np.hypot(*(q[i] - o)) > .50 for o in spots) and at.bounds([q[i]])[0] < 3 and len(spots) < 190:
            spots.append(q[i])
    for c in spots:
        y = min(float(at.height([c], feet=False)[0]), at.POND_LEVEL + .1) - .05
        s = parts.setdefault('%d_%d' % tuple(np.floor(c / 16.).astype(int) + 9), Shape())
        turn = g.random() * 6.28
        for k in range(2):                                           # two bunches one behind the other, a little turned, so they never cross
            a = turn + (k - .5) * .7 + g.normal() * .12
            side, back = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(turn), 0, np.cos(turn)])
            o = np.array([c[0], y, c[1]]) + back * (k - .5) * .42
            wide, tall = .82 + .25 * g.random(), at.POND_LEVEL - y + .95 + .55 * g.random()
            lean = back * (k - .5) * .5 * tall * .35 + side * g.normal() * .08
            v = [o - side * wide / 2, o + side * wide / 2, o + side * wide / 2 + [0, tall, 0] + lean, o - side * wide / 2 + [0, tall, 0] + lean]
            dull = .72 + .28 * g.random()
            s.mesh(v, [[0, 1, 2], [0, 2, 3]], u(REED[int(g.integers(2))], [0, 1, 1, 0] if g.random() < .5 else [1, 0, 0, 1], [1, 1, 0, 0]), np.array([[.55 * dull, 0, 0, 0]] * 2 + [[dull, 1, 0, 0]] * 2))
    group = at.N1.fbm(at.lift(q, 23.), .35, 2)
    for i in np.flatnonzero((fish > 3.2) & (mouth > 1.5) & (sunk > .2) & (p < -.8) & (p > -4.6) & (isle > .4) & (group > .50) & (g.random(len(q)) < .5)):
        r = .17 + .13 * g.random()
        if all(np.hypot(*(q[i] - o)) > r + b + .02 for o, b in pads) and len(pads) < 120:
            pads.append((q[i], r))
            a, k = g.random() * 6.28, int(g.integers(4))
            e, f = np.array([np.cos(a), 0, np.sin(a)]) * r, np.array([-np.sin(a), 0, np.cos(a)]) * r
            c = np.array([q[i][0], at.POND_LEVEL + .012, q[i][1]])
            parts.setdefault('%d_%d' % tuple(np.floor(q[i] / 16.).astype(int) + 9), Shape()).mesh([c - e - f, c + e - f, c + e + f, c - e + f], [[0, 1, 2], [0, 2, 3]], u(PAD[k], [0, 1, 1, 0], [1, 1, 0, 0]), np.tile([.75 + .25 * g.random(), 0, drifts(q[i]), 0], (4, 1)))
    h = np.random.default_rng(61)                                    # dice of their own: the pads stay where they are
    blooms = []
    for o, r in pads:                                                # a flower beside every sixth pad or so, never two close together
        a = h.random() * 6.28
        c, w = o + np.array([np.cos(a), np.sin(a)]) * (r + .07), .125 + .035 * h.random()
        if h.random() < .55 and at.pond([c])[0] < -.7 and all(np.hypot(*(c - b)) > 1.1 for b in blooms) and all(np.hypot(*(c - p)) > s + .05 for p, s in pads):
            blooms.append(c)
            lily(parts.setdefault('%d_%d' % tuple(np.floor(c / 16.).astype(int) + 9), Shape()), np.array([c[0], at.POND_LEVEL + .010, c[1]]), w, h.random() * 6.28, h, u, drifts(o))
    print('%d bunches of reeds, %d lily pads, %d water lilies' % (len(spots), len(pads), len(blooms)))
    return parts


if __name__ == '__main__':
    import sys
    sheet(sys.argv[1], sys.argv[2])

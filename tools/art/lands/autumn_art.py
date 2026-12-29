"""The autumn land's own pictures, all laid out of single scanned leaves: sprays for the crowns, the carpets that lie under each kind of tree, bark, moss.
Leaves of the crowns are kept pale, their colour comes from a row of tones in game/lands/looks/autumn.gd, so that one picture serves a wine red and a gold tree.
python autumn_art.py LOOK_DIR paints them all once, to be looked at."""
import hashlib
import inspect
import os
import pickle
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..'), os.path.join(HERE, '../place')]
from scans import grade, read, small                            # noqa: E402

SCANS = ['/mnt/project-files/cc0/scans-autumn', '/mnt/project-files/cc0/scans', '/mnt/project-files/cc0/scans-lands']
GREY = np.array([.3, .59, .11])


def told(*them):
    """the code of these functions, to know whether a picture is still the same"""
    return ''.join(inspect.getsource(f) for f in them)


def once(name, told, make):
    """keeps what took long, until its own code changes"""
    f = '/tmp/lands_autumn_%s_%s.pickle' % (name, hashlib.md5(told.encode()).hexdigest()[:12])
    if os.path.exists(f):
        return pickle.load(open(f, 'rb'))
    r = make()
    pickle.dump(r, open(f, 'wb'))
    return r


def scan(name):
    return next(os.path.join(w, name) for w in SCANS if os.path.exists(os.path.join(w, name, 'colour.jpg')))


def cut(folder, turn=0, least=.004, tall=96):
    """the single leaves of a scan with their veins pressed in, stem down, `tall` dots high"""
    def make():
        c = read(scan(folder))
        a = np.asarray(Image.open(os.path.join(scan(folder), 'opacity.jpg')).convert('L').resize((1024, 1024)))
        lab, _ = ndimage.label(a > 110)
        out = []
        for i, s in enumerate(ndimage.find_objects(lab)):
            m = lab[s] == i + 1
            if m.sum() < least * a.size:
                continue
            im = Image.fromarray(np.dstack([np.clip(c[s] * 255, 0, 255), m * 255]).astype(np.uint8), 'RGBA').rotate(turn, expand=True)
            im = im.crop(im.getchannel('A').getbbox())
            out.append(im.resize((max(6, round(im.width * tall / im.height)), tall), Image.LANCZOS))
        return out
    return once('cut_' + folder, '3 %s %s %s' % (turn, least, tall), make)


def toned(ims, sat=1., bright=1., tint=(1, 1, 1), even=0., flat=0.):
    """even: brings every leaf to the same lightness (0 to 1)"""
    out = []
    for im in ims:
        a = np.asarray(im, float)
        c, m = a[..., :3] / 255, a[..., 3] > 110
        g = float((c[m] @ GREY).mean())
        c = c * (1 + even * (.62 / g - 1))
        if flat:                                               # and takes the light and dark patches out of each
            k = (c @ GREY)[..., None]
            c = c * (1 + flat * (.62 / np.maximum(k, .06) - 1))
        out.append(Image.fromarray(np.dstack([grade(c, sat, bright, tint) * 255, a[..., 3]]).astype(np.uint8), 'RGBA'))
    return out


class Paper:
    """a sheet to lay leaves on, K times as fine as the picture in the end. wrap: what leaves it on one side comes in on the other"""

    def __init__(self, dots=128, k=4, wrap=False, ground=None):
        self.n, self.k, self.wrap = dots * k, k, wrap
        self.c = np.zeros((self.n, self.n, 3)) if ground is None else np.asarray(Image.fromarray((ground * 255).astype(np.uint8)).resize((self.n, self.n), Image.BICUBIC), float) / 255
        self.a = np.zeros((self.n, self.n)) if ground is None else np.ones((self.n, self.n))

    def lay(self, leaf, foot, angle, long, light=1., flat=1., shade=.55):
        """foot: where its stem ends (0 to 1, y down), angle: where it points (0 right, turning up), long: 0 to 1, flat: how foreshortened"""
        h = max(3, round(long * self.n))
        w = max(2, round(leaf.width * h / leaf.height * flat))
        big = Image.new('RGBA', (int(h * 2.3) + 4,) * 2)
        big.paste(leaf.resize((w, h), Image.BILINEAR), (big.width // 2 - w // 2, big.height // 2 - h))
        q = np.asarray(big.rotate(np.degrees(angle) - 90, Image.BILINEAR), float) / 255
        x, y = int(foot[0] * self.n - big.width / 2), int(foot[1] * self.n - big.height / 2)
        ys, xs = np.arange(y, y + big.height), np.arange(x, x + big.width)
        if self.wrap:
            ys, xs = ys % self.n, xs % self.n
        else:
            ky, kx = (ys >= 0) & (ys < self.n), (xs >= 0) & (xs < self.n)
            ys, xs, q = ys[ky], xs[kx], q[ky][:, kx]
            if not len(ys) or not len(xs):
                return
        i = np.ix_(ys, xs)
        a = q[..., 3]
        r = max(self.k * .75, 1)
        dark = ndimage.gaussian_filter(np.roll(a, (int(r * 1.5), int(r * .6)), (0, 1)), r) * shade      # its shade on what lies there already
        c = self.c[i] * (1 - dark * (1 - a))[..., None]
        self.c[i] = c * (1 - a[..., None]) + q[..., :3] * light * a[..., None]
        self.a[i] = np.maximum(self.a[i], a)

    def twig(self, pts, wide, colour, light=1.):
        im = Image.new('L', (self.n, self.n))
        d = ImageDraw.Draw(im)
        p = [(x * self.n, y * self.n) for x, y in pts]
        for i in range(len(p) - 1):
            d.line([p[i], p[i + 1]], fill=255, width=max(self.k // 2, int(wide * self.k * (1 - .7 * i / len(p)))))
        m = np.asarray(im, float)[..., None] / 255
        self.c = self.c * (1 - m) + np.array(colour) / 255 * light * m
        self.a = np.maximum(self.a, m[..., 0])

    def done(self, hard=.40):
        """(dots, dots, 4) with whole dots and no half ones"""
        d = self.n // self.k
        f = lambda x: x.reshape(d, self.k, d, self.k, -1).mean((1, 3))
        a = f(self.a)[..., 0]
        c = f(self.c * self.a[..., None]) / np.maximum(a, 1e-6)[..., None]
        on = a > hard
        return (np.clip(np.dstack([np.where(on[..., None], c, 0), on]), 0, 1) * 255 + .5).astype(np.uint8)


# ------------------------------------------------------------ sprays: the ends of boughs
WOOD = (52, 48, 44)


def spray(leaves, seed, size=.115, arms=6, many=130, wide=.95, hang=0., wood=WOOD, back=40, light=(.50, 1.), up=.92, droop=0., mess=1.):
    """a bough's end seen from outside: its stem comes from the lower edge, twigs go off by turns, and leaves sit all along them. Its rim is all leaf tips"""
    g = np.random.default_rng(seed)
    s = Paper()
    line = lambda a, b, bow: [tuple(np.array(a) + (np.array(b) - a) * t + np.array([-(b[1] - a[1]), b[0] - a[0]]) * bow * np.sin(np.pi * t)) for t in np.linspace(0, 1, 7)]
    spine = line((.5, .99), (.5 + g.normal(0, .05), 1 - up * .84), g.normal(0, .08))
    twigs = [(spine, 1.7, np.pi / 2)]
    for i in range(arms):
        t = .10 + .80 * (i + g.random() * .5) / arms
        p = np.array([np.interp(t * 6, range(7), [v[k] for v in spine]) for k in (0, 1)])
        q = 1 if i % 2 else -1
        a = np.pi / 2 - q * g.uniform(.80, 1.25)
        long = wide * .5 * np.sin(np.clip(t * .95 + .22, 0, 1) * np.pi) ** .6 * g.uniform(.80, 1.02)
        w = line(p, p + np.array([np.cos(a), -np.sin(a) * .75 + droop * .5]) * long, .10 * q + g.normal(0, .05))
        twigs.append((w, 1.0, a))
    long = np.array([np.linalg.norm(np.array(w[-1]) - w[0]) for w, _, _ in twigs])
    todo = []
    for i in range(many + back):                               # where each leaf's stem begins: anywhere along the twigs, more of them at the ends
        k = g.choice(len(twigs), p=long / long.sum())
        w, _, a = twigs[k]
        t = (.12 if k else .30) + (.88 if k else .70) * g.random() ** .75
        p = np.array([np.interp(t * 6, range(7), [v[m] for v in w]) for m in (0, 1)])
        turn = a + g.choice([-1, 1]) * (1.15 - .95 * t) + g.normal(0, .35) * mess
        if hang:
            turn = turn + ((-np.pi / 2 - turn + np.pi) % (2 * np.pi) - np.pi) * hang
        todo.append((p + g.normal(0, .014, 2), turn))
    for p, a in todo[many:]:                                   # those behind, in the shade of the others
        s.lay(leaves[g.integers(len(leaves))], p + g.normal(0, .04, 2), a + g.normal(0, .8), size * g.uniform(.75, 1.05), light[0] * g.uniform(.80, 1.1), g.uniform(.5, 1.))
    for w, b, _ in twigs:
        s.twig(w, b, wood, .8)
    front = sorted(todo[:many], key=lambda t: -t[0][1] * .5 + g.random())
    for i, (p, a) in enumerate(front):
        k = (.30 + .70 * i / many) * (.72 + .36 * (1 - p[1]))
        own = np.clip(g.normal(0, .11), -.24, .24)              # more red or more blue says that this leaf stands further up or down in the row of tones (leaves.gdshader)
        s.lay(leaves[g.integers(len(leaves))], p, a, size * g.uniform(.80, 1.15), min(light[0] + (light[1] - light[0]) * k * g.uniform(.78, 1.16), 1.) * np.array([1 + own, 1, 1 - own]), g.uniform(.62, 1.), .55)
    return s.done()


def heap(leaves, seed, size=.12, many=120, high=.55, light=(.45, 1.)):
    """leaves that lie in a heap on the ground, seen from the side: flat below, single ones standing up at its rim"""
    g = np.random.default_rng(seed)
    s = Paper()
    for i in range(many):
        k = i / many
        x = .5 + g.normal(0, .17)
        top = high * np.exp(-((x - .5) / .24) ** 2)
        y = 1 - top * (1 - k) * g.uniform(.6, 1.) - .01
        s.lay(leaves[g.integers(len(leaves))], (x, y), g.uniform(-.2, np.pi + .2), size * g.uniform(.75, 1.2), light[0] + (light[1] - light[0]) * g.uniform(.4, 1.), g.uniform(.35, 1.))
    return s.done()


def flat_leaves(leaves, seed, many, size=.13, spread=.42):
    """a few leaves that lie or swim apart from each other, from above"""
    g = np.random.default_rng(seed)
    s = Paper()
    for i in range(many):
        r, a = spread * np.sqrt(g.random()), g.random() * 2 * np.pi
        s.lay(leaves[g.integers(len(leaves))], (.5 + r * np.cos(a), .5 + r * np.sin(a)), g.random() * 2 * np.pi, size * g.uniform(.75, 1.2), g.uniform(.72, 1.), g.uniform(.7, 1.))
    return s.done()


# ------------------------------------------------------------ carpets
def carpet(ground, kinds, seed, many=900, size=.066, light=(.50, 1.)):
    """a tile (two metres wide) under leaves. kinds: [(leaves, share, size)]"""
    g = np.random.default_rng(seed)
    s = Paper(256, 4, True, ground)
    share = np.array([k[1] for k in kinds], float)
    pick = g.choice(len(kinds), many, p=share / share.sum())
    for i in range(many):
        them, _, z = kinds[pick[i]]
        k = i / many
        s.lay(them[g.integers(len(them))], g.random(2), g.random() * 2 * np.pi, size * z * g.uniform(.75, 1.15), (light[0] + (light[1] - light[0]) * k) * g.uniform(.82, 1.08), g.uniform(.45, 1.), .5)
    c = s.done()[..., :3] / 255.
    m = c @ GREY
    return np.clip(c * (1 + .8 * (m.mean() / np.maximum(ndimage.gaussian_filter(m, 40, mode='wrap'), .02) - 1))[..., None], 0, 1)      # no blot that comes back every two metres


def woods(seed, tones, share, many=640, wide=(8, 17), deep=.36):
    """a wood in autumn from far above, crown by crown, each in a tone of its own"""
    g = np.random.default_rng(seed)
    n = 256
    out = np.ones((n, n, 3)) * np.average(tones, 0, share) * .32
    zz, xx = np.mgrid[:n, :n]
    share = np.array(share, float) / np.sum(share)
    for _ in range(many):
        r, c = g.uniform(*wide) / 2, g.random(2) * n
        dx, dz = (xx - c[0] + n / 2) % n - n / 2, (zz - c[1] + n / 2) % n - n / 2
        a = np.arctan2(dz, dx)
        d = np.hypot(dx, dz) / (r * (1 + .10 * np.sin(a * 3 + g.random() * 6) + .09 * np.sin(a * 7 + g.random() * 6) + .07 * np.sin(a * 11 + g.random() * 6)))
        m = d < 1
        lit = np.clip(1.10 - deep * d + .30 * (-dx - dz) / r / 1.6, .35, 1.3)
        out[m] = (np.array(tones[g.choice(len(tones), p=share)]) * g.uniform(.8, 1.14) * lit[..., None])[m]
    return np.clip(out + g.normal(0, .016, out.shape[:2])[..., None], 0, 1)


def birch_bark(seed=5):
    """white, with the short dark lines that run across it and grey rags where it peels. From the scan of a cherry, which has the same lines"""
    c = read(scan('sakura_bark'))
    m = c @ GREY
    m = m / np.maximum(ndimage.gaussian_filter(m, 60, mode='wrap'), .02)
    lines = np.clip((.86 - ndimage.gaussian_filter(m, (1.2, 5), mode='wrap')) / .16, 0, 1)
    white = np.array([.80, .77, .71]) * (.62 + .38 * np.clip(m, .3, 1.35))[..., None]
    out = white * (1 - .62 * lines[..., None])
    g = np.random.default_rng(seed)
    zz, xx = np.mgrid[:1024, :1024]
    for i in range(46):                                         # only lines across, none that stands upright on one: nothing here may cross
        y, x, w, h = g.random() * 1024, g.random() * 1024, g.uniform(30, 170), g.uniform(5, 13)
        dx, dy = (xx - x + 512) % 1024 - 512, (zz - y + 512) % 1024 - 512
        d = (np.abs(dx) / w) ** 2.4 + (np.abs(dy + 6 * np.sin(dx / 40)) / h) ** 2
        k = np.clip(1.6 - d * 1.6, 0, 1)[..., None] * g.uniform(.55, .95)
        out = out * (1 - k) + np.array([.17, .145, .13]) * k
    return small(out)


def tile(name, sat, bright, tint, even=.5, crop=None):
    c = read(scan(name), crop)
    if even:
        m = c @ GREY
        c = c * (1 + even * (m.mean() / np.maximum(ndimage.gaussian_filter(m, 110, mode='wrap'), .02) - 1))[..., None]
    return small(grade(c, sat, bright, tint))


def leaves():
    """the leaves of every kind, ready to be laid"""
    maple = cut('leaves_maple-autumn', least=.006) + cut('leaves_maple-fallen', 90, .006)
    r = {}
    r['maple'] = maple
    r['gold'] = cut('LeafSet007', 90, .006)
    r['half'] = cut('LeafSet008', 90, .006)
    r['oak'] = cut('leaves_oak-dry', -90) + cut('LeafSet030', -90, .003)
    r['beech'] = cut('leaves_beech')
    r['round'] = cut('LeafSet015', 0, .01)[:3]
    r['brown'] = cut('LeafSet011', 0, .006)
    return r


def tiles():
    """{name: picture}: the stuffs of this land, in the order of their numbers"""
    def make():
        l = leaves()
        red = toned(l['maple'], .55, .84, (1.16, .40, .26), .75)
        fire = toned(l['maple'], .75, .92, (1.10, .60, .28), .7)
        dark = toned(l['maple'], .5, .55, (1.05, .44, .34), .7)
        gold = toned(l['gold'] + l['half'], .62, .95, (1.02, .84, .46), .7)
        amber = toned(l['half'] + l['beech'], .5, .82, (1.10, .78, .42), .7)
        brown = toned(l['oak'] + l['brown'], .75, .74, (1.04, .82, .60), .7)
        old = toned(l['brown'] + l['half'], .5, .52, (1., .82, .66), .7)
        soil = tile('ground_leaves-winter', .55, .52, (1.06, .92, .74))
        t = {}
        t['litter'] = carpet(soil, [(brown, 5, 1.1), (old, 5, 1.), (amber, 1.2, .8), (dark, 1, .9)], 1, 900)
        t['redfall'] = carpet(tile('ground_leaves-winter', .55, .44, (1.10, .80, .64)), [(red, 6, 1.), (fire, 2.2, 1.), (dark, 2.6, 1.), (brown, .8, 1.)], 2, 1000)
        t['goldfall'] = carpet(tile('ground_leaves-winter', .55, .50, (1.10, .92, .62)), [(gold, 6, .72), (amber, 3, .8), (old, 1.6, .8)], 3, 1500)
        t['track'] = carpet(tile('ground_mud-trodden', .60, .62, (1.06, .93, .80)), [(old, 3, .9), (dark, 1, .9), (brown, 1, .9), (amber, .5, .8)], 4, 120, light=(.45, .8))
        t['moss'] = tile('moss_ground', .62, .62, (.94, 1.02, .60), .7)
        t['strawgrass'] = tile('ScatteredLeaves009' if False else 'Ground037', .50, .74, (1.16, .98, .62), .75)
        t['mossrock'] = tile('Rock063', .60, .66, (.94, 1.0, .82), .3)
        t['rock'] = tile('Rock051', .40, .78, (1.02, 1., .97), .3)
        t['maplebark'] = tile('japanese_zelkova_bark', .55, .66, (1.02, .98, .94), .3)
        t['birchbark'] = birch_bark()
        t['aspenbark'] = tile('chinese_hackberry_bark', .5, 1.75, (1.0, 1.04, .90), .5)
        t['roughbark'] = tile('bark_dark-rough', .55, .80, (1.05, .96, .86), .2)
        t['firbark'] = tile('bark_pine', .6, .70, (1.02, .96, .92), .2)
        t['pebbles'] = tile('gray_rocks', .5, .62, (1.0, .97, .90), .3)
        t['plank'] = tile('wood_beam-rough', .7, .66, (1.06, .94, .80), .2)
        t['snow'] = tile('Snow006', .25, 1.02, (.95, .99, 1.05), .9)
        wine, crim, verm, oran, ambe, gol, oliv, fir = [np.array(x) for x in ((.27, .075, .065), (.45, .105, .065), (.57, .19, .075), (.60, .30, .095), (.60, .39, .12), (.58, .46, .16), (.30, .30, .12), (.095, .14, .095))]
        t['woodred'] = woods(11, [wine, crim, verm, oran, fir, oliv], [2, 4, 4, 2, 1.0, .5])
        t['woodgold'] = woods(12, [oran, ambe, gol, oliv, verm, fir], [2.4, 4, 3.4, 1.4, 1, .8])
        t['woodgreen'] = woods(13, [fir, fir * 1.35, fir * .8, oliv, ambe], [5, 4, 3, 1.2, .6], 760, (6, 12), .5)
        return t
    return once('tiles', told(tiles, Paper, carpet, woods, birch_bark, tile, leaves, toned), make)


def plants():
    """the cells of plants.png, 8 x 4: {name: (column, row)} and the pictures"""
    def make():
        from plants import _line, grass_tuft, spruce_bough, Sheet
        l = leaves()
        pale = lambda k, s=0., b=1.26, t=(1., 1., 1.): toned(l[k], s, b, t, .9, .62)
        maple, gold, oak, beech, round_ = pale('maple'), pale('gold'), pale('oak'), pale('beech'), pale('round')
        c = {}
        for i in range(4):
            c['maple%d' % i] = spray(maple, 20 + i, .125, 8, 150, 1.0, (0, 0, .2, .5)[i], droop=(0., .05, .10, .3)[i])
        for i in range(2):
            c['birch%d' % i] = spray(gold, 30 + i, .072, 11, 190, .94, .55, (84, 66, 58), 40, droop=.35)
            c['aspen%d' % i] = spray(round_, 40 + i, .078, 10, 210, .96, .30, (104, 96, 80), 60)
            c['beech%d' % i] = spray(beech if i else oak, 50 + i, (.115, .10)[i], 9, 170, 1.0, .1, (84, 76, 70), 60)
        pine = [(44, 58, 40), (36, 48, 35), (54, 68, 44), (30, 41, 31), (60, 74, 48)]
        sheet = Sheet(8, 4)
        for i in range(2):
            sheet.cell(i, 3, spruce_bough(pine))
            c['fir%d' % i] = sheet.a[3 * 128:, i * 128:(i + 1) * 128].copy()
        bushy = pale('round', 0., 1.05)
        for i in range(2):
            c['bush%d' % i] = spray(bushy, 60 + i, .082, 12, 240, 1.0, 0., (70, 46, 40), 70)
        c['fern0'], c['fern1'] = frond(1), frond(2)
        c['sasa0'], c['sasa1'] = sasa(3), sasa(4)
        c['plume0'], c['plume1'], c['susuki2'] = plume(5), plume(6), susuki(7, 0)
        c['susuki3'] = susuki(8, 9, 1.5)
        straw = [(150, 124, 76), (128, 102, 62), (168, 142, 90), (110, 92, 56), (120, 112, 62)]
        for i in range(2):
            sheet.cell(2 + i, 3, grass_tuft(straw, 40, .8, .45))
            c['straw%d' % i] = sheet.a[3 * 128:, (2 + i) * 128:(3 + i) * 128].copy()
        red = toned(l['maple'], .62, .92, (1.14, .46, .28), .75) + toned(l['maple'], .75, .95, (1.10, .62, .30), .7)
        yel = toned(l['gold'] + l['half'], .65, 1.0, (1.02, .84, .46), .7)
        bro = toned(l['oak'] + l['brown'], .75, .86, (1.04, .82, .60), .7)
        c['heap_red'], c['heap_gold'], c['heap_brown'] = heap(red + red + bro, 8), heap(yel + yel + bro, 9, .085, 200), heap(bro, 10, .12)
        c['swim_red'], c['swim_gold'] = flat_leaves(red, 11, 15), flat_leaves(yel, 12, 20, .10)
        c['swim_few'] = flat_leaves(red + yel, 13, 6, .13)
        return c
    return once('plants', told(plants, Paper, spray, heap, flat_leaves, frond, sasa, susuki, plume, _plume, leaves, toned), make)


def frond(seed):
    """one leaf of a fern that has turned: rust below, still a little green at its tip"""
    g = np.random.default_rng(seed)
    f = Image.new('RGBA', (512, 512))
    d = ImageDraw.Draw(f)
    n = 17
    was = (256, 511)
    for i in range(n):
        k = i / n
        y = 500 - 470 * k ** .92
        x = 256 + 30 * np.sin(k * 2.2 + seed)
        long = 205 * np.sin(min(k * 1.9 + .30, 1) * np.pi * .5) * (1 - k) ** .70 + 12
        t = np.array([(158, 88, 40), (172, 108, 46), (138, 72, 34), (156, 122, 52)][g.integers(4)], float) * g.uniform(.82, 1.12)
        t = t + (np.array([112, 116, 50]) - t) * np.clip(k * 1.3 - .75, 0, .5)
        for q in (-1, 1):
            m = max(4, int(long / 11))
            tip = np.array([x + q * long, y - long * .42 + g.normal(0, 8)])
            for j in range(m):
                u = j / m
                p = np.array([x, y]) * (1 - u) + tip * u + [0, 26 * u * (1 - u) * 1.2]
                w = (13 * (1 - u) ** .6 + 3) * (1 - .35 * k)
                c = tuple(int(v) for v in np.clip(t * (.74 + .34 * u) * g.uniform(.84, 1.1), 0, 255)) + (255,)
                d.polygon([tuple(p + [-5, 4]), tuple(p + [q * 2, -w]), tuple(p + [q * 9, -w * .6]), tuple(p + [q * 5, 0]), tuple(p + [q * 7, w * .7]), tuple(p + [0, w * .8])], fill=c)
            d.line([(x, y), tuple(tip)], fill=(118, 74, 40, 255), width=4)
        d.line([was, (x, y)], fill=(108, 66, 38, 255), width=7)
        was = (x, y)
    return _dots(f)


def _dots(im, d=128):
    a = np.asarray(im, float)
    k = a.shape[0] // d
    q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(d, k, d, k, 4).mean((1, 3))
    on = q[..., 3] > 104
    return np.dstack([np.where(on[..., None], np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255), 0), on * 255]).astype(np.uint8)


def sasa(seed):
    """dwarf bamboo: broad green blades, their rims dried pale, on thin stems. It stays green under the red trees"""
    g = np.random.default_rng(seed)
    f = Image.new('RGBA', (512, 512))
    d = ImageDraw.Draw(f)
    blades = []
    for i in range(9):
        x0 = 256 + np.clip(g.normal(0, 50), -80, 80)
        lean = (x0 - 256) / 256 * .55 + g.normal(0, .10)
        h = g.uniform(250, 420)
        top = (x0 + lean * h * .7, 508 - h)
        d.line([(x0, 510), ((x0 + top[0]) / 2 - lean * 20, 508 - h * .55), top], fill=(98, 92, 48, 255), width=6)
        for j in range(5):
            blades.append((top, np.pi / 2 - lean * .8 + (j - 2) * g.uniform(.55, .75) + g.normal(0, .12), g.uniform(120, 185), g.random()))
    for (x, y), a, long, u in sorted(blades, key=lambda b: b[3]):
        v = np.array([np.cos(a), -np.sin(a)])
        w = np.array([-v[1], v[0]])
        bend = np.array([0, .32 * long])
        mid = lambda t: np.array([x, y]) + v * long * t + bend * t * t
        side = lambda t, q: mid(t) + w * q * long * .115 * np.sin(np.pi * min(t * .92 + .08, 1)) ** .7
        ts = np.linspace(0, 1, 9)
        c = np.array([(74, 92, 44), (62, 80, 40), (88, 104, 52), (54, 70, 38)][g.integers(4)], float) * (.66 + .42 * u)
        d.polygon([tuple(side(t, 1.)) for t in ts] + [tuple(side(t, -1.)) for t in ts[::-1]], fill=(int(158 * (.7 + .3 * u)), int(146 * (.7 + .3 * u)), int(98 * (.7 + .3 * u)), 255))
        d.polygon([tuple(side(t, .60)) for t in ts] + [tuple(side(t, -.60)) for t in ts[::-1]], fill=tuple(int(v_) for v_ in c) + (255,))
        d.line([tuple(mid(t)) for t in ts], fill=tuple(int(v_) for v_ in c * 1.22) + (255,), width=3)
    return _dots(f)


def _plume(d, g, foot, long, side, fat=1., hairs=90):
    """one plume of silver grass: a bowed stalk with fine hairs that all hang over to one side, thin at both ends"""
    t = np.linspace(0, 1, 24)[:, None]
    a = np.array(foot, float) + long * np.hstack([side * (.10 * t + .46 * t ** 2.2), -t + .30 * t ** 3.])
    for i in range(23):
        d.line([tuple(a[i]), tuple(a[i + 1])], fill=(126, 104, 66, 255), width=int(4 * fat))
    for i in np.sort(g.uniform(0, 1, hairs))[::-1]:
        o = a[int(i * 23)]
        way = a[min(int(i * 23) + 1, 23)] - a[max(int(i * 23) - 1, 0)]
        way = way / np.linalg.norm(way)
        r = g.uniform(-.50, .62) * side
        v = np.array([way[0] * np.cos(r) - way[1] * np.sin(r), way[0] * np.sin(r) + way[1] * np.cos(r)])
        b = g.uniform(.58, 1.04)
        n = long * g.uniform(.20, .38) * (.45 + 1.1 * np.sin(np.pi * min(i * .9 + .12, 1)))
        c = tuple(int(q * b) for q in (160, 140, 111)) + (255,)
        for k in range(6):
            e = o + v * n / 6
            d.line([tuple(o), tuple(e)], fill=c, width=int((4 if k < 4 else 3) * fat))
            o, v = e, v + [side * .05, .16]
            v = v / np.linalg.norm(v)


def susuki(seed, plumes, fat=1.):
    """silver grass: long thin blades that bow over; from far away with the plumes in the same picture, all leaning the way the wind goes"""
    g = np.random.default_rng(seed)
    f = Image.new('RGBA', (512, 512))
    d = ImageDraw.Draw(f)
    straw = [(142, 124, 70), (120, 110, 60), (158, 138, 82), (104, 98, 52), (132, 104, 58)]
    for _ in range(70 if not plumes else 60):
        x0, h, lean = 256 + g.normal(0, 40), g.uniform(170, 400), g.normal(.10, .50)
        p = [(x0 + lean * h * .75 * t ** 1.7, 510 - h * (t - .42 * abs(lean) * t ** 3)) for t in np.linspace(0, 1, 12)]
        c = np.array(straw[g.integers(5)], float) * g.uniform(.62, 1.08)
        for i in range(11):
            d.line([p[i], p[i + 1]], fill=tuple(int(v) for v in c * (.60 + .46 * i / 11)) + (255,), width=int((6 if i < 6 else 4) * min(fat, 1.5)))
    for _ in range(plumes):
        x0, h, lean = 256 + g.normal(0, 60), g.uniform(230, 350), g.normal(.16, .30)
        top = np.array([np.clip(x0 + lean * h * .8, 70, 400), 510 - h])
        d.line([(256 + (x0 - 256) * .5, 510), tuple((np.array([x0, 510 - h * .5]) + top) / 2 - [0, h * .1]), tuple(top)], fill=(118, 100, 60, 255), width=5)
        _plume(d, g, top, g.uniform(105, 150), 1 if g.random() < .86 else -1, fat, 34)
    return _dots(f)


def plume(seed):
    """a single plume for those one stands before"""
    g = np.random.default_rng(seed)
    f = Image.new('RGBA', (512, 512))
    d = ImageDraw.Draw(f)
    d.line([(84, 512), (90, 470), (94, 436)], fill=(118, 100, 60, 255), width=6)
    _plume(d, g, (94, 440), 470, 1, 1.25, 170)
    return _dots(f)


if __name__ == '__main__':
    import time
    t = time.time()
    a = plants()
    print(len(a), 'plants', time.time() - t)
    w = 8
    s = Image.new('RGB', (w * 262, (len(a) + w - 1) // w * 278), (96, 112, 124))
    d = ImageDraw.Draw(s)
    for i, (k, v) in enumerate(a.items()):
        im = Image.fromarray(v, 'RGBA').resize((256, 256), Image.NEAREST)
        s.paste(im, (i % w * 262, i // w * 278 + 14), im)
        d.text((i % w * 262 + 3, i // w * 278), k)
    s.save(sys.argv[1] + '/plants.png')
    b = tiles()
    print(len(b), 'tiles', time.time() - t)
    s = Image.new('RGB', (7 * 262, (len(b) + 6) // 7 * 278))
    d = ImageDraw.Draw(s)
    for i, (k, v) in enumerate(b.items()):
        s.paste(Image.fromarray((v * 255).astype(np.uint8)), (i % 7 * 262, i // 7 * 278 + 14))
        d.text((i % 7 * 262 + 3, i // 7 * 278), '%d %s %.2f' % (i, k, (v @ GREY).mean()))
    s.save(sys.argv[1] + '/tiles.png')

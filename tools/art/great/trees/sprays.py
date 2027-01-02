"""Leaves of the beech: flat sprays, a thin crooked twig with side twigs and real leaves (a scan) left and right in turn, seen from above."""
import numpy as np
from PIL import Image
from scipy.ndimage import label, gaussian_filter, find_objects

SCANS = '/mnt/project-files/cc0/scans/leaves_beech/'
MANY, SMALL, SIZE, BIG, ACROSS = 4, 2, 384, 3, 3              # four sprays of a metre, then two small ones of half a metre with the same leaves


def box(i):
    x, y = (i % ACROSS) / ACROSS, (i // ACROSS) * .5
    e = .5 / (SIZE * 2)
    return x + e, y + e, x + 1 / ACROSS - e, y + .5 - e


def _leaves(scan=SCANS, lowest=.55, skip=()):
    c = np.asarray(Image.open(scan + 'colour.jpg').convert('RGB'), float) / 255
    o = np.asarray(Image.open(scan + 'opacity.jpg').convert('L').resize(c.shape[1::-1]), float) / 255
    n, _ = label(o > .5)
    out = []
    for i, s in enumerate(x for x in find_objects(n) if (x[0].stop - x[0].start) >= .15 * c.shape[0]):
        a = np.dstack([c[s], o[s]])
        if s[0].start / c.shape[0] < lowest and i not in skip:      # some are eaten by something
            out.append(a)
    return out


def _sheet(path, cut, tones, rib, wide, grow):
    sheet = Image.new('RGBA', (SIZE * ACROSS, SIZE * 2), (0, 0, 0, 0))
    for k in range(MANY + SMALL):
        g = np.random.default_rng(40 + k)
        n = SIZE * BIG
        im = Image.new('RGBA', (n, n), (0, 0, 0, 0))
        todo = []

        grow(g, todo, k >= MANY)
        todo.sort(key=lambda x: x[0])
        for z, what, p, q, w in todo:
            p = np.asarray(p) * n
            if isinstance(what, tuple):                        # a berry of that colour, w its half width: darker to its rim, with a little light on it
                from PIL import ImageDraw
                pen, half, hue = ImageDraw.Draw(im), w * n, np.array(what) * g.uniform(.85, 1.15)
                for f, light, o in ((1., .45, 0.), (.84, .80, .05), (.62, 1.05, .13), (.20, 2.1, .36)):
                    c = np.clip(hue * light + (.10 if f < .3 else 0), 0, 1) * 255
                    pen.ellipse([p[0] - half * (f + o), p[1] - half * (f + o), p[0] + half * (f - o), p[1] + half * (f - o)], fill=(*(int(q) for q in c), 255))
                continue
            if what in ('line', 'cone'):
                from PIL import ImageDraw
                q = np.asarray(q) * n
                ImageDraw.Draw(im).line([tuple(p), tuple(q)], fill=(92, 74, 54, 255) if what == 'line' else (52, 42, 34, 255), width=max(4, int(w * n)))
                continue
            a = cut[g.integers(len(cut))].copy()
            l = a[..., :3] @ [.3, .59, .11]
            l = l / l[a[..., 3] > .5].mean()
            l = 1 + (l - 1) * rib                              # the ribs must be seen in small dots too
            tone = np.array(tones[0]) * g.uniform(.80, 1.20) * (.72 + .40 * z)
            tone = tone + (np.array(tones[1]) - tone) * (g.random() ** 4 * .7 if what == 'leaf' else 1.)
            a[..., :3] = np.clip(l[..., None] * tone, 0, 1)
            leaf = Image.fromarray((a * 255).astype('u1'), 'RGBA')
            s = w * n
            leaf = leaf.resize((max(2, int(s * leaf.width / leaf.height * g.uniform(*wide))), int(s)), Image.LANCZOS)      # some are seen a little from the side
            pad = Image.new('RGBA', (int(s * 2.3),) * 2, (0, 0, 0, 0))
            pad.paste(leaf, ((pad.width - leaf.width) // 2, pad.height // 2 - leaf.height))      # the stalk in the middle
            pad = pad.rotate(np.degrees(q) - 90, Image.BICUBIC)
            at = (int(p[0] - pad.width / 2), int(p[1] - pad.height / 2))
            under = np.asarray(pad)[..., 3]
            shade = Image.fromarray(np.dstack([np.zeros(under.shape + (3,), 'u1'), (gaussian_filter(under.astype(float), n * .004) * .40).astype('u1')]), 'RGBA')
            old = im.getchannel('A')
            im.alpha_composite(shade, (max(0, at[0] + n // 160), max(0, at[1] + n // 110))) if min(at) > -n // 200 else None
            im.putalpha(old)                                   # its shade only falls on what is there
            layer = Image.new('RGBA', im.size, (0, 0, 0, 0))
            layer.paste(pad, at)
            im.alpha_composite(layer)
        im = im.resize((SIZE, SIZE), Image.LANCZOS)
        sheet.paste(im, ((k % ACROSS) * SIZE, (k // ACROSS) * SIZE))
    a = np.asarray(sheet, float) / 255                         # the leaves' colour goes on under what is not there, or pale rims come
    w = a[..., 3:]
    c = a[..., :3] * w
    for s in (2, 6, 20):
        f = np.dstack([gaussian_filter(c[..., i], s) for i in range(3)]) / np.maximum(gaussian_filter(w[..., 0], s), 1e-4)[..., None]
        t = np.clip(gaussian_filter(w[..., 0], s) * 40, 0, 1)[..., None] * (w < .95)
        a[..., :3] = np.where(w > .95, a[..., :3], a[..., :3] * (1 - t) + f * t) if s == 2 else np.where((gaussian_filter(w[..., 0], s / 3) < .02)[..., None], f, a[..., :3])
    print('leaves cover', round(float((w > .4).mean()), 2), 'of a spray')
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype('u1'), 'RGBA').save(path)


def beech(path):
    _sheet(path, _leaves(), ([.300, .395, .120], [.42, .42, .13]), 1.5, (.76, 1.), _flat)


def hazel(path):
    """no scan of a hazel's leaf is free, but these of a broad beech are as round and have its teeth. They only get its green"""
    from functools import partial
    _sheet(path, _leaves(SCANS.replace('scans/leaves_beech', 'scans-autumn/LeafSet015'), .3), ([.300, .385, .135], [.43, .41, .14]), 1.2, (.86, 1.06), partial(_flat, one=(.158, .225)))


def alder(path):
    """the alder's leaf is as round as a coin and has a notch where others have their point: no scan of it is free, so a round one (ambientCG LeafSet015, CC0) is bent into that shape"""
    from functools import partial
    from scipy.ndimage import map_coordinates
    cut = []
    for a in _leaves(SCANS.replace('scans/leaves_beech', 'scans-autumn/LeafSet015'), .3):
        h, w = a.shape[:2]
        blade = .86 * h                                        # the rest is its stalk
        y, x = np.mgrid[:h, :w].astype(float)
        u, t = (x - w / 2) / (w / 2), 1 - y / blade            # t: 0 where the stalk begins, 1 at the point
        broad = 1.10 * np.interp(t, [0, .25, .6, .85, 1], [.96, .97, 1.03, 1.14, 1.30])
        sink = (.15 * np.exp(-(u / .26) ** 2) - .05 * np.clip(np.abs(u) - .2, 0, .6)) * np.clip((t - .35) / .65, 0, 1) ** 1.6
        ys, xs = y - (sink * blade) * 1., w / 2 + (x - w / 2) / broad
        b = np.dstack([map_coordinates(a[..., i], [ys, xs], order=1, mode='constant') for i in range(4)])
        cut.append(b)

    def twigs(g, todo, small):
        _flat(g, todo, small, one=(.112, .190))
        ends = [(q, w) for _, what, p, q, w in todo if what == 'line']
        for i in g.choice(len(ends), 5 if small else 9):       # last year's cones, like little dark eggs in threes
            p = np.asarray(ends[i][0]) * 1.
            a = g.random() * 6.28
            for j in range(3):
                b = a + (j - 1) * .7
                e = np.array([np.cos(b), np.sin(b)])
                k = 1.9 if small else 1.
                todo.append((.75, 'line', p, p + e * .018 * k, .003 * k))
                todo.append((.95, 'cone', p + e * .018 * k, p + e * .032 * k, .012 * k))
    _sheet(path, cut, ([.200, .285, .115], [.285, .345, .130]), 1.5, (.82, 1.05), twigs)


def _flat(g, todo, small, one=None):
    """a fan as flat as a hand"""
    one = (one or (.090, .172))[small]                         # how long a leaf is, in parts of the picture

    fan = lambda t: np.interp(t, [0, .12, .35, .60, .85, 1], [.30, .62, 1., .88, .50, .2])

    def twig(p, a, long, thick, deep):
        """a zigzag twig with a leaf or a side twig at every turn. Nothing stands out as a lobe: the twigs end along one soft curve, only single leaves make the edge"""
        many = max(3, int(round(long / (one * (.40 if deep else .47)))))
        bend = g.normal(0, .18)
        pts = [np.array(p)]
        for i in range(many):
            a2 = a + bend * i / many + (.13 if i % 2 else -.13)
            q = pts[-1] + np.array([np.cos(a2), -np.sin(a2)]) * long / many
            t = (i + 1) / many
            todo.append((0 if deep else .5, 'line', pts[-1], q, thick * (1 - .7 * t)))
            pts.append(q)
            side = 1 if i % 2 else -1
            far = .42 * fan(t) * g.uniform(.84, 1.10) - one
            if deep == 0 and t < .93 and far > one * (1.2 if one < .15 or small else .75):
                twig(q, a2 + side * g.uniform(.80, 1.02), far / .86, thick * .5, 1)
            elif g.random() < .90:                         # here and there one is missing
                todo.append((g.random(), 'leaf', q, a2 + side * g.uniform(.60, 1.05), one * g.uniform(.82, 1.14) * (1 - .18 * t)))
        todo.append((g.random(), 'leaf', pts[-1], a2 + g.normal(0, .2), one * g.uniform(.85, 1.1)))
    twig((.5, 1.0), np.pi / 2 + g.normal(0, .05), .90, .009, 0)


def hornbeam(path):
    """small pointed leaves with two rows of teeth, pleated along their ribs (a scan, ambientCG LeafSet011, CC0), and its fruit: short pale chains that hang between them"""
    from functools import partial

    def twigs(g, todo, small):
        _flat(g, todo, small, one=(.100, .175))
        k = 1.8 if small else 1.
        ends = [(q, w) for _, what, p, q, w in todo if what == 'line' and q[1] < .75]
        for i in g.choice(len(ends), 2 if small else 5, replace=False):
            p = np.asarray(ends[i][0]) * 1.
            a = -np.pi / 2 + g.normal(0, .7)                   # it hangs, so it mostly lies back along the twig
            for j in range(7):
                q = p + np.array([np.cos(a), -np.sin(a)]) * (.012 + .0125 * j) * k
                for o in (-1, 1):
                    todo.append((.80 + .01 * j, 'fruit', q, a + o * .75, .036 * k * (1 - .06 * j)))
    _sheet(path, _leaves(SCANS.replace('scans/leaves_beech', 'scans-autumn/LeafSet011'), 1.1, (1, 4, 5)), ([.275, .365, .125], [.47, .50, .22]), 2.1, (.86, 1.08), twigs)


def _spurs(g, todo, small, one, many=4, fruit=None, size=.014, bunch=(1, 3), spread=1.15, share=.5):
    """a stiff twig with short side twigs, and on all of them little spurs that carry a few leaves each, between them thorns. fruit: colours of its berries"""
    def spur(p, a, z):
        m = int(g.integers(many - 1, many + 2))
        for i in range(m):
            b = a + ((i + g.uniform(.2, .8)) / m * 2 - 1) * spread
            todo.append((z + .3 * g.random(), 'leaf', p, b, one * g.uniform(.72, 1.15)))
        if fruit and g.random() < share:
            for i in range(int(g.integers(bunch[0], bunch[1] + 1))):
                b = a + g.normal(0, .9)
                q = p + np.array([np.cos(b), -np.sin(b)]) * g.uniform(.022, .050)
                todo.append((.80, 'line', p, q, .0026))
                todo.append((.96 + .01 * i, fruit[g.integers(len(fruit))], q, None, size * g.uniform(.85, 1.12)))

    def twig(p, a, long, thick, deep):
        k = max(3, int(round(long / .062)))
        q = np.array(p, float)
        for i in range(k):
            side = 1 if i % 2 else -1
            b = a + side * .16 + g.normal(0, .05)
            e = q + np.array([np.cos(b), -np.sin(b)]) * long / k
            t = (i + 1) / k
            todo.append((.02 if deep else .01, 'line', q, e, thick * (1 - .6 * t)))
            q = e
            far = .36 * np.interp(t, [0, .15, .45, .8, 1], [.5, .9, 1., .7, .25]) * g.uniform(.7, 1.1)
            if not deep and i < k - 1 and far > .10 and g.random() < .85:
                twig(q, a + side * g.uniform(.7, 1.1), far, thick * .6, 1)
            else:
                spur(q, a + side * g.uniform(.5, 1.1), .3 * g.random())
            if g.random() < .6:
                c = a - side * g.uniform(1.0, 1.5)
                todo.append((.55, 'cone', q, q + np.array([np.cos(c), -np.sin(c)]) * .032, .0035))
        spur(q, a, .5)
    twig((.5, 1.), np.pi / 2 + g.normal(0, .06), .86, .010, 0)


def _squat(cut, high):
    """the same leaves, only so high for their width"""
    return [np.asarray(Image.fromarray((a * 255).astype('u1'), 'RGBA').resize((a.shape[1], max(8, int(a.shape[0] * high)))), float) / 255 for a in cut]


def birch(path):
    """strings of small three-cornered leaves that hang from a birch's boughs: their picture stands on its head, what is up here is down there. Leaves: ambientCG LeafSet004 (CC0), broad at the stalk and with a long point, as a birch's"""
    def strings(g, todo, small):
        many = 4 if small else 7
        one = .150 if small else .094
        for s in range(many):
            a = np.pi / 2 + ((s + g.uniform(.25, .75)) / many - .5) * 1.9
            q = np.array([.5, 1.])
            long = g.uniform(.62, .95)
            k = int(long / (one * .56))
            for i in range(k):
                a = np.pi / 2 + (a - np.pi / 2) * .84 + g.normal(0, .07)
                side = 1 if (i + s) % 2 else -1
                e = q + np.array([np.cos(a + side * .10), -np.sin(a)]) * long / k
                todo.append((.0, 'line', q, e, .0052 * (1 - .6 * i / k)))
                q = e
                if i > 0 and g.random() < .90:
                    b = a + side * g.uniform(.45, 1.15)
                    z = q + np.array([np.cos(b), -np.sin(b)]) * one * .22
                    todo.append((.3, 'line', q, z, .0030))
                    todo.append((.4 + .6 * g.random(), 'leaf', z, b - side * g.uniform(0, .5), one * g.uniform(.78, 1.15)))
            todo.append((.9, 'leaf', q, a, one))
    _sheet(path, _squat(_leaves(SCANS.replace('scans/leaves_beech', 'scans-rainforest/LeafSet004'), 1.), .92), ([.265, .345, .110], [.50, .43, .12]), 1.3, (.84, 1.06), strings)


def willow(path):
    """the grey willow's leaf is long, blunt and broadest near its end, dull green above and grey below: ambientCG LeafSet022 (CC0)"""
    def rods(g, todo, small):
        one = .170 if small else .142
        def rod(p, a, long, thick, deep):
            k = max(4, int(long / (one * .30)))
            q = np.array(p, float)
            bend = g.normal(0, .25)
            for i in range(k):
                side = 1 if i % 2 else -1
                b = a + bend * i / k + side * .07
                e = q + np.array([np.cos(b), -np.sin(b)]) * long / k
                t = (i + 1) / k
                todo.append((.0, 'line', q, e, thick * (1 - .6 * t)))
                q = e
                if not deep and i in (1, 2, 5, 6, 9, 10) and t < .75:
                    rod(q, a + side * g.uniform(.50, .80), long * (.72 - .55 * t), thick * .6, 1)
                elif g.random() < .94:
                    todo.append((.2 + .8 * g.random(), 'leaf', q, b + side * g.uniform(.45, .95), one * g.uniform(.80, 1.12) * (1.05 - .3 * t)))
            todo.append((.95, 'leaf', q, b, one * .8))
        rod((.5, 1.), np.pi / 2 + g.normal(0, .05), .88, .0085, 0)
    _sheet(path, _leaves(SCANS.replace('scans/leaves_beech', 'scans-rainforest/LeafSet022'), 1., (0, 3)), ([.255, .315, .165], [.44, .46, .34]), 1.1, (.76, .96), rods)


def hawthorn(path):
    """small lobed leaves: an oak's (the same scan), but as broad as long and a third as big. Dark red haws in twos and threes"""
    from functools import partial
    _sheet(path, _squat(_leaves(SCANS.replace('beech', 'oak-green'), 1., (1, 2)), .70), ([.205, .305, .100], [.32, .36, .11]), 1.2, (.86, 1.08), partial(_spurs, one=.082, many=4, fruit=[(.56, .075, .045), (.62, .13, .05), (.50, .26, .06)], size=.0135, bunch=(1, 3), share=.20))


def blackthorn(path):
    """small oval leaves (ambientCG LeafSet022, CC0) close along black twigs, and sloes: blue black with a bloom on them"""
    from functools import partial
    _sheet(path, _leaves(SCANS.replace('scans/leaves_beech', 'scans-rainforest/LeafSet022'), 1., (0, 3)), ([.235, .320, .125], [.38, .40, .14]), 1.3, (.80, 1.), partial(_spurs, one=.088, many=4, fruit=[(.16, .20, .33), (.13, .16, .27), (.22, .27, .38)], size=.0165, bunch=(1, 2), spread=.95, share=.42))


def bramble(path):
    """three or five toothed leaflets on one stalk (ambientCG LeafSet015, CC0), dark green, some already red; berries green, red and black in one bunch"""
    def cane(g, todo, small):
        one = .175
        a = np.pi / 2 + g.normal(0, .08)
        q = np.array([.5, 1.])

        def leaf(p, b, z, five):
            long = g.uniform(.085, .15)
            e = p + np.array([np.cos(b), -np.sin(b)]) * long
            todo.append((z - .05, 'line', p, e, .0045))
            for o, k in ((0, 1.12), (1.20, .92), (-1.20, .92)) + (((2.0, .66), (-2.0, .66)) if five else ()):
                f = e if abs(o) < .1 else p + (e - p) * .96
                todo.append((z + (.03 if o == 0 else .0), 'leaf', f, b + o + g.normal(0, .08), one * k * g.uniform(.9, 1.08)))
        k = 6
        for i in range(k):
            side = 1 if i % 2 else -1
            b = a + side * .10
            e = q + np.array([np.cos(b), -np.sin(b)]) * .58 / k
            todo.append((.0, 'line', q, e, .010 * (1 - .4 * i / k)))
            todo.append((.1, 'cone', e, e + np.array([np.cos(a + side * 1.9), -np.sin(a + side * 1.9)]) * .018, .0035))
            q = e
            if i:
                leaf(q, a + side * g.uniform(.65, 1.15), .2 + .1 * i, g.random() < .4)
        leaf(q, a + .12, .9, True)
        for j in range(int(g.integers(5, 9)) if g.random() < .8 else 0):      # a bunch of berries beside its tip
            b = a + .9 + g.normal(0, .55)
            p = q + np.array([np.cos(b), -np.sin(b)]) * g.uniform(.05, .15)
            todo.append((.97, 'line', q, p, .003))
            kind = ((.10, .05, .09), (.10, .05, .09), (.42, .06, .07), (.30, .34, .12))[g.integers(4)]
            for o in range(7):                                 # each is a heap of small ones
                c = p + (np.array([np.cos(o * 1.047), np.sin(o * 1.047)]) * .0085 if o < 6 else 0)
                todo.append((.98 + .001 * o, kind, c, None, .0070))
    _sheet(path, _leaves(SCANS.replace('scans/leaves_beech', 'scans-autumn/LeafSet015'), .3), ([.215, .300, .110], [.40, .20, .10]), 1.5, (.80, .98), cane)


def oak(path):
    _sheet(path, _leaves(SCANS.replace('beech', 'oak-green'), 1., (1, 2)), ([.262, .348, .112], [.39, .39, .12]), 1.35, (.80, 1.), _tufts)


def _tufts(g, todo, small):
    """an oak carries its leaves in bunches: short crooked twigs, and at each end five to eight leaves that spread like an open hand. Between the bunches one sees through"""
    one = .185 if small else .126

    def bunch(p, a, z):
        m = int(g.integers(5, 8))
        for i in range(m):
            t = (i + g.uniform(.2, .8)) / m * 2 - 1
            b = a + t * 1.75
            todo.append((z + .25 * abs(t) * g.random(), 'leaf', p - np.array([np.cos(a), -np.sin(a)]) * one * .16 * abs(t), b, one * g.uniform(.80, 1.16) * (1 - .18 * abs(t))))

    def twig(p, a, long, thick, deep):
        many = 3 if deep else (4 if small else 6)
        q = np.array(p)
        side = 1 if g.random() < .5 else -1
        for i in range(many):
            side = -side
            b = a + side * g.uniform(.14, .34)                  # crooked at every bud
            n = q + np.array([np.cos(b), -np.sin(b)]) * long / many * g.uniform(.85, 1.15)
            todo.append((.05 if deep else .02, 'line', q, n, thick * (1 - .6 * i / many)))
            q = n
            t = (i + 1) / many
            if deep == 0 and i < many - 1:
                far = .36 * np.interp(t, [0, .2, .5, .8, 1], [.55, .95, 1., .75, .4]) * g.uniform(.8, 1.1)
                if g.random() < .92:
                    twig(q, a + side * g.uniform(.75, 1.15), max(far - one * .8, .05), thick * .6, 1)
                if g.random() < .5:
                    bunch(q + np.array([np.cos(a - side * 1.1), -np.sin(a - side * 1.1)]) * .05, a - side * 1.1, .15)
            elif deep and g.random() < .35:
                todo.append((.2, 'leaf', q, a - side * g.uniform(.7, 1.2), one * .85))
        bunch(q, a, .45 + .3 * g.random())
    twig((.5, 1.0), np.pi / 2 + g.normal(0, .05), .70 if small else .84, .011, 0)

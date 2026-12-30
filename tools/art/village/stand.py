"""What stands close together in the village's fields and meadows: one picture of 8 x 4 plants (game/assets/village/stand.png), drawn dot by dot, and the table of what grows in
which kind of field. The game lays them out round the eye with game/village/carpet.gdshader. Drawn the way the meadow and the flower hills draw theirs (tools/art/lands).
    python stand.py OUT.png [LOOK.png]"""
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

DOTS, WIDE, TALL = 128, 8, 4
# kinds of field, in the order of KINDS: height and width in metres, how much of the ground it covers, how many of them flower | its pictures: two plain ones, two with flowers | how its colour is turned
GROWS = dict(none=((.1, .3, 0, 0), (0, 0, 0, 0), (1, 1, 1)),
             lawn=((.19, .50, 1., .10), (0, 1, 28, 17), (1.0, .95, .98)),
             pasture=((.29, .54, 1., .10), (2, 3, 15, 28), (1.0, .95, .96)),
             hay=((.62, .66, .97, .34), (4, 5, 14, 16), (.98, .96, .88)),
             mown=((.16, .48, .85, .0), (10, 0, 0, 0), (1.02, .98, .86)),
             wheat=((.98, .60, 1., .025), (8, 9, 13, 12), (.92, .88, .84)),
             stubble=((.21, .46, .90, .0), (10, 11, 11, 11), (.94, .90, .84)),
             verge=((.52, .60, .95, .26), (6, 4, 19, 14), (.94, .96, .88)),
             bank=((.95, .56, .90, .16), (21, 23, 22, 20), (.92, .95, .88)),
             wood=((.24, .52, .55, .0), (27, 26, 26, 26), (.88, .90, .84)),
             lavender=((.62, .62, 1., 1.), (24, 25, 24, 25), (.95, .93, .97)),
             orchard=((.30, .54, .96, .20), (2, 0, 15, 17), (.98, 1.0, .90)),
             damp=((.58, .60, .97, .24), (6, 23, 20, 18), (.92, .97, .88)),
             margin=((.60, .58, .95, .55), (5, 7, 12, 13), (1., .95, .88)),
             weeds=((.26, .46, .45, .10), (29, 0, 15, 28), (.95, .98, .90)),
             dry=((.44, .54, .85, .10), (7, 5, 18, 16), (.98, .94, .86)))
KINDS = list(GROWS)


def f4(c, k=1.):
    return tuple(int(v) for v in np.clip(np.array(c, float) * k, 0, 255)) + (255,)


def line(d, a, b, c, w=1):
    d.line([tuple(a), tuple(b)], fill=f4(c), width=w)


def blades(tones, many=34, tall=.8, bend=.34, heads=None, spread=.44, share=.45, loose=0., foot=.46, broad=0):
    """grass over the whole width of a card. heads: the colours of its seeds, loose: how far they stand apart"""
    def draw(d, n, g):
        for k in range(many):
            x = n * (.5 + g.uniform(-spread, spread))
            h, lean = n * tall * g.uniform(.5, 1), g.normal(0, bend)
            p, t = np.array([x, n - 1.]), np.array(tones[g.integers(len(tones))], float)
            seeds = heads and g.random() < share
            if seeds:
                h, lean = n * min(tall * g.uniform(.95, 1.25), .97), lean * .5
            for i in range(12):
                f = (i + 1) / 12
                q = np.array([x + lean * n * .4 * f * f, n - 1 - h * f * (1 - .14 * abs(lean) * f)])
                line(d, p, q, t * (foot + (1.05 - foot) * f), (2 if i < 6 and not seeds else 1) + (broad if i < 9 else 0))
                p = q
            if seeds:
                c = np.array(heads[g.integers(len(heads))], float)
                for i in range(9 if loose else 7):
                    y, w = i * (1.9 if loose else 1.4), loose * (.35 + .65 * i / 9) if loose else .9
                    a = p + [g.uniform(-w, w), y - 3]
                    line(d, a, a + [g.uniform(-1.4, 1.4), 1.6], c * g.uniform(.85, 1.1))
    return draw


def ears(tones, straw, many=17, tall=.95, bow=.5):
    """stalks with their ears, which bow a little"""
    def draw(d, n, g):
        for k in range(many):
            x = n * (.06 + .88 * (k + g.random()) / many)
            h, way = n * tall * g.uniform(.76, 1.), g.normal(0, .10)
            p, t = np.array([x, n - 1.]), np.array(straw[g.integers(len(straw))], float)
            for i in range(14):
                f = (i + 1) / 14
                q = np.array([x + way * n * .30 * f * f, n - 1 - h * f])
                line(d, p, q, t * (.42 + .62 * f), 2 if i < 8 else 1)
                p = q
            if g.random() < .5:                              # a dry leaf
                a, s = np.array([x + way * n * .1, n - 1 - h * g.uniform(.3, .6)]), g.choice([-1, 1])
                line(d, a, a + [s * 6, -7], t * .82)
                line(d, a + [s * 6, -7], a + [s * 11, -1], t * .74)
            c, s, v = np.array(tones[g.integers(len(tones))], float) * g.uniform(.86, 1.1), 1 if way > 0 else -1, np.array([way * .6, -1.])
            for i in range(15):
                v = v + np.array([s * bow * .11, .012 * bow * i])
                v = v / np.linalg.norm(v)
                p = p + v * 1.15
                w = 2.5 * np.sin(np.pi * min((i + 2) / 17.5, 1)) ** .6 + .3
                e = np.array([-v[1], v[0]])
                line(d, p - e * w, p + e * w, c * (.80 + .28 * ((i // 2) % 2)))
    return draw


def herbs(tones, many=44, tall=.5):
    """round leaves on short stalks: clover, nettles and what else lies low"""
    def draw(d, n, g):
        for _ in range(many):
            x, h = n * g.uniform(.04, .96), n * tall * g.uniform(.3, 1)
            e = np.array([x + g.normal(0, 7), n - h])
            t = np.array(tones[g.integers(len(tones))], float) * (.62 + .45 * h / n / tall)
            line(d, (x, n - 1), e, t * .7)
            r = g.uniform(2.6, 4.6)
            d.ellipse([e[0] - r * 1.3, e[1] - r * .7, e[0] + r * 1.3, e[1] + r * .7], fill=f4(t))
            d.ellipse([e[0] - r * .7, e[1] - r * .45, e[0] + r * .9, e[1] + r * .1], fill=f4(t, 1.13))
    return draw


def bloomer(heads, stem, leaf, kind, tall=.85, many=7, size=1., grass=16, under=.55, back=None):
    """flowers on their stalks with grass at their feet. No flower has petals one could count: a cup, a plate, a ball, a cloud"""
    def draw(d, n, g):
        (back or blades([leaf, tuple(v * .82 for v in leaf), tuple(v * 1.12 for v in leaf)], grass, tall * under, .32))(d, n, g)
        for i in range(many):
            x, h = n * (.10 + .80 * (i + g.random()) / many), n * tall * g.uniform(.60, 1)
            e = np.array([np.clip(x + g.normal(0, .06) * n, 9, n - 9), max(n - h, 9.)])
            m = (np.array([x, n - 1.]) + e) / 2 + [g.normal(0, 3), 0]
            line(d, (x, n - 1), m, np.array(stem) * .7)
            line(d, m, e, stem)
            c, s = np.array(heads[g.integers(len(heads))], float) * g.uniform(.9, 1.06), size * g.uniform(.82, 1.18)
            q = lambda x0, y0, x1, y1, k, c_=None: d.ellipse([e[0] + x0, e[1] + y0, e[0] + x1, e[1] + y1], fill=f4(c if c_ is None else c_, k))
            if kind == 'cup':                                  # poppies: a wide bowl, dark within, one side in the light
                r = 6.0 * s
                q(-r, -r * .55, r, r * .85, .70), q(-r * .98, -r * .78, r * .5, r * .5, .98), q(-r * .1, -r * .62, r, r * .38, 1.10), q(-r * .34, -r * .30, r * .30, r * .16, .30)
            elif kind == 'disc':
                r, flat = 5.2 * s, g.uniform(.45, .85)
                q(-r, -r * flat, r, r * flat, 1.), q(-r * .72, r * flat * .15, r * .72, r * flat * .95, .80), q(-r * .42, -r * flat * .55, r * .42, r * flat * .34, 1., (176, 132, 44))
            elif kind == 'spike':
                for k in range(20):
                    o = e + [g.normal(0, .4) + (k % 3 - 1) * 2.1 * size * (.35 + .65 * k / 20), k * 1.85 * size - 6]
                    d.ellipse([o[0] - 1.9 * size, o[1] - 1.5, o[0] + 1.9 * size, o[1] + 1.6], fill=f4(c, (.72, 1.12, .92)[k % 3] * g.uniform(.9, 1.08)))
            elif kind == 'ball':
                r = 3.8 * s
                q(-r, -r, r, r * .85, .96), q(-r * .8, -r * .05, r * .8, r, .68), q(-r * .6, -r * .8, r * .3, 0, 1.12)
            elif kind == 'tuft':                               # cornflowers: a small ragged brush
                r = 4.8 * s
                for k in range(15):
                    a = g.uniform(-np.pi, 0) + g.normal(0, .15)
                    line(d, e, e + np.array([np.cos(a), np.sin(a) * .75]) * r * g.uniform(.6, 1), c * g.uniform(.72, 1.12))
                line(d, e, e + [0, 3], np.array(stem) * .7, 2)
            elif kind in ('umbel', 'cloud'):
                w = (8.5 if kind == 'umbel' else 7.) * s
                for k in range(5):
                    line(d, e + [0, 6], e + [w * (k / 2 - 1) * .8, 0 if kind == 'umbel' else g.uniform(-3, 4)], stem)
                for k in range(30):
                    o = e + ([g.uniform(-w, w), -abs(g.normal(0, 2.0))] if kind == 'umbel' else [g.normal(0, w * .5), g.normal(0, 4.4)])
                    d.ellipse([o[0] - 1.4, o[1] - 1.1, o[0] + 1.4, o[1] + 1.1], fill=f4(c, g.uniform(.76, 1.05)))
            elif kind == 'flag':                               # an iris: one leaf stands, two hang
                q(-2.6 * s, -9 * s, 2.6 * s, 0, 1.08)
                for k in (-1, 1):
                    q(k * 3.8 * s - 2.8, -1, k * 3.8 * s + 2.8, 6.4 * s, .84 + .06 * k)
    return draw


def lavender(tall, many, tones):
    """a round bush: grey leaves below, over them many thin stalks, each with its slim spike"""
    def draw(d, n, g):
        blades([(98, 112, 84), (82, 98, 72), (112, 124, 94)], 46, .44, .55, spread=.36, foot=.40)(d, n, g)
        for i in np.argsort(g.random(many)):
            u = (i + .5) / many * 2 - 1
            h = n * tall * (1 - .26 * u * u) * g.uniform(.80, 1.)
            a, e = np.array([n * (.5 + .20 * u), n * .78]), np.array([n * (.5 + .43 * u) + g.normal(0, 2), n - h])
            line(d, a, e, (104, 116, 88))
            v = (a - e) / np.linalg.norm(a - e)
            c = np.array(tones[g.integers(len(tones))], float) * g.uniform(.84, 1.08)
            for k in range(9):                                 # whorls one over the other, slimmer at the tip
                o, w = e + v * k * 2.1, 1.1 + 1.3 * np.sin(np.pi * min((k + 1.6) / 9, 1))
                d.ellipse([o[0] - w, o[1] - 1.1, o[0] + w, o[1] + 1.2], fill=f4(c, (1.10, .82)[k % 2] * (1.06 - .02 * k)))
    return draw


def sheet():
    out, g = np.zeros((TALL * DOTS, WIDE * DOTS, 4), np.uint8), np.random.default_rng(8)
    lawn = [(96, 116, 56), (80, 102, 48), (110, 126, 64), (72, 92, 44), (120, 130, 74)]
    graze = [(104, 120, 60), (88, 106, 52), (118, 130, 72), (78, 96, 48), (132, 134, 82)]
    hay = [(130, 128, 70), (112, 114, 62), (146, 140, 80), (98, 106, 56), (154, 144, 88)]
    straw = [(172, 146, 90), (154, 128, 78), (184, 158, 102), (138, 116, 72)]
    lush = [(78, 104, 48), (66, 90, 42), (92, 116, 58), (84, 98, 46)]
    violet = [(112, 92, 156), (98, 78, 142), (128, 108, 170), (92, 76, 132)]
    of = [blades(lawn, 52, .80, .80, foot=.52), herbs([(84, 110, 54), (74, 98, 48), (96, 120, 64)], 60, .78),
          blades(graze, 46, .72, .60), blades(graze, 38, .72, .48, [(158, 146, 106), (146, 130, 94)], loose=2.),
          blades(hay, 40, .74, .36, [(150, 116, 96), (138, 106, 90), (164, 134, 106)], loose=3., share=.44), blades(hay, 36, .80, .30, [(170, 148, 100), (154, 132, 92)], share=.5),
          blades(lush, 34, .84, .46, [(150, 146, 98)], share=.22, loose=2., broad=1), blades([(150, 130, 78), (132, 116, 70), (164, 142, 90), (120, 112, 64)], 40, .78, .46, [(168, 146, 98)], loose=3.),
          ears([(190, 150, 82), (176, 134, 68), (200, 162, 96), (164, 124, 62)], [(162, 132, 74), (146, 118, 68), (172, 142, 84)], 19, .97), ears([(190, 150, 82), (176, 134, 68), (200, 162, 96)], [(162, 132, 74), (146, 118, 68)], 17, .90, .8),
          blades(straw, 40, .74, .12, foot=.60), lambda d, n, g: (blades(straw, 30, .66, .14, foot=.6)(d, n, g), blades(lawn, 14, .55, .7)(d, n, g)),
          bloomer([(166, 52, 38), (150, 44, 34), (178, 66, 46)], (112, 118, 62), (120, 122, 66), 'cup', .92, 6, 1.), bloomer([(80, 94, 156), (92, 106, 168), (70, 82, 140)], (108, 118, 70), (124, 122, 68), 'tuft', .90, 7, 1.),
          bloomer([(206, 202, 186), (194, 190, 172)], (114, 124, 66), (108, 118, 60), 'disc', .92, 7, .95, 20), bloomer([(190, 152, 50), (178, 140, 44)], (108, 120, 60), (100, 116, 56), 'disc', .84, 8, .62, 24),
          bloomer([(136, 80, 116), (120, 70, 106), (150, 94, 126)], (106, 114, 62), (110, 118, 60), 'ball', .86, 7, 1., 20), bloomer([(160, 106, 110), (172, 122, 122), (186, 178, 160)], (96, 114, 56), (88, 108, 50), 'ball', .74, 8, .9, 30, .8),
          bloomer([(136, 72, 52), (122, 64, 48), (150, 88, 62)], (124, 104, 62), (110, 118, 60), 'spike', .96, 4, .8, 20), bloomer([(192, 188, 168), (180, 176, 154)], (100, 118, 60), (84, 106, 50), 'umbel', .97, 5, 1., 22),
          bloomer([(196, 184, 146), (184, 172, 134)], (94, 110, 60), (74, 98, 50), 'cloud', .96, 5, 1., 24), blades([(84, 108, 60), (68, 94, 54), (100, 122, 70), (118, 120, 72)], 26, .97, .22, [(108, 80, 58), (122, 92, 66)], share=.40, loose=2.2, broad=1),
          bloomer([(188, 152, 52), (176, 138, 46)], (88, 110, 60), (74, 102, 56), 'flag', .92, 4, .95, 20, .8), blades([(70, 94, 46), (58, 80, 42), (88, 108, 56), (104, 112, 62)], 34, .80, .60),
          lavender(.96, 26, violet), lavender(.90, 22, violet), herbs([(66, 88, 44), (56, 76, 38), (80, 98, 50)], 46, .7), blades([(86, 98, 50), (70, 84, 44), (102, 108, 60), (122, 112, 68)], 30, .80, .62),
          bloomer([(204, 200, 186), (194, 190, 174)], (96, 116, 58), (88, 108, 52), 'disc', .78, 9, .62, 40, .9), herbs([(72, 100, 50), (60, 86, 44), (86, 112, 58)], 40, .9), blades(lush, 30, .8, .5), blades(hay, 30, .8, .5)]
    for k, draw in enumerate(of):
        im = Image.new('RGBA', (DOTS, DOTS))
        draw(ImageDraw.Draw(im), DOTS, g)
        a = np.asarray(im).astype(float)
        a[..., :3] *= 1 + .10 * g.standard_normal(a.shape[:2])[..., None]
        c = np.clip(a, 0, 255).astype(np.uint8)
        near = ndimage.distance_transform_edt(c[..., 3] < 100, return_distances=False, return_indices=True)
        c[..., :3] = c[..., :3][near[0], near[1]]                # colour under the holes, so that no small copy gets a dark rim
        i, j = k % WIDE, k // WIDE
        out[j * DOTS:(j + 1) * DOTS, i * DOTS:(i + 1) * DOTS] = c
    return out


def afar(a):
    """the colour each kind of field has from far away (0 to 1, as the screen shows it)"""
    out = []
    for (tall, _, cover, bloom), looks, hue in GROWS.values():
        cells = [a[(k // WIDE) * DOTS:(k // WIDE + 1) * DOTS, (k % WIDE) * DOTS:(k % WIDE + 1) * DOTS].astype(float) for k in looks]
        up = [((c[:80, :, :3] / 255) ** 2.2)[c[:80, :, 3] > 100].mean(0) for c in cells]      # one looks onto their upper halves
        m = (up[0] + up[1]) / 2 * (1 - bloom) + (up[2] + up[3]) / 2 * bloom
        out.append(m ** (1 / 2.2) * hue)                         # as the screen shows it: the game reckons its light with these numbers
    return np.array(out)


if __name__ == '__main__':
    a = sheet()
    Image.fromarray(a, 'RGBA').save(sys.argv[1], optimize=True)
    if len(sys.argv) > 2:
        b = Image.new('RGBA', (WIDE * DOTS, TALL * DOTS), (66, 70, 44, 255))
        b.alpha_composite(Image.fromarray(a, 'RGBA'))
        b.convert('RGB').resize((2048, 1024), 0).save(sys.argv[2])
    print(np.round(afar(a) * 255).astype(int).tolist())

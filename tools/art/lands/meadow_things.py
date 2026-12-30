"""What stands in the farm meadow: an oak a thousand years old and hollow, field trees, willows, hedges, walls of honey-coloured stone, hay,
woven hurdles, the slabs over the brook. And the pictures of all that grows: ears, grasses and field flowers, drawn dot by dot."""
import numpy as np
from PIL import Image

from landbuild import _cross
from landkit import carve, nooks, noise, smin, step, unit
from plants import Cards, Sheet, _line, seg

SCANS = '/mnt/project-files/cc0/scans'


# ------------------------------------------------------------ what grows, one picture for each: 8 x 4 cells of 128 dots
def ears(tones, straw, many=17, tall=.95, bow=.5, beard=0., ear=15, lean=.10):
    """stalks with their ears: wheat bows a little, barley hangs and has long beards"""
    def draw(d, n, g):
        for k in range(many):
            x = n * (.06 + .88 * (k + g.random()) / many)
            h = n * tall * g.uniform(.76, 1.)
            way = g.normal(0, lean)
            p = np.array([x, n - 1.])
            t = np.array(straw[g.integers(len(straw))], float)
            m = 14
            for i in range(m):
                f = (i + 1) / m
                q = np.array([x + way * n * .30 * f * f, n - 1 - h * f])
                _line(d, p, q, t * (.42 + .62 * f), 2 if i < 8 else 1)
                p = q
            if g.random() < .5:                              # a dry leaf
                a = np.array([x + way * n * .1, n - 1 - h * g.uniform(.3, .6)])
                s = g.choice([-1, 1])
                _line(d, a, a + [s * 6, -7], t * .82)
                _line(d, a + [s * 6, -7], a + [s * 11, -1], t * .74)
            c = np.array(tones[g.integers(len(tones))], float) * g.uniform(.86, 1.1)
            s = 1 if way > 0 else -1
            v = np.array([way * .6, -1.])
            for i in range(ear):
                v = v + np.array([s * bow * .11, .012 * bow * i])
                v = v / np.linalg.norm(v)
                p = p + v * 1.15
                w = 2.5 * np.sin(np.pi * min((i + 2) / (ear + 2.5), 1)) ** .6 + .3
                e = np.array([-v[1], v[0]])
                k_ = .80 + .28 * ((i // 2) % 2)
                _line(d, p - e * w, p + e * w, np.clip(c * k_, 0, 255), 1)
                if beard and i % 2 == 0:
                    for q_ in (-1, 1):
                        _line(d, p + e * q_ * w, p + e * q_ * (w + 2.5) + v * beard, np.clip(c * .98, 0, 255), 1)
    return draw


def blades(tones, many=34, tall=.8, bend=.34, heads=None, spread=.40, share=.5, panicle=0, foot=.46):
    """grass over the whole width of the card, so that many cards close to one stand. heads: colours of its seeds, panicle: how loose they are"""
    def draw(d, n, g):
        for k in range(many):
            x = n * (.5 + g.uniform(-spread, spread))
            h = n * tall * g.uniform(.5, 1)
            lean = g.normal(0, bend)
            p = np.array([x, n - 1.])
            t = np.array(tones[g.integers(len(tones))], float)
            seeds = heads and g.random() < share
            if seeds:
                h, lean = n * min(tall * g.uniform(.95, 1.25), .97), lean * .5
            for i in range(12):
                f = (i + 1) / 12
                q = np.array([x + lean * n * .4 * f * f, n - 1 - h * f * (1 - .14 * abs(lean) * f)])
                _line(d, p, q, t * (foot + (1.05 - foot) * f), 2 if i < 6 and not seeds else 1)
                p = q
            if seeds:
                c = np.array(heads[g.integers(len(heads))], float)
                m = 9 if panicle else 7
                for i in range(m):
                    y = i * (1.9 if panicle else 1.4)
                    w = panicle * (.35 + .65 * i / m) if panicle else .9
                    a = p + [g.uniform(-w, w), y - 3]
                    _line(d, a, a + [g.uniform(-1.4, 1.4), 1.6], np.clip(c * g.uniform(.85, 1.1), 0, 255), 1)
    return draw


def field_flowers(heads, stem, leaf, tall=.8, many=7, kind='disc', size=1., grass=14):
    """flowers with some grass at their feet. disc: white or yellow round ones with a middle, cup: poppies, ball: clover and knapweed, tuft: cornflowers, umbel, flag, spike"""
    def draw(d, n, g):
        blades([leaf, tuple(int(v * .84) for v in leaf)], grass, tall * .55, .3)(d, n, g)
        for i in range(many):
            x = n * (.12 + .76 * (i + g.random()) / many)
            h = n * tall * g.uniform(.62, 1)
            e = np.array([x + g.normal(0, .07) * n, n - h])
            m = (np.array([x, n - 1.]) + e) / 2 + [g.normal(0, 3), 0]
            _line(d, (x, n - 1), m, np.array(stem) * .7, 1)
            _line(d, m, e, stem, 1)
            c = np.array(heads[g.integers(len(heads))], float) * g.uniform(.9, 1.06)
            f = lambda c_, k=1.: tuple(int(v) for v in np.clip(np.array(c_, float) * k, 0, 255)) + (255,)
            if kind == 'disc':
                r = 5.2 * size * g.uniform(.8, 1.15)
                flat = g.uniform(.45, .85)
                d.ellipse([e[0] - r, e[1] - r * flat, e[0] + r, e[1] + r * flat], fill=f(c))
                d.ellipse([e[0] - r * .7, e[1] + r * flat * .2, e[0] + r * .7, e[1] + r * flat * .95], fill=f(c, .82))
                d.ellipse([e[0] - r * .42, e[1] - r * flat * .5, e[0] + r * .42, e[1] + r * flat * .36], fill=f((196, 150, 48)))
            elif kind == 'cup':
                r = 5.4 * size * g.uniform(.8, 1.2)
                d.ellipse([e[0] - r, e[1] - r * .55, e[0] + r, e[1] + r * .85], fill=f(c, .74))
                d.ellipse([e[0] - r * .98, e[1] - r * .75, e[0] + r * .55, e[1] + r * .5], fill=f(c))
                d.ellipse([e[0] - r * .1, e[1] - r * .6, e[0] + r, e[1] + r * .4], fill=f(c, 1.1))
                d.ellipse([e[0] - r * .3, e[1] - r * .25, e[0] + r * .3, e[1] + r * .2], fill=f(c, .34))
            elif kind == 'ball':
                r = 3.5 * size * g.uniform(.8, 1.2)
                d.ellipse([e[0] - r, e[1] - r, e[0] + r, e[1] + r * .8], fill=f(c))
                d.ellipse([e[0] - r * .8, e[1] - r * .1, e[0] + r * .8, e[1] + r], fill=f(c, .70))
                _line(d, e + [0, r], e + [0, r + 2], np.array(stem) * .7, 2)
            elif kind == 'tuft':
                r = 4.6 * size * g.uniform(.8, 1.15)
                for k in range(15):
                    a = g.uniform(-np.pi, 0) + g.normal(0, .15)
                    q = e + np.array([np.cos(a), np.sin(a) * .75]) * r * g.uniform(.6, 1)
                    _line(d, e, q, np.clip(c * g.uniform(.72, 1.12), 0, 255), 1)
                _line(d, e, e + [0, 3], np.array(stem) * .7, 2)
            elif kind == 'umbel':
                w = 8.5 * size * g.uniform(.8, 1.25)
                for k in range(5):
                    _line(d, e + [0, 6], e + [w * (k / 2 - 1) * .8, 0], stem)
                for k in range(30):
                    q = e + [g.uniform(-w, w), -abs(g.normal(0, 2.0))]
                    d.ellipse([q[0] - 1.4, q[1] - 1.1, q[0] + 1.4, q[1] + 1.1], fill=f(c, g.uniform(.80, 1.05)))
            elif kind == 'spike':
                for k in range(18):
                    q = e + [g.normal(0, 1.8 * (1 - k / 26)), k * 1.9 - 5]
                    d.ellipse([q[0] - 1.8, q[1] - 1.4, q[0] + 1.8, q[1] + 1.4], fill=f(c, g.uniform(.72, 1.12)))
            elif kind == 'flag':
                d.ellipse([e[0] - 2.4 * size, e[1] - 8 * size, e[0] + 2.4 * size, e[1]], fill=f(c, 1.05))
                for k in (-1, 1):                              # one leaf stands, two hang: an iris, and never a star
                    d.ellipse([e[0] + k * 3.6 * size - 2.6, e[1] - 1, e[0] + k * 3.6 * size + 2.6, e[1] + 6 * size], fill=f(c, .86 + .05 * k))
    return draw


def stand_sheet():
    s = Sheet(8, 4, 128, 5)
    gold = [(198, 156, 84), (184, 140, 70), (208, 170, 100), (172, 130, 64), (192, 148, 74)]
    straw = [(168, 136, 74), (150, 122, 68), (178, 148, 86), (142, 122, 66)]
    s.cell(0, 0, ears(gold, straw, 19, .97))
    s.cell(1, 0, ears(gold, straw, 17, .90, .8))
    pale = [(188, 172, 116), (176, 158, 100), (198, 184, 130), (166, 154, 98)]
    s.cell(2, 0, ears(pale, [(150, 142, 84), (138, 134, 78), (162, 150, 92)], 19, .80, 1.5, 9, 12, .16))
    s.cell(3, 0, ears(pale, [(150, 142, 84), (138, 134, 78), (162, 150, 92)], 17, .86, 1.7, 9, 12, .18))
    s.cell(4, 0, field_flowers([(110, 130, 170), (98, 118, 158), (126, 144, 180)], (104, 122, 70), (98, 118, 66), .92, 15, 'disc', .52, 26))
    s.cell(5, 0, blades([(74, 98, 50), (60, 82, 44), (88, 110, 56), (66, 90, 46)], 30, .92, .42, [(196, 190, 178), (92, 70, 84)], .42, .22, 0))
    s.cell(6, 0, field_flowers([(174, 58, 40), (158, 48, 36), (186, 72, 48)], (112, 120, 62), (120, 124, 66), .92, 6, 'cup', 1., 12))
    s.cell(7, 0, field_flowers([(78, 96, 158), (92, 108, 170), (68, 84, 142)], (108, 118, 70), (120, 122, 68), .88, 7, 'tuft', 1., 12))
    hay = [(132, 130, 70), (114, 116, 62), (148, 142, 80), (100, 108, 56), (156, 146, 88)]
    s.cell(0, 1, blades(hay, 40, .74, .34, [(150, 112, 92), (138, 104, 88), (166, 132, 104)], .44, .55, 3))
    s.cell(1, 1, blades(hay, 36, .80, .30, [(172, 150, 100), (156, 134, 92)], .44, .5, 0))
    green = [(104, 118, 58), (88, 104, 50), (120, 130, 66), (76, 94, 46)]
    s.cell(2, 1, blades(green, 44, .66, .42, [(156, 146, 100)], .44, .2, 2))
    s.cell(3, 1, field_flowers([(214, 210, 196), (204, 200, 184)], (116, 126, 66), (112, 122, 60), .90, 7, 'disc', 1., 18))
    s.cell(4, 1, field_flowers([(204, 166, 52), (192, 152, 44)], (110, 122, 60), (106, 118, 56), .80, 9, 'disc', .62, 18))
    s.cell(5, 1, field_flowers([(140, 82, 118), (124, 72, 108), (154, 96, 128)], (108, 116, 62), (110, 118, 60), .84, 7, 'ball', 1.05, 16))
    s.cell(6, 1, field_flowers([(166, 106, 112), (178, 124, 126)], (100, 116, 58), (92, 112, 52), .56, 9, 'ball', 1., 20))
    s.cell(7, 1, field_flowers([(142, 72, 50), (128, 64, 46), (156, 88, 60)], (126, 104, 60), (108, 118, 58), .96, 5, 'spike', .9, 14))
    graze = [(104, 122, 62), (88, 108, 52), (118, 132, 72), (78, 98, 48), (128, 136, 80)]
    s.cell(0, 2, blades(graze, 44, .56, .55, None, .45))
    s.cell(1, 2, blades(graze, 38, .72, .48, [(160, 148, 106)], .42, .18, 2))
    s.cell(2, 2, blades([(168, 142, 86), (150, 124, 74), (180, 154, 98)], 34, .62, .10, None, .46, foot=.6))
    s.cell(3, 2, field_flowers([(196, 190, 168), (184, 178, 154)], (104, 122, 62), (92, 112, 54), .97, 4, 'umbel', 1., 16))
    s.cell(4, 2, field_flowers([(202, 186, 142), (190, 172, 128)], (96, 112, 60), (74, 98, 50), .96, 5, 'umbel', .8, 20))
    s.cell(5, 2, blades([(80, 108, 60), (66, 94, 54), (96, 122, 70), (74, 100, 52)], 26, .97, .22, [(112, 80, 56)], .40, .28, 0))
    s.cell(6, 2, field_flowers([(200, 160, 48), (188, 146, 42)], (90, 112, 60), (74, 104, 58), .94, 4, 'flag', 1., 20))
    s.cell(7, 2, blades([(150, 130, 78), (132, 116, 70), (164, 142, 90), (120, 112, 64)], 40, .74, .5, [(170, 146, 98)], .44, .4, 3, foot=.55))
    s.cell(0, 3, field_flowers([(116, 74, 128), (104, 66, 116)], (96, 108, 66), (84, 102, 56), .94, 4, 'ball', 1.3, 14))
    s.cell(1, 3, blades([(70, 94, 44), (58, 80, 40), (84, 106, 52)], 26, .74, .62, None, .40))
    s.cell(2, 3, field_flowers([(206, 192, 170), (196, 180, 156)], (92, 108, 60), (74, 98, 48), .86, 8, 'spike', .8, 18))
    s.cell(3, 3, blades([(150, 130, 78), (132, 116, 68), (166, 146, 92), (138, 128, 74)], 42, .92, .30, None, .44, foot=.70))
    return s.done()


def leaf_sheet():
    s = Sheet(4, 2)

    def leaf_clump(*a, **k):                                   # full in the middle, too
        from plants import leaf_clump as one
        top, low = one(*a, **k), one(*a, **{**k, 'spread': k['spread'] * .55, 'many': k['many'] // 2, 'bright': tuple(v * .82 for v in k['bright'])})
        return np.where(top[..., 3:] > 0, top, low)
    s.paste(0, 0, leaf_clump(SCANS, 'leaves_oak-green', 2, many=78, sat=.62, bright=(.26, .60), tint=(.96, 1., .60), size=.17, spread=.42))
    s.paste(1, 0, leaf_clump(SCANS, 'leaves_oak-green', 7, many=60, sat=.60, bright=(.32, .70), tint=(1., 1., .58), size=.17, spread=.42))
    s.paste(2, 0, leaf_clump(SCANS, 'leaves_beech', 1, many=90, sat=.52, bright=(.24, .58), tint=(.90, 1., .62), size=.13, spread=.43))
    s.paste(3, 0, leaf_clump(SCANS, 'leaves_beech', 3, many=74, sat=.50, bright=(.30, .68), tint=(.96, 1., .60), size=.13, spread=.42))

    def withy(d, n, g):                                        # a willow's long thin leaves on hanging twigs
        for k in range(9):
            p = np.array([n * (.12 + .76 * (k + g.random()) / 9), g.uniform(0, 10)])
            v = np.array([g.normal(0, .16), 1.])
            for i in range(int(n * g.uniform(.55, .92) / 2.6)):
                q = p + v * 2.6
                _line(d, p, q, (98, 92, 58))
                for s_ in (-1, 1):
                    c = np.array([(128, 140, 98), (108, 122, 80), (146, 154, 114), (92, 108, 70)][g.integers(4)], float)
                    _line(d, q, q + [s_ * g.uniform(3, 6), g.uniform(4, 7)], c)
                p = q
    s.cell(0, 1, withy)
    s.cell(1, 1, withy)
    s.paste(2, 1, leaf_clump(SCANS, 'leaves_beech', 5, many=130, sat=.46, bright=(.20, .54), tint=(.88, 1., .62), size=.09, spread=.44))
    thorn = leaf_clump(SCANS, 'leaves_beech', 6, many=120, sat=.46, bright=(.22, .56), tint=(.88, 1., .64), size=.09, spread=.43).copy()
    g = np.random.default_rng(3)                               # the same with dog roses in it: pale round blots
    on = np.argwhere(thorn[..., 3] > 0)
    for y, x in on[g.choice(len(on), 9, replace=False)]:
        yy, xx = np.mgrid[:128, :128]
        r = np.hypot(yy - y, xx - x)
        m = (r < 3.4) & (thorn[..., 3] > 0)
        thorn[m, :3] = (206, 168, 164)
        thorn[(r < 1.3) & (thorn[..., 3] > 0), :3] = (190, 160, 92)
    s.paste(3, 1, thorn)
    return s, s.done()


# ------------------------------------------------------------ trees
def crown(heaps, mid, reach, boxes, cards, card, seed, flat=.62, hang=0.):
    """leaves in round heaps; hang: they hang down like a willow's"""
    g = np.random.default_rng(seed)
    k = Cards()
    reach = np.asarray(reach, float)
    for c0, r in heaps:
        for j in range(cards):
            y = 1 - 1.75 * (j + .5) / cards
            a = j * 2.39996 + g.random() * .5
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y, np.sin(a) * q])
            at = c0 + d * r * np.array([1, flat, 1]) * g.uniform(.72, 1.05)
            out = unit(d + unit((at - mid) / reach) * .8)
            deep = np.clip(np.linalg.norm((at - mid) / reach), 0, 1)
            open_ = np.clip(.22 + .66 * deep ** 1.6 + .26 * d[1], .13, 1)
            s = card * g.uniform(.75, 1.15) * .5
            if hang:
                e = unit(np.cross([0, 1, 0], d + g.normal(0, .3, 3))) * s * .8
                down = np.array([d[0] * .25, -1, d[2] * .25]) * s * 2 * hang * g.uniform(.55, 1.45)
                k.hang(at + [0, s * .6, 0], e, down, boxes[g.integers(len(boxes))], face=unit(out + [0, .35, 0]), col=(open_ * .8, 1., 0, 1), top=(open_, .1, 0, 1))
                continue
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            e = unit(e + out * g.normal(0, .35))
            k.add(at - w * s, e * s, w * s * 2, boxes[g.integers(len(boxes))], face=unit(out + [0, .35, 0]), col=(open_, .5, 0, 1))
    return k.got()


def wood_of(sticks, seed, trunk, lo, hi, cell, off, mossy=3., cut=None):
    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), min(trunk, .9) * .28)
        q = np.concatenate([p[..., :1], p[..., 1:2] * .22, p[..., 2:]], -1)
        o = o + min(trunk, .8) * (.16 * noise(q, min(trunk, .8) * .9, seed, 2, kind='lump') + .05 * noise(q, .22, seed + 3, 2, kind='lump'))
        return o if cut is None else cut(p, o)
    v, n, t = carve(f, lo, hi, cell, off)
    c = np.stack([.42 + .58 * nooks(f, v, n, .9, 4), step(.25, .75, n[:, 1] + .3 * noise(v, .5, seed, 2)) * step(mossy, .4, v[:, 1]) * .8, 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    uv = np.stack([np.arctan2(v[:, 0], v[:, 2]) / np.pi * max(1, round(trunk * 3.2)) * .5, v[:, 1] * .5], 1)
    return dict(v=v, n=n, c=c, t=t, uv=uv, f=f)


def old_oak(boxes, seed=77):
    """a thousand years old: a trunk as thick as a room, hollow, with a door the lightning made; short, wide, its lowest boughs nearly on the ground"""
    g = np.random.default_rng(seed)
    r0 = 1.55
    sticks = [((0, -.6, 0), (.15, 2.1, -.1), r0 * 1.10, r0 * .86), ((.15, 2.1, -.1), (.05, 3.9, .1), r0 * .86, r0 * .92)]
    for i in range(9):                                         # roots that hold on to the hill
        a = 2 * np.pi * (i + g.random() * .5) / 9
        far = g.uniform(2.2, 3.1)
        sticks.append(((np.cos(a) * far, -.42, np.sin(a) * far), (np.cos(a) * 1.1, .85, np.sin(a) * 1.1), .16, .52))
    heaps = []
    knee = np.array([0, 3.7, 0])
    boughs = [(.2, 9.6, 3.2), (1.05, 8.2, 6.4), (1.9, 10.2, 3.9), (2.75, 7.4, 7.2), (3.5, 9.8, 3.0), (4.3, 7.8, 6.6), (5.1, 9.4, 4.4), (5.75, 6.4, 8.0), (.7, 4., 9.6), (3.1, 3.4, 9.9)]
    for a, far, up in boughs:
        d = np.array([np.cos(a), 0, np.sin(a)])
        e = np.array([-d[2], 0, d[0]])
        p, r = knee + d * .5, .62 if up < 6 else .5
        n = 5
        for i in range(n):                                     # each goes out in crooks
            f = (i + 1) / n
            q = knee + d * far * f + e * far * .13 * np.sin(f * 5 + a * 3) + np.array([0, (up - 3.7) * f ** .7 + .7 * np.sin(f * 4.2 + a * 2), 0]) + g.normal(0, .12, 3)
            r1 = max(r * .74, .07)
            sticks.append((p, q, r, r1))
            if i >= 1:
                heaps.append((q + [0, .7, 0] + g.normal(0, .5, 3), g.uniform(1.5, 2.1) * (.8 + .2 * f)))
                if i < 4:
                    s = g.choice([-1, 1])
                    t = q + (d * .5 + e * s) * g.uniform(1.3, 2.2) + [0, g.uniform(.3, 1.3), 0]
                    sticks.append((q, t, r1 * .62, .06))
                    heaps.append((t + [0, .4, 0], g.uniform(1.25, 1.75)))
            p, r = q, r1
    for i in range(20):
        a, q = i * 2.39996, np.sqrt((i + .5) / 20)
        heaps.append((np.array([np.cos(a) * q * 7.0, 8.9 - 3.4 * q ** 2 + g.normal(0, .3), np.sin(a) * q * 7.0]), g.uniform(1.7, 2.2)))
    door = unit(np.array([-.72, 0, .50]))                     # it looks at who comes down the lane

    def cut(p, o):
        inside = np.linalg.norm((p - [.05, 1.0, 0]) / [1.0, 2.3, 1.0], axis=-1) - 1
        q = p - door * 1.5
        side = q @ np.array([-door[2], 0, door[0]])
        slit = np.maximum(np.abs(side + .10 * np.sin(p[..., 1] * 3)) - .46 * np.clip(1.15 - (p[..., 1] / 2.35) ** 2, 0, 1) ** .5, np.abs(q @ door) - 1.0)
        slit = np.maximum(slit, p[..., 1] - 2.4)
        return np.maximum(o, -np.minimum(inside * .9, slit))
    low = [s for s in sticks]
    one = wood_of(low, seed, 1.5, [-11, -.7, -11], [11, 10.6, 11], .135, .022, 2.2, cut)
    one['leaves'] = crown(heaps, np.array([0, 5.6, 0]), [11., 5.6, 11.], boxes, 11, 2.5, seed + 1)
    return one


def elm(boxes, seed, tall, wide, trunk=.42):
    """the tree of old hedges: a trunk that goes on upward, clouds of leaves in storeys, widest near the top"""
    g = np.random.default_rng(seed)
    bend = lambda y: np.array([.5 * np.sin(y / tall * 3 + seed), 0, .4 * np.cos(y / tall * 2.4 + seed)]) * (y / tall)
    sticks, p = [], np.array([0, -.5, 0.])
    for i in range(7):
        y = tall * .84 * (i + 1) / 7
        q = bend(y) + [0, y, 0]
        sticks.append((p, q, trunk * (1.2 - i / 8), trunk * (1.2 - (i + 1) / 8)))
        p = q
    for i in range(6):
        a = 2 * np.pi * (i + g.random() * .6) / 6
        sticks.append(((np.cos(a) * trunk * 2.1, -.25, np.sin(a) * trunk * 2.1), (0, trunk * 1.9, 0), trunk * .16, trunk * .62))
    heaps = []
    for i in range(15):
        f = i / 14
        y = tall * (.30 + .63 * f)
        r = wide * .5 * (.42 + .58 * np.sin(np.clip(f * 1.15 + .12, 0, 1) * np.pi * .82)) * (.62 if i % 5 == 0 else .82)
        a = i * 2.39996 + g.normal(0, .3)
        c = bend(y) + np.array([np.cos(a) * r * .72, y, np.sin(a) * r * .72])
        heaps.append((c, wide * g.uniform(.17, .235)))
        sticks.append((bend(y * .84) + [0, y * .84, 0], c, trunk * .30, trunk * .08))
    heaps.append((bend(tall) + [0, tall * .92, 0], wide * .2))
    one = wood_of(sticks, seed, trunk, [-wide * .45, -.4, -wide * .45], [wide * .45, tall * .92, wide * .45], max(trunk * .24, .07), trunk * .05)
    one['leaves'] = crown(heaps, np.array([0, tall * .62, 0]), [wide * .5, tall * .42, wide * .5], boxes, 14, wide * .19, seed + 1, .8)
    return one


def willow(boxes, seed, tall, wide, trunk=.40):
    """by the water, leaning over it, grey green, its twigs hanging"""
    g = np.random.default_rng(seed)
    lean = np.array([.22, 0, .10])
    k0 = lean * tall * .34 + [0, tall * .30, 0]
    sticks = [((0, -.5, 0), k0, trunk * 1.3, trunk)]
    heaps = []
    for i in range(15):
        a = i * 2.39996 + g.normal(0, .2)
        q = (i * .618) % 1
        r = wide * .5 * (.12 + .74 * q)
        c = k0 + np.array([np.cos(a) * r, tall * (.60 * np.sqrt(1 - .84 * q * q) - .04 + g.normal(0, .035)), np.sin(a) * r])
        m = k0 + (c - k0) * .5 + [0, tall * .07, 0]
        sticks += [(k0 - [0, .2, 0], m, trunk * .55, trunk * .26), (m, c, trunk * .26, .05)]
        heaps.append((c, wide * g.uniform(.17, .22)))
    one = wood_of(sticks, seed, trunk, [-wide * .5, -.4, -wide * .5], [wide * .5, tall * .9, wide * .5], max(trunk * .24, .07), trunk * .05)
    one['leaves'] = crown(heaps, k0 + [0, tall * .3, 0], [wide * .55, tall * .45, wide * .55], boxes, 13, wide * .22, seed + 1, .8, hang=1.5)
    return one


def hedge(boxes, seed, long=3.2, tall=1.75, rosy=None):
    """a piece of old hedge: thorn, hazel and bramble grown into each other. Its skin and the leaves that stick out of it"""
    g = np.random.default_rng(seed)
    lumps = []
    for i in range(15):
        x = -long / 2 + long * (i + .5) / 15 + g.normal(0, .1)
        y = [.42, 1.05, 1.42][i % 3] * tall / 1.75
        lumps.append((np.array([x, y, g.normal(0, .20)]), g.uniform(.44, .62) * (1.12 if i % 3 == 0 else .95)))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for c, r in lumps:
            o = smin(o, np.linalg.norm((p - c) * [1, .92, 1], axis=-1) - r, .16)
        return o + .10 * noise(p, .55, seed, 3, kind='lump')
    v, n, t = carve(f, (-long / 2 - .3, -.15, -1.1), (long / 2 + .3, tall * 1.25, 1.1), .125, .03)
    open_ = nooks(f, v, n, .5, 4) * (.50 + .50 * step(.1, tall * .8, v[:, 1]))
    c = np.stack([open_, .75 * step(.45, .05, v[:, 1] + .2 * noise(v, .5, seed, 2)), 0 * open_, 0 * open_ + 1], 1)
    k = Cards()
    up = np.nonzero(v[:, 1] > .2)[0]
    for i in g.choice(up, 40, replace=len(up) < 40):
        d = unit(n[i] + g.normal(0, .25, 3) + [0, .15, 0])
        e = unit(np.cross(d, g.normal(0, 1, 3)))
        w = unit(np.cross(d, e) + d * .55)
        s = g.uniform(.30, .44)
        b = boxes[-1] if rosy and g.random() < rosy else boxes[g.integers(len(boxes) - 1)]
        k.add(v[i] - w * s * .75 - d * .04, e * s, w * s * 2, b, face=unit(d + [0, .3, 0]), col=(min(open_[i] + .1, 1), .15, 0, 1), top=(min(open_[i] + .3, 1), .5, 0, 1))
    return dict(v=v, n=n, c=c, t=t, leaves=k.got())


# ------------------------------------------------------------ what people have set there
WALL = 2.9                                                    # one piece of wall is so long; its rows go on into the next piece
ROWS = np.cumsum([0, .125, .115, .12, .10, .108, .092, .098, .085, .088])      # where each row of stones begins, from the ground up
OVER = np.array([-.15, .07, -.06, .16, .03, -.11, .12, -.17, .02])         # and how far it reaches over the end of the piece


def wall_plan(seed):
    """for one side of one piece: its stones (x0, x1, y0, y1, how far it stands out)"""
    g = np.random.default_rng(seed)
    out, before = [], np.array([9.])
    for i in range(len(ROWS) - 1):
        if i == len(ROWS) - 2:
            before = np.concatenate([before, [x - w / 2 for x, w, _, _ in cope_plan(seed // 2 * 2)]])
        a, e = OVER[i] - WALL / 2, OVER[i] + WALL / 2
        ahead = OVER[i + 1] + np.array([-WALL / 2, WALL / 2]) if i < len(ROWS) - 2 else np.array([9.])
        cut = [a]
        while cut[-1] < e - .62:                               # a joint never goes on into the row above it: that would draw a cross
            q = [x for x in cut[-1] + g.uniform(.16, .56, 24) if min(np.abs(before - x).min(), np.abs(ahead - x).min()) > (.045 if i < len(ROWS) - 2 else .025)]
            cut.append(q[0] if q else cut[-1] + .33)
        cut = before = np.array(cut + [e])
        for x0, x1 in zip(cut[:-1], cut[1:]):
            wob = g.uniform(-.008, .008, 2)
            out.append((x0, x1, ROWS[i] - .10 + wob[0], ROWS[i + 1] - .10 + wob[1], g.uniform(.0, .032)))
    return out


def cope_plan(seed):
    """the stones on top, on their edges: x, how wide, how high, how it leans"""
    g = np.random.default_rng(seed + 50)
    w = g.uniform(.085, .165, 40)
    w = w[:np.searchsorted(np.cumsum(w), WALL - .1) + 1]
    w *= WALL / w.sum()
    x = np.cumsum(w) - w / 2 - WALL / 2
    return [(x[i], w[i], g.uniform(.17, .27), g.normal(.12, .05)) for i in range(len(w))]


def wall_sheet(scans):
    """a picture of every stone: four sides of 512 x 104 dots, and under them the stones on top, 512 x 96"""
    g = np.random.default_rng(9)
    rock = np.asarray(Image.open('%s/worn_rock_natural_01/colour.jpg' % scans).convert('L'), float)
    rock = rock / rock.mean()
    out = np.ones((512, 512, 3)) * (.17, .14, .10)
    tones = np.array([(.66, .57, .43), (.60, .52, .40), (.71, .63, .49), (.56, .51, .43), (.64, .54, .37), (.52, .48, .41)])

    def stone(x0, x1, y0, y1):                                 # in dots
        w, h = int(x1) - int(x0), int(y1) - int(y0)
        if w < 3 or h < 3:
            return
        o = g.integers(0, 1024 - 4 * max(w, h, 8), 2)
        r = rock[o[0]:o[0] + h * 4, o[1]:o[1] + w * 4].reshape(h, 4, w, 4).mean((1, 3))
        yy, xx = np.mgrid[:h, :w]
        rim_ = np.minimum(np.minimum(xx + .5, w - xx - .5) * .8, np.minimum(yy + .5, h - yy - .5))
        c = tones[g.integers(6)] * g.uniform(.86, 1.10)
        p = c * (r ** 1.3)[..., None] * (.74 + .30 * np.clip(rim_ / 3, 0, 1) + .10 * (1 - yy / h))[..., None]
        for _ in range(g.poisson(.9)):                         # lichen: grey and ochre blots
            q = np.hypot(xx - g.uniform(0, w), (yy - g.uniform(0, h)) * 1.3) + g.normal(0, .8, (h, w))
            p = np.where((q < g.uniform(1.5, 5))[..., None], np.array([(.62, .62, .55), (.66, .55, .28), (.44, .47, .33)][g.integers(3)]) * r[..., None], p)
        corner = (np.minimum(xx, w - 1 - xx) + np.minimum(yy, h - 1 - yy)) < 1
        ys, xs = np.nonzero(~corner)
        out[int(y0) + ys, (int(x0) + xs) % 512] = p[~corner]
    for k in range(4):
        for x0, x1, y0, y1, _ in wall_plan(400 + k):
            to = lambda x: (x + WALL / 2) / WALL * 512
            stone(to(x0) + .7, to(x1) - .3, k * 104 + (ROWS[-1] - .10 - y1) / ROWS[-1] * 104 + .6, k * 104 + (ROWS[-1] - .10 - y0) / ROWS[-1] * 104)
    for k in range(2):
        for x, w, h, _ in cope_plan(400 + 2 * k):
            stone((x - w / 2 + WALL / 2) / WALL * 512 + .5, (x + w / 2 + WALL / 2) / WALL * 512, 416 + 48 * k, 416 + 48 * k + 47)
    return (np.clip(out, 0, 1) * 255).astype(np.uint8)


def stone_wall(k, fine):
    """thin flat stones as they come out of the hill, laid dry, a row of them standing on their edges on top. k: which of two pieces; fine 0: every stone, 1: flat, 2: a box"""
    v, n, u, c, t = [], [], [], [], []

    def quad(p, nn, uv, open_):
        i = len(v) * 4
        v.append(p), n.append(np.tile(nn, (4, 1))), u.append(uv), c.append([(o, 0, 0, 1) for o in open_])
        t.extend([(i, i + 1, i + 2), (i, i + 2, i + 3)])
    top = ROWS[-1] - .10
    out_at = lambda y: .30 - .10 * (y + .1) / (top + .1)       # it is narrower on top
    for side in (0, 1):
        s = 1 - 2 * side
        row = 2 * k + side
        to_u = lambda x: (x + WALL / 2) / WALL
        to_v = lambda y: (row * 104 + (top - y) / ROWS[-1] * 104) / 512
        if fine == 0:
            L_ = WALL / 2 + .04                                # what is dark behind the joints
            P = np.array([(-L_, -.1, s * (out_at(-.1) - .045)), (L_, -.1, s * (out_at(-.1) - .045)), (L_, top, s * (out_at(top) - .045)), (-L_, top, s * (out_at(top) - .045))])
            quad(P if s > 0 else P[[1, 0, 3, 2]], (0, .12, s), np.full((4, 2), (to_u(-WALL / 2) + .0002, to_v(top) + .0002)), (.12, .12, .12, .12))
            for y0, y1, o in zip(ROWS[:-1] - .10, ROWS[1:] - .10, OVER):      # where a row ends early, the next piece's stone reaches in; seen from here that piece may be flat already and has none
                x0, x1 = (WALL / 2 + o, WALL / 2) if o < 0 else (-WALL / 2, -WALL / 2 + o)
                P = np.array([(x, y, s * (out_at(y) - .010)) for x, y in ((x0, y0), (x1, y0), (x1, y1), (x0, y1))])
                order = [0, 1, 2, 3] if s > 0 else [1, 0, 3, 2]
                quad(P[order], (0, .12, s), np.array([(to_u(q[0]), to_v(q[1])) for q in P])[order], (.55 + .45 * np.clip((y0 + .1) / .5, 0, 1),) * 4)
            for x0, x1, y0, y1, d in wall_plan(400 + row):
                e = .006
                f = [(x0 + e, y0 + e), (x1 - e, y0 + e), (x1 - e, y1 - e), (x0 + e, y1 - e)]
                b = [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
                P = np.array([(x, y, s * (out_at(y) + d)) for x, y in f])
                Q = np.array([(x, y, s * (out_at(y) - .05)) for x, y in b])
                uv = np.array([(to_u(x), to_v(y)) for x, y in f])
                low = .55 + .45 * np.clip((y0 + .1) / .5, 0, 1)
                order = [0, 1, 2, 3] if s > 0 else [1, 0, 3, 2]
                quad(P[order], (0, .12, s), uv[order], (low, low, low, low))
                for i, (nn, o) in enumerate((((0, -1, .3 * s), .25), ((1, 0, .4 * s), .4), ((0, 1, .3 * s), .62), ((-1, 0, .4 * s), .4))):
                    j = (i + 1) % 4
                    q = np.array([P[i], Q[i], Q[j], P[j]])
                    quad(q if s > 0 else q[::-1], nn, np.array([uv[i], uv[i], uv[j], uv[j]]) if s > 0 else np.array([uv[j], uv[j], uv[i], uv[i]]), (o * low, .15, .15, o * low) if s > 0 else (o * low, .15, .15, o * low))
        else:
            x = np.linspace(-WALL / 2 - .02, WALL / 2 + .02, 3 if fine == 1 else 2)
            for x0, x1 in zip(x[:-1], x[1:]):
                P = np.array([(x0, -.1, s * out_at(-.1)), (x1, -.1, s * out_at(-.1)), (x1, top, s * out_at(top)), (x0, top, s * out_at(top))]) + [0, 0, s * .016]
                uv = np.array([(to_u(q[0]), to_v(q[1])) for q in P])
                order = [0, 1, 2, 3] if s > 0 else [1, 0, 3, 2]
                quad(P[order], (0, .12, s), uv[order], np.array((.6, .6, 1, 1))[order])
    row = (416 + 48 * k) / 512
    cope = cope_plan(400 + 2 * k)
    if fine == 2:
        cope = [(-WALL / 2 + WALL * (i + .5) / 4, WALL / 4, (.21, .25, .19, .23)[i], .0) for i in range(4)]
    if fine:                                                   # what one sees through between two of them is a black hole from afar
        low = top + min(h for _, _, h, _ in cope) - .015
        for s in (1, -1):
            P = np.array([(-WALL / 2, top - .01, s * .20), (WALL / 2, top - .01, s * .20), (WALL / 2, low, s * .20), (-WALL / 2, low, s * .20)])
            uv = np.array([(.01, row + .09), (.99, row + .09), (.99, row + .01), (.01, row + .01)])
            o = [0, 1, 2, 3] if s > 0 else [1, 0, 3, 2]
            quad(P[o], (0, .1, s), uv[o], np.array((.6, .6, .9, .9))[o])
        cope = [(x, w + .012, h, 0.) for x, w, h, lean in cope]
    for x, w, h, lean in cope:
        z = .215
        uu = ((x - w / 2 + WALL / 2) / WALL + .002, (x + w / 2 + WALL / 2) / WALL - .002)
        f = np.array([(x - w / 2 + .004, top - .01), (x + w / 2 - .004, top - .01), (x + w / 2 - .004 + lean * h, top + h), (x - w / 2 + .004 + lean * h, top + h * .94)])
        uv = np.array([(uu[0], row + .092), (uu[1], row + .092), (uu[1], row + .002), (uu[0], row + .002)])
        for s in (1, -1):
            o = [0, 1, 2, 3] if s > 0 else [1, 0, 3, 2]
            quad(np.column_stack([f, np.full(4, s * z)])[o], (0, .1, s), uv[o], np.array((.7, .7, 1, 1))[o])
        P = np.array([(*f[3], z), (*f[2], z), (*f[2], -z), (*f[3], -z)])
        quad(P, (0, 1, 0), np.array([(uu[0], row + .04), (uu[1], row + .04), (uu[1], row + .004), (uu[0], row + .004)]), (1, 1, 1, 1))
        if fine == 0:
            quad(np.array([(*f[2], z), (*f[1], z), (*f[1], -z), (*f[2], -z)]), (1, .1, 0), np.array([(uu[0], row + .01), (uu[0], row + .09), (uu[1], row + .09), (uu[1], row + .01)]), (.9, .3, .3, .9))
            quad(np.array([(*f[0], z), (*f[3], z), (*f[3], -z), (*f[0], -z)]), (-1, .1, 0), np.array([(uu[0], row + .09), (uu[0], row + .01), (uu[1], row + .01), (uu[1], row + .09)]), (.3, .9, .9, .3))
    for s in (-1, 1):                                          # its ends
        x = s * (WALL / 2 - .02)
        P = np.array([(x, -.1, .28), (x, -.1, -.28), (x, top, -.19), (x, top, .19)])
        uv = np.array([(.02, to_v(-.1)), (.21, to_v(-.1)), (.18, to_v(top)), (.05, to_v(top))])
        quad(P if s > 0 else P[[1, 0, 3, 2]], (s, .1, 0), uv if s > 0 else uv[[1, 0, 3, 2]], (.5, .5, .9, .9))
    v, n, u, c, t = np.concatenate(v).astype(float), unit(np.concatenate(n).astype(float)), np.concatenate(u), np.concatenate(c).astype(float), np.array(t)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    bad = (w * n[t[:, 0]]).sum(1) < 0
    t[bad] = t[bad][:, ::-1]
    return dict(v=v, n=n, t=t, c=c, uv=u)


def haycock(seed, box):
    """a heap of hay, one man high, sunk to one side, wisps hanging out: broad and shaggy, never a cone"""
    g = np.random.default_rng(seed)
    lean = g.normal(0, .10, 2)
    lumps = [(np.array([0, .42, 0]), 1.08), (np.array([lean[0], .88, lean[1]]), .86), (np.array([lean[0] * 2, 1.24, lean[1] * 2]), .60)]
    lumps += [(np.array([np.cos(a) * .62, g.uniform(.18, .42), np.sin(a) * .62]), g.uniform(.52, .66)) for a in g.random() * 6 + np.arange(5) * 1.2566 + g.normal(0, .2, 5)]

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for c, r in lumps:
            o = smin(o, np.linalg.norm((p - c) * [1, 1.15, 1], axis=-1) - r, .22)
        q = p * [1, .30, 1]
        return o + .13 * noise(q, .42, seed, 3, kind='lump') + .04 * noise(q, .12, seed + 4, 2)
    v, n, t = carve(f, (-2, -.15, -2), (2, 2., 2), .09, .02)
    c = np.stack([(.42 + .58 * nooks(f, v, n, .5, 4)) * (.62 + .38 * step(0, .8, v[:, 1])), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    k, lie = Cards(), []
    side = np.flatnonzero((v[:, 1] > .42) & (n[:, 1] < .80) & (n[:, 1] > -.2))
    for i in g.permutation(side)[:900]:                        # long straws that hang down over one another, like thatch
        d = unit(n[i] * [1, 0, 1])
        e = unit(np.cross([0, 1, 0], d) + g.normal(0, .08, 3))
        s = g.uniform(.26, .40)
        at = v[i] - n[i] * .03                                 # rooted in the heap, only the ends hang free
        one = (at - e * s)[[0, 2]], (at + e * s)[[0, 2]]
        if len(lie) >= 60 or any(_cross(*one, *o, 0.) for o in lie):      # no wisp goes across another, seen from above
            continue
        lie.append(one)
        fall = unit(d * g.uniform(.30, .55) - [0, 1, 0])
        k.add(at, e * s, fall * min(s * g.uniform(1.2, 1.7), at[1] - .04), box, face=unit(n[i] + [0, .3, 0]), col=(.72, .5, 0, 1), top=(.80, 0, 0, 1))
    return dict(v=v, n=n, c=c, t=t, leaves=k.got())


def tube(line, r, sides=5):
    line = np.asarray(line, float)
    al = unit(np.gradient(line, axis=0))
    e = unit(np.cross(al, [.31, .12, .94]))
    w = np.cross(al, e)
    a = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    r = np.broadcast_to(r, len(line))
    n = np.cos(a)[None, :, None] * e[:, None] + np.sin(a)[None, :, None] * w[:, None]
    v = line[:, None] + n * r[:, None, None]
    t = []
    for i in range(len(line) - 1):
        for j in range(sides):
            p, q = i * sides + j, i * sides + (j + 1) % sides
            t += [[p, p + sides, q], [q, p + sides, q + sides]]
    m = (len(line) - 1) * sides
    t += [[0, j, j + 1] for j in range(1, sides - 1)] + [[m, m + j + 1, m + j] for j in range(1, sides - 1)]
    v, n, t = v.reshape(-1, 3), n.reshape(-1, 3), np.array(t)
    w_ = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w_ * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, n, t


def hurdle(seed, wide=1.9, tall=1.05, rods=15, posts=8):
    """a woven field gate: split hazel wound in and out of a row of poles, so close that no gap stays"""
    g = np.random.default_rng(seed)
    out = []
    xs = np.linspace(-wide / 2, wide / 2, posts)
    for x in xs:
        out.append(tube([(x, -.18, 0), (x + g.normal(0, .01), tall * .5, 0), (x + g.normal(0, .015), tall + g.uniform(.03, .10), 0)], [.024, .021, .016], 5))
    for k in range(rods):
        y = .07 + (tall - .1) * k / (rods - 1)
        x = np.linspace(-wide / 2 - .03, wide / 2 + .03, posts * 3 - 2)
        s = 1 if k % 2 else -1
        z = s * .036 * np.cos((x + wide / 2) / (wide / (posts - 1)) * np.pi)
        out.append(tube(np.stack([x, y + .010 * noise(np.stack([x, 0 * x + k], -1), .7, seed, 2), z], 1), g.uniform(.024, .031), 4))
    k = np.cumsum([0] + [len(o[0]) for o in out])
    v, n, t = np.concatenate([o[0] for o in out]), np.concatenate([o[1] for o in out]), np.concatenate([o[2] + i for o, i in zip(out, k)])
    shade = np.concatenate([np.full(len(o[0]), g.uniform(.62, 1.)) for o in out])
    return dict(v=v, n=n, t=t, c=np.stack([shade * (.6 + .4 * step(0, .3, v[:, 1])), 0 * shade, 0 * shade, 0 * shade + 1], 1))


def slabs(seed=5):
    """flat stones over the brook, on two heaps of others"""
    g = np.random.default_rng(seed)
    b_ = [((-2.25 + i * 2.25 + g.normal(0, .04), .46 + g.normal(0, .015), g.normal(0, .06)), (1.18, .11, .50 + g.uniform(-.04, .06)), g.normal(0, [.02, .05, .02], 3)) for i in range(3)]
    for x in (-3.35, -1.12, 1.12, 3.35):
        for j in range(4):
            b_.append(((x + g.normal(0, .05), -.42 + j * .235, g.normal(0, .05)), (.34 + g.uniform(-.05, .08), .125, .56 + g.uniform(-.08, .06)), g.normal(0, [.04, .16, .04], 3)))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for c, r, a in b_:
            q_ = p - np.array(c)
            q_ = q_ + np.cross(np.broadcast_to(a, q_.shape), q_)
            k_ = np.abs(q_) - (np.array(r) - .05)
            o = np.minimum(o, np.linalg.norm(np.maximum(k_, 0), axis=-1) + np.minimum(k_.max(-1), 0) - .05)
        return o + .03 * noise(p, .5, seed, 3) + .010 * noise(p, .1, seed + 1, 2)
    v, n, t = carve(f, (-4, -.7, -.9), (4, .8, .9), .06, .012)
    moss = step(.5, .9, n[:, 1] * .5 + .6 * noise(v, .8, seed, 3)) * step(.55, .3, v[:, 1]) + .5 * step(.6, .9, noise(v, .6, seed + 2, 3) + .5)
    return dict(v=v, n=n, t=t, c=np.stack([.3 + .7 * nooks(f, v, n, .4, 4), np.clip(moss, 0, 1), 0 * moss, 0 * moss + 1], 1))


def boulder(seed):
    flat = np.random.default_rng(seed).uniform([1.1, .5, .8], [1.4, .8, 1.1])
    f = lambda p: np.maximum((np.linalg.norm(p / flat, axis=-1) - 1) * .6 + .12 * noise(p * [1, 2.2, 1], 1.5, seed, 2) + .03 * noise(p, .25, seed + 5, 2), -.4 - p[..., 1])
    v, n, t = carve(f, (-2, -.5, -2), (2, 1.4, 2), .08, .02)
    moss = step(.4, .9, n[:, 1] * .7 + .5 * noise(v, .6, seed + 8, 3))
    return dict(v=v, n=n, t=t, c=np.stack([.4 + .6 * nooks(f, v, n, .6, 4), moss, 0 * moss, 0 * moss + 1], 1))


def leafage(scans, folder, seed, size=256, many=1500, leaf=(9, 15), dark=(.20, .30, .14), sat=.5, bright=(.22, .62), tint=(.9, 1., .62)):
    """a tile of nothing but leaves lying over each other, going on over its edges: the skin of hedges and of crowns seen from far"""
    import leaves
    from plants import _cut
    g = np.random.default_rng(seed)
    all_ = _cut(scans, folder, 0, .004)
    k = 4
    big = Image.new('RGBA', (size * k * 2, size * k * 2), tuple(int(v * 120) for v in dark) + (255,))
    for i in range(many):
        q = g.random(2) * size * k
        l = leaves.tone(all_[g.integers(len(all_))], sat, bright[0] + (bright[1] - bright[0]) * (i / many) ** 1.5 * g.uniform(.7, 1.1), tint)
        a, long = g.random() * 6.28, g.uniform(*leaf) * k
        for dx in (0, size * k):
            for dy in (0, size * k):
                foot = q + [dx, dy]
                if (foot < size * k * 1.5 + 90).all() and (foot > size * k * .5 - 90).all():
                    leaves.lay(big, l, foot, a, long)
    o = size * k // 2
    a = np.asarray(big.convert('RGB').crop((o, o, o + size * k, o + size * k)), float) / 255
    return a.reshape(size, k, size, k, 3).mean((1, 3))

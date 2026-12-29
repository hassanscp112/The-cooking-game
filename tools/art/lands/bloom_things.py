"""What stands on the green flower hills, and the pictures of all that blooms there, drawn dot by dot. A flower is a round disc, a cup, a bell, a ball or a spike:
never a star with four or five petals, which would be a cross or a sign."""
import numpy as np

from landkit import carve, nooks, noise, smin, step, unit
from plants import Cards, Sheet, _line, seg

SCANS = '/mnt/project-files/cc0/scans'
f4 = lambda c, k=1.: tuple(int(v) for v in np.clip(np.array(c, float) * k, 0, 255)) + (255,)


# ------------------------------------------------------------ what grows: 8 x 4 cells of 128 dots
def blades(tones, many=34, tall=.8, bend=.34, heads=None, spread=.44, share=.4, loose=0., foot=.46, broad=0):
    """grass over the whole width of a card. heads: the colours of its seeds, loose: how far they stand apart"""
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
                _line(d, p, q, t * (foot + (1.05 - foot) * f), (2 if i < 6 and not seeds else 1) + (broad if i < 9 else 0))
                p = q
            if seeds:
                c = np.array(heads[g.integers(len(heads))], float)
                for i in range(9 if loose else 7):
                    y = i * (1.9 if loose else 1.4)
                    w = loose * (.35 + .65 * i / 9) if loose else .9
                    a = p + [g.uniform(-w, w), y - 3]
                    _line(d, a, a + [g.uniform(-1.4, 1.4), 1.6], np.clip(c * g.uniform(.85, 1.1), 0, 255), 1)
    return draw


def herbs(tones, many=44, tall=.5):
    """round leaves on short stalks: clover and what else lies low"""
    def draw(d, n, g):
        for _ in range(many):
            x, h = n * g.uniform(.04, .96), n * tall * g.uniform(.3, 1)
            e = np.array([x + g.normal(0, 7), n - h])
            t = np.array(tones[g.integers(len(tones))], float) * (.62 + .45 * h / n / tall)
            _line(d, (x, n - 1), e, t * .7)
            r = g.uniform(2.6, 4.6)
            d.ellipse([e[0] - r * 1.3, e[1] - r * .7, e[0] + r * 1.3, e[1] + r * .7], fill=f4(t))
            d.ellipse([e[0] - r * .7, e[1] - r * .45, e[0] + r * .9, e[1] + r * .1], fill=f4(t, 1.13))
    return draw


def bloomer(heads, stem, leaf, kind, tall=.85, many=7, size=1., grass=14, middle=None, under=.52):
    """flowers on their stalks with grass at their feet"""
    def draw(d, n, g):
        blades([leaf, tuple(int(v * .82) for v in leaf), tuple(int(v * 1.12) for v in leaf)], grass, tall * under, .32)(d, n, g)
        for i in range(many):
            x = n * (.10 + .80 * (i + g.random()) / many)
            h = n * tall * g.uniform(.60, 1)
            e = np.array([np.clip(x + g.normal(0, .06) * n, 9, n - 9), max(n - h, 9.)])
            m = (np.array([x, n - 1.]) + e) / 2 + [g.normal(0, 3), 0]
            _line(d, (x, n - 1), m, np.array(stem) * .7)
            _line(d, m, e, stem)
            c = np.array(heads[g.integers(len(heads))], float) * g.uniform(.9, 1.06)
            q = lambda x0, y0, x1, y1, k, c_=None: d.ellipse([e[0] + x0, e[1] + y0, e[0] + x1, e[1] + y1], fill=f4(c if c_ is None else c_, k))
            s = size * g.uniform(.82, 1.18)
            if kind == 'cup':                                  # poppies: a wide bowl, dark within, one side in the light
                r = 6.2 * s
                q(-r, -r * .55, r, r * .85, .70)
                q(-r * .98, -r * .78, r * .5, r * .5, .98)
                q(-r * .1, -r * .62, r, r * .38, 1.10)
                q(-r * .34, -r * .30, r * .30, r * .16, .30)
            elif kind == 'moon':                               # the pale one of the night: a wide soft bowl, a little darker inside
                r = 6.0 * s
                q(-r, -r * .5, r, r * .85, .72)
                q(-r, -r * .72, r, r * .55, 1.)
                q(-r * .55, -r * .50, r * .50, r * .22, .86)
            elif kind == 'goblet':                             # wild tulips: tall, narrow, with a lit rim
                r = 4.4 * s
                q(-r, -r * 1.7, r, r * .8, .78)
                q(-r * .95, -r * 1.75, r * .15, r * .45, 1.0)
                q(-r * .15, -r * 1.55, r * .95, r * .3, 1.10)
                q(-r * .5, -r * 1.75, r * .5, -r * 1.05, .52)
            elif kind == 'bud':                                # shut for the night: a drop that nods
                s_ = g.choice([-1, 1])
                _line(d, e, e + [s_ * 2.5, 1], stem)
                e = e + [s_ * 3.5, 3.5]
                q(-2.3 * s, -4.4 * s, 2.3 * s, 4.2 * s, .62)
                q(-1.8 * s, -4.4 * s, .9 * s, 3 * s, .84)
            elif kind == 'shut':                               # shut, but it stands
                q(-2.2 * s, -7.2 * s, 2.2 * s, 1.5 * s, .66)
                q(-1.9 * s, -7.2 * s, .6 * s, .8 * s, .90)
            elif kind == 'disc':                               # chamomile and daisies
                r, flat = 5.2 * s, g.uniform(.45, .85)
                q(-r, -r * flat, r, r * flat, 1.)
                q(-r * .72, r * flat * .15, r * .72, r * flat * .95, .80)
                q(-r * .42, -r * flat * .55, r * .42, r * flat * .34, 1., middle or (196, 150, 48))
            elif kind == 'cloud':                              # wild mustard: a loose cloud of small bright dots
                w = 10 * s
                for k in range(5):
                    a = e + [g.uniform(-w, w), g.uniform(-3, 9)]
                    _line(d, e + [0, 10], a, stem)
                for k in range(26):
                    o = e + [g.normal(0, w * .55), g.normal(1, 4.6)]
                    d.ellipse([o[0] - 1.5, o[1] - 1.2, o[0] + 1.5, o[1] + 1.3], fill=f4(c, g.uniform(.72, 1.1)))
            elif kind == 'spike':                              # lupins and hyacinths
                k_ = 20
                for k in range(k_):
                    o = e + [g.normal(0, .4) + (k % 3 - 1) * 2.1 * size * (.35 + .65 * k / k_), k * 1.85 * size - 6]
                    d.ellipse([o[0] - 1.9 * size, o[1] - 1.5, o[0] + 1.9 * size, o[1] + 1.6], fill=f4(c, (.72, 1.12, .92)[k % 3] * g.uniform(.9, 1.08)))
            elif kind == 'ball':
                r = 3.8 * s
                q(-r, -r, r, r * .85, .96)
                q(-r * .8, -r * .05, r * .8, r, .68)
                q(-r * .6, -r * .8, r * .3, 0, 1.12)
            elif kind == 'umbel':
                w = 8.5 * s
                for k in range(5):
                    _line(d, e + [0, 6], e + [w * (k / 2 - 1) * .8, 0], stem)
                for k in range(30):
                    o = e + [g.uniform(-w, w), -abs(g.normal(0, 2.0))]
                    d.ellipse([o[0] - 1.4, o[1] - 1.1, o[0] + 1.4, o[1] + 1.1], fill=f4(c, g.uniform(.80, 1.05)))
            elif kind == 'flag':                               # an iris: one leaf stands, two hang
                q(-2.6 * s, -9 * s, 2.6 * s, 0, 1.08)
                for k in (-1, 1):
                    q(k * 3.8 * s - 2.8, -1, k * 3.8 * s + 2.8, 6.4 * s, .84 + .06 * k)
                q(-1.2, -1, 1.2, 2.4, 1., (188, 160, 70))
            elif kind == 'horn':                               # narcissus: a pale plate, seen a little from below, with a yellow cup before it
                r = 5.0 * s
                q(-r, -r * .8, r, r * .8, 1.)
                q(-r * .8, r * .1, r * .8, r * .85, .80)
                q(-r * .40, -r * .30, r * .50, r * .50, .80, middle or (206, 150, 44))
                q(-r * .22, -r * .14, r * .34, r * .34, .52, middle or (206, 150, 44))
    return draw


GREEN = [(92, 122, 52), (76, 106, 44), (110, 136, 62), (66, 96, 42), (120, 142, 72)]
STEM, LEAF = (96, 122, 62), (86, 114, 52)
RED, DEEP = [(186, 48, 34), (170, 38, 30), (200, 66, 40)], [(158, 30, 38), (142, 24, 34), (176, 44, 44)]
YELLOW, GOLD = [(186, 158, 66), (172, 142, 54), (198, 172, 84)], [(188, 144, 50), (174, 130, 42)]
WHITE, CREAM = [(214, 210, 196), (204, 200, 184)], [(204, 198, 172), (190, 184, 156)]
BLUE, VIOLET = [(94, 92, 154), (80, 80, 140), (110, 104, 166)], [(116, 78, 152), (100, 66, 138), (134, 94, 164)]
PALE = [(222, 214, 164), (212, 204, 150), (230, 224, 182)]


def stand_sheet():
    s = Sheet(8, 4, 128, 5)
    s.cell(0, 0, blades(GREEN, 46, .78, .40))
    s.cell(1, 0, blades(GREEN, 40, .72, .36, [(156, 150, 104), (142, 132, 96), (168, 140, 116)], share=.26, loose=2.4))
    s.cell(2, 0, blades(GREEN[:4], 52, .66, .50))
    s.cell(3, 0, blades([(104, 128, 60), (88, 114, 52), (120, 140, 70)], 34, .84, .46, [(170, 160, 118), (150, 146, 104)], share=.34, loose=0))
    s.cell(4, 0, blades([(98, 128, 60), (84, 114, 52), (112, 138, 72)], 50, .60, .60))
    s.cell(5, 0, herbs([(84, 116, 56), (74, 104, 50), (98, 126, 66)], 60, .55))
    s.cell(6, 0, blades([(78, 108, 48), (66, 96, 42), (92, 118, 58)], 16, .80, .62, broad=3))
    s.cell(7, 0, blades([(78, 112, 72), (66, 98, 62), (94, 126, 82)], 24, .97, .16, broad=1))
    s.cell(0, 1, bloomer(RED, STEM, LEAF, 'cup', .90, 6, 1.12, 24))
    s.cell(1, 1, bloomer(RED, STEM, LEAF, 'cup', .84, 8, .92, 24))
    s.cell(2, 1, bloomer(DEEP, STEM, (88, 118, 70), 'goblet', .88, 5, 1.15, 26))
    s.cell(3, 1, bloomer(DEEP, STEM, (88, 118, 70), 'goblet', .80, 7, .95, 26))
    s.cell(4, 1, bloomer(YELLOW, STEM, LEAF, 'cloud', .92, 6, 1., 22))
    s.cell(5, 1, bloomer(YELLOW, STEM, LEAF, 'cloud', .84, 7, .9, 24))
    s.cell(6, 1, bloomer(GOLD, STEM, LEAF, 'ball', .74, 11, .78, 28))
    s.cell(7, 1, bloomer(GOLD, STEM, LEAF, 'ball', .66, 13, .70, 30))
    s.cell(0, 2, bloomer(WHITE, STEM, LEAF, 'disc', .82, 9, .98, 26))
    s.cell(1, 2, bloomer(WHITE, STEM, LEAF, 'disc', .74, 11, .84, 26))
    s.cell(2, 2, bloomer(CREAM, STEM, LEAF, 'umbel', .95, 5, 1., 26))
    s.cell(3, 2, bloomer(CREAM, STEM, LEAF, 'umbel', .88, 6, .9, 26))
    s.cell(4, 2, bloomer(BLUE, STEM, LEAF, 'spike', .92, 7, 1.05, 24))
    s.cell(5, 2, bloomer(BLUE, STEM, LEAF, 'spike', .82, 9, .92, 24))
    s.cell(6, 2, bloomer(VIOLET, STEM, LEAF, 'ball', .80, 10, .98, 26))
    s.cell(7, 2, bloomer(VIOLET, STEM, (92, 122, 80), 'flag', .92, 4, 1.1, 26))
    s.cell(0, 3, bloomer(RED, STEM, LEAF, 'bud', .82, 7, 1., 26))
    s.cell(1, 3, bloomer(DEEP, STEM, (88, 118, 70), 'shut', .84, 6, 1., 26))
    s.cell(2, 3, bloomer(WHITE, STEM, LEAF, 'horn', .84, 5, 1.05, 22))      # nergiz, by the water
    s.cell(3, 3, bloomer([(168, 170, 140)], STEM, LEAF, 'shut', .74, 9, .72, 28))
    s.cell(4, 3, bloomer(PALE, (112, 122, 84), LEAF, 'moon', .92, 6, 1., 22, under=.46))
    s.cell(5, 3, bloomer(PALE, (112, 122, 84), LEAF, 'moon', .84, 7, .88, 22, under=.46))
    s.cell(6, 3, bloomer([(176, 150, 70)], STEM, LEAF, 'shut', .74, 11, .66, 26))
    s.cell(7, 3, bloomer([(100, 80, 130)], STEM, LEAF, 'shut', .78, 9, .72, 26))
    return s.done()


# ------------------------------------------------------------ leaves, blossom and big stalks: 4 x 3 cells
def blossom(seed, thick=1.):
    """the end of a bough in full bloom: dark twigs, and over them hundreds of small pale tufts, rosy where they lie in the shade"""
    def draw(d, n, g):
        g = np.random.default_rng(seed)
        ends = []
        for k in range(9):
            a = 2 * np.pi * (k + g.random() * .7) / 9
            p, v = np.array([n * .5, n * .5]) + g.normal(0, 6, 2), np.array([np.cos(a), np.sin(a)])
            for i in range(int(g.uniform(9, 15))):
                q = p + v * 3.4
                _line(d, p, q, (74, 58, 50), 2 if i < 5 else 1)
                p, v = q, unit(v + g.normal(0, .22, 2))
                ends.append((p, i))
        for layer, (many, lo, hi) in enumerate(((300, .56, .74), (330, .78, .96), (190, .98, 1.14))):
            for _ in range(int(many * thick)):
                p, i = ends[g.integers(len(ends))]
                o = p + g.normal(0, 7.5 - layer * 1.1, 2) - [0, layer * 1.4]
                if np.hypot(*(o - n / 2)) > n * .47:
                    continue
                c = np.array([(210, 188, 184), (196, 168, 170), (222, 208, 200), (204, 178, 170)][g.integers(4)], float)
                if layer == 0:
                    c = c * [.94, .82, .86]
                r = g.uniform(1.5, 2.7)
                d.ellipse([o[0] - r, o[1] - r * .85, o[0] + r, o[1] + r * .85], fill=f4(c, g.uniform(lo, hi)))
                if layer == 2 and g.random() < .3:
                    d.point((o[0], o[1]), fill=f4((150, 92, 88)))
            if layer == 1:
                for _ in range(16):                            # the first young leaves
                    p, i = ends[g.integers(len(ends))]
                    o = p + g.normal(0, 6, 2)
                    _line(d, o, o + g.normal(0, 4, 2), (128, 124, 62), 2)
    return draw


def fennel_ball(d, n, g):
    """the head of the giant fennel: rays that end in small yellow cushions, one round heap of them"""
    foot = np.array([n * .5, n - 1.])
    mid = np.array([n * .5, n * .52])
    _line(d, foot, mid + [0, 14], (134, 146, 78), 3)
    ends = []
    for k in range(26):
        a, r = np.pi * (1.10 - 1.20 * (k + .5) / 26) + g.normal(0, .05), n * g.uniform(.24, .44)
        e = mid + [np.cos(a) * r, -np.sin(a) * r * .82 + 4]
        _line(d, mid + [0, 14], e, (128, 142, 72))
        ends.append(e)
    for e in ends:
        c = np.array([(180, 156, 66), (164, 140, 54), (192, 170, 82)][g.integers(3)], float)
        for _ in range(12):
            o = e + g.normal(0, 3.6, 2) * [1.25, .8]
            d.ellipse([o[0] - 1.8, o[1] - 1.4, o[0] + 1.8, o[1] + 1.5], fill=f4(c, g.uniform(.72, 1.1)))


def feathers(d, n, g):
    """its leaves: thousandfold split, like green smoke"""
    for k in range(11):
        a = np.pi * (.12 + .76 * (k + g.random()) / 11)
        p, v = np.array([n * .5 + g.normal(0, 4), n - 2.]), np.array([np.cos(a), -np.sin(a)])
        for i in range(int(n * g.uniform(.20, .30))):
            q = p + v * 2.6
            _line(d, p, q, (92, 118, 62))
            if i > 4:
                for s in (-1, 1):
                    c = np.array([(104, 136, 70), (88, 120, 60), (120, 148, 80)][g.integers(3)], float)
                    e = np.array([-v[1], v[0]]) * s
                    _line(d, q, q + (e + v * .7) * g.uniform(3, 9) * (1 - i / 60), c)
            p, v = q, unit(v + [0, .022])


def bells(d, n, g):
    """crown imperial: a stout dark stalk, a small tuft of green on top, and under it a ring of big rust-red bells that hang upside down, each by itself"""
    _line(d, (n * .5, n - 1), (n * .5, n * .16), (92, 78, 52), 3)
    for k in range(34):                                        # leaves up to the middle of the stalk
        y, s = n * g.uniform(.60, .97), g.choice([-1, 1])
        p = np.array([n * .5, y])
        for i in range(7):
            q = p + [s * g.uniform(2, 5), -4.2 + i * .9]
            _line(d, p, q, np.array([(78, 108, 56), (68, 98, 48), (92, 120, 64)][g.integers(3)], float) * (.8 + .05 * i), 3 if i < 4 else 2)
            p = q
    for k in (1, 3, 0, 2, 4):
        back = k % 2
        x, y0 = n * .5 + (k - 2) * n * .125, round(n * (.19 if back else .23) + abs(k - 2) * 2.5)
        c = np.array((104, 46, 28) if back else (164, 78, 38), float)
        _line(d, (n * .5, n * .15), (x, y0), (88, 104, 56), 1)
        for i in range(14):                                    # narrow where it hangs, wide at its mouth
            h = i / 13
            r = n * .054 * (.34 + .56 * h ** .55) + (1.2 if i > 11 else 0)
            d.line([(x - r, y0 + i), (x + r, y0 + i)], fill=f4(np.clip(c * (.84 - .16 * h), 0, 255)))
            d.line([(x + r * .1, y0 + i), (x + r * .8, y0 + i)], fill=f4(np.clip(c * (1.16 - .16 * h), 0, 255)))
        _line(d, (x, y0 + 14), (x, y0 + 17), (178, 150, 84))
    for k in range(13):
        a = np.pi * (.10 + .80 * (k + g.random()) / 13)
        e = np.array([n * .5 + np.cos(a) * n * .13, n * .16 - np.sin(a) * n * .13])
        _line(d, (n * .5 + np.cos(a) * 3, n * .16), e, np.array([(76, 106, 54), (66, 94, 46), (90, 118, 64)][g.integers(3)], float), 3)


def plant_sheet():
    from plants import leaf_clump as one
    s = Sheet(4, 3, 128, 7)

    def full(*a, **k):                                         # leaves in the middle, too
        top, low = one(*a, **k), one(*a, **{**k, 'spread': k['spread'] * .55, 'many': k['many'] // 2, 'bright': tuple(v * .82 for v in k['bright'])})
        return np.where(top[..., 3:] > 0, top, low)
    s.cell(0, 0, blossom(3), .04)
    s.cell(1, 0, blossom(8, .8), .04)
    s.paste(2, 0, full(SCANS, 'leaves_oak-green', 2, many=78, sat=.62, bright=(.30, .70), tint=(1., 1., .52), size=.17, spread=.42))
    s.paste(3, 0, full(SCANS, 'leaves_oak-green', 7, many=60, sat=.62, bright=(.36, .80), tint=(1.04, 1., .50), size=.17, spread=.42))
    s.cell(0, 1, fennel_ball)
    s.cell(1, 1, feathers)
    s.cell(2, 1, bells)
    s.paste(3, 1, full(SCANS, 'leaves_beech', 5, many=130, sat=.50, bright=(.24, .62), tint=(.92, 1., .56), size=.09, spread=.44))
    white = s.a[128:256, 384:512].copy()                      # hawthorn: the same small leaves with white tufts over them
    g = np.random.default_rng(4)
    on = np.argwhere(white[..., 3] > 0)
    yy, xx = np.mgrid[:128, :128]
    for y, x in on[g.choice(len(on), 60, replace=False)]:
        m = (np.hypot(yy - y, (xx - x) * .8) < g.uniform(2, 3.8)) & (white[..., 3] > 0)
        white[m, :3] = np.array((206, 200, 184)) * g.uniform(.82, 1.05)
    s.paste(0, 2, white)
    s.cell(1, 2, blades([(96, 128, 70), (84, 116, 62), (110, 140, 80)], 20, .92, .30, broad=2))
    stem = np.zeros((128, 128, 4), np.uint8)
    u = np.linspace(-1, 1, 128)[None, :, None]
    stem[..., :3] = np.clip(np.array((124, 142, 78)) * (1.04 - .30 * np.abs(u + .25)) * g.uniform(.93, 1.05, (1, 128, 1)), 0, 255)
    stem[..., 3] = 255
    s.paste(2, 2, stem)
    return s, s.done()


# ------------------------------------------------------------ trees
def crown(heaps, mid, reach, boxes, cards, card, seed, flat=.62):
    """leaves or blossom in round heaps"""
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
            open_ = np.clip(.26 + .62 * deep ** 1.6 + .26 * d[1], .16, 1)
            s = card * g.uniform(.75, 1.15) * .5
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            e = unit(e + out * g.normal(0, .35))
            k.add(at - w * s, e * s, w * s * 2, boxes[g.integers(len(boxes))], face=unit(out + [0, .35, 0]), col=(open_, .5, 0, 1))
    return k.got()


def wood_of(sticks, seed, trunk, lo, hi, cell, off, mossy=3.):
    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), min(trunk, .9) * .28)
        turned = p[..., 1] * .9                                 # old fruit wood winds round itself
        q = np.stack([p[..., 0] * np.cos(turned) - p[..., 2] * np.sin(turned), p[..., 1] * .22, p[..., 0] * np.sin(turned) + p[..., 2] * np.cos(turned)], -1)
        return o + min(trunk, .8) * (.20 * noise(q, min(trunk, .8) * .9, seed, 2, kind='lump') + .05 * noise(q, .22, seed + 3, 2, kind='lump'))
    v, n, t = carve(f, lo, hi, cell, off)
    c = np.stack([.42 + .58 * nooks(f, v, n, .9, 4), step(.25, .75, n[:, 1] + .3 * noise(v, .5, seed, 2)) * step(mossy, .4, v[:, 1]) * .8, 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    uv = np.stack([np.arctan2(v[:, 0], v[:, 2]) / np.pi * max(1, round(trunk * 3.2)) * .5, v[:, 1] * .5], 1)
    return dict(v=v, n=n, c=c, t=t, uv=uv)


def old_blossom(boxes, seed=77):
    """the old pear tree on the hill: a short thick trunk that the wind has bent and wound, three heavy arms and a wide low crown, all of it in bloom"""
    g = np.random.default_rng(seed)
    r0 = .74
    knee = np.array([.95, 2.5, .25])
    sticks = [((0, -.7, 0), (.22, 1.1, -.12), r0 * 1.15, r0 * .84), ((.22, 1.1, -.12), knee, r0 * .84, r0 * .88)]
    for i in range(8):
        a, far = 2 * np.pi * (i + g.random() * .5) / 8, g.uniform(1.4, 2.3)
        sticks.append(((np.cos(a) * far, -.40, np.sin(a) * far), (np.cos(a) * .5, .55, np.sin(a) * .5), .09, .32))
    heaps = []
    for a, far, up in ((.15, 7.2, 5.4), (.95, 5.0, 7.6), (1.8, 6.0, 6.2), (2.7, 4.6, 8.0), (3.4, 6.4, 5.2), (4.3, 5.4, 7.0), (5.2, 6.6, 5.6), (5.9, 3.6, 8.8), (2.2, 2.0, 9.2)):
        d = np.array([np.cos(a), 0, np.sin(a)])
        e = np.array([-d[2], 0, d[0]])
        p, r = knee + d * .25, .36 if up < 7 else .30
        for i in range(5):
            f = (i + 1) / 5
            q = knee + d * far * f + e * far * .15 * np.sin(f * 5 + a * 3) + [0, (up - 2.5) * f ** .75 + .45 * np.sin(f * 4.2 + a * 2), 0] + g.normal(0, .10, 3)
            r1 = max(r * .70, .045)
            sticks.append((p, q, r, r1))
            if i >= 1:
                heaps.append((q + [0, .45, 0] + g.normal(0, .35, 3), g.uniform(1.05, 1.5)))
                if i < 4:
                    s = g.choice([-1, 1])
                    t = q + (d * .5 + e * s) * g.uniform(.9, 1.6) + [0, g.uniform(.2, .9), 0]
                    sticks.append((q, t, r1 * .62, .04))
                    heaps.append((t + [0, .3, 0], g.uniform(.85, 1.25)))
            p, r = q, r1
    one = wood_of(sticks, seed, .72, [-8, -.8, -8], [9, 9.6, 8], .085, .014, 1.6)
    one['leaves'] = crown(heaps, np.array([.9, 5.6, 0]), [7.6, 4.2, 7.6], boxes, 17, 1.30, seed + 1)
    return one


def fennel(boxes, seed, tall=2.7):
    """a giant fennel, taller than a man: one stalk as thick as an arm, few side stalks, each with a yellow ball, and a heap of feathery leaves. All of it one sheet of cards"""
    g = np.random.default_rng(seed)
    ball, leaf, stem = boxes
    k = Cards()
    v, n, uv, c, t = [], [], [], [], []

    def stalk(a, b, r0, r1):
        a, b = np.asarray(a, float), np.asarray(b, float)
        i0 = sum(map(len, v))
        up = unit(b - a)
        x = unit(np.cross(up, [.3, .1, 1]))
        z = np.cross(up, x)
        an = np.linspace(0, 2 * np.pi, 5)[:-1]
        ring = np.cos(an)[:, None] * x + np.sin(an)[:, None] * z
        u = stem[0] + (stem[2] - stem[0]) * np.array([.1, .4, .7, .95])
        v.append(np.concatenate([a + ring * r0, b + ring * r1]))
        n.append(np.concatenate([ring, ring]))
        uv.append(np.concatenate([np.stack([u, np.full(4, stem[3] - .02)], 1), np.stack([u, np.full(4, stem[1] + .02)], 1)]))
        c.append(np.column_stack([np.full(8, .9), np.repeat([a[1], b[1]], 4) / tall * .5, np.zeros(8), np.ones(8)]))
        t.append(np.concatenate([[[i, i + 4, (i + 1) % 4], [(i + 1) % 4, i + 4, (i + 1) % 4 + 4]] for i in range(4)]) + i0)

    def head(at, up, size):
        a = g.random() * np.pi
        for j in range(2):                                     # beside each other like an open book
            r = np.array([np.cos(a + j * 1.9), 0, np.sin(a + j * 1.9)])
            k.add(at - up * size * .55 + (0 if j == 0 else 1) * (np.array([np.cos(a), 0, np.sin(a)]) * .10), r * size * .5, up * size, ball, face=unit(up + r * .1), col=(1, .5, 0, 1))
    lean = np.array([g.normal(0, .05), 1, g.normal(0, .05)])
    top = lean * tall * .92
    stalk([0, -.1, 0.], top * .5, .042, .034)
    stalk(top * .5, top, .034, .018)
    head(top + [0, .06, 0], unit(lean), .70)
    for i in range(g.integers(4, 7)):
        f = g.uniform(.50, .88)
        a = i * 2.4 + g.random()
        d = np.array([np.cos(a), 0, np.sin(a)])
        e = top * f + d * g.uniform(.24, .42) + [0, g.uniform(.24, .44), 0]
        stalk(top * f, e, .013, .009)
        head(e + [0, .03, 0], unit(d * .25 + [0, 1, 0]), g.uniform(.34, .50))
    for i in range(9):
        a = i * .9 + g.random() * .4
        d = np.array([np.cos(a), 0, np.sin(a)])
        s, y = g.uniform(.8, 1.2), .0 if i < 6 else g.uniform(.3, .8)
        k.add(d * .05 + [0, y, 0], np.array([-d[2], 0, d[0]]) * s * .5, (d * .75 + [0, .72, 0]) * s, leaf, face=unit(d * .3 + [0, 1, 0]), col=(.66, .1, 0, 1), top=(1, .5, 0, 1))
    lv, ln, lu, lc, lt = k.got()
    i0 = sum(map(len, v))
    whole = (np.concatenate(v + [lv]), np.concatenate(n + [ln]), np.concatenate(uv + [lu]), np.concatenate(c + [lc]), np.concatenate(t + [lt + i0]))
    stalks = (np.concatenate(v), np.concatenate(n), np.concatenate(uv), np.concatenate(c), np.concatenate(t))
    return dict(whole=whole, stalks=tuple(q[:16] if i < 4 else q[:16] for i, q in enumerate(stalks)), leaves=(lv, ln, lu, lc, lt))


def imperial(box, leaf, seed):
    """a crown imperial: two pictures of it like an open book"""
    g = np.random.default_rng(seed)
    k = Cards()
    for j in range(2):
        a = seed + j * 1.75
        r = np.array([np.cos(a), 0, np.sin(a)])
        k.add(np.array([-r[2], 0, r[0]]) * .05 * (j * 2 - 1), r * .44, np.array([0, .92, 0]), box, face=unit(np.array([-r[2], .8, r[0]])), col=(.85, .06, 0, 1), top=(1, .30, 0, 1))
    return k.got()


def bush(boxes, seed, tall=1.9, wide=2.8):
    """a hawthorn that sheep have kept low"""
    g = np.random.default_rng(seed)
    heaps = [(np.array([np.cos(a) * wide * .26, tall * h, np.sin(a) * wide * .26]), wide * .24) for a, h in ((0, .48), (1.3, .56), (2.6, .46), (3.9, .58), (5.2, .5))] + [(np.array([0, tall * .74, 0]), wide * .23)]
    return crown(heaps, np.array([0, tall * .5, 0]), [wide * .5, tall * .5, wide * .5], boxes, 9, wide * .40, seed)


def boulder(seed, flat=.62):
    g = np.random.default_rng(seed)
    cuts = [(unit(g.normal(0, 1, 3) * [1, .7, 1]), g.uniform(.62, .86)) for _ in range(9)]

    def f(p):
        q = p / [1, flat, .82]
        o = np.linalg.norm(q, axis=-1) - 1
        for d, r in cuts:
            o = np.maximum(o, q @ d - r)
        return (o + .10 * noise(p, .8, seed, 3) + .03 * noise(p, .2, seed + 2, 2)) * .6
    v, n, t = carve(f, [-1.2, -.7, -1.1], [1.2, .9, 1.1], .075, .010)
    c = np.stack([.45 + .55 * step(-.4, .3, v[:, 1]), step(.35, .85, n[:, 1] + .35 * noise(v, .5, seed + 5, 2)) * .75, 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    return dict(v=v, n=n, c=c, t=t)


def swing(high=3.1, wide=.62):
    """a board on two ropes under the strong arm of the old tree. Its place is the arm; it hangs down from there"""
    v, n, t, c = [], [], [], []

    def box(lo, hi, wood):
        lo, hi = np.array(lo, float), np.array(hi, float)
        for a in range(3):
            for s in (0, 1):
                e, f = (a + 1) % 3, (a + 2) % 3
                p = np.zeros((4, 3))
                p[:, a] = (lo, hi)[s][a]
                p[:, e] = [lo[e], hi[e], hi[e], lo[e]]
                p[:, f] = [lo[f], lo[f], hi[f], hi[f]]
                k = sum(map(len, v))
                m = np.zeros(3)
                m[a] = s * 2 - 1
                q = np.array([[0, 1, 2], [0, 2, 3]]) if s else np.array([[0, 2, 1], [0, 3, 2]])
                v.append(p), n.append(np.tile(m, (4, 1))), t.append(q + k), c.append(np.tile([.95, 0, wood, 1.], (4, 1)))
    for s in (-1, 1):
        x = s * wide * .42
        for i in range(6):                                     # rope, in lengths that hang a little apart
            y0, y1 = -high * i / 6, -high * (i + 1) / 6
            box([x - .017, y1, -.017], [x + .017, y0, .017], 0)
        box([x - .035, -.22, -.035], [x + .035, .10, .035], 0)
        box([x - .032, -high - .09, -.032], [x + .032, -high + .05, .032], 0)
    box([-wide / 2, -high - .045, -.13], [wide / 2, -high, .13], 0)
    return dict(v=np.concatenate(v), n=np.concatenate(n), t=np.concatenate(t), c=np.concatenate(c))


if __name__ == '__main__':
    from PIL import Image
    a = stand_sheet()
    b = Image.new('RGBA', (1024, 512), (52, 66, 40, 255))
    b.alpha_composite(Image.fromarray(a))
    b.convert('RGB').resize((2048, 1024), 0).save('/tmp/w/stand.png')
    a = plant_sheet()[1]
    b = Image.new('RGBA', (512, 384), (70, 88, 96, 255))
    b.alpha_composite(Image.fromarray(a))
    b.convert('RGB').resize((1024, 768), 0).save('/tmp/w/plants.png')

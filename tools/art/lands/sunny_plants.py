"""What grows on the sunny hills: olive trees with hollow, twisted trunks, cypresses, umbrella pines, holm oaks, lavender in rows, ripe wheat, broom and thyme."""
import hashlib
import inspect
import os
import pickle

import numpy as np
from PIL import Image, ImageDraw

import landkit as kit
from landkit import carve, noise, nooks, smin, step, thin_more, unit
from plants import Cards, _line, fewer_cards, seg


def _source(f, seen):
    """its own lines and those of all it calls in here"""
    if f.__name__ in seen:
        return ''
    seen.add(f.__name__)
    code, them = [f.__code__], globals()
    names = set()
    while code:
        c = code.pop()
        names |= set(c.co_names)
        code += [q for q in c.co_consts if hasattr(q, 'co_names')]
    return inspect.getsource(f) + ''.join(_source(them[n], seen) for n in sorted(names) if inspect.isfunction(them.get(n)))


def kept(f):
    """trees that have not changed are not grown again"""
    def g(*a, **k):
        key = hashlib.md5(repr((f.__name__, a, k)).encode() + _source(f, set()).encode()).hexdigest()
        path = '/tmp/lands_sunny_%s.pickle' % key
        if not os.path.exists(path):
            pickle.dump(f(*a, **k), open(path, 'wb'), 4)
        return pickle.load(open(path, 'rb'))
    return g


# ------------------------------------------------------------ small pictures
def clump(seed, tones, long, wide, many, spread=.36, dots=128, back=.55, out_=1.1, stem=None, tuft=1):
    """the end of a bough: many narrow leaves that point outwards, dark ones behind, light ones in front. long, wide: of a leaf, as parts of the picture"""
    g = np.random.default_rng(seed)
    k = 4
    im = Image.new('RGBA', (dots * k, dots * k))
    d = ImageDraw.Draw(im)
    n = dots * k
    for i in range(many):
        f = i / many
        a, r = g.random() * 2 * np.pi, g.random() ** .6 * spread * (1 - .25 * f)
        foot = np.array([.5 + np.cos(a) * r, .5 - np.sin(a) * r * .9]) * n
        turn = a + g.normal(0, .55)
        for j in range(tuft):
            b = turn * out_ + (g.normal(0, .5) if tuft > 1 else 0)
            v = np.array([np.cos(b), -np.sin(b)])
            s = np.array([v[1], -v[0]])
            ll, w = long * n * g.uniform(.7, 1.15), wide * n * g.uniform(.8, 1.2)
            t = np.array(tones[g.integers(len(tones))], float) * (back + (1.08 - back) * f) * g.uniform(.88, 1.1)
            c = tuple(int(x) for x in np.clip(t, 0, 255)) + (255,)
            tip = foot + v * ll
            m = foot + v * ll * .45
            d.polygon([tuple(foot), tuple(m + s * w), tuple(tip), tuple(m - s * w)], fill=c)
        if stem and i % 5 == 0:
            d.line([tuple(foot), tuple(foot + v * ll * .6)], fill=stem + (255,), width=k)
    a = np.asarray(im, float)
    q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(dots, k, dots, k, 4).mean((1, 3))
    hard = q[..., 3] > 92
    return np.dstack([np.where(hard[..., None], np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255), 0), hard * 255]).astype(np.uint8)


def flames(tones, many=26):
    """a cypress' outer twigs: tongues that all point up, for its ragged edge"""
    def draw(d, n, g):
        for i in range(many):
            x, y = n * (.5 + g.normal(0, .17)), n * g.uniform(.45, 1.0)
            h = n * g.uniform(.22, .42) * (1 - abs(x / n - .5))
            t = np.array(tones[g.integers(len(tones))], float) * (.62 + .5 * i / many)
            lean = (x / n - .5) * .5
            for k in range(int(h)):
                f = k / h
                w = 3.4 * np.sin(np.pi * min(f * .9 + .12, 1)) ** .7
                q = np.array([x + lean * k + g.normal(0, .5), y - k])
                _line(d, q - [w, 0], q + [w, 0], np.clip(t * (.8 + .4 * f) * g.uniform(.86, 1.12), 0, 255))
    return draw


def wheat(stalks, ears, many=30, tall=.93):
    """ripe wheat: stalks close together, their heavy ears bowing to one side"""
    def draw(d, n, g):
        for i in range(many):
            x = n * (.06 + .88 * (i + g.random()) / many)
            h = n * tall * g.uniform(.74, 1.)
            t = np.array(stalks[g.integers(len(stalks))], float)
            lean = g.normal(.05, .06)
            p = np.array([x, n - 1.])
            for k in range(8):
                q = np.array([x + lean * h * ((k + 1) / 8) ** 2, n - 1 - h * .84 * (k + 1) / 8])
                _line(d, p, q, t * (.50 + .55 * k / 8), 1)
                p = q
            e = np.array(ears[g.integers(len(ears))], float)
            v = np.array([.30 + lean * 2, -1.])
            for k in range(9):
                q = p + v * 1.6
                w = 1.6 * np.sin(np.pi * (k + 1.5) / 11)
                _line(d, q - [w, 0], q + [w, 0], np.clip(e * g.uniform(.85, 1.12), 0, 255))
                if k % 2 == 0:                                # its beard
                    _line(d, q, q + [g.uniform(.5, 3.), -5.5], e * .86)
                p = q
                v = v + [.055, .05]
    return draw


def spikes(heads, stem, many=24, tall=.95, fan=.55, low=.0, leaf=None):
    """lavender: a cushion of grey green leaves, and thin stalks in a fan with a long head on each"""
    def draw(d, n, g):
        if leaf:
            for i in range(110):
                a = g.normal(0, .8)
                p = np.array([n * (.5 + g.normal(0, .15)), n - 1 - n * low * g.random()])
                _line(d, p, p + np.array([np.sin(a), -np.cos(a)]) * n * g.uniform(.12, .28), np.array(leaf[g.integers(len(leaf))]) * g.uniform(.65, 1.1), 2)
        for i in range(many):
            a = fan * (2 * (i + g.random()) / many - 1)
            h = n * tall * g.uniform(.70, 1.) * (1 - .25 * a * a)
            p, v = np.array([n * (.5 + .16 * a), n - 1.]), np.array([np.sin(a), -np.cos(a)])
            e = p + v * h
            e[0] = np.clip(e[0], 4, n - 5)
            _line(d, p, e, np.array(stem) * g.uniform(.7, 1.1), 1)
            c = np.array(heads[g.integers(len(heads))], float)
            long = h * g.uniform(.24, .34)
            for k in range(int(long)):
                q = e + v * -k
                w = (2.1 if n >= 128 else 1.4) * np.sin(np.pi * min(k / long * .8 + .16, 1)) ** .6
                if k % 6 == 5:
                    w *= .5
                _line(d, q - [w, 0], q + [w, 0], np.clip(c * g.uniform(.74, 1.16) * (1.1 - .3 * k / long), 0, 255))
    return draw


def oats(tones, heads, many=20, tall=.95):
    """dry wild grass: thin, golden, with small nodding ears"""
    def draw(d, n, g):
        for i in range(many * 2):                             # short leaves at the foot
            x = n * (.5 + g.normal(0, .15))
            _line(d, (x, n - 1), (x + g.normal(0, 13), n - n * g.uniform(.10, .38)), np.array(tones[g.integers(len(tones))]) * g.uniform(.6, 1.), 1)
        for i in range(many):
            x = n * (.5 + g.normal(0, .13))
            h, lean = n * tall * g.uniform(.5, 1.), (x / n - .5) * 1.1 + g.normal(.12, .16)
            p = np.array([x, n - 1.])
            t = np.array(tones[g.integers(len(tones))], float)
            for k in range(12):
                f = (k + 1) / 12
                q = np.array([x + lean * n * .42 * f ** 2.2, n - 1 - h * f * (1 - .10 * abs(lean) * f)])
                _line(d, p, q, np.clip(t * (.62 + .46 * f), 0, 255), 1)
                if k > 7 and g.random() < .8:
                    c = np.array(heads[g.integers(len(heads))], float) * g.uniform(.86, 1.1)
                    e = q + [np.sign(lean) * g.uniform(1, 5), g.uniform(0, 4)]
                    _line(d, q, e, np.clip(c, 0, 255), 1)
                    _line(d, e, e + [0, 2], np.clip(c, 0, 255), 2)
                p = q
    return draw


def broom(stems, gold, many=60):
    """broom: green rods without leaves, and yellow all along them"""
    def draw(d, n, g):
        for i in range(many):
            a = g.normal(0, .55)
            p = np.array([n * (.5 + g.normal(0, .06)), n - 1.])
            v = np.array([np.sin(a), -np.cos(a)])
            h = n * g.uniform(.55, .96) * (1 - .22 * abs(a))
            t = np.array(stems[g.integers(len(stems))], float) * (.6 + .5 * i / many)
            for k in range(int(h / 3)):
                q = p + v * 3
                _line(d, p, q, np.clip(t, 0, 255), 1)
                if k * 3 > h * .42 and g.random() < .55:
                    c = np.array(gold[g.integers(len(gold))], float) * g.uniform(.8, 1.08)
                    e = q + g.normal(0, 1.6, 2)
                    d.rectangle([e[0], e[1], e[0] + g.integers(1, 3), e[1] + 1], fill=tuple(int(x) for x in np.clip(c, 0, 255)) + (255,))
                p = q
                v = unit(v + g.normal(0, .05, 2) + [np.sign(a) * .006, 0])
    return draw


def poppies(reds, stem, many=8):
    """poppies seen from the side: thin hairy stalks, each with one red bowl"""
    def draw(d, n, g):
        for i in range(many):
            x = n * (.5 + g.normal(0, .19))
            h = n * g.uniform(.45, .92)
            top = np.array([np.clip(x + g.normal(0, .07) * n, 9, n - 10), n - h])
            m = (np.array([x, n - 1.]) + top) / 2 + [g.normal(0, 3), 0]
            _line(d, (x, n - 1), m, stem, 1)
            _line(d, m, top, stem, 1)
            c = np.array(reds[g.integers(len(reds))], float)
            w, hh = g.uniform(5, 7.5), g.uniform(5, 7)
            for k in range(int(hh)):                          # a bowl: wide at its rim
                f = k / hh
                ww = w * (1 - .62 * f ** 2.2)
                _line(d, top + [-ww, k - hh], top + [ww, k - hh], np.clip(c * (1.12 - .5 * f) * (1 if k % 3 else .86), 0, 255))
            d.rectangle([top[0] - 1, top[1] - hh + 1, top[0] + 1, top[1] - hh + 2], fill=(38, 26, 30, 255))
            for _ in range(4):
                p = np.array([x + g.normal(0, 5), n - 1.])
                _line(d, p, p + [g.normal(0, 8), -n * g.uniform(.08, .22)], np.array(stem) * .85, 2)
    return draw


# ------------------------------------------------------------ trees
def pinned(heaps, boxes, mid, half, cards, card, g, flat=.75, up=.35, squash=1., droop=0., low=.24, back=True):
    """leaves on round heaps: cards that lie on their skin and look outwards"""
    k = Cards()
    for c0, r in heaps:
        for j in range(cards):
            y = 1 - (1.75 if back else 1.25) * (j + .5) / cards
            a = j * 2.39996 + g.random() * .5
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y, np.sin(a) * q])
            p = c0 + d * r * np.array([1, flat, 1]) * g.uniform(.72, 1.08)
            out = unit(d + (p - mid) / half * .6)
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            e = unit(e + out * g.normal(0, .35))
            s = card * g.uniform(.75, 1.15) * .5
            deep = np.clip(np.linalg.norm((p - mid) / half), 0, 1)
            open_ = np.clip(.26 + .66 * deep ** 1.5 + .20 * d[1], low, 1)
            k.add(p - w * s * squash - [0, droop * s, 0], e * s, w * s * 2 * squash, boxes[g.integers(len(boxes))], face=unit(out + [0, up, 0]), col=(open_, .5, 0, 1))
    return k.got()


def skin(f, lo, hi, cell, off, wrap, open_reach=.35, dark=None):
    v, n, t = carve(f, lo, hi, cell, off)
    o = nooks(f, v, n, open_reach, 4)
    c = np.stack([.22 + .78 * o, 0 * o, 0 * o, 0 * o + 1], 1)
    uv = np.stack([np.arctan2(v[:, 0], v[:, 2]) / np.pi * wrap * .5, v[:, 1] * .5], 1)
    return v, n, c, t, uv


@kept
def olive(seed, tall, wide, trunk, foot, strands, boxes, fork=.27, twist=1.1, lumps=13, cards=13, card=1.15, cell=.07, off=.02, gap=.0, limbs=6, lean=.25):
    """an olive tree: its trunk is not one stem but several that have grown together, turned round each other and rotted away between them. trunk: how thick it is
    at its waist, foot: how wide it stands on the ground"""
    g = np.random.default_rng(seed)
    hf = tall * fork
    tip = np.array([g.normal(0, lean), 0, g.normal(0, lean)])
    way = lambda y: tip * (y / hf) ** 1.5
    paths = []
    for i in range(strands):
        a0 = 2 * np.pi * (i + g.uniform(-.25, .25)) / strands
        thick = trunk * g.uniform(.30, .44) * (1.9 / strands ** .5)
        pts = []
        for y in np.linspace(-.35, hf * g.uniform(.94, 1.12), 11):
            yy = max(y, 0)
            r = (trunk * .5 - thick * .35) * (1 + .30 * (yy / hf) ** 2) + (foot - trunk) * .5 * np.exp(-yy / (hf * .26)) * g.uniform(.85, 1.15) + gap
            a = a0 + twist * yy / hf + .18 * np.sin(yy * 3.1 + i)
            pts.append((way(yy) + [np.cos(a) * r, y, np.sin(a) * r], thick * (1 + .5 * np.exp(-yy / (hf * .2))) * (1 - .15 * yy / hf)))
        paths.append(pts)
    mid = np.array([tip[0], tall * .66, tip[2]])
    heaps = []
    for i in range(lumps):
        y = 1 - 1.55 * (i + .5) / lumps
        r = np.sqrt(max(1 - y * y, 0))
        a = i * 2.39996 + g.normal(0, .3)
        c = mid + np.array([np.cos(a) * r * wide * .5 * .74, y * tall * .27, np.sin(a) * r * wide * .5 * .74]) * g.uniform(.82, 1.14)
        heaps.append((c, wide * g.uniform(.125, .185)))
    sticks = []
    for i in range(limbs):                                     # each strand goes on as a crooked limb
        a, ra = paths[i % strands][-1]
        c, r = heaps[(i * 2 + 1) % lumps]
        b = a + (c - a) * .5 + g.normal(0, .22, 3) * [1, .4, 1] + [0, .12, 0]
        sticks += [(a, b, ra * .82, ra * .46), (b, c, ra * .46, ra * .14)]
        c2, _ = heaps[(i * 2 + 4) % lumps]
        sticks.append((b, b + (c2 - b) * .8, ra * .34, ra * .10))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for pts in paths:
            one = np.full(p.shape[:-1], 9.)
            for (a, ra), (b, rb) in zip(pts[:-1], pts[1:]):
                one = smin(one, seg(p, a, b, ra, rb), .05)
            o = smin(o, one, trunk * .10)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), trunk * .10)
        m = o < .6
        if m.any():
            q = p[m]
            a = np.arctan2(q[:, 0], q[:, 2]) + twist * q[:, 1] / hf
            w = np.stack([np.cos(a) * 2.2, q[:, 1] * .55, np.sin(a) * 2.2], -1)      # its ribs turn with it
            o[m] += trunk * .11 * noise(w, .55, seed, 3, kind='lump') + trunk * .06 * noise(q, trunk * .36, seed + 3, 3)
        return o
    r = max(foot * .85, wide * .34)
    v, n, c, t, uv = skin(f, [-r, -.3, -r], [r, tall * .86, r], cell, off, max(1, round(trunk * 3)))
    c[:, 1] = step(.35, .8, n[:, 1] + .4 * noise(v, .5, seed + 7, 2)) * step(tall * .4, .3, v[:, 1]) * .75      # lichen
    leaves = pinned(heaps, boxes, mid, np.array([wide * .5, tall * .30, wide * .5]), cards, card, g, .72, .5, 1., .25)
    return dict(v=v, n=n, c=c, t=t, uv=uv, leaves=leaves, tall=tall)


@kept
def cypress(seed, tall, wide, boxes, cards=110):
    """a dark flame: a closed body with deep upright folds, and tongues of leaf along its edge"""
    g = np.random.default_rng(seed)
    bow = g.normal(0, .02, 2) * tall
    prof = lambda k: wide * .5 * np.clip(step(-.05, .13, k), .0, 1) * np.clip(1 - np.maximum(k - .16, 0) / .86, 0, 1) ** .78 * (.92 + .10 * np.sin(k * 9 + seed))
    split = [(g.uniform(.42, .7), g.random() * 6.28, g.uniform(.55, .8)) for _ in range(3)]      # some have a second tip beside the first

    def f(p):
        k = p[..., 1] / tall
        x, z = p[..., 0] - bow[0] * k ** 2, p[..., 2] - bow[1] * k ** 2
        a = np.arctan2(x, z)
        r = np.hypot(x, z)
        q = np.stack([np.cos(a) * 1.3, p[..., 1] * .26, np.sin(a) * 1.3], -1)
        out = prof(k) * (1 + .34 * noise(q, 1.1, seed, 3, .55) + .16 * noise(q * [3, 2.2, 3], 1.1, seed + 1, 2))
        o = (r - out) * .8
        for h, b, much in split:                               # tongues that stand off
            c = np.stack([x - np.sin(b) * prof(h) * .75, p[..., 1] - tall * h, z - np.cos(b) * prof(h) * .75], -1)
            o = smin(o, (np.linalg.norm(c / [1, 5.2, 1], axis=-1) - wide * .17 * much) * .8, .06)
        o = np.maximum(o, tall * .035 - p[..., 1])
        return smin(o, seg(p, (0, -.4, 0), (0, tall * .2, 0), .16 + wide * .03, .10), .05)
    w = wide * .85 + abs(bow).max()
    v, n, t = carve(f, [-w, -.3, -w], [w, tall * 1.03, w], max(tall / 90, .09), .03)
    o = nooks(f, v, n, .35, 4)
    low = step(tall * .045, tall * .03, v[:, 1])
    c = np.stack([(.28 + .72 * o) * (.62 + .38 * step(0, .25, v[:, 1] / tall)), low, 0 * o, 0 * o + 1], 1)
    k = Cards()
    for i in range(cards):
        h = .05 + .92 * ((i + .5) / cards) ** 1.05
        a = i * 2.39996 + g.normal(0, .2)
        d = np.array([np.sin(a), 0, np.cos(a)])
        e = np.array([d[2], 0, -d[0]])
        q = np.array([bow[0] * h * h, 0, bow[1] * h * h]) + d * prof(h) * g.uniform(.80, 1.0) + [0, h * tall, 0]
        s = wide * g.uniform(.34, .50) * (1 - .45 * h - .30 * step(.75, 1., h))
        up = unit(np.array([0, 1, 0]) + d * g.uniform(.0, .26) + e * g.normal(0, .10)) * s * 2.1
        k.add(q - up * .42, e * s * .8 + d * s * g.normal(0, .3), up, boxes[g.integers(len(boxes))], face=unit(d + [0, .25, 0]), col=(.62, .15, 0, 1), top=(1, .5, 0, 1))
    return dict(v=v, n=n, c=c, t=t, uv=np.stack([np.arctan2(v[:, 0], v[:, 2]) / np.pi, v[:, 1] * .5], 1), leaves=k.got(), tall=tall)


@kept
def umbrella(seed, tall, wide, boxes, lumps=17, cards=11, card=1.7):
    """a stone pine: a bare red trunk, arms that all begin at one height, and a flat dome on top"""
    g = np.random.default_rng(seed)
    bow = np.array([g.normal(0, .9), 0, g.normal(0, .9)])
    knee = np.array([0, tall * .62, 0]) + bow
    tr = .030 * tall
    sticks = [((0, -.4, 0), bow * .35 + [0, tall * .3, 0], tr * 1.3, tr), (bow * .35 + [0, tall * .3, 0], knee, tr, tr * .8)]
    heaps = []
    mid = np.array([bow[0], tall * .84, bow[2]])
    for i in range(lumps):
        r = np.sqrt((i + .4) / lumps)
        a = i * 2.39996 + g.normal(0, .2)
        c = mid + np.array([np.cos(a) * r * wide * .42, tall * .11 * (1 - 1.5 * r * r) + g.normal(0, .12), np.sin(a) * r * wide * .42])
        heaps.append((c, wide * g.uniform(.125, .16)))
        if i % 2 == 1 or i < 4:
            b = knee + (c - knee) * .5 + [0, -.05 * tall * r, 0]
            sticks += [(knee - [0, g.uniform(0, .9), 0], b, tr * .42, tr * .24), (b, c - [0, .1, 0], tr * .24, tr * .09)]

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), tr * .4)
        return o + tr * .12 * noise(p * [1, .4, 1], tr * 1.4, seed, 2, kind='lump')
    w = wide * .45
    v, n, c, t, uv = skin(f, [-w, -.35, -w], [w, tall * .97, w], .11, .03, 2)
    leaves = pinned(heaps, boxes, mid - [0, tall * .1, 0], np.array([wide * .5, tall * .24, wide * .5]), cards, card, g, .52, .7, .9, 0., .3, False)
    return dict(v=v, n=n, c=c, t=t, uv=uv, leaves=leaves, tall=tall)


@kept
def oak(seed, tall, wide, boxes, lumps=15, cards=12, card=1.5, trunk=.30):
    """a holm oak: low, round and dense, dark leaves nearly down to the ground"""
    g = np.random.default_rng(seed)
    heaps = []
    mid = np.array([0, tall * .58, 0])
    for i in range(lumps):
        y = 1 - 1.70 * (i + .5) / lumps
        r = np.sqrt(max(1 - y * y, 0))
        a = i * 2.39996 + g.normal(0, .25)
        heaps.append((mid + np.array([np.cos(a) * r * wide * .36, y * tall * .32, np.sin(a) * r * wide * .36]) * g.uniform(.88, 1.1), wide * g.uniform(.15, .20)))
    k0 = np.array([g.normal(0, .2), tall * .26, g.normal(0, .2)])
    sticks = [((0, -.4, 0), k0, trunk * 1.2, trunk * .8)]
    for i in range(6):
        c, r = heaps[(i * 2 + 1) % lumps]
        sticks.append((k0, c, trunk * .5, trunk * .14))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), trunk * .3)
        return o + trunk * .16 * noise(p * [1, .3, 1], trunk, seed, 2, kind='lump')
    w = wide * .42
    v, n, c, t, uv = skin(f, [-w, -.35, -w], [w, tall * .9, w], .10, .03, 2)
    leaves = pinned(heaps, boxes, mid, np.array([wide * .5, tall * .42, wide * .5]), cards, card, g, .82, .4)
    return dict(v=v, n=n, c=c, t=t, uv=uv, leaves=leaves, tall=tall)


# ------------------------------------------------------------ cushions and rows
def cushion(seed, wide, tall, boxes, cards=9, lay=.5, card=.9, body=True):
    """a low round bush: a small dark body and cards that lean outwards all round. Gives (v, n, t, c) of the body or None, and the cards"""
    g = np.random.default_rng(seed)
    k = Cards()
    for i in range(cards):
        a = i * 2.39996 + g.normal(0, .25)
        q = np.sqrt((i + .3) / cards)
        d = np.array([np.cos(a), 0, np.sin(a)])
        e = np.array([-d[2], 0, d[0]])
        w = wide * card * g.uniform(.42, .58)
        up = unit(np.array([0, 1, 0]) + d * lay * q * 1.6 + e * g.normal(0, .15)) * tall * g.uniform(.82, 1.12)
        k.add(d * wide * .30 * q - [0, .05, 0], (e + d * g.normal(0, .2)) * w, up, boxes[g.integers(len(boxes))], face=unit(d * .5 * q + [0, 1, 0]), col=(.42, .0, 0, 1), top=(1, .7, 1, 1))
    if not body:
        return None, k.got()
    m = 7
    v, n, c = [(0, tall * .62, 0)], [(0, 1, 0)], [(.7, 0, 0, 1)]
    for y, r, o in ((.44, .30, .62), (-.05, .40, .25)):
        for i in range(m):
            a = 2 * np.pi * (i + .5 * (y > 0)) / m
            d = np.array([np.cos(a), 0, np.sin(a)])
            v.append(d * wide * r * g.uniform(.85, 1.15) + [0, tall * y, 0])
            n.append(unit(d + [0, .5 if y > 0 else .1, 0]))
            c.append((o, 0, 0, 1))
    t = [[0, 1 + (i + 1) % m, 1 + i] for i in range(m)]
    for i in range(m):
        a, b, p, q = 1 + i, 1 + (i + 1) % m, 1 + m + i, 1 + m + (i + 1) % m
        t += [[a, b, p], [b, q, p]]
    v, n, c, t = np.array(v, float), np.array(n, float), np.array(c, float), np.array(t)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    bad = (w * n[t].mean(1)).sum(1) < 0
    t[bad] = t[bad][:, ::-1]
    return (v, n, t, c), k.got()


def lavender_row(seed, boxes, long=2., wide=1.05, tall=.44, high=.42, fine=True):
    """two metres of a row: a long lumpy cushion with a fan of stalks over it. It runs along its own x"""
    g = np.random.default_rng(seed)
    ks = np.linspace(-long / 2 - .08, long / 2 + .08, 9 if fine else 2)
    prof = [(-.50, .0), (-.40, .55), (0., 1.), (.40, .55), (.50, .0)] if fine else [(-.48, 0.), (-.26, .95), (.26, .95), (.48, 0.)]
    v, c = [], []
    for i, x in enumerate(ks):
        lump = (.80 + .26 * abs(np.sin((x / long + .5) * np.pi * 3)) + g.normal(0, .03)) if fine else 1.
        for z, y in prof:
            v.append((x, (y * (tall if fine else tall + high * .55) - .05) * lump, z * wide * (.75 + .25 * lump if fine else 1.1)))
            c.append((.30 + .70 * y, .55 + .45 * y if not fine else .15 + .5 * y, 0, 1))
    m = len(prof)
    v, c = np.array(v, float), np.array(c, float)
    t = []
    for i in range(len(ks) - 1):
        for j in range(m - 1):
            a = i * m + j
            t += [[a, a + 1, a + m + 1], [a, a + m + 1, a + m]]
    t = np.array(t)
    n = np.zeros_like(v)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if w[:, 1].sum() < 0:
        t, w = t[:, ::-1], -w
    for i in range(3):
        np.add.at(n, t[:, i], w)
    n = unit(n)
    if not fine:
        return (v, n, t, c), None
    k = Cards()
    for i in range(10):
        x = -long / 2 + long * (i + .5) / 10 + g.normal(0, .05)
        s = (-1, 1, 0)[i % 3]
        a = g.normal(0, .45)
        right = np.array([np.cos(a), 0, np.sin(a)]) * .40 * g.uniform(.85, 1.15)
        up = unit(np.array([g.normal(0, .12), 1, s * g.uniform(.45, .75)])) * (tall + high) * g.uniform(.86, 1.08)
        k.add((x, .04, s * wide * .13), right, up, boxes[g.integers(len(boxes))], face=unit([0, 1, s * .5]), col=(.40, 0, 0, 1), top=(1, .8, 1, 1))
    return (v, n, t, c), k.got()


def tuft(boxes, wide, tall, cards=2, low=.5, turn=.4, sway=1., face=(0, 1, 0)):
    """stalks on two cards that meet at one end, like an open book: seen from above two crossed ones would be a cross"""
    k = Cards()
    way = [np.array([np.cos(a), 0, np.sin(a)]) * wide for a in (turn, turn + 1.75)]
    for i in range(cards):
        k.add(way[i] * .94 - (way[0] + way[1]) * .42 - [0, .04, 0], way[i], (0, tall, 0), boxes[i % len(boxes)], face=face, col=(low, 0, 0, 1), top=(1, sway, 1, 1))
    return k.got()


# ------------------------------------------------------------ a wall of loose stones that holds a terrace
def laid(seed, fine, long=2.96, tall=1.35, tile=2.4):
    """three metres of a wall laid without mortar, that leans back a little against the earth behind it (which lies at -z). Its stones are a photo, only the
    flat ones on top and a few that stand out are shapes. Gives the face (v, n, uv, c, t) and the stones (v, n, uv, c, t)"""
    g = np.random.default_rng(seed)
    nx, ny = (7, 4) if fine else (2, 2)
    out = lambda y: .20 - .11 * y
    v, c = [], []
    for j in range(ny):
        for i in range(nx):
            y = -.3 + (tall + .27) * j / (ny - 1)
            v.append((-long / 2 + long * i / (nx - 1), y, out(y) + (g.normal(0, .022) if fine and 0 < i < nx - 1 else 0)))
            c.append((np.clip(.55 + .40 * y / tall, .4, .92), 0, 0, 1))
    v = np.array(v)
    t = np.array([q for j in range(ny - 1) for i in range(nx - 1) for q in ((j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1), (j * nx + i, (j + 1) * nx + i + 1, (j + 1) * nx + i))])
    move = g.random(2)
    face = (v, np.tile(unit(np.array([0, .11, 1.])), (len(v), 1)), np.column_stack([v[:, 0], -v[:, 1]]) / tile + move, np.array(c), t)
    V, U, C, T = [], [], [], []

    def block(mid, half, lean, deep_end):
        """a stone with its upper front edge knocked off; its back and its bottom are not there"""
        x, y, z = half
        e = min(y * .45, .035)
        ring = np.array([(-x, -y, z), (-x + e * .4, y - e, z), (-x + e, y, z - e * 1.5), (-x + e, y, -deep_end),
                         (x, -y, z), (x - e * .4, y - e, z), (x - e, y, z - e * 1.5), (x - e, y, -deep_end)])
        ring += g.normal(0, .010, ring.shape)
        ring = ring + np.cross(np.broadcast_to(lean, ring.shape), ring) + mid
        q = [(0, 4, 5), (0, 5, 1), (1, 5, 6), (1, 6, 2), (2, 6, 7), (2, 7, 3)] + ([(0, 1, 2), (0, 2, 3), (4, 6, 5), (4, 7, 6)] if fine else [])
        o = g.random(2)
        for a in q:                                            # every corner for itself: a stone has edges
            p = ring[list(a)]
            n = np.cross(p[1] - p[0], p[2] - p[0])
            T.append(np.arange(3) + 3 * len(T))
            V.append(p)
            U.append((np.column_stack([p[:, 0], p[:, 2]]) if abs(n[1]) > abs(n[2]) else np.column_stack([p[:, 0], -p[:, 1]])) / 1.2 + o)
            C.append(np.tile([.95, .0, 0, 1], (3, 1)) * [[g.uniform(.9, 1.0), 1, 1, 1]])
            if n[1] > .5 * np.linalg.norm(n):
                C[-1][:, 1] = .35
    x = -long / 2 - .03
    while x < long / 2:
        w = g.uniform(.34, .72) if fine else g.uniform(.6, .9)
        h = g.uniform(.05, .075)
        block(np.array([x + w / 2, tall - .02 + g.normal(0, .012), .02 + g.normal(0, .025)]), (w / 2 - .008, h, .13), g.normal(0, .035, 3), .34)
        x += w
    p = np.array([(-long / 2, tall - .05, -.2), (long / 2, tall - .05, -.2), (long / 2, tall - .02, -1.15), (-long / 2, tall - .02, -1.15)])       # and earth behind them
    for a in ((0, 1, 2), (0, 2, 3)):
        T.append(np.arange(3) + 3 * len(T))
        V.append(p[list(a)])
        U.append(p[list(a)][:, [0, 2]] / 1.2)
        C.append(np.tile([.8, 0, 1., 1], (3, 1)))
    if fine:
        for i in range(3):
            y = g.uniform(.05, tall - .30)
            block(np.array([g.uniform(-long / 2 + .3, long / 2 - .3), y, out(y) + g.uniform(-.05, -.02)]), (g.uniform(.13, .26), g.uniform(.07, .12), .09), g.normal(0, .05, 3), .02)
    V, U, C, T = np.concatenate(V), np.concatenate(U), np.concatenate(C), np.array(T)
    N_ = np.repeat(unit(np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])), 3, 0)
    return face, (V, N_, U, C, T)


@kept
def boulder(i):
    """pale limestone, eaten by the rain: flat steps and holes"""
    flat = np.array([1.25, .72, 1.]) * [1, 1.2, .75][i]

    def f(p):
        q = p + .12 * noise(p, .9, 71 + i, 2)[..., None]
        o = (np.linalg.norm(q / flat, axis=-1) - 1) * .7 + .30 * noise(p, 1.2, 80 + i, 3, kind='lump')
        layer = p[..., 1] / .27 + .5 * noise(p, 1.4, 84 + i, 2)
        o = o + .07 * np.abs(layer - np.round(layer)) * 2 + .05 * noise(p, .3, 88 + i, 3, kind='lump')
        return np.maximum(o, -.5 - p[..., 1])
    v, n, t = carve(f, (-2, -.6, -2), (2, 1.7, 2), .07, .016)
    o = nooks(f, v, n, .5, 4)
    return v, n, np.stack([.48 + .52 * o, step(.55, 1.0, n[:, 1] + .5 * noise(v, .5, 98 + i, 3)) * .7, 0 * o, 0 * o + 1], 1), t

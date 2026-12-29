"""What grows in the valley: old sycamores and beeches that were really grown (every bough reaches for its own piece of light), mountain spruces, bushes, ferns,
and the one picture that all their leaves, the grass and the flowers are cut out of."""
import functools
import hashlib
import os
import pickle

import numpy as np

import landkit as kit
from landbuild import clump, sprite
from landkit import noise, step, unit
from plants import Cards, Sheet, fewer_cards, flowers

SCANS = next((p for p in (os.path.expanduser('~/scans'), '/mnt/project-files/cc0/scans') if os.path.exists(p + '/leaves_beech')), '')
KEPT = os.path.expanduser('~/.cache/lands')
G0 = np.random.default_rng


def kept(f):
    """what took long is only worked out again when this file or the numbers change"""
    @functools.wraps(f)
    def g(*a, **k):
        me = hashlib.md5(repr((f.__name__, a, sorted(k.items()), open(__file__).read())).encode()).hexdigest()
        p = os.path.join(KEPT, 'green_%s_%s.pkl' % (f.__name__, me))
        if not os.path.exists(p):
            os.makedirs(KEPT, exist_ok=True)
            out = f(*a, **k)
            pickle.dump(out, open(p, 'wb'))
        return pickle.load(open(p, 'rb'))
    return g


# ------------------------------------------------------------ the picture
def _tools():
    """the camp's scissors for leaves, without the camp: its layout takes a minute to think about"""
    import sys
    import types
    sys.modules.setdefault('layout', types.ModuleType('layout'))
    import leaves
    return leaves


@functools.lru_cache(None)
def _leaves(folder, least):
    leaves = _tools()
    from PIL import Image
    p = os.path.join(KEPT, 'cut_%s.pkl' % folder)
    if not os.path.exists(p):
        os.makedirs(KEPT, exist_ok=True)
        pickle.dump([m.resize((max(8, int(m.width * 160 / m.height)), 160), Image.BOX) for m in leaves.cut(SCANS, folder, 0, least)], open(p, 'wb'))
    return pickle.load(open(p, 'rb'))


def bunch(folder, seed, many, size, sat, bright, tint, dots=128, least=.004):
    """the end of a bough seen from outside the crown: leaves over leaves, the light ones last, with a ragged rim and no hole in the middle"""
    from PIL import Image
    leaves = _tools()
    them = _leaves(folder, least)
    g = G0(seed)
    k = 3
    im = Image.new('RGBA', (dots * k, dots * k))
    places = [(i * 2.39996, np.sqrt((i + .5) / many) * .41) for i in range(many)]      # evenly, in a random order
    places = [places[i] for i in g.permutation(many)]
    lobes = [(g.uniform(.10, .20), g.random() * 6.28, m) for m in (2, 3, 5)]
    rim = lambda a: 1 - sum(h * (.5 + .5 * np.sin(m * a + b)) for h, b, m in lobes)      # torn, no round ball
    for i in range(many):
        a, r = places[i]
        r *= 1.09 * rim(a)
        c = np.array([.5 + np.cos(a) * r, .5 - np.sin(a) * r * .94])
        long = size * g.uniform(.75, 1.15)
        way = a + g.normal(0, .8) if r > .22 else g.random() * 6.28
        foot = (c - np.array([np.cos(way), -np.sin(way)]) * long * .55) * dots * k
        f = i / many
        leaf = leaves.tone(them[g.integers(len(them))], sat, (bright[0] + (bright[1] - bright[0]) * f ** 1.3) * g.uniform(.78, 1.12), tint)
        leaves.lay(im, leaf, foot, way, dots * k * long)
    a = np.asarray(im, float)
    q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(dots, k, dots, k, 4).mean((1, 3))
    hard = q[..., 3] > 110
    return np.dstack([np.where(hard[..., None], np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255), 0), hard * 255]).astype(np.uint8)


def bough(tones, wood):
    """a spruce's whole bough from above: its foot at the lower edge, twigs that point forward, needles in the shade of needles"""
    def draw(d, n, g):
        for y in range(n - 8, int(n * .05), -4):
            k = 1 - y / n
            r = n * .47 * np.sin(np.clip(k * .80 + .22, 0, 1) * np.pi) ** .9 * g.uniform(.80, 1.08)
            for q in (-1, 1):
                p = np.array([n * .5, float(y)])
                v = np.array([q * 1., -.62 - .5 * k])
                v /= np.linalg.norm(v)
                m = int(r / 1.9)
                for i in range(m):
                    f = i / max(m, 1)
                    t = np.array(tones[g.integers(len(tones))], float) * (.55 + .70 * f) * g.uniform(.82, 1.15)
                    ln = 5.2 * (1 - f * .65)
                    for s in (-1, 1):
                        e = p + v * ln * .7 + s * np.array([-v[1], v[0]]) * ln * .55
                        d.line([tuple(p), tuple(e)], fill=tuple(int(c) for c in np.clip(t, 0, 255)) + (255,), width=2 if f < .6 else 1)
                    p = p + v * 1.9 + [0, .10 * f]
        d.line([(n * .5, n - 1), (n * .5, n * .34)], fill=wood + (255,), width=2)
    return draw


def frond(tones, rib):
    """one frond of a fern from above, its foot at the lower edge: a long triangle of single feathers"""
    def draw(d, n, g):
        x0 = n * .5
        m = 19
        for i in range(m):
            k = i / (m - 1)
            y = n * (.90 - .84 * k ** .92)
            reach = n * .40 * (1 - k) ** .85 * min(1, .55 + k * 3.5) + 3
            for q in (-1, 1):
                r = reach * g.uniform(.9, 1.05)
                p, e = np.array([x0, y]), np.array([x0 + q * r, y - r * .40 - 2])
                t = np.array(tones[g.integers(len(tones))], float)
                for j in range(int(r / 1.6) + 1):
                    f = min(j * 1.6 / r, 1)
                    c = p + (e - p) * f + [0, 3 * f * f]
                    w = (2.6 - 1.2 * k) * (1 - f) ** .45 + .4
                    d.ellipse([c[0] - 1.1, c[1] - w, c[0] + 1.1, c[1] + w * .7], fill=tuple(int(v) for v in np.clip(t * (.72 + .42 * f) * g.uniform(.88, 1.12), 0, 255)) + (255,))
        d.line([(x0, n - 1), (x0, n * .10)], fill=rib + (255,), width=2)
    return draw


def blades(tones, many, tall, bend, thin=1.15, seeds=None, dry=.0):
    """long single blades of a hay meadow, dark at the foot and light where they bend over"""
    def draw(d, n, g):
        order = np.sort(g.random(many))                       # the light ones last, before the others
        for f in order:
            x = n * np.clip(.5 + g.normal(0, .19), .04, .96)
            h = n * tall * g.uniform(.42, 1)
            lean = g.normal(0, bend) + (x / n - .5) * .5
            t = np.array(tones[min(int(f * len(tones)), len(tones) - 1)], float)
            if g.random() < dry:
                t = np.array([150, 140, 84.])
            p = np.array([x, n - 1.])
            m = 14
            for k in range(m):
                q_ = (k + 1) / m
                q = np.array([x + lean * n * .46 * q_ ** 2.2, n - 1 - h * (q_ - .20 * min(abs(lean), 1) * q_ ** 3)])
                c = np.clip(t * (.42 + .72 * q_ ** .8), 0, 255)
                w = max(1, int(round(3.1 * thin * (1 - q_) ** .6)))
                d.line([tuple(p), tuple(q)], fill=tuple(int(v) for v in c) + (255,), width=w)
                p = q
            if seeds and g.random() < .55:
                for k in range(9):
                    q = p + [g.normal(0, 1.4), -k * 1.5 + 5]
                    s = seeds[g.integers(len(seeds))]
                    d.line([tuple(q), (q[0] + g.normal(0, 2), q[1] - 2)], fill=s + (255,), width=1)
    return draw


def parsley(heads, stem, leaf, tall=.97, many=8):
    """white meadow parsley: small domes made of single tufts with air between them, on thin rays. Not one white bar"""
    def draw(d, n, g):
        for i in range(many * 2):
            x = n * (.5 + g.normal(0, .17))
            d.line([(x, n - 1), (x + g.normal(0, 9), n * (1 - tall * g.uniform(.25, .6)))], fill=tuple(int(v * g.uniform(.7, 1.15)) for v in leaf) + (255,), width=2)
        for i in range(many):
            x = n * (.5 + g.normal(0, .17))
            e = np.array([x + g.normal(0, .07) * n, n - n * tall * g.uniform(.50, 1) + 4])
            d.line([(x, n - 1), tuple(e + [0, 5])], fill=stem + (255,), width=2)
            w = n * g.uniform(.040, .068)
            c = np.array(heads[g.integers(len(heads))], float)
            for k in range(9):
                u = (k + g.uniform(.15, .85)) / 9 * 2 - 1
                q = e + [u * w, -4.5 * (1 - u * u) + g.normal(0, .9) + 2]
                d.line([tuple(e + [0, 5]), tuple(q)], fill=tuple(int(v * .92) for v in stem) + (255,), width=1)
                if g.random() < .82:
                    r = g.uniform(.7, 1.35)
                    d.ellipse([q[0] - r, q[1] - r, q[0] + r, q[1] + r * .8], fill=tuple(int(v) for v in np.clip(c * g.uniform(.74, 1.04), 0, 255)) + (255,))
    return draw


CELLS = dict(beech=(0, 0), oak=(1, 0), pale=(2, 0), pine=(3, 0), grass=(0, 1), seed=(1, 1), low=(2, 1), pine2=(3, 1), yellow=(0, 2), white=(1, 2), violet=(2, 2), red=(3, 2),
             fern=(0, 3), ivy=(1, 3), dock=(2, 3), hay=(3, 3))


@kept
def picture():
    s = Sheet(4, 4)
    s.paste(0, 0, bunch('leaves_beech', 1, 215, .098, .62, (.22, .80), (.86, 1., .56)))
    s.paste(1, 0, bunch('leaves_oak-green', 2, 180, .110, .66, (.20, .76), (.88, 1.02, .60)))
    s.paste(2, 0, bunch('leaves_beech', 3, 190, .104, .55, (.28, .94), (.94, 1.02, .55)))
    s.cell(3, 0, bough([(44, 62, 38), (36, 52, 34), (54, 74, 42), (30, 44, 30), (62, 82, 48)], (62, 48, 38)))
    s.cell(3, 1, bough([(50, 70, 40), (40, 58, 36), (62, 84, 46), (70, 92, 52)], (62, 48, 38)))
    lush = [(44, 64, 28), (56, 80, 32), (66, 92, 36), (78, 106, 42), (92, 120, 50), (110, 136, 60)]
    s.cell(0, 1, blades(lush, 64, .92, .55), .05)
    s.cell(1, 1, blades(lush, 46, .98, .32, .95, [(150, 138, 96), (132, 118, 84), (160, 150, 112)], .08), .05)
    s.cell(2, 1, blades(lush[:5], 60, .62, .85, 1.35), .05)
    s.cell(3, 3, blades(lush[2:], 54, .80, .70, 1.0, None, .22), .05)
    stem = (72, 96, 44)
    s.cell(0, 2, flowers([(214, 176, 48), (224, 190, 62), (196, 156, 40)], stem, (62, 88, 36), .80, 12))
    s.cell(1, 2, parsley([(204, 202, 186), (188, 190, 172)], stem, (60, 84, 38)))
    s.cell(2, 2, flowers([(120, 88, 156), (138, 104, 168), (100, 78, 142)], stem, (58, 82, 40), .92, 9, 'spike'))
    s.cell(3, 2, flowers([(170, 76, 96), (152, 64, 86), (188, 100, 116)], stem, (62, 88, 38), .70, 12))
    s.cell(0, 3, frond([(62, 88, 36), (74, 102, 42), (52, 76, 34), (88, 114, 50)], (92, 84, 46)))
    s.paste(1, 3, bunch('leaves_ivy', 5, 90, .145, .6, (.24, .84), (.90, 1.02, .70)))
    s.cell(2, 3, blades([(52, 78, 36), (66, 94, 42), (82, 110, 50)], 22, .60, 1.0, 3.6), .05)
    return s.done(), {k: s.box(*v) for k, v in CELLS.items()}


# ------------------------------------------------------------ trees that were grown
def grown(seed, tall, wide, first, buds, trunk, boxes, card=1.5, low=.16, lean=.0, dome=.55, flat=.30, thick=.05, lobed=.2):
    """buds: as many places in the light as boughs shall reach. first: how high the trunk goes before it parts. low: where the crown begins, dome: how high its widest place is.
    Gives trunk, boughs (only the ones thicker than `thick`) and leaves"""
    g = G0(seed)
    away = g.random() * 6.28
    tilt = np.array([np.cos(away), 0, np.sin(away)]) * lean
    lobes = [(g.random() * 6.28, g.uniform(.75, 1.15), g.uniform(.2, .8)) for _ in range(7)]

    def reach(h, a):                                          # how far the crown goes out at a height and in a direction
        k = np.clip((h / tall - low) / (1 - low), 0, 1)
        r = np.where(k < dome, np.sin(np.clip(k / dome, 0, 1) * np.pi / 2) ** .55, np.sqrt(np.clip(1 - ((k - dome) / (1 - dome)) ** 2, 0, 1)))
        m = 1.
        for a0, s, y in lobes:
            m = m + lobed * (s - .92) * 2 * np.exp(-((np.angle(np.exp(1j * (a - a0))) / .6) ** 2 + ((k - y) / .25) ** 2))
        return wide * .5 * r * m
    pts = []
    while len(pts) < buds:
        h = tall * g.uniform(low, 1.)
        a = g.random() * 2 * np.pi
        r = reach(h, a) * g.random() ** .36                    # most of them near the outside
        q = np.array([np.cos(a) * r, h, np.sin(a) * r]) + tilt * h
        if not pts or np.linalg.norm(np.array(pts) - q, axis=1).min() > wide * .044:
            pts.append(q)
    pts = np.array(pts)
    node, up, kids = [np.zeros(3)], [-1], [0]
    y = 0.
    while y < first:
        y += .5
        node.append(np.array([.12 * np.sin(y * 1.1 + seed), y, .12 * np.cos(y * .8 + seed)]) + tilt * y)
        up.append(len(node) - 2)
    base = len(node) - 1
    left = np.ones(len(pts), bool)
    P = np.array(node)
    owner = np.full(len(pts), -1)
    for _ in range(90):
        idx = np.nonzero(left)[0]
        if len(idx) == 0:
            break
        cand = np.arange(max(base - 2, 0), len(P))
        dd = np.linalg.norm(pts[idx][:, None] - P[cand][None], axis=-1)
        o = cand[dd.argmin(1)]
        m = dd.min(1)
        done = m < .62
        owner[idx[done]] = o[done]
        left[idx[done]] = False
        idx, o = idx[~done], o[~done]
        if len(idx) == 0:
            break
        new = []
        for i in np.unique(o):
            v = unit(pts[idx[o == i]] - P[i]).sum(0)
            v = unit(unit(v) + [0, .10, 0] + g.normal(0, .12, 3))
            new.append((P[i] + v * .55, i))
        P = np.concatenate([P, np.array([n[0] for n in new])])
        up += [n[1] for n in new]
    up = np.array(up)
    owner[owner < 0] = np.linalg.norm(pts[owner < 0][:, None] - P[None], axis=-1).argmin(1) if (owner < 0).any() else 0
    # as thick as everything it carries
    area = np.zeros(len(P))
    np.add.at(area, owner, .026 ** 2.35)
    for i in range(len(P) - 1, 0, -1):
        area[up[i]] += area[i]
    rad = area ** (1 / 2.35)
    rad *= trunk / rad[max(base - 2, 1)]
    rad = np.maximum(rad, .012)
    for i in range(len(P) - 1, 0, -1):                         # it sags a little under its leaves
        rad[up[i]] = max(rad[up[i]], rad[i])
    V, N, T, U, C = [], [], [], [], []
    k = 0
    heavy = {}
    for i in range(1, len(P)):
        if up[i] not in heavy or rad[i] > rad[heavy[up[i]]]:
            heavy[up[i]] = i
    begun = np.zeros(len(P), bool)
    for i in range(1, len(P)):
        if begun[i] or rad[i] < thick:
            continue
        line = [up[i], i]
        while line[-1] in heavy and rad[heavy[line[-1]]] >= thick * .8:
            line.append(heavy[line[-1]])
        for q in line[1:]:
            begun[q] = True
        r = rad[line].copy()
        if i != 1:
            r[0] = min(r[0], r[1] * 1.25)
        r[-1] *= .5
        p = P[line]
        if i == 1:
            p = np.concatenate([p[:1] - [0, .35, 0], p[:1] + [0, .12, 0], p[1:]])
            r = np.concatenate([[trunk * 2.1, trunk * 1.62], r[1:] * np.array([1 + .28 * np.exp(-j * .5) for j in range(len(r) - 1)])])
        keep = [0]                                             # only the bends count
        for j in range(1, len(p) - 1):
            a_, b_ = p[j] - p[keep[-1]], p[j + 1] - p[j]
            if j < 4 and i == 1 or np.linalg.norm(a_) > 6 * r[j] + .8 or unit(a_) @ unit(b_) < .93:
                keep.append(j)
        keep.append(len(p) - 1)
        p, r = p[keep], r[keep]
        m = 9 if i == 1 else 5 if r[0] > .11 else 4
        t = unit(np.gradient(p, axis=0)) if len(p) > 1 else None
        e = unit(np.cross(t[0], [.3, .2, 1.]))
        run = 0.
        turns = max(1, round(2 * np.pi * r[0]))
        for j in range(len(p)):
            e = unit(e - t[j] * (e @ t[j]))
            b = np.cross(t[j], e)
            a_ = np.arange(m + 1) * 2 * np.pi / m
            q = np.cos(a_)[:, None] * e + np.sin(a_)[:, None] * b
            f = np.ones(m + 1)
            if i == 1:                                         # roots like the toes of something old
                f = 1 + (.42 if j == 0 else .30 if j == 1 else .10 if j == 2 else .05) * np.cos(a_ * 4 + seed + .4 * np.sin(a_))
            run += 0 if j == 0 else np.linalg.norm(p[j] - p[j - 1])
            V.append(p[j] + q * (r[j] * f)[:, None])
            N.append(q)
            U.append(np.stack([a_ / 2 / np.pi * turns, np.full(m + 1, run)], 1) * .5)
            moss = step(tall * .22, .2, p[j][1]) * step(-.6, .6, q @ np.array([.5, .3, .8])) * .9 if i == 1 else np.clip(q[:, 1], 0, 1) * .55
            C.append(np.stack([np.full(m + 1, .50 + .4 * step(2.5, .4, p[j][1])), np.broadcast_to(moss, m + 1), np.zeros(m + 1), np.ones(m + 1)], 1))
        for j in range(len(p) - 1):
            for q in range(m):
                a_, b_ = k + j * (m + 1) + q, k + (j + 1) * (m + 1) + q
                T += [[a_, b_ + 1, a_ + 1], [a_, b_, b_ + 1]]
        k += len(p) * (m + 1)
    V, N, U, C, T = (np.concatenate(x) if x is not T else np.array(x) for x in (V, N, U, C, T))
    w = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
    if (w * N[T].mean(1)).sum() < 0:
        T = T[:, ::-1]
    # leaves: every bud wears a bunch of them, turned outwards like shingles on a roof
    cards = Cards()
    mid = np.array([0, tall * (low + (1 - low) * dome * .75), 0]) + tilt * tall * .6
    for q in pts:
        a = np.arctan2(q[2] - tilt[2] * q[1], q[0] - tilt[0] * q[1])
        r = np.hypot(q[0] - tilt[0] * q[1], q[2] - tilt[2] * q[1])
        deep = np.clip(r / max(float(reach(q[1], a)), .3), 0, 1)
        h = (q[1] / tall - low) / (1 - low)
        out = unit(q - mid)
        face = unit(out * [1, .8, 1] + [0, .42, 0])
        n = unit(out + g.normal(0, .34, 3))
        e = unit(np.cross(n, [0, 1, 0]) + g.normal(0, .12, 3))
        w = unit(np.cross(n, e))
        w = w * np.sign(w[1] + 1e-6)
        s = card * g.uniform(.78, 1.22)
        open_ = np.clip(.16 + .46 * max(deep, h ** 1.5) ** 2 + .42 * h, .14, 1)
        cards.add(q - w * s * .5 + out * .15, e * s * .5, w * s, boxes[g.integers(len(boxes))], face=face, col=(open_ * .78, .35, 0, 1), top=(min(open_ * 1.12, 1), .8, 0, 1))
        if deep > .7 and h < .55:                              # the skirt hangs
            s *= .8
            cards.add(q + [0, s * .1, 0] - [0, s * .95, 0] + out * .3, e * s * .5, np.array([0, s, 0]) - out * s * .35, boxes[g.integers(len(boxes))], face=unit(out + [0, .1, 0]), col=(open_ * .6, .8, 0, 1), top=(open_, .3, 0, 1))
    return dict(v=V, n=N, uv=U, c=C, t=T, leaves=cards.got())


def bush(seed, wide, tall, boxes, many=40, card=.60):
    g = G0(seed)
    k = Cards()
    for i in range(many):                                      # a dome, and a ring inside its foot: without it one looks through under the leaves
        y = 1 - .95 * (i + .5) / (many - 8) if i < many - 8 else .16
        a = i * 2.39996 + g.random()
        r = np.sqrt(max(1 - y * y, 0)) * (1 if i < many - 8 else .55)
        out = np.array([np.cos(a) * r, y, np.sin(a) * r])
        q = out * [wide * .5, tall, wide * .5] * g.uniform(.72, 1.0)
        n = unit(out + g.normal(0, .3, 3))
        e = unit(np.cross(n, [.01, 1, 0]))
        w = np.cross(n, e)
        w = w * np.sign(w[1] + 1e-6)
        s = card * g.uniform(.8, 1.2)
        k.add(q * [1, .8, 1] - w * s * .5, e * s * .55, w * s, boxes[g.integers(len(boxes))], face=unit(out + [0, .5, 0]), col=(.25 + .4 * y, .2, 0, 1), top=(.45 + .55 * y, .7, 0, 1))
    return facing(k.got())


def fern(seed, box, many=8, long=.85):
    g = G0(seed)
    k = Cards()
    for i in range(many):
        a = 2 * np.pi * i / many + g.normal(0, .2)
        d = np.array([np.cos(a), 0, np.sin(a)])
        e = np.cross([0, 1, 0], d)
        s = long * g.uniform(.75, 1.15)
        u0, v0, u1, v1 = box
        m = (v0 + v1) / 2
        rise = g.uniform(.75, 1.15)
        a0, a1 = d * .04, d * s * .46 + [0, s * .46 * rise, 0]
        a2 = a1 + d * s * .50 + [0, -s * .10 * rise, 0]
        k.add(a0, e * s * .24, a1 - a0, (u0, m, u1, v1), face=unit([0, 1, 0] - d * .3), col=(.35, 0, 0, 1), top=(.9, .4, 0, 1))
        k.add(a1, e * s * .24, a2 - a1, (u0, v0, u1, m), face=unit([0, 1, 0] + d * .3), col=(.9, .4, 0, 1), top=(1, .9, 0, 1))
    return k.got()


def spruce(seed, tall, wide, boxes, rings, each):
    """a mountain spruce: skirts of boughs that hang, the upper ones reach up, each ring lies over the next like tiles. A blunt, ragged top"""
    g = G0(seed)
    k = Cards()
    turn = g.random() * 6
    for i in range(rings):
        h = i / (rings - 1)
        y = tall * (.07 + .90 * h ** .94)
        r = wide * .5 * ((1 - h) ** 1.02 * (.88 + .12 * np.sin(i * 2.4 + seed)) + .05) * g.uniform(.78, 1.16)
        turn += 1.05
        m = each if h < .55 else each - 1 if h < .8 else each - 2
        for j in range(m):
            if g.random() < .06:
                continue
            a = turn + 2 * np.pi * j / m + g.normal(0, .15)
            d = np.array([np.cos(a), 0, np.sin(a)])
            e = np.cross([0, 1, 0], d)
            way = unit(d - [0, .72 - 1.05 * h + g.normal(0, .06), 0])
            s = r * g.uniform(.90, 1.18)
            over = np.cross(e, way)
            w = max(s * .62, tall * .022) * g.uniform(.9, 1.15)
            k.add(np.array([0, y, 0]) + d * .04, unit(e + over * g.normal(0, .25)) * w, way * s, boxes[g.integers(len(boxes))], face=unit(d * .75 + [0, .62, 0]), col=(.24 + .2 * h, .1, 0, 1), top=(.80 + .2 * h, .5, 0, 1))
            long = s * .86                                     # its twigs hang down from it like a comb
            c = np.array([0, y, 0]) + way * s * .60
            hang = min(tall * (.062 - .022 * h), s * .8) * g.uniform(.85, 1.2)
            k.hang(c + [0, hang * .12, 0], way * long * .5, np.array([0, -hang, 0]) + e * g.normal(0, .1), boxes[g.integers(len(boxes))], face=unit(d * .9 + [0, .3, 0]), col=(.62 + .2 * h, .2, 0, 1), top=(.40 + .2 * h, .5, 0, 1))
    for a in (0., 1.05, 2.1):
        k.add([0, tall * .93, 0], np.array([np.cos(a), 0, np.sin(a)]) * tall * .020, (0, tall * .075, 0), boxes[0], face=(0, .8, .6), col=(.9, .6, 0, 1), top=(1, 1, 0, 1))
    a = np.linspace(0, 2 * np.pi, 7)
    ring = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
    r0 = tall * .015 + .04
    v = np.concatenate([ring * r0 * 1.3 + [0, -.4, 0], ring * r0 * .4 + [0, tall * .80, 0]])
    t = np.concatenate([[[i, i + 8, i + 1], [i, i + 7, i + 8]] for i in range(6)])
    u = a / 2 / np.pi * max(1, round(2 * np.pi * r0))
    return dict(v=v, n=np.concatenate([ring, ring]), t=t, c=np.tile([.55, 0, 0, 1.], (14, 1)), uv=np.concatenate([np.stack([u, 0 * a], 1), np.stack([u, 0 * a + tall * .8], 1)]) * .5, leaves=k.got())


TREES = dict(maple0=dict(seed=201, tall=19.5, wide=21., first=2.6, buds=470, trunk=.62, card=1.90, low=.13, dome=.42, lobed=.24),
             maple1=dict(seed=202, tall=16.5, wide=14.5, first=2.9, buds=310, trunk=.44, card=1.72, low=.15, dome=.45, lean=.05, lobed=.18),
             maple2=dict(seed=203, tall=10.5, wide=8.6, first=1.9, buds=190, trunk=.23, card=1.42, low=.15, dome=.45, lean=-.04, lobed=.10))
LOOKS = dict(maple0=('beech', 'pale'), maple1=('oak', 'pale'), maple2=('beech', 'oak'))


def facing(leaves):
    """bunches that turn to the eye in the game (green/leaf.gdshader): a corner only knows its middle, which corner it is (by its picture) and how big the bunch is (b, of 4 m)"""
    v, n, uv, c, t = leaves
    q = np.asarray(v, float).reshape(-1, 4, 3)
    mid = q.mean(1, keepdims=True)
    big = np.maximum(np.linalg.norm(q[:, 3] - q[:, 0], axis=1), np.linalg.norm(q[:, 1] - q[:, 0], axis=1))
    c = np.array(c, float)
    c[:, 2] = np.repeat(np.clip(big / 4, 0, 1), 4)
    c[:, :2] = np.repeat(c[:, :2].reshape(-1, 4, 2).mean(1), 4, axis=0)
    return (mid + (q - mid) * .01).reshape(-1, 3), n, uv, c, t


def seen_from(leaves, turn):
    """the same bunches as they turn to an eye far away"""
    v, n, uv, c, t = leaves
    q = np.asarray(v, float).reshape(-1, 4, 3)
    mid = q.mean(1, keepdims=True)
    big = np.maximum(np.linalg.norm(q[:, 3] - q[:, 0], axis=1), np.linalg.norm(q[:, 1] - q[:, 0], axis=1))[:, None, None]
    e = np.array([np.cos(turn), 0, np.sin(turn)])
    a = (np.arange(len(q)) * 2.4)[:, None, None]
    x, y = e * np.cos(a) + np.array([0, 1., 0]) * np.sin(a), -e * np.sin(a) + np.array([0, 1., 0]) * np.cos(a)
    k = np.array([[-1, -1], [1, -1], [1, 1], [-1, 1]])[None] * .5
    return (mid + (x * k[..., :1] + y * k[..., 1:]) * big).reshape(-1, 3), n, uv, c, t


@kept
def trees():
    """name: (trunk fine, leaves fine, trunk plain, leaves plain), their pictures for far away and how big each picture is"""
    pic, box = picture()
    out, pics, sizes = {}, [], []
    for name in ('maple0', 'maple1', 'maple2', 'fir0', 'fir1'):
        if name in TREES:
            b = [box[k] for k in LOOKS[name]]
            one = grown(boxes=b, thick=.10 if name != 'maple2' else .05, **TREES[name])
            plain = grown(boxes=b, thick=.22 if name != 'maple2' else .10, **TREES[name])
            part, bigger = .34, 1.60
        else:
            one = spruce(*(211, 24., 9.4) if name == 'fir0' else (212, 15.5, 7.0), [box['pine'], box['pine2']], 25 if name == 'fir0' else 19, 7)
            plain, part, bigger = one, .42, 1.45
        few = fewer_cards(one['leaves'], part, bigger)
        get = lambda q: tuple(q[k] for k in ('v', 'n', 'uv', 'c', 't'))
        turn_ = facing if name in TREES else lambda q: q
        out[name] = get(one), turn_(one['leaves']), get(plain), turn_(few)
        lv, ln, luv, lc, lt = one['leaves']
        big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
        shots = []
        for turn in (.5, 2.4):
            if name in TREES:
                lv = seen_from(one['leaves'], turn)[0]
            shots.append(sprite([(one['v'] / big, one['n'], one['t'], np.full(len(one['v']), .02)), (lv / big, ln, lt, lc[:, 0] * .95 + .05, luv)], turn, 128, pic))
        pics.append(shots)
        sizes.append(big)
    one = [p[0] for p in pics]
    two = [p[1] for p in pics]
    all_ = one + two[:3] + [clump(one[:3] + one[1:3], 1, 9, .56), clump(one[3:] * 2 + one[1:3], 2, 12, .60), clump(one[3:], 3, 11, .62), clump(one[:3], 4, 7, .52)]
    return out, all_, sizes


if __name__ == '__main__':
    import time
    from PIL import Image
    t = time.time()
    p, _ = picture()
    im = Image.new('RGB', (p.shape[1], p.shape[0]), (120, 130, 140))
    im.paste(Image.fromarray(p[..., :3]), mask=Image.fromarray(p[..., 3]))
    im.resize((1024, 1024), Image.NEAREST).save('/tmp/plants.png')
    print(time.time() - t)
    o, pics, sizes = trees()
    print(time.time() - t, sizes)
    for k, v in o.items():
        print(k, 'fine', len(v[0][4]), len(v[1][4]), 'plain', len(v[2][4]), len(v[3][4]))
    im = Image.new('RGB', (128 * 6, 256), (120, 130, 140))
    for i, q in enumerate(pics):
        # lit from the upper left
        f = q[..., 1:3] / 127.5 - 1
        l = np.clip(-.5 * f[..., 0] + .6 * f[..., 1] + .5 * np.sqrt(np.clip(1 - (f ** 2).sum(-1), 0, 1)), 0, 1) * .8 + .35
        c = np.array([.09, .13, .07]) + (np.array([.30, .40, .17]) - [.09, .13, .07]) * np.clip((q[..., 0:1] / 255. - .2) / .6, 0, 1)
        im.paste(Image.fromarray((np.clip(c * l[..., None], 0, 1) * 255).astype(np.uint8)), (i % 6 * 128, i // 6 * 128), Image.fromarray((q[..., 3] > 110).astype(np.uint8) * 255))
    im.resize((1536, 512), Image.NEAREST).save('/tmp/trees.png')

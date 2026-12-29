"""What stands and lies in the red canyon: poplars, apricot trees and old junipers, bushes, grass, fallen blocks with their own stripes, driftwood, the boulder in the gate,
the trickle in the green place, and the water that comes over the rim when it pours. canyon.py puts them where they belong."""
import numpy as np
from scipy import ndimage

import canyon_rock as rock
import landkit as kit
from landbuild import clump, sprite
from landkit import CELL_NEAR, NEAR, at, carve, noise, nooks, smin, step, thin_more, unit
from plants import Cards, Sheet, bare_shrub, fewer_cards, grass_tuft, leaf_clump, leafy_tree, seg, side_of, _line

SCANS = '/mnt/project-files/cc0/scans'
MINE = open(__file__).read().split('\n# ---- water')[0]


class Noted:
    """writes down what a builder gives to the land, so that it can be given again without the work"""
    def __init__(self):
        self.told = []

    def shape(self, *a, **k):
        self.told.append(('shape', a, k))

    def picture(self, *a, **k):
        self.told.append(('picture', a, k))


def again(land, name, make):
    """make(land), or what it gave the last time if nothing up to the water part of this file has changed"""
    def go():
        n = Noted()
        return make(n), n.told
    out, told = rock.once(name, MINE, go, False)
    for what, a, k in told:
        getattr(land, what)(*a, **k)
    return out


# ------------------------------------------------------------ the pictures on the cards
def full(a, b):
    """one picture over the other, so that no hole is left in the middle"""
    out = b.copy()
    m = a[..., 3] > 100
    out[m] = a[m]
    return out


def fruit(a, seed, many=13):
    """apricots between the leaves"""
    g = np.random.default_rng(seed)
    a = a.copy()
    n = len(a)
    on = np.argwhere(a[..., 3] > 100)
    for _ in range(many):
        y, x = on[g.integers(len(on))]
        yy, xx = np.mgrid[:n, :n]
        d = np.hypot(xx - x, yy - y)
        r = g.uniform(2.5, 3.5)
        m = (d < r) & (a[..., 3] > 100)
        lit = np.clip(1.08 - .10 * ((xx - x) * .5 + (yy - y)), .6, 1.2)
        a[m] = np.concatenate([np.clip(np.array([206, 122, 48]) * lit[m][:, None], 0, 255), np.full((m.sum(), 1), 255)], 1)
    return a


def spray(tones, wood=(84, 66, 52)):
    """juniper: scaly twigs in fans"""
    def draw(d, n, g):
        for _ in range(54):
            a, r = g.random() * 6.28, g.random() ** .7 * n * .33
            p = np.array([n * .5 + np.cos(a) * r, n * .52 + np.sin(a) * r * .85])
            out = a + g.normal(0, .5)
            for k in range(7):
                b = out + (k - 3) * .30
                q = p.copy()
                for i in range(int(g.uniform(4, 9))):
                    e = q + np.array([np.cos(b), np.sin(b)]) * 2.4
                    _line(d, q, e, np.array(tones[g.integers(len(tones))]) * (.70 + .5 * i / 8), 3)
                    q = e
                    b += g.normal(0, .16)
    return draw


def caper(tones, stem=(116, 82, 62)):
    """a round cushion of shoots with small leaves that hangs over an edge, ragged below"""
    def draw(d, n, g):
        for i in range(520):
            a, r = g.random() * 6.28, g.random() ** .55
            p = np.array([n * (.5 + np.cos(a) * r * .43), n * (.40 + np.sin(a) * r * (.44 + .10 * g.random()))])
            v = unit(np.array([(p[0] / n - .5) * 2 + g.normal(0, .3), 1.]))
            t = np.array(tones[g.integers(len(tones))]) * g.uniform(.70, 1.12) * (1.12 - .45 * p[1] / n)
            if i % 6 == 0:
                _line(d, p, p + v * g.uniform(5, 12), stem)
            q = g.uniform(1.7, 2.9)
            for k in range(3):
                c = p + v * k * 3. + [(1 if k % 2 else -1) * q, 0]
                d.ellipse([c[0] - q, c[1] - q * .85, c[0] + q, c[1] + q * .85], fill=tuple(int(x) for x in np.clip(t, 0, 255)) + (255,))
    return draw


def big_leaf(tone, vein, rim_):
    """one leaf of the desert's rhubarb from above, as wide as a tray, stem at the lower edge, crumpled between red veins"""
    def draw(d, n, g):
        a = np.linspace(0, 2 * np.pi, 60, endpoint=False)
        r = n * (.44 + .025 * np.sin(a * 7 + 1) + .018 * np.sin(a * 13)) * (1 - .16 * np.exp(-((a - np.pi / 2 + np.pi) % (2 * np.pi) - np.pi) ** 2 * 12))
        c = np.array([n * .5, n * .52])
        ring = [tuple(c + [np.cos(b) * q, np.sin(b) * q * .98]) for b, q in zip(a, r)]
        d.polygon(ring, fill=tuple(rim_) + (255,))
        d.polygon([tuple(c + (np.array(p) - c) * .955) for p in ring], fill=tuple(tone) + (255,))
        foot = np.array([n * .5, n * .93])
        for i in range(-5, 6):                                 # veins, and light and dark cushions between them
            b = -np.pi / 2 + i * .27
            p, v = foot.copy(), np.array([np.cos(b), np.sin(b)])
            for k in range(60):
                e = p + v * 1.9
                if np.hypot(*(e - c)) > n * .42:
                    break
                for s in (-1, 1):
                    q = e + np.array([-v[1], v[0]]) * s * (2.5 + k * .11)
                    if np.hypot(*(q - c)) < n * .40 and k % 3 == 0:
                        t = np.array(tone) * (1.22 if s < 0 else .80)
                        d.ellipse([q[0] - 2.6, q[1] - 2, q[0] + 2.6, q[1] + 2], fill=tuple(int(x) for x in np.clip(t, 0, 255)) + (255,))
                _line(d, p, e, vein, 2 if k < 34 else 1)
                p = e
                v = unit(v + np.array([0, .004 * abs(i)]) + g.normal(0, .012, 2))
    return draw


def cushion(tones, bloom):
    """thyme: a low dense cushion"""
    def draw(d, n, g):
        for _ in range(420):
            x = g.normal(0, .19)
            y = g.random() ** 1.5 * .46 * np.sqrt(max(1 - (x / .47) ** 2, 0))
            p = np.array([n * (.5 + x), n * (1 - y)])
            t = np.array(bloom[g.integers(len(bloom))] if g.random() < .16 and y > .12 else tones[g.integers(len(tones))]) * (.6 + 1.1 * y)
            _line(d, p, p + [g.normal(0, 1.4), -g.uniform(1, 4)], np.clip(t, 0, 255), 2)
    return draw


def sheet():
    s = Sheet(4, 3)
    c = lambda seed, spread, **k: leaf_clump(SCANS, 'leaves_beech', seed, spread=spread, **k)
    k = dict(many=70, sat=.50, bright=(.44, .84), tint=(.95, 1., .66), size=.135)
    s.paste(0, 0, full(c(11, .36, **k), c(21, .20, **k)))
    k = dict(many=66, sat=.52, bright=(.48, .90), tint=(1.08, 1., .56), size=.135)
    s.paste(1, 0, full(c(12, .36, **k), c(22, .20, **k)))
    k = dict(many=44, sat=.54, bright=(.42, .82), tint=(.94, 1., .62), size=.17)
    s.paste(2, 0, fruit(full(c(13, .36, **k), c(23, .20, **k)), 5))
    s.cell(3, 0, spray([(64, 80, 58), (52, 68, 52), (78, 92, 64), (44, 58, 48), (92, 100, 72)]))
    straw = [(178, 150, 100), (156, 128, 84), (194, 168, 118), (136, 110, 74), (120, 112, 66)]
    s.cell(0, 1, grass_tuft(straw, 80, .62, .95, heads=[(206, 186, 146), (190, 168, 128)]))
    s.cell(1, 1, grass_tuft(straw + [(112, 116, 66)], 46, .62, .62))
    s.cell(2, 1, grass_tuft([(84, 104, 52), (70, 90, 46), (102, 118, 60), (126, 126, 70)], 44, .95, .16, heads=[(118, 92, 62), (134, 106, 72)]))
    s.cell(3, 1, grass_tuft([(134, 142, 116), (118, 128, 104), (150, 156, 128), (104, 112, 90)], 60, .80, .60, heads=[(158, 160, 120), (146, 150, 112)]))
    s.cell(0, 2, caper([(84, 92, 52), (70, 78, 44), (98, 100, 58), (108, 100, 60)]))
    s.cell(1, 2, big_leaf((104, 112, 62), (156, 72, 62), (146, 78, 62)))
    s.cell(2, 2, cushion([(96, 104, 70), (82, 90, 62), (112, 116, 78)], [(146, 104, 134), (128, 90, 122)]))
    s.cell(3, 2, bare_shrub((132, 108, 84), None, 11))
    return s


# ------------------------------------------------------------ trees
def poplar(seed, tall, wide, boxes, cards=150):
    """slim and straight like a feather, all boughs go up"""
    g = np.random.default_rng(seed)
    k = Cards()
    bow = g.normal(0, .014, 2) * tall
    mid = lambda f: np.array([bow[0] * f ** 2, tall * f, bow[1] * f ** 2])
    for j in range(cards):
        f = .07 + .88 * ((j + .5) / cards) ** .95
        r = wide * .5 * (min(f / .30, 1) ** .6 * (1 - ((f - .30) / .72) ** 2 if f > .30 else 1) + .05) * g.uniform(.55, .95)
        a = j * 2.39996 + g.normal(0, .3)
        d = np.array([np.cos(a), 0, np.sin(a)])
        s = g.uniform(.62, .86) * (.60 + .62 * np.sqrt(max(r / (wide * .5), .05)))
        up = unit(np.array([0, 1., 0]) + d * .16 + g.normal(0, .08, 3))
        e = unit(np.cross(up, d + g.normal(0, .45, 3)))
        open_ = np.clip(.45 + .6 * r / (wide * .5), .4, 1)
        k.add(mid(f) + d * r * .72 - up * s * .9, e * s, up * s * 2.5, boxes[g.integers(len(boxes))], face=unit(d + [0, .30, 0]), col=(open_ * .75, .25 + .4 * f, 0, 1), top=(open_, .4 + .6 * f, 0, 1))
    r0 = tall * .010 + .06
    a = np.linspace(0, 2 * np.pi, 8)[:-1]
    ring = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
    v = np.concatenate([ring * r0 * 1.5 + [0, -.4, 0], ring * r0 + [0, tall * .10, 0], ring * r0 * .3 + mid(.86)])
    m = len(a)
    t = np.array([[[i + b, (i + 1) % m + m + b, (i + 1) % m + b], [i + b, i + m + b, (i + 1) % m + m + b]] for b in (0, m) for i in range(m)]).reshape(-1, 3)
    return dict(v=v, n=np.tile(ring, (3, 1)), t=t, c=np.tile([.75, 0, 0, 1.], (len(v), 1)), uv=np.stack([np.tile(a / np.pi, 3), v[:, 1] * .5], 1), leaves=k.got())


def juniper(seed, boxes):
    """old, low and bent by the wind, with one dead bough. Every bough leaves the trunk and none runs across it or another: seen from any side they only fork"""
    g = np.random.default_rng(seed)
    sticks, heaps = [], []
    p, v, r = np.array([0, -.4, 0]), unit(np.array([.22, 1, .1])), .23
    turn = g.uniform(0, 6.28)
    for i in range(5):                                         # a trunk that winds itself up
        a = turn + i * 1.3
        q = p + v * (.62 if i else .9)
        sticks.append((p, q, r, r * .84))
        p, r = q, r * .84
        v = unit(v + np.array([np.cos(a) * .38, .35, np.sin(a) * .38]))
        b = turn + i * 2.4 + 1.
        if i == 1:                                             # the dead one, on its own side, steeply up
            w = np.array([np.cos(b), 1.0, np.sin(b)])
            sticks.append((p, p + unit(w) * .75, r * .42, r * .24))
            sticks.append((p + unit(w) * .75, p + unit(w) * .75 + unit(w * [1.6, .6, 1.6]) * .55, r * .24, .012))
        elif i > 1:
            w = unit(np.array([np.cos(b), .55, np.sin(b)]))
            e = p + w * g.uniform(.95, 1.45)
            sticks.append((p, (p + e) / 2 + [0, .06, 0], r * .60, r * .40))
            sticks.append(((p + e) / 2 + [0, .06, 0], e, r * .40, r * .16))
            heaps += [(e + [0, .10, 0], g.uniform(.70, .90)), ((p + e) / 2 + [0, .45, 0], g.uniform(.55, .75))]
    heaps += [(p + v * .15, .85), (p - v * .3 + [.3, 0, -.3], .70)]

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), .07)
        q = np.stack([p[..., 0] + p[..., 1] * .5, p[..., 1] * .25, p[..., 2] - p[..., 1] * .4], -1)
        return o + .05 * noise(q, .28, seed, 2, kind='lump')
    v_, n, t = carve(f, (-2.6, -.5, -2.6), (2.6, 4.2, 2.6), .055, .016)
    k = Cards()
    for c0, r in heaps:
        for j in range(17):
            y = 1 - 1.7 * (j + .5) / 17
            a = j * 2.39996 + g.random() * .5
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y * .62, np.sin(a) * q])
            out = unit(d + [0, .2, 0])
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            s = g.uniform(.46, .66)
            w = np.cross(out, e)
            k.add(c0 + d * r * g.uniform(.6, 1.) - w * s, e * s, w * s * 2, boxes[0], face=unit(out + [0, .3, 0]), col=(np.clip(.6 + .4 * y, .45, 1), .15, 0, 1))
    c = np.stack([.45 + .55 * nooks(f, v_, n, .5, 3), 0 * v_[:, 0], 0 * v_[:, 0], 0 * v_[:, 0] + 1], 1)
    return dict(v=v_, n=n, t=t, c=c, uv=np.stack([np.arctan2(v_[:, 0], v_[:, 2]) / np.pi, v_[:, 1] * .5], 1), leaves=k.got())


def trees(land, s, pic):
    """all kinds in two finenesses and as a picture. Gives their names and how high they are"""
    b = lambda i, j=0: s.box(i, j)
    pics, sizes = [], []

    def one(name, m, few_part, bigger, paint, off=.10):
        v, n, c, t = m['v'], m['n'], m['c'], m['t']
        lv, ln, luv, lc, lt = m['leaves']
        land.shape(name + '_0', v, n, t, paint, c, m['uv'], kind=True)
        land.shape(name + '_l0', lv, ln, lt, 'leaves', lc, luv, kind=True)
        t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(v, m['uv'], c, t, off, crumbs=True), v, n, c, m['uv'])
        land.shape(name + '_1', v1, n1, t1, paint, c1, u1, kind=True)
        f = fewer_cards(m['leaves'], few_part, bigger)
        land.shape(name + '_l1', f[0], f[1], f[4], 'leaves', f[3], f[2], kind=True)
        big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]]).max() * 2)
        pics.append(sprite([(v / big, n, t, np.full(len(v), .02)), (lv / big, ln, lt, lc[:, 0] * .9 + .1, luv)], .5, 128, pic))
        sizes.append(big)
    one('poplar0', poplar(301, 17., 3.1, [b(0), b(0), b(1)]), .36, 1.62, 'bark')
    one('poplar1', poplar(302, 13.5, 2.7, [b(0)], 128), .36, 1.62, 'bark')
    one('poplar2', poplar(303, 15., 2.9, [b(1), b(1), b(0)], 138), .36, 1.62, 'bark')
    one('apricot0', leafy_tree(311, 5.6, 6.2, [b(2), b(2), b(0)], .19, 15, 14, 1.10, fork=.26), .40, 1.55, 'bark', .06)
    one('apricot1', leafy_tree(312, 4.6, 4.8, [b(2), b(0)], .16, 13, 13, 1.0, fork=.24), .40, 1.55, 'bark', .06)
    one('juniper0', juniper(321, [b(3)]), .5, 1.4, 'old', .06)
    one('juniper1', juniper(322, [b(3)]), .5, 1.4, 'old', .06)
    pics.append(clump(pics[:3], 4, 7, .80))
    sizes.append(20.)
    land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0), True)
    return ['poplar0', 'poplar1', 'poplar2', 'apricot0', 'apricot1', 'juniper0', 'juniper1'], np.array(sizes)


BROAD = {'feather': .37, 'tuft': .28, 'rush': .25, 'wormwood': .35, 'thyme': .27, 'thorn': .42}      # from the middle of a tuft to its ends. Broader ones are hollow like a nest


def low_plants(land, s):
    """tufts, bushes, the hanging caper (it grows out along +z) and the rhubarb's rosette"""
    def cards(name, boxes, wide, tall, low=.42, paint='grass'):
        """three pictures as the sides of a triangle. Never two or three through one middle: from above that is a cross or a star"""
        k = Cards()
        for i in range(3):
            foot, half = side_of(i, 3, wide)
            k.add(foot, half, (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
        v, n, uv, c, t = k.got()
        land.shape(name, v, n, t, paint, c, uv, kind=True)
    for name, box, tall, more in (('feather', (0, 1), .66, {}), ('tuft', (1, 1), .42, {}), ('rush', (2, 1), 1.10, dict(paint='reed')), ('wormwood', (3, 1), .62, dict(low=.5, paint='shrub')),
                                  ('thyme', (2, 2), .36, dict(low=.5, paint='shrub')), ('thorn', (3, 2), .74, dict(low=.7, paint='shrub'))):
        cards(name, [s.box(*box)], BROAD[name], tall, **more)
    k = Cards()
    for x, z, w, l, y in ((0, .12, .95, 1.25, .0), (.10, .38, .80, 1.0, .10)):
        k.hang((x, .18 + y, z), (w, 0, x * -.4), (x * .3, -l, .20), s.box(0, 2), face=unit(np.array([x, .75, 1.])), col=(.9, .05, 0, 1), top=(.75, 1, 0, 1))
    v, n, uv, c, t = k.got()
    land.shape('caper', v, n, t, 'bush', c, uv, kind=True)
    k, g = Cards(), np.random.default_rng(9)
    for i in range(6):                                         # leaves that lie round the middle, their far edge a little up. Steeper or wider they close to a bowl and look like a shell
        a = i * 1.047 + g.normal(0, .12)
        d, e = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
        l = g.uniform(.85, 1.15)
        k.add(d * .10 + [0, .05 + .03 * (i % 3), 0], e * l * .38, d * l * .86 + [0, l * g.uniform(.16, .34), 0], s.box(1, 2), face=unit(np.array([0, 1, 0]) - d * .2), col=(.75, .02, 0, 1), top=(1, .10, 0, 1))
    v, n, uv, c, t = k.got()
    land.shape('rhubarb', v, n, t, 'leaf', c, uv, kind=True)


# ------------------------------------------------------------ stones
def block(seed, flat=.72):
    """broken out of a hard layer: even above and below, torn sides"""
    g = np.random.default_rng(seed)
    n = [np.array([0, 1., 0]), np.array([0, -1., 0])]
    r = [flat * .62, .42]
    for i in range(7):
        a = 2 * np.pi * (i + g.uniform(-.3, .3)) / 7
        n.append(unit(np.array([np.cos(a), g.normal(0, .22), np.sin(a)])))
        r.append(g.uniform(.72, 1.05))
    for i in range(3):
        n.append(unit(np.array([g.normal(), .9, g.normal()])))
        r.append(g.uniform(.62, .80))
    n, r = np.array(n), np.array(r)
    return lambda p: kit.smax((p @ n.T - r)[..., 2:].max(-1), (p @ n.T - r)[..., :2].max(-1), .05) + .05 * noise(p, .8, seed, 3) + .02 * noise(p * [1, 3, 1], .3, seed + 5, 2)


def stones(land):
    for i in range(3):
        f = block(400 + i, (.72, .95, .5)[i])
        v, n, t = carve(f, (-1.35, -.6, -1.35), (1.35, 1., 1.35), .062, .014)
        c = np.stack([.4 + .6 * nooks(f, v, n, .6, 4), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
        for j, off in enumerate((.022, .07, .16)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('block%d_%d' % (i, j), v2, n2, t2, 'block', c2, kind=True)
    for i in range(2):                                         # river stones: round and small
        flat = np.array([[1., .62, .8], [.8, .7, 1.]][i])
        f = lambda p: (np.linalg.norm(p / flat, axis=-1) - 1) * .6 + .10 * noise(p, 1.3, 420 + i, 1)
        v, n, t = carve(f, (-1.3, -.9, -1.3), (1.3, .9, 1.3), .2, .09)
        land.shape('cobble%d' % i, v, n, t, 'block', np.tile([.95, 0, 0, 1.], (len(v), 1)), kind=True)


def boulder(land, near, gap, y0):
    """as big as a house, fallen from the rim and stuck between the two walls of the gate. gap: its two ends (x, z), y0: its lowest height"""
    a, b = np.asarray(gap[0], float), np.asarray(gap[1], float)
    mid, long = (a + b) / 2, np.linalg.norm(b - a)
    e = (b - a) / long
    turn = np.array([[e[0], 0, -e[1]], [0, 1, 0], [e[1], 0, e[0]]])
    tilt = np.radians(13)
    ro = np.array([[np.cos(tilt), -np.sin(tilt), 0], [np.sin(tilt), np.cos(tilt), 0], [0, 0, 1]])
    half = np.array([long / 2 + 1.0, 3.9, 4.4])
    f0 = block(431, 1.3)

    def f(p):                                                  # in its own place: x from wall to wall
        q = p @ ro
        k = q / half
        return kit.smax(f0(k * [.86, .78, .86]) * 4., np.abs(q[..., 0]) - half[0], .5) + .35 * noise(p, 3.1, 433, 3) + .12 * noise(p, 1., 434, 2, kind='lump')
    v, n, t = carve(f, -half * 1.35, half * 1.35, .17, .035)
    c = np.stack([.45 + .55 * nooks(f, v, n, 2.6, 4) * step(-1.2, .5, n[:, 1] + .3), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    foot = np.array([mid[0], float(at(near, mid[None], NEAR)[0]), mid[1]])
    lift = y0 - foot[1] - v[:, 1].min()
    lods = []
    for off in (.05, .22, .7):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        p = v2 @ turn.T + [0, lift, 0] + foot
        lods.append([(p, n2 @ turn.T, t2, 'block', c2)])
    land.lone('boulder', foot, lods, [16, 80, 9000])
    return foot + [0, lift, 0]


def driftwood(land):
    """whole trees that the last flood has left, bleached by the sun"""
    def one(name, sticks, lo, hi, seed):
        def f(p):
            o = np.full(p.shape[:-1], 9.)
            for a, b, ra, rb in sticks:
                o = smin(o, seg(p, a, b, ra, rb), .09)
            return o + .045 * noise(p * [.25, 1, 1], .24, seed, 2, kind='lump')
        v, n, t = carve(f, lo, hi, .055, .014)
        c = np.stack([.45 + .55 * nooks(f, v, n, .4, 3), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
        for j, off in enumerate((.018, .07)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('%s_%d' % (name, j), v2, n2, t2, 'drift', c2, kind=True)
    # lying along x, its roots at one end; every bough leaves it on its own height, so that none lies across another
    one('log0', [((-3., .26, 0), (0, .34, .15), .27, .22), ((0, .34, .15), (2.9, .52, -.12), .22, .10), ((1.0, .38, .1), (2.3, 1.05, .62), .09, .025), ((-.4, .40, .1), (.5, .95, -.55), .07, .02),
                 *[((-3., .3, 0), (-3.35 - .25 * (i % 2), .3 + .85 * np.sin(b), .85 * np.cos(b)), .17, .03) for i, b in enumerate((.2, 1.1, 2.0, 2.9, 3.9))]], (-4, -.5, -1.2), (3.2, 1.6, 1.2), 441)
    one('log1', [((-1.7, .10, 0), (.2, .16, .12), .15, .12), ((.2, .16, .12), (1.8, .10, -.2), .12, .05), ((.4, .18, .1), (1.3, .55, .5), .055, .018)], (-2.1, -.4, -.7), (2.1, .9, .9), 442)


# ---- water
def ribbon(line, wide, y, cols=5, uv_across=1.):
    """a strip along a line. Gives corners, how far across (-1 to 1) and along, triangles that look up"""
    al = unit(np.gradient(line, axis=0))
    o = np.stack([-al[:, 1], al[:, 0]], 1)
    u = np.linspace(-1, 1, cols)
    p = line[:, None] + o[:, None] * (u[None, :, None] * np.broadcast_to(wide, len(line))[:, None, None])
    v = np.stack([p[..., 0], np.broadcast_to(np.asarray(y)[:, None], p.shape[:2]), p[..., 1]], -1).reshape(-1, 3)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    uv = np.stack([np.tile(u, len(line)), np.repeat(s, cols)], 1)
    i = np.arange((len(line) - 1) * cols).reshape(-1, cols)[:, :-1].ravel()
    t = np.concatenate([np.stack([i, i + 1, i + cols + 1], 1), np.stack([i, i + cols + 1, i + cols], 1)])
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if w[:, 1].sum() < 0:
        t = t[:, ::-1]
    return v, uv, t


def cascades(land, river, wide, en, edge, many=7, room=34.):
    """where the rain gathers on the flat land it comes over the rim and falls from ledge to ledge down the gullies.
    en, edge: tables, how far inside the rock a spot is and how far inside the rim stands. From there it runs over the ground to the river.
    runs.png, seen from above, one dot is half a metre: how far beside the middle of the water (r, .5 is the middle, .25 and .75 its two edges), whether there is any (g), how far along (b, 128 m).
    The paints of rock and ground draw the water by it, so it clings to every ledge"""
    soft = ndimage.gaussian_filter(en, 1.6)
    gz, gx = np.gradient(soft, CELL_NEAR)
    ij = np.argwhere(np.abs(en - edge - .8) < .35)
    q = (ij[:, ::-1] / (len(en) - 1) - .5) * NEAR
    m = (np.abs(q[:, 1]) < 236) & (np.abs(q[:, 0]) < 110)
    q = q[m][::5]
    way = [q]
    for _ in range(420):                                       # drops run down from the whole rim; where many arrive together there is a gully
        d = np.stack([at(gx, q, NEAR), at(gz, q, NEAR)], 1)
        go = at(en, q, NEAR) > .4
        q = q - d / (np.linalg.norm(d, axis=1, keepdims=True) + 1e-6) * .25 * go[:, None]
        way.append(q)
    way = np.stack(way, 1)                                     # (drops, steps, 2)
    end = way[:, -1]
    line = np.stack([np.interp(-end[:, 1], -rock.MAIN[:, 1], rock.MAIN[:, 0]), end[:, 1]], 1)
    fine = (np.linalg.norm(end - line, axis=1) < 46) & (at(en, end, NEAR) < 1.5)
    mates = (np.linalg.norm(end[:, None] - end[None], axis=-1) < 2.2).sum(1) * fine
    take = []
    for i in np.argsort(-mates):
        if len(take) < many and mates[i] > 0 and all(np.linalg.norm(end[i] - end[j]) > room for j in take):
            take.append(i)
    side = 1024
    r, g, b = np.full((side, side), .5), np.zeros((side, side)), np.zeros((side, side))
    grid = (np.arange(side) + .5) / side * NEAR - NEAR / 2
    for nr, i in enumerate(take):
        half = 2.2 + 1.7 * (nr * .618 % 1)
        c = way[i]
        c = c[np.concatenate([[True], np.linalg.norm(np.diff(c, axis=0), axis=1) > .05])]
        c = np.stack([ndimage.gaussian_filter1d(c[:, j], 6) for j in (0, 1)], 1)[::2]
        back = unit(c[0] - c[4])
        f = np.linspace(1, 0, 28)[:-1, None]
        before = c[0] + back * f * 14 + np.stack([-back[1], back[0]]) * np.sin(f * 5 + nr) * f * 1.6
        k = np.argmin(np.linalg.norm(river - c[-1], axis=1))
        to = river[k] - c[-1]
        long = np.linalg.norm(to)
        f = np.linspace(0, 1, max(int(long * 2), 3))[1:, None]
        after = c[-1] + to * f + np.array([-to[1], to[0]]) / long * np.sin(f * 7 + nr) * 1.1 * f * (1 - f) * 4
        c = np.concatenate([before, c, after])
        c = np.stack([ndimage.gaussian_filter1d(c[:, j], 2, mode='nearest') for j in (0, 1)], 1)
        a = unit(np.gradient(c, axis=0))
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
        there = step(0, 9, run) * step(-.5, 2.5, run[-1] - run - wide[k])
        lo, hi = c.min(0) - 8, c.max(0) + 8
        ix, iz = np.where((grid > lo[0]) & (grid < hi[0]))[0], np.where((grid > lo[1]) & (grid < hi[1]))[0]
        q = np.stack(np.meshgrid(grid[ix], grid[iz]), -1)
        near_ = np.argmin(((q[:, :, None] - c[None, None]) ** 2).sum(-1), -1)
        d = q - c[near_]
        beside = d[..., 0] * -a[near_, 1] + d[..., 1] * a[near_, 0]
        dist = np.linalg.norm(d, axis=-1)
        w = half * (1 + .5 * step(0, 1, (run[near_] - run[-1] + long) / 6))
        at_ = np.ix_(iz, ix)
        mine = (dist < 7.5) & (g[at_] == 0)
        r[at_] = np.where(mine, np.clip(.5 + beside / w * .25, 0, 1), r[at_])
        g[at_] = np.where(mine, np.maximum(there[near_] * step(7.4, 6.4, dist), 1 / 255), g[at_])
        b[at_] = np.where(mine, np.clip(run[near_] / 128, 0, 1), b[at_])
    land.picture('runs.png', (np.dstack([r, g, b]) * 255 + .5).astype(np.uint8))
    return [(np.round(way[i, 0]).tolist(), np.round(way[i, -1]).tolist(), int(mates[i])) for i in take]

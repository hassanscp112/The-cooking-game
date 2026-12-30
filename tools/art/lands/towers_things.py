"""What stands by the river under the stone towers: fountains of bamboo that bow outwards, the old fig with its hanging roots, bushes and ferns that cling to rock, boulders of limestone,
rafts of bamboo with their bows turned up, the floating bridge made of them, a few steps down to the water, stone that hangs from a roof, lanterns of woven cane."""
import numpy as np
from PIL import Image

import landkit as kit
from desert_rock import lighter
from landbuild import clump, sprite
from landkit import carve, nooks, noise, smax, smin, step, thin_more, unit
from plants import Cards, Sheet, fewer_cards, grass_tuft, leaf_clump, leafy_tree, seg
from terraces_things import SCANS, Growth, _blade, again, bamboo_spray, kept, plume

FERN_SCANS = '/mnt/project-files/cc0/scans'


# ------------------------------------------------------------ small pictures
def ivy(d, n, g):
    """a curtain of creepers that hangs from a ledge, ragged below"""
    tones = [(58, 78, 36), (46, 64, 32), (72, 92, 42), (88, 104, 48), (40, 56, 30)]
    for i in range(15):
        x = n * (.06 + .88 * (i + .5) / 15 + g.normal(0, .015))
        long = n * (.42 + .55 * g.random() ** .8) * (1 - .35 * abs(x / n - .5))
        p = np.array([x, 0.])
        while p[1] < long:
            q = p + [g.normal(0, 1.0), 2.4]
            d.line([tuple(p), tuple(q)], fill=(52, 52, 34, 255), width=1)
            p = q
            for s in (-1, 1):
                if g.random() < .75 * (1 - .5 * p[1] / long):
                    a = np.pi / 2 - s * g.uniform(.3, 1.1)
                    _blade(d, p, (np.cos(a), np.sin(a)), n * g.uniform(.05, .085), n * .034, np.array(tones[g.integers(5)]) * g.uniform(.75, 1.15))


def roots(d, n, g):
    """thin roots of the fig that hang in the air, in loose bundles"""
    for i in range(30):
        x = n * np.clip(.5 + g.normal(0, .2), .04, .96)
        long = n * g.uniform(.45, .98)
        p, t = np.array([x, 0.]), np.array([96, 80, 62]) * g.uniform(.6, 1.15)
        w = 2 if g.random() < .2 else 1
        while p[1] < long:
            q = p + [g.normal(0, .5) + (x / n - .5) * -.10, 3.]
            d.line([tuple(p), tuple(q)], fill=tuple(int(v) for v in t) + (255,), width=w)
            p = q


def taro(d, n, g):
    """broad leaves on long stalks, at the wet edge"""
    for i in range(9):
        a = -.95 + 1.9 * i / 8 + g.normal(0, .08)
        long = n * g.uniform(.45, .78)
        e = np.array([n * .5 + np.sin(a) * long, n - np.cos(a) * long])
        d.line([(n * .5, n - 1), tuple(e)], fill=(78, 88, 48, 255), width=2)
        w = unit(np.array([np.sin(a) * 1.0 + g.normal(0, .15), .55]))
        s = np.array([-w[1], w[0]])
        r = n * g.uniform(.085, .13)
        tone = np.array([(62, 88, 40), (52, 76, 38), (78, 100, 46)][g.integers(3)]) * g.uniform(.8, 1.1)
        o = [e + w * r * c + s * r * q for c, q in ((-.55, .75), (-.05, .95), (.7, .6), (1.5, 0), (.7, -.6), (-.05, -.95), (-.55, -.75), (-.2, 0))]
        d.polygon([tuple(v) for v in o], fill=tuple(int(v) for v in tone) + (255,))
        d.line([tuple(e - w * r * .1), tuple(e + w * r * 1.3)], fill=tuple(int(v * 1.35) for v in tone) + (255,), width=1)


def ribbons(d, n, g):
    """water weed: long soft ribbons that all bend one way"""
    for i in range(26):
        p, v = np.array([n * (.5 + g.normal(0, .13)), n - 1.]), unit(np.array([g.normal(0, .12), -1.]))
        t = np.array([(52, 70, 34), (66, 82, 38), (44, 60, 34), (82, 92, 44)][g.integers(4)]) * g.uniform(.75, 1.1)
        for k in range(int(g.uniform(10, 22))):
            q = p + v * n * .042
            d.line([tuple(p), tuple(q)], fill=tuple(int(c) for c in t) + (255,), width=3 if k < 12 else 2)
            p, v = q, unit(v + [.030 + g.normal(0, .02), .004])


def fern_of(im, n, g, many=9):
    import leaves
    fronds = leaves.cut(FERN_SCANS, 'plant_fern', 0, .008)
    for i in range(many):
        a = -1.2 + 2.4 * i / (many - 1) + g.normal(0, .08)
        f = leaves.tone(fronds[g.integers(len(fronds))], .58, g.uniform(.40, .70), (.92, 1., .70))
        h = int(n * g.uniform(.62, .88))
        f = f.resize((max(int(f.width * h / f.height * 1.25), 6), h), Image.BOX)
        big = Image.new('RGBA', (n * 2, n * 2))
        big.alpha_composite(f, (n - f.width // 2, n - h))
        im.alpha_composite(big.rotate(-np.degrees(a), center=(n, n), resample=Image.NEAREST).crop((n // 2, 0, n // 2 + n, n)))


def full(seed, **how):
    """a leaf clump without the hole that a ring of leaves leaves in its middle: seen against the sky it was a wreath"""
    a, b = leaf_clump(SCANS, seed=seed, **how), leaf_clump(SCANS, seed=seed + 50, **{**how, 'many': how['many'] // 3 + 4, 'spread': .13})
    under = (a[..., 3:] < 128) & (b[..., 3:] > 128)
    return np.where(under, b, a)


def sheet_of():
    s = Sheet(4, 4, seed=18)
    s.paste(0, 0, full(1, folder='leaves_oak-green', many=58, sat=.46, bright=(.20, .52), tint=(.88, 1., .64), size=.22))
    s.paste(1, 0, full(2, folder='leaves_beech', many=42, sat=.42, bright=(.24, .58), tint=(.90, 1., .62), size=.19))
    tones = [(92, 104, 50), (76, 90, 44), (108, 116, 56), (62, 78, 40), (124, 124, 66), (84, 98, 54)]
    s.cell(2, 0, bamboo_spray(tones, (96, 92, 58), 104))
    s.cell(3, 0, bamboo_spray(tones[1:] + [(138, 128, 74)], (104, 96, 62), 88))
    s.cell(0, 1, grass_tuft([(80, 102, 42), (66, 90, 38), (94, 112, 48), (74, 94, 42)], 13, .92, .20))
    s.cell(1, 1, grass_tuft([(74, 92, 40), (60, 78, 34), (88, 102, 46), (100, 106, 52)], 52, .96, .28, heads=[(126, 116, 70), (112, 104, 64)]))
    s.cell(2, 1, grass_tuft([(70, 88, 40), (58, 74, 36), (84, 96, 46), (100, 104, 56)], 44, .80, .40))
    s.cell(3, 1, taro)
    for c, seed, many in ((0, 1, 9), (3, 5, 7)):
        im = Image.new('RGBA', (128, 128))
        fern_of(im, 128, np.random.default_rng(seed), many)
        a = np.asarray(im).copy()
        a[..., 3] = 255 * (a[..., 3] > 90)
        s.paste(c, 2, a)
    s.cell(1, 2, plume((98, 90, 58), (128, 115, 94), (78, 88, 46), 6))
    s.cell(2, 2, ivy)
    s.cell(0, 3, grass_tuft([(92, 102, 54), (78, 90, 46), (108, 112, 62)], 18, .98, .12, heads=[(104, 82, 54), (118, 92, 62)], wide=2))
    s.cell(1, 3, roots)
    s.cell(2, 3, ribbons)
    s.paste(3, 3, full(7, folder='leaves_beech', many=30, sat=.44, bright=(.30, .62), tint=(.96, 1., .56), size=.24))
    return s


PICTURES = (sheet_of, full, ivy, roots, taro, ribbons, fern_of, bamboo_spray, plume, _blade)


# ------------------------------------------------------------ bamboo
def fountain(seed, culms, tall, wide, boxes, sides=4, each=16, parts=7, low=.16):
    """a clump of the thick kind that grows by rivers: all its poles come out of one foot and bow outwards like water, so that they never cross. Gives poles and leaves"""
    g = np.random.default_rng(seed)
    V, NN, UV, C, T, k0 = [], [], [], [], [], 0
    k = Cards()
    for i in range(culms):
        a, r = i * 2.39996 + g.normal(0, .12), np.sqrt((i + .5) / culms)
        out = np.array([np.cos(a), 0, np.sin(a)])
        foot = out * r * wide
        h = tall * (1.04 - .26 * r) * g.uniform(.90, 1.06)
        bow = out * h * (.10 + .34 * r) * g.uniform(.85, 1.15)
        line = lambda t: foot + np.array([0, h, 0]) * (t - .20 * r * t ** 3.4)[..., None] + bow * (.22 * t + .78 * t ** 2.7)[..., None]
        t = np.linspace(0, 1, parts + 1)
        p = line(t)
        p[0, 1] = -.4
        fat = .062 * (h / 12) * (1 - .84 * t ** 1.4)
        ring = np.arange(sides) / sides * 2 * np.pi + i
        n = np.stack([np.cos(ring), 0 * ring, np.sin(ring)], 1)
        for j in range(parts + 1):
            V.append(p[j] + n * fat[j])
            NN.append(n)
            UV.append(np.stack([np.arange(sides) / sides * .25 + i * .25, np.full(sides, t[j] * h * .5 + i * .37)], 1))
            C.append(np.tile([(.34 + .30 * t[j]) + .30 * r, 0, 0, 1.], (sides, 1)))
        b = np.arange(parts * sides).reshape(parts, sides)
        e = np.roll(b, -1, 1)
        T += [np.stack([b, b + sides, e], -1).reshape(-1, 3) + k0, np.stack([e, b + sides, e + sides], -1).reshape(-1, 3) + k0]
        k0 += (parts + 1) * sides
        for j in range(each):
            q = low + (1 - low) * ((j + .5) / each) ** .72
            b_ = a + (j * 2.39996 + g.normal(0, .3)) * .5 if j % 3 else a
            way = unit(np.array([np.cos(b_), 0, np.sin(b_)]) + out * .5)
            s = (1.95 - .85 * q) * g.uniform(.8, 1.2) * (tall / 12) ** .5
            side = np.cross([0, 1, 0], way)
            down = unit(np.array([0, -1, 0]) + way * .24 + side * g.normal(0, .3)) * s
            c = line(np.array(q))
            open_ = np.clip(.22 + .48 * q + .34 * r + .1 * g.normal(), .2, 1)
            k.hang(c + way * s * .5 + [0, s * .12, 0], way * s * .5, down, boxes[g.integers(len(boxes))], face=unit(way * .6 + [0, .75, 0]), col=(open_ * .8, .9 * q, 0, 1), top=(open_, 1., 0, 1))
    return dict(v=np.concatenate(V), n=np.concatenate(NN), uv=np.concatenate(UV), c=np.concatenate(C), t=np.concatenate(T), leaves=k.got())


# ------------------------------------------------------------ the old fig
def fig(seed, tall, wide, boxes, hang, cards=26):
    """a fig as old as the way: a trunk of many strands grown together, arms that go far out nearly level, roots that hang down from them, and some that have reached the ground and stand like trunks"""
    g = np.random.default_rng(seed)
    sticks, heaps, drops = [], [], []
    for i in range(9):                                         # strands of the trunk
        a = 2 * np.pi * i / 9 + g.normal(0, .15)
        o = np.array([np.cos(a), 0, np.sin(a)])
        sticks.append((o * 1.35 + [0, -.4, 0], o * .62 + [0, tall * .30, 0], .46 * g.uniform(.8, 1.2), .40))
        sticks.append((o * g.uniform(2.6, 3.6) + [0, -.35, 0], o * .9 + [0, 1.3, 0], .16, .40))
    top = np.array([0, tall * .30, 0])
    for i in range(8):                                         # the arms
        a = 2 * np.pi * (i + .5 * g.random()) / 8
        o = np.array([np.cos(a), 0, np.sin(a)])
        r = wide * .5 * g.uniform(.66, .86)
        m = top + o * r * .45 + [0, tall * g.uniform(.13, .22), 0]
        e = top + o * r + [0, tall * g.uniform(.20, .32), 0]
        sticks += [(top - [0, .3, 0], m, .50, .32), (m, e, .32, .13)]
        for q in (.52, .86):
            c = m + (e - m) * (q - .45) / .55
            heaps.append((c + [0, .9, 0], wide * g.uniform(.125, .165)))
        if i % 3 == 1:                                         # a root that has become a trunk of its own
            f = m + (e - m) * .25
            sticks.append((f, f * [1.02, 0, 1.02] + [0, -.4, 0], .15, .24))
        for j in range(5):
            f = m + (e - m) * g.uniform(-.1, .9)
            drops.append((f - [0, .1, 0], g.uniform(1.6, 3.2)))
        b = m + np.array([0, tall * .30, 0]) + unit(np.cross(o, [0, 1, 0])) * g.normal(0, 1.2)
        sticks.append((m, b, .26, .10))
        heaps.append((b, wide * g.uniform(.135, .175)))
    for i in range(5):
        a = i * 2.4 + 1
        c = top + np.array([np.cos(a) * wide * .13, tall * g.uniform(.46, .58), np.sin(a) * wide * .13])
        sticks.append((top, c, .34, .10))
        heaps.append((c, wide * .165))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), .17)
        q = np.concatenate([p[..., :1], p[..., 1:2] * .16, p[..., 2:]], -1)
        return o + .085 * noise(q, .62, seed, 2, kind='lump')
    v, n, t = carve(f, (-wide * .46, -.5, -wide * .46), (wide * .46, tall * .92, wide * .46), .125, .03)
    under = step(tall * .30, tall * .12, v[:, 1])
    c = np.stack([.42 + .58 * np.clip(np.hypot(v[:, 0], v[:, 2]) / wide * 2.2, 0, 1) * under + .2 * under, step(.20, .75, n[:, 1] + .35 * noise(v, .8, seed, 2)) * .85, 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    c[:, 0] = np.clip(c[:, 0], .3, 1)
    k = Cards()
    mid = np.array([0, tall * .55, 0])
    for c0, r in heaps:
        for j in range(cards):
            y = 1 - 1.62 * (j + .5) / cards
            a = j * 2.39996 + g.random() * .5
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y, np.sin(a) * q])
            at = c0 + d * r * np.array([1.12, .62, 1.12]) * g.uniform(.72, 1.05)
            out = unit(d + (at - mid) / wide * 1.4)
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            w = unit(w + out * g.choice([-1, 1]) * g.uniform(.3, 1.3))      # none lies flat on the crown, or its rim is made of cards seen from their edge
            s = 1.75 * g.uniform(.75, 1.15) * .5
            deep = np.clip(np.linalg.norm((at - mid) / [wide * .5, tall * .42, wide * .5]), 0, 1)
            open_ = np.clip(.24 + .60 * deep ** 1.6 + .26 * d[1], .15, 1)
            k.add(at - w * s, e * s, w * s * 2, boxes[g.integers(len(boxes))], face=unit(out + [0, .35, 0]), col=(open_, .35, 0, 1))
    leaves = k.got()
    h = Cards()
    for at, long in drops:
        a = g.random() * np.pi
        h.hang(at, np.array([np.cos(a), 0, np.sin(a)]) * long * .32, (0, -long, 0), hang, face=(0, .3, .95), col=(.55, .35, 0, 1), top=(.75, .55, 0, 1))
    return dict(v=v, n=n, c=c, t=t, uv=np.stack([np.arctan2(v[:, 0], v[:, 2]) / np.pi * 2, v[:, 1] * .5], 1), leaves=leaves, hang=h.got())


def bush(seed, tall, wide, boxes, many=26, card=1.0):
    """a low round bush of leaves only"""
    g = np.random.default_rng(seed)
    k = Cards()
    for j in range(many):
        y = 1 - 1.15 * (j + .5) / many
        a = j * 2.39996 + g.random() * .5
        q = np.sqrt(max(1 - y * y, 0))
        d = np.array([np.cos(a) * q, y, np.sin(a) * q])
        at = d * [wide * .40, tall * .62, wide * .40] * g.uniform(.72, 1.05) + [0, tall * .26, 0]
        out = unit(d + [0, .2, 0])
        e = unit(np.cross(out, g.normal(0, 1, 3)))
        w = np.cross(out, e)
        s = card * g.uniform(.75, 1.15) * .5
        k.add(at - w * s, e * s, w * s * 2, boxes[g.integers(len(boxes))], face=unit(out + [0, .4, 0]), col=(np.clip(.32 + .55 * d[1] + .15 * g.normal(), .2, 1), .4, 0, 1))
    return k.got()


class Grows(Growth):
    """the same as on the rice terraces, with this land's own small pictures"""

    def __init__(self, land):
        self.land = land
        self.sheet = kept('towers sheet', sheet_of, *PICTURES)
        self.pic = self.sheet.done()
        land.picture('plants.png', self.pic, True)
        self.pics, self.sizes, self.names = [], [], []

    def tree(self, name, make, few=None, bigger=1.5, paint='bark', off=.10, plain=None, turn=.5):
        say = lambda m: m and (m[0].__name__,) + tuple(m[1:])
        pic, big = again(self.land, ('towers', name, say(make), few, bigger, paint, off, say(plain), turn), lambda land: self._tree(land, name, make[0](*make[1:]), few, bigger, paint, off, plain and plain[0](*plain[1:]), turn), Growth._tree, make[0], *PICTURES)
        self.pics.append(pic)
        self.sizes.append(big)
        self.names.append(name)

    def picture(self):
        """for far away: every tree alone, then three small woods of the round ones, then two of bamboo"""
        round_ = [p for p, n in zip(self.pics, self.names) if not n.startswith('bamboo')]
        poles = [p for p, n in zip(self.pics, self.names) if n.startswith('bamboo')]
        self.pics += [clump(round_, 1, 9, .56), clump(round_, 2, 12, .50), clump(round_, 3, 8, .62), clump(poles, 4, 6, .80)]
        while len(self.pics) < 8:
            self.pics.append(self.pics[-1])
        self.land.picture('trees.png', np.concatenate([np.concatenate(self.pics[:4], 1), np.concatenate(self.pics[4:8], 1)], 0), True)

    def curtain(self, name, box, wide, long, cards=2, paint='curtain'):
        """something that hangs from an edge, its upper end at 0"""
        k = Cards()
        for i in range(cards):
            q = [-1, 1][i % 2] * (cards > 1)                   # two meet at their ends like an open book: through each other they would be a cross for whoever looks up
            k.hang((q * wide * .42, .15, 0), np.array([np.cos(q * .42), 0, np.sin(q * .42)]) * wide * .46, (0, -long * [1., .8][i % 2], 0), box, face=(0, .45, .9), col=(.62, .8, 0, 1), top=(.9, .1, 0, 1))
        v, n, uv, c, t = k.got()
        self.land.shape(name, v, n, t, paint, c, uv, kind=True)


# ------------------------------------------------------------ stone
def boulders(land):
    """blocks that have fallen from the towers: grooved by the rain, moss on top"""
    for i, (w, h, seed) in enumerate(((1., .82, 5), (1.25, .60, 6), (.85, 1.05, 7))):
        g = np.random.default_rng(seed)
        cuts = unit(g.normal(0, 1, (9, 3)) * [1, .8, 1])
        far_ = g.uniform(.62, .95, 9)

        def f(p, w=w, h=h, seed=seed, cuts=cuts, far_=far_):
            q = p / [w, h, w]
            o = np.linalg.norm(q, axis=-1) - 1.
            for c, d in zip(cuts, far_):
                o = smax(o, q @ c - d, .10)
            o = o * min(w, h)
            o = o + .10 * noise(p, .9, seed, 3) + .05 * noise(p * [1, .3, 1], .30, seed + 1, 2, kind='lump')
            return o
        v, n, t = carve(f, (-1.6, -.5, -1.6), (1.6, 1.4, 1.6), .06, .006)
        o = nooks(f, v, n, .8, 4)
        moss = step(.55, .92, n[:, 1] + .40 * noise(v, .55, seed + 3, 3)) * .9
        c = np.stack([.35 + .65 * o * step(-.5, .3, v[:, 1] + .1), moss, 0 * o, 0 * o + 1], 1)
        for j, off in enumerate((.034, .10)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('rock%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)


def drips(land):
    """stone that hangs from the roof of the hollow way, drop by drop: thick and thin ones side by side, blunt at the end, never one lonely spike"""
    for i, seed in enumerate((3, 9)):
        g = np.random.default_rng(seed)
        them = [(g.normal(0, .42), g.normal(0, .32), g.uniform(.5, 1.5), g.uniform(.10, .24)) for _ in range(6 + i)]

        def f(p, them=them, seed=seed):
            y = -p[..., 1]
            o = np.full(y.shape, 9.)
            for x, z, long, r in them:
                t = np.clip(y / long, 0, 1)
                w = r * (1.25 - .85 * t ** .8) + .02 * np.sin(y * 9 + x * 9)
                d = np.hypot(p[..., 0] - x, p[..., 2] - z) - w
                d = smax(d, y - long, .06)
                o = smin(o, d, .10)
            roof = np.hypot(p[..., 0] / 1.1, p[..., 2] / .85) * .8 - .75 + (y + .25) * 1.2
            return smin(o, roof, .22) + .03 * noise(p * [1, .4, 1], .25, seed, 2)
        v, n, t = carve(f, (-1.3, -1.75, -1.1), (1.3, .35, 1.1), .06, .008)
        o = nooks(f, v, n, .5, 4)
        c = np.stack([.30 + .55 * o, 0 * o, 0 * o, 0 * o + 1], 1)
        for j, off in enumerate((.02, .08)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('drip%d_%d' % (i, j), v2, n2, t2, 'drip', c2, kind=True)


def _slab(p, c, r, soft):
    k = np.abs(p - np.asarray(c)) - (np.asarray(r) - soft)
    return np.linalg.norm(np.maximum(k, 0), axis=-1) + np.minimum(k.max(-1), 0) - soft


def steps(land, many=9, high=.21, deep=.62, wide=1.9):
    """worn slabs of limestone that go down into the river. Its top step lies at 0, it goes down towards +z"""
    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for i in range(many):
            w = wide * (1 + .10 * np.sin(i * 2.3))
            worn = .05 * np.exp(-(p[..., 0] / .8) ** 2)
            q = p + np.stack([np.full(p.shape[:-1], .12 * np.sin(i * 1.7)), worn, 0 * worn], -1)
            o = np.minimum(o, _slab(q, (0, -.30 - i * high, (i + .5) * deep), (w, .30, deep * .60), .05))
        return o + .035 * noise(p, .7, 61, 3) + .012 * noise(p, .18, 62, 2)
    v, n, t = carve(f, (-2.5, -many * high - .8, -.4), (2.5, .2, many * deep + .5), .07, .010)
    o = nooks(f, v, n, .5, 4)
    moss = step(.5, .95, .55 * step(.75, 1.5, np.abs(v[:, 0])) + .35 * noise(v, .6, 63, 3) + .25 * n[:, 1])
    c = np.stack([.45 + .55 * o, moss * .9, 0 * o, 0 * o + 1], 1)
    for j, off in enumerate((.012, .05)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('steps_%d' % j, v2, n2, t2, 'slab', c2, kind=True)


# ------------------------------------------------------------ things of bamboo
class Tubes:
    """round poles along lines"""

    def __init__(self):
        self.v, self.n, self.uv, self.c, self.t, self.k = [], [], [], [], [], 0

    def add(self, line, r, sides=6, tile=0, open_=1., ends=True, shift=0., long_=.5):
        p = np.asarray(line, float)
        r = np.broadcast_to(r, len(p))
        d = unit(np.gradient(p, axis=0))
        up = np.array([0, 1., 0]) if abs(d[0, 1]) < .9 else np.array([1., 0, 0])
        a = unit(np.cross(d, up))
        b = np.cross(a, d)
        ring = np.arange(sides + 1) / sides * 2 * np.pi
        n = np.cos(ring)[None, :, None] * a[:, None] + np.sin(ring)[None, :, None] * b[:, None]
        s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
        v = p[:, None] + n * r[:, None, None]
        uv = np.stack(np.broadcast_arrays((np.arange(sides + 1) / sides * .24 + tile * .25 + .005)[None], s[:, None] * long_ + shift), -1) * .5      # rock.gdshader lays on UV * 2
        self.v.append(v.reshape(-1, 3))
        self.n.append(n.reshape(-1, 3))
        self.uv.append(uv.reshape(-1, 2))
        self.c.append(np.tile([open_, 0, 0, 1.], (v.size // 3, 1)) * np.stack([.62 + .38 * (n[..., 1].ravel() * .5 + .5)] + [np.ones(v.size // 3)] * 3, 1))
        i = (np.arange(len(p) - 1)[:, None] * (sides + 1) + np.arange(sides)).ravel()
        self.t.append(np.concatenate([np.stack([i, i + sides + 1, i + 1], 1), np.stack([i + 1, i + sides + 1, i + sides + 2], 1)]) + self.k)
        self.k += v.size // 3
        if ends:
            for e, f in ((0, -1), (-1, 1)):
                m = self.k
                w = p[e] + np.cos(ring[:-1])[:, None] * a[e] * r[e] + np.sin(ring[:-1])[:, None] * b[e] * r[e]
                self.v.append(w)
                self.n.append(np.tile(d[e] * f, (sides, 1)))
                self.uv.append(np.full((sides, 2), (.01, .06)))
                self.c.append(np.tile([.45 * open_, 0, 0, 1.], (sides, 1)))
                q = np.array([[0, j, j + 1] for j in range(1, sides - 1)])
                self.t.append((q if f < 0 else q[:, ::-1]) + m)
                self.k += sides
        return self

    def got(self):
        v, n, uv, c, t = (np.concatenate(x) for x in (self.v, self.n, self.uv, self.c, self.t))
        w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
        bad = (w * n[t].mean(1)).sum(1) < 0
        t[bad] = t[bad][:, ::-1]
        return v, n, uv, c, t

    def shape(self, land, name, paint, kind=True, off=None):
        v, n, uv, c, t = self.got()
        land.shape(name, v, n, t, paint, c, uv, kind=kind)


def raft(land):
    """nine thick poles side by side, the bow bent up over a fire long ago; bindings of split cane lie flat on them. It floats at 0 and looks to +z"""
    for j, (sides, parts) in enumerate(((6, 10), (4, 4))):
        g = np.random.default_rng(4)
        a = Tubes()
        for i in range(9):
            x = (i - 4) * .155
            z = np.linspace(-3.7 + g.uniform(0, .12), 4.05 - .10 * abs(i - 4) + g.uniform(-.05, .05), parts)
            y = .02 + .62 * np.clip((z - 1.8) / 2.2, 0, 1) ** 2.2 + .05 * np.clip((-z - 3.) / .7, 0, 1)
            a.add(np.stack([np.full(parts, x) * (1 - .10 * np.clip((z - 1.8) / 2.2, 0, 1)), y, z], 1), .076 * (1 - .25 * np.clip((z - 1) / 3, 0, 1)), sides, tile=i % 4, shift=i * .13)
        for z in (-2.9, -.6, 1.7):                             # bindings
            w = np.linspace(-.72, .72, 3)
            a.add(np.stack([w, np.full(3, .105), np.full(3, z)], 1), .024, 3, tile=3, open_=.7, ends=False)
        if j == 0:
            a.add([(-.30, .14, -2.6), (-.26, .15, 0), (-.20, .16, 3.0)], .022, 4, tile=1)      # the pole one pushes it with
        a.shape(land, 'raft_%d' % j, 'cane')


def bridge(land, long, gap=2.55, wide=3.3, top=.52):
    """rafts across the river, side by side, and over them a floor of poles laid close: broad enough for the cart. In its own places: along +z from 0 to long, the floor's top at `top`.
    The poles of the floor lie across the way, and both edges end in one long pole, so that nothing here crosses anything"""
    g = np.random.default_rng(12)
    many = int(round(long / gap))
    out = [Tubes(), Tubes()]
    for i in range(many):
        z = (i + .5) * long / many
        for k, x0 in enumerate((-1.02, -.68, -.34, 0, .34, .68, 1.02)):
            for j, (sides, parts) in enumerate(((5, 4), (3, 2))):
                if j and k % 2:
                    continue
                x = np.linspace(-3.9 + g.uniform(0, .2), 3.7 + g.uniform(0, .3), parts)
                y = .06 + .30 * np.clip((x - 2.4) / 1.5, 0, 1) ** 2 + .22 * np.clip((-x - 2.6) / 1.3, 0, 1) ** 2
                out[j].add(np.stack([x, y, np.full(parts, z + x0 * (1.0 if j == 0 else 1.0))], 1), .15 if j == 0 else .30, sides, tile=(i + k) % 4, open_=.62, shift=i * .21 + k * .1)
    # the floor: one sheet with the poles painted on it and bowed a little from raft to raft
    n = many * 4 + 1
    z = np.linspace(-1.2, long + 1.2, n)
    x = np.array([-wide / 2, -wide / 4, 0, wide / 4, wide / 2])
    sag = .030 * np.cos(z / long * many * 2 * np.pi) + .02 * noise(np.stack([z, 0 * z], 1), 3.1, 7, 2)
    v = np.stack(np.broadcast_arrays(x[None], (top + sag)[:, None], z[:, None]), -1).reshape(-1, 3)
    uv = np.stack(np.broadcast_arrays(z[:, None] * .5, (x[None] + 1.) * .5), -1).reshape(-1, 2) * .5
    i = (np.arange(n - 1)[:, None] * 5 + np.arange(4)).ravel()
    t = np.concatenate([np.stack([i, i + 5, i + 1], 1), np.stack([i + 1, i + 5, i + 6], 1)])
    nn = np.zeros((len(v), 3))
    nn[:, 1] = 1
    c = np.tile([.95, 0, 0, 1.], (len(v), 1))
    edge = Tubes()
    for s in (-1, 1):
        edge.add(np.stack([np.full(n, s * wide / 2), top + sag + .05, z], 1), .075, 6, tile=1, ends=True)
        edge.add(np.stack([np.full(n, s * (wide / 2 - .06)), top + sag - .10, z], 1), .07, 4, tile=3, open_=.5, ends=False)
    return out, (v, nn, uv, c, t), edge


def lantern(land):
    """a lamp of woven cane on a pole of bamboo that its own weight has bent. The lamp hangs at (0, 1.93, .62)"""
    a = Tubes()
    t = np.linspace(0, 1, 9)
    line = np.stack([0 * t, -.4 + 3.05 * np.sin(t * 1.42) / np.sin(1.42) - .16 * np.clip((t - .7) / .3, 0, 1) ** 2, .74 * t ** 2.6], 1)
    a.add(line, .034 * (1 - .62 * t), 5, tile=1)
    tip = line[-1]
    a.add([tip, tip - [0, .24, .02], tip - [0, .46, .03]], .008, 3, tile=3, ends=False)
    a.shape(land, 'lampole', 'cane')
    basket(land, 'lamp', tip - [0, .46, .03])
    basket(land, 'lampion', np.zeros(3))                       # the same lamp alone, for a rope or a roof
    return tip - [0, .68, .03]


def basket(land, name, top):
    """round, flat above and below, woven so loosely that light falls through it"""
    y = np.array([0, -.03, -.10, -.22, -.34, -.41, -.43])
    r = np.array([.05, .105, .165, .190, .160, .105, .05])
    ring = np.linspace(0, 2 * np.pi, 9)
    v = np.stack([np.outer(r, np.cos(ring)), np.repeat(y[:, None], 9, 1), np.outer(r, np.sin(ring))], -1)
    n = unit(np.stack([np.repeat(np.cos(ring)[None], 7, 0), np.repeat(np.linspace(.8, -.8, 7)[:, None], 9, 1), np.repeat(np.sin(ring)[None], 7, 0)], -1))
    uv = np.stack(np.broadcast_arrays(ring[None] / (2 * np.pi) * 1.5, y[:, None] * 1.9), -1)
    i = (np.arange(6)[:, None] * 9 + np.arange(8)).ravel()
    t = np.concatenate([np.stack([i, i + 1, i + 9], 1), np.stack([i + 1, i + 10, i + 9], 1)])
    v = v.reshape(-1, 3) + top
    n = n.reshape(-1, 3)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    bad = (w * n[t].mean(1)).sum(1) < 0
    t[bad] = t[bad][:, ::-1]
    c = np.ones((len(v), 4))
    c[:, 1] = 1 - np.abs(y.repeat(9) + .215) / .215 * .5
    land.shape(name, v, n, t, 'lamp', c, uv.reshape(-1, 2), kind=True)


def basketry(land):
    """a carrying basket and a coil of rope for the landing: things somebody has put down there"""
    ring = np.linspace(0, 2 * np.pi, 11)
    y = np.array([0, .06, .20, .34, .38, .34, .10])
    r = np.array([.17, .20, .235, .255, .262, .235, .19])
    v = np.stack([np.outer(r, np.cos(ring)), np.repeat(y[:, None], 11, 1), np.outer(r, np.sin(ring))], -1).reshape(-1, 3)
    i = (np.arange(6)[:, None] * 11 + np.arange(10)).ravel()
    t = np.concatenate([np.stack([i, i + 11, i + 1], 1), np.stack([i + 1, i + 11, i + 12], 1)])
    o = np.where(np.arange(7) < 5, 1., -1.).repeat(11)[:, None]
    n = unit(np.stack([np.cos(np.tile(ring, 7)), .1 * np.ones(77), np.sin(np.tile(ring, 7))], 1) * o)
    c = np.ones((77, 4))
    c[:, 0] = np.array([.6, .8, 1, 1, 1, .7, .3]).repeat(11)
    c[:, 1:3] = 0
    land.shape('pannier', v, n, t, 'woven', c, np.stack([np.tile(ring, 7) / np.pi, y.repeat(11) * 2], 1), kind=True)

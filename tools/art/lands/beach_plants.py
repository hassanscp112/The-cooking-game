"""What grows on a warm coast: coconut palms that lean over the water, mangroves on their arching roots, sea almonds, screw pines, creepers and grass on the sand,
weed and corals under the water. All pictures stand in one sheet; every plant is wood (tubes) and cards with drawn or scanned leaves on them."""
import os

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from landkit import noise, step, unit
from plants import Cards, fewer_cards

K = 3                                                          # drawn so many times finer
PALM = np.array([(104, 116, 58), (86, 102, 50), (122, 130, 66), (72, 90, 46), (136, 138, 72)], float)
DEAD = np.array([(146, 112, 76), (122, 92, 62), (166, 134, 94), (102, 76, 54)], float)
MANGROVE = np.array([(66, 88, 40), (52, 74, 34), (82, 104, 46), (94, 112, 50), (44, 64, 32)], float)
ALMOND = np.array([(84, 104, 44), (68, 88, 38), (104, 120, 52), (118, 128, 58)], float)
CREEP = np.array([(88, 110, 50), (72, 94, 44), (108, 126, 60), (122, 132, 68)], float)
STRAW = np.array([(150, 140, 88), (128, 122, 72), (112, 118, 62), (166, 152, 100)], float)
rot2 = lambda v, a: np.array([v[0] * np.cos(a) - v[1] * np.sin(a), v[0] * np.sin(a) + v[1] * np.cos(a)])


def ink(c):
    return tuple(int(v) for v in np.clip(c, 0, 255)) + (255,)


class Atlas:
    """pictures of any size side by side in one sheet"""

    def __init__(self, wide=1024, tall=1024, seed=3):
        self.a = np.zeros((tall, wide, 4), np.uint8)
        self.g = np.random.default_rng(seed)
        self.at = {}

    def _put(self, name, x, y, c, hard):
        h, w = hard.shape
        if hard.any():                                         # colour goes on under the holes, so that no small copy gets a dark rim
            k = ndimage.distance_transform_edt(~hard, return_distances=False, return_indices=True)
            c = c[k[0], k[1]]
        self.a[y:y + h, x:x + w] = np.clip(np.dstack([c, hard * 255]), 0, 255)
        self.at[name] = (x, y, w, h)

    def add(self, name, x, y, w, h, draw, grain=.08, least=84):
        im = Image.new('RGBA', (w * K, h * K))
        draw(ImageDraw.Draw(im), w * K, h * K, self.g)
        a = np.asarray(im, float)
        q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(h, K, w, K, 4).mean((1, 3))
        hard = q[..., 3] > least
        c = np.where(hard[..., None], q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0)
        c *= 1 + grain * self.g.standard_normal((h, w))[..., None]
        self._put(name, x, y, c, hard)

    def paste(self, name, x, y, rgba):
        self._put(name, x, y, rgba[..., :3].astype(float), rgba[..., 3] > 100)

    def box(self, name):
        """its corners as UV: left, top, right, bottom"""
        x, y, w, h = self.at[name]
        n, m = self.a.shape[1], self.a.shape[0]
        return (x + .5) / n, (y + .5) / m, (x + w - .5) / n, (y + h - .5) / m


# ------------------------------------------------------------ drawn leaves
def blade(d, p, v, long, wide, c, droop=0., light=1., m=8, blunt=2.2, rib=None):
    """a leaf that starts narrow, is widest in its first half and may bend over"""
    pts = [np.array(p, float)]
    v = np.asarray(v, float) / np.linalg.norm(v)
    for i in range(m):
        pts.append(pts[-1] + v * long / m)
        v = v + [0, droop * (.4 + i / m)]
        v /= np.linalg.norm(v)
    pts = np.array(pts)
    t = np.gradient(pts, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    o = np.stack([-t[:, 1], t[:, 0]], 1)
    f = np.linspace(0, 1, m + 1)
    w = wide * .5 * np.minimum(1, f * 3.4 + .16) * (1 - f ** blunt) ** .8
    a, b = pts + o * w[:, None], pts - o * w[:, None]
    d.polygon([tuple(q) for q in np.concatenate([a, pts[::-1]])], fill=ink(c * light * .86))
    d.polygon([tuple(q) for q in np.concatenate([b, pts[::-1]])], fill=ink(c * light * 1.10))
    if rib is not None:
        d.line([tuple(q) for q in pts[:-1]], fill=ink(rib * light), width=max(1, int(K * .9)))
    return pts[-1]


def frond(tones, torn=0., tip=.10, dense=30, ribc=(150, 142, 86)):
    """half a coconut leaf on each side of its rib, which runs up the middle from the lower edge; the leaflets hang apart at their ends"""
    def draw(d, w, h, g):
        for k in range(dense):
            f = (k + .5) / dense
            y = h * (1 - .985 * f)
            if f < .045:
                continue
            long = w * .56 * (np.sin(np.pi * min(f * .80 + .17, 1.)) ** .55) * (1.0 if f < .9 else 1.0 - (f - .9) * 5.5)
            for s in (-1, 1):
                if g.random() < torn:
                    continue
                a = np.radians(12 + 40 * f + g.normal(0, 3.5))      # near the stalk they stand straight out, at the tip they point forward
                q = np.array([s * np.cos(a), -np.sin(a)])
                t = tones[g.integers(len(tones))] * g.uniform(.84, 1.12)
                broken = g.random() < .07 + torn * .5
                blade(d, (w / 2, y), q, long * g.uniform(.86, 1.02) * (g.uniform(.4, .7) if broken else 1), h / dense * .74, t, .035, 1., 6, 1.7)
        d.polygon([(w * .5 - K * 3.2, h), (w * .5 + K * 3.2, h), (w * .5 + K * .8, h * tip * .3), (w * .5 - K * .8, h * tip * .3)], fill=ink(np.array(ribc, float)))
        d.line([(w * .5 - K * 1.4, h), (w * .5, h * tip)], fill=ink(np.array(ribc, float) * 1.18), width=K)
    return draw


def rosettes(tones, many, leaves, long, wide, yellow=None, twig=(96, 74, 54), lit=(.55, 1.08), spread=.36, blunt=2.6, much_yellow=.05, open_=2.9):
    """the outside of a crown: stiff shiny leaves in bunches at the ends of the twigs, the ones behind darker. open_: how far a bunch opens to each side (radians): never quite round, or it is a star"""
    def draw(d, w, h, g):
        for i in range(many):
            f = i / max(many - 1, 1)
            r = spread * (g.random() ** .55) * (1 - .18 * f)
            a0 = g.random() * 2 * np.pi
            m = np.array([w * (.5 + np.cos(a0) * r), h * (.5 + np.sin(a0) * r * .94)])
            light = lit[0] + (lit[1] - lit[0]) * f
            d.line([(w * .5, h * .6), tuple(m)], fill=ink(np.array(twig, float) * light), width=int(K * 1.4))
            n = int(leaves * g.uniform(.8, 1.2))
            b = np.arctan2(np.sin(a0) - .9, np.cos(a0)) + g.normal(0, .35)      # they point outward and up
            old = yellow is not None and g.random() < .30
            order = np.argsort(-np.abs(np.arange(n) - (n - 1) / 2) + g.normal(0, .8, n))      # those in the middle lie on top
            for j in order:
                a = b + open_ * (2 * j / (n - 1) - 1) + g.normal(0, .13)
                v = np.array([np.cos(a), np.sin(a) * .82 - .16])
                c = tones[g.integers(len(tones))] * g.uniform(.86, 1.12)
                if old and g.random() < much_yellow * 6:
                    c = np.array(yellow, float) * g.uniform(.85, 1.1)
                blade(d, m, v, w * long * g.uniform(.78, 1.1), w * wide * g.uniform(.85, 1.1), c, .02, light * (.86 + .16 * (v[1] < 0)), 7, blunt, c * 1.25)
    return draw


def creeper(flowers=6, many=60):
    """beach creeper from above: runners with thick round leaves, notched at the end, and a few wide mauve funnels"""
    def draw(d, w, h, g):
        ends = []
        for i in range(9):
            a = 2 * np.pi * i / 9 + g.normal(0, .25)
            p = np.array([w * .5, h * .5]) + g.normal(0, w * .03, 2)
            v = np.array([np.cos(a), np.sin(a)])
            for k in range(int(g.uniform(8, 15))):
                q = p + v * w * .034
                if min(q) < w * .05 or max(q) > w * .95:
                    break
                d.line([tuple(p), tuple(q)], fill=ink(np.array([126, 92, 66.])), width=int(K * 1.6))
                ends.append((q.copy(), v.copy(), k))
                p = q
                v = rot2(v, g.normal(0, .22))
        g.shuffle(ends)
        for j, (q, v, k) in enumerate(ends):
            f = j / len(ends)
            s = g.choice([-1, 1])
            a = rot2(v, s * g.uniform(.7, 1.6))
            m = q + a * w * .034
            r = w * g.uniform(.024, .036)
            c = CREEP[g.integers(4)] * g.uniform(.84, 1.10) * (.70 + .36 * f)
            o = np.array([-a[1], a[0]])
            for e in (-1, 1):                                  # two halves that part at the end
                e_ = m + o * r * .46 * e + a * r * .15
                d.ellipse([e_[0] - r * .78, e_[1] - r * .78, e_[0] + r * .78, e_[1] + r * .78], fill=ink(c * (.90 if e < 0 else 1.08)))
            d.line([tuple(q), tuple(m + a * r * .5)], fill=ink(c * 1.28), width=K)
        for j in range(flowers):
            q, v, _ = ends[g.integers(len(ends))]
            m = q + g.normal(0, w * .02, 2)
            r = w * g.uniform(.024, .032)
            c = np.array([150, 104, 146.]) * g.uniform(.9, 1.1)
            d.ellipse([m[0] - r, m[1] - r * .86, m[0] + r, m[1] + r * .86], fill=ink(c * .92))
            d.ellipse([m[0] - r * .78, m[1] - r * .66, m[0] + r * .78, m[1] + r * .66], fill=ink(c * 1.14))
            d.ellipse([m[0] - r * .34, m[1] - r * .28, m[0] + r * .34, m[1] + r * .28], fill=ink(c * .55))
    return draw


def tuft(tones, blades=40, bend=.5, tall=.95, wide=2.4, foot=.06, droop=(0., .10)):
    def draw(d, w, h, g):
        for i in range(blades):
            x = w * (.5 + g.normal(0, foot))
            blade(d, (x, h - 1), (g.normal(0, bend), -1), h * g.uniform(.45, 1.) * tall, K * wide, tones[g.integers(len(tones))], g.uniform(*droop), .48 + .60 * i / blades, 9, 2.)
    return draw


def swords(tones, many=34):
    """the head of a screw pine: long stiff leaves in a spiral, broken over at their ends"""
    def draw(d, w, h, g):
        for i in range(many):
            f = i / many
            a = -np.pi / 2 + ((i * .618) % 1 - .5) * 2.0 * np.pi * (.92 - .30 * f)
            v = np.array([np.cos(a), np.sin(a)])
            c = tones[g.integers(len(tones))] * g.uniform(.86, 1.1)
            blade(d, (w * .5, h * .56), v, w * g.uniform(.40, .52), w * .038, c, .05, .50 + .60 * f, 9, 3., c * 1.22)
    return draw


def bigleaf(tones, many=7):
    """undergrowth at the wood's edge: a handful of broad leaves on long stalks"""
    def draw(d, w, h, g):
        for i in range(many):
            a = (i / (many - 1) - .5) * 1.36 + g.normal(0, .06)
            v = np.array([np.sin(a), -np.cos(a)])
            p = np.array([w * .5, h - 1.])
            e = p + v * h * g.uniform(.20, .40)
            d.line([tuple(p), tuple(e)], fill=ink(np.array([92, 104, 56.])), width=int(K * 2.2))
            c = tones[g.integers(len(tones))] * g.uniform(.86, 1.1)
            tip = blade(d, e, v + [0, -.1], h * g.uniform(.38, .50), w * .17, c, .03, .62 + .44 * (i % 3) / 2, 10, 2.2, c * 1.3)
            for k in range(9):                                 # its side ribs
                f = .12 + .075 * k
                q = e + (tip - e) * f
                o = np.array([-(tip - e)[1], (tip - e)[0]])
                o = o / np.linalg.norm(o)
                for s in (-1, 1):
                    r = q + o * s * w * .066 * np.sin(np.pi * min(f * 1.1 + .1, 1)) + (tip - e) * .07
                    d.line([tuple(q), tuple(r)], fill=ink(c * .78), width=K)
    return draw


def weed(d, w, h, g):
    """what the sea has left in a line on the sand: brown and wine-red weed, bits of leaf"""
    for i in range(210):
        x = w * g.uniform(.03, .97)
        y = h * (.5 + g.normal(0, .15) + .10 * np.sin(x / w * 9))
        c = [np.array([88, 62, 42.]), np.array([110, 84, 52.]), np.array([70, 50, 40.]), np.array([124, 78, 64.]), np.array([98, 96, 54.])][g.integers(5)] * g.uniform(.8, 1.15)
        a = g.normal(0, .55) + (np.pi if g.random() < .5 else 0)
        blade(d, (x, y), (np.cos(a), np.sin(a)), w * g.uniform(.03, .10), K * g.uniform(1.6, 3.4), c, g.normal(0, .12), 1., 7, 2.)


def nuts(d, w, h, g):
    """coconuts in the crown's middle, hanging from one stalk"""
    d.line([(w * .5, 0), (w * .5, h * .42)], fill=ink(np.array([134, 124, 70.])), width=K * 4)
    for i in range(11):
        f = i / 10
        m = np.array([w * (.5 + g.normal(0, .15)), h * (.30 + .46 * f + g.normal(0, .03))])
        r = w * g.uniform(.10, .125)
        c = [np.array([112, 118, 56.]), np.array([134, 122, 60.]), np.array([146, 108, 58.]), np.array([96, 106, 52.])][g.integers(4)]
        d.ellipse([m[0] - r * .92, m[1] - r * 1.12, m[0] + r * .92, m[1] + r * 1.12], fill=ink(c * .62))
        d.ellipse([m[0] - r * .84, m[1] - r * 1.04, m[0] + r * .74, m[1] + r * .86], fill=ink(c))
        d.ellipse([m[0] - r * .62, m[1] - r * .84, m[0] + r * .16, m[1] + r * .10], fill=ink(c * 1.22))


def hanging_roots(d, w, h, g):
    """thin roots on their way down from the boughs of a mangrove, all bent by the same wind: no two of them meet"""
    m = 12
    sway = np.cumsum(g.normal(0, .010, m + 1)) * w
    for i in range(7):
        x = w * (.12 + .125 * i + g.uniform(-.02, .02))
        long = h * g.uniform(.45, .96)
        c = np.array([112, 78, 58.]) * g.uniform(.75, 1.1)
        for k in range(m):
            p, q = (x + sway[k], long * k / m), (x + sway[k + 1], long * (k + 1) / m)
            d.line([p, q], fill=ink(c * (1.05 - .25 * k / m)), width=int(K * (3.4 - 1.2 * k / m)))


def staghorn(tones):
    """a thicket of branching coral from the side"""
    def draw(d, w, h, g):
        def go(p, v, long, r, light):
            m = max(int(long / (w * .03)), 1)
            for k in range(m):
                q = p + v * w * .03
                if q[1] < h * .03 or min(q[0], w - q[0]) < w * .03:
                    break
                d.line([tuple(p), tuple(q)], fill=ink(tones[g.integers(len(tones))] * light), width=int(max(r * (1 - .3 * k / m), K)))
                p = q
                v = v + [g.normal(0, .05), -.03]
                v /= np.linalg.norm(v)
                if k > 3 and g.random() < .16 and r > K * 3.0:
                    go(p, rot2(v, g.choice([-1, 1]) * g.uniform(.45, .8)), long * .55, r * .78, light)
            e = r * .55
            d.ellipse([p[0] - e, p[1] - e, p[0] + e, p[1] + e], fill=ink(np.array([204, 190, 160.]) * light))
        for i in range(11):
            f = i / 10
            a = (((i * .618) % 1) - .5) * 2.0
            go(np.array([w * (.5 + .22 * np.sin(a)), h - 1.]), np.array([np.sin(a), -np.cos(a)]), h * (.80 - .34 * abs(np.sin(a))) * g.uniform(.8, 1.0), K * 5.0, .55 + .5 * f)
    return draw


def fringe(tones, many=90, low=(.45, .98), wide=1.8):
    """hangs from the upper edge: the frayed end of a roof of palm leaves"""
    def draw(d, w, h, g):
        for i in range(many):
            x = w * (.02 + .96 * ((i * .618) % 1))
            blade(d, (x, 0), (g.normal(0, .12), 1), h * g.uniform(*low), K * wide * 1.6, tones[g.integers(len(tones))], 0., .55 + .5 * i / many, 6, 1.8)
    return draw


def sheet(scans, more):
    """scans: folder of the first scans, more: that of the rainforest's (both CC0)"""
    from plants import leaf_clump
    s = Atlas()
    s.add('frond', 0, 0, 160, 512, frond(PALM))
    s.add('frond_dead', 160, 0, 160, 512, frond(DEAD, .22, ribc=(150, 118, 82)))
    s.add('frond_torn', 320, 0, 160, 512, frond(np.concatenate([PALM * [1.06, 1., .92], DEAD[:1]]), .16))
    s.add('mangrove', 480, 0, 256, 256, rosettes(MANGROVE, 40, 9, .125, .042, (150, 138, 62), (104, 78, 60), open_=1.75))
    s.add('mangrove2', 736, 0, 256, 256, rosettes(MANGROVE * 1.10, 34, 9, .130, .044, (156, 142, 66), (104, 78, 60), (.60, 1.12), open_=1.6))
    s.add('almond', 480, 256, 256, 256, rosettes(ALMOND, 26, 7, .135, .074, (156, 84, 44), (116, 92, 70), (.56, 1.06), .40, 3.6, open_=1.25))
    s.add('scrub', 736, 256, 256, 256, rosettes(ALMOND * [1.08, 1.06, 1.05], 26, 9, .150, .044, (170, 158, 82), (128, 112, 84), (.58, 1.10), .37, 3.4, open_=1.5))
    s.add('creeper', 0, 512, 256, 256, creeper())
    s.add('creeper2', 256, 512, 256, 256, creeper(2, 44))
    s.add('grass', 512, 512, 128, 128, tuft(np.concatenate([STRAW, STRAW * 1.08, CREEP[:1]]), 27, .42, .97, 3.5, .07, (.02, .20)))
    s.add('grass2', 640, 512, 128, 128, tuft(np.concatenate([CREEP * [1.10, 1.05, .95], STRAW]), 25, .36, .97, 3.7, .07, (.02, .18)))
    s.add('seagrass', 768, 512, 128, 128, tuft(np.array([(70, 92, 52), (58, 78, 46), (84, 100, 56), (96, 98, 60)], float), 24, .20, .95, 5.5, .17, (0., .08)))
    s.add('sprout', 896, 512, 128, 128, tuft(PALM * 1.06, 7, .50, .95, 9., .02, (.02, .09)))
    s.add('swords', 512, 640, 256, 256, swords(np.array([(104, 116, 62), (88, 100, 54), (122, 128, 72), (134, 134, 82)], float)))
    s.add('bigleaf', 768, 640, 256, 256, bigleaf(np.array([(74, 100, 44), (60, 86, 38), (92, 114, 52)], float)))
    s.add('wrack', 0, 768, 256, 128, weed)
    s.add('coral', 256, 768, 128, 128, staghorn(np.array([(150, 118, 78), (136, 106, 74), (164, 132, 88)], float)))
    s.add('coral2', 384, 768, 128, 128, staghorn(np.array([(116, 104, 128), (132, 116, 140), (104, 94, 116)], float)))
    s.add('nuts', 0, 896, 128, 128, nuts)
    s.add('hanging', 128, 896, 128, 128, hanging_roots)
    s.add('fringe', 256, 896, 256, 128, fringe(DEAD * [1.0, .98, .95], 110))
    here = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'beach_leaves.png')
    if not os.path.exists(here):                               # leaves cut out of scans: takes minutes, so the result is kept in git
        cut = [leaf_clump(more, 'LeafSet023', 1, many=44, sat=.60, bright=(.30, .70), tint=(.84, 1., .58), size=.24), leaf_clump(more, 'LeafSet018', 2, many=40, sat=.60, bright=(.28, .66), tint=(.88, 1.02, .60), size=.26),
               leaf_clump(more, 'LeafSet022', 3, many=44, sat=.60, bright=(.32, .74), tint=(.86, 1., .56), size=.28)]
        Image.fromarray(np.concatenate(cut, 1)).save(here)
    cut = np.asarray(Image.open(here).convert('RGBA'))
    for i in range(3):
        s.paste('wood%d' % i, 512 + i * 128, 896, cut[:, i * 128:(i + 1) * 128])
    return s


# ------------------------------------------------------------ wood
def tube(points, r, sides=6, tile=1.3, round_=1, seed=None, rough=0.):
    """a bough along points, r: how thick at each. UV: round it, and metres along it / tile"""
    p = np.asarray(points, float)
    n = len(p)
    r = np.broadcast_to(np.asarray(r, float), n)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
    d = unit(np.gradient(p, axis=0))
    a = unit(np.cross(d[0], [.3, .1, .95]))
    v, m, uv = [], [], []
    th = np.linspace(0, 2 * np.pi, sides + 1)
    for i in range(n):
        a = unit(a - d[i] * (a @ d[i]))
        b = np.cross(d[i], a)
        o = np.cos(th)[:, None] * a + np.sin(th)[:, None] * b
        k = 1. if seed is None else 1 + rough * noise(np.stack([np.cos(th), np.sin(th), np.full(sides + 1, s[i] / max(r.max(), .01) * .35)], 1), 1., seed, 2)[:, None]
        v.append(p[i] + o * r[i] * k)
        m.append(o)
        uv.append(np.stack([th / (2 * np.pi) * round_, np.full(sides + 1, s[i] / tile)], 1))
    k = sides + 1
    q = (np.arange(n - 1)[:, None] * k + np.arange(sides)[None]).ravel()
    t = np.concatenate([np.stack([q, q + k, q + 1], 1), np.stack([q + 1, q + k, q + k + 1], 1)])
    v, m, uv = np.concatenate(v), np.concatenate(m), np.concatenate(uv)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * m[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, m, uv, t


def joined(them):
    k, out = 0, [[], [], [], []]
    for v, n, uv, t in them:
        for o, x in zip(out, (v, n, uv, np.asarray(t) + k)):
            o.append(x)
        k += len(v)
    return tuple(np.concatenate(x) for x in out)


def bent(p, k):
    """the same line with k points"""
    p = np.asarray(p, float)
    f = np.linspace(0, len(p) - 1, k)
    return np.stack([np.interp(f, np.arange(len(p)), p[:, i]) for i in range(p.shape[1])], 1)


# ------------------------------------------------------------ the plants. Each gives (wood fine, leaves fine, wood plain, leaves plain)
def coconut(s, seed, tall, lean, rise=.5, fronds=31, long=4.6):
    """lean: how far its head is from over its foot (metres, along +x). It leaves the ground aslant and then turns up to the light, as they do beside the water"""
    g = np.random.default_rng(seed)
    h = np.linspace(0, 1, 15)
    side = g.normal(0, .04) * tall
    x = lean * (1 - (1 - h) ** (1 + rise * 1.6)) if lean > tall * .25 else lean * h ** 1.4
    pts = np.stack([x, h * tall, side * np.sin(h * np.pi)], 1) - [0, .35, 0]
    s_ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    r = (.135 + .055 * (1 - h) + .17 * np.exp(-s_ / .55) + .03 * np.exp(-(s_[-1] - s_) / .5)) * g.uniform(.95, 1.06)
    trunk = tube(pts, r, 9, 1.1)
    up = unit(pts[-1] - pts[-3])
    top = pts[-1] + up * .1
    e1 = unit(np.cross(up, [0, 0, 1.]))
    e2 = np.cross(e1, up)
    leaves, plain = Cards(), Cards()

    def leaf(at, a, high, long, box, bend, col, into, parts=5, broad=.86, hang=(.45, 1.05), twist=0.):
        """high: how steeply it leaves (radians), hang: how far the leaflets hang down from the rib, at the stalk and at the tip"""
        o = e1 * np.cos(a) + e2 * np.sin(a)
        u0, v0, u1, v1 = box
        um = (u0 + u1) / 2
        e, p, row = high, at.copy(), []
        for k in range(parts + 1):
            f = k / parts
            d = o * np.cos(e) + up * np.sin(e)
            d = unit(d - np.array([0, .10 * f, 0]))
            w = unit(np.cross(d, [0, 1., 0]) if abs(d[1]) < .985 else np.cross(d, o))
            n = np.cross(w, d)
            n = n if n[1] > 0 else -n
            w = w * np.cos(twist * f) + n * np.sin(twist * f)
            n = np.cross(w, d)
            n = n if n[1] > 0 else -n
            row.append((p.copy(), w, n, f))
            p = p + d * long / parts
            e -= bend / parts * (.35 + 1.3 * f)
        for (p0, w0, n0, f0), (p1, w1, n1, f1) in zip(row[:-1], row[1:]):
            for s2 in (-1, 1):
                q = []
                for p_, w_, n_, f_ in ((p0, w0, n0, f0), (p1, w1, n1, f1)):
                    k = hang[0] + (hang[1] - hang[0]) * f_ + .08 * s2 * np.sin(a * 7)
                    q.append(p_ + (w_ * s2 * np.cos(k) - n_ * np.sin(k)) * broad)
                k = sum(map(len, into.v))
                ue = u1 if s2 > 0 else u0
                y0, y1 = v1 + (v0 - v1) * f0, v1 + (v0 - v1) * f1
                into.v.append(np.stack([p0, q[0], q[1], p1]))
                m0, m1 = unit(n0 * .8 + w0 * s2 * .6), unit(n1 * .8 + w1 * s2 * .6)
                into.n.append(np.stack([m0, m0, m1, m1]))
                into.uv.append(np.array([[um, y0], [ue, y0], [ue, y1], [um, y1]]))
                c0, c1 = min(col + .10 * f0, 1), min(col + .35 * f1, 1)
                into.c.append(np.array([[c0, f0, 0, 1], [c0 * .86, f0, 0, 1], [c1 * .86, f1, 0, 1], [c1, f1, 0, 1]]))
                into.t.append(np.array([[0, 1, 2], [0, 2, 3]]) + k)
    for i in range(fronds):
        f = (i + .5) / fronds                                  # 0: the youngest, straight up, 1: the lowest
        a = i * 2.399963 + g.normal(0, .10)
        high = np.radians(82 - 112 * f ** .82 + g.normal(0, 4))
        l_ = long * g.uniform(.90, 1.06) * (.62 if f < .06 else .86 if f < .16 else 1.)
        box = s.box('frond_torn' if g.random() < .28 * f else 'frond')
        args = (top + up * (.12 - .30 * f) + e1 * np.cos(a) * .10 + e2 * np.sin(a) * .10, a, high, l_, box, g.uniform(1.05, 1.5) * (.55 + .45 * min(f * 3, 1)), .42 + .50 * (1 - f) ** .8)
        tw = g.normal(0, .30)
        leaf(*args, leaves, twist=tw)
        if i % 5 not in (1, 3):
            leaf(*args, plain, 3, 1.06, twist=tw)
    for i in range(int(g.integers(4, 7))):                     # old ones hang down by the trunk
        a = g.uniform(0, 6.3)
        args = (top - up * g.uniform(.15, .4), a, np.radians(g.uniform(-58, -34)), long * g.uniform(.66, .86), s.box('frond_dead'), g.uniform(.4, .8), .45)
        leaf(*args, leaves, 4, .62, (.7, 1.3))
        if i % 2 == 0:
            leaf(*args, plain, 2, .74, (.7, 1.3))
    for i in range(int(g.integers(3, 5))):
        a = i * 2.1 + g.uniform(0, .6)
        o = e1 * np.cos(a) + e2 * np.sin(a)
        for k in (0, 2.09, 4.19):                              # three sides of a prism, so that nobody sees two that cross
            b = a + k
            q = e1 * np.cos(b) + e2 * np.sin(b)
            w = e1 * -np.sin(b) + e2 * np.cos(b)
            leaves.hang(top + o * .34 + q * .09 - up * .02, w * .27, o * .12 - np.array([0, .66, 0]), s.box('nuts'), face=unit(q + o * .5 + [0, .35, 0]), col=(.80, .05, 0, 1), top=(.60, 0, 0, 1))
        plain.hang(top + o * .40, unit(np.cross(o, [0, 1., 0])) * .30, o * .1 - np.array([0, .68, 0]), s.box('nuts'), face=unit(o + [0, .4, 0]), col=(.8, .05, 0, 1))
    return trunk, leaves.got(), tube(bent(pts, 6), bent(r[:, None], 6)[:, 0], 5, 1.1), plain.got()


def mangrove(s, seed, tall=7.5, wide=6.5, roots=13, stand=1.9, reach=2.3, cards=120):
    """a trunk that begins as high as a man and stands on roots like the legs of a tent, each of them a bow; more of them come down from the boughs"""
    g = np.random.default_rng(seed)
    fine, plain = [], []
    bend = np.array([g.normal(0, .08), 0, g.normal(0, .08)]) * tall
    fork = np.array([bend[0] * .5, tall * .52, bend[2] * .5])
    base = np.array([0, stand * .62, 0])
    pts = bent([base - [0, .25, 0], base + [0, .4, 0], (base + fork) / 2 + g.normal(0, .10, 3), fork], 6)
    fine.append(tube(pts, np.linspace(.17, .12, 6) * tall / 7.5, 7, 1.0))
    plain.append(tube(bent(pts, 3), np.linspace(.17, .12, 3) * tall / 7.5, 4, 1.0))

    def bow(p0, a, out, high, r, sides=4, m=7, also=True):
        """leaves the trunk sideways, bends and goes down straight into the mud"""
        o = np.array([np.cos(a), 0, np.sin(a)])
        side = np.array([-o[2], 0, o[0]])
        sway = g.normal(0, .16) * out
        f = np.linspace(0, 1, m)
        ang = f * np.pi / 2
        x, y = np.sin(ang) ** .92, 1 - (1 - np.cos(ang)) ** .90
        low = -.75
        q = p0 + o * (x * out)[:, None] + side * (np.sin(f * np.pi) * sway)[:, None]
        q[:, 1] = low + (p0[1] - low) * y + .10 * high * np.sin(f * np.pi)
        rr = r * (1.10 - .35 * f + .25 * np.exp(-f * 7))
        fine.append(tube(q, rr, sides, .7))
        if also:
            plain.append(tube(q[[0, 2, 4, 6] if len(q) > 6 else [0, 2, 4]], rr[[0, 2, 4, 6] if len(q) > 6 else [0, 2, 4]] * 1.15, 3, .7))
        return q
    first = g.random() * 6.3
    for i in range(roots):
        f = (i + .5) / roots
        a = first + i * 2.399963 + g.normal(0, .14)
        p0 = base + [0, stand * (.05 + .72 * f), 0]
        q = bow(p0, a, reach * (.42 + .62 * f) * g.uniform(.82, 1.15), 1., .058 * g.uniform(.85, 1.2), also=i % 4 != 1)
        if g.random() < .62 and f > .3:                        # a bow that starts from this one
            k = int(g.integers(3, 5))
            bow(q[k] - [0, .02, 0], a + g.choice([-1, 1]) * g.uniform(.35, .75), reach * g.uniform(.38, .62), .6, .040, 3, 5, g.random() < .3)
    limbs = []
    m = int(g.integers(4, 6))
    heads = []
    for i in range(m):
        a = 2 * np.pi * i / m + g.normal(0, .3)
        o = np.array([np.cos(a), 0, np.sin(a)])
        e = fork + o * wide * g.uniform(.22, .32) + [0, tall * g.uniform(.20, .34), 0]
        mid = (fork + e) / 2 + o * wide * .05 - [0, tall * .035, 0]
        q = bent([fork - [0, .1, 0], mid, e], 5)
        fine.append(tube(q, np.linspace(.085, .040, 5) * tall / 7.5, 5, 1.0))
        plain.append(tube(bent(q, 3), np.linspace(.085, .045, 3) * tall / 7.5, 3, 1.0))
        heads.append(e)
        if g.random() < .6:
            limbs.append(mid + o * .25)
    leaves, few = Cards(), []
    for p in limbs:                                            # roots on their way down
        for k in range(3):
            b = g.random() * 6.3
            w = np.array([np.cos(b), 0, np.sin(b)])
            leaves.hang(p + g.normal(0, .14, 3), w * .5, [g.normal(0, .1), -g.uniform(1.0, 1.7), g.normal(0, .1)], s.box('hanging'), face=(0, .3, 1), col=(.55, .1, 0, 1), top=(.5, .3, 0, 1))
    mid = np.array([bend[0] * .8, tall * .74, bend[2] * .8])
    lumps = [(mid + [0, tall * .13, 0], .30)] + [(h + [0, tall * .02, 0], .25) for h in heads] + [(mid + np.array([np.cos(a), -.10, np.sin(a)]) * wide * .33, .22) for a in g.uniform(0, 6.3, 4)]
    each = cards // len(lumps)
    for c0, r in lumps:
        r = r * wide
        for j in range(each):
            y = 1 - 1.62 * (j + .5) / each
            a = j * 2.39996 + g.random() * .5
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y, np.sin(a) * q])
            at = c0 + d * r * [1, .62, 1] * g.uniform(.72, 1.04)
            out = unit(d + (at - mid) / wide)
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            e = unit(e + out * g.normal(0, .35))
            k = wide * .235 * g.uniform(.80, 1.18) * .5
            deep = np.clip(np.linalg.norm((at - mid) / [wide * .5, tall * .26, wide * .5]), 0, 1)
            open_ = np.clip(.30 + .55 * deep ** 1.5 + .25 * d[1], .20, 1)
            leaves.add(at - w * k, e * k, w * k * 2, s.box('mangrove' if g.random() < .5 else 'mangrove2'), face=unit(out + [0, .4, 0]), col=(open_, .35, 0, 1))
    got = leaves.got()
    return joined(fine), got, joined(plain), fewer_cards(got, .42, 1.50)


def leaning(s, seed, tall=6., wide=8., lean=2.2, names=('almond',), cards=170, card=.19):
    """a sea almond: a grey trunk bent away from the wind, broad tiers of big leaves"""
    g = np.random.default_rng(seed)
    h = np.linspace(0, 1, 8)
    pts = np.stack([lean * h ** 1.3, h * tall * .88, .25 * np.sin(h * 5)], 1) - [0, .3, 0]
    fine = [tube(pts, .20 * (1.05 - .72 * h) + .13 * np.exp(-h * 9), 8, 1.1)]
    plain = [tube(bent(pts, 4), [.27, .16, .10, .06], 4, 1.1)]
    leaves = Cards()
    mid = pts[-1] - [0, tall * .16, 0]
    a = g.random() * 6
    for tier, (f, r) in enumerate(((.46, .92), (.64, 1.), (.82, .74), (.98, .42))):
        c = np.array([np.interp(f, h, pts[:, i]) for i in range(3)])
        n = 5 if tier < 2 else 4
        for i in range(n):
            a += 2 * np.pi / n + g.normal(0, .22)
            o = np.array([np.cos(a), 0, np.sin(a)])
            e = c + o * wide * .5 * r * g.uniform(.80, 1.08) + [0, tall * .07, 0]
            q = bent([c - [0, .15, 0], (c + e) / 2 + [0, -.10, 0], e], 4)
            fine.append(tube(q, np.linspace(.062, .022, 4), 4, 1.1))
            plain.append(tube(q[[0, 3]], [.066, .03], 3, 1.1))
            m = max(int(cards * r / 15), 3)
            for j in range(m):
                t = (j + .7) / m
                p = c + (e - c) * (.22 + .80 * t) + np.array([g.normal(0, .42), g.uniform(-.06, .22), g.normal(0, .42)]) * wide / 8
                k = wide * card * g.uniform(.78, 1.12) * .5
                nrm = unit(np.array([g.normal(0, .30), 1, g.normal(0, .30)]))
                x = unit(np.cross(nrm, [np.cos(a + j), .1, np.sin(a + j)]))
                z = np.cross(nrm, x)
                leaves.add(p - z * k, x * k, z * k * 2, s.box(names[g.integers(len(names))]), face=unit(nrm + o * .3), col=(np.clip(.34 + .20 * tier + .28 * t, 0, 1), .35, 0, 1))
    got = leaves.got()
    return joined(fine), got, joined(plain), fewer_cards(got, .5, 1.42)


def almond(s, seed, tall=7., wide=9., lean=-2.):
    """a sea almond: a grey trunk bent by the wind, its boughs in two or three wide floors, each a flat cloud of big leaves"""
    g = np.random.default_rng(seed)
    h = np.linspace(0, 1, 7)
    pts = np.stack([lean * h ** 1.3, h * tall * .80, .25 * np.sin(h * 5)], 1) - [0, .3, 0]
    fine = [tube(pts, .19 * (1.05 - .66 * h) + .12 * np.exp(-h * 9), 7, 1.1)]
    plain = [tube(bent(pts, 4), [.27, .16, .11, .07], 4, 1.1)]
    lumps = [(pts[-1] + [0, tall * .08, 0], wide * .20)]
    a = g.random() * 6
    for f, r, n in ((.55, 1., 5), (.80, .70, 4)):
        c = np.array([np.interp(f, h, pts[:, i]) for i in range(3)])
        for i in range(n):
            a += 2 * np.pi / n + g.normal(0, .2)
            o = np.array([np.cos(a), 0, np.sin(a)])
            e = c + o * wide * .36 * r * g.uniform(.84, 1.10) + [0, tall * g.uniform(.08, .16), 0]
            q = bent([c - [0, .1, 0], (c + e) / 2 - [0, .14, 0], e], 4)
            fine.append(tube(q, np.linspace(.070, .030, 4), 4, 1.1))
            plain.append(tube(q[[0, 3]], [.075, .04], 3, 1.1))
            lumps.append((e + [0, .12, 0], wide * g.uniform(.145, .185) * (.6 + .4 * r)))
    leaves = Cards()
    mid = np.mean([l[0] for l in lumps], 0)
    for c0, r in lumps:
        for j in range(17):
            y = 1 - 1.40 * (j + .5) / 17
            b = j * 2.39996 + g.random() * .5
            k = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(b) * k, y, np.sin(b) * k])
            at = c0 + d * r * [1, .40, 1] * g.uniform(.76, 1.06)
            out = unit(d * [1, 1.5, 1] + (at - mid) / wide)
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            k = wide * .165 * g.uniform(.80, 1.15) * .5
            open_ = np.clip(.50 + .50 * d[1] + .20 * np.linalg.norm((at - mid) / wide), .22, 1)
            leaves.add(at - w * k, e * k, w * k * 2, s.box('almond'), face=unit(out + [0, .5, 0]), col=(open_, .35, 0, 1))
    got = leaves.got()
    return joined(fine), got, joined(plain), fewer_cards(got, .45, 1.46)


def screwpine(s, seed, tall=4.2):
    """a screw pine: a forked trunk on short stilts, a whirl of swords at the end of every arm"""
    g = np.random.default_rng(seed)
    fork = np.array([g.normal(0, .2), tall * .42, g.normal(0, .2)])
    fine, plain, leaves = [], [], Cards()
    fine.append(tube(bent([[0, .3, 0], fork], 4), .10, 7, .6))
    plain.append(tube([[0, .3, 0], fork], .10, 4, .6))
    for i in range(8):
        a = i * 2.39996
        o = np.array([np.cos(a), 0, np.sin(a)])
        q = [np.array([0, .45 + .06 * i, 0]) * 1., o * (.18 + .03 * i) + [0, .32 + .05 * i, 0], o * (.34 + .045 * i) + [0, -.25, 0]]
        fine.append(tube(bent(q, 4), .032, 4, .6))
        plain.append(tube([q[0], q[2]], .034, 3, .6))
    m = int(g.integers(3, 5))
    for i in range(m):
        a = 2 * np.pi * i / m + g.normal(0, .3)
        o = np.array([np.cos(a), 0, np.sin(a)])
        e = fork + o * tall * g.uniform(.20, .30) + [0, tall * g.uniform(.20, .42), 0]
        fine.append(tube(bent([fork - [0, .1, 0], (fork + e) / 2 + o * .12, e], 4), [.075, .068, .062, .060], 6, .6))
        plain.append(tube([fork, e], .07, 3, .6))
        for j in range(15):
            f = (j + .5) / 15
            b = j * 2.39996
            q = np.array([np.cos(b), 0, np.sin(b)])
            y = 1.15 - 1.75 * f
            d = unit(q * (.55 + .5 * f) + [0, y, 0])
            x = unit(np.cross(d, [0, 1., 0]) + g.normal(0, .1, 3)) * .11
            l_ = g.uniform(1.0, 1.35)
            u0, v0, u1, v1 = s.box('grass2')
            face = unit(d + [0, .7, 0])
            leaves.add(e - d * .03, x * 2.6, d * l_ * .62 + [0, .08, 0], (u0, v0 + (v1 - v0) * .02, u1, v1), face=face, col=(.45 + .3 * (1 - f), .1, 0, 1), top=(.95, .5, 0, 1))
        for j in range(3):
            b = j * 2.09 + i
            n = np.array([np.cos(b) * .55, 1., np.sin(b) * .55])
            n = unit(n)
            x = unit(np.cross(n, [0, .1, 1.]))
            z = np.cross(n, x)
            leaves.add(e + [0, .08, 0] - z * .95, x * .95, z * 1.9, s.box('swords'), face=unit(n), col=(.85, .3, 0, 1))
    got = leaves.got()
    return joined(fine), got, joined(plain), fewer_cards(got, .55, 1.30)


def bush(s, seed, wide=2.4, tall=1.3, names=('scrub',), cards=34, card=.95):
    """a round salt bush, its leaves right down to the sand"""
    g = np.random.default_rng(seed)
    k = Cards()
    for j in range(cards):
        y = 1 - .98 * (j + .5) / cards
        a = j * 2.39996 + g.random() * .4
        q = np.sqrt(max(1 - y * y, 0))
        d = np.array([np.cos(a) * q, y, np.sin(a) * q])
        at = d * [wide * .5, tall * .80, wide * .5] * g.uniform(.72, 1.0) * (.86 + .26 * noise(d[None], .8, seed, 2)[0])
        e = unit(np.cross(d, g.normal(0, 1, 3)))
        w = np.cross(d, e)
        r = card * g.uniform(.8, 1.15) * .5
        k.add(at - w * r, e * r, w * r * 2, s.box(names[g.integers(len(names))]), face=unit(d + [0, .5, 0]), col=(np.clip(.34 + .62 * y, .3, 1), .25, 0, 1))
    got = k.got()
    return got, fewer_cards(got, .5, 1.42)


def flat_patch(s, box, wide, seed, lift=.05, rise=.10, tris=1):
    """something that lies on the sand and follows it a little: its middle stands higher than its rim"""
    g = np.random.default_rng(seed)
    u0, v0, u1, v1 = s.box(box)
    n = tris + 1
    a = np.linspace(-1, 1, n + 1)
    v, uv = [], []
    for i in a:
        for j in a:
            r = min(np.hypot(i, j), 1.4)
            v.append([i * wide / 2, lift + rise * max(1 - r * r, 0) - .05 * (r > 1), j * wide / 2])
            uv.append([u0 + (u1 - u0) * (i * .5 + .5), v0 + (v1 - v0) * (j * .5 + .5)])
    t = []
    m = n + 1
    for i in range(n):
        for j in range(n):
            q = i * m + j
            t += [[q, q + 1, q + m], [q + 1, q + m + 1, q + m]]
    v = np.array(v)
    c = np.tile([1., .06, 0, 1], (len(v), 1))
    return v, np.tile([0, 1., 0], (len(v), 1)), np.array(uv), c, np.array(t)


def lying(s, box, wide, long, high=.10):
    """a fallen leaf on the ground, its middle a little up"""
    u0, v0, u1, v1 = s.box(box)
    v = np.array([[x * wide / 2, .03 + high * (z == 0) * (1 - .6 * abs(x)), z * long / 2] for z in (-1, 0, 1) for x in (-1, 0, 1)], float)
    uv = np.array([[u0 + (u1 - u0) * (x * .5 + .5), v0 + (v1 - v0) * (z * .5 + .5)] for z in (-1, 0, 1) for x in (-1, 0, 1)])
    t = np.concatenate([[[q, q + 3, q + 1], [q + 1, q + 3, q + 4]] for q in (0, 1, 3, 4)])
    return v, np.tile([0, 1., 0], (9, 1)), uv, np.tile([.95, 0, 0, 1.], (9, 1)), t


def prism(s, boxes, wide, tall, low=.45, spread=.10, out=.0):
    """a tuft: three cards as the sides of a triangle, so that nobody who looks down on it sees a cross"""
    k = Cards()
    for i in range(3):
        a = 2 * np.pi * i / 3 + .4
        o = np.array([np.cos(a), 0, np.sin(a)])
        w = np.array([-o[2], 0, o[0]])
        k.add(o * spread * wide - [0, .05, 0], w * wide / 2, o * out * tall + np.array([0, tall, 0]), s.box(boxes[i % len(boxes)]), face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
    return k.got()


if __name__ == '__main__':
    import sys
    s = sheet('/mnt/project-files/cc0/scans', '/mnt/project-files/cc0/scans-rainforest')
    bg = Image.new('RGBA', (1024, 1024), (150, 160, 158, 255))
    bg.alpha_composite(Image.fromarray(s.a))
    bg.convert('RGB').save(sys.argv[1])

"""What grows in the marsh: reeds higher than two men with their plumes, bulrushes, sedge, tamarisk, water lilies. All pictures stand in one sheet."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from landkit import noise, unit
from plants import Cards, side_of

K = 3                                                          # drawn so many times finer
OLIVE = np.array([(104, 112, 58), (88, 98, 52), (122, 124, 66), (76, 86, 48), (134, 130, 74)], float)
GOLD = np.array([(178, 148, 92), (156, 126, 78), (196, 166, 108), (134, 106, 66), (168, 142, 96)], float)
PLUME = np.array([(122, 92, 82), (142, 112, 96), (164, 138, 114), (104, 78, 72), (180, 156, 130)], float)


class Atlas:
    """pictures of any size side by side in one sheet"""

    def __init__(self, wide=1024, tall=1024, seed=3):
        self.a = np.zeros((tall, wide, 4), np.uint8)
        self.g = np.random.default_rng(seed)
        self.at = {}

    def add(self, name, x, y, w, h, draw, grain=.09, K=K):
        im = Image.new('RGBA', (w * K, h * K))
        draw(ImageDraw.Draw(im), w * K, h * K, self.g)
        a = np.asarray(im, float)
        q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(h, K, w, K, 4).mean((1, 3))
        hard = q[..., 3] > 84
        c = np.where(hard[..., None], q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0)
        c *= 1 + grain * self.g.standard_normal((h, w))[..., None]
        if hard.any():                                         # colour goes on under the holes, so that no small copy gets a dark rim
            k = ndimage.distance_transform_edt(~hard, return_distances=False, return_indices=True)
            c = c[k[0], k[1]]
        self.a[y:y + h, x:x + w] = np.clip(np.dstack([c, hard * 255]), 0, 255)
        self.at[name] = (x, y, w, h)

    def box(self, name, *old):
        """its corners as UV: left, top, right, bottom. With two numbers: what the desert's palm asks for"""
        if old:
            name = {(0, 0): 'frond', (1, 0): 'frond_dead', (3, 2): 'dates'}[name, old[0]]
        x, y, w, h = self.at[name]
        n, m = self.a.shape[1], self.a.shape[0]
        return (x + .5) / n, (y + .5) / m, (x + w - .5) / n, (y + h - .5) / m


def ink(c):
    return tuple(int(v) for v in np.clip(c, 0, 255)) + (255,)


def leaf(d, p, v, long, wide, c, droop, light=1.):
    """a long leaf that rises, bends over and hangs"""
    pts, w = [np.array(p, float)], []
    m = 9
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
    w = wide * .5 * np.minimum(1, f * 6 + .35) * (1 - f ** 2.2)
    a, b = pts + o * w[:, None], pts - o * w[:, None]
    d.polygon([tuple(q) for q in np.concatenate([a, pts[::-1]])], fill=ink(c * light * .84))
    d.polygon([tuple(q) for q in np.concatenate([b, pts[::-1]])], fill=ink(c * light * 1.10))


def plume(d, p, lean, size, g, tones=PLUME):
    """a reed's flag: many fine threads that all hang to the lee side"""
    m = 30
    spine = [np.array(p, float)]
    v = np.array([lean, -1.])
    for i in range(m):
        spine.append(spine[-1] + v / np.linalg.norm(v) * size / m)
        v = v + [.055 * np.sign(lean + 1e-3), .026]
    for i, q in enumerate(spine[:-1]):
        f = i / m
        l_ = size * (.40 * np.sin(np.pi * min(f * .92 + .10, 1.)) ** .8 + .04)
        for s in (-1, 1, 1):
            a = g.uniform(.25, .95)
            u = np.array([np.sign(lean + 1e-3) * s * .55 + .45 * np.sign(lean + 1e-3), -a])
            u /= np.linalg.norm(u)
            c = tones[g.integers(len(tones))] * g.uniform(.82, 1.12) * (.78 + .34 * f)
            e = q
            for k in range(4):
                n_ = e + u * l_ / 4
                d.line([tuple(e), tuple(n_)], fill=ink(c), width=int(K * (2.2 if k < 2 else 1.4)))
                u = u + [0, .30]
                e = n_
    return spine[-1]


def reed_bed(stems, tall=(.60, .86), green=.6, plumes=.7, lean=.05, wide=2.0, spread=.36, broken=0., foot=.18):
    """a piece of the wall of reeds: stems one behind the other, dry and golden low down, green further up, flags on top"""
    def draw(d, w, h, g):
        for i in range(int(stems * 2.2)):                      # those deep inside, in the dark
            x = w * (.5 + (g.random() - .5) * 2 * min(spread * 1.12, .47))
            t = h * g.uniform(.30, .62)
            e = np.array([x + lean * h * .3 * g.uniform(.2, 1.4), h - 1 - t])
            d.line([(x, h - 1), tuple(e)], fill=ink((GOLD if g.random() < .6 else OLIVE)[g.integers(5)] * g.uniform(.24, .40)), width=int(round(K * wide * g.uniform(.8, 1.3))))
        for i in range(stems):
            near = i / max(stems - 1, 1)                       # the last ones stand in front and are lighter
            light = .46 + .58 * near
            x = w * (.45 + (((i * .618 + g.random() * .3) % 1) - .5) * 2 * spread)
            top = h * g.uniform(*tall)
            le = lean * g.uniform(.3, 1.7) + (x / w - .5) * .10
            is_green = g.random() < green
            low, high = GOLD[g.integers(5)], (OLIVE if is_green else GOLD)[g.integers(5)]
            m = 16
            snap = broken and g.random() < broken
            p = np.array([x, h - 1.])
            pts = [p]
            for k in range(m):
                f = (k + 1) / m
                p = np.array([x + le * h * f ** 2.0, h - 1 - top * f])
                if snap and f > .62:
                    p = pts[-1] + np.array([np.sign(le) * top / m * 1.05, top / m * .45])
                pts.append(p)
            for k in range(m):
                f = k / m
                c = low * (1 - f) + high * f
                c = c * light * (.40 + .60 * min(1, f / foot * .5 + .25))
                d.line([tuple(pts[k]), tuple(pts[k + 1])], fill=ink(c), width=int(round(K * wide * (1.12 - .5 * f))))
                if k % 4 == 2 and f < .6:                      # its knots
                    q = pts[k]
                    d.line([(q[0] - K * wide * .6, q[1]), (q[0] + K * wide * .6, q[1])], fill=ink(c * .55), width=K)
            n = int(g.integers(6, 11))
            for k in range(n):
                f = .13 + .79 * (k + g.random() * .6) / n
                j = min(int(f * m), m - 1)
                q = pts[j] + (pts[j + 1] - pts[j]) * (f * m - j)
                s = 1 if (k + i) % 2 else -1
                if g.random() < .35:
                    s = 1                                      # the wind combs them to one side
                c = (OLIVE if is_green and f > .38 else GOLD)[g.integers(5)] * g.uniform(.85, 1.1)
                leaf(d, q, (s * g.uniform(.45, .9), -1), h * g.uniform(.085, .150), K * wide * g.uniform(1.7, 2.5), c, g.uniform(.10, .30), light)
            if g.random() < plumes and not snap:
                plume(d, pts[-1], le * 1.4 + .10, h * g.uniform(.085, .125), g, PLUME * (.25 + .8 * light))
    return draw


def bulrush(stems=17):
    """narrow leaves straight up and brown clubs"""
    def draw(d, w, h, g):
        for i in range(stems * 3):
            light = .5 + .55 * i / (stems * 3)
            x = w * (.5 + g.normal(0, .15))
            leaf(d, (x, h - 1), (g.normal(0, .16), -1), h * g.uniform(.55, .95), K * 3.4, OLIVE[g.integers(5)] * [.92, 1.02, .9], g.normal(0, .012) * 0 + .008, light)
        for i in range(8):
            x = w * (.5 + g.normal(0, .15))
            top, le = h * g.uniform(.62, .93), g.normal(0, .06)
            e = np.array([x + le * h, h - top])
            d.line([(x, h - 1), tuple(e)], fill=ink(OLIVE[2] * .9), width=int(K * 1.8))
            v = np.array([le * h, -top]) / np.hypot(le * h, top)
            a, b = e + v * h * .015, e + v * h * .115
            d.line([tuple(a), tuple(b)], fill=ink(np.array([92, 60, 40]) * g.uniform(.85, 1.15)), width=int(K * 5.5))
            for q in (a, b):
                d.ellipse([q[0] - K * 2.6, q[1] - K * 2.6, q[0] + K * 2.6, q[1] + K * 2.6], fill=ink(np.array([84, 54, 38])))
            d.line([tuple(b), tuple(b + v * h * .05)], fill=ink(GOLD[1]), width=int(K * 1.3))
    return draw


def sedge(tones, blades=60, bend=.5, tall=.9):
    def draw(d, w, h, g):
        for i in range(blades):
            x = w * (.5 + g.normal(0, .07))
            leaf(d, (x, h - 1), (g.normal(0, bend), -1), h * g.uniform(.45, 1.) * tall, K * 2.6, tones[g.integers(len(tones))], g.uniform(.0, .09), .5 + .6 * i / blades)
    return draw


def tamarisk(tones, wood=(112, 78, 66), bloom=None):
    """a feathery bough, hanging to the side, some of it in pale rose flower"""
    def draw(d, w, h, g):
        def go(p, v, long, deep):
            k = 0
            while long > 0:
                q = p + v * 4 * K
                d.line([tuple(p), tuple(q)], fill=ink(np.array(wood) * (1.1 if deep else .9)), width=int(K * (2.4 - deep * .7)))
                if deep:
                    for s in (-1, 1):
                        c = (bloom if bloom is not None and g.random() < .32 else tones)
                        c = c[g.integers(len(c))] * g.uniform(.8, 1.15)
                        u = np.array([v[0] * .7 - s * v[1] * .7, v[1] * .7 + s * v[0] * .7 + .1])
                        d.line([tuple(q), tuple(q + u * K * g.uniform(4, 10))], fill=ink(c), width=int(K * 2.2))
                if deep < 2 and g.random() < (.55 if deep == 0 else .20) and k > 2:
                    a = g.choice([-1, 1]) * g.uniform(.35, .85)
                    go(q, np.array([v[0] * np.cos(a) - v[1] * np.sin(a), v[0] * np.sin(a) + v[1] * np.cos(a)]), long * g.uniform(.45, .75), deep + 1)
                p = q
                v = v + [g.normal(0, .07), .018 + .02 * deep]
                v /= np.linalg.norm(v)
                long -= 4 * K
                k += 1
        for i in range(5):
            a = g.normal(0, .42)
            go(np.array([w * (.5 + g.normal(0, .03)), h - 1.]), np.array([np.sin(a), -np.cos(a)]), h * g.uniform(.42, .64), 0)
    return draw


def pads(flowers=3, many=15):
    """leaves of water lilies from above, each with its cut, a few white cups between them"""
    def draw(d, w, h, g):
        put = []
        for i in range(many * 30):
            r = w * g.uniform(.055, .105)
            p = np.array([w, h]) * (.5 + (g.random(2) - .5) * .88)
            if np.linalg.norm(p / [w, h] - .5) + r / w > .49 or any(np.linalg.norm(p - q) < (r + s) * .93 for q, s in put):
                continue
            put.append((p, r))
            a = g.uniform(0, 360)
            c = np.array([(86, 100, 56), (74, 90, 52), (102, 108, 62), (112, 96, 62)][g.integers(4)], float) * g.uniform(.85, 1.12)
            box = [p[0] - r, p[1] - r, p[0] + r, p[1] + r]
            d.pieslice(box, a + 16, a + 344, fill=ink(c * .70))
            r2 = r * .91
            d.pieslice([p[0] - r2, p[1] - r2, p[0] + r2, p[1] + r2], a + 17, a + 343, fill=ink(c))
            for k in range(9):
                b = np.radians(a + 30 + k * 37.5)
                d.line([tuple(p), tuple(p + np.array([np.cos(b), np.sin(b)]) * r2 * .86)], fill=ink(c * 1.16), width=K)
            if len(put) >= many:
                break
        for i in range(flowers):
            p, r = put[g.integers(len(put))]
            p = p + g.normal(0, r * .5, 2)
            r *= .62
            for ring, (n, k) in enumerate(((11, 1.), (9, .72), (7, .46))):
                for j in range(n):
                    b = 2 * np.pi * (j + ring * .5) / n
                    q = p + np.array([np.cos(b), np.sin(b)]) * r * k * .62
                    e = r * k * .36
                    d.ellipse([q[0] - e, q[1] - e, q[0] + e, q[1] + e], fill=ink(np.array([206, 200, 188]) * (.80 + .09 * ring + .05 * (j % 2))))
            d.ellipse([p[0] - r * .2, p[1] - r * .2, p[0] + r * .2, p[1] + r * .2], fill=ink((186, 148, 66)))
    return draw


def cup():
    """one water lily from the side, standing a hand over the water"""
    def draw(d, w, h, g):
        m = np.array([w * .5, h * .80])
        for ring, (n, long, wide, sh) in enumerate(((9, .66, .15, .80), (7, .60, .15, .92), (5, .48, .14, 1.04))):
            for j in range(n):
                a = (j / (n - 1) - .5) * (2.75 - ring * .75)
                v = np.array([np.sin(a), -np.cos(a) * .82 - .12])
                tip = m + v * w * long * .72
                o = np.array([-v[1], v[0]])
                q = m + v * w * long * .38
                c = np.array([212, 204, 192]) * sh * (.92 + .08 * (j % 2))
                d.polygon([tuple(m), tuple(q + o * w * wide * .55), tuple(tip), tuple(q - o * w * wide * .55)], fill=ink(c))
        d.ellipse([m[0] - w * .09, m[1] - w * .22, m[0] + w * .09, m[1] - w * .10], fill=ink((190, 150, 64)))
        d.line([(m[0], m[1]), (m[0], h - 1)], fill=ink((96, 96, 56)), width=int(K * 2.4))
    return draw


def fringe(tones, many=70, low=(.45, .98), wide=2.):
    """hangs from the upper edge: the frayed end of a mat, a mop of water weed"""
    def draw(d, w, h, g):
        for i in range(many):
            x = w * (.03 + .94 * ((i * .618) % 1))
            p = np.array([x, 0.])
            v = np.array([g.normal(0, .07), 1.])
            long = h * g.uniform(*low)
            c = tones[g.integers(len(tones))] * (.55 + .55 * i / many) * g.uniform(.9, 1.1)
            m = 10
            for k in range(m):
                q = p + v * long / m
                d.line([tuple(p), tuple(q)], fill=ink(c * (1.0 - .3 * k / m)), width=int(K * wide * (1.2 - .06 * k)))
                v = v + [g.normal(0, .10), 0]
                p = q
    return draw


def from_desert(draw):
    """a picture drawn for the desert's sheet, whose cells are square"""
    def f(d, w, h, g):
        draw(d, w, g)
    return f


def sheet():
    import desert_plants as dry
    s = Atlas()
    s.add('reed0', 0, 0, 256, 512, reed_bed(30, green=.80, plumes=.62))
    s.add('reed1', 256, 0, 256, 512, reed_bed(27, green=.50, plumes=.82, lean=.075))
    s.add('reed2', 512, 0, 256, 512, reed_bed(15, tall=(.52, .86), green=.62, plumes=.9, lean=.08, wide=2.3, spread=.30, broken=.10))
    s.add('reed3', 768, 0, 256, 512, reed_bed(24, tall=(.40, .80), green=.12, plumes=.55, lean=.06, broken=.28))
    s.add('rush', 0, 512, 256, 256, bulrush())
    s.add('tamarisk', 256, 512, 256, 256, tamarisk(np.array([(112, 118, 84), (96, 104, 74), (130, 130, 94)], float), bloom=np.array([(168, 126, 122), (150, 108, 110), (184, 146, 138)], float)))
    s.add('pads', 512, 512, 256, 256, pads())
    s.add('pads2', 768, 512, 256, 256, pads(1, 11))
    s.add('sedge', 0, 768, 128, 128, sedge(OLIVE * [.92, 1.0, .8], 44))
    s.add('straw', 128, 768, 128, 128, sedge(GOLD * .92, 34, .8, .8))
    s.add('cup', 256, 768, 64, 64, cup())
    s.add('weed', 320, 768, 128, 128, fringe(np.array([(86, 100, 52), (70, 84, 46), (104, 110, 60), (120, 112, 66)], float), 60, wide=2.6))
    s.add('fray', 448, 768, 128, 64, fringe(GOLD, 90, (.35, .95), 1.7))
    s.add('frond', 0, 896, 128, 128, from_desert(dry.frond([(98, 112, 74), (80, 96, 64), (116, 124, 84), (68, 84, 58)])), K=1)
    s.add('frond_dead', 128, 896, 128, 128, from_desert(dry.frond(dry.DEAD, .25)), K=1)
    s.add('dates', 256, 896, 128, 128, from_desert(dry.dates), K=1)
    # a long piece of the reeds' edge for far away: many of the pictures above behind each other
    g = np.random.default_rng(12)
    for name, x, y, w, h, tones in (('far0', 576, 768, 224, 128, .7), ('far1', 800, 768, 224, 128, .45), ('far2', 576, 896, 224, 128, .6)):
        out = np.zeros((h, w, 4), float)
        for k in range(26):
            a = s.a[0:512, (k * 3 % 4) * 256:(k * 3 % 4) * 256 + 256]
            q = g.uniform(.72, 1.02) * (.85 + .15 * k / 26)
            ww, hh = int(h * q / 2), int(h * q)
            b = np.asarray(Image.fromarray(a).resize((ww, hh), Image.BOX), float)
            cx = int((k * .618 % 1) * w - ww / 2)
            m = b[..., 3] > 92
            for c in range(ww):
                if 0 <= cx + c < w:
                    r = m[:, c]
                    out[h - hh:, cx + c][r] = np.append(b[:, c, :3][r] * (.62 + .40 * k / 26), np.full((r.sum(), 1), 255), 1)
        k = ndimage.distance_transform_edt(out[..., 3] < 100, return_distances=False, return_indices=True)
        out[..., :3] = out[..., :3][k[0], k[1]]
        s.a[y:y + h, x:x + w] = np.clip(out, 0, 255)
        s.at[name] = (x, y, w, h)
    return s


# ------------------------------------------------------------ the plants
def reed_clump(s, pics, wide, tall, cards, seed, spread=.45, low=False):
    """cards that stand through each other round a middle, none of them parallel. low: one can look down on it, so they only meet at their ends"""
    g = np.random.default_rng(seed)
    k = Cards()
    for i in range(cards):
        a = np.pi * (i + g.uniform(-.2, .2)) / cards + .3
        o = np.array([np.cos(a), 0, np.sin(a)])
        at = np.array([g.normal(0, spread), -.45, g.normal(0, spread)]) * [1, 1, 1]
        t = tall * g.uniform(.84, 1.06)
        if low:
            at, o = side_of(i, cards, 1., .3, .45)
            at, o = at * [wide / 2, 1, wide / 2], o
        k.add(at, o * wide / 2, (g.normal(0, .12), t, g.normal(0, .12)), s.box(pics[i % len(pics)]), face=(0, 1, 0), col=(.55, 0, 0, 1), top=(1, 1, 1, 1))
    return k.got()


def bough_tree(s, seed, tall, wide, cards=26):
    """a tamarisk: a few crooked stems out of one foot, and feathery boughs all round"""
    import desert_plants as dry
    g = np.random.default_rng(seed)
    limbs, k = [], Cards()
    for i in range(5):
        a = 2 * np.pi * i / 5 + g.normal(0, .3)
        o = np.array([np.cos(a), 0, np.sin(a)])
        p = np.array([0, -.2, 0]) + o * .12
        pts = [p]
        v = unit(o * g.uniform(.25, .7) + [0, 1, 0])
        for j in range(5):
            p = p + v * tall * .15
            v = unit(v + g.normal(0, .18, 3) + [0, .1, 0])
            pts.append(p)
        limbs.append((np.array(pts), .10 * tall / 3, .03, 0))
    for i in range(cards):
        f = (i + .5) / cards
        a = i * 2.39996 + g.normal(0, .2)
        o = np.array([np.cos(a), 0, np.sin(a)])
        up = 1.25 - 1.35 * f
        v = unit(o * (.35 + f) + [0, up, 0])
        long = tall * g.uniform(.50, .66)
        foot = o * wide * .10 * f + np.array([0, tall * (.40 - .28 * f), 0])
        x = unit(np.cross(v, [0, 1, 0]) + g.normal(0, .25, 3)) * long * .5
        c = .45 + .4 * (1 - f)
        k.add(foot, x, v * long, s.box('tamarisk'), face=unit(o * .5 + [0, .8, 0]), col=(c, .1, 0, 1), top=(1, .8, 1, 1))
    return dry.wood_of(limbs, 5, 0, .8), k.got()


if __name__ == '__main__':
    s = sheet()
    bg = Image.new('RGBA', (1024, 1024), (150, 160, 158, 255))
    bg.alpha_composite(Image.fromarray(s.a))
    bg.convert('RGB').save('/tmp/marsh/plants.png')

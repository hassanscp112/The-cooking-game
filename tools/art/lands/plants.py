"""Plants of the lands: trees as closed shapes with their snow, trunks with twigs, and the small pictures of twigs and tufts that are pinned to them."""
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

from landkit import carve, nooks, noise, smin, step, thin_more, unit


def seg(p, a, b, ra, rb):
    """a round stick from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


def egg(p, c, r, right=None):
    """an ellipsoid; right: its own axes as rows"""
    q = p - np.asarray(c)
    if right is not None:
        q = q @ np.asarray(right).T
    k = np.linalg.norm(q / r, axis=-1)
    return (k - 1) * np.min(r) * np.where(k < 1, 1, 1 + (k - 1) * .0)


# ------------------------------------------------------------ small pictures, drawn dot by dot
class Sheet:
    """cells of `dots` side by side; every picture stands on the lower edge of its cell or hangs from the upper one"""

    def __init__(self, wide, tall, dots=128, seed=3):
        self.w, self.h, self.d = wide, tall, dots
        self.a = np.zeros((tall * dots, wide * dots, 4), np.uint8)
        self.g = np.random.default_rng(seed)

    def cell(self, i, j, draw, grain=.10):
        im = Image.new('RGBA', (self.d, self.d))
        draw(ImageDraw.Draw(im), self.d, self.g)
        a = np.asarray(im).astype(float)
        a[..., :3] *= 1 + grain * self.g.standard_normal(a.shape[:2])[..., None]
        self.a[j * self.d:(j + 1) * self.d, i * self.d:(i + 1) * self.d] = np.clip(a, 0, 255)

    def paste(self, i, j, rgba):
        self.a[j * self.d:(j + 1) * self.d, i * self.d:(i + 1) * self.d] = rgba

    def box(self, i, j):
        """its corners as UV: left, top, right, bottom"""
        e = .5 / self.d
        return (i + e) / self.w, (j + e) / self.h, (i + 1 - e) / self.w, (j + 1 - e) / self.h

    def done(self):
        """colour goes on under the holes, so that no small copy gets a dark rim"""
        out = self.a.copy()
        for j in range(self.h):
            for i in range(self.w):
                c = out[j * self.d:(j + 1) * self.d, i * self.d:(i + 1) * self.d]
                if (c[..., 3] > 100).any():
                    k = ndimage.distance_transform_edt(c[..., 3] < 100, return_distances=False, return_indices=True)
                    c[..., :3] = c[..., :3][k[0], k[1]]
        return out


def _line(d, a, b, c, w=1):
    d.line([tuple(a), tuple(b)], fill=tuple(int(v) for v in c) + (255,), width=w)


def spruce_twig(tones, wood=(70, 52, 40), snow=None, down=.5, side=1.):
    """a bough's end with its needles, hanging from the upper edge"""
    def draw(d, n, g):
        def twig(a, way, long, w):
            s = 0
            p = np.array(a, float)
            v = np.array(way, float)
            pts = [p.copy()]
            while s < long:
                v = v + np.array([0, .012 * down]) + g.normal(0, .02, 2)
                v /= np.linalg.norm(v)
                p = p + v * 2
                s += 2
                pts.append(p.copy())
            for i, p in enumerate(pts):                        # needles first, wood over them
                k = i / len(pts)
                for q in (-1, 1):
                    ln = (7.5 - 3.5 * k) * g.uniform(.75, 1.15) * n / 128
                    u = v * .75 + q * np.array([-v[1], v[0]])
                    t = tones[g.integers(len(tones))]
                    _line(d, p, p + u / np.linalg.norm(u) * ln, t)
            for a_, b_ in zip(pts[:-1], pts[1:]):
                _line(d, a_, b_, wood, w)
            return pts
        main = twig((n * .5, 1), (g.uniform(-.15, .15), 1), n * .82, 2)
        for i in range(4, len(main) - 4, 5):
            k = i / len(main)
            for q in (-1, 1):
                twig(main[i], (q * side, .75), n * .40 * (1 - k * .75) * g.uniform(.8, 1.1), 1)
        if snow:
            for i in range(0, len(main), 3):
                x, y = main[i]
                r = g.uniform(1.5, 4)
                d.ellipse([x - r * 1.6, y - r, x + r * 1.6, y + r * .6], fill=snow + (255,))
    return draw


def grass_tuft(tones, blades=26, tall=.9, bend=.35, heads=None, wide=1):
    def draw(d, n, g):
        for _ in range(blades):
            x = n * (.5 + g.normal(0, .10))
            h = n * tall * g.uniform(.45, 1)
            lean = (x / n - .5) * 1.6 + g.normal(0, bend)
            p = np.array([x, n - 1.])
            t = np.array(tones[g.integers(len(tones))], float)
            for k in range(12):
                q = np.array([x + lean * n * .5 * ((k + 1) / 12) ** 2, n - 1 - h * (k + 1) / 12 * (1 - .12 * abs(lean) * (k + 1) / 12)])
                _line(d, p, q, t * (.62 + .5 * k / 12), wide if k > 7 else wide + 1)
                p = q
            if heads and g.random() < .5:
                for k in range(7):
                    q = p + [g.normal(0, 1.6), -k * 1.6 + 3]
                    _line(d, q, q + [g.normal(0, 2), -2], heads[g.integers(len(heads))])
    return draw


def bare_shrub(tone, frost=None, many=9):
    def draw(d, n, g):
        def go(p, v, long, w):
            while long > 0:
                q = p + v * 3
                _line(d, p, q, np.array(tone) * g.uniform(.8, 1.15), w)
                if frost:
                    _line(d, p + [0, -1], q + [0, -1], frost)
                p, long = q, long - 3
                v = v + g.normal(0, .10, 2) + [0, -.01]
                v /= np.linalg.norm(v)
                if g.random() < .16 and long > 9:
                    a = g.choice([-1, 1]) * g.uniform(.35, .8)
                    go(p, np.array([v[0] * np.cos(a) - v[1] * np.sin(a), v[0] * np.sin(a) + v[1] * np.cos(a)]), long * .6, 1)
        for _ in range(many):
            a = g.normal(0, .42)
            go(np.array([n * (.5 + g.normal(0, .04)), n - 1.]), np.array([np.sin(a), -np.cos(a)]), n * g.uniform(.45, .85), 2 if g.random() < .4 else 1)
    return draw


# ------------------------------------------------------------ cards
def side_of(i, cards, wide, turn=.4, low=.04):
    """where card i of a tuft stands: (middle of its lower edge, half its width as a vector). The cards never go through each other: two that did are a cross for whoever looks down on them,
    and so are three, because the one that stands in line with the eye is not seen. They meet at their ends instead, two like an open book, three like the sides of a triangle that is as wide as the star would be"""
    n = max(cards, 3)
    wide = wide * np.sin(np.pi / n)
    a = 2 * np.pi * np.arange(cards) / n + turn
    out = np.stack([np.sin(a), 0 * a, -np.cos(a)], 1) * wide / np.tan(np.pi / n)
    return out[i] - out.mean(0) * .5 - [0, low, 0], np.array([np.cos(a[i]), 0, np.sin(a[i])]) * wide


class Cards:
    """flat pictures pinned to something"""

    def __init__(self):
        self.v, self.n, self.uv, self.c, self.t = [], [], [], [], []

    def add(self, at, right, up, box, face=None, col=(1, .5, 0, 1), top=None):
        """at: the middle of the lower edge (or of the upper one, when up points down); right, up: half its width and all its height"""
        k = sum(map(len, self.v))
        at, right, up = (np.asarray(x, float) for x in (at, right, up))
        v = np.stack([at - right, at + right, at + right + up, at - right + up])
        n = unit(np.cross(right, up)) if face is None else np.asarray(face, float)
        u0, v0, u1, v1 = box
        self.v.append(v)
        self.n.append(np.tile(n, (4, 1)) if n.ndim == 1 else n)
        self.uv.append(np.array([[u0, v1], [u1, v1], [u1, v0], [u0, v0]]))
        c = np.tile(np.asarray(col, float), (4, 1))
        if top is not None:
            c[2:] = top
        self.c.append(c)
        self.t.append(np.array([[0, 1, 2], [0, 2, 3]]) + k)

    def hang(self, at, right, down, box, face=None, col=(1, .2, 0, 1), top=None):
        """the same, but the picture's upper edge is at `at`"""
        u0, v0, u1, v1 = box
        self.add(at, right, down, (u0, v1, u1, v0), face, col, top)

    def got(self):
        return tuple(np.concatenate(x) for x in (self.v, self.n, self.uv, self.c, self.t))


# ------------------------------------------------------------ a spruce under half a winter of snow
def snow_spruce(seed, tall, wide=.17, bend=.10, gap=.34, twigs=None):
    """gives its skins from fine to plain, and the needles that hang out from under the snow. Lumpy and leaning, with dark green under every bough: never a smooth white cone"""
    g = np.random.default_rng(seed)
    a = g.random() * 2 * np.pi
    side = np.array([np.cos(a), 0, np.sin(a)])
    mid = lambda y: side * (bend * tall * (np.maximum(y / tall - .45, 0) / .55) ** 2.4) + np.array([0, 1, 0]) * y      # its tip bows under the weight
    r_at = lambda k: tall * wide * (np.maximum(1 - k, 0) ** .72 * (.62 + .38 * step(0, .16, k)) + .040)
    eggs, rims = [], []
    y, turn = .10 * tall, g.random() * 6
    while y < tall * .985:
        k = y / tall
        r = r_at(k) * g.uniform(.86, 1.12)
        n = 5 if k < .6 else 4 if k < .85 else 3
        turn += 1.1 + g.normal(0, .2)
        for i in range(n):
            if g.random() < .10:                                # a gap where the snow has slid off
                continue
            b = turn + 2 * np.pi * i / n + g.normal(0, .18)
            d = np.array([np.cos(b), 0, np.sin(b)])
            q = r * g.uniform(.80, 1.20)
            drop = .42 + .30 * (1 - k)
            out = unit(d - [0, drop, 0])
            c = mid(y) + out * q * .52
            ax = np.stack([out, np.cross([0, 1, 0], d), np.cross(out, np.cross([0, 1, 0], d))])
            fat = min(gap * g.uniform(.42, .66), q * .55)
            eggs.append((c, np.array([q * .62, q * g.uniform(.30, .42) + .03, fat]), ax))
            rims.append((mid(y), out, d, q, fat, k))
        y += gap * g.uniform(.85, 1.2) * (.50 + .72 * (1 - k))
    lumps = [(mid(tall * f) + g.normal(0, .015, 3), tall * (.019 - .013 * i / 4) * g.uniform(.8, 1.2)) for i, f in enumerate(np.linspace(.87, .955, 5))]      # never a ball on its tip: that reads as a head
    base = noise

    def f(p):
        o = seg(p, (0, -.3, 0), mid(tall * .5), .055 * tall ** .6, .035 * tall ** .6)
        o = smin(o, seg(p, mid(tall * .5), mid(tall * .985), .035 * tall ** .6, .055), .05)
        for c, r, ax in eggs:
            near = np.linalg.norm(p - c, axis=-1) < r[0] + .5
            if near.any():
                e = egg(p[near], c, r, ax)
                o[near] = smin(o[near], e, min(.085, r[0] * .22))
        for c, r in lumps:
            o = smin(o, np.linalg.norm(p - c, axis=-1) - r, .03)
        calm = 1 - .8 * step(.90, .96, p[..., 1] / tall)       # or it would cut the tip off
        return o + calm * (.035 * base(p, .42, seed, 2) + .012 * base(p, .13, seed + 4, 2))
    w = r_at(.1) * 1.35 + .3
    lean = mid(tall)[[0, 2]]
    lo, hi = np.array([min(0, lean[0]) - w, -.25, min(0, lean[1]) - w]), np.array([max(0, lean[0]) + w, tall * 1.02, max(0, lean[1]) + w])
    v, n, t = carve(f, lo, hi, max(.055, tall * .0115), .012)
    o = nooks(f, v, n, .8, 4)
    white = step(-.42, -.02, n[:, 1] + .30 * base(v, .3, seed + 9, 2) - .55 * step(.80, .97, v[:, 1] / tall) * step(-.1, .3, base(v, .22, seed + 12, 2))) * step(.03, .10, v[:, 1] / tall + .03 * base(v, .3, seed + 9, 2))
    c = np.stack([.45 + .55 * o, white, np.zeros(len(v)), np.ones(len(v))], 1)
    fringe = None
    if twigs:
        k = Cards()
        for m, out, d, q, fat, h in rims:
            for s in ((0., 1.), (-.75, .8), (.75, .8)):
                if g.random() < .16:
                    continue
                e = np.cross([0, 1, 0], d)
                foot = m + (out * .98 + e * s[0] * .42) * q * s[1] - np.array([0, fat * .35, 0])
                down = unit(out * .55 + d * .15 - np.array([0, .75, 0]) + e * s[0] * .25) * (.24 + .20 * (1 - h)) * g.uniform(.8, 1.25) * (tall / 6) ** .4
                right = unit(np.cross(down, d) + g.normal(0, .15, 3)) * np.linalg.norm(down) * .52
                k.hang(foot - down * .22, right, down, twigs[g.integers(len(twigs))], face=unit(d * .6 + [0, .5, 0]), col=(.75, .15, 0, 1), top=(.95, .7, 0, 1))
        fringe = k.got()
    return dict(f=f, v=v, n=n, c=c, t=t, fringe=fringe, tall=tall)


def finer_and_plainer(one, offs):
    """the same skin with fewer and fewer triangles"""
    return [thin_more(one['v'], one['n'], one['c'], one['t'], o) for o in offs]


# ------------------------------------------------------------ leaves cut out of scans
_leaves = {}


def _cut(src, folder, turn, least):
    import leaves
    if (folder, turn) not in _leaves:
        _leaves[folder, turn] = [m.resize((max(8, int(m.width * 200 / m.height)), 200), Image.BOX) for m in leaves.cut(src, folder, turn, least)]
    return _leaves[folder, turn]


def leaf_clump(src, folder, seed, dots=128, many=34, sat=.7, bright=(.5, .85), tint=(.92, 1., .7), size=.26, turn=0, spread=.36, least=.004):
    """the end of a bough with many leaves, seen from outside the crown"""
    import leaves
    g = np.random.default_rng(seed)
    all_ = _cut(src, folder, turn, least)
    k = 4
    im = Image.new('RGBA', (dots * k, dots * k))
    for i in range(many):
        a, r = g.random() * 2 * np.pi, (g.random() ** .6) * spread * (1 - .25 * i / many)
        foot = np.array([.5 + np.cos(a) * r, .5 - np.sin(a) * r * .92]) * dots * k
        leaf = leaves.tone(all_[g.integers(len(all_))], sat, bright[0] + (bright[1] - bright[0]) * (i / many) * g.uniform(.7, 1.1), tint)
        leaves.lay(im, leaf, foot, a + g.normal(0, .7), dots * k * size * g.uniform(.75, 1.15))
    a = np.asarray(im, float)
    q = np.concatenate([a[..., :3] * a[..., 3:] / 255, a[..., 3:]], -1).reshape(dots, k, dots, k, 4).mean((1, 3))
    hard = q[..., 3] > 100
    return np.dstack([np.where(hard[..., None], np.clip(q[..., :3] / np.maximum(q[..., 3:], 1) * 255, 0, 255), 0), hard * 255]).astype(np.uint8)


def spruce_bough(tones, wood=(62, 48, 38), light=None):
    """one whole bough from above, stem at the lower edge, wide in the middle"""
    def draw(d, n, g):
        for y in range(n - 2, int(n * .06), -3):
            k = 1 - y / n
            reach = n * .46 * np.sin(min(k * 1.25 + .16, 1) * np.pi) ** .8 * g.uniform(.72, 1.08)
            for q in (-1, 1):
                p = np.array([n * .5, float(y)])
                for i in range(int(reach / 2.2)):
                    v = np.array([q * 2.2, -1.25 - .5 * k])
                    t = np.array(tones[g.integers(len(tones))], float) * (.72 + .6 * i / max(reach / 2.2, 1))
                    for s in (-1, 1):
                        _line(d, p, p + np.array([q * g.uniform(1, 3), s * g.uniform(2.4, 4.6) - 1.4]), np.clip(t * g.uniform(.8, 1.2), 0, 255))
                    p = p + v
        _line(d, (n * .5, n - 1), (n * .5, n * .1), wood, 2)
    return draw


def flowers(heads, stem, leaf, tall=.8, many=9, kind='daisy'):
    """meadow flowers a few dots big. Round heads or umbels, never four or five petals"""
    def draw(d, n, g):
        for i in range(many * 2):
            x = n * (.5 + g.normal(0, .17))
            _line(d, (x, n - 1), (x + g.normal(0, 9), n * (1 - tall * g.uniform(.25, .6))), np.array(leaf) * g.uniform(.7, 1.15), 2)
        for i in range(many):
            x = n * (.5 + g.normal(0, .16))
            h = n * tall * g.uniform(.55, 1)
            e = np.array([x + g.normal(0, .08) * n, n - h])
            m = (np.array([x, n - 1]) + e) / 2 + [g.normal(0, 3), 0]
            _line(d, (x, n - 1), m, stem, 2)
            _line(d, m, e, stem, 2)
            c = np.array(heads[g.integers(len(heads))], float)
            if kind == 'umbel':
                w = n * .085 * g.uniform(.8, 1.3)
                for k in range(22):
                    q = e + [g.uniform(-w, w), -abs(g.normal(0, 2.2))]
                    d.ellipse([q[0] - 1.5, q[1] - 1.2, q[0] + 1.5, q[1] + 1.2], fill=tuple(int(v) for v in np.clip(c * g.uniform(.82, 1.05), 0, 255)) + (255,))
            elif kind == 'spike':
                for k in range(16):
                    q = e + [g.normal(0, 1.9 * (1 - k / 22)), k * 2.0 - 6]
                    d.ellipse([q[0] - 2, q[1] - 1.6, q[0] + 2, q[1] + 1.6], fill=tuple(int(v) for v in np.clip(c * g.uniform(.72, 1.1), 0, 255)) + (255,))
            else:
                r = n * .034 * g.uniform(.8, 1.25)
                d.ellipse([e[0] - r * 1.25, e[1] - r * .85, e[0] + r * 1.25, e[1] + r * .85], fill=tuple(int(v) for v in c) + (255,))
                d.ellipse([e[0] - r * .5, e[1] - r * .4, e[0] + r * .5, e[1] + r * .3], fill=tuple(int(v) for v in c * .74) + (255,))
    return draw


# ------------------------------------------------------------ trees with leaves
def leafy_tree(seed, tall, wide, boxes, trunk=.42, lumps=17, cards=15, card=1.7, fork=.30, flat=.62):
    """a big old tree that stands alone: a crooked trunk with a few strong arms (carved) and leaves in round heaps at their ends. Gives trunk and leaves"""
    g = np.random.default_rng(seed)
    foot = np.zeros(3)
    k0 = np.array([g.normal(0, .25), tall * fork, g.normal(0, .25)])
    sticks = [((0, -.5, 0), k0, trunk * 1.25, trunk * .80)]
    for i in range(6):                                         # roots
        a = 2 * np.pi * (i + g.random() * .6) / 6
        sticks.append(((np.cos(a) * trunk * 2.1, -.25, np.sin(a) * trunk * 2.1), (0, trunk * 1.9, 0), trunk * .16, trunk * .62))
    heaps = []
    mid = np.array([0, tall * .62, 0])
    for i in range(lumps):                                     # heaps over the whole crown, evenly (a sunflower's spiral)
        y = 1 - 1.62 * (i + .5) / lumps
        r = np.sqrt(max(1 - y * y, 0))
        a = i * 2.39996 + g.normal(0, .25)
        c = mid + np.array([np.cos(a) * r * wide * .5 * .74, y * tall * .38 * .80, np.sin(a) * r * wide * .5 * .74]) * g.uniform(.86, 1.10)
        heaps.append((c, wide * g.uniform(.150, .205)))
    for i in range(7):
        c, r = heaps[(i * 2 + 1) % lumps]
        b = k0 + (c - k0) * .5 + np.array([0, -.25 - .4 * g.random(), 0])
        sticks.append((k0 - [0, .35, 0], b, trunk * .52, trunk * .30))
        sticks.append((b, c, trunk * .30, trunk * .10))

    def f(p):
        o = np.full(p.shape[:-1], 9.)
        for a, b, ra, rb in sticks:
            o = smin(o, seg(p, a, b, ra, rb), trunk * .28)
        q = np.concatenate([p[..., :1], p[..., 1:2] * .22, p[..., 2:]], -1)
        return o + trunk * .16 * noise(q, trunk * .9, seed, 2, kind='lump')
    lo = np.array([-wide * .42, -.4, -wide * .42])
    v, n, t = carve(f, lo, [wide * .42, tall * .92, wide * .42], max(trunk * .22, .05), trunk * .045)
    c = np.stack([.55 + .45 * step(.2, 1.2, v[:, 1]), step(.25, .75, n[:, 1] + .3 * noise(v, .5, seed, 2)) * step(tall * .5, .4, v[:, 1]) * .8, 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    k = Cards()
    for c0, r in heaps:
        for j in range(cards):
            y = 1 - 1.75 * (j + .5) / cards
            a = j * 2.39996 + g.random() * .5
            q = np.sqrt(max(1 - y * y, 0))
            d = np.array([np.cos(a) * q, y, np.sin(a) * q])
            at = c0 + d * r * np.array([1, flat, 1]) * g.uniform(.72, 1.05)
            out = unit(d + (at - mid) / wide * 1.2)
            e = unit(np.cross(out, g.normal(0, 1, 3)))
            w = np.cross(out, e)
            tip = g.normal(0, .35)
            e, w = unit(e + out * tip), w
            s = card * g.uniform(.75, 1.15) * .5
            deep = np.clip(np.linalg.norm((at - mid) / [wide * .5, tall * .38, wide * .5]), 0, 1)
            open_ = np.clip(.30 + .62 * deep ** 1.5 + .22 * d[1], .18, 1)
            k.add(at - w * s, e * s, w * s * 2, boxes[g.integers(len(boxes))], face=unit(out + [0, .35, 0]), col=(open_, .5, 0, 1))
    return dict(v=v, n=n, c=c, t=t, uv=np.stack([np.arctan2(v[:, 0], v[:, 2]) / np.pi * max(1, round(trunk * 3.2)) * .5, v[:, 1] * .5], 1), leaves=k.got(), f=f)


def fewer_cards(leaves, part, bigger, seed=1):
    """some of the cards, each larger"""
    v, n, uv, c, t = leaves
    g = np.random.default_rng(seed)
    keep = np.nonzero(g.random(len(v) // 4) < part)[0]
    q = v.reshape(-1, 4, 3)[keep]
    q = q.mean(1, keepdims=True) + (q - q.mean(1, keepdims=True)) * bigger
    pick = lambda x: x.reshape(-1, 4, x.shape[-1])[keep].reshape(-1, x.shape[-1])
    m = len(keep)
    t = np.array([[0, 1, 2], [0, 2, 3]])[None] + np.arange(m)[:, None, None] * 4
    return q.reshape(-1, 3), pick(n), pick(uv), pick(c), t.reshape(-1, 3)


def green_spruce(seed, tall, wide, bough, rows=17, each=6):
    """a slim mountain spruce: boughs in rings that hang and turn up again at their ends"""
    g = np.random.default_rng(seed)
    k = Cards()
    turn = 0
    for i in range(rows):
        h = (i + .5) / rows
        y = tall * (.10 + .88 * h ** .92)
        r = tall * wide * ((1 - h) ** .85 + .06) * g.uniform(.86, 1.12)
        turn += .9
        n = each if h < .75 else max(each - 2, 3)
        for j in range(n):
            a = turn + 2 * np.pi * j / n + g.normal(0, .16)
            d = np.array([np.cos(a), 0, np.sin(a)])
            e = np.cross([0, 1, 0], d)
            drop = .55 - .75 * h + g.normal(0, .06)
            way = unit(d - [0, drop, 0])
            w = r * g.uniform(.42, .56)
            roll = g.normal(0, .3)
            right = unit(e + np.cross(way, e) * roll) * w
            k.add([0, y, 0], right, way * r * g.uniform(.95, 1.15), bough[g.integers(len(bough))], face=unit(d * .7 + [0, .75, 0]), col=(.42 + .2 * h, .1, 0, 1), top=(1, .5, 0, 1))
    a = np.linspace(0, 2 * np.pi, 7)[:-1]
    ring = np.stack([np.cos(a), 0 * a, np.sin(a)], 1)
    r0 = tall * .016 + .05
    v = np.concatenate([ring * r0 + [0, -.4, 0], ring * r0 * .3 + [0, tall * .9, 0]])
    t = np.concatenate([[[i, (i + 1) % 6 + 6, (i + 1) % 6], [i, i + 6, (i + 1) % 6 + 6]] for i in range(6)])
    return dict(v=v, n=np.concatenate([ring, ring]), t=t, c=np.tile([.6, 0, 0, 1.], (12, 1)), uv=np.concatenate([np.stack([a / np.pi, 0 * a], 1), np.stack([a / np.pi, 0 * a + tall * .5], 1)]), leaves=k.got())

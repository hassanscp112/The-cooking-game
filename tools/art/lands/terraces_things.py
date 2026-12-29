"""What stands on the rice terraces: bamboo, trees, young rice, tea in rounded rows, silver grass, stones and the houses with roofs like mushrooms."""
import hashlib
import inspect
import os

import numpy as np
from scipy import ndimage

import landkit as kit
from landbuild import clump, sprite
from landkit import NEAR, at, carve, nooks, noise, smin, step, strew, table, thin_more, unit
import plants
from plants import Cards, Sheet, fewer_cards, grass_tuft, green_spruce, leaf_clump, leafy_tree, seg, spruce_bough
from terraces_fields import _no_long, _plain, rings_of

SCANS = '/mnt/project-files/cc0/scans'
CACHE = os.environ.get('LANDS_CACHE', '/tmp/lands_cache')


def kept(what, make, *of):
    """what `make` gives, from the last time if nothing that goes into it has changed: trees take a minute, everything else half a minute. of: the functions it uses"""
    h = hashlib.sha1((repr(what) + ''.join(inspect.getsource(f) for f in (*of, sprite))).encode())
    for f in ('plants.py', 'landkit.py'):
        h.update(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), f), 'rb').read())
    f = os.path.join(CACHE, 'terraces_%s.npy' % h.hexdigest()[:20])
    if not os.path.exists(f):
        os.makedirs(CACHE, exist_ok=True)
        o = np.empty(1, object)
        o[0] = make()
        np.save(f + '.tmp.npy', o, allow_pickle=True)
        os.replace(f + '.tmp.npy', f)
    return np.load(f, allow_pickle=True)[0]


class Listens:
    """stands in for the land while something is made, and writes down which shapes it gets"""

    def __init__(self):
        self.said = []

    def shape(self, *a, **k):
        self.said.append((a, k))


def again(land, what, make, *of):
    """make(land), but from the last time where it can be. Gives what make gives"""
    def once():
        l = Listens()
        o = make(l)
        return l.said, o
    said, o = kept(what, once, *of)
    for a, k in said:
        land.shape(*a, **k)
    return o


# ------------------------------------------------------------ small pictures
def _blade(d, a, way, long, wide, tone):
    """one narrow leaf with a point"""
    w = unit(np.asarray(way, float))
    s = np.array([-w[1], w[0]])
    a = np.asarray(a, float)
    m, e = a + w * long * .38, a + w * long
    d.polygon([tuple(a), tuple(m + s * wide / 2), tuple(e), tuple(m - s * wide / 2)], fill=tuple(int(np.clip(v, 0, 255)) for v in tone) + (255,))


def bamboo_spray(tones, wood, many=96):
    """a thin twig that hangs, with bunches of narrow leaves, from the upper left corner to the lower right"""
    def draw(d, n, g):
        p, v = np.array([n * .04, n * .10]), unit(np.array([1., .10]))
        pts = [p]
        while len(pts) < 40:
            v = unit(v + [-.012, .030])
            p = p + v * n * .030
            pts.append(p)
        pts = [q for q in pts if q[0] < n * .97 and q[1] < n * .80]
        for a, b in zip(pts[:-1], pts[1:]):
            d.line([tuple(a), tuple(b)], fill=wood + (255,), width=2)
        for i in range(many):
            q = pts[int(len(pts) * (.12 + .88 * (i * .618 % 1)))] + g.normal(0, n * .042, 2)
            a = g.normal(1.25, .42)
            _blade(d, q, (np.cos(a), np.sin(a)), n * g.uniform(.10, .19), n * g.uniform(.020, .030), np.array(tones[g.integers(len(tones))]) * g.uniform(.75, 1.15))
    return draw


def plume(stalk, silver, leaf, many=7):
    """silver grass: long bent leaves and feathers over them that lean one way"""
    def draw(d, n, g):
        for _ in range(34):
            a = g.normal(0, .42)
            p, v = np.array([n * (.5 + g.normal(0, .05)), n - 1.]), np.array([np.sin(a), -np.cos(a)])
            for k in range(int(g.uniform(8, 17))):
                q = p + v * n * .040
                d.line([tuple(p), tuple(q)], fill=tuple(int(c) for c in np.array(leaf) * g.uniform(.7, 1.15)) + (255,), width=2 if k < 6 else 1)
                p, v = q, unit(v + [np.sign(a) * .045, .050])
        for i in range(many):
            a = -.55 + 1.1 * (i + .5) / many + g.normal(0, .05)
            p, v = np.array([n * (.5 + a * .1), n - 1.]), np.array([np.sin(a * .8), -np.cos(a * .8)])
            long = g.uniform(.44, .66) * n
            s = 0
            while s < long:
                q = p + v * 3
                d.line([tuple(p), tuple(q)], fill=stalk + (255,), width=1)
                p, s, v = q, s + 3, unit(v + [.004, 0])
            v, path = unit(np.array([.10 + a * .5, -1.])), [p]     # the feather: slim, bowed to one side, with a loose tip
            for k in range(int(g.uniform(20, 26))):
                p = p + v * n * .0125
                v = unit(v + [.030 + .0016 * k, .0030 * k])
                path.append(p)
            for k in range(len(path) - 1):
                t = k / (len(path) - 1)
                fat = n * .017 * np.sin(np.pi * min(t * 1.25 + .10, 1.) ** .8) + .6
                side = np.array([-(path[k + 1] - path[k])[1], (path[k + 1] - path[k])[0]]) / (n * .0125)
                for s_ in (-1, 1):
                    e = path[k] + side * fat * s_ + (path[k + 1] - path[k]) * 1.6
                    d.line([tuple(path[k]), tuple(e)], fill=tuple(int(np.clip(c, 0, 255)) for c in np.array(silver) * (.82 + .22 * s_) * g.uniform(.86, 1.12)) + (255,), width=1)
    return draw


def sheet_of():
    s = Sheet(4, 4, seed=8)
    s.paste(0, 0, leaf_clump(SCANS, 'leaves_oak-green', 1, many=34, sat=.50, bright=(.24, .56), tint=(.92, 1., .66), size=.25))
    s.paste(1, 0, leaf_clump(SCANS, 'leaves_beech', 2, many=38, sat=.44, bright=(.28, .60), tint=(.90, 1., .62), size=.22))
    tones = [(92, 104, 52), (76, 90, 46), (108, 116, 60), (62, 78, 42), (122, 124, 70), (84, 98, 58)]
    s.cell(2, 0, bamboo_spray(tones, (96, 92, 58)))
    s.cell(3, 0, bamboo_spray(tones[1:] + [(134, 126, 78)], (104, 96, 62), 80))
    s.cell(0, 1, grass_tuft([(92, 118, 44), (76, 102, 40), (108, 130, 54), (84, 108, 46)], 11, .92, .20))
    s.cell(1, 1, grass_tuft([(70, 86, 42), (58, 74, 36), (82, 96, 48), (94, 100, 54)], 58, .96, .28, heads=[(124, 114, 68), (110, 102, 62)]))
    s.cell(2, 1, grass_tuft([(74, 90, 44), (60, 76, 38), (90, 100, 50), (106, 108, 62)], 44, .80, .40))
    s.cell(3, 1, grass_tuft([(98, 100, 58), (80, 84, 48), (118, 114, 70), (70, 80, 44)], 38, .95, .30, heads=[(150, 134, 96), (134, 118, 84)]))
    import leaves
    fronds = leaves.cut(SCANS, 'plant_fern', 0, .008)

    def fern(im, n, g):
        from PIL import Image
        for i in range(9):
            a = -1.15 + 2.3 * i / 8 + g.normal(0, .08)
            f = leaves.tone(fronds[g.integers(len(fronds))], .62, g.uniform(.42, .72), (.95, 1., .72))
            h = int(n * g.uniform(.62, .86))
            f = f.resize((max(int(f.width * h / f.height * 1.25), 6), h), Image.BOX)
            big = Image.new('RGBA', (n * 2, n * 2))
            big.alpha_composite(f, (n - f.width // 2, n - h))
            big = big.rotate(-np.degrees(a), center=(n, n), resample=Image.NEAREST)
            im.alpha_composite(big.crop((n // 2, 0, n // 2 + n, n)))
    from PIL import Image
    im = Image.new('RGBA', (128, 128))
    fern(im, 128, s.g)
    a = np.asarray(im).copy()
    a[..., 3] = 255 * (a[..., 3] > 90)
    s.paste(0, 2, a)
    s.cell(1, 2, plume((98, 90, 58), (128, 115, 94), (78, 86, 48), 7))

    def sprig(d, n, g):
        for i in range(40):
            a = g.normal(0, .95)
            _blade(d, (n * (.5 + g.normal(0, .15)), n * g.uniform(.45, .98)), (np.sin(a), -np.cos(a)), n * g.uniform(.20, .36), n * .10, np.array([(58, 74, 34), (48, 62, 30), (72, 88, 40), (98, 112, 50)][g.integers(4)]) * g.uniform(.8, 1.15))
    s.cell(2, 2, sprig)
    s.cell(3, 2, spruce_bough([(46, 60, 38), (38, 50, 34), (58, 72, 44), (32, 44, 30)]))
    s.cell(0, 3, grass_tuft([(98, 104, 58), (84, 92, 50), (114, 114, 68)], 16, .98, .12, heads=[(104, 80, 54), (118, 92, 62)], wide=2))
    s.cell(1, 3, plume((98, 90, 58), (128, 115, 94), (78, 86, 48), 0))      # the leaves of the silver grass without its feathers
    return s


# ------------------------------------------------------------ bamboo
def bamboo(seed, culms, tall, wide, boxes, lean=(.55, -.25), sides=5, each=15, parts=10):
    """a stand of bamboo: poles that rise straight and bow under their own leaves, all more or less the same way, so that they never cross. Gives poles and leaves"""
    g = np.random.default_rng(seed)
    V, NN, UV, C, T, k0 = [], [], [], [], [], 0
    k = Cards()
    lean = np.array([lean[0], 0, lean[1]])
    for i in range(culms):
        a, r = i * 2.39996, wide * np.sqrt((i + .4) / culms)
        foot = np.array([np.cos(a) * r, 0, np.sin(a) * r])
        h = tall * g.uniform(.78, 1.08)
        bow = (lean * g.uniform(.8, 1.2) + foot / max(wide, .1) * .38) * tall * .30
        line = lambda t: foot + np.array([0, h, 0]) * (t - .10 * t ** 4)[..., None] + bow * (t ** 2.6)[..., None]
        t = np.linspace(0, 1, parts + 1) ** .78                # it bends at its top, there the pieces are shorter
        p = line(t)
        p[0, 1] = -.25
        fat = .058 * (h / 10) * (1 - .82 * t ** 1.3)
        ring = np.arange(sides) / sides * 2 * np.pi
        for j in range(parts + 1):
            n = np.stack([np.cos(ring), 0 * ring, np.sin(ring)], 1)
            V.append(p[j] + n * fat[j])
            NN.append(n)
            UV.append(np.stack([ring / (2 * np.pi) * .25 + i * .25, np.full(sides, (t[j] * h) * .5 + i * .37)], 1))
            C.append(np.tile([.50 + .50 * t[j] if culms > 3 else .8, 0, 0, 1.], (sides, 1)))
        b = np.arange(parts * sides).reshape(parts, sides)
        e = np.roll(b, -1, 1)
        T += [np.stack([b, b + sides, e], -1).reshape(-1, 3) + k0, np.stack([e, b + sides, e + sides], -1).reshape(-1, 3) + k0]
        k0 += (parts + 1) * sides
        for j in range(each):
            q = .36 + .64 * ((j + .5) / each) ** .85
            a = j * 2.39996 + i + g.normal(0, .3)
            out = np.array([np.cos(a), 0, np.sin(a)]) + lean * .5
            out = unit(out)
            s = (1.55 - .75 * q) * g.uniform(.8, 1.2) * (tall / 10) ** .5
            side = np.cross([0, 1, 0], out)
            down = unit(np.array([0, -1, 0]) + out * .20 + side * g.normal(0, .35)) * s
            c = line(np.array(q))
            open_ = np.clip(.35 + .6 * q + .1 * g.normal(), .25, 1)
            # its left upper corner sits on the pole
            k.hang(c + out * s * .5 + [0, s * .12, 0], out * s * .5, down, boxes[g.integers(len(boxes))], face=unit(out * .5 + [0, .8, 0]), col=(open_ * .85, .9 * q, 0, 1), top=(open_, 1., 0, 1))
    return dict(v=np.concatenate(V), n=np.concatenate(NN), uv=np.concatenate(UV), c=np.concatenate(C), t=np.concatenate(T), leaves=k.got())


sheet_parts = (sheet_of, bamboo_spray, _blade)            # the far picture of a tree shows its leaves


class Growth:
    """keeps the pictures for far away and how big each tree is"""

    def __init__(self, land):
        self.land = land
        self.sheet = kept('sheet', sheet_of, sheet_of, bamboo_spray, plume, _blade)
        self.pic = self.sheet.done()
        land.picture('plants.png', self.pic, True)
        self.pics, self.sizes, self.names = [], [], []

    def tree(self, name, make, few=None, bigger=1.5, paint='bark', off=.10, plain=None, turn=.5):
        """trunk and leaves in two finenesses, and its picture. make: a function and what it wants. plain: the same for a second, simpler one, instead of the thinned out first"""
        say = lambda m: m and (m[0].__name__,) + tuple(m[1:])
        pic, big = again(self.land, (name, say(make), few, bigger, paint, off, say(plain), turn), lambda land: self._tree(land, name, make[0](*make[1:]), few, bigger, paint, off, plain and plain[0](*plain[1:]), turn), Growth._tree, make[0], *sheet_parts)
        self.pics.append(pic)
        self.sizes.append(big)
        self.names.append(name)

    def _tree(self, land, name, one, few, bigger, paint, off, plain, turn):
        lv, ln, luv, lc, lt = one['leaves']
        if plain is None:
            t0, v0, n0, c0, u0 = kit.thin.used(kit.thin.thinner(one['v'], one['uv'], one['c'], one['t'], off * .22, crumbs=True), one['v'], one['n'], one['c'], one['uv'])
        else:
            t0, v0, n0, c0, u0 = one['t'], one['v'], one['n'], one['c'], one['uv']
        land.shape(name + '_0', v0, n0, t0, paint, c0, u0, kind=True)
        land.shape(name + '_l0', lv, ln, lt, 'leaves', lc, luv, kind=True)
        if plain is not None:
            land.shape(name + '_1', plain['v'], plain['n'], plain['t'], paint, plain['c'], plain['uv'], kind=True)
            pv, pn, pu, pc, pt = plain['leaves']
        else:
            t1, v1, n1, c1, u1 = kit.thin.used(kit.thin.thinner(one['v'], one['uv'], one['c'], one['t'], off, crumbs=True), one['v'], one['n'], one['c'], one['uv'])
            land.shape(name + '_1', v1, n1, t1, paint, c1, u1, kind=True)
            pv, pn, pu, pc, pt = fewer_cards(one['leaves'], few, bigger)
        land.shape(name + '_l1', pv, pn, pt, 'leaves', pc, pu, kind=True)
        mid = lv[:, [0, 2]].mean(0)
        big = max(lv[:, 1].max(), np.abs(lv[:, [0, 2]] - mid).max() * 2)
        o = np.array([mid[0], 0, mid[1]])
        return sprite([((one['v'] - o) / big, one['n'], one['t'], np.full(len(one['v']), .02)), ((lv - o) / big, ln, lt, lc[:, 0] * .9 + .1, luv)], turn, 128, self.pic), big

    def picture(self):
        n = len(self.pics)
        self.pics += [clump(self.pics[:n], 1, 9, .56), clump(self.pics[:n], 2, 11, .54), clump(self.pics[2:n], 3, 8, .6)][:8 - n]
        while len(self.pics) < 8:
            self.pics.append(self.pics[-1])
        self.land.picture('trees.png', np.concatenate([np.concatenate(self.pics[:4], 1), np.concatenate(self.pics[4:8], 1)], 0), True)

    def tuft(self, name, boxes, wide, tall, cards=2, low=.42, paint='grass'):
        k = Cards()
        for i in range(cards):
            foot, half = plants.side_of(i, cards, wide * 1.12)   # never through each other: that is a cross from above
            k.add(foot, half, np.array([foot[0] * .4, tall, foot[2] * .4]), boxes[i % len(boxes)], face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
        v, n, uv, c, t = k.got()
        self.land.shape(name, v, n, t, paint, c, uv, kind=True)

    def patch(self, name, box, gap, many, wide, tall, seed, jitter=.05, both=False):
        """a few plants of a row field on one piece, so that a hundred plants are three things to draw"""
        g = np.random.default_rng(seed)
        k = Cards()
        for i in range(many[0]):
            for j in range(many[1]):
                x, z = (i + .5 - many[0] / 2) * gap[0] + g.normal(0, jitter), (j + .5 - many[1] / 2) * gap[1] + g.normal(0, jitter)
                a0 = g.random() * np.pi
                for o in range(3 if both else 1):
                    foot, half = plants.side_of(o, 3, wide, a0) if both else (np.array([0, -.05, 0]), np.array([np.cos(a0), 0, np.sin(a0)]) * wide)
                    k.add(foot + [x, 0, z], half, (g.normal(0, .04), tall * g.uniform(.8, 1.2), g.normal(0, .04)), box, face=(0, 1, 0), col=(.6, 0, 0, 1), top=(1, 1, 1, 1))
        v, n, uv, c, t = k.got()
        self.land.shape(name, v, n, t, 'grass', c, uv, kind=True)


# ------------------------------------------------------------ tea
def tea_rows(ground, inside, round_, close, gap=1.72, coarse=False):
    """rounded hedges that run round a hill. inside: metres into the garden, round_: a table whose lines of the same height the rows follow (about 1 for every metre)"""
    V, C, T, B, k0 = [], [], [], [], 0
    lines = []
    for h in np.arange(round_[inside > 0].min(), round_[inside > 0].max(), gap):
        for c in rings_of(round_, h):
            on = at(inside, c, NEAR) > .4
            if on.sum() < 6:
                continue
            if on.all():
                c = np.roll(c[:-1], 7, 0)
                on = on[:-1]
            s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(c, axis=0), axis=1))])
            ang = np.arctan2(c[:, 1], c[:, 0])
            on &= (s / 27. + h * .131) % 1 > .055                # gaps to walk through
            on[1:] &= np.diff(s) < 3
            lab, many = ndimage.label(on)
            for i in range(1, many + 1):
                p = c[lab == i]
                if len(p) < 6:
                    continue
                d = at(close, p, NEAR)
                if d.min() < 80 and not coarse:                   # a soft line, bent evenly
                    p = ndimage.gaussian_filter1d(p, 2.2, axis=0, mode='nearest')
                    r = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
                    e = np.linspace(0, r[-1], max(int(r[-1] / np.clip(d.min() * .035, .8, 1.5)), 4))
                    lines.append(np.stack([np.interp(e, r, p[:, 0]), np.interp(e, r, p[:, 1])], 1))
                    continue
                p = p[_plain(p, np.full(len(p), .30) if coarse else .05 + .004 * d)]
                lines.append(_no_long(p, 9. * np.ones(len(p)) if coarse else np.clip(d.min() * .05, 1.1, 3.4) * np.ones(len(p))))
    for p in lines:
        d = at(close, p, NEAR).min()
        e = unit(np.gradient(p, axis=0))
        q = np.stack([-e[:, 1], e[:, 0]], 1)
        full = np.array([(-.60, -.15), (-.66, .30), (-.44, .66), (-.08, .78), (.36, .70), (.66, .34), (.60, -.15)]) if d < 34 else np.array([(-.62, -.15), (-.60, .40), (-.16, .76), (.44, .66), (.62, -.15)])
        if coarse:
            full = np.array([(-.62, -.15), (-.48, .62), (.42, .74), (.62, -.15)])
        m = len(full)
        y = at(ground, p, NEAR)
        end = np.ones(len(p))
        end[[0, -1]] = .30
        if len(p) > 6 and not coarse:
            end[[1, -2]] = .80
        a = noise(p, 2.2, 81, 2)
        prof = full[None] * np.stack([1 + .20 * a, 1 + .24 * noise(p, 1.6, 82, 2)], -1)[:, None] * end[:, None, None]
        if d < 80 and not coarse:                             # bushes side by side, not one long roll
            r = np.arange(len(p))[:, None] * 1.9 + np.arange(m)[None] * 2.7 + 40 * p[:1, :1]
            prof = prof * (1 + .11 * np.stack([noise(np.stack([r, r * 0 + 3.1 * k_], -1), 2.1, 83, 1) for k_ in (1, 2)], -1))
        v = np.empty((len(p), m, 3))
        v[..., 0] = p[:, None, 0] + q[:, None, 0] * prof[..., 0]
        v[..., 2] = p[:, None, 1] + q[:, None, 1] * prof[..., 0]
        v[..., 1] = y[:, None] + prof[..., 1]
        i = np.arange((len(p) - 1) * m).reshape(-1, m)[:, :-1].ravel()
        t = np.concatenate([np.stack([i, i + 1, i + m + 1], 1), np.stack([i, i + m + 1, i + m], 1)])
        for b in (0, len(p) - 1):                              # its ends are round, too
            t = np.concatenate([t, [[b * m, b * m + j, b * m + j + 1] if b else [b * m, b * m + j + 1, b * m + j] for j in range(1, m - 1)]])
        w = np.cross(v.reshape(-1, 3)[t[:, 1]] - v.reshape(-1, 3)[t[:, 0]], v.reshape(-1, 3)[t[:, 2]] - v.reshape(-1, 3)[t[:, 0]])
        if w[:(len(p) - 1) * (m - 1) * 2, 1].sum() < 0:
            t = t[:, ::-1]
        V.append(v.reshape(-1, 3))
        hh = np.clip(full[:, 1] / .75, 0, 1)
        C.append(np.stack([np.tile(.22 + .78 * hh ** 1.3, len(p)), 0 * np.tile(hh, len(p)), 0 * np.tile(hh, len(p)), np.clip(np.tile(full[:, 1], len(p)), 0, 24) / 24], 1))
        T.append(t + k0)
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]) + k0 * .37
        round__ = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(full, axis=0), axis=1))])
        B.append(np.stack([np.repeat(run, m), np.tile(round__, len(p))], 1) / 1.15)
        k0 += len(p) * m
    v, t = np.concatenate(V), np.concatenate(T)
    n = np.zeros_like(v)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    for i in range(3):
        np.add.at(n, t[:, i], w)
    return v, unit(n), np.concatenate(C), t, np.concatenate(B), lines


# ------------------------------------------------------------ houses
def _box(p, c, r, soft):
    k = np.abs(p - np.asarray(c)) - (np.asarray(r) - soft)
    return np.linalg.norm(np.maximum(k, 0), axis=-1) + np.minimum(k.max(-1), 0) - soft


def house(land, name, *a):
    return again(land, ('house', name) + a, lambda l: _house(l, name, *a), _house, _box)


def stones(land):
    again(land, 'stones', _stones, _stones)


def _house(land, name, seed, wide=2.5, deep=2.0, tall=2.35, up=3.0):
    """walls of rammed earth on a foot of stones, and a roof of thatch as thick as an arm is long, round like the hat of a mushroom.
    A door of planks and a small window with upright bars and a light behind. The front looks to +z"""
    g = np.random.default_rng(seed)
    door, win = -.75, 1.05

    def walls(p):
        k = 1 - .035 * np.clip(p[..., 1], 0, 4)
        q = p / np.stack([k, np.ones_like(k), k], -1)
        o = _box(q, (0, tall / 2 - .2, 0), (wide, tall / 2 + .45, deep), .16)
        foot = _box(p, (0, .05, 0), (wide + .14, .62, deep + .14), .14) + .045 * noise(p, .42, seed + 2, 2, kind='lump')
        o = smin(o + .035 * noise(p, .9, seed, 3) + .012 * noise(p, .2, seed + 1, 2), foot, .05)
        o = np.maximum(o, -_box(p, (door, .92, deep), (.46, .98, .34), .05))
        return np.maximum(o, -_box(p, (win, 1.42, deep), (.36, .31, .34), .04))

    def roof(p):
        y0, y1 = tall - .42, tall + up
        t = np.clip((p[..., 1] - y0) / (y1 - y0), 0, 1.0)
        s = np.sqrt(np.clip(1 - t ** 1.7, 0, 1))
        hx, hz = .62 + (wide + .28) * s, .10 + (deep + .62) * s
        r = np.minimum(hx, hz) * .62
        k = np.stack([np.abs(p[..., 0]) - hx + r, np.abs(p[..., 2]) - hz + r], -1)
        o = (np.linalg.norm(np.maximum(k, 0), axis=-1) + np.minimum(k.max(-1), 0) - r) * .74
        y = p[..., 1] + .10 * noise(p * [1, 0, 1], 1.3, seed + 5, 2)
        lay = (y - y0) / .74
        o = o + .045 * (lay - np.floor(lay)) - .02             # laid in rows, each over the one under it
        o = o + .030 * noise(p * [1, .22, 1], .16, seed + 6, 2) + .07 * noise(p, 1.1, seed + 7, 2)
        droop = y0 + .16 * noise(p * [1, 0, 1], .8, seed + 8, 2)
        o = np.maximum(o, droop - p[..., 1])
        o = np.maximum(o, p[..., 1] - y1 + .02)
        return np.maximum(o, -_box(p, (0, y0, 0), (wide + .1, .46, deep + .1), .1))      # hollow over the walls
    for part, f, lo, hi, paint in (('w', walls, (-wide - .5, -.6, -deep - .5), (wide + .5, tall + .5, deep + .5), 'house'), ('r', roof, (-wide - 1.2, tall - .8, -deep - 1.4), (wide + 1.2, tall + up + .3, deep + 1.4), 'thatch')):
        v, n, t = carve(f, lo, hi, .085, .014)
        o = nooks(f, v, n, .9, 4)
        if part == 'w':
            under = step(tall - 1.0, tall - .3, v[:, 1])
            c = np.stack([(.30 + .70 * o) * (1 - .55 * under), step(.62, .50, v[:, 1] + .08 * noise(v, .7, seed + 3, 2)), 0 * o, 0 * o + 1], 1)
        else:
            moss = step(.55, .95, n[:, 1] + .5 * noise(v, .9, seed + 9, 3)) * .8
            c = np.stack([.30 + .70 * o, moss, 0 * o, 0 * o + 1], 1)
        for j, off in enumerate((.018, .09)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            uv = None
            if part == 'r':                                    # the straw runs down the roof on every side
                a = np.arctan2(v2[:, 0] / wide, v2[:, 2] / deep) / (2 * np.pi)
                b = a[t2]
                over = (b.max(1) - b.min(1)) > .5              # where the round closes, corners are needed twice
                more, back = np.unique(t2[over][b[over] < 0], return_inverse=True)
                t2 = t2.copy()
                k = t2[over]
                k[b[over] < 0] = back.ravel() + len(v2)
                t2[over] = k
                v2, n2, c2, a = np.concatenate([v2, v2[more]]), np.concatenate([n2, n2[more]]), np.concatenate([c2, c2[more]]), np.concatenate([a, a[more] + 1])
                uv = np.stack([a * 10, -v2[:, 1] / 1.9], 1)
            land.shape('%s_%s%d' % (name, part, j), v2, n2, t2, paint, c2, uv, kind=True)
    # planks of the door, bars before the window
    V, NN, C, T, k0 = [], [], [], [], 0

    def slab(c, r, col=1.):
        nonlocal k0
        c, r = np.array(c, float), np.array(r, float)
        for a in range(3):
            for s in (-1, 1):
                nn = np.zeros(3)
                nn[a] = s
                b, e = np.roll(np.eye(3), -a - 1, 0)[0], np.cross(nn, np.roll(np.eye(3), -a - 1, 0)[0])
                V.append(c + nn * r + np.array([[-1, -1], [1, -1], [1, 1], [-1, 1]]) @ np.stack([b * r, e * r]))
                NN.append(np.tile(nn, (4, 1)))
                C.append(np.tile([col, 0, 0, 1], (4, 1)))
                T.append(np.array([[0, 1, 2], [0, 2, 3]]) + k0)
                k0 += 4
    for i in range(4):
        slab((door - .345 + i * .23, .90 + g.normal(0, .01), deep - .20 + g.normal(0, .012)), (.108, .92, .03), .62)
    slab((door, 1.92, deep - .02), (.62, .085, .16), .8)
    for i in range(3):
        slab((win - .20 + i * .20, 1.42, deep - .06), (.026, .33, .026), .8)
    slab((win, 1.08, deep + .02), (.46, .05, .14), .9)
    land.shape(name + '_d', np.concatenate(V), np.concatenate(NN), np.concatenate(T), 'oldwood', np.concatenate(C), kind=True)
    v = np.array([(win - .36, 1.09, deep - .22), (win + .36, 1.09, deep - .22), (win + .36, 1.75, deep - .22), (win - .36, 1.75, deep - .22)])
    land.shape(name + '_l', v, np.tile([0, 0, 1.], (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), 'lamp', np.ones((4, 4)), np.array([[0, 0], [1, 0], [1, 1], [0, 1.]]), kind=True)
    fine, plain = [name + '_w0', name + '_r0', name + '_d', name + '_l'], [name + '_w1', name + '_r1', name + '_d', name + '_l']
    return fine, plain


def _stones(land, seeds=(90, 91, 92)):
    for i, s in enumerate(seeds):
        flat = np.array([1.2, .85, 1.]) * [1, 1.25, .75][i]
        f = lambda p, s=s, flat=flat: np.maximum((np.linalg.norm(p / flat, axis=-1) - 1) * .7 + .32 * noise(p, 1.1, s, 3, kind='lump') + .03 * noise(p, .25, s + 5, 2), -.5 - p[..., 1])
        v, n, t = carve(f, (-2, -.6, -2), (2, 1.7, 2), .07, .018)
        c = np.stack([.4 + .6 * nooks(f, v, n, .7, 4), step(.2, .75, n[:, 1] + .45 * noise(v, .6, s + 8, 3)), 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
        for j, off in enumerate((.03, .13)):
            t2, v2, n2, c2 = thin_more(v, n, c, t, off)
            land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)


# ------------------------------------------------------------ water that runs from one field into the next
def spouts(land):
    """a split bamboo pole through the bank (spout), and the water that falls from its end (spill: one metre high, the crowd stretches it). Both look to +z"""
    V, NN, UV, C, T = [], [], [], [], []
    ring = np.linspace(0, np.pi, 6)
    for r, up_, k in ((.062, 1., 0), (.048, -1., 1)):              # outside and inside
        for z, y in ((-.55, .055), (.62, -.045)):
            n = np.stack([np.cos(ring), -np.sin(ring), 0 * ring], 1)
            V.append(n * r + [0, y + .045, z])
            NN.append(n * up_)
            UV.append(np.stack([ring / np.pi * .22, np.full(6, z * .5)], 1))
            C.append(np.tile([.9 if k == 0 else .5, 0, 0, 1.], (6, 1)))
        a = np.arange(5) + k * 12
        t = np.concatenate([np.stack([a, a + 1, a + 7], 1), np.stack([a, a + 7, a + 6], 1)])
        w = np.cross(np.concatenate(V)[t[0, 1]] - np.concatenate(V)[t[0, 0]], np.concatenate(V)[t[0, 2]] - np.concatenate(V)[t[0, 0]])
        T.append(t if (w * np.concatenate(NN)[t[0, 0]]).sum() > 0 else t[:, ::-1])
    land.shape('spout', np.concatenate(V), np.concatenate(NN), np.concatenate(T), 'pole', np.concatenate(C), np.concatenate(UV), kind=True)
    V, UV, C, T = [], [], [], []
    for a in (.0, 1.5):                                        # two narrow bands through each other
        side = np.array([np.cos(a), 0, np.sin(a) * .5])
        t = np.linspace(0, 1, 5)
        mid = np.stack([0 * t, 1 - t * t, .62 + .20 * t], 1)
        k = len(np.concatenate(V)) if V else 0
        w = (.036 + .022 * t)[:, None]
        V.append(np.concatenate([mid - side * w, mid + side * w]))
        UV.append(np.concatenate([np.stack([0 * t, t], 1), np.stack([0 * t + 1, t], 1)]))
        C.append(np.zeros((10, 4)))
        i = np.arange(4) + k
        T.append(np.concatenate([np.stack([i, i + 5, i + 6], 1), np.stack([i, i + 6, i + 1], 1)]))
    k = len(np.concatenate(V))
    V.append(np.array([[-.55, .012, .27], [.55, .012, .27], [.55, .012, 1.37], [-.55, .012, 1.37]]))      # rings on the water below
    UV.append(np.array([[0, 0], [1, 0], [1, 1], [0, 1.]]))
    C.append(np.tile([1., 0, 0, 0], (4, 1)))
    T.append(np.array([[0, 1, 2], [0, 2, 3]]) + k)
    v = np.concatenate(V)
    land.shape('spill', v, np.tile([0, 1., 0], (len(v), 1)), np.concatenate(T), 'spill', np.concatenate(C), np.concatenate(UV), kind=True)


def smoke(land):
    """a tall card that always faces the eye (smoke.gdshader)"""
    v = np.array([[-1.6, 0, 0], [1.6, 0, 0], [1.6, 11, 0], [-1.6, 11, 0]])
    land.shape('smoke', v, np.tile([0, 0, 1.], (4, 1)), np.array([[0, 1, 2], [0, 2, 3]]), 'smoke', np.ones((4, 4)), np.array([[0, 0], [1, 0], [1, 1], [0, 1.]]), kind=True)

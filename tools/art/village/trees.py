"""Trees with round crowns, hedges and haycocks, taken over from the farm meadow (tools/art/lands/meadow_things.py) and made to stand in the village: apple trees, field oaks, willows,
the old oak on the green. Each is a skin of wood carved out of round sticks, and a crown of cards with assets/village/crown.png."""
import os
import sys

import numpy as np
from numba import njit, prange
from PIL import Image, ImageDraw
from scipy import ndimage

import plan as at                                              # noqa: F401  (first: it knows where kit.py and leaves.py lie)
import thin
from kit import step, unit

SCANS = '/mnt/project-files/cc0/scans'
_leaves = {}


def smin(a, b, k):
    h = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


@njit(cache=True)
def _hash(i, j, k, s):
    h = (i * 374761393 + j * 668265263 + k * 2147483647 + s * 974634777) & 0xffffffff
    h = ((h ^ (h >> 13)) * 1274126177) & 0xffffffff
    return (h ^ (h >> 16)) & 0xffffffff


@njit(cache=True)
def _grad(h, x, y, z):
    h &= 15
    u = x if h < 8 else y
    v = y if h < 4 else (x if h == 12 or h == 14 else z)
    return (u if h & 1 == 0 else -u) + (v if h & 2 == 0 else -v)


@njit(cache=True)
def _noise1(x, y, z, s):
    i, j, k = int(np.floor(x)), int(np.floor(y)), int(np.floor(z))
    x, y, z = x - i, y - j, z - k
    u, v, w = x * x * x * (x * (x * 6 - 15) + 10), y * y * y * (y * (y * 6 - 15) + 10), z * z * z * (z * (z * 6 - 15) + 10)
    r = 0.
    for a in range(2):
        for b in range(2):
            for c in range(2):
                r += ((u if a else 1 - u) * (v if b else 1 - v) * (w if c else 1 - w)) * _grad(_hash(i + a, j + b, k + c, s), x - a, y - b, z - c)
    return r


@njit(cache=True, parallel=True)
def _fbm(p, s, o, gain, lac, kind):
    out = np.empty(len(p))
    for i in prange(len(p)):
        x, y, z = p[i, 0], p[i, 1], p[i, 2]
        a, t, r, w = 1., 0., 0., 1.
        for k in range(o):
            n = _noise1(x, y, z, s + k)
            if kind == 1:                                      # sharp crests, and the small ones only grow where the big one is high
                n = 1 - abs(n) * 1.35
                n = n * n * w
                w = min(max(n * 1.6, 0.), 1.)
            elif kind == 2:                                    # round lumps with sharp valleys
                n = abs(n) * 2 - .5
            r += a * n
            t += a
            a *= gain
            x, y, z = x * lac + 17.3, y * lac + 5.1, z * lac + 9.7
        out[i] = r / t
    return out


def noise(p, long, seed=1, o=4, gain=.5, lac=2.03, kind='soft'):
    """p: (..., 2 or 3) metres, long: the size of the biggest lumps in metres (a number or one for each axis). About -1 to 1; kind 'crest': 0 to 1"""
    p = np.asarray(p, float) / long
    if p.shape[-1] == 2:
        p = np.concatenate([p, np.zeros(p.shape[:-1] + (1,)) + .37], -1)
    return _fbm(p.reshape(-1, 3), seed * 101, o, gain, lac, {'soft': 0, 'crest': 1, 'lump': 2}[kind]).reshape(p.shape[:-1])


def carve(f, lo, hi, cell, off, smooth=True):
    """the skin of a distance function f(p (.., 3)) < 0, with corners that may be `off` metres wrong. Gives corners, how they face, triangles"""
    from skimage import measure
    lo, hi = np.asarray(lo, float), np.asarray(hi, float)
    n = np.ceil((hi - lo) / cell).astype(int) + 1
    ax = [lo[i] + np.arange(n[i]) * cell for i in range(3)]
    vol = np.empty(n, np.float32)
    for i in range(0, n[0], 32):
        vol[i:i + 32] = f(np.stack(np.meshgrid(ax[0][i:i + 32], ax[1], ax[2], indexing='ij'), -1))
    for a in range(3):                                         # closed at the edges of the box
        for e in (0, -1):
            s = [slice(None)] * 3
            s[a] = e
            vol[tuple(s)] = np.maximum(vol[tuple(s)], .01)
    v, t, g, _ = measure.marching_cubes(vol, 0., spacing=(cell,) * 3)
    v = v + lo
    if off:
        c = np.zeros((len(v), 1), np.float32)
        t = thin.thinner(v, np.zeros((len(v), 2)), c, t.astype(np.uint32), off, crumbs=True)
        t, v = thin.used(t, v)
    t = np.asarray(t, np.int64)
    e = cell * .5
    n = unit(np.stack([f(v + np.eye(3)[i] * e) - f(v - np.eye(3)[i] * e) for i in range(3)], -1))
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, n, t


def nooks(f, v, n, reach=6., steps=5):
    """how open each corner of such a shape lies, 0 deep in a crack, 1 free"""
    o = 0
    for i in range(1, steps + 1):
        d = reach * i / steps
        o = o + np.clip((d - f(v + n * d)) / d, 0, 1) / steps
    return np.clip(1 - o, 0, 1)


@njit(cache=True)
def _cross(a, b, c, d, rim):
    """do the lines a to b and c to d go through each other, not near their ends"""
    ux, uz, wx, wz = b[0] - a[0], b[1] - a[1], d[0] - c[0], d[1] - c[1]
    det = ux * wz - uz * wx
    if abs(det) < .5 * np.sqrt((ux * ux + uz * uz) * (wx * wx + wz * wz)):
        return False
    s = ((c[0] - a[0]) * wz - (c[1] - a[1]) * wx) / det
    r = ((c[0] - a[0]) * uz - (c[1] - a[1]) * ux) / det
    return rim < s < 1 - rim and rim < r < 1 - rim


def seg(p, a, b, ra, rb):
    """a round stick from a to b"""
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
    return np.linalg.norm(p - a - t[..., None] * ab, axis=-1) - (ra + (rb - ra) * t)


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


def leaf_sheet():
    s = Sheet(4, 2)

    def leaf_clump(*a, **k):                                   # full in the middle, too
        one = leaf_clump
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

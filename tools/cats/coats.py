"""The furs of the camp's cats, painted on the finished bodies.
    python3 coats.py SCANS_DIR OUT_DIR [NAME ...]          (Python with bpy 5.2, numpy, pillow; about 6 seconds each)
Every texel knows where it lies on the standing cat, on which bone, and how much light reaches it there. A coat is a function of that,
so it fits every body. Left half of the sheet: the fur; right half: the face from in front, black in the middle, and in its corners the wooden leg."""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(os.path.dirname(HERE), 'art'))
from scans import Scan  # noqa: E402

SCANS, OUT = sys.argv[1:3]
MODELS = os.path.join(HERE, '..', '..', 'game', 'assets', 'cat')
S = 256
# its face as camp.py and bare.py say: how high the middle is, half its width and height, how much of the sheet's half shows, where the black ends
FACE = {'cat': (.2750, .0448, .0322, .0466, .905), 'peg': (.2799, .0419, .0393, .0436, .905), 'kitten': (.1338, .0316, .0316, .042, .915)}


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    return a + (np.asarray(b) - a) * np.clip(t, 0, 1)[..., None]


def hash3(i, seed):
    h = (i[..., 0] * 73856093) ^ (i[..., 1] * 19349663) ^ (i[..., 2] * 83492791) ^ (seed * 2654435761)
    h = (h ^ (h >> 13)) * 1274126177
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.


def lumps(q, seed=0):
    """soft noise in space, 0..1"""
    i = np.floor(q).astype(np.int64)
    f = q - i
    f = f * f * (3 - 2 * f)
    out = 0.
    for d in np.ndindex(2, 2, 2):
        w = np.prod(np.where(np.array(d) == 1, f, 1 - f), -1)
        out = out + w * hash3(i + np.array(d), seed)
    return out


# ------------------------------------------------------------ the body
class Body:
    def __init__(self, name):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, name + '.glb'))
        ob = next(o for o in bpy.data.objects if o.type == 'MESH' and len(o.vertex_groups))
        rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
        me = ob.data
        me.calc_loop_triangles()
        P = np.array([v.co for v in me.vertices])
        N = np.array([v.normal for v in me.vertices])
        uv = np.array([d.uv for d in me.uv_layers[0].data])
        names = [g.name for g in ob.vertex_groups]
        W = np.zeros((len(P), len(names)))
        for v in me.vertices:
            for x in v.groups:
                W[v.index, x.group] = x.weight
        W /= np.maximum(W.sum(1, keepdims=True), 1e-9)
        of = lambda *start: W[:, [i for i, n in enumerate(names) if n.startswith(start)]].sum(1)
        parts = dict(tail=of('tail'), ear=of('ear'), head=of('head'), leg=of('forearm', 'paw', 'toes', 'shin', 'hock'), limb=of('upperarm', 'thigh'),
                     fore=of('forearm', 'paw', 'toes_l', 'toes_r', 'upperarm'))
        # how much of the sky each vertex sees: the rest is its own shade
        tree = BVHTree.FromPolygons([V(p) for p in P], [tuple(t.vertices) for t in me.loop_triangles])
        rng = np.random.default_rng(3)
        d = rng.normal(size=(72, 3))
        d /= np.linalg.norm(d, axis=1, keepdims=True)
        near = .05 * (P[:, 2].max() / .34)
        ao = np.zeros(len(P))
        for i, (p, n) in enumerate(zip(P, N)):
            o, lit = V(p + n * .0012), 0.
            for r in d:
                r = r + n * 1.02                         # more of them straight ahead than along the skin
                hit = tree.ray_cast(o, V(r).normalized(), near)[3]
                lit += 1. if hit is None else (hit / near) ** 1.5 * .8
            ao[i] = lit / len(d)
        data = np.c_[P, N, ao, np.stack(list(parts.values()), 1)]
        self.sheet = np.zeros((S, S * 2, data.shape[1]))
        self.on = np.zeros((S, S * 2), bool)
        thin = []
        for t in me.loop_triangles:
            q = uv[list(t.loops)] * [S * 2, S]
            q[:, 1] = S - q[:, 1]
            lo, hi = np.floor(q.min(0) - 1).astype(int), np.ceil(q.max(0) + 1).astype(int)
            lo, hi = np.maximum(lo, 0), np.minimum(hi, [S * 2, S])
            xx, yy = np.meshgrid(np.arange(lo[0], hi[0]) + .5, np.arange(lo[1], hi[1]) + .5)
            a, b, c = q
            det = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(det) < 1e-9 or not xx.size:
                continue
            k1 = ((xx - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (yy - a[1])) / det
            k2 = ((b[0] - a[0]) * (yy - a[1]) - (xx - a[0]) * (b[1] - a[1])) / det
            k = np.stack([1 - k1 - k2, k1, k2], -1)
            inside = (k > -.001).all(-1)
            ys, xs = np.nonzero(inside)
            self.sheet[ys + lo[1], xs + lo[0]] = np.clip(k[inside], 0, 1) @ data[list(t.vertices)]
            self.on[ys + lo[1], xs + lo[0]] = True
        for t in me.loop_triangles:                      # so thin that no dot's middle lies in it: or it would get the colour of whatever lies beside it
            q = uv[list(t.loops)] * [S * 2, S]
            q[:, 1] = S - q[:, 1]
            n = int(max(np.linalg.norm(q[1] - q[0]), np.linalg.norm(q[2] - q[0]), np.linalg.norm(q[2] - q[1])) * 2) + 2
            i, j = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
            i, j = i[i + j <= n] / n, j[i + j <= n] / n
            k = np.stack([1 - i - j, i, j], -1)
            at = np.floor(k @ q).astype(int).clip(0, [S * 2 - 1, S - 1])
            free = ~self.on[at[:, 1], at[:, 0]]
            self.sheet[at[free, 1], at[free, 0]] = k[free] @ data[list(t.vertices)]
            thin.append(at[free])
        for at in thin:
            self.on[at[:, 1], at[:, 0]] = True
        for _ in range(5):                               # a little further than the edges, or the light seam behind them shows
            more = np.zeros_like(self.sheet)
            n = np.zeros((S, S * 2))
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                o = np.roll(self.on, (dy, dx), (0, 1))
                more += np.roll(self.sheet, (dy, dx), (0, 1)) * o[..., None]
                n += o
            grow = ~self.on & (n > 0)
            self.sheet[grow] = more[grow] / n[grow][:, None]
            self.on |= grow
        self.name = name
        self.p, self.n, self.ao = self.sheet[..., :3], self.sheet[..., 3:6], self.sheet[..., 6]
        self.n = self.n / np.maximum(np.linalg.norm(self.n, axis=-1, keepdims=True), 1e-6)
        for i, k in enumerate(parts):
            setattr(self, k, self.sheet[..., 7 + i])
        b = {x.name: (np.array(x.head_local), np.array(x.tail_local)) for x in rig.data.bones}
        self.high = b['spine_2'][0][2] * 1.07            # as high as its shoulders: the measure for everything
        self.hip, self.chest, self.neck = b['thigh_l'][0][1], b['upperarm_l'][0][1], b['head'][0][1]
        # along the tail: 0 at the rump, 1 at the tip
        line = [b['tail_1'][0]] + [b[n][1] for n in sorted(k for k in b if k.startswith('tail_'))]
        best, self.t = np.full(self.on.shape, 9.), np.zeros(self.on.shape)
        long = np.cumsum([0.] + [np.linalg.norm(q - p) for p, q in zip(line, line[1:])])
        for i, (p, q) in enumerate(zip(line, line[1:])):
            k = np.clip(((self.p - p) @ (q - p)) / ((q - p) @ (q - p)), 0, 1)
            far = np.linalg.norm(self.p - p - k[..., None] * (q - p), axis=-1)
            self.t = np.where(far < best, (long[i] + k * (long[i + 1] - long[i])) / long[-1], self.t)
            best = np.minimum(best, far)
        self.tail_long = long[-1]
        # inside of the ears: the skin that looks forward there
        self.cup = self.ear * ss(.15, .55, self.n[..., 1])
        self.x, self.y, self.z = np.abs(self.p[..., 0]) / self.high, (self.p[..., 1] - self.hip) / self.high, self.p[..., 2] / self.high
        self.front = (self.chest - self.hip) / self.high                      # y at the shoulders,
        self.face_y = (self.p[..., 1][self.on].max() - self.hip) / self.high  # and at its face
        self.out = ss(-.25, .25, self.n[..., 0] * np.sign(self.p[..., 0]))
        self.top_head = b['ear_l'][0][2] / self.high


# ------------------------------------------------------------ marks many coats share
def stripes(b, wide=.095, seed=11, strong=1.):
    """a mackerel tabby: bars from its spine down the flanks, uneven, rings round legs and tail, lines on the crown and the cheeks. 0..1"""
    p = b.p / b.high
    drift = lumps(np.stack([b.y * 2.3 + seed, b.y * 0, b.y * 0], -1), seed) - .5
    warp = lumps(p * [3, 5, 3], seed + 1) - .5
    lean = .30 + .22 * (lumps(np.stack([b.y * 3.1, b.y * 0 + 3, b.y * 0], -1), seed + 2) - .5)
    phase = (b.y + lean * (1 - b.z)) / wide + .55 * warp + 1.6 * drift
    cut = .22 + .55 * (lumps(np.stack([b.y * 4.3, b.y * 0 + 9, b.y * 0], -1), seed + 3) - .5)
    trunk = (1 - b.leg) * (1 - b.tail) * (1 - b.head) * (1 - b.ear)
    bars = ss(cut - .4, cut + .5, np.cos(2 * np.pi * phase)) * ss(.50, .74, b.z) * (.55 + .45 * lumps(p * [6, 9, 6], seed + 4)) * trunk
    spine = ss(.075, .02, b.x) * ss(.45, .85, b.n[..., 2]) * trunk
    ring = b.z / .095 + .15 * b.y + .5 * (lumps(p * [5, 5, 7], seed + 5) - .5)
    legs = ss(.1, .85, np.cos(2 * np.pi * ring)) * (.25 + .75 * b.out) * np.clip(b.leg + b.limb, 0, 1) * ss(.70, .55, b.z) * (.5 + .5 * lumps(np.stack([np.floor(ring + .5), np.sign(b.p[..., 0]) * 2 + 5, b.y * 0], -1) * 1.7, seed + 6))
    tail = b.tail * np.maximum(ss(-.2, .6, np.cos(2 * np.pi * b.t * b.tail_long / b.high / .105)) * .95, ss(.84, .93, b.t))
    crown = sum(ss(.017, .006, np.abs(b.p[..., 0] / b.high - c)) for c in (-.075, -.028, .028, .075)) * b.head * (1 - b.ear) * ss(.25, .55, b.n[..., 2])
    cheek = sum(ss(.017, .006, np.abs(b.z - b.top_head + c - .3 * (b.y - b.face_y))) for c in (.10, .19)) * b.head * (1 - b.ear) * ss(.4, .75, np.abs(b.n[..., 0]))
    return np.clip(np.maximum.reduce([bars, spine * .95, legs * .9, tail, np.clip(crown, 0, 1) * .9, np.clip(cheek, 0, 1) * .8]), 0, 1) * strong


def ragged(b, seed=21, size=11.):
    return lumps(b.p / b.high * size, seed) - .5


def socks(b, high=.17, seed=21, only=None):
    """white paws. only: +1 the right ones, -1 the left ones, 'fore', 'hind'"""
    m = ss(high, high - .05, b.z + .07 * ragged(b, seed)) * np.clip(b.leg * 1.6, 0, 1)
    if only == 'fore':
        m = m * (b.y > b.front * .5)
    elif only == 'hind':
        m = m * (b.y < b.front * .5)
    return m


def bib(b, wide=.17, low=.45, seed=22):
    """the white under its chin, down the throat and over the chest"""
    e = ragged(b, seed) * .09
    ahead = np.maximum(ss(.0, .5, b.n[..., 1]), ss(-.1, -.6, b.n[..., 2]))
    return ss(wide, wide * .5, b.x + e) * ahead * ss(b.front - .22, b.front - .06, b.y + e) * ss(low, low + .07, b.z) * (1 - b.leg) * (1 - b.ear) * ss(b.top_head - .10, b.top_head - .22, b.z)


def belly(b, wide=.19, seed=23):
    return ss(-.25, -.7, b.n[..., 2]) * ss(wide, wide * .5, b.x + .06 * ragged(b, seed)) * (1 - b.leg) * (1 - b.tail) * (1 - b.ear)


def muzzle(b, high, seed=24):
    """white round the lower half of its face"""
    e = ragged(b, seed, 14.) * .06
    return ss(b.face_y - .30, b.face_y - .20, b.y + e) * b.head * (1 - b.ear) * ss(high + .05, high - .03, b.z + e)


# ------------------------------------------------------------ the coats
def base(b, low, flank, back):
    up = b.n[..., 2]
    c = mix(np.zeros(b.on.shape + (3,)) + low, flank, ss(-.45, .25, up))
    return mix(c, back, ss(.15, .9, up) * ss(.6, .9, b.z))


def smoke(b):
    """grey with dark bars, white below: the mother"""
    c = base(b, (.56, .52, .47), (.45, .425, .39), (.35, .33, .305))
    c = mix(c, (.115, .105, .10), stripes(b, .100) * .86)
    w = np.maximum.reduce([socks(b, .20), bib(b, .20), belly(b) * .8, muzzle(b, b.top_head - .235)])
    c = mix(c, (.86, .82, .75), w * .96)
    return mix(c, (.60, .43, .39), b.cup), w


def pepper(b):
    """black with a white shirt, white gloves and a white tip"""
    c = base(b, (.135, .115, .105), (.105, .092, .088), (.085, .076, .076))
    c = mix(c, (.20, .135, .095), lumps(b.p / b.high * 3.1, 31) * .35 * b.out)              # black fur turns a little rusty in the sun
    w = np.maximum.reduce([socks(b, .30, only='hind'), socks(b, .15, only='fore'), bib(b, .16), belly(b, .12) * .9, muzzle(b, b.top_head - .19), b.tail * ss(.88, .92, b.t + .02 * ragged(b))])
    c = mix(c, (.88, .85, .79), w * .97)
    return mix(c, (.40, .27, .25), b.cup), w


def sesame(b):
    """pale, and dark brown wherever it gets cold: ears, paws, tail and round the face"""
    c = base(b, (.83, .74, .61), (.76, .65, .51), (.62, .49, .36))
    e = ragged(b, 41, 8.) * .16
    dark = np.maximum.reduce([b.ear, b.tail * ss(.02, .30, b.t + e * .5), ss(.44, .10, b.z + e) * np.clip(b.leg * 1.4, 0, 1),
                              b.head * ss(b.face_y - .20, b.face_y - .06, b.y + e * .5)])
    c = mix(c, (.20, .135, .10), dark * .93)
    return mix(c, (.36, .24, .21), b.cup), np.clip(1 - dark, 0, 1) * .4


def cumin(b):
    """tortoiseshell: black and rust in no order at all, an old scarred one"""
    p = b.p / b.high
    n = lumps(p * [5.5, 4.2, 5.5], 51) * .62 + lumps(p * [13, 10, 13], 52) * .38
    fine = lumps(p * [34, 9, 34], 53)
    rust = ss(.50, .56, n + .16 * (fine - .5))
    c = base(b, (.17, .12, .10), (.125, .095, .083), (.10, .08, .075))
    ginger = base(b, (.64, .42, .24), (.55, .32, .155), (.46, .245, .11))
    ginger = mix(ginger, (.33, .14, .05), stripes(b, .085, 14) * .5)
    c = c + (ginger - c) * rust[..., None]
    half = b.head * (1 - b.ear) * ss(-.01, .01, b.p[..., 0] / b.high + .03 * ragged(b, 54))       # one side of its head is one colour, the other the other
    c = c + (ginger - c) * (half * .9)[..., None]
    w = np.maximum(socks(b, .11, only='hind') * (b.p[..., 0] > 0), bib(b, .085, .62))
    c = mix(c, (.83, .77, .68), w * .9)
    c = mix(c, (.24, .15, .13), ss(.012, .004, np.abs(b.y - b.front * .42 + .22 * (b.z - .7))) * ss(.72, .76, b.z) * ss(.98, .93, b.z) * (b.p[..., 0] > 0) * (1 - b.leg))      # an old scar on its flank
    return mix(c, (.50, .33, .28), b.cup), w


def saffron(b):
    """a little ginger one with white socks"""
    c = base(b, (.84, .58, .32), (.74, .42, .165), (.63, .325, .105))
    c = mix(c, (.40, .165, .045), stripes(b, .15) * .80)
    w = np.maximum.reduce([socks(b, .20), bib(b, .20), belly(b) * .9, muzzle(b, b.top_head - .26)])
    c = mix(c, (.89, .84, .75), w * .95)
    return mix(c, (.68, .47, .40), b.cup), w


def ash(b):
    """a little blue-grey one, nothing white except one paw"""
    c = base(b, (.42, .42, .425), (.335, .34, .355), (.27, .275, .295))
    c = mix(c, (.19, .195, .215), stripes(b, .15, 17) * .38)
    w = socks(b, .22, only='fore') * (b.p[..., 0] > 0)
    c = mix(c, (.84, .82, .78), w * .95)
    return mix(c, (.50, .38, .37), b.cup), w


COATS = {'smoke': ('cat', smoke), 'pepper': ('cat', pepper), 'sesame': ('cat', sesame), 'cumin': ('peg', cumin), 'saffron': ('kitten', saffron), 'ash': ('kitten', ash)}


def wooden_leg(b, sheet):
    """its three strips in the corners of the face's half: leather, wood with an iron band, wood"""
    yy, xx = np.mgrid[0:S, 0:S * 2]
    u, v = (xx + .5) / (S * 2), 1 - (yy + .5) / S
    lit = (.45 + .55 * b.ao)[..., None]
    hide = Scan(os.path.join(SCANS, 'leather_worn-dark'), .7, .62, (1.05, .92, .80))
    wood = Scan(os.path.join(SCANS, 'wood_grey-raw'), 1.0, 1.12, (1.16, .95, .68))      # pale, or it would look like fur
    iron = Scan(os.path.join(SCANS, 'iron_worn-dark'), .4, 1.0)

    def strip(u0, u1, v0, v1):
        m = (u > u0 - .006) & (u < u1 + .006) & (v > v0 - .010) & (v < v1 + .010)
        return m, np.clip((u - u0) / (u1 - u0), 0, 1), np.clip((v - v0) / (v1 - v0), 0, 1)

    m, a, h = strip(.505, .620, .925, .995)
    c = hide.at(a * 1.2, h * .5)
    seam = ss(.05, .02, np.abs(h - .86)) + ss(.05, .02, np.abs(h - .14))
    c = c * (1 - .55 * seam)[..., None] + np.array([.62, .50, .34]) * (seam * (np.sin(a * 2 * np.pi * 17) > .1) * .6)[..., None]
    sheet[m] = (c * lit)[m]
    m, a, h = strip(.505, .620, .005, .075)
    c = wood.at(h * .9 + .1, a * .55) * (.86 + .28 * lumps(np.stack([a * 26, h * 3, h * 0], -1), 61))[..., None]
    band = ss(.05, .03, np.abs(h - .62))
    c = c * (1 - band)[..., None] + iron.at(a, h * .3) * band[..., None] * .9
    c = c * (1 - .5 * ss(.05, .015, np.abs(h - .54)) - .5 * ss(.05, .015, np.abs(h - .70)) - .45 * ss(.12, .0, h))[..., None]
    sheet[m] = (c * lit)[m]
    m, a, h = strip(.880, .995, .905, .995)
    c = wood.at(h * .7 + .35, a * .6 + .3) * (.84 + .3 * lumps(np.stack([a * 22, h * 4, h * 0], -1), 62))[..., None]
    c = c * (1 - .35 * ss(.30, .05, h) - .5 * ss(.05, .015, np.abs(h - .70)))[..., None]        # worn dark where it touches the ground
    toes = ss(.045, .02, np.abs(np.abs(a - .25) - .045)) * ss(.48, .36, h) * ss(.05, .12, h)      # somebody carved it toes
    c = c * (1 - .62 * toes)[..., None]
    sheet[m] = (c * lit)[m]


bodies = {}
for name in sys.argv[3:] or COATS:
    kind, coat = COATS[name]
    b = bodies.get(kind) or bodies.setdefault(kind, Body(kind))
    c, pale = coat(b)
    p = b.p / b.high
    legs = np.clip(b.leg + b.limb, 0, 1)
    hair = lambda q, k: lumps(q * k, 1) * .6 + lumps(q * np.array(k) * 2.1, 2) * .4
    g = hair(p, [52, 7, 52]) * (1 - legs) + hair(p, [52, 52, 7]) * legs
    c = c * (1 + .34 * (1 - .55 * pale) * (g - .5))[..., None]
    deep = .42 + .20 * pale
    c = c * (deep + (1 - deep) * np.clip(np.maximum(b.ao, b.cup * .6) * 1.12, 0, 1))[..., None]
    c = mix(c, (.26, .17, .15), ss(.022, .010, b.p[..., 2] / b.high) * ss(-.5, -.8, b.n[..., 2]) * (b.leg > .4))        # the pads under its paws
    # the face: only black, its edge as uneven as fur is
    mid, rx, rz, wide, ends = FACE[kind]
    yy, xx = np.mgrid[0:S, 0:S * 2]
    fx = (((xx + .5) / (S * 2)) - .75) / .245 * wide / rx
    fz = ((1 - (yy + .5) / S) - .5) / .49 * wide / rz
    far = np.hypot(fx, fz)
    turn = np.arctan2(fz, fx)
    tuft = lumps(np.stack([np.cos(turn) * 9, np.sin(turn) * 9, far * 0], -1), 71) * .6 + lumps(np.stack([np.cos(turn) * 24, np.sin(turn) * 24, far * 0], -1), 72) * .4
    right = xx >= S
    black = ss(.012, -.012, far - ends - .035 * (tuft - .5)) * right
    rim = ss(1.02, .93, far) * right
    c = c * (1 - .25 * rim)[..., None] * (1 - black)[..., None]
    if kind == 'peg':
        wooden_leg(b, c)
    c[~b.on] = c[b.on & ~right].mean(0)                  # what lies beside the skin still counts when the picture is made small
    Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, name + '.png'))
    print(name, 'on', kind, '%.0f %% of the sheet' % (100 * b.on.mean()))

"""Firewood: one picture for all wood, and the things that work on it: the axe and the chopping block.
   python tools/art/wood.py SCANS_DIR game/wood
The picture is 256 x 512. game/wood/timber.gd knows where each part of it lies (BARK, END, FACE, TWIG):
  bark    once round a log of any size, top to bottom
  end     the sawn end of a log, heart in the middle, bark at the rim
  face    fresh split wood, fibres from top to bottom
  twig    bark of thin branches
Metres, Y up. The axe: its handle runs along Z towards the cook, its edge looks down, zero is the handle in the eye of the head."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import grade, read, sawn, small  # noqa
from sdfkit import Glb, Noise, picture  # noqa

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
W, H = 256, 512
BARK, END, FACE = (0, 0, 256, 112), (0, 112, 144, 256), (144, 112, 256, 256)
TOP, IRON, HAFT, TWIG = (0, 256, 160, 416), (160, 256, 256, 352), (160, 352, 256, 416), (0, 416, 256, 512)
LUM = np.array([.3, .59, .11])
N = Noise(11)


def fit(c, w, h):
    return np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


def scan(name, crop=None, sat=1., bright=1., tint=(1, 1, 1)):
    return grade(read(os.path.join(SCANS, name), crop), sat, bright, tint)


def ramp(g, *stops):
    """dark to light through these colours"""
    g = np.clip(g, 0, 1) * (len(stops) - 1)
    s = np.array([[int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)] for h in stops])
    i = np.minimum(g.astype(int), len(stops) - 2)
    t = (g - i)[..., None]
    return s[i] * (1 - t) + s[i + 1] * t


def even(c, lo=2, hi=98):
    g = c @ LUM if c.ndim == 3 else c
    a, b = np.percentile(g, (lo, hi))
    return np.clip((g - a) / (b - a), 0, 1)


def band(w, h, name, crop, lo=2, hi=98):
    return even(fit(scan(name, crop), w, h), lo, hi)


sheet = np.zeros((H, W, 3))


def lay(box, c):
    sheet[box[1]:box[3], box[0]:box[2]] = np.clip(c, 0, 1)


# ------------------------------------------------------------ the picture
bark = fit(scan('bark_dark-rough', (0, .1, 1., .75), .55, 1.02, (1.10, .95, .80)), 256, 112)
g = even(bark)
bark = bark * (.55 + .75 * g)[..., None]
seam = np.minimum(np.arange(256), 255 - np.arange(256)) / 14.                   # it goes round: both sides meet
back = np.roll(bark, 128, 1)
bark = bark * np.clip(seam, 0, 1)[None, :, None] + back * (1 - np.clip(seam, 0, 1))[None, :, None]
lay(BARK, bark)

end = sawn(small(grade(read(os.path.join(SCANS, 'wood_end-grain-cracked'), (.05, .07, .97, .92)), .9, .86, (1.08, .92, .70))))
y, x = (np.mgrid[:256, :256] + .5) / 256
lay(END, fit(end, 144, 144))

w, h = FACE[2] - FACE[0], FACE[3] - FACE[1]
rough = band(w, h, 'wood_beam-rough', (.02, 0, .78, .98))
fine = band(w, h, 'wood_grey-raw', (0, 0, .5, .64))
p = np.stack([*np.meshgrid(np.arange(h) / 70., np.arange(w) / 3.2, indexing='ij'), np.zeros((h, w))], -1)      # long fibres
long = N.fbm(p, 1., 3)
long = (long - long.min()) / np.ptp(long)
face = ramp(.16 + .34 * rough + .24 * fine + .36 * long, '#4e2c14', '#8a552a', '#bd8347', '#dcaa6a', '#ecc68c')
tear = (long < .24) & (rough < .5)                                              # deep splinters
face[tear] *= .62
lay(FACE, face)

twig = fit(scan('bark_pale-rough', (0, 0, 1, .7), .5, .60, (1.06, .97, .84)), 256, 96)
lay(TWIG, twig * (.6 + .6 * even(twig))[..., None])

# the block's top: the same wood, grey from weather, hacked by a thousand strokes, all from the same side
top = fit(sawn(small(grade(read(os.path.join(SCANS, 'wood_end-grain-cracked'), (.05, .07, .97, .92)), .55, .66, (1.06, .95, .80)))), 160, 160)
r = np.random.default_rng(4)
Y, X = np.mgrid[:160, :160] + .5
for i in range(46):
    a = r.normal(0, .30) + (math.pi / 2)
    cx, cy = 80 + r.normal(0, 24), 80 + r.normal(0, 24)
    long_, off = r.uniform(7, 17), r.uniform(.55, 1.1)
    u, v = (X - cx) * math.cos(a) + (Y - cy) * math.sin(a), -(X - cx) * math.sin(a) + (Y - cy) * math.cos(a)
    m = (np.abs(u) < long_ / 2) & (np.abs(v) < off * (1 - (2 * u / long_) ** 2) + .15)
    e = (np.abs(u) < long_ / 2) & (v > 0) & (np.abs(v - 1.4) < .6)
    top[e] = np.clip(top[e] * 1.28, 0, 1)
    top[m] *= .42
lay(TOP, top)

iron = fit(scan('iron_worn-dark', (0, 0, .4, .4), .35, 1.0, (1.02, 1., .96)), 96, 96)
g = even(iron)
iron = ramp(.12 + .62 * g, '#17171a', '#2f3033', '#4c4c4c', '#6e6b66')
bite = np.clip((np.arange(96) - 74) / 6., 0, 1)[:, None]                           # the ground edge: bright, with strokes of the stone
hone = ramp(.35 + .5 * np.roll(g, 17, 1), '#77767a', '#a3a19c', '#d2cec4')
iron = iron * (1 - bite[..., None]) + hone * bite[..., None]
rust = np.clip((N.fbm(np.stack([np.mgrid[:96, :96][0] / 9., np.mgrid[:96, :96][1] / 9., np.zeros((96, 96))], -1), 1., 3) - .56) * 5, 0, .55)[..., None] * (1 - bite[..., None])
iron = iron * (1 - rust) + np.array([.30, .155, .075]) * (.6 + .8 * g[..., None]) * rust
lay(IRON, iron)
hg = even(fit(np.rot90(scan('wood_oiled-worn-table', (0, 0, .6, .6))), 96, 64))
p = np.stack([*np.meshgrid(np.arange(64) / 4., np.arange(96) / 60., indexing='ij'), np.ones((64, 96))], -1)
haft = ramp(.10 + .35 * hg + .5 * N.fbm(p, 1., 3), '#3a2212', '#6c4322', '#96633a', '#b98654')
haft[:, 58:] *= np.linspace(1, .72, 38)[None, :, None]                            # dark where hands were
lay(HAFT, haft)
picture(os.path.join(OUT, 'wood.png'), sheet)


# ------------------------------------------------------------ shapes
class Mesh:
    """flat triangles; colour: r shade, g 1 = flat face"""
    def __init__(self):
        self.v, self.n, self.u, self.c, self.t, self.k = [], [], [], [], [], 0

    def grid(self, P, U, shade=None, flip=False, soft=False):
        P, U = np.asarray(P, float), np.asarray(U, float)
        r_, k = P.shape[:2]
        s = np.ones((r_, k)) if shade is None else np.asarray(shade, float)
        tri = []
        for i in range(r_ - 1):
            for j in range(k - 1):
                a, b, c, d = (i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)
                tri += [(a, b, c), (a, c, d)]
        acc = np.zeros_like(P)
        out = []
        for t in tri:
            if flip:
                t = t[::-1]
            q = np.array([P[i] for i in t])
            n = np.cross(q[1] - q[0], q[2] - q[0])
            if np.linalg.norm(n) < 1e-10:
                continue
            for i in t:
                acc[i] += n
            out.append((t, n / np.linalg.norm(n)))
        if soft and np.allclose(P[:, 0], P[:, -1]):
            acc[:, 0] = acc[:, -1] = acc[:, 0] + acc[:, -1]
        for t, n in out:
            for i in t:
                self.v.append(P[i])
                self.n.append(acc[i] / max(np.linalg.norm(acc[i]), 1e-12) if soft else n)
                self.u.append(U[i])
                self.c.append((s[i], 0. if soft else 1., 0., 1.))
            self.t.append((self.k, self.k + 1, self.k + 2))
            self.k += 3

    def put(self, glb, name):
        v, n = np.array(self.v), np.array(self.n)
        glb.add(name, v, n, np.array(self.u), np.array(self.t), 0, colours=np.array(self.c))
        print('%-8s %4d triangles  %s .. %s' % (name, len(self.t), v.min(0).round(3), v.max(0).round(3)))


def on(box, u, v):
    """a place in one part of the picture, kept off its edges"""
    return ((box[0] + 1.5 + u * (box[2] - box[0] - 3)) / W, (box[1] + 1.5 + v * (box[3] - box[1] - 3)) / H)


glb = Glb()
glb.j['materials'] = [dict(name='Wood')]

# the axe: a wedge with a beard on the cook's side. The handle ends inside the head, so nothing sticks out at the top
axe = Mesh()
#        y      half thick  from z   to z
ROWS = [(.050, .0190, -.030, .030), (.044, .0225, -.033, .033), (.000, .0245, -.034, .034), (-.040, .0170, -.034, .036), (-.080, .0105, -.045, .052),
        (-.112, .0062, -.060, .078), (-.128, .0040, -.066, .088), (-.150, .0004, -.064, .086)]
Z = np.linspace(0, 1, 7)
for side in (1, -1):
    P = [[(side * h * (1 - .10 * abs(2 * z - 1) ** 3), y - (.012 * (1 - (2 * z - 1) ** 2) if i >= 6 else 0) + (.010 * abs(2 * z - 1) ** 2 if i == 7 else 0), a + (b - a) * z) for z in Z] for i, (y, h, a, b) in enumerate(ROWS)]
    U = [[on(IRON, .5 + (a + (b - a) * z) / .165, (.050 - y) / .200 if i < 7 else 1.) for z in Z] for i, (y, h, a, b) in enumerate(ROWS)]
    axe.grid(P, U, [[1.0 if 1 <= i else .8 for z in Z] for i in range(len(ROWS))], flip=side < 0)
for z, way in ((0, False), (1, True)):                                             # its narrow sides
    P = [[(s * h * .90, y + (.010 if i == 7 else 0), (b if z else a)) for s in (-1, 1)] for i, (y, h, a, b) in enumerate(ROWS)]
    axe.grid(P, [[on(IRON, .05 + .1 * k, (.050 - y) / .2) for k in range(2)] for (y, h, a, b) in ROWS], [[.72] * 2] * len(ROWS), flip=way)
y, hh, a, b = ROWS[0]
axe.grid([[(-hh * .9, y, a), (hh * .9, y, a)], [(-hh * .9, y, b), (hh * .9, y, b)]], [[on(IRON, .1, .1), on(IRON, .3, .1)], [on(IRON, .1, .3), on(IRON, .3, .3)]], [[1.05] * 2] * 2, flip=True)

#        z      middle y  half x  half y
HAFTS = [(.020, .000, .0125, .0190), (.10, -.002, .0130, .0185), (.24, -.007, .0135, .0178), (.38, -.008, .0138, .0178), (.50, -.003, .0140, .0182), (.58, .002, .0148, .0200), (.632, .002, .0160, .0250), (.655, -.002, .0150, .0225), (.660, -.002, .0100, .0160)]
K = 8
P = [[(hx * math.cos(2 * math.pi * k / K + .39), my + hy * math.sin(2 * math.pi * k / K + .39), z) for k in range(K + 1)] for z, my, hx, hy in HAFTS]
axe.grid(P, [[on(HAFT, z / .66, k / K) for k in range(K + 1)] for z, *_ in HAFTS], soft=True)
z, my, hx, hy = HAFTS[-1]
axe.grid([[(0, my, z + .001)] * (K + 1), P[-1]], [[on(HAFT, .5, .5)] * (K + 1), [on(HAFT, .98, k / K) for k in range(K + 1)]], [[.8] * (K + 1)] * 2, flip=True)
axe.put(glb, 'Axe')

# the chopping block: a stump on its own roots, 34 cm high
block = Mesh()
K = 22
g = np.random.default_rng(9)
wob = np.array([1 + .045 * math.sin(3 * t + 1) + .03 * math.sin(5 * t + 2) + g.uniform(-.018, .018) for t in np.arange(K) / K * 2 * math.pi])
foot = np.array([max(0, math.sin(5 * t + .6)) ** 2 for t in np.arange(K) / K * 2 * math.pi])
R = .262
TALL = .34


def ring(y, grow, root=0.):
    r_ = R * wob * grow + root * foot
    return [(r_[k % K] * math.cos(2 * math.pi * k / K), y, r_[k % K] * math.sin(2 * math.pi * k / K)) for k in range(K + 1)]


rows = [(TALL, .985, 0), (TALL - .012, 1.015, 0), (.24, 1.0, 0), (.13, 1.015, .01), (.05, 1.06, .045), (-.03, 1.10, .11), (-.10, 1.12, .13)]
P = [ring(*r_) for r_ in rows]
U = [[on(BARK, k / K, min(1, (TALL - y) / (TALL + .1))) for k in range(K + 1)] for y, *_ in rows]
S = [[1.0] * (K + 1), [1.0] * (K + 1), [.95] * (K + 1), [.86] * (K + 1), [.70] * (K + 1), [.5] * (K + 1), [.4] * (K + 1)]
block.grid(P, U, S, soft=True, flip=False)
rim = np.array(P[0])
tops, tu = [], []
for q in (1., .62, .28, 0.):                                                       # worn hollow by the axe
    tops.append([(x * q, y - .010 * (1 - q) - (.002 if 0 < q < 1 else 0) * math.sin(k * 2.1), z * q) for k, (x, y, z) in enumerate(rim)])
    tu.append([on(TOP, .5 + .485 * q * math.cos(2 * math.pi * k / K), .5 + .485 * q * math.sin(2 * math.pi * k / K)) for k in range(K + 1)])
block.grid(tops, tu, [[1.0] * (K + 1)] * 4, flip=True)
block.put(glb, 'Block')

# the rake for the embers: a long handle and a half round blade, bent like a sickle, so that it never looks like a bar across a stick
rake = Mesh()
K = 7
HAFTS = [(.030, .000, .0100, .0100), (.10, .0, .0115, .0115), (.45, .002, .0125, .0125), (.80, .001, .0130, .0130), (.93, .0, .0150, .0150), (.955, .0, .0120, .0120)]
P = [[(hx * math.cos(2 * math.pi * k / K), my + hy * math.sin(2 * math.pi * k / K), z) for k in range(K + 1)] for z, my, hx, hy in HAFTS]
rake.grid(P, [[on(HAFT, z, k / K) for k in range(K + 1)] for z, *_ in HAFTS], soft=True)
rake.grid([[(0, 0, .956)] * (K + 1), P[-1]], [[on(HAFT, .5, .5)] * (K + 1), [on(HAFT, .98, k / K) for k in range(K + 1)]], [[.8] * (K + 1)] * 2, flip=True)
P = [[(.0145 * math.cos(2 * math.pi * k / K), .0145 * math.sin(2 * math.pi * k / K), z) for k in range(K + 1)] for z in (-.006, .085)]
rake.grid(P, [[on(IRON, .1 + .5 * i, .1 + .5 * k / K) for k in range(K + 1)] for i in range(2)], [[.9] * (K + 1)] * 2, soft=True)      # the iron sleeve
rake.grid([[(0, 0, -.007)] * (K + 1), P[0]], [[on(IRON, .2, .2)] * (K + 1), [on(IRON, .3, .1 + .4 * k / K) for k in range(K + 1)]], [[.8] * (K + 1)] * 2)
X = np.linspace(-1, 1, 9)
for side in (1, -1):
    P = [[(.080 * x, (.012 - .042 * x * x) if i == 0 else -.040 - .012 * x * x if i == 1 else -.082 + .014 * x * x, .034 * x * x + side * .0022 - .006 * i * (1 - x * x)) for x in X] for i in range(3)]
    U = [[on(IRON, .5 + .45 * x, (.10, .55, 1.)[i]) for x in X] for i in range(3)]
    rake.grid(P, U, [[.95] * 9] * 3, flip=side < 0)
rake.put(glb, 'Rake')
glb.save(os.path.join(OUT, 'wood.glb'))

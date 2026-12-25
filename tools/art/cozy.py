"""The little things that only make the cart nicer: a cushion for a log, a lantern on a bent branch, a cloth along the edge of the cart.
   python3 tools/art/cozy.py SCANS_DIR game/evening/art
Shapes in centimetres, saved in metres, Y up. The cushion is pale: the game gives every one its own colour."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans  # noqa: E402
from PIL import Image  # noqa: E402
from sdfkit import Glb, Noise, bake, box, mesh, normals_of, occlusion, picture, step, unwrap  # noqa: E402

SCANS, OUT = sys.argv[1:3]
N = Noise(5)
V3 = lambda *a: np.array(a, float)
W, H = 256, 256
sheet = np.zeros((H, W, 3))


def tile(name, w, h, sat, br, tint):
    c = np.clip(scans.grade(scans.read(os.path.join(SCANS, name)), sat, br, tint), 0, 1)
    return np.asarray(Image.fromarray((c * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


g = Glb()
g.material('Cozy')

# ------------------------------------------------------------ a cushion somebody has sat on
S = 128


def cushion(p):
    q = p + 1.2 * (N.fbm(p * .10, 1., 3) - .5)[..., None]
    r = np.hypot(q[..., 0] / 17, q[..., 2] / 14)
    d = box(q, (0, 4.6, 0), (17.5, 4.2, 14.5), 4.)
    d = d + 1.3 * np.exp(-(r / .55) ** 2) + 2.2 * step(.55, 1.25, r) * step(.6, 0, np.abs(q[..., 1] - 4.6) / 7)
    return np.maximum(d - .5, -p[..., 1])


v, t = mesh(cushion, (-24, -2, -20), (24, 13, 20), .8, 240)
v[:, 1] = np.maximum(v[:, 1], 0)
t = t[~(v[t][:, :, 1] < .15).all(1)]
n = normals_of(cushion, v, .4)
m, idx, uv = unwrap(v, t, 2, S)
v, n = v[m], n[m]
ao = occlusion(cushion, v, n, 4.)
scan = scans.Scan(os.path.join(SCANS, 'cloth_wool-coat'), .2, 2.3, (1., .98, .94), size=192)


def paint(at):
    p = at['p']
    c = scan.on(p, at['n'], 1 / 26.) * (.45 + .55 * at['ao'])[:, None]
    seam = np.exp(-((p[:, 1] - 4.4) / .7) ** 2)
    c = c * (1 - .45 * seam)[:, None]
    stripe = (np.abs(np.mod(p[:, 0] + 40, 9.) - 4.5) < 1.0) & (p[:, 1] > 5)      # stripes one way only
    return np.where(stripe[:, None], c * V3(.62, .60, .58), c)


sheet[:S, :S] = bake(S, uv, idx, dict(p=v, n=n, ao=ao), paint)
g.add('Cushion', v / 100, n, uv * S / [W, H], idx, 0)
print('Cushion', len(idx))

# ------------------------------------------------------------ strips: wood, iron, the flame's light, and the cloth
sheet[:32, 128:192] = tile('bark_dark-smooth', 64, 32, .8, 1.25, (1.05, .92, .8))
sheet[:32, 192:256] = tile('iron_worn-dark', 64, 32, .4, 1.1, (1., .95, .9))
yy = np.linspace(0, 1, 32)[:, None]
sheet[32:64, 128:192] = V3(1., .86, .60) * (1 - .55 * np.abs(yy - .55) ** 1.2)[..., None] * V3(1, .94, .82) ** (6 * np.abs(yy - .55))[..., None]
AREA = dict(wood=(128, 0, 64, 32), iron=(192, 0, 64, 32), glow=(128, 32, 64, 32), cloth=(0, 128, 256, 64))
cl = tile('cloth_wool-herringbone', 256, 64, .75, .86, (1.06, .52, .42))
pale = tile('cloth_linen', 256, 64, .9, 1.15, (1.12, .96, .70))
row = np.arange(64)[:, None, None]
cl = np.where((row > 40) & (row < 49), pale, cl) * np.where((row == 40) | (row == 49), .55, 1.)
cl = cl * np.where(row > 60, .6, 1.) * (.9 + .1 * np.sin(np.arange(256) * math.tau / 32))[None, :, None]
sheet[128:192] = cl


def on(u, what):
    x, y, w, h = AREA[what]
    return np.stack([(x + 1 + np.clip(u[:, 0], 0, 1) * (w - 2)) / W, (y + 1 + np.clip(u[:, 1], 0, 1) * (h - 2)) / H], -1)


class Heap:
    def __init__(self):
        self.v, self.n, self.u, self.t, self.k = [], [], [], [], 0

    def tube(self, pts, rs, what, sides=6, flat=False, caps=True):
        """round pieces one after the other along a line"""
        P = np.asarray(pts, float)
        rows = []
        for i, (c, r) in enumerate(zip(P, rs)):
            w = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
            w = w / np.linalg.norm(w)
            s = np.cross(w, V3(.13, .2, .97))
            s /= np.linalg.norm(s)
            q = np.cross(s, w)
            a = np.arange(sides + 1) * math.tau / sides
            rows.append((c + r * (np.cos(a)[:, None] * s + np.sin(a)[:, None] * q), np.cos(a)[:, None] * s + np.sin(a)[:, None] * q))
        far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
        far = far / max(far[-1], 1e-6)
        o = self.k
        for i, (a, b) in enumerate(rows):
            self.v.append(a), self.n.append(b), self.u.append(on(np.stack([np.linspace(0, 1, sides + 1), np.full(sides + 1, far[i])], -1), what))
        m = sides + 1
        tri = []
        for i in range(len(P) - 1):
            for k in range(sides):
                a, b, c, d = o + i * m + k, o + i * m + k + 1, o + (i + 1) * m + k, o + (i + 1) * m + k + 1
                tri += [[a, b, c], [b, d, c]]
        self.k += len(P) * m
        if caps:
            for i, s in ((0, -1), (len(P) - 1, 1)):
                w = (P[1] - P[0]) if i == 0 else (P[-1] - P[-2])
                w = s * w / np.linalg.norm(w)
                self.v.append(rows[i][0][:sides]), self.n.append(np.repeat(w[None], sides, 0))
                a = np.arange(sides) * math.tau / sides
                self.u.append(on(np.stack([.5 + .4 * np.cos(a), .5 + .4 * np.sin(a)], -1), what))
                tri += [[self.k, self.k + j, self.k + j + 1] for j in range(1, sides - 1)]
                self.k += sides
        self.t.append(np.array(tri))

    def save(self, name):
        v, n, u, t = np.concatenate(self.v), np.concatenate(self.n), np.concatenate(self.u), np.concatenate(self.t)
        f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])          # every face looks where its corners look
        bad = (f * n[t].mean(1)).sum(1) < 0
        t[bad] = t[bad][:, ::-1]
        g.add(name, v / 100, n, u, t, 0)
        print(name, len(t))


# a branch that somebody bent, pushed into the ground; the lantern hangs from its end, which is 0, 0, 0 of the lantern
END = V3(24, 163, 0)
b = Heap()
b.tube([(0, -8, 0), (-1.5, 50, 1), (1, 105, 0), (-.5, 150, 0), (3, 170, 0), (11, 178, 0), (20, 175.5, 0), (24.5, 167, 0)], [2.6, 2.3, 2.1, 1.8, 1.7, 1.5, 1.3, 1.0], 'wood', 6)
b.save('Branch')
l = Heap()
l.tube([(0, 3.4, 0), (1.3, 1.6, 0), (0, 0, 0)], [.35, .35, .35], 'iron', 4)
l.tube([(0, 0, 0), (0, -2.0, 0), (0, -6.5, 0)], [1.0, 1.6, 6.6], 'iron', 7)
l.tube([(0, -18.5, 0), (0, -20.5, 0)], [6.0, 5.6], 'iron', 7)
for k in range(5):
    a = k * math.tau / 5 + .3
    x, z = 5.2 * math.cos(a), 5.2 * math.sin(a)
    l.tube([(x, -6.2, z), (x, -18.8, z)], [.45, .45], 'iron', 3, caps=False)
l.save('Lamp')
s = Heap()
s.tube([(0, -8.0, 0), (0, -11, 0), (0, -15, 0), (0, -18.4, 0)], [2.4, 4.0, 4.0, 3.2], 'glow', 7)
s.save('Lamp_Glow')

# the cloth hangs over the edge: 160 long, the edge is at y 0, z 0, it hangs down in front (+z)
cols, long = 40, 160.
prof = [(-6.5, .25, 0.), (-.6, .3, .30), (.35, -.4, .34), (.8, -7, .60), (.9, -13, .80), (.9, -19, 1.)]
vv, uu, tt = [], [], []
for i in range(cols + 1):
    x = i / cols
    fold = math.sin(x * math.tau * 10) + .4 * math.sin(x * 31.0 + 1.)
    drop = 1.0 + .16 * abs(math.sin(x * math.pi * 10))
    for z, y, w in prof:
        hang = min(1., max(0., -y / 19.))
        vv.append((-long / 2 + long * x, y * (drop if hang > .5 else 1.), z + .9 * fold * hang + .4 * hang)), uu.append((x, w))
r = len(prof)
for i in range(cols):
    for j in range(r - 1):
        a, b_, c, d = i * r + j, (i + 1) * r + j, i * r + j + 1, (i + 1) * r + j + 1
        tt += [[a, c, b_], [b_, c, d]]
vv, uu, tt = np.array(vv), on(np.array(uu), 'cloth'), np.array(tt)
f = np.cross(vv[tt[:, 1]] - vv[tt[:, 0]], vv[tt[:, 2]] - vv[tt[:, 0]])
if f[:, 1].sum() + f[:, 2].sum() < 0:
    tt = tt[:, ::-1]
    f = -f
nn = np.zeros_like(vv)
for k in range(3):
    np.add.at(nn, tt[:, k], f)
nn /= np.linalg.norm(nn, axis=1, keepdims=True)
g.add('Cloth', vv / 100, nn, uu, tt, 0)
print('Cloth', len(tt))
picture(os.path.join(OUT, 'cozy.png'), sheet)
g.save(os.path.join(OUT, 'cozy.glb'))

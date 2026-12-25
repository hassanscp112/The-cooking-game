"""The wheelbarrow, a small sister of the food cart: a closed box of planks on two beams that run into the handles, an iron-shod wheel in front.
   python tools/art/barrow.py SCANS_DIR game/wood
Writes barrow.glb (Barrow, Barrow_Disc) and barrow.png, 256 x 256: six planks, two beams, iron, sawn end, wheel rim, worn handle.
Metres, Y up. Zero is the ground under its wheel; it stands on its legs, the cook is at +Z. What the game knows of it stands at the top
of game/wood/barrow.gd: change both. Nothing on it may form a cross: posts only at the ends of the planks, straps along them, nine spokes."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import grade, read, sawn, small  # noqa
from sdfkit import Glb, Noise, picture  # noqa

SCANS, OUT = sys.argv[1:3]
S = 256
LUM = np.array([.3, .59, .11])
N = Noise(23)
PLANKS = [(0, i * 26, 256, i * 26 + 26) for i in range(6)]
BEAMS = [(0, 156, 256, 176), (0, 176, 256, 196)]
IRON, END, RIM, WORN = (0, 196, 64, 256), (64, 196, 112, 244), (112, 196, 256, 220), (112, 220, 256, 256)


def scan(name, crop=None):
    return read(os.path.join(SCANS, name), crop)


def fit(c, w, h):
    return np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((w, h), Image.LANCZOS), float) / 255


def even(c, lo=2, hi=98):
    g = c @ LUM if c.ndim == 3 else c
    a, b = np.percentile(g, (lo, hi))
    return np.clip((g - a) / (b - a), 0, 1)


def ramp(g, *stops):
    g = np.clip(g, 0, 1) * (len(stops) - 1)
    s = np.array([[int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)] for h in stops])
    i = np.minimum(g.astype(int), len(stops) - 2)
    t = (g - i)[..., None]
    return s[i] * (1 - t) + s[i + 1] * t


def fibres(w, h, seed, fine=4.5, long_=70.):
    p = np.stack([*np.meshgrid(np.arange(h) / fine, np.arange(w) / long_, indexing='ij'), np.ones((h, w)) * seed], -1)
    f = N.fbm(p, 1., 3)
    return (f - f.min()) / np.ptp(f)


# ------------------------------------------------------------ the picture: the cart's dark spruce
sheet = np.zeros((S, S, 3))
WOOD = ('#1b110a', '#3a2415', '#5f3f24', '#83592f', '#a57a48')
r = np.random.default_rng(7)


def nail(c, x, y):
    c[y - 1:y + 2, x - 1:x + 2] = [.075, .065, .06]
    c[y - 1, x - 1:x + 1] = [.34, .32, .30]


rough = np.rot90(scan('wood_beam-rough'))                                          # its fibres now run along the plank
old = scan('wood_planks-dark-worn')
for i, box in enumerate(PLANKS):
    y0 = .02 + .155 * i
    g = .50 * even(fit(rough[int(y0 * 1024):int((y0 + .15) * 1024)], 256, 26)) + .16 * even(fit(old[60 + 90 * i:140 + 90 * i], 256, 26)) + .34 * fibres(256, 26, i * 3.1)
    c = ramp(.06 + .92 * g + r.uniform(-.05, .05), *WOOD) * np.array([1. + r.uniform(-.03, .05), 1., 1. + r.uniform(-.05, .03)])
    v = np.arange(26)
    c *= np.interp(v, [0, 1, 2, 23, 24, 25], [.34, .80, 1., 1., .74, .28])[:, None, None]
    c[2] *= 1.22                                                                    # the worn upper edge
    for x in (7, 248):
        for y in (7, 18):
            nail(c, x + int(r.integers(-1, 2)), y)
            c[y + 2:y + 6, x] *= .72                                                # rust ran down from it
    sheet[box[1]:box[3], box[0]:box[2]] = c
for i, box in enumerate(BEAMS):
    g = .56 * even(fit(rough[300 + 330 * i:420 + 330 * i], 256, 20)) + .44 * fibres(256, 20, 40 + i * 5, 3.6, 90.)
    c = ramp(.10 + .84 * g, *WOOD)
    c *= np.interp(np.arange(20), [0, 1, 2, 17, 18, 19], [.62, 1.20, 1.05, 1., .82, .50])[:, None, None]
    sheet[box[1]:box[3], box[0]:box[2]] = c
g = even(fit(scan('iron_worn-dark', (0, 0, .5, .5)), 64, 60))
c = ramp(.10 + .75 * g, '#131315', '#26272a', '#3d3d3e', '#5a5753')
q = np.clip((N.fbm(np.stack([np.mgrid[:60, :64][0] / 7., np.mgrid[:60, :64][1] / 7., np.zeros((60, 64))], -1), 1., 3) - .52) * 5, 0, .6)[..., None]
sheet[IRON[1]:IRON[3], IRON[0]:IRON[2]] = c * (1 - q) + np.array([.27, .135, .065]) * (.6 + .8 * g[..., None]) * q
end = fit(sawn(small(grade(scan('wood_end-grain-cracked', (.05, .07, .97, .92)), .8, .55, (1.10, .92, .72)))), 48, 48)
sheet[END[1]:END[3], END[0]:END[2]] = end
g = .5 * even(fit(rough[700:780], 144, 24)) + .5 * fibres(144, 24, 61, 4., 40.)
c = ramp(.10 + .84 * g, *WOOD)
for x in range(0, 144, 48):                                                        # where the pieces of the rim meet
    c[:, x:x + 2] *= .30
    nail(c, x + 8, 12)
    nail(c, (x + 41) % 144, 12)
c *= np.interp(np.arange(24), [0, 1, 22, 23], [.6, 1., 1., .5])[:, None, None]
sheet[RIM[1]:RIM[3], RIM[0]:RIM[2]] = c
g = even(fit(scan('wood_oiled-worn-table', (0, 0, .6, .3)), 144, 36))
sheet[WORN[1]:WORN[3], WORN[0]:WORN[2]] = ramp(.18 + .42 * g + .40 * fibres(144, 36, 77, 5., 50.), '#23140b', '#4a2d18', '#74492a', '#9b6c3e')
picture(os.path.join(OUT, 'barrow.png'), sheet)


# ------------------------------------------------------------ shapes
def on(box, u, v):
    return ((box[0] + 1. + u * (box[2] - box[0] - 2)) / S, (box[1] + .5 + v * (box[3] - box[1] - 1)) / S)


class Mesh:
    """colour: r shade, g 1 = flat face"""
    def __init__(self):
        self.v, self.n, self.u, self.c = [], [], [], []

    def face(self, p, u, s, away, soft=None):
        """a quad, seen from the side `away` points to. soft: a normal for each corner"""
        p = np.asarray(p, float)
        n = np.cross(p[2] - p[0], p[3] - p[1])
        n /= np.linalg.norm(n)
        turn = np.dot(n, away) < 0
        n = -n if turn else n
        s = [s] * 4 if np.ndim(s) == 0 else s
        for t in ((0, 1, 2), (0, 2, 3)):
            q = np.array([p[i] for i in t])
            if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) < 1e-9:
                continue
            for i in (t[::-1] if turn else t):
                self.v.append(p[i])
                self.n.append(n if soft is None else soft[i])
                self.u.append(u[i])
                self.c.append((s[i], 1. if soft is None else 0., 0., 1.))

    def put(self, name):
        v = np.array(self.v)
        print('%-12s %4d triangles  %s .. %s' % (name, len(v) // 3, v.min(0).round(3), v.max(0).round(3)))
        glb.add(name, v, np.array(self.n), np.array(self.u), np.arange(len(v)).reshape(-1, 3), 0, colours=np.array(self.c))


def slab(m, a, b, c, d, out, thick, box, u=(0., 1.), v=(0., 1.), shade=1., back=.80, ends=None):
    """a plank: a-b its lower edge, d-c its upper one, on the side it looks to (`out`); `thick` behind that"""
    a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
    out = np.asarray(out, float) / np.linalg.norm(out)
    A, B, C, D = (q - out * thick for q in (a, b, c, d))
    U = lambda x, y: on(box, u[0] + (u[1] - u[0]) * x, v[0] + (v[1] - v[0]) * y)
    broad = [U(0, 1), U(1, 1), U(1, 0), U(0, 0)]
    m.face([a, b, c, d], broad, shade, out)
    m.face([A, B, C, D], broad, shade * back, -out)
    up = (c + d - a - b) / 2
    long_ = (b + c - a - d) / 2
    m.face([d, c, C, D], [U(0, .16), U(1, .16), U(1, .32), U(0, .32)], shade * 1.12, up)
    m.face([a, b, B, A], [U(0, .16), U(1, .16), U(1, .32), U(0, .32)], shade * .55, -up)
    e = ends or [on(END, .1, .3), on(END, .9, .3), on(END, .9, .5), on(END, .1, .5)]
    m.face([a, d, D, A], e, shade * .85, -long_)
    m.face([b, c, C, B], e, shade * .85, long_)


def bar(m, pts, half, box, v=(0., 1.), shade=1., up=(0, 1, 0), corner=.22, end=END, u=(0., 1.)):
    """a beam through these points with its edges taken off. half: (half wide, half high, how round 0..1) for each point"""
    pts = np.asarray(pts, float)
    d = np.gradient(pts, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    far /= far[-1]
    rows, norm = [], []
    for q, w, (hx, hy, rnd) in zip(pts, d, half):
        x = np.cross(up, w)
        x /= np.linalg.norm(x)
        y = np.cross(w, x)
        k = corner * min(hx, hy)
        sq = [(hx - k, hy), (hx, hy - k), (hx, -hy + k), (hx - k, -hy), (-hx + k, -hy), (-hx, -hy + k), (-hx, hy - k), (-hx + k, hy)]
        ci = [(hx * math.sin(t), hy * math.cos(t)) for t in (np.arange(8) + .5) * math.pi / 4]
        o = [np.array(s_) * (1 - rnd) + np.array(c_) * rnd for s_, c_ in zip(sq, ci)]
        rows.append([q + x * a_ + y * b_ for a_, b_ in o])
        norm.append([(x * a_ / hx + y * b_ / hy) for a_, b_ in o])
    lit = [1.0, .92, .80, .62, .55, .62, .80, .92]                                  # top, sides, underneath
    for i in range(len(pts) - 1):
        rnd = half[i][2] > .5 and half[i + 1][2] > .5
        bx = WORN if rnd and end is not None else box
        for k in range(8):
            j = (k + 1) % 8
            v0, v1 = v[0] + (v[1] - v[0]) * (.04 + .92 * ((k % 4) / 4)), v[0] + (v[1] - v[0]) * (.04 + .92 * ((k % 4 + 1) / 4))
            q = [rows[i][k], rows[i + 1][k], rows[i + 1][j], rows[i][j]]
            u0, u1 = u[0] + (u[1] - u[0]) * far[i], u[0] + (u[1] - u[0]) * far[i + 1]
            nn = [norm[i][k], norm[i + 1][k], norm[i + 1][j], norm[i][j]]
            m.face(q, [on(bx, u0, v0), on(bx, u1, v0), on(bx, u1, v1), on(bx, u0, v1)], shade * (lit[k] + lit[j]) / 2, sum(nn), nn if rnd else None)
    if end is not None:
        for i, w in ((0, -d[0]), (-1, d[-1])):
            o = rows[i]
            uv = [on(end, .5 + .45 * math.sin(t), .5 - .45 * math.cos(t)) for t in (np.arange(8) + .5) * math.pi / 4]
            for f in ((0, 1, 2, 3), (0, 3, 4, 7), (4, 5, 6, 7)):
                m.face([o[k] for k in f], [uv[k] for k in f], shade * .9, w)


glb = Glb()
glb.j['materials'] = [dict(name='Barrow')]
AX = .250                                                                        # how high its axle is
SLOPE = .120                                                                     # beams and bed go up towards the cook
beam_y = lambda z: AX + SLOPE * z
beam_x = lambda z: .100 + .125 * z
BH, BW = .030, .022                                                              # half a beam
DECK = .022                                                                      # thick
floor = lambda z: beam_y(z) + BH + DECK                                          # the top of the bed
Z0, Z1 = .270, .955                                                              # the bed from the front board to the back board
wide = lambda z: .205 + (z - Z0) / (Z1 - Z0) * .040                              # half of it, inside

car = Mesh()
for e in (1, -1):
    # the beams, each one long piece: past the wheel, under the box, and thinner and rounder into the handles
    way = [(e * beam_x(z), beam_y(z) + lift, z) for z, lift in ((-.085, 0), (.40, 0), (1.02, 0), (1.17, .004), (1.30, .015), (1.42, .034), (1.548, .062))]
    bar(car, way, [(BW, BH, 0), (BW, BH, 0), (BW, BH, 0), (.0205, .0255, .35), (.0175, .0185, 1.), (.0165, .0170, 1.), (.0185, .0190, 1.)], BEAMS[0 if e > 0 else 1])
    # legs: one stout piece from beside the beam to the ground, out and back a little; its brace runs forward under the box
    hip, foot = np.array([e * (beam_x(.90) + BW + .024), beam_y(.90) + .030, .90]), np.array([e * .300, .002, .990])
    bar(car, [hip, hip + (foot - hip) * .5, foot], [(.024, .029, 0), (.024, .028, 0), (.021, .024, 0)], BEAMS[1], up=(0, 0, -1), shade=.92)
    knee = hip + (foot - hip) * .58
    top = np.array([e * (beam_x(.60) + .012), beam_y(.60) - BH + .006, .60])
    bar(car, [knee, (knee + top) / 2 + np.array([0, -.014, -.006]), top], [(.014, .020, 0)] * 3, BEAMS[0], shade=.80)
    # iron on the end of the beam, where the axle goes through
    x = e * (beam_x(0.) + BW + .0015)
    slab(car, (x, AX - .031, -.080), (x, AX - .019, .085), (x, AX + .041, .085), (x, AX + .029, -.080), (e, 0, 0), .003, IRON, (.05, .95), (.1, .5), 1.05)
    bar(car, [(e * (beam_x(0.) + BW), AX + .001, 0), (e * (beam_x(0.) + BW + .020), AX + .001, 0)], [(.017, .017, 1.)] * 2, IRON, (.3, .8), 1.15, end=None)
    c = [(e * (beam_x(0.) + BW + .020), AX + .001 + .017 * math.cos(t), .017 * math.sin(t)) for t in (np.arange(8) + .5) * math.pi / 4]
    for f in ((0, 1, 2, 3), (0, 3, 4, 7), (4, 5, 6, 7)):
        car.face([c[k] for k in f], [on(IRON, .3 + .04 * k, .6) for k in f], 1.25, (e, 0, 0))
# what holds the legs apart
z_, y_ = .955, .150
bar(car, [(-.290, y_, z_), (.290, y_, z_)], [(.016, .020, 0)] * 2, BEAMS[0], shade=.82)
# two bearers over the beams, under the bed
for z in (.330, .860):
    y = beam_y(z) + BH - .012
    bar(car, [(-wide(z) - .028, y, z), (wide(z) + .028, y, z)], [(.022, .013, 0)] * 2, BEAMS[1], shade=.85)

# the box. Every corner is worked out once, so that the boards meet
lean = lambda h: -.42 * h                                                         # the front board leans over the wheel
flare = .30                                                                      # and the sides lean out
HF, HS0, HS1, HB = .300, .235, .200, .165                                        # how high: front, sides in front, sides behind, back
P = lambda e, z, h, zh=0.: np.array([e * (wide(z) + flare * h), floor(z) + h, z + zh])
T = .020
for i in range(5):                                                                # the bed: five planks, all along
    a, b = -1 + .4 * i, -1 + .4 * (i + 1)
    h = r.uniform(-.0015, .0015)
    q = [(x * (wide(z) + .012), floor(z) + h, z) for x, z in ((a, Z0 - .02), (a, Z1 + .02), (b, Z1 + .02), (b, Z0 - .02))]
    slab(car, *q, (0, 1, -SLOPE), DECK, PLANKS[(i * 2 + 1) % 6], (0, 1) if i % 2 else (1, 0), shade=r.uniform(.84, .96), back=.55)


def wall(lo0, lo1, hi0, hi1, out, n, first, shade=1., cut=None):
    """n boards one over the other between these corners, on the inside; `out`: away from the wood in it"""
    cut = cut or [k / n for k in range(n + 1)]
    for k in range(n):
        s, t = cut[k], cut[k + 1]
        w = np.asarray(out, float) / np.linalg.norm(out)
        o = w * (T + (.0016 if k % 2 else 0.))
        q = [lo0 + (hi0 - lo0) * s, lo1 + (hi1 - lo1) * s, lo1 + (hi1 - lo1) * t, lo0 + (hi0 - lo0) * t]
        slab(car, *[p + o for p in q], w, T, PLANKS[(first + k) % 6], (0, 1) if (first + k) % 2 else (1, 0), shade=shade * r.uniform(.95, 1.05), back=.84)


for e in (1, -1):
    a, b = P(e, Z0, 0.), P(e, Z1, 0.)
    A, B = P(e, Z0, HS0, lean(HS0)), P(e, Z1, HS1, .030)
    n_ = np.cross(b - a, A - a)
    n_ *= np.sign(n_[0]) * e
    wall(a - (b - a) * .012, b + (b - a) * .012, A - (B - A) * .012, B + (B - A) * .012, n_, 2, 0 if e > 0 else 3)
    n_ /= np.linalg.norm(n_)
    # a post outside, at the front end of the boards, down to the bearer. None at the back: over the leg it made a cross with the beam
    for t, low in ((.045, -.055),):
        p0, p1 = a + (b - a) * t, A + (B - A) * t
        w = (p1 - p0) / np.linalg.norm(p1 - p0)
        s_ = np.cross(n_, w)
        lo, hi = p0 + w * low + n_ * (T + .0185), p1 + w * .010 + n_ * (T + .0185)
        slab(car, lo - s_ * .021, hi - s_ * .021, hi + s_ * .021, lo + s_ * .021, n_, .018, BEAMS[0], (.1, .45), (0, 1), .90)
f0, f1 = P(-1, Z0, 0.), P(1, Z0, 0.)
F0, F1 = P(-1, Z0, HF, lean(HF)), P(1, Z0, HF, lean(HF))
nf = np.cross(f1 - f0, F0 - f0)
nf *= -np.sign(nf[2])
over = np.array([.034, 0, 0])
wall(f0 - over, f1 + over, F0 - over, F1 + over, nf, 3, 1)
b0, b1 = P(-1, Z1, 0.), P(1, Z1, 0.)
B0, B1 = P(-1, Z1, HB, .030 * HB / HS1), P(1, Z1, HB, .030 * HB / HS1)
nb = np.cross(b1 - b0, B0 - b0)
nb *= np.sign(nb[2])
wall(b0, b1, B0, B1, nb, 1, 4)
# iron round the corners, along the boards
nf /= np.linalg.norm(nf)
for e in (1, -1):
    x = np.array([e, 0, 0.])
    for h in (.055, .185):
        c = P(e, Z0, h, lean(h))
        w = (F1 - f1) / np.linalg.norm(F1 - f1) * np.array([e, 1, 1])
        q = c + nf * (T + .0045) + x * .0365
        slab(car, q - x * .095 - w * .012, q - w * .012, q + w * .012, q - x * .095 + w * .012, nf, .003, IRON, (.05, .8), (.55, .85), 1.1)
        slab(car, q - w * .012, q - w * .012 - nf * .026, q + w * .012 - nf * .026, q + w * .012, x, .003, IRON, (.05, .3), (.55, .85), 1.0)
    a, b = P(e, Z0, 0.), P(e, Z1, 0.)
    A, B = P(e, Z0, HS0, lean(HS0)), P(e, Z1, HS1, .030)
    n_ = np.cross(b - a, A - a)
    n_ *= np.sign(n_[0]) * e / np.linalg.norm(n_)
    for t in (.24, .76):
        q0, q1 = a + (A - a) * t, b + (B - b) * t
        l = (q1 - q0) / np.linalg.norm(q1 - q0)
        w = np.cross(l, n_)
        w *= np.sign(w[1]) * .0125
        q = q1 + l * .0125 + n_ * (T + .0050)
        slab(car, q - l * .120 - w, q - w, q + w, q - l * .120 + w, n_, .003, IRON, (.05, .8), (.55, .85), 1.1)
        slab(car, q - w, q - w - n_ * .030, q + w - n_ * .030, q + w, l, .003, IRON, (.05, .3), (.55, .85), 1.0)
# two props from the beams to the ends of the front board
for e in (1, -1):
    top = P(e, Z0, .215, lean(.215)) + nf * (T + .012) - np.array([e * .030, 0, 0])
    bar(car, [(e * (beam_x(.075) + .002), beam_y(.075) + BH - .006, .075), top], [(.013, .015, 0)] * 2, BEAMS[1], shade=.88)
car.put('Barrow')

# the wheel: nine spokes, a wooden rim, an iron tyre. Zero is its middle, it turns round X
wheel = Mesh()
K = 27
R = AX - .002
t_ = np.arange(K + 1) / K * 2 * math.pi
ring = lambda q, x: [np.array([x, q * math.cos(t), q * math.sin(t)]) for t in t_]


def hoop(r0, x0, r1, x1, away, box, v, shade, turns=1):
    A, B = ring(r0, x0), ring(r1, x1)
    for k in range(K):
        u0, u1 = (k / K * turns) % 1., (k / K * turns) % 1. + turns / K
        m_ = (A[k] + A[k + 1]) / 2
        d = np.array([away[0], 0, 0]) + away[1] * np.array([0, m_[1], m_[2]]) / max(np.linalg.norm(m_[1:]), 1e-6)
        wheel.face([A[k], A[k + 1], B[k + 1], B[k]], [on(box, u0, v[0]), on(box, min(1, u1), v[0]), on(box, min(1, u1), v[1]), on(box, u0, v[1])], shade, d)


for e in (1, -1):
    hoop(.186, e * .023, R - .012, e * .025, (e, 0), RIM, (0, 1), 1.0, 3)
    hoop(R - .012, e * .025, R - .010, e * .028, (e, -1), IRON, (.1, .15), 1.1, 3)
    hoop(R - .010, e * .028, R, e * .028, (e, 0), IRON, (.2, .4), 1.25, 3)
hoop(.186, -.023, .186, .023, (0, -1), RIM, (.1, .9), .62, 3)
hoop(R, -.028, R, .028, (0, 1), IRON, (.1, .9), .95, 3)
for i in range(9):
    a = 2 * math.pi * (i + .5) / 9
    d, s_ = np.array([0, math.cos(a), math.sin(a)]), np.array([0, -math.sin(a), math.cos(a)])
    p0, p1 = d * .036, d * .190
    q = lambda p, k, x, w, t: p + s_ * w * k + np.array([x * t, 0, 0])
    ro = [[q(p, k, x, w, t) for k, x in ((-1, 1), (1, 1), (1, -1), (-1, -1))] for p, w, t in ((p0, .0145, .0145), (p1, .0115, .0110))]
    for k in range(4):
        j = (k + 1) % 4
        n_ = [np.array([1., 0, 0]), s_, np.array([-1., 0, 0]), -s_][k]
        wheel.face([ro[0][k], ro[1][k], ro[1][j], ro[0][j]], [on(BEAMS[i % 2], .1 * i, .1), on(BEAMS[i % 2], .1 * i + .15, .1), on(BEAMS[i % 2], .1 * i + .15, .9), on(BEAMS[i % 2], .1 * i, .9)], 1.0 if k % 2 == 0 else .74, n_)
K9 = 9
hub = [(-.074, .000, .8), (-.074, .026, .8), (-.060, .037, .95), (-.022, .046, 1.), (.022, .046, 1.), (.060, .037, .95), (.074, .026, .8), (.074, .000, .8)]
for (x0, r0, s0), (x1, r1, s1) in zip(hub, hub[1:]):
    for k in range(K9):
        a, b = 2 * math.pi * k / K9, 2 * math.pi * (k + 1) / K9
        c = [(x0, r0 * math.cos(a), r0 * math.sin(a)), (x1, r1 * math.cos(a), r1 * math.sin(a)), (x1, r1 * math.cos(b), r1 * math.sin(b)), (x0, r0 * math.cos(b), r0 * math.sin(b))]
        m_ = (a + b) / 2
        bx = IRON if abs(x0) > .05 or abs(x1) > .05 else BEAMS[0]
        n_ = np.array([(abs(x0 + x1) > .08) * np.sign(x0 + x1) * (1. if r0 == 0 or r1 == 0 else .3), math.cos(m_) * (r0 + r1 > .03 and not (r0 == 0 or r1 == 0)), math.sin(m_) * (r0 + r1 > .03 and not (r0 == 0 or r1 == 0))])
        wheel.face(c, [on(bx, .1 + .08 * k, .1), on(bx, .1 + .08 * k, .7), on(bx, .18 + .08 * k, .7), on(bx, .18 + .08 * k, .1)], (s0 + s1) / 2, n_)
for e in (1, -1):                                                                 # the axle
    for k in range(6):
        a, b = 2 * math.pi * k / 6, 2 * math.pi * (k + 1) / 6
        wheel.face([(e * .070, .012 * math.cos(a), .012 * math.sin(a)), (e * .084, .012 * math.cos(a), .012 * math.sin(a)), (e * .084, .012 * math.cos(b), .012 * math.sin(b)), (e * .070, .012 * math.cos(b), .012 * math.sin(b))], [on(IRON, .2, .2)] * 4, .9, (0, math.cos((a + b) / 2), math.sin((a + b) / 2)))
wheel.put('Barrow_Disc')                                                          # (Godot makes a car's wheel of whatever is called _wheel)
glb.save(os.path.join(OUT, 'barrow.glb'))
for n, v in (('HANDS', (0, round(beam_y(1.475) + .0455, 3), 1.475)), ('AXLE', AX), ('floor', (round(floor(0), 3), SLOPE)), ('handle', (round(beam_x(1.42), 3), round(beam_x(1.548), 3)))):
    print(n, v)

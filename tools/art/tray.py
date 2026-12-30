"""The tray that carries what was cut or cooked: three worn planks in a dark frame, open enough at its long sides for everything to slide off, a round
handle at each short end.
   python tools/art/tray.py SCANS_DIR game/tray
Writes tray.glb (Carry_Tray) and tray.png, and stand.glb (Tray_Stand), where one is set down beside the tripod, and stand.png; both 128 x 128. Metres, Y up; zero is the middle of its foot, -Z a long side, the handles are at -X and +X.
The numbers here stand on its card in game/tray/part.gd too: change both. Nothing on it may form a cross: the joints of the planks run all along."""
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import read, sawn, small, grade  # noqa: E402
from sdfkit import Glb, Noise, picture  # noqa: E402

SCANS, OUT = sys.argv[1:3]
S = 128
N = Noise(5)
LUM = np.array([.3, .59, .11])
PLANK = [(0, i * 20, 128, i * 20 + 20) for i in range(3)]                          # left, top, right, bottom
FRAME, FRAME2 = (0, 60, 128, 74), (0, 74, 128, 88)
WORN, END, IRON = (0, 88, 88, 108), (88, 88, 128, 128), (0, 108, 88, 128)

FX, FZ, FLOOR = .178, .174, .016                                                  # half of what things lie on, and how high that is
SIDE = .190                                                                       # half its depth, with the frame
LIP = .0235                                                                       # the long sides: 7 mm over the floor, everything slides over that
WALL, WX = .044, .190                                                             # the short sides
BX, BY, BR = .2360, .0440, .0135                                                  # the handles
EAR = .098                                                                        # half the length between the two ears that hold one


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


def fibres(w, h, seed, fine=3., long_=45.):
    p = np.stack([*np.meshgrid(np.arange(h) / fine, np.arange(w) / long_, indexing='ij'), np.ones((h, w)) * seed], -1)
    f = N.fbm(p, 1., 3)
    return (f - f.min()) / np.ptp(f)


# ------------------------------------------------------------ the picture
sheet = np.zeros((S, S, 3))
r = np.random.default_rng(11)
top = scan('wood_oiled-worn-table')
rough = np.rot90(scan('wood_beam-rough'))
for i, b in enumerate(PLANK):                                                      # lighter than the cart's table, so that what lies on it is easy to see
    g = .45 * even(fit(top[40 + 320 * i:200 + 320 * i], 128, 20)) + .55 * fibres(128, 20, 9 + i * 4.3)
    c = ramp(.16 + .76 * g + r.uniform(-.04, .04), '#3a2516', '#6a4527', '#8f6338', '#ab7f4e', '#bd9562')
    for k in range(5):                                                             # scratched by knives, all of them roughly along
        x, y, l_ = int(r.integers(6, 80)), int(r.integers(4, 16)), int(r.integers(14, 40))
        for t in range(l_):
            yy = int(y + t * (.06 if k % 2 else -.05))
            if 1 < yy < 18 and x + t < 126:
                c[yy, x + t] *= .80
    v = np.arange(20)
    c *= np.interp(v, [0, 1, 2, 17, 18, 19], [.40, .84, 1., 1., .82, .36])[:, None, None]
    sheet[b[1]:b[3], b[0]:b[2]] = c
yy, xx = np.mgrid[:60, :128]
for x, y, q in ((34, 24, 15), (92, 41, 12)):                                       # where wet onions and beets have lain
    d = np.hypot(xx - x, yy - y) / q + .5 * (N.fbm(np.stack([yy / 9., xx / 9., np.full(xx.shape, 3.)], -1), 1., 3) - .5)
    sheet[:60] *= (1 - .20 * np.clip((1 - d) * 4, 0, 1))[..., None] * np.array([1., .97, .94]) ** np.clip((1 - d) * 4, 0, 1)[..., None]
for i, b in enumerate((FRAME, FRAME2)):
    g = .5 * even(fit(rough[200 + 400 * i:300 + 400 * i], 128, 14)) + .5 * fibres(128, 14, 30 + i * 5)
    c = ramp(.10 + .80 * g, '#1b110a', '#3a2415', '#5a3b22', '#7a532e')
    c *= np.interp(np.arange(14), [0, 1, 2, 11, 12, 13], [.72, 1.25, 1.06, 1., .84, .50])[:, None, None]
    sheet[b[1]:b[3], b[0]:b[2]] = c
g = .4 * even(fit(top[600:760, :700], 88, 20)) + .6 * fibres(88, 20, 71, 4., 40.)
sheet[WORN[1]:WORN[3], WORN[0]:WORN[2]] = ramp(.16 + .74 * g, '#2a1a0f', '#4f3019', '#7a4e2b', '#a06f40')
end = fit(sawn(small(grade(scan('wood_end-grain-cracked', (.05, .07, .97, .92)), .8, .55, (1.10, .92, .72)))), 40, 40)
sheet[END[1]:END[3], END[0]:END[2]] = end
g = even(fit(scan('iron_worn-dark', (0, 0, .5, .2)), 88, 20))
sheet[IRON[1]:IRON[3], IRON[0]:IRON[2]] = ramp(.14 + .74 * g, '#151517', '#2a2b2d', '#434343', '#625e5a')
picture(os.path.join(OUT, 'tray.png'), sheet)


# ------------------------------------------------------------ the shape
def on(b, u, v):
    u, v = min(max(u, 0), 1), min(max(v, 0), 1)
    return ((b[0] + .7 + u * (b[2] - b[0] - 1.4)) / S, (b[1] + .5 + v * (b[3] - b[1] - 1)) / S)


V_, N_, U_ = [], [], []


def face(p, uv, out, soft=None):
    p = np.asarray(p, float)
    n = np.zeros(3)
    for i in range(1, len(p) - 1):
        n += np.cross(p[i] - p[0], p[i + 1] - p[0])
    n /= np.linalg.norm(n)
    k = list(range(len(p)))
    if n @ np.asarray(out, float) < 0:
        n, k = -n, k[::-1]
    for i in range(1, len(k) - 1):
        for j in (k[0], k[i], k[i + 1]):
            V_.append(p[j]), N_.append(n if soft is None else soft[j]), U_.append(uv[j])


def prism(outline, z0, z1, side, cap, axis='z', caps=(True, True)):
    """an outline (a, y) drawn out along z, or along x"""
    P = (lambda a, y, z: (a, y, z)) if axis == 'z' else (lambda a, y, z: (z, y, a))
    c = np.mean(outline, 0)
    n = len(outline)
    lens = np.array([np.linalg.norm(np.subtract(outline[(i + 1) % n], outline[i])) for i in range(n)])
    at = 0.
    for i in range(n):
        a, b = outline[i], outline[(i + 1) % n]
        d = np.subtract(b, a)
        o = np.array([d[1], -d[0]])
        if o @ (np.add(a, b) / 2 - c) < 0:
            o = -o
        v0, v1 = (at / lens.sum()), (at + lens[i]) / lens.sum()
        at += lens[i]
        if o[1] < -.9 * np.linalg.norm(o) and max(a[1], b[1]) < .001:              # nobody sees its foot
            continue
        face([P(*a, z0), P(*a, z1), P(*b, z1), P(*b, z0)], [on(side, 0, v0), on(side, 1, v0), on(side, 1, v1), on(side, 0, v1)], P(o[0], o[1], 0))
    q = np.asarray(outline)
    lo, hi = q.min(0), q.max(0)
    uv = [on(cap, *((p - lo) / (hi - lo))) for p in q]
    for z, s, yes in ((z0, -1, caps[0]), (z1, 1, caps[1])):
        if yes:
            face([P(*p, z) for p in outline], uv, P(0, 0, s))


# three planks, never quite of one height, with a dark joint between them
w = 2 * FZ / 3
for i in range(3):
    z0, z1 = -FZ + i * w + .0008, -FZ + (i + 1) * w - .0008
    y = FLOOR - (.0009 if i == 1 else 0.)
    face([(-FX, y, z0), (FX, y, z0), (FX, y, z1), (-FX, y, z1)], [on(PLANK[i], 0, 0), on(PLANK[i], 1, 0), on(PLANK[i], 1, 1), on(PLANK[i], 0, 1)], (0, 1, 0))
    face([(-FX, .004, z0), (FX, .004, z0), (FX, .004, z1), (-FX, .004, z1)], [on(PLANK[i], 1, 0), on(PLANK[i], 0, 0), on(PLANK[i], 0, 1), on(PLANK[i], 1, 1)], (0, -1, 0))
# the long sides: low, and sloping inwards, so that a heap slides over them. Their ends run on as ears and hold the handles
for s in (-1, 1):
    prism([(s * FZ, FLOOR - .002), (s * (FZ + .007), LIP), (s * SIDE, LIP), (s * SIDE, 0.), (s * FZ, 0.)], -WX, WX, FRAME, END, 'x')
# the short sides, higher, their upper edge falling towards the corners
for s in (-1, 1):
    t = np.linspace(-1, 1, 9)
    high = lambda q: LIP + (WALL - LIP) * (1 - abs(q) ** 3.2)
    for q0, q1 in zip(t, t[1:]):
        z0, z1, h0, h1 = q0 * SIDE, q1 * SIDE, high(q0), high(q1)
        a, b = s * FX, s * WX
        u0, u1 = (q0 + 1) / 2, (q1 + 1) / 2
        face([(a, FLOOR - .002, z0), (a, FLOOR - .002, z1), (a, h1, z1), (a, h0, z0)], [on(FRAME2, u0, 1), on(FRAME2, u1, 1), on(FRAME2, u1, .1), on(FRAME2, u0, .1)], (-s, 0, 0))
        face([(b, 0, z0), (b, 0, z1), (b, h1, z1), (b, h0, z0)], [on(FRAME2, u0, 1), on(FRAME2, u1, 1), on(FRAME2, u1, .1), on(FRAME2, u0, .1)], (s, 0, 0))
        face([(a, h0, z0), (a, h1, z1), (b, h1, z1), (b, h0, z0)], [on(FRAME2, u0, .02), on(FRAME2, u1, .02), on(FRAME2, u1, .2), on(FRAME2, u0, .2)], (0, 1, 0))
    # two iron ears, and the round handle between them, thicker in its middle
    for e in (-1, 1):
        ear = [(s * (WX - .001), .012), (s * (WX - .001), .040), (s * (BX - .004), BY + .017), (s * (BX + .010), BY + .013), (s * (BX + .014), BY), (s * (BX + .008), BY - .014), (s * (BX - .010), BY - .018)]
        prism(ear, *sorted((e * EAR, e * (EAR + .009))), IRON, IRON)
    rows = [(-EAR, .0112), (-.060, .0128), (0., BR + .0005), (.060, .0128), (EAR, .0112)]
    k = 8
    for (z0, r0), (z1, r1) in zip(rows, rows[1:]):
        for i in range(k):
            a0, a1 = math.tau * i / k, math.tau * (i + 1) / k
            c = [(math.cos(a0), math.sin(a0)), (math.cos(a1), math.sin(a1))]
            p = [(s * BX + c[0][0] * r0, BY + c[0][1] * r0, z0), (s * BX + c[1][0] * r0, BY + c[1][1] * r0, z0), (s * BX + c[1][0] * r1, BY + c[1][1] * r1, z1), (s * BX + c[0][0] * r1, BY + c[0][1] * r1, z1)]
            n = [np.array((*c[0], 0.)), np.array((*c[1], 0.)), np.array((*c[1], 0.)), np.array((*c[0], 0.))]
            U = lambda z, j: on(WORN, (z + EAR) / (2 * EAR), abs((j % k) * 2 / k - 1) if j < k else 1.)
            face(p, [U(z0, i), U(z0, i + 1), U(z1, i + 1), U(z1, i)], n[0] + n[1], n)

g = Glb()
g.j['materials'] = [dict(name='Tray')]
v = np.array(V_)
g.add('Carry_Tray', v, np.array(N_), np.array(U_), np.arange(len(v)).reshape(-1, 3), 0)
print(len(v) // 3, 'triangles', v.min(0).round(3), v.max(0).round(3))
g.save(os.path.join(OUT, 'tray.glb'))


# ------------------------------------------------------------ the stand beside the tripod: a thick split slab on four splayed legs. No bars between them: they would cross
SX, SZ, TOP, THICK = .300, .230, .75, .062
SLAB, RIND, LEG, CUT = (0, 0, 128, 76), (0, 76, 128, 90), (0, 90, 88, 128), (88, 90, 128, 128)
sheet = np.zeros((S, S, 3))
g = .55 * even(fit(rough[60:660], 128, 76)) + .45 * np.vstack([fibres(128, 38, 101, 4., 60.), fibres(128, 38, 107, 4., 60.)])
c = ramp(.10 + .78 * g, '#1f140c', '#402817', '#5f4027', '#7d5936', '#96714a')
yy, xx = np.mgrid[:76, :128]
q = np.hypot((xx - 62) / 50., (yy - 37) / 30.)                                     # rubbed pale where trays are pushed on and off
c *= (1 + .22 * np.clip(1.15 - q, 0, .6) / .6)[..., None]
for x0, y0, l_, d in ((8, 21, 44, .10), (74, 50, 48, -.07), (92, 12, 30, .05)):    # dry splits, all along the grain
    for t in range(l_):
        y = int(y0 + t * d + 1.2 * math.sin(t * .35))
        c[y, x0 + t] *= .38
        c[y + 1, x0 + t] *= 1.12
sheet[:76] = c
g = .5 * even(fit(rough[880:1000], 128, 14)) + .5 * fibres(128, 14, 131)
sheet[76:90] = ramp(.06 + .74 * g, '#150e09', '#2c1c11', '#472e1b', '#634428') * np.interp(np.arange(14), [0, 1, 3, 11, 13], [1.45, 1.2, 1., .8, .5])[:, None, None]
g = .5 * even(fit(rough[420:860, 100:1000], 88, 38)) + .5 * fibres(88, 38, 151, 3., 50.)
sheet[90:, :88] = ramp(.08 + .76 * g, '#170f09', '#322013', '#4e3420', '#6c4b2d')
sheet[90:, 88:] = fit(sawn(small(grade(scan('wood_end-grain-cracked', (.05, .07, .97, .92)), .62, .55, (1.10, .92, .72)))), 40, 38)
picture(os.path.join(OUT, 'stand.png'), sheet)

for a in (V_, N_, U_):
    a.clear()
r = np.random.default_rng(4)
ring = []
for x, z in ((-1, -.72), (-.93, -.97), (-.45, -1), (.10, -.985), (.62, -1), (.94, -.96), (1, -.66), (.985, 0), (1, .70), (.92, .97), (.40, 1), (-.20, .985), (-.70, 1), (-.95, .95), (-1, .60), (-.985, -.05)):
    ring.append((x * SX, z * SZ))
n = len(ring)
flat = lambda p: on(SLAB, (p[0] / SX + 1) / 2, (p[1] / SZ + 1) / 2)
inner = [(x * .975, z * .968) for x, z in ring]                                    # its edge is worn round
face([(x, TOP, z) for x, z in inner], [flat(p) for p in inner], (0, 1, 0))
low = [(x * (.93 + .03 * r.uniform()), z * (.90 + .04 * r.uniform())) for x, z in ring]
face([(x, TOP - THICK, z) for x, z in low], [flat(p) for p in low], (0, -1, 0))
run = np.cumsum([0] + [math.dist(ring[i], ring[(i + 1) % n]) for i in range(n)])
for i in range(n):
    j = (i + 1) % n
    o = ((ring[i][0] + ring[j][0]), 0., (ring[i][1] + ring[j][1]))
    long_ = lambda k: (run[k] / .64) % 1.
    u0 = long_(i)
    u1 = u0 + (run[i + 1] - run[i]) / .64
    if u1 > 1:
        u0, u1 = 1 - (u1 - u0), 1.
    a, b = ring[i], ring[j]
    face([(inner[i][0], TOP, inner[i][1]), (inner[j][0], TOP, inner[j][1]), (b[0], TOP - .008, b[1]), (a[0], TOP - .008, a[1])], [on(RIND, u0, 0), on(RIND, u1, 0), on(RIND, u1, .16), on(RIND, u0, .16)], (o[0], .3, o[2]))
    face([(a[0], TOP - .008, a[1]), (b[0], TOP - .008, b[1]), (low[j][0], TOP - THICK, low[j][1]), (low[i][0], TOP - THICK, low[i][1])], [on(RIND, u0, .16), on(RIND, u1, .16), on(RIND, u1, 1), on(RIND, u0, 1)], o)
for sx in (-1, 1):
    for sz in (-1, 1):                                                             # a leg, thicker below its shoulder, a little crooked, no two alike
        foot = np.array([sx * (.248 + r.uniform(-.008, .008)), 0., sz * (.186 + r.uniform(-.006, .006))])
        head = np.array([sx * .205, TOP - THICK + .004, sz * .140])
        knee = foot * .45 + head * .55 + np.array([r.uniform(-.008, .008), 0., r.uniform(-.006, .006)])
        turn = r.uniform(0, 1.)
        rows = [(foot, .027), (knee, .031), (head, .034)]
        k = 7
        for (p0, r0), (p1, r1), v0, v1 in zip(rows, rows[1:], (1., .5), (.5, 0.)):
            for i in range(k):
                a0, a1 = turn + math.tau * i / k, turn + math.tau * (i + 1) / k
                d0, d1 = np.array([math.cos(a0), 0., math.sin(a0)]), np.array([math.cos(a1), 0., math.sin(a1)])
                face([p0 + d0 * r0, p0 + d1 * r0, p1 + d1 * r1, p1 + d0 * r1], [on(LEG, v0, i / k), on(LEG, v0, (i + 1) / k), on(LEG, v1, (i + 1) / k), on(LEG, v1, i / k)], d0 + d1, [d0, d1, d1, d0])
g = Glb()
g.j['materials'] = [dict(name='Stand')]
v = np.array(V_)
g.add('Tray_Stand', v, np.array(N_), np.array(U_), np.arange(len(v)).reshape(-1, 3), 0)
print(len(v) // 3, 'triangles', v.min(0).round(3), v.max(0).round(3))
g.save(os.path.join(OUT, 'stand.glb'))

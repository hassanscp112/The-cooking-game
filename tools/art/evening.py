"""What the evening needs on the counter: the slips, the coins and the clay jar they go into.
   python3 tools/art/evening.py SCANS_DIR game/evening/art
Metres, Y up. The jar stands on its zero; a coin lies on its zero, the spoon up; a slip leans over its zero in the
groove of the rail, the written side looks to -Z, where the cooks are.
Nothing here may look like a cross, and no coin has a head on it."""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scans
from sdfkit import Glb

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
R = np.random.RandomState(4)
save = lambda a, n: Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, n))


def wave(n, k, amp):
    """a line that wobbles, 0 at both ends' average"""
    x = np.linspace(0, 1, n)
    return sum(amp / (i + 1) * math.sin(R.rand() * 6.3) * np.sin(2 * math.pi * (k * (i + 1) * x + R.rand())) for i in range(4))


# ---------------------------------------------------------------- paper: a creased one, tea brown, darker where hands were

W, H = 256, 180
c = scans.read(os.path.join(SCANS, 'paper_creased'), (0, 0, .8, .8), 512)
c = scans.grade(c, .25, 1.0)
g = np.asarray(Image.fromarray((c[..., :3].mean(-1) * 255).astype(np.uint8)).resize((W, H), Image.LANCZOS), float) / 255
g = (g - g.mean()) * 1.5 + 1.0
y, x = np.mgrid[:H, :W]
edge = np.minimum(np.minimum(x, W - 1 - x), np.minimum(y, H - 1 - y))
paper = np.array([.80, .69, .49]) * g[..., None]
paper *= (1 - .32 * np.exp(-edge / 9.))[..., None] * (1 + .05 * wave(W, 2, 1.))[None, :, None]
for _ in range(5):                                                         # fat spots
    a, b, r = R.rand() * W, R.rand() * H, 8 + 16 * R.rand()
    paper *= (1 - .10 * np.clip(1 - np.hypot(x - a, y - b) / r, 0, .4) / .4)[..., None]
paper += R.normal(0, .012, (H, W, 1))
save(paper, 'paper.png')

# ---------------------------------------------------------------- whose slip it is: ink drawings, 28 dots, made so that five of them can't be mixed up

N = 28
names = ['wanderer', 'lantern', 'sleeper', 'door', 'nest', 'other',
         'kid_egg', 'kid_bee', 'kid_pot', 'kid_pillow', 'kid_spoon', 'kid_light']      # children after all others, so that nobody's place moves
sheet = Image.new('L', (N * len(names), N), 0)


def hood(d, x, y, w, h, thick=1):
    d.ellipse([x - w, y - h, x + w, y + h], outline=255, width=thick)
    d.ellipse([x - w + 3, y - h + 4, x + w - 3, y + h - 2], fill=255)


for i, n in enumerate(names):
    im = Image.new('L', (N, N), 0)
    d = ImageDraw.Draw(im)
    if n == 'wanderer':                                                    # a giant spoon on its back
        hood(d, 10, 16, 7, 8)
        d.arc([1, 20, 19, 36], 200, 340, fill=255)
        d.ellipse([18, 1, 26, 11], outline=255, width=2)
        d.line([21, 11, 18, 24], fill=255, width=2)
    elif n == 'lantern':                                                   # the tip of the hood is a hook with a light on it
        hood(d, 10, 19, 6, 7)
        d.line([5, 15, 8, 7, 12, 3, 18, 3, 20, 6], fill=255, width=1)
        d.line([14, 15, 13, 9, 15, 6, 18, 5], fill=255, width=1)
        d.rectangle([18, 8, 23, 15], outline=255)
        d.rectangle([20, 10, 21, 13], fill=255)
        d.line([17, 7, 24, 7], fill=255)
    elif n == 'sleeper':                                                   # the quilt over its shoulders
        hood(d, 14, 9, 7, 8)
        d.rectangle([6, 16, 22, 18], fill=0)
        d.polygon([(5, 16), (23, 16), (27, 27), (1, 27)], outline=255)
        d.line([4, 21, 24, 21], fill=255)
        for a, b, k in [(11, 16, 21), (14, 21, 27), (17, 16, 21), (7, 21, 27), (21, 21, 27)]:      # no seam goes on where another line ends: that would be a cross
            d.line([a, b, a, k], fill=255)
    elif n == 'door':                                                      # small, with its own front door
        d.rectangle([10, 1, 25, 27], outline=255)
        for a in (14, 21):
            d.line([a, 2, a, 10], fill=255)
        d.ellipse([22, 16, 23, 17], fill=255)
        ImageDraw.Draw(im).ellipse([2, 11, 16, 27], fill=0)
        hood(d, 9, 19, 6, 7)
    elif n == 'nest':                                                      # and a nest on its head
        hood(d, 14, 18, 7, 8)
        d.arc([5, -3, 23, 11], 10, 170, fill=255, width=2)
        for a, b, k, l in [(3, 3, 9, 6), (4, 7, 12, 5), (25, 3, 18, 6), (24, 7, 15, 5), (8, 9, 20, 7), (10, 3, 17, 4)]:
            d.line([a, b, k, l], fill=255)
    elif n == 'other':
        hood(d, 14, 14, 9, 11)
    else:                                                                  # the children: small, and what each one has of its parent is as big as they are
        x, y = {'kid_pillow': (8, 20), 'kid_spoon': (10, 20), 'kid_light': (9, 20)}.get(n, (14, 20))
        if n == 'kid_bee':                                                 # wings behind it, stripes one way, feelers that hang to the sides
            for a in (5, 23):
                d.ellipse([a - 4, 14, a + 4, 22], outline=255)
            d.ellipse([8, 11, 20, 27], fill=0)
        d.ellipse([x - 5, y - 7, x + 5, y + 7], outline=255)               # so small that a round face would come out as a cross: it is drawn as a square one, without its corners
        d.rectangle([x - 2, y - 3, x + 2, y + 4], fill=255)
        d.line([x - 1, y - 4, x + 1, y - 4], fill=255)
        if n == 'kid_egg':                                                 # the shell it came out of is still on its head
            d.rectangle([7, 2, 21, 16], fill=0)
            d.arc([7, 1, 21, 23], 180, 360, fill=255)
            d.line([7, 12, 9, 15, 11, 12, 14, 15, 17, 12, 19, 15, 21, 12], fill=255)
            d.line([16, 3, 14, 5, 16, 7], fill=255)
        elif n == 'kid_bee':
            d.line([12, 14, 10, 9, 6, 9], fill=255)
            d.line([16, 14, 18, 9, 22, 9], fill=255)
            d.rectangle([4, 8, 6, 10], fill=255)
            d.rectangle([22, 8, 24, 10], fill=255)
        elif n == 'kid_pot':                                               # a cooking pot for a helmet, its handle to one side
            d.rectangle([7, 4, 20, 14], fill=0, outline=255)
            d.rectangle([6, 13, 21, 14], fill=255)
            d.line([21, 8, 26, 7], fill=255, width=2)
            d.line([10, 7, 10, 10], fill=255)
        elif n == 'kid_pillow':                                            # it drags its pillow along
            d.polygon([(14, 12), (19, 14), (26, 12), (25, 18), (26, 25), (20, 23), (14, 25), (16, 18)], outline=255, fill=0)
            d.line([19, 17, 22, 17], fill=255)
            d.line([20, 20, 21, 20], fill=255)
        elif n == 'kid_spoon':                                             # a teaspoon, for it that is a big one
            d.ellipse([17, 6, 23, 14], outline=255, width=2)
            d.line([19, 14, 17, 25], fill=255, width=2)
        elif n == 'kid_light':                                             # one small light on a string
            d.line([12, 14, 15, 8, 21, 8], fill=255)
            d.line([21, 9, 21, 12], fill=255)
            d.rectangle([18, 12, 24, 19], outline=255)
            d.rectangle([20, 14, 22, 17], fill=255)
    sheet.paste(im, (i * N, 0))
a = np.asarray(sheet)
Image.fromarray(np.dstack([a * 0 + 255] * 3 + [a]).astype(np.uint8)).save(os.path.join(OUT, 'hoods.png'))

# ---------------------------------------------------------------- the coin's picture: hammered copper, a spoon pressed into it. 64 dots, the rim's colour below

S = 64
cop = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'copper_pan'), (.2, .2, .6, .6)), .95, 1.25, (1.10, .86, .66)), S)
cop = cop.mean((0, 1)) * (.7 + .3 * cop / cop.mean((0, 1)))
cop = cop / cop.max() * .86
y, x = (np.mgrid[:S, :S] + .5) / S - .5
r = np.hypot(x, y)
deep = np.zeros((S, S))
u, v = (x + y) * .7071, (y - x) * .7071                                    # the spoon lies askew
deep = np.maximum(deep, np.clip(1.4 - np.hypot(u / .105, (v + .17) / .15) * 1.25, 0, 1))
deep = np.maximum(deep, np.clip(1.5 - np.abs(u) / .030, 0, 1) * (v > -.05) * (v < .31))
gy, gx = np.gradient(deep)
light = 1 + 1.25 * (gx * .6 + gy * .8) - .40 * deep
ring = np.clip(1 - np.abs(r - .43) / .03, 0, 1)
light += .35 * ring - .25 * np.clip(1 - np.abs(r - .375) / .025, 0, 1)
light *= 1 + .10 * np.sin(9 * x + 3) * np.cos(8 * y)
coin = cop * light[..., None]
save(np.vstack([coin, np.broadcast_to(cop.mean((0, 1)) * .72, (8, S, 3))]), 'coin.png')

# ---------------------------------------------------------------- shapes

g = Glb()
g.material('Coin'), g.material('Jar'), g.material('Written'), g.material('Paper'), g.material('Rope'), g.material('Tag'), g.material('Rail')


def flat(name, tris, uv, mat):
    tris = np.asarray(tris, float)
    n = np.cross(tris[:, 1] - tris[:, 0], tris[:, 2] - tris[:, 0])
    n = np.repeat(n / np.linalg.norm(n, axis=1)[:, None], 3, 0)
    g.add(name, tris.reshape(-1, 3), n, np.asarray(uv, float).reshape(-1, 2), np.arange(len(tris) * 3).reshape(-1, 3), mat)


# a coin, thicker than life, not quite round
K, RAD, THICK = 9, .0195, .0050
ang = np.arange(K) * 2 * math.pi / K + R.uniform(-.09, .09, K)
rad = RAD * R.uniform(.93, 1.04, K)
tris, uv = [], []
top = 64 / 72
for i in range(K):
    j = (i + 1) % K
    a, b = [np.array([rad[q] * math.cos(ang[q]), 0, rad[q] * math.sin(ang[q])]) for q in (i, j)]
    up = np.array([0, THICK, 0])
    P = lambda p: ((p[0] / RAD * .46 + .5), (p[2] / RAD * .46 + .5) * top)
    tris.append([up, b + up, a + up]), uv.append([P(up * 0), P(b), P(a)])
    tris.append([a * 0, a, b]), uv.append([P(up * 0), P(a), P(b)])
    side = [(.1, .95), (.9, .95), (.9, .98)]
    tris.append([a, a + up, b + up]), uv.append(side)
    tris.append([a, b + up, b]), uv.append(side)
flat('Coin', tris, uv, 0)

# the jar, turned on a wheel by somebody in a hurry. Its mouth is wide enough for a hand
prof = [(.0, .000), (.058, .000), (.064, .006), (.079, .050), (.086, .095), (.080, .138), (.063, .168), (.056, .182), (.060, .197), (.069, .206), (.070, .213), (.064, .216), (.055, .210), (.050, .184), (.056, .165), (.072, .135), (.077, .095), (.070, .050), (.0, .040)]
K = 18
ring = lambda q: np.array([[(r + .0016 * math.sin(3 * t + 40 * h) + .0012 * math.sin(2 * t + 1)) * math.cos(t) * (r > 0), h + .002 * math.sin(t + 1) * (h > .15), (r + .0016 * math.sin(3 * t + 40 * h)) * math.sin(t) * (r > 0)] for t in np.arange(q + 1) * 2 * math.pi / q for r, h in [(0, 0)]])
P = np.zeros((len(prof), K + 1, 3))
for i, (r, h) in enumerate(prof):
    for j in range(K + 1):
        t = (j % K) * 2 * math.pi / K
        w = r + (r > 0) * (.0017 * math.sin(3 * t + 40 * h) + .0012 * math.sin(2 * t + 1))
        P[i, j] = [w * math.cos(t), h + .0018 * math.sin(t + 1) * (h > .15), w * math.sin(t)]
way = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(np.array(prof), axis=0).T))])
V, UV, T = P.reshape(-1, 3), np.zeros((len(prof) * (K + 1), 2)), []
for i in range(len(prof)):
    for j in range(K + 1):
        UV[i * (K + 1) + j] = [j / K, way[i] / way[-1]]
for i in range(len(prof) - 1):
    for j in range(K):
        a, b, c_, d_ = i * (K + 1) + j, i * (K + 1) + j + 1, (i + 1) * (K + 1) + j, (i + 1) * (K + 1) + j + 1
        T += [[a, c_, b], [b, c_, d_]]
T = np.array(T)
nn = np.zeros_like(V)
fn = np.cross(V[T[:, 1]] - V[T[:, 0]], V[T[:, 2]] - V[T[:, 0]])
for k in range(3):
    np.add.at(nn, T[:, k], fn)
q = nn.reshape(len(prof), K + 1, 3)
q[:, 0] = q[:, -1] = q[:, 0] + q[:, -1]
nn /= np.maximum(np.linalg.norm(nn, axis=1), 1e-9)[:, None]
g.add('Jar', V, nn, UV, T, 1)

clay = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'clay_fired-pot'), (0, .735, 1, .985)), .72, 1.30, (1.06, .95, .80)), 256)
y, x = (np.mgrid[:256, :256] + .5) / 256
inner = np.clip((y - .56) / .04, 0, 1)                                      # the inside is in the dark
turn = 1 + .06 * np.sin(y * 170 + 1.5 * np.sin(x * 6.283)) + .05 * np.sin(y * 61)
soot = 1 - .35 * np.exp(-((y - .02) / .10) ** 2)
glaze = np.clip((.30 + .035 * np.sin(x * 6.283 * 3) + .02 * np.sin(x * 6.283 * 7 + 1) - np.abs(y - .47)) / .02, 0, 1)      # dipped in something dark, up to an uneven line
col = clay * (turn * soot)[..., None]
col = col * (1 - .38 * glaze[..., None] * np.array([.8, 1., 1.05]))
save(col * (1 - .72 * inner)[..., None], 'jar.png')

# a cord round its neck, and a wooden tag on it
def tube(points, r, n=5):
    pts = np.asarray(points, float)
    v, t = [], []
    for i, p in enumerate(pts):
        w = pts[(i + 1) % len(pts)] - pts[i - 1]
        w /= np.linalg.norm(w)
        s = np.cross(w, [0, 1, 0.01]); s /= np.linalg.norm(s)
        u_ = np.cross(s, w)
        v += [p + r * (math.cos(k * 2 * math.pi / n) * s + math.sin(k * 2 * math.pi / n) * u_) for k in range(n)]
    m = len(pts)
    for i in range(m):
        for k in range(n):
            a, b, c_, d_ = i * n + k, i * n + (k + 1) % n, ((i + 1) % m) * n + k, ((i + 1) % m) * n + (k + 1) % n
            t += [[a, b, c_], [b, d_, c_]]
    v = np.array(v)
    f = v[np.array(t)]
    return f


rope = tube([[.0605 * math.cos(t), .180 + .003 * math.sin(2 * t), .0605 * math.sin(t)] for t in np.arange(14) * 2 * math.pi / 14], .0042)
flat('Rope', rope, np.tile([[0, 0], [1, 0], [1, 1]], (len(rope), 1, 1)) * .4, 4)
# hangs on the cooks' side, -Z, and leans on the belly
tw, th, tz = .037, .026, .0045
hang = lambda x_, y_, z_: np.array([x_, .150 + y_ * math.cos(.26), -.0865 - z_ * 1.0 - y_ * -math.sin(.26)])
C = {k: hang(k[0] * tw + .002 * k[1], k[1] * th, k[2] * tz) for k in [(i, j, l) for i in (-1, 1) for j in (-1, 1) for l in (0, 1)]}
box = []
buv = []
def quad(a, b, c_, d_, u4):
    box.extend([[a, b, c_], [a, c_, d_]]), buv.extend([[u4[0], u4[1], u4[2]], [u4[0], u4[2], u4[3]]])
quad(C[(1, 1, 1)], C[(1, -1, 1)], C[(-1, -1, 1)], C[(-1, 1, 1)], [(0, 0), (0, 1), (1, 1), (1, 0)])
edge_ = [(0, 0), (0, .06), (1, .06), (1, 0)]
quad(C[(-1, 1, 0)], C[(1, 1, 0)], C[(1, 1, 1)], C[(-1, 1, 1)], edge_)
quad(C[(-1, -1, 1)], C[(1, -1, 1)], C[(1, -1, 0)], C[(-1, -1, 0)], edge_)
quad(C[(1, 1, 0)], C[(1, -1, 0)], C[(1, -1, 1)], C[(1, 1, 1)], edge_)
quad(C[(-1, 1, 1)], C[(-1, -1, 1)], C[(-1, -1, 0)], C[(-1, 1, 0)], edge_)
flat('Tag', box, buv, 5)

# the slip: one sheet that leans in the rail, a little warped. Its top is over its zero, its foot 5 cm nearer to the cooks. 256 to 180, like paper.png
wide, long_, lean = .076, .1069, math.radians(64)
cols = 4
front, fuv, rest, ruv = [], [], [], []
def pt(i, j):
    """i along the top 0..cols, j 0 top 1 foot"""
    bow = .004 * math.sin(i / cols * math.pi + .4) * (1 - j)               # the foot is straight, it stands in the groove
    return np.array([(i / cols * 2 - 1) * wide, long_ * math.sin(lean) * (1 - j) + .0005, -long_ * math.cos(lean) * j - bow])
for i in range(cols):
    a, b, c_, d_ = pt(i, 0), pt(i + 1, 0), pt(i, 1), pt(i + 1, 1)
    u0, u1 = 1 - i / cols, 1 - (i + 1) / cols                              # seen from the cooks (-Z) x runs to the left
    front.extend([[b, d_, c_], [b, c_, a]]), fuv.extend([[(u1, 0), (u1, 1), (u0, 1)], [(u1, 0), (u0, 1), (u0, 0)]])
rest = [[t_[0], t_[2], t_[1]] for t_ in front]
ruv = [[t_[0], t_[2], t_[1]] for t_ in fuv]
flat('Written', front, fuv, 2)
flat('Blank', rest, ruv, 3)

# the rail they stand in: one batten along the counter's front edge, with a saw cut in it. Its zero is the middle of the groove, on the counter
half, cuts = .88, 6
prof = [(-.015, .0), (-.0155, .013), (-.0115, .0185), (-.0030, .0190), (-.0012, .0085), (.0016, .0085), (.0030, .0215), (.0120, .0225), (.0170, .0180), (.0170, .0)]
way = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(np.array(prof), axis=0).T))]) / .11
rail, railuv = [], []
def bar(i, k):
    x_ = half * (i / cuts * 2 - 1)
    z_, y_ = prof[k]
    knife = .0011 * math.sin(i * 2.6 + k * 1.3) * (y_ > .012)              # a knife made it, no machine
    return np.array([x_ + (.004 * math.sin(k * 2.1) if i in (0, cuts) else 0), y_ + knife, z_ + knife * .7])
for i in range(cuts):
    for k in range(len(prof) - 1):
        a, b, c_, d_ = bar(i, k), bar(i + 1, k), bar(i, k + 1), bar(i + 1, k + 1)
        rail.extend([[a, d_, b], [a, c_, d_]])
        u0, u1 = i / cuts * 8, (i + 1) / cuts * 8
        railuv.extend([[(u0, way[k]), (u1, way[k + 1]), (u1, way[k])], [(u0, way[k]), (u0, way[k + 1]), (u1, way[k + 1])]])
for i, turn in ((0, 1), (cuts, 0)):                                        # its two ends, one half before the groove and one behind it
    for part in ((0, 1, 2, 3, 4), (5, 6, 7, 8, 9)):
        c3 = [bar(i, k) for k in part]
        if part[0] == 0:
            c3.append(np.array([c3[-1][0], 0, c3[-1][2]]))
        else:
            c3.insert(0, np.array([c3[0][0], 0, c3[0][2]]))
        for k in range(1, len(c3) - 1):
            t_ = [c3[0], c3[k], c3[k + 1]]
            rail.append(t_ if turn else [t_[0], t_[2], t_[1]]), railuv.append([(.1, .1), (.3, .1), (.3, .3)])
flat('Rail', rail, railuv, 6)
# the little dipper a traveler brings along for the pot over the fire: a bowl and its handle out of one piece of wood. Its zero is the middle of
# its foot, the handle goes to +Z and up; the fist is at (0, .118, .205), see travelers/cup.gd
prof = [(.0, .000), (.020, .000), (.034, .011), (.0425, .030), (.0430, .049), (.0375, .0505), (.0345, .031), (.022, .014), (.0, .011)]
K = 11
cup, cupuv = [], []
way = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(np.array(prof), axis=0).T))]) / .16
def cup_pt(i, j):
    r, h = prof[i]
    t = (j % K) * 2 * math.pi / K + .1
    w = r * (1 + .025 * math.sin(2 * t + 1) + .02 * math.sin(3 * t))       # carved, not turned
    return np.array([w * math.cos(t), h + (.0015 * math.sin(t * 2) if h > .04 else 0), w * math.sin(t)])
for i in range(len(prof) - 1):
    for j in range(K):
        a, b, c_, d_ = cup_pt(i, j), cup_pt(i, j + 1), cup_pt(i + 1, j), cup_pt(i + 1, j + 1)
        ua, ub = j / K * 2, (j + 1) / K * 2
        if prof[i][0] > 0:
            cup.append([a, c_, b]), cupuv.append([(ua, way[i]), (ua, way[i + 1]), (ub, way[i])])
        if prof[i + 1][0] > 0:
            cup.append([b, c_, d_]), cupuv.append([(ub, way[i]), (ua, way[i + 1]), (ub, way[i + 1])])
line = [((.0400, .040), .0125, .0070), ((.0800, .066), .0085, .0062), ((.1400, .094), .0080, .0060), ((.2050, .118), .0105, .0065), ((.2500, .131), .0115, .0060), ((.2640, .130), .0060, .0040)]      # z and y, half as wide, half as thick
def rod(i, k):
    (z_, y_), w, h = line[i]
    a = math.radians(24)
    s_, u_ = [(1, .55), (.55, 1), (-.55, 1), (-1, .55), (-1, -.55), (-.55, -1), (.55, -1), (1, -.55)][k % 8]
    return np.array([s_ * w + .0015 * math.sin(i * 1.9), y_ + u_ * h * math.cos(a), z_ - u_ * h * math.sin(a)])
for i in range(len(line) - 1):
    for k in range(8):
        a, b, c_, d_ = rod(i, k), rod(i, k + 1), rod(i + 1, k), rod(i + 1, k + 1)
        cup.extend([[a, b, c_], [b, d_, c_]])
        u0, u1, v0, v1 = i / 5, (i + 1) / 5, .5 + k / 16, .5 + (k + 1) / 16
        cupuv.extend([[(u0, v0), (u0, v1), (u1, v0)], [(u0, v1), (u1, v1), (u1, v0)]])
for k in range(1, 7):
    cup.append([rod(5, 0), rod(5, k), rod(5, k + 1)]), cupuv.append([(.1, .1), (.2, .1), (.2, .2)])
flat('Dipper', cup, cupuv, 6)
sip = [[[0, 0, 0], cup_pt(6, j + 1) * [1, 0, 1], cup_pt(6, j) * [1, 0, 1]] for j in range(K)]
flat('Sip', sip, [[(.5, .5), (.6, .5), (.5, .6)]] * K, 6)                   # what is in it, at height 0
wood = scans.small(scans.grade(scans.read(os.path.join(SCANS, 'wood_beam-rough'), (0, 0, 1, .25)), .62, 1.05, (1.06, .97, .86)), 256)
save(wood[:64], 'rail.png')
g.save(os.path.join(OUT, 'evening.glb'))
for n_, m in zip(['Coin', 'Jar', 'Rope', 'Tag', 'Written', 'Blank', 'Rail', 'Dipper', 'Sip'], g.j['meshes']):
    print(m['name'], g.j['accessors'][m['primitives'][0]['indices']]['count'] // 3, 'triangles')

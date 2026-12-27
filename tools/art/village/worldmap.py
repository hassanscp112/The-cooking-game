"""Draws the sketch of the whole land as a map on old paper: python worldmap.py OUT.png. The places come from world.json; only what is there already has full ink."""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter

HERE = os.path.dirname(os.path.abspath(__file__))
UI = os.path.join(HERE, '../../../game/assets/ui')
P = {k: np.array(v['at'], float) for k, v in json.load(open(os.path.join(HERE, 'world.json')))['places'].items()}
X0, Z0, X1, Z1, K = -190., -560., 1370., 860., 3.0                # metres; dots for a metre while drawing, half of it in the end
W, H = int((X1 - X0) * K), int((Z1 - Z0) * K)
g = np.random.default_rng(4)
INK, PALE = (62, 44, 28), (140, 112, 80)


def noise(size, seed):
    r = np.random.default_rng(seed).normal(size=(H // 8 + 1, W // 8 + 1))
    n = gaussian_filter(r, size / 8)
    n = (n - n.min()) / (n.max() - n.min())
    return np.asarray(Image.fromarray((n * 255).astype(np.uint8)).resize((W, H), Image.BICUBIC), float) / 255


y, x = np.mgrid[0:H, 0:W]
edge = np.minimum(np.minimum(x, W - x), np.minimum(y, H - y)) / K
v = .80 + .13 * noise(300, 1) + .07 * noise(50, 2) - .16 * np.exp(-edge / 45.) - .022 * (noise(16, 3) > .66)
paper = np.stack([v * c for c in (236, 214, 172)], 2)
im = Image.fromarray(np.clip(paper, 0, 255).astype(np.uint8))
d = ImageDraw.Draw(im, 'RGBA')
px = lambda q: ((np.asarray(q, float) - [X0, Z0]) * K)


def curve(pts, gap=6., wob=0., seed=0):
    p = np.asarray(pts, float)
    q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    for i in range(1, len(q) - 2):
        a, b, c, e = q[i - 1:i + 3]
        n = max(int(np.hypot(*(c - b)) / gap), 2)
        t = np.linspace(0, 1, n, endpoint=False)[:, None]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - e) * t ** 2 + (3 * b - a - 3 * c + e) * t ** 3))
    out = np.concatenate(out + [p[-1:]])
    if wob:
        r = np.random.default_rng(seed)
        out = out + gaussian_filter(r.normal(size=out.shape), (1.6, 0)) * wob
    return out


def ink(pts, wide=3., col=INK, close=False):
    q = [tuple(p) for p in px(pts)]
    d.line(q + (q[:1] if close else []), fill=col, width=int(wide), joint='curve')


def fill(pts, col):
    d.polygon([tuple(p) for p in px(pts)], fill=col)


def dashed(pts, wide, col, on=11., off=8.):
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(pts, axis=0).T))])
    a = 0.
    while a < s[-1]:
        t = np.linspace(a, min(a + on, s[-1]), 6)
        ink(np.stack([np.interp(t, s, pts[:, 0]), np.interp(t, s, pts[:, 1])], 1), wide, col)
        a += on + off


# ------------------------------------------------------------ the sea, the river and the lake
coast = curve([[1420, 250], [1250, 330], [1130, 420], [980, 430], [850, 500], [760, 610], [650, 640], [575, 668], [500, 650], [400, 700], [300, 690], [190, 760], [120, 900]], 8, 5, 1)
sea = np.concatenate([coast, [[1500, 1000], [1500, 200]]])
fill(sea, (92, 122, 128, 120))
for k in range(1, 5):                                            # lines along the shore, each a little further out and paler
    n = np.gradient(coast, axis=0)
    n = np.stack([n[:, 1], -n[:, 0]], 1) / np.hypot(*n.T)[:, None]
    ink(coast + n * 9. * k * (1 + .15 * k), 2, (62, 84, 92, 150 - 28 * k))
ink(coast, 5)
for i in range(46):
    q = np.array([g.uniform(300, 1350), g.uniform(520, 840)])
    if np.min(np.hypot(*(coast - q).T)) > 75 and q[1] > np.interp(q[0], coast[::-1, 0], coast[::-1, 1]) + 60:
        ink([q + [t, 3.2 * np.sin(t / 4.2)] for t in np.linspace(-14, 14, 13)], 2, (62, 84, 92, 150))
river = curve([[250, -395], [215, -300], [226, -210], [190, -110], [186, -20], [169, 30], [165, 80], [160, 118], [220, 190], [310, 236], [400, 262]], 5, 2, 2)
river2 = curve([[520, 290], [560, 370], [530, 460], [560, 560], [572, 672]], 5, 2, 3)
brook = curve([[20, -150], [40, -60], [58, 2], [63, 47], [75, 76], [122, 93], [160, 106]], 4, 1, 4)
for r, w in ((river, 15), (river2, 19), (brook, 6)):
    ink(r, w + 5), ink(r, w, (120, 142, 140))
a = np.linspace(0, 2 * np.pi, 60)[:-1]
pond = np.stack([-34 + (17 + 1.6 * np.sin(2 * a + .6)) * np.cos(a), -4.5 + (12 + 1.2 * np.cos(3 * a)) * np.sin(a)], 1)      # where the camp's fish live
lake = np.stack([462 + (84 + 9 * np.sin(3 * a)) * np.cos(a), 270 + (44 + 6 * np.cos(2 * a + 1)) * np.sin(a)], 1)
for w in (lake, pond):
    fill(w, (112, 136, 136, 255)), ink(w, 4, close=True)
for q in ((430, 262), (478, 284), (500, 256), (455, 246)):
    ink([[q[0] + t, q[1] + 2.4 * np.sin(t / 3.6)] for t in np.linspace(-11, 11, 11)], 2, (62, 84, 92, 170))

# ------------------------------------------------------------ roads
R1 = curve([[-260, 26], [-120, 12], [-40, 6], [6, 14], [22, 37], [40, 51], [67, 55], [93, 48], [118, 52], [134, 71], [157, 80]], 3)
R2 = curve([[176, 80], [203, 69], [243, 54], [285, 45], [330, 78], [372, 140], [396, 176]], 4)
R3 = curve([[404, 150], [440, 96], [520, 64], [620, 42], [720, 20], [820, -40], [920, -84], [990, -130], [1036, -172]], 5)
R4 = curve([[408, 200], [368, 290], [400, 390], [470, 480], [520, 560], [548, 622]], 5)
R5 = curve([[590, 628], [690, 540], [760, 420], [860, 300], [910, 170], [926, 40], [920, -84]], 5)
ink(R1, 15), ink(R1, 9, (214, 186, 138))
for r in (R2, R3, R4, R5):
    dashed(r, 7, (104, 78, 50))


# ------------------------------------------------------------ small drawings, each with its foot at q
def tree(q, s, dark):
    q = np.asarray(q, float)
    if g.random() < .5:
        c = [[0, -15 * s], [5 * s, -4 * s], [2.4 * s, -5 * s], [6 * s, 1], [-6 * s, 1], [-2.4 * s, -5 * s], [-5 * s, -4 * s]]
    else:
        c = [[5.6 * s * np.cos(t), -7 * s + 6.6 * s * np.sin(t)] for t in np.linspace(0, 6.28, 10)]
    ink([q + [0, 4 * s], q - [0, 2 * s]], 3)
    fill(q + np.array(c), (*[int(v * (1 - .25 * dark)) for v in (118, 116, 72)], 255)), ink(q + np.array(c), 2.6, close=True)


def mountain(q, h, w, seed):
    r = np.random.default_rng(seed)
    q = np.asarray(q, float)
    t = np.linspace(-1, 1, 15)
    top = np.stack([t * w, -h * (1 - np.abs(t)) ** 1.15 + r.normal(size=15) * h * .03 * (np.abs(t) > .1)], 1)
    fill(q + np.concatenate([top, [[w, 4], [-w, 4]]]), (206, 186, 146, 255))
    ridge = np.stack([np.cumsum(np.r_[0, r.normal(size=7) * w * .05 + w * .03]), np.linspace(-h, 0, 8)], 1)
    fill(q + np.concatenate([ridge, [[w, 2]], top[:7:-1]]), (128, 108, 82, 255))
    for k in range(3, 11):
        a = np.array([np.interp(k / 11, np.linspace(0, 1, 8), ridge[:, 0]) + 2, -h * (1 - k / 11)])
        ink([q + a, q + a + [w * .055 * k * .8, min(h * .055 * k * .55, h * (1 - k / 11))]], 2, (84, 64, 44, 200))
    ink(q + top, 4), ink(q + ridge, 2.6)


def house(q, w, h, roof, col=(224, 206, 168), hood=(150, 120, 74), lean=0., pale=False):
    q = np.asarray(q, float)
    line = PALE if pale else INK
    fill(q + np.array([[-w, 0], [w, 0], [w, -h], [-w, -h]]), (*col, 255)), ink(q + np.array([[-w, 0], [w, 0], [w, -h], [-w, -h]]), 2.8, line, True)
    r = np.array([[-w * 1.45, -h * .72], [-w * .8, -h - roof * .62], [lean, -h - roof], [w * .8, -h - roof * .6], [w * 1.45, -h * .72], [w * .7, -h * .98], [-w * .7, -h * .98]])      # the straw hangs over the wall like a hood
    fill(q + r, (*hood, 255)), ink(q + r, 2.8, line, True)


def smoke(q, long, up, seed, wide=9.):
    r = np.random.default_rng(seed)
    for i in range(26):
        t = i / 25
        m = np.asarray(q, float) + [long * t ** 1.2, -up * t ** .6 + 2 * np.sin(i)]
        s = wide * (.35 + .9 * t) * (1 + .3 * r.random())
        d.ellipse([*px(m - [s, s * .62]), *px(m + [s, s * .62])], fill=(120, 104, 84, int(74 * (1 - .75 * t))))


back = []                                                        # what stands further up is drawn first


def hill(q, w):
    q = np.asarray(q, float)
    t = np.linspace(-1, 1, 12)
    ink(q + np.stack([t * w, -w * .42 * (1 - t ** 2)], 1), 2.6, (104, 78, 50, 210))
    for k in (.35, .55, .75):
        ink(q + np.array([[w * k, -w * .40 * (1 - k ** 2)], [w * (k + .10), -w * .40 * (1 - k ** 2) + w * .20]]), 2, (104, 78, 50, 150))


r = np.random.default_rng(7)
for i, x_ in enumerate(np.arange(-118, 990, 62)):
    for row, z in enumerate((-418, -396)):
        big = np.exp(-((x_ - 260) / 260) ** 2)
        back.append((z + 12 * r.normal(), mountain, ([x_ + 26 * row + 10 * r.normal(), z + 6 * r.normal()], (46 + 74 * big + 18 * r.random()) * (1 - .25 * row), 40 + 24 * big + 8 * r.random(), 50 + i * 2 + row)))
roads = np.concatenate([R1, R2, R3, R4, R5])
wet = np.concatenate([river, river2, brook, lake, coast])
taken = []
for i in range(9000):
    q = np.array([r.uniform(-175, 1330), r.uniform(-345, 760)])
    wood = np.sin(q[0] * .0121 + 1.3) + np.sin(q[1] * .0146 + q[0] * .0043) + .8 * np.sin(q[0] * .031 - q[1] * .022)
    west = q[0] < 48 and q[1] < 330 and q[1] > -330
    if wood < (.25 if west else 1.0) and not (west and np.hypot(q[0], q[1]) < 170):
        continue
    if np.min(np.hypot(*(roads - q).T)) < 13 or np.min(np.hypot(*(wet - q).T)) < 17 or q[1] > np.interp(q[0], coast[::-1, 0], coast[::-1, 1]) - 14:
        continue
    if ((q - [462, 270]) / [100, 62] @ ((q - [462, 270]) / [100, 62])) < 1 or any(np.hypot(*(q - P[n] - o) / k) < 1 for n, o, k in (('camp', [0, 0], np.array([40, 34])), ('first village', [6, -6], np.array([76, 66])), ('first village', [40, 62], np.array([150, 44])),
            ('camp', [-46, 36], np.array([70, 20])), ('camp', [22, 164], np.array([150, 60])), ('larger village', [0, -26], np.array([92, 58])), ('larger village', [262, 6], np.array([176, 46])), ('town', [0, -40], np.array([96, 74])), ('town', [-230, -10], np.array([150, 60])), ('capital', [0, -60], np.array([165, 145])), ('capital', [14, 74], np.array([210, 54])))):
        continue
    if any(abs(q[0] - o[0]) < 11 and abs(q[1] - o[1]) < 9 for o in taken):
        continue
    taken.append(q)
    back.append((q[1], tree, (q, .82 + .3 * r.random(), r.random())))
busy = np.array([o[:2] for o in taken])
for i in range(700):                                             # low hills in the open land
    q = np.array([r.uniform(-150, 1320), r.uniform(-330, 740)])
    if np.min(np.hypot(*(busy - q).T)) < 34 or np.min(np.hypot(*(roads - q).T)) < 30 or np.min(np.hypot(*(wet - q).T)) < 40 or q[1] > np.interp(q[0], coast[::-1, 0], coast[::-1, 1]) - 34:
        continue
    if np.hypot(*(q - [462, 270])) < 125 or any(np.hypot(*(q - P[n] - o) / k) < 1.25 for n, o, k in (('camp', [0, 0], np.array([60, 50])), ('first village', [6, 0], np.array([90, 80])), ('camp', [22, 160], np.array([160, 56])), ('larger village', [0, -26], np.array([92, 58])), ('larger village', [262, 6], np.array([176, 46])),
            ('town', [0, -40], np.array([110, 80])), ('town', [-230, -10], np.array([150, 60])), ('capital', [0, -60], np.array([165, 150])), ('capital', [14, 74], np.array([210, 54])))):
        continue
    busy = np.concatenate([busy, [q]])
    back.append((q[1], hill, (q, r.uniform(9, 19))))
for z, f, a_ in sorted(back, key=lambda b: b[0]):
    f(*a_)

# the camp: the cart under its straw, the pot over the fire
c = P['camp']
house(c + [-12, 6], 10, 13, 14)
for q in (-7, 7):
    d.ellipse([*px(c + [-12 + q - 4.4, 3]), *px(c + [-12 + q + 4.4, 11.8])], outline=INK, width=4, fill=(150, 112, 70))
ink([c + [10, 10], c + [17, -9], c + [24, 10]], 3), ink([c + [17, -9], c + [18, 10]], 2.4)
d.ellipse([*px(c + [12, -1]), *px(c + [22, 8])], fill=(70, 54, 42), outline=INK, width=2)
smoke(c + [17, -4], 20, 30, 3, 4)
# the first village: every hood another shape
c = P['first village']
ink([[60, 54], [68, 55.6]], 17), ink([[60, 54], [68, 55.6]], 11, (170, 138, 92))
for q, w, h, ro, le in (((-26, -8), 5, 9, 12, 1), ((-12, -15), 9, 6, 10, -5), ((12, -23), 7.5, 7, 13, 0), ((26, -10), 8, 7, 9, 3), ((-24, 17), 7, 8, 7, 0), ((-1, 12), 7.5, 9, 13, -3), ((14, 13), 6, 8, 12, 4), ((42, 12), 8.5, 11, 15, 0)):
    house(c + q, w, h, ro, lean=le)
ink([c + [2, -9], c + [2, -14]], 3), smoke(c + [2, -16], 26, 24, 9, 4)
ink([[157, 80], [163, 80]], 9, (170, 138, 92)), ink([[177, 80], [172, 80]], 9, (170, 138, 92))
# the bigger village at the lake
c = P['larger village']
for i in range(17):
    q = c + [-62 + 124 * ((i * 7) % 17) / 16, -46 + 46 * i / 16]
    if np.hypot(*(q - (c + [0, -10]))) > 11:
        house(q, 6.5 + 2 * r.random(), 8 + 3 * r.random(), 11 + 5 * r.random(), lean=r.uniform(-4, 4), col=(214, 196, 160), hood=(158, 132, 92))
ink([c + [34, 22], c + [36, 52]], 6, PALE), ink([c + [22, 22], c + [22, 46]], 6, PALE)
# the town at the mouth of the river
c = P['town']
for i in range(26):
    q = c + [-64 + 128 * ((i * 11) % 26) / 25, -66 + 62 * i / 25]
    if abs(q[0] - np.interp(q[1], river2[:, 1], river2[:, 0])) < 15:
        continue
    tall = i % 5 == 2
    house(q, 6 if tall else 7, 25 if tall else 11, 16 if tall else 11, col=(208, 188, 154), hood=(136, 98, 78), lean=r.uniform(-2, 2))
w_ = curve(c + np.array([[-86, 6], [-88, -36], [-58, -80], [0, -94], [58, -80], [88, -36], [86, 2]]), 5, 1.5, 9)
for a_, b_ in ((0, .485), (.56, 1)):                             # the river comes in through a gap
    m_ = w_[int(a_ * len(w_)):int(b_ * len(w_))]
    ink(m_, 6), dashed(m_ - [0, 5], 8, INK, 4, 4)
# the capital: a rock like a pot turned over, hoods all the way up, and the chimney that never goes out
c = P['capital']
rock = c + np.array([[-120, 14], [-114, -28], [-92, -66], [-52, -92], [0, -100], [52, -92], [92, -66], [114, -28], [120, 14], [0, 26]])
fill(curve(np.r_[rock, rock[:1]], 6, 3, 5), (186, 164, 126, 255)), ink(curve(np.r_[rock, rock[:1]], 6, 3, 5), 5)
fill(curve(c + np.array([[22, -98], [60, -90], [94, -66], [116, -26], [122, 12], [60, 20], [70, -20], [50, -60], [22, -98]]), 6), (132, 110, 82, 160))
smoke(c + [2, -190], 150, 62, 21, 17)
fill(c + np.array([[-15, -98], [-9, -190], [11, -190], [17, -98]]), (150, 126, 96, 255)), ink(c + np.array([[-15, -98], [-9, -190], [11, -190], [17, -98]]), 4, close=True)
fill(c + np.array([[4, -98], [4, -190], [11, -190], [17, -98]]), (104, 82, 60, 255))
fill(c + np.array([[-13, -190], [15, -190], [15, -198], [-13, -198]]), (120, 94, 68, 255)), ink(c + np.array([[-13, -190], [15, -190], [15, -198], [-13, -198]]), 4, close=True)
for y_, half, n in ((-84, 50, 7), (-52, 84, 11), (-14, 102, 13)):
    for i in range(n):
        q = c + [-half + 2 * half * i / (n - 1), y_ + 5 * ((i * 3) % 3 - 1)]
        house(q, 6.4, 13 + 7 * ((i * 5) % 3 == 1), 15, col=(212, 192, 156), hood=(122, 92, 72), lean=r.uniform(-3, 3))
    ink(curve([c + [-half - 12, y_ + 12], c + [0, y_ + 19], c + [half + 12, y_ + 12]], 5), 6), dashed(curve([c + [-half - 12, y_ + 7], c + [0, y_ + 14], c + [half + 12, y_ + 7]], 5), 8, INK, 4, 4)

# ------------------------------------------------------------ words
name, note = (lambda s: ImageFont.truetype(os.path.join(UI, 'name.ttf'), int(s * K))), (lambda s: ImageFont.truetype(os.path.join(UI, 'chalk.ttf'), int(s * K)))


def words(q, title, lines, big=25, small=16.5, col=INK):
    a = px(q)
    for text, f, step in [(title, name(big), big * 1.12)] + [(t, note(small), small * 1.22) for t in lines]:
        w = d.textlength(text, font=f)
        for ox in (-6, 0, 6):
            for oy in (-6, 0, 6):
                d.text((a[0] - w / 2 + ox, a[1] + oy), text, font=f, fill=(226, 204, 162, 120))
        d.text((a[0] - w / 2, a[1]), text, font=f, fill=col)
        a = a + [0, step * K]


GREY = (96, 72, 48)
words([-52, 24], 'Your camp', [])
words([18, 124], 'The first village', ['being built now', '24 seconds running from the cart', 'vegetables, meat, first tools'])
words(P['larger village'] + [262, -34], 'The bigger village', ['later. Rice, cheese,', 'clay oven, the big pot'], col=GREY)
words(P['town'] + [-222, -46], 'The town by the sea', ['later. Fish, burgers,', 'ramen, whole roasts'], col=GREY)
words(P['capital'] + [14, 38], 'The capital', ['later. Pizza oven, shawarma tower,', 'whole animals'], col=GREY)
a = px([1255, 640])                                              # north: one arrow, nothing across it
d.line([*(a + [0, 60 * K / 2]), *(a - [0, 40 * K / 2])], fill=INK, width=8)
d.polygon([*(a - [0, 78 * K / 2]), *(a + [-13 * K, -26 * K / 2]), *(a + [0, -38 * K / 2]), *(a + [13 * K, -26 * K / 2])], fill=INK)
f = name(20)
d.text((a[0] - d.textlength('north', font=f) / 2, a[1] + 34 * K), 'north', font=f, fill=INK)
b = px([1010, 806])
d.line([*b, *(b + [200 * K, 0])], fill=INK, width=8)
for k in (0, 100, 200):
    d.line([*(b + [k * K, -7 * K]), *(b + [k * K, 1 * K])], fill=INK, width=6)
d.text((b[0], b[1] + 5 * K), '200 metres, 50 seconds running', font=note(16.5), fill=INK)
m = 9 * K
d.rectangle([m, m, W - m, H - m], outline=INK, width=6), d.rectangle([m + 5 * K, m + 5 * K, W - m - 5 * K, H - m - 5 * K], outline=INK, width=2)
im.resize((W // 2, H // 2), Image.LANCZOS).save(sys.argv[1], optimize=True)
print(im.size, W // 2, H // 2)

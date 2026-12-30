"""The very green land: a deep valley between limestone walls three hundred metres high, with waterfalls that turn to spray on their way down, a cold river, hay meadows
full of flowers and old sycamores. Real place it was looked at from: the valley of Lauterbrunnen in Switzerland.
The walls are made in green_rock.py, everything that grows in green_plants.py."""
import sys
import time

import numpy as np
from numba import njit, prange
from scipy import ndimage
from scipy.interpolate import PchipInterpolator

import clouds
import green_plants as grow
import green_rock
import landkit as kit
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, carve, curve, finer, join_tables, line_far, noise, nooks, rain, rim, stamp, step, strew, table, thin_more, unit

T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('green')
g = np.random.default_rng(3)

# ------------------------------------------------------------ where the walls stand: two of them push into the valley, so that it winds away and one never sees all of it
line1 = lambda z, long, seed, o=3: noise(np.stack([np.asarray(z, float), 0 * np.asarray(z, float)], -1), long, seed, o)
path = lambda *p: PchipInterpolator(*np.array(sorted(p), float).T, extrapolate=True)
RIGHT_ = path((-2100, 420), (-1536, 340), (-1250, 300), (-1050, 236), (-900, 186), (-760, 178), (-620, 226), (-470, 292), (-340, 262), (-250, 218), (-160, 204), (-60, 226), (60, 268), (200, 270), (380, 306), (700, 320), (1100, 350), (2100, 420))
LEFT_ = path((-2100, -420), (-1536, -350), (-1250, -320), (-1050, -276), (-880, -206), (-740, -150), (-610, -158), (-480, -222), (-350, -300), (-220, -318), (-100, -284), (20, -254), (160, -272), (330, -326), (512, -300), (800, -300), (2100, -420))
RIGHT = lambda z: RIGHT_(z) + 11 * line1(z, 130, 4)
LEFT = lambda z: LEFT_(z) - 11 * line1(z, 140, 6)
TOP_R = lambda z: path((-1536, 360), (-1000, 340), (-740, 330), (-450, 296), (-160, 262), (60, 290), (300, 320), (520, 290), (660, 180), (790, 70), (1200, 40))(z) + 30 * line1(z, 260, 7)
TOP_L = lambda z: path((-1536, 350), (-1000, 330), (-700, 352), (-400, 300), (-60, 312), (200, 330), (520, 270), (660, 160), (790, 64), (1200, 40))(z) + 30 * line1(z, 280, 9)
FALLS = [('r', -160, 11., .12), ('l', -345, 7., .42), ('r', -500, 8., .71), ('r', -792, 12., .33), ('l', -668, 10., .9), ('r', -1080, 13., .55), ('l', -1010, 13., .6), ('l', 96, 5., .25)]

p = table(FAR)
x, z = p[..., 0], p[..., 1]
zs = z[:, 0]
e_r, e_l = x - RIGHT(zs)[:, None], LEFT(zs)[:, None] - x
e = np.maximum(e_r, e_l)                                      # metres into the rock, less than 0 in the valley
BEHIND = 92.                                                  # so far behind its foot the land over a wall begins; between them there is only the wall (green_rock.py)
land.behind = BEHIND
cliff = e > 15
top = np.where(e_r > e_l, TOP_R(zs)[:, None], TOP_L(zs)[:, None])
cone = np.zeros_like(e)                                       # under a gully or a fall more has come down
for which, z0, w, _ in FALLS:
    q_ = np.hypot(z - z0, ((e_r if which == 'r' else e_l) + 6) * .9)
    cone = np.maximum(cone, 26 * step(105, 0, q_))


def talus(e, p, more):
    lumps = noise(np.stack([p[..., 1], 0 * p[..., 1]], -1), 150, 13, 3)
    return (64 + 26 * lumps) * step(-150 - 30 * lumps, 8, e) ** 2.1 + more + 6 * step(-120, 0, e) * noise(p, 27, 14, 3)


floor_ = 3.0 + 2.6 * noise(p, 140, 15, 3) + talus(e, p, cone)
warp = np.stack([x + 130 * noise(p, 600, 21, 3), z + 130 * noise(p, 600, 22, 3)], -1)
crest = noise(warp, 640, 23, 6, .52, kind='crest')
inside = ndimage.distance_transform_edt(e > 0) * CELL_FAR      # e is only measured straight across the valley
high = top + 6 + .42 * np.minimum(inside, 160) + 60 * step(150, 420, inside) + (230 * crest + 70 * noise(p, 230, 24, 4)) * step(170, 1000, inside) ** 1.2


# the valley's end: one broad snowy massif with many tops, none of them a cone
tops_ = PchipInterpolator([-1500, -1100, -820, -600, -430, -320, -215, -130, -35, 45, 120, 200, 275, 370, 480, 640, 860, 1150, 1500], [420, 560, 640, 760, 690, 770, 735, 800, 905, 880, 795, 850, 930, 860, 740, 800, 640, 560, 420])
mx = x + 34 * noise(p, 210, 31, 4)
crest_ = tops_(np.clip(mx, -1500, 1500)) + 46 * noise(np.stack([mx, 0 * mx], -1), 118, 32, 4, .55, kind='crest') - 20
front = z + 1800 + 70 * noise(np.stack([x, 0 * x], -1), 420, 33, 2)
ribs = noise(np.stack([mx / 135, z / 620], -1), 1., 34, 4, .5, kind='crest')
fall_ = np.where(front > 0, np.clip(1 - front / 880, 0, 1) ** 1.42, np.clip(1 + front / 500, 0, 1))
end = crest_ * fall_ + (96 * ribs - 40) * step(0, 160, front) * step(840, 500, front) + 16 * noise(p, 60, 36, 4, .55, kind='crest') * step(0, 60, front)
back = (z - 700) * .40 + 70 * noise(p, 260, 12, 3)
h = np.where(cliff, high, floor_)
h = np.maximum(h, end * step(-950, -1250, z))
h = np.maximum(h, (150 * step(0, 460, back) + 70 * noise(p, 240, 35, 4) * step(0, 300, back)) * (back > 0))
hard = np.where(cliff & (inside > 170), 0., 1.) * (z > -1450)
h = rain(h, CELL_FAR, 260000, hard, 3, carries=2.4, bites=.3, steps=80)
rough = np.clip(step(130, 300, inside) * (e > 0) + step(-1300, -1600, z), 0, 1)
h += (13 * noise(warp, 105, 25, 5, .55, kind='crest') - 5) * rough * (h > 60)
say('land', h.max())

RIVER = curve([(150, 700), (128, 470), (76, 336), (32, 262), (26, 206), (58, 160), (82, 112), (68, 64), (30, 26), (2, -14), (8, -62), (40, -108), (46, -166), (12, -232), (-14, -330), (24, -470), (10, -640), (20, -820), (0, -1000), (6, -1090)], 2.)
WAY = curve([(-70, 262), (-54, 216), (-34, 172), (-30, 128), (-40, 82), (-44, 42), (-30, 8), (2, -15), (36, -34), (66, -66), (96, -96), (126, -120)], 1.)
BRIDGE = np.array([2., -15.])
BROOK = curve([(222, -160), (208, -160), (194, -157), (176, -150), (158, -134), (138, -131), (118, -121), (96, -124), (74, -112), (56, -114), (43, -110)], 1.)
df = line_far(p, RIVER)[0]
bed = lambda d, w: (1 - step(w - 2.2, w + 5.5, d)) * step(-1000, -930, z)
h = np.where(~cliff, h * (1 - bed(df, 7.)) - 1.6 * bed(df, 7.), h)
h = np.where(~cliff & (df > 13), np.maximum(h, .9), h)

# ------------------------------------------------------------ the ground one walks on
far = h
near = finer(np.where(cliff, floor_, h))                      # up to the wall's foot it is the slope of fallen stones, what is behind comes later
q = table(NEAR)
d, s, side = line_far(q, WAY)
dr, sr, side_r = line_far(q, RIVER)
db, sb, _ = line_far(q, BROOK)
near_e = finer(e)
near = np.maximum(near, .6)
near += .55 * noise(q, 17, 41, 3) + 1.5 * noise(q, 52, 42, 3) * step(4, 20, d) + .06 * noise(q, 4.5, 43, 2) * step(1.5, 3.5, d)
near += step(-95, -10, near_e) * 1.5 * noise(q, 9, 44, 3, kind='lump')
w = 6.4 + 1.9 * noise(np.stack([sr, 0 * sr], -1), 40, 45, 2)
bar = step(.02, .40, line1(sr, 74, 49, 2) * np.sign(side_r))      # on one side a flat beach of gravel, on the other a low bank with grass
low = .75 - .62 * bar * step(w + 13, w + 3, dr) + .035 * np.maximum(dr - w, 0) + .0016 * np.maximum(dr - w, 0) ** 2      # flat land beside the river, with a small step down to it
near = np.minimum(near, np.maximum(low + .25 * noise(q, 14, 47, 3), .55))
near = np.where(near_e > -70, np.maximum(near, finer(np.where(cliff, floor_, h)) * step(-70, -40, near_e)), near)
soft = ndimage.gaussian_filter(near, 10)
near = near + (soft - near) * step(6, 1.5, d)
on_bridge = step(13, 8, np.hypot(q[..., 0] - BRIDGE[0], q[..., 1] - BRIDGE[1]))
near += .9 * step(26, 7, np.hypot(q[..., 0] - BRIDGE[0], q[..., 1] - BRIDGE[1])) * step(5, 1.5, d) * step(w, w + 3, dr)      # the way climbs a little towards the bridge
near -= (.16 * step(1.9, .8, d) - .10 * np.exp(-((d - 2.2) / .5) ** 2) + .07 * np.exp(-((d - .75) / .22) ** 2)) * (1 - on_bridge)
bank = step(w + 2.6, w - 1.2, dr)
near = near * (1 - bank) + (-1.05 - .35 * noise(q, 6, 46, 3)) * bank
# the brook from the great fall cuts itself in and hurries down over steps
bh = np.minimum.accumulate(at(ndimage.gaussian_filter(near, 5), BROOK, NEAR) - .25)
bh = ndimage.gaussian_filter1d(bh, 1.5) - .10
bh[-3:] = np.minimum(bh[-3:], .02)
bw = 1.5 + .5 * line1(np.arange(len(BROOK)), 14, 48)
here = bh[np.clip(np.round(sb).astype(int), 0, len(BROOK) - 1)]
wb = bw[np.clip(np.round(sb).astype(int), 0, len(BROOK) - 1)]
cut_ = step(wb + 2.2, wb - .3, db) * step(w + 1, w + 4, dr)
near = near * (1 - cut_) + np.minimum(near, here - .28) * cut_
k = rim(NEAR, 40.)
near = near * k + finer(np.where(cliff, floor_, h)) * (1 - k)
near = np.where(near_e > 34, finer(far), near)                # behind the walls the near ground goes up like the far one, hidden by them
far, near = join_tables(far, near)
floor_t = np.where(cliff, floor_, far)
land.floor_at = lambda xz: np.where(np.abs(xz).max(1) < NEAR / 2 - 1, at(np.where(near_e > 33, finer(floor_), near), xz, NEAR), at(floor_t, xz, FAR))
hidden = (e > 12) & (inside < BEHIND - 12) & (z > -1240) & (z < 790) & (end * step(-950, -1250, z) < high - 30)
WALLED = 34.                                                   # the ground goes on as far as this under the wall: where water has eaten into it, one stands there
land.over_at = lambda xz: at(far, xz, FAR)
say('near')

# ------------------------------------------------------------ the walls
Z0 = 800.
zr = Z0 - np.arange(0, 2049.)
zl = Z0 - 2048 + np.arange(0, 2049.)
sides = dict(r=(np.stack([RIGHT(zr), zr], 1), TOP_R(zr), lambda z0: Z0 - z0), l=(np.stack([LEFT(zl), zl], 1), TOP_L(zl), lambda z0: z0 - Z0 + 2048))
away = lambda base: lambda s, y: np.clip(.0085 * np.hypot(base[np.clip(np.round(s).astype(int), 0, 2048), 0], base[np.clip(np.round(s).astype(int), 0, 2048), 1] - 60), 2.2, 14)
pics, more, walls = [], [], {}
for i, (which, (base, tops, of)) in enumerate(sides.items()):
    a, b, d_, y_, tops_, side_ = green_rock.wall(land, 'wall_' + which, base, tops, 60 + 25 * i, [(of(z0), w_) for k_, z0, w_, _ in FALLS if k_ == which], 4 * i, away(base))
    pics += a
    more += b
    walls[which] = base, tops_, d_, y_, side_, of
land.pile('reliefs.png', pics + more)
say('walls', sum(v for k_, v in land.tris.items() if k_.startswith('wall')))

# ------------------------------------------------------------ falling water: ribbons that face the eye (green/fall.gdshader), its spray, and clouds on the walls
fv, fn, fuv, fc, ft = [], [], [], [], []
veils, foots = [], []
for which, z0, w_, luck in FALLS:
    base, tops_, d_, y_, side_, of = walls[which]
    i = int(round(of(z0)))
    o, al = side_[i], np.array([-side_[i][1], side_[i][0]])
    r = int(np.searchsorted(np.linspace(0, green_rock.OVER, green_rock.DOTS), .965))
    lip = base[i] + o * (d_[r, max(i - 3, 0):i + 4].max() + .4)
    y0 = float(y_[r, i])
    foot = lip + o * 13
    ground = float(land.floor_at(foot[None])[0])
    tall = y0 - ground + 5
    rows = np.unique(np.concatenate([np.linspace(0, 24, 7), np.arange(24, tall, 11.), [tall]]))
    big = 0 if np.hypot(*lip) > 420 else 1
    for layer in range(3 if big else 2):                       # a body, a veil round it, single drops
        k0 = sum(map(len, fv))
        c = lip[None] + o[None] * (1.2 + 12.5 * (1 - np.exp(-rows / 60)) + layer * 1.3)[:, None]
        for m, u in enumerate((-1, 1)):
            fv.append(np.column_stack([c[:, 0], y0 - rows, c[:, 1]]))
            fn.append(np.tile([o[0], 0, o[1]], (len(rows), 1)))
            fuv.append(np.column_stack([np.full(len(rows), u), rows]))
            fc.append(np.column_stack([np.full(len(rows), luck), np.full(len(rows), w_ / 40), np.full(len(rows), layer / 4), np.clip(y0 - rows - ground, 0, 400) / 400]))
        m = len(rows)
        j = np.arange(m - 1)
        ft += [np.stack([k0 + j, k0 + j + m, k0 + j + m + 1], 1), np.stack([k0 + j, k0 + j + m + 1, k0 + j + 1], 1)]
    foots.append([foot[0], ground, foot[1], w_])
    for j in range(8 if big else 5):
        hh = g.uniform(24, 58) * (.55 + w_ / 20)
        a_, b_ = g.uniform(0, 42), g.normal(0, 15)
        veils.append([foot[0] + o[0] * a_ + al[0] * b_, ground - a_ * .30 + hh * g.uniform(.16, .46), foot[1] + o[1] * a_ + al[1] * b_, hh * g.uniform(1.3, 2.2), hh, g.random(), g.uniform(.40, .80), 1])
land.shape('falls', np.concatenate(fv), np.concatenate(fn), np.concatenate(ft), 'fall', np.concatenate(fc), np.concatenate(fuv))
for which, spots in (('r', (330, -30, -290, -420, -600, -900, -1150)), ('l', (260, 60, -150, -300, -470, -620, -760, -930, -1180))):
    base, tops_, d_, y_, side_, of = walls[which]
    for z0 in spots:                                           # a bank of cloud is a few sheets that lie together
        i = int(np.clip(of(z0), 0, 2048))
        o, al = side_[i], np.array([-side_[i][1], side_[i][0]])
        lie = tops_[i] * g.uniform(.40, .76)
        for j in range(g.integers(3, 6)):
            hh = g.uniform(26, 60)
            b_ = g.normal(0, 62)
            c = base[i] + o * g.uniform(46, 84) + al * b_
            veils.append([c[0], lie + g.normal(0, 13), c[1], hh * g.uniform(3.2, 6.0), hh, g.random(), g.uniform(.45, .95), 0])
land.told['veils'] = np.round(np.array(veils, float), 3).tolist()


# ------------------------------------------------------------ the river and the brook: UV runs with the water (metres across, metres along)
def ribbon(line, y, half, cols, depth, foam, name):
    al = unit(np.gradient(line, axis=0))
    o = np.stack([-al[:, 1], al[:, 0]], 1)
    v = np.stack([np.column_stack([line[:, 0] + o[:, 0] * u * half, y, line[:, 1] + o[:, 1] * u * half]) for u in cols], 1)
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    uv = np.stack([np.column_stack([u * half, run]) for u in cols], 1)
    c = np.stack([np.column_stack([depth(u), foam(u), al[:, 0] * .5 + .5, al[:, 1] * .5 + .5]) for u in cols], 1)
    m = len(cols)
    i = np.arange((len(line) - 1) * m).reshape(-1, m)[:, :-1].ravel()
    t = np.concatenate([np.stack([i, i + 1, i + m + 1], 1), np.stack([i, i + m + 1, i + m], 1)])
    v = v.reshape(-1, 3)
    if np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])[:, 1].sum() < 0:
        t = t[:, ::-1]
    n = np.tile([0, 1., 0], (len(v), 1))
    land.shape(name, v, n, t, name, c.reshape(-1, 4), uv.reshape(-1, 2))


rr = np.concatenate([RIVER[(RIVER[:, 1] > -300)][::2], RIVER[RIVER[:, 1] <= -300][::7]])[::-1]      # it comes down from the mountains
ri = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(rr, axis=0), axis=1))])
quick = np.clip(.5 + 1.5 * line1(ri[-1] - ri, 62, 47, 2), 0, 1)       # quick and calm places take turns
half = np.full(len(rr), 13.)
ribbon(rr, np.zeros(len(rr)), half, [-1, -.62, -.3, 0, .3, .62, 1], lambda u: np.full(len(rr), np.clip(1.08 - abs(u) * 1.75, 0, 1)), lambda u: np.clip(.10 + .62 * quick - .1 * (abs(u) > .5), 0, 1), 'river')
fall_b = np.clip(-np.gradient(bh) * 2.4, 0, 1)
ribbon(BROOK, bh + .02, bw + .6, [-1, -.5, 0, .5, 1], lambda u: np.full(len(BROOK), .30 * (1 - abs(u))), lambda u: np.clip(.34 + fall_b * 2.2, 0, 1), 'brook')

# ------------------------------------------------------------ what lies where. far: wood, snow, lush grass, rock. near: way, lush grass, stones, moss and earth
slope = lambda h, c: np.hypot(*np.gradient(h, c))
sl = slope(far, CELL_FAR)
wood_n = noise(p, 210, 51, 4)
woods = np.where(cliff, np.maximum(step(.0, .25, wood_n + .15), step(75, 40, e)) * step(560, 420, far + 60 * noise(p, 150, 52, 3)), step(-100, -48, e + 38 * wood_n) * step(1.1, .9, sl))
woods *= np.where(cliff, step(1.15, .9, sl), 1)
snow = step(330, 500, far + 150 * noise(p, 120, 53, 4) - 160 * (z > -1100)) * step(2.6, 1.7, sl + .8 * noise(p, 45, 58, 3))
lies_far = np.dstack([woods * np.where(cliff, 1., step(250, 420, np.hypot(x, z))), snow, .5 + .5 * noise(p, 90, 54, 3), step(.85, 1.30, sl + .5 * noise(p, 60, 55, 4)) * step(260, 380, far) * (1 - snow)])
edge = step(w + 3.6 + 9 * bar, w + .8 + 3 * bar, dr)
wood_near = step(-92, -44, near_e + 30 * noise(q, 90, 56, 3)) * (near_e < 9)
wood_near = wood_near * (1 - np.exp(-(line_far(q, np.array([(214, -160), (150, -128), (110, -100.)]))[0] / 26) ** 2))      # a clearing under the great fall
drift_ = noise(q, 26, 59, 3)                                  # where the grass is high, and where it was cut
lies_near = np.dstack([np.maximum(step(2.1, .9, d) * (.80 + .5 * noise(q, 2.2, 57, 3)) - .5 * np.exp(-(d / .34) ** 2) * (noise(q, 7, 58, 2) > -.1), 0),
                       np.clip(.42 + .75 * drift_, 0, 1),
                       np.maximum(np.maximum(edge * (.75 + .5 * noise(q, 4, 60, 3)), step(-40, -4, near_e) * (.35 + .6 * noise(q, 11, 61, 3))), step(wb + 1.5, wb, db) * .9),
                       wood_near * (.72 + .4 * noise(q, 8, 62, 3))])

# where grass stands and how high (r), and three kinds of flowers: green/sward.gd grows it round the eye
free = step(1.2, 2.3, d) * step(w + .8 + 7 * bar, w + 2.6 + 10 * bar, dr) * step(wb + 1.2, wb + 2.4, db) * step(-18, -50, near_e)
free = free * (1 - step(12.5, 10.5, np.hypot(q[..., 0] - BRIDGE[0], q[..., 1] - BRIDGE[1])) * step(3.2, 2.2, d))
tall_ = free * (.52 + .40 * step(-.35, .45, drift_)) * (1 - .55 * wood_near) * (1 - .45 * step(4.5, 2.3, d))
patch = lambda long, seed, a, b: step(a, b, noise(q, long, seed, 3) + .18 * noise(q, 7, seed + 1, 2)) * free * (1 - wood_near)
sward = np.dstack([tall_, patch(38, 70, .02, .42), patch(46, 73, .06, .46), patch(34, 76, .10, .50)])
land.picture('sward.png', (np.clip(sward, 0, 1) * 255 + .5).astype(np.uint8))

# ------------------------------------------------------------ trees
pic, box = grow.picture()
land.picture('plants.png', pic, True)
shapes, pics_, sizes = grow.trees()
KINDS = list(shapes)
for name, (a, al_, b, bl) in shapes.items():
    paint = 'bark' if name.startswith('maple') else 'trunk'
    for j, (tr, le) in enumerate(((a, al_), (b, bl))):
        land.shape('%s_%d' % (name, j), tr[0], tr[1], tr[4], paint, tr[3], tr[2], kind=True)
        land.shape('%s_l%d' % (name, j), le[0], le[1], le[4], 'needles' if paint == 'trunk' else 'leaves', le[3], le[2], kind=True)
pics_ = pics_ + [np.zeros_like(pics_[0])] * (12 - len(pics_))
land.picture('trees.png', np.concatenate([np.concatenate(pics_[i:i + 4], 1) for i in (0, 4, 8)], 0), True)
sizes = np.array(sizes)
clumps = np.array([42., 38., 36., 44.])                       # how wide the four small woods at 8 to 11 are

hero = np.array([(-84, 158, 0), (6., 128, 0), (-78, 66, 1), (46, 8, 0), (-22, -40, 1), (26, 176, 2), (-58, -70, 0), (70, -30, 2), (-40, -140, 1), (-112, 96, 2), (112, 30, 1), (128, 150, 0), (-110, -10, 0), (96, -58, 2),
                 (-104, 214, 1), (60, 232, 2), (-70, -124, 2)])
gap = 5.4 + 2.5 * step(0, .5, noise(q, 60, 63, 3))
places = strew(NEAR - 6, gap, np.clip(wood_near * step(5, 12, d) * step(w + 4, w + 8, dr) * step(4, 7, db), 0, 1), 11, 2.0, over=NEAR - 6)
lone = strew(NEAR - 20, 18., .26 * step(16, 28, d) * step(w + 5, w + 9, dr) * (near_e < -60) * step(.1, .4, noise(q, 70, 64, 3)) * step(8, 12, db), 12, .8, over=NEAR - 20)
shore = strew(NEAR - 20, 9., .5 * step(w + 2.5, w + 4, dr) * step(w + 9, w + 6, dr) * step(.02, .3, noise(q, 45, 68, 3)) * step(10, 18, d), 15, .8, over=NEAR - 20)
apart = lambda a, b, r: a[np.linalg.norm(a[:, None] - b[None], axis=-1).min(1) > r]
lone, shore = apart(lone, hero[:, :2], 17), apart(shore, hero[:, :2], 11)
# nothing stands in front of the great fall from where one first sees it
places = np.concatenate([hero[:, :2], places, lone, shore])
height = at(step(-60, -10, near_e), places, NEAR)             # further up the slope stand more spruces
u = g.random(len(places))
kind = np.where(u < .30 + .45 * height, g.integers(3, 5, len(places)), g.choice(3, len(places), p=[.22, .40, .38]))
kind[:len(hero)] = hero[:, 2]
kind[-len(shore) - len(lone):] = np.where(g.random(len(shore) + len(lone)) < .5, 2, 1)
size = g.uniform(.74, 1.14, len(places))
size[:len(hero)] = g.uniform(.95, 1.08, len(hero))
feet = np.column_stack([places[:, 0], at(near, places, NEAR) - .12, places[:, 1]])

EYES = np.array([(-54, 1.7, 214), (-34, 1.7, 160), (0, 1.7, 230), (-40, 1.7, 60), (20, 1.7, 170), (2, 2.5, -15), (60, 1.7, -60), (110, 1.7, -104), (-70, 9, 262), (40, 1.7, 60), (-100, 14, 30), (120, 14, 60), (0, 14, 120), (-60, 1.7, -100), (30, 1.7, -190), (120, 1.7, 180), (-120, 1.7, 160),
                 (0, 40, 200), (0, 40, 60)], float)


@njit(cache=True, parallel=True)
def _views(h, eyes, cell, wide):
    """how far under the line of sight every point lies, seen from the best of all eyes: more than 0, and nobody ever sees it"""
    n = h.shape[0]
    out = np.full((n, n), 1e9)
    for i in prange(n):
        for j in range(n):
            for e in range(len(eyes)):
                ex, ey, ez = (eyes[e, 0] / wide + .5) * (n - 1), eyes[e, 1], (eyes[e, 2] / wide + .5) * (n - 1)
                dx, dz = j - ex, i - ez
                m = int(max(abs(dx), abs(dz)))
                hid = -1e9
                dist = np.sqrt(dx * dx + dz * dz) * cell + 1e-3
                for k in range(3, m - 1):
                    t = k / m
                    a = h[int(ez + dz * t + .5), int(ex + dx * t + .5)]
                    need = ey + (a - ey) / t                   # how high one has to be here to look over that
                    if need > hid:
                        hid = need
                out[i, j] = min(out[i, j], hid - h[i, j])
    return out


small = far.copy()
for which in 'rl':                                            # the walls as they really stand
    base, tops_, *_ = walls[which]
    m = (e_r if which == 'r' else e_l)
    t_ = np.interp(z if which == 'r' else z, base[::-1, 1] if which == 'r' else base[:, 1], tops_[::-1] if which == 'r' else tops_)
    small = np.where((m > -2) & (m < 60) & (np.abs(z + 224) < 1010), np.maximum(small, t_ - 2), small)
eyes = EYES.copy()
eyes[:, 1] += at(near, EYES[:, [0, 2]], NEAR)
under = _views(small[::4, ::4], eyes, CELL_FAR * 4, FAR)
under = ndimage.zoom(under, (N - 1) / (under.shape[0] - 1), order=1)[:N, :N]
seen = ndimage.minimum_filter(under, 5) < 26                  # a tree is higher than the ground it stands on
say('seen', seen.mean())

gapf = 8.5 + np.clip((np.hypot(x, z) - 260) / 42, 0, 17)
grove = np.where((np.maximum(np.abs(x), np.abs(z)) > NEAR / 2) & (np.hypot(x, z) < 1250), woods * step(1250, 1000, np.hypot(x, z)) * ((e < -4) | (inside > BEHIND + 4)), 0) * seen
fp = strew(FAR - 60, gapf, grove, 13, 1.6, over=FAR - 60)
# a row of its own right behind the rim, that one sees against the sky
rimmed = []
for which in 'rl':
    base, tops_, d_, y_, side_, of = walls[which]
    r = int(np.searchsorted(np.linspace(0, green_rock.OVER, green_rock.DOTS), 1.0))
    i = np.sort(g.choice(2040, 560, replace=False))
    i = i[line1(i, 60, 90) > -.32]
    rimmed.append(np.column_stack([*(base[i] + side_[i] * (d_[r, i] - g.uniform(1, 9, len(i)))[:, None]).T, tops_[i] - 1.5]))
rimmed = np.concatenate(rimmed)
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .4, fp[:, 1]])
fk = np.where(g.random(len(fp)) < step(300, 480, np.hypot(fp[:, 0], fp[:, 1])), g.choice([8, 9, 9, 10, 10, 11], len(fp)), g.choice([0, 1, 1, 2, 3, 3, 4, 5, 6, 7], len(fp)))
of_ = lambda k: np.where(k > 7, clumps[np.clip(k - 8, 0, 3)], sizes[np.where(k > 4, np.clip(k - 5, 0, 4), k)])
fs = g.uniform(.80, 1.2, len(fp))
rk = np.where(g.random(len(rimmed)) < .66, g.integers(3, 5, len(rimmed)), g.integers(1, 3, len(rimmed)))
rs = g.uniform(.45, 1.0, len(rimmed)) * sizes[rk]
say(len(places), 'trees near', len(fp), 'far', len(rimmed), 'on the rim')
pick = lambda k: np.stack([k % 4, k // 4], 1)
other = np.where((g.random(len(kind)) < .5) & (kind < 3), kind + 5, kind)
for i, name in enumerate(KINDS):                               # a tree and its picture are one crowd: in two, the squares differ and it is gone for some metres in between
    j = kind == i
    land.crowd(name, feet[j], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1'], ['sprite']], [8, 50, 9000], size[j], seed=i, sprite=pick(other[j]) + [8, 0], paint='far_trees', cell=16)
    for c in land.crowds[-1]['cells']:
        c[3] = round(c[3] + sizes[i] * .55, 1)                 # it reaches as far as its crown
land.crowd('far_trees', np.concatenate([ff, rimmed[:, [0, 2, 1]]]), [['sprite']], [9000], np.concatenate([fs * of_(fk), rs]), 0., sprite=pick(np.concatenate([fk, rk])), paint='far_trees', cell=200)

# ------------------------------------------------------------ bushes and ferns, boulders, a wall of loose stones, a bridge
up = lambda s_, less=0.: np.column_stack([s_[:, 0], at(near, s_, NEAR) - less, s_[:, 1]])
for i, (w_, t_, b_) in enumerate(((2.3, 1.7, ('beech', 'pale')), (1.7, 1.1, ('oak', 'ivy')))):
    v, n, uv, c, t = grow.bush(400 + i, w_, t_, [box[k_] for k_ in b_])
    land.shape('bush%d' % i, v, n, t, 'bushes', c, uv, kind=True)
for i in range(2):
    v, n, uv, c, t = grow.fern(410 + i, box['fern'], 8 if i else 6)
    land.shape('fern%d' % i, v, n, t, 'leaves', c, uv, kind=True)
fringe = step(-120, -84, near_e + 30 * noise(q, 90, 56, 3)) * step(-20, -60, near_e)
bushy = np.clip(.55 * fringe * step(.0, .3, noise(q, 22, 80, 2)) + .40 * step(w + 1.8, w + 3, dr) * step(w + 7, w + 5, dr) * step(.05, .35, noise(q, 30, 81, 2)), 0, 1) * step(3.5, 6, d) * step(3, 5, db)
bp = strew(NEAR - 16, 3.2, bushy, 82, .8, over=NEAR - 16)
bk = g.integers(0, 2, len(bp))
for i in range(2):
    land.crowd('bush%d' % i, up(bp[bk == i], .28), [['bush%d' % i]], [130], g.uniform(.65, 1.5, (bk == i).sum()), seed=83 + i, cell=32)
fe = strew(NEAR - 16, 1.7, np.clip(.55 * wood_near * step(0, .3, noise(q, 15, 84, 2)) + .5 * step(5, 2.5, db) * step(w + 6, w + 14, dr) * (.4 + noise(q, 9, 85, 2)), 0, 1) * step(wb + 1, wb + 1.6, db) * step(2.5, 4, d), 86, .8, over=NEAR - 16)
fk_ = g.integers(0, 2, len(fe))
for i in range(2):
    land.crowd('fern%d' % i, up(fe[fk_ == i]), [['fern%d' % i]], [52], g.uniform(.7, 1.5, (fk_ == i).sum()), seed=87 + i, cell=32)
say(len(bp), 'bushes', len(fe), 'ferns')

for i in range(3):
    flat = np.array([1.2, .85, 1.]) * [1, 1.3, .8][i]
    f = lambda p, i=i, flat=flat: np.maximum((np.linalg.norm(p / flat, axis=-1) - 1) * .7 + .34 * noise(p, 1.1, 90 + i, 3, kind='lump') + .03 * noise(p, .25, 95 + i, 2), -.5 - p[..., 1])
    v, n, t = carve(f, (-2, -.6, -2), (2, 1.7, 2), .07, .018)
    moss = step(.2, .75, n[:, 1] + .45 * noise(v, .6, 98 + i, 3))
    c = np.stack([.4 + .6 * nooks(f, v, n, .7, 4), moss, 0 * moss, 0 * moss + 1], 1)
    for j, off in enumerate((.075, .21, .42)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
st = strew(NEAR - 20, 1.9, np.clip(.50 * step(w + 2, w - .5, dr) * step(w - 3.5, w - 1, dr) + .20 * step(w, w - 2, dr) * step(0, .3, line1(sr, 62, 47, 2)) + .95 * step(wb + 1.8, wb, db) * step(wb - 1.6, wb - .4, db) + .05 * step(4, 9, d) * step(.15, .4, noise(q, 40, 67, 3)) + .40 * step(-60, -20, near_e) * (near_e < 4), 0, 1)
           * step(3, 5, np.hypot(q[..., 0] - BRIDGE[0], q[..., 1] - BRIDGE[1]) - 5), 14, .8, over=NEAR - 20)
big_ = at(np.maximum(step(-90, -20, near_e), .62 * step(4.5, 1.5, db)), st, NEAR)
sk = g.choice(3, len(st))
# boulders that stand in the river, and the white water behind them (green/river.gdshader)
fast = np.clip(.5 + 1.5 * line1(sr, 62, 47, 2), 0, 1)
rocks = strew(NEAR - 20, 3.4, np.clip(.10 + .55 * fast * step(w + 1, w - 2, dr) + .35 * step(w + 1.5, w, dr) * step(w - 3, w - 1.5, dr), 0, 1) * (dr < w + 1.5) * step(8, 14, np.hypot(q[..., 0] - BRIDGE[0], q[..., 1] - BRIDGE[1])), 17, .55, over=NEAR - 20)
rock_s = g.uniform(1.0, 2.1, len(rocks))
rock_k = g.choice(3, len(rocks))
al_ = -unit(np.gradient(RIVER, axis=0))
wakes = np.zeros((N, N))
for p_, s_ in zip(rocks, rock_s):
    f_ = al_[np.linalg.norm(RIVER - p_, axis=1).argmin()]
    c_ = np.round((p_ / NEAR + .5) * (N - 1)).astype(int)
    b_ = slice(max(c_[1] - 40, 0), c_[1] + 41), slice(max(c_[0] - 40, 0), c_[0] + 41)
    o_ = q[b_] - p_
    u_, v_ = o_ @ f_, np.abs(o_ @ np.array([-f_[1], f_[0]]))
    wakes[b_] = np.maximum(wakes[b_], np.exp(-(v_ / (.95 * s_ + .13 * np.maximum(u_, 0))) ** 4) * step(-1.5 * s_, -.8 * s_, u_) * np.exp(-np.maximum(u_, 0) / (3.2 * s_)))
land.picture('wakes.png', (np.clip(wakes, 0, 1) * 255 + .5).astype(np.uint8))
st, sk = np.concatenate([st, rocks]), np.concatenate([sk, rock_k])
stone_size = np.concatenate([g.uniform(.25, .95, len(big_)) * (1 + 2.4 * big_ * g.random(len(big_))), rock_s])
for i in range(3):
    j = sk == i
    land.crowd('stone%d' % i, up(st[j], .08), [['stone%d_0' % i], ['stone%d_1' % i], ['stone%d_2' % i]], [5, 26, 130], stone_size[j], seed=20 + i, cell=16)


def stones_laid(b_, lo, hi, seed, cell, less=None):
    """single stones, each a round-edged block (middle, half its size, how it is turned), melted into one skin"""
    def f(p):
        o = np.full(p.shape[:-1], 9.)
        w_ = .022 * noise(p, .22, seed, 2)
        for c, r, a in b_:
            q_ = p - np.array(c)
            m_ = np.abs(q_[..., 0]) < r[0] + .3
            q_ = q_[m_]
            q_ = q_ + np.cross(np.broadcast_to(a, q_.shape), q_)
            k_ = np.abs(q_) - (np.array(r) - .045)
            o[m_] = np.minimum(o[m_], np.linalg.norm(np.maximum(k_, 0), axis=-1) + np.minimum(k_.max(-1), 0) - .045)
        return o + w_
    v, n, t = carve(f, lo, hi, cell, .012)
    moss = step(.35, .8, n[:, 1] + .5 * noise(v, .5, seed, 3)) * .9
    return v, n, np.stack([.30 + .70 * nooks(f, v, n, .22, 4), moss, 0 * moss, 0 * moss + 1], 1), t


@grow.kept
def laid(seed, long=3.):
    """three metres of a wall of loose stones"""
    g = np.random.default_rng(seed)
    b_ = []
    y = -.12
    while y < .86:
        tall = g.uniform(.13, .23)
        for s_ in (-1, 1):
            x_ = -long / 2 - g.uniform(0, .2)
            while x_ < long / 2:
                ww = g.uniform(.20, .55)
                b_.append(((x_ + ww / 2, y + tall / 2, s_ * (.17 - .07 * y)), (ww / 2 - .012, tall / 2 - .006, .155 - .04 * y), g.normal(0, .10, 3)))
                x_ += ww
        y += tall
    for i in range(int(long / .3)):                            # flat ones on top, on their edges
        b_.append(((-long / 2 + .15 + i * .3 + g.normal(0, .03), y + .08, g.normal(0, .02)), (.13, .13 * g.uniform(.8, 1.3), .23), g.normal(0, .16, 3)))
    return stones_laid(b_, (-long / 2 - .1, -.15, -.45), (long / 2 + .1, 1.3, .45), seed, .04)


for i in range(2):
    v, n, c, t = laid(300 + i)
    for j, off in enumerate((.055, .085)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('laid%d_%d' % (i, j), v2, n2, t2, 'laid', c2, kind=True)
    x_ = np.linspace(-1.52, 1.52, 7)                          # from afar only its uneven back is left
    top_ = np.array([1.02 + .07 * np.sin(k_ * 2.1 + i * 3) for k_ in range(6)] + [1.02 + .07 * np.sin(i * 3)])
    v = np.concatenate([np.stack([x_, 0 * x_ + (y_ if y_ < 0 else top_), 0 * x_ + z_], 1) for y_, z_ in ((-.15, .36), (1, .22), (1, -.22), (-.15, -.36))])
    n = np.repeat(unit(np.array([[0, .15, 1.], [0, .9, .7], [0, .9, -.7], [0, .15, -1.]])), 7, axis=0)
    k_ = np.concatenate([np.arange(6) + 7 * r_ for r_ in range(3)])
    land.shape('laid%d_2' % i, v, n, np.concatenate([np.stack([k_, k_ + 1, k_ + 8], 1), np.stack([k_, k_ + 8, k_ + 7], 1)]), 'laid', np.repeat([[.7, .2, 0, 1], [1, .6, 0, 1], [1, .6, 0, 1], [.7, .2, 0, 1.]], 7, axis=0), kind=True)
wp, wy = [], []
al = unit(np.gradient(WAY, axis=0))
for a_, b_, s_ in ((4, 96, -1), (128, 196, 1)):
    for m in np.arange(a_, b_, 2.86):
        i = int(m)
        c = WAY[i] + s_ * 3.5 * np.array([-al[i, 1], al[i, 0]])
        wp.append(c)
        wy.append(np.arctan2(-al[i, 1], al[i, 0]))
wp, wy = np.array(wp), np.array(wy)
e1 = np.stack([np.cos(wy), -np.sin(wy)], 1)
rise = (at(near, wp + e1, NEAR) - at(near, wp - e1, NEAR)) / 2
half_ = g.random(len(wp)) < .5
for i in range(2):
    j = half_ == bool(i)
    land.crowd('laid%d' % i, up(wp[j], .04), [['laid%d_0' % i], ['laid%d_1' % i], ['laid%d_2' % i]], [7, 26, 260], 1., wy[j], seed=61 + i, cell=16, rise=rise[j])


SPAN, WIDE = 7.6, 1.75


@grow.kept
def bridge():
    """one arch of old stones over the river, humped, with low sides: x along the way, z across it, 0 at the water"""
    g = np.random.default_rng(9)
    R, cy = 8.6, -4.6                                          # the arch is a piece of a circle
    road = lambda x_: 4.85 - 2.55 * (np.abs(x_) / 11.5) ** 1.7
    b_ = []

    def arch(p):
        return np.hypot(p[..., 0], p[..., 1] - cy) - R

    def f(p):
        x_, y_, z_ = p[..., 0], p[..., 1], p[..., 2]
        a = np.arctan2(x_, y_ - cy)
        ring = arch(p)
        side_ = np.abs(z_) - (WIDE + .32)
        body = np.maximum(np.maximum(side_, y_ - road(x_)), -ring)
        # courses of stones in the sides, wedge stones round the arch
        course = np.floor(y_ / .40)
        off = (course % 2) * .37 + .2 * np.sin(course * 5.1)
        u_ = (x_ + off) / (.78 + .10 * np.sin(course * 3.7))
        joint = np.minimum(np.abs(u_ - np.round(u_)) * .78, np.abs(y_ / .40 - np.round(y_ / .40)) * .40)
        wedge = a * (R + .3) / .44
        jw = np.minimum(np.abs(wedge - np.round(wedge)) * .44, np.abs(ring - .72))
        inring = ring < .72
        lucky = np.where(inring, np.sin(np.floor(wedge + .5) * 12.9) * .035 - .05, np.sin(np.floor(u_ + .5) * 7.3 + course * 11.1) * .045)
        cutin = .075 * np.exp(-(np.where(inring, jw, joint) / .045) ** 2)
        body = body + (lucky + cutin) * step(-.5, -.05, side_ - .0)
        para = np.maximum(np.maximum(np.abs(np.abs(z_) - (WIDE + .10)) - .21, y_ - road(x_) - .62 - .05 * np.sin(np.floor(x_ / .85) * 9.1)), road(x_) - .3 - y_)
        gapj = .05 * np.exp(-((x_ / .85 - np.round(x_ / .85)) * .85 / .045) ** 2)
        para = np.maximum(para + gapj, np.abs(x_) - 9.4)
        return np.minimum(body, para) + .035 * noise(p, .5, 55, 3) + .06 * noise(p, 1.7, 56, 2)
    v, n, t = carve(f, (-11.5, -1.6, -2.4), (11.5, 5.8, 2.4), .085, .022)
    way = step(1.95, 1.6, np.abs(v[:, 2])) * step(.6, .8, n[:, 1])
    moss = np.clip(step(.30, .85, n[:, 1] + .6 * noise(v, .7, 57, 3)) + .8 * step(.12, .5, noise(v * [1, .6, 1], 1.5, 58, 3) - .1 * v[:, 1] + .15), 0, 1)
    c = np.stack([.28 + .72 * nooks(f, v, n, .5, 4), moss * (1 - .8 * way), way * .9, np.zeros(len(v))], 1)
    return v, n, c, t


v, n, c, t = bridge()
i = int(np.linalg.norm(WAY - BRIDGE, axis=1).argmin())
f_ = unit(WAY[i + 4] - WAY[i - 4])
m = np.array([[f_[0], 0, -f_[1]], [0, 1, 0], [f_[1], 0, f_[0]]])
t2, v2, n2, c2 = thin_more(v, n, c, t, .075)
uv2 = np.array(v2[:, :2])                                     # the shader lays its stones by these
v2, n2 = v2 @ m.T, n2 @ m.T
sink = -1.75 + .85
v2 = v2 + [BRIDGE[0], sink, BRIDGE[1]]
c2 = np.array(c2, float)
c2[:, 3] = np.clip(v2[:, 1] - at(near, v2[:, [0, 2]], NEAR), 0, 120) / 120
land.shape('bridge', v2, n2, t2, 'bridge', c2, uv2)
deck = lambda s_: 4.85 - 2.55 * (np.abs(s_) / 11.5) ** 1.7 + sink
say('things')

# ------------------------------------------------------------ and write it all
top_near = near.copy()
crowned = top_near.copy()
stamp(top_near, near, NEAR, places, size * sizes[kind] * .93, size * sizes[kind] * np.array([.86, .80, .72, .30, .34])[kind])
stamp(top_near, near, NEAR, wp, np.full(len(wp), 1.1), np.full(len(wp), 2.2))
stamp(top_near, near, NEAR, bp, np.full(len(bp), 1.4), np.full(len(bp), 2.2))
along_, over_ = (q[..., 0] - BRIDGE[0]) * f_[0] + (q[..., 1] - BRIDGE[1]) * f_[1], -(q[..., 0] - BRIDGE[0]) * f_[1] + (q[..., 1] - BRIDGE[1]) * f_[0]
covered = (np.abs(along_) < 10.5) & (np.abs(over_) < 2.0)
top_near = np.where(covered, np.maximum(top_near, deck(along_)), top_near)
walk = np.where((np.abs(along_) < 10.8) & (np.abs(over_) < 1.7), np.maximum(near, deck(along_)), near)      # where feet stand
top_far = small.copy()
stamp(top_far, far, FAR, fp, fs * of_(fk) * np.where(fk > 7, .5, .9), fs * of_(fk) * np.where(fk > 7, .8, .6))
dist = np.maximum(np.hypot(x, z - 60) - 60, 40)
tol = .015 * dist * np.where((e > 15) & (e < 70), 4, 1) * np.where(ndimage.minimum_filter(under, 9) < 4, 1, 12) * np.where(z < -1150, .45, 1)
near_tol = np.clip(.045 + .003 * np.maximum(d - 3, 0), .045, .12) * (1 + 3 * step(-60, -20, near_e))      # grass and feet stand on the table, not on the triangles
land.ground(np.where(hidden, floor_ - 3, far), np.where(near_e > 33, finer(floor_) - 1, near), tol, near_tol * np.where(near_e > 36, 60, 1), pieces=(5, 6))
say('triangles', land.tris['near'], land.tris['far'])
under_ = ndimage.gaussian_filter((top_near > crowned + 2).astype(float), 5) * (1 - .8 * wood_near)      # under a tree that stands alone it is darker, not lighter
land.pictures(far, near, lies_far, lies_near, top_far, np.where(near_e > 14, np.maximum(top_near, finer(small)), top_near), dark_near=(1 + .7 * wood_near) * (1 - .48 * under_))
say('shade')
clouds.puffs(land.file('puffs.png'), low=1300, high=2700, cover=.55, long=2300, flat=.9, seed=34, dense=.007)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.92, .016, 6, .8), (.75, .012, 7, .7)], 25, 1.2)
land.png_import('horizon.png')
land.told['boxes'] = {k_: [round(float(b_), 4) for b_ in v_] for k_, v_ in box.items()}
land.told['tall'] = np.round(sizes, 2).tolist()              # the pictures of the near trees grow with them (green/tree.gdshader)
land.told['falls'] = np.round(np.array(foots), 2).tolist()
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(walk, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(walk)
say('done')

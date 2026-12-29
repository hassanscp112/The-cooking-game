"""The reed marsh: a road of trodden reeds goes from dry sand into reeds higher than two men, through a tunnel of them, and out onto a wide still lake
with a great reed hall on an island of cut reeds. Real place it was looked at from: the marshes of southern Iraq."""
import sys
import time

import numpy as np
from scipy import ndimage

import clouds
import desert_plants as dry
import landkit as kit
import marsh_houses as houses
import marsh_plants as plants
import marsh_tiles
from landbuild import Land, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, few, finer, join_tables, line_far, noise, rim, smax, smin, stamp, step, strew, table, unit
from plants import Cards

T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('marsh')
extent, shape_ = {}, land.shape


def shape(name, v, *rest, **more):
    extent[name] = float(np.linalg.norm(v, axis=1).max())
    shape_(name, v, *rest, **more)


land.shape = shape
which = marsh_tiles.make(land)
say('stuffs', which)

# ------------------------------------------------------------ where water, reeds and dry ground are: metres, > 0 inside, for any places (.., 2)
WAY = curve([(34, 300), (34, 262), (37, 220), (26, 184), (10, 154), (-3, 130), (-17, 108), (-31, 91), (-39, 75), (-36, 59), (-25, 45), (-12, 30), (0, 17), (10, 4), (14, -9), (13, -24), (6, -42), (-4, -64), (-16, -100), (-10, -150), (14, -204), (12, -262), (12, -300)], 1.)
ALONG = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(WAY, axis=0), axis=1))])
mark = lambda x, z: float(ALONG[np.argmin(np.linalg.norm(WAY - [x, z], axis=1))])
TUNNEL = (mark(4, 142), mark(-27, 95.5))                          # from where to where along the way
BRIDGES = [(mark(-35.6, 58.5), mark(-13.5, 31.8)), (mark(9, -33), mark(-2, -60))]
HALL = np.array([-14., 4.5])                                    # its middle; it looks towards where the sun goes down
SETS = np.array([-.866, .5])
# islands of cut reeds: x, z, half its length and width, which way it lies
ISLES = np.array([(-3.5, 2.5, 38., 26.5, .35), (-62, 31, 10, 7.5, .4), (-84, -16, 12, 8., -.3), (-52, -48, 8.5, 7, .9), (-118, 44, 10, 7, .2), (-138, -34, 13, 8, .1), (-172, 10, 9, 7, 1.2),
                  (57, -12, 9.5, 7., -.5), (66, 33, 8, 6.5, .8), (18, 58, 7.5, 6., .3)])
# where people live: x, z, which way (its door looks to where its own -x goes), which kind of house
HOMES = [(23., 15., .35, 0), (-13., -16.5, 2.6, 1), (13.5, 21.5, -2.0, 2), (-62, 31, .9, 0), (-83, -15, -.5, 1), (-52, -48, 2.2, 0), (-117, 44, 1.6, 2), (-139, -34, .2, 0), (-133.5, -29.5, 1.9, 1), (57.5, -12, 3.5, 1), (18, 58, -.9, 1), (-172, 10, .4, 0)]
CHANNELS = [([(66, -34), (92, -47), (118, -30), (112, -4), (128, 18), (156, 26), (186, 8), (226, 20), (300, 4), (420, 40)], 3.4),
            ([(-58, 78), (-72, 108), (-60, 136), (-86, 164), (-120, 160), (-150, 182), (-210, 170)], 3.0),
            ([(20, -52), (44, -76), (40, -108), (70, -134), (110, -128), (150, -150), (230, -140)], 3.2),
            ([(-40, -78), (-62, -106), (-54, -140), (-92, -168), (-150, -160), (-210, -186)], 3.0),
            ([(64, 44), (84, 66), (78, 96), (108, 112), (150, 100), (190, 124), (260, 110)], 2.8)]
POOLS = [(118., 8., 13.), (-66., 122., 11.), (72., -132., 13.), (96., 108., 9.)]


def dry_ground(p):
    x, z = p[..., 0], p[..., 1]
    edge = 196 + .62 * np.maximum(np.abs(x - 20) - 95, 0) + 26 * noise(p, 150, 21, 3) + 8 * noise(p, 34, 22, 2)
    return np.abs(z) - edge


def water(p):
    x, z = p[..., 0], p[..., 1]
    q = p + np.stack([17 * noise(p, 74, 31, 3), 17 * noise(p, 74, 32, 3)], -1) + np.stack([4.5 * noise(p, 17, 33, 2), 4.5 * noise(p, 17, 34, 2)], -1)
    lake = lambda cx, cz, rx, rz: (1 - np.hypot((q[..., 0] - cx) / rx, (q[..., 1] - cz) / rz)) * min(rx, rz)
    w = np.maximum(lake(-96, 2, 172, 74), lake(34, 0, 58, 62))
    away = np.hypot(x, z)
    w = np.maximum(w, np.where(away > 300, (noise(p * [1, 1.5], 520, 35, 4) - .05) * 330, -60) - 60 * step(420, 300, away))      # other lakes further out
    for line, r in CHANNELS:
        d, s, _ = line_far(p, curve(line, 3.))
        w = np.maximum(w, r + 1.0 * noise(p, 11, 36, 2) - d)
    for cx, cz, r in POOLS:
        w = np.maximum(w, lake(cx, cz, r, r * .86))
    return np.minimum(w, -dry_ground(p) - 9)


def isle(p, i):
    x, z, a, b, turn = ISLES[i]
    d = p - [x, z]
    c, s = np.cos(turn), np.sin(turn)
    u, v = d[..., 0] * c + d[..., 1] * s, -d[..., 0] * s + d[..., 1] * c
    return (1 - (np.abs(u / a) ** 2.4 + np.abs(v / b) ** 2.4) ** (1 / 2.4)) * min(a, b) + .9 * noise(p, 9, 40 + i, 2) + .35 * noise(p, 2.6, 60 + i, 2)


p, q = table(FAR), table(NEAR)
d, s, side = line_far(q, WAY)
isles = np.max([isle(q, i) for i in range(len(ISLES))], 0)
wet = water(q)
arid = dry_ground(q)
bridge = np.zeros_like(d)
for a, b in BRIDGES:
    bridge = np.maximum(bridge, step(a - 1.2, a + .6, s) * step(b + 1.2, b - .6, s))
in_tunnel = step(TUNNEL[0] - 4, TUNNEL[0] + 3, s) * step(TUNNEL[1] + 2, TUNNEL[1] - 2, s)
half = 2.05 + .16 * noise(q, 5, 71, 2)
dam = (half - d) * (1 - bridge) - 9 * bridge                   # > 0 on the way
free = np.maximum(np.maximum(wet, isles + 1.6), np.maximum(dam + 1.65, 4.4 * bridge - np.maximum(d - 1.5, 0)))
reeds = np.where(arid < -4, -free, np.minimum(-free, -arid * .8 + 3 + 7 * noise(q, 26, 72, 3)))      # > 0 in the reeds
# seldom a lone tuft stands out in the lake, before the edge
tufts = noise(q, 13, 73, 2) * 9 - 2.6 - .23 * np.maximum(wet - 3, 0)
reeds = np.maximum(reeds, np.where((isles < -7) & (dam < -4) & (bridge < .05) & (wet > 0) & (wet < 26), tufts, -9))
mask = reeds > 0
into = ndimage.distance_transform_edt(mask) * CELL_NEAR - ndimage.distance_transform_edt(~mask) * CELL_NEAR      # metres into the reeds, exact
say('where')

# ------------------------------------------------------------ heights
near = np.where(wet > 0, -.30 - np.minimum(.16 * np.maximum(wet, 0), 1.3), -.20 + .10 * noise(q, 7, 81, 3))
plain = .12 + .034 * np.maximum(arid, 0) + (.55 * noise(q, 46, 82, 3) + .16 * noise(q, 9, 83, 3)) * step(0, 26, arid) + .05 * noise(q, 2.2, 84, 2)
near = near + (np.maximum(plain, near) - near) * step(-7, 8, arid)
near = np.where(arid > 4, np.maximum(near, -.12), near)
top_dam = np.maximum(.66 + .05 * noise(q, 3, 85, 2), near + .06)
top_dam = np.where(arid > 0, ndimage.gaussian_filter(np.maximum(near, .1), 8) + .05, top_dam)
ruts = np.exp(-((d - .78) / .20) ** 2)
near = near + (top_dam - .05 * ruts - near) * step(-.95, .10, dam) * (arid < 30) + (top_dam - .10 * ruts - near) * step(-1.4, .4, half - d) * (arid >= 30)
isle_top = .74 + .10 * noise(q, 6, 86, 3) + .05 * noise(q, 1.4, 87, 2)
near = np.maximum(near, near + (isle_top - near) * step(-.55, .30, isles))
for hx, hz, yaw, kind in HOMES:                                # level ground under the houses
    near += (.76 - near) * step(5.2, 3.4, np.hypot(q[..., 0] - hx, q[..., 1] - hz)) * (isles > .2)
hall_u, hall_w = (q - HALL) @ SETS, (q - HALL) @ np.array([-SETS[1], SETS[0]])
near += (1.02 - near) * step(.5, -.1, np.maximum(np.abs(hall_u) - 16.6, np.abs(hall_w) - 5.5))
k = rim(NEAR, 14.)

w_far, a_far = water(p), dry_ground(p)
x, z = p[..., 0], p[..., 1]
bed_top = 3.7 + .9 * noise(p, 60, 91, 3)
land_far = .5 + .020 * np.maximum(a_far, 0) + 4.5 * noise(p, 330, 92, 4) * step(20, 300, a_far) + 9 * noise(p, 800, 93, 3) * step(200, 900, a_far)
far = np.where(w_far > 0, -1.6, bed_top)
far = np.where(a_far > -2, np.maximum(land_far, .3), far)
near = near * k + finer(far) * (1 - k)
far, near = join_tables(far, near)
say('heights')

# ------------------------------------------------------------ what lies where
patch = noise(q, 21, 101, 3)
bare = step(-.35, .05, noise(q, 7.5, 102, 3))
sand = step(6, 26, np.where(q[..., 1] > 0, arid, -99) + 9 * noise(q, 15, 103, 3))
grassy = step(4, 22, np.where(q[..., 1] < 0, arid, -99) + 9 * noise(q, 15, 104, 3))
road = step(-.5, .3, half - d)
lies_near = np.dstack([np.maximum(step(-.3, .5, isles) * (.90 + .3 * noise(q, 3, 105, 2)), road * (1 - .75 * step(10, 40, arid)) * (.86 + .4 * noise(q, 2.4, 106, 2))),
                       np.maximum(step(-7, 3, np.where(q[..., 1] < 0, arid, -99)) * step(20, 6, arid) * (1 - .7 * road), step(1.2, 3.5, isles) * step(.02, .22, patch) * .85 * (1 - road)),
                       sand * (1 - np.clip(1.15 * ruts * road * (noise(q, 4, 107, 2) > -.18) + .30 * road * (noise(q, 3, 109, 2) > .12), 0, 1)) + grassy * (1 - .9 * road * step(.35, .0, np.abs(d - .78) - .25)),
                       step(-6, 2, arid) * step(24, 8, arid) * step(-.15, .10, noise(q, 12, 108, 3)) * (1 - road)])
lies_far = np.dstack([step(-6, 6, a_far) * (z < 0), step(-6, 6, a_far) * (z >= 0) * step(-.35, -.1, noise(p, 120, 111, 3)), step(-20, 0, a_far) * step(70, 20, a_far) * step(-.1, .2, noise(p, 80, 112, 3)), 0 * x])
mere = np.dstack([np.clip(np.where(wet > 0, wet, 0) / 9, 0, 1),                                      # how deep
                  np.clip(np.minimum(np.maximum(-into, 0) / 16, np.maximum(-isles, 0) / 9), 0, 1),            # how open to the wind
                  np.clip(step(2.6, .2, -into) * step(-.05, .35, noise(q, 10, 113, 3)) * (into < .5) + .55 * step(.30, .55, noise(q, 24, 114, 3)) * step(9, 3, -into) * step(14, 20, -isles), 0, 1),      # duckweed
                  np.clip(into / 3, 0, 1)])
land.picture('mere.png', (mere * 255 + .5).astype(np.uint8))

# ------------------------------------------------------------ what grows
sheet = plants.sheet()
land.picture('plants.png', sheet.a, True)
say('pictures')
g = np.random.default_rng(5)


def cards(name, c, paint):
    v, n, uv, col, t = c
    land.shape(name, v, n, t, paint, col, uv, kind=True)


TALL = 5.
for i, (pics, m0, m1) in enumerate(((('reed0', 'reed1', 'reed2'), 4, 2), (('reed1', 'reed0', 'reed3'), 4, 2), (('reed3', 'reed2', 'reed1'), 3, 2))):
    cards('reed%d_0' % i, plants.reed_clump(sheet, pics, 2.5, TALL, m0, 11 + i), 'reeds')
    cards('reed%d_1' % i, plants.reed_clump(sheet, pics, 2.9, TALL, m1, 21 + i, .2), 'reeds')
cards('rush_0', plants.reed_clump(sheet, ('rush',), 1.7, 2.1, 3, 31, .3), 'reeds')
cards('rush_1', plants.reed_clump(sheet, ('rush',), 1.9, 2.1, 2, 32, .1), 'reeds')
high = 4.75 + .8 * noise(q, 42, 121, 3) + .35 * noise(q, 9, 122, 2)
high = high * (1 - .52 * step(-26, 2, arid)) * (1 + .14 * in_tunnel * step(12, 4, d))
high = np.where((wet > 3) & (into > 0), high * .72, high)     # the lone tufts in the lake
gap = np.where(into < 2.2, .92, np.where(into < 7, 1.7, 3.4))
thick = np.where(into > .15, 1., 0.) * (1 - .8 * step(-8, 6, arid)) * (k > .98)
feet2 = strew(NEAR - 6, gap, thick, 11, 2.4, over=NEAR - 6)
get = lambda t_, xz: at(t_, xz, NEAR)
size = get(high, feet2) / TALL * g.uniform(.80, 1.14, len(feet2))
kind = g.choice(3, len(feet2), p=[.40, .36, .24])
kind = np.where(get(arid, feet2) > -22, 2, kind)
feet = np.column_stack([feet2[:, 0], np.maximum(get(near, feet2), -.5), feet2[:, 1]])
for i in range(3):
    m = kind == i
    land.crowd('reed%d' % i, feet[m], [['reed%d_0' % i], ['reed%d_1' % i]], [17, 52], size[m], seed=i, cell=16)
rushes = strew(NEAR - 30, .85, ((into > -1.9) & (into < .2) & (isles < -1) & (dam < -2.1) & (bridge < .1) & (arid < 2)) * step(.0, .25, noise(q, 19, 123, 2)) * 1., 12, 1.6, over=NEAR - 30)
land.crowd('rush', np.column_stack([rushes[:, 0], np.maximum(get(near, rushes), -.35), rushes[:, 1]]), [['rush_0'], ['rush_1'], []], [15, 60, 61], g.uniform(.7, 1.2, len(rushes)), seed=7, cell=12)
say(len(feet), 'reeds', len(rushes), 'rushes')
# the same reeds' edge from further away: long pieces of it
edge = strew(NEAR - 4, 3.1, ((into > .3) & (into < 1.6)) * (1 - .8 * step(-8, 6, arid)), 13, 5., over=NEAR - 4)
back = strew(NEAR - 4, 6., (into > 5) * (1 - .8 * step(-8, 6, arid)), 14, 1.6, over=NEAR - 4)
far_ = np.concatenate([edge, back])
land.crowd('edge_in', np.column_stack([far_[:, 0], np.maximum(get(near, far_), -.4), far_[:, 1]]), [[], ['sprite']], [52, 9000], get(high, far_) * g.uniform(.88, 1.10, len(far_)), 0., paint='edge', cell=16, seed=15)
m_far = (w_far <= 0) & (a_far < -2)
in_far = ndimage.distance_transform_edt(m_far) * CELL_FAR
away = np.hypot(x, z)
outside = np.maximum(np.abs(x), np.abs(z)) > NEAR / 2 - 2
fe = strew(FAR - 60, np.where(in_far < 7, 6.5, 26.) * (1 + step(500, 1500, away)), np.where(outside & m_far, step(1900, 1500, away), 0) * np.where(in_far < 7, 1., .8), 16, 3., over=FAR - 60)
land.crowd('edge_far', np.column_stack([fe[:, 0], np.where(at(in_far, fe, FAR) < 7, -.4, at(far, fe, FAR) - 4.2), fe[:, 1]]), [['sprite']], [9000], g.uniform(4.9, 6.4, len(fe)), 0., paint='edge', cell=256, seed=17)
say(len(far_), 'pieces near', len(fe), 'far')
# the top of the reeds as one sheet, for whoever looks over them
fine = 4
crown = np.where(into > 1.2, np.maximum(high * .70 + .35 * noise(q, 5, 124, 2), near + .25), -3.)[::fine, ::fine]
v, t = few(crown, NEAR, np.full_like(crown, .8))
ok = (at(into, v[:, [0, 2]], NEAR) > 1.1)[t].all(1)
t = t[ok]
u, back_ = np.unique(t, return_inverse=True)
land.shape('crown', v[u], np.tile([0, 1., 0], (len(u), 1)), back_.reshape(-1, 3), 'crown')
say('crown', len(t))

# lilies on the still water, tufts on the islands, straw on the dry rim
k_ = Cards()
k_.add((0, .02, -.95), (.95, 0, 0), (0, 0, 1.9), sheet.box('pads'), face=(0, 1, 0), col=(1, 0, 0, 1))
cards('pads0', k_.got(), 'lily')
k_ = Cards()
k_.add((0, .02, -.95), (.95, 0, 0), (0, 0, 1.9), sheet.box('pads2'), face=(0, 1, 0), col=(1, 0, 0, 1))
for i in range(2):
    k_.add((.1, .0, .2), np.array([np.cos(i * 1.57), 0, np.sin(i * 1.57)]) * .13, (0, .24, 0), sheet.box('cup'), face=(0, 1, 0), col=(1, 0, 0, 1))
cards('pads1', k_.got(), 'lily')
calm = (wet > 1.0) & (into < -.8) & (isles < -1.4) & (dam < -1.4) & (bridge < .1)
pads = strew(NEAR - 30, 1.35, calm * step(9, 3.5, -into) * step(.12, .34, noise(q, 27, 131, 3)) * .9, 18, 1.3, over=NEAR - 30)
pads = np.concatenate([pads, strew(NEAR - 30, 1.35, calm * (np.min([np.hypot(q[..., 0] - a, q[..., 1] - b) - r for a, b, r in POOLS], 0) < -2) * .62, 19, 1., over=NEAR - 30)])
half_ = g.random(len(pads)) < .42
for i in range(2):
    m = half_ == bool(i)
    land.crowd('pads%d' % i, np.column_stack([pads[m, 0], np.full(m.sum(), .0), pads[m, 1]]), [['pads%d' % i], []], [75, 76], g.uniform(.75, 1.15, m.sum()), seed=20 + i, cell=16)


def tuft(name, pic, wide, tall):
    c = Cards()
    for i in range(2):
        a = np.pi * i / 2 + .4
        c.add((0, -.05, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), sheet.box(pic), face=(0, 1, 0), col=(.45, 0, 0, 1), top=(1, .6, 1, 1))
    cards(name, c.got(), 'grass')


tuft('sedge', 'sedge', .42, .62)
tuft('straw', 'straw', .42, .58)
on_isle = step(-.35, .3, isles) * step(1.6, .5, isles) + .30 * step(1, 2, isles) * step(.0, .25, patch)
hall_d = np.maximum(np.abs((q - HALL) @ SETS) - 16.5, np.abs((q - HALL) @ np.array([SETS[1], -SETS[0]])) - 5.6)
green = np.clip(on_isle * (hall_d > .6) + .55 * step(-1.5, -.7, dam) * step(.3, -.4, dam) * (arid < 6) * (bridge < .05) + .35 * step(-12, 0, arid) * step(14, 4, arid) * step(0, .3, noise(q, 11, 132, 2)), 0, 1)
gs = strew(NEAR - 20, .62, green * .8 * step(-.4, .1, noise(q, 5, 133, 2)), 21, 1.1, over=NEAR - 20)
land.crowd('sedge', np.column_stack([gs[:, 0], get(near, gs), gs[:, 1]]), [['sedge'], []], [46, 47], g.uniform(.6, 1.35, len(gs)), seed=22, cell=12)
st = strew(NEAR - 14, .9, step(3, 14, arid) * (d > 2.4) * np.where(q[..., 1] < 0, .42 + .58 * step(-.25, .15, noise(q, 17, 134, 3)), step(.0, .35, noise(q, 17, 134, 3)) * .55), 23, .8, over=NEAR - 14)
land.crowd('straw', np.column_stack([st[:, 0], get(near, st), st[:, 1]]), [['straw'], []], [66, 67], g.uniform(.7, 1.9, len(st)) ** 1.1, seed=24, cell=16)
say(len(pads), 'lilies', len(gs), len(st), 'tufts')

# ------------------------------------------------------------ trees: date palms where the ground is dry, tamarisks between sand and mud
pics, big, kinds = [], [], {}


def tree(name, one, wood, leaves):
    names = [[], []]
    for j in (0, 1):
        for w, c, tail in ((one[2 * j], None, 'w'), (None, one[2 * j + 1], 'l')):
            nm = '%s_%s%d' % (name, tail, j)
            if w is not None:
                v, n, uv, t = w
                land.shape(nm, v, n, t, wood, np.ones((len(v), 4)) * [.8, 0, 0, 1], uv, kind=True)
            else:
                v, n, uv, c_, t = c
                land.shape(nm, v, n, t, leaves, c_, uv, kind=True)
            names[j].append(nm)
    kinds[name] = names
    w, l_ = one[0], one[1]
    s_ = max(w[0][:, 1].max(), l_[0][:, 1].max(), 2 * np.abs(l_[0][:, [0, 2]]).max()) * 1.02
    pics.append(sprite([(w[0] / s_, w[1], w[3], np.full(len(w[0]), .1)), (l_[0] / s_, l_[1], l_[4], np.full(len(l_[0]), .95), l_[2])], .3, 128, sheet.a))
    big.append(s_)


for i, (seed, tall) in enumerate(((1, 8.6), (4, 11.), (9, 6.))):
    tree('palm%d' % i, dry.palm(seed, tall, sheet), 'palmwood', 'fronds')
for i, (seed, tall, wide) in enumerate(((3, 3.4, 3.8), (8, 2.5, 3.2))):
    w, c = plants.bough_tree(sheet, seed, tall, wide)
    from plants import fewer_cards
    tree('tama%d' % i, (w, c, w, fewer_cards(c, .5, 1.3)), 'bark', 'boughs')
while len(pics) < 8:
    pics.append(pics[len(pics) % 3])
land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0), True)
big = np.array(big)
PALMS = np.array([(-30, -8, 1), (-32.5, -4.5, 0), (-27.5, -11.5, 2), (28.5, 17, 0), (30.5, 12.5, 2), (-90, -19.5, 1), (-93, -15.5, 0), (-144, -37, 0), (-141, -40, 1), (-133, -38.5, 2), (61, -15.5, 0), (63.5, -12.2, 2)], float)
rows = []
for x0, z0, m_, r_ in ((44, 214, 6, 8), (6, 228, 5, 9), (70, 226, 7, 12), (-30, 236, 5, 10), (34, -214, 6, 9), (-14, -222, 7, 11), (-50, -236, 5, 10)):
    rows += [(x0 + g.normal(0, r_), z0 + g.normal(0, r_ * .6), g.integers(3)) for _ in range(m_)]
rows = np.array([r for r in rows if np.linalg.norm(WAY - r[:2], axis=1).min() > 6.5 and max(abs(r[0]), abs(r[1])) < 250])
rows = rows[[np.linalg.norm(rows[:i, :2] - rows[i, :2], axis=1).min() > 2.2 if i else True for i in range(len(rows))]]
trees = np.concatenate([PALMS, rows])
tk = trees[:, 2].astype(int)
ts = g.uniform(.85, 1.12, len(trees))
trees = trees[:, :2]
tam = strew(NEAR - 24, 7., step(0, 10, arid) * step(46, 26, arid) * (d > 6) * (q[..., 1] > 0) * step(-.1, .2, noise(q, 30, 135, 2)) * .7, 25, .8, over=NEAR - 24)
trees, tk, ts = np.concatenate([trees, tam]), np.concatenate([tk, g.integers(3, 5, len(tam))]), np.concatenate([ts, g.uniform(.75, 1.25, len(tam))])
tf = np.column_stack([trees[:, 0], get(near, trees) - .06, trees[:, 1]])
for i, nm in enumerate(('palm0', 'palm1', 'palm2', 'tama0', 'tama1')):
    m = tk == i
    land.crowd(nm, tf[m], kinds[nm], [34, 120], ts[m], seed=30 + i, cell=32)
gr = strew(FAR - 100, 11., np.where(outside & (a_far > 6), step(190, 60, a_far) * step(.02, .22, noise(p, 170, 136, 3)) * step(1900, 1500, away), 0) * .75, 26, 1.6, over=FAR - 100)
gr = np.concatenate([gr, strew(FAR - 100, 14., np.where(outside & m_far & (in_far > 8), step(.30, .42, noise(p, 230, 137, 3)) * step(1900, 1500, away), 0) * .7, 27, 1.2, over=FAR - 100)])
gr = gr[np.hypot(gr[:, 0] - np.interp(gr[:, 1], [-262, 300], [12, 34]), 0) > 26]       # none beside the road where it leaves
gy = at(far, gr, FAR)
gy = np.where(at(a_far, gr, FAR) < 0, gy - 2.6, gy - .3)
gk = g.integers(0, 3, len(gr))
allp = np.concatenate([tf, np.column_stack([gr[:, 0], gy, gr[:, 1]])])
allk, alls = np.concatenate([tk, gk]), np.concatenate([ts, g.uniform(.85, 1.2, len(gr))])
in_ = np.arange(len(allp)) < len(tf)
cells = np.stack([allk % 4, allk // 4], 1)
land.crowd('far_trees_in', allp[in_], [[], ['sprite']], [120, 9000], alls[in_] * big[allk[in_]], 0., sprite=cells[in_], paint='far_trees', cell=32)
land.crowd('far_trees', allp[~in_], [['sprite']], [9000], alls[~in_] * big[allk[~in_]], 0., sprite=cells[~in_], paint='far_trees', cell=256)
say(len(tf), 'trees', len(gr), 'far')

# ------------------------------------------------------------ the water: one flat sheet, all the rest is in its paint
a = np.linspace(-FAR / 2, FAR / 2, 17)
gx, gz = np.meshgrid(a, a)
v = np.stack([gx.ravel(), 0 * gx.ravel(), gz.ravel()], 1)
i = np.arange(gx.size).reshape(gx.shape)
t = np.concatenate([np.stack([i[:-1, :-1], i[1:, 1:], i[:-1, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, :-1], i[1:, 1:]], -1).reshape(-1, 3)])
land.shape('mere', v, np.tile([0, 1., 0], (len(v), 1)), t, 'mere')

# ------------------------------------------------------------ what people have built
top_near = near.copy()
top_near = np.where((into > .4) & (thick > .5), high * .86, top_near)
stamp(top_near, near, NEAR, trees, ts * big[tk] * .92, np.where(tk < 3, 4.6, 3.6) * ts)
walk = np.where(wet > 0, np.maximum(near, -.55), near)
world = houses.World(land, near, top_near, walk, WAY, ALONG, sheet)
world.isles, world.wet, world.dam = isles, wet, dam
world.piles = [(-21., 19.8, .62, 4), (-31.5, 5.2, .5, 3), (27., 3.5, 1.3, 3), (-58.5, 36.5, .2, 3), (-88., -10.5, 1.2, 3), (62., -9., 2.0, 3), (12.5, -12.5, 2.4, 3)]
world.yards = [(-3.5, 14.5, .9), (19.5, 6.5, -1.6), (-60.5, 25.2, 2.2)]
world.poles = [(5.5, -9.5, 2.5), (2.5, 7., -1.9), (-31.2, 10.2, 2.8), (-37.6, 18.6, 2.9), (-60, 26.8, 1.), (-56, -44, 1.2), (-80, -12, .4), (54.5, -7.8, 1.9), (25, 9, 2.8), (-133, -36, .4), (-114, 40, 1.)]
world.buffaloes = [(-46.5, 47., .4, 0), (-50., 44.2, -.5, 0), (-43.2, 42.5, 2.6, 0), (-52.5, 49.5, 1.2, 0), (33.5, 22., 2.0, 0), (36.5, 19., .9, 0), (-68., 45., .2, 0), (-71.5, 43., 1.4, 0), (-30.5, 67., 1.9, 0)]
BOATS = [(-40.6, 24.6, -.55 + np.pi, 2), (-39.4, 14.2, 2.7, 0), (-44.5, 17.0, 2.2, 1), (15.6, 33.5, .25, 0), (-55.5, 24., 2.5, 0), (-73., -10., .9, 1), (-46., -40., .5, 0), (-106., 38., 2.9, 0), (48., -7., 1.2, 0), (62., 26., 2.8, 1), (-126., -24., .3, 0), (112., 6., 1.9, 0), (-68., 118., .8, 0), (-60., 6., 2.75, 0), (16., 50.5, .3, 0)]
STAGES = [((-32.2, 15.0), SETS, 6.6, 2.4), ((13.3, 27.4), (.08, .99), 5., 1.7), ((-57., 25.6), (.55, -.83), 4., 1.5), ((52., -7.5), (-.7, .7), 3.6, 1.5)]
if '--bare' not in sys.argv:
    houses.build(world, HALL, SETS, HOMES, BRIDGES, TUNNEL, arid)
    houses.furnish(world, HALL, SETS, HOMES, BRIDGES, TUNNEL, arid, BOATS, STAGES)
say('houses')

# ------------------------------------------------------------ and write it all
top_far = np.where(m_far, far + .6, far)
stamp(top_far, far, FAR, gr, big[gk] * .8, np.full(len(gr), 6.))
reach = np.maximum(np.hypot(x, z) - 80, 60)
land.ground(far, near, .0085 * reach * np.where(w_far > 14, 30, 1), np.clip(.05 + .014 * np.maximum(np.minimum(d, np.abs(isles)) - 3, 0), .05, .8) * np.where((near < -.25) | (into > 1.5), 20, 1))
say('triangles', land.tris['near'], land.tris['far'])
land.pictures(np.maximum(far, 0), np.maximum(near, 0), lies_far, lies_near, np.maximum(top_far, 0), np.maximum(top_near, 0))      # the shade falls on the water, not on its ground
say('shade')
clouds.puffs(land.file('puffs.png'), low=1700, high=2350, cover=.44, long=2600, flat=.50, seed=90, dense=.006)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.96, .016, 9, .1), (.90, .010, 14, .1)], 27, 9.)
land.png_import('horizon.png')
mm = strew(NEAR - 40, 22., np.where((wet > 2.5) & (isles < -3), 1., 0.), 41, 1.6, over=NEAR - 40)
land.told['mist'] = [[round(float(a_), 1), round(float(b_), 1), round(float(g.uniform(34, 70)), 1), round(float(g.uniform(2.6, 5.2)), 1)] for a_, b_ in mm[:46]]
land.told['water'] = 0.
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(walk, WAY, NEAR), WAY[:, 1]]), 2).tolist()
for name, (a_, b_) in dict(hall=HALL, plaza=(16, 4), lake=(-60, 0)).items():
    land.told['spots'][name] = [a_, float(at(walk, np.array([[a_, b_]], float), NEAR)[0]), b_]
for c_, r_ in zip(land.crowds, land.rows):                      # how far each square reaches: by the true size of what stands there, or a hall is gone as soon as its middle lies behind one
    if c_['cell']:
        big_ = np.sqrt((r_[:, [0, 4, 8]] ** 2 + r_[:, [1, 5, 9]] ** 2 + r_[:, [2, 6, 10]] ** 2).max())
        ext = max([extent[n_] for l_ in c_['lods'] for n_ in l_ if n_ != 'sprite'] + [0])
        for one in c_['cells']:
            one[3] = round(one[3] + max(ext - 2, 0) * float(big_), 1)
land.save(walk)
say('done')

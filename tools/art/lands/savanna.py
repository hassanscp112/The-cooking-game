"""The savanna: a rolling plain of long straw-coloured grass, flat-topped thorn trees, old baobabs, heaps of round granite, and a waterhole in a dry stream.
Real places it was looked at from: the Serengeti's grass sea and its kopjes (granite heaps), and the baobabs and the dry river of Tarangire, both in Tanzania."""
import os
import time

import numpy as np
from PIL import Image
from scipy import ndimage

import clouds
import landkit as kit
import savanna_things as things
import tiles
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, rain, rim, slide, stamp, step, strew, table, thin_more, unit
from plants import Cards, Sheet

T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('savanna')
CC0 = '/mnt/project-files/cc0/'

# ------------------------------------------------------------ its stuffs. The look (game/lands/looks/savanna.gd) names them by number
STUFFS = {
    'straw': ('withered_grass', .95, .80, (1.10, .94, .66), None, .75),
    'redearth': ('red_dirt_mud_01', .72, 1.02, (1.03, .95, .86), None, .5),
    'dust': ('red_mud_stones', .60, 1.28, (1.10, .98, .84), None, .4),
    'green': ('grass_ground', .80, 1.12, (1.02, 1.02, .74), None, .6),
    'crackmud': ('mud_cracked_dry_riverbed_002', .62, .92, (1.0, .95, .86), None, .4),
    'granite': ('rock_boulder_dry', .85, .86, (1.08, .97, .88), None, .55),
    'lichen': ('rock_3', .50, .80, (1.0, .97, .94), None, .4),
    'baobab': ('bark_dark-smooth', .50, 1.75, (1.10, .96, .88), None, .3),
    'acacia': ('eucalyptus_bark', .55, 1.02, (1.02, .97, .92), None, .2),
    'clay': ('rock_face_03', .82, 1.05, (1.08, .92, .82), None, .4),
    'deadwood': ('wood_grey-raw', .55, .95, (1.05, .99, .90), None, .2),
    'sand': ('Ground079S', .62, .92, (1.03, .95, .84), None, .5),
    'litter': ('leaves_forest_ground', .45, .62, (1.05, .95, .78), None, .5),
}
note = repr(STUFFS) + open(tiles.__file__).read()                # only made again when a line above has changed
if not (os.path.exists('/tmp/savanna_tiles.txt') and os.path.exists(land.file('tiles.json')) and open('/tmp/savanna_tiles.txt').read() == note):
    say(tiles.pile([CC0 + 'scans-savanna', CC0 + 'scans-lands', CC0 + 'scans'], STUFFS, land.file('tiles.png'), {'bush': tiles.crowns(6, (.30, .27, .13), (.42, .37, .19), None, 210, (5, 13)) * 1.15}, '/tmp/savanna_tiles.jpg'))
    open('/tmp/savanna_tiles.txt', 'w').write(note)

# ------------------------------------------------------------ the plain. The sun goes down over -x and a little +z: that side stays open and low
p = table(FAR)
x, z = p[..., 0], p[..., 1]
away = np.hypot(x, z)
h = 13 + 9 * noise(p, 1100, 1, 3) + 4.2 * noise(p, 420, 2, 3) + 1.5 * noise(p, 150, 3, 3)
h += 16 * step(700, 1900, away) * (.55 + .9 * noise(p, 800, 4, 3))
EDGE = curve([(-2300, -1500), (-1500, -1640), (-900, -1480), (-420, -1690), (120, -1560), (600, -1730), (1040, -1420), (1330, -900), (1560, -420), (1500, 60), (1760, 420), (2300, 700)], 8.)
de, se, side = line_far(p, EDGE)
e = de * np.where(side < 0, 1., -1.)                          # over 0: behind the edge, up on the high land
if at(e, np.array([[0., 0.]]), FAR)[0] > 0:
    e = -e
ragged = 90 * noise(p, 420, 11, 4) + 46 * noise(p, 150, 12, 4, kind='crest')
e = e + ragged
high = 46 + 150 * step(-.22, .10, noise(p, 760, 13, 3)) + 40 * noise(p, 520, 14, 3)      # not one long wall: tables, and low saddles between them
wall = .40 * step(-330, 10, e) ** 1.7 + .60 * step(-14, 58, e)
bench = .07 * np.sin(np.clip(wall, 0, 1) * np.pi * 4)          # hard and soft layers
h = h + high * np.clip(wall - bench * step(.05, .2, wall) * step(1., .9, wall), 0, 1.05)
h = rain(h, CELL_FAR, 150000, np.where(wall > .02, 0., 1.), 3, carries=2.6, bites=.30, steps=60)
ISLES = [(-560, -360, 26, 120), (330, -560, 30, 130), (-900, 260, 22, 150), (640, 180, 24, 120), (-240, -900, 34, 170), (820, -480, 28, 150), (-1250, -520, 40, 230), (420, 760, 22, 130), (-420, 820, 26, 150)]
for i, (a, b, tall, wide) in enumerate(ISLES):                 # more granite heaps, further out
    r = np.hypot(x - a, (z - b) * 1.25) / wide * 2 + .5 * noise(p, 60, 30 + i, 3)
    h += tall * step(1.0, .12, r) * (.62 + .5 * noise(p, 30, 40 + i, 3, kind='lump') + .3 * noise(p, 70, 50 + i, 2))

STREAM = curve([(-1500, 420), (-900, 150), (-520, -60), (-300, -8), (-190, -34), (-128, -52), (-84, -46), (-52, -84), (-18, -142), (40, -196), (110, -262), (300, -380), (520, -760), (760, -1100)], 2.)
POOL = np.array([-84., -48.])
WAY = curve([(46, 262), (34, 214), (12, 170), (-2, 128), (4, 92), (14, 58), (8, 22), (-8, -16), (-12, -58), (0, -104), (8, -146), (-4, -196), (-22, -262)], 1.)
WAY2 = curve([(-22, -262), (-60, -420), (-40, -640), (-120, -900), (-60, -1200)], 4.)
KOPJE = np.array([88., -78.])
HERO = np.array([-25., 57.])                                  # the great baobab
ds, _, _ = line_far(p, STREAM)
gully = np.exp(-(ds / 26) ** 2)
h = h - 3.0 * gully * step(60, 20, h)
bowl = lambda q: np.linalg.norm((q - POOL) * [1, 1.25], axis=-1)
flat = np.exp(-(bowl(p) / 120) ** 4)
h = h * (1 - flat) + (3.0 + .012 * bowl(p) + .5 * noise(p, 60, 5, 2)) * flat
say('plain', h.min(), h.max())

# ------------------------------------------------------------ the ground one walks on
far = np.maximum(h, 1.2)
near = finer(far)
q = table(NEAR)
d, s, _ = line_far(q, WAY)
dr, sr, _ = line_far(q, STREAM)
rk = np.linalg.norm(q - KOPJE, axis=-1)
rh = np.linalg.norm(q - HERO, axis=-1)
near += .75 * noise(q, 34, 41, 3) + .30 * noise(q, 11, 42, 3) * step(2, 6, d) + .07 * noise(q, 2.6, 43, 3)
near += 4.2 * np.exp(-(rk / 30) ** 2)
near += .55 * np.exp(-(rh / 7) ** 2)
bank = step(6.5 + 2.2 * noise(q, 24, 44, 2), 3.0, dr) * step(26, 60, bowl(q))      # the dry stream: a flat bed of sand between low banks
soft = ndimage.gaussian_filter(near, 14)
near = near * (1 - bank) + (soft - 1.25 + .06 * noise(q, 3, 45, 2)) * bank
soft = ndimage.gaussian_filter(near, 9)
near = near + (soft - near) * step(7, 1.8, d)
near -= .20 * step(2.3, 1.0, d) - .09 * np.exp(-((d - 2.6) / .5) ** 2) + .085 * np.exp(-((d - .80) / .20) ** 2) - .03 * np.exp(-(d / .3) ** 2)
rp = bowl(q) * (1 + .18 * noise(q, 26, 46, 3) + .06 * noise(q, 8, 47, 2))
pan = np.interp(rp, [0, 10, 17, 21, 25, 34, 60], [-1.5, -1.1, -.35, .02, .28, 1.1, 2.6])
k = step(66, 34, rp)
near = near * (1 - k) + (pan + .035 * noise(q, 1.6, 48, 2) * (rp > 17)) * k
k = rim(NEAR, 40.)
near = near * k + finer(far) * (1 - k)
far, near = join_tables(far, near)
floor_ = lambda xz: np.where(np.abs(xz).max(1) < NEAR / 2 - 1, at(near, xz, NEAR), at(far, xz, FAR))
up = lambda s_, sink=0.: np.column_stack([s_[:, 0], floor_(np.asarray(s_, float)) - sink, s_[:, 1]])
say('near', near.min(), near.max())

# ------------------------------------------------------------ what lies where, and how high the grass stands
slope = lambda h_, c: np.hypot(*np.gradient(h_, c))
sl = slope(far, CELL_FAR)
lawn = noise(q, 58, 51, 3)                                     # where herds have kept it short
bare = step(.40, .62, noise(q, 27, 52, 4) + .25 * noise(q, 7, 53, 2))
way_ = step(2.35, 1.1, d + .55 * noise(q, 3.2, 54, 2))
under = np.exp(-(rh / 11) ** 4)
mud = step(31, 25, rp + 2.5 * noise(q, 6, 55, 2))
lush = step(52, 29, rp + 10 * noise(q, 18, 56, 3)) * (1 - mud) + .8 * step(15, 6, dr + 3 * noise(q, 12, 57, 2)) * (1 - bank)
crown = .95 * np.exp(-(d / .42) ** 2) * step(-.25, .15, noise(q, 7, 58, 2))      # grass between the two tracks of the wheels
lies_near = np.dstack([np.clip(np.maximum(way_ - crown, bare * .72) + .35 * under + .30 * np.exp(-(rk / 27) ** 6), 0, 1),
                       np.clip(lush * (.62 + .5 * noise(q, 9, 59, 3)), 0, 1),
                       mud * (.9 + .4 * noise(q, 4, 60, 2)),
                       np.clip(bank * 1.15 + .9 * step(16, 21, rp) * step(27, 23, rp) * (noise(q, 5, 61, 2) > .1), 0, 1)])
tallness = np.clip(.80 + .45 * noise(q, 44, 62, 3) + .20 * noise(q, 9, 63, 2) - .62 * step(.16, .46, lawn), .34, 1.)
free = step(1.9, 3.4, d + .5 * noise(q, 2.4, 64, 2)) * (1 - .92 * step(.25, .75, bare)) * step(27, 33, rp) * step(4.4, 7.5, dr) * (1 - .80 * under) * step(2.7, 4.2, rh)
tallness = tallness * free + 1.0 * step(30, 34, rp) * step(44, 36, rp) * free * .25
tallness = np.maximum(tallness, .66 * np.exp(-(d / .55) ** 2) * step(-.22, .10, noise(q, 7, 58, 2)))
red = np.clip(.42 + .75 * noise(q, 38, 65, 3), 0, 1)
grows = np.dstack([np.clip(tallness, 0, 1), red, np.clip(lush * 1.1, 0, 1)])
land.picture('near_grows.png', (grows * 255 + .5).astype(np.uint8))
wood_n = noise(p, 330, 71, 4) + .35 * noise(p, 90, 72, 3)
bush = step(.05, .5, wood_n) * step(1.2, .5, sl)
green_far = step(46, 16, ds + 12 * noise(p, 40, 73, 2))
heap = np.zeros_like(h)
for a, b, tall, wide in ISLES:
    heap = np.maximum(heap, step(1.05, .75, np.hypot(x - a, (z - b) * 1.25) / wide * 2 + .5 * noise(p, 60, 30, 3)))
stone = np.maximum(step(.75, 1.25, sl + .3 * noise(p, 60, 74, 3)) * step(40, 90, far), heap * step(.10, .34, sl))
lies_far = np.dstack([np.maximum(bush * .85, step(.10, .4, wall) * step(.98, .8, sl) * .9), step(.34, .52, noise(p, 160, 75, 4)) * .8, green_far * .85, stone])
tf = np.clip(.62 + .5 * noise(p, 160, 76, 3) + .3 * noise(p, 40, 77, 2), .15, 1) * step(.5, .2, stone) * step(.55, .30, sl)
m = (N - 1) // 8                                               # the middle 1024 m of the far table, for the grass outside the near one
cut = slice((N - 1) // 2 - m, (N - 1) // 2 + m + 1)
grows_far = np.dstack([tf, np.clip(.42 + .6 * noise(p, 120, 78, 3), 0, 1), green_far])[cut, cut]
land.picture('far_grows.png', (np.clip(grows_far, 0, 1) * 255 + .5).astype(np.uint8))
near.astype(np.float16).tofile(land.file('near_high.bin'))
far[cut, cut].astype(np.float16).tofile(land.file('far_high.bin'))
say('lies')

# ------------------------------------------------------------ small pictures
leaf = [(82, 92, 54), (70, 80, 48), (96, 102, 62), (58, 70, 42), (106, 106, 66)]
wood = (74, 60, 46)
sheet = Sheet(4, 3)
sheet.cell(0, 0, things.feathers(leaf, wood))
sheet.cell(1, 0, things.feathers(leaf, wood))
sheet.cell(2, 0, things.feathers(leaf, wood, lying=True, many=270))
sheet.cell(3, 0, things.feathers(leaf, wood, lying=True, many=270))
grey = (100, 82, 70)
heads = [(142, 104, 76), (122, 90, 66), (158, 122, 88)]
sheet.cell(0, 1, things.bare_twigs(grey, None, 6, .8))
sheet.cell(1, 1, things.bare_twigs(grey, [(84, 96, 52), (70, 82, 44), (98, 106, 60)]))
sheet.cell(2, 1, things.thorn_bush((104, 92, 78), [(112, 112, 78), (94, 96, 64), (128, 124, 88)]))
sheet.cell(3, 1, things.thorn_bush((84, 70, 54), [(92, 96, 50), (76, 82, 42), (110, 108, 60)], 400))
gold = [(172, 150, 104), (154, 132, 88), (190, 170, 124), (138, 116, 78), (164, 138, 94)]
sheet.cell(0, 2, things.straw([(186, 164, 116), (170, 148, 102), (200, 180, 134)], [(150, 104, 66)], 34, .56, .20, .40, 0, foot=.62))
sheet.cell(1, 2, things.straw([(116, 118, 62), (98, 104, 54), (134, 130, 74)], [(150, 140, 90)], 30, .62, .14, .35, .2))
sheet.cell(2, 2, things.reeds([(104, 110, 64), (88, 96, 54), (124, 120, 76), (138, 122, 84)]))
sheet.cell(3, 2, things.thorn_bush((120, 100, 78), None))
pic = sheet.done()
land.picture('plants.png', pic, True)
s_ = Sheet(4, 1, 128, 8)
s_.cell(0, 0, things.straw(gold, heads, 46, .96, .17, .13, .50, .8, foot=.50))
s_.cell(1, 0, things.straw(gold, heads, 52, .84, .20, .17, .30, .8, foot=.50))
s_.cell(2, 0, things.straw(gold, [(184, 160, 116)], 40, .98, .15, .11, .60, .5, foot=.50))
s_.cell(3, 0, things.straw(gold, heads, 56, .74, .21, .22, .20, foot=.50))
land.picture('straw_a.png', s_.done(), True)
land.picture('straw_b.png', np.concatenate([things.rows(gold, 64, 32, 21 + i, 150, (140, 108, 80)) for i in range(4)], 0))
land.picture('straw_c.png', np.concatenate([things.rows(gold, 128, 8, 31 + i, 300, None, .90) for i in range(4)], 0))
say('pictures')

# ------------------------------------------------------------ trees
pics_, sizes = [], []
box = lambda i, j: sheet.box(i, j)
col = lambda v, o=.8: np.column_stack([np.full(len(v), o), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1])


def far_picture(v, n, t, lv, ln, luv, lc, lt, turn=.5):
    big = max(lv[:, 1].max(), v[:, 1].max(), np.abs(np.concatenate([lv, v])[:, [0, 2]]).max() * 2)
    pics_.append(sprite([(v / big, n, t, np.full(len(v), .02)), (lv / big, ln, lt, lc[:, 0] * .9 + .1, luv)], turn, 128, pic))
    sizes.append(big)


# the last number: how far some pieces of the roof hang lower. Little, or from afar they make a bar across the trunk, and that is a cross
KINDS = [(501, 9.6, 15.5, .33, 4, 21, .22, .05), (502, 7.4, 11.0, .25, 3, 16, .30, .05), (503, 11.8, 14.0, .36, 4, 20, .34, .05), (504, 5.2, 7.4, .17, 3, 11, .22, .0)]
for i, (seed, tall, wide, trunk, limbs, pads, fork, tiers) in enumerate(KINDS):
    fine, main, spots = things.acacia(seed, tall, wide, [box(j, 0) for j in range(4)], trunk, limbs, pads, fork, tiers)
    for j, ((v, n, t, uv), (lv, ln, luv, lc, lt)) in enumerate(fine):
        c = col(v)
        c[:, 0] = .45 + .55 * step(tall * .95, tall * .5, v[:, 1])
        land.shape('acacia%d_%d' % (i, j), v, n, t, 'bark', c, uv, kind=True)
        land.shape('acacia%d_l%d' % (i, j), lv, ln, lt, 'leaves', lc, luv, kind=True)
    (v, n, t, uv), (lv, ln, luv, lc, lt) = fine[0]
    far_picture(v, n, t, lv, ln, luv, lc, lt)
say('acacias', {k_: v_ for k_, v_ in land.tris.items() if k_.startswith('acacia')})
BAO = [(601, 16.5, 6.0, 8, .10, .15), (602, 12.5, 4.2, 6, .04, .12)]
for i, (seed, tall, thick, arms, leafy, cell) in enumerate(BAO):
    b = things.baobab(seed, tall, thick, [box(0, 1), box(1, 1)], arms, leafy, cell)
    body = (b['v'], b['n'], b['c'], b['t'])
    for j, (off, fine) in enumerate(((.035, 0), (.10, 1), (.20, 1))):
        t2, v2, n2, c2 = thin_more(*body, off)
        v2, n2, c2, t2 = things.joined((v2, n2, c2, t2), b['boughs'][fine])
        land.shape('baobab%d_%d' % (i, j), v2, n2, t2, 'baobab', c2, kind=True)
    lv, ln, luv, lc, lt = b['leaves']
    land.shape('baobab%d_l' % i, lv, ln, lt, 'twigs', lc, luv, kind=True)
    t2, v2, n2, c2 = thin_more(*body, .05)
    v2, n2, c2, t2 = things.joined((v2, n2, c2, t2), b['boughs'][0])
    far_picture(v2, n2, t2, lv, ln, luv, lc, lt, .2)
    say('baobab', i, 'wide', b['wide'])
say('baobabs', {k_: v_ for k_, v_ in land.tris.items() if k_.startswith('baobab')})
pics_ += [clump([pics_[0], pics_[2], pics_[1]], 1, 5, .62), clump([pics_[1], pics_[3]], 2, 8, .42)]
sizes += [26., 24.]
land.picture('trees.png', np.concatenate([np.concatenate(pics_[:4], 1), np.concatenate(pics_[4:8], 1)], 0), True)
sizes = np.array(sizes)

g = np.random.default_rng(17)
hero = np.array([(27, 12, 0), (-46, 4, 2), (-122, -78, 0), (-116, -10, 1), (-150, 26, 2), (-205, 60, 0), (-176, -60, 1), (30, -118, 0), (-30, -92, 1), (56, 92, 1), (100, 34, 0), (138, 96, 2), (-60, 128, 0), (-108, 92, 1), (-4, 196, 2), (78, 168, 0),
                 (62, -150, 3), (-70, -150, 2), (-16, -210, 0), (52, -222, 1), (150, -30, 1), (176, -140, 0), (-228, -150, 2), (-190, 150, 0), (190, 170, 1), (-98, -96, 3), (-66, -14, 3), (46, 30, 3)], float)
open_ = step(6, 14, d) * step(34, 46, rp) * step(8, 12, dr) * step(24, 34, rk) * step(16, 26, rh)
some = strew(NEAR - 16, 17., np.clip(.10 + .55 * step(.05, .45, noise(q, 95, 81, 3)), 0, 1) * open_, 12, 1.1, over=NEAR - 16)
some = some[np.linalg.norm(some[:, None] - hero[None, :, :2], axis=-1).min(1) > 17]
some = some[np.linalg.norm(some - [-210, -72], axis=1) > 45]   # seen from the waterhole the roof of one stood before the trunk of the other
some = some[~((np.abs(some[:, 0] + 90) < 80) & (some[:, 1] > 0) & (some[:, 1] < 120) & (g.random(len(some)) < .75))]        # room for the last light, and for a camp by the way
places = np.concatenate([hero[:, :2], some])
kind = np.concatenate([hero[:, 2].astype(int), g.choice(4, len(some), p=[.24, .30, .16, .30])])
size = g.uniform(.84, 1.14, len(places))
size[:len(hero)] = g.uniform(.96, 1.08, len(hero))
yaw = g.random(len(places)) * 6.28
feet = up(places, .1)
for i in range(4):
    j = kind == i
    land.crowd('acacia%d' % i, feet[j], [['acacia%d_0' % i, 'acacia%d_l0' % i], ['acacia%d_1' % i, 'acacia%d_l1' % i]], [34, 105], size[j], yaw[j], seed=i, cell=32)
bao = np.array([(HERO[0], HERO[1], 0, 1.), (-150, -112, 1, 1.0), (128, -8, 1, 1.1), (42, -174, 1, .95), (-212, 6, 0, .82), (196, 60, 0, .9)])
for i in range(2):
    j = bao[:, 2] == i
    land.crowd('baobab%d' % i, up(bao[j, :2], .25), [['baobab%d_0' % i, 'baobab%d_l' % i], ['baobab%d_1' % i, 'baobab%d_l' % i], ['baobab%d_2' % i, 'baobab%d_l' % i]], [18, 50, 120], bao[j, 3], np.array([.4, 2.1, 4.0, 1.2, 3.1, 5.0])[j], seed=9 + i, cell=32)

gapf = 15 + 24 * step(.4, -.2, wood_n) + 12 * step(700, 1500, away)
edge = np.maximum(np.abs(x), np.abs(z)) > NEAR / 2
chance = np.clip(.16 + .8 * bush + 1.2 * green_far * step(800, 300, 0 * x), 0, 1) * step(1.0, .55, sl) * (1 - step(.4, .7, stone))
fp = strew(FAR - 60, gapf, np.where(edge & (e < 40), chance * step(1950, 1500, away), 0), 13, 1.5, over=FAR - 60)
along = STREAM[(np.abs(STREAM).max(1) > NEAR / 2 + 6) & (np.abs(STREAM).max(1) < 1600)][::9]
fp = np.concatenate([fp, along + g.normal(0, 9, along.shape), np.concatenate([along, along]) + g.normal(0, 16, (len(along) * 2, 2))])
fp = fp[np.abs(fp).max(1) > NEAR / 2 + 2]
fk = g.choice(8, len(fp), p=[.24, .18, .14, .16, .045, .055, .09, .09])
fk[-len(along) * 3:] = g.choice([0, 2, 6], len(along) * 3)
fs = g.uniform(.78, 1.2, len(fp))
ff = up(fp, .3)
say(len(places), 'trees near', len(fp), 'far')
allp = np.concatenate([feet, up(bao[:, :2], .25), ff])
alls = np.concatenate([size * sizes[kind], bao[:, 3] * sizes[4 + bao[:, 2].astype(int)], fs * sizes[fk]])
allk = np.concatenate([kind, 4 + bao[:, 2].astype(int), fk])
n1, n2 = len(feet), len(feet) + len(bao)
cells_ = np.stack([allk % 4, allk // 4], 1)
land.crowd('far_trees_in', allp[:n1], [[], ['sprite']], [105, 9000], alls[:n1], 0., sprite=cells_[:n1], paint='far_trees', cell=32)
land.crowd('far_baobabs_in', allp[n1:n2], [[], ['sprite']], [120, 9000], alls[n1:n2], 0., sprite=cells_[n1:n2], paint='far_baobabs', cell=32)
bao_ = (allk[n2:] == 4) | (allk[n2:] == 5)
land.crowd('far_trees', allp[n2:][~bao_], [['sprite']], [9000], alls[n2:][~bao_], 0., sprite=cells_[n2:][~bao_], paint='far_trees', cell=256)
land.crowd('far_baobabs', allp[n2:][bao_], [['sprite']], [9000], alls[n2:][bao_], 0., sprite=cells_[n2:][bao_], paint='far_baobabs', cell=512)

# ------------------------------------------------------------ the granite heap
ky = float(floor_(KOPJE[None])[0])
BLOCKS = [((0, -1.5, 0), (17, 7.0, 11.5), 20, 0), ((-9, 0, 6), (11, 5.2, 8), -35, 4), ((11, -.5, -5), (12, 6.0, 8.5), 55, -5), ((13, -1, 8), (8, 4.6, 6.5), 10, 6),
          ((-2, 7.4, -1.5), (8.6, 4.6, 6.6), 12, -7), ((6.5, 7.0, 2.6), (5.8, 3.6, 5.0), 60, 8), ((-9.2, 5.2, 1.5), (5.2, 3.2, 4.4), -20, 12), ((1.2, 12.2, -1.8), (5.6, 2.9, 4.4), -25, 9),
          ((-17, .4, -2), (5.4, 3.6, 4.6), 30, 10), ((20, .3, 1), (5, 3.4, 4.4), -40, -8), ((2, .2, 13.4), (4.6, 3.0, 3.6), 70, 6), ((-11, .2, 14.5), (3.4, 2.4, 3.0), 15, -10), ((9, .3, 16.4), (3.0, 2.1, 2.6), 50, 8),
          ((-21, -.2, 7), (3.2, 2.0, 2.8), 80, 5), ((23, -.2, 11), (2.7, 1.8, 2.3), 20, -6), ((4, .4, -13), (6, 3.4, 4.2), -15, 4)]
v, n, c, t, f = things.kopje(700, BLOCKS, 60, 18.5)
say('kopje', len(t))
lods = []
for off in (.05, .16, .50):
    t2, v2, n2, c2 = thin_more(v, n, c, t, off)
    lods.append([(v2 + [KOPJE[0], ky, KOPJE[1]], n2, t2, 'granite', c2)])
c = lods[0][0][4]
land.lone('kopje', (KOPJE[0], ky + 6, KOPJE[1]), lods, [40, 110, 9000])
say({k_: v_ for k_, v_ in land.tris.items() if k_.startswith('kopje')})
for i in range(3):                                             # loose blocks of the same stone
    r = np.array([[1.25, .80, 1.0], [1.0, .95, .85], [1.5, .62, 1.05]][i])
    f_ = lambda p_, i=i, r=r: ((np.abs(p_ / r) ** 2.6).sum(-1) ** (1 / 2.6) - 1) * .7 + .16 * noise(p_, 1.1, 90 + i, 3) + .03 * noise(p_, .3, 95 + i, 2)
    v, n, t = kit.carve(f_, (-2, -1.2, -2), (2, 1.4, 2), .075, .018)
    n_ = kit.nooks(f_, v, n, .7, 4)
    c = np.stack([.4 + .6 * n_, .8 * step(.1, .4, noise(v * [1, .2, 1], .5, 97 + i, 2)) * step(.8, .2, n[:, 1]), 0 * n_, 0 * n_ + 1], 1)
    for j, off in enumerate((.02, .10)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('stone%d_%d' % (i, j), v2, n2, t2, 'boulder', c2, kind=True)
st = strew(NEAR - 20, 3.4, np.clip(.60 * np.exp(-((rk - 26) / 7) ** 2) + .035 * step(4, 9, d) * step(.2, .4, noise(q, 40, 83, 2)) + .16 * step(9, 6, dr) * step(2, 4, dr), 0, 1) * step(23, 26, rk) * step(23, 27, rp) * step(8, 10, rh), 14, .9, over=NEAR - 20)
sk = g.choice(3, len(st))
near_k = np.exp(-((np.linalg.norm(st - KOPJE, axis=1) - 22) / 9) ** 2)
ss = g.uniform(.22, .62, len(st)) + near_k * g.random(len(st)) ** 2 * 1.5
for i in range(3):
    j = sk == i
    land.crowd('stone%d' % i, up(st[j], .06), [['stone%d_0' % i], ['stone%d_1' % i]], [18, 130], ss[j], seed=20 + i, cell=32)

# ------------------------------------------------------------ clay hills, a fallen tree, bushes, small things on the ground
hills = np.array([(38, 52, 0, 1.0), (-66, 82, 1, .9), (62, 6, 1, 1.15), (-40, -128, 0, 1.1), (128, 128, 0, 1.0), (-140, 62, 1, 1.1), (-6, -60 + 26, 1, .75), (-176, -118, 0, 1.)])
hills = hills[np.abs(line_far(hills[:, :2], WAY)[0]) > 5]
for i, (seed, tall, wide) in enumerate(((801, 2.5, 2.9), (802, 1.8, 2.5))):
    v, n, c, t = things.mound(seed, tall, wide)
    for j, off in enumerate((.022, .10)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        land.shape('hill%d_%d' % (i, j), v2, n2, t2, 'clay', c2, kind=True)
    j = hills[:, 2] == i
    land.crowd('hill%d' % i, up(hills[j, :2], .15), [['hill%d_0' % i], ['hill%d_1' % i]], [20, 190], hills[j, 3], seed=70 + i, cell=32)
v, n, c, t = things.fallen(811)
for j, off in enumerate((.015, .07)):
    t2, v2, n2, c2 = thin_more(v, n, c, t, off)
    land.shape('fallen_%d' % j, v2, n2, t2, 'deadwood', c2, kind=True)
logs = np.array([(-60., -27.), (-37., 40.)])
land.crowd('fallen', up(logs, .06), [['fallen_0'], ['fallen_1']], [22, 170], [1., .74], [.5, 2.3], seed=75, cell=32)


def bush_(name, cell, wide, tall, cards=3, low=.5):
    k_ = Cards()
    for i in range(cards):
        a = np.pi * i / cards + .3
        k_.add((0, -.05, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), box(*cell), face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
    v, n, uv, c, t = k_.got()
    land.shape(name, v, n, t, 'bushes', c, uv, kind=True)


bush_('thorn', (2, 1), 1.35, 1.9)
bush_('shrub', (3, 1), 1.55, 2.0)
bush_('dead', (3, 2), 1.0, 1.4, 2)
clear = step(3.2, 5.5, d) * step(29, 34, rp) * step(8, 11, rh) * step(24, 27, rk)
for i, (name, much, seed) in enumerate((('thorn', .30 * step(.02, .4, noise(q, 48, 91, 3)), 41), ('shrub', .22 * step(.05, .4, noise(q, 52, 92, 3)) + .5 * step(16, 9, dr) + .35 * np.exp(-((rk - 27) / 4) ** 2), 42), ('dead', .10, 43))):
    b_ = strew(NEAR - 20, 5.2, np.clip(much, 0, 1) * clear * step(5, 7, dr), seed, .8, over=NEAR - 20)
    land.crowd(name, up(b_), [[name]], [120], g.uniform(.55, 1.25, len(b_)), seed=44 + i, cell=32)
for name, cell, wide, tall in (('short', (0, 2), .42, .62), ('greens', (1, 2), .46, .62), ('reeds', (2, 2), 2.3, 1.75)):
    k_ = Cards()
    for i in range(2):
        a = np.pi * i / 2 + .4
        k_.add((0, -.04, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), box(*cell), face=(0, 1, 0), col=(.42, 0, 0, 1), top=(1, 1, 1, 1))
    v, n, uv, c, t = k_.got()
    land.shape(name, v, n, t, 'reeds' if name == 'reeds' else 'low', c, uv, kind=True)
sh = strew(NEAR - 20, 1.05, np.clip(step(1.5, 2.4, d) * step(5, 3, d) * .5 + step(.3, .7, bare) * .16 * step(34, 12, d) + .28 * under, 0, 1) * step(3.4, 4.4, rh) * step(29, 32, rp), 51, .8, over=NEAR - 20)
land.crowd('short', up(sh), [['short']], [38], g.uniform(.5, 1.1, len(sh)), seed=52, cell=16)
gr = strew(NEAR - 20, 1.15, np.clip(step(27, 30, rp) * step(50, 34, rp) * .8, 0, 1), 53, .8, over=NEAR - 20)
land.crowd('greens', up(gr), [['greens']], [60], g.uniform(.6, 1.2, len(gr)), seed=54, cell=16)
th = np.arctan2(q[..., 1] - POOL[1], q[..., 0] - POOL[0])
rd = strew(NEAR - 20, 1.15, step(19, 20.5, rp) * step(25, 23, rp) * step(.30, .6, np.maximum(np.cos(th - 1.75) ** 5, .9 * np.cos(th + 2.35) ** 9) + .4 * noise(q, 9, 93, 2))      # two stands, so that one sees the water between them
                 , 55, .9, over=NEAR - 20)
land.crowd('reeds', up(rd), [['reeds']], [90], g.uniform(.6, 1.15, len(rd)), seed=56, cell=16)
say('things', len(st), len(sh), len(gr), len(rd))

# ------------------------------------------------------------ the water
a = np.arange(-30, 30.1, 2.)
gx, gz = np.meshgrid(a + POOL[0], a * .82 + POOL[1])
v = np.stack([gx.ravel(), np.zeros(gx.size), gz.ravel()], 1)
i = np.arange(gx.size).reshape(gx.shape)
t = np.concatenate([np.stack([i[:-1, :-1], i[:-1, 1:], i[1:, 1:]], -1).reshape(-1, 3), np.stack([i[:-1, :-1], i[1:, 1:], i[1:, :-1]], -1).reshape(-1, 3)])
deep = np.clip(-at(near, v[:, [0, 2]], NEAR) / 1.3, 0, 1)
low = at(ndimage.minimum_filter(near, 9), v[:, [0, 2]], NEAR) < .05
t = t[low[t].any(1)]
if np.cross(v[t[0, 1]] - v[t[0, 0]], v[t[0, 2]] - v[t[0, 0]])[1] < 0:
    t = t[:, ::-1]
land.shape('pool', v, np.tile([0, 1., 0], (len(v), 1)), t, 'water', np.stack([deep, 0 * deep, 0 * deep, 0 * deep + 1], 1))

# ------------------------------------------------------------ and write it all
top_near = near.copy()
for i_, (tall, wide) in enumerate([(k_[1], k_[2]) for k_ in KINDS]):
    j = kind == i_
    stamp(top_near, near, NEAR, places[j], size[j] * tall * .97, size[j] * wide * .92)
stamp(top_near, near, NEAR, bao[:, :2], bao[:, 3] * np.where(bao[:, 2] == 0, 11., 8.), bao[:, 3] * np.where(bao[:, 2] == 0, 7.5, 5.))
stamp(top_near, near, NEAR, hills[:, :2], hills[:, 3] * 2., hills[:, 3] * 2.4)
yy = np.linspace(-1, 17.5, 38)                                 # the heap as heights: from above, the highest place that is still stone
i0 = np.abs(q - KOPJE).max(-1) < 30
q3 = q[i0]
topk = np.full(len(q3), -9.)
for y_ in yy:
    ins = f(np.column_stack([q3[:, 0] - KOPJE[0], np.full(len(q3), y_), q3[:, 1] - KOPJE[1]])) < 0
    topk[ins] = y_
top_near[i0] = np.maximum(top_near[i0], topk + ky)
top_far = far.copy()
stamp(top_far, far, FAR, fp, fs * sizes[fk] * .5, fs * sizes[fk] * .8)
reach = np.maximum(away - 60, 40)
near_tol = np.clip(.022 + .0036 * np.maximum(d - 3, 0), .022, .20)      # the grass asks the table itself how high it is, so the ground may not lie far off
near_tol = np.where(rp < 36, np.minimum(near_tol, .05), near_tol)
near_tol = np.where((rp > 12) & (rp < 27), .010, near_tol)            # the shore: a coarse one ends the water in straight lines
land.ground(far, near, .0068 * reach * np.where(z > 500, 1.6, 1) * np.where(e > 120, 4, 1), near_tol, pieces=(6, 4))
say('triangles', land.tris['near'], land.tris['far'])
land.pictures(far, near, lies_far, lies_near, top_far, top_near)
say('shade')
clouds.puffs(land.file('puffs.png'), low=1400, high=2000, cover=.52, long=2200, flat=1., seed=23, dense=.012)
pic = np.array(Image.open(land.file('puffs.png')))             # one of them had a hole in its middle and looked down like an eye
who, _ = ndimage.label(pic[..., 3] > 0)
if who[370, 1262]:
    pic[who == who[370, 1262]] = 0
    Image.fromarray(pic).save(land.file('puffs.png'))
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.94, .042, 4, .35), (.80, .030, 6, .35)], 25, 9.)
land.png_import('horizon.png')
land.told['water'] = 0.
land.told['blocks'] = [[float(b[0][0] + KOPJE[0]), float(b[0][1] + ky), float(b[0][2] + KOPJE[1])] for b in BLOCKS]
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
for name, (a_, b_) in dict(way=(8, 104), camp=(-12, 60), baobab=HERO, pool=POOL, kopje=KOPJE).items():
    land.told['spots'][name] = [float(a_), float(at(near, np.array([[a_, b_]], float), NEAR)[0]), float(b_)]
land.save(near)
say('done')

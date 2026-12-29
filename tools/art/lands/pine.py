"""The pine forest of the north, without its snow: needle floor, bare granite the ice has rounded, spruces and pines, and still dark lakes between them.
Real places it was looked at from, all in Finland: the granite wall of Olhava in Repovesi, that comes straight out of its lake, the boulder Kummakivi that
balances on a rock, the lakes and islands seen from Koli, and dry pine woods with silver dead trees."""
import hashlib
import inspect
import os
import time

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

import clouds
import landkit as kit
import pine_things as things
import tiles
from landbuild import Land, clump, sprite
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, join_tables, line_far, noise, rim, smax, stamp, step, strew, table, unit
from plants import Cards, Sheet, fewer_cards, flowers, grass_tuft

CC0 = '/mnt/project-files/cc0/'
SCANS = CC0 + 'scans'
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
land = Land('pine')

# ------------------------------------------------------------ its own stuffs
STUFFS = {
    'needles': ('Ground077', .56, .60, (1.02, .92, .80), None, .6),
    'moss': ('moss_ground', .48, .66, (.95, 1.0, .66), None, .7),
    'lichen': ('moss_ground', .16, .96, (.99, 1.02, .93), None, .8),
    'granite': ('rock_boulder_dry', .38, .84, (1.02, .98, .97), None, .3),
    'wet': ('Rock050', .5, .62, (.96, 1., 1.04), None, .3),
    'mossrock': ('mossy_rock', .55, .78, (.96, 1.02, .86), None, .3),
    'path': ('roots', .5, .66, (1.04, .96, .88), None, .5),
    'bark': ('pine_bark', .42, .80, (1.04, .98, .93), None, .3),
    'orange': ('bark_pale-peeling', .42, .60, (1.28, .84, .54), None, .5),
    'sprucebark': ('bark_fir', .35, .72, (1.02, 1., .96), None, .3),
    'silver': ('bark_dead-trunk', .16, .98, (1.0, 1., 1.02), None, .3),
    'peat': ('ground_forest-floor-dark', .6, 1.05, (1.0, .96, .9), None, .5),
    'bed': ('gray_rocks', .5, .66, (1.14, .90, .62), None, .3),
}


def birch_bark():
    """white with dark marks that all lie across the trunk, each on its own"""
    c = tiles.tile([CC0 + 'scans-lands', SCANS], ('bark_pale-peeling', .10, .92, (1.03, 1., .95), None, .6))
    im = Image.fromarray((c * 255).astype(np.uint8))
    d = ImageDraw.Draw(im)
    g = np.random.default_rng(4)
    for i in range(46):
        x, y, w, h = g.uniform(6, 250), (i + g.random() * .5) * 256 / 46, g.uniform(3, 17), g.uniform(.6, 2.6)
        d.ellipse([x - w, y - h, x + w, y + h], fill=(44, 38, 36))
    return np.asarray(im, float) / 255


TAIGA = (6, (.075, .105, .080), (.150, .185, .115), None, 700, (7, 15))


def once(name, told, make):
    """keeps what takes long and has not changed. make() gives one table"""
    f = '/tmp/pine_%s_%s.npy' % (name, hashlib.md5(repr(told).encode()).hexdigest()[:12])
    if not os.path.exists(f):
        np.save(f, make())
    return np.load(f)


def stuffs():
    print(tiles.pile([CC0 + 'scans-lands', SCANS], STUFFS, land.file('tiles.png'), {'birch': birch_bark(), 'taiga': tiles.crowns(*TAIGA)}, '/tmp/pine_tiles.jpg'))
    return np.zeros(1)


if not os.path.exists(land.file('tiles.png')):
    stuffs()
once('stuffs', (STUFFS, TAIGA, inspect.getsource(birch_bark)), stuffs)

# ------------------------------------------------------------ the lake, and the land round it
LAKE = np.array([(-760, -40), (-620, 40), (-470, 10), (-380, 56), (-290, 10), (-210, -18), (-160, 4), (-118, -8), (-84, -36), (-52, -18), (-26, -33), (0, -44), (22, -38), (40, -20), (72, -14), (108, -26), (140, -34), (168, -50),
                 (176, -68), (152, -101), (128, -133), (104, -166), (92, -184), (98, -208), (130, -226), (180, -232), (240, -262), (300, -330), (330, -440), (280, -560), (160, -600), (40, -560), (-60, -610), (-200, -600),
                 (-320, -660), (-470, -600), (-560, -480), (-700, -420), (-860, -300), (-860, -140), (-760, -40)], float)
ISLES = [(-44, -132, 19, 10, 3.6, .5), (-104, -208, 36, 17, 6.5, .2), (16, -300, 27, 14, 5.5, -.3), (-196, -150, 23, 12, 4.5, .4), (-262, -330, 62, 30, 11, .3), (62, -404, 40, 20, 8, 0.), (-440, -250, 52, 30, 10, .2), (-17, -90, 5.5, 3.2, 1.15, .4), (-560, -120, 40, 22, 8, .6), (44, -196, 9, 5, 1.6, -.4)]
CLIFF = things.Wall((176, -68), (92, -184))
shore_line = curve(LAKE, 5.)


def lake_deep(p, wide):
    """metres from the shore: over 0 on the lake, under 0 on land"""
    n = p.shape[0]
    im = Image.new('L', (n, n))
    ImageDraw.Draw(im).polygon([tuple((q / wide + .5) * (n - 1)) for q in shore_line], fill=255)
    d, _, _ = line_far(p, shore_line)
    s, o = CLIFF.so(p)
    by_cliff = step(26, 8, np.abs(o)) * step(-24, 0, s) * step(CLIFF.long + 24, CLIFF.long, s)
    return np.where(np.asarray(im) > 0, d, -d) + (4.2 * noise(p, 34, 5, 3) + 1.3 * noise(p, 8, 6, 2)) * (1 - by_cliff)


def shape(p, wide):
    """the height of the land: long low hills the ice has drawn out in one direction, and water wherever they go under 0"""
    x, z = p[..., 0], p[..., 1]
    r = np.hypot(x, z)
    a = np.stack([(x * .80 + z * .60) / 2.3, -x * .60 + z * .80], -1)
    d = lake_deep(p, wide)
    land_ = np.maximum(-d, 0)
    hills = -1 + 100 * noise(a, 520, 3, 4, .46) + 42 * noise(a, 190, 4, 3)
    hills += (22 + 110 * noise(a, 640, 7, 3)) * step(640, 1500, -z) + 16 * step(900, 1900, r)
    calm = 7.5 + 13 * noise(p, 170, 8, 3)
    hills = hills + (calm - hills) * step(420, 250, r)
    hills = np.where(hills > 0, hills, hills * .4)
    first = .95 * (land_ / 8) ** .80
    h = first + (hills - first) * step(8, 150, land_)
    s, o = CLIFF.so(p)
    hill = CLIFF.top(s) * step(-150, -22, o) ** 1.15 * step(-120, 6, s) * step(CLIFF.long + 56, CLIFF.long - 12, s)
    along = (s > -6) & (s < CLIFF.long + 6)
    rim_ = CLIFF.back(s) - 2.5 * step(18, 6, s) - 2.5 * step(CLIFF.long - 18, CLIFF.long - 6, s)
    here = step(-16, -3, s) * step(CLIFF.long + 16, CLIFF.long + 3, s) * (o < 6)
    hill = hill - 1.6 * here * step(-21.5, -17.5, o)               # up there the rock itself is what one stands on
    hill = hill * (here + (1 - here) * step(0, 26, land_) * step(34, -8, o))
    h = np.where((o < rim_) | ~along, np.maximum(h, hill - .35), h)
    h = np.where((d > 0) & ((o > rim_) | ~along), -np.minimum(.17 * d + .012 * d * d, 5.5), h)
    h = np.where(along & (o > rim_) & (o < 14), np.minimum(h, -2.6 * step(14, 7, o) * step(-6, 8, s) * step(CLIFF.long + 6, CLIFF.long - 8, s)), h)
    for cx, cz, rx, rz, tall, turn in ISLES:
        u, w = (x - cx) * np.cos(turn) + (z - cz) * np.sin(turn), -(x - cx) * np.sin(turn) + (z - cz) * np.cos(turn)
        q = np.sqrt((u / rx) ** 2 + (w / rz) ** 2) + .22 * noise(p, rx * .7, int(rx * 10 + 50), 3)
        h = np.where(q < 2.4, np.maximum(h, tall * (1 - np.maximum(q, 0) ** 1.7)), h)
    return h, d


def strew_in(wide, edge, gap, how_many, seed, tries=1.):
    """strew reads its table over the whole width it is given, so the table goes in whole and only the places near its edge are left out"""
    at_ = np.abs(np.linspace(-wide / 2, wide / 2, N)) < (wide - edge) / 2
    return strew(wide, gap, how_many * (at_[:, None] & at_[None, :]), seed, tries)


p = table(FAR)
x, z = p[..., 0], p[..., 1]
far, deep_far = shape(p, FAR)
q = table(NEAR)
near, deep = shape(q, NEAR)
near_cliff = CLIFF.so(q)
say('land', far.max(), 'water', round(float((far < 0).mean()), 2))

WAY = curve([(-62, 262), (-50, 224), (-24, 188), (-6, 152), (-17, 120), (-13, 90), (0, 62), (-6, 34), (0, 8), (4, -12), (3, -26)], 1.)
UPWAY = curve([(2, -4), (28, 2), (62, 6), (100, 0), (142, -2), (184, -18), (212, -52), (214, -94), (196, -128), (170, -132), (150, -122)], 1.)
BOULDER = np.array([-27., 60.])
SHELF = np.array([4., -14.])
d, s_way, side = line_far(q, WAY)
du, _, _ = line_far(q, UPWAY)
land_near = step(.0, 3., -deep) * ~((near_cliff[1] > -4) & (near_cliff[1] < 22) & (np.abs(near_cliff[0] - 70) < 85))

# rounded backs of granite that come out of the forest floor
shore_band = step(24, 9, -deep) * step(-40, -10, q[..., 0]) * step(62, 30, q[..., 0]) + step(9, 3, -deep) * step(-.15, .2, noise(q, 50, 9, 2))
plateau = step(-52, -30, near_cliff[1]) * step(-20, 5, near_cliff[0]) * step(CLIFF.long + 25, CLIFF.long, near_cliff[0]) * (near_cliff[1] < 2)
bare = noise(np.stack([(q[..., 0] * .8 + q[..., 1] * .6) / 1.9, -q[..., 0] * .6 + q[..., 1] * .8], -1), 27, 10, 4, .45)
rock = np.clip(np.maximum(np.maximum(step(.14, .30, bare), shore_band * step(-.42, -.1, bare)), plateau * step(-.30, .05, bare)), 0, 1)
rock = np.maximum(rock, step(8.5, 6.0, np.linalg.norm((q - BOULDER) * [1, 1.12], axis=-1) + 4.5 * noise(q, 6, 17, 3)))
rock *= 1 - .85 * step(3.2, 1.6, d) * step(-2, 16, q[..., 1])
steps_ = noise(np.stack([(q[..., 0] * .8 + q[..., 1] * .6) / 2.4, -q[..., 0] * .6 + q[..., 1] * .8], -1), 13, 11, 3) * 3.2
ledge = np.floor(steps_) + step(.55, 1., steps_ - np.floor(steps_))                          # sheets of granite, each a hand or a knee lower than the one before
hum = noise(q, 5.5, 12, 3, kind='lump')
detail = (1 - rock) * (.62 * noise(q, 19, 13, 3) + .22 * hum + .07 * noise(q, 1.7, 14, 2)) + rock ** .6 * (.95 * step(0, .5, bare) + .55) * 0.9 + rock * (.26 * ledge + .10 * noise(q, 3.1, 15, 2))
near = near + detail * land_near * step(0, 7, -deep) + rock * land_near * step(8, 0, -deep) * .12 * ledge * step(0, 2, -deep)
soft = ndimage.gaussian_filter(near, 13)
near = near + (soft - near) * step(7.5, 2., d) * land_near
near = near + (ndimage.gaussian_filter(near, 7) - near) * step(4.0, 1., du) * land_near * (near_cliff[1] < -6)
near -= (.13 * step(1.8, .7, d) + .05 * np.exp(-((d - .74) / .20) ** 2) - .06 * np.exp(-((d - 2.3) / .5) ** 2)) * land_near * (1 - .8 * step(24, 6, -deep))
near -= .10 * step(.75, .3, du) * land_near * (1 - rock)
prof = at(ndimage.gaussian_filter(near, 5), WAY, NEAR)                                       # the way itself: a cart must get along it, so it climbs gently
prof += (2.05 - prof) * step(26, 12, np.linalg.norm(WAY - SHELF, axis=-1))
run = np.arange(len(WAY)) * np.linalg.norm(np.diff(WAY, axis=0), axis=1).mean()
prof = (prof[None] + .058 * np.abs(run[:, None] - run[None])).min(1)                         # cut into the slopes until it nowhere climbs more than 6 in 100
prof = ndimage.gaussian_filter1d(prof, 5, mode='nearest')
near = near + (np.interp(s_way, run, prof) - ndimage.gaussian_filter(near, 5)) * step(15, 3, d) * land_near * step(-24, -16, q[..., 1])
level = np.exp(-(np.linalg.norm((q - SHELF) * [1., 1.25], axis=-1) / 9.5) ** 4)                # the ice has left one flat place at the shore
near = near + (2.05 + .020 * (q[..., 1] - SHELF[1]) - near) * level * .93 * step(-1, 5, -deep)
near = np.where((deep > 0) & (near_cliff[1] > 0), near - .3 * noise(q, 9, 16, 3) * step(3, 12, deep), near)
k = rim(NEAR, 44.)
near = near * k + shape(q, NEAR)[0] * (1 - k)
far, near = join_tables(far, near)
wall_top = CLIFF.top(near_cliff[0])
up_there = wall_top + .5 * noise(np.stack([q[..., 0], wall_top, q[..., 1]], -1), 7, 318, 2) - .045 * np.maximum(-near_cliff[1] - 6, 0) ** 1.1   # the rock one stands on, up on the wall
over = (near_cliff[1] > -26) & (near_cliff[1] < 9) & (np.abs(near_cliff[0] - CLIFF.long / 2) < CLIFF.long / 2 + 6)
on_wall = (near_cliff[1] > -23) & (near_cliff[1] < CLIFF.face(near_cliff[0], wall_top) - 1.) & (np.abs(near_cliff[0] - CLIFF.long / 2) < CLIFF.long / 2 + 4) & (up_there > near)
stand = np.where(on_wall, up_there, near)
firm = ndimage.binary_erosion(on_wall, iterations=7)                                          # far enough from the rim for something to grow
say('near')

# ------------------------------------------------------------ what lies where. near: way, moss, bare rock, lichen. far: wood, bare rock, open bog
slope = lambda h, c: np.hypot(*np.gradient(h, c))
sn, sf = slope(near, CELL_NEAR), slope(far, CELL_FAR)
damp = np.clip(step(130, 185, q[..., 1]) + step(.10, .34, noise(q, 74, 21, 3)) * step(36, 70, q[..., 1]), 0, 1)            # where the spruces and the moss are
moss = np.maximum(damp * (.70 + .35 * noise(q, 9, 22, 3)), .42 + .95 * noise(q, 15, 23, 3)) * (1 - .9 * step(2.6, 1.2, d))
edge = np.exp(-((rock - .45) / .30) ** 2)
dry = (1 - damp) * step(.06, .34, noise(q, 21, 24, 3) + .12 * step(120, 30, q[..., 1]))
lichen = np.clip(np.maximum(edge * step(-.30, .15, noise(q, 6, 25, 3)) * .95, dry * .85 * (1 - rock)) * step(2.0, 3.4, d) * step(3.5, 8, -deep), 0, 1)
track = step(1.75, .85, d) * (.92 + .35 * noise(q, 2.1, 26, 3)) - .55 * np.exp(-(d / .30) ** 2) * (noise(q, 6, 27, 2) > -.05)
track = np.maximum(track, step(.85, .35, du) * (.8 + .5 * noise(q, 2, 28, 2))) * (1 - .85 * step(.4, .8, rock) * step(20, 2, q[..., 1]))
under_water = step(.05, -.25, near)
lies_near = np.dstack([np.maximum(track, under_water * .0), np.clip(moss * (1 - step(.45, .8, rock)) * (1 - under_water), 0, 1), np.clip(np.maximum(rock, under_water * .9 * step(-.4, .3, noise(q, 12, 29, 3))) * 1.05, 0, 1), lichen * (1 - under_water)])
bog = step(.20, .34, noise(p, 240, 31, 3)) * step(.10, .04, sf) * step(1, 5, far) * step(300, 420, np.hypot(x, z))
crags = step(.26, .40, noise(p, 110, 32, 4) + .16 * step(30, 90, far)) * step(4, 16, far) * step(280, 380, np.hypot(x, z))
crags = np.maximum(crags, step(7, 1, np.abs(deep_far)) * (deep_far < 0) * .40 * step(-.05, .25, noise(p, 60, 33, 3)))
woods = step(.5, 1.8, far) * (1 - bog) * (1 - .9 * crags)
lies_far = np.dstack([woods * step(300, 470, np.hypot(x, z)), .4 + .6 * noise(p, 70, 34, 3), crags * .95, bog * .9])

# ------------------------------------------------------------ small pictures of what grows
sheet = Sheet(4, 4, seed=8)
blue = [(60, 74, 60), (48, 62, 53), (76, 91, 71), (40, 53, 46), (90, 103, 78), (66, 82, 65)]
for i, seed in enumerate((7, 9, 11)):
    sheet.cell(i, 0, things.pine_tuft(blue, bunches=(7, 6, 8)[i]))
green = [(44, 60, 42), (35, 50, 38), (54, 72, 47), (30, 43, 33), (64, 82, 53)]
sheet.cell(3, 0, things.spruce_top(green))
sheet.cell(0, 1, things.spruce_side(green))
sheet.cell(1, 1, things.birch_twigs([(96, 110, 58), (80, 96, 52), (112, 122, 64), (68, 84, 48), (126, 126, 66)]))
sheet.cell(2, 1, things.beard([(136, 146, 126), (118, 130, 112), (154, 162, 142), (104, 114, 98)]))
sheet.cell(3, 1, things.berry_shrub([(64, 84, 44), (52, 70, 40), (78, 98, 50), (44, 60, 36), (104, 72, 46)], (78, 74, 48), (58, 66, 104)))
sheet.cell(0, 2, things.frond([(78, 98, 46), (64, 84, 42), (92, 112, 54)]))
sheet.cell(1, 2, grass_tuft([(112, 108, 66), (92, 94, 56), (128, 120, 78), (78, 84, 50)], 34, .92, .42, heads=[(128, 112, 88), (112, 96, 78)]))
sheet.cell(2, 2, grass_tuft([(74, 92, 50), (62, 78, 46), (90, 104, 58), (110, 108, 66)], 30, .97, .16))
sheet.cell(3, 2, things.berry_shrub([(48, 66, 40), (58, 78, 46), (40, 56, 36), (70, 90, 54)], (84, 60, 44), (150, 44, 36), 90, .62))
sheet.cell(0, 3, flowers([(112, 82, 102), (98, 72, 92), (122, 92, 108)], (86, 70, 54), (70, 78, 52), .82, 13, 'spike'))
sheet.cell(1, 3, things.cotton((96, 104, 62), (212, 208, 194)))
pic = sheet.done()
land.picture('plants.png', pic, True)
Image.fromarray(pic).save('/tmp/pine_plants.png')
say('small pictures')

# ------------------------------------------------------------ trees
pics, sizes = [], []


def plant(name, one, few_part, bigger, bark, leaves='needles_', far_too=True):
    """trunk and needles in two finenesses, and the picture for far away (r: 1 the trunk, below that how light its needles are)"""
    for j, part in enumerate(('trunk', 'plain')):
        o = one[part]
        land.shape('%s_%d' % (name, j), o['v'], o['n'], o['t'], bark, o['c'], o['uv'], kind=True)
    v, n, uv, c, t = one['leaves']
    land.shape(name + '_l0', v, n, t, leaves, c, uv, kind=True)
    fv, fn, fu, fc, ft = fewer_cards(one['leaves'], few_part, bigger)
    land.shape(name + '_l1', fv, fn, ft, leaves, fc, fu, kind=True)
    o = one['trunk']
    big = max(v[:, 1].max(), np.abs(v[:, [0, 2]]).max() * 2)
    pics.append(sprite([(o['v'] / big, o['n'], o['t'], np.full(len(o['v']), .99)), (v / big, n, t, np.clip(.25 + .62 * c[:, 0], 0, .86), uv)], .5, 128, pic))
    sizes.append(big)


tuft = [sheet.box(i, 0) for i in range(3)]
bough = [sheet.box(3, 0)], [sheet.box(0, 1)], [sheet.box(2, 1)]
KINDS = ['pine0', 'pine1', 'pine2', 'spruce0', 'spruce1', 'birch0', 'pine3']
plant('pine0', things.pine(501, 21.5, .27, tuft, .60, 6.6, .02, .010, 12), .40, 1.62, 'pine')
plant('pine1', things.pine(502, 18.0, .23, tuft, .54, 5.8, -.03, .018, 12), .40, 1.62, 'pine')
plant('pine2', things.pine(503, 24.0, .30, tuft, .66, 6.2, .015, .008, 11), .40, 1.62, 'pine')
plant('spruce0', things.spruce(511, 20., .125, *bough, 22, 5), .46, 1.40, 'sprucebark')
plant('spruce1', things.spruce(512, 13.5, .155, *bough, 18, 5), .46, 1.40, 'sprucebark')
plant('birch0', things.pine(521, 15., .125, [sheet.box(1, 1)], .38, 5.2, .04, .02, 14, 1.25, True, .75, 5), .42, 1.6, 'birch', 'leaves')
pics += [clump(pics[:3] + pics[3:5], 1, 9, .62), clump(pics[:3], 2, 8, .62)]
plant('pine3', things.pine(504, 8.2, .19, tuft, .40, 6.2, .10, .055, 10, 1.5), .42, 1.6, 'pine')          # a low crooked one, for bare rock
pics[8:] = []                                                 # from far away it is pine1, only small
land.picture('trees.png', np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0), True)
sizes = np.array(sizes[:6] + [36., 34.] + sizes[6:])          # by picture: six kinds, two small woods, and the crooked one
Image.fromarray(np.concatenate([np.concatenate(pics[:4], 1), np.concatenate(pics[4:8], 1)], 0)).save('/tmp/pine_trees.png')
say('trees', {k_: v_ for k_, v_ in land.tris.items()})

g = np.random.default_rng(7)
to_boulder = np.linalg.norm(q - BOULDER, axis=-1)
to_shelf = np.linalg.norm((q - SHELF) * [1, 1.1], axis=-1)
room = step(3.0, 4.2, d) * step(1.4, 2.4, du) * step(10, 14, to_boulder) * step(11, 16, to_shelf) * (near > .45) * np.where(over, firm * .55, step(.9, .6, sn))
glade = step(.24, .40, noise(q, 46, 41, 3)) * step(160, 120, q[..., 1])                       # it opens up now and then
grows = room * (1 - .80 * rock) * (1 - .85 * glade)
gap = 3.7 + 1.5 * (1 - damp) + 2.8 * step(.2, .8, rock)
trees = strew_in(NEAR, 8, gap, np.clip(grows, 0, 1), 11, 2.6)
hero = np.array([(-6.5, -20.5, 6, 1.0), (17.5, -15.5, 6, .82), (21, -9, 1, .82), (-13, -9, 0, .9), (-16.5, -14, 5, .9), (-34, 47, 3, 1.05), (-40, 60, 2, 1.), (-37, 70, 0, 1.), (-17, 73, 1, 1.), (14, 40, 2, 1.05), (11.5, 47, 0, .95)])
trees = np.concatenate([hero[:, :2], trees[np.linalg.norm(trees[:, None] - hero[None, :, :2], axis=-1).min(1) > 3.4]])
rest = trees[len(hero):]
wet_at, rock_at, high_at, shore_at = (at(a_, rest, NEAR) for a_ in (damp, np.maximum(rock, on_wall), near, -deep))
r_ = g.random(len(rest))
k_ = np.where(r_ < .40, 0, np.where(r_ < .74, 1, 2))
sp = g.random(len(rest)) < .10 + .74 * wet_at
k_ = np.where(sp, np.where(g.random(len(rest)) < .55, 3, 4), k_)
k_ = np.where((g.random(len(rest)) < .05 + .20 * step(26, 8, shore_at) * (high_at < 9)) & ~sp, 5, k_)
k_ = np.where((rock_at > .5) & (g.random(len(rest)) < .7), 6, k_)
kind = np.concatenate([hero[:, 2].astype(int), k_])
size = np.concatenate([hero[:, 3], g.uniform(.80, 1.14, len(rest)) * np.where(k_ == 6, g.uniform(.7, 1.1, len(rest)), 1)])
kind_size = np.array([sizes[0], sizes[1], sizes[2], sizes[3], sizes[4], sizes[5], sizes[8]])
feet = np.column_stack([trees[:, 0], at(stand, trees, NEAR) - .12, trees[:, 1]])
for i, name in enumerate(KINDS):
    j = kind == i
    land.crowd(name, feet[j], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], [13, 54], size[j], seed=i, cell=14)
away = np.hypot(x, z)
gapf = 7.0 + np.clip((away - 250) / 38, 0, 17)
seen_from = step(-420, -60, -z) + step(560, 400, away)                                       # behind the hill nobody sees the far woods
fp = strew_in(FAR, 60, gapf, np.where(np.maximum(np.abs(x), np.abs(z)) > NEAR / 2, np.clip(woods * step(1750, 1250, away) * np.clip(seen_from, 0, 1), 0, 1), 0), 13, 1.8)
fa = np.hypot(fp[:, 0], fp[:, 1])
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .4, fp[:, 1]])
fk = np.where(g.random(len(fp)) < step(330, 480, fa), g.integers(6, 8, len(fp)), g.choice(6, len(fp), p=[.24, .20, .16, .16, .16, .08]))
fs = g.uniform(.80, 1.18, len(fp)) * np.where(fk > 5, 1 + .2 * step(700, 1300, fa), 1)
say(len(trees), 'trees near', int(at(on_wall * 1., trees, NEAR).sum()), 'up on the wall', np.bincount(kind), len(fp), 'far')
sprite_of = np.array([0, 1, 2, 3, 4, 5, 1])
allp, alls, allk = np.concatenate([feet, ff]), np.concatenate([size * kind_size[kind], fs * sizes[fk]]), np.concatenate([sprite_of[kind], fk])
in_ = np.arange(len(allp)) < len(feet)
cells_ = np.stack([allk % 4, allk // 4], 1)
land.crowd('far_trees_in', allp[in_], [[], ['sprite']], [54, 9000], alls[in_], 0., sprite=cells_[in_], paint='far_trees', cell=14)
land.crowd('far_trees', allp[~in_], [['sprite']], [9000], alls[~in_], 0., sprite=cells_[~in_], paint='far_trees', cell=256)

# ------------------------------------------------------------ the forest floor
up = lambda s_: np.column_stack([s_[:, 0], at(stand, s_, NEAR), s_[:, 1]])
on_top = firm * step(-.05, .25, noise(q, 7, 57, 3))                 # in the hollows of the rock up there


def tufts(name, boxes, wide, tall, cards=2, low=.62, paint='floor'):
    k_ = Cards()
    for i in range(cards):
        a = np.pi * i / cards + .4
        k_.add((0, -.03, 0), np.array([np.cos(a), 0, np.sin(a)]) * wide, (0, tall, 0), boxes[i % len(boxes)], face=(0, 1, 0), col=(low, 0, 0, 1), top=(1, 1, 1, 1))
    v, n, uv, c, t = k_.got()
    land.shape(name, v, n, t, paint, c, uv, kind=True)


tufts('bilberry', [sheet.box(3, 1)], .40, .44, 3)
tufts('lingon', [sheet.box(3, 2)], .30, .24, 2)
tufts('heather', [sheet.box(0, 3)], .34, .46, 2)
tufts('hair', [sheet.box(1, 2)], .36, .52, 2)
tufts('sedge', [sheet.box(2, 2)], .38, .95, 2)
tufts('cotton', [sheet.box(1, 3)], .34, .60, 2)
k_ = Cards()
for i in range(6):
    a = 2 * np.pi * i / 6 + .2 * np.sin(i * 5)
    o = np.array([np.cos(a), 0, np.sin(a)])
    k_.add(o * .05, np.cross(o, [0, 1, 0]) * .20, o * (.62 + .1 * np.sin(i * 3)) + [0, .50 + .08 * np.cos(i * 4), 0], sheet.box(0, 2), face=unit(o * .3 + [0, 1, 0]), col=(.4, .1, 0, 1), top=(1, .9, .8, 1))
v, n, uv, c, t = k_.got()
land.shape('fern', v, n, t, 'floor', c, uv, kind=True)
near_way = np.maximum(step(46, 12, np.minimum(d, to_shelf - 6)) + .5 * step(16, 6, du), on_wall)
off_way = step(1.5, 2.5, d) * step(.7, 1.2, du) * (near > .25) * np.where(over, on_top, 1 - step(.35, .6, rock))
patch = lambda long, seed, a, b: step(a, b, noise(q, long, seed, 3))
for name, much, gap_, seed, until, lo, hi in (
        ('bilberry', off_way * near_way * np.maximum(damp * .5, patch(17, 51, -.02, .20)) * step(3, 9, -deep), .60, 61, 44, .8, 1.45),
        ('lingon', off_way * near_way * (1 - damp) * patch(11, 52, -.10, .12) * .85, .52, 62, 30, .8, 1.3),
        ('heather', off_way * near_way * (1 - damp) * np.maximum(np.maximum(edge, .3) * patch(13, 53, .05, .3), on_top), .70, 63, 40, .7, 1.3),
        ('hair', off_way * near_way * .34 * patch(24, 54, -.1, .3), 1.05, 64, 44, .7, 1.3),
        ('fern', off_way * near_way * damp * patch(14, 55, .05, .3) * .9, 1.25, 65, 46, .7, 1.25),
        ('cotton', off_way * step(3.2, 1.2, near) * step(-2, 4, -deep) * step(-24, -38, q[..., 0]) * step(20, 6, -deep) * .5, .8, 66, 60, .8, 1.2)):
    s_ = strew_in(NEAR, 20, gap_, np.clip(much, 0, 1), seed, .85)
    land.crowd(name, up(s_), [[name]], [until], g.uniform(lo, hi, len(s_)), seed=seed, cell=12)
    say(name, len(s_))
s_ = strew_in(NEAR, 20, .55, (near < -.02) * (near > -.75) * step(-28, -44, q[..., 0]) * (q[..., 0] > -190) * step(-.05, .2, noise(q, 26, 56, 2)) * .9, 67, .8)
land.crowd('sedge', np.column_stack([s_[:, 0], np.maximum(at(near, s_, NEAR), -.35), s_[:, 1]]), [['sedge']], [80], g.uniform(.8, 1.35, len(s_)), seed=67, cell=16)

for i, (flat, more) in enumerate((((1.25, .82, 1.), .0), ((1.1, 1.05, .9), .1), ((1.4, .62, 1.1), .2))):
    for j, (v, n, t, c) in enumerate(things.boulder(600 + i, np.array(flat), more)):
        land.shape('stone%d_%d' % (i, j), v, n, t, 'boulder', c, kind=True)
st = strew_in(NEAR, 20, 3.0, np.clip((damp * .20 + .07 + .30 * edge * step(0, .3, bare)) * step(3.6, 5, d) * step(1.8, 2.6, du) * step(11, 14, to_boulder) * (to_shelf > 14) * ~over + .5 * step(2.5, .5, np.abs(deep + .5)) * step(40, 70, np.abs(q[..., 0])), 0, 1) * (near > -.8), 14, .8)
sk = g.choice(3, len(st))
for i in range(3):
    j = sk == i
    w = .22 + 1.0 * g.random(j.sum()) ** 2.6
    for big, name in ((w > .55, 'stone%d' % i), (w <= .55, 'pebble%d' % i)):
        land.crowd(name, up(st[j][big]) - [0, .10, 0], [['stone%d_0' % i], ['stone%d_1' % i]], [11, 140] if name[0] == 's' else [4, 40], w[big], seed=20 + i, cell=16)
foot_s = g.uniform(4, CLIFF.long - 6, 22)                     # blocks that have come down from the wall lie in the water at its foot
fb = CLIFF.a + CLIFF.al * foot_s[:, None] + CLIFF.out * (CLIFF.face(foot_s, 0 * foot_s) + g.uniform(.5, 4.5, 22))[:, None]
land.crowd('fallen_blocks', np.column_stack([fb[:, 0], np.full(22, -.35), fb[:, 1]]), [['stone1_1']], [400], g.uniform(.6, 2.3, 22), seed=29, cell=64)
for i in range(2):
    for j, (v, n, t, c) in enumerate(things.cushion(620 + i)):
        land.shape('cushion%d_%d' % (i, j), v, n, t, 'cushion', c, kind=True)
    s_ = strew_in(NEAR, 20, .75, np.clip(np.maximum(step(.35, .7, lichen) * ~over, on_top) * near_way * .55, 0, 1) * (near > .3), 70 + i, .5)
    land.crowd('cushion%d' % i, up(s_) - [0, .02, 0], [['cushion%d_0' % i], ['cushion%d_1' % i]], [5, 24], g.uniform(.6, 1.5, len(s_)), seed=70 + i, cell=8)
    say('cushions', len(s_), len(t))

# ------------------------------------------------------------ single things
top_near = near.copy()


def put(name, lods, where, turn, paint, until, sink=0., size_=1., lift=None):
    """one thing on the ground, turned by `turn`"""
    c_, s_ = np.cos(turn), np.sin(turn)
    r = np.array([[c_, 0, s_], [0, 1, 0], [-s_, 0, c_]])
    y = float(at(near, np.array([where], float), NEAR)[0]) - sink if lift is None else lift
    o = np.array([where[0], y, where[1]])
    land.lone(name, o, [[(v @ r.T * size_ + o, n @ r.T, t, paint, c)] for v, n, t, c in lods], until)
    v = lods[-1][0] @ r.T * size_ + o                         # and its shade
    ij = np.round((v[:, [2, 0]] / NEAR + .5) * (N - 1)).astype(int).clip(0, N - 1)
    np.maximum.at(top_near, (ij[:, 0], ij[:, 1]), v[:, 1])


lods, stone_f = things.balancing()
put('balancing', lods, BOULDER, .62, 'balancing', [16, 46, 400], .35)
cc = np.stack(np.meshgrid(np.arange(-5, 5.6, .4), np.arange(-3, 3.1, .4), indexing='ij'), -1).reshape(-1, 2)
for a_, b_ in cc:                                             # nothing but shade: the whole outline of the boulder
    if abs(a_ / 3.8) ** 2.6 + abs(b_ / 2.6) ** 2.6 < 1:
        w = BOULDER + np.array([a_ * np.cos(.62) + b_ * np.sin(.62), -a_ * np.sin(.62) + b_ * np.cos(.62)])
        i_, j_ = np.round((w[::-1] / NEAR + .5) * (N - 1)).astype(int)
        top_near[i_, j_] = np.maximum(top_near[i_, j_], at(near, BOULDER[None], NEAR)[0] + 4.7)
say('balancing', [len(l_[2]) for l_ in lods])
SNAGS = [(9.5, 27, .3, 0), (-9.8, 104, 1.9, 1), (22, 84, 4., 0), (-31, -8, 2.2, 1), (-55, 122, 5., 0), (34, -4, .9, 1)]
for i in range(2):
    lods = things.snag(640 + i, (11.5, 9.)[i], (.30, .26)[i])
    for j, (v, n, t, c) in enumerate(lods):
        land.shape('snag%d_%d' % (i, j), v, n, t, 'silver', c, kind=True)
    w = np.array([(a_, b_, c_) for a_, b_, c_, m_ in SNAGS if m_ == i])
    land.crowd('snag%d' % i, up(w[:, :2]), [['snag%d_0' % i], ['snag%d_1' % i]], [22, 300], 1., w[:, 2], seed=80 + i, cell=64)
    if i:                                                     # one has fallen into the lake: its crown lies in the water
        r = np.array([[0, 1., 0], [-1., 0, 0], [0, 0, 1.]])
        lying = [(v @ r.T, n @ r.T, t, c) for v, n, t, c in lods]
        put('drowned', [(v @ np.array([[1, 0, 0], [-.10, 1, 0], [0, 0, 1.]]).T, n, t, c) for v, n, t, c in lying], (-17.5, -34.5), 1.05, 'silver', [22, 400], 0., 1.15, .75)
    say('snag', [len(l_[2]) for l_ in lods])
lods, _ = things.fallen()
put('fallen', lods, (9.5, 171.), 2.55, 'fallen', [20, 200], .55)
for i in range(2):
    for j, (v, n, t, c) in enumerate(things.log(660 + i, (7.5, 5.)[i], (.25, .19)[i])):
        land.shape('log%d_%d' % (i, j), v, n, t, 'log', c, kind=True)
s_ = strew_in(NEAR, 30, 15., np.clip((.10 + .5 * damp) * step(8, 11, d) * step(12, 16, to_boulder) * step(20, 24, to_shelf) * step(4, 7, du) * (near > 1.2) * step(.35, .2, sn) * ~over, 0, 1), 72, .5)
half = g.random(len(s_)) < .5
yaw = g.random(len(s_)) * 2 * np.pi
ax_ = np.stack([np.cos(yaw), -np.sin(yaw)], 1) * 5.
rise = (at(near, s_ + ax_, NEAR) - at(near, s_, NEAR)) / 5.
for i in range(2):
    j = half == bool(i)
    land.crowd('log%d' % i, up(s_[j]), [['log%d_0' % i], ['log%d_1' % i]], [20, 110], 1., yaw[j], seed=90 + i, cell=32, rise=rise[j])
for i, (v, n, t, c) in enumerate(things.ant_hill(680)):
    land.shape('ants_%d' % i, v, n, t, 'ants', c, kind=True)
w = np.array([(-6.5, 139.), (5.2, 101.), (-31, 176.), (27, 52.)])
land.crowd('ants', up(w) - [0, .05, 0], [['ants_0'], ['ants_1']], [16, 120], [1., 1.25, .9, 1.1], seed=95, cell=64)
say('things')

# ------------------------------------------------------------ the wall
lods = CLIFF.build()
mid = np.array([*(CLIFF.a + CLIFF.b) / 2, 0])
land.lone('wall', (mid[0], 20., mid[1]), [[(v, n, t, 'wall', c)] for v, n, t, c in lods], [30, 1200])
say('wall', [len(l_[2]) for l_ in lods])
v = lods[0][0]
ij = np.round((v[:, [2, 0]] / NEAR + .5) * (N - 1)).astype(int).clip(0, N - 1)
np.maximum.at(top_near, (ij[:, 0], ij[:, 1]), v[:, 1])
s_c, o_c = near_cliff
stands = (np.abs(s_c - CLIFF.long / 2) < CLIFF.long / 2 + 6) & (o_c < CLIFF.face(s_c, wall_top * .6)) & (o_c > -26)
top_near = np.where(stands, np.maximum(top_near, wall_top), top_near)

# ------------------------------------------------------------ the water: one level sheet, finer along the shore, that knows how deep it is
for name, h_, wide, tol, hole in (('lake', near, NEAR, .16, None), ('lakes', far, FAR, 1.1, NEAR / 2)):
    e_ = np.clip(h_, -2.6, .5)
    v, t = kit.few(e_, wide, np.full(h_.shape, tol), None, hole)
    t = t[(v[t][:, :, 1] < .12).any(1)]
    k_, back = np.unique(t, return_inverse=True)
    v = v[k_]
    c = np.stack([np.clip(-v[:, 1] / 2.5, 0, 1), 0 * v[:, 0], 0 * v[:, 0], 0 * v[:, 0] + 1], 1)
    v[:, 1] = 0
    land.shape(name, v, np.tile([0, 1., 0], (len(v), 1)), back.reshape(-1, 3), 'water', c)

# ------------------------------------------------------------ and write it all
ts = size * kind_size[kind]
crown_from = np.array([.55, .5, .6, .0, .0, .35, .35])[kind]
stamp(top_near, near, NEAR, trees, ts * np.where(crown_from > .1, .97, .96), ts * np.array([.26, .27, .23, .22, .27, .30, .56])[kind])
top_far = far.copy()
stamp(top_far, far, FAR, fp, fs * np.where(fk > 5, 19., sizes[fk] * .85), np.where(fk > 5, 22., 8.))
sight = np.maximum(np.hypot(x, z) - 60, 40)
land.ground(np.where(far < -.8, -.8, far), np.where(near < -1.6, -1.6, near), .0075 * sight * np.where(far < -.5, 40, 1) * np.where(z > 300, 2.5, 1),
            np.clip(.024 + .0060 * np.maximum(np.minimum(d, np.maximum(to_shelf - 9, du + 6)) - 3, 0), .024, .5) * np.where(near < -.6, 12, 1) * np.where(over & (near_cliff[1] > -16), 3, 1))
say('triangles', land.tris['near'], land.tris['far'], 'water', land.tris['lake'], land.tris['lakes'])
land.pictures(far, near, lies_far, lies_near, top_far, top_near, dark_near=2.1)
say('shade')
clouds.puffs(land.file('puffs.png'), low=1250, high=1900, cover=.52, long=2100, flat=.50, seed=46, dense=.006)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.94, .042, 4, .12), (.80, .032, 5, .15), (.62, .022, 7, .2)], 45, 9.)
land.png_import('horizon.png')
land.told['water'] = 0.
mist = []                                                     # it lies on the water before the sun is up, thickest in the bays
for i in range(46):
    a_ = np.array([g.uniform(-240, 150), g.uniform(-330, -52)])
    if float(at(deep_far, a_[None], FAR)[0]) < 6 or (abs(CLIFF.so(a_)[1]) < 50 and -50 < CLIFF.so(a_)[0] < CLIFF.long + 50):
        continue
    wd = g.uniform(38, 95)
    mist.append([a_[0], g.uniform(1.2, 3.4), a_[1], wd, wd * g.uniform(.07, .13), g.random(), g.uniform(.45, .95), 0])
sh = strew_in(NEAR, 40, 2.9, np.clip(room * step(26, 14, d) * step(4, 10, -deep) * step(-10, 6, q[..., 1]), 0, 1), 91, .8)
land.told['shafts'] = np.round(np.column_stack([sh[:, 0], at(near, sh, NEAR), sh[:, 1], g.uniform(.7, 1.9, len(sh)), g.random(len(sh))]), 2).tolist()
say(len(sh), 'places for shafts of light')
land.told['veils'] = np.round(np.array(mist, float), 3).tolist()
for name, (a_, b_) in dict(way=(-24, 188), pines=(-13, 90), boulder=tuple(BOULDER), shelf=tuple(SHELF), shore=(3, -26), top=(150, -122)).items():
    land.told['spots'][name] = [a_, float(at(near, np.array([[a_, b_]], float), NEAR)[0]), b_]
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(stand)
yy = np.abs(np.gradient(ndimage.gaussian_filter1d(at(near, WAY, NEAR), 3)))
yy = yy * (WAY[:, 1] < 200)                                   # beyond that it is the coarse land's
say('done. The way climbs at most %.0f in 100, at' % (100 * yy.max()), WAY[yy.argmax()].round())

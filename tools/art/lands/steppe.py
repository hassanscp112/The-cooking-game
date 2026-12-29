"""The wide steppe: a high plain of short grass that breaks off softly over a river valley, stones worn round by the wind, one tree, and more sky than land.
Real places it was looked at from, all in Mongolia: the loops of the river in the Orkhon valley with its tongue of black lava, the granite of Baga Gazriin Chuluu,
the elms in the dry valleys of Ikh Gazriin Chuluu, the smooth hills in front of the Khangai mountains with larches only on their shaded side."""
import os
import sys
import time

import numpy as np
from PIL import Image
from scipy import ndimage

import clouds
import landkit as kit
import steppe_sky
import steppe_things as things
import tiles
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, curve, finer, join_tables, line_far, noise, rain, rim, stamp, step, strew, table, unit

SCANS = ['/mnt/project-files/cc0/scans-steppe', '/mnt/project-files/cc0/scans-lands', '/mnt/project-files/cc0/scans']
T0 = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)


class Steppe(Land):
    def ground_as_drawn(self, far, near, tol_far, tol_near):
        """cuts both tables into triangles, and gives the near one back as those triangles lie"""
        kept, shape = [], self.shape

        def listen(name, v, n, t, paint, *a, **k):
            if paint == 'near':
                kept.append(np.asarray(v)[np.asarray(t)])
            return shape(name, v, n, t, paint, *a, **k)
        self.shape = listen
        self.ground(far, near, tol_far, tol_near)
        self.shape = shape
        return things.lay(near, np.concatenate(kept))


land = Steppe('steppe')
line1 = lambda x, long, seed, o=3: noise(np.stack([np.asarray(x, float), 0 * np.asarray(x, float) + 9.], -1), long, seed, o)

# ------------------------------------------------------------ the river: a line that swings from side to side as every slow river in a flat valley does
AXIS = curve([(-2100, -250), (-1500, -420), (-1000, -560), (-520, -500), (-140, -330), (120, -300), (420, -470), (640, -800), (760, -1150), (1050, -1500), (1500, -1900), (2100, -2300)], 1.)


def meander(axis, long, wild, seed):
    """walks along `axis` and swings; long: metres of river for one swing to and fro, wild: how far it turns away (radians)"""
    way = unit(np.gradient(ndimage.gaussian_filter1d(axis, 90, axis=0, mode='nearest'), axis=0))
    p, out, s, i = axis[0].copy(), [axis[0].copy()], 0., 0
    phase = 0.
    while i < len(axis) - 3 and len(out) < 9000:
        i = i + int(np.argmin(np.linalg.norm(axis[i:i + 400] - p, axis=1)))
        k = float(line1(s, 900., seed, 2))
        phase += 2 * np.pi * 2. / (long * (1 + .55 * k))
        turn = wild * (1 + .5 * float(line1(s + 4000, 700., seed + 1, 2))) * np.sin(phase)
        back = (axis[i] - p) @ np.array([-way[i, 1], way[i, 0]]) * .0016      # it never wanders off its valley
        a = np.arctan2(way[i, 1], way[i, 0]) + turn + back
        p = p + 2. * np.array([np.cos(a), np.sin(a)])
        out.append(p.copy())
        s += 2
    return ndimage.gaussian_filter1d(np.array(out), 5, axis=0, mode='nearest')


RIVER = meander(AXIS, 560., 1.72, 5)
k = np.argmin(np.where(np.abs(RIVER[:, 0] + 30) < 160, -RIVER[:, 1], 1e9))      # the loop that comes nearest to us
RIVER = RIVER + (np.array([-18., -196.]) - RIVER[k]) * np.exp(-(np.linalg.norm(RIVER - RIVER[k], axis=1) / 700) ** 2)[:, None]
RIVER = RIVER[(np.abs(RIVER) < 2040).all(1)]
WIDE = 8.5 + 2.6 * line1(np.arange(len(RIVER)) * 2., 170, 7, 2)      # half its width

# ------------------------------------------------------------ the shape of it
p = table(FAR)
x, z = p[..., 0], p[..., 1]
dr, sr, side_r = line_far(p, RIVER[::4])
da, _, _ = line_far(p, AXIS[::12])
roll = lambda p: 9 * noise(p, 760, 21, 2) + 4.5 * noise(p, 290, 22, 2)
brow = lambda x: 10 + 58 * line1(x, 420, 23, 2) + 26 * line1(x, 150, 24, 2) - 60 * step(300, 900, np.abs(x)) + 26 * np.exp(-(x / 70.) ** 2)      # the edge of the high plain, with spurs and bays
floor_ = 2.6 + 1.6 * noise(p, 240, 25, 2) + 5 * step(150, 520, da)
high = 41 + roll(p) + 7 * step(600, 1900, z)
t = np.clip((z - brow(x[0])[None] + 218) / 232, 0, 1)
h = floor_ + (high - floor_) * (t * t * (3 - 2 * t))
warp = np.stack([x + 170 * noise(p, 760, 31, 2), z + 170 * noise(p, 760, 32, 2)], -1)
away = step(170, 760, da) * step(40, -260, z - brow(x[0])[None])      # beyond the valley: hills like the backs of sleeping animals
hills = 150 * np.clip(noise(warp, 760, 33, 3, .42) * .9 + .42, 0, 2) ** 1.25 + 34 * noise(warp, 330, 34, 3)
hills *= .55 + .75 * step(-1000, -1900, z)
h = h + np.maximum(hills, 0) * away
hard = np.where((dr < 90) | (away < .15) & (t <= 0), 1., 0.)
worn = rain(h, CELL_FAR, 150000, hard, 3, carries=2.2, bites=.22, steps=70)
h = ndimage.gaussian_filter(worn, 1.5)
say('raw', h.max())
# black lava came down here once: a flat tongue with a torn edge that the river had to go round
lava_ = np.minimum(np.minimum(x - 430 - 90 * noise(p, 260, 41, 3), 250 - np.abs(z + 250 - .10 * x) - 70 * noise(p, 210, 42, 3)), dr - 34)
lava = step(0, 9, lava_ + 12 * noise(p, 46, 43, 3))
h = h + lava * (9 + 5 * noise(p, 90, 44, 3, kind='crest') + 4.5 * noise(p, 30, 45, 3, kind='lump')) * step(0, 60, lava_ + 20)
# and behind us the plain breaks off in red earth
red_ = np.minimum(z - 900 - 120 * noise(p, 420, 46, 4) - .25 * x, 1e9)
mesa = noise(p, 460, 48, 3) + .05 * noise(p, 70, 49, 2) + .10 * step(200, 700, red_)
mesa = (.46 * step(.17, .215, mesa) + .36 * step(.27, .31, mesa) + .18 * step(.38, .41, mesa)) * step(60, 130, red_)
h = h - 34 * step(-8, 22, red_) + 3 * noise(p, 60, 47, 3, kind='crest') * step(0, 60, red_) + 74 * mesa      # and stands up again as flat red tables
bank = step(60, 16, dr)
h = h * (1 - bank) + np.minimum(h, .55 + .02 * np.maximum(dr - 14, 0)) * bank
h = np.where(dr < np.interp(sr, np.arange(len(RIVER)) * 2., WIDE) + 3.4, -.30, h)
say('land', h.min(), h.max())

# ------------------------------------------------------------ the ground one walks on
WAY = curve(things.WAY, 1.)
WAY_ON = curve([(-58, -270), (-110, -340), (-90, -440), (-190, -600), (-170, -760), (-290, -960), (-250, -1160), (-380, -1420)], 4.)
q = table(NEAR)
far = h.copy()
near = finer(far)
d, s, side = line_far(q, WAY)
k = np.arange(len(WAY))
path = at(near, np.clip(WAY, -NEAR / 2, NEAR / 2), NEAR)
run = np.abs(k[:, None] - k[None]) * .074                     # no cart goes up more than 8 in 100: halfway between the lowest and the highest line that keeps to it
path = ((path[None] - run).max(1) + (path[None] + run).min(1)) / 2
over = np.array([np.hypot(*(RIVER - w).T).min() for w in WAY]) - np.array([WIDE[np.hypot(*(RIVER - w).T).argmin()] for w in WAY])
bank_ = np.interp(over, [-2, 11, 24], [-.24, .72, 9.]) + 99 * (over > 24)             # it goes through the river, and there it is shallow
path = ndimage.gaussian_filter1d(np.minimum(path, (bank_[None] + run).min(1)), 5, mode='nearest')      # and it is down in time for the water
print('steepest', np.abs(np.diff(path)).max(), 'from', path.max(), 'to', path.min())
on, much = np.zeros_like(near), np.zeros_like(near)
for w, y in zip(WAY[::4], path[::4]):                          # every spot asks the whole way and the closest most: where it bends there would be a sharp fold inside the bend otherwise
    e = ((q[..., 0] - w[0]) ** 2 + (q[..., 1] - w[1]) ** 2 + 30.) ** -3
    on += y * e
    much += e
on /= much
near = near + (on - near) * step(12 + 2.2 * np.abs(on - near), 3, d) ** 1.3
dr2, sr2, _ = line_far(q, RIVER)
wr = np.interp(sr2, np.arange(len(RIVER)) * 2., WIDE)
near += (.42 * noise(q, 26, 51, 3) + .10 * noise(q, 6.5, 52, 3)) * step(1.2, 6, d) + .028 * noise(q, 1.7, 53, 2)
# hummocks the turf makes, and lumps of it by the water
near += .10 * np.clip(noise(q, 2.3, 54, 2, kind='lump'), 0, 1) * step(3, 8, d) * step(-.1, .3, noise(q, 40, 55, 2))
off = lambda a, long, seed: a * noise(np.stack([s, 0 * s], -1), long, seed, 2)
u = d * side                                                   # metres to the left or right of the way
lanes = [off(1.1, 60, 61), 3.1 + off(2.4, 90, 62) - 3.6 * step(20, 60, s) * step(110, 80, s), -3.4 + off(2.2, 70, 63) + 3.0 * step(150, 190, s) * step(250, 220, s)]      # carts do not all go in the same ruts here
much = [1., np.clip(.5 + 1.3 * noise(np.stack([s, 0 * s], -1), 80, 64, 2), 0, 1), np.clip(.35 + 1.5 * noise(np.stack([s, 0 * s], -1), 70, 65, 2), 0, 1)]
ruts = np.zeros_like(near)
for l, m in zip(lanes, much):
    e = np.abs(u - l)
    ruts = np.maximum(ruts, np.exp(-((e - .74) / .25) ** 2) * m)
near -= .075 * ruts
bed = step(wr + 5.5, wr - 1., dr2)
flat = step(46, 12, dr2 - wr) * (1 - step(12, 4, d))
near = near * (1 - flat) + np.minimum(near, .62 + .10 * noise(q, 9, 56, 3) + .016 * np.maximum(dr2 - wr, 0)) * flat
near = near * (1 - bed) + (-1.0 - .35 * noise(q, 7, 57, 3)) * bed
ford = step(9, 3, d) * step(wr + 32, wr + 20, dr2)
near = near * (1 - ford) + on * ford
k = rim(NEAR, 40.)
near = near * k + finer(far) * (1 - k)
far, near = join_tables(far, near)
say('near')

# what is drawn is flatter than the table, and grass, stones and feet stand on what is drawn
dist = np.maximum(np.hypot(x, z - 60) - 90, 40)
tol = .0050 * dist
tol = np.where((dr < 40), np.minimum(tol, .5), tol) * (1 + 1.2 * step(20, 90, red_))
real = near
near = land.ground_as_drawn(far, near, tol, np.where(dr2 < wr - 2, 1., np.clip(.022 + .0045 * np.maximum(d - 4, 0), .022, .34)))
say('triangles', land.tris['near'], land.tris['far'], 'off by', np.abs(near - real)[dr2 > wr + 4].max())

# ------------------------------------------------------------ stones, first where they stand: the grass has to know it
tors, tops_near, bare = things.tors(land, near, far, red_)
say('tors')

# ------------------------------------------------------------ what lies where
slope = lambda h, c: np.hypot(*np.gradient(h, c))
hollow = lambda h, w: np.clip((ndimage.gaussian_filter(h, w) - h) * 1., -9, 9)
wet_far = step(.4, 3.2, hollow(far, 9)) * .9 + step(150, 30, dr) * .85 + .35 * step(260, 60, da)
gz = np.gradient(far, CELL_FAR)[0]                             # over 0: it looks away from the noon sun
woods = step(.01, .09, -gz + .05 * noise(p, 120, 71, 3)) * step(.05, .22, noise(p, 380, 72, 3) + .10) * step(26, 52, far + 16 * noise(p, 130, 70, 3)) * step(-820, -900, z)
dw, sw, _ = line_far(p, WAY_ON)
u_far = noise(np.stack([sw, 0 * sw], -1), 240, 73, 2) * 9
track_far = np.maximum(np.exp(-((dw) / 3.2) ** 2), .8 * np.exp(-((dw - 9 - u_far) / 3.) ** 2)) * step(26, 40, dr)
feather = lambda p, h: np.clip(.5 + 1.5 * noise(p, 210, 74, 3) + .7 * noise(p, 60, 75, 3), 0, 1)
lies_far = np.dstack([np.maximum(track_far * .85, .75 * step(.55, .9, slope(far, CELL_FAR))),
                      np.clip(wet_far + .30 * noise(p, 90, 76, 3) - .10, 0, 1),
                      feather(p, far) * (1 - np.clip(wet_far, 0, 1)) * .8,
                      .62 * step(.25, .6, noise(p, 180, 77, 4)) * step(20, 60, far) * step(1.5, -1.5, hollow(far, 7)) + .5 * step(24, 14, dr) * step(-.1, .3, noise(p, 70, 78, 2))])
stripe = .5 + .5 * np.sin(far * 1.1 + 3 * noise(p, 160, 79, 2))
lies_far_2 = np.dstack([lava, np.maximum(step(-2, 14, red_ + 9 * noise(p, 26, 80, 3)) * (.62 + .3 * stripe), .6 * step(-260, -20, red_ + 160 * noise(p, 110, 81, 3)) * step(.15, .4, noise(p, 60, 82, 3))),
                        woods, step(20, 10, dr + 5 * noise(p, 40, 83, 2)) * step(-.15, .25, noise(p, 110, 84, 2))])
wet = finer(np.clip(wet_far, 0, 1))
bare_way = step(1.5, .9, np.min([np.abs(u - l) + 2 * (1 - m) for l, m in zip(lanes, much)], 0)) * .46
shingle = step(wr + 6.5 + 5 * noise(q, 22, 85, 2), wr + 1, dr2) * step(-.25, .2, noise(q, 55, 86, 2) + .5 * ford)
earth = np.clip(np.maximum(np.maximum(bare_way + .75 * ruts, .7 * bare), .8 * step(.62, .9, slope(near, CELL_NEAR))), 0, 1)
earth = np.clip(earth + .30 * noise(q, 2.4, 87, 3) * step(.05, .4, earth), 0, 1)
gravel = np.clip(.68 * step(.22, .5, noise(q, 48, 88, 4)) * step(20, 34, near) * (1 - wet) + .5 * bare * step(-.2, .3, noise(q, 5, 89, 2)), 0, 1)
green = np.clip(wet + .36 * noise(q, 30, 90, 3) + .25 * noise(q, 7, 91, 3) - .06, 0, 1) * step(-.5, .3, near)
silver = feather(q, near) * (1 - np.clip(wet, 0, 1)) * step(2.2, 5.5, d) * step(16, 40, dr2)
lies_near = np.dstack([earth, green, silver, gravel])
lies_near_2 = np.dstack([finer(lava), 0 * near, 0 * near, np.maximum(shingle, step(.45, .1, near) * step(20, 14, dr2)) * (.7 + .3 * noise(q, 6, 92, 2))])
land.picture('near_more.png', (np.clip(lies_near_2, 0, 1) * 255 + .5).astype(np.uint8))
land.picture('far_more.png', (np.clip(lies_far_2, 0, 1) * 255 + .5).astype(np.uint8))
say('stuffs')

TILES = {
    'turf': ('withered_grass', .62, .98, (.98, 1.0, .84), None, .9),
    'track': ('rocky_trail_02', .50, 1.22, (1.0, .98, .92), None, .7),
    'green': ('forrest_ground_01', .44, 1.02, (1.0, 1.0, .82), None, .8),
    'gravel': ('ground_gravelly-earth-grey', .5, 1.25, (1.0, 1.0, .98), None, .4),
    'basalt': ('rock_face_04', .45, .80, (.98, 1.0, 1.04), None, .5),
    'redearth': ('red_laterite_soil_stones', .95, 1.55, (1.08, .96, .80), None, .6),
    'pebbles': ('dry_river_pebbles', .45, .95, (1.0, .99, .95), None, .3),
    'granite': ('rock_boulder_dry', .55, 1.0, (1.03, .99, .93), None, .3),
    'lichen': ('moss_rock-lichen', 1.05, .92, (1.22, .92, .52), None, .2),
    'bark': ('bark_dark-rough', .5, .95, (1.03, .98, .90), None, 0.),
}
NAMES = tiles.pile(SCANS, TILES, land.file('tiles.png'), {'larches': things.crowns(4, (.150, .180, .105), (.255, .285, .150)), 'bunches': things.bunches(SCANS[0] + '/withered_grass')}, os.environ.get('LOOK'))
print(NAMES)
things.grass_picture(land)
things.tumbleweed(land)
things.larches(land, far, woods)
if 'plants' not in os.environ.get('SKIP', ''):
    elm = things.elm(land, near)
    things.shrubs(land, near, q, d, dr2, wr, wet, bare, tors)
    say('plants')

# ------------------------------------------------------------ the water
things.river(land, RIVER, WIDE)
top_far, top_near = far.copy(), real + ndimage.grey_opening(np.maximum(tops_near - near, 0), 2)      # over the true ground, not over the drawn one: its flat pieces would throw shade on themselves. And no single cell stands up alone: its shade is a blot with four corners
if 'plants' not in os.environ.get('SKIP', ''):
    stamp(top_near, real, NEAR, [elm['at']], [elm['tall']], [elm['wide']])
land.pictures(far, real, lies_far, lies_near, top_far, top_near)
say('shade')
steppe_sky.sky(land.file('puffs.png'))
land.png_import('puffs.png')
land.png_import('storm.png')
clouds.horizon(land.file('horizon.png'), [(.92, .10, 6, .8), (.75, .06, 7, .7)], 25, 1.0)
land.png_import('horizon.png')
land.told['water'] = 0.
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(near)
say('done')

"""The white salt flat: a dead level crust of plates from one edge of the world to the other, thin water on its low half that mirrors the sky, round holes
full of blue brine, an old reef with giant cactuses standing out of it like an island, and a fire mountain with a burnt side far behind.
Real place it was looked at from: the Salar de Uyuni in Bolivia with the island Incahuasi and the mountain Tunupa. No salt heaps: white cones with a point read as hoods."""
import json
import sys
import time

import numpy as np
from scipy import ndimage

import clouds
import landkit as kit
import salt_net
import salt_sky
import salt_stuffs
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, at, curve, finer, join_tables, line_far, noise, rain, rim, step, table

T = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True)
GREY = 'grey' in sys.argv                                      # only the shape of the land, nothing on it
land = Land('salt')

# ------------------------------------------------------------ the big shape: level as water, with a shore in the south and a mountain that stands alone
p = table(FAR)
x, z = p[..., 0], p[..., 1]


def shore(p):
    """metres inland from the shore, under 0 on the salt. The lake bends round towards the east"""
    x, z = p[..., 0], p[..., 1]
    return z - (206 + 34 * noise(p, 330, 3, 3) + 9 * noise(p, 60, 4, 3) - .00016 * np.maximum(x - 150, 0) ** 2 * step(150, 900, x) - .00002 * np.minimum(x + 200, 0) ** 2)


def dome(p, mid, wide, seed):
    """an island of old reef: 1 in its middle, 0 at its shore"""
    d = (p - np.array(mid)) / np.array(wide)
    r = np.hypot(d[..., 0], d[..., 1]) + .16 * noise(p, wide[0] * .8, seed, 3)
    return np.clip(1 - r, 0, 1)


inland = shore(p)
h = np.where(inland > 0, 7 * step(0, 90, inland) + 26 * step(60, 420, inland) + 95 * step(380, 1500, inland) + (22 * noise(p, 420, 6, 4) + 5 * noise(p, 90, 7, 3)) * step(60, 420, inland), 0)
warp = np.stack([x + 90 * noise(p, 520, 21, 3), z + 90 * noise(p, 520, 22, 3)], -1)
MOUNT = np.array([-760., -1500.])
d = warp - MOUNT
r = np.hypot(d[..., 0], d[..., 1])
ang = np.arctan2(d[..., 1], d[..., 0])
cone = 505 * np.exp(-np.hypot(r, 95) / 335) * (1 + .10 * np.cos(ang * 5 + 2 * noise(p, 500, 23, 2))) + 60 * step(900, 200, r)
for (ox, oz), wide, tall in (((-150, -20), 105, 92), ((55, -95), 80, 58), ((150, 60), 75, 40)):      # what is left standing of its rim: summits of different heights
    cone = cone + tall * np.exp(-(np.hypot(d[..., 0] - ox, d[..., 1] - oz) / wide) ** 1.4)
wound = np.exp(-(((ang - 1.0 + np.pi) % (2 * np.pi) - np.pi) / .66) ** 2) * step(-40, 90, r) * step(720, 300, r)      # its side towards us fell in long ago: a wide red bowl
cone = cone - 150 * wound * np.exp(-((r - 150) / 170) ** 2) + 46 * noise(p, 120, 24, 4, kind='crest') * step(150, 330, cone)
ribs = noise(np.stack([ang * 6.5, r / 900], -1), 1., 25, 4, .55, kind='crest')
cone = (cone - 34 * (1 - ribs) * step(20, 160, cone)) - 34
h = np.maximum(h, np.maximum(cone, 0))
for (cx, cz), wide, tall, seed in (((1620, -900), (520, 300), 120, 31), ((1900, 60), (420, 360), 95, 32), ((560, -1180), (92, 52), 17, 33), ((-1330, 380), (130, 70), 22, 34), ((980, -520), (70, 44), 12, 35)):
    k = dome(p, (cx, cz), wide, seed)
    h = np.maximum(h, tall * k ** .75 * (.72 + .5 * noise(p, wide[0] * .4, seed + 10, 4, kind='crest')) * step(0, .05, k))
hard = np.where(h < .05, 1., 0.)
h = rain(h, CELL_FAR, 60000 if GREY else 260000, hard, 3, carries=2.2, bites=.26, steps=70)
h = np.where(hard > 0, 0, np.maximum(h, 0))
far = ndimage.gaussian_filter(h, .7)
far = np.where(hard > 0, 0, far)
say('far', far.max())

# ------------------------------------------------------------ the ground one walks on
q = table(NEAR)
WAY = curve([(46, 262), (38, 224), (18, 182), (6, 140), (-4, 96), (-6, 52), (-16, 12), (-42, -40), (-86, -110), (-150, -196), (-196, -262)], 1.)
d_way, s_way, side = line_far(q, WAY)
in_ = shore(q)
near = finer(far)
near = np.where(in_ > 0, near + (.55 * noise(q, 26, 41, 3) + .9 * noise(q, 70, 42, 2)) * step(6, 60, in_) + .03 * noise(q, 5, 43, 2) * step(2, 20, in_), 0)
near = np.where(in_ > 0, np.maximum(near * (1 - .75 * step(9, 2, d_way)) + ndimage.gaussian_filter(near, 12) * .75 * step(9, 2, d_way), .012 * in_), 0)
ISLE = np.array([116., -92.])


def island(p, grow=0.):
    """two humps of old reef that grew together, the farther one lower: up to 1 inside, 0 at the shore, less outside"""
    bay = .20 * noise(p, 46, 51, 4) + .06 * noise(p, 11, 56, 2)
    a, b, c = (1 - np.hypot((p[..., 0] - mx) / (rx + grow), (p[..., 1] - mz) / (rz + grow)) for mx, mz, rx, rz in ((106, -89, 52, 36), (161, -109, 42, 27), (134, -100, 40, 19)))
    return kit.smax(kit.smax(a, .72 * b, .12), .55 * c, .12) - bay


edge = island(q)
isle = np.clip(edge, 0, 1)
benches = lambda y: y + .62 * np.sin(y * 2 * np.pi / 5.2 + 2.2 * noise(q, 30, 57, 2)) * step(1.5, 5, y) * step(-.1, .3, noise(q, 24, 58, 2))      # the old lake has cut steps into it, here and there
high = 24 * isle ** .86 * (.80 + .36 * noise(q, 30, 52, 3) + .24 * noise(q, 12, 53, 3))
high = benches(np.maximum(high - .5, 0))
high += (.5 * noise(q, 4.5, 54, 3) + .22 * noise(q, 1.6, 55, 2)) * step(.5, 3, high)
PATH = curve([(66, -58), (74, -70), (84, -77), (95, -79), (106, -78), (116, -80), (123, -86.5), (119, -95), (114.5, -102)], 1.)      # up the island, through the arch, to a place with the whole flat in front of it
d_path, s_path, _ = line_far(q, PATH)
soft = ndimage.gaussian_filter(high, 5)
high = np.maximum(high * (1 - step(3.6, 1.2, d_path)) + (soft - .15) * step(3.6, 1.2, d_path), 0) * step(0, .03, isle)
near = np.maximum(near, high)
k = rim()
near = near * k + finer(far) * (1 - k)
near[near < .006] = 0
far, near = join_tables(far, near)
say('near', high.max())

# ------------------------------------------------------------ how low the crust lies (there the water stands first), and what else lies on it


def low(p):
    x, z = p[..., 0], p[..., 1]
    west = step(58, -74, x + .22 * z)
    o = .16 + .60 * west + .20 * noise(p, 150, 61, 3) + .10 * noise(p, 40, 62, 2) + .07 * noise(p, 13, 63, 2)
    o += .16 * noise(p, 900, 64, 2) * step(300, 900, np.hypot(x, z)) - .30 * step(700, 1500, x)
    o -= .45 * step(-60, 8, shore(p)) + .10 * step(26, 6, np.hypot(x + 14, z - 34))
    return np.clip(o, .02, 1)


def sand(p, d):
    return np.clip(step(-26, 16, d + 9 * noise(p, 34, 65, 3) + 4 * noise(p, 9, 66, 2)), 0, 1)


low_far, low_near = low(p), low(q) - .34 * step(-.26, .02, edge)
vol = step(.2, 9, far + 3 * noise(p, 60, 67, 3)) * step(10, -30, inland)
red = np.clip(wound * 1.5 - .12 + .6 * noise(p, 120, 68, 4) * step(.03, .3, wound) + .9 * step(225, 290, far + 40 * noise(p, 90, 69, 3)), 0, 1)
lies_far = np.dstack([low_far, sand(p, inland), vol, red])
reef = np.clip(step(-.02, .035, isle + .012 * noise(q, 3, 70, 2)) * 1.0, 0, 1) * step(.0, .25, near)
trail = d_way * side
trail = np.where((edge > -.06) & (d_path < 4.99), d_path, trail)      # on the island: the foot path
lies_near = np.dstack([np.clip(low_near, .02, 1), sand(q, in_), reef, np.clip(trail / 5 * .5 + .5, 0, 1)])
say('what lies where')

# ------------------------------------------------------------ the holes full of brine, from above
c = (np.arange(256) + .5) / 128 - 1
hx, hz = np.meshgrid(c, c)
hq = np.stack([hx, hz], -1)
hr = np.hypot(hx, hz) + .10 * noise(hq, .9, 81, 3) + .035 * noise(hq, .22, 82, 2)
deep = step(.62, .30, hr) ** .8 * .92 + .08 * step(.64, .60, hr)
deep = np.where(hr < .64, deep, 0)
swell = np.exp(-((hr - .70) / .060) ** 2) * (.8 + .35 * noise(hq, .13, 83, 3)) + .35 * np.exp(-((hr - .80) / .09) ** 2)
land.picture('holes.png', (np.clip(np.dstack([deep, swell, 0 * deep]), 0, 1) * 255 + .5).astype(np.uint8))
POOLS = [(-31., 86., 3.4, .3), (-40.5, 92.5, 2.1, 2.1), (-36.5, 79.5, 1.5, 4.0), (-24., 97., 1.2, 5.2), (29., 8., 2.6, 1.2)]
salt_net.save(land.file('net.png'))
land.png_import('net.png', True)
say('holes and plates')
json.dump(dict(pools=POOLS), open(land.file('salt.json'), 'w'))

top_near, top_far, dark = near.copy(), far.copy(), 1.
if not GREY:
    import salt_things
    top_near, dark = salt_things.put(land, near, far, isle, edge, d_way, d_path, in_, PATH, ISLE, low_near, say)

# ------------------------------------------------------------ and write it all
away = np.maximum(np.hypot(x, z) - 60, 40)
land.ground(far, near, .0062 * away * np.where(z > 420, 2., 1), np.clip(.07 + .012 * np.maximum(np.minimum(d_way, d_path) - 4, 0), .07, .50))
say('triangles', land.tris['near'], land.tris['far'])
land.pictures(far, near, lies_far, lies_near, top_far, top_near, dark_near=dark)
say('shade')
salt_stuffs.tiles(land)
salt_sky.sky(land.file('puffs.png'))
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.96, .050, 7, .75), (.84, .034, 9, .6)], 27, .62)
land.png_import('horizon.png')
clouds.drifting(kit.os.path.join(land.where, '../drifting.png'))
land.told['water'] = 0.
for name, (a, b) in dict(way=(38, 224), camp=(-14, 34), water=(-58, 20), pools=(-31, 86), isle=(78, -70), top=(118, -92)).items():
    land.told['spots'][name] = [a, float(at(near, np.array([[a, b]], float), NEAR)[0]), b]
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(near, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(near)
say('done')

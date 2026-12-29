"""The black volcanic land: a lava field under grey moss that breaks off over a basin of black sand, with blue springs in rims of white stone, a geyser, mud that boils,
a wall of basalt columns with a waterfall, and far out on the plain a mountain that is green from top to bottom, with coloured hills and a glacier behind it.
Real places it was looked at from, all in Iceland: Eldhraun, Hveravellir, Strokkur, Svartifoss, Landmannalaugar, Maelifell."""
import hashlib
import os
import pickle
import sys
import time

import numpy as np
from scipy import ndimage

import clouds
import landkit as kit
import volcanic_shape as shape
import volcanic_stuffs
import volcanic_things as things
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, NEAR, N, at, few, line_far, noise, slope_picture, sky_seen, stamp, step, strew, table, unit
from volcanic_shape import BATH, BROOK, CELL_SPRING, FALL, GEYSER, HISS, LEVEL, MAIN, MID, MUD, SMALL, SPRING, TRACK, WARM, WAY

T = time.time()
say = lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True)
land = Land('volcanic')
if not os.path.exists(land.file('tiles.png')) or 'tiles' in sys.argv:
    volcanic_stuffs.pile(land.where)


def kept():
    """the shape of the land, from the last time if nothing that makes it has changed: half of the time goes into it"""
    here = os.path.dirname(os.path.abspath(__file__))
    h = hashlib.sha1(b''.join(open(os.path.join(here, f_), 'rb').read() for f_ in ('volcanic_shape.py', 'landkit.py'))).hexdigest()[:16]
    f_ = os.path.join(os.environ.get('LANDS_CACHE', '/tmp/lands_cache'), 'volcanic_%s.pkl' % h)
    if not os.path.exists(f_):
        os.makedirs(os.path.dirname(f_), exist_ok=True)
        pickle.dump(shape.build(say), open(f_ + '.tmp', 'wb'), -1)
        os.replace(f_ + '.tmp', f_)
    return pickle.load(open(f_, 'rb'))


o = kept()
far, near, true, spring, sh, made = o['far'], o['near'], o['true'], o['spring'], o['sh'], o['made']
q, p, P = table(NEAR), MID + table(SPRING), table(FAR)
slope = lambda h, c: np.hypot(*np.gradient(h, c))
A, B = o['box']
fine = lambda a: ndimage.map_coordinates(a, [(p[..., 1] / NEAR + .5) * (N - 1), (p[..., 0] / NEAR + .5) * (N - 1)], order=1, mode='nearest')
coarse = lambda a, rest: (lambda out: (out.__setitem__((slice(B, B + 257), slice(A, A + 257)), a[::4, ::4]), out)[1])(np.full((N, N), float(rest)))


HUT, HUT_YAW = np.array([-80., 93.]), np.pi - .30               # its front looks out over the springs


def round_hut(p):
    """metres from its walls, and how far to the side and how far before its front a place lies"""
    d = p - HUT
    u, w = d[..., 0] * np.cos(HUT_YAW) - d[..., 1] * np.sin(HUT_YAW), d[..., 0] * np.sin(HUT_YAW) + d[..., 1] * np.cos(HUT_YAW)
    return np.maximum(np.abs(u) - 2.95, np.abs(w + .55) - 3.2), u, w


# ------------------------------------------------------------ what lies where
def cover(p, h, cell, t, s, dw, dt, wet, wd, white, hot, clay, runs):
    """moss, sand, stone and water for a table of places. wet: brook, warm stream and river; runs: the springs' runnels; hot: metres from the hot water"""
    x, z = p[..., 0], p[..., 1]
    c = shape.on_cliff(s)
    lump = h - ndimage.gaussian_filter(h, 2.2 / cell)
    sl = slope(h, cell)
    n1, n2, n3 = noise(p, 26, 401, 4), noise(p, 7, 402, 3), noise(p, 2.2, 403, 2)
    road = np.clip(step(2.3, 1.2, dw) * .86 + .35 * step(5.5, 2., dw), 0, 1)
    road = np.maximum(road, step(1.7, .8, dt) * .66)
    inside = step(-1, 5, t)
    grey = inside * np.clip(.80 + .5 * n1 + 1.3 * lump + .25 * n3, 0, 1) * step(3.0, 6.5, dw + n2)
    hum = step(.16, .42, noise(p, 34, 404, 3) + .45 * step(-30, -8, t) + .25 * step(60, 130, z) - .30 * step(-60, -170, z)) * step(.02, .3, n2 + .5 * lump)      # hummocks of moss on the sand
    grey = np.maximum(grey, hum * step(4, 9, dw) * step(3, 6, dt) * (1 - inside) * .9)
    wall, u_, w_ = round_hut(p)                                 # moss and grass come up to its walls, and stay away from its door
    grey = np.maximum(grey, step(6.5, 2.0, wall + 3.5 * n2) * (1 - step(1.9, 1.1, np.abs(u_ + .3) + .5 * n3) * step(0, 1, w_)) * .95)
    stream = np.minimum(wd['warm'], wd['brook'])
    bright = np.exp(-(np.maximum(stream - .2 + 1.2 * n3, 0) / np.maximum(1.5 + 5.0 * n2 + 2.6 * n1, .15)) ** 2) * step(-.1, .5, stream + .4 * n3) * step(-.05, .30, n1 + .9 * n2 + .10)      # never a band of one width along the water
    warmth = np.exp(-((hot + 2.4 * n2 + 1.6 * n3 - 2.6) / 1.4) ** 2) * step(-.05, .40, noise(p, 9, 408, 3) + .5 * n1 + .10)
    bright = np.maximum(bright, warmth * .95)
    bright = np.maximum(bright, c * step(-9, -3, t) * step(.8, -.5, t) * step(-.1, .35, n2 + .2) * .9)
    bright = np.maximum(bright, inside * step(.30, .50, n1 + .35 * n2) * .62)      # wet hollows of the lava field
    lava = np.clip(step(-11, -3, t + 3 * n2) * step(7, 2, t) * (.92 + .5 * n3), 0, 1) * (1 - c * .3)
    lava = np.maximum(lava, inside * step(-.10, -.55, lump * 1.5 + .2 * n2))
    lava = np.maximum(lava, .9 * step(.40, .56, noise(p, 12, 405, 3) + .25 * n2) * (1 - inside))
    if cell < .2:                                              # towards the rim of the fine table steep ground is lava, as it is beyond it
        lava = np.maximum(lava, .95 * step(42, 54, np.abs(p - MID).max(-1)) * step(.80, 1.2, slope(ndimage.gaussian_filter(h, 2), cell)))
    cold = step(178, 235, z + 20 * n1) * step(-.5, .2, n2 + .6 * step(215, 250, z)) * .95
    cold = np.maximum(cold, step(-190, -250, z + 24 * n1) * step(-.35, .3, n2) * .85)
    cold = np.maximum(cold, .55 * step(.25, .5, noise(p, 19, 406, 3)) * (1 - inside))
    w = np.maximum(wet * .9, .42 * np.exp(-(np.maximum(stream, 0) / 2.2) ** 2) * (stream < 50))
    w = np.maximum(w, runs * .88)
    w = np.maximum(w, .45 * np.exp(-(hot / 1.2) ** 2))
    w = np.maximum(w, .40 * o_delta(p))
    white = step(.10, .85, white + (.34 * n2 + .22 * n3 + .5 * n1) * step(1.0, .55, white * (1 - .3 * n1)))
    algae = np.clip(step(2.2, .4, hot + 2.6 * n2 + 1.4 * n3) * .92, 0, 1) * (1 - step(.5, .9, white) * .45) * step(-.30, .15, noise(p, 5.5, 409, 3) + .12)
    algae = np.maximum(algae, step(.12, .42, white) * step(.98, .55, white) * step(-.1, .3, n2 + .5 * n3) * .85)      # a rust seam where the white ends
    algae = np.maximum(algae * (1 - clay), step(.1, .5, clay) * step(.18, .42, n2 + .4 * n3) * .62)
    keep = 1 - road
    lies = np.dstack([grey * (1 - bright * .8) * (1 - np.clip(white * 1.4 + clay, 0, 1)), bright * step(2.0, 3.6, dw) * (1 - step(.35, .8, white)), lava * keep * (1 - white) * step(2.5, 5, dw), road * (1 - step(.4, .7, wet))])
    here = np.abs(p - MID).max(-1)                             # in the fine table round the springs the seventh stuff is grey mud instead of cold gravel
    seventh = clay if cell < .2 else cold * (1 - white) * step(.2, .6, keep + .25) * step(64, 74, here)
    more = np.dstack([white * keep, algae * keep * step(-.1, .4, 1 - road), seventh, np.clip(w, 0, 1)])
    return lies, more


_delta = o['delta']
o_delta = lambda p: ndimage.map_coordinates(_delta, [(p[..., 1] / NEAR + .5) * (N - 1), (p[..., 0] / NEAR + .5) * (N - 1)], order=1, mode='nearest') * step(.05, .4, noise(p, 16, 407, 3) + .15)
none = np.zeros((N, N))
w0, h0 = coarse(made['white'], 0), coarse(made['hot'], 99)
lies_near, more_near = cover(q, true, CELL_NEAR, o['t'], o['s'], o['dw'], o['dt'], o['wet'], o['wd'], w0, h0, coarse(made['clay'], 0), coarse(made['wet'], 0))
lies_spring, more_spring = cover(p, spring, CELL_SPRING, fine(o['t']), fine(o['s']), fine(o['dw']), fine(o['dt']), fine(o['wet']), {k: fine(v) for k, v in o['wd'].items()}, made['white'], made['hot'], made['clay'], made['wet'])
x, z = P[..., 0], P[..., 1]
sf = slope(ndimage.gaussian_filter(far, .7), CELL_FAR)
lane = far - ndimage.gaussian_filter(far, 7)
n1, n2 = noise(P, 170, 411, 4), noise(P, 46, 412, 3)
moss_far = sh['green'] * np.clip(1.02 - 1.0 * step(-1.2, -4.0, lane + 1.6 * n2) - .7 * step(1.05, 1.45, sf + .3 * n2), 0, 1)
lava_far = step(0, 14, sh['t']) * (1 - sh['green']) * (1 - .75 * step(215, 300, z + 40 * n1))
grey_far = lava_far * np.clip(.78 + .5 * n1 + .3 * n2, 0, 1) * (1 - sh['ochre']) * step(170, 70, far)
side_moss = sh['dark'] * step(210, 60, far + 70 * n1) * step(-.1, .25, n2 + .25 * n1 + .05 * lane)
snow_far = np.clip(sh['ice'] + np.maximum(sh['ochre'], sh['dark']) * step(210, 330, far + 60 * n1) * step(1.5, -2.5, lane + 3.0 * n2) + step(520, 1100, z + 120 * n1) * step(.05, .3, n2 - .06 * lane + .4 * step(700, 1500, z)), 0, 1)
lies_far = np.dstack([np.maximum(grey_far, side_moss * .8), moss_far, np.maximum(sh['dark'] * .9, .8 * step(.2, .45, n2) * lava_far), snow_far])
more_far = np.dstack([sh['ochre'], none, .92 * step(190, 250, z + 24 * n1) * step(-.45, .15, n2 + .4 * step(240, 520, z)) + .5 * step(.2, .5, n1) * (1 - lava_far), sh['wet'] * .92])
a_ = int((MID[0] - SPRING / 2 + NEAR / 2) / CELL_NEAR)
say('stuffs')

# ------------------------------------------------------------ what stands there
g = np.random.default_rng(7)
top_near = true.copy()
cells = things.columns(land, true)
stamp(top_near, true, NEAR, cells[:, :2], np.maximum(cells[:, 2] - at(true, cells[:, :2], NEAR), 0), np.full(len(cells), 2.4))
say('columns', len(cells), sum(v for k, v in land.tris.items() if k.startswith('columns')))
things.prisms(land)
things.blocks(land)
things.plants(land)
things.planks(land)
say('things')
t_at, s_at, dw_at, dt_at = (lambda xz, a=a: at(a, xz, NEAR) for a in (o['t'], o['s'], o['dw'], o['dt']))
feet = lambda xz, down=0.: np.column_stack([xz[:, 0], at(true, xz, NEAR) - down, xz[:, 1]])
sunk = coarse(made['white'], 0) + coarse(made['clay'], 0)
free_ = step(3.4, 5.5, o['dw']) * step(2.6, 4, o['dt']) * (1 - step(.02, .1, sunk)) * step(.4, 1.6, np.minimum(o['wd']['warm'], o['wd']['brook'])) * (coarse(made['hot'], 99) > 1.4) * (coarse(made['level'], -99) < -50)
yard, u_, w_ = round_hut(q)
bath = np.hypot(*(q - BATH).T).T
free_ *= step(.10, .35, yard) * (1 - step(1.8, 1.2, np.abs(u_ + .3)) * step(0, 1, w_) * step(9, 7, w_)) * step(6.2, 7.2, bath)
# plank ways: from the road past the springs to the great pool, and on to the hut
PLANKS = kit.curve([(47, -3), (36, 6), (28, 19.5), (20.5, 29), (17.5, 41), (8, 52), (0, 58.5), (-.5, 70), (-8, 80), (-24, 84.5), (-44, 85), (-62, 84), (-72, 85)], 2.0)
free_ *= step(1.3, 2.2, line_far(q, PLANKS)[0])
deck = np.stack([MAIN + 15.6 * np.array([np.cos(a), np.sin(a)]) for a in (-.24, -.12, 0., .12)])
hot_ = coarse(made['hot'], 99)
c_ = shape.on_cliff(o['s'])
# blocks along the lava's edge, lumps of it out on the sand
edge = np.exp(-((o['t'] + 3.2) / 4.2) ** 2) * (1 - c_)
want = np.clip(edge * .50 + .030 * step(-60, -10, o['t']) + .006 + .08 * step(3, 6, o['t']) * step(30, 8, o['dw']), 0, 1) * free_
bl = strew(NEAR, 1.7 + 1.8 * (1 - step(.1, .6, edge)), want, 21, 1.6)
bl = bl[np.abs(bl).max(1) < 250]
kb = g.choice(3, len(bl))
sb = np.clip(g.lognormal(-.30, .52, len(bl)), .30, 2.6) * (.62 + .75 * at(step(.1, .6, edge), bl, NEAR))
for i in range(3):
    m = kb == i
    for far_, k_ in ((260, sb >= .62), (85, sb < .62)):
        n_ = m & k_
        land.crowd('blocks%d_%d' % (i, far_), feet(bl[n_], .10 + .14 * sb[n_]), [['block%d_0' % i], ['block%d_1' % i], ['block%d_2' % i]], [9, 26, far_], sb[n_], seed=50 + i, cell=24)
stamp(top_near, true, NEAR, bl, sb * .9, sb * 1.9)
# the front itself: wherever the ground is steep it is heaps of rubble, one leaning on the other
steep_ = slope(ndimage.gaussian_filter(true, 3), CELL_NEAR)
want = step(.26, .46, steep_) * step(4.2, 5.2, o['dw']) * step(4.5, 5.5, o['dt']) * step(9, 10.5, bath) * step(4.4, 5.5, yard) * (1 - step(.1, .3, c_)) * (1 - step(.02, .1, sunk)) * step(-38, -28, o['t']) * step(3.2, 1.8, o['t'])
want *= np.abs(q).max(-1) < 246
ru = strew(NEAR, 3.7, want, 24, 3.1)
kr = g.choice(3, len(ru))
sr = g.uniform(.70, 1.12, len(ru)) * (.34 + .66 * step(4.4, 11, dw_at(ru)))      # small ones by the way, so that none reaches into it
for i in range(3):
    m = kr == i
    land.crowd('rubble%d' % i, feet(ru[m], .25 * sr[m]), [['rubble%d_0' % i], ['rubble%d_1' % i], ['rubble%d_2' % i]], [11, 32, 420], sr[m], seed=54 + i, cell=24)
stamp(top_near, true, NEAR, ru, sr * 1.0, sr * 3.0)
# small stones that the wheels have pushed aside, along both edges of the way
kerb = strew(NEAR, 1.5, np.exp(-((o['dw'] - 3.1) / .45) ** 2) * step(-.15, .35, noise(q, 18, 422, 2)) * .5 * (1 - step(.02, .1, sunk)) * (o['wet'] < .1), 25, 1.)
kerb = kerb[np.abs(kerb).max(1) < 250]
kk_ = g.choice(3, len(kerb))
for i in range(3):
    m = kk_ == i
    land.crowd('kerb%d' % i, feet(kerb[m], .04), [['block%d_1' % i], ['block%d_2' % i]], [9, 46], g.uniform(.13, .30, m.sum()), seed=57 + i, cell=24)
# cushions of moss over the lava field, thick near the way
want = step(1.5, 5, o['t']) * step(0, .25, lies_near[..., 0] - .25) * (.35 + .65 * step(-.2, .3, noise(q, 15, 421, 2))) * free_ * (1 - c_ * step(9, 5, o['t'])) * step(120, 60, o['dw'])
want = np.maximum(want, .55 * step(.55, .8, lies_near[..., 0]) * (o['t'] < -1) * free_ * step(90, 50, np.minimum(o['dw'], yard * 3)))
pl = strew(NEAR, 1.35 + 2.6 * step(14, 60, o['dw']), want, 22, 1.2)
pl = pl[(np.abs(pl).max(1) < 250) & (np.linalg.norm(pl[:, None] - bl[None], axis=-1).min(1) > .9)]
kp = g.choice(3, len(pl))
sp = np.clip(g.lognormal(-.45, .34, len(pl)), .34, 1.25) * (.85 + .45 * step(20, 60, dw_at(pl)))
bright_ = np.where(g.random(len(pl)) < .5 * at(lies_near[..., 1], pl, NEAR), 1., 0.)
for i in range(3):
    m = kp == i
    land.crowd('pillows%d' % i, feet(pl[m], .24 * sp[m]), [['pillow%d_0' % i], ['pillow%d_1' % i], ['pillow%d_2' % i]], [6, 13, 58], sp[m], seed=60 + i, cell=16, squash=g.uniform(.75, 1.15, m.sum()))
stamp(top_near, true, NEAR, pl, sp * .55, sp * 1.8)
# broken columns under the cliff
want = c_ * np.exp(-((o['t'] + 7.5) / 3.2) ** 2) * .8 * free_
pr = strew(NEAR, 2.6, want, 23, 2.)
kp_ = g.choice(2, len(pr))
for i in range(2):
    m = kp_ == i
    land.crowd('prisms%d' % i, feet(pr[m], .22), [['prism%d' % i]], [130], g.uniform(.8, 1.25, m.sum()), seed=70 + i, cell=32, lean=g.normal(0, .14, (m.sum(), 2)))
stamp(top_near, true, NEAR, pr, np.full(len(pr), .8), np.full(len(pr), 1.6))
# plants: each where it would really stand
stream = np.minimum(o['wd']['warm'], o['wd']['brook'])
wetland = np.clip(.5 * step(4.5, 1.5, yard) + np.exp(-((stream - 3) / 3.5) ** 2) + np.exp(-((hot_ - 4.6) / 2.) ** 2) + .8 * _delta, 0, 1)
nn = lambda s_, l=14: step(-.05, .3, noise(q, l, s_, 3))
KINDS = [('hutgrass', step(1.1, .5, yard) * step(.1, .3, yard) * .9, .55, (.8, 1.3), 30), ('cotton', wetland * nn(431, 11) * .75, 1.0, (.75, 1.25), 28), ('sedge', np.clip(wetland * 1.1 + .25 * lies_near[..., 1], 0, 1) * nn(432, 9), .85, (.7, 1.25), 22),
         ('straw', np.clip(step(-150, -235, q[..., 1]) * .8 + .10 + .3 * step(-20, 0, o['t']) * nn(439, 20), 0, 1) * nn(433, 17) * .55, 1.05, (.65, 1.2), 20),
         ('willow', (.12 * step(-14, -3, o['t']) + .30 * wetland * nn(434, 21) + .10 * step(4, 10, o['t'])) * step(.02, .2, noise(q, 30, 435, 2)), 3.2, (.6, 1.2), 44),
         ('birch', (.14 * step(2, 9, o['t']) + .06) * step(.05, .25, noise(q, 34, 436, 2)), 3.4, (.6, 1.15), 44),
         ('pink', .60 * nn(437, 9) * step(.10, .32, noise(q, 23, 438, 2)), 1.0, (.6, 1.4), 30),
         ('thyme', .50 * nn(440, 8) * step(.14, .34, noise(q, 27, 441, 2)), 1.1, (.7, 1.5), 30)]
taken = [bl, pl[np.linalg.norm(pl, axis=1) < 1e9]]
rocky = np.zeros((N, N))
stamp(rocky, none, NEAR, bl, np.ones(len(bl)), sb * 1.6)
stamp(rocky, none, NEAR, pl, np.ones(len(pl)), sp * 1.5)
for i, (name, want, gap, (lo, hi), until) in enumerate(KINDS):
    f = strew(NEAR, gap, np.clip(want * free_ * (rocky < .05) * step(75, 40, o['dw']), 0, 1), 30 + i, 1.3)
    f = f[np.abs(f).max(1) < 250]
    land.crowd(name + 's', feet(f), [['sedge' if name == 'hutgrass' else name]], [until], g.uniform(lo, hi, len(f)), seed=80 + i, cell=16)
    print('   ', name, len(f), end='')
print()
say(len(bl), 'blocks', len(pl), 'pillows', len(pr), 'prisms')
# nothing may reach into the way (2 m to each side), the plank way or the walls
for name, xz, wide_ in (('blocks', bl, sb * 1.35), ('pillows', pl, sp * 1.35), ('rubble', ru, sr * 3.3), ('prisms', pr, np.full(len(pr), 1.9))):
    room = np.stack([dw_at(xz) - 2.0, line_far(xz, PLANKS)[0] - .7, round_hut(xz)[0] + .15], 1).min(1) - wide_
    if room.min() < 0:
        print('REACHES INTO THE WAY:', name, (room < 0).sum(), 'at', xz[room.argmin()].round(1).tolist(), 'by', round(-room.min(), 2))

# ------------------------------------------------------------ planks, hut, the bathing pool
seat = []
def lay(points, wide=1.):
    """plank sections along a line, each resting on the highest ground under it"""
    for a, b in zip(points[:-1], points[1:]):
        k = np.linspace(-.1, 1.1, 9)[:, None]
        e = unit(b - a)
        ground_ = [max(at(true, (c + u * np.array([-e[1], e[0]]))[None], NEAR)[0] for u in (-.6, 0, .6)) for c in (a, b)]
        seat.append([(a + b) / 2, np.arctan2(-e[1], e[0]), ground_])
lay(PLANKS)
ends = ndimage.maximum_filter1d(np.array([s[2][0] for s in seat] + [seat[-1][2][1]]), 2)
ends = np.maximum(ndimage.gaussian_filter1d(ends, 1.1, mode='nearest'), np.array([s[2][0] for s in seat] + [seat[-1][2][1]])) + .17
mid_ = np.array([s[0] for s in seat])
yaw_ = np.array([s[1] for s in seat])
g0, g1 = ends[:-1], ends[1:]
long_ = np.linalg.norm(np.diff(PLANKS, axis=0), axis=1)
kd = np.arange(len(seat)) % 3
for i in range(3):
    m = kd == i
    land.crowd('planks%d' % i, np.column_stack([mid_[m, 0], (g0 + g1)[m] / 2, mid_[m, 1]]), [['plank%d_0' % i], ['plank%d_1' % i]], [30, 260], long_[m] / 2, yaw_[m], seed=90 + i, cell=24, rise=((g1 - g0) / 2)[m])
# a small deck to sit on at the great pool's rim
da = -.30 + np.arange(4) * .125
dm = MAIN + 15.3 * np.stack([np.cos(da), np.sin(da)], 1)
dy = max(at(true, dm + d_, NEAR).max() for d_ in (np.array([0, 0.]), np.array([.8, 0]), np.array([-.8, 0]))) + .14
land.crowd('deck', np.column_stack([dm[:, 0], np.full(4, dy), dm[:, 1]]), [['plank1_0'], ['plank1_1']], [30, 260], 1., -da + 0 * da, seed=94, cell=24)
f0, f1, WIN, CHIM = things.hut(land)
hy = float(at(true, (HUT + np.array([np.sin(HUT_YAW), np.cos(HUT_YAW)]) * 2.4)[None], NEAR)[0])
land.crowd('hut', np.array([[HUT[0], hy, HUT[1]]]), [['hut' + k for k in f0], ['hut' + k for k in f1]], [26, 900], 1., HUT_YAW, seed=95, cell=0)
turn = lambda v: np.array([HUT[0] + np.cos(HUT_YAW) * v[0] + np.sin(HUT_YAW) * v[2], hy + v[1], HUT[1] - np.sin(HUT_YAW) * v[0] + np.cos(HUT_YAW) * v[2]])
WIN, CHIM = turn(WIN), turn(CHIM)
stamp(top_near, true, NEAR, np.array([HUT]), np.array([3.0]), np.array([7.0]))
a = np.arange(19) / 19 * 2 * np.pi + g.normal(0, .05, 19)
a = a[np.abs(np.angle(np.exp(1j * (a - 1.15)))) > .42]            # open towards the hut
d_ = np.linspace(2, 8, 241)
away = np.stack([np.cos(a), np.sin(a)], 1)
far_ = np.array([d_[np.argmax(at(o['bath_rim'], BATH + d_[:, None] * e, NEAR) > .55)] for e in away])      # along the crooked rim, not on a circle
ring = BATH + (far_ + g.normal(0, .10, len(a)))[:, None] * away
land.crowd('bath_stones', feet(ring, .12), [['block2_0'], ['block2_1']], [20, 260], g.uniform(.42, .70, len(a)), seed=96, cell=24)
say('made by hand')

# ------------------------------------------------------------ water
V, C, TT, k0 = [], [], [], 0
def add(vt, col):
    global k0
    if len(vt[0]):
        V.append(vt[0]); TT.append(vt[1] + k0); C.append(np.tile(col, (len(vt[0]), 1)))
        k0 += len(vt[0])
hue = lambda k, moves, luck=.5: np.array([k / 8 + .001, moves, luck, 1.])
def pool(level, c, reach, among=True):
    """the water that stands at this height round c"""
    m = (spring < level) & (np.hypot(*(p - np.asarray(c)).T).T < reach) & among
    lab, n = ndimage.label(m)
    i = lab[tuple(np.argmin(np.hypot(*(p - np.asarray(c)).T).T) // N ** np.array([1, 0]) % N)]
    return lab == i
add(things.skins(pool(LEVEL, MAIN, 18), LEVEL, SPRING, MID), hue(0, 1.))
for i, (name, (c, rad, up, dp, kind)) in enumerate(SMALL.items()):
    l = float(at(made['floor'], (np.array(c) - MID)[None], SPRING)[0]) + up
    assert abs(at(spring, (np.array(c) - MID)[None], SPRING)[0] - (l - dp - .08)) < .3, name      # the hole is really there
    add(things.skins(pool(l, c, rad * 1.6, shape.round_(p, c, rad, 80 + 3 * i, .14) < 1.05), l, SPRING, MID), hue(kind, .8, g.random()))
lev = made['level']
for v in np.unique(np.round(lev[lev > 0], 3)):
    m = (np.abs(lev - v) < .01) & (spring < v + .015)
    m = ndimage.binary_opening(m, iterations=2)
    add(things.skins(m, float(v), SPRING, MID, 2), hue(0, .1, g.random()))
say('pools', sum(map(len, TT)))
land.shape('pools', np.concatenate(V), np.tile(things.UP, (k0, 1)), np.concatenate(TT), 'pool', np.concatenate(C))
V, C, TT, k0 = [], [], [], 0
m = (true < o['bath']) & (o['bath_rim'] < .3)
m = ndimage.label(m)[0] == ndimage.label(m)[0][tuple(np.round((BATH[::-1] / NEAR + .5) * (N - 1)).astype(int))]
add(things.skins(m, o['bath'], NEAR, (0, 0), 1), hue(4, .35))
m = (true < o['fall']) & (np.hypot(*(q - FALL + [6.5, -.8]).T).T < 8.5)
add(things.skins(m, o['fall'], NEAR, (0, 0), 1), hue(4, 1.))
land.shape('baths', np.concatenate(V), np.tile(things.UP, (k0, 1)), np.concatenate(TT), 'bath', np.concatenate(C))
V, C, TT, k0 = [], [], [], 0
for i, (c, rad) in enumerate(MUD):
    r_ = np.hypot(*(p - np.array(c)).T).T
    l = float(np.median(spring[(r_ < rad * .5)])) + .40
    a = np.arange(20) / 20 * 2 * np.pi
    e = np.column_stack([c[0] + np.cos(a) * rad * 1.25, np.full(20, l), c[1] + np.sin(a) * rad * 1.25])
    add((np.concatenate([[[c[0], l, c[1]]], e]), np.array([[0, 1 + j, 1 + (j + 1) % 20] for j in range(20)])), np.array([.13 + .15 * i, 0, 0, 1]))
land.shape('mud', np.concatenate(V), np.tile(things.UP, (k0, 1)), np.concatenate(TT), 'mud', np.concatenate(C))
# the fall: three ribbons, each only a line
fs = unit(np.array([-1., -.02]))
fv, fn, ft, fc, fu, k0 = [], [], [], [], [], 0
top_y = float(shape.lava_top(FALL[None])[0]) - .55
drop = top_y - o['fall']
for layer in range(3):
    d_ = np.concatenate([[0, .15, .4, .8, 1.4], np.linspace(2.4, drop, 9)])
    go = .75 + .42 * np.sqrt(d_)                               # it leaps out a little
    for s_ in (-1, 1):
        fv.append(np.column_stack([FALL[0] + fs[0] * go, top_y - d_, FALL[1] + fs[1] * go]))
        fn.append(np.tile([fs[0], 0, fs[1]], (len(d_), 1)))
        fc.append(np.column_stack([np.full(len(d_), .2 + .3 * layer), np.full(len(d_), .17), np.full(len(d_), layer / 4), (drop - d_) / 40]))
        fu.append(np.column_stack([np.full(len(d_), float(s_)), d_]))
    n_ = len(d_)
    i = np.arange(n_ - 1) + k0
    ft.append(np.concatenate([np.stack([i, i + n_, i + n_ + 1], 1), np.stack([i, i + n_ + 1, i + 1], 1)]))
    k0 += 2 * n_
land.shape('fall', np.concatenate(fv), np.concatenate(fn), np.concatenate(ft), 'fall', np.concatenate(fc), np.concatenate(fu))

# ------------------------------------------------------------ steam: every vent, for volcanic.gd. x, y, z, how wide it begins, how high it goes, how wide it ends, how many puffs, how thick, how much it lies
gy = lambda c, up=0.: float(at(true, np.asarray(c, float)[None], NEAR)[0]) + up
VENTS = []
for a, r in ((0, 0), (.4, 6), (1.6, 7), (2.8, 6.5), (4.0, 7), (5.2, 6.5)):
    c = MAIN + r * np.array([np.cos(a), np.sin(a)])
    VENTS.append([c[0], LEVEL, c[1], 2.6, 3.6, 5.5, 6, .46, .75])
for name, (c, rad, up, dp, kind) in SMALL.items():
    VENTS.append([c[0], gy(c) + dp + .1, c[1], rad * .7, 1.8 + rad * .8, 1.1 + rad * .8, 5, .50, .35])
VENTS.append([*HISS[:1], gy(HISS, 1.9), HISS[1], .35, 10., 4.2, 16, .95, 0.])
for c, rad in MUD[:4]:
    VENTS.append([c[0], gy(c, .3), c[1], rad * .5, 3.2, 1.8, 4, .5, .1])
VENTS.append([GEYSER[0], gy(GEYSER + [2, 0], .4), GEYSER[1], 1.0, 3.5, 2.4, 6, .5, .2])
VENTS.append([BATH[0], o['bath'], BATH[1], 1.8, 2.6, 3., 7, .42, .6])
for k_ in (12, 26, 42, 60):
    c = WARM[k_]
    VENTS.append([c[0], gy(c, .1), c[1], 1.2, 1.5, 2.6, 3, .30, .9])
for c in ((-24, 24), (-30, 4), (-6, 34), (-40, 40)):
    VENTS.append([c[0], gy(c, .1), c[1], 1.5, 1.6, 3., 3, .32, .9])
for c in ((-132, 104), (-64, 113), (34, 141), (-38, 124), (118, 66), (-168, 96), (66, 128), (-14, 178), (140, 30)):      # breath out of cracks in the lava
    VENTS.append([c[0], gy(c, .0), c[1], .5, 4.5, 2.4, 5, .42, .1])
VENTS.append([CHIM[0], CHIM[1], CHIM[2], .22, 3.6, 1.3, 7, .55, 0.])
VENTS.append([FALL[0] - 7, o['fall'], FALL[1] + .7, 1.8, 2.8, 3.8, 6, .40, .5])      # spray
for c, k_ in (((-420, -470), 1.), ((230, -560), .8), ((-640, -760), 1.2), ((620, -420), 1.)):      # great columns far out on the plain
    c = np.array(c, float)
    VENTS.append([c[0], float(at(far, c[None], FAR)[0]), c[1], 7 * k_, 95 * k_, 42 * k_, 12, .75, 0.])
land.told['vents'] = np.round(np.array(VENTS, float), 2).tolist()
print(sum(int(v[6]) for v in VENTS), 'puffs from', len(VENTS), 'vents')

# ------------------------------------------------------------ and write it all
reach = np.maximum(np.hypot(x, z) - 60, 40)
under_ = near.copy()
# along the edge the two grounds go through each other: where one ended above the other there would be a black line
under_ -= .55 * step(62.6, 61.4, np.abs(q - MID).max(-1))
low = np.minimum(ndimage.minimum_filter(true, 5), near) - .3
under_ = np.where(np.abs(q - MID).max(-1) < 61, low, under_)
gone = (np.abs(q - MID).max(-1) < 58) | ((c_ > .9) & (o['t'] > .3) & (o['t'] < 1.6) & False)
tol = np.clip(.035 + .0090 * np.maximum(np.minimum(o['dw'], o['dt'] + 6) - 3, 0), .035, .75)
tol = np.where(o['t'] > 1, tol * (2.2 + 1.8 * step(8, 34, o['dw'])), tol * 1.25)
tol = np.where((np.abs(o['t'] + 2) < 7) & (c_ < .5), np.minimum(tol, .42), tol)
tol = np.where(np.abs(np.abs(q - MID).max(-1) - 62.5) < 1.6, np.minimum(tol, .10), tol)
land.ground(far, under_, .0090 * reach * np.where(z > 300, 2.5, 1) * np.where(sh['green'] > .3, .6, 1), tol, gone=gone)
ds = np.minimum(line_far(p, PLANKS)[0], np.maximum(np.hypot(*(p - MAIN).T).T - 15, 0))
tol = np.clip(.036 + .0065 * np.maximum(ds - 3, 0), .036, .18)
tol = np.where(made['level'] > 0, .09, tol)
tol = np.where(made['pot'] < 1.3, .022, tol)
must = np.zeros((N, N), bool)
must[[0, -1], ::32] = must[::32, 0] = must[::32, -1] = True
v, t = few(spring - .40 * step(63.1, 64., np.abs(p - MID).max(-1)), SPRING, np.where(np.abs(p - MID).max(-1) > 60, np.minimum(tol, .11), tol), must)
gz, gx = np.gradient(spring, CELL_SPRING)
k = np.round((v[:, [0, 2]] / SPRING + .5) * (N - 1)).astype(int)
n = unit(np.stack([-gx[k[:, 1], k[:, 0]], np.ones(len(v)), -gz[k[:, 1], k[:, 0]]], 1))
c = ((v[t][:, :, [0, 2]].mean(1) / SPRING + .5) * 4).astype(int).clip(0, 3)
v += [MID[0], 0, MID[1]]
for i in range(16):
    mine = t[(c[:, 0] + c[:, 1] * 4) == i]
    u, back = np.unique(mine, return_inverse=True)
    land.shape('spring_%d' % i, v[u], n[u], back.reshape(-1, 3), 'spring')
say('triangles: near', land.tris['near'], 'far', land.tris['far'], 'spring', len(t))
dark = 1 - .45 * step(.05, -.35, true - ndimage.gaussian_filter(true, 5)) * step(0, 4, o['t'])
land.pictures(far, true, lies_far, lies_near, None, top_near, dark_near=dark)
land.picture('near_more.png', (np.clip(more_near, 0, 1) * 255 + .5).astype(np.uint8))
land.picture('far_more.png', (np.clip(more_far, 0, 1) * 255 + .5).astype(np.uint8))
seen = sky_seen(spring, SPRING, (2, 4, 8, 16, 32)) * np.clip(.35 + .65 * fine(sky_seen(top_near, NEAR, (2, 4, 8, 16))) / np.maximum(fine(sky_seen(true, NEAR, (2, 4, 8, 16))), .3), 0, 1)
land.picture('spring_faces.png', slope_picture(spring, SPRING, seen))
land.picture('spring_lies.png', (np.clip(lies_spring, 0, 1) * 255 + .5).astype(np.uint8))
land.picture('spring_more.png', (np.clip(more_spring, 0, 1) * 255 + .5).astype(np.uint8))
say('shade')
# for what the water shows: heights with everything on them, their colours from above, and the mountains all round
tones = [((.075, .078, .085), None), ((.17, .18, .11), lies_near[..., 0]), ((.055, .055, .06), lies_near[..., 2]), ((.21, .25, .07), lies_near[..., 1]), ((.60, .60, .57), more_near[..., 0]), ((.27, .16, .06), more_near[..., 1] * .6)]
above = np.zeros((N, N, 3)) + tones[0][0]
for tone, much in tones[1:]:
    above += (np.array(tone) - above) * np.clip(much, 0, 1)[..., None]
above = np.where(((top_near - true) > .3)[..., None] & (rocky[..., None] > .05), (.12, .125, .085), above)
above = np.where(((top_near - true) > 2)[..., None], (.10, .10, .10), above)
above = ndimage.gaussian_filter(above, (2.2, 2.2, 0))              # single dots of it would be a camouflage in the water
land.picture('from_above.png', (np.clip(above, 0, 1) * 255).astype(np.uint8))
np.maximum(top_near, true).astype(np.float32).tofile(land.file('tops.bin'))
spring.astype(np.float32).tofile(land.file('spring.bin'))


def all_round(eye=(-20., 12., 50.), wide=1024, tall=96, lo=-.06, hi=.60):
    a = (np.arange(wide) + .5) / wide * 2 * np.pi
    up = np.tan(lo + (1 - (np.arange(tall) + .5) / tall) * (hi - lo))[:, None]
    out = np.zeros((tall, wide, 4))
    best = np.full(wide, -9.)
    gz, gx = np.gradient(ndimage.gaussian_filter(far, 1), CELL_FAR)
    kind = np.where(lies_far[..., 3] > .5, 2, np.where(more_far[..., 0] > .5, 3, np.where(np.maximum(lies_far[..., 1], lies_far[..., 0]) > .5, 1, 0))).astype(float)
    r = 130.
    while r < 2000:
        xz = np.stack([eye[0] + np.cos(a) * r, eye[2] + np.sin(a) * r], -1)
        h = (at(far, xz, FAR) - eye[1]) / r
        m = (up <= h) & (up > best)
        lean = at(gx, xz, FAR) * np.sin(a) - at(gz, xz, FAR) * np.cos(a)
        kk = kind[np.clip(((xz[:, 1] / FAR + .5) * (N - 1)).round().astype(int), 0, N - 1), np.clip(((xz[:, 0] / FAR + .5) * (N - 1)).round().astype(int), 0, N - 1)]
        for j, c in enumerate((np.full(wide, np.sqrt(r / 3000)), np.clip(lean * .7 + .5, 0, 1), (kk + .5) / 4, np.ones(wide))):
            out[..., j] = np.where(m, c, out[..., j])
        best = np.maximum(best, h)
        r *= 1.012
    land.picture('all_round.png', (out * 255 + .5).astype(np.uint8))
all_round()
clouds.puffs(land.file('puffs.png'), low=1700, high=2000, cover=.55, long=2000, flat=.3, seed=73, dense=.006)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.93, .085, 5, .5), (.80, .065, 7, .5), (.6, .05, 8, .4)], 33, 1.2)
land.png_import('horizon.png')
if not os.path.exists(os.path.join(land.where, '../drifting.png')):
    clouds.drifting(os.path.join(land.where, '../drifting.png'))
spots = dict(edge=(8, 129), springs=(20, 40), pool=MAIN, geyser=GEYSER, hut=HUT + np.array([np.sin(HUT_YAW), np.cos(HUT_YAW)]) * 5, bath=BATH + [5.4, 2], camp=(66, -14), fall=(168, -42), ford=(-12, -113), mud=(-62, 9))
land.told['spots'] = {k: [float(v[0]), gy(v), float(v[1])] for k, v in spots.items()}
land.told['spots'].update(window=WIN.tolist(), geyser_mouth=[float(GEYSER[0]), gy(GEYSER + [2.6, 0], .22), float(GEYSER[1])])
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(true, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.told['track'] = np.round(np.column_stack([TRACK[:, 0], at(true, TRACK, NEAR), TRACK[:, 1]]), 2).tolist()
land.save(true)
say('done')

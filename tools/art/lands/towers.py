"""The land of the stone towers: steep green hills of limestone that stand straight out of the plain, a slow green river between them, bamboo along its banks, a hill with a round hole right
through it, a way that runs under the rock beside the water, and a floating bridge of bamboo rafts. Real places it was looked at from: the Li river between Yangdi and Xingping,
Moon Hill at Yangshuo. How it is built: towers_shape.py (where everything lies), towers_rock.py (the towers), towers_things.py (plants, rafts, stones), towers_stuffs.py (tiles).
Volumes, light and trees are kept in /tmp/lands_cache (or LANDS_CACHE). `python towers.py quick` builds with coarse rock, to look at where things stand."""
import hashlib
import os
import pickle
import sys
import time

import numpy as np
from scipy import ndimage
from scipy.spatial import cKDTree

import clouds
import landkit as kit
import towers_rock as rock
import towers_shape as shape
import towers_stuffs as stuffs
import towers_things as things
from desert_rock import lighter, seen_from, tops_of
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, N, NEAR, at, finer, join_tables, line_far, noise, rim, stamp, step, strew, table, unit
from plants import leafy_tree

T0 = time.time()
QUICK = 'quick' in sys.argv
rock.DRAFT = 1.7 if QUICK else 1.
say = lambda *a: print('%5.1f s' % (time.time() - T0), *a, flush=True)
CACHE = os.environ.get('LANDS_CACHE', '/tmp/lands_cache')
HERE = os.path.dirname(os.path.abspath(__file__))


def kept(what, make, *of):
    """what `make` gives, or the same from the last time. of: whatever it depends on; the rock's own files always count"""
    h = hashlib.sha1(repr((what, rock.DRAFT)).encode())
    for f in ('towers_rock.py', 'towers_shape.py', 'desert_rock.py', 'landkit.py'):
        h.update(open(os.path.join(HERE, f), 'rb').read())
    for o in of:
        h.update(o.tobytes() if isinstance(o, np.ndarray) else repr(o).encode())
    f = os.path.join(CACHE, 'towers_%s_%s.pkl' % (what, h.hexdigest()[:16]))
    if not os.path.exists(f):
        os.makedirs(CACHE, exist_ok=True)
        pickle.dump(make(), open(f + '.tmp', 'wb'), 4)
        os.replace(f + '.tmp', f)
    return pickle.load(open(f, 'rb'))


def sown(wide, *a):
    p_ = strew(NEAR if wide <= NEAR else FAR, *a)              # strew wants the whole table, the last metres stay empty
    return p_[np.abs(p_).max(1) < wide / 2]


land = Land('towers')
STUFF = stuffs.make(land)
FARS = shape.far_towers()
rocks = kept('volumes', lambda: rock.volumes(shape.TOWERS, FARS))
NEARS = list(shape.TOWERS)
say('volumes', {n: len(rocks[n][1][2]) for n in NEARS})

# ------------------------------------------------------------ the ground
p, q = table(FAR), table(NEAR)
x, z = p[..., 0], p[..., 1]
out_ = np.abs(q).max(-1)
WAY = shape.WAY
BARS = [((52., -150.), 82., 1), ((-24., 112.), 74., -1), ((96., 268.), 60., 1)]      # inner bends, where the river lays down its stones: middle, how far, on which side of the line


def bar_of(q_):
    b = 0
    for c, r, _ in BARS:
        b = np.maximum(b, step(r, r * .45, np.linalg.norm(q_ - np.array(c), axis=-1)))
    return b


def floor_of(q_, e, b):
    """the river, its banks and the plain. e: metres from the water's edge"""
    plain = 4.1 + 1.3 * noise(q_, 110, 21, 3) + .5 * noise(q_, 31, 22, 3)
    steep = np.where(e > 0, plain * step(-1.0, 7.5, e) ** .8, -3.3 * step(0, -7.5, e))
    soft = np.where(e > 0, plain * (1 - np.exp(-e / 17.)), -3.3 * step(0, -34, e))
    h = steep * (1 - b) + soft * b
    return h + .16 * noise(q_, 6.5, 23, 3) * step(1, 5, e)


e_far, s_far, _ = shape.river(p)
far = floor_of(p, e_far, bar_of(p))
r_ = np.hypot(x, z)
far += np.where(e_far > 0, step(20, 160, e_far) * (5 * np.maximum(noise(p, 330, 24, 3), 0) + step(1500, 2050, r_) * (40 + 60 * noise(p, 420, 25, 3))), 0)
e, along_river, _ = shape.river(q)
bar = bar_of(q)
near = floor_of(q, e, bar)
k = rim(NEAR, 40.)
near = near * k + finer(far) * (1 - k)

# how far the rock is, near its foot
d_rock = np.full(near.shape, 60.)
inside_rock = np.zeros(near.shape, bool)
y_probe = np.maximum(near, 0) + 1.2
for n in NEARS:
    V = rocks[n][0]
    m = (q[..., 0] > V.lo[0]) & (q[..., 0] < V.hi[0]) & (q[..., 1] > V.lo[2]) & (q[..., 1] < V.hi[2])
    if m.any():
        a_ = V.at(np.column_stack([q[m][:, 0], y_probe[m], q[m][:, 1]]))
        d_rock[m] = np.minimum(d_rock[m], a_)
d, along, side = line_far(q, WAY)
hall = (np.abs(q[..., 0] + 107) < 14) & (q[..., 1] > 58) & (q[..., 1] < 166)      # where the way runs under the rock
# what has fallen down lies at the foot of every tower that stands on land
near += np.where(~hall, 3.6 * np.exp(-np.maximum(d_rock, 0) / 6.5) * step(3, 14, e) * step(5, 12, d) * (.7 + .8 * noise(q, 15, 26, 3)), 0)
# and before the painted wall the river is deep right up to the rock
wall = step(24, 6, np.abs(q[..., 0] - 124)) * step(52, 34, np.abs(q[..., 1] + 172)) * step(22, 12, e)
near = near + (np.minimum(near, -2.6) - near) * wall * step(135, 128, q[..., 0])

# the way: level across, nowhere steeper than a loaded cart can climb
hs = ndimage.gaussian_filter1d(at(near, WAY, NEAR), 9, mode='nearest')
s_way = np.arange(len(WAY))
in_hall = step(56, 66, WAY[:, 1]) * step(172, 160, WAY[:, 1]) * (WAY[:, 0] < -95)
hs = hs * (1 - in_hall) + rock.FLOOR * in_hall
DECK = .60
i0, i1 = (int(np.argmin(np.linalg.norm(WAY - c, axis=1))) for c in shape.FERRY)
hs = np.where((s_way >= i0 - 2) & (s_way <= i1 + 2), DECK, hs)
for _ in range(200):                                          # smooth, and held where it is fixed
    hs = ndimage.gaussian_filter1d(hs, 2.5, mode='nearest')
    hs = np.where((s_way >= i0 - 1) & (s_way <= i1 + 1), DECK, hs)
    hs = hs * (1 - in_hall) + rock.FLOOR * in_hall
from_end = np.maximum(np.maximum(i0 - s_way, s_way - i1), 0)
hs = np.where(from_end > 0, np.minimum(hs, DECK + .072 * np.maximum(from_end - 1, 0)), hs)      # up from the river no steeper than anywhere else
say('steepest metre of the way: %.1f %%' % (100 * np.abs(np.diff(hs)).max()), 'at', WAY[int(np.abs(np.diff(hs)).argmax())].round(), 'over ten metres %.1f %%' % (10 * np.abs(hs[10:] - hs[:-10]).max()))
flat = np.interp(along, s_way, hs)
on_ferry = (along > i0 + 1.5) & (along < i1 - 1.5)
ramp = step(4.6, 1.7, d) * ~on_ferry
near = near + (flat - near) * ramp
near -= (.06 * np.exp(-((d - .74) / .2) ** 2) - .05 * np.exp(-(d / .3) ** 2)) * ~on_ferry * ~hall
# under the rock: a level floor from the inner wall to the sill, then down behind the sill
hall_d = q[..., 0] + 100.8 + .9 * noise(q, 9, 27, 2)          # over 0: the river's side
hall_much = step(14, 9, np.abs(q[..., 0] + 107)) * step(57, 65, q[..., 1]) * step(167, 159, q[..., 1])
inner = rock.FLOOR + .05 * noise(q, 2.3, 28, 3) + .10 * noise(q, 7, 29, 2)
outer = np.maximum(rock.FLOOR - 5.4 * step(-.3, 1.7, hall_d), np.minimum(near, rock.FLOOR - .06))      # where the bank reaches up to the sill it stays
near = near + (np.where(hall_d < 0, inner, outer) - near) * np.where(hall, hall_much, 0)
camp = step(15, 8, np.linalg.norm(q - shape.CAMP, axis=-1))
near = near + (float(at(near, shape.CAMP[None], NEAR)[0]) + .08 * noise(q, 5, 30, 3) - near) * camp * .85
# the steps to the water
LANDING = shape.LAND
into = unit(np.array([.80, .60]))                             # which way they go down
u_, w_ = (q - LANDING) @ into, (q - LANDING) @ np.array([-into[1], into[0]])
top_step = 1.62
near = near + (np.minimum(top_step - .34 * np.maximum(u_, 0) - .12, 9) - near) * step(6.0, 2.3, np.abs(w_)) * step(-5., -1.5, u_) * step(8.5, 5.5, u_)
tongue = step(-17, -14, u_) * step(.6, .0, u_)                 # the bank is a flat beach here, so the steps stand at the end of a dam of stones and earth
near = near + (np.maximum(near, top_step - .06 + .05 * noise(q, 3, 33, 3) - .62 * np.maximum(np.abs(w_) - 1.7 - .5 * noise(q, 4, 34, 2), 0)) - near) * tongue
far, near = join_tables(far, near * rim(NEAR, 8.) + finer(far) * (1 - rim(NEAR, 8.)))
say('ground')

# ------------------------------------------------------------ light for the corners of the towers, and few triangles
GAP = .0050
all_tops = tops_of([(v[1][0], v[1][2]) for v in rocks.values()], FAR, N)
top_far = np.maximum(far, all_tops)
near_tops = tops_of([(rocks[n][1][0], rocks[n][1][2]) for n in NEARS], NEAR, N)
hole = near_tops > near + 5
FREE = np.array([WAY[i] for i in range(0, len(WAY), 4)] + [[60, -120], [40, -70], [-20, 100], [-10, 120], [20, 130], [70, 120], [60, 80], [-70, -60], [-60, -120], [-40, -240]], float)      # places one may stand


def lit():
    out = {}
    tree = cKDTree(np.column_stack([FREE[:, 0], np.full(len(FREE), 4.), FREE[:, 1]]))
    for n, (V, (v, _, t)) in rocks.items():
        away_ = n.startswith('far')
        floor_ = at(far, v[:, [0, 2]], FAR) if away_ else at(np.where(hall, -4, near), v[:, [0, 2]], NEAR)
        t = t[~(v[:, 1] < floor_ - 1.3)[t].all(1)]             # nothing under the ground
        t, v = kit.thin.used(t, v)
        away = tree.query(v)[0] if not away_ else np.linalg.norm(v[:, [0, 2]] / np.maximum(np.abs(v[:, [0, 2]]).max(1, keepdims=True) / 230, 1) - v[:, [0, 2]], axis=1) + 60
        if n == 'hollow':
            mine = (np.abs(v[:, 0] + 107) < 10) & (v[:, 1] < 12.5) & (v[:, 2] > 60) & (v[:, 2] < 164)
            away = np.where(mine, np.minimum(away, 17), away)
        t, v = lighter(v, t.astype(np.int64), np.clip(away * (GAP if not away_ else GAP * 1.25), .05, 9), .05)
        t = np.asarray(t, np.int64)
        if away_:                                              # nobody gets behind them in this scene: leave this out when they stand in a map
            t, v = kit.thin.used(seen_from(v, t, (-250, 0, -250), (250, 60, 250)), v)
        e_ = V.fine.min() * 1.6
        nn = unit(np.stack([V.at(v + np.eye(3)[i] * e_) - V.at(v - np.eye(3)[i] * e_) for i in range(3)], -1) + 1e-9)
        sky, sun = V.bake(v, nn, top_far, reach=130 if away_ else 60, rays=40)
        out[n] = v.astype(np.float32), nn.astype(np.float32), np.asarray(t, np.int64), sky, sun, v[:, 1] - (at(far, v[:, [0, 2]], FAR) if away_ else at(near, v[:, [0, 2]], NEAR))
    return out


light = kept('light', lit, near, far, GAP)
say('light on the towers')


def green_of(v, nn, sky, s_, big=1.):
    """how thick bushes stand on a place of the rock, 0 to 1: on everything that is not quite upright, in the gullies, least where a side has fallen off"""
    a = nn[:, 1] + .30 * noise(v, 7 * big, s_ + 1, 3) + .36 * noise(v, 31 * big, s_ + 2, 3) + .10
    return step(.10, .44, a) * step(-.25, .05, nn[:, 1]) * step(.12, .3, sky)


squares, CLING = {}, []


def hours_in(sun_):
    """puts the sun of eight hours into the corners of the shape that was made last"""
    to = land.glb.j['meshes'][-1]['primitives'][0]['attributes']
    for j in range(4):
        to['TEXCOORD_%d' % (2 + j)] = land.glb.acc(sun_[:, 2 * j:2 * j + 2].astype(np.float32), 'VEC2', 34962)


g = np.random.default_rng(17)
for n, (v, nn, t, sky, sun, up) in light.items():
    away_ = n.startswith('far')
    seed = ({**shape.TOWERS, **FARS})[n]['seed']
    green = green_of(v, nn, sky, seed) * (step(.4, 3., up) if not away_ else 1)
    in_hall_ = np.zeros(len(v))
    if n == 'hollow':
        in_hall_ = step(-97.5, -100.5, v[:, 0]) * step(13, 10, v[:, 1]) * step(56, 64, v[:, 2]) * step(170, 162, v[:, 2])
        green *= 1 - in_hall_
    moss = np.clip(step(6, 1, up) * (.55 + .6 * noise(v, 5, seed + 4, 3)) * step(-.5, .2, nn[:, 1]) + .5 * step(-.1, .5, noise(v, 17, seed + 5, 3)) * step(-.1, .4, nn[:, 1]), 0, 1) * (1 - in_hall_)
    sky_ = sky + in_hall_ * (np.maximum(sky, .20 + .75 * sky) - sky)      # daylight that the floor and the river throw about under the rock
    col = np.stack([sky_, green, moss, in_hall_], 1)
    mid = v[t].mean(1)
    if away_:                                                  # what lies in the same direction is drawn in one go
        keys = np.full(len(t), int(((np.degrees(np.arctan2(mid[:, 0].mean(), -mid[:, 2].mean())) + 360) % 360) // 45))
    else:
        keys = np.zeros(len(t), int) if n != 'hollow' else np.where((np.abs(mid[:, 0] + 105) < 13) & (mid[:, 1] < 15), 1, 0)
    for m in np.unique(keys):
        t2, *rest = kit.thin.used(t[keys == m], v, nn, col, sun)
        squares.setdefault(('far' if away_ else n, int(m)), []).append((*rest, t2))
    # bushes: places on its skin, evenly over its size
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    size_ = np.linalg.norm(w, axis=1) / 2
    r = np.hypot(*np.array(({**shape.TOWERS, **FARS})[n]['domes'][0][:2]))
    each = np.interp(r, [250, 500, 1000, 1700], [30, 72, 200, 430]) if away_ else 14.5
    many = int(size_.sum() / each)
    pick = g.choice(len(t), many, p=size_ / size_.sum())
    b = g.random((many, 2))
    b = np.where(b.sum(1, keepdims=True) > 1, 1 - b, b)
    b = np.column_stack([1 - b.sum(1), b])
    mix = lambda a_: (a_[t[pick]] * b.reshape(b.shape + (1,) * (a_.ndim - 1))).sum(1)
    P_, G_, S_, U_, N_ = mix(v), mix(green), mix(sun), mix(up), mix(nn)
    ok = (G_ + g.normal(0, .12, many) > .52) & (U_ > .8) & (mix(in_hall_) < .1) & (mix(sky) > .15)
    CLING.append((P_[ok], N_[ok], S_[ok], mix(sky)[ok], np.full(ok.sum(), np.sqrt(each)), np.full(ok.sum(), away_)))
for (n, m), them in squares.items():
    k_, ts = 0, []
    for x_ in them:
        ts.append(x_[-1].astype(np.int64) + k_)
        k_ += len(x_[0])
    v2, n2, c2, s2 = (np.concatenate([x_[i] for x_ in them]) for i in range(4))
    land.shape('%s_%d' % (n, m), v2, n2, np.concatenate(ts), 'far_tower' if n == 'far' else 'tower', c2)
    hours_in(s2)
    if n != 'far':                                             # and once more with a third of the triangles, for the picture in the water: towers.gd shows it only there
        t3, v3 = lighter(v2, np.concatenate(ts), np.full(len(v2), .55), .15)
        near_to = cKDTree(v2).query(v3)[1]
        land.shape('glass_%s_%d' % (n, m), v3, n2[near_to], np.asarray(t3, np.int64), 'tower', c2[near_to])
        hours_in(s2[near_to])
say('towers', {k_: land.tris[k_] for k_ in land.tris})

# ------------------------------------------------------------ what grows
up = lambda a, by=0.: np.column_stack([a[:, 0], at(near, a, NEAR) + by, a[:, 1]])
grow = things.Grows(land)
b2 = [grow.sheet.box(2, 0), grow.sheet.box(3, 0)]
for i, (n_, tall, wide) in enumerate(((13, 14.5, 1.5), (9, 10.5, 1.1))):
    grow.tree('bamboo%d' % i, (things.fountain, 31 + i, n_, tall, wide, b2, 5, 17, 7), paint='pole', plain=(things.fountain, 31 + i, n_, tall, wide, b2, 3, 8, 3), turn=0.)
b1 = [grow.sheet.box(0, 0), grow.sheet.box(1, 0)]
grow.tree('broad0', (leafy_tree, 301, 11.5, 10.5, b1, .36, 16, 13, 1.9, .26), .38, 1.6)
grow.tree('broad1', (leafy_tree, 302, 7.0, 8.0, [grow.sheet.box(3, 3), b1[1]], .24, 12, 12, 1.6, .24, .55), .38, 1.6)
grow.picture()
KINDS, SIZES = grow.names, np.array(grow.sizes)
say('trees', SIZES.round(1))

# bushes that cling to the towers. Which of the eight hours find them in the sun is written into their second lucky number, one bit for each
P_, N_, S_, K_, E_, A_ = (np.concatenate([c[i] for c in CLING]) for i in range(6))
A_ = A_.astype(bool)
tall_ = E_ * g.uniform(.95, 1.75, len(P_)) * (1.05 - .25 * K_)
luck = np.column_stack([np.floor(g.random(len(P_)) * 15.99) + 16 * np.floor(np.clip(K_, 0, .999) * 16), (np.round(S_ > .45) * (2 ** np.arange(8))).sum(1)])
cells = np.array([[0, 1], [1, 1], [2, 1], [3, 0]])[g.choice(4, len(P_), p=[.30, .30, .25, .15])]
feet = P_ - N_ * .4 - np.array([0, 1., 0]) * (tall_ * .30)[:, None]
for name, m, until in (('cling', ~A_, 9000), ('cling_far', A_, 9000)):
    land.crowd(name, feet[m], [['sprite']], [until], tall_[m], 0., luck=luck[m], sprite=cells[m], paint='cling', cell=96 if name == 'cling' else 512)
say(int((~A_).sum()), 'bushes on the near towers', int(A_.sum()), 'on the far ones')

# ------------------------------------------------------------ trees and bamboo on the ground
deep_in = step(1.5, 4.5, d_rock) * ~hall
on_land = step(2.5, 5.5, e) * deep_in * (near > .8)
off_way = step(3.6, 4.6, d)
clear = step(17, 21, np.linalg.norm(q - shape.FIG, axis=-1)) * step(11, 15, np.linalg.norm(q - shape.CAMP, axis=-1)) * step(9, 13, np.linalg.norm(q - LANDING, axis=-1))
ferry_free = np.minimum(*(step(9, 14, np.linalg.norm(q - c, axis=-1)) for c in shape.FERRY))
along_way = lambda i, off: WAY[i] + off * np.array([-(WAY[min(i + 3, len(WAY) - 1)] - WAY[max(i - 3, 0)])[1], (WAY[min(i + 3, len(WAY) - 1)] - WAY[max(i - 3, 0)])[0]]) / np.linalg.norm(WAY[min(i + 3, len(WAY) - 1)] - WAY[max(i - 3, 0)])
places, kind = [], []


def plant(a, k, least=None):
    """k: which kinds, or for each its own"""
    if least is not None and places:
        have = np.concatenate(places)
        a = a[np.linalg.norm(a[:, None] - have[None], axis=-1).min(1) > least]
    places.append(a)
    kind.append(np.full(len(a), k) if np.isscalar(k) else g.choice(k, len(a)))


# the bamboo one comes out of: it closes over the way
plant(np.array([along_way(i, o) for i, o in ((4, 5.0), (9, -5.2), (15, 5.4), (20, -4.9), (26, 5.0), (31, -5.3), (37, 5.2), (43, -5.0), (48, 5.6), (55, -5.4), (66, -6.2), (118, -6.5), (262, -7.5), (268, -9.))]), 0)
grove = step(74, 50, np.linalg.norm(q - WAY[24], axis=-1)) * step(6, 8, d)
plant(sown(NEAR - 10, 6.2, grove * on_land * .8, 11, 1.4), [0, 0, 1], 5.0)
bank = step(3, 6, e) * step(21, 13, e) * step(-.02, .22, noise(q, 62, 41, 2) + .10 * (1 - bar))
plant(sown(NEAR - 14, 7.4, bank * on_land * off_way * clear * ferry_free * step(5.5, 7, d) * .9, 12, 1.4), [0, 0, 0, 1], 6.0)
foot = step(2., 5., d_rock) * step(30, 9, d_rock) * step(6, 12, e)
plant(sown(NEAR - 14, 7.0, foot * on_land * step(6, 9, d) * clear * .75, 13, 1.2), [2, 2, 3, 3, 3], 5.0)
plant(sown(NEAR - 14, 9.0, on_land * step(9, 15, d) * clear * step(.10, .35, noise(q, 70, 42, 2)) * .7, 14, 1.), [2, 3, 3, 1], 7.0)
plant(sown(NEAR - 14, 9.0, on_land * step(5.0, 6.0, d) * step(11, 7, d) * clear * ferry_free * .22, 15, 1.), [3, 3, 1], 7.0)
places, kind = np.concatenate(places), np.concatenate(kind)
size = g.uniform(.78, 1.16, len(places))
feet = up(places, -.12)
gapf = 10.5 + np.clip((r_ - 260) / 42, 0, 18)
bank_f = step(3, 8, e_far) * step(34, 16, e_far)
rock_f = ndimage.distance_transform_edt(all_tops < far + 3) * CELL_FAR
foot_f = step(0, 5, rock_f) * step(46, 14, rock_f)
grows_f = np.where((np.abs(p).max(-1) > NEAR / 2 + 4) & (all_tops < far + 1), np.clip(.95 * bank_f * step(-.2, .1, noise(p, 90, 43, 2)) + .85 * foot_f + .5 * step(.05, .30, noise(p, 150, 44, 2)), 0, 1) * step(4, 9, e_far) * step(1250, 850, r_), 0)
fp = sown(FAR - 60, gapf, grows_f, 13, 1.5)
fb = at(bank_f, fp, FAR) > .4
fk = np.where(fb, np.where(g.random(len(fp)) < .55, 0, 7), np.where(np.hypot(*fp.T) > 430, g.integers(4, 7, len(fp)), g.choice([2, 2, 3, 4, 5], len(fp))))
fs = g.uniform(.82, 1.2, len(fp))
FSIZE = np.array([*SIZES, 20., 24., 19., 21.])
say(len(places), 'trees near', len(fp), 'far')
REACH = {'bamboo': [11, 34], 'broad': [24, 60]}
for i, name in enumerate(KINDS):
    j = kind == i
    pole = name.startswith('bamboo')
    r_1 = REACH['bamboo' if pole else 'broad']
    land.crowd(name, feet[j], [[name + '_0', name + '_l0'], [name + '_1', name + '_l1']], r_1, size[j], seed=i, cell=12 if pole else 20)
    # far away only their pictures. They change place at the same step as the shapes: same squares, same reach
    land.crowd('far_' + name, feet[j], [[], ['sprite']], [r_1[1], 9000], size[j] * SIZES[i], 0., sprite=np.tile([i % 4, i // 4], (j.sum(), 1)), paint='far_bamboo' if pole else 'far_trees', cell=12 if pole else 20)
ff = np.column_stack([fp[:, 0], at(far, fp, FAR) - .5, fp[:, 1]])
pole = (fk < 2) | (fk == 7)
cells_ = np.stack([fk % 4, fk // 4], 1)
for m, name, paint in ((~pole, 'far_trees_out', 'far_trees'), (pole, 'far_bamboo_out', 'far_bamboo')):
    land.crowd(name, ff[m], [['sprite']], [9000], (fs * FSIZE[fk])[m], 0., sprite=cells_[m], paint=paint, cell=256)

# the old fig over the landing
fv = things.again(land, ('towers', 'fig'), lambda l: things.fig(77, 15.5, 25., b1, grow.sheet.box(1, 3)), things.fig, things.seg)
F0 = up(shape.FIG[None], -.15)[0]
fine = [kit.thin.used(kit.thin.thinner(fv['v'], fv['uv'], fv['c'], fv['t'], o, crumbs=True), fv['v'], fv['n'], fv['c'], fv['uv']) for o in (.022, .14)]
fl, fh = fv['leaves'], fv['hang']
pl = things.fewer_cards(fl, .42, 1.55)
land.lone('fig', F0 + [0, 7., 0], [[(b_ + F0, c_, a_, 'trunk', d_, u_2) for a_, b_, c_, d_, u_2 in fine[:1]] + [(fl[0] + F0, fl[1], fl[4], 'leaves', fl[3], fl[2]), (fh[0] + F0, fh[1], fh[4], 'curtain', fh[3], fh[2])],
                                   [(b_ + F0, c_, a_, 'trunk', d_, u_2) for a_, b_, c_, d_, u_2 in fine[1:]] + [(pl[0] + F0, pl[1], pl[4], 'leaves', pl[3], pl[2])]], [42, 9000])
say('fig', len(fine[0][0]), len(fine[1][0]), len(fl[4]), len(pl[4]))

# ------------------------------------------------------------ grass, ferns, reeds, silver grass
for i, (box, wide, tall) in enumerate((((1, 1), .52, .74),)):
    grow.tuft('grass%d' % (i + 1), [grow.sheet.box(*box)], wide, tall)
grow.tuft('fern', [grow.sheet.box(0, 2), grow.sheet.box(3, 2)], .74, .66, 3, paint='fern')
grow.tuft('silver', [grow.sheet.box(1, 2)], 1.15, 2.1, 3, paint='plume')
grow.tuft('reed', [grow.sheet.box(0, 3)], .66, 1.6, 2)
grow.tuft('taro', [grow.sheet.box(3, 1)], 1.0, .95, 3)
v_ = things.bush(5, 1.5, 2.3, [grow.sheet.box(3, 3), b1[1]], 22, .95)
land.shape('bush_0', v_[0], v_[1], v_[4], 'leaves', v_[3], v_[2], kind=True)
v_ = things.fewer_cards(v_, .40, 1.5)
land.shape('bush_1', v_[0], v_[1], v_[4], 'leaves', v_[3], v_[2], kind=True)
walked = step(3.6, 2.4, np.abs(w_)) * step(-23, -17, u_) * step(8, 6, u_)      # the way down to the steps
side_ = (1 - walked) * step(1.6, 2.5, d) * step(.6, 1.6, e) * step(.4, 1.2, d_rock) * ~hall
stony = np.clip(bar * step(24, 12, e + 8 * noise(q, 26, 51, 2)), 0, 1)      # bare gravel on the inner bends
shady = np.clip(grove + .7 * foot + .8 * step(14, 9, np.linalg.norm(q - shape.FIG, axis=-1)), 0, 1)
gg = sown(NEAR - 20, 1.0, np.clip(side_ * step(27, 7, d) * (.42 + .55 * step(-.2, .3, noise(q, 7, 63, 3))) * (1 - .8 * shady) * (1 - .92 * stony) * (1 - .8 * camp), 0, 1), 21, .9)
gg = gg[g.random(len(gg)) < .55 + .9 * noise(gg, 13, 64, 2)]
land.crowd('grass1', up(gg, -.02), [['grass1']], [30], g.uniform(.5, 1.1, len(gg)), seed=52, cell=10)      # the short grass between them goes with the eye: game/lands/towers/blades.gdshader
fe = sown(NEAR - 20, 1.25, np.clip(side_ * step(30, 9, d) * (.62 * shady + .10) * (1 - stony) * (1 - .9 * camp), 0, 1), 22, .8)
land.crowd('fern', up(fe, -.03), [['fern']], [40], g.uniform(.6, 1.4, len(fe)), seed=53, cell=12)
sv = sown(NEAR - 20, 1.8, np.clip(side_ * step(2.4, 3.2, d) * step(80, 30, d) * (.55 * step(9, 4, e) * step(.05, .30, noise(q, 28, 65, 2)) + .30 * stony * step(5, 9, e) * step(.1, .3, noise(q, 14, 66, 2))) * (1 - camp) * step(7, 12, np.linalg.norm(q - LANDING, axis=-1)), 0, 1), 23, .8)
land.crowd('silver', up(sv, -.03), [['silver']], [90], g.uniform(.65, 1.25, len(sv)), seed=54, cell=24)
edge = (1 - walked) * step(-.9, -.1, e) * step(1.5, .5, e) * step(2.5, 4, d) * ~hall * step(.3, 1.2, d_rock) * step(3, 5, np.linalg.norm(q - LANDING - into * 2.5, axis=-1)) * ferry_free
rd = sown(NEAR - 20, .85, edge * step(.02, .18, noise(q, 24, 67, 2)) * step(110, 60, d), 24, .9)
land.crowd('reed', up(rd, -.05), [['reed']], [60], g.uniform(.6, 1.15, len(rd)), seed=55, cell=16)
tr = sown(NEAR - 20, 1.25, np.clip(edge * step(-.05, -.2, noise(q, 24, 67, 2)) + .16 * shady * side_ * step(9, 3, e), 0, 1) * step(70, 30, d), 25, .9)
land.crowd('taro', up(tr, -.05), [['taro']], [48], g.uniform(.6, 1.25, len(tr)), seed=56, cell=14)
bu = sown(NEAR - 20, 2.6, np.clip(side_ * step(2.8, 3.6, d) * step(60, 20, d) * (.30 * shady + .34 * foot + .07) * (1 - stony) * (1 - camp) * clear, 0, 1), 26, .8)
land.crowd('bush', up(bu, -.08), [['bush_0'], ['bush_1']], [18, 75], g.uniform(.5, 1.25, len(bu)), seed=57, cell=20)
say(len(gg), 'tufts', len(fe), 'ferns', len(sv), 'silver', len(rd), 'reeds', len(tr), 'taro', len(bu), 'bushes')

# ------------------------------------------------------------ stones
for what in (things.boulders, things.drips, things.steps, things.raft):
    things.again(land, ('towers', what.__name__), what, what, things._slab, things.Tubes)
st = sown(NEAR - 20, 2.0, np.clip(.30 * step(9, 1.5, d_rock) * step(.5, 1.2, d_rock) * step(2.2, 3, d) + .16 * stony * step(-3, 1, e) + .02 * side_ * step(20, 8, d) + .8 * tongue * step(1.7, 2.3, np.abs(w_)) * step(4.2, 3.2, np.abs(w_)) + .35 * step(-2.6, -.6, e) * step(1.2, 0, e) * step(.0, .3, noise(q, 20, 71, 2)), 0, 1) * step(2.0, 2.8, d) * step(110, 70, d) * (1 - camp) * ~hall * step(1.6, 1.9, np.abs(w_) + 9 * (u_ > 8) + 9 * (u_ < -18)) * np.where((u_ > -.5) & (u_ < 8), step(2.2, 3.2, np.abs(w_)), 1) * ferry_free, 27, .8)
big_ = at(step(16, 2, d_rock), st, NEAR)
ss = g.uniform(.14, .42, len(st)) * (1 + 1.0 * g.random(len(st)) ** 4) * (1 + 2.6 * big_ * g.random(len(st)) ** 2)
sk = g.choice(3, len(st))
keep = np.hypot(st[:, 0] - 53.6, st[:, 1] + 102.1) > 2.6      # none beside the lantern at the landing: a hollow in one looked like an eye
st, ss, sk = st[keep], ss[keep], sk[keep]
for i in range(3):
    j = sk == i
    land.crowd('rock%d' % i, up(st[j]) - np.array([0, .12, 0]) * ss[j][:, None], [['rock%d_0' % i], ['rock%d_1' % i]], [12, 140], ss[j], seed=25 + i, cell=10, squash=g.uniform(.7, 1.1, j.sum()))
say(len(st), 'stones')

# ------------------------------------------------------------ under the rock: stone that hangs from the roof, creepers before the windows
V = rocks['hollow'][0]
sx = sown(NEAR, 1.05, hall * step(-3.2, -.8, hall_d + 0 * q[..., 0]) * .9 + hall * .22 * step(3.2, 4.4, d), 28, 1.2)
sx = sx[(sx[:, 1] > 64) & (sx[:, 1] < 162)]
ys = np.arange(rock.FLOOR + 3.2, 13.4, .12)
col_ = V.at(np.stack([np.repeat(sx[:, None, 0], len(ys), 1), np.repeat(ys[None], len(sx), 0), np.repeat(sx[:, None, 1], len(ys), 1)], -1).reshape(-1, 3)).reshape(len(sx), -1)
roof_ = np.where((col_[:, 0] > .1) & (col_ < 0).any(1), ys[np.argmax(col_ < 0, 1)], 0)
dr = np.column_stack([sx[:, 0], roof_ + .12, sx[:, 1]])[(roof_ > rock.FLOOR + 5.0)]
dk = g.integers(0, 2, len(dr))
for i in range(2):
    j = dk == i
    land.crowd('drip%d' % i, dr[j], [['drip%d_0' % i], ['drip%d_1' % i]], [22, 120], g.uniform(.5, 1.15, j.sum()), seed=81 + i, cell=24)
grow.curtain('ivy', grow.sheet.box(2, 2), 2.0, 2.6)
hv, hn = rocks['hollow'][1][:2]
lip = np.nonzero((hv[:, 0] > -101.6) & (hv[:, 1] > rock.FLOOR + 4.8) & (hv[:, 1] < 14) & (hn[:, 1] < -.25) & (hn[:, 0] > .1) & (hv[:, 2] > 60) & (hv[:, 2] < 164))[0]
iv = []
for i in g.permutation(lip):
    if len(iv) < 46 and all(np.abs(hv[i] - o).max() > 1.1 for o in iv):
        iv.append(hv[i])
iv = np.array(iv) if iv else np.zeros((0, 3))
land.crowd('ivy', iv + [.12, .15, 0], [['ivy']], [150], g.uniform(.45, 1.1, len(iv)), yaw=np.pi / 2 + g.normal(0, .2, len(iv)), seed=83, cell=48)
say(len(dr), 'hanging stones', len(iv), 'creepers')

# ------------------------------------------------------------ landing, rafts, bridge, lanterns
turn_of = lambda v: float(np.arctan2(v[0], v[1]))
S0 = LANDING - into * .1
land.crowd('steps', np.array([[S0[0], top_step, S0[1]]]), [['steps_0'], ['steps_1']], [20, 400], 1., yaw=np.array([turn_of(into)]), seed=1, cell=64)
downstream = unit(np.array([-.55, .84]))
R_ = [(LANDING + into * 7.6 + downstream * -2.6, turn_of(downstream) + .12), (LANDING + into * 9.4 + downstream * -1.6, turn_of(downstream) + .02), (LANDING + into * 6.9 + downstream * 7.2, turn_of(downstream) - .16),
      (np.array([-36.5, 120.]), 2.7), (np.array([-60., 60.]), 2.5)]
land.crowd('raft', np.array([[a_[0], .03, a_[1]] for a_, _ in R_]), [['raft_0'], ['raft_1']], [26, 500], 1., yaw=np.array([b_ for _, b_ in R_]), seed=2, cell=64)
A, B = shape.FERRY
long_ = float(np.linalg.norm(B - A))
v1 = (B - A) / long_
w1 = np.array([v1[1], -v1[0]])                                # its own x: across
place = lambda v_: np.column_stack([A[0] + v_[:, 0] * w1[0] + v_[:, 2] * v1[0], v_[:, 1], A[1] + v_[:, 0] * w1[1] + v_[:, 2] * v1[1]])
turn_ = lambda n_: np.column_stack([n_[:, 0] * w1[0] + n_[:, 2] * v1[0], n_[:, 1], n_[:, 0] * w1[1] + n_[:, 2] * v1[1]])
rafts, deck, edge_ = things.bridge(land, long_, gap=3.35, top=DECK)


def piece(v_, n_, uv_, c_, t_, paint):
    v_, n_ = place(v_), turn_(n_)
    w = np.cross(v_[t_[:, 1]] - v_[t_[:, 0]], v_[t_[:, 2]] - v_[t_[:, 0]])
    t_ = t_ if (w * n_[t_].mean(1)).sum() > 0 else t_[:, ::-1]
    return v_, n_, t_, paint, c_, uv_


mid_b = np.array([(A + B)[0] / 2, .4, (A + B)[1] / 2])
land.lone('bridge', mid_b, [[piece(*rafts[i].got(), 'cane'), piece(*deck, 'deck'), piece(*edge_.got(), 'cane')] for i in (0, 1)], [62, 9000])
things.lantern(land)
things.basketry(land)
LAMP = np.array([0, 1.81, .71])
poles_ = [(LANDING - into * .6 + np.array([-into[1], into[0]]) * 2.7, turn_of(into) - .5, 1.), (shape.CAMP + [-3.5, 6.5], 2.3, 1.), (along_way(int(np.argmin(np.linalg.norm(WAY - [-101, 57], axis=1))), 3.0), None, 1.05),
          (A - v1 * 1.2 + w1 * 2.5, None, 1.), (B + v1 * 2.6 - w1 * 2.6, None, 1.05), (np.array([-108.2, 171.]) + [3.1, 0], None, 1.)]
lamps, pf, py, ps = [], [], [], []
for a_, b_, s_ in poles_:
    i = np.argmin(np.linalg.norm(WAY - a_, axis=1))
    b_ = turn_of(WAY[i] - a_) + .5 if b_ is None else b_       # it hangs towards the way
    y_ = float(at(near, a_[None], NEAR)[0])
    pf.append([a_[0], y_, a_[1]]); py.append(b_); ps.append(s_)
    lamps.append([a_[0] + np.sin(b_) * LAMP[2] * s_, y_ + LAMP[1] * s_, a_[1] + np.cos(b_) * LAMP[2] * s_, 1.])
for i in (1, 3):                                               # and one at the stern of two rafts
    a_, b_ = R_[i]
    s_ = np.array([np.sin(b_), np.cos(b_)]) * -2.9
    pf.append([a_[0] + s_[0], .34, a_[1] + s_[1]]); py.append(b_); ps.append(.62)
    lamps.append([a_[0] + s_[0] + np.sin(b_) * LAMP[2] * .62, .34 + LAMP[1] * .62, a_[1] + s_[1] + np.cos(b_) * LAMP[2] * .62, .85])
land.crowd('lampole', np.array(pf), [['lampole', 'lamp']], [260], np.array(ps), yaw=np.array(py), seed=3, cell=64)
hang = things.Tubes()
hl = []
for z_ in (80., 108., 137.):                                   # three hang from the roof of the hollow way
    x_ = -110.4
    c_ = V.at(np.stack([np.full(len(ys), x_), ys, np.full(len(ys), z_)], 1))
    if (c_ < 0).any() and c_[0] > 0:
        y1 = ys[np.argmax(c_ < 0)]
        hang.add([(x_, y1 + .3, z_), (x_ + .02, (y1 + 5.3) / 2, z_), (x_, 5.32, z_)], .012, 3, tile=3, ends=False)
        hl.append([x_, 5.33, z_])
        lamps.append([x_, 5.33 - .215, z_, 1.15])
if hl:
    hang.shape(land, 'cords', 'cane', kind=False)
    land.crowd('lampion', np.array(hl), [['lampion']], [260], 1., yaw=0., seed=4, cell=0 or 64)
pn = np.array([LANDING - into * 1.6 + np.array([-into[1], into[0]]) * -2.6, LANDING - into * 1.1 + np.array([-into[1], into[0]]) * -3.1, shape.FIG + [-3.4, 2.2]])
land.crowd('pannier', up(pn, -.01), [['pannier']], [60], np.array([1.1, .9, 1.]), seed=5, cell=64)
land.told['lamps'] = np.round(np.array(lamps), 2).tolist()
say(len(lamps), 'lamps')

# ------------------------------------------------------------ the river
RV, HF = shape.RIVER, shape.HALF
rows = [0]
for i in range(1, len(RV)):
    if (i - rows[-1]) * 2 >= np.interp(np.abs(RV[i]).max(), [260, 420, 1200], [8, 24, 60]):
        rows.append(i)
rows = np.array(rows + [len(RV) - 1])
dir_ = unit(np.gradient(ndimage.gaussian_filter1d(RV, 4, axis=0, mode='nearest'), axis=0))[rows]
sd = np.column_stack([-dir_[:, 1], dir_[:, 0]])
cols = np.array([-1.42, -.7, 0, .7, 1.42])
rv = np.zeros((len(rows), 5, 3))
rv[..., [0, 2]] = RV[rows][:, None] + sd[:, None] * (HF[rows][:, None] * cols[None])[..., None]
i = (np.arange(len(rows) - 1)[:, None] * 5 + np.arange(4)).ravel()
t = np.concatenate([np.stack([i, i + 5, i + 1], 1), np.stack([i + 1, i + 5, i + 6], 1)])
rv = rv.reshape(-1, 3)
if np.cross(rv[t[0, 1]] - rv[t[0, 0]], rv[t[0, 2]] - rv[t[0, 0]])[1] < 0:
    t = t[:, ::-1]
c = np.ones((len(rv), 4))
c[:, 1:3] = np.repeat(dir_ * .5 + .5, 5, 0)
half_way = (np.abs(rv[t][:, :, [0, 2]].mean(1)).max(1) < 300)
for j, m in enumerate((half_way, ~half_way)):
    u_3, back = np.unique(t[m], return_inverse=True)
    land.shape('river_%d' % j, rv[u_3], np.tile([0, 1., 0], (len(u_3), 1)), back.reshape(-1, 3), 'river', c[u_3])
land.told['water'] = 0.
weed = step(.05, .3, noise(q, 30, 91, 3)) * step(-1.2, -3.2, e) * step(-24, -9, e) * (1 - .6 * bar)
land.picture('river.png', (np.clip(np.dstack([-near / 3.4, weed, step(.0, -1.6, e) * step(-1, 1, d_rock)]), 0, 1) * 255 + .5).astype(np.uint8))

# ------------------------------------------------------------ what lies on the ground
sandy = np.clip(step(2.6, .2, e) * (1 - bar) * .8, 0, 1)
pebbly = np.clip(np.maximum(stony * (.74 + .5 * noise(q, 5, 57, 3)), step(.7, -.3, e) * (.5 + .5 * bar)) + .5 * step(3.2, .8, d_rock) * (.6 + noise(q, 4, 58, 2)) * ~hall, 0, 1)
pathy = np.clip(step(2.0, 1.0, d) * (.88 + .5 * noise(q, 2.4, 56, 3)) + camp * (.52 + .6 * noise(q, 4, 61, 3)) + hall * step(1, 0, hall_d) * .9 + step(5, 1.5, np.linalg.norm(q - LANDING + into * 1.5, axis=-1)) * .7 + step(2.6, 1.5, np.abs(w_) + .8 * noise(q, 2, 62, 2)) * step(-18, -14, u_) * step(8, 6, u_), 0, 1) * ~on_ferry
south = step(185, 262, q[..., 1] + 14 * noise(q, 30, 59, 3)) * step(20, 60, q[..., 0])
lies_near = np.dstack([np.clip(shady * (.75 + .5 * noise(q, 6, 55, 3)) * (1 - stony) + sandy * .75 + south * (.7 + .5 * noise(q, 8, 60, 3)), 0, 1), pathy, np.clip(.40 + .8 * noise(q, 17, 59, 3) - .5 * shady, 0, 1) * (1 - stony), pebbly])
wood_f = np.clip(foot_f + .8 * step(.05, .3, noise(p, 150, 44, 2)) + .5 * bank_f, 0, 1)
lies_far = np.dstack([wood_f, 0 * far, np.clip(.45 + .8 * noise(p, 70, 54, 3), 0, 1) * (1 - wood_f), step(6, 0, e_far) * .8])


# ------------------------------------------------------------ the light on the ground, through the hole in the hill and through the windows of the hollow way
def on_ground():
    ground_ = np.maximum(near, 0)
    gy, gx = np.gradient(ground_, CELL_NEAR)
    gn = unit(np.stack([-gx, np.ones_like(near), -gy], -1))
    sky, sun = np.ones(near.shape), np.ones(near.shape + (8,))
    pts = np.stack([q[..., 0], ground_, q[..., 1]], -1)
    s2 = (slice(None, None, 2),) * 2                           # the hill with the hole throws its shade far: every metre is enough
    a_, b_ = rocks['moon'][0].bake(pts[s2].reshape(-1, 3), gn[s2].reshape(-1, 3), None, rays=8, reach=30, off=.5)
    big = lambda t_: ndimage.zoom(t_, np.array(near.shape) / t_.shape, order=1)
    n2 = pts[s2].shape[:2]
    for i in range(8):
        sun[..., i] *= ndimage.map_coordinates(b_[:, i].reshape(n2), np.mgrid[:N, :N] / 2., order=1, mode='nearest')
    m = (np.abs(q[..., 0] + 108) < 62) & (q[..., 1] > 20) & (q[..., 1] < 210)
    a_, b_ = rocks['hollow'][0].bake(pts[m], gn[m], None, rays=28, reach=45, off=.35)
    sky[m] *= a_
    sun[m] *= b_
    soft = ndimage.gaussian_filter(sky, 7)                     # under the rock the light of the windows spreads over the floor
    sky = np.where(hall & (hall_d < .5), np.maximum(sky, .40 + .50 * soft), sky)
    return sky.astype(np.float32), sun.astype(np.float32)


sky_near, sun_near = kept('ground', on_ground, near)
say('light on the ground')
others = np.maximum(near, tops_of([(rocks[n][1][0], rocks[n][1][2]) for n in NEARS if n not in ('moon', 'hollow')], NEAR, N))
every = np.maximum(near, near_tops)
ground0, far0 = np.maximum(near, 0), np.maximum(far, 0)
green, dark = ground0.copy(), np.zeros_like(near)
ts = size * SIZES[kind]
stamp(green, ground0, NEAR, places, ts * .92, ts * np.where(kind < 2, .62, .84))
stamp(green, ground0, NEAR, shape.FIG[None], np.array([15.]), np.array([26.]))
stamp(green, ground0, NEAR, st, ss * .8, ss * 1.7)
stamp(green, ground0, NEAR, bu, np.full(len(bu), 1.2), np.full(len(bu), 1.8))
plants_far = far0.copy()
stamp(plants_far, far0, FAR, fp, fs * FSIZE[fk] * .75, np.where(fk > 3, 20., 8.))


def pictures():
    """like Land.pictures, but the shade of the hill with the hole and of the hollow way comes out of their volumes"""
    from landkit import SHADE_MOST, SUN_STEPS, shade_pictures, shade_top, sky_seen, slope_picture, sun_to
    seen = sky_seen(far0, FAR) * (.3 + .7 * sky_seen(np.where(top_far > far + 3, far0, top_far), FAR, (2, 4, 8, 16)))
    land.picture('far_faces.png', slope_picture(far, FAR, seen))
    land.keep(far=far0, near=near, lies_far=lies_far, lies_near=lies_near, top_far=np.maximum(top_far, plants_far), top_near=every)
    land.picture('far_lies.png', (np.clip(lies_far, 0, 1) * 255 + .5).astype(np.uint8))
    under = np.clip(sky_seen(green, NEAR, (2, 4, 8, 16)) + (green > ground0 + .3) * .45, 0, 1)
    solid = sky_seen(np.where(hall, ground0, np.minimum(every, ground0 + 60)), NEAR, (2, 4, 8, 16, 32))
    land.picture('near_faces.png', slope_picture(near, NEAR, sky_near * np.where(hall & (hall_d < .5), 1, (.35 + .65 * under) * np.where(d_rock > 0, .45 + .55 * solid, 1))))
    land.picture('near_lies.png', (np.clip(lies_near, 0, 1) * 255 + .5).astype(np.uint8))
    for k_, s_ in zip('ab', shade_pictures(np.maximum(top_far, plants_far), FAR, .7, far0)):
        land.picture('shade_far_%s.png' % k_, s_)
    a_ = (N - 1) // 2 - 64
    outer = top_far.copy()
    outer[a_ + 1:a_ + 128, a_ + 1:a_ + 128] = -1000
    zz, xx = np.meshgrid(*[np.linspace(a_, a_ + 128, N)] * 2, indexing='ij')
    out = []
    for i_, w_ in enumerate(SUN_STEPS):
        to = sun_to(w_)
        s_ = shade_top(green, NEAR, to, 60.) + green - ground0
        s_ = np.where(green - ground0 > .1, np.where(s_ > green - ground0 + .05, s_, 0), s_) * .8
        s_ = np.maximum(s_, shade_top(others, NEAR, to) + others - ground0)
        s_ = np.maximum(s_, ndimage.map_coordinates(shade_top(outer, FAR, to, 2500.) + outer, [zz, xx], order=1) - ground0)
        block = shade_top(every, NEAR, to) + every - ground0
        free = sun_near[..., i_]
        s_ = np.maximum(s_, np.where(free < .02, np.maximum(block, 2.5), (1 - free) * .16))
        out.append((np.sqrt(np.clip(ndimage.gaussian_filter(np.maximum(s_, 0), .5) / SHADE_MOST, 0, 1)) * 255 + .5).astype(np.uint8))
    land.picture('shade_near_a.png', np.dstack(out[:4]))
    land.picture('shade_near_b.png', np.dstack(out[4:]))


# ------------------------------------------------------------ and write it all
dist = np.maximum(r_ - 90, 60)
gone = inside_rock | (ndimage.minimum_filter((d_rock < -3).astype(np.uint8), 5) > 0) & ~hall
gone_far = ndimage.binary_erosion(all_tops > far + 6, iterations=3)
r_near = np.hypot(q[..., 0], q[..., 1])
tol = np.clip(.045 + .016 * np.maximum(d - 3, 0), .045, 1.1) * np.where(near < -.8, 4., 1) * np.where(hall, .8, 1)
tol = np.where(np.abs(near) < .32, np.minimum(tol, .10 + .0010 * np.maximum(r_near - 60, 0)), tol)      # the line where water and land meet is drawn by this table alone
land.ground(far, near, .0085 * dist * np.where((np.abs(p) < 250).all(-1), 40, 1), tol, None, (6, 6), gone, gone_far)
# the banks once more and much plainer, for their picture in the water (towers.gd)
held = np.zeros((N, N), bool)
held[[0, -1], ::64] = held[::64, 0] = held[::64, -1] = True
gv, gt = kit.few(near, NEAR, np.where(gone | (near < -1) | (e > 75), 50., np.clip(tol * 2.5, .30, 2.)), held, None)
gq = np.round((gv[:, [0, 2]] / NEAR + .5) * (N - 1)).astype(int)
gt = gt[(gv[gt][:, :, 1].max(1) > -.1) & (e[gq[:, 1], gq[:, 0]][gt].min(1) < 60) & ~gone[gq[:, 1], gq[:, 0]][gt].all(1)]
gz_, gx_ = np.gradient(near, CELL_NEAR)
gt, gv, gq = kit.thin.used(gt, gv, gq)
land.shape('glass_near', gv, unit(np.stack([-gx_[gq[:, 1], gq[:, 0]], np.ones(len(gq)), -gz_[gq[:, 1], gq[:, 0]]], 1)), gt, 'near')
say('triangles', land.tris['near'], land.tris['far'], 'in the water', {k_: v_ for k_, v_ in land.tris.items() if k_.startswith('glass')})
pictures()
say('shade')
clouds.puffs(land.file('puffs.png'), low=1300, high=2250, cover=.60, long=2700, flat=.6, seed=58, dense=.006)
land.png_import('puffs.png')
shape.skyline(land.file('horizon.png'))
land.png_import('horizon.png')
g = np.random.default_rng(9)
veils = []
for n, t_ in {**shape.TOWERS, **FARS}.items():                  # torn mist between the towers and on their shoulders
    cx, cz, R_1, H_ = t_['domes'][0][:4]
    r = np.hypot(cx, cz)
    for _ in range(2 if r > 300 else 1):
        if g.random() < (.75 if r > 240 else .45):
            a_ = np.arctan2(-cz, -cx) + g.uniform(-1.3, 1.3)
            hh = g.uniform(16, 34) * (.8 + r / 1500)
            veils.append([cx + np.cos(a_) * R_1 * 1.25, H_ * g.uniform(.12, .72), cz + np.sin(a_) * R_1 * 1.25, hh * g.uniform(3., 5.5), hh, g.random(), g.uniform(.5, .95), 0])
land.told['veils'] = np.round(np.array(veils, float), 2).tolist()
mist = []
for i in range(0, len(RV), 9):                                 # and low banks of it on the river
    if np.abs(RV[i]).max() < 700:
        for _ in range(1 if np.abs(RV[i]).max() < 260 else 2):
            c_ = RV[i] + g.uniform(-.9, .9) * HF[i] * unit(g.normal(0, 1, 2))
            mist.append([*c_, g.uniform(38, 84), g.uniform(5., 11.)])
land.told['mist'] = np.round(np.array(mist), 1).tolist()
floor = np.where(hall & (hall_d > -.2), rock.FLOOR, near)
floor = np.where((d < 1.55) & on_ferry, DECK, floor)
u2, w2 = u_, np.abs(w_)
floor = np.where((w2 < 1.8) & (u2 > -.1) & (u2 < 5.4), np.maximum(floor, top_step - .21 * np.floor(np.clip((u2 + .1) / .62, 0, 8)) - .02), floor)
land.told['spots'] = dict(camp=[*shape.CAMP[:1], float(at(near, shape.CAMP[None], NEAR)[0]), shape.CAMP[1]], fig=F0.tolist(), landing=[LANDING[0], top_step, LANDING[1]], hall=[-107., rock.FLOOR, 112.],
                          ferry_a=[A[0], DECK, A[1]], ferry_b=[B[0], DECK, B[1]], moon=[shape.MOON[0], shape.MOON[2], shape.MOON[1]])
land.told['spots'] = {k_: [round(float(v_), 2) for v_ in v] for k_, v in land.told['spots'].items()}
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(floor, WAY, NEAR), WAY[:, 1]]), 2).tolist()
land.save(floor)
say('done')

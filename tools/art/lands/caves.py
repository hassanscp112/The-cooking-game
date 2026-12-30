"""The friendly caves: a pale limestone hill with a way through it, wide enough for the cart. Light falls through holes in the roof onto a clear pool and a small garden,
a dark low hall has a sky of glow-worms, and lamps stand along the way. The east mouth opens in a green land, the west one in a dry one, so the cave can join two lands.
Real places it was looked at from: Postojna in Slovenia (pale lime, straws, curtains), Devetashka in Bulgaria (holes in the roof), Melissani in Greece (the pool under
the hole), Waitomo in New Zealand (glow-worms)."""
import os
import sys
import time

import numpy as np
from scipy import ndimage

import caves_rock as rock
import caves_shape as shape
import caves_things as things
import clouds
import landkit as kit
import tiles
from landbuild import Land
from landkit import CELL_FAR, CELL_NEAR, FAR, N, NEAR, at, join_tables, noise, rim, smax, smin, step, table, unit

T = time.time()
TILES = {
    'wall': ('rock_boulder_dry', .32, 1.18, (.99, 1., .99), None, .7),
    'lime': ('Snow006', .08, 1.0, (1.0, 1., .98), None, .9),
    'moss': ('rocky_terrain_02', .80, .95, (.90, 1.06, .74), None, .6),
    'gravel': ('stadium_limestone_gravel_floor', .50, 1.08, (1.03, 1., .93), None, .6),
    'silt': ('sand_01', .45, 1.02, (1.02, 1., .92), None, .7),
    'grass': ('Ground037', .72, .60, (.80, 1.04, .62), None, .75),
    'meadow': ('rocky_terrain_02', .80, 1.28, (.92, 1.06, .78), None, .6),
    'dry': ('withered_grass', .75, .85, (1.06, .98, .76), None, .6),
    'red': ('red_laterite_soil_stones', .75, 1.35, (1.04, .92, .82), None, .6),
    'path': ('grass_path_2', .55, .78, (1.05, .98, .88), None, .6),
    'crag': ('Rock026', .45, .95, (1.04, 1., .92), None, .4),
    'bark': ('bark_dark-rough', .70, .98, (1.05, .96, .84), None, 0.),
    'pebbles': ('gray_rocks', .45, .95, (1.04, 1., .93), None, .3),
}
say = lambda *a: print('%5.1f s' % (time.time() - T), *a, flush=True)
GREY = 'grey' in sys.argv
land = Land('caves')
SCANS = [os.path.join(os.environ.get('SCANS', '/mnt/project-files/cc0/'), d) for d in ('scans-caves', 'scans-lands', 'scans', 'scans-rainforest')]

if 'tiles' in sys.argv or not os.path.exists(land.file('tiles.png')):
    print(tiles.pile(SCANS, TILES, land.file('tiles.png'), {'wood': tiles.crowns(4, (.10, .15, .08), (.20, .26, .12), None, 640, (8, 17))}, '/tmp/caves_tiles.jpg'))
# ------------------------------------------------------------ the open land round it, plain: in the big map this is the neighbours'
WAY = shape.WAY


def open_land(p):
    """how high the land lies without the hill"""
    r = np.hypot(p[..., 0], p[..., 1])
    d, _, _ = kit.line_far(p, WAY[::6])
    roll = 1.1 + 34 * step(150, 900, r) * (.45 + noise(p, 420, 3, 3)) + 7 * step(120, 300, r) * (.3 + noise(p, 130, 4, 3))
    hills = step(700, 1900, r) * (150 + 260 * noise(p, 760, 5, 5, .5, kind='crest'))
    h = roll + hills * step(-300, 900, p[..., 0]) + .38 * hills * step(300, -900, p[..., 0])
    flat = step(26, 150, d) * step(60, 260, r) + .0
    return 1.1 + (h - 1.1) * flat + (.5 * noise(p, 22, 6, 3) + .12 * noise(p, 5, 7, 2)) * step(2.2, 9, d)


pf, pn = table(FAR), table(NEAR)
far = open_land(pf)
near_open = open_land(pn)
near = shape.hill(pn, near_open)
k = rim()
near = near * k + kit.finer(far) * (1 - k)
far, near = join_tables(far, near)
say('land', near.max())

plan, vol = shape.build(lambda p: at(near, p, NEAR))
say('cave', vol.v.shape)

# ------------------------------------------------------------ its skin: inside, and outside only round the mouths and the holes
v, n, t = vol.skin()
xz = v[:, [0, 2]]
hill_ = at(near, xz, NEAR)


def beyond_(p):
    return np.max([(p - m) @ to for m, to in ((shape.EAST, shape.TO_EAST), (shape.WEST, shape.TO_WEST))], axis=0)


def collar(p):
    """how far inside the parts a place lies whose outside is this rock too (metres); everywhere else the hill is ground"""
    out = np.full(p.shape[:-1], -99.)
    for m, to, w in ((shape.EAST, shape.TO_EAST, 25.), (shape.WEST, shape.TO_WEST, 24.)):
        r = p - m
        a, c = r @ to, np.abs(r @ np.array([-to[1], to[0]]))
        out = np.maximum(out, np.minimum(np.minimum(a + 13, 9 - a), w - c))
    for c, a, b, _ in shape.HOLES:
        out = np.maximum(out, a + 5.5 - np.linalg.norm(p - c, axis=-1))
    return out + 1.2 * noise(p, 6, 201, 2)


air = plan.at(plan.inside, xz)
roof = shape.FLOOR + plan.at(plan.roof, xz)
fl = plan.at(plan.floor, xz)
hole = np.min([np.linalg.norm(xz - c, axis=1) / a for c, a, b, _ in shape.HOLES], axis=0)
beyond = np.max([(xz - m) @ to for m, to in ((shape.EAST, shape.TO_EAST), (shape.WEST, shape.TO_WEST))], axis=0)
outer = rock._sample(vol.inner, vol.lo, 1 / vol.cell, np.ascontiguousarray(v, float)) < 0
outer |= (hole < 2.2) & (v[:, 1] > 25.2) | (beyond > 3)
ring = collar(xz)
both = outer[t].sum(1) >= 2
keep = ~both | (ring[t].max(1) > 0)
ins, outs = t[~both], t[both & keep]
say('skin', len(ins), len(outs))
walk = np.min([np.linalg.norm(v[:, [0, 2]] - q, axis=1) for q in WAY[175:450:3]], axis=0)
high = np.abs(v[:, 1] - 2.6)
may = np.clip(.022 + .0048 * np.maximum(np.hypot(walk, high) - 3, 0), .022, .15)
may[np.intersect1d(ins, outs)] = 0                            # where the wall inside meets the rock outside both keep their corners, or the sky shows between them
pieces = {}
dive = lambda p: np.outer(1.1 * step(1.7, .3, collar(p[:, [0, 2]]) + .7 * noise(p[:, [0, 2]], 1.7, 215, 2)), [0, 1., 0])      # the edge of the rock outside goes under the ground beside it
for name, tri, soft in (('in', ins, 1.), ('out', outs, 1.7)):
    q, a, b = kit.thin.used(tri.astype(np.uint32), v if name == 'in' else v - dive(v), may)
    if name == 'out':
        b = np.where((collar(a[:, [0, 2]]) < 2.6) & (vol.faces(a)[:, 1] > .8), .035 / soft, b)
    b2 = b * soft
    tt, vv = rock.lighter(a, q, b2)
    vv = np.asarray(vv, float)
    vv = vv if name == 'in' else vv + dive(vv)                 # for its light it comes up once more
    pieces[name] = (vv, rock.flipped(vol, vv, tt))
    print(name, len(tt), 'triangles')

LAMPS = things.lamps(plan)
fine, sheets = [], []                                         # the stairs of small basins are a finer skin of their own, laid over the rough rock
for v_, t_, w_ in shape.basins(plan):
    q, a = np.unique(t_, return_inverse=True)
    tt, vv = rock.lighter(v_[q], a.reshape(-1, 3), np.full(len(q), .024), .009)
    fine.append((np.asarray(vv, float), np.asarray(tt, np.int64)))
    for a_, b_, c_ in w_:
        b_, a_, c_ = kit.thin.used(kit.thin.thinner(a_, np.zeros((len(a_), 2)), c_[:, None] * .6, b_, .05), a_, c_)
        sheets.append((a_, b_, c_))
    print('basins', len(tt), 'triangles, their water', sum(len(b_) for _, b_, _ in sheets))
rough = len(pieces['in'][0])
for vv, tt in fine:
    pieces['in'] = np.concatenate([pieces['in'][0], vv]), np.concatenate([pieces['in'][1], tt + len(pieces['in'][0])])
sv = np.concatenate([pieces['in'][0], pieces['out'][0]]).astype(float)
sn = vol.faces(sv, .5)
m_in = len(pieces['in'][0])
q = pieces['in'][1][(pieces['in'][1] >= rough).all(1)]        # their faces come from themselves, not from the rock
n_ = np.zeros((m_in, 3))
np.add.at(n_, q.ravel(), np.repeat(np.cross(sv[q[:, 1]] - sv[q[:, 0]], sv[q[:, 2]] - sv[q[:, 0]]), 3, 0))
sn[rough:m_in] = unit(n_[rough:] * np.sign(n_[rough:, 1:2] + 1e-9)) if m_in > rough else sn[rough:m_in]
light = rock.Light(vol, sv, sn, LAMPS)
say('light')

# ------------------------------------------------------------ what each corner wears
xz = sv[:, [0, 2]]
walk = np.min([np.linalg.norm(xz - q, axis=1) for q in WAY[40:360:2]], axis=0) if False else kit.line_far(xz, WAY)[0]
sky = light.got[:, 0]
floor_ = plan.at(plan.floor, xz)
lies = step(1.2, .3, sv[:, 1] - floor_) * step(.55, .8, sn[:, 1])
path = step(2.6, 1.7, walk + .5 * noise(xz, 2.3, 211, 2)) * lies
lime = np.clip(plan.lime(sv) * step(.95, .5, np.abs(sn[:, 1])) + .8 * (np.min([np.hypot(sv[:, 0] - c[0], sv[:, 2] - c[1]) - max(c[3], c[4]) for c in shape.COLUMNS], axis=0) < .6), 0, 1)
gour = plan.at((plan.steps > -5).astype(float), xz)
near_gour = np.min([np.linalg.norm(xz - g['top'], axis=1) / (g['many'] * g['wide']) for g in shape.GOURS], axis=0)
lime = np.maximum(lime, step(1.25, 1.0, near_gour) * step(14, 8, sv[:, 1]))
bright = np.clip(sky * 1.4 + .5 * light.own.max(1), 0, 1)
isle = plan.at(plan.isle, xz)
green = np.clip(step(.20, .44, bright + .42 * noise(sv, 4.6, 212, 3)) * step(.05, .65, sn[:, 1] + .3 * noise(sv, 1.6, 213, 2)) * step(-.05, .35, sv[:, 1]), 0, 1)
green = green * (1 - .55 * step(-80, -95, sv[:, 0])) * (1 - .75 * step(-99, -108, sv[:, 0]))      # little of it on the dry side, and less where its ground begins
green = np.maximum(green, step(-.2, 1.2, isle) * step(.10, .5, sv[:, 1]) * (sv[:, 1] < 3)) * (1 - path * .9) * step(1.05, 1.2, near_gour)
land.mossy = (xz[(sn[:, 1] > .6) & (sv[:, 1] < 3)], green[(sn[:, 1] > .6) & (sv[:, 1] < 3)])
lime = lime * step(.5, -9, beyond_(xz))                       # none out in the rain
silt = step(.05, -.25, sv[:, 1]) * step(.5, .8, sn[:, 1])
g_ = lambda x: np.sqrt(np.clip(x, 0, 1))
sun_got = np.where(np.arange(len(sv))[:, None] < m_in, light.got[:, 1:9], light.own)
colour = np.stack([g_(sky), g_(light.got[:, 9]), green, path], 1)
uv = np.stack([lime, silt], 1)


def zone(p):
    """which part of the cave a place belongs to: pieces that are left out when nobody can see them"""
    x, z = p[..., 0], p[..., 2]
    return np.where(x > 47.5, 0, np.where(x > 33 + .25 * (z - 8), 1, np.where(x > -34 + .5 * (z - 6) * (z > 6), 2, np.where(x > -58, 3, np.where(x > -91, 4, 5)))))


straight = np.minimum(light.own.max(1) * 3, 1)                 # does the sun ever get here at all?
for _ in range(2):
    m_ = straight[np.concatenate([pieces['in'][1], pieces['out'][1] + m_in])].max(1)
    np.maximum.at(straight, np.concatenate([pieces['in'][1], pieces['out'][1] + m_in]).ravel(), np.repeat(m_, 3))
ZONES = ['porch', 'bend', 'hall', 'columns', 'still', 'exit']


def put(name, v_, n_, t_, paint, c, uv_, hours, straight):
    land.shape(name, v_, n_, t_, paint, c, uv_)
    a = land.glb.j['meshes'][-1]['primitives'][0]['attributes']
    a['TEXCOORD_1'] = land.glb.acc(np.column_stack([straight, step(-7, .5, beyond_(v_[:, [0, 2]]) + 1.2 * noise(v_, 3, 219, 2))]).astype(np.float32), 'VEC2', 34962)      # UV2
    h = g_(hours)
    for i in range(4):                                         # Godot reads these as CUSTOM0 and CUSTOM1
        a['TEXCOORD_%d' % (2 + i)] = land.glb.acc(h[:, 2 * i:2 * i + 2].astype(np.float32), 'VEC2', 34962)


ti = pieces['in'][1]
z_ = np.where(ti.min(1) >= rough, 2, zone(sv[ti].mean(1)))     # the basins are the hall's
for i, name in enumerate(ZONES):
    tri = ti[z_ == i]
    # the hall is so big that its halves are worth leaving out
    parts = [tri] if name != 'hall' else [tri[(sv[tri].mean(1)[:, 0] > -2) == s] for s in (False, True)]
    for j, one in enumerate(parts):
        if len(one):
            u, back = np.unique(one, return_inverse=True)
            put('cave_%s_%d' % (name, j), sv[u], sn[u], back.reshape(-1, 3), 'cave', colour[u], uv[u], sun_got[u], straight[u])
to_ = pieces['out'][1]
ov = sv[m_in:].copy()
ov = ov - dive(ov)
oc = colour[m_in:].copy()
flat = step(.62, .82, sn[m_in:, 1] + .12 * noise(ov, 4, 214, 2))
oc[:, 2] = np.maximum(flat, step(2.6, 1.8, ov[:, 1]) * step(.5, .8, sn[m_in:, 1])) * np.clip(1.3 - 1.3 * path[m_in:], 0, 1)
from scipy.spatial import cKDTree
gap, twin = cKDTree(sv[:m_in]).query(sv[m_in:])                # at their common edge both wear the same, or the edge shows as a row of teeth
oc[:, 2] = np.where((gap < .01) & (beyond_(sv[m_in:][:, [0, 2]]) < -9), colour[twin, 2], oc[:, 2])
for j, m in enumerate((ov[to_].mean(1)[:, 0] > 48, ov[to_].mean(1)[:, 0] < -70, (ov[to_].mean(1)[:, 0] > -70) & (ov[to_].mean(1)[:, 0] <= 48))):
    u, back = np.unique(to_[m], return_inverse=True)
    put('crag_%s' % ('east', 'west', 'holes')[j], ov[u], sn[m_in:][u], back.reshape(-1, 3), 'crag', oc[u], uv[m_in:][u], sun_got[m_in:][u], straight[m_in:][u])
say('worn')

# ------------------------------------------------------------ water
things.waters(land, plan, shape, sheets)

land.told['sees'] = things.sees(vol, plan, shape, zone, sv[ti].mean(1), z_, near)
# ------------------------------------------------------------ the light in the air, and which places the sun can reach through the holes and the mouths
things.light_grid(land, light, 2.)
things.rooms(land, plan, zone)
things.openings(land, vol, shape)
say('openings')

# ------------------------------------------------------------ the ground outside
d, s, _ = kit.line_far(pn, WAY)
sn_ = np.hypot(*np.gradient(near, CELL_NEAR))
dry = step(10, -84, pn[..., 0] + 26 * noise(pn, 44, 221, 3))    # west of the hill the land is dry
under = collar(pn)
gone = under > 2.8
cave_in = plan.inside
lies_near = np.dstack([dry, step(2.5, 1.5, d + .5 * noise(pn, 2.6, 222, 2)) * step(4.5, 2.5, near - near_open * k - (1 - k) * near), .52 * step(.35, .8, sn_ + .5 * noise(pn, 9, 223, 3)) + .30 * step(.1, .5, noise(pn, 15, 224, 3)), .55 * step(.05, .4, noise(pn, 12, 225, 3)) * (1 - dry)])
sf = np.hypot(*np.gradient(far, CELL_FAR))
dryf = step(60, -160, pf[..., 0] + 90 * noise(pf, 210, 226, 3))
woods = step(.02, .16, noise(pf, 260, 227, 4)) * step(.9, .5, sf)
lies_far = np.dstack([dryf, 0 * dryf, .8 * step(.6, 1., sf + .3 * noise(pf, 60, 228, 3)), woods * (1 - .45 * dryf) * step(300, 420, np.hypot(pf[..., 0], pf[..., 1]))])

land.open_, land.far_, land.woods, land.dryf = near_open * k + near * (1 - k) if False else np.where(k > .5, near_open, near), far, woods, dryf
things.grow(land, near, plan, light, shape, vol, collar, d, dry, say, GREY, SCANS[2])

top_near, top_far = things.shade(near, far, land)
reach = np.maximum(np.hypot(pf[..., 0], pf[..., 1]) - 60, 40)
low = near.copy()                                              # the ground in a mouth must not climb the hill that is cut away there
for m, to in ((shape.EAST, shape.TO_EAST), (shape.WEST, shape.TO_WEST)):
    to = unit(to)
    a_, c_ = (pn - m) @ to, np.abs((pn - m) @ np.array([-to[1], to[0]]))
    low = np.where((gone | (under > 1.2)) & (a_ > -6) & (c_ < 15), np.minimum(near, near_open), low)
low = low - 1.3 * step(1.8, 2.8, under)                        # and what is left of it there lies under the rock
land.ground(far, low, .0075 * reach, np.where((under > -1) & (under < 5), .03, np.clip(.04 + .010 * np.maximum(d - 3, 0), .04, .35)), must_near=(under > 2.9) & (under < 3.7), gone=gone)      # points all along the rim, or one long triangle stands in the mouth like a wall
land.pictures(far, near, lies_far, lies_near, top_far, top_near)
say('ground')
clouds.puffs(land.file('puffs.png'), low=1500, high=2150, cover=.42, long=1900, flat=.45, seed=31, dense=.006)
land.png_import('puffs.png')
clouds.horizon(land.file('horizon.png'), [(.80, .055, 6, .5), (.6, .045, 7, .4)], 21, .0)
land.png_import('horizon.png')
if not os.path.exists(kit.os.path.join(land.where, '../drifting.png')):
    clouds.drifting(kit.os.path.join(land.where, '../drifting.png'))

# ------------------------------------------------------------ where one walks, and write it all
inside = plan.at(plan.inside, pn)
box = (pn[..., 0] > plan.lo[0]) & (pn[..., 0] < plan.hi[0]) & (pn[..., 1] > plan.lo[1]) & (pn[..., 1] < plan.hi[1])
floor = np.where(box & (inside > .2), np.minimum(plan.at(plan.floor, pn), near), near)
floor = np.where(floor < shape.WATER, np.maximum(floor, -.35), floor)      # one wades, nobody sinks
land.told['water'] = shape.WATER
land.told['line'] = np.round(np.column_stack([WAY[:, 0], at(floor, WAY, NEAR), WAY[:, 1]]), 2).tolist()
for name, (a_, b_) in dict(east=shape.EAST, west=shape.WEST, hall=shape.HALL, still=shape.STILL, isle=shape.ISLE, shore=(-9., 5.)).items():
    land.told['spots'][name] = [round(float(q), 2) for q in (a_, at(floor, np.array([[a_, b_]], float), NEAR)[0], b_)]
land.save(floor)
say('done')

"""Builds the place: python build.py SCANS_DIR OUT_DIR
Writes place.glb (shapes) and camp.json (where things stand, how high the ground is, what is solid) for game/world/clearing.gd."""
import base64
import json
import os
import sys
import time

import numpy as np

import camp
import ground
import layout as at
import leaves
import paving
import trees
import water
from kit import Glb, Shape, curve, mat4

SCANS, OUT = sys.argv[1:3]                                    # and --leaves: cut the leaves out of the scans again
os.makedirs(OUT, exist_ok=True)
t0 = time.time()
g = Glb()
mat = {n: g.material(n) for n in ('Ground', 'Bark', 'Leaves', 'Stone', 'Ends', 'Water')}
if not os.path.exists(os.path.join(OUT, 'leaves.png')) or '--leaves' in sys.argv:
    leaves.sheet(SCANS, os.path.join(OUT, 'leaves.png'))

# ------------------------------------------------------------ ground and its height map
skin, high = ground.ground()
skin.put(g, 'Ground', mat['Ground'])
ground.ground_map(high).save(os.path.join(OUT, 'map.png'), optimize=True)
ground.wet_map().save(os.path.join(OUT, 'wet.png'), optimize=True)
CELL, LO, SIZE = .25, np.array([-20., -14.]), (161, 177)
gx, gz = np.meshgrid(LO[0] + CELL * np.arange(SIZE[0]), LO[1] + CELL * np.arange(SIZE[1]))
hm = high(np.stack([gx.ravel(), gz.ravel()], 1))
print('ground from %.2f to %.2f m' % (hm.min(), hm.max()))

# ------------------------------------------------------------ trees
used = sorted({t['kind'] for t in at.TREES})
twigs, creep, wide = {}, {}, {}
for k in used:
    if k == 'Oak':
        # the old one beside the road: its longest limb reaches over the fire
        to = np.arctan2(at.FIRE[2] - at.OAK[1], at.FIRE[0] - at.OAK[0])
        s, tw, cr = trees.tree(71, 2, .98, 13., 8, 6, 1.1, 3.6, (2.6, 5.2), reach_to=to)
    else:
        seed, fine = trees.KINDS[k]
        s, tw, cr = trees.tree(seed, fine)
    twigs[k], creep[k], wide[k] = tw, cr, .98 if k == 'Oak' else .52
    s.put(g, 'Tree_' + k, mat['Bark'])
    leaves.boughs(tw, 50 + len(twigs), 2 if k == 'Oak' else trees.KINDS[k][1]).put(g, 'Leaves_' + k, mat['Leaves'])
for i, t in enumerate(at.TREES):
    x, z = t['at']
    ring = np.array([[np.cos(a), np.sin(a)] for a in np.arange(12) * .5236]) * (1.45 if t['kind'] == 'Oak' else .85 * t['size'])
    y = float(at.height(ring + [x, z]).min()) + .06
    t['y'] = y
    turn = 0. if t['kind'] == 'Oak' else t['turn']
    for part in ('Tree_', 'Leaves_'):
        g.again('%s%s_AT_%d' % (part, t['kind'], i), part + t['kind'], mat4(x, y, z, turn, t['size']))

under = Shape()
for i, t in enumerate(at.TREES):
    if not t['kind'].startswith('Far') and np.hypot(t['at'][0], t['at'][1] - 6) < 15:
        k = t['kind']
        trees.roots(under, t['at'], 0. if k == 'Oak' else t['turn'], t['size'], wide[k], creep[k], lambda q: high(q), 900 + i, at.seen, lambda q: at.brim(q)[0])
under.put(g, 'Roots', mat['Bark'])

# ------------------------------------------------------------ the old road and the stream
near, far = paving.road()
near.put(g, 'Paving', mat['Stone']), far.put(g, 'Paving_Far', mat['Stone'])
water.skin().put(g, 'Water', mat['Water'])
water.stones().put(g, 'Water_Stones', mat['Stone'])

# ------------------------------------------------------------ what grows low and what has fallen
grown = leaves.green_places()
for what in ('Fern', 'Bush'):
    for k in range(3):
        getattr(leaves, what.lower())(80 + k).put(g, '%s_%d' % (what, k), mat['Leaves'])
for i, (what, x, z, size, turn) in enumerate(grown):
    kind = '%s_%d' % (what, i % 3)
    g.again('%s_AT_%d' % (kind, i), kind, mat4(x, float(high([[x, z]])[0]) - .02, z, turn, size))
leaves.litter(high).put(g, 'Litter', mat['Leaves'])

# ------------------------------------------------------------ camp
bark, ends, sat = Shape(), Shape(), Shape()
camp.fire_wood(bark, ends), camp.seats(sat, ends), camp.firewood(bark, ends)
sat.put(g, 'Seats', mat['Bark'])
down, thick = camp.fallen(bark, ends)
bark.put(g, 'Logs', mat['Bark']), ends.put(g, 'Log_Ends', mat['Ends'])
camp.fire_stones().put(g, 'Fire_Stones', mat['Stone'])
camp.rocks().put(g, 'Rocks', mat['Stone'])
g.save(os.path.join(OUT, 'place.glb'))

# ------------------------------------------------------------ what the game has to know
r3 = lambda v: [round(float(x), 3) for x in v]
seats = []
for i, l in enumerate(at.L['logs']):
    a, b, r = at.log_ends(i)
    for u in l['seats']:
        p = a + (b - a) * u
        to = at.FIRE - p
        out = np.cross([0, 1, 0], (b - a) / np.linalg.norm(b - a))
        out *= np.sign(out @ to)
        face = out * .6 + to / np.linalg.norm(to) * [1, 0, 1] * .4             # sits square to the log, turned a little to the fire
        top = round(float(a[1] + r * .9), 3)
        seats.append(dict(at=r3([p[0], 0, p[2]]), high=top, face=round(float(np.arctan2(face[0], face[2])), 3), stand=r3(np.array([p[0], 0, p[2]]) + out * (r + .42)), log=i))
circles = [r3([*t['at'], t['solid']]) for t in at.TREES if np.hypot(t['at'][0], t['at'][1] - 6) < 24]
circles += [r3([x, z, w * .46]) for x, z, w in at.L['rocks']]
bars = []
for i in range(len(at.L['logs'])):
    a, b, r = at.log_ends(i)
    bars.append(dict(a=r3(a), b=r3(b), r=round(r * .93, 3)))
for k in range(0, 15, 3):
    bars.append(dict(a=r3(down[k]), b=r3(down[min(k + 3, 15)]), r=round(float(thick[k + 1]) * .95, 3)))
s0 = at.road.at(np.array([[1., 11.5]]))[0][0]
info = dict(
    fire=r3(at.FIRE), ring=at.RING, seats=seats, path_in=[r3([x, 0, z]) for x, z in curve(at.L['path_in'], .8)],
    road=[r3([*p]) for p in at.road.point(np.arange(1, at.road.s[-1] - 1, .8))], road_half=at.HALF,
    track=[r3([*p]) for p in at.track.point(np.arange(.5, at.track.s[-1], .8))], track_half=at.TRACK_HALF,
    map=list(ground.MAP), clearing=[r3([p[0], max(p[1], at.DIP[2])]) for p in at.CLEARING[::2]], circles=circles, bars=bars, water=water.facts(),
    ground=dict(cell=CELL, x=float(LO[0]), z=float(LO[1]), wide=SIZE[0], long=SIZE[1], mm=base64.b64encode((np.clip(hm, -30, 30) * 1000).round().astype('<i2').tobytes()).decode()))
json.dump(info, open(os.path.join(OUT, 'camp.json'), 'w'), separators=(',', ':'))
print('%d ferns and bushes' % len(grown))
print('%d trees, %d solid rounds, %d seats, %.1f s' % (len(at.TREES), len(circles), len(seats), time.time() - t0))

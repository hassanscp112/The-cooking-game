"""Builds the place: python build.py SCANS_DIR OUT_DIR
Writes place.glb (shapes) and camp.json (where things stand, how high the ground is, what is solid) for game/world/clearing.gd."""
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
import pond_map
import trees
import water
import wild
from kit import Glb, Shape, curve, mat4

SCANS, OUT = sys.argv[1:3]                                    # and --leaves: cut the leaves out of the scans again
os.makedirs(OUT, exist_ok=True)
t0 = time.time()
g = Glb()
mat = {n: g.material(n) for n in ('Ground', 'Bark', 'Leaves', 'Stone', 'Ends', 'Water')}
if not os.path.exists(os.path.join(OUT, 'leaves.png')) or '--leaves' in sys.argv:
    leaves.sheet(SCANS, os.path.join(OUT, 'leaves.png'))
if not os.path.exists(os.path.join(OUT, 'reeds.png')) or '--leaves' in sys.argv:
    leaves.reed_sheet(SCANS, os.path.join(OUT, 'reeds.png'))

# ------------------------------------------------------------ ground and its height map
parts, high, bed = ground.ground()
for n, s in parts.items():
    s.put(g, 'Ground_' + n, mat['Ground'])
ground.ground_map(high).save(os.path.join(OUT, 'map.png'), optimize=True)
ground.wet_map().save(os.path.join(OUT, 'wet.png'), optimize=True)
ground.wide_map().save(os.path.join(OUT, 'map_wide.png'), optimize=True)
pond_map.draw(os.path.join(OUT, 'pond.png'))
ground.crowns().save(os.path.join(OUT, 'crowns.png'), optimize=True)

# ------------------------------------------------------------ trees
used = ['Far_0', 'Far_1', 'Far_2', 'Mid_0', 'Mid_1', 'Mid_2', 'Near_0', 'Near_1', 'Near_2', 'Oak']      # the same three trees in three finenesses, the game picks by distance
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
stand = []
for i, t in enumerate(at.TREES):
    x, z = t['at']
    ring = np.array([[np.cos(a), np.sin(a)] for a in np.arange(12) * .5236]) * (1.45 if t['kind'] in ('Oak', 'Walnut') else .85 * t['size'])
    y = float(at.height(ring + [x, z]).min()) + .06
    t['y'] = y
    turn = 0. if t['kind'] == 'Oak' else t['turn']
    pale = t['kind'].startswith('Wild') and np.hypot(x - at.L['pale_trees'][0], z - at.L['pale_trees'][1]) < at.L['pale_trees'][2]
    # shape (3 is the old oak), place, turn, size, 1: from the approved camp, always fine from there, 2: with pale bark, round the hollow
    stand.append([3 if t['kind'] in ('Oak', 'Walnut') else int(t['kind'][-1]), *(round(float(v), 3) for v in (x, y, z, turn, t['size'])), 2 if pale else int(t['kind'].startswith('Near') or t['kind'] == 'Oak')])
    if np.hypot(x - at.L['islet'][0], z - at.L['islet'][1]) < 1.5:       # the one on the island leans over the water, to the light: straight up and mirrored it would draw a sign with the reeds
        stand[-1].append(.17)

under = Shape()
for i, t in enumerate(at.TREES):
    if not t['kind'].startswith(('Far', 'Wild')) and np.hypot(t['at'][0], t['at'][1] - 6) < 15:
        k = t['kind']
        trees.roots(under, t['at'], 0. if k == 'Oak' else t['turn'], t['size'], wide[k], creep[k], lambda q: high(q), 900 + i, at.seen, lambda q: np.minimum(at.brim(q)[0], at.station(q) - .84))
under.put(g, 'Roots', mat['Bark'])
out_there = {}
for i, t in enumerate(at.TREES):                                       # and shorter ones for every other tree one can walk up to
    k = t['kind']
    if at.bounds([t['at']])[0] > 1.5 or not k.startswith('Far') and not k.startswith(('Wild', 'Walnut')) and np.hypot(t['at'][0], t['at'][1] - 6) < 15:
        continue
    like = 'Oak' if k == 'Walnut' else 'Near_' + k[-1]
    pale = 'Pale_' if k.startswith('Wild') and np.hypot(t['at'][0] - at.L['pale_trees'][0], t['at'][1] - at.L['pale_trees'][1]) < at.L['pale_trees'][2] else ''
    trees.roots(out_there.setdefault(pale + wild.square(t['at']), Shape()), t['at'], t['turn'], t['size'], wide[like], creep[like][:7 if k == 'Walnut' else 5], lambda q: high(q), 1900 + i, lambda p: np.zeros(len(p)), lambda q: np.minimum(at.brim(q)[0], at.pond(q) + .3), k != 'Walnut', 9)
for n, s in out_there.items():
    s.put(g, 'Roots_' + n, mat['Bark'])

# ------------------------------------------------------------ the old road and the stream
for k, s in enumerate(paving.road()):
    s.put(g, 'Paving_%d' % k, mat['Stone'])
water.skin().put(g, 'Water', mat['Water'])
water.stones().put(g, 'Water_Stones', mat['Stone'])
wild.pond_skin().put(g, 'Pond', mat['Water'])
wild.jetty().put(g, 'Jetty', mat['Bark'])
for n, s in wild.cliff().items():
    s.put(g, 'Cliff_' + n, mat['Stone'])
storm, cut = Shape(), Shape()
storm_bars = wild.windfall(storm, cut)
wild.stumps(storm, cut)
storm.put(g, 'Windfall', mat['Bark']), cut.put(g, 'Windfall_Ends', mat['Ends'])
gates = []
for k in range(len(at.L['gates'])):
    s, leaf, where = wild.gate(k)
    s.put(g, 'Gate_' + where['name'], mat['Bark'])
    for side, l in zip('LR', leaf):
        l.put(g, 'Gate_%s_%s' % (where['name'], side), mat['Bark'])
    gates.append(where)
hull, glow = wild.lantern()
hull.put(g, 'Lamp', mat['Bark']), glow.put(g, 'Lamp_Glow', mat['Bark'])
for n, s in wild.stones().items():
    s.put(g, 'Stones_' + n, mat['Stone'])

# ------------------------------------------------------------ what grows low and what has fallen
grown = leaves.green_places()
grown += leaves.wild_green(grown)
for what in ('Fern', 'Bush'):
    for k in range(3):
        getattr(leaves, what.lower())(80 + k).put(g, '%s_%d' % (what, k), mat['Leaves'])
for i, (what, x, z, size, turn) in enumerate(grown):
    kind = '%s_%d' % (what, i % 3)
    g.again('%s_AT_%d' % (kind, i), kind, mat4(x, float(high([[x, z]])[0]) - .02, z, turn, size))
leaves.litter(high).put(g, 'Litter', mat['Leaves'])
for n, s in leaves.wild_litter(high).items():
    s.put(g, 'Litter_' + n, mat['Leaves'])
for n, s in leaves.pond_plants().items():
    s.put(g, 'Reeds_' + n, mat['Leaves'])

# ------------------------------------------------------------ camp
bark, ends, sat, burn, burn_ends = (Shape() for _ in range(5))
camp.fire_wood(burn, burn_ends), camp.seats(sat, ends)
pile = camp.firewood(bark, ends)
burn.put(g, 'Fire_Wood', mat['Bark']), burn_ends.put(g, 'Fire_Wood_Ends', mat['Ends'])      # on their own: fire/ takes them away and puts in what really burns
sat.put(g, 'Seats', mat['Bark'])
down, thick = camp.fallen(bark, ends)
bark.put(g, 'Logs', mat['Bark']), ends.put(g, 'Log_Ends', mat['Ends'])
camp.fire_stones().put(g, 'Fire_Stones', mat['Stone'])
camp.ember_stones().put(g, 'Fire_Stones_Embers', mat['Stone'])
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
circles = [r3([*t['at'], t['solid']]) for t in at.TREES if at.bounds([t['at']])[0] < 2.5]
circles += [r3([x, z, w * .46]) for x, z, w in at.L['rocks']]
circles += [r3([x, z, w * .56]) for x, z, w, _ in at.L['stumps']]
bars = []
for i in range(len(at.L['logs'])):
    a, b, r = at.log_ends(i)
    bars.append(dict(a=r3(a), b=r3(b), r=round(r * .93, 3)))
for k in range(0, 15, 3):
    bars.append(dict(a=r3(down[k]), b=r3(down[min(k + 3, 15)]), r=round(float(thick[k + 1]) * .95, 3)))
bars += [dict(a=r3(a), b=r3(b), r=r) for a, b, r in pile] + storm_bars
may, far = wild.walk(gates)
info = dict(
    fire=r3(at.FIRE), ring=at.RING, seats=seats, embers=r3(at.EMBERS), wood=at.L['wood'], path_in=[r3([x, 0, z]) for x, z in curve(at.L['path_in'], .8)],
    road=[r3([*p]) for p in at.road.point(np.arange(1 - .8 * int((-at.road.s[0]) / .8), at.road.s[-1] - 1, .8))], road_half=at.HALF,
    track=[r3([*p]) for p in at.track.point(np.arange(.5, at.track.s[-1], .8))], track_half=at.TRACK_HALF,
    map=list(ground.MAP), map_wide=list(ground.WIDE), clearing=[r3([p[0], max(p[1], at.DIP[2])]) for p in at.CLEARING[::2]], trees=stand, walk=may, gates=gates, gather=wild.spots(far), **wild.facts(), circles=circles, bars=bars, water=water.facts(),
    ground=wild.table(high, bed, (-24., -14.), .25, (177, 177)), ground_wide=wild.table(high, bed, (-66., -46.), .5, (217, 189)))
json.dump(info, open(os.path.join(OUT, 'camp.json'), 'w'), separators=(',', ':'))
print('%d ferns and bushes' % len(grown))
print('%d trees, %d solid rounds, %d seats, %.1f s' % (len(at.TREES), len(circles), len(seats), time.time() - t0))

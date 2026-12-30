"""Builds the place: python build.py SCANS_DIR OUT_DIR
Writes place.glb (shapes) and camp.json (where things stand, how high the ground is, what is solid) for game/world/clearing.gd."""
import json
import os
import sys
import time

import numpy as np

import camp
import ground
import join
import kit
import layout as at
import leaves
import paving
import pond_map
import trees
import water
import wild
from join import ROAD, WORN, wears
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
join.sheet(os.path.join(OUT, '..', 'scans'), os.path.join(OUT, 'tiles.png'))
earth = join.Joined('Ground', 24, 6)                         # in squares, so that what is behind one's back is not drawn. Bigger squares: fewer draws, more triangles
land = join.Joined('Land', 16, 12)                           # seen as far as the mist lets pass
near = join.Joined('Near', 16, 12)                           # small things, only seen from nearby
low = join.Joined('Low', 16, 12)                             # what grows low and the fallen leaves out in the forest
BARK, STONE = wears('bark', 'moss', 'moss'), wears('stone', 'moss', 'moss')
ROOT, PALE_ROOT = wears('bark', 'moss', 'mud'), wears('moss', 'pale', 'mud')

# ------------------------------------------------------------ ground and its height map
parts, high, bed, earth_at = ground.ground()                    # the last: the earth one sees, under stones and water
seam = {}
for n, s in parts.items():
    s, edge = s.cut(lambda p: at.past(p[:, [0, 2]]) - at.BEYOND['ground'])      # from there on lies the next land, and it begins with the same points
    seam |= {tuple(round(float(x), 5) for x in p): 0 for p in edge}
    if not s.v:
        continue
    v = np.concatenate(s.v)[:, [0, 2]]
    fine = (v.min(0) + .8 >= ground.MAP[:2]).all() and (v.max(0) - .8 <= np.add(ground.MAP[:2], ground.MAP[2])).all()
    earth.add(s, [0 if fine else 1, 0])                      # which of the two maps says what lies there
earth.put(g, mat['Ground'], (.005, .025, .05), hold=lambda v: np.abs(at.past(v[:, [0, 2]]) - at.BEYOND['ground']) < .001)               # the first of these is what one sees before one's feet; as it is, things only lie on it
ground.ground_map(high).save(os.path.join(OUT, 'map.png'), optimize=True)
ground.wet_map().save(os.path.join(OUT, 'wet.png'), optimize=True)
ground.wide_map().save(os.path.join(OUT, 'map_wide.png'), optimize=True)
pond_map.draw(os.path.join(OUT, 'pond.png'))
ground.crowns().save(os.path.join(OUT, 'crowns.png'), optimize=True)

# ------------------------------------------------------------ trees
twigs, creep, wide = {}, {}, {}
for i, k in enumerate(('Far_0', 'Far_1', 'Far_2', 'Near_0', 'Near_1', 'Near_2', 'Oak')):      # the same three trees near and far, and in between the near one with fewer corners. The game picks by distance
    if k == 'Oak':
        # the old one beside the road: its longest limb reaches over the fire
        to = np.arctan2(at.CAMP_FIRE[2] - at.OAK[1], at.CAMP_FIRE[0] - at.OAK[0])
        s, tw, cr = trees.tree(71, 2, .98, 13., 8, 6, 1.1, 3.6, (2.6, 5.2), reach_to=to)
    else:
        seed, fine = trees.KINDS[k]
        s, tw, cr = trees.tree(seed, fine)
    twigs[k], creep[k], wide[k] = tw, cr, .98 if k == 'Oak' else .52
    if k[0] == 'N':
        creep['Mid' + k[4:]], wide['Mid' + k[4:]] = cr, .52
    s.put(g, 'Tree_' + k, mat['Bark'], BARK, **(dict(itself=(.07, -9.)) if k[0] == 'F' else dict(itself=(.012, 3.4), far=(.022, .045))))
    dice = 51 + i + 3 * (i > 2)
    leaves.boughs(tw, dice, 0 if k[0] == 'F' else 2).put(g, 'Leaves_' + k, mat['Leaves'])
    if k[0] == 'N':
        leaves.boughs(tw, dice, 2, True).put(g, 'Leaves_%s_L2' % k, mat['Leaves'])
stand = []
theirs = lambda t: at.past([t['at']])[0] > 0 and t['at'][0] > 14        # behind the east gate the next land has trees of its own. The dice are thrown for these all the same
for i, t in enumerate(at.TREES):
    x, z = t['at']
    ring = np.array([[np.cos(a), np.sin(a)] for a in np.arange(12) * .5236]) * (1.45 if t['kind'] in ('Oak', 'Walnut') else .85 * t['size'])
    y = float(at.height(ring + [x, z]).min()) + .06
    t['y'] = y
    turn = 0. if t['kind'] == 'Oak' else t['turn']
    pale = t['kind'].startswith('Wild') and np.hypot(x - at.L['pale_trees'][0], z - at.L['pale_trees'][1]) < at.L['pale_trees'][2]
    if theirs(t):
        continue
    # shape (3 is the old oak), place, turn, size, 1: from the approved camp, always fine from there, 2: with pale bark, round the hollow
    stand.append([3 if t['kind'] in ('Oak', 'Walnut') else int(t['kind'][-1]), *(round(float(v), 3) for v in (x, y, z, turn, t['size'])), 2 if pale else int(t['kind'].startswith('Near') or t['kind'] == 'Oak')])
    if np.hypot(x - at.L['islet'][0], z - at.L['islet'][1]) < 1.5:       # the one on the island leans over the water, to the light: straight up and mirrored it would draw a sign with the reeds
        stand[-1].append(.17)

under = Shape()
for i, t in enumerate(at.TREES):
    if not t['kind'].startswith(('Far', 'Wild')) and np.hypot(t['at'][0], t['at'][1] - 6) < 15:
        k = t['kind']
        trees.roots(under, t['at'], t['y'], 0. if k == 'Oak' else t['turn'], t['size'], wide[k], creep[k], lambda q: high(q), 900 + i, at.seen, lambda q: np.minimum(at.brim(q)[0], at.station(q) - .84))
land.add(under.dug_in(earth_at), ROOT)
out_there = {}
for i, t in enumerate(at.TREES):                                       # and shorter ones for every other tree one can walk up to
    k = t['kind']
    if theirs(t) or at.bounds([t['at']])[0] > 1.5 or not k.startswith('Far') and not k.startswith(('Wild', 'Walnut')) and np.hypot(t['at'][0], t['at'][1] - 6) < 15:
        continue
    like = 'Oak' if k == 'Walnut' else 'Near_' + k[-1]
    pale = 'Pale_' if k.startswith('Wild') and np.hypot(t['at'][0] - at.L['pale_trees'][0], t['at'][1] - at.L['pale_trees'][1]) < at.L['pale_trees'][2] else ''
    trees.roots(out_there.setdefault(pale + wild.square(t['at']), Shape()), t['at'], t['y'], t['turn'], t['size'], wide[like], creep[like], lambda q: high(q), 1900 + i, lambda p: np.zeros(len(p)), lambda q: np.minimum(at.brim(q)[0], at.pond(q) + .3), k != 'Walnut', pale != '')
for n, s in out_there.items():
    near.add(s.dug_in(earth_at), PALE_ROOT if n.startswith('Pale') else ROOT)

# ------------------------------------------------------------ the old road and the stream
for k, s in enumerate(paving.road()):
    land.add(s.dug_in(earth_at), wears('stone', 'mud', 'moss', ROAD))
water.skin().put(g, 'Water', mat['Water'])
land.add(water.stones().dug_in(earth_at), wears('stone', 'mud', 'moss', WORN))
wild.pond_skin().put(g, 'Pond', mat['Water'])
wild.jetty().put(g, 'Jetty', mat['Bark'], wears('wood', 'bark', 'moss'))
for n, s in wild.cliff().items():
    land.add(s.dug_in(earth_at), STONE)
storm, cut = Shape(), Shape()
storm_bars = wild.windfall(storm, cut)
wild.stumps(storm, cut)
land.add(storm.dug_in(earth_at), BARK), land.add(cut.dug_in(earth_at), wears('log_end', 'burned', 'moss'))
hull, glow = wild.lantern()
gates = []
for k in range(len(at.L['gates'])):
    s, leaf, where = wild.gate(k)
    land.add(s.dug_in(earth_at), BARK)
    for side, l in zip('LR', leaf):
        l.put(g, 'Gate_%s_%s' % (where['name'], side), mat['Bark'], BARK)
    for x, y, z in where['lamps']:
        s = Shape()
        s.take(hull, mat4(x, y, z))
        land.add(s, wears('iron', 'burned', 'moss'))
    gates.append(where)
glow.put(g, 'Lamp_Glow', mat['Bark'])
for n, s in wild.stones().items():
    near.add(s.dug_in(earth_at), STONE)
land.put(g, mat['Bark'], (.03, .06)), near.put(g, mat['Bark'], (.03,))

# ------------------------------------------------------------ what grows low and what has fallen
grown = leaves.green_places()
grown += leaves.wild_green(grown)
more = leaves.on_the_banks(grown)
plants = {(what, k): getattr(leaves, what.lower())(80 + k) for what in ('Fern', 'Bush') for k in range(3)}
for i, (what, x, z, size, turn) in enumerate(grown + more):
    if at.past([[x, z]])[0] > at.BEYOND['ground']:
        continue
    s = Shape()
    s.take(plants[what, i % 3], mat4(x, float(high([[x, z]])[0]) - .02, z, turn, size))
    low.add(s, [0, 0])
def lying(s):                                                 # fallen leaves do not sway, and throw no shade
    s.c = [c * [1, 0, 1, 1] for c in s.c]
    return s
low.add(lying(leaves.litter(high)), [0, ROAD])
for n, s in leaves.wild_litter(high).items():
    low.add(lying(s), [0, ROAD])
low.put(g, mat['Leaves'], (.03,), lambda w: w[:, 1] == ROAD)
for n, s in leaves.pond_plants().items():
    s.put(g, 'Reeds_' + n, mat['Leaves'])

# ------------------------------------------------------------ camp
bark, ends, sat, burn, burn_ends = (Shape() for _ in range(5))
camp.fire_wood(burn, burn_ends), camp.seats(sat, ends)
camp.fire_wood(bark, ends, at.CAMP_FIRE)                      # the travelers' own burns by itself
pile = camp.firewood(bark, ends)
END = wears('log_end', 'burned', 'moss')
burn.put(g, 'Fire_Wood', mat['Bark'], wears('bark', 'burned', 'moss')), burn_ends.put(g, 'Fire_Wood_Ends', mat['Ends'], END)      # on their own: fire/ takes them away and puts in what really burns
down, thick = camp.fallen(bark, ends)
logs = join.Joined('Logs', 0, 0)                              # the camp: logs, seats, the ring of stones, rocks. fire/fire.gd takes the pile of wood out of it
for s, w in ((bark, wears('bark', 'burned', 'moss')), (ends, END), (sat, wears('bark', 'wood', 'moss')), (camp.fire_stones(), wears('stone', 'burned', 'moss')), (camp.fire_stones(at.CAMP_FIRE, False), wears('stone', 'burned', 'moss')), (camp.ember_stones(), wears('stone', 'burned', 'moss')), (camp.rocks(), STONE)):
    logs.add(s.dug_in(earth_at), w)
logs.put(g, mat['Bark'])
g.save(os.path.join(OUT, 'place.glb'))

# ------------------------------------------------------------ what the game has to know
r3 = lambda v: [round(float(x), 3) for x in v]
seats = []
for i, l in enumerate(at.L['logs']):
    a, b, r = at.log_ends(i)
    for u in l['seats']:
        p = a + (b - a) * u
        to = at.CAMP_FIRE - p
        out = np.cross([0, 1, 0], (b - a) / np.linalg.norm(b - a))
        out *= np.sign(out @ to)
        face = out * .6 + to / np.linalg.norm(to) * [1, 0, 1] * .4             # sits square to the log, turned a little to the fire
        top = round(float(a[1] + r * .9), 3)
        seats.append(dict(at=r3([p[0], 0, p[2]]), high=top, face=round(float(np.arctan2(face[0], face[2])), 3), stand=r3(np.array([p[0], 0, p[2]]) + out * (r + .42)), log=i))
circles = [r3([*t['at'], t['solid']]) for t in at.TREES if at.bounds([t['at']])[0] < 2.5 and not theirs(t)]
at_ground = lambda x, z: float(at.height([[x, z]])[0])
circles += [r3([x, z, w * .46, at_ground(x, z) + w * .34]) for x, z, w in at.L['rocks']]           # low ones have a fourth number: how high their top is
circles += [r3([x, z, w * .56, at_ground(x, z) + tall]) for x, z, w, tall in at.L['stumps']]
bars = []
for i in range(len(at.L['logs'])):
    a, b, r = at.log_ends(i)
    bars.append(dict(a=r3(a), b=r3(b), r=round(r * .93, 3)))
for k in range(0, 15, 3):
    bars.append(dict(a=r3(down[k]), b=r3(down[min(k + 3, 15)]), r=round(float(thick[k + 1]) * .95, 3)))
bars += [dict(a=r3(a), b=r3(b), r=r) for a, b, r in pile] + storm_bars
line = at.road.point(np.arange(1 - .8 * int((-at.road.s[0]) / .8), at.road.s[-1] - 1, .8))
line = np.concatenate([line[(at.past(line) < at.past(at.BEYOND['road'][:1])[0] - .4)], at.BEYOND['road']])      # and on along the street
may, far = wild.walk(gates)
wade, _ = wild.walk(gates, True)
info = dict(
    fire=r3(at.FIRE), camp_fire=r3(at.CAMP_FIRE), ring=at.RING, ring_cook=at.COOK, seats=seats, embers=r3(at.EMBERS), wood=at.L['wood'], path_in=[r3([x, 0, z]) for x, z in curve(at.L['path_in'], .8)],
    road=[r3([*p]) for p in line], road_half=at.HALF,
    track=[r3([*p]) for p in at.track.point(np.arange(.5, at.track.s[-1], .8))], track_half=at.TRACK_HALF,
    map=list(ground.MAP), map_wide=list(ground.WIDE), clearing=[r3([p[0], max(p[1], at.DIP[2])]) for p in at.CLEARING[::2]], trees=stand, walk=may, wade=wade, gates=gates, gather=wild.spots(far, grown), **wild.facts(), circles=circles, seam=sorted(map(list, seam), key=lambda p: p[0] * at._way[1] - p[2] * at._way[0]), bars=bars, water=water.facts(),
    ground=wild.table(high, bed, (-24., -24.), .25, (177, 177)), ground_wide=wild.table(high, bed, (-66., -46.), .5, (217, 189)))
json.dump(info, open(os.path.join(OUT, 'camp.json'), 'w'), separators=(',', ':'))
print('%d ferns and bushes, %d faces left out because they lie in the earth' % (len(grown), kit.dug_in[0]))
print('%d trees, %d solid rounds, %d seats, %.1f s' % (len(stand), len(circles), len(seats), time.time() - t0))

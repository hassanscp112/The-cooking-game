"""Builds the village: python build.py OUT_DIR
Writes village.glb (shapes) and village.json (where things stand, how high the ground is, what is solid) for game/village/."""
import base64
import json
import os
import subprocess
import sys
import time

import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

import bread_oven
import bridge_ravine
import ravine_rock
import bridge_roofed
import fields
import houses
import land_things
import plan as at
import rooms_far
import settle
import sky
import thin
import things
import growing
from kit import Glb, mat4, step, store
from houses import up3
from shapes import ONE, PLAIN, Pile, quad, slab, wears
import stand

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
t0 = time.time()
g = Glb(2048)
g.b = bytearray()                                            # grows in place
thin.LIGHT, thin.PHOTO = .04, .06                              # from further away a shade that is a little off counts less than a shape
mat = g.material('Land')
WEAR = dict(grass=('earth', 'moss'), earth=('moss',), plaster=('field', 'moss'), straw=('straw', 'moss'), field=('field', 'moss'), stone=('stone', 'moss'), cobble=('cobble', 'moss'), wood=('wood', 'moss'), beam=('beam', 'moss'),
            pale=('pale', 'moss'), bark=('bark', 'moss'))         # what looks through where the corner colours say so
wearing = lambda stuff: wears(*stuff.split('>')) if '>' in stuff else wears(stuff, *WEAR.get(stuff.partition(':')[0], ()))      # 'earth>hay>moss': these three, and the corners say how much of each
glass = []
leaves, leafage, blades = [], [], []                                       # what grows, in the world's frame: cards with plants.png, and blades of grass
smoke, flaps, plain = [], {}, {}
bars = []


parts = []                                                     # [name, pile, where]
lamps = []
stops, low = [], []


def put(name, pile, m=None):
    s = pile.of.pop('%glass', None)                              # window glass is one piece for the whole village, see craft.glass
    if s and s.v:
        glass.append(([v if m is None else v @ m[:3, :3].T + m[:3, 3] for v in s.v], s.u, s.c))
    for k in [k for k in pile.of if k[0] in '@~']:                # plants are pieces of their own
        s = pile.of.pop(k)
        (leafage if k[0] == '@' else blades).append((k[1:], [v if m is None else v @ m[:3, :3].T + m[:3, 3] for v in s.v], s.u, s.c))
    parts.append((name, pile, m))
    smoke.extend([(q if m is None else m[:3, :3] @ q + m[:3, 3]), f] for q, f in pile.smoke)
    all_ = Pile()
    pile_ = Pile()
    pile_.stops, pile_.low = pile.stops, pile.low
    pile_.into(all_, np.eye(4) if m is None else m)
    stops.extend(all_.stops), low.extend(all_.low)
    lamps.extend((q if m is None else m[:3, :3] @ q + m[:3, 3], f) for q, f in pile.lamps)


def warm(v):
    """how much light the lanterns and the oven throw on each corner of these triangles when they burn"""
    n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
    n = np.repeat(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), 3, 0)
    out = np.zeros(len(v))
    for q, f in lamps:
        d = q - v
        r2 = (d ** 2).sum(1)
        i = np.flatnonzero(r2 < (7.5 * f ** .5) ** 2)
        if not len(i):
            continue
        l = np.sqrt(r2[i])
        nl = np.clip((n[i] * d[i]).sum(1) / np.maximum(l, .05) * .75 + .25, 0, 1)
        see = np.ones(len(i))
        for h in at.L['houses']:                                  # no light through a house
            if h.get('posts'):                                    # it has no walls
                continue
            a, b = at.into(h['at'], h['turn'], v[i][:, [0, 2]]), at.into(h['at'], h['turn'], [q[[0, 2]]])[0]
            half = np.array(h['inside']) / 2 + h['wall'] - .06
            lo = np.array([-half[0], h['high'] - 1., -half[1]])
            hi = np.array([half[0], h['high'] + h['walls_high'] + .6, half[1]])
            p0, p1 = np.stack([a[:, 0], v[i][:, 1], a[:, 1]], 1), np.array([b[0], q[1], b[1]])
            with np.errstate(divide='ignore', invalid='ignore'):
                t0, t1 = (lo - p0) / (p1 - p0), (hi - p0) / (p1 - p0)
            k0, k1 = np.nanmax(np.minimum(t0, t1), 1), np.nanmin(np.maximum(t0, t1), 1)
            see[(k0 < k1) & (k1 > .02) & (k0 < .98)] = 0
        out[i] += f * nl * see * step(1., .55, l / (7.5 * f ** .5)) / (1 + r2[i] / 1.6)
    return np.clip(out, 0, 1)


WEAK = .14                                                     # what stands close by on a weak phone may be off by so much of its own size
FAR = dict(House=(.07, .24), Street=(.05, .15), Bridge=(.07, .24), Oven=(.07, .24), Hay=(.07, .24), Way=(.07, .24), Things=(.07, .24))      # plainer shapes for further away, see kit.store and world/fineness.gd


def world(pile, m):
    return [np.concatenate(s.v) if m is None else np.concatenate(s.v) @ m[:3, :3].T + m[:3, 3] for k, s in pile.of.items() if s.v]


def corners(v):
    n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
    return np.repeat(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), 3, 0)


RAYS = 6 if 'QUICK' in os.environ else 40
DARK = .30                                                     # what a corner keeps that sees nothing of the sky
over = None                                                    # sky.Sky over everything that stands here


def worn(name, pile, m):
    """a pile in the world's frame, its corners with their weather, the light of the lanterns and what they see of the sky"""
    v, u, c, w = [], [], [], []
    dull = name.startswith(('Plug', 'Floor', 'Brook', 'Tufts'))
    for stuff, s in pile.of.items():
        if not s.v or stuff[0] in '@~%':
            continue
        a = np.concatenate(s.v)
        a = a if m is None else a @ m[:3, :3].T + m[:3, 3]
        k = np.concatenate(s.c)
        v.append(a), u.append(np.concatenate(s.u)), c.append(k if dull else sky.weather(stuff, a, corners(a), k)), w.append(np.tile(np.array(wearing(stuff), float), (len(a), 1)))
    v, u, c, w = (np.concatenate(x) for x in (v, u, c, w))
    room = np.where(w[:, 1] % 16 == 15, c[:, 3], 0)                # rooms_far.home has a lamp of its own
    c[:, 3] = 0 if name == 'Brook' else np.maximum(room, warm(v))
    if not dull:
        c[:, 0] *= DARK + (1 - DARK) * np.minimum(over.seen(v, rays=RAYS) * 1.12, 1)
        c = shared(v, u, c, w)
    return v, u, c, w


def shared(v, u, c, w):
    """corners of one skin have one colour: it runs softly over its bends, and there is less to store"""
    key = np.concatenate([np.round(v * 2000), np.round(u * 1000), w], 1).astype(np.int64)
    _, back = np.unique(key, axis=0, return_inverse=True)
    back = back.reshape(-1)
    many = np.bincount(back)
    return np.stack([np.bincount(back, c[:, k]) / many for k in range(4)], 1)[back]


def store_all(size=32.):
    for name, pile, m in parts:
        v, u, c, w = worn(name, pile, m)
        far = FAR.get(name.split('_')[0], ())
        if name in plain or name.startswith('House_'):
            store(g, name, mat, v, u, c, w, far=far[:1], weak=WEAK)
            store(g, name + '_L2', mat, *worn(name, plain[name if name in plain else name[6:]], m), itself=(far[1], -99.))
            continue
        if name.startswith('Street'):                              # from further away only the backs of the stones: their steep sides would stand there as black dashes
            n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
            of = np.repeat(n[:, 1] > .80 * np.linalg.norm(n, axis=1), 3)
            store(g, name, mat, v, u, c, w)
            store(g, name + '_L1', mat, v[of], u[of], c[of], w[of])
            store(g, name + '_L2', mat, v[of], u[of], c[of], w[of], itself=(.05, -99.))
            continue
        if name not in ('Things', 'Tufts'):
            store(g, name, mat, v, u, c, w, far=far, weak=WEAK if far else None)
            continue
        sq = np.repeat(np.floor(v.reshape(-1, 3, 3).mean(1)[:, [0, 2]] / size).astype(int), 3, 0)      # in squares, so that what is behind one's back is not drawn
        for k in np.unique(sq, axis=0):
            of = (sq == k).all(1)
            store(g, name + '_%d_%d' % tuple(k), mat, v[of], u[of], c[of], w[of], far=far, weak=WEAK if name == 'Things' else None)


def in_squares(name, s, wear, size=24., far=()):
    v, u, c = (np.concatenate(x) for x in (s.v, s.u, s.c))
    c[:, 3] = warm(v)
    if name == 'Ground':
        c[:, 0] *= DARK + (1 - DARK) * np.minimum(over.seen(v, [0, 1., 0], RAYS) * 1.06, 1)
    sq = np.floor(v.reshape(-1, 3, 3).mean(1)[:, [0, 2]] / size).astype(int)
    for k in np.unique(sq, axis=0):
        of = np.repeat((sq == k).all(1), 3)
        w = np.repeat(wear(v[of].reshape(-1, 3, 3).mean(1)), 3, 0) if callable(wear) else np.tile(np.array(wear, float), (of.sum(), 1))
        store(g, '%s_%d_%d' % (name, *k), mat, v[of], u[of], c[of], w, far=far, edge=lambda p: (np.abs(p[:, [0, 2]] / size - np.round(p[:, [0, 2]] / size)) * size < 1.6).any(1) | (cKDTree(at.EDGE).query(p)[0] < .002))


for i, s in enumerate(things.cobbles()):
    p = Pile()
    p.of['cobble'] = s
    put('Street_%d' % i, p)
for i, s in enumerate(land_things.flags()):
    p = Pile()
    p.of['cobble'] = s
    put('Street_%d' % (100 + i), p)
for n, h in at.HOUSES.items():
    turn = np.radians(h['turn'])
    m = mat4(h['at'][0], h['high'], h['at'][1], turn)
    PLAIN[0] = True
    plain[n] = houses.outside(n)                                    # as one sees it from far away
    PLAIN[0] = False
    house = houses.outside(n)
    settle.settle(n, house, m)
    panes = list(house.panes)
    for p in (house, plain[n]):
        for q in list(p.panes):
            if q[4]:
                rooms_far.home(p, *q[:4])
    put('House_' + n, house, m)
    if house.flap:                                                 # hangs in its hinges, the game moves it
        f = house.flap
        flaps[n] = dict(at=[round(float(x), 3) for x in m[:3, :3] @ f['at'] + m[:3, 3]], turn=h['turn'], wide=round(f['wide'], 3), long=round(f['long'], 3))
        v, u, c, w = (np.concatenate(x) for x in zip(*[(np.concatenate(s.v), np.concatenate(s.u), np.concatenate(s.c), np.tile(np.array(wears(k), float), (3 * s.count(), 1))) for k, s in f['pile'].of.items()]))
        c[:, 3] = .13
        store(g, 'Flap_' + n, mat, v, u, c, w)
    for i, o in enumerate(h.get('openings', ())):                   # doors that swing: a leaf of its own for each hinge
        if o['kind'] not in ('door', 'gate') or o.get('leaves') == 0:
            continue
        two = o.get('leaves', 2 if o['to'] - o['from'] > 1.7 else 1) == 2
        wide = (o['to'] - o['from']) / (2 if two else 1) - .02
        face = dict(front=0., right=90., back=180., left=270.)[o['side']]
        at_ = lambda x: at.outof((0, 0), face, [[x if o['side'] in ('front', 'left') else -x, h['inside'][o['side'] in ('left', 'right')  and 0 or 1] / 2 + h['wall'] * .62]])[0]
        for k, side in enumerate((1, -1) if two else (o.get('hinge', 1),)):
            q = Pile()
            houses.leaf(n, q, o, wide, o['high'] - o['low'] - .03, side)
            e = at_(o['from'] + .01 if (side == 1) == (o['side'] in ('front', 'left')) else o['to'] - .01)
            c = m[:3, :3] @ up3(e[0], o['low'], e[1]) + m[:3, 3]
            leaves.append(dict(name='%s_%d_%d' % (n, i, k), house=n, at=[round(float(v), 3) for v in c], turn=h['turn'] + face, side=side, wide=round(wide, 3), stands=o.get('stands', 'open' if h.get('shop') else 'shut')))
            v, u, c, w = (np.concatenate(x) for x in zip(*[(np.concatenate(s.v), np.concatenate(s.u), np.concatenate(s.c), np.tile(np.array(wears(k_), float), (3 * s.count(), 1))) for k_, s in q.of.items() if s.v]))
            c[:, 3] = .10
            store(g, 'Leaf_%s_%d_%d' % (n, i, k), mat, v, u, c, w)
    if h['open'] and h.get('openings'):                              # what one sees in its doors and windows from so far away that its inside is not drawn
        p = Pile()
        if n in rooms_far.SELLS:
            rooms_far.niche(p, n, h)
        else:
            w, d = np.array(h['inside']) / 2 + h['wall'] * .7
            for o in h['openings']:
                if o['kind'] == 'door' or o['kind'] == 'window' and not panes:
                    f = {'front': (o['from'] + o['to'], d, 0, 1), 'back': (o['from'] + o['to'], -d, 0, -1), 'right': (w, o['from'] + o['to'], 1, 0), 'left': (-w, o['from'] + o['to'], -1, 0)}[o['side']]
                    q = up3(f[0], 0, f[1]) * ([.5, 1, 1] if f[3] else [1, 1, .5]) + [0, (o['low'] + o['high']) / 2, 0]
                    rooms_far.home(p, q, up3(f[2], 0, f[3]), o['to'] - o['from'], o['high'] - o['low'], o['kind'] == 'door')
            for q in panes:
                if not q[4]:
                    rooms_far.home(p, *q[:4])
        put('Plug_' + n, p, m)
    if h['open']:                                              # nobody sees this floor, but what falls down in a shop lies on it
        p = Pile()
        w, d = np.array(h['inside']) / 2 + h['wall'] * .98
        if 'round' in h:
            a, r = np.arange(17) * np.pi / 8, h['round'] + h['wall'] * .98
            p['stone'].tris([[[0, 0, 0], up3(np.cos(b) * r, 0, np.sin(b) * r), up3(np.cos(c) * r, 0, np.sin(c) * r)] for b, c in zip(a[1:], a[:-1])], [[[0, 0]] * 3] * 16, [np.tile(ONE, (3, 1))] * 16)
        else:
            slab(p['stone'], [0, -.05, 0], [2 * w, .10, 2 * d])
        put('Floor_' + n, p, m)
PLAIN[0] = True
plain['Bridge'], plain['Way_On'] = bridge_roofed.bridge()[0], bridge_ravine.unfinished()      # as one sees them from far away
PLAIN[0] = False
p, m = bridge_roofed.bridge()
put('Bridge', p, m)
o = at.L['oven']
put('Oven', bread_oven.oven(), mat4(o['at'][0], o['high'], o['at'][1], np.radians(o['turn'])))
put('Way_On', bridge_ravine.unfinished())
p = Pile()
bars += things.channel(p)
things.risers(p)
for n in at.HOUSES:                                             # what stands round a house is the house's own
    bars += houses.yard(n, p)
bars += things.gardens(p)
for i, (tall, *line) in enumerate(at.L['walls']):
    bars += things.dry_wall(p['field'], line, tall, i + 1)
things.yard_things(p)
ravine_rock.rock(p)
crowns = []                                                    # leaves of trees and hedges, ears of wheat, reeds: cards with crown.png, in the world's frame
land_things.round_trees(p, crowns)
bars += land_things.hedges(p, crowns)
land_things.harvest(p, crowns)
land_things.reeds(crowns)
land_things.works(p)
settle.settle('things', p)
put('Things', p)
p = Pile()
p.of['iron'] = things.brook_skin()
put('Brook', p)
print('ground  %.1f s' % (time.time() - t0))
earth, far_land = things.ground(), things.hills()
print('sky  %.1f s' % (time.time() - t0))
over = sky.Sky(np.concatenate([q for name, pile, m in parts if not name.startswith(('Plug', 'Floor', 'Brook')) for q in world(pile, m)] + earth.v))
store_all()
print('crowns  %.1f s' % (time.time() - t0))
things.wild(leafage, crowns)
CROWN = 24.                                                    # metres: the leaves are cut into squares, each with two plainer shapes for further away
heaps = {}
for v, u, c, t in crowns:
    mid = np.floor(v[:, [0, 2]].mean(0) / CROWN).astype(int)
    heaps.setdefault(tuple(mid), []).append((v, u, c, t))
for k, all_ in heaps.items():
    many = np.cumsum([0] + [len(x[0]) for x in all_])
    v, u, c = (np.concatenate([x[i] for x in all_]) for i in range(3))
    t = np.concatenate([x[3] + n for x, n in zip(all_, many)])
    mids = v.reshape(-1, 4, 3).mean(1)
    c[:, 0] *= np.repeat(.55 + .45 * np.minimum(over.seen(mids, [0, 1., 0], RAYS) * 1.15, 1), 4)      # what stands under a roof or in the lee of a house is darker
    c[:, 3] = np.repeat(warm(np.repeat(mids, 3, 0) + np.tile([[-.01, 0, .01], [.01, 0, .01], [0, 0, -.01]], (len(mids), 1))).reshape(-1, 3).mean(1), 4)
    for name, part, big in (('', 1., 1.), ('_L1', .50, 1.38), ('_L2', .22, 2.0)):
        q = (v, v, u, c, t) if part == 1. else growing.fewer_cards((v, v, u, c, t), part, big, 5)
        n = q[4].reshape(-1)
        store(g, 'Crowns_%d_%d%s' % (*k, name), mat, q[0][n], q[2][n], q[3][n], np.zeros((len(n), 2)))
print('ground from here  %.1f s' % (time.time() - t0))
in_squares('Ground', earth, wearing('grass'), far=(.06, .22))
in_squares('Hills', far_land, wearing('grass'), 200.)
p = Pile()
for k, v, u, c in blades:
    p[k].v += v
    p[k].u += u
    p[k].c += c
if p.of:                                                         # blades that belong to a house or a bed; the grass of the land is laid out by the game, see fields.py
    parts[:] = [('Tufts', p, None)]
    store_all(16.)
print('wild  %.1f s' % (time.time() - t0))
v, u, c = (np.concatenate([np.concatenate(q[i]) for q in leafage]) for i in (1, 2, 3))
c[:, 0] *= .42 + .58 * np.minimum(over.seen(v + [0, .14, 0], [0, 1., 0], RAYS) * 1.1, 1)
c[:, 3] = 0
sq = np.repeat(np.floor(v.reshape(-1, 3, 3).mean(1)[:, [0, 2]] / 20.).astype(int), 3, 0)
for k in np.unique(sq, axis=0):
    of = (sq == k).all(1)
    store(g, 'Plants_%d_%d' % tuple(k), mat, v[of], u[of], c[of], np.zeros((of.sum(), 2)))
v, u, c = (np.concatenate([np.concatenate(q[i]) for q in glass]) for i in range(3))
store(g, 'Glass', mat, v, u, c, np.zeros((len(v), 2)))
g.save(os.path.join(OUT, 'village.glb'))
subprocess.run([sys.executable, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'same_light.py'), os.path.join(OUT, 'village.glb')], check=True)      # the plainer shapes as bright as the fine ones
subprocess.run([sys.executable, os.path.join(at.HERE, 'horizon.py'), os.path.join(OUT, 'horizon.png')], check=True)
at.crowns().save(os.path.join(OUT, 'crowns.png'), optimize=True)


def open_sky(q):
    """how much sky the ground sees here, looked up every half metre"""
    from scipy.interpolate import RegularGridInterpolator
    a, b = np.arange(at.MAP_LO[0], at.MAP_LO[0] + at.MAP_CELL * at.MAP_SIZE[0] + 1, .5), np.arange(at.MAP_LO[1], at.MAP_LO[1] + at.MAP_CELL * at.MAP_SIZE[1] + 1, .5)
    x, z = np.meshgrid(a, b, indexing='ij')
    g_ = np.stack([x.ravel(), z.ravel()], 1)
    v = np.stack([g_[:, 0], at.height(g_, feet=False) + .12, g_[:, 1]], 1)
    s = np.concatenate([over.seen(v[i:i + 30000], [0, 1., 0], RAYS) for i in range(0, len(v), 30000)])
    s = DARK + (1 - DARK) * np.minimum(s * 1.06, 1)
    return RegularGridInterpolator((a, b), s.reshape(x.shape), bounds_error=False, fill_value=1.)(q)


def lit_ground():
    """the light of the lanterns on the ground, every half metre"""
    w, h_ = at.MAP_SIZE[0] // 2, at.MAP_SIZE[1] // 2
    x, z = np.meshgrid(at.MAP_LO[0] + at.MAP_CELL * (2 * np.arange(w) + .5), at.MAP_LO[1] + at.MAP_CELL * (2 * np.arange(h_) + .5))
    q_ = np.stack([x.ravel(), z.ravel()], 1)
    y = at.height(q_, feet=False) + .3
    c_ = np.stack([q_[:, 0], y, q_[:, 1]], 1)
    t = np.stack([c_ + [-.01, 0, .01], c_ + [.01, 0, .01], c_ + [0, 0, -.01]], 1).reshape(-1, 3)
    return Image.fromarray((np.clip(warm(t).reshape(-1, 3).mean(1), 0, 1) * 255).astype(np.uint8).reshape(h_, w), 'L')


print('fields  %.1f s' % (time.time() - t0))
sheet = stand.sheet()
Image.fromarray(sheet, 'RGBA').save(os.path.join(OUT, 'stand.png'), optimize=True)
fields.near_map(open_sky).save(os.path.join(OUT, 'fields.png'), optimize=True)
fields.far_map().save(os.path.join(OUT, 'fields_far.png'), optimize=True)
fields.gusts().save(os.path.join(OUT, 'gusts.png'), optimize=True)
lit_ground().save(os.path.join(OUT, 'glow.png'), optimize=True)

# ------------------------------------------------------------ what the game has to know
r3 = lambda v: [round(float(x), 3) for x in v]
b64 = lambda a: base64.b64encode(a.tobytes()).decode()
CELL, LO, n = at.MAP_CELL, at.MAP_LO, at.MAP_SIZE
x, z = np.meshgrid(LO[0] + CELL * np.arange(n[0]), LO[1] + CELL * np.arange(n[1]))
q = np.stack([x.ravel(), z.ravel()], 1)
top = at.height(q)
ground = dict(cell=CELL, x=LO[0], z=LO[1], wide=n[0], long=n[1], mm=b64((top * 1000).round().astype('<i2')), wet=b64(np.clip(at.wading(q) * 100, 0, 255).round().astype(np.uint8)))
low = np.concatenate(low)
under = low[:, 1] - at.height(low[:, [0, 2]])
low = low[(under < 1.97) & (under > -.5)][:, [0, 2]]              # no head goes through a roof that hangs lower than this
g_ = np.stack(np.meshgrid(np.arange(20., at.TOP[0], .2), np.arange(at.LOW[1], at.TOP[1], .2)), -1).reshape(-1, 2)      # and through no bough, beam or edge of straw: asked from every place there is
g_ = g_[(at.of_house(g_, at.HOUSES['hay']) > 4.) & (np.min([np.abs(w.at(g_)[1]) for w in (at.road, at.lane, at.steps, at.hill)], 0) > 1.) & (at.solid(g_) > -.3) & (np.min([at.of_house(g_, h) for h in at.HOUSES.values() if not h.get('posts')], 0) > 0)]
hit = over.scene.run(np.stack([g_[:, 0], at.height(g_) + 1.0, g_[:, 1]], 1).astype(np.float32), np.tile(np.float32([0, .84, 0]), (len(g_), 1)), query='DISTANCE') < 1.
print('%d places where a head would meet something' % hit.sum())
low = np.concatenate([low, g_[hit]])
far, lo, cell = at.walk(low=low)
bars += [e for e in stops if np.ndim(e[1])]
rounds = [[e[0][0], e[0][2], e[1]] + ([] if e[2] is None else [e[2]]) for e in stops if not np.ndim(e[1])]
walk = dict(cell=cell, x=float(lo[0]), z=float(lo[1]), wide=far.shape[1], long=far.shape[0], unit=1 / 40, d=b64(np.clip(far * 40, -127, 127).round().astype(np.int8)))
hs = []
for h in at.L['houses']:
    e = dict(h)
    e['at'] = r3([h['at'][0], h['high'], h['at'][1]])
    hs.append(e)
yy = lambda p: r3([p[0], float(at.height([p[:2]])[0]), p[1]])
doors = {}
for n, h in at.HOUSES.items():                                    # where one stands before a home
    x = next(((o['from'] + o['to']) / 2 for o in h.get('openings', ()) if o['kind'] == 'door' and o['side'] == 'front'), h.get('door_out'))
    if h.get('shop') or x is None:
        continue
    q = at.outof(h['at'], h['turn'], [[x, (h['round'] if 'round' in h else h['inside'][1] / 2) + h['wall'] + .55]])[0]
    doors[n] = dict(at=yy(q), face=round(np.radians(h['turn'] + 180), 3))
O = at.L['oven']
marks = dict(bridge=((at._a + at._b) / 2, .4), oven=(at.outof(O['at'], O['turn'], [[0, O['r'] + 1.0]])[0], .5), lane=(at.lane.point(at.lane.s[-1] * .45), .5), steps=(at.steps.point(at.steps.s[-1] * .5), .5),
             ford=(at.FORD[1][:2], .4), lookout=(at.hill.point(at.hill.at([[94.9, 10.6]])[0][0]), .5))
marks['end of the road'] = (at.road.point(float(at.road.at([[174.4, 85.2]])[0][0])), .8)
G = at.HOUSES['gear']
heard = dict(brook=[r3([p[0], at.WET, p[1]]) for p in at.brook.point(np.arange(0, at.brook.s[-1], 3.))], trickle=[yy(p) for p in at.road.point(np.linspace(*sorted(float(at.road.at([q])[0][0]) for q in ((119.8, 46.7), (143.3, 59.4))), 7), np.full(7, -np.sign(at.road.at([O['at']])[1][0]) * at.HALF))] + [yy(at.outof(at.HOUSES['butcher']['at'], at.HOUSES['butcher']['turn'], [[3.4, -.3]])[0])],
             oven=[r3([O['at'][0], O['high'] + 1., O['at'][1]])], ladles=[r3([*(lambda q: (q[0], G['high'] + 2.2, q[1]))(at.outof(G['at'], G['turn'], [[G['inside'][0] / 2 + .5, 0.]])[0])])],
             washing=[(lambda q: r3([q[0], float(at.height([q])[0]) + 2.7, q[1]]))(at.outof(at.HOUSES['washer']['at'], at.HOUSES['washer']['turn'], [[x, -6.4]])[0]) for x in (-2.2, .2, 2.5)], timber=[r3([*(lambda q: (q[0], at.WET + 3.4, q[1]))((at._a + at._b) / 2)]), r3([G['at'][0], G['high'] + 4., G['at'][1]])])      # where one hears what, game/village/sounds.gd
_c, _n, _d = fields.no_cart()
info = dict(carts=dict(cell=_c, x=at.MAP_LO[0], z=at.MAP_LO[1], wide=_n[0], long=_n[1], d=b64(_d)), grows=fields.table(sheet), leaves=leaves, heard=heard, smoke=[[*r3(q), f] for q, f in smoke], flaps=flaps, marks={k: yy(q) + [r] for k, (q, r) in ((k, (np.ravel(q), r)) for k, (q, r) in marks.items())}, crowns_at=[at.CROWNS[0], at.CROWNS[1], at.CROWNS[2], at.CROWNS[2]], gate=r3(at.GATE['at']), out=r3(at.GATE['out']), ours=at.OURS, seam=at.SEAM, level=at.WET, ground=ground, walk=walk, houses=hs, bars=[dict(a=r3(a), b=r3(b), r=r) for a, b, r in bars], circles=[r3([t[1], t[3], .62 * t[5]]) for t in at.TREES if at.bounds([[t[1], t[3]]])[0] < 2.5 and at.ahead([[t[1], t[3]]])[0] > -1] + [r3(e) for e in rounds], trees=[[t[0], *r3(t[1:6]), 0] for t in at.TREES],
            seats=[dict(at=yy(s), face=round(np.radians(s[2]), 3), high=s[3]) for s in at.L['seats']] + [dict(name='view', at=yy(s), face=round(np.radians(s[2]), 3), high=s[3]) for s in at.L['view']], loops={k: [yy(p) for p in l] for k, l in at.L['loops'].items()}, raking=yy(at.L['raking']), doors=doors, water=dict(at=yy(at.L['dip']['at']), face=round(np.radians(at.L['dip']['turn']), 3), level=at.WET),
            hill=[yy(p) for p in at.hill.point(np.arange(0, at.hill.at([[96.3, 10.8]])[0][0], 1.6))],
            road=[r3([*p]) for p in at.road.point(np.arange(0, at.road.s[-1], .8))], oven=r3([at.L['oven']['at'][0], at.L['oven']['high'], at.L['oven']['at'][1]]),
            oven_at=dict(name='bread_oven', at=r3([at.L['oven']['at'][0], at.L['oven']['high'], at.L['oven']['at'][1]]), turn=at.L['oven']['turn']))
json.dump(info, open(os.path.join(OUT, 'village.json'), 'w'), separators=(',', ':'))
print('%.1f s' % (time.time() - t0))

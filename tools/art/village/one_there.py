"""One house alone, to look at while it is being made (seconds, not minutes):  python one_there.py NAME OUT.glb
Light as in build.py, without the rest of the village round it. game/village/tests/one.tscn puts it into the village in place of the old one."""
import importlib
import json
import os
import sys
import types

import numpy as np

# plan.py works out the ground of the whole village and layout.py that of the camp, minutes of work: one house by itself stands on a flat place
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place')]
from kit import Glb, Noise, curve, mat4, step, store
name, out = sys.argv[1:3]
L = json.load(open(os.path.join(HERE, 'layout.json')))
for h in L['houses']:
    h.update(json.load(open(os.path.join(HERE, 'house_%s.json' % h['name']))))
    h.setdefault('stands', .16)
at = types.ModuleType('plan')
at.HERE, at.L, at.HOUSES, at.N1, at.curve = HERE, L, {q['name']: q for q in L['houses']}, Noise(4), curve
at.lift = lambda p, k: np.stack([p[..., 0] + 40, np.full(p.shape[:-1], k), p[..., 1] + 40], -1)
h = at.HOUSES[name]
at.height = lambda q, feet=True: np.full(len(np.atleast_2d(q)), float(h['high'] - h['stands']))
sys.modules['plan'] = at
import houses
import sky
import thin
from shapes import PLAIN, Pile, wears

WEAR = dict(grass=('earth', 'moss'), earth=('moss',), plaster=('field', 'moss'), straw=('straw', 'moss'), field=('field', 'moss'), stone=('stone', 'moss'), cobble=('cobble', 'moss'), wood=('wood', 'moss'), beam=('beam', 'moss'),
            pale=('pale', 'moss'), bark=('bark', 'moss'))
wearing = lambda stuff: wears(stuff, *WEAR.get(stuff.partition(':')[0], ()))
p = houses.outside(name)
m = mat4(h['at'][0], h['high'], h['at'][1], np.radians(h['turn']))
thin.LIGHT, thin.PHOTO = .04, .06
g = Glb()
g.b = bytearray()
mat = g.material('Land')
move = lambda v: v @ m[:3, :3].T + m[:3, 3]
lamps = [(m[:3, :3] @ q + m[:3, 3], f) for q, f in p.lamps]


def warm(v):
    n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
    n = np.repeat(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), 3, 0)
    o = np.zeros(len(v))
    for q, f in lamps:
        d = q - v
        r2 = (d ** 2).sum(1)
        l = np.sqrt(r2)
        o += f * np.clip((n * d).sum(1) / np.maximum(l, .05) * .75 + .25, 0, 1) * step(1., .55, l / (7.5 * f ** .5)) / (1 + r2 / 1.6)
    return np.clip(o, 0, 1)


def corners(v):
    n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
    return np.repeat(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), 3, 0)


def piece(called, of, leaf=False, light=True):
    V, U, C, W = [], [], [], []
    for stuff, s in of.items():
        if s.v:
            a = move(np.concatenate(s.v))
            V.append(a), U.append(np.concatenate(s.u)), W.append(np.tile(np.array(wearing(stuff) if not leaf else [0, 0], float), (len(a), 1)))
            C.append(np.concatenate(s.c) if leaf else sky.weather(stuff, a, corners(a), np.concatenate(s.c)))
    if not V:
        return
    V, U, C, W = (np.concatenate(x) for x in (V, U, C, W))
    C[:, 0] *= (.30 + .70 * np.minimum(over.seen(V, rays=12) * 1.12, 1)) if not leaf else .9
    C[:, 3] = warm(V) if not leaf else 0
    store(g, called, mat, V, U, C, W)


solid = {k: s for k, s in p.of.items() if k[0] not in '@~%'}
over = sky.Sky(np.concatenate([move(np.concatenate(s.v)) for s in solid.values() if s.v]))
piece('House', solid)
piece('Tufts', {k[1:]: s for k, s in p.of.items() if k[0] == '~'})
piece('Plants', {k[1:]: s for k, s in p.of.items() if k[0] == '@'}, True)
if '%glass' in p.of:                                             # window glass, see craft.glass
    q = p.of['%glass']
    store(g, 'Glass', mat, move(np.concatenate(q.v)), np.concatenate(q.u), np.concatenate(q.c), np.zeros((sum(map(len, q.v)), 2)))
if p.flap:
    m = m @ mat4(*p.flap['at'], 0.) @ np.array([[1, 0, 0, 0], [0, np.cos(1.78), np.sin(1.78), 0], [0, -np.sin(1.78), np.cos(1.78), 0], [0, 0, 0, 1.]])
    piece('Flap', p.flap['pile'].of)
for i, o in enumerate(h['openings']):                            # the leaves as they stand by day
    if o['kind'] not in ('door', 'gate') or o['side'] != 'front':
        continue
    wide = (o['to'] - o['from']) / 2 - .02
    m0 = mat4(h['at'][0], h['high'], h['at'][1], np.radians(h['turn']))
    for k, side in enumerate((1, -1)):
        q = Pile()
        houses.leaf(name, q, o, wide, o['high'] - o['low'] - .03, side)
        m = m0 @ mat4(o['from'] + .01 if side == 1 else o['to'] - .01, o['low'], h['inside'][1] / 2 + h['wall'] * .62, -side * 1.75 * 1.55)
        piece('Leaf_%d_%d' % (i, k), q.of)
g.save(out)
if hasattr(sys.modules['house_' + name], 'own'):                 # what moves by its own script (game/village/NAME/NAME.gd) and wears the village's paint
    g, m, lamps = Glb(), np.eye(4), []
    g.b = bytearray()
    mat = g.material('Land')
    for called, q in sys.modules['house_' + name].own().items():
        over = sky.Sky(np.concatenate([np.concatenate(s.v) for s in q.of.values() if s.v]))
        piece(called, q.of)
    g.save(os.path.join(HERE, '..', '..', '..', 'game', 'village', name, 'own.glb'))
json.dump(dict(at=[h['at'][0], h['high'], h['at'][1]], turn=h['turn'], name=name, inside=h['inside']), open(out + '.json', 'w'))

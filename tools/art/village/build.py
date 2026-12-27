"""Builds the village: python build.py OUT_DIR
Writes village.glb (shapes) and village.json (where things stand, how high the ground is, what is solid) for game/village/."""
import base64
import json
import os
import sys
import time

import numpy as np

import houses
import plan as at
import things
from kit import Glb, Shape, mat4, step, store
from shapes import Pile, wears

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
t0 = time.time()
g = Glb()
mat = g.material('Land')
WEAR = dict(grass=wears('grass', 'earth', 'moss'), earth=wears('earth', 'moss'))
bars = []


parts = []                                                     # [name, pile, where]
lamps = []
stops, low = [], []
counters = []                                                   # until the shops' own insides are there
at_world = lambda m, q: [round(float(x), 3) for x in m[:3, :3] @ q + m[:3, 3]]


def put(name, pile, m=None):
    parts.append((name, pile, m))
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


def store_all():
    for name, pile, m in parts:
        v, u, c, w = [], [], [], []
        for stuff, s in pile.of.items():
            if not s.v:
                continue
            a = np.concatenate(s.v)
            v.append(a if m is None else a @ m[:3, :3].T + m[:3, 3]), u.append(np.concatenate(s.u)), c.append(np.concatenate(s.c)), w.append(np.tile(np.array(WEAR.get(stuff) or wears(stuff), float), (len(a), 1)))
        v, u, c, w = (np.concatenate(x) for x in (v, u, c, w))
        c[:, 3] = warm(v)
        store(g, name, mat, v, u, c, w)


def in_squares(name, s, wear, size=24.):
    v, u, c = (np.concatenate(x) for x in (s.v, s.u, s.c))
    c[:, 3] = warm(v)
    sq = np.floor(v.reshape(-1, 3, 3).mean(1)[:, [0, 2]] / size).astype(int)
    for k in np.unique(sq, axis=0):
        of = np.repeat((sq == k).all(1), 3)
        store(g, '%s_%d_%d' % (name, *k), mat, v[of], u[of], c[of], np.tile(np.array(wear, float), (of.sum(), 1)))


for i, s in enumerate(things.cobbles()):
    p = Pile()
    p.of['cobble'] = s
    put('Street_%d' % i, p)
for n, h in at.HOUSES.items():
    turn = np.radians(h['turn'])
    m = mat4(h['at'][0], h['high'], h['at'][1], turn)
    put('House_' + n, houses.ALL[n](h), m)
    if h.get('shop'):                                              # a plain floor until the shops' own insides are there
        p = Pile()
        w, d = np.array(h['inside']) / 2 + h['wall'] * .98
        from shapes import slab
        slab(p['stone'], [0, -.05, 0], [2 * w, .10, 2 * d])
        x, z, a = h['keeper']
        a = np.radians(a)
        slab(p['wood'], [x + np.sin(a) * .95, .475, z + np.cos(a) * .95], [2.2, .95, .55], a)
        m0, sd = np.array([x + np.sin(a) * .95, .80, z + np.cos(a) * .95]), np.array([np.cos(a), 0, -np.sin(a)]) * .85
        counters.append(dict(house=n, a=at_world(m, m0 - sd), b=at_world(m, m0 + sd), r=.30))
        put('Floor_' + n, p, m)
p, m = things.bridge()
put('Bridge', p, m)
o = at.L['oven']
put('Oven', things.oven(), mat4(o['at'][0], o['high'], o['at'][1], np.radians(o['turn'])))
o = at.L['hay']
put('Hay', things.hay(), mat4(o['at'][0], o['high'], o['at'][1], np.radians(o['turn'])))
put('Way_On', things.far_gate())
p = Pile()
bars += things.channel(p)
things.risers(p), things.lines(p)
bars += things.gardens(p)
for line, tall, seed in (([[63.2, 45.8], [64.8, 47.6], [66.6, 49.4]], .8, 1), ([[56.6, 41.8], [58.4, 41.4]], .6, 2), ([[77.6, 46.6], [77.8, 49.6]], .8, 3), ([[81.0, 35.4], [79.8, 33.8], [79.5, 32.4]], .9, 4), ([[86.6, 47.6], [88.4, 50.4]], .7, 5)):
    bars += things.dry_wall(p['field'], line, tall, seed)
things.yard_things(p)
put('Things', p)
p = Pile()
p.of['iron'] = things.brook_skin()
put('Brook', p)
store_all()
in_squares('Ground', things.ground(), WEAR['grass'])
g.save(os.path.join(OUT, 'village.glb'))
at.crowns().save(os.path.join(OUT, 'crowns.png'), optimize=True)

# ------------------------------------------------------------ what the game has to know
r3 = lambda v: [round(float(x), 3) for x in v]
b64 = lambda a: base64.b64encode(a.tobytes()).decode()
CELL, LO = .25, (10., 20.)
n = 392, 192
x, z = np.meshgrid(LO[0] + CELL * np.arange(n[0]), LO[1] + CELL * np.arange(n[1]))
q = np.stack([x.ravel(), z.ravel()], 1)
top = at.height(q)
ground = dict(cell=CELL, x=LO[0], z=LO[1], wide=n[0], long=n[1], mm=b64((top * 1000).round().astype('<i2')), wet=b64(np.clip(at.wading(q) * 100, 0, 255).round().astype(np.uint8)))
low = np.concatenate(low)
under = low[:, 1] - at.height(low[:, [0, 2]])
low = low[(under < 1.97) & (under > -.5)][:, [0, 2]]              # no head goes through a roof that hangs lower than this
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
info = dict(gate=r3(at.GATE['at']), out=r3(at.GATE['out']), ours=at.OURS, seam=at.SEAM, level=at.WET, ground=ground, walk=walk, houses=hs, counters=counters, bars=[dict(a=r3(a), b=r3(b), r=r) for a, b, r in bars], circles=[r3([t[1], t[3], .62 * t[5]]) for t in at.TREES if at.bounds([[t[1], t[3]]])[0] < 2.5] + [r3(e) for e in rounds], trees=[[t[0], *r3(t[1:6]), 0] for t in at.TREES],
            seats=[dict(at=yy(s), face=round(np.radians(s[2]), 3), high=s[3]) for s in at.L['seats']], loops={k: [yy(p) for p in l] for k, l in at.L['loops'].items()}, raking=yy(at.L['raking']),
            road=[r3([*p]) for p in at.road.point(np.arange(0, at.road.s[-1], .8))], oven=r3([at.L['oven']['at'][0], at.L['oven']['high'], at.L['oven']['at'][1]]))
json.dump(info, open(os.path.join(OUT, 'village.json'), 'w'), separators=(',', ':'))
print('%.1f s' % (time.time() - t0))

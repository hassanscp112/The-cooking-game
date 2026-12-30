"""Only the two bridges, in a few seconds, to look at while one works on them: python bridges_alone.py OUT.glb [--watch]
It also writes game/village/bridges/moving.glb and bridges.json, which bridges.gd uses: commit these two.
Then: godot res://tests/village_look.tscn -- OUT_DIR "swap OUT.glb; hour 16; clear; cam ...; shot a" """
import importlib
import json
import os
import sys
import time
import traceback

import numpy as np

import plan as at  # noqa: I001  (first: it knows where kit.py lies)
import masonry
import bridge_ravine
import bridge_roofed
import sky
from kit import Glb, step, store
from shapes import PLAIN, Pile, wears

WEAR = dict(plaster=('field', 'moss'), straw=('straw', 'moss'), field=('field', 'moss'), stone=('stone', 'moss'), wood=('wood', 'moss'), beam=('beam', 'moss'), pale=('pale', 'moss'), bark=('bark', 'moss'))


def world(s, m):
    v = np.concatenate(s.v)
    return v if m is None else v @ m[:3, :3].T + m[:3, 3]


def still():
    """the ravine's bridge with what moves on it, all at rest"""
    p, f = bridge_ravine.unfinished(), bridge_ravine
    for q, m in ((f.wheel(), (f.WHEEL[0], f.WHEEL_Y, f.WHEEL[1])), (f.stone_(), (f.TIP[0], f.HANGS[1], f.TIP[1])), (f.basket_(), f.line_at(f.BASKET))):
        a = np.eye(4)
        a[:3, 3] = m
        q.into(p, f.frame_() @ a)
    return p


def own(folder):
    """what moves, each around its own zero, and the measures bridges.gd asks for"""
    g = Glb()
    mat = g.material('Land')
    for name, p in (('Wheel', bridge_ravine.wheel()), ('Stone', bridge_ravine.stone_()), ('Basket', bridge_ravine.basket_())):
        V, U, C, B = [], [], [], []
        for stuff, s in p.of.items():
            v, u, c = world(s, None), np.concatenate(s.u), np.concatenate(s.c)
            V.append(v), U.append(u), C.append(c), B.append(np.tile(np.array(wears(stuff, *WEAR.get(stuff.partition(':')[0], ())), float), (len(v), 1)))
        v, u, c, w = (np.concatenate(q) for q in (V, U, C, B))
        c[:, 1:] = 0                                                 # new wood: no moss on it
        if name == 'Wheel':                                          # it is darker in it
            c[:, 0] *= .62 + .38 * step(bridge_ravine.R_ - .1, bridge_ravine.R_ + .05, np.hypot(v[:, 0], v[:, 1]))
        store(g, name, mat, v, u, c, w)
    os.makedirs(folder, exist_ok=True)
    g.save(os.path.join(folder, 'moving.glb'))
    json.dump(dict(roofed=bridge_roofed.measures(), ravine=bridge_ravine.measures()), open(os.path.join(folder, 'bridges.json'), 'w'), indent=1)


def build(out):
    g = Glb()
    g.b = bytearray()
    mat = g.material('Land')
    all_ = [('Bridge', *bridge_roofed.bridge()), ('Way_On', still(), None)]
    x, z = np.meshgrid(np.arange(46, 82, .5), np.arange(42, 68, .5), indexing='ij')
    y = at.height(np.stack([x.ravel(), z.ravel()], 1), feet=False).reshape(x.shape)
    P = np.stack([x, y, z], 2)
    earth = np.concatenate([np.stack([P[:-1, :-1], P[1:, :-1], P[1:, 1:]], 2).reshape(-1, 3), np.stack([P[:-1, :-1], P[1:, 1:], P[:-1, 1:]], 2).reshape(-1, 3)])
    over = sky.Sky(np.concatenate([world(s, m) for _, p, m in all_ for k, s in p.of.items() if s.v and k[0] not in '@~'] + [earth]))
    if '--far' in sys.argv:                                          # as one sees them from far away
        PLAIN[0] = True
        all_ = [('Bridge', *bridge_roofed.bridge()), ('Way_On', still(), None)]
        PLAIN[0] = False
    for name, p, m in all_:
        lamps = [(q if m is None else m[:3, :3] @ q + m[:3, 3], f) for q, f in p.lamps]
        V, U, C, B = [], [], [], []
        for stuff, s in p.of.items():
            if not s.v or stuff[0] == '~':
                continue
            v, u, c = world(s, m), np.concatenate(s.u), np.concatenate(s.c)
            if stuff[0] == '@':
                store(g, 'Plants_' + name, mat, v, u, c, np.zeros((len(v), 2)))
                continue
            n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
            n = np.repeat(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), 3, 0)
            V.append(v), U.append(u), C.append(sky.weather(stuff, v, n, c)), B.append(np.tile(np.array(wears(stuff, *WEAR.get(stuff.partition(':')[0], ())), float), (len(v), 1)))
        v, u, c, w = (np.concatenate(q) for q in (V, U, C, B))
        n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
        n = np.repeat(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), 3, 0)
        c[:, 3] = 0
        for q, f in lamps:
            d = q - v
            l = np.linalg.norm(d, axis=1)
            c[:, 3] += f * np.clip((n * d).sum(1) / np.maximum(l, .05) * .75 + .25, 0, 1) * step(1., .55, l / (7.5 * f ** .5)) / (1 + l * l / 1.6)
        c[:, 3] = np.clip(c[:, 3], 0, 1)
        c[:, 0] *= .30 + .70 * np.minimum(over.seen(v, rays=12) * 1.12, 1)
        print({k: s.count() for k, s in p.of.items()})
        store(g, name, mat, v, u, c, w)
    g.save(out)


if __name__ == '__main__':
    own(os.path.join(at.HERE, '../../../game/village/bridges'))
    build(sys.argv[1])
    while '--watch' in sys.argv:                                     # reading the land takes most of the time: stays, and builds again whenever OUT.glb is taken away
        while os.path.exists(sys.argv[1]):
            time.sleep(.2)
        try:
            for m in (masonry, bridge_roofed, bridge_ravine):
                importlib.reload(m)
            own(os.path.join(at.HERE, '../../../game/village/bridges'))
            build(sys.argv[1])
        except Exception:
            traceback.print_exc()
            open(sys.argv[1], 'w').close()
        sys.stdout.flush()

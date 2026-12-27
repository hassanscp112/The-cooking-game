"""The foods and pieces of meat the game already has, as they lie in the heaps: the same shapes with fewer triangles, the same paint on small tiles of
the shops' pile of pictures. So a whole heap is part of the room, with the light and the shade of the room on it, and costs nothing extra to draw.
FOODS: name -> (model file, mesh, paint, triangles it may have, dots its tile has)"""
import json
import os
import struct

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, '..', '..', 'game')
F, C, P, K, A = 'assets/food/%s', 'cutting/art/%s', 'pantry/art/%s', 'kebab/%s', 'animals/%s'
FOODS = {
    'carrot': (F % 'food.glb', 'Carrot', F % 'carrot.png', 70, 128), 'onion': (F % 'food.glb', 'Onion', F % 'onion.png', 70, 128),
    'mushroom': (F % 'food.glb', 'Mushroom', F % 'mushroom.png', 70, 128), 'potato': (F % 'food.glb', 'Potato', F % 'potato.png', 56, 128),
    'beetroot': (F % 'food.glb', 'Beetroot', F % 'beetroot.png', 72, 128),
    'pepper': (C % 'foods.glb', 'Pepper', C % 'pepper.png', 130, 128), 'garlic': (C % 'foods.glb', 'Garlic', C % 'garlic.png', 70, 128),
    'spinach': (C % 'foods.glb', 'Spinach', C % 'spinach.png', 150, 128), 'parsley': (C % 'foods.glb', 'Parsley', C % 'parsley.png', 170, 128),
    'cucumber': (C % 'salad.glb', 'Cucumber', C % 'cucumber.png', 56, 128),
    'tomato': (P % 'foods.glb', 'Tomato', P % 'tomato.png', 76, 128), 'lemon': (P % 'foods.glb', 'Lemon', P % 'lemon.png', 64, 128),
    'chili': (P % 'foods.glb', 'Chili', P % 'chili.png', 44, 128), 'pumpkin': (P % 'foods.glb', 'Pumpkin', P % 'pumpkin.png', 170, 128),
    'lamb': (K % 'food.glb', 'Lamb', K % 'lamb.png', 110, 128), 'tail_fat': (K % 'food.glb', 'Tail_Fat', K % 'tail_fat.png', 90, 128),
    'chicken': (C % 'foods.glb', 'Chicken', C % 'chicken.png', 120, 128), 'bone': (C % 'foods.glb', 'Bone', C % 'bone.png', 90, 128),
    'meat': (F % 'food.glb', 'Meat', F % 'meat.png', 120, 128),
    'sheep_leg': (A % 'sheep.glb', 'Sheep_leg', A % 'sheep.png', 190, 256), 'sheep_ribs': (A % 'sheep.glb', 'Sheep_ribs', A % 'sheep.png', 220, 256),
}
_kept = {}


def read_glb(path):
    raw = open(path, 'rb').read()
    n = struct.unpack('<I', raw[12:16])[0]
    j, b = json.loads(raw[20:20 + n]), raw[28 + n:]
    kinds = {5126: 'f4', 5123: 'u2', 5125: 'u4', 5121: 'u1'}
    size = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

    def acc(i):
        a = j['accessors'][i]
        v = j['bufferViews'][a['bufferView']]
        t = np.dtype('<' + kinds[a['componentType']])
        k = size[a['type']]
        at = v.get('byteOffset', 0) + a.get('byteOffset', 0)
        st = v.get('byteStride', t.itemsize * k)
        x = np.lib.stride_tricks.as_strided(np.frombuffer(b, t, offset=at, count=(a['count'] - 1) * st // t.itemsize + k), (a['count'], k), (st, t.itemsize)).copy()
        return x if not a.get('normalized') else x / 255.
    return j, acc


def outside(v, t):
    """some foods are hollow and have an inside: that is only wanted once somebody cuts them"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    p = v[t]
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-12)
    k = np.arange(60)
    y = 1 - 2 * (k + .5) / 60
    d = np.stack([np.cos(k * 2.399963) * np.sqrt(1 - y * y), y, np.sin(k * 2.399963) * np.sqrt(1 - y * y)], 1)
    o = p.mean(1) + f * 2e-4
    see = np.zeros(len(p), bool)
    for q in d:
        i = np.nonzero(~see & (f @ q > .05))[0]
        if len(i):
            see[i] = np.asarray(sc.run(o[i].astype(np.float32), np.repeat(q[None], len(i), 0).astype(np.float32), query='OCCLUDED')) < 0
    return t[see]


def model(name):
    """corners, places on its own small tile (0 to 1), triangles"""
    if name in _kept:
        return _kept[name]
    import fast_simplification
    file, mesh, paint, many, dots = FOODS[name]
    j, acc = read_glb(os.path.join(GAME, file))
    m = next(x for x in j['meshes'] if x['name'] == mesh)
    q = m['primitives'][0]
    v, u, t = acc(q['attributes']['POSITION']).astype(float), acc(q['attributes']['TEXCOORD_0']).astype(float), acc(q['indices']).reshape(-1, 3)
    from thin import thinner, used
    t = outside(v, t)
    lo, hi = u.min(0), u.max(0)
    size = np.linalg.norm(np.ptp(v, axis=0))
    un = (u - lo) / (hi - lo)
    _, w = np.unique(np.round(v * 1e5).astype(np.int64), axis=0, return_inverse=True)
    best = t
    for off in np.geomspace(.002, .30, 34) * size:             # as many as allowed, not one more
        got = thinner(v, un * .10, np.zeros((len(v), 1)), t, off, crumbs=True)
        best = got
        if len(got) <= many:
            break
    t, v, un = used(best, v, un)
    _kept[name] = v, un, t, (lo, hi)
    return _kept[name]


def tiles():
    """small tiles packed on pictures of 256 x 256. -> (pictures, name -> (picture, x, y, width) in 0..1)"""
    pages, where, free = [], {}, []
    for name, (file, mesh, paint, many, dots) in sorted(FOODS.items(), key=lambda x: -x[1][4]):
        lo, hi = model(name)[3]
        same = next((n for n in where if FOODS[n][2] == paint and np.allclose(where[n][4], lo, atol=.02) and np.allclose(where[n][5], hi, atol=.02)), None)
        if same:
            where[name] = where[same]
            continue
        im = Image.open(os.path.join(GAME, paint)).convert('RGB')
        W, H = im.size
        if np.all(hi - lo > .85):
            lo, hi = np.zeros(2), np.ones(2)
        n = dots - 4
        big = np.asarray(im, float)                            # places on the picture may go past its edge and come in again on the other side
        g = (np.arange(n * 3) + .5) / (n * 3)
        X, Y = ((lo[0] + (hi[0] - lo[0]) * g) * W).astype(int) % W, ((lo[1] + (hi[1] - lo[1]) * g) * H).astype(int) % H
        c = big[Y][:, X].reshape(n, 3, n, 3, 3).mean((1, 3))
        c = np.pad(np.asarray(c, float) / 255, ((2, 2), (2, 2), (0, 0)), 'edge')
        if not free or dots == 256:
            pages.append(np.zeros((256, 256, 3)))
            spots = [(len(pages) - 1, x, y) for y in range(0, 256, dots) for x in range(0, 256, dots)]
            free = spots + free
        k, x, y = free.pop(0)
        pages[k][y:y + dots, x:x + dots] = c
        where[name] = (k, x / 256, y / 256, dots / 256, [float(a) for a in lo], [float(a) for a in hi])
    return pages, where


def into(bag, name, m):
    """lays one of them into the room, m: 4 x 4"""
    global _where
    if _where is None:
        _where = tiles()[1]
    v, un, t, _ = model(name)
    k, x, y, w = _where[name][:4]
    e = 2 / 256
    q = (np.array([x, y]) + e + un * (w - 2 * e)) * 2.         # a tile is 2 m
    p = v @ m[:3, :3].T + m[:3, 3]
    bag.tris(p[t], q[t], 'food%d' % k, bag.group())


_where = None

"""The foods and pieces of meat the game already has, as they lie in the heaps: the same shapes with fewer triangles, the same paint on small tiles of
the shops' pile of pictures. So a whole heap is part of the room, with the light and the shade of the room on it, and costs nothing extra to draw.
FOODS: name -> (model file, mesh, paint, triangles it may have, dots its tile has)"""
import json
import math
import os
import struct

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, '..', '..', 'game')
F, C, P, K, M = 'assets/food/%s', 'cutting/art/%s', 'pantry/art/%s', 'kebab/%s', 'meats/art/%s'
FOODS = {
    'carrot': (F % 'food.glb', 'Carrot', F % 'carrot.png', 40, 128), 'onion': (F % 'food.glb', 'Onion', F % 'onion.png', 42, 128),
    'mushroom': (F % 'food.glb', 'Mushroom', F % 'mushroom.png', 40, 128), 'potato': (F % 'food.glb', 'Potato', F % 'potato.png', 34, 128),
    'beetroot': (F % 'food.glb', 'Beetroot', F % 'beetroot.png', 42, 128),
    'pepper': (C % 'foods.glb', 'Pepper', C % 'pepper.png', 80, 128), 'garlic': (C % 'foods.glb', 'Garlic', C % 'garlic.png', 46, 128),
    'spinach': (C % 'foods.glb', 'Spinach', C % 'spinach.png', 84, 128), 'parsley': (C % 'foods.glb', 'Parsley', C % 'parsley.png', 92, 128),
    'cucumber': (C % 'salad.glb', 'Cucumber', C % 'cucumber.png', 32, 128),
    'tomato': (P % 'foods.glb', 'Tomato', P % 'tomato.png', 40, 128), 'lemon': (P % 'foods.glb', 'Lemon', P % 'lemon.png', 34, 128),
    'chili': (P % 'foods.glb', 'Chili', P % 'chili.png', 24, 128), 'pumpkin': (P % 'foods.glb', 'Pumpkin', P % 'pumpkin.png', 104, 128),
    'lamb': (K % 'food.glb', 'Lamb', K % 'lamb.png', 90, 128), 'tail_fat': (K % 'food.glb', 'Tail_Fat', K % 'tail_fat.png', 70, 128),
    'chicken': (C % 'foods.glb', 'Chicken', C % 'chicken.png', 100, 128), 'bone': (C % 'foods.glb', 'Bone', C % 'bone.png', 66, 128),
    'meat': (F % 'food.glb', 'Meat', F % 'meat.png', 100, 128),
    'sausage': (M % 'meats.glb', 'Sausage', M % 'sausage.png', 300, 128),
}
# These came later. They lie on pages of their own behind all others, so that the numbers of the old ones stay as they are (see goods.py)
S = 'pantry/art/spices.%s'
MORE = {
    'cloth': ('market/art/market.glb', 'Cloth', 'market/art/market.png', 160, 128),
    'oil_cruet': (S % 'glb', 'Oil_Cruet', S % 'png', 200, 256), 'honey_pot': (S % 'glb', 'Honey_Pot', S % 'png', 200, 256),
    'beef_shank': (M % 'meats.glb', 'BeefShank', M % 'beef_shank.png', 130, 128), 'lamb_shank': (M % 'meats.glb', 'LambShank', M % 'lamb_shank.png', 130, 128),
    'liver': (M % 'meats.glb', 'Liver', M % 'liver.png', 110, 64), 'chicken_fillet': (M % 'meats.glb', 'ChickenFillet', M % 'chicken_fillet.png', 110, 64),
    'pepper_bowl': (S % 'glb', 'Pepper_Bowl', S % 'png', 140, 256), 'turmeric_bowl': (S % 'glb', 'Turmeric_Bowl', S % 'png', 140, 256),
    'salt_cellar': (S % 'glb', 'Salt_Cellar', S % 'png', 140, 256),
    'egg': ('pan/pan.glb', 'Egg', 'pan/pan.png', 50, 64), 'dihn': ('pan/pan.glb', 'Butter_Pot', 'pan/pan.png', 150, 64),
}
FOODS |= MORE
# and these after those, on a page of their own again. The box for the mortar's bowls and the basket of charcoal are no foods, but they are sold like them
LATE = {
    'mortar_box': ('mortar/art/box.glb', 'Spice_Box', 'mortar/art/box.png', 420, 128),
    'charcoal': ('kebab/kebab.glb', 'Coal_Basket', 'kebab/kebab.png', 240, 128), 'coal_lumps': ('kebab/kebab.glb', None, 'liquid/art/coals.png', 170, 128),
}
FOODS |= LATE
# triangles for one that lies where a nose comes close: from 16 corners round on the ink sees a round thing and not its faces
NEAR = {'carrot': 68, 'onion': 88, 'mushroom': 80, 'potato': 66, 'beetroot': 80, 'pepper': 104, 'garlic': 88, 'spinach': 90, 'parsley': 104, 'cucumber': 58, 'tomato': 146, 'lemon': 108, 'chili': 30,
        'pumpkin': 122, 'cloth': 120, 'oil_cruet': 180, 'honey_pot': 160, 'pepper_bowl': 100, 'turmeric_bowl': 100, 'salt_cellar': 120, 'egg': 124, 'dihn': 120, 'mortar_box': 420, 'charcoal': 240, 'coal_lumps': 170,
        'lamb': 120, 'chicken': 130, 'meat': 130, 'bone': 96, 'tail_fat': 90, 'sausage': 320, 'liver': 130, 'chicken_fillet': 130, 'beef_shank': 160, 'lamb_shank': 150}
BALLS = ('tomato', 'lemon', 'potato', 'egg')
TIPPED = ('onion', 'beetroot')                                # round too, but one end runs out to a tip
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


def real(v, t):
    """where two edges of the paint meet, a corner that has moved leaves triangles behind that have no area any more"""
    p = v[t]
    return t[np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) > 2e-7]


RING, WIDE = 9, .36                                          # so many corners round the tip of an onion, and how far from it, in radians


def ball(v, t, many, tip=False):
    """(corners, triangles) of a full round thing without dents: its sides are spread so that it bends by the same little bit at every edge. Simplifying leaves some edges sharp, and the ink draws those"""
    from scipy.spatial import ConvexHull
    from trimesh.triangles import closest_point
    c, half = (v.max(0) + v.min(0)) / 2, np.ptp(v, axis=0) / 2
    if tip:                                                    # the round part says where the middle is, not the tip
        a = np.linalg.norm(np.cross(v[t][:, 1] - v[t][:, 0], v[t][:, 2] - v[t][:, 0]), axis=1)
        c = (v[t].mean(1) * a[:, None]).sum(0) / a.sum()
        half = np.ones(3) * np.median(np.linalg.norm(v[t].mean(1) - c, axis=1))
    n = many // 2 + 2
    k = np.arange(n)
    y = 1 - 2 * (k + .5) / n
    d = np.stack([np.cos(k * 2.399963) * np.sqrt(1 - y * y), y, np.sin(k * 2.399963) * np.sqrt(1 - y * y)], 1)
    held = 0
    if tip:                                                    # one corner sits just where the neck or the tail ends, in a close ring of others: with only five sides round it
        q = v - c                                              # the ink drew a line down each, and three or four of them are a plus
        q = q[np.linalg.norm(q, axis=1).argmax()]
        q /= np.linalg.norm(q)
        a = np.cross(q, np.eye(3)[np.abs(q).argmin()])
        a /= np.linalg.norm(a)
        b, w = np.cross(q, a), np.arange(RING) * 2 * np.pi / RING
        d = d[np.argsort(-d @ q)]
        end, held = 0, RING + 1
        d[0] = q
        d[1:held] = np.cos(WIDE) * q + np.sin(WIDE) * (np.cos(w)[:, None] * a + np.sin(w)[:, None] * b)
    for _ in range(200 if tip else 60):                        # they push each other apart until all are equally far from their neighbours
        e = d[:, None] - d[None]
        q = (e ** 2).sum(-1) + np.eye(n)
        push = .3 / n * (e / q[..., None] ** 1.5).sum(1)
        push[:held] = 0
        d = d + push
        d /= np.linalg.norm(d, axis=1, keepdims=True)
    long = np.eye(3)[half.argmax()]
    if half.max() > 1.3 * np.median(half):                     # a lemon has its two tips
        d[np.argmax(d @ long)], d[np.argmin(d @ long)] = long, -long
    tri = ConvexHull(d).simplices
    f = np.cross(d[tri[:, 1]] - d[tri[:, 0]], d[tri[:, 2]] - d[tri[:, 0]])
    tri = np.where((np.einsum('ij,ij->i', f, d[tri].mean(1)) < 0)[:, None], tri[:, ::-1], tri)
    w = d * half ** 2 / np.linalg.norm(d * half, axis=1, keepdims=True)      # where an egg of this size looks that way
    w /= np.linalg.norm(w, axis=1, keepdims=True)
    p, face = v[t], np.cross(v[t][:, 1] - v[t][:, 0], v[t][:, 2] - v[t][:, 0])
    out = []
    for x in w:                                                # straight out from the middle to its skin
        on = np.abs(face @ x) > 1e-12
        far = np.einsum('ij,ij->i', face[on], p[on, 0] - c) / (face[on] @ x)
        hit = c + far[:, None] * x
        q = closest_point(p[on], hit)
        ok = (np.linalg.norm(q - hit, axis=1) < 1e-5) & (far > 0)
        out.append(c + x * (far[ok].max() if ok.any() else half.min()))
    out = np.array(out)
    if tip:                                                    # the skin has flat sides of its own: evened out, or the ink finds them. The tip stays
        far, k = np.linalg.norm(out - c, axis=1), np.zeros((n, n), bool)
        k[tri.reshape(-1), np.roll(tri, 1, 1).reshape(-1)] = k[np.roll(tri, 1, 1).reshape(-1), tri.reshape(-1)] = True
        far[end] = np.median(far) * .35 + np.linalg.norm(v - c, axis=1).max() * .65
        ring = k[end].copy()
        k[:, end] = False
        for _ in range(2):
            far = np.where(np.arange(n) == end, far, .5 * far + .5 * (k @ far) / k.sum(1))
        far[ring] += .22 * (far[end] - far[ring])              # and it grows out of round shoulders
        out = c + w * far[:, None]
    return out, tri


def rounder(v, u, t, many, paint=True, made=None):
    """for full round things: fewer triangles by their shape alone, then every triangle looks up on the old skin which paint it wears. So the lines where
    the paint is cut open hold no corners fast, as they do in `thinner`"""
    import meshoptimizer as mo
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    from trimesh.triangles import closest_point, points_to_barycentric
    _, first, w = np.unique(np.round(v * 2e4).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    V, T = v[first].astype(np.float32), w.reshape(-1)[t].astype(np.uint32)
    T = T[(T[:, 0] != T[:, 1]) & (T[:, 1] != T[:, 2]) & (T[:, 2] != T[:, 0])]
    out = np.empty(T.size, np.uint32)
    n = mo.simplify(out, np.ascontiguousarray(T.reshape(-1)), np.ascontiguousarray(V), target_index_count=many * 3, target_error=1.)
    new = real(V.astype(float), out[:n].reshape(-1, 3).astype(int))
    if made:                                                   # a shape of its own that only wants the paint
        V, new = made
    if not paint:
        k, w = np.unique(new, return_inverse=True)
        return V[k].astype(float), None, w.reshape(-1, 3)
    k = len(v)
    field = connected_components(coo_matrix((np.ones(len(t) * 2), (np.r_[t[:, 0], t[:, 1]], np.r_[t[:, 1], t[:, 2]])), (k, k)), False)[1][t[:, 0]]
    old = v[t]
    face = np.cross(old[:, 1] - old[:, 0], old[:, 2] - old[:, 0])
    face /= np.maximum(np.linalg.norm(face, axis=1, keepdims=True), 1e-12)

    def near(p, which):
        q = closest_point(old[which], np.repeat(p[None], which.sum(), 0))
        return np.linalg.norm(q - p, axis=1), q
    P, U = [], []
    for a in new:
        p = V[a].astype(float)
        f = np.cross(p[1] - p[0], p[2] - p[0])
        d = near(p.mean(0), np.ones(len(old), bool))[0] + .02 * (1 - face @ (f / np.linalg.norm(f)))
        mine = field == field[np.argmin(d)]
        i = np.nonzero(mine)[0]
        for c in p:
            d, q = near(c, mine)
            j = np.argmin(d)
            b = np.nan_to_num(points_to_barycentric(old[i[j]][None], q[j][None])[0], nan=1 / 3)
            P.append(c), U.append(b @ u[t[i[j]]])
    P, U = np.array(P), np.array(U)
    _, first, w = np.unique(np.round(np.c_[P * 1e5, U * 2048]).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], w.reshape(-1, 3)


def bowl(v, u, t, many, waist=None):
    """a bowl as it came off the wheel, and what was poured into it as a low round heap. waist: how high it has one more ring, where its glaze ends. Thinned like the rest the rim gets corners and the heap looks like crumpled paper"""
    from thin import pieces
    _, one = np.unique(np.round(v, 5), axis=0, return_inverse=True)
    of = pieces(v[np.unique(one.reshape(-1), return_index=True)[1]], one.reshape(-1)[t])
    clay, poured = np.argsort(-np.bincount(of))[:2]
    p, q = v[np.unique(t[of == clay])], v[np.unique(t[of == poured])]
    m = (p.max(0) + p.min(0)) / 2
    far = lambda w: np.hypot(w[:, 0] - m[0], w[:, 2] - m[2])
    low, top, full = p[:, 1].min(), p[:, 1].max(), np.median(q[far(q) > .93 * far(q).max(), 1])
    lip = far(p[p[:, 1] > top - .002])
    fine = many > 80
    n = 12 if fine else 8
    a = np.arange(n) * math.tau / n
    ring = lambda r, y: np.stack([m[0] + np.cos(a) * r, a * 0 + y, m[2] - np.sin(a) * r], 1)
    skin = p[far(p) > .8 * np.interp(p[:, 1], [low, top], [far(p[p[:, 1] < low + .002]).max(), lip.max()])]
    belly = skin[np.argmin(np.abs(skin[:, 1] - low - .45 * (top - low))), 1]      # where its outside has corners about half way up
    R = [ring(far(p[p[:, 1] < low + .002]).max(), low)] + ([ring(far(skin[np.abs(skin[:, 1] - belly) < .002]).max(), belly)] if fine else []) + ([ring(far(skin[np.abs(skin[:, 1] - waist) < .002]).max(), waist)] if fine and waist else []) + [ring(lip.max(), top)] + ([ring(max(lip.min(), far(q).max()), top - .0005)] if fine else []) + [ring(far(q).max(), full)]
    T = [x for j in range(len(R) - 1) for i in range(n) for x in ((j * n + i, j * n + (i + 1) % n, (j + 1) * n + i), (j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i))]
    heap = np.r_[R[-1], [[m[0], full + far(q).max() * .09, m[2]]]]
    got = rounder(v, u, t[of == clay], 14, made=(np.concatenate(R), np.array(T))), rounder(v, u, t[of == poured], 14, made=(heap, np.array([(i, (i + 1) % n, n) for i in range(n)])))
    return np.r_[got[0][0], got[1][0]], np.r_[got[0][1], got[1][1]], np.r_[got[0][2], got[1][2] + len(got[0][0])]


def spice_box():
    """the box for the mortar's bowls with a sixth of its triangles: the same boards, bags, lemon and jug in the same places (tools/art/spice_box.py), only what nobody sees between and under them is left out"""
    import importlib
    import sys
    was, sys.argv = sys.argv, ['', '', '']
    try:
        o = importlib.import_module('spice_box')
    finally:
        sys.argv = was
    P, U = [], []

    def face(q, uv):                                           # q against the clock, seen from outside
        for k in range(1, len(q) - 1):
            P.append([q[0], q[k], q[k + 1]]), U.append([uv[0], uv[k], uv[k + 1]])
    quad = lambda q, box, a=(0, 0), b=(1, 1): face(q, [o.spot(box, x, y) for x, y in ((a[0], b[1]), (b[0], b[1]), (b[0], a[1]), (a[0], a[1]))])
    X, Z, H, T = o.X, o.Z, o.HIGH, o.T
    for s in (1, -1):                                          # two boards on each side, the dark gap between them, and their upper edge
        for k, (lo, hi) in enumerate(((0, .0205), (.0225, H))):
            v0 = .05 + .24 * k + .5 * (s > 0)
            quad([(-s * X, lo, s * Z), (s * X, lo, s * Z), (s * X, hi, s * Z), (-s * X, hi, s * Z)], o.WOOD, (0, v0), (1, v0 + .20))
        quad([(-s * X, .0205, s * (Z - .002)), (s * X, .0205, s * (Z - .002)), (s * X, .0225, s * (Z - .002)), (-s * X, .0225, s * (Z - .002))], o.WOOD, (.56, .14), (.60, .16))
        quad([(-s * X, H, s * Z), (s * X, H, s * Z), (s * X, H, s * (Z - T)), (-s * X, H, s * (Z - T))], o.WOOD, (0, .5), (1, .56))
        quad([(s * X, .030, s * (Z - T)), (-s * X, .030, s * (Z - T)), (-s * X, H, s * (Z - T)), (s * X, H, s * (Z - T))], o.WOOD, (.3, .1), (1, .2))
    line = [(-Z, 0), (Z, 0), (Z, H + .003), (.0230, .088), (.0170, .1180), (.0095, .1255), (-.0095, .1255), (-.0170, .1180), (-.0230, .088), (-Z, H + .003)]
    for s in (1, -1):                                          # the two end boards
        for x, out in ((s * X, s), (s * (X - T * 1.55), -s)):
            uv = [o.spot(o.WOOD, .06 + y / .1255 * .44 + (.45 if s > 0 else 0), .5 + z / (2 * Z) * .96) for z, y in line]
            q = [(x, y, z) for z, y in line]
            face(q[::-1] if out > 0 else q, uv[::-1] if out > 0 else uv)
        for (z0, y0), (z1, y1) in list(zip(line, line[1:] + line[:1]))[1:]:
            a, b = s * X, s * (X - T * 1.55)
            x0, x1 = min(a, b), max(a, b)
            quad([(x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)], o.END, (.1, .1), (.3, .6))
    an = np.arange(9) * np.pi / 4 + .2                         # the bar
    for a, b, k in zip(an, an[1:], range(8)):
        c = lambda x, w: (x, o.BAR + o.R * np.cos(w), o.R * np.sin(w))
        quad([c(-X - .012, b), c(X + .012, b), c(X + .012, a), c(-X - .012, a)], o.WOOD, (0, .08 + .07 * (k % 4)), (1, .15 + .07 * (k % 4)))
        for s in (1, -1):
            e = [(s * (X + .012), o.BAR, 0), c(s * (X + .012), a), c(s * (X + .012), b)]
            face(e if s > 0 else e[::-1], [o.spot(o.END, .5, .5)] * 3)
    g = np.random.default_rng(3)

    def cup(at, rings, box, top, fill, up, n, seed):
        """rings: (how far out, how high) from below to the rim and in again; top: what it is filled with"""
        w = np.arange(n + 1) * 2 * np.pi / n + seed
        R = [np.stack([at[0] + r * np.cos(w), 0 * w + y, at[1] - r * np.sin(w)], 1) for r, y in rings]
        for k, (A, B) in enumerate(zip(R, R[1:])):
            v1, v0 = 1 - .9 * k / (len(R) - 1), 1 - .9 * (k + 1) / (len(R) - 1)
            for i in range(n):
                quad([A[i], A[i + 1], B[i + 1], B[i]], box, (abs(1 - 2 * i / n), v0), (abs(1 - 2 * (i + 1) / n), v1))
        m = (at[0], rings[-1][1] + up, at[1])
        for i in range(n):
            face([m, R[-1][i], R[-1][i + 1]], [o.spot(top, .5, .5)] + [o.spot(top, .5 + .46 * np.cos(q + 1), .5 + .46 * np.sin(q + 1)) for q in (w[i], w[i + 1])])
    for i, (x, z) in enumerate(o.ROW):                         # ten bags: only what stands over the boards
        at, h = (x + g.uniform(-.0008, .0008), z + g.uniform(-.0008, .0008)), g.uniform(-.0015, .0035)
        cup(at, [(o.BAG * .92, .020), (o.BAG * 1.03, .0520 + h), (o.BAG * .86, .0530 + h)], o.LINEN, o.TILE[o.WHAT[i]], None, .004, 8, i * .7)
    cup(o.JUG, [(.0185, .020), (.0140, .0475), (.0160, .0552), (.0135, .0520)], o.TILE['clay'], o.TILE['juice'], None, 0, 8, 0)
    c, w = np.array(o.LEMON[:3]), np.arange(8) * np.pi / 4     # the lemon lies on its side
    d, e = np.array([np.cos(o.LEMON[3]), 0, -np.sin(o.LEMON[3])]), np.array([np.sin(o.LEMON[3]), 0, np.cos(o.LEMON[3])])
    R = [[c + d * l * .86 + (e * np.cos(q) + np.array([0, 1, 0]) * np.sin(q)) * r * .86 for q in w] for l, r in ((-.029, .004), (-.020, .0145), (0, .0196), (.020, .0145), (.029, .004))]
    for k in range(4):
        for i in range(8):
            j = (i + 1) % 8
            quad([R[k][j], R[k][i], R[k + 1][i], R[k + 1][j]], o.PEEL, (abs(1 - i / 4), k / 4), (abs(1 - (i + 1) / 4), (k + 1) / 4))
    for k, s in ((0, -1), (4, 1)):
        q = R[k][::-1] if s > 0 else R[k]
        face(q, [o.spot(o.PEEL, .5, .04)] * 8)
    face([(-X + T, .012, Z - T), (X - T, .012, Z - T), (X - T, .012, -Z + T), (-X + T, .012, -Z + T)], [(.86, .86), (.96, .86), (.96, .96), (.86, .96)])      # between them it is dark
    P, U = np.array(P), np.array(U)
    return P.reshape(-1, 3), U.reshape(-1, 2), np.arange(len(P) * 3).reshape(-1, 3)


def coal_basket(v, u, t):
    """the real basket's skin on a round one: thinned it gets corners in its rim"""
    n = 14
    a = np.arange(n) * math.tau / n
    R = [np.stack([np.cos(a) * r, a * 0 + y, -np.sin(a) * r], 1) for r, y in ((.077, 0), (.0935, .040), (.1035, .085), (.1075, .122), (.1025, .130), (.0945, .122), (.0915, .085))]
    T = [x for j in range(len(R) - 1) for i in range(n) for x in ((j * n + i, j * n + (i + 1) % n, (j + 1) * n + i), (j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i))]
    T += [((len(R) - 1) * n + i, (len(R) - 1) * n + (i + 1) % n, len(R) * n) for i in range(n)]      # closed under the lumps
    return rounder(v, u, t, 14, made=(np.concatenate(R + [[[0, .080, 0]]]), np.array(T)))


def lumps(many=17):
    """charcoal as it lies in the real basket, a little over its rim: _pile() in game/kebab/plain.gd, without what is under each lump"""
    P, U, r = [], [], np.random.default_rng(4)
    for i in range(many):
        a, far = i * 2.4, .078 * math.sqrt(i / 16)
        at = np.array([math.cos(a) * far, .108 + .028 * (1 - far / .078), math.sin(a) * far])
        x, y, z = r.uniform(-.5, .5), r.uniform(0, math.tau), r.uniform(-.5, .5)
        cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
        M = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
        h = r.uniform(.020, .028)
        u = r.random(2) * .6
        top = at + M @ np.array([r.uniform(-.3, .3), .8, r.uniform(-.3, .3)]) * h
        p = [at + M @ np.array([math.cos(w) * (.9 + .2 * math.sin(n * 2 + i)), .2 * math.sin(n * 3 + i), math.sin(w) * (.8 + .2 * math.cos(n + i * 2))]) * h for n, w in enumerate(np.arange(5) * math.tau / 5)]
        for k in range(5):
            a_, b_ = p[k], p[(k + 1) % 5]
            low = np.array([0, h, 0])
            for t in ((top, b_, a_), (a_, b_, b_ - low), (a_, b_ - low, a_ - low)):
                P.append(t), U.append([np.clip(u + np.array([v[0] - at[0], v[2] - at[2] + v[1] - at[1]]) * 5, 0, 1) for v in t])
    P, U = np.array(P), np.array(U)
    return P.reshape(-1, 3), U.reshape(-1, 2), np.arange(len(P) * 3).reshape(-1, 3)


def model(name, near=False):
    """corners, places on its own small tile (0 to 1), triangles. near: with as many triangles as NEAR says; .6: with six tenths of them, for one that lies under others or hangs high"""
    if (name, near) in _kept:
        return _kept[name, near]
    if name in ('mortar_box', 'coal_lumps'):
        _kept[name, near] = *(spice_box() if name == 'mortar_box' else lumps()), (np.zeros(2), np.ones(2))
        return _kept[name, near]
    file, mesh, paint, many, dots = FOODS[name]
    many = max(16, int(NEAR.get(name, many) * near)) if near else many
    j, acc = read_glb(os.path.join(GAME, file))
    m = next(x for x in j['meshes'] if x['name'] == mesh)
    q = m['primitives'][0]
    v, u, t = acc(q['attributes']['POSITION']).astype(float), acc(q['attributes']['TEXCOORD_0']).astype(float), acc(q['indices']).reshape(-1, 3)
    from thin import thinner, used
    t = outside(v, t)
    lo, hi = (u.min(0), u.max(0)) if dots < 256 else (np.zeros(2), np.ones(2))      # one picture for several things stays whole
    size = np.linalg.norm(np.ptp(v, axis=0))
    un = (u - lo) / (hi - lo)
    if name not in ('spinach', 'parsley', 'cloth') + (() if near else ('carrot',)):
        if name == 'beetroot':                                 # its two stalks, seen from their end, are a dark plus
            from thin import pieces
            _, one = np.unique(np.round(v, 5), axis=0, return_inverse=True)
            of = pieces(v[np.unique(one.reshape(-1), return_index=True)[1]], one.reshape(-1)[t])
            t = t[of == np.bincount(of).argmax()]
        if name in TIPPED and near and many > 60:
            v, un, t = rounder(v, un, t, 16, made=ball(v, t, many, True))
        elif name in BALLS and near:
            from thin import pieces
            _, one = np.unique(np.round(v, 5), axis=0, return_inverse=True)
            of = pieces(v[np.unique(one.reshape(-1), return_index=True)[1]], one.reshape(-1)[t])
            body = np.bincount(of).argmax()
            small = [i for i in range(of.max() + 1) if i != body] if many > 90 else []      # the tomato's five little leaves and its stalk: all of them or none
            got = [rounder(v, un, t[of == body], 16, made=ball(v, t[of == body], many - 6 * len(small)))] + [rounder(v, un, t[of == i], 6) for i in small]
            base = np.cumsum([0] + [len(q[0]) for q in got])
            v, un, t = np.concatenate([q[0] for q in got]), np.concatenate([q[1] for q in got]), np.concatenate([q[2] + b for q, b in zip(got, base)])
        elif name == 'charcoal':
            v, un, t = coal_basket(v, un, t)
        elif name in ('pepper_bowl', 'turmeric_bowl', 'salt_cellar', 'dihn'):
            v, un, t = bowl(v, un, t, many, .040 if name == 'dihn' else None)
        else:
            v, un, t = rounder(v, un, t, many)
        _kept[name, near] = v, un, t, (lo, hi)
        return _kept[name, near]
    best = t
    for off in np.geomspace(.002, .30, 60) * size:             # as many as allowed, not one more
        got = real(v, thinner(v, un * .10, np.zeros((len(v), 1)), t, off, crumbs=True))
        best = got
        if len(got) <= many:
            break
    t, v, un = used(best, v, un)
    _kept[name, near] = v, un, t, (lo, hi)
    return _kept[name, near]


def sprig(name):
    """a bunch of 'spinach' or 'parsley' for the phone, a quarter of the triangles: every leaf whole, only with fewer corners round its edge, and three of its stalks. Thinning would tear the leaves"""
    if ('sprig', name) in _kept:
        return _kept['sprig', name]
    from make import pieces
    file, mesh = FOODS[name][:2]
    j, acc = read_glb(os.path.join(GAME, file))
    q = next(x for x in j['meshes'] if x['name'] == mesh)['primitives'][0]
    v, u, t = acc(q['attributes']['POSITION']).astype(float), acc(q['attributes']['TEXCOORD_0']).astype(float), acc(q['indices']).reshape(-1, 3)
    lo, hi = u.min(0), u.max(0)
    of, V, U, T = pieces(v, t), [], [], []
    corners, stalks = (9, 4) if name == 'spinach' else (5, 3)

    def add(p, w, tri):
        n = sum(len(x) for x in V)
        V.append(np.asarray(p)), U.append(np.asarray(w)), T.append(np.asarray(tri) + n)
    for g in range(of.max() + 1):
        mine = t[of == g]
        if np.ptp(u[np.unique(mine)], axis=0).max() < .3:      # a stalk
            stalks -= 1
            if stalks < 0:
                continue
            i = np.unique(mine)
            z = v[i, 2]
            a, b = i[z > z.max() - .004], i[z < z.min() + .012]
            c = [v[a].mean(0), v[b].mean(0)]
            ring = np.array([[math.cos(k * math.tau / 3) * .0042, math.sin(k * math.tau / 3) * .0042, 0] for k in range(3)])
            w = [u[a].mean(0), u[b].mean(0)]
            add(np.r_[c[0] + ring, c[1] + ring], [w[0]] * 3 + [w[1]] * 3, [x for k in range(3) for x in ((k, k + 3, (k + 1) % 3), ((k + 1) % 3, k + 3, (k + 1) % 3 + 3))])
            continue
        half = u[mine].mean(1)[:, 0] > (lo[0] + hi[0]) / 2
        for side in (mine[half], mine[~half]):                 # its upper side, which has its own half of the picture. The other one lies towards the floor
            if np.cross(v[side[:, 1]] - v[side[:, 0]], v[side[:, 2]] - v[side[:, 0]]).sum(0)[1] > 0:
                continue
            place_ = {}
            for i in np.unique(side):
                place_.setdefault(tuple(np.round(v[i] * 1e5).astype(int)), i)
            same = {i: place_[tuple(np.round(v[i] * 1e5).astype(int))] for i in np.unique(side)}
            edges = {(same[x[k]], same[x[(k + 1) % 3]]) for x in side for k in range(3)}
            after = {a: b for a, b in edges if (b, a) not in edges}
            ring = [next(iter(after))]
            while after[ring[-1]] != ring[0] and len(ring) < len(after):
                ring.append(after[ring[-1]])
            while len(ring) > corners:                         # the corner that says least goes first
                p = v[ring]
                ring.pop(int(np.argmin(np.linalg.norm(np.cross(p - np.roll(p, 1, 0), np.roll(p, -1, 0) - p), axis=1))))
            n = len(ring)
            r = int(np.argmax(v[ring, 2]))                     # where the stalk comes in, all its triangles meet there
            ring = ring[r:] + ring[:r]
            add(v[ring], u[ring], [(0, k, k + 1) for k in range(1, n - 1)])
    _kept['sprig', name] = np.concatenate(V), (np.concatenate(U) - lo) / (hi - lo), np.concatenate(T), (lo, hi)
    return _kept['sprig', name]


def tiles(more=False):
    """small tiles packed on pictures of 256 x 256. -> (pictures, name -> (picture, x, y, width) in 0..1). more: those of MORE, 2: of LATE"""
    from household import meat
    pages, where, free = [] if more else [meat.page()], {}, []                 # the first page belongs to what hangs at the butcher's
    for name, (file, mesh, paint, many, dots) in sorted(((k, q) for k, q in FOODS.items() if (2 if k in LATE else k in MORE) == more), key=lambda x: -x[1][4]):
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
        if name == 'tail_fat':                                 # a red streak in it would make bacon of it
            pink = np.clip((c[..., :1] - c[..., 1:2] - 16) / 8, 0, 1)
            c = c * (1 - pink) + np.array([198, 184, 160.]) * pink
        if name == 'lemon':                                    # beside the real one in its own light the picture is too light and too cold
            c = c * [.90, .80, .68]
        if name == 'egg':
            c = c * .91
        if name == 'coal_lumps':                               # dyed in the game, see _dress() in game/kebab/plain.gd
            c = c * [.67, .66, .665]
        c = np.pad(np.asarray(c, float) / 255, ((2, 2), (2, 2), (0, 0)), 'edge')
        if not free:
            pages.append(np.zeros((256, 256, 3)))
            spots = [(len(pages) - 1, x, y, dots) for y in range(0, 256, dots) for x in range(0, 256, dots)]
            free = spots + free
        k, x, y, room = free.pop(0)
        free = [(k, x + i, y + j, dots) for j in range(0, room, dots) for i in range(0, room, dots) if i or j] + free      # a small one takes only its part of it
        pages[k][y:y + dots, x:x + dots] = c
        where[name] = (k, x / 256, y / 256, dots / 256, [float(a) for a in lo], [float(a) for a in hi])
    return pages, where


def into(bag, name, m, near=False):
    """lays one of them into the room, m: 4 x 4"""
    global _where
    if _where is None:
        _where = {k: ('food%d' % q[0], *q[1:]) for k, q in tiles()[1].items()} | {k: ('more%d' % q[0], *q[1:]) for k, q in tiles(True)[1].items()} | {k: ('more%d' % (q[0] + 2), *q[1:]) for k, q in tiles(2)[1].items()}
    v, un, t, _ = model(name, near)
    k, x, y, w = _where[name][:4]
    e = 2 / 256
    q = (np.array([x, y]) + e + un * (w - 2 * e)) * 2.         # a tile is 2 m
    p = v @ m[:3, :3].T + m[:3, 3]
    bag.tris(p[t], q[t], k, bag.group())


_where = None

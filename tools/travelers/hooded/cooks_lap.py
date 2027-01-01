"""Puts two later decisions of cooks.py into the finished cooks without building them again (that takes 13 GB of memory and changes every
garment a little): the apron lies over the tunic when a cook sits, and nothing sticks out of its pocket. And a third one that only is here:
what lies under the cape and the cloak is marked, see UNDER.
    python3 hooded/cooks_lap.py ../../game/assets/travelers/        once; a second time changes nothing"""
import json
import os
import struct
import sys

import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

FOLDER = sys.argv[1]
sys.argv = sys.argv[:1]
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from tailor import *  # noqa

KIND = {5126: '<f4', 5123: '<u2', 5125: '<u4', 5121: 'u1'}
WIDE = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}

# Above the belt these count as so much further away than they are, metres, so that what lies over them wins however the cook bends
# (green of the vertex colour, read by travelers/traveler.gdshader: 0.4 m at 1, and only below 0.25)
UNDER = {'tunic': .08, 'apron': .04, 'cloak': .025}

for n in range(4):
    path = os.path.join(FOLDER, 'cook_%d.glb' % n)
    b = bytearray(open(path, 'rb').read())
    L = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + L])
    raw = b[28 + L:]
    p = j['meshes'][0]['primitives'][0]

    def get(i):
        a = j['accessors'][i]
        c = WIDE[a['type']]
        return np.frombuffer(raw, KIND[a['componentType']], a['count'] * c, j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, c)

    P = get(p['attributes']['POSITION'])
    tri = get(p['indices']).reshape(-1, 3)
    w = np.unique(np.round(P, 5), axis=0, return_inverse=True)[1].ravel()
    e = np.concatenate([w[tri[:, :2]], w[tri[:, 1:]]])
    piece = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(w.max() + 1,) * 2))[1][w]
    apron, gone, under = [], [], {}
    for c in np.unique(piece[tri[:, 0]]):
        q = P[piece == c]
        lo, hi = q.min(0), q.max(0)
        if lo[1] < .66 and hi[1] > 1.2 and hi[2] < -.05 and hi[0] - lo[0] > .3:
            apron.append(c)
            under[c] = 'apron', 1.07
        elif lo[1] < .66 and 1.35 < hi[1] < 1.45:
            under[c] = 'tunic', 1.07
        elif .98 < lo[1] < 1.04 and hi[1] < 1.35 and hi[2] > .15:
            under[c] = 'cloak', 1.16
        elif lo[1] > .85 and hi[1] < 1.06 and hi[2] < -.11 and max(-lo[0], hi[0]) < .11:
            gone.append(c)
    assert len(apron) == 1 and sorted(k for k, _ in under.values()) == ['apron', 'cloak', 'tunic'], (apron, under)
    C = get(p['attributes']['COLOR_0'])
    assert C.dtype == np.uint8, C.dtype
    for c, (kind, y) in under.items():
        m = piece == c
        C[m, 1] = np.round(255 * UNDER[kind] / .4 * np.clip((P[m, 1] - y) / .07, 0, 1))
    f = Folk('cook_%d' % n, leg=1.18, trunk=.94, head=(0, 4, 0), skull=.78, cloak=(94.4 + 39 * .94, 94.4 + 28 * .94, 94.4 + 17 * .94),
             extra=[('tip', 'head', V3(0, 180, 0)), ('hang_a', 'hips', V3(17, 107, 0))])
    names = [j['nodes'][i]['name'] for i in j['skins'][0]['joints']]
    assert names == list(f.names), (names, f.names)
    m = piece == apron[0]
    W = f.w_trunk(P[m].astype(float) * 100, .3, 12.5)
    k = np.argsort(-W, axis=1)[:, :4]
    v = np.take_along_axis(W, k, 1)
    v /= v.sum(1, keepdims=True)
    J, V = get(p['attributes']['JOINTS_0']), get(p['attributes']['WEIGHTS_0'])
    assert V.dtype.kind == 'f', V.dtype
    J[m], V[m] = k, v
    keep = tri[~np.isin(piece[tri[:, 0]], gone)]
    a = j['accessors'][p['indices']]
    tri.reshape(-1)[:keep.size] = keep.ravel()
    a['count'] = int(keep.size)
    t = json.dumps(j, separators=(',', ':')).encode()
    assert len(t) <= L
    b[20:20 + L] = t + b' ' * (L - len(t))
    b[28 + L:] = raw
    open(path, 'wb').write(b)
    # the shadow of what was in the pocket is painted on the cloth: cloth from right beside it goes there
    U = get(p['attributes']['TEXCOORD_0'])[m]
    pic = path[:-4] + '.png'
    im = np.asarray(Image.open(pic).convert('RGB')).copy()
    lo, hi = np.floor(U.min(0) * im.shape[1]).astype(int), np.ceil(U.max(0) * im.shape[1]).astype(int)
    box = im[lo[1] + 35:lo[1] + 61, lo[0] + 14:hi[0] - 14]
    light = box.astype(float).mean(2)
    dark = ndimage.binary_opening(light < .72 * np.median(light), np.ones((3, 1)))
    dark = ndimage.binary_dilation(dark, np.ones((3, 3)), 2) if dark.sum() > 12 else dark & False
    for y, row in enumerate(dark):
        runs = ndimage.label(row)[0]
        for r in range(1, runs.max() + 1):
            x = np.nonzero(runs == r)[0]
            left = [box[y, max(x[0] - 1 - i, 0)].copy() for i in range(len(x))]
            right = [box[y, min(x[-1] + 1 + i, len(row) - 1)].copy() for i in range(len(x))]
            for i, at in enumerate(x):
                box[y, at] = left[i] if i < len(x) / 2 else right[len(x) - 1 - i]
    if dark.any():
        Image.fromarray(im).save(pic, optimize=True)
    print('cook_%d: apron %d points, %d triangles taken away' % (n, m.sum(), len(tri) - len(keep)))

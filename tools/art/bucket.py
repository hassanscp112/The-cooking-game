"""The cart's water bucket as a thing of its own: art/cart/phone/kit_phone.glb -> game/liquid/art/bucket.glb, painted on the same picture (kit.png).
   python tools/art/bucket.py art/cart/phone/kit_phone.glb game/liquid/art/bucket.glb
The painted water comes out of it (real water goes in), it is turned so that its two ears lie on X, and the handle becomes its own piece
that stands straight up and turns about the ears: zero is the ears' height, EAR in game/liquid/bucket.gd."""
import json
import math
import os
import struct
import sys

import numpy as np

SRC, OUT = sys.argv[1:3]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb  # noqa: E402

EAR = .248
b = open(SRC, 'rb').read()
n = struct.unpack('<I', b[12:16])[0]
j, d = json.loads(b[20:20 + n]), b[28 + n:]


def acc(i):
    a = j['accessors'][i]
    v = j['bufferViews'][a['bufferView']]
    k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3}[a['type']]
    t = {5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a['componentType']]
    return np.frombuffer(d, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)


p = j['meshes'][next(x for x in j['nodes'] if x['name'].startswith('Water_Bucket'))['mesh']]['primitives'][0]
V, N, U = (acc(p['attributes'][k]).astype(float) for k in ('POSITION', 'NORMAL', 'TEXCOORD_0'))
T = acc(p['indices']).reshape(-1, 3).astype(int)

# which corners hang together
ids = {}
w = np.array([ids.setdefault(tuple(np.round(v, 5)), len(ids)) for v in V])
up = list(range(len(ids)))


def root(a):
    while up[a] != a:
        a = up[a]
    return a


for t in w[T]:
    for k in t[1:]:
        up[root(k)] = root(t[0])
r = np.array([root(k) for k in w])


def piece(keep):
    t = T[np.isin(r[T[:, 0]], keep)]
    k, t = np.unique(t, return_inverse=True)
    return V[k], N[k], U[k], t.reshape(-1, 3)


body, bail = [], []
for q in np.unique(r):
    y = V[r == q][:, 1]
    if y.max() - y.min() < .003:
        continue                                          # the painted water
    (bail if y.min() > .23 else body).append(q)

a = 2 * math.pi * .5 / 14                                 # where the ears are, see tools/cart/kit.py
c, s = math.cos(a), math.sin(a)
# the kit's Y is our -Z
Ry = np.array([[c, 0, -s], [0, 1, 0], [s, 0, c]])
v, nn, uu, t = piece(body)
v, nn = v @ Ry.T, nn @ Ry.T
g = Glb()
g.j['materials'] = [dict(name='Kit')]
g.add('Bucket', v, nn, uu, t, 0)
v, nn, uu, t = piece(bail)
v, nn = v @ Ry.T - (0, EAR, 0), nn @ Ry.T
top = v[np.argmax(v[:, 1])]
lean = math.atan2(top[2], top[1])
c, s = math.cos(-lean), math.sin(-lean)
Rx = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
v, nn = v @ Rx.T, nn @ Rx.T
g.add('Bail', v, nn, uu, t, 0)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
g.save(OUT)
print('body', body, 'bail lean', round(math.degrees(lean)), v.min(0).round(3), v.max(0).round(3))

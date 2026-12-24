"""Takes the phone cart and its gear from art/cart/phone and makes the light copies the game loads.
   python prepare_cart.py ART_DIR OUT_DIR
Every loose thing gets its own sensible axes: base on the floor, tools with the handle towards the cook (+Z), knife edge down."""
import io
import json
import os
import struct
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb

SRC, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)


class Src:
    def __init__(self, path):
        b = open(path, 'rb').read()
        n = struct.unpack('<I', b[12:16])[0]
        self.j, self.b = json.loads(b[20:20 + n]), b[28 + n:]

    def acc(self, i):
        a = self.j['accessors'][i]
        v = self.j['bufferViews'][a['bufferView']]
        k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        t = {5123: np.uint16, 5125: np.uint32, 5126: np.float32, 5121: np.uint8}[a['componentType']]
        return np.frombuffer(self.b, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)

    def part(self, name, mat=None):
        nd = next(n for n in self.j['nodes'] if n['name'].split('.')[0] == name)
        out = []
        for p in self.j['meshes'][nd['mesh']]['primitives']:
            if mat is None or p['material'] == mat:
                out.append((self.acc(p['attributes']['POSITION']).astype(float), self.acc(p['attributes']['NORMAL']).astype(float), self.acc(p['attributes']['TEXCOORD_0']).astype(float), self.acc(p['indices']).reshape(-1, 3).astype(int)))
        x, y, z, w = nd.get('rotation', [0, 0, 0, 1])
        R = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        return join(out), R, np.array(nd.get('translation', [0, 0, 0]), float)

    def picture(self, word):
        i = next(i for i in self.j['images'] if word in i['name'])
        v = self.j['bufferViews'][i['bufferView']]
        return Image.open(io.BytesIO(self.b[v['byteOffset']:v['byteOffset'] + v['byteLength']])).convert('RGB')


def join(parts):
    V, N, U, T, o = [], [], [], [], 0
    for v, n, u, t in parts:
        V.append(v), N.append(n), U.append(u), T.append(t + o)
        o += len(v)
    return np.concatenate(V), np.concatenate(N), np.concatenate(U), np.concatenate(T)


def move(p, R=np.eye(3), t=(0, 0, 0)):
    return p[0] @ np.asarray(R).T + t, p[1] @ np.asarray(R).T, p[2], p[3]


def turn(axis, deg):
    a = np.radians(deg)
    c, s = np.cos(a), np.sin(a)
    return {'x': np.array([[1, 0, 0], [0, c, -s], [0, s, c]]), 'y': np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]), 'z': np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])}[axis]


def basis_to(frm_x, frm_y):
    """rotation that takes direction frm_x to +Z and frm_y (made square to it) to +Y"""
    z = np.asarray(frm_x, float) / np.linalg.norm(frm_x)
    y = np.asarray(frm_y, float) - np.dot(frm_y, z) * z
    y /= np.linalg.norm(y)
    return np.stack([np.cross(y, z), y, z])


cart, kit = Src(os.path.join(SRC, 'cart_phone.glb')), Src(os.path.join(SRC, 'kit_phone.glb'))
for s, n, px in ((cart, 'cart', 2048), (kit, 'kit', 1024)):        # the counter is what you look at all the time, close up
    im = s.picture('color')
    im.resize((px, px), Image.LANCZOS).save(os.path.join(OUT, n + '.png'), optimize=True)

# ---- the cart: everything that never moves becomes one piece
g = Glb()
parts = []
for nd in cart.j['nodes']:
    if 'mesh' in nd:
        p, R, t = cart.part(nd['name'].split('.')[0])
        parts.append(move(p, R, t))
g.j['materials'] = [dict(name='Cart'), dict(name='Kit'), dict(name='Glow')]
g.add('Cart', *join(parts), 0)
lamp, glow = [], []
for i in range(1, 5):
    for m, l in ((0, lamp), (1, glow)):
        p, R, t = kit.part(f'Lantern_{i}', m)
        l.append(move(p, R, t))
g.add('Lanterns', *join(lamp), 1)
g.add('Lantern_Glow', *join(glow), 2)
g.save(os.path.join(OUT, 'cart.glb'))
print('cart', sum(len(p[3]) for p in parts), 'triangles')

# ---- the things you pick up
g = Glb()
g.j['materials'] = [dict(name='Kit')]
info = {}


def keep(name, p):
    v = p[0]
    g.add(name, *p, 0)
    info[name] = dict(lo=v.min(0).round(4).tolist(), hi=v.max(0).round(4).tolist(), tris=len(p[3]))


def sharpen(p, wide=.010):
    """the model's blade is a flat bar, as thick at its edge as at its back. This grinds it: a bright strip that runs out to nothing"""
    v, n, u, f = p
    flat = (np.abs(v[:, 0]) < .0035) & (v[:, 2] < -.0610) & ((np.abs(v[:, 1]) > .012) | (v[:, 2] < -.20))
    old = flat[f].all(1)
    side = {}
    for s in (-1, 1):                                                 # how the picture lies on each side, and the light strip along the old back
        on = np.unique(f[old & (n[f][:, :, 0].mean(1) * s > .9) & (np.ptp(u[f][:, :, 0], axis=1) > .001)])
        side[s] = np.linalg.lstsq(np.c_[v[on][:, 1:], np.ones(len(on))], u[on], rcond=None)[0]
    back = np.unique(f[old & (n[f][:, :, 1].mean(1) > .9)])
    light = np.linalg.lstsq(np.c_[v[back][:, 2], np.ones(len(back))], u[back], rcond=None)[0]
    half = np.abs(v[flat][:, 0]).max()
    low = np.array([(-.0405, -.0628), (-.0408, -.140), (-.0402, -.200), (-.0345, -.236), (-.0215, -.2625), (.0010, -.2850), (.0210, -.2968)])    # the edge, from the heel to the tip
    top = np.array([(.0275, -.0614), (.0315, -.160), (.0342, -.2262), (.0290, -.262)])
    way = np.gradient(low, axis=0)
    way /= np.linalg.norm(way, axis=1)[:, None]
    into = low + np.stack([-way[:, 1], way[:, 0]], 1) * wide          # where the grinding begins
    into[0] = low[0] + (wide, 0)
    into[-1] = low[-1]
    V, N, U, F = [v], [n], [u], [f[~old]]
    count = [len(v)]

    def face(pts, uv, towards):
        pts = np.array(pts, float)
        nn = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        if np.linalg.norm(nn) < 1e-9:
            return
        nn /= np.linalg.norm(nn)
        k = [0, 1, 2]
        if np.dot(nn, towards) < 0:
            nn, k = -nn, [0, 2, 1]
        V.append(pts), N.append(np.tile(nn, (3, 1))), U.append(np.array(uv)), F.append(np.array([k]) + count[0])
        count[0] += 3

    def shine(z):
        return np.array([z, 1.]) @ light

    for s in (-1, 1):
        ring = list(into) + list(top[::-1])
        mid = np.array([-.002, -.150])
        for a, b in zip(ring, ring[1:] + ring[:1]):
            face([(s * half, *mid), (s * half, *a), (s * half, *b)], [np.array([*q, 1.]) @ side[s] for q in (mid, a, b)], (s, 0, 0))
        for i in range(len(low) - 1):
            a, b, c, d = low[i], low[i + 1], into[i + 1], into[i]
            face([(0, *a), (0, *b), (s * half, *c)], [shine(q[1]) for q in (a, b, c)], (s, -.2, 0))
            face([(0, *a), (s * half, *c), (s * half, *d)], [shine(q[1]) for q in (a, c, d)], (s, -.2, 0))
    rim = [(q, half) for q in top] + [(low[-1], half)]
    for (a, _), (b, _) in zip(rim, rim[1:]):                          # its back
        face([(-half, *a), (half, *a), (half, *b)], [shine(q[1]) for q in (a, a, b)], (0, 1, -.1))
        face([(-half, *a), (half, *b), (-half, *b)], [shine(q[1]) for q in (a, b, b)], (0, 1, -.1))
    a, b, c = top[0], into[0], low[0]                                 # and its heel
    for q in ([(-half, *a), (half, *a), (half, *b)], [(-half, *a), (half, *b), (-half, *b)], [(-half, *b), (half, *b), (0, *c)]):
        face(q, [shine(z[2]) for z in q], (0, 0, 1))
    V, N, U, F = map(np.concatenate, (V, N, U, F))
    used, back = np.unique(F, return_inverse=True)
    return V[used], N[used], U[used], back.reshape(-1, 3)


for n in ('Soup_Bowl_1', 'Copper_Pot', 'Copper_Pot_Lid', 'Clay_Jug', 'Mortar', 'Bread_Basket', 'Bread_Loaf_1', 'Bread_Loaf_2', 'Bread_Loaf_3'):
    p = kit.part(n)[0]
    if n.startswith('Bread_Loaf'):
        p = move(p, t=(0, -p[0][:, 1].min(), 0))
    if n == 'Clay_Jug':                                               # the model's jug is full of painted water: in the game real liquid is in it
        at, r = p[0][:, 1], np.hypot(p[0][:, 0], p[0][:, 2])
        painted = (at > .2505) & (at < .2525) & (r < .043)
        gone = painted[p[3]].all(1)
        assert 0 < gone.sum() < 40 or not painted.any()
        p = (p[0].copy(), *p[1:3], p[3][~gone])
        deep = (at > .1795) & (at < .1815) & (r < .052) & (r > .045)  # and its inside ends right under the neck: make room for what is in it
        p[0][deep] *= (1.5, .55, 1.5)
        p[0][(at > .165) & (at < .175) & (r < .002)] = (0, .02, 0)
    keep(n.replace('Soup_Bowl_1', 'Soup_Bowl'), p)
p = kit.part('Cutting_Board')[0]                                      # handle towards the cook
keep('Cutting_Board', move(p, turn('y', 90)))
p = kit.part('Skillet')[0]                                            # hangs by its handle; lay it down, open side up
p = move(p, t=(0.006, .517, 0))
opening = 1 if p[0][np.abs(p[0][:, 1]) < .13][:, 0].max() > .03 else -1
p = move(p, basis_to((0, 1, 0), (opening, 0, 0)))
keep('Skillet', move(p, t=(0, -p[0][:, 1].min(), 0)))
p = kit.part('Ladle')[0]
h = p[0][p[0][:, 1] > .3].mean(0)
keep('Ladle', move(p, turn('y', -np.degrees(np.arctan2(h[0], h[2])))))
p = kit.part('Pestle')[0]
lo, hi = p[0][p[0][:, 1] < .02].mean(0), p[0][p[0][:, 1] > .13].mean(0)
b = basis_to(hi - lo, (0, 1, 0))
q = move(p, b)
keep('Pestle', move(q, t=(-np.median(q[0][:, 0]), -np.median(q[0][:, 1]), -q[0][:, 2].min())))
p = kit.part('Kitchen_Knife')[0]                                      # flat on the board, some way round: find the handle line
v = p[0]
hd = v[v[:, 0] < -.12]
c = hd.mean(0)
u = np.linalg.svd(hd - c)[2][0]
u = u if np.dot(u, hd[hd[:, 0] < -.2].mean(0) - c) > 0 else -u        # from the blade towards the end of the handle
side = np.cross((0, 1, 0), u)
blade = v[v[:, 0] > -.03]
edge = side if np.dot(blade.mean(0) - c, side) > 0 else -side         # sharp is the side that curves up to the tip and stands out below the handle
q = move(p, basis_to(u, -edge), )
q = move(q, t=-np.array([np.median(q[0][:, 0]), (basis_to(u, -edge) @ c)[1], (basis_to(u, -edge) @ c)[2]]))
keep('Kitchen_Knife', sharpen(q))
g.save(os.path.join(OUT, 'kit.glb'))
for k, v in info.items():
    print(k, v)

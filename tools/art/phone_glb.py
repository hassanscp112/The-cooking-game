"""Reads the pieces out of a phone model file of art/cart (used by prepare_thin_cart.py)."""
import io
import json
import struct

import numpy as np
from PIL import Image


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

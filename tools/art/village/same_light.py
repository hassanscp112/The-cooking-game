"""The plainer shapes of the village get the light of the fine ones.  python same_light.py game/assets/village/village.glb
A plainer shape keeps some corners of the fine one, and each corner its own shade: one dark corner under the eaves then darkens a whole wall, and when somebody comes closer and the
fine shape takes over, the wall jumps from dark to bright. Here each corner of a plainer shape is given the shade with which its faces, all over, come closest to the fine ones.
The same for the way straw and hay face: they are soft over their bends, and with few corners a roof bends elsewhere.
Shapes stay as they are; only COLOR_0 and NORMAL are written, in place. Runs at the end of build.py"""
import json
import struct
import sys
from multiprocessing import Pool

import numpy as np
from scipy.sparse import coo_matrix, diags
from scipy.sparse.linalg import splu
from scipy.spatial import cKDTree

SOFT = (0, 25)                                                 # straw and hay, see village.gdshader: only these show the corners' own direction
KINDS = ('House', 'Street', 'Bridge', 'Oven', 'Hay', 'Way', 'Things')
CLOSE = .07                                                    # metres between two places that are compared
HOLD = .02                                                     # how much a corner clings to the shade it had, for those nothing is known about


def open_glb(path):
    b = bytearray(open(path, 'rb').read())
    n = struct.unpack('<I', b[12:16])[0]
    return b, json.loads(b[20:20 + n]), 20 + n + 8


def read(b, j, at, k):
    a = j['accessors'][k]
    v = j['bufferViews'][a['bufferView']]
    wide = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)[a['type']]
    kind = {5126: '<f4', 5121: 'u1', 5123: '<u2', 5125: '<u4'}[a['componentType']]
    o = at + v.get('byteOffset', 0) + a.get('byteOffset', 0)
    step = v.get('byteStride', 0) or wide * np.dtype(kind).itemsize
    return np.ndarray((a['count'], wide), kind, buffer=b, offset=o, strides=(step, np.dtype(kind).itemsize))


def spots(v, t, close, rng):
    """places all over the faces: (triangle, its three shares, how much skin each stands for)"""
    p = v[t]
    skin = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
    many = np.clip(np.ceil(skin / close ** 2), 3, 4000).astype(int)
    i = np.repeat(np.arange(len(t)), many)
    r = rng.random((len(i), 2))
    r = np.where(r.sum(1, keepdims=True) > 1, 1 - r, r)
    return i, np.column_stack([1 - r.sum(1), r]), (skin / many)[i]


def face(v, t):
    n = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def fit(fine, plain, seed):
    """the shades and directions for the corners of `plain`. Each: places, looks (TEXCOORD_1), colours 0 to 1, directions, triangles"""
    rng = np.random.default_rng(seed)
    v, w, c, d_, t = fine
    V, W, C, D, T = plain
    c, C = np.hstack([c, d_]), np.hstack([C, D])
    i, r, _ = spots(v, t, CLOSE * .6, rng)
    here, n, stuff = np.einsum('ij,ijk->ik', r, v[t[i]]), face(v, t)[i], w[t[i, 0]]
    shade = np.einsum('ij,ijk->ik', r, c[t[i]])
    I, R, skin = spots(V, T, CLOSE, rng)
    there, N, Stuff = np.einsum('ij,ijk->ik', R, V[T[I]]), face(V, T)[I], W[T[I, 0]]
    want, ok = np.zeros((len(I), 7)), np.zeros(len(I), bool)
    kinds, of = np.unique(np.concatenate([stuff, Stuff]), axis=0, return_inverse=True)
    of = of.reshape(-1)
    for k in range(len(kinds)):                                # only the same stuff is asked, and only what looks the same way
        a, q = np.flatnonzero(of[:len(stuff)] == k), np.flatnonzero(of[len(stuff):] == k)
        if not len(a) or not len(q):
            continue
        d, m = cKDTree(np.hstack([here[a], n[a] * .25])).query(np.hstack([there[q], N[q] * .25]), k=min(4, len(a)))
        d, m = d.reshape(len(q), -1), m.reshape(len(q), -1)
        near = 1 / (d + .02)
        want[q] = np.einsum('ij,ijk->ik', near, shade[a[m]]) / near.sum(1, keepdims=True)
        ok[q] = d[:, 0] < .40
    key = np.hstack([np.round(V * 500), W]).astype(np.int64)     # corners that were split for their photo or their face
    _, same = np.unique(np.hstack([key, np.round(D * 3).astype(np.int64)]), axis=0, return_inverse=True)
    same = same.reshape(-1)
    many = same.max() + 1
    was = np.stack([np.bincount(same, C[:, k]) / np.bincount(same) for k in range(7)], 1)
    row = np.repeat(np.flatnonzero(ok), 3)
    A = coo_matrix((R[ok].reshape(-1), (row, same[T[I[ok]]].reshape(-1))), (len(I), many)).tocsr()
    wide = np.bincount(same[T[I]].reshape(-1), np.repeat(skin, 3), many) / 3 + 1e-6
    M = (A.T @ diags(skin) @ A + diags(wide * HOLD)).tocsc()
    got = splu(M).solve(A.T @ (skin[:, None] * want) + (wide * HOLD)[:, None] * was)
    got[:, :4] = np.clip(got[:, :4], 0, 1)
    err = lambda x: np.sqrt(np.average((A @ x - want)[ok, 0] ** 2, weights=skin[ok])) if ok.any() else 0.
    e, was = (err(was), err(got)), None
    got = got[same]
    n = got[:, 4:] / np.maximum(np.linalg.norm(got[:, 4:], axis=1, keepdims=True), 1e-9)
    soft = np.isin(W[:, 0] % 32, SOFT) & (W[:, 1] % 16 == 0) & (np.einsum('ij,ij->i', n, D) > .3)
    return got[:, :4], np.where(soft[:, None], n, D), *e


def main(path):
    b, j, at = open_glb(path)
    mesh = {m['name']: m['primitives'] for m in j['meshes']}
    get = lambda p: (read(b, j, at, p['attributes']['POSITION']).astype(float), np.round(read(b, j, at, p['attributes']['TEXCOORD_1'])).astype(int),
                     read(b, j, at, p['attributes']['COLOR_0']) / 255., read(b, j, at, p['attributes']['NORMAL']).astype(float), read(b, j, at, p['indices']).reshape(-1, 3).astype(np.int64))
    todo = []
    for name in mesh:
        whole = next((name[:-len(e)] for e in ('_L1', '_L2', '_Weak') if name.endswith(e)), None)
        if whole not in mesh or name.split('_')[0] not in KINDS:
            continue
        fine, p = [get(x) for x in mesh[whole]], mesh[name]
        if len(fine) != 1 or len(p) != 1:
            print('NOT DONE, more than one skin:', name)
            continue
        todo.append((name, p, fine[0], get(p[0])))
    with Pool() as pool:
        done = pool.starmap(fit, [(f, g, 5) for _, _, f, g in todo], chunksize=1)
    for (name, p, _, _), (c, n, before, after) in zip(todo, done):
        read(b, j, at, p[0]['attributes']['COLOR_0'])[:] = np.round(c * 255).astype(np.uint8)
        read(b, j, at, p[0]['attributes']['NORMAL'])[:] = n
        print('%-24s off by %.3f, now %.3f' % (name, before, after))
    open(path, 'wb').write(b)


if __name__ == '__main__':
    main(sys.argv[1])

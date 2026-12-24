"""What the four travelers share: bones that turn, cloth sheets, one picture for a whole figure, and photo surfaces.
Shapes are written in centimetres (Y up, -Z forward) and saved in metres, the same as tools/art/sdfkit.py, which does the meshing."""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'art'))
from sdfkit import *  # noqa
import sdfkit

V3 = lambda *x: np.array(x, float)
unit = lambda a: np.asarray(a, float) / max(np.linalg.norm(a), 1e-9)
SCANS = os.path.join(HERE, 'scans')
QUICK = '--quick' in sys.argv


# ------------------------------------------------------------ photo surfaces
_scan = {}


def scan(name, p, n, size):
    """a photo surface laid on from three sides, `size` cm per repeat. None while the photo is not there yet"""
    if name not in _scan:
        f = os.path.join(SCANS, name + '.png')
        _scan[name] = np.asarray(Image.open(f).convert('RGB'), float) / 255. if os.path.exists(f) else None
    im = _scan[name]
    if im is None:
        return None
    H, W = im.shape[:2]
    a = np.abs(n) ** 4
    a = a / a.sum(-1, keepdims=True)
    out = 0
    for i, (u, v) in enumerate(((2, 1), (0, 2), (0, 1))):
        x, y = (p[..., u] / size * W).astype(int) % W, (-p[..., v] / size * H).astype(int) % H
        out = out + im[y, x] * a[..., i:i + 1]
    return out


def surface(name, p, n, size, stand_in, strength=1.):
    """stand_in: colours to use until the photo is there; with a photo they only tint it"""
    s = scan(name, p, n, size)
    if s is None:
        return stand_in
    g = s / np.maximum(_scan[name].mean((0, 1)), 1e-3)
    return stand_in * (1 + (g - 1) * strength)


def grey(name, p, n, size):
    """only how light the photo is there, 0..1 with .5 as its middle"""
    return scan(name, p, n, size) @ [.3, .59, .11]


# ------------------------------------------------------------ bones
class Bones:
    def __init__(self):
        self.names, self.parents, self.pos, self.rot = [], [], [], []

    def add(self, name, parent, pos, toward=None, up=(0, 1, 0)):
        """`toward`: where the bone points (its own -Z); `up`: its own +Y, made square"""
        if toward is None:
            R = np.eye(3)
        else:
            z = -unit(np.asarray(toward, float) - pos)
            x = unit(np.cross(up, z))
            R = np.stack([x, np.cross(z, x), z], 1)
        self.names.append(name)
        self.parents.append(self.names.index(parent) if parent else -1)
        self.pos.append(np.asarray(pos, float))
        self.rot.append(R)
        return len(self.names) - 1

    def __getitem__(self, name):
        return self.names.index(name)


def quat(R):
    w = np.sqrt(max(0, 1 + R[0, 0] + R[1, 1] + R[2, 2])) / 2
    x = np.sqrt(max(0, 1 + R[0, 0] - R[1, 1] - R[2, 2])) / 2
    y = np.sqrt(max(0, 1 - R[0, 0] + R[1, 1] - R[2, 2])) / 2
    z = np.sqrt(max(0, 1 - R[0, 0] - R[1, 1] + R[2, 2])) / 2
    q = np.array([np.copysign(x, R[2, 1] - R[1, 2]), np.copysign(y, R[0, 2] - R[2, 0]), np.copysign(z, R[1, 0] - R[0, 1]), w])
    return q / np.linalg.norm(q)


class Figure(Glb):
    def rig(self, b, mirror=False, size=.01):
        base, n = len(self.j['nodes']), len(b.names)
        X = np.diag([-1., 1, 1])
        P = [(X @ p if mirror else p) * size for p in b.pos]
        R = [(X @ r @ X if mirror else r) for r in b.rot]
        ib = np.zeros((n, 4, 4), np.float32)
        for i in range(n):
            k = b.parents[i]
            Rl, pl = (R[k].T @ R[i], R[k].T @ (P[i] - P[k])) if k >= 0 else (R[i], P[i])
            d = dict(name=b.names[i], translation=[float(x) for x in pl], rotation=[float(x) for x in quat(Rl)])
            c = [base + m for m in range(n) if b.parents[m] == i]
            if c:
                d['children'] = c
            self.j['nodes'].append(d)
            M = np.eye(4)
            M[:3, :3], M[:3, 3] = R[i].T, -R[i].T @ P[i]
            ib[i] = M.T                                  # column by column
        self.j['skins'].append(dict(joints=[base + i for i in range(n)], inverseBindMatrices=self.acc(ib.reshape(-1, 16), 'MAT4'), skeleton=base))
        for i in range(n):
            if b.parents[i] < 0:
                self.j['scenes'][0]['nodes'].append(base + i)
        return len(self.j['skins']) - 1


def four(w):
    """the four strongest bones for every point, from a full table"""
    if w.shape[1] < 4:
        w = np.pad(w, ((0, 0), (0, 4 - w.shape[1])))
    k = np.argsort(-w, 1)[:, :4]
    ww = np.take_along_axis(w, k, 1)
    ww[ww < .03] = 0
    k = np.where(ww > 0, k, 0)
    return k, ww / np.maximum(ww.sum(1, keepdims=True), 1e-9)


# ------------------------------------------------------------ cloth sheets
class Piece:
    """one modelled piece with everything the picture and the bones need"""
    def __init__(self, v, n, uv, t, attrs=None, w=None):
        self.v, self.n, self.uv, self.t, self.attrs, self.w = v, n, uv, t, attrs or {}, w

    @property
    def tris(self):
        return len(self.t)


def solid(f, lo, hi, cell, tris, size, reach=2.2, pad=3, k=1.):
    v, t = mesh(f, lo, hi, cell * (2 if QUICK else 1), tris)
    n = normals_of(f, v, .05)
    ao = occlusion(f, v, n, reach, k)
    m, t, uv = unwrap(v, t, pad, size)
    return Piece(v[m], n[m], uv, t, dict(p=v[m], n=n[m], ao=ao[m]))


def sheet(fn, nu, nv, closed=False, inside=True, thick=.4, flip=False):
    """fn(u, v) -> points (arrays in, Nx3 out), u and v from 0 to 1. Gives an outside and a dark inside"""
    u, v = np.meshgrid(np.linspace(0, 1, nu + 1), np.linspace(0, 1, nv + 1))
    P = fn(u.ravel(), v.ravel()).reshape(nv + 1, nu + 1, 3)
    if closed:
        P[:, -1] = P[:, 0]
        du = np.roll(P[:, :-1], -1, 1) - np.roll(P[:, :-1], 1, 1)
        du = np.concatenate([du, du[:, :1]], 1)
    else:
        du = np.gradient(P, axis=1)
    dv = np.gradient(P, axis=0)
    N = np.cross(du, dv)
    N /= np.maximum(np.linalg.norm(N, axis=-1, keepdims=True), 1e-9)
    if flip:
        N = -N
    i = np.arange((nu + 1) * (nv + 1)).reshape(nv + 1, nu + 1)
    a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
    # cut every four-sided cell along its shorter side
    Q = P.reshape(-1, 3)
    s = np.linalg.norm(Q[a] - Q[c], axis=1) <= np.linalg.norm(Q[b] - Q[d], axis=1)
    t = np.concatenate([np.stack([a, b, c], 1)[s], np.stack([a, c, d], 1)[s], np.stack([a, b, d], 1)[~s], np.stack([b, c, d], 1)[~s]])
    ar = np.linalg.norm(np.cross(Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]]), axis=1)
    t = t[ar > 1e-7]
    if flip:
        t = t[:, ::-1]
    uv = np.stack([u, v], -1).reshape(-1, 2)
    n = N.reshape(-1, 3)
    at = dict(p=Q, n=n, u=uv[:, 0], v=uv[:, 1], inn=np.zeros(len(Q)))
    if not inside:
        return Piece(Q, n, uv, t, at)
    q = Q - n * thick                                    # the inside lies a little further in, so the two never share a plane
    o = len(Q)
    V = np.concatenate([Q, q])
    NN = np.concatenate([n, -n])
    at = {k: np.concatenate([x, x]) for k, x in at.items()}
    at['n'], at['p'] = NN, V
    at['inn'] = np.concatenate([np.zeros(o), np.ones(o)])
    UV = np.concatenate([uv * [.5, 1], uv * [.5, 1] + [.5, 0]])
    T = [t, t[:, ::-1] + o]
    e = []                                               # close the open edges, so the cloth has a thickness
    rows = [i[0], i[-1][::-1]] + ([] if closed else [i[:, 0][::-1], i[:, -1]])
    for r in rows:
        x, y = r[:-1], r[1:]
        k = np.linalg.norm(Q[x] - Q[y], axis=1) > 1e-5
        x, y = x[k], y[k]
        q4 = np.concatenate([np.stack([x, x + o, y], 1), np.stack([y, x + o, y + o], 1)])
        e.append(q4[:, ::-1] if flip else q4)
    return Piece(V, NN, UV, np.concatenate(T + e), at)


def normals_from(v, t, weld=1e-4):
    """soft normals from the triangles, points in the same place share them"""
    f = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    key = np.unique(np.round(v / weld).astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    s = np.zeros((key.max() + 1, 3))
    for i in range(3):
        np.add.at(s, key[t[:, i]], f)
    n = s[key]
    return n / np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)


def tube(path, radii, m=6, up=(0, 1, 0), caps=True, squash=1.):
    """a pipe along points; radii one number or one per point"""
    P = np.asarray(path, float)
    r = np.broadcast_to(np.asarray(radii, float), len(P))
    T = np.gradient(P, axis=0)
    T /= np.linalg.norm(T, axis=1, keepdims=True)
    U = np.asarray(up, float)
    V, F = [], []
    for i in range(len(P)):
        U = unit(U - T[i] * (U @ T[i]))
        W = np.cross(T[i], U)
        a = np.arange(m) * 2 * np.pi / m
        V.append(P[i] + (np.cos(a)[:, None] * W * squash + np.sin(a)[:, None] * U) * r[i])
    n = len(P)
    for i in range(n - 1):
        for k in range(m):
            a, b, c, d = i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k
            F += [[a, b, c], [a, c, d]]
    V = np.concatenate(V)
    if caps:
        V = np.concatenate([V, P[:1], P[-1:]])
        for k in range(m):
            F += [[n * m, (k + 1) % m, k], [n * m + 1, (n - 1) * m + k, (n - 1) * m + (k + 1) % m]]
    return V, np.array(F)


def turned(prof, m, at=(0, 0, 0), axis=(0, 1, 0), wob=None):
    """(radius, height) points spun round an axis"""
    A = unit(axis)
    X = unit(np.cross(A, (0, 0, 1) if abs(A[2]) < .9 else (1, 0, 0)))
    Y = np.cross(A, X)
    V, F = [], []
    a = np.arange(m) * 2 * np.pi / m
    for i, (r, h) in enumerate(prof):
        k = 1 if wob is None else wob(a, i)
        V.append(np.asarray(at, float) + A * h + (np.cos(a) * r * k)[:, None] * X + (np.sin(a) * r * k)[:, None] * Y)
    for i in range(len(prof) - 1):
        for k in range(m):
            q = [i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k]
            if prof[i][0] > 1e-6:
                F.append([q[0], q[1], q[2]] if prof[i + 1][0] > 1e-6 else [q[0], q[1], q[2]])
            if prof[i + 1][0] > 1e-6:
                F.append([q[0], q[2], q[3]])
    F = np.array(F)
    if np.linalg.det(np.stack([X, A, Y])) > 0:
        F = F[:, ::-1]
    return np.concatenate(V), F


def lumps(parts, size, pad=2, extra=None):
    """joins loose little shapes [(points, triangles, number)] into one piece; `id` tells the painter which is which"""
    V, T, I, o = [], [], [], 0
    for v, t, k in parts:
        V.append(v), T.append(t + o), I.append(np.full(len(v), float(k)))
        o += len(v)
    v, t, i = np.concatenate(V), np.concatenate(T), np.concatenate(I)
    n = normals_from(v, t)
    m, t, uv = unwrap(v, t, pad, size)
    return Piece(v[m], n[m], uv, t, dict(p=v[m], n=n[m], id=i[m]))


# ------------------------------------------------------------ one picture for everything
class Paper:
    """the figure's one picture. Every piece gets its own rectangle"""
    def __init__(self, w, h):
        self.im = np.ones((h, w, 3)) * .5
        self.w, self.h = w, h

    def lay(self, piece, x, y, w, h, paint):
        s = max(w, h)
        img = bake(s, piece.uv, piece.t, piece.attrs, paint)
        if w != h:                                       # painted square, then squeezed into its place
            img = np.asarray(Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((w, h), Image.BOX), float) / 255.
        self.im[y:y + h, x:x + w] = img
        piece.uv = (piece.uv * [w, h] + [x, y]) / [self.w, self.h]

    def save(self, path):
        picture(path, self.im)


def join(pieces):
    V, N, U, T, K, W, o = [], [], [], [], [], [], 0
    for p in pieces:
        k, w = p.w
        V.append(p.v), N.append(p.n), U.append(p.uv), T.append(p.t + o), K.append(k), W.append(w)
        o += len(p.v)
    return [np.concatenate(x) for x in (V, N, U, T, K, W)]


def one_bone(piece, i):
    piece.w = (np.tile([i, 0, 0, 0], (len(piece.v), 1)), np.tile([1., 0, 0, 0], (len(piece.v), 1)))
    return piece

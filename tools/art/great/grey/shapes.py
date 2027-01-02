#!/usr/bin/env python3
"""The three grey trees: real shapes for near by, and a sheet with pictures of the very same shapes from eight sides for further away.   shapes.py OUT_DIR
  tree0..2.bin   int32 corners, int32 indices, then corners as 7 floats (place, normal, shade), then the indices. One tree is 1 high
  sheet.png      8 sides x 3 kinds, 192 x 256 dots each: 0.78 wide and from -0.02 to 1.02 high. Normal to the right and up (r, g), shade (b), there or not (a)"""
import sys
import numpy as np, numba as nb
from PIL import Image
from scipy import ndimage as ni
OUT = sys.argv[1]; rng = np.random.default_rng(5); W, H, S = 192, 256, 3

def ico(n):
    t = (1 + 5 ** .5) / 2; v = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t), (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]; v = [np.array(a) / np.linalg.norm(a) for a in v]
    f = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    for _ in range(n):
        g, k = [], {}
        def m(a, b):
            q = (min(a, b), max(a, b))
            if q not in k: w = v[a] + v[b]; v.append(w / np.linalg.norm(w)); k[q] = len(v) - 1
            return k[q]
        for a, b, c in f: d, e, h = m(a, b), m(b, c), m(c, a); g += [(a, d, h), (b, e, d), (c, h, e), (d, e, h)]
        f = g
    return np.array(v), np.array(f)
ball = ico(1)

def tree(puffs, trunk, bottom):
    V, N, C, F = [], [], [], []; n = 0; P = np.array(puffs); mid = np.array([0, P[:, 1].mean(), 0]); top = (P[:, 1] + P[:, 4]).max()
    for i, (x, y, z, r, ry) in enumerate(puffs):
        a = ball[0] * [r, ry, r]; a = a * (1 + .17 * rng.standard_normal((len(a), 1)).clip(-1.3, 1.3)) + [x, y, z]; inside = np.zeros(len(a), bool)
        for j, (X, Y, Z, R, RY) in enumerate(puffs):
            if j != i: inside |= (((a - [X, Y, Z]) / [R, RY, R]) ** 2).sum(1) < .74
        f = ball[1][~inside[ball[1]].all(1)]; n_ = ball[0] / [r, ry, r]; n_ /= np.linalg.norm(n_, axis=1)[:, None]; o = a - mid; o /= np.linalg.norm(o, axis=1)[:, None] + 1e-9; n_ = .62 * n_ + .38 * o; n_ /= np.linalg.norm(n_, axis=1)[:, None]
        deep = np.clip((a[:, 1] - bottom) / (top - bottom), 0, 1); out = np.clip(ball[0] @ [0, 1, 0] * .5 + .5, 0, 1)
        V.append(a); N.append(n_); C.append(.50 + .30 * deep + .20 * out); F.append(f + n); n += len(a)
    k = 6; rings = [(-.03, trunk * 1.5), (.035, trunk), (bottom + .22, trunk * .5)]; a = np.arange(k) / k * 2 * np.pi
    for y, r in rings: V.append(np.stack([np.cos(a) * r, np.full(k, y), np.sin(a) * r], 1)); N.append(np.stack([np.cos(a), a * 0, np.sin(a)], 1)); C.append(np.full(k, .46))
    F.append(np.array([(n + q * k + i, n + (q + 1) * k + i, n + q * k + (i + 1) % k) for q in range(2) for i in range(k)] + [(n + q * k + (i + 1) % k, n + (q + 1) * k + i, n + (q + 1) * k + (i + 1) % k) for q in range(2) for i in range(k)]))
    V, N, C, F = map(np.concatenate, (V, N, C, F)); u = np.unique(F); m = np.zeros(len(V), int); m[u] = np.arange(len(u)); V, N, C, F = V[u], N[u], C[u], m[F]
    g = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]); bad = (g * N[F].sum(1)).sum(1) > 0; F[bad] = F[bad][:, ::-1]      # Godot's front is clockwise
    return V, N, C, F

def crown(n, y, wide, high, r, ry, turn):
    """a round dome of many heads: places spread evenly over an egg, none standing out. A single head on top of a few others looks like something else entirely"""
    i = np.arange(n) + .5; up = 1 - 1.72 * i / n; a = turn + i * 2.39996; f = np.sqrt(1 - np.minimum(up * up, 1)); return [(np.cos(q) * wide * s + rng.normal(0, .008), y + high * u + rng.normal(0, .008), np.sin(q) * wide * s + rng.normal(0, .008), r * k, ry * k) for q, s, u, k in zip(a, f, up, rng.uniform(.88, 1.12, n))] + [(0, y, 0, wide * .95, high * .95)]
oak, beech, young = crown(10, .67, .125, .22, .105, .105, .3), crown(9, .64, .095, .27, .09, .11, 1.3), crown(7, .58, .105, .30, .115, .14, .7)

@nb.njit
def raster(p, n, c, F, w, h, out, zb):
    for t in range(len(F)):
        a, b, d = F[t]; x0, y0, x1, y1, x2, y2 = p[a, 0], p[a, 1], p[b, 0], p[b, 1], p[d, 0], p[d, 1]; A = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
        if abs(A) < 1e-9: continue
        for y in range(max(int(min(y0, y1, y2)), 0), min(int(max(y0, y1, y2)) + 2, h)):
            for x in range(max(int(min(x0, x1, x2)), 0), min(int(max(x0, x1, x2)) + 2, w)):
                u = x + .5; v = y + .5; k1 = ((u - x0) * (y2 - y0) - (x2 - x0) * (v - y0)) / A; k2 = ((x1 - x0) * (v - y0) - (u - x0) * (y1 - y0)) / A; k0 = 1 - k1 - k2
                if k0 < 0 or k1 < 0 or k2 < 0: continue
                z = k0 * p[a, 2] + k1 * p[b, 2] + k2 * p[d, 2]
                if z > zb[y, x]:
                    zb[y, x] = z
                    for q in range(3): out[y, x, q] = k0 * n[a, q] + k1 * n[b, q] + k2 * n[d, q]
                    out[y, x, 3] = k0 * c[a] + k1 * c[b] + k2 * c[d]
sheet = np.zeros((3 * H, 8 * W, 4), 'u1')
for k, (pf, tr, bo) in enumerate([(oak, .016, .42), (beech, .0135, .34), (young, .011, .24)]):
    V, N, C, F = tree(pf, tr, bo); print('kind', k, len(V), 'corners', len(F), 'faces, half as wide as', round(np.abs(V[:, [0, 2]]).max(), 3), 'top', V[:, 1].max().round(3)); V[:, 1] *= 1 / V[:, 1].max()
    with open(f'{OUT}/tree{k}.bin', 'wb') as o: np.array([len(V), F.size], '<i4').tofile(o); np.concatenate([V, N, C[:, None]], 1).astype('<f4').tofile(o); F.astype('<i4').tofile(o)
    for s in range(8):                                         # seen from where x = sin, z = cos of this angle
        a = s * np.pi / 4; R, B = np.array([np.cos(a), 0, -np.sin(a)]), np.array([np.sin(a), 0, np.cos(a)]); p = np.stack([(V @ R / .78 + .5) * W * S, (1.02 - V[:, 1]) / 1.04 * H * S, V @ B], 1); n = np.stack([N @ R, N[:, 1], N @ B], 1)
        out, zb = np.zeros((H * S, W * S, 4)), np.full((H * S, W * S), -9.); raster(p, n, C, F, W * S, H * S, out, zb); there = zb > -8; i = ni.distance_transform_edt(~there, return_distances=False, return_indices=True); out = out[i[0], i[1]]
        g = np.concatenate([out, there[..., None]], -1).reshape(H, S, W, S, 5).mean((1, 3)); n = g[..., :3] / np.linalg.norm(g[..., :3], axis=-1, keepdims=True)
        sheet[k * H:k * H + H, s * W:s * W + W] = np.stack([n[..., 0] * 127 + 128, n[..., 1] * 127 + 128, g[..., 3] * 255, g[..., 4] * 255], -1).round()
Image.fromarray(sheet).save(f'{OUT}/sheet.png')

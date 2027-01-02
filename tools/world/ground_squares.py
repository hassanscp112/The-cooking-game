"""Made ground on the disk, and as the squares that tools/art/lands builds lands from.

    save(folder, f, far, told)          one table with a point every metre for the whole spot and its margin, and the far land round it
    g = Made(folder)
    g.squares                           [(0, 0), (1, 0), ...] x to the east, z to the south; g.world(x, z): which square of the whole world that is
    near = g.near(x, z)                 1281 x 1281 heights, a point every half metre, with the halo of 128 points that country.py wants: plot.ground(near, tol)
    g.near(x, z, 'water')               the same for the other tables: water (its level, nan where dry), flow (m3/s), soil (m), bare, floor, beach, cliff (0 to 1), rock (code)
    far = g.far()                       1025 x 1025 heights, a point every 4 m, for Country.ground(far): the middle of the spot is its middle
Rows are z and go south, columns are x and go east."""
import json, os
import numpy as np
from scipy import ndimage

NEAR, HALF, HALO, POINTS = 512., .5, 128, 1025
SOFT = dict(z=('f4', 1), water=('f4', 1), flow=('f4', 1), soil=('u1', 100), bare=('u1', 250), floor=('u1', 250), beach=('u1', 250), cliff=('u1', 250), rock=('u1', 1))


def save(folder, f, far, told):
    os.makedirs(folder, exist_ok=True); np.savez_compressed(f'{folder}/ground.npz', **{k: (np.round(f[k], 3) if t == 'f4' else np.clip(np.round(f[k] * m), 0, 255)).astype(t) for k, (t, m) in SOFT.items()}, far=np.round(far, 2).astype('f4'))
    json.dump(told, open(f'{folder}/ground.json', 'w'), indent=1)


class Made:
    def __init__(g, folder):
        g.told = json.load(open(f'{folder}/ground.json')); g.t = np.load(f'{folder}/ground.npz'); g.n, g.dx, g.margin = g.told['n'], g.told['dx'], g.told['margin']; g.squares = [(x, z) for z in range(g.n) for x in range(g.n)]; g.memory = {}

    def table(g, name):
        if name not in g.memory: t, m = SOFT[name]; g.memory[name] = g.t[name] if t == 'f4' or m == 1 else g.t[name].astype('f4') / m
        return g.memory[name]

    def world(g, x, z): return g.told['square'][0] + x, g.told['square'][1] + z

    def near(g, x, z, name='z', halo=HALO):
        a = g.table(name); k = lambda i: (g.margin + i * NEAR + (np.arange(POINTS + 2 * halo) - halo) * HALF) / g.dx; r, c = k(z), k(x); r0, c0 = int(r[0]) - 3, int(c[0]) - 3; b = a[r0:int(r[-1]) + 5, c0:int(c[-1]) + 5]; yx = np.meshgrid(r - r0, c - c0, indexing='ij')
        if name == 'z': return ndimage.map_coordinates(b, yx, order=3, mode='nearest').astype('f4')
        if name in ('water', 'rock', 'flow'): return ndimage.map_coordinates(b, yx, order=0, mode='nearest')
        return ndimage.map_coordinates(b, yx, order=1, mode='nearest')

    def far(g): return g.t['far']


def beside(f, box, made, soft=128.):
    """new ground beside ground that is finished: where both know the land (the margins) the new one turns into the old one, so that the squares meet without a step. made: folders of finished spots"""
    X, Z = f['X'], f['Z']
    for folder in made:
        g = Made(folder); x0, z0 = g.told['box'][:2]; w = g.n * NEAR; dx = np.maximum(np.maximum(x0 - X, X - x0 - w), 0)[None]; dz = np.maximum(np.maximum(z0 - Z, Z - z0 - w), 0)[:, None]; d = np.hypot(dx, dz); u = np.clip(1 - d / soft, 0, 1); u = u * u * (3 - 2 * u); m = u > 0
        if not m.any(): continue
        i, j = np.nonzero(m); r, c = np.round((Z[i] - z0 + g.margin) / g.dx).astype(int), np.round((X[j] - x0 + g.margin) / g.dx).astype(int); ok = (r >= 0) & (c >= 0) & (r < len(g.table('z'))) & (c < len(g.table('z'))); i, j, r, c = i[ok], j[ok], r[ok], c[ok]; v = u[i, j]
        for k in ('z', 'soil', 'bare', 'floor', 'beach', 'cliff'): f[k][i, j] = f[k][i, j] * (1 - v) + g.table(k)[r, c] * v
        for k in ('water', 'flow', 'rock'): f[k][i, j] = np.where(v > .5, g.table(k)[r, c], f[k][i, j])
    return f

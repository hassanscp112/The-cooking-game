#!/usr/bin/env python3
"""Makes what the test world is drawn from: a world of tools/world (height, biome, heat, land) as few raw pictures for the graphics card.
  pictures.py WORLD_FOLDER OUT      e.g. pictures.py /mnt/project-files/world-system/worlds/earth/real ~/real/tests/globe
The world is 300 km round and 150 km from pole to pole. The pictures of the whole world have 2048 x 1024 cells (146 m); what is smaller comes from three patterns that repeat
every 7500, 1500 and 300 m (whole parts of 300 km, so they fit together at the edge of the map)."""
import json, os, sys
import numpy as np
from scipy import ndimage as ni

W, OUT = sys.argv[1:3]; os.makedirs(OUT, exist_ok=True)
UP = 1 / 8                                                    # heights, as in tools/world/world.py (GAME_UP)
load = lambda n: np.load(f'{W}/{n}.npy')
h, land, biome = load('height').astype('f4'), load('land') > 0, load('biome').astype(int)
warm = load('temp').astype('f4').max(0)                       # the warmest month
blur = lambda a, s: ni.gaussian_filter(a, s, mode=('nearest', 'wrap'))
g = np.where(land, 5.0 + np.maximum(h, 0) * UP, np.minimum(-2.5, h * UP))
slope = np.hypot(*[ni.sobel(g, k, mode='wrap') / 8 for k in (0, 1)])
rough = np.clip(blur(np.where(land, slope, slope * 0.2), 1.2) / 38, 0, 1) ** 0.8
line = g + (warm - 3.0) / (0.0062 / UP)                       # above this it is white even in the warmest month
line = blur(np.where(land, line, blur(np.where(land, line, 0), 3) / np.maximum(blur(land.astype('f4'), 3), 1e-3)), 1.0)
#            sea  rainf dryw  warmp leafy mildc north savan stepp ..
WOOD = {0: 0, 1: .95, 2: .45, 3: .6, 4: .75, 5: .85, 6: .8, 7: .12, 8: .02, 9: .25, 10: .03, 11: .0, 12: .28, 13: .0, 14: .8, 15: 0}
COL = {0: (70, 84, 60), 1: (52, 78, 34), 2: (104, 104, 52), 3: (84, 98, 48), 4: (80, 104, 44), 5: (70, 92, 46), 6: (74, 88, 52), 7: (142, 124, 66), 8: (146, 132, 78), 9: (106, 112, 56),
       10: (132, 126, 78), 11: (126, 120, 88), 12: (124, 118, 62), 13: (190, 146, 92), 14: (72, 92, 42), 15: (226, 232, 240)}
near = ni.distance_transform_edt(~land, return_distances=False, return_indices=True)
b = biome[near[0], near[1]]
wood = blur(np.vectorize(lambda k: WOOD.get(k, 0))(b).astype('f4'), .8)
pines = blur(np.isin(b, (3, 5, 6, 10, 11)).astype('f4'), .8)
COL = {k: tuple(.72 * x + .28 * (.3 * v[0] + .6 * v[1] + .1 * v[2]) for x in v) for k, v in COL.items()}      # nothing in this game is loud
col = np.stack([blur(np.vectorize(lambda k: COL.get(k, (100, 100, 70))[i])(b).astype('f4'), .9) for i in range(3)] + [pines * 255], -1)
np.stack([g, rough, line, wood], -1).astype('<f4').tofile(f'{OUT}/base.bin')
np.clip(col, 0, 255).astype('u1').tofile(f'{OUT}/colour.bin')

# the patterns: r ridges, g soft hills, -1 to 1; and how steep each is, per picture dot
N = 1024; rng = np.random.default_rng(7)
fy, fx = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N, indexing='ij'); f = np.hypot(fx, fy)
def band(lo, hi):
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * ((f >= lo) & (f < hi))).real
    return a / a.std()
def ridges(first):
    out, w, amp = 0, 1, 1
    for k in range(7):
        n = 1 - np.minimum(np.abs(band(first * 2 ** k * .7, first * 2 ** k * 1.4)) * .8, 1); n = n * n
        out = out + amp * n * w; w = np.clip(n * 1.6, 0, 1); amp *= .5
    return out
def soft(first): return sum(band(first * 2 ** k * .7, first * 2 ** k * 1.4) * .42 ** k for k in range(7))
for name, first in (('a', 3), ('b', 2), ('c', 2)):
    r, s = ridges(first), soft(first); r, s = [(x - x.mean()) / (3 * x.std()) for x in (r, s)]
    d = lambda a: [(np.roll(a, -1, k) - np.roll(a, 1, k)) / 2 for k in (1, 0)]
    np.stack([r, s], -1).astype('<f4').tofile(f'{OUT}/high_{name}.bin'); np.stack(d(r) + d(s), -1).astype('<f4').tofile(f'{OUT}/steep_{name}.bin')
print({k: round(os.path.getsize(f'{OUT}/{k}') / 1e6, 1) for k in sorted(os.listdir(OUT)) if k.endswith('.bin')}, 'MB; land from', g[land].min(), 'to', g[land].max(), 'm')

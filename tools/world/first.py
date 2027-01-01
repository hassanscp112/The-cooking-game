"""Where the first land belongs: the green forest of the endless mode, in the middle of a wide leafy forest, with gentle hills, water, and other lands around it.
    python3 first.py NAME [real|ours]      prints the best spots and what lies around them;  in a program: spots(w, 3), around(w, row, col)
Lengths are told as they will be in the game: 300 km round, a trot is 4.8 m/s."""
import sys
import numpy as np
from scipy.ndimage import gaussian_filter as G
from world import *
from steps.s8_kinds import KINDS

MD = ('nearest', 'wrap'); CELL = 300 / W                                # km in the game; true along the equator, and everywhere on a world of ours
TROT = 4.8 * 3.6
MUST = 3.3                                                              # km: half the width of the land we build first (44 km2)
WAYS = ('north', 'north-east', 'east', 'south-east', 'south', 'south-west', 'west', 'north-west')


def good(w):
    """How well every spot would do, 0 to 1"""
    b = w.get('biome'); land = w.get('land') == 1; z = np.maximum(w.get('height'), 0).astype('f4'); f = lambda a, s: G(np.asarray(a, 'f4'), s, mode=MD)
    k = w.get('kind') if w.has('kind') else np.where(b == 4, 1, 0); here = f(k == 1, MUST / CELL / 2)                                         # forest all around
    hills = np.sqrt(np.maximum(f(z * z, 3) - f(z, 3) ** 2, 0)); gentle = np.exp(-((np.log(hills + 15) - np.log(110)) / .9) ** 2)                # neither a plain nor high mountains
    kinds = np.stack([f(k == n, 9 / CELL / 2) for n in np.unique(k[land])]); many = np.minimum((kinds > .035).sum(0), 7) / 7                   # other lands within a day's ride
    sea = f(~land, 2.5 / CELL / 2); wet = np.ones(b.shape, 'f4')
    if w.has('flow'): wet = .6 + .4 * np.clip(f(w.get('flow') > 120, 4) / .06, 0, 1)
    return here ** 1.5 * (.35 + .65 * gentle) * (.5 + .5 * many) * wet * np.clip(1 - 1.6 * sea, 0, 1) * land


def spots(w, n=3, apart=12):
    g = good(w).copy(); out = []; Y, X = np.ogrid[:H, :W]
    for _ in range(n):
        i = int(g.argmax()); r, c = divmod(i, W)
        if g[r, c] <= .02: break
        out.append((r, c, float(g[r, c]))); dx = abs(X - c); dx = np.minimum(dx, W - dx); g[np.hypot(Y - r, dx) * CELL < apart] = 0
    return out


def around(w, r, c, far=40):
    """What one meets riding off in eight directions: [(direction, [(km, hours, land), ...]), ...]"""
    k = w.get('kind') if w.has('kind') else w.get('biome'); land = w.get('land'); out = []
    for i, name in enumerate(WAYS):
        a = i * np.pi / 4; d = np.arange(0, far, CELL / 2); y = np.round(r - np.cos(a) * d / CELL).astype(int); x = np.round(c + np.sin(a) * d / CELL).astype(int) % W; ok = (y >= 0) & (y < H); y, x, dd = y[ok], x[ok], d[ok]
        what = [('sea' if land[p, q] == 0 else 'lake' if land[p, q] == 2 else KINDS[int(k[p, q])][0] if int(k[p, q]) in KINDS else '?') for p, q in zip(y, x)]; way = []; i0 = 0
        for j in range(1, len(what) + 1):
            if j == len(what) or what[j] != what[i0]:
                if (j - i0) * CELL / 2 > .6 and (not way or way[-1][2] != what[i0]): way.append((round(float(dd[i0]), 1), round(float(dd[i0] / TROT), 1), what[i0]))
                i0 = j
        out.append((name, way))
    return out


if __name__ == '__main__':
    w = World(sys.argv[1], (sys.argv[2:] or ['ours'])[0])
    for r, c, g in spots(w):
        print(f'\n{g:.2f}  row {r} column {c}: {lats(H)[r]:.0f} north, {lons(W)[c]:.0f} east')
        for name, way in around(w, r, c): print(f'  {name:10s}', ' | '.join(f'{k} {a} ({h} h)' for a, h, k in way[:6]))

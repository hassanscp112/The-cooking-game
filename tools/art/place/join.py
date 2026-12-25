"""Everything of the place that never moves, joined into few big pieces: each piece is one thing to draw, and a weak phone can only draw a few
hundred. A corner says itself what it is made of (second texture place, see game/look/land.gdshader), so trunk, moss, stone and mud fit into one piece."""
import os

import numpy as np
from PIL import Image

from kit import Shape, store

TILES = ('bark', 'pale', 'stone', 'moss', 'mud', 'burned', 'log_end', 'wood', 'iron')      # one below the other in tiles.png. A pale tree is bark + 1, the game counts on it
WORN, ROAD = 1, 2                                             # worn bare by wheels and feet and so paler; and lying so flat that it throws no shade on itself


def wears(a, b, c, how=0):
    """three tiles: the first, the one the second corner colour brings, the one the third brings"""
    return [TILES.index(a) + 16 * TILES.index(b) + 256 * TILES.index(c), how]


def sheet(scans, out):
    """the tiles as the game wants them: a pile of pictures that all have the same size"""
    all_ = [Image.open(os.path.join(scans, t + '.png')).convert('RGB') for t in TILES]
    s = Image.new('RGB', (all_[0].width, all_[0].height * len(all_)))
    for i, t in enumerate(all_):
        s.paste(t, (0, i * all_[0].height))
    s.save(out, optimize=True)


class Joined:
    """one kind of thing all over the land, cut into squares of `size` metres that begin at `off`, or in one piece if size is 0"""

    def __init__(self, name, size, off):
        self.name, self.size, self.off = name, size, off
        self.v, self.u, self.c, self.w = [], [], [], []

    def add(self, s, w):
        v = np.concatenate(s.v)
        self.v.append(v), self.u.append(np.concatenate(s.u)), self.c.append(np.concatenate(s.c)), self.w.append(np.tile(np.asarray(w, float), (len(v), 1)))

    def put(self, glb, mat):
        v, u, c, w = (np.concatenate(x) for x in (self.v, self.u, self.c, self.w))
        if not self.size:
            return store(glb, self.name, mat, v, u, c, w)
        sq = np.floor((v.reshape(-1, 3, 3).mean(1)[:, [0, 2]] - self.off) / self.size).astype(int)
        for k in np.unique(sq, axis=0):
            of = np.repeat((sq == k).all(1), 3)
            store(glb, '%s_%d_%d' % (self.name, *(k + 9)), mat, v[of], u[of], c[of], w[of])

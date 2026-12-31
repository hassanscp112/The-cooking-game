"""Looks at things alone and from close by, without the game: the same tiles, the same light, seen by rays.   python -m household.look MODULE.SHOW OUT.jpg
SHOW(b) puts things into a Bag and returns a list of views: (eye, to, opening in degrees). Or from Python: look.shoot(bag, views, 'OUT.jpg')"""
import importlib
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..'), os.path.join(HERE, '..', '..', 'art'), os.path.join(HERE, '..', '..', 'art', 'place')]
import light
from hand import Bag, fine, unit
from tiles import METRES, NAMES


def shoot(b, views, out, size=(760, 760), columns=3, rays=32, longest=.12):
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    from PIL import Image
    from household import lights
    P, U, T, B, S = b.all()
    p, u, bl, t, s = fine(P, U, B, T, S, longest)
    l = light.shine(p, u, t, bl, s, getattr(b, 'lamps', []), getattr(b, 'doors', []), rays, 1)
    l = lights.glow(b, p, t, l)
    pile = np.asarray(Image.open(os.path.join(HERE, '..', '..', '..', 'game', 'shops', 'tiles.png')).convert('RGB'), float) / 255
    pile = pile.reshape(-1, 256, 256, 3) ** 2.2
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    face = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    W, H = size
    shots = []
    for eye, to, wide in views:
        eye, to = np.asarray(eye, float), np.asarray(to, float)
        f = unit(to - eye)
        r = unit(np.cross(f, [0, 1, 0]))
        q = np.cross(r, f)
        k = math.tan(math.radians(wide) / 2)
        x, y = np.meshgrid((np.arange(W) + .5) / W * 2 - 1, 1 - (np.arange(H) + .5) / H * 2)
        d = unit(f + (x[..., None] * r * k * W / H + y[..., None] * q * k)).reshape(-1, 3)
        o = np.repeat(eye[None], len(d), 0)
        col, left = np.full((len(d), 3), .03), np.arange(len(d))
        for _ in range(4):                                       # backs are not drawn: go on behind them, as the game does
            h = sc.run(o[left].astype(np.float32), d[left].astype(np.float32), output=1)
            i = h['primID'].astype(np.int64)
            ok = (i >= 0) & (i < len(p))
            left, i, a, c = left[ok], i[ok], h['u'][ok], h['v'][ok]
            front = np.sum(face[i] * d[left], 1) < 0
            j, n = i[front], left[front]
            w = np.stack([1 - a - c, a, c], 1)[front]
            mix = lambda z: np.einsum('ij,ij...->i...', w, z[j])
            uv, li, bb = mix(u) / METRES, mix(l), mix(bl)
            tx = (np.floor(uv % 1 * 256)).astype(int) % 256
            pick = lambda e: pile[t[j, e], tx[:, 1], tx[:, 0]]
            c0 = pick(0)
            bite = np.sqrt(c0 @ [.3, .59, .11]) - .38
            for e in (0, 1):
                c0 = np.where((bb[:, e] - bite * 1.6 * (bb[:, e] > .01) >= .5)[:, None], pick(e + 1), c0)
            L = li[:, :1] * [15.5, 11., 6.6] + li[:, 1:2] * [3.2, 3.4, 3.6] + li[:, 2:] * [4.2, 1.75, .62] + [.15, .135, .12]
            m = L.max(1) + .02
            v = c0 * L * (2.6 * m ** -.25 / (1 + .62 * m))[:, None]       # as in game/shops/rest.gdshaderinc
            col[n] = v / np.maximum(1, v.max(1) * 1.02)[:, None]
            t_ = h['tfar'][ok][~front]
            left = left[~front]
            o[left] = o[left] + d[left] * (t_[:, None] + 1e-4)
        shots.append((np.clip(col, 0, 1) ** (1 / 2.2) * 255).astype('uint8').reshape(H, W, 3))
    rows = [np.concatenate(shots[i:i + columns] + [np.zeros_like(shots[0])] * (columns - len(shots[i:i + columns])), 1) for i in range(0, len(shots), columns)]
    Image.fromarray(np.concatenate(rows, 0)).save(out, quality=92)
    print('%d triangles as made' % len(P))


if __name__ == '__main__':
    m, f = sys.argv[1].rsplit('.', 1)
    b = Bag(1)
    b.lamps, b.doors = [], []
    v = getattr(importlib.import_module('household.' + m), f)(b)
    shoot(b, v, sys.argv[2])

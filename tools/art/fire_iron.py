"""The iron that lies in the embers of the spit and of the shawarma tower: a rod with a small bent blade at its end and a turned wooden handle. Pushed in it
opens the embers, drawn out they sink under their ash.
   python3 tools/art/fire_iron.py game/spit
Metres, Y up. Zero is the middle of the handle, the blade lies at -Z. Two lengths: the tower has less room.
Vertex colours as in game/look/scan.gdshader: r shade, g the second tile (wood), b the third (soot), a what the camp fire sees."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb  # noqa: E402
from solids import TILE, Part, V, ends, rods, smooth  # noqa: E402

GRIP = .066                                          # half as long as the handle
SIDES = 8


def piece(p, path, rad, col, scale, around, turn=0.):
    P, U = rods(path, rad, SIDES, scale, start=V(1, 0, 0), around=around, turn=turn)
    mid = np.asarray(path, float)[:, None]
    n = P - mid
    n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-9)
    c = np.zeros(P.shape[:2] + (4,))
    for i, z in enumerate(np.asarray(path)[:, 2]):
        c[i] = col(z)
    c[..., 0] *= .70 + .30 * smooth(-.9, .5, n[..., 1])
    p.grid(P, U, c, soft=False)
    for k, j in ((0, 1), (-1, -2)):
        d = V(*path[k]) - V(*path[j])
        ends(p, P[k], d / np.linalg.norm(d), tuple(c[k, 0]))


def fire_iron(glb, mat, name, long):
    """long: from the middle of the handle to the end of the blade"""
    p = Part()
    e = -long
    path = [(0, 0, -GRIP + .012), (0, 0, e * .55), (0, 0, e + .105), (0, .002, e + .070), (0, -.006, e + .038), (0, -.022, e + .012), (0, -.036, e)]
    wide = [.0074, .0070, .0076, .010, .020, .027, .026]
    thick = [.0074, .0070, .0070, .0055, .0036, .0030, .0022]
    rad = lambda i, a: 1. / math.hypot(math.cos(a) / wide[i], math.sin(a) / thick[i])
    iron = lambda z: (1.0, 0, smooth(e + .22, e + .09, z) * 1.0, .7)
    piece(p, path, rad, iron, TILE * .5, .10)
    # a collar where the iron goes into the wood, and the wood itself: thin behind the collar, full in the palm, a knob at its end
    piece(p, [(0, 0, -GRIP - .006), (0, 0, -GRIP + .012)], .0125, lambda z: (1.35, 0, 0, .8), TILE * .5, .10)
    turned = [(-GRIP, .0118), (-GRIP + .016, .0130), (-.020, .0165), (.018, .0172), (.044, .0140), (.053, .0150), (.062, .0168), (GRIP + .002, .0120)]
    piece(p, [(0, 0, z) for z, _ in turned], lambda i, a: turned[i][1], lambda z: (1.15, 1., 0, .9), TILE * .30, .22, turn=.3)
    p.put(glb, name, mat)


if __name__ == '__main__':
    glb = Glb(2048)
    m = glb.material('Fire_Iron')
    fire_iron(glb, m, 'Iron_Long', .52)
    fire_iron(glb, m, 'Iron_Short', .36)
    p = Part()                                       # the short pipe in the clay of the tower that it slides through. Its zero is where it comes out
    ring = [(.0125, -.030), (.0125, .010), (.0185, .012), (.0200, .004), (.0190, -.030)]
    an = np.arange(10) * 2 * math.pi / 9
    P = np.array([[(r * math.cos(a), r * math.sin(a), z) for a in an] for r, z in ring])
    U = np.stack(np.broadcast_arrays(np.arange(10) / 9 * .12, P[:, :1, 2] / TILE + np.arange(5)[:, None] * .01), -1)
    C = np.array([.35, .8, 1.3, 1.1, .8])[:, None, None] * np.ones((5, 10, 4))
    C[..., 1:3], C[..., 3] = 0, .7
    p.grid(P, U, C, soft=False)
    p.put(glb, 'Iron_Pipe', m)
    glb.save(os.path.join(sys.argv[1], 'fire_iron.glb'))

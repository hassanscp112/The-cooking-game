"""What the baker works with at the oven: the long wooden peel. More tools get their own strip of the same picture.
   python3 tools/art/oven_tools.py SCANS_DIR game/oven
tools.glb, tools.png. Metres, Y up. The peel's zero is where the front hand holds it; its blade lies BLADE further at -Z."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import Scan
from sdfkit import Glb, Noise, picture
from solids import V, Part, ends, rods, smooth, unit

SCANS, OUT = sys.argv[1:3]
folder = lambda n: os.path.join(SCANS, n)
BLADE = .85
W, H = 128, 256                                      # the picture. Blade: the upper 116 rows, handle: the rest
VB, VH = 116 / H, 122 / H
N = Noise(5)


def peel():
    p = Part()
    rim = [(-.165, .10), (-.175, -.02), (-.160, -.13), (-.110, -.185), (0, -.20), (.110, -.185), (.160, -.13), (.175, -.02), (.165, .10), (.110, .165), (.035, .205), (-.035, .205), (-.110, .165)]
    top = [V(x, .0035 + .006 * smooth(-.20, .05, z), z) for x, z in rim]
    low = [V(x * .985, -.004, z * .985) for x, z in rim]
    uv = lambda q: (.5 + q[0] / .37, (q[2] + .21) / .42 * VB)
    T, U, C = [], [], []
    k = len(rim)
    mt, ml = V(0, .009, 0), V(0, -.004, 0)
    for i in range(k):
        j = (i + 1) % k
        for t, want in (([mt, top[j], top[i]], V(0, 1, 0)), ([ml, low[i], low[j]], V(0, -1, 0)), ([top[i], top[j], low[j]], None), ([top[i], low[j], low[i]], None)):
            t = np.array(t)
            w = want if want is not None else V(t[:, 0].mean(), 0, t[:, 2].mean())
            if np.cross(t[1] - t[0], t[2] - t[0]) @ w < 0:
                t = t[::-1]
            T.append(t - V(0, 0, BLADE)), U.append([uv(q) if want is not None else (.06 + .02 * (q[1] > 0), .60 + .05 * (q[0] > 0)) for q in t]), C.append([[1, 0, 0, 1]] * 3)
    p.flat(T, U, C)
    line = [V(0, .004, .185), V(0, .006, .26), V(0, .010, .60), V(0, .018, 1.00), V(0, .022, 1.24)]
    P, _ = rods(line, lambda i, a: [.017, .0145, .014, .0145, .0165][i], 8, 1., start=V(0, 1, 0))
    n, m = P.shape[:2]
    along = np.array([(q[2] - .185) / 1.055 for q in line])
    uvs = np.stack(np.broadcast_arrays((np.arange(m) / (m - 1) * .96 + .02)[None], (VH + .01 + along * (.985 - VH))[:, None]), -1)
    p.grid(P - V(0, 0, BLADE), uvs, np.ones((n, m, 4)))
    ends(p, P[-1] - V(0, 0, BLADE), unit(line[-1] - line[-2]), (1, 1, 1, 1))
    return p


def paint():
    wood = Scan(folder('wood_oiled-worn-table'), 1., 1., (1, 1, 1), 512)
    y, x = (np.mgrid[:H, :W] + .5) / [[[H]], [[W]]]
    c = wood.at(y * .55 + .1, x * .22 + .3)                             # its grain runs along the peel
    g = c @ [.3, .59, .11]
    g = np.clip((g - g.mean()) / g.std() * .16 + .5, 0, 1)[..., None]
    blade = (y < (VB + VH) / 2)[..., None]
    pale = V(.25, .140, .065) + (V(.56, .37, .20) - V(.25, .140, .065)) * g
    used = V(.22, .115, .050) + (V(.56, .34, .165) - V(.22, .115, .050)) * g
    img = np.where(blade, pale, used)
    P = np.stack([x, y * 2, 0 * x], -1) * 30
    burn = np.clip((.085 - y / VB * .5 + (N.fbm(P, .55, 3) - .5) * .16) / .07, 0, 1)[..., None] * blade        # the nose is black from the fire
    img = img * (1 - .86 * burn)
    dust = np.clip((N.fbm(P + 50, .35, 4) - .47) * 5, 0, 1)[..., None] * blade * np.clip((y / VB - .16) * 4, 0, 1)[..., None]
    img = img * (1 - .30 * dust) + V(.80, .74, .62) * .30 * dust                              # flour in the grain
    worn = np.exp(-(((y - VH) / (1 - VH) - .62) / .14) ** 2)[..., None] * ~blade            # dark and shiny where hands hold it
    img = img * (1 - .30 * worn)
    picture(os.path.join(OUT, 'tools.png'), np.clip(img, 0, 1))


if __name__ == '__main__':
    glb = Glb()
    n = peel().put(glb, 'Peel', glb.material('tools'))
    glb.save(os.path.join(OUT, 'tools.glb'))
    paint()
    print('triangles', n)

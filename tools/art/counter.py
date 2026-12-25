"""The wooden tray on the cart's table for whatever is strewn or put on food by hand: salt, sumac, clarified butter, and a groove for the tasting
spoon. Painted on the kit's picture (game/assets/cart/kit.png) -> game/counter/counter.glb
   python tools/art/counter.py
Zero is the middle of its foot on the table, -Z is the cook's side. Its floor is as high as TRAY_FLOOR in game/core/places.gd."""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sdfkit import Glb  # noqa: E402
from cutting_tools import DARK, WOOD, Shape, block, spread  # noqa: E402

X, Z, FLOOR, RIM = .186, .107, .010, .020
WELLS = [(-.105, .035, .069), (.013, .035, .055), (.120, .035, .050)]             # x, z, radius: the places of COUNTER.salt, sumac and butter, seen from the tray


def tray():
    s = Shape()

    def along(cut, wide=.11, box=WOOD):
        def f(ax, p):
            if ax == 0:
                return spread(box, .03, .2 + p[1] * 12)
            return spread(box, (p[0] + X) / (2 * X), cut + (p[2] + Z) / wide * .45 + (p[1] * 6 if ax == 2 else 0))
        return f

    def across(cut):
        def f(ax, p):
            return spread(DARK, cut + (p[0] % .02) * 9 + p[1] * 4, (p[2] + Z) / (2 * Z))
        return f
    # two planks, a dark joint between them, not quite of one height
    for (z0, z1), top, cut in (((-Z + .010, -.0415), FLOOR, .05), ((-.0395, Z - .010), FLOOR - .0006, .45)):
        block(s, (-X + .008, 0, z0), (X - .008, top, z1), along(cut), skip=((1, 0),))
    # the rim: long laths at the cook's side and behind, short ones let in between them, a little lower
    block(s, (-X, 0, -Z), (X, RIM, -Z + .011), along(.62), skip=((1, 0),))
    block(s, (-X, 0, Z - .011), (X, RIM + .0015, Z), along(.30), skip=((1, 0),))
    for sg, cut in ((-1, .1), (1, .5)):
        a, b = sorted((sg * X, sg * (X - .010)))
        block(s, (a, 0, -Z + .011), (b, RIM - .0025, Z - .011), across(cut), skip=((1, 0),))
    # a low lath keeps the spoon in its groove
    block(s, (-X + .010, FLOOR - .001, -.0440), (X - .010, FLOOR + .0045, -.0370), along(.75), skip=((1, 0), (0, 0), (0, 1)))
    # rings, worn dark and a hair higher than the wood, where the three cups stand
    for k, (x, z, r) in enumerate(WELLS):
        n = 18
        a = np.arange(n + 1) * math.tau / n
        line = [(r + .0045, FLOOR - .0006), (r + .0030, FLOOR + .0022), (r + .0004, FLOOR + .0022), (r - .0010, FLOOR - .0006)]
        for (r0, h0), (r1, h1) in zip(line, line[1:]):
            for i in range(n):
                p = [(x + math.cos(a[i]) * r0, h0, z + math.sin(a[i]) * r0), (x + math.cos(a[i + 1]) * r0, h0, z + math.sin(a[i + 1]) * r0),
                     (x + math.cos(a[i + 1]) * r1, h1, z + math.sin(a[i + 1]) * r1), (x + math.cos(a[i]) * r1, h1, z + math.sin(a[i]) * r1)]
                uv = [spread(DARK, .2 + .6 * abs(math.sin(a[i + j])), .1 + .25 * k + .3 * abs(math.cos(a[i + j]))) for j in (0, 1, 1, 0)]
                m = np.array((math.cos((a[i] + a[i + 1]) / 2) * (h0 - h1 + 1e-9), r0 - r1, math.sin((a[i] + a[i + 1]) / 2) * (h0 - h1 + 1e-9)))
                s.face(p, uv, m)
    return s


if __name__ == '__main__':
    g = Glb()
    g.j['materials'] = [dict(name='Kit')]
    tray().save(g, 'Tray')
    g.save(os.path.join(HERE, '../../game/counter/counter.glb'))

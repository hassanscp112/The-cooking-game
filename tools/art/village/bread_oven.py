"""The bread oven on the green as the rest of the village needs to know it. What one sees of it is made by bread_oven/make.py and hung in by game/village/bread_oven/bread_oven.gd.
Here are only its core, buried inside its clay, straw and wood so that it throws shade on the ground (nobody ever sees it), what feet run into, its smoke and its light."""
import json
import os

import numpy as np

from shapes import ONE, Pile

up3 = lambda x, y, z: np.array([x, y, z], float)
STANDS = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'bread_oven', 'stands.json')


def oven():
    p, a = Pile(), json.load(open(STANDS))
    v = np.array(a['core'], float).reshape(-1, 3, 3)
    p['stone'].tris(v, v[..., [0, 2]], np.tile(ONE, (len(v), 3, 1)))
    p.stops = [[up3(x, 0, z), r, h] for x, z, r, h in a['stops']]
    p.smoke = [[up3(*a['smoke']), 1.]]
    p.lamps = [(up3(*a['lamp']), 2.4)]
    return p

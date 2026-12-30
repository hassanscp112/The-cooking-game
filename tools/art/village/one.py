"""One building alone, quickly, to look at while one works on it: python one.py OUT.glb NAME [NAME ...]     (a house: house_NAME.py, or bridge, oven)
It stands on flat ground in its own frame. tests/house_look.tscn takes the pictures. What it looks like in the village only build.py knows."""
import json
import os
import sys
import types

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place')]
from kit import Noise, curve, step, unit  # noqa: E402

if not {'bridge', 'oven'} & set(sys.argv[2:]):                  # those two ask for the brook and the road
    at = types.ModuleType('plan')                                  # the real one works out the whole land first, that takes a minute
    at.HERE, at.L = HERE, json.load(open(os.path.join(HERE, 'layout.json')))
    at.HOUSES = {h['name']: {**h, **json.load(open(os.path.join(HERE, 'house_%s.json' % h['name'])))} for h in at.L['houses']}
    at.N1, at.N2, at.N3 = Noise(4), Noise(21), Noise(35)
    at.curve, at.step, at.unit = curve, step, unit
    at.lift = lambda q, k: np.stack([np.atleast_2d(q)[:, 0], np.full(len(np.atleast_2d(q)), float(k)), np.atleast_2d(q)[:, 1]], 1)
    at.height = lambda q, feet=True: np.zeros(len(np.atleast_2d(q)))
    sys.modules['plan'] = at
import plan as at  # noqa: E402
import houses  # noqa: E402
import sky  # noqa: E402
from kit import Glb, store  # noqa: E402
from shapes import wears  # noqa: E402

WEAR = dict(earth=('moss',), plaster=('field', 'moss'), straw=('straw', 'moss'), field=('field', 'moss'), stone=('stone', 'moss'), cobble=('cobble', 'moss'), wood=('wood', 'moss'), beam=('beam', 'moss'), pale=('pale', 'moss'), bark=('bark', 'moss'))


def worn(pile, rays=16):
    solid = [np.concatenate(s.v) for k, s in pile.of.items() if s.v and k[0] not in '@~']
    floor = np.array([[-30, -.02, -30], [-30, -.02, 30], [30, -.02, 30], [-30, -.02, -30], [30, -.02, 30], [30, -.02, -30]], float)
    over = sky.Sky(np.concatenate(solid + [floor]))
    out = []
    for stuff, s in pile.of.items():
        if not s.v or stuff[0] in '@~':
            continue
        v, u, c = (np.concatenate(x) for x in (s.v, s.u, s.c))
        n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
        n = np.repeat(n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9), 3, 0)
        c = sky.weather(stuff, v, n, c.copy())
        c[:, 0] *= .30 + .70 * np.minimum(over.seen(v, rays=rays) * 1.12, 1)
        c[:, 3] = 0
        key = np.concatenate([np.round(v * 2000), np.round(u * 1000)], 1).astype(np.int64)      # as build.py: corners of one skin have one colour
        _, back = np.unique(key, axis=0, return_inverse=True)
        back = back.reshape(-1)
        c = np.stack([np.bincount(back, c[:, k]) / np.bincount(back) for k in range(4)], 1)[back]
        out.append((v, u, c, np.tile(np.array(wears(stuff, *WEAR.get(stuff.partition(':')[0], ())), float), (len(v), 1))))
    return (np.concatenate(x) for x in zip(*out))


if __name__ == '__main__':
    g = Glb()
    g.b = bytearray()
    mat = g.material('Land')
    for n in sys.argv[2:]:
        if n in ('bridge', 'oven'):
            import bread_oven
            import bridge
            pile = bread_oven.oven() if n == 'oven' else bridge.bridge()[0]
        else:
            pile = houses.outside(n)
        print(n, {k: s.count() for k, s in pile.of.items() if s.v})
        store(g, 'House_' + n, mat, *worn(pile))
        green = [(np.concatenate(s.v), np.concatenate(s.u), np.concatenate(s.c)) for k, s in pile.of.items() if k[0] == '@' and s.v]
        if green:
            store(g, 'Plants_' + n, mat, *(np.concatenate(x) for x in zip(*green)))
    g.save(sys.argv[1])

"""What every inside of the village's houses is made with. Each house has a file of its own: room_NAME.py, with its measures (HOUSES['NAME'] = ...) and build() -> Room.
From the inner wall face inwards. Metres in the house's own frame: zero on the floor in the middle, +z out of the front door, +x to the right for somebody who looks at the front
from the street. The openings must be the same numbers as in tools/art/village/house_NAME.json."""
import json
import math
import os

import numpy as np

import camp
import foods
import stock
from household import meat

from hand import SOFT, TAU, UP, Bag, Noise, place, step, unit, v3
from light import Door, Lamp
from parts import braid, bundle, lantern, leaf, seesaw, stones, string_of, tag, wall

HOUSES = {}


class Room(Bag):
    def __init__(self, name, seed):
        super().__init__(seed)
        self.heaps, self.water = [], None
        self.name, self.h = name, HOUSES[name]
        self.w, self.d = self.h['inside'][0] / 2, self.h['inside'][1] / 2
        self.lamps, self.doors, self.piles, self.show, self.tops = [], [], [], [], {}
        k = self.h['keeper']
        self.mark('keeper', (k[0], 0, k[1]), k[2])
        a, c, lo, hi = self.h['door']
        self.mark('door', ((a + c) / 2, 0, self.d), 0)
        for q in (self.h['door'], self.h['hatch']):
            self.doors.append(Door(((q[0] + q[1]) / 2, (q[2] + q[3]) / 2, self.d + .02), ((q[1] - q[0]) / 2, 0, 0), (0, (q[3] - q[2]) / 2, 0), (0, 0, -1), 2.6))

    def holes(self):
        """the front wall as one sees it from inside: its left is +x"""
        return [(self.w - q[1], self.w - q[0], q[2], q[3]) for q in (self.h['door'], self.h['hatch'])]

    def pile(self, kind, at, half, many, turn=0., round_=False, layers=None, ware=True, up=.10, lies=None, out=None, rows=None):
        """so many of a food let go over a box of `half` (x, z) round `at`: they fall and come to lie, see piles.py. ware: the topmost one can be taken; 'potato_2' if there is another heap of it. out: what comes to lie farther than this beyond the box is taken away (.11). rows: (side by side, one behind the other): laid out in rows as a butcher does, what is too many lies on top in the gaps; then `half` is how far the rows go"""
        self.piles.append(dict(kind=kind, at=[float(v) for v in at], half=[float(v) for v in half], many=many, turn=float(turn), round=round_, ware=ware, up=up, lies=lies, **({} if out is None else dict(out=out)), **({} if rows is None else dict(rows=list(rows)))))

    def model(self, file, mesh, at, turn=0., tilt=0., roll=0., size=1., paint=None):
        """something the game has already, hung or laid here only to be looked at"""
        m = place(at, turn, tilt, roll, size)
        self.show.append(dict(file=file, mesh=mesh, paint=paint, m=[round(float(v), 4) for v in m[:3].T.reshape(-1)]))

    def walls(self, tile, gable='x', bulge=.02, front=True):
        """gable: the ridge runs along this axis, so the two other walls are pointed"""
        w, d, h, r = self.w, self.d, self.h['high'], self.h['ridge']
        up = lambda half: (lambda s: h + (r - h) * (1 - abs(s - half) / half))
        side = up(d) if gable == 'x' else None
        end = up(w) if gable == 'z' else None
        wall(self, (-w, 0, -d), (1, 0, 0), 2 * w, h, tile, bulge=bulge, top=end, seed=1)
        wall(self, (w, 0, -d), (0, 0, 1), 2 * d, h, tile, bulge=bulge, top=side, seed=2)
        wall(self, (-w, 0, d), (0, 0, -1), 2 * d, h, tile, bulge=bulge, top=side, seed=3)
        if front:
            wall(self, (w, 0, d), (-1, 0, 0), 2 * w, h, tile, self.holes(), bulge=bulge, top=end, seed=4)


def feet(p, f, tile, low=.22, much=.8):
    """how dirty a wall is near the floor"""
    return much * step(low, .02, p[:, 1] + .10 * SOFT(p, .5) + .05 * SOFT(p, .14)) * (np.abs(f[:, 1]) < .5)


def finished(make, name):
    def f(with_heaps=True):
        return laid(make(), name, with_heaps)
    return f


def laid(b, name, with_heaps=True):
    """puts everything on its shelves that has fallen into heaps (piles.py NAME)"""
    file = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'heaps_%s.json' % name)
    if with_heaps and os.path.exists(file):
        from scipy.spatial.transform import Rotation
        for h in json.load(open(file)):
            if getattr(b, 'stocked', False):               # every piece of it can be bought: stock.py
                for q in h['at']:
                    m = np.eye(4)
                    m[:3, :3], m[:3, 3] = Rotation.from_quat(q[3:]).as_matrix(), q[:3]
                    stock.sell(b, h['ware'] if isinstance(h['ware'], str) else h['kind'], h['kind'], m, getattr(b, 'near', False))
                continue
            A = np.array([q[:3] for q in h['at']])
            for i, q in enumerate(h['at']):
                m = np.eye(4)
                m[:3, :3], m[:3, 3] = Rotation.from_quat(q[3:]).as_matrix(), q[:3]
                last = i == len(h['at']) - 1 and h['ware']
                if last:                                   # the topmost one is a real one, the game puts it there
                    name_ = h['ware'] if isinstance(h['ware'], str) else h['kind']      # 'potato_2': a second place for the same food
                    b.tops[name_] = [round(float(x), 4) for x in m[:3].T.reshape(-1)]
                    b.mark('ware_' + name_, q[:3])
                else:
                    near = getattr(b, 'near', False)
                    d = A - A[i]
                    if near and len(A) > 6 and ((np.hypot(d[:, 0], d[:, 2]) < np.maximum(d[:, 1], 0) * 1.1 + .012) & (d[:, 1] > .025)).any():      # others lie on it, so little of it shows
                        near = .4
                    foods.into(b, h['kind'], m, near)
    if getattr(b, 'stocked', False) and getattr(b, 'goods', None):
        for name_, q in stock.places(b).items():           # until the market counts what is left, the last one is a real thing that it puts there
            m = b.goods.from_[q[-1]][3]
            b.tops[name_] = [round(float(x), 4) for x in m[:3].T.reshape(-1)]
            b.mark('ware_' + name_, m[:3, 3], math.degrees(math.atan2(m[0, 2], m[2, 2])))
    return b

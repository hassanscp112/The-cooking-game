"""Does light come through a straw roof? python slits.py [NAME ...]: looks at each roof 400,000 times from all sides and says how often one sees into or through it."""
import sys

import numpy as np

names = sys.argv[1:]
sys.argv = ['slits', 'none']
import one  # noqa: E402
import houses  # noqa: E402
import shapes  # noqa: E402
from embreex import rtcore_scene as rtcs  # noqa: E402
from embreex.mesh_construction import TriangleMesh  # noqa: E402


def look(hood_pile, many=400000):
    t = np.concatenate([np.concatenate(hood_pile.of[k].v) for k in ('straw', 'ends') if hood_pile.of[k].v]).reshape(-1, 3, 3)
    rim = np.arange(len(t)) >= sum(len(x) for x in hood_pile.of['straw'].v) // 3      # the cut faces stand over the skins a little, on purpose
    area = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1)
    s = rtcs.EmbreeScene()
    TriangleMesh(s, t.astype(np.float32))
    g = np.random.default_rng(1)
    i = g.choice(len(t), many, p=area / area.sum())
    w = g.dirichlet((1, 1, 1), many)
    aim = (t[i] * w[:, :, None]).sum(1)
    d = g.normal(size=(many, 3))
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    o, todo, first, gone = aim - d * 30, np.arange(many), np.full(many, np.nan), np.zeros(many, bool)
    for _ in range(6):                                          # on through what the game doesn't draw, because it shows its back, to what one really sees there
        r = s.run(o[todo].astype(np.float32), d[todo].astype(np.float32), query='INTERSECT', output=1)
        hit, far = r['primID'], r['tfar']
        on = hit >= 0
        gone[todo[~on & ~np.isnan(first[todo])]] = True
        todo, hit, far = todo[on], hit[on], far[on]
        at_ = o[todo] + d[todo] * far[:, None]
        way = ((at_ - aim[todo]) * d[todo]).sum(1)
        back = (n[hit] * d[todo]).sum(1) > 0
        new = back & np.isnan(first[todo]) & ~rim[hit]
        first[todo[new]] = way[new]
        gone[todo[~back & (way - first[todo] > .25)]] = True      # it looks right through a skin
        o[todo] = at_ + d[todo] * .0005
        todo = todo[back]
    return gone.mean(), aim[gone]


if __name__ == '__main__':
    real = shapes.Hood.thatch
    found = []
    def thatch(self, p, *a, **k):
        q = shapes.Pile()
        real(self, q, *a, **{**k, 'fringe': None, 'rafters': 0, 'stuff': 'straw', 'inside': 'straw'})
        found.append(q)
        return real(self, p, *a, **k)
    shapes.Hood.thatch = thatch
    for n in names or [k for k in houses.ALL]:
        found.clear()
        houses.ALL[n](one.at.HOUSES[n])
        for q in found:
            much, where = look(q)
            print('%-9s %.5f %% gaps%s' % (n, much * 100, ('  around ' + ' '.join(str(p) for p in np.round(where[:4], 1).tolist())) if len(where) else ''))

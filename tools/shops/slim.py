"""Makes a room lighter before it is lit: the bake (light, spots of soot, photos) splits corners, and where corners are split no triangle can go any more. A pot that keeps
2,200 triangles when it is thinned after the light keeps 900 this way, with the same outline, and the light is done in a third of the time.
One call at the end of a room's build():   slim.down(b, ((0, .017), (.6, .013), (2.2, .020)))      from which height on (metres) anything may be off by how much at most"""
import os
import sys

import numpy as np

sys.path.append(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'art', 'place'))
from thin import fairly, thinner
from tiles import NAMES

METAL = [NAMES.index(k) for k in ('iron', 'copper', 'slab')]
SOFT = [NAMES.index(k) for k in ('rope', 'wool')]


def down(b, steps, but=()):
    """but: names of tiles that stay as they are"""
    p, u, t, bl, s = b.all()
    t = t.copy()
    for k in (1, 2):                                            # a spot of rust gives some triangles a second photo. Where there is none that photo doesn't show, so it may be the same: no seam, no locked corners
        has = bl[:, :, k - 1].max(1) >= .02
        g, back = np.unique(s, return_inverse=True)
        much = np.zeros((len(g), 64), int)
        np.add.at(much, (back[has], t[has, k]), 1)
        go = ~has & (s != 0) & (much.max(1) > 0)[back]
        t[go, k] = much.argmax(1)[back[go]]
    fine = np.isin(s, list(getattr(b, 'fine', None) or ())) | np.isin(t[:, 0], SOFT)
    beaten = (np.isin(t, METAL[:2]).any(1) | (np.isin(t[:, 0], METAL[2:]))) & ~fine
    stay = np.isin(t[:, 0], [NAMES.index(k) for k in but])
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2]
    P, U, B = p.reshape(-1, 3), u.reshape(-1, 2), bl.reshape(-1, 2)
    k = np.concatenate([np.round(P * 4000), np.round(U * 700), np.round(B * 12), np.repeat(tiles, 3)[:, None], np.repeat(s, 3)[:, None]], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    tri = one.reshape(-1, 3)
    v, uv, a = P[first], U[first], B[first]
    of, sm = np.repeat(tiles, 3)[first], np.repeat(s, 3)[first]
    y = p[:, :, 1].mean(1)
    level = np.searchsorted([q[0] for q in steps], y, side='right') - 1
    level = np.maximum(level, 0)
    out = [tri[stay]]
    for i, (_, off) in enumerate(steps):
        for what in range(3):
            on = (level == i) & ~stay & ((fine, beaten, ~fine & ~beaten)[what])
            if not on.any():
                continue
            if what == 0:
                q = thinner(v, uv * .1, a * .1, tri[on], .0020 * max(1., off / .013))
            elif what == 1:
                q = fairly(v, uv * .3, a * .15, tri[on], off, .011 * max(1., off / .013), least=.15 * min(off, .0215), most=.26 * off, thick=False)
            else:
                q = fairly(v, uv * .5, a * .3, tri[on], off, .012, least=.13 * off)
            out.append(np.asarray(q).reshape(-1, 3))
    tri = np.concatenate(out)
    n = len(p)
    b.p, b.u, b.b, b.s = [v[tri]], [uv[tri]], [a[tri]], [sm[tri[:, 0]]]
    q = of[tri[:, 0]]
    b.t = [np.stack([q % 64, q // 64 % 64, q // 4096], 1)]
    print('%d triangles before the light, %d after thinning' % (n, len(tri)))

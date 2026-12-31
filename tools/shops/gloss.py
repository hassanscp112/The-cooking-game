"""The true bend of what is made of metal, so that it can shine like something round (`gleam` in game/shops/room.gdshader). Everything else keeps the
straight up that says: no bend known, take the flat face."""
import numpy as np

from tiles import NAMES

SHINY = [NAMES.index(q) for q in ('copper', 'iron')]
BRIGHT = NAMES.index('slab')                                    # a pale stone, but on a thing of metal it is tin or ground steel, and shines too


def beaten(v, w, t, all_=False):
    """which triangles are metal. all_: with whatever else is painted on the same thing, soot and so on"""
    from thin import pieces
    skin = np.round(w[t[:, 0], 0]).astype(np.int64) % 64
    on = np.isin(skin, SHINY)
    if not on.any():
        return on
    of = pieces(v, t)
    whole = (np.bincount(of, on) / np.maximum(np.bincount(of), 1))[of] > .3
    return whole if all_ else on | whole & (skin == BRIGHT)


def bends(v, u, c, w, t, sharp=48.):
    """after thinning: (v, u, c, w, t, n). Corners where two faces meet at more than `sharp` degrees are split"""
    t = np.asarray(t).reshape(-1, 3)
    n = np.zeros_like(v, dtype=float) + [0, 1, 0]
    on = beaten(v, w, t)
    if not on.any():
        return v, u, c, w, t, n
    q = t[on]
    p = v[q]
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    area = np.linalg.norm(f, axis=1, keepdims=True)
    f = f / np.maximum(area, 1e-12)
    _, at = np.unique(np.round(p.reshape(-1, 3) * 4000).astype(np.int64), axis=0, return_inverse=True)
    at = at.reshape(-1)
    order = np.argsort(at, kind='stable')
    start = np.searchsorted(at[order], np.arange(at.max() + 2))
    F, A = np.repeat(f, 3, 0), np.repeat(area, 3)
    out = np.empty((len(at), 3))
    cos = np.cos(np.radians(sharp))
    for k in range(at.max() + 1):
        i = order[start[k]:start[k + 1]]
        g = F[i]
        near = (g @ g.T) > cos
        s = near.astype(float) @ (g * A[i][:, None])
        out[i] = s / np.maximum(np.linalg.norm(s, axis=1, keepdims=True), 1e-9)
    out[np.abs(out[:, 1]) > .999] += [.02, 0, 0]                # straight up is the word for "no bend known"
    key = np.concatenate([q.reshape(-1, 1), np.round(out * 24).astype(np.int64)], 1)
    _, first, one = np.unique(key, axis=0, return_index=True, return_inverse=True)
    old = q.reshape(-1)[first]
    base = len(v)
    t = t.copy()
    t[on] = one.reshape(-1, 3) + base
    v, u, c, w = (np.concatenate([x, x[old]]) for x in (v, u, c, w))
    n = np.concatenate([n, out[first]])
    k, back = np.unique(t, return_inverse=True)
    return v[k], u[k], c[k], w[k], back.reshape(-1, 3), n[k]


def keen(v, u, a, w, t, off, food):
    """whatever is beaten from metal keeps its round better than the rest: 3 mm at most where one comes close (off .013): one line of the picture from 60 cm. Its own
    normals (bends) hide the corners that are left. -> (its triangles, thinner; food, and what of it is done)"""
    from thin import fairly
    t = np.asarray(t).reshape(-1, 3)
    on = beaten(v, w, t, True)
    if food is not None:
        on &= ~food
    return fairly(v, u, a, t[on], off, fair=.011 * max(1., off / .013), least=.15 * min(off, .0215), most=.225 * off, thick=False), on

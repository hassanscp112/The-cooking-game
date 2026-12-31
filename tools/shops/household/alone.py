"""The things of the set, each alone in a small grey room with a lamp and a window, to look at from 40 cm.   (from tools/shops)
    python -m household.alone field OUT.glb [NAME ...]        a maker's file needs SHOW = {name: lambda b: ...}, one of each, standing on y 0 round the middle
then  godot --fixed-fps 60 --resolution 1280x720 res://village/hay/tests/things.tscn -- OUT.glb OUT_DIR [NAME[:turn,up,metres,fov] ...]
Each is thinned as make.py thins a room (`off`), so what one sees here is what the game gets."""
import importlib
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [os.path.join(HERE, '..'), os.path.join(HERE, '..', '..', 'art'), os.path.join(HERE, '..', '..', 'art', 'place')]


def inside_out(b):
    """pieces of a thing whose skin looks inwards: one would see through them. And how many edges are open"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    if not b.p:
        return []
    p = np.concatenate(b.p)
    at = np.unique(np.round(p.reshape(-1, 3) * 4000).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1, 3)
    e = np.concatenate([at[:, :2], at[:, 1:]])
    n = at.max() + 1
    of = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1][at[:, 0]]
    out = []
    for k in np.unique(of):
        q = p[of == k]
        m = q.reshape(-1, 3).mean(0)
        vol = np.einsum('ij,ij->i', q[:, 0] - m, np.cross(q[:, 1] - m, q[:, 2] - m)).sum() / 6
        if vol < 0 and len(q) > 3:
            out.append((len(q), np.round(m, 2).tolist()))
    return out


def show(maker, out, names=(), off=.009, rays=64):
    import light
    import make as mk
    from hand import Bag, fine
    from light import Door, Lamp
    from sdfkit import Glb
    of = importlib.import_module('household.' + maker).SHOW
    g = Glb(2048)
    for name in names or of:
        b = Bag(1)
        of[name](b)
        raw, bad = b.size(), inside_out(b)
        if bad:
            print('  INSIDE OUT in %s: %s' % (name, bad[:6]))
        b.grid([[(-1.2, 0, 1.4), (1.2, 0, 1.4)], [(-1.2, 0, -.5), (1.2, 0, -.5)]], [[(0, 0), (2.4, 0)], [(0, 1.9), (2.4, 1.9)]], 'slab')
        b.grid([[(-1.2, 0, -.5), (1.2, 0, -.5)], [(-1.2, 2.2, -.5), (1.2, 2.2, -.5)]], [[(0, 0), (2.4, 0)], [(0, 2.2), (2.4, 2.2)]], 'plaster')
        p, u, t, bl, s = b.all()
        p, u, bl, t, s = fine(p, u, bl, t, s, .34)
        l = light.shine(p, u, t, bl, s, [Lamp((.7, 1.9, 1.3), .30)], [Door((-1.6, 1.4, 1.2), (0, 0, .7), (0, .8, 0), (1, 0, 0), 2.6)], rays, 2)
        v, uv, c, w, tri = mk.corners(p, u, bl, t, s, l)
        small = np.isin(t[:, 0], (mk.WOOL, mk.ROPE)) | np.isin(s, list(getattr(b, 'fine', ())))
        v, uv, c, w, tri = mk.thin(v, uv, c, w, tri, off, small)
        print('%-12s %6d made, %6d left' % (name, raw, len(tri) - 60), flush=True)
        lamps, doors = [Lamp((.7, 1.9, 1.3), .30)], [Door((-1.6, 1.4, 1.2), (0, 0, .7), (0, .8, 0), (1, 0, 0), 2.6)]
        mk.loose(b, g, p, lamps, doors, rays, name + '_loose')
        g.add(name, v, np.zeros_like(v) + [0, 1, 0], uv, tri, g.material('room'), colours=c, uv2=w)
    g.save(out)


if __name__ == '__main__':
    show(sys.argv[1], sys.argv[2], sys.argv[3:])

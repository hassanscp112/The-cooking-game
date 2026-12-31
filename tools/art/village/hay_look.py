"""The hay barn alone, quickly, to look at it while one works on it:   python hay_look.py OUT.glb      then game/village/hay/tests/look.tscn
The trees of the camp take a minute to work out and do not matter here, so they are kept in a file from the first run."""
import os
import pickle
import sys
import tempfile

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'place'), os.path.join(HERE, '..')]


def quick_layout():
    """the camp's layout.py with its forest from a file"""
    import importlib.util
    path = os.path.join(HERE, '..', 'place', 'layout.py')
    src, keep = open(path).read(), os.path.join(tempfile.gettempdir(), 'hay_look_forest_%d.pickle' % os.path.getmtime(path))
    mod = importlib.util.module_from_spec(importlib.util.spec_from_file_location('layout', path))
    sys.modules['layout'] = mod
    src = src.replace('def forest():', 'def forest():\n    import os, pickle\n    if os.path.exists(%r):\n        return pickle.load(open(%r, "rb"))\n    o = _forest()\n    pickle.dump(o, open(%r, "wb"))\n    return o\n\n\ndef _forest():' % (keep, keep, keep), 1)
    exec(compile(src, path, 'exec'), mod.__dict__)


quick_layout()
if __name__ == '__main__':
    import house_hay as hay  # noqa: E402
    import sky  # noqa: E402
    import thin  # noqa: E402
    from kit import Glb, step, store  # noqa: E402
    from shapes import PLAIN, wears  # noqa: E402

    thin.LIGHT, thin.PHOTO = .04, .06
    WEAR = dict(grass=('earth', 'moss'), earth=('moss',), plaster=('field', 'moss'), straw=('straw', 'moss'), field=('field', 'moss'), stone=('stone', 'moss'), cobble=('cobble', 'moss'), wood=('wood', 'moss'), beam=('beam', 'moss'),
                pale=('pale', 'moss'), bark=('bark', 'moss'))         # what looks through where the corner colours say so
    wearing = lambda stuff: wears(*stuff.split('>')) if '>' in stuff else wears(stuff, *WEAR.get(stuff.partition(':')[0], ()))      # 'earth>hay>moss': these three, and the corners say how much of each
    leaves, leafage, blades = [], [], []                                       # what grows, in the world's frame: cards with plants.png, and blades of grass
    smoke, flaps, plain = [], {}, {}
    bars = []
    
    
    parts = []                                                     # [name, pile, where]
    lamps = []
    stops, low = [], []
    
    
    def put(name, pile, m=None):
        for k in [k for k in pile.of if k[0] in '@~']:                # plants are pieces of their own
            s = pile.of.pop(k)
    wearing = lambda s: wears(*s.split('>')) if '>' in s else wears(s, *WEAR.get(s.partition(':')[0], ()))
    flat = lambda v: np.repeat(sky.unit(np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])), 3, 0)
    RAYS = int(os.environ.get('RAYS', 16))


    def warm(v, lamps):
        n, out = flat(v), np.zeros(len(v))
        for q, f in lamps:
            d = q - v
            r2 = (d ** 2).sum(1)
            l = np.sqrt(r2)
            out += f * np.clip((n * d).sum(1) / np.maximum(l, .05) * .75 + .25, 0, 1) * step(1., .55, l / (7.5 * f ** .5)) / (1 + r2 / 1.6)
        return np.clip(out, 0, 1)


    def add(g, name, pile, over, lamps, off=np.zeros(3), **far):
        v, u, c, w = [], [], [], []
        for stuff, s in pile.of.items():
            if stuff[0] in '@~' or not s.v:
                continue
            a, k = np.concatenate(s.v), np.concatenate(s.c)
            h = a + off + [0, GROUND, 0]
            v.append(a), u.append(np.concatenate(s.u)), c.append(sky.weather(stuff, h, flat(a), k.copy())), w.append(np.tile(np.array(wearing(stuff), float), (len(a), 1)))
        v, u, c, w = map(np.concatenate, (v, u, c, w))
        c[:, 0] *= .30 + .70 * np.minimum(over.seen(v + off, rays=RAYS) * 1.12, 1)
        c[:, 3] = warm(v + off, lamps)
        key = np.unique(np.concatenate([np.round(v * 2000), np.round(u * 1000), w], 1).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
        many = np.bincount(key)
        c = np.stack([np.bincount(key, c[:, k]) / many for k in range(4)], 1)[key]
        store(g, name, mat, v, u, c, w, **far)


    sky.at.height = lambda q, feet=True: np.zeros(len(np.atleast_2d(q)))      # its own floor is the ground
    GROUND = 0.
    p = hay.barn()
    tris = [np.concatenate(s.v) for k, s in p.of.items() if k[0] not in '@~' and s.v]
    field = np.array([[-20, -.2, -20], [-20, -.2, 20], [20, -.2, 20], [-20, -.2, -20], [20, -.2, 20], [20, -.2, -20]], float)
    over = sky.Sky(np.concatenate(tris + [field]))
    g = Glb()
    mat = g.material('Land')
    add(g, 'House_hay', p, over, p.lamps, far=(.07, .24))
    from kit import Shape  # noqa: E402
    v, u, c, w = [], [], [], []
    for pile, o in ((p, np.zeros(3)),):
        for k, s in pile.of.items():
            if k[0] == '~' and s.v:
                a = np.concatenate(s.v) + o
                v.append(a), u.append(np.concatenate(s.u)), c.append(np.concatenate(s.c)), w.append(np.tile(np.array(wears(k[1:]), float), (len(a), 1)))
    v, u, c, w = map(np.concatenate, (v, u, c, w))
    c[:, 0] *= .42 + .58 * np.minimum(over.seen(v + [0, .05, 0], [0, 1., 0], RAYS) * 1.1, 1)
    store(g, 'Tufts', mat, v, u, c, w)
    g.save(sys.argv[1])
    low = np.concatenate(p.low)
    print('lowest straw over the floor %.2f' % low[:, 1].min(), 'stops', len(p.stops))

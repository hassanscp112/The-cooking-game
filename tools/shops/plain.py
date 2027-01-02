"""A room once more for weak phones. Cutting the good shapes down to a sixth tears them: a basket gets holes, a jar becomes a shard. So the room is built a second time by the same hands from
simpler shapes, every one of them whole: a jar has eight sides instead of twenty, an onion twenty triangles instead of eighty, a board has sharp edges, and no thread is drawn that is thinner
than a finger. Only then is what lies flat joined.
    with plain.simpler(): b = rooms.ALL['grocery']()
    plain.room('grocery', quick) -> v, uv, c, w, tri, n      for make.add(..., weak=)"""
import contextlib
import sys

import numpy as np

import foods
import parts
from hand import Bag, fine, unit
from tiles import NAMES
from household import crocks

SIDES, SHARE, THREAD = 9, .52, .0085


def line(p, tol):
    """the fewest places on this line that keep it within tol"""
    if len(p) < 3:
        return list(range(len(p)))
    a, d = p[0], p[-1] - p[0]
    L = np.linalg.norm(d)
    q = np.linalg.norm(p - a, axis=1) if L < 1e-9 else np.linalg.norm((p - a) - np.outer((p - a) @ d / L ** 2, d), axis=1)
    k = int(q.argmax())
    if q[k] <= tol:
        return [0, len(p) - 1]
    return line(p[:k + 1], tol)[:-1] + [k + i for i in line(p[k:], tol)]


@contextlib.contextmanager
def simpler():
    was = {(o, k): getattr(o, k) for o, k in ((Bag, 'lathe'), (Bag, 'tube'), (Bag, 'ring'), (Bag, 'plank'), (crocks, 'turned'), (crocks, 'mound'), (crocks, 'basket'), (crocks, 'N'), (foods, 'model'))}
    few = lambda n: n if n < 5 else max(4, min(8, int(round(n * .5))))
    get = lambda o, k: was[o, k]

    def lathe(self, prof, n, *a, **q):
        prof = np.asarray(prof, float)
        if prof[:, 0].max() < .008:                            # a nail
            return None
        return get(Bag, 'lathe')(self, prof[line(prof, max(.002, prof[:, 0].max() * .06))], few(n), *a, **q)

    def tube(self, path, rad, n=5, *a, **q):
        path = np.asarray(path, float)
        r = np.broadcast_to(np.asarray(rad, float), (len(path),))
        if r.max() < THREAD * .9 and np.linalg.norm(np.ptp(path, axis=0)) < .25:
            return None
        k = line(path, max(.004, r.max() * .45))
        if np.ptp(r) > r.max() * .2:                           # it swells: where it does so counts too
            k = sorted(set(k) | set(line(np.stack([np.linspace(0, 1, len(r)), r], 1), r.max() * .15)))
        return get(Bag, 'tube')(self, path[k], r[k], few(n) if r.max() > .02 else 3, *a, **q)

    def ring(self, pts, r, n=5, *a, **q):
        pts = np.asarray(pts, float)
        if r < THREAD:
            return
        if len(pts) > 10:
            pts = pts[np.unique(np.round(np.linspace(0, len(pts), 11)[:-1]).astype(int))]
        get(Bag, 'ring')(self, pts, r, 3, *a, **q)

    def plank(self, a, b, w, t, up=(0, 1, 0), tile='wood', seg=1, bev=0., bow=0., *r, **q):
        q.pop('nick', None)
        return get(Bag, 'plank')(self, a, b, w, t, up, tile, 2 if abs(bow) > .01 else 1, 0., bow, *r, **q)

    def turned(b, prof, at, tile='pot', n=20, *a, **q):
        prof = np.asarray(prof, float)
        top = int(np.argmax(prof[:, 1]))
        tol = max(.0015, prof[:, 0].max() * .035)
        k = line(prof[:top + 1], tol) if top else [0]
        k = k + [top + i for i in line(prof[top:], tol * 1.6)[1:]]
        small = prof[:, 0].max() < .035
        crocks.PLAINER[0] = False                              # so it knows that it comes off the wheel
        return get(crocks, 'turned')(b, prof[k], at, tile, 7 if small else SIDES - 2 if at[1] > 1.6 else SIDES - 1 if at[1] > 1.2 else SIDES, *a, **q)

    def mound(b, at, r, high, tile, scale=5., n=20, **q):
        return get(crocks, 'mound')(b, at, r, high, tile, scale, 10 if r > .2 else SIDES, **q)

    def basket(b, *a, **q):
        q['n'] = 10
        return get(crocks, 'basket')(b, *a, **q)

    def leaf(b, at, to, up, long, wide, tile='leaf', bow=.25):
        at, d = np.asarray(at, float), unit(to)
        e = unit(np.cross(d, up)) * wide * .5
        m = at + d * long * .45 + np.cross(e / wide * 2, d) * long * bow * .3
        T, U = np.array([[at, m + e, at + d * long], [at, at + d * long, m - e]]), np.array([[(.12, 0), (.22, .11), (.12, .25)], [(.12, 0), (.12, .25), (.02, .11)]])
        b.tris(T, U, tile), b.tris(T[:, ::-1], U[:, ::-1], tile)

    for o in list(sys.modules.values()):                       # whoever took it over by its name
        if getattr(o, 'leaf', None) is parts.leaf:
            was[o, 'leaf'] = parts.leaf
    for (o, k), f in was.items():
        setattr(o, k, dict(leaf=leaf, lathe=lathe, tube=tube, ring=ring, plank=plank, turned=turned, mound=mound, basket=basket, N=SIDES,
                           model=lambda name, near=False: foods.sprig(name) if near > 1 else get(foods, 'model')(name, round((.45 if name in ('spinach', 'parsley') else SHARE * (.50 if name in ('tomato', 'lemon') else 1)) * (1 if near is True or not near else min(float(near), .6)), 3)))[k])
    level, crocks.PLAINER[0] = crocks.PLAINER[0], False
    try:
        yield
    finally:
        for (o, k), f in was.items():
            setattr(o, k, f)
        crocks.PLAINER[0] = level



def room(name, quick=False, off=.02, fair=.05, goal=26000, like=None):
    """built, lit and joined as in make.make, which calls this for a room that says so: b.plain = True. like: what is for sale in the good room, piece by piece; here it must be the same"""
    import gloss
    import light
    import make
    import rooms
    import stock
    from household import lights, wax
    with simpler():
        b = rooms.ALL[name]()
    p, u, t, bl, s = b.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, .7)
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, 24 if quick else 96, 1 if quick else 3)
    lit = stock.light_up(b, (p, u, t, bl, s, l), np.zeros((0, 3, 3)), 24 if quick else 96, 1 if quick else 3) if getattr(b, 'goods', None) else None
    l = lit[0] if lit else l
    if hasattr(b, 'dim'):
        l *= np.stack([b.dim(p[:, k], t[:, 0]) for k in range(3)], 1)[..., None] ** 2
        if lit:
            P, T = b.goods.all()[0], b.goods.all()[2]
            lit[3][:] *= np.stack([b.dim(P[:, k], T[:, 0]) for k in range(3)], 1)[..., None] ** 2
    l[t[:, 0] == make.HORN] = (.16, 0, 0)
    l = wax.glow(p, t, lights.glow(b, p, t, l), b.marks)
    k = make.seen(p, b)
    shelves = None
    if lit:
        assert like is None or {q: np.round(x, 2).tolist() for q, x in stock.told(b).items()} == {q: np.round(x, 2).tolist() for q, x in like.items()}, 'the phone sells something else'
        p, u, t, bl, s, l = (x[k] for x in (p, u, t, bl, s, l))
        turned_ = list(set(getattr(b, 'fine', ())) | set(Bag.fine))
        stays, shelves = stock.put(b, (p, u, t, bl, s), (l, lit[1][k], lit[2][k], *lit[3:]), lambda v, uv, c, w, tri, on: make.thin(v, uv, c, w, tri, off, np.isin(s[on], turned_), None, fair))
        p, u, t, bl, s, l = (x[stays] for x in (p, u, t, bl, s, l))
        k = np.ones(len(p), bool)
        goal -= len(shelves[4])
    # what is off lies flat or nearly so: a thing of its own keeps its few sides
    v, uv, c, w, tri = make.corners(p[k], u[k], bl[k], t[k], s[k], l[k])
    n = len(tri)
    whole, food = np.isin(s[k], list(set(getattr(b, 'fine', ())) | set(Bag.fine))), np.isin(t[k][:, 0], list(make.FOOD) + [NAMES.index(q) for q in ('turmeric', 'lentils', 'peas', 'peppercorn', 'flour', 'chickpeas')])      # what comes off the wheel has no side too many
    # bunches of leaves: to make them fewer would be to pluck them. b.leafy: (middle, how far) of what is full of them
    m = p[k].mean(1)
    leaves = np.isin(t[k][:, 0], make.FOOD) & np.any([np.linalg.norm(m - q[0], axis=1) < q[1] for q in getattr(b, 'leafy', [((0, 0, 0), 0)])], 0) | np.isin(s[k], list(getattr(b, 'spared', ())))
    for f in (fair, fair * 1.6, fair * 2.9):
        got = make.thin(v, uv, c, w, tri[~leaves], off, whole[~leaves], food[~leaves], f)
        T, *more = make.used(tri[leaves], v, uv, c, w)
        got = [np.concatenate([x, y]) for x, y in zip(got, (*more, T + len(got[0])))]
        print('%-8s simpler: %d made, %d seen, %d left at %.0f %%' % (name, len(p), n, len(got[4]), f * 100))
        if len(got[4]) <= goal:
            break
    v, uv, c, w, tri, nn = gloss.bends(*got)
    if hasattr(b, 'hang'):
        v, uv, c, w, tri = make.hanging(b, p, (v, uv, c, w, tri))
        nn = np.concatenate([nn, np.zeros_like(v[len(nn):]) + [0, 1, 0]])
    if shelves:
        v, uv, c, w, tri = stock.join([(v, uv, c, w, tri), shelves])
        nn = np.concatenate([nn, np.zeros_like(v[len(nn):]) + [0, 1, 0]])
    print('%-8s simpler: %d with what hangs%s' % (name, len(tri), ' and what is for sale' if shelves else ''))
    most = b.h.get('weak', 22000)
    if len(tri) > most:                                        # make.add would then leave it out, or tear it, and say nothing
        print('%-8s TOO MANY for the phone: %d of %d. Lower SHARE' % (name, len(tri), most))
    return v, uv, c, w, tri, nn


if __name__ == '__main__':
    import os
    from collections import Counter
    HERE = os.path.dirname(os.path.abspath(__file__))
    sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
    import make
    import rooms
    from tiles import NAMES
    v, uv, c, w, tri, n = room(sys.argv[1], True)
    print(Counter(NAMES[int(i) % 64] for i in w[tri[:, 0], 0]).most_common(40))

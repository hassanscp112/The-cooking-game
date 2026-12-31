"""The same room for a weak phone: the kit's own strokes made with fewer corners, so that boards stay boards and jugs stay round enough. Thinning the
full room that far ends in rubble: a thousand boards with broken edges are a thousand boards, however hard one thins.
    with plainer.strokes():
        b = build()"""
import contextlib
import sys

import numpy as np

import washer_parts as parts
from hand import TAU, UP, Bag
from household import cloth, crocks, home

ON = [False]


def line(q, off):
    """a line with only the points it needs"""
    if len(q) < 3:
        return q
    d = q[-1] - q[0]
    e = q - q[0]
    h = np.linalg.norm(e - np.outer(e @ d / max(d @ d, 1e-12), d), axis=1)
    k = int(h.argmax())
    return np.concatenate([line(q[:k + 1], off)[:-1], line(q[k:], off)]) if h[k] > off else q[[0, -1]]


def loosely(v, u, c, t, off, fair):
    """like thin.fairly, but a cloth or a board may be off by a fifth of its own thickness: nobody sees more of a phone's picture, and nothing falls to pieces"""
    from thin import lengths, pieces, thickness, thinner
    of = pieces(v, t)
    d = thickness(v, t, of)
    may = np.clip(np.minimum(lengths(v, t, of) * fair, np.where(d < 9, np.maximum(d * .30, .002) * fair / .02, 9.)), .001, off)
    step, out = np.ceil(np.log(may / .001) / np.log(1.35) - 1e-6), []
    for k in np.unique(step):
        i = step == k
        o = float(may[i].max())
        out.append(np.asarray(thinner(v, u * o / .04, c * o / .04, t[i], o)).reshape(-1, 3))
    return np.concatenate(out)


@contextlib.contextmanager
def strokes():
    kept = {k: getattr(Bag, k) for k in ('plank', 'lathe', 'tube', 'ring', 'slab')}

    round_ = lambda r: 14 if r > .3 else 10

    def plank(self, a, b, w, t, *q, **k):
        names = ('up', 'tile', 'seg', 'bev', 'bow', 'wob', 'taper', 'ends', 'nick')
        k = {**dict(zip(names, q)), **k, 'seg': 1, 'bev': 0., 'bow': 0., 'wob': 0.}
        return kept['plank'](self, a, b, w, t, **k)

    def lathe(self, prof, n, *q, **k):
        r = np.asarray(prof, float)[:, 0].max()
        if r < .012:                                            # nails and rivets
            return None
        prof = line(np.asarray(prof, float), max(.05 * r, .003))
        return kept['lathe'](self, prof, min(n, 7 if r < .06 else 9 if r < .2 else 14), *q, **k)

    def tube(self, path, rad, n=5, *q, **k):
        path = np.asarray(path, float)
        if np.ndim(rad) == 0 and len(path) > 2:
            path = line(path, max(rad * .8, .006))
        return kept['tube'](self, path, rad, min(n, 3 if np.max(rad) < .012 else 5), *q, **k)

    def ring(self, pts, r, n=5, *q, **k):
        if r < .0055 and np.ptp(np.asarray(pts), axis=0).max() < .16:      # a string round something
            return None
        return kept['ring'](self, np.asarray(pts)[::2] if len(pts) > 11 else pts, r, 3, *q, **k)

    def slab(self, pts, low, high, top='slab', side=None, bev=.0, *q, **k):
        if top == 'flag' and high < .05:                        # a stone in the floor: only what one walks on
            p = np.asarray(pts, float)
            p = line(np.concatenate([p, p[:1]]), .02)[:-1]
            m, o = p.mean(0), self.r.random(2) * 2
            if np.sum(p[:, 0] * np.roll(p[:, 1], -1) - np.roll(p[:, 0], -1) * p[:, 1]) > 0:
                p = p[::-1]
            P = np.stack([p[:, 0], 0 * p[:, 0] + high, p[:, 1]], 1)
            i = np.arange(1, len(p) - 1)
            return self.tris(np.stack([P[0 * i], P[i], P[i + 1]], 1), np.stack([(p - m + o)[0 * i], (p - m + o)[i], (p - m + o)[i + 1]], 1), top, 0)
        return kept['slab'](self, pts, low, high, top, side, 0., *q, **k)

    # whole things that are made of many
    def staves(b, at, r0, r1, h, n, thick, tile, seed, lean=0., tall=(), dip=.012, belly=0.):
        rr = lambda y: r0 + (r1 - r0) * y / h + belly * np.sin(np.pi * min(y / h, 1.))
        prof = [(rr(0), 0), (rr(h * .5), h * .5), (rr(h), h), (rr(h) - thick, h), (rr(h * .5) - thick, h * .5), (rr(0) - thick, 0)]
        kept['lathe'](b, prof if belly else [prof[k] for k in (0, 2, 3, 5)], round_(r1), at, cloth.has(tile), 0, 0)
        return (np.arange(n) + .5) / n * TAU, rr

    def hoop(b, at, rad, y, wide, tile='iron', th=.0035, turn=0., slope=0., rivet=True, n=36):
        kept['lathe'](b, [(rad + th + .004, -wide / 2), (rad + th + .004 + slope * wide, wide / 2), (rad - .004 + slope * wide, wide / 2)], round_(rad), np.asarray(at, float) + UP * y, cloth.has(tile), 0, 0)

    def turned(b, prof, at, tile='pot', n=0, *q, **k):
        prof = np.asarray(prof, float)
        r = prof[:, 0].max()
        whole['turned'](b, line(prof, max(.06 * r, .003)), at, tile, 8 if r < .14 else 10, *q, **k)

    def mound(b, at, r, high, tile, scale=5., n=0, *q, **k):
        whole['mound'](b, at, r, high, tile, scale, 8, *q, **k)

    def basket(b, at, r, h, flare=1.14, squash=(1., 1.), turn=0., floor=.02, handle=None, n=0, rim=.013):
        lo = r / flare
        kept['lathe'](b, [(lo, 0), (r, h * .7), (r + .008, h + .01), (r - .016, h + .01), (lo * 1.04 - .012, h * .35), (lo - .012, floor), (.001, floor)], 12, at, 'weave', 0, turn, squash)

    def hank(C, at, long, tile, seed=0, strands=11, wide=.085):
        t = np.linspace(0, TAU, 9)[:-1]
        for k in (-1, 1):
            kept['ring'](C, np.stack([0 * t + k * wide * .26, -long / 2 + np.cos(t) * long / 2 + .01, np.sin(t) * .036], 1) + np.asarray(at, float), wide * .27, 4, tile)

    def fold(b, at, w=.34, d=.26, layers=4, tile='red', turn=0., seed=0, thick=.011, *more, **k):
        high = whole['fold'](Bag(1), at, w, d, layers, tile, turn, seed, thick, *more, **k)
        b.box(np.asarray(at, float) + UP * high / 2, (w / 2, high / 2, d / 2), cloth.has(tile), turn, 0., 0.)
        return high

    def roll(b, at, long=.40, r=.055, tile='indigo', turn=0., seed=0, turns=3.2, tied=True):
        kept['lathe'](b, [(.001, -long / 2), (r, -long / 2), (r, long / 2), (.001, long / 2)], 8, np.asarray(at, float) + UP * r * .95, cloth.has(tile), 0, 0, axis=(np.cos(turn), 0, -np.sin(turn)))
        return r * 1.9

    def ball(b, at, r_=.055, tile='wool', seed=0, turn=0., tail=True):
        kept['lathe'](b, [(np.cos(q) * r_ + 1e-3, np.sin(q) * r_) for q in np.linspace(-.5, .5, 5) * np.pi], 8, np.asarray(at, float) + UP * r_, tile, 0, 0)
    def hood(b, how, s, tile, trim, lining, seed, thick, patch, cols):
        return whole['hood'](b, how, s, tile, trim, lining, seed, thick, patch, 14)

    def skin(b, P, U, tile, thick=.006, hem=(), wide=.022, *q, **k):
        P, U = np.asarray(P, float), np.asarray(U, float)
        if k.get('holes') is None and k.get('plump') is None and not (len(q) > 3 and q[3] is not None):
            for ax in (0, 1):                                    # every second or third thread, front and back stay together
                n = P.shape[ax]
                i = np.unique(np.linspace(0, n - 1, min(n, 7 if n > 9 else 5)).round().astype(int))
                P, U = np.take(P, i, ax), np.take(U, i, ax)
        return whole['skin'](b, P, U, tile, max(thick, .008), (0, 0, 0, 0), wide, *q, **k)

    def lavender(b, at, d, long=.34, many=26, seed=0, spread=.10, tie=.42):
        kept['lathe'](b, [(.020, 0), (.011, long * tie), (.4 * spread + .012, long * .72)], 5, at, 'leaf', .1, axis=d)
        kept['lathe'](b, [(.4 * spread + .012, long * .70), (.8 * spread + .012, long * .92), (.001, long * 1.06)], 6, at, 'lavender', .25, axis=d)
        return np.asarray(at, float)
    def clothes_peg(b, at, *q, **k):
        b.box(np.asarray(at, float), (.007, .036, .010), 'grey', 0., 0., 0.)
    places = {'turned': (crocks, 'turned', turned), 'mound': (crocks, 'mound', mound), 'peg': (cloth, 'clothes_peg', clothes_peg), 'lavender': (parts, 'lavender', lavender), 'hood': (cloth, '_hood', hood), 'skin': (cloth, 'skin', skin), 'cat': (cloth, '_cat', lambda P, U, fine: (P, U)), 'staves': (cloth, '_staves', staves), 'hoop': (cloth, '_hoop', hoop), 'basket': (crocks, 'basket', basket), 'fold': (cloth, 'fold', fold), 'roll': (cloth, 'roll', roll), 'ball': (home, 'wool_ball', ball)}
    whole = {k: getattr(m, n) for k, (m, n, _) in places.items()}
    taken = [m for m in (sys.modules.get(k) for k in ('__main__', 'room_washer', 'washer_parts', 'household.home', 'household.crocks', 'household.cloth')) if m]
    swapped = [(m, n, fn, whole[k]) for k, (_, n, fn) in places.items() for m in taken if getattr(m, n, None) is whole[k]]      # also where it was imported by its name
    for m, n, fn, _ in swapped:
        setattr(m, n, fn)
    parts.PLAIN_HANK = hank
    for name, fn in dict(plank=plank, lathe=lathe, tube=tube, ring=ring, slab=slab).items():
        setattr(Bag, name, fn)
    ON[0] = parts.PLAIN = cloth.COARSE[0] = True
    try:
        yield
    finally:
        for name, fn in kept.items():
            setattr(Bag, name, fn)
        for m, n, _, fn in swapped:
            setattr(m, n, fn)
        ON[0] = parts.PLAIN = cloth.COARSE[0] = False

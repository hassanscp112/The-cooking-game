"""The walls of the ravine at the road's end: beds of rock, one on the other, each broken into blocks that stand out or lean back. Between them cracks, on them ledges where weeds and bushes
grow, at their foot what has fallen down. One skin for each bed, so no light comes through anywhere. See them alone: ravine_rock.py OUT.glb, then game/tests/house_look.tscn."""
import numpy as np

import plan as at
import plants
import thin
from kit import Shape, step, stone, unit
from shapes import ONE, sheet

up3 = lambda x, y, z: np.array([x, y, z], float)
R, HALF, FLOOR = at.ravine, at.L['ravine']['half'], at.L['ravine']['floor']
BEDS = np.array([-.05, .13, .24, .43, .52, .72, .86, 1.])         # where one bed ends and the next begins, from the floor to the rim: thick ones and thin ones
TONE = [.72, .92, .78, 1.0, .74, .95, .84]
SOFT = [0., .30, -.06, .22, -.10, .26, .0]                         # so much further back a softer bed lies
MID = float(R.at(at.road.point(at.road.s[-1:]))[0][0])             # where the bridge crosses it
HOME = float(np.sign(R.at(at.road.point(at.road.s[-1:] - 4.))[1][0]))      # the side one comes from
NEAR = 34.                                                         # metres along it from there: finer up to here


class Ground:
    """how far from the middle of the ravine the ground is so high, on one side"""

    def __init__(self, b):
        self.S, self.O = np.arange(0, R.s[-1], .8), np.arange(HALF - 2.5, HALF + 9., .1)
        h = at.height(np.concatenate([R.point(self.S, np.full(len(self.S), b * o)) for o in self.O]), feet=False).reshape(len(self.O), -1)
        self.H = np.maximum.accumulate(h, 0)
        self.rim = self.H[np.searchsorted(self.O, HALF + 4.6)]

    def out(self, x, y):
        i = np.clip(np.round(np.atleast_1d(x) / .8).astype(int), 0, len(self.S) - 1)
        return np.array([np.interp(v, self.H[:, k] + 1e-4 * np.arange(len(self.O)), self.O) for k, v in zip(i, np.broadcast_to(y, i.shape))])

    def top(self, x):
        return np.interp(x, self.S, self.rim) - .30


def bed(gr, k, x):
    t = gr.top(x)
    return FLOOR + (t - FLOOR) * BEDS[k] + (.34 * np.sin(x / 8.5 + .7 * k) + .20 * np.sin(x / 3.1 + 2.1 * k)) * (k < len(BEDS) - 1)


def blocks(g, k):
    """where the cracks of a bed are: long blocks in thick beds, short ones in thin ones, and further from the bridge longer ones"""
    out, x = [0.], 1.5 * g.random()
    thick = BEDS[k + 1] - BEDS[k]
    while x < R.s[-1] - 1.5:
        out.append(x)
        x += (.9 + 10. * thick * (.35 + g.random() ** 1.5)) * (1 + .035 * max(abs(x - MID) - NEAR, 0))
    return np.array(out + [R.s[-1] - .5])


def side(s, b, seed, spots):
    g = np.random.default_rng(seed)
    gr = Ground(b)
    n1, n2 = at.N1, at.N2
    for k in range(len(BEDS) - 1):
        C = blocks(g, k)
        L = np.diff(C)
        m = len(L)
        f = np.array([gr.out(np.linspace(a, c, 4), bed(gr, k, np.linspace(a, c, 4)) - .1).min() for a, c in zip(C[:-1], C[1:])]) - .22 + SOFT[k] * .8 - .55 * g.random(m) ** 1.6
        mids = (C[:-1] + C[1:]) / 2
        f = f - 1.5 * step(-.05, .22, n1.fbm(at.lift(np.stack([mids, 0 * mids + 9 * b], 1), 77.), .085, 2) - .5) - .25 * (g.random(m) < .16)      # whole piers stand out, others have fallen
        head = step(6.5, 3.6, np.abs(mids - MID) - np.diff(C) / 2) * (b == HOME)      # behind the bridge's own masonry it keeps back
        f = f + head * (f * 0 + 2.2)
        lean, tip, high = g.normal(size=m) * .20, g.normal(size=m) * .16, np.clip(g.normal(size=m) * .24, -.42, .34) - .05 - .5 * head * (k > 4)
        ridge, sharp = g.uniform(-.30, .30, m), g.uniform(.05, .34, m)       # where a face breaks into two, and how much
        slant = np.append(g.normal(size=m), 0.) * .22                        # a crack does not run straight down
        tone = TONE[k] * g.uniform(.84, 1.10, m)
        # columns: a crack, then a worn edge, then the face
        X, F, D, I = [], [], [], []
        for i in range(m):
            l = L[i]
            e, r = min(.07, l * .1), min(.26, l * .25)
            q = np.concatenate([[0, e, r], np.linspace(r, l - r, max(2, int(round((l - 2 * r) / (.5 if abs(C[i] - MID) < NEAR else 1.6)))) + 1)[1:-1], [l - r, l - e]])
            X.append(C[i] + q), I.append(np.full(len(q), i))
            D.append(np.where(q == 0, 1., np.where((q == e) | (q == l - e), .22, 0.)))
        X, D, I = map(np.concatenate, (X, D, I))
        u = (X - C[I]) / L[I] - .5
        F = f[I] + lean[I] * u * 2 + sharp[I] * np.abs(u - ridge[I]) * 1.4 - .12
        S = (slant[I] * (.5 - u) + slant[np.minimum(I + 1, m)] * (.5 + u))
        crack = D == 1.
        F[crack] = np.maximum(f[I[crack]], f[np.maximum(I[crack] - 1, 0)]) + .22
        y0, y1 = bed(gr, k, X) - .16, bed(gr, k + 1, X) + high[I] + tip[I] * u - .16 * crack
        back = gr.out(X, y1) + 1.3
        rows = [(-.02, .42, .30), (.05, .07, .62), (.20, .0, .92), (.45, -.03, 1.), (.70, .0, 1.), (.92, .03, 1.03), (1., .12, 1.05)]      # height, how far back, how light.
        along = np.cumsum(np.append(0, np.hypot(np.diff(X), np.diff(F + .16 * D))))      # the photo runs into the cracks too
        P, col, uv = [], [], []
        o = g.random(2) * 4
        for v, w, li in rows:
            y = y0 + (y1 - y0) * v - (.60 if v < 0 and k else 0)      # the lowest row hides behind the ledge below, however low that one is
            x = X + S * (v - .5)
            a = F + w + .16 * D
            rough = (n1.fbm(at.lift(np.stack([X, y * 1.6], 1), 80. + b), .55, 3) - .5) * .62 + (n2.fbm(at.lift(np.stack([X, y * 2.2], 1), 84. + b), 1.9, 2) - .5) * .20
            q = R.point(np.clip(x, 0, R.s[-1]), b * (a + rough * (.35 + .65 * (v > .0)) * (1 - .6 * (D > 0))))
            P.append(np.stack([q[:, 0], y + .12 * rough * (v > .9), q[:, 1]], 1))
            col.append(np.stack([tone[I] * li * (1 - .55 * D), 0 * X, 0 * X, 0 * X], 1))
            uv.append(np.stack([(y - FLOOR) / 2. + o[0], along / 2. + o[1]], 1))
        c1 = R.point(X, 0 * X)
        inw = c1 - R.point(X, np.full(len(X), float(b)))
        to = np.stack([inw[:, 0], .3 + 0 * X, inw[:, 1]], 1)
        P, col, uv = (np.stack(e, 1) for e in (P, col, uv))
        sheet(s, P, to[:, None], c=col, uv=uv)
        # the ledge on top, back under the next bed
        q = R.point(X, b * np.maximum(back, F + .6))
        e = np.stack([P[:, -1], (P[:, -1] + np.stack([q[:, 0], y1 + .08, q[:, 1]], 1)) / 2 + up3(0, .03, 0), np.stack([q[:, 0], y1 + (.10 if k < len(BEDS) - 2 else -.45), q[:, 1]], 1)], 1)
        d = np.stack([uv[:, -1], uv[:, -1] + [.4, 0], uv[:, -1] + [.8, 0]], 1)
        cc = np.stack([col[:, -1], col[:, -1] * [.92, 1, 1, 1], col[:, -1] * [.6, 1, 1, 1]], 1)
        sheet(s, e, up3(0, 1, 0), c=cc, uv=d)
        for i in np.flatnonzero((D == 0) & (abs(X - MID) < NEAR)):
            if b == HOME and abs(X[i] - MID) < 5.2:
                continue
            spots.append((k, b, X[i], P[i, -1], P[i, -1] - up3(*np.append(inw[i], 0)[[0, 2, 1]]) * .35, unit(to[i] * [1, 0, 1])))


def fewer(s, off):
    v, u, c = (np.concatenate(x) for x in (s.v, s.u, s.c))
    key = np.concatenate([np.round(v * 2000), np.round(u * 1000)], 1).astype(np.int64)
    _, a, t = np.unique(key, axis=0, return_index=True, return_inverse=True)
    v, u, c, t = v[a], u[a], c[a], t.reshape(-1, 3)
    far = np.abs(R.at(v[:, [0, 2]])[0] - MID)[t].min(1) > NEAR
    o = Shape()
    for of, by in ((~far, off), (far, off * 4.5)):
        o.mesh(v, thin.thinner(v, u * .25, c * .3, t[of], by), u, c)
    return o


def rock(p):
    s, spots = Shape(), []
    for b in (-1, 1):
        side(s, b, 61 + b, spots)
    s = fewer(s, .045)
    g = np.random.default_rng(5)
    for i in range(74):                                            # what has fallen down lies at the foot, the big ones first
        b, x = (-1) ** i, MID + g.normal() * 21
        big = .28 + 1.35 * g.random() ** 3 if i > 9 else 1.2 + .7 * g.random()
        o = HALF - 1.0 - 2.6 * g.random() ** 1.4 + .3 * (big > 1)
        q = R.point([x], [b * o])[0]
        if abs(at.road.at([q])[1][0]) < 3.4 and big > .6:
            continue
        t = g.uniform(.66, 1.)
        stone(s, up3(q[0], at.height([q], feet=False)[0], q[1]), np.array([1.25, .78, .95]) * big, 300 + i, 2., lambda a, n, t=t: np.tile([t * (.80 + .2 * max(n[1], 0)), 0, 0, 0], (3, 1)), .28, 22)
    p['stone'].take(s)
    pick = lambda k, n: [spots[i] for i in g.permutation([i for i, e in enumerate(spots) if k(e)])[:n]]
    for i, (k, b, x, m, on, out) in enumerate(pick(lambda e: e[0] < len(BEDS) - 2, 90)):      # weeds and flowers on the ledges, a bush here and there
        turn = np.arctan2(-out[0], out[2]) + g.normal() * .3
        if i % 11 == 3:
            plants.clump(p['@'], plants.BUSH, on, .80, .95 + .5 * g.random(), turn, 3, 700 + i, .42, .86, .6)
        else:
            plants.clump(p['@'], (plants.WEED, plants.FLAT, plants.WEED, plants.DAISY)[i % 4], on, .55, .30 + .22 * g.random(), turn, 2, 700 + i, .42, .88)
    for i, (k, b, x, m, on, out) in enumerate(pick(lambda e: e[0] == len(BEDS) - 2, 170)):    # the turf hangs over the rim
        turn = np.arctan2(-out[0], out[2]) + g.normal() * .3
        plants.clump(p['@'], plants.WEED if i % 3 else plants.FLAT, on - out * .25 * g.random() + up3(0, .02, 0), .8, .34 + .2 * g.random(), turn, 2, 900 + i, .46, .92)
    for i, (k, b, x, m, on, out) in enumerate(pick(lambda e: e[0] in (3, 5, 6), 16)):          # and something green climbs down
        wide, high = 1.2 + g.random(), 1.0 + 1.1 * g.random()
        a = np.cross([0, 1, 0], out)
        plants.climber(p['@'], plants.IVY, lambda t, y: m + a * wide / 2 * t - [0, y, 0] + out * .10, out, wide, high, 40 + i)
    return s


if __name__ == '__main__':
    import sys
    from shapes import Pile
    p = Pile()
    s = rock(p)
    print('ravine', s.count(), {k: v.count() for k, v in p.of.items()})

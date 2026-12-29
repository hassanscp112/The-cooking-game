"""What one finds along the way in the snow land: birches the snow has bent over the way, a rock at the shore with a cave full of icicles, tracks."""
import numpy as np
from scipy import ndimage

import landkit as kit
from landkit import CELL_NEAR, N, NEAR, at, carve, curve, noise, nooks, smin, step, thin_more, unit
from plants import Cards, egg, seg


def tube(line, thick, sides, turn=0.):
    """a round thing along a line (k, 3), thick: its half width at each point. The last point is its tip"""
    line, thick = np.asarray(line, float), np.asarray(thick, float)
    k = len(line)
    d = unit(np.gradient(line, axis=0))
    s = unit(np.cross(d, [.31, .17, .93]))
    r = np.cross(d, s)
    a = np.arange(sides) / sides * 2 * np.pi + turn
    o = np.cos(a)[None, :, None] * s[:, None] + np.sin(a)[None, :, None] * r[:, None]
    v = (line[:, None] + o * thick[:, None, None]).reshape(-1, 3)
    i = np.arange(k * sides).reshape(k, sides)
    j = np.roll(i, -1, 1)
    t = np.concatenate([np.stack([i[:-1], j[:-1], j[1:]], -1).reshape(-1, 3), np.stack([i[:-1], j[1:], i[1:]], -1).reshape(-1, 3)])
    n = o.reshape(-1, 3)
    w = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (w * n[t].mean(1)).sum() < 0:
        t = t[:, ::-1]
    return v, n, t


def together(them):
    """several (v, n, t, c) as one"""
    k, out = 0, [[], [], [], []]
    for v, n, t, c in them:
        out[0].append(v); out[1].append(n); out[2].append(np.asarray(t) + k); out[3].append(c)
        k += len(v)
    return [np.concatenate(x) for x in out]


# ------------------------------------------------------------ birches bent by the snow
def birches(land, near, way, starts, frost):
    """way: the points of the path, starts: for each tree (number of its point, side, how far it leans over, how high, skew). Returns where they stand"""
    g = np.random.default_rng(41)
    d = unit(np.gradient(way, axis=0))
    k = Cards()                                                # frosted twigs hang from them like a curtain
    k.add((0, .02, 0), (.42, 0, 0), (0, -1., 0), frost[0], face=(0, .6, .8), col=(.8, .05, 0, 1), top=(1., .9, 1, 1))
    v, n, uv, c, t = k.got()
    land.shape('hang0', v, n, t, 'frost', c, uv, kind=True)
    k = Cards()
    k.add((0, .02, 0), (.42, 0, 0), (0, -1., 0), frost[1], face=(0, .6, .8), col=(.8, .05, 0, 1), top=(1., .9, 1, 1))
    v, n, uv, c, t = k.got()
    land.shape('hang1', v, n, t, 'frost', c, uv, kind=True)
    places, hangs, much = [], [], [0, 0]
    floor = lambda p: at(near, np.asarray(p, float).reshape(-1, 3)[:, [0, 2]], NEAR)
    for i, (k, root, over, high, skew) in enumerate(starts):
        mid, side = way[k], np.array([-d[k, 1], d[k, 0]])
        sticks = []                                            # (points, half widths, how much snow lies on each)

        def stem(root, over, high, skew, fat, turn, m=13):
            t = np.linspace(0, 1, m)
            off = root + (over - root) * t ** (1 + skew)
            fwd = turn * t ** 1.4 * 2.2 + .30 * noise(np.stack([t * 3, t * 0 + i + root], -1), 1., 90, 2) * np.minimum(t * 4, 1)
            xz = mid + off[:, None] * side + fwd[:, None] * d[k]
            y0 = at(near, xz, NEAR)
            lift = high * np.sin(np.pi * np.clip(t * .94, 0, 1)) ** .66 * (1 + .10 * noise(np.stack([t * 5, t * 0 + i * 3. + high], -1), 1., 91, 2))
            y = np.maximum(np.interp(t, [0, 1], y0[[0, -1]]) + lift, y0 + .02)
            y[0] = y0[0] - .3
            load = np.clip(.85 + 1.1 * noise(np.stack([t * 8, t * 0 + i * 7. + high], -1), 1., 92, 2), .1, 1.6) * step(.05, .25, t) * step(1.01, .8, t)
            line = np.column_stack([xz[:, 0], y, xz[:, 1]])
            sticks.append((line, fat * (1 - t) ** .8 + .044, load))
            return line, t
        line, t = stem(root, over, high, skew, .125, 0.)
        places += [line[0, [0, 2]], line[-1, [0, 2]]]
        if i % 2 == 0:                                         # some have a second, smaller stem
            stem(root - .1, root + (over - root) * .52, high * .62, skew + .2, .08, .55 * (-1) ** (i // 2), 10)
        else:
            stem(root + .15, root + (over - root) * .34, high * .80, skew + .1, .07, -.5, 10)
        stems = list(sticks)
        for line, fat, _ in stems:                             # boughs that droop to both sides under their load
            m = len(line)
            for b in range(9 if m == 13 else 4):
                q = g.uniform(.28, .93) * (m - 1)
                a = int(q)
                p = line[a] + (line[a + 1] - line[a]) * (q - a)
                w = unit(line[a + 1] - line[a])
                out = unit(np.cross(w, [0, 1., 0])) * (1 if b % 2 else -1)
                go = unit(out * g.uniform(.5, 1.) + w * g.uniform(.4, 1.) + np.array([0, .25, 0]))
                long = g.uniform(.7, 1.5) * (1 if m == 13 else .7)
                pts = [p]
                for _ in range(5):
                    pts.append(pts[-1] + go * long / 5)
                    go = unit(go + np.array([0, -.30, 0]))
                pts = np.array(pts)
                if np.abs((pts[:, [0, 2]] - mid) @ side).min() < 1.7 and pts[:, 1].min() < floor(pts).max() + 2.9:
                    continue
                pts[:, 1] = np.maximum(pts[:, 1], floor(pts) + .03)
                sticks.append((pts, np.linspace(.046, .032, 6), g.uniform(.3, .8) * np.array([.2, 1, 1.1, 1., .7, .2])))
                for p_ in pts[1:5]:
                    hangs.append((p_, .55 * long))
            for q in np.linspace(.35, 1, 9 if m == 13 else 5):
                a = min(int(q * (m - 1)), m - 2)
                hangs.append((line[a] + (line[a + 1] - line[a]) * (q * (m - 1) - a), 1.))

        def f(p):
            a, s = np.full(p.shape[:-1], 9.), np.full(p.shape[:-1], 9.)
            for c, r, load in sticks:
                for j in range(len(c) - 1):
                    lo_, hi_ = np.minimum(c[j], c[j + 1]) - .7, np.maximum(c[j], c[j + 1]) + .7
                    near_ = ((p > lo_) & (p < hi_)).all(-1)
                    if not near_.any():
                        continue
                    p_ = p[near_]
                    a[near_] = np.minimum(a[near_], seg(p_, c[j], c[j + 1], r[j], r[j + 1]))
                    if j:
                        u0, u1 = (np.array([0, r[m] + .07 * load[m], 0]) for m in (j, j + 1))
                        k_ = 1. if len(c) > 6 else .6
                        s[near_] = smin(s[near_], seg(p_, c[j] + u0, c[j + 1] + u1, (.125 * load[j] + .012) * k_, (.125 * load[j + 1] + .012) * k_), .05)
            for c, r, _ in stems:                              # the snow lies higher round its foot
                s = smin(s, egg(p, c[0] + [0, .12, 0], np.array([.62, .34, .62])), .12)
            f.snow = s
            return np.minimum(a, s)
        all_ = np.concatenate([s_[0] for s_ in sticks])
        v, n, tr = carve(f, all_.min(0) - .4, all_.max(0) + .5, .062, .0)
        f(v)
        white = (f.snow < .02).astype(float)
        cc = np.stack([np.where(n[:, 1] < -.2, .72, 1.), white, 0 * white, np.clip((v[:, 1] - at(near, v[:, [0, 2]], NEAR)) / 24, 0, 1)], 1)
        lods = []
        for m, off in enumerate((.014, .036)):
            tt, vv, nn, c2 = thin_more(v, n, cc, tr, off)
            lods.append([(vv, nn, tt, 'birch', c2)])
            much[m] += len(tt)
        land.lone('birch%d' % i, all_.mean(0), lods, [16, 170])
    p = np.array([h[0] for h in hangs])
    long = np.array([h[1] for h in hangs]) * g.uniform(.5, 1.1, len(p))
    free = p[:, 1] - floor(p)
    over_way = kit.line_far(p[:, [0, 2]], way)[0] < 1.7
    long = np.minimum(long, free - np.where(over_way, 2.7, .1))
    ok = long > .25
    p, long = p[ok], long[ok]
    pick = g.random(len(p)) < .5
    for i in (0, 1):
        m = pick == bool(i)
        land.crowd('hangs%d' % i, p[m], [['hang%d' % i]], [75], long[m], seed=46 + i, cell=16)
    print('birches', much, len(p), 'twigs')
    return np.array(places)


# ------------------------------------------------------------ the rock at the shore
class Crag:
    def __init__(self, middle, faces):
        self.o = np.array([middle[0], 0., middle[1]])
        f = unit(np.array([faces[0], 0., faces[1]]))
        self.m = np.stack([f, [0, 1., 0], np.cross(f, [0, 1., 0])], 1)      # own directions: out of the cave, up, across

    def own(self, p):
        return (p - self.o) @ self.m

    def world(self, q):
        return q @ self.m.T + self.o

    def rock(self, q):
        """how far a place (in its own directions) lies outside the rock: slabs that were once flat and now all lean the same way, with teeth where they break off"""
        wob = np.stack([noise(q, 8, 101, 2), noise(q, 8, 102, 2), noise(q, 8, 103, 2)], -1) * 1.5
        w = q + wob
        a = -.42                                               # how much they lean
        layer = np.stack([w[..., 0], w[..., 1] * np.cos(a) - w[..., 2] * np.sin(a), w[..., 1] * np.sin(a) + w[..., 2] * np.cos(a)], -1)

        def slab(c, h, turn=0.):
            c = np.array(c, float)
            c = np.array([c[0], c[1] * np.cos(a) - c[2] * np.sin(a), c[1] * np.sin(a) + c[2] * np.cos(a)])
            d = layer - c
            u, v = np.cos(turn), np.sin(turn)
            d = np.stack([d[..., 0] * u - d[..., 2] * v, d[..., 1], d[..., 0] * v + d[..., 2] * u], -1)
            k = np.abs(d) - np.array(h) + .5
            return np.linalg.norm(np.maximum(k, 0), axis=-1) + np.minimum(k.max(-1), 0) - .5
        s = slab((-4.5, 1., 1.), (8., 4.6, 7.6), .12)
        s = smin(s, slab((-6., 4.6, -5.), (5.6, 3.8, 4.4), -.25), .6)
        s = smin(s, slab((-7.5, 6.8, -7.6), (4.2, 3., 3.2), .30), .6)
        s = smin(s, slab((-4.5, 1.2, 10.), (5.2, 2.4, 3.6), .45), .6)
        s = smin(s, slab((-12., 0., 1.), (6., 3.4, 9.), .2), 1.2)
        s = smin(s, slab((4.6, -.3, -9.8), (2.4, 1.9, 2.0), .7), .4)
        s = smin(s, slab((7.4, -.6, -7.0), (1.2, 1.3, 1.5), .2), .4)
        s = smin(s, slab((5.8, -.5, 9.4), (2., 1.4, 2.2), .3), .4)
        # its layers: one stands out, the next is worn back
        l = noise(np.stack([layer[..., 1], layer[..., 1] * 0 + 3, q[..., 2] * .06], -1), 2.1, 104, 3)
        s = s - .50 * step(-.14, .14, l) + .22
        crack = np.abs(noise(np.stack([q[..., 0], q[..., 1] * .25, q[..., 2]], -1), 4.2, 105, 2))
        s = s + .50 * step(.09, .0, crack) * step(1.2, 3.2, q[..., 1]) + .30 * noise(q, 1.6, 106, 3)
        # the cave: a big mouth, a smaller one beside it, a leg of rock between them
        c = q + np.stack([0 * q[..., 0], 1.5 * noise(q, 5., 107, 3), 1.7 * noise(q, 5., 108, 3)], -1)
        egg_ = lambda m, r: (np.sqrt(((c[..., 0] - m[0]) / r[0]) ** 2 + (np.maximum(c[..., 1] - m[1], 0) / r[1]) ** 2 + ((c[..., 2] - m[2]) / r[2]) ** 2) - 1) * min(r)
        hole = np.minimum(egg_((1.4, .3, -.9), (8.4, 4.9, 4.5)), egg_((2.4, .2, 5.6), (6., 2.5, 1.9)))
        return kit.smax(s, -hole, .3)

    def build(self, land, near):
        f = lambda p: self.rock(self.own(p))
        far_ = 17
        lo, hi = self.o - [far_, 1.6, far_], self.o + [far_, 14, far_]
        v, n, t = carve(f, lo, hi, .30, .0)
        ground = np.maximum(at(near, v[:, [0, 2]], NEAR), -.05)
        open_ = nooks(f, v, n, 3.2, 5)
        up = v[:, 1] - ground
        low = step(3., 1.2, v[:, 1]) * step(5.5, 7.5, np.abs(self.own(v)[:, 2]))      # what lies low beside the cave is half drifted over
        white = step(.30, .62, n[:, 1] + .22 * noise(v, .9, 110, 2) + .22 * low) * np.maximum(step(.35, .6, open_), low * step(.1, .3, open_))
        glaze = step(3.0, .8, v[:, 1] + 2.8 * noise(v * [1, .45, 1], 3.4, 111, 3)) * (1 - white) * .95
        c = np.stack([.22 + .78 * open_, white, glaze, np.clip(up / 24, 0, 1)], 1)
        keep = v[t][:, :, 1].max(1) > ground[t].min(1) - .4
        lods = []
        for off in (.07, .28):
            tt, vv, nn, cc = thin_more(v, n, c, t[keep], off)
            lods.append([(vv, nn, tt, 'crag', cc)])
        top = near.copy()                                      # its height over the ground, for the shade
        k = np.round((v[:, [0, 2]] / NEAR + .5) * (N - 1)).astype(int)
        high = np.full((N, N), -99.)
        np.maximum.at(high, (k[:, 1], k[:, 0]), v[:, 1])
        high = ndimage.grey_closing(high, 3)
        top = np.maximum(top, high)
        # ------------ icicles from every edge that hangs over
        g = np.random.default_rng(43)
        q = self.own(v)
        # they hang in rows along the edges that stick out, close together, and hardly anywhere else
        rows = noise(v * [1, .5, 1], 1.5, 115, 2)
        can = np.nonzero((n[:, 1] < -.42) & (v[:, 1] > 1.9) & (q[:, 0] > -4.5) & (np.abs(rows) < .16))[0]
        lip = step(-1, 5, q[can, 0]) + .22
        can = g.choice(can, len(can), False, lip / lip.sum())
        taken, some = np.zeros((0, 3)), []
        for i in can:
            p = v[i]
            if len(taken) and np.linalg.norm(taken - p, axis=1).min() < .15:
                continue
            taken = np.concatenate([taken, p[None]])
            long = min(np.exp(g.normal(-.45, .62)) * (1.3 if q[i, 0] > 3 else .85) * (1.35 - 4 * abs(rows[i])), (p[1] - .2) * g.uniform(.45, .92))
            m = 5
            y = np.array([0, .22, .5, .78, 1.])
            r = (.020 + .052 * long ** .9) * np.array([1.5, .95, .66, .34, .0]) * (1 + .22 * g.normal(size=m))
            root_ = p - n[i] * .10
            line = root_ + np.column_stack([.02 * long * g.normal(size=m), .10 - y * (long + .15), .02 * long * g.normal(size=m)])
            vv, nn, tt = tube(line, np.maximum(r, .005), 5, g.random() * 6)
            some.append((vv, nn, tt, np.column_stack([np.full(len(vv), .55 + .45 * step(-3, 4, q[i, 0])), np.repeat(1 - y, 5), np.full(len(vv), g.random()), np.clip((vv[:, 1]) / 24, 0, 1)])))
            if len(some) >= 230:
                break
        col = []                                               # where two of them have met the ice below: a column
        for u0, w0 in ((5.2, 1.45), (4.95, 1.62), (5.15, 1.80), (4.75, 1.45), (4.8, 1.82), (5.32, 1.63), (1.5, -3.6), (1.72, -3.45), (1.45, -3.35)):
            y = np.linspace(.0, 7., 200)
            s_ = self.rock(np.column_stack([np.full(200, u0), y, np.full(200, w0)]))
            hit = np.nonzero(s_ < 0)[0]
            in_rock = s_[hit[0]:] < 0 if len(hit) else np.zeros(0, bool)
            thick = (np.argmin(in_rock) if not in_rock.all() else len(in_rock)) * (y[1] - y[0])
            col.append((u0, w0, y[hit[0]] + min(1.2, max(.3, thick - .35)) if len(hit) else 0.))
        # ------------ a fall that froze: many ropes of ice down the outside, wider at the foot
        ropes = []
        ys = np.linspace(8.2, -.2, 12)
        for i in range(17):
            w0 = 8.6 + i * .27 + g.normal(0, .08)
            u = np.linspace(9, -6, 160)
            line = []
            for y in ys:
                s = self.rock(np.column_stack([u, np.full(160, y), np.full(160, w0)]))
                hit = np.nonzero(s < .0)[0]
                line.append(u[hit[0]] if len(hit) else -99.)
            line = np.array(line)
            top_ = int(np.argmax(line > -3.))                  # it begins where there is rock to begin on
            line = np.maximum.accumulate(line)       # it never runs back under an edge, it falls
            line = ndimage.gaussian_filter1d(line, .7, mode='nearest') + .10 + .10 * g.random()
            fat = (.11 + .10 * g.random()) * (1 + .9 * step(1.6, 0, ys)) * (1 + .22 * g.normal(size=12))
            starts = 0 if g.random() < .7 else g.integers(1, 5)
            ends = 12 if g.random() < .72 else g.integers(7, 11)
            starts += top_
            if ends - starts < 3:
                continue
            ropes.append((np.column_stack([line, ys, w0 + .25 * noise(np.column_stack([ys, ys * 0 + i]), 3., 112, 2)])[starts:ends], fat[starts:ends]))

        for u0, w0, y0 in col:
            if y0 > 1.5:
                ys_ = np.linspace(y0, -.2, 9)
                q_ = np.linspace(0, 1, 9)
                fat = (.15 + .30 * step(.35, 1., q_) ** 1.5 + .52 * step(.42, .0, q_) ** 1.4) * (1 + .10 * g.normal(size=9)) * g.uniform(.85, 1.2)      # wide where it hangs from the roof, wide where it stands
                ropes.append((np.column_stack([u0 + .06 * g.normal(size=9), ys_, w0 + .06 * g.normal(size=9)]), fat))
                for m in range(4):                         # shorter ones that never reached the ground hang round its head
                    a_, r_ = m * 1.7 + g.normal(0, .3), g.uniform(.45, .95)
                    ue, we = u0 + r_ * np.cos(a_), w0 + r_ * np.sin(a_)
                    up_ = np.linspace(0., 7., 200)
                    s_ = self.rock(np.column_stack([np.full(200, ue), up_, np.full(200, we)]))
                    if not (s_ < 0).any():
                        continue
                    ye, long = up_[np.nonzero(s_ < 0)[0][0]], g.uniform(.5, 1.9)
                    ropes.append((np.column_stack([ue + .03 * g.normal(size=5), ye + .3 - np.linspace(0, 1, 5) * (long + .3), we + .03 * g.normal(size=5)]), np.array([.30, .22, .15, .09, .03]) * g.uniform(.7, 1.1)))

        def ice(p):
            o = self.own(p)
            s = np.full(o.shape[:-1], 9.)
            for line, fat in ropes:
                for a, b, ra, rb in zip(line[:-1], line[1:], fat[:-1], fat[1:]):
                    s = smin(s, seg(o, a, b, ra, rb), .16)
            return s + .035 * noise(np.stack([o[..., 0], o[..., 1] * .35, o[..., 2]], -1), .35, 113, 2)
        pts = self.world(np.concatenate([r[0] for r in ropes]))
        iv, in_, it = carve(ice, pts.min(0) - .7, pts.max(0) + .7, .15, .0)
        ic = np.stack([.35 + .65 * nooks(lambda p: np.minimum(ice(p), f(p)), iv, in_, 1.0, 4), step(0, 8, iv[:, 1]), np.full(len(iv), .5), np.clip(iv[:, 1] / 24, 0, 1)], 1)
        falls = [thin_more(iv, in_, ic, it, off) for off in (.035, .11)]
        pack = [(b, c_, a, d) for a, b, c_, d in falls]
        fine, plain = together(some + [pack[0]]), together([some[m] for m in range(0, len(some), 3)] + [pack[1]])
        for l, (v2, n2, t2, c2) in zip(lods, (fine, plain)):
            l.append((v2, n2, t2, 'icicle', c2))
        land.lone('crag', self.o + [0, 4, 0], lods, [42, 9000])
        print('crag and ice', [[len(x[2]) for x in l] for l in lods], len(some), 'icicles')
        return top


    def darkness(self):
        """how much sky a place on the ground round and in the rock sees"""
        out = np.ones((N, N))
        q = kit.table(NEAR)
        m = np.linalg.norm(q - self.o[[0, 2]], axis=-1) < 24
        p = np.column_stack([q[m][:, 0], np.full(m.sum(), .15), q[m][:, 1]])
        f = lambda p: self.rock(self.own(p))
        out[m] = np.where(f(p) < 0, .1, .10 + .90 * nooks(f, p, np.tile([0, 1., 0], (len(p), 1)), 6., 6) ** 1.3)
        return ndimage.gaussian_filter(out, .8)


# ------------------------------------------------------------ tracks
def tracks(land, near, trails):
    """trails: [(points, metres between two prints, how far left and right, size)]"""
    a = np.array([.5, 1.8, 2.6, 3.7, 4.5, 5.8])
    v = np.column_stack([np.cos(a) * .5, 0 * a, np.sin(a) * .62])
    t = np.array([[0, j + 1, j] for j in range(1, 5)])
    land.shape('print', v, np.tile([0, 1., 0], (6, 1)), t, 'print', np.tile([.9, 0, 0, 1], (6, 1)), kind=True)
    g = np.random.default_rng(44)
    ps, sizes, yaws = [], [], []
    for points, gap, wide, size in trails:
        line = curve(points, gap)
        d = unit(np.gradient(line, axis=0))
        side = np.stack([-d[:, 1], d[:, 0]], 1)
        s = np.where(np.arange(len(line)) % 2, 1., -1.)
        p = line + side * (s * wide)[:, None] + g.normal(0, .03, (len(line), 2))
        ps.append(p); sizes.append(size * g.uniform(.85, 1.2, len(p))); yaws.append(np.arctan2(d[:, 0], d[:, 1]) + g.normal(0, .2, len(p)))
    p, size, yaw = np.concatenate(ps), np.concatenate(sizes), np.concatenate(yaws)
    e = np.array([.25, 0]), np.array([0, .25])
    lean = np.stack([(at(near, p - q, NEAR) - at(near, p + q, NEAR)) / .5 for q in e], 1)
    land.crowd('prints', np.column_stack([p[:, 0], at(near, p, NEAR) + .012, p[:, 1]]), [['print']], [46], size, yaw, lean=lean, seed=45, cell=16)

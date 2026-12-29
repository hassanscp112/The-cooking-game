"""The big single things of the rainforest: ledges the river falls over, a fig whose roots stand over the way like a gate, a bridge of living roots,
and a giant that has fallen and was cut through so that the way goes on."""
import numpy as np

import rainforest_plants as rp
from landkit import CELL_NEAR, N, NEAR, at, carve, curve, line_far, noise, nooks, step, table, thin_more, unit
from plants import Cards
from rainforest_plants import chain, join, sticks, tube

TIERS = [(0., 32.), (9., 38.), (19., 45.)]                     # how far behind the front each ledge stands, and how high its top is
MID = 4.                                                       # z of the falls


def front(q):
    """over 0: behind the front of the lowest ledge. The ledges stand round the pool in a half ring and give way at their ends"""
    x, z = q[..., 0], q[..., 1]
    a = (z - MID) / 26.
    return x - 30. + 13. * a ** 2 + 1.3 * noise(np.stack([z, 0 * z], -1), 13, 81, 2) - 13. * step(.95, 1.55, np.abs(a)) ** 1.5


def _tops(q):
    a = np.abs(q[..., 1] - MID)
    return [h - (3.5 + 2.2 * i) * step(17, 40, a) + .5 * noise(q, 18, 82 + i, 2) for i, (_, h) in enumerate(TIERS)]


def channel(q):
    """1 where the river runs over the ledges"""
    z = q[..., 1]
    mid = np.interp(q[..., 0], [30, 38, 40, 49, 60], [4.6, 5.0, 5.4, 8.0, 7.0])
    half = np.interp(q[..., 0], [30, 38.5, 39.5, 48.5, 49.5, 60], [6.2, 5.0, 3.8, 3.2, 2.6, 2.4])
    return step(half + .5, half - .4, np.abs(z - mid)), mid, half


def steps(q):
    """the ledges as the ground has them: a little under the carved ones, and further back"""
    t = front(q)
    tops = _tops(q)
    h = np.full(t.shape, 21.) + (tops[0] - .55 - 21.) * step(1.6, 2.4, t)
    for i in (1, 2):
        h = h + (tops[i] - tops[i - 1]) * step(TIERS[i][0] + 1.6, TIERS[i][0] + 2.4, t)
    return h - .3 * channel(q)[0]


def mask(q):
    t = front(q)
    return step(38, 28, np.abs(q[..., 1] - MID)) * step(1.2, 1.8, t) * step(96, 62, q[..., 0])


# ------------------------------------------------------------ the ledges: beds of sandstone, one over the other, each broken into blocks
_g = np.random.default_rng(12)
_thick = _g.uniform(.45, 1.75, 60)
_edge = 17.5 + np.concatenate([[0], np.cumsum(_thick)])
_back = _g.uniform(-.85, .80, 60)
_long = _g.uniform(1.7, 4.4, 60)
_push = _g.uniform(-.55, .60, (60, 64))


def ledges(p):
    x, y, z = p[..., 0], p[..., 1], p[..., 2]
    q = np.stack([x, z], -1)
    t = front(q) + .28 * noise(p, 1.7, 84, 2)
    yy = y + 1.1 * noise(q, 26, 85, 2) + .045 * (z - MID) + .07 * noise(p, .9, 86, 2)
    broke = 2.6 * step(.16, .42, noise(np.stack([.2 * x, y * .55, z], -1), 7.5, 89, 2)) * step(4, 8, np.abs(z - MID - 1.5))       # where blocks have come down there is a niche
    k = np.clip(np.searchsorted(_edge, yy) - 1, 0, 58)
    tops = _tops(q)
    ch, _, _ = channel(q)
    ends = 16 * step(27, 38, np.abs(z - MID)) ** 1.5                 # towards its ends the wall runs back into the hill
    out = np.full(x.shape, 9.)
    for dk in (-1, 0, 1):
        j = np.clip(k + dk, 0, 58)
        u = z / _long[j] + j * .37 + 20
        i = np.floor(u).astype(int)
        f = u - i
        push = _push[j, i % 64] + (_push[j, (i + 1) % 64] - _push[j, i % 64]) * step(.90, 1.0, f)
        crack = .16 * np.maximum(1 - np.abs(f - .95) / .05, 0)
        slab = np.maximum(_edge[j] - yy, yy - _edge[j + 1]) + .015
        for d_, top in zip((0., 9., 19.), tops):
            hollow = 1.5 * np.exp(-((y - (top - 7.6)) / 1.5) ** 2) * step(11, 4, np.abs(z - MID - 1.5)) * (d_ == 0)      # behind the fall the water has eaten the softer beds
            face = _back[j] + push + crack + hollow + broke + ends + .30 * step(1.2, 0., top - y) - (t - d_)
            back = (t - d_ - (6.5 if d_ == 19. else 14.)) * .5
            s = np.maximum(np.maximum(face * .8, slab), np.maximum(y - top + .28 * ch, back))
            h = np.clip(.5 + .5 * (out - s) / .10, 0, 1)
            out = out + (s - out) * h - .10 * h * (1 - h)
    return out


def _cliff(land, near, say):
    v, n, t = carve(ledges, (-6, 18.5, -36), (60, 46.2, 44), .34, .045)
    ground = at(near, v[:, [0, 2]], NEAR)
    mids = v[t].mean(1)
    under = mids[:, 1] < at(near, mids[:, [0, 2]], NEAR) - .35
    t = t[~under]
    keep = np.unique(t)
    back = np.zeros(len(v), int)
    back[keep] = np.arange(len(keep))
    v, n, ground, t = v[keep], n[keep], ground[keep], back[t]
    ao = nooks(ledges, v, n, 1.8, 4)
    ch, mid, half = channel(v[:, [0, 2]])
    spray = step(13, 5, np.abs(v[:, 2] - MID - 1.5))
    moss = step(.10, .75, n[:, 1] * .75 + .55 * noise(v, 2.6, 87, 3) + .30 * spray) * (1 - ch * .9)
    litter = step(.75, .95, n[:, 1]) * step(-.05, .35, noise(v, 3.4, 88, 2)) * (1 - ch) * .9
    c = np.stack([.25 + .75 * ao, moss, litter, np.clip((v[:, 1] - ground) / 30., 0, 1)], 1)
    lods = []
    for off in (.10, .21, .40):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        lods.append([(v2, n2, t2, 'cliff', c2)])
    say('cliff', [len(l[0][2]) for l in lods])
    land.lone('cliff', (30., 32., 4.), lods, [30, 100, 9000])
    flat = (n[:, 1] > .85) & (ao > .55)
    return dict(ledge=v[flat], channel=ch[flat])


def _falls(land):
    """sheets of water that feel their way down over the beds: for each step across and down, the furthest the rock has stood out so far"""
    rims = []
    for i, (deep, top) in enumerate(TIERS):
        x_at = 30. + deep
        foot = [22., TIERS[0][1] + .1, TIERS[1][1] + .1][i]
        _, mid, half = channel(np.array([[x_at + 1.0, MID]]))
        cols, rows = [22, 14, 10][i], [18, 12, 13][i]
        zs = mid[0] + np.linspace(-half[0], half[0], cols)
        k = np.linspace(0, 1, rows) ** .9
        xs = np.linspace(x_at - 9, x_at + 2.4, 229)
        wx, wy = np.zeros((rows, cols)), np.zeros((rows, cols))
        fine = np.arange(top + 1.2, foot - .1, -.06)
        for j, z in enumerate(zs):
            p = np.stack(np.meshgrid(xs, fine, [z], indexing='ij'), -1)[:, :, 0]
            hit = ledges(p) < 0
            some = hit.any(0)
            m0 = int(some.argmax())                            # the rim: the highest rock there is
            first = np.where(some, xs[hit.argmax(0)], 99.)[m0:]
            ys = fine[m0:]
            x_ = np.minimum.accumulate(first) - .13 - .035 * (ys[0] - ys)
            wy[:, j] = ys[0] + .05 + (foot - ys[0] - .05) * k
            wx[:, j] = np.interp(-wy[:, j], -ys, x_)
        soft = np.minimum(wx, .25 * np.roll(wx, 1, 1) + .5 * wx + .25 * np.roll(wx, -1, 1))
        soft[:, [0, -1]] = wx[:, [0, -1]]
        v = np.zeros((rows + 1, cols, 3))
        v[1:, :, 0], v[1:, :, 1], v[1:, :, 2] = soft, wy, zs
        v[0, :, 0], v[0, :, 1], v[0, :, 2] = soft[0] + 2.2, wy[0] + .02, zs
        d = np.concatenate([np.zeros((1, cols)), np.cumsum(np.linalg.norm(np.diff(v, axis=0), axis=2), 0)])
        ix = np.arange((rows + 1) * cols).reshape(rows + 1, cols)
        t = np.concatenate([np.stack([ix[:-1, :-1], ix[:-1, 1:], ix[1:, 1:]], -1).reshape(-1, 3), np.stack([ix[:-1, :-1], ix[1:, 1:], ix[1:, :-1]], -1).reshape(-1, 3)])
        gx = np.gradient(v[..., 0], axis=0)
        kick = np.clip(np.abs(gx) * 2.2, 0, 1)                 # where it hits a bed it turns white
        c = np.stack([np.full(d.shape, .2 + .3 * i), kick, np.linspace(0, 1, cols)[None] * np.ones_like(d), np.clip((v[..., 1] - 21) / 30, 0, 1)], -1)
        uv = np.stack([np.broadcast_to(np.linspace(0, 1, cols), d.shape), d], -1)
        n = np.tile([-.9, .3, 0.], (t.max() + 1, 1))
        land.shape('teafall%d' % i, v.reshape(-1, 3), n, t, 'teafall', c.reshape(-1, 4), uv.reshape(-1, 2))
        rims.append((v[-1, :, 0].mean(), foot, mid[0], half[0]))
    return rims


# ------------------------------------------------------------ crowns on something that is no giant
def crown_on(seed, mid, y0, top, wide, r, boxes, limbs=5, cards=6, card=5.):
    """boughs and trays of leaves on a trunk that stands at mid (x, z): from y0 up to top. Two finenesses of wood, three of leaves"""
    g = np.random.default_rng(seed)
    wood, ends = [[], [], []], []
    for i in range(limbs):
        a = i * 2.39996 + g.random()
        st = np.array([mid[0], y0 + (top - y0) * .45 * i / limbs, mid[1]])
        e = np.array([np.cos(a), 0, np.sin(a)])
        end = st + e * wide * g.uniform(.5, .8) + [0, (top - y0) * g.uniform(.35, .6), 0]
        m = st * .55 + end * .45 - [0, .3, 0]
        for q, s in enumerate((6, 5, 3)):
            c = curve([st, m, end], 2.4 + 2 * q)
            v, n, t = tube(c, np.linspace(r * .5, r * .13, len(c)), s)
            wood[q].append((v, n, t, np.tile([.75, .2, 0, 1.], (len(v), 1))))
        ends.append(end)
    ends.append(np.array([mid[0], top, mid[1]]))
    leaf = []
    for share, big in ((1., 1.), (.55, 1.35), (.3, 1.8)):
        k = Cards()
        g2 = np.random.default_rng(seed + 50)
        for h in ends:
            for j in range(max(2, int(round(cards * share)))):
                a, y = j * 2.39996 + g2.random(), g2.uniform(-.35, .8)
                o = np.array([np.cos(a), 0, np.sin(a)]) * np.sqrt(max(1 - y * y, 0))
                p = h + np.array([o[0] * wide * .32, y * wide * .16, o[2] * wide * .32]) * g2.uniform(.5, 1.1)
                out = unit(o * .6 + [0, .9 + .4 * y, 0])
                tilt = unit(out + g2.normal(0, .42, 3))
                e = unit(np.cross(tilt, g2.normal(0, 1, 3)))
                w = np.cross(tilt, e)
                s = card * big * g2.uniform(.75, 1.2) * .5
                k.add(p - w * s, e * s, w * s * 2, boxes[g2.integers(len(boxes))], face=unit(out + [0, .3, 0]), col=(np.clip(.62 + .38 * y, .3, 1), .7, 0, 1))
        v, n, uv, c, t = k.got()
        leaf.append((v, n, t, c, uv))
    return [join(*w) for w in wood], leaf


# ------------------------------------------------------------ the gate of roots
def _gate(land, near, way, way_h, i, say):
    """a strangler fig: the tree it once climbed is long gone, and its roots stand over the way"""
    g = np.random.default_rng(31)
    d = unit(way[i + 2] - way[i - 2])
    e = np.array([-d[1], d[0]])
    o = np.array([way[i, 0], way_h[i], way[i, 1]])
    D3, E3 = np.array([d[0], 0, d[1]]), np.array([e[0], 0, e[1]])
    P = lambda a, y, b: o + D3 * a + E3 * b + np.array([0, y, 0])            # along the way, up, across it
    floor = lambda p: float(at(near, np.array([[p[0], p[2]]]), NEAR)[0])
    s = []
    for side in (-1, 1):
        for k in range(13):                                    # three skirts of them, the outer ones come down from higher up
            ring_ = k % 3
            f = (k + .5) / 13
            a_ = (f - .5) * 2
            top = P(a_ * .85, [7.9, 9.6, 11.8][ring_] + .5 * g.random(), side * (.60 + .28 * (1 - a_ * a_)))
            wide = [2.75, 3.9, 5.2][ring_] + .7 * g.random()
            foot = P(a_ * [2.6, 3.4, 4.1][ring_] + g.normal(0, .12), 0, side * wide)
            foot[1] = floor(foot) - .35
            y1 = [6.1, 7.2, 8.9][ring_]
            m1 = P(a_ * 1.4, y1, side * ([1.95, 2.45, 2.75][ring_] + .22 * g.random()))
            m2 = P(a_ * [2.0, 2.6, 3.2][ring_], 3.4 + .6 * g.random(), side * ([2.62, 3.40, 4.25][ring_] + .35 * g.random()))
            r = g.uniform(.12, .23)
            s.append(chain([top, m1, m2, foot], r * 1.15, [r * 1.15, r * .95, r * .9, r * 1.0, r * 1.7], .45))
            if k % 2 == 0:                                     # some split on their way down
                q = m2 * .6 + m1 * .4
                f2 = P(a_ * 3.1 + .75 * (1 if a_ < .6 else -1), 0, side * (wide + .7))
                f2[1] = floor(f2) - .3
                s.append(chain([q, (q + f2) / 2 + E3 * side * .30 + [0, .35, 0], f2], r * .62, r * .85, .45))
            # on the ground they run on for a bit
            run = foot + (E3 * side * 1.6 + D3 * a_ * 1.2) * g.uniform(.7, 1.3)
            run[1] = floor(run) - .10
            s.append(chain([foot + [0, .35, 0], (foot + run) / 2 + [0, .28, 0], run], r * 1.3, r * .5, .4))
    # the trunk: strands that have grown into each other
    for k in range(9):
        a = k / 9 * 2 * np.pi
        w = lambda y, tw: P(np.cos(a + tw) * (.95 - .03 * y), y, np.sin(a + tw) * (.85 - .03 * y))
        s.append(chain([w(8.6 + 1.1 * abs(np.cos(a)), 0), w(10.4, .1), w(12.4, .25), w(14.6, .45)], .22, [.22, .40, .42, .38], .6))
    s.append(chain([P(0, 10.8, 0), P(0, 14.6, 0)], .28, .7, .8))
    s = np.concatenate(s)

    def f(p):
        b = sticks(p, s, .13, 1.6)
        return b + .02 * noise(p * [1, .35, 1], .45, 91, 2, kind='lump')
    lo, hi = np.minimum(s[:, :3], s[:, 3:6]).min(0) - .5, np.maximum(s[:, :3], s[:, 3:6]).max(0) + .5
    hi[1] = o[1] + 14.2
    v, n, t = carve(f, lo, hi, .085, .008)
    t = t[~(v[t][:, :, 1] > hi[1] - .13).all(1)]
    t = t[v[t][:, :, 1].max(1) > at(near, v[t].mean(1)[:, [0, 2]], NEAR) - .12]
    ao = nooks(f, v, n, 1.0, 4)
    moss = step(.35, .8, .5 * n[:, 1] + .6 * noise(v, .8, 92, 3) + .30 * step(2.4, .1, v[:, 1] - o[1]))
    c = np.stack([.28 + .72 * ao, moss, 0 * ao, np.clip((v[:, 1] - at(near, v[:, [0, 2]], NEAR)) / 30, 0, 1)], 1)
    top = P(0, 14., 0)
    line = np.array([top, top + [.2, 5, .1], top + [.1, 11, .4], top + [0, 17, 0]])
    wood, leaf = crown_on(33, (top[0], top[2]), o[1] + 21, o[1] + 33, 11., 1.0, [rp.CELLS['crown0'], rp.CELLS['crown2']], 6, 7, 5.6)
    lods = []
    for j, (off, sides) in enumerate(((.045, 10), (.09, 8), (.18, 5))):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        tv, tn, tt = tube(line, [1.0, .90, .75, .4], sides)
        tc = np.tile([.9, .25, 0, .9], (len(tv), 1))
        wv, wn, wt, wc = wood[j]
        wc = wc * [1, 1, 1, .95]
        bark = join((v2, n2, t2, c2), (tv, tn, tt, tc), (wv, wn, wt, wc))
        lv, ln, lt, lc, luv = leaf[j]
        lods.append([(*bark[:3], 'figroot', bark[3]), (lv, ln, lt, 'crown_lone', lc, luv)])
    say('gate', [len(l[0][2]) for l in lods])
    land.lone('gate', tuple(o + [0, 6, 0]), lods, [20, 48, 170])
    under = P(0, 0, 0)
    return dict(gate=under, gate_frame=(o, D3, E3), gate_top=(top[0], o[1] + 27, top[2]))


# ------------------------------------------------------------ the bridge of living roots
def _bridge(land, near, way, way_h, i, pool, say):
    """roots that people have led over the river until they grew into a bridge: strands side by side, rails that hang from the trees at its ends"""
    g = np.random.default_rng(51)
    HALF = 8.4
    k = np.arange(-9, 10)
    line = np.column_stack([way[i + k, 0], way_h[i + k], way[i + k, 1]])
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line[:, [0, 2]], axis=0), axis=1))])
    run -= run[9]
    d = unit(np.gradient(line[:, [0, 2]], axis=0))
    e = np.stack([-d[:, 1], d[:, 0]], 1)
    deck_h = lambda s: np.interp(s, run, line[:, 1]) + .10 - .24 * np.cos(np.clip(s / HALF, -1, 1) * np.pi / 2)      # it hangs through a little
    xz = lambda s, b: np.stack([np.interp(s, run, line[:, 0]) + np.interp(s, run, e[:, 0]) * b, np.interp(s, run, line[:, 2]) + np.interp(s, run, e[:, 1]) * b], -1)
    P = lambda s, b, y: np.array([*xz(s, b)[..., :1], deck_h(s) + y, *xz(s, b)[..., 1:]]).ravel()
    floor = lambda p: float(at(near, np.array([[p[0], p[2]]]), NEAR)[0])
    s = []
    for j in range(10):                                        # the deck: strands along it
        b = (j / 9 - .5) * 2 * 1.16
        r = g.uniform(.105, .155) * (1.25 if j in (0, 9) else 1)
        ss = np.linspace(-HALF, HALF, 11)
        off = .10 * np.convolve(g.normal(0, 1, 13), [.25, .5, .25], 'valid')
        pts = [P(s_, b + o_, -r + .05 * g.normal()) for s_, o_ in zip(ss, off)]
        for end in (0, -1):                                    # into the bank, spreading
            q = np.array(P(ss[end] * 1.20, b * 1.9, -.2))
            q[1] = floor(q) - .22
            pts.insert(0, q) if end == 0 else pts.append(q)
        s.append(chain(pts, r, [r * 1.5, r, r * .9, r, r * 1.5], .45))
    trees = []
    for side in (-1, 1):
        ss = np.linspace(-HALF * .98, HALF * .98, 9)
        hang = lambda s_: .92 + .30 * (s_ / HALF) ** 2
        rail = [P(s_, side * (1.36 + .04 * g.normal()), hang(s_)) for s_ in ss]
        # one end goes up into a tree, the other bows down into the bank
        for end, far in ((0, -1), (-1, 1)):
            tree = (side == 1) == (far == 1)
            if tree:
                foot = np.array(P(far * (HALF + 1.5), side * 2.35, 0.))
                foot[1] = floor(foot)
                q = foot + [0, 2.5, 0]
                trees.append((foot, far, side))
            else:
                q = np.array(P(far * (HALF + 1.9), side * 1.75, 0.))
                q[1] = floor(q) - .2
            rail.insert(0, q) if end == 0 else rail.append(q)
        s.append(chain(rail, .085, [.14, .085, .075, .085, .14], .45))
        # risers lean against each other two by two and end at the rail
        m = 11
        for j in range(m):
            f0 = (-1 + 2 * (j + .5) / m) * HALF * .93
            lean = .34 * (1 if j % 2 else -1)
            a, b_ = P(f0 - lean, side * 1.20, -.08), P(f0 + lean, side * 1.36, hang(f0 + lean))
            s.append(chain([a, (np.array(a) + b_) / 2 + [0, 0, 0] + .03 * g.normal(size=3), b_], .05, .035, .4))
    lods_t = []
    for (foot, far, side), seed in zip(trees, (61, 62)):       # the figs the roots come from
        q = foot
        for j in range(8):
            a = j / 8 * 2 * np.pi + .3
            o_ = np.array([np.cos(a), 0, np.sin(a)])
            f_ = q + o_ * g.uniform(1.3, 2.2)
            f_[1] = floor(f_) - .25
            s.append(chain([q + o_ * .30 + [0, 3.4, 0], q + o_ * .45 + [0, 1.5, 0], q + o_ * .85 + [0, .35, 0], f_], .26, [.24, .24, .2, .13], .5))
        s.append(chain([q - [0, .3, 0], q + [0, 6.4, 0]], .52, .42, .8))
        lods_t.append((q, crown_on(seed, (q[0], q[2]), q[1] + 9, q[1] + 17, 6.5, .42, [rp.CELLS['crown1'], rp.CELLS['crown0']], 5, 5, 4.2)))
    s = np.concatenate(s)

    def f(p):
        return sticks(p, s, .075, 1.2) + .012 * noise(p, .3, 93, 2, kind='lump')
    lo, hi = np.minimum(s[:, :3], s[:, 3:6]).min(0) - .5, np.maximum(s[:, :3], s[:, 3:6]).max(0) + .5
    hi[1] = max(q_[0][1] for q_ in lods_t) + 6.
    v, n, t = carve(f, lo, hi, .07, .006)
    t = t[~(v[t][:, :, 1] > hi[1] - .1).all(1)]
    t = t[v[t][:, :, 1].max(1) > at(near, v[t].mean(1)[:, [0, 2]], NEAR) - .10]
    ao = nooks(f, v, n, .7, 4)
    dd, sr, sd = line_far(v[:, [0, 2]], line[:, [0, 2]])
    walked = step(.75, .25, dd) * (np.abs(sr + run[0]) < HALF)
    moss = step(.25, .8, .55 * n[:, 1] + .6 * noise(v, .7, 94, 3) + .1) * (1 - .8 * walked)
    c = np.stack([.25 + .75 * ao, moss, step(.6, .9, n[:, 1]) * walked * step(-.1, .3, noise(v, .6, 95, 2)) * .8, np.clip((v[:, 1] - at(near, v[:, [0, 2]], NEAR)) / 30, 0, 1)], 1)
    lods = []
    for j, off in enumerate((.028, .058, .12)):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        parts, leaves = [(v2, n2, t2, c2)], []
        for q, (wood, leaf) in lods_t:
            tv, tn, tt = tube(q + np.array([[0, 5.7, 0], [.1, 9, 0], [0, 13, .1], [0, 16.5, 0]]), [.44, .38, .3, .15], (8, 6, 4)[j])
            parts += [(tv, tn, tt, np.tile([.9, .3, 0, .4], (len(tv), 1))), (*wood[j][:3], wood[j][3] * [1, 1, 1, .45])]
            leaves.append(leaf[j])
        bark = join(*parts)
        kk = np.cumsum([0] + [len(l[0]) for l in leaves])
        lv, ln, lc, luv = (np.concatenate([l[m] for l in leaves]) for m in (0, 1, 3, 4))
        lt = np.concatenate([l[2] + a for l, a in zip(leaves, kk)])
        lods.append([(*bark[:3], 'figroot', bark[3]), (lv, ln, lt, 'crown_lone', lc, luv)])
    say('bridge', [len(l[0][2]) for l in lods])
    mid = line[9]
    land.lone('bridge', tuple(mid), lods, [16, 40, 160])
    # what one walks on
    q = table(NEAR)
    box = (np.abs(q[..., 0] - mid[0]) < 14) & (np.abs(q[..., 1] - mid[2]) < 14)
    dd, sr, _ = line_far(q[box], line[:, [0, 2]])
    walk = near.copy()
    h = walk[box]
    on = (dd < 1.45) & (np.abs(sr + run[0]) < HALF + .6)
    h[on] = np.maximum(h[on], deck_h((sr + run[0])[on]) + .02)
    walk[box] = h
    return dict(walk=walk, bridge=mid, bridge_d=d[9], bridge_trees=[t_[0] for t_ in trees])


# ------------------------------------------------------------ the giant that fell
def _fallen(land, near, way, way_h, i, say):
    g = np.random.default_rng(71)
    d = unit(way[i + 2] - way[i - 2])
    a = np.deg2rad(63.)                                        # it lies over the way at a slant
    w = np.array([d[0] * np.cos(a) - d[1] * np.sin(a), d[0] * np.sin(a) + d[1] * np.cos(a)])
    o = way[i]
    parts = []
    R = .98
    spans = [(-15.5, -2.45), (2.45, 11.5)]
    axis = lambda s: np.column_stack([o[0] + w[0] * s, np.interp(s, xs, hs), o[1] + w[1] * s])
    xs = np.linspace(-17, 13, 61)
    hs = at(near, np.stack([o[0] + w[0] * xs, o[1] + w[1] * xs], -1), NEAR)
    from scipy import ndimage
    hs = ndimage.gaussian_filter1d(hs, 9, mode='nearest') + R * .62
    rad = lambda s: R * (1.10 - .012 * (s + 15))
    W = np.array([w[0], 0, w[1]])

    def f(p):
        s = (p[..., 0] - o[0]) * w[0] + (p[..., 2] - o[1]) * w[1]
        c = (p[..., 0] - o[0]) * -w[1] + (p[..., 2] - o[1]) * w[0]
        y = p[..., 1] - np.interp(s, xs, hs)
        rho = np.hypot(c, y)
        ang = np.arctan2(c, y)
        rr = rad(s) + .05 * np.sin(ang * 7 + s * .3) * step(-4, -15, s) + .05 * noise(p, .9, 72, 3)
        rr = rr + np.maximum(-11.5 - s, 0) * .16 * (1 + .55 * np.sin(ang * 5 + 1.))       # its foot spreads
        shell = np.maximum(rho - rr, np.where(s < -6, -(rho - rr * .62), -9))             # hollow at that end
        gap = np.maximum(shell, 2.45 - np.abs(s))                                         # sawn through for the way
        rough = .35 * noise(p, .8, 73, 2)
        return np.maximum(gap, np.maximum(-15.5 + rough - s, s - 11.5 - rough))
    lo = np.minimum(axis(np.array([-17.])), axis(np.array([13.])))[0] - 2.4
    hi = np.maximum(axis(np.array([-17.])), axis(np.array([13.])))[0] + 2.4
    v, n, t = carve(f, lo, hi, .085, .008)
    t = t[v[t][:, :, 1].max(1) > at(near, v[t].mean(1)[:, [0, 2]], NEAR) - .1]
    s = (v[:, 0] - o[0]) * w[0] + (v[:, 2] - o[1]) * w[1]
    ao = nooks(f, v, n, 1.0, 4)
    sawn = (np.abs(np.abs(s) - 2.45) < .06) & (np.abs(n @ W) > .8)
    moss = step(.05, .6, .7 * n[:, 1] + .5 * noise(v, 1.0, 74, 3)) * (1 - sawn)
    c = np.stack([.25 + .75 * ao, moss, sawn * 1., np.clip((v[:, 1] - at(near, v[:, [0, 2]], NEAR)) / 30, 0, 1)], 1)
    lods = []
    for off in (.022, .05, .13):
        t2, v2, n2, c2 = thin_more(v, n, c, t, off)
        lods.append([(v2, n2, t2, 'fallen', c2)])
    say('fallen giant', [len(l[0][2]) for l in lods])
    m = axis(np.array([-2.]))[0]
    land.lone('fallen', tuple(m), lods, [16, 40, 140])
    # its rings, where it was sawn through
    k = rp.Leafage()
    for e_ in (-1, 1):
        c_ = axis(np.array([e_ * 2.40]))[0]
        r_ = R * 1.06
        across = np.array([-w[1], 0, w[0]]) * r_
        k.card(c_ - [0, r_, 0], across, (0, 2 * r_, 0), rp.CELLS['rings'], face=-W * e_, col=(.75, 0, 0, 1), top=(1, 0, 0, 1))
    kv, kn, kt, kc, kuv = k.got()
    land.shape('rings', kv, kn, kt, 'lone_leaves', kc, kuv)
    up_ = (n[:, 1] > .8) & (np.abs(s) > 2.9)
    side_ = (np.abs(n[:, 1]) < .35) & (np.abs(n @ W) < .4) & (np.abs(s) > 3)
    return dict(log_top=v[up_], log_side=v[side_], log_side_n=n[side_], log=o)


def build(land, near, way, way_h, gate_i, bridge_i, pool, say, log_i=None):
    rp.sheet()
    out = {}
    out.update(_cliff(land, near, say))
    out['rims'] = _falls(land)
    out.update(_gate(land, near, way, way_h, gate_i, say))
    out.update(_bridge(land, near, way, way_h, bridge_i, pool, say))
    if log_i is not None:
        out.update(_fallen(land, near, way, way_h, log_i, say))
    return out

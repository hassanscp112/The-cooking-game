"""One grown beech of the first forest, as it stands deep in the wood: 30 to 34 m, 94 cm thick, bare for the lowest third.
   python3 beech.py shapes     only the shapes, the pictures stay
   python3 beech.py            writes game/assets/great/trees/: a .glb for each of AGES, with three levels (0 fine, 1 plain, 2 far), beech_bark.png, beech_bark_way.png, beech_leaves.png"""
import sys, os
import numpy as np
from wood import *
import bark, sprays

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../../../game/assets/great/trees'))
SEED, THICK0 = 11, .47                                         # the bark's picture belongs to this one
ROUND = 2 * np.pi * THICK0                                     # so wide is the bark's picture, and it goes from bark.LOW to bark.HIGH


class Age:
    """tall, bare, wide: metres (from, to). thick: radius at breast height. limbs: how many. deep: how often they part. rise: how far a limb climbs. fs: how big a floor of leaves is, and all that
    belongs to it. spray: size of a spray. small: uses the small sprays. gap: length of one piece of a bough. grid: how fine the skin is cut. fat: thicker boughs are one body with the trunk. grow, place: another kind's own way to grow and to carry leaves (oak.py). round_: how wide its picture of bark is. grip: how far its roots reach. more: whatever else its own `grow` wants to know"""
    def __init__(self, seed, tall, bare, wide, thick, limbs, deep, rise, fs, spray, small=False, gap=.34, grid=.04, fat=.085, low=(2, 5), torn=False, levels=((12000, .008), (1200, .029), (170, 9)), roots=True, leaves=(99999, 820, 190), grow=None, place=None, round_=None, grip=1., more=None):
        self.__dict__.update(locals())


GROWN = dict(tall=(30.5, 34.5), bare=(9.6, 12.6), wide=(6.3, 7.7), thick=.47, limbs=(9, 12), deep=2, rise=(5.2, 8.5), fs=1., spray=(.90, 1.30))
AGES = dict(
    beech_0=Age(11, **GROWN), beech_1=Age(23, **GROWN), beech_2=Age(38, **GROWN),
    beech_old=Age(52, (34, 35), (8.6, 9.), (8.8, 9.2), .60, (11, 12), 2, (6.5, 9.5), 1.08, (.95, 1.35), grid=.045, torn=True, levels=((14000, .008), (1500, .034), (190, 9))),
    beech_young=Age(61, (17.5, 18.5), (5., 5.6), (2.6, 2.9), .125, (15, 17), 1, (2.2, 3.8), .66, (.75, 1.05), gap=.24, grid=.02, fat=.045, low=(3, 5), levels=((5000, .006), (520, .020), (90, 9)), leaves=(99999, 420, 90)),
    beech_pole=Age(74, (7.6, 8.4), (1.5, 1.8), (1.25, 1.4), .042, (13, 15), 1, (.7, 1.5), .50, (.50, .66), True, gap=.17, grid=.010, fat=1., low=(1, 3), levels=((1500, .0035), (160, .010), (40, 9)), roots=False, leaves=(99999, 200, 40)),
    beech_sapling=Age(85, (1.9, 2.1), (.35, .45), (.62, .72), .012, (8, 9), 0, (.16, .42), .30, (.36, .50), True, gap=.09, grid=.005, fat=1., low=(0, 1), levels=((260, .0018), (40, .004), (16, 9)), roots=False, leaves=(99999, 30, 8)))
A = None                                                       # the one being made
TALL = BARE = WIDE = THICK = 0.


def measure(age):
    """no two stand alike: each seed has its own height, bare length, width and lean"""
    global TALL, BARE, WIDE, THICK, A, ROUND
    g = np.random.default_rng(age.seed + 1000)
    A = age
    ROUND = age.round_ or 2 * np.pi * THICK0
    TALL, BARE, WIDE, THICK = g.uniform(*age.tall), g.uniform(*age.bare), g.uniform(*age.wide), age.thick


def grow(seed):
    """Limbs leave the trunk steeply from a third of its height, part two or three times and fan out under the sky. Leaves live in thin floors at their ends, with sky between."""
    g = np.random.default_rng(seed)
    fs, gap, kk = A.fs, A.gap, TALL / 33
    torn = []
    s = Skeleton()
    # the trunk: nearly straight, with the slow bends of a tree that looked for light twice; at the top it is one riser among others
    a0, lean = g.random() * 2 * np.pi, g.uniform(.2, .9)
    off = lambda y: np.array([np.cos(a0), np.sin(a0)]) * (lean * (y / kk / 20) ** 1.5 + .17 * np.array([np.sin(y * .37 + seed), np.cos(y * .29 + seed * 2)]) * min(y / kk / 6, 1)) * kk ** .8
    top = TALL * .89
    way = smooth_way([(0, -.6 * max(kk, .35), 0), (.01 * kk, 1.2 * kk, .01 * kk)] + [(off(y)[0], y, off(y)[1]) for y in np.array([4.5, 8, 11, 14, 17, 20, 23, 26, top / kk]) * kk], gap)
    trunk = s.line(way)
    high = way[:, 1]
    on = lambda y: int(np.argmin(np.abs(high - y)))
    fixed = len(trunk)
    mid = lambda y: np.array([np.interp(y, high, way[:, 0]), y, np.interp(y, high, way[:, 2])])
    w1, w2 = g.random(2) * 2 * np.pi
    open_ = (A.more or {}).get('open')                         # a tree at the edge: (how many low limbs, how far they reach). Its open side is +x

    def rim(a, y):
        """how far the crown reaches at this height on this side: narrow where it begins, widest at two thirds, a low dome above"""
        q = np.clip((y - BARE) / (TALL - BARE), 0, 1)
        if open_:
            r = open_[1] * np.interp(y / TALL, [0, .12, .30, .55, .80, .93, 1], [.72, .88, .97, 1., .90, .60, .25])
            t = step(-.35, .45, np.cos(a))
            return (r * t + WIDE * np.interp(q, [0, .2, .42, .62, .80, .93, 1], [.35, .66, .90, 1., .90, .62, .2]) * (1 - t)) * (1 + .12 * np.sin(a * 3 + w2))
        return WIDE * np.interp(q, [0, .2, .42, .62, .80, .93, 1], [.35, .66, .90, 1., .90, .62, .2]) * (1 + .20 * np.sin(a + w1) + .13 * np.sin(a * 3 + w2))
    floors = []                                                # (middle, how wide, which way it leans)

    def arm(k, foot, a, out0, rise0, end_y, deep):
        """one limb from node k to the rim of the crown, its forks with it"""
        e = np.array([np.cos(a), 0, np.sin(a)])
        side = np.cross(UP, e)
        end = mid(end_y) + e * rim(a, end_y) * g.uniform(.80, 1.0)
        d = end - foot
        flat = np.linalg.norm(d[[0, 2]])
        wob = side * g.normal(0, .07, 3)[:, None] * flat
        pts = [foot, foot + d * [.22, .32, .22] + wob[0], foot + d * [.50, .64, .50] + wob[1], foot + d * [.78, .88, .78] + wob[2], end]
        ids = s.line(smooth_way(pts, gap)[1:], k)
        m = len(ids)
        for t in np.arange(.34 if deep else .48, 1.01, .95 * fs / max(m * gap, 1.3 * fs)):      # floors of leaves along its outer half
            c = s.p[ids[min(m - 1, int(t * m))]] + side * g.normal(0, .55 * fs) + UP * g.uniform(-.1, .30) * fs
            floors.append((c, fs * g.uniform(1.0, 1.8) * (.80 + .3 * t), e))
        if deep < A.deep:
            for t in ((.26, .48, .68) if deep == 0 else (.45,)):
                if deep and g.random() < .35:
                    continue
                i = ids[int((t + g.uniform(-.06, .06)) * m)]
                turn = (1 if (t < .4) ^ (flip[0] % 2 == 0) else -1) * g.uniform(.42, .85) / (1 + .4 * deep)
                flip[0] += 1
                arm(i, s.p[i], a + turn, 0, 0, min(end_y + g.uniform(-2.2, 1.8) * kk, TALL - .6 * kk), deep + 1)
    flip = [0]
    n = int(g.integers(*A.limbs))
    for i in range(n):
        q = (i + g.random() * .6) / n
        y = BARE + (top - 3.5 * kk - BARE) * q ** 1.05
        a = i * 2.39996 + g.normal(0, .30) + w1
        k = on(y)
        if A.torn and i == 1:                                  # a limb the storm took: a stump with long splinters
            e = np.array([np.cos(a), 0, np.sin(a)])
            s.line(smooth_way([way[k], way[k] + e * .55 + UP * .5, way[k] + e * 1.05 + UP * 1.25, way[k] + e * 1.35 + UP * 1.9], .2)[1:], k)
            torn.append((len(s.p) - 1, .55))
            continue
        arm(k, way[k], a, 0, 0, min(y + g.uniform(*A.rise) * (1.05 - .45 * q), TALL - g.uniform(.5, 1.6) * kk), 0 if q < .8 else 1)
    if open_:                                                  # towards the light it kept its low limbs: they go out, bow down under their leaves and end where the deer reach
        least = A.more['browse'] + .35
        for i in range(open_[0]):
            q = (i + g.random() * .6) / open_[0]
            y = least + .3 + (TALL * .60 - least) * q ** 1.25
            a = ((i * .618 + .2) % 1 * 2 - 1) * 1.35 + g.normal(0, .08)
            k = on(y)
            e, c = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)]) * g.normal(0, .07)
            far = rim(a, y) * g.uniform(.82, 1.08)
            end = max(least + .2 * g.random(), y - far * (np.interp(q, [0, .45, 1], [.34, .20, -.30]) + g.normal(0, .07)))      # the higher, the less it bows
            b = [way[k], way[k] + e * far * .25 + UP * far * .10 + c * far * .5, way[k] + e * far * .52 + UP * far * .13 + c * far, way[k] + e * far * .78 + UP * (.5 * (end - y) + far * .05) + c * far * .6, way[k] + e * far + UP * (end - y)]
            ids = s.line(smooth_way(b, gap)[1:], k)
            for t in np.arange(.30, 1.01, .95 * fs / far):
                z = s.p[ids[min(len(ids) - 1, int(t * len(ids)))]]
                floors.append((z + c * g.normal(0, 5.) + UP * g.uniform(-.45, .55) * fs, fs * g.uniform(1.0, 1.7) * (.80 + .3 * t), e))
                if t > .6 and z[1] > least + .5 * fs:          # twigs that hang from it like a curtain
                    floors.append((z + e * .25 * fs - UP * g.uniform(.65, 1.25) * fs, fs * g.uniform(.8, 1.2), e))
            for t, o in ((.24, 1), (.42, -1), (.60, 1), (.76, -1)):
                o *= 1 if i % 2 else -1
                j = ids[int(t * len(ids))]
                b_, long = a + o * g.uniform(.55, .95), far * (1 - t) * g.uniform(.75, 1.05)
                e_, p0 = np.array([np.cos(b_), 0, np.sin(b_)]), s.p[j]
                low = max(least, p0[1] - long * g.uniform(.12, .50)) - p0[1]
                s_ = s.line(smooth_way([p0, p0 + e_ * long * .4 + UP * (.06 * long + .2 * low), p0 + e_ * long * .75 + UP * (.05 * long + .6 * low), p0 + e_ * long + UP * low], gap)[1:], j)
                for t_ in np.arange(.45, 1.01, .95 * fs / max(long, .95 * fs)):
                    floors.append((s.p[s_[min(len(s_) - 1, int(t_ * len(s_)))]] + UP * g.uniform(-.55, .45) * fs, fs * g.uniform(.9, 1.5), e_))
    for a in g.random() * 6 + np.array([0, 2.2, 4.1]):
        floors.append((way[-1] + np.array([np.cos(a) * .9, g.uniform(-.5, .5), np.sin(a) * .9]) * fs, 1.3 * fs, np.array([np.cos(a), 0, np.sin(a)])))
    # air only in thin floors, none close over another
    kept = []
    for i in g.permutation(len(floors)):
        c, r, e = floors[i]
        if all(np.linalg.norm((c - o)[[0, 2]]) > .56 * (r + z) or abs(c[1] - o[1]) > (.68 if open_ else .85) * fs for o, z, _ in kept):
            kept.append((c, r, e))
    p = []
    for c, r, e in kept:
        m = int(17 * (r / fs) ** 2 * min(1, fs / .5))
        a, k = g.random(m) * 2 * np.pi, np.sqrt(g.random(m)) * r
        d = np.stack([np.cos(a) * k, g.normal(0, .07 * fs, m), np.sin(a) * k], 1)
        d[:, 1] -= (d @ e) * .16 + .05 * k * k / fs                  # hangs a little outwards and at its rim
        p.append(c + d)
    p = np.vstack(p)
    if open_:
        p[:, 1] = np.maximum(p[:, 1], A.more['browse'] + .12)
    print('limbs', n, 'floors', len(kept), 'of', len(floors), 'free places', len(p))
    s.fill(p, gap=gap, lift=.0, first=on(BARE - .5 * kk), near=.85 * gap, seed=seed, reach=2.2 * fs)
    # a few thin boughs that live in the shade below the crown, flat as a hand
    for _ in range(int(g.integers(*A.low))):
        y, a, long = g.uniform(.58, .95) * BARE, g.random() * 2 * np.pi, g.uniform(1.2, 2.9) * fs
        e = np.array([np.cos(a), 0, np.sin(a)])
        k = on(y)
        c = np.cross(UP, e)
        ids = s.line(smooth_way([way[k], way[k] + e * long * .4 + UP * long * .16, way[k] + e * long * .75 + UP * long * .17 + c * .05 * long, way[k] + e * long + UP * long * .08 + c * .03 * long], .3 * fs)[1:], k)
        for j in range(3, len(ids), 1):
            b = s.p[ids[j]]
            o = (-1) ** j
            s.line([b + (e * .62 + c * o * .72) * .32 * fs * (1 + t) + UP * .02 * fs for t in range(2)], ids[j])
    s.finish(2, fixed)
    t = np.interp(high / TALL * 33, [-.6, .0, .5, 1.3, 4, 8, 12, 17, 22, 27, 31], np.array([.98, .68, .55, .47, .435, .40, .365, .27, .17, .08, .03]) * THICK / .47)
    s.thickness(on(BARE), .72 * THICK, tip=.006 * min(1, fs / .66) ** 1.5)
    for c in range(fixed):                                     # a trunk gets thinner slowly, whatever leaves it
        s.r[c] = t[c]
    for c in range(fixed, len(s.p)):
        s.r[c] = min(s.r[c] * (1 + .45 * step(.015, .05, s.r[c]) * (fs > .6)), s.r[s.up[c]] * .80 if s.up[c] < fixed else s.r[s.up[c]])
    for i, _ in torn:                                          # a stump stays as thick as the limb was
        k, n = i, 0
        while k >= fixed:
            s.r[k] = .150 + .006 * n
            k, n = s.up[k], n + 1
    return s, way, t, fixed, [(s.p[i], z) for i, z in torn]


def dead(seed):
    """a standing dead trunk: the crown broke off years ago, a few stumps of limbs are left, the bark falls off in sheets"""
    g = np.random.default_rng(seed)
    s = Skeleton()
    way = smooth_way([(0, -.6, 0), (.02, 1.2, 0), (.10, 4, .06), (.06, 8, .16), (-.04, 11, .2), (-.02, BARE, .24)], .34)
    fixed = len(s.line(way))
    torn = [(way[-1], 1.5)]
    t = np.interp(way[:, 1], [-.6, .0, .5, 1.3, 4, 8, 12, 14], np.array([.98, .68, .55, .47, .435, .40, .36, .34]) * THICK / .47)
    rr = list(t)
    for y, long in ((6.6, .35), (8.9, 1.0), (10.9, .55)):
        a = y * 2.6 + seed
        e = np.array([np.cos(a), 0, np.sin(a)])
        k = int(np.argmin(np.abs(way[:, 1] - y)))
        c = np.cross(UP, e) * g.normal(0, .2)
        ids = s.line(smooth_way([way[k], way[k] + e * .36 + UP * .22, way[k] + e * (.36 + long * .5) + UP * (.2 + long * .42) + c * .3, way[k] + e * (.36 + long) + UP * (.2 + long * .62) + c], .2)[1:], k)
        r0 = g.uniform(.12, .17)
        rr += list(np.linspace(r0, r0 * .86, len(ids)))
        torn.append((s.p[ids[-1]], .45))
    s.finish(0, fixed)
    s.power = 0
    s.r = np.array(rr)
    return s, way, t, fixed, torn


def splinters(torn, s, way, seed):
    """where wood broke it stands up in long points, one side higher than the other"""
    g = np.random.default_rng(seed + 5)
    out = []
    for p, z in torn:
        i = int(np.argmin(np.linalg.norm(s.p - p, axis=1)))
        d, r = unit(s.p[i] - s.p[s.up[i]]), s.r[i]
        e = unit(np.cross(d, [.2, .3, .9]))
        f = np.cross(d, e)
        high = g.random() * 2 * np.pi
        n = 9 if r > .2 else 6
        for j in range(n):
            a = (j + g.random() * .6) / n * 2 * np.pi
            o = e * np.cos(a) + f * np.sin(a)
            k = r * g.uniform(.50, .74)
            long = (r + .05) * (1.1 + 3.0 * (.5 + .5 * np.cos(a - high)) * g.uniform(.5, 1.3))
            q = np.array([p - d * r * 1.1 + o * k, p + o * k, p + d * long * .55 + o * k * .98, p + d * long + o * k * 1.03])
            out.append((q, np.array([.42, .38, .22, .04]) * r, .015))
    return out


def roots(seed):
    """roots that grip the ground: strong and weak ones in turn, no two alike, narrow and high where they leave the trunk. The strong ones part into two"""
    g = np.random.default_rng(seed + 50)
    out, ways = [], []
    if not A.roots:
        return out, ways
    z = THICK / .47
    n = 9
    gaps = g.uniform(.6, 1.4, n)
    at = np.cumsum(gaps) / gaps.sum() * 2 * np.pi + g.random() * 6
    for i, a in enumerate(at):
        e = np.array([np.cos(a), 0, np.sin(a)])
        room = min(at[i] - at[i - 1] if i else at[0] - at[-1] + 2 * np.pi, at[(i + 1) % n] - a if i < n - 1 else at[0] - a + 2 * np.pi)      # to its nearer neighbour
        c = np.cross(UP, e) * np.clip(g.normal(0, .5), -.8, .8) * min(1, room / .7)
        big = (1.16 if i % 2 else .74) * g.uniform(.86, 1.14)
        k = lambda far, high, off: e * far + c * off + UP * (high + .035 * g.normal())
        p = smooth_way([k(.12, 1.15 * big, 0), k(.38, .60 * big, 0), k(.68, .25 * big, .04), k(.98 * big + .1, .10, .20), k(1.32 * big + .1, .035, .42), k(1.68 * big + .1, -.10, .60), k(2.1 * big + .1, -.46, .8)], .10)
        r = np.interp(np.linspace(0, 1, len(p)), [0, .22, .38, .55, .75, 1], np.array([.13, .185, .150, .105, .066, .03]) * big ** .7)
        r *= 1 + .10 * np.sin(np.arange(len(p)) * .55 + a * 5) * step(.3, .6, np.linspace(0, 1, len(p)))
        out.append((p - UP * .035, r, .38))
        ways.append((a, big))
        if big > 1. and room > .62:
            m = int(len(p) * .46)
            o = np.cross(UP, e) * (1 if g.random() < .5 else -1)
            q = smooth_way([p[m - 2], p[m] + e * .17 + o * .10, p[m] + e * .45 + o * .30 - UP * .05, p[m] + e * .74 + o * .40 - UP * .16, p[m] + e * 1.0 + o * .46 - UP * .46], .10)
            out.append((q, np.linspace(r[m] * .80, .028, len(q)), .07))
    return [(p * [z * A.grip, z, z * A.grip] - UP * (A.more or {}).get('sink', 0), r * z, b * z) for p, r, b in out], ways


def place(s, way, fixed, g):
    """flat sprays at the ends of the boughs, in floors over each other, tips hanging a little"""
    inside = np.stack([np.interp(s.p[:, 1], way[:, 1], way[:, 0]), np.full(len(s.p), 0), np.interp(s.p[:, 1], way[:, 1], way[:, 2])], 1)
    at, along, nose, size, kind = [], [], [], [], []
    for i in range(fixed, len(s.p)):
        if s.r[i] > .014 * min(1, A.fs / .7):
            continue
        d = unit(s.p[i] - s.p[s.up[i]])
        out = s.p[i] - inside[i]
        out[1] = 0
        q = np.clip((s.p[i, 1] - BARE) / (TALL - BARE), 0, 1)
        end = not s.kids[i]
        if not end and i % 5 > 2:
            continue
        for j in range((1 if i % 5 < 3 else 2) if end else 1):
            turn = (.25, -.75)[j] + g.normal(0, .25) if end else (1 if i % 2 else -1) * g.uniform(.6, 1.15)
            w = np.array([d[0], 0, d[2]]) + unit(out) * .35
            w = unit(w)
            w = w * np.cos(turn) + np.cross(UP, w) * np.sin(turn)
            rise = np.clip(.15 * d[1] + g.normal(-.02, .10) + .22 * step(.85, 1., q), -.4, .6)
            w = unit(w + UP * rise)
            roll = g.normal(0, .20)
            e = unit(np.cross(w, UP))
            f = np.cross(e, w)
            at.append(s.p[i] - w * .10 * A.fs + UP * g.normal(0, .05) * A.fs)
            along.append(w); nose.append(unit(f * np.cos(roll) + e * np.sin(roll)))
            size.append(g.uniform(*A.spray) * (1. if end else .85)); kind.append(sprays.MANY + g.integers(sprays.SMALL) if A.small else g.integers(sprays.MANY))
    return at, along, nose, size, kind


def build(age):
    measure(age)
    seed = age.seed
    z = THICK / .47
    s, way, thick, fixed, torn = (age.grow or (dead if age.deep < 0 else grow))(seed)
    chains = s.chains()
    root, ways = roots(seed)
    room = Room(seed + 9)
    body, thin = [(way, np.maximum(thick, A.grid * 1.1), .1 * z)] + root, []
    for c in chains:
        if c[0] == 0:
            continue
        r = s.r[c].copy()
        r[0] = r[1]
        p = s.p[c]
        fat = r > A.fat
        k = len(r) if fat.all() else int(np.argmin(fat))       # so far it is part of the one body
        if k > 2:
            q = r[:k].copy()
            q[:3] *= [1.28, 1.14, 1.05]                        # a collar where it leaves
            body.append((p[:k], q, .55 * r[1] + .03 * z))
            if k < len(r):
                thin.append((p[k - 2:], r[k - 2:]))
        else:
            thin.append((p, r))
    m_ = A.more or {}
    body += getattr(s, 'body', [])                             # earth between roots, an old stool
    spikes = splinters(torn, s, way, seed)
    v, t = carve(body, A.grid, m_['away'], spikes + getattr(s, 'spikes', [])) if 'away' in m_ else carve(body + spikes, A.grid)
    top = lambda y: np.stack([np.interp(y, way[:, 1], way[:, i]) for i in (0, 2)], 1)
    off = v[:, [0, 2]] - top(v[:, 1])
    a, rad = np.arctan2(off[:, 1], off[:, 0]), np.linalg.norm(off, axis=1)
    n = faces_out(v, t)
    # the strong roots go on as ribs up the trunk; and no trunk is a pipe
    rib = .55 if not ways else sum(b * np.exp(-((a - w + np.pi) % (2 * np.pi) - np.pi) ** 2 / .05) for w, b in ways)
    is_trunk = step(1.5, .8, rad / min(z, 1.2))
    much = z * is_trunk * step(.1, 1.0, v[:, 1]) * .060 * np.exp(-np.clip(v[:, 1] - .7, 0, 99) / 1.9) * (rib - .55)
    much += z * is_trunk * .016 * room(v * [1, .30, 1], .9) + z * .010 * room(v * [1, .5, 1], .35) * step(.05, .2, rad)
    marks = bark.scars(SEED)                                   # all beeches share one picture of bark
    u_, h_ = a / (2 * np.pi), v[:, 1]
    low = step(13.5, 12, h_) * is_trunk
    if THICK > .4 and not age.grow:
        much += low * bark.swell(marks, u_, h_, ROUND)
    if 'flute' in m_:                                          # folded like a muscle: deep at the foot, gone where the crown begins. The bark's picture has its dark lines in the same folds
        r_ = np.interp(h_, way[:, 1], thick)
        much -= step(1.9, 1.35, rad / r_) * step(.06, .50, h_ * .17 / min(THICK, .25)) * step(1.25, .55, h_ / m_['trunk']) * (1 - bark.folds(u_, h_)) * m_['flute'] * np.minimum(r_, THICK * 1.3)
    if 'swell' in m_:
        much = m_['swell'](much, v, room)
    v = v + n * much[:, None]
    wood = {}
    for i, (many, _) in enumerate(A.levels):
        wood[i] = plainer(v, t, many)
        print('   skin', i, len(wood[i][1]), 'wanted', many)
    print('body', len(t), 'boughs', len(thin), 'nodes', len(s.p), 'power %.2f' % s.power)

    g = np.random.default_rng(seed + 20)
    if age.deep < 0:
        return s, way, thick, wood, thin, None, Shade(np.zeros((1, 3)), np.zeros(1)), marks, torn
    at, along, nose, size, kind = (age.place or place)(s, way, fixed, g)
    at, along, nose, size, kind = map(np.array, (at, along, nose, size, kind))
    print('sprays', len(at))
    shade = Shade(np.vstack([at + along * size[:, None] * .5]), size ** 2 * .30)
    # deep in the crown it is too dark for leaves: there one sees the bare limbs
    sky = shade.sky(at + along * size[:, None] * .5)
    k = (sky > .05 + .05 * g.random(len(at))) | (at[:, 1] < BARE + .3)
    at, along, nose, size, kind = at[k], along[k], nose[k], size[k], kind[k]
    print('in the light', len(at))
    return s, way, thick, wood, thin, (at, along, nose, size, kind), shade, marks, torn


def far_wood(s, way, thick):
    k = np.unique(np.r_[np.searchsorted(way[:, 1], [-.3, .25, 1.0, 3 * TALL / 33]), np.linspace(len(way) * .2, len(way) - 1, 6).astype(int)])
    v, _, _, t = tube(way[k], thick[k], 7)
    limbs = sorted([c for c in s.chains() if c[0] > 0 and s.r[c[1]] > .1 * THICK], key=lambda c: -s.r[c[1]] * len(c))[:11]
    out = []
    for c in limbs:
        j = np.unique(np.linspace(0, len(c) - 1, 4).astype(int))
        r = s.r[c][j].copy()
        r[0] = s.r[c[1]]
        out.append((s.p[c][j], r))
    return (v, t), out, 0.


def wood_part(s, way, thick, body, thin, shade, torn, sides, least):
    """bark coordinates: across in parts of the picture's width, along in metres from its lowest edge"""
    v, t = body
    n = faces_out(v, t)
    fixed = len(way)
    # which bough each triangle belongs to: the trunk with its roots, or a limb
    lines = [(np.arange(fixed), 0)]
    seg_a, seg_b, own, base, start = [], [], [], [], []
    for c in s.chains():
        if c[0] == 0:
            a, b = way[:-1], way[1:]
            k = 0
        else:
            a, b = s.p[c[:-1]], s.p[c[1:]]
            k = len(lines)
            lines.append((c, k))
        long = np.linalg.norm(b - a, axis=1)
        seg_a.append(a); seg_b.append(b); own.append(np.full(len(a), k)); start.append(np.cumsum(long) - long)
        base.append(np.stack([s.r[c[:-1]] if k else thick[:-1], s.r[c[1:]] if k else thick[1:]], 1))
    a, b, own, start, rr = map(np.concatenate, (seg_a, seg_b, own, start, base))
    big = rr[:, 0] > min(.05, A.fat * .6)
    big |= own == 0
    a, b, own, start, rr = a[big], b[big], own[big], start[big], rr[big]
    mid = v[t].mean(1)
    _, near = cKDTree((a + b) / 2).query(mid, min(24, len(a)))
    ab = b - a

    def dist(p, j):
        w = p[:, None] - a[j]
        k = np.clip((w * ab[j]).sum(-1) / (ab[j] ** 2).sum(-1), 0, 1)
        return np.linalg.norm(w - ab[j] * k[..., None], axis=-1) - rr[j, 0], k
    d, _ = dist(mid, near)
    seg = near[np.arange(len(t)), d.argmin(1)]
    o = own[seg]
    o[(mid[:, 1] < (A.more or {}).get('trunk', BARE - 1.5 if A.deep >= 0 else 6.4)) | (np.linalg.norm(mid[:, [0, 2]] - np.stack([np.interp(mid[:, 1], way[:, 1], way[:, i]) for i in (0, 2)], 1), axis=1) < np.interp(mid[:, 1], way[:, 1], thick) * 1.12)] = 0
    # every triangle on its own first, then those alike are put together again
    c = t.ravel()
    p, no, oo, sg = v[c], n[c], np.repeat(o, 3), np.repeat(seg, 3)
    uv = np.zeros((len(c), 2))
    tr = oo == 0
    ax = np.stack([np.interp(p[:, 1], way[:, 1], way[:, i]) for i in (0, 2)], 1)
    off = p[:, [0, 2]] - ax
    rad = np.linalg.norm(off, axis=1)
    r0 = np.interp(p[:, 1], way[:, 1], thick)
    uv[tr, 0] = (np.arctan2(off[:, 1], off[:, 0]) / (2 * np.pi))[tr]
    uv[tr, 1] = (p[:, 1] - np.clip(rad - r0 * 1.15, 0, 9) * .55 * step(3, 2, p[:, 1]) * (THICK > .1))[tr]
    li = ~tr
    w = p[li] - a[sg[li]]
    dd = unit(ab[sg[li]])
    e = unit(np.cross(dd, [.0, .25, 1.]))
    f = np.cross(dd, e)
    al = (w * dd).sum(1)
    uv[li, 0] = np.arctan2((w * f).sum(1), (w * e).sum(1)) / (2 * np.pi)
    uv[li, 1] = start[sg[li]] + al + 100. * oo[li]
    u = uv[:, 0].reshape(-1, 3)
    u += np.round(u[:, :1] - u)                                # no triangle runs backwards round the trunk
    uv[:, 0] = u.ravel()
    wide = 2 * np.pi * THICK / ROUND                           # the picture goes round a whole number of times, or a seam runs up the trunk
    wide = np.where(tr, 1. if THICK > .3 and wide < 1.5 else round(wide) if wide > .6 else max(2 * np.pi * THICK, .12) / ROUND, np.maximum(2 * np.pi * rr[sg, 0], .12) / ROUND)
    if (A.more or {}).get('stems'):
        wide[np.array([k > 0 and s.p[c[1], 1] < BARE * .3 and s.r[c[1:]].max() > .5 * THICK for c, k in lines])[oo]] = 1.
    wide = wide.reshape(-1, 3).mean(1).repeat(3)
    uv[:, 0] *= wide
    VV, NN, UU, TT, young = [p], [no], [uv], [np.arange(len(p)).reshape(-1, 3)], [np.zeros(len(p), bool)]
    off_ = len(p)
    for k, (q, r) in enumerate(thin):
        if r[0] < least:
            continue
        r = np.maximum(r, .005)
        far = len(r) if sides > 4 else max(2, int((r > least * .5).sum()))
        q, r = q[:far], r[:far]
        if len(q) > 4:
            pick = np.unique(np.r_[np.arange(0, len(q), 7 if sides == 3 else 2 if r[0] > .03 or r[0] < .016 and sides > 4 and (A.more or {}).get('skin') else 3), len(q) - 1])
            q, r = q[pick], r[pick]
        if len(q) < 2:
            continue
        pv, pn, pu, pt = tube(q, r, max(3, sides - (r[0] < .05) - 2 * (r[0] < .03)))
        pu = np.stack([pu[:, 0] * max(2 * np.pi * r[0], .1) / ROUND, pu[:, 1] + k * 7.3], 1)
        VV.append(pv); NN.append(pn); UU.append(pu); TT.append(pt + off_)
        young.append(np.full(len(pv), r[0] < (A.more or {}).get('twig', 0)))
        off_ += len(pv)
    p, no, uv, t = map(np.vstack, (VV, NN, UU, TT))
    # boughs take their bark from the trunk between 4 and 12 m, there and back again
    white = (A.more or {}).get('white')                        # a birch: its trunk stays white to its top, so above this height the picture goes back down again. Above it lies the brown bark of twigs
    top_ = 99 if white else bark.HIGH - .5
    hi = np.r_[oo == 0, np.zeros(len(p) - len(oo), bool)] & (p[:, 1] < top_)
    if (A.more or {}).get('stems'):                            # several trunks: each has its own old bark below and its young one above
        up = np.array([k == 0 or s.p[c[1], 1] < BARE * .3 for c, k in lines])
        up = np.r_[up[oo], np.zeros(len(p) - len(oo), bool)] & (p[:, 1] < top_)
        uv[up, 1] = p[up, 1]
        hi |= up
    x = uv[~hi, 1] % 15.
    uv[~hi, 1] = 4.2 + np.abs(x - 7.5)
    if white:
        uv[hi, 1] = white - np.abs(white - uv[hi, 1])
        young = np.concatenate(young)
        uv[young, 1] = white + .35 + np.abs(uv[young, 1] % 3.4 - 1.7)
    uv[:, 1] = (bark.HIGH - uv[:, 1]) / (bark.HIGH - bark.LOW)
    sky = shade.sky(p + no * .25)
    sky *= .62 + .38 * step(-.9, .5, no[:, 1])
    sway = np.clip(np.linalg.norm(p[:, [0, 2]], axis=1) / 7, 0, 1) * step(.25 * TALL, .6 * TALL, p[:, 1]) * .8
    raw = np.zeros(len(p))                                     # where there is wood and no bark
    for q, z in torn:
        raw = np.maximum(raw, step(z, z * .75, np.linalg.norm((p - q) * [1, .9, 1], axis=1) + .12 * Room(3)(p * [1, .35, 1], .25)))
    m_ = A.more or {}
    if 'raw' in m_:
        raw = np.maximum(raw, m_['raw'](p, no, Room))
    elif A.deep < 0:                                           # dead: the bark comes off in sheets, most of it higher up
        raw = np.maximum(raw, step(-.06, .06, Room(8)(p * [1, .38, 1], 1.3) * .8 + .25 * Room(9)(p * [1, .5, 1], .4) + np.interp(p[:, 1], [0, 2, 7, 13], [-.9, -.35, .1, .5])))
    what = np.zeros(len(p))                                    # .0 wood and bark, up to .7 earth, 1 a cut across the rings
    if 'earth' in m_:                                          # all that is no root and no trunk
        q = np.vstack([smooth_way(s.p[c], .08) for c in s.chains() if len(c) > 2])
        w = np.concatenate([np.interp(np.linspace(0, 1, len(smooth_way(s.p[c], .08))), np.linspace(0, 1, len(c)), np.r_[s.r[c[1]], s.r[c[1:]]] if c[0] else s.r[c]) for c in s.chains() if len(c) > 2])
        d, j = cKDTree(q).query(p, 6)
        what = .7 * step(.015, .07, (d - w[j]).min(1)) * m_['earth'](p)
    if 'face' in m_:                                           # of a cut each triangle has its own flat side, and its places are metres from the heart
        q = p[t]
        flat = unit(np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0]))
        cut = m_['face'](q.mean(1), flat)
        k = np.unique(t[cut])
        fresh = np.full(len(p), -1)
        fresh[k] = len(p) + np.arange(len(k))
        ax = np.stack([np.interp(p[k, 1], way[:, 1], way[:, i]) for i in (0, 2)], 1)
        f = np.zeros((len(p), 3))
        for i in range(3):
            np.add.at(f, t[cut][:, i], flat[cut])
        t = t.copy()
        t[cut] = fresh[t[cut]]
        p, no, uv, sky, raw, sway, what = (np.concatenate([x, y]) for x, y in ((p, p[k]), (no, unit(f[k])), (uv, p[k][:, [0, 2]] - ax), (sky, sky[k]), (raw, raw[k] * 0), (sway, sway[k]), (what, what[k] * 0 + 1)))
    if 'after' in m_:
        p, no, sky = m_['after'](p, no, sky)
    col = np.stack([sky, what, raw, sway], 1)
    key = np.round(np.hstack([p * 2000, no * 50, uv * 4000])).astype(np.int64)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return p[first], no[first], uv[first], col[first], back.ravel()[t]


def settle(at, along, size, wood):
    """In a plainer tree many a spray has lost its twig. Whatever then hangs in the free air is let in to the nearest wood or to a spray that holds on to it. wood: points along all that is drawn"""
    at = at.copy()
    far = lambda i: at[i] + along[i] * size[i] * np.linspace(.0, .9, 5)[:, None]
    near = cKDTree(wood).query(at)
    d, to = near[0], wood[near[1]]
    todo = np.ones(len(at), bool)
    moved = []
    while todo.any():
        i = np.nonzero(todo)[0][d[todo].argmin()]
        room = (A.more or {}).get('hold', .30) * size[i]
        if d[i] > room:
            at[i] += (to[i] - at[i]) * (1 - room / d[i])
            moved.append(d[i] - room)
        todo[i] = False
        for q in far(i):
            e = np.linalg.norm(at - q, axis=1)
            k = todo & (e < d)
            d[k], to[k] = e[k], q
    print('   let in', len(moved), 'of', len(at), 'at most %.2f m' % max(moved + [0]))
    return at


def leaf_part(leaves, shade, many, seed=3, wood=None):
    """many: no more than so many sprays. Fewer are bigger, so that the crown stays as full"""
    at, along, nose, size, kind = leaves
    keep = min(1., many / len(at))
    bigger = keep ** -.42
    full = keep == 1.
    g = np.random.default_rng(seed)
    luck = g.random(len(at))
    k = np.nonzero(luck < keep)[0]
    at, along, nose, size, kind, luck = at[k], along[k], nose[k], size[k] * bigger, kind[k], g.random(len(k))
    if wood is not None and not full:
        at = settle(at, along, size, wood)
    e = np.cross(along, nose)
    rows = np.array([0, .5, 1.]) if full else np.array([0, 1.])
    hang = g.uniform(.05, .26, len(k))
    line = (A.more or {}).get('browse')
    if line:                                                   # the deer's line: what hangs lower was eaten, and the rest ends in one flat edge
        low = np.minimum(at[:, 1], at[:, 1] + along[:, 1] * size - hang * size) - np.abs(e[:, 1]) * size * .5
        at[:, 1] += np.maximum(line + .10 * g.random(len(k)) ** 2 - low, 0)
    V, N, U, C = [], [], [], []
    mid = np.array([0, BARE + (TALL - BARE) * .42, 0])
    box = np.array([sprays.box(i) for i in range(sprays.MANY + sprays.SMALL)])[kind]
    for i, r in enumerate(rows):
        for j in (-.5, .5):
            p = at + along * (size * r)[:, None] + e * (size * j)[:, None] - UP * (size * hang * r * r)[:, None] - nose * (size * .10 * abs(j) * 2)[:, None] * 0
            V.append(p)
            out = unit((p - mid) * [1, .55, 1])
            N.append(unit(nose * .62 + out * .55 + UP * .25 + e * j * .5))
            U.append(np.stack([box[:, 0] + (box[:, 2] - box[:, 0]) * (j + .5), box[:, 3] + (box[:, 1] - box[:, 3]) * r], 1))
            C.append(np.stack([shade.sky(p), np.full(len(k), r * .7 + .3), luck, np.clip(np.linalg.norm(p[:, [0, 2]], axis=1) / 7, 0, 1) * .8 * step(.25 * TALL, .6 * TALL, p[:, 1])], 1))
    m = len(k)
    c = len(rows) * 2
    V, N, U, C = (np.stack(x, 1).reshape(m * c, -1) for x in (V, N, U, C))
    q = np.array([[0, 1, 2], [1, 3, 2], [2, 3, 4], [3, 5, 4]])[:c - 2]
    return V, N, U, C, (q[None] + np.arange(m)[:, None, None] * c).reshape(-1, 3)


EDGE = dict(limbs=(9, 11), deep=2, rise=(5.6, 8.6), fs=1., spray=(.90, 1.30), levels=((12000, .010), (1400, .032), (190, 9)), leaves=(99999, 1250, 480), low=(0, 1))      # how they stand at a meadow: bare towards the wood, green down to the deer's line towards the light
AGES['beech_edge_0'] = Age(103, (25.5, 26.5), (9.2, 9.8), (4.6, 5.2), .46, **EDGE, more=dict(hold=.13, open=(19, 7.6), browse=1.8, trunk=2.1))
AGES['beech_edge_1'] = Age(116, (18.5, 19.5), (6.6, 7.2), (3.3, 3.8), .27, **(EDGE | dict(fs=.9, rise=(4., 6.2), spray=(.80, 1.15), gap=.28, grid=.03, fat=.06, levels=((9000, .008), (1100, .026), (150, 9)), leaves=(99999, 1100, 420))), more=dict(hold=.13, open=(18, 5.8), browse=.30, trunk=.9))
AGES['beech_dead'] = Age(97, (14, 14), (12.6, 12.6), (1, 1), .43, (0, 1), -1, (1, 2), 1., (1, 1), levels=((9000, 9), (1000, 9), (150, 9)))


def make(ages, only=()):
    for name, age in ages.items():
        if only and name not in only:
            continue
        s, way, thick, wood, thin, leaves, shade, marks, torn = build(age)
        parts = []
        for i, (_, least) in enumerate(age.levels):
            if i == 2 and not (age.more or {}).get('skin'):    # far away: a plain tube for the trunk and a few for its strongest limbs
                wood[2], thin, least = far_wood(s, way, thick)
            parts.append(('wood_%d' % i, *wood_part(s, way, thick, wood[i], thin, shade, torn, (6, 4, 3 if (age.more or {}).get('skin') else 5)[i], least)))
            if leaves:
                seen = [way[way[:, 1] > BARE * .2]] + [p for p, r in thin if i == 2 or r[0] >= least]
                if i < 2:
                    seen.append(s.p[s.r > age.fat])
                seen = np.vstack([smooth_way(p, .15) if i == 2 and len(p) > 1 else p for p in seen])
                parts.append(('leaves_%d' % i, *leaf_part(leaves, shade, age.leaves[i], wood=seen)))
        print(name, ', '.join('%s %d' % (p[0], len(p[5])) for p in parts), 'from', parts[0][1].min(0).round(1), 'to', parts[0][1].max(0).round(1))
        save_glb(OUT + '/%s.glb' % name, parts)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    only = [x for x in sys.argv[1:] if x in AGES]
    make(AGES, only)
    if 'shapes' not in sys.argv and not only:
        bark.beech(OUT, bark.scars(SEED), 2 * np.pi * THICK0, SEED)
        sprays.beech(OUT + '/beech_leaves.png')

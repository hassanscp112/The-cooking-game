"""The oaks of the great world's first forest: the sessile oak as it stands among beeches, tall and bare below, with few heavy limbs that turn at every bud they ever lost.
   python3 oak.py [shapes] [NAMES]      like beech.py, whose skin, shade and levels it uses"""
import sys
import numpy as np
import beech, bark, sprays
from beech import Age, OUT
from wood import *

SEED, THICK0 = 211, .56
ROUND = 2 * np.pi * THICK0


def grow(seed):
    """A trunk that goes up to the middle of the crown and there breaks up into two or three risers. Limbs leave it far and flat, and change their way every metre or two: where they turn, the next bough leaves."""
    A, TALL, BARE, WIDE, THICK = beech.A, beech.TALL, beech.BARE, beech.WIDE, beech.THICK
    g = np.random.default_rng(seed)
    m_ = dict(wander=(.10, .42), lean=(0, 0), rise=(.30, .55), long=(1.25, 1.5), droop=0., top=.90, crown=3.4, apart=.60, dome=0., died=[(.86, 2.6, 1.)], torn=None,
              thick=[(-.6, 2.), (0, 1.4), (.5, 1.14), (1.3, 1.), (4, .93), (8, .87), (12, .80), (16, .62), (20, .40), (24, .20), (27, .08)]) | (A.more or {})
    fs, gap, kk = A.fs, A.gap, TALL / 30
    s = Skeleton()
    top = TALL * m_['top']
    knots = [np.array([0, -.6, 0]), np.array([.01, 1.2, .01])]
    a0, drift = g.random() * 2 * np.pi, np.zeros(2)
    for y in np.r_[np.array([4., 7., 10.]) * kk, np.arange(13 * kk, top, 2.3 * kk), top]:
        lost = m_['wander'][int(y >= BARE)]                        # above, the trunk itself turns from limb to limb
        a0 += np.pi + g.normal(0, .8)
        drift = drift * .9 + np.array([np.cos(a0), np.sin(a0)]) * lost * g.uniform(.6, 1.3) * kk
        knots.append(np.array([drift[0] + m_['lean'][0] * (y / TALL) ** 1.6, y, drift[1] + m_['lean'][1] * (y / TALL) ** 1.6]))
    way = smooth_way(knots, gap)
    way[:, 1] = np.maximum.accumulate(way[:, 1] + np.arange(len(way)) * 1e-5)
    trunk = s.line(way)
    fixed, high = len(trunk), way[:, 1]
    on = lambda y: int(np.argmin(np.abs(high - y)))
    w1, w2 = g.random(2) * 2 * np.pi
    open_ = m_.get('open')                                     # a tree at the edge, see beech.py. Its open side is +x

    def rim(a, y):
        q = np.clip((y - BARE) / (TALL - BARE), 0, 1)
        if open_:
            t = step(-.35, .45, np.cos(a))
            return open_[1] * np.interp(y / TALL, [0, .12, .35, .6, .85, 1], [.70, .88, 1., 1., .82, .35]) * t + WIDE * np.interp(q, [0, .15, .4, .65, .85, 1], [.55, .80, 1., .95, .70, .25]) * (1 - t)
        return WIDE * np.interp(q, [0, .15, .4, .65, .85, 1], [.55, .80, 1., .95, .70, .25]) * (1 + .18 * np.sin(a + w1) + .14 * np.sin(a * 3 + w2))
    tufts = []

    def limb(k, a, rise, long, deep):
        """from node k, so many metres in all. Every piece turns to the other side, more up or more flat by turns"""
        p, e0 = s.p[k].copy(), a
        left, turn, ids = long, 1 if g.random() < .5 else -1, [k]
        side_now = []
        corners = [p]
        while left > .25 * fs:
            piece = min(left, g.uniform(1.0, 1.9) * fs * (1 - .15 * deep))
            b = a + turn * g.uniform(.20, .50)
            up = np.clip(rise + g.normal(0, .26) + .16 * (1 if len(corners) % 2 else -1) - m_['droop'] * (1 - left / long), -.35 if m_['droop'] else -.15, 1.25)
            d = unit(np.array([np.cos(b), up, np.sin(b)]))
            p = p + d * piece
            if open_:
                p[1] = max(p[1], m_['browse'] + .45)
            p[1] = min(p[1], TALL - .5 * kk - m_['dome'] * (TALL - BARE) * min(np.hypot(p[0], p[2]) / (1.3 * WIDE), 1.2) ** 2)      # a round top, not a table
            corners.append(p)
            side_now.append((b, turn))
            a += (e0 - a) * .35 + g.normal(0, .10)
            turn = -turn
            left -= piece
        ids = s.line(smooth_way(corners, gap)[1:], k)
        m = len(corners) - 1
        for i in range(1, m + 1):                              # at each corner a bough goes on the way the limb gave up
            c = corners[i]
            j = ids[int(np.argmin([np.linalg.norm(s.p[q] - c) for q in ids]))]
            rest = long * (1 - i / m)
            if deep < A.deep and i < m and (i > 1 or deep):
                b, t = side_now[i - 1]
                limb(j, b + t * g.uniform(.35, .75), rise + g.uniform(-.25, .35), max(rest, 1.7 * fs) * g.uniform(.65, .95), deep + 1)
            if deep or i >= m - 1 or i / m > .6:
                tufts.append((c + np.array([g.normal(0, .3), g.uniform(.0, .5), g.normal(0, .3)]) * fs, fs * g.uniform(.85, 1.35)))
    n = int(g.integers(*A.limbs))
    for i in range(n):
        q = (i + g.random() * .5) / n
        y = BARE + (top - 2.6 * kk - BARE) * q
        a = i * 2.39996 + g.normal(0, .35) + w1
        rise = m_['rise'][0] + m_['rise'][1] * q + g.normal(0, .08)
        limb(on(y), a, rise, rim(a, y + 2 * rise) * g.uniform(*m_['long']), 0)
    for i in range(open_[0] if open_ else 0):                  # towards the light it kept its low limbs
        q = (i + g.random() * .6) / open_[0]
        y = m_['browse'] + .9 + (BARE + 1. - m_['browse'] - .9) * q ** 1.3
        a = ((i * .618 + .2) % 1 * 2 - 1) * 1.30 + g.normal(0, .08)
        m_['droop'] = .95 - .45 * q
        limb(on(y), a, .30, rim(a, y) * g.uniform(1.05, 1.3), 0)
        m_['droop'] = (A.more or {}).get('droop', 0.)
    for a in g.random() * 6 + np.array([0, 2.1, 4.3]):
        limb(fixed - 1 - int(g.integers(0, 6)), a, .7, m_['crown'] * fs, 1)
    kept = []
    for i in g.permutation(len(tufts)):
        c, r = tufts[i]
        if all(np.linalg.norm((c - o) * [1, 1.35, 1]) > m_['apart'] * (r + z) for o, z in kept):
            kept.append((c, r))
    p = []
    for c, r in kept:                                          # the air is taken in round heaps, not in floors
        m = int(12 * (r / fs) ** 2)
        d = unit(g.normal(0, 1, (m, 3))) * (g.random(m) ** .45)[:, None] * r * [1, .55, 1]
        p.append(c + d)
    p = np.vstack(p)
    if open_:
        p[:, 1] = np.maximum(p[:, 1], m_['browse'] + .15)
    print('limbs', n, 'tufts', len(kept), 'of', len(tufts))
    s.fill(p, gap=gap * .9, lift=.05, first=on(BARE - .3 * kk), near=.85 * gap, seed=seed, reach=2.0 * fs)
    shoots = []
    # water shoots: short leafy twigs straight out of the old bark
    for _ in range(int(g.integers(*A.low))):
        y, a = g.uniform(.30, .96) * BARE, g.random() * 2 * np.pi
        e = np.array([np.cos(a), 0, np.sin(a)])
        k = on(y)
        long = g.uniform(.55, 1.1)
        c = np.cross(UP, e) * g.normal(0, .25)
        r0 = np.interp(y / TALL * 30, [1.3, 12], [1., .8]) * THICK
        shoots.append(s.line([way[k] + e * (r0 * .7), way[k] + e * (r0 + long * .35) + UP * long * .2 + c * .3, way[k] + e * (r0 + long * .7) + UP * long * .45 + c], k))
    # the lowest limb died long ago: bare, crooked and broken off
    died, torn = [], []
    for low, turn, z in m_['died']:
        k, a = on(BARE * low), w1 + turn
        e, c = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
        b = way[k]
        died.append((s.line(smooth_way([b, b + e * .8 * z + UP * .30 * z, b + (e * 1.35 + UP * .85 + c * .25) * z, b + (e * 2.1 + UP * .80 + c * .05) * z, b + (e * 2.5 + UP * 1.25 - c * .10) * z], .2)[1:], k), z))
    if m_['torn']:                                             # a great limb that a storm took
        low, turn, r0 = m_['torn']
        k, a = on(BARE * low), w1 + turn
        e = np.array([np.cos(a), 0, np.sin(a)])
        torn.append((s.line(smooth_way([way[k], way[k] + e * .7 + UP * .35, way[k] + e * 1.25 + UP * .95, way[k] + e * 1.7 + UP * 1.35], .2)[1:], k), r0))
    s.finish(1, fixed)
    t = np.interp(high / TALL * 30, *np.array(m_['thick']).T) * THICK
    s.thickness(on(BARE), .74 * THICK, tip=.0065 * min(1, fs / .7) ** 1.5)
    for c in range(fixed):
        s.r[c] = t[c]
    for c in range(fixed, len(s.p)):                           # an oak's limbs are heavy far out
        s.r[c] = min(s.r[c] * (1 + .75 * step(.012, .05, s.r[c])), s.r[s.up[c]] * (.72 if s.up[c] < fixed else 1.))
    for d, z in died:
        s.r[d] = np.linspace(.115, .060, len(d)) * z
    for d, z in torn:
        s.r[d] = np.linspace(z * 1.15, z, len(d))
    for c in shoots:                                           # thick enough to be seen: without its twig such a bunch hangs in the air
        s.r[c] = np.linspace(.019, .011, len(c)) * min(1, THICK / .2)
    s.bare = {i for d, _ in died + torn for i in d}
    return s, way, t, fixed, [(s.p[d[-1]], .30 * z) for d, z in died] + [(s.p[d[-1]], .75) for d, _ in torn]


def place(s, way, fixed, g):
    """bunches at the ends of all twigs, turned every way, most of them open to the sky"""
    A = beech.A
    at, along, nose, size, kind = [], [], [], [], []
    for i in range(fixed, len(s.p)):
        if s.r[i] > .020 * min(1, A.fs / .7) or i in s.bare:
            continue
        end = not s.kids[i]
        if not end and i % 5 > 2:
            continue
        d = unit(s.p[i] - s.p[s.up[i]])
        a0 = g.random() * 6.28
        for j in range(2 if end else 1):
            a = a0 + j * 2.2 + g.normal(0, .3)
            w = unit(d * (.75 if end else .35) + np.array([np.cos(a), g.uniform(-.25, .55), np.sin(a)]) * (.75 if end else 1.))
            e = unit(np.cross(w, UP + g.normal(0, .15, 3)))
            f = np.cross(e, w)
            roll = g.normal(0, .42)
            at.append(s.p[i] - w * .10)
            along.append(w); nose.append(unit(f * np.cos(roll) + e * np.sin(roll)))
            size.append(g.uniform(*A.spray)); kind.append(sprays.MANY + g.integers(sprays.SMALL) if A.small else g.integers(sprays.MANY))
    return at, along, nose, size, kind


TALL_ONE = dict(deep=2, rise=(0, 0), fs=1., spray=(.80, 1.10), gap=.32, grid=.045, grow=grow, place=place, round_=ROUND, grip=.84)
AGES = dict(
    oak_0=Age(SEED, (29.5, 30.5), (10.4, 11.), (6.4, 6.8), THICK0, (11, 13), low=(6, 9), levels=((13500, .009), (1400, .034), (190, 9)), leaves=(99999, 860, 200), **TALL_ONE),
    # slimmer and taller, leans out of an old neighbour's way; its crown sits high
    oak_1=Age(227, (31.5, 32.5), (12.8, 13.4), (6.2, 6.6), .47, (12, 13), low=(4, 7), levels=((12500, .009), (1300, .034), (180, 9)), leaves=(99999, 800, 190),
              more=dict(dome=.38, lean=(1.5, -.9), wander=(.12, .36), died=[(.93, .9, .8)]), **TALL_ONE),
    # the thick one: low heavy limbs, two of them dead
    oak_2=Age(240, (28., 29.), (8.2, 8.8), (7.4, 7.8), .66, (11, 13), low=(7, 11), levels=((15000, .009), (1500, .034), (200, 9)), leaves=(99999, 1300, 280),
              more=dict(dome=.40, wander=(.14, .50), rise=(.22, .55), died=[(.80, 2.2, 1.15), (.62, 4.6, .55)]), **TALL_ONE),
    # very old, as wide as it can be among others: one great limb torn off, others dead
    oak_old=Age(266, (26.5, 27.5), (6.4, 6.8), (8.6, 9.0), .78, (11, 12), low=(9, 13), levels=((17000, .010), (1700, .036), (210, 9)), leaves=(99999, 1900, 380),
                more=dict(dome=.42, wander=(.16, .55), rise=(.16, .55), died=[(.92, 2.9, 1.3), (.70, 5.1, .7)], torn=(.83, .6, .19),
                          thick=[(-.6, 1.9), (0, 1.42), (.6, 1.16), (1.5, 1.), (4, .92), (8, .80), (12, .62), (16, .44), (20, .28), (24, .14), (27, .06)]), **TALL_ONE),
    # where it had the sun to itself: short trunk, limbs as thick as trees, a crown wider than high
    oak_wide=Age(281, (21.5, 22.5), (3.2, 3.5), (12.6, 13.2), .74, (15, 16), 3, (0, 0), 1.3, (1.20, 1.65), gap=.36, grid=.052, fat=.095, low=(2, 4), levels=((18000, .011), (2100, .040), (230, 9)), leaves=(99999, 2500, 480),
                 grow=grow, place=place, round_=ROUND, grip=.9,
                 more=dict(dome=.52, wander=(.06, .55), rise=(.14, .80), long=(1.15, 1.40), droop=.34, crown=3.4, apart=.70, died=[(1.15, 4.0, .9)],
                           thick=[(-.8, 1.9), (0, 1.40), (.9, 1.12), (2., 1.), (4.5, .93), (7.5, .74), (11, .52), (15, .36), (19, .24), (23, .13), (27, .05)])),
    # at a meadow: bare towards the wood, its open side (+x) green down to the deer's line
    oak_edge_0=Age(317, (22.5, 23.5), (7.6, 8.2), (5.0, 5.4), .58, (9, 10), low=(1, 3), levels=((15000, .010), (1600, .036), (210, 9)), leaves=(99999, 1600, 540),
                   more=dict(hold=.13, open=(13, 8.0), browse=1.8, trunk=2.3, dome=.42, apart=.68, wander=(.12, .50), rise=(.22, .60), died=[], lean=(.9, .2)), **TALL_ONE),
    oak_young=Age(296, (14.5, 15.5), (4.2, 4.8), (3.0, 3.3), .115, (16, 18), 1, (0, 0), .62, (.66, .90), gap=.22, grid=.018, fat=.045, low=(3, 6), levels=((4600, .006), (480, .020), (90, 9)), leaves=(99999, 400, 90),
                  grow=grow, place=place, round_=ROUND, more=dict(dome=.35, rise=(.42, .55), died=[], apart=.50)),
    oak_small=Age(308, (3.3, 3.7), (.7, .9), (.95, 1.1), .024, (13, 15), 1, (0, 0), .36, (.30, .42), True, gap=.11, grid=.007, fat=1., low=(0, 1), levels=((800, .0022), (90, .006), (24, 9)), roots=False, leaves=(99999, 90, 20),
                  grow=grow, place=place, round_=ROUND, more=dict(rise=(.45, .5), died=[], wander=(.25, .45), apart=.48)))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    beech.make(AGES, only)
    if 'shapes' not in sys.argv:
        bark.oak(OUT, ROUND, SEED)
        sprays.oak(OUT + '/oak_leaves.png')

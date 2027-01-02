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
    fs, gap, kk = A.fs, A.gap, TALL / 30
    s = Skeleton()
    top = TALL * .90
    knots = [np.array([0, -.6, 0]), np.array([.01, 1.2, .01])]
    a0, drift = g.random() * 2 * np.pi, np.zeros(2)
    for y in np.r_[np.array([4., 7., 10.]) * kk, np.arange(13 * kk, top, 2.3 * kk), top]:
        lost = .10 if y < BARE else .42                        # above, the trunk itself turns from limb to limb
        a0 += np.pi + g.normal(0, .8)
        drift = drift * .9 + np.array([np.cos(a0), np.sin(a0)]) * lost * g.uniform(.6, 1.3) * kk
        knots.append(np.array([drift[0], y, drift[1]]))
    way = smooth_way(knots, gap)
    way[:, 1] = np.maximum.accumulate(way[:, 1] + np.arange(len(way)) * 1e-5)
    trunk = s.line(way)
    fixed, high = len(trunk), way[:, 1]
    on = lambda y: int(np.argmin(np.abs(high - y)))
    w1, w2 = g.random(2) * 2 * np.pi

    def rim(a, y):
        q = np.clip((y - BARE) / (TALL - BARE), 0, 1)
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
            up = np.clip(rise + g.normal(0, .26) + .16 * (1 if len(corners) % 2 else -1), -.15, 1.25)
            d = unit(np.array([np.cos(b), up, np.sin(b)]))
            p = p + d * piece
            p[1] = min(p[1], TALL - .5 * kk)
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
        rise = .30 + .55 * q + g.normal(0, .08)
        limb(on(y), a, rise, rim(a, y + 2 * rise) * g.uniform(1.25, 1.5), 0)
    for a in g.random() * 6 + np.array([0, 2.1, 4.3]):
        limb(fixed - 1 - int(g.integers(0, 6)), a, .7, 3.4 * fs, 1)
    kept = []
    for i in g.permutation(len(tufts)):
        c, r = tufts[i]
        if all(np.linalg.norm((c - o) * [1, 1.35, 1]) > .60 * (r + z) for o, z in kept):
            kept.append((c, r))
    p = []
    for c, r in kept:                                          # the air is taken in round heaps, not in floors
        m = int(12 * (r / fs) ** 2)
        d = unit(g.normal(0, 1, (m, 3))) * (g.random(m) ** .45)[:, None] * r * [1, .55, 1]
        p.append(c + d)
    p = np.vstack(p)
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
    k, a = on(BARE * .86), w1 + 2.6
    e, c = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
    b = way[k]
    died = s.line(smooth_way([b, b + e * .8 + UP * .30, b + e * 1.35 + UP * .85 + c * .25, b + e * 2.1 + UP * .80 + c * .05, b + e * 2.5 + UP * 1.25 - c * .10], .2)[1:], k)
    s.finish(1, fixed)
    t = np.interp(high / TALL * 30, [-.6, .0, .5, 1.3, 4, 8, 12, 16, 20, 24, 27], np.array([1.0, .70, .57, .50, .465, .435, .40, .31, .20, .10, .04]) / .50 * THICK)
    s.thickness(on(BARE), .74 * THICK, tip=.0065)
    for c in range(fixed):
        s.r[c] = t[c]
    for c in range(fixed, len(s.p)):                           # an oak's limbs are heavy far out
        s.r[c] = min(s.r[c] * (1 + .75 * step(.012, .05, s.r[c])), s.r[s.up[c]] * (.72 if s.up[c] < fixed else 1.))
    s.r[died] = np.linspace(.115, .060, len(died))
    for c in shoots:                                           # thick enough to be seen: without its twig such a bunch hangs in the air
        s.r[c] = np.linspace(.019, .011, len(c))
    s.bare = set(died)
    return s, way, t, fixed, [(s.p[died[-1]], .30)]


def place(s, way, fixed, g):
    """bunches at the ends of all twigs, turned every way, most of them open to the sky"""
    A = beech.A
    at, along, nose, size, kind = [], [], [], [], []
    for i in range(fixed, len(s.p)):
        if s.r[i] > .020 or i in s.bare:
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
            size.append(g.uniform(*A.spray)); kind.append(g.integers(sprays.MANY))
    return at, along, nose, size, kind


AGES = dict(
    oak_0=Age(SEED, (29.5, 30.5), (10.4, 11.), (6.4, 6.8), THICK0, (11, 13), 2, (0, 0), 1., (.80, 1.10), gap=.32, grid=.045, low=(6, 9), levels=((13500, .009), (1400, .034), (190, 9)), leaves=(99999, 860, 200),
              grow=grow, place=place, round_=ROUND, grip=.84))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    beech.make(AGES, only)
    if 'shapes' not in sys.argv:
        bark.oak(OUT, ROUND, SEED)
        sprays.oak(OUT + '/oak_leaves.png')

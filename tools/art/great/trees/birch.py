"""The birch of the young gaps: a thin white trunk, boughs that climb steeply and bend over at their ends, and from all of them strings of small leaves that hang straight down.
   python3 birch.py [shapes] [NAMES]    like beech.py, whose skin, shade and levels it uses. leaves, bark: only those"""
import sys
import numpy as np
import beech, bark, sprays
from beech import Age, OUT
from deadwood import turn
from wood import *

ROUND = 2 * np.pi * .15


def grow(seed):
    """more: stems (as the alder's: which way, how far out at its foot and at its top, how high and thick, 1 = as the first), step_ (metres between two boughs)"""
    A, TALL, BARE, WIDE, THICK = beech.A, beech.TALL, beech.BARE, beech.WIDE, beech.THICK
    m_ = dict(lean=(0, 0), stems=(), step_=.30, wander=.012) | A.more
    g = np.random.default_rng(seed)
    fs, gap = A.fs, A.gap
    s = Skeleton()

    def stem(x0, z0, x1, z1, tall):
        k = [np.array([x0 * .3, -.6 * min(1, tall / 12), z0 * .3]), np.array([x0 * .9, -.003 * tall, z0 * .9]), np.array([x0 + x1 * .04, .04 * tall, z0 + z1 * .04])]
        for f in (.12, .24, .38, .52, .66, .80, .92, 1.):
            w = g.normal(0, m_['wander'] * tall * min(1, .3 + f), 2)
            k.append(np.array([x0 + x1 * f ** 1.1 + w[0], tall * f, z0 + z1 * f ** 1.1 + w[1]]))
        k[-1] += (k[-1] - k[-2]) * [1.5, -.25, 1.5]            # even its top bends over
        return smooth_way(k, gap)
    way = stem(0, 0, *m_['lean'], TALL * .96)
    n = len(s.line(way))
    all_ = [(np.arange(n), way, TALL, 1., np.zeros(2))]
    k0 = max(1, int(np.argmin(np.abs(way[:, 1] + .05))))
    for a, out, top, high, thick in m_['stems']:
        o = turn(a)
        w = stem(o[0] * out, o[2] * out, o[0] * top, o[2] * top, TALL * high)
        w = w[np.argmax(w[:, 1] > -.10):]
        all_.append((np.array(s.line(w, k0)), w, TALL * high, thick, np.array([o[0], o[2]])))
    stems_end = len(s.p)
    r_, s.hang = [0.] * stems_end, []

    def bough(k, pts, r0, part, e):
        ids = s.line(smooth_way(pts, gap)[1:], k)
        t = np.linspace(0, 1, len(ids))
        r_.extend(np.maximum(r0 * (1 - .78 * t), .0035))
        s.hang += [(i, e, q) for i, q in zip(ids, t) if q > part]
        return ids
    for ids, w, tall, thick, out in all_:
        bare = BARE * g.uniform(.85, 1.15) * min(1, tall / TALL + .05)
        y, a = bare, g.random() * 6.28
        while y < tall * .93:
            q = (y - bare) / (tall - bare)
            a += 2.39996 + g.normal(0, .4)
            e = turn(a)
            free = .5 + .5 * np.clip(.5 + .7 * (e[0] * out[0] + e[2] * out[1]), 0, 1) if len(all_) > 1 and out.any() else 1.
            long = max(.5 * fs, WIDE * np.interp(q, [0, .12, .35, .6, .85, 1], [.60, .88, 1., .80, .48, .22]) * free * g.uniform(.70, 1.18))
            up = np.interp(q, [0, .5, 1], [.85, 1.15, 1.7]) * g.uniform(.85, 1.15)
            k = ids[int(np.argmin(np.abs(w[:, 1] - y)))]
            p, c = s.p[k], np.cross(UP, e) * g.normal(0, .12) * long
            b = [p, p + e * long * .28 + UP * up * long * .40 + c * .3, p + e * long * .60 + UP * up * long * .72 + c, p + e * long * .88 + UP * up * long * .78 + c * .8, p + e * long * 1.06 + UP * (up * long * .78 - .28 * long) + c * .6]
            r0 = (.0062 + .0072 * long) * min(1, fs / .8) ** .6
            on_ = bough(k, b, r0, .30, e)
            for f, o in ((.30, 1), (.50, -1), (.68, 1), (.82, -1)):
                if long < .8 * fs or g.random() < .12:
                    continue
                j = on_[int(f * (len(on_) - 1))]
                v = turn(a + o * (1 if int(y * 7) % 2 else -1) * g.uniform(.6, 1.1))
                z, p0 = long * (1.02 - f) * g.uniform(.65, .95), s.p[j]
                bough(j, [p0, p0 + v * z * .35 + UP * z * .30, p0 + v * z * .75 + UP * z * .36, p0 + v * z * 1.05 + UP * z * .08], r0 * .50, .25, v)
            y += m_['step_'] * g.uniform(.7, 1.35)
        s.hang += [(i, turn(j * 2.4), 1.) for j, i in enumerate(ids[w[:, 1] > tall * .86])]
    s.finish(0, n)
    s.power, s.r = 0., np.array(r_)
    prof = lambda y, tall, thick: np.interp(y / tall, [-.05, 0, .02, .05, .12, .3, .5, .7, .85, 1.], [1.85, 1.62, 1.28, 1.10, 1., .86, .68, .44, .24, .06]) * thick * THICK
    for ids, w, tall, thick, _ in all_:
        s.r[ids] = prof(w[:, 1], tall, thick)
    for c in range(stems_end, len(s.p)):
        s.r[c] = min(s.r[c], s.r[s.up[c]] * (.55 if s.up[c] < stems_end else 1.))
    return s, way, prof(way[:, 1], TALL, 1.), n, []


def place(s, way, fixed, g):
    """strings one under the other. The lower a bough, the longer what hangs from it"""
    A, TALL, BARE = beech.A, beech.TALL, beech.BARE
    at, along, nose, size, kind = [], [], [], [], []
    least = (A.more or {}).get('browse') or BARE * .45
    for i, e, t in s.hang:
        if g.random() > A.more.get('full', .90):
            continue
        p = s.p[i].copy()
        q = np.clip((p[1] - BARE) / (TALL - BARE), 0, 1)
        many = 1 + (g.random() < .75 - .45 * q) + (t > .7 and g.random() < .45 - .35 * q)
        w = unit(e * g.uniform(.15, .75) + np.array([g.normal(0, .3), -g.uniform(.45, 1.), g.normal(0, .3)]))
        a = g.random() * 6.28
        for j in range(int(many)):
            z = g.uniform(*A.spray) * (1 - .12 * j)
            if p[1] + w[1] * z < least:
                break
            f = unit(np.cross(w, turn(a + g.normal(0, .5) + 1.57)))
            at.append(p - w * .03); along.append(w); nose.append(f)
            size.append(z); kind.append(sprays.MANY + g.integers(sprays.SMALL) if A.small else g.integers(sprays.MANY))
            p = p + w * z * .82 - UP * .05 * z
            w = unit(w * .25 - UP + np.array([g.normal(0, .08), 0, g.normal(0, .08)]))
    return at, along, nose, size, kind


GROWN = dict(limbs=(0, 1), deep=1, rise=(0, 0), fs=.8, spray=(.72, 1.05), gap=.22, grid=.018, fat=.026, grow=grow, place=place, round_=ROUND)
AGES = dict(
    birch_0=Age(911, (18.6, 19.4), (5.2, 5.8), (2.9, 3.2), .150, levels=((10000, .006), (1500, .016), (250, 9)), leaves=(99999, 760, 190), grip=1.7, **GROWN, more=dict(white=12.2, twig=.014, sink=.05, trunk=17., lean=(.7, .4), hold=.12)),
    # two that came up from one foot and lean away from each other
    birch_1=Age(928, (14.6, 15.2), (3.6, 4.0), (2.4, 2.6), .115, levels=((10000, .006), (1500, .015), (270, 9)), leaves=(99999, 760, 190), grip=1.7, **GROWN, more=dict(white=12.2, twig=.014, sink=.05, trunk=.3, lean=(-1.3, .3), stems=((.2, .37, 2.2, .88, .86),), hold=.12)),
    birch_young=Age(947, (4.8, 5.2), (1.0, 1.1), (.80, .92), .026, (0, 1), 1, (0, 0), .36, (.42, .58), True, gap=.11, grid=.007, fat=.012, roots=False, grow=grow, place=place, round_=ROUND, levels=((2200, .003), (300, .007), (80, 9)), leaves=(99999, 170, 46),
                    more=dict(white=12.2, twig=.02, trunk=4., lean=(.3, -.2), step_=.17, wander=.016, hold=.12)))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    if only or not ({'leaves', 'bark'} & set(sys.argv)):
        beech.make(AGES, only)
    if 'leaves' in sys.argv or len(sys.argv) < 2:
        sprays.birch(OUT + '/birch_leaves.png')
    if 'bark' in sys.argv or len(sys.argv) < 2:
        bark.birch(OUT, ROUND, 911)

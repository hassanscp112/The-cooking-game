"""What grows where the wood ends: hawthorn, blackthorn and bramble, each with the berries of August and September.
   python3 thorns.py [shapes] [NAMES]    like beech.py, whose skin, shade and levels it uses. leaves: only their sheets of leaves"""
import sys
import numpy as np
import alder, beech, sprays
from beech import Age, OUT
from deadwood import turn
from wood import *


def grow(seed):
    """stems out of one foot or out of many places of the ground (runners under it), and twigs that fill a round heap. more: stems (how many, how far from the middle they come up), low (where the green begins: in the middle, at the rim), air, lumps (how uneven the heap is), fork (one trunk, which parts at that height into `stems` limbs), lean (the wind's way: how far the crown hangs over)"""
    A, TALL, WIDE, THICK = beech.A, beech.TALL, beech.WIDE, beech.THICK
    m_ = dict(stems=(3, .1), low=(.5, .1), air=900, lumps=.16, browse=None, lean=.0, fork=0., dome=.48) | A.more
    g = np.random.default_rng(seed)
    w1, w2, w3 = g.random(3) * 6.28
    lump = lambda a, r: 1 + m_['lumps'] * (np.sin(a * 2 + w1) * .6 + np.sin(a * 3 + w2 + r * 2) * .5 + np.sin(a * 5 + w3) * .3)
    lean = np.array([np.cos(w1), np.sin(w1)]) * m_['lean']

    def top(x, z):
        x, z = x - lean[0], z - lean[1]
        a, q = np.arctan2(z, x), np.hypot(x, z) / WIDE
        return TALL * lump(a, q) * np.clip(1 - (q / lump(a + 1, 0)) ** 2.3, .02, 1) ** m_['dome']
    s = Skeleton()
    gap = A.gap
    n_, far = m_['stems']
    places = [np.zeros(2)]
    for i in range(1, n_):
        a, r = i * 2.39996 + g.normal(0, .3), far * ((i + .3) / n_) ** .5 * g.uniform(.8, 1.15)
        places.append(np.array([np.cos(a), np.sin(a)]) * r)

    def stem(o):
        h = max(.30, top(*o) * g.uniform(.50, .66))
        out = o / (np.linalg.norm(o) + .25) * .42 * h + g.normal(0, .07, 2) * h
        k = [np.array([o[0] + out[0] * f ** 1.4, h * f, o[1] + out[1] * f ** 1.4]) + np.array([1, 0, 1]) * g.normal(0, .035, 3) * h * (0 < f < 1) for f in (0, .25, .5, .75, 1.)]
        return k
    fork = m_['fork']
    if fork:                                                   # a crooked trunk, one limb of it goes on
        b = g.normal(0, .10, (3, 2)) * fork
        c = [np.array([0, 0, 0]), np.array([b[0, 0], fork * .5, b[0, 1]]), np.array([b[1, 0], fork, b[1, 1]])]

        def limb(a, far, h):
            e, o = turn(a), c[2]
            return [o + e * far * f ** .9 + UP * (h - fork) * f ** 1.25 + np.array([1, 0, 1]) * g.normal(0, .07, 3) * (f < 1) for f in (.25, .5, .75, 1.)]
        way = smooth_way([np.array([0, -.30, 0]), np.array([0, -.15, 0])] + c + limb(w1, WIDE * .36 + m_['lean'], TALL * .66), gap * .6)
        n = len(s.line(way))
        for i in range(1, n_):
            at = int(np.argmin(np.abs(way[:, 1] - fork * g.uniform(.8, 1.25))))
            k = limb(w1 + i * 6.28 / n_ + g.normal(0, .35), WIDE * g.uniform(.42, .62), TALL * g.uniform(.46, .70))
            s.line(smooth_way([way[at]] + k, gap)[1:], at)
        places = places[:1]
    else:
        way = smooth_way([np.array([0, -.30, 0]), np.array([0, -.15, 0])] + stem(places[0]), gap * .7)
        n = len(s.line(way))
    for o in places[1:]:
        k = stem(o)
        s.line(smooth_way([np.array([o[0] * .5, -.20, o[1] * .5]), np.array([o[0], -.14, o[1]])] + k, gap)[0 if far > .3 else 1:], 1)
    first = len(s.p)
    m = int(m_['air'])
    a, r = g.random(m * 2) * 6.28, np.sqrt(g.random(m * 2)) * WIDE * 1.15
    x, z = np.cos(a) * r + lean[0], np.sin(a) * r + lean[1]
    hi = top(x, z)
    lo = np.interp(r / WIDE, [0, .6, 1], [m_['low'][0], np.mean(m_['low']), m_['low'][1]])
    if m_['browse']:
        lo = m_['browse'] + .12 + .35 * (1 - np.clip(r / WIDE, 0, 1)) + g.random(m * 2) * .12
    y = hi - (hi - lo) * g.random(m * 2) ** 1.5
    ok = np.nonzero(hi > lo + .03)[0][:m]
    s.fill(np.stack([x, y, z], 1)[ok], gap=gap, lift=.06, first=3, near=m_.get('near', 1.05) * gap, seed=seed, reach=1.6)
    s.finish(1, n)
    s.thickness(int(np.argmin(np.abs(way[:, 1] - .10))), THICK, tip=m_.get('tip', .0024))
    t = s.r[:n].copy()
    t[way[:, 1] < .10] = THICK * np.interp(way[way[:, 1] < .10, 1], [-.3, 0, .1], [1.5, 1.25, 1.])
    s.r[:n] = t
    s.foot = .12 * TALL
    return s, way, t, n, []


def place(s, way, fixed, g):
    """short stiff twigs, every way, the green ones outside"""
    A = beech.A
    at, along, nose, size, kind = [], [], [], [], []
    for i in range(fixed, len(s.p)):
        if s.r[i] > .010 or s.p[i, 1] < s.foot:
            continue
        end = not s.kids[i]
        if not end and i % 2:
            continue
        d = unit(s.p[i] - s.p[s.up[i]])
        a = g.random() * 6.28
        w = unit(d * (1. if end else .4) + np.array([np.cos(a), g.uniform(-.35, .6), np.sin(a)]) * (.6 if end else 1.))
        if w[1] > .60:                                         # what stands straight up is a spear against the sky
            w = unit(w * [1, .45, 1] + np.array([np.cos(a), 0, np.sin(a)]) * .5)
        e = unit(np.cross(w, UP + g.normal(0, .2, 3)))
        f = np.cross(e, w)
        roll = g.normal(0, .95)
        at.append(s.p[i] - w * .05)
        along.append(w); nose.append(unit(f * np.cos(roll) + e * np.sin(roll)))
        size.append(g.uniform(*A.spray)); kind.append(g.integers(sprays.MANY))
    return at, along, nose, size, kind


def canes(seed):
    """bramble: long canes that leave a few crowns, go up, bow over and come down to the ground again, where they take root. New ones over old ones, until it is a heap"""
    A, TALL, WIDE = beech.A, beech.TALL, beech.WIDE
    m_ = dict(canes=24, crowns=4) | A.more
    g = np.random.default_rng(seed)
    s = Skeleton()
    way = smooth_way([np.array(q, float) for q in [(0, -.16, 0), (0, -.02, 0), (.02, .05, .01)]], .05)
    n = len(s.line(way))
    rr = list(np.full(n, .014))
    crowns = [np.zeros(2)] + [np.array([np.cos(i * 2.2 + 1), np.sin(i * 2.2 + 1)]) * WIDE * g.uniform(.25, .48) for i in range(m_['crowns'] - 1)]
    s.leafy = []
    for i in range(m_['canes']):
        c = crowns[i % len(crowns)]
        a = i * 2.39996 + g.normal(0, .4)
        e, side = turn(a), np.cross(UP, turn(a))
        o = np.array([c[0], -.02, c[1]])
        left = WIDE * g.uniform(.85, 1.15) - c @ e[[0, 2]]
        long = np.clip(left * g.uniform(.65, 1.), .45, WIDE * 1.5)
        h = TALL * g.uniform(.55, 1.) * np.interp(long, [.4, 1.2], [.7, 1.])
        b = side * g.normal(0, .22) * long
        k = [o, o + e * long * .10 + UP * h * .55, o + e * long * .34 + UP * h + b * .5, o + e * long * .66 + UP * h * .74 + b, o + e * long * .90 + UP * h * .26 + b * .9, o + e * long + UP * .015 + b * .8]
        start = 1
        if c @ c > 0:
            s.line([np.array([c[0] * .5, -.12, c[1] * .5])], start)
            rr.append(.005)
            start = len(s.p) - 1
        ids = s.line(smooth_way(k, .09), start)
        r0 = g.uniform(.0050, .0075)
        rr += list(np.interp(np.linspace(0, 1, len(ids)), [0, .5, 1], [1., .8, .45]) * r0)
        for j in range(2 + i % 2, len(ids) - 1, 2):
            if s.p[ids[j]][1] > .07:
                s.leafy.append((ids[j], e, side * (1 if j % 4 < 2 else -1), j / len(ids)))
        s.leafy.append((ids[-2], e, side * .3, 1.))
    s.finish(0, n)
    s.power, s.r = 0, np.array(rr)
    return s, way, np.full(n, .014), n, []


def lay(s, way, fixed, g):
    """leaves stand on a cane to both sides and turn their faces to the sky"""
    A = beech.A
    at, along, nose, size, kind = [], [], [], [], []
    for i, e, side, t in s.leafy:
        d = unit(s.p[i] - s.p[s.up[i]])
        w = unit(d * g.uniform(.4, 1.) + side * g.uniform(.4, 1.) + UP * g.uniform(.0, .45))
        q = unit(np.cross(w, UP + g.normal(0, .16, 3)))
        f = np.cross(q, w)
        roll = g.normal(0, .35)
        z = g.uniform(*A.spray)
        p = s.p[i] - w * .03
        at.append(p); along.append(w); nose.append(unit(f * np.cos(roll) + q * np.sin(roll)))
        size.append(z); kind.append(g.integers(sprays.MANY))
    return at, along, nose, size, kind


ONE = dict(limbs=(0, 1), deep=1, rise=(0, 0), roots=False, fat=1.)
AGES = dict(
    # old enough to have grown out of the deer's reach: a low tree with a flat underside
    hawthorn_0=Age(811, (4.5, 4.8), (1.3, 1.4), (2.35, 2.5), .115, fs=.5, spray=(.34, .50), gap=.15, grid=.014, grow=grow, place=place, round_=alder.ROUND, leaves=(99999, 420, 110), levels=((1900, .0025), (300, .009), (80, .022)), **ONE,
                   more=dict(skin=True, stems=(4, .14), fork=.85, lean=.45, dome=.36, lumps=.08, air=2300, browse=1.70, hold=.15, trunk=.6)),
    # a young one, bitten into a hard round cushion
    hawthorn_1=Age(823, (1.55, 1.7), (.2, .3), (.95, 1.05), .030, fs=.4, spray=(.28, .40), gap=.095, grid=.008, grow=grow, place=place, round_=alder.ROUND, leaves=(99999, 200, 50), levels=((500, .0022), (80, .006), (24, .012)), **ONE,
                   more=dict(skin=True, stems=(5, .12), air=1300, low=(.35, .05), dome=.34, lumps=.10, hold=.15, trunk=.15)),
    # a thicket: every stem came up by itself out of the roots
    blackthorn_0=Age(838, (2.3, 2.5), (.5, .6), (2.0, 2.2), .024, fs=.45, spray=(.36, .52), gap=.14, grid=.008, grow=grow, place=place, leaves=(99999, 330, 90), levels=((500, .0025), (80, .007), (24, .013)), **ONE,
                     more=dict(skin=True, stems=(19, 1.75), air=1550, low=(.75, .10), lumps=.20, hold=.15, trunk=.2)),
    blackthorn_1=Age(852, (1.15, 1.3), (.2, .3), (1.25, 1.35), .014, fs=.4, spray=(.28, .40), gap=.11, grid=.006, grow=grow, place=place, leaves=(99999, 190, 50), levels=((300, .0022), (60, .005), (20, .009)), **ONE,
                     more=dict(skin=True, stems=(11, 1.05), air=800, low=(.35, .06), lumps=.22, hold=.15, trunk=.1)),
    bramble_0=Age(866, (.95, 1.05), (.1, .1), (1.75, 1.85), .014, fs=.4, spray=(.42, .62), gap=.10, grid=.006, grow=canes, place=lay, leaves=(99999, 210, 56), levels=((200, .0015), (40, .0055), (16, .2)), **ONE,
                  more=dict(skin=True, canes=48, crowns=6, hold=.15, trunk=.06)),
    bramble_1=Age(879, (.60, .68), (.1, .1), (1.0, 1.1), .012, fs=.4, spray=(.34, .48), gap=.10, grid=.006, grow=canes, place=lay, leaves=(99999, 60, 18), levels=((200, .0015), (40, .0055), (16, .2)), **ONE,
                  more=dict(skin=True, canes=18, crowns=3, hold=.15, trunk=.06)))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    if only or 'leaves' not in sys.argv:
        beech.make(AGES, only)
    if 'leaves' in sys.argv or len(sys.argv) < 2:
        for k in ('hawthorn', 'blackthorn', 'bramble'):
            getattr(sprays, k)(OUT + '/%s_leaves.png' % k)

"""The black alder of the great world's banks: several straight trunks out of one old foot that stands in the wet, each with many slender boughs, dark round leaves in loose heaps, last year's little cones.
   python3 alder.py [shapes] [NAMES]    like beech.py, whose skin, shade and levels it uses. leaves, bark: only those"""
import sys
import numpy as np
import beech, bark, sprays
from beech import Age, OUT
from deadwood import crook, turn
from wood import *

THICK0 = .20
ROUND = 2 * np.pi * THICK0


def grow(seed):
    """stems first: the thickest is `way`, the others leave its foot. more: stems (how many metres out each leans at its top, which way, how high and how thick it is, 1 = as the first)"""
    A, TALL, BARE, WIDE, THICK = beech.A, beech.TALL, beech.BARE, beech.WIDE, beech.THICK
    m_ = dict(foot=.42, lean=(0, 0), stems=(), step_=.42, heap=.66, roots=11) | A.more
    g = np.random.default_rng(seed)
    fs, gap = A.fs, A.gap
    s = Skeleton()

    def stem(x0, z0, x1, z1, tall, first=False):
        """bows out at its foot and then goes up straight, with a small turn here and there"""
        k = [np.array([x0 * .3, -.7, z0 * .3]), np.array([x0 * .8, -.003 * tall, z0 * .8]), np.array([x0 + x1 * .05, .03 * tall, z0 + z1 * .05])]
        for f in (.10, .22, .36, .50, .64, .78, .90, 1.):
            w = g.normal(0, .011 * tall * min(1, .4 + f), 2) if f < 1 else 0
            k.append(np.array([x0 + x1 * f ** .8, tall * f, z0 + z1 * f ** .8]) + np.array([w[0], 0, w[1]] if f < 1 else [0, 0, 0]))
        return smooth_way(k, gap)
    way = stem(0, 0, *m_['lean'], TALL * .97)
    n = len(s.line(way))
    all_ = [(np.arange(n), way, TALL, 1., np.zeros(2))]
    prof = lambda y, tall, thick: np.interp(y / tall, [-.05, 0, .025, .06, .12, .3, .5, .7, .85, 1.], [1.75, 1.55, 1.22, 1.06, 1., .86, .66, .42, .23, .06]) * thick * THICK
    k0 = max(1, int(np.argmin(np.abs(way[:, 1] + .05))))
    for a, out, top, high, thick in m_['stems']:
        o = turn(a)
        w = stem(o[0] * out, o[2] * out, o[0] * top + m_['lean'][0], o[2] * top + m_['lean'][1], TALL * high)
        w = w[np.argmax(w[:, 1] > (-.10 if A.fs > .7 else -.02)):]
        all_.append((np.array(s.line(w, k0)), w, TALL * high, thick, np.array([o[0], o[2]])))
    stems_end = len(s.p)
    heaps = []
    for ids, w, tall, thick, out in all_:
        bare = BARE * g.uniform(.85, 1.2) * min(1, tall / TALL + .1)
        y, a = bare, g.random() * 6.28
        while y < tall - .5 * fs:
            q = (y - bare) / (tall - bare)
            a += 2.39996 + g.normal(0, .35)
            e = turn(a)
            free = 1. if not len(all_) > 1 else .42 + .58 * (.5 + .5 * (e[0] * out[0] + e[2] * out[1])) ** .7 if out.any() else .55 + .3 * q
            long = WIDE * np.interp(q, [0, .10, .30, .55, .80, 1], [.55, .85, 1., .82, .50, .20]) * free * g.uniform(.72, 1.18)
            k = ids[int(np.argmin(np.abs(w[:, 1] - y)))]
            p = s.p[k]
            c = np.cross(UP, e) * g.normal(0, .14) * long
            up = np.interp(q, [0, .5, 1], [.42, .75, 1.3]) * g.uniform(.8, 1.2)
            b = [p, p + e * long * .35 + UP * up * long * .33 + c * .3, p + e * long * .70 + UP * up * long * .56 + c, p + e * long + UP * up * long * .66 + c * .6]
            s.line(smooth_way(b, gap)[1:], k)
            for f, r in ((.50, .75), (.78, 1.), (1.02, .9)):       # leaves in small heaps along its outer half, most of them a little above it
                if long > .5 * fs and g.random() < (.92 if f > .6 else .6):
                    i = np.interp(f, [0, .35, .70, 1.], [0, 1, 2, 3])
                    z = b[int(min(i, 2))] + (b[int(min(i, 2)) + 1] - b[int(min(i, 2))]) * (i - int(min(i, 2)))
                    heaps.append((z + np.array([g.normal(0, .22), g.uniform(-.02, .28), g.normal(0, .22)]) * fs, m_['heap'] * fs * r * g.uniform(.8, 1.25)))
            y += m_['step_'] * fs * g.uniform(.7, 1.35)
        heaps.append((w[-1] - UP * .25 * fs, .55 * fs))
        heaps.append((w[-1] - UP * .95 * fs, .75 * fs))
    air = []
    for c, r in heaps:
        m = int(12 * (r / (.62 * fs)) ** 2)
        air.append(c + unit(g.normal(0, 1, (m, 3))) * (g.random(m) ** .45)[:, None] * r * [1, .62, 1])
    air = np.vstack(air)
    s.fill(air, gap=gap * .85, lift=.03, first=n + 2, near=.8 * gap, seed=seed, reach=1.5 * fs)
    # roots: they leave the foot high, arch over and go down steeply, as where the brook took the earth away
    s.rr = list(np.zeros(len(s.p)))
    wet = []
    for i in range(m_['roots']):
        a = i * 2.39996 + g.normal(0, .3)
        big = g.choice([.55, .8, 1.15])
        z = m_['foot'] / .42
        j = k0
        e = turn(a)
        st = len(s.p)
        pts = [s.p[j], e * .30 * z + UP * .16 * z, e * (.62 * big + .18) * z + UP * .05 * z, e * (1.0 * big + .2) * z - UP * .28 * z, e * (1.30 * big + .2) * z - UP * .85 * z]
        c = np.cross(UP, e) * g.normal(0, .16)
        pts = [p + c * f for p, f in zip(pts, (0, .2, .8, 1.3, 1.2))]
        s.line(smooth_way(pts, .10)[1:], j)
        s.rr += list(np.linspace(.105, .030, len(s.p) - st) * big ** .6 * z)
        wet += range(st, len(s.p))
        for _ in range(2):                                     # thin ones between them
            k = st + int(g.integers(2, max(3, (len(s.p) - st) // 2)))
            b = a + g.choice([-1, 1]) * g.uniform(.4, 1.1)
            s1 = len(s.p)
            crook(s, k, unit(turn(b) - UP * .9), g.uniform(.4, .8) * z, .026 * z, .010, g, up=-.6, part=.14, bend=.35)
            wet += range(s1, len(s.p))
    s.finish(0, n)
    s.thickness(int(np.argmin(np.abs(way[:, 1] - BARE))), .80 * THICK, tip=.0055 * min(1, fs / .7) ** 1.5)
    boughs = np.ones(len(s.p), bool)
    for ids, w, tall, thick, _ in all_:
        s.r[ids] = prof(w[:, 1], tall, thick)
        boughs[ids] = False
    boughs[wet] = False
    for c in range(stems_end, len(s.p)):
        if boughs[c]:
            s.r[c] = min(s.r[c], s.r[s.up[c]] * (.42 if s.up[c] < stems_end else 1.), .06 * fs)
    s.r[wet] = np.array(s.rr)[wet]
    s.bare = set(wet) | set(range(stems_end))
    s.body = []                                                # the foot: what is left of all the trunks that stood here before
    z = m_['foot']
    for i in range(16):
        a, r = i * 2.39996, z * .95 * ((i + .5) / 16) ** .5
        c = turn(a) * r
        h = (.30 - .24 * (r / z) ** 2) * z / .42 * g.uniform(.6, 1.25)
        s.body.append((np.array([c * 1.1 - UP * .55, c + UP * (h - .10)]), np.array([.20, .13]) * z / .42, .12))
    t = prof(way[:, 1], TALL, 1.)
    return s, way, t, n, []


def place(s, way, fixed, g):
    """loose bunches round the ends of the twigs, turned every way, hanging a little"""
    A = beech.A
    at, along, nose, size, kind = [], [], [], [], []
    for i in range(fixed, len(s.p)):
        if i in s.bare or s.r[i] > .013 * min(1, A.fs / .7):
            continue
        end = not s.kids[i]
        if not end and i % 5 > 2:
            continue
        d = unit(s.p[i] - s.p[s.up[i]])
        a = g.random() * 6.28
        for j in range(1 + (end and i % 2)):
            b = a + j * 2.4
            w = unit(d * (.9 if end else .45) + np.array([np.cos(b), g.uniform(-.45, .30), np.sin(b)]) * (.6 if end else 1.))
            e = unit(np.cross(w, UP + g.normal(0, .12, 3)))
            f = np.cross(e, w)
            roll = g.normal(0, .50)
            at.append(s.p[i] - w * .08)
            along.append(w); nose.append(unit(f * np.cos(roll) + e * np.sin(roll)))
            size.append(g.uniform(*A.spray)); kind.append(sprays.MANY + g.integers(sprays.SMALL) if A.small else g.integers(sprays.MANY))
    return at, along, nose, size, kind


GROWN = dict(limbs=(0, 1), deep=1, rise=(0, 0), fs=.9, spray=(.66, .92), gap=.26, grid=.030, fat=.040, roots=False, grow=grow, place=place, round_=ROUND)
AGES = dict(
    # five trunks of one age, cut once long ago
    alder_0=Age(611, (16.6, 17.2), (4.6, 5.2), (2.1, 2.3), .165, levels=((15000, .007), (2100, .022), (420, 9)), leaves=(99999, 760, 200), **GROWN,
                more=dict(trunk=.35, stems=((.5, .42, 2.3, .97, .95), (1.9, .46, 2.7, .90, .80), (3.3, .40, 2.2, 1.02, 1.0), (4.9, .48, 2.9, .84, .72)), foot=.50)),
    # three that lean out over the water, to +x
    alder_1=Age(624, (17.8, 18.4), (5.4, 6.0), (2.4, 2.6), .195, levels=((13500, .007), (1900, .022), (380, 9)), leaves=(99999, 700, 190), **GROWN,
                more=dict(trunk=.35, lean=(1.9, .3), stems=((.25, .44, 2.6, .88, .80), (2.5, .42, 1.9, .94, .85)), foot=.44)),
    # one alone, in a wet hollow of the wood
    alder_2=Age(637, (20.0, 20.8), (7.6, 8.2), (3.3, 3.5), .235, levels=((11000, .007), (1400, .022), (260, 9)), leaves=(99999, 620, 170), **GROWN,
                more=dict(trunk=7.5, lean=(-.5, .4), foot=.36, step_=.33)),
    alder_young=Age(652, (6.8, 7.2), (1.9, 2.1), (1.05, 1.2), .048, (0, 1), 1, (0, 0), .5, (.36, .50), True, gap=.15, grid=.014, fat=.022, roots=False, grow=grow, place=place, round_=ROUND, levels=((4200, .0035), (560, .009), (150, 9)), leaves=(99999, 300, 70),
                    more=dict(trunk=.2, stems=((.9, .20, .95, .92, .9), (2.6, .22, 1.1, .80, .8), (4.0, .18, .9, 1.02, 1.), (5.3, .23, 1.3, .70, .7)), foot=.20, roots=8)))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    if only or not ({'leaves', 'bark'} & set(sys.argv)):
        beech.make(AGES, only)
    if 'leaves' in sys.argv or len(sys.argv) < 2:
        sprays.alder(OUT + '/alder_leaves.png')
    if 'bark' in sys.argv or len(sys.argv) < 2:
        bark.alder(OUT, ROUND, 611)

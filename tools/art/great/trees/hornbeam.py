"""The hornbeam, the small grey tree that lives in the shade of the oaks: a trunk folded like a muscle, crooked and low-forked, and thin floors of small pleated leaves.
   python3 hornbeam.py [shapes] [NAMES]    like beech.py, whose skin, roots, shade and levels it uses. leaves, bark: only those"""
import sys
import numpy as np
import beech, bark, sprays
from beech import Age, OUT
from deadwood import turn
from wood import *

THICK0 = .17
ROUND = 2 * np.pi * THICK0


def grow(seed):
    """more: lean (metres its top stands aside), wander (how crooked), arms (how high the strong limbs leave, as a part of BARE to TALL; which way; how long 1 = WIDE), low (thin boughs from below)"""
    A, TALL, BARE, WIDE, THICK = beech.A, beech.TALL, beech.BARE, beech.WIDE, beech.THICK
    m_ = dict(lean=(.6, .3), wander=.10, arms=8, low=6, droop=.20) | A.more
    g = np.random.default_rng(seed)
    fs, gap = A.fs, A.gap
    s = Skeleton()
    top = TALL * .90
    f = np.array([.06, .14, .24, .35, .46, .58, .70, .82, 1.])
    w = np.cumsum(g.normal(0, 1, (len(f), 2)), 0)              # it looked for light in many places, and turned each time
    w = (w - w[-1] * f[:, None]) * m_['wander'] * np.minimum(1, f / .25)[:, None]
    way = smooth_way([(0, -.35, 0), (0, .02, 0)] + [(m_['lean'][0] * q ** 1.3 + x, top * q, m_['lean'][1] * q ** 1.3 + z) for q, (x, z) in zip(f, w)], gap)
    n = len(s.line(way))
    on = lambda y: int(np.argmin(np.abs(way[:, 1] - y)))
    floors, arms = [], []

    def arm(k, a, long, up, deep, fork=True):
        """leaves steeply, then bends over and hangs a little at its end"""
        e, p = turn(a), s.p[k]
        c = np.cross(UP, e) * g.normal(0, .13) * long
        b = [p, p + e * long * .22 + UP * up * .42 + c * .4, p + e * long * .50 + UP * up * .80 + c, p + e * long * .78 + UP * up * .98 + c * .7, p + e * long + UP * (up * 1.02 - m_['droop'] * long * .5) + c * .2]
        ids = s.line(smooth_way(b, gap)[1:], k)
        for t in np.arange(.42 if deep else .30, 1.02, .78 * fs / max(long, 1.2 * fs)):
            i = ids[min(len(ids) - 1, int(t * len(ids)))]
            floors.append((s.p[i] + np.cross(UP, e) * g.normal(0, .45 * fs) + UP * g.uniform(-.05, .22) * fs, fs * g.uniform(.95, 1.5) * (.78 + .3 * t), e))
        if fork:
            for t, o in ((.30, 1), (.52, -1), (.70, 1)):
                if g.random() < .88:
                    o *= flip[0]
                    arm(ids[int(t * len(ids))], a + o * g.uniform(.55, 1.0), long * (1 - t) * g.uniform(.85, 1.15), up * (1 - t) * g.uniform(.5, 1.2), 1, False)
            flip[0] *= -1
        return ids
    flip = [1]
    many = m_['arms']
    a0 = g.random() * 6.28
    for i in range(many):                                      # the strong ones, steep, none opposite another
        q = (i + g.uniform(.0, .5)) / many
        y = BARE + (TALL * .60 - BARE) * q ** 1.15
        a = a0 + i * 2.39996 + g.normal(0, .25)
        arms.append(arm(on(y), a, WIDE * g.uniform(.88, 1.12) * (1 - .22 * q), (TALL - y) * np.interp(q, [0, .25, .5, 1], [.13, .26, .40, .58]) * g.uniform(.8, 1.2), 0))
    y = TALL * .60
    a = a0 + 1.2
    while y < top:                                             # the top: shorter and shorter
        a += 2.39996 + g.normal(0, .3)
        q = (y / TALL - .60) / .32
        arm(on(y), a, WIDE * np.interp(q, [0, 1], [.66, .30]) * g.uniform(.8, 1.15), (TALL - y) * g.uniform(.35, .7), 1, q < .5)
        y += g.uniform(.45, .8) * fs
    for i in range(m_['low']):                                 # thin ones that live in the shade, nearly level
        y = BARE + (TALL * .45 - BARE) * (i + g.random()) / m_['low'] - .2 * BARE
        arm(on(y), a0 + 1.1 + i * 2.39996, WIDE * g.uniform(.45, .80), g.uniform(.05, .35) * WIDE, 1, False)
    for a in g.random() * 6 + np.array([0, 2.2, 4.1]):
        floors.append((way[-1] + (turn(a) * .55 + UP * g.uniform(-.3, .3)) * fs, 1.1 * fs, turn(a)))
    kept = []
    for i in g.permutation(len(floors)):
        c, r, e = floors[i]
        if all(np.linalg.norm((c - o)[[0, 2]]) > .50 * (r + z) or abs(c[1] - o[1]) > .62 * fs for o, z, _ in kept):
            kept.append((c, r, e))
    p = []
    for c, r, e in kept:
        m = int(17 * (r / fs) ** 2)
        a, k = g.random(m) * 2 * np.pi, np.sqrt(g.random(m)) * r
        d = np.stack([np.cos(a) * k, g.normal(0, .07 * fs, m), np.sin(a) * k], 1)
        d[:, 1] -= (d @ e) * .20 + .07 * k * k / fs
        p.append(c + d)
    p = np.vstack(p)
    print('floors', len(kept), 'of', len(floors))
    s.fill(p, gap=gap, lift=0., first=n + 2, near=.85 * gap, seed=seed, reach=2. * fs)
    s.finish(1, n)
    t = np.interp(way[:, 1] / TALL, [-.03, 0, .03, .09, .2, .35, .5, .65, .8, .92], [1.9, 1.5, 1.18, 1.02, .95, .80, .60, .38, .19, .07]) * THICK
    s.thickness(on(BARE), .80 * THICK, tip=.0055 * min(1, fs / .7) ** 1.5)
    s.r[:n] = t
    for c in range(n, len(s.p)):
        u = s.up[c]
        s.r[c] = min(s.r[c] * 1.15, s.r[u] * .66 if u < n else s.r[u])
    return s, way, t, n, []


GROWN = dict(limbs=(0, 1), deep=1, rise=(0, 0), fs=.80, spray=(.62, .88), gap=.20, grid=.020, fat=.030, grow=grow, round_=ROUND)
AGES = dict(
    hornbeam_0=Age(711, (14.0, 14.6), (2.9, 3.2), (3.9, 4.2), .175, levels=((11000, .006), (1900, .018), (260, 9)), leaves=(99999, 620, 150), grip=1.25, **GROWN, more=dict(sink=.05, trunk=5.0, flute=.50, lean=(1.1, -.5), wander=.13)),
    hornbeam_1=Age(728, (10.6, 11.0), (1.7, 1.9), (3.4, 3.7), .150, levels=((10500, .006), (1700, .018), (240, 9)), leaves=(99999, 540, 130), grip=1.25, **GROWN, more=dict(sink=.05, trunk=3.4, flute=.52, lean=(-1.9, .9), wander=.20, arms=7, low=5)),
    hornbeam_old=Age(744, (16.4, 16.9), (2.7, 3.0), (5.4, 5.8), .330, levels=((15000, .007), (2400, .020), (330, 9)), leaves=(99999, 820, 190), **(GROWN | dict(grid=.028, gap=.23, fs=.92)), more=dict(sink=.07, trunk=4.4, flute=.48, lean=(.8, 1.2), wander=.22, arms=10, low=7)),
    hornbeam_young=Age(759, (4.9, 5.2), (.8, .9), (1.35, 1.5), .038, (0, 1), 1, (0, 0), .46, (.38, .52), True, gap=.13, grid=.009, fat=.016, roots=False, grow=grow, round_=ROUND, levels=((2600, .0032), (300, .009), (90, 9)), leaves=(99999, 200, 46),
                       more=dict(trunk=.9, flute=.34, lean=(.35, .2), wander=.06, arms=8, low=4)))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    if only or not ({'leaves', 'bark'} & set(sys.argv)):
        beech.make(AGES, only)
    if 'leaves' in sys.argv or len(sys.argv) < 2:
        sprays.hornbeam(OUT + '/hornbeam_leaves.png')
    if 'bark' in sys.argv or len(sys.argv) < 2:
        bark.hornbeam(OUT, ROUND, 711)

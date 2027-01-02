"""The bushes of the great world's first forest: the hazel, many stems out of one old stool, and the young beech that deer have bitten low and wide for twenty years.
   python3 hazel.py [shapes] [NAMES]    like beech.py, whose skin, shade and levels it uses"""
import sys
import numpy as np
import beech, sprays
from beech import Age, OUT
from wood import *

turn = lambda a: np.array([np.cos(a), 0, np.sin(a)])


def grow(seed):
    """stems that lean out of each other's light, the outer ones far; twigs left and right in turn, all in the plane of their stem"""
    A = beech.A
    m_ = dict(stems=14, leafy=.9, stool=.17) | (A.more or {})
    g = np.random.default_rng(seed)
    s = Skeleton()
    way = smooth_way([np.array(q, float) for q in [(0, -.3, 0), (0, 0, 0), (.02, .16, .01)]], .05)
    n = len(s.line(way))
    t = np.interp(way[:, 1], [-.3, 0, .16], [1.25, 1., .45]) * m_['stool']
    rr = list(t)
    s.body, s.leafy = [], []
    for i in range(6):                                         # the stool: knobs of stems that were cut or died
        a = i * 1.05 + g.normal(0, .25)
        c = turn(a) * m_['stool'] * g.uniform(.5, .95)
        s.body.append((np.array([c - UP * .15, c + UP * g.uniform(.04, .13)]), np.array([.10, .06]) * m_['stool'] / .17, .06))
    k0 = int(np.argmin(np.abs(way[:, 1] - .02)))
    many = m_['stems']
    for i in range(many):
        q = ((i + .5) / many) ** .6                            # 0 in the middle, 1 outside
        a = i * 2.39996 + g.normal(0, .15)
        long = beech.TALL * (1.06 - .30 * q) * g.uniform(.82, 1.08)
        e, c = turn(a), np.cross(UP, turn(a))
        out = beech.WIDE * q * g.uniform(.75, 1.1)
        o = turn(a) * m_['stool'] * (.25 + .85 * q)
        w = g.normal(0, .05, (5, 2)) * long / 3
        k = [o + UP * .0] + [o + e * (out * f ** 1.5 + w[j, 0]) + c * (w[j, 1] + .10 * f) + UP * long * (f - .16 * q * f ** 2.2) for j, f in enumerate((.18, .40, .62, .82, 1.))]
        ids = s.line(smooth_way(k, .11), k0)
        r0 = g.uniform(.019, .034) * (1.05 - .35 * q) * long / 3.4
        r = np.interp(np.linspace(0, 1, len(ids)), [0, .1, .5, 1], [1.15, 1., .66, .16]) * r0
        rr += list(r)
        side = 1
        for j in range(2, len(ids) - 1, 2):
            p = s.p[ids[j]]
            f = j / len(ids)
            if p[1] < m_['leafy'] or g.random() > .75 + .4 * f:
                continue
            side = -side
            d = unit(s.p[ids[j + 1]] - s.p[ids[j - 1]])
            b = unit(c * side + e * g.normal(.25, .35))
            z = long * np.interp(f, [.2, .45, .75, 1], [.13, .21, .16, .07]) * g.uniform(.7, 1.2)
            u = [p, p + (b * .8 + d * .55) * z * .5, p + (b * .95 + d * .55) * z - UP * .06 * z]
            tw = s.line(smooth_way(u, .11)[1:], ids[j])
            rr += list(np.linspace(min(.010, r[j] * .55), .0035, len(tw)))
            s.leafy.append((tw[-1], b * .9 + d * .3))
            if len(tw) > 3:
                s.leafy.append((tw[len(tw) // 2], b * .5 + d * .9))
            if f > .45:
                s.leafy.append((ids[j], d * .7 - b * .7))
        s.leafy.append((ids[-1], e * .6 + UP * .5))
    s.finish(0, n)
    s.power, s.r = 0, np.array(rr)
    return s, way, t, n, []


def place(s, way, fixed, g):
    """broad sprays, nearly level, their tips a little down"""
    A = beech.A
    at, along, nose, size, kind = [], [], [], [], []
    for i, d in s.leafy:
        w = unit(np.array([d[0], np.clip(d[1], -.1, .5) * .5 + g.normal(0, .10), d[2]]))
        e = unit(np.cross(w, UP))
        f = np.cross(e, w)
        roll = g.normal(0, .28)
        at.append(s.p[i] - w * .06)
        along.append(w); nose.append(unit(f * np.cos(roll) + e * np.sin(roll)))
        size.append(g.uniform(*A.spray)); kind.append(sprays.MANY + g.integers(sprays.SMALL) if g.random() < .4 else g.integers(sprays.MANY))
    return at, along, nose, size, kind


def bitten(seed):
    """a low dense heap, never a pointed one: every shoot that deer could reach was bitten and branched again"""
    A = beech.A
    g = np.random.default_rng(seed)
    s = Skeleton()
    T, W = beech.TALL, beech.WIDE
    way = smooth_way([np.array(q, float) for q in [(0, -.2, 0), (.01, .1, 0), (.05, T * .28, -.03), (.02, T * .42, .03)]], .07)
    n = len(s.line(way))
    m = int(A.more['air'])
    y = T * (.06 + .94 * g.random(m) ** 1.25)
    a = g.random(m) * 2 * np.pi
    y *= .80 + .12 * np.sin(a + seed) + .08 * np.sin(a * 3 + 2)      # no point in its middle: several shoots share the top
    r = W * np.interp(y / T, [0, .12, .35, .7, 1], [.80, 1., 1., .80, .45]) * (1 + .16 * np.sin(a * 2 + seed) + .12 * np.sin(a * 5 + seed * 2)) * g.random(m) ** .38
    s.fill(np.stack([np.cos(a) * r, y, np.sin(a) * r], 1), gap=.075, lift=.10, first=2, near=.085, seed=seed, reach=.9)
    s.finish(1, n)
    s.thickness(int(np.argmin(np.abs(way[:, 1] - .08))), A.thick, tip=.0028)
    t = s.r[:n].copy()
    t[way[:, 1] < .08] = A.thick
    s.r[:n] = t
    return s, way, t, n, []


AGES = dict(
    hazel_0=Age(511, (4.3, 4.5), (.9, .9), (1.5, 1.6), .16, (0, 1), 1, (0, 0), .5, (.56, .78), gap=.11, grid=.018, fat=1., levels=((1500, .0025), (220, .008), (60, .016)), roots=False, leaves=(99999, 190, 44),
                grow=grow, place=place, more=dict(stems=15, skin=True)),
    hazel_1=Age(523, (3.0, 3.2), (.6, .6), (1.15, 1.25), .12, (0, 1), 1, (0, 0), .5, (.50, .68), gap=.11, grid=.015, fat=1., levels=((1000, .0025), (160, .007), (50, .013)), roots=False, leaves=(99999, 120, 30),
                grow=grow, place=place, more=dict(stems=10, stool=.12, leafy=.6, skin=True)),
    beech_bush=Age(541, (1.35, 1.45), (.05, .06), (.70, .76), .022, (0, 1), 1, (0, 0), .36, (.24, .34), True, gap=.075, grid=.006, fat=1., levels=((300, .0016), (60, .0045), (20, .009)), roots=False, leaves=(99999, 110, 26),
                   grow=bitten, more=dict(air=900, skin=True)))

if __name__ == '__main__':
    only = [x for x in sys.argv[1:] if x in AGES]
    if 'leaves' not in sys.argv:
        beech.make(AGES, only)
    if 'leaves' in sys.argv or 'shapes' not in sys.argv and not only:
        sprays.hazel(OUT + '/hazel_leaves.png')

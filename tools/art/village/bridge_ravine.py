"""The bridge over the ravine, still being built: ..."""
import numpy as np

import plan as at
import plants
from craft import basket, crate, firewood, fleece, lid, pot, pumpkin, rope, small, turned
from houses import along, blades, gable, hangs, hood, lantern, up3
from kit import Shape, stone, step, tube, unit
from shapes import ONE, Hood, Pile, beam, beam_box, post, quad, sheet, slab, stack

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
high = lambda x, z: float(at.height([[x, z]])[0])


def unfinished():
    """the road goes on, but the bridge over the ravine is still being built: both ends stand, and between them hangs one rope with a basket"""
    p, g = Pile(), np.random.default_rng(14)
    e = at.road.s[-1]
    o = at.road.point(e - 2.6)                                       # where the deck begins
    d = unit(at.road.point(e) - at.road.point(e - 1.))
    n = np.array([-d[1], d[0]])
    y0 = float(at.road_high(e))
    P = lambda x, y, z: up3(o[0] + d[0] * x + n[0] * z, y0 + y, o[1] + d[1] * x + n[1] * z)
    turn = -np.arctan2(d[1], d[0])
    wide = 1.5
    F = np.array(at.L['road_far'][0]) - o
    F = float(F @ d)                                                 # and where the far side begins
    for x0, x1, planks, s in ((-.6, 7.2, 4.6, 1), (F + .6, F - 5.0, F - 2.6, -1)):
        for z in (-wide * .72, wide * .72):                           # two trunks reach out over the edge
            post(p['beam'], P(x0, -.24, z), P(x1 - s * .5 * (z > 0), -.20, z), .17, int(z * 9) + 60)
        for i in range(int(abs(planks - x0) / .27)):
            x = x0 + s * (i + .5) * .27
            slab(p['wood'], P(x, -.02 + .008 * (i * 5 % 3), .04 * (i * 7 % 3 - 1)), [.25, .08, 2 * wide + .2], turn, ONE * [.8 + .06 * (i * 7 % 4), 1, 1, 1])
        for z in (-wide - .12, wide + .12):                           # posts that lean into the wall of the ravine and carry them
            post(p['beam'], P(x0 + s * 1.6, -6.2, z * 1.1), P(x0 + s * 4.4, -.16, z * .72), .15, int(z * 5) + 40)
        a = P(x0 + s * .5, 0, wide + .5)
        post(p['bark'], a - [0, 1., 0], a + [0, 2.5, 0], .13, 21 + s, 7)       # the rope's post
    a, b = P(-.1, 2.45, wide + .5), P(F + .1, 2.45, wide + .5)
    k = np.linspace(0, 1, 15)
    rope = np.stack([a + (b - a) * q - [0, 1.25 * np.sin(np.pi * q), 0] for q in k])
    tube(p['cloth'], rope, np.full(15, .022), 4, 2., plain)
    m = rope[5]
    for q in (-.18, .18):
        post(p['cloth'], m, m + up3(d[0] * q, -.55, d[1] * q), .012, 3, 3)
    tube(p['wood'], [m - [0, y, 0] for y in (.52, .56, .92, .94)], [.34, .36, .27, .02], 9, 2., plain, .02, 5, start=[1, 0, 0])
    tube(p['bark'], [P(-1.9, .20, -1.75), P(-1.9, .20, 0), P(-1.9, .20, 1.85)], [.21, .21, .19], 8, 2., plain, .03, 70, ends=p['end'])      # a trunk for it lies across the road
    p.stops.append([P(-1.9, .20, -1.7), P(-1.9, .20, 1.8), .21])
    for i, (z, y) in enumerate(((3.0, .22), (3.46, .21), (3.92, .22), (3.22, .60), (3.68, .60), (3.45, .97))):      # and more of them in a pile
        tube(p['bark'], [P(-6.0 + .15 * (i % 2), y, z), P(-3.6, y, z), P(-1.4 - .2 * (i % 3), y, z)], [.22, .215, .20], 8, 2., plain, .03, 71 + i, ends=p['end'])
    for z in (3.1, 3.8):
        p.stops.append([P(-5.8, .7, z), P(-1.6, .7, z), .42])
    for i in range(7):                                               # and a heap of planks beside it
        slab(p['wood'], P(-3.6 + .05 * (i * 3 % 4), .05 + .085 * i, -3.0 + .04 * (i * 5 % 3)), [2.6, .07, .9 - .05 * i], turn + .05 * (i % 3 - 1), ONE * [.75 + .06 * (i * 7 % 4), 1, 1, 1])
    p.stops.append([P(-4.6, .4, -3.0), P(-2.6, .4, -3.0), .46])
    return p

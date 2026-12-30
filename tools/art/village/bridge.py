"""The two bridges: the roofed one at the entrance, and the one over the ravine that is still being built."""
import numpy as np

import plan as at
import plants
from craft import basket, crate, firewood, fleece, lid, pot, pumpkin, rope, small, turned
from houses import along, blades, gable, hangs, hood, lantern, up3
from kit import Shape, stone, step, tube, unit
from shapes import ONE, Hood, Pile, beam, beam_box, post, quad, sheet, slab, stack

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
high = lambda x, z: float(at.height([[x, z]])[0])


def bridge():
    """in its own frame: x along it from the camp's side, z to the right. Its sides are closed boards, so no rail crosses a post"""
    p, n, W = Pile(), at.BR_LONG, at.BR['wide'] / 2
    y = lambda x: float(at.deck(np.array([x]))[0])
    k = int(n / .24)
    for i in range(k):                                               # planks across
        x = (i + .5) * n / k
        slope = np.arctan2(y(x + .1) - y(x - .1), .2)
        slab(p['wood'], up3(x, y(x) - .045 + .008 * ((i * 5) % 3), 0), [n / k - .02, .09, 2 * W + .24], 0., ONE * [.82 + .06 * ((i * 7) % 4), 1, 1, 1], tip=slope)
    for s in (-1, 1):
        for a, b in zip(np.linspace(0, n, 7)[:-1], np.linspace(0, n, 7)[1:]):      # the beams under them
            beam(p['beam'], up3(a, y(a) - .20, s * W * .8), up3(b, y(b) - .20, s * W * .8), .22, .22)
        for x in (.1, n / 3, 2 * n / 3, n - .1):                     # piles in the water, and on them the posts of the roof
            post(p['beam'], up3(x, -1.2, s * (W + .02)), up3(x, y(x) - .1, s * (W + .02)), .15, int(x * 10) + 3)
            beam(p['beam'], up3(x, y(x) - .1, s * (W + .02)), up3(x, 3.72 - .10 * abs(x - n / 2), s * (W + .10)), .15)
        for i in range(int(n / .22)):                                # boards side by side, up to the hip
            x = (i + .5) * n / int(n / .22)
            slab(p['wood'], up3(x, y(x) + .44 + .02 * ((i * 3) % 4), s * W), [.21, .98, .05], 0., ONE * [.8 + .06 * ((i * 5) % 4), 1, 1, 1])
    f = along(n / 2, W, 3.42, 3.42, 5.25, .58, .58, .62, .28, (), 0., 1.22, .35)
    def P(u, v):
        a, b, c = f(u, v)
        return a + n / 2, b, c
    r = Hood(P, 19, 15, .30, .06, 51)
    r.thatch(p, rows=4, seed=51, cap=.36), r.hem(p['straw'], .13), r.hem(p['straw'], .13, True)
    lantern(p, up3(n * .5, 4.55, 0), 1.15)
    hangs(p, r)
    for x, s, dye, big in ((n * .30, 1, 'red', .62), (n * .38, 1, 'ochre', .40), (n * .62, -1, 'sage', .85)):      # lost and found: whoever finds a hood on the road hangs it up here
        q = up3(x, y(x) + .90, s * (W - .05))
        post(p['pale'], q + [0, 0, s * .06], q + [0, .03, -s * .07], .016, int(x * 9), 4)
        hood(p, q + [0, .02, -s * .05], up3(1, 0, 0), big, dye, (0, 0, -s), True)
    for x, s, wide, k in ((n - .25, 1, 1.5, 1), (.35, -1, 1.2, 2)):      # ivy climbs over the boards from outside
        plants.climber(p['@'], plants.IVY, lambda t, q_, x=x, s=s, w=wide: up3(x + (t - 1) * w * .5 if x > 1 else x + (t + 1) * w * .5, y(x) + 1.02 - q_, s * (W + .04)), up3(0, 0, s), wide, 1.35, 40 + k)
    m = np.eye(4)
    m[:3, 0], m[:3, 2], m[:3, 3] = [at.BR_DIR[0], 0, at.BR_DIR[1]], [at.BR_SIDE[0], 0, at.BR_SIDE[1]], [at._a[0], 0, at._a[1]]
    return p, m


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

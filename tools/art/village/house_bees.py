"""The beekeeper's round house, itself a straw hive. Its measures are in house_bees.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
floor in the middle, +z out of the front, +x to the right for whoever looks at the front from the street."""
import numpy as np

import craft
import plan as at
import plants
from craft import barrel, basket, bench, bracket, broom, bucket, bunch, climber_on, cloth, crate, door, firewood, heap, ladder, lid, pot, pumpkin, ring, rope, sack, small, tall, turned, turned_disc, window
from houses import along, blades, disc, flap, gable, grass_on, half, hangs, hood, lantern, leaves_of_the_door, lid_down, side_window, stone_channel, up3
from kit import step, tube
from plants import card, clump, climber
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, rect_walls, sheet, slab, stack


def outside(h):
    """round like a hive: rope upon rope of straw. Its door has a small hood of its own"""
    p, R = Pile(), h['round'] + h['wall']
    y, path, rad = 2.02, [], []
    n = 11
    for i in range(n):                                               # each rope a bulge
        t0, t1 = i / n, (i + 1) / n
        for t, out in ((t0 + .012, -.03), ((t0 + t1) / 2, .09), (t1 - .012, -.03)):
            a = t * 1.52
            path.append(up3(.35 * t ** 2, y + 3.55 * np.sin(a), -.12 * t ** 2)), rad.append(max((R + .62) * np.cos(a) ** .8 + out, .10))
    dark = lambda q, t, k: np.stack([np.where(np.arange(len(q)) // 21 % 3 == 1, 1., .62), 0 * t, 0 * t, 0 * t], 1)
    tube(p['straw'], path, rad, 20, 2., dark, .012, 21, start=[1, 0, 0], close=True)
    p.low.append(np.array([[(R + q) * np.cos(a), y, (R + q) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 90) for q in (.1, .35, .62)]))
    rng = [[(R + .62) * np.cos(a), y + .02, (R + .62) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 21)]
    inn = [[(R - .1) * np.cos(a), y + .45, (R - .1) * np.sin(a)] for a in np.linspace(0, 2 * np.pi, 21)]
    sheet(p['straw'], np.stack([rng, inn], 1).astype(float), np.array([0, -1., 0]), c=np.tile([.6, 0, 0, 0], (21, 2, 1)))
    # its smoke comes out of the top like bees do
    turned(p['clay'], up3(.36, y + 3.40, -.12), [(.34, 0), (.24, .12), (.17, .42), (.23, .46), (.23, .54), (.15, .54)], 9, 0., False, .03, 3)
    p.smoke.append([up3(.36, y + 3.95, -.12), .35])
    a0 = np.pi / 2
    da = .62 / R
    ks = np.concatenate([np.linspace(a0 + da, a0 + 2 * np.pi - da, 29)])
    ring_ = lambda q, ys: np.stack([[[q * np.cos(k), y_, q * np.sin(k)] for y_ in ys] for k in ks]).astype(float)
    P = ring_(R, (-.7, -.1, .5, 1.1, 1.75, 2.55))
    sheet(p['plaster'], P, P * [1, 0, 1])
    P = ring_(R + .09, (-.8, -.1, .42))
    sheet(p['field'], P, P * [1, 0, 1])
    P = np.stack([ring_(R + .09, (.42,))[:, 0], ring_(R - .02, (.44,))[:, 0]], 1)
    sheet(p['field'], P, np.array([0, 1., 0]))
    door(p, 0., 1.24, 2.05, R - .22, 'wood', arch=.35, hole=.11, frame=None)
    for x in (-.70, .70):
        beam(p['beam'], up3(x, -.1, R - .02), up3(x, 2.15, R - .02), .18, .18)
    r = Hood(gable(.75, .55, 2.16, .85, .6, .3, .28, 1.5, 0, 0, (.5, .6, 0.)), 9, 9, .16, .03, 23)
    q = Pile()
    r.thatch(q, rows=2, lift=.05, rag=.03, seed=23, cap=.20, fringe=(.04, .10)), r.hem(q['straw'], .09)
    q.bend(lambda v: v + [0, 0, R - .05])
    q.into(p, np.eye(4))
    for a, sd in ((.02, 5), (2.55, 6)):                              # two round eyes
        o = up3(np.cos(a), 0, np.sin(a))
        m = o * (R + .03) + [0, 1.32, 0]
        turned_disc(p['glow:room'], m, .27, 10, o), ring(p['beam'], m + o * .02, .30, .055, 10, o)
        p.lamps.append((m + o * .5, .45))
    lantern(p, up3(.98, 2.24, R + .22), .8)
    post(p['iron'], up3(.98, 2.25, R - .25), up3(.98, 2.25, R + .24), .014, 2, 4)
    p.stops.append([up3(-R - .97, 1.2, .8), up3(-R - .1, 1.2, 2.6), .28])
    slab(p['pale'], up3(-R - .55, .62, 1.7), [.5, .07, 2.4], .45)     # a bank with three real hives
    for x, z in ((-R - .72, 1.33), (-R - .38, 2.05)):                # its legs stand between the hives, never under one: with the board that would draw a cross
        slab(p['field'], up3(x, .3, z), [.40, .60, .34], .45)
    for k, (x, z) in enumerate(((-R - .85, .95), (-R - .55, 1.7), (-R - .2, 2.4))):
        pts = []
        for i in range(6):                                           # wound of ropes like the house
            a = (i + .5) / 6 * 1.45
            b0, b1 = i / 6 * 1.45, (i + 1) / 6 * 1.45
            pts += [(.26 * np.cos(b0) ** .7, .66 + .52 * np.sin(b0)), (.275 * np.cos(a) ** .7 + .012, .66 + .52 * np.sin(a))]
        tube(p['straw'], [up3(x, y_, z) for _, y_ in pts], [q_ for q_, _ in pts], 10, 2., craft.plain, .01, 30 + k, start=[1, 0, 0], close=True)
        o = up3(-.62, 0, .78) if k < 2 else up3(-.5, 0, .85)
        turned_disc(p['iron:char'], up3(x, .725, z) + o * .272, .032, 6, o)
        slab(p['pale'], up3(x, .675, z) + o * .30, [.16, .02, .10], np.arctan2(o[0], o[2]))
    # candles of their wax hang to dry beside the door, honey stands on the step below
    a, b = up3(-1.72, 1.86, R * .86), up3(-1.02, 1.86, R * .99)
    beam(p['pale'], a, b, .035)
    for q in (a, b):
        rope(p, q, up3(q[0], 2.12, q[2] - .02), 0., .008, n=2)
    for k in range(2):
        bunch(p, a + (b - a) * (.30 + .42 * k) - [0, .02, 0], 'candle', .44, k)
    m = up3(-1.50, 0, R * .98)
    slab(p['pale'], m + [0, .40, 0], [.92, .06, .34], -.42), slab(p['field'], m + [0, .17, 0], [.5, .44, .26], -.42)
    p.stops.append([m, .40, None])
    for k in range(4):
        q = m + np.array([(k - 1.5) * .20 * np.cos(.42), .43, (k - 1.5) * .20 * np.sin(.42)])
        turned(p['clay:onion' if k % 2 else 'clay'], q, [(.05, 0), (.075, .05), (.072, .12), (.05, .15), (.058, .17)], 8, k, False)
        turned(p['cloth:cream'], q, [(.075, .15), (.068, .18), (.0, .195)], 8, k, True)
    # everything that blooms, for the bees
    g = np.random.default_rng(24)
    for k in range(26):
        a = np.radians(np.linspace(-62, 232, 26)[k]) + .04 * g.normal()
        if abs(np.angle(np.exp(1j * (a - np.pi / 2)))) < .60 or abs(np.angle(np.exp(1j * (a - 2.62)))) < .30:
            continue
        o = up3(np.cos(a), 0, np.sin(a))
        q = o * (R + .42 + .22 * g.random())
        kind = (plants.LAVENDER, plants.LAVENDER, plants.DAISY, plants.POPPY)[int(g.integers(4))]
        clump(p['@'], kind, q, .62 + .2 * g.random(), .46 + .14 * g.random(), g.random() * 3, 2, 70 + k, .45)
    tall(p, [((R + .22) * np.cos(a), 0, (R + .22) * np.sin(a)) for a in np.radians((-52, -38, -10, 6, 20, 200, 214, 226))], 7, 1.6)
    P = lambda t, y_: up3((R + .02) * np.cos(-.9 - t * .32), 2.05 - y_, (R + .02) * np.sin(-.9 - t * .32))
    climber(p['@'], plants.ROSE, P, up3(np.cos(-.9), 0, np.sin(-.9)), 0, 2.0, 5)
    return p

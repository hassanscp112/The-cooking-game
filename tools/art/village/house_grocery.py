"""The grocery: an old tree grows through its roof. Its measures are in house_grocery.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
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
    """an old tree grows out of its roof, vegetables grow on it"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.30, 3.0, 1.75, .65, .5, 1.28, -.35, .05, (2.2, .55, -.9), .45, .06, .22, .10), 21, 19, .32, .06, 7)
    r.thatch(p, rows=5, seed=7), r.hem(p['straw'])
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, None, False, jambs=p['beam'], foot=p['field'])
    for x in (-3.44, -1.25, .35, 3.05, 3.42):                      # uprights only, nothing crosses them
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(r.under(x, d)) + .05, d + .02), .17, .09)
    beam(p['pale'], up3(2.95, .86, d + .24), up3(.45, .86, d + .24), .50, .08)
    slab(p['stone'], up3(-2.15, -.03, d + .45), [1.9, .16, .9])
    lantern(p, up3(-.45, 2.95, d + .75), 1.1)
    post(p['iron'], up3(-.45, 2.94, d + .75), up3(-.45, float(r.under(-.45, d + .75)), d + .75), .012, 1, 4)
    flap(p, h, 'green', 8), leaves_of_the_door(p, h, 'green', -2.9, -1.4, 2.35, 9, (2.2, 2.97))
    p.stops.append([up3(.6, .10, d + 1.05), up3(2.7, .10, d + 1.05), .32])
    for x, y, fill, many, big, turn, k in ((.78, .02, 'cabbage', 4, .12, .06, 1), (1.62, .0, 'onion', 16, .060, -.05, 2), (2.46, .03, 'turnip', 13, .070, .08, 3)):      # this morning's crates, tipped so that one sees into them
        slab(p['pale'], up3(x, y + .02, d + .90), [.62, .10, .10], turn, ONE * [.7, 1, 1, 1])
        crate(p, up3(x, y + .07, d + 1.05), (.72, .27, .52), turn, fill, many, big, k, .16)
    # the biggest pumpkin of the year is the sign of the house, and nobody may buy it
    pumpkin(p, up3(3.52, -.05, d + .78), .43, 5), pumpkin(p, up3(3.02, -.03, d + .62), .22, 6), pumpkin(p, up3(3.86, -.05, d + 1.20), .19, 7)
    p.stops.append([up3(3.5, 0, d + .78), .50, .55])
    # and over the door hangs a carrot out of wood, as long as a leg
    e = bracket(p, up3(-3.06, 2.72, d + .06), .82)
    m = e - [0, .12, 0]
    rope(p, e, m, 0., .009, n=2)
    tube(p['plaster:pumpkin'], [m, m - [0, .03, 0], m - [0, .16, 0], m - [0, .45, .01], m - [0, .78, .03], m - [0, .98, .05]], [.05, .115, .135, .105, .058, .008], 8, 2., craft.plain, .05, 3)
    for k in range(5):
        a = 1.257 * k
        o = up3(np.cos(a), 0, np.sin(a))
        tube(p['green'], [m, m + o * .05 + [0, .09, 0], m + o * .16 + [0, .13, 0]], [.018, .030, .004], 4, 2., craft.plain)
    # strings of what keeps through the winter, along the edge over the hatch
    for k, (x, kind, long) in enumerate(((.62, 'onion', .52), (.98, 'chilli', .44), (2.55, 'garlic', .50), (2.86, 'onion', .40), (-1.02, 'garlic', .46), (-.80, 'herb', .50), (.12, 'herb', .52))):
        y = 2.98 + .05 * (k % 3)
        post(p['iron'], up3(x, y, d + .02), up3(x, y + .02, d + .20), .010, k, 4)
        bunch(p, up3(x, y + .01, d + .18), kind, long, k)
    broom(p, up3(-1.02, .02, d + .42), up3(-.92, 1.52, d + .08), 3)
    # beds on the sunny side of the roof: boards that hold earth
    n = r.n
    for i in (4, 6, 8):
        for k in (3,):
            a, b = r.out[i - 1, k - 1] * .5 + r.out[i - 1, k] * .5, r.out[i + 1, k - 1] * .5 + r.out[i + 1, k] * .5
            nn = n[i, k]
            dr = (b - a) / np.linalg.norm(b - a)
            beam_box(p['earth'], (a + b) / 2 + nn * .14, dr, nn, np.cross(dr, nn), [np.linalg.norm(b - a) * .80, .26, .62])
            low = np.cross(dr, nn)
            low = low if low[1] < 0 else -low
            beam_box(p['pale'], (a + b) / 2 + nn * .16 + low * .33, dr, nn, low, [np.linalg.norm(b - a) * .86, .36, .05])
            for j, x in enumerate(np.linspace(-.36, .36, 4)):
                q = (a + b) / 2 + dr * np.linalg.norm(b - a) * x + nn * .27 + low * .08
                if i == 6:
                    clump(p['@'], plants.LEEK, q, .42, .46, j, 2, j, .6)
                elif i == 4:
                    plants.cabbage(p, q, .17, 60 + j)
                else:
                    clump(p['@'], plants.CARROT, q, .46, .34, j, 2, j, .5)
    p.stops.append([up3(-w - 1.0, 0, .6), .30, None])
    ladder(p, up3(-w - 1.15, 0, .6), up3(-w + .75, 3.80, .5), .42, 11)      # the way up to them
    barrel(p, up3(-w - .42, .0, 1.72), .33, .80, 'water', 2), bucket(p, up3(-w - .95, .0, 1.95), .15, .25, 4, water=False)
    stack(p['field'], (-w + .9, -d + .8), 3.5, 5.6, .38, .25, 9, (-.12, 0))
    p.smoke.append([up3(-w + .78, 5.6, -d + .8), .5])
    # sacks and baskets at the shady wall, and what climbs there
    sack(p, up3(w + .32, .0, 1.55), .24, .58, 1), sack(p, up3(w + .30, .0, 1.02), .22, .50, 2), sack(p, up3(w + .62, .0, 1.28), .22, .40, 3)
    p.stops.append([up3(w + .40, 0, 1.3), .48, .5])
    climber_on(p, plants.IVY, up3(w, 2.25, -.6), (0, 0, -1), (1, 0, 0), 2.3, 2.3, 8)
    climber_on(p, plants.ROSE, up3(-w, 2.2, -1.4), (0, 0, 1), (-1, 0, 0), 2.0, 2.2, 9)
    tall(p, [(-w - .30, 0, -.3 - .42 * k) for k in range(5)], 3, 1.75, (0, 2, 1))
    x, z, rr = h['tree']                                             # the tree: its trunk stands inside, the crown is over the roof
    trunk = [up3(x - .02, 3.0, z + .02), up3(x, 3.6, z + .06), up3(x + .06, 4.3, z + .10), up3(x + .25, 5.4, z + .08), up3(x + .20, 6.6, z - .10), up3(x + .32, 7.9, z - .05)]
    tube(p['bark'], trunk, [rr * .95, rr * .90, rr * .82, rr * .62, rr * .42, rr * .16], 9, 2., craft.plain, .07, 5)
    q = turned(p['straw'], up3(x + .01, 0, z + .06), [(rr * 1.9, 3.95), (rr * 1.5, 4.12), (rr * 1.05, 4.40)], 10, 1, False, .06, 3, (.08, .05))      # a collar of straw, so that no rain runs down its neck
    import leaves
    g, twigs = np.random.default_rng(8), []
    for k in range(8):
        a, y = .5 + 2.4 * k, 4.75 + .38 * k
        f = np.array([np.interp(y, [t[1] for t in trunk], [t[i] for t in trunk]) for i in range(3)])
        long = (2.5 - .19 * k) * (.85 + .3 * g.random())
        o = up3(np.cos(a), 0, np.sin(a))
        e = f + o * long + [0, long * (.42 + .2 * g.random()), 0]
        m = (f + e) / 2 + [0, .16, 0] + .12 * g.normal(size=3)
        tube(p['bark'], [f, m, e], [.15 - .011 * k, .10 - .008 * k, .035], 6, 2., craft.plain, .06, 20 + k, close=True)
        twigs += [(e, (e - m) / np.linalg.norm(e - m), 1.05), (m, (e - f) / np.linalg.norm(e - f), .95)]
    for k in range(5):
        a = 2.4 * k + 1.
        twigs.append((trunk[-1 - (k > 2)] + up3(np.cos(a) * .5, .1, np.sin(a) * .5), craft.unit(up3(np.cos(a), .5, np.sin(a))), 1.15))
    p['@'].take(plants.moved(leaves.boughs(twigs, 41, 2)))
    return p

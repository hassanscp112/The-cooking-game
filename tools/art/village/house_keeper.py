"""The bridge keeper's narrow house. Its measures are in house_keeper.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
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
    """the bridge keeper lives high and narrow and leans over the road; the long tip of the hood carries the lantern that shows the way"""
    p, (w, d) = Pile(), half(h)
    def P(u, v):
        x, y, z = gable(w, d, 4.15, 3.1, 1.0, .55, .42, 1.2, .0, .0, (2.4, -.45, .3), .1, .10, .15, .08)(u, v)
        k = step(.50, 0., u) * (1 - np.abs(v)) ** 1.6                  # the peak runs out into a long tip that bows down again
        return x + .55 * k, y + .55 * k - 1.1 * k ** 4, z + 1.5 * k ** 1.5
    r = Hood(P, 21, 17, .28, .05, 13)
    r.thatch(p, rows=5, seed=13, cap=.34), r.hem(p['straw'], .13)
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, {'front': [(-.9, .25, 0., 2.2), (.55, 1.35, 3.0, 3.9)], 'right': [(-.5, .4, 1.1, 1.9)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -.325, 1.15, 2.2, d - .18, 'wood', hole=.10)
    window(p, .95, 3.45, .8, .9, d - .15, shut=('green', 2.9, 2.5), box=[(plants.DAISY, .5, .36), (plants.POPPY, .5, .34)], seed=2)
    side_window(p, w, 1.5, -.05, .8, .9, 5)
    for x in (-w + .09, w - .09):                                    # below the long beam only the corners, above it one that leans: upright over the door it would read as a cross from afar
        beam(p['beam'], up3(x, .2, d + .03), up3(x, 2.54, d + .03), .17, .09)
    beam(p['beam'], up3(-w + .30, 2.70, d + .03), up3(-.10, float(r.under(-.10, d)) - .05, d + .03), .15, .09)
    beam(p['beam'], up3(-w, 2.62, d + .06), up3(w, 2.62, d + .06), .20, .16)
    stack(p['field'], (-w + .1, -.5), -.6, 7.4, .62, .27, 15, (.35, .1))
    p.smoke.append([up3(-w + .45, 7.4, -.4), .5])
    p.stops.append([up3(-w + .1, 0, -.5), .66, None])
    # it keeps the village's lanterns: some wait on their hooks for the evening, and one of them is always being mended
    for k, x in enumerate((.62, 1.06, 1.50)):
        a = up3(x, 2.30, d)
        tube(p['iron'], [a, a + [0, .03, .12], a + [0, -.02, .20]], [.014, .012, .008], 4, 2., craft.plain)
        lantern(p, a + [0, -.03, .19], .72, k == 1)
    bench(p, up3(.62, 0, d + .36), up3(1.86, 0, d + .36), .44, .32, under=True)
    p.stops.append([up3(w + .20, 0, -d - .20), .30, None])
    lantern(p, up3(1.50, .86, d + .34), .80, False)
    pot(p, up3(.95, .44, d + .36), .10, .20, stuff='copper')            # oil
    # the long ladder for the lamps lies on pegs along the wall, planks for the bridge stand beside it
    for z in (-1.4, .2, 1.45):
        if z != .2:
            post(p['beam'], up3(w - .02, .92, z), up3(w + .22, .96, z), .035, 3, 5)
    ladder(p, up3(w + .13, .98, -1.95), up3(w + .13, .98, 1.85), .36, 10)
    for k in range(5):
        slab(p['wood'], up3(w + .10 + .07 * k, .95 + .04 * (k * 3 % 4), -d - .10 - .22 * (k % 2)), [.05, 2.5 - .2 * (k * 2 % 3), .24], .05 * k - .1, ONE * [.72 + .07 * k, 1, 1, 1], tip=-.06)
    p.stops += [[up3(w + .22, 0, -1.9), up3(w + .22, 0, 1.8), .22]]
    e = r.inn[0, 8]
    post(p['iron'], e + [0, -.42, -.1], e + [0, .05, -.1], .015, 1, 4)
    lantern(p, e + [0, -.42, -.1])
    climber_on(p, plants.IVY, up3(-w, 3.9, .75), (0, 0, 1), (-1, 0, 0), 1.7, 2.6, 6), climber_on(p, plants.IVY, up3(-w, 2.3, .95), (0, 0, 1), (-1, 0, 0), 1.6, 2.2, 7)
    climber_on(p, plants.IVY, up3(-1.42, 2.4, d + .02), (-1, 0, 0), (0, 0, 1), .8, 2.3, 8)
    tall(p, [(-w - .35, 0, .1), (-w - .30, 0, -1.4)], 5, 1.5, (1, 2))
    lean = lambda v: v + np.stack([.028 * v[:, 1], 0 * v[:, 1], .072 * v[:, 1]], 1)      # straight, so that boards stay on their wall
    p.bend(lean)
    return p

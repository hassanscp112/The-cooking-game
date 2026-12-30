"""The long low house, its straw pulled down over its eyes. Its measures are in house_sleeper.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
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
    """long and low; its straw hangs down over its eyes, and only over the door it is pushed up a little"""
    p, (w, d) = Pile(), half(h)
    f = along(w, d, 1.42, .75, 4.15, .95, .85, .65, .45, [(1.35, 1.25, 1.24)], -.2, 1.45, .7)
    def P(u, v):                                                     # and one end runs out into the tip of a nightcap
        t = np.minimum(u / .74, 1)
        x, y, z = f(t, v)
        k = np.clip((u - .74) / .26, 0, 1)
        small = np.maximum((1 - k) ** .8, .10)
        cy = 2.6 + (.95 - 2.6) * k ** 1.7
        return x + 2.5 * np.sin(k * 1.9) / np.sin(1.9), np.where(k > 0, cy + (y - 2.6) * small + .35 * np.sin(np.pi * k), y), np.where(k > 0, z * small + .5 * k ** 1.5, z)
    r = Hood(P, 29, 17, .38, .07, 17)
    r.thatch(p, rows=5, lift=.085, rag=.09, seed=17, fringe=(.08, .22), cap=.46)
    hangs(p, r)
    tip = r.out[-1].mean(0)
    from kit import stone
    stone(p['fleece'], tip - [0, .30, 0], np.array([.66, .66, .66]), 5, 1., None, 0., 34)      # and on it a ball of wool
    rect_walls(p['plaster'], h, r.under, {'front': [(.75, 1.95, 0., 1.98), (-2.4, -1.5, .75, 1.35)], 'left': [(-.45, .45, .8, 1.5)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, 1.35, 1.2, 1.98, d - .18, 'green', hole=.09, hinge=1)
    window(p, -1.95, 1.05, .9, .6, d - .15, shut=('green', .55, .75), seed=3)      # its eyes are nearly closed
    side_window(p, -w, 1.15, 0., .9, .7, 6, ('green', .5, 2.6))
    lantern(p, up3(2.35, 2.06, d + .26), .8)
    post(p['iron'], up3(2.35, 2.07, d - .02), up3(2.35, 2.08, d + .28), .014, 2, 4)
    stack(p['field'], (-w + 1.6, -.35), 2.6, 5.1, .50, .34, 19, (-.15, 0))
    p.smoke.append([up3(-w + 1.45, 5.1, -.35), .28])
    p.stops += [[up3(-2.75, .23, d + .5), up3(-1.05, .23, d + .5), .22], [tip * [1, 0, 1], .36, None]]
    slab(p['wood'], up3(-1.9, .42, d + .5), [2.1, .07, .42])         # the bench under the eave
    for x in (-2.75, -1.05):
        slab(p['field'], up3(x, .17, d + .5), [.24, .46, .34])
    for x, a in ((.98, .12), (1.20, -.05)):                          # slippers before the door, as long as a forearm
        m = up3(x, .02, d + .52)
        tube(p['cloth:red'], [m + up3(0, .055, -.16), m + up3(0, .060, 0), m + up3(a * .3, .075, .13), m + up3(a * .5, .12, .20)], [.055, .072, .070, .02], 7, 2., craft.plain, 0., 1, start=[1, 0, 0], close=True)
    # a pumpkin plant has climbed up on the roof. Nobody woke up in time to stop it
    way = [(-w - .55, .0, d + .10), (-w - .35, .7, d + .32)] + [tuple(r.on(u, v, .13)[0]) for u, v in ((.10, -.80), (.17, -.52), (.26, -.40), (.36, -.46), (.45, -.34), (.50, -.12))]
    tube(p['bark:leaf'], at.curve(np.array(way), .35), np.linspace(.045, .012, len(at.curve(np.array(way), .35))), 5, 2., craft.plain, .1, 3)
    g = np.random.default_rng(18)
    for k, (u, v) in enumerate(((.08, -.84), (.12, -.68), (.17, -.56), (.23, -.38), (.29, -.46), (.35, -.40), (.41, -.50), (.46, -.32), (.50, -.14), (.32, -.30), (.20, -.70), (.44, -.58))):
        q, n = r.on(u, v, .10)
        clump(p['@'], plants.PUMPKIN, q, .85 + .3 * g.random(), .46 + .16 * g.random(), g.random() * 3, 2, 60 + k, .38, .66)
    for u, v, q in ((.145, -.62, .27), (.31, -.38, .34), (.475, -.42, .23)):
        m, n = r.on(u, v, .05)
        pumpkin(p, m - [0, q * .20, 0], q, int(u * 100), .0)
    for k in range(3):
        clump(p['@'], plants.PUMPKIN, up3(-w - .55 + .35 * k, 0, d + .20 + .1 * k), .8, .5, k, 2, 80 + k, .36, .66)
    pumpkin(p, up3(-w - .72, -.03, d + .62), .26, 12)
    # its quilt airs over the low roof behind the house, and a pillow lies on the bench
    stone(p['cloth:cream'], up3(-2.45, .46, d + .47), np.array([.52, .20, .36]), 7, 2., None, .05, 26, .15)
    firewood(p, up3(-w + 1.3, 0, -d - .02), 2.2, .62, .40, np.pi, 5, False)
    climber_on(p, plants.ROSE, up3(w - .75, 1.7, d + .02), (-1, 0, 0), (0, 0, 1), 1.4, 1.5, 11)
    tall(p, [(w + .30, 0, -.2), (w + .34, 0, -.75), (w + .28, 0, .35)], 2, 1.5, (0, 1))
    return p

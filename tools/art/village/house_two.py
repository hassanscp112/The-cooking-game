"""Two neighbours under one roof, one half combed and one half shaggy. Its measures are in house_two.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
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
    """two neighbours under one roof who do not agree: one half combed and sharp, the other shaggy, lower and full of tufts"""
    p, (w, d) = Pile(), half(h)
    m = .4                                                           # where one ends and the other begins
    def part(x0, x1, eave, ridge, sharp, rough, seed, brow, thick, over, nu):
        W = (x1 - x0) / 2
        f = along(W, d, eave, 1.75, ridge, over, .55, .0, .0, [brow], 0., sharp, .0)
        def P(u, v):
            x, y, z = f(u, v)
            return x + (x0 + x1) / 2, y, z
        return Hood(P, nu, 15, thick, rough, seed)
    neat = part(-w - .5, m + .05, 1.95, 4.95, 1.12, .012, 31, (-2.05 - (-w - .5 + m + .05) / 2, 1.0, .45), .26, .6, 11)
    wild = part(m - .05, w + .7, 1.55, 4.45, 1.5, .10, 33, (2.55 - (w + .7 + m - .05) / 2, 1.05, .85), .46, .95, 13)
    neat.thatch(p, rows=6, lift=.045, rag=.0, seed=31, cap=.36, fringe=(.05, .06)), wild.thatch(p, rows=4, lift=.12, rag=.22, seed=33, cap=.5, fringe=(.12, .36), wild=.6), hangs(p, neat, wild)
    def under(x, z):
        y = np.where(np.asarray(x) < m, neat.under(x, z), wild.under(x, z))
        return float(y) if y.ndim == 0 else y
    rect_walls(p['plaster'], h, under, {'front': [(-2.65, -1.45, 0., 2.1), (-.85, -.15, 1.1, 1.8), (1.95, 3.15, 0., 2.05)], 'left': [(-.4, .4, 1.1, 1.9)], 'right': [(-.4, .4, 1.0, 1.7)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -2.05, 1.2, 2.1, d - .18, 'blue', arch=.10), door(p, 2.55, 1.2, 2.05, d - .18, 'wood', arch=.4, hole=.12, hinge=1)
    window(p, -.5, 1.45, .7, .7, d - .15, shut=('blue', 2.95, 2.95), box=[(plants.DAISY, .34, .30), (plants.DAISY, .34, .30)], seed=4)
    side_window(p, -w, 1.5, 0., .8, .8, 7, ('blue', 2.95, 2.95), [(plants.DAISY, .36, .30), (plants.DAISY, .36, .30)])
    side_window(p, w, 1.35, 0., .8, .7, 8, ('wood', 2.4, None))
    lantern(p, up3(1.5, 1.75, d + .35), .85)
    post(p['iron'], up3(1.5, 1.76, d - .02), up3(1.5, 1.76, d + .37), .014, 2, 4)
    for x in (-w + .09, m, w - .12):
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(under(x, d)), d + .02), .17, .09)
    stack(p['field'], (-w + 1.2, -.5), 3.2, 6.3, .36, .30, 35, (-.35, 0), 7)      # their chimneys lean away from each other
    stack(p['field'], (w - 1.0, -.6), 2.6, 5.6, .52, .30, 36, (.55, .1))
    p.smoke += [[up3(-w + .85, 6.3, -.5), .3], [up3(w - .45, 5.6, -.5), .65]]
    # on the left everything has its place: the wood by the ruler, four pots with the same flower, the broom on its nail
    firewood(p, up3(-w - .02, 0, -1.15), 1.55, 1.18, .40, -np.pi / 2, 3, True)
    for k in range(4):
        pot(p, up3(-1.22 + .36 * k, .0, d + .34), .125, .24, (plants.POPPY, .34, .36), 5)
    p.stops.append([up3(-1.2, 0, d + .34), up3(-.14, 0, d + .34), .16])
    broom(p, up3(-3.05, .42, d + .10), up3(-3.05, 1.86, d + .07), 4)
    turned_disc(p['iron'], up3(-3.05, 1.80, d + .11), .03)
    for k in range(6):                                               # a line of white stones shows where the one ends
        from kit import stone
        stone(p['plaster:snow'], up3(m + .02 * (-1) ** k, -.02, d + .34 + .27 * k), np.array([.20, .16, .20]), 5, 2., None, .15, 14, .4)
    # and on the right nothing has: the wood has slid down, a pot is broken, something grows out of the roof
    firewood(p, up3(w + .02, 0, -.95), 1.7, 1.0, .50, np.pi / 2, 4, False)
    g = np.random.default_rng(37)
    for k in range(7):
        a, q = g.random() * 6.28, up3(w + .75 + .5 * g.random(), .08, -1.6 + 1.5 * g.random())
        dr = up3(np.cos(a), 0, np.sin(a)) * .2
        tube(p['bark'], [q - dr, q + dr], [.085, .08], 6, 2., craft.plain, .1, k, close=True)
    pot(p, up3(1.40, .0, d + .40), .17, .28, (plants.WEED, .5, .5), 6), pot(p, up3(1.06, .0, d + .62), .13, .20, None, 7, 'clay', True)
    tube(p['clay'], [up3(.80, .10, d + .95), up3(.98, .11, d + 1.10)], [.12, .09], 8, 2., craft.plain, .05, 3)
    barrel(p, up3(3.62, -.02, d + .40), .30, .72, 'water', 7, True, (.10, .05))
    ladder(p, up3(w + 1.05, 0, .95), up3(w + .22, 2.75, .70), .40, 8, (2, 5))
    p.stops.append([up3(w + .9, 0, .92), .28, None])
    for k in range(9):
        q, n = wild.on(.1 + .85 * g.random(), -.75 * g.random())
        clump(p['@'], (plants.WEED, plants.DAISY, plants.FLAT)[k % 3], q, .5, .34, g.random() * 3, 2, 90 + k, .5)
    grass_on(p, wild, 60, 38, (.05, .95), .8, .28)
    for k in range(5):
        clump(p['@'], (plants.WEED, plants.WEED, plants.POPPY)[k % 3], up3(w - .1 + .42 * k * .5, 0, d + .35 + .3 * (k % 2)), .8, .62, k, 2, 100 + k, .4)
    climber_on(p, plants.IVY, up3(1.18, 1.75, d + .02), (-1, 0, 0), (0, 0, 1), .75, 1.7, 13)
    climber_on(p, plants.IVY, up3(.9, 2.0, -d), (-1, 0, 0), (0, 0, -1), 2.2, 1.9, 14), climber_on(p, plants.IVY, up3(2.9, 1.9, -d), (-1, 0, 0), (0, 0, -1), 2.2, 1.7, 15)
    return p

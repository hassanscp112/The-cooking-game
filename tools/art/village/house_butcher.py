"""The butcher: a cold house of thick field stone. Its measures are in house_butcher.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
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
    """the cold house: thick field stone half dug into the slope, a sod of grass for a hood, pulled down so far that no sun comes in"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.15, 1.95, 1.15, .55, .42, 1.75, .25, .0, (1.5, -.1, .4), .10, .12), 15, 17, .40, .07, 3)
    r.put(p['grass'], p['earth']), r.hem(p['straw'], .17)
    hangs(p, r)
    rect_walls(p['field'], h, r.under, None, False, low=-1.6, jambs=p['field'])
    stack(p['field'], (w - .7, -d + .9), 3.0, 4.75, .46, .32, 5, (.1, -.05))
    p.smoke.append([up3(w - .6, 4.75, -d + .85), .45])
    post(p['beam'], up3(-w - .20, -.05, d + .60), up3(-w - .10, 2.35, d + .42), .11, 1)
    post(p['beam'], up3(w + .18, -.6, d + .60), up3(w + .08, 2.35, d + .42), .12, 2)
    p.stops += [[up3(-w - .20, 0, d + .60), .13, None], [up3(w + .18, 0, d + .60), .14, None]]
    beam(p['pale'], up3(2.10, .86, d + .22), up3(.10, .86, d + .22), .46, .08)      # the board of the hatch
    beam_box(p['beam'], up3(1.1, 2.24, d + .02), [1, 0, 0], [0, 1, 0], [0, 0, 1], [2.3, .20, .16])
    beam_box(p['beam'], up3(-1.55, 2.47, d + .02), [1, 0, 0], [0, 1, 0], [0, 0, 1], [2.0, .24, .18])
    lantern(p, up3(-.32, float(r.inn[0, 9][1]) - .18, d + .62))
    slab(p['stone'], up3(-1.55, -.02, d + .45), [1.9, .16, .9])
    flap(p, h, 'blue', 4), leaves_of_the_door(p, h, 'blue', -2.3, -.8, 2.35, 5)
    p.stops.append([up3(w + .42, 0, -.325), .36, None])
    stone_channel(p, up3(-w - .08, .98, -.325), up3(-w + .47, .95, -.325)), stone_channel(p, up3(w - .3, .86, -.325), up3(w + .75, .80, -.325))
    # the sign: a cleaver as long as an arm, cut out of a board
    e = bracket(p, up3(-2.75, 2.62, d), .80)
    m = e - [0, .16, 0]
    rope(p, e, m, 0., .009, n=2)
    beam_box(p['pale'], m - [0, .19, 0], [0, 1, 0], [0, 0, 1], [1, 0, 0], [.38, .075, .05], ONE * [.6, 1, 1, 1])
    b = [[0, -.36, -.06], [0, -.40, .30], [0, -.94, .28], [0, -1.0, -.10], [0, -.40, -.11]]
    for sg in (-1, 1):
        for i in (1, 2, 3):
            q = np.array([b[0], b[i], b[i + 1]], float) * [1, 1, 1] + m + [.022 * sg, 0, 0]
            q = q if np.cross(q[1] - q[0], q[2] - q[0])[0] * sg > 0 else q[::-1]
            p['stone'].tris([q], [q[:, [2, 1]] / 2.], [np.tile(ONE, (3, 1))])
    for i in range(1, 5):
        u, v = np.array(b[i % 5], float) + m, np.array(b[(i + 1) % 5], float) + m
        quad(p['stone'], [u - [.022, 0, 0], u + [.022, 0, 0], v + [.022, 0, 0], v - [.022, 0, 0]], [[0, 0], [.02, 0], [.02, .2], [0, .2]], ONE * [.8, 1, 1, 1], (u + v) / 2 - m + [0, .68, -.09])
    # the grindstone: its owner whets the cleaver out here when nobody comes
    x, z = 2.62, d + .52
    for sg in (-1, 1):
        beam_box(p['beam'], up3(x + sg * .17, .24, z), [0, 1, 0], [1, 0, 0], [0, 0, 1], [.66, .09, .16])
    slab(p['wood'], up3(x, .10, z), [.30, .09, .62])
    a = np.linspace(0, 2 * np.pi, 15)
    e = np.stack([0 * a, np.sin(a), np.cos(a)], 1) * .31 + up3(x, .56, z)
    for i in range(14):
        quad(p['stone'], [e[i] - [.06, 0, 0], e[i] + [.06, 0, 0], e[i + 1] + [.06, 0, 0], e[i + 1] - [.06, 0, 0]], [[0, i * .06], [.06, i * .06], [.06, i * .06 + .06], [0, i * .06 + .06]], ONE, e[i] - up3(x, .56, z))
    turned_disc(p['stone'], up3(x + .06, .56, z), .31, 14, (1, 0, 0)), turned_disc(p['stone'], up3(x - .06, .56, z), .31, 14, (-1, 0, 0))
    p.stops.append([up3(x, 0, z), .40, .86])
    bucket(p, up3(2.18, .0, d + .86), .15, .26, 2)
    # a fleece airs over a pole at the sunny wall
    a, b = up3(w + .62, 1.62, 1.55), up3(w + .66, 1.60, -.02)
    for q in (a, b):
        post(p['bark'], q * [1, 0, 1] - [0, .5, 0], q + [0, -.02, 0], .05, int(q[2] * 10) + 40, 6)
        p.stops.append([q * [1, 0, 1], .10, None])
    p.stops.extend([(a + (b - a) * k) * [1, 0, 1], .16, None] for k in (.2, .4, .6, .8))
    beam(p['bark'], a + [0, 0, .03], b - [0, 0, .03], .07)
    for sg, long in ((1, .88), (-1, .72)):
        craft.fleece(p, (a + b) / 2 + [sg * .05, .05, .02], (0, 0, 1), 1.05, long, 6 + sg, (sg, 0, 0))
    barrel(p, up3(-w - .52, .0, .95), .30, .74, 'stone', 3, False)
    # what grows on the sod, and what climbs out of the slope
    g = np.random.default_rng(31)
    for k in range(34):
        u, v = .06 + .78 * g.random(), g.uniform(-.86, .86)
        q, n = r.on(u, v)
        kind = [(plants.DAISY, .55, .34), (plants.WEED, .5, .30), (plants.FLAT, .5, .26), (plants.POPPY, .5, .34)][int(g.random() * 3.3)]
        clump(p['@'], kind[0], q, kind[1] * (.8 + .5 * g.random()), kind[2] * (.8 + .5 * g.random()), g.random() * 3, 2, k, .5)
    grass_on(p, r, 150, 32)
    climber_on(p, plants.IVY, up3(w, 2.0, -1.0), (0, 0, -1), (1, 0, 0), 1.9, 2.1, 3)
    climber_on(p, plants.IVY, up3(-w, 2.1, .55), (0, 0, 1), (-1, 0, 0), 1.6, 1.5, 4)
    return p

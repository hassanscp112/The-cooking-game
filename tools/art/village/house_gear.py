"""The cooking gear barn, shingled with old pans. Its measures are in house_gear.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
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
    """a dark barn for everything one cooks with. Its hood is shingled with old pans and lids, its chimney is a kettle"""
    p, (w, d) = Pile(), half(h)
    r = Hood(gable(w, d, 2.85, 3.2, 2.5, .8, .55, 1.38, .4, .0, (2.6, .20, 1.6), .75, .05, .25, .15), 21, 21, .24, .05, 11)
    r.put(p['copper'] if PLAIN[0] else p['wood'], p['wood']), r.hem(p['copper'], .13)
    hangs(p, r)
    rect_walls(p['wood'], h, r.under, None, False, jambs=p['beam'], foot=p['field'])
    for x in (-w + .1, .75, 1.65, 3.75, w - .1):
        beam(p['beam'], up3(x, .1, d + .03), up3(x, float(r.under(x, d)) + .05, d + .03), .22, .10)
    g = np.random.default_rng(4)
    for i in range(1, len(r.out) - 2):                               # pans, lids and trays, laid like shingles
        for k in range(1, r.out.shape[1] - 2):
            if g.random() < .06 or PLAIN[0]:
                continue
            m = r.out[i:i + 2, k:k + 2].mean((0, 1))
            rr = .30 + .16 * g.random()
            old = g.random()
            up = .05 + .03 * ((i + k) % 2)
            disc(p['copper' if old < .55 else 'iron' if old < .85 else 'copper:dark'], m + r.n[i, k] * up, r.n[i, k], rr, .05, 9, g.random() * 6)
            if (i * 7 + k * 3) % 5 == 0:                               # a lid still has its knob
                q = m + r.n[i, k] * (up + .05)
                tube(p['wood'], [q - r.n[i, k] * .01, q + r.n[i, k] * .05, q + r.n[i, k] * .09], [.022, .042, .036], 6, 2., craft.plain, close=True)
    m = up3(3.6, 0, -2.75)                                          # the kettle: belly, spout with the smoke, lid
    y0 = 4.35
    rings = [(.34, y0 - .35), (.36, y0), (.80, y0 + .15), (.98, y0 + .55), (.86, y0 + 1.0), (.46, y0 + 1.28), (.40, y0 + 1.34), (.50, y0 + 1.40), (.16, y0 + 1.62), (.12, y0 + 1.80)]
    turned(p['copper'], m, rings, 13, 0., True, .015, 1)
    turned(p['iron'], m, [(.80, y0 + .10), (.86, y0 + .15), (.86, y0 + .20), (.80, y0 + .22)], 13, 0., False)
    tube(p['copper'], [m + [.8, y0 + .45, .1], m + [1.35, y0 + .75, .15], m + [1.55, y0 + 1.35, .15], m + [1.8, y0 + 1.7, .15]], [.22, .17, .13, .16], 8, 2., craft.plain, 0., 2)
    a = np.linspace(.25, np.pi - .25, 9)                               # its handle, thrown back
    tube(p['iron'], [m + up3(-.18 - .35 * np.sin(q), y0 + 1.05 + .75 * np.sin(q), .86 * np.cos(q)) for q in a], np.full(9, .035), 5, 2., craft.plain)
    p.smoke.append([m + up3(1.86, y0 + 1.78, .15), .8])
    beam(p['beam'], up3(.05, float(r.under(0., d + 1.2)) - .08, d + 2.05), up3(.05, float(r.under(0., d + .2)) - .08, d - .4), .20, .24)      # the hoist: a beam under the peak
    post(p['cloth:brown'], up3(.05, 3.6, d + 1.75), up3(.05, float(r.under(0., d + 1.2)) - .1, d + 1.75), .022, 1, 4)
    turned(p['copper'], up3(.05, 0, d + 1.75), [(.12, 3.02), (.30, 3.06), (.40, 3.30), (.36, 3.52), (.41, 3.58), (.38, 3.60), (.33, 3.50)], 12, 0., False, .02, 3)
    lid(p['iron'], up3(.05, 0, d + 1.75), .35, 3.48, 12, 0., .4)
    slab(p['stone'], up3(-.9, -.03, d + .5), [3.4, .16, 1.0])
    lantern(p, up3(1.2, 2.75, d + .5), 1.2)
    beam(p['iron'], up3(1.2, 2.78, d), up3(1.2, 2.78, d + .62), .05)
    beam(p['pale'], up3(3.60, .86, d + .22), up3(1.80, .86, d + .22), .46, .08)
    flap(p, h, 'wood', 12)
    # the gate is one big board on two wheels. It hangs from a rail and covers the post behind it
    beam(p['beam'], up3(-4.62, 3.02, d + .12), up3(.62, 3.02, d + .12), .10, .20)
    for i in range(9):
        x = -4.50 + (i + .5) * .235
        beam_box(p['pale:brown' if i in (2, 6) else 'wood'], up3(x, 1.50, d + .20 + .008 * (i % 2)), [0, 1, 0], [1, 0, 0], [0, 0, 1], [2.78 - .05 * (i * 5 % 3) / 2, .222, .05], ONE * [.70 + .30 * g.random(), 1, 1, 1])
    for x in (-4.1, -2.8):
        a = 2 * np.pi * np.arange(10) / 9
        e = up3(x, 3.02, d + .24) + np.stack([np.cos(a), np.sin(a), 0 * a], 1) * .15
        for i in range(9):
            quad(p['iron'], [e[i] - [0, 0, .03], e[i] + [0, 0, .03], e[i + 1] + [0, 0, .03], e[i + 1] - [0, 0, .03]], [[0, 0], [.03, 0], [.03, .05], [0, .05]], ONE, e[i] - up3(x, 3.02, d + .24))
        turned_disc(p['iron'], up3(x, 3.02, d + .27), .15, 9)
    ring(p['iron'], up3(-2.62, 1.15, d + .26), .09, .016)
    # pots stand in each other by the wall, the smallest one on top of all. A ladle for giants leans beside them
    m = up3(4.30, 0, d + .62)
    y = 0.
    for k, (q, t) in enumerate(((.40, .44), (.33, .34), (.26, .27), (.19, .20), (.13, .14))):
        turned(p[('iron', 'copper', 'iron', 'copper', 'copper')[k]], m + up3(.03 * np.sin(k * 2.), y, .02 * np.cos(k * 3.)), [(q * .80, 0), (q * .97, t * .25), (q, t * .92), (q * 1.08, t * .94), (q * 1.08, t), (q * .94, t)], 11, k, False)
        lid(p['iron'], m + up3(.03 * np.sin(k * 2.), y, .02 * np.cos(k * 3.)), q * .95, t * .96, 11, k, .35)
        y += t * .86
    p.stops.append([m, .46, y])
    a, b = up3(-w - .52, .16, 1.2), up3(-w - .10, 2.75, 1.0)
    tube(p['wood'], [a + (b - a) * t for t in (.08, .5, 1.)], [.045, .038, .042], 6, 2., craft.plain, .04, 4, close=True)
    turned(p['copper'], a - [.05, .20, 0], [(.05, 0), (.22, .05), (.30, .18), (.31, .30), (.28, .30), (.20, .10)], 11, 0., False)
    p.stops.append([a * [1, 0, 1], .34, None])
    # tongs, ladles and lids hang in a row under the eave, where the wind makes them knock
    for side, x, n_ in ((1, w + .20, 7),):
        rail = up3(x, 2.42, 1.6), up3(x, 2.42, -1.5)
        beam(p['beam'], *rail, .06)
        for q in rail:
            post(p['iron'], q, q * [1, 0, 1] + [-.05, float(r.under(x - .05, q[2])), 0], .014, 1, 4)
        for k in range(n_):
            z = 1.3 - k * .43
            t = up3(x, 2.40, z)
            long = .42 + .10 * (k * 5 % 3)
            if k % 3 == 1:                                          # a lid
                post(p['cloth:brown'], t, t - [0, .14, 0], .008, k, 3)
                m = t - [0, .34, 0]
                disc(p['copper'], m, np.array([1., 0, 0]), .20, .05, 11), disc(p['copper'], m, np.array([-1., 0, 0]), .20, .02, 11)
            else:
                post(p['iron'], t, t - [0, long, 0], .013, k, 4)
                turned(p['copper' if k % 2 else 'iron'], t - [0, long + .08, 0], [(.02, 0), (.075, .02), (.085, .08), (.07, .08), (.05, .03)], 8, k, False)
    # coal for the hearth, and iron that still has to become something
    crate(p, up3(-w - .55, 0, -1.2), (.95, .52, .80), np.pi / 2, None, seed=8)
    q = Pile()
    g2 = np.random.default_rng(6)
    from kit import stone
    for k in range(26):
        stone(p['iron:char'], up3(-w - .55 + g2.uniform(-.30, .30), .30 + .24 * g2.random(), -1.2 + g2.uniform(-.38, .38)), np.array([.18, .15, .16]) * (.8 + .6 * g2.random()), k, .5, None, 0., 8)
    p.stops.append([up3(-w - .55, 0, -1.2), .55, .6])
    barrel(p, up3(-w - .45, 0, 2.35), .32, .82, 'water', 5)
    for k in range(5):
        post(p['iron'], up3(-w - .36 + .05 * k, .0, .20 + .07 * k), up3(-w - .10, 1.5 + .22 * (k * 3 % 4), .10 + .11 * k), .016, k, 4)
    climber_on(p, plants.IVY, up3(w, 2.6, -2.3), (0, 0, -1), (1, 0, 0), 2.0, 2.6, 12)
    return p

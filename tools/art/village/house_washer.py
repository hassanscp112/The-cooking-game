"""The washer's house. Its measures are in house_washer.json, its place in layout.json. outside(h) gives a Pile in the frame of the house: zero on the
floor in the middle, +z out of the front, +x to the right for whoever looks at the front from the street."""
import numpy as np

import craft
import plan as at
import plants
from craft import barrel, basket, bench, bracket, broom, bucket, bunch, climber_on, cloth, crate, door, firewood, fleece, heap, ladder, lid, pot, pumpkin, ring, rope, sack, small, tall, turned, turned_disc, window
from houses import along, blades, disc, flap, gable, grass_on, half, hangs, hood, lantern, leaves_of_the_door, lid_down, side_window, stone_channel, up3
from kit import step, tube, unit
from plants import card, clump, climber
from shapes import ONE, PLAIN, Hood, Pile, beam, beam_box, post, quad, rect_walls, sheet, slab, stack


def outside(h):
    """washes the hoods of everybody. Its own is turned up at the front like one that got wet"""
    p, (w, d) = Pile(), half(h)
    def P(u, v):
        x, y, z = gable(w, d, 2.15, 2.6, 1.0, .65, .45, 1.42, .35, .0, (1.9, 1.35, .7), .0, .06, .12, .12)(u, v)
        k = step(.13, 0., u)
        return x * (1 + .06 * k), y + .55 * k * (1 - .35 * np.abs(v)), z + .02 * k
    r = Hood(P, 21, 17, .30, .05, 41)
    r.thatch(p, rows=5, seed=41, cap=.38), r.hem(p['straw'], .13)
    hangs(p, r)
    rect_walls(p['plaster'], h, r.under, {'front': [(-1.75, -.55, 0., 2.1), (.45, 1.25, 1.0, 1.85)], 'back': [(-.4, .5, 1.1, 1.8)], 'left': [(-.4, .4, 1.1, 1.8)]}, False, jambs=p['beam'], foot=p['field'])
    door(p, -1.15, 1.2, 2.1, d - .18, 'blue', hole=.10)
    window(p, .85, 1.42, .8, .85, d - .15, shut=('blue', 2.75, 2.95), seed=9)
    side_window(p, -w, 1.45, 0., .8, .7, 10, ('blue', 2.8, 2.9))
    for x in (-w + .09, w - .09):
        beam(p['beam'], up3(x, .1, d + .02), up3(x, float(r.under(x, d)), d + .02), .17, .09)
    stack(p['field'], (w - .5, -.9), 2.2, 5.5, .40, .27, 43, (.1, .2))
    p.smoke.append([up3(w - .4, 5.5, -.7), .5])
    p.stops.append([up3(1.6, 0, d + 1.15), .58, .58])
    m = up3(1.6, 0, d + 1.15)
    turned(p['wood'], m, [(.50, 0), (.60, .50), (.60, .58), (.55, .58), (.53, .40)], 12, 0., False)      # the tub
    for y in (.12, .44):
        q = np.interp(y, [0, .5], [.50, .60])
        turned(p['iron'], m, [(q, y - .03), (q + .018, y - .028), (q + .022, y + .028), (q, y + .03)], 12, 0., False)
    lid(p['plaster:snow'], m, .54, .47, 12, 0.)                      # foam
    g = np.random.default_rng(42)
    from kit import stone
    for k in range(9):
        a, q = 2.4 * k, .42 * np.sqrt((k + .4) / 9)
        stone(p['plaster:snow'], m + [np.cos(a) * q, .45, np.sin(a) * q], np.array([.24, .17, .22]) * (.7 + .5 * g.random()), k, 2., None, .1, 12)
    b = m + up3(-.18, .40, -.10)                                       # the ribbed board stands in it
    d_ = np.array([-.20, .95, -.25])
    d_ = d_ / np.linalg.norm(d_)
    s_ = np.cross(d_, [0, 0, 1])
    s_ = s_ / np.linalg.norm(s_)
    beam_box(p['pale'], b + d_ * .22, d_, s_, np.cross(d_, s_), [.62, .36, .03])
    for k in range(6):
        beam_box(p['pale'], b + d_ * (.05 + .07 * k) + np.cross(d_, s_) * .02, s_, d_, np.cross(d_, s_), [.30, .028, .03], ONE * [.8, 1, 1, 1])
    # pegs along the wall: whose hood hangs here is being washed today. And three pots of dye, a drop of each beside them
    for k, (x, dye, s) in enumerate(((-2.12, 'red', .9), (-.28, 'ochre', .75), (.08, 'blue', 1.0))):
        q = up3(x, 1.86, d + .06)
        post(p['pale'], q - [0, 0, .06], q + [0, .03, .08], .018, k, 5)
        hood(p, q + [0, .03, .05], up3(1, 0, 0), s, dye, (0, 0, 1), True)
    for k, (x, dye) in enumerate(((.42, 'red'), (.82, 'ochre'), (1.22, 'blue'))):
        q = up3(x, 0, d + .36)
        turned(p['iron'], q, [(.11, 0), (.17, .08), (.18, .22), (.155, .28), (.175, .30), (.150, .30), (.145, .24)], 10, k, False)
        lid(p['cloth:' + dye], q, .15, .25, 10, k)
    p.stops.append([up3(.42, 0, d + .36), up3(1.22, 0, d + .36), .20])
    basket(p, up3(2.42, 0, d + 1.30), .30, .30, None, 5)
    for k, dye in enumerate(('red', 'cream', 'ochre', 'sage')):
        stone(p['cloth:' + dye], up3(2.42 + .10 * np.sin(k * 2.), .24, d + 1.30 + .10 * np.cos(k * 2.)), np.array([.34, .22, .30]), 50 + k, 2., None, .1, 14)
    p.stops.append([up3(2.42, 0, d + 1.30), .32, .38])
    bucket(p, up3(.86, 0, d + 1.42), .16, .28, 3)
    # lavender goes into every basket
    for k in range(5):
        clump(p['@'], plants.LAVENDER, up3(w + .34, 0, 1.5 - .62 * k), .7, .55, k, 2, 110 + k, .45)
    climber_on(p, plants.ROSE, up3(w, 2.1, .7), (0, 0, -1), (1, 0, 0), 2.4, 2.1, 17)
    climber_on(p, plants.ROSE, up3(-w, 2.1, -1.45), (0, 0, 1), (-1, 0, 0), 1.4, 2.0, 18)
    return p


plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
high = lambda x, z: float(at.height([[x, z]])[0])


def yard(p):
    """the washer's lines: from the house to forked poles, and everybody's hoods on them"""
    h = at.HOUSES['washer']
    g = np.random.default_rng(6)
    d = h['inside'][1] / 2 + h['wall']
    wash = (('red', .8), ('sage', 1.05), ('ochre', .55)), (('blue', 1.), ('butcher', 1.), ('brown', .9)), (('mauve', .85), ('red', .45), ('ochre', 1.05))
    for (x0, x1, zz), hang in zip(((-1.9, -2.6, 5.2), (.3, .0, 5.7), (2.3, 2.7, 5.0)), wash):      # so high that a cook runs under them
        a, b = at.outof(h['at'], h['turn'], [[x0, -d - 2.5]])[0], at.outof(h['at'], h['turn'], [[x1, -d - zz]])[0]
        ya, yb = high(*a) + 3.05, high(*b) + 3.0
        for k, (e, y) in enumerate(((a, ya), (b, yb))):
            p.stops.append([up3(e[0], 0, e[1]), .09, None])
            post(p['bark'], up3(e[0], high(*e) - .3, e[1]), up3(e[0], y + .06, e[1]), .055, 30 + int(x0 * 3) + 7 * k, 6)
        t = np.linspace(0, 1, 9)
        path = np.stack([a[0] + (b[0] - a[0]) * t, ya + (yb - ya) * t - .16 * np.sin(np.pi * t), a[1] + (b[1] - a[1]) * t], 1)
        tube(p['cloth:brown'], path, np.full(9, .012), 3, 2., plain)
        dr = unit(b - a)
        for k, (dye, s) in zip(np.linspace(.2, .8, 3), hang):
            m = np.array([np.interp(k, t, path[:, i]) for i in range(3)])
            if dye == 'butcher':                                       # the butcher's fleece needs twice the soap and the whole middle of the line
                fleece(p, m, up3(dr[0], 0, dr[1]), 1.0, 1.15, 61, up3(-dr[1], 0, dr[0]))
            else:
                hood(p, m, up3(dr[0], 0, dr[1]), s * 1.1, dye)

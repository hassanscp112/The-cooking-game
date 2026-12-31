"""Household things alone on plain boards before a plain wall, to look at each from 40 cm: writes game/village/two/tests/tmp/bench.glb, which tests/look.tscn shows with BENCH=1.
    python3 bench.py"""
import math
import os

import numpy as np

import make_two as mk
import two
from hand import Bag, fine
from household import home as h
from light import Lamp
from make_two import Glb, light, make


def table():
    b = Bag(5)
    b.lamps, b.doors = [], []
    b.box((0, -.02, .3), (2.6, .02, 1.6), 'grey', 0, 0, 0), b.quads([[(-2.6, 0, -.6), (2.6, 0, -.6), (2.6, 1.6, -.6), (-2.6, 1.6, -.6)]], [[(0, 0), (5, 0), (5, -1.6), (0, -1.6)]], 'plaster')
    h.curtains(b, (-1.95, 1.40, -.6), .9, 1.05, 'linen', 1), h.curtain(b, (-1.15, 1.40, -.6), .30, 1.0, 1, 'wool', 4, tie=0)
    h.rug(b, (-1.75, 0, .75), 1.3, .85, seed=2), h.braided_rug(b, (-.35, 0, 1.15), .52, .36, seed=3)
    for k, kind in enumerate(('clog', 'slipper', 'boot')):
        h.shoes(b, (-.75 + .28 * k, 0, .12), kind, seed=k, turn=.3)
    h.shoes(b, (.15, 0, .2), 'boot', 'dark', 8, 2.2, .7, .2)
    for k, kind in enumerate(('sage', 'rosemary', 'chives', 'basil', 'flowers', 'ivy', 'seedlings')):
        h.plant(b, (-.75 + .30 * k, .16 if kind == 'ivy' else 0, -.35), .07, kind, k)
    b.box((.75, .08, -.35), (.06, .08, .06), 'wood')
    h.books(b, (1.62, 0, -.45), .55, 3), h.pile_of_books(b, (2.05, 0, -.3), 4, 2, .3), h.open_book(b, (1.45, 0, -.05), seed=1, what='plant', turn=.15), h.papers(b, (1.80, 0, .0), 4, 1, -.1), h.scroll(b, (2.1, 0, .05), seed=1, turn=.4), h.ink(b, (1.63, 0, -.12), 1)
    h.top(b, (.50, 0, .25), turn=.7), h.blocks(b, (.75, 0, .22), seed=1), h.ball(b, (.98, 0, .20)), h.ring_tower(b, (1.20, 0, .25)), h.toy_cart(b, (.72, 0, .52), seed=1, turn=.2)
    h.wool_ball(b, (1.45, 0, .35), .055, 'wool', 1), h.wool_ball(b, (1.55, 0, .50), .045, 'indigo', 2, 1.), h.spool(b, (1.75, 0, .32)), h.spool(b, (1.80, 0, .38), tile='indigo', lies=True, turn=.8), h.pincushion(b, (1.72, 0, .50)), h.scissors(b, (1.62, 0, .33), turn=.5), h.sewing_box(b, (2.10, 0, .40), seed=1, turn=-.2), h.knitting(b, (1.35, 0, .70), seed=1)
    b.lamps += [Lamp((-1.3, 1.5, 1.2), 1.1), Lamp((1.3, 1.5, 1.2), 1.1)]
    return b


if __name__ == '__main__':
    b = table()
    p, u, t, bl, s = b.all()
    print(len(p), 'made')
    p, u, bl, t, s = fine(p, u, bl, t, s, .5)
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, 48, 1)
    v, uv, c, w, tri = mk.thin(*mk.corners(p, u, bl, t, s, l), mk.OFF, t[:, 0] == make.ROPE)
    print(len(tri), 'left')
    glb = Glb(2048)
    glb.add('Bench', v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=c, uv2=w)
    out = os.path.join(two.HERE, '..', '..', 'game', 'village', 'two', 'tests', 'tmp')
    os.makedirs(out, exist_ok=True)
    glb.save(os.path.join(out, 'bench.glb'))

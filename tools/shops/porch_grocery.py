"""What stands before the grocery, under its lower roof: crates and baskets full of what came from the fields this morning, sacks, a broom, strings of onions and garlic. The same things
as inside, made with the same set, because one looks at them from just as close. Its own piece: game/village/grocery/front.glb, drawn by grocery.gd up to 20 m, further away nobody sees them.
The roof, the wall and the light of the two lanterns: tools/art/village/house_grocery.py. In the house's frame, metres.   python porch_grocery.py [--quick]"""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import light
import make
import plain
import foods
from hand import UP, Bag, fine, place, v3
from household import cloth, crocks, home
from light import Door, Lamp
from sdfkit import Glb
from tiles import NAMES

D = 4.45                                                       # the outer face of the front wall
SKY = 4.4                                                      # how much day comes in under the roof

PUMPKINS = (6.55, 2.35, .47), (7.22, 1.86, .27), (6.02, 3.12, .22), (7.14, 2.86, .19)      # x, how far before the wall, half as wide as they are. house_grocery.py has the same: feet stop there


def ground(x, z):
    """how high the grass is there, seen from the floor of the house"""
    sys.path.insert(0, os.path.join(HERE, '..', 'art', 'village'))
    import plan
    h = plan.HOUSES['grocery']
    return float(plan.height(plan.outof(h['at'], h['turn'], [[x, z]]), feet=False)[0]) - h['high']


def under(x, out):
    """how high the lower roof's belly is there, as in porch() of house_grocery.py"""
    k = (out + .02) / 2.07
    return 3.86 - 1.24 * k ** .92 + (.07 * math.sin(x * .9 + 1) - .05 * math.cos(x * 2.1)) * k - .24 + .06 * k


def goods():
    b = Bag(41)
    # a trestle with two boards, the front one low: one looks down into what lies on it
    for x in (-.52, .92):
        b.plank((x, 0, D + .60), (x, .385, D + .60), .50, .055, (1, 0, 0), 'grey', 1, .006, wob=.03)
        b.plank((x, 0, D + .21), (x, .765, D + .21), .20, .055, (1, 0, 0), 'grey', 1, .006, wob=.03)
    for z, y, wide in ((D + .60, .41, .58), (D + .24, .79, .36)):
        for k in range(2):
            b.plank((-.68, y, z + (k - .5) * wide / 2), (1.08, y, z + (k - .5) * wide / 2), wide / 2 - .008, .045, UP, 'grey', 2, .008, wob=.03)
    y = .435
    for k, (x, what, many, tile) in enumerate(((-.27, 'pepper', 24, 'wood'), (.62, 'beetroot', 46, 'grey'))):
        crocks.crate(b, (x, y, D + .60), (.36, .15, .24), (.03, -.04)[k], tile=tile, seed=11 + k, straw=.045)
        crocks.heap(b, what, (x, y + .055, D + .60), .315, .195, many, 5 + k, square=True, turn=(.03, -.04)[k])
    y = .815
    for k, (x, what, many, r) in enumerate(((-.38, 'onion', 10, .165), (.14, 'lemon', 13, .145), (.68, 'tomato', 17, .170))):
        crocks.basket(b, (x, y, D + .245), r, .13, handle=.15 if k == 1 else None, floor=.05, turn=.6 * k)
        crocks.heap(b, what, (x, y + .05, D + .245), r - .022, r - .022, many, 9 + k)
    # under the board of the hatch, where they are out of the way: two sacks still tied, and a basket so full that one has rolled off
    crocks.shut_sack(b, (2.12, 0, D + .27), .22, .56, 3, (.02, .02)), crocks.shut_sack(b, (2.60, 0, D + .26), .205, .47, 4, (-.05, .03))
    crocks.basket(b, (3.20, 0, D + .34), .23, .20, floor=.10)
    crocks.heap(b, 'potato', (3.20, .10, D + .34), .205, .205, 22, 3)
    crocks.food(b, 'potato', (2.88, .035, D + .50), 1.1)
    # the biggest pumpkins of the year sit beside the steps in the grass, and nobody may buy them
    for k, (x, out, r) in enumerate(PUMPKINS):
        v, *_ = foods.model('pumpkin', True)
        foods.into(b, 'pumpkin', place((x, ground(x, D + out) - .035 * r / .3, D + out), 1.7 * k, (.10, -.16, .2, -.1)[k], .08 * (-1) ** k, r / .071), (7, 4, 3, 2.5)[k])
    # left of the door two pots on the bench: what grows in them comes from house_grocery.py. And the broom, beside the open leaf
    for k, x in enumerate((-4.86, -4.34)):
        home.pot(b, (x, .46, D + .40 + .04 * (k % 2)), .125, .20, seed=k + 2, saucer=False)
    cloth.broom(b, (-1.33, 0, D + .13), 0, 3)
    # strings of what keeps through the winter, along the roof, high enough for every hat
    for k, (x, kind, long) in enumerate(((-4.25, 'garlic', .46), (-.10, 'onion', .48), (.30, 'chili', .46), (.72, 'garlic', .44), (4.52, 'garlic', .48), (4.80, 'onion', .44))):
        out = .46 if abs(x) < 1.2 else .60
        top = v3(x, under(x, out) - .13, D + out)
        b.tube([top + UP * .17, top + UP * .02], .006, 5, 'rope')
        crocks.chilies(b, top, long, k, near=.7) if kind == 'chili' else crocks.braid(b, top, long, kind, k, near=.5)
    return b


def round_it():
    """the wall, the floor and the roof, only to throw shade and to give light back"""
    b = Bag(3)
    q = lambda *p: b.quads([p], [[(0, 0), (1, 0), (1, 1), (0, 1)]], 'plaster')
    q((-5.6, 0, D + 2.3), (5.6, 0, D + 2.3), (5.6, 0, D), (-5.6, 0, D)), q((-9, -.75, D + 6), (9, -.75, D + 6), (9, -.75, D - 2), (-9, -.75, D - 2))
    for x0, x1, y0, y1 in ((-5.6, -3.7, 0, 4), (-1.7, 1.35, 0, 4), (4.25, 5.6, 0, 4), (-3.7, -1.7, 2.45, 4), (1.35, 4.25, 0, .95), (1.35, 4.25, 2.2, 4)):
        q((x0, y0, D), (x1, y0, D), (x1, y1, D), (x0, y1, D))
    q((-5.1, under(0, 0), D), (5.4, under(0, 0), D), (5.4, under(0, 2.05), D + 2.05), (-5.1, under(0, 2.05), D + 2.05))
    return b.all()[0]


def seen(p):
    """what somebody can see who stands, crouches or walks before the house: never the backs, never what lies buried"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(5)
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
    m = p.mean(1)
    dots = np.stack([m] + [m + (p[:, k] - m) * .86 for k in range(3)], 1) + f[:, None] * .0015
    see = np.zeros(len(p), bool)
    for x in np.arange(-6.2, 8.4, .45):
        for z in (.62, 1.25, 2.6, 4.2):
            for y in (.9, 1.35, 1.75):
                e = np.array([x, y, D + z]) + r.uniform(-.12, .12, 3)
                if -.75 < x < 1.15 and z < 1.:
                    e[2] = D + 1.0
                i = np.nonzero(~see & (np.sum((e - m) * f, 1) > 0))[0]
                o = dots[i].reshape(-1, 3)
                q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
                see[i] = (q < 0).reshape(len(i), -1).any(1)
    return see


def lit(b, rays, bounces, longest, off, fair):
    p, u, t, bl, s = b.all()
    p, u, bl, t, s = fine(p, u, bl, t, s, longest)
    out = [Door((0, 4.6, D + 7.0), (9, 0, 0), (0, 4.6, 0), (0, 0, -1), SKY)]
    lamps = [Lamp((-.62, under(-.62, .95) - .45, D + .95), .9), Lamp((4.92, under(4.92, 1.) - .45, D + 1.0), .8)]
    l = light.shine(p, u, t, bl, s, lamps, out, rays, bounces, more=round_it())
    loud = np.isin(t[:, 0], [i for i, q in enumerate(NAMES) if q.startswith(('food', 'more')) or q in ('pot', 'pour')])
    l[loud] *= .66 ** 2
    l[np.isin(t[:, 0], [NAMES.index('sack'), NAMES.index('linen')])] *= .62 ** 2
    k = seen(p)
    p, u, bl, t, s, l = (q[k] for q in (p, u, bl, t, s, l))
    small = np.isin(t[:, 0], [NAMES.index('rope')]) | np.isin(s, list(set(getattr(b, 'fine', ())) | set(Bag.fine)))
    return make.thin(*make.corners(p, u, bl, t, s, l), off, small, np.isin(t[:, 0], make.FOOD), fair)


def run(quick):
    v, uv, c, w, tri = lit(goods(), *((24, 1) if quick else (128, 2)), .34, .02, .008)
    with plain.simpler():                                      # and once more for weak phones
        b = goods()
    V, UV, C, W, TR = lit(b, *((24, 1) if quick else (96, 2)), .7, .02, .06)
    g = Glb(2048)
    make.add(g, 'Front', v, uv, c, w, tri, weak=(V, UV, C, W, TR, np.zeros_like(V) + [0, 1, 0]))
    f = os.path.join(HERE, '..', '..', 'game', 'village', 'grocery', 'front.glb')
    g.save(f)
    print('front: %d triangles, for weak phones %d, %.2f MB' % (len(tri), len(TR), os.path.getsize(f) / 1e6))


if __name__ == '__main__':
    run('--quick' in sys.argv)

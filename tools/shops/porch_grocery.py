"""What stands before the grocery, under its lower roof: crates and baskets full of what came from the fields this morning, sacks, a broom, strings of onions and garlic on the wall. The same things
as inside, made with the same set, because one looks at them from just as close. Its own piece: game/village/grocery/front.glb, drawn by grocery.gd up to 20 m, further away nobody sees them.
What lies there is for sale like everything inside: places tomato_2, onion_2 and so on in front.json, which game/shops/shops.gd reads with grocery.json (stock.py).
The roof, the wall and the light of the two lanterns: tools/art/village/house_grocery.py. In the house's frame, metres.   python piles.py porch; python porch_grocery.py [--quick]"""
import json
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
import room
import stock
from hand import UP, Bag, fine, place, v3
from household import cloth, crocks, field, home
from light import Door, Lamp
from room_grocery import strung
from sdfkit import Glb
from tiles import NAMES

D = 4.45                                                       # the outer face of the front wall
FIRST = 50                                                     # its places have the numbers from here on, those inside begin at 0
SKY = 4.4                                                      # how much day comes in under the roof

EMPTY = (6.55, 2.35, .47), (7.22, 1.86, .27), (6.02, 3.12, .22)      # x, how far before the wall, how wide: crates and baskets for tomorrow. house_grocery.py has the same: feet stop there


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


def goods(with_heaps=True):
    b = Bag(41)
    b.piles, b.tops, b.stocked, b.near, b.first = [], {}, True, True, FIRST
    pile = lambda *a, **q: room.Room.pile(b, *a, **q)
    # a trestle with two boards, the front one low: one looks down into what lies on it
    for x in (-.52, .92):
        b.plank((x, 0, D + .60), (x, .385, D + .60), .50, .055, (1, 0, 0), 'grey', 1, .006, wob=.03)
        b.plank((x, 0, D + .21), (x, .765, D + .21), .20, .055, (1, 0, 0), 'grey', 1, .006, wob=.03)
    for z, y, wide in ((D + .60, .41, .58), (D + .24, .79, .36)):
        for k in range(2):
            b.plank((-.68, y, z + (k - .5) * wide / 2), (1.08, y, z + (k - .5) * wide / 2), wide / 2 - .008, .045, UP, 'grey', 2, .008, wob=.03)
    y = .435
    for k, (x, what, many, tile) in enumerate(((-.27, 'pepper', 26, 'wood'), (.62, 'beetroot', 40, 'grey'))):
        crocks.crate(b, (x, y, D + .60), (.36, .15, .24), (.03, -.04)[k], tile=tile, seed=11 + k, straw=.045)
        pile(what, (x, y + .14, D + .60), (.29, .17), many, (.03, -.04)[k], ware=('pepper_2', 'beetroot_3')[k], out=.045)
        b.mark('price_' + ('pepper_2', 'beetroot_3')[k], (x, .41 - .005, D + .60 + .29 + .006), 0)
    y = .815
    for k, (x, what, many, r) in enumerate(((-.38, 'onion', 20, .165), (.14, 'lemon', 24, .145), (.68, 'tomato', 24, .170))):
        crocks.basket(b, (x, y, D + .245), r, .13, handle=.15 if k == 1 else None, floor=.05, turn=.6 * k)
        pile(what, (x, y + .12, D + .245), (r - .035, r - .035), many, round_=True, ware=what + '_2', out=.03)
        b.mark('price_' + what + '_2', (x, .79 - .005, D + .24 + .18 + .006), 0)
    # under the board of the hatch, where they are out of the way: two sacks still tied, and a full basket
    crocks.shut_sack(b, (2.12, 0, D + .27), .22, .56, 3, (.02, .02)), crocks.shut_sack(b, (2.60, 0, D + .26), .205, .47, 4, (-.05, .03))
    crocks.basket(b, (3.20, 0, D + .34), .23, .20, floor=.10)
    pile('potato', (3.20, .17, D + .34), (.17, .17), 24, round_=True, ware='potato_3')
    crocks.crate(b, (3.78, 0, D + .33), (.27, .22, .21), -.05, tile='wood', seed=13, straw=.09)
    pile('pumpkin', (3.78, .19, D + .33), (.20, .14), 12, -.05, ware='pumpkin_3', out=.045)
    # beside the steps in the grass what was carried out empty this morning: crates, one on the other, and two baskets
    (x, out, _), two, three = EMPTY
    y = min(ground(x + i, D + out + j) for i in (-.34, .34) for j in (-.24, .24)) - .005
    crocks.crate(b, (x, y, D + out), (.36, .24, .25), .3, tile='grey', seed=15, straw=.14)
    crocks.crate(b, (x + .02, y + .242, D + out - .01), (.34, .20, .24), .62, tile='wood', seed=16)
    crocks.basket(b, (two[0], ground(two[0], D + two[1]), D + two[1]), .24, .24, handle=.18, turn=.5, floor=.13)      # its floor is higher than the grass
    crocks.basket(b, (three[0], ground(three[0], D + three[1]), D + three[1]), .20, .21, turn=1.1, floor=.13)
    # left of the door two pots on the bench: what grows in them comes from house_grocery.py. And the broom, beside the open leaf
    for k, x in enumerate((-4.86, -4.34)):
        home.pot(b, (x, .46, D + .40 + .04 * (k % 2)), .125, .20, seed=k + 2, saucer=False)
    cloth.broom(b, (-1.33, 0, D + .13), 0, 3)
    # strings of what keeps through the winter, each on its own peg in the wall, where a hand gets at them: they are for sale too
    for k, (x, ware, long, n) in enumerate(((-4.98, 'garlic_4', .44, 10), (-.28, 'onion_5', .47, 9), (.22, 'chili_3', .46, 24), (.72, 'garlic_5', .44, 10), (4.68, 'garlic_6', .44, 10), (5.02, 'onion_6', .47, 9))):
        top = field.peg(b, (x, (2.02, 1.94)[k % 2], D + .01), (0, 0, 1), .15, .012, k)
        strung(b, v3(x, top[1] - .012, D + (.108 if 'chili' in ware else .088)), ware, long, n, k)
    b.lamps = [Lamp((-.62, under(-.62, .95) - .45, D + .95), .9), Lamp((4.92, under(4.92, 1.) - .45, D + 1.0), .8)]
    b.doors = [Door((0, 4.6, D + 7.0), (9, 0, 0), (0, 4.6, 0), (0, 0, -1), SKY)]
    b.eyes = [np.array([x, y, D + z]) for x in np.arange(-5.9, 6., .25) for z in (.8, 1.15, 1.5, 2.1) for y in (.9, 1.35, 1.75)] + [np.array([x, 1.62, D + z]) for x in (-5.6, 5.6) for z in (-.25, .1, .5)] * 8
    return room.laid(b, 'porch', with_heaps)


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
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, rays, bounces, more=round_it())
    l, bed, left, bare, much = stock.light_up(b, (p, u, t, bl, s, l), round_it(), rays, bounces)
    for l_, t_ in (l, t), (bare, b.goods.all()[2]):
        l_[np.isin(t_[:, 0], [i for i, q in enumerate(NAMES) if q.startswith(('food', 'more')) or q in ('pot', 'pour')])] *= .66 ** 2
        l_[np.isin(t_[:, 0], [NAMES.index('sack'), NAMES.index('linen')])] *= .62 ** 2
    k = seen(p)
    p, u, bl, t, s, l = (q[k] for q in (p, u, bl, t, s, l))
    small = np.isin(t[:, 0], [NAMES.index('rope')]) | np.isin(s, list(set(getattr(b, 'fine', ())) | set(Bag.fine)))
    stays, shelves = stock.put(b, (p, u, t, bl, s), (l, bed[k], left[k], bare, much), lambda v, uv, c, w, tri, on: make.thin(v, uv, c, w, tri, off, small[on], None, fair))
    p, u, bl, t, s, l, small = (q[stays] for q in (p, u, bl, t, s, l, small))
    return stock.join([make.thin(*make.corners(p, u, bl, t, s, l), off, small, np.isin(t[:, 0], make.FOOD), fair), shelves])


def run(quick):
    good = goods()
    v, uv, c, w, tri = lit(good, *((24, 1) if quick else (128, 2)), .34, .02, .008)
    with plain.simpler():                                      # and once more for weak phones
        b = goods()
    assert {q: np.round(x, 2).tolist() for q, x in stock.told(b).items()} == {q: np.round(x, 2).tolist() for q, x in stock.told(good).items()}, 'the phone sells something else'
    V, UV, C, W, TR = lit(b, *((24, 1) if quick else (96, 2)), .7, .02, .06)
    g = Glb(2048)
    make.add(g, 'Front', v, uv, c, w, tri, weak=(V, UV, C, W, TR, np.zeros_like(V) + [0, 1, 0]))
    f = os.path.join(HERE, '..', '..', 'game', 'village', 'grocery', 'front.glb')
    g.save(f)
    json.dump(dict(first=FIRST, stock=stock.told(good), tops=good.tops, marks={k: [[round(float(x), 4) for x in at], round(turn, 2)] for k, (at, turn) in good.marks.items()}), open(f.replace('.glb', '.json'), 'w'), separators=(',', ':'))
    print('front: %d triangles, for weak phones %d, %.2f MB' % (len(tri), len(TR), os.path.getsize(f) / 1e6))


if __name__ == '__main__':
    run('--quick' in sys.argv)

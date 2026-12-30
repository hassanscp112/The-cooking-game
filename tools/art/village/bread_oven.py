"""The bread oven on the green, under its own roof of straw."""
import numpy as np

import plan as at
import plants
from craft import basket, crate, firewood, fleece, lid, pot, pumpkin, rope, small, turned
from houses import along, blades, gable, hangs, hood, lantern, up3
from kit import Shape, stone, step, tube, unit
from shapes import ONE, Hood, Pile, beam, beam_box, post, quad, sheet, slab, stack

plain = lambda q, t, k: np.tile(ONE, (len(q), 1))
high = lambda x, z: float(at.height([[x, z]])[0])


def oven():
    """the village's one bread oven, warm day and night, with a bench round it and a hood of straw over it"""
    p, r = Pile(), at.L['oven']['r']
    an = np.linspace(0, 2 * np.pi, 19)
    ring = lambda q, y: [[q * np.sin(a), y, q * np.cos(a)] for a in an]
    P = np.array([ring(r * 1.02, -.5), ring(r, .82), ring(r - .22, .86)])
    sheet(p['field'], P, P * [1, 0, 1] + [0, .3, 0])
    dome = [(r - .18, .84), (r - .14, 1.10), (r - .22, 1.45), (r - .45, 1.78), (r - .82, 2.02), (r - 1.2, 2.12), (.12, 2.14)]
    tube(p['plaster'], [up3(0, y, 0) for _, y in dome], [q for q, _ in dome], 14, 2., plain, .015, 3, start=[1, 0, 0], close=True)
    m = [[np.sin(a) * .44, .92 + max(np.cos(a), 0) * .52 + .0, r + .03] for a in np.linspace(-np.pi / 2, np.pi / 2, 9)]      # its mouth
    for a, b in zip(m[:-1], m[1:]):
        quad(p['glow'], [[0, .92, r + .02], a, b, [0, .92, r + .02]], [[0, 0]] * 4, ONE, np.array([0, 0, 1.]))
    for i, a in enumerate(np.linspace(-np.pi / 2, np.pi / 2, 8)[:-1] + np.pi / 14):
        slab(p['stone'], up3(np.sin(a) * .54, .93 + np.cos(a) * .60, r - .08), [.24, .20, .46], 0., ONE, tip=-a + np.pi / 2)
    slab(p['stone'], up3(0, .86, r + .18), [1.2, .10, .55])
    p.lamps.append((up3(0, 1.3, r + .7), 2.4))
    p.stops.extend([up3(x, 0, r + .20), .26, None] for x in (-.38, 0, .38))
    tube(p['field'], [up3(0, y, -.5) for y in (1.9, 2.6, 3.4, 4.3)], [.34, .28, .25, .27], 8, 2., plain, .08, 5)
    for a in np.radians((62, 98, 134, 170, 206, 242, 278, 314)):       # the bench: flat stones on the warm side of the wall
        if np.cos(a) > .4:
            continue
        p.stops.append([up3(np.sin(a) * (r + .32), 0, np.cos(a) * (r + .32)), .34, .46])
        slab(p['wood'], up3(np.sin(a) * (r + .32), .42, np.cos(a) * (r + .32)), [1.12, .08, .44], a)
        slab(p['field'], up3(np.sin(a) * (r + .28), .10, np.cos(a) * (r + .28)), [.36, .60, .34], a)
    w, d = 2.25, 1.75
    r_ = Hood(gable(w, d, 2.75, 1.6, 1.7, .9, .4, 1.4, .2, 0., (1.5, .15, -.5), .4, .08, .15, .1), 19, 15, .30, .06, 57)
    r_.thatch(p, rows=4, seed=57, cap=.36), r_.hem(p['straw'], .13), hangs(p, r_)
    p.smoke.append([up3(0, 4.35, -.5), 1.])
    baking(p, r, w, d)
    for x, z in ((-w, d + .3), (w, d + .3), (-w, -d), (w, -d)):
        p.stops.append([up3(x, 0, z), .15, None])
        post(p['beam'], up3(x, -.4, z), up3(x * .97, float(r_.under(x * .97, z)) + .1, z), .12, int(x * 7 + z * 3) + 90)
    return p


@small
def baking(p, r, w, d):
    """what belongs to a day of baking: loaves that cool on the sill, the long shovel, the lid of the mouth, wood for tomorrow"""
    for k, (x, z, big, turn) in enumerate(((-.46, .20, 1., .3), (-.44, .36, .8, -.4), (.42, .22, 1.1, 1.2), (.50, .37, .75, .2))):
        loaf(p, up3(x, .91, r + z), .13 * big, turn, k)
    slab(p['pale'], up3(1.38, .50, r - .42), [.62, .035, .36], .75)      # and two more on a board on the warm bench
    loaf(p, up3(1.28, .52, r - .34), .13, .4, 7), loaf(p, up3(1.50, .52, r - .54), .11, 1.5, 8)
    a, b = up3(-1.12, .02, r + .62), up3(-.80, 1.62, r - .10)          # the shovel leans on the dome, its blade up
    post(p['pale'], a, b, .022, 5, 5)
    f = unit(b - a)
    sd = unit(np.cross(f, [0, 0, 1.]))
    o = np.cross(sd, f)
    n = 7
    e = [b + f * (.22 - .26 * np.cos(t)) + sd * .15 * np.sin(t) ** .7 for t in np.linspace(.02, np.pi - .02, n)]
    e2 = [b + f * (.22 - .26 * np.cos(t)) - sd * .15 * np.sin(t) ** .7 for t in np.linspace(.02, np.pi - .02, n)]
    for s in (-1, 1):
        sheet(p['pale'], np.stack([np.array(e), np.array(e2)], 1) + o * s * .012, o * s)
    turned(p['iron'], up3(.92, .0, r + .36), [(.02, 0), (.03, .01)], 6)
    q = up3(.98, .40, r + .30)                                         # the mouth's iron lid stands on the ground beside it
    P = np.array([[q + up3(x * .31, y_ - .10, .10 - .22 * y_) for y_ in (-.28, .30 * np.sqrt(max(1 - x * x, 0)) + .02)] for x in np.linspace(-1, 1, 9)])
    for s in (-1, 1):
        sheet(p['iron'], P + up3(0, 0, .015 * s), up3(0, .1, s))
    beam(p['pale'], q + up3(-.09, .02, .135), q + up3(.09, .02, .135), .035)
    firewood(p, up3(-w - .10, 0, -.55), 1.7, .72, .40, -np.pi / 2, 31)
    basket(p, up3(w - .40, 0, d - .15), .27, .26, 'bread', 5, 6, .11)


def loaf(p, m, r, turn, seed):
    c, s_ = np.cos(turn), np.sin(turn)
    q = Pile()
    stone(q['plaster:onion'], up3(0, r * .55, 0), np.array([2.9, 1.35, 1.9]) * r, seed + 70, 1., None, 0., 14)
    for k in (-1, 0, 1):                                              # three cuts side by side
        tube(q['plaster:cream'], [up3(k * r * .55 - .02, r * 1.02, -r * .55), up3(k * r * .55, r * 1.16, 0), up3(k * r * .55 + .02, r * 1.02, r * .55)], [.006, r * .13, .006], 4, 2., plain)
    M = np.eye(4)
    M[:3, :3], M[:3, 3] = [[c, 0, s_], [0, 1, 0], [-s_, 0, c]], m
    q.into(p, M)

"""What the gear maker sells and works with: kettles, pots, pans and tools as they stand, hang and lie about in the barn. Metal parts are turned, nothing
is quite round and no two are the same. `at` is always where a thing stands or, for hanging ones, the nail it hangs from."""
import math

import numpy as np

from hand import TAU, UP, Bag, place, step, unit, v3


def _put(b, one, at, turn=0., tilt=0., roll=0.):
    b.take(one, place(at, turn, tilt, roll))


def _new(b):
    return Bag(int(b.r.integers(1e9)))


def pan(b, at, n, r, tile='copper', grip='iron', long=1., spin=0., deep=.26, sides=14):
    """hangs by its handle, its inside looks along n. spin: hangs a little crooked, radians"""
    at, n = np.asarray(at, float), unit(n)
    s = np.cross(UP, n)
    down = unit(-UP * math.cos(spin) + s * math.sin(spin))
    L = (r * .95 + .07) * long
    c = at + down * (L + r)
    b.lathe([(r * .80, 0), (r * .93, r * deep * .35), (r, r * deep), (r * 1.03, r * deep + .004), (r - .006, r * deep + .002), (r * .90, r * deep * .42), (r * .77, .009), (.001, .007)], sides, c, tile, .008, axis=n)
    a = c - down * (r * .97) + n * r * deep * .72
    b.tube([a, a - down * L * .35 + n * .018, at + n * .010], [.011 + r * .04, .009 + r * .025, .008 + r * .020], 5, grip, flat=.55, up=n)
    for k in (-1, 1):                                          # two rivets hold it
        b.lathe([(.001, .006), (.007, .004), (.008, 0)][::-1], 5, c - down * (r * .86) + s * k * r * .09 + n * (r * deep * .80), 'iron', 0, axis=n)


def lid(b, at, n, r, tile='copper', sides=13):
    """hangs flat on the wall by its ring, its knob towards the room"""
    at, n = np.asarray(at, float), unit(n)
    c = at - UP * r * .96
    b.lathe([(r, 0), (r, .010), (r * .90, .016), (r * .55, .034), (r * .16, .042), (r * .13, .060), (r * .20, .074), (r * .17, .090), (.001, .094)], sides, c, tile, .008, axis=n)


def spoon(b, at, n, r, long, kind='ladle', tile='copper', spin=0.):
    """ladle, skimmer (flat, for taking out of the fat), fork or turner on a long iron stem"""
    at, n = np.asarray(at, float), unit(n)
    s = np.cross(UP, n)
    down = unit(-UP * math.cos(spin) + s * math.sin(spin))
    c = at + down * long
    b.tube([at + n * .006, at + down * .02 + n * .016, at + down * long * .5 + n * .010, c - down * r * .8 + n * .008], [.004, .006, .007, .009], 4, 'iron', flat=.6, up=n)
    if kind == 'ladle':
        b.lathe([(.001, 0), (r * .62, r * .10), (r * .96, r * .45), (r, r * .74), (r - .005, r * .74), (r * .80, r * .40), (.001, r * .12)], 10, c, tile, .01, axis=n)
    elif kind == 'skimmer':
        b.lathe([(r, 0), (r * 1.02, .012), (r * .94, .010), (.001, .003)], 11, c, tile, .01, axis=n)
    elif kind == 'turner':
        b.plank(c - down * r, c + down * r, r * 1.3, .006, n, tile, 1, 0, 0, .06, ends=tile)
    else:                                                      # a fork for meat: two prongs
        for k in (-1, 1):
            b.tube([c - down * r * .9, c - down * r * .5 + s * k * r * .35, c + down * r * .9 + s * k * r * .32], [.007, .006, .003], 4, 'iron')


def kettle(b, at, r, turn=0., tile='copper', sides=11, up=False):
    """big-bellied, with a spout and a handle over the top. up: the handle stands, else it has fallen back"""
    q = _new(b)
    q.lathe([(r * .72, 0), (r * .95, r * .16), (r * 1.02, r * .46), (r * .90, r * .84), (r * .60, r * 1.10), (r * .46, r * 1.16), (r * .47, r * 1.21), (r * .30, r * 1.30), (r * .11, r * 1.33), (r * .10, r * 1.40), (r * .15, r * 1.47), (.001, r * 1.52)], sides, (0, 0, 0), tile, .010)
    q.tube([(r * .86, r * .40, 0), (r * 1.22, r * .62, 0), (r * 1.36, r * 1.00, 0), (r * 1.60, r * 1.20, 0)], [r * .20, r * .14, r * .09, r * .075], 7, tile)
    a = np.linspace(-.15, math.pi + .15, 7)
    lean = 0. if up else 1.0
    y = r * 1.02 + np.sin(a) * r * (.92 if up else .45)
    P = np.stack([np.cos(a) * r * .74 * (1 if up else .0) - (0 if up else np.sin(a) * r * .95 + r * .1), y, (np.cos(a) * r * .78) * (0 if up else 1)], 1)
    q.tube(P, np.where(np.abs(np.arange(7) - 3) < 1.5, r * .055, r * .032), 4, 'iron')
    _put(b, q, at, turn)


def dallah(b, at, r, turn=0., tile='copper'):
    """a coffee pot with a waist and a beak like a bird's"""
    q = _new(b)
    q.lathe([(r * .90, 0), (r, r * .12), (r * .92, r * .75), (r * .50, r * 1.45), (r * .44, r * 1.75), (r * .62, r * 2.2), (r * .66, r * 2.26), (r * .40, r * 2.6), (r * .12, r * 2.8), (r * .14, r * 2.95), (.001, r * 3.12)], 11, (0, 0, 0), tile, .008)
    q.tube([(r * .42, r * 1.72, 0), (r * .85, r * 2.1, 0), (r * 1.45, r * 2.22, 0), (r * 1.62, r * 2.02, 0)], [r * .24, r * .18, r * .09, r * .03], 5, tile)
    q.tube([(-r * .55, r * 2.15, 0), (-r * 1.15, r * 2.05, 0), (-r * 1.25, r * 1.3, 0), (-r * .88, r * .62, 0)], [r * .07, r * .10, r * .09, r * .06], 5, tile)
    _put(b, q, at, turn)


def pot(b, at, r, h, turn=0., tile='copper', lidded=None, ears=True, sides=13, tilt=0.):
    """straight and heavy, two ears, tinned inside. lidded: what its lid is made of"""
    q = _new(b)
    prof = [(.001, .004), (r * .92, 0), (r * .98, h * .06), (r, h * .5), (r * 1.01, h * .96), (r * 1.05, h * .98), (r * 1.05, h)]
    prof += [(r * .98, h * 1.005), (r * .55, h + r * .16), (r * .16, h + r * .22), (r * .13, h + r * .31), (r * .20, h + r * .37), (.001, h + r * .41)] if lidded == tile else [(r * .96, h), (r * .93, h * .5), (.001, h * .42)]
    q.lathe(prof, sides, (0, 0, 0), tile, .006)
    if lidded and lidded != tile:
        q.lathe([(r * 1.02, h), (r * .98, h + .012), (r * .55, h + r * .15), (r * .16, h + r * .20), (r * .13, h + r * .30), (r * .20, h + r * .36), (.001, h + r * .40)], sides, (0, 0, 0), lidded, .006)
    if ears:
        for k in (-1, 1):
            q.tube([(k * r * .98, h * .80, -r * .26), (k * (r + .035 + r * .10), h * .84, -r * .16), (k * (r + .035 + r * .10), h * .84, r * .16), (k * r * .98, h * .80, r * .26)], .007 + r * .022, 4, 'iron')
    _put(b, q, at, turn, tilt)


def cauldron(b, at, r, tile='iron', legs=True, full=None, turn=0.):
    """round-bellied, on three short feet"""
    q = _new(b)
    y = r * .22 if legs else 0.
    q.lathe([(.001, y - r * .02), (r * .30, y), (r * .72, y + r * .10), (r * .98, y + r * .45), (r * 1.0, y + r * .75), (r * .86, y + r * 1.08), (r * .82, y + r * 1.16), (r * .94, y + r * 1.24), (r * .94, y + r * 1.28), (r * .80, y + r * 1.26), (r * .76, y + r * 1.10), (r * .86, y + r * .75), (.001, y + r * .55)], 15, (0, 0, 0), tile, .010)
    if legs:
        for k in range(3):
            a = .4 + TAU * k / 3
            o = v3(math.cos(a), 0, math.sin(a))
            q.tube([o * r * .62 + UP * (y + r * .12), o * r * .80 + UP * r * .10, o * r * .86], [r * .10, r * .07, r * .08], 5, tile)
    for k in (-1, 1):
        q.tube([(k * r * .88, y + r * 1.06, -r * .14), (k * r * 1.08, y + r * 1.10, -r * .08), (k * r * 1.08, y + r * 1.10, r * .08), (k * r * .88, y + r * 1.06, r * .14)], .010 + r * .02, 5, tile)
    if full:
        q.heap((0, y + r * .85, 0), r * .80, r * .80, r * .16, full, 3, 12, 3, .02)
    _put(b, q, at, turn)


def sieve(b, at, n, r, tile='warm'):
    """a bent wooden hoop with cloth over it, hangs on the wall"""
    at, n = np.asarray(at, float), unit(n)
    c = at - UP * r
    b.lathe([(r, 0), (r, .085), (r - .012, .085), (r - .012, .022)], 15, c, tile, .008, axis=n)
    b.lathe([(r - .010, .024), (.001, .020)], 15, c, 'linen', .0, axis=n)


def board(b, foot, top, wide, long, thick=.022, tile='warm', n=(0, 0, 1)):
    """a cutting board with a neck to hang it by, leaning from foot to top"""
    foot, d = np.asarray(foot, float), unit(np.asarray(top, float) - foot)
    b.plank(foot, foot + d * long, wide, thick, n, tile, 1, .006, 0, .05)
    b.plank(foot + d * long * .98, foot + d * (long + .13), wide * .28, thick, n, tile, 1, .006, 0, .05)


def peel(b, foot, top, wide=.30, n=(0, 0, 1)):
    """the baker's long shovel, its blade up"""
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    d = unit(top - foot)
    L = np.linalg.norm(top - foot)
    b.tube([foot, foot + d * L * .5, foot + d * (L - .42)], [.017, .015, .018], 6, 'warm')
    s = np.cross(d, unit(n))
    q = [foot + d * (L - .46), foot + d * (L - .34), foot + d * (L - .08), top]
    w = [.03, wide * .44, wide * .50, wide * .34]
    n = unit(np.cross(s, d))
    for k in (-1, 1):
        P = np.array([[p - s * a + n * .008 * k, p + s * a + n * .008 * k] for p, a in zip(q, w)])
        b.grid(P, np.stack(np.meshgrid([0, wide], [0, .12, .38, .46]), -1), 'warm', 0, flip=k > 0)


def rolled(b, at, r, long, tile, turn=0., n=2.6):
    """something woven, rolled up, lying"""
    q = _new(b)
    a = np.linspace(0, TAU * n, 22)
    rr = np.linspace(r * .25, r, 22)
    P = np.stack([np.stack([np.cos(a) * rr, r + np.sin(a) * rr, 0 * a + z], 1) for z in (-long / 2, long / 2)])
    U = np.stack(np.meshgrid(np.cumsum(np.concatenate([[0], np.linalg.norm(np.diff(P[0], axis=0), axis=1)])), [0, long]), -1)
    q.grid(P, U, tile, q.group()), q.grid(P, U, tile, q.group(), flip=True)
    _put(b, q, at, turn)


def coil(b, at, r, tile='rope', rounds=3, thick=.016, axis=UP):
    """a rope, coiled"""
    axis = unit(axis)
    x = unit(np.cross(axis, [0, 0, 1] if abs(axis[2]) < .8 else [1, 0, 0]))
    z = np.cross(axis, x)
    a = np.linspace(0, TAU * rounds, 9 * rounds + 1)
    b.tube(np.asarray(at, float) + np.outer(np.cos(a), x) * r + np.outer(np.sin(a), z) * r * (1 + .05 * 1) + np.outer(thick * 1.5 * a / TAU, axis), thick, 5, tile)


def hammer(b, foot, top, head=.05, tile='iron', n=(0, 0, 1)):
    """its head up, leaning or hanging: from the end of its stem to the head"""
    foot, top = np.asarray(foot, float), np.asarray(top, float)
    d = unit(top - foot)
    b.tube([foot, foot + (top - foot) * .5, top], [.015, .012, .013], 6, 'warm')
    s = unit(np.cross(d, n))
    b.plank(top - s * head * 1.15, top + s * head * 1.3, head * .85, head * .85, n, tile, 1, .008, 0, .04, ends=tile)


def tongs(b, at, n, long=.55):
    """smith's tongs, hung over a nail by their legs"""
    at, n = np.asarray(at, float), unit(n)
    s = np.cross(UP, n)
    for k in (-1, 1):
        b.tube([at + s * k * .012 - UP * .01 + n * .01, at + s * k * .035 - UP * long * .55 + n * .012, at - s * k * .010 - UP * long * .72 + n * (.012 + .010 * k), at - s * k * .045 - UP * long * .86 + n * .012, at - s * k * .010 - UP * long + n * .012], [.007, .008, .010, .009, .006], 5, 'iron')


def anvil(b, at, turn=0., s=1.):
    """a real one: waist, table and a horn"""
    q = _new(b)
    q.plank((-.15 * s, .03 * s, 0), (.15 * s, .03 * s, 0), .20 * s, .06 * s, UP, 'iron', 1, .012, ends='iron')
    q.plank((-.09 * s, .10 * s, 0), (.09 * s, .10 * s, 0), .11 * s, .10 * s, UP, 'iron', 1, .015, ends='iron')
    q.plank((-.17 * s, .19 * s, 0), (.13 * s, .19 * s, 0), .115 * s, .09 * s, UP, 'iron', 1, .010, ends='iron')
    q.tube([(.12 * s, .19 * s, 0), (.22 * s, .200 * s, 0), (.33 * s, .222 * s, 0)], [.050 * s, .036 * s, .008 * s], 8, 'iron')
    _put(b, q, at, turn)


def chain(b, a, c, n=None, size=.022):
    """links, every second one turned by a quarter"""
    a, c = np.asarray(a, float), np.asarray(c, float)
    L = np.linalg.norm(c - a)
    n = n or max(2, int(L / (size * 3.2)))
    d = unit(c - a)
    x = unit(np.cross(d, [0, 0, 1] if abs(d[2]) < .8 else [1, 0, 0]))
    z = np.cross(d, x)
    for k in range(n):
        m = a + (c - a) * (k + .5) / n
        o = x if k % 2 else z
        h = L / n * .66
        b.ring([m + d * h, m + d * h * .5 + o * size, m - d * h * .5 + o * size, m - d * h, m - d * h * .5 - o * size, m + d * h * .5 - o * size], size * .27, 3, 'iron', smooth=False)

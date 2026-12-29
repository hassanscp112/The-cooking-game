"""Where the green flower hills lie: round hills one behind the other, the way that winds between them, the hollow with the spring, and where which flower blooms.
Everything asks these functions for a place in metres (x, z), so the same hills and the same drifts of flowers come out near the eye and far away."""
import numpy as np
from scipy import ndimage

from landkit import FAR, NEAR, at, curve, line_far, noise, rain, smax, step, unit

WAY = curve([(190, 2100), (120, 1700), (210, 1300), (90, 980), (150, 720), (60, 540), (96, 420), (82, 330), (64, 262), (52, 206), (44, 160), (26, 120), (18, 84), (28, 52), (45, 22), (52, -14), (37, -52), (13, -92),
             (12, -136), (27, -178), (16, -220), (-9, -258), (0, -310), (8, -390), (70, -500), (30, -640), (120, -800), (60, -980), (140, -1200), (90, -1500), (170, -2100)], 1.)
SPRING = np.array([-14., 101.])                               # the pool, on the lowest ground between the hills
CAMP = np.array([-1., 80.])                                   # level grass beside the way and the water: room for a cart and a fire
TREE = np.array([-50., -14.])                                 # the old blossom tree on the highest round hill
CLIMB = [(25, 58), (14, 52), (0, 49), (-12, 42), (-18, 31), (-13, 20), (-18, 9), (-31, 5), (-40, -3), (-48, -13)]
TALL = np.array([-58., 95.])                                  # the flat hollow where the giant fennel stands over one's head
TUNNEL = curve([(-16, 86), (-30, 86), (-42, 94), (-55, 94), (-68, 102), (-84, 102)], .5)      # a way sheep have pushed through it
# small groups of trees in blossom: x, z, how many, how wide they stand
GROVES = [(-22, -44, 6, 9.), (88, 38, 5, 8.), (104, 92, 7, 11.), (-100, 22, 4, 7.), (84, -92, 6, 11.), (-74, -142, 8, 14.), (66, -204, 5, 9.), (-86, 152, 6, 10.), (178, 8, 6, 12.), (-154, 58, 6, 13.)]
IMPERIALS = [((32., 72.), 2.2, 8), ((-26., 80.), 2., 6), ((-23., 22.), 2.6, 8), ((60., 4.), 2.6, 8), ((56., 178.), 2.6, 7), ((0., -112.), 2.6, 7), ((-26., 106.), 2., 5), ((-41., 6.), 2.4, 6)]
STONES = [(-43., -8., 4, 3.5, .5, 1.3), (66., 30., 5, 4., .6, 1.5), (-24., 60., 4, 3., .4, 1.1), (64., -32., 5, 4., .5, 1.6), (32., -108., 4, 3., .5, 1.3), (64., 150., 4, 3.5, .4, 1.2), (112., 44., 6, 5., .6, 1.9),
          (-82., -40., 5, 5., .5, 1.7)]
SKY = 31
# the hills one looks at from the way: x, z, half its length and width, turned, how high
HAND = [(-66, -8, 104, 78, .5, 41), (128, 66, 112, 74, -.5, 33), (-104, 186, 118, 76, .35, 28), (146, 206, 112, 80, .6, 31), (146, -112, 112, 88, .25, 46), (-112, -168, 126, 90, -.4, 50), (70, -262, 116, 82, .5, 46),
        (-226, 66, 118, 86, 1.1, 48), (244, -8, 104, 90, .4, 45)]


def _round(p, x, z, a, b, turn, high):
    c, s = np.cos(turn), np.sin(turn)
    dx, dz = p[..., 0] - x, p[..., 1] - z
    r2 = ((dx * c + dz * s) / a) ** 2 + ((-dx * s + dz * c) / b) ** 2
    return high * np.exp(-1.05 * r2 ** 1.08)                   # a broad round top, and a foot that runs out softly


def _swell(p, long, seed):
    """round backs that hang together, with soft folds between them: 0 in a fold, about 1 on a back"""
    n = noise(p, long, seed, 2, .30) * 2.1
    return np.sqrt(n * n + .012) - .11


def hills(p, d_way):
    """round hills, one behind the other, over a land that rises towards the mountains"""
    q = p + np.stack([44 * noise(p, 300, 3, 3), 44 * noise(p, 300, 4, 3)], -1)
    x, z = p[..., 0], p[..., 1]
    c, s = np.cos(.55), np.sin(.55)                            # all of them lie a little in one direction, as folded land does
    lie = np.stack([(q[..., 0] * c + q[..., 1] * s) * .66, -q[..., 0] * s + q[..., 1] * c], -1)
    big, small = _swell(lie, 640, 8), _swell(lie + 300, 250, 9)
    wild = 135 * big * (1 + .5 * step(-200, -1300, z)) + 36 * small * (.35 + .65 * step(0, .5, big))
    wild *= (step(5, 130 + 130 * step(130, 230, z) * step(900, 500, z), d_way) * .88 + .12) * (.55 + .45 * step(150, -250, z))
    own = np.exp(-(np.maximum(np.hypot(x - 5, (z + 10) * .92) - 150, 0) / 110) ** 2)       # round the middle the hills are laid by hand
    h = wild * (1 - own) + 1e-3
    for one in HAND:
        near = np.hypot(x - one[0], z - one[1]) < one[2] * 2.7 + 40
        h[near] = smax(h[near], _round(q[near], *one), 9.)      # smooth where two meet: a fold, and never a ditch
    base = 58 * step(120, -900, z) + 80 * step(-700, -1900, z) + 26 * step(230, 700, z) + 7 * noise(p, 620, 5, 3) + 40 * step(700, 1900, np.abs(x)) * (.5 + .5 * noise(p, 700, 6, 2))
    return h + base


def worn(h):
    """what a few thousand springs of rain leave: shallow folds that run down the hillsides, grown over long ago"""
    r = rain(h, FAR / 1024, 150000, None, 5, 2.2, .22, .30, 60)
    r = ndimage.gaussian_filter(r, 1.7)
    return h + np.clip(r - ndimage.gaussian_filter(h, 1.7), -5, 3)


def soft(a, w):
    return ndimage.gaussian_filter1d(a, w, mode='nearest')


def level_of_way(h):
    """the way's own height: soft, and never steeper than 7 in a hundred"""
    y = soft(at(h, WAY, FAR), 16)
    up = np.arange(len(y)) * .07
    for _ in range(4):
        lo = np.minimum(np.minimum.accumulate(y - up) + up, (np.minimum.accumulate((y + up)[::-1])[::-1]) - up)
        hi = np.maximum(np.maximum.accumulate(y + up) - up, (np.maximum.accumulate((y - up)[::-1])[::-1]) + up)
        y = soft(lo * .72 + hi * .28, 6)                       # rather a cutting than a dam
    return y


def climb(near):
    """the trodden path from the way up to the old tree: people go slantwise up a hill, and turn when it gets too steep"""
    return curve(CLIMB, .5)


def spot(p, at_, a, b=None):
    """1 in the middle of a place, 0 at `a` metres from it"""
    return step(a, a * .35 if b is None else b, np.hypot(p[..., 0] - at_[0], p[..., 1] - at_[1]))


# ------------------------------------------------------------ flowers: which of four colours lies over a spot, and how thick
RED, YELLOW, WHITE, BLUE = range(4)


def drifts(p, h, face_up, d_way):
    """for places with their height: how much of the ground each colour covers, (.., 4). Bands of flowers lie along the hillsides, because each kind wants its own height, damp and sun"""
    q = np.concatenate([p, (h * 6.5)[..., None]], -1)           # the height counts six times: so the patches grow long along the hill and not up it
    n = [1.18 * noise(q, 330, 31 + k * 5, 3) + .30 * noise(q, 46, 32 + k * 5, 3) for k in range(4)]
    a = lambda x, z, r: np.exp(-((p[..., 0] - x) ** 2 + (p[..., 1] - z) ** 2) / r ** 2)
    n[RED] += .62 * a(104, 62, 56) + .60 * a(-26, 26, 24) + .45 * a(20, 152, 26) + .40 * a(-110, -120, 46) - .5 * a(-50, -14, 40)
    n[YELLOW] += .60 * a(118, -92, 60) + .42 * a(-86, 168, 48) + .35 * a(-58, 94, 30) + .4 * a(44, -8, 16) + .4 * a(-118, -262, 60) - .3 * a(100, 62, 50)
    n[WHITE] += .46 * a(-52, -16, 34) + .14 * np.exp(-(d_way / 7) ** 2) - .10 + .4 * a(62, -226, 50) - .3 * a(112, 58, 60) - .4 * a(-26, 26, 24)
    n[BLUE] += .62 * a(-94, -138, 50) + .62 * a(2, 42, 19) + .5 * a(118, 190, 46) + .4 * a(-14, 101, 16) + .4 * a(60, -60, 24) - .2 * a(118, -92, 60)
    n = np.stack(n, -1)
    first = np.sort(n, -1)
    lead = n - np.where(n == first[..., -1:], first[..., -2:-1], first[..., -1:])      # how clearly one kind wins here
    cover = step(.06, .40, n) * step(-.10, .22, lead)
    cover *= (.35 + .65 * step(.45, .85, face_up))[..., None]
    few = .085 * step(-.2, .3, noise(p, 24, 71, 2))                                    # a sprinkle of all of them everywhere
    return np.clip(np.maximum(cover, few[..., None] * np.array([.8, 1.2, 1.3, .7])), 0, 1)

"""The lie of the land by the cold sea: where the coast runs, how high it stands, the road, the cove, the great bay, the stacks, the hole in the headland.
Everything asks `inland(p)`: how many metres a spot lies inland of the cliffs' upper edge (under 0: over the sea). A stack is a piece of land of its own, a blowhole a piece of sea."""
import numpy as np
from scipy import ndimage

from landkit import FAR, NEAR, curve, line_far, noise, step, unit

# the upper edge of the cliffs from south (+z) to north. The sea lies on the side of -x
COAST = np.array([(150, 2300), (60, 1900), (130, 1520), (40, 1240), (96, 1010), (-10, 860), (52, 700), (-46, 590), (12, 480), (-52, 392), (-18, 330), (-10, 262), (-20, 226), (-29, 204), (-22, 186), (-4, 172),
                  (8, 154), (2, 136), (-16, 121), (-42, 105), (-75, 87), (-106, 78), (-119, 66), (-111, 54), (-84, 48), (-48, 29), (-20, 8), (-6, -12), (4, -32), (8, -52), (4, -72), (-5, -92), (-15, -112), (-22, -132),
                  (-42, -152), (-68, -170), (-90, -188), (-96, -206), (-84, -224), (-58, -240), (-34, -262), (-18, -300), (-22, -346), (-70, -398), (-150, -440), (-196, -482), (-176, -530), (-96, -588), (-78, -650),
                  (-150, -716), (-280, -764), (-344, -816), (-310, -884), (-214, -960), (-220, -1036), (-360, -1106), (-500, -1160), (-560, -1232), (-500, -1330), (-376, -1420), (-420, -1520), (-600, -1600), (-720, -1690),
                  (-690, -1800), (-560, -1920), (-560, -2060), (-700, -2300)], float)
LINE = curve(COAST, 3.)
LINE_NEAR = LINE[np.abs(LINE[:, 1]) < 420]
ROAD = curve([(64, 262), (61, 214), (68, 166), (62, 112), (44, 64), (33, 20), (42, -28), (49, -74), (39, -128), (30, -178), (39, -224), (50, -262)], 1.)
ROAD_FAR = curve([(64, 262), (70, 340), (110, 460), (100, 620), (170, 820), (160, 1060), (250, 1400)], 4.), curve([(50, -262), (60, -340), (30, -440), (70, -600), (20, -780), (-40, -960), (20, -1200)], 4.)
#          z      road  the cliff's edge stands this much higher than the road
HIGH = np.array([(2300, 10, 0), (1500, 12, -3), (1000, 14, -2), (600, 17, -4), (400, 19, 0), (262, 22, -3), (214, 24, -2), (166, 27.4, -3), (112, 30.8, 3), (64, 34.8, 2), (20, 38, -1), (-28, 41.3, -1), (-74, 44.5, 1), (-128, 48.6, 5), (-178, 52.5, 17),
                 (-206, 54.7, 24), (-224, 56.6, 20), (-262, 58, 6), (-346, 63, 4), (-482, 74, 40), (-650, 86, 14), (-816, 98, 62), (-1000, 108, 30), (-1232, 118, 86), (-1420, 122, 40), (-1690, 126, 80), (-1960, 126, 40), (-2300, 126, 60)], float)[::-1]
COVE = np.array([(-14, 150.), (20, 154.)])
HOLE = np.array([-46., 68.])                                  # where the sea has eaten a way up through the headland
STACKS = [                                                    # x, z, half as long, half as wide, turned, how high its top is, how much that leans
    (-163., 46., 23., 11.5, .35, 37., .05),
    (-52., -112., 10., 5.5, 1.1, 13., .16),
    (-136., -232., 13., 7., -.3, 24., .10)]
FALL = np.array([8., -52.])                                   # where the brook goes over the edge
BROOK = curve([(1, -52), (8, -52), (22, -49), (34, -52), (47, -55), (60, -50), (78, -56), (96, -48), (120, -56), (150, -46), (186, -58), (226, -50), (262, -60)], 1.)
CAMP = np.array([3., -2.])
TO_CAMP = curve([(38, -4), (28, -1), (18, -5), (7, -3)], .5)      # trodden: from the road into its open side
STAIR = curve([(63, 132), (54, 126), (43, 125), (33, 127), (27, 133), (23, 141), (12, 150)], .5)      # the foot path down to the cove


def at_z(z, k):
    return np.interp(z, HIGH[:, 0], HIGH[:, k])


def soft_z(z, k):
    """the same without its corners"""
    return sum(at_z(z + d, k) * w for d, w in ((-22, .15), (-11, .22), (0, .26), (11, .22), (22, .15)))


def coast(p, near=False):
    d, s, side = line_far(p, LINE_NEAR if near else LINE)
    return d * side, s


def stack(p, k):
    """inside one of the stacks: how far from its edge (over 0), and a number that runs round it"""
    x, z, a, b, turn, _, _ = STACKS[k]
    q = p - np.array([x, z])
    c, s = np.cos(turn), np.sin(turn)
    u, v = q[..., 0] * c + q[..., 1] * s, -q[..., 0] * s + q[..., 1] * c
    r = np.sqrt((u / a) ** 2 + (v / b) ** 2) + 1e-6
    r = (np.abs(u / a) ** 3 + np.abs(v / b) ** 3) ** (1 / 3) + 1e-6      # rather a block than an egg
    return (1 - r) * np.hypot(u, v) / r, np.arctan2(v, u) * (a + b) * .5


def hole(p):
    q = p - HOLE
    r = np.hypot(q[..., 0], q[..., 1] * 1.25)
    return r - 3.3 - .7 * noise(p, 5., 71, 2), np.arctan2(q[..., 1], q[..., 0]) * 4.


def cove(p):
    """how high the hollow round the cove stands"""
    a, b = COVE
    t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    d = np.linalg.norm(p - a - t[..., None] * (b - a), axis=-1)
    d = d + 5. * noise(p, 24, 72, 3) * step(6, 24, d)
    return 1.6 + .80 * np.maximum(d - 12.5, 0) ** 1.02


def top(p, e, e_road, side_road):
    """how high the land stands, without looking whether there is any. e: how far inland, e_road: metres from the road, side_road: 1 towards the sea"""
    z = p[..., 1]
    h = soft_z(z, 1)
    sea = side_road > 0
    r = np.where(sea, e_road, 0)
    # towards the sea it rises to the headlands
    out = step(3, 60, r) * step(170, 20, e)
    h = h + soft_z(z, 2) * np.where(sea, out, step(120, 10, e) * step(3, 60, e_road))      # the road itself keeps its own height on both sides
    l = np.where(sea, 0, e_road)
    far = np.maximum(l, 0)
    h = h + .050 * np.maximum(far - 6, 0) * (1 + .5 * noise(p, 160, 73, 2)) + 5.5 * step(10, 70, far) * noise(p, 90, 74, 3) + 1.4 * step(3, 24, e_road) * noise(p, 30, 75, 3)
    hills = noise(p + 90 * noise(p, 700, 76, 2)[..., None], 620, 77, 4, .45)
    h = h + step(90, 900, far) * (90 * np.maximum(hills + .25, 0) + 24 * noise(p, 210, 78, 4))
    # its edge is round and trodden, and a little lower
    h = h - 1.5 * step(9, 0, e) ** 2 + .5 * noise(p, 11, 79, 3) * step(2.5, 7, e_road)
    return h


def soft_min(a, b, k):
    q = np.clip(.5 + .5 * (b - a) / k, 0, 1)
    return b + (a - b) * q - k * q * (1 - q)


_level = []


def brook_level():
    """how high its water stands at each point of BROOK: it only ever climbs from the fall"""
    if not _level:
        e, _ = coast(BROOK)
        d, _, side = line_far(BROOK, ROAD)
        h = ndimage.gaussian_filter1d(top(BROOK, np.maximum(e, 0), d, -side), 7, mode='nearest')
        _level.append(np.maximum.accumulate(h - .50))
    return _level[0]


def groove(p, h):
    """the land with the bed of the brook in it. Gives also metres from its middle"""
    d, s, _ = line_far(p, BROOK)
    cut = step(6.5, 1.3, d)
    lies = np.interp(s, np.arange(len(BROOK)), brook_level()) - .38 * step(1.5, .5, d)
    return np.where(d < 6.5, np.minimum(h, h * (1 - cut) + lies * cut), h), d


def bed(p, e):
    """the ground of the sea"""
    d = np.maximum(-e, 0)
    return -(7.5 + .05 * d + 4 * step(60, 500, d) + 1.6 * noise(p, 34, 80, 3) + 14 * step(400, 1600, d))

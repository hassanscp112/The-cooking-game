"""What a roast hangs from beside the camp fire: a springy pole held by a heap of stones, a cord, a hook, the string round a shank, a pan for the fat. The meat itself is a part of an animal,
see animals.py. The first leg, which was a model of its own, is in archive/roast-first-leg.
   python3 tools/art/roast.py game/roast
Metres, Y up. The zero point of the pole is on the ground under the hook. The string's zero is where it lies in the hook.
A peg stands off the pole to one side only and slants up, and no string lies across another: nothing here may look like a cross."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb, Noise
from solids import TILE, V, Part, ends, iron, lathe, rod, rods, smooth, unit

OUT = sys.argv[1]
os.makedirs(OUT, exist_ok=True)
N1, N2 = Noise(11), Noise(31)
mix = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t

# ------------------------------------------------------------ what it hangs from
FOOT = V(-1.225, 0, -.770)                           # where the pole stands, seen from the ground under the hook
TIP = 1.66


def pole_line():
    way = unit(-FOOT)
    far = np.linalg.norm(FOOT)
    pts = [FOOT - way * .06 + V(0, -.05, 0), FOOT + way * .10 + V(0, .92, 0), FOOT + way * (far * .52) + V(0, 1.74, 0), V(0, TIP, 0) + way * .09]
    s = np.linspace(0, 1, 15)[:, None]
    line = (1 - s) ** 3 * pts[0] + 3 * (1 - s) ** 2 * s * pts[1] + 3 * (1 - s) * s ** 2 * pts[2] + s ** 3 * pts[3]
    side = unit(np.cross(way, [0, 1, 0]))
    return line + side * (.020 * np.sin(s * 9) * s * (1 - s) * 3), s[:, 0]


PEG = 7                                              # which place of the pole's line it grows from


def peg(at, up, side):
    return [at + side * .010, at + side * .055 + up * .008 + V(0, .022, 0), at + side * .105 + V(0, .050, 0), at + side * .150 + V(0, .092, 0)]


def pole():
    p, cut = Part(), Part()
    line, s = pole_line()
    g = np.random.default_rng(3)
    knots = [(.18, 1.0), (.36, 4.0), (.55, 2.2), (.74, 5.2)]

    def r(i, an):
        q = .040 * (1 - s[i]) ** .8 + .0125
        for k, a in knots:
            q += .009 * math.exp(-((s[i] - k) / .035) ** 2) * max(0, math.cos(an - a)) ** 2
        return q
    P, U = rods(line, r, 7, TILE, start=V(0, 0, 1), around=.25, rough=.06, seed=5)
    n = P - line[:, None]
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    fire = unit(V(.725, .3, .34))
    bark = np.clip(.75 * N1(P * V(1, .4, 1), 7.) + .1, 0, 1) * smooth(.95, .5, s)[:, None]
    C = np.stack([.72 + .28 * N2(P, 9.), np.zeros(P.shape[:2]), bark, .45 + .5 * np.clip(n @ fire, 0, 1)], -1)
    p.grid(P, U, C)
    ends(cut, P[-1], unit(line[-1] - line[-2]), (1, 0, 0, .7))
    side = unit(np.cross([0, 1, 0], unit(-FOOT)))    # to the cook
    for k, a in ((5, .8), (9, 3.9), (PEG, None)):    # where twigs were cut off, and one that was left: the next leg waits on it
        up = unit(line[k + 1] - line[k])
        if a is None:
            stub, thick = peg(line[k], up, side), [.017, .0155, .0145, .013]
        else:
            d = unit(P[k, int(a)] - line[k])
            stub, thick = [line[k] + d * .012, line[k] + d * .050 + up * .034], [.011, .011]
        Q, W = rods(stub, lambda i, an: thick[i], 6, TILE, around=.12)
        p.grid(Q, W, np.ones(Q.shape[:2] + (4,)) * [.85, 0, .3, .6])
        ends(cut, Q[-1], unit(stub[1] - stub[0]), (1, 0, 0, .6))
    return p, cut


def lump(part, at, size, seed, dark=.55, flat=None):
    """a stone: a block with its corners knocked off. `flat`: and nothing of it higher than this"""
    from scipy.spatial import ConvexHull
    g = np.random.default_rng(seed)
    q = g.normal(size=(15, 3))
    q = q / np.linalg.norm(q, axis=1, keepdims=True) * g.uniform(.80, 1.05, (15, 1)) * size
    a = g.uniform(0, 6.28)
    q = q @ np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]) + at
    if flat:
        q[:, 1] = np.minimum(q[:, 1], flat)
    h = ConvexHull(q)
    T = q[h.simplices]
    m = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])
    bad = np.einsum('ij,ij->i', m, T.mean(1) - q.mean(0)) < 0
    T[bad] = T[bad][:, ::-1]
    m = np.abs(np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0])).argmax(1)
    uv = np.where(m[:, None, None] == 1, T[..., [0, 2]], np.where(m[:, None, None] == 0, T[..., [2, 1]], T[..., [0, 1]])) / TILE * 1.6 + g.random(2)
    y = T[..., 1]
    C = np.stack([mix(dark, 1, smooth(.0, .16, y)) * (.85 + .15 * g.random()), .35 * smooth(.05, .0, y), .62 * smooth(.10, .24, y) * g.random() + 0 * y, .30 + .6 * smooth(.0, .10, y)], -1)
    part.flat(T, uv, C)


STONE, STONE_TOP = V(.17, 0, -.32), .098              # a flat one beside them, seen from the foot of the pole: the brush lies on it


def heap():
    p = Part()
    g = np.random.default_rng(8)
    for k in range(6):                                # a ring of stones leaning on the foot, two on top of them
        a = k / 6 * 2 * math.pi + g.uniform(-.2, .2)
        s = g.uniform(.095, .125)
        lump(p, FOOT + V(math.cos(a) * .165, s * .50, math.sin(a) * .165), V(s * 1.15, s * .85, s), 20 + k)
    for k, a in enumerate((.5, 2.7, 4.6)):
        lump(p, FOOT + V(math.cos(a) * .095, .195, math.sin(a) * .095), V(.080, .062, .070), 40 + k, .8)
    lump(p, FOOT + STONE + V(0, .035, 0), V(.185, .10, .135), 52, .8, STONE_TOP)
    return p


def hook():
    """an S of bent iron; its zero is the middle of the upper bow, the cord comes from above"""
    p = Part()
    R, r = .019, .0058
    line = [V(math.sin(t) * R, math.cos(t) * R - R, 0) for t in np.linspace(-2.3, 1.4, 7)]
    low = V(0, -.092, 0)
    line += [V(.004, -.050, 0)] + [low + V(-math.sin(t) * R * 1.2, -math.cos(t) * R * 1.2, 0) for t in np.linspace(math.pi * .55, -math.pi * .62, 7)]
    rod(p, line, r, 6, rust=.25, see=.9, start=V(0, 0, 1))
    return p


def loop():
    """the cord round a shank and up into the hook. Zero is where it lies in the hook, the shank is 22 mm thick to each side; the game makes it wider"""
    p = Part()
    R, low = .0245, -.062
    a = np.linspace(0, 2.2 * 2 * math.pi, 30)        # twice round, always downwards: rings would lie across the two ends
    line = [V(math.cos(x) * R, low - .016 * x / 13.8, math.sin(x) * R) for x in a]
    P, W = rods(line, .0052, 5, .07, start=V(0, 1, 0), around=1)
    p.grid(P, W, np.ones(P.shape[:2] + (4,)) * [.9, 0, 0, .6])
    for x in (0, math.pi):                           # and up on both sides of the bone
        o = V(math.cos(x), 0, math.sin(x))
        line = [o * R + V(0, low - .003, 0), o * R * .93 + V(0, low * .62, 0), o * R * .45 + V(0, low * .22, 0), o * .0045 + V(0, .000, 0), V(0, .004, 0)]
        P, W = rods(line, .0050, 5, .07, around=1)
        p.grid(P, W, np.ones(P.shape[:2] + (4,)) * [1, 0, 0, .6])
    return p


def cord():
    """two strands side by side, one metre long, hanging from the zero point; the shader winds them round each other"""
    p = Part()
    n = 44
    for k in (0, 1):
        line = [V((.0050 if k else -.0050), -y, 0) for y in np.linspace(0, 1, n)]
        P, W = rods(line, .0052, 5, .07, start=V(1, 0, 0), around=1)
        p.grid(P, W, np.ones(P.shape[:2] + (4,)))
    return p


def pan():
    """wide and low, its long handle goes to the cook (+z), away from the fire"""
    p = Part()
    prof = [(0, .0165), (.045, .017), (.150, .0225), (.206, .028), (.248, .066), (.255, .068), (.260, .062), (.219, .016), (.150, .008), (0, .008)]

    def col(P, L):
        inside = (np.arange(len(P)) < 6)[:, None]
        return iron(P, None, np.where(inside, .46, .85), .02 + .16 * N1(P, 9.), 0, .8)
    lathe(p, prof[::-1], 24, col, flip=True)
    for a in (.4, 2.5, 4.6):                          # three little feet
        o = V(math.cos(a), 0, math.sin(a))
        rod(p, [o * .186 + V(0, .016, 0), o * .200 + V(0, -.012, 0)], .010, 5, rust=.2)
    rod(p, [V(0, .0435, .240), V(0, .055, .272), V(0, .074, .364)], .0095, 6, rust=.2, caps=False)
    return p


def grip():
    """the wood on the pan's handle"""
    p, cut = Part(), Part()
    line = [V(0, .070, .344), V(0, .079, .386), V(0, .096, .466), V(0, .105, .508)]
    P, U = rods(line, lambda i, a: [.0125, .0138, .0135, .0148][i], 8, TILE, start=V(0, 1, 0), around=.12)
    p.grid(P, U, np.ones(P.shape[:2] + (4,)) * [.80, 0, 0, .7])
    for k, w in ((0, line[0] - line[1]), (-1, line[-1] - line[-2])):
        ends(p, P[k] if k else P[k][::-1], unit(w), (.9, 0, 0, .7))
    return p


if __name__ == '__main__':
    glb = Glb()
    m = {k: glb.material(k) for k in ('string', 'wood', 'cut', 'stone', 'iron')}
    n = loop().put(glb, 'Loop', m['string']) + cord().put(glb, 'Cord', m['string'])
    w, c = pole()
    n += w.put(glb, 'Pole', m['wood']) + c.put(glb, 'Pole_End', m['cut']) + heap().put(glb, 'Heap', m['stone'])
    n += hook().put(glb, 'Hook', m['iron']) + pan().put(glb, 'Pan', m['iron']) + grip().put(glb, 'Grip', m['wood'])
    glb.save(os.path.join(OUT, 'roast.glb'))
    line, s = pole_line()
    up, side = unit(line[PEG + 1] - line[PEG]), unit(np.cross([0, 1, 0], unit(-FOOT)))
    print('together', n, 'triangles. The peg ends at', np.round(peg(line[PEG], up, side)[-1], 3), 'the pole runs through', [list(np.round(line[k], 3)) for k in (0, 4, 7, 10, 14)], 'side', np.round(side, 3))

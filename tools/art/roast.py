"""The roast that hangs beside the camp fire: a leg of lamb on a twisted cord, from a springy pole held by a heap of stones, a pan below.
   python3 tools/art/roast.py SCANS_DIR game/roast
Metres, Y up. The zero point of the stand is on the ground under the hook. The leg's zero is where its loop hangs on the hook.
One string winds down round the meat and never meets another one: a net would be full of crosses."""
import math
import os
import sys

import numpy as np
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from scans import read, small
from sdfkit import Glb, Noise, hexc, picture, step
from solids import TILE, V, Part, ends, iron, lathe, rod, rods, smooth, unit

SCANS, OUT = sys.argv[1:3]
os.makedirs(OUT, exist_ok=True)
folder = lambda n: os.path.join(SCANS, n)
N1, N2 = Noise(11), Noise(31)
mix = lambda a, b, t: np.asarray(a, float) * (1 - t) + np.asarray(b, float) * t
lum = lambda c: c @ [.3, .59, .11]

# ------------------------------------------------------------ the leg of lamb
LONG = .52
COIL = (.315, .205, 2.55)                              # the string: where it begins (0 top .. 1 bottom), how far down in one turn, how many turns
KT = [0, .012, .035, .06, .095, .115, .15, .20, .27, .335, .365, .395, .43, .47, .51, .545, .58, .615, .655, .69, .725, .765, .80, .84, .885, .925, .96, .985, 1.]
KR = np.array([0, .60, .98, 1.02, .82, .78, 1.45, 1.80, 2.25, 2.72, 2.95, 3.25, 3.60, 3.92, 4.22, 4.42, 4.60, 4.72, 4.76, 4.72, 4.66, 4.50, 4.28, 3.92, 3.30, 2.55, 1.70, .95, 0]) * .0258


def beside(t, a):
    """how far from the string, along the leg, in shares of its length"""
    u = (t - COIL[0]) / COIL[1] - a / (2 * np.pi)
    k = np.clip(np.round(u), 0, 9)
    d = (u - k) * COIL[1]
    s = k + a / (2 * np.pi)
    return np.where(s > COIL[2], 1., d)


def middle(t):
    t = np.asarray(t, float)
    return np.stack([.030 * np.sin(t * 4.4 - .5) * step(.05, .5, t) - .004, -t * LONG, .018 * np.sin(t * 3.0 + .6) - .010], -1)


def radius(t, a):
    """how far the skin is from the middle line: big muscles side by side, pressed in by the string"""
    r = np.interp(t, KT, KR)
    meat = step(.12, .30, t)
    big = .13 * np.cos(a - .5 - .8 * t) * step(.3, .7, t) + .085 * np.cos(2 * a + 1.1 + 1.6 * t) + .035 * np.cos(3 * a + 5 * t)                     # it is flatter on the inside of the leg
    seams = 0
    for k, (a0, turn, deep) in enumerate(((1.35, 1.3, .17), (3.35, -.9, .13), (5.15, .8, .15))):       # where two muscles meet
        d = (a - a0 - turn * (t - .55) + np.pi) % (2 * np.pi) - np.pi
        seams = seams - deep * np.exp(-(d / .17) ** 2) * step(.24, .42, t) * step(.97, .80, t)
    r = r * (1 + meat * (big + seams))
    d = beside(t, a)
    r = r * (1 - .075 * np.exp(-(d / .013) ** 2) + .012 * np.exp(-((np.abs(d) - .034) / .018) ** 2))
    knuckle = 1 + .13 * np.cos(2 * a + .4) * step(.10, .04, t)
    return r * knuckle


def leg():
    K = 32
    ts = np.array(KT)
    a = np.arange(K + 1) / K * 2 * np.pi
    P = np.zeros((len(ts), K + 1, 3))
    for i, t in enumerate(ts):
        r = radius(t, a % (2 * np.pi))
        P[i] = middle(t) + np.stack([np.cos(a) * r, 0 * a, np.sin(a) * r], -1)
    P[0], P[-1] = middle(0) + [0, .004, 0], middle(1)
    U = np.stack(np.broadcast_arrays(np.arange(K + 1) / K, ts[:, None]), -1)
    C = np.ones(P.shape[:2] + (4,))
    p = Part()
    p.grid(P, U, C)
    return p


def string():
    p = Part()
    a = np.linspace(0, COIL[2], int(COIL[2] * 20) + 1) * 2 * np.pi
    t = COIL[0] + COIL[1] * a / (2 * np.pi)
    r = np.array([radius(x, y % (2 * np.pi)) for x, y in zip(t, a)]) + .0018
    line = middle(t) + np.stack([np.cos(a) * r, 0 * a, np.sin(a) * r], -1)
    P, W = rods(line, .0044, 4, .05, start=V(0, 1, 0), around=1, turn=.78)
    p.grid(P, W, np.ones(P.shape[:2] + (4,)) * [1, 0, 0, .6])
    for k in (0, len(a) - 1):                         # tied off: two short ends side by side
        o = unit(V(math.cos(a[k]), 0, math.sin(a[k])))
        s = V(-o[2], 0, o[0])
        for w in (-1, 1):
            tail = [line[k] + s * w * .003, line[k] + o * .008 + s * w * .007 + V(0, .003, 0), line[k] + o * .008 + s * w * .010 - V(0, .022 + .005 * w, 0)]
            P, W = rods(tail, .0036, 3, .05, around=1)
            p.grid(P, W, np.ones(P.shape[:2] + (4,)) * [.95, 0, 0, .6])
    return p


def herbs():
    """sprigs of rosemary pushed under the string. They lie along it: across, they would make crosses with it"""
    p = Part()
    g = np.random.default_rng(4)
    for a0 in (.3, 2.3, 4.6, 7.0, 9.2, 11.4, 13.6):
        long = min(1.5, (COIL[2] * 2 * math.pi - a0)) * g.uniform(.75, 1.)
        an = a0 + np.linspace(0, long, 9)
        ts = COIL[0] + COIL[1] * an / (2 * math.pi) + g.uniform(.008, .016) * (1 if a0 < 12 else -1) + .010 * np.sin(np.linspace(0, 3, 9))
        line = [middle(t) + V(math.cos(a), 0, math.sin(a)) * (float(radius(np.array(t), np.array(a % (2 * math.pi)))) + .006) for t, a in zip(ts, an)]
        T, W, C = [], [], []
        for k in range(len(line) - 1):
            d = unit(line[k + 1] - line[k])
            o = unit(line[k] - middle(ts[k]))
            s = unit(np.cross(d, o))
            for w in (-1, 1):                        # needles both sides, and one that stands up
                b = line[k] + d * g.uniform(0, .006)
                tip = b + (s * w * .8 + d * .9 + o * g.uniform(.15, .6)) * g.uniform(.019, .027)
                n = [b - d * .0045, b + d * .0045, tip]
                T += [n, n[::-1]]
                u = g.random(2)
                W += [[u, u + [.004, 0], u + [0, .012]]] * 2
                C += [[[g.uniform(.75, 1.), 0, 0, .7]] * 3] * 2
        p.flat(T, W, C)
    return p


def leg_paint():
    n = 256
    T, A = np.meshgrid((np.arange(n) + .5) / n, (np.arange(n) + .5) / n * 2 * np.pi, indexing='ij')
    t, a = T, A
    r = np.interp(t, KT, KR)
    P = middle(t) + np.stack([np.cos(a) * r, 0 * a, np.sin(a) * r], -1)
    even = lambda q, k: q - ndimage.gaussian_filter(q, k, mode='wrap')
    pick = lambda q, x, y: ndimage.map_coordinates(q, [y % 1024, x % 1024], order=1, mode='grid-wrap')
    hide, wood, crust = read(folder('leather_cracked')), read(folder('wood_oiled-dark')), read(folder('leather_wrinkled'))
    fibre, veins, fold = even(lum(wood), 9), even(lum(hide), 14), even(lum(crust), 20)
    ax = a / (2 * np.pi) * 1024
    # the grain runs down the leg; it leans with the muscles
    lean = 60 * np.sin(a * 2 + 3 * t) + 40 * N1.fbm(P, 14.)
    g = pick(fibre, t * 900, ax * 1.0 + lean) / fibre.std()
    v = pick(veins, ax + 30 * np.sin(t * 7), t * 760) / veins.std()
    w = pick(fold, ax * 1.0, t * 700 + 90) / fold.std()
    flesh = mix(hexc('#4a0f10'), hexc('#8c2b22'), step(-1.7, 1.7, g * .8 + (N1.fbm(P, 22.) - .5) * 4)[..., None])
    b = a - 1.5 * t                                                          # they lean, like the muscles
    r2 = np.interp(t, KT, KR)
    P = np.stack([np.cos(b) * r2, -t * LONG, np.sin(b) * r2], -1)
    fat = (N2.fbm(P * [1, .8, 1] + 3, 15., 4) - .5) * 6.0 + (N1.fbm(P * [1, .3, 1] + 5, 40., 3) - .5) * 1.7 + .26 * np.cos(a - .9) + .30 * step(.36, .20, t) + .10 * np.tanh(v) - .06       # clouds of fat with torn edges, most of them on the outside of the leg
    sheet = step(.10, .24, fat)
    tallow = mix(hexc('#c9a273'), hexc('#ecd9b0'), step(-1.6, 1.6, v * .7 + w * .5)[..., None])
    thin = step(-.10, .16, fat) * .42                                      # it thins out into a skin the red looks through
    c = mix(flesh, tallow, np.maximum(sheet, thin)[..., None])
    rim = np.exp(-((fat - .13) / .05) ** 2)
    c = c * (1 - .28 * rim[..., None])
    bone = step(.150, .128, t + .012 * np.sin(a * 3) + .006 * np.sin(a * 7 + 1))
    ivory = mix(hexc('#b39a75'), hexc('#e3d3b0'), step(-1.5, 1.5, w * .6 + v * .5)[..., None]) * mix(.62, 1, step(.0, .05, t))[..., None]
    c = mix(c, ivory, bone[..., None])
    cuff = np.exp(-((t - .155 + .012 * np.sin(a * 3)) / .014) ** 2)
    c = c * (1 - .38 * cuff[..., None])
    press = np.exp(-(beside(t, a) / .010) ** 2)
    c = c * (1 - .40 * press)[..., None]
    grain = np.clip(.5 + .16 * g + .14 * w + .10 * v - .22 * np.clip(press, 0, 1), 0, 1)       # high places brown first
    picture(os.path.join(OUT, 'lamb.png'), np.concatenate([c, np.clip(sheet * .8 + thin * .5, 0, 1)[..., None] * (1 - bone)[..., None]], -1))
    picture(os.path.join(OUT, 'lamb_grain.png'), np.stack([grain, bone, np.clip(1 - .6 * press, 0, 1)], -1))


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
    for k, a in ((5, .8), (9, 3.9)):                 # where twigs were cut off
        d = unit(P[k, int(a)] - line[k])
        up = unit(line[k + 1] - line[k])
        stub = [line[k] + d * .012, line[k] + d * .050 + up * .034]
        Q, W = rods(stub, .011, 5, TILE, around=.12)
        p.grid(Q, W, np.ones(Q.shape[:2] + (4,)) * [.85, 0, .3, .6])
        ends(cut, Q[-1], unit(stub[1] - stub[0]), (1, 0, 0, .6))
    return p, cut


def lump(part, at, size, seed, dark=.55):
    """a stone: a block with its corners knocked off"""
    from scipy.spatial import ConvexHull
    g = np.random.default_rng(seed)
    q = g.normal(size=(15, 3))
    q = q / np.linalg.norm(q, axis=1, keepdims=True) * g.uniform(.80, 1.05, (15, 1)) * size
    a = g.uniform(0, 6.28)
    q = q @ np.array([[math.cos(a), 0, math.sin(a)], [0, 1, 0], [-math.sin(a), 0, math.cos(a)]]) + at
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


def heap():
    p = Part()
    g = np.random.default_rng(8)
    for k in range(6):                                # a ring of stones leaning on the foot, two on top of them
        a = k / 6 * 2 * math.pi + g.uniform(-.2, .2)
        s = g.uniform(.095, .125)
        lump(p, FOOT + V(math.cos(a) * .165, s * .50, math.sin(a) * .165), V(s * 1.15, s * .85, s), 20 + k)
    for k, a in enumerate((.5, 2.7, 4.6)):
        lump(p, FOOT + V(math.cos(a) * .095, .195, math.sin(a) * .095), V(.080, .062, .070), 40 + k, .8)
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
    """the cord round the shank and up over the hook, zero as the leg's"""
    p = Part()
    at = lambda t, a, g=.004: middle(t) + V(math.cos(a), 0, math.sin(a)) * (radius(t, a % (2 * math.pi)) + g)
    for k in range(2):
        line = [at(.100 + .020 * k, a) for a in np.arange(13) / 12 * 2 * math.pi]
        line[-1] = line[0]
        P, W = rods(line, .0056, 5, .07, start=V(0, 1, 0), around=1, closed=True)
        P[-1] = P[0]
        p.grid(P, W, np.ones(P.shape[:2] + (4,)) * [.9, 0, 0, .6])
    top = V(0, .052, 0)
    for a in (0, math.pi):
        line = [at(.105, a + .1, .006), at(.045, a + .1, .008), at(.0, a, .012) + V(0, .012, 0), top + V(math.cos(a) * .010, -.012, 0), top + V(0, 0, 0)]
        P, W = rods(line, .0054, 5, .07, around=1)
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
    p = Part()
    prof = [(0, .022), (.100, .022), (.145, .026), (.178, .058), (.184, .060), (.188, .055), (.156, .016), (.100, .008), (0, .008)]

    def col(P, L):
        inside = (np.arange(len(P)) < 5)[:, None]
        return iron(P, None, np.where(inside, .70, .95), .10 + .3 * N1(P, 9.), 0, .8)
    lathe(p, prof[::-1], 20, col, flip=True)
    for a in (.4, 2.5, 4.6):                          # three little feet
        o = V(math.cos(a), 0, math.sin(a))
        rod(p, [o * .128 + V(0, .016, 0), o * .140 + V(0, -.012, 0)], .010, 5, rust=.2)
    grip = [V(-.170, .046, -.040), V(-.235, .060, -.022), V(-.235, .060, .022), V(-.170, .046, .040)]
    rod(p, grip, .0085, 6, rust=.2, caps=False)
    return p


if __name__ == '__main__':
    leg_paint()
    glb = Glb()
    m = {k: glb.material(k) for k in ('meat', 'string', 'wood', 'cut', 'stone', 'iron')}
    n = leg().put(glb, 'Leg', m['meat']) + string().put(glb, 'String', m['string']) + loop().put(glb, 'Loop', m['string']) + cord().put(glb, 'Cord', m['string'])
    w, c = pole()
    n += herbs().put(glb, 'Herbs', m['string'])
    n += w.put(glb, 'Pole', m['wood']) + c.put(glb, 'Pole_End', m['cut']) + heap().put(glb, 'Heap', m['stone'])
    n += hook().put(glb, 'Hook', m['iron']) + pan().put(glb, 'Pan', m['iron'])
    glb.save(os.path.join(OUT, 'roast.glb'))
    print('together', n)

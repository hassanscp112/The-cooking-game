"""The barbecue: a round bowl of iron on three legs with a grate over its coals, a wooden shelf at the cook's right hand, the long turner, and the round
wooden boards on which it is served.
   python3 tools/art/grill.py game/grill
Writes grill.glb (Stand, Grate, Turner, Board, Rub_Bowl, Rub_Heap, Lamp). Metres, Y up, the cook stands at -Z. Stand: zero on the ground under the middle of the bowl.
Grate and Board: zero in the middle of their underside. Turner: zero in the middle of the blade, the handle goes to +Z.
All bars of the grate run the same way and nothing lies across them: they only lie on the hoop. The numbers in capitals stand in game/grill/grill.gd or part.gd too.
Vertex colours as in game/look/scan.gdshader: r shade, g the second tile, b the third, a what the camp fire sees."""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from sdfkit import Glb  # noqa: E402
from solids import TILE, Part, V, ends, rod, rods, smooth  # noqa: E402

HIGH = .800                                          # the grate lies here
RIM = .300                                           # as wide is the bowl
GAP = .0205                                          # from bar to bar
HOOP = .288
SHELF = (-.905, -.345, .250, .790)                   # x from, to, half of z, its top

AROUND = 28


def lathe(p, line, col, sides=AROUND, flip=False, wob=0., soft=True, tile=TILE):
    line = np.asarray(line, float)
    an = np.arange(sides + 1) * 2 * math.pi / sides
    w = 1 + wob * (np.sin(2 * an + .7) + .6 * np.sin(3 * an + 2.))
    w[-1] = w[0]
    P = np.stack([line[:, :1] * np.cos(an) * w, np.repeat(line[:, 1:], sides + 1, 1), line[:, :1] * np.sin(an) * w], -1)
    P[:, -1] = P[:, 0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    U = np.stack(np.broadcast_arrays(an / 2 / math.pi * max(line[:, 0]) * 6.3 / tile, L[:, None] / tile), -1)
    p.grid(P, U, col(P) if callable(col) else np.broadcast_to(np.asarray(col, float), P.shape[:2] + (4,)), flip=flip, soft=soft)
    return P


def box(p, mid, half, col, along=0, lift=None, round_=.004):
    """a sawn board with broken edges. along: the axis its grain runs along"""
    m, h = V(*mid), V(*half)
    a, b, c = along, (along + 1) % 3, (along + 2) % 3
    r = round_
    sec = [(h[b], h[c] - r), (h[b] - r, h[c]), (-h[b] + r, h[c]), (-h[b], h[c] - r), (-h[b], -h[c] + r), (-h[b] + r, -h[c]), (h[b] - r, -h[c]), (h[b], -h[c] + r)]
    sec.append(sec[0])
    k = 4
    P, U = np.zeros((k + 1, 9, 3)), np.zeros((k + 1, 9, 2))
    run = np.concatenate([[0], np.cumsum([math.hypot(sec[i + 1][0] - sec[i][0], sec[i + 1][1] - sec[i][1]) for i in range(8)])])
    for i in range(k + 1):
        t = -1 + 2 * i / k
        for j, (x, y) in enumerate(sec):
            q = np.zeros(3)
            q[a], q[b], q[c] = t * h[a], x, y
            P[i, j] = q + m
            U[i, j] = (run[j] / TILE * 2.2 + m[2] * 1.7, (t * h[a] + m[a]) / TILE * 2.2)
    if lift:
        P[..., 1] += lift(P[..., 0], P[..., 2])
    C = np.zeros((k + 1, 9, 4))
    C[...] = col
    p.grid(P, U, C, soft=False)
    for i, s in ((0, -1), (k, 1)):
        d = np.zeros(3)
        d[a] = s
        ends(p, P[i], d, tuple(np.array(col) * [.62, 1, 1, 1]))


def stand():
    p = Part()
    soot = lambda q: np.stack([.92 - .30 * smooth(.74, .58, q[..., 1]), 0 * q[..., 0], .35 * smooth(.70, .80, q[..., 1]) * .6, np.ones(q.shape[:2])], -1)
    out = [(.0, .548), (.090, .550), (.180, .572), (.246, .620), (.284, .686), (.299, .750), (RIM, .784)]
    lathe(p, out, soot, flip=True, wob=.0015)
    ins = [(.0, .556), (.088, .558), (.176, .580), (.240, .626), (.277, .690), (.291, .752), (.292, .784)]
    lathe(p, ins, lambda q: np.stack([.42 + .3 * smooth(.70, .79, q[..., 1]), 0 * q[..., 0], np.ones(q.shape[:2]), .5 * np.ones(q.shape[:2])], -1), flip=False, wob=.0015)
    an = np.linspace(0, 2 * math.pi, AROUND + 1)
    rod(p, [V(.296 * math.cos(a), .785, .296 * math.sin(a)) for a in an], .0072, 6, 1.1, .05, closed=True, caps=False)
    for d in (38, 142, 270):                                 # three legs, each goes out at its foot
        a = math.radians(d)
        o = V(math.cos(a), 0, math.sin(a))
        rod(p, [o * .262 + V(0, .700, 0), o * .276 + V(0, .640, 0), o * .285 + V(0, .480, 0), o * .300 + V(0, .250, 0), o * .322 + V(0, .060, 0), o * .342 + V(0, .012, 0), o * .378 + V(0, .009, 0)], .0115, 7, .95, .12)
        for y in (.690, .655):                               # riveted on
            q = o * (.278 if y > .67 else .268) + V(0, y, 0)
            rod(p, [q, q + o * .012], .0075, 6, 1.1, .1)
    # the shelf: three sawn boards, two irons from the bowl carry them, and two legs of wood
    x0, x1, hz, top = SHELF
    w = 2 * hz / 3
    for i in range(3):
        z = -hz + w * (i + .5)
        s = (1.02, .90, .97)[i]
        box(p, ((x0 + x1) / 2 + (.006, -.005, .002)[i], top - .014, z), ((x1 - x0) / 2, .014, w / 2 - .0025), (s, 1., 0, 1.), 0, lambda x, z_: .0012 * np.sin(x * 9 + z_ * 20))
    for z in (-.155, .155):
        rod(p, [V(-.245, .690, z), V(-.290, .735, z), V(-.345, .7560, z), V(-.700, .7565, z)], .0085, 6, .8, .1)
        q = [(x0 + .070, top - .028), (x0 + .066, .5), (x0 + .052, .0)]
        P, U = rods([V(x, y, z * 1.22 + (top - y) * .05 * np.sign(z)) for x, y in q], .021, 7, TILE * .45, start=V(1, 0, 0), around=.24, turn=.3, rough=.05, seed=3)
        C = np.zeros(P.shape[:2] + (4,))
        C[...] = (.86, 1., 0, 1.)
        C[2, :, 0] = .5
        p.grid(P, U, C, soft=False)
    return p


def grate():
    p = Part()
    hot = lambda q: np.stack([1.0 - .25 * smooth(.20, .05, np.hypot(q[..., 0], q[..., 2])), 0 * q[..., 0], .85 * smooth(.29, .16, np.hypot(q[..., 0], q[..., 2])), .7 * np.ones(q.shape[:2])], -1)
    an = np.linspace(0, 2 * math.pi, AROUND + 1)
    P, U = rods([V(HOOP * math.cos(a), .0095, HOOP * math.sin(a)) for a in an], .0062, 6, TILE * .5, start=V(0, 1, 0), around=.1, closed=True)
    p.grid(P, U, hot(P))
    n = int(HOOP / GAP)
    for i in range(-n, n + 1):
        x = i * GAP
        r = HOOP - .002
        z = math.sqrt(max(0., r * r - x * x))
        if z < .03:
            continue
        sag = .0006 * math.sin(i * 2.3)
        P, U = rods([V(x, .0068, -z), V(x, .0040 + sag, -z * .5), V(x, .0038 + sag, 0), V(x, .0040 + sag, z * .5), V(x, .0068, z)], .0033, 5, TILE * .5, start=V(0, 1, 0), around=.06, turn=.3 * i)
        C = hot(P)
        C[..., 0] *= (.94 + .12 * ((i * 7) % 5) / 4) * (.66 + .34 * smooth(.001, .0072, P[..., 1]))
        p.grid(P, U, C)
    for s in (-1, 1):                                        # an eye at each side to lift it by, bent up
        q = [V(s * (.285 + .036 * math.sin(a)), .0095 + .020 * math.sin(a), .050 * math.cos(a)) for a in np.linspace(.05, math.pi - .05, 8)]
        rod(p, q, .0052, 6, 1.1, .05)
    return p


def turner():
    """a wide blade on a long iron, and a wooden handle"""
    p = Part()
    x, z0, z1, t = .047, -.058, .046, .0017
    edge = [(-x, z1), (-x, z0 + .006), (-x + .006, z0), (x - .006, z0), (x, z0 + .006), (x, z1), (.020, z1 + .018), (-.020, z1 + .018)]
    for y, s in ((t, 1), (0., -1)):
        T, W = [], []
        for i in range(1, len(edge) - 1):
            tri = [edge[0], edge[i], edge[i + 1]]
            tri = tri if s < 0 else tri[::-1]
            T.append([(a, y * (1 if b > z0 + .01 else .5), b) for a, b in tri])
            W.append([(a / TILE * 2, b / TILE * 2) for a, b in tri])
        col = (1.15 if s > 0 else .75, 0, .25, .9)
        T = [t_ if np.cross(V(*t_[1]) - V(*t_[0]), V(*t_[2]) - V(*t_[0]))[1] * s > 0 else t_[::-1] for t_ in T]
        p.flat(T, W, [[col] * 3] * len(T))
    k = len(edge)
    for i in range(k):
        a, b = edge[i], edge[(i + 1) % k]
        q = [V(a[0], 0, a[1]), V(b[0], 0, b[1]), V(b[0], t, b[1]), V(a[0], t, a[1])]
        out = V((a[0] + b[0]) / 2, 0, (a[1] + b[1]) / 2)
        tri = [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
        for s in tri:
            if np.cross(s[1] - s[0], s[2] - s[0]) @ out < 0:
                s[1], s[2] = s[2], s[1]
        p.flat(tri, [[(0, 0), (.02, 0), (.02, .01)], [(0, 0), (.02, .01), (0, .01)]], [[(1.25, 0, 0, .9)] * 3] * 2)
    rod(p, [V(0, .003, .045), V(0, .012, .064), V(0, .034, .088), V(0, .104, .205), V(0, .112, .235), V(0, .118, .262)], .0052, 6, 1., .05)
    rod(p, [V(0, .1165, .256), V(0, .1215, .276)], .0125, 8, 1.2, .0)
    line = [(.262, .0115), (.280, .0130), (.305, .0138), (.345, .0128), (.380, .0135), (.400, .0150), (.412, .0110)]
    path = [V(0, .1180 + (z - .262) * .21, z) for z, _ in line]
    P, U = rods(path, lambda i, a: line[i][1], 8, TILE * .30, start=V(1, 0, 0), around=.22, turn=.3)
    C = np.zeros(P.shape[:2] + (4,))
    C[...] = (1.05, 1., 0, .9)
    p.grid(P, U, C)
    for i, j in ((0, 1), (-1, -2)):
        d = path[i] - path[j]
        ends(p, P[i], d / np.linalg.norm(d), (.9, 1., 0, .9))
    return p


def board():
    """turned out of one piece: a rim as high as a finger is thick, a groove for the juice, and a short ear to carry it by"""
    p = Part()
    N = 40
    ear = lambda a: np.exp(-(np.angle(np.exp(1j * (a - math.pi / 2))) / .20) ** 4)            # at +Z
    an = np.arange(N) * 2 * math.pi / N
    an = np.unique(np.round(np.concatenate([an, math.pi / 2 + np.linspace(-.32, .32, 9)]), 4))
    an = np.append(an, an[0] + 2 * math.pi)
    def ring(r, y, e=0.):
        q = r + e * ear(an)
        return np.stack([q * np.cos(an), np.full(len(an), y), q * np.sin(an)], -1)
    R = [ring(.0, .0125), ring(.070, .0125), ring(.126, .0125), ring(.133, .0102), ring(.140, .0108), ring(.147, .0150), ring(.155, .0188), ring(.163, .0196, .058), ring(.1685, .0170, .061), ring(.1680, .0060, .061), ring(.160, .0, .058), ring(.0, .0)]
    P = np.array(R)
    P[:, -1] = P[:, 0]
    U = np.stack([P[..., 0] / TILE * 2.4 + .11, P[..., 2] / TILE * 2.4 + P[..., 1] * .6], -1)
    C = np.zeros(P.shape[:2] + (4,))
    C[...] = (1.02, 1., 0, 1.)
    for i, s in ((3, .66), (4, .78), (8, .90), (9, .66), (10, .5), (11, .5)):
        C[i, :, 0] = s
    C[0:3, :, 0] = np.array([1.04, .98, .94])[:, None]
    p.grid(P, U, C)
    return p


def rub_bowl():
    """a small bowl turned out of dark wood"""
    p = Part()
    out = [(.0, .0), (.026, .0), (.030, .004), (.030, .008), (.041, .019), (.049, .034), (.0515, .044)]
    wood = lambda s: lambda q: np.stack([s * (.78 + .30 * smooth(.0, .044, q[..., 1])), np.ones(q.shape[:2]), 0 * q[..., 0], np.ones(q.shape[:2])], -1)
    lathe(p, out, wood(.86), sides=20, flip=True, wob=.006)
    lathe(p, [(.0515, .044), (.0490, .0455), (.0455, .0435), (.0440, .034)], wood(1.0), sides=20, flip=True, wob=.006)
    return p


def rub_heap():
    """what is in it: ground spices, heaped up, with the hollow three fingers left"""
    p = Part()
    N, K = 22, 7
    an = np.arange(N + 1) * 2 * math.pi / N
    P = np.zeros((K + 1, N + 1, 3))
    for i in range(K + 1):
        r = .0452 * i / K
        x, z = r * np.cos(an), r * np.sin(an)
        y = .0345 + .0135 * (1 - (i / K) ** 1.7) - .0085 * np.exp(-((x - .013) ** 2 + (z + .010) ** 2) / .013 ** 2) + .0012 * np.sin(x * 210 + 1.3 * np.sin(z * 190)) * np.cos(z * 230)
        P[i] = np.stack([x, y, z], -1)
    P[:, -1] = P[:, 0]
    U = np.stack([P[..., 0] * 9, P[..., 2] * 9], -1)
    C = np.ones(P.shape[:2] + (4,))
    C[..., 0] = .84 + .9 * (P[..., 1] - .040) / .010 * .16
    C[..., 1:3] = 0
    p.grid(P, U, C)
    return p


LAMP = (-.752, 1.118, .206)                          # its flame, over the far corner of the shelf: as high as it can be without standing before the food


def lamp():
    """a thin iron that grows out of the far corner of the shelf and bends over, and a round lantern of iron on it. Nothing in it crosses anything"""
    p = Part()
    x, y, z = LAMP
    iron = lambda q: np.stack([.78 + .25 * smooth(1.30, .80, q[..., 1]), 0 * q[..., 0], 0 * q[..., 0], np.ones(q.shape[:2])], -1)
    foot = V(-.884, SHELF[3] - .045, .232)
    top = V(x, y + .118, z)
    way = V(top[0] - foot[0], 0, top[2] - foot[2])
    bend = [foot, foot + V(0, .12, 0), foot + V(-.004, .30, .001), foot + V(-.006, .44, .001)]
    for a in np.linspace(.25, math.pi * .93, 8):             # over, and its end turns up a little for the ring
        bend.append(V(foot[0], foot[1] + .47, foot[2]) + way * (1 - math.cos(a)) / 2 * 1.03 + V(0, .062 * math.sin(a), 0))
    bend += [top + V(-.002, .006, 0), top + V(-.012, -.002, -.001)]
    P, U = rods(bend, lambda i, a: .0062 - .0022 * min(1., i / 11), 6, TILE * .5, start=V(1, 0, 0), around=.1)
    p.grid(P, U, iron(P))
    ring = [top + V(.0, -.014 + .012 * math.cos(a), .012 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 11)]
    rod(p, ring, .0021, 5, .9, .0, closed=True, caps=False)
    here = V(x, y, z)
    # a dish for the oil, and a roof like a hat
    _round(p, [(.0, -.046), (.030, -.045), (.040, -.038), (.043, -.028), (.039, -.028), (.034, -.034), (.0, -.036)], iron, here)
    _round(p, [(.050, .040), (.046, .046), (.028, .064), (.011, .078), (.007, .090), (.0, .092)], iron, here, True)
    _round(p, [(.048, .040), (.026, .058), (.0, .066)], lambda q: iron(q) * np.array([.5, 1, 1, 1]), here)
    for i in range(3):                                       # three uprights, none of them in front of another
        a = .5 + i * 2 * math.pi / 3
        o = V(math.cos(a), 0, math.sin(a))
        rod(p, [here + o * .040 + V(0, -.032, 0), here + o * .043 + V(0, .004, 0), here + o * .041 + V(0, .046, 0)], .0024, 5, .9, .0)
    rod(p, [here + V(0, -.037, 0), here + V(0, -.020, 0)], .0042, 5, 1.1, .0)                 # the wick
    return p


def _round(p, line, col, at, flip=False):
    """a lathe that stands somewhere else"""
    line = np.asarray(line, float)
    an = np.arange(15) * 2 * math.pi / 14
    P = np.stack([line[:, :1] * np.cos(an), np.repeat(line[:, 1:], 15, 1), line[:, :1] * np.sin(an)], -1) + at
    P[:, -1] = P[:, 0]
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    U = np.stack(np.broadcast_arrays(an / 2 / math.pi * max(line[:, 0]) * 6.3 / TILE, L[:, None] / TILE), -1)
    p.grid(P, U, col(P), flip=flip, soft=True)


if __name__ == '__main__':
    glb = Glb(2048)
    m = glb.material('Grill')
    stand().put(glb, 'Stand', m)
    grate().put(glb, 'Grate', m)
    turner().put(glb, 'Turner', m)
    board().put(glb, 'Board', m)
    rub_bowl().put(glb, 'Rub_Bowl', m)
    rub_heap().put(glb, 'Rub_Heap', m)
    lamp().put(glb, 'Lamp', m)
    glb.save(os.path.join(sys.argv[1], 'grill.glb'))

"""The cleaver and the wooden rest the cutting tools lie on, painted on the kit's picture (game/assets/cart/kit.png) -> game/tools/tools.glb
   python tools/art/cutting_tools.py
Handle along +Z, blade towards -Z, its edge down (-Y), like the kitchen knife. The rest: zero is the middle of its foot on the table,
-Z is the cook's side."""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from sdfkit import Glb  # noqa: E402

IRON = (352, 432, 452, 528)          # pieces of the picture, pixels of 1024: left, top, right, bottom
STEEL = (400, 246, 414, 306)
WOOD = (694, 309, 766, 346)          # the grain runs along u
DARK = (311, 233, 344, 304)          # the grain runs along v


class Shape:
    def __init__(self):
        self.v, self.n, self.u, self.t = [], [], [], []

    def face(self, pts, uv, out=None, normals=None):
        """a flat convex piece, its corners in any sense of turning; `out`: roughly which way it looks"""
        p = np.array(pts, float)
        nn = np.zeros(3)
        for i in range(1, len(p) - 1):
            nn += np.cross(p[i] - p[0], p[i + 1] - p[0])
        if np.linalg.norm(nn) < 1e-12:
            return
        nn /= np.linalg.norm(nn)
        k = list(range(len(p)))
        if out is not None and np.dot(nn, out) < 0:
            nn, k = -nn, k[::-1]
        at = len(self.v)
        for i in range(len(p)):
            self.v.append(p[i])
            self.n.append(nn if normals is None else normals[i])
            self.u.append(uv[i])
        self.t += [(at + k[0], at + k[i], at + k[i + 1]) for i in range(1, len(k) - 1)]

    def save(self, g, name):
        t = np.array(self.t)
        g.add(name, np.array(self.v), np.array(self.n), np.array(self.u) / 1024.0, t, 0)
        v = np.array(self.v)
        print(name, v.min(0).round(4), v.max(0).round(4), len(t), 'triangles')


def spread(box, a, b, turn=False):
    """a, b 0..1 -> a place in that piece of the picture"""
    if turn:
        a, b = b, a
    return box[0] + (box[2] - box[0]) * min(max(a, 0), 1), box[1] + (box[3] - box[1]) * min(max(b, 0), 1)


def cleaver():
    s = Shape()
    half = .0036
    low = [(-.0740, -.0700), (-.0790, -.1050), (-.0808, -.1500), (-.0800, -.2000), (-.0745, -.2480)]          # y, z of the edge, heel to front
    into = [(y + .0165, z) for y, z in low]
    front = [(-.050, -.2600), (.010, -.2640), (.0310, -.2560)]
    back = [(.0365, -.2100), (.0365, -.1300), (.0300, -.0760), (.0215, -.0560)]
    heel = [(-.0040, -.0560), (-.0110, -.0690)]
    ring = into + front + back + heel
    c = np.array((.0105, -.2300))                                                                            # the hole it can be hung by
    hole = [(c[0] + .0088 * math.cos(a), c[1] + .0088 * math.sin(a)) for a in np.arange(8) * math.tau / 8 + .3]

    def iron(y, z):
        return spread(IRON, (z + .270) / .215, (.040 - y) / .125)

    def steel(z, k):
        return spread(STEEL, k, (z + .27) / .21)
    ang = lambda q: math.atan2(q[1] - c[1], q[0] - c[0]) % math.tau
    for x in (-1, 1):
        a = sorted(ring, key=ang)
        b = sorted(hole, key=ang)
        i = j = 0
        while i < len(a) or j < len(b):                                                                       # one ring after the other round the hole
            p, q = a[i % len(a)], b[j % len(b)]
            na, nb = ang(a[i % len(a)]) + math.tau * (i // len(a)), ang(b[j % len(b)]) + math.tau * (j // len(b))
            ga = (ang(a[(i + 1) % len(a)]) + math.tau * ((i + 1) // len(a))) if i < len(a) else 1e9
            gb = (ang(b[(j + 1) % len(b)]) + math.tau * ((j + 1) // len(b))) if j < len(b) else 1e9
            if ga <= gb:
                r = a[(i + 1) % len(a)]
                i += 1
            else:
                r = b[(j + 1) % len(b)]
                j += 1
            s.face([(x * half, *w) for w in (p, q, r)], [iron(*w) for w in (p, q, r)], (x, 0, 0))
        for k in range(len(low) - 1):                                                                          # the ground edge
            q = [low[k], low[k + 1], into[k + 1], into[k]]
            s.face([(0, *q[0]), (0, *q[1]), (x * half, *q[2]), (x * half, *q[3])], [steel(q[0][1], .9), steel(q[1][1], .9), steel(q[2][1], .1), steel(q[3][1], .1)], (x, -.2, 0))
    rim = into[-1:] + front + back + heel + into[:1]
    mid = np.array((-.02, -.16))
    for p, q in zip(rim, rim[1:]):
        o = np.array((0, *((np.array(p) + q) / 2 - mid)))
        s.face([(-half, *p), (half, *p), (half, *q), (-half, *q)], [iron(p[0], p[1]), iron(p[0] - .008, p[1]), iron(q[0] - .008, q[1]), iron(q[0], q[1])], o)
    for k, e in ((0, (0, 0, 1)), (-1, (0, 0, -1))):                                                            # heel and front of the ground part
        s.face([(-half, *into[k]), (half, *into[k]), (0, *low[k])], [steel(low[k][1], .2)] * 3, e)
    for w in range(8):                                                                                        # inside the hole
        p, q = hole[w], hole[(w + 1) % 8]
        o = np.array((0, *(c - (np.array(p) + q) / 2)))
        s.face([(-half, *p), (half, *p), (half, *q), (-half, *q)], [spread(IRON, .5, .5)] * 4, o)
    # collar and handle, round, a little thicker at its end so that it doesn't slip
    yc = .0085
    lathe(s, yc, [(-.0600, .0100), (-.0600, .0162), (-.0430, .0166), (-.0430, .0140)], lambda a, z: spread(IRON, a, (z + .06) / .04), wide=.86)
    lathe(s, yc, [(-.0430, .0135), (-.0300, .0140), (.0150, .0146), (.0560, .0136), (.0860, .0158), (.0990, .0150), (.1040, .0100), (.1045, .0)], lambda a, z: spread(DARK, a, (z + .045) / .15), wide=.86)
    return s


def lathe(s, yc, line, paint, wide=1.0, sides=8):
    """a round thing along z: line of (z, radius)"""
    a = np.arange(sides + 1) * math.tau / sides + math.tau / sides / 2
    for (z0, r0), (z1, r1) in zip(line, line[1:]):
        slope = np.array((z1 - z0, r0 - r1))                                                                    # how the skin leans: along r, along z
        slope = slope / max(np.linalg.norm(slope), 1e-9)
        for k in range(sides):
            p, nn, uv = [], [], []
            for ang, z, r in ((a[k], z0, r0), (a[k + 1], z0, r0), (a[k + 1], z1, r1), (a[k], z1, r1)):
                p.append((math.cos(ang) * r * wide, yc + math.sin(ang) * r, z))
                nn.append(np.array((math.cos(ang) * slope[0], math.sin(ang) * slope[0], slope[1])))
                uv.append(paint((k + (ang != a[k])) / sides, z))
            if r1 < 1e-6:
                p, nn, uv = p[:3], nn[:3], uv[:3]
            m = np.mean(nn, axis=0)
            s.face(p, uv, m, nn)


def block(s, lo, hi, paint, tilt=None, skip=()):
    """a box; `tilt`: moves its corners"""
    lo, hi = np.array(lo, float), np.array(hi, float)
    for ax in range(3):
        for sg in (0, 1):
            if (ax, sg) in skip:
                continue
            b, c = [k for k in range(3) if k != ax]
            q = []
            for i, j in ((0, 0), (1, 0), (1, 1), (0, 1)):
                p = lo.copy()
                p[ax] = (lo, hi)[sg][ax]
                p[b] = (lo, hi)[i][b]
                p[c] = (lo, hi)[j][c]
                q.append(p)
            o = np.zeros(3)
            o[ax] = 1 if sg else -1
            uv = [paint(ax, p) for p in q]
            s.face([tilt(p) if tilt else p for p in q], uv, tilt_way(o, tilt))


def tilt_way(o, tilt):
    return o if tilt is None else np.array(tilt(o)) - np.array(tilt(np.zeros(3)))


X, FRONT, BACK, THICK, SLOPE = .150, -.225, .215, .022, math.radians(9)


def rest():
    s = Shape()
    c, n = math.cos(SLOPE), math.sin(SLOPE)

    def lean(p):                                                                                               # the plank goes up away from the cook
        return np.array((p[0], .0235 + p[1] * c + (p[2] - FRONT) * n, FRONT + (p[2] - FRONT) * c - p[1] * n))

    def wood(shift, wide):
        def f(ax, p):
            across = (p[0] - shift) / wide
            along = (p[2] - FRONT) / (BACK - FRONT)
            if ax == 0:
                across = p[1] / wide
            if ax == 2:
                return spread(WOOD, .02, across)
            return spread(WOOD, along, across)
        return f
    edge = [-X, -.068, .062, X]                                                                                 # three planks side by side, not all of one length
    ends = [(FRONT + .004, BACK - .010), (FRONT, BACK), (FRONT + .007, BACK - .003)]
    for k in range(3):
        a, b = edge[k] + (.0012 if k else 0), edge[k + 1] - (.0012 if k < 2 else 0)
        block(s, (a, -THICK, ends[k][0]), (b, (.0, .0012, -.0008)[k], ends[k][1]), wood(a - (0, .01, .003)[k], .115), lean)
    for x in (edge[1], edge[2]):                                                                               # a low lath between two tools
        block(s, (x - .005, 0, FRONT + .10), (x + .005, .010, BACK - .03), wood(x - .02, .11), lean, skip=((1, 0),))
    block(s, (-X + .004, 0, FRONT + .003), (X - .004, .012, FRONT + .017), lambda ax, p: spread(WOOD, (p[0] + X) / (2 * X), (p[2] - FRONT) / .06 + p[1] * 9), lean, skip=((1, 0),))      # and one that keeps them from sliding down

    def foot(ax, p):
        return spread(WOOD, (p[0] + X) / (2 * X), .1 + p[1] * 7)
    top = lean((0, -THICK, BACK - .055))
    block(s, (-X + .012, 0, top[2] - .020), (X - .012, top[1] - .001, top[2] + .020), foot, skip=((1, 0), (1, 1)))
    block(s, (-X + .012, 0, FRONT + .020), (X - .012, .004, FRONT + .055), foot, skip=((1, 0), (1, 1)))
    return s


g = Glb()
g.j['materials'] = [dict(name='Kit')]
cleaver().save(g, 'Cleaver')
rest().save(g, 'Tool_Rest')
g.save(os.path.join(HERE, '../../game/tools/tools.glb'))

"""Shapes of planks, beams, iron and spoked wheels for things painted with game/wood/barrow.png: the same wood as the wheelbarrow (barrow.py made the picture,
and has these shapes of its own). Metres, Y up. Used by trader.py.
   m = Mesh(); slab(m, ...); bar(m, ...); wheel(m, ...); m.put(glb, 'Name')
Nothing made of it may form a cross: an uneven number of spokes, posts only at the ends of boards, straps along them."""
import math

import numpy as np

S = 256
PLANKS = [(0, i * 26, 256, i * 26 + 26) for i in range(6)]
BEAMS = [(0, 156, 256, 176), (0, 176, 256, 196)]
IRON, END, RIM, WORN = (0, 196, 64, 256), (64, 196, 112, 244), (112, 196, 256, 220), (112, 220, 256, 256)
unit = lambda v: np.asarray(v, float) / np.linalg.norm(v)


def on(box, u, v):
    return ((box[0] + 1. + u * (box[2] - box[0] - 2)) / S, (box[1] + .5 + v * (box[3] - box[1] - 1)) / S)


class Mesh:
    """colour: r shade, g 1 = flat face"""
    def __init__(self):
        self.v, self.n, self.u, self.c = [], [], [], []

    def face(self, p, u, s, away, soft=None):
        """a quad, seen from the side `away` points to. soft: a normal for each corner"""
        p = np.asarray(p, float)
        n = np.cross(p[2] - p[0], p[3] - p[1])
        n /= np.linalg.norm(n)
        turn = np.dot(n, away) < 0
        n = -n if turn else n
        s = [s] * 4 if np.ndim(s) == 0 else s
        for t in ((0, 1, 2), (0, 2, 3)):
            q = np.array([p[i] for i in t])
            if np.linalg.norm(np.cross(q[1] - q[0], q[2] - q[0])) < 1e-9:
                continue
            for i in (t[::-1] if turn else t):
                self.v.append(p[i])
                self.n.append(n if soft is None else soft[i])
                self.u.append(u[i])
                self.c.append((s[i], 1. if soft is None else 0., 0., 1.))

    def put(self, glb, name):
        v = np.array(self.v)
        print('%-12s %4d triangles  %s .. %s' % (name, len(v) // 3, v.min(0).round(3), v.max(0).round(3)))
        glb.add(name, v, np.array(self.n), np.array(self.u), np.arange(len(v)).reshape(-1, 3), 0, colours=np.array(self.c))


def slab(m, a, b, c, d, out, thick, box, u=(0., 1.), v=(0., 1.), shade=1., back=.80):
    """a plank: a-b its lower edge, d-c its upper one, on the side it looks to (`out`); `thick` behind that"""
    a, b, c, d = (np.asarray(q, float) for q in (a, b, c, d))
    out = unit(out)
    A, B, C, D = (q - out * thick for q in (a, b, c, d))
    U = lambda x, y: on(box, u[0] + (u[1] - u[0]) * x, v[0] + (v[1] - v[0]) * y)
    broad = [U(0, 1), U(1, 1), U(1, 0), U(0, 0)]
    m.face([a, b, c, d], broad, shade, out)
    m.face([A, B, C, D], broad, shade * back, -out)
    up = (c + d - a - b) / 2
    long_ = (b + c - a - d) / 2
    m.face([d, c, C, D], [U(0, .16), U(1, .16), U(1, .32), U(0, .32)], shade * 1.12, up)
    m.face([a, b, B, A], [U(0, .16), U(1, .16), U(1, .32), U(0, .32)], shade * .55, -up)
    e = [on(END, .1, .3), on(END, .9, .3), on(END, .9, .5), on(END, .1, .5)]
    m.face([a, d, D, A], e, shade * .85, -long_)
    m.face([b, c, C, B], e, shade * .85, long_)


def bar(m, pts, half, box, v=(0., 1.), shade=1., up=(0, 1, 0), corner=.22, end=END, u=(0., 1.)):
    """a beam through these points with its edges taken off. half: (half wide, half high, how round 0..1) for each point. Where it is round it is worn by hands"""
    pts = np.asarray(pts, float)
    d = np.gradient(pts, axis=0)
    d /= np.linalg.norm(d, axis=1, keepdims=True)
    far = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))])
    far /= far[-1]
    rows, norm = [], []
    for q, w, (hx, hy, rnd) in zip(pts, d, half):
        x = unit(np.cross(up, w))
        y = np.cross(w, x)
        k = corner * min(hx, hy)
        sq = [(hx - k, hy), (hx, hy - k), (hx, -hy + k), (hx - k, -hy), (-hx + k, -hy), (-hx, -hy + k), (-hx, hy - k), (-hx + k, hy)]
        ci = [(hx * math.sin(t), hy * math.cos(t)) for t in (np.arange(8) + .5) * math.pi / 4]
        o = [np.array(s_) * (1 - rnd) + np.array(c_) * rnd for s_, c_ in zip(sq, ci)]
        rows.append([q + x * a_ + y * b_ for a_, b_ in o])
        norm.append([(x * a_ / hx + y * b_ / hy) for a_, b_ in o])
    lit = [1.0, .92, .80, .62, .55, .62, .80, .92]                                  # top, sides, underneath
    for i in range(len(pts) - 1):
        rnd = half[i][2] > .5 and half[i + 1][2] > .5
        bx = WORN if rnd and end is not None else box
        for k in range(8):
            j = (k + 1) % 8
            v0, v1 = v[0] + (v[1] - v[0]) * (.04 + .92 * ((k % 4) / 4)), v[0] + (v[1] - v[0]) * (.04 + .92 * ((k % 4 + 1) / 4))
            q = [rows[i][k], rows[i + 1][k], rows[i + 1][j], rows[i][j]]
            u0, u1 = u[0] + (u[1] - u[0]) * far[i], u[0] + (u[1] - u[0]) * far[i + 1]
            nn = [norm[i][k], norm[i + 1][k], norm[i + 1][j], norm[i][j]]
            m.face(q, [on(bx, u0, v0), on(bx, u1, v0), on(bx, u1, v1), on(bx, u0, v1)], shade * (lit[k] + lit[j]) / 2, sum(nn), nn if rnd else None)
    if end is not None:
        for i, w in ((0, -d[0]), (-1, d[-1])):
            o = rows[i]
            uv = [on(end, .5 + .45 * math.sin(t), .5 - .45 * math.cos(t)) for t in (np.arange(8) + .5) * math.pi / 4]
            for f in ((0, 1, 2, 3), (0, 3, 4, 7), (4, 5, 6, 7)):
                m.face([o[k] for k in f], [uv[k] for k in f], shade * .9, w)


def wheel(m, R, rim, half, spokes, sides, nave):
    """its middle is zero, it turns round X. R: with its iron tyre, `rim`: so deep is the wood, `half` of its width; nave: (half as long, how thick) of the hub"""
    t_ = np.arange(sides + 1) / sides * 2 * math.pi
    ring = lambda q, x: [np.array([x, q * math.cos(t), q * math.sin(t)]) for t in t_]

    def hoop(r0, x0, r1, x1, away, box, v, shade, turns=3):
        A, B = ring(r0, x0), ring(r1, x1)
        for k in range(sides):
            u0 = (k / sides * turns) % 1.
            u1 = min(1., u0 + turns / sides)
            m_ = (A[k] + A[k + 1]) / 2
            d = np.array([away[0], 0, 0]) + away[1] * np.array([0, m_[1], m_[2]]) / max(np.linalg.norm(m_[1:]), 1e-6)
            m.face([A[k], A[k + 1], B[k + 1], B[k]], [on(box, u0, v[0]), on(box, u1, v[0]), on(box, u1, v[1]), on(box, u0, v[1])], shade, d)
    r0, w1 = R - rim, half + .003
    for e in (1, -1):
        hoop(r0, e * half * .90, R - .014, e * half, (e, 0), RIM, (0, 1), 1.0)
        hoop(R - .014, e * half, R - .012, e * w1, (e, -1), IRON, (.1, .15), 1.1)
        hoop(R - .012, e * w1, R, e * w1, (e, 0), IRON, (.2, .4), 1.25)
    hoop(r0, -half * .90, r0, half * .90, (0, -1), RIM, (.1, .9), .62)
    hoop(R, -w1, R, w1, (0, 1), IRON, (.1, .9), .95)
    long_, thick = nave
    for i in range(spokes):
        a = 2 * math.pi * (i + .5) / spokes
        d, s_ = np.array([0, math.cos(a), math.sin(a)]), np.array([0, -math.sin(a), math.cos(a)])
        cut = [(thick * .8, .024, .020), (thick + (r0 - thick) * .45, .0165, .0135), (r0 + .004, .020, .0165)]      # thinner in the middle, as a drawknife leaves it
        ro = [[d * p + s_ * w * k + np.array([x * t, 0, 0]) for k, x in ((-1, 1), (1, 1), (1, -1), (-1, -1))] for p, w, t in cut]
        for h in range(2):
            for k in range(4):
                j = (k + 1) % 4
                n_ = [np.array([1., 0, 0]), s_, np.array([-1., 0, 0]), -s_][k]
                b, u = BEAMS[i % 2], .08 + .09 * (i % 9) + .1 * h
                m.face([ro[h][k], ro[h + 1][k], ro[h + 1][j], ro[h][j]], [on(b, u, .1), on(b, u + .1, .1), on(b, u + .1, .9), on(b, u, .9)], 1.0 if k % 2 == 0 else .74, n_)
    K = 10
    hub = [(-long_, .0, .8), (-long_, thick * .58, .8), (-long_ * .72, thick * .78, .95), (-long_ * .30, thick, 1.), (long_ * .30, thick, 1.), (long_ * .72, thick * .78, .95), (long_, thick * .58, .8), (long_, .0, .8)]
    for (x0, q0, s0), (x1, q1, s1) in zip(hub, hub[1:]):
        flat = q0 == 0 or q1 == 0
        for k in range(K):
            a, b = 2 * math.pi * k / K, 2 * math.pi * (k + 1) / K
            c = [(x0, q0 * math.cos(a), q0 * math.sin(a)), (x1, q1 * math.cos(a), q1 * math.sin(a)), (x1, q1 * math.cos(b), q1 * math.sin(b)), (x0, q0 * math.cos(b), q0 * math.sin(b))]
            m_ = (a + b) / 2
            bx = IRON if abs(x0) > long_ * .8 or abs(x1) > long_ * .8 else BEAMS[0]
            n_ = np.array([np.sign(x0 + x1), 0, 0]) if flat else np.array([.3 * np.sign(round(x0 + x1, 6)), math.cos(m_), math.sin(m_)])
            m.face(c, [on(bx, .1 + .08 * k, .1), on(bx, .1 + .08 * k, .7), on(bx, .18 + .08 * k, .7), on(bx, .18 + .08 * k, .1)], (s0 + s1) / 2, n_)

"""Shapes for the place, with a colour in every corner.
Metres, Y up. The corner colour says (shade, second tile, third tile, seen by the fire), see game/look/scan.gdshader."""
import os
import sys

import numpy as np
from scipy.spatial import ConvexHull

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import thin
from sdfkit import Glb, Noise, step  # noqa: F401  (used by the other files here)

UP = np.array([0., 1., 0.])
dug_in = [0]                                                  # how many faces nobody will ever see


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


class Shape:
    def __init__(self):
        self.v, self.u, self.c = [], [], []

    def tris(self, p, uv, c):
        """p: (n, 3, 3), uv: (n, 3, 2), c: (n, 3, 4)"""
        self.v.append(np.asarray(p, float).reshape(-1, 3)), self.u.append(np.asarray(uv, float).reshape(-1, 2)), self.c.append(np.asarray(c, float).reshape(-1, 4))

    def mesh(self, v, t, uv, c):
        t = np.asarray(t)
        self.tris(np.asarray(v)[t], np.asarray(uv)[t], np.asarray(c)[t])

    def take(self, other, m=None):
        for v, u, c in zip(other.v, other.u, other.c):
            self.v.append(v if m is None else v @ m[:3, :3].T + m[:3, 3]), self.u.append(u), self.c.append(c)

    def count(self):
        return sum(len(x) for x in self.v) // 3

    def dug_in(self, high):
        """without the faces that lie in the earth, where nobody ever sees them. high(xz): the ground"""
        if not self.v:
            return self
        v, u, c = (np.concatenate(x) for x in (self.v, self.u, self.c))
        t = v.reshape(-1, 3, 3)
        spots = np.concatenate([t, (t + np.roll(t, 1, 1)) / 2, t.mean(1, keepdims=True)], 1)       # corners, edges and the middle
        y = high(spots.reshape(-1, 3)[:, [0, 2]]).reshape(spots.shape[:2])
        see = np.repeat(~(spots[:, :, 1] < y - .02).all(1), 3)
        s = Shape()
        s.v, s.u, s.c = [v[see]], [u[see]], [c[see]]
        dug_in[0] += int((~see).sum() // 3)
        return s

    def only(self, keep):
        """just these triangles: keep(corners (n, 3, 3)) -> n times yes or no"""
        s = Shape()
        if self.v:
            v, u, c = (np.concatenate(x) for x in (self.v, self.u, self.c))
            k = np.repeat(keep(v.reshape(-1, 3, 3)), 3)
            if k.any():
                s.v, s.u, s.c = [v[k]], [u[k]], [c[k]]
        return s

    def cut(self, far):
        """cuts off what lies on the far side of a straight edge. far(corners (n, 3)) -> metres past it, -90 and less: does not count, such a triangle stays whole.
        Also gives the points on the edge, so that whoever goes on from there can begin with the same ones"""
        s, edge = Shape(), []
        if not self.v:
            return s, edge
        x = np.concatenate([np.concatenate(k) for k in (self.v, self.u, self.c)], 1).reshape(-1, 3, sum(k[0].shape[1] for k in (self.v, self.u, self.c)))
        d = far(x[:, :, :3].reshape(-1, 3)).reshape(-1, 3)
        whole = (d <= 0).all(1) | ((d < -90).any(1) & (d <= 0).any(1))
        out = [x[whole]]
        for t, e in zip(x[~whole & (d < 0).any(1)], d[~whole & (d < 0).any(1)]):
            ring = []
            for i in range(3):
                a, b, da, db = t[i], t[(i + 1) % 3], e[i], e[(i + 1) % 3]
                if da <= 0:
                    ring.append(a)
                if (da < 0) != (db < 0) and da != 0 and db != 0:
                    if tuple(a[:3]) > tuple(b[:3]):                # the neighbour must get exactly the same point
                        a, b, da, db = b, a, db, da
                    ring.append(a + (b - a) * (da / (da - db)))
                    edge.append(ring[-1][:3])
            out.append(np.stack([[ring[0], ring[i], ring[i + 1]] for i in range(1, len(ring) - 1)]))
        x = np.concatenate(out).reshape(-1, x.shape[2])
        if len(x):
            n = np.cumsum([self.v[0].shape[1], self.u[0].shape[1]])
            s.v, s.u, s.c = [x[:, :n[0]]], [x[:, n[0]:n[1]]], [x[:, n[1]:]]
        return s, edge

    def put(self, glb, name, mat, wears=None, **far):
        """wears: what the whole shape is made of, see join.wears. far: see store"""
        store(glb, name, mat, *(np.concatenate(x) for x in (self.v, self.u, self.c)), None if wears is None else np.tile(np.asarray(wears, float), (3 * self.count(), 1)), **far)


def store(glb, name, mat, v, u, c, w=None, far=(), edge=None, itself=None, few=None, weak=None):
    """corners that are the same are stored once; the game makes every face flat by itself.
    far: the same once more for each of these numbers, with corners that may be so many metres off, called NAME_L1, NAME_L2 ... see world/fineness.gd
    edge(v): corners that must not move, because another piece goes on there. itself: (how much may the shape itself be off, from which height on).
    few: the triangles of which only every second pair is drawn in the last of `far` (fallen leaves that lie on top of each other)"""
    n = np.cross(v[1::3] - v[0::3], v[2::3] - v[0::3])
    keep = np.repeat(np.linalg.norm(n, axis=1) > 1e-8, 3)
    v, u, c, n = v[keep], u[keep], c[keep], np.repeat(n, 3, 0)[keep]
    key = np.concatenate([np.round(v * 2000), np.round(u * 1000), np.round(np.clip(c, 0, 1) * 60)] + ([] if w is None else [w[keep]]), 1).astype(np.int64)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    back = back.reshape(-1)
    smooth = np.zeros((len(first), 3))
    np.add.at(smooth, back, n)
    v, n, u, c, t, w = v[first], unit(smooth), u[first], c[first], back.reshape(-1, 3), None if w is None else w[keep][first]
    many = [len(t)]
    if itself is not None:
        low = np.zeros(len(v), bool)
        low[t[(v[t][:, :, 1] < itself[1]).any(1)]] = True
        t = thin.thinner(v, u, c, t, itself[0], low)
        many.append(len(t))
    t0, *all_ = thin.used(t, v, n, u, c, w)
    glb.add(name, all_[0], all_[1], all_[2], t0, mat, colours=all_[3], uv2=all_[4])
    hold = None if edge is None else edge(v)
    if weak is not None:                                            # NAME_Weak: what a weak phone draws from close by instead. How much of its own size a thing may be off, see thin.fairly
        less = thin.fairly(v, u, c, t[thin.lengths(v, t) >= .15], .05, weak)      # nails, pegs and crumbs are not there at all
        if len(less) < .86 * len(t):
            many.append('weak %d' % len(less))
            less, *all_ = thin.used(less, v, n, u, c, w)
            glb.add(name + '_Weak', all_[0], all_[1], all_[2], less, mat, colours=all_[3], uv2=all_[4])
    for k, off in enumerate(far):
        less = t
        if few is not None and k == len(far) - 1:
            flat = few(w[t[:, 0]])
            less = t[~flat | ((np.cumsum(flat) - 1) // 2 % 2 == 0)]
        less = thin.thinner(v, u, c, less, off, hold)
        many.append(len(less))
        if len(less):
            less, *all_ = thin.used(less, v, n, u, c, w)
            glb.add('%s_L%d' % (name, k + 1), all_[0], all_[1], all_[2], less, mat, colours=all_[3], uv2=all_[4])
    print('%-14s %6d corners, triangles %s' % (name, len(v), ' '.join(map(str, many))))


def curve(points, gap):
    """a soft line through all points (Catmull-Rom), with a point every `gap` metres"""
    p = np.asarray(points, float)
    q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
    out = []
    for i in range(1, len(q) - 2):
        a, b, c, d = q[i - 1:i + 3]
        t = np.linspace(0, 1, 24, endpoint=False)[:, None]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
    out = np.concatenate(out + [p[-1:]])
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    want = np.linspace(0, s[-1], max(2, int(round(s[-1] / gap)) + 1))
    return np.stack([np.interp(want, s, out[:, k]) for k in range(p.shape[1])], 1)


def tube(s, path, rad, sides=7, tile=2., colour=None, rough=0., seed=0, turn=0., around=None, ends=None, close=False, start=None):
    """a bent round thing. rad: one number per point, or a table (points, sides). colour(p, t, k) -> (n, 4) with t along and k round it.
    ends: a Shape for the two cut faces, close: pull the last ring to a point"""
    path = np.asarray(path, float)
    n = len(path)
    g = np.random.default_rng(seed)
    rad = np.broadcast_to(np.asarray(rad, float).reshape(n, -1), (n, sides)) * (1 + rough * (g.random((n, sides)) * 2 - 1))
    along = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
    d = np.gradient(path, axis=0) if n > 2 else np.repeat(path[1:] - path[:1], 2, 0)
    d = unit(d)
    a = np.cross(d[0], [1, 0, 0] if abs(d[0][0]) < .8 else [0, 0, 1]) if start is None else np.asarray(start, float)
    ring = np.empty((n, sides + 1, 3))
    an = 2 * np.pi * np.arange(sides + 1) / sides + turn
    for i in range(n):
        a = unit(a - (a @ d[i]) * d[i])
        b = np.cross(d[i], a)
        r = np.append(rad[i], rad[i][0])
        ring[i] = path[i] + (a * np.cos(an)[:, None] + b * np.sin(an)[:, None]) * r[:, None]
    if around is None:
        around = max(1, round(2 * np.pi * rad.mean() / tile * 2)) / 2 if tile else 1
    uv = np.stack(np.broadcast_arrays(np.arange(sides + 1) / sides * around, -along[:, None] / tile), -1)
    tt = np.repeat(along / along[-1], sides + 1)
    c = np.tile([1., 0, 0, 1], (n * (sides + 1), 1)) if colour is None else np.asarray(colour(ring.reshape(-1, 3), tt, np.tile(an, n)), float)
    i, k = np.meshgrid(np.arange(n - 1), np.arange(sides), indexing='ij')
    q = (i * (sides + 1) + k).ravel()
    w = sides + 1
    t = np.concatenate([np.stack([q, q + 1, q + w + 1], 1), np.stack([q, q + w + 1, q + w], 1)])
    s.mesh(ring.reshape(-1, 3), t, uv.reshape(-1, 2), c)
    c = c.reshape(n, w, 4)
    if close:
        tip = path[-1] + d[-1] * rad[-1].mean() * .8
        for k in range(sides):
            s.tris([[ring[-1][k], ring[-1][k + 1], tip]], [[uv[-1][k], uv[-1][k + 1], uv[-1][k] + [0, -.03]]], [[c[-1][k], c[-1][k + 1], c[-1][k]]])
    if ends is not None:
        for i, flip in ((0, True), (n - 1, False)):
            m = ring[i][:sides].mean(0)
            for k in range(sides):
                tri, w3 = [m, ring[i][k], ring[i][k + 1]], [(.5, .5)] + [(.5 + .47 * np.cos(x), .5 + .47 * np.sin(x)) for x in an[k:k + 2]]
                c3 = np.array([c[i][:sides].max(0), c[i][k], c[i][k + 1]])
                c3[0, 1:3] = 0
                if flip:
                    tri, w3, c3 = tri[::-1], w3[::-1], c3[::-1]
                ends.tris([tri], [w3], [c3])
    return ring


def stone(s, at, size, seed, tile=1., colour=None, sink=.25, points=15, turn=None):
    """a boulder: the skin round a handful of points. colour(p, n) -> (3, 4)"""
    g = np.random.default_rng(seed)
    q = unit(g.normal(size=(points, 3))) * (.8 + .2 * g.random((points, 1)))
    q[:, 1] = np.maximum(q[:, 1], -.55)
    a = g.random() * 6.28 if turn is None else turn
    R = np.array([[np.cos(a), 0, np.sin(a)], [0, 1, 0], [-np.sin(a), 0, np.cos(a)]])
    q = q * np.asarray(size) / 2 @ R.T
    q[:, 1] -= q[:, 1].min() + sink * size[1]
    q += at
    h = ConvexHull(q)
    m = q.mean(0)
    off = g.random(2)
    for f in h.simplices:
        p = q[f]
        n = np.cross(p[1] - p[0], p[2] - p[0])
        if n @ (p.mean(0) - m) < 0:
            p, n = p[::-1], -n
        n = unit(n)
        ax = np.abs(n).argmax()
        uv = [(x[[2, 0, 0][ax]] / tile + off[0], -x[[1, 2, 1][ax]] / tile + off[1]) for x in p]
        s.tris([p], [uv], [colour(p, n) if colour else np.tile([1., 0, 0, 1], (3, 1))])


def mat4(x, y, z, turn=0., size=1., tip=0.):
    c, s = np.cos(turn), np.sin(turn)
    ry = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    rz = np.array([[np.cos(tip), -np.sin(tip), 0], [np.sin(tip), np.cos(tip), 0], [0, 0, 1]])
    m = np.eye(4)
    m[:3, :3], m[:3, 3] = ry @ rz * size, (x, y, z)
    return m

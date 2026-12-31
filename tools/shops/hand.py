"""A small kit for things made by hand: hewn boards, turned pots, woven baskets, sacks, ropes, laid stones. Metres, y up, the way Godot has it.
Every corner knows its place on a photo tile (one tile is 2 m, see tiles.py), up to three tiles that bite into each other, and nothing about light:
that is worked out afterwards for the whole room (light.py). Nothing here is quite straight, and nothing is the same twice."""
import math
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE]
from tiles import METRES, NAMES

UP = np.array([0., 1., 0.])
TAU = 2 * math.pi


def v3(*a):
    return np.array(a, float)


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def step(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Noise:
    def __init__(self, seed=1, n=32):
        self.g, self.n = np.random.default_rng(seed).random((n, n, n)) * 2 - 1, n

    def __call__(self, p, size=1.):
        p = np.asarray(p, float) / size
        i = np.floor(p).astype(int)
        f = p - i
        f = f * f * (3 - 2 * f)
        n, g, o = self.n, self.g, 0.
        for a in (0, 1):
            for b in (0, 1):
                for c in (0, 1):
                    w = (f[..., 0] if a else 1 - f[..., 0]) * (f[..., 1] if b else 1 - f[..., 1]) * (f[..., 2] if c else 1 - f[..., 2])
                    o = o + w * g[(i[..., 0] + a) % n, (i[..., 1] + b) % n, (i[..., 2] + c) % n]
        return o


SOFT = Noise(5)


def tint(second=None, third=None):
    return second, third


class Bag:
    """triangles: p (n,3,3), u (n,3,2) in metres, t (n,3) which tiles, b (n,3,2) how much of the second and third, s (n) who is smooth with whom"""
    count = [0]

    def __init__(self, seed=1):
        self.p, self.u, self.t, self.b, self.s = [], [], [], [], []
        self.r = np.random.default_rng(seed)
        self.solid = []                                       # what stops feet and things: ('box', middle, half, turn) or ('drum', middle, radius, half height)
        self.marks = {}                                       # name -> (place, turn in degrees)
        self.loose = None                                     # another bag, see fluff()

    def fluff(self):
        """where loose stalks go: a piece of its own that the ink draws no lines round, see game/shops/loose.gd"""
        if self.loose is None:
            self.loose = Bag(77)
        return self.loose

    def group(self):
        Bag.count[0] += 1
        return Bag.count[0]

    def tris(self, p, u, tile, smooth=0, blend=None):
        p = np.asarray(p, float).reshape(-1, 3, 3)
        if not len(p):
            return
        n = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1)
        ok = n > 1e-9
        k = len(p)
        a = (tile, tile, tile) if isinstance(tile, str) else tuple(tile) + (tile[-1],) * (3 - len(tile))
        self.p.append(p[ok]), self.u.append(np.asarray(u, float).reshape(-1, 3, 2)[ok])
        self.t.append(np.tile([NAMES.index(q) for q in a], (k, 1))[ok])
        self.b.append((np.zeros((k, 3, 2)) if blend is None else np.asarray(blend, float).reshape(-1, 3, 2))[ok])
        self.s.append(np.full(k, smooth)[ok])

    def quads(self, q, u, tile, smooth=0, flip=False):
        """q (n,4,3), u (n,4,2), seen from outside against the clock"""
        q, u = np.asarray(q, float), np.asarray(u, float)
        i = [0, 2, 1, 0, 3, 2] if flip else [0, 1, 2, 0, 2, 3]
        self.tris(q[:, i].reshape(-1, 3, 3), u[:, i].reshape(-1, 3, 2), tile, smooth)

    def grid(self, P, U, tile, smooth=0, flip=False, hole=None):
        """P (rows, columns, 3): columns run to the right, rows up, seen from outside. hole(middle of a cell) -> True: left out"""
        P, U = np.asarray(P, float), np.asarray(U, float)
        q = np.stack([P[:-1, :-1], P[:-1, 1:], P[1:, 1:], P[1:, :-1]], 2).reshape(-1, 4, 3)
        u = np.stack([U[:-1, :-1], U[:-1, 1:], U[1:, 1:], U[1:, :-1]], 2).reshape(-1, 4, 2)
        if hole is not None:
            keep = ~np.array([hole(m) for m in q.mean(1)])
            q, u = q[keep], u[keep]
        self.quads(q, u, tile, smooth, flip)

    # ------------------------------------------------------------ wood
    def plank(self, a, b, w, t, up=UP, tile='wood', seg=1, bev=0., bow=0., wob=.12, taper=1., ends=None, nick=.0):
        """a hewn board or beam from a to b, w wide and t thick (towards `up`). wob: how uneven its width and thickness are, bow: how far it sags"""
        a, b = np.asarray(a, float), np.asarray(b, float)
        L = np.linalg.norm(b - a)
        d = (b - a) / L
        n = unit(np.asarray(up, float) - d * (np.asarray(up, float) @ d))
        s = np.cross(d, n)
        r = self.r
        c = min(bev, w * .4, t * .4)
        prof = np.array([(-w / 2, -t / 2), (w / 2, -t / 2), (w / 2, t / 2), (-w / 2, t / 2)]) if c <= 0 else np.array(
            [(-w / 2 + c, -t / 2), (w / 2 - c, -t / 2), (w / 2, -t / 2 + c), (w / 2, t / 2 - c), (w / 2 - c, t / 2), (-w / 2 + c, t / 2), (-w / 2, t / 2 - c), (-w / 2, -t / 2 + c)])
        m = len(prof)
        rows = []
        off = r.random(2) * 2
        skew = (r.random(2) - .5) * nick
        for k in range(seg + 1):
            f = k / seg
            z = 1 + (r.random((m, 2)) - .5) * wob * np.array([1., min(1., w / t * .5)])
            sc = 1 + (taper - 1) * f
            pt = a + d * L * f + n * bow * math.sin(math.pi * f)
            q = pt + (prof * z * sc) @ np.stack([s, n])
            if k in (0, seg):
                q = q + d * (prof[:, :1] * skew[0] + prof[:, 1:] * skew[1])
            rows.append(q)
        rows = np.array(rows)
        per = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(prof, -1, 0) - prof, axis=1))])
        P = np.concatenate([rows, rows[:, :1]], 1)
        U = np.stack(np.meshgrid(per + off[0], np.linspace(0, L, seg + 1) + off[1]), -1)
        self.grid(P, U, tile, flip=True)
        e = ends or ('end' if isinstance(tile, str) and tile in ('wood', 'warm', 'grey', 'dark') else tile)
        for q, turn in ((rows[0], True), (rows[-1], False)):
            uv = prof + off
            i = np.array([(0, k, k + 1) for k in range(1, m - 1)])
            i = i if turn else i[:, ::-1]
            self.tris(q[i], uv[i], e)

    def box(self, mid, half, tile='wood', turn=0., bev=0., wob=.06, ends=None, seg=1, along=0):
        """a block, its grain along x (0), y (1) or z (2)"""
        c, s = math.cos(turn), math.sin(turn)
        X, Z = v3(c, 0, -s), v3(s, 0, c)
        ax = [X, UP, Z]
        o = [(1, 2), (2, 0), (1, 0)][along]
        mid = np.asarray(mid, float)
        self.plank(mid - ax[along] * half[along], mid + ax[along] * half[along], 2 * half[o[1]], 2 * half[o[0]], ax[o[0]], tile, seg, bev, 0, wob, ends=ends)

    # ------------------------------------------------------------ turned and round
    def lathe(self, prof, n, at=(0, 0, 0), tile='clay', wob=.02, turn=None, squash=(1., 1.), lean=(0., 0.), smooth=True, inside=False, axis=None, up_grain=True, arc=TAU, shape=None):
        """prof: (radius, height) from below to above on the outside; go on inside and down again for a pot. shape(angle, height) -> how much wider"""
        r = self.r
        prof = np.asarray(prof, float)
        turn = r.random() * TAU if turn is None else turn
        an = np.linspace(0, arc, n + 1) + turn
        f = 1 + (r.random(n + 1) - .5) * 2 * wob
        if arc == TAU:
            f[-1] = f[0]
        A, R = np.meshgrid(an, prof[:, 0])
        H = np.repeat(prof[:, 1:], n + 1, 1)
        W = R * f[None]
        if shape is not None:
            W = W * shape(A, H)
        P = np.stack([np.cos(A) * W * squash[0] + H * lean[0], H, -np.sin(A) * W * squash[1] + H * lean[1]], -1)
        if axis is not None:
            y = unit(axis)
            x = unit(np.cross(y, [0, 0, 1] if abs(y[2]) < .8 else [1, 0, 0]))
            P = P @ np.stack([x, y, np.cross(x, y)])
        P = P + np.asarray(at, float)
        up = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(prof, axis=0), axis=1))])
        off = r.random(2) * 2
        mean = max(prof[:, 0].max(), 1e-3)
        around = max(.25, round(mean * arc / METRES * 4) / 4) * METRES
        U = np.stack([np.repeat(((an - turn) / arc * around)[None], len(prof), 0), np.repeat(-up[:, None], n + 1, 1)], -1) + off
        flat = np.abs(np.diff(prof[:, 1])) < np.abs(np.diff(prof[:, 0])) * .3
        g = self.group() if smooth else 0
        for k in range(len(prof) - 1):
            if flat[k]:                                       # a rim or a bottom: the picture lies on it instead of running round
                q = np.stack([np.cos(A[k:k + 2]) * R[k:k + 2], np.sin(A[k:k + 2]) * R[k:k + 2]], -1) + off
                self.grid(P[k:k + 2], q, tile, g, flip=inside)
            else:
                self.grid(P[k:k + 2], U[k:k + 2], tile, g, flip=inside)
        return P

    def tube(self, path, rad, n=5, tile='rope', smooth=True, caps=True, wob=.0, flat=1., grain=True, up=None, knob=None):
        path = np.asarray(path, float)
        m = len(path)
        rad = np.broadcast_to(np.asarray(rad, float), (m,))
        d = unit(np.gradient(path, axis=0)) if m > 2 else np.repeat(unit(path[1:] - path[:1]), 2, 0)
        a = np.cross(d[0], [1, 0, 0] if abs(d[0][0]) < .8 else [0, 0, 1]) if up is None else np.asarray(up, float)
        an = np.linspace(0, TAU, n + 1)
        P = []
        for i in range(m):
            a = unit(a - (a @ d[i]) * d[i])
            b = np.cross(d[i], a)
            z = 1 + (self.r.random(n + 1) - .5) * 2 * wob
            z[-1] = z[0]
            P.append(path[i] + (np.cos(an)[:, None] * a * flat + np.sin(an)[:, None] * b) * (rad[i] * z)[:, None])
        P = np.array(P)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))])
        off = self.r.random(2) * 2
        U = np.stack(np.meshgrid(an / TAU * max(.12, rad.max() * TAU), L), -1) + off
        self.grid(P, U, tile, self.group() if smooth else 0, flip=False)
        if caps:
            for k, turn in ((0, True), (m - 1, False)):
                i = np.array([(0, j, j + 1) for j in range(1, n - 1)])
                q = P[k][:n]
                self.tris(q[i[:, ::-1] if turn else i], (np.stack([np.cos(an[:n]), np.sin(an[:n])], -1) * rad[k] + off)[i[:, ::-1] if turn else i], ('end' if tile in ('wood', 'warm', 'grey', 'dark', 'bark') else tile))
        return P

    def bend(self, points, n=8):
        """a soft line through these places"""
        p = np.asarray(points, float)
        q = np.concatenate([[2 * p[0] - p[1]], p, [2 * p[-1] - p[-2]]])
        out = []
        for i in range(1, len(q) - 2):
            a, b, c, d = q[i - 1:i + 3]
            t = np.linspace(0, 1, n, endpoint=False)[:, None]
            out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3))
        return np.concatenate(out + [p[-1:]])

    def rope(self, a, b, sag=0., r=.012, seg=6, tile='rope', n=4):
        a, b = np.asarray(a, float), np.asarray(b, float)
        t = np.linspace(0, 1, (seg if sag else min(seg, 2)) + 1)[:, None]
        self.tube(a + (b - a) * t - UP * sag * 4 * t * (1 - t), r, n, tile)

    # ------------------------------------------------------------ flat shapes with an outline
    def slab(self, pts, low, high, top='slab', side=None, bev=.0, dip=0., tilt=(0., 0.), turn_uv=0., bottom=False, smooth=0, skirt=False):
        """a stone or board seen from above: pts (n,2) x and z. bev: how round its edge is, dip: worn hollow in the middle"""
        q = np.asarray(pts, float)
        if np.sum(q[:, 0] * np.roll(q[:, 1], -1) - np.roll(q[:, 0], -1) * q[:, 1]) > 0:
            q = q[::-1]                                        # against the clock when seen from above, z grows towards you
        m = q.mean(0)
        n = len(q)
        side = side or top
        Y = lambda p, y: y + (p[:, 0] - m[0]) * tilt[0] + (p[:, 1] - m[1]) * tilt[1]
        three = lambda p, y: np.stack([p[:, 0], np.broadcast_to(Y(p, y), (len(p),)), p[:, 1]], 1)
        off = self.r.random(2) * 2
        c, s = math.cos(turn_uv), math.sin(turn_uv)
        uv = lambda p: (p - m) @ np.array([[c, -s], [s, c]]) + off
        k = np.arange(n)
        j = (k + 1) % n
        inner = q + unit(m - q) * bev * 1.3 if bev else q
        rim, edge, foot = three(inner, high), three(q, high - bev), three(q, low)
        mid = three(m[None], high - dip)[0]
        self.tris(np.stack([np.repeat(mid[None], n, 0), rim[k], rim[j]], 1), np.stack([np.repeat(uv(m[None]), n, 0), uv(inner)[k], uv(inner)[j]], 1), top, smooth)
        if skirt:                                              # a stone in the ground: its edge just goes down, all in one
            self.quads(np.stack([foot[k], foot[j], rim[j], rim[k]], 1), np.stack([uv(q)[k], uv(q)[j], uv(inner)[j], uv(inner)[k]], 1), top)
            return
        if bev:
            self.quads(np.stack([edge[k], edge[j], rim[j], rim[k]], 1), np.stack([uv(q)[k], uv(q)[j], uv(inner)[j], uv(inner)[k]], 1), top)
        per = np.concatenate([[0], np.cumsum(np.linalg.norm(q[j] - q[k], axis=1))])
        h = high - bev - low
        self.quads(np.stack([foot[k], foot[j], edge[j], edge[k]], 1), np.stack([np.stack([per[k], 0 * k], 1), np.stack([per[k + 1], 0 * k], 1), np.stack([per[k + 1], 0 * k - h], 1), np.stack([per[k], 0 * k - h], 1)], 1) + off, side)
        if bottom:
            self.tris(np.stack([foot[j[1:-1]], foot[k[1:-1]], np.repeat(foot[:1], n - 2, 0)], 1), np.stack([uv(q)[j[1:-1]], uv(q)[k[1:-1]], np.repeat(uv(q)[:1], n - 2, 0)], 1), side)

    def heap(self, at, rx, rz, high, tile, seed=0, n=12, rings=4, rough=.02, pit=None, flat=.0):
        """something loose in a sack or a trough: grain, flour. pit: (x, z, how wide, how deep) where the scoop has been"""
        no = Noise(100 + seed, 16)
        A, R = np.meshgrid(np.linspace(0, TAU, n + 1), np.linspace(0, 1, rings + 1)[::-1])
        X, Z = np.cos(A) * R * rx, -np.sin(A) * R * rz
        Y = high * np.clip(1 - np.maximum(R - flat, 0) ** 1.6 / (1 - flat) ** 1.6, 0, 1)
        Y = Y + rough * no(np.stack([X, Z * 0, Z], -1), .09) * (R < .99)
        if pit:
            Y = Y - pit[3] * np.exp(-((X - pit[0]) ** 2 + (Z - pit[1]) ** 2) / pit[2] ** 2)
        P = np.stack([X, Y, Z], -1) + np.asarray(at, float)
        self.grid(P, np.stack([X, Z], -1) + self.r.random(2), tile, self.group())

    # ------------------------------------------------------------ containers
    def sack(self, at, r, h, inside='flour', heap=.10, seed=0, tile='sack', turn=0., pit=None, fold=.055, n=14, slump=(0., 0.)):
        """an open sack with its rim rolled down"""
        no = Noise(200 + seed, 16)
        belly = np.array([(.72, 0), (.98, .05), (1.06, .22), (1.02, .50), (.93, .74), (.86, .88)]) * [r, h]
        f = fold
        rim = [(.86 * r + f * .55, h * .88 - f * .5), (.86 * r + f * .75, h * .88 + f * .25), (.86 * r + f * .25, h * .88 + f), (.86 * r - f * .30, h * .88 + f * .75), (.86 * r - f * .35, h * .88 - f * .2)]
        def bulge(A, H):
            return 1 + .06 * no(np.stack([np.cos(A), H / r * 1.2, np.sin(A)], -1), .7) + .018 * np.sin(A * 9 + seed) * step(h * .5, h * .9, H)
        self.lathe(np.array(list(belly) + rim), n, at, tile, .0, turn, shape=bulge, lean=slump)
        a = np.asarray(at, float) + [h * .84 * slump[0], h * .84, h * .84 * slump[1]]
        self.heap(a, r * .84, r * .84, heap, inside, seed, n, 4, .012, pit)

    def basket(self, at, r, h, n=12, tile='wicker', flare=1.18, squash=(1., 1.), turn=0., rim=.018, rows=2, floor=.02, handle=None):
        """woven, with a rope of willow as its rim"""
        w = .012
        out = [(r / flare * .96, 0), (r / flare, .01)] + [(r / flare + (r - r / flare) * k / rows, .01 + (h - .01) * k / rows) for k in range(1, rows + 1)]
        ins = [(r - w, h), (r / flare - w, floor), (0.001, floor)]
        self.lathe(out + ins, n, at, tile, .012, turn, squash)
        an = np.linspace(0, TAU, n + 1) + turn
        ring = np.stack([np.cos(an) * (r - w / 2) * squash[0], 0 * an + h, -np.sin(an) * (r - w / 2) * squash[1]], -1) + np.asarray(at, float)
        self.ring(ring[:-1], rim, 4, tile)
        if handle:
            t = np.linspace(0, math.pi, 9)
            c, s = math.cos(turn), math.sin(turn)
            arch = np.stack([np.cos(t) * r * c, h + np.sin(t) * handle, -np.cos(t) * r * s], -1) * [squash[0], 1, squash[1]] + np.asarray(at, float)
            self.tube(arch, .014, 5, tile)

    def ring(self, pts, r, n=5, tile='rope', smooth=True):
        """a closed rope through these places"""
        p = np.asarray(pts, float)
        m = len(p)
        d = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
        mid = p.mean(0)
        P = []
        an = np.linspace(0, TAU, n + 1)
        for i in range(m + 1):
            i %= m
            a = unit((p[i] - mid) - d[i] * ((p[i] - mid) @ d[i]))
            b = np.cross(d[i], a)
            P.append(p[i] + (np.cos(an)[:, None] * a + np.sin(an)[:, None] * b) * r)
        L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.roll(p, -1, 0) - p, axis=1))])
        self.grid(np.array(P), np.stack(np.meshgrid(an / TAU * .12, L), -1), tile, self.group() if smooth else 0)

    def crate(self, at, half, turn=0., tilt=0., tile='wood', slats=2, thick=.014, straw=True, posts=True):
        """a box of thin boards. half: x, height, z. tilt: leaned towards +z of its own, radians. Returns what turns a place in it into the room"""
        sub = Bag(int(self.r.integers(1e9)))
        x, h, z = half[0], half[1], half[2]
        gap = .012
        w = (h - gap * (slats - 1)) / slats
        for k in range(slats):
            y = (w + gap) * k + w / 2
            for s in (-1, 1):
                sub.plank((-x, y, s * (z - thick / 2)), (x, y, s * (z - thick / 2)), w, thick, (0, 0, 1), tile, wob=.10, nick=.25)
                sub.plank((s * (x - thick / 2), y, -z + thick), (s * (x - thick / 2), y, z - thick), w, thick, (1, 0, 0), tile, wob=.10)
        if posts:
            for sx in (-1, 1):
                for sz in (-1, 1):
                    sub.plank((sx * (x - thick - .014), .002, sz * (z - thick - .014)), (sx * (x - thick - .014), h + .010, sz * (z - thick - .014)), .028, .028, (0, 0, 1), tile)
        sub.plank((-x + thick, thick / 2, 0), (x - thick, thick / 2, 0), 2 * z - 2 * thick, thick, UP, tile)
        if straw:
            sub.heap((0, thick, 0), x - thick, z - thick, .035, 'straw', int(self.r.integers(99)), 10, 2, .012, flat=.5)
        m = place(at, turn, tilt)
        self.take(sub, m)
        return m

    def barrel(self, at, r, h, n=12, tile='wood', hoop='iron', full=None, heap=.05, hoops=(.12, .84), open_=True, belly=1.12):
        prof = [(r, 0), (r * (1 + (belly - 1) * .7), h * .25), (r * belly, h * .5), (r * (1 + (belly - 1) * .7), h * .75), (r, h)]
        t = .022
        prof += [(r - t, h), (r - t, h * .80), (.001, h * .80)] if open_ else [(r - t, h), (r - t, h - .03), (.001, h - .03)]
        self.lathe(prof, n, at, tile, .006, 0.)
        for k in hoops:
            w = np.interp(k, [0, .25, .5, .75, 1], [1, 1 + (belly - 1) * .7, belly, 1 + (belly - 1) * .7, 1]) * r + .004
            self.lathe([(w - .006, h * k - .022), (w, h * k - .020), (w, h * k + .020), (w - .006, h * k + .022)], n, at, hoop, 0, 0.)
        if full:
            self.heap(np.asarray(at, float) + [0, h * .86, 0], r - t, r - t, heap, full, 3, n, 3, .012)

    def jar(self, at, r, h, tile='clay', n=11, neck=.55, mouth=.62, lid=None, ears=0, turn=0., foot=.6, full=None, wob=.012):
        """a clay jar with a real mouth"""
        t = .012
        p = [(foot * r, 0), (.86 * r, h * .18), (r, h * .42), (.92 * r, h * .64), (.70 * r, h * .80), (neck * r, h * .88), (mouth * r, h), (mouth * r - t, h), (neck * r - t, h * .88)]
        p = p[:7] if lid else p + [(neck * r - t, h * .86), (.001, h * .86)] if full is None else p      # nobody looks in under a lid
        self.lathe(p, n, at, tile, wob, turn)
        at = np.asarray(at, float)
        if full:
            self.heap(at + [0, h * .90, 0], neck * r - t * .5, neck * r - t * .5, .012, full, 1, n, 2, .004)
        if lid:
            self.lathe([(mouth * r + .012, h), (mouth * r + .014, h + .012), (mouth * r * .5, h + .022), (mouth * r * .22, h + .024), (mouth * r * .26, h + .045), (.001, h + .050)], n, at, lid, wob, turn)
        for k in range(ears):
            a = turn + TAU * k / ears
            o = v3(math.cos(a), 0, -math.sin(a))
            self.tube(self.bend([at + o * neck * r * 1.02 + UP * h * .93, at + o * r * 1.02 + UP * h * .90, at + o * r * 1.10 + UP * h * .74, at + o * r * .90 + UP * h * .62], 3), .014 + r * .03, 5, tile)

    def bowl(self, at, r, h, tile='wood', n=12, foot=.45, t=.012, turn=0., squash=(1., 1.), wob=.012):
        self.lathe([(foot * r, 0), (.78 * r, h * .35), (.96 * r, h * .8), (r, h), (r - t, h), (.74 * r - t, h * .42), (.35 * r, t), (.001, t)], n, at, tile, wob, turn, squash)

    def round(self, groups):
        """these groups keep their curves and thin edges when the room is thinned (make.py, `small`). One list for good: others may hold it"""
        if not isinstance(getattr(self, 'fine', None), list):
            self.fine = list(getattr(self, 'fine', None) or ())
        have = set(self.fine)
        self.fine.extend(g for g in dict.fromkeys(groups) if g not in have)

    # ------------------------------------------------------------ putting together
    def take(self, o, m=None):
        """everything of another bag, moved by the 4 x 4 matrix m"""
        for p, u, t, b, s in zip(o.p, o.u, o.t, o.b, o.s):
            self.p.append(p if m is None else p @ m[:3, :3].T + m[:3, 3])
            self.u.append(u), self.t.append(t), self.b.append(b), self.s.append(s)
        self.round(getattr(o, 'fine', ()))
        if o.loose is not None:
            self.fluff().take(o.loose, m)
        for k, (at, turn) in o.marks.items():
            self.mark(k, at if m is None else m[:3, :3] @ np.asarray(at) + m[:3, 3], turn + (0 if m is None else math.degrees(math.atan2(m[0, 2], m[2, 2]))))

    def mark(self, name, at, turn=0., tilt=0.):
        self.marks[name] = (np.asarray(at, float), float(turn)) if not tilt else (np.asarray(at, float), float(turn))

    def stop(self, mid, half, turn=0.):
        self.solid.append(['box', [float(x) for x in mid], [float(x) for x in half], float(turn)])

    def drum(self, mid, r, half):
        self.solid.append(['drum', [float(x) for x in mid], float(r), float(half)])

    def all(self):
        return [np.concatenate(x) for x in (self.p, self.u, self.t, self.b, self.s)]

    def size(self):
        return sum(len(x) for x in self.p)

    def soil(self, fn, second=None, third=None):
        """goes over everything there is so far: fn(place (n,3), face (n,3), first tile (n,)) -> (much of the second, much of the third), each (n,) or None"""
        for i, p in enumerate(self.p):
            f = unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]))
            q = p.reshape(-1, 3)
            a, b = fn(q, np.repeat(f, 3, 0), np.repeat(self.t[i][:, 0], 3))
            for k, (much, name) in enumerate(((a, second), (b, third))):
                if much is None or name is None:
                    continue
                much = np.broadcast_to(much, (len(q),)).reshape(-1, 3)
                on = much.max(1) > .02
                free = self.b[i][:, :, k].max(1) < .02
                on &= free
                self.t[i][on, k + 1] = NAMES.index(name)
                self.b[i][on, :, k] = np.clip(much[on], 0, 1)


def place(at, turn=0., tilt=0., roll=0., size=1.):
    """turned round y by `turn`, leaned forward by `tilt` (its front, +z, goes down), then set down"""
    c, s = math.cos(turn), math.sin(turn)
    Y = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])
    c, s = math.cos(tilt), math.sin(tilt)
    X = np.array([[1, 0, 0], [0, c, -s], [0, s, c]])
    c, s = math.cos(roll), math.sin(roll)
    Z = np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])
    m = np.eye(4)
    m[:3, :3], m[:3, 3] = Y @ X @ Z * size, at
    return m


def fine(p, u, b, t, s, longest):
    """triangles with an edge longer than that are cut in halves, the same on both sides of the edge, so that light can lie on them"""
    for _ in range(12):
        e = np.linalg.norm(p - np.roll(p, -1, 1), axis=2)      # edge k runs from corner k to the next
        big = e.max(1) > longest
        if not big.any():
            break
        k = e[big].argmax(1)
        i = np.arange(len(k))
        n1, n2 = (k + 1) % 3, (k + 2) % 3
        out = []
        for x in (p, u, b):
            q = x[big]
            A, B, C = q[i, k], q[i, n1], q[i, n2]
            M = (A + B) / 2
            out.append(np.concatenate([x[~big], np.stack([A, M, C], 1), np.stack([M, B, C], 1)]))
        p, u, b = out
        t, s = np.concatenate([t[~big], t[big], t[big]]), np.concatenate([s[~big], s[big], s[big]])
    return p, u, b, t, s

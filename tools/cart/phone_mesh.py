"""The light cart for phones. It runs the same build as the full cart, but every
shape is cut down as it is made: no bevels, no nails, fewer sides, neighbouring
boards joined. What is left out is painted on afterwards by phone.py."""
import math
import numpy as np
import base
import kit
from cartlib import Part, RNG, v3, unit, lerp, ngon
from config import C


def thin(pts, tol, closed=False):
    """Which points of a line can go without it moving more than tol."""
    P = np.asarray(pts, float)
    n = len(P)
    if n < 3:
        return list(range(n))
    keep = {0, n - 1}
    def walk(a, b):
        if b - a < 2:
            return
        d = P[b] - P[a]
        L = np.linalg.norm(d)
        q = P[a + 1:b] - P[a]
        off = np.linalg.norm(q - np.outer(q @ d / (L * L), d), axis=1) if L > 1e-9 else np.linalg.norm(q, axis=1)
        k = int(off.argmax())
        if off[k] > tol:
            keep.add(a + 1 + k)
            walk(a, a + 1 + k)
            walk(a + 1 + k, b)
    if closed:
        h = n // 2
        keep.add(h)
        walk(0, h)
    walk(n // 2 if closed else 0, n - 1)
    return sorted(keep)


class Light(Part):
    """Same calls as Part. A stand-in runs first, so the random numbers, and
    with them every small shift of a board, come out as in the full cart."""

    def __init__(self, *a, **k):
        super().__init__(*a, **k)
        self.boxes, self.deep = [], 0

    def _twin(self, fn, a, k):
        s = RNG.getstate()
        t = Part('twin')
        getattr(t, fn)(*a, **k)
        e = RNG.getstate()
        RNG.setstate(s)
        return e

    def _run(self, fn, a, k, low):
        if self.deep:
            return low()
        e = self._twin(fn, a, k)
        self.deep += 1
        low()
        self.deep -= 1
        RNG.setstate(e)

    # flat-sided pieces
    def board(self, a, b, w, t, up=(0, 0, 1), mat='oak', bev=.006, seg=1, jit=0, bow=0, side=0, taper=None, tone=.5, cap=None, seed=None):
        def low():
            p, q, U = np.asarray(a, float), np.asarray(b, float), np.asarray(up, float)
            T = unit(q - p)
            U = unit(U - T * np.dot(U, T))
            ww, tt, pp, qq = w, t, p, q
            if mat == 'brick':
                return                                     # bricks are painted on the mortar
            if mat == 'mortar':
                e = .006 if abs(T[0]) > .5 else -.006      # front blocks reach the corner, side blocks stop at them
                ww, pp, qq = w + .016, p - T * e, q + T * e
            kT, kU = int(abs(T).argmax()), int(abs(U).argmax())
            if abs(T[kT]) > .9995 and abs(U[kU]) > .9995 and not taper:
                kW = 3 - kT - kU
                h = np.zeros(3)
                h[kU], h[kW] = tt / 2, ww / 2
                self.boxes.append([np.minimum(pp, qq) - h, np.maximum(pp, qq) + h, mat, kT])
            else:
                sc = (lambda s: (lerp(1, taper[0], s), lerp(1, taper[1], s))) if taper else None
                Part.sweep(self, [pp, qq], [(-ww / 2, -tt / 2), (ww / 2, -tt / 2), (ww / 2, tt / 2), (-ww / 2, tt / 2)], U, mat, sc, cap=0)
        self._run('board', (a, b, w, t, up, mat, bev, seg, jit, bow, side, taper, tone, cap, seed), {}, low)

    def sweep(self, path, prof, up=(0, 0, 1), mat='oak', scale=None, closed=False, cap=.004, jit=0, smooth=False, seed=None, tone=.5, ups=None, caps=True):
        def low():
            P = np.asarray(path, float)
            q = np.asarray(prof, float)
            L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
            S = np.array([scale(x / max(L[-1], 1e-9)) for x in L]) if scale else np.ones((len(P), 2))
            r = abs(q * S.max(0)).max()
            if mat == 'straw' and closed:
                return                                     # the basket wall is one turned piece, see kit_light
            if mat == 'iron' and self.name.startswith('Guard'):
                return
            box = len(q) == 8 and abs(q).min() > 1e-9 and len({round(abs(x), 6) for x in q[:, 0]}) == 2 and len(q) == 8 and not smooth
            if len(q) == 4 or box:
                m = abs(q).max(0)
                q2 = [(-m[0], -m[1]), (m[0], -m[1]), (m[0], m[1]), (-m[0], m[1])]
            elif len(q) > 4:
                n = 3 if r < .005 else 4 if r < .0125 else 5 if r < .019 else 6 if r < .05 else 8
                n = min(n, len(q))
                m = abs(q).max(0)
                q2 = [(x * m[0], y * m[1]) for x, y in ngon(1.04, n, rot=math.pi / n if n % 2 == 0 else math.pi / 2)]
            else:
                q2 = q
            tol = max(.0016, min(.005, r * .35)) if r < .02 else .0042
            I = thin(np.hstack([P, S * r]), tol, closed)
            if closed:
                I = I[:-1] if np.linalg.norm(P[I[-1]] - P[0]) < 1e-6 else I
            z = [L[i] / max(L[-1], 1e-9) for i in I]
            tab = {round(a, 6): S[i] for a, i in zip(z, I)}
            P2 = P[I]
            L2 = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P2, axis=0), axis=1))]) / max(np.linalg.norm(np.diff(P2, axis=0), axis=1).sum(), 1e-9)
            sc = (lambda t: S[I[int(abs(L2 - t).argmin())]]) if scale else None
            Part.sweep(self, list(P2), q2, up, mat, sc, closed, 0, 0, smooth, seed, tone, [ups[i] for i in I] if ups is not None else None, caps)
        self._run('sweep', (path, prof, up, mat, scale, closed, cap, jit, smooth, seed, tone, ups, caps), {}, low)

    def lathe(self, prof, n=12, at=(0, 0, 0), axis=(0, 0, 1), mat='oak', smooth=True, seed=None, tone=.5, arc=(0, 2 * math.pi), wob=0, grain='axis', ref=None, squash=(1, 1)):
        def low():
            r = [q[0] for q in prof]
            h = [q[1] for q in prof]
            hh, R = max(h) - min(h), max(r)
            if hh < .0125 and R < .017:
                return                                     # pegs, rivets, nail heads
            if min(r) > 0 and R - min(r) < .0115 and hh < .034:
                return                                     # thin hoops and raised bands
            m = 4 if R < .012 else 5 if R < .028 else 8 if R < .07 else 12 if R < .11 else 14 if R < .15 else 16 if mat in ('iron', 'straw') else 20
            if mat == 'bark':
                m = 6
            tol = min(.0045, max(.0016, R * .035))
            if mat in ('garlic', 'bark'):
                tol = .004
            Part.lathe(self, [prof[i] for i in thin(prof, tol)], min(n, m), at, axis, mat, smooth, seed, tone, arc, wob if wob > .06 else 0, grain, ref, squash)
        self._run('lathe', (prof, n, at, axis, mat, smooth, seed, tone, arc, wob, grain, ref, squash), {}, low)

    def prism(self, poly, depth, at, ex, ey, mat='oak', bev=.004, seed=None, tone=.5, smooth=False, back=True):
        def low():
            P = [tuple(poly[i]) for i in thin(list(poly) + [poly[0]], .0032, True)[:-1]]
            Part.prism(self, P, depth, at, ex, ey, mat, 0, seed, tone, smooth, back)
        self._run('prism', (poly, depth, at, ex, ey, mat, bev, seed, tone, smooth, back), {}, low)

    def cloth(self, fn, nu, nv, thick=.008, mat='cloth', uv=None, smooth=True, seed=None, tone=.5, wrap=False, holes=()):
        def low():
            if self.name == 'Canopy_Top':
                a, b = nu // 3, 4
            elif self.name == 'Canopy_Valance':
                a, b = nu // 6 * 4, 1
            elif mat in ('salt', 'pepper', 'saffron', 'herb_dry'):
                a, b = 2, 3
            else:
                a, b = max(2, nu // 2), 1
            G = np.array([[fn(i / a, j / b) for i in range(a + 1)] for j in range(b + 1)], float)
            w, V, F = a + 1, G.reshape(-1, 3), []
            gone, tris = self.pierce(a, b, holes) if holes else ((), ())
            for j in range(b):
                for i in range(a):
                    if (i, j) in gone:
                        continue
                    q = [j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i]
                    q = [k for x, k in enumerate(q) if np.linalg.norm(V[k] - V[q[(x + 1) % 4]]) > 1e-6]
                    if len(q) > 2:                         # same cut on both sides, or they poke through each other
                        F += [q] if len(q) == 3 else [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
            one = mat in ('salt', 'pepper', 'saffron', 'herb_dry')
            N = np.cross(np.gradient(G, axis=1), np.gradient(G, axis=0))
            N = (N / np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)).reshape(-1, 3) * .0006
            if tris:
                near = {(round(i / a, 5), round(j / b, 5)): j * w + i for j in range(b + 1) for i in range(a + 1)}
                V, N = list(V), list(N)
                for q in tris:
                    for p in q:
                        k = (round(p[0], 5), round(p[1], 5))
                        if k not in near:
                            near[k] = len(V)
                            V.append(np.array(fn(*p), float))
                            N.append(unit(np.cross(np.array(fn(p[0] + 1e-3, p[1])) - fn(p[0] - 1e-3, p[1]), np.array(fn(p[0], p[1] + 1e-3)) - fn(p[0], p[1] - 1e-3))) * .0006)
                    F.append([near[(round(p[0], 5), round(p[1], 5))] for p in q])
                V, N = np.array(V), np.array(N)
            Part.add(self, V + N, F, [[(0, 0)] * len(f) for f in F], mat, None, smooth, .5)
            if not one:
                Part.add(self, V - N, [f[::-1] for f in F], [[(0, 0)] * len(f) for f in F], mat, None, smooth, .5)
        self._run('cloth', (fn, nu, nv, thick, mat, uv, smooth, seed, tone, wrap, holes), {}, low)

    # ironwork that lies flat is painted on
    def nail(self, *a, **k):
        self._run('nail', a, k, lambda: None)

    def strap(self, *a, **k):
        self._run('strap', a, k, lambda: None)

    def ring(self, at, nrm, R=.03, r=.005, n=12, m=6, mat='iron', arc=None, ref=None):
        def low():
            if R < .016:
                return
            Part.ring(self, at, nrm, R, r * 1.05, 8, 3, mat, arc, ref)
        self._run('ring', (at, nrm, R, r, n, m, mat, arc, ref), {}, low)

    def finish(self):
        """Joins boards that lie side by side, then turns the boxes into faces."""
        B, go = self.boxes, True
        while go:
            go = False
            for i in range(len(B)):
                for j in range(i + 1, len(B)):
                    a, b = B[i], B[j]
                    if a[2] != b[2] or a[3] != b[3]:
                        continue
                    same = [abs(a[0][k] - b[0][k]) < .0075 and abs(a[1][k] - b[1][k]) < .0075 for k in range(3)]
                    if sum(same) != 2 or not same[a[3]]:
                        continue
                    k = same.index(False)
                    gap = max(a[0][k], b[0][k]) - min(a[1][k], b[1][k])
                    if -.004 < gap < .009:
                        B[i] = [np.minimum(a[0], b[0]), np.maximum(a[1], b[1]), a[2], a[3]]
                        del B[j]
                        go = True
                        break
                if go:
                    break
        if self.name.startswith('Counter_'):               # thin gaps would be inked as dots: close them, the picture keeps the dark joint
            bay = (2 * (C['counter_x'] - C['rail_end']) - 2 * C['rail_cross']) / 3
            xs = [bay / 2, bay / 2 + C['rail_cross'], C['counter_x'] - C['rail_end']]
            lines = {0: [k * x for x in xs for k in (-1, 1)], 1: [k * (C['counter_y'] - C['rail_front']) for k in (-1, 1)], 2: [C['counter_h']]}
            for b in B:
                if b[2] == 'pale':
                    for q in b[:2]:
                        for k, ls in lines.items():
                            for l in ls:
                                if abs(q[k] - l) < .008:
                                    q[k] = l
        for lo, hi, mat, _ in B:
            V = [((lo, hi)[i & 1][0], (lo, hi)[i >> 1 & 1][1], (lo, hi)[i >> 2][2]) for i in range(8)]
            F = [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]
            Part.add(self, V, F, [[(0, 0)] * 4 for _ in F], mat, None, False, .5)
        self.boxes = []


def wheel(name, R, spokes):
    p = Light(name)
    w, tyre, dish, fd = C['wheel_w'], .011, .018, R * C['felloe']
    n = 28 if R > .4 else 24
    r_in, rr = R - tyre - fd, R + .002
    k = 1 / math.cos(math.pi / n) ** .5                    # share the error of the flat sides in and out
    prof = [(r_in * k, -w * .465 + dish), (rr * k, -w * .50 + dish), (rr * k, w * .50 + dish), (r_in * k, w * .465 + dish), (r_in * k, -w * .465 + dish)]
    Part.lathe(p, prof, n, (0, 0, 0), (0, 1, 0), 'oak', True)
    hub = R * .175
    for s in range(spokes):
        a = 2 * math.pi * (s + .5) / spokes
        d = v3(math.cos(a), 0, math.sin(a))
        p0, p1 = d * hub * .8, d * (r_in + .004) + v3(0, dish, 0)
        q = [(1.0, 0), (0, 1.0), (-1.0, 0), (0, -1.0)]
        q = [(x * .92 + y * .0, y * .92) for x, y in [(-.92, -.6), (.92, -.6), (.92, .6), (-.92, .6)]]
        wid = {0: (.0295, .024), 1: (.0245, .022), 2: (.026, .021)}
        Part.sweep(p, [p0, lerp(p0, p1, .33), p1], q, np.cross(d, (0, 1, 0)), 'oak', lambda t: [C['spoke'] * x for x in wid[0 if t < .1 else 1 if t < .9 else 2]], cap=0, caps=False)
    L, k = C['hub'], hub
    tip = L * 1.42 if C['axle_out'] > .04 else L * 1.04 + C['axle_out']
    Part.lathe(p, [(0, -L * .95), (k * .74, -L * .95), (k * .86, -L * .60), (k * 1.06, -L * .30), (k * 1.04, L * .26), (k * .88, L * .60), (k * .78, L * 1.04), (k * .50, L * 1.04), (k * .45, L * 1.12), (.021, L * 1.12), (.019, tip), (0, tip)],
               10, (0, 0, 0), (0, 1, 0), 'dark', True)
    return p


def leaf(p, at, d, n, L, w, mat, bend=.25):
    RNG.random(); RNG.random()
    p.leaves = getattr(p, 'leaves', 0) + 1
    big = 1.0
    if mat.startswith('herb') and L > .03:                 # bundles: every second leaf, a little larger
        if p.leaves % 2:
            return
        big = 1.28
    d, n = unit(d), unit(n)
    s = unit(np.cross(n, d))
    o = at - d * L * (big - 1) * .5
    L, w = L * big, w * big
    V = [o + d * (L * a) + s * (w / 2 * b) - n * (bend * L * a * a) for a, b in ((0, 0), (.5, .92), (1, 0), (.5, -.92))]
    two = L > .03
    V += [q - n * .0006 for q in V] if two else []
    F = [[0, 3, 2, 1]] + ([[4, 5, 6, 7]] if two else [])
    Part.add(p, V, F, [[(0, 0)] * 4 for _ in F], mat, None, True, .5)


FULL_BLOB = kit.blob


def blob(p, at, size, mat, nu=10, nv=7, rough=.08, seed=0.0, smooth=True, flat=0.0, tone=.5, rot=0.0, freq=1.6):
    p.blobs = getattr(p, 'blobs', 0) + 1
    if mat in ('ember', 'soot'):
        if p.blobs % 2:
            return
        size = tuple(q * 1.35 for q in size)
    FULL_BLOB(p, at, size, mat, 5, 3, rough * .6, seed, True, flat, tone, rot, freq)


def build():
    """Returns the light parts by name, in the same places as the full ones."""
    keep = base.Part, kit.Part, kit.leaf, kit.blob, base.wheel
    base.Part = kit.Part = Light
    kit.leaf, kit.blob, kit.SEG = leaf, blob, 16
    base.wheel = lambda name, R, spokes, detail=True: wheel(name, R, spokes)
    try:
        parts, wheels, bays = base.build(True)
        parts = list(parts)
        kp, slots = kit.build(bays)
        kp = list(kp)
    finally:
        base.Part, kit.Part, kit.leaf, kit.blob, base.wheel = keep
        kit.SEG = 28
    for p in kp:
        if p.name == 'Bread_Basket':                       # one woven wall in place of five coils
            c = p.pivot
            Part.lathe(p, [(.166, .012), (.1895, .010), (.2085, .058), (.2290, .092), (.2255, .1075), (.2060, .1055), (.1880, .060), (.166, .016)], 20, c, (0, 0, 1), 'straw', True, squash=(1.12, .92))
    for p in parts + kp + [w[0] for w in wheels]:
        if p.boxes:
            p.finish()
    return parts, wheels, kp, slots

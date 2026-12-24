"""Small modelling kit for the cart: every shape is made of boards, sweeps,
turned (lathe) pieces, cut-out shapes and cloth, and each one remembers which
paint it gets and which way its grain runs."""
import math
import random

import bpy
import numpy as np
from mathutils import Vector, geometry

RNG = random.Random(7)


def v3(*a):
    return np.array(a, dtype=float)


def unit(a):
    a = np.asarray(a, float)
    n = np.linalg.norm(a)
    return a / n if n > 1e-9 else a


def lerp(a, b, t):
    return a + (b - a) * t


def rect(w, t, bev=0.006):
    """Chamfered rectangle outline, counter-clockwise, w along y, t along z."""
    a, b = w / 2, t / 2
    c = min(bev, a * .8, b * .8)
    if c <= 0:
        return [(-a, -b), (a, -b), (a, b), (-a, b)]
    return [(-a + c, -b), (a - c, -b), (a, -b + c), (a, b - c),
            (a - c, b), (-a + c, b), (-a, b - c), (-a, -b + c)]


def ngon(r, n, sx=1.0, sz=1.0, rot=0.0):
    return [(r * sx * math.cos(rot + 2 * math.pi * i / n),
             r * sz * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]


class Part:
    """One finished, separate object. Build it in world space, give it a pivot."""

    def __init__(self, name, pivot=(0, 0, 0), group='Base'):
        self.name, self.pivot, self.group = name, v3(*pivot), group
        self.V, self.F, self.UV, self.M, self.A, self.S = [], [], [], [], [], []
        self.n = 0
        self.xf = None

    # -- raw -----------------------------------------------------------
    def add(self, V, F, UV, mat, end=None, smooth=False, seed=None, tone=0.5):
        """V Nx3, F list of index lists, UV list of per-corner lists (metres)."""
        V = np.asarray(V, float)
        if self.xf is not None:
            V = V @ self.xf[:3, :3].T + self.xf[:3, 3]
        seed = RNG.random() if seed is None else seed
        b = self.n
        self.V.append(V)
        self.n += len(V)
        for i, f in enumerate(F):
            self.F.append([b + k for k in f])
            self.UV.append(UV[i])
            self.M.append(mat)
            self.A.append((seed, 1.0 if (end and end[i]) else 0.0, tone))
            self.S.append(smooth)

    # -- sweeps --------------------------------------------------------
    def sweep(self, path, prof, up=(0, 0, 1), mat='oak', scale=None, closed=False,
              cap=0.004, jit=0.0, smooth=False, seed=None, tone=0.5, ups=None, caps=True):
        """Carry an outline along a path. scale(t)->(sy,sz). cap = end chamfer."""
        P = [np.asarray(p, float) for p in path]
        prof = [np.asarray(p, float) for p in prof]
        seed = RNG.random() if seed is None else seed
        n, m = len(P), len(prof)
        L = [0.0]
        for i in range(1, n):
            L.append(L[-1] + np.linalg.norm(P[i] - P[i - 1]))
        secs = []
        for i in range(n):
            if closed:
                T = unit(P[(i + 1) % n] - P[i - 1])
            elif i == 0:
                T = unit(P[1] - P[0])
            elif i == n - 1:
                T = unit(P[-1] - P[-2])
            else:
                T = unit(unit(P[i + 1] - P[i]) + unit(P[i] - P[i - 1]))
            U = np.asarray(ups[i] if ups is not None else up, float)
            U = unit(U - T * np.dot(U, T))
            W = np.cross(U, T)
            s = scale(L[i] / max(L[-1], 1e-9)) if scale else (1, 1)
            secs.append((P[i], W, U, T, s, L[i]))
        rows = []
        if cap > 0 and not closed and caps:
            p, W, U, T, s, l = secs[0]
            rows.append((p, W, U, s, l, cap))
            rows.append((p + T * cap, W, U, s, l + cap, 0))
            for q in secs[1:-1]:
                rows.append((q[0], q[1], q[2], q[4], q[5], 0))
            p, W, U, T, s, l = secs[-1]
            rows.append((p - T * cap, W, U, s, l - cap, 0))
            rows.append((p, W, U, s, l, cap))
        else:
            rows = [(q[0], q[1], q[2], q[4], q[5], 0) for q in secs]
        ext = max(max(abs(p[0]) for p in prof), 1e-6), max(max(abs(p[1]) for p in prof), 1e-6)
        V = []
        for (p, W, U, s, l, ins) in rows:
            jy, jz = (RNG.uniform(-jit, jit), RNG.uniform(-jit, jit)) if jit else (0, 0)
            js = 1 + (RNG.uniform(-jit, jit) * 6 if jit else 0)
            ky = max(0.05, 1 - ins / (ext[0] * s[0])) if ins else 1
            kz = max(0.05, 1 - ins / (ext[1] * s[1])) if ins else 1
            for q in prof:
                V.append(p + W * (q[0] * s[0] * ky * js + jy) + U * (q[1] * s[1] * kz * js + jz))
        per = [0.0]
        for k in range(m):
            per.append(per[-1] + np.linalg.norm(prof[(k + 1) % m] - prof[k]))
        F, UV, E = [], [], []
        R = len(rows)
        for i in range(R if closed else R - 1):
            j = (i + 1) % R
            l0 = rows[i][4]
            l1 = rows[j][4] if j > i else L[-1] + np.linalg.norm(P[0] - P[-1])
            for k in range(m):
                k2 = (k + 1) % m
                F.append([i * m + k, i * m + k2, j * m + k2, j * m + k])
                UV.append([(l0, per[k]), (l0, per[k + 1]), (l1, per[k + 1]), (l1, per[k])])
                E.append(False)
        if not closed and caps:
            F.append(list(range(m))[::-1])
            UV.append([tuple(prof[k]) for k in range(m)][::-1])
            E.append(True)
            F.append([(R - 1) * m + k for k in range(m)])
            UV.append([tuple(prof[k]) for k in range(m)])
            E.append(True)
        self.add(V, F, UV, mat, E, smooth, seed, tone)

    def board(self, a, b, w, t, up=(0, 0, 1), mat='oak', bev=0.006, seg=1, jit=0.0,
              bow=0.0, side=0.0, taper=None, tone=0.5, cap=None, seed=None):
        """A sawn board or beam from a to b, w wide, t thick (along up)."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        T = unit(b - a)
        U = np.asarray(up, float)
        U = unit(U - T * np.dot(U, T))
        W = np.cross(U, T)
        path = []
        for i in range(seg + 1):
            s = i / seg
            path.append(lerp(a, b, s) + U * bow * math.sin(math.pi * s) + W * side * math.sin(math.pi * s))
        sc = (lambda s: (lerp(1, taper[0], s), lerp(1, taper[1], s))) if taper else None
        self.sweep(path, rect(w, t, bev), up, mat, sc, cap=bev * .8 if cap is None else cap,
                   jit=jit, tone=tone, seed=seed)

    # -- turned --------------------------------------------------------
    def lathe(self, prof, n=12, at=(0, 0, 0), axis=(0, 0, 1), mat='oak', smooth=True,
              seed=None, tone=0.5, arc=(0, 2 * math.pi), wob=0.0, grain='axis', ref=None, squash=(1, 1)):
        """Spin (r, h) points round an axis. Goes bottom to top on the outside."""
        A = unit(axis)
        r0 = np.asarray(ref, float) if ref is not None else (v3(1, 0, 0) if abs(A[0]) < .9 else v3(0, 1, 0))
        X = unit(r0 - A * np.dot(r0, A))
        Y = np.cross(A, X)
        at = np.asarray(at, float)
        full = abs(arc[1] - arc[0] - 2 * math.pi) < 1e-6
        cols = n if full else n + 1
        seed = RNG.random() if seed is None else seed
        V, idx = [], []
        wb = [1 + RNG.uniform(-wob, wob) for _ in range(cols)]
        for (r, h) in prof:
            if r < 1e-5:
                idx.append([len(V)] * cols)
                V.append(at + A * h)
            else:
                row = []
                for c in range(cols):
                    t = arc[0] + (arc[1] - arc[0]) * c / n
                    row.append(len(V))
                    V.append(at + A * h + (X * math.cos(t) * squash[0] + Y * math.sin(t) * squash[1]) * r * wb[c])
                idx.append(row)
        ln = [0.0]
        for i in range(1, len(prof)):
            ln.append(ln[-1] + math.dist(prof[i], prof[i - 1]))
        F, UV, E = [], [], []
        for i in range(len(prof) - 1):
            rr = max(prof[i][0], prof[i + 1][0])
            flat = abs(prof[i][1] - prof[i + 1][1]) < abs(prof[i][0] - prof[i + 1][0]) * .35
            for c in range(n):
                c2 = (c + 1) % cols
                q = [idx[i][c], idx[i][c2], idx[i + 1][c2], idx[i + 1][c]]
                a0, a1 = 2 * math.pi * c / n * rr, 2 * math.pi * (c + 1) / n * rr
                if grain == 'axis':
                    uv = [(ln[i], a0), (ln[i], a1), (ln[i + 1], a1), (ln[i + 1], a0)]
                else:
                    uv = [(a0, ln[i]), (a1, ln[i]), (a1, ln[i + 1]), (a0, ln[i + 1])]
                if grain == 'planar' or (flat and grain == 'axis'):
                    t0, t1 = 2 * math.pi * c / n, 2 * math.pi * (c + 1) / n
                    uv = [(prof[i][0] * math.cos(t0), prof[i][0] * math.sin(t0)),
                          (prof[i][0] * math.cos(t1), prof[i][0] * math.sin(t1)),
                          (prof[i + 1][0] * math.cos(t1), prof[i + 1][0] * math.sin(t1)),
                          (prof[i + 1][0] * math.cos(t0), prof[i + 1][0] * math.sin(t0))]
                keep = [k for k in range(4) if q[k] != q[(k + 1) % 4]]
                if len(keep) < 3:
                    continue
                F.append([q[k] for k in keep])
                UV.append([uv[k] for k in keep])
                E.append(flat and grain == 'axis')
        self.add(V, F, UV, mat, E, smooth, seed, tone)

    # -- cut-out shape -------------------------------------------------
    def prism(self, poly, depth, at, ex, ey, mat='oak', bev=0.004, seed=None, tone=0.5, smooth=False, back=True):
        """Flat outline (list of 2D points, CCW) cut from a board `depth` thick."""
        ex, ey = unit(ex), unit(ey)
        ez = np.cross(ex, ey)
        at = np.asarray(at, float)
        P = [np.array(p, float) for p in poly]
        n = len(P)
        area = sum(P[i][0] * P[(i + 1) % n][1] - P[(i + 1) % n][0] * P[i][1] for i in range(n))
        if area < 0:
            P = P[::-1]
        inn = []
        for i in range(n):
            a, b, c = P[i - 1], P[i], P[(i + 1) % n]
            d0, d1 = unit(b - a), unit(c - b)
            n0, n1 = np.array([-d0[1], d0[0]]), np.array([-d1[1], d1[0]])
            m = unit(n0 + n1)
            k = max(np.dot(m, n0), .45)
            inn.append(b + m * bev / k)
        def to3(p, z):
            return at + ex * p[0] + ey * p[1] + ez * z
        h = depth / 2
        V = [to3(p, h) for p in inn] + [to3(p, h - bev) for p in P] + \
            [to3(p, -h + bev) for p in P] + [to3(p, -h) for p in inn]
        F, UV, E = [], [], []
        tris = geometry.tessellate_polygon([[Vector((p[0], p[1], 0)) for p in inn]])
        for t in tris:
            t = list(t)
            a, b, c = (inn[k] for k in t)
            if (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]) < 0:
                t = t[::-1]
            F.append(t)
            UV.append([tuple(inn[k]) for k in t])
            E.append(False)
            if back:
                F.append([3 * n + k for k in t[::-1]])
                UV.append([tuple(inn[k]) for k in t[::-1]])
                E.append(False)
        per = 0.0
        for i in range(n):
            j = (i + 1) % n
            l = np.linalg.norm(P[j] - P[i])
            for r in range(3):
                F.append([(r + 1) * n + i, (r + 1) * n + j, r * n + j, r * n + i])
                z0, z1 = (0, bev) if r == 0 else ((bev, depth) if r == 1 else (depth, depth + bev))
                UV.append([(per, z1), (per + l, z1), (per + l, z0), (per, z0)])
                E.append(False)
            per += l
        self.add(V, F, UV, mat, E, smooth, seed, tone)

    # -- cloth ---------------------------------------------------------
    @staticmethod
    def pierce(nu, nv, holes):
        """Cells of an nu x nv sheet that a hole touches are cut anew round its outline. Returns the cells to leave out,
        and for the new triangles their corners as (i/nu, j/nv)."""
        from mathutils.geometry import delaunay_2d_cdt
        from mathutils import Vector
        gone, tris = set(), []
        inside = lambda p, H: sum((a[1] > p[1]) != (b[1] > p[1]) and p[0] < (b[0] - a[0]) * (p[1] - a[1]) / (b[1] - a[1]) + a[0] for a, b in zip(H, H[1:] + H[:1])) % 2 == 1
        for H in holes:
            H = [tuple(map(float, h)) for h in H]
            i0, i1 = int(min(h[0] for h in H) * nu), int(max(h[0] for h in H) * nu)
            j0, j1 = int(min(h[1] for h in H) * nv), int(max(h[1] for h in H) * nv)
            cells = {(i, j) for i in range(i0, i1 + 1) for j in range(j0, j1 + 1)}
            if cells & gone:
                raise ValueError('two tears share a cell of the cloth: move one')
            gone |= cells
            G = [(i / nu, j / nv) for j in range(j0, j1 + 2) for i in range(i0, i1 + 2)]
            w = i1 - i0 + 2
            rim = [k for k in range(w)] + [w * r + w - 1 for r in range(1, j1 - j0 + 2)] + [w * (j1 - j0 + 1) + k for k in range(w - 2, -1, -1)] + [w * r for r in range(j1 - j0, 0, -1)]
            edge = [(a, b) for a, b in zip(rim, rim[1:] + rim[:1])]
            sc = nv / nu                                   # cells count as square, so the new triangles come out even
            pts = [G[k] for k in range(len(G)) if k in rim or not inside(G[k], H)]
            idx = {p: k for k, p in enumerate(pts)}
            edge = [(idx[G[a]], idx[G[b]]) for a, b in edge]
            o = len(pts)
            pts += H
            edge += [(o + k, o + (k + 1) % len(H)) for k in range(len(H))]
            vs, _, fs, *_ = delaunay_2d_cdt([Vector((p[0], p[1] * sc)) for p in pts], edge, [], 0, 1e-7)
            for f in fs:
                q = [(vs[k][0], vs[k][1] / sc) for k in f]
                if not inside((sum(p[0] for p in q) / 3, sum(p[1] for p in q) / 3), H):
                    tris.append(q)
        return gone, tris

    def cloth(self, fn, nu, nv, thick=0.008, mat='cloth', uv=None, smooth=True, seed=None, tone=0.5, wrap=False, holes=()):
        """Sheet fn(i/nu, j/nv)->xyz with real thickness, so both sides show."""
        gone, tris = self.pierce(nu, nv, holes) if holes else ((), ())
        G = np.array([[fn(i / nu, j / nv) for i in range(nu + 1)] for j in range(nv + 1)], float)
        du = np.gradient(G, axis=1)
        dv = np.gradient(G, axis=0)
        N = np.cross(du, dv)
        N /= np.maximum(np.linalg.norm(N, axis=2, keepdims=True), 1e-9)
        seed = RNG.random() if seed is None else seed
        uvf = uv or (lambda a, b: (a, b))
        w = nu + 1
        top = (G + N * thick / 2).reshape(-1, 3)
        bot = (G - N * thick / 2).reshape(-1, 3)
        V = np.vstack([top, bot])
        o = len(top)
        F, UV = [], []
        for j in range(nv):
            for i in range(nu):
                if (i, j) in gone:
                    continue
                a, b, c, d = j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i
                t = [uvf(i / nu, j / nv), uvf((i + 1) / nu, j / nv), uvf((i + 1) / nu, (j + 1) / nv), uvf(i / nu, (j + 1) / nv)]
                q = [a, b, c, d]
                keep = [k for k in range(4) if np.linalg.norm(G.reshape(-1, 3)[q[k]] - G.reshape(-1, 3)[q[(k + 1) % 4]]) > 1e-6]
                if len(keep) < 3:
                    continue
                F.append([q[k] for k in keep]); UV.append([t[k] for k in keep])
                F.append([o + q[k] for k in keep][::-1]); UV.append([t[k] for k in keep][::-1])
        def rim(ids, uvs):
            for k in range(len(ids) - 1):
                a, b = ids[k], ids[k + 1]
                if np.linalg.norm(G.reshape(-1, 3)[a] - G.reshape(-1, 3)[b]) < 1e-6:
                    continue
                F.append([b, a, o + a, o + b])
                UV.append([uvs[k + 1], uvs[k], uvs[k], uvs[k + 1]])
        r = range(nu + 1)
        rim([i for i in r], [uvf(i / nu, 0) for i in r])
        rim([nv * w + i for i in r][::-1], [uvf(i / nu, 1) for i in r][::-1])
        if not wrap:
            r = range(nv + 1)
            rim([j * w for j in r][::-1], [uvf(0, j / nv) for j in r][::-1])
            rim([j * w + nu for j in r], [uvf(1, j / nv) for j in r])
        if tris:                                           # the cloth round the tears, and its torn edge
            V, near, ed = [tuple(v) for v in V], {}, {}
            for i, j in gone:
                for a in (i, i + 1):
                    for b in (j, j + 1):
                        near[(round(a / nu, 5), round(b / nv, 5))] = (b * w + a, o + b * w + a)
            def at(p):
                k = (round(p[0], 5), round(p[1], 5))
                if k not in near:
                    g, e = np.array(fn(*p), float), 1e-3
                    n = unit(np.cross(np.array(fn(p[0] + e, p[1])) - fn(p[0] - e, p[1]), np.array(fn(p[0], p[1] + e)) - fn(p[0], p[1] - e)))
                    V.extend([tuple(g + n * thick / 2), tuple(g - n * thick / 2)])
                    near[k] = (len(V) - 2, len(V) - 1)
                return near[k]
            for q in tris:
                k, t = [at(p) for p in q], [uvf(*p) for p in q]
                F.append([x[0] for x in k]); UV.append(t)
                F.append([x[1] for x in k][::-1]); UV.append(t[::-1])
                for x in range(3):
                    ed[(k[x], k[(x + 1) % 3])] = (t[x], t[(x + 1) % 3])
            grid = {tuple(sorted(((b * w + a, o + b * w + a), (b2 * w + a2, o + b2 * w + a2)))) for i, j in gone for a, b, a2, b2 in ((i, j, i + 1, j), (i, j + 1, i + 1, j + 1), (i, j, i, j + 1), (i + 1, j, i + 1, j + 1))}
            for (a, b), t in ed.items():
                if (b, a) not in ed and tuple(sorted((a, b))) not in grid:
                    F.append([b[0], a[0], a[1], b[1]]); UV.append([t[1], t[0], t[0], t[1]])
        self.add(V, F, UV, mat, None, smooth, seed, tone)

    # -- ironwork ------------------------------------------------------
    def nail(self, at, nrm, r=0.009, h=0.005, n=6, mat='iron'):
        self.lathe([(r, -0.002), (r, h * .35), (r * .62, h), (0, h * 1.12)], n, at, nrm, mat, smooth=False, seed=RNG.random())

    def strap(self, path, w=0.035, t=0.005, up=(0, 0, 1), mat='iron', nails=None, ups=None, nr=0.008):
        self.sweep(path, rect(w, t, .0015), up, mat, cap=.0015, ups=ups)
        for (p, nn) in nails or []:
            self.nail(np.asarray(p, float), nn, nr)

    def ring(self, at, nrm, R=0.03, r=0.005, n=12, m=6, mat='iron', arc=None, ref=None):
        A = unit(nrm)
        X = unit(np.cross(A, v3(0, 0, 1)) if abs(A[2]) < .9 else np.cross(A, v3(0, 1, 0))) if ref is None else unit(ref)
        Y = np.cross(A, X)
        at = np.asarray(at, float)
        a0, a1 = arc or (0, 2 * math.pi)
        full = arc is None
        pts = [at + (X * math.cos(lerp(a0, a1, i / n)) + Y * math.sin(lerp(a0, a1, i / n))) * R
               for i in range(n if full else n + 1)]
        ups = [unit(p - at) for p in pts]
        self.sweep(pts, ngon(r, m), mat=mat, closed=full, ups=ups, smooth=True, cap=0)

    # -- to Blender ----------------------------------------------------
    def tris(self):
        return sum(len(f) - 2 for f in self.F)

    def build(self, mats):
        """mats: name -> bpy material. Returns the object (linked by the caller)."""
        me = bpy.data.meshes.new(self.name)
        V = np.vstack(self.V) - self.pivot
        me.from_pydata([tuple(v) for v in V], [], self.F)
        names = sorted(set(self.M))
        for m in names:
            me.materials.append(mats[m])
        slot = {m: i for i, m in enumerate(names)}
        me.polygons.foreach_set('material_index', [slot[m] for m in self.M])
        me.polygons.foreach_set('use_smooth', self.S)
        uv = me.uv_layers.new(name='Grain')
        flat = np.array([c for f in self.UV for c in f], dtype=np.float32)
        uv.data.foreach_set('uv', flat.ravel())
        at = me.attributes.new('aux', 'FLOAT_COLOR', 'CORNER')
        aux = np.array([(a[0], a[1], a[2], 1) for a, f in zip(self.A, self.F) for _ in f], dtype=np.float32)
        at.data.foreach_set('color', aux.ravel())
        me.validate(clean_customdata=False)
        me.update()
        me.set_sharp_from_angle(angle=math.radians(42))
        ob = bpy.data.objects.new(self.name, me)
        ob.location = tuple(self.pivot)
        ob['group'] = self.group
        return ob

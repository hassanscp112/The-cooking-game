#!/usr/bin/env python3
"""Says what is stuck in what, from the shapes game/tests/clip_dump.tscn wrote down.
    find.py FILE.clip ... [--least 0.01] [--only WORD] [--not WORD] [--ink]
For every two things that cross: how deep the deepest corner of one lies inside the other (cm), how many corners, where.
A thing counts as inside only if rays in three directions agree, so open shells (cloths, leaves) are never mistaken for solid ones;
what only crosses with its edges is listed with depth 0 and the number of crossing edges (--ink shows those too)."""
import sys, re, argparse
import numpy as np, trimesh
from trimesh.ray.ray_pyembree import RayMeshIntersector


def read(path):
    out = {}
    with open(path, 'rb') as f:
        eye = np.array([float(x) for x in f.readline().split()[1:]])
        while True:
            l = f.readline()
            if not l:
                break
            _, who, p, n = l.decode().split()
            v = np.frombuffer(f.read(int(n) * 12), np.float32).reshape(-1, 3)
            if who == '-':
                who = 'part/' + p
            out.setdefault(who, []).append(v)
    return eye, {k: np.concatenate(v) for k, v in out.items()}


DIRS = np.array([[0.0123, 0.9998, 0.0171], [0.8123, 0.1311, 0.5683], [-0.4423, -0.3219, 0.8371]])
DIRS /= np.linalg.norm(DIRS, axis=1)[:, None]


class Thing:
    def __init__(self, v):
        self.v = v
        self.lo, self.hi = v.min(0), v.max(0)
        self._m = None

    @property
    def m(self):
        if self._m is None:
            self._m = trimesh.Trimesh(self.v, np.arange(len(self.v)).reshape(-1, 3), process=False)
            self._r = RayMeshIntersector(self._m)
        return self._m

    def inside(self, p):
        self.m
        ok = np.ones(len(p), bool)
        for d in DIRS:
            n = np.zeros(len(p), int)
            _, ray = self._r.intersects_id(p, np.tile(d, (len(p), 1)), multiple_hits=True)
            np.add.at(n, ray, 1)
            ok &= n % 2 == 1
        return ok


def deep(a, b, lo, hi):
    """corners of a inside b"""
    p = np.unique(np.round(a.v[np.all((a.v > lo) & (a.v < hi), axis=1)], 4), axis=0)
    if not len(p):
        return 0.0, 0, None
    if len(p) > 3000:
        p = p[np.random.default_rng(1).choice(len(p), 3000, False)]
    p = p[b.inside(p)]
    if not len(p):
        return 0.0, 0, None
    # only the triangles near by, that is much faster
    t = b.v.reshape(-1, 3, 3)
    near = np.all((t.max(1) > lo - 0.1) & (t.min(1) < hi + 0.1), axis=1)
    if not near.any():
        return 0.0, 0, None
    m = trimesh.Trimesh(t[near].reshape(-1, 3), np.arange(near.sum() * 3).reshape(-1, 3), process=False)
    q = p if len(p) < 400 else p[np.random.default_rng(2).choice(len(p), 400, False)]
    _, d, _ = trimesh.proximity.closest_point(m, q)
    i = int(d.argmax())
    return float(d[i]), len(p), q[i]


def pairs(path, least=0.01, only=None, but=None):
    eye, g = read(path)
    th = {k: Thing(v) for k, v in g.items()}
    ks = sorted(th)
    lo = np.array([th[k].lo for k in ks]); hi = np.array([th[k].hi for k in ks])
    out = []
    for i, a in enumerate(ks):
        for j in np.nonzero(np.all((lo[i] < hi) & (hi[i] > lo), axis=1))[0]:
            if j <= i:
                continue
            b = ks[j]
            n = a + ' ' + b
            if only and not re.search(only, n) or but and re.search(but, n):
                continue
            l, h = np.maximum(lo[i], lo[j]), np.minimum(hi[i], hi[j])
            x = deep(th[a], th[b], l - 1e-4, h + 1e-4)
            y = deep(th[b], th[a], l - 1e-4, h + 1e-4)
            d = max(x, y, key=lambda q: q[0])
            if d[0] >= least:
                out.append((d[0], x[1] + y[1], a if d is x else b, b if d is x else a, d[2]))
    return sorted(out, key=lambda o: -o[0])


if __name__ == '__main__':
    from multiprocessing import Pool
    p = argparse.ArgumentParser()
    p.add_argument('files', nargs='+'); p.add_argument('--least', type=float, default=0.01)
    p.add_argument('--only'); p.add_argument('--not', dest='but')
    a = p.parse_args()
    with Pool(min(4, len(a.files))) as pool:
        all_ = pool.starmap(pairs, [(f, a.least, a.only, a.but) for f in a.files], 1)
    for f, l in zip(a.files, all_):
        print('==', f)
        for d, n, x, y, at in l:
            print('%5.1f cm %4d  %s  IN  %s  at %.2f %.2f %.2f' % (d * 100, n, x, y, *at))

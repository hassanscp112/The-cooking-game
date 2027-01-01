"""Works out what every corner of a room gets of its lamps, of the day that falls in through doors and hatches, and of embers, with everything that
stands in the way and what walls and floor throw back. The game only has to say how strong lamp, day and embers are just now (game/shops/room.gdshader).
pip install embreex"""
import numpy as np
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh

import os

from hand import TAU, unit
from tiles import NAMES

MEAN = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'mean.npy'))
KINDS = ('lamp', 'day', 'ember')


class Lamp:
    def __init__(self, at, power=1., r=.05, kind='lamp', soft=.25):
        self.at, self.power, self.r, self.kind, self.soft = np.asarray(at, float), power, r, kind, soft


class Door:
    """an opening: its middle, half its width and half its height as vectors, and which way is in"""
    def __init__(self, mid, a, b, into, power=1.):
        self.mid, self.a, self.b, self.into, self.power = (np.asarray(x, float) for x in (mid, a, b, into, power))


def gives(t):
    """how much of its light something throws back, t (n, 3): its tiles"""
    return (MEAN[t[:, 0]].mean(1) * 1.5 + .10).clip(0, .75)


def shine(p, u, t, b, s, lamps, doors, rays=96, bounces=2, seed=3, more=None, known=None):
    """p (n,3,3) and so on as in hand.Bag. more: triangles that throw shade but are not part of the room. known: what each
    of those throws back (len(more), 3), if that is known already. Returns (n,3,3): lamp, day, ember for every corner"""
    r = np.random.default_rng(seed)
    n = len(p)
    face = unit(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]))
    area = np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2
    key = np.round(p.reshape(-1, 3) * 1000).astype(np.int64)
    # who is smooth shares the light round a bend, everything else has a hard edge
    k = np.concatenate([key, np.repeat(s, 3)[:, None]], 1)
    _, back = np.unique(k, axis=0, return_inverse=True)
    back = back.reshape(-1)
    sm = np.zeros((back.max() + 1, 3))
    np.add.at(sm, back, np.repeat(face * area[:, None], 3, 0))
    nor = np.where((np.repeat(s, 3) > 0)[:, None], unit(sm)[back], np.repeat(face, 3, 0))
    nor = np.where((np.sum(nor * np.repeat(face, 3, 0), 1) < .3)[:, None], np.repeat(face, 3, 0), nor)
    k = np.concatenate([key, np.round(nor * 12).astype(np.int64)], 1)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    one = one.reshape(-1)
    N = nor[first]
    mid = np.zeros((len(first), 3))
    np.add.at(mid, one, np.repeat(p.mean(1), 3, 0))
    mid /= np.bincount(one)[:, None]
    P = p.reshape(-1, 3)[first]
    to = mid - P
    P = P + to * np.minimum(.02 / np.maximum(np.linalg.norm(to, axis=1), 1e-6), .4)[:, None] + N * .006
    scene = rtcs.EmbreeScene()
    every = p if more is None else np.concatenate([p, more])
    TriangleMesh(scene, every.astype(np.float32))
    allf = unit(np.cross(every[:, 1] - every[:, 0], every[:, 2] - every[:, 0]))

    def free(o, d):
        """does the way from o to o + d stay free?"""
        out = np.empty(len(o), bool)
        for i in range(0, len(o), 2_000_000):
            q = scene.run(o[i:i + 2_000_000].astype(np.float32), d[i:i + 2_000_000].astype(np.float32), dists=np.full(len(o[i:i + 2_000_000]), .999, np.float32), query='OCCLUDED')
            out[i:i + 2_000_000] = q < 0 if q.dtype.kind == 'i' else q > 0
        return out
    m = len(P)
    direct = np.zeros((m, 3))
    for l in lamps:
        many = 10
        w = r.normal(size=(many, 3))
        w = unit(w) * l.r
        for q in w:
            d = l.at + q - P
            d2 = np.sum(d * d, 1)
            nl = np.clip(np.sum(d * N, 1) / np.sqrt(d2), 0, 1)
            on = nl > 0
            see = np.zeros(m, bool)
            see[on] = free(P[on], d[on])
            direct[:, KINDS.index(l.kind)] += see * nl * l.power / (d2 + l.soft) / many
    for o in doors:
        k = 9
        g = (np.stack(np.meshgrid(np.arange(k), np.arange(k)), -1).reshape(-1, 2) + .5) / k * 2 - 1
        dA = 4 * np.linalg.norm(o.a) * np.linalg.norm(o.b) / k ** 2
        for x, y in g + r.uniform(-.5 / k, .5 / k, g.shape):
            q = o.mid + o.a * x + o.b * y
            d = q - P
            d2 = np.sum(d * d, 1)
            l = np.sqrt(d2)
            nl = np.clip(np.sum(d * N, 1) / l, 0, 1)
            out = np.clip(-np.sum(d * o.into, 1) / l, 0, 1)
            on = (nl > 0) & (out > 0)
            see = np.zeros(m, bool)
            see[on] = free(P[on], d[on])
            sky = np.where(d[:, 1] > 0, 1.0, .50)
            direct[:, 1] += see * nl * out * sky * o.power * dA / np.pi / (d2 + .05)
    # what comes back from walls, floor and goods
    alb = gives(t)
    if more is not None:
        alb = np.concatenate([alb, np.full(len(more), .25)])
    per = lambda v: np.concatenate([v[one].reshape(n, 3, 3).mean(1), np.zeros((len(every) - n, 3))])
    g = (np.arange(rays) + .5) / rays
    ga = np.arange(rays) * 2.399963
    H = np.stack([np.sqrt(g) * np.cos(ga), np.sqrt(g) * np.sin(ga), np.sqrt(1 - g)], 1)        # cosine-weighted
    X = unit(np.cross(N, np.where(np.abs(N[:, 1:2]) < .9, [[0., 1., 0.]], [[1., 0., 0.]])))
    Y = np.cross(N, X)
    spin = r.random(m) * TAU
    hit = np.empty((m, rays), np.int32)
    for i in range(0, m, 20000):
        c, sn = np.cos(spin[i:i + 20000])[:, None], np.sin(spin[i:i + 20000])[:, None]
        hx, hy = H[None, :, 0] * c - H[None, :, 1] * sn, H[None, :, 0] * sn + H[None, :, 1] * c
        d = hx[..., None] * X[i:i + 20000, None] + hy[..., None] * Y[i:i + 20000, None] + H[None, :, 2, None] * N[i:i + 20000, None]
        o = np.repeat(P[i:i + 20000, None], rays, 1).reshape(-1, 3)
        q = scene.run(o.astype(np.float32), d.reshape(-1, 3).astype(np.float32), query='INTERSECT')
        q = np.asarray(q).astype(np.int32)
        f = np.where((q >= 0) & (np.sum(allf[q] * d.reshape(-1, 3), 1) > .02), -2, q)            # the back of something: this corner is buried
        hit[i:i + 20000] = f.reshape(-1, rays)
    buried = (hit == -2).mean(1) > .35
    total = direct.copy()
    for _ in range(bounces):
        rad = per(total) * alb[:, None]
        if known is not None:
            rad[n:] = known
        rad = np.concatenate([rad, np.zeros((2, 3))])          # -1 and -2: out of the door, or buried
        total = direct + rad[hit].mean(1)
    # corners inside of something take what their neighbours have
    e = np.concatenate([one.reshape(-1, 3)[:, [0, 1]], one.reshape(-1, 3)[:, [1, 2]], one.reshape(-1, 3)[:, [2, 0]]])
    e = np.concatenate([e, e[:, ::-1]])
    for _ in range(4):
        if not buried.any():
            break
        ok = ~buried[e[:, 1]] & buried[e[:, 0]]
        sumv, cnt = np.zeros((m, 3)), np.zeros(m)
        np.add.at(sumv, e[ok, 0], total[e[ok, 1]])
        np.add.at(cnt, e[ok, 0], 1)
        got = cnt > 0
        total[got] = sumv[got] / cnt[got][:, None] * .72
        buried &= ~got
    return total[one].reshape(n, 3, 3)

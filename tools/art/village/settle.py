"""Sets everything that stands outside down on what is under it. Hassan, 2026-12-31: "floating barrels?" They stood as high as the floor of their house, but the ground outside lies lower.
settle(name, pile, m): moves what craft.stands marked, and says what it moved. loose(name, pile, m): says what else hangs in the air and touches neither ground nor anything that does."""
import numpy as np
from embreex import rtcore_scene as rtcs
from embreex.mesh_construction import TriangleMesh
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

import plan as at

FROM, FAR = .015, .75                                                # metres: less is a joint, more hangs from something
world = lambda v, m: v if m is None else v @ m[:3, :3].T + m[:3, 3]
ground = lambda v: at.height(v[:, [0, 2]], feet=False)


def below(tris, q):
    """how high the topmost thing under each of these points is"""
    if not len(tris):
        return np.full(len(q), -99.)
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, np.concatenate(tris).reshape(-1, 3, 3).astype(np.float32))
    o = q + [0, .05, 0]
    d = np.asarray(sc.run(o.astype(np.float32), np.tile(np.float32([0, -1, 0]), (len(o), 1)), query='DISTANCE'))
    return np.where(d < 50, o[:, 1] - d, -99.)


def settle(name, p, m=None):
    mine = {}
    for i, (of, _, _) in enumerate(p.stood):
        for k, (a, b) in of.items():
            for j in range(a, b):
                mine[k, j] = i
    under = [world(v, m) for k, s in p.of.items() if k[0] not in '@~%' for j, v in enumerate(s.v) if (k, j) not in mine]
    things = []
    for i, (of, a, b) in enumerate(p.stood):
        v = [world(p.of[k].v[j], m) for k, (c, d) in of.items() if k[0] != '@' for j in range(c, d)] or [world(p.of[k].v[j], m) for k, (c, d) in of.items() for j in range(c, d)]
        v = np.concatenate(v)
        things.append((v[:, 1].min(), i, v))
    down = np.linalg.inv(m[:3, :3]) @ [0, 1., 0] if m is not None else np.array([0, 1., 0])
    for low, i, v in sorted(things, key=lambda q: q[0]):
        of, a, b = p.stood[i]
        foot = v[v[:, 1] < low + .05]
        foot = np.concatenate([foot, foot.mean(0)[None]])
        y = max(np.quantile(ground(foot), .8), np.sort(below(under, foot))[-min(3, len(foot))])      # not the highest corner of the ground: it sinks in a little there, as things in earth do. But a crate lies on the rim of the one below
        gap = low - y
        plant = all(k[0] == '@' for k in of)
        if FROM < gap < FAR and not (plant and gap < .04):
            for k, (c, d) in of.items():
                for j in range(c, d):
                    p.of[k].v[j] = p.of[k].v[j] - down * gap
            for q in p.stops[a:b]:
                q[0] = np.asarray(q[0], float) - down * gap
                if np.ndim(q[1]):
                    q[1] = np.asarray(q[1], float) - down * gap
                elif q[2] is not None:
                    q[2] -= gap
            v = v - [0, gap, 0]
            print('settled %-8s %-34s %.2f m down, at %.1f %.1f' % (name, ' '.join(sorted(of))[:34], gap, *foot[-1][[0, 2]]))
        if not plant:
            under.append(v)


def loose(name, p, m=None):
    """groups of shapes that touch neither the ground nor the house"""
    bits = [world(v, m) for k, s in p.of.items() if k[0] not in '@~%' for v in s.v]
    pts, of = [], []
    for i, v in enumerate(bits):
        t = v.reshape(-1, 3, 3)
        long = np.linalg.norm(t - np.roll(t, 1, 1), axis=2).max(1)
        for q, n in zip(t, np.clip(np.ceil(long / .06), 1, 24).astype(int)):
            a, b = np.meshgrid(np.arange(n + 1), np.arange(n + 1))
            k = a + b <= n
            a, b = a[k] / n, b[k] / n
            pts.append(q[0] + a[:, None] * (q[1] - q[0]) + b[:, None] * (q[2] - q[0])), of.append(np.full(len(a), i))
    if not pts:
        return
    pts, of = np.concatenate(pts), np.concatenate(of)
    pair = cKDTree(pts).query_pairs(.045, output_type='ndarray')
    n, group = connected_components(coo_matrix((np.ones(len(pair)), (of[pair[:, 0]], of[pair[:, 1]])), (len(bits), len(bits))), directed=False)
    g = group[of]
    earth = pts[:, 1] < ground(pts) + .03
    big = np.bincount(g).argmax()
    for k in range(n):
        q = pts[g == k]
        if len(q) and k != big and not earth[g == k].any():
            print('LOOSE   %-8s %.1f %.1f, %.2f m over the ground, %s m big' % (name, *q.mean(0)[[0, 2]], (q[:, 1] - ground(q)).min(), np.round(np.ptp(q, 0), 2)))

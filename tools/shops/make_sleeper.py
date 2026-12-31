"""Builds the inside of the long low house (inside_sleeper.py): shape, light, fewer triangles, out into game/village/sleeper/room.glb and room.json.
    python3 make_sleeper.py [--quick]          --quick: little light, only for looking at shapes. Then godot --import
As in make.py, with two things more: UV2.x also carries a dye (tiles + 262144 * dye), and UV2.y the number of what moves (number + light of the embers)."""
import json
import os
import sys
import time

import numpy as np

import inside_sleeper as R                                     # first: it teaches the shops' tools to dye
import light
import make
import thin as fewer
from hand import fine
from make import COAL, HORN, squeeze
from sdfkit import Glb
from tiles import METRES, NAMES

OUT = os.path.join(R.HERE, '..', '..', 'game', 'village', 'sleeper')
KEEP = [NAMES.index(q) for q in ('rope',)]


def corners(p, u, b, t, s, l, part=0):
    n = len(p)
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2] + 262144 * t[:, 3]
    c = np.concatenate([squeeze(l[..., :2]), b], 2).reshape(-1, 4)
    e = np.minimum(squeeze(l[..., 2]).reshape(-1), .99)
    P, U = p.reshape(-1, 3), u.reshape(-1, 2) / METRES
    k = np.concatenate([np.round(P * 2000), np.round(U * 512), np.repeat(tiles, 3)[:, None], np.round(c * 40), np.round(e[:, None] * 40)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], c[first], np.stack([np.repeat(tiles, 3)[first].astype(float), e[first] + part], 1), one.reshape(n, 3)


def stout(v, t, share=.035, least=.0005, most=.0025):
    """how many metres each triangle may be off, from how thick its thing is: a leg of 4 cm by 1.4 mm, however long it is, so what is round stays round. What is no closed body: 9"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    _, at = np.unique(np.round(np.asarray(v, float) * 2000).astype(np.int64), axis=0, return_inverse=True)
    q = at.reshape(-1)[t]
    n = q.max() + 1
    e = np.concatenate([q[:, :2], q[:, 1:]])
    of = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), directed=False)[1][q[:, 0]]
    p = np.asarray(v, float)[t]
    lo = np.full((of.max() + 1, 3), 1e9)
    np.minimum.at(lo, of, p.min(1))
    p = p - lo[of][:, None]
    x = np.cross(p[:, 1], p[:, 2])
    much = np.abs(np.bincount(of, np.sum(p[:, 0] * x, 1) / 6))
    skin = np.bincount(of, np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2)
    thick = 4 * much / np.maximum(skin, 1e-9)
    return np.where(thick > .001, np.clip(thick * share, least, most), 9.)[of]


def thin(v, u, c, w, t, off, small):
    a = np.concatenate([c, w[:, 1:]], 1)
    keep = np.asarray(make.thinner(v, u * .1, a * .1, t[small], .0025, crumbs=False)).reshape(-1, 3) if small.any() else t[:0]
    t = t[~small]
    may = np.minimum(np.minimum(stout(v, t), fewer.lengths(v, t) * fewer.FAIR), off)
    step = np.ceil(np.log(may / .0005) / np.log(1.4) - 1e-6)
    out = []
    for k in np.unique(step):
        i = step == k
        o = float(min(may[i].max(), off))
        out.append(np.asarray(make.thinner(v, u * .3 * o / off, a * [.26, .20, .22, .22, .26] * o / off, t[i], o)).reshape(-1, 3))
    t = np.concatenate(out)
    t = make.foods.real(v, np.concatenate([np.asarray(t).reshape(-1, 3), keep]))
    t, v, u, c, w = make.used(t, v, u, c, w)
    return v, u, c, w, t


def main(quick):
    t0 = time.time()
    b = R.room()
    b.w, b.d, b.h = R.W, R.D, dict(door=R.DOOR, hatch=R.DOOR)
    moving = R.pieces()
    lies = [(name, *q.all(), m) for name, q, m in moving]
    shade = np.concatenate([P @ m[:3, :3].T + m[:3, 3] for name, P, U, T, B, S, m in lies if name != 'lamp'])
    p, u, t, bl, s = b.all()
    raw = len(p)
    p, u, bl, t, s = fine(p, u, bl, t, s, .60 if quick else .42)
    rays, bounces = (24, 1) if quick else (128, 3)
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, rays, bounces, more=shade)
    big = np.linalg.norm(p.max(1) - p.min(1), axis=1) > .20
    k = t[:, 0] == HORN
    l[k] = (.16, 0, 0)
    y = p[k & big][..., 1]                                       # the day stands in the windows, less of it above, where the mats hang
    l[k & big] = np.stack([np.full(y.shape, .012), np.interp(y, [.9, 1.75], [.22, .07]), 0 * y], -1)
    e = b.marks['embers'][0]
    k = (t[:, 0] == COAL) & (np.linalg.norm(p.mean(1) - e, axis=1) < .50) & (p.mean(1)[:, 1] < e[1] + .12)
    g = np.random.default_rng(5)
    l[k, :, 2] += .20 + 1.1 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .36, 0, 1) * g.uniform(.4, 1.3, (k.sum(), 1))
    k = make.seen(p, b)
    v, uv, c, w, tri = corners(p[k], u[k], bl[k], t[k], s[k], l[k])
    v, uv, c, w, tri = thin(v, uv, c, w, tri, .008, np.zeros(k.sum(), bool))
    glb = Glb(2048)
    glb.add('Room', v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=c, uv2=w)
    print('Room   %6d made, %6d for the light, %6d ever seen, %6d left' % (raw, len(p), k.sum(), len(tri)))
    all_, n = [], 0
    for i, (name, P, U, T, B, S, m) in enumerate(lies):
        L = light.shine(P @ m[:3, :3].T + m[:3, 3], U, T, B, S, b.lamps, b.doors, 48 if quick else 96, 1 if quick else 2, more=p)
        L[T[:, 0] == HORN] = (.16, 0, 0)
        V, UV, C, Q, TR = thin(*corners(P, U, B, T, S, L, i), .004, np.zeros(len(P), bool))
        all_.append((V, UV, C, Q, TR + n))
        n += len(V)
        print('  %-8s %6d' % (name, len(TR)))
    V, UV, C, Q, TR = (np.concatenate(x) for x in zip(*all_))
    glb.add('Moves', V, np.zeros_like(V) + [0, 1, 0], UV, TR, glb.material('room'), colours=C, uv2=Q)
    R.one.store(glb, 'Lid', glb.material('village'), *R.one.worn(R.OUTSIDE.lid()))
    os.makedirs(OUT, exist_ok=True)
    glb.save(os.path.join(OUT, 'room.glb'))
    num = lambda x: round(float(x), 4)
    solid = make.within_reach(b)
    json.dump(dict(marks={k: [[num(x) for x in a], round(float(d), 2)] for k, (a, d) in b.marks.items()}, solid=solid, lamps=[dict(at=[num(x) for x in q.at], power=float(q.power), kind=q.kind) for q in b.lamps],
                   parts=[[name, [num(x) for x in m[:3].T.reshape(-1)]] for name, *_, m in lies], lids=[[[num(x) for x in at], [num(x) for x in out], num(w), num(h)] for at, out, w, h in R.OUTSIDE.lids()]),
              open(os.path.join(OUT, 'room.json'), 'w'), separators=(',', ':'))
    json.dump(dict(solid=solid), open(os.path.join(R.HERE, '..', '..', 'game', 'shops', 'sleeper.json'), 'w'), separators=(',', ':'))      # village_land.gd asks there where feet stop
    q = os.path.join(OUT, 'room.glb.import')                     # numbers of tiles must arrive as they are
    if os.path.exists(q):
        w = open(q).read().replace('force_disable_compression=false', 'force_disable_compression=true')
        open(q, 'w').write(w)
    print('Moves  %6d,  %.0f s' % (len(TR), time.time() - t0))


if __name__ == '__main__':
    main('--quick' in sys.argv)

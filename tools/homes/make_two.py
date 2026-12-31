"""Builds the inside of the two neighbours' house (two.py): shape, light, fewer triangles, out into game/village/two/two.glb and two.json.
    python3 make_two.py [--quick]          --quick: little light, only for looking at shapes. Then godot --import
As in tools/shops/make.py, with one thing more: UV2.x also carries a dye (tiles + 262144 * dye)."""
import json
import math
import os
import sys
import time

import numpy as np

import two                                                     # first: it teaches the shops' tools to dye
from two import D, DOORS, HALF, H, W, place, v3
import light
import make
from hand import fine
from make import COAL, HORN, ROPE, squeeze
from sdfkit import Glb
from tiles import METRES

OFF = .011                                                     # metres: so far a surface may move when it is made of fewer triangles
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(two.HERE, '..', '..', 'game', 'village', 'two')


def corners(p, u, b, t, s, l):
    n = len(p)
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2] + 262144 * t[:, 3]
    c = np.concatenate([squeeze(l[..., :2]), b], 2).reshape(-1, 4)
    e = squeeze(l[..., 2]).reshape(-1)
    P, U = p.reshape(-1, 3), u.reshape(-1, 2) / METRES
    k = np.concatenate([np.round(P * 2000), np.round(U * 512), np.repeat(tiles, 3)[:, None], np.round(c * 40), np.round(e[:, None] * 40)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], c[first], np.stack([np.repeat(tiles, 3)[first].astype(float), e[first]], 1), one.reshape(n, 3)


def thin(v, u, c, w, t, off, small):
    """as in make.py, but the light may be a little coarser: there are two homes to draw at once"""
    a = np.concatenate([c, w[:, 1:]], 1)
    keep = np.asarray(make.thinner(v, u * .1, a * .1, t[small], .0015, crumbs=False)).reshape(-1, 3) if small.any() else t[:0]
    t = make.thinner(v, u * .3, a * [.24, .18, .22, .22, .24], t[~small], off, crumbs=False)
    t = make.foods.real(v, np.concatenate([np.asarray(t).reshape(-1, 3), keep]))
    t, v, u, c, w = make.used(t, v, u, c, w)
    return v, u, c, w, t


def seen(p, solid, seed=2):
    """which triangles anybody can ever see from inside a home or from the street before its door"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(seed)
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
    m = p.mean(1)
    dots = np.stack([m] + [m + (p[:, k] - m) * .86 for k in range(3)] + [(p[:, k] + p[:, (k + 1) % 3]) / 2 * .9 + m * .1 for k in range(3)], 1) + f[:, None] * .0015
    eyes = []
    for x0, x1 in ((-W, -HALF), (HALF, W)):
        for x in np.arange(x0 + .22, x1 - .2, .55):
            for z in np.arange(-D + .22, D - .2, .55):
                for y in (.7, 1.25, 1.62, 2.0):
                    e = np.array([x, y, z]) + r.uniform(-.12, .12, 3) * [1, .4, 1]
                    if not any((o[0] == 'box' and np.all(np.abs(e - o[1]) < np.array(o[2]) + .02)) or (o[0] == 'drum' and np.hypot(*(e - o[1])[[0, 2]]) < o[2] and abs(e[1] - o[1][1]) < o[3]) for o in solid):
                        eyes.append(e)
    for q in DOORS:
        for k in range(14):
            eyes.append(np.array([r.uniform(q[0] - .8, q[1] + .8), r.uniform(1.2, 1.9), D + r.uniform(.5, 1.8)]))
    r.shuffle(eyes)
    see = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) > .24
    for e in eyes:
        i = np.nonzero(~see & (np.sum((e - m) * f, 1) > 0))[0]
        if not len(i):
            continue
        o = dots[i].reshape(-1, 3)
        q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
        see[i] = (q < 0).reshape(len(i), -1).any(1)
    return see


def main(quick):
    t0 = time.time()
    glb = Glb(2048)
    b = two.build()
    m = place(b.marks['boat'][0], math.radians(b.marks['boat'][1]))
    boat = two.boat()
    hung = [(boat, 'Boat', m, .0025)]
    pieces = []
    for q, name, at, off in hung:
        P, U, T, B, S = q.all()
        P, U, B, T, S = fine(P, U, B, T, S, .16)
        pieces.append([P, U, T, B, S, at, name, off])
    shade = np.concatenate([q[0] @ q[5][:3, :3].T + q[5][:3, 3] for q in pieces])
    p, u, t, bl, s = b.all()
    raw = len(p)
    p, u, bl, t, s = fine(p, u, bl, t, s, .60 if quick else .50)
    rays, bounces = (24, 1) if quick else (128, 3)
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, rays, bounces, more=shade)
    l[t[:, 0] == HORN] = (.16, 0, 0)
    pane = (t[:, 0] == HORN) & (np.linalg.norm(p.max(1) - p.min(1), axis=1) > .20)
    l[pane] = (0, .13, 0)                                      # the day stands in the windows
    m = p.mean(1)
    l[((m[:, 2] > D + .01) | (abs(m[:, 0]) > W + .01)) & (m[:, 1] > .5) & ~pane] *= (1, .22, 1)      # so near to it the niche would be white, at night too
    r = np.random.default_rng(5)
    for q in 'lr':
        e = b.marks['embers_' + q][0]
        k = (t[:, 0] == COAL) & (np.linalg.norm(m - e, axis=1) < .46) & (m[:, 1] < e[1] + .14) & (abs(m[:, 0]) > two.BACK + .01)
        l[k, :, 2] += .9 + 3.4 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .46, 0, 1) * r.uniform(.15, 1.3, (k.sum(), 1))
    full, vis = len(p), seen(p, b.solid)
    left = 0
    for name, half in (('Left', p.mean(1)[:, 0] < 0), ('Right', p.mean(1)[:, 0] >= 0)):
        k = vis & half
        v, uv, c, w, tri = corners(p[k], u[k], bl[k], t[k], s[k], l[k])
        v, uv, c, w, tri = thin(v, uv, c, w, tri, OFF, t[k][:, 0] == ROPE)
        glb.add(name, v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=c, uv2=w)
        left += len(tri)
        print('%-8s %6d left' % (name, len(tri)))
    for P, U, T, B, S, at, name, off in pieces:
        L = light.shine(P @ at[:3, :3].T + at[:3, 3], U, T, B, S, b.lamps, b.doors, 48 if quick else 96, 1 if quick else 2, more=p)
        V, UV, C, Q, TR = thin(*corners(P, U, B, T, S, L), off, T[:, 0] == ROPE)
        glb.add(name, V, np.zeros_like(V) + [0, 1, 0], UV, TR, glb.material('room'), colours=C, uv2=Q)
        left += len(TR)
        print('%-8s %6d left' % (name, len(TR)))
    os.makedirs(OUT, exist_ok=True)
    glb.save(os.path.join(OUT, 'two.glb'))
    marks = dict(b.marks)
    marks |= {k: (a, d) for k, (a, d) in boat.marks.items()}
    num = lambda x: round(float(x), 4)
    json.dump(dict(marks={k: [[num(x) for x in a], round(float(d), 2)] for k, (a, d) in marks.items()}, solid=b.solid, lamps=[dict(at=[num(x) for x in q.at], power=float(q.power), kind=q.kind) for q in b.lamps], inside=[2 * W, 2 * D], half=HALF, high=H, ridge=two.RIDGE,
                   doors=[list(map(float, q)) for q in DOORS], fire=list(two.FIRE)), open(os.path.join(OUT, 'two.json'), 'w'), separators=(',', ':'))
    json.dump(dict(solid=b.solid), open(os.path.join(HERE, '..', '..', 'game', 'shops', 'two.json'), 'w'), separators=(',', ':'))      # there the land looks for what stops feet
    print('%d made, %d for the light, %d seen, %d left, %.0f s' % (raw, full, vis.sum(), left, time.time() - t0))


if __name__ == '__main__':
    main('--quick' in sys.argv)

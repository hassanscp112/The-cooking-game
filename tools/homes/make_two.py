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
from hand import Bag, fine
from make import COAL, HORN, ROPE, squeeze
from sdfkit import Glb
from tiles import METRES, NAMES
from household import lights, wax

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


MOST = 80600                                                   # triangles of one home. Only the one somebody is in is drawn like that, the other one as its shape for weak phones (two.gd)


SOFT = [NAMES.index(q) for q in ('linen', 'wool', 'sage', 'ochre', 'red', 'brown', 'indigo', 'sack', 'leaf', 'leather', 'green', 'straw', 'undyed') if q in NAMES]


def soft(v, u, c, w, t, share, most):
    """cloth, straw and leaves are thin and long. By their thickness nothing could go: here only their length counts, and a hand's breadth keeps its folds"""
    a = np.concatenate([c, w[:, 1:]], 1) * [.24, .18, .22, .22, .24]
    may = np.clip(make.lengths(v, t) * share, .0007, most)
    step = np.ceil(np.log(may / .0007) / np.log(1.35) - 1e-6)
    out = [t[:0]]
    for k in np.unique(step):
        o = float(may[step == k].max())
        out.append(np.asarray(make.thinner(v, u * .3 * o / OFF, a * o / OFF, t[step == k], o)).reshape(-1, 3))
    return np.concatenate(out)


def home(q, small, food):
    """one home with as little lost as fits into MOST: every thing by its own size, as in make.py"""
    v, u, c, w, t = q
    cloth = np.isin(w[t[:, 0], 0].astype(int) % 64, SOFT) & ~food & ~small
    for fair, share, most in ((.006, .008, .003), (.009, .010, .0035), (.012, .012, .004), (.016, .014, .005), (.022, .016, .006), (.030, .020, .007), (.032, .021, .0072), (.035, .022, .0075), (.040, .025, .008)):
        a = soft(v, u, c, w, t[cloth], share, most)
        V, U, C, Q, T = make.thin(v, u, c, w, t[~cloth], OFF, small[~cloth], food[~cloth], fair)
        n = len(T) + len(a)
        print('         %6d with %.1f %%' % (n, fair * 100))
        if n <= MOST:
            break
    a, v, u, c, w = make.used(a, v, u, c, w)
    return (np.concatenate([V, v]), np.concatenate([U, u]), np.concatenate([C, c]), np.concatenate([Q, w]), np.concatenate([T, a + len(V)])), fair


def gathered(v, t, goal):
    """cloth, straw and leaves with about `goal` triangles, each piece for itself: its corners are gathered into small cells"""
    import meshoptimizer as mo
    from thin import pieces
    if not len(t):
        return t
    of = pieces(v, t)
    many = np.bincount(of).astype(float)
    p = v[t]
    skin = np.bincount(of, np.linalg.norm(np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0]), axis=1) / 2)      # what is big gets more
    share = np.sqrt(skin)
    want = np.minimum(np.maximum(share / share.sum() * goal, 12), many)
    out = [t[:0]]
    for k in range(len(many)):
        q = t[of == k]
        to = np.zeros(q.size, np.uint32)
        use, back = np.unique(q, return_inverse=True)
        n = mo.simplify_sloppy(to, back.reshape(-1).astype(np.uint32), np.ascontiguousarray(v[use], np.float32), target_index_count=int(want[k]) * 3, target_error=.30)
        out.append(use[to[:n]].reshape(-1, 3))
    return np.concatenate(out)


def plainer(v, u, c, w, t, goal):
    """for weak phones, and for the home one only looks into: whole things keep their outline, laces, stalks and crumbs go first. What make.rougher leaves is still too much, there are so many small things"""
    from thin import pieces, thickness
    a = np.concatenate([c, w[:, 1:]], 1) * .2
    cloth = np.isin(w[t[:, 0], 0].astype(int) % 64, SOFT)       # folds and weaves don't let go of a corner
    long = make.lengths(v, t)
    cells = gathered(v, t[cloth & (long > .10)], int(goal * .30))
    t = t[~cloth]
    of = pieces(v, t)
    long, thick = make.lengths(v, t, of), thickness(v, t, of)
    for crumb, share in ((.04, .02), (.05, .03), (.06, .04), (.07, .05), (.08, .06), (.10, .08), (.12, .10), (.14, .12), (.17, .14)):
        out = [t[:0]]
        may = np.clip(np.minimum(long * share, thick * (.25 + share)), .002, .05)      # a leg stays a leg, with three sides if it must
        step = np.ceil(np.log(may / .002) / np.log(1.5) - 1e-6)
        for k in np.unique(step):
            on = (step == k) & (long > crumb)
            if on.any():
                out.append(np.asarray(make.thinner(v, u * .1, a * .3, t[on], float(may[on].max()), crumbs=False)).reshape(-1, 3))
        q = np.concatenate([*out, cells])
        if len(q) <= goal:
            break
    print('         %6d plainer: nothing under %.0f cm, off by %.1f %%' % (len(q), crumb * 100, share * 100))
    q, v, u, c, w = make.used(q, v, u, c, w)
    return v, u, c, w, q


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
    l = lights.glow(b, p, t, l)
    l = wax.glow(p, t, l, {'flame_%d' % k: (q[0], 0.) for k, q in enumerate(b.burn) if q[2] == 'candle'})
    m = p.mean(1)
    l[((m[:, 2] > D + .01) | (abs(m[:, 0]) > W + .01)) & (m[:, 1] > .5)] *= (1, .22, 1)      # so near to it the niche would be white, at night too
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
        small = (t[k][:, 0] == ROPE) | np.isin(s[k], list(set(getattr(b, 'fine', None) or ()) | set(getattr(Bag, 'fine', ()) or ())))
        if os.environ.get('KEEP'):                                # for finding out what weighs how much
            np.savez(os.path.join(os.environ['KEEP'], name), v=v, uv=uv, c=c, w=w, tri=tri, small=small, food=np.isin(t[k][:, 0], make.FOOD))
        (v, uv, c, w, tri), fair = home((v, uv, c, w, tri), small, np.isin(t[k][:, 0], make.FOOD))
        v, uv, c, w, tri, n = make.gloss.bends(v, uv, c, w, tri)
        make.add(glb, name, v, uv, c, w, tri, 1e9, n)
        q = plainer(v, uv, c, w, tri, 21000)
        glb.add(name + '_Weak', q[0], np.zeros_like(q[0]) + [0, 1, 0], q[1], q[4], glb.material('room'), colours=q[2], uv2=q[3])
        print('%-8s %6d for a weak phone' % (name, len(q[4])))
        left += len(tri)
        print('%-8s %6d left, off by at most %.1f %% of a length' % (name, len(tri), fair * 100))
    for P, U, T, B, S, at, name, off in pieces:
        L = light.shine(P @ at[:3, :3].T + at[:3, 3], U, T, B, S, b.lamps, b.doors, 48 if quick else 96, 1 if quick else 2, more=p)
        V, UV, C, Q, TR = make.thin(*corners(P, U, B, T, S, L), off, T[:, 0] == ROPE, None, .008)
        make.add(glb, name, V, UV, C, Q, TR, 1500)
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

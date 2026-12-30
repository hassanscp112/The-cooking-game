"""Builds the insides of the village's houses: shape (room_NAME.py), light (light.py), fewer triangles, and out into game/shops/<name>.glb and shops.json.
python make.py [NAME ...] [--quick]      --quick: little light, only for looking at shapes
What a corner carries: COLOR = light of lamps, of the day, how much of the second tile, how much of the third. UV2 = the three tiles (first + 64 *
second + 4096 * third) and the light of embers. Light is kept as the square root of a quarter of itself, so that dark places have enough steps."""
import json
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import camp
import foods
import light
import parts
import room_butcher
import rooms
from hand import Bag, fine
from sdfkit import Glb
from thin import thinner, used
from tiles import METRES, NAMES

OUT = os.path.join(HERE, '..', '..', 'game', 'shops')
GLOW, COAL, HORN, WOOL, ROPE = (NAMES.index(q) for q in ('glow', 'coal', 'horn', 'wool', 'rope'))
FOOD = NAMES.index('food0')                                      # from here on: skins of foods
squeeze = lambda x: np.sqrt(np.clip(x, 0, 4) / 4)


def corners(p, u, b, t, s, l):
    """corners that are the same in everything become one"""
    n = len(p)
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2]
    c = np.concatenate([squeeze(l[..., :2]), b], 2).reshape(-1, 4)
    e = squeeze(l[..., 2]).reshape(-1)
    P, U = p.reshape(-1, 3), u.reshape(-1, 2) / METRES
    k = np.concatenate([np.round(P * 2000), np.round(U * 512), np.repeat(tiles, 3)[:, None], np.round(c * 40), np.round(e[:, None] * 40)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], c[first], np.stack([np.repeat(tiles, 3)[first].astype(float), e[first]], 1), one.reshape(n, 3)


def thin(v, u, c, w, t, off, small=None, food=None):
    """small: which triangles belong to something so fine that it would fall flat; there only what lies in one line is joined. food: which belong to food, that keeps its shape better than the rest"""
    a = np.concatenate([c, w[:, 1:]], 1)
    keep = t[:0] if small is None or not small.any() else np.asarray(thinner(v, u * .1, a * .1, t[small], .0015, crumbs=False)).reshape(-1, 3)
    if food is not None and food.any():
        keep = np.concatenate([keep, np.asarray(thinner(v, u * .5, a * [.40, .28, .30, .30, .40], t[food & ~small], min(off, .009), crumbs=False)).reshape(-1, 3)])
        small = small | food
    t = thinner(v, u * .5, a * [.40, .28, .30, .30, .40], t if small is None else t[~small], off, crumbs=False)
    t = np.concatenate([np.asarray(t).reshape(-1, 3), keep])
    t = foods.real(v, t)
    t, v, u, c, w = used(t, v, u, c, w)
    return v, u, c, w, t


def within_reach(b):
    """a basket or a sack is a solid drum. Where something in it is for sale the drum ends just under that, else a hand meets the drum first"""
    out = []
    for o in b.solid:
        o = list(o)
        if o[0] == 'drum':
            m, r, half = np.array(o[1], float), float(o[2]), float(o[3])
            low, top = m[1] - half, m[1] + half
            for k, (a, _) in b.marks.items():
                if k.startswith('ware_') and np.hypot(a[0] - m[0], a[2] - m[2]) < r and low + .05 < a[1] < top + .03:
                    top = min(top, a[1] - .03)
            o[1], o[3] = [round(float(v), 4) for v in (m[0], (low + top) / 2, m[2])], round(float(top - low) / 2, 4)
        out.append(o)
    return out


def make(name, quick, glb):
    t0 = time.time()
    b = rooms.ALL[name]()
    p, u, t, bl, s = b.all()
    raw = len(p)
    p, u, bl, t, s = fine(p, u, bl, t, s, (.60 if quick else .34) if name != 'gear' else .55)
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, 24 if quick else 128, 1 if quick else 3)
    k = t[:, 0] == GLOW
    day = k & (np.array([name == 'gear'] * len(k)) & (np.linalg.norm(p.max(1) - p.min(1), axis=1) > .3))
    l[t[:, 0] == HORN] = (.16, 0, 0)                              # a lantern's horn
    l[day] = (0, .8, 0)                                       # the day behind the cracks of the barn
    if 'embers' in b.marks:
        e = b.marks['embers'][0]
        k = (t[:, 0] == COAL) & (np.linalg.norm(p.mean(1) - e, axis=1) < .36)
        r = np.random.default_rng(5)
        l[k, :, 2] += .25 + 1.1 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .30, 0, 1) * r.uniform(.4, 1.3, (k.sum(), 1))
    full = len(p)
    k = seen(p, b)
    v, uv, c, w, tri = corners(p[k], u[k], bl[k], t[k], s[k], l[k])
    can = k.sum()
    v, uv, c, w, tri = thin(v, uv, c, w, tri, getattr(b, 'off', .009), np.isin(t[k][:, 0], (WOOL, ROPE)) | np.isin(s[k], list(getattr(b, 'fine', ()))), t[k][:, 0] >= FOOD)
    n = np.zeros_like(v) + [0, 1, 0]
    if hasattr(b, 'hang'):                                     # what hangs on strings, and leaves on their way down: in the same piece, but every corner knows which string it hangs on
        v, uv, c, w, tri = hanging(b, p, (v, uv, c, w, tri))
        n = np.zeros_like(v) + [0, 1, 0]
    glb.add(name, v, n, uv, tri, glb.material('room'), colours=c, uv2=w)
    if b.water is not None:                                    # it moves, so it is a piece of its own
        P, U, T, B, S = b.water.all()
        L = light.shine(P, U, T, B, S, b.lamps, b.doors, 24, 1, more=p)
        V, UV, C, W, TR = corners(P, U, B, T, S, L)
        glb.add('Water', V, np.zeros_like(V) + [0, 1, 0], UV, TR, glb.material('water'), colours=C, uv2=W)
    pieces = {'Plank': (parts.plank_part(), 'plank')}              # what turns or goes away once bought, but stands in the same light as all round it
    if name == 'gear':
        pieces |= {'Pile_' + k: (parts.pile_of_bowls(n), 'pile_' + k) for k, n in (('bowls', 3), ('bowls_2', 4))}
    for called, (piece, where) in pieces.items():
        m = rooms.place(b.marks[where][0], np.radians(b.marks[where][1]))
        P, U, T, B, S = piece.all()
        P, U, B, T, S = fine(P, U, B, T, S, .16)
        L = light.shine(P @ m[:3, :3].T + m[:3, 3], U, T, B, S, b.lamps, b.doors, 64, 2, more=p)
        V, UV, C, W, TR = thin(*corners(P, U, B, T, S, L), .002)
        glb.add(called, V, np.zeros_like(V) + [0, 1, 0], UV, TR, glb.material('room'), colours=C, uv2=W)
    print('%-8s %6d made, %6d for the light, %6d ever seen, %6d left, %6d corners, %.0f s' % (name, raw, full, can, len(tri), len(v), time.time() - t0), flush=True)
    return dict(marks={k: [[round(float(x), 4) for x in a], round(d, 2)] for k, (a, d) in b.marks.items()}, solid=within_reach(b), show=b.show, tops=b.tops,
                lamps=[dict(at=[float(x) for x in q.at], power=float(q.power), kind=q.kind) for q in b.lamps],
                inside=[2 * b.w, 2 * b.d], high=b.h['high'], ridge=b.h['ridge'], **(dict(hang=[[round(float(x), 3) for x in q[:4]] + [k] for q, k in zip(b.hang.from_, b.hang.called)]) if hasattr(b, 'hang') else {}))


ONE = 64 ** 3                                                  # number k (from 1 on) of what hangs: k * ONE on top of the three tiles


def hanging(b, room, all_):
    """adds b.hang to the room. b.hang.from_ says for each string where it is tied, how long it is, and how many triangles are its own. Long 0: a falling leaf.
    b.hang.called: what somebody hears who walks into it, see Shops.brushed"""
    parts_ = [all_]
    P, U, T, B, S = b.hang.all()
    L = light.shine(P, U, T, B, S, b.lamps, b.doors, 48, 2, more=room)
    a = 0
    for k, (x, y, z, long, many) in enumerate(b.hang.from_):
        e = slice(a, a + many)
        a += many
        v, u, c, w, tri = corners(P[e], U[e], B[e], T[e], S[e], L[e])
        if long:
            v, u, c, w, tri = thin(v, u, c, w, tri, .005, np.isin(T[e][:, 0], (WOOL, ROPE)))
        w = w.copy()
        w[:, 0] += (k + 1) * ONE
        parts_.append((v, u, c, w, tri))
    base = np.cumsum([0] + [len(q[0]) for q in parts_])
    print('hanging: %d things, %d triangles' % (len(b.hang.from_), sum(len(q[4]) for q in parts_[1:])))
    return [np.concatenate([q[i] for q in parts_]) for i in range(4)] + [np.concatenate([q[4] + o for q, o in zip(parts_, base)])]


def seen(p, b, seed=2):
    """which triangles anybody can ever see, wherever they stand, sit or jump in there: backs of jars, undersides and buried potatoes are not drawn"""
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
    for x in np.arange(-b.w + .22, b.w - .2, .5):
        for z in np.arange(-b.d + .22, b.d - .2, .5):
            for y in (.7, 1.25, 1.62, 2.0):
                e = np.array([x, y, z]) + r.uniform(-.12, .12, 3) * [1, .4, 1]
                inside = any((o[0] == 'box' and np.all(np.abs(e - o[1]) < np.array(o[2]) + .02)) or (o[0] == 'drum' and np.hypot(*(e - o[1])[[0, 2]]) < o[2] and abs(e[1] - o[1][1]) < o[3]) for o in b.solid)
                if not inside:
                    eyes.append(e)
    for q in (b.h['door'], b.h['hatch']):                      # and from the street
        for k in range(14):
            eyes.append(np.array([r.uniform(q[0] - .8, q[1] + .8), r.uniform(1.2, 1.9), b.d + r.uniform(.3, 1.6)]))
    r.shuffle(eyes)
    see = np.linalg.norm(p - np.roll(p, 1, 1), axis=2).max(1) > .24       # big ones stay: a spot here and there says too little about them
    for e in eyes:
        i = np.nonzero(~see & (np.sum((e - m) * f, 1) > 0))[0]
        if not len(i):
            continue
        o = dots[i].reshape(-1, 3)
        q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
        see[i] = (q < 0).reshape(len(i), -1).any(1)
    return see


def part(name, b, glb):
    """a small thing of its own that moves: its light is only the shade it throws on itself, the game adds the lamps"""
    p, u, t, bl, s = b.all()
    f = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    f /= np.linalg.norm(f, axis=1, keepdims=True)
    up = .42 + .40 * f[:, 1] + .12 * f[:, 0]
    l = np.zeros((len(p), 3, 3))
    l[..., 0], l[..., 1] = up[:, None] * .095, up[:, None] * .065
    v, uv, c, w, tri = corners(p, u, bl, t, s, l)
    v, uv, c, w, tri = thin(v, uv, c, w, tri, .002)
    glb.add(name, v, np.zeros_like(v) + [0, 1, 0], uv, tri, glb.material('room'), colours=c, uv2=w)
    print('%-8s %6d triangles' % (name, len(tri)))


if __name__ == '__main__':
    quick = '--quick' in sys.argv
    names = [a for a in sys.argv[1:] if a in rooms.ALL] or list(rooms.ALL)
    for n in names:
        g = Glb()
        j = make(n, quick, g)
        g.save(os.path.join(OUT, n + '.glb'))
        json.dump(j, open(os.path.join(OUT, n + '.json'), 'w'), separators=(',', ':'))
    g = Glb()
    for k in (0, 1):
        q = Bag(3 + k)
        room_butcher.boat(q, (0, 0, 0), (.21, .18)[k], 0, k == 0)
        part('Boat_%d' % k, q, g)
    for k in camp.MINI:
        part('Mini_' + k, camp.mini(k), g)
    g.save(os.path.join(OUT, 'parts.glb'))

"""Builds the inside of the long low house (inside_sleeper.py): shape, light, fewer triangles, out into game/village/sleeper/room.glb and room.json.
    python3 make_sleeper.py [--quick | --weak]          --quick: little light, only for looking at shapes. --weak: only the shapes for weak phones anew. Then godot --import
As in make.py, with two things more: UV2.x also carries a dye (tiles + 262144 * dye), and UV2.y the number of what moves (number + light of the embers)."""
import json
import os
import sys
import time

import numpy as np

import inside_sleeper as R                                     # first: it teaches the shops' tools to dye
import light
import make
from hand import fine
from household import lights, wax
from make import COAL, HORN, squeeze
from sdfkit import Glb
from thin import pieces
from tiles import METRES, NAMES

OUT = os.path.join(R.HERE, '..', '..', 'game', 'village', 'sleeper')
WEAK = 38000                                                   # triangles of the room on a weak phone: the village outside is drawn plainer there while one is in here
GOAL = 107000                                                  # triangles of the room, what moves comes on top


def corners(p, u, b, t, s, l, part=0):
    n = len(p)
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2] + 262144 * t[:, 3]
    c = np.concatenate([squeeze(l[..., :2]), b], 2).reshape(-1, 4)
    e = np.minimum(squeeze(l[..., 2]).reshape(-1), .99)
    P, U = p.reshape(-1, 3), u.reshape(-1, 2) / METRES
    k = np.concatenate([np.round(P * 2000), np.round(U * 512), np.repeat(tiles, 3)[:, None], np.round(c * 40), np.round(e[:, None] * 40)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], c[first], np.stack([np.repeat(tiles, 3)[first].astype(float), e[first] + part], 1), one.reshape(n, 3)


def thin(v, u, c, w, t, off, small, fair=.012):
    a = np.concatenate([c, w[:, 1:]], 1)
    keep = np.asarray(make.thinner(v, u * .1, a * .1, t[small], .0025, crumbs=False)).reshape(-1, 3) if small.any() else t[:0]
    n = w[t[:, 0], 0].astype(int)
    body = (n % 64 == NAMES.index('plaster')) & (n // 262144 == R.DYES.index('clay'))                    # the stove is one thing of four metres, and one stands before it
    if (body & ~small).any():
        keep = np.concatenate([keep, np.asarray(make.thinner(v, u * .1, a * .1, t[body & ~small], .0022)).reshape(-1, 3)])
        small = small | body
    t = make.fairly(v, u * .3, a * [.26, .20, .22, .22, .26], t[~small], off, fair)      # by the length and the thickness of each thing (thin.py)
    t = make.foods.real(v, np.concatenate([np.asarray(t).reshape(-1, 3), keep]))
    t, v, u, c, w = make.used(t, v, u, c, w)
    return v, u, c, w, t


def soften(p, t, l, on, rounds=6):
    """clay takes its light from its neighbours too: where something lies on it, the last corner is black and the next one bright, which would show as teeth"""
    i = np.flatnonzero(on)
    q = p[i].reshape(-1, 3)
    _, at = np.unique(np.round(q * 1000).astype(np.int64), axis=0, return_inverse=True)
    at = at.reshape(-1, 3)
    n = at.max() + 1
    many = np.bincount(at.reshape(-1), minlength=n)[:, None]
    L = np.stack([np.bincount(at.reshape(-1), l[i][..., k].reshape(-1), n) for k in range(3)], 1) / many
    for _ in range(rounds):
        m = L[at].mean(1)
        m = np.stack([np.bincount(at.reshape(-1), np.repeat(m[:, k], 3), n) for k in range(3)], 1) / many
        L = np.maximum(L, m * .93)
    l[i] = np.maximum(l[i], L[at])


FIRED = ('pot', 'glaze', 'buff', 'honeyed', 'copper', 'clay', 'pour')     # what is round because a potter or a smith turned it


def add_room(glb, v, uv, c, w, tri):
    """the room, and once more for weak phones. Jugs, pots and balls of wool are thinned less there than all else: they are round and people look into them. Thinned like a board their rims tear open"""
    n = np.zeros_like(v) + [0, 1, 0]
    glb.add('Room', v, n, uv, tri, glb.material('room'), colours=c, uv2=w)
    v, uv, c, w, n, t = make.welded(v, uv, c, w, n, tri)
    of = pieces(v, t)
    lo = np.full((of.max() + 1, 3), 9e9)
    hi = -lo
    np.minimum.at(lo, np.repeat(of, 3), v[t.reshape(-1)])
    np.maximum.at(hi, np.repeat(of, 3), v[t.reshape(-1)])
    e = np.sort(hi - lo, 1)[of]
    tile = w[t[:, 0], 0].astype(int) % 64
    fired = np.isin(tile, [NAMES.index(k) for k in FIRED]) & (e[:, 2] < .8)
    ball = (tile == NAMES.index('wool')) & (e[:, 2] > .05) & (e[:, 2] < .2) & (e[:, 0] > .6 * e[:, 2])
    a = np.concatenate([c, w[:, 1:]], 1) * [.10, .07, .08, .08, .10]
    straw, bark = tile == NAMES.index('straw'), tile == NAMES.index('bark')                 # overhead in the dark, and logs: nobody looks into them
    fine = [np.asarray(make.fairly(v, uv * .1, a, t[k], .02, f)).reshape(-1, 3) for k, f in ((fired, .04), (ball, .055)) if k.any()]
    fine += [np.asarray(make.thinner(v, uv * .1, a, t[k], f)).reshape(-1, 3) for k, f in ((straw, .09), (bark, .035)) if k.any()]
    fine = np.concatenate(fine)
    rest = fired | ball | straw | bark
    V, U, C, W, N, T, fair = make.rougher(v, uv, c, w, t[~rest], WEAK - len(fine), n)
    f, *more = make.used(fine, v, uv, c, w, n)
    V, U, C, W, N = (np.concatenate(k) for k in zip((V, U, C, W, N), more))
    T = np.concatenate([T, f + len(V) - len(more[0])])
    glb.add('Room_Weak', V, N, U, T, glb.material('room'), colours=C, uv2=W)
    print('Room      %6d for a weak phone, %d of them pots, wool, straw and logs, the rest off by up to %.1f %% of its length' % (len(T), len(fine), fair * 100))


def again():
    """only the shapes for weak phones, made anew from the room as it is: 10 seconds, and not a corner of the fine one changes"""
    import struct
    path = os.path.join(OUT, 'room.glb')
    raw = open(path, 'rb').read()
    n = struct.unpack('<I', raw[12:16])[0]
    j, raw = json.loads(raw[20:20 + n]), raw[28 + n:]
    def read(i):
        a = j['accessors'][i]
        o = j['bufferViews'][a['bufferView']].get('byteOffset', 0) + a.get('byteOffset', 0)
        k = dict(SCALAR=1, VEC2=2, VEC3=3, VEC4=4)[a['type']]
        return np.frombuffer(raw, {5121: np.uint8, 5125: np.uint32, 5126: np.float32}[a['componentType']], a['count'] * k, o).reshape(-1, k)
    glb = Glb(2048)
    for name in ('Room', 'Moves'):
        q = next(m for m in j['meshes'] if m['name'] == name)['primitives'][0]
        v, uv, w, c = (read(q['attributes'][k]) for k in ('POSITION', 'TEXCOORD_0', 'TEXCOORD_1', 'COLOR_0'))
        x = v.astype(float), uv.astype(float), c / 255., w.astype(float), read(q['indices']).reshape(-1, 3).astype(np.int64)
        add_room(glb, *x) if name == 'Room' else make.add(glb, name, *x, 6000)
    R.one.store(glb, 'Lid', glb.material('village'), *R.one.worn(R.OUTSIDE.lid()))
    glb.save(path)


def main(quick):
    t0 = time.time()
    b = R.room()
    b.w, b.d, b.h = R.W, R.D, dict(door=R.DOOR, hatch=R.DOOR)
    moving = R.pieces()
    lies = [(name, *q.all(), m) for name, q, m in moving]
    burns = {name: q for name, q, m in moving}
    shade = np.concatenate([P @ m[:3, :3].T + m[:3, 3] for name, P, U, T, B, S, m in lies if name != 'lamp'])
    p, u, t, bl, s = b.all()
    raw = len(p)
    p, u, bl, t, s = fine(p, u, bl, t, s, .60 if quick else .42)
    rays, bounces = (24, 1) if quick else (128, 3)
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, rays, bounces, more=shade)
    l[t[:, 0] == HORN] = (.16, 0, 0)
    lights.glow(b, p, t, l), wax.glow(p, t, l, b.marks)
    soften(p, t, l, (t[:, 0] == NAMES.index('plaster')) & (t[:, 3] == R.DYES.index('clay')))
    l[(t[:, 0] == NAMES.index('straw')) & (p[..., 1].min(1) > 2.2), :, :2] *= 1.5      # so that one sees the bundles of the roof
    e = b.marks['embers'][0]
    k = (t[:, 0] == COAL) & (np.linalg.norm(p.mean(1) - e, axis=1) < .50) & (p.mean(1)[:, 1] < e[1] + .12)
    g = np.random.default_rng(5)
    l[k, :, 2] += .20 + 1.1 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / .36, 0, 1) * g.uniform(.4, 1.3, (k.sum(), 1))
    k = make.seen(p, b)
    v, uv, c, w, tri = corners(p[k], u[k], bl[k], t[k], s[k], l[k])
    whole = v, uv, c, w, tri
    for fair in (.008, .010, .012, .0145, .0175, .021, .024):         # as fine as fits
        v, uv, c, w, tri = thin(*whole, .008, np.zeros(k.sum(), bool), fair)
        if len(tri) <= GOAL:
            break
    print('things of the room are off by up to %.1f %% of their length' % (fair * 100))
    glb = Glb(2048)
    add_room(glb, v, uv, c, w, tri)
    print('Room   %6d made, %6d for the light, %6d ever seen, %6d left' % (raw, len(p), k.sum(), len(tri)))
    all_, n = [], 0
    W = [P @ m[:3, :3].T + m[:3, 3] for name, P, U, T, B, S, m in lies]
    there = np.split(make.seen(np.concatenate(W + [p]), b)[:sum(map(len, W))], np.cumsum([len(q) for q in W])[:-1])      # nobody sees a sock from within
    for i, (name, P, U, T, B, S, m) in enumerate(lies):
        L = light.shine(P @ m[:3, :3].T + m[:3, 3], U, T, B, S, b.lamps, b.doors, 48 if quick else 96, 1 if quick else 2, more=p)
        L[T[:, 0] == HORN] = (.16, 0, 0)
        lights.glow(burns[name], P, T, L)
        o = there[i]
        whole = corners(P[o], U[o], B[o], T[o], S[o], L[o], i)
        for fair in (.012, .016, .021):
            V, UV, C, Q, TR = thin(*whole, .004, np.zeros(o.sum(), bool), fair)
            if len(TR) < (7000 if name == 'quilts' else 4000):
                break
        all_.append((V, UV, C, Q, TR + n))
        n += len(V)
        print('  %-8s %6d' % (name, len(TR)))
    V, UV, C, Q, TR = (np.concatenate(x) for x in zip(*all_))
    make.add(glb, 'Moves', V, UV, C, Q, TR, 6000)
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
    again() if '--weak' in sys.argv else main('--quick' in sys.argv)

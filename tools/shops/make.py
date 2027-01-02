"""Builds the insides of the village's houses: shape (room_NAME.py), light (light.py), fewer triangles, and out into game/shops/<name>.glb and shops.json.
python make.py [NAME ...] [--quick]      --quick: little light, only for looking at shapes
What a corner carries: COLOR = light of lamps, of the day, how much of the second tile, how much of the third. UV2 = the three tiles (first + 64 *
second + 4096 * third) and the light of embers (on what is for sale: see stock.py). Light is kept as the square root of a quarter of itself, so that dark places have enough steps."""
import json
import multiprocessing
import os
import sys
import time

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, '..', 'art'), os.path.join(HERE, '..', 'art', 'place')]
import camp
import foods
import gloss
import light
import parts
import rooms
import stock
from household import lights, wax
from hand import Bag, fine
from sdfkit import Glb
from thin import fairly, lengths, pieces, thinner, used  # noqa: F401
from tiles import METRES, NAMES

OUT = os.path.join(HERE, '..', '..', 'game', 'shops')
GLOW, COAL, HORN, WOOL, ROPE = (NAMES.index(q) for q in ('glow', 'coal', 'horn', 'wool', 'rope'))
FOOD = [i for i, q in enumerate(NAMES) if q.startswith(('food', 'more'))]     # skins of foods
FAIR, MOST = (.004, .006, .008, .012, .018), 118000                      # how far off a thing may be, as a share of its length: as little as fits into so many triangles
FAR = 14000                                                    # triangles of a full room for whoever still stands in the street
squeeze = lambda x: np.sqrt(np.clip(x, 0, 4) / 4)


def corners(p, u, b, t, s, l):
    """corners that are the same in everything become one"""
    n = len(p)
    tiles = t[:, 0] + 64 * t[:, 1] + 4096 * t[:, 2]
    c = np.concatenate([squeeze(l[..., :2]), b], 2).reshape(-1, 4)
    e = squeeze(l[..., 2]).reshape(-1)
    P, U = p.reshape(-1, 3), u.reshape(-1, 2) / METRES
    k = np.concatenate([np.round(P * 2000), np.round(U * 512), np.repeat(tiles, 3)[:, None]], 1).astype(np.int64)
    _, at = np.unique(k, axis=0, return_inverse=True)           # where faces meet at nearly the same slant they are nearly as light: that is one corner, not two. Else the bake could not join them again
    at, a = at.reshape(-1), np.concatenate([c, e[:, None]], 1)
    m = np.bincount(at)
    lo, hi, mean = np.full((len(m), 5), 9.), np.full((len(m), 5), -9.), np.zeros((len(m), 5))
    np.minimum.at(lo, at, a), np.maximum.at(hi, at, a), np.add.at(mean, at, a)
    near = (hi - lo).max(1) < .16
    a = np.where(near[at][:, None], (mean / m[:, None])[at], a)
    c, e = a[:, :4], a[:, 4]
    k = np.concatenate([k, np.round(a * 40)], 1).astype(np.int64)
    _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
    return P[first], U[first], c[first], np.stack([np.repeat(tiles, 3)[first].astype(float), e[first]], 1), one.reshape(n, 3)


def thin(v, u, c, w, t, off, small=None, food=None, fair=FAIR[1], most=.002):
    """small: which triangles belong to something so fine that it would fall flat; there only what lies in one line is joined. food: which belong to food, that keeps its shape better than the rest"""
    a = np.concatenate([c, w[:, 1:]], 1)
    keep = t[:0] if small is None or not small.any() else np.asarray(thinner(v, u * .1, a * .1, t[small], .0015 * max(1., off / .013), crumbs=False)).reshape(-1, 3)
    if food is not None and food.any():
        keep = np.concatenate([keep, fairly(v, u * .5, a * [.40, .28, .30, .30, .40], t[food & ~small], min(off, .009), min(fair, .008 if most < .003 else fair), most=most)])
        small = small | food
    metal, on = gloss.keen(v, u * .5, a * [.40, .28, .30, .30, .40], w, t, off, small)
    keep, small = np.concatenate([keep, metal]), on if small is None else small | on
    t = fairly(v, u * .5, a * [.40, .28, .30, .30, .40], t if small is None else t[~small], off, fair)
    t = np.concatenate([np.asarray(t).reshape(-1, 3), keep])
    t = foods.real(v, t)
    t, v, u, c, w = used(t, v, u, c, w)
    return v, u, c, w, t


def welded(v, uv, c, w, n, tri):
    """corners at one place with one piece of photo become one, their light is averaged: a hard step in the light would else keep an edge nobody sees"""
    k = np.concatenate([np.round(v * 1000), np.round(uv * 256), w[:, :1]], 1).astype(np.int64)
    _, first, at = np.unique(k, axis=0, return_index=True, return_inverse=True)
    at = at.reshape(-1)
    many = np.bincount(at)
    mean = lambda x: np.stack([np.bincount(at, x[:, i]) / many for i in range(x.shape[1])], 1)
    t = at[np.asarray(tri).reshape(-1, 3)]
    return mean(v), mean(uv), mean(c), mean(w), None if n is None else n[first], t[(t[:, 0] != t[:, 1]) & (t[:, 1] != t[:, 2]) & (t[:, 0] != t[:, 2])]


def lanterns(v, t, tile):
    """which triangles belong to a lantern: its horn and every small thing at it. Thinned like the rest its bars sink into the horn, and what still looks out are two dark specks like eyes"""
    of = pieces(v, t)
    lo, hi = np.full((of.max() + 1, 3), 1e9), np.full((of.max() + 1, 3), -1e9)
    p = v[t]
    np.minimum.at(lo, of, p.min(1)), np.maximum.at(hi, of, p.max(1))
    size, mid = (hi - lo).max(1), (lo + hi) / 2
    horn = np.zeros(len(lo), bool)
    horn[of[tile[t[:, 0]] == HORN]] = True
    on = np.zeros(len(lo), bool)
    for k in np.nonzero(horn & (size < .6))[0]:
        on |= (size < .5) & ((mid > lo[k] - .05) & (mid < hi[k] + .05)).all(1)
    return on[of]


def turned(v, t):
    """which triangles belong to something turned on a wheel or coopered: a jar, a bowl, a tub, a small barrel. As broad as it is deep, not flat, and where one looks: not on the floor, not in the loft. With its ears and its cloth"""
    of = pieces(v, t)
    lo, hi = np.full((of.max() + 1, 3), 1e9), np.full((of.max() + 1, 3), -1e9)
    p = v[t]
    np.minimum.at(lo, of, p.min(1)), np.maximum.at(hi, of, p.max(1))
    x, y, z = (hi - lo).T
    round_ = (x > .07) & (x < .55) & (np.abs(x - z) < .18 * np.maximum(x, z)) & (y > .02) & (y < 3 * x) & (np.bincount(of) > 40) & (lo[:, 1] > .5) & (lo[:, 1] < 2.1)
    small, mid = np.maximum(np.maximum(x, y), z) < .26, (lo + hi) / 2
    on = np.zeros(len(x), bool)
    for k in np.nonzero(round_)[0]:
        on |= small & ((mid > lo[k] - .035) & (mid < hi[k] + .035)).all(1) & (y < 1.2 * y[k])
    return (round_ | on)[of]


def rougher(v, uv, c, w, tri, goal, n=None, jars=None):
    """the same things in the same places with at most `goal` triangles, for whoever sees them from the street or on a weak phone: (corners, photo, colours, tiles, bends, triangles, how much things are off).
    jars: how much of its size anything turned on a wheel may be off at most, if that is to stay rounder than the rest.
    First every thing by its own size, so a jug stays a jug; then big things lose what is less than a finger's width. Never all alike with one big number: that tears gaps between boards"""
    v, uv, c, w, n, t = welded(v, uv, c, w, n, tri)
    a = np.concatenate([c, w[:, 1:]], 1) * [.10, .07, .08, .08, .10]
    fair, keep = 0, t[:0]
    for fair, off, crumbs, last in ((.03, .02, .03, 0), (.045, .03, .035, 0), (.065, .04, .045, .008), (.065, .04, .045, .012), (.065, .04, .045, .016), (.08, .05, .06, .021), (.10, .06, .08, .028), (.12, .08, .10, .038), (.16, .10, .13, .05), (.20, .12, .18, .07)):
        if len(t) <= goal:
            break
        t = t[lengths(v, t) > crumbs]
        if jars:
            if not len(keep):
                h = lanterns(v, t, np.round(w[:, 0]).astype(int) % 64)
                keep, t = np.asarray(fairly(v, uv * .1, a, t[h], .0015, jars, least=.0004)).reshape(-1, 3), t[~h]
                j = turned(v, t)
                keep, t = np.concatenate([keep, np.asarray(fairly(v, uv * .1, a, t[j], .012, jars, thick=False)).reshape(-1, 3)]), t[~j]
                goal -= len(keep)
        t = np.asarray(fairly(v, uv * .1, a, t, off, fair)).reshape(-1, 3)
        if last and len(t) > goal:
            t = np.asarray(fairly(v, uv * .1, a, t, last, .5, least=last * .6, thick=False)).reshape(-1, 3)
    t, v, uv, c, w, n = used(np.concatenate([t, keep]), v, uv, c, w, n)
    return v, uv, c, w, n, t, fair


def add(glb, name, v, uv, c, w, tri, goal=22000, n=None, jars=None, weak=None):
    """a room's shape, and once more as NAME_Weak for weak phones, with at most `goal` triangles: the same things in the same places, only rougher. The game asks Village.shape(model, NAME) for the one it needs"""
    n = np.zeros_like(v) + [0, 1, 0] if n is None else n
    glb.add(name, v, n, uv, tri, glb.material('room'), colours=c, uv2=w)
    if weak is not None:                                       # built a second time from simpler shapes that are all whole: plain.py
        v, uv, c, w, tri, n = weak
        if len(tri) <= goal:
            glb.add(name + '_Weak', v, n, uv, tri, glb.material('room'), colours=c, uv2=w)
            return
    if len(tri) <= goal * 1.1:
        return
    v, uv, c, w, n, t, fair = rougher(v, uv, c, w, tri, goal, n, jars)
    glb.add(name + '_Weak', v, n, uv, t, glb.material('room'), colours=c, uv2=w)
    print('%-8s %6d for a weak phone, things off by up to %.1f %% of their length' % (name, len(t), fair * 100))


def from_afar(v, tri, b):
    """which triangles can be seen through the openings from the street"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    r = np.random.default_rng(6)
    p = v[tri]
    sc = rtcs.EmbreeScene()
    TriangleMesh(sc, p.astype(np.float32))
    m = p.mean(1)
    dots = np.stack([m] + [m * .3 + p[:, k] * .7 for k in range(3)], 1)
    ok = np.zeros(len(p), bool)
    holes = [b.h['door'], b.h['hatch']] + ([b.h['loft']] if 'loft' in b.h else [])
    for k in range(90):
        e = np.array([r.uniform(-1, 1) * 16, r.uniform(.5, 3.5), b.d + r.uniform(4.0, 22.)])
        i = np.nonzero(~ok)[0]
        o = dots[i].reshape(-1, 3)
        t = (b.d + .1 - o[:, 2]) / (e[2] - o[:, 2])
        x, y = o[:, 0] + (e[0] - o[:, 0]) * t, o[:, 1] + (e[1] - o[:, 1]) * t
        see = np.zeros(len(o), bool)
        for h in holes:
            see |= (x > h[0] - .1) & (x < h[1] + .1) & (y > h[2] - .1) & (y < h[3] + .1)
        j = np.nonzero(see)[0]
        if len(j):
            d = e - o[j]
            hit = np.asarray(sc.run((o[j] + d * .003).astype(np.float32), d.astype(np.float32), dists=np.full(len(j), .99, np.float32), query='OCCLUDED'))
            see[j] = hit < 0
        ok[i] = see.reshape(len(i), -1).any(1)
    return ok


def pieces_of(v, tri):
    """which piece each corner belongs to"""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    e = np.concatenate([tri[:, :2], tri[:, 1:]])
    return connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (len(v), len(v))), directed=False)[1]


def by_size(v, tri):
    """how long the piece is that each triangle belongs to"""
    of = pieces_of(v, tri)
    lo, hi = np.full((of.max() + 1, 3), 1e9), np.full((of.max() + 1, 3), -1e9)
    np.minimum.at(lo, of, v), np.maximum.at(hi, of, v)
    return (hi - lo).max(1)[of[tri[:, 0]]]


def by_reach(v, tri, grain):
    """how rough each triangle may become: what hangs or stands out of reach is seen from further away. grain: [(from this height on, metres), ...]"""
    of = pieces_of(v, tri)
    high = (np.bincount(of, v[:, 1]) / np.maximum(np.bincount(of), 1))[of[tri[:, 0]]]
    out = np.full(len(tri), grain[0][1])
    for y, off in grain[1:]:
        out[high > y] = off
    return out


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
    swung = b.swung.all() if getattr(b, 'swung', None) else None      # it moves, so it is a piece of its own; but it throws its shade into the room
    whole, k = p, seen(p, b)                                    # only what somebody can see gets light and corners. The rest throws its shade. Asked of whole triangles: a board seen in shreds could not be put together again
    can, hidden = k.sum(), p[~k]
    p, u, bl, t, s = fine(p[k], u[k], bl[k], t[k], s[k], (.60 if quick else .34) if name != 'gear' else .42)
    full = len(p)
    l = light.shine(p, u, t, bl, s, b.lamps, b.doors, 24 if quick else 128, 1 if quick else 3, more=np.concatenate([hidden, swung[0]]) if swung else hidden)
    lit = stock.light_up(b, (p, u, t, bl, s, l), hidden, 24 if quick else 128, 1 if quick else 3) if getattr(b, 'goods', None) else None      # what is for sale lies there piece by piece
    l = lit[0] if lit else l
    if hasattr(b, 'dim'):                                      # a room may darken what its paint makes too loud
        l *= np.stack([b.dim(p[:, k], t[:, 0]) for k in range(3)], 1)[..., None] ** 2
    k = t[:, 0] == GLOW
    day = k & (np.array([name == 'gear'] * len(k)) & (np.linalg.norm(p.max(1) - p.min(1), axis=1) > .3))
    l[t[:, 0] == HORN] = (.16, 0, 0)                              # a lantern's horn
    l = lights.glow(b, p, t, l)                                 # and what burns behind it
    l = wax.glow(p, t, l, b.marks)
    l[day] = (0, .8, 0)                                       # the day behind the cracks of the barn
    if 'embers' in b.marks:
        e = b.marks['embers'][0]
        k = (t[:, 0] == COAL) & (np.linalg.norm(p.mean(1) - e, axis=1) < getattr(b, 'bed', .36))
        r = np.random.default_rng(5)
        l[k, :, 2] += .25 + 1.1 * np.clip(1 - np.hypot(p[k][..., 0] - e[0], p[k][..., 2] - e[2]) / (getattr(b, 'bed', .36) * .84), 0, 1) * r.uniform(.4, 1.3, (k.sum(), 1))
    shelves = None
    if lit:
        if hasattr(b, 'dim'):
            P, T = b.goods.all()[0], b.goods.all()[2]
            lit[3][:] *= np.stack([b.dim(P[:, k], T[:, 0]) for k in range(3)], 1)[..., None] ** 2
        fine_ = set(getattr(b, 'fine', ())) | set(getattr(Bag, 'fine', ()))
        stays, shelves = stock.put(b, (p, u, t, bl, s), (l, *lit[1:]), lambda v, uv, c, w, tri, on: thin(v, uv, c, w, tri, .009, np.isin(t[on][:, 0], (WOOL, ROPE)) | np.isin(s[on], list(fine_)), None, .009))
        p, u, bl, t, s, l = (x[stays] for x in (p, u, bl, t, s, l))
    v, uv, c, w, tri = corners(p, u, bl, t, s, l)
    small = np.isin(t[:, 0], (WOOL, ROPE)) | np.isin(s, list(set(getattr(b, 'fine', ())) | set(getattr(Bag, 'fine', ()))))
    food = np.isin(t[:, 0], FOOD)
    all_, off = (v, uv, c, w, tri), by_reach(v, tri, b.grain) if getattr(b, 'grain', None) else np.full(len(tri), getattr(b, 'off', .009))
    spared = np.isin(s, list(getattr(b, 'spared', ())))         # single leaves: simplified they become scraps or nothing at all
    most = b.h.get('most', MOST) - (len(shelves[4]) if shelves else 0)
    if swung:                                                  # what swings counts too, and the room gets what is left
        P, U, T, B, S = swung
        L = light.shine(P, U, T, B, S, b.lamps, b.doors, 24 if quick else 96, 1 if quick else 2, more=whole)
        q = seen(P, b)
        meats = np.isin(T[q][:, 0], FOOD)
        V_, UV_, C_, W_, TR_ = thin(*corners(P[q], U[q], B[q], T[q], S[q], L[q]), .006, ~meats, meats, .018, .0045)
        most -= len(TR_)
    for fair in b.h.get('fair', FAIR):
        bits, at = [], 0
        if spared.any():
            T_, *more = used(tri[spared], *all_[:4])
            bits.append([*more, T_])
        for o in np.unique(off):
            q = (off == o) & ~spared
            bits.append(thin(*all_[:4], tri[q], o, small[q], food[q], fair))
        for q in bits:
            q[4][:] += at
            at += len(q[0])
        v, uv, c, w = (np.concatenate([q[i] for q in bits]) for i in range(4))
        left = np.concatenate([q[4] for q in bits])
        if len(left) <= most:
            break
    tri = left
    print('%-8s nothing is off by more than %.1f %% of its length' % (name, fair * 100))
    v, uv, c, w, tri, n = gloss.bends(v, uv, c, w, tri)          # metal knows how it is bent, so it shines like something round
    if hasattr(b, 'hang'):                                     # what hangs on strings, and leaves on their way down: in the same piece, but every corner knows which string it hangs on
        v, uv, c, w, tri = hanging(b, whole, (v, uv, c, w, tri))
        n = np.concatenate([n, np.zeros_like(v[len(n):]) + [0, 1, 0]])
    weak = None
    if shelves and not getattr(b, 'plain', False):             # for the phone the room is thinned as always, and every piece of the goods for itself
        few = stock.fewer(shelves)
        *q, _ = rougher(v, uv, c, w, tri, b.h.get('weak', 22000) - len(few[4]), n, b.h.get('jars'))
        weak = (*stock.join([(*q[:4], q[5]), few]), np.concatenate([q[4], np.zeros_like(few[0]) + [0, 1, 0]]))
        print('%-8s %6d for a weak phone, %d of them for sale' % (name, len(weak[4]), len(few[4])))
    if shelves:                                                # in the same piece too
        v, uv, c, w, tri = stock.join([(v, uv, c, w, tri), shelves])
        n = np.concatenate([n, np.zeros_like(v[len(n):]) + [0, 1, 0]])
    if getattr(b, 'plain', False):
        import plain
        weak = plain.room(name, quick, like=stock.told(b) if shelves else None)
    add(glb, name, v, uv, c, w, tri, b.h.get('weak', 22000), n, b.h.get('jars'), weak)
    near = [stock.still((v, uv, c, w, tri)) if shelves else (v, uv, c, w, tri)]
    if swung:
        add(glb, 'Swung', V_, UV_, C_, W_, TR_, b.h.get('weak_swung', 8000))
        print('         %6d left of what swings' % len(TR_))
    loose(b, glb, whole, b.lamps, b.doors, 24 if quick else 64)
    if b.water is not None:                                    # it moves, so it is a piece of its own
        P, U, T, B, S = b.water.all()
        L = light.shine(P, U, T, B, S, b.lamps, b.doors, 24, 1, more=whole)
        V, UV, C, W, TR = corners(P, U, B, T, S, L)
        glb.add('Water', V, np.zeros_like(V) + [0, 1, 0], UV, TR, glb.material('water'), colours=C, uv2=W)
    pieces = {'Plank': (parts.plank_part(), 'plank')}              # what turns or goes away once bought, but stands in the same light as all round it
    if name == 'gear':
        pieces |= b.pieces | {'Pile_' + k: (parts.pile_of_bowls(n), 'pile_' + k) for k, n in (('bowls', 3), ('bowls_2', 4))}
    for called, (piece, where) in pieces.items():
        m = rooms.place(b.marks[where][0], np.radians(b.marks[where][1]))
        P, U, T, B, S = piece.all()
        P, U, B, T, S = fine(P, U, B, T, S, .16)
        L = light.shine(P @ m[:3, :3].T + m[:3, 3], U, T, B, S, b.lamps, b.doors, 64, 2, more=whole)
        V, UV, C, W, TR, N = gloss.bends(*thin(*corners(P, U, B, T, S, L), .002))
        glb.add(called, V, N, UV, TR, glb.material('room'), colours=C, uv2=W)
        if called.startswith(('Swing', 'Bellows', 'Pedal')):
            near.append((V @ m[:3, :3].T + m[:3, 3], UV, C, W, TR))
    if getattr(b, 'far', None) or len(tri) > 40000:                # from the street the room is a plainer one, everything in one piece, see FAR in shops.gd
        at = np.cumsum([0] + [len(q[0]) for q in near])
        V, UV, C, W = (np.concatenate([q[i] for q in near]) for i in range(4))
        TR = np.concatenate([q[4] + o for q, o in zip(near, at)])
        TR = TR[from_afar(V, TR, b)]
        V, UV, C, W, _, TR, _ = rougher(V, UV, C, W, TR[by_size(V, TR) > .16], FAR)
        glb.add('Far', V, np.zeros_like(V) + [0, 1, 0], UV, TR, glb.material('room'), colours=C, uv2=W)
        print('%-8s %6d of them from the street' % (name, len(TR)))
    print('%-8s %6d made, %6d ever seen, %6d for the light, %6d left, %6d corners, %.0f s' % (name, raw, can, full, len(tri), len(v), time.time() - t0), flush=True)
    return dict(marks={k: [[round(float(x), 4) for x in a], round(d, 2)] for k, (a, d) in b.marks.items()}, solid=within_reach(b), hooks=getattr(b, 'hooks', []), show=b.show, tops=b.tops,
                lamps=[dict(at=[float(x) for x in q.at], power=float(q.power), kind=q.kind) for q in b.lamps],
                inside=[2 * b.w, 2 * b.d], high=b.h['high'], ridge=b.h['ridge'], **getattr(b, 'extra', {}), **(dict(stock=stock.told(b)) if shelves else {}), **(dict(hang=[[round(float(x), 3) for x in q[:4]] + [k] for q, k in zip(b.hang.from_, b.hang.called)]) if hasattr(b, 'hang') else {}))


def loose(b, glb, room, lamps, doors, rays, called='Loose'):
    """stalks of hay and straw: a piece of its own without ink, game/shops/loose.gd hangs it into the room"""
    if b.loose is None or not b.loose.size():
        return
    P, U, T, B, S = b.loose.all()
    L = light.shine(P, U, T, B * 0, S, lamps, doors, rays, 1, more=room)
    M = light.shine(P[:, ::-1], U, T, B * 0, S, lamps, doors, rays, 1, more=room)[:, ::-1]      # a stalk is lit from behind too
    L = np.maximum(L, M) * .75 + (L + M) * .125
    V, UV, C, W, TR = corners(P, U, B, T, S, L)
    glb.add(called, V, np.zeros_like(V) + [0, 1, 0], UV, TR, glb.material('room'), colours=C, uv2=W)
    print('         %6d loose stalks\' triangles' % len(TR))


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
        if long:                                               # a falling leaf stays whole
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
    for x in np.arange(-b.w + .22, b.w - .2, getattr(b, 'eyes', .5)):
        for z in np.arange(-b.d + .22, b.d - .2, getattr(b, 'eyes', .5)):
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
    global _look
    n = len(p)

    def _look(part):
        got = see[part]
        for e in eyes:
            i = part[np.nonzero(~got & (np.sum((e - m[part]) * f[part], 1) > 0))[0]]
            if len(i):
                o = dots[i].reshape(-1, 3)
                q = np.asarray(sc.run(o.astype(np.float32), (e - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
                got[np.searchsorted(part, i)] = (q < 0).reshape(len(i), -1).any(1)
        return got
    with multiprocessing.get_context('fork').Pool() as pool:   # as many at once as the machine has cores, each looks for its own share of the triangles
        cut = np.array_split(np.arange(n), 64)
        for part, got in zip(cut, pool.imap(_look, cut)):
            see[part] = got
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
        g = Glb(2048)
        j = make(n, quick, g)
        g.save(os.path.join(OUT, n + '.glb'))
        json.dump(j, open(os.path.join(OUT, n + '.json'), 'w'), separators=(',', ':'))
    g = Glb(2048)
    for k in camp.MINI:
        part('Mini_' + k, camp.mini(k), g)
    g.save(os.path.join(OUT, 'parts.glb'))

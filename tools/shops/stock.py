"""What a shop sells lies on its shelves piece by piece, and every piece can go: the game shows the first so many of a place (left() in game/shops/shops.gd). A room asks for it with `b.stocked = True`:
then every b.pile() is stock, and pots are laid there with stock.sell(). Nothing else changes for a room that doesn't ask.

    b.stocked = True                                          in build(), before anything is sold
    b.pile('tomato', ...)                                     a heap as always. Its place is called tomato, a second one ware='tomato_2'
    stock.sell(b, 'oil', 'oil_cruet', place((x, y, z), turn))    one pot more at the place 'oil'. What is laid first is taken last

All pieces are in the same mesh as the room, so they cost no draw. Each corner says on UV2.y whose it is: (place + 1) * 64 + rank, and behind the point how much of its light is left while
everything lies on it (.98: all). COLOR has the light it gets once it is the topmost. So a heap that gets lower never shows a dark hole. What holds the goods (the crate's boards, the straw in it, the basket)
has the rank 63: it never goes, and it too gets lighter the emptier it is.
<name>.json gets "stock": {place: [12 numbers of a Transform3D, ...]}, in the order of the ranks: how the real thing would lie there."""
import numpy as np

import foods
import light
from hand import Bag
from tiles import NAMES

MOST, BED = 63, 63                                             # so many pieces a place may have, and the rank of what holds them
GRAIN = {'lentil_sack': 'lentils', 'pea_sack': 'peas', 'flour_sack': 'flour', 'chickpea_sack': 'chickpeas'}      # a small open sack of it, as large as the one that stands on the cart's tail (pantry/part.gd)
LOTS = dict(potato=4, tomato=4, beetroot=4, cucumber=4, carrot=4, onion=3, spinach=3, parsley=3, lemon=5, garlic=5, pepper=6, chili=6, mushroom=9, egg=6)      # so many are a kilo or a bunch in the market (evening/worth.gd): no heap has half of one
_told = lambda m: [round(float(x), 4) for x in m[:3].T.reshape(-1)]


def shelf(b):
    if getattr(b, 'goods', None) is None:
        b.goods = Bag(91)
        b.goods.from_ = []                                     # (place, kind, its triangles, 4 x 4) of every piece
    return b.goods


def sell(b, place, kind, m, near=True):
    """one piece more at this place. kind: foods.FOODS or GRAIN, m: 4 x 4, how the thing stands in the room. near: see foods.model"""
    g = shelf(b)
    n = len(g.p)
    if kind in GRAIN:
        from household import crocks
        i, q = len(g.from_), Bag(5 + len(g.from_))
        fold = lambda A, H: 1 + .035 * np.sin(A * 2 + i) + .022 * np.sin(A * 5 + i * 2) * (H > .08)
        prof = [(.088, 0), (.103, .024), (.104, .075), (.100, .138), (.107, .154), (.106, .172), (.098, .186), (.084, .172)]      # the same as the real one (Rice_Sack in dolma/kit.glb)
        crocks.turned(q, prof, (0, 0, 0), 'bags', (12 if crocks.N > 12 else 7), 2., turn=0., shape=fold, wob=0)
        up = np.cumsum([0] + [np.hypot(x1 - x0, y1 - y0) for (x0, y0), (x1, y1) in zip(prof, prof[1:])])
        for p, u in zip(q.p, q.u):                             # once round it and back again, so there is no seam, and on its own quarter of the page
            x = np.abs(np.arctan2(p[..., 2], p[..., 0])) / np.pi
            k = u[..., 1] - q.u[0][..., 1].max()               # how far it is from the bottom, along the cloth
            y = np.clip(-k / (up[-1] * 2.), 0, 1)
            e, quarter = .02, list(GRAIN).index(kind)
            u[..., 0], u[..., 1] = (quarter % 2 + e + x * (1 - 2 * e)), (quarter // 2 + e + y * (1 - 2 * e))
        a = np.linspace(0, 2 * np.pi, (12 if crocks.N > 12 else 7) + 1)
        ring = np.stack([np.cos(a) * .088, 0 * a + .168, -np.sin(a) * .088], 1)
        P = np.array([[x, y, (0, .178, 0)] for x, y in zip(ring, ring[1:])])
        q.tris(P, P[:, :, [0, 2]] * crocks.GRAIN.get(GRAIN[kind], 5.) + i * .37, GRAIN[kind], q.group())
        g.take(q, m)
    else:
        foods.into(g, kind, m, near)
    if kind == 'honey_pot':                                    # closed with a cloth
        foods.into(g, 'cloth', m, near)
    if kind == 'charcoal':
        foods.into(g, 'coal_lumps', m, near)
    g.from_.append((place, kind, sum(len(p) for p in g.p[n:]), np.array(m, float)))


def seen(b, rest, many=90):
    """throws away what nobody ever sees of a piece, not even once all that lies on it is gone: its underside, its back to the wall. rest: the triangles of the room"""
    from embreex import rtcore_scene as rtcs
    from embreex.mesh_construction import TriangleMesh
    g, r = b.goods, np.random.default_rng(4)
    P = np.concatenate(g.p)
    of = np.repeat(np.arange(len(g.from_)), [q[2] for q in g.from_])
    rank = np.zeros(len(g.from_), int)
    for q in places(b).values():
        rank[q] = np.arange(len(q))
    eyes = list(getattr(b, 'eyes', []))                        # from where one looks at it: in a room from anywhere
    while len(eyes) < many * 3:
        e = np.array([r.uniform(-b.w + .2, b.w - .2), r.choice([.75, 1.2, 1.62, 1.62, 2.0]), r.uniform(-b.d + .2, b.d - .2)])
        if not any((o[0] == 'box' and np.all(np.abs(e - o[1]) < np.array(o[2]) + .02)) or (o[0] == 'drum' and np.hypot(*(e - o[1])[[0, 2]]) < o[2] and abs(e[1] - o[1][1]) < o[3]) for o in b.solid):
            eyes.append(e)
    eyes = np.array(eyes)
    f = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    f /= np.maximum(np.linalg.norm(f, axis=1, keepdims=True), 1e-9)
    mid = P.mean(1)
    dots = np.stack([mid] + [mid + (P[:, k] - mid) * .8 for k in range(3)], 1) + f[:, None] * .0015
    see = np.zeros(len(P), bool)
    for k in range(rank.max() + 1):
        me = np.nonzero(rank[of] == k)[0]
        sc = rtcs.EmbreeScene()
        TriangleMesh(sc, np.concatenate([rest, P[rank[of] <= k]]).astype(np.float32))
        d = np.linalg.norm(eyes[None] - mid[me][:, None], axis=2)
        d += (d < .25) * 9
        close = np.argsort(d, 1)[:, :many]                     # from where one stands before it
        for j in range(many):
            i = np.nonzero(~see[me])[0]
            e = eyes[close[i, j]]
            i, e = (x[np.sum((e - mid[me[i]]) * f[me[i]], 1) > 0] for x in (i, e))
            if len(i):
                o = dots[me[i]].reshape(-1, 3)
                q = np.asarray(sc.run(o.astype(np.float32), (np.repeat(e, 4, 0) - o).astype(np.float32), dists=np.full(len(o), .999, np.float32), query='OCCLUDED'))
                see[me[i]] = (q < 0).reshape(-1, 4).any(1)
    print('stock: %d of %d triangles are ever seen' % (see.sum(), len(see)))
    n = np.bincount(of[see], minlength=len(g.from_))
    at = np.cumsum([0] + [len(x) for x in g.p])
    g.p, g.u, g.t, g.b, g.s = ([x[see[a:z]] for x, a, z in zip(y, at, at[1:])] for y in (g.p, g.u, g.t, g.b, g.s))
    g.from_ = [(*q[:2], int(k), q[3]) for q, k in zip(g.from_, n)]


def places(b):
    """place -> its pieces in the order of their ranks, as numbers in goods.from_"""
    out = {}
    for i, q in enumerate(b.goods.from_):
        out.setdefault(q[0], []).append(i)
    for k, q in out.items():
        assert len(q) <= MOST, '%s: %d pieces' % (k, len(q))
    return out


def order(kind, at):
    """pieces of a fallen heap, [x, y, z, quaternion] each, so that whoever takes them from the last to the first never takes one that others lie on"""
    from scipy.spatial import cKDTree
    from scipy.spatial.transform import Rotation
    v, _, t, _ = foods.model(kind, True)
    e = np.concatenate([v, v[t].mean(1), (v[t] + v[t[:, [1, 2, 0]]]).reshape(-1, 3) / 2])
    P = [e @ Rotation.from_quat(q[3:]).as_matrix().T + q[:3] for q in at]
    n, mid = len(at), np.array([p.mean(0) for p in P])
    size = float(np.median(np.ptp(v, axis=0)))
    on = np.zeros((n, n), bool)                                # on[i, j]: j lies on i. Straight under some place of j is i, close by
    trees = [cKDTree(p[:, [0, 2]]) for p in P]
    for i in range(n):
        for j in range(n):
            if i == j or np.linalg.norm(mid[i] - mid[j]) > np.linalg.norm(np.ptp(v, axis=0)) + .02:
                continue
            d, k = trees[i].query(P[j][:, [0, 2]], distance_upper_bound=.008)
            ok = np.isfinite(d)
            gap = P[j][ok, 1] - P[i][k[ok], 1]
            on[i, j] = ((gap > -.004) & (gap < .012 + .10 * size)).sum() >= 2
    on &= ~(on.T & (mid[:, None, 1] > mid[None, :, 1]))        # two that lean on each other: the lower one holds
    left, out = list(range(n)), []
    while left:
        free = [i for i in left if not on[i, left].any()] or left
        top = max(free, key=lambda i: mid[i, 1])
        left.remove(top)
        out.append(top)
    return [at[i] for i in out[::-1]]


def _bright(l):
    return l[..., 0] + l[..., 1] + 1e-4


def light_up(b, room, hidden, rays, bounces):
    """room: (p, u, t, bl, s, l) with the light of the empty shop. Returns (light of the room, which of its triangles hold goods: -1 or the place, how much of their light is left when it is full (n, 3),
    light of the goods (n, 3, 3), how much of it is left when others lie on them (n, 3))"""
    from thin import pieces
    p, u, t, bl, s, l0 = room
    everything = b.goods.all()[0]                              # it still throws its whole shade
    seen(b, np.concatenate([p, hidden]))
    P, U, T, B, S = b.goods.all()
    many = [q[2] for q in b.goods.from_]
    of = np.repeat(np.arange(len(many)), many)                 # triangle -> piece
    at = places(b)
    names = list(at)
    rank, where = np.zeros(len(many), int), np.zeros(len(many), int)
    for k, q in enumerate(at.values()):
        rank[q], where[q] = np.arange(len(q)), k
    l1 = light.shine(p, u, t, bl, s, b.lamps, b.doors, rays, bounces, more=np.concatenate([hidden, everything]))
    left = np.clip(_bright(l1) / _bright(l0), .10, 1)
    # the boards, the straw and the willow right under the goods: whole things of less than a big step that lose much of their light
    key = np.round(p.reshape(-1, 3) * 4000).astype(np.int64)
    _, one = np.unique(key, axis=0, return_inverse=True)
    tri = one.reshape(-1, 3)
    V = np.zeros((tri.max() + 1, 3))
    V[one.reshape(-1)] = p.reshape(-1, 3)
    thing = pieces(V, tri)
    n = thing.max() + 1
    lo, hi = np.full((n, 3), 1e9), np.full((n, 3), -1e9)
    np.minimum.at(lo, thing, p.min(1)), np.maximum.at(hi, thing, p.max(1))
    dark = np.full(n, 1.)
    np.minimum.at(dark, thing, left.mean(1))
    from scipy.spatial import cKDTree
    c = P.mean(1)
    near, who = cKDTree(c).query(p.mean(1), distance_upper_bound=.30)
    who = np.where(np.isfinite(near), where[of[np.minimum(who, len(c) - 1)]], -1)
    close = np.full(n, 9.)
    np.minimum.at(close, thing, near)
    holds = (dark < .72) & (np.linalg.norm(hi - lo, axis=1) < 1.75) & (close < .16)
    votes = np.zeros((n, len(names)))
    ok = who >= 0
    np.add.at(votes, (thing[ok], who[ok]), (1 - left.mean(1))[ok] + .01)
    bed = np.where(holds, votes.argmax(1), -1)[thing]
    l = np.where((bed >= 0)[:, None, None], l0, np.sqrt(np.maximum(l0 * l1, 0)))
    # the goods: each once with everything there, once with only what is taken after it
    throw = lambda q, k: q.mean(1) * light.gives(k)[:, None]
    dark_room, bright_room, back = throw(l1, t), throw(l0, t), np.zeros((len(hidden), 3))
    full = light.shine(P, U, T, B, S, b.lamps, b.doors, rays, bounces, more=np.concatenate([p, hidden]), known=np.concatenate([dark_room, back]))
    bare = np.zeros_like(full)
    for k in range(rank.max() + 1):
        me, under = rank[of] == k, rank[of] < k
        bare[me] = light.shine(P[me], U[me], T[me], B[me], S[me], b.lamps, b.doors, rays, 1, more=np.concatenate([p, hidden, P[under]]), known=np.concatenate([bright_room, back, throw(bare[under], T[under])]))
    return l, bed, left, bare, np.clip(_bright(full) / _bright(bare), .10, 1)


def put(b, room, lit, fewer=None):
    """(the room without what holds goods: which triangles stay, and the finished piece (v, uv, c, w, tri) of everything that is sold and what holds it). fewer: how those boards get fewer triangles"""
    from make import corners
    p, u, t, bl, s = room[:5]
    l, bed, left, bare, much = lit
    P, U, T, B, S = b.goods.all()
    out, a = [], 0
    with_ = lambda l, k: np.concatenate([l[..., :2], (4 * k ** 2)[..., None]], 2)      # corners() keeps the root of a quarter of it
    num = {}
    at, first = list(places(b)), getattr(b, 'first', 0)          # first: what stands outside counts from there on, so that it never has the number of something inside
    for i, (place, kind, many, m) in enumerate(b.goods.from_):
        e = slice(a, a + many)
        a += many
        v, uv, c, w, tri = corners(P[e], U[e], B[e], T[e], S[e], with_(bare[e], much[e]))
        r = num[place] = num.get(place, -1) + 1
        w = w.copy()
        w[:, 1] = (first + at.index(place) + 1) * 64 + r + .98 * w[:, 1].clip(0, 1)
        out.append((v, uv, c, w, tri))
    goods = sum(len(q[4]) for q in out)
    for k in range(len(at)):
        on = bed == k
        if on.any():
            v, uv, c, w, tri = corners(p[on], u[on], bl[on], t[on], s[on], with_(l[on], left[on]))
            if fewer:
                v, uv, c, w, tri = fewer(v, uv, c, w, tri, on)
            w = w.copy()
            w[:, 1] = (first + k + 1) * 64 + BED + .98 * w[:, 1].clip(0, 1)
            out.append((v, uv, c, w, tri))
    print('stock: %d pieces at %d places, %d triangles, and %d of what holds them' % (len(b.goods.from_), len(at), goods, sum(len(q[4]) for q in out) - goods))
    return bed < 0, join(out)


def join(parts):
    base = np.cumsum([0] + [len(q[0]) for q in parts])
    return [np.concatenate([q[i] for q in parts]) for i in range(4)] + [np.concatenate([np.asarray(q[4]).reshape(-1, 3) + o for q, o in zip(parts, base)])]


def fewer(all_, fair=.018, bed=.012):
    """the same pieces with fewer triangles, for the phone: each thinned for itself, so that it can still go alone. For a room that isn't built a second time (plain.py)"""
    from thin import fairly
    from make import welded
    v, uv, c, w, tri = all_
    whose = np.floor(w[:, 1])
    out = []
    for k in np.unique(whose):
        t = tri[whose[tri[:, 0]] == k]
        i, t = np.unique(t, return_inverse=True)
        V, UV, C, W, _, T = welded(v[i], uv[i], c[i], w[i] - [0, k], np.zeros((len(i), 3)), t.reshape(-1, 3))
        a = np.concatenate([C, W[:, 1:]], 1) * .08
        T = np.asarray(fairly(V, UV * .1, a, T, .012, bed if k % 64 == BED else fair, thick=False)).reshape(-1, 3)
        i, t = np.unique(T, return_inverse=True)
        out.append((V[i], UV[i], C[i], W[i] + [0, k], t.reshape(-1, 3)))
    return join(out)


def still(all_):
    """the full shop for whoever stands in the street: as light as it is when all is there, and nothing can go"""
    v, uv, c, w, tri = all_
    c, w = c.copy(), w.copy()
    on = w[:, 1] >= 64
    c[on, :2] *= np.sqrt(np.minimum((w[on, 1] % 1) / .98, 1))[:, None]
    w[on, 1] = 0
    return v, uv, c, w, tri


def told(b):
    """for the json"""
    return {k: [_told(b.goods.from_[i][3]) for i in q] for k, q in places(b).items()}

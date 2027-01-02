"""Shapes of the forest floor: trunks with roots, fallen wood, stones, every plant. Nothing in here knows where it will stand.

A shape is a dict of arrays: v (n,3), n (n,3), uv (n,2), c (n,4), i (m,3). y is up, metres.
Colour r: how much light reaches the corner past the thing itself. g: how much moss. b: how far it moves in the wind. a: free
"""
import numpy as np


def rng(seed):
    return np.random.default_rng(seed)


def unit(a):
    return a / np.maximum(np.linalg.norm(a, axis=-1, keepdims=True), 1e-9)


def lump(p, seed, long):
    """soft noise in space, -1 to 1, made of a few leaning waves: no table, no seams"""
    r = rng(seed)
    out = np.zeros(p.shape[:-1])
    for k in range(7):
        d = unit(r.normal(size=p.shape[-1]))
        f = 2 * np.pi / long * r.uniform(.6, 1.9)
        out += np.sin(p @ d * f + r.uniform(0, 6.28) + 1.3 * np.sin(p @ unit(r.normal(size=p.shape[-1])) * f * .6 + k))
    return out / 4.2


def sheet(P, U, wrap=False, flip=False):
    """a table of points (rows, columns, 3) as triangles, normals worked out of its neighbours"""
    R, C = P.shape[:2]
    a = np.arange(R * C).reshape(R, C)
    q = np.stack([a[:-1, :-1], a[:-1, 1:], a[1:, 1:], a[1:, :-1]], -1).reshape(-1, 4)
    i = np.concatenate([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    if flip:
        i = i[:, ::-1]
    dc = (np.roll(P, -1, 1) - np.roll(P, 1, 1)) if wrap else np.gradient(P, axis=1)
    if wrap:                                                 # the first and the last column are the same line
        dc[:, 0] = dc[:, -1] = P[:, 1] - P[:, -2]
    dr = np.gradient(P, axis=0)
    n = unit(np.cross(dc, dr))
    if not flip:
        n = -n
    return dict(v=P.reshape(-1, 3), n=n.reshape(-1, 3), uv=U.reshape(-1, 2), c=np.tile([1., 0, 0, 1], (R * C, 1)), i=i)


def join(parts):
    parts = [p for p in parts if p is not None and len(p["v"])]
    at, out = 0, {k: [] for k in ("v", "n", "uv", "c", "i")}
    for p in parts:
        for k in ("v", "n", "uv", "c"):
            out[k].append(p[k])
        out["i"].append(p["i"] + at)
        at += len(p["v"])
    return {k: np.concatenate(v) for k, v in out.items()}


def moved(s, at=(0, 0, 0), yaw=0., big=1., turn=None):
    c, d = np.cos(yaw), np.sin(yaw)
    M = np.array([[c, 0, d], [0, 1, 0], [-d, 0, c]])
    if turn is not None:
        M = M @ turn
    o = dict(s)
    o["v"] = s["v"] @ M.T * big + np.asarray(at)
    o["n"] = s["n"] @ M.T
    return o


def tube(path, rad, sides=8, flat=1., seed=0, rough=0., cap=True, along=1.):
    """a round thing along a line. flat: how high its cross cut is beside its width. Its bark runs along it"""
    path = np.asarray(path, float)
    rad = np.broadcast_to(np.asarray(rad, float), (len(path),)).copy()
    t = unit(np.gradient(path, axis=0))
    up = np.array([0., 1, 0])
    side = np.cross(t, up)
    bad = np.linalg.norm(side, axis=1) < .2
    side[bad] = np.cross(t[bad], [0, .2, 1.])
    side = unit(side)
    for k in range(1, len(side)):                            # no sudden twist
        if side[k] @ side[k - 1] < 0:
            side[k] *= -1
    top = unit(np.cross(side, t))
    a = np.linspace(0, 2 * np.pi, sides + 1)
    P = path[:, None] + rad[:, None, None] * (np.cos(a)[None, :, None] * side[:, None] + np.sin(a)[None, :, None] * top[:, None] * flat)
    if rough:
        P = P + (P - path[:, None]) * (rough * lump(P, seed, .35))[..., None]
        P[:, -1] = P[:, 0]
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    round_ = max(1, round(2 * np.pi * rad.max() / .5)) * .5
    U = np.stack(np.broadcast_arrays(a[None] / (2 * np.pi) * round_, s[:, None] * along), -1)
    m = sheet(P, U, wrap=True)
    out = unit(P - path[:, None]).reshape(-1, 3)             # which side is outside is known, so ask it
    if (m["n"] * out).sum() < 0:
        m["n"] = -m["n"]
        m["i"] = m["i"][:, ::-1]
    if cap:
        for e, d in ((0, -t[0]), (-1, t[-1])):
            ring = P[e, :-1]
            k = len(ring)
            v = np.vstack([ring, path[e] + d * rad[e] * .25])
            i = np.stack([np.arange(k), np.roll(np.arange(k), -1), np.full(k, k)], 1)
            f = np.cross(v[i[0, 1]] - v[i[0, 0]], v[i[0, 2]] - v[i[0, 0]])
            if f @ d > 0:
                i = i[:, ::-1]
            m = join([m, dict(v=v, n=np.tile(d, (k + 1, 1)), uv=v[:, [0, 1]] * .5 + 7, c=np.tile([1., 0, 0, 0], (k + 1, 1)), i=i)])
    return facing(m)


def facing(m):
    """Godot wants its triangles with the clock: turn round those that disagree with their normals"""
    f = np.cross(m["v"][m["i"][:, 1]] - m["v"][m["i"][:, 0]], m["v"][m["i"][:, 2]] - m["v"][m["i"][:, 0]])
    wrong = (f * m["n"][m["i"]].mean(1)).sum(1) > 0
    i = m["i"].copy()
    i[wrong] = i[wrong][:, ::-1]
    return dict(m, i=i)


# ---------------------------------------------------------------- trunks

def bowed(u, tall, lean, bow, seed):
    """how far a trunk's middle stands off its foot at the height u"""
    return lean[0] * u + bow * np.sin(u * .33 + seed) * (u / tall), lean[1] * u + bow * np.sin(u * .27 + seed * 2) * (u / tall)


def trunk(r0, tall, arms, seed, sides=72, lean=(0, 0), ridges=0., rows=(5, 30, 12), bow=.10, tip=0.):
    """a trunk that widens into its roots. arms: [(direction in radians, how far it reaches, how wide, how high it climbs)]"""
    r = rng(seed)
    y = np.r_[np.linspace(-.35, .0, rows[0]), np.geomspace(.03, 2.6, rows[1]), np.linspace(3.2, tall, rows[2])]
    a = np.linspace(0, 2 * np.pi, sides + 1)
    Y, A = np.meshgrid(y, a, indexing="ij")
    u = np.maximum(Y, 0)
    R = r0 * (1 - .55 * np.clip(Y / tall, 0, 1) ** 1.1) * (1 + .18 * np.exp(-u / .9)) + .04 * np.exp(-u / .25)
    R = R * (1 - tip * np.clip(Y / tall / .6 - .667, 0, 1))      # a young top runs out thin
    for (d, reach, wide, high) in arms:
        off = np.angle(np.exp(1j * (A - d)))
        w = wide * (1 + .5 * u / (high + .01))
        ridge = np.exp(-(off / w) ** 2)
        R = R + ridge * (reach * np.exp(-u / (high * .30)) * .62 + r0 * .30 * np.exp(-u / (high * 1.5)))
    for k in range(3):                                       # a trunk is never round
        R = R * (1 + .030 * np.sin((k + 2) * A + r.uniform(0, 6) + .5 * Y * r.uniform(-1, 1)))
    P = np.stack([R * np.cos(A), Y, R * np.sin(A)], -1)
    R2 = R * (1 + .035 * lump(P, seed + 1, .5) + ridges * lump(P * [1, .12, 1], seed + 2, .10))
    P = np.stack([R2 * np.cos(A), Y, R2 * np.sin(A)], -1)
    P[:, -1] = P[:, 0]
    u = np.clip(Y, 0, None)
    bx, bz = bowed(u, tall, lean, bow, seed)
    P[..., 0] += bx
    P[..., 2] += bz
    round_ = max(1, round(2 * np.pi * r0 / .8)) * .8
    dist = np.cumsum(np.r_[np.zeros((1, sides + 1)), np.linalg.norm(np.diff(P, axis=0), axis=-1)], 0)
    U = np.stack([A / (2 * np.pi) * round_, dist], -1)
    m = sheet(P, U, wrap=True)
    out = np.stack([np.cos(A), .0 * A, np.sin(A)], -1).reshape(-1, 3)
    if (m["n"] * out).sum() < 0:
        m["n"] = -m["n"]
    return facing(m)


def root_line(start, way, long, ground, r, rad, dive=True):
    """where a root goes: outwards, never straight, now over and now under the ground"""
    step = .11
    n = max(4, int(long / step))
    p = np.array(start, float)
    d = way
    turn = r.normal() * .25
    pts, rads = [], []
    ph, wave = r.uniform(0, 6.28), r.uniform(1.0, 1.9)
    for k in range(n):
        s = k / (n - 1)
        q = rad * (1 - s) ** .75 + .012
        up = q * (.62 - .25 * s)
        if dive:
            up += (.055 + q * .5) * np.sin(ph + k * step * 2 * np.pi / wave) * min(1, s * 5) - (.02 + .16 * s ** 4)
        pts.append([p[0], ground(p[0], p[1]) + up, p[1]])
        rads.append(q)
        turn = turn * .86 + r.normal() * .17
        d += turn * step * 2.4
        p = p + step * np.array([np.cos(d), np.sin(d)])
    return np.array(pts), np.array(rads), d


def splintered(m, path, rad, flat, seed, long=.55, sides=44):
    """the torn end of a broken trunk (its last ring): long splinters all round, hollow in the middle. Nobody sawed here"""
    r = rng(seed)
    t = unit(path[-1] - path[-3])
    side = unit(np.cross(t, [0, 1, 0])); top = np.cross(side, t)
    a = np.linspace(0, 2 * np.pi, sides + 1)
    w = np.abs(np.interp(a, np.linspace(0, 2 * np.pi, 15), np.r_[q := r.uniform(0, 1, 14), q[0]])) ** 2.2        # broad tongues
    w = long * (w + .22 * np.r_[q := r.uniform(0, 1, sides), q[0]] * (.3 + w)) + .03
    ring = np.cos(a)[:, None] * side + np.sin(a)[:, None] * top * flat
    ring = ring * (1 + .06 * np.r_[q := r.normal(size=sides), q[0]])[:, None]
    inner = np.r_[q := r.uniform(.0, .5, sides), q[0]]
    rows = [(1.0, 0 * w - .02), (.95, w * .5), (.84, w), (.70, w * .62), (.48, w * .25 + .10 * inner), (.24, .10 * inner - .05)]
    P = np.stack([path[-1] + rad[-1] * k * ring + t * h[:, None] for k, h in rows])
    U = np.stack([np.tile(a / 6.2832 * 1.5, (len(rows), 1)), np.stack([h for _, h in rows]) * 1.3 + 3], -1)
    e = sheet(P, U, wrap=True)
    f = np.cross(e["v"][e["i"][:, 1]] - e["v"][e["i"][:, 0]], e["v"][e["i"][:, 2]] - e["v"][e["i"][:, 0]])
    out = np.vstack([ring, ring, ring * .2 + t, -ring + t, -ring * .4 + t, 0 * ring + t])
    if (e["n"] * out).sum() < 0:
        e["n"] = -e["n"]
    e["c"][:, 0] = np.repeat([1, 1, 1, .75, .5, .35], sides + 1)
    return join([m, facing(e)])


# ---------------------------------------------------------------- stones

def ball(n=3):
    import trimesh
    m = trimesh.creation.icosphere(n)
    return np.array(m.vertices), np.array(m.faces)


def stone(seed, fine=4, flat=.62):
    """a boulder the brook or the frost has worn: flat sides, soft edges, one or two broken corners. About 1 m wide"""
    r = rng(seed)
    d, i = ball(fine)
    R = np.full(len(d), .62)
    for k in range(11):                                      # cut by flat faces
        n = unit(r.normal(size=3))
        h = r.uniform(.36, .56)
        c = d @ n
        R = np.minimum(R, np.where(c > .05, h / np.maximum(c, .05), 9))
    nb = [[] for _ in d]
    for a, b, c in i:
        nb[a] += [b, c]; nb[b] += [a, c]; nb[c] += [a, b]
    for _ in range(2):                                       # soften
        R = np.array([.5 * R[k] + .5 * R[nb[k]].mean() for k in range(len(d))])
    v = d * R[:, None]
    v = v * (1 + .05 * lump(v, seed, .5) + .022 * lump(v, seed + 1, .13))[:, None]
    v *= [1.0, flat, r.uniform(.68, .92)]
    return facing(dict(v=v, n=normals(v, i), uv=v[:, [0, 2]], c=np.tile([1., 0, 0, 1], (len(v), 1)), i=i))


def plainer(m, many):
    """the same stone with so many triangles"""
    import fast_simplification
    from scipy.spatial import cKDTree
    if len(m["i"]) <= many:
        return m
    v, i = fast_simplification.simplify(m["v"].astype(np.float32), m["i"][:, ::-1].astype(np.int32), target_count=many)
    _, k = cKDTree(m["v"]).query(v)
    return facing(dict(v=v.astype(float), n=m["n"][k], uv=m["uv"][k], c=m["c"][k], i=i))


def normals(v, i):
    f = np.cross(v[i[:, 1]] - v[i[:, 0]], v[i[:, 2]] - v[i[:, 0]])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, i[:, k], f)
    n = unit(n)
    return n if (n * (v - v.mean(0))).sum() > 0 else -n


# ---------------------------------------------------------------- plants

def blade(p0, way, long, wide, bow, parts=4, tint=1., twist=0., up=1.2, fold=0.):
    """one blade of grass: rises and bows over"""
    t = np.linspace(0, 1, parts + 1)
    a = up - bow * t ** 1.3
    ds = long / parts
    h = np.cumsum(np.r_[0, np.cos(a[:-1]) * ds])
    y = np.cumsum(np.r_[0, np.sin(a[:-1]) * ds])
    d = np.array([np.cos(way), np.sin(way)])
    s = np.array([-d[1], d[0]])
    w = wide * np.array([.7, 1, .85, .6, .0]) if parts == 4 else wide * np.interp(t, [0, .3, .7, 1], [.7, 1, .7, 0])
    c = np.stack([p0[0] + d[0] * h, p0[1] + y, p0[2] + d[1] * h], 1)
    S = np.array([s[0], twist, s[1]])
    P = np.stack([c - S * w[:, None] / 2, c + S * w[:, None] / 2], 1)
    U = np.stack(np.broadcast_arrays(np.array([0., 1])[None], 1 - t[:, None]), -1)
    m = sheet(P, U)
    n = np.stack([-np.sin(a) * d[0], np.cos(a), -np.sin(a) * d[1]], 1)
    m["n"] = np.repeat(unit(n * .6 + [0, .5, 0]), 2, 0)
    m["c"][:, 0] = np.repeat(np.clip(.35 + .75 * t, 0, 1), 2) * tint
    m["c"][:, 2] = np.repeat(t ** 1.6, 2)
    return m


def grass(seed, many, long, wide, bow=(.9, 2.0), spread=.05, parts=4):
    r = rng(seed)
    out = []
    for k in range(many):
        w = k * 2.39996 + r.normal() * .3
        q = spread * np.sqrt(r.random())
        out.append(blade((q * np.cos(w), -.015, q * np.sin(w)), w + r.normal() * .5, long * r.uniform(.55, 1.15), wide * r.uniform(.7, 1.2), r.uniform(*bow), tint=r.uniform(.75, 1.12), up=r.uniform(1.15, 1.55), parts=parts))
    return join(out)


def leaf_card(at, out, up, long, wide, cell, cells, bend=.25, fold=.2, light=1., move=.5, rows=3, flat=False):
    """one leaf: bowed along itself and folded along its middle line. cell: which one on its picture. Its stalk is at `at`"""
    out, up = unit(np.asarray(out, float)), np.asarray(up, float)
    rows = 2 if flat else rows
    side = unit(np.cross(out, up))
    up = np.cross(side, out)
    t = np.linspace(0, 1, rows)
    c = np.asarray(at) + long * (t[:, None] * out - (bend * t ** 2)[:, None] * up)
    P = np.stack([c - side * wide / 2 + up * wide * fold * .5, c, c + side * wide / 2 + up * wide * fold * .5], 1)
    x, y = cell
    u0, v0, du, dv = x / cells[0], y / cells[1], 1 / cells[0], 1 / cells[1]
    U = np.stack(np.broadcast_arrays((u0 + du * np.array([.02, .5, .98]))[None], (v0 + dv * (.985 - .97 * t))[:, None]), -1)
    if flat:
        P, U = P[:, [0, 2]], U[:, [0, 2]]
    m = sheet(P, U)
    if (m["n"] @ up).sum() < 0:
        m["n"] = -m["n"]
    m["c"][:, 0] = light
    m["c"][:, 2] = move
    return m


def fern(seed, fronds, long, plain=False):
    """male fern: a shuttlecock of fronds, each with two rows of feathers that get shorter to both ends. Real feathers, not one flat card"""
    r = rng(seed)
    out = []
    for k in range(fronds):
        way = k * 2 * np.pi / fronds + r.normal() * .22
        L = long * r.uniform(.72, 1.1)
        low = r.random() < .25                                # old ones lie low
        a0 = r.uniform(.35, .7) if low else r.uniform(.95, 1.30)
        bow = r.uniform(.6, .9) if low else r.uniform(1.0, 1.6)
        N = 11 if plain else 22
        t = np.linspace(0, 1, N)
        a = a0 - bow * t ** 1.5
        d = np.array([np.cos(way), np.sin(way)])
        h = np.cumsum(np.r_[.02, np.cos(a[:-1]) * L / N])
        y = np.cumsum(np.r_[-.02, np.sin(a[:-1]) * L / N])
        sway = np.array([-d[1], d[0]]) * (r.normal() * .10 * L)
        c = np.stack([d[0] * h + sway[0] * t ** 2, y, d[1] * h + sway[1] * t ** 2], 1)
        tint = r.uniform(.72, 1.05)
        st = tube(c[::3], np.interp(t[::3], [0, 1], [.0045, .0012]), 3, cap=False)
        st["uv"][:] = [.02, .98]
        st["c"][:, 0] = .6
        st["c"][:, 2] = np.repeat(t[::3] ** 1.5, 4)
        if not plain:
            out.append(st)
        tan = unit(np.gradient(c, axis=0))
        side = unit(np.cross(tan, [0, 1, 0]))
        up = np.cross(side, tan)
        for j in range(2 if plain else 4, N - 1):
            s = t[j]
            w = L * .19 * np.sin(np.clip((s - .12) / .88, 0, 1) ** .62 * np.pi * .97 + .05) ** .8
            if w < .008:
                continue
            for e in (-1, 1):
                fwd = .32 + .35 * s
                o = unit(side[j] * e + tan[j] * fwd - up[j] * .12 + up[j] * r.normal() * .09)
                n = up[j] + o * .15
                base = c[j] + tan[j] * (.5 * L / N * (e > 0) * .6)
                f = np.cross(o, n)
                f = unit(f) * L / N * .62
                q = .35 * w
                P = np.array([[base - f, base + f], [base + o * w * .55 - f * .85 - up[j] * q * .12, base + o * w * .55 + f * .85 - up[j] * q * .12], [base + o * w - f * .12 - up[j] * q * .5, base + o * w + f * .12 - up[j] * q * .5]])
                U = np.array([[[0, 1], [1, 1]], [[0, .45], [1, .45]], [[.4, 0], [.6, 0]]], float)
                if e < 0:
                    U[..., 0] = 1 - U[..., 0]
                if plain:                                    # the same feather as two triangles, for what stands farther off
                    P, U = P[[0, 2]], U[[0, 2]]
                m = sheet(P, U)
                m["n"] = np.tile(unit(up[j] * .9 + o * .15), (len(m["v"]), 1))
                m["c"][:, 0] = tint * (.52 + .48 * min(1, s * 1.7)) * np.repeat([.86, 1.03] if plain else [.82, 1, 1.06], 2)
                m["c"][:, 2] = s ** 1.4
                out.append(m)
    return join(out)


def sorrel(seed, many, wide=.16, plain=False, big=1.):
    """wood sorrel: three hearts on every thin stalk, each folded like a little roof. A mat of them"""
    r = rng(seed)
    out, put = [], []
    for _ in range(many * 6):
        if len(put) == many:
            break
        q = wide * np.sqrt(r.random())
        w = r.uniform(0, 6.28)
        p = np.array([q * np.cos(w), q * np.sin(w)])
        if all(np.hypot(*(p - o)) > .030 for o in put):
            put.append(p)
    for p in put:
        h = r.uniform(.035, .075)
        size = r.uniform(.016, .024) * big
        top = np.array([p[0] + r.normal() * .008, h, p[1] + r.normal() * .008])
        st = tube([[p[0], -.01, p[1]], [(p[0] + top[0]) / 2 + .003, h * .55, p[1]], top], .0011, 3, cap=False)
        st["uv"][:] = [.5, .96]
        st["c"][:, 0] = .5
        st["c"][:, 2] = .2
        if not plain:
            out.append(st)
        a = r.uniform(0, 6.28)
        droop = r.uniform(.05, .55)
        light = r.uniform(.75, 1.1)
        for k in range(3):
            o = np.array([np.cos(a + k * 2.0944), -droop, np.sin(a + k * 2.0944)])
            out.append(leaf_card(top, o, [0, 1, 0], size, size * 1.16, (0, 0), (1, 1), .10, -.28, light, .25, rows=3, flat=plain))
    return join(out)


def ribbon(path, rad):
    """a stalk as a band that the paint turns to the eye: its normal is the way it runs, uv: which side, and half its width"""
    path, n = np.asarray(path, float), len(path)
    t = unit(np.gradient(path, axis=0))
    i = np.arange(n - 1)[:, None] * 2 + np.array([[0, 1, 3, 0, 3, 2]])
    c = np.ones((n * 2, 4)); c[:, [1, 3]] = 0
    return dict(v=np.repeat(path, 2, 0), n=np.repeat(t, 2, 0), uv=np.c_[np.tile([-1., 1.], n), np.repeat(rad, 2)], c=c, i=i.reshape(-1, 3))


def sapling(seed, tall, twigs, leaves=(4, 7), size=.062, plain=False, far=False):
    """a young beech: leaves lie in flat steps, left and right by turns. far: every second leaf and larger, and the stalks are bands (ribbon)"""
    r = rng(seed)
    n = 7
    t = np.linspace(0, 1, n)
    bow = r.normal(size=2) * .10 * tall
    c = np.stack([bow[0] * t ** 2 + .02 * tall * np.sin(t * 5 + seed), t * tall - .03, bow[1] * t ** 2], 1)
    R = np.interp(t, [0, 1], [.0035 + .007 * tall, .0016])
    st = tube(c, R, 5, cap=False) if not far else ribbon(c, R)
    if not far:
        st["uv"] = st["uv"] * 0 + [.5, .5]
    st["c"][:, 3] = 0
    st["c"][:, 2] = np.repeat(t ** 2, 2 if far else 6) * .6
    wood, out = [st], []
    for k in range(twigs):
        s = .30 + .70 * (k + .5) / twigs
        b = np.array([np.interp(s, t, c[:, j]) for j in range(3)])
        w = k * 2.4 + r.normal() * .3
        L = tall * (.46 - .26 * s) * r.uniform(.7, 1.2) + .05
        rise = r.uniform(.35, .95)
        m = r.integers(*leaves) if L > .12 else 3
        q = np.linspace(0, 1, 4)
        line = b + np.stack([np.cos(w) * L * q, rise * L * q - .22 * L * q ** 2, np.sin(w) * L * q], 1)
        tw = tube(line, np.interp(q, [0, 1], [.0028, .001]), 3, cap=False) if not far else ribbon(line[[0, 3]], np.array([.0028, .0016]))
        if not far:
            tw["uv"] = tw["uv"] * 0 + [.5, .5]
        tw["c"][:, 3] = 0
        tw["c"][:, 2] = s ** 2 * .6 + .2 * np.repeat(q[[0, 3]] if far else q, 2 if far else 4)
        wood.append(tw)
        d = unit(line[-1] - line[0])
        sd = unit(np.cross(d, [0, 1, 0]))
        for j in range(m):
            u = (j + 1) / m
            at = np.array([np.interp(u, q, line[:, z]) for z in range(3)])
            e = -1 if j % 2 else 1
            o = d if j == m - 1 else d * .55 + sd * e
            o = o + np.array([0, r.normal() * .22 - .22, 0])
            z = size * r.uniform(.75, 1.15)
            leaf = leaf_card(at, o, [0, 1, 0], z * (1.34 if far else 1), z * .68 * (1.34 if far else 1), (r.integers(3), r.integers(3)), (3, 3), .12, .10, r.uniform(.75, 1.1), min(1, s ** 2 * .6 + .35), rows=3, flat=plain or far)
            if not far or (j + k) % 2 or j == m - 1:
                out.append(leaf)
    return (join(wood), join(out)) if not far else join(wood + out)


def spray(seed, L=1.5):
    """a bough's end of a grown beech that hangs into the picture: a crooked limb, and on it the tree's own sprays (great/trees/beech_leaves.png, 2 x 2) as bent leaves of paper"""
    r = rng(seed)
    out, wood = [], []
    q = np.linspace(0, 1, 8)
    main = np.stack([L * q, .05 * L * np.sin(q * 5 + seed) - .20 * L * q ** 2, .07 * L * np.sin(q * 4 + seed)], 1)
    wood.append(tube(main, np.interp(q, [0, 1], [.012, .002]), 5, cap=False))
    e = 1
    for s in list(np.cumsum(r.uniform(.10, .19, 6)) + .10) + [1.]:
        b = np.array([np.interp(min(s, 1), q, main[:, j]) for j in range(3)])
        tip = s >= 1
        e = -e if r.random() < .85 else e
        w = r.normal() * .2 if tip else e * r.uniform(.6, 1.2)
        d = unit(np.array([np.cos(w), r.uniform(-.25, .12), np.sin(w)]))
        l = 0 if tip else r.uniform(.06, .24)
        wood.append(tube(b + d * l * np.linspace(0, 1, 3)[:, None], [.005, .003, .002], 3, cap=False))
        z = r.uniform(.46, .66)
        sd = unit(np.cross(d, unit(np.array([r.normal() * .22, 1, r.normal() * .22]))))
        up = np.cross(sd, d)
        u, v = np.meshgrid(np.linspace(0, 1, 4), np.linspace(-.5, .5, 3), indexing="ij")
        P = b + d * l + z * (u[..., None] * d + v[..., None] * sd - (r.uniform(.12, .3) * u ** 2 + .35 * v ** 2)[..., None] * up)
        k = r.integers(4)
        m = sheet(P, np.stack([(k % 2 + .01 + .98 * (v + .5)) / 2, (k // 2 + .01 + .98 * (1 - u)) / 2], -1))
        m["c"][:, 0] = r.uniform(.8, 1.0)
        m["c"][:, 2] = .5 + .5 * u.reshape(-1)
        out.append(m)
    W = join(wood)
    W["uv"] = W["uv"] * 0 + [.5, .5]
    W["c"][:, 3] = 0
    W["c"][:, 2] = .5
    return W, join(out)


def ivy_line(seed, pts, ups, size=.05, every=.045, flat=False):
    """ivy along a line on a trunk or over the ground: pts where it lies, ups which way is away from what it clings to"""
    r = rng(seed)
    st = tube(pts, .0028, 4, cap=False)
    st["uv"] = st["uv"] * 0 + [.5, .5]
    st["c"][:, 3] = 0
    out = []
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]
    for k, u in enumerate(np.arange(.03, s[-1], every)):
        at = np.array([np.interp(u, s, pts[:, j]) for j in range(3)])
        up = unit(np.array([np.interp(u, s, ups[:, j]) for j in range(3)]))
        j = min(len(pts) - 2, np.searchsorted(s, u) - 1)
        d = unit(pts[j + 1] - pts[j])
        sd = np.cross(d, up)
        e = -1 if k % 2 else 1
        o = unit(d * r.uniform(-.1, .7) + sd * e + up * r.uniform(.15, .5))
        z = size * r.uniform(.6, 1.2) * (1 - .45 * u / s[-1])
        out.append(leaf_card(at + up * .006, o, up + o * .2, z, z * 1.05, (r.integers(3), r.integers(2)), (3, 2), .15, .12, r.uniform(.7, 1.1), .05, rows=3, flat=flat))
    return st, join(out)


def shelf(seed, wide=.15):
    """a bracket fungus: half a plate with rings, thick where it grows on. Grows towards +z, lies level"""
    r = rng(seed)
    a = np.linspace(0, np.pi, 15)
    t = np.linspace(0, 1, 7)
    A, T = np.meshgrid(a, t, indexing="ij")
    R = wide / 2 * T * (1 + .07 * np.sin(3 * A + seed) + .04 * np.sin(7 * A))
    x, z = R * np.cos(A), R * np.sin(A) * 1.05
    thick = wide * .30
    top = thick * (.55 * (1 - T ** 1.7)) + .010 * np.sin(T * 15) * wide
    low = -thick * .45 * (1 - T ** 3)
    low[:, -1] = top[:, -1] - wide * .05
    up = sheet(np.stack([x, top, z], -1), np.stack([A / 3.1416, T * .5], -1))
    dn = sheet(np.stack([x, low, z], -1), np.stack([A / 3.1416, .5 + T * .48], -1))
    rim = sheet(np.stack([np.stack([x[:, -1], top[:, -1], z[:, -1]], -1), np.stack([x[:, -1], low[:, -1], z[:, -1]], -1)], 1), np.stack([np.tile(a[:, None] / 3.1416, 2), np.tile([.5, .52], (15, 1))], -1))
    for m, w in ((up, (0, 1, 0)), (dn, (0, -1, 0))):
        if (m["n"] @ np.array(w)).sum() < 0:
            m["n"] = -m["n"]
    o = np.stack([np.cos(a), 0 * a, np.sin(a)], 1).repeat(2, 0)
    if (rim["n"] * o).sum() < 0:
        rim["n"] = -rim["n"]
    dn["c"][:, 0] = .6
    return facing(join([up, dn, rim]))


def toadstools(seed, many, tall=.06, spread=.06):
    """a small troop of brown bonnets on dead wood"""
    r = rng(seed)
    out = []
    put = []
    for _ in range(many * 5):
        p = r.normal(size=2) * spread * .6
        if len(put) < many and all(np.hypot(*(p - q)) > .022 for q in put):
            put.append(p)
    for p in put:
        h = tall * r.uniform(.45, 1.15)
        l = r.normal(size=2) * .25 * h
        q = np.linspace(0, 1, 5)
        c = np.stack([p[0] + l[0] * q ** 2, -.015 + (h + .015) * q, p[1] + l[1] * q ** 2], 1)
        st = tube(c, .0023 + .02 * h, 6, cap=False)
        st["uv"] = np.stack([st["uv"][:, 0], np.full(len(st["uv"]), .75)], 1)
        st["c"][:, 0] = np.repeat(np.linspace(.45, .75, 5), 7)
        R = h * r.uniform(.24, .36) + .004
        t = np.linspace(0, 1, 8)
        prof_r = R * np.sin(t * np.pi * .52) ** .9
        prof_y = R * (.95 * np.cos(t * np.pi * .5) ** .8)
        a = np.linspace(0, 2 * np.pi, 11)
        P = np.stack([prof_r[:, None] * np.cos(a), np.tile(prof_y[:, None], 11), prof_r[:, None] * np.sin(a)], -1) + c[-1] - [0, R * .15, 0]
        cap_ = sheet(P, np.stack(np.broadcast_arrays(a[None] / 6.2832, t[:, None] * .5), -1), wrap=True)
        if cap_["n"][:, 1].sum() < 0:
            cap_["n"] = -cap_["n"]
        cap_["c"][:, 0] = r.uniform(.8, 1.1)
        un = np.stack([np.stack([prof_r[-1] * np.cos(a), np.full(11, prof_y[-1]), prof_r[-1] * np.sin(a)], -1), np.stack([.1 * R * np.cos(a), np.full(11, prof_y[-1] + R * .35), .1 * R * np.sin(a)], -1)]) + c[-1] - [0, R * .15, 0]
        gill = sheet(un, np.stack(np.broadcast_arrays(a[None] / 6.2832 * 3, np.array([.6, .7])[:, None]), -1), wrap=True)
        if gill["n"][:, 1].sum() > 0:
            gill["n"] = -gill["n"]
        gill["c"][:, 0] = .5
        out += [st, cap_, gill]
    return facing(join(out))


def litter_leaf(seed, kind):
    """a single dry leaf that has curled. kind: how much"""
    r = rng(seed)
    n = 5
    x = np.linspace(-.5, .5, n)
    y = np.linspace(-.5, .5, n)
    X, Y = np.meshgrid(x, y)
    k = [.15, .45, .8, 1.15][kind]
    a = r.uniform(-.5, .5)
    u = X * np.cos(a) + Y * np.sin(a)
    Z = k * .62 * u ** 2 + k * .22 * Y ** 2 * r.choice([-1, 1]) + .10 * k * np.sin(5 * Y + seed) * X
    Z -= Z.min() - .02
    P = np.stack([X * (1 - .25 * k * np.abs(X)), Z, Y], -1)
    return sheet(P, np.stack([X + .5, Y + .5], -1))


def twig(seed, long):
    """a dead twig as it broke off: it bends a little at every bud, gets thinner, and ends torn, not sawn"""
    r = rng(seed)
    n = max(6, int(long / .075))
    q = np.linspace(-.5, .5, n)
    side = np.cumsum(r.normal(size=n) * .32) * long / n
    side = side - np.interp(q, [-.5, .5], [side[0], side[-1]]) + .035 * long * np.sin(q * 4 + seed)
    R = np.interp(q, [-.5, .5], [.0078, .0028]) * (1 + long * .7) * (1 + .16 * r.normal(size=n))
    c = np.stack([q * long, R * .7 + .008 * np.abs(np.sin(q * 5 + seed)), side], 1)
    torn = c[0] - [.022 + .02 * long, -.002, r.normal() * .008]
    out = [tube(np.vstack([torn, c, c[-1] + [.03, 0, .004]]), np.r_[.0012, R, .0008], 6, seed=seed, rough=.16, cap=False)]
    for k in range(r.integers(2, 5) if long > .3 else 1):    # side twigs all leave forwards, like a feather, never across
        b = c[min(1 + k * max(1, (n - 2) // 4), n - 2)]
        e = r.choice([-1, 1])
        l = long * r.uniform(.10, .30)
        out.append(tube(b + np.linspace(0, 1, 4)[:, None] * l * np.array([.86, .07, e * .5]) + np.array([0, 0, 1]) * (r.normal(size=4) * l * .05)[:, None], [.0036, .0028, .0020, .0008], 4, cap=False))
    return join(out)

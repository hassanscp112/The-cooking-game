"""What the travelers without a hood share: shells with real openings (helmets, hives), a body in any size, and the paints for iron, mail,
straw, felt and quilted cloth. Everything is modelled round the first traveler's bones (centimetres, Y up, looks to -Z) and only then
brought to its own size, so a sleeve made for one fits all."""
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
from base import *  # noqa
import base as T

OWN = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'scans')
for f in os.listdir(OWN) if os.path.isdir(OWN) else []:
    if f.endswith('.png'):
        T.SMALL_FROM[f[:-4]] = os.path.join(OWN, f)

rad = np.radians


def new_bone(n, parent, at):
    """one more bone (helm, visor, pack), or an old one in another place: call it before any part is made"""
    if n in where:
        where[n] = V3(*at)
        return
    T.bone(n, parent, at)
    T.B[n] = len(names) - 1


def on_head(n):
    while n not in ('head', ''):
        i = parents[names.index(n)]
        n = names[i] if i >= 0 else ''
    return n == 'head'


def woven(u, v, base, scan='wool', cm=46., strength=1.1, check=.05, patch=2.7):
    """homespun: the photographed cloth, a few thicker threads, all lying the same way: where two cross, a small cross would show"""
    c = np.asarray(base, float) * (1 + (photo(scan, u, v, cm) - 1) * strength)
    c = c * squares(u, v, patch, check)
    a = np.floor(v / .65)
    slub = rand(a, np.floor(u / 9 + 5 * rand(a, 1.)), 3.) > .84
    return np.where(slub[:, None], c * .87, c)


# ------------------------------------------------------------ shells
def around(a, rx, zf, zb, n=2.3, keel=0.):
    """one ring: angle 0 is the front; half width, depth in front and behind, how square (2 is round), how much of an edge in front"""
    s, c = np.sin(a), np.cos(a)
    x = rx * np.sign(s) * np.abs(s) ** (2 / n)
    z = -np.where(c > 0, zf, zb) * np.sign(c) * np.abs(c) ** (2 / n)
    return x, z - keel * np.where(c > 0, np.clip(1 - np.abs(x) / rx, 0, 1), 0)


def shell(P, w, paint, middle, keep=None, closed=True, deep=2.0, inner=.10, rim=.55, lit=0., thick_all=True, at=None, U=None, V=None, **k):
    """a net of points seen from outside only, with cells left out. Every edge of an opening turns inwards `deep` cm and gets dark there"""
    nv, nu = P.shape[:2]
    keep = np.ones((nv - 1, nu - 1), bool) if keep is None else keep
    if U is None:
        U, V = lengths(P)
    Q = P.reshape(-1, 3)
    N = normals_from(Q, grid(P, closed, middle)[1])
    idx = np.arange(nv * nu).reshape(nv, nu)
    vs, uvs, ws, sh, gl, src, T_ = [Q], [np.stack([U.ravel(), V.ravel()], 1)], [w], [np.ones(len(Q))], [np.zeros(len(Q))], [np.arange(len(Q))], []
    for i in range(nv - 1):
        for j in range(nu - 1):
            if keep[i, j]:
                a, b, c, d = idx[i, j], idx[i, j + 1], idx[i + 1, j + 1], idx[i + 1, j]
                if np.linalg.norm(Q[a] - Q[c]) <= np.linalg.norm(Q[b] - Q[d]):
                    q = [[a, b, c], [a, c, d]]
                else:
                    q = [[a, b, d], [b, c, d]]
                for t in q:
                    n = np.cross(Q[t[1]] - Q[t[0]], Q[t[2]] - Q[t[0]])
                    if np.linalg.norm(n) > 1e-6:
                        T_.append(t if n @ N[t].sum(0) > 0 else t[::-1])
    o = len(Q)

    def edge(p, q, cell_mid):
        nonlocal o
        if np.linalg.norm(Q[p] - Q[q]) < .3:
            return
        A = np.array([Q[p], Q[q], Q[p] - N[p] * deep, Q[q] - N[q] * deep])
        vs.append(A), uvs.append(uvs[0][[p, q, p, q]]), ws.append(w[[p, q, p, q]]), src.append(np.array([p, q, p, q]))
        sh.append(np.array([rim, rim, inner, inner])), gl.append(np.array([lit, lit, 0, 0]))
        for t in ([0, 1, 2], [1, 3, 2]):
            n = np.cross(A[t[1]] - A[t[0]], A[t[2]] - A[t[0]])
            T_.append([x + o for x in (t if n @ (A.mean(0) - cell_mid) > 0 else t[::-1])])
        o += 4

    def has(i, j):
        if closed:
            j %= nu - 1
        return 0 <= i < nv - 1 and 0 <= j < nu - 1 and keep[i, j]
    for i in range(nv - 1):
        for j in range(nu - 1):
            if not keep[i, j]:
                continue
            m = Q[[idx[i, j], idx[i, j + 1], idx[i + 1, j + 1], idx[i + 1, j]]].mean(0)
            for (di, dj), (p, q) in {(-1, 0): (idx[i, j], idx[i, j + 1]), (1, 0): (idx[i + 1, j], idx[i + 1, j + 1]), (0, -1): (idx[i, j], idx[i + 1, j]), (0, 1): (idx[i, j + 1], idx[i + 1, j + 1])}.items():
                if not has(i + di, j + dj):
                    edge(p, q, m)
    src = np.concatenate(src)
    at = {a: np.broadcast_to(x, P.shape[:2]).ravel()[src] for a, x in (at or {}).items()}
    return Part(np.concatenate(vs), np.array(T_), np.concatenate(uvs), np.concatenate(ws), paint, at, np.concatenate(sh), glow=np.concatenate(gl), **k)


def black(shape, bones=dict(head=1.), at=(0, 150, 0), m=12, scale=(1, 1, 1)):
    """a black bag behind an opening: (radius, height) points"""
    v, t = turned(shape, m, at=at)
    v = (v - at) * scale + at
    a = np.cross(v[t[:, 1]] - v[t[:, 0]], v[t[:, 2]] - v[t[:, 0]])
    if (a * (v[t].mean(1) - np.asarray(at, float))).sum() < 0:
        t = t[:, ::-1]
    return Part(v, t, np.zeros((len(v), 2)), weights(len(v), **bones), None, shade=0.)


def spots(points, normals, r, bones, m=6):
    """small black discs lying on something: breathing holes"""
    V, F = [], []
    for p, n in zip(points, normals):
        x = unit(np.cross((0, 1, 0), n))
        y = np.cross(n, x)
        a = np.arange(m) * 2 * np.pi / m + np.pi / m
        o = len(V) * m
        q = p + (np.cos(a)[:, None] * x + np.sin(a)[:, None] * y) * r
        f = [[0, i, i + 1] for i in range(1, m - 1)]
        c = np.cross(q[1] - q[0], q[2] - q[0])
        V.append(q)
        F += [[i + o for i in (t if c @ n > 0 else t[::-1])] for t in f]
    v = np.concatenate(V)
    return Part(v, np.array(F), np.zeros((len(v), 2)), weights(len(v), **bones), None, shade=0.)


def cord(path, radii, m, bones, paint, squash=1., up=(0, 1, 0), closed=False, caps=True, **k):
    """a rope, a rolled edge, a shaft. u runs round it, v along it"""
    P = np.asarray(path, float)
    r = np.broadcast_to(np.asarray(radii, float), len(P))
    if closed:
        P = np.concatenate([P, P[:1]])
        r = np.append(r, r[0])
        T_ = np.roll(P[:-1], -1, 0) - np.roll(P[:-1], 1, 0)
        T_ = np.concatenate([T_, T_[:1]])
    else:
        T_ = np.gradient(P, axis=0)
    T_ /= np.linalg.norm(T_, axis=1, keepdims=True)
    a = np.linspace(0, 2 * np.pi, m + 1)
    U = np.asarray(up, float)
    rows = []
    for i in range(len(P)):
        U = unit(np.asarray(up, float) - T_[i] * (np.asarray(up, float) @ T_[i])) if closed else unit(U - T_[i] * (U @ T_[i]))
        W = np.cross(T_[i], U)
        rows.append(P[i] + (np.cos(a)[:, None] * W * squash + np.sin(a)[:, None] * U) * r[i])
    if caps and not closed:
        rows = [np.repeat(P[:1], m + 1, 0)] + rows + [np.repeat(P[-1:], m + 1, 0)]
    G = np.array(rows)
    mid = P if closed or not caps else np.concatenate([P[:1], P, P[-1:]])
    U_, V_ = lengths(G)
    Q = G.reshape(-1, 3)
    M = np.repeat(mid, m + 1, 0)
    t = grid(G, True, lambda q: q)[1]
    f = np.cross(Q[t[:, 1]] - Q[t[:, 0]], Q[t[:, 2]] - Q[t[:, 0]])
    if (f * (Q[t].mean(1) - M[t].mean(1))).sum() < 0:
        t = t[:, ::-1]
    w = bones(Q) if callable(bones) else weights(len(Q), **bones)
    return Part(Q, t, np.stack([U_.ravel(), V_.ravel()], 1), w, paint, **k)


# ------------------------------------------------------------ paints
IRON, RUST, MAIL = hexc('#67655f'), hexc('#5e3520'), hexc('#5d5b56')
STRAW, FELT = hexc('#8d7340'), hexc('#5b4b3c')


def stud(x, y, r):
    """a button or a rivet: nearly square, because a small round one becomes a plus sign in our dots"""
    return x ** 4 + y ** 4 < r ** 4


def squares(u, v, cm=2.7, much=.10, s=0):
    return (1 + much * (rand(np.floor(u / cm), np.floor(v / cm), s) * 2 - 1))[:, None]


def iron(u, v, p, n, base=IRON, rust=.5, seed=0., low=None):
    """beaten plate: brighter where it looks up, a dull stripe of light, scratches, rust that starts low and in the seams"""
    c = np.asarray(base, float) * (1 + (photo('iron', u, v, 60) - 1) * 1.1)
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    side = np.arctan2(n[:, 0], -n[:, 2])
    c = c * (.86 + .22 * n[:, 1] + .20 * np.exp(-((side - .75) / .30) ** 2) + .10 * np.exp(-((side + 1.0) / .22) ** 2))[:, None]
    c = c * squares(u, v, 3.4, .06, seed)
    dent = noise2.fbm(p + seed * 17., .13, 2)
    c = c * (1 - .22 * step(.55, .75, dent))[:, None]
    g = noise.fbm(p + 31. + seed * 7., .10, 3)
    if low is not None:
        g = g + .28 * step(low + 14, low - 2, p[:, 1])
    g = g + .10 * (rand(np.floor(u / .65), np.floor(v / .65)) - .5)                 # frayed at the edge, not soft
    r = RUST * photo('rust', u, v, 40)
    c = over(c, r, step(.72 - .22 * rust, .74 - .22 * rust, g) * .55)
    c = over(c, r * .8, step(.82 - .22 * rust, .84 - .22 * rust, g) * .7)
    i = np.floor(u / 9 + v / 23)                                                    # a few short scratches, each its own way
    x, y = (u / 9 + v / 23 - i) * 9, v % 31
    long = (np.abs(x - 4.5 - (rand(i, np.floor(v / 31), 2.) - .5) * (y - 15)) < .36) & (np.abs(y - 15) < 2 + 5 * rand(i, np.floor(v / 31), 7.)) & (rand(i, np.floor(v / 31)) > .6)
    return np.where(long[:, None], c * 1.3, c)


def mail(u, v, p, n, base=MAIL, rust=.35):
    """rings: rows of little arcs, every second row shifted by half"""
    s = 1.95
    j = np.floor(v / s)
    x = (u / s + .5 * (j % 2)) % 1
    y = v / s - j
    c = np.asarray(base, float) * photo('iron', u, v, 60)
    ring = np.where(y < .5, np.where((x > .16) & (x < .84), 1.18, .55), np.where((x > .30) & (x < .70), .42, .82))
    c = c * ring[:, None] * squares(u, v, 4.2, .10)
    g = noise.fbm(p + 9., .09, 3)
    return over(c, RUST * .85 * ring[:, None], step(.72 - .2 * rust, .88 - .2 * rust, g) * .6)


def straw(u, v, base=STRAW, turn=0.):
    """bundles of straw: long along u, dark between"""
    c = np.asarray(base, float) * (1 + (photo('straw', v, u, 34) - 1) * 1.2)
    i, j = np.floor(u / 6.5 + .5 * np.floor(v / 1.4)), np.floor(v / 1.4)
    c = c * (1 + .16 * (rand(i, j) * 2 - 1))[:, None]
    return c * np.where(rand(i, j, 4.) > .86, .72, 1.)[:, None]


def felt(u, v, base, much=.9):
    c = np.asarray(base, float) * (1 + (photo('felt', u, v, 40) - 1) * much)
    return c * squares(u, v, 3.2, .06)


def wood(u, v, base, cm=40, scan='planks'):
    return np.asarray(base, float) * (1 + (photo(scan, u, v, cm) - 1) * 1.1)


def skinny(c, p, n, hi=.18):
    """a little lighter where it looks up: helps chunky things to read in the dark"""
    n = n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    return c * (1 + hi * n[:, 1])[:, None]


def picture_of(art, x, y, size):
    """pixels from a little drawing: # is on. x to the right as one looks at it, y up, both from its middle, size cm a pixel"""
    rows = art.strip('\n').split('\n')
    H, W = len(rows), max(len(r) for r in rows)
    a = np.array([[c == '#' for c in r.ljust(W, '.')] for r in rows])
    i, j = np.floor(H / 2 - y / size).astype(int), np.floor(W / 2 + x / size).astype(int)
    ok = (i >= 0) & (i < H) & (j >= 0) & (j < W)
    return ok & a[i.clip(0, H - 1), j.clip(0, W - 1)]


# ------------------------------------------------------------ its own size
# "make the charaters less chunky" (Hassan, 2026-12-24): what an ordinary grown-up is, measured against the first traveler
SLIM = dict(legs=1.15, trunk=1., wide=.87, deep=.80, arms=1.05, thick=.78, shins=.80, hands=.80, feet=.82, head=.75)


def measure(**size):
    """every bone gets a new place and says how what hangs on it is stretched; 1 is an ordinary grown-up"""
    legs, trunk, wide, deep, arms, thick, shins, hands, feet, head = [SLIM[k] * size.get(k, 1.) for k in ('legs', 'trunk', 'wide', 'deep', 'arms', 'thick', 'shins', 'hands', 'feet', 'head')]
    pos, S = {}, {}
    sc = lambda x, y, z: np.diag([x, y, z]).astype(float)

    def along(d, l, t):
        d = unit(d)
        return np.eye(3) * t + np.outer(d, d) * (l - t)
    for n, p in zip(names, parents):
        b = where[n]
        k = n[:-1] if n[-2:] in ('_R', '_L') else n
        if p < 0:
            pos[n], S[n] = b * [1, legs, 1], sc(wide, trunk, deep)
            continue
        q = names[p]
        off = b - where[q]
        if k in ('thigh_',):
            pos[n] = pos[q] + off * [wide, legs, 1]
            S[n] = sc(shins, legs, shins)
        elif k in ('knee_', 'hem_'):
            pos[n] = pos[q] + off * [1, legs, 1]
            S[n] = sc(shins, legs, shins)
        elif k == 'foot_':
            pos[n] = pos[q] + off * [1, legs, 1]
            pos[n][1] = where[n][1] * feet
            S[n] = np.eye(3) * feet
        elif k == 'toe_':
            pos[n], S[n] = pos[q] + off * feet, np.eye(3) * feet
        elif k == 'arm_':
            pos[n] = pos[q] + off * [wide, trunk, deep]
            S[n] = along(where['elbow' + n[3:]] - b, arms, thick)
        elif k == 'elbow_':
            pos[n], S[n] = pos[q] + off * arms, along(where['hand' + n[5:]] - b, arms, thick)
        elif k == 'hand_':
            pos[n], S[n] = pos[q] + off * arms, np.eye(3) * hands
        elif k.startswith(('finger', 'thumb')):
            pos[n], S[n] = pos[q] + off * hands, np.eye(3) * hands
        elif n == 'head':
            pos[n], S[n] = pos[q] + off * [1, trunk, 1], np.eye(3) * head
        elif on_head(q):
            pos[n], S[n] = pos[q] + off * head, np.eye(3) * head
        else:
            pos[n], S[n] = pos[q] + off * [wide, trunk, deep], sc(wide, trunk, deep)
    return pos, S


def by_trunk(q):
    """a cape or collar lies over the shoulders: its size follows the chest, though it moves with the arms"""
    q.fit = weights(len(q.v), chest=1.)
    return q


def refit(v, w, pos, S):
    out = np.zeros_like(v)
    for i, n in enumerate(names):
        m = w[:, i] > 0
        if m.any():
            out[m] += w[m, i:i + 1] * (pos[n] + (v[m] - where[n]) @ S[n].T)
    return out / w.sum(1, keepdims=True)


def finish(name, parts, size={}, face=None):
    """parts -> NAME.glb and NAME.png. face: a sheet of (points rows x columns, picture coordinates 0..1) that carries the white lines"""
    arm = [i for i, n in enumerate(T.names) if n.split('_')[0] in ('collar', 'arm', 'elbow', 'hand', 'finger', 'thumb')]
    for q in parts:
        if q.w[:, arm].sum() > .7 * q.w.sum():
            q.apart = 'arm'
    pos, S = measure(**size)
    T.assemble(name, parts, pos, lambda v, w: refit(v, w, pos, S), face and [(refit(P.reshape(-1, 3), weights(P[..., 0].size, head=1.), pos, S).reshape(P.shape), uv) for P, uv in face])


def flat_face(z, y, wide, lean=0., bend=0.):
    """the usual square, `wide` cm, standing at (y, z), leaning back; bent round the cheeks if wanted"""
    x = np.linspace(-.5, .5, 5)
    rows = []
    for v in (.5, -.5):
        rows.append(np.stack([x * wide, np.full(5, y + v * wide * np.cos(lean)), z + v * wide * np.sin(lean) + bend * (2 * x) ** 2], 1))
    # a traveler looks to -Z, so the one who sees it has +X on the left
    uv = np.stack(np.broadcast_arrays(.5 - x[None, :], np.array([[0.], [1.]])), -1)
    return [(np.array(rows), uv)]

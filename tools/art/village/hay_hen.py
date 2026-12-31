"""One hen of the hay barn, modelled as distance functions in centimetres and skinned: every piece of it is closed, there is nothing to look into from behind or below.
hay_life.py puts it into life.glb. It looks along +z and stands on zero, 0.46 m high with its mop.
A corner says in UV2: x its part * 100 + its light * 100, y how much of the movement it shares * 100 (game/village/hay/hen.gdshader bends it). UV: feathers, v runs to their tips.
It has a mop of feathers on its head like the old crested kinds: nobody sees a face, an eye or a beak, for there is none."""
import numpy as np

from sdfkit import Noise, cone, ellipsoid, mesh, normals_of, occlusion, smin, step

BODY, HEAD, LEG_L, LEG_R, WING_L, WING_R, CREST, TAIL = range(8)
A = lambda *a: np.array(a, float)
unit = lambda v: v / np.linalg.norm(v)
N = Noise(5)
CROWN = A(0, 42.0, 19.2)                                        # the middle of the mop


def lock(p, q, r, k=.5):
    """a feather or a lock of them along the points q, r thick at each"""
    d = cone(p, q[0], q[1], r[0], r[1])
    for i in range(1, len(q) - 1):
        d = smin(d, cone(p, q[i], q[i + 1], r[i], r[i + 1]), k)
    return d


def flat_feather(p, a, o, w, long, wide, thick=.62):
    """a broad stiff feather from a along o, w is across it: it bends back a little and ends round"""
    n = np.cross(o, w)
    q = p - a
    x, y, z = q @ w, q @ o, q @ n
    z = z + .012 * y ** 2
    f = np.clip(y / long, 0, 1)
    half = wide * (.45 + .75 * f - .25 * f ** 3)
    return np.sqrt((x * thick / half) ** 2 + (np.maximum(np.abs(y - long * .5) - long * .5 + half, 0) * thick / half) ** 2 + z ** 2) - thick


g = np.random.default_rng(6)
FAN = []
for t in np.linspace(-1, 1, 7):                                  # its tail stands up like a hand of cards
    o = unit(A(t * .52, 1. - .16 * abs(t), -.72 - .10 * (abs(t) < .2)))
    w = unit(np.cross(o, unit(A(t * .55, .55, 1.))))
    FAN.append((A(t * 2.6, 27.5, -15.5), o, w, 17.5 - 3.2 * abs(t) + g.uniform(-.6, .6), 2.5))
COLLAR = []                                                      # long feathers from the neck over the shoulders
for k in range(17):
    a = (k + .3 * g.random()) / 17 * 2 * np.pi
    c, s = np.cos(a), np.sin(a)                                    # s > 0: in front
    l = g.uniform(.85, 1.12)
    COLLAR.append(([A(c * 4.2, 38.0 + g.uniform(-1, 1), 16.2 + s * 4.0), A(c * 6.5, 32.2 - s, 12.6 + s * 6.4), A(c * 9.4 * l, 26.6 - 1.6 * s - g.uniform(0, 1.5), 7.2 + s * (9.6 if s > 0 else 8.2) * l)], [1.0, 1.75, .55]))
MOP = []
for n, out, top, drop in ((15, 6.3, 2.0, 7.4), (13, 5.4, 3.3, 5.0), (10, 3.9, 4.3, 2.4), (5, 1.8, 4.9, .2)):
    for k in range(n):
        a = (k + .45 * g.random()) / n * 2 * np.pi + out
        o = A(np.cos(a), 0, np.sin(a))
        front = max(o[2], 0)                                        # in front, where others have a face, they hang lowest
        l = g.uniform(.82, 1.16)
        w = A(-o[2], 0, o[0]) * g.normal() * .7                     # none falls quite straight
        e = CROWN + o * out * l + w - A(0, (drop + 1.8 * front) * l - top, 0)
        MOP.append(([CROWN + o * out * .18 + A(0, top * .9, 0), CROWN + o * out * .66 + A(0, top + .35, 0), CROWN + o * out * (.98 + .04 * l) + w * .5 + A(0, top - drop * .42, 0), e], [1.0, 1.2, .95, .16]))


def tail(p):
    d = 99.
    for f in FAN:
        d = np.minimum(d, flat_feather(p, *f))
    return d


def mop(p):
    d = ellipsoid(p, CROWN + A(0, .0, -.2), (4.7, 4.6, 4.9))
    for q in MOP:
        d = smin(d, lock(p, *q), .12)
    return d


def trunk(p):
    d = smin(ellipsoid(p, (0, 24.2, 5.5), (9.6, 9.8, 11.2)), ellipsoid(p, (0, 25.4, -6.5), (10.2, 9.4, 12.6)), 4.)
    d = smin(d, ellipsoid(p, (0, 18.5, -5.5), (8.4, 6.2, 9.5)), 3.5)            # down, under it and behind
    d = smin(d, cone(p, (0, 27.5, -13), (0, 34, -19.5), 6.2, 3.0), 3.5)
    d = smin(d, cone(p, (0, 28, 9.5), (0, 40, 17.5), 6.8, 3.9), 3.)
    return d + (N.fbm(p + 90, .22, 3) - .5) * 1.5 + .16 * np.sin(p[..., 2] * 1.9 + 2.2 * N(p + 50, .3)) * step(20., 15., np.abs(p[..., 2]))


def body(p):
    d = trunk(p)
    for q in COLLAR:
        d = smin(d, lock(p, *q), .7)
    return smin(d, tail(p), 1.0)


def wing(p):
    """the left one is the right one in a mirror. It lies on its side, its long feathers one over the other"""
    d = ellipsoid(p, (9.4, 26.6, -.5), (2.3, 5.6, 9.2))
    for k in range(6):
        t = k / 5
        a = A(10.6 - .5 * t, 28.8 - 6.0 * t, -3.0 + 2.8 * t)
        b = A(6.4 + 2.0 * t, 29.4 - 9.0 * t, -21.0 + 12.5 * t)
        d = smin(d, lock(p, [a, (a + b) / 2 + A(.7, -.3, 0), b], [1.5, 1.45, .45]), .35)
    for k in range(5):
        t = k / 4
        a = A(10.4, 29.5 - 4.6 * t, 4.0 - .5 * t)
        d = smin(d, lock(p, [a, a + A(1.1, -1.4 - .6 * t, -4.6), a + A(.9, -2.9 - 1.1 * t, -8.2)], [1.6, 1.5, .5]), .35)
    return d


def leg(p):
    d = smin(ellipsoid(p, (5, 17.6, -1.2), (4.3, 5.0, 5.0)), cone(p, (5, 15.5, -1.0), (5, 10.2, -.7), 3.1, 1.35), 1.5) + (N.fbm(p + 30, .45, 2) - .5) * .8
    for k in range(7):                                            # feathers down over the shank
        a = k / 7 * 2 * np.pi
        o = A(np.cos(a), 0, np.sin(a))
        d = smin(d, lock(p, [A(5, 15.4, -1) + o * 2.6, A(5, 11.8, -.8) + o * 2.0, A(5, 9.0 + .8 * (k % 2), -.7) + o * 1.5], [1.0, .9, .3]), .4)
    s = cone(p, (5, 11, -.7), (5, 1.5, .3), .95, .80)
    s = s + .06 * np.sin(p[..., 1] * 5.)                           # scales
    for t, l in ((-.55, 5.6), (0., 6.6), (.55, 5.6), (np.pi - .25, 3.0)):
        o = A(np.sin(t), 0, np.cos(t))
        m = A(5, 1.1, .4)
        s = smin(s, lock(p, [m, m + o * l * .55 + A(0, .15, 0), m + o * l * .86 - A(0, .35, 0), m + o * l * 1.08 - A(0, .75, 0)], [.80, .66, .50, .16]), .3)
    return smin(d, s, .4)


def share(v):
    """how much a place goes with the head: nothing at the shoulders, all of it from the upper neck on"""
    return step(.0, 1., ((v - A(0, 29.5, 9.5)) @ unit(A(0, 13, 5))) / 7.5)


def around(v, mid, a, b, r):
    """the angle round an axis, as metres on a skin r away. For the three corners of a triangle on the same side of the seam"""
    q = v - mid
    k = np.arctan2(q @ a, q @ b)
    k = k + 2 * np.pi * np.round((k[:, :1] - k) / (2 * np.pi))
    return k * r


def pieces(few=1.):
    """[(corners, their way out, triangles as numbers of corners, part of each triangle, share, light, uv (n, 3, 2))]"""
    out = []
    for f, lo, hi, cell, many, part in ((body, (-14, 9, -31), (14, 49, 30), .44, 2700, BODY), (mop, (-10, 30, 8), (10, 50, 31), .26, 1500, CREST), (wing, (5, 14, -24), (15, 34, 12), .36, 420, WING_R), (leg, (-1, -1, -8), (11, 24, 9), .30, 560, LEG_R)):
        v, t = mesh(f, lo, hi, cell, int(many * few))
        flip = np.einsum('ij,ij->', v[t[:, 0]], np.cross(v[t[:, 1]], v[t[:, 2]])) < 0
        t = t[:, ::-1] if flip else t
        n = normals_of(f, v, .12)
        whole = lambda p: np.minimum(np.minimum(body(p), wing(p * [np.sign(1), 1, 1])), leg(p)) if part != CREST else np.minimum(trunk(p), mop(p))
        light = .30 + .70 * occlusion(whole, v + n * .1, n, 1.8 if part == CREST else 3.0, 1. if part == CREST else .8)
        light *= .74 + .26 * step(9., 27., v[:, 1])
        p = v[t]
        m = p.mean(1)
        s = np.zeros(len(v))
        part_ = np.full(len(t), part)
        if part == BODY:
            s = share(v)
            part_ = np.where((s[t] > 0).any(1), HEAD, BODY)
            part_[(tail(m) < trunk(m)) & (m[:, 2] < -14)] = TAIL
        up, side, ahead = A(0, 1, 0), A(1, 0, 0), A(0, 0, 1)
        uv = np.stack([around(p, A(0, 24, 0), side, up, .10), .30 - p[..., 2] * .01], -1)
        for k in np.unique(part_):
            i = part_ == k
            if k == TAIL:
                uv[i] = np.stack([p[i][..., 0] * .01, p[i][..., 1] * .01], -1)
            elif k in (HEAD, CREST):
                uv[i] = np.stack([around(p[i], CROWN - A(0, 0, 3.0 if k == HEAD else 0), side, ahead, .055), .5 - p[i][..., 1] * .01], -1)
            elif k == WING_R:
                uv[i] = np.stack([p[i][..., 1] * .01, .30 - p[i][..., 2] * .01], -1)
            elif k == LEG_R:
                uv[i] = np.stack([around(p[i], A(5, 0, -.5), side, ahead, .03), .19 - p[i][..., 1] * .01], -1)
        if part != BODY:
            s = s + 1.
        out.append((v * .01, n, t, part_, s, light, uv))
        if part in (LEG_R, WING_R):
            out.append((v * [-.01, .01, .01], n * [-1, 1, 1], t[:, ::-1], part_ - 1, s, light, uv[:, ::-1]))
    return out


def put(glb, name, mat, few=1.):
    V, N_, U, W, T, at = [], [], [], [], [], 0
    for v, n, t, part, s, light, uv in pieces(few):
        w = np.stack([part[:, None] * 100 + np.round(np.clip(light[t], 0, .99) * 100), np.round(s[t] * 100)], -1)
        k = np.concatenate([t[..., None], np.round(uv * 1000), w], -1).reshape(-1, 5).astype(np.int64)
        _, first, one = np.unique(k, axis=0, return_index=True, return_inverse=True)
        i = t.reshape(-1)[first]
        V.append(v[i]), N_.append(n[i]), U.append(uv.reshape(-1, 2)[first]), W.append(w.reshape(-1, 2)[first]), T.append(one.reshape(-1, 3) + at)
        at += len(i)
    V, N_, U, W, T = (np.concatenate(x) for x in (V, N_, U, W, T))
    glb.add(name, V, N_, U, T, mat, colours=np.ones((len(V), 4)), uv2=W)
    print('%-10s %5d triangles, %5d corners' % (name, len(T), len(V)))

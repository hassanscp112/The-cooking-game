"""The old road: flat stones of all shapes laid close together, worn down where the wheels go, some lost, the edge held by standing stones."""
import numpy as np
from scipy.spatial import Voronoi

import layout as at
from kit import Shape, step, unit

MID = at.road.at(np.array([[1., 11.5]]))[0][0]


def facing(p):
    """above 0 when the corners run so that the face looks up"""
    q = np.roll(p, -1, 0)
    return (p[:, 2] * q[:, 0] - p[:, 0] * q[:, 2]).sum()


def slab(s, top, low, inset, seed, shade, mud, moss, see, tile=2.):
    """one stone. top, low: (n, 3) the same corners above and in the earth; its upper edge is worn round by `inset`"""
    g = np.random.default_rng(seed)
    n = len(top)
    if facing(top) < 0:
        top, low, see = top[::-1], low[::-1], see[::-1]
    m = top.mean(0)
    up = m + (top - m) * (1 - inset / np.maximum(np.linalg.norm(top - m, axis=1, keepdims=True), .05))
    side = low + (top - low) * .72
    a = g.random() * 6.28
    R, off = np.array([[np.cos(a), -np.sin(a)], [np.sin(a), np.cos(a)]]), g.random(2)
    flat = lambda p: (p[:, [0, 2]] - m[[0, 2]]) @ R.T / tile + off
    c = lambda r, w, z: np.stack([np.full(n, r), np.full(n, w), np.full(n, z), see], 1)
    k = np.arange(n)
    j = (k + 1) % n
    fan = [[0, i, i + 1] for i in range(1, n - 1)]
    s.mesh(up, fan, flat(up), c(shade, mud, moss))
    v, u = np.concatenate([up, side]), np.concatenate([flat(up), flat(side) + (flat(side) - flat(up)) * .8])
    s.mesh(v, np.concatenate([np.stack([k, n + k, n + j], 1), np.stack([k, n + j, j], 1)]), u, np.concatenate([c(shade, mud, moss), c(shade * .42, max(mud, .3), min(moss + .35, 1.))]))


def cells(s0, s1, gap, seed):
    """polygons in road measure: along, beside"""
    g = np.random.default_rng(seed)
    lanes = int(round((2 * at.HALF + .5) / (gap * .92)))
    rows = int((s1 - s0) / gap)
    p = np.array([[s0 + (i + .5 * (j % 2)) * gap, -at.HALF - .25 + (j + .5) * (2 * at.HALF + .5) / lanes] for i in range(rows) for j in range(-1, lanes + 1)])
    p = p + (g.random(p.shape) - .5) * gap * .78
    p = p[g.random(len(p)) > .10]                                         # one stone less makes its neighbours bigger
    v = Voronoi(p)
    for i, r in enumerate(v.point_region):
        r = v.regions[r]
        if -1 in r or not r:
            continue
        q = v.vertices[r]
        m = q.mean(0)
        if abs(m[1]) > at.HALF + .30 or not s0 + gap < m[0] < s1 - gap or np.abs(q - m).max() > gap * 1.5:
            continue
        a = np.argsort(np.arctan2(q[:, 1] - m[1], q[:, 0] - m[0]))
        q = q[a]
        keep = np.linalg.norm(q - np.roll(q, 1, 0), axis=1) > gap * .20        # no corner too close to the next
        if keep.sum() >= 4:
            yield q[keep], m


def world(q):
    return at.road.point(q[:, 0], q[:, 1])


GATES = sorted(float(at.road.at([g['near']])[0][0]) for g in at.L['gates'])
LONG = 13.                                      # so long is one piece of the road that gets drawn or not


def ask(what, p, otherwise=False):
    """another land that paves with this file has a layout of its own, which need not know everything"""
    f = getattr(at, what, None)
    return f(np.atleast_2d(p))[0] if f else otherwise


def road():
    """the road in pieces: the camp's, and as many as it takes to both gates and a little further"""
    out = []
    lost = at.N3
    parts = [(MID - 13, MID + 15, .47)]
    for a, b in ((GATES[0] - 12, MID - 12.6), (MID + 14.6, GATES[1] + 12)):
        n = int(np.ceil((b - a) / LONG))
        parts += [(a + (b - a) * k / n - .3 * (k > 0), a + (b - a) * (k + 1) / n + .3 * (k < n - 1), .50) for k in range(n)]
    for part, (s0, s1, gap) in enumerate(parts):
        s = Shape()
        g = np.random.default_rng(40 + part)
        P, Q = [], []
        for q, m in cells(s0, s1, gap, 60 + part):
            hole = lost.fbm(np.array([[m[0] * .8 + 9, 3., m[1] * .8 + 20]]), .8, 2)[0]
            edge = step(at.HALF - .55, at.HALF + .25, abs(m[1]))
            if g.random() < .015 + .60 * edge ** 2 + .95 * step(.68, .75, hole - .05 * (part > 0)):
                continue
            c = q.mean(0)
            q = c + (q - c) * (1 - np.minimum(.030 / np.maximum(np.linalg.norm(q - c, axis=1), .1), .4))[:, None]
            P.append(q), Q.append(m)
        where = [world(q) for q in P]
        flat = np.concatenate(where)
        y, see = at.height(flat), None
        see = at.seen(np.stack([flat[:, 0], y + .03, flat[:, 1]], 1))
        green = at.N2.fbm(at.lift(np.array([w.mean(0) for w in where]), 14.), .55, 2)
        i0 = 0
        for i, (w, m) in enumerate(zip(where, Q)):
            n = len(w)
            yy, ss = y[i0:i0 + n], see[i0:i0 + n]
            i0 += n
            c = w.mean(0)
            if ask('banks', c):                               # between the steep banks at the east gate a stone stays flat and the bank lies over its edge
                yy = np.minimum(yy, yy.min() + .04)
            tip = (w - c) @ (g.normal(size=2) * .035)
            wheel = min(abs(abs(m[1]) - at.WHEEL) / .22, 1)
            top = np.stack([w[:, 0], yy.mean() + (yy - yy.mean()) * .7 + tip + g.normal() * .008 - .012 * (g.random() < .15), w[:, 1]], 1)
            edge = step(at.HALF - .7, at.HALF + .1, abs(m[1]))
            shade = np.clip(.66 + .30 * g.random() + .08 * (1 - wheel), 0, 1)
            moss = np.clip(step(.52, .66, green[i]) * .55 + .45 * edge * (g.random() < .6), 0, 1) * wheel
            mud = .42 * (g.random() < .16) + .30 * edge * (g.random() < .5)
            if at.past([c])[0] < at.BEYOND['stones']:                # from there on lie the next land's
                slab(s, top, top - [0, .085, 0], .035, 700 + i + 1000 * part, shade, mud, moss, ss)
        kerb(s, s0, s1, 91 + part)
        out.append(s)
    return out


def kerb(s, s0, s1, seed=91):
    """standing stones along both edges; the far side's are higher, so the road has a rim in the picture. None where carts and feet leave the road"""
    g = np.random.default_rng(seed)
    for side in (-1, 1):
        far = side == at.FAR
        x = s0 + .5
        while x < s1 - .8:
            long, thick, high = .34 + .34 * g.random(), .14 + .08 * g.random(), (.12 + .12 * g.random()) if far else (.02 + .035 * g.random())
            m = np.array([x + long / 2, side * (at.HALF + .13 + g.normal() * .025)])
            x += long + .03 + .05 * g.random()
            p = world(m[None])
            gone = at.N1.fbm(at.lift(p, 30.), .5, 2)[0]
            if g.random() < .10 or gone > .63 or abs(at.track.at(p)[1][0]) < at.TRACK_HALF + .35 or (not far and abs(p[0, 0] - .5) < 1.0):
                continue
            q = m + np.array([[-.5, -.5], [.5, -.5], [.5, .5], [-.5, .5]]) * [long, thick] * (1 + .16 * g.normal(size=(4, 2)))
            w = world(q)
            y = at.height(w).mean()
            if ask('banks', p):
                y = min(y, float(at.height(world(np.array([[m[0], side * (at.HALF - .25)]])))[0]) + .02)
            lean = (q[:, 1] - m[1]) * g.normal() * .25 + (q[:, 0] - m[0]) * g.normal() * .07
            top = np.stack([w[:, 0], y + high + lean, w[:, 1]], 1)
            low = top - [0, high + .12, 0]
            see = at.seen(top + [0, .02, 0])
            shade, moss = .74 + .24 * g.random(), .35 + .5 * (g.random() < .4)
            if ask('past', p, -99) < getattr(at, 'BEYOND', {}).get('stones', 0):
                slab(s, top, low, .03, 1900 + int(x * 10), shade, 0., moss, see)

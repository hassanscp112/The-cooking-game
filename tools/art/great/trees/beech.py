"""One grown beech of the first forest, as it stands deep in the wood: 30 to 34 m, 94 cm thick, bare for the lowest third.
   python3 beech.py shapes     only the shapes, the pictures stay
   python3 beech.py            writes game/assets/great/trees/beech_0.glb to beech_2.glb, beech_bark.png, beech_bark_way.png, beech_leaves.png"""
import sys, os
import numpy as np
from wood import *
import bark, sprays

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../../../game/assets/great/trees'))
SEED, SEEDS, THICK = 11, (11, 23, 38), .47
TALL, BARE, WIDE = 33., 11.6, 6.4                              # of the one being made, see measure()
ROUND = 2 * np.pi * THICK                                      # the bark's picture is so wide, and goes from bark.LOW to bark.HIGH


def measure(seed):
    """no two stand alike: each seed has its own height, bare length, width and lean"""
    global TALL, BARE, WIDE
    g = np.random.default_rng(seed + 1000)
    TALL, BARE, WIDE = g.uniform(30.5, 34.5), g.uniform(9.6, 12.6), g.uniform(6.3, 7.7)


def grow(seed):
    """Limbs leave the trunk steeply from a third of its height, part two or three times and fan out under the sky. Leaves live in thin floors at their ends, with sky between."""
    measure(seed)
    g = np.random.default_rng(seed)
    s = Skeleton()
    # the trunk: nearly straight, with the slow bends of a tree that looked for light twice; at the top it is one riser among others
    a0, lean = g.random() * 2 * np.pi, g.uniform(.2, .9)
    off = lambda y: np.array([np.cos(a0), np.sin(a0)]) * lean * (y / 20) ** 1.5 + .17 * np.array([np.sin(y * .37 + seed), np.cos(y * .29 + seed * 2)]) * min(y / 6, 1)
    top = TALL * .89
    way = smooth_way([(0, -.6, 0), (.01, 1.2, .01)] + [(off(y)[0], y, off(y)[1]) for y in (4.5, 8, 11, 14, 17, 20, 23, 26, top)], .34)
    trunk = s.line(way)
    high = way[:, 1]
    on = lambda y: int(np.argmin(np.abs(high - y)))
    fixed = len(trunk)
    mid = lambda y: np.array([np.interp(y, high, way[:, 0]), y, np.interp(y, high, way[:, 2])])
    w1, w2 = g.random(2) * 2 * np.pi

    def rim(a, y):
        """how far the crown reaches at this height on this side: narrow where it begins, widest at two thirds, a low dome above"""
        q = np.clip((y - BARE) / (TALL - BARE), 0, 1)
        return WIDE * np.interp(q, [0, .2, .42, .62, .80, .93, 1], [.35, .66, .90, 1., .90, .62, .2]) * (1 + .20 * np.sin(a + w1) + .13 * np.sin(a * 3 + w2))
    floors = []                                                # (middle, how wide, which way it leans)

    def arm(k, foot, a, out0, rise0, end_y, deep):
        """one limb from node k to the rim of the crown, its forks with it"""
        e = np.array([np.cos(a), 0, np.sin(a)])
        side = np.cross(UP, e)
        end = mid(end_y) + e * rim(a, end_y) * g.uniform(.80, 1.0)
        d = end - foot
        flat = np.linalg.norm(d[[0, 2]])
        wob = side * g.normal(0, .07, 3)[:, None] * flat
        pts = [foot, foot + d * [.22, .32, .22] + wob[0], foot + d * [.50, .64, .50] + wob[1], foot + d * [.78, .88, .78] + wob[2], end]
        ids = s.line(smooth_way(pts, .34)[1:], k)
        m = len(ids)
        for t in np.arange(.34 if deep else .48, 1.01, .95 / max(m * .34, 1.3)):      # floors of leaves along its outer half
            c = s.p[ids[min(m - 1, int(t * m))]] + side * g.normal(0, .55) + UP * g.uniform(-.1, .30)
            floors.append((c, g.uniform(1.0, 1.8) * (.80 + .3 * t), e))
        if deep < 2:
            for t in ((.26, .48, .68) if deep == 0 else (.45,)):
                if deep and g.random() < .35:
                    continue
                i = ids[int((t + g.uniform(-.06, .06)) * m)]
                turn = (1 if (t < .4) ^ (flip[0] % 2 == 0) else -1) * g.uniform(.42, .85) / (1 + .4 * deep)
                flip[0] += 1
                arm(i, s.p[i], a + turn, 0, 0, min(end_y + g.uniform(-2.2, 1.8), TALL - .6), deep + 1)
    flip = [0]
    n = int(g.integers(9, 12))
    for i in range(n):
        q = (i + g.random() * .6) / n
        y = BARE + (top - 3.5 - BARE) * q ** 1.05
        a = i * 2.39996 + g.normal(0, .30) + w1
        k = on(y)
        arm(k, way[k], a, 0, 0, min(y + g.uniform(5.2, 8.5) * (1.05 - .45 * q), TALL - g.uniform(.5, 1.6)), 0 if q < .8 else 1)
    for a in g.random() * 6 + np.array([0, 2.2, 4.1]):
        floors.append((way[-1] + np.array([np.cos(a) * .9, g.uniform(-.5, .5), np.sin(a) * .9]), 1.3, np.array([np.cos(a), 0, np.sin(a)])))
    # air only in thin floors, none close over another
    kept = []
    for i in g.permutation(len(floors)):
        c, r, e = floors[i]
        if all(np.linalg.norm((c - o)[[0, 2]]) > .56 * (r + z) or abs(c[1] - o[1]) > .85 for o, z, _ in kept):
            kept.append((c, r, e))
    p = []
    for c, r, e in kept:
        m = int(17 * r * r)
        a, k = g.random(m) * 2 * np.pi, np.sqrt(g.random(m)) * r
        d = np.stack([np.cos(a) * k, g.normal(0, .07, m), np.sin(a) * k], 1)
        d[:, 1] -= (d @ e) * .16 + .05 * k * k                  # hangs a little outwards and at its rim
        p.append(c + d)
    p = np.vstack(p)
    print('limbs', n, 'floors', len(kept), 'of', len(floors), 'free places', len(p))
    s.fill(p, lift=.0, first=on(BARE - .5), near=.29, seed=seed, reach=2.2)
    # a few thin boughs that live in the shade below the crown, flat as a hand
    for _ in range(int(g.integers(2, 5))):
        y, a, long = g.uniform(.58, .95) * BARE, g.random() * 2 * np.pi, g.uniform(1.2, 2.9)
        e = np.array([np.cos(a), 0, np.sin(a)])
        k = on(y)
        c = np.cross(UP, e)
        ids = s.line(smooth_way([way[k], way[k] + e * long * .4 + UP * long * .16, way[k] + e * long * .75 + UP * long * .17 + c * .15, way[k] + e * long + UP * long * .08 + c * .1], .3)[1:], k)
        for j in range(3, len(ids), 1):
            b = s.p[ids[j]]
            o = (-1) ** j
            s.line([b + (e * .62 + c * o * .72) * .32 * (1 + t) + UP * .02 for t in range(2)], ids[j])
    s.finish(2, fixed)
    t = np.interp(high / TALL * 33, [-.6, .0, .5, 1.3, 4, 8, 12, 17, 22, 27, 31], np.array([.98, .68, .55, .47, .435, .40, .365, .27, .17, .08, .03]) * THICK / .47)
    s.thickness(on(BARE), .34)
    for c in range(fixed):                                     # a trunk gets thinner slowly, whatever leaves it
        s.r[c] = t[c]
    for c in range(fixed, len(s.p)):
        s.r[c] = min(s.r[c] * (1 + .45 * step(.015, .05, s.r[c])), s.r[s.up[c]] * .80 if s.up[c] < fixed else s.r[s.up[c]])
    return s, way, t, fixed


def roots(seed):
    """roots that grip the ground: strong and weak ones in turn, no two alike, narrow and high where they leave the trunk. The strong ones part into two"""
    g = np.random.default_rng(seed + 50)
    out, ways = [], []
    n = 9
    gaps = g.uniform(.6, 1.4, n)
    at = np.cumsum(gaps) / gaps.sum() * 2 * np.pi + g.random() * 6
    for i, a in enumerate(at):
        e = np.array([np.cos(a), 0, np.sin(a)])
        room = min(at[i] - at[i - 1] if i else at[0] - at[-1] + 2 * np.pi, at[(i + 1) % n] - a if i < n - 1 else at[0] - a + 2 * np.pi)      # to its nearer neighbour
        c = np.cross(UP, e) * np.clip(g.normal(0, .5), -.8, .8) * min(1, room / .7)
        big = (1.16 if i % 2 else .74) * g.uniform(.86, 1.14)
        k = lambda far, high, off: e * far + c * off + UP * (high + .035 * g.normal())
        p = smooth_way([k(.12, 1.15 * big, 0), k(.38, .60 * big, 0), k(.68, .25 * big, .04), k(.98 * big + .1, .10, .20), k(1.32 * big + .1, .035, .42), k(1.68 * big + .1, -.10, .60), k(2.1 * big + .1, -.46, .8)], .10)
        r = np.interp(np.linspace(0, 1, len(p)), [0, .22, .38, .55, .75, 1], np.array([.13, .185, .150, .105, .066, .03]) * big ** .7)
        r *= 1 + .10 * np.sin(np.arange(len(p)) * .55 + a * 5) * step(.3, .6, np.linspace(0, 1, len(p)))
        out.append((p - UP * .035, r, .38))
        ways.append((a, big))
        if big > 1. and room > .62:
            m = int(len(p) * .46)
            o = np.cross(UP, e) * (1 if g.random() < .5 else -1)
            q = smooth_way([p[m - 2], p[m] + e * .17 + o * .10, p[m] + e * .45 + o * .30 - UP * .05, p[m] + e * .74 + o * .40 - UP * .16, p[m] + e * 1.0 + o * .46 - UP * .46], .10)
            out.append((q, np.linspace(r[m] * .80, .028, len(q)), .07))
    return out, ways


def build(seed=SEED):
    s, way, thick, fixed = grow(seed)
    chains = s.chains()
    root, ways = roots(seed)
    room = Room(seed + 9)
    body, thin = [(way, thick, .1)] + root, []
    for c in chains:
        if c[0] == 0:
            continue
        r = s.r[c].copy()
        r[0] = r[1]
        p = s.p[c]
        fat = r > .085
        k = len(r) if fat.all() else int(np.argmin(fat))       # so far it is part of the one body
        if k > 2:
            q = r[:k].copy()
            q[:3] *= [1.28, 1.14, 1.05]                        # a collar where it leaves
            body.append((p[:k], q, .55 * r[1] + .03))
            if k < len(r):
                thin.append((p[k - 2:], r[k - 2:]))
        else:
            thin.append((p, r))
    v, t = carve(body, .04)
    top = lambda y: np.stack([np.interp(y, way[:, 1], way[:, i]) for i in (0, 2)], 1)
    off = v[:, [0, 2]] - top(v[:, 1])
    a, rad = np.arctan2(off[:, 1], off[:, 0]), np.linalg.norm(off, axis=1)
    n = faces_out(v, t)
    # the strong roots go on as ribs up the trunk; and no trunk is a pipe
    rib = sum(b * np.exp(-((a - w + np.pi) % (2 * np.pi) - np.pi) ** 2 / .05) for w, b in ways)
    is_trunk = step(1.5, .8, rad)
    much = is_trunk * step(.1, 1.0, v[:, 1]) * .060 * np.exp(-np.clip(v[:, 1] - .7, 0, 99) / 1.9) * (rib - .55)
    much += is_trunk * .016 * room(v * [1, .30, 1], .9) + .010 * room(v * [1, .5, 1], .35) * step(.05, .2, rad)
    marks = bark.scars(SEED)                                   # all beeches share one picture of bark
    u_, h_ = a / (2 * np.pi), v[:, 1]
    low = step(13.5, 12, h_) * is_trunk
    much += low * bark.swell(marks, u_, h_, ROUND)
    v = v + n * much[:, None]
    wood = {}
    for name, many in (('fine', 12000), ('plain', 1500)):
        wood[name] = (*plainer(v, t, many),)
    print('body', len(t), 'boughs', len(thin), 'nodes', len(s.p), 'power %.2f' % s.power)

    # leaves: flat sprays at the ends of the boughs, in floors over each other, tips hanging a little
    g = np.random.default_rng(seed + 20)
    inside = np.stack([np.interp(s.p[:, 1], way[:, 1], way[:, 0]), np.full(len(s.p), 0), np.interp(s.p[:, 1], way[:, 1], way[:, 2])], 1)
    at, along, nose, size, kind = [], [], [], [], []
    for i in range(fixed, len(s.p)):
        if s.r[i] > .014:
            continue
        d = unit(s.p[i] - s.p[s.up[i]])
        out = s.p[i] - inside[i]
        out[1] = 0
        q = np.clip((s.p[i, 1] - BARE) / (TALL - BARE), 0, 1)
        end = not s.kids[i]
        if not end and i % 5 > 0:
            continue
        for j in range((1 if i % 5 < 3 else 2) if end else 1):
            turn = (.25, -.75)[j] + g.normal(0, .25) if end else (1 if i % 2 else -1) * g.uniform(.6, 1.15)
            w = np.array([d[0], 0, d[2]]) + unit(out) * .35
            w = unit(w)
            w = w * np.cos(turn) + np.cross(UP, w) * np.sin(turn)
            rise = np.clip(.15 * d[1] + g.normal(-.02, .10) + .22 * step(.85, 1., q), -.4, .6)
            w = unit(w + UP * rise)
            roll = g.normal(0, .20)
            e = unit(np.cross(w, UP))
            f = np.cross(e, w)
            at.append(s.p[i] - w * .10 + UP * g.normal(0, .05))
            along.append(w); nose.append(unit(f * np.cos(roll) + e * np.sin(roll)))
            size.append(g.uniform(.85, 1.25) * (1. if end else .85)); kind.append(g.integers(sprays.MANY))
    at, along, nose, size, kind = map(np.array, (at, along, nose, size, kind))
    print('sprays', len(at))
    shade = Shade(np.vstack([at + along * size[:, None] * .5]), size ** 2 * .42)
    # deep in the crown it is too dark for leaves: there one sees the bare limbs
    sky = shade.sky(at + along * size[:, None] * .5)
    k = (sky > .05 + .05 * g.random(len(at))) | (at[:, 1] < BARE + .3)
    at, along, nose, size, kind = at[k], along[k], nose[k], size[k], kind[k]
    print('in the light', len(at))
    return s, way, thick, wood, thin, (at, along, nose, size, kind), shade, marks, inside


def wood_part(s, way, thick, body, thin, shade, seed, sides, least):
    """bark coordinates: across in parts of the picture's width, along in metres from its lowest edge"""
    v, t = body
    n = faces_out(v, t)
    fixed = len(way)
    # which bough each triangle belongs to: the trunk with its roots, or a limb
    lines = [(np.arange(fixed), 0)]
    seg_a, seg_b, own, base, start = [], [], [], [], []
    for c in s.chains():
        if c[0] == 0:
            a, b = way[:-1], way[1:]
            k = 0
        else:
            a, b = s.p[c[:-1]], s.p[c[1:]]
            k = len(lines)
            lines.append((c, k))
        long = np.linalg.norm(b - a, axis=1)
        seg_a.append(a); seg_b.append(b); own.append(np.full(len(a), k)); start.append(np.cumsum(long) - long)
        base.append(np.stack([s.r[c[:-1]] if k else thick[:-1], s.r[c[1:]] if k else thick[1:]], 1))
    a, b, own, start, rr = map(np.concatenate, (seg_a, seg_b, own, start, base))
    big = rr[:, 0] > .05
    a, b, own, start, rr = a[big], b[big], own[big], start[big], rr[big]
    mid = v[t].mean(1)
    _, near = cKDTree((a + b) / 2).query(mid, 24)
    ab = b - a

    def dist(p, j):
        w = p[:, None] - a[j]
        k = np.clip((w * ab[j]).sum(-1) / (ab[j] ** 2).sum(-1), 0, 1)
        return np.linalg.norm(w - ab[j] * k[..., None], axis=-1) - rr[j, 0], k
    d, _ = dist(mid, near)
    seg = near[np.arange(len(t)), d.argmin(1)]
    o = own[seg]
    o[(mid[:, 1] < BARE - 1.5) | (np.linalg.norm(mid[:, [0, 2]] - np.stack([np.interp(mid[:, 1], way[:, 1], way[:, i]) for i in (0, 2)], 1), axis=1) < np.interp(mid[:, 1], way[:, 1], thick) * 1.12)] = 0
    # every triangle on its own first, then those alike are put together again
    c = t.ravel()
    p, no, oo, sg = v[c], n[c], np.repeat(o, 3), np.repeat(seg, 3)
    uv = np.zeros((len(c), 2))
    tr = oo == 0
    ax = np.stack([np.interp(p[:, 1], way[:, 1], way[:, i]) for i in (0, 2)], 1)
    off = p[:, [0, 2]] - ax
    rad = np.linalg.norm(off, axis=1)
    r0 = np.interp(p[:, 1], way[:, 1], thick)
    uv[tr, 0] = (np.arctan2(off[:, 1], off[:, 0]) / (2 * np.pi))[tr]
    uv[tr, 1] = (p[:, 1] - np.clip(rad - r0 * 1.15, 0, 9) * .55 * step(3, 2, p[:, 1]))[tr]
    li = ~tr
    w = p[li] - a[sg[li]]
    dd = unit(ab[sg[li]])
    e = unit(np.cross(dd, [.0, .25, 1.]))
    f = np.cross(dd, e)
    al = (w * dd).sum(1)
    uv[li, 0] = np.arctan2((w * f).sum(1), (w * e).sum(1)) / (2 * np.pi)
    uv[li, 1] = start[sg[li]] + al + 100. * oo[li]
    u = uv[:, 0].reshape(-1, 3)
    u += np.round(u[:, :1] - u)                                # no triangle runs backwards round the trunk
    uv[:, 0] = u.ravel()
    wide = np.where(tr, 1., np.maximum(2 * np.pi * rr[sg, 0], .12) / ROUND)
    wide = wide.reshape(-1, 3).mean(1).repeat(3)
    uv[:, 0] *= wide
    VV, NN, UU, TT = [p], [no], [uv], [np.arange(len(p)).reshape(-1, 3)]
    off_ = len(p)
    for k, (q, r) in enumerate(thin):
        if r[0] < least:
            continue
        r = np.maximum(r, .005)
        far = len(r) if least < .01 else max(2, int((r > least * .5).sum()))
        q, r = q[:far], r[:far]
        if len(q) > 3:
            pick = np.unique(np.r_[np.arange(0, len(q), 2 if r[0] > .03 else 3), len(q) - 1])
            q, r = q[pick], r[pick]
        if len(q) < 2:
            continue
        pv, pn, pu, pt = tube(q, r, max(3, sides - (r[0] < .05) - 2 * (r[0] < .03)))
        pu = np.stack([pu[:, 0] * max(2 * np.pi * r[0], .1) / ROUND, pu[:, 1] + k * 7.3], 1)
        VV.append(pv); NN.append(pn); UU.append(pu); TT.append(pt + off_)
        off_ += len(pv)
    p, no, uv, t = map(np.vstack, (VV, NN, UU, TT))
    # boughs take their bark from the trunk between 4 and 12 m, there and back again
    hi = np.r_[oo == 0, np.zeros(len(p) - len(oo), bool)] & (p[:, 1] < bark.HIGH - .5)
    x = uv[~hi, 1] % 15.
    uv[~hi, 1] = 4.2 + np.abs(x - 7.5)
    uv[:, 1] = (bark.HIGH - uv[:, 1]) / (bark.HIGH - bark.LOW)
    sky = shade.sky(p + no * .25)
    sky *= .62 + .38 * step(-.9, .5, no[:, 1])
    sway = np.clip(np.linalg.norm(p[:, [0, 2]], axis=1) / 7, 0, 1) * step(8, 20, p[:, 1]) * .8
    col = np.stack([sky, 0 * sky, 0 * sky, sway], 1)
    key = np.round(np.hstack([p * 2000, no * 50, uv * 4000])).astype(np.int64)
    _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
    return p[first], no[first], uv[first], col[first], back.ravel()[t]


def leaf_part(leaves, shade, way, keep=1., bigger=1., seed=3):
    at, along, nose, size, kind = leaves
    g = np.random.default_rng(seed)
    luck = g.random(len(at))
    k = np.nonzero(luck < keep)[0]
    at, along, nose, size, kind, luck = at[k], along[k], nose[k], size[k] * bigger, kind[k], g.random(len(k))
    e = np.cross(along, nose)
    rows = np.array([0, .5, 1.])
    hang = g.uniform(.05, .26, len(k))
    V, N, U, C = [], [], [], []
    mid = np.array([0, BARE + (TALL - BARE) * .42, 0])
    box = np.array([sprays.box(i) for i in range(sprays.MANY)])[kind]
    for i, r in enumerate(rows):
        for j in (-.5, .5):
            p = at + along * (size * r)[:, None] + e * (size * j)[:, None] - UP * (size * hang * r * r)[:, None] - nose * (size * .10 * abs(j) * 2)[:, None] * 0
            V.append(p)
            out = unit((p - mid) * [1, .55, 1])
            N.append(unit(nose * .62 + out * .55 + UP * .25 + e * j * .5))
            U.append(np.stack([box[:, 0] + (box[:, 2] - box[:, 0]) * (j + .5), box[:, 3] + (box[:, 1] - box[:, 3]) * r], 1))
            C.append(np.stack([shade.sky(p), np.full(len(k), r * .7 + .3), luck, np.clip(np.linalg.norm(p[:, [0, 2]], axis=1) / 7, 0, 1) * .8 * step(8, 20, p[:, 1])], 1))
    m = len(k)
    V, N, U, C = (np.stack(x, 1).reshape(m * 6, -1) for x in (V, N, U, C))
    q = np.array([[0, 1, 2], [1, 3, 2], [2, 3, 4], [3, 5, 4]])
    return V, N, U, C, (q[None] + np.arange(m)[:, None, None] * 6).reshape(-1, 3)


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for i, seed in enumerate(SEEDS):
        s, way, thick, wood, thin, leaves, shade, marks, inside = build(seed)
        parts = [('wood_fine', *wood_part(s, way, thick, wood['fine'], thin, shade, seed, 6, .0080)), ('leaves_fine', *leaf_part(leaves, shade, way))]
        for p in parts:
            print(i, p[0], len(p[5]), 'triangles', p[1].min(0).round(1), p[1].max(0).round(1), 'sky %.2f..%.2f' % (p[4][:, 0].min(), p[4][:, 0].max()))
        save_glb(OUT + '/beech_%d.glb' % i, parts)
    if 'shapes' not in sys.argv:
        bark.beech(OUT, marks, ROUND, SEED)
        sprays.beech(OUT + '/beech_leaves.png')

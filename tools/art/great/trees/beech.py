"""One grown beech of the first forest, as it stands deep in the wood: 33 m, 94 cm thick, bare up to 12 m.
   python3 beech.py            writes game/assets/great/trees/beech.glb, beech_bark.png, beech_bark_way.png, beech_leaves.png"""
import sys, os
import numpy as np
from wood import *
import bark, sprays

OUT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../../../game/assets/great/trees'))
SEED, TALL, BARE, WIDE, THICK = 11, 33., 11.6, 7.6, .47
ROUND = 2 * np.pi * THICK                                      # the bark's picture is so wide, and goes from bark.LOW to bark.HIGH


def grow(seed):
    g = np.random.default_rng(seed)
    s = Skeleton()
    # the trunk: nearly straight, with the slow bends of a tree that looked for light twice
    way = smooth_way([(0, -.6, 0), (.02, 1.5, .01), (.16, 5, -.10), (.10, 9, -.30), (-.14, 13, -.28), (-.10, 17, .02), (.16, 20.5, .10), (.20, 24, -.10), (.45, 27.5, -.05), (.40, 30.5, .1)], .34)
    trunk = s.line(way)
    high = way[:, 1]
    on = lambda y: int(np.argmin(np.abs(high - y)))
    fixed = len(trunk)
    bend = g.normal(0, 1, (4, 3))

    def rim(a, q):
        """how wide the crown is at this height (0..1) on this side"""
        r = WIDE * np.sin(np.pi * np.clip(q * .83 + .13, 0, 1)) ** .75
        return r * (1 + .17 * np.sin(a * 2 + bend[0, 0] + q * 3) + .15 * np.sin(a * 3 + bend[1, 0] * 2 - q * 5))
    # limbs leave steeply, go up with the trunk for a while and only then lean out
    n = 12
    for i in range(n):
        q = (i + g.random() * .5) / n
        y = BARE - .3 + (26.0 - BARE) * q ** .92
        a = i * 2.39996 + g.normal(0, .28)
        e = np.array([np.cos(a), 0, np.sin(a)])
        side = np.cross(UP, e) * g.normal(0, .35)
        k = on(y)
        foot = way[k]
        up = g.uniform(3.4, 5.6) * (1.12 - .45 * q)
        long = rim(a, np.clip((y + up - BARE) / (TALL - BARE), 0, 1)) * g.uniform(.62, .90)
        s.line(smooth_way([foot, foot + e * long * .20 + UP * up * .34, foot + e * long * .52 + side + UP * up * .74, foot + e * long + side * 1.6 + UP * up], .34)[1:], k)
    # free air: in heaps with gaps of sky between them, flatter than wide, the larger ones further out. Each limb ends in some of them
    mid = lambda y: np.stack([np.interp(y, high, way[:, 0]), np.interp(y, high, way[:, 2])], -1)
    heaps = []
    for _ in range(4000):
        q, a = g.random() ** .85, g.random() * 2 * np.pi
        r = rim(a, q)
        k = g.random() ** .42
        size = g.uniform(1.15, 2.25) * (.72 + .28 * np.sin(np.pi * q))
        c = np.array([np.cos(a) * r * k, BARE + 1. + q * (TALL - BARE - 1.8), np.sin(a) * r * k])
        c[[0, 2]] += mid(c[1])
        if all(np.linalg.norm((c - o) * [1, 1.35, 1]) > .80 * (size + z) for o, z in heaps):
            heaps.append((c, size))
    p = []
    for c, z in heaps:
        m = int(34 * z ** 2.4)
        d = unit(g.normal(0, 1, (m, 3))) * g.random((m, 1)) ** .40 * z
        d[:, 1] = np.where(d[:, 1] > 0, d[:, 1] * .72, d[:, 1] * .38)      # flat below, round above
        p.append(c + d)
    p = np.vstack(p)
    print('heaps', len(heaps), 'free places', len(p))
    s.fill(p, lift=.07, first=on(BARE - .5), near=.50, seed=seed)
    # a few thin boughs that live in the shade below the crown, flat as a hand
    for y, a, long in ((10.6, 2.2, 2.6), (9.1, 4.9, 1.9), (11.3, .3, 3.1), (7.4, 3.3, 1.2)):
        e = np.array([np.cos(a), 0, np.sin(a)])
        k = on(y)
        c = np.cross(UP, e)
        ids = s.line(smooth_way([way[k], way[k] + e * long * .4 + UP * long * .16, way[k] + e * long * .75 + UP * long * .17 + c * .15, way[k] + e * long + UP * long * .08 + c * .1], .3)[1:], k)
        for j in range(3, len(ids), 1):
            b = s.p[ids[j]]
            o = (-1) ** j
            s.line([b + (e * .62 + c * o * .72) * .32 * (1 + t) + UP * .02 for t in range(2)], ids[j])
    s.finish(3, fixed)
    t = np.interp(high, [-.6, .0, .5, 1.3, 4, 8, 12, 17, 22, 27, 31], np.array([.98, .68, .55, .47, .435, .40, .365, .28, .19, .10, .03]) * THICK / .47)
    least = np.zeros(len(s.p))
    least[:fixed] = t
    s.thickness(on(BARE), .30)
    for c in range(fixed):                                     # a trunk gets thinner slowly, whatever leaves it
        s.r[c] = t[c]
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
    marks = bark.scars(seed)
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
        if s.r[i] > .017:
            continue
        d = unit(s.p[i] - s.p[s.up[i]])
        out = s.p[i] - inside[i]
        out[1] = 0
        q = np.clip((s.p[i, 1] - BARE) / (TALL - BARE), 0, 1)
        end = not s.kids[i]
        if not end and i % 5 > 1:
            continue
        for j in range((2 if i % 3 else 3) if end else 1):
            turn = (.45, -.55, 1.3)[j] + g.normal(0, .25) if end else (1 if i % 2 else -1) * g.uniform(.6, 1.15)
            w = np.array([d[0], 0, d[2]]) + unit(out) * .35
            w = unit(w)
            w = w * np.cos(turn) + np.cross(UP, w) * np.sin(turn)
            rise = np.clip(.30 * d[1] + g.normal(.02, .16) + .34 * step(.80, 1., q), -.5, .8)
            w = unit(w + UP * rise)
            roll = g.normal(0, .30)
            e = unit(np.cross(w, UP))
            f = np.cross(e, w)
            at.append(s.p[i] - w * .10 + UP * g.normal(0, .05))
            along.append(w); nose.append(unit(f * np.cos(roll) + e * np.sin(roll)))
            size.append(g.uniform(.95, 1.35) * (1.02 if end else .88)); kind.append(g.integers(sprays.MANY))
    at, along, nose, size, kind = map(np.array, (at, along, nose, size, kind))
    print('sprays', len(at))
    shade = Shade(np.vstack([at + along * size[:, None] * .5]), size ** 2 * .42)
    # deep in the crown it is too dark for leaves: there one sees the bare limbs
    sky = shade.sky(at + along * size[:, None] * .5)
    k = (sky > .085 + .07 * g.random(len(at))) | (at[:, 1] < BARE + .3)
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
    s, way, thick, wood, thin, leaves, shade, marks, inside = build()
    parts = [('wood_fine', *wood_part(s, way, thick, wood['fine'], thin, shade, SEED, 6, .0095)), ('leaves_fine', *leaf_part(leaves, shade, way))]
    for p in parts:
        print(p[0], len(p[1]), 'places', len(p[5]), 'triangles', p[1].min(0).round(1), p[1].max(0).round(1), 'sky %.2f..%.2f' % (p[4][:, 0].min(), p[4][:, 0].max()))
    save_glb(OUT + '/beech.glb', parts)
    bark.beech(OUT, marks, ROUND, SEED)
    sprays.beech(OUT + '/beech_leaves.png')
